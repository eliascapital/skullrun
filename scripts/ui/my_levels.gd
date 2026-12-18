extends Control
## MY LEVELS (title screen → CREATE): the levels you made in the level editor.
## Make a new one, or edit, play or throw away one you made before.

const UI = preload("res://scripts/ui/ui.gd")
const MenuBackground = preload("res://scripts/ui/menu_background.gd")
const LevelData = preload("res://scripts/level_data.gd")

var _list: VBoxContainer
var _new_button: Button
var _note: Label


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(MenuBackground.new())

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 28)
	add_child(margin)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 14)
	margin.add_child(box)
	box.add_child(UI.make_title("MY LEVELS", 58))
	_note = UI.make_label("Build your own levels, then play them! SHARE gives you a code for your friends.", 16,
		Config.COLOR_MUTED)
	box.add_child(_note)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(scroll)
	var center := CenterContainer.new()
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(center)
	_list = VBoxContainer.new()
	_list.add_theme_constant_override("separation", 10)
	center.add_child(_list)

	var bottom := HBoxContainer.new()
	bottom.alignment = BoxContainer.ALIGNMENT_CENTER
	bottom.add_theme_constant_override("separation", 12)
	box.add_child(bottom)
	var back := UI.make_button("BACK", false, 180)
	back.pressed.connect(Game.goto_title)
	bottom.add_child(back)
	_new_button = UI.make_button("NEW LEVEL", true, 220)
	_new_button.pressed.connect(func(): Game.open_editor(Game.new_my_level()))
	bottom.add_child(_new_button)
	var share := UI.make_button("LEVEL SHARE", false, 220)
	share.pressed.connect(Game.goto_level_share)
	bottom.add_child(share)
	_fill()
	_new_button.grab_focus()


func _fill() -> void:
	for c in _list.get_children():
		c.queue_free()
	var paths := Game.my_level_paths()
	if paths.is_empty():
		_list.add_child(UI.make_label("No levels yet. Press NEW LEVEL to make one!", 18, Config.COLOR_BONE))
	for p in paths:
		_list.add_child(_row(p))


func _row(path: String) -> Control:
	var head := LevelData.read_header(path)
	var panel := PanelContainer.new()
	var sb := UI.style_box(Color(0, 0, 0, 0.35), Color(Config.COLOR_BONE, 0.2), 2, 10)
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	sb.content_margin_left = 16
	sb.content_margin_right = 10
	panel.add_theme_stylebox_override("panel", sb)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	panel.add_child(row)
	var words := VBoxContainer.new()
	words.custom_minimum_size.x = 330
	words.add_theme_constant_override("separation", 0)
	row.add_child(words)
	var title := UI.make_label(str(head.get("name", "My Level")), 20, Config.COLOR_BONE, HORIZONTAL_ALIGNMENT_LEFT)
	title.clip_text = true
	title.custom_minimum_size.x = 330
	words.add_child(title)
	var sub := "World: " + str(head.get("theme", "crypt")).to_upper()
	if Share.code_of(path) != "":
		sub += "   ·   Code: " + Share.code_of(path)
	words.add_child(UI.make_label(sub, 14, Config.COLOR_MUTED, HORIZONTAL_ALIGNMENT_LEFT))
	var play := _button("PLAY", true, 100)
	play.pressed.connect(Game.play_custom.bind(path))
	row.add_child(play)
	var edit := _button("EDIT", false, 100)
	edit.pressed.connect(Game.open_editor.bind(path))
	row.add_child(edit)
	var share := _button("SHARE", false, 100)
	share.pressed.connect(func():
		var out := Share.share_level(path)
		if out.has("why"):
			_note.text = out["why"]
			_note.add_theme_color_override("font_color", Config.COLOR_ACCENT)
			return
		_note.text = "Shared! Your code is %s. Tell your friends!" % out["code"]
		_note.add_theme_color_override("font_color", Config.COLOR_GOLD)
		_fill())
	row.add_child(share)
	var del := _button("DELETE", false, 110)
	del.pressed.connect(func():
		if del.text != "SURE?":
			del.text = "SURE?"  # a second press really throws it away
			return
		Game.delete_my_level(path)
		_fill()
		_new_button.grab_focus())
	row.add_child(del)
	return panel


func _button(text: String, primary: bool, w: float) -> Button:
	var b := UI.make_button(text, primary, w)
	b.custom_minimum_size = Vector2(w, 44)
	b.add_theme_font_size_override("font_size", 17)
	return b


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause") or event.is_action_pressed("ui_cancel"):
		Game.goto_title()
