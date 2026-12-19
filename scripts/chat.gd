extends Node
## FRIENDS chat (autoload `Chat`; the screen is scripts/ui/friends_menu.gd, the
## message banner that slides down from the top is scripts/ui/chat_banner.gd).
##
## There's no server of our own, so chat goes through the same free public MQTT
## servers as MULTIPLAYER (scripts/mqtt_peer.gd), both at once (a friend may only
## reach one of them). Every player has a FRIEND CODE (8 letters/digits, made
## on the first run). Chat is friends only: a stranger can only send a friend
## request (just a name), and nothing else from them is shown until you say yes.
##
## Topics (under TOPIC_ROOT):
##   u/<to>/<from>   everything <from> has to say to <to>: one "envelope", kept on
##                   the server (MQTT "retained"), so a friend who's offline gets it
##                   when they come back. JSON: v, from, name, state ("req" = asking
##                   to be friends, "ok" = friends, "bye" = not friends / blocked),
##                   at (when the state was set), msgs (the last KEEP_SENT messages:
##                   id, ts, text, and sig on the owner's), own (the owner's proof).
##   all             the latest OWNER MESSAGE to every player (retained): id, ts,
##                   name, text, sig.
##
## Owner messages are signed with the owner's RSA key (scripts/owner_key.gd);
## every game checks them with the public key, so nobody else can send one. The
## owner unlocks the key on a device by typing the owner code in CODE.
##
## Saved in user://skullrun_chat.cfg (not the main save, so chat can't break it).

signal changed  # friends, requests or messages changed (the FRIENDS screen redraws)

const OwnerKey = preload("res://scripts/owner_key.gd")
const ChatBanner = preload("res://scripts/ui/chat_banner.gd")

const BROKERS := [
	"wss://broker.emqx.io:8084/mqtt",
	"wss://broker.hivemq.com:8884/mqtt",
]
const TOPIC_ROOT := "skullrun/chat/v1/"
const SAVE_PATH := "user://skullrun_chat.cfg"
const CODE_CHARS := "ABCDEFGHJKMNPQRSTUVWXYZ23456789"  # no 0/O, 1/I/L
const CODE_LENGTH := 8
const TEXT_LENGTH := 120  # longest message
const KEEP_SENT := 10  # messages kept in each envelope (what an offline friend gets)
const KEEP_HISTORY := 60  # messages kept on this device per friend
const KEEP_SEEN := 1500
const MAX_AGE := 14 * 86400  # older messages are ignored
const NEWS_DAYS := 3  # an owner message is shown to players who come online within this long
const KEEP_NEWS := 20
const SEND_GAP := 700  # ms between two messages you send (no spamming)
const MAX_FRIENDS := 100

var brokers: Array = BROKERS  # tests point this at a local MQTT server
var enabled := true  # tests can turn the connection off before it starts
var my_code := ""
var friends := {}  # code -> {name, muted, owner, unread}
var requests := {}  # code -> {name, at}: they asked you
var asked := {}  # code -> true: you asked them
var blocked := {}  # code -> name
var declined := {}  # code -> the "at" of the request you said no to
var history := {}  # code -> [{id, ts, me, text, owner}]
var news: Array = []  # owner messages to everyone: [{id, ts, name, text}]
var unread_news := 0
var viewing := ""  # the chat open on the FRIENDS screen ("news" = owner messages)
var open_with := ""  # a tapped banner: the chat the FRIENDS screen opens on

var _out := {}  # code -> {state, at, msgs}: our envelope to them
var _seen := {}  # message id -> ts
var _owner_key: CryptoKey  # only on the owner's device
var _owner_pem := ""
var _public: CryptoKey
var _crypto := Crypto.new()
var _clients: Array = []
var _banner: ChatBanner
var _last_send := -100000


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_public = CryptoKey.new()
	_public.load_from_string(OwnerKey.PUBLIC_KEY, true)
	_load()
	if not valid_code(my_code):
		my_code = _new_code()
		_save()
	_banner = ChatBanner.new()
	_banner.tapped.connect(_banner_tapped)
	add_child(_banner)
	_start.call_deferred()


