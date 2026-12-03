extends Area2D
## One drop of Alexandra the Unicorn's rainbow rain: a sparkly spot glows on
## the floor where it will land, then a rainbow streak falls straight onto it.

const Shapes = preload("res://scripts/shapes.gd")

const WARN_TIME := 0.9
const FALL_SPEED := 620.0
const DROP_HEIGHT := 9.0 * 32.0
const RAINBOW := [Color("ff5a5a"), Color("ffa94d"), Color("ffe066"), Color("6bff8f"), Color("5ec8ff"),
	Color("b07cff")]

var color_index := 0
var _age := 0.0
var _y := -DROP_HEIGHT  # the drop's height above the floor (the node sits on the floor)


func _ready() -> void:
	add_to_group("boss_projectile")
	collision_layer = 0
	collision_mask = 2
	monitorable = false
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(16, 24)
	shape.shape = rect
	add_child(shape)
	shape.position = Vector2(0, _y)


func _physics_process(delta: float) -> void:
	_age += delta
	queue_redraw()
	if _age < WARN_TIME:
		return
	_y = minf(_y + FALL_SPEED * delta, -12.0)
	(get_child(0) as CollisionShape2D).position.y = _y
	for body in get_overlapping_bodies():
		if body.is_in_group("player"):
			body.hurt()
	if _y >= -12.0:
		queue_free()


func _draw() -> void:
	var col: Color = RAINBOW[color_index % RAINBOW.size()]
	# the glowing spot on the floor
	var pulse := 0.5 + 0.5 * sin(_age * 18.0)
	draw_rect(Rect2(-16, -3, 32, 3), Color(col, 0.35 + 0.3 * pulse))
	draw_rect(Rect2(-8, -5, 16, 5), Color(col, 0.5 + 0.3 * pulse))
	if _age < WARN_TIME:
		# sparkles twinkling above the spot
		for k in 3:
			var d := fmod(_age * 1.5 + k * 0.33, 1.0)
			draw_rect(Rect2(-10 + k * 9, -10 - d * 30.0, 3, 3), Color(Color.WHITE, 1.0 - d))
		return
	# the falling rainbow streak, with its colours trailing behind
	var c := Vector2(0, _y)
	for i in RAINBOW.size():
		var ci: Color = RAINBOW[(color_index + i) % RAINBOW.size()]
		draw_rect(Rect2(c + Vector2(-7 + i * 2.3, -40 - i * 3.0), Vector2(2.5, 36)), Color(ci, 0.7))
	Shapes.disc(self, c + Vector2(0, 2), 10.0, Color(col, 0.9))
	Shapes.disc(self, c + Vector2(-2, 0), 4.5, Color.WHITE)
