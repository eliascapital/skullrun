extends Node
## LEVEL SHARE (autoload `Share`; the screen is scripts/ui/level_share_menu.gd):
## players share a level they made in the editor and get a 6-letter code; anyone
## who types the code plays it. Every week the owner picks a TOP LEVEL that every
## player sees on the LEVEL SHARE screen.
##
## It rides on FRIENDS chat (scripts/chat.gd): the same free public MQTT servers,
## the same connection, and the owner's key (scripts/owner_key.gd) for the pick.
##
## Topics (under Chat.TOPIC_ROOT):
##   share/lvl/<CODE>        the level (retained): v, code, name, by, who, at,
##                           size, level = the level file, deflated, base64.
##   share/info/<CODE>       a small card for the owner's list (retained): v,
##                           code, name, by, who, theme, at.
##   share/like/<CODE>/<friend code>  one player's LIKE (retained): v, from, like.
##   share/top               the owner's TOP LEVEL picks (retained, signed): at,
##                           list = newest first [{code, name, by, who, at, hash}],
##                           size, level = the newest pick's level itself, so
##                           nobody can swap it for another level.
##
## Kid-safe: nobody can browse other players' levels, only play a code they were
## given (or the TOP LEVEL, which the owner played before picking it). Level
## names, banners and signs go through Ideas.check_words() when shared and again
## when a level comes in. `who` is Ideas.who_of(friend code), so the maker's game
## knows "that's mine!" when its level is picked.
##
## The limit: public MQTT servers keep retained messages while they run but may
## forget them. Your game sends your shared levels again whenever it connects, so a
## code works as long as its maker comes back online now and then.

const LevelData = preload("res://scripts/level_data.gd")

signal changed  # something on the LEVEL SHARE screen changed
signal fetched(code: String, why: String)  # a code's level came in ("" = OK) or didn't

const SAVE_PATH := "user://skullrun_share.cfg"
const DIR := "user://shared_levels"
const CODE_LENGTH := 6
const MAX_PAYLOAD := 120000  # bytes in one message
const MAX_TEXT := 200000  # the biggest level file (unpacked)
const MAX_WIDTH := 1200
const MAX_HEIGHT := 40
const KEEP_MINE := 30  # your shared levels (sent again on every connect)
const KEEP_PLAYED := 40
const KEEP_INFOS := 400  # the owner's list
const KEEP_TOP := 8  # picks kept in share/top
const FETCH_TIME := 8.0  # seconds to wait for a code's level
const SHARE_GAP := 20  # seconds between two shares
const WEEK := 7 * 86400
const NOT_SHARED := "$&@"  # story-only map characters never travel (the collab picture, Griselda, horde spots)

var mine := {}  # level file path -> {code, at, name, level, size}
var likes := {}  # code -> {friend code: true}: likes on your levels (and, for the owner, everyone's)
var played := {}  # code -> {code, name, by, theme, at, liked}
var top := {}  # the verified share/top: {at, list, size, level}
var told_top := {}  # "code|at" -> true: "your level is the TOP LEVEL!" already shown
var infos := {}  # owner only: code -> {code, name, by, who, theme, at, hidden}
var _waiting := {}  # code -> seconds left
var _last_share := -1000


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	DirAccess.make_dir_recursive_absolute(DIR)
	_load()


func _process(delta: float) -> void:
	for code in _waiting.keys():
		_waiting[code] -= delta
		if _waiting[code] <= 0.0:
			_waiting.erase(code)
			fetched.emit(code, "No level has that code. Check it and try again!")


static func topic_lvl(code: String) -> String:
	return Chat.TOPIC_ROOT + "share/lvl/" + code


static func topic_info(code: String) -> String:
	return Chat.TOPIC_ROOT + "share/info/" + code


static func topic_like(code: String, from: String) -> String:
	return Chat.TOPIC_ROOT + "share/like/" + code + "/" + from


static func topic_top() -> String:
	return Chat.TOPIC_ROOT + "share/top"


## The topics Chat subscribes to when it connects.
func topics(owner: bool) -> Array:
	var t := [topic_top()]
	if owner:
		t.append(topic_info("+"))
		t.append(topic_like("+", "+"))
	else:
		for path in mine:
			t.append(topic_like(mine[path]["code"], "+"))
	return t


