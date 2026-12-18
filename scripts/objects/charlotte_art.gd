extends RefCounted
## Drawing code for Charlotte the Music Goddess ("Char", level 100's boss, elias's
## design): big black hair like a visor with her eyes on it, headphones with
## green notes, orange hair down both sides, a headset mic with a green tip,
## a green collar, white clothes, green-and-black striped cuffs and big black
## gloves. Everything is drawn facing right with her feet at `c`.
##
## Also her props: microphones, CDs, glowsticks, the subwoofer, the disco
## ball and the DJ faders that come out of the floor.

const OUTLINE := Color("141018")
const HAIR := Color("1b1620")
const HAIR_SHINE := Color("3a3044")
const ORANGE := Color("ff7a1f")
const ORANGE_DARK := Color("c94f0a")
const SKIN := Color("f5f1ea")
const CLOTH := Color("f4f4f6")
const CLOTH_SHADE := Color("cfd0da")
const GREEN := Color("2fd35b")
const GREEN_DARK := Color("138a35")
const PHONES := Color("8a8f99")
const PHONES_DARK := Color("4b4f58")
const EYE_HAPPY := Color("d9f24a")
const EYE_ANGRY := Color("ff3b3b")
const GLOVE := Color("17141c")
const NEON := [Color("ff4fd8"), Color("39e6ff"), Color("d9f24a"), Color("2fd35b"), Color("ff9f1c")]

const HEIGHT := 112.0  # feet to the top of the headphones


