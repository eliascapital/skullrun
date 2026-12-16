extends RefCounted
## Pet pictures (scripts/pets.gd), pixel art like the pack skins: each pet is
## painted once on a little grid with scripts/pixel_skins.gd's Canvas (lit from
## the top left, a dark outline), kept as one-row runs, and drawn with a few
## draw_rect calls. Pixel (0, 0) is the middle of the pet's feet, y goes down,
## and every pet is painted facing right.

const PixelSkins = preload("res://scripts/pixel_skins.gd")
const Canvas = PixelSkins.Canvas
const DARK := Color("0b0a10")
const MYTHIC := Color("2ef0e6")

static var _cache := {}  # "id|frame|wool" -> runs
static var _bounds := {}  # id -> Rect2 of the painting (in art pixels)


## Draws pet `id` with its feet at `feet`, `p` screen pixels per art pixel.
## `face` 1 = right, -1 = left. `frame` 0/1 = legs (walking). `wool` (sheep
## only) 0-3. `tint` is multiplied in (alpha fades it).
static func draw(ci: CanvasItem, id: String, feet: Vector2, p: float, face: float = 1.0, frame: int = 0,
		wool: int = 3, tint: Color = Color.WHITE) -> void:
	for run in _runs(id, frame, wool):
		var rc: Rect2 = run[0]
		var x := rc.position.x if face >= 0.0 else -(rc.position.x + rc.size.x)
		var col: Color = run[1] * tint
		ci.draw_rect(Rect2(feet + Vector2(x, rc.position.y) * p, rc.size * p), col)


## The pet fitted into a box `h` pixels tall, standing on `bottom_mid` (shop cards).
static func draw_fit(ci: CanvasItem, id: String, bottom_mid: Vector2, h: float, w: float, time: float,
		tint: Color = Color.WHITE) -> void:
	var b := bounds(id)
	var p := minf(h / b.size.y, w / b.size.x)
	p = maxf(1.0, floorf(p * 2.0) / 2.0)
	var mid_x := (b.position.x + b.size.x * 0.5) * p
	var feet := bottom_mid + Vector2(-mid_x, -(b.end.y) * p)
	var frame := int(time * 3.0) % 2
	var rarity: String = PetsData.find(id).get("rarity", "")
	if rarity in ["legendary", "mythic"]:
		var glow := MYTHIC if rarity == "mythic" else PixelSkins.GOLD
		var c := feet + (b.position + b.size * 0.5) * p
		ci.draw_circle(c, maxf(b.size.x, b.size.y) * p * 0.62, Color(glow, (0.07 + 0.03 * sin(time * 3.0)) * tint.a))
	draw(ci, id, feet, p, 1.0, frame, 3, tint)


## The painting's box, in art pixels.
static func bounds(id: String) -> Rect2:
	if not _bounds.has(id):
		var lo := Vector2(INF, INF)
		var hi := Vector2(-INF, -INF)
		for run in _runs(id, 0, 3):
			var rc: Rect2 = run[0]
			lo = lo.min(rc.position)
			hi = hi.max(rc.end)
		_bounds[id] = Rect2(lo, hi - lo)
	return _bounds[id]


static func _runs(id: String, frame: int, wool: int) -> Array:
	var key := "%s|%d|%d" % [id, frame, wool if id == "sheep" else 3]
	if not _cache.has(key):
		var cv := Canvas.new()
		paint(cv, id, frame, wool)
		cv.outline()
		_cache[key] = cv.runs()
	return _cache[key]


const PetsData = preload("res://scripts/pets.gd")


static func paint(cv: Canvas, id: String, frame: int, wool: int) -> void:
	match id:
		"pet_rock": _rock(cv)
		"snail": _snail(cv, frame)
		"frog": _frog(cv, frame)
		"ladybug": _ladybug(cv, frame)
		"owl": _owl(cv, frame)
		"bunny": _bunny(cv, frame)
		"angel": _angel(cv, frame)
		"sheep": _sheep(cv, frame, wool)
		"robot": _robot(cv, frame)
		"dino": _dino(cv, frame)
		"shifter": _shifter(cv, frame)
		"cat_mj": _cat(cv, frame, MJ_FUR, Color("7ce07a"), 0, true)
		"cat_moon": _cat(cv, frame, MOON_FUR, Color("ffd23a"), 0, false)
		"cats":  # the shop's picture: both of them
			_cat(cv, frame, MOON_FUR, Color("ffd23a"), 7, false)
			_cat(cv, 1 - frame, MJ_FUR, Color("7ce07a"), -8, true)
		_: cv.ellipse(0, -4, 4, 4, Color("ece4d0"))


