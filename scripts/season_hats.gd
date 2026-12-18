extends RefCounted
## Hats for the BATTLE PASS month skins (scripts/battle_pass.gd). Their ids
## start with "bp_" and Skins.draw_hat / draw_hat_back send them here. Like the
## shop's hats: rects, small polygons, lines and a few small circles only, so
## they're cheap to draw every frame. `c` = the head's centre, `r` = its radius
## (the top of the skull is about 1.15 r above `c`, the eyes 0.08 r below it).


## The parts behind the head (wings, capes, the bee's wings).
static func draw_back(ci: CanvasItem, c: Vector2, r: float, hat: String, time: float, look: float) -> void:
	match hat:
		"bp_cupid":
			# little white wings that flap
			# little feathery wings that flap
			var flap := sin(time * 7.0) * 0.1
			for s in [-1.0, 1.0]:
				var b := c + Vector2(s * r * 0.8, -r * 0.1)
				for i in 3:
					var k := float(i)
					var p := b + Vector2(s * r * (0.2 + k * 0.32), -r * (0.15 + k * (0.22 + flap)))
					ci.draw_colored_polygon(_oval(p, r * (0.36 - k * 0.06), r * (0.2 - k * 0.03), 10), Color("ffd0e4"))
					ci.draw_colored_polygon(_oval(p + Vector2(0, -r * 0.03), r * (0.3 - k * 0.06), r * (0.14 - k * 0.03), 10), Color("ffffff"))
		"bp_bee":
			var buzz := sin(time * 30.0) * 0.08
			for s in [-1.0, 1.0]:
				var b := c + Vector2(s * r * 0.6, -r * 0.7)
				ci.draw_colored_polygon(_oval(b + Vector2(s * r * 0.45, -r * (0.35 + buzz)), r * 0.5, r * 0.3, 10),
					Color(0.85, 0.95, 1.0, 0.7))
		"bp_vampire":
			# a tall cape collar standing up behind the head
			var red := Color("8d1b26")
			var dark := Color("1d1a26")
			for s in [-1.0, 1.0]:
				ci.draw_colored_polygon(PackedVector2Array([c + Vector2(s * r * 0.3, r * 0.9),
					c + Vector2(s * r * 1.35, -r * 0.55), c + Vector2(s * r * 1.05, r * 0.2),
					c + Vector2(s * r * 1.2, r * 0.95)]), dark)
				ci.draw_colored_polygon(PackedVector2Array([c + Vector2(s * r * 0.45, r * 0.85),
					c + Vector2(s * r * 1.2, -r * 0.3), c + Vector2(s * r * 1.0, r * 0.25),
					c + Vector2(s * r * 1.08, r * 0.85)]), red)
		"bp_starry":
			# stars circling behind the head (the front half are drawn in front)
			_orbit_stars(ci, c, r, time, false)


