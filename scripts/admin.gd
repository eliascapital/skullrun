extends Node
## ADMIN (autoload `Admin`; the screen is scripts/ui/admin_menu.gd): the owner sees
## who's playing right now and gives them things (gems, skins, packs, pets).
## elias's idea ("i want it so i can see everyone who is online and i can give
## them things"); the details are my design.
##
## It rides on FRIENDS chat's connection (scripts/chat.gd) and the owner's key
## (scripts/owner_key.gd), like IDEAS. Topics (under Chat.TOPIC_ROOT):
##   admin/ping              the owner's ADMIN screen asks "who's here?" (signed,
##                           not retained) every PING_GAP seconds while it's open.
##   admin/here/<code>       a game's answer (not retained): v, from, at, box. `box`
##                           is the name, skin, where you are, gems and clan, locked
##                           with the owner's PUBLIC key (RSA), so only the owner's
##                           device can read who's online. Games also send one when
##                           they connect. Only the owner listens to admin/here/+.
##   admin/gift/<code>       the owner's gifts to one player (retained, so a player
##                           who's offline gets them later): v, list = the last
##                           KEEP_GIFTS [{id, ts, k, w, n, sig}]. Every gift is signed,
##                           so nobody else can make one, and its id is kept in the
##                           save (`Game.admin_gifts`) so it's only given once.
##
## Gifts: "gems" (n gems), "skin" (skin id w), "pack" (opens skin pack w for free),
## "petpack" (opens the pet pack for free), "pet" (pet id w, activated), and "undo"
## (takes back gem gift w's n gems; if that gift hasn't arrived yet, it never will).
## Team skins and the admin-only pets can't be given: they stay with the team's codes.
##
## CLAN POINTS (elias: "give gems to the clan so we're first on the leader board"):
## the owner's bonus points for a clan this week, signed and retained on
## clans/bonus/<clan code>; every game's clan board adds them (Clans.bonus_points),
## past the per-player cap. They count for the week they're given in (and so for
## next week's crown), like points from playing.

const Skins = preload("res://scripts/skins.gd")
const Pets = preload("res://scripts/pets.gd")

signal changed  # the online list changed (the ADMIN screen redraws)

const SAVE_PATH := "user://skullrun_admin.cfg"
const PING_GAP := 15.0  # seconds between the ADMIN screen's "who's here?"
const ONLINE_FOR := 40  # seconds since a player's last answer that still counts as online
const ANSWER_GAP := 5  # a game answers at most this often (seconds)
const PING_AGE := 120  # a ping older than this (seconds) is ignored
const KEEP_SEEN := 400  # players remembered on the owner's device
const SEEN_DAYS := 14  # ... for this many days
const KEEP_GIFTS := 20  # gifts kept in each player's retained message
const MAX_AGE := 30 * 86400  # older gifts are ignored
const MAX_GEMS := 100000000  # one gift's most gems
const KINDS := ["gems", "skin", "pack", "petpack", "pet", "undo"]  # what a player's game accepts
const MAX_CLAN_POINTS := 100000000

var seen := {}  # owner: friend code -> {name, skin, where, gems, clan, at}
var sent := {}  # owner: friend code -> [gifts]
var clan_bonus := {}  # owner: clan code -> {wk, pts, sig}
var viewing := false  # the ADMIN screen is open (it pings)

var _ping_wait := 0.0
var _last_answer := -1000
var _last_ping_ts := -1


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_load()


func _process(delta: float) -> void:
	if not viewing or not Chat.is_owner():
		return
	_ping_wait -= delta
	if _ping_wait <= 0.0:
		ping()


static func _now() -> int:
	return int(Time.get_unix_time_from_system())


func topic_gift(code: String) -> String:
	return Chat.TOPIC_ROOT + "admin/gift/" + code


func topic_here(code: String) -> String:
	return Chat.TOPIC_ROOT + "admin/here/" + code


func topic_ping() -> String:
	return Chat.TOPIC_ROOT + "admin/ping"


## The topics Chat subscribes to (the owner also hears everyone's answers).
func topics(owner: bool) -> Array:
	var t := [topic_ping(), topic_gift(Chat.my_code)]
	if owner:
		t.append(topic_here("+"))
	return t