# little helpers
static func _eye(cv: Canvas, x: int, y: int, look: int = 1, big: bool = false) -> void:
	cv.put(x, y, Color("fbfaf4"))
	cv.put(x + 1, y, Color("fbfaf4"))
	cv.put(x, y + 1, Color("fbfaf4"))
	cv.put(x + 1, y + 1, Color("fbfaf4"))
	if big:
		cv.put(x + (1 if look > 0 else 0), y + 1, DARK)
	else:
		cv.put(x + (1 if look > 0 else 0), y, DARK)
		cv.put(x + (1 if look > 0 else 0), y + 1, DARK)


static func _legs(cv: Canvas, xs: Array, top: int, col: Color, frame: int, lift: int = 1) -> void:
	for i in xs.size():
		var up := lift if (i + frame) % 2 == 0 else 0
		for y in range(top, 1 - up):
			cv.put(xs[i], y, col if y < -up else col.darkened(0.25))


# --- the little pets -------------------------------------------------
static func _rock(cv: Canvas) -> void:
	var stone := Color("8e8a96")
	cv.ellipse(0, -4.5, 7.0, 4.8, stone, true, 0.8)
	cv.ellipse(-3, -7, 2.2, 1.0, stone.lightened(0.15), false)
	# googly eyes
	for ex in [0, 3]:
		cv.box(ex, -7, ex + 1, -6, Color("fbfaf4"), false)
		cv.put(ex + 1, -6, DARK)
	cv.put(1, -3, DARK)
	cv.put(2, -3, DARK)
	cv.put(3, -4, DARK)


static func _snail(cv: Canvas, frame: int) -> void:
	var body := Color("c9d86a")
	var shell := Color("c86b3a")
	var stretch := frame
	cv.box(-6, -3, 6 + stretch, 0, body, true, 0.3)
	cv.ellipse(6 + stretch, -4, 2.2, 3.2, body)
	for s in [-1, 1]:
		cv.line([Vector2(5 + stretch + s, -6), Vector2(5 + stretch + s * 2, -10)], body.darkened(0.2))
		cv.put(5 + stretch + s * 2, -11, DARK)
	cv.put(7 + stretch, -4, DARK)
	cv.ellipse(-1, -7, 5.5, 5.5, shell, true, 0.4)
	cv.line([Vector2(-1, -7), Vector2(1, -7), Vector2(1, -9), Vector2(-2, -9), Vector2(-3, -7),
		Vector2(-3, -4), Vector2(1, -4), Vector2(3, -6)], shell.darkened(0.4))


static func _frog(cv: Canvas, frame: int) -> void:
	var green := Color("5fc24a")
	var squat := frame
	cv.ellipse(-1, -3 - squat, 3.0, 2.2, green.darkened(0.15))  # back leg
	cv.ellipse(1, -4 - squat, 6.0, 4.0, green, true, 0.3)
	cv.ellipse(2, -2 - squat, 4.0, 2.0, Color("d8f0a0"), true)
	for ex in [0, 5]:
		cv.ellipse(ex, -8 - squat, 2.0, 2.0, green)
		cv.put(ex, -9 - squat, Color("fbfaf4"))
		cv.put(ex + 1, -9 - squat, DARK)
	cv.line([Vector2(2, -5 - squat), Vector2(6, -5 - squat)], green.darkened(0.45))
	cv.box(5, -1, 7, 0, green.darkened(0.1), false)
	cv.box(-5, -1, -3, 0, green.darkened(0.1), false)


static func _ladybug(cv: Canvas, frame: int) -> void:
	var red := Color("e8333a")
	_legs(cv, [-3, 0, 3], -1, DARK, frame)
	cv.ellipse(6, -3, 2.6, 2.4, Color("1d1a22"))
	cv.put(7, -4, Color("fbfaf4"))
	cv.line([Vector2(6, -5), Vector2(8, -8)], DARK)
	cv.line([Vector2(7, -5), Vector2(10, -7)], DARK)
	cv.ellipse(0, -4, 6.0, 4.5, red, true, 0.2, -1)
	for x in range(-6, 7):
		cv.put(x, -1, Color("1d1a22"))
	for d in [Vector2i(-4, -6), Vector2i(2, -6), Vector2i(-1, -4)]:
		cv.box(d.x, d.y, d.x + 1, d.y + 1, Color("1d1a22"), false)


