extends Node2D
## The level editor (title screen → CREATE → a level): drag things from the
## palette at the bottom into the level, paint ground, and press PLAY (top
## middle) to try it. Your levels are saved as text files in Game.MY_LEVELS_DIR
## (the same format as levels/), every time you change something.
##
## Mouse / touch: BUILD drags and paints, ERASE rubs things out, MOVE slides the
## view. Things already in the level can be dragged to a new spot (drop them on
## the palette to throw them away). Right or middle mouse button drags the view
## too, the wheel zooms, arrows / WASD scroll, Ctrl+Z / Ctrl+Y undo and redo.

const T := 32
const CHUNK_COLUMNS := 16
const MIN_WIDTH := 40
const MAX_WIDTH := 800
const GROW_BY := 20  # columns added when you build near the right end
const MIN_HEIGHT := 20
const MAX_HEIGHT := 40
const MAX_UNDO := 60
const ZOOM_MIN := 0.35
const ZOOM_MAX := 1.6
const TOP_BAR := 60.0
const PANEL_HEIGHT := 176.0

const UI = preload("res://scripts/ui/ui.gd")
const Icons = preload("res://scripts/ui/editor_icons.gd")
const LevelData = preload("res://scripts/level_data.gd")
const TileChunk = preload("res://scripts/tile_chunk.gd")
const SkyBg = preload("res://scripts/sky.gd")
const Scenery = preload("res://scripts/scenery.gd")

const ABILITIES := [["double", "DOUBLE JUMP"], ["dash", "DASH"], ["wall", "WALL JUMP"], ["slam", "GROUND SLAM"]]


## The cells that aren't plain ground (spikes, fake walls...) for one slice of columns.
class CellLayer extends Node2D:
	var editor: Node2D
	var x_from := 0
	var x_to := 0

	func _draw() -> void:
		var g: Array = editor.grid
		for y in g.size():
			var row: String = g[y]
			for x in range(x_from, mini(x_to, row.length())):
				if Icons.is_cell(row[x]):
					Icons.draw_cell(self, g, x, y, editor.colors)
				elif row[x] == "m":
					Icons.draw_magma_glow(self, Vector2(x * T, y * T))


## One placed thing (or the palette's picture of it).
class Icon extends Node2D:
	var ch := ""
	var colors := {}

	func _draw() -> void:
		Icons.draw_object(self, ch, colors)


## A cell drawn on its own (palette buttons for ground, ice, spikes...).
class CellIcon extends Node2D:
	var ch := ""
	var colors := {}

	func _draw() -> void:
		var g := [ch]
		if Icons.is_tile(ch):
			if ch == "#" or ch == "m":
				TileChunk.draw_block(self, g, 0, 0, colors)
				if ch == "m":
					Icons.draw_magma_glow(self, Vector2.ZERO)
			elif ch == "-":
				var plank: Color = colors["platform"]
				draw_rect(Rect2(0, 0, T, 10), plank.darkened(0.3))
				draw_rect(Rect2(0, 0, T, 7), plank)
				draw_rect(Rect2(0, 0, T, 2), plank.lightened(0.25))
			elif ch == "I":
				draw_rect(Rect2(0, 0, T, T), Color("4a8fb8"))
				draw_rect(Rect2(1, 1, T - 2, T - 2), Color("8fd8f0"))
				draw_line(Vector2(8, 26), Vector2(17, 8), Color(1, 1, 1, 0.45), 2.0)
				draw_rect(Rect2(0, 0, T, 5), Color("eafaff"))
			elif ch == "=":
				draw_rect(Rect2(0, 6, T, T - 6), Color("fbf6ff"))
				draw_rect(Rect2(0, T - 6, T, 6), Color("b8b4e0"))
				draw_colored_polygon(TileChunk._lump(Vector2(9, 8), 9.0), Color("fbf6ff"))
				draw_colored_polygon(TileChunk._lump(Vector2(22, 6), 10.0), Color("fbf6ff"))
		else:
			Icons.draw_cell(self, g, 0, 0, colors)


## Grid lines and the edges of the level.
class GridLines extends Node2D:
	var editor: Node2D

	func _draw() -> void:
		var cam: Camera2D = editor.camera
		var half := get_viewport_rect().size * 0.5 / cam.zoom.x
		var view := Rect2(cam.position - half, half * 2.0)
		var w: int = editor.width
		var h: int = editor.height
		var line := Color(1, 1, 1, 0.07)
		var x0 := maxi(0, floori(view.position.x / T))
		var x1 := mini(w, ceili(view.end.x / T))
		var y0 := maxi(0, floori(view.position.y / T))
		var y1 := mini(h, ceili(view.end.y / T))
		for x in range(x0, x1 + 1):
			draw_line(Vector2(x * T, y0 * T), Vector2(x * T, y1 * T), line, 1.0)
		for y in range(y0, y1 + 1):
			draw_line(Vector2(x0 * T, y * T), Vector2(x1 * T, y * T), line, 1.0)
		# dim everything outside the level
		var shade := Color(0, 0, 0, 0.45)
		var big := view.grow(T * 4)
		draw_rect(Rect2(big.position.x, big.position.y, -big.position.x, big.size.y), shade)
		draw_rect(Rect2(w * T, big.position.y, big.end.x - w * T, big.size.y), shade)
		draw_rect(Rect2(0, h * T, w * T, maxf(big.end.y - h * T, 0.0)), shade)
		draw_rect(Rect2(0, big.position.y, w * T, maxf(-big.position.y, 0.0)), shade)
		draw_rect(Rect2(0, 0, w * T, h * T), Color(Config.COLOR_BONE, 0.35), false, 2.0)


## The square under the pointer.
class Cursor extends Node2D:
	var cell := Vector2i(-1, -1)
	var erase := false

	func _draw() -> void:
		if cell.x < 0:
			return
		var col := Config.COLOR_ACCENT if erase else Config.COLOR_BONE
		var r := Rect2(Vector2(cell) * T, Vector2(T, T))
		draw_rect(r, Color(col, 0.12))
		draw_rect(r, Color(col, 0.8), false, 2.0)


