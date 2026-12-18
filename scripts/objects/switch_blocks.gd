extends Node2D
## Red and blue blocks (`{` red, `}` blue in a level), and the state every
## lever `/` flips. One node for all of them, like vanish_block.gd.
##
## Only one colour is solid at a time: at the start the RED blocks are solid
## and the blue ones are just a dotted outline. Touching any lever swaps them,
## so the blue blocks pop in and the red ones become outlines. Every lever in
## the level shows (and flips) the same state.
##
## A block that turns solid while the skull is inside it waits (still an
## outline) until the skull has moved out, so you never get stuck in a wall.
## When the skull respawns, the blocks go back to how they were when you
## touched your last checkpoint (`save()` / `restore()`), so nothing can be
## left the wrong way round.
##
## BEAT BLOCKS: a level with a `beat:` line (seconds) swaps them by itself on the
## beat, no lever needed (Charlotte's concert hall, levels 91-100). In the last
## `BEAT_WARN` seconds before a swap the blocks blink and tick. When the skull
## respawns the beat starts again from the top (red solid).

const T := 32.0
const RED := Color("ff4d6d")
const BLUE := Color("4da6ff")
## The skull's collision box (player.gd), a little smaller so a block can turn
## solid right next to it.
const SKULL_HALF := Vector2(9.0, 12.0)

signal flipped(red_on: bool)

var grid: Array = []
var player: Node2D

var red_on := true
var beat := 0.0  # > 0: swap by themselves every `beat` seconds
const BEAT_WARN := 0.6
var _beat_t := 0.0
var _saved := true
var _cells := {"{": [] as Array[Vector2i], "}": [] as Array[Vector2i]}
var _shapes := {"{": [], "}": []}  # [CollisionShape2D, Rect2 in pixels]
var _pending: Array = []  # shapes waiting for the skull to move out
var _pop := 0.0  # a flash when they swap
var _t := 0.0


func _ready() -> void:
	z_index = -1
	var body := StaticBody2D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	add_child(body)
	for y in grid.size():
		var row: String = grid[y]
		var x := 0
		while x < row.length():
			var ch := row[x]
			if ch != "{" and ch != "}":
				x += 1
				continue
			var x0 := x
			while x < row.length() and row[x] == ch:
				(_cells[ch] as Array).append(Vector2i(x, y))
				x += 1
			# one shape per run of blocks in a row
			var rect := Rect2(x0 * T, y * T, (x - x0) * T, T)
			var shape := CollisionShape2D.new()
			var rs := RectangleShape2D.new()
			rs.size = rect.size
			shape.shape = rs
			shape.position = rect.get_center()
			shape.disabled = ch == "}"
			body.add_child(shape)
			(_shapes[ch] as Array).append([shape, rect])


## True if a red `{` or blue `}` block is solid right now.
func is_on(ch: String) -> bool:
	return red_on if ch == "{" else not red_on


## A lever was touched: swap which colour is solid.
func flip() -> void:
	set_red(not red_on)
	Sfx.play("lever", 1.0 if red_on else 1.2)
	_pop = 1.0


## 0-1: how close the next beat swap is (only in its last BEAT_WARN seconds).
func beat_warning() -> float:
	if beat <= 0.0:
		return 0.0
	return clampf((_beat_t - (beat - BEAT_WARN)) / BEAT_WARN, 0.0, 1.0)


func set_red(on: bool) -> void:
	red_on = on
	var on_ch := "{" if on else "}"
	var off_ch := "}" if on else "{"
	_pending.clear()
	for s in _shapes[off_ch]:
		(s[0] as CollisionShape2D).set_deferred("disabled", true)
	for s in _shapes[on_ch]:
		if _skull_inside(s[1]):
			_pending.append(s)
		else:
			(s[0] as CollisionShape2D).set_deferred("disabled", false)
	flipped.emit(red_on)
	queue_redraw()


## Remember the state at a checkpoint ...
func save() -> void:
	_saved = red_on


## ... and go back to it when the skull respawns.
func restore() -> void:
	if beat > 0.0:
		_beat_t = 0.0
		if not red_on:
			set_red(true)
		return
	if red_on != _saved:
		set_red(_saved)


