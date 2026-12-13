extends Control
## Calvin the Comic's PIXEL STUDIO (title screen, only while wearing Calvin):
## repaint any block, enemy or thing of the game as pixel art. Each painting
## starts as the game's own picture; every stroke is saved at once
## (scripts/calvin_art.gd), and levels show the paintings while you wear Calvin.

const UI = preload("res://scripts/ui/ui.gd")
const MenuBackground = preload("res://scripts/ui/menu_background.gd")
const CalvinArt = preload("res://scripts/calvin_art.gd")
const Icons = preload("res://scripts/ui/editor_icons.gd")
const EditorScene = preload("res://scripts/ui/editor.gd")

const PALETTE := [
	"000000", "ffffff", "8f879e", "4a4458", "ece4d0", "e63946", "8d1b26", "ff8c2a",
	"ffd166", "7ce84a", "2e8b3a", "5ef2c2", "4aa8ff", "3a3ad8", "9d4edd", "ff6fb5",
	"8a5a2e", "f2c79a",
]
const TOOLS := [["pen", "PEN"], ["erase", "ERASER"], ["fill", "FILL"], ["pick", "PICK"]]
const CANVAS := 400.0

var _colors := Config.get_theme_colors(Config.DEFAULT_THEME)
var _tabs: Array = []
var _tab := 0
var _tab_buttons: Array = []
var _grid: GridContainer
var _item_buttons := {}
var _ch := ""
var _img: Image
var _tex: ImageTexture
var _undo: Array = []
var _color := Color.BLACK
var _tool := "pen"
var _tool_buttons := {}
var _swatches: Array = []
var _picker: ColorPickerButton
var _canvas: Control
var _preview: Control
var _name_label: Label
var _status: Label
var _painting := false
var _last_cell := Vector2i(-1, -1)
var _loading := false


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(MenuBackground.new())
	_tabs = CalvinArt.tabs()

	var back := UI.make_button("BACK", false, 110)
	back.position = Vector2(12, 10)
	back.pressed.connect(Game.goto_title)
	add_child(back)
	var title := UI.make_label("PIXEL STUDIO", 30, Config.COLOR_GOLD)
	title.position = Vector2(330, 12)
	title.size = Vector2(400, 40)
	add_child(title)
	var hint := UI.make_label("Paint anything! You'll see it in the levels while you're Calvin.", 13,
		Config.COLOR_MUTED)
	hint.position = Vector2(300, 46)
	hint.size = Vector2(460, 20)
	add_child(hint)

	# tabs and the things to paint
	var tab_row := GridContainer.new()
	tab_row.columns = 3
	tab_row.position = Vector2(12, 70)
	tab_row.add_theme_constant_override("h_separation", 4)
	tab_row.add_theme_constant_override("v_separation", 4)
	add_child(tab_row)
	for i in _tabs.size():
		var b := _small(str(_tabs[i][0]), 98)
		b.custom_minimum_size.y = 32
		b.add_theme_font_size_override("font_size", 13)
		b.pressed.connect(_show_tab.bind(i))
		tab_row.add_child(b)
		_tab_buttons.append(b)
	var scroll := ScrollContainer.new()
	scroll.position = Vector2(12, 146)
	scroll.size = Vector2(306, 384)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)
	_grid = GridContainer.new()
	_grid.columns = 4
	_grid.add_theme_constant_override("h_separation", 6)
	_grid.add_theme_constant_override("v_separation", 6)
	scroll.add_child(_grid)

	# the canvas
	_canvas = Control.new()
	_canvas.position = Vector2(330, 72)
	_canvas.size = Vector2(CANVAS, CANVAS)
	_canvas.draw.connect(_draw_canvas)
	_canvas.gui_input.connect(_canvas_input)
	add_child(_canvas)
	_name_label = UI.make_label("", 16, Config.COLOR_BONE)
	_name_label.position = Vector2(330, 478)
	_name_label.size = Vector2(CANVAS, 24)
	add_child(_name_label)
	_status = UI.make_label("", 13, Config.COLOR_MUTED)
	_status.position = Vector2(330, 502)
	_status.size = Vector2(CANVAS, 20)
	add_child(_status)

	# colours and tools
	var right := VBoxContainer.new()
	right.position = Vector2(744, 70)
	right.size = Vector2(204, 460)
	right.add_theme_constant_override("separation", 6)
	add_child(right)
	var sw_grid := GridContainer.new()
	sw_grid.columns = 6
	sw_grid.add_theme_constant_override("h_separation", 4)
	sw_grid.add_theme_constant_override("v_separation", 4)
	right.add_child(sw_grid)
	for hex in PALETTE:
		var sw := Control.new()
		sw.custom_minimum_size = Vector2(30, 30)
		var col := Color(hex)
		sw.draw.connect(func():
			sw.draw_rect(Rect2(Vector2.ZERO, sw.size), col)
			var on := _tool != "erase" and _color.is_equal_approx(col)
			sw.draw_rect(Rect2(Vector2.ZERO, sw.size), Config.COLOR_GOLD if on else Color(1, 1, 1, 0.3), false,
				3.0 if on else 1.0))
		sw.gui_input.connect(func(ev):
			if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
				_set_color(col))
		sw_grid.add_child(sw)
		_swatches.append(sw)
	_picker = ColorPickerButton.new()
	_picker.text = "MORE COLOURS"
	_picker.custom_minimum_size = Vector2(196, 36)
	_picker.edit_alpha = false
	_picker.color = _color
	_picker.color_changed.connect(_set_color)
	right.add_child(_picker)
	var tool_grid := GridContainer.new()
	tool_grid.columns = 2
	tool_grid.add_theme_constant_override("h_separation", 6)
	tool_grid.add_theme_constant_override("v_separation", 6)
	right.add_child(tool_grid)
	for t in TOOLS:
		var b := _small(t[1], 95)
		b.pressed.connect(_set_tool.bind(t[0]))
		tool_grid.add_child(b)
		_tool_buttons[t[0]] = b
	var undo := _small("UNDO", 95)
	undo.pressed.connect(_do_undo)
	tool_grid.add_child(undo)
	var reset := _small("START OVER", 95)
	reset.add_theme_font_size_override("font_size", 12)
	reset.pressed.connect(_start_over)
	tool_grid.add_child(reset)
	right.add_child(UI.make_label("REAL SIZE", 12, Config.COLOR_MUTED))
	_preview = Control.new()
	_preview.custom_minimum_size = Vector2(196, 120)
	_preview.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_preview.draw.connect(_draw_preview)
	right.add_child(_preview)

	_set_tool("pen")
	_show_tab(0)
	_pick_thing(_tabs[0][1][0][0])


