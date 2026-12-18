extends Control
## IDEAS (title screen, top right under FRIENDS): players send ideas for the game
## to the owner, and see the ones the owner picked (scripts/ideas.gd sends and
## receives). The owner (owner code typed in CODE) gets the inbox instead: NEW /
## HIDDEN / BLOCKED, with PICK, REPLY, HIDE and BLOCK on every idea, and UNPICK on the
## picked list that every player sees. A REPLY goes only to the player who sent
## the idea, and shows under that idea on their screen.

const UI = preload("res://scripts/ui/ui.gd")
const MenuBackground = preload("res://scripts/ui/menu_background.gd")

const CARD_WIDTH_LEFT := 370.0
const CARD_WIDTH_RIGHT := 400.0

var _tab := "new"  # owner: "new", "hidden" or "blocked"
var _sure := ""  # a sender's code: BLOCK asks "SURE?" once
var _status: Label
var _left: VBoxContainer
var _left_list: VBoxContainer
var _right_head: Label
var _right_list: VBoxContainer
var _input: LineEdit
var _note: Label
var _tabs: HBoxContainer
var _dialog: ColorRect
var _dialog_idea: Label
var _dialog_edit: LineEdit
var _dialog_note: Label
var _reply_to := ""  # the idea REPLY is answering


func _ready() -> void:
	add_child(MenuBackground.new())
	_build()
	Ideas.changed.connect(_refresh)
	Ideas.unread_replies = 0
	_refresh()


func _exit_tree() -> void:
	Ideas.unread_replies = 0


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
	var title := UI.make_title("IDEAS", 50)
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
	_left = VBoxContainer.new()
	_left.add_theme_constant_override("separation", 8)
	left.add_child(_left)
	if Chat.is_owner():
		_left.add_child(UI.make_label("IDEAS FROM PLAYERS", 20, Config.COLOR_GOLD, HORIZONTAL_ALIGNMENT_LEFT))
		_tabs = HBoxContainer.new()
		_tabs.add_theme_constant_override("separation", 6)
		_left.add_child(_tabs)
	else:
		_left.add_child(UI.make_label("GOT AN IDEA FOR SKULLRUN?", 20, Config.COLOR_GOLD, HORIZONTAL_ALIGNMENT_LEFT))
		var how := UI.make_label("A new enemy, a power, a level... Tell the owner!\nThe best few get picked and added to the game.",
			14, Config.COLOR_MUTED, HORIZONTAL_ALIGNMENT_LEFT)
		how.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_left.add_child(how)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		_left.add_child(row)
		_input = LineEdit.new()
		_input.custom_minimum_size = Vector2(0, 46)
		_input.max_length = Ideas.IDEA_LENGTH
		_input.placeholder_text = "your idea"
		_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_input.add_theme_font_size_override("font_size", 18)
		_input.add_theme_stylebox_override("normal", UI.style_box(Config.COLOR_BG_LIGHT, Config.COLOR_MUTED))
		_input.add_theme_stylebox_override("focus", UI.style_box(Config.COLOR_BG_LIGHT, Config.COLOR_ACCENT))
		_input.text_submitted.connect(func(_t): _send())
		UI.phone_typing(_input, "Type your idea:")
		row.add_child(_input)
		var send := UI.make_button("SEND", true, 100)
		send.focus_mode = Control.FOCUS_NONE
		send.pressed.connect(_send)
		row.add_child(send)
		_note = UI.make_label("Only the owner can read your idea. Be kind!", 13, Config.COLOR_MUTED, HORIZONTAL_ALIGNMENT_LEFT)
		_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_left.add_child(_note)
		_left.add_child(UI.make_label("YOUR IDEAS", 13, Config.COLOR_MUTED, HORIZONTAL_ALIGNMENT_LEFT))
	_left_list = _scroll_list(_left)

	var right := _panel(Rect2(472, 72, 472, 452))
	var rbox := VBoxContainer.new()
	rbox.add_theme_constant_override("separation", 8)
	right.add_child(rbox)
	_right_head = UI.make_label("", 20, Config.COLOR_GOLD, HORIZONTAL_ALIGNMENT_LEFT)
	rbox.add_child(_right_head)
	_right_list = _scroll_list(rbox)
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


func _scroll_list(parent: Control) -> VBoxContainer:
	var s := ScrollContainer.new()
	s.size_flags_vertical = Control.SIZE_EXPAND_FILL
	s.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	parent.add_child(s)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 6)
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


## One idea: a small line on top (who, when), the idea, then buttons.
func _card(list: VBoxContainer, top: String, text: String, width: float, gold: bool) -> HBoxContainer:
	var p := PanelContainer.new()
	var bg := Color("ffd166") if gold else Color("3a3a3c")
	var sb := UI.style_box(bg, bg, 0, 12)
	sb.content_margin_left = 12
	sb.content_margin_right = 12
	sb.content_margin_top = 6
	sb.content_margin_bottom = 8
	p.add_theme_stylebox_override("panel", sb)
	list.add_child(p)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 2)
	p.add_child(box)
	var ink := Color("1c1c1e") if gold else Color.WHITE
	if top != "":
		var info := UI.make_label(top, 11, Color(ink, 0.7), HORIZONTAL_ALIGNMENT_LEFT)
		box.add_child(info)
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", 16)
	l.add_theme_color_override("font_color", ink)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(width, 0)
	box.add_child(l)
	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 6)
	box.add_child(buttons)
	return buttons


