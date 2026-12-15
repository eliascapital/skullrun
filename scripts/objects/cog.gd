extends Area2D
## A spinning cog (`l` in a level): a toothy gear that rolls round and round
## the edge of the block it's stuck to: along the top, down the side, along
## the bottom (upside down) and back up, clockwise, forever. Touching it is the
## end of the skull, and it can't be stomped, slammed or burned.
##
## The level puts it next to a solid block (below it first, then above, left,
## right). Its track is the outline of all the solid ground joined to that
## block, so put cogs on small floating islands of blocks (or a pillar), not on
## the main floor (they'd go all the way round the level). Never resets.

const T := 32.0
const RADIUS := 13.0  # the wheel, teeth not counted
const HIT := 12.0  # a little smaller than it looks
const GAP := 15.0  # from the block's surface to the cog's middle
const SPEED := 95.0  # px/s along its track
## Map characters that make up a cog's block (never blocks that change).
const SOLID := "#Im=*"

## Set by the level: how to read the map.
var grid: Array = []
var player: Node2D

var _path := PackedVector2Array()  # the middle of the cog all the way round
var _dist := PackedFloat32Array()  # distance along the path at each point
var _len := 0.0
var _s := 0.0  # how far along it is
var _spin := 0.0


func _ready() -> void:
	collision_layer = 0
	collision_mask = 2
	monitorable = false
	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = HIT
	shape.shape = circle
	add_child(shape)
	_build_path()
	if _len > 0.0:
		# start at the spot on the track nearest to where it's drawn
		var best := INF
		for i in _path.size():
			var d := _path[i].distance_squared_to(position)
			if d < best:
				best = d
				_s = _dist[i]
		position = _point_at(_s)


func _physics_process(delta: float) -> void:
	if _len > 0.0:
		_s = fmod(_s + SPEED * delta, _len)
		position = _point_at(_s)
		_spin += SPEED * delta / RADIUS
	queue_redraw()
	for body in get_overlapping_bodies():
		if body.is_in_group("player"):
			body.hurt()


func _draw() -> void:
	draw_cog(self, Vector2.ZERO, _spin)


## Draws a cog centred on `c`, turned `angle` radians (it spins as it rolls).
static func draw_cog(ci: CanvasItem, c: Vector2, angle: float, scale: float = 1.0) -> void:
	var steel := Color("b9b6c4")
	var dark := Color("4a4652")
	var brass := Color("e0a050")
	var teeth := 10
	var r := RADIUS * scale
	var pts := PackedVector2Array()
	for k in teeth:
		var a0 := angle + TAU * k / teeth
		var w := TAU / teeth
		pts.append(c + Vector2.from_angle(a0) * r)
		pts.append(c + Vector2.from_angle(a0 + w * 0.15) * (r + 5.0 * scale))
		pts.append(c + Vector2.from_angle(a0 + w * 0.45) * (r + 5.0 * scale))
		pts.append(c + Vector2.from_angle(a0 + w * 0.6) * r)
	ci.draw_circle(c, r + 9.0 * scale, Color(Config.COLOR_ACCENT, 0.1))
	ci.draw_colored_polygon(pts, dark)
	ci.draw_circle(c, r - 1.0 * scale, steel)
	ci.draw_circle(c, r - 5.0 * scale, steel.darkened(0.2))
	# holes between the spokes
	for k in 4:
		var a := angle + TAU * k / 4.0 + PI / 4.0
		ci.draw_circle(c + Vector2.from_angle(a) * r * 0.5, 2.6 * scale, dark)
	ci.draw_circle(c, 4.0 * scale, brass)
	ci.draw_circle(c, 1.6 * scale, dark)
	# a shine
	ci.draw_arc(c, r - 2.5 * scale, -2.6, -1.6, 6, Color(1, 1, 1, 0.5), 1.5 * scale)


func _point_at(s: float) -> Vector2:
	# binary search for the segment
	var lo := 0
	var hi := _dist.size() - 1
	while hi - lo > 1:
		var mid := (lo + hi) / 2
		if _dist[mid] <= s:
			lo = mid
		else:
			hi = mid
	var seg := _dist[hi] - _dist[lo]
	var k := 0.0 if seg <= 0.0 else (s - _dist[lo]) / seg
	return _path[lo].lerp(_path[hi], k)


