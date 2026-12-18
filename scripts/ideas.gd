extends Node
## IDEAS (autoload `Ideas`; the screen is scripts/ui/ideas_menu.gd): players send
## ideas for the game, the owner reads them and picks the best few, and every
## player sees the picked ones.
##
## It rides on FRIENDS chat (scripts/chat.gd): the same free public MQTT servers,
## the same connection, and the owner's key (scripts/owner_key.gd).
##
## Topics (under Chat.TOPIC_ROOT):
##   ideas/in/<friend code>   one player's ideas (retained, so the owner gets them
##                            even if they were offline when it was sent): v, from,
##                            ideas = the last KEEP_SENT [{id, ts, box}]. `box` is
##                            the name and the idea locked with the owner's PUBLIC
##                            key (RSA), so only the owner's device can read it:
##                            other players never see each other's ideas.
##   ideas/reply/<friend code> the owner's replies to one player (retained, each
##                            signed): v, list = the last KEEP_REPLIES [{id, ts, idea,
##                            text, sig}] (`idea` = the id of the idea it answers).
##   ideas/picked             the owner's picks (retained, signed): at, list
##                            [{id, ts, name, text, who}], sig. `who` is a hash of the
##                            sender's friend code, so their game can say "yours!".
##
## The limit: a public MQTT server isn't a database. It keeps retained messages
## while it's running, but it may forget them (a restart, a clean-up). Each
## player's game sends its recent ideas again every time it connects, so an idea
## gets through as long as the player comes back online within MAX_AGE days.
## The owner's device keeps every idea it has read in user://skullrun_ideas.cfg.
##
## Kid-safe: ideas are short (IDEA_LENGTH), go through `check()` (no rude words,
## links, emails or phone numbers), one every SEND_GAP seconds, and nobody but the
## owner sees an idea until the owner picks it.

signal changed  # the inbox, the picks or your ideas changed (the IDEAS screen redraws)

const SAVE_PATH := "user://skullrun_ideas.cfg"
const IDEA_LENGTH := 140
const KEEP_SENT := 5  # ideas kept in a player's retained message
const KEEP_MINE := 20  # your own ideas kept on your device
const KEEP_INBOX := 400  # ideas kept on the owner's device
const MAX_PICKED := 10  # "the best few"
const MAX_AGE := 60 * 86400  # older ideas are not sent again (or read)
const SEND_GAP := 60  # seconds between two ideas
const BOX_BYTES := 245  # the most an RSA-2048 lock holds
const WHO_SALT := "skullrun-ideas|"
const KEEP_REPLIES := 10  # owner replies kept per player (on the server and on devices)
const REPLY_LENGTH := 140

## Rude words: rude anywhere inside a word (dots and look-alike digits are taken
## out first, so "f.u.c.k" and "sh1t" are caught too).
const BAD_PARTS := [
	"fuck", "fuk", "shit", "bitch", "bastard", "pussy", "cunt", "asshole", "slut", "whore",
	"nigg", "fagg", "retard", "porn", "penis", "vagina", "wtf", "stfu",
]
## Words that are only rude on their own (so "class", "peacock" and "scrap" are fine).
const BAD_WORDS := [
	"ass", "arse", "dick", "dicks", "cock", "sex", "sexy", "nude", "naked", "boob", "boobs", "fag",
	"damn", "crap", "piss", "hell", "kys", "suck my", "kill yourself", "shut up",
]
const LOOK_ALIKE := {"0": "o", "1": "i", "3": "e", "4": "a", "5": "s", "7": "t", "$": "s", "!": "i"}

var mine: Array = []  # your ideas: [{id, ts, text}]
var picked: Array = []  # the owner's picks: [{id, ts, name, text, who}]
var picked_at := 0
var told_picked := {}  # id -> true: "your idea was picked!" already shown
var inbox := {}  # owner only: id -> {id, ts, from, name, text, state ("new", "picked", "hidden")}
var blocked := {}  # owner only: friend code -> name (their ideas are ignored)
var replies: Array = []  # owner replies to you: [{id, ts, idea, text}]
var unread_replies := 0
var sent_replies := {}  # owner only: friend code -> [{id, ts, idea, text, sig}]
var _last_sent := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_load()


