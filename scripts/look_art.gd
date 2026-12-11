extends RefCounted
## Skins that aren't a skull with a hat: a skin's "look" (scripts/skins.gd)
## picks one of these. Centred on `c`, `r` = head radius like SkullArt, `look`
## (-1 … 1) = where it's facing, `eye` = the eye colour right now.
## Only rects, small polygons and a few circles, so they're cheap every frame.

const SkullArt = preload("res://scripts/skull_art.gd")


static func draw(ci: CanvasItem, c: Vector2, r: float, look_id: String, bone: Color, eye: Color,
		time: float, look: float) -> void:
	match look_id:
		"goat":
			_draw_goat(ci, c, r, bone, eye, time, look)
		"bread":
			_draw_bread(ci, c, r, eye, time, look)
		"lego":
			_draw_lego(ci, c, r, look)
		_:
			SkullArt.draw_skull(ci, c, r, bone, eye, look)


## Risaan the goat: a goat skull with curly horns, floppy ears and a beard.
static func _draw_goat(ci: CanvasItem, c: Vector2, r: float, bone: Color, eye: Color, time: float,
		look: float) -> void:
	var horn := Color("8a7a62")
	var horn_dark := Color("5e5240")
	# horns curl back over the head
	for side: float in [-1.0, 1.0]:
		var base := c + Vector2(side * r * 0.45, -r * 0.85)
		var pts := PackedVector2Array()
		for i in 7:
			var k := float(i) / 6.0
			var a := -PI * 0.5 + side * (0.2 + k * 2.2)
			pts.append(base + Vector2(cos(a) * r * (0.2 + k * 0.55), sin(a) * r * (0.55 + k * 0.1)) \
				+ Vector2(side * r * k * 0.35, 0))
		for i in pts.size() - 1:
			ci.draw_line(pts[i], pts[i + 1], horn_dark, r * (0.42 - i * 0.045) + 1.5)
			ci.draw_line(pts[i], pts[i + 1], horn, r * (0.34 - i * 0.045))
	# floppy ears sticking out sideways
	for side: float in [-1.0, 1.0]:
		var e := c + Vector2(side * r * 0.95, -r * 0.2)
		var flop := sin(time * 4.0 + side) * r * 0.05
		ci.draw_colored_polygon(PackedVector2Array([e + Vector2(-side * r * 0.1, -r * 0.18),
			e + Vector2(side * r * 0.65, r * 0.05 + flop), e + Vector2(side * r * 0.5, r * 0.28 + flop),
			e + Vector2(-side * r * 0.05, r * 0.2)]), bone.darkened(0.15))
		ci.draw_colored_polygon(PackedVector2Array([e + Vector2(side * r * 0.05, -r * 0.05),
			e + Vector2(side * r * 0.5, r * 0.08 + flop), e + Vector2(side * r * 0.42, r * 0.18 + flop),
			e + Vector2(side * r * 0.02, r * 0.12)]), Color("e8a0a0"))
	SkullArt.draw_skull(ci, c, r, bone, eye, look)
	# goat eyes have a sideways bar
	var ex := look * r * 0.14
	for side: float in [-1.0, 1.0]:
		var p := c + Vector2(side * r * 0.4 + ex + look * r * 0.06, r * 0.1)
		ci.draw_rect(Rect2(p - Vector2(r * 0.12, r * 0.03), Vector2(r * 0.24, maxf(1.0, r * 0.06))), Color("0b0a10"))
	# a little beard under the chin
	var chin := c + Vector2(look * r * 0.1, r * 0.88)
	ci.draw_colored_polygon(PackedVector2Array([chin + Vector2(-r * 0.3, 0), chin + Vector2(r * 0.3, 0),
		chin + Vector2(r * 0.05 + sin(time * 3.0) * r * 0.04, r * 0.62)]), bone.darkened(0.3))


