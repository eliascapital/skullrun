extends Area2D
## A glowing soul gem. Collect them all for a perfect level.

signal collected

## In the olive world, gems are olives too.
var olive := false
var _t := 0.0
var _taken := false


func _ready() -> void:
	add_to_group("soul_gem")  # (the Skullrun skin's Soul Rush pulls these in)
	collision_layer = 0
	collision_mask = 2
	monitorable = false
	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = 11.0
	shape.shape = circle
	add_child(shape)
	_t = fmod(global_position.x * 0.013, TAU)
	body_entered.connect(_on_body_entered)


func _process(delta: float) -> void:
	_t += delta
	queue_redraw()


func _on_body_entered(body: Node2D) -> void:
	if _taken or not body.is_in_group("player") or body.dead:
		return
	_taken = true
	Sfx.play("gem", randf_range(0.95, 1.1))
	collected.emit()
	var tw := create_tween()
	tw.tween_property(self, "scale", Vector2(1.8, 1.8), 0.15)
	tw.parallel().tween_property(self, "modulate:a", 0.0, 0.15)
	tw.tween_callback(queue_free)


## A little glow in the Shadow Realm's darkness (scripts/darkness.gd).
func light() -> Vector3:
	return Vector3.ZERO if _taken else Vector3(global_position.x, global_position.y, 40.0)


func _draw() -> void:
	var y := sin(_t * 3.0) * 3.0
	if olive:
		draw_circle(Vector2(0, y), 13.0, Color(Color("b8d040"), 0.15))
		draw_set_transform(Vector2(0, y), 0.4 * sin(_t * 2.0), Vector2(1.0, 0.8))
		draw_circle(Vector2.ZERO, 9.0, Color("4e5a18"))
		draw_circle(Vector2(-0.5, -0.5), 7.5, Color("8fa032"))
		draw_circle(Vector2(5, 0), 3.0, Color("c8302a"))
		draw_circle(Vector2(-3, -3), 1.8, Color(1, 1, 1, 0.5))
		draw_set_transform(Vector2.ZERO)
		return
	var c := Config.COLOR_GEM
	draw_circle(Vector2(0, y), 14.0, Color(c, 0.12))
	draw_circle(Vector2(0, y), 9.0, Color(c, 0.15))
	var w := 7.0 * (0.75 + 0.25 * cos(_t * 2.0))
	var pts := PackedVector2Array([Vector2(0, y - 10), Vector2(w, y), Vector2(0, y + 10), Vector2(-w, y)])
	draw_colored_polygon(pts, c)
	draw_colored_polygon(PackedVector2Array([Vector2(0, y - 10), Vector2(w, y), Vector2(0, y)]), c.lightened(0.5))