## The parts on or in front of the head.
static func draw_front(ci: CanvasItem, c: Vector2, r: float, hat: String, time: float, look: float) -> void:
	var x := c.x + look * r * 0.06
	var by := c.y - r * 0.8  # where a hat sits on the head
	var s := -1.0 if look < -0.05 else 1.0  # the way it's facing
	match hat:
		# ---- January: Frost Season
		"bp_icecube":
			# frosty spikes on top and a cold shine
			var ice := Color("bfefff")
			for i in 5:
				var px := x + (i - 2) * r * 0.32
				var h := r * (0.55 if i % 2 == 0 else 0.35)
				var py := by + r * 0.05 - absf(i - 2) * r * 0.08
				ci.draw_colored_polygon(PackedVector2Array([Vector2(px - r * 0.13, py), Vector2(px + r * 0.13, py),
					Vector2(px, py - h)]), ice)
			ci.draw_rect(Rect2(x - r * 0.55, c.y - r * 0.6, r * 0.12, r * 0.4), Color(1, 1, 1, 0.5))
		"bp_iceking":
			var ice := Color("8fdcff")
			var y := by - r * 0.05
			ci.draw_colored_polygon(PackedVector2Array([
				Vector2(x - r * 0.7, y + r * 0.1), Vector2(x - r * 0.75, y - r * 0.7), Vector2(x - r * 0.45, y - r * 0.3),
				Vector2(x - r * 0.25, y - r * 1.05), Vector2(x, y - r * 0.4), Vector2(x + r * 0.25, y - r * 1.05),
				Vector2(x + r * 0.45, y - r * 0.3), Vector2(x + r * 0.75, y - r * 0.7), Vector2(x + r * 0.7, y + r * 0.1)]), ice)
			ci.draw_colored_polygon(PackedVector2Array([Vector2(x - r * 0.25, y - r * 1.05), Vector2(x - r * 0.12, y - r * 0.4),
				Vector2(x - r * 0.38, y - r * 0.35)]), Color("e8faff"))
			ci.draw_rect(Rect2(x - r * 0.7, y - r * 0.1, r * 1.4, r * 0.2), Color("4aa8d8"))
			var glint := 0.5 + 0.5 * sin(time * 3.0)
			ci.draw_circle(Vector2(x, y), r * 0.1, Color("ffffff").lerp(Color("8fdcff"), glint))
		# ---- February: Heart Season
		"bp_sweetheart":
			# two little hearts bobbing over the head
			_heart(ci, Vector2(x - r * 0.35, by - r * 0.45 + sin(time * 3.0) * r * 0.08), r * 0.26, Color("ff5fa2"))
			_heart(ci, Vector2(x + r * 0.4, by - r * 0.65 + sin(time * 3.0 + 1.5) * r * 0.08), r * 0.2, Color("ff8cc0"))
		"bp_cupid":
			# a heart halo
			var hy := by - r * 0.55 + sin(time * 3.0) * r * 0.06
			var ring := _oval(Vector2(x, hy), r * 0.65, r * 0.18, 16)
			ring.append(ring[0])
			ci.draw_polyline(ring, Color("ff8cc0"), maxf(1.5, r * 0.12))
			_heart(ci, Vector2(x, hy - r * 0.05), r * 0.22, Color("ff2e7e"))
		# ---- March: Lucky Season
		"bp_clover":
			_clover(ci, Vector2(x + r * 0.15, by - r * 0.35), r * 0.24, Color("3cb44b"))
			ci.draw_line(Vector2(x + r * 0.15, by - r * 0.2), Vector2(x + r * 0.05, by + r * 0.05), Color("2a7a32"), maxf(1.0, r * 0.08))
		"bp_leprechaun":
			var green := Color("1f8a3a")
			ci.draw_rect(Rect2(x - r * 0.9, by - r * 0.08, r * 1.8, r * 0.18), green.darkened(0.2))
			ci.draw_colored_polygon(PackedVector2Array([Vector2(x - r * 0.55, by), Vector2(x + r * 0.55, by),
				Vector2(x + r * 0.62, by - r * 1.0), Vector2(x - r * 0.62, by - r * 1.0)]), green)
			ci.draw_rect(Rect2(x - r * 0.56, by - r * 0.34, r * 1.12, r * 0.2), Color("1d1a26"))
			ci.draw_rect(Rect2(x - r * 0.16, by - r * 0.4, r * 0.32, r * 0.32), Color("ffd166"))
			ci.draw_rect(Rect2(x - r * 0.08, by - r * 0.32, r * 0.16, r * 0.16), Color("1d1a26"))
			_clover(ci, Vector2(x + r * 0.38, by - r * 0.7), r * 0.13, Color("7cff6b"))
		# ---- April: Bloom Season
		"bp_raindrop":
			# a tiny umbrella
			var top := Vector2(x + s * r * 0.15, by - r * 0.75)
			ci.draw_line(top, top + Vector2(0, r * 0.75), Color("5a3a1a"), maxf(1.0, r * 0.07))
			var dome := _dome_points(top + Vector2(0, r * 0.12), r * 0.7, r * 0.45, 10)
			ci.draw_colored_polygon(dome, Color("4d8bff"))
			ci.draw_colored_polygon(PackedVector2Array([top + Vector2(-r * 0.1, r * 0.12), top + Vector2(0, -r * 0.33),
				top + Vector2(r * 0.1, r * 0.12)]), Color("7cb0ff"))
			var drop := fmod(time * 1.2, 1.0)
			ci.draw_circle(top + Vector2(-s * r * 0.8, r * (0.2 + drop * 0.9)), r * 0.07, Color(0.5, 0.75, 1.0, 1.0 - drop))
		"bp_flowers":
			var cols := [Color("ff6fa8"), Color("ffd23f"), Color("b98cff"), Color("ff8a3d"), Color("6ee7ff")]
			for i in 5:
				var a := PI + PI * (i + 0.5) / 5.0
				var p := c + Vector2(cos(a) * r * 0.85, -r * 0.15 + sin(a) * r * 0.85)
				ci.draw_line(p, p + Vector2(r * 0.2, r * 0.1), Color("3cb44b"), maxf(1.0, r * 0.08))
				_flower(ci, p, r * 0.2, cols[i])
		# ---- May: Buzz Season
		"bp_ladybug":
			var red := Color("e63946")
			ci.draw_colored_polygon(_dome_points(Vector2(x, by + r * 0.12), r * 0.85, r * 0.62, 12), red)
			ci.draw_line(Vector2(x, by + r * 0.12), Vector2(x, by - r * 0.5), Color("1d1a26"), maxf(1.0, r * 0.06))
			for d in [Vector2(-0.45, -0.1), Vector2(0.4, -0.2), Vector2(-0.2, -0.38), Vector2(0.25, 0.0)]:
				ci.draw_circle(Vector2(x + d.x * r, by + d.y * r), r * 0.09, Color("1d1a26"))
			_antennae(ci, Vector2(x, by - r * 0.45), r, Color("1d1a26"), time)
		"bp_bee":
			_antennae(ci, Vector2(x, by - r * 0.2), r, Color("1d1a26"), time)
			# a stripy headband
			ci.draw_rect(Rect2(x - r * 0.85, by + r * 0.0, r * 1.7, r * 0.22), Color("ffd23f"))
			for i in 4:
				ci.draw_rect(Rect2(x - r * 0.7 + i * r * 0.42, by + r * 0.0, r * 0.18, r * 0.22), Color("1d1a26"))
		# ---- June: Beach Season
		"bp_sunny":
			# a little sun with turning rays
			var sp := Vector2(x + r * 0.35, by - r * 0.5)
			for i in 8:
				var a := time * 1.2 + i * TAU / 8.0
				ci.draw_line(sp + Vector2(cos(a), sin(a)) * r * 0.27, sp + Vector2(cos(a), sin(a)) * r * 0.45,
					Color("ffb31a"), maxf(1.0, r * 0.08))
			ci.draw_circle(sp, r * 0.24, Color("ffd23f"))
		"bp_shades":
			# cool sunglasses over the eyes and a flower behind the ear
			var ex := look * r * 0.14
			var black := Color("141018")
			for side in [-1.0, 1.0]:
				var p := c + Vector2(side * r * 0.4 + ex, r * 0.06)
				ci.draw_rect(Rect2(p.x - r * 0.3, p.y - r * 0.2, r * 0.6, r * 0.38), black)
				ci.draw_rect(Rect2(p.x - r * 0.24, p.y - r * 0.16, r * 0.18, r * 0.08), Color(1, 1, 1, 0.45))
			ci.draw_rect(Rect2(c.x - r * 0.12 + ex, c.y - r * 0.08, r * 0.24, r * 0.07), black)
			_flower(ci, Vector2(c.x - s * r * 0.8, by + r * 0.2), r * 0.22, Color("ff5fa2"))
		# ---- July: Sparkle Season
		"bp_sparkler":
			var tip := Vector2(x + s * r * 0.5, by - r * 0.75)
			ci.draw_line(Vector2(x + s * r * 0.15, by + r * 0.05), tip, Color("9a93aa"), maxf(1.0, r * 0.07))
			for i in 7:
				var a := i * TAU / 7.0 + time * 9.0
				var l := r * (0.18 + 0.14 * absf(sin(time * 13.0 + i)))
				ci.draw_line(tip, tip + Vector2(cos(a), sin(a)) * l, Color("ffe14d") if i % 2 == 0 else Color("ff7a3d"), maxf(1.0, r * 0.05))
			ci.draw_circle(tip, r * 0.08, Color("ffffff"))
		"bp_starry":
			_orbit_stars(ci, c, r, time, true)
		# ---- August: Camp Season
		"bp_marshmallow":
			var tip := Vector2(x + s * r * 0.6, by - r * 0.55)
			ci.draw_line(Vector2(x - s * r * 0.1, by + r * 0.1), tip, Color("8a5a2a"), maxf(1.0, r * 0.08))
			ci.draw_rect(Rect2(tip.x - r * 0.18, tip.y - r * 0.22, r * 0.36, r * 0.3), Color("fff8ec"))
			ci.draw_rect(Rect2(tip.x - r * 0.18, tip.y + r * 0.0, r * 0.36, r * 0.08), Color("d9a25a"))
		"bp_ranger":
			var tan := Color("b0864a")
			ci.draw_colored_polygon(_oval(Vector2(x, by + r * 0.02), r * 1.15, r * 0.2, 14), tan.darkened(0.15))
			ci.draw_colored_polygon(PackedVector2Array([Vector2(x - r * 0.55, by), Vector2(x + r * 0.55, by),
				Vector2(x + r * 0.45, by - r * 0.6), Vector2(x + r * 0.15, by - r * 0.72), Vector2(x, by - r * 0.6),
				Vector2(x - r * 0.15, by - r * 0.72), Vector2(x - r * 0.45, by - r * 0.6)]), tan)
			ci.draw_rect(Rect2(x - r * 0.55, by - r * 0.22, r * 1.1, r * 0.16), Color("5a3a1a"))
			ci.draw_colored_polygon(PackedVector2Array([Vector2(x + r * 0.3, by - r * 0.2), Vector2(x + r * 0.62, by - r * 0.6),
				Vector2(x + r * 0.42, by - r * 0.16)]), Color("4caf3a"))
		# ---- September: School Season
		"bp_bookworm":
			# round glasses and a pencil behind the ear
			var ex := look * r * 0.14
			var frame := Color("3a2a1a")
			for side in [-1.0, 1.0]:
				var p := c + Vector2(side * r * 0.4 + ex, r * 0.08)
				var ring := _oval(p, r * 0.33, r * 0.33, 14)
				ring.append(ring[0])
				ci.draw_polyline(ring, frame, maxf(1.0, r * 0.08))
			ci.draw_line(c + Vector2(-r * 0.07 + ex, r * 0.02), c + Vector2(r * 0.07 + ex, r * 0.02), frame, maxf(1.0, r * 0.08))
			var p0 := Vector2(c.x - s * r * 0.95, by + r * 0.05)
			var p1 := p0 + Vector2(s * r * 0.55, -r * 0.55)
			ci.draw_line(p0, p1, Color("ffcc33"), maxf(1.5, r * 0.14))
			ci.draw_line(p0, p0.lerp(p1, 0.15), Color("ff8fa0"), maxf(1.5, r * 0.14))
		"bp_graduate":
			var black := Color("1d1a26")
			ci.draw_colored_polygon(_dome_points(Vector2(x, by + r * 0.05), r * 0.62, r * 0.32, 10), black)
			var y := by - r * 0.3
			ci.draw_colored_polygon(PackedVector2Array([Vector2(x - r * 0.95, y), Vector2(x, y - r * 0.28),
				Vector2(x + r * 0.95, y), Vector2(x, y + r * 0.28)]), black)
			ci.draw_circle(Vector2(x, y), r * 0.07, Color("ffd166"))
			var sway := sin(time * 2.5) * r * 0.06
			var end := Vector2(x + s * r * 0.75 + sway, y + r * 0.55)
			ci.draw_line(Vector2(x, y), Vector2(x + s * r * 0.75, y + r * 0.05), Color("ffd166"), maxf(1.0, r * 0.06))
			ci.draw_line(Vector2(x + s * r * 0.75, y + r * 0.05), end, Color("ffd166"), maxf(1.0, r * 0.06))
			ci.draw_rect(Rect2(end.x - r * 0.07, end.y, r * 0.14, r * 0.2), Color("ffd166"))
		# ---- October: Spooky Season
		"bp_moonlight":
			var mp := Vector2(x + r * 0.4, by - r * 0.5 + sin(time * 2.0) * r * 0.06)
			var pts := PackedVector2Array()
			for i in 9:  # the outside of a crescent, bulging left
				var a := PI * (0.5 + i / 8.0)
				pts.append(mp + Vector2(cos(a), sin(a)) * r * 0.34)
			for i in range(1, 8):  # and back along the inside (a thinner bulge)
				var a := PI * (1.5 - i / 8.0)
				pts.append(mp + Vector2(cos(a) * r * 0.12, sin(a) * r * 0.34))
			ci.draw_colored_polygon(pts, Color("fff2b0"))
		"bp_vampire":
			# slicked-back hair with a point, and two fangs
			var hair := Color("1d1a26")
			ci.draw_colored_polygon(PackedVector2Array([Vector2(x - r * 0.85, by + r * 0.35), Vector2(x - r * 0.7, by - r * 0.2),
				Vector2(x, by - r * 0.38), Vector2(x + r * 0.7, by - r * 0.2), Vector2(x + r * 0.85, by + r * 0.35),
				Vector2(x + r * 0.35, by + r * 0.05), Vector2(x, by + r * 0.45), Vector2(x - r * 0.35, by + r * 0.05)]), hair)
			var tx := c.x + look * r * 0.06
			for side in [-1.0, 1.0]:
				ci.draw_colored_polygon(PackedVector2Array([Vector2(tx + side * r * 0.14 - r * 0.06, c.y + r * 0.84),
					Vector2(tx + side * r * 0.14 + r * 0.06, c.y + r * 0.84), Vector2(tx + side * r * 0.14, c.y + r * 1.05)]), Color("ffffff"))
		# ---- November: Harvest Season
		"bp_corn":
			# a corn cob tucked on top, leaves and all
			var cx := x - r * 0.1
			ci.draw_colored_polygon(_oval(Vector2(cx, by - r * 0.35), r * 0.2, r * 0.42, 10), Color("ffd23f"))
			for i in 3:
				ci.draw_line(Vector2(cx - r * 0.12, by - r * (0.55 - i * 0.2)), Vector2(cx + r * 0.12, by - r * (0.55 - i * 0.2)),
					Color("e0a020"), maxf(1.0, r * 0.05))
			for side in [-1.0, 1.0]:
				ci.draw_colored_polygon(PackedVector2Array([Vector2(cx, by + r * 0.05), Vector2(cx + side * r * 0.42, by - r * 0.55),
					Vector2(cx + side * r * 0.12, by - r * 0.15)]), Color("6cbf3a"))
		"bp_farmer":
			var straw := Color("e8c66a")
			ci.draw_colored_polygon(_oval(Vector2(x, by + r * 0.02), r * 1.2, r * 0.24, 14), straw.darkened(0.08))
			ci.draw_colored_polygon(_dome_points(Vector2(x, by), r * 0.58, r * 0.6, 10), straw)
			ci.draw_rect(Rect2(x - r * 0.58, by - r * 0.2, r * 1.16, r * 0.17), Color("c0392b"))
			for i in 5:
				var px := x - r * 1.1 + i * r * 0.55
				ci.draw_line(Vector2(px, by + r * 0.12), Vector2(px - r * 0.06, by + r * 0.3), straw.darkened(0.2), maxf(1.0, r * 0.05))
		# ---- December: Snow Season
		"bp_snowflake":
			var fp := Vector2(x + r * 0.3, by - r * 0.55)
			var spin := time * 0.8
			var flake := Color("8fdcff")
			for i in 3:
				var a := spin + i * PI / 3.0
				var d := Vector2(cos(a), sin(a)) * r * 0.42
				ci.draw_line(fp - d, fp + d, flake, maxf(1.5, r * 0.1))
			for i in 6:
				var a := spin + i * PI / 3.0
				var tip := fp + Vector2(cos(a), sin(a)) * r * 0.3
				var side := Vector2(cos(a + PI * 0.5), sin(a + PI * 0.5)) * r * 0.1
				ci.draw_line(tip, tip + Vector2(cos(a), sin(a)) * r * 0.1 + side, flake, maxf(1.0, r * 0.06))
				ci.draw_line(tip, tip + Vector2(cos(a), sin(a)) * r * 0.1 - side, flake, maxf(1.0, r * 0.06))
			ci.draw_circle(fp, r * 0.08, Color("ffffff"))
		"bp_gingerbread":
			# white icing round the head, a gumdrop on top and icing buttons
			var white := Color("fff8ec")
			var pts := PackedVector2Array()
			for i in 11:
				var a := PI + PI * i / 10.0
				var rr := r * (0.95 if i % 2 == 0 else 0.82)
				pts.append(c + Vector2(cos(a) * rr, -r * 0.15 + sin(a) * rr))
			ci.draw_polyline(pts, white, maxf(1.5, r * 0.1))
			ci.draw_colored_polygon(_dome_points(Vector2(x, by - r * 0.3), r * 0.25, r * 0.28, 8), Color("e63946"))
			ci.draw_rect(Rect2(x - r * 0.25, by - r * 0.32, r * 0.5, r * 0.06), Color("ff8a8a"))
			for side in [-1.0, 1.0]:
				ci.draw_line(Vector2(c.x + side * r * 0.75, c.y + r * 0.35), Vector2(c.x + side * r * 0.62, c.y + r * 0.5),
					white, maxf(1.0, r * 0.07))


