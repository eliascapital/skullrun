extends Control
## CLANS (title screen, top right under IDEAS): make or join a clan, see your
## clan's players and points, and the board of every clan this week. The clan
## with the most points last week wears the crown (scripts/clans.gd adds it all up).

const UI = preload("res://scripts/ui/ui.gd")
const MenuBackground = preload("res://scripts/ui/menu_background.gd")
const ClansScript = preload("res://scripts/clans.gd")

var _status: Label
var _left: VBoxContainer
var _right: VBoxContainer
var _sure := false  # LEAVE asks "SURE?" once
var _join_note := ""
var _switch_to := ""  # JOIN on another clan while in one asks first
var _code_edit: LineEdit
# the clan maker
var _maker: ColorRect
var _pick := [0, 0, 0, 0]  # first word, second word, colour, icon
var _preview: ClansScript.Badge
var _preview_name: Label
var _first_label: Label
var _second_label: Label
var _color_buttons: Array = []
var _icon_buttons: Array = []


func _ready() -> void:
	add_child(MenuBackground.new())
	_build()
	Clans.changed.connect(_refresh)
	_refresh()


func _process(_delta: float) -> void:
	_status.text = "online" if Chat.online() else "connecting..."
	_status.add_theme_color_override("font_color", Config.COLOR_GEM if Chat.online() else Config.COLOR_MUTED)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") or event.is_action_pressed("pause"):
		if _maker.visible:
			_maker.visible = false
		else:
			Game.goto_title()
		get_viewport().set_input_as_handled()


# ---------------------------------------------------------------------
#  Building the screen
# ---------------------------------------------------------------------
func _build() -> void:
	var back := UI.make_button("BACK", false, 120)
	back.position = Vector2(16, 14)
	back.pressed.connect(Game.goto_title)
	add_child(back)
	var title := UI.make_title("CLANS", 50)
	title.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	title.offset_top = 0
	title.grow_horizontal = Control.GROW_DIRECTION_BOTH
	add_child(title)
	_status = UI.make_label("", 14, Config.COLOR_MUTED, HORIZONTAL_ALIGNMENT_RIGHT)
	_status.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	_status.offset_left = -200
	_status.offset_right = -20
	_status.offset_top = 26
	add_child(_status)
	_left = VBoxContainer.new()
	_left.add_theme_constant_override("separation", 8)
	_panel(Rect2(16, 72, 440, 452)).add_child(_left)
	_right = VBoxContainer.new()
	_right.add_theme_constant_override("separation", 8)
	_panel(Rect2(472, 72, 472, 452)).add_child(_right)
	_build_maker()


func _panel(r: Rect2) -> PanelContainer:
	var p := PanelContainer.new()
	var sb := UI.style_box(Config.COLOR_PANEL, Color(Config.COLOR_ACCENT, 0.5), 2, 14)
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 12
	sb.content_margin_bottom = 12
	p.add_theme_stylebox_override("panel", sb)
	p.position = r.position
	p.size = r.size
	p.custom_minimum_size = r.size
	add_child(p)
	return p


func _scroll_list(parent: Control) -> VBoxContainer:
	var s := ScrollContainer.new()
	s.size_flags_vertical = Control.SIZE_EXPAND_FILL
	s.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	parent.add_child(s)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 4)
	s.add_child(list)
	return list


func _small(text: String, action: Callable, color := Config.COLOR_BONE) -> Button:
	var b := UI.make_button(text, false, 0)
	b.add_theme_font_size_override("font_size", 13)
	b.add_theme_color_override("font_color", color)
	b.custom_minimum_size = Vector2(0, 30)
	for state in ["normal", "hover", "pressed", "focus"]:
		var sb: StyleBoxFlat = b.get_theme_stylebox(state)
		sb.content_margin_left = 10
		sb.content_margin_right = 10
		sb.content_margin_top = 2
		sb.content_margin_bottom = 2
	b.pressed.connect(action)
	return b


func _wrap(text: String, size: int, color: Color) -> Label:
	var l := UI.make_label(text, size, color, HORIZONTAL_ALIGNMENT_LEFT)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l


static func _num(n: int) -> String:
	var s := str(n)
	var out := ""
	while s.length() > 3:
		out = "," + s.right(3) + out
		s = s.left(s.length() - 3)
	return s + out


static func _time_left() -> String:
	var s := Clans.seconds_left()
	var d := s / 86400
	var h := (s % 86400) / 3600
	if d > 0:
		return "%d day%s %d h" % [d, "" if d == 1 else "s", h]
	return "%d h %d min" % [h, (s % 3600) / 60]


