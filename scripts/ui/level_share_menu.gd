extends Control
## LEVEL SHARE (title screen → CREATE → LEVEL SHARE; scripts/level_share.gd does
## the sending and receiving). Left: type a code to play a friend's level, and
## the weekly TOP LEVEL every player sees. Right: the levels you played (LIKE
## them) and your shared levels with their codes and likes. The owner (owner code
## typed in CODE) also gets every shared level, most liked first, with PICK (make
## it the TOP LEVEL; you have to play it first) and HIDE.

const UI = preload("res://scripts/ui/ui.gd")
const MenuBackground = preload("res://scripts/ui/menu_background.gd")

const CARD_WIDTH := 400.0

var _tab := "played"  # "played", "mine", owner: "all", "hidden"
var _status: Label
var _input: LineEdit
var _note: Label
var _top_box: VBoxContainer
var _tabs: HBoxContainer
var _list: VBoxContainer
var _busy := ""  # the code being fetched


func _ready() -> void:
	add_child(MenuBackground.new())
	_build()
	Share.changed.connect(_refresh)
	Share.fetched.connect(_on_fetched)
	_refresh()


func _process(_delta: float) -> void:
	_status.text = "online" if Chat.online() else "connecting..."
	_status.add_theme_color_override("font_color", Config.COLOR_GEM if Chat.online() else Config.COLOR_MUTED)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") or event.is_action_pressed("pause"):
		Game.goto_my_levels()
		get_viewport().set_input_as_handled()


func _build() -> void:
	var back := UI.make_button("BACK", false, 120)
	back.position = Vector2(16, 14)
	back.pressed.connect(Game.goto_my_levels)
	add_child(back)
	var title := UI.make_title("LEVEL SHARE", 50)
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

	var left := _panel(Rect2(16, 72, 440, 452))
	var lbox := VBoxContainer.new()
	lbox.add_theme_constant_override("separation", 8)
	left.add_child(lbox)
	lbox.add_child(UI.make_label("PLAY A FRIEND'S LEVEL", 20, Config.COLOR_GOLD, HORIZONTAL_ALIGNMENT_LEFT))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	lbox.add_child(row)
	_input = LineEdit.new()
	_input.custom_minimum_size = Vector2(0, 46)
	_input.max_length = 12
	_input.placeholder_text = "level code"
	_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_input.add_theme_font_size_override("font_size", 22)
	_input.add_theme_stylebox_override("normal", UI.style_box(Config.COLOR_BG_LIGHT, Config.COLOR_MUTED))
	_input.add_theme_stylebox_override("focus", UI.style_box(Config.COLOR_BG_LIGHT, Config.COLOR_ACCENT))
	_input.text_submitted.connect(func(_t): _play_code())
	UI.phone_typing(_input, "Type the level code:")
	row.add_child(_input)
	var play := UI.make_button("PLAY", true, 100)
	play.focus_mode = Control.FOCUS_NONE
	play.pressed.connect(_play_code)
	row.add_child(play)
	_note = UI.make_label("Got a code from a friend? Type it here!", 13, Config.COLOR_MUTED, HORIZONTAL_ALIGNMENT_LEFT)
	_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbox.add_child(_note)
	var gap := Control.new()
	gap.custom_minimum_size.y = 8
	lbox.add_child(gap)
	_top_box = VBoxContainer.new()
	_top_box.add_theme_constant_override("separation", 6)
	_top_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	lbox.add_child(_top_box)

	var right := _panel(Rect2(472, 72, 472, 452))
	var rbox := VBoxContainer.new()
	rbox.add_theme_constant_override("separation", 8)
	right.add_child(rbox)
	_tabs = HBoxContainer.new()
	_tabs.add_theme_constant_override("separation", 6)
	rbox.add_child(_tabs)
	var s := ScrollContainer.new()
	s.size_flags_vertical = Control.SIZE_EXPAND_FILL
	s.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	rbox.add_child(s)
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 6)
	s.add_child(_list)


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


