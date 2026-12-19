extends RefCounted
## Pixel-art skins: the skins that come out of packs (the shop's PACKS tab,
## `Skins.PACKS`). A pack skin has an "art" name, and its painter below paints
## it once on a little grid (the head's radius is GRID pixels, the middle of the
## head is pixel (0, 0), y goes down), lit from the top left like the other
## skulls, with a bit of texture and a dark outline. The painting is kept as a
## list of one-row runs of the same colour, so drawing it is just a few
## draw_rect calls (cheap enough for the player and a full shop).
##
## To add a pack skin: add it to `Skins.SKINS` with "pack", "rarity", "chance"
## and "art", and add a painter here (a branch in `paint`).

const GRID := 8.0  # pixels in one head radius
const DARK := Color("0b0a10")
const GOLD := Color("ffd35a")

static var _cache := {}  # "id|look step|facing|eye" -> runs


## Draws pack skin `skin` centred on `c` (`r` = head radius, `look` -1 … 1 =
## where it's facing). `eye` replaces the eye colour when it isn't transparent.
static func draw(ci: CanvasItem, c: Vector2, r: float, skin: Dictionary, time: float,
		look: float = 0.0, eye: Color = Color(0, 0, 0, 0)) -> void:
	var runs := _runs(skin, look, eye)
	var p := r / GRID
	var legendary: bool = skin.get("rarity", "") == "legendary"
	if legendary:
		ci.draw_circle(c, r * 1.55, Color(GOLD, 0.07 + 0.03 * sin(time * 3.0)))
	for run in runs:
		var rc: Rect2 = run[0]
		ci.draw_rect(Rect2(c + (rc.position - Vector2(0.5, 0.5)) * p, rc.size * p), run[1])
	if legendary:
		_draw_sparkles(ci, c, p, time)


## How far the painting reaches above the middle of the head, in head radii.
static func top(skin: Dictionary) -> float:
	var min_y := 0.0
	for run in _runs(skin, 0.0, Color(0, 0, 0, 0)):
		min_y = minf(min_y, (run[0] as Rect2).position.y)
	return (0.5 - min_y) / GRID


## Every way a skull looks about in the shop (one per painting kept in the cache).
const LOOKS := [-0.7, -0.3, 0.3, 0.7]


## Paints a skin looking `look` ahead of time (painting is slow), so it's ready to draw.
static func warm(skin: Dictionary, look: float) -> void:
	_runs(skin, look, Color(0, 0, 0, 0))


static func _runs(skin: Dictionary, look: float, eye: Color) -> Array:
	var step := clampi(roundi(look * 1.4), -1, 1)
	var face := -1 if look < -0.05 else 1
	var key := "%s|%d|%d|%s" % [skin.get("id", ""), step, face, eye.to_html() if eye.a > 0.0 else ""]
	if not _cache.has(key):
		_cache[key] = paint(skin, step, face, eye).runs()
	return _cache[key]


## Little gold twinkles around a legendary skin.
static func _draw_sparkles(ci: CanvasItem, c: Vector2, p: float, time: float) -> void:
	for i in 4:
		var k := time * 0.8 + i * 0.25
		var t := fmod(k, 1.0)
		var a := sin(t * PI)
		var ang := i * 1.9 + floorf(k) * 2.3
		var cell := Vector2(roundf(cos(ang) * 11.0), roundf(sin(ang) * 10.0 - 2.0))
		var pos := c + (cell - Vector2(0.5, 0.5)) * p
		var col := Color(GOLD, a)
		ci.draw_rect(Rect2(pos, Vector2(p, p)), col)
		if a > 0.55:
			for d in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]:
				ci.draw_rect(Rect2(pos + d * p, Vector2(p, p)), Color(GOLD, (a - 0.55) * 1.8))


# ---------------------------------------------------------------------
#  The pixel grid
# ---------------------------------------------------------------------
class Canvas:
	const INK := Color("0b0a10")
	var cells := {}  # Vector2i -> Color

	func put(x: int, y: int, col: Color) -> void:
		cells[Vector2i(x, y)] = col

	func has_px(x: int, y: int) -> bool:
		return cells.has(Vector2i(x, y))

	func get_px(x: int, y: int) -> Color:
		return cells.get(Vector2i(x, y), Color(0, 0, 0, 0))

	## The colour of a pixel lit from the top left. `n` is where it sits on the
	## shape (0 in the middle, length 1 at the edge); `rough` adds texture.
	func lit(col: Color, n: Vector2, x: int, y: int, rough: float = 0.0) -> Color:
		var nz := sqrt(maxf(0.0, 1.0 - minf(n.length_squared(), 1.0)))
		var d := n.x * -0.5 + n.y * -0.68 + nz * 0.54
		var out := col
		if d > 0.9:
			out = col.lightened(0.3)
		elif d > 0.7:
			out = col.lightened(0.13)
		elif d > 0.12:
			out = col
		elif d > -0.22:
			out = col.darkened(0.2)
		else:
			out = col.darkened(0.36)
		if rough > 0.0:
			var h := Canvas.noise(x, y)
			if h < rough * 0.5:
				out = out.darkened(0.08)
			elif h > 1.0 - rough * 0.3:
				out = out.lightened(0.07)
		return out

	static func noise(x: int, y: int) -> float:
		var h := (x * 374761393 + y * 668265263) & 0xffffffff
		h = ((h ^ (h >> 13)) * 1274126177) & 0xffffffff
		return float((h >> 7) & 1023) / 1023.0

	## A filled ellipse. Rows outside y_min … y_max are left alone.
	func ellipse(cx: float, cy: float, rx: float, ry: float, col: Color, shade: bool = true,
			rough: float = 0.0, y_max: int = 999, y_min: int = -999) -> void:
		for y in range(floori(cy - ry), ceili(cy + ry) + 1):
			if y > y_max or y < y_min:
				continue
			for x in range(floori(cx - rx), ceili(cx + rx) + 1):
				var n := Vector2((x - cx) / rx, (y - cy) / ry)
				if n.length_squared() <= 1.0:
					put(x, y, lit(col, n, x, y, rough) if shade else col)

	## A filled box from (x0, y0) to (x1, y1), both corners included.
	func box(x0: int, y0: int, x1: int, y1: int, col: Color, shade: bool = true, rough: float = 0.0) -> void:
		var cx := (x0 + x1) * 0.5
		var cy := (y0 + y1) * 0.5
		var hw := (x1 - x0) * 0.5 + 0.5
		var hh := (y1 - y0) * 0.5 + 0.5
		for y in range(y0, y1 + 1):
			for x in range(x0, x1 + 1):
				var n := Vector2((x - cx) / hw, (y - cy) / hh) * 0.85
				put(x, y, lit(col, n, x, y, rough) if shade else col)

	## A filled polygon (points in pixels).
	func poly(pts: Array, col: Color, shade: bool = true, rough: float = 0.0) -> void:
		var shape := PackedVector2Array(pts)
		var lo := shape[0]
		var hi := shape[0]
		for q in shape:
			lo = lo.min(q)
			hi = hi.max(q)
		var mid := (lo + hi) * 0.5
		var half := ((hi - lo) * 0.5).max(Vector2(0.5, 0.5))
		for y in range(floori(lo.y), ceili(hi.y) + 1):
			for x in range(floori(lo.x), ceili(hi.x) + 1):
				if Geometry2D.is_point_in_polygon(Vector2(x, y), shape):
					var n := Vector2((x - mid.x) / half.x, (y - mid.y) / half.y) * 0.9
					put(x, y, lit(col, n, x, y, rough) if shade else col)

	## A one-pixel line through the points.
	func line(pts: Array, col: Color) -> void:
		for i in pts.size() - 1:
			var a: Vector2 = pts[i]
			var b: Vector2 = pts[i + 1]
			var n := maxi(1, ceili(maxf(absf(b.x - a.x), absf(b.y - a.y))))
			for k in n + 1:
				var q := a.lerp(b, float(k) / n)
				put(roundi(q.x), roundi(q.y), col)

	## Makes every pixel with that colour darker (for patterns painted on top).
	func darken(x: int, y: int, amount: float) -> void:
		if has_px(x, y):
			put(x, y, get_px(x, y).darkened(amount))

	## A dark outline around the whole painting, tinted by what it's next to.
	func outline() -> void:
		var add := {}
		for k in cells:
			var col: Color = cells[k]
			for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var nb: Vector2i = k + d
				if not cells.has(nb) and not add.has(nb):
					add[nb] = INK.lerp(col.darkened(0.6), 0.3)
		for k in add:
			cells[k] = add[k]

	## The painting as one-row runs: [Rect2 in pixels, Color].
	func runs() -> Array:
		var keys := cells.keys()
		keys.sort_custom(func(a: Vector2i, b: Vector2i): return a.y < b.y or (a.y == b.y and a.x < b.x))
		var out := []
		var i := 0
		while i < keys.size():
			var k: Vector2i = keys[i]
			var col: Color = cells[k]
			var n := 1
			while i + n < keys.size():
				var k2: Vector2i = keys[i + n]
				if k2.y != k.y or k2.x != k.x + n or cells[k2] != col:
					break
				n += 1
			out.append([Rect2(k.x, k.y, n, 1), col])
			i += n
		return out


# ---------------------------------------------------------------------
#  The skull itself
# ---------------------------------------------------------------------
## Jaw and cranium (the face goes on with `_face`, so hats and hoods can go
## in between).
static func _skull(cv: Canvas, bone: Color, rough: float = 0.3) -> void:
	cv.box(-4, 2, 4, 7, bone.darkened(0.05), true, rough)
	cv.ellipse(0, -1.5, 8.0, 8.0, bone, true, rough)


## Eye sockets, eyes, nose and teeth. Eye styles: "iris" (a coloured glow),
## "veins" (a white eyeball with a red middle), "big" (big round eyes, no sockets).
static func _face(cv: Canvas, eye: Color, step: int, style: String = "iris", socket: float = 2.4,
		bone: Color = Color.WHITE) -> void:
	for side in [-1, 1]:
		var sx: int = side * 3 + step
		if style == "big":
			cv.ellipse(sx, 0, 3.1, 3.1, bone.darkened(0.3), false)
			cv.ellipse(sx, 0, 2.6, 2.6, Color("fbfaf4"), true)
			cv.put(sx + step, 0, eye)
			continue
		cv.ellipse(sx, 1, socket, socket * 0.95, DARK, false)
		cv.put(sx - 1, -1 + int(socket < 2.6), Color("221a2a"))  # a little depth at the top
		if style == "veins":
			cv.box(sx - 1, 0, sx + 1, 2, Color("f6f2ea"), false)
			cv.put(sx - 1, 0, Color("f2c4c0"))
			cv.put(sx + 1, 2, Color("f2c4c0"))
			cv.put(sx + 1, 0, Color("e88c8c"))
			cv.put(sx, 1, eye)
		else:
			# a round glowing eye: bright middle, darker corners, a shine
			cv.box(sx - 1, 0, sx + 1, 2, eye, false)
			for d in [Vector2i(1, -1), Vector2i(-1, 1), Vector2i(1, 1)]:
				cv.put(sx + d.x, 1 + d.y, eye.darkened(0.5))
			cv.put(sx, 1, eye.lightened(0.35))
			cv.put(sx - 1, 0, Color(1, 1, 1, 0.9))
	# nose
	cv.put(step, 3, DARK)
	for x in range(-1, 2):
		cv.put(step + x, 4, DARK)
	# teeth
	for x in [-2, 0, 2]:
		cv.put(x, 5, DARK)
		cv.put(x, 6, DARK)


