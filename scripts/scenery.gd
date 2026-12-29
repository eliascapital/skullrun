extends Node2D
## One parallax layer of background silhouettes. The picture is
## SEGMENT pixels wide and repeats forever.

const Shapes = preload("res://scripts/shapes.gd")

const SEGMENT := 1024.0

var kind := "graves"
var color := Color.BLACK
var depth := 0.0  # 0 = far, 1 = near
var seed_value := 1


func _draw() -> void:
	var h := get_viewport_rect().size.y
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var ground := h - 40.0 + depth * 30.0
	if kind == "space":
		_space(rng, h)
		return
	# rolling base
	var pts := PackedVector2Array()
	for i in 17:
		var x := SEGMENT * i / 16.0
		pts.append(Vector2(x, ground - 30.0 - sin(i * 0.9 + seed_value) * 18.0 - depth * 10.0))
	pts.append(Vector2(SEGMENT, h + 400))
	pts.append(Vector2(0, h + 400))
	draw_colored_polygon(pts, color)
	match kind:
		"graves":
			for i in 14:
				var x := rng.randf_range(0, SEGMENT - 40)
				var gh := rng.randf_range(28, 60) * (0.7 + depth * 0.6)
				if rng.randf() < 0.35:
					draw_rect(Rect2(x + 8, ground - gh - 50, 6, gh + 20), color)
					draw_rect(Rect2(x - 2, ground - gh - 32, 26, 6), color)
				else:
					draw_rect(Rect2(x, ground - gh - 20, 24, gh), color)
					draw_circle(Vector2(x + 12, ground - gh - 20), 12, color)
			for i in 2:
				_tree(rng.randf_range(0, SEGMENT), ground - 20, rng)
		"arches":
			for i in 6:
				var x := i * SEGMENT / 6.0 + rng.randf_range(0, 40)
				var ah := rng.randf_range(140, 220) * (0.7 + depth * 0.5)
				draw_rect(Rect2(x, ground - ah, 22, ah + 10), color)
				draw_rect(Rect2(x + 110, ground - ah, 22, ah + 10), color)
				draw_arc(Vector2(x + 66, ground - ah), 66, PI, TAU, 16, color, 22)
		"stalactites":
			for i in 22:
				var x := rng.randf_range(0, SEGMENT)
				var slen := rng.randf_range(40, 160) * (0.6 + depth * 0.6)
				var w := rng.randf_range(14, 34)
				draw_colored_polygon(PackedVector2Array([Vector2(x - w, -200), Vector2(x + w, -200), Vector2(x + w * 0.6, slen * 0.2), Vector2(x, slen)]), color)
				var sx := rng.randf_range(0, SEGMENT)
				var sl := rng.randf_range(30, 110) * (0.6 + depth * 0.6)
				draw_colored_polygon(PackedVector2Array([Vector2(sx - w, ground), Vector2(sx, ground - sl), Vector2(sx + w, ground)]), color)
			draw_rect(Rect2(0, -400, SEGMENT, 400), color)
		"chimneys":
			for i in 7:
				var x := rng.randf_range(0, SEGMENT - 60)
				var ch := rng.randf_range(120, 260) * (0.6 + depth * 0.5)
				var cw := rng.randf_range(26, 48)
				draw_rect(Rect2(x, ground - ch, cw, ch + 20), color)
				draw_rect(Rect2(x - 4, ground - ch, cw + 8, 10), color)
				draw_circle(Vector2(x + cw * 0.5, ground - ch - 12), 22, Color(1.0, 0.35, 0.1, 0.06))
			for i in 4:
				var x := rng.randf_range(0, SEGMENT - 160)
				draw_rect(Rect2(x, ground - 70, 160, 80), color)
		"icepeaks":
			for i in 6:
				var x := rng.randf_range(-100, SEGMENT)
				var ph := rng.randf_range(160, 300) * (0.6 + depth * 0.5)
				var pw := rng.randf_range(120, 220)
				var tip := Vector2(x + pw * 0.5, ground - ph)
				draw_colored_polygon(PackedVector2Array([Vector2(x, ground + 20), tip, Vector2(x + pw, ground + 20)]), color)
				var snow := Color(color.lightened(0.35), 0.8)
				draw_colored_polygon(PackedVector2Array([tip, tip + Vector2(pw * 0.14, ph * 0.22),
					tip + Vector2(0, ph * 0.16), tip + Vector2(-pw * 0.14, ph * 0.22)]), snow)
		"skulls":
			for i in 10:
				var x := rng.randf_range(0, SEGMENT - 120)
				var mh := rng.randf_range(50, 110) * (0.6 + depth * 0.6)
				draw_circle(Vector2(x + 60, ground - 10), mh, color)
				for k in 4:
					var sp := Vector2(x + 60 + rng.randf_range(-mh * 0.6, mh * 0.6), ground - 10 - rng.randf_range(0, mh * 0.8))
					var r := rng.randf_range(6, 11) * (0.7 + depth * 0.5)
					draw_circle(sp, r, color.lightened(0.12))
					draw_circle(sp + Vector2(-r * 0.35, r * 0.1), r * 0.25, color.darkened(0.3))
					draw_circle(sp + Vector2(r * 0.35, r * 0.1), r * 0.25, color.darkened(0.3))
		"pillars":
			for i in 7:
				var x := i * SEGMENT / 7.0 + rng.randf_range(0, 30)
				var ph := rng.randf_range(220, 340) * (0.7 + depth * 0.4)
				draw_rect(Rect2(x, ground - ph, 34, ph + 20), color)
				draw_rect(Rect2(x - 8, ground - ph - 10, 50, 12), color)
				draw_rect(Rect2(x + 6, ground - ph + 24, 22, 60), Color(Config.COLOR_ACCENT, 0.18))
				draw_colored_polygon(PackedVector2Array([Vector2(x + 6, ground - ph + 84),
					Vector2(x + 17, ground - ph + 70), Vector2(x + 28, ground - ph + 84)]), Color(Config.COLOR_ACCENT, 0.18))
		"islands":
			# floating rocks, some of them upside down
			for i in 9:
				var x := rng.randf_range(0, SEGMENT - 140)
				var w := rng.randf_range(60, 150) * (0.7 + depth * 0.4)
				var y := rng.randf_range(h * 0.15, h * 0.7)
				var flip := -1.0 if rng.randf() < 0.4 else 1.0
				var ipts := PackedVector2Array([Vector2(x, y), Vector2(x + w, y)])
				var steps := 5
				for k in steps:
					var t := 1.0 - (k + 0.5) / steps
					ipts.append(Vector2(x + w * t, y + flip * rng.randf_range(15, 45) * (0.3 + 0.7 * sin(PI * t))))
				draw_colored_polygon(ipts, color)
				draw_line(Vector2(x, y), Vector2(x + w, y), Color(Color("4ff0d0"), 0.12 + depth * 0.1), 2.0)
				for k in 3:
					var rx := x + rng.randf_range(10, w - 10)
					draw_line(Vector2(rx, y), Vector2(rx + rng.randf_range(-6, 6), y + flip * rng.randf_range(25, 60)), color, 2.0)
			for i in 30:
				draw_circle(Vector2(rng.randf_range(0, SEGMENT), rng.randf_range(0, h)), rng.randf_range(1, 2.5),
					Color(Color("4ff0d0"), 0.15 + depth * 0.1))
		"bog":
			# twisted trees and crooked witch huts on stilts
			for i in 5:
				_tree(rng.randf_range(0, SEGMENT), ground - 20, rng)
			for i in 2:
				var x := rng.randf_range(0, SEGMENT - 120)
				var hw := rng.randf_range(60, 90) * (0.7 + depth * 0.4)
				var base := ground - 40.0
				for k in 3:
					draw_line(Vector2(x + 8 + k * (hw - 16) * 0.5, base), Vector2(x + 8 + k * (hw - 16) * 0.5, ground), color, 4.0)
				draw_rect(Rect2(x, base - hw * 0.7, hw, hw * 0.7), color)
				draw_colored_polygon(PackedVector2Array([Vector2(x - 10, base - hw * 0.68),
					Vector2(x + hw * 0.4, base - hw * 1.5), Vector2(x + hw + 12, base - hw * 0.62)]), color)
				draw_rect(Rect2(x + hw * 0.6, base - hw * 0.5, 12, 10), Color(Color("c46bff"), 0.22))
			for i in 24:
				draw_circle(Vector2(rng.randf_range(0, SEGMENT), rng.randf_range(h * 0.3, ground)), rng.randf_range(1, 2),
					Color(Color("c6ff6b"), 0.18 + depth * 0.12))
		"cauldrons":
			# jagged rocks with big bubbling pots on top
			for i in 6:
				var x := rng.randf_range(-60, SEGMENT)
				var rh := rng.randf_range(110, 230) * (0.6 + depth * 0.5)
				var rw := rng.randf_range(90, 170)
				draw_colored_polygon(PackedVector2Array([Vector2(x, ground + 20), Vector2(x + rw * 0.3, ground - rh),
					Vector2(x + rw * 0.55, ground - rh * 0.8), Vector2(x + rw * 0.75, ground - rh * 1.05),
					Vector2(x + rw, ground + 20)]), color)
			for i in 3:
				var x := rng.randf_range(40, SEGMENT - 80)
				var r := rng.randf_range(26, 40) * (0.7 + depth * 0.4)
				var cy := ground - r
				var brew := Color("ff4fd8")
				draw_circle(Vector2(x, cy), r, color)
				for s in [-1.0, 1.0]:
					draw_line(Vector2(x + s * r * 0.6, cy + r * 0.6), Vector2(x + s * r * 0.9, ground + 6), color, 6.0)
				draw_rect(Rect2(x - r * 0.95, cy - r * 0.86, r * 1.9, 5), Color(brew, 0.22 + depth * 0.12))
				draw_rect(Rect2(x - r * 1.1, cy - r * 0.8, r * 2.2, r * 0.3), color)
				for k in 3:
					draw_circle(Vector2(x + (k - 1) * r * 0.45, cy - r - 6.0 - k * 10.0), 2.0 + k, Color(brew, 0.1 + depth * 0.08))
		"tents":
			# striped circus tents with flags, and strings of bunting
			for i in 4:
				var x := rng.randf_range(0, SEGMENT - 200)
				var tw := rng.randf_range(150, 230) * (0.7 + depth * 0.4)
				var th := tw * 0.75
				var base := ground + 10.0
				var stripe := Color(Config.COLOR_ACCENT, 0.10 + depth * 0.08)
				draw_rect(Rect2(x, base - th * 0.55, tw, th * 0.55 + 10), color)
				draw_colored_polygon(PackedVector2Array([Vector2(x - 12, base - th * 0.55),
					Vector2(x + tw * 0.5, base - th), Vector2(x + tw + 12, base - th * 0.55)]), color)
				for k in 4:
					var sx := x + tw * (k + 0.5) / 4.0
					draw_colored_polygon(PackedVector2Array([Vector2(x + tw * 0.5, base - th),
						Vector2(sx - tw * 0.06, base - th * 0.55), Vector2(sx + tw * 0.06, base - th * 0.55)]), stripe)
				var pole := Vector2(x + tw * 0.5, base - th)
				draw_line(pole, pole + Vector2(0, -26), color, 3.0)
				draw_colored_polygon(PackedVector2Array([pole + Vector2(0, -26), pole + Vector2(18, -21),
					pole + Vector2(0, -16)]), Color(Config.COLOR_GOLD, 0.15 + depth * 0.1))
			for i in 3:
				var x0 := rng.randf_range(0, SEGMENT - 300)
				var y0 := h * rng.randf_range(0.25, 0.45)
				for k in 10:
					var x := x0 + k * 30.0
					var y := y0 + sin(k / 9.0 * PI) * 30.0
					var flag: Color = [Color("ff5fd2"), Color("ffd166"), Color("6bd7ff")][k % 3]
					draw_colored_polygon(PackedVector2Array([Vector2(x, y), Vector2(x + 14, y), Vector2(x + 7, y + 12)]),
						Color(flag, 0.10 + depth * 0.08))
		"jungle":
			# a crumbling temple with a snake carved on it, and hanging vines
			for i in 3:
				var x := rng.randf_range(0, SEGMENT - 220)
				var tw := rng.randf_range(140, 220) * (0.7 + depth * 0.4)
				var steps := 4
				for k in steps:
					var w := tw * (1.0 - k * 0.2)
					draw_rect(Rect2(x + (tw - w) * 0.5, ground - 40.0 * (k + 1) * (0.7 + depth * 0.4), w, 42), color)
				var top := Vector2(x + tw * 0.5, ground - 40.0 * steps * (0.7 + depth * 0.4))
				for k in 6:
					var a := k * 0.9
					draw_circle(top + Vector2(sin(a) * 18.0, 30 + k * 12.0) * (0.7 + depth * 0.4), 6.0,
						Color(Color("c8a040"), 0.08 + depth * 0.06))
			for i in 12:
				var x := rng.randf_range(0, SEGMENT)
				var vl := rng.randf_range(60, 220) * (0.6 + depth * 0.6)
				var wob := rng.randf_range(0, TAU)
				var vine := PackedVector2Array()
				for k in 8:
					var yy := -10.0 + vl * k / 7.0
					vine.append(Vector2(x + sin(wob + k * 0.8) * 6.0, yy))
				draw_polyline(vine, color, 3.0)
				for k in 3:
					draw_circle(vine[2 + k * 2] + Vector2(4, 0), 4.0, color)
		"olives":
			# giant olives, olive branches and jars of olives
			for i in 6:
				var x := rng.randf_range(0, SEGMENT)
				var r := rng.randf_range(40, 90) * (0.6 + depth * 0.5)
				var y := ground - r * 0.6
				draw_set_transform(Vector2(x, y), rng.randf_range(-0.5, 0.5), Vector2(1.3, 1.0))
				draw_circle(Vector2.ZERO, r, color)
				draw_circle(Vector2(r * 0.65, 0), r * 0.28, Color(Color("c8302a"), 0.10 + depth * 0.08))
				draw_set_transform(Vector2.ZERO)
			for i in 3:
				var x := rng.randf_range(0, SEGMENT - 120)
				var jh := rng.randf_range(110, 180) * (0.7 + depth * 0.4)
				draw_rect(Rect2(x, ground - jh, 90, jh + 20), color)
				draw_rect(Rect2(x + 10, ground - jh - 18, 70, 20), color)
			for i in 3:
				var bx := rng.randf_range(0, SEGMENT - 200)
				var by := h * rng.randf_range(0.15, 0.4)
				draw_line(Vector2(bx, by), Vector2(bx + 200, by + 30), color, 4.0)
				for k in 6:
					var lx := bx + 20 + k * 30
					var ly := by + 3 + k * 4.5
					var s: float = 1.0 if k % 2 == 0 else -1.0
					draw_colored_polygon(PackedVector2Array([Vector2(lx, ly), Vector2(lx + 8, ly + s * 16),
						Vector2(lx + 16, ly)]), color)
		"crystals":
			# a rocky cave roof with stalactites, and glowing crystals and mushrooms below
			_cave_roof(rng)
			for i in 7:
				var x := rng.randf_range(0, SEGMENT - 60)
				var ch := rng.randf_range(30, 80) * (0.6 + depth * 0.6)
				var glow := Color(Color("6ad8e8"), 0.10 + depth * 0.10)
				for k in 3:
					var cx := x + k * 14.0 - 14.0
					var hh := ch * (1.0 - absf(k - 1) * 0.35)
					var tilt := (k - 1) * 10.0
					draw_colored_polygon(PackedVector2Array([Vector2(cx - 7, ground + 10), Vector2(cx + tilt, ground - hh),
						Vector2(cx + 7, ground + 10)]), color)
					draw_line(Vector2(cx, ground + 4), Vector2(cx + tilt * 0.8, ground - hh * 0.8), glow, 3.0)
				Shapes.disc(self, Vector2(x, ground - ch * 0.4), ch * 0.6, Color(Color("6ad8e8"), 0.03 + depth * 0.03))
			for i in 8:
				var x := rng.randf_range(0, SEGMENT)
				var mh := rng.randf_range(10, 22) * (0.7 + depth * 0.5)
				draw_line(Vector2(x, ground + 6), Vector2(x, ground - mh), color, 3.0)
				Shapes.disc(self, Vector2(x, ground - mh), mh * 0.45, color)
				Shapes.disc(self, Vector2(x, ground - mh - 1), mh * 0.3, Color(Color("9cff8a"), 0.10 + depth * 0.10))
		"pumpkins":
			# a cave roof over a pumpkin patch, with scarecrows and hay bales
			_cave_roof(rng)
			for i in 3:
				var x := rng.randf_range(40, SEGMENT - 40)
				var sh := rng.randf_range(90, 140) * (0.7 + depth * 0.4)
				draw_line(Vector2(x, ground + 10), Vector2(x, ground - sh), color, 5.0)
				draw_line(Vector2(x - 34, ground - sh * 0.75), Vector2(x + 34, ground - sh * 0.75), color, 5.0)
				draw_colored_polygon(PackedVector2Array([Vector2(x - 14, ground - sh * 0.78), Vector2(x + 14, ground - sh * 0.78),
					Vector2(x + 12, ground - sh * 0.45), Vector2(x - 12, ground - sh * 0.45)]), color)
				Shapes.disc(self, Vector2(x, ground - sh - 2), 13.0, color)
				draw_colored_polygon(PackedVector2Array([Vector2(x - 22, ground - sh - 10), Vector2(x + 22, ground - sh - 10),
					Vector2(x + 8, ground - sh - 30), Vector2(x - 8, ground - sh - 30)]), color)
			for i in 9:
				var x := rng.randf_range(0, SEGMENT)
				var r := rng.randf_range(12, 24) * (0.7 + depth * 0.5)
				draw_set_transform(Vector2(x, ground - r * 0.7), 0.0, Vector2(1.3, 1.0))
				Shapes.disc(self, Vector2.ZERO, r, color)
				draw_set_transform(Vector2.ZERO)
				var face := Color(Color("ffb23e"), 0.10 + depth * 0.12)
				for s2 in [-1.0, 1.0]:
					draw_colored_polygon(PackedVector2Array([Vector2(x + s2 * r * 0.4, ground - r * 0.95),
						Vector2(x + s2 * r * 0.4 - 3, ground - r * 0.75), Vector2(x + s2 * r * 0.4 + 3, ground - r * 0.75)]), face)
				draw_rect(Rect2(x - r * 0.5, ground - r * 0.55, r, 3), face)
			for i in 3:
				var x := rng.randf_range(0, SEGMENT - 80)
				draw_rect(Rect2(x, ground - 34, 70, 44), color)
		"fields":
			# the Reaper's lands: his castle far away, dead trees, broken fences and old windmills
			if depth < 0.5:
				_castle(rng.randf_range(SEGMENT * 0.35, SEGMENT * 0.6), ground - 20.0)
			for i in 3:
				_tree(rng.randf_range(0, SEGMENT), ground - 20, rng)
			for i in 3:
				var x := rng.randf_range(0, SEGMENT - 160)
				var fy := ground - 22.0
				for k in 6:
					var px := x + k * 28.0
					var lean := rng.randf_range(-0.2, 0.2)
					draw_line(Vector2(px, fy + 10), Vector2(px + lean * 20.0, fy - 24 - rng.randf_range(0, 8)), color, 4.0)
				if rng.randf() < 0.8:
					draw_line(Vector2(x, fy - 14), Vector2(x + 140, fy - 10), color, 3.0)
				draw_line(Vector2(x, fy - 2), Vector2(x + 90, fy - 4), color, 3.0)
			if depth > 0.5:
				var mx := rng.randf_range(80, SEGMENT - 80)
				var mh := 150.0
				draw_colored_polygon(PackedVector2Array([Vector2(mx - 24, ground - 10), Vector2(mx - 12, ground - mh),
					Vector2(mx + 12, ground - mh), Vector2(mx + 24, ground - 10)]), color)
				var hub := Vector2(mx, ground - mh + 6)
				for k in 4:
					var a := k * TAU / 4.0 + 0.4
					var tip := hub + Vector2(cos(a), sin(a)) * 70.0
					var side := Vector2(cos(a + PI / 2), sin(a + PI / 2)) * 9.0
					draw_line(hub, tip, color, 4.0)
					draw_colored_polygon(PackedVector2Array([hub + (tip - hub) * 0.35, tip, tip + side, hub + (tip - hub) * 0.35 + side]), color)
		"ramparts":
			# right under the Reaper's castle: towers far off, the castle wall up close
			if depth < 0.5:
				for i in 5:
					var x := i * SEGMENT / 5.0 + rng.randf_range(0, 80)
					var th := rng.randf_range(260, 380)
					var tw := rng.randf_range(44, 70)
					draw_rect(Rect2(x, ground - th, tw, th + 20), color)
					draw_colored_polygon(PackedVector2Array([Vector2(x - 8, ground - th), Vector2(x + tw * 0.5, ground - th - tw * 1.8),
						Vector2(x + tw + 8, ground - th)]), color)
					draw_rect(Rect2(x + tw * 0.5 - 4, ground - th + 40, 8, 14), Color(Config.COLOR_ACCENT, 0.3))
			else:
				var wall_top := ground - 150.0
				draw_rect(Rect2(0, wall_top, SEGMENT, 200), color)
				for k in int(SEGMENT / 48.0):
					draw_rect(Rect2(k * 48.0, wall_top - 18, 28, 20), color)
				for i in 2:
					var x := rng.randf_range(60, SEGMENT - 160)
					draw_rect(Rect2(x, wall_top - 110, 90, 130), color)
					for k in 4:
						draw_rect(Rect2(x + k * 24.0, wall_top - 128, 16, 20), color)
				for i in 6:
					var x := rng.randf_range(20, SEGMENT - 40)
					var wy := wall_top + rng.randf_range(30, 80)
					draw_rect(Rect2(x, wy, 12, 20), Color(Config.COLOR_PURPLE, 0.22))
					draw_arc(Vector2(x + 6, wy), 6.0, PI, TAU, 6, Color(Config.COLOR_PURPLE, 0.22), 2.0)
				for i in 3:
					# tattered banners hanging from the wall
					var x := rng.randf_range(40, SEGMENT - 60)
					draw_colored_polygon(PackedVector2Array([Vector2(x, wall_top + 4), Vector2(x + 26, wall_top + 4),
						Vector2(x + 26, wall_top + 70), Vector2(x + 13, wall_top + 58), Vector2(x, wall_top + 70)]),
						Color(Config.COLOR_ACCENT_DARK, 0.5))
		"dungeon":
			# the Reaper's dungeons: a vaulted roof and cell doors far off,
			# chains and torches on the wall up close
			if depth < 0.5:
				draw_rect(Rect2(0, -400, SEGMENT, 430), color)
				for i in 6:
					var x := i * SEGMENT / 6.0
					draw_arc(Vector2(x + SEGMENT / 12.0, 30), SEGMENT / 12.0, 0.0, PI, 12, color, 26.0)
					draw_rect(Rect2(x - 12, 30, 24, h), color)
				for i in 4:
					var x := rng.randf_range(40, SEGMENT - 100)
					var top := ground - 120.0
					draw_rect(Rect2(x, top, 64, 130), color)
					for k in 5:
						draw_rect(Rect2(x + 6 + k * 12.0, top + 10, 4, 100), Color(color.lightened(0.12), 0.8))
					draw_rect(Rect2(x + 4, top + 50, 56, 4), Color(color.lightened(0.12), 0.8))
			else:
				for i in 5:
					var x := rng.randf_range(0, SEGMENT)
					var clen := rng.randf_range(60, 200)
					var k := 0.0
					while k < clen:
						draw_rect(Rect2(x - 3, k, 6, 9), color.lightened(0.08))
						draw_rect(Rect2(x - 1, k + 9, 2, 4), color.lightened(0.08))
						k += 13.0
					draw_arc(Vector2(x, clen + 8), 8.0, 0.0, TAU, 8, color.lightened(0.08), 3.0)
				for i in 3:
					var x := rng.randf_range(40, SEGMENT - 40)
					var ty := ground - rng.randf_range(150, 200)
					for g in 4:
						draw_circle(Vector2(x, ty - 10), 44.0 - g * 9.0, Color(1.0, 0.55, 0.15, 0.035 + g * 0.012))
					draw_rect(Rect2(x - 3, ty, 6, 22), color.lightened(0.1))
					draw_rect(Rect2(x - 7, ty - 4, 14, 6), color.lightened(0.1))
					draw_colored_polygon(PackedVector2Array([Vector2(x - 6, ty - 4), Vector2(x - 2, ty - 22),
						Vector2(x + 1, ty - 12), Vector2(x + 4, ty - 26), Vector2(x + 6, ty - 4)]), Color(1.0, 0.6, 0.2, 0.55))
		"sewer":
			# the Reaper's sewers: big round tunnels far off, pipes dripping
			# sludge on the wall up close
			if depth < 0.5:
				draw_rect(Rect2(0, -400, SEGMENT, ground + 400), color)
				for i in 3:
					var x := (i + 0.5) * SEGMENT / 3.0 + rng.randf_range(-40, 40)
					var r := rng.randf_range(90, 120)
					var cy := ground - r * 0.6
					draw_circle(Vector2(x, cy), r + 18.0, color.lightened(0.07))
					draw_circle(Vector2(x, cy), r, color.darkened(0.45))
					for k in 10:
						var a := PI + k * PI / 9.0
						draw_line(Vector2(x, cy) + Vector2(cos(a), sin(a)) * r, Vector2(x, cy) + Vector2(cos(a), sin(a)) * (r + 18.0),
							color.darkened(0.2), 2.0)
					draw_rect(Rect2(x - r, cy + r * 0.45, 2 * r, r), Color(0.45, 0.55, 0.15, 0.25))
			else:
				for i in 4:
					var y := ground - rng.randf_range(120, 260)
					var x0 := rng.randf_range(0, SEGMENT * 0.5)
					var w := rng.randf_range(180, 420)
					var pc := color.lightened(0.1)
					draw_rect(Rect2(x0, y, w, 14), pc)
					draw_rect(Rect2(x0, y + 2, w, 3), color.lightened(0.18))
					for k in int(w / 70.0):
						draw_rect(Rect2(x0 + 30 + k * 70.0, y - 3, 8, 20), pc)
					# a pipe end bending down, dripping sludge
					var ex := x0 + w
					draw_rect(Rect2(ex - 14, y, 14, 40), pc)
					draw_rect(Rect2(ex - 18, y + 36, 22, 8), pc)
					draw_rect(Rect2(ex - 11, y + 44, 8, 26), Color(0.65, 0.8, 0.2, 0.35))
				for i in 3:
					# round grates on the wall
					var gx := rng.randf_range(40, SEGMENT - 40)
					var gy := ground - rng.randf_range(60, 110)
					draw_circle(Vector2(gx, gy), 22.0, color.lightened(0.1))
					draw_circle(Vector2(gx, gy), 17.0, color.darkened(0.4))
					for k in 3:
						draw_rect(Rect2(gx - 14, gy - 9 + k * 7.0, 28, 2), color.lightened(0.1))
		"nest":
			# the spiders' nest: huge webs strung across the dark far off,
			# silk threads with egg sacs and wrapped-up bundles up close
			if depth < 0.5:
				_cave_roof(rng)
				for i in 3:
					var c := Vector2((i + 0.5) * SEGMENT / 3.0 + rng.randf_range(-60, 60), rng.randf_range(110, 190))
					_web(c, rng.randf_range(110, 160), rng)
			else:
				var thread := Color(color.lightened(0.22), 0.9)
				for i in 7:
					var x := rng.randf_range(0, SEGMENT)
					var tl := rng.randf_range(80, 260)
					draw_line(Vector2(x, -10), Vector2(x, tl), thread, 2.0)
					if i % 2 == 0:
						# a wrapped-up bundle (something the spiders caught...)
						var b := Vector2(x, tl + 26)
						draw_colored_polygon(PackedVector2Array([b + Vector2(0, -28), b + Vector2(11, -16), b + Vector2(13, 6),
							b + Vector2(6, 24), b + Vector2(-6, 24), b + Vector2(-13, 6), b + Vector2(-11, -16)]), thread)
						for k in 4:
							var wy := b.y - 18.0 + k * 10.0
							draw_line(Vector2(x - 11, wy), Vector2(x + 11, wy + 5), color, 1.5)
					else:
						# a cluster of eggs
						for k in 3:
							draw_circle(Vector2(x + (k - 1) * 9.0, tl + 6.0 + (k % 2) * 7.0), 7.0, thread)
				for i in 4:
					# webs strung between the ground and the air
					var wx := rng.randf_range(0, SEGMENT)
					var wy := ground - rng.randf_range(10, 40)
					for k in 5:
						draw_line(Vector2(wx, wy), Vector2(wx + (k - 2) * 40.0, wy - rng.randf_range(70, 130)), Color(thread, 0.35), 1.5)
		"clockwork":
			# the Reaper's clockworks: huge gears far off, pipes, hourglasses
			# and swinging pendulums up close
			if depth < 0.5:
				_cave_roof(rng)
				for i in 5:
					var c := Vector2((i + 0.5) * SEGMENT / 5.0 + rng.randf_range(-50, 50), rng.randf_range(h * 0.3, h * 0.75))
					_gear(c, rng.randf_range(60, 120), rng.randi_range(9, 14), color.lightened(0.06))
			else:
				var pc := color.lightened(0.1)
				for i in 2:
					# a long pipe with joints, along the wall
					var y := rng.randf_range(h * 0.25, h * 0.55)
					draw_rect(Rect2(0, y, SEGMENT, 12), pc)
					for k in 8:
						draw_rect(Rect2(k * SEGMENT / 8.0 + 20, y - 3, 10, 18), pc)
				for i in 3:
					# a big hourglass: every soul's time, ticking away
					var x := rng.randf_range(40, SEGMENT - 40)
					var base := ground - rng.randf_range(0, 20)
					var hh := rng.randf_range(70, 100)
					draw_rect(Rect2(x - 26, base - hh - 8, 52, 8), pc)
					draw_rect(Rect2(x - 26, base - 8, 52, 8), pc)
					draw_colored_polygon(PackedVector2Array([Vector2(x - 20, base - hh), Vector2(x + 20, base - hh),
						Vector2(x + 3, base - hh * 0.5), Vector2(x + 20, base - 8), Vector2(x - 20, base - 8),
						Vector2(x - 3, base - hh * 0.5)]), color.darkened(0.2))
					draw_colored_polygon(PackedVector2Array([Vector2(x - 12, base - 8), Vector2(x + 12, base - 8),
						Vector2(x, base - 26)]), Color(Color("e0a050"), 0.25))
					draw_line(Vector2(x, base - hh * 0.5), Vector2(x, base - 26), Color(Color("e0a050"), 0.25), 1.5)
				for i in 2:
					# a pendulum hanging from the roof
					var x := rng.randf_range(0, SEGMENT)
					var l := rng.randf_range(160, 260)
					var a := rng.randf_range(-0.25, 0.25)
					var bob := Vector2(x, -10) + Vector2(sin(a), cos(a)) * l
					draw_line(Vector2(x, -10), bob, pc, 3.0)
					draw_circle(bob, 18.0, pc)
					draw_circle(bob, 8.0, Color(Color("e0a050"), 0.18))
		"void":
			# the Warp Demon's void: stars, shadow portals and broken rocks
			# drifting far off; jagged floating islands up close
			if depth < 0.5:
				for i in 60:
					var sp := Vector2(rng.randf_range(0, SEGMENT), rng.randf_range(-100, h * 0.8))
					var sz := rng.randf_range(1.0, 2.5)
					draw_rect(Rect2(sp, Vector2(sz, sz)), Color(Color("d9c4ff"), rng.randf_range(0.25, 0.7)))
				for i in 3:
					# a swirling shadow portal
					var c := Vector2((i + 0.5) * SEGMENT / 3.0 + rng.randf_range(-80, 80), rng.randf_range(h * 0.15, h * 0.5))
					var r := rng.randf_range(40, 80)
					for k in 4:
						draw_arc(c, r * (1.0 - k * 0.2), k * 0.8, k * 0.8 + 4.6, 24, Color(Color("9a4cff"), 0.10 + k * 0.05), 5.0)
					draw_circle(c, r * 0.3, Color(0, 0, 0, 0.5))
				for i in 6:
					_rock(Vector2(rng.randf_range(0, SEGMENT), rng.randf_range(h * 0.2, h * 0.7)), rng.randf_range(16, 40), rng)
			else:
				for i in 3:
					var c := Vector2(rng.randf_range(60, SEGMENT - 60), rng.randf_range(h * 0.25, h * 0.6))
					var w := rng.randf_range(70, 140)
					# a floating island: a flat top, a jagged point underneath
					draw_colored_polygon(PackedVector2Array([c + Vector2(-w, 0), c + Vector2(w, 0), c + Vector2(w * 0.6, w * 0.35),
						c + Vector2(w * 0.15, w * 0.9), c + Vector2(-w * 0.3, w * 0.5), c + Vector2(-w * 0.8, w * 0.25)]), color)
					draw_rect(Rect2(c + Vector2(-w, -3), Vector2(w * 2, 3)), Color(Color("c38cff"), 0.2))
					# a chain hanging off it into the dark
					for k in 6:
						draw_rect(Rect2(c + Vector2(w * 0.5 - 3, w * 0.25 + k * 12.0), Vector2(6, 8)), color.lightened(0.08))
		"glitch":
			# the Edit God's world: a huge faint grid with floating editor
			# panels far off; cursor arrows, half-drawn blocks and loose
			# pixels up close
			if depth < 0.5:
				var gl := Color(Color("5ff2ff"), 0.06)
				for i in 17:
					draw_rect(Rect2(i * SEGMENT / 16.0, -400, 2, h + 800), gl)
				for j in 14:
					draw_rect(Rect2(0, -100 + j * 64.0, SEGMENT, 2), gl)
				for i in 3:
					# a floating palette panel with little tiles on it
					var c := Vector2((i + 0.5) * SEGMENT / 3.0 + rng.randf_range(-90, 90), rng.randf_range(h * 0.12, h * 0.5))
					var w := rng.randf_range(110, 170)
					draw_rect(Rect2(c - Vector2(w * 0.5, 40), Vector2(w, 80)), color.lightened(0.06))
					draw_rect(Rect2(c - Vector2(w * 0.5, 40), Vector2(w, 10)), Color(Color("5ff2ff"), 0.16))
					for k in int(w / 26.0):
						var tc: Color = [Color("ff5fd2"), Color("5ff2ff"), Color("ffd166"), Color("6bff8f")][k % 4]
						draw_rect(Rect2(c + Vector2(-w * 0.5 + 8 + k * 26, -18), Vector2(18, 18)), Color(tc, 0.16))
						draw_rect(Rect2(c + Vector2(-w * 0.5 + 8 + k * 26, 8), Vector2(18, 18)), Color(tc, 0.1))
			else:
				for i in 4:
					# a giant cursor arrow
					var c := Vector2(rng.randf_range(40, SEGMENT - 80), rng.randf_range(h * 0.15, h * 0.55))
					var s := rng.randf_range(0.8, 1.4)
					draw_colored_polygon(PackedVector2Array([c, c + Vector2(0, 54) * s, c + Vector2(14, 42) * s,
						c + Vector2(24, 62) * s, c + Vector2(32, 58) * s, c + Vector2(22, 38) * s, c + Vector2(40, 38) * s]), color)
				for i in 5:
					# a half-drawn block: just its corners
					var b := Vector2(rng.randf_range(0, SEGMENT - 60), rng.randf_range(h * 0.1, h * 0.7))
					var bs := rng.randf_range(30, 56)
					draw_rect(Rect2(b, Vector2(bs * 0.4, 4)), color.lightened(0.1))
					draw_rect(Rect2(b, Vector2(4, bs * 0.4)), color.lightened(0.1))
					draw_rect(Rect2(b + Vector2(bs * 0.6, bs - 4), Vector2(bs * 0.4, 4)), color.lightened(0.1))
					draw_rect(Rect2(b + Vector2(bs - 4, bs * 0.6), Vector2(4, bs * 0.4)), color.lightened(0.1))
				for i in 30:
					var px := Vector2(rng.randf_range(0, SEGMENT), rng.randf_range(0, h * 0.8))
					draw_rect(Rect2(px, Vector2(4, 4)), Color(Color("ff5fd2") if i % 3 == 0 else Color("5ff2ff"), 0.12))
		"stage":
			# Charlotte's concert hall: a crowd waving glowsticks and light beams far
			# off; stage trusses with spotlights and speaker stacks up close
			if depth < 0.5:
				for i in 5:
					var x := (i + 0.5) * SEGMENT / 5.0
					var a := rng.randf_range(-0.4, 0.4)
					var col: Color = [Color("ff4fd8"), Color("39e6ff"), Color("d9f24a"), Color("2fd35b")][i % 4]
					draw_colored_polygon(PackedVector2Array([Vector2(x - 6, -40), Vector2(x + 6, -40),
						Vector2(x + 90 + a * 400, ground), Vector2(x - 90 + a * 400, ground)]), Color(col, 0.06))
				for i in 46:
					var x := i * SEGMENT / 46.0 + rng.randf_range(-6, 6)
					var hy := ground - 26.0 - rng.randf_range(0, 14)
					draw_circle(Vector2(x, hy), 9.0, color)
					draw_rect(Rect2(x - 11, hy + 6, 22, 40), color)
					if rng.randf() < 0.3:
						var col: Color = [Color("ff4fd8"), Color("39e6ff"), Color("d9f24a"), Color("2fd35b")][rng.randi() % 4]
						var s := -1.0 if rng.randf() < 0.5 else 1.0
						draw_line(Vector2(x + s * 6, hy + 4), Vector2(x + s * 14, hy - 22), Color(col, 0.7), 3.0)
			else:
				# a truss along the top with hanging lights
				draw_rect(Rect2(0, 30, SEGMENT, 6), color)
				draw_rect(Rect2(0, 54, SEGMENT, 6), color)
				for k in 32:
					var x := k * SEGMENT / 32.0
					draw_line(Vector2(x, 33), Vector2(x + SEGMENT / 64.0, 57), color, 3.0)
				for i in 6:
					var x := rng.randf_range(20, SEGMENT - 20)
					draw_rect(Rect2(x - 8, 60, 16, 18), color)
					draw_rect(Rect2(x - 5, 76, 10, 3), Color(Color("ffd23f"), 0.35))
				for i in 2:
					# a stack of speaker boxes
					var x := rng.randf_range(0, SEGMENT - 80)
					for k in 3:
						draw_rect(Rect2(x, ground - 60 - k * 56, 70, 54), color)
						draw_arc(Vector2(x + 35, ground - 33 - k * 56), 16.0, 0.0, TAU, 16, color.lightened(0.08), 3.0)
		"moon":
			# the moon: big craters and jagged mountains far off, with an old
			# rocket standing on its fins; moon rocks, antennas and a flag up close
			if depth < 0.5:
				for i in 5:
					var x := rng.randf_range(0, SEGMENT)
					var mh := rng.randf_range(90, 190)
					var mw := rng.randf_range(80, 150)
					draw_colored_polygon(PackedVector2Array([Vector2(x - mw, ground), Vector2(x - mw * 0.3, ground - mh * 0.7),
						Vector2(x, ground - mh), Vector2(x + mw * 0.4, ground - mh * 0.6), Vector2(x + mw, ground)]), color)
					draw_line(Vector2(x - mw * 0.3, ground - mh * 0.7), Vector2(x, ground - mh), color.lightened(0.12), 3.0)
				# an old rocket on its fins, far away
				var tx := rng.randf_range(200, SEGMENT - 200)
				var rc := color.darkened(0.2)
				draw_rect(Rect2(tx - 14, ground - 190, 28, 170), rc)
				draw_colored_polygon(PackedVector2Array([Vector2(tx - 14, ground - 190), Vector2(tx, ground - 240),
					Vector2(tx + 14, ground - 190)]), rc)
				draw_colored_polygon(PackedVector2Array([Vector2(tx - 14, ground - 70), Vector2(tx - 32, ground),
					Vector2(tx - 14, ground - 20)]), rc)
				draw_colored_polygon(PackedVector2Array([Vector2(tx + 14, ground - 70), Vector2(tx + 32, ground),
					Vector2(tx + 14, ground - 20)]), rc)
				draw_rect(Rect2(tx - 6, ground - 160, 12, 12), Color(Color("ffd25a"), 0.35))
			else:
				for i in 4:
					# a crater rim: a low bump with a dark bowl
					var x := rng.randf_range(0, SEGMENT - 120)
					var w := rng.randf_range(80, 160)
					draw_colored_polygon(PackedVector2Array([Vector2(x, ground - 20), Vector2(x + w * 0.2, ground - 42),
						Vector2(x + w * 0.8, ground - 42), Vector2(x + w, ground - 20)]), color)
					draw_rect(Rect2(x + w * 0.25, ground - 40, w * 0.5, 6), color.darkened(0.25))
				for i in 2:
					# an antenna with a blinking tip
					var x := rng.randf_range(0, SEGMENT)
					draw_rect(Rect2(x - 2, ground - 150, 4, 130), color)
					draw_line(Vector2(x, ground - 120), Vector2(x - 20, ground - 30), color, 3.0)
					draw_line(Vector2(x, ground - 120), Vector2(x + 20, ground - 30), color, 3.0)
					draw_rect(Rect2(x - 3, ground - 156, 6, 6), Color(Color("ff5a5a"), 0.5))
				# a little skull flag
				var fx := rng.randf_range(100, SEGMENT - 100)
				draw_rect(Rect2(fx, ground - 110, 3, 90), color)
				draw_rect(Rect2(fx + 3, ground - 110, 40, 24), color.lightened(0.1))
				draw_circle(Vector2(fx + 23, ground - 99), 6.0, color.darkened(0.2))
		"shadow":
			# the Shadow Realm: purple mist, thorny black trees far off;
			# thorn vines hanging down close by
			if depth < 0.5:
				for i in 5:
					var y := rng.randf_range(h * 0.2, h * 0.8)
					draw_rect(Rect2(0, y, SEGMENT, rng.randf_range(10, 30)), Color(Color("7a22d6"), 0.05))
				for i in 6:
					var x := rng.randf_range(0, SEGMENT)
					var th := rng.randf_range(140, 260)
					draw_rect(Rect2(x - 5, ground - th, 10, th + 20), color)
					for k in 4:
						var by := ground - th + k * th * 0.2
						var s := -1.0 if k % 2 == 0 else 1.0
						draw_line(Vector2(x, by + 20), Vector2(x + s * rng.randf_range(30, 60), by - 10), color, 4.0)
			else:
				for i in 7:
					var x := rng.randf_range(0, SEGMENT)
					var l := rng.randf_range(80, 220)
					draw_line(Vector2(x, -10), Vector2(x + rng.randf_range(-12, 12), l), color, 3.0)
					for k in int(l / 30.0):
						var ty := 10.0 + k * 30.0
						draw_colored_polygon(PackedVector2Array([Vector2(x - 2, ty), Vector2(x + 9, ty + 4), Vector2(x - 2, ty + 7)]), color)
		"deadwood":
			# the dead forest: big bare willows far off, some with a faint orange
			# face in the bark; drooping dead branches and falling red leaves near
			if depth < 0.5:
				for i in 5:
					var y := rng.randf_range(h * 0.3, h * 0.85)
					draw_rect(Rect2(0, y, SEGMENT, rng.randf_range(12, 34)), Color(Color("c8281e"), 0.04))
				for i in 5:
					var x := (i + 0.5) * SEGMENT / 5.0 + rng.randf_range(-60, 60)
					var th := rng.randf_range(170, 280)
					var tw := rng.randf_range(16, 26)
					draw_colored_polygon(PackedVector2Array([Vector2(x - tw * 1.8, ground + 10), Vector2(x - tw * 0.5, ground - th),
						Vector2(x + tw * 0.5, ground - th), Vector2(x + tw * 1.8, ground + 10)]), color)
					for k in 7:
						# drooping willow strands
						var bx := x + (k - 3) * tw * 0.9
						var top := ground - th - rng.randf_range(0, 30)
						var hang := rng.randf_range(80, 170)
						draw_line(Vector2(x, ground - th + 10), Vector2(bx + (k - 3) * 10.0, top), color, 4.0)
						draw_line(Vector2(bx + (k - 3) * 10.0, top), Vector2(bx + (k - 3) * 16.0, top + hang), color, 2.0)
					if i % 2 == 0:
						var fy := ground - th * 0.55
						var eye := Color(Color("ff8a2a"), 0.22)
						draw_colored_polygon(PackedVector2Array([Vector2(x - 12, fy - 4), Vector2(x - 3, fy), Vector2(x - 11, fy + 2)]), eye)
						draw_colored_polygon(PackedVector2Array([Vector2(x + 12, fy - 4), Vector2(x + 3, fy), Vector2(x + 11, fy + 2)]), eye)
						draw_polyline(PackedVector2Array([Vector2(x - 10, fy + 12), Vector2(x - 4, fy + 16), Vector2(x, fy + 13),
							Vector2(x + 4, fy + 16), Vector2(x + 10, fy + 12)]), eye, 2.0)
			else:
				for i in 6:
					# a dead branch hanging down from the canopy
					var x := rng.randf_range(0, SEGMENT)
					var l := rng.randf_range(90, 230)
					var bend := rng.randf_range(-30, 30)
					draw_polyline(PackedVector2Array([Vector2(x, -10), Vector2(x + bend * 0.4, l * 0.5), Vector2(x + bend, l)]), color, 3.0)
					for k in int(l / 40.0):
						var ty := 20.0 + k * 40.0
						var s := -1.0 if k % 2 == 0 else 1.0
						draw_line(Vector2(x + bend * ty / l, ty), Vector2(x + bend * ty / l + s * 14.0, ty + 16.0), color, 2.0)
				for i in 18:
					# falling red and orange leaves
					var lp := Vector2(rng.randf_range(0, SEGMENT), rng.randf_range(0, h * 0.85))
					var lc: Color = [Color("c8281e"), Color("e0662a"), Color("a8341a")][i % 3]
					draw_colored_polygon(PackedVector2Array([lp, lp + Vector2(5, -3), lp + Vector2(10, 0), lp + Vector2(5, 3)]),
						Color(lc, 0.35))
		"blackice":
			# the frozen black lake: ice peaks far off with faint green-blue
			# aurora bands over them; icicles hanging from the roof and drifting
			# snowflakes near
			if depth < 0.5:
				for i in 3:
					var y := rng.randf_range(h * 0.12, h * 0.4)
					var band := PackedVector2Array()
					for k in 9:
						band.append(Vector2(SEGMENT * k / 8.0, y + sin(k * 1.3 + i) * 26.0))
					draw_polyline(band, Color(Color("5fffd0") if i % 2 == 0 else Color("6fa8ff"), 0.07), 18.0)
				for i in 6:
					var x := rng.randf_range(-100, SEGMENT)
					var ph := rng.randf_range(150, 290)
					var pw := rng.randf_range(110, 210)
					var tip := Vector2(x + pw * 0.5, ground - ph)
					draw_colored_polygon(PackedVector2Array([Vector2(x, ground + 20), tip, Vector2(x + pw, ground + 20)]), color)
					draw_colored_polygon(PackedVector2Array([tip, tip + Vector2(pw * 0.12, ph * 0.2),
						tip + Vector2(0, ph * 0.13), tip + Vector2(-pw * 0.12, ph * 0.2)]), Color(Color("bfe8ff"), 0.12))
			else:
				for i in 14:
					# icicles hanging from the roof
					var x := rng.randf_range(0, SEGMENT)
					var l := rng.randf_range(30, 120)
					var w := rng.randf_range(5, 12)
					draw_colored_polygon(PackedVector2Array([Vector2(x - w, -10), Vector2(x + w, -10), Vector2(x, l)]), color)
					draw_line(Vector2(x - w * 0.4, 0), Vector2(x - 1, l * 0.7), Color(Color("bfe8ff"), 0.12), 1.5)
				for i in 26:
					# snowflakes
					var sp := Vector2(rng.randf_range(0, SEGMENT), rng.randf_range(0, h * 0.9))
					var r := rng.randf_range(1.5, 3.0)
					draw_rect(Rect2(sp - Vector2(r, r) * 0.5, Vector2(r, r)), Color(Color("d8f4ff"), 0.25))
		"spires":
			for i in 8:
				var x := rng.randf_range(0, SEGMENT - 60)
				var sh := rng.randf_range(150, 320) * (0.6 + depth * 0.5)
				var sw := rng.randf_range(30, 60)
				draw_rect(Rect2(x, ground - sh, sw, sh + 20), color)
				draw_colored_polygon(PackedVector2Array([Vector2(x - 6, ground - sh), Vector2(x + sw * 0.5, ground - sh - sw * 1.6), Vector2(x + sw + 6, ground - sh)]), color)
				draw_rect(Rect2(x + sw * 0.5 - 4, ground - sh + 30, 8, 14), Color(Config.COLOR_ACCENT, 0.25))


