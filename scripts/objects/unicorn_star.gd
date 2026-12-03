extends Area2D
## A sparkly star shot from Alexandra the Unicorn's horn. Flies in a straight
## line, spinning, until it hits a wall or the floor.

var velocity := Vector2.ZERO
var is_solid: Callable
var tint := Color("ffe066")
var _age := 0.0


func _ready() -> void:
	add_to_group("boss_projectile")
	collision_layer = 0
	collision_mask = 2
	monitorable = false
	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = 8.0
	shape.shape = circle
	add_child(shape)


func _physics_process(delta: float) -> void:
	_age += delta
	position += velocity * delta
	queue_redraw()
	for body in get_overlapping_bodies():
		if body.is_in_group("player"):
			body.hurt()
	if _age > 6.0 or (_age > 0.15 and is_solid.is_valid() and is_solid.call(global_position)):
		queue_free()


func _draw() -> void:
	var back := -velocity.normalized()
	for i in 4:
		var p := back * (8.0 + i * 7.0)
		draw_rect(Rect2(p - Vector2(2, 2), Vector2(4, 4)), Color(tint, 0.5 - i * 0.1))
	draw_star(self, Vector2.ZERO, 12.0, _age * 8.0, Color(tint, 0.25))
	draw_star(self, Vector2.ZERO, 9.0, _age * 8.0, tint)
	draw_star(self, Vector2.ZERO, 4.0, _age * 8.0, Color.WHITE)


## A five-pointed star.
static func draw_star(ci: CanvasItem, c: Vector2, r: float, spin: float, col: Color) -> void:
	var pts := PackedVector2Array()
	for i in 10:
		var a := spin + i * PI / 5.0 - PI * 0.5
		var rr := r if i % 2 == 0 else r * 0.45
		pts.append(c + Vector2(cos(a), sin(a)) * rr)
	ci.draw_colored_polygon(pts, col)