## Mirrors a list of points when `m` is -1.
static func _flip(pts: Array, m: int) -> Array:
	var out := []
	for q in pts:
		out.append(Vector2(q.x * m, q.y))
	return out


# ---------------------------------------------------------------------
#  The painters
# ---------------------------------------------------------------------
static func paint(skin: Dictionary, step: int, face: int, eye_in: Color) -> Canvas:
	var cv := Canvas.new()
	var bone: Color = skin.get("bone", Color("ece4d0"))
	var eye: Color = eye_in if eye_in.a > 0.0 else skin.get("eye", Color("e63946"))
	match str(skin.get("art", "")):
		"peasant": _peasant(cv, bone, eye, step, face)
		"knight": _knight(cv, bone, eye, step)
		"wizard": _wizard(cv, bone, eye, step, face)
		"dark_knight": _dark_knight(cv, bone, eye, step)
		"ogre": _ogre(cv, bone, eye, step)
		"archer": _archer(cv, bone, eye, step)
		"royal_king": _royal_king(cv, bone, eye, step)
		"jester": _jester(cv, bone, eye, step)
		"dragon": _dragon(cv, bone, eye, step, face)
		"executioner": _executioner(cv, bone, eye, step, face)
		"baby": _baby(cv, bone, eye, step)
		"sis": _sis(cv, bone, eye, step)
		"bro": _bro(cv, bone, eye, step)
		"mom": _mom(cv, bone, eye, step)
		"dad": _dad(cv, bone, eye, step)
		"donut": _donut(cv, eye, step)
		"troll": _troll(cv, bone, eye, step)
		"doge": _doge(cv, bone, eye, step)
		"sponge": _sponge(cv, bone, eye, step)
		"chill": _chill(cv, bone, eye, step)
		"rick": _rick(cv, bone, eye, step, face)
		"squid": _squid(cv, bone, eye, step)
		"pika": _pika(cv, bone, eye, step)
		"pepe": _pepe(cv, bone, eye, step)
		"astronaut": _astronaut(cv, bone, eye, step, face)
		"moon_rock": _moon_rock(cv, bone, eye, step)
		"green_alien": _green_alien(cv, bone, eye, step)
		"rocket": _rocket(cv, bone, eye, step)
		"saturn": _saturn(cv, bone, eye, step)
		"comet": _comet(cv, bone, eye, step, face)
		"galaxy": _galaxy(cv, bone, eye, step)
		"ultimate_alien": _ultimate_alien(cv, bone, eye, step)
		"tin_can": _tin_can(cv, bone, eye, step)
		"toaster": _toaster(cv, bone, eye, step)
		"retro_bot": _retro_bot(cv, bone, eye, step)
		"cyborg": _cyborg(cv, bone, eye, step)
		"wind_up": _wind_up(cv, bone, eye, step, face)
		"mech_pilot": _mech_pilot(cv, bone, eye, step, face)
		"mega_bot": _mega_bot(cv, bone, eye, step)
		"gigatron": _gigatron(cv, bone, eye, step)
		"dino_egg": _dino_egg(cv, bone, eye, step)
		"stegosaurus": _stegosaurus(cv, bone, eye, step)
		"triceratops": _triceratops(cv, bone, eye, step)
		"pterodactyl": _pterodactyl(cv, bone, eye, step, face)
		"ankylosaurus": _ankylosaurus(cv, bone, eye, step)
		"spinosaurus": _spinosaurus(cv, bone, eye, step)
		"t_rex": _t_rex(cv, bone, eye, step)
		"velociraptor": _velociraptor(cv, bone, eye, step, face)
		"block_miner": _block_miner(cv, bone, eye, step, face)
		"dash_cube": _dash_cube(cv, bone, eye, step, face)
		"crewmate": _crewmate(cv, bone, eye, step, face)
		"speed_hog": _speed_hog(cv, bone, eye, step, face)
		"blocky_noob": _blocky_noob(cv, bone, eye, step)
		"party_llama": _party_llama(cv, bone, eye, step)
		"bug_knight": _bug_knight(cv, bone, eye, step, face)
		"skullrun": _skullrun(cv, bone, eye, step, face)
		_:
			_skull(cv, bone)
			_face(cv, eye, step)
	cv.outline()
	return cv


# --- Medieval Pack ---------------------------------------------------
static func _peasant(cv: Canvas, bone: Color, eye: Color, step: int, face: int) -> void:
	_skull(cv, bone, 0.45)
	# a woven straw hat
	var straw := Color("b07a40")
	cv.ellipse(0, -8.5, 5.5, 3.2, straw.lightened(0.1), true, 0.5)
	cv.box(-8, -7, 8, -5, straw, true)
	for x in range(-8, 9, 2):
		for y in range(-7, -4):
			cv.darken(x, y, 0.3)
	for x in range(-6, 7):
		cv.put(x, -4, bone.darkened(0.35))  # shadow under the brim
	_face(cv, eye, step)
	# tired eyes and grubby green spots
	for side in [-1, 1]:
		for x in range(-1, 2):
			cv.put(side * 3 + step + x, 4, Color("d6c97a"))
	for q in [Vector2i(-6, 1), Vector2i(6, 0), Vector2i(5, 4), Vector2i(-5, -2)]:
		cv.put(q.x, q.y, Color("6fd08a"))
	# a bit of straw to chew on
	var s := face
	cv.line([Vector2(s * 2, 6), Vector2(s * 9, 8)], Color("6a4a2a"))
	for q in [Vector2(10, 8), Vector2(11, 7), Vector2(11, 9), Vector2(12, 8), Vector2(12, 6)]:
		cv.put(int(q.x) * s, int(q.y), Color("ffd040"))


static func _knight(cv: Canvas, bone: Color, eye: Color, step: int) -> void:
	_skull(cv, bone)
	var steel := Color("9aa0ad")
	cv.ellipse(0, -1.5, 8.8, 8.8, steel, true, 0.15, -3)
	cv.box(-9, -3, -7, 3, steel, true, 0.15)
	cv.box(7, -3, 9, 3, steel, true, 0.15)
	# the visor grille, and a rim with rivets
	for x in range(-5, 6):
		for y in range(-7, -3):
			cv.put(x, y, Color("eef0f4").darkened(0.06 * (y + 7)) if posmod(x, 2) == 0 else Color("4e5462"))
	for x in range(-8, 9):
		cv.put(x, -3, steel.darkened(0.25))
	for x in [-6, -3, 0, 3, 6]:
		cv.put(x, -3, DARK)
	# a red plume
	var red := Color("e0242a")
	cv.box(0, -12, 0, -10, red.darkened(0.2), false)
	cv.ellipse(0, -14, 2.8, 1.8, red, true)
	for q in [Vector2i(-3, -15), Vector2i(3, -15), Vector2i(-2, -16), Vector2i(1, -16), Vector2i(-4, -13), Vector2i(4, -13)]:
		cv.put(q.x, q.y, red.lightened(0.1))
	_face(cv, eye, step)


static func _wizard(cv: Canvas, bone: Color, eye: Color, step: int, face: int) -> void:
	_skull(cv, bone)
	# a floppy blue hat with pink spots; the tip hangs down behind
	var m := 1 if face >= 0 else -1
	var blue := Color("1f3fbf")
	cv.poly(_flip([Vector2(-8, -6), Vector2(8, -6), Vector2(6.5, -10), Vector2(2, -14),
		Vector2(-3, -15.5), Vector2(-7.5, -13.5), Vector2(-10, -10), Vector2(-10.5, -7),
		Vector2(-8.5, -9)], m), blue, true, 0.1)
	for q in [Vector2i(-4, -12), Vector2i(0, -12), Vector2i(3, -10), Vector2i(-6, -10),
			Vector2i(-1, -9), Vector2i(5, -8), Vector2i(-4, -8), Vector2i(2, -8), Vector2i(-9, -9)]:
		cv.put(q.x * m, q.y, Color("e040c0"))
	cv.ellipse(-10.5 * m, -5.5, 1.8, 1.8, Color("ffb020"), true)
	for x in range(-7, 8):
		cv.put(x, -7, DARK)
	cv.box(-8, -6, 8, -5, Color("ffe830"), true)
	for x in range(-6, 7):
		cv.put(x, -4, bone.darkened(0.4))
	_face(cv, eye, step)
	# bushy grey eyebrows, moustache and beard
	var grey := Color("8a94a8")
	for side in [-1, 1]:
		for x in range(-2, 3):
			cv.put(side * 3 + step + x, -2, grey.lightened(0.15))
		cv.put(side * 6 + step, -3, grey)
	for x in range(-5, 6):
		cv.put(x, 5, grey.lightened(0.1) if x < 0 else grey)
	for x in [-5, -3, -1, 1, 3, 5]:
		for y in range(6, 9 - int(absi(x) == 5)):
			cv.put(x, y, grey.darkened(0.08 * (y - 5)))


static func _dark_knight(cv: Canvas, bone: Color, eye: Color, step: int) -> void:
	_skull(cv, bone)
	_face(cv, eye, step)
	# a full helmet over most of the skull
	var steel := Color("858da0")
	cv.ellipse(0, -1.5, 8.8, 8.8, steel, true, 0.2, -1)
	for side in [-1, 1]:
		for x in range(-2, 3):
			cv.put(side * 3 + step + x, -2, DARK)
		# cheek plates
		cv.poly(_flip([Vector2(-9, -1), Vector2(-4.5, 1.5), Vector2(-2.5, 4.5), Vector2(-5.5, 6.5),
			Vector2(-9, 4)], side), steel.darkened(0.1), true)
		cv.poly(_flip([Vector2(-7.5, 1.5), Vector2(-4.5, 3.5), Vector2(-6, 5)], side), Color("2a2a35"), false)
		cv.line(_flip([Vector2(-3, -7), Vector2(-2, -5)], side), steel.darkened(0.5))
	for y in range(-8, -2):
		cv.put(0, y, steel.darkened(0.5))
	cv.put(0, -5, DARK)
	# a blue crest
	var blue := Color("1e8fff")
	for y in range(-12, -9):
		cv.put(0, y, blue)
	for x in range(-2, 3):
		cv.put(x, -12, blue.lightened(0.15))
	cv.put(-3, -13, blue)
	cv.put(3, -13, blue)
	cv.put(0, -13, blue.lightened(0.3))


static func _ogre(cv: Canvas, bone: Color, eye: Color, step: int) -> void:
	_skull(cv, bone, 0.55)
	var wrinkle := bone.darkened(0.3)
	for x in range(-4, 5):
		cv.put(x, -6 + int(posmod(x, 3) == 0), wrinkle)
	for x in range(-5, 5):
		cv.put(x, -4 + int(posmod(x + 1, 3) == 0), wrinkle)
	_face(cv, eye, step)
	# a grumpy brown brow
	var brow := Color("8a6a40")
	for side in [-1, 1]:
		var sx: int = side * 3 + step
		for q in [Vector2i(-2, -2), Vector2i(-1, -3), Vector2i(0, -3), Vector2i(1, -3), Vector2i(2, -2)]:
			cv.put(sx + q.x, q.y, brow)
	# warts and a leaf stuck on top
	cv.put(6, 3, bone.darkened(0.45))
	cv.put(-6, -1, bone.darkened(0.45))
	var leaf := Color("5ec890")
	cv.put(0, -10, Color("4a7a30"))
	cv.ellipse(2.5, -11, 2.4, 1.3, leaf, true)
	cv.line([Vector2(1, -11), Vector2(4, -11)], leaf.darkened(0.3))