func _small(text: String, w: float) -> Button:
	var b := UI.make_button(text, false, w)
	b.custom_minimum_size = Vector2(w, 38)
	b.add_theme_font_size_override("font_size", 14)
	b.focus_mode = Control.FOCUS_NONE
	return b


func _show_tab(i: int) -> void:
	_tab = i
	for k in _tab_buttons.size():
		(_tab_buttons[k] as Button).modulate = Color.WHITE if k == i else Color(1, 1, 1, 0.55)
	for c in _grid.get_children():
		c.queue_free()
	_item_buttons.clear()
	for item in _tabs[i][1]:
		_grid.add_child(_thing_button(item[0], item[1]))


## A button with a picture of a thing (its painting if it has one).
func _thing_button(ch: String, name_text: String) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(70, 70)
	c.tooltip_text = name_text
	c.clip_contents = true
	c.draw.connect(func():
		var on := ch == _ch
		c.draw_style_box(UI.style_box(Color(0, 0, 0, 0.35), Config.COLOR_GOLD if on else Color(1, 1, 1, 0.2),
			3 if on else 1), Rect2(Vector2.ZERO, c.size))
		var tex := CalvinArt.texture(ch)
		if tex:
			var g := Vector2(tex.get_size())
			var s := minf(60.0 / g.x, 60.0 / g.y)
			c.draw_texture_rect(tex, Rect2(c.size * 0.5 - g * s * 0.5, g * s), false))
	c.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if not CalvinArt.has_art(ch):
		var pic := _picture(ch)
		var b := Icons.bounds(ch)
		var s := minf(minf(60.0 / b.size.x, 60.0 / b.size.y), 1.3)
		pic.scale = Vector2(s, s)
		pic.position = c.custom_minimum_size * 0.5 + (Icons.offset(ch) - b.get_center()) * s
		c.add_child(pic)
	c.gui_input.connect(func(ev):
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
			Sfx.play("click")
			_pick_thing(ch))
	_item_buttons[ch] = c
	return c


