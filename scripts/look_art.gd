extends RefCounted
## Skins that aren't a skull with a hat: a skin's "look" (scripts/skins.gd)
## picks one of these. Centred on `c`, `r` = head radius like SkullArt, `look`
## (-1 … 1) = where it's facing, `eye` = the eye colour right now.
## Only rects, small polygons and a few circles, so they're cheap every frame.

const SkullArt = preload("res://scripts/skull_art.gd")
const Abilities = preload("res://scripts/abilities.gd")


static func draw(ci: CanvasItem, c: Vector2, r: float, look_id: String, bone: Color, eye: Color,
		time: float, look: float) -> void:
	match look_id:
		"goat":
			_draw_goat(ci, c, r, bone, eye, time, look)
		"bread":
			_draw_bread(ci, c, r, eye, time, look)
		"lego":
			_draw_lego(ci, c, r, look)
		"gold_lego":
			_draw_gold_lego(ci, c, r, time, look)
		"dj":
			_draw_dj(ci, c, r, bone, eye, time, look)
		"burger":
			_draw_burger(ci, c, r, eye, time, look)
		"sixseven":
			_draw_sixseven(ci, c, r, bone, eye, time, look)
		"comic":
			_draw_comic(ci, c, r, bone, eye, time, look)
		"ham":
			_draw_ham(ci, c, r, eye, time, look)
		"retriever":
			_draw_retriever(ci, c, r, bone, eye, time, look)
		"frog":
			draw_frog(ci, c, r, bone, eye, time, look, 0.0)
		"tank_engine":
			_draw_tank_engine(ci, c, r, bone, eye, time, look)
		"sniper":
			draw_sniper(ci, c, r, bone, eye, look, true)
		"beaver":
			draw_beaver(ci, c, r, bone, eye, time, look, 0.0)
		"dice":
			draw_dice(ci, c, r, bone, eye, time, look)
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


## Aiden the golden lego: a shiny 2x1 gold brick with two studs, a smile and
## a glint that sweeps across it.
static func _draw_gold_lego(ci: CanvasItem, c: Vector2, r: float, time: float, look: float) -> void:
	var gold := Color("ffc928")
	var light := Color("fff0a0")
	var shade := Color("c98a00")
	var deep := Color("8a5a00")
	var dark := Color("3a2400")
	# two studs on top
	for side: float in [-1.0, 1.0]:
		var sx := c.x + side * r * 0.5
		ci.draw_rect(Rect2(sx - r * 0.34, c.y - r * 1.12, r * 0.68, r * 0.36), deep)
		ci.draw_rect(Rect2(sx - r * 0.3, c.y - r * 1.12, r * 0.6, r * 0.3), shade)
		ci.draw_rect(Rect2(sx - r * 0.26, c.y - r * 1.12, r * 0.4, r * 0.22), gold)
		ci.draw_rect(Rect2(sx - r * 0.22, c.y - r * 1.1, r * 0.12, r * 0.12), light)
	# the brick
	ci.draw_rect(Rect2(c.x - r * 1.08, c.y - r * 0.8, r * 2.16, r * 1.7), deep)
	ci.draw_rect(Rect2(c.x - r, c.y - r * 0.76, r * 2.0, r * 1.58), shade)
	ci.draw_rect(Rect2(c.x - r, c.y - r * 0.76, r * 1.86, r * 1.42), gold)
	ci.draw_rect(Rect2(c.x - r, c.y - r * 0.76, r * 1.86, r * 0.16), light)
	ci.draw_rect(Rect2(c.x - r * 0.86, c.y - r * 0.6, r * 0.16, r * 1.1), Color(light, 0.7))
	# a glint sweeping across every couple of seconds
	var k := fmod(time * 0.6, 1.6)
	if k < 1.0:
		var gx := c.x - r + k * r * 2.0
		ci.draw_colored_polygon(PackedVector2Array([Vector2(gx - r * 0.1, c.y - r * 0.76),
			Vector2(gx + r * 0.18, c.y - r * 0.76), Vector2(gx - r * 0.2, c.y + r * 0.66),
			Vector2(gx - r * 0.48, c.y + r * 0.66)]), Color(1, 1, 1, 0.45))
	# face
	var ex := look * r * 0.18
	for side: float in [-1.0, 1.0]:
		ci.draw_circle(c + Vector2(side * r * 0.34 + ex, -r * 0.1), r * 0.13, dark)
		ci.draw_circle(c + Vector2(side * r * 0.34 + ex - r * 0.04, -r * 0.14), r * 0.045, Color.WHITE)
	ci.draw_arc(c + Vector2(ex, r * 0.1), r * 0.42, 0.35, PI - 0.35, 10, dark, maxf(1.2, r * 0.09))
	# twinkles round it
	for i in 2:
		var t := fmod(time * 1.3 + i * 0.5, 1.0)
		var sp := c + Vector2((i * 2 - 1) * r * 1.15, -r * 0.9 + i * r * 0.9)
		var s := r * 0.28 * sin(t * PI)
		ci.draw_line(sp - Vector2(s, 0), sp + Vector2(s, 0), Color(1, 1, 0.8, 0.9), maxf(1.0, r * 0.07))
		ci.draw_line(sp - Vector2(0, s), sp + Vector2(0, s), Color(1, 1, 0.8, 0.9), maxf(1.0, r * 0.07))