static func _archer(cv: Canvas, bone: Color, eye: Color, step: int) -> void:
	_skull(cv, bone)
	# brown hair down the sides
	var hair := Color("8a6038")
	cv.box(-9, -4, -7, 2, hair, true, 0.5)
	cv.box(7, -4, 9, 2, hair, true, 0.5)
	# a pointy blue hat with green spots and a red feather
	var blue := Color("1a3a9a")
	cv.poly([Vector2(-7.5, -6), Vector2(7.5, -6), Vector2(4, -10), Vector2(0, -13.5), Vector2(-4, -10.5)], blue, true, 0.1)
	for q in [Vector2i(-4, -8), Vector2i(-1, -10), Vector2i(2, -8), Vector2i(0, -12), Vector2i(4, -7), Vector2i(-2, -7), Vector2i(1, -10)]:
		cv.put(q.x, q.y, Color("40c080"))
	var red := Color("e0242a")
	cv.line([Vector2(0, -14), Vector2(2, -16), Vector2(5, -17), Vector2(7, -16), Vector2(6, -14)], red)
	cv.line([Vector2(1, -14), Vector2(3, -16)], red.lightened(0.15))
	for x in range(-6, 7):
		cv.put(x, -7, DARK.lerp(blue, 0.25))
	cv.box(-7, -6, 7, -5, Color("ffb020"), true)
	for x in range(-6, 7):
		cv.put(x, -4, bone.darkened(0.4))
	_face(cv, eye, step)
	for side in [-1, 1]:
		cv.put(side * 3 + step + 1, 2, Color("e05a5a"))


static func _royal_king(cv: Canvas, bone: Color, eye: Color, step: int) -> void:
	_skull(cv, bone)
	var gold := Color("ffe830")
	var orange := Color("ffa020")
	cv.box(-7, -9, 7, -5, gold, true, 0.15)
	var gems := [Color("e0242a"), Color("8ad040"), Color("1e9bff"), Color("9a3aa0")]
	var tips := [-7, -3, 2, 6]
	for i in 4:
		cv.box(tips[i], -11, tips[i] + 1, -10, gold, true)
		cv.put(tips[i], -12, gems[i].lightened(0.25))
		cv.put(tips[i] + 1, -12, gems[i])
	for x in range(-7, 8):
		cv.put(x, -6, orange)
	for x in [-4, 4]:
		for y in range(-8, -5):
			cv.put(x, y, orange)
	cv.put(0, -8, Color("ff5a5a"))
	for x in range(-1, 2):
		cv.put(x, -7, Color("e0242a"))
	cv.put(0, -6, Color("a01018"))
	for x in range(-6, 7):
		cv.put(x, -4, bone.darkened(0.4))
	_face(cv, eye, step)


static func _jester(cv: Canvas, bone: Color, eye: Color, step: int) -> void:
	_skull(cv, bone)
	cv.poly([Vector2(-7.5, -6.5), Vector2(-1.5, -6.5), Vector2(-3, -10), Vector2(-7, -12.5),
		Vector2(-11.5, -12.5), Vector2(-9.5, -10)], Color("e0242a"), true, 0.1)
	cv.poly([Vector2(7.5, -6.5), Vector2(1.5, -6.5), Vector2(3, -10), Vector2(7, -12.5),
		Vector2(11.5, -12.5), Vector2(9.5, -10)], Color("3aa060"), true, 0.1)
	cv.poly([Vector2(-2.5, -6.5), Vector2(2.5, -6.5), Vector2(1.2, -11), Vector2(0, -15.5),
		Vector2(-1.2, -11)], Color("1f4fc0"), true, 0.1)
	var bell := Color("ffb020")
	for q in [Vector2(-11.5, -12.5), Vector2(0, -16.5), Vector2(11.5, -12.5)]:
		cv.ellipse(q.x, q.y, 1.5, 1.5, bell, true)
	for x in [-5, 0, 5]:
		cv.put(x, -8, bell)
	for x in range(-7, 8):
		cv.put(x, -7, DARK)
	cv.box(-8, -6, 8, -5, Color("ffe830"), true)
	for x in range(-6, 7):
		cv.put(x, -4, bone.darkened(0.4))
	_face(cv, eye, step)


static func _dragon(cv: Canvas, bone: Color, eye: Color, step: int, face: int) -> void:
	# a tail curling up behind, and grey horns
	var m := 1 if face >= 0 else -1
	var tail := Color("60c8a0")
	var path := _flip([Vector2(-6, 6), Vector2(-9, 7), Vector2(-11, 6), Vector2(-12, 4),
		Vector2(-12, 1), Vector2(-13, -1)], m)
	cv.line(path, tail)
	for q in path:
		cv.put(int(q.x), int(q.y) + 1, tail.darkened(0.2))
	cv.poly(_flip([Vector2(-13, -5), Vector2(-16, -0.5), Vector2(-10.5, -0.5)], m), tail.lightened(0.05), true)
	var horn := Color("8c95a5")
	for side in [-1, 1]:
		cv.poly(_flip([Vector2(-3.5, -8), Vector2(-6.5, -6.5), Vector2(-9, -10), Vector2(-9.5, -14),
			Vector2(-7.5, -11.5)], side), horn, true)
	_skull(cv, bone, 0.2)
	# scales
	for y in range(-9, 4):
		for x in range(-8, 9):
			if x * x + (y + 1.5) * (y + 1.5) > 56.0:
				continue
			var u := posmod(x + posmod(floori(y / 3.0), 2) * 2, 4)
			var v := posmod(y, 3)
			if (v == 2 and (u == 1 or u == 2)) or (v == 1 and (u == 0 or u == 3)):
				cv.darken(x, y, 0.22)
	_face(cv, eye, step)
	var brow := Color("2f7a4a")
	for side in [-1, 1]:
		var sx: int = side * 3 + step
		for q in [Vector2i(-2, -3), Vector2i(-1, -2), Vector2i(0, -2), Vector2i(1, -1)]:
			cv.put(sx + q.x * side * -1, q.y, brow)
	# a teal plate under the chin
	var plate := Color("20a080")
	for x in range(-5, 6):
		cv.put(x, 7, plate.lightened(0.1) if x < 0 else plate)
	for x in range(-4, 5):
		cv.put(x, 8, plate.darkened(0.15))


static func _executioner(cv: Canvas, bone: Color, eye: Color, step: int, face: int) -> void:
	# an axe behind
	var m := 1 if face >= 0 else -1
	cv.line(_flip([Vector2(-10, 9), Vector2(-10, -7)], m), Color("5a3a22"))
	cv.poly(_flip([Vector2(-10.5, -6.5), Vector2(-14, -9), Vector2(-15.5, -4), Vector2(-14, 0.5),
		Vector2(-10.5, -2)], m), Color("3a3a46"), true)
	for q in [Vector2(-15, -6), Vector2(-15, -5), Vector2(-15, -4), Vector2(-15, -3), Vector2(-14, -8), Vector2(-14, -1)]:
		cv.put(int(q.x) * m, int(q.y), Color("c0c4d0"))
	_skull(cv, bone)
	# a slate-grey hood, tied in a knot on top
	var hood := Color("5a6278")
	for side in [-1, 1]:
		cv.poly(_flip([Vector2(-0.5, -9), Vector2(-3, -12.5), Vector2(-6.5, -14), Vector2(-6, -11.5),
			Vector2(-3, -8.5)], side), hood, true)
	cv.ellipse(0, -1.5, 9.0, 9.0, hood, true, 0.3, 4)
	cv.put(0, -10, hood.darkened(0.3))
	var stitch := hood.darkened(0.55)
	cv.line([Vector2(-3, -8), Vector2(3, -3)], stitch)
	cv.line([Vector2(3, -8), Vector2(-3, -3)], stitch)
	for q in [Vector2i(-4, -7), Vector2i(-4, -6), Vector2i(4, -7), Vector2i(5, -6)]:
		cv.put(q.x, q.y, Color("dde4ee"))
	_face(cv, eye, step)


# --- The Skullsons ---------------------------------------------------
static func _baby(cv: Canvas, bone: Color, eye: Color, step: int) -> void:
	_skull(cv, bone, 0.2)
	# a frilly blue bonnet
	var blue := Color("7cc4f0")
	cv.ellipse(0, -4, 9.2, 7.5, blue, true, 0.1, -3)
	for x in range(-9, 10):
		cv.put(x, -3 + int(posmod(x, 2) == 0), Color("f4f8ff"))
	cv.box(-10, -3, -8, 2, blue.darkened(0.1), true)
	cv.box(8, -3, 10, 2, blue.darkened(0.1), true)
	_face(cv, eye, step, "veins", 2.6)
	# a pink dummy with a ring
	var pink := Color("ff8cc0")
	cv.ellipse(0, 6, 3.2, 1.7, pink, true)
	cv.put(0, 6, Color("ffd0e4"))
	cv.put(-1, 8, pink.darkened(0.2))
	cv.put(0, 9, pink.darkened(0.2))
	cv.put(1, 8, pink.darkened(0.2))


static func _sis(cv: Canvas, bone: Color, eye: Color, step: int) -> void:
	# two brown pigtails with red bows
	var hair := Color("6a3a22")
	for side in [-1, 1]:
		cv.ellipse(side * 10, 0, 2.6, 4.5, hair, true, 0.4)
		cv.ellipse(side * 11, 5, 2.0, 3.0, hair, true, 0.4)
	_skull(cv, bone, 0.2)
	cv.ellipse(0, -5, 8.4, 5.5, hair, true, 0.4, -3)
	for x in range(-7, 8, 3):
		cv.put(x, -2, hair.darkened(0.1))  # a bit of fringe
	var red := Color("e8202a")
	for side in [-1, 1]:
		cv.poly(_flip([Vector2(-8, -4), Vector2(-11, -6), Vector2(-11, -2)], side), red, true)
		cv.poly(_flip([Vector2(-8, -4), Vector2(-5, -6), Vector2(-5, -2)], side), red, true)
		cv.put(-8 * side, -4, red.darkened(0.3))
	_face(cv, eye, step, "veins", 2.6)
	for q in [Vector2i(-6, 3), Vector2i(-5, 4), Vector2i(5, 3), Vector2i(6, 4)]:
		cv.put(q.x, q.y, bone.darkened(0.3))  # freckles


static func _bro(cv: Canvas, bone: Color, eye: Color, step: int) -> void:
	_skull(cv, bone, 0.2)
	# a red cap on backwards, with a messy orange tuft poking out the front
	var red := Color("d8302e")
	cv.ellipse(0, -4.5, 8.6, 6.0, red, true, 0.1, -3)
	cv.box(-12, -4, -7, -3, red.darkened(0.25), true)  # the peak, round the back
	cv.box(-8, -3, 8, -3, red.darkened(0.15), false)
	cv.put(0, -10, Color("f4f0ea"))
	var tuft := Color("f08a30")
	for q in [Vector2i(2, -3), Vector2i(3, -2), Vector2i(4, -3), Vector2i(5, -2), Vector2i(6, -3), Vector2i(4, -1)]:
		cv.put(q.x, q.y, tuft)
	_face(cv, eye, step, "veins", 2.6)
	# a plaster on his cheek
	cv.box(-7, 3, -5, 4, Color("f2c8a0"), false)
	cv.put(-6, 3, Color("d8a880"))