## The game's own picture of a thing (the level editor's).
func _picture(ch: String) -> Node2D:
	if Icons.is_object(ch):
		var icon := EditorScene.Icon.new()
		icon.ch = ch
		icon.colors = _colors
		return icon
	var cell := EditorScene.CellIcon.new()
	cell.ch = ch
	cell.colors = _colors
	return cell


func _pick_thing(ch: String) -> void:
	if _loading:
		return
	_ch = ch
	_undo.clear()
	var size := CalvinArt.grid_size(ch)
	_name_label.text = "%s  •  %d × %d" % [Icons.describe(ch)[0], size.x, size.y]
	for k in _item_buttons:
		(_item_buttons[k] as Control).queue_redraw()
	var img := CalvinArt.image(ch)
	if img == null:
		_loading = true
		img = await _render_original(ch)
		_loading = false
	_set_image(img)
	_status.text = "Your painting" if CalvinArt.has_art(ch) else "The game's own look. Paint on it!"


## Draws the game's picture of `ch` in a little off-screen viewport and shrinks
## it to the painting's size, so every painting starts as the real thing.
func _render_original(ch: String) -> Image:
	var b := Icons.bounds(ch)
	var size := CalvinArt.grid_size(ch)
	var vp := SubViewport.new()
	vp.transparent_bg = true
	vp.disable_3d = true
	vp.size = Vector2i(ceili(b.size.x), ceili(b.size.y))
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	var pic := _picture(ch)
	pic.position = -b.position + Icons.offset(ch)
	vp.add_child(pic)
	add_child(vp)
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var img := vp.get_texture().get_image()
	vp.queue_free()
	if img == null or img.is_empty():
		img = Image.create(size.x, size.y, false, Image.FORMAT_RGBA8)
	img.convert(Image.FORMAT_RGBA8)
	img.resize(size.x, size.y, Image.INTERPOLATE_TRILINEAR)
	for y in size.y:
		for x in size.x:
			var c := img.get_pixel(x, y)
			img.set_pixel(x, y, Color(c, 1.0) if c.a >= 0.45 else Color(0, 0, 0, 0))
	return img


func _set_image(img: Image) -> void:
	_img = img
	_tex = ImageTexture.create_from_image(_img)
	_canvas.queue_redraw()
	_preview.queue_redraw()


func _cell_px() -> float:
	if _img == null:
		return 1.0
	return floorf(minf(CANVAS / _img.get_width(), CANVAS / _img.get_height()))


func _canvas_origin() -> Vector2:
	var s := _cell_px()
	return (Vector2(CANVAS, CANVAS) - Vector2(_img.get_width(), _img.get_height()) * s) * 0.5


func _draw_canvas() -> void:
	_canvas.draw_rect(Rect2(Vector2.ZERO, _canvas.size), Color(0, 0, 0, 0.35))
	if _img == null:
		return
	var s := _cell_px()
	var o := _canvas_origin()
	var w := _img.get_width()
	var h := _img.get_height()
	# a checkerboard shows where it's see-through
	for y in h:
		for x in w:
			var c := _img.get_pixel(x, y)
			var r := Rect2(o + Vector2(x, y) * s, Vector2(s, s))
			if c.a < 0.5:
				_canvas.draw_rect(r, Color(0.22, 0.2, 0.27) if (x + y) % 2 == 0 else Color(0.16, 0.14, 0.2))
			else:
				_canvas.draw_rect(r, c)
	if s >= 6.0:
		var line := Color(1, 1, 1, 0.08)
		for x in w + 1:
			_canvas.draw_line(o + Vector2(x * s, 0), o + Vector2(x * s, h * s), line)
		for y in h + 1:
			_canvas.draw_line(o + Vector2(0, y * s), o + Vector2(w * s, y * s), line)
	_canvas.draw_rect(Rect2(o, Vector2(w, h) * s), Color(1, 1, 1, 0.35), false, 2.0)