## The owner's replies to an idea, in gold, under it on its card.
func _add_replies(buttons: HBoxContainer, id: String, width: float) -> void:
	var box := buttons.get_parent()
	for r in Ideas.replies_to(id):
		var p := PanelContainer.new()
		var sb := UI.style_box(Config.COLOR_GOLD, Config.COLOR_GOLD, 0, 10)
		sb.content_margin_left = 10
		sb.content_margin_right = 10
		sb.content_margin_top = 4
		sb.content_margin_bottom = 6
		p.add_theme_stylebox_override("panel", sb)
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 0)
		p.add_child(v)
		v.add_child(UI.make_label(("YOU REPLIED   " if Chat.is_owner() else "THE OWNER REPLIED   ") + _when(int(r["ts"])),
			11, Color("1c1c1e", 0.7), HORIZONTAL_ALIGNMENT_LEFT))
		var l := Label.new()
		l.text = str(r["text"])
		l.add_theme_font_size_override("font_size", 15)
		l.add_theme_color_override("font_color", Color("1c1c1e"))
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size = Vector2(width - 24, 0)
		v.add_child(l)
		box.add_child(p)
		box.move_child(p, buttons.get_index())


func _hint(list: VBoxContainer, text: String) -> void:
	var l := UI.make_label(text, 15, Config.COLOR_MUTED, HORIZONTAL_ALIGNMENT_LEFT)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(CARD_WIDTH_LEFT, 0)
	list.add_child(l)


static func _when(ts: int) -> String:
	var bias := int(Time.get_time_zone_from_system().get("bias", 0)) * 60
	return Time.get_datetime_string_from_unix_time(ts + bias, true).substr(5, 11).replace("-", "/")


# ---------------------------------------------------------------------
#  Filling it in
# ---------------------------------------------------------------------
func _refresh() -> void:
	for c in _left_list.get_children():
		c.queue_free()
	for c in _right_list.get_children():
		c.queue_free()
	if Chat.is_owner():
		_fill_inbox()
	else:
		_fill_mine()
	_fill_picked()


func _fill_mine() -> void:
	if Ideas.mine.is_empty():
		_hint(_left_list, "You haven't sent any ideas yet.")
	for i in range(Ideas.mine.size() - 1, -1, -1):
		var idea: Dictionary = Ideas.mine[i]
		var got := Ideas.is_picked(str(idea["id"]))
		var row := _card(_left_list, ("PICKED!   " if got else "sent   ") + _when(int(idea["ts"])), str(idea["text"]), CARD_WIDTH_LEFT, got)
		_add_replies(row, str(idea["id"]), CARD_WIDTH_LEFT)


func _fill_inbox() -> void:
	for c in _tabs.get_children():
		c.queue_free()
	var counts := {"new": Ideas.inbox_list("new").size(), "hidden": Ideas.inbox_list("hidden").size(),
		"blocked": Ideas.blocked.size()}
	for t in ["new", "hidden", "blocked"]:
		var b := _small("%s (%d)" % [t.to_upper(), counts[t]], _set_tab.bind(t),
			Config.COLOR_GEM if t == "new" and counts[t] > 0 else Config.COLOR_BONE)
		if t == _tab:
			b.add_theme_stylebox_override("normal", UI.style_box(Color(Config.COLOR_ACCENT, 0.35), Config.COLOR_ACCENT))
		_tabs.add_child(b)
	if _tab == "blocked":
		if Ideas.blocked.is_empty():
			_hint(_left_list, "Nobody is blocked.")
		for code in Ideas.blocked:
			var row := _card(_left_list, "", str(Ideas.blocked[code]), CARD_WIDTH_LEFT, false)
			row.add_child(_small("UNBLOCK", Ideas.unblock.bind(code)))
		return
	var list := Ideas.inbox_list(_tab)
	if list.is_empty():
		_hint(_left_list, "No new ideas yet. They show up here when players send them,\neven ones sent while you were away (if the chat server kept them)." \
			if _tab == "new" else "Nothing hidden.")
	for idea in list:
		var id := str(idea["id"])
		var from := str(idea["from"])
		var row := _card(_left_list, "%s   %s" % [idea["name"], _when(int(idea["ts"]))], str(idea["text"]), CARD_WIDTH_LEFT, false)
		_add_replies(row, id, CARD_WIDTH_LEFT)
		if _tab == "new":
			row.add_child(_small("PICK", _pick.bind(id), Config.COLOR_GOLD))
			row.add_child(_small("REPLY", _show_dialog.bind(id), Config.COLOR_GEM))
			row.add_child(_small("HIDE", Ideas.hide_idea.bind(id)))
		else:
			row.add_child(_small("SHOW AGAIN", Ideas.unhide.bind(id)))
		row.add_child(_small("SURE?" if _sure == from else "BLOCK", _block.bind(from), Config.COLOR_ACCENT))