func _process(delta: float) -> void:
	if Game.banned:
		if not _clients.is_empty():
			stop()
		return
	for c in _clients:
		c.poll(delta)


## (Re)connects to the chat servers (tests call this after changing `brokers`).
func restart() -> void:
	stop()
	enabled = true
	_start()


func stop() -> void:
	for c in _clients:
		c.close()
	_clients.clear()


func _start() -> void:
	if not enabled or Game.banned or not _clients.is_empty():
		return
	var topics := [TOPIC_ROOT + "u/" + my_code + "/+", TOPIC_ROOT + "all"]
	topics.append_array(Ideas.topics(is_owner()))  # IDEAS rides on the same connection
	topics.append_array(Clans.topics())  # and so do CLANS
	topics.append_array(Share.topics(is_owner()))  # and so does LEVEL SHARE
	topics.append_array(Daily.topics())  # and so do the DAILY CHALLENGE boards
	topics.append_array(Admin.topics(is_owner()))  # and so does ADMIN (who's online, gifts)
	for url in brokers:
		var c := Client.new(str(url), topics)
		c.on_message = _on_message
		c.on_ready = _on_ready.bind(c)
		_clients.append(c)


## Listens to one more topic from now on (LEVEL SHARE uses it to fetch a level
## by its code: the server sends the retained level straight away).
func watch(topic: String) -> void:
	for c in _clients:
		c.add_topic(topic)


func online() -> bool:
	for c in _clients:
		if c.up:
			return true
	return false


# ---------------------------------------------------------------------
#  Friend codes and names
# ---------------------------------------------------------------------
static func valid_code(code: String) -> bool:
	if code.length() != CODE_LENGTH:
		return false
	for ch in code:
		if not ch in CODE_CHARS:
			return false
	return true


## "ABCD-EFGH": how a code is shown (people can type it with or without the dash).
static func pretty_code(code: String) -> String:
	return code.left(4) + "-" + code.substr(4)


static func read_code(text: String) -> String:
	return text.strip_edges().to_upper().replace("-", "").replace(" ", "")


func _new_code() -> String:
	var out := ""
	for b in _crypto.generate_random_bytes(CODE_LENGTH):
		out += CODE_CHARS[b % CODE_CHARS.length()]
	return out


func my_name() -> String:
	return Game.username if Game.username != "" else "Player " + my_code.left(4)


## Your name changed: tell everyone you've talked to.
func name_changed() -> void:
	for code in _out:
		_send_envelope(code)


func friend_name(code: String) -> String:
	if friends.has(code):
		return str(friends[code]["name"])
	if requests.has(code):
		return str(requests[code]["name"])
	return str(blocked.get(code, pretty_code(code)))


## Friends, sorted: unread first, then by name.
func friend_list() -> Array:
	var list := friends.keys()
	list.sort_custom(func(a, b):
		var ua: int = friends[a]["unread"]
		var ub: int = friends[b]["unread"]
		if (ua > 0) != (ub > 0):
			return ua > 0
		return str(friends[a]["name"]).to_lower() < str(friends[b]["name"]).to_lower())
	return list


func unread_total() -> int:
	var n := unread_news + requests.size()
	for code in friends:
		n += int(friends[code]["unread"])
	return n


func mark_read(code: String) -> void:
	if code == "news":
		if unread_news > 0:
			unread_news = 0
			_save()
	elif friends.has(code) and int(friends[code]["unread"]) > 0:
		friends[code]["unread"] = 0
		_save()


# ---------------------------------------------------------------------
#  Adding, accepting, removing, blocking, muting
# ---------------------------------------------------------------------
## Sends a friend request (or says yes to theirs). Returns what to tell the player.
func add_friend(text: String) -> String:
	var code := read_code(text)
	if not valid_code(code):
		return "That's not a friend code. It looks like ABCD-EFGH."
	if code == my_code:
		return "That's YOUR code! Ask your friend for theirs."
	if blocked.has(code):
		return "You blocked them. Unblock them first."
	if friends.has(code):
		return "You're already friends!"
	if friends.size() >= MAX_FRIENDS:
		return "You have lots of friends! Remove one first."
	if requests.has(code):
		accept(code)
		return "You're friends now!"
	asked[code] = true
	_set_state(code, "req")
	_save()
	changed.emit()
	return "Request sent! Your friend has to say yes."