func _draw_preview() -> void:
	if _tex == null:
		return
	var b := Icons.bounds(_ch)
	var s := minf(1.0, minf(_preview.size.x / b.size.x, _preview.size.y / b.size.y))
	var r := Rect2(_preview.size * 0.5 - b.size * s * 0.5, b.size * s)
	_preview.draw_texture_rect(_tex, r, false)


func _cell_at(p: Vector2) -> Vector2i:
	var s := _cell_px()
	var c := ((p - _canvas_origin()) / s).floor()
	return Vector2i(int(c.x), int(c.y))


func _inside(c: Vector2i) -> bool:
	return _img != null and c.x >= 0 and c.y >= 0 and c.x < _img.get_width() and c.y < _img.get_height()


func _canvas_input(ev: InputEvent) -> void:
	if _img == null or _loading:
		return
	if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT:
		if ev.pressed:
			var c := _cell_at(ev.position)
			if not _inside(c):
				return
			if _tool == "pick":
				var col := _img.get_pixel(c.x, c.y)
				if col.a > 0.5:
					_set_color(Color(col, 1.0))
				return
			_undo.append(_img.duplicate())
			if _undo.size() > 40:
				_undo.pop_front()
			if _tool == "fill":
				_fill(c)
				_save()
				return
			_painting = true
			_last_cell = c
			_dab(c)
		elif _painting:
			_painting = false
			_save()
	elif ev is InputEventMouseMotion and _painting:
		var c := _cell_at(ev.position)
		# fill in the cells between, so a fast stroke has no gaps
		var steps := maxi(absi(c.x - _last_cell.x), absi(c.y - _last_cell.y))
		for i in range(1, steps + 1):
			var p := Vector2(_last_cell).lerp(Vector2(c), float(i) / steps).round()
			_dab(Vector2i(p))
		_last_cell = c


func _dab(c: Vector2i) -> void:
	if not _inside(c):
		return
	_img.set_pixel(c.x, c.y, Color(0, 0, 0, 0) if _tool == "erase" else _color)
	_tex.update(_img)
	_canvas.queue_redraw()
	_preview.queue_redraw()


func _fill(start: Vector2i) -> void:
	var target := _img.get_pixel(start.x, start.y)
	var paint := _color
	if target.is_equal_approx(paint):
		return
	var todo: Array = [start]
	var seen := {}
	while not todo.is_empty():
		var c: Vector2i = todo.pop_back()
		if seen.has(c) or not _inside(c) or not _img.get_pixel(c.x, c.y).is_equal_approx(target):
			continue
		seen[c] = true
		_img.set_pixel(c.x, c.y, paint)
		todo.append_array([c + Vector2i.LEFT, c + Vector2i.RIGHT, c + Vector2i.UP, c + Vector2i.DOWN])
	_set_image(_img)


func _save() -> void:
	CalvinArt.save(_ch, _img)
	_status.text = "Saved!"
	if _item_buttons.has(_ch):
		var b: Control = _item_buttons[_ch]
		for k in b.get_children():
			k.queue_free()  # it shows the painting now
		b.queue_redraw()


func _do_undo() -> void:
	if _undo.is_empty():
		return
	_set_image(_undo.pop_back())
	_save()


## Back to the game's own look (the painting is thrown away).
func _start_over() -> void:
	if _ch == "" or _loading:
		return
	CalvinArt.clear(_ch)
	var ch := _ch
	_show_tab(_tab)
	_ch = ""
	_pick_thing(ch)


func _set_color(c: Color) -> void:
	_color = Color(c, 1.0)
	_picker.color = _color
	if _tool == "erase" or _tool == "pick":
		_set_tool("pen")
	for sw in _swatches:
		(sw as Control).queue_redraw()


func _set_tool(t: String) -> void:
	_tool = t
	for k in _tool_buttons:
		(_tool_buttons[k] as Button).modulate = Color(Config.COLOR_GOLD) if k == t else Color.WHITE
	for sw in _swatches:
		(sw as Control).queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause") or event.is_action_pressed("ui_cancel"):
		Game.goto_title()
