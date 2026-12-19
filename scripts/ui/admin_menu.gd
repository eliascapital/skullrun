extends Control
## ADMIN (title screen, top right under CLANS; only on the owner's device, once the
## owner code was typed in CODE): who's playing right now, and gifts for them
## (scripts/admin.gd sends and receives). Left: ONLINE NOW / RECENT players (tap one
## to pick them). Right: what to give (gems, a skin, a pack, the pet pack, a pet),
## then who gets it: the picked player, everyone online, or everyone in your clan.
## CLAN POINTS adds to a clan's score on the clan board this week (the picked
## player's clan or yours); TAKE BACK GEMS undoes every gem gift sent to them.

const UI = preload("res://scripts/ui/ui.gd")
const MenuBackground = preload("res://scripts/ui/menu_background.gd")
const Skins = preload("res://scripts/skins.gd")
const Pets = preload("res://scripts/pets.gd")

const GEM_PRESETS := [100, 1000, 10000, 100000, 1000000]
const PANEL_KINDS := ["gems", "skin", "pack", "petpack", "pet", "clanpts", "undo"]
const KIND_NAMES := {"gems": "GEMS", "skin": "SKIN", "pack": "PACK", "petpack": "PET PACK", "pet": "PET",
	"clanpts": "CLAN POINTS", "undo": "TAKE BACK GEMS"}

var _tab := "online"  # "online" or "recent"
var _picked := ""  # the picked player's friend code
var _kind := "gems"
var _what := ""
var _gems := 1000
var _sure := ""  # "online" / "clan": the big buttons ask "SURE?" once

var _status: Label
var _tabs: HBoxContainer
var _list: VBoxContainer
var _kinds: HFlowContainer
var _choices: HFlowContainer
var _amount: LineEdit
var _summary: Label
var _to_player: Button
var _to_online: Button
var _to_clan: Button
var _note: Label
var _redraw_wait := 0.0


func _ready() -> void:
	add_child(MenuBackground.new())
	if not Chat.is_owner():
		Game.goto_title.call_deferred()
		return
	_build()
	Admin.changed.connect(_refresh_list)
	Clans.changed.connect(_refresh_targets)
	Admin.viewing = true
	Admin.ping()
	_refresh_list()
	_fill_choices()


func _exit_tree() -> void:
	Admin.viewing = false


func _process(delta: float) -> void:
	if _status == null:
		return
	var n := Admin.online_codes().size()
	_status.text = ("%d online" % n) if Chat.online() else "connecting..."
	_status.add_theme_color_override("font_color", Config.COLOR_GEM if Chat.online() else Config.COLOR_MUTED)
	# players drop off the ONLINE list when they stop answering
	_redraw_wait -= delta
	if _redraw_wait <= 0.0:
		_redraw_wait = 5.0
		_refresh_list()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") or event.is_action_pressed("pause"):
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
	var title := UI.make_title("ADMIN", 50)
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
	lbox.add_child(UI.make_label("PLAYERS", 20, Config.COLOR_GOLD, HORIZONTAL_ALIGNMENT_LEFT))
	_tabs = HBoxContainer.new()
	_tabs.add_theme_constant_override("separation", 6)
	lbox.add_child(_tabs)
	_list = _scroll_list(lbox)

	var right := _panel(Rect2(472, 72, 472, 452))
	var rbox := VBoxContainer.new()
	rbox.add_theme_constant_override("separation", 6)
	right.add_child(rbox)
	rbox.add_child(UI.make_label("GIVE", 20, Config.COLOR_GOLD, HORIZONTAL_ALIGNMENT_LEFT))
	_kinds = HFlowContainer.new()
	_kinds.add_theme_constant_override("h_separation", 5)
	_kinds.add_theme_constant_override("v_separation", 5)
	rbox.add_child(_kinds)
	var s := ScrollContainer.new()
	s.custom_minimum_size = Vector2(0, 104)
	s.size_flags_vertical = Control.SIZE_EXPAND_FILL
	s.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	rbox.add_child(s)
	_choices = HFlowContainer.new()
	_choices.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_choices.add_theme_constant_override("h_separation", 5)
	_choices.add_theme_constant_override("v_separation", 5)
	s.add_child(_choices)
	_summary = UI.make_label("", 17, Config.COLOR_BONE, HORIZONTAL_ALIGNMENT_LEFT)
	_summary.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rbox.add_child(_summary)
	_to_player = _target_button(_give_player)
	rbox.add_child(_to_player)
	_to_online = _target_button(_give_group.bind("online"))
	rbox.add_child(_to_online)
	_to_clan = _target_button(_give_group.bind("clan"))
	rbox.add_child(_to_clan)
	_note = UI.make_label("", 13, Config.COLOR_MUTED, HORIZONTAL_ALIGNMENT_LEFT)
	_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rbox.add_child(_note)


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


