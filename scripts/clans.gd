extends Node
## CLANS (autoload `Clans`; the screen is scripts/ui/clans_menu.gd): players make
## or join a team, every gem they win playing is a point for it, and the clan with
## the most points last week wears the crown this week.
##
## No server of our own: it rides on FRIENDS chat's connection (scripts/chat.gd),
## the same free public MQTT servers. Every player in a clan keeps ONE retained
## message on clans/m/<friend code> (under Chat.TOPIC_ROOT):
##   v, from, name (username), clan (clan code), n [first word, second word],
##   c (colour), i (icon), by (who made it), wk (the week of pts), pts, prev
## and every game listens to clans/m/+ and adds them up (`board()`). Leaving sends
## clan "" so the others drop you. Each game sends its message again when a server
## connects, in case the server forgot it.
##
## Kid-safe: clan names are picked from two word lists (FIRST, SECOND), never
## typed, and a message only carries the word numbers, so nobody can put a rude
## name on the board.
##
## Weeks start on Monday (UTC). Points: the gems you win in levels, THE HORDE and
## IRON HEART (Game.complete_level, add_horde_gems, finish_rush call add_points),
## not codes, the shop, the wheel or achievements. Switching clans starts your
## points again at 0, so you can't carry them to the winning side. MAX_WEEK_POINTS
## caps one player's week, so one edited save can't win alone.

signal changed  # the board or your clan changed (the CLANS screen redraws)

const SAVE_PATH := "user://skullrun_clan.cfg"
const WEEK := 604800
const MONDAY := 3 * 86400  # 1 Jan 1970 was a Thursday: this makes weeks start on Monday 00:00
const MAX_MEMBERS := 30
const MAX_WEEK_POINTS := 15000  # more than a big week of real play (a whole run of the game is ~4,000 with ranks)
const KEEP_WEEKS := 4  # a member not seen for this many weeks isn't listed
const CODE_LENGTH := 6

const FIRST := [
	"Brave", "Sneaky", "Spooky", "Mighty", "Lucky", "Speedy", "Shadow", "Golden",
	"Rocket", "Thunder", "Silly", "Frosty", "Fiery", "Cosmic", "Jolly", "Iron",
]
const SECOND := [
	"Bones", "Skulls", "Ghosts", "Bats", "Dragons", "Wolves", "Knights", "Ninjas",
	"Pumpkins", "Ravens", "Wizards", "Goblins", "Rockets", "Owls", "Sharks", "Robots",
]
const COLORS := [
	Color("e63946"), Color("ff9f43"), Color("ffd166"), Color("5ef2c2"),
	Color("6cb4ff"), Color("9b5de5"), Color("f15bb5"), Color("ece4d0"),
]
const ICONS := ["skull", "crown", "flame", "star", "bolt", "moon", "bone", "heart"]

var clan := {}  # yours, or {}: {id, n: [a, b], c, i, by}
var week := 0  # the week `pts` is for
var pts := 0  # your points this week
var prev := 0  # your points last week
var members := {}  # friend code -> {name, clan, n, c, i, by, wk, pts, prev} (you too)
var told_crown := 0  # the last week "YOUR CLAN WON!" was shown
var bonus := {}  # clan code -> {wk, pts}: the owner's bonus points (ADMIN, signed, on clans/bonus/<code>)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_load()
	_roll()


static func week_now() -> int:
	return int((int(Time.get_unix_time_from_system()) + MONDAY) / WEEK)


## Seconds until the next week starts (and the crown moves).
static func seconds_left() -> int:
	var now := int(Time.get_unix_time_from_system())
	return (week_now() + 1) * WEEK - MONDAY - now


static func clan_name(n: Array) -> String:
	if n.size() != 2:
		return "?"
	return "%s %s" % [FIRST[clampi(int(n[0]), 0, FIRST.size() - 1)], SECOND[clampi(int(n[1]), 0, SECOND.size() - 1)]]


static func valid_code(code: String) -> bool:
	if code.length() != CODE_LENGTH:
		return false
	for ch in code:
		if not ch in Chat.CODE_CHARS:
			return false
	return true


func in_clan() -> bool:
	return not clan.is_empty()


func topics() -> Array:
	return [Chat.TOPIC_ROOT + "clans/m/+", Chat.TOPIC_ROOT + "clans/bonus/+"]


## A new week: this week's points become last week's.
func _roll() -> void:
	var now := week_now()
	if week == now:
		return
	prev = pts if week == now - 1 else 0
	pts = 0
	week = now