static func valid_code(code: String) -> bool:
	if code.length() != CODE_LENGTH:
		return false
	for ch in code:
		if not Chat.CODE_CHARS.contains(ch):
			return false
	return true


## What a player typed, as a code (upper case, spaces and dashes dropped).
static func read_code(text: String) -> String:
	var out := ""
	for ch in text.to_upper():
		if Chat.CODE_CHARS.contains(ch):
			out += ch
	return out


func _new_code() -> String:
	var code := ""
	for i in CODE_LENGTH:
		code += Chat.CODE_CHARS[randi() % Chat.CODE_CHARS.length()]
	return code


static func file_of(code: String) -> String:
	return DIR.path_join(code + ".txt")


func code_of(path: String) -> String:
	return str(mine[path]["code"]) if mine.has(path) else ""


func like_count(code: String) -> int:
	var n := 0
	for from in likes.get(code, {}):
		if likes[code][from]:
			n += 1
	return n


# ---------------------------------------------------------------------
#  Packing a level (and checking one)
# ---------------------------------------------------------------------
static func pack(text: String) -> String:
	return Marshalls.raw_to_base64(text.to_utf8_buffer().compress(FileAccess.COMPRESSION_DEFLATE))


static func unpack(b64: String, size: int) -> String:
	if size <= 0 or size > MAX_TEXT or b64.length() > MAX_PAYLOAD:
		return ""
	var raw := Marshalls.base64_to_raw(b64)
	if raw.is_empty():
		return ""
	var out := raw.decompress(size, FileAccess.COMPRESSION_DEFLATE)
	return out.get_string_from_utf8() if out.size() == size else ""


## Cleans a level's text (only known map characters, a known theme, a sane size,
## kind words). Returns {text, name} or {why}.
static func clean_level(text: String) -> Dictionary:
	var tmp := "user://share_check.txt"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		return {"why": "Couldn't read that level."}
	f.store_string(text)
	f.close()
	var data := LevelData.load_level(tmp)
	DirAccess.remove_absolute(tmp)
	var grid: Array = data["grid"]
	if grid.is_empty() or grid.size() > MAX_HEIGHT or int(data["width"]) > MAX_WIDTH:
		return {"why": "That level is too big to share."}
	var has_start := false
	var has_exit := false
	var rows := []
	for row in grid:
		var r := ""
		for ch in str(row):
			r += "." if NOT_SHARED.contains(ch) or not LevelData.KNOWN_CHARS.contains(ch) else ch
		has_start = has_start or r.contains("P")
		has_exit = has_exit or r.contains("E")
		rows.append(r)
	if not has_start or not has_exit:
		return {"why": "A level needs a start and an exit."}
	var name := Chat.clean_text(str(data["name"])).left(40)
	if name == "":
		name = "My Level"
	var theme := str(data["theme"])
	if not Config.THEMES.has(theme):
		theme = Config.DEFAULT_THEME
	var abilities := []
	for a in str(data["abilities"]).split(" ", false):
		if a.length() <= 12 and abilities.size() < 10 and RegEx.create_from_string("^[a-z]+$").search(a):
			abilities.append(a)
	var banner := Chat.clean_text(str(data["banner"]))
	var signs := {}
	var words := [name, banner]
	for n in data["signs"]:
		var s := str(data["signs"][n]).left(200)
		signs[n] = s
		words.append(s.replace("\n", " "))
	for w in words:
		if Ideas.check_words(str(w)) != "":
			return {"why": "Your level's name, banner or signs need kinder words!"}
	var info := {"name": name, "theme": theme, "abilities": " ".join(abilities), "banner": banner, "signs": signs}
	return {"text": LevelData.to_text(info, rows), "name": name, "theme": theme}