func _small(text: String, action: Callable, on := false, color := Config.COLOR_BONE) -> Button:
	var b := UI.make_button(text, on, 0)
	b.add_theme_font_size_override("font_size", 13)
	b.add_theme_color_override("font_color", color)
	b.custom_minimum_size = Vector2(0, 30)
	for state in ["normal", "hover", "pressed", "focus", "disabled"]:
		var sb: StyleBoxFlat = b.get_theme_stylebox(state)
		sb.content_margin_left = 9
		sb.content_margin_right = 9
		sb.content_margin_top = 2
		sb.content_margin_bottom = 2
	b.pressed.connect(action)
	return b


func _target_button(action: Callable) -> Button:
	var b := UI.make_button("", false, 0)
	b.add_theme_font_size_override("font_size", 16)
	b.custom_minimum_size = Vector2(0, 38)
	for state in ["normal", "hover", "pressed", "focus", "disabled"]:
		var sb: StyleBoxFlat = b.get_theme_stylebox(state)
		sb.content_margin_top = 2
		sb.content_margin_bottom = 2
	b.pressed.connect(action)
	return b


# ---------------------------------------------------------------------
#  The players
# ---------------------------------------------------------------------
func _refresh_list() -> void:
	if _list == null:
		return
	for c in _tabs.get_children():
		c.queue_free()
	var online := Admin.players(true)
	for t in [["online", "ONLINE NOW (%d)" % online.size()], ["recent", "RECENT"]]:
		var b := _small(t[1], func():
			_tab = t[0]
			_refresh_list()
		, _tab == t[0])
		_tabs.add_child(b)
	var ping := _small("REFRESH", func():
		Admin.ping()
		_note.text = "Asking every game who's there..."
	)
	_tabs.add_child(ping)
	for c in _list.get_children():
		c.queue_free()
	var list := online if _tab == "online" else Admin.players(false)
	if list.is_empty():
		var l := UI.make_label("Nobody yet. Games answer within a few seconds of opening this screen."
			if _tab == "online" else "Nobody seen yet.", 14, Config.COLOR_MUTED, HORIZONTAL_ALIGNMENT_LEFT)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_list.add_child(l)
	for p in list:
		_list.add_child(_player_card(p))
	_refresh_targets()


func _player_card(p: Dictionary) -> Control:
	var picked: bool = p["code"] == _picked
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(0, 58)
	var bg := Color("ffd166") if picked else Color("3a3a3c")
	for state in ["normal", "hover", "pressed"]:
		b.add_theme_stylebox_override(state, UI.style_box(bg.lightened(0.08 if state == "hover" else 0.0), bg, 0, 12))
	b.pressed.connect(func():
		_picked = "" if picked else p["code"]
		_sure = ""
		_refresh_list()
	)
	var ink := Color("1c1c1e") if picked else Color.WHITE
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 0)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	box.offset_left = 12
	box.offset_top = 5
	box.offset_right = -12
	b.add_child(box)
	var top := HBoxContainer.new()
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(top)
	var dot := UI.make_label("●" if p["online"] else "○", 14, Config.COLOR_GEM if p["online"] else Config.COLOR_MUTED)
	top.add_child(dot)
	var name := UI.make_label(" " + str(p["name"]), 17, ink, HORIZONTAL_ALIGNMENT_LEFT)
	name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(name)
	var gems: int = p["gems"]
	top.add_child(UI.make_label("∞ gems" if gems < 0 else "%s gems" % Skins.format_gems(gems), 13, Color(ink, 0.8)))
	var info := [str(p["where"]) if p["online"] else "seen " + _ago(int(p["at"]))]
	var skin := Skins.find(str(p["skin"]))
	if not skin.is_empty():
		info.append(skin["name"])
	if str(p["clan"]) != "":
		info.append(str(p["clan"]))
	var l := UI.make_label(" · ".join(info), 12, Color(ink, 0.7), HORIZONTAL_ALIGNMENT_LEFT)
	l.clip_text = true
	box.add_child(l)
	return b