var path := ""
var info := {}  # name, theme, abilities, banner, signs (number -> text)
var grid: Array = []
var width := 0
var height := 0
var colors := {}
var camera: Camera2D

var tool := "build"  # "build", "erase" or "move"
var brush := "#"

var _world: Node2D
var _bg_nodes: Array = []
var _chunks: Array = []  # [TileChunk, CellLayer] per slice of columns
var _icons := {}  # Vector2i -> Icon
var _icon_layer: Node2D
var _grid_lines: GridLines
var _cursor: Cursor
var _ghost: Node2D  # the thing being dragged

var _undo: Array = []
var _redo: Array = []
var _before = null  # the level before this stroke (for undo)
var _changed := false

# what the pointer is doing
var _painting := false
var _panning := false
var _pan_last := Vector2.ZERO
var _last_cell := Vector2i(-1, -1)
var _drag_ch := ""  # dragging this (from the palette, or picked up from the level)
var _drag_from := Vector2i(-1, -1)  # where a picked-up thing came from (-1: from the palette)
var _drag_start := Vector2.ZERO
var _dragged := false  # moved far enough to count as a drag
var _press_cell := Vector2i(-1, -1)  # pressed on a thing: a tap edits it, a drag moves it
var _placed_sign := ""  # a sign placed this stroke: ask for its words afterwards
var _signed := false

# UI
var _ui: Control
var _top: Control
var _panel: Control
var _name_label: Label
var _tip_label: Label
var _toast: Label
var _toast_tween: Tween
var _tool_buttons := {}
var _tab_buttons: Array = []
var _items_box: HFlowContainer
var _item_buttons := {}  # map char -> palette Control
var _tab := 0
var _undo_button: Button
var _redo_button: Button
var _settings_layer: Control
var _name_edit: LineEdit
var _banner_edit: LineEdit
var _theme_label: Label
var _size_label: Label
var _ability_buttons := {}
var _sign_layer: Control
var _sign_edit: TextEdit
var _sign_title: Label
var _sign_num := ""


func _ready() -> void:
	path = Game.custom_path
	if path == "" or not FileAccess.file_exists(path):
		path = Game.new_my_level()
		Game.custom_path = path
	var data := LevelData.load_level(path)
	info = {
		"name": data["name"], "theme": data["theme"], "abilities": data["abilities"],
		"banner": data["banner"], "signs": (data["signs"] as Dictionary).duplicate(),
	}
	if not Config.THEMES.has(info["theme"]):
		info["theme"] = Config.DEFAULT_THEME
	grid = data["grid"]
	width = maxi(data["width"], MIN_WIDTH)
	height = clampi(data["height"], MIN_HEIGHT, MAX_HEIGHT)
	while grid.size() > height:
		grid.pop_front()
	for y in grid.size():
		grid[y] = (grid[y] as String).rpad(width, ".")

	# the editor's camera moves every frame (not with physics), so no interpolation
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	camera = Camera2D.new()
	add_child(camera)
	camera.make_current()
	_world = Node2D.new()
	add_child(_world)
	_build_world()
	_build_ui()

	var view: Dictionary = Game.editor_view if Game.editor_view.get("path", "") == path else {}
	camera.zoom = Vector2.ONE * float(view.get("zoom", 1.0))
	camera.position = view.get("pos", _start_view())
	if view.has("brush"):
		brush = view["brush"]
	_show_tab(int(view.get("tab", 0)))
	_select(brush)
	_set_tool(view.get("tool", "build"))
	_clamp_camera()
	_update_undo_buttons()


func _start_view() -> Vector2:
	var p := find_char("P")
	var half := get_viewport_rect().size * 0.5
	var x := half.x - T
	if p.x >= 0:
		x = maxf(x, p.x * T - half.x * 0.3)
	return Vector2(x, height * T - (half.y - PANEL_HEIGHT - 10.0))


# ---------------------------------------------------------------------
#  The level picture
# ---------------------------------------------------------------------
func _build_world() -> void:
	for c in _world.get_children():
		c.queue_free()
	for n in _bg_nodes:
		n.queue_free()
	_bg_nodes.clear()
	_chunks.clear()
	_icons.clear()
	colors = Config.get_theme_colors(info["theme"])
	_build_background()
	_ensure_chunks()
	_icon_layer = Node2D.new()
	_icon_layer.z_index = 2
	_world.add_child(_icon_layer)
	for y in height:
		var row: String = grid[y]
		for x in width:
			if Icons.is_object(row[x]):
				_add_icon(Vector2i(x, y), row[x])
	_grid_lines = GridLines.new()
	_grid_lines.editor = self
	_grid_lines.z_index = 3
	_world.add_child(_grid_lines)
	_cursor = Cursor.new()
	_cursor.z_index = 4
	_world.add_child(_cursor)
	_ghost = Icon.new()
	_ghost.z_index = 5
	_ghost.modulate.a = 0.75
	_ghost.visible = false
	_world.add_child(_ghost)


func _build_background() -> void:
	var sky_layer := CanvasLayer.new()
	sky_layer.layer = -100
	add_child(sky_layer)
	var sky := SkyBg.new()
	sky.colors = colors
	sky_layer.add_child(sky)
	_bg_nodes.append(sky_layer)
	var parallax := ParallaxBackground.new()
	parallax.layer = -99
	add_child(parallax)
	_bg_nodes.append(parallax)
	for l in [[0.15, colors["far"], 0.0, 3], [0.4, colors["near"], 1.0, 9]]:
		var pl := ParallaxLayer.new()
		pl.motion_scale = Vector2(l[0], 0.0)
		pl.motion_mirroring = Vector2(Scenery.SEGMENT, 0)
		parallax.add_child(pl)
		var s := Scenery.new()
		s.kind = colors["scenery"]
		s.color = l[1]
		s.depth = l[2]
		s.seed_value = l[3]
		pl.add_child(s)


