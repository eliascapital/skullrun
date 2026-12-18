extends Node
## DAILY CHALLENGE (autoload `Daily`; the screen is scripts/ui/daily_menu.gd).
## One new level every day, the same for everyone on that date, and a board of
## the fastest times that day.
##
## The level: `make_level(date)` glues pieces from levels/daily/chunks.txt into a
## normal level file (start, easy pieces, a checkpoint, medium pieces, a
## checkpoint, hard pieces, exit). The date picks the pieces, their order, the
## theme, the enemies and the name, with our own little random numbers (`Dice`),
## so every device makes the very same level from the same date. The date is the
## player's own calendar day, so the level changes at their midnight.
## Its S time is the pieces' par times added up (tools/daily_check.py works them
## out and checks that every piece can be beaten), with s_times.py's slack.
##
## The board: rides on FRIENDS chat's MQTT connection (scripts/chat.gd). Each
## player's best time for a day is one retained message on
## Chat.TOPIC_ROOT + "daily/<date>/<friend code>": {v, name, t (ms), skin}. Every
## game subscribes to today's and yesterday's boards. A public server isn't a
## database (it may forget retained messages), so the game sends its best time
## again every time it connects, and clears its message for old days.
## Nothing checks that a time is real (there's no server of our own): times
## faster than MIN_PART of the S time are thrown away.
##
## Rewards: the first finish of each day gives the soul gems you carried plus your
## rank's gems (Game.RANKS), like a normal level, clan points for those gems and
## BATTLE PASS stars (STARS + the rank's); playing again only improves your time. `streak` counts days in a row. Stats "dailies" (for ACHIEVEMENTS).
##
## Testing the pieces: python3 tools/daily_check.py. Whole days: call
## `dump_days("/tmp/daily_days", 30)` from a test script, then
## python3 tools/daily_check.py --days (checks every dumped level too).

signal changed  # a board, your best time or the day changed (the screen redraws)

const SAVE_PATH := "user://skullrun_daily.cfg"
const CHUNKS_PATH := "res://levels/daily/chunks.txt"
const LEVEL_PATH := "user://daily_level.txt"
const PIECES := [4, 4, 3]  # pieces of difficulty 1, 2 and 3 in a day's level
const BASE_TIME := 1.5  # route seconds through the start, a rest and the exit (daily_check.py)
const REST_TIME := 0.5  # each extra rest piece
const MIN_PART := 0.5  # board times faster than this part of the S time are thrown away
const MAX_TIME := 3600.0
const SHOW := 10  # places on the board
const KEEP_DAYS := 3  # your board messages older than this are cleared
const THEMES := [
	"crypt", "graveyard", "bonecaves", "forge", "tower", "frost", "wells", "ossuary", "throne",
	"abyss", "keep", "bog", "cauldron", "circus", "serpent", "cave", "hollow", "plains", "castle",
	"dungeon", "sewer", "nest", "clockwork", "void", "glitch", "stage",
]
## Who stands in for "1" (walkers) and "2" (flyers) on pieces of each difficulty.
const WALKERS := ["SNU", "SNUz", "SNUzD"]
const FLYERS := ["B", "BG", "BG\""]
const STARS := 20  # BATTLE PASS stars for the day's first finish (plus the rank's RANK_STARS)
const GEM_CHANCE := 60  # % of "3" spots that get a gem
const NAME_A := [
	"Spooky", "Bony", "Creepy", "Rattling", "Gloomy", "Haunted", "Sneaky", "Wobbly", "Dusty", "Grim",
	"Howling", "Misty", "Rusty", "Shivery", "Crooked", "Moonlit", "Bumpy", "Rickety", "Shadowy", "Zippy",
]
const NAME_B := [
	"Steps", "Tunnels", "Hills", "Hallways", "Pits", "Bridges", "Caverns", "Towers", "Ruins", "Path",
	"Run", "Dash", "Climb", "Maze", "Ramparts", "Ledges", "Gauntlet", "Trail", "Valley", "Escape",
]

var bests := {}  # date -> your best time that day (seconds)
var rewarded := {}  # date -> true: that day's gems were given
var streak := 0
var last_done := ""  # the last date you finished
var boards := {}  # date -> {friend code: {name, t (seconds), skin}}