static func _ago(at: int) -> String:
	var s := int(Time.get_unix_time_from_system()) - at
	if s < 3600:
		return "%d min ago" % maxi(s / 60, 1)
	if s < 86400:
		return "%d h ago" % (s / 3600)
	return "%d days ago" % (s / 86400)


# ---------------------------------------------------------------------
#  What to give
# ---------------------------------------------------------------------
func _fill_choices() -> void:
	for c in _kinds.get_children():
		c.queue_free()
	for k in PANEL_KINDS:
		_kinds.add_child(_small(KIND_NAMES[k], _set_kind.bind(k), _kind == k))
	for c in _choices.get_children():
		c.queue_free()
	_amount = null
	match _kind:
		"gems", "clanpts":
			if _kind == "clanpts":
				var how := UI.make_label("Points for the clan board this week (they count for next week's crown too).",
					13, Config.COLOR_MUTED, HORIZONTAL_ALIGNMENT_LEFT)
				how.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				how.custom_minimum_size = Vector2(420, 0)
				_choices.add_child(how)
			for n in GEM_PRESETS:
				_choices.add_child(_small(Skins.format_gems(n), _set_gems.bind(n), _gems == n, Config.COLOR_GEM))
			_amount = LineEdit.new()
			_amount.custom_minimum_size = Vector2(150, 30)
			_amount.placeholder_text = "other amount"
			_amount.max_length = 9
			_amount.add_theme_font_size_override("font_size", 14)
			_amount.add_theme_stylebox_override("normal", UI.style_box(Config.COLOR_BG_LIGHT, Config.COLOR_MUTED, 2, 6))
			_amount.add_theme_stylebox_override("focus", UI.style_box(Config.COLOR_BG_LIGHT, Config.COLOR_ACCENT, 2, 6))
			if not _gems in GEM_PRESETS:
				_amount.text = str(_gems)
			_amount.text_changed.connect(func(t):
				var digits := ""
				for ch in t:
					if ch >= "0" and ch <= "9":
						digits += ch
				if digits != "":
					_gems = clampi(int(digits), 1, Admin.MAX_GEMS)
					_sure = ""
					_refresh_targets()
			)
			UI.phone_typing(_amount, "How many gems?")
			_choices.add_child(_amount)
		"skin":
			for s in Skins.SKINS:
				if Admin.gift_blocker("skin", s["id"], 1) == "":
					_choices.add_child(_small(s["name"], _set_what.bind(s["id"]), _what == s["id"]))
		"pack":
			for p in Skins.PACKS:
				_choices.add_child(_small(p["name"], _set_what.bind(p["id"]), _what == p["id"], p["color"]))
		"petpack":
			_choices.add_child(UI.make_label("Opens a free Pet Pack for them.", 14, Config.COLOR_MUTED, HORIZONTAL_ALIGNMENT_LEFT))
		"undo":
			var how := UI.make_label("Takes back every gem gift you gave them. If a gift hasn't reached them yet, it never will.",
				13, Config.COLOR_MUTED, HORIZONTAL_ALIGNMENT_LEFT)
			how.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			how.custom_minimum_size = Vector2(420, 0)
			_choices.add_child(how)
		"pet":
			for p in Pets.PETS:
				if Admin.gift_blocker("pet", p["id"], 1) == "":
					_choices.add_child(_small(p["name"], _set_what.bind(p["id"]), _what == p["id"], Pets.rarity_color(p["id"])))
	_refresh_targets()


func _set_kind(k: String) -> void:
	_kind = k
	_what = ""
	_sure = ""
	_fill_choices()


func _set_gems(n: int) -> void:
	_gems = n
	_sure = ""
	_fill_choices()


func _set_what(id: String) -> void:
	_what = id
	_sure = ""
	_fill_choices()


