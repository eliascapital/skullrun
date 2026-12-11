extends Node2D
## King Goliath's SILK CAGE: a box of silk strings around the skull (two
## walls and a roof; the floor is the bottom). First it FLASHES and follows the
## skull, then it stops and flashes faster, then it's real: touching the white
## strings kills. Stay inside without touching them (it's 8 tiles wide and 6
## tall, so plain jumps are fine, double jumps aren't) until it melts away.

const HALF_W := 4.0 * 32.0
const HEIGHT := 6.0 * 32.0
const TRACK := 0.6  # follows the skull while it flashes
const LOCK := 0.6  # stopped, flashing faster: get settled!
const SOLID := 3.4
const FADE := 0.3
const TOUCH := 11.0  # the skull's size when it comes to touching a string

var player: Node2D
var floor_y := 0.0
var min_x := 0.0  # the arena's walls (the cage stays inside them)
var max_x := 0.0
var _t := 0.0


func _ready() -> void:
	add_to_group("boss_projectile")
	z_index = 4
	_follow()


func _follow() -> void:
	if player:
		position = Vector2(clampf(player.global_position.x, min_x + HALF_W, max_x - HALF_W), floor_y)


func is_solid_now() -> bool:
	return _t >= TRACK + LOCK and _t < TRACK + LOCK + SOLID


func _physics_process(delta: float) -> void:
	_t += delta
	queue_redraw()
	if _t < TRACK:
		_follow()
	elif _t >= TRACK + LOCK + SOLID + FADE:
		queue_free()
		return
	if _t < TRACK + LOCK and _t + delta >= TRACK + LOCK:
		Sfx.play("thwip", 0.6)
	if is_solid_now() and player and not player.dead and touches(player.global_position):
		player.hurt()


## True if a skull at `p` touches one of the strings.
func touches(p: Vector2) -> bool:
	var l := p - position
	var top := -HEIGHT
	if l.y > TOUCH or l.y < top - TOUCH:
		return false
	if absf(absf(l.x) - HALF_W) < TOUCH and l.y > top - TOUCH:
		return true
	return absf(l.y - top) < TOUCH and absf(l.x) < HALF_W + TOUCH


func _draw() -> void:
	var a := 1.0
	var w := 3.0
	if _t < TRACK:
		a = 0.25 + 0.35 * float(int(_t * 8.0) % 2)
		w = 2.0
	elif _t < TRACK + LOCK:
		a = 0.3 + 0.6 * float(int(_t * 16.0) % 2)
		w = 2.0
	elif _t >= TRACK + LOCK + SOLID:
		a = 1.0 - (_t - TRACK - LOCK - SOLID) / FADE
	var silk := Color(1, 1, 1, a)
	var glow := Color(0.85, 0.85, 1.0, 0.25 * a)
	var tl := Vector2(-HALF_W, -HEIGHT)
	var tr := Vector2(HALF_W, -HEIGHT)
	for pair in [[Vector2(-HALF_W, 0), tl], [tl, tr], [tr, Vector2(HALF_W, 0)]]:
		draw_line(pair[0], pair[1], glow, w + 6.0)
		draw_line(pair[0], pair[1], silk, w)
		# a second, twisted strand
		var n := 10
		var pts := PackedVector2Array()
		for i in n + 1:
			var k := float(i) / n
			var q: Vector2 = (pair[0] as Vector2).lerp(pair[1], k)
			var side: Vector2 = (pair[1] - pair[0]).normalized().orthogonal()
			pts.append(q + side * sin(k * 18.0 + _t * 3.0) * 2.5)
		draw_polyline(pts, Color(silk, 0.6 * a), 1.2)
	# knots at the corners and blobs of silk where the walls meet the floor
	for c in [tl, tr]:
		draw_circle(c, 5.0, silk)
	for s in [-1.0, 1.0]:
		draw_circle(Vector2(s * HALF_W, -3.0), 4.0, silk)