# ---------------------------------------------------------------------
#  Little shapes
# ---------------------------------------------------------------------
static func _heart(ci: CanvasItem, p: Vector2, size: float, col: Color) -> void:
	ci.draw_circle(p + Vector2(-size * 0.5, 0), size * 0.55, col)
	ci.draw_circle(p + Vector2(size * 0.5, 0), size * 0.55, col)
	ci.draw_colored_polygon(PackedVector2Array([p + Vector2(-size * 1.02, size * 0.15),
		p + Vector2(size * 1.02, size * 0.15), p + Vector2(0, size * 1.25)]), col)


static func _clover(ci: CanvasItem, p: Vector2, size: float, col: Color) -> void:
	for d in [Vector2(-1, 0), Vector2(1, 0), Vector2(0, -1), Vector2(0, 1)]:
		ci.draw_circle(p + d * size * 0.55, size * 0.55, col)
	ci.draw_circle(p, size * 0.25, col.lightened(0.25))


static func _flower(ci: CanvasItem, p: Vector2, size: float, col: Color) -> void:
	for i in 5:
		var a := i * TAU / 5.0
		ci.draw_circle(p + Vector2(cos(a), sin(a)) * size * 0.6, size * 0.45, col)
	ci.draw_circle(p, size * 0.38, Color("ffe14d"))


