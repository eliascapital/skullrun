extends Node
## Global game state: which level you're on, saved progress and scene changes.

const LevelData = preload("res://scripts/level_data.gd")
const Skins = preload("res://scripts/skins.gd")
const Pets = preload("res://scripts/pets.gd")
const SAVE_PATH := "user://skullrun_save.cfg"

const TITLE_SCENE := "res://scenes/title.tscn"
const LEVEL_SELECT_SCENE := "res://scenes/level_select.tscn"
const LEVEL_SCENE := "res://scenes/level.tscn"
const INTRO_SCENE := "res://scenes/intro.tscn"
const SHOP_SCENE := "res://scenes/shop.tscn"
const EDITOR_SCENE := "res://scenes/editor.tscn"
const MY_LEVELS_SCENE := "res://scenes/my_levels.tscn"
const MULTIPLAYER_SCENE := "res://scenes/multiplayer.tscn"
const PIXEL_STUDIO_SCENE := "res://scenes/pixel_studio.tscn"
const ACHIEVEMENTS_SCENE := "res://scenes/achievements.tscn"
const BANNED_SCENE := "res://scenes/banned.tscn"
const FRIENDS_SCENE := "res://scenes/friends.tscn"
const IDEAS_SCENE := "res://scenes/ideas.tscn"
const CLANS_SCENE := "res://scenes/clans.tscn"
const LEVEL_SHARE_SCENE := "res://scenes/level_share.tscn"
const ADMIN_SCENE := "res://scenes/admin.tscn"
const Achievements = preload("res://scripts/achievements.gd")
const BattlePass = preload("res://scripts/battle_pass.gd")
const BATTLE_PASS_SCENE := "res://scenes/battle_pass.tscn"

## Levels made in the level editor (title screen → CREATE) are saved here, one
## text file each, in the same format as the game's own levels.
const MY_LEVELS_DIR := "user://my_levels"

## Phones held sideways are wide but short, so the whole level looks tiny.
## On touch screens shorter than this (in CSS pixels) the level camera zooms in.
const PHONE_ZOOM_HEIGHT := 520.0
const PHONE_ZOOM_MAX := 1.45

## THE HORDE (title screen → GAMEMODE): one arena, skeletons keep coming,
## clearing a wave puts horde_wave_gems(wave) gems in the gem bag (scripts/horde.gd).
const HORDE_ARENA := "res://levels/horde.txt"
## Master Builder (Aiden's ability): the level being changed is copied here and
## opened in the level editor; its PLAY / BACK go back into it ("builder" mode,
## which counts like the real level).
const BUILDER_PATH := "user://builder_level.txt"
var builder_time := 0.0  # the level's clock when building started
var builder_form := ""  # the skin a morphed skull was wearing

var level_paths: PackedStringArray = []
var level_headers: Array = []
var current_level := 0
var mode := "classic"  # "classic" (the levels), "speedrun" (the levels, timed, with a ghost), "horde", "rush" (IRON HEART), "custom" (a level you made), "builder", "race" (multiplayer, scripts/net.gd) or "daily" (DAILY CHALLENGE, scripts/daily.gd)
var username := ""  # your name in multiplayer (asked for the first time)
## The level you made that's being played or edited (a file in MY_LEVELS_DIR).
var custom_path := ""
## True while custom_path is someone's level from LEVEL SHARE (BACK goes to LEVEL SHARE, no editor).
var shared_play := false
## Where the editor's camera was for custom_path, so a test run comes back to the same spot.
var editor_view := {}

# Progress (saved to disk)
## How many levels of each world you can play (index = world; 0 = that world is
## still locked). Each world has its own progress: the Shadow Realm opens when
## its "gate" level is beaten (classic level 80, William), whatever comes after
## it in CLASSIC. Use is_unlocked(i) / world_unlocked(w).
var opened: Array = [1]
var best_times := {}  # level index (String) -> seconds (real runs only)
var code_best := -1.0  # the time a secret code gives on every level (-1 = no code entered)
var show_code_scores := false  # the level menu shows the code score instead of the real one
var best_gems := {}  # level index (String) -> gems
var seen_intro := false
## Where the player has moved the touch buttons (see scripts/ui/touch_controls.gd).
## Empty = the standard layout.
var touch_layout := {}
var music_on := true  # MUSIC: ON/OFF in the pause menu (Music autoload)

# Skins (scripts/skins.gd). Gems you carry through a level's exit portal go in
# the gem bag; the shop spends them.
var gem_bag := 0
var owned_skins: Array = ["classic"]
var skin_id := "classic"
var custom_skin := Skins.DEFAULT_CUSTOM.duplicate()
var used_gem_codes: Array = []  # hashes of the gem codes this save has used
var admin_gifts: Array = []  # ids of the owner's gifts this save got (scripts/admin.gd), so each is given once
var infinite_gems := false  # the infinite gems code was used
## Bump this to empty every save's gem bag once (and turn infinite gems off).
const GEM_RESET := 1
## Skins whose codes leaked: each save loses them once (when its saved
## "skin_revoke" is below the entry's number), and the skins get new codes.
## Add a new entry with the next number to take skins away again.
const SKIN_REVOKES := {
	1: ["team_william", "team_calvin", "team_rosie"],
	# elias (2026-12-19): the collab code leaked, so the Hallow Heads skins and
	# the Thanksgiving skins are gone from the game.
	2: ["turkey", "pilgrim", "pie", "hh_mask", "hh_bonesy", "hh_shade", "hh_stitches", "hh_fang",
		"hh_wrapz", "hh_rotter", "hh_wick", "hh_plague", "hh_reaper", "hh_voidcrown", "hh_olive"],
}
var gems_added := 0  # gems the last finished level put in the bag (for the HUD)
var rank_gems_added := 0  # how many of those came from its rank
var horde_best := 0  # most skeletons stomped in one game of THE HORDE
var got_pets: Array = []  # pets from the pet pack that aren't activated yet
var active_pets: Array = []  # pets you paid to activate (scripts/pets.gd)
var pet_id := ""  # the pet that comes with you ("" = none)
var dead_pets: Array = []  # pets that were beaten (they need reviving)
var pet_army: Array = []  # the Shapeshifter's hypnotized enemies (their kinds)
var bp_season := ""  # BATTLE PASS: the season ("YYYY-MM") the stars below belong to
var bp_stars := 0  # stars earned this season
var bp_claimed: Array = []  # tiers (0-based) whose rewards you took this season
var bp_runs := {}  # {"day": "YYYY-MM-DD", level index (String): times it gave stars today}
var stars_added := 0  # stars the last finished level gave (for the HUD)
var season_news := {}  # rewards from last month you didn't claim, given at the switch (shown once)
var last_spin := ""  # the day (YYYY-MM-DD, the player's own clock) of the last DAILY SPIN
## Counters for ACHIEVEMENTS (scripts/achievements.gd): stat name -> number, or a
## list of level indices for "flawless" (finished without dying) and "all_gems".
var stats := {}
var claimed_achievements: Array = []  # ids of the achievements whose gems you took
var banned := false  # the ban code was used: only the BANNED screen, for good


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_setup_input()
	level_paths = PackedStringArray()
	_world_firsts.clear()
	WORLDS = BASE_WORLDS.duplicate(true)
	WORLDS.append_array(LevelData.LevelPack.worlds())
	for w in WORLDS:
		var paths := LevelData.list_level_files(w["dir"])
		if paths.is_empty() and not _world_firsts.is_empty():
			break
		_world_firsts.append(level_paths.size())
		level_paths.append_array(paths)
	for p in level_paths:
		level_headers.append(LevelData.read_header(p))
	load_progress()
	get_tree().root.size_changed.connect(_fit_to_screen)
	_fit_to_screen()


## A banned save only ever shows the BANNED screen: whatever scene opens, it's
## swapped for that one (so no menu, level, shop or editor can be reached).
func _process(_delta: float) -> void:
	if not banned:
		return
	var scene := get_tree().current_scene
	if scene != null and scene.scene_file_path != BANNED_SCENE:
		get_tree().paused = false
		Net.leave()
		get_tree().change_scene_to_file(BANNED_SCENE)


func level_count() -> int:
	return level_paths.size()


func level_name(index: int) -> String:
	if index < 0 or index >= level_headers.size():
		return "?"
	return level_headers[index].get("name", "Level %d" % (index + 1))


## The level's S time in seconds (its `s_time:` line, see tools/s_times.py), or -1.
func s_time(index: int) -> float:
	if index < 0 or index >= level_headers.size():
		return -1.0
	return level_headers[index].get("s_time", -1.0)


## The last level of its world.
func is_last_level(index: int) -> bool:
	return index >= world_end(world_of(index)) - 1


