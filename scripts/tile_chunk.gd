extends Node2D
## Draws the solid ground tiles for a slice of the level. The level is
## split into slices so Godot only draws what's on screen.

const T := 32
const Abilities = preload("res://scripts/abilities.gd")

## Joey's 67 Mode (level.set_six_seven): every block is drawn as a "67".
static var six_seven := false
## Calvin's paintings (calvin_art.gd, set by the level): map character -> texture,
## drawn instead of ground "#" (and hidden magma), ledges, ice, clouds and fake walls.
static var paint := {}

var grid: Array = []  # rows of characters
var x_from := 0
var x_to := 0
var colors := {}


func _is_solid(x: int, y: int) -> bool:
	return is_solid_cell(grid, x, y)


func _hash(x: int, y: int) -> int:
	return cell_hash(x, y)


## True for any cell that's drawn as ground (fake walls `%` look solid too).
static func is_solid_cell(g: Array, x: int, y: int) -> bool:
	if y < 0:
		return false
	if y >= g.size():
		return true
	var row: String = g[y]
	if x < 0 or x >= row.length():
		return true
	var c := row[x]
	return c == "#" or c == "I" or c == "m" or c == "%"


static func cell_hash(x: int, y: int) -> int:
	return absi((x * 73856093) ^ (y * 19349663)) % 1000


func _draw() -> void:
	var plank: Color = colors["platform"]
	for y in grid.size():
		var row: String = grid[y]
		for x in range(x_from, mini(x_to, row.length())):
			var c := row[x]
			var p := Vector2(x * T, y * T)
			if c == "#" or c == "m":  # hidden magma looks just like ground (see magma_block.gd)
				draw_block(self, grid, x, y, colors)
			elif paint.has(c) and (c == "I" or c == "=" or c == "-"):
				draw_texture_rect(paint[c], Rect2(p, Vector2(T, T)), false)
			elif c == "I":
				_draw_ice(x, y, p)
			elif c == "=":
				_draw_cloud(x, y, p)
			elif c == "-":
				draw_rect(Rect2(p, Vector2(T, 10)), plank.darkened(0.3))
				draw_rect(Rect2(p, Vector2(T, 7)), plank)
				draw_rect(Rect2(p, Vector2(T, 2)), plank.lightened(0.25))
				if (x + y) % 2 == 0:
					draw_line(p + Vector2(8, 10), p + Vector2(4, 20), plank.darkened(0.45), 2.0)
			# fake walls `%` are drawn by fake_wall.gd, so they can fade as you walk in,
			# and vanishing blocks `?` by vanish_block.gd


## Draws one ground block at cell (x, y). Also used for fake walls, which pass
## an `alpha` below 1 when the skull is inside them.
static func draw_block(ci: CanvasItem, g: Array, x: int, y: int, colors: Dictionary, alpha: float = 1.0) -> void:
	var tile: Color = colors["tile"]
	var dark: Color = colors["tile_dark"]
	var light: Color = colors["tile_light"]
	var top: Color = colors["tile_top"]
	var p := Vector2(x * T, y * T)
	var exposed_top := not is_solid_cell(g, x, y - 1)
	if six_seven:
		_draw_67_block(ci, g, x, y, p, colors, alpha)
		return
	if not paint.is_empty():
		var key := "%" if (g[y] as String)[x] == "%" and paint.has("%") else "#"
		if paint.has(key):
			ci.draw_texture_rect(paint[key], Rect2(p, Vector2(T, T)), false, Color(1, 1, 1, alpha))
			return
	if colors.get("style", "") == "olive":
		_draw_olive_block(ci, x, y, p, colors, exposed_top, alpha)
		return
	if colors.get("style", "") == "stone":
		_draw_stone_block(ci, g, x, y, p, colors, exposed_top, alpha)
		return
	if colors.get("style", "") == "metal":
		_draw_metal_block(ci, g, x, y, p, colors, exposed_top, alpha)
		return
	if colors.get("style", "") == "void":
		_draw_void_block(ci, g, x, y, p, colors, exposed_top, alpha)
		return
	if colors.get("style", "") == "grid":
		_draw_grid_block(ci, g, x, y, p, colors, exposed_top, alpha)
		return
	if colors.get("style", "") == "stage":
		_draw_stage_block(ci, g, x, y, p, colors, exposed_top, alpha)
		return
	if colors.get("style", "") == "moon":
		_draw_moon_block(ci, g, x, y, p, colors, exposed_top, alpha)
		return
	if colors.get("style", "") == "asteroid":
		_draw_asteroid_block(ci, g, x, y, p, colors, exposed_top, alpha)
		return
	if colors.get("style", "") == "web":
		_draw_stone_block(ci, g, x, y, p, colors, exposed_top, alpha)
		_draw_webbing(ci, g, x, y, p, colors, exposed_top, alpha)
		return
	var deep := is_solid_cell(g, x, y - 1) and is_solid_cell(g, x, y - 2) and is_solid_cell(g, x - 1, y) \
		and is_solid_cell(g, x + 1, y)
	var base := dark if deep else tile
	ci.draw_rect(Rect2(p, Vector2(T, T)), Color(dark.darkened(0.2), alpha))
	ci.draw_rect(Rect2(p + Vector2(1, 1), Vector2(T - 2, T - 2)), Color(base, alpha))
	# brick seams
	var seam := Color(dark.darkened(0.25), alpha)
	ci.draw_line(p + Vector2(0, 16), p + Vector2(T, 16), seam, 2.0)
	var off := 10 if y % 2 == 0 else 22
	ci.draw_line(p + Vector2(off, 0), p + Vector2(off, 16), seam, 2.0)
	ci.draw_line(p + Vector2((off + 16) % T, 16), p + Vector2((off + 16) % T, T), seam, 2.0)
	# speckles
	var h := cell_hash(x, y)
	if h % 3 == 0:
		ci.draw_rect(Rect2(p + Vector2(4 + h % 20, 4 + (h / 7) % 8), Vector2(3, 2)), Color(light, alpha))
	if not deep and h % 5 == 0:
		ci.draw_rect(Rect2(p + Vector2(6 + (h / 3) % 18, 20 + h % 6), Vector2(4, 2)), Color(light, alpha))
	# edges
	if not is_solid_cell(g, x - 1, y):
		ci.draw_rect(Rect2(p, Vector2(3, T)), Color(light, alpha))
	if not is_solid_cell(g, x + 1, y):
		ci.draw_rect(Rect2(p + Vector2(T - 3, 0), Vector2(3, T)), Color(dark.darkened(0.3), alpha))
	if not is_solid_cell(g, x, y + 1):
		ci.draw_rect(Rect2(p + Vector2(0, T - 3), Vector2(T, 3)), Color(dark.darkened(0.3), alpha))
	# moss / bone crust on top with little drips
	if exposed_top:
		ci.draw_rect(Rect2(p, Vector2(T, 6)), Color(top, alpha))
		ci.draw_rect(Rect2(p, Vector2(T, 2)), Color(top.lightened(0.3), alpha))
		var d := cell_hash(x + 11, y)
		ci.draw_rect(Rect2(p + Vector2(4 + d % 10, 6), Vector2(3, 3 + d % 5)), Color(top, alpha))
		if d % 2 == 0:
			ci.draw_rect(Rect2(p + Vector2(18 + d % 9, 6), Vector2(3, 2 + d % 4)), Color(top, alpha))


