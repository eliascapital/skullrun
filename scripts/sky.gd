extends Control
## Far background: sky gradient, stars and (sometimes) a big moon.

var colors := {}
var _stars: Array = []
var _t := 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	for i in 70:
		_stars.append(Vector3(rng.randf(), rng.randf() * 0.7, rng.randf()))


func _process(delta: float) -> void:
	_t += delta
	queue_redraw()


func _draw() -> void:
	var top: Color = colors["sky_top"]
	var bottom: Color = colors["sky_bottom"]
	draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(size.x, 0), size, Vector2(0, size.y)]),
		PackedColorArray([top, top, bottom, bottom]))
	# stars are tiny squares: the sky redraws every frame (they twinkle), and a
	# circle is a lot of points for a dot
	for s in _stars:
		var tw := 0.35 + 0.35 * sin(_t * (1.0 + s.z * 2.0) + s.z * 20.0)
		var r: float = 0.8 + s.z
		draw_rect(Rect2(Vector2(s.x * size.x, s.y * size.y) - Vector2(r, r) * 0.8, Vector2(r, r) * 1.6),
			Color(1, 1, 1, tw * 0.6))
	if colors.get("moon", false):
		var m := Vector2(size.x * 0.78, size.y * 0.2)
		for i in 5:
			draw_circle(m, 70.0 - i * 9.0, Color(Config.COLOR_BONE, 0.02 + i * 0.01))
		draw_circle(m, 34.0, Config.COLOR_BONE.lerp(top, 0.15))
		draw_circle(m + Vector2(-10, -6), 7.0, Config.COLOR_BONE.lerp(top, 0.3))
		draw_circle(m + Vector2(9, 10), 5.0, Config.COLOR_BONE.lerp(top, 0.3))
	if colors.get("planet", false):
		# the moon: the world the skull came from, hanging in the sky
		var c := Vector2(size.x * 0.76, size.y * 0.24)
		for i in 5:
			draw_circle(c, 92.0 - i * 9.0, Color(0.4, 0.7, 1.0, 0.02 + i * 0.01))
		draw_circle(c, 52.0, Color("2f6fd6"))
		draw_circle(c + Vector2(-16, -10), 16.0, Color("3fae5a"))
		draw_circle(c + Vector2(14, 14), 12.0, Color("3fae5a"))
		draw_circle(c + Vector2(22, -22), 8.0, Color("3fae5a"))
		draw_arc(c, 52.0, -0.6, 2.2, 24, Color(1, 1, 1, 0.25), 6.0)
		draw_arc(c, 50.0, 2.6, 5.4, 24, Color(0, 0, 0, 0.3), 10.0)
		# a thin ring round it
		var pts := PackedVector2Array()
		for i in 33:
			var a := TAU * i / 32.0
			pts.append(c + Vector2(cos(a) * 86.0, sin(a) * 18.0).rotated(-0.25))
		draw_polyline(pts, Color(0.85, 0.8, 1.0, 0.45), 3.0)
	if colors.get("nebula", false):
		# space: soft clouds of a nebula, a far sun and the earth, where the skull wants to go
		var neb := [[Vector2(0.18, 0.3), 220.0, Color(0.75, 0.25, 0.9)], [Vector2(0.45, 0.62), 260.0, Color(0.2, 0.45, 0.95)],
			[Vector2(0.86, 0.5), 200.0, Color(0.95, 0.3, 0.55)]]
		for n in neb:
			var nc := Vector2((n[0] as Vector2).x * size.x, (n[0] as Vector2).y * size.y)
			for i in 7:
				draw_circle(nc + Vector2(sin(i * 1.7) * 50.0, cos(i * 2.3) * 26.0), float(n[1]) * (1.0 - i * 0.12),
					Color(n[2], 0.016))
		var sun := Vector2(size.x * 0.1, size.y * 0.14)
		for i in 4:
			draw_circle(sun, 40.0 - i * 8.0, Color(1.0, 0.85, 0.5, 0.05 + i * 0.03))
		draw_circle(sun, 12.0, Color(1.0, 0.95, 0.8))
		var e := Vector2(size.x * 0.74, size.y * 0.22)
		for i in 5:
			draw_circle(e, 62.0 - i * 6.0, Color(0.4, 0.7, 1.0, 0.02 + i * 0.012))
		draw_circle(e, 34.0, Color("2f6fd6"))
		draw_circle(e + Vector2(-10, -7), 11.0, Color("3fae5a"))
		draw_circle(e + Vector2(10, 9), 8.0, Color("3fae5a"))
		draw_arc(e, 34.0, -0.6, 2.2, 20, Color(1, 1, 1, 0.3), 4.0)
		draw_arc(e, 33.0, 2.6, 5.4, 20, Color(0, 0, 0, 0.3), 7.0)
		# the little grey moon the skull left behind
		draw_circle(e + Vector2(58, 26), 8.0, Color("aeb2c0"))
		draw_circle(e + Vector2(56, 24), 2.0, Color("7d8192"))
		# a shooting star now and then
		var k := fmod(_t * 0.25, 1.0)
		if k < 0.12:
			var a := k / 0.12
			var sp := Vector2(size.x * (0.3 + a * 0.3), size.y * (0.08 + a * 0.12))
			draw_line(sp, sp - Vector2(60, 24), Color(1, 1, 1, 0.5 * (1.0 - a)), 2.0)