func _solid(c: Vector2i) -> bool:
	if c.y < 0 or c.y >= grid.size():
		return false
	var row: String = grid[c.y]
	return c.x >= 0 and c.x < row.length() and SOLID.contains(row[c.x])


## The track: the outline of the solid blocks next to the cog (traced
## clockwise, so the blocks are on its right), pushed out by GAP, with round
## corners where it rolls over an edge.
func _build_path() -> void:
	var cell := Vector2i(floori(position.x / T), floori(position.y / T))
	# the first edge: the side of the block it's touching
	var start_a: Vector2i
	var start_b: Vector2i
	if _solid(cell + Vector2i(0, 1)):
		start_a = cell + Vector2i(0, 1)
		start_b = cell + Vector2i(1, 1)
	elif _solid(cell + Vector2i(0, -1)):
		start_a = cell + Vector2i(1, 0)
		start_b = cell
	elif _solid(cell + Vector2i(-1, 0)):
		start_a = cell
		start_b = cell + Vector2i(0, 1)
	elif _solid(cell + Vector2i(1, 0)):
		start_a = cell + Vector2i(1, 1)
		start_b = cell + Vector2i(1, 0)
	else:
		return  # floating in the air: it just spins where it is
	# follow the outline corner by corner
	var corners: Array[Vector2i] = [start_a]
	var a := start_a
	var b := start_b
	for _i in 20000:
		corners.append(b)
		var next := _next_corner(a, b)
		a = b
		b = next
		if a == start_a and b == start_b:
			break
	corners.pop_back()  # back at the start
	# keep only the corners where it turns
	var turns: Array[Vector2i] = []
	var n := corners.size()
	for i in n:
		var d0 := corners[i] - corners[(i - 1 + n) % n]
		var d1 := corners[(i + 1) % n] - corners[i]
		if d0 != d1:
			turns.append(corners[i])
	n = turns.size()
	if n < 3:
		return
	for i in n:
		var v := Vector2(turns[i]) * T
		var din := Vector2(turns[i] - turns[(i - 1 + n) % n]).normalized()
		var dout := Vector2(turns[(i + 1) % n] - turns[i]).normalized()
		var nin := Vector2(din.y, -din.x)  # outward: the blocks are on the right
		var nout := Vector2(dout.y, -dout.x)
		if din.x * dout.y - din.y * dout.x > 0.0:
			# round the outside of a corner
			var a0 := nin.angle()
			for k in 7:
				_path.append(v + Vector2.from_angle(a0 + PI * 0.5 * k / 6.0) * GAP)
		else:
			# into an inside corner
			_path.append(v + (nin + nout) * GAP)
	_path.append(_path[0])
	_dist.resize(_path.size())
	_dist[0] = 0.0
	for i in range(1, _path.size()):
		_dist[i] = _dist[i - 1] + _path[i - 1].distance_to(_path[i])
	_len = _dist[_dist.size() - 1]


## Walking the outline from corner a to corner b (blocks on the right), the
## next corner: turn left if the way ahead is blocked, go straight if there's
## a block on the right to follow, otherwise turn right round the block.
func _next_corner(a: Vector2i, b: Vector2i) -> Vector2i:
	var d := b - a
	var right := Vector2i(-d.y, d.x)  # turned clockwise (y points down)
	# the two cells ahead of b: one on the left of the line, one on the right
	var ahead_r := _cell_of(b, d, right)
	var ahead_l := _cell_of(b, d, -right)
	if _solid(ahead_l):
		return b - right  # a wall ahead: turn left
	if _solid(ahead_r):
		return b + d  # keep following the blocks
	return b + right  # the blocks end: turn right round the corner


## The cell just ahead of corner `b` when moving in `d`, on side `side`.
func _cell_of(b: Vector2i, d: Vector2i, side: Vector2i) -> Vector2i:
	# a corner touches 4 cells; the one ahead on `side` has corners b, b + d,
	# b + side, b + d + side, and its top-left is the smallest of them
	var c1 := b
	var c2 := b + d + side
	return Vector2i(mini(c1.x, c2.x), mini(c1.y, c2.y))
