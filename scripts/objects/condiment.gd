extends Node2D
## Cole the Burger's Condiment Toss: a ketchup (or mustard) bottle thrown in an
## arc. It bursts on the ground, a wall or an enemy in a big splat that beats
## every enemy close by that a stomp or slam beats.

const GRAVITY := 1100.0
const BLAST := 52.0  # how far the splat reaches
const REACH := 18.0  # how close an enemy must be to set it off
const LIFE := 2.0

var velocity := Vector2.ZERO
var mustard := false
var level: Node  # set by the player
var _age := 0.0
var _done := false
var _drops: Array = []  # splat blobs: [offset, velocity, size]


func _ready() -> void:
	z_index = 4


func _physics_process(delta: float) -> void:
	_age += delta
	queue_redraw()
	if _done:
		for d in _drops:
			d[1].y += GRAVITY * 0.6 * delta
			d[0] += d[1] * delta
		if _age > 0.6:
			queue_free()
		return
	velocity.y += GRAVITY * delta
	position += velocity * delta
	if _age > LIFE or (level != null and level.has_method("is_solid_at") and level.is_solid_at(global_position)):
		_burst()
		return
	if level != null and level.has_method("mobs"):
		for o in level.mobs():
			if (o as Node2D).global_position.distance_to(global_position) < REACH + 12.0:
				_burst()
				return


func _burst() -> void:
	_done = true
	_age = 0.0
	position -= velocity.normalized() * 6.0  # out of the wall it hit
	Sfx.play("splat", 0.8)
	Sfx.play("boom", 1.5)
	if level != null and level.has_method("mobs"):
		for o in level.mobs():
			if o.has_method("slam_hit") and (o as Node2D).global_position.distance_to(global_position) < BLAST:
				o.slam_hit()
	for i in 12:
		var a := randf() * TAU
		_drops.append([Vector2.ZERO, Vector2(cos(a), sin(a) - 0.6) * randf_range(120.0, 320.0), randf_range(3.0, 7.0)])


func _draw() -> void:
	var sauce := Color("ffcf1a") if mustard else Color("e0241e")
	if _done:
		var k := _age / 0.6
		draw_circle(Vector2.ZERO, BLAST * (0.4 + k * 0.6), Color(sauce, 0.35 * (1.0 - k)))
		draw_circle(Vector2.ZERO, 14.0 * (1.0 - k) + 4.0, Color(sauce, 1.0 - k))
		for d in _drops:
			draw_circle(d[0], d[2] * (1.0 - k * 0.5), Color(sauce, 1.0 - k))
		return
	# a squeeze bottle, spinning
	draw_set_transform(Vector2.ZERO, _age * 12.0 * signf(velocity.x + 0.01))
	draw_rect(Rect2(-5, -6, 10, 13), sauce.darkened(0.25))
	draw_rect(Rect2(-4, -6, 8, 12), sauce)
	draw_rect(Rect2(-2, -11, 4, 5), Color("f4f0e8"))
	draw_rect(Rect2(-1, -14, 2, 3), Color("f4f0e8"))
	draw_rect(Rect2(-3, -2, 6, 4), Color("f4f0e8"))
	draw_set_transform(Vector2.ZERO)