# ---------------------------------------------------------------------
#  Points
# ---------------------------------------------------------------------
func add_points(n: int) -> void:
	if not in_clan() or n <= 0 or Game.banned:
		return
	_roll()
	pts = mini(pts + n, MAX_WEEK_POINTS)
	_publish_me()
	_save()
	changed.emit()


# ---------------------------------------------------------------------
#  Making, joining and leaving
# ---------------------------------------------------------------------
## Makes a new clan (you're in it, starting at 0 points). Returns its code.
func create(a: int, b: int, c: int, i: int) -> String:
	var code := ""
	for k in CODE_LENGTH:
		code += Chat.CODE_CHARS[randi() % Chat.CODE_CHARS.length()]
	_set_clan({"id": code, "n": [clampi(a, 0, FIRST.size() - 1), clampi(b, 0, SECOND.size() - 1)],
		"c": clampi(c, 0, COLORS.size() - 1), "i": clampi(i, 0, ICONS.size() - 1), "by": Chat.my_code})
	return code


## Joins a clan someone else made. Returns "" or why not.
func join(text: String) -> String:
	var code := text.strip_edges().to_upper().replace(" ", "").replace("-", "")
	if not valid_code(code):
		return "A clan code has %d letters and numbers." % CODE_LENGTH
	if in_clan() and clan["id"] == code:
		return "You're already in that clan!"
	var info := {}
	for b in board():
		if b["id"] == code:
			info = b
	if info.is_empty():
		return "No clan with that code yet. Is a player from it online?" if Chat.online() \
			else "Not connected yet. Try again in a moment!"
	if info["members"].size() >= MAX_MEMBERS:
		return "That clan is full (%d players)." % MAX_MEMBERS
	_set_clan({"id": code, "n": info["n"], "c": info["c"], "i": info["i"], "by": info["by"]})
	return ""


func leave() -> void:
	if not in_clan():
		return
	clan = {}
	pts = 0
	prev = 0
	_publish_me()
	members.erase(Chat.my_code)
	_save()
	changed.emit()


func _set_clan(c: Dictionary) -> void:
	clan = c
	pts = 0  # a new clan: your points start again
	prev = 0
	week = week_now()
	Game.best_stat("clan_joined", 1)  # for ACHIEVEMENTS
	Game.save_progress()
	_publish_me()
	_save()
	changed.emit()


# ---------------------------------------------------------------------
#  Sending and receiving
# ---------------------------------------------------------------------
func _my_message() -> Dictionary:
	if not in_clan():
		return {"v": 1, "from": Chat.my_code, "clan": ""}
	return {"v": 1, "from": Chat.my_code, "name": Chat.my_name(), "clan": clan["id"], "n": clan["n"],
		"c": clan["c"], "i": clan["i"], "by": clan["by"], "wk": week, "pts": pts, "prev": prev}


func _publish_me(only: Variant = null) -> void:
	var m := _my_message()
	var payload := JSON.stringify(m).to_utf8_buffer()
	var topic := Chat.TOPIC_ROOT + "clans/m/" + Chat.my_code
	if only != null:
		only.publish(topic, payload, true)
	else:
		Chat._publish(topic, payload, true)
	if in_clan():
		members[Chat.my_code] = _clean(m)


## A chat server said yes: send our message again (in case it forgot it).
func on_ready(client) -> void:
	_roll()
	if in_clan():
		_publish_me(client)


## What the owner signs for a clan's bonus points (scripts/admin.gd sends it).
static func bonus_text(id: String, wk: int, p: int) -> String:
	return "cbonus|%s|%d|%d" % [id, wk, p]


func _on_bonus(id: String, d: Dictionary) -> void:
	var wk := int(d.get("wk", 0))
	var p := int(d.get("pts", 0))
	if not valid_code(id) or p < 0 or wk < week_now() - 1 or wk > week_now() + 1:
		return
	if not Chat._verify(bonus_text(id, wk, p), str(d.get("sig", ""))):
		return
	bonus[id] = {"wk": wk, "pts": p}
	_changed_soon()


## The owner's bonus for a clan [this week, last week].
func bonus_points(id: String, now: int) -> Array:
	var b: Dictionary = bonus.get(id, {})
	if b.is_empty():
		return [0, 0]
	if int(b["wk"]) == now:
		return [int(b["pts"]), 0]
	if int(b["wk"]) == now - 1:
		return [0, int(b["pts"])]
	return [0, 0]