static func _mom(cv: Canvas, bone: Color, eye: Color, step: int) -> void:
	_skull(cv, bone, 0.2)
	# a round purple bun of curls with a pink flower
	var purple := Color("9a5ad8")
	cv.ellipse(0, -5, 8.8, 5.5, purple, true, 0.2, -3)
	cv.ellipse(0, -12, 5.2, 4.2, purple, true, 0.2)
	var curl := purple.darkened(0.35)
	for q in [Vector2i(-6, -6), Vector2i(-2, -7), Vector2i(3, -6), Vector2i(6, -5), Vector2i(-3, -13), Vector2i(1, -14), Vector2i(2, -11)]:
		cv.put(q.x, q.y, curl)
		cv.put(q.x + 1, q.y + 1, curl)
	var pink := Color("ff7ab0")
	for d in [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)]:
		cv.put(6 + d.x, -10 + d.y, pink)
	cv.put(6, -10, Color("ffe14d"))
	_face(cv, eye, step, "veins", 2.6)
	# a pearl necklace
	for x in range(-5, 6, 2):
		cv.put(x, 8, Color("f8f4ff"))


static func _dad(cv: Canvas, bone: Color, eye: Color, step: int) -> void:
	# brown tufts of hair over the ears
	var hair := Color("7a4e2a")
	for side in [-1, 1]:
		cv.ellipse(side * 8, -2, 2.0, 3.2, hair, true, 0.5)
	_skull(cv, bone, 0.2)
	_face(cv, eye, step, "veins", 2.6)
	# sleepy eyelids over the top of the eyes
	for side in [-1, 1]:
		var sx: int = side * 3 + step
		for x in range(-2, 3):
			cv.put(sx + x, -1, bone.darkened(0.12))
			cv.put(sx + x, 0, bone.darkened(0.22))
	# a big bushy moustache
	var tash := Color("7a4e2a")
	cv.poly([Vector2(-5.5, 5.5), Vector2(-1, 3.8), Vector2(1, 3.8), Vector2(5.5, 5.5), Vector2(4, 6.6),
		Vector2(0, 5.4), Vector2(-4, 6.6)], tash, true, 0.5)
	# a shiny bald head
	cv.put(-3, -7, bone.lightened(0.5))
	cv.put(-2, -8, bone.lightened(0.5))


static func _donut(cv: Canvas, eye: Color, step: int) -> void:
	var dough := Color("e8dcc8")
	cv.ellipse(0, 0, 9.6, 9.6, dough, true, 0.25)
	# pink icing with a wavy edge
	var pink := Color("e88090")
	for y in range(-10, 11):
		for x in range(-10, 11):
			var q := Vector2(x, y)
			var edge := 8.2 + 0.7 * sin(q.angle() * 6.0)
			if q.length() <= edge:
				cv.put(x, y, cv.lit(pink, q / 9.6, x, y, 0.1))
	cv.ellipse(0, 1.5, 3.1, 3.1, Color("a87848"), true)
	for q in [Vector3(-6, -5, 0), Vector3(-1, -7, 1), Vector3(3, -7, 0), Vector3(7, -3, 1),
			Vector3(-8, 1, 1), Vector3(6, 3, 0), Vector3(-6, 5, 0), Vector3(4, 6, 1), Vector3(-3, 8, 0)]:
		cv.put(int(q.x), int(q.y), Color("f5e070"))
		cv.put(int(q.x) + int(q.z == 0), int(q.y) + int(q.z), Color("e0c850"))
	for q in [Vector2i(-4, -7), Vector2i(5, -6), Vector2i(-8, -2), Vector2i(8, 0), Vector2i(-5, 7), Vector2i(2, 8), Vector2i(7, 5)]:
		cv.put(q.x, q.y, Color("4aa0e0"))
	# face: ring eyes, a nose in the hole, and teeth
	for side in [-1, 1]:
		var ex: int = side * 4 + step
		cv.ellipse(ex, -2, 2.3, 2.3, DARK, false)
		cv.put(ex, -2, eye)
		cv.put(ex - 1, -3, Color(1, 1, 1, 0.8))
	cv.put(step, 0, DARK)
	for x in range(-1, 2):
		cv.put(step + x, 1, DARK)
	for x in range(-2, 3):
		cv.put(step + x, 2, DARK)
	for x in [-2, 0, 2]:
		cv.put(x, 6, DARK)
		cv.put(x, 7, DARK)


# --- The Meme Pack ---------------------------------------------------
static func _troll(cv: Canvas, bone: Color, eye: Color, step: int) -> void:
	_skull(cv, bone, 0.15)
	var line := bone.darkened(0.45)
	# raised brows and sly squinting eyes
	for side in [-1, 1]:
		var sx: int = side * 3 + step
		cv.line([Vector2(sx - 2, -5), Vector2(sx - 1, -6), Vector2(sx + 1, -6), Vector2(sx + 2, -5)], line)
		cv.line([Vector2(sx - 2, -2), Vector2(sx - 1, -3), Vector2(sx + 1, -3), Vector2(sx + 2, -2)], DARK)
		cv.box(sx - 1, -2, sx + 1, -2, Color("fbfaf4"), false)
		cv.put(sx + 1, -2, eye)
		cv.put(sx, -2, eye)
		cv.line([Vector2(sx - 1, -1), Vector2(sx + 1, -1)], line)
	cv.put(step, 0, line)
	# the huge grin, right across the face, corners curling up
	cv.poly([Vector2(-8.5, -0.5), Vector2(-5, 1.5), Vector2(5, 1.5), Vector2(8.5, -0.5), Vector2(7, 4.5),
		Vector2(3, 7.5), Vector2(-3, 7.5), Vector2(-7, 4.5)], DARK, false)
	for x in range(-6, 7):
		if posmod(x, 2) == 0:
			cv.box(x, 2, x, 3, Color("fbfaf4"), false)
	for x in range(-4, 5):
		if posmod(x, 2) == 0:
			cv.box(x, 5, x, 6, Color("e8e4d8"), false)
	for side in [-1, 1]:
		cv.line([Vector2(side * 9, -1), Vector2(side * 9, 1)], line)


static func _doge(cv: Canvas, bone: Color, eye: Color, step: int) -> void:
	var cream := Color("f8ead0")
	# pointy ears
	for side in [-1, 1]:
		cv.poly(_flip([Vector2(-8.5, -3), Vector2(-7.5, -13), Vector2(-1.5, -7)], side), bone.darkened(0.08), true)
		cv.poly(_flip([Vector2(-7, -5), Vector2(-6.8, -10.5), Vector2(-3.5, -7.5)], side), Color("f0b8a0"), false)
	cv.ellipse(0, -1, 9.0, 8.5, bone, true, 0.3)
	# a cream muzzle, cheeks and eyebrow dots
	cv.ellipse(step * 0.5, 3.5, 5.5, 4.0, cream, true, 0.1)
	for side in [-1, 1]:
		cv.ellipse(side * 6.5, 2, 1.8, 2.2, cream, true)
		cv.box(side * 3 + step - 1, -5, side * 3 + step, -5, cream, false)
	# side-eye: the eyes look off to the side
	for side in [-1, 1]:
		var sx: int = side * 3 + step
		cv.box(sx - 1, -2, sx + 1, -1, Color("fbfaf4"), false)
		cv.box(sx + 1, -2, sx + 1, -1, eye, false)
		cv.put(sx, -2, eye)
	cv.box(step - 1, 1, step + 1, 2, DARK, false)
	cv.put(step, 2, DARK)
	cv.line([Vector2(step, 3), Vector2(step, 4)], DARK)
	cv.line([Vector2(step - 3, 5), Vector2(step - 1, 5)], DARK)
	cv.line([Vector2(step + 1, 5), Vector2(step + 3, 5)], DARK)


static func _sponge(cv: Canvas, bone: Color, eye: Color, step: int) -> void:
	# a square sponge with holes
	cv.box(-8, -9, 8, 6, bone, true, 0.25)
	var hole := bone.darkened(0.3)
	for q in [Vector2i(-6, -7), Vector2i(5, -7), Vector2i(-1, -8), Vector2i(-7, 4), Vector2i(6, 3),
			Vector2i(-6, -3), Vector2i(7, -2), Vector2i(4, 5)]:
		cv.put(q.x, q.y, hole)
		cv.put(q.x + 1, q.y, hole.darkened(0.1))
		cv.put(q.x, q.y + 1, hole.darkened(0.1))
	# a white shirt and a red tie
	for x in range(-8, 9):
		cv.put(x, 7, Color("f4f0e6"))
	cv.box(-1, 7, 1, 7, Color("d8302e"), false)
	cv.put(0, 8, Color("d8302e"))
	cv.put(0, 9, Color("a82020"))
	# mocking eyes: one rolled up, one half shut
	for side in [-1, 1]:
		var sx: int = side * 3 + step
		cv.ellipse(sx, -3, 2.4, 2.8, Color("fbfaf4"), false)
		var up := -1 if side < 0 else 0
		cv.box(sx - 1 + side, -4 + up * 2, sx + side, -3 + up * 2, eye, false)
		cv.put(sx + side, -3 + up * 2, DARK)
		for x in [-2, 0, 2]:
			cv.put(sx + x, -7, DARK)
	for x in range(1 + step, 6 + step):
		cv.put(x, -5, bone.darkened(0.15))
		cv.put(x, -4, bone.darkened(0.15))
		cv.put(x, -3, bone.darkened(0.35))
	# a long nose, a crooked mouth, buck teeth and a tongue out
	cv.box(step - 1, -1, step + 1, 1, bone.lightened(0.1), true)
	cv.line([Vector2(-6, 2), Vector2(-3, 4), Vector2(1, 4), Vector2(5, 2)], DARK)
	cv.box(-2, 5, -1, 5, Color("fbfaf4"), false)
	cv.box(0, 5, 1, 5, Color("fbfaf4"), false)
	cv.box(2, 5, 3, 6, Color("ff7a8a"), false)


static func _chill(cv: Canvas, bone: Color, eye: Color, step: int) -> void:
	# a grey jumper
	var grey := Color("9aa0aa")
	cv.poly([Vector2(-7.5, 6), Vector2(7.5, 6), Vector2(9.5, 10.5), Vector2(-9.5, 10.5)], grey, true, 0.4)
	for x in range(-5, 6):
		cv.put(x, 6, grey.lightened(0.15) if posmod(x, 2) == 0 else grey)
	# floppy ears
	for side in [-1, 1]:
		cv.ellipse(side * 8.5, 0, 2.4, 5.0, bone.darkened(0.4), true, 0.3)
	cv.ellipse(0, -1.5, 8.0, 7.8, bone, true, 0.25)
	cv.ellipse(step * 0.5, 3, 4.5, 3.0, bone.lightened(0.25), true)
	# sleepy half-shut eyes
	for side in [-1, 1]:
		var sx: int = side * 3 + step
		cv.box(sx - 1, -1, sx + 1, -1, bone.darkened(0.45), false)
		cv.box(sx - 1, 0, sx + 1, 0, Color("fbfaf4"), false)
		cv.put(sx, 0, eye)
	cv.box(step - 1, 1, step + 1, 1, DARK, false)
	cv.put(step, 2, DARK)
	# a little smirk
	cv.line([Vector2(step - 2, 4), Vector2(step + 1, 4), Vector2(step + 3, 3)], DARK)