## 67 Mode: a plain block, with a "67" on the ones you can see the edge of
## (deep rock stays plain, so it stays cheap).
static func _draw_67_block(ci: CanvasItem, g: Array, x: int, y: int, p: Vector2, colors: Dictionary,
		alpha: float) -> void:
	var dark: Color = colors["tile_dark"]
	ci.draw_rect(Rect2(p, Vector2(T, T)), Color(dark.darkened(0.3), alpha))
	ci.draw_rect(Rect2(p + Vector2(1, 1), Vector2(T - 2, T - 2)), Color(colors["tile"], alpha))
	if is_solid_cell(g, x, y - 1) and is_solid_cell(g, x, y + 1) and is_solid_cell(g, x - 1, y) \
			and is_solid_cell(g, x + 1, y):
		return
	var col := Color("9d4edd") if (x + y) % 2 == 0 else Color("ffd166")
	Abilities.draw_67(ci, p + Vector2(T * 0.5, T * 0.5), 15.0, Color(col, alpha), Color(0.1, 0.05, 0.15, alpha))


## The olive world: every block is a big green olive with a red pimento.
static func _draw_olive_block(ci: CanvasItem, x: int, y: int, p: Vector2, colors: Dictionary, exposed_top: bool,
		alpha: float) -> void:
	var dark: Color = colors["tile_dark"]
	var olive: Color = colors["tile"]
	var top: Color = colors["tile_top"]
	var h := cell_hash(x, y)
	ci.draw_rect(Rect2(p, Vector2(T, T)), Color(dark, alpha))
	var c := p + Vector2(16, 16)
	var tilt := 0.35 if (x + y) % 2 == 0 else -0.35
	var oval := PackedVector2Array()
	var inner := PackedVector2Array()
	for i in 14:
		var a := TAU * i / 14.0
		oval.append(c + Vector2(cos(a) * 15.5, sin(a) * 12.0).rotated(tilt))
		inner.append(c + Vector2(cos(a) * 13.0, sin(a) * 9.5).rotated(tilt) + Vector2(-1, -1))
	ci.draw_colored_polygon(oval, Color(olive.darkened(0.3), alpha))
	ci.draw_colored_polygon(inner, Color(olive, alpha))
	# the pimento at one end, and a shine
	var end := c + Vector2(10.0 if h % 2 == 0 else -10.0, 0).rotated(tilt)
	ci.draw_circle(end, 4.5, Color("c8302a", alpha))
	ci.draw_circle(end + Vector2(-1, -1), 2.0, Color("ff6a50", alpha))
	ci.draw_circle(c + Vector2(-5, -5).rotated(tilt), 2.5, Color(1, 1, 1, 0.35 * alpha))
	if exposed_top:
		# a shiny drizzle of olive oil on top
		ci.draw_rect(Rect2(p, Vector2(T, 4)), Color(top, alpha))
		var d := cell_hash(x + 11, y)
		ci.draw_rect(Rect2(p + Vector2(4 + d % 18, 4), Vector2(3, 2 + d % 5)), Color(top, alpha))