# ---------------------------------------------------------------------
#  Worlds (title screen → WORLDS): CLASSIC (levels/) and the SHADOW REALM
#  (levels/shadow/), each with its own levels numbered from 1 and its own
#  level menu. Inside the game they're one list: level_paths holds every
#  classic level, then every Shadow Realm level, so best_times, unlocked and
#  ranks work the same everywhere. The Shadow Realm opens when William the
#  Warp Demon is beaten: classic level 80 ends with a choice cutscene
#  (scripts/objects/world_choice.gd) that sends you back here with world_news set.
# ---------------------------------------------------------------------
## name, the folder of its level files, and its colour on the WORLDS screen.
const BASE_WORLDS := [
	{"name": "CLASSIC", "dir": Config.LEVELS_DIR, "color": Color("e63946"),
		"text": "Escape the Reaper,\nall the way down to\nthe Edit God!"},
	# "gate": the CLASSIC level number whose boss opens this world (with the
	# choice cutscene); CLASSIC goes on after it the normal way.
	{"name": "SHADOW REALM", "dir": "res://levels/shadow", "color": Color("a855ff"), "gate": 80,
		"text": "So dark you only see\na little way... and an\narmy of skeletons waits!"},
]
## BASE_WORLDS plus any packed into the game (scripts/level_pack.gd). A world
## with "hidden" set isn't on the WORLDS screen (or opened by codes) until it's
## opened with find_world(); "tag" is its letter on level buttons.
var WORLDS: Array = BASE_WORLDS.duplicate(true)
var _world_firsts: Array = []  # each world's first index in level_paths
## The world the PLAY button and the level menu are on (saved in [settings]).
var world := 0
## Shown once on the title screen (like "SHADOW REALM UNLOCKED"), then cleared.
var world_news := -1


func world_count() -> int:
	return _world_firsts.size()


## Which world (0 = CLASSIC) a level index is in.
func world_of(index: int) -> int:
	var w := 0
	for i in _world_firsts.size():
		if index >= int(_world_firsts[i]):
			w = i
	return w


func world_first(w: int) -> int:
	return int(_world_firsts[w]) if w < _world_firsts.size() else level_count()


## One past the world's last level index.
func world_end(w: int) -> int:
	return world_first(w + 1) if w + 1 < _world_firsts.size() else level_count()


## A world opens once its gate level is beaten (for the Shadow Realm: classic
## level 80, William).
func world_unlocked(w: int) -> bool:
	return w == 0 or open_count(w) > 0


## How many levels the world has.
func world_size(w: int) -> int:
	return world_end(w) - world_first(w)


## How many of the world's levels you can play (0 = the world is locked).
func open_count(w: int) -> int:
	var n := int(opened[w]) if w < opened.size() else 0
	return maxi(n, 1) if w == 0 else n


## True if you can play the level with this index.
func is_unlocked(index: int) -> bool:
	return index >= 0 and index < level_count() and level_number(index) <= open_count(world_of(index))


## True once you've got past the very first level anywhere (PLAY becomes CONTINUE).
func has_progress() -> bool:
	return open_count(0) > 1 or world_unlocked(1)


## Lets you play the first `n` levels of world `w` (never fewer than before).
func _open_levels(w: int, n: int) -> void:
	while opened.size() < world_count():
		opened.append(0)
	if w < opened.size():
		opened[w] = maxi(int(opened[w]), mini(n, world_size(w)))


## The world whose gate (WORLDS "gate") is this level, or -1.
func world_gated_by(index: int) -> int:
	if world_of(index) != 0:
		return -1
	for w in range(1, world_count()):
		if int(WORLDS[w].get("gate", -1)) == level_number(index):
			return w
	return -1


## Opens every level of every world (a secret code); a hidden world only once
## it's been found.
func _open_everything() -> void:
	for w in world_count():
		if not world_hidden(w) or world_unlocked(w):
			_open_levels(w, world_size(w))


## True for a world that stays off the WORLDS screen until it's found.
func world_hidden(w: int) -> bool:
	return w < WORLDS.size() and bool(WORLDS[w].get("hidden", false))


## Opens a hidden world (shown once on the title screen, like a gate's world).
func find_world(w: int) -> void:
	if w <= 0 or w >= world_count() or world_unlocked(w):
		return
	_open_levels(w, 1)
	world_news = w
	save_progress()


func world_label(w: int) -> String:
	return WORLDS[w]["name"]


## A level's number inside its own world (the Shadow Realm starts again at 1).
func level_number(index: int) -> int:
	return index - world_first(world_of(index)) + 1


## A short tag for buttons: "12" in CLASSIC, "S3" in the Shadow Realm.
func level_tag(index: int) -> String:
	var n := level_number(index)
	var w := world_of(index)
	return str(n) if w == 0 else "%s%d" % [WORLDS[w].get("tag", "S"), n]


func set_world(w: int) -> void:
	world = clampi(w, 0, maxi(world_count() - 1, 0))
	save_progress()


# ---------------------------------------------------------------------
#  Scene changes
# ---------------------------------------------------------------------
func start_level(index: int) -> void:
	mode = "classic"
	current_level = clampi(index, 0, maxi(level_count() - 1, 0))
	get_tree().paused = false
	get_tree().change_scene_to_file(LEVEL_SCENE)


func restart_level() -> void:
	if mode == "race":
		get_tree().paused = false
		get_tree().reload_current_scene()
	elif mode == "horde":
		start_horde()
	elif mode == "rush":
		start_rush(rush_levels, rush_key)  # one life: always from the first boss
	elif mode == "custom":
		play_custom(custom_path, shared_play)
	elif mode == "daily":
		Daily.play()
	elif mode == "builder":
		builder_time = 0.0
		play_builder()
	elif mode == "speedrun":
		start_speedrun(current_level)
	else:
		start_level(current_level)


## THE HORDE: the level scene builds the arena instead of a level.
func start_horde() -> void:
	mode = "horde"
	get_tree().paused = false
	get_tree().change_scene_to_file(LEVEL_SCENE)


## The gems for clearing a wave of THE HORDE: 15 for wave 1, 10 more for each
## wave after that (105 for wave 10, 305 for wave 30).
static func horde_wave_gems(wave: int) -> int:
	return 5 + 10 * wave


## A wave of THE HORDE is cleared: its gems go straight in the bag.
func add_horde_gems(gems: int) -> void:
	gem_bag += gems
	add_season_stars(BattlePass.STAR_HORDE_WAVE)
	Clans.add_points(gems)
	save_progress()


## Ends a game of THE HORDE. Returns true if it's a new best.
func finish_horde(kills: int) -> bool:
	var best := kills > horde_best
	horde_best = maxi(horde_best, kills)
	save_progress()
	return best


# ---------------------------------------------------------------------
#  IRON HEART (title screen → GAMEMODE → IRON HEART): every boss of the worlds
#  you pick, back to back, against one clock, with one life
#  (scripts/iron_heart.gd does the level side).
# ---------------------------------------------------------------------
## Gems for each boss in a finished rush (nothing if you die).
const IRON_GEMS_PER_BOSS := 25
var rush_levels: Array = []  # the boss levels of this rush, in order
var rush_stage := 0  # which of them is being fought
var rush_time := 0.0  # the clock so far (the bosses already beaten)
var rush_key := ""  # which worlds are in it ("0", "0,1"...): best times are kept per pick
var rush_gems_added := 0  # what the last finished rush put in the gem bag
var iron_best := {}  # rush_key -> the fastest finished rush (saved)


## The worlds for the IRON HEART picker: [{"world", "label", "levels"}], where
## "levels" are the world's boss levels you've got to (so a world you haven't
## reached a boss in has none and can't be picked).
func rush_worlds() -> Array:
	var out: Array = []
	for w in world_count():
		if world_hidden(w) and not world_unlocked(w):
			continue
		var levels: Array = []
		for i in range(world_first(w), world_end(w)):
			if is_unlocked(i) and i < level_headers.size() and level_headers[i].get("boss", false):
				levels.append(i)
		out.append({"world": w, "label": world_label(w), "levels": levels})
	return out


## Starts a rush from its first boss. `key` names the worlds in it.
func start_rush(levels: Array, key: String) -> void:
	if levels.is_empty():
		return
	rush_levels = levels.duplicate()
	rush_key = key
	rush_stage = 0
	rush_time = 0.0
	_rush_stage()


## The boss of this stage is beaten: on to the next one.
func rush_next() -> void:
	rush_stage += 1
	_rush_stage()


func _rush_stage() -> void:
	mode = "rush"
	current_level = int(rush_levels[clampi(rush_stage, 0, rush_levels.size() - 1)])
	get_tree().paused = false
	get_tree().change_scene_to_file(LEVEL_SCENE)


## Every boss beaten: gems in the bag, the time kept if it's the best for
## these worlds. Returns true if it's a new best.
func finish_rush(time: float) -> bool:
	var best := not iron_best.has(rush_key) or time < float(iron_best[rush_key])
	if best:
		iron_best[rush_key] = time
	rush_gems_added = IRON_GEMS_PER_BOSS * rush_levels.size()
	gem_bag += rush_gems_added
	add_season_stars(BattlePass.STAR_RUSH_BOSS * rush_levels.size())
	Clans.add_points(rush_gems_added)
	add_stat("iron_hearts")  # for ACHIEVEMENTS
	best_stat("iron_bosses", rush_levels.size())
	save_progress()
	return best