static func _rick(cv: Canvas, bone: Color, eye: Color, step: int, face: int) -> void:
	var m := 1 if face >= 0 else -1
	# a microphone held up
	cv.line(_flip([Vector2(9, 9), Vector2(11, 4)], m), Color("2a2a30"))
	cv.ellipse(11.5 * m, 2.5, 1.8, 1.8, Color("8a8f9a"), true)
	_skull(cv, bone)
	# a big ginger-brown quiff and sideburns
	var hair := Color("9a5a2a")
	cv.ellipse(0, -6, 8.6, 4.5, hair, true, 0.4, -4)
	cv.poly(_flip([Vector2(-8, -6), Vector2(-5, -11), Vector2(0, -13.5), Vector2(5, -13), Vector2(8.5, -10),
		Vector2(6, -9.5), Vector2(8, -7), Vector2(3, -8.5), Vector2(-2, -7)], m), hair.lightened(0.1), true, 0.4)
	for q in [Vector2(-3, -10), Vector2(-2, -11), Vector2(2, -11), Vector2(3, -12), Vector2(5, -10)]:
		cv.put(int(q.x) * m, int(q.y), hair.darkened(0.25))
	for side in [-1, 1]:
		cv.box(side * 8, -3, side * 8, 1, hair, true)
	# a wavy hairline with a curl falling on the forehead
	for x in range(-6, 7):
		if posmod(x, 3) == 1:
			cv.put(x, -3, hair.darkened(0.1))
	cv.put(2 * (1 if face >= 0 else -1), -2, hair.darkened(0.15))
	_face(cv, eye, step)
	# a dark coat collar over a white shirt
	var coat := Color("3a3440")
	for side in [-1, 1]:
		cv.poly(_flip([Vector2(-9, 7.5), Vector2(-3, 7.5), Vector2(-0.5, 10.5), Vector2(-8, 10.5)], side), coat, true)
	cv.box(-1, 8, 1, 9, Color("f4f0e6"), false)


static func _squid(cv: Canvas, bone: Color, eye: Color, step: int) -> void:
	# a tall head on a huge square jaw
	cv.ellipse(0, -3, 7.5, 8.0, bone, true, 0.15)
	cv.box(-7, 0, 7, 8, bone, true, 0.15)
	var shade := bone.darkened(0.3)
	for x in range(-6, 7):
		cv.darken(x, 8, 0.2)
	cv.put(0, 7, shade)
	cv.put(0, 8, shade)
	for side in [-1, 1]:
		cv.line([Vector2(side * 6, 2), Vector2(side * 5, 5)], shade)
	# a heavy brow and steely eyes
	for x in range(-6, 7):
		cv.put(x + step, -3, bone.darkened(0.45))
	for side in [-1, 1]:
		var sx: int = side * 4 + step
		cv.box(sx - 2, -2, sx + 1, 0, Color("f8f4e0"), false)
		cv.box(sx - side, -2, sx - side, 0, eye, false)
		for x in range(sx - 2, sx + 2):
			cv.put(x, -2, bone.darkened(0.2))  # cool half-shut lids
	# a big strong nose and a cool smile
	for y in range(-2, 4):
		var w := 1 + int(y >= 1)
		for x in range(-w, w + 1):
			cv.put(step + x, y, bone.lightened(0.18) if x <= 0 else bone.darkened(0.12))
		cv.put(step + w + 1, y, shade)
	cv.box(step - 2, 4, step + 2, 4, shade, false)
	cv.line([Vector2(-4, 5), Vector2(-3, 6), Vector2(3, 6), Vector2(4, 5)], bone.darkened(0.5))


static func _pika(cv: Canvas, bone: Color, eye: Color, step: int) -> void:
	# long ears with black tips
	for side in [-1, 1]:
		cv.poly(_flip([Vector2(-2.5, -6.5), Vector2(-7, -4.5), Vector2(-9.5, -11), Vector2(-11, -17.5),
			Vector2(-6.5, -11)], side), bone, true, 0.1)
	for y in range(-19, -13):
		for x in range(-13, 14):
			if cv.has_px(x, y):
				cv.put(x, y, Color("2a2018"))
	cv.ellipse(0, -0.5, 9.0, 8.0, bone, true, 0.15)
	# round shocked eyes, red cheeks and a big open mouth
	for side in [-1, 1]:
		var sx: int = side * 4 + step
		cv.ellipse(sx, -2, 1.6, 1.9, eye, false)
		cv.put(sx - 1, -3, Color.WHITE)
		cv.ellipse(side * 6.5, 2.5, 1.8, 1.6, Color("e8402a"), true)
	cv.put(step, 0, DARK)
	cv.ellipse(step, 4.5, 2.0, 2.4, Color("5a1018"), false)
	cv.put(step, 5, Color("ff7a8a"))
	cv.put(step, 6, Color("ff7a8a"))


static func _pepe(cv: Canvas, bone: Color, eye: Color, step: int) -> void:
	# a blue t-shirt
	cv.box(-6, 7, 6, 9, Color("3a6ad8"), true, 0.2)
	# a wide frog head with big eyes on top
	cv.ellipse(0, 0.5, 10.0, 7.5, bone, true, 0.2)
	for side in [-1, 1]:
		var sx: int = side * 4 + step
		cv.ellipse(sx, -5.5, 3.8, 3.4, bone, true, 0.1)
		cv.ellipse(sx, -5, 2.9, 2.4, Color("fbfaf4"), true)
		# droopy lids over the top half
		for x in range(sx - 3, sx + 4):
			cv.put(x, -7, bone.darkened(0.15))
			if cv.get_px(x, -6) != Color(0, 0, 0, 0) and absi(x - sx) <= 2:
				cv.put(x, -6, bone.darkened(0.3))
		cv.box(sx + side * 0, -5, sx + 1, -4, eye, false)
		cv.put(sx, -5, eye.lightened(0.4))
	# big brown-red lips
	var lips := Color("b8553a")
	cv.poly([Vector2(-7.5, 2.5), Vector2(7.5, 2.5), Vector2(5.5, 5.5), Vector2(-5.5, 5.5)], lips, true)
	for x in range(-6, 7):
		cv.put(x, 4, lips.darkened(0.4))


# --- The Space Pack --------------------------------------------------
static func _astronaut(cv: Canvas, bone: Color, eye: Color, step: int, face: int) -> void:
	var m := 1 if face >= 0 else -1
	# a little antenna on the helmet
	cv.line(_flip([Vector2(-6, -9), Vector2(-8, -14)], m), Color("8a94a8"))
	cv.put(-8 * m, -15, Color("ff4040"))
	# a round white helmet
	var white := Color("eef2f8")
	cv.ellipse(0, -1, 10.5, 10.5, white, true, 0.1)
	cv.box(-6, 8, 6, 10, white.darkened(0.12), true)
	cv.box(-6, 8, 6, 8, Color("ff8c2a"), false)
	# the skull behind the glass, tinted blue
	_skull(cv, bone, 0.2)
	_face(cv, eye, step)
	for y in range(-10, 9):
		for x in range(-9, 10):
			var q := Vector2(x, (y + 1.0) * 1.05)
			if q.length() < 8.3 and cv.has_px(x, y):
				cv.put(x, y, cv.get_px(x, y).lerp(Color("7ab8ff"), 0.22))
	# the rim of the visor, and a shine on the glass
	for k in 40:
		var a := TAU * k / 40.0
		cv.put(roundi(cos(a) * 8.6), roundi(sin(a) * 8.6 - 1.0), Color("b0b8c8"))
	cv.line([Vector2(-5, -6), Vector2(-3, -8)], Color(1, 1, 1, 0.85))
	cv.line([Vector2(-6, -4), Vector2(-6, -4)], Color(1, 1, 1, 0.85))


static func _moon_rock(cv: Canvas, bone: Color, eye: Color, step: int) -> void:
	_skull(cv, bone, 0.6)
	# craters, dark in the middle with a bright rim at the bottom right
	for q in [Vector3(-5, -6, 2.0), Vector3(3, -8, 1.4), Vector3(6, -4, 1.6), Vector3(-7, 0, 1.2), Vector3(0, -5, 1.0)]:
		cv.ellipse(q.x, q.y, q.z, q.z, bone.darkened(0.28), false)
		cv.put(int(q.x + q.z * 0.7), int(q.y + q.z * 0.7), bone.lightened(0.25))
	_face(cv, eye, step)
	# a little flag stuck in the top
	cv.line([Vector2(2, -9), Vector2(2, -15)], Color("c8ccd8"))
	cv.box(3, -15, 6, -13, Color("e8402a"), false)
	cv.box(3, -14, 6, -14, Color("f4f0ea"), false)


static func _green_alien(cv: Canvas, bone: Color, eye: Color, step: int) -> void:
	# two wobbly antennae with glowing balls
	for side in [-1, 1]:
		cv.line(_flip([Vector2(-3, -8), Vector2(-5, -12), Vector2(-4, -15)], side), bone.darkened(0.25))
		cv.ellipse(-4.0 * side, -16.5, 1.6, 1.6, Color("ffe14d"), true)
	_skull(cv, bone, 0.25)
	# spots on the head
	for q in [Vector2i(-5, -6), Vector2i(4, -7), Vector2i(6, -2), Vector2i(-7, -2)]:
		cv.put(q.x, q.y, bone.darkened(0.2))
		cv.put(q.x + 1, q.y, bone.darkened(0.15))
	_face(cv, eye, step, "big", 2.4, bone)
	# a silly grin
	cv.line([Vector2(-3, 5), Vector2(-2, 6), Vector2(2, 6), Vector2(3, 5)], DARK)


static func _rocket(cv: Canvas, bone: Color, eye: Color, step: int) -> void:
	var red := Color("e8402a")
	# fins on each side
	for side in [-1, 1]:
		cv.poly(_flip([Vector2(-7, 1), Vector2(-12, 5), Vector2(-12, 9), Vector2(-6, 6)], side), red, true)
	_skull(cv, bone, 0.2)
	# a pointy nose cone with a white band and a round window
	cv.poly([Vector2(-7.5, -6), Vector2(7.5, -6), Vector2(4.5, -12), Vector2(0, -17), Vector2(-4.5, -12)], red, true, 0.1)
	for x in range(-6, 7):
		cv.put(x, -8, Color("f4f0ea"))
	cv.ellipse(0, -12, 1.6, 1.6, Color("6ec8ff"), true)
	for x in range(-7, 8):
		cv.put(x, -5, bone.darkened(0.35))
	_face(cv, eye, step)
	# a puff of fire under the chin
	for q in [Vector2i(-2, 9), Vector2i(0, 9), Vector2i(2, 9), Vector2i(-1, 10), Vector2i(1, 10), Vector2i(0, 11)]:
		cv.put(q.x, q.y, Color("ffb020") if q.y < 10 else Color("ffe14d"))