## Caves: rough natural rock instead of bricks. Lumpy stone with cracks and
## pebbles, moss (or crystals) along the top and little drips underneath.
## Only cheap shapes (rectangles and small polygons, no circles): caves are
## mostly rock, so this runs for a lot of cells.
static func _draw_stone_block(ci: CanvasItem, g: Array, x: int, y: int, p: Vector2, colors: Dictionary,
		exposed_top: bool, alpha: float) -> void:
	var tile: Color = colors["tile"]
	var dark: Color = colors["tile_dark"]
	var light: Color = colors["tile_light"]
	var top: Color = colors["tile_top"]
	var h := cell_hash(x, y)
	var h2 := cell_hash(x + 37, y * 3 + 5)
	var open_l := not is_solid_cell(g, x - 1, y)
	var open_r := not is_solid_cell(g, x + 1, y)
	var open_b := not is_solid_cell(g, x, y + 1)
	var near := exposed_top or open_l or open_r or open_b or not is_solid_cell(g, x, y - 2) \
		or not is_solid_cell(g, x, y + 2) or not is_solid_cell(g, x - 2, y) or not is_solid_cell(g, x + 2, y)
	if not near:
		# deep rock: plain, with the odd speck
		ci.draw_rect(Rect2(p, Vector2(T, T)), Color(dark.lerp(tile, (h % 3) * 0.015), alpha))
		if h % 4 == 0:
			ci.draw_rect(Rect2(p + Vector2(4 + h2 % 22, 4 + (h2 / 5) % 22), Vector2(3, 2)), Color(tile, alpha))
		return
	var base := tile.lerp(dark, 0.2 + (h % 3) * 0.015)
	ci.draw_rect(Rect2(p, Vector2(T, T)), Color(base, alpha))
	# a lump of lighter rock and a darker hollow (small 6-sided shapes)
	var c1 := p + Vector2(9 + h % 14, 9 + (h / 16) % 14)
	ci.draw_colored_polygon(_lump(c1, 5.0 + h % 3), Color(base.lightened(0.06), alpha))
	if h2 % 2 == 0:
		var c2 := p + Vector2(9 + h2 % 14, 9 + (h2 / 16) % 14)
		ci.draw_colored_polygon(_lump(c2, 4.0 + h2 % 3), Color(base.darkened(0.12), alpha))
	# pebbles, specks and the odd crack
	if h % 3 == 0:
		ci.draw_rect(Rect2(p + Vector2(5 + (h / 3) % 20, 6 + (h / 7) % 18), Vector2(4, 3)), Color(light, 0.8 * alpha))
	if h % 6 == 1:
		var a := p + Vector2(4 + h2 % 10, 3 + h % 8)
		var b := a + Vector2(6 + h % 6, 8 + h2 % 6)
		var c := b + Vector2(-3 + h2 % 8, 7 + h % 5)
		ci.draw_polyline(PackedVector2Array([a, b, c]), Color(dark.darkened(0.35), alpha), 1.5)
	# rough edges where the rock meets the air
	if open_l:
		ci.draw_rect(Rect2(p, Vector2(3, T)), Color(light, alpha))
		ci.draw_rect(Rect2(p + Vector2(0, 6 + h % 14), Vector2(5, 5)), Color(light, alpha))
	if open_r:
		ci.draw_rect(Rect2(p + Vector2(T - 3, 0), Vector2(3, T)), Color(dark.darkened(0.3), alpha))
		ci.draw_rect(Rect2(p + Vector2(T - 5, 10 + h2 % 12), Vector2(5, 4)), Color(dark.darkened(0.3), alpha))
	if open_b:
		ci.draw_rect(Rect2(p + Vector2(0, T - 3), Vector2(T, 3)), Color(dark.darkened(0.3), alpha))
		# little rock drips under a ceiling
		var dx := 3 + h % 12
		ci.draw_colored_polygon(PackedVector2Array([p + Vector2(dx, T), p + Vector2(dx + 7, T),
			p + Vector2(dx + 3, T + 4 + h2 % 5)]), Color(dark.darkened(0.2), alpha))
	# a bumpy top with moss (or glowing crystals) growing on it
	if exposed_top:
		var bumps := PackedVector2Array([p + Vector2(0, 6)])
		for k in 4:
			var bx := k * 8.0
			bumps.append(p + Vector2(bx, 2.0 + (cell_hash(x + k, y) % 3)))
			bumps.append(p + Vector2(bx + 4.0, 0.0))
		bumps.append(p + Vector2(T, 2))
		bumps.append(p + Vector2(T, 6))
		ci.draw_colored_polygon(bumps, Color(light, alpha))
		var d := cell_hash(x + 11, y)
		ci.draw_rect(Rect2(p + Vector2(0, -1), Vector2(T, 3)), Color(top.darkened(0.25), alpha))
		ci.draw_rect(Rect2(p + Vector2(3 + d % 6, -2), Vector2(6, 3)), Color(top, alpha))
		ci.draw_rect(Rect2(p + Vector2(17 + d % 8, -2), Vector2(5, 3)), Color(top, alpha))
		if d % 5 == 0:
			# a little crystal
			var cx := 8.0 + d % 16
			ci.draw_colored_polygon(PackedVector2Array([p + Vector2(cx - 3, 0), p + Vector2(cx + 3, 0),
				p + Vector2(cx + 1, -8), p + Vector2(cx - 1, -9)]), Color(top.lightened(0.3), alpha))


## The Reaper's clockworks: iron plates with rivets, a brass trim on top and
## the odd hot little vent. Rectangles only (cheap), and deep plates stay plain.
## Charlotte's stage (theme `stage`): speaker boxes with pixel speaker cones,
## and a strip of neon lights on every top, a different colour every tile like
## the edge of a dance floor. Rects only (tile drawing must stay cheap).
const STAGE_NEON := [Color("ff4fd8"), Color("39e6ff"), Color("d9f24a"), Color("2fd35b")]