## William the DJ: a skull with big headphones, shades and music notes
## bopping off it.
static func _draw_dj(ci: CanvasItem, c: Vector2, r: float, bone: Color, eye: Color, time: float,
		look: float) -> void:
	var band := Color("26222e")
	var cup := Color("3a3448")
	var glow := Color("39e6ff")
	var pink := Color("ff4fd8")
	var beat := absf(sin(time * 6.0))
	# music notes floating up behind the head
	var back := -1.0 if look > 0.05 else 1.0
	for i in 2:
		var t := fmod(time * 0.8 + i * 0.5, 1.0)
		var p := c + Vector2(back * r * (1.1 + t * 0.5), -r * (0.2 + t * 1.3))
		var col := Color(pink if i == 0 else glow, 1.0 - t)
		ci.draw_circle(p, r * 0.16, col)
		ci.draw_line(p + Vector2(r * 0.14, 0), p + Vector2(r * 0.14, -r * 0.45), col, maxf(1.0, r * 0.07))
		ci.draw_line(p + Vector2(r * 0.14, -r * 0.45), p + Vector2(r * 0.34, -r * 0.32), col, maxf(1.0, r * 0.07))
	SkullArt.draw_skull(ci, c, r, bone, eye, look)
	# shades over the eyes
	var ex := look * r * 0.14
	var shade_y := c.y - r * 0.08
	ci.draw_rect(Rect2(c.x - r * 0.72 + ex, shade_y, r * 1.44, r * 0.1), band)
	for side: float in [-1.0, 1.0]:
		var p := Vector2(c.x + side * r * 0.4 + ex, shade_y + r * 0.14)
		ci.draw_rect(Rect2(p.x - r * 0.28, p.y - r * 0.16, r * 0.56, r * 0.34), band)
		ci.draw_rect(Rect2(p.x - r * 0.22, p.y - r * 0.12, r * 0.18, r * 0.08), Color(glow, 0.8))
	# the headband over the top
	ci.draw_arc(c + Vector2(0, -r * 0.1), r * 1.08, PI + 0.25, TAU - 0.25, 14, band, maxf(2.0, r * 0.22))
	ci.draw_arc(c + Vector2(0, -r * 0.1), r * 1.08, PI + 0.5, TAU - 0.5, 10, Color(glow, 0.5), maxf(1.0, r * 0.06))
	# ear cups that pulse to the beat
	for side: float in [-1.0, 1.0]:
		var e := c + Vector2(side * r * 1.0, r * 0.02)
		ci.draw_rect(Rect2(e.x - r * 0.24, e.y - r * 0.42, r * 0.48, r * 0.84), band)
		ci.draw_rect(Rect2(e.x - r * 0.18, e.y - r * 0.36, r * 0.36, r * 0.72), cup)
		ci.draw_rect(Rect2(e.x - r * 0.1, e.y - r * 0.2, r * 0.2, r * 0.4), Color(pink, 0.6 + 0.4 * beat))


## Cole the Burger: a bun with sesame seeds, cheese, lettuce, a patty and a
## happy face on the top bun.
static func _draw_burger(ci: CanvasItem, c: Vector2, r: float, eye: Color, time: float, look: float) -> void:
	var bun := Color("e8a24a")
	var bun_dark := Color("b8742e")
	var bun_light := Color("f6c873")
	var patty := Color("5a2e1a")
	var cheese := Color("ffcf3a")
	var lettuce := Color("6cc04a")
	var tomato := Color("e0402a")
	var dark := Color("2a1408")
	var wob := sin(time * 5.0) * r * 0.03
	# top bun: a dome (the fillings cover its bottom half)
	ci.draw_circle(c + Vector2(0, -r * 0.1), r * 1.0, bun_dark)
	ci.draw_circle(c + Vector2(0, -r * 0.12), r * 0.94, bun)
	ci.draw_circle(c + Vector2(-r * 0.4 + look * r * 0.1, -r * 0.6), r * 0.22, bun_light)
	# sesame seeds
	for p in [Vector2(-0.5, -0.62), Vector2(0.05, -0.85), Vector2(0.55, -0.6), Vector2(-0.6, -0.25), Vector2(0.62, -0.22)]:
		ci.draw_rect(Rect2(c + Vector2(p.x * r - r * 0.07, p.y * r - r * 0.035), Vector2(r * 0.14, r * 0.07)), Color("fff4d8"))
	# lettuce, tomato, cheese drips and the patty
	for i in 6:
		var x := c.x - r * 1.05 + i * r * 0.35
		ci.draw_colored_polygon(PackedVector2Array([Vector2(x, c.y + r * 0.08), Vector2(x + r * 0.4, c.y + r * 0.08),
			Vector2(x + r * 0.2, c.y + r * 0.3 + wob)]), lettuce)
	ci.draw_rect(Rect2(c.x - r * 1.05, c.y + r * 0.04, r * 2.1, r * 0.12), lettuce)
	ci.draw_rect(Rect2(c.x - r * 0.95, c.y + r * 0.16, r * 1.9, r * 0.12), tomato)
	ci.draw_rect(Rect2(c.x - r * 1.0, c.y + r * 0.34, r * 2.0, r * 0.3), patty)
	ci.draw_rect(Rect2(c.x - r * 1.02, c.y + r * 0.27, r * 2.04, r * 0.1), cheese)
	for x in [-0.6, 0.1, 0.65]:
		ci.draw_colored_polygon(PackedVector2Array([Vector2(c.x + (x - 0.14) * r, c.y + r * 0.36),
			Vector2(c.x + (x + 0.14) * r, c.y + r * 0.36), Vector2(c.x + x * r, c.y + r * 0.56 + wob)]), cheese)
	# bottom bun
	ci.draw_rect(Rect2(c.x - r * 0.95, c.y + r * 0.62, r * 1.9, r * 0.36), bun_dark)
	ci.draw_rect(Rect2(c.x - r * 0.9, c.y + r * 0.62, r * 1.8, r * 0.28), bun)
	# face
	var ex := look * r * 0.16
	for side: float in [-1.0, 1.0]:
		var p := c + Vector2(side * r * 0.32 + ex, -r * 0.4)
		ci.draw_circle(p, r * 0.14, dark)
		ci.draw_circle(p + Vector2(look * r * 0.04 - r * 0.03, -r * 0.04), r * 0.05, eye)
	ci.draw_arc(c + Vector2(ex, -r * 0.24), r * 0.2, 0.25, PI - 0.25, 8, dark, maxf(1.0, r * 0.08))