## One TileChunk and one CellLayer for every 16 columns.
func _ensure_chunks() -> void:
	while _chunks.size() * CHUNK_COLUMNS < width:
		var x0 := _chunks.size() * CHUNK_COLUMNS
		var chunk := TileChunk.new()
		chunk.grid = grid
		chunk.x_from = x0
		chunk.x_to = x0 + CHUNK_COLUMNS
		chunk.colors = colors
		_world.add_child(chunk)
		var cells := CellLayer.new()
		cells.editor = self
		cells.x_from = x0
		cells.x_to = x0 + CHUNK_COLUMNS
		cells.z_index = 1
		_world.add_child(cells)
		_chunks.append([chunk, cells])


func _add_icon(cell: Vector2i, ch: String) -> void:
	var icon := Icon.new()
	icon.ch = ch
	icon.colors = colors
	icon.position = Vector2(cell) * T + Vector2(T, T) * 0.5 + Icons.offset(ch)
	_icon_layer.add_child(icon)
	_icons[cell] = icon


## Redraws what changed at a cell (and its neighbours, whose edges may change).
func _cell_changed(cell: Vector2i) -> void:
	if _icons.has(cell):
		_icons[cell].queue_free()
		_icons.erase(cell)
	var ch := get_char(cell)
	if Icons.is_object(ch):
		_add_icon(cell, ch)
	var i := cell.x / CHUNK_COLUMNS
	for k in [i - 1, i, i + 1]:
		if k >= 0 and k < _chunks.size():
			_chunks[k][0].queue_redraw()
			_chunks[k][1].queue_redraw()


# ---------------------------------------------------------------------
#  The map
# ---------------------------------------------------------------------
func get_char(cell: Vector2i) -> String:
	if cell.x < 0 or cell.y < 0 or cell.x >= width or cell.y >= height:
		return ""
	return (grid[cell.y] as String)[cell.x]


func _set_char(cell: Vector2i, ch: String) -> void:
	var row: String = grid[cell.y]
	if row[cell.x] == ch:
		return
	grid[cell.y] = row.substr(0, cell.x) + ch + row.substr(cell.x + 1)
	_changed = true
	_cell_changed(cell)


func find_char(ch: String) -> Vector2i:
	for y in height:
		var x := (grid[y] as String).find(ch)
		if x >= 0:
			return Vector2i(x, y)
	return Vector2i(-1, -1)


func _count(ch: String) -> int:
	var n := 0
	for row in grid:
		n += (row as String).count(ch)
	return n


func _in_level(cell: Vector2i) -> bool:
	return cell.x >= 0 and cell.y >= 0 and cell.x < width and cell.y < height


## Puts `ch` at `cell`, keeping the rules (one start, one exit, one boss...).
## `new_sign`: the palette's sign, which gets the next free number.
func _place(cell: Vector2i, ch: String, new_sign: bool = false) -> bool:
	if not _in_level(cell):
		return false
	var old := get_char(cell)
	if old == "P" and ch != "P":
		_say("That's where the skull starts. Drag it somewhere else first!")
		return false
	if old == ch and not new_sign:
		return false
	if new_sign:
		ch = ""
		for n in range(1, 10):
			if _count(str(n)) == 0:
				ch = str(n)
				break
		if ch == "":
			_say("That's all 9 signs! Take one away to make a new one.")
			return false
		info["signs"][ch] = ""
		_placed_sign = ch
	if WARP_LETTERS.contains(ch) and _count(ch) >= 2:
		_say("Portals come in twos, and this colour has two already. Try another colour!")
		return false
	if Icons.UNIQUE_CHARS.contains(ch):
		var others := Icons.BOSS_CHARS if Icons.BOSS_CHARS.contains(ch) else ch
		for y in height:
			var row: String = grid[y]
			for x in width:
				if others.contains(row[x]) and Vector2i(x, y) != cell:
					_set_char(Vector2i(x, y), ".")
	if Icons.is_sign(old) and old != ch:
		info["signs"].erase(old)
	_grow_if_needed(cell.x)
	_set_char(cell, ch)
	return true


const WARP_LETTERS := "abcdefgh"


func _erase(cell: Vector2i) -> void:
	var old := get_char(cell)
	if old == "" or old == ".":
		return
	if old == "P":
		_say("The skull needs somewhere to start! Drag it to move it.")
		return
	if Icons.is_sign(old):
		info["signs"].erase(old)
	_set_char(cell, ".")


## Building near the right end makes the level longer.
func _grow_if_needed(x: int) -> void:
	if x < width - 8 or width >= MAX_WIDTH:
		return
	var add := mini(GROW_BY, MAX_WIDTH - width)
	width += add
	for y in height:
		grid[y] = (grid[y] as String) + ".".repeat(add)
	_ensure_chunks()
	_grid_lines.queue_redraw()
	_changed = true


func _snapshot() -> Dictionary:
	return {"grid": grid.duplicate(), "signs": (info["signs"] as Dictionary).duplicate(),
		"width": width, "height": height, "info": info.duplicate(true)}


func _restore(s: Dictionary) -> void:
	var old_width := width
	var old_height := height
	grid.clear()
	grid.append_array(s["grid"])  # the tile chunks keep the same array
	width = s["width"]
	height = s["height"]
	var theme_changed: bool = s["info"]["theme"] != info["theme"]
	info = (s["info"] as Dictionary).duplicate(true)
	info["signs"] = (s["signs"] as Dictionary).duplicate()
	if theme_changed or width < old_width or height != old_height:
		_build_world()
		_recolor_palette()
	else:
		_ensure_chunks()
		for c in _icons:
			_icons[c].queue_free()
		_icons.clear()
		for y in height:
			var row: String = grid[y]
			for x in width:
				if Icons.is_object(row[x]):
					_add_icon(Vector2i(x, y), row[x])
		for pair in _chunks:
			pair[0].queue_redraw()
			pair[1].queue_redraw()
	_grid_lines.queue_redraw()
	_refresh_settings()
	_name_label.text = info["name"]


func _begin_stroke() -> void:
	_before = _snapshot()
	_changed = false
	_placed_sign = ""
	_signed = false


