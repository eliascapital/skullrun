extends Node
## SPEEDRUN (title screen → GAMEMODE → SPEEDRUN): the normal levels against the
## clock. A big timer with hundredths, a see-through ghost of your fastest
## speedrun on the level, splits at every lantern (checkpoint), and a medal for
## your time (Game.MEDALS: bronze, silver, gold and the skull medal).
##
## The level scene adds this node when Game.mode == "speedrun" (Game.start_speedrun).
## The ghost is recorded against the level's clock (`level.time`), which starts
## when you first move and stops in cutscenes, so it always lines up with you.

const UI = preload("res://scripts/ui/ui.gd")
const Skins = preload("res://scripts/skins.gd")
const FONT = preload("res://assets/fonts/rubik_medium.tres")

## Ghost frames per second of level time.
const RATE := 30.0
## The ghost jumps (no sliding) between frames farther apart than this: a warp
## or a respawn.
const SNAP := 72.0
## How long a split stays on screen.
const SPLIT_SHOW := 2.4
## The longest run kept as a ghost (in seconds): 10 minutes.
const MAX_TIME := 600.0

var level: Node
var player: Node
var hud: Node

var ghost: Dictionary = {}  # your best speedrun here (Game.load_ghost), {} if none
var _frames := PackedFloat32Array()  # this run: t, x, y, facing (0 = gone) per frame
var _splits := {}  # this run: checkpoint "x,y" -> level time
var _next_t := 0.0
var _done := false

var _ghost_node: Node2D
var _layer: CanvasLayer
var _timer: Label
var _split: Label
var _split_left := 0.0


func _ready() -> void:
	ghost = Game.load_ghost(Game.current_level)
	if not ghost.is_empty():
		_ghost_node = GhostSkull.new()
		_ghost_node.run = self
		level.objects.add_child(_ghost_node)
	_build_ui()


func _build_ui() -> void:
	_layer = CanvasLayer.new()
	_layer.layer = 9  # under the HUD's pause and level-complete screens
	add_child(_layer)
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layer.add_child(root)
	var box := VBoxContainer.new()
	box.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	box.offset_left = -160
	box.offset_right = 160
	box.offset_top = -86
	box.offset_bottom = -10
	box.alignment = BoxContainer.ALIGNMENT_END
	box.add_theme_constant_override("separation", 0)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(box)
	_split = _outlined(UI.make_label("", 22, Config.COLOR_GEM))
	_split.modulate.a = 0.0
	box.add_child(_split)
	_timer = _outlined(UI.make_label("0:00.00", 38, Config.COLOR_BONE))
	box.add_child(_timer)


func _outlined(l: Label) -> Label:
	l.add_theme_color_override("font_outline_color", Config.COLOR_BG)
	l.add_theme_constant_override("outline_size", 8)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func _physics_process(_delta: float) -> void:
	if _done or not player.has_moved:
		return
	var t: float = level.time
	if t < _next_t or t > MAX_TIME:
		return
	_next_t = t + 1.0 / RATE
	_record(t)


func _record(t: float) -> void:
	var p: Vector2 = player.global_position
	var f: float = 0.0 if player.dead else float(player.facing) * clampf(float(player.draw_scale), 0.05, 1.0)
	_frames.append_array([t, p.x, p.y, f])


func _process(delta: float) -> void:
	var t: float = level.time
	_timer.text = Game.format_split(t)
	var ghost_time := float(ghost.get("time", -1.0))
	# the timer turns red once you're slower than your best
	_timer.add_theme_color_override("font_color",
		Config.COLOR_ACCENT if ghost_time > 0.0 and t > ghost_time and not _done else Config.COLOR_BONE)
	if _split_left > 0.0:
		_split_left -= delta
		_split.modulate.a = clampf(_split_left / 0.4, 0.0, 1.0)


## The level's `_on_checkpoint`: a split against the ghost at the same lantern.
func checkpoint(cp: Node2D) -> void:
	var key := "%d,%d" % [roundi(cp.global_position.x), roundi(cp.global_position.y)]
	if _splits.has(key) or _done:
		return
	_splits[key] = level.time
	var theirs = ghost.get("splits", {}).get(key)
	if theirs == null:
		return
	_show_split(float(level.time) - float(theirs))