## Joey the 67: a round gold head with a big "67" for a face, hands doing
## the six-seven wave beside it.
static func _draw_sixseven(ci: CanvasItem, c: Vector2, r: float, bone: Color, eye: Color, time: float,
		look: float) -> void:
	var dark := Color("2a1a40")
	var purple := Color("9d4edd")
	ci.draw_circle(c, r * 1.04, dark)
	ci.draw_circle(c, r * 0.94, bone)
	ci.draw_circle(c + Vector2(-r * 0.35, -r * 0.45), r * 0.22, bone.lightened(0.4))
	var ex := look * r * 0.14
	Abilities.draw_67(ci, c + Vector2(ex, -r * 0.08), r * 0.95, purple, Color.WHITE)
	# little eyes on the numbers
	for side: float in [-1.0, 1.0]:
		var p := c + Vector2(side * r * 0.3 + ex, -r * 0.22)
		ci.draw_rect(Rect2(p - Vector2(r * 0.07, r * 0.07), Vector2(r * 0.14, r * 0.14)), eye)
	ci.draw_arc(c + Vector2(ex, r * 0.42), r * 0.22, 0.3, PI - 0.3, 8, dark, maxf(1.0, r * 0.09))
	# the hands going up and down (six... seven...)
	for side: float in [-1.0, 1.0]:
		var bob := sin(time * 7.0 + (0.0 if side < 0.0 else PI)) * r * 0.25
		var h := c + Vector2(side * r * 1.25, r * 0.15 + bob)
		ci.draw_rect(Rect2(h - Vector2(r * 0.18, r * 0.12), Vector2(r * 0.36, r * 0.3)), bone.darkened(0.1))
		ci.draw_rect(Rect2(h - Vector2(r * 0.18, r * 0.12), Vector2(r * 0.36, r * 0.08)), dark)


## Calvin the Comic: a skull in thick comic ink on a POW burst, with halftone
## dots and a speech bubble.
static func _draw_comic(ci: CanvasItem, c: Vector2, r: float, bone: Color, eye: Color, time: float,
		look: float) -> void:
	var ink := Color("111018")
	var burst := Color("ffe14d")
	var spin := time * 0.6
	var pts := PackedVector2Array()
	for i in 14:
		var a := TAU * i / 14.0 + spin
		pts.append(c + Vector2(cos(a), sin(a)) * r * (1.55 if i % 2 == 0 else 1.15))
	ci.draw_colored_polygon(pts, burst)
	ci.draw_polyline(pts + PackedVector2Array([pts[0]]), Color(Color("e63946"), 0.9), maxf(1.0, r * 0.08))
	ci.draw_circle(c, r * 1.1, ink)  # the ink outline
	SkullArt.draw_skull(ci, c, r, bone, eye, look)
	# halftone dots on the cheek
	var back := -1.0 if look > 0.05 else 1.0
	for i in 4:
		var p := c + Vector2(back * r * (0.45 + (i % 2) * 0.2), r * (0.15 + (i / 2) * 0.2))
		ci.draw_rect(Rect2(p, Vector2(r * 0.09, r * 0.09)), Color(Color("5470ff"), 0.6))
	# a little speech bubble with "!"
	var b := c + Vector2(-back * r * 1.25, -r * 1.2 + sin(time * 3.0) * r * 0.06)
	ci.draw_rect(Rect2(b - Vector2(r * 0.32, r * 0.3), Vector2(r * 0.64, r * 0.56)), ink)
	ci.draw_rect(Rect2(b - Vector2(r * 0.26, r * 0.24), Vector2(r * 0.52, r * 0.44)), Color.WHITE)
	ci.draw_colored_polygon(PackedVector2Array([b + Vector2(back * r * 0.05, r * 0.2),
		b + Vector2(back * r * 0.3, r * 0.2), b + Vector2(back * r * 0.45, r * 0.5)]), ink)
	ci.draw_rect(Rect2(b + Vector2(-r * 0.05, -r * 0.17), Vector2(r * 0.1, r * 0.2)), ink)
	ci.draw_rect(Rect2(b + Vector2(-r * 0.05, r * 0.07), Vector2(r * 0.1, r * 0.08)), ink)