## A broken lump of rock floating in the void.
func _rock(c: Vector2, r: float, rng: RandomNumberGenerator) -> void:
	var pts := PackedVector2Array()
	for k in 7:
		pts.append(c + Vector2.from_angle(TAU * k / 7.0) * r * rng.randf_range(0.6, 1.0))
	draw_colored_polygon(pts, color.lightened(0.05))


## A rocky cave roof along the top with stalactites hanging from it.
func _cave_roof(rng: RandomNumberGenerator) -> void:
	draw_rect(Rect2(0, -400, SEGMENT, 430 - depth * 10.0), color)
	for i in 16:
		var x := rng.randf_range(0, SEGMENT)
		var w := rng.randf_range(10, 26)
		var slen := rng.randf_range(30, 120) * (0.6 + depth * 0.6)
		draw_colored_polygon(PackedVector2Array([Vector2(x - w, 20), Vector2(x + w, 20), Vector2(x + w * 0.3, 20 + slen * 0.4),
			Vector2(x, 20 + slen)]), color)


## A gear: a ring of square teeth round a wheel with spokes and a hub.
func _gear(c: Vector2, r: float, teeth: int, col: Color) -> void:
	var pts := PackedVector2Array()
	for k in teeth:
		var a0 := TAU * k / teeth
		var w := TAU / teeth
		pts.append(c + Vector2.from_angle(a0) * r)
		pts.append(c + Vector2.from_angle(a0 + w * 0.12) * (r + 14.0))
		pts.append(c + Vector2.from_angle(a0 + w * 0.42) * (r + 14.0))
		pts.append(c + Vector2.from_angle(a0 + w * 0.54) * r)
	draw_colored_polygon(pts, col)
	draw_arc(c, r * 0.72, 0, TAU, 32, color.darkened(0.25), r * 0.16)
	for k in 5:
		var a := TAU * k / 5.0
		draw_line(c, c + Vector2.from_angle(a) * r * 0.66, color.darkened(0.25), r * 0.1)
	draw_circle(c, r * 0.2, color.darkened(0.25))
	draw_circle(c, r * 0.08, col)