func on_message(rel: String, d: Dictionary) -> void:
	if rel.begins_with("clans/bonus/"):
		_on_bonus(rel.substr(12), d)
		return
	if not rel.begins_with("clans/m/"):
		return
	var from := rel.substr(8)
	if not Chat.valid_code(from) or str(d.get("from", "")) != from or from == Chat.my_code:
		return
	if str(d.get("clan", "")) == "":
		if members.erase(from):
			_changed_soon()
		return
	var m := _clean(d)
	if m.is_empty():
		return
	members[from] = m
	_changed_soon()


## A clean copy of a member message, or {} if it isn't one.
static func _clean(d: Dictionary) -> Dictionary:
	var id := str(d.get("clan", ""))
	var n = d.get("n", [])
	if not valid_code(id) or typeof(n) != TYPE_ARRAY or n.size() != 2:
		return {}
	var by := str(d.get("by", ""))
	var name := Net.clean_name(str(d.get("name", "")))
	return {"name": name if name != "" else "Skull", "clan": id,
		"n": [clampi(int(n[0]), 0, FIRST.size() - 1), clampi(int(n[1]), 0, SECOND.size() - 1)],
		"c": clampi(int(d.get("c", 0)), 0, COLORS.size() - 1), "i": clampi(int(d.get("i", 0)), 0, ICONS.size() - 1),
		"by": by if Chat.valid_code(by) else "", "wk": int(d.get("wk", 0)),
		"pts": clampi(int(d.get("pts", 0)), 0, MAX_WEEK_POINTS), "prev": clampi(int(d.get("prev", 0)), 0, MAX_WEEK_POINTS)}


# Many retained messages arrive at once when a server connects: redraw once.
var _dirty := false


func _changed_soon() -> void:
	if _dirty:
		return
	_dirty = true
	_after_messages.call_deferred()


func _after_messages() -> void:
	_dirty = false
	_check_crown()
	_save()
	changed.emit()


# ---------------------------------------------------------------------
#  The board
# ---------------------------------------------------------------------
## A member's points [this week, last week], from their message.
static func _points(m: Dictionary, now: int) -> Array:
	var wk := int(m["wk"])
	if wk == now:
		return [int(m["pts"]), int(m["prev"])]
	if wk == now - 1:
		return [0, int(m["pts"])]
	return [0, 0]


## Every clan seen: [{id, n, c, i, by, name, members: [{code, name, week, last}],
## week, last}], most points this week first.
func board() -> Array:
	var now := week_now()
	var clans := {}
	for code in members:
		var m: Dictionary = members[code]
		if code != Chat.my_code and int(m["wk"]) < now - KEEP_WEEKS:
			continue
		var id: String = m["clan"]
		if not clans.has(id):
			clans[id] = {"id": id, "n": m["n"], "c": m["c"], "i": m["i"], "by": m["by"], "members": [], "week": 0, "last": 0}
		var b: Dictionary = clans[id]
		if code == b["by"] or code == m["by"] and b["by"] == "":
			# the maker's message says what the clan looks like
			b["n"] = m["n"]
			b["c"] = m["c"]
			b["i"] = m["i"]
		var p := _points(m, now)
		b["members"].append({"code": code, "name": m["name"], "week": p[0], "last": p[1]})
		b["week"] += p[0]
		b["last"] += p[1]
	var out := clans.values()
	for b in out:
		b["name"] = clan_name(b["n"])
		var extra := bonus_points(b["id"], now)  # the owner's bonus (ADMIN)
		b["bonus"] = extra[0]
		b["week"] += extra[0]
		b["last"] += extra[1]
		b["members"].sort_custom(func(x, y): return x["week"] > y["week"] if x["week"] != y["week"] else x["name"] < y["name"])
	out.sort_custom(func(x, y): return x["week"] > y["week"] if x["week"] != y["week"] else x["id"] < y["id"])
	return out


## The clan with the most points last week (it wears the crown), or "".
func top_clan() -> String:
	var best := ""
	var most := 0
	for b in board():
		if b["last"] > most or b["last"] == most and most > 0 and b["id"] < best:
			best = b["id"]
			most = b["last"]
	return best


func has_crown() -> bool:
	return in_clan() and top_clan() == clan["id"]


## Your clan on the board (or {} if nobody's message has come in yet).
func my_board() -> Dictionary:
	if not in_clan():
		return {}
	for b in board():
		if b["id"] == clan["id"]:
			return b
	return {}


func _check_crown() -> void:
	var now := week_now()
	if told_crown == now or not has_crown():
		return
	told_crown = now
	Game.add_stat("clan_crowns")  # for ACHIEVEMENTS
	Game.save_progress()
	_save()
	if Chat._banner:
		Chat._banner.show_message("YOUR CLAN WON THE WEEK!", "%s wear the crown this week!" % clan_name(clan["n"]), "owner", "")