# ---------------------------------------------------------------------
#  Filling it in
# ---------------------------------------------------------------------
func _refresh() -> void:
	var code_text := _code_edit.text if is_instance_valid(_code_edit) else ""
	for c in _left.get_children():
		c.queue_free()
	for c in _right.get_children():
		c.queue_free()
	_code_edit = null
	var board := Clans.board()
	var top := Clans.top_clan()
	if Clans.in_clan():
		_fill_mine(top)
	else:
		_fill_join(code_text)
	_fill_board(board, top)


func _fill_join(code_text: String) -> void:
	_left.add_child(UI.make_label("JOIN A CLAN!", 22, Config.COLOR_GOLD, HORIZONTAL_ALIGNMENT_LEFT))
	_left.add_child(_wrap("Team up with your friends! Every gem you win in levels, THE HORDE and IRON HEART is a point for your clan.\n"
		+ "The clan with the most points in a week wears the crown all next week.", 14, Config.COLOR_BONE))
	var make := UI.make_button("MAKE A CLAN", true, 0)
	make.pressed.connect(_open_maker)
	_left.add_child(make)
	_left.add_child(UI.make_label("GOT A CLAN CODE FROM A FRIEND?", 13, Config.COLOR_MUTED, HORIZONTAL_ALIGNMENT_LEFT))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	_left.add_child(row)
	_code_edit = LineEdit.new()
	_code_edit.custom_minimum_size = Vector2(0, 46)
	_code_edit.max_length = 8
	_code_edit.placeholder_text = "clan code"
	_code_edit.text = code_text
	_code_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_code_edit.add_theme_font_size_override("font_size", 20)
	_code_edit.add_theme_stylebox_override("normal", UI.style_box(Config.COLOR_BG_LIGHT, Config.COLOR_MUTED))
	_code_edit.add_theme_stylebox_override("focus", UI.style_box(Config.COLOR_BG_LIGHT, Config.COLOR_ACCENT))
	_code_edit.text_submitted.connect(func(t): _join(t))
	UI.phone_typing(_code_edit, "Type the clan code:")
	row.add_child(_code_edit)
	var join := UI.make_button("JOIN", true, 100)
	join.focus_mode = Control.FOCUS_NONE
	join.pressed.connect(func(): _join(_code_edit.text))
	row.add_child(join)
	var note := _wrap(_join_note if _join_note != "" else "Or tap JOIN on a clan on the right.", 13,
		Config.COLOR_ACCENT if _join_note != "" else Config.COLOR_MUTED)
	_left.add_child(note)


func _fill_mine(top: String) -> void:
	var c: Dictionary = Clans.clan
	var mine := Clans.my_board()
	var crown: bool = c["id"] == top
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 12)
	_left.add_child(head)
	head.add_child(ClansScript.Badge.new(c["c"], c["i"], crown, 72))
	var names := VBoxContainer.new()
	names.add_theme_constant_override("separation", 0)
	names.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(names)
	names.add_child(UI.make_label(Clans.clan_name(c["n"]).to_upper(), 26, Clans.COLORS[c["c"]], HORIZONTAL_ALIGNMENT_LEFT))
	names.add_child(UI.make_label("CLAN CODE  %s" % c["id"], 18, Config.COLOR_BONE, HORIZONTAL_ALIGNMENT_LEFT))
	names.add_child(UI.make_label("Tell your friends the code so they can join!", 12, Config.COLOR_MUTED, HORIZONTAL_ALIGNMENT_LEFT))
	if _switch_to != "":
		_left.add_child(_wrap("Switch clans? Your points start again at 0. Tap JOIN again to switch.", 14, Config.COLOR_ACCENT))
	if crown:
		_left.add_child(UI.make_label("TOP CLAN! You won last week: you wear the crown!", 15, Config.COLOR_GOLD, HORIZONTAL_ALIGNMENT_LEFT))
	var total: int = mine.get("week", Clans.pts)
	_left.add_child(UI.make_label("THIS WEEK  %s points   (you: %s)" % [_num(total), _num(Clans.pts)], 17,
		Config.COLOR_GEM, HORIZONTAL_ALIGNMENT_LEFT))
	var players: Array = mine.get("members", [])
	_left.add_child(UI.make_label("PLAYERS  %d / %d" % [maxi(players.size(), 1), Clans.MAX_MEMBERS], 13,
		Config.COLOR_MUTED, HORIZONTAL_ALIGNMENT_LEFT))
	var list := _scroll_list(_left)
	for m in players:
		var row := HBoxContainer.new()
		list.add_child(row)
		var you: bool = m["code"] == Chat.my_code
		var who := UI.make_label(m["name"] + ("  (you)" if you else "") + ("  ★ maker" if m["code"] == c["by"] else ""),
			16, Config.COLOR_GOLD if you else Config.COLOR_BONE, HORIZONTAL_ALIGNMENT_LEFT)
		who.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(who)
		row.add_child(UI.make_label(_num(m["week"]), 16, Config.COLOR_GEM, HORIZONTAL_ALIGNMENT_RIGHT))
	var leave := _small("SURE? LEAVE THE CLAN" if _sure else "LEAVE CLAN", _leave, Config.COLOR_ACCENT)
	leave.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_left.add_child(leave)