var _day := ""
var _chunks: Array = []
var _level := {}  # today's level: make_level(_day)
var _made := {}  # date -> its S time (for checking board times)
var _clock := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_load()
	_day = Game.today()


## A new day: new level, new boards (Chat subscribes again).
func _process(delta: float) -> void:
	_clock += delta
	if _clock < 5.0:
		return
	_clock = 0.0
	if Game.today() != _day:
		_day = Game.today()
		_level = {}
		boards.clear()
		Chat.restart()
		changed.emit()


func today() -> String:
	return _day


static func yesterday() -> String:
	var bias: int = Time.get_time_zone_from_system().get("bias", 0)
	return Time.get_date_string_from_unix_time(int(Time.get_unix_time_from_system()) + bias * 60 - 86400)


## Today's level: {text, name, theme, s_time, pieces}.
func level() -> Dictionary:
	if _level.is_empty() or _level.get("date", "") != _day:
		_level = make_level(_day)
	return _level


func played_today() -> bool:
	return bests.has(_day)


func best_today() -> float:
	return float(bests.get(_day, 0.0))


# ---------------------------------------------------------------------
#  Playing
# ---------------------------------------------------------------------
func play() -> void:
	var f := FileAccess.open(LEVEL_PATH, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(level()["text"])
	f.close()
	Game.mode = "daily"
	Game.custom_path = LEVEL_PATH
	get_tree().paused = false
	get_tree().change_scene_to_file(Game.LEVEL_SCENE)


func open_screen() -> void:
	Game.mode = "classic"
	get_tree().paused = false
	get_tree().change_scene_to_file("res://scenes/daily.tscn")


## The exit portal: saves your time, gives the day's gems once, sends your time
## to the board. Sets Game.gems_added / rank_gems_added for the level-complete screen.
## Returns true for a new best today.
func finished(time: float, gems: int) -> bool:
	var day := _day
	var first := not bests.has(day)
	var new_best := not first and time < float(bests[day])
	if first or new_best:
		bests[day] = time
	Game.gems_added = 0
	Game.rank_gems_added = 0
	Game.stars_added = 0
	if not rewarded.has(day):
		rewarded[day] = true
		var rank := rank_for(time)
		Game.rank_gems_added = Game.rank_gems(rank)
		Game.gems_added = gems + Game.rank_gems_added
		Game.gem_bag += Game.gems_added
		Clans.add_points(Game.gems_added)  # gems you win are points for your clan
		Game.stars_added = Game.add_season_stars(STARS + int(Game.BattlePass.RANK_STARS.get(rank, 0)))
		Game.add_stat("dailies")
		if last_done == yesterday():
			streak += 1
		elif last_done != day:
			streak = 1
		last_done = day
		Game.save_progress()
	_save()
	if first or new_best:
		_publish_mine()
		_add_to_board(day, Chat.my_code, {"name": Chat.my_name(), "t": float(bests[day]),
			"skin": str(Game.current_skin().get("id", ""))})
	changed.emit()
	return new_best


## Days in a row, counting today only if it's done (0 once a day was missed).
func current_streak() -> int:
	return streak if last_done == _day or last_done == yesterday() else 0


func rank_for(time: float) -> String:
	var s := float(level()["s_time"])
	for r in Game.RANKS:
		if time <= s * float(r[1]) + 0.0001:
			return r[0]
	return "F"


## The time to beat for the next rank up (0 for an S).
func next_rank_time(time: float) -> float:
	var i := "SABCDF".find(rank_for(time))
	if i <= 0:
		return 0.0
	return float(level()["s_time"]) * float(Game.RANKS[i - 1][1])


# ---------------------------------------------------------------------
#  The board
# ---------------------------------------------------------------------
func topic(date: String, code: String) -> String:
	return Chat.TOPIC_ROOT + "daily/" + date + "/" + code


## The topics Chat subscribes to.
func topics() -> Array:
	return [topic(Game.today(), "+"), topic(yesterday(), "+")]


## The board for a day, fastest first: [{code, name, t, skin}].
func board(date: String) -> Array:
	if date == _day and bests.has(_day):  # you're on it even before the server answers
		_add_to_board(_day, Chat.my_code, {"name": Chat.my_name(), "t": best_today(),
			"skin": str(Game.current_skin().get("id", ""))})
	var out := []
	var b: Dictionary = boards.get(date, {})
	for code in b:
		var e: Dictionary = b[code].duplicate()
		e["code"] = code
		out.append(e)
	out.sort_custom(func(a, c): return float(a["t"]) < float(c["t"]))
	return out


## Your place on today's board (1 = fastest), 0 if you're not on it.
func my_place() -> int:
	var list := board(_day)
	for i in list.size():
		if list[i]["code"] == Chat.my_code:
			return i + 1
	return 0


func on_ready(client) -> void:
	if bests.has(_day):
		client.publish(topic(_day, Chat.my_code), _my_payload(), true)
	# tidy up: clear your messages for old days (an empty retained message deletes it)
	var old := []
	for date in bests:
		if str(date) < _cutoff():
			old.append(date)
	for date in old:
		client.publish(topic(str(date), Chat.my_code), PackedByteArray(), true)
		bests.erase(date)
		rewarded.erase(date)
	if not old.is_empty():
		_save()


func on_message(rel: String, d: Dictionary) -> void:
	var parts := rel.split("/")
	if parts.size() != 3 or parts[0] != "daily":
		return
	var date := parts[1]
	var code := parts[2]
	if not (date == _day or date == yesterday()) or not Chat.valid_code(code) or Chat.blocked.has(code):
		return
	var t := float(d.get("t", 0)) / 1000.0
	if not _made.has(date):
		_made[date] = float(make_level(date)["s_time"])
	var s: float = _made[date]
	if t < s * MIN_PART or t > MAX_TIME:
		return
	var name := Net.clean_name(str(d.get("name", "")))
	if name == "" or Ideas.check("my name is " + name) != "":
		name = "Player " + code.left(4)
	_add_to_board(date, code, {"name": name, "t": t, "skin": str(d.get("skin", "")).left(40)})
	changed.emit()


func _add_to_board(date: String, code: String, entry: Dictionary) -> void:
	if not boards.has(date):
		boards[date] = {}
	var b: Dictionary = boards[date]
	if not b.has(code) or float(entry["t"]) <= float(b[code]["t"]) or code == Chat.my_code:
		b[code] = entry


func _my_payload() -> PackedByteArray:
	return JSON.stringify({"v": 1, "name": Chat.my_name(), "t": int(round(best_today() * 1000.0)),
		"skin": str(Game.current_skin().get("id", ""))}).to_utf8_buffer()


func _publish_mine() -> void:
	if bests.has(_day):
		Chat._publish(topic(_day, Chat.my_code), _my_payload(), true)


func _cutoff() -> String:
	var bias: int = Time.get_time_zone_from_system().get("bias", 0)
	return Time.get_date_string_from_unix_time(int(Time.get_unix_time_from_system()) + bias * 60 - KEEP_DAYS * 86400)


# ---------------------------------------------------------------------
#  Making the day's level
# ---------------------------------------------------------------------
## Little random numbers of our own (xorshift), so a date makes the same level on
## every device and every Godot version.
class Dice:
	extends RefCounted
	var s := 1

	func _init(text: String) -> void:
		s = ("skullrun-daily|" + text).sha256_text().left(8).hex_to_int()
		if s == 0:
			s = 1

	func next() -> int:
		s ^= (s << 13) & 0xFFFFFFFF
		s ^= s >> 17
		s ^= (s << 5) & 0xFFFFFFFF
		return s

	func pick(n: int) -> int:
		return next() % maxi(n, 1)

	func shuffle(list: Array) -> Array:
		var out := list.duplicate()
		for i in range(out.size() - 1, 0, -1):
			var j := pick(i + 1)
			var tmp = out[i]
			out[i] = out[j]
			out[j] = tmp
		return out


## The pieces from levels/daily/chunks.txt: [{name, diff, par, once, rows}]. The
## first three are the start, the rest stop and the exit.
func chunks() -> Array:
	if _chunks.is_empty():
		_chunks = read_chunks(FileAccess.get_file_as_string(CHUNKS_PATH))
	return _chunks


static func read_chunks(text: String) -> Array:
	var out := []
	var cur := {}
	for raw in text.replace("\r", "").split("\n"):
		var line := raw.strip_edges(false, true)
		if line.begins_with("==="):
			var parts := line.substr(3).strip_edges().split(" ", false)
			cur = {"name": parts[0], "diff": int(parts[1]) if parts.size() > 1 else 1,
				"par": float(parts[2]) if parts.size() > 2 and parts[2].is_valid_float() else 2.0,
				"once": parts.has("once"), "rows": []}
			out.append(cur)
		elif not cur.is_empty() and line != "" and not line.begins_with(";"):
			cur["rows"].append(line)
	return out


func make_level(date: String) -> Dictionary:
	var dice := Dice.new(date)
	var all := chunks()
	if all.size() < 4:
		return {"date": date, "text": "", "name": "Daily", "theme": "crypt", "s_time": 60.0}
	var theme: String = THEMES[dice.pick(THEMES.size())]
	var title := "%s %s" % [NAME_A[dice.pick(NAME_A.size())], NAME_B[dice.pick(NAME_B.size())]]
	var order: Array = [all[0]]
	var par := BASE_TIME
	var names := []
	for d in range(1, 4):
		var pool := []
		for c in all.slice(3):
			if int(c["diff"]) == d:
				pool.append(c)
		pool = dice.shuffle(pool)
		for c in pool.slice(0, PIECES[d - 1]):
			order.append(c)
			par += float(c["par"])
			names.append(c["name"])
		if d < 3:
			order.append(all[1])  # a checkpoint between the parts
	par += REST_TIME
	order.append(all[2])
	var s_time := ceilf((par * 1.1 + 1.0) * 2.0) / 2.0  # s_times.py's slack and rounding
	var lines := PackedStringArray([
		"name: %s" % title,
		"theme: %s" % theme,
		"about: Daily Challenge for %s" % date,
		"abilities: jump double dash wall slam",
		"s_time: %.1f" % s_time,
		"banner: DAILY CHALLENGE!\\nA new level every day. How fast can you go?",
		"---",
	])
	for c in order:
		var d := int(c["diff"])
		var walkers: String = WALKERS[clampi(d - 1, 0, 2)]
		var flyers: String = FLYERS[clampi(d - 1, 0, 2)]
		for row in c["rows"]:
			var out := ""
			for ch in row:
				match ch:
					"1":
						out += walkers[dice.pick(walkers.length())]
					"2":
						out += flyers[dice.pick(flyers.length())]
					"3":
						out += "o" if dice.pick(100) < GEM_CHANCE else "."
					_:
						out += ch
			lines.append(out)
		lines.append("")
	return {"date": date, "text": "\n".join(lines), "name": title, "theme": theme, "s_time": s_time,
		"pieces": names}


## Test helper: writes the levels of `days` days from today to `dir`.
func dump_days(dir: String, days: int) -> void:
	DirAccess.make_dir_recursive_absolute(dir)
	var now := int(Time.get_unix_time_from_system())
	for i in days:
		var date := Time.get_date_string_from_unix_time(now + i * 86400)
		var f := FileAccess.open(dir.path_join("daily_%s.txt" % date), FileAccess.WRITE)
		f.store_string(make_level(date)["text"])
		f.close()


# ---------------------------------------------------------------------
#  Saving (its own file, like FRIENDS chat)
# ---------------------------------------------------------------------
func _save() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("daily", "bests", bests)
	cfg.set_value("daily", "rewarded", rewarded)
	cfg.set_value("daily", "streak", streak)
	cfg.set_value("daily", "last_done", last_done)
	cfg.save(SAVE_PATH)


func _load() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) != OK:
		return
	var b = cfg.get_value("daily", "bests", {})
	bests = b if typeof(b) == TYPE_DICTIONARY else {}
	var r = cfg.get_value("daily", "rewarded", {})
	rewarded = r if typeof(r) == TYPE_DICTIONARY else {}
	streak = int(cfg.get_value("daily", "streak", 0))
	last_done = str(cfg.get_value("daily", "last_done", ""))