static func _antennae(ci: CanvasItem, base: Vector2, r: float, col: Color, time: float) -> void:
	for s in [-1.0, 1.0]:
		var tip := base + Vector2(s * r * 0.45, -r * (0.6 + 0.05 * sin(time * 5.0 + s)))
		ci.draw_line(base + Vector2(s * r * 0.12, 0), tip, col, maxf(1.0, r * 0.07))
		ci.draw_circle(tip, r * 0.1, col)


static func _star(ci: CanvasItem, p: Vector2, size: float, col: Color, spin: float) -> void:
	var pts := PackedVector2Array()
	for i in 10:
		var a := spin + i * PI / 5.0 - PI * 0.5
		pts.append(p + Vector2(cos(a), sin(a)) * (size if i % 2 == 0 else size * 0.45))
	ci.draw_colored_polygon(pts, col)


## Four stars going round the head; `front` draws the ones passing in front.
static func _orbit_stars(ci: CanvasItem, c: Vector2, r: float, time: float, front: bool) -> void:
	var cols := [Color("ffe14d"), Color("ff5fa2"), Color("5ef2c2"), Color("8fa8ff")]
	for i in 4:
		var a := time * 1.6 + i * TAU / 4.0
		if (sin(a) > 0.0) != front:
			continue
		var p := c + Vector2(cos(a) * r * 1.25, -r * 0.85 + sin(a) * r * 0.28)
		_star(ci, p, r * (0.2 + 0.05 * sin(a)), cols[i], time * 2.0 + i)


static func _oval(centre: Vector2, rx: float, ry: float, n: int) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in n:
		var a := TAU * i / n
		pts.append(centre + Vector2(cos(a) * rx, sin(a) * ry))
	return pts


## The top half of an oval (flat side at the bottom).
static func _dome_points(centre: Vector2, rx: float, ry: float, n: int) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in n + 1:
		var a := PI + PI * i / n
		pts.append(centre + Vector2(cos(a) * rx, sin(a) * ry))
	return pts