static func _draw_stage_block(ci: CanvasItem, g: Array, x: int, y: int, p: Vector2, colors: Dictionary,
		exposed_top: bool, alpha: float) -> void:
	var tile: Color = colors["tile"]
	var dark: Color = colors["tile_dark"]
	var light: Color = colors["tile_light"]
	var open_l := not is_solid_cell(g, x - 1, y)
	var open_r := not is_solid_cell(g, x + 1, y)
	var open_b := not is_solid_cell(g, x, y + 1)
	var near := exposed_top or open_l or open_r or open_b or not is_solid_cell(g, x, y - 2)
	if not near:
		ci.draw_rect(Rect2(p, Vector2(T, T)), Color(dark, alpha))
		if (x * 3 + y) % 7 == 0:
			ci.draw_rect(Rect2(p + Vector2(14, 14), Vector2(3, 3)), Color(tile, alpha))
		return
	ci.draw_rect(Rect2(p, Vector2(T, T)), Color(dark.darkened(0.3), alpha))
	ci.draw_rect(Rect2(p + Vector2(1, 1), Vector2(T - 2, T - 2)), Color(tile, alpha))
	if (x + y) % 2 == 0:
		# a speaker cone (squares inside squares)
		ci.draw_rect(Rect2(p + Vector2(6, 6), Vector2(20, 20)), Color(dark.darkened(0.2), alpha))
		ci.draw_rect(Rect2(p + Vector2(9, 9), Vector2(14, 14)), Color(light.darkened(0.2), alpha))
		ci.draw_rect(Rect2(p + Vector2(12, 12), Vector2(8, 8)), Color(dark, alpha))
		ci.draw_rect(Rect2(p + Vector2(14, 14), Vector2(3, 3)), Color(light, alpha))
	else:
		# a grille
		for k in 4:
			ci.draw_rect(Rect2(p + Vector2(5, 8 + k * 5), Vector2(22, 2)), Color(dark.darkened(0.2), alpha))
		ci.draw_rect(Rect2(p + Vector2(24, 4), Vector2(3, 2)), Color(STAGE_NEON[(x + 1) % 4], 0.8 * alpha))
	if open_l:
		ci.draw_rect(Rect2(p, Vector2(3, T)), Color(light, alpha))
	if open_r:
		ci.draw_rect(Rect2(p + Vector2(T - 3, 0), Vector2(3, T)), Color(dark.darkened(0.4), alpha))
	if open_b:
		ci.draw_rect(Rect2(p + Vector2(0, T - 3), Vector2(T, 3)), Color(dark.darkened(0.4), alpha))
	if exposed_top:
		var neon: Color = STAGE_NEON[x % 4]
		ci.draw_rect(Rect2(p, Vector2(T, 6)), Color(dark.darkened(0.4), alpha))
		ci.draw_rect(Rect2(p + Vector2(1, 1), Vector2(T - 2, 4)), Color(neon, alpha))
		ci.draw_rect(Rect2(p + Vector2(1, 1), Vector2(T - 2, 1)), Color(neon.lightened(0.5), alpha))


## Space (levels 111-120): brown asteroid rock, speckled with metal flecks,
## with little glowing cyan crystals and a crystal-dust top. Rects and one
## small polygon only (tile drawing must stay cheap).
static func _draw_asteroid_block(ci: CanvasItem, g: Array, x: int, y: int, p: Vector2, colors: Dictionary,
		exposed_top: bool, alpha: float) -> void:
	var tile: Color = colors["tile"]
	var dark: Color = colors["tile_dark"]
	var light: Color = colors["tile_light"]
	var top: Color = colors["tile_top"]
	var h := cell_hash(x, y)
	var open_l := not is_solid_cell(g, x - 1, y)
	var open_r := not is_solid_cell(g, x + 1, y)
	var open_b := not is_solid_cell(g, x, y + 1)
	var near := exposed_top or open_l or open_r or open_b or not is_solid_cell(g, x, y - 2)
	if not near:
		ci.draw_rect(Rect2(p, Vector2(T, T)), Color(dark, alpha))
		if h % 4 == 0:
			ci.draw_rect(Rect2(p + Vector2(5 + h % 18, 6 + (h / 4) % 18), Vector2(3, 3)), Color(light.darkened(0.3), alpha))
		return
	ci.draw_rect(Rect2(p, Vector2(T, T)), Color(dark.darkened(0.2), alpha))
	ci.draw_rect(Rect2(p + Vector2(1, 1), Vector2(T - 2, T - 2)), Color(tile, alpha))
	# lumpy darker patches
	ci.draw_rect(Rect2(p + Vector2(2 + h % 10, 12 + (h / 3) % 10), Vector2(10 + h % 7, 7)), Color(tile.darkened(0.18), alpha))
	ci.draw_rect(Rect2(p + Vector2(16 - h % 8, 4 + (h / 5) % 6), Vector2(9, 5)), Color(tile.darkened(0.1), alpha))
	# metal flecks
	for i in 3:
		var fx := 3.0 + ((h >> (i * 3)) % 24)
		var fy := 6.0 + ((h >> (i * 2 + 1)) % 22)
		ci.draw_rect(Rect2(p + Vector2(fx, fy), Vector2(2, 2)), Color(light, alpha))
	if h % 9 == 2:
		# a glowing crystal poking out
		ci.draw_colored_polygon(PackedVector2Array([p + Vector2(8, 22), p + Vector2(12, 11), p + Vector2(16, 22)]),
			Color(top, 0.85 * alpha))
		ci.draw_rect(Rect2(p + Vector2(11, 14), Vector2(1, 5)), Color(1, 1, 1, 0.8 * alpha))
	if open_l:
		ci.draw_rect(Rect2(p, Vector2(3, T)), Color(light, alpha))
	if open_r:
		ci.draw_rect(Rect2(p + Vector2(T - 3, 0), Vector2(3, T)), Color(dark.darkened(0.3), alpha))
	if open_b:
		ci.draw_rect(Rect2(p + Vector2(0, T - 4), Vector2(T, 4)), Color(dark.darkened(0.35), alpha))
		if h % 3 == 0:
			ci.draw_rect(Rect2(p + Vector2(6 + h % 14, T), Vector2(6, 3)), Color(dark.darkened(0.35), alpha))
	if exposed_top:
		ci.draw_rect(Rect2(p, Vector2(T, 5)), Color(top.darkened(0.45), alpha))
		ci.draw_rect(Rect2(p, Vector2(T, 3)), Color(top.darkened(0.15), alpha))
		ci.draw_rect(Rect2(p, Vector2(T, 1)), Color(top.lightened(0.4), alpha))
		if h % 2 == 0:
			ci.draw_rect(Rect2(p + Vector2(4 + h % 18, -2), Vector2(3, 2)), Color(top, alpha))


