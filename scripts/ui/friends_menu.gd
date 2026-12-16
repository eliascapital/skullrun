extends Control
## FRIENDS (title screen, top right): your friend code, adding friends, friend
## requests, and chatting (scripts/chat.gd does the sending and receiving).
## Left: your code and name, ADD FRIEND, then OWNER MESSAGES, requests, friends
## and blocked players. Right: the open chat. The owner also gets EVERYONE at
## the top of the list: an OWNER MESSAGE to every player.

const UI = preload("res://scripts/ui/ui.gd")
const MenuBackground = preload("res://scripts/ui/menu_background.gd")

const BLUE := Color("0a84ff")
const GREY := Color("3a3a3c")
const BUBBLE_WIDTH := 380.0

var _open := ""  # a friend's code, "news" (OWNER MESSAGES) or "everyone" (owner only)
var _list: VBoxContainer
var _status: Label
var _name_button: Button
var _head: Label
var _head_buttons: HBoxContainer
var _mute: Button
var _remove: Button
var _block: Button
var _scroll: ScrollContainer
var _bubbles: VBoxContainer
var _input_row: HBoxContainer
var _input: LineEdit
var _send: Button
var _note: Label
var _dialog: ColorRect
var _dialog_title: Label
var _dialog_text: Label
var _dialog_edit: LineEdit
var _dialog_ok: Button
var _dialog_mode := ""  # "add" or "name"
var _sure := ""  # "remove" / "block": asked once, the next press does it


func _ready() -> void:
	add_child(MenuBackground.new())
	_build()
	Chat.changed.connect(_refresh)
	var start := Chat.open_with
	Chat.open_with = ""
	if start == "news" or Chat.friends.has(start):
		_open_chat(start)
	elif Chat.requests.size() == 0 and Chat.friends.size() == 1:
		_open_chat(Chat.friends.keys()[0])
	else:
		_open_chat("")


func _exit_tree() -> void:
	Chat.viewing = ""


func _process(_delta: float) -> void:
	_status.text = "online" if Chat.online() else "connecting..."
	_status.add_theme_color_override("font_color", Config.COLOR_GEM if Chat.online() else Config.COLOR_MUTED)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") or event.is_action_pressed("pause"):
		if _dialog.visible:
			_dialog.visible = false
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
	var title := UI.make_title("FRIENDS", 50)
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

	# left: you, ADD FRIEND, the list
	var left := _panel(Rect2(16, 72, 320, 452))
	var lbox := VBoxContainer.new()
	lbox.add_theme_constant_override("separation", 6)
	left.add_child(lbox)
	lbox.add_child(UI.make_label("YOUR FRIEND CODE", 13, Config.COLOR_MUTED))
	var code := UI.make_label(Chat.pretty_code(Chat.my_code), 30, Config.COLOR_GOLD)
	lbox.add_child(code)
	_name_button = UI.make_button("", false, 0)
	_name_button.add_theme_font_size_override("font_size", 15)
	_name_button.custom_minimum_size = Vector2(0, 36)
	_name_button.pressed.connect(_show_dialog.bind("name"))
	lbox.add_child(_name_button)
	var add := UI.make_button("ADD FRIEND", true, 0)
	add.custom_minimum_size = Vector2(0, 44)
	add.pressed.connect(_show_dialog.bind("add"))
	lbox.add_child(add)
	var ls := ScrollContainer.new()
	ls.size_flags_vertical = Control.SIZE_EXPAND_FILL
	ls.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	lbox.add_child(ls)
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 4)
	ls.add_child(_list)

	# right: the open chat
	var right := _panel(Rect2(352, 72, 592, 452))
	var rbox := VBoxContainer.new()
	rbox.add_theme_constant_override("separation", 8)
	right.add_child(rbox)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 6)
	rbox.add_child(top)
	_head = UI.make_label("", 22, Config.COLOR_BONE, HORIZONTAL_ALIGNMENT_LEFT)
	_head.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_head.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	top.add_child(_head)
	_head_buttons = HBoxContainer.new()
	_head_buttons.add_theme_constant_override("separation", 6)
	top.add_child(_head_buttons)
	_mute = _small_button("MUTE", _toggle_mute)
	_remove = _small_button("REMOVE", _ask.bind("remove"))
	_block = _small_button("BLOCK", _ask.bind("block"))
	_scroll = ScrollContainer.new()
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	rbox.add_child(_scroll)
	_bubbles = VBoxContainer.new()
	_bubbles.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_bubbles.add_theme_constant_override("separation", 6)
	_scroll.add_child(_bubbles)
	_note = UI.make_label("", 13, Config.COLOR_ACCENT)
	rbox.add_child(_note)
	_input_row = HBoxContainer.new()
	_input_row.add_theme_constant_override("separation", 8)
	rbox.add_child(_input_row)
	_input = _line_edit("type a message", Chat.TEXT_LENGTH)
	_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_input.text_submitted.connect(func(_t): _send_typed())
	UI.phone_typing(_input, "Type your message:")
	_input_row.add_child(_input)
	_send = UI.make_button("SEND", true, 110)
	_send.focus_mode = Control.FOCUS_NONE
	_send.pressed.connect(_send_typed)
	_input_row.add_child(_send)

	_build_dialog()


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