## Charlotte. `pose`: "arm_f"/"arm_b" (front/back arm angle, 0 = hanging down,
## PI/2 = pointing forward, PI = straight up), "held" (what the front hand
## holds: "", "mic", "cd2", "glow", "point", "flame_mic"), "mouth" (0-1 open),
## "eyes" ("happy", "angry", "tired", "closed"), "bob" (px). Callers flip her
## with draw_set_transform (she never sets one herself).
static func draw_charlotte(ci: CanvasItem, c: Vector2, t: float, pose: Dictionary = {}, tint: Color = Color.WHITE) -> void:
	var arm_f: float = pose.get("arm_f", 0.25)
	var arm_b: float = pose.get("arm_b", 0.2)
	var held: String = pose.get("held", "")
	var mouth: float = pose.get("mouth", 0.0)
	var eyes: String = pose.get("eyes", "happy")
	var bob: float = pose.get("bob", sin(t * 5.0) * 1.5)
	var k := func(col: Color) -> Color: return col * tint

	var o := c + Vector2(0, bob)
	# back hair (orange locks behind the shoulders)
	_lock(ci, o + Vector2(-17, -92), 26.0, -1.0, t, k)
	# back arm
	_arm(ci, o + Vector2(-11, -66), arm_b, "", t, k, true)
	# legs: wide white trousers and boots
	var lp := PackedVector2Array([o + Vector2(-15, -46), o + Vector2(15, -46), c + Vector2(16, -9), c + Vector2(-16, -9)])
	ci.draw_colored_polygon(lp, k.call(CLOTH))
	ci.draw_polyline(_closed(lp), k.call(OUTLINE), 2.0)
	ci.draw_line(o + Vector2(0, -30), c + Vector2(0, -9), k.call(OUTLINE), 2.0)
	ci.draw_rect(Rect2(c + Vector2(-14, -34 + bob * 0.5), Vector2(8, 3)), k.call(CLOTH_SHADE))
	for sx in [-9.0, 9.0]:
		var b := Rect2(c + Vector2(sx - 8, -10), Vector2(16, 10))
		ci.draw_rect(b, k.call(CLOTH))
		ci.draw_rect(b, k.call(OUTLINE), false, 2.0)
		ci.draw_rect(Rect2(c + Vector2(sx - 8, -3), Vector2(16, 3)), k.call(GREEN_DARK))
	# body
	var bp := PackedVector2Array([o + Vector2(-14, -70), o + Vector2(14, -70), o + Vector2(16, -45), o + Vector2(-16, -45)])
	ci.draw_colored_polygon(bp, k.call(CLOTH))
	ci.draw_polyline(_closed(bp), k.call(OUTLINE), 2.0)
	ci.draw_rect(Rect2(o + Vector2(-16, -49), Vector2(32, 4)), k.call(GREEN))  # neon belt
	# a little speaker on her shirt
	ci.draw_circle(o + Vector2(2, -58), 6.0, k.call(OUTLINE))
	ci.draw_circle(o + Vector2(2, -58), 4.0, k.call(PHONES_DARK))
	ci.draw_circle(o + Vector2(2, -58), 1.8 + 0.6 * sin(t * 12.0), k.call(GREEN))
	# collar
	ci.draw_rect(Rect2(o + Vector2(-9, -74), Vector2(18, 5)), k.call(GREEN))
	ci.draw_rect(Rect2(o + Vector2(-9, -74), Vector2(18, 5)), k.call(OUTLINE), false, 1.5)
	# head
	var h := o + Vector2(0, -90)
	ci.draw_circle(h + Vector2(0, 4), 15.0, k.call(OUTLINE))
	ci.draw_circle(h + Vector2(0, 4), 13.5, k.call(SKIN))
	# the big black hair dome, worn like a visor
	var dome := PackedVector2Array()
	for i in 13:
		var a := PI + PI * i / 12.0
		dome.append(h + Vector2(cos(a) * 19.0, sin(a) * 18.0 - 1.0))
	dome.append(h + Vector2(17, 6))
	dome.append(h + Vector2(-17, 6))
	ci.draw_colored_polygon(dome, k.call(HAIR))
	ci.draw_polyline(_closed(dome), k.call(OUTLINE), 2.0)
	ci.draw_line(h + Vector2(-10, -14), h + Vector2(2, -17), k.call(HAIR_SHINE), 2.0)
	# eyes on the visor
	_eyes(ci, h + Vector2(1, -3), eyes, t, k)
	# front orange lock
	_lock(ci, o + Vector2(15, -92), 24.0, 1.0, t, k)
	# headphones: the band and the cups with green notes
	ci.draw_arc(h + Vector2(0, -1), 21.0, PI * 1.08, PI * 1.92, 14, k.call(OUTLINE), 6.0)
	ci.draw_arc(h + Vector2(0, -1), 21.0, PI * 1.08, PI * 1.92, 14, k.call(PHONES), 3.0)
	for side in [-1.0, 1.0]:
		var cup := h + Vector2(side * 18.0, 1)
		ci.draw_circle(cup, 8.0, k.call(OUTLINE))
		ci.draw_circle(cup, 6.5, k.call(PHONES))
		ci.draw_circle(cup, 4.0, k.call(PHONES_DARK))
		_note(ci, cup + Vector2(-1, 1), 0.55, k.call(GREEN))
	# headset mic from the near cup to her mouth, with a green tip
	var tip := h + Vector2(12, 13)
	ci.draw_polyline(PackedVector2Array([h + Vector2(18, 6), h + Vector2(17, 12), tip]), k.call(OUTLINE), 2.0)
	ci.draw_circle(tip, 3.0, k.call(OUTLINE))
	ci.draw_circle(tip, 2.0, k.call(GREEN))
	# mouth
	var m := h + Vector2(5, 12)
	if mouth > 0.15:
		ci.draw_circle(m, 2.0 + 3.0 * mouth, k.call(OUTLINE))
		ci.draw_circle(m + Vector2(0, 1), 1.0 + 1.6 * mouth, k.call(Color("c93a4a")))
	elif eyes == "tired":
		ci.draw_arc(m + Vector2(0, 3), 3.0, PI * 1.15, PI * 1.85, 6, k.call(OUTLINE), 1.5)
	else:
		ci.draw_arc(m + Vector2(0, -2), 3.5, PI * 0.15, PI * 0.85, 6, k.call(OUTLINE), 1.5)
	# front arm (with whatever she holds)
	_arm(ci, o + Vector2(11, -66), arm_f, held, t, k, false)


static func _closed(p: PackedVector2Array) -> PackedVector2Array:
	var q := p.duplicate()
	q.append(p[0])
	return q