func on_ready(client) -> void:
	_answer(client)  # "I'm here" (an open ADMIN screen sees new players straight away)
	if Chat.is_owner():
		for code in sent:
			client.publish(topic_gift(code), _gifts_payload(code), true)
		for id in clan_bonus:
			if int(clan_bonus[id]["wk"]) >= Clans.week_now() - 1:
				client.publish(_topic_bonus(id), JSON.stringify(clan_bonus[id]).to_utf8_buffer(), true)


func on_message(rel: String, d: Dictionary) -> void:
	if rel == "admin/ping":
		_on_ping(d)
	elif rel == "admin/gift/" + Chat.my_code:
		_on_gifts(d)
	elif rel.begins_with("admin/here/") and Chat.is_owner():
		_on_here(rel.substr(11), d)


# ---------------------------------------------------------------------
#  Who's online
# ---------------------------------------------------------------------
## The owner asks every game "who's here?".
func ping() -> void:
	_ping_wait = PING_GAP
	if not Chat.is_owner() or not Chat.online():
		return
	var ts := _now()
	var msg := {"v": 1, "ts": ts, "sig": Chat._sign("aping|%d" % ts)}
	Chat._publish(topic_ping(), JSON.stringify(msg).to_utf8_buffer(), false)


func _on_ping(d: Dictionary) -> void:
	var ts := int(d.get("ts", 0))
	if ts == _last_ping_ts or absi(_now() - ts) > PING_AGE:
		return
	if not Chat._verify("aping|%d" % ts, str(d.get("sig", ""))):
		return
	_last_ping_ts = ts
	# a short random wait, so thousands of games don't all answer in the same instant
	get_tree().create_timer(randf_range(0.1, 2.0), true).timeout.connect(_answer.bind(null))


## What this game is doing right now, in a few words.
static func where_now() -> String:
	var tree := Engine.get_main_loop() as SceneTree
	var scene := tree.current_scene if tree else null
	var path := scene.scene_file_path if scene else ""
	if path == Game.LEVEL_SCENE:
		match Game.mode:
			"horde": return "THE HORDE"
			"rush": return "IRON HEART"
			"race": return "MULTIPLAYER"
			"daily": return "DAILY CHALLENGE"
			"custom", "builder": return "Own level"
		var w := Game.world_of(Game.current_level)
		var tag := "Level %d" % Game.level_number(Game.current_level)
		if w > 0:
			tag = "%s %d" % [Game.world_label(w).capitalize(), Game.level_number(Game.current_level)]
		return ("Speedrun " if Game.mode == "speedrun" else "") + tag
	if path == Game.SHOP_SCENE:
		return "Shop"
	if path == Game.EDITOR_SCENE or path == Game.MY_LEVELS_SCENE:
		return "Level editor"
	if path == Game.MULTIPLAYER_SCENE:
		return "Multiplayer lobby"
	return "Menus"


func _here_box() -> PackedByteArray:
	var clan := Clans.clan_name(Clans.clan["n"]) if Clans.in_clan() else ""
	var gems := -1 if Game.infinite_gems else Game.gem_bag
	var p := {"n": Chat.my_name().left(20), "s": Game.skin_id.left(24), "w": where_now().left(28), "g": gems,
		"c": clan.left(24), "id": Clans.clan["id"] if Clans.in_clan() else ""}
	return Chat._crypto.encrypt(Chat._public, JSON.stringify(p).to_utf8_buffer())


func _answer(only: Variant = null) -> void:
	if Game.banned or not Chat.enabled:
		return
	var now := Time.get_ticks_msec() / 1000
	if only == null and now - _last_answer < ANSWER_GAP:
		return
	_last_answer = now
	var box := _here_box()
	if box.is_empty():
		return
	var msg := {"v": 1, "from": Chat.my_code, "at": _now(), "box": Marshalls.raw_to_base64(box)}
	var payload := JSON.stringify(msg).to_utf8_buffer()
	if only != null:
		only.publish(topic_here(Chat.my_code), payload, false)
	else:
		Chat._publish(topic_here(Chat.my_code), payload, false)