## A big round spider web centred on `c`: spokes, then a spiral of sagging rings.
func _web(c: Vector2, r: float, rng: RandomNumberGenerator) -> void:
	var silk := Color(color.lightened(0.3), 0.55)
	var n := 12
	var ends := []
	for k in n:
		var a := k * TAU / n + rng.randf_range(-0.08, 0.08)
		var e := c + Vector2(cos(a), sin(a)) * r * rng.randf_range(0.85, 1.1)
		ends.append(e)
		draw_line(c, e, silk, 1.5)
	for ring in 6:
		var f := 0.18 + ring * 0.15
		var pts := PackedVector2Array()
		for k in n + 1:
			var e: Vector2 = ends[k % n]
			pts.append(c + (e - c) * f)
		draw_polyline(pts, silk, 1.0)
	# threads holding the web up to the roof
	draw_line(ends[n * 3 / 4], Vector2(ends[n * 3 / 4].x, -20), silk, 1.0)


## The Reaper's castle on a hill, far away, with a red light in its tower.
func _castle(x: float, base: float) -> void:
	draw_colored_polygon(PackedVector2Array([Vector2(x - 180, base + 20), Vector2(x - 60, base - 50),
		Vector2(x + 70, base - 56), Vector2(x + 190, base + 20)]), color)
	var b := base - 50.0
	draw_rect(Rect2(x - 70, b - 70, 140, 72), color)
	for k in 8:
		draw_rect(Rect2(x - 70 + k * 19.0, b - 80, 11, 12), color)
	for s in [-1.0, 1.0]:
		var tx: float = x + s * 78.0
		draw_rect(Rect2(tx - 16, b - 120, 32, 122), color)
		draw_colored_polygon(PackedVector2Array([Vector2(tx - 21, b - 120), Vector2(tx, b - 168), Vector2(tx + 21, b - 120)]), color)
	draw_rect(Rect2(x - 14, b - 170, 28, 110), color)
	draw_colored_polygon(PackedVector2Array([Vector2(x - 19, b - 170), Vector2(x, b - 230), Vector2(x + 19, b - 170)]), color)
	draw_rect(Rect2(x - 4, b - 150, 8, 12), Color(Config.COLOR_ACCENT, 0.35))
	draw_rect(Rect2(x - 70 + 20, b - 40, 6, 9), Color(Config.COLOR_ACCENT, 0.18))
	draw_rect(Rect2(x + 40, b - 34, 6, 9), Color(Config.COLOR_ACCENT, 0.18))


