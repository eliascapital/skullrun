extends Area2D
## King Goliath's POISON SPIT: a green blob of poison spat in an arc at the
## skull. Touching any of it kills. If it misses and hits the ground (or a
## wall) it SPLITS into two globules that fly off both ways, and when those
## land they each split into two little droplets.

const GRAVITY := 900.0
const RADII := [11.0, 7.5, 5.0]  # blob, globule, droplet

var velocity := Vector2.ZERO
var gen := 0  # 0 = the blob, 1 = a globule, 2 = a droplet
var is_solid: Callable
var _age := 0.0


func _ready() -> void:
	add_to_group("boss_projectile")
	collision_layer = 0
	collision_mask = 2
	monitorable = false
	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = RADII[gen]
	shape.shape = circle
	add_child(shape)


func _physics_process(delta: float) -> void:
	_age += delta
	velocity.y = minf(velocity.y + GRAVITY * delta, 800.0)
	position += velocity * delta
	queue_redraw()
	for body in get_overlapping_bodies():
		if body.is_in_group("player"):
			body.hurt()
	if _age > 4.0 or position.y > 100000.0:
		queue_free()
		return
	if not is_solid.is_valid():
		return
	var r: float = RADII[gen]
	var below: bool = is_solid.call(global_position + Vector2(0, r)) and velocity.y > 0.0
	var above: bool = is_solid.call(global_position + Vector2(0, -r)) and velocity.y < 0.0
	var side := 0.0
	if is_solid.call(global_position + Vector2(r, 0)) and velocity.x > 0.0:
		side = 1.0
	elif is_solid.call(global_position + Vector2(-r, 0)) and velocity.x < 0.0:
		side = -1.0
	if below or above or side != 0.0:
		_split(below, above, side)


func _split(below: bool, above: bool, side: float) -> void:
	Sfx.play("splat", 1.2 + gen * 0.3)
	if gen < 2:
		var speeds: Array = [[170.0, -430.0], [125.0, -330.0]][gen]
		for i in 2:
			var b: Area2D = (get_script() as GDScript).new()
			b.gen = gen + 1
			b.is_solid = is_solid
			var s := -1.0 if i == 0 else 1.0
			if side != 0.0:
				# off a wall: both go back the way they came, one far, one near
				b.velocity = Vector2(-side * speeds[0] * (0.6 + i * 0.6), speeds[1] * (0.7 + i * 0.3))
			elif above:
				b.velocity = Vector2(s * speeds[0], 60.0)
			else:
				b.velocity = Vector2(s * speeds[0], speeds[1])
			var back := Vector2(-side * 8.0, -8.0 if below else (8.0 if above else -2.0))
			b.position = position + back
			get_parent().add_child.call_deferred(b)
	queue_free()


func _draw() -> void:
	draw_blob(self, Vector2.ZERO, RADII[gen], velocity, _age)


## A wobbly green poison blob of radius `r`, stretched along `vel`. Also used
## for the picture on the website.
static func draw_blob(ci: CanvasItem, c: Vector2, r: float, vel: Vector2, t: float) -> void:
	var green := Color("8cff3a")
	var dark := Color("3f9a1a")
	var d := vel.normalized() if vel.length() > 1.0 else Vector2.DOWN
	for i in 3:
		ci.draw_circle(c - d * (r * 0.8 + i * r * 0.6), r * (0.55 - i * 0.14), Color(green, 0.35 - i * 0.1))
	ci.draw_circle(c, r + 3.0, Color(green, 0.18))
	var pts := PackedVector2Array()
	for i in 14:
		var a := i * TAU / 14.0
		var w := 1.0 + 0.1 * sin(a * 3.0 + t * 14.0)
		pts.append(c + Vector2(cos(a), sin(a)) * r * w)
	ci.draw_colored_polygon(pts, dark)
	ci.draw_circle(c + Vector2(-0.6, -0.6), r * 0.78, green)
	ci.draw_circle(c + Vector2(-r * 0.3, -r * 0.35), r * 0.28, Color(1, 1, 1, 0.8))
	if r > 6.0:
		# a tiny skull on the big ones: it's poison!
		ci.draw_circle(c + Vector2(r * 0.15, r * 0.15), r * 0.28, Color(dark, 0.9))