func _small_button(text: String, action: Callable) -> Button:
	var b := UI.make_button(text, false, 0)
	b.add_theme_font_size_override("font_size", 14)
	b.custom_minimum_size = Vector2(0, 34)
	for state in ["normal", "hover", "pressed", "focus", "disabled"]:
		var sb: StyleBoxFlat = b.get_theme_stylebox(state)
		sb.content_margin_left = 10
		sb.content_margin_right = 10
		sb.content_margin_top = 4
		sb.content_margin_bottom = 4
	b.pressed.connect(action)
	_head_buttons.add_child(b)
	return b


func _line_edit(placeholder: String, length: int) -> LineEdit:
	var e := LineEdit.new()
	e.custom_minimum_size = Vector2(0, 46)
	e.max_length = length
	e.placeholder_text = placeholder
	e.add_theme_font_size_override("font_size", 18)
	e.add_theme_stylebox_override("normal", UI.style_box(Config.COLOR_BG_LIGHT, Config.COLOR_MUTED))
	e.add_theme_stylebox_override("focus", UI.style_box(Config.COLOR_BG_LIGHT, Config.COLOR_ACCENT))
	return e


# ---------------------------------------------------------------------
#  The list on the left
# ---------------------------------------------------------------------
func _refresh() -> void:
	if _open != "" and _open != "news" and _open != "everyone" and not Chat.friends.has(_open):
		_open = ""  # removed or blocked (maybe by them)
	_name_button.text = "NAME: %s  (change)" % Chat.my_name()
	for c in _list.get_children():
		c.queue_free()
	if Chat.is_owner():
		_list_item("EVERYONE  (owner message)", "everyone", 0, Config.COLOR_GOLD)
	_list_item("OWNER MESSAGES", "news", Chat.unread_news, Color("ffb703"))
	if not Chat.requests.is_empty():
		_list.add_child(UI.make_label("FRIEND REQUESTS", 13, Config.COLOR_MUTED, HORIZONTAL_ALIGNMENT_LEFT))
		for code in Chat.requests:
			_request_item(code)
	_list.add_child(UI.make_label("FRIENDS" if not Chat.friends.is_empty() else "No friends yet: ADD FRIEND!",
		13, Config.COLOR_MUTED, HORIZONTAL_ALIGNMENT_LEFT))
	for code in Chat.friend_list():
		var f: Dictionary = Chat.friends[code]
		var text := str(f["name"])
		if f["owner"]:
			text += "  (OWNER)"
		if f["muted"]:
			text += "  (muted)"
		_list_item(text, code, int(f["unread"]), Config.COLOR_GOLD if f["owner"] else Config.COLOR_BONE)
	if not Chat.blocked.is_empty():
		_list.add_child(UI.make_label("BLOCKED", 13, Config.COLOR_MUTED, HORIZONTAL_ALIGNMENT_LEFT))
		for code in Chat.blocked:
			var row := _row()
			var l := UI.make_label(str(Chat.blocked[code]), 15, Config.COLOR_MUTED, HORIZONTAL_ALIGNMENT_LEFT)
			l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			row.add_child(l)
			row.add_child(_tiny("UNBLOCK", Chat.unblock.bind(code)))
	_show_chat()


func _list_item(text: String, key: String, unread: int, color: Color) -> void:
	var b := UI.make_button(text if unread == 0 else "%s  (%d)" % [text, unread], false, 0)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	b.custom_minimum_size = Vector2(0, 38)
	b.add_theme_font_size_override("font_size", 15)
	b.add_theme_color_override("font_color", Config.COLOR_GEM if unread > 0 else color)
	for state in ["normal", "hover", "pressed", "focus"]:
		var sb: StyleBoxFlat = b.get_theme_stylebox(state)
		sb.content_margin_left = 12
		sb.content_margin_top = 4
		sb.content_margin_bottom = 4
	if key == _open:
		b.add_theme_stylebox_override("normal", UI.style_box(Color(Config.COLOR_ACCENT, 0.35), Config.COLOR_ACCENT))
	b.pressed.connect(_open_chat.bind(key))
	_list.add_child(b)


func _request_item(code: String) -> void:
	var row := _row()
	var l := UI.make_label(str(Chat.requests[code]["name"]), 15, Config.COLOR_GEM, HORIZONTAL_ALIGNMENT_LEFT)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	row.add_child(l)
	row.add_child(_tiny("YES", func():
		Chat.accept(code)
		_open_chat(code)))
	row.add_child(_tiny("NO", Chat.decline.bind(code)))
	row.add_child(_tiny("BLOCK", Chat.block.bind(code)))