## Jett the bread: a slice of bread with a face.
static func _draw_bread(ci: CanvasItem, c: Vector2, r: float, eye: Color, time: float, look: float) -> void:
	var crust := Color("b8742e")
	var crust_dark := Color("8a521e")
	var crumb := Color("f6dfa6")
	var top := c + Vector2(0, -r * 0.35)
	# the crust: two round bumps on top of a square slice
	ci.draw_rect(Rect2(c.x - r * 1.0, top.y, r * 2.0, r * 1.35), crust_dark)
	ci.draw_circle(top + Vector2(-r * 0.5, 0), r * 0.62, crust_dark)
	ci.draw_circle(top + Vector2(r * 0.5, 0), r * 0.62, crust_dark)
	ci.draw_rect(Rect2(c.x - r * 0.92, top.y, r * 1.84, r * 1.27), crust)
	ci.draw_circle(top + Vector2(-r * 0.5, 0), r * 0.55, crust)
	ci.draw_circle(top + Vector2(r * 0.5, 0), r * 0.55, crust)
	# the soft inside
	ci.draw_rect(Rect2(c.x - r * 0.76, top.y, r * 1.52, r * 1.12), crumb)
	ci.draw_circle(top + Vector2(-r * 0.46, 0), r * 0.4, crumb)
	ci.draw_circle(top + Vector2(r * 0.46, 0), r * 0.4, crumb)
	# holes in the bread
	for p in [Vector2(-0.45, 0.55), Vector2(0.5, 0.62), Vector2(0.05, -0.45)]:
		ci.draw_rect(Rect2(c + Vector2(p.x, p.y) * r, Vector2(r * 0.1, r * 0.08)), crumb.darkened(0.15))
	# face
	var ex := look * r * 0.16
	var dark := Color("3a2410")
	for side: float in [-1.0, 1.0]:
		var p := c + Vector2(side * r * 0.32 + ex, -r * 0.05)
		ci.draw_circle(p, r * 0.16, dark)
		ci.draw_circle(p + Vector2(look * r * 0.04 - r * 0.04, -r * 0.05), r * 0.06, eye)
	var m := c + Vector2(ex, r * 0.3)
	ci.draw_arc(m, r * 0.22, 0.2, PI - 0.2, 8, dark, maxf(1.0, r * 0.08))
	# rosy cheeks
	for side: float in [-1.0, 1.0]:
		ci.draw_rect(Rect2(c + Vector2(side * r * 0.55 + ex - r * 0.08, r * 0.2), Vector2(r * 0.16, r * 0.08)),
			Color(Color("ff8a7a"), 0.6 + 0.1 * sin(time * 2.0)))


## Aiden the lego: a yellow toy-brick head with a stud on top and a smile.
static func _draw_lego(ci: CanvasItem, c: Vector2, r: float, look: float) -> void:
	var yellow := Color("ffcd1f")
	var shade := Color("d9a600")
	var dark := Color("1a1408")
	# neck and stud
	ci.draw_rect(Rect2(c.x - r * 0.5, c.y + r * 0.8, r * 1.0, r * 0.2), shade)
	ci.draw_rect(Rect2(c.x - r * 0.42, c.y - r * 1.12, r * 0.84, r * 0.3), shade)
	ci.draw_rect(Rect2(c.x - r * 0.36, c.y - r * 1.12, r * 0.6, r * 0.24), yellow)
	# the head: a rounded block
	ci.draw_rect(Rect2(c.x - r * 0.88, c.y - r * 0.82, r * 1.76, r * 1.64), shade)
	ci.draw_rect(Rect2(c.x - r * 0.95, c.y - r * 0.7, r * 1.9, r * 1.4), shade)
	ci.draw_rect(Rect2(c.x - r * 0.82, c.y - r * 0.76, r * 1.56, r * 1.52), yellow)
	ci.draw_rect(Rect2(c.x - r * 0.89, c.y - r * 0.64, r * 1.6, r * 1.28), yellow)
	ci.draw_rect(Rect2(c.x - r * 0.6, c.y - r * 0.66, r * 0.3, r * 1.3), yellow.lightened(0.2))
	# the classic face: two dots and a smile
	var ex := look * r * 0.18
	for side: float in [-1.0, 1.0]:
		ci.draw_circle(c + Vector2(side * r * 0.32 + ex, -r * 0.12), r * 0.12, dark)
		ci.draw_circle(c + Vector2(side * r * 0.32 + ex - r * 0.04, -r * 0.16), r * 0.04, Color.WHITE)
	ci.draw_arc(c + Vector2(ex, r * 0.1), r * 0.4, 0.35, PI - 0.35, 10, dark, maxf(1.2, r * 0.09))