func _end_stroke() -> void:
	if _before != null and _changed:
		_undo.append(_before)
		if _undo.size() > MAX_UNDO:
			_undo.pop_front()
		_redo.clear()
		save()
	_before = null
	_changed = false
	_update_undo_buttons()
	if _placed_sign != "":
		var n := _placed_sign
		_placed_sign = ""
		_open_sign(n)


func undo() -> void:
	if _undo.is_empty():
		return
	_redo.append(_snapshot())
	_restore(_undo.pop_back())
	save()
	_update_undo_buttons()
	Sfx.play("click", 0.8)


func redo() -> void:
	if _redo.is_empty():
		return
	_undo.append(_snapshot())
	_restore(_redo.pop_back())
	save()
	_update_undo_buttons()
	Sfx.play("click", 1.1)


func _update_undo_buttons() -> void:
	if _undo_button:
		_undo_button.disabled = _undo.is_empty()
		_redo_button.disabled = _redo.is_empty()


func save() -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		_say("Oops, the level couldn't be saved.")
		return
	f.store_string(LevelData.to_text(info, grid))
	f.close()


# ---------------------------------------------------------------------
#  Pointer
# ---------------------------------------------------------------------
func _modal() -> bool:
	return _settings_layer.visible or _sign_layer.visible


func _over_ui(p: Vector2) -> bool:
	return _top.get_global_rect().has_point(p) or _panel.get_global_rect().has_point(p)


func _world_pos(screen: Vector2) -> Vector2:
	return get_canvas_transform().affine_inverse() * screen


func _cell_at(screen: Vector2) -> Vector2i:
	var w := _world_pos(screen)
	return Vector2i(floori(w.x / T), floori(w.y / T))


func _input(event: InputEvent) -> void:
	if _modal():
		return
	if event is InputEventMouseButton:
		_mouse_button(event)
	elif event is InputEventMouseMotion:
		_mouse_motion(event)
	elif event is InputEventKey and event.pressed and not event.echo:
		_key(event)


func _mouse_button(e: InputEventMouseButton) -> void:
	var p := e.position
	if e.pressed and e.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		if not _over_ui(p):
			zoom_at(1.12 if e.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0 / 1.12, p)
			get_viewport().set_input_as_handled()
		return
	if e.button_index in [MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MIDDLE]:
		if e.pressed and not _over_ui(p):
			_panning = true
			_pan_last = p
			get_viewport().set_input_as_handled()
		elif not e.pressed:
			_panning = false
		return
	if e.button_index != MOUSE_BUTTON_LEFT:
		return
	if e.pressed:
		if _over_ui(p):
			return  # the buttons handle it (a palette item starts a drag itself)
		get_viewport().set_input_as_handled()
		_press(p)
	else:
		_release(p)


func _press(p: Vector2) -> void:
	var cell := _cell_at(p)
	if tool == "move":
		_panning = true
		_pan_last = p
		return
	_begin_stroke()
	_last_cell = cell
	if tool == "erase":
		_painting = true
		_erase(cell)
		return
	var here := get_char(cell)
	if Icons.is_object(here):
		# a thing already in the level: drag it to move it, tap it to change it
		_press_cell = cell
		_drag_start = p
		return
	_painting = true
	_paint(cell)


func _paint(cell: Vector2i) -> void:
	if not _in_level(cell):
		return
	if brush == Icons.SIGN:
		if not _signed:  # one new sign per stroke
			_signed = true
			_place(cell, brush, true)
		return
	_place(cell, brush)


func _mouse_motion(e: InputEventMouseMotion) -> void:
	var p := e.position
	if _panning:
		camera.position -= (p - _pan_last) / camera.zoom.x
		_pan_last = p
		_clamp_camera()
		return
	if _drag_ch != "":
		if not _dragged and p.distance_to(_drag_start) > 8.0:
			_dragged = true
		_ghost.visible = _dragged and not _over_ui(p)
		var cell := _cell_at(p)
		_ghost.position = Vector2(cell) * T + Vector2(T, T) * 0.5 + Icons.offset(_drag_ch)
		_show_cursor(cell if _ghost.visible and _in_level(cell) else Vector2i(-1, -1))
		_ghost.queue_redraw()
		return
	var cell := _cell_at(p)
	if _press_cell.x >= 0:
		if cell != _press_cell and p.distance_to(_drag_start) > 8.0:
			_pick_up(_press_cell, p)
		return
	if _painting:
		for c in _line(_last_cell, cell):
			if tool == "erase":
				_erase(c)
			else:
				_paint(c)
		_last_cell = cell
	_show_cursor(cell if not _over_ui(p) and _in_level(cell) and tool != "move" else Vector2i(-1, -1))


func _release(p: Vector2) -> void:
	if _panning:
		_panning = false
		return
	if _drag_ch != "":
		_drop(p)
		return
	if _press_cell.x >= 0:
		# a tap on a thing: open a sign, or swap it for what's in your hand
		var cell := _press_cell
		_press_cell = Vector2i(-1, -1)
		var here := get_char(cell)
		if Icons.is_sign(here):
			_end_stroke()
			_open_sign(here)
			return
		if brush == Icons.SIGN:
			_place(cell, brush, true)
		elif here != brush:
			_place(cell, brush)
		_end_stroke()
		return
	if _painting:
		_painting = false
		_end_stroke()


## Every cell on the way from a to b, so fast strokes don't leave gaps.
func _line(a: Vector2i, b: Vector2i) -> Array:
	var out := []
	var n := maxi(absi(b.x - a.x), absi(b.y - a.y))
	if n == 0:
		return [b]
	for i in range(1, n + 1):
		var t := float(i) / n
		out.append(Vector2i(roundi(lerpf(a.x, b.x, t)), roundi(lerpf(a.y, b.y, t))))
	return out


## A palette button was pressed: pick that thing, and drag it into the level.
func _palette_press(ch: String) -> void:
	_select(ch)
	if tool != "build":
		_set_tool("build")
	_drag_ch = ch
	_drag_from = Vector2i(-1, -1)
	_drag_start = get_viewport().get_mouse_position()
	_dragged = false
	_ghost_for(ch)


