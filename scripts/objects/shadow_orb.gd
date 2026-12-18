extends Area2D
## A shadow shot: flies straight, hurts the skull, pops on anything solid.
## Watchers fire slow orbs; William the Warp Demon fires orbs (Shadow Clap),
## horn spikes (Devil's Trihorn) and short bolts (Gladius Spin).
##   look "orb":   a purple ball with a dark middle
##   look "spike": a sharp white-violet spike pointing the way it flies
##   look "bolt":  a short white streak that fades out after `max_dist`
##   look "arrow": a bone arrow with coloured feathers (the Skeleton Commander's volley)

const Shapes = preload("res://scripts/shapes.gd")

var velocity := Vector2.ZERO
var radius := 10.0
var look := "orb"
var color := Color("b06cff")
var is_solid: Callable
var life := 6.0
## How far it goes before it fades (0 = until it hits something).
var max_dist := 0.0

var _t := 0.0
var _gone := 0.0  # popping
var _from := Vector2.ZERO


func _ready() -> void:
	collision_layer = 0
	collision_mask = 2
	monitorable = false
	var shape := CollisionShape2D.new()
	var c := CircleShape2D.new()
	c.radius = radius * 0.8  # a little smaller than it looks, so near misses miss
	shape.shape = c
	add_child(shape)
	_from = position
	z_index = 2


func _physics_process(delta: float) -> void:
	_t += delta
	queue_redraw()
	if _gone > 0.0:
		_gone -= delta
		if _gone <= 0.0:
			queue_free()
		return
	position += velocity * delta
	if _t > life or (max_dist > 0.0 and position.distance_to(_from) > max_dist):
		_pop()
		return
	if is_solid.is_valid() and is_solid.call(global_position):
		_pop()
		return
	for body in get_overlapping_bodies():
		if body.is_in_group("player") and not body.dead:
			body.hurt()
			_pop()
			return


func _pop() -> void:
	if _gone > 0.0:
		return
	_gone = 0.2
	set_deferred("monitoring", false)


## Light in the Shadow Realm's darkness (scripts/darkness.gd).
func light() -> Vector3:
	return Vector3(global_position.x, global_position.y, radius * 4.0)


func _draw() -> void:
	var fade := 1.0
	if _gone > 0.0:
		fade = _gone / 0.2
		Shapes.disc(self, Vector2.ZERO, radius * (2.0 - fade), Color(color, 0.4 * fade))
		return
	match look:
		"spike":
			var d := velocity.normalized() if velocity.length() > 1.0 else Vector2.RIGHT
			var n := Vector2(-d.y, d.x)
			draw_colored_polygon(PackedVector2Array([d * radius * 1.8, n * radius * 0.6 - d * radius,
				-n * radius * 0.6 - d * radius]), color)
			draw_colored_polygon(PackedVector2Array([d * radius * 1.6, n * radius * 0.25 - d * radius * 0.4,
				-n * radius * 0.25 - d * radius * 0.4]), Color(1, 0.95, 1))
			draw_line(-d * radius, -d * radius * 2.6, Color(color, 0.4), 3.0)
		"arrow":
			var da := velocity.normalized() if velocity.length() > 1.0 else Vector2.DOWN
			var na := Vector2(-da.y, da.x)
			draw_line(-da * radius * 2.6, da * radius * 0.8, Color("e8e0cc"), 2.5)
			draw_colored_polygon(PackedVector2Array([da * radius * 1.6, da * radius * 0.5 + na * 4.0,
				da * radius * 0.5 - na * 4.0]), Color("f4efe0"))
			for sd in [-1.0, 1.0]:
				draw_colored_polygon(PackedVector2Array([-da * radius * 1.6, -da * radius * 2.8 + na * sd * 5.0,
					-da * radius * 2.4]), color)
			draw_line(-da * radius * 4.0, -da * radius * 2.6, Color(color, 0.35), 3.0)
		"bolt":
			var d2 := velocity.normalized() if velocity.length() > 1.0 else Vector2.RIGHT
			var k := 1.0
			if max_dist > 0.0:
				k = 1.0 - clampf(position.distance_to(_from) / max_dist, 0.0, 1.0) * 0.7
			draw_line(-d2 * radius * 2.0, d2 * radius, Color(color, 0.6 * k), radius)
			draw_line(-d2 * radius, d2 * radius, Color(1, 1, 1, k), radius * 0.45)
		_:
			var pulse := 1.0 + 0.12 * sin(_t * 18.0)
			Shapes.disc(self, Vector2.ZERO, radius * 1.6 * pulse, Color(color, 0.2))
			Shapes.disc(self, Vector2.ZERO, radius * pulse, color)
			Shapes.disc(self, Vector2.ZERO, radius * 0.55, Color("1a0a2a"))
			Shapes.disc(self, Vector2(-radius * 0.3, -radius * 0.3), radius * 0.2, Color(1, 1, 1, 0.7))