static func _saturn_ring(cv: Canvas, front: bool) -> void:
	for k in 90:
		var t := TAU * k / 90.0
		if (sin(t) > 0.0) != front:
			continue
		var q := Vector2(cos(t) * 14.0, sin(t) * 3.4).rotated(-0.22) + Vector2(0, 0)
		var col := Color("e8c88a") if fmod(k, 6.0) < 4.0 else Color("c89a5a")
		cv.put(roundi(q.x), roundi(q.y), col)
		cv.put(roundi(q.x), roundi(q.y) + 1, col.darkened(0.25))


static func _saturn(cv: Canvas, bone: Color, eye: Color, step: int) -> void:
	_saturn_ring(cv, false)
	_skull(cv, bone, 0.15)
	# bands round the planet
	for y in [-7, -4, -1]:
		for x in range(-8, 9):
			cv.darken(x, y, 0.15)
	_face(cv, eye, step)
	_saturn_ring(cv, true)


static func _comet(cv: Canvas, bone: Color, eye: Color, step: int, face: int) -> void:
	var m := 1 if face >= 0 else -1
	# a blazing tail streaming out behind
	cv.poly(_flip([Vector2(-4, -9), Vector2(-13, -10), Vector2(-17, -6), Vector2(-14, -3), Vector2(-18, 0),
		Vector2(-13, 3), Vector2(-15, 7), Vector2(-5, 6)], m), Color("ff8c2a"), false)
	cv.poly(_flip([Vector2(-5, -6), Vector2(-13, -6), Vector2(-15, -2), Vector2(-12, 1), Vector2(-14, 4),
		Vector2(-5, 3)], m), Color("ffd040"), false)
	cv.poly(_flip([Vector2(-6, -3), Vector2(-11, -2), Vector2(-9, 1), Vector2(-6, 1)], m), Color("fff4c0"), false)
	_skull(cv, bone, 0.4)
	# icy sparkles
	for q in [Vector2i(3, -7), Vector2i(-2, -8), Vector2i(6, -3)]:
		cv.put(q.x, q.y, Color("ffffff"))
	_face(cv, eye, step)


static func _galaxy(cv: Canvas, bone: Color, eye: Color, step: int) -> void:
	_skull(cv, bone, 0.1)
	# a swirl of pink and blue clouds
	for y in range(-10, 8):
		for x in range(-9, 10):
			if not cv.has_px(x, y):
				continue
			var q := Vector2(x, y + 1.5)
			var swirl := sin(q.angle() * 2.0 + q.length() * 0.55)
			if swirl > 0.55:
				cv.put(x, y, cv.get_px(x, y).lerp(Color("e04ce8"), 0.45))
			elif swirl < -0.7:
				cv.put(x, y, cv.get_px(x, y).lerp(Color("3a8aff"), 0.4))
	# stars
	for q in [Vector2i(-6, -6), Vector2i(4, -8), Vector2i(7, -3), Vector2i(-3, -3), Vector2i(1, -6),
			Vector2i(-7, 2), Vector2i(6, 3), Vector2i(-1, -9)]:
		cv.put(q.x, q.y, Color("ffffff") if (q.x + q.y) % 2 == 0 else Color("ffe9a0"))
	_face(cv, eye, step)


static func _ultimate_alien(cv: Canvas, bone: Color, eye: Color, step: int) -> void:
	# a silver collar
	cv.box(-7, 7, 7, 9, Color("c8ccd8"), true)
	for x in range(-6, 7, 3):
		cv.put(x, 8, Color("39e6ff"))
	# a huge head, with a brain showing through the top
	cv.ellipse(0, -3.5, 9.5, 10.0, bone, true, 0.15)
	cv.ellipse(0, 3.5, 5.5, 4.5, bone, true, 0.15)
	var brain := Color("c8a0ff")
	cv.ellipse(0, -9, 6.5, 4.0, brain, true, 0.2, -6)
	for q in [Vector2i(-4, -10), Vector2i(-1, -11), Vector2i(2, -10), Vector2i(4, -8), Vector2i(-2, -8), Vector2i(1, -12)]:
		cv.put(q.x, q.y, brain.darkened(0.3))
		cv.put(q.x + 1, q.y, brain.darkened(0.3))
	for x in range(-6, 7):
		cv.put(x, -5, bone.lightened(0.25))
	# big slanted black eyes with a glow
	for side in [-1, 1]:
		var sx: float = side * 3.8 + step
		cv.poly([Vector2(sx - side * 3.0, -2.5), Vector2(sx + side * 2.5, -3), Vector2(sx + side * 2.0, 1.5),
			Vector2(sx - side * 1.5, 1.0)], Color("0b0a14"), false)
		cv.put(int(sx) - side, -1, eye)
		cv.put(int(sx), -1, eye.lightened(0.4))
	# a tiny mouth
	cv.line([Vector2(step - 1, 5), Vector2(step + 1, 5)], DARK)


# --- The Robot Pack --------------------------------------------------
static func _bot_head(cv: Canvas, col: Color, x0: int, y0: int, x1: int, y1: int, rough: float = 0.1) -> void:
	cv.box(x0, y0, x1, y1, col, true, rough)
	# rounded corners
	for q in [Vector2i(x0, y0), Vector2i(x1, y0), Vector2i(x0, y1), Vector2i(x1, y1)]:
		cv.cells.erase(q)


static func _tin_can(cv: Canvas, bone: Color, eye: Color, step: int) -> void:
	_bot_head(cv, bone, -8, -9, 8, 7, 0.15)
	for x in range(-8, 9):
		cv.put(x, -9, bone.lightened(0.2))
		cv.put(x, -6, bone.darkened(0.2))
		cv.put(x, 4, bone.darkened(0.2))
	for x in [-6, -2, 2, 6]:
		cv.put(x, -7, Color("5a606e"))  # rivets
	# square eyes and a grille mouth
	for side in [-1, 1]:
		var sx: int = side * 4 + step
		cv.box(sx - 2, -4, sx + 1, -1, DARK, false)
		cv.box(sx - 1, -3, sx, -2, eye, false)
		cv.put(sx - 1, -3, eye.lightened(0.5))
	for x in range(-4, 5):
		cv.put(x + step, 1, DARK if posmod(x, 2) == 0 else bone.darkened(0.3))
		cv.put(x + step, 2, DARK if posmod(x, 2) == 0 else bone.darkened(0.3))


static func _toaster(cv: Canvas, bone: Color, eye: Color, step: int) -> void:
	# two slices of toast popping out
	var toast := Color("d89a50")
	for x0 in [-6, 1]:
		cv.box(x0, -14, x0 + 4, -8, toast, true, 0.4)
		for x in range(x0, x0 + 5):
			cv.put(x, -14, Color("8a5a2a"))
	_bot_head(cv, bone, -9, -8, 9, 7, 0.05)
	for x0 in [-7, 0]:
		cv.box(x0, -8, x0 + 6, -8, DARK, false)
	# a shine down the chrome and a lever on the side
	for y in range(-6, 5):
		cv.put(-7, y, bone.lightened(0.35))
	cv.box(9, -2, 10, -1, Color("2a2a30"), false)
	_face(cv, eye, step)


static func _retro_bot(cv: Canvas, bone: Color, eye: Color, step: int) -> void:
	# an antenna with a red ball
	cv.line([Vector2(0, -9), Vector2(0, -13)], Color("8a94a8"))
	cv.ellipse(0, -14.5, 1.7, 1.7, Color("ff4040"), true)
	# ear bolts
	for side in [-1, 1]:
		cv.box(side * 10 - 1, -3, side * 10, 1, Color("8a94a8"), true)
	_bot_head(cv, bone, -9, -9, 9, 7, 0.1)
	# round eyes and a grid mouth
	for side in [-1, 1]:
		var sx: int = side * 4 + step
		cv.ellipse(sx, -3, 2.6, 2.6, Color("f4f0ea"), false)
		cv.ellipse(sx, -3, 1.4, 1.4, eye, false)
		cv.put(sx, -3, DARK)
	cv.box(-4 + step, 2, 4 + step, 4, Color("2a2a30"), false)
	for x in range(-3, 4, 2):
		cv.put(x + step, 3, Color("7cff6b"))


static func _cyborg(cv: Canvas, bone: Color, eye: Color, step: int) -> void:
	_skull(cv, bone, 0.25)
	_face(cv, eye, step)
	# a metal plate over the right half, with a red laser eye
	var steel := Color("8a92a2")
	for y in range(-10, 8):
		for x in range(1, 10):
			if cv.has_px(x, y) and cv.get_px(x, y) != DARK:
				cv.put(x, y, cv.lit(steel, Vector2(x / 8.0, (y + 1.5) / 8.0), x, y, 0.05))
	for y in range(-9, 8):
		cv.put(1, y, Color("5a606e"))
	for q in [Vector2i(3, -7), Vector2i(7, -5), Vector2i(7, 3)]:
		cv.put(q.x, q.y, Color("4a4e5a"))
	var sx := 3 + step
	cv.box(sx - 1, 0, sx + 1, 2, Color("ff2a2a"), false)
	cv.put(sx, 1, Color("ffd0d0"))
	cv.line([Vector2(sx + 2, 1), Vector2(sx + 4, 1)], Color(1, 0.2, 0.2, 0.6))


static func _wind_up(cv: Canvas, bone: Color, eye: Color, step: int, face: int) -> void:
	var m := 1 if face >= 0 else -1
	# a wind-up key in the back of the head
	var gold := Color("ffc928")
	cv.line(_flip([Vector2(-9, -2), Vector2(-12, -2)], m), gold.darkened(0.3))
	cv.ellipse(-13.5 * m, -4.5, 1.6, 2.4, gold, true)
	cv.ellipse(-13.5 * m, 0.5, 1.6, 2.4, gold, true)
	_bot_head(cv, bone, -9, -9, 9, 7, 0.1)
	for x in range(-9, 10):
		cv.put(x, -9, bone.lightened(0.2))
	for y in range(-8, 7, 3):
		cv.put(-9, y, bone.darkened(0.3))
		cv.put(9, y, bone.darkened(0.3))
	# button eyes, rosy cheeks and a happy smile
	for side in [-1, 1]:
		var sx: int = side * 4 + step
		cv.ellipse(sx, -3, 2.0, 2.0, DARK, false)
		cv.put(sx, -3, eye)
		cv.put(sx - 1, -4, Color(1, 1, 1, 0.8))
		cv.box(side * 6 - 1, 1, side * 6, 1, Color("ff7a8a"), false)
	cv.line([Vector2(step - 3, 2), Vector2(step - 2, 3), Vector2(step + 2, 3), Vector2(step + 3, 2)], DARK)


static func _mech_pilot(cv: Canvas, bone: Color, eye: Color, step: int, face: int) -> void:
	var m := 1 if face >= 0 else -1
	_skull(cv, bone, 0.2)
	# a red pilot helmet with a white stripe
	var red := Color("d03030")
	cv.ellipse(0, -2.5, 9.2, 8.6, red, true, 0.1, -2)
	cv.box(-10, -3, -8, 3, red.darkened(0.15), true)
	cv.box(8, -3, 10, 3, red.darkened(0.15), true)
	for y in range(-11, -2):
		cv.put(0, y, Color("f4f0ea"))
	# goggles pushed up on the helmet
	for side in [-1, 1]:
		cv.ellipse(side * 3.5, -6, 2.2, 1.8, Color("39e6ff"), true)
	cv.line([Vector2(-8, -6), Vector2(8, -6)], Color("2a2a30"))
	for side in [-1, 1]:
		cv.ellipse(side * 3.5, -6, 2.0, 1.6, Color("39e6ff"), true)
	_face(cv, eye, step)
	# a microphone on the headset
	cv.line(_flip([Vector2(9, 2), Vector2(7, 6), Vector2(4, 7)], m), Color("2a2a30"))
	cv.put(3 * m, 7, Color("5a606e"))