## Lifts a thing out of the level to move it.
func _pick_up(cell: Vector2i, p: Vector2) -> void:
	_press_cell = Vector2i(-1, -1)
	_drag_ch = get_char(cell)
	_drag_from = cell
	_drag_start = p
	_dragged = true
	_set_char(cell, ".")  # a sign keeps its words while it's moved
	_ghost_for(_drag_ch)
	_ghost.visible = true
	Sfx.play("hover")


func _ghost_for(ch: String) -> void:
	var shown := ch
	_ghost.ch = shown
	_ghost.colors = colors
	_ghost.queue_redraw()
	# cells (ground, spikes...) are drawn with a CellIcon
	for c in _ghost.get_children():
		c.queue_free()
	if not Icons.is_object(ch):
		var ci := CellIcon.new()
		ci.ch = ch
		ci.colors = colors
		_ghost.add_child(ci)
		_ghost.ch = ""


func _drop(p: Vector2) -> void:
	var ch := _drag_ch
	var from := _drag_from
	_drag_ch = ""
	_drag_from = Vector2i(-1, -1)
	_ghost.visible = false
	_show_cursor(Vector2i(-1, -1))
	if from.x < 0:
		# from the palette
		if _dragged and not _over_ui(p):
			_begin_stroke()
			var cell := _cell_at(p)
			if _place(cell, ch, ch == Icons.SIGN):
				Sfx.play("click")
			_end_stroke()
		return
	# moving a thing that was in the level
	var cell := _cell_at(p)
	if _panel.get_global_rect().has_point(p) and ch != "P":
		if Icons.is_sign(ch):
			info["signs"].erase(ch)
		_say("Thrown away!")
		Sfx.play("click", 0.6)
	elif _over_ui(p) or not _in_level(cell) or (get_char(cell) == "P" and ch != "P") \
			or not _place(cell, ch):
		_set_char(from, ch)  # back where it was
	_end_stroke()


func _show_cursor(cell: Vector2i) -> void:
	if _cursor.cell != cell or _cursor.erase != (tool == "erase"):
		_cursor.cell = cell
		_cursor.erase = tool == "erase"
		_cursor.queue_redraw()


func _key(e: InputEventKey) -> void:
	if e.ctrl_pressed or e.meta_pressed:
		if e.keycode == KEY_Z and e.shift_pressed or e.keycode == KEY_Y:
			redo()
			get_viewport().set_input_as_handled()
		elif e.keycode == KEY_Z:
			undo()
			get_viewport().set_input_as_handled()
		return
	match e.keycode:
		KEY_ESCAPE:
			_back()
		KEY_B:
			_set_tool("build")
		KEY_E:
			_set_tool("erase")
		KEY_M:
			_set_tool("move")
		KEY_EQUAL, KEY_KP_ADD:
			zoom_at(1.2, get_viewport_rect().size * 0.5)
		KEY_MINUS, KEY_KP_SUBTRACT:
			zoom_at(1.0 / 1.2, get_viewport_rect().size * 0.5)
		KEY_ENTER, KEY_KP_ENTER:
			play()


func _process(delta: float) -> void:
	if _modal():
		return
	var move := Vector2.ZERO
	if Input.is_key_pressed(KEY_LEFT) or Input.is_key_pressed(KEY_A):
		move.x -= 1
	if Input.is_key_pressed(KEY_RIGHT) or Input.is_key_pressed(KEY_D):
		move.x += 1
	if Input.is_key_pressed(KEY_UP) or Input.is_key_pressed(KEY_W):
		move.y -= 1
	if Input.is_key_pressed(KEY_DOWN) or Input.is_key_pressed(KEY_S):
		move.y += 1
	if move != Vector2.ZERO and not Input.is_key_pressed(KEY_CTRL):
		camera.position += move * 700.0 * delta / camera.zoom.x
		_clamp_camera()


func zoom_at(factor: float, screen: Vector2) -> void:
	var before := _world_pos(screen)
	var z := clampf(camera.zoom.x * factor, ZOOM_MIN, ZOOM_MAX)
	camera.zoom = Vector2(z, z)
	# keep the spot under the pointer still
	var half := get_viewport_rect().size * 0.5
	camera.position = before - (screen - half) / z
	_clamp_camera()


## Keeps the middle of the screen over the level, so it can't get lost.
func _clamp_camera() -> void:
	camera.position = camera.position.clamp(Vector2.ZERO,
		Vector2(width * T, height * T + PANEL_HEIGHT * 0.5 / camera.zoom.x))
	_grid_lines.queue_redraw()


# ---------------------------------------------------------------------
#  Buttons
# ---------------------------------------------------------------------
func play() -> void:
	save()
	Game.editor_view = {"path": path, "pos": camera.position, "zoom": camera.zoom.x, "brush": brush,
		"tab": _tab, "tool": tool}
	if find_char("E").x < 0:
		Game.editor_view["warn"] = true
	Sfx.play("click")
	if Game.is_building():
		Game.play_builder()
	else:
		Game.play_custom(path)


func _back() -> void:
	if _modal():
		return
	save()
	Game.editor_view = {"path": path, "pos": camera.position, "zoom": camera.zoom.x, "brush": brush,
		"tab": _tab, "tool": tool}
	if Game.is_building():
		Game.play_builder()
	else:
		Game.goto_my_levels()


func _set_tool(t: String) -> void:
	tool = t
	for k in _tool_buttons:
		_style_toggle(_tool_buttons[k], k == t)
	_show_cursor(Vector2i(-1, -1))


func _select(ch: String) -> void:
	brush = ch
	for k in _item_buttons:
		_item_buttons[k].queue_redraw()
	var d := Icons.describe(ch)
	_tip_label.text = "%s:  %s" % [d[0], d[1]]


func _say(text: String) -> void:
	_toast.text = text
	if _toast_tween:
		_toast_tween.kill()
	_toast.modulate.a = 1.0
	_toast_tween = create_tween()
	_toast_tween.tween_interval(2.2)
	_toast_tween.tween_property(_toast, "modulate:a", 0.0, 0.5)