func _small(text: String, action: Callable, color := Config.COLOR_BONE) -> Button:
	var b := UI.make_button(text, false, 0)
	b.add_theme_font_size_override("font_size", 13)
	b.add_theme_color_override("font_color", color)
	b.custom_minimum_size = Vector2(0, 30)
	b.focus_mode = Control.FOCUS_NONE
	for state in ["normal", "hover", "pressed", "focus"]:
		var sb: StyleBoxFlat = b.get_theme_stylebox(state)
		sb.content_margin_left = 10
		sb.content_margin_right = 10
		sb.content_margin_top = 2
		sb.content_margin_bottom = 2
	b.pressed.connect(action)
	return b


## A level card: a small line on top, the name, then a row for buttons.
func _card(parent: Control, top: String, name: String, width: float, gold: bool) -> HBoxContainer:
	var p := PanelContainer.new()
	var bg := Color("ffd166") if gold else Color("3a3a3c")
	var sb := UI.style_box(bg, bg, 0, 12)
	sb.content_margin_left = 12
	sb.content_margin_right = 12
	sb.content_margin_top = 6
	sb.content_margin_bottom = 8
	p.add_theme_stylebox_override("panel", sb)
	parent.add_child(p)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 2)
	p.add_child(box)
	var ink := Color("1c1c1e") if gold else Color.WHITE
	if top != "":
		box.add_child(UI.make_label(top, 11, Color(ink, 0.7), HORIZONTAL_ALIGNMENT_LEFT))
	var l := UI.make_label(name, 18, ink, HORIZONTAL_ALIGNMENT_LEFT)
	l.clip_text = true
	l.custom_minimum_size = Vector2(width, 0)
	box.add_child(l)
	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 6)
	box.add_child(buttons)
	return buttons


# ---------------------------------------------------------------------
#  Playing a code
# ---------------------------------------------------------------------
func _say(text: String, color := Config.COLOR_MUTED) -> void:
	_note.text = text
	_note.add_theme_color_override("font_color", color)


func _play_code() -> void:
	var code := Share.read_code(_input.text)
	_play(code)


func _play(code: String) -> void:
	if _busy != "":
		return
	var why := Share.fetch(code)
	if why != "":
		if Share.has_level(code) and Share.played.has(code):
			Share.play(code)  # offline, but we have it from last time
			return
		_say(why, Config.COLOR_ACCENT)
		return
	_busy = code
	_say("Looking for level %s..." % code)


func _on_fetched(code: String, why: String) -> void:
	if code != _busy:
		return
	_busy = ""
	if why != "":
		_say(why, Config.COLOR_ACCENT)
		return
	Share.play(code)


func _play_top() -> void:
	var t := Share.top_level()
	if t.is_empty() or not Share.has_level(t["code"]):
		return
	var code: String = t["code"]
	if not Share.played.has(code):
		Share.played[code] = {"code": code, "name": t["name"], "by": t["by"], "theme": "", "liked": false,
			"at": int(Time.get_unix_time_from_system())}
	Share.played[code]["at"] = int(Time.get_unix_time_from_system())
	Share._trim_played()
	Share._save()
	Share.play(code)


# ---------------------------------------------------------------------
#  Redrawing
# ---------------------------------------------------------------------
func _refresh() -> void:
	_fill_top()
	_fill_tabs()
	for c in _list.get_children():
		c.queue_free()
	match _tab:
		"played":
			_fill_played()
		"mine":
			_fill_mine()
		"all", "hidden":
			_fill_owner(_tab == "hidden")


func _fill_top() -> void:
	for c in _top_box.get_children():
		c.queue_free()
	var t := Share.top_level()
	var head := "TOP LEVEL OF THE WEEK" if t.is_empty() or Share.top_is_fresh() else "LAST TOP LEVEL"
	_top_box.add_child(UI.make_label(head, 20, Config.COLOR_GOLD, HORIZONTAL_ALIGNMENT_LEFT))
	if t.is_empty():
		var none := UI.make_label("Nothing picked yet. Share your best level, and it could be next!", 14,
			Config.COLOR_MUTED, HORIZONTAL_ALIGNMENT_LEFT)
		none.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_top_box.add_child(none)
	else:
		var b := _card(_top_box, "by %s   ·   picked %s" % [t["by"], _date(int(t["at"]))], t["name"], 380, true)
		b.add_child(_small("PLAY", _play_top))
		if Share.played.has(t["code"]):
			b.add_child(_like_button(t["code"]))
	if Chat.is_owner() and not Share.top_is_fresh():
		var hint := UI.make_label("Pick this week's TOP LEVEL: play one from ALL, then press PICK.", 13,
			Config.COLOR_ACCENT, HORIZONTAL_ALIGNMENT_LEFT)
		hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_top_box.add_child(hint)
	var list: Array = Share.top.get("list", [])
	if list.size() > 1:
		_top_box.add_child(UI.make_label("BEFORE THAT", 13, Config.COLOR_MUTED, HORIZONTAL_ALIGNMENT_LEFT))
		for t2 in list.slice(1, 4):
			var b2 := _card(_top_box, "by %s   ·   code %s" % [t2["by"], t2["code"]], t2["name"], 380, false)
			b2.add_child(_small("PLAY", _play.bind(str(t2["code"]))))