# ---------------------------------------------------------------------
#  SPEEDRUN (title screen → GAMEMODE → SPEEDRUN, scripts/speedrun.gd): a big
#  timer, a ghost of your fastest speedrun on the level, and medals.
#  Speedrun times and ghosts are keyed by the level's file (level_key), not
#  its index, so adding classic levels never mixes them up.
# ---------------------------------------------------------------------
## [name, the most time allowed (times the level's S time), colour, gems the
## first time you get it], worst first. Medal n (1-4) = MEDALS[n - 1].
const MEDALS := [
	["BRONZE", 1.5, Color("d98c4a"), 5],
	["SILVER", 1.25, Color("d6dde8"), 10],
	["GOLD", 1.0, Color("ffd166"), 15],
	["SKULL", 0.9, Color("c9a7ff"), 25],
]
const GHOST_DIR := "user://ghosts"
var speed_best := {}  # level key -> your fastest speedrun (saved)
var speedrun_menu := false  # the level menu is picking a level to speedrun
var medal_gems_added := 0  # what the last speedrun's new medals put in the bag


## A level's name that stays the same when levels are added ("level_05.txt",
## "shadow/level_01.txt").
func level_key(index: int) -> String:
	if index < 0 or index >= level_paths.size():
		return ""
	return level_paths[index].trim_prefix(Config.LEVELS_DIR + "/")


## 0 = no medal, 1 bronze, 2 silver, 3 gold, 4 skull (levels with no S time have none).
func medal_for(index: int, time: float) -> int:
	var s := s_time(index)
	if s <= 0.0 or time < 0.0:
		return 0
	var m := 0
	for i in MEDALS.size():
		if time <= s * MEDALS[i][1] + 0.0001:
			m = i + 1
	return m


## The time to beat for the next medal up (-1 for a skull medal, or no S time).
func next_medal_time(index: int, time: float) -> float:
	var s := s_time(index)
	var m := medal_for(index, time)
	if s <= 0.0 or m >= MEDALS.size():
		return -1.0
	return floorf(s * MEDALS[m][1] * 100.0) / 100.0  # rounded down, so it really does get it


func speed_best_of(index: int) -> float:
	return float(speed_best.get(level_key(index), -1.0))


func medal_of(index: int) -> int:
	var best := speed_best_of(index)
	return medal_for(index, best) if best >= 0.0 else 0


## How many levels have at least medal `m` (for the level menu and ACHIEVEMENTS).
func medal_count(m: int = 1) -> int:
	var n := 0
	for i in level_count():
		if medal_of(i) >= m:
			n += 1
	return n


## The level menu, picking a level to speedrun.
func goto_speedrun_select() -> void:
	speedrun_menu = true
	mode = "classic"
	get_tree().paused = false
	get_tree().change_scene_to_file(LEVEL_SELECT_SCENE)


func start_speedrun(index: int) -> void:
	start_level(index)
	mode = "speedrun"


## A speedrun reached the exit (after complete_level). Keeps the time if it's
## your best and puts the gems for any new medals in the bag. Returns true for
## a new best (the caller saves the ghost then).
func finish_speedrun(index: int, time: float) -> bool:
	var key := level_key(index)
	var old := speed_best_of(index)
	var had := medal_of(index)
	var best := old < 0.0 or time < old
	if best:
		speed_best[key] = time
	medal_gems_added = 0
	for m in range(had, medal_of(index)):
		medal_gems_added += int(MEDALS[m][3])
	gem_bag += medal_gems_added
	gems_added += medal_gems_added
	add_stat("speedruns")
	save_progress()
	return best


func ghost_path(index: int) -> String:
	return GHOST_DIR.path_join(level_key(index).replace("/", "_").get_basename() + ".ghost")


## The ghost of your fastest speedrun on a level ({} if there's none):
## {"time", "skin", "frames" (PackedFloat32Array of t, x, y, facing per frame),
## "splits" (checkpoint times)}.
func load_ghost(index: int) -> Dictionary:
	var path := ghost_path(index)
	if not FileAccess.file_exists(path):
		return {}
	var f := FileAccess.open_compressed(path, FileAccess.READ, FileAccess.COMPRESSION_DEFLATE)
	if f == null:
		return {}
	var g = f.get_var()
	f.close()
	if typeof(g) != TYPE_DICTIONARY or typeof(g.get("frames")) != TYPE_PACKED_FLOAT32_ARRAY:
		return {}
	return g


func save_ghost(index: int, ghost: Dictionary) -> void:
	DirAccess.make_dir_recursive_absolute(GHOST_DIR)
	var f := FileAccess.open_compressed(ghost_path(index), FileAccess.WRITE, FileAccess.COMPRESSION_DEFLATE)
	if f:
		f.store_var(ghost)
		f.close()


## A time with hundredths, for the speedrun timer: "1:05.27".
static func format_split(seconds: float) -> String:
	var cs := int(roundf(absf(seconds) * 100.0))
	return "%d:%02d.%02d" % [cs / 6000, (cs / 100) % 60, cs % 100]


# ---------------------------------------------------------------------
#  Your own levels (the level editor)
# ---------------------------------------------------------------------
## Plays a level you made (from the editor or MY LEVELS). Gems in your own
## levels don't go in the gem bag, and nothing is unlocked.
func play_custom(path: String, shared: bool = false) -> void:
	mode = "custom"
	custom_path = path
	shared_play = shared
	get_tree().paused = false
	get_tree().change_scene_to_file(LEVEL_SCENE)