## An orange lock of hair hanging from `top`, `len` long, curling outwards.
static func _lock(ci: CanvasItem, top: Vector2, length: float, side: float, t: float, k: Callable) -> void:
	var sway := sin(t * 3.0 + side) * 1.5
	var pts := PackedVector2Array([
		top + Vector2(-5, 0), top + Vector2(5, 0),
		top + Vector2(6 + side * 2.0 + sway, length * 0.6),
		top + Vector2(3 + side * 5.0 + sway, length),
		top + Vector2(-4 + side * 3.0 + sway, length - 2.0),
		top + Vector2(-6 + sway * 0.5, length * 0.5)])
	ci.draw_colored_polygon(pts, k.call(ORANGE))
	ci.draw_polyline(_closed(pts), k.call(OUTLINE), 2.0)
	ci.draw_line(top + Vector2(0, 4), top + Vector2(side * 2.0 + sway, length - 5.0), k.call(ORANGE_DARK), 2.0)


static func _eyes(ci: CanvasItem, c: Vector2, eyes: String, t: float, k: Callable) -> void:
	match eyes:
		"angry":
			for sx in [-6.0, 6.0]:
				var e := c + Vector2(sx, 0)
				var tri := PackedVector2Array([e + Vector2(-4, -4 if sx < 0 else -1), e + Vector2(4, -1 if sx < 0 else -4), e + Vector2(3, 4), e + Vector2(-3, 4)])
				ci.draw_colored_polygon(tri, k.call(EYE_ANGRY))
				ci.draw_rect(Rect2(e + Vector2(-1, 0), Vector2(2, 3)), k.call(Color("5a0c0c")))
		"tired":
			for sx in [-6.0, 6.0]:
				var e := c + Vector2(sx, 1)
				ci.draw_line(e + Vector2(-4, 0), e + Vector2(4, 0), k.call(EYE_HAPPY.darkened(0.3)), 2.0)
				ci.draw_line(e + Vector2(-3, 2), e + Vector2(3, 2), k.call(EYE_HAPPY.darkened(0.5)), 1.0)
		"closed":
			for sx in [-6.0, 6.0]:
				ci.draw_line(c + Vector2(sx - 4, 1), c + Vector2(sx + 4, 1), k.call(EYE_HAPPY), 2.0)
		_:
			# happy: little "^" eyes like the drawing
			for sx in [-6.0, 6.0]:
				var e := c + Vector2(sx, 2)
				ci.draw_polyline(PackedVector2Array([e + Vector2(-4, 2), e + Vector2(0, -3), e + Vector2(4, 2)]), k.call(EYE_HAPPY), 2.5)


## An arm from the shoulder `s` at angle `a` (0 = down, PI/2 = forward), white
## sleeve, striped cuff, black glove, and what the hand holds.
static func _arm(ci: CanvasItem, s: Vector2, a: float, held: String, t: float, k: Callable, back: bool) -> void:
	var d := Vector2(sin(a), cos(a))
	var elbow := s + d * 12.0
	var hand := s + d * 24.0
	var col: Color = CLOTH_SHADE if back else CLOTH
	ci.draw_line(s, elbow, k.call(OUTLINE), 9.0)
	ci.draw_line(s, elbow, k.call(col), 6.0)
	ci.draw_line(elbow, hand, k.call(OUTLINE), 8.0)
	ci.draw_line(elbow, hand - d * 2.0, k.call(GREEN), 5.0)
	ci.draw_line(elbow + d * 4.0, elbow + d * 7.0, k.call(GLOVE), 5.0)
	match held:
		"cd2":
			draw_cd(ci, hand + Vector2(4, -4), t * 6.0, 1.0)
			draw_cd(ci, hand + Vector2(-4, 4), -t * 6.0, 1.0)
		"glow":
			for i in 3:
				draw_glowstick(ci, hand + Vector2(2, -6), -0.6 + i * 0.4, NEON[i], 0.8)
		"sub":
			pass
	# the glove (a fist, or a pointing finger)
	ci.draw_circle(hand, 7.0, k.call(OUTLINE))
	ci.draw_circle(hand, 5.5, k.call(GLOVE))
	if held == "mic" or held == "flame_mic":
		# the mic's head sticks out past her fist, the handle in her hand
		draw_mic(ci, hand + d * 12.0, (-d).angle(), 1.0 if held == "mic" else 1.2, held == "flame_mic", t)
	if held == "point":
		var f := hand + d * 11.0
		ci.draw_line(hand, f, k.call(OUTLINE), 5.0)
		ci.draw_line(hand, f, k.call(GLOVE), 3.0)
		ci.draw_circle(f, 2.5 + 1.5 * absf(sin(t * 20.0)), k.call(Color("ff4fd8")))