# ---------------------------------------------------------------------
#  Sharing your level
# ---------------------------------------------------------------------
## Shares (or shares again, after you changed it) a level you made.
## Returns {code} or {why}.
func share_level(path: String) -> Dictionary:
	if not Chat.online():
		return {"why": "Not connected yet. Try again in a moment!"}
	var wait := _last_share + SHARE_GAP - int(Time.get_unix_time_from_system())
	if wait > 0:
		return {"why": "Wait %d s before sharing again." % wait}
	var c := clean_level(FileAccess.get_file_as_string(path))
	if c.has("why"):
		return c
	var code := code_of(path)
	if code == "":
		code = _new_code()
		Chat.watch(topic_like(code, "+"))
	var now := int(Time.get_unix_time_from_system())
	var text: String = c["text"]
	mine[path] = {"code": code, "at": now, "name": c["name"], "theme": c["theme"], "level": pack(text),
		"size": text.to_utf8_buffer().size()}
	while mine.size() > KEEP_MINE:
		var oldest := ""
		for p in mine:
			if oldest == "" or int(mine[p]["at"]) < int(mine[oldest]["at"]):
				oldest = p
		mine.erase(oldest)
	_last_share = now
	_send_mine(path)
	_keep_file(code, text)
	Game.add_stat("shared")  # for ACHIEVEMENTS
	Game.save_progress()
	_save()
	changed.emit()
	return {"code": code}


func _send_mine(path: String, only: Variant = null) -> void:
	var m: Dictionary = mine[path]
	var who := Ideas.who_of(Chat.my_code)
	var lvl := {"v": 1, "code": m["code"], "name": m["name"], "by": Chat.my_name(), "who": who, "at": m["at"],
		"size": m["size"], "level": m["level"]}
	var info := {"v": 1, "code": m["code"], "name": m["name"], "by": Chat.my_name(), "who": who,
		"theme": m.get("theme", Config.DEFAULT_THEME), "at": m["at"]}
	for pair in [[topic_lvl(m["code"]), lvl], [topic_info(m["code"]), info]]:
		var payload := JSON.stringify(pair[1]).to_utf8_buffer()
		if only != null:
			only.publish(pair[0], payload, true)
		else:
			Chat._publish(pair[0], payload, true)


## A chat server said yes: send our shared levels again (it may have forgotten them).
func on_ready(client) -> void:
	for path in mine:
		_send_mine(path, client)
	if Chat.is_owner() and not top.is_empty():
		client.publish(topic_top(), _top_payload(), true)


# ---------------------------------------------------------------------
#  Playing a code
# ---------------------------------------------------------------------
## Asks the servers for a code's level; `fetched` says how it went.
func fetch(code: String) -> String:
	code = read_code(code)
	if not valid_code(code):
		return "A code has %d letters and numbers." % CODE_LENGTH
	if not Chat.online():
		return "Not connected yet. Try again in a moment!"
	_waiting[code] = FETCH_TIME
	Chat.watch(topic_lvl(code))
	return ""


func has_level(code: String) -> bool:
	return FileAccess.file_exists(file_of(code))


func _keep_file(code: String, text: String) -> void:
	var f := FileAccess.open(file_of(code), FileAccess.WRITE)
	if f:
		f.store_string(text)
		f.close()


func play(code: String) -> void:
	if has_level(code):
		Game.play_shared(file_of(code))


func on_message(rel: String, d: Dictionary) -> void:
	var parts := rel.split("/")
	if rel == "share/top":
		_on_top(d)
	elif parts.size() == 3 and parts[1] == "lvl" and valid_code(parts[2]):
		_on_level(parts[2], d)
	elif parts.size() == 3 and parts[1] == "info" and valid_code(parts[2]) and Chat.is_owner():
		_on_info(parts[2], d)
	elif parts.size() == 4 and parts[1] == "like" and valid_code(parts[2]) and Chat.valid_code(parts[3]):
		_on_like(parts[2], parts[3], d)


func _on_level(code: String, d: Dictionary) -> void:
	if not _waiting.has(code) or str(d.get("code", "")) != code:
		return
	_waiting.erase(code)
	var text := unpack(str(d.get("level", "")), int(d.get("size", 0)))
	var c := clean_level(text) if text != "" else {"why": "That level didn't come through. Try again!"}
	if c.has("why"):
		fetched.emit(code, c["why"])
		return
	_keep_file(code, c["text"])
	var by := Net.clean_name(str(d.get("by", "")))
	var old: Dictionary = played.get(code, {})
	played[code] = {"code": code, "name": c["name"], "by": by if by != "" else "a player", "theme": c["theme"],
		"at": int(Time.get_unix_time_from_system()), "liked": old.get("liked", false)}
	_trim_played()
	_save()
	changed.emit()
	fetched.emit(code, "")