# ---------------------------------------------------------------------
#  UI
# ---------------------------------------------------------------------
func _build_ui() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 10
	add_child(layer)
	_ui = Control.new()
	_ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(_ui)

	# --- top bar: BACK and the name on the left, PLAY in the middle, the rest on the right
	_top = Control.new()
	_top.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	_top.offset_bottom = TOP_BAR
	_top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.add_child(_top)
	var left := HBoxContainer.new()
	left.position = Vector2(12, 10)
	left.add_theme_constant_override("separation", 10)
	_top.add_child(left)
	var back := _small_button("BACK", 80)
	back.pressed.connect(_back)
	left.add_child(back)
	_name_label = UI.make_label(info["name"], 18, Config.COLOR_BONE, HORIZONTAL_ALIGNMENT_LEFT)
	_name_label.add_theme_color_override("font_outline_color", Config.COLOR_BG)
	_name_label.add_theme_constant_override("outline_size", 6)
	_name_label.custom_minimum_size = Vector2(0, 40)
	_name_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_name_label.clip_text = true
	_name_label.custom_minimum_size.x = 210
	_name_label.mouse_filter = Control.MOUSE_FILTER_STOP
	_name_label.gui_input.connect(func(ev):
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
			_show_settings(true))
	left.add_child(_name_label)

	var play_button := UI.make_button("PLAY", true, 150)
	play_button.focus_mode = Control.FOCUS_NONE
	play_button.custom_minimum_size = Vector2(150, 50)
	play_button.add_theme_font_size_override("font_size", 24)
	play_button.alignment = HORIZONTAL_ALIGNMENT_CENTER
	for state in ["normal", "hover", "pressed"]:
		var sb: StyleBoxFlat = play_button.get_theme_stylebox(state).duplicate()
		sb.content_margin_left = 40
		sb.set_corner_radius_all(25)
		play_button.add_theme_stylebox_override(state, sb)
	play_button.draw.connect(func():
		var c := Vector2(32, play_button.size.y * 0.5)
		play_button.draw_colored_polygon(PackedVector2Array([c + Vector2(-8, -11), c + Vector2(12, 0),
			c + Vector2(-8, 11)]), Config.COLOR_BONE))
	play_button.pressed.connect(play)
	play_button.set_anchors_preset(Control.PRESET_CENTER_TOP)
	play_button.offset_left = -75
	play_button.offset_right = 75
	play_button.offset_top = 6
	play_button.offset_bottom = 56
	_top.add_child(play_button)

	var right := HBoxContainer.new()
	right.add_theme_constant_override("separation", 8)
	right.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	right.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	right.offset_right = -12
	right.offset_top = 10
	_top.add_child(right)
	var zoom_out := _small_button("-", 40)
	zoom_out.pressed.connect(func(): zoom_at(1.0 / 1.25, get_viewport_rect().size * 0.5))
	right.add_child(zoom_out)
	var zoom_in := _small_button("+", 40)
	zoom_in.pressed.connect(func(): zoom_at(1.25, get_viewport_rect().size * 0.5))
	right.add_child(zoom_in)
	_undo_button = _small_button("UNDO", 70)
	_undo_button.pressed.connect(undo)
	right.add_child(_undo_button)
	_redo_button = _small_button("REDO", 70)
	_redo_button.pressed.connect(redo)
	right.add_child(_redo_button)
	var settings := _small_button("SETTINGS", 100)
	settings.pressed.connect(_show_settings.bind(true))
	right.add_child(settings)

	_toast = UI.make_label("", 18, Config.COLOR_GOLD)
	_toast.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_toast.offset_top = TOP_BAR + 10
	_toast.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_toast.add_theme_color_override("font_outline_color", Config.COLOR_BG)
	_toast.add_theme_constant_override("outline_size", 7)
	_toast.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast.modulate.a = 0.0
	_ui.add_child(_toast)

	_build_panel()
	_build_settings()
	_build_sign_dialog()
	if Game.editor_view.get("warn", false) and Game.editor_view.get("path", "") == path:
		Game.editor_view.erase("warn")
		_say("Tip: add an EXIT (in STUFF) so your level can be finished!")


func _build_panel() -> void:
	_panel = PanelContainer.new()
	var sb := UI.style_box(Color(Config.COLOR_PANEL, 0.95), Color(Config.COLOR_ACCENT, 0.6), 2, 12)
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	_panel.add_theme_stylebox_override("panel", sb)
	_panel.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_panel.offset_top = -PANEL_HEIGHT
	_panel.offset_left = 6
	_panel.offset_right = -6
	_panel.offset_bottom = -6
	_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_ui.add_child(_panel)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	_panel.add_child(row)

	var tools := VBoxContainer.new()
	tools.add_theme_constant_override("separation", 6)
	row.add_child(tools)
	for t in [["build", "BUILD"], ["erase", "ERASE"], ["move", "MOVE"]]:
		var b := _small_button(t[1], 96)
		b.custom_minimum_size.y = 40
		b.pressed.connect(_set_tool.bind(t[0]))
		tools.add_child(b)
		_tool_buttons[t[0]] = b

	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation", 6)
	row.add_child(right)
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 6)
	right.add_child(tabs)
	for i in Icons.TABS.size():
		var b := _small_button(Icons.TABS[i][0], 0)
		b.custom_minimum_size = Vector2(88, 30)
		b.pressed.connect(_show_tab.bind(i))
		tabs.add_child(b)
		_tab_buttons.append(b)
	_tip_label = UI.make_label("", 14, Config.COLOR_MUTED, HORIZONTAL_ALIGNMENT_RIGHT)
	_tip_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tip_label.clip_text = true
	_tip_label.custom_minimum_size.x = 100
	tabs.add_child(_tip_label)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	right.add_child(scroll)
	_items_box = HFlowContainer.new()
	_items_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_items_box.add_theme_constant_override("h_separation", 6)
	_items_box.add_theme_constant_override("v_separation", 6)
	scroll.add_child(_items_box)