## The moon (levels 101-110): grey moon rock with little craters
## (a dark dent with a bright lip under it), dusty pale tops with pebbles,
## and a few glowing crystals. Deep rock is plain (rects only, it stays cheap).
static func _draw_moon_block(ci: CanvasItem, g: Array, x: int, y: int, p: Vector2, colors: Dictionary,
		exposed_top: bool, alpha: float) -> void:
	var tile: Color = colors["tile"]
	var dark: Color = colors["tile_dark"]
	var light: Color = colors["tile_light"]
	var top: Color = colors["tile_top"]
	var glow: Color = colors["liquid"]
	var h := cell_hash(x, y)
	var open_l := not is_solid_cell(g, x - 1, y)
	var open_r := not is_solid_cell(g, x + 1, y)
	var open_b := not is_solid_cell(g, x, y + 1)
	var near := exposed_top or open_l or open_r or open_b or not is_solid_cell(g, x, y - 2)
	if not near:
		ci.draw_rect(Rect2(p, Vector2(T, T)), Color(dark, alpha))
		if h % 5 == 0:
			ci.draw_rect(Rect2(p + Vector2(6 + h % 16, 8 + (h / 5) % 14), Vector2(5, 3)), Color(dark.darkened(0.25), alpha))
		return
	ci.draw_rect(Rect2(p, Vector2(T, T)), Color(dark.darkened(0.15), alpha))
	ci.draw_rect(Rect2(p + Vector2(1, 1), Vector2(T - 2, T - 2)), Color(tile, alpha))
	# a crater or two: a dark dent with a bright lip along its bottom
	var cx := 4.0 + h % 14
	var cy := 9.0 + (h / 3) % 12
	var cw := 8.0 + h % 6
	ci.draw_rect(Rect2(p + Vector2(cx, cy), Vector2(cw, 5)), Color(dark, alpha))
	ci.draw_rect(Rect2(p + Vector2(cx + 2, cy - 1), Vector2(cw - 4, 1)), Color(dark, alpha))
	ci.draw_rect(Rect2(p + Vector2(cx + 1, cy + 5), Vector2(cw - 2, 2)), Color(light, alpha))
	if h % 3 == 0:
		var dx := 3.0 + (h / 7) % 22
		var dy := 22.0 + h % 5
		ci.draw_rect(Rect2(p + Vector2(dx, dy), Vector2(5, 3)), Color(dark, alpha))
		ci.draw_rect(Rect2(p + Vector2(dx, dy + 3), Vector2(5, 1)), Color(light, alpha))
	if h % 11 == 4:
		# a little glowing crystal poking out
		ci.draw_colored_polygon(PackedVector2Array([p + Vector2(20, 18), p + Vector2(23, 10), p + Vector2(26, 18)]),
			Color(glow, 0.85 * alpha))
		ci.draw_rect(Rect2(p + Vector2(22, 12), Vector2(1, 4)), Color(1, 1, 1, 0.7 * alpha))
	if open_l:
		ci.draw_rect(Rect2(p, Vector2(3, T)), Color(light, alpha))
	if open_r:
		ci.draw_rect(Rect2(p + Vector2(T - 3, 0), Vector2(3, T)), Color(dark.darkened(0.3), alpha))
	if open_b:
		ci.draw_rect(Rect2(p + Vector2(0, T - 3), Vector2(T, 3)), Color(dark.darkened(0.3), alpha))
	if exposed_top:
		ci.draw_rect(Rect2(p, Vector2(T, 6)), Color(top.darkened(0.15), alpha))
		ci.draw_rect(Rect2(p, Vector2(T, 4)), Color(top, alpha))
		ci.draw_rect(Rect2(p, Vector2(T, 1)), Color(top.lightened(0.4), alpha))
		# pebbles of moon dust
		ci.draw_rect(Rect2(p + Vector2(3 + h % 12, -2), Vector2(4, 2)), Color(top, alpha))
		if h % 2 == 0:
			ci.draw_rect(Rect2(p + Vector2(18 + h % 9, -1), Vector2(3, 1)), Color(top.lightened(0.2), alpha))


static func _draw_metal_block(ci: CanvasItem, g: Array, x: int, y: int, p: Vector2, colors: Dictionary,
		exposed_top: bool, alpha: float) -> void:
	var tile: Color = colors["tile"]
	var dark: Color = colors["tile_dark"]
	var light: Color = colors["tile_light"]
	var top: Color = colors["tile_top"]
	var h := cell_hash(x, y)
	var open_l := not is_solid_cell(g, x - 1, y)
	var open_r := not is_solid_cell(g, x + 1, y)
	var open_b := not is_solid_cell(g, x, y + 1)
	var near := exposed_top or open_l or open_r or open_b or not is_solid_cell(g, x, y - 2) \
		or not is_solid_cell(g, x - 2, y) or not is_solid_cell(g, x + 2, y)
	if not near:
		# deep inside the machine: plain dark plates
		ci.draw_rect(Rect2(p, Vector2(T, T)), Color(dark, alpha))
		if (x + y * 2) % 4 == 0:
			ci.draw_rect(Rect2(p + Vector2(3, 3), Vector2(2, 2)), Color(tile, alpha))
		return
	# one plate per cell, every other one a touch lighter
	var base := tile if (x + y) % 2 == 0 else tile.lerp(dark, 0.3)
	ci.draw_rect(Rect2(p, Vector2(T, T)), Color(dark.darkened(0.25), alpha))
	ci.draw_rect(Rect2(p + Vector2(1, 1), Vector2(T - 2, T - 2)), Color(base, alpha))
	ci.draw_rect(Rect2(p + Vector2(1, 1), Vector2(T - 2, 2)), Color(base.lightened(0.12), alpha))
	# rivets in the corners
	var rivet := Color(light.lightened(0.1), alpha)
	for c in [Vector2(4, 5), Vector2(26, 5), Vector2(4, 25), Vector2(26, 25)]:
		ci.draw_rect(Rect2(p + c, Vector2(3, 3)), rivet)
		ci.draw_rect(Rect2(p + c + Vector2(1, 2), Vector2(2, 1)), Color(dark.darkened(0.3), alpha))
	# a vent slot on some plates, glowing faintly
	if h % 5 == 0:
		for k in 3:
			ci.draw_rect(Rect2(p + Vector2(10, 11 + k * 4), Vector2(12, 2)), Color(dark.darkened(0.4), alpha))
		ci.draw_rect(Rect2(p + Vector2(11, 12), Vector2(10, 1)), Color(colors["liquid"], 0.35 * alpha))
	# edges
	if open_l:
		ci.draw_rect(Rect2(p, Vector2(3, T)), Color(light, alpha))
	if open_r:
		ci.draw_rect(Rect2(p + Vector2(T - 3, 0), Vector2(3, T)), Color(dark.darkened(0.35), alpha))
	if open_b:
		ci.draw_rect(Rect2(p + Vector2(0, T - 4), Vector2(T, 4)), Color(dark.darkened(0.35), alpha))
		if h % 3 == 0:
			# a drip of oil under a ceiling
			ci.draw_rect(Rect2(p + Vector2(6 + h % 18, T), Vector2(2, 3 + h % 4)), Color(0.08, 0.06, 0.05, alpha))
	# a brass trim on top with hazard stripes here and there
	if exposed_top:
		ci.draw_rect(Rect2(p, Vector2(T, 6)), Color(top.darkened(0.3), alpha))
		ci.draw_rect(Rect2(p, Vector2(T, 4)), Color(top, alpha))
		ci.draw_rect(Rect2(p, Vector2(T, 1)), Color(top.lightened(0.35), alpha))
		if h % 4 == 1:
			for k in 4:
				ci.draw_colored_polygon(PackedVector2Array([p + Vector2(k * 8, 6), p + Vector2(k * 8 + 4, 6),
					p + Vector2(k * 8 + 6, 9), p + Vector2(k * 8 + 2, 9)]), Color(0.1, 0.08, 0.06, 0.6 * alpha))