func _fill_tabs() -> void:
	for c in _tabs.get_children():
		c.queue_free()
	var tabs := [["played", "PLAYED"], ["mine", "MY SHARED"]]
	if Chat.is_owner():
		tabs.append(["all", "ALL (%d)" % Share.owner_list(false).size()])
		tabs.append(["hidden", "HIDDEN"])
	for t in tabs:
		var on: bool = _tab == t[0]
		var b := _small(t[1], func():
			_tab = t[0]
			_refresh(), Config.COLOR_GOLD if on else Config.COLOR_BONE)
		_tabs.add_child(b)


func _like_button(code: String) -> Button:
	var liked: bool = Share.played[code]["liked"]
	return _small("LIKED!" if liked else "LIKE", func(): Share.like(code, not liked),
		Config.COLOR_GOLD if liked else Config.COLOR_BONE)


func _fill_played() -> void:
	var list := Share.played_list()
	if list.is_empty():
		_empty("Levels you play from a code show up here.")
	for p in list:
		var b := _card(_list, "by %s   ·   code %s" % [p["by"], p["code"]], p["name"], CARD_WIDTH, false)
		b.add_child(_small("PLAY", _play.bind(str(p["code"]))))
		b.add_child(_like_button(p["code"]))


func _fill_mine() -> void:
	var list := Share.mine_list()
	if list.is_empty():
		_empty("Press SHARE next to one of MY LEVELS to get a code for it. Tell your friends the code!")
	for m in list:
		var likes := Share.like_count(m["code"])
		var top := "shared %s   ·   %d like%s" % [_date(int(m["at"])), likes, "" if likes == 1 else "s"]
		var b := _card(_list, top, m["name"], CARD_WIDTH, false)
		b.add_child(UI.make_label("CODE  " + str(m["code"]), 20, Config.COLOR_GOLD, HORIZONTAL_ALIGNMENT_LEFT))


func _fill_owner(hidden: bool) -> void:
	var list := Share.owner_list(hidden)
	if list.is_empty():
		_empty("No shared levels here yet.")
	var top_code := str(Share.top_level().get("code", ""))
	for i in list:
		var code: String = i["code"]
		var info := "by %s   ·   %s   ·   %d like%s   ·   %s" % [i["by"], code, i["likes"],
			"" if i["likes"] == 1 else "s", _date(int(i["at"]))]
		var b := _card(_list, info, i["name"], CARD_WIDTH, code == top_code)
		b.add_child(_small("PLAY", _play.bind(code)))
		if not hidden and code != top_code:
			b.add_child(_small("PICK", func():
				var why := Share.pick_top(code)
				if why != "":
					_say(why, Config.COLOR_ACCENT)
				else:
					_say("%s is the TOP LEVEL now!" % i["name"], Config.COLOR_GEM), Config.COLOR_GOLD))
		b.add_child(_small("SHOW" if hidden else "HIDE", Share.set_hidden.bind(code, not hidden)))


func _empty(text: String) -> void:
	var l := UI.make_label(text, 15, Config.COLOR_MUTED, HORIZONTAL_ALIGNMENT_LEFT)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = CARD_WIDTH
	_list.add_child(l)


static func _date(ts: int) -> String:
	var d := Time.get_date_dict_from_unix_time(ts)
	const MONTHS := ["JAN", "FEB", "MAR", "APR", "MAY", "JUN", "JUL", "AUG", "SEP", "OCT", "NOV", "DEC"]
	return "%d %s" % [d["day"], MONTHS[int(d["month"]) - 1]]