## A little music note (for the headphones and the sound waves).
static func _note(ci: CanvasItem, c: Vector2, s: float, col: Color) -> void:
	ci.draw_circle(c + Vector2(-2, 3) * s, 2.6 * s, col)
	ci.draw_line(c + Vector2(0, 3) * s, c + Vector2(0, -6) * s, col, maxf(1.0, 1.6 * s))
	ci.draw_line(c + Vector2(0, -6) * s, c + Vector2(4, -4) * s, col, maxf(1.0, 1.6 * s))


static func draw_note(ci: CanvasItem, c: Vector2, s: float, col: Color) -> void:
	_note(ci, c, s, col)


## A microphone: the handle points along angle `a` from the head at `c`.
static func draw_mic(ci: CanvasItem, c: Vector2, a: float, s: float, flaming: bool, t: float) -> void:
	var d := Vector2.from_angle(a)
	var end := c + d * 16.0 * s
	if flaming:
		for i in 5:
			var ft := fmod(t * 3.0 + i * 0.2, 1.0)
			var fc := c - d * (4.0 + ft * 18.0) * s + Vector2(sin(t * 17.0 + i) * 3.0, -ft * 10.0) * s
			ci.draw_circle(fc, (7.0 - ft * 5.0) * s, Color(1.0, 0.5 + 0.4 * (1.0 - ft), 0.1, 0.85 - ft * 0.6))
	ci.draw_line(c, end, OUTLINE, 6.0 * s)
	ci.draw_line(c, end, Color("2b2733"), 3.5 * s)
	ci.draw_line(c + d * 9.0 * s, c + d * 11.0 * s, GREEN, 3.5 * s)
	ci.draw_circle(c, 6.5 * s, OUTLINE)
	ci.draw_circle(c, 5.0 * s, Color("ff9f1c") if flaming else Color("b8bcc6"))
	ci.draw_line(c + Vector2(-3, -2) * s, c + Vector2(3, -2) * s, Color("6b6f78"), 1.0)
	ci.draw_line(c + Vector2(-3, 1) * s, c + Vector2(3, 1) * s, Color("6b6f78"), 1.0)


static func draw_cd(ci: CanvasItem, c: Vector2, spin: float, s: float) -> void:
	ci.draw_circle(c, 11.0 * s, OUTLINE)
	ci.draw_circle(c, 9.5 * s, Color("d9dde6"))
	# rainbow shine that turns with it
	for i in 3:
		var a := spin + i * TAU / 3.0
		ci.draw_arc(c, 6.5 * s, a, a + 0.9, 5, NEON[i], 2.5 * s)
	ci.draw_circle(c, 2.6 * s, OUTLINE)
	ci.draw_circle(c, 1.4 * s, Color("2b2733"))


static func draw_glowstick(ci: CanvasItem, c: Vector2, a: float, col: Color, s: float) -> void:
	var d := Vector2.from_angle(a) * 9.0 * s
	ci.draw_line(c - d, c + d, Color(col, 0.35), 9.0 * s)
	ci.draw_line(c - d, c + d, OUTLINE, 5.0 * s)
	ci.draw_line(c - d * 0.9, c + d * 0.9, col.lightened(0.3), 3.0 * s)
	ci.draw_circle(c - d, 2.0 * s, OUTLINE)