func _on_here(from: String, d: Dictionary) -> void:
	if not Chat.valid_code(from) or str(d.get("from", "")) != from:
		return
	var b64 := str(d.get("box", ""))
	if b64.length() > 1000:
		return
	var raw := Marshalls.base64_to_raw(b64)
	if raw.size() != 256:
		return
	var p = JSON.parse_string(Chat._crypto.decrypt(Chat._owner_key, raw).get_string_from_utf8())
	if typeof(p) != TYPE_DICTIONARY:
		return
	var name := Net.clean_name(str(p.get("n", "")))
	var clan_id := str(p.get("id", ""))
	seen[from] = {"name": name if name != "" else "Player " + from.left(4), "skin": str(p.get("s", "")).left(24),
		"where": Chat.clean_text(str(p.get("w", ""))).left(28), "gems": int(p.get("g", 0)),
		"clan": Chat.clean_text(str(p.get("c", ""))).left(24), "clan_id": clan_id if Clans.valid_code(clan_id) else "",
		"at": _now()}
	_trim_seen()
	_changed_soon()


func is_online(code: String) -> bool:
	return seen.has(code) and _now() - int(seen[code]["at"]) <= ONLINE_FOR


## Players to list: [{code, name, skin, where, gems, clan, clan_id, at, online}],
## online ones first (newest first), then the rest of the last SEEN_DAYS days.
func players(online_only: bool) -> Array:
	var out := []
	for code in seen:
		var p: Dictionary = seen[code].duplicate()
		p["code"] = code
		p["online"] = is_online(code)
		if p["online"] or not online_only:
			out.append(p)
	out.sort_custom(func(a, b): return a["online"] and not b["online"] if a["online"] != b["online"] else int(a["at"]) > int(b["at"]))
	return out


func online_codes() -> Array:
	var out := []
	for code in seen:
		if is_online(code):
			out.append(code)
	return out


## Everyone in the owner's clan (from the clan board), the owner too.
func clan_codes() -> Array:
	var out := []
	var b := Clans.my_board()
	for m in b.get("members", []):
		out.append(str(m["code"]))
	if Clans.in_clan() and not Chat.my_code in out:
		out.append(Chat.my_code)
	return out


func _trim_seen() -> void:
	var cut := _now() - SEEN_DAYS * 86400
	for code in seen.keys():
		if int(seen[code]["at"]) < cut:
			seen.erase(code)
	if seen.size() <= KEEP_SEEN:
		return
	var codes := seen.keys()
	codes.sort_custom(func(a, b): return int(seen[a]["at"]) < int(seen[b]["at"]))
	for code in codes.slice(0, seen.size() - KEEP_SEEN):
		seen.erase(code)


var _dirty := false


func _changed_soon() -> void:
	if _dirty:
		return
	_dirty = true
	_after_messages.call_deferred()


func _after_messages() -> void:
	_dirty = false
	_save()
	changed.emit()


# ---------------------------------------------------------------------
#  Gifts
# ---------------------------------------------------------------------
static func _gift_text(code: String, g: Dictionary) -> String:
	return "agift|%s|%s|%d|%s|%s|%d" % [code, g["id"], int(g["ts"]), g["k"], g["w"], int(g["n"])]


## Can this be given? ("" = yes, otherwise why not)
static func gift_blocker(kind: String, what: String, n: int) -> String:
	match kind:
		"gems":
			return "" if n > 0 and n <= MAX_GEMS else "Pick how many gems."
		"skin":
			var s := Skins.find(what)
			if s.is_empty() or what == "classic":
				return "Pick a skin."
			return "Team skins only come from their codes." if s.has("team") else ""
		"pack":
			return "" if not Skins.find_pack(what).is_empty() else "Pick a pack."
		"petpack":
			return ""
		"undo":
			return "" if n > 0 and what != "" else "?"
		"pet":
			var p := Pets.find(what)
			if p.is_empty():
				return "Pick a pet."
			return "Admin pets are for the team only." if p.get("admin", false) else ""
	return "?"


## What a gift is, in a few words ("1,000 gems", "the Rainbow skin").
static func gift_name(kind: String, what: String, n: int) -> String:
	match kind:
		"gems":
			return "%s gems" % Skins.format_gems(n)
		"skin":
			return "the %s skin" % Skins.find(what).get("name", what)
		"pack":
			return "a free %s" % Skins.find_pack(what).get("name", what)
		"petpack":
			return "a free Pet Pack"
		"pet":
			return "the %s pet" % Pets.find(what).get("name", what)
	return "a gift"


