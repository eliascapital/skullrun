extends CanvasLayer
## The message banner of FRIENDS chat (scripts/chat.gd): slides down at the top
## of the screen like a text message on a phone, stays a few seconds, slides back
## up. A tap puts it away (and, outside levels, opens that chat). Banners wait
## their turn in a queue. Kinds: "friend", "owner" (gold, a crown), "info".

signal tapped(code: String)

const WIDTH := 440.0
const HEIGHT := 74.0
const TOP := 10.0
const SHOW_TIME := 4.0
const SLIDE := 0.35

var _queue: Array = []  # [title, text, kind, code]
var _panel: PanelContainer
var _icon: Icon
var _title: Label
var _when: Label
var _text: Label
var _code := ""
var _busy := false
var _tween: Tween


func _ready() -> void:
	layer = 120
	process_mode = Node.PROCESS_MODE_ALWAYS
	_panel = PanelContainer.new()
	_panel.size = Vector2(WIDTH, HEIGHT)
	_panel.custom_minimum_size = Vector2(WIDTH, HEIGHT)
	_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_panel.gui_input.connect(_on_input)
	_panel.visible = false
	add_child(_panel)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.add_child(row)
	_icon = Icon.new()
	_icon.custom_minimum_size = Vector2(44, 44)
	_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(_icon)
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 0)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(col)
	var top := HBoxContainer.new()
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(top)
	_title = _label(17, Color("1c1c1e"))
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	top.add_child(_title)
	_when = _label(13, Color("8e8e93"))
	_when.text = "now"
	top.add_child(_when)
	_text = _label(15, Color("3a3a3c"))
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text.max_lines_visible = 2
	_text.custom_minimum_size = Vector2(WIDTH - 100, 0)
	col.add_child(_text)


func show_message(title: String, text: String, kind: String, code: String) -> void:
	_queue.append([title, text, kind, code])
	if _queue.size() > 6:
		_queue.pop_front()
	if not _busy:
		_next()


func _next() -> void:
	if _queue.is_empty():
		_busy = false
		_panel.visible = false
		return
	_busy = true
	var m: Array = _queue.pop_front()
	var kind: String = m[2]
	_title.text = m[0]
	_text.text = m[1]
	_code = m[3]
	_icon.kind = kind
	_icon.seed_text = m[0]
	_icon.queue_redraw()
	var owner := kind == "owner"
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("fff8e1") if owner else Color(0.97, 0.97, 0.98, 0.97)
	sb.border_color = Config.COLOR_GOLD if owner else Color(1, 1, 1, 0.6)
	sb.set_border_width_all(3 if owner else 1)
	sb.set_corner_radius_all(20)
	sb.content_margin_left = 14
	sb.content_margin_right = 16
	sb.content_margin_top = 10
	sb.content_margin_bottom = 10
	sb.shadow_color = Color(0, 0, 0, 0.45)
	sb.shadow_size = 12
	sb.shadow_offset = Vector2(0, 4)
	_panel.add_theme_stylebox_override("panel", sb)
	_title.add_theme_color_override("font_color", Color("8a5a00") if owner else Color("1c1c1e"))
	var w := _panel.get_viewport_rect().size.x
	_panel.position = Vector2((w - WIDTH) / 2.0, -HEIGHT - 30.0)
	_panel.visible = true
	Sfx.play("key", 1.2)
	if _tween:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(_panel, "position:y", TOP, SLIDE).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_tween.tween_interval(SHOW_TIME + (2.0 if owner else 0.0))
	_tween.tween_callback(_hide)


func _hide() -> void:
	if _tween:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(_panel, "position:y", -HEIGHT - 30.0, SLIDE * 0.8).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_tween.tween_callback(_next)


func _on_input(ev: InputEvent) -> void:
	var tap: bool = (ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT) \
		or (ev is InputEventScreenTouch and ev.pressed)
	if not tap or not _panel.visible:
		return
	_panel.accept_event()
	var code := _code
	_code = ""
	_hide()
	if code != "":
		tapped.emit(code)


func _label(size: int, color: Color) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


## The round picture on the left: a friend's skull (its colour from their name),
## a crown for the owner, a speech bubble for news about friends.
class Icon:
	extends Control
	var kind := "friend"
	var seed_text := ""

	func _draw() -> void:
		var c := size / 2.0
		var r := minf(size.x, size.y) / 2.0
		if kind == "owner":
			draw_circle(c, r, Color("ffb703"))
			var pts := PackedVector2Array([c + Vector2(-13, 8), c + Vector2(-15, -8), c + Vector2(-7, -1),
				c + Vector2(0, -12), c + Vector2(7, -1), c + Vector2(15, -8), c + Vector2(13, 8)])
			draw_colored_polygon(pts, Color.WHITE)
			draw_rect(Rect2(c + Vector2(-13, 9), Vector2(26, 4)), Color.WHITE)
			return
		if kind == "info":
			draw_circle(c, r, Color("34c759"))
			draw_circle(c + Vector2(0, -2), 12, Color.WHITE)
			draw_colored_polygon(PackedVector2Array([c + Vector2(-6, 7), c + Vector2(-10, 14), c + Vector2(2, 9)]), Color.WHITE)
			return
		var hue := float(abs(seed_text.hash()) % 360) / 360.0
		draw_circle(c, r, Color.from_hsv(hue, 0.55, 0.85))
		draw_circle(c + Vector2(0, -2), 13, Config.COLOR_BONE)
		draw_rect(Rect2(c + Vector2(-7, 6), Vector2(14, 8)), Config.COLOR_BONE)
		draw_circle(c + Vector2(-5, -3), 4, Color("1c1c1e"))
		draw_circle(c + Vector2(5, -3), 4, Color("1c1c1e"))
		for i in 3:
			draw_rect(Rect2(c + Vector2(-5 + i * 4, 10), Vector2(1.5, 4)), Color("1c1c1e"))