func _tree(x: float, base: float, rng: RandomNumberGenerator) -> void:
	var th := 120.0 * (0.7 + depth * 0.5)
	draw_line(Vector2(x, base), Vector2(x + 6, base - th), color, 9.0)
	for i in 5:
		var y := base - th * rng.randf_range(0.4, 1.0)
		var dir := -1.0 if i % 2 == 0 else 1.0
		draw_line(Vector2(x + 4, y), Vector2(x + 4 + dir * rng.randf_range(25, 55), y - rng.randf_range(15, 40)), color, 4.0)


## Space (levels 111-120): no ground, just floating asteroids (far), and
## rocks, a satellite and the old rocket drifting by (near).
func _space(rng: RandomNumberGenerator, h: float) -> void:
	var n := 7 if depth < 0.5 else 4
	for i in n:
		var x := rng.randf_range(0, SEGMENT)
		var y := rng.randf_range(h * 0.15, h * 0.95)
		var r := rng.randf_range(14, 40) * (0.6 + depth * 0.8)
		var pts := PackedVector2Array()
		for k in 9:
			var a := TAU * k / 9.0
			pts.append(Vector2(x, y) + Vector2(cos(a), sin(a)) * r * (0.75 + 0.25 * sin(a * 3.0 + i)))
		draw_colored_polygon(pts, color)
		draw_rect(Rect2(x - r * 0.3, y - r * 0.2, r * 0.3, r * 0.2), color.darkened(0.25))
		draw_rect(Rect2(x - r * 0.5, y - r * 0.6, r * 0.4, 3), color.lightened(0.12))
	if depth < 0.5:
		return
	# a satellite with solar panels and a blinking light
	var sx := rng.randf_range(100, SEGMENT - 100)
	var sy := rng.randf_range(h * 0.2, h * 0.5)
	draw_rect(Rect2(sx - 10, sy - 8, 20, 16), color.lightened(0.1))
	for d in [-1.0, 1.0]:
		draw_rect(Rect2(sx + d * 14 - (30 if d < 0 else 0), sy - 6, 30, 12), color.lightened(0.05))
		for k in 3:
			draw_line(Vector2(sx + d * 14 + d * k * 10, sy - 6), Vector2(sx + d * 14 + d * k * 10, sy + 6), color.darkened(0.2), 1.0)
	draw_line(Vector2(sx, sy - 8), Vector2(sx, sy - 20), color.lightened(0.1), 2.0)
	draw_rect(Rect2(sx - 2, sy - 23, 4, 4), Color(Color("ff5a5a"), 0.5))
	# the old moon rocket, out of fuel, tumbling slowly far behind
	var rx := rng.randf_range(200, SEGMENT - 200)
	var ry := rng.randf_range(h * 0.55, h * 0.8)
	var rot := rng.randf_range(-0.8, 0.8)
	var body := [Vector2(-10, -40), Vector2(10, -40), Vector2(10, 30), Vector2(-10, 30)]
	var pts := PackedVector2Array()
	for v in body:
		pts.append(Vector2(rx, ry) + (v as Vector2).rotated(rot))
	draw_colored_polygon(pts, color.lightened(0.08))
	draw_colored_polygon(PackedVector2Array([Vector2(rx, ry) + Vector2(-10, -40).rotated(rot),
		Vector2(rx, ry) + Vector2(0, -62).rotated(rot), Vector2(rx, ry) + Vector2(10, -40).rotated(rot)]), color.lightened(0.08))
	for d in [-1.0, 1.0]:
		draw_colored_polygon(PackedVector2Array([Vector2(rx, ry) + Vector2(d * 10, 10).rotated(rot),
			Vector2(rx, ry) + Vector2(d * 22, 34).rotated(rot), Vector2(rx, ry) + Vector2(d * 10, 30).rotated(rot)]), color)
	draw_circle(Vector2(rx, ry) + Vector2(0, -16).rotated(rot), 5.0, Color(Color("ffd25a"), 0.35))