## The owner gives something to these players. Returns "" or why not.
func give(codes: Array, kind: String, what: String, n: int) -> String:
	if not Chat.is_owner():
		return "Only the owner can do that."
	var why := gift_blocker(kind, what, n)
	if why != "":
		return why
	if codes.is_empty():
		return "Nobody to give it to!"
	if not Chat.online():
		return "Not connected yet. Try again in a moment!"
	var ts := _now()
	for code in codes:
		if not Chat.valid_code(str(code)):
			continue
		var g := {"id": Chat._new_id(), "ts": ts, "k": kind, "w": what if kind in ["skin", "pack", "pet"] else "",
			"n": n if kind == "gems" else 1}
		g["sig"] = Chat._sign(_gift_text(code, g))
		var list: Array = sent.get(code, [])
		list.append(g)
		while list.size() > KEEP_GIFTS:
			list.pop_front()
		sent[code] = list
		Chat._publish(topic_gift(code), _gifts_payload(code), true)
	_save()
	return ""


func _gifts_payload(code: String) -> PackedByteArray:
	var now := _now()
	var list := []
	for g in sent.get(code, []):
		if now - int(g["ts"]) <= MAX_AGE:
			list.append(g)
	return JSON.stringify({"v": 1, "list": list}).to_utf8_buffer()


func _on_gifts(d: Dictionary) -> void:
	var list = d.get("list", [])
	if typeof(list) != TYPE_ARRAY or Game.banned:
		return
	var now := _now()
	var got := []
	for m in list.slice(-KEEP_GIFTS):
		if typeof(m) != TYPE_DICTIONARY:
			continue
		var g := {"id": str(m.get("id", "")).left(32), "ts": int(m.get("ts", 0)), "k": str(m.get("k", "")),
			"w": str(m.get("w", "")).left(32), "n": int(m.get("n", 0))}
		if g["id"] == "" or g["id"] in Game.admin_gifts or now - g["ts"] > MAX_AGE or not g["k"] in KINDS:
			continue
		if not Chat._verify(_gift_text(Chat.my_code, g), str(m.get("sig", ""))):
			continue
		Game.admin_gifts.append(g["id"])
		var text := _undo(g) if g["k"] == "undo" else _apply(g)
		if text != "":
			got.append(text)
	if got.is_empty():
		return
	while Game.admin_gifts.size() > 300:
		Game.admin_gifts.pop_front()
	Game.save_progress()
	Sfx.play("gem")
	if Chat._banner:
		for text in got.slice(-3):
			var took: bool = text.begins_with("The owner took back")
			Chat._banner.show_message("GEMS TAKEN BACK" if took else "A GIFT FROM THE OWNER!", text, "owner", "")


## Takes back a gem gift: its gems if it came, or stops it coming.
func _undo(g: Dictionary) -> String:
	var n := clampi(int(g["n"]), 0, MAX_GEMS)
	if g["w"] in Game.admin_gifts:
		Game.gem_bag = maxi(Game.gem_bag - n, 0)
		return "The owner took back %s gems." % Skins.format_gems(n)
	Game.admin_gifts.append(g["w"])  # it never came: now it never will
	return ""


## Gives a (checked) gift. Returns what you got, for the banner, or "".
func _apply(g: Dictionary) -> String:
	var kind: String = g["k"]
	var what: String = g["w"]
	var n := clampi(int(g["n"]), 0, MAX_GEMS)
	if gift_blocker(kind, what, n if kind == "gems" else 1) != "":
		return ""
	match kind:
		"gems":
			Game.gem_bag += n
			return "You got %s gems!" % Skins.format_gems(n)
		"skin":
			if Game.owns_skin(what):
				return "You got %s (you already had it)!" % gift_name(kind, what, n)
			Game.owned_skins.append(what)
			Game.add_stat("skins")
			return "You got %s! Find it on the BOUGHT tab." % gift_name(kind, what, n)
		"pack":
			var r := Game.open_pack(what, true)
			if r.is_empty():
				return ""
			var name: String = Skins.find(r["id"]).get("name", r["id"])
			return "A free %s: you got %s!" % [Skins.find_pack(what)["name"], name] if r["new"] \
				else "A free %s: %s again, so %d gems back!" % [Skins.find_pack(what)["name"], name, r["refund"]]
		"petpack":
			var r := Game.open_pet_pack(true)
			if r.is_empty():
				return ""
			var name: String = Pets.find(r["id"]).get("name", r["id"])
			return "A free Pet Pack: you got the %s!" % name if r["new"] \
				else "A free Pet Pack: the %s again, so %d gems back!" % [name, r["refund"]]
		"pet":
			if Game.owns_pet(what):
				Game.dead_pets.erase(what)
				return "You got %s (you already had it)!" % gift_name(kind, what, n)
			Game.got_pets.erase(what)
			Game.dead_pets.erase(what)
			Game.active_pets.append(what)
			return "You got %s! It's ready in the shop's PETS tab." % gift_name(kind, what, n)
	return ""