## Sam the Ham: a pink ham with a dark rind, a bone sticking out the top and a
## happy face.
static func _draw_ham(ci: CanvasItem, c: Vector2, r: float, eye: Color, time: float, look: float) -> void:
	var rind := Color("a8423a")
	var meat := Color("f29a9a")
	var fat := Color("fff0e6")
	var bone := Color("f4ecd8")
	var dark := Color("3a1410")
	var back := -1.0 if look > 0.05 else 1.0
	var wob := sin(time * 4.0) * r * 0.04
	# the bone (behind the ham)
	var tip := c + Vector2(back * r * 0.75, -r * 1.25 + wob)
	ci.draw_line(c + Vector2(back * r * 0.3, -r * 0.5), tip, bone, maxf(2.0, r * 0.32))
	ci.draw_circle(tip + Vector2(-r * 0.14, -r * 0.04), r * 0.2, bone)
	ci.draw_circle(tip + Vector2(r * 0.14, r * 0.04), r * 0.2, bone)
	# the ham: rind, fat, meat
	ci.draw_circle(c + Vector2(0, r * 0.08), r * 1.05, rind)
	ci.draw_circle(c + Vector2(-back * r * 0.05, r * 0.06), r * 0.9, fat)
	ci.draw_circle(c + Vector2(-back * r * 0.08, r * 0.08), r * 0.78, meat)
	ci.draw_circle(c + Vector2(-r * 0.3, -r * 0.3), r * 0.18, meat.lightened(0.3))
	# criss-cross glaze marks
	for i in 3:
		var x := c.x + (i - 1) * r * 0.42
		ci.draw_line(Vector2(x - r * 0.15, c.y + r * 0.45), Vector2(x + r * 0.15, c.y + r * 0.75), Color(rind, 0.5),
			maxf(1.0, r * 0.06))
	# face
	var ex := look * r * 0.16
	for side: float in [-1.0, 1.0]:
		var p := c + Vector2(side * r * 0.3 + ex, -r * 0.12)
		ci.draw_circle(p, r * 0.14, dark)
		ci.draw_circle(p + Vector2(look * r * 0.04 - r * 0.03, -r * 0.04), r * 0.05, eye)
	ci.draw_arc(c + Vector2(ex, r * 0.12), r * 0.22, 0.25, PI - 0.25, 8, dark, maxf(1.0, r * 0.08))
	for side: float in [-1.0, 1.0]:
		ci.draw_rect(Rect2(c + Vector2(side * r * 0.55 + ex - r * 0.09, r * 0.08), Vector2(r * 0.18, r * 0.08)),
			Color(Color("ff5a7a"), 0.6))


## An oval as a polygon (no outline argument needed), `h` = half sizes.
static func _oval(ci: CanvasItem, c: Vector2, h: Vector2, col: Color, n: int = 14) -> void:
	var pts := PackedVector2Array()
	for i in n:
		var a := TAU * i / n
		pts.append(c + Vector2(cos(a) * h.x, sin(a) * h.y))
	ci.draw_colored_polygon(pts, col)


## Rosie the Golden Retriever: a golden dog seen from the side, tail wagging,
## with a little brown dog riding on her back.
static func _draw_retriever(ci: CanvasItem, c: Vector2, r: float, gold: Color, eye: Color, time: float,
		look: float) -> void:
	var s := 1.0 if look >= 0.0 else -1.0
	var gold_dark := gold.darkened(0.3)
	var gold_light := gold.lightened(0.3)
	var brown := Color("7a4a24")
	var brown_dark := Color("4e2c12")
	var dark := Color("1e120a")
	var trot := sin(time * 12.0)
	# fluffy wagging tail
	var tb := c + Vector2(-s * r * 0.95, r * 0.12)
	var wag := sin(time * 10.0) * 0.5
	var tt := tb + Vector2(-s * r * 0.55 * cos(wag), -r * 0.5 + sin(wag) * r * 0.2)
	ci.draw_line(tb, tt, gold_dark, maxf(2.0, r * 0.26))
	ci.draw_line(tb, tt, gold, maxf(1.0, r * 0.16))
	# legs (back pair behind, darker)
	for i in 4:
		var x := c.x + s * r * (-0.7 + (i % 2) * 1.0) + (r * 0.12 if i >= 2 else 0.0) * s
		var swing := trot * r * 0.12 * (1.0 if (i % 2) == (i / 2) else -1.0)
		var col := gold_dark if i < 2 else gold
		ci.draw_rect(Rect2(x - r * 0.11 + swing, c.y + r * 0.5, r * 0.22, r * 0.52), col)
		ci.draw_rect(Rect2(x - r * 0.13 + swing, c.y + r * 0.92, r * 0.28, r * 0.12), gold_dark)
	# body
	_oval(ci, c + Vector2(-s * r * 0.15, r * 0.35), Vector2(r * 0.98, r * 0.47), gold_dark)
	_oval(ci, c + Vector2(-s * r * 0.15, r * 0.32), Vector2(r * 0.92, r * 0.41), gold)
	_oval(ci, c + Vector2(-s * r * 0.2, r * 0.18), Vector2(r * 0.6, r * 0.14), gold_light, 10)
	# the little brown dog riding on her back
	var bob := absf(trot) * r * 0.06
	var rider := c + Vector2(-s * r * 0.35, -r * 0.08 - bob)
	_oval(ci, rider, Vector2(r * 0.36, r * 0.22), brown_dark, 10)
	_oval(ci, rider + Vector2(0, -r * 0.02), Vector2(r * 0.32, r * 0.18), brown, 10)
	ci.draw_line(rider + Vector2(-s * r * 0.3, -r * 0.05), rider + Vector2(-s * r * 0.5, -r * 0.3 + sin(time * 14.0) * r * 0.08),
		brown, maxf(1.0, r * 0.1))  # its tail wags too
	var rh := rider + Vector2(s * r * 0.3, -r * 0.3)
	ci.draw_circle(rh, r * 0.26, brown_dark)
	ci.draw_circle(rh, r * 0.22, brown)
	_oval(ci, rh + Vector2(s * r * 0.22, r * 0.06), Vector2(r * 0.14, r * 0.09), Color("a8703c"), 8)
	ci.draw_circle(rh + Vector2(s * r * 0.34, r * 0.03), r * 0.05, dark)
	ci.draw_colored_polygon(PackedVector2Array([rh + Vector2(-s * r * 0.05, -r * 0.16), rh + Vector2(-s * r * 0.25, -r * 0.05),
		rh + Vector2(-s * r * 0.18, r * 0.2)]), brown_dark)  # floppy ear
	ci.draw_circle(rh + Vector2(s * r * 0.1, -r * 0.06), r * 0.06, dark)
	# its paws holding on
	ci.draw_rect(Rect2(rider.x + s * r * 0.12 - r * 0.07, rider.y + r * 0.1, r * 0.14, r * 0.14), brown_dark)
	# Rosie's head
	var h := c + Vector2(s * r * 0.72, -r * 0.18)
	ci.draw_circle(h, r * 0.5, gold_dark)
	ci.draw_circle(h, r * 0.45, gold)
	# snout and nose
	_oval(ci, h + Vector2(s * r * 0.42, r * 0.14), Vector2(r * 0.3, r * 0.2), gold_dark, 10)
	_oval(ci, h + Vector2(s * r * 0.4, r * 0.12), Vector2(r * 0.27, r * 0.17), gold_light, 10)
	ci.draw_circle(h + Vector2(s * r * 0.66, r * 0.04), r * 0.1, dark)
	# happy open mouth with a tongue
	ci.draw_colored_polygon(PackedVector2Array([h + Vector2(s * r * 0.22, r * 0.3), h + Vector2(s * r * 0.55, r * 0.3),
		h + Vector2(s * r * 0.35, r * 0.42)]), dark)
	_oval(ci, h + Vector2(s * r * 0.36, r * 0.44 + absf(trot) * r * 0.04), Vector2(r * 0.09, r * 0.13), Color("ff6f8a"), 8)
	# eye and floppy ear
	ci.draw_circle(h + Vector2(s * r * 0.14, -r * 0.12), r * 0.11, dark)
	ci.draw_circle(h + Vector2(s * r * 0.16, -r * 0.16), r * 0.04, eye)
	ci.draw_colored_polygon(PackedVector2Array([h + Vector2(-s * r * 0.05, -r * 0.38), h + Vector2(-s * r * 0.42, -r * 0.15),
		h + Vector2(-s * r * 0.3, r * 0.35 + sin(time * 6.0) * r * 0.04), h + Vector2(-s * r * 0.08, r * 0.15)]), gold_dark)