## The Warp Demon's void: black glassy obsidian with faint facets and violet
## light glowing out of cracks near the edges, and a glowing rim on top. Deep
## rock is plain (rects and small polygons only, no circles).
static func _draw_void_block(ci: CanvasItem, g: Array, x: int, y: int, p: Vector2, colors: Dictionary,
		exposed_top: bool, alpha: float) -> void:
	var tile: Color = colors["tile"]
	var dark: Color = colors["tile_dark"]
	var light: Color = colors["tile_light"]
	var top: Color = colors["tile_top"]
	var glow: Color = colors["liquid"]
	var h := cell_hash(x, y)
	var open_l := not is_solid_cell(g, x - 1, y)
	var open_r := not is_solid_cell(g, x + 1, y)
	var open_b := not is_solid_cell(g, x, y + 1)
	var near := exposed_top or open_l or open_r or open_b or not is_solid_cell(g, x, y - 2) \
		or not is_solid_cell(g, x - 2, y) or not is_solid_cell(g, x + 2, y)
	if not near:
		ci.draw_rect(Rect2(p, Vector2(T, T)), Color(dark, alpha))
		if h % 7 == 0:
			ci.draw_rect(Rect2(p + Vector2(4 + h % 20, 6 + (h / 5) % 18), Vector2(2, 2)), Color(glow, 0.25 * alpha))
		return
	ci.draw_rect(Rect2(p, Vector2(T, T)), Color(dark.darkened(0.2), alpha))
	ci.draw_rect(Rect2(p + Vector2(1, 1), Vector2(T - 2, T - 2)), Color(tile, alpha))
	# glassy facets: two slanted shades
	var k := float(h % 12)
	ci.draw_colored_polygon(PackedVector2Array([p + Vector2(1, 1), p + Vector2(14 + k, 1), p + Vector2(4, 18 + k * 0.5),
		p + Vector2(1, 14)]), Color(light, 0.35 * alpha))
	ci.draw_colored_polygon(PackedVector2Array([p + Vector2(T - 1, T - 1), p + Vector2(16 - k * 0.5, T - 1),
		p + Vector2(T - 1, 12 + k)]), Color(dark, 0.7 * alpha))
	# a crack with light seeping out
	if h % 3 == 0:
		var a := p + Vector2(6 + h % 14, 8 + (h / 3) % 10)
		var b := a + Vector2(6, 5)
		var c := b + Vector2(-2, 7)
		ci.draw_line(a, b, Color(glow, 0.8 * alpha), 2.0)
		ci.draw_line(b, c, Color(glow, 0.8 * alpha), 2.0)
		ci.draw_line(a, b, Color(1, 0.9, 1, 0.6 * alpha), 1.0)
	# edges
	if open_l:
		ci.draw_rect(Rect2(p, Vector2(3, T)), Color(light, alpha))
	if open_r:
		ci.draw_rect(Rect2(p + Vector2(T - 3, 0), Vector2(3, T)), Color(dark.darkened(0.35), alpha))
	if open_b:
		ci.draw_rect(Rect2(p + Vector2(0, T - 3), Vector2(T, 3)), Color(dark.darkened(0.35), alpha))
		if h % 4 == 0:
			# a drip of light under a ceiling
			ci.draw_rect(Rect2(p + Vector2(8 + h % 16, T), Vector2(2, 3 + h % 5)), Color(glow, 0.5 * alpha))
	# a glowing violet rim on top, with little shards sticking up
	if exposed_top:
		ci.draw_rect(Rect2(p, Vector2(T, 5)), Color(top.darkened(0.35), alpha))
		ci.draw_rect(Rect2(p, Vector2(T, 3)), Color(top, alpha))
		ci.draw_rect(Rect2(p, Vector2(T, 1)), Color(top.lightened(0.4), alpha))
		if h % 3 == 1:
			var sx := p.x + 5.0 + h % 20
			ci.draw_colored_polygon(PackedVector2Array([Vector2(sx, p.y), Vector2(sx + 2, p.y - 4 - h % 3),
				Vector2(sx + 4, p.y)]), Color(top, alpha))