func _fill_picked() -> void:
	var owner := Chat.is_owner()
	_right_head.text = "PICKED  (%d/%d)" % [Ideas.picked.size(), Ideas.MAX_PICKED] if owner else "PICKED BY THE OWNER"
	if Ideas.picked.is_empty():
		_hint(_right_list, "Pick the best ideas on the left.\nEvery player sees them here." if owner \
			else "No ideas picked yet.\nYours could be the first!")
	for i in range(Ideas.picked.size() - 1, -1, -1):
		var p: Dictionary = Ideas.picked[i]
		var row := _card(_right_list, "idea from " + str(p["name"]), str(p["text"]), CARD_WIDTH_RIGHT, true)
		if owner:
			_add_replies(row, str(p["id"]), CARD_WIDTH_RIGHT)
			row.add_child(_small("UNPICK", Ideas.unpick.bind(str(p["id"]))))
			if Ideas.inbox.has(str(p["id"])):
				row.add_child(_small("REPLY", _show_dialog.bind(str(p["id"])), Color("1c1c1e")))
		else:
			row.queue_free()


func _set_tab(t: String) -> void:
	_tab = t
	_sure = ""
	_refresh()


func _pick(id: String) -> void:
	var why := Ideas.pick(id)
	if why != "":
		Chat._banner.show_message("IDEAS", why, "info", "")
	else:
		Sfx.play("gem", 1.0)


func _block(code: String) -> void:
	if _sure != code:
		_sure = code
		_refresh()
		return
	_sure = ""
	Ideas.block(code)


func _send() -> void:
	var why := Ideas.send_idea(_input.text)
	if why == "":
		_input.text = ""
		_note.text = "Sent! Thanks for your idea!"
		_note.add_theme_color_override("font_color", Config.COLOR_GEM)
		Sfx.play("jump", 1.4)
	else:
		_note.text = why
		_note.add_theme_color_override("font_color", Config.COLOR_ACCENT)


# ---------------------------------------------------------------------
#  REPLY (owner): a message to the player who sent one idea
# ---------------------------------------------------------------------
func _build_dialog() -> void:
	_dialog = ColorRect.new()
	_dialog.color = Color(0, 0, 0, 0.7)
	_dialog.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_dialog.visible = false
	add_child(_dialog)
	var center := UI.make_center()
	_dialog.add_child(center)
	var panel := UI.make_panel(560)
	center.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	panel.add_child(box)
	box.add_child(UI.make_title("REPLY", 44))
	_dialog_idea = UI.make_label("", 15, Config.COLOR_MUTED)
	_dialog_idea.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_dialog_idea.custom_minimum_size = Vector2(500, 0)
	box.add_child(_dialog_idea)
	_dialog_edit = LineEdit.new()
	_dialog_edit.custom_minimum_size = Vector2(0, 46)
	_dialog_edit.max_length = Ideas.REPLY_LENGTH
	_dialog_edit.placeholder_text = "your reply"
	_dialog_edit.add_theme_font_size_override("font_size", 18)
	_dialog_edit.add_theme_stylebox_override("normal", UI.style_box(Config.COLOR_BG_LIGHT, Config.COLOR_MUTED))
	_dialog_edit.add_theme_stylebox_override("focus", UI.style_box(Config.COLOR_BG_LIGHT, Config.COLOR_ACCENT))
	_dialog_edit.text_submitted.connect(func(_t): _send_reply())
	UI.phone_typing(_dialog_edit, "Type your reply:")
	box.add_child(_dialog_edit)
	_dialog_note = UI.make_label("Only this player sees it.", 13, Config.COLOR_MUTED)
	box.add_child(_dialog_note)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 12)
	box.add_child(row)
	var send := UI.make_button("SEND REPLY", true, 200)
	send.pressed.connect(_send_reply)
	row.add_child(send)
	var back := UI.make_button("BACK", false, 140)
	back.pressed.connect(func(): _dialog.visible = false)
	row.add_child(back)


func _show_dialog(id: String) -> void:
	if not Ideas.inbox.has(id):
		return
	_reply_to = id
	var idea: Dictionary = Ideas.inbox[id]
	_dialog_idea.text = "%s's idea:\n\"%s\"" % [idea["name"], idea["text"]]
	_dialog_edit.text = ""
	_dialog_note.text = "Only %s sees your reply." % idea["name"]
	_dialog_note.add_theme_color_override("font_color", Config.COLOR_MUTED)
	_dialog.visible = true
	_dialog_edit.grab_focus()


func _send_reply() -> void:
	var why := Ideas.send_reply(_reply_to, _dialog_edit.text)
	if why != "":
		_dialog_note.text = why
		_dialog_note.add_theme_color_override("font_color", Config.COLOR_ACCENT)
		return
	_dialog.visible = false
	Sfx.play("jump", 1.4)