## Tim the Frog, side on. `pose` = his back legs: -1 crouched (folded up,
## ready to spring), 0 sitting, 1 stretched out straight behind him (a leap).
## The player draws him with the pose from its jump; everything else sits.
static func draw_frog(ci: CanvasItem, c: Vector2, r: float, green: Color, eye: Color, time: float,
		look: float, pose: float) -> void:
	var s := 1.0 if look >= 0.0 else -1.0
	var dark := green.darkened(0.35)
	var light := green.lightened(0.25)
	var belly := Color("e8f5b0")
	var ink := Color("163010")
	var up := clampf(pose, 0.0, 1.0)
	var down := clampf(-pose, 0.0, 1.0)
	# back leg: thigh hip→knee, shin knee→ankle, webbed foot ankle→toe
	var hip := c + Vector2(-s * r * 0.45, r * 0.5)
	var sit_k := Vector2(-0.5, -0.12)
	var sit_a := Vector2(-0.12, 0.48)
	var sit_t := Vector2(0.5, 0.5)
	var knee := sit_k.lerp(Vector2(-0.8, -0.32), down).lerp(Vector2(-0.6, 0.45), up)
	var ankle := sit_a.lerp(Vector2(-0.2, 0.46), down).lerp(Vector2(-1.15, 0.85), up)
	var toe := sit_t.lerp(Vector2(0.4, 0.5), down).lerp(Vector2(-1.6, 1.05), up)
	knee = hip + Vector2(s * knee.x, knee.y) * r
	ankle = hip + Vector2(s * ankle.x, ankle.y) * r
	toe = hip + Vector2(s * toe.x, toe.y) * r
	var lw := maxf(2.0, r * 0.3)
	for leg in [[dark, Vector2(-s * r * 0.15, 0)], [green, Vector2.ZERO]]:
		var col: Color = leg[0]
		var o: Vector2 = leg[1]
		ci.draw_line(hip + o, knee + o, col, lw * 1.15)
		ci.draw_line(knee + o, ankle + o, col, lw)
		var along := (toe - ankle).normalized()
		var side := Vector2(-along.y, along.x) * r * 0.22
		ci.draw_colored_polygon(PackedVector2Array([ankle + o, toe + o + side, toe + o - side]), col.darkened(0.1))
	# body and pale belly
	var squish := 1.0 + down * 0.12 - up * 0.08
	_oval(ci, c + Vector2(0, r * 0.25), Vector2(r * 0.98 * squish, r * 0.72 / squish), dark)
	_oval(ci, c + Vector2(0, r * 0.22), Vector2(r * 0.92 * squish, r * 0.66 / squish), green)
	_oval(ci, c + Vector2(s * r * 0.22, r * 0.48), Vector2(r * 0.55, r * 0.3), belly, 10)
	# spots on his back
	ci.draw_circle(c + Vector2(-s * r * 0.4, r * 0.05), r * 0.13, light)
	ci.draw_circle(c + Vector2(-s * r * 0.1, -r * 0.12), r * 0.09, light)
	# front leg: tucked under when sitting, reaching forward in a leap
	var sh := c + Vector2(s * r * 0.45, r * 0.55)
	var hand := sh + Vector2(s * r * (0.1 + up * 0.5), r * (0.45 - up * 0.35))
	ci.draw_line(sh, hand, dark, lw * 0.8)
	ci.draw_rect(Rect2(hand.x - r * 0.18, hand.y - r * 0.05, r * 0.36, r * 0.12), dark)
	# big eye bumps on top
	var blink := fmod(time, 3.7) < 0.12
	for e in [Vector2(s * r * 0.62, -r * 0.42), Vector2(s * r * 0.12, -r * 0.5)]:
		var p: Vector2 = c + e
		ci.draw_circle(p, r * 0.32, dark)
		ci.draw_circle(p, r * 0.28, green)
		if blink:
			ci.draw_line(p + Vector2(-r * 0.18, 0), p + Vector2(r * 0.18, 0), ink, maxf(1.0, r * 0.08))
		else:
			ci.draw_circle(p, r * 0.2, Color.WHITE)
			ci.draw_circle(p + Vector2(s * r * 0.04, 0), r * 0.13, eye)
			ci.draw_rect(Rect2(p.x + s * r * 0.04 - r * 0.1, p.y - r * 0.04, r * 0.2, r * 0.08), ink)
	# a wide smile across the front of his face
	var m0 := c + Vector2(s * r * 0.92, r * 0.2)
	var m1 := c + Vector2(s * r * 0.62, r * 0.3)
	var m2 := c + Vector2(s * r * 0.36, r * 0.24)
	ci.draw_polyline(PackedVector2Array([m0, m1, m2]), ink, maxf(1.0, r * 0.07))


