extends Node2D
## Ben the Zombie's head (ben.gd), thrown at the skull. At the top of its arc
## it splits (`split`, Ben makes the pieces) into 5 small heads that fan out.
## They bounce along the floor a few times (off the walls too), then sit there
## chomping and hop after the skull, until Ben calls them back (`call_back`)
## and they hop home onto his neck. They hurt the skull whenever they touch
## it, except on the way home.

signal home  # back on Ben's neck
signal split(at: Vector2, vel: Vector2)  # the big head pops into small ones

const GRAVITY := 1100.0
const RADIUS := 15.0
const BOUNCE := 0.72

var velocity := Vector2.ZERO
var is_solid: Callable
var level: Node
var bounces := 2  # floor bounces before it stops
var facing := 1.0
var angry := false
var size := 1.0  # 1 = the big head, SMALL for the split heads
var splits := false  # pops into small heads at the top of its arc
var hop_wait := 1.2  # resting small heads hop at the skull this often

const SMALL := 0.62

var _rot := 0.0
var _t := 0.0
var _resting := false
var _returning := false
var _from := Vector2.ZERO
var _to: Node2D
var _back_t := 0.0
var _hop_t := 0.0
const BACK_TIME := 0.55


func _ready() -> void:
	z_index = 2


func _physics_process(delta: float) -> void:
	_t += delta
	queue_redraw()
	if _returning:
		_back_t += delta
		var k := minf(1.0, _back_t / BACK_TIME)
		if not is_instance_valid(_to):
			queue_free()
			return
		var target: Vector2 = _to.head_point()
		var p := _from.lerp(target, k)
		p.y -= sin(k * PI) * 90.0
		global_position = p
		_rot = lerpf(_rot, 0.0, k)
		if k >= 1.0:
			home.emit()
			queue_free()
		return
	var radius := RADIUS * size
	if splits and velocity.y >= 0.0:
		splits = false
		split.emit(global_position, velocity)
		queue_free()
		return
	if not _resting:
		velocity.y = minf(velocity.y + GRAVITY * delta, 900.0)
		var next := position + velocity * delta
		# walls: bounce back
		if is_solid.is_valid() and is_solid.call(next + Vector2(signf(velocity.x) * radius, 0)):
			velocity.x = -velocity.x * 0.9
			next.x = position.x
			Sfx.play("splat", 1.3)
		# the floor (or a ceiling)
		if is_solid.is_valid() and velocity.y > 0.0 and is_solid.call(next + Vector2(0, radius)):
			next.y = floorf((next.y + radius) / 32.0) * 32.0 - radius
			if bounces > 0:
				bounces -= 1
				velocity.y = -absf(velocity.y) * BOUNCE
				velocity.x *= 0.9
				Sfx.play("splat", 0.8)
				if level:
					level.shake(3.0, 0.12)
			else:
				_resting = true
				velocity = Vector2.ZERO
				Sfx.play("splat", 0.7)
		elif is_solid.is_valid() and velocity.y < 0.0 and is_solid.call(next - Vector2(0, radius)):
			velocity.y = 0.0
			next.y = position.y
		position = next
		_rot += velocity.x * delta * 0.05
	else:
		_rot = lerpf(_rot, 0.0, delta * 6.0)
		_hop_t += delta
		if size < 1.0 and _hop_t > hop_wait:
			_hop_at_skull()
	_hurt_skull()


## A resting small head chomps its way after the skull in little hops.
func _hop_at_skull() -> void:
	var p: Node2D = level.player if level else null
	if p == null or p.dead:
		return
	_hop_t = 0.0
	_resting = false
	bounces = 0
	var dx: float = p.global_position.x - global_position.x
	facing = signf(dx + 0.01)
	velocity = Vector2(clampf(dx * 1.6, -170.0, 170.0), -340.0)
	Sfx.play("bounce", 1.6)


func _hurt_skull() -> void:
	var p: Node2D = level.player if level else null
	if p == null or p.dead:
		return
	var d: Vector2 = p.global_position - global_position
	var radius := RADIUS * size
	if absf(d.x) < 10.0 + radius - 3.0 and absf(d.y) < 13.0 + radius - 3.0:
		p.hurt()