func topic_in(code: String) -> String:
	return Chat.TOPIC_ROOT + "ideas/in/" + code


func topic_reply(code: String) -> String:
	return Chat.TOPIC_ROOT + "ideas/reply/" + code


func topic_picked() -> String:
	return Chat.TOPIC_ROOT + "ideas/picked"


## The topics Chat subscribes to (the owner also gets everyone's ideas).
func topics(owner: bool) -> Array:
	var t := [topic_picked(), topic_reply(Chat.my_code)]
	if owner:
		t.append(topic_in("+"))
	return t


static func who_of(code: String) -> String:
	return (WHO_SALT + code).sha256_text().left(16)


func new_count() -> int:
	var n := 0
	for id in inbox:
		if inbox[id]["state"] == "new":
			n += 1
	return n


## Ideas in the inbox with this state, newest first.
func inbox_list(state: String) -> Array:
	var out := []
	for id in inbox:
		if inbox[id]["state"] == state:
			out.append(inbox[id])
	out.sort_custom(func(a, b): return int(a["ts"]) > int(b["ts"]))
	return out


func is_picked(id: String) -> bool:
	for p in picked:
		if p["id"] == id:
			return true
	return false


# ---------------------------------------------------------------------
#  Kid-safe check
# ---------------------------------------------------------------------
## Returns "" if the idea is OK, or a friendly reason why not.
static func check(text: String) -> String:
	if text.length() < 4:
		return "Tell us a bit more!"
	return check_words(text)


## The kind-words part of check() (LEVEL SHARE checks level names and signs with it).
static func check_words(text: String) -> String:
	var low := text.to_lower()
	if low.contains("http") or low.contains("www") or low.contains("@") \
			or RegEx.create_from_string("\\.(com|net|org|io|gg|co|uk|tv|me|xyz)\\b").search(low):
		return "No links or emails, please!"
	var digits := 0
	for ch in low:
		if ch >= "0" and ch <= "9":
			digits += 1
			if digits >= 7:
				return "No phone numbers, please!"
		elif ch != " " and ch != "-":
			digits = 0
	# words: letters only, look-alikes swapped back, dots and dashes inside a word dropped
	var spaced := " "
	for ch in low:
		var c: String = LOOK_ALIKE.get(ch, ch)
		if c >= "a" and c <= "z":
			spaced += c
		elif c == "." or c == "-" or c == "*" or c == "_":
			continue
		elif not spaced.ends_with(" "):
			spaced += " "
	spaced += " "
	for w in BAD_PARTS:
		if spaced.contains(w):
			return "Please use kind words!"
	for w in BAD_WORDS:
		if spaced.contains(" " + w + " "):
			return "Please use kind words!"
	return ""


# ---------------------------------------------------------------------
#  Players: sending an idea
# ---------------------------------------------------------------------
func seconds_to_wait() -> int:
	return maxi(0, _last_sent + SEND_GAP - int(Time.get_unix_time_from_system()))


## Sends an idea to the owner. Returns "" or why it wasn't sent.
func send_idea(text: String) -> String:
	text = Chat.clean_text(text).left(IDEA_LENGTH)
	if text == "":
		return "Type your idea first!"
	var why := check(text)
	if why != "":
		return why
	var wait := seconds_to_wait()
	if wait > 0:
		return "Thanks! You can send another idea in %d s." % wait
	if not Chat.online():
		return "Not connected yet. Try again in a moment!"
	var ts := int(Time.get_unix_time_from_system())
	var idea := {"id": Chat._new_id(), "ts": ts, "text": _fit(text)}
	mine.append(idea)
	while mine.size() > KEEP_MINE:
		mine.pop_front()
	_last_sent = ts
	_publish_mine()
	_save()
	changed.emit()
	return ""


## Trims an idea until it (with the name) fits in one RSA lock.
func _fit(text: String) -> String:
	while text.length() > 1 and _plain(Chat.my_name(), text).size() > BOX_BYTES:
		text = text.left(text.length() - 1)
	return text


static func _plain(name: String, text: String) -> PackedByteArray:
	return JSON.stringify({"n": name, "t": text}).to_utf8_buffer()