func _fill_board(board: Array, top: String) -> void:
	_right.add_child(UI.make_label("TOP CLANS THIS WEEK", 20, Config.COLOR_GOLD, HORIZONTAL_ALIGNMENT_LEFT))
	var winner := ""
	for b in board:
		if b["id"] == top:
			winner = b["name"]
	_right.add_child(UI.make_label(("Crown: %s" % winner if winner != "" else "No crown yet: be the first!")
		+ "   New week in " + _time_left(), 13, Config.COLOR_MUTED, HORIZONTAL_ALIGNMENT_LEFT))
	var list := _scroll_list(_right)
	if board.is_empty():
		list.add_child(_wrap("No clans yet. Make the first one!" if Chat.online() else "Looking for clans...", 15, Config.COLOR_MUTED))
		return
	var place := 0
	for b in board:
		place += 1
		var mine: bool = Clans.in_clan() and b["id"] == Clans.clan["id"]
		var card := PanelContainer.new()
		var bg := Color("3a3a3c") if not mine else Color(Clans.COLORS[b["c"]], 0.35)
		var sb := UI.style_box(bg, Color(Config.COLOR_GOLD, 0.8) if b["id"] == top else bg, 2, 10)
		sb.content_margin_left = 8
		sb.content_margin_right = 8
		sb.content_margin_top = 4
		sb.content_margin_bottom = 4
		card.add_theme_stylebox_override("panel", sb)
		list.add_child(card)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		card.add_child(row)
		var rank := UI.make_label("%d." % place, 18, Config.COLOR_GOLD if place == 1 else Config.COLOR_MUTED)
		rank.custom_minimum_size = Vector2(30, 0)
		row.add_child(rank)
		row.add_child(ClansScript.Badge.new(b["c"], b["i"], b["id"] == top, 44))
		var words := VBoxContainer.new()
		words.add_theme_constant_override("separation", -2)
		words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(words)
		words.add_child(UI.make_label(b["name"], 17, Color.WHITE, HORIZONTAL_ALIGNMENT_LEFT))
		words.add_child(UI.make_label("%d player%s" % [b["members"].size(), "" if b["members"].size() == 1 else "s"],
			12, Color(Color.WHITE, 0.6), HORIZONTAL_ALIGNMENT_LEFT))
		row.add_child(UI.make_label(_num(b["week"]), 18, Config.COLOR_GEM, HORIZONTAL_ALIGNMENT_RIGHT))
		if not mine and b["members"].size() < Clans.MAX_MEMBERS:
			row.add_child(_small("JOIN", _join.bind(b["id"]), Config.COLOR_GEM))


# ---------------------------------------------------------------------
#  Buttons
# ---------------------------------------------------------------------
func _join(code: String) -> void:
	code = code.strip_edges().to_upper()
	if Clans.in_clan() and code != _switch_to:
		# switching clans starts your points again: ask once
		_switch_to = code
		_sure = false
		_refresh()
		return
	_switch_to = ""
	var why := Clans.join(code)
	_join_note = why
	Sfx.play("checkpoint" if why == "" else "click")
	_refresh()


func _leave() -> void:
	if not _sure:
		_sure = true
		_refresh()
		return
	_sure = false
	Clans.leave()
	Sfx.play("click")