## Thomas the Train: a little green tank engine seen from the side,
## driving the way he faces, with a cheeky skull on the front of his
## smokebox, a puffing chimney and three red wheels.
static func _draw_tank_engine(ci: CanvasItem, c: Vector2, r: float, body: Color, eye: Color, time: float,
		look: float) -> void:
	var d := -1.0 if look < -0.05 else 1.0  # which way he faces
	var body_dark := body.darkened(0.35)
	var trim := Color("ffd166")
	var red := Color("d63a2f")
	var dark := Color("1a1a22")
	var bone := Color("ece4d0")
	var bob := absf(sin(time * 9.0)) * r * 0.03
	var o := c + Vector2(0, -bob - r * 0.12)
	var p := func(x: float, y: float) -> Vector2: return o + Vector2(d * x * r, y * r)
	var box := func(x0: float, y0: float, x1: float, y1: float, col: Color) -> void:
		var a: Vector2 = p.call(x0, y0)
		var b: Vector2 = p.call(x1, y1)
		ci.draw_rect(Rect2(Vector2(minf(a.x, b.x), minf(a.y, b.y)), (b - a).abs()), col)
	# cab at the back: roof, window, a gold star on the side
	box.call(-1.1, -0.85, -0.25, 0.45, body_dark)
	box.call(-1.04, -0.78, -0.31, 0.42, body)
	box.call(-0.92, -0.62, -0.5, -0.2, Color("bfe9ff"))
	box.call(-1.2, -1.02, -0.18, -0.8, dark)
	var st: Vector2 = p.call(-0.7, 0.12)
	var star := PackedVector2Array()
	for i in 10:
		var a := -PI * 0.5 + i * PI / 5.0
		star.append(st + Vector2(cos(a), sin(a)) * r * (0.2 if i % 2 == 0 else 0.09))
	ci.draw_colored_polygon(star, trim)
	# the tank, with gold bands
	box.call(-0.28, -0.42, 0.55, 0.42, body_dark)
	box.call(-0.26, -0.38, 0.55, 0.4, body)
	box.call(-0.26, -0.38, 0.55, -0.26, body.lightened(0.25))
	for x in [0.0, 0.3]:
		box.call(x, -0.38, x + 0.08, 0.4, trim)
	# chimney, puffing smoke
	box.call(0.22, -0.95, 0.42, -0.4, dark)
	box.call(0.16, -1.05, 0.48, -0.92, dark)
	for i in 3:
		var k := fmod(time * 1.4 + i / 3.0, 1.0)
		ci.draw_circle(p.call(0.32 - k * 0.6, -1.15 - k * 0.6), r * (0.12 + k * 0.16), Color(1, 1, 1, 0.5 * (1.0 - k)))
	# footplate, buffer beam and buffers
	box.call(-1.15, 0.42, 1.15, 0.56, red)
	box.call(1.12, 0.36, 1.24, 0.5, dark)
	# wheels (spokes turn as he chugs)
	for x in [-0.72, 0.0, 0.72]:
		var wc: Vector2 = p.call(x, 0.78)
		ci.draw_circle(wc, r * 0.29, dark)
		ci.draw_circle(wc, r * 0.2, red)
		ci.draw_circle(wc, r * 0.07, trim)
		var sp := Vector2(cos(time * 8.0 * d), sin(time * 8.0 * d)) * r * 0.2
		ci.draw_line(wc - sp, wc + sp, dark, maxf(1.0, r * 0.05))
	ci.draw_line(p.call(-0.72, 0.7), p.call(0.72, 0.7), Color("b8b8c8"), maxf(1.0, r * 0.08))
	# smokebox at the front, and his face: a little skull
	var face: Vector2 = p.call(0.82, -0.02)
	ci.draw_circle(face, r * 0.52, Color("3a3a46"))
	ci.draw_circle(face, r * 0.44, bone)
	for side: float in [-1.0, 1.0]:
		var e := face + Vector2(side * r * 0.17 + d * r * 0.05, -r * 0.06)
		ci.draw_circle(e, r * 0.12, dark)
		ci.draw_circle(e + Vector2(d * r * 0.03, 0), r * 0.05, eye)
	ci.draw_arc(face + Vector2(d * r * 0.04, r * 0.12), r * 0.18, 0.3, PI - 0.3, 8, dark, maxf(1.0, r * 0.07))