## The owner takes back every gem gift sent to these players (that isn't taken
## back already). Returns [players, gems] taken back, or a String saying why not.
func undo_gems(codes: Array) -> Variant:
	if not Chat.is_owner():
		return "Only the owner can do that."
	if not Chat.online():
		return "Not connected yet. Try again in a moment!"
	var ts := _now()
	var who := 0
	var total := 0
	for code in codes:
		var undos := []
		for g in sent.get(code, []):
			if g["k"] == "gems" and not g.get("undone", false):
				g["undone"] = true
				var u := {"id": Chat._new_id(), "ts": ts, "k": "undo", "w": g["id"], "n": int(g["n"])}
				u["sig"] = Chat._sign(_gift_text(code, u))
				undos.append(u)
				total += int(g["n"])
		if undos.is_empty():
			continue
		who += 1
		var list: Array = sent[code]
		list.append_array(undos)
		while list.size() > KEEP_GIFTS:
			list.pop_front()
		Chat._publish(topic_gift(code), _gifts_payload(code), true)
	_save()
	if who == 0:
		return "No gem gifts to take back from them."
	return [who, total]


# ---------------------------------------------------------------------
#  Clan points
# ---------------------------------------------------------------------
func _topic_bonus(id: String) -> String:
	return Chat.TOPIC_ROOT + "clans/bonus/" + id


## The owner adds points to clans' scores this week. Returns "" or why not.
func give_clan_points(ids: Array, n: int) -> String:
	if not Chat.is_owner():
		return "Only the owner can do that."
	if n <= 0 or n > MAX_CLAN_POINTS:
		return "Pick how many points."
	if ids.is_empty():
		return "No clan to give them to!"
	if not Chat.online():
		return "Not connected yet. Try again in a moment!"
	var wk := Clans.week_now()
	for id in ids:
		if not Clans.valid_code(str(id)):
			continue
		var b: Dictionary = clan_bonus.get(id, {})
		var p := int(b.get("pts", 0)) if int(b.get("wk", -1)) == wk else 0
		p = mini(p + n, MAX_CLAN_POINTS)
		var msg := {"v": 1, "wk": wk, "pts": p, "sig": Chat._sign(Clans.bonus_text(id, wk, p))}
		clan_bonus[id] = msg
		Chat._publish(_topic_bonus(id), JSON.stringify(msg).to_utf8_buffer(), true)
		Clans.on_message("clans/bonus/" + id, msg)
	_save()
	return ""


## Gifts sent to one player (owner), newest last.
func gifts_to(code: String) -> Array:
	return sent.get(code, [])


# ---------------------------------------------------------------------
#  Saving (the owner's lists; given gift ids are in the main save)
# ---------------------------------------------------------------------
func _save() -> void:
	if seen.is_empty() and sent.is_empty() and clan_bonus.is_empty():
		return
	var cfg := ConfigFile.new()
	cfg.set_value("owner", "seen", seen)
	cfg.set_value("owner", "sent", sent)
	cfg.set_value("owner", "clan_bonus", clan_bonus)
	cfg.save(SAVE_PATH)


func _load() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) != OK:
		return
	seen = Chat._dict(cfg.get_value("owner", "seen", {}))
	sent = Chat._dict(cfg.get_value("owner", "sent", {}))
	clan_bonus = Chat._dict(cfg.get_value("owner", "clan_bonus", {}))