func _row() -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	_list.add_child(row)
	return row


func _tiny(text: String, action: Callable) -> Button:
	var b := UI.make_button(text, false, 0)
	b.add_theme_font_size_override("font_size", 13)
	b.custom_minimum_size = Vector2(0, 32)
	for state in ["normal", "hover", "pressed", "focus"]:
		var sb: StyleBoxFlat = b.get_theme_stylebox(state)
		sb.content_margin_left = 8
		sb.content_margin_right = 8
		sb.content_margin_top = 2
		sb.content_margin_bottom = 2
	b.pressed.connect(action)
	return b


# ---------------------------------------------------------------------
#  The chat on the right
# ---------------------------------------------------------------------
func _open_chat(key: String) -> void:
	if _open != key:
		_input.text = ""
		_note.text = ""
	_open = key
	_sure = ""
	Chat.viewing = key if key != "everyone" else "news"
	Chat.mark_read(Chat.viewing)
	_refresh()


func _show_chat() -> void:
	for c in _bubbles.get_children():
		c.queue_free()
	_mute.text = "MUTE"
	_remove.text = "SURE?" if _sure == "remove" else "REMOVE"
	_block.text = "SURE?" if _sure == "block" else "BLOCK"
	var friend := Chat.friends.has(_open)
	_head_buttons.visible = friend
	_input_row.visible = friend or _open == "everyone"
	_input.placeholder_text = "a message to EVERY player" if _open == "everyone" else "type a message"
	if _open == "":
		_head.text = "Chat with your friends!"
		_hint("Give your friends your FRIEND CODE (gold, on the left).\nThey tap ADD FRIEND and type it in.\nOnce you say yes, you can chat!\n\nOnly friends can send you messages.\nYou can MUTE or BLOCK anyone.")
	elif _open == "news" or _open == "everyone":
		_head.text = "EVERYONE" if _open == "everyone" else "OWNER MESSAGES"
		_head.add_theme_color_override("font_color", Config.COLOR_GOLD)
		if _open == "everyone":
			_hint("OWNER MESSAGE: goes to every player's screen, signed by you.\nPlayers who come online in the next %d days see it too." % Chat.NEWS_DAYS)
		elif Chat.news.is_empty():
			_hint("Messages from the owner of SKULLRUN show up here.")
		for n in Chat.news:
			_bubble(str(n["text"]), _open == "everyone", true, "OWNER MESSAGE from " + str(n["name"]), int(n["ts"]))
	else:
		var f: Dictionary = Chat.friends[_open]
		_head.text = str(f["name"]) + ("  (OWNER)" if f["owner"] else "")
		_head.add_theme_color_override("font_color", Config.COLOR_GOLD if f["owner"] else Config.COLOR_BONE)
		_mute.text = "UNMUTE" if f["muted"] else "MUTE"
		var list: Array = Chat.history.get(_open, [])
		if list.is_empty():
			_hint("Say hi to %s!" % f["name"])
		for m in list:
			_bubble(str(m["text"]), m["me"], m.get("owner", false), "", int(m["ts"]))
	if _open == "" or _open == "news":
		_head.add_theme_color_override("font_color", Config.COLOR_GOLD if _open == "news" else Config.COLOR_BONE)
	_scroll_down.call_deferred()


func _hint(text: String) -> void:
	var l := UI.make_label(text, 15, Config.COLOR_MUTED)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(540, 0)
	_bubbles.add_child(l)


## One message: yours on the right in blue, theirs on the left in grey, the
## owner's in gold (only when the owner's signature checked out).
func _bubble(text: String, mine: bool, owner: bool, tag: String, ts: int) -> void:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 1)
	_bubbles.add_child(box)
	var small := tag
	if owner and tag == "":
		small = "OWNER"
	var when := Time.get_datetime_string_from_unix_time(ts + _tz_bias(), true).substr(5, 11).replace("-", "/")
	var info := UI.make_label((small + "   " if small != "" else "") + when, 11,
		Config.COLOR_GOLD if owner else Config.COLOR_MUTED,
		HORIZONTAL_ALIGNMENT_RIGHT if mine else HORIZONTAL_ALIGNMENT_LEFT)
	box.add_child(info)
	var row := HBoxContainer.new()
	box.add_child(row)
	var p := PanelContainer.new()
	var bg := (Config.COLOR_GOLD if owner else BLUE) if mine else (Color("ffd166") if owner else GREY)
	var sb := UI.style_box(bg, bg, 0, 16)
	sb.content_margin_left = 12
	sb.content_margin_right = 12
	sb.content_margin_top = 6
	sb.content_margin_bottom = 6
	p.add_theme_stylebox_override("panel", sb)
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", 16)
	l.add_theme_color_override("font_color", Color("1c1c1e") if owner else Color.WHITE)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var w := get_theme_default_font().get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x + 4
	l.custom_minimum_size = Vector2(minf(w, BUBBLE_WIDTH), 0)
	p.add_child(l)
	if mine:
		row.add_child(_spacer())
		row.add_child(p)
	else:
		row.add_child(p)
		row.add_child(_spacer())


