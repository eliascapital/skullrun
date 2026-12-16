extends Control
## Level select: one button per level file found in the levels folder.

const UI = preload("res://scripts/ui/ui.gd")
const MenuBackground = preload("res://scripts/ui/menu_background.gd")

const COLUMNS := 5

var _buttons: Array = []  # [level index, button]
var _score_button: Button
var _grid: GridContainer
var _world := 0  # the world whose levels are showing
var _tabs: Array = []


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

	box.add_child(UI.make_title("CHOOSE A LEVEL", 58))

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(scroll)
	var center := CenterContainer.new()
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(center)
	var grid := GridContainer.new()
	grid.columns = COLUMNS
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 14)
	center.add_child(grid)

	_grid = grid
	# one tab per world (World 2 opens when William is beaten)
	if Game.world_count() > 1:
		var tabs := HBoxContainer.new()
		tabs.alignment = BoxContainer.ALIGNMENT_CENTER
		tabs.add_theme_constant_override("separation", 12)
		box.add_child(tabs)
		box.move_child(tabs, 1)
		for w in Game.world_count():
			var open := Game.world_unlocked(w)
			var t := UI.make_button(Game.world_label(w) if open else Game.WORLDS[w]["name"] + ": LOCKED", false, 230)
			t.disabled = not open
			t.toggle_mode = true
			t.pressed.connect(_show_world.bind(w))
			if not open:
				t.tooltip_text = "Beat the boss at the end of the last world to open it."
			tabs.add_child(t)
			_tabs.append(t)
	_world = Game.world_of(Game.continue_level())
	var first := _fill_grid()

	if Game.level_count() == 0:
		box.add_child(UI.make_label("No levels found in " + Config.LEVELS_DIR, 18, Config.COLOR_ACCENT))

	var bottom := HBoxContainer.new()
	bottom.alignment = BoxContainer.ALIGNMENT_CENTER
	bottom.add_theme_constant_override("separation", 12)
	box.add_child(bottom)
	var back := UI.make_button("BACK", false, 180)
	back.pressed.connect(Game.goto_title)
	bottom.add_child(back)
	# once a secret code has been used, switch between real and code scores
	if Game.code_best >= 0.0:
		_score_button = UI.make_button("", false, 250)
		_score_button.pressed.connect(_toggle_scores)
		bottom.add_child(_score_button)
		_update_score_button()

	if first:
		first.grab_focus()
	else:
		back.grab_focus()


## Puts the buttons for the levels of `_world` in the grid. Returns the one to focus.
func _fill_grid() -> Button:
	for c in _grid.get_children():
		c.queue_free()
	_buttons.clear()
	for i in _tabs.size():
		(_tabs[i] as Button).set_pressed_no_signal(i == _world)
	var first: Button = null
	for i in range(Game.world_first(_world), Game.world_end(_world)):
		var b := _level_button(i)
		_grid.add_child(b)
		_buttons.append([i, b])
		if first == null or i == Game.continue_level():
			first = b
	return first


func _show_world(w: int) -> void:
	Sfx.play("click")
	_world = w
	var first := _fill_grid()
	if first:
		first.grab_focus()


func _level_button(i: int) -> Button:
	var locked := i >= Game.unlocked
	var b := UI.make_button("", i == Game.continue_level() and not locked, 160)
	b.custom_minimum_size = Vector2(168, 104)
	b.disabled = locked
	b.clip_text = true
	b.text = _button_text(i)
	b.add_theme_font_size_override("font_size", 15)
	for state in ["normal", "hover", "pressed", "focus", "disabled"]:
		var sb: StyleBoxFlat = b.get_theme_stylebox(state).duplicate()
		sb.content_margin_left = 6
		sb.content_margin_right = 6
		b.add_theme_stylebox_override(state, sb)
	b.pressed.connect(Game.start_level.bind(i))
	return b


func _button_text(i: int) -> String:
	if i >= Game.unlocked:
		return "%d\nLOCKED" % (i + 1)
	var text := "%d\n%s" % [i + 1, Game.level_name(i)]
	var best := Game.shown_best(i)
	if best >= 0.0:
		text += "\n%s %s" % ["Code" if Game.show_code_scores else "Best", Game.format_time(best)]
		var rank := Game.rank_for(i, best)
		if rank != "":
			text += "  •  " + rank
	return text


func _toggle_scores() -> void:
	Game.show_code_scores = not Game.show_code_scores
	Game.save_progress()
	Sfx.play("click")
	for pair in _buttons:
		(pair[1] as Button).text = _button_text(pair[0])
	_update_score_button()


func _update_score_button() -> void:
	_score_button.text = "SCORES: CODE" if Game.show_code_scores else "SCORES: REAL"


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause") or event.is_action_pressed("ui_cancel"):
		Game.goto_title()
