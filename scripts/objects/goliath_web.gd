extends Area2D
## King Goliath's WEB LAUNCH: a ball of silk shot straight at the skull. Where
## it hits (the skull, the ground or a wall) it splats open into a sticky web
## (web_patch.gd) that melts away after WEB_LIFE seconds. A skull in a web is
## slow, jumps low and can't dash... and his poison spit comes next.

const WebPatch = preload("res://scripts/objects/web_patch.gd")

const SPEED := 470.0
const WEB_LIFE := 5.0
const WEB_SIZE := Vector2(72, 60)

var velocity := Vector2.ZERO
var is_solid: Callable
var _age := 0.0


func _ready() -> void:
	add_to_group("boss_projectile")
	collision_layer = 0
	collision_mask = 2
	monitorable = false
	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = 10.0
	shape.shape = circle
	add_child(shape)


func _physics_process(delta: float) -> void:
	_age += delta
	position += velocity * delta
	queue_redraw()
	for body in get_overlapping_bodies():
		if body.is_in_group("player") and not body.dead and not body.is_safe():
			_splat(body.global_position, false)
			return
	if is_solid.is_valid() and is_solid.call(global_position + velocity.normalized() * 8.0):
		_splat(global_position, true)
		return
	if _age > 3.0:
		queue_free()


func _splat(at: Vector2, on_solid: bool) -> void:
	var w := WebPatch.new()
	w.size = WEB_SIZE
	w.life = WEB_LIFE
	var top_left := at - WEB_SIZE * 0.5
	if on_solid and absf(velocity.y) > absf(velocity.x) * 0.6 and velocity.y > 0.0:
		# landed on the ground: the web sits on the floor
		var floor_y := floorf((at.y + 8.0) / 32.0) * 32.0
		top_left.y = floor_y - WEB_SIZE.y
	w.position = top_left
	w.add_to_group("boss_projectile")
	get_parent().add_child.call_deferred(w)
	Sfx.play("thwip", 0.8)
	queue_free()


func _draw() -> void:
	var d := velocity.normalized()
	for i in 4:
		draw_line(-d * (8.0 + i * 7.0), -d * (14.0 + i * 7.0), Color(1, 1, 1, 0.35 - i * 0.07), 2.0)
	draw_circle(Vector2.ZERO, 10.0, Color(0.9, 0.9, 1.0, 0.25))
	draw_circle(Vector2.ZERO, 7.0, Color(0.95, 0.95, 1.0))
	for i in 3:
		var a := _age * 8.0 + i * 2.1
		draw_line(Vector2(cos(a), sin(a)) * -7.0, Vector2(cos(a), sin(a)) * 7.0, Color(0.7, 0.7, 0.8), 1.0)