static func _owl(cv: Canvas, frame: int) -> void:
	var brown := Color("9a6a3c")
	cv.ellipse(0, -7, 5.5, 7.0, brown, true, 0.5)
	cv.ellipse(0, -4, 3.5, 4.0, Color("e2c79a"), true, 0.4)
	for s in [-1, 1]:
		cv.poly([Vector2(s * 3, -13), Vector2(s * 6, -16), Vector2(s * 5, -11)], brown.darkened(0.1))
		cv.ellipse(s * 2.5, -9, 2.2, 2.2, Color("fbfaf4"), false)
		cv.ellipse(s * 2.5, -9, 1.2, 1.2, Color("ffc928"), false)
		cv.put(roundi(s * 2.5) + 1, -9, DARK)
	cv.poly([Vector2(-1, -7), Vector2(1, -7), Vector2(0, -5)], Color("f29a2a"), false)
	var blink := frame == 1
	if blink:
		for s in [-1, 1]:
			cv.line([Vector2(s * 2.5 - 1.5, -10), Vector2(s * 2.5 + 1.5, -10)], brown.darkened(0.3))
	cv.box(-3, 0, -1, 0, Color("f29a2a"), false)
	cv.box(1, 0, 3, 0, Color("f29a2a"), false)


static func _bunny(cv: Canvas, frame: int) -> void:
	var fur := Color("efe8e0")
	var hop := frame
	cv.ellipse(-6, -5 - hop, 2.0, 2.0, Color("ffffff"))
	cv.ellipse(-1, -4 - hop, 5.5, 4.0, fur, true, 0.3)
	cv.ellipse(4, -8 - hop, 3.5, 3.2, fur, true, 0.3)
	for ex in [3, 5]:
		cv.ellipse(ex, -14 - hop, 1.1, 3.5, fur)
		cv.line([Vector2(ex, -16 - hop), Vector2(ex, -12 - hop)], Color("f2a6b8"))
	cv.put(5, -9 - hop, DARK)
	cv.put(7, -8 - hop, Color("f27a9a"))
	cv.box(-4, -1, -2, 0, fur.darkened(0.15), false)
	cv.box(2, -1, 4, 0, fur.darkened(0.15), false)


# --- Angel Soldier (epic) ----------------------------------------------
static func _angel(cv: Canvas, frame: int) -> void:
	var wing := Color("f4f6ff")
	var flap := frame * 2
	for s in [-1]:
		cv.poly([Vector2(-2, -12), Vector2(-10, -16 + flap), Vector2(-12, -10 + flap), Vector2(-9, -6),
			Vector2(-3, -6)], wing, true, 0.2)
		cv.line([Vector2(-9, -13 + flap), Vector2(-5, -9)], Color("c8d0f0"))
	# body armour and skirt
	var steel := Color("c0c8d8")
	cv.box(-3, -10, 3, -4, steel, true, 0.2)
	cv.box(-3, -4, 3, -2, Color("4a6ad8"), true)
	cv.put(0, -8, Color("ffd35a"))
	cv.box(-2, -1, -1, 0, Color("8a7058"), false)
	cv.box(1, -1, 2, 0, Color("8a7058"), false)
	# head with a helmet
	cv.ellipse(0, -13, 3.0, 3.0, Color("f6d2b0"), true)
	cv.box(-3, -16, 3, -14, steel, true)
	cv.put(0, -17, Color("e8333a"))
	cv.put(0, -18, Color("e8333a"))
	cv.put(1, -13, DARK)
	cv.put(2, -12, Color("e88c8c"))
	# halo
	cv.line([Vector2(-3, -21), Vector2(3, -21)], Color("ffd35a"))
	cv.put(-4, -20, Color("ffd35a"))
	cv.put(4, -20, Color("ffd35a"))
	# shield and spear
	cv.ellipse(-4, -7, 2.0, 3.0, Color("ffd35a"), true)
	cv.line([Vector2(5, -2), Vector2(5, -18)], Color("8a6a40"))
	cv.poly([Vector2(4, -18), Vector2(6, -18), Vector2(5, -21)], Color("e0e6f0"), false)
	cv.put(4, -9, Color("f6d2b0"))
	cv.put(5, -9, Color("f6d2b0"))