func _skull_inside(rect: Rect2) -> bool:
	if player == null or player.dead:
		return false
	var p: Vector2 = player.global_position
	return rect.intersects(Rect2(p - SKULL_HALF, SKULL_HALF * 2.0))


func _physics_process(delta: float) -> void:
	_t += delta
	if beat > 0.0:
		var was := _beat_t
		_beat_t += delta
		var tick_at := beat - BEAT_WARN
		for k in 3:
			var at := tick_at + k * BEAT_WARN / 3.0
			if was < at and _beat_t >= at:
				Sfx.play("tick", 1.0 + k * 0.15)
		if _beat_t >= tick_at - 0.05:
			queue_redraw()
		if _beat_t >= beat:
			_beat_t -= beat
			set_red(not red_on)
			Sfx.play("click", 1.3 if red_on else 1.0)
			_pop = 1.0
	for i in range(_pending.size() - 1, -1, -1):
		var s: Array = _pending[i]
		if not _skull_inside(s[1]):
			(s[0] as CollisionShape2D).set_deferred("disabled", false)
			_pending.remove_at(i)
			queue_redraw()
	if _pop > 0.0:
		_pop = maxf(0.0, _pop - delta * 3.0)
		queue_redraw()


func _is_waiting(cell: Vector2i) -> bool:
	for s in _pending:
		if (s[1] as Rect2).has_point((Vector2(cell) + Vector2(0.5, 0.5)) * T):
			return true
	return false


func _draw() -> void:
	var warn := beat_warning()
	var blink := warn > 0.0 and int(warn * 9.0) % 2 == 0
	for ch in ["{", "}"]:
		var solid := is_on(ch)
		for cell in _cells[ch]:
			var on := solid and not _is_waiting(cell)
			draw_switch_block(self, Vector2(cell) * T, ch == "{", on, _pop if on else 0.0)
			if blink:
				# about to swap: solid ones flash, the outlines start to fill in
				var col := RED if ch == "{" else BLUE
				draw_rect(Rect2(Vector2(cell) * T + Vector2(3, 3), Vector2(T - 6, T - 6)),
					Color(Color.WHITE if on else col, 0.35 if on else 0.25))


## Draws one red (`red` true) or blue block with its top-left corner at `p`.
## `on` = solid (a bright block with a bevel and its sign: a circle on red, a
## diamond on blue); off = a dotted outline. `pop` flashes it white.
static func draw_switch_block(ci: CanvasItem, p: Vector2, red: bool, on: bool, pop: float = 0.0) -> void:
	var col := RED if red else BLUE
	var c := p + Vector2(T, T) * 0.5
	if on:
		ci.draw_rect(Rect2(p, Vector2(T, T)), col.darkened(0.45))
		ci.draw_rect(Rect2(p + Vector2(2, 2), Vector2(T - 4, T - 4)), col.lerp(Color.WHITE, pop * 0.6))
		ci.draw_rect(Rect2(p + Vector2(2, 2), Vector2(T - 4, 3)), col.lightened(0.4))
		ci.draw_rect(Rect2(p + Vector2(2, T - 5), Vector2(T - 4, 3)), col.darkened(0.25))
		var sign_col := col.darkened(0.35)
		if red:
			ci.draw_arc(c, 7.0, 0.0, TAU, 16, sign_col, 3.0)
		else:
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(0, -8), c + Vector2(8, 0), c + Vector2(0, 8),
				c + Vector2(-8, 0)]), sign_col)
	else:
		ci.draw_rect(Rect2(p + Vector2(2, 2), Vector2(T - 4, T - 4)), Color(col, 0.08))
		var dot := Color(col, 0.6)
		for k in 4:
			var o := 3.0 + k * 7.0
			ci.draw_rect(Rect2(p + Vector2(o, 2), Vector2(4, 2)), dot)
			ci.draw_rect(Rect2(p + Vector2(o, T - 4), Vector2(4, 2)), dot)
			ci.draw_rect(Rect2(p + Vector2(2, o), Vector2(2, 4)), dot)
			ci.draw_rect(Rect2(p + Vector2(T - 4, o), Vector2(2, 4)), dot)
