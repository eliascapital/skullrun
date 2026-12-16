extends RefCounted
## Pictures of the Phantom Rider (phantom_rider.gd): his black ghost horse with
## a burning red mane, and the red rider with his glowing green lightsaber.
## Everything faces right; flip with draw_set_transform for left.

const SABER := Color("5cff6a")
const SABER_CORE := Color("eaffea")
const HORSE := Color("24102c")
const HORSE_RIM := Color("ff3b3b")
const FLAME := Color("ff4a2a")
const FLAME_TIP := Color("ffb347")
const ARMOUR := Color("c41e2e")
const ARMOUR_DARK := Color("6e0c18")
const CAPE := Color("8a0f1f")
const SABER_LEN := 62.0


static func _ellipse(c: Vector2, rx: float, ry: float, n: int = 16) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for k in n:
		var a := TAU * k / n
		pts.append(c + Vector2(cos(a) * rx, sin(a) * ry))
	return pts


static func _grow(pts: PackedVector2Array, c: Vector2, by: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for p in pts:
		out.append(c + (p - c) * by)
	return out


## The horse, hooves on y = c.y. `gait` turns the legs; `tucked` = flying
## (legs folded under, for the high ghost steeds).
static func draw_horse(ci: CanvasItem, c: Vector2, gait: float, tint: Color = Color.WHITE, tucked: bool = false,
		rear: float = 0.0) -> void:
	var body_c := c + Vector2(0, -40)
	# legs first (behind the body)
	var hips := [Vector2(-26, -34), Vector2(-20, -34), Vector2(20, -34), Vector2(26, -34)]
	for i in 4:
		var top: Vector2 = c + hips[i]
		var swing := sin(gait * TAU + (0.0 if i % 2 == 0 else PI) + (0.0 if i < 2 else 1.4)) * 0.55
		if tucked:
			swing = 1.1 if i >= 2 else -1.1
		if rear > 0.0 and i >= 2:
			swing = -0.9 * rear
		var knee := top + Vector2.from_angle(PI * 0.5 + swing) * 16.0
		var hoof := knee + Vector2.from_angle(PI * 0.5 + swing * (0.4 if not tucked else 2.0)) * 16.0
		ci.draw_line(top, knee, tint * HORSE, 6.0)
		ci.draw_line(knee, hoof, tint * HORSE, 5.0)
		ci.draw_rect(Rect2(hoof + Vector2(-3, -2), Vector2(6, 4)), tint * HORSE_RIM)
	# tail: a burning plume
	var tail := PackedVector2Array([body_c + Vector2(-32, -8), body_c + Vector2(-52, -14 + sin(gait * 9.0) * 4.0),
		body_c + Vector2(-60, 2 + sin(gait * 7.0) * 5.0), body_c + Vector2(-48, 4), body_c + Vector2(-32, 2)])
	ci.draw_colored_polygon(tail, tint * FLAME)
	# body with a red rim
	var body := _ellipse(body_c, 36.0, 15.0)
	ci.draw_colored_polygon(_grow(body, body_c, 1.08), tint * HORSE_RIM)
	ci.draw_colored_polygon(body, tint * HORSE)
	# neck and head
	var neck := PackedVector2Array([body_c + Vector2(18, -8), body_c + Vector2(34, -34), body_c + Vector2(46, -30),
		body_c + Vector2(34, 4)])
	ci.draw_colored_polygon(_grow(neck, body_c + Vector2(32, -16), 1.1), tint * HORSE_RIM)
	ci.draw_colored_polygon(neck, tint * HORSE)
	var head := PackedVector2Array([body_c + Vector2(34, -40), body_c + Vector2(48, -38), body_c + Vector2(64, -24),
		body_c + Vector2(62, -18), body_c + Vector2(44, -20)])
	ci.draw_colored_polygon(_grow(head, body_c + Vector2(50, -28), 1.12), tint * HORSE_RIM)
	ci.draw_colored_polygon(head, tint * HORSE)
	ci.draw_colored_polygon(PackedVector2Array([body_c + Vector2(36, -40), body_c + Vector2(40, -50),
		body_c + Vector2(43, -39)]), tint * HORSE)
	# glowing eye
	ci.draw_rect(Rect2(body_c + Vector2(47, -33), Vector2(5, 3)), tint * Color("ff2a2a"))
	# burning mane along the neck
	for k in 5:
		var at := body_c + Vector2(20 + k * 4.0, -12 - k * 6.0)
		var h := 9.0 + sin(gait * 11.0 + k * 1.7) * 3.0
		ci.draw_colored_polygon(PackedVector2Array([at + Vector2(-4, 2), at + Vector2(-9, -h), at + Vector2(3, 0)]),
			tint * FLAME)
		ci.draw_colored_polygon(PackedVector2Array([at + Vector2(-3, 1), at + Vector2(-6, -h * 0.55), at + Vector2(1, 0)]),
			tint * FLAME_TIP)


## The rider, sitting at `seat` (the middle of the saddle). `saber_ang` is the
## blade's angle (0 = straight ahead, -PI/2 = up); `armed` false = no saber.
static func draw_rider(ci: CanvasItem, seat: Vector2, t: float, saber_ang: float, armed: bool = true,
		tint: Color = Color.WHITE, fury: float = 0.0) -> void:
	# cape flowing back
	var wave := sin(t * 6.0) * 4.0
	var cape := PackedVector2Array([seat + Vector2(-6, -34), seat + Vector2(4, -34), seat + Vector2(-8, -6),
		seat + Vector2(-30, 4 + wave), seat + Vector2(-38, -6 - wave), seat + Vector2(-22, -24)])
	ci.draw_colored_polygon(cape, tint * CAPE)
	# leg over the horse
	ci.draw_line(seat + Vector2(2, -2), seat + Vector2(10, 10), tint * ARMOUR_DARK, 7.0)
	ci.draw_line(seat + Vector2(10, 10), seat + Vector2(8, 20), tint * ARMOUR_DARK, 6.0)
	# body armour
	var torso := PackedVector2Array([seat + Vector2(-9, -2), seat + Vector2(9, -2), seat + Vector2(11, -30),
		seat + Vector2(0, -36), seat + Vector2(-11, -30)])
	ci.draw_colored_polygon(torso, tint * ARMOUR)
	ci.draw_rect(Rect2(seat + Vector2(-9, -8), Vector2(18, 4)), tint * ARMOUR_DARK)
	ci.draw_colored_polygon(PackedVector2Array([seat + Vector2(-13, -32), seat + Vector2(-3, -36), seat + Vector2(-6, -26)]),
		tint * ARMOUR_DARK)
	ci.draw_colored_polygon(PackedVector2Array([seat + Vector2(13, -32), seat + Vector2(3, -36), seat + Vector2(6, -26)]),
		tint * ARMOUR_DARK)
	# hooded helmet with a dark face and burning eyes
	var hc := seat + Vector2(1, -45)
	var hood := PackedVector2Array([hc + Vector2(-10, 9), hc + Vector2(-11, -4), hc + Vector2(-4, -13), hc + Vector2(4, -14),
		hc + Vector2(10, -6), hc + Vector2(11, 9)])
	ci.draw_colored_polygon(hood, tint * ARMOUR)
	ci.draw_colored_polygon(PackedVector2Array([hc + Vector2(-5, 7), hc + Vector2(-6, -3), hc + Vector2(6, -4),
		hc + Vector2(8, 7)]), tint * Color("07020a"))
	var eye := Color("ffe0e0").lerp(Color("ff3030"), 0.5 + 0.5 * fury)
	ci.draw_rect(Rect2(hc + Vector2(-3, -1), Vector2(3, 2)), tint * eye)
	ci.draw_rect(Rect2(hc + Vector2(3, -1), Vector2(3, 2)), tint * eye)
	# a little crest of flame on top
	var fh := 8.0 + fury * 5.0 + sin(t * 10.0) * 2.0
	ci.draw_colored_polygon(PackedVector2Array([hc + Vector2(-3, -12), hc + Vector2(0, -12 - fh), hc + Vector2(4, -13)]),
		tint * FLAME)
	# the sword arm and the saber
	var shoulder := seat + Vector2(6, -30)
	var hand := shoulder + Vector2.from_angle(saber_ang * 0.5 + 0.6) * 14.0
	ci.draw_line(shoulder, hand, tint * ARMOUR_DARK, 6.0)
	if armed:
		draw_held_saber(ci, hand, saber_ang, 1.0 + fury * 0.3, tint.a)


## A saber held by its hilt at `hand`, blade pointing at `ang`.
static func draw_held_saber(ci: CanvasItem, hand: Vector2, ang: float, glow: float = 1.0, a: float = 1.0) -> void:
	var d := Vector2.from_angle(ang)
	var tip := hand + d * SABER_LEN
	ci.draw_line(hand, tip, Color(SABER, 0.22 * glow * a), 12.0 + glow * 3.0)
	ci.draw_line(hand, tip, Color(SABER, 0.6 * a), 7.0)
	ci.draw_line(hand, tip, Color(SABER_CORE, a), 3.0)
	ci.draw_line(hand - d * 12.0, hand + d * 2.0, Color(Color("3a3a44"), a), 5.0)
	ci.draw_rect(Rect2(hand - d * 4.0 - Vector2(2, 2), Vector2(4, 4)), Color(Color("c0c0c8"), a))


## The whole Phantom Rider on his horse, hooves at `c` (the website picture).
static func draw_mounted(ci: CanvasItem, c: Vector2, t: float, saber_ang: float = -0.6, fury: float = 0.0,
		rear: float = 0.0) -> void:
	draw_horse(ci, c, t * 1.6, Color.WHITE, false, rear)
	draw_rider(ci, c + Vector2(-4, -54), t, saber_ang, true, Color.WHITE, fury)