## The giant subwoofer: a black box with a big cone, `c` its centre.
static func draw_subwoofer(ci: CanvasItem, c: Vector2, size: float, pump: float, t: float) -> void:
	var r := Rect2(c - Vector2(size, size) * 0.5, Vector2(size, size))
	ci.draw_rect(r, OUTLINE)
	ci.draw_rect(r.grow(-3), Color("2a2633"))
	ci.draw_rect(Rect2(r.position + Vector2(3, 3), Vector2(size - 6, 4)), Color("3e3a4a"))
	var cone := size * 0.36 * (1.0 + 0.08 * pump)
	ci.draw_circle(c + Vector2(0, 2), cone + 3.0, Color("111015"))
	ci.draw_circle(c + Vector2(0, 2), cone, Color("4b4f58"))
	ci.draw_circle(c + Vector2(0, 2), cone * 0.6, Color("2b2733"))
	ci.draw_circle(c + Vector2(0, 2), cone * 0.25, GREEN if int(t * 8.0) % 2 == 0 else GREEN_DARK)
	for sx in [-1.0, 1.0]:
		for sy in [-1.0, 1.0]:
			ci.draw_circle(c + Vector2(sx, sy) * size * 0.4, 2.0, Color("8a8f99"))


static func draw_disco_ball(ci: CanvasItem, c: Vector2, r: float, t: float) -> void:
	ci.draw_line(c + Vector2(0, -r), c + Vector2(0, -r - 600.0), Color("8a8f99"), 2.0)
	ci.draw_circle(c, r + 2.0, OUTLINE)
	ci.draw_circle(c, r, Color("b8bcc6"))
	# little mirror squares that twinkle as it turns
	var rows := 5
	for j in rows:
		var y := -r + (j + 0.5) * 2.0 * r / rows
		var w := sqrt(maxf(0.0, r * r - y * y))
		var n := maxi(2, int(w / 4.0))
		for i in n:
			var u := fmod(i / float(n) + t * 0.25, 1.0)
			var x := (u * 2.0 - 1.0) * w
			var lit := 0.5 + 0.5 * sin(t * 6.0 + i * 1.7 + j * 2.3)
			var col: Color = NEON[(i + j) % NEON.size()].lerp(Color.WHITE, 0.4 + 0.5 * lit)
			ci.draw_rect(Rect2(c + Vector2(x - 2, y - 2), Vector2(4, 4)), col)


## A DJ fader coming up out of the floor: a slot with a knob, `h` px tall
## (0-1 of the way up = `up`), `c` = the floor point at its middle.
static func draw_fader(ci: CanvasItem, c: Vector2, h: float, up: float, t: float) -> void:
	var top := c + Vector2(0, -h * up)
	ci.draw_rect(Rect2(top.x - 9, top.y, 18, h * up), OUTLINE)
	ci.draw_rect(Rect2(top.x - 6, top.y + 3, 12, h * up - 3), Color("2a2633"))
	ci.draw_rect(Rect2(top.x - 1.5, top.y + 8, 3, maxf(0.0, h * up - 12)), Color("111015"))
	# level lights up the side
	var n := int(h * up / 10.0)
	for i in n:
		var col: Color = GREEN if i < n * 0.6 else (Color("ffd23f") if i < n * 0.85 else EYE_ANGRY)
		ci.draw_rect(Rect2(top.x + 7, c.y - 8 - i * 10, 3, 6), col)
		ci.draw_rect(Rect2(top.x - 10, c.y - 8 - i * 10, 3, 6), col)
	# the knob on top (spiky so it looks dangerous)
	var kc := top + Vector2(0, 4)
	ci.draw_rect(Rect2(kc.x - 13, kc.y - 6, 26, 12), OUTLINE)
	ci.draw_rect(Rect2(kc.x - 11, kc.y - 4, 22, 8), Color("ff4fd8"))
	ci.draw_rect(Rect2(kc.x - 11, kc.y - 1, 22, 2), Color.WHITE)
	ci.draw_colored_polygon(PackedVector2Array([kc + Vector2(-8, -6), kc + Vector2(0, -16), kc + Vector2(8, -6)]), Color("d9dde6"))


## The website / editor picture: Charlotte singing into her mic.
static func draw_portrait(ci: CanvasItem, c: Vector2, t: float, frenzy: bool = false) -> void:
	draw_charlotte(ci, c, t, {"arm_f": 2.3, "arm_b": 0.5, "held": "mic", "mouth": 0.7,
		"eyes": "angry" if frenzy else "happy", "bob": 0.0})