## The Edit God's world: blocks that look like a level editor's tiles. A dark
## blue square with a glowing grid line round it, a pixel or two of "glitch"
## here and there, and a bright cyan top. Deep blocks are a plain square with
## the grid line (rects only).
static func _draw_grid_block(ci: CanvasItem, g: Array, x: int, y: int, p: Vector2, colors: Dictionary,
		exposed_top: bool, alpha: float) -> void:
	var tile: Color = colors["tile"]
	var dark: Color = colors["tile_dark"]
	var light: Color = colors["tile_light"]
	var top: Color = colors["tile_top"]
	var pink: Color = colors["hazard"]
	var h := cell_hash(x, y)
	var open_l := not is_solid_cell(g, x - 1, y)
	var open_r := not is_solid_cell(g, x + 1, y)
	var open_b := not is_solid_cell(g, x, y + 1)
	var near := exposed_top or open_l or open_r or open_b or not is_solid_cell(g, x, y - 2)
	var line := Color(light, (0.55 if near else 0.3) * alpha)
	ci.draw_rect(Rect2(p, Vector2(T, T)), Color(dark if not near else tile, alpha))
	# the grid line
	ci.draw_rect(Rect2(p, Vector2(T, 1)), line)
	ci.draw_rect(Rect2(p, Vector2(1, T)), line)
	if not near:
		if h % 9 == 0:
			ci.draw_rect(Rect2(p + Vector2(6 + h % 18, 6 + (h / 5) % 18), Vector2(3, 3)), Color(light, 0.3 * alpha))
		return
	# a lighter inner square, like a tile in a palette
	ci.draw_rect(Rect2(p + Vector2(5, 5), Vector2(T - 10, T - 10)), Color(light, 0.18 * alpha))
	ci.draw_rect(Rect2(p + Vector2(5, 5), Vector2(T - 10, 2)), Color(light, 0.35 * alpha))
	# glitch pixels: a few bright squares, now and then a pink one
	if h % 4 == 0:
		ci.draw_rect(Rect2(p + Vector2(3 + h % 22, 4 + (h / 3) % 22), Vector2(4, 4)), Color(top, 0.55 * alpha))
	if h % 11 == 0:
		ci.draw_rect(Rect2(p + Vector2(4 + (h / 7) % 20, 8 + h % 16), Vector2(6, 3)), Color(pink, 0.7 * alpha))
	# edges
	if open_l:
		ci.draw_rect(Rect2(p, Vector2(2, T)), Color(top, 0.6 * alpha))
	if open_r:
		ci.draw_rect(Rect2(p + Vector2(T - 2, 0), Vector2(2, T)), Color(top, 0.35 * alpha))
	if open_b:
		ci.draw_rect(Rect2(p + Vector2(0, T - 2), Vector2(T, 2)), Color(top, 0.35 * alpha))
	if exposed_top:
		ci.draw_rect(Rect2(p, Vector2(T, 4)), Color(top.darkened(0.3), alpha))
		ci.draw_rect(Rect2(p, Vector2(T, 2)), Color(top, alpha))
		if h % 3 == 0:
			# a stray pixel floating just over the top
			ci.draw_rect(Rect2(p + Vector2(4 + h % 22, -5 - h % 3), Vector2(3, 3)), Color(top, 0.6 * alpha))


## The spiders' nest: rock (drawn by _draw_stone_block) wrapped in silk.
## Strands sag under ceilings, little webs fill the corners where a wall
## meets a ceiling, and silk is wound round the edges. Lines and small
## polygons only, like the stone (no circles).
static func _draw_webbing(ci: CanvasItem, g: Array, x: int, y: int, p: Vector2, colors: Dictionary,
		exposed_top: bool, alpha: float) -> void:
	var open_l := not is_solid_cell(g, x - 1, y)
	var open_r := not is_solid_cell(g, x + 1, y)
	var open_b := not is_solid_cell(g, x, y + 1)
	if not (exposed_top or open_l or open_r or open_b):
		return
	var silk := Color(colors["tile_top"], 0.55 * alpha)
	var faint := Color(colors["tile_top"], 0.3 * alpha)
	var h := cell_hash(x + 5, y * 7 + 3)
	if open_b:
		# a strand sagging from the ceiling
		if h % 2 == 0:
			var sag := 8.0 + h % 10
			ci.draw_polyline(PackedVector2Array([p + Vector2(2, T), p + Vector2(10, T + sag * 0.75),
				p + Vector2(18, T + sag), p + Vector2(26, T + sag * 0.7), p + Vector2(32, T + 1)]), silk, 1.0)
		# a loose thread hanging down, now and then with a tiny egg sac
		if h % 5 == 1:
			var lx := 6.0 + h % 20
			var ll := 14.0 + h % 22
			ci.draw_line(p + Vector2(lx, T), p + Vector2(lx, T + ll), faint, 1.0)
			if h % 3 == 0:
				ci.draw_colored_polygon(_lump(p + Vector2(lx, T + ll + 3), 3.0), Color(colors["tile_top"], 0.75 * alpha))
		# a corner web where the ceiling meets a wall below it
		if is_solid_cell(g, x - 1, y + 1) and h % 3 != 2:
			_corner_web(ci, p + Vector2(0, T), 1.0, silk, faint)
		if is_solid_cell(g, x + 1, y + 1) and h % 3 != 1:
			_corner_web(ci, p + Vector2(T, T), -1.0, silk, faint)
	# silk wound round the sides of the rock
	if open_l and h % 3 == 0:
		ci.draw_line(p + Vector2(0, 6 + h % 8), p + Vector2(4, 16 + h % 10), silk, 1.0)
		ci.draw_line(p + Vector2(0, 12 + h % 8), p + Vector2(4, 22 + h % 8), faint, 1.0)
	if open_r and h % 3 == 1:
		ci.draw_line(p + Vector2(T, 6 + h % 8), p + Vector2(T - 4, 16 + h % 10), silk, 1.0)
		ci.draw_line(p + Vector2(T, 12 + h % 8), p + Vector2(T - 4, 22 + h % 8), faint, 1.0)
	if exposed_top and h % 4 == 0:
		# a silky tuft on top
		var tx := 6.0 + h % 18
		ci.draw_line(p + Vector2(tx - 5, -1), p + Vector2(tx, -5), silk, 1.0)
		ci.draw_line(p + Vector2(tx, -5), p + Vector2(tx + 6, -1), silk, 1.0)