func accept(code: String) -> void:
	if not requests.has(code):
		return
	_make_friend(code, str(requests[code]["name"]))


func decline(code: String) -> void:
	if not requests.has(code):
		return
	declined[code] = int(requests[code]["at"])
	requests.erase(code)
	_set_state(code, "bye")
	_save()
	changed.emit()


func remove_friend(code: String) -> void:
	friends.erase(code)
	history.erase(code)
	asked.erase(code)
	_set_state(code, "bye")
	_save()
	changed.emit()


func block(code: String) -> void:
	blocked[code] = friend_name(code)
	friends.erase(code)
	history.erase(code)
	requests.erase(code)
	asked.erase(code)
	_set_state(code, "bye")
	_save()
	changed.emit()


func unblock(code: String) -> void:
	blocked.erase(code)
	declined.erase(code)
	_out.erase(code)
	_publish(_topic_to(code), PackedByteArray(), true)  # clears our old envelope to them
	_save()
	changed.emit()


func set_muted(code: String, muted: bool) -> void:
	if friends.has(code):
		friends[code]["muted"] = muted
		_save()
		changed.emit()


func _make_friend(code: String, name: String) -> void:
	var was := friends.has(code)
	if not was:
		friends[code] = {"name": name, "muted": false, "owner": false, "unread": 0}
	requests.erase(code)
	asked.erase(code)
	declined.erase(code)
	_set_state(code, "ok")
	_save()
	if not was:
		_banner.show_message("NEW FRIEND", "You and %s are friends now!" % name, "info", code)
	changed.emit()


func _set_state(code: String, state: String) -> void:
	var o: Dictionary = _out.get(code, {"state": "", "at": 0, "msgs": []})
	if o["state"] != state:
		o["state"] = state
		o["at"] = int(Time.get_unix_time_from_system())
		if state != "ok":
			o["msgs"] = []
	_out[code] = o
	_send_envelope(code)


# ---------------------------------------------------------------------
#  Sending
# ---------------------------------------------------------------------
static func clean_text(text: String) -> String:
	var out := ""
	for ch in text.replace("\n", " ").replace("\t", " "):
		if ch.unicode_at(0) >= 32 and not (ch == " " and out.ends_with(" ")):
			out += ch
	return out.strip_edges().left(TEXT_LENGTH)


## Sends a message to a friend. Returns "" or why it wasn't sent.
func send_message(code: String, text: String) -> String:
	text = clean_text(text)
	if text == "" or not friends.has(code):
		return "Type a message first!" if text == "" else "You're not friends."
	if Time.get_ticks_msec() - _last_send < SEND_GAP:
		return "Slow down a little!"
	_last_send = Time.get_ticks_msec()
	var id := _new_id()
	var ts := int(Time.get_unix_time_from_system())
	var m := {"id": id, "ts": ts, "text": text}
	if is_owner():
		m["sig"] = _sign(_dm_text(my_code, code, id, ts, text))
	_set_state(code, "ok")
	var msgs: Array = _out[code]["msgs"]
	msgs.append(m)
	while msgs.size() > KEEP_SENT:
		msgs.pop_front()
	_seen[id] = ts
	_add_history(code, {"id": id, "ts": ts, "me": true, "text": text, "owner": is_owner()})
	_send_envelope(code)
	_save()
	changed.emit()
	return ""


func _send_envelope(code: String) -> void:
	if not _out.has(code):
		return
	var o: Dictionary = _out[code]
	var env := {"v": 1, "from": my_code, "name": my_name(), "state": o["state"], "at": o["at"],
		"msgs": o["msgs"] if o["state"] == "ok" else []}
	if is_owner():
		env["own"] = _sign("code|" + my_code)
	_publish(_topic_to(code), JSON.stringify(env).to_utf8_buffer(), true)


func _topic_to(code: String) -> String:
	return TOPIC_ROOT + "u/" + code + "/" + my_code


