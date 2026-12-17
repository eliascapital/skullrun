extends Node2D
## The dark portal to the Shadow Realm: a torn, swirling hole of black and
## purple standing on the floor (its bottom is at y = 0). Seen at the end of
## the classic levels (world_choice.gd); it's just a picture, nothing touches it.

var _t := 0.0


func _ready() -> void:
	z_index = -1


func _process(delta: float) -> void:
	_t += delta
	queue_redraw()


## Light for the Shadow Realm's darkness (darkness.gd): world position + radius.
func light() -> Vector3:
	return Vector3(global_position.x, global_position.y - 44.0, 150.0 * scale.x)


func _draw() -> void:
	draw_shadow_portal(self, Vector2(0, -44), _t)


static func draw_shadow_portal(ci: CanvasItem, c: Vector2, t: float) -> void:
	var purple := Color("9a4cff")
	# a soft purple glow round it
	for i in 6:
		ci.draw_circle(c, 70.0 - i * 7.0, Color(purple, 0.03 + i * 0.012))
	# the torn edge: a jagged oval that flickers
	var edge := PackedVector2Array()
	var inner := PackedVector2Array()
	var n := 22
	for k in n:
		var a := TAU * k / n
		var jag := 1.0 + (0.16 if k % 2 == 0 else -0.04) + 0.05 * sin(t * 5.0 + k * 1.7)
		edge.append(c + Vector2(cos(a) * 34.0, sin(a) * 50.0) * jag)
		inner.append(c + Vector2(cos(a) * 27.0, sin(a) * 41.0) * (1.0 + 0.03 * sin(t * 3.0 + k)))
	ci.draw_colored_polygon(edge, Color("c38cff"))
	ci.draw_colored_polygon(inner, Color("07020d"))
	# the swirl going round and round inside
	for i in 4:
		var r := 22.0 - i * 5.0
		var s := -t * (2.0 + i * 0.7) + i * 1.3
		var pts := PackedVector2Array()
		for k in 14:
			var a := s + k * 0.3
			pts.append(c + Vector2(cos(a) * r * 0.75, sin(a) * r * 1.15))
		ci.draw_polyline(pts, Color(purple.lerp(Color("2a0a4a"), i / 4.0), 0.9), 3.0)
	# two little eyes watching from the dark
	var blink := 1.0 if fmod(t, 3.2) > 0.15 else 0.2
	ci.draw_rect(Rect2(c + Vector2(-9, -4), Vector2(5, 3.0 * blink)), Color("ff4d6d"))
	ci.draw_rect(Rect2(c + Vector2(4, -4), Vector2(5, 3.0 * blink)), Color("ff4d6d"))
