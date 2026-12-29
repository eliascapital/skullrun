extends Node
## IRON HEART (title screen → GAMEMODE → IRON HEART): every boss of the worlds
## you pick, back to back, against one clock. You start right in each boss's
## arena; beat it and you're whisked off to the next one. Die once and your
## iron heart breaks: the rush is over and you start again from the first boss.
##
## The level scene adds this node when Game.mode == "rush" (Game.start_rush).
## The run itself (which levels, which stage, the time so far) lives in Game.

## Map characters left out in a rush: the Reaper's chase (`Y`/`Z`) and fight
## (`r`), Alexandra's caged babies (`q`, so she fights as soon as you walk in)
## and Griselda (`&`).
const SKIP := "YZrq&"
## Seconds between a boss going down and the next one.
const NEXT_WAIT := 2.6
## How far into the arena (in tiles, from its left wall) the skull starts.
const START_IN := 3

## The bosses by map character, for the picker on the title screen.
const BOSSES := {
	"K": "THE BONE KING", "L": "MORTIS THE LICH", "A": "ALETHEA THE CLOWN",
	"O": "JETT THE SCARECROW", "u": "ALEXANDRA THE UNICORN", "n": "BEN THE ZOMBIE",
	"j": "KING GOLIATH", "p": "WILLIAM THE WARP DEMON", "(": "THE PHANTOM RIDER",
	"`": "THE EDIT GOD",
	"_": "THE SKELETON COMMANDER",
	"\\": "CHARLOTTE THE MUSIC GODDESS",
	"$": "THE WHISPERING WILLOW",
	"☾": "LUNOX THE MOON GOLEM",
	"☠": "CAPTAIN ZORB",
	"❄": "FROSTFANG THE ICE DRAGON",
}

var level: Node
var player: Node
var hud: Node
var over := false  # the boss is beaten or the skull is gone: nothing more happens here


## The map with the rush's SKIP characters taken out.
static func strip(rows: Array) -> Array:
	var out: Array = []
	for row in rows:
		var s: String = row
		for c in SKIP:
			s = s.replace(c, ".")
		out.append(s)
	return out


## Where the skull starts: a few tiles in from the left wall of the boss's
## arena (the open space on the boss's row), standing on the floor.
static func arena_start(lv: Node, boss_cell: Vector2) -> Vector2:
	var x := boss_cell.x
	var steps := 0
	while steps < 60 and not lv.is_solid_at(Vector2(x - 32.0, boss_cell.y)):
		x -= 32.0
		steps += 1
	x = minf(x + START_IN * 32.0, boss_cell.x - 4 * 32.0)
	return Vector2(x, boss_cell.y)


func _ready() -> void:
	player.stay_dead = true  # one life (and Sam the Ham's spare hearts don't count either)
	player.died.connect(_on_died)


func _on_died() -> void:
	if over:
		return
	over = true
	level.running = false
	Sfx.play("death", 0.7)
	get_tree().create_timer(1.2).timeout.connect(
		hud.show_iron_over.bind(Game.rush_stage, Game.rush_levels.size(), level.time, level.boss_name))


## The level's boss is beaten: on to the next one (or the finish).
func boss_down() -> void:
	if over:
		return
	over = true
	level.running = false
	player.frozen = true  # nothing left over can hurt the skull now
	Game.rush_time = level.time
	var n: int = Game.rush_stage + 1
	var total: int = Game.rush_levels.size()
	Sfx.play("win")
	if n >= total:
		hud.show_banner("%s IS DEFEATED!\nTHAT WAS THE LAST ONE!" % level.boss_name, 2.4, 28)
		get_tree().create_timer(NEXT_WAIT).timeout.connect(_finish)
	else:
		hud.show_banner("%s IS DEFEATED!\nBOSS %d OF %d DONE. NEXT!" % [level.boss_name, n, total], 2.4, 28)
		get_tree().create_timer(NEXT_WAIT).timeout.connect(Game.rush_next)


func _finish() -> void:
	var best_before: float = Game.iron_best.get(Game.rush_key, -1.0)
	var new_best := Game.finish_rush(level.time)
	hud.show_iron_done(level.time, Game.rush_levels.size(), Game.iron_best.get(Game.rush_key, level.time),
		new_best and best_before > 0.0, Game.rush_gems_added)