static func _dm_text(from: String, to: String, id: String, ts: int, text: String) -> String:
	return "dm|%s|%s|%s|%d|%s" % [from, to, id, ts, text]


static func _news_text(id: String, ts: int, name: String, text: String) -> String:
	return "owner|%s|%d|%s|%s" % [id, ts, name, text]


func _new_id() -> String:
	return _crypto.generate_random_bytes(8).hex_encode()


func _add_history(code: String, entry: Dictionary) -> void:
	var list: Array = history.get(code, [])
	list.append(entry)
	while list.size() > KEEP_HISTORY:
		list.pop_front()
	history[code] = list


func _publish(topic: String, payload: PackedByteArray, retain: bool) -> void:
	for c in _clients:
		c.publish(topic, payload, retain)


## A chat server said yes: send our envelopes again (in case it forgot them).
func _on_ready(c: Client) -> void:
	for code in _out:
		if not blocked.has(code) or _out[code]["state"] == "bye":
			var keep := _clients
			_clients = [c]
			_send_envelope(code)
			_clients = keep
	Ideas.on_ready(c)
	Clans.on_ready(c)
	Share.on_ready(c)
	Daily.on_ready(c)
	Admin.on_ready(c)


# ---------------------------------------------------------------------
#  Receiving
# ---------------------------------------------------------------------
func _on_message(topic: String, payload: PackedByteArray) -> void:
	if payload.is_empty() or not topic.begins_with(TOPIC_ROOT):
		return
	var rel := topic.substr(TOPIC_ROOT.length())
	if payload.size() > (Share.MAX_PAYLOAD if rel.begins_with("share/") else 20000):
		return
	var d = JSON.parse_string(payload.get_string_from_utf8())
	if typeof(d) != TYPE_DICTIONARY:
		return
	if rel == "all":
		_on_news(d)
		return
	if rel.begins_with("ideas/"):
		Ideas.on_message(rel, d)
		return
	if rel.begins_with("daily/"):
		Daily.on_message(rel, d)
		return
	if rel.begins_with("clans/"):
		Clans.on_message(rel, d)
		return
	if rel.begins_with("share/"):
		Share.on_message(rel, d)
		return
	if rel.begins_with("admin/"):
		Admin.on_message(rel, d)
		return
	var parts := rel.split("/")
	if parts.size() != 3 or parts[0] != "u" or parts[1] != my_code:
		return
	var from := parts[2]
	if not valid_code(from) or from == my_code or blocked.has(from) or str(d.get("from", "")) != from:
		return
	var name := Net.clean_name(str(d.get("name", "")))
	if name == "":
		name = "Player " + from.left(4)
	var at := int(d.get("at", 0))
	match str(d.get("state", "")):
		"bye":
			var had := friends.has(from) or asked.has(from) or requests.has(from)
			friends.erase(from)
			history.erase(from)
			asked.erase(from)
			requests.erase(from)
			if had:
				_set_state(from, "bye")
				_save()
				changed.emit()
			return
		"req":
			if friends.has(from):
				_send_envelope(from)  # they lost us (a new device?): tell them we're friends
			elif asked.has(from):
				_make_friend(from, name)
			elif not requests.has(from) and at > int(declined.get(from, -1)):
				requests[from] = {"name": name, "at": at}
				_save()
				_banner.show_message("FRIEND REQUEST", "%s wants to be friends!" % name, "info", from)
				changed.emit()
			return
		"ok":
			if asked.has(from):
				_make_friend(from, name)
			if not friends.has(from):
				return
		_:
			return
	var f: Dictionary = friends[from]
	f["name"] = name
	f["owner"] = _verify("code|" + from, str(d.get("own", "")))
	var msgs = d.get("msgs", [])
	if typeof(msgs) != TYPE_ARRAY:
		return
	var now := int(Time.get_unix_time_from_system())
	var fresh := []
	for m in msgs:
		if typeof(m) != TYPE_DICTIONARY:
			continue
		var id := str(m.get("id", "")).left(32)
		var ts := int(m.get("ts", 0))
		if id == "" or _seen.has(id) or now - ts > MAX_AGE:
			continue
		_seen[id] = ts
		var text := clean_text(str(m.get("text", "")))
		if text == "":
			continue
		var owner := _verify(_dm_text(from, my_code, id, ts, str(m.get("text", ""))), str(m.get("sig", "")))
		_add_history(from, {"id": id, "ts": ts, "me": false, "text": text, "owner": owner})
		fresh.append([text, owner])
	if fresh.is_empty():
		changed.emit()
		return
	if viewing != from:
		f["unread"] = int(f["unread"]) + fresh.size()
		if not f["muted"]:
			for m in fresh.slice(-2):  # a pile of messages from while you were away: just the last two
				_banner.show_message(name, m[0], "owner" if m[1] else "friend", from)
	_prune_seen()
	_save()
	changed.emit()