static func _mega_bot(cv: Canvas, bone: Color, eye: Color, step: int) -> void:
	var gold := Color("ffc928")
	# a golden V crest
	for side in [-1, 1]:
		cv.poly(_flip([Vector2(-1, -9), Vector2(-9, -17), Vector2(-7, -18), Vector2(1, -11)], side), gold, true)
	# a big armoured head with cheek guards
	_bot_head(cv, bone, -9, -10, 9, 3, 0.1)
	cv.poly([Vector2(-8, 3), Vector2(8, 3), Vector2(5, 9), Vector2(-5, 9)], bone.darkened(0.1), true)
	cv.box(-2, -10, 2, -8, Color("e8402a"), true)
	# a glowing visor strip
	cv.box(-8, -4, 8, -1, DARK, false)
	for x in range(-7, 8):
		cv.put(x, -3, eye)
		cv.put(x, -2, eye.darkened(0.3))
	cv.put(-5 + step * 2, -3, eye.lightened(0.6))
	cv.put(-4 + step * 2, -3, eye.lightened(0.6))
	# a mouth plate with vents
	for x in [-3, -1, 1, 3]:
		cv.box(x, 4, x, 6, Color("2a2a30"), false)


static func _gigatron(cv: Canvas, bone: Color, eye: Color, step: int) -> void:
	# jets on both sides, with flames
	var steel := Color("8a92a2")
	for side in [-1, 1]:
		cv.box(side * 11 - 2, -5, side * 11 + 2, 5, steel, true, 0.1)
		cv.box(side * 11 - 2, 5, side * 11 + 2, 6, Color("3a3e48"), false)
		cv.box(side * 11 - 1, 7, side * 11 + 1, 8, Color("ff8c2a"), false)
		cv.put(side * 11, 9, Color("ffe14d"))
		cv.put(side * 11, 10, Color("ffe14d"))
	# a tall chrome head with a blue faceplate
	_bot_head(cv, bone, -8, -11, 8, 8, 0.05)
	for y in range(-10, 7):
		cv.put(-6, y, bone.lightened(0.35))
	var blue := Color("2a5ad8")
	cv.box(-6, -5, 6, 5, blue, true)
	# antenna fins
	for side in [-1, 1]:
		cv.poly(_flip([Vector2(-5, -11), Vector2(-7, -16), Vector2(-3, -11)], side), Color("ffc928"), true)
	# a mean visor, and a light in the forehead
	cv.box(-5 + step, -3, 5 + step, -1, DARK, false)
	for side in [-1, 1]:
		var sx: int = side * 3 + step
		cv.box(sx - 1, -2, sx + 1, -2, eye, false)
		cv.put(sx, -2, eye.lightened(0.5))
	cv.ellipse(0, -8, 1.3, 1.3, Color("39e6ff"), true)
	for x in range(-4, 5):
		cv.put(x + step, 2, Color("9ab8ff") if posmod(x, 2) == 0 else blue.darkened(0.4))


# --- The Dino Pack ---------------------------------------------------
static func _dino_egg(cv: Canvas, bone: Color, eye: Color, step: int) -> void:
	_skull(cv, bone, 0.2)
	_face(cv, eye, step)
	var shell := Color("f4ecd4")
	var spot := Color("8ac860")
	# the top of the shell, on like a hat
	cv.ellipse(0, -8, 8.2, 4.6, shell, true, 0.1, -6)
	for x in range(-8, 9):
		cv.put(x, -6 + int(posmod(x, 4) == 1) - int(posmod(x, 4) == 3), shell.darkened(0.1))
	# the bottom of the shell, round the jaw, with a zigzag edge
	cv.ellipse(0, 5, 9.5, 5.5, shell, true, 0.1, 99, 3)
	for x in range(-9, 10):
		if posmod(x, 2) == 0:
			cv.put(x, 2, shell)
	for q in [Vector2i(-6, -9), Vector2i(3, -10), Vector2i(-6, 6), Vector2i(1, 8), Vector2i(6, 5)]:
		cv.put(q.x, q.y, spot)
		cv.put(q.x + 1, q.y, spot.darkened(0.15))


static func _stegosaurus(cv: Canvas, bone: Color, eye: Color, step: int) -> void:
	var plate := Color("f08a30")
	# a row of plates over the top
	for q in [Vector3(-7, -8, 3), Vector3(-3.5, -11, 4), Vector3(0.5, -12, 4.5), Vector3(4.5, -11, 4), Vector3(7.5, -8, 3)]:
		cv.poly([Vector2(q.x - 2, q.y + 3), Vector2(q.x, q.y - q.z + 2), Vector2(q.x + 2, q.y + 3)], plate, true)
	_skull(cv, bone, 0.3)
	for q in [Vector2i(-5, -5), Vector2i(4, -6), Vector2i(6, -1), Vector2i(-7, -1)]:
		cv.put(q.x, q.y, bone.darkened(0.2))
	_face(cv, eye, step)


static func _triceratops(cv: Canvas, bone: Color, eye: Color, step: int) -> void:
	# a big frill behind the head
	var frill := Color("d8743a")
	cv.ellipse(0, -4, 12.0, 9.0, frill, true, 0.2, 2)
	for k in 9:
		var a := PI + PI * k / 8.0
		cv.put(roundi(cos(a) * 11.5), roundi(sin(a) * 8.5 - 4.0), Color("ffd040"))
	_skull(cv, bone, 0.25)
	_face(cv, eye, step)
	# two long horns over the eyes and a little one on the nose
	var horn := Color("f4ecd4")
	for side in [-1, 1]:
		cv.poly(_flip([Vector2(-5, -4), Vector2(-2, -4), Vector2(-5, -13)], side), horn, true)
	cv.poly([Vector2(step - 1.5, 2.5), Vector2(step + 1.5, 2.5), Vector2(step, -0.5)], horn, true)


static func _pterodactyl(cv: Canvas, bone: Color, eye: Color, step: int, face: int) -> void:
	var m := 1 if face >= 0 else -1
	# a long crest sweeping back
	cv.poly(_flip([Vector2(-2, -8), Vector2(-16, -13), Vector2(-15, -11), Vector2(-5, -5)], m), bone.darkened(0.15), true)
	# little wings at the sides
	var wing := Color("c86a5a")
	for side in [-1, 1]:
		cv.poly(_flip([Vector2(-7, 2), Vector2(-14, 0), Vector2(-15, 4), Vector2(-12, 3), Vector2(-12, 7), Vector2(-8, 6)], side), wing, true)
	_skull(cv, bone, 0.25)
	_face(cv, eye, step)
	# a long yellow beak pointing ahead
	cv.poly(_flip([Vector2(6, 0.5), Vector2(15, 3), Vector2(6, 5.5)], m), Color("ffc928"), true)
	cv.line(_flip([Vector2(7, 3), Vector2(13, 3)], m), Color("c88a18"))


static func _ankylosaurus(cv: Canvas, bone: Color, eye: Color, step: int) -> void:
	_skull(cv, bone, 0.3)
	# armour plates over the top, with spikes all round
	var armour := Color("8a6a40")
	cv.ellipse(0, -3, 9.0, 7.0, armour, true, 0.35, -3)
	for x in range(-8, 9, 4):
		for y in range(-9, -3, 3):
			cv.darken(x, y, 0.3)
	var spike := Color("f4ecd4")
	for k in 7:
		var a := PI + PI * (k + 0.5) / 7.0
		var b := Vector2(cos(a) * 8.5, sin(a) * 6.5 - 3.0)
		var tip := Vector2(cos(a) * 11.5, sin(a) * 9.5 - 3.0)
		cv.line([b, tip], spike)
	_face(cv, eye, step)


static func _spinosaurus(cv: Canvas, bone: Color, eye: Color, step: int) -> void:
	# a tall sail with ribs
	var sail := Color("e8402a")
	cv.poly([Vector2(-8, -6), Vector2(-6, -13), Vector2(-2, -18), Vector2(3, -18), Vector2(7, -14), Vector2(8, -6)], sail, true, 0.1)
	for x in range(-6, 8, 3):
		cv.line([Vector2(x, -7), Vector2(x * 0.7, -16)], Color("ffb020"))
	_skull(cv, bone, 0.3)
	_face(cv, eye, step)
	for q in [Vector2i(-6, -3), Vector2i(5, -4), Vector2i(-4, -6)]:
		cv.put(q.x, q.y, bone.darkened(0.25))


static func _t_rex(cv: Canvas, bone: Color, eye: Color, step: int) -> void:
	# a huge head with a wide jaw
	cv.ellipse(0, -2.5, 9.0, 7.5, bone, true, 0.3)
	cv.box(-9, 1, 9, 7, bone.darkened(0.08), true, 0.3)
	# tiny arms
	for side in [-1, 1]:
		cv.line(_flip([Vector2(-4, 8), Vector2(-5, 10), Vector2(-4, 11)], side), bone.darkened(0.2))
	# a big toothy mouth
	cv.box(-8, 2, 8, 5, Color("5a1018"), false)
	for x in range(-7, 8, 2):
		cv.put(x, 2, Color("fbfaf4"))
		cv.put(x + 1, 5, Color("fbfaf4"))
	# small mean eyes under a heavy brow
	for side in [-1, 1]:
		var sx: int = side * 4 + step
		cv.line([Vector2(sx - 2, -5 + int(side > 0)), Vector2(sx + 2, -5 + int(side < 0))], bone.darkened(0.45))
		cv.box(sx - 1, -3, sx, -2, DARK, false)
		cv.put(sx, -3, eye)
	cv.put(step - 1, -0, DARK)
	cv.put(step + 1, -0, DARK)
	for q in [Vector2i(-6, -7), Vector2i(-2, -8), Vector2i(3, -8), Vector2i(7, -5)]:
		cv.put(q.x, q.y, bone.darkened(0.25))


static func _velociraptor(cv: Canvas, bone: Color, eye: Color, step: int, face: int) -> void:
	var m := 1 if face >= 0 else -1
	# a crest of feathers down the back of the head
	var feather := Color("3aa0e8")
	for q in [Vector2(-2, -9), Vector2(-5, -8), Vector2(-7.5, -6), Vector2(-9, -3)]:
		cv.poly(_flip([q, q + Vector2(-4, -3), q + Vector2(-1, 1)], m), feather, true)
	_skull(cv, bone, 0.25)
	# dark tiger stripes down the sides
	var stripe := bone.darkened(0.4)
	for side in [-1, 1]:
		for y0 in [-7, -3, 1]:
			cv.line([Vector2(side * 8, y0), Vector2(side * 5, y0 + 1)], stripe)
	_face(cv, eye, step)
	# a big curved claw held up in front
	var claw := Color("f4ecd4")
	cv.box(9 * m - 1, 6, 9 * m + 1, 9, bone.darkened(0.15), true)
	cv.poly(_flip([Vector2(8.5, 6), Vector2(12, 6), Vector2(14, 2), Vector2(14, -2), Vector2(12, -6),
		Vector2(12, -2), Vector2(10.5, 2)], m), claw, true)
	cv.put(12 * m, -6, Color("ffffff"))