## Sends our recent ideas (all in one retained message). Chat also calls this
## when a server connects, in case it forgot them.
func _publish_mine(only: Variant = null) -> void:
	var now := int(Time.get_unix_time_from_system())
	var list := []
	for idea in mine.slice(-KEEP_SENT):
		if now - int(idea["ts"]) > MAX_AGE:
			continue
		var box := Chat._crypto.encrypt(Chat._public, _plain(Chat.my_name(), str(idea["text"])))
		if box.is_empty():
			continue
		list.append({"id": idea["id"], "ts": idea["ts"], "box": Marshalls.raw_to_base64(box)})
	if list.is_empty():
		return
	var payload := JSON.stringify({"v": 1, "from": Chat.my_code, "ideas": list}).to_utf8_buffer()
	if only != null:
		only.publish(topic_in(Chat.my_code), payload, true)
	else:
		Chat._publish(topic_in(Chat.my_code), payload, true)


func on_ready(client) -> void:
	_publish_mine(client)
	if Chat.is_owner():
		if not picked.is_empty():
			client.publish(topic_picked(), _picked_payload(), true)
		for code in sent_replies:
			client.publish(topic_reply(code), _replies_payload(code), true)


# ---------------------------------------------------------------------
#  Receiving
# ---------------------------------------------------------------------
func on_message(rel: String, d: Dictionary) -> void:
	if rel == "ideas/picked":
		_on_picked(d)
	elif rel == "ideas/reply/" + Chat.my_code:
		_on_replies(d)
	elif rel.begins_with("ideas/in/") and Chat.is_owner():
		_on_ideas(rel.substr(9), d)


func _on_ideas(from: String, d: Dictionary) -> void:
	if not Chat.valid_code(from) or str(d.get("from", "")) != from or blocked.has(from):
		return
	var list = d.get("ideas", [])
	if typeof(list) != TYPE_ARRAY:
		return
	var now := int(Time.get_unix_time_from_system())
	var fresh := 0
	for m in list.slice(0, KEEP_SENT):
		if typeof(m) != TYPE_DICTIONARY:
			continue
		var id := str(m.get("id", "")).left(32)
		var ts := int(m.get("ts", 0))
		if id == "" or inbox.has(id) or now - ts > MAX_AGE or ts > now + 86400:
			continue
		var b64 := str(m.get("box", ""))
		if b64.length() > 1000:
			continue
		var raw := Marshalls.base64_to_raw(b64)
		if raw.size() != 256:
			continue
		var plain := Chat._crypto.decrypt(Chat._owner_key, raw)
		var p = JSON.parse_string(plain.get_string_from_utf8())
		if typeof(p) != TYPE_DICTIONARY:
			continue
		var text := Chat.clean_text(str(p.get("t", ""))).left(IDEA_LENGTH)
		var name := Net.clean_name(str(p.get("n", "")))
		if text == "" or check(text) != "":
			continue  # a game that skipped the check (or an old one): never shown
		inbox[id] = {"id": id, "ts": ts, "from": from, "name": name if name != "" else "Player " + from.left(4),
			"text": text, "state": "picked" if is_picked(id) else "new"}
		fresh += 1
	if fresh == 0:
		return
	_trim_inbox()
	_save()
	if Chat._banner and get_tree().current_scene and get_tree().current_scene.scene_file_path != Game.IDEAS_SCENE:
		Chat._banner.show_message("NEW IDEA", "%d new idea%s in IDEAS" % [fresh, "" if fresh == 1 else "s"], "info", "")
	changed.emit()


func _trim_inbox() -> void:
	if inbox.size() <= KEEP_INBOX:
		return
	var old := inbox_list("hidden")
	old.reverse()  # oldest hidden ones go first, then the oldest new ones
	var news := inbox_list("new")
	news.reverse()
	old.append_array(news)
	for idea in old:
		if inbox.size() <= KEEP_INBOX:
			break
		inbox.erase(idea["id"])


static func _picked_text(at: int, list: Array) -> String:
	var lines := ["picked|%d" % at]
	for p in list:
		lines.append("%s|%d|%s|%s|%s" % [p["id"], int(p["ts"]), p["name"], p["text"], p["who"]])
	return "\n".join(lines)