# --- Sheep (legendary) --------------------------------------------------
static func _sheep(cv: Canvas, frame: int, wool: int) -> void:
	var skin := Color("f0b6b0")
	var face := Color("2c2530")
	_legs(cv, [-5, -2, 3, 6], -4, face, frame)
	if wool <= 0:
		cv.ellipse(0, -7, 7.0, 3.6, skin, true, 0.2)  # shaved!
	else:
		var fluff := Color("d9f2a8")  # toxic wool: a little green
		var puffs := [Vector2(-5, -8), Vector2(0, -9), Vector2(5, -8), Vector2(-3, -6), Vector2(3, -6)]
		var r := 2.8 + wool * 0.6
		for q in puffs:
			cv.ellipse(q.x, q.y - wool * 0.4, r, r * 0.85, fluff, true, 0.5)
		# bubbles of acid in the wool
		for d in [Vector2i(-4, -10), Vector2i(2, -11), Vector2i(5, -7)]:
			if cv.has_px(d.x, d.y - wool / 2):
				cv.put(d.x, d.y - wool / 2, Color("8de04a"))
	# head
	cv.ellipse(8, -10, 2.8, 3.2, face, true)
	cv.ellipse(6, -12, 1.6, 0.9, face.lightened(0.1))  # ear
	_eye(cv, 8, -11, 1)
	cv.put(10, -8, Color("f0b6b0"))


# --- Robot (legendary) ------------------------------------------------
static func _robot(cv: Canvas, frame: int) -> void:
	var steel := Color("a8b4c4")
	# jet nozzle (flames are drawn live by the pet)
	cv.box(-2, -3, 2, -1, Color("5a6070"), true)
	cv.box(-5, -13, 5, -4, steel, true, 0.2)
	cv.box(-3, -11, 3, -7, Color("6a7488"), false)
	cv.put(-2, -10, Color("39e6ff"))
	cv.put(0, -9, Color("ffd35a") if frame == 0 else Color("39e6ff"))
	cv.put(2, -8, Color("7cff6b"))
	# arms
	cv.box(-7, -12, -6, -7, steel.darkened(0.15), true)
	cv.box(6, -12, 7, -7, steel.darkened(0.15), true)
	cv.put(-7, -6, Color("ffd35a"))
	cv.put(7, -6, Color("ffd35a"))
	# head
	cv.box(-4, -20, 4, -14, steel.lightened(0.05), true, 0.2)
	cv.box(-3, -18, 3, -16, Color("1d1a22"), false)
	cv.put(-2, -17, Color("ff3a3a"))
	cv.put(-1, -17, Color("ff3a3a"))
	cv.put(1, -17, Color("ff3a3a"))
	cv.put(2, -17, Color("ff3a3a"))
	cv.line([Vector2(0, -21), Vector2(0, -23)], Color("6a7488"))
	cv.put(0, -24, Color("ff3a3a"))


# --- Giant Dinosaur (mythic) ---------------------------------------------
static func _dino(cv: Canvas, frame: int) -> void:
	var green := Color("4fae4a")
	var belly := Color("d8e8a0")
	# tail
	cv.poly([Vector2(-6, -18), Vector2(-24, -9), Vector2(-25, -7), Vector2(-6, -10)], green, true, 0.3)
	# legs
	var step := 1 if frame == 1 else 0
	cv.box(-6, -8, -2, -step, green.darkened(0.12), true, 0.3)
	cv.box(2, -8, 6, -(1 - step), green.darkened(0.12), true, 0.3)
	cv.box(-7, -step, -1, -step, green.darkened(0.3), false)
	cv.box(1, -(1 - step), 7, -(1 - step), green.darkened(0.3), false)
	# body
	cv.ellipse(0, -15, 10.0, 8.0, green, true, 0.4)
	cv.ellipse(3, -12, 5.0, 5.0, belly, true, 0.2)
	# back plates
	for i in 5:
		var x := -9 + i * 4
		var y := -21 - (2 if i == 2 or i == 3 else 0) + (1 if i == 0 else 0)
		cv.poly([Vector2(x - 1.5, y + 2), Vector2(x, y - 2), Vector2(x + 1.5, y + 2)], Color("e8a040"), true)
	# neck and head
	cv.box(5, -26, 10, -18, green, true, 0.3)
	cv.ellipse(12, -28, 7.0, 4.5, green, true, 0.3)
	cv.box(9, -25, 19, -23, green.darkened(0.08), true)  # jaw
	for x in [11, 13, 15, 17]:
		cv.put(x, -26, Color("fbfaf4"))  # teeth
	cv.line([Vector2(10, -26), Vector2(19, -26)], DARK)
	_eye(cv, 12, -31, 1, true)
	cv.put(17, -30, green.darkened(0.4))  # nostril
	# spots
	for d in [Vector2i(-6, -17), Vector2i(-3, -19), Vector2i(-7, -13), Vector2i(1, -20), Vector2i(-14, -12)]:
		cv.darken(d.x, d.y, 0.25)
		cv.darken(d.x + 1, d.y, 0.25)
	# tiny arms
	cv.line([Vector2(8, -15), Vector2(11, -14), Vector2(12, -15)], green.darkened(0.15))