## What MULTIPLAYER shows next to your name (Net sends it inside the hello).
func tag() -> Dictionary:
	if not in_clan():
		return {}
	return {"n": clan["n"], "c": clan["c"], "i": clan["i"], "crown": has_crown()}


static func clean_tag(v) -> Dictionary:
	if typeof(v) != TYPE_DICTIONARY:
		return {}
	var n = v.get("n", [])
	if typeof(n) != TYPE_ARRAY or n.size() != 2:
		return {}
	return {"n": [clampi(int(n[0]), 0, FIRST.size() - 1), clampi(int(n[1]), 0, SECOND.size() - 1)],
		"c": clampi(int(v.get("c", 0)), 0, COLORS.size() - 1), "i": clampi(int(v.get("i", 0)), 0, ICONS.size() - 1),
		"crown": bool(v.get("crown", false))}


# ---------------------------------------------------------------------
#  The badge: a shield in the clan's colour with its icon, a crown on top
#  for last week's winner.
# ---------------------------------------------------------------------
static func draw_badge(ci: CanvasItem, at: Vector2, r: float, c: int, i: int, crown := false) -> void:
	var col: Color = COLORS[clampi(c, 0, COLORS.size() - 1)]
	var ink := Color("1c1c1e")
	var shield := PackedVector2Array([
		at + Vector2(-r, -r * 0.9), at + Vector2(r, -r * 0.9), at + Vector2(r, r * 0.05),
		at + Vector2(r * 0.6, r * 0.65), at + Vector2(0, r), at + Vector2(-r * 0.6, r * 0.65), at + Vector2(-r, r * 0.05),
	])
	var outline := PackedVector2Array()
	for p in shield:
		outline.append(at + (p - at) * 1.14)
	ci.draw_colored_polygon(outline, ink)
	ci.draw_colored_polygon(shield, col)
	ci.draw_colored_polygon(PackedVector2Array([shield[0], shield[1], at + Vector2(r, -r * 0.6), at + Vector2(-r, -r * 0.6)]),
		col.lightened(0.3))
	draw_icon(ci, ICONS[clampi(i, 0, ICONS.size() - 1)], at + Vector2(0, r * 0.02), r * 0.55, ink, col)
	if crown:
		var top := at + Vector2(0, -r * 1.05)
		var w := r * 0.8
		var pts := PackedVector2Array([
			top + Vector2(-w, 0), top + Vector2(-w, -w * 0.85), top + Vector2(-w * 0.5, -w * 0.35),
			top + Vector2(0, -w * 1.05), top + Vector2(w * 0.5, -w * 0.35), top + Vector2(w, -w * 0.85), top + Vector2(w, 0),
		])
		var big := PackedVector2Array()
		for p in pts:
			big.append(top + (p - top) * 1.25 + Vector2(0, w * 0.1))
		ci.draw_colored_polygon(big, ink)
		ci.draw_colored_polygon(pts, Config.COLOR_GOLD)
		ci.draw_circle(top + Vector2(0, -w * 0.3), w * 0.16, Color("e63946"))