## Master Builder: opens a level (as text) in the editor. `time` keeps the clock going.
func open_builder(text: String, time: float, form: String = "") -> void:
	var f := FileAccess.open(BUILDER_PATH, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(text)
	f.close()
	builder_time = time
	builder_form = form
	editor_view.erase("path")
	open_editor(BUILDER_PATH)


## Back from the editor into the level Master Builder changed.
func play_builder() -> void:
	mode = "builder"
	custom_path = BUILDER_PATH
	get_tree().paused = false
	get_tree().change_scene_to_file(LEVEL_SCENE)


func is_building() -> bool:
	return custom_path == BUILDER_PATH


## Plays a level from LEVEL SHARE (scripts/level_share.gd): like your own levels,
## no gems for the bag and nothing unlocked.
func play_shared(path: String) -> void:
	play_custom(path, true)


func goto_level_share() -> void:
	mode = "classic"
	shared_play = false
	get_tree().paused = false
	get_tree().change_scene_to_file(LEVEL_SHARE_SCENE)


func open_editor(path: String) -> void:
	mode = "classic"
	shared_play = false
	custom_path = path
	get_tree().paused = false
	get_tree().change_scene_to_file(EDITOR_SCENE)


func goto_my_levels() -> void:
	mode = "classic"
	get_tree().paused = false
	get_tree().change_scene_to_file(MY_LEVELS_SCENE)


## Where a level's EXIT / MAIN MENU buttons go: back to the editor from your own level.
func leave_level() -> void:
	if mode == "custom" and shared_play:
		goto_level_share()
	elif mode == "custom":
		open_editor(custom_path)
	elif mode == "daily":
		Daily.open_screen()
	elif mode == "race":
		Net.leave()  # leaving a race leaves the game too
		goto_multiplayer()
	elif mode == "speedrun":
		goto_speedrun_select()
	else:
		goto_title()


## Your levels, newest first.
func my_level_paths() -> PackedStringArray:
	DirAccess.make_dir_recursive_absolute(MY_LEVELS_DIR)
	var files: Array = []
	for f in DirAccess.get_files_at(MY_LEVELS_DIR):
		if f.ends_with(".txt"):
			var path := MY_LEVELS_DIR.path_join(f)
			files.append([FileAccess.get_modified_time(path), path])
	files.sort_custom(func(a, b): return a[0] > b[0] if a[0] != b[0] else a[1] > b[1])
	var out := PackedStringArray()
	for f in files:
		out.append(f[1])
	return out


## Makes a new level file (a floor, the start and the exit) and returns its path.
func new_my_level() -> String:
	DirAccess.make_dir_recursive_absolute(MY_LEVELS_DIR)
	var n := 1
	while FileAccess.file_exists(MY_LEVELS_DIR.path_join("level_%03d.txt" % n)):
		n += 1
	var path := MY_LEVELS_DIR.path_join("level_%03d.txt" % n)
	var w := 60
	var grid: Array = []
	for y in LevelData.MIN_HEIGHT:
		var row := ".".repeat(w)
		if y >= LevelData.MIN_HEIGHT - 2:
			row = "#".repeat(w)
		elif y == LevelData.MIN_HEIGHT - 3:
			row = row.substr(0, 3) + "P" + row.substr(4, w - 9) + "E" + row.substr(w - 4)
		grid.append(row)
	var info := {"name": "My Level %d" % n, "theme": Config.DEFAULT_THEME}
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f:
		f.store_string(LevelData.to_text(info, grid))
		f.close()
	add_stat("made")
	save_progress()
	return path


func delete_my_level(path: String) -> void:
	if path.begins_with(MY_LEVELS_DIR):
		DirAccess.remove_absolute(path)
	editor_view.erase(path)


func next_level() -> void:
	if is_last_level(current_level):
		goto_title()
	elif mode == "speedrun":
		start_speedrun(current_level + 1)
	else:
		start_level(current_level + 1)


## The opening story. It ends by starting level 1.
func play_story() -> void:
	get_tree().paused = false
	get_tree().change_scene_to_file(INTRO_SCENE)


func finish_intro() -> void:
	if not seen_intro:
		seen_intro = true
		save_progress()
	start_level(0)


## What the PLAY button does: the story first on a brand-new game.
func play() -> void:
	if not seen_intro and continue_level() == 0:
		play_story()
	else:
		start_level(continue_level())


## MULTIPLAYER (scripts/ui/multiplayer_menu.gd): your name, hosting or joining, the lobby.
func goto_multiplayer() -> void:
	mode = "classic"
	get_tree().paused = false
	get_tree().change_scene_to_file(MULTIPLAYER_SCENE)


func goto_title() -> void:
	get_tree().paused = false
	get_tree().change_scene_to_file(TITLE_SCENE)


## Calvin the Comic's PIXEL STUDIO (scripts/ui/pixel_studio.gd).
func goto_pixel_studio() -> void:
	get_tree().paused = false
	get_tree().change_scene_to_file(PIXEL_STUDIO_SCENE)


## FRIENDS: your friend code, friends, chat (scripts/ui/friends_menu.gd, scripts/chat.gd).
func goto_friends() -> void:
	get_tree().paused = false
	get_tree().change_scene_to_file(FRIENDS_SCENE)


func goto_clans() -> void:
	get_tree().paused = false
	get_tree().change_scene_to_file(CLANS_SCENE)


func goto_admin() -> void:
	get_tree().paused = false
	get_tree().change_scene_to_file(ADMIN_SCENE)


func goto_ideas() -> void:
	get_tree().paused = false
	get_tree().change_scene_to_file(IDEAS_SCENE)


func goto_battle_pass() -> void:
	get_tree().paused = false
	get_tree().change_scene_to_file(BATTLE_PASS_SCENE)


func goto_achievements() -> void:
	get_tree().paused = false
	get_tree().change_scene_to_file(ACHIEVEMENTS_SCENE)


func goto_shop() -> void:
	get_tree().paused = false
	get_tree().change_scene_to_file(SHOP_SCENE)


func goto_level_select() -> void:
	speedrun_menu = false
	get_tree().paused = false
	get_tree().change_scene_to_file(LEVEL_SELECT_SCENE)


## The level the PLAY button starts: the furthest one you've unlocked.
func continue_level() -> int:
	var w := world if world_unlocked(world) else 0
	return world_first(w) + clampi(open_count(w) - 1, 0, maxi(world_size(w) - 1, 0))


# ---------------------------------------------------------------------
#  Phone zoom
# ---------------------------------------------------------------------
## How much the level camera zooms in: about 1.33 on a phone held sideways,
## 1.0 on tablets, computers, and phones held upright.
func phone_zoom() -> float:
	if not DisplayServer.is_touchscreen_available():
		return 1.0
	var css_height := 0.0
	if OS.has_feature("web"):
		css_height = float(str(JavaScriptBridge.eval("window.innerHeight", true)))
	else:
		css_height = DisplayServer.window_get_size().y / maxf(DisplayServer.screen_get_scale(), 1.0)
	return zoom_for_height(css_height)


static func zoom_for_height(css_height: float) -> float:
	if css_height <= 0.0:
		return 1.0
	return clampf(PHONE_ZOOM_HEIGHT / css_height, 1.0, PHONE_ZOOM_MAX)


## Wide screens show a bit more of the level at the sides ("expand"). An upright
## screen (a phone held the tall way) would show a huge, tall slice of the level,
## so it gets the normal widescreen picture with bars above and below instead.
func _fit_to_screen() -> void:
	var win := get_tree().root
	var upright := win.size.y > win.size.x
	win.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP if upright else Window.CONTENT_SCALE_ASPECT_EXPAND


# ---------------------------------------------------------------------
#  Progress
# ---------------------------------------------------------------------
## `deaths` and `total` (the level's gems) are for ACHIEVEMENTS (-1 = not known).
func complete_level(index: int, time: float, gems: int, deaths: int = -1, total: int = -1) -> void:
	var key := str(index)
	if deaths == 0:
		_add_to_stat_list("flawless", index)
	if total > 0 and gems >= total:
		_add_to_stat_list("all_gems", index)
	if not best_times.has(key) or time < best_times[key]:
		best_times[key] = time
	if not best_gems.has(key) or gems > best_gems[key]:
		best_gems[key] = gems
	_open_levels(world_of(index), level_number(index) + 1)
	var gated := world_gated_by(index)
	if gated > 0:
		_open_levels(gated, 1)  # William opens the Shadow Realm
	# your rank gives gems too (S 75, A 55, B 45...), every time you finish
	rank_gems_added = rank_gems(rank_for(index, time))
	gems_added = gems + rank_gems_added + int(pet_buff("gems"))
	gem_bag += gems_added
	stars_added = season_level_stars(index, rank_for(index, time))
	Clans.add_points(gems_added)  # every gem you win is a point for your clan
	save_progress()


# ---------------------------------------------------------------------
#  Ranks: S, A, B, C, D or F for your time on a level. The S time (in the
#  level file) is about how fast you go using all your powers as well as you
#  can, dash spammed the whole way (tools/s_times.py works it out).
# ---------------------------------------------------------------------
## [letter, the most time allowed (times the S time), colour, gems it gives],
## best first. The gems go in the gem bag every time you finish (the owner's
## numbers: S 75, A 55, B 45, D 5, F none).
const RANKS := [
	["S", 1.0, Color("ffd166"), 75],
	["A", 1.25, Color("5ef2c2"), 55],
	["B", 1.5, Color("6cb4ff"), 45],
	["C", 2.0, Color("ece4d0"), 35],
	["D", 3.0, Color("ff9f43"), 5],
	["F", INF, Color("e63946"), 0],
]


## The rank for a time on a level ("" if the level has no S time).
func rank_for(index: int, time: float) -> String:
	var s := s_time(index)
	if s <= 0.0 or time < 0.0:
		return ""
	for r in RANKS:
		if time <= s * r[1] + 0.0001:
			return r[0]
	return "F"


## The time to beat for the next rank up (-1 if you got an S, or no rank).
func next_rank_time(index: int, time: float) -> float:
	var s := s_time(index)
	var rank := rank_for(index, time)
	if rank == "" or rank == "S":
		return -1.0
	for i in RANKS.size():
		if RANKS[i][0] == rank:
			# rounded down, so a time shown like this really does get it
			return floorf(s * RANKS[i - 1][1] * 10.0) / 10.0
	return -1.0


## The gems a rank puts in the gem bag (0 for no rank).
static func rank_gems(rank: String) -> int:
	for r in RANKS:
		if r[0] == rank:
			return r[3]
	return 0


static func rank_color(rank: String) -> Color:
	for r in RANKS:
		if r[0] == rank:
			return r[2]
	return Config.COLOR_MUTED


# ---------------------------------------------------------------------
#  Skins
# ---------------------------------------------------------------------
## The skin the skull is wearing (a Dictionary, see scripts/skins.gd).
func current_skin() -> Dictionary:
	if skin_id == Skins.CUSTOM_ID:
		return custom_skin
	var s := Skins.find(skin_id)
	return s if not s.is_empty() else Skins.SKINS[0]


func owns_skin(id: String) -> bool:
	return id == "classic" or id in owned_skins


## Spends gems from the bag on a skin and puts it on. False if there aren't enough gems.
func buy_skin(id: String) -> bool:
	if owns_skin(id):
		wear_skin(id)
		return true
	var cost := Skins.price(id)
	if cost < 0 or not can_afford(cost):
		return false
	if not infinite_gems:
		gem_bag -= cost
	owned_skins.append(id)
	add_stat("skins")
	wear_skin(id)
	return true


## Opens a pack: spends its price and gives a random skin from it. A skin
## you already own gives back half the price instead. Returns {"id", "new",
## "refund"}, or an empty Dictionary if there aren't enough gems.
func open_pack(pack_id: String, free: bool = false) -> Dictionary:
	var pack := Skins.find_pack(pack_id)
	if pack.is_empty() or (not free and not can_afford(pack["price"])):
		return {}
	if not infinite_gems and not free:
		gem_bag -= int(pack["price"])
	var id := Skins.roll(pack_id)
	var out := {"id": id, "new": not owns_skin(id), "refund": 0}
	add_stat("packs")
	if out["new"]:
		owned_skins.append(id)
		add_stat("skins")
	else:
		out["refund"] = int(pack["price"]) / 2
		if not infinite_gems:
			gem_bag += out["refund"]
	save_progress()
	return out


## Every skin you own, in shop order (MAKE YOUR OWN last).
func owned_skin_ids() -> Array:
	var out := []
	for s in Skins.SKINS:
		if owns_skin(s["id"]):
			out.append(s["id"])
	if owns_skin(Skins.CUSTOM_ID):
		out.append(Skins.CUSTOM_ID)
	return out


# ---------------------------------------------------------------------
#  Pets (scripts/pets.gd; the shop's PETS tab)
# ---------------------------------------------------------------------
static func _pet_list(v) -> Array:
	var out := []
	if typeof(v) == TYPE_ARRAY:
		for id in v:
			if Pets.exists(str(id)) and not str(id) in out:
				out.append(str(id))
	return out


## Admins are the team: anyone who has a team skin (from its own code). Only
## they can activate the Mythic pets.
func is_admin() -> bool:
	for id in owned_skins:
		if Skins.find(id).has("team"):
			return true
	return false


## True once you've paid to activate this pet.
func owns_pet(id: String) -> bool:
	return id in active_pets


## True if the pet came out of the pack (activated or not).
func got_pet(id: String) -> bool:
	return id in got_pets or id in active_pets


func pet_is_dead(id: String) -> bool:
	return id in dead_pets


## Opens the pet pack. A pet you already got gives back half the price.
## Returns {"id", "new", "refund"}, or {} if there aren't enough gems.
func open_pet_pack(free: bool = false) -> Dictionary:
	var price: int = Pets.PACK["price"]
	if not free and not can_afford(price):
		return {}
	if not infinite_gems and not free:
		gem_bag -= price
	var id := Pets.roll()
	var out := {"id": id, "new": not got_pet(id), "refund": 0}
	add_stat("pet_packs")
	if out["new"]:
		got_pets.append(id)
	else:
		out["refund"] = price / 2
		if not infinite_gems:
			gem_bag += out["refund"]
	save_progress()
	return out


## Can this pet be activated now? ("" = yes, otherwise why not)
func pet_blocker(id: String) -> String:
	var pet := Pets.find(id)
	if pet.is_empty() or owns_pet(id):
		return "?"
	if pet.get("admin", false):
		return "" if is_admin() else "ADMINS ONLY"
	if not got_pet(id):
		return "Get it from the Pet Pack first!"
	return ""


## Pays a pet's cost to activate it (and brings it along).
func activate_pet(id: String) -> bool:
	var cost: int = Pets.find(id).get("cost", 0)
	if pet_blocker(id) != "" or not can_afford(cost):
		return false
	if not infinite_gems:
		gem_bag -= cost
	got_pets.erase(id)
	active_pets.append(id)
	pet_id = id
	save_progress()
	return true


## Brings a beaten pet back, for its "revive" gems.
func revive_pet(id: String) -> bool:
	var cost: int = Pets.find(id).get("revive", 0)
	if not pet_is_dead(id) or not can_afford(cost):
		return false
	if not infinite_gems:
		gem_bag -= cost
	dead_pets.erase(id)
	save_progress()
	return true


## The pet that comes with you ("" for none).
func bring_pet(id: String) -> void:
	if id == "" or owns_pet(id):
		pet_id = id
		save_progress()


## A pet was beaten in a level: it stays beaten until it's revived.
func pet_beaten(id: String) -> void:
	if Pets.find(id).has("revive") and not id in dead_pets:
		dead_pets.append(id)
		save_progress()


## The pet coming with you into a level right now, or {} (none, beaten, or
## an Angel Soldier outside THE HORDE). No pets in races.
func pet_for_level() -> Dictionary:
	if pet_id == "" or mode == "race" or not owns_pet(pet_id) or pet_is_dead(pet_id):
		return {}
	var pet := Pets.find(pet_id)
	if pet.get("horde_only", false) and mode != "horde":
		return {}
	return pet


## The little pets' buff: "gems", "speed" or "jump" (0 when it isn't yours).
func pet_buff(kind: String) -> float:
	var pet := pet_for_level()
	if pet.get("buff", "") != kind:
		return 0.0
	return float(pet["amount"])


func add_to_army(kind: String) -> bool:
	if pet_army.size() >= Pets.ARMY_MAX:
		return false
	pet_army.append(kind)
	return true


# ---------------------------------------------------------------------
#  ACHIEVEMENTS (title screen → ACHIEVEMENTS; the list is scripts/achievements.gd)
# ---------------------------------------------------------------------
func stat(key: String) -> int:
	var v = stats.get(key, 0)
	return v.size() if typeof(v) == TYPE_ARRAY else int(v)


func add_stat(key: String, n: int = 1) -> void:
	stats[key] = stat(key) + n


## Keeps the biggest number seen (like the best HORDE wave).
func best_stat(key: String, value: int) -> void:
	stats[key] = maxi(stat(key), value)


func _add_to_stat_list(key: String, index: int) -> void:
	var list = stats.get(key, [])
	if typeof(list) != TYPE_ARRAY:
		list = []
	if not index in list:
		list.append(index)
	stats[key] = list


## A save from before achievements came in has no counters yet: start them
## from what it already has (skins, pack skins, a spin, levels you made).
func _starting_stats() -> Dictionary:
	var out := {}
	var skins := 0
	var packs := 0
	for id in owned_skins:
		var s := Skins.find(id)
		if s.is_empty() or s.has("team") or id == "classic":
			continue
		skins += 1
		if s.has("pack"):
			packs += 1
	if owns_skin(Skins.CUSTOM_ID):
		skins += 1
	out["skins"] = skins
	out["packs"] = packs
	out["pet_packs"] = (got_pets.size() + active_pets.size()) if not is_admin() else 0
	out["spins"] = 1 if last_spin != "" else 0
	out["made"] = my_level_paths().size()
	return out


## The levels with a boss to beat (their index), from the level files.
func boss_levels() -> Array:
	var out := []
	for i in level_headers.size():
		if level_headers[i].get("boss", false):
			out.append(i)
	return out


func _beaten(index: int) -> bool:
	return best_times.has(str(index))


## How far along an achievement's goal you are, for one of the goal names
## used in Achievements.LIST.
func achievement_value(goal: String) -> int:
	match goal:
		"levels":
			var n := 0
			for i in level_count():
				if _beaten(i):
					n += 1
			return n
		"bosses":
			var n := 0
			for i in boss_levels():
				if _beaten(i):
					n += 1
			return n
		"reaper":
			for i in level_headers.size():
				if level_headers[i].get("reaper", false) and _beaten(i):
					return 1
			return 0
		"rank_a", "rank_s":
			var n := 0
			for key in best_times:
				var r := rank_for(int(key), float(best_times[key]))
				if r == "S" or (r == "A" and goal == "rank_a"):
					n += 1
			return n
		"pets":
			return active_pets.size()
		"pet_packs":
			return maxi(stat("pet_packs"), got_pets.size() + active_pets.size())
		"horde_kills":
			return horde_best
		"medals":
			return medal_count(1)
		"gold_medals":
			return medal_count(3)
		"skull_medals":
			return medal_count(4)
	return stat(goal)


## The number an achievement needs (-1 in the list = every boss level).
func achievement_target(a: Dictionary) -> int:
	var t: int = a["goal"][1]
	return maxi(boss_levels().size(), 1) if t < 0 else t


func achievement_done(id: String) -> bool:
	var a := Achievements.find(id)
	if a.is_empty():
		return false
	return achievement_value(a["goal"][0]) >= achievement_target(a)


func achievement_claimed(id: String) -> bool:
	return id in claimed_achievements


func can_claim(id: String) -> bool:
	return not achievement_claimed(id) and achievement_done(id)


## Takes an achievement's gems (into the gem bag). Returns the gems, or 0.
func claim_achievement(id: String) -> int:
	if not can_claim(id):
		return 0
	var gems: int = Achievements.find(id)["gems"]
	claimed_achievements.append(id)
	gem_bag += gems
	save_progress()
	return gems


## How many achievements are done but not claimed yet (the title screen's badge).
func claimable_count() -> int:
	var n := 0
	for a in Achievements.LIST:
		if can_claim(a["id"]):
			n += 1
	return n


# ---------------------------------------------------------------------
#  DAILY SPIN (title screen → the wheel in the top-right corner)
# ---------------------------------------------------------------------
## The wheel's slices, clockwise from the top. "gems" go in the gem bag; a
## "pack" slice opens a random pack for free (a skin you already own gives
## half the pack's price back, like in the shop). "weight" is the chance out
## of 100. Kept small on purpose (the owner: "don't make it too OP"): about
## 45 gems a day on average, less than one S rank (75).
const WHEEL := [
	{"gems": 10, "weight": 24, "color": Color("5a4a7a")},
	{"gems": 50, "weight": 10, "color": Color("2f8f83")},
	{"gems": 20, "weight": 22, "color": Color("8d1b26")},
	{"gems": 75, "weight": 7, "color": Color("3a6fb0")},
	{"gems": 30, "weight": 18, "color": Color("5a4a7a")},
	{"pack": true, "weight": 3, "color": Color("d9a441")},
	{"gems": 40, "weight": 12, "color": Color("8d1b26")},
	{"gems": 100, "weight": 4, "color": Color("9d4edd")},
]


## Today's date on the player's clock, "YYYY-MM-DD".
static func today() -> String:
	return Time.get_date_string_from_system()


func can_spin() -> bool:
	return last_spin != today()


## Seconds until midnight, when the next spin is ready.
static func seconds_to_next_spin() -> int:
	var t := Time.get_time_dict_from_system()
	return 86400 - (int(t["hour"]) * 3600 + int(t["minute"]) * 60 + int(t["second"]))


## Picks a slice by its weight (the wheel then turns to it).
static func roll_wheel() -> int:
	var total := 0
	for w in WHEEL:
		total += int(w["weight"])
	var pick := randi() % total
	for i in WHEEL.size():
		pick -= int(WHEEL[i]["weight"])
		if pick < 0:
			return i
	return 0


## Gives slice `index`'s prize and uses up today's spin. Returns {"gems"} or,
## for the pack slice, open_pack()'s {"id", "new", "refund", "pack"}.
## Empty if today's spin was already used.
func claim_spin(index: int) -> Dictionary:
	if not can_spin():
		return {}
	last_spin = today()
	add_stat("spins")
	add_season_stars(BattlePass.STAR_SPIN)
	var slice: Dictionary = WHEEL[index]
	var out := {}
	if slice.get("pack", false):
		var pack: Dictionary = Skins.PACKS[randi() % Skins.PACKS.size()]
		out = open_pack(pack["id"], true)
		out["pack"] = pack["id"]
	else:
		out = {"gems": int(slice["gems"])}
		gem_bag += out["gems"]
	save_progress()
	return out


# ---------------------------------------------------------------------
#  BATTLE PASS (title screen → BATTLE PASS; the track is scripts/battle_pass.gd)
# ---------------------------------------------------------------------
## A new month is a new season: rewards you reached last month but didn't
## claim are given now (season_news says what, for the title screen), then the
## stars start again. Returns true if the season changed (save afterwards).
func check_season() -> bool:
	var now := BattlePass.season_of(today())
	if bp_season == now:
		return false
	if bp_season != "":
		var news := {"season": bp_season, "gems": 0, "skins": [], "packs": 0}
		for t in BattlePass.tiers_reached(bp_stars):
			if t in bp_claimed:
				continue
			var got := _give_tier(bp_season, t)
			news["gems"] += int(got.get("gems", 0)) + int(got.get("refund", 0))
			if got.has("skin"):
				news["skins"].append(got["skin"])
			if got.has("pack"):
				news["packs"] += 1
		if news["gems"] > 0 or not news["skins"].is_empty() or news["packs"] > 0:
			season_news = news
	bp_season = now
	bp_stars = 0
	bp_claimed = []
	return true


## Adds BATTLE PASS stars (doesn't save). Returns how many were added.
func add_season_stars(n: int) -> int:
	check_season()
	var before := bp_stars
	bp_stars = mini(bp_stars + maxi(n, 0), BattlePass.max_stars())
	best_stat("bp_tier", BattlePass.tiers_reached(bp_stars))  # for ACHIEVEMENTS
	return bp_stars - before


## Stars for finishing a level: each level gives them RUNS_PER_DAY times a
## day, and the first level of the day gives a bonus.
func season_level_stars(index: int, rank: String) -> int:
	var day := today()
	if str(bp_runs.get("day", "")) != day:
		bp_runs = {"day": day}
	var key := str(index)
	var runs := int(bp_runs.get(key, 0))
	if runs >= BattlePass.RUNS_PER_DAY:
		return 0
	var n := BattlePass.level_stars(rank)
	if bp_runs.size() == 1:  # only "day": the first level finished today
		n += BattlePass.STAR_DAY_BONUS
	bp_runs[key] = runs + 1
	return add_season_stars(n)


func season_tier_ready(t: int) -> bool:
	return t < BattlePass.tiers_reached(bp_stars) and not t in bp_claimed


func season_claimable_count() -> int:
	var n := 0
	for t in BattlePass.tier_count():
		if season_tier_ready(t):
			n += 1
	return n


## Takes a tier's reward. Returns what it gave ({"gems"}, {"skin"} or the
## pack's {"id", "new", "refund", "pack"}), or {} if it isn't ready.
func claim_season_tier(t: int) -> Dictionary:
	check_season()
	if not season_tier_ready(t):
		return {}
	bp_claimed.append(t)
	var out := _give_tier(bp_season, t)
	save_progress()
	return out


## Gives tier `t` of `season`'s track (doesn't save or mark it claimed).
func _give_tier(season: String, t: int) -> Dictionary:
	var tier: Dictionary = BattlePass.TIERS[t]
	if tier.has("gems"):
		gem_bag += int(tier["gems"])
		return {"gems": int(tier["gems"])}
	if tier.has("skin"):
		var id := BattlePass.tier_skin(season, t)
		if not owns_skin(id):
			owned_skins.append(id)
			add_stat("skins")
		return {"skin": id}
	if tier.get("pack", "") == "pet":
		var out := open_pet_pack(true)
		out["pack"] = "pet"
		return out
	var pack: Dictionary = Skins.PACKS[randi() % Skins.PACKS.size()]
	var got := open_pack(pack["id"], true)
	got["pack"] = pack["id"]
	return got


func can_afford(cost: int) -> bool:
	return infinite_gems or gem_bag >= cost


## The gem bag as text: "1,250" or "INFINITE".
func gem_text() -> String:
	return "INFINITE" if infinite_gems else Skins.format_gems(gem_bag)


func wear_skin(id: String) -> void:
	if owns_skin(id) and Skins.exists(id):
		skin_id = id
		save_progress()


## Secret codes (title screen → CODE, or just type one there). They're kept
## only as SHA-256 hashes because this code is public: never write a code
## itself in the code, the docs or a commit. Each one unlocks every level and
## sets your best time on every level to the time next to it. Not case
## sensitive, spaces don't matter.
const CODES := {
	"d87c4581fc345b94449702d0ed8e954adaaa07ee86417decdf0a07fad4b9d4dd": 0.0,
}
const MAX_CODE_LENGTH := 16

## Gem codes (also typed on the title screen, also kept only as salted SHA-256
## hashes, see `_gem_hash`): hash -> gems; each one puts gems in the gem bag,
## once per save file (`used_gem_codes`).
const GEM_SALT := "b90de201c49a4d27"
const GEM_CODES := {
	"624f49d6d4e40d1c40bfad313fea721aca725a30a91080f4f799c5951e10f93e": 5000,  # elias, 2026-12-17
}

## The infinite gems code (only its SHA-256 hash): turns infinite gems on.
const INFINITE_CODE := "946804eb79155fae2e00241884cc2e1f9ad4e0b29cf4a539d977bb38f55dde3e"

## Skin codes: each gives one skin that's never for sale (a "team" skin in
## Skins.SKINS). Salted SHA-256 hashes only: hash -> skin id.
const SKIN_SALT := "e8c8b35c786b4e29"
const SKIN_CODES := {
	"d39d5eeaff0f2dc082088f5134d5db8d6e9d1332f71a5259348faa884b695d7e": "team_skull",
	"afb4a8b02c6c56d922e3462a4ab4be884889441e038366256351ce9bfc32d816": "team_risaan",
	"0a006e5c0d16094b202a366a7f3ca05db1a440ea58d7ff663e3cfd86c271e22d": "team_jett",
	"28c3dd4bbcd8fe36059cc954c810e41c91e4fdc5ce2611d187d1a38d549fa2be": "team_aiden",
	"0c0c16f4d2951d29505eef6e226d61cb740632ea0a3a0e851e083690c91547e6": "team_william",
	"bd368d71f193136925e5b0c537c947660d04487277ac9c2837ff22b3cb04282e": "team_cole",
	"760ed789e4857486290c5ec54ae723ced7990c41e027e76440869b021e3853c8": "team_joey",
	"8bb9390f392a553ed2cc1e3514b2e65a94c6e6060e5725e4a70103b0a6de031f": "team_calvin",
	"c3ea9b5a1bba943c35f5cbc17f5533cbc13a1d89dcf65f996f95b965e8008c5b": "team_sam",
	"b44b8918b36f02e7590ff455092dfb269180ff25491651770c33962091425126": "team_rosie",
	"03e60e262a33c72a31aa2922670ab13c2640d45fc3cc52575f30e633e8ac3086": "team_tim",
	"42c38c63da3fba9fe3da9bc9928ded9f553e1f6acbdabfa2190860d836954ad0": "team_tucker",
	"02f53af8bda8f2dcd783760c7b3aa0b9ef84e81ef8b8724a162ff8d637572840": "team_jhon",
	"3442dc6bdb72d5146ce0c841d0936ea27727a820e964ccc0474a528de1156c3f": "team_noah",
	"1006a65684f6f192f55ef0b0ef4bfe74807720011a1dd613958c54ebd04838f8": "team_chance",
}


## The ban code (salted SHA-256 hash only): bans this save for good. It can't
## be undone in the game (elias: "no it cant be undone").
const BAN_SALT := "d69a3f2209c7d791"
const BAN_CODE := "90163a58c02fe44a3cd44e82df65f5e43f0c65b37bf0c65918e3bcc86e9e11a3"


static func _code_hash(code: String) -> String:
	return code.strip_edges().to_lower().replace(" ", "").sha256_text()


static func _gem_hash(code: String) -> String:
	return (GEM_SALT + code.strip_edges().to_lower().replace(" ", "")).sha256_text()


## True if `code` is any secret code (a level code, a gem code, a skin
## code or the infinite gems code).
func is_code(code: String) -> bool:
	var h := _code_hash(code)
	return code_time(code) >= 0.0 or GEM_CODES.has(_gem_hash(code)) or is_infinite_code(code) \
		or skin_code(code) != "" or is_ban_code(code) or Chat.is_owner_code(code)


func is_ban_code(code: String) -> bool:
	return (BAN_SALT + code.strip_edges().to_lower().replace(" ", "")).sha256_text() == BAN_CODE


## Bans this save if `code` is the ban code (saved straight away, then the
## BANNED screen takes over). Returns true if it was the ban code.
func try_ban_code(code: String) -> bool:
	if not is_ban_code(code):
		return false
	banned = true
	save_progress()
	return true


func is_infinite_code(code: String) -> bool:
	return _code_hash(code) == INFINITE_CODE


## Turns infinite gems on if `code` is the infinite gems code. Returns 1 if it
## did, 0 if they're already on, or -1 if `code` isn't that code.
func try_infinite_code(code: String) -> int:
	if not is_infinite_code(code):
		return -1
	if infinite_gems:
		return 0
	infinite_gems = true
	save_progress()
	return 1


## Puts a gem code's gems in the bag. Returns the gems added, 0 if this save
## already used the code, or -1 if `code` isn't a gem code.
func try_gem_code(code: String) -> int:
	var h := _gem_hash(code)
	if not GEM_CODES.has(h):
		return -1
	if h in used_gem_codes:
		return 0
	used_gem_codes.append(h)
	gem_bag += int(GEM_CODES[h])
	save_progress()
	return int(GEM_CODES[h])


## The skin a skin code gives, or "".
func skin_code(code: String) -> String:
	var h := (SKIN_SALT + code.strip_edges().to_lower().replace(" ", "")).sha256_text()
	return SKIN_CODES.get(h, "")


## Gives a skin code's skin and puts it on. Returns the skin's id ("" if `code`
## isn't a skin code).
func try_skin_code(code: String) -> String:
	var id := skin_code(code)
	if id == "":
		return ""
	if not owns_skin(id):
		owned_skins.append(id)
	skin_id = id
	save_progress()
	return id


## The best time a code gives (seconds), or -1 if `code` isn't a code.
func code_time(code: String) -> float:
	return CODES.get(_code_hash(code), -1.0)


## Returns true (unlocking every level and setting every best time) if `code`
## is one of the secret codes.
func try_code(code: String) -> bool:
	var t := code_time(code)
	if t < 0.0:
		return false
	_open_everything()
	# real best times are kept: the code score is separate (the level menu switches)
	code_best = t if code_best < 0.0 else minf(code_best, t)
	show_code_scores = true
	seen_intro = true
	save_progress()
	return true


func save_progress() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("progress", "opened", opened)
	cfg.set_value("progress", "classic_count", world_size(0))
	var sizes: Array = []
	for w in world_count():
		sizes.append(world_size(w))
	cfg.set_value("progress", "world_sizes", sizes)
	cfg.set_value("progress", "best_times", best_times)
	cfg.set_value("progress", "code_best", code_best)
	cfg.set_value("settings", "show_code_scores", show_code_scores)
	cfg.set_value("progress", "best_gems", best_gems)
	cfg.set_value("progress", "seen_intro", seen_intro)
	cfg.set_value("progress", "gem_bag", gem_bag)
	cfg.set_value("progress", "owned_skins", owned_skins)
	cfg.set_value("progress", "used_gem_codes", used_gem_codes)
	cfg.set_value("progress", "admin_gifts", admin_gifts)
	cfg.set_value("progress", "horde_best", horde_best)
	cfg.set_value("progress", "iron_best", iron_best)
	cfg.set_value("progress", "speed_best", speed_best)
	cfg.set_value("progress", "last_spin", last_spin)
	cfg.set_value("progress", "bp_season", bp_season)
	cfg.set_value("progress", "bp_stars", bp_stars)
	cfg.set_value("progress", "bp_claimed", bp_claimed)
	cfg.set_value("progress", "bp_runs", bp_runs)
	cfg.set_value("progress", "got_pets", got_pets)
	cfg.set_value("progress", "active_pets", active_pets)
	cfg.set_value("progress", "dead_pets", dead_pets)
	cfg.set_value("progress", "pet_army", pet_army)
	cfg.set_value("progress", "stats", stats)
	cfg.set_value("progress", "achievements", claimed_achievements)
	cfg.set_value("settings", "pet", pet_id)
	cfg.set_value("progress", "infinite_gems", infinite_gems)
	cfg.set_value("progress", "gem_reset", GEM_RESET)
	cfg.set_value("progress", "skin_revoke", _latest_revoke())
	cfg.set_value("settings", "skin", skin_id)
	cfg.set_value("settings", "custom_skin", custom_skin)
	cfg.set_value("settings", "touch_layout", touch_layout)
	cfg.set_value("settings", "username", username)
	cfg.set_value("settings", "world", world)
	cfg.set_value("settings", "music_on", music_on)
	cfg.set_value("progress", "banned", banned)
	cfg.save(SAVE_PATH)


func load_progress() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) != OK:
		return
	best_times = cfg.get_value("progress", "best_times", {})
	best_gems = cfg.get_value("progress", "best_gems", {})
	var saved_stats = cfg.get_value("progress", "stats", {})
	stats = saved_stats if typeof(saved_stats) == TYPE_DICTIONARY else {}
	_load_opened(cfg)
	code_best = cfg.get_value("progress", "code_best", -1.0)
	show_code_scores = cfg.get_value("settings", "show_code_scores", false)
	# older saves wrote code times straight into the best times: no real run
	# is that fast, so move them over to the code score
	for key in best_times.keys():
		if best_times[key] <= 0.1001:
			code_best = best_times[key] if code_best < 0.0 else minf(code_best, best_times[key])
			best_times.erase(key)
	seen_intro = cfg.get_value("progress", "seen_intro", has_progress())
	touch_layout = cfg.get_value("settings", "touch_layout", {})
	username = str(cfg.get_value("settings", "username", ""))
	music_on = bool(cfg.get_value("settings", "music_on", true))
	world = clampi(int(cfg.get_value("settings", "world", 0)), 0, maxi(world_count() - 1, 0))
	if not world_unlocked(world):
		world = 0
	gem_bag = maxi(int(cfg.get_value("progress", "gem_bag", 0)), 0)
	owned_skins = ["classic"]
	var owned = cfg.get_value("progress", "owned_skins", [])
	if typeof(owned) == TYPE_ARRAY:
		for id in owned:
			if Skins.exists(str(id)) and not str(id) in owned_skins:
				owned_skins.append(str(id))
	var used = cfg.get_value("progress", "used_gem_codes", [])
	used_gem_codes = used if typeof(used) == TYPE_ARRAY else []
	var gifts = cfg.get_value("progress", "admin_gifts", [])
	admin_gifts = gifts if typeof(gifts) == TYPE_ARRAY else []
	horde_best = maxi(int(cfg.get_value("progress", "horde_best", 0)), 0)
	var iron = cfg.get_value("progress", "iron_best", {})
	iron_best = iron if typeof(iron) == TYPE_DICTIONARY else {}
	var speed = cfg.get_value("progress", "speed_best", {})
	speed_best = speed if typeof(speed) == TYPE_DICTIONARY else {}
	last_spin = str(cfg.get_value("progress", "last_spin", ""))
	bp_season = str(cfg.get_value("progress", "bp_season", ""))
	bp_stars = clampi(int(cfg.get_value("progress", "bp_stars", 0)), 0, BattlePass.max_stars())
	bp_claimed = []
	var bpc = cfg.get_value("progress", "bp_claimed", [])
	if typeof(bpc) == TYPE_ARRAY:
		for t in bpc:
			if int(t) >= 0 and int(t) < BattlePass.tier_count() and not int(t) in bp_claimed:
				bp_claimed.append(int(t))
	var runs = cfg.get_value("progress", "bp_runs", {})
	bp_runs = runs if typeof(runs) == TYPE_DICTIONARY else {}
	got_pets = _pet_list(cfg.get_value("progress", "got_pets", []))
	active_pets = _pet_list(cfg.get_value("progress", "active_pets", []))
	dead_pets = _pet_list(cfg.get_value("progress", "dead_pets", []))
	var army = cfg.get_value("progress", "pet_army", [])
	pet_army = []
	if typeof(army) == TYPE_ARRAY:
		for k in army:
			if pet_army.size() < Pets.ARMY_MAX:
				pet_army.append(str(k))
	pet_id = str(cfg.get_value("settings", "pet", ""))
	if not owns_pet(pet_id):
		pet_id = ""
	var claimed = cfg.get_value("progress", "achievements", [])
	claimed_achievements = []
	if typeof(claimed) == TYPE_ARRAY:
		for id in claimed:
			if not str(id) in claimed_achievements:
				claimed_achievements.append(str(id))
	if typeof(stats) != TYPE_DICTIONARY or stats.is_empty():
		stats = _starting_stats()  # (read and moved over in _load_opened)
	infinite_gems = bool(cfg.get_value("progress", "infinite_gems", false))
	banned = bool(cfg.get_value("progress", "banned", false))
	# gems were reset: older saves start again with an empty gem bag
	# (skins already bought are kept)
	var reset_gems := int(cfg.get_value("progress", "gem_reset", 0)) < GEM_RESET
	if reset_gems:
		gem_bag = 0
		infinite_gems = false
		used_gem_codes = []
	var revoked := _revoke_skins(int(cfg.get_value("progress", "skin_revoke", 0)))
	custom_skin = Skins.clean_custom(cfg.get_value("settings", "custom_skin", {}))
	skin_id = str(cfg.get_value("settings", "skin", "classic"))
	if not owns_skin(skin_id) or not Skins.exists(skin_id):
		skin_id = "classic"
	var new_season := check_season()
	if reset_gems or revoked or new_season:
		save_progress()