func _blocker() -> String:
	if _kind == "undo":
		return ""
	if _kind == "clanpts":
		return "" if _gems > 0 else "Pick how many points."
	return Admin.gift_blocker(_kind, _what, _gems if _kind == "gems" else 1)


func _gift() -> String:
	if _kind == "clanpts":
		return "%s clan points" % Skins.format_gems(_gems)
	return Admin.gift_name(_kind, _what, _gems)


## The picked player's clan code ("" if none).
func _picked_clan() -> String:
	return str(Admin.seen.get(_picked, {}).get("clan_id", ""))


func _refresh_targets() -> void:
	if _summary == null:
		return
	var why := _blocker()
	if why != "":
		_summary.text = why
	elif _kind == "undo":
		_summary.text = "Take back gem gifts from:"
	elif _kind == "clanpts":
		_summary.text = "Add %s to the score of:" % _gift()
	else:
		_summary.text = "Give %s to:" % _gift()
	_summary.add_theme_color_override("font_color", Config.COLOR_MUTED if why != "" else Config.COLOR_BONE)
	var name := ""
	if Admin.seen.has(_picked):
		name = str(Admin.seen[_picked]["name"])
	_to_player.text = "PICK A PLAYER ON THE LEFT" if name == "" else name.to_upper()
	_to_player.disabled = name == "" or why != ""
	if _kind == "clanpts" and name != "":
		var pc := str(Admin.seen[_picked].get("clan", ""))
		_to_player.text = ("%s'S CLAN: %s" % [name, pc]).to_upper() if _picked_clan() != "" else "%s ISN'T IN A CLAN" % name.to_upper()
		_to_player.disabled = _picked_clan() == "" or why != ""
	var online := Admin.online_codes().size()
	_to_online.text = "SURE? EVERYONE ONLINE (%d)" % online if _sure == "online" else "EVERYONE ONLINE (%d)" % online
	_to_online.disabled = online == 0 or why != "" or _kind == "clanpts"
	var clan := Admin.clan_codes()
	if Clans.in_clan():
		var c := "MY CLAN: %s (%d)" % [Clans.clan_name(Clans.clan["n"]).to_upper(), clan.size()]
		_to_clan.text = "SURE? " + c if _sure == "clan" else c
	else:
		_to_clan.text = "MY CLAN (you're not in one)"
	_to_clan.disabled = (clan.is_empty() and _kind != "clanpts") or not Clans.in_clan() and _kind == "clanpts" or why != ""


func _give_player() -> void:
	var name := str(Admin.seen.get(_picked, {}).get("name", "them"))
	if _kind == "clanpts":
		_send_points([_picked_clan()], "%s's clan" % name)
		return
	_send([_picked], name)


func _give_group(group: String) -> void:
	if _sure != group:
		_sure = group  # a big gift: tap again to send it
		_refresh_targets()
		return
	_sure = ""
	if group == "online":
		var codes := Admin.online_codes()
		_send(codes, "%d players online" % codes.size())
	elif _kind == "clanpts":
		_send_points([Clans.clan["id"]], "your clan")
	else:
		var codes := Admin.clan_codes()
		_send(codes, "%d players in your clan" % codes.size())


func _send_points(ids: Array, who: String) -> void:
	var why := Admin.give_clan_points(ids, _gems)
	_say(why, "Added %s to %s's score!" % [_gift(), who])


func _send(codes: Array, who: String) -> void:
	if _kind == "undo":
		var r = Admin.undo_gems(codes)
		if typeof(r) == TYPE_STRING:
			_say(r, "")
		else:
			_say("", "Took back %s gems from %d player%s." % [Skins.format_gems(r[1]), r[0], "" if r[0] == 1 else "s"])
		return
	var why := Admin.give(codes, _kind, _what, _gems)
	_say(why, "Sent %s to %s! Players who are offline get it next time they play." % [_gift(), who])


func _say(why: String, done: String) -> void:
	_note.text = why if why != "" else done
	_note.add_theme_color_override("font_color", Config.COLOR_ACCENT if why != "" else Config.COLOR_GEM)
	if why == "":
		Sfx.play("gem")
	_refresh_targets()
