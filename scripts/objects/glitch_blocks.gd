extends Node2D
## Glitch blocks (`,` in a level): bits of the Edit God's world he hasn't
## finished saving. One node for all of them, like switch_blocks.gd.
##
## Every glitch block in a level blinks on one shared rhythm (like flame jets):
## solid for ON_TIME seconds (flickering for the last WARN of them), then gone
## (a dotted outline) until the CYCLE starts again. Cross a bridge of them
## while they're on, and don't be standing on one when it flickers!
##
## A block that comes back while the skull is inside it waits (still an
## outline) until the skull has moved out, so you never get stuck in a wall.

const T := 32.0
const CYCLE := 4.0
const ON_TIME := 2.4
const WARN := 0.7
const CYAN := Color("5ff2ff")
const PINK := Color("ff5fd2")
const SKULL_HALF := Vector2(9.0, 12.0)

var grid: Array = []
var player: Node2D

var on := true
var _t := 0.0
var _cells: Array[Vector2i] = []
var _shapes: Array = []  # [CollisionShape2D, Rect2 in pixels]
var _pending: Array = []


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
			if row[x] != ",":
				x += 1
				continue
			var x0 := x
			while x < row.length() and row[x] == ",":
				_cells.append(Vector2i(x, y))
				x += 1
			var rect := Rect2(x0 * T, y * T, (x - x0) * T, T)
			var shape := CollisionShape2D.new()
			var rs := RectangleShape2D.new()
			rs.size = rect.size
			shape.shape = rs
			shape.position = rect.get_center()
			body.add_child(shape)
			_shapes.append([shape, rect])


## Where in the rhythm we are (0 .. CYCLE).
func phase() -> float:
	return fmod(_t, CYCLE)


## 0 = steady, up to 1 = about to vanish.
func warning() -> float:
	var ph := phase()
	if ph < ON_TIME - WARN or ph >= ON_TIME:
		return 0.0
	return (ph - (ON_TIME - WARN)) / WARN


func _physics_process(delta: float) -> void:
	_t += delta
	var want := phase() < ON_TIME
	if want != on:
		on = want
		_pending.clear()
		for s in _shapes:
			if not on:
				(s[0] as CollisionShape2D).set_deferred("disabled", true)
			elif _skull_inside(s[1]):
				_pending.append(s)
			else:
				(s[0] as CollisionShape2D).set_deferred("disabled", false)
		if player and not player.dead and _near_skull():
			Sfx.play("blink", 1.4 if on else 0.9)
	for i in range(_pending.size() - 1, -1, -1):
		var s: Array = _pending[i]
		if not _skull_inside(s[1]):
			(s[0] as CollisionShape2D).set_deferred("disabled", false)
			_pending.remove_at(i)
	queue_redraw()


func _near_skull() -> bool:
	var p: Vector2 = player.global_position
	for s in _shapes:
		if (s[1] as Rect2).grow(10 * T).has_point(p):
			return true
	return false


func _skull_inside(rect: Rect2) -> bool:
	if player == null or player.dead:
		return false
	var p: Vector2 = player.global_position
	return rect.intersects(Rect2(p - SKULL_HALF, SKULL_HALF * 2.0))


func _is_waiting(cell: Vector2i) -> bool:
	for s in _pending:
		if (s[1] as Rect2).has_point((Vector2(cell) + Vector2(0.5, 0.5)) * T):
			return true
	return false


func _draw() -> void:
	var warn := warning()
	for cell in _cells:
		var solid := on and not _is_waiting(cell)
		var jit := 0.0
		if solid and warn > 0.0:
			# flicker: some frames the block jumps sideways or blinks out
			var k := int(_t * 24.0 + cell.x * 3 + cell.y * 7) % 5
			if k == 0:
				solid = false
			elif k == 2:
				jit = 3.0 * warn
		draw_glitch_block(self, Vector2(cell) * T + Vector2(jit, 0), solid, _t + cell.x * 0.37)


## One glitch block with its top-left corner at `p`. `solid` = a bright block
## of cyan and pink pixels; otherwise a dotted outline.
static func draw_glitch_block(ci: CanvasItem, p: Vector2, solid: bool, t: float = 0.0) -> void:
	if solid:
		ci.draw_rect(Rect2(p, Vector2(T, T)), Color("1a2a5e"))
		ci.draw_rect(Rect2(p + Vector2(2, 2), Vector2(T - 4, T - 4)), Color("2b3f86"))
		# a 4×4 pattern of pixels that shuffles slowly
		var seed_v := int(t * 3.0)
		for i in 4:
			for j in 4:
				var h := (i * 7 + j * 13 + seed_v * 5) % 9
				if h < 3:
					var col := CYAN if h < 2 else PINK
					ci.draw_rect(Rect2(p + Vector2(4 + i * 6, 4 + j * 6), Vector2(6, 6)), Color(col, 0.75))
		ci.draw_rect(Rect2(p, Vector2(T, 3)), CYAN)
		ci.draw_rect(Rect2(p + Vector2(0, T - 2), Vector2(T, 2)), Color(PINK, 0.8))
	else:
		ci.draw_rect(Rect2(p + Vector2(2, 2), Vector2(T - 4, T - 4)), Color(CYAN, 0.06))
		var dot := Color(CYAN, 0.5)
		for k in 4:
			var o := 3.0 + k * 7.0
			ci.draw_rect(Rect2(p + Vector2(o, 2), Vector2(4, 2)), dot)
			ci.draw_rect(Rect2(p + Vector2(o, T - 4), Vector2(4, 2)), dot)
			ci.draw_rect(Rect2(p + Vector2(2, o), Vector2(2, 4)), dot)
			ci.draw_rect(Rect2(p + Vector2(T - 4, o), Vector2(2, 4)), dot)