func _latest_revoke() -> int:
	var n := 0
	for k in SKIN_REVOKES:
		n = maxi(n, int(k))
	return n


## Takes away the skins of every SKIN_REVOKES entry newer than `done` (the
## save's "skin_revoke"). A player who is no longer an admin also loses the
## admins-only pets (and the Shapeshifter's army). True if anything changed.
func _revoke_skins(done: int) -> bool:
	if done >= _latest_revoke():
		return false
	for k in SKIN_REVOKES:
		if int(k) > done:
			for id in SKIN_REVOKES[k]:
				owned_skins.erase(id)
	if not is_admin():
		for list in [got_pets, active_pets, dead_pets]:
			for id in list.duplicate():
				if Pets.find(id).get("admin", false):
					list.erase(id)
		if not "shifter" in active_pets:
			pet_army = []
		if not owns_pet(pet_id):
			pet_id = ""
	return true


## Reads which levels are open, and moves older saves over:
##  - saves from before per-world progress kept one "unlocked" count over the
##    whole list (classic, then the Shadow Realm);
##  - a world's level indices move when a world before it gets new levels, so
##    best times, gems and achievement lists are moved to where their level is
##    now ("world_sizes" is saved; older saves only had "classic_count").
func _load_opened(cfg: ConfigFile) -> void:
	var old_classic := int(cfg.get_value("progress", "classic_count", 80))
	opened = [1]
	var saved = cfg.get_value("progress", "opened", []) if cfg.has_section_key("progress", "opened") else null
	if typeof(saved) == TYPE_ARRAY:
		for w in (saved as Array).size():
			_open_levels(w, int(saved[w]))
	else:
		var u := int(cfg.get_value("progress", "unlocked", 1))
		_open_levels(0, mini(u, old_classic))
		if u > old_classic:
			_open_levels(1, u - old_classic)
	# where each world started in the old save ("world_sizes"; older saves only
	# kept the classic count, and had nothing past the Shadow Realm)
	var old_sizes: Array = cfg.get_value("progress", "world_sizes", [old_classic, 1 << 20])
	var old_firsts: Array = []
	var at := 0
	for n in old_sizes:
		old_firsts.append(at)
		at += int(n)
	var moved := false
	for w in mini(old_firsts.size(), world_count()):
		if int(old_firsts[w]) != world_first(w):
			moved = true
	if moved:
		best_times = _move_keys(best_times, old_firsts, old_sizes)
		best_gems = _move_keys(best_gems, old_firsts, old_sizes)
		for list_name in ["flawless", "all_gems"]:
			var lst = stats.get(list_name, null)
			if typeof(lst) == TYPE_ARRAY:
				var out: Array = []
				for i in lst:
					var j := _moved_index(int(i), old_firsts, old_sizes)
					if j >= 0:
						out.append(j)
				stats[list_name] = out
	# a beaten level always opens the one after it (so new levels after the
	# last one you beat open up), and its gate opens its world
	for key in best_times.keys():
		var i := int(key)
		if i >= 0 and i < level_count():
			_open_levels(world_of(i), level_number(i) + 1)
			if world_gated_by(i) > 0:
				_open_levels(world_gated_by(i), 1)
	if float(cfg.get_value("progress", "code_best", -1.0)) >= 0.0:
		_open_everything()  # a code opens every level, new ones too