## Hop home onto Ben's neck (`body.head_point()`).
func call_back(body: Node2D) -> void:
	_returning = true
	_to = body
	_from = global_position
	_back_t = 0.0
	Sfx.play("bounce", 0.6)


func is_returning() -> bool:
	return _returning


func _draw() -> void:
	draw_circle(Vector2.ZERO, RADIUS * size + 5.0, Color(Color("8cff5a"), 0.1))
	var chomp := 0.0
	if _resting:
		chomp = absf(sin(_t * 9.0))
	elif size < 1.0:
		chomp = absf(sin(_t * 14.0)) * 0.6
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(size, size))
	draw_head(self, Vector2.ZERO, facing, _rot, chomp, angry)
	draw_set_transform(Vector2.ZERO)


## Ben's big head: green, a tuft of hair, one big eye and one stitched shut,
## and a big underbite with a tooth sticking up. `chomp` 0 … 1 opens the
## mouth, `angry` gives him an angry eyebrow and red eye. Radius about 15.
static func draw_head(ci: CanvasItem, c: Vector2, f: float, rot: float, chomp: float, angry: bool) -> void:
	var skin := Color("7fae55")
	var skin_dark := Color("557a38")
	var dark := Color("17121f")
	var r := 15.0
	ci.draw_circle(c, r, skin_dark)
	ci.draw_circle(c + Vector2(-1, -1), r - 1.8, skin)
	var rr := Vector2(cos(rot), sin(rot))
	var up := Vector2(-rr.y, rr.x)
	var at := func(v: Vector2) -> Vector2: return c + rr * v.x * f + up * v.y
	# a scruffy tuft of hair
	for i in 4:
		ci.draw_line(at.call(Vector2(-6 + i * 4.0, -12.5)), at.call(Vector2(-8 + i * 4.5, -19.0 + (i % 2) * 2.0)),
			Color("2e3a1e"), 3.0)
	# a bump and a patch of stitches
	ci.draw_circle(at.call(Vector2(-8, -6)), 3.0, skin_dark)
	for i in 3:
		var p: Vector2 = at.call(Vector2(-11 + i * 2.5, 2.0 + i * 0.5))
		ci.draw_line(p + up * -1.8, p + up * 1.8, skin_dark.darkened(0.3), 1.2)
	ci.draw_line(at.call(Vector2(-12, 2)), at.call(Vector2(-6, 3.5)), skin_dark.darkened(0.3), 1.2)
	# one big googly eye...
	var eye_c: Vector2 = at.call(Vector2(5.5, -3.0))
	ci.draw_circle(eye_c, 5.5, Color("f4f0d8"))
	ci.draw_circle(at.call(Vector2(7.0, -2.5)), 2.6, Color("c8302a") if angry else dark)
	if angry:
		ci.draw_line(at.call(Vector2(0.5, -10.5)), at.call(Vector2(11.0, -7.5)), dark, 2.5)
	# ...and one stitched shut
	ci.draw_line(at.call(Vector2(-6.0, -3.0)), at.call(Vector2(-1.5, -2.5)), dark, 2.0)
	for i in 2:
		var p: Vector2 = at.call(Vector2(-4.8 + i * 2.2, -2.8))
		ci.draw_line(p + up * -1.6, p + up * 1.6, dark, 1.0)
	# a big underbite
	var open := 2.0 + chomp * 5.0
	var m: Vector2 = at.call(Vector2(1.0, 7.0))
	var mouth := PackedVector2Array([m + rr * -7.0 * f + up * -1.0, m + rr * 7.0 * f + up * -1.0,
		m + rr * 6.0 * f + up * open, m + rr * -6.0 * f + up * open])
	ci.draw_colored_polygon(mouth, dark)
	for i in 2:
		var tp: Vector2 = m + rr * (-3.5 + i * 6.0) * f + up * open
		ci.draw_colored_polygon(PackedVector2Array([tp + rr * -1.6, tp + rr * 1.6, tp + up * -3.5]), Color("f4f0d8"))