# --- The Video Game Pack ---------------------------------------------
# Skulls dressed up as heroes from games kids play, drawn our own way.
static func _block_miner(cv: Canvas, bone: Color, eye: Color, step: int, face: int) -> void:
	var m := 1 if face >= 0 else -1
	# a pickaxe over the shoulder
	cv.line(_flip([Vector2(-8, 9), Vector2(-14, 3)], m), Color("8a5a2a"))
	cv.line(_flip([Vector2(-7, 9), Vector2(-13, 3)], m), Color("6a4220"))
	cv.poly(_flip([Vector2(-17, 1), Vector2(-13, -1), Vector2(-10, 2), Vector2(-13, 1)], m), Color("8ad8e8"), true)
	# a cube head: dirt sides with a grassy top
	var dirt := Color("8a5a34")
	cv.box(-8, -9, 8, 7, bone, true, 0.2)
	for y in range(-9, 8):
		for x in range(-8, 9):
			if Canvas.noise(x, y) > 0.78:
				cv.put(x, y, cv.get_px(x, y).darkened(0.12))
	var grass := Color("5cb83a")
	cv.box(-8, -9, 8, -6, grass, true, 0.3)
	for x in range(-8, 9):
		if posmod(x * 7, 5) < 2:
			cv.put(x, -5, grass.darkened(0.15))
	for x in range(-8, 9):
		cv.put(x, 7, dirt.darkened(0.3))
	# square skull eyes and a blocky grin
	for side in [-1, 1]:
		var sx: int = side * 4 + step
		cv.box(sx - 2, -3, sx + 1, 0, DARK, false)
		cv.box(sx - 1, -2, sx, -1, eye, false)
		cv.put(sx - 1, -2, eye.lightened(0.5))
	cv.box(step - 1, 1, step, 2, DARK, false)
	for x in [-3, -1, 1, 3]:
		cv.put(x + step, 4, DARK)
		cv.put(x + step, 5, DARK)
	cv.box(-3 + step, 4, 3 + step, 4, DARK, false)


static func _dash_cube(cv: Canvas, bone: Color, eye: Color, step: int, face: int) -> void:
	var m := 1 if face >= 0 else -1
	# speed lines streaming out behind
	for y in [-5, 0, 5]:
		cv.line(_flip([Vector2(-11, y), Vector2(-15, y)], m), Color(Color("39e6ff"), 0.7))
	# a bright square with a thick dark rim and a square inside
	cv.box(-9, -9, 9, 9, DARK, false)
	cv.box(-8, -8, 8, 8, bone, true)
	cv.box(-5, -5, 5, 5, Color("39e6ff"), true)
	cv.box(-4, -4, 4, 4, bone.lightened(0.15), false)
	for x in range(-8, 9):
		cv.put(x, -8, bone.lightened(0.35))
	# angry skull eyes and a flat mouth
	for side in [-1, 1]:
		var sx: int = side * 2 + step
		cv.box(sx - 1, -2, sx, -1, DARK, false)
		cv.put(sx - int(side < 0), -2, eye)
	cv.line([Vector2(-3 + step, -4), Vector2(-1 + step, -3)], DARK)
	cv.line([Vector2(3 + step, -4), Vector2(1 + step, -3)], DARK)
	cv.box(-2 + step, 2, 2 + step, 2, DARK, false)


static func _crewmate(cv: Canvas, bone: Color, eye: Color, step: int, face: int) -> void:
	var m := 1 if face >= 0 else -1
	var suit := Color("e8402a")
	# a backpack, a bean body and two stubby legs
	cv.box(mini(-11 * m, -8 * m), -2, maxi(-11 * m, -8 * m), 5, suit.darkened(0.2), true)
	cv.ellipse(0, -1, 8.0, 8.5, suit, true, 0.1)
	cv.box(-7, 1, 7, 7, suit, true, 0.1)
	cv.box(-6, 8, -2, 9, suit.darkened(0.15), true)
	cv.box(2, 8, 6, 9, suit.darkened(0.15), true)
	# a wide glass visor with skull eyes behind it
	var glass := Color("8ad0ec")
	var vx := 2 * m + step
	cv.ellipse(vx, -3, 6.0, 3.2, glass, true)
	for side in [-1, 1]:
		var sx: int = vx + side * 3
		cv.box(sx - 1, -4, sx, -2, DARK, false)
		cv.put(sx - int(side < 0), -3, eye)
	cv.line([Vector2(vx - 4, -5), Vector2(vx - 1, -6)], Color(1, 1, 1, 0.9))
	# a tiny bone on the front
	cv.box(-2, 5, 2, 5, bone, false)
	cv.put(-3, 4, bone)
	cv.put(-3, 6, bone)
	cv.put(3, 4, bone)
	cv.put(3, 6, bone)


static func _speed_hog(cv: Canvas, bone: Color, eye: Color, step: int, face: int) -> void:
	var m := 1 if face >= 0 else -1
	# big quills swept back
	for q in [Vector2(-3, -9), Vector2(-7, -6), Vector2(-9, -1), Vector2(-8, 4)]:
		cv.poly(_flip([q, q + Vector2(-9, -2 + q.y * 0.2), q + Vector2(1, 4)], m), bone.darkened(0.1), true)
	# pointy ears
	for side in [-1, 1]:
		cv.poly(_flip([Vector2(-7, -6), Vector2(-6, -12), Vector2(-2, -8)], side), bone, true)
		cv.put(-5 * side, -9, Color("e8a090"))
	_skull(cv, bone, 0.15)
	# a peach muzzle round the mouth
	var peach := Color("f2c8a0")
	cv.ellipse(step, 5, 4.8, 3.0, peach, true)
	_face(cv, eye, step)
	# a cheeky grin on one side
	cv.line([Vector2(1 + step, 6), Vector2(3 + step, 5)], DARK)


static func _blocky_noob(cv: Canvas, bone: Color, eye: Color, step: int) -> void:
	# a blue shirt collar under a square yellow head
	cv.box(-7, 8, 7, 10, Color("2a7ad8"), true)
	_bot_head(cv, bone, -8, -9, 8, 8, 0.05)
	for x in range(-7, 8):
		cv.put(x, -9, bone.lightened(0.25))
	# simple skull eyes, a nose and a big happy smile
	for side in [-1, 1]:
		var sx: int = side * 3 + step
		cv.box(sx - 1, -3, sx, -1, DARK, false)
		cv.put(sx - int(side < 0), -3, eye)
	cv.put(step, 1, DARK)
	cv.line([Vector2(-4 + step, 3), Vector2(-3 + step, 5), Vector2(3 + step, 5), Vector2(4 + step, 3)], DARK)
	for x in [-1, 1]:
		cv.put(x + step, 4, Color("fbfaf4"))


static func _party_llama(cv: Canvas, bone: Color, eye: Color, step: int) -> void:
	# tall ears and a long snout, in party-paper stripes
	for side in [-1, 1]:
		cv.poly(_flip([Vector2(-6, -6), Vector2(-7, -15), Vector2(-3, -8)], side), bone, true)
		cv.put(-6 * side, -12, Color("ff5fa2"))
	cv.ellipse(0, -2, 8.0, 8.0, bone, true, 0.1)
	cv.box(-5, 2, 5, 9, bone.darkened(0.05), true)
	var stripes := [Color("ff5fa2"), Color("ffe14d"), Color("39e6ff"), Color("7cff6b")]
	for y in range(-9, 10):
		if posmod(y, 3) == 0:
			for x in range(-9, 10):
				if cv.has_px(x, y):
					cv.put(x, y, cv.get_px(x, y).lerp(stripes[posmod(y / 3, 4)], 0.65))
	# skull eyes, a dark nose and a little tuft
	for side in [-1, 1]:
		var sx: int = side * 3 + step
		cv.box(sx - 1, -3, sx + 1, -1, DARK, false)
		cv.put(sx, -2, eye)
	cv.box(-1 + step, 5, 1 + step, 6, DARK, false)
	for x in range(-2, 3):
		cv.put(x, -10, Color("ff5fa2") if posmod(x, 2) == 0 else Color("ffe14d"))


static func _bug_knight(cv: Canvas, bone: Color, eye: Color, step: int, face: int) -> void:
	var m := 1 if face >= 0 else -1
	# a dark cloak and a little needle sword
	cv.poly([Vector2(-5, 4), Vector2(5, 4), Vector2(8, 10), Vector2(0, 11), Vector2(-8, 10)], Color("3a4060"), true)
	cv.line(_flip([Vector2(9, 9), Vector2(9, -1)], m), Color("d8dce8"))
	cv.put(9 * m, 9, Color("8a92a2"))
	cv.line(_flip([Vector2(8, 6), Vector2(10, 6)], m), Color("8a92a2"))
	# a white shell mask with two tall curved horns
	for side in [-1, 1]:
		cv.poly(_flip([Vector2(-4, -7), Vector2(-7, -11), Vector2(-7, -15), Vector2(-5, -15), Vector2(-5, -11), Vector2(-2, -8)], side),
			bone, true)
	cv.ellipse(0, -1, 7.5, 7.5, bone, true, 0.05)
	cv.box(-6, 1, 6, 5, bone, true, 0.05)
	# two big hollow eyes (a spark of colour in each)
	for side in [-1, 1]:
		var sx: int = side * 3 + step
		cv.ellipse(sx, 0, 2.3, 3.4, DARK, false)
		cv.put(sx, -1, eye)
	cv.line([Vector2(-5, -6), Vector2(-3, -7)], Color(1, 1, 1, 0.9))


static func _skullrun(cv: Canvas, bone: Color, eye: Color, step: int, face: int) -> void:
	var m := 1 if face >= 0 else -1
	# blue soul fire for hair, streaming back as it runs
	var soul := Color("39b6ff")
	for q in [Vector3(-6, -7, 7), Vector3(-2, -9, 7), Vector3(3, -8, 7), Vector3(6, -6, 5)]:
		cv.poly(_flip([Vector2(q.x - 3, q.y + 2), Vector2(q.x + 3, q.y + 2), Vector2(q.x - 2, q.y - q.z)], m), soul, true)
		cv.put(int(q.x - 1) * m, int(q.y - 1), Color("bff0ff"))
	_skull(cv, bone, 0.25)
	# a gold headband with a soul gem, its ends flapping behind
	var gold := Color("ffc928")
	for x in range(-8, 9):
		cv.put(x, -5, gold)
		cv.put(x, -4, gold.darkened(0.2))
	cv.line(_flip([Vector2(-8, -5), Vector2(-12, -6), Vector2(-14, -4)], m), gold)
	cv.line(_flip([Vector2(-8, -4), Vector2(-12, -3), Vector2(-13, -1)], m), gold.darkened(0.2))
	cv.put(step, -6, Color("5ef2ff"))
	cv.box(step - 1, -5, step + 1, -5, Color("5ef2ff"), false)
	cv.put(step, -4, Color("2a9ae8"))
	_face(cv, eye, step)