func _show_tab(i: int) -> void:
	_tab = clampi(i, 0, Icons.TABS.size() - 1)
	for k in _tab_buttons.size():
		_style_toggle(_tab_buttons[k], k == _tab)
	for c in _items_box.get_children():
		c.queue_free()
	_item_buttons.clear()
	for item in Icons.TABS[_tab][1]:
		_items_box.add_child(_palette_item(item[0]))


## A palette button: a picture of the thing. Press to pick it, drag it into the level.
func _palette_item(ch: String) -> Control:
	var size := 52.0
	var c := Control.new()
	c.custom_minimum_size = Vector2(size, size)
	c.mouse_filter = Control.MOUSE_FILTER_STOP
	c.tooltip_text = Icons.describe(ch)[0]
	c.draw.connect(func():
		var on := brush == ch
		var sb := UI.style_box(Color(Config.COLOR_ACCENT, 0.35) if on else Color(0, 0, 0, 0.3),
			Config.COLOR_BONE if on else Color(Config.COLOR_BONE, 0.2), 2, 8)
		c.draw_style_box(sb, Rect2(Vector2.ZERO, c.size)))
	var clip := Control.new()
	clip.clip_contents = true
	clip.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	clip.offset_left = 3
	clip.offset_top = 3
	clip.offset_right = -3
	clip.offset_bottom = -3
	clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.add_child(clip)
	var inner := size - 6.0
	var b := Icons.bounds(ch)
	var s := minf(minf((inner - 6.0) / b.size.x, (inner - 6.0) / b.size.y), 1.3)
	var pic: Node2D
	if Icons.is_object(ch):
		var icon := Icon.new()
		icon.ch = ch
		icon.colors = colors
		pic = icon
	else:
		var cell := CellIcon.new()
		cell.ch = ch
		cell.colors = colors
		pic = cell
	pic.scale = Vector2(s, s)
	pic.position = Vector2(inner, inner) * 0.5 + (Icons.offset(ch) - b.get_center()) * s
	clip.add_child(pic)
	c.gui_input.connect(func(ev):
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
			_palette_press(ch)
			Sfx.play("hover"))
	_item_buttons[ch] = c
	return c


func _small_button(text: String, w: float) -> Button:
	var b := UI.make_button(text, false, w)
	b.custom_minimum_size = Vector2(w, 40)
	b.add_theme_font_size_override("font_size", 15)
	b.focus_mode = Control.FOCUS_NONE  # so SPACE or ENTER never presses it by accident
	for state in ["normal", "hover", "pressed", "focus", "disabled"]:
		var sb: StyleBoxFlat = b.get_theme_stylebox(state).duplicate()
		sb.content_margin_left = 8
		sb.content_margin_right = 8
		sb.content_margin_top = 4
		sb.content_margin_bottom = 4
		b.add_theme_stylebox_override(state, sb)
	return b


func _style_toggle(b: Button, on: bool) -> void:
	var sb: StyleBoxFlat = b.get_theme_stylebox("normal").duplicate()
	sb.bg_color = Color(Config.COLOR_ACCENT, 0.9) if on else Color(0, 0, 0, 0.25)
	sb.border_color = Config.COLOR_ACCENT if on else Color(Config.COLOR_BONE, 0.35)
	b.add_theme_stylebox_override("normal", sb)


# ---------------------------------------------------------------------
#  Settings: name, world, powers, size, start message
# ---------------------------------------------------------------------
func _build_settings() -> void:
	_settings_layer = _dim_layer()
	var panel := UI.make_panel(520)
	_settings_layer.get_child(0).add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	panel.add_child(box)
	box.add_child(UI.make_title("SETTINGS", 46))
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 16)
	grid.add_theme_constant_override("v_separation", 10)
	box.add_child(grid)

	grid.add_child(_setting_label("Name"))
	_name_edit = _line_edit("My Level", 30)
	_name_edit.text_changed.connect(func(t):
		info["name"] = t if t.strip_edges() != "" else "My Level"
		_name_label.text = info["name"])
	UI.phone_typing(_name_edit, "The level's name:")
	grid.add_child(_name_edit)

	grid.add_child(_setting_label("World"))
	var theme_row := HBoxContainer.new()
	theme_row.add_theme_constant_override("separation", 8)
	var prev := _small_button("<", 44)
	prev.pressed.connect(_change_theme.bind(-1))
	theme_row.add_child(prev)
	_theme_label = UI.make_label("", 18, Config.COLOR_BONE)
	_theme_label.custom_minimum_size.x = 170
	theme_row.add_child(_theme_label)
	var next := _small_button(">", 44)
	next.pressed.connect(_change_theme.bind(1))
	theme_row.add_child(next)
	grid.add_child(theme_row)

	grid.add_child(_setting_label("Powers"))
	var powers := GridContainer.new()
	powers.columns = 2
	powers.add_theme_constant_override("h_separation", 8)
	powers.add_theme_constant_override("v_separation", 6)
	for a in ABILITIES:
		var b := _small_button(a[1], 150)
		b.pressed.connect(_toggle_ability.bind(a[0]))
		powers.add_child(b)
		_ability_buttons[a[0]] = b
	grid.add_child(powers)

	grid.add_child(_setting_label("Height"))
	var size_row := HBoxContainer.new()
	size_row.add_theme_constant_override("separation", 8)
	var lower := _small_button("-", 44)
	lower.pressed.connect(_change_height.bind(-1))
	size_row.add_child(lower)
	_size_label = UI.make_label("", 18, Config.COLOR_BONE)
	_size_label.custom_minimum_size.x = 170
	size_row.add_child(_size_label)
	var taller := _small_button("+", 44)
	taller.pressed.connect(_change_height.bind(1))
	size_row.add_child(taller)
	grid.add_child(size_row)

	grid.add_child(_setting_label("Message"))
	_banner_edit = _line_edit("shown at the start (or leave it empty)", 40)
	_banner_edit.text_changed.connect(func(t): info["banner"] = t)
	UI.phone_typing(_banner_edit, "Words shown at the start (or leave it empty):")
	grid.add_child(_banner_edit)

	var done := UI.make_button("DONE", true, 180)
	done.pressed.connect(_show_settings.bind(false))
	var cc := CenterContainer.new()
	cc.add_child(done)
	box.add_child(cc)
	_refresh_settings()