func _spacer() -> Control:
	var c := Control.new()
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return c


static func _tz_bias() -> int:
	return int(Time.get_time_zone_from_system().get("bias", 0)) * 60


func _scroll_down() -> void:
	await get_tree().process_frame
	_scroll.scroll_vertical = int(_scroll.get_v_scroll_bar().max_value)


func _send_typed() -> void:
	var why := Chat.send_news(_input.text) if _open == "everyone" else Chat.send_message(_open, _input.text)
	_note.text = why
	if why == "":
		_input.text = ""
		Sfx.play("jump", 1.4)
	if OS.get_name() != "Web" or not DisplayServer.is_touchscreen_available():
		_input.grab_focus()


func _toggle_mute() -> void:
	if Chat.friends.has(_open):
		Chat.set_muted(_open, not Chat.friends[_open]["muted"])


## REMOVE and BLOCK ask "SURE?" first.
func _ask(what: String) -> void:
	if _sure != what:
		_sure = what
		_show_chat()
		return
	var code := _open
	_sure = ""
	_open = ""
	if what == "block":
		Chat.block(code)
	else:
		Chat.remove_friend(code)


# ---------------------------------------------------------------------
#  ADD FRIEND / your name
# ---------------------------------------------------------------------
func _build_dialog() -> void:
	_dialog = ColorRect.new()
	_dialog.color = Color(0, 0, 0, 0.7)
	_dialog.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_dialog.visible = false
	add_child(_dialog)
	var center := UI.make_center()
	_dialog.add_child(center)
	var panel := UI.make_panel(460)
	center.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	panel.add_child(box)
	_dialog_title = UI.make_title("", 44)
	box.add_child(_dialog_title)
	_dialog_text = UI.make_label("", 16, Config.COLOR_MUTED)
	_dialog_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(_dialog_text)
	_dialog_edit = _line_edit("", 12)
	_dialog_edit.alignment = HORIZONTAL_ALIGNMENT_CENTER
	_dialog_edit.add_theme_font_size_override("font_size", 24)
	_dialog_edit.text_submitted.connect(func(_t): _dialog_done())
	box.add_child(_dialog_edit)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 12)
	box.add_child(row)
	_dialog_ok = UI.make_button("", true, 180)
	_dialog_ok.pressed.connect(_dialog_done)
	row.add_child(_dialog_ok)
	var back := UI.make_button("BACK", false, 140)
	back.pressed.connect(func(): _dialog.visible = false)
	row.add_child(back)
	UI.phone_typing(_dialog_edit, "Type it here:")


func _show_dialog(mode: String) -> void:
	_dialog_mode = mode
	_dialog.visible = true
	_dialog_text.add_theme_color_override("font_color", Config.COLOR_MUTED)
	if mode == "add":
		_dialog_title.text = "ADD A FRIEND"
		_dialog_text.text = "Type your friend's FRIEND CODE.\n(They can find it in FRIENDS.)"
		_dialog_edit.text = ""
		_dialog_edit.max_length = 9
		_dialog_edit.placeholder_text = "ABCD-EFGH"
		_dialog_ok.text = "SEND REQUEST"
	else:
		_dialog_title.text = "YOUR NAME"
		_dialog_text.text = "Your friends see this name.\nDon't use your real full name!"
		_dialog_edit.text = Game.username
		_dialog_edit.max_length = Net.NAME_LENGTH
		_dialog_edit.placeholder_text = "your name"
		_dialog_ok.text = "OK"
	_dialog_edit.grab_focus()


func _dialog_done() -> void:
	if _dialog_mode == "add":
		var said := Chat.add_friend(_dialog_edit.text)
		_dialog_text.text = said
		var good := said.begins_with("Request") or said.begins_with("You're friends")
		_dialog_text.add_theme_color_override("font_color", Config.COLOR_GEM if good else Config.COLOR_ACCENT)
		if good:
			_dialog_edit.text = ""
		return
	var picked := Net.clean_name(_dialog_edit.text)
	if picked == "":
		_dialog_text.text = "Type a name first! (letters and numbers)"
		_dialog_text.add_theme_color_override("font_color", Config.COLOR_ACCENT)
		return
	Game.username = picked
	Game.save_progress()
	Chat.name_changed()
	_dialog.visible = false
	_refresh()