func _trim_played() -> void:
	while played.size() > KEEP_PLAYED:
		var oldest := ""
		for c in played:
			if oldest == "" or int(played[c]["at"]) < int(played[oldest]["at"]):
				oldest = c
		played.erase(oldest)


## Played levels, the last one played first.
func played_list() -> Array:
	var out := played.values()
	out.sort_custom(func(a, b): return int(a["at"]) > int(b["at"]))
	return out


## Your shared levels (that still exist), newest first: [{path, code, name, at}].
func mine_list() -> Array:
	var out := []
	for path in mine:
		var m: Dictionary = mine[path].duplicate()
		m["path"] = path
		out.append(m)
	out.sort_custom(func(a, b): return int(a["at"]) > int(b["at"]))
	return out


# ---------------------------------------------------------------------
#  Likes
# ---------------------------------------------------------------------
func like(code: String, on: bool) -> void:
	if not played.has(code) or not Chat.online():
		return
	played[code]["liked"] = on
	var payload := JSON.stringify({"v": 1, "from": Chat.my_code, "like": on}).to_utf8_buffer()
	Chat._publish(topic_like(code, Chat.my_code), payload, true)
	_save()
	changed.emit()


func _on_like(code: String, from: String, d: Dictionary) -> void:
	if str(d.get("from", "")) != from:
		return
	var mine_code := false
	for path in mine:
		if mine[path]["code"] == code:
			mine_code = true
	if not mine_code and not Chat.is_owner():
		return
	var on: bool = d.get("like", false) == true
	var l: Dictionary = likes.get(code, {})
	if l.get(from, false) == on:
		return
	l[from] = on
	likes[code] = l
	_save()
	changed.emit()


# ---------------------------------------------------------------------
#  The weekly TOP LEVEL
# ---------------------------------------------------------------------
## The current TOP LEVEL ({} if none yet).
func top_level() -> Dictionary:
	if top.is_empty() or (top["list"] as Array).is_empty():
		return {}
	return top["list"][0]


## True while the newest pick is less than a week old.
func top_is_fresh() -> bool:
	var t := top_level()
	return not t.is_empty() and int(Time.get_unix_time_from_system()) - int(t["at"]) < WEEK


static func _top_text(at: int, list: Array, level: String) -> String:
	var lines := ["top|%d" % at]
	for t in list:
		lines.append("%s|%s|%s|%s|%d|%s" % [t["code"], t["name"], t["by"], t["who"], int(t["at"]), t["hash"]])
	lines.append(level)
	return "\n".join(lines)


func _on_top(d: Dictionary) -> void:
	var at := int(d.get("at", 0))
	var list = d.get("list", [])
	if typeof(list) != TYPE_ARRAY or list.is_empty() or list.size() > KEEP_TOP:
		return
	if not top.is_empty() and at <= int(top["at"]):
		return
	var clean := []
	for t in list:
		if typeof(t) != TYPE_DICTIONARY:
			return
		clean.append({"code": str(t.get("code", "")), "name": str(t.get("name", "")), "by": str(t.get("by", "")),
			"who": str(t.get("who", "")), "at": int(t.get("at", 0)), "hash": str(t.get("hash", ""))})
	var level := str(d.get("level", ""))
	if not Chat._verify(_top_text(at, clean, level), str(d.get("sig", ""))):
		return
	var text := unpack(level, int(d.get("size", 0)))
	if text == "" or text.sha256_text() != clean[0]["hash"] or not valid_code(clean[0]["code"]):
		return
	top = {"at": at, "list": clean, "size": int(d.get("size", 0)), "level": level}
	var code: String = clean[0]["code"]
	_keep_file(code, text)  # the picked level itself, exactly as the owner played it
	var key := "%s|%d" % [code, int(clean[0]["at"])]
	if clean[0]["who"] == Ideas.who_of(Chat.my_code) and not told_top.has(key):
		told_top[key] = true
		Game.add_stat("top_level")  # for ACHIEVEMENTS
		Game.save_progress()
		if Chat._banner:
			Chat._banner.show_message("YOUR LEVEL IS THE TOP LEVEL!", clean[0]["name"], "owner", "")
	_save()
	changed.emit()