static func draw_icon(ci: CanvasItem, kind: String, at: Vector2, s: float, ink: Color, bg: Color) -> void:
	match kind:
		"skull":
			ci.draw_circle(at + Vector2(0, -s * 0.15), s * 0.7, ink)
			ci.draw_rect(Rect2(at + Vector2(-s * 0.4, s * 0.2), Vector2(s * 0.8, s * 0.55)), ink)
			ci.draw_circle(at + Vector2(-s * 0.28, -s * 0.15), s * 0.2, bg)
			ci.draw_circle(at + Vector2(s * 0.28, -s * 0.15), s * 0.2, bg)
			ci.draw_rect(Rect2(at + Vector2(-s * 0.05, s * 0.4), Vector2(s * 0.1, s * 0.35)), bg)
		"crown":
			ci.draw_colored_polygon(PackedVector2Array([
				at + Vector2(-s * 0.8, s * 0.55), at + Vector2(-s * 0.8, -s * 0.5), at + Vector2(-s * 0.4, 0),
				at + Vector2(0, -s * 0.7), at + Vector2(s * 0.4, 0), at + Vector2(s * 0.8, -s * 0.5), at + Vector2(s * 0.8, s * 0.55)]), ink)
		"flame":
			ci.draw_colored_polygon(PackedVector2Array([
				at + Vector2(0, -s * 0.9), at + Vector2(s * 0.3, -s * 0.35), at + Vector2(s * 0.6, -s * 0.5),
				at + Vector2(s * 0.65, s * 0.3), at + Vector2(s * 0.3, s * 0.75), at + Vector2(-s * 0.3, s * 0.75),
				at + Vector2(-s * 0.65, s * 0.3), at + Vector2(-s * 0.5, -s * 0.3), at + Vector2(-s * 0.2, -s * 0.15)]), ink)
			ci.draw_colored_polygon(PackedVector2Array([
				at + Vector2(0, -s * 0.05), at + Vector2(s * 0.3, s * 0.4), at + Vector2(0, s * 0.62), at + Vector2(-s * 0.3, s * 0.4)]), bg)
		"star":
			var p := PackedVector2Array()
			for k in 10:
				var a := -PI / 2 + k * PI / 5
				p.append(at + Vector2(cos(a), sin(a)) * (s * 0.9 if k % 2 == 0 else s * 0.4))
			ci.draw_colored_polygon(p, ink)
		"bolt":
			ci.draw_colored_polygon(PackedVector2Array([
				at + Vector2(s * 0.2, -s * 0.9), at + Vector2(-s * 0.5, s * 0.1), at + Vector2(-s * 0.05, s * 0.1),
				at + Vector2(-s * 0.25, s * 0.9), at + Vector2(s * 0.5, -s * 0.15), at + Vector2(s * 0.05, -s * 0.15)]), ink)
		"moon":
			ci.draw_circle(at, s * 0.75, ink)
			ci.draw_circle(at + Vector2(s * 0.35, -s * 0.2), s * 0.6, bg)
		"bone":
			ci.draw_rect(Rect2(at + Vector2(-s * 0.55, -s * 0.15), Vector2(s * 1.1, s * 0.3)), ink)
			for x in [-1, 1]:
				for y in [-1, 1]:
					ci.draw_circle(at + Vector2(x * s * 0.6, y * s * 0.2), s * 0.24, ink)
		"heart":
			ci.draw_circle(at + Vector2(-s * 0.33, -s * 0.2), s * 0.38, ink)
			ci.draw_circle(at + Vector2(s * 0.33, -s * 0.2), s * 0.38, ink)
			ci.draw_colored_polygon(PackedVector2Array([
				at + Vector2(-s * 0.69, -s * 0.07), at + Vector2(s * 0.69, -s * 0.07), at + Vector2(0, s * 0.8)]), ink)


## A small Control that draws a badge (the CLANS screen, the title button).
class Badge extends Control:
	var c := 0
	var i := 0
	var crown := false

	func _init(color := 0, icon := 0, has_crown := false, side := 40.0) -> void:
		c = color
		i = icon
		crown = has_crown
		custom_minimum_size = Vector2(side, side)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func set_look(color: int, icon: int, has_crown: bool) -> void:
		c = color
		i = icon
		crown = has_crown
		queue_redraw()

	func _draw() -> void:
		var r := minf(size.x, size.y) * (0.36 if crown else 0.44)
		Clans.draw_badge(self, size * 0.5 + Vector2(0, r * 0.25 if crown else 0.0), r, c, i, crown)


# ---------------------------------------------------------------------
#  Saving (its own file, like chat and ideas)
# ---------------------------------------------------------------------
func _save() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("clan", "clan", clan)
	cfg.set_value("clan", "week", week)
	cfg.set_value("clan", "pts", pts)
	cfg.set_value("clan", "prev", prev)
	cfg.set_value("clan", "told_crown", told_crown)
	cfg.set_value("clan", "bonus", bonus)
	cfg.set_value("clan", "members", members)  # so the board shows before a server answers
	cfg.save(SAVE_PATH)


func _load() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) != OK:
		return
	var c = cfg.get_value("clan", "clan", {})
	clan = c if typeof(c) == TYPE_DICTIONARY and valid_code(str(c.get("id", ""))) else {}
	week = int(cfg.get_value("clan", "week", 0))
	pts = int(cfg.get_value("clan", "pts", 0))
	prev = int(cfg.get_value("clan", "prev", 0))
	told_crown = int(cfg.get_value("clan", "told_crown", 0))
	bonus = Chat._dict(cfg.get_value("clan", "bonus", {}))
	members = {}
	var m = cfg.get_value("clan", "members", {})
	if typeof(m) == TYPE_DICTIONARY:
		for code in m:
			if typeof(m[code]) == TYPE_DICTIONARY:
				var d: Dictionary = m[code].duplicate()
				d["clan"] = d.get("clan", "")
				var clean := _clean(d)
				if not clean.is_empty():
					members[code] = clean