func _on_picked(d: Dictionary) -> void:
	var at := int(d.get("at", 0))
	var list = d.get("list", [])
	if typeof(list) != TYPE_ARRAY or at <= picked_at or list.size() > MAX_PICKED:
		return
	var clean := []
	for p in list:
		if typeof(p) != TYPE_DICTIONARY:
			return
		clean.append({"id": str(p.get("id", "")), "ts": int(p.get("ts", 0)), "name": str(p.get("name", "")),
			"text": str(p.get("text", "")), "who": str(p.get("who", ""))})
	if not Chat._verify(_picked_text(at, clean), str(d.get("sig", ""))):
		return
	picked = clean
	picked_at = at
	var me := who_of(Chat.my_code)
	for p in picked:
		if p["who"] == me and not told_picked.has(p["id"]):
			told_picked[p["id"]] = true
			if Chat._banner:
				Chat._banner.show_message("YOUR IDEA WAS PICKED!", p["text"], "owner", "")
	_save()
	changed.emit()


# ---------------------------------------------------------------------
#  The owner: picking
# ---------------------------------------------------------------------
## PICK puts an idea on the list every player sees. Returns "" or why not.
func pick(id: String) -> String:
	if not Chat.is_owner() or not inbox.has(id):
		return "Only the owner can do that."
	if is_picked(id):
		return ""
	if picked.size() >= MAX_PICKED:
		return "You can pick %d ideas. Take one off first!" % MAX_PICKED
	var idea: Dictionary = inbox[id]
	idea["state"] = "picked"
	picked.append({"id": id, "ts": int(idea["ts"]), "name": str(idea["name"]), "text": str(idea["text"]),
		"who": who_of(str(idea["from"]))})
	_send_picked()
	return ""


func unpick(id: String) -> void:
	if not Chat.is_owner():
		return
	for i in picked.size():
		if picked[i]["id"] == id:
			picked.remove_at(i)
			break
	if inbox.has(id):
		inbox[id]["state"] = "new"
	_send_picked()


func hide_idea(id: String) -> void:
	if inbox.has(id) and not is_picked(id):
		inbox[id]["state"] = "hidden"
		_save()
		changed.emit()


func unhide(id: String) -> void:
	if inbox.has(id) and inbox[id]["state"] == "hidden":
		inbox[id]["state"] = "new"
		_save()
		changed.emit()


## BLOCK: hides everything from that player and ignores their ideas from now on.
func block(code: String) -> void:
	if not Chat.is_owner() or not Chat.valid_code(code):
		return
	var name := ""
	for id in inbox.keys():
		if inbox[id]["from"] == code:
			name = str(inbox[id]["name"])
			if is_picked(id):
				unpick(id)
			inbox.erase(id)
	blocked[code] = name if name != "" else code
	_save()
	changed.emit()


func unblock(code: String) -> void:
	blocked.erase(code)
	_save()
	changed.emit()


func _picked_payload() -> PackedByteArray:
	var sig := Chat._sign(_picked_text(picked_at, picked))
	return JSON.stringify({"v": 1, "at": picked_at, "list": picked, "sig": sig}).to_utf8_buffer()


func _send_picked() -> void:
	picked_at = maxi(picked_at + 1, int(Time.get_unix_time_from_system()))
	Chat._publish(topic_picked(), _picked_payload(), true)
	_save()
	changed.emit()


# ---------------------------------------------------------------------
#  The owner's replies to one player
# ---------------------------------------------------------------------
static func _reply_text(code: String, r: Dictionary) -> String:
	return "ireply|%s|%s|%d|%s|%s" % [code, r["id"], int(r["ts"]), r["idea"], r["text"]]