# --- Shapeshifter (mythic): a hooded shadow, like a wraith ----------------
static func _shifter(cv: Canvas, frame: int) -> void:
	var cloak := Color("4a2a72")
	var hem := frame
	var pts := [Vector2(0, -24), Vector2(5, -20), Vector2(7, -10), Vector2(9, -2 + hem), Vector2(6, -4),
		Vector2(4, -1 - hem), Vector2(1, -4), Vector2(-2, -1 + hem), Vector2(-5, -4), Vector2(-8, -1 - hem),
		Vector2(-8, -10), Vector2(-5, -20)]
	cv.poly(pts, cloak, true, 0.4)
	cv.poly([Vector2(0, -23), Vector2(4, -19), Vector2(3, -14), Vector2(-3, -14), Vector2(-4, -19)],
		Color("120a1e"), false)
	for ex in [-2, 1]:
		cv.put(ex + 1, -18, MYTHIC)
		cv.put(ex + 1, -17, MYTHIC.darkened(0.3))
	# swirly runes
	cv.line([Vector2(-4, -10), Vector2(-2, -12), Vector2(0, -10), Vector2(2, -12), Vector2(4, -10)],
		Color("c890ff"))
	cv.put(-6, -7, Color("c890ff"))
	cv.put(6, -7, Color("c890ff"))


# --- MJ and Moon (mythic): a grey tabby and a black cat --------------------
const MJ_FUR := Color("9c9aa8")
const MOON_FUR := Color("2c2836")


static func _cat(cv: Canvas, frame: int, fur: Color, eye: Color, ox: int, stripes: bool) -> void:
	var dark := fur.darkened(0.3) if fur.v > 0.4 else fur.lightened(0.12)
	# tail curling up behind
	var flick := frame
	cv.line([Vector2(ox - 6, -5), Vector2(ox - 8, -7), Vector2(ox - 9, -10), Vector2(ox - 8 - flick, -13)], fur)
	cv.line([Vector2(ox - 7, -5), Vector2(ox - 9, -8)], fur)
	_legs(cv, [ox - 5, ox - 3, ox + 2, ox + 4], -3, dark, frame)
	cv.ellipse(ox - 0.5, -5, 6.0, 3.2, fur, true, 0.2)
	# head and ears
	cv.ellipse(ox + 6, -9, 3.6, 3.2, fur, true, 0.2)
	cv.poly([Vector2(ox + 3, -11), Vector2(ox + 4, -15), Vector2(ox + 6, -12)], fur, true)
	cv.poly([Vector2(ox + 7, -12), Vector2(ox + 9, -15), Vector2(ox + 9.5, -10)], fur, true)
	cv.put(ox + 4, -13, Color("f2a6b8"))
	cv.put(ox + 8, -13, Color("f2a6b8"))
	if stripes:
		for x in [-4, -1, 2]:
			cv.darken(ox + x, -7, 0.3)
			cv.darken(ox + x, -6, 0.3)
		cv.darken(ox + 5, -11, 0.3)
		cv.darken(ox + 6, -11, 0.3)
	# eyes, nose and whiskers
	cv.put(ox + 6, -10, eye)
	cv.put(ox + 8, -10, eye)
	cv.put(ox + 9, -8, Color("f27a9a"))
	cv.put(ox + 10, -9, Color("d8d8e0"))
	cv.put(ox + 10, -7, Color("d8d8e0"))