func _on_news(d: Dictionary) -> void:
	var id := str(d.get("id", "")).left(32)
	var ts := int(d.get("ts", 0))
	var name := str(d.get("name", ""))
	var text := str(d.get("text", ""))
	if id == "" or _seen.has(id) or not _verify(_news_text(id, ts, name, text), str(d.get("sig", ""))):
		return
	_seen[id] = ts
	if int(Time.get_unix_time_from_system()) - ts > NEWS_DAYS * 86400:
		_save()
		return
	news.append({"id": id, "ts": ts, "name": Net.clean_name(name), "text": clean_text(text)})
	while news.size() > KEEP_NEWS:
		news.pop_front()
	if viewing != "news":
		unread_news += 1
		_banner.show_message("OWNER MESSAGE", clean_text(text), "owner", "news")
	_save()
	changed.emit()


func _prune_seen() -> void:
	if _seen.size() <= KEEP_SEEN:
		return
	var ids := _seen.keys()
	ids.sort_custom(func(a, b): return int(_seen[a]) < int(_seen[b]))
	for i in ids.size() - KEEP_SEEN:
		_seen.erase(ids[i])


func _banner_tapped(code: String) -> void:
	var scene := get_tree().current_scene
	if code == "" or scene == null or scene.scene_file_path == Game.LEVEL_SCENE \
			or scene.scene_file_path == Game.BANNED_SCENE:
		return  # in a level a tap just puts the banner away
	open_with = code
	Game.goto_friends()


# ---------------------------------------------------------------------
#  The owner
# ---------------------------------------------------------------------
func is_owner() -> bool:
	return _owner_key != null


static func _norm(code: String) -> String:
	return code.strip_edges().to_lower().replace(" ", "")


func is_owner_code(code: String) -> bool:
	return (OwnerKey.SALT + _norm(code)).sha256_text() == OwnerKey.CHECK


## Unlocks owner messages on this device if `code` is the owner code.
## Returns 1 (unlocked), 0 (already unlocked) or -1 (not the owner code).
func try_owner_code(code: String) -> int:
	if not is_owner_code(code):
		return -1
	if is_owner():
		return 0
	var aes := AESContext.new()
	aes.start(AESContext.MODE_CBC_DECRYPT, (OwnerKey.SALT + "|key|" + _norm(code)).sha256_buffer(),
		Marshalls.base64_to_raw(OwnerKey.IV))
	var raw := aes.update(Marshalls.base64_to_raw(OwnerKey.LOCKED_KEY))
	aes.finish()
	if raw.is_empty():
		return -1
	raw = raw.slice(0, raw.size() - raw[raw.size() - 1])  # padding
	if not _use_owner_key(raw.get_string_from_utf8()):
		return -1
	_save()
	# friends see the owner badge from now on, and IDEAS needs the inbox topic
	restart()
	changed.emit()
	return 1


func _use_owner_key(pem: String) -> bool:
	var key := CryptoKey.new()
	if pem == "" or key.load_from_string(pem) != OK:
		return false
	var test := "check".sha256_buffer()
	if not _crypto.verify(HashingContext.HASH_SHA256, test, _crypto.sign(HashingContext.HASH_SHA256, test, key), _public):
		return false  # not the owner's key
	_owner_key = key
	_owner_pem = pem
	return true