# ---------------------------------------------------------------------
#  The clan maker: pick two words, a colour and an icon
# ---------------------------------------------------------------------
func _build_maker() -> void:
	_maker = ColorRect.new()
	_maker.color = Color(0, 0, 0, 0.75)
	_maker.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_maker.visible = false
	add_child(_maker)
	var center := UI.make_center()
	_maker.add_child(center)
	var panel := UI.make_panel(600)
	center.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	panel.add_child(box)
	box.add_child(UI.make_title("MAKE A CLAN", 40))
	var head := HBoxContainer.new()
	head.alignment = BoxContainer.ALIGNMENT_CENTER
	head.add_theme_constant_override("separation", 14)
	box.add_child(head)
	_preview = ClansScript.Badge.new(0, 0, false, 70)
	head.add_child(_preview)
	_preview_name = UI.make_label("", 30, Config.COLOR_GOLD)
	head.add_child(_preview_name)
	_first_label = _word_row(box, 0)
	_second_label = _word_row(box, 1)
	var colors := HBoxContainer.new()
	colors.alignment = BoxContainer.ALIGNMENT_CENTER
	colors.add_theme_constant_override("separation", 6)
	box.add_child(colors)
	for k in Clans.COLORS.size():
		var b := Button.new()
		b.custom_minimum_size = Vector2(40, 34)
		b.focus_mode = Control.FOCUS_NONE
		for state in ["normal", "hover", "pressed"]:
			b.add_theme_stylebox_override(state, UI.style_box(Clans.COLORS[k], Color.WHITE, 0, 8))
		b.pressed.connect(func(): _set_pick(2, k))
		colors.add_child(b)
		_color_buttons.append(b)
	var icons := HBoxContainer.new()
	icons.alignment = BoxContainer.ALIGNMENT_CENTER
	icons.add_theme_constant_override("separation", 6)
	box.add_child(icons)
	for k in Clans.ICONS.size():
		var b := Button.new()
		b.custom_minimum_size = Vector2(52, 52)
		b.focus_mode = Control.FOCUS_NONE
		b.add_theme_stylebox_override("normal", UI.style_box(Config.COLOR_BG_LIGHT, Config.COLOR_MUTED, 2, 8))
		b.add_theme_stylebox_override("hover", UI.style_box(Config.COLOR_BG_LIGHT, Config.COLOR_ACCENT, 2, 8))
		b.add_theme_stylebox_override("pressed", UI.style_box(Config.COLOR_BG_LIGHT, Config.COLOR_ACCENT, 2, 8))
		var badge := ClansScript.Badge.new(0, k, false, 48)
		badge.position = Vector2(2, 2)
		badge.size = Vector2(48, 48)
		b.add_child(badge)
		b.pressed.connect(func(): _set_pick(3, k))
		icons.add_child(b)
		_icon_buttons.append(b)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 12)
	box.add_child(row)
	var ok := UI.make_button("MAKE IT!", true, 180)
	ok.pressed.connect(_make)
	row.add_child(ok)
	var random := UI.make_button("RANDOM", false, 140)
	random.pressed.connect(_random_pick)
	row.add_child(random)
	var cancel := UI.make_button("BACK", false, 120)
	cancel.pressed.connect(func(): _maker.visible = false)
	row.add_child(cancel)


func _word_row(box: VBoxContainer, which: int) -> Label:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 10)
	box.add_child(row)
	var left := _small("  <  ", func(): _step(which, -1))
	left.custom_minimum_size = Vector2(56, 36)
	row.add_child(left)
	var l := UI.make_label("", 22, Config.COLOR_BONE)
	l.custom_minimum_size = Vector2(180, 0)
	row.add_child(l)
	var right := _small("  >  ", func(): _step(which, 1))
	right.custom_minimum_size = Vector2(56, 36)
	row.add_child(right)
	return l


func _step(which: int, d: int) -> void:
	var n: int = Clans.FIRST.size() if which == 0 else Clans.SECOND.size()
	_set_pick(which, posmod(_pick[which] + d, n))


func _set_pick(which: int, v: int) -> void:
	_pick[which] = v
	_show_pick()


func _random_pick() -> void:
	_pick = [randi() % Clans.FIRST.size(), randi() % Clans.SECOND.size(), randi() % Clans.COLORS.size(), randi() % Clans.ICONS.size()]
	_show_pick()


func _show_pick() -> void:
	_preview.set_look(_pick[2], _pick[3], false)
	_preview_name.text = Clans.clan_name([_pick[0], _pick[1]]).to_upper()
	_preview_name.add_theme_color_override("font_color", Clans.COLORS[_pick[2]])
	_first_label.text = Clans.FIRST[_pick[0]]
	_second_label.text = Clans.SECOND[_pick[1]]
	for k in _color_buttons.size():
		for state in ["normal", "hover", "pressed"]:
			_color_buttons[k].add_theme_stylebox_override(state,
				UI.style_box(Clans.COLORS[k], Color.WHITE, 3 if k == _pick[2] else 0, 8))
	for k in _icon_buttons.size():
		_icon_buttons[k].get_child(0).set_look(_pick[2], k, false)
		_icon_buttons[k].add_theme_stylebox_override("normal",
			UI.style_box(Config.COLOR_BG_LIGHT, Color.WHITE if k == _pick[3] else Config.COLOR_MUTED, 3 if k == _pick[3] else 2, 8))


func _open_maker() -> void:
	_random_pick()
	_maker.visible = true


func _make() -> void:
	Clans.create(_pick[0], _pick[1], _pick[2], _pick[3])
	_maker.visible = false
	_sure = false
	_join_note = ""
	_switch_to = ""
	Sfx.play("win")