## An old save's level index, moved to where that level is now (-1 if its
## world is gone).
func _moved_index(i: int, old_firsts: Array, old_sizes: Array) -> int:
	for w in range(old_firsts.size() - 1, -1, -1):
		if i >= int(old_firsts[w]):
			if w >= world_count():
				return -1
			return world_first(w) + (i - int(old_firsts[w]))
	return i


func _move_keys(d: Dictionary, old_firsts: Array, old_sizes: Array) -> Dictionary:
	var out := {}
	for key in d.keys():
		var j := _moved_index(int(key), old_firsts, old_sizes)
		if j >= 0:
			out[str(j)] = d[key]
	return out


func reset_progress() -> void:
	opened = [1]
	best_times = {}
	best_gems = {}
	code_best = -1.0
	show_code_scores = false
	save_progress()


## The best time the level menu shows for a level: the real one, or the code
## score when the menu is switched to code scores. -1 if there isn't one.
func shown_best(index: int) -> float:
	if show_code_scores and code_best >= 0.0:
		return code_best
	return best_times.get(str(index), -1.0)


static func format_time(seconds: float) -> String:
	var m := int(seconds) / 60
	var s := fmod(seconds, 60.0)
	return "%d:%04.1f" % [m, s]


# ---------------------------------------------------------------------
#  Controls (set up in code so they're easy to find and change)
# ---------------------------------------------------------------------
func _setup_input() -> void:
	_add_action("move_left", [KEY_A, KEY_LEFT], [JOY_BUTTON_DPAD_LEFT], [[JOY_AXIS_LEFT_X, -1.0]])
	_add_action("move_right", [KEY_D, KEY_RIGHT], [JOY_BUTTON_DPAD_RIGHT], [[JOY_AXIS_LEFT_X, 1.0]])
	_add_action("move_down", [KEY_S, KEY_DOWN], [JOY_BUTTON_DPAD_DOWN], [[JOY_AXIS_LEFT_Y, 1.0]])
	# UP is also jump; on its own it's only used by the donut's wall roll
	_add_action("move_up", [KEY_W, KEY_UP], [JOY_BUTTON_DPAD_UP], [[JOY_AXIS_LEFT_Y, -1.0]])
	_add_action("jump", [KEY_SPACE, KEY_W, KEY_UP, KEY_Z], [JOY_BUTTON_A])
	_add_action("dash", [KEY_SHIFT, KEY_X, KEY_K], [JOY_BUTTON_X, JOY_BUTTON_RIGHT_SHOULDER])
	# a skin's abilities (scripts/abilities.gd): the first key is a legendary skin's power
	_add_action("power", [KEY_C], [JOY_BUTTON_Y])
	_add_action("power2", [KEY_V], [JOY_BUTTON_B])
	_add_action("power3", [KEY_B], [JOY_BUTTON_LEFT_SHOULDER])
	_add_action("pause", [KEY_ESCAPE, KEY_P], [JOY_BUTTON_START])
	_add_action("restart", [KEY_R], [JOY_BUTTON_BACK])


func _add_action(action: String, keys: Array, buttons: Array = [], axes: Array = []) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action, 0.3)
	for k in keys:
		var e := InputEventKey.new()
		e.physical_keycode = k
		InputMap.action_add_event(action, e)
	for b in buttons:
		var e := InputEventJoypadButton.new()
		e.button_index = b
		InputMap.action_add_event(action, e)
	for a in axes:
		var e := InputEventJoypadMotion.new()
		e.axis = a[0]
		e.axis_value = a[1]
		InputMap.action_add_event(action, e)