## Jhon the Sniper Guy: a skull with camo face paint and a camo boonie hat.
## `slung` = his sniper rifle is on his back (the player draws it in his
## hands while he aims and reloads).
static func draw_sniper(ci: CanvasItem, c: Vector2, r: float, bone: Color, eye: Color, look: float,
		slung: bool) -> void:
	var d := -1.0 if look < -0.05 else 1.0
	if slung:
		# barrel up over the shoulder behind him, stock down by his jaw
		var ang := atan2(-1.0, -d * 0.6)
		var grip := c + Vector2(d * r * 0.5, r * 0.9)
		draw_rifle(ci, Transform2D(ang, Vector2(1.0, -d) * (r / 12.5) * 0.95, 0.0, grip), 0.0, 1.0)
	SkullArt.draw_skull(ci, c, r, bone, eye, look)
	# face paint: a green and a dark stripe across each cheek
	var ex := look * r * 0.14
	for side: float in [-1.0, 1.0]:
		var x := c.x + side * r * 0.42 + ex
		ci.draw_rect(Rect2(x - r * 0.3, c.y + r * 0.36, r * 0.6, r * 0.1), Color("4f6b2a"))
		ci.draw_rect(Rect2(x - r * 0.26, c.y + r * 0.5, r * 0.52, r * 0.08), Color("2a2a1e"))
	# boonie hat: a floppy brim and a camo crown
	var green := Color("5a7034")
	var top := c + Vector2(0, -r * 0.62)
	ci.draw_colored_polygon(PackedVector2Array([top + Vector2(-r * 1.35, r * 0.2), top + Vector2(-r * 1.1, -r * 0.08),
		top + Vector2(r * 1.1, -r * 0.08), top + Vector2(r * 1.35, r * 0.2), top + Vector2(r * 0.9, r * 0.26),
		top + Vector2(-r * 0.9, r * 0.26)]), green.darkened(0.3))
	ci.draw_colored_polygon(PackedVector2Array([top + Vector2(-r * 0.86, 0), top + Vector2(-r * 0.74, -r * 0.62),
		top + Vector2(-r * 0.3, -r * 0.8), top + Vector2(r * 0.3, -r * 0.8), top + Vector2(r * 0.74, -r * 0.62),
		top + Vector2(r * 0.86, 0)]), green)
	# camo blotches
	var blots := [[Vector2(-0.5, -0.45), Color("7a5c34")], [Vector2(0.15, -0.6), Color("2f3d1c")],
		[Vector2(0.5, -0.25), Color("7a5c34")], [Vector2(-0.15, -0.2), Color("b0a070")],
		[Vector2(0.55, -0.6), Color("b0a070")], [Vector2(-0.65, -0.12), Color("2f3d1c")]]
	for b in blots:
		var q: Vector2 = top + (b[0] as Vector2) * r
		ci.draw_colored_polygon(PackedVector2Array([q + Vector2(-0.16, -0.06) * r, q + Vector2(0.02, -0.13) * r,
			q + Vector2(0.17, -0.02) * r, q + Vector2(0.05, 0.1) * r, q + Vector2(-0.12, 0.08) * r]), b[1])
	ci.draw_rect(Rect2(top + Vector2(-r * 0.86, -r * 0.1), Vector2(r * 1.72, r * 0.1)), Color("3a2a1a"))  # band


## Jhon's sniper rifle, pointing along +x from its grip (0, 0), about 50 px
## long, mapped through `xf`. `bolt` 0 = closed, 1 = pulled back (reloading).
static func draw_rifle(ci: CanvasItem, xf: Transform2D, bolt: float, a: float) -> void:
	var poly := func(pts: Array, col: Color) -> void:
		var out := PackedVector2Array()
		for q in pts:
			out.append(xf * (q as Vector2))
		ci.draw_colored_polygon(out, Color(col, col.a * a))
	var box := func(x: float, y: float, w: float, h: float, col: Color) -> void:
		poly.call([Vector2(x, y), Vector2(x + w, y), Vector2(x + w, y + h), Vector2(x, y + h)], col)
	# stock (camo)
	poly.call([Vector2(-16, -2), Vector2(-3, -3), Vector2(-3, 3), Vector2(-15, 5), Vector2(-17, 4)], Color("6b5a3a"))
	box.call(-12, -1, 3, 2, Color("4f6b2a"))
	box.call(-8, 0, 3, 2, Color("2f3d1c"))
	# grip and magazine
	poly.call([Vector2(1, 2), Vector2(5, 2), Vector2(3, 8), Vector2(-1, 8)], Color("4a3c28"))
	box.call(7, 2, 4, 4, Color("23251e"))
	# body and long barrel with a muzzle brake
	box.call(-3, -3, 17, 5, Color("2e3128"))
	box.call(13, -2, 21, 2.5, Color("1e2018"))
	box.call(33, -2.8, 4, 4, Color("2e3128"))
	# scope
	box.call(3, -5, 1.5, 2, Color("1a1c16"))
	box.call(10, -5, 1.5, 2, Color("1a1c16"))
	box.call(1, -8.5, 13, 3.5, Color("1a1c16"))
	box.call(0, -9, 2, 4.5, Color("2e3128"))
	box.call(13, -9, 2, 4.5, Color("2e3128"))
	box.call(14.2, -8.3, 0.8, 3, Color("6ad8ff"))
	# bolt handle (slides back while reloading)
	var bx := 9.0 - bolt * 7.0
	box.call(bx, -4, 3, 1.6, Color("8a8e80"))
	poly.call([Vector2(bx + 1, -3), Vector2(bx + 2.4, -3), Vector2(bx + 3, 3), Vector2(bx + 1.6, 3)], Color("8a8e80"))
	box.call(bx + 1.2, 2.6, 2.6, 2.2, Color("5a5e52"))