## A little web in the corner at `c` (a ceiling above it, a wall to one side:
## `dir` 1 when the wall is on the left). Three spokes and two sagging rings.
static func _corner_web(ci: CanvasItem, c: Vector2, dir: float, silk: Color, faint: Color) -> void:
	var r := 22.0
	var spokes := [Vector2(dir * r, 0), Vector2(dir * r * 0.72, r * 0.72), Vector2(0, r)]
	for v in spokes:
		ci.draw_line(c, c + v, silk, 1.0)
	for k in [0.45, 0.85]:
		var pts := PackedVector2Array()
		for v in spokes:
			pts.append(c + v * k)
		ci.draw_polyline(pts, faint, 1.0)


## A small rounded lump (a hexagon), much cheaper to draw than a circle.
static func _lump(c: Vector2, r: float) -> PackedVector2Array:
	return PackedVector2Array([c + Vector2(r, 0), c + Vector2(r * 0.5, r * 0.85), c + Vector2(-r * 0.5, r * 0.85),
		c + Vector2(-r, 0), c + Vector2(-r * 0.5, -r * 0.85), c + Vector2(r * 0.5, -r * 0.85)])


func _draw_ice(x: int, y: int, p: Vector2) -> void:
	var ice := Color("8fd8f0")
	var deep := Color("4a8fb8")
	draw_rect(Rect2(p, Vector2(T, T)), deep)
	draw_rect(Rect2(p + Vector2(1, 1), Vector2(T - 2, T - 2)), ice.lerp(deep, 0.35 if _is_solid(x, y - 1) else 0.0))
	# shiny streaks
	var h := _hash(x, y)
	var sx := 4.0 + h % 14
	draw_line(p + Vector2(sx, 26), p + Vector2(sx + 9, 8), Color(1, 1, 1, 0.45), 2.0)
	draw_line(p + Vector2(sx + 7, 28), p + Vector2(sx + 12, 18), Color(1, 1, 1, 0.3), 2.0)
	if not _is_solid(x, y - 1):
		draw_rect(Rect2(p, Vector2(T, 5)), Color("eafaff"))
		draw_rect(Rect2(p + Vector2(0, 5), Vector2(T, 2)), Color(1, 1, 1, 0.5))
	if not _is_solid(x, y + 1):
		# icicles
		var i0 := p + Vector2(T, T)
		for k in 3:
			var ix := p.x + 5 + k * 10 + (h / (k + 3)) % 4
			var il := 5.0 + (h / (k + 1)) % 8
			draw_colored_polygon(PackedVector2Array([Vector2(ix - 3, i0.y), Vector2(ix + 3, i0.y), Vector2(ix, i0.y + il)]), ice)


func _is_cloud(x: int, y: int) -> bool:
	if y < 0 or x < 0:
		return false
	if y >= grid.size():
		return true
	var row: String = grid[y]
	return x < row.length() and row[x] == "="


## Clouds (`=`): solid, fluffy and white, for Alexandra's arena in the sky.
## Bumpy lumps along the top and sides, a soft blue shadow underneath.
func _draw_cloud(x: int, y: int, p: Vector2) -> void:
	var white := Color("fbf6ff")
	var soft := Color("e4dcf6")
	var shade := Color("b8b4e0")
	var h := _hash(x, y)
	var up := _is_cloud(x, y - 1)
	var down := _is_cloud(x, y + 1)
	var left := _is_cloud(x - 1, y)
	var right := _is_cloud(x + 1, y)
	var deep := up and _is_cloud(x, y - 2) and left and right
	draw_rect(Rect2(p, Vector2(T, T)), soft if deep else white)
	if deep:
		if h % 3 == 0:
			draw_colored_polygon(_lump(p + Vector2(8 + h % 16, 8 + (h / 7) % 16), 6.0), Color(white, 0.8))
		return
	# soft shading towards the bottom
	draw_rect(Rect2(p + Vector2(0, 18), Vector2(T, 14)), Color(soft, 0.7))
	if not down:
		draw_rect(Rect2(p + Vector2(0, T - 6), Vector2(T, 6)), shade)
		draw_colored_polygon(_lump(p + Vector2(8 + h % 6, T - 4), 7.0), shade)
		draw_colored_polygon(_lump(p + Vector2(22 + h % 5, T - 3), 6.0), shade)
	if not up:
		# fluffy bumps on top (they poke up a little out of the tile)
		draw_colored_polygon(_lump(p + Vector2(7, 4), 9.0 + h % 3), white)
		draw_colored_polygon(_lump(p + Vector2(18, 1), 11.0 + (h / 3) % 3), white)
		draw_colored_polygon(_lump(p + Vector2(28, 5), 8.0 + (h / 5) % 3), white)
		draw_rect(Rect2(p + Vector2(10, -6 - (h % 3)), Vector2(10, 3)), Color(1, 1, 1, 0.9))
	if not left:
		draw_colored_polygon(_lump(p + Vector2(2, 16), 9.0), white)
	if not right:
		draw_colored_polygon(_lump(p + Vector2(T - 2, 14), 9.0), white)
		draw_rect(Rect2(p + Vector2(T - 4, 18), Vector2(4, 10)), Color(shade, 0.6))
