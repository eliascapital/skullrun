extends Node2D
## Vanishing blocks (`?` in a level): solid like ground, and easy to see from
## far away (a ghostly glowing block), but they fade away as the skull comes
## close. So you spot them at the edge of the screen, remember where they
## were... and jump onto blocks you can't see any more. Invisible parkour!
## The block right under the skull shimmers a little, so you can feel it's there.
## (The level adds their collision with the other solid tiles.)

const T := 32.0
## Fully visible when the skull is farther away than this (pixels) ...
const SHOW_DIST := 9.0 * 32.0
## ... and completely gone when it's this close.
const HIDE_DIST := 5.0 * 32.0
const COLOR := Color("c3b4ff")

var grid: Array = []
var player: Node2D

var _cells: Array[Vector2i] = []
var _alpha: Array[float] = []
var _under := Vector2i(-99, -99)  # the block the skull is standing on
var _shimmer := 0.0
var _t := 0.0


func _ready() -> void:
	for y in grid.size():
		var row: String = grid[y]
		for x in row.length():
			if row[x] == "?":
				_cells.append(Vector2i(x, y))
				_alpha.append(1.0)


func _process(delta: float) -> void:
	_t += delta
	if player == null:
		return
	var p := player.global_position
	var changed := false
	# the Velociraptor's Claw Click keeps them all showing
	var claws: bool = player.has_method("reveals_hidden") and player.reveals_hidden()
	for i in _cells.size():
		var centre := (Vector2(_cells[i]) + Vector2(0.5, 0.5)) * T
		var target := clampf((p.distance_to(centre) - HIDE_DIST) / (SHOW_DIST - HIDE_DIST), 0.0, 1.0)
		if claws:
			target = 1.0
		# fade out quickly as you come close, back in slowly
		var a := move_toward(_alpha[i], target, delta * (2.5 if target < _alpha[i] else 1.2))
		if a != _alpha[i]:
			_alpha[i] = a
			changed = true
	# a little shimmer on the block under the skull's feet
	var under := Vector2i(-99, -99)
	if not player.dead and player.is_on_floor():
		var feet := p + Vector2(0, 20)
		var cell := Vector2i(floori(feet.x / T), floori(feet.y / T))
		if _is_vanish(cell):
			under = cell
	if under != _under:
		_under = under
		if under.x != -99:
			_shimmer = 1.0
	if _shimmer > 0.0:
		_shimmer = maxf(0.0, _shimmer - delta * 1.5)
		changed = true
	if changed:
		queue_redraw()


func _is_vanish(cell: Vector2i) -> bool:
	if cell.y < 0 or cell.y >= grid.size():
		return false
	var row: String = grid[cell.y]
	return cell.x >= 0 and cell.x < row.length() and row[cell.x] == "?"


func _draw() -> void:
	for i in _cells.size():
		var a: float = _alpha[i]
		if a <= 0.01:
			continue
		var c := _cells[i]
		var p := Vector2(c) * T
		var pulse := 0.85 + 0.15 * sin(_t * 3.0 + c.x * 0.7)
		draw_rect(Rect2(p, Vector2(T, T)), Color(COLOR.darkened(0.55), 0.55 * a))
		draw_rect(Rect2(p + Vector2(4, 4), Vector2(T - 8, T - 8)), Color(COLOR, 0.18 * a * pulse))
		# a glowing frame (only on sides with no other vanishing block)
		var edge := Color(COLOR, 0.9 * a * pulse)
		if not _is_vanish(c + Vector2i(0, -1)):
			draw_rect(Rect2(p, Vector2(T, 3)), edge)
		if not _is_vanish(c + Vector2i(0, 1)):
			draw_rect(Rect2(p + Vector2(0, T - 3), Vector2(T, 3)), Color(edge, edge.a * 0.6))
		if not _is_vanish(c + Vector2i(-1, 0)):
			draw_rect(Rect2(p, Vector2(3, T)), Color(edge, edge.a * 0.8))
		if not _is_vanish(c + Vector2i(1, 0)):
			draw_rect(Rect2(p + Vector2(T - 3, 0), Vector2(3, T)), Color(edge, edge.a * 0.8))
		# a shine
		draw_line(p + Vector2(7, T - 9), p + Vector2(T - 12, 7), Color(1, 1, 1, 0.35 * a), 2.0)
	if _shimmer > 0.0 and _under.x != -99:
		# just the top edge of the block you're on, so you can feel where it is
		var p := Vector2(_under) * T
		draw_rect(Rect2(p + Vector2(0, -1), Vector2(T, 3)), Color(COLOR, 0.55 * _shimmer))
		for k in 3:
			var sx := p.x + 6.0 + k * 10.0
			var sy := p.y - 3.0 - (1.0 - _shimmer) * 10.0 - k * 2.0
			draw_rect(Rect2(sx, sy, 2, 2), Color(Color.WHITE, 0.7 * _shimmer))