func _refresh_settings() -> void:
	if _name_edit == null:
		return
	if _name_edit.text != info["name"]:
		_name_edit.text = info["name"]
	_banner_edit.text = info.get("banner", "")
	_theme_label.text = (info["theme"] as String).to_upper()
	_size_label.text = "%d rows" % height
	for a in _ability_buttons:
		var on := (info["abilities"] as String).contains(a)
		var b: Button = _ability_buttons[a]
		b.text = "%s: %s" % [_ability_name(a), "ON" if on else "OFF"]
		_style_toggle(b, on)


func _ability_name(a: String) -> String:
	for x in ABILITIES:
		if x[0] == a:
			return x[1]
	return a


func _show_settings(show: bool) -> void:
	if show:
		_begin_stroke()
		_refresh_settings()
	else:
		_changed = _before != null and LevelData.to_text(_before["info"], _before["grid"]) != LevelData.to_text(info, grid)
		_end_stroke()
	_settings_layer.visible = show
	_cancel_pointer()


func _change_theme(step: int) -> void:
	var names: Array = Config.THEMES.keys()
	var i := names.find(info["theme"])
	info["theme"] = names[posmod(i + step, names.size())]
	_build_world()
	_recolor_palette()
	_refresh_settings()


func _recolor_palette() -> void:
	for ch in _item_buttons:
		for pic in _item_buttons[ch].get_child(0).get_children():
			pic.colors = colors
			pic.queue_redraw()


func _toggle_ability(a: String) -> void:
	var list := (info["abilities"] as String).split(" ", false)
	if a in list:
		list.remove_at(list.find(a))
	else:
		list.append(a)
	var out := PackedStringArray(["jump"])
	for x in ["double", "dash", "wall", "slam"]:
		if x in list:
			out.append(x)
	info["abilities"] = " ".join(out)
	_refresh_settings()


## Taller levels get new rows of sky at the top (the ground stays at the bottom).
func _change_height(step: int) -> void:
	var h := clampi(height + step * 5, MIN_HEIGHT, MAX_HEIGHT)
	if h == height:
		return
	if h < height:
		for y in height - h:
			if (grid[y] as String).replace(".", "") != "":
				_say("Clear the top rows first!")
				return
		for y in height - h:
			grid.pop_front()
	else:
		for y in h - height:
			grid.push_front(".".repeat(width))
	camera.position.y += (h - height) * T
	height = h
	_build_world()
	_refresh_settings()


func _setting_label(text: String) -> Label:
	var l := UI.make_label(text, 17, Config.COLOR_ACCENT, HORIZONTAL_ALIGNMENT_RIGHT)
	l.custom_minimum_size.y = 40
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return l


func _line_edit(placeholder: String, max_len: int) -> LineEdit:
	var e := LineEdit.new()
	e.custom_minimum_size = Vector2(320, 40)
	e.max_length = max_len
	e.placeholder_text = placeholder
	e.add_theme_font_size_override("font_size", 17)
	e.add_theme_stylebox_override("normal", UI.style_box(Config.COLOR_BG_LIGHT, Config.COLOR_MUTED))
	e.add_theme_stylebox_override("focus", UI.style_box(Config.COLOR_BG_LIGHT, Config.COLOR_ACCENT))
	return e


# ---------------------------------------------------------------------
#  Signs: what they say
# ---------------------------------------------------------------------
func _build_sign_dialog() -> void:
	_sign_layer = _dim_layer()
	var panel := UI.make_panel(460)
	_sign_layer.get_child(0).add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	panel.add_child(box)
	_sign_title = UI.make_title("SIGN", 42)
	box.add_child(_sign_title)
	box.add_child(UI.make_label("What does the sign say?", 16, Config.COLOR_MUTED))
	_sign_edit = TextEdit.new()
	_sign_edit.custom_minimum_size = Vector2(380, 96)
	_sign_edit.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	_sign_edit.placeholder_text = "Jump over the spikes!"
	_sign_edit.add_theme_font_size_override("font_size", 18)
	_sign_edit.add_theme_stylebox_override("normal", UI.style_box(Config.COLOR_BG_LIGHT, Config.COLOR_MUTED))
	_sign_edit.add_theme_stylebox_override("focus", UI.style_box(Config.COLOR_BG_LIGHT, Config.COLOR_ACCENT))
	UI.phone_typing(_sign_edit, "What does the sign say?")
	box.add_child(_sign_edit)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 12)
	box.add_child(row)
	var ok := UI.make_button("OK", true, 140)
	ok.pressed.connect(_close_sign.bind(true))
	row.add_child(ok)
	var remove := UI.make_button("TAKE AWAY", false, 160)
	remove.pressed.connect(_close_sign.bind(false))
	row.add_child(remove)


func _open_sign(n: String) -> void:
	_sign_num = n
	_sign_title.text = "SIGN %s" % n
	_sign_edit.text = info["signs"].get(n, "")
	_sign_layer.visible = true
	_cancel_pointer()
	_sign_edit.grab_focus()


func _close_sign(keep: bool) -> void:
	_sign_layer.visible = false
	_begin_stroke()
	if keep:
		info["signs"][_sign_num] = _sign_edit.text.strip_edges()
		_changed = true
	else:
		var cell := find_char(_sign_num)
		if cell.x >= 0:
			_erase(cell)
	_end_stroke()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		if _sign_layer.visible:
			_close_sign(true)
		elif _settings_layer.visible:
			_show_settings(false)
		else:
			return
		get_viewport().set_input_as_handled()


func _cancel_pointer() -> void:
	_painting = false
	_panning = false
	_press_cell = Vector2i(-1, -1)
	if _drag_ch != "" and _drag_from.x >= 0:
		_set_char(_drag_from, _drag_ch)
	_drag_ch = ""
	_ghost.visible = false


func _dim_layer() -> ColorRect:
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.65)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.visible = false
	_ui.add_child(dim)
	dim.add_child(UI.make_center())
	return dim