func _sign(text: String) -> String:
	return Marshalls.raw_to_base64(_crypto.sign(HashingContext.HASH_SHA256, text.sha256_buffer(), _owner_key))


func _verify(text: String, sig: String) -> bool:
	if sig == "" or sig.length() > 1000:
		return false
	var raw := Marshalls.base64_to_raw(sig)
	return raw.size() == 256 and _crypto.verify(HashingContext.HASH_SHA256, text.sha256_buffer(), raw, _public)


## OWNER MESSAGE: goes to every player (the ones online now, and the ones who
## come online in the next NEWS_DAYS days). Returns "" or why it wasn't sent.
func send_news(text: String) -> String:
	text = clean_text(text)
	if not is_owner():
		return "Only the owner can do that."
	if text == "":
		return "Type a message first!"
	var id := _new_id()
	var ts := int(Time.get_unix_time_from_system())
	var name := my_name()
	var msg := {"id": id, "ts": ts, "name": name, "text": text, "sig": _sign(_news_text(id, ts, name, text))}
	_publish(TOPIC_ROOT + "all", JSON.stringify(msg).to_utf8_buffer(), true)
	_seen[id] = ts
	news.append({"id": id, "ts": ts, "name": name, "text": text})
	while news.size() > KEEP_NEWS:
		news.pop_front()
	_save()
	changed.emit()
	return ""


# ---------------------------------------------------------------------
#  Saving
# ---------------------------------------------------------------------
func _save() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("chat", "code", my_code)
	cfg.set_value("chat", "friends", friends)
	cfg.set_value("chat", "requests", requests)
	cfg.set_value("chat", "asked", asked)
	cfg.set_value("chat", "blocked", blocked)
	cfg.set_value("chat", "declined", declined)
	cfg.set_value("chat", "history", history)
	cfg.set_value("chat", "news", news)
	cfg.set_value("chat", "unread_news", unread_news)
	cfg.set_value("chat", "out", _out)
	cfg.set_value("chat", "seen", _seen)
	cfg.set_value("owner", "key", _owner_pem)
	cfg.save(SAVE_PATH)


func _load() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) != OK:
		return
	my_code = str(cfg.get_value("chat", "code", ""))
	friends = _dict(cfg.get_value("chat", "friends", {}))
	requests = _dict(cfg.get_value("chat", "requests", {}))
	asked = _dict(cfg.get_value("chat", "asked", {}))
	blocked = _dict(cfg.get_value("chat", "blocked", {}))
	declined = _dict(cfg.get_value("chat", "declined", {}))
	history = _dict(cfg.get_value("chat", "history", {}))
	_out = _dict(cfg.get_value("chat", "out", {}))
	_seen = _dict(cfg.get_value("chat", "seen", {}))
	var n = cfg.get_value("chat", "news", [])
	news = n if typeof(n) == TYPE_ARRAY else []
	unread_news = int(cfg.get_value("chat", "unread_news", 0))
	_use_owner_key(str(cfg.get_value("owner", "key", "")))


static func _dict(v) -> Dictionary:
	return v if typeof(v) == TYPE_DICTIONARY else {}