## Noah the Beaver, side on: a round brown beaver with two big front teeth,
## a flat criss-crossed tail and little paws. `chomp` (0 … 1) opens his mouth
## wide (the player passes it while he gnaws).
static func draw_beaver(ci: CanvasItem, c: Vector2, r: float, fur: Color, eye: Color, time: float,
		look: float, chomp: float) -> void:
	var s := 1.0 if look >= 0.0 else -1.0
	var dark := fur.darkened(0.35)
	var light := fur.lightened(0.22)
	var tail_col := Color("4a3424")
	var ink := Color("1e120a")
	# flat paddle tail behind him, with a criss-cross pattern
	var tb := c + Vector2(-s * r * 0.75, r * 0.62)
	var flap := sin(time * 3.0) * r * 0.05
	var tail := PackedVector2Array([tb + Vector2(0, -r * 0.14), tb + Vector2(-s * r * 0.5, -r * 0.24 + flap),
		tb + Vector2(-s * r * 0.95, -r * 0.18 + flap), tb + Vector2(-s * r * 1.05, r * 0.08 + flap),
		tb + Vector2(-s * r * 0.55, r * 0.2 + flap), tb + Vector2(0, r * 0.16)])
	ci.draw_colored_polygon(tail, tail_col)
	for i in 3:
		var x := -s * r * (0.3 + i * 0.25)
		ci.draw_line(tb + Vector2(x - s * r * 0.08, -r * 0.16 + flap), tb + Vector2(x + s * r * 0.08, r * 0.14 + flap),
			tail_col.lightened(0.2), maxf(1.0, r * 0.05))
	# feet
	for x in [-0.4, 0.3]:
		ci.draw_rect(Rect2(c.x + s * r * x - r * 0.2, c.y + r * 0.84, r * 0.4, r * 0.16), dark)
	# round body and pale tummy
	_oval(ci, c + Vector2(0, r * 0.2), Vector2(r * 0.95, r * 0.82), dark)
	_oval(ci, c + Vector2(0, r * 0.17), Vector2(r * 0.89, r * 0.76), fur)
	_oval(ci, c + Vector2(s * r * 0.2, r * 0.42), Vector2(r * 0.48, r * 0.42), light, 12)
	# ears
	for x in [-0.45, 0.25]:
		var e := c + Vector2(s * r * x, -r * 0.55)
		ci.draw_circle(e, r * 0.2, dark)
		ci.draw_circle(e, r * 0.11, Color("c88a6a"))
	# snout, nose and whiskers
	var sn := c + Vector2(s * r * 0.62, r * 0.05)
	_oval(ci, sn, Vector2(r * 0.4, r * 0.3), light, 12)
	ci.draw_circle(sn + Vector2(s * r * 0.3, -r * 0.13), r * 0.12, ink)
	for k in [-1.0, 1.0]:
		ci.draw_line(sn + Vector2(s * r * 0.15, r * 0.02), sn + Vector2(s * r * 0.6, r * (0.02 + 0.12 * k)),
			Color(ink, 0.6), maxf(1.0, r * 0.04))
	# mouth: two big front teeth (they part when he chomps)
	var open := clampf(chomp, 0.0, 1.0) * r * 0.22
	var mx := sn.x + s * r * 0.2
	var my := sn.y + r * 0.22
	if open > 0.5:
		ci.draw_rect(Rect2(mx - r * 0.2, my - open * 0.5, r * 0.4, open + r * 0.06), ink)
	for k in 2:
		var tx := mx - r * 0.16 + k * r * 0.17
		ci.draw_rect(Rect2(tx, my + open * 0.5, r * 0.15, r * 0.3), Color("fff4d8"))
		ci.draw_rect(Rect2(tx, my + open * 0.5 + r * 0.24, r * 0.15, r * 0.06), Color("d8c49a"))
	# eye (with the skin's eye colour as a twinkle) and a little brow
	var blink := fmod(time + 1.3, 4.1) < 0.12
	var ep := c + Vector2(s * r * 0.3, -r * 0.24)
	if blink:
		ci.draw_line(ep + Vector2(-r * 0.12, 0), ep + Vector2(r * 0.12, 0), ink, maxf(1.0, r * 0.07))
	else:
		ci.draw_circle(ep, r * 0.14, ink)
		ci.draw_circle(ep + Vector2(s * r * 0.04, -r * 0.05), r * 0.06, eye)
	# front paws, held up by his chest
	ci.draw_circle(c + Vector2(s * r * 0.42, r * 0.55), r * 0.13, dark)


## Chance the Dice: a big white die (showing 6) with a skull's glowing eyes in
## its middle row, a cheeky grin and a little hop as it bounces along.
static func draw_dice(ci: CanvasItem, c: Vector2, r: float, bone: Color, eye: Color, time: float,
		look: float) -> void:
	var tilt := sin(time * 2.2) * 0.06 + look * 0.05
	var h := r * 0.98
	var xf := Transform2D(tilt, c + Vector2(0, r * 0.05))
	# the die itself, with the four corner pips
	Abilities.draw_die(ci, c + Vector2(0, r * 0.05), h, 4, bone, Color("e63946"), tilt)
	# the middle row is two eyes (black sockets, glowing in the skin's eye colour)
	var ex := look * h * 0.1
	for side in [-1.0, 1.0]:
		var p := xf * Vector2(side * h * 0.5 + ex, -h * 0.05)
		ci.draw_circle(p, h * 0.22, Color("1a1020"))
		ci.draw_circle(p + Vector2(ex * 0.3, 0), h * 0.11, eye)
	# grin
	var m := PackedVector2Array()
	for i in 7:
		var t := float(i) / 6.0
		m.append(xf * Vector2(lerpf(-h * 0.3, h * 0.3, t) + ex, h * 0.32 + sin(t * PI) * h * 0.12))
	ci.draw_polyline(m, Color("1a1020"), maxf(1.0, r * 0.08))