## The owner answers an idea: only that player gets it. Returns "" or why not.
func send_reply(idea_id: String, text: String) -> String:
	text = Chat.clean_text(text).left(REPLY_LENGTH)
	if not Chat.is_owner() or not inbox.has(idea_id):
		return "Only the owner can do that."
	if text == "":
		return "Type your reply first!"
	if not Chat.online():
		return "Not connected yet. Try again in a moment!"
	var code := str(inbox[idea_id]["from"])
	var r := {"id": Chat._new_id(), "ts": int(Time.get_unix_time_from_system()), "idea": idea_id, "text": text}
	r["sig"] = Chat._sign(_reply_text(code, r))
	var list: Array = sent_replies.get(code, [])
	list.append(r)
	while list.size() > KEEP_REPLIES:
		list.pop_front()
	sent_replies[code] = list
	Chat._publish(topic_reply(code), _replies_payload(code), true)
	_save()
	changed.emit()
	return ""


## The owner's replies to an idea (owner: what was sent; player: what came in).
func replies_to(idea_id: String) -> Array:
	var out := []
	if Chat.is_owner() and inbox.has(idea_id):
		for r in sent_replies.get(str(inbox[idea_id]["from"]), []):
			if r["idea"] == idea_id:
				out.append(r)
	else:
		for r in replies:
			if r["idea"] == idea_id:
				out.append(r)
	return out


func _replies_payload(code: String) -> PackedByteArray:
	return JSON.stringify({"v": 1, "list": sent_replies.get(code, [])}).to_utf8_buffer()


func _on_replies(d: Dictionary) -> void:
	var list = d.get("list", [])
	if typeof(list) != TYPE_ARRAY:
		return
	var known := {}
	for r in replies:
		known[r["id"]] = true
	var fresh := []
	for m in list.slice(-KEEP_REPLIES):
		if typeof(m) != TYPE_DICTIONARY:
			continue
		var r := {"id": str(m.get("id", "")).left(32), "ts": int(m.get("ts", 0)), "idea": str(m.get("idea", "")).left(32),
			"text": str(m.get("text", ""))}
		if r["id"] == "" or known.has(r["id"]) or not Chat._verify(_reply_text(Chat.my_code, r), str(m.get("sig", ""))):
			continue
		r["text"] = Chat.clean_text(r["text"]).left(REPLY_LENGTH)
		replies.append(r)
		known[r["id"]] = true
		fresh.append(r)
	if fresh.is_empty():
		return
	while replies.size() > KEEP_REPLIES:
		replies.pop_front()
	var scene := get_tree().current_scene
	if scene == null or scene.scene_file_path != Game.IDEAS_SCENE:
		unread_replies += fresh.size()
	if Chat._banner:
		Chat._banner.show_message("THE OWNER REPLIED TO YOUR IDEA!", fresh[-1]["text"], "owner", "")
	_save()
	changed.emit()


# ---------------------------------------------------------------------
#  Saving (its own file, like chat)
# ---------------------------------------------------------------------
func _save() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("ideas", "mine", mine)
	cfg.set_value("ideas", "picked", picked)
	cfg.set_value("ideas", "picked_at", picked_at)
	cfg.set_value("ideas", "told_picked", told_picked)
	cfg.set_value("ideas", "last_sent", _last_sent)
	cfg.set_value("ideas", "replies", replies)
	cfg.set_value("ideas", "unread_replies", unread_replies)
	cfg.set_value("owner", "sent_replies", sent_replies)
	cfg.set_value("owner", "inbox", inbox)
	cfg.set_value("owner", "blocked", blocked)
	cfg.save(SAVE_PATH)


func _load() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) != OK:
		return
	var a = cfg.get_value("ideas", "mine", [])
	mine = a if typeof(a) == TYPE_ARRAY else []
	a = cfg.get_value("ideas", "picked", [])
	picked = a if typeof(a) == TYPE_ARRAY else []
	picked_at = int(cfg.get_value("ideas", "picked_at", 0))
	told_picked = Chat._dict(cfg.get_value("ideas", "told_picked", {}))
	_last_sent = int(cfg.get_value("ideas", "last_sent", 0))
	a = cfg.get_value("ideas", "replies", [])
	replies = a if typeof(a) == TYPE_ARRAY else []
	unread_replies = int(cfg.get_value("ideas", "unread_replies", 0))
	sent_replies = Chat._dict(cfg.get_value("owner", "sent_replies", {}))
	inbox = Chat._dict(cfg.get_value("owner", "inbox", {}))
	blocked = Chat._dict(cfg.get_value("owner", "blocked", {}))