# ---------------------------------------------------------------------
#  A tiny MQTT 3.1.1 client over a WebSocket (QoS 0; publishes can be
#  retained). One per chat server; it reconnects by itself.
# ---------------------------------------------------------------------
class Client:
	extends RefCounted
	const KEEPALIVE := 60
	var url := ""
	var up := false
	var on_message: Callable
	var on_ready: Callable
	var _topics: Array
	var _ws: WebSocketPeer
	var _said_connect := false
	var _in := PackedByteArray()
	var _wait := 0.0
	var _keep := 0.0
	var _retry := 0.0
	var _backoff := 5.0

	func _init(server: String, topics: Array) -> void:
		url = server
		_topics = topics

	func poll(delta: float) -> void:
		if _ws == null:
			_retry -= delta
			if _retry <= 0.0:
				_open()
			return
		_ws.poll()
		var state := _ws.get_ready_state()
		if state == WebSocketPeer.STATE_OPEN:
			if not _said_connect:
				_said_connect = true
				var body := PackedByteArray()
				body.append_array(_str("MQTT"))
				body.append_array([4, 0x02, KEEPALIVE >> 8, KEEPALIVE & 0xFF])  # 3.1.1, clean session
				body.append_array(_str("skullrun-chat-%d" % randi()))
				_ws.send(_packet(0x10, body))
			while _ws.get_available_packet_count() > 0:
				_in.append_array(_ws.get_packet())
			_read()
		elif state == WebSocketPeer.STATE_CLOSED:
			_lost()
			return
		if _ws == null:
			return
		_wait += delta
		if not up:
			if _wait > 10.0:
				_lost()
			return
		_keep += delta
		if _keep > KEEPALIVE * 0.5:
			_keep = 0.0
			_ws.send(PackedByteArray([0xC0, 0x00]))  # PINGREQ

	func close() -> void:
		if _ws and up:
			_ws.send(PackedByteArray([0xE0, 0x00]))  # DISCONNECT
		if _ws:
			_ws.close()
		_ws = null
		up = false

	func add_topic(topic: String) -> void:
		if topic in _topics:
			return
		_topics.append(topic)
		if up:
			var sub := PackedByteArray([0x00, 0x02])
			sub.append_array(_str(topic))
			sub.append(0)
			_ws.send(_packet(0x82, sub))

	func publish(topic: String, payload: PackedByteArray, retain: bool) -> void:
		if not up:
			return
		var body := _str(topic)
		body.append_array(payload)
		_ws.send(_packet(0x31 if retain else 0x30, body))

	func _open() -> void:
		_ws = WebSocketPeer.new()
		_ws.supported_protocols = PackedStringArray(["mqtt"])
		_ws.inbound_buffer_size = 1 << 20  # CLANS: every clan player's message comes in at once
		_ws.max_queued_packets = 16384
		_ws.outbound_buffer_size = 1 << 18
		_said_connect = false
		_in.clear()
		_wait = 0.0
		_keep = 0.0
		if _ws.connect_to_url(url) != OK:
			_lost()

	func _lost() -> void:
		if _ws:
			_ws.close()
		_ws = null
		up = false
		_retry = _backoff
		_backoff = minf(_backoff * 2.0, 120.0)

	func _read() -> void:
		while _ws and _in.size() >= 2:
			var length := 0
			var mul := 1
			var i := 1
			var complete := false
			while i < _in.size() and i <= 4:
				var b := _in[i]
				length += (b & 0x7F) * mul
				mul *= 128
				i += 1
				if b & 0x80 == 0:
					complete = true
					break
			if not complete or _in.size() < i + length:
				return
			var header := _in[0]
			var body := _in.slice(i, i + length)
			_in = _in.slice(i + length)
			match header >> 4:
				2:  # CONNACK
					if body.size() >= 2 and body[1] == 0:
						up = true
						_backoff = 5.0
						var sub := PackedByteArray([0x00, 0x01])
						for t in _topics:
							sub.append_array(_str(t))
							sub.append(0)
						_ws.send(_packet(0x82, sub))
						if on_ready.is_valid():
							on_ready.call()
					else:
						_lost()
						return
				3:  # PUBLISH
					if body.size() >= 2:
						var tlen := (body[0] << 8) | body[1]
						var start := 2 + tlen + (2 if header & 0x06 else 0)  # QoS 1/2 carry a packet id
						if body.size() >= start and on_message.is_valid():
							on_message.call(body.slice(2, 2 + tlen).get_string_from_utf8(), body.slice(start))

	static func _str(s: String) -> PackedByteArray:
		var b := s.to_utf8_buffer()
		var out := PackedByteArray([b.size() >> 8, b.size() & 0xFF])
		out.append_array(b)
		return out

	static func _packet(header: int, body: PackedByteArray) -> PackedByteArray:
		var out := PackedByteArray([header])
		var n := body.size()
		while true:
			var byte := n % 128
			n /= 128
			out.append(byte | (0x80 if n > 0 else 0))
			if n == 0:
				break
		out.append_array(body)
		return out