## The owner: makes a level (that the owner has played) this week's TOP LEVEL.
## Returns "" or why not.
func pick_top(code: String) -> String:
	if not Chat.is_owner():
		return "Only the owner can do that."
	if not has_level(code) or not played.has(code):
		return "Play it first!"
	if not Chat.online():
		return "Not connected yet. Try again in a moment!"
	var text := FileAccess.get_file_as_string(file_of(code))
	var info: Dictionary = infos.get(code, {})
	var now := int(Time.get_unix_time_from_system())
	var pick := {"code": code, "name": str(played[code]["name"]), "by": str(played[code]["by"]),
		"who": str(info.get("who", "")), "at": now, "hash": text.sha256_text()}
	var list: Array = [pick]
	for t in top.get("list", []):
		if t["code"] != code and list.size() < KEEP_TOP:
			list.append(t)
	top = {"at": maxi(now, int(top.get("at", 0)) + 1), "list": list, "size": text.to_utf8_buffer().size(),
		"level": pack(text)}
	Chat._publish(topic_top(), _top_payload(), true)
	_save()
	changed.emit()
	return ""


func _top_payload() -> PackedByteArray:
	var sig := Chat._sign(_top_text(int(top["at"]), top["list"], str(top["level"])))
	return JSON.stringify({"v": 1, "at": top["at"], "list": top["list"], "size": top["size"], "level": top["level"],
		"sig": sig}).to_utf8_buffer()


## The owner's list of shared levels: most liked first, then newest.
func owner_list(hidden: bool) -> Array:
	var out := []
	for code in infos:
		if bool(infos[code].get("hidden", false)) == hidden:
			var i: Dictionary = infos[code].duplicate()
			i["likes"] = like_count(code)
			out.append(i)
	out.sort_custom(func(a, b): return a["likes"] > b["likes"] if a["likes"] != b["likes"] else int(a["at"]) > int(b["at"]))
	return out


func set_hidden(code: String, on: bool) -> void:
	if infos.has(code):
		infos[code]["hidden"] = on
		_save()
		changed.emit()


func _on_info(code: String, d: Dictionary) -> void:
	if str(d.get("code", "")) != code:
		return
	var name := Chat.clean_text(str(d.get("name", ""))).left(40)
	if name == "" or Ideas.check_words(name) != "":
		return
	var by := Net.clean_name(str(d.get("by", "")))
	var old: Dictionary = infos.get(code, {})
	infos[code] = {"code": code, "name": name, "by": by if by != "" else "a player",
		"who": str(d.get("who", "")).left(32), "theme": str(d.get("theme", "")).left(20),
		"at": int(d.get("at", 0)), "hidden": old.get("hidden", false)}
	while infos.size() > KEEP_INFOS:
		var oldest := ""
		for c in infos:
			if oldest == "" or int(infos[c]["at"]) < int(infos[oldest]["at"]):
				oldest = c
		infos.erase(oldest)
	_save()
	changed.emit()


# ---------------------------------------------------------------------
#  Saving (its own file, like chat and ideas)
# ---------------------------------------------------------------------
func _save() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("share", "mine", mine)
	cfg.set_value("share", "likes", likes)
	cfg.set_value("share", "played", played)
	cfg.set_value("share", "top", top)
	cfg.set_value("share", "told_top", told_top)
	cfg.set_value("owner", "infos", infos)
	cfg.save(SAVE_PATH)


func _load() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) != OK:
		return
	mine = Chat._dict(cfg.get_value("share", "mine", {}))
	likes = Chat._dict(cfg.get_value("share", "likes", {}))
	played = Chat._dict(cfg.get_value("share", "played", {}))
	top = Chat._dict(cfg.get_value("share", "top", {}))
	told_top = Chat._dict(cfg.get_value("share", "told_top", {}))
	infos = Chat._dict(cfg.get_value("owner", "infos", {}))
