extends Control
## Level select: one button per level file found in the levels folder.

const UI = preload("res://scripts/ui/ui.gd")
const MenuBackground = preload("res://scripts/ui/menu_background.gd")
const Hud = preload("res://scripts/ui/hud.gd")

const COLUMNS := 5

var _buttons: Array = []  # [level index, button]
var _score_button: Button
var _grid: GridContainer
var _world := 0  # the world whose levels are showing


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

	var heading := UI.make_title("CHOOSE A LEVEL" if Game.world == 0 or not Game.world_unlocked(Game.world) \
		else Game.world_label(Game.world), 58)
	if Game.world > 0 and Game.world_unlocked(Game.world):
		heading.add_theme_color_override("font_color", Game.WORLDS[Game.world]["color"].lightened(0.3))
	box.add_child(heading)
	if Game.speedrun_menu:
		# SPEEDRUN: the same levels, timed, with your ghost and a medal for each
		heading.text = "SPEEDRUN" + ("" if Game.world == 0 or not Game.world_unlocked(Game.world) \
			else "  •  " + Game.world_label(Game.world))
		heading.add_theme_font_size_override("font_size", 46)
		box.add_child(UI.make_label("Race your ghost!   Medals: %d gold, %d skull   Press R to start again fast!" % [
			Game.medal_count(3), Game.medal_count(4)], 16, Config.COLOR_GOLD))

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
	_world = Game.world if Game.world_unlocked(Game.world) else 0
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
	var first: Button = null
	for i in range(Game.world_first(_world), Game.world_end(_world)):
		var b := _level_button(i)
		_grid.add_child(b)
		_buttons.append([i, b])
		if first == null or i == Game.continue_level():
			first = b
	return first


func _level_button(i: int) -> Button:
	var locked := not Game.is_unlocked(i)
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
	if Game.speedrun_menu:
		b.pressed.connect(Game.start_speedrun.bind(i))
		if not locked and Game.s_time(i) > 0.0:
			var m := Game.medal_of(i)
			var pic := Control.new()
			pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
			pic.position = Vector2(140, 6)
			pic.custom_minimum_size = Vector2(24, 26)
			pic.draw.connect(func(): Hud.draw_medal(pic, Vector2(12, 12), 10.0, m))
			b.add_child(pic)
	else:
		b.pressed.connect(Game.start_level.bind(i))
	return b


func _button_text(i: int) -> String:
	if not Game.is_unlocked(i):
		return "%d\nLOCKED" % Game.level_number(i)
	var text := "%d\n%s" % [Game.level_number(i), Game.level_name(i)]
	if Game.speedrun_menu:
		var run := Game.speed_best_of(i)
		if run >= 0.0:
			text += "\n" + Game.format_split(run)
			var m := Game.medal_of(i)
			if m > 0:
				text += "  •  " + (Game.MEDALS[m - 1][0] as String)
		elif Game.s_time(i) > 0.0:
			text += "\nGold: " + Game.format_split(Game.s_time(i))
		return text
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