func _show_split(diff: float) -> void:
	var ahead := diff <= 0.0
	_split.text = ("-" if ahead else "+") + Game.format_split(diff)
	_split.add_theme_color_override("font_color", Config.COLOR_GEM if ahead else Config.COLOR_ACCENT)
	_split_left = SPLIT_SHOW
	_split.modulate.a = 1.0


## The level's exit: keeps the time (and the ghost, if it's your best).
## Returns what the level-complete screen shows.
func finish(time: float) -> Dictionary:
	_done = true
	_record(time)
	var old := Game.speed_best_of(Game.current_level)
	var best := Game.finish_speedrun(Game.current_level, time)
	# (no ghost yet, e.g. the browser forgot it: this run becomes the ghost)
	if (best or ghost.is_empty()) and time <= MAX_TIME:
		Game.save_ghost(Game.current_level, {"time": time, "skin": Game.skin_id,
			"frames": _frames, "splits": _splits})
	var ghost_time := float(ghost.get("time", -1.0))
	if ghost_time > 0.0:
		_show_split(time - ghost_time)
	return {"best": best, "old": old, "medal": Game.medal_of(Game.current_level),
		"run_medal": Game.medal_for(Game.current_level, time), "new_medal": Game.medal_gems_added > 0,
		"gems": Game.medal_gems_added, "ghost": ghost_time}


## Where the ghost is at level time `t`: Vector3(x, y, facing), facing 0 = not there.
func ghost_at(t: float) -> Vector3:
	var fr: PackedFloat32Array = ghost.get("frames", PackedFloat32Array())
	var n := fr.size() / 4
	if n == 0:
		return Vector3.ZERO
	# the first frame after t (binary search)
	var lo := 0
	var hi := n
	while lo < hi:
		var mid := (lo + hi) / 2
		if fr[mid * 4] <= t:
			lo = mid + 1
		else:
			hi = mid
	if lo == 0:
		return Vector3(fr[1], fr[2], fr[3])
	if lo >= n:
		var e := (n - 1) * 4
		return Vector3(fr[e + 1], fr[e + 2], fr[e + 3])
	var a := (lo - 1) * 4
	var b := lo * 4
	var pa := Vector2(fr[a + 1], fr[a + 2])
	var pb := Vector2(fr[b + 1], fr[b + 2])
	if pa.distance_to(pb) > SNAP or fr[a + 3] == 0.0 or fr[b + 3] == 0.0:
		return Vector3(pa.x, pa.y, fr[a + 3])
	var k := clampf((t - fr[a]) / maxf(fr[b] - fr[a], 0.0001), 0.0, 1.0)
	var p := pa.lerp(pb, k)
	return Vector3(p.x, p.y, fr[a + 3] if k < 0.5 else fr[b + 3])


## Your best run, drawn as a see-through skull wearing the skin you had on.
class GhostSkull extends Node2D:
	var run: Node
	var _skin: Dictionary
	var _time := 0.0
	var _facing := 1.0
	var _shown := 0.0

	func _ready() -> void:
		_skin = Skins.find(str(run.ghost.get("skin", "classic")))
		if _skin.is_empty():
			_skin = Skins.find("classic")
		modulate = Color(0.75, 0.9, 1.0, 0.45)

	func _process(delta: float) -> void:
		_time += delta
		var t: float = run.level.time
		var g: Vector3 = run.ghost_at(t)
		var end := float(run.ghost.get("time", 0.0))
		# fades out once it's through the exit
		var target := 0.0 if g.z == 0.0 or t > end + 0.05 else 1.0
		_shown = move_toward(_shown, target, delta * 4.0)
		position = Vector2(g.x, g.y)
		if g.z != 0.0:
			_facing = g.z
		queue_redraw()

	func _draw() -> void:
		if _shown <= 0.0:
			return
		var s := absf(_facing) * _shown
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(s, s))
		Skins.draw_skin(self, Vector2(0, 0.5), 12.5, _skin, _time, signf(_facing))
		draw_set_transform(Vector2.ZERO)
		if _shown > 0.5:
			var w := FONT.get_string_size("BEST", HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
			draw_string_outline(FONT, Vector2(-w * 0.5, -22), "BEST", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, 4, Config.COLOR_BG)
			draw_string(FONT, Vector2(-w * 0.5, -22), "BEST", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color.WHITE)
