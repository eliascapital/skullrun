extends Control
## MULTIPLAYER (title screen → GAMEMODE → MULTIPLAYER): pick a username, then
## HOST A GAME (you get a PIN, pick RACE or CO-OP and the levels) or JOIN A
## GAME (type a PIN). The connection itself is in scripts/net.gd (the `Net` autoload).

const UI = preload("res://scripts/ui/ui.gd")
const ClansScript = preload("res://scripts/clans.gd")
const MenuBackground = preload("res://scripts/ui/menu_background.gd")
const Skins = preload("res://scripts/skins.gd")

const NAME_WORDS_A := ["Spooky", "Bony", "Speedy", "Grim", "Jumpy", "Sneaky", "Rattly", "Zippy", "Creepy", "Lucky"]
const NAME_WORDS_B := ["Skull", "Bones", "Ghost", "Bat", "Goblin", "Pumpkin", "Wizard", "Ninja", "Gremlin", "Spider"]
const GRID_COLUMNS := 14

var _pages := {}
var _name_edit: LineEdit
var _hi_label: Label
var _home_message: Label
var _pin_edit: LineEdit
var _wait_label: Label
var _lobby_box: VBoxContainer
var _start_button: Button
var _level_buttons: Array = []
var _picked: Array = []  # the host's picked levels, in order


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(MenuBackground.new())
	var center := UI.make_center()
	add_child(center)
	_build_name_page(center)
	_build_home_page(center)
	_build_join_page(center)
	_build_wait_page(center)
	_build_lobby_page(center)
	Net.status_changed.connect(_on_status)
	Net.failed.connect(_on_failed)
	Net.lobby_changed.connect(_refresh_lobby)
	if Net.state == "lobby":
		_picked = Net.levels.duplicate()
		_show("lobby")
	elif Game.username == "":
		_show("name")
	else:
		_show("home")
	if Net.last_error != "" and Net.state == "off":
		_home_message.text = Net.last_error
	Net.last_error = ""


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause") or event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_back()


func _back() -> void:
	if _pages["lobby"].visible or _pages["wait"].visible:
		Net.leave()
		_show("home")
	elif _pages["join"].visible or (_pages["name"].visible and Game.username != ""):
		_show("home")
	else:
		Net.leave()
		Game.goto_title()


func _show(page: String) -> void:
	for p in _pages:
		_pages[p].visible = p == page
	match page:
		"name":
			_name_edit.text = Game.username
			_name_edit.grab_focus()
		"home":
			_hi_label.text = "Hi, %s!" % Game.username
			_pages["home"].find_children("*", "Button", true, false)[0].grab_focus()
		"join":
			_pin_edit.text = ""
			_pin_edit.grab_focus()
		"lobby":
			_refresh_lobby()


func _page(center: CenterContainer, key: String, width: float) -> VBoxContainer:
	var panel := UI.make_panel(width)
	center.add_child(panel)
	_pages[key] = panel
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	panel.add_child(box)
	return box


# ---------------------------------------------------------------------
#  Username
# ---------------------------------------------------------------------
func _build_name_page(center: CenterContainer) -> void:
	var box := _page(center, "name", 480)
	box.add_child(UI.make_title("MULTIPLAYER", 52))
	box.add_child(UI.make_label("Pick a username!\nThe other players will see it.", 17, Config.COLOR_MUTED))
	_name_edit = _line_edit("your name", Net.NAME_LENGTH)
	_name_edit.text_submitted.connect(func(_t): _save_name())
	UI.phone_typing(_name_edit, "Pick a username:")
	box.add_child(_centered(_name_edit))
	var row := _row(box)
	var random := UI.make_button("RANDOM NAME", false, 200)
	random.pressed.connect(func(): _name_edit.text = "%s %s" % [NAME_WORDS_A.pick_random(), NAME_WORDS_B.pick_random()])
	row.add_child(random)
	var ok := UI.make_button("OK", true, 140)
	ok.pressed.connect(_save_name)
	row.add_child(ok)
	var back := UI.make_button("BACK", false, 160)
	back.pressed.connect(_back)
	box.add_child(_centered(back))


func _save_name() -> void:
	var picked := Net.clean_name(_name_edit.text)
	if picked == "":
		_name_edit.text = ""
		_name_edit.placeholder_text = "type a name first!"
		_name_edit.grab_focus()
		return
	Game.username = picked
	Game.save_progress()
	_show("home")


# ---------------------------------------------------------------------
#  Host or join
# ---------------------------------------------------------------------
func _build_home_page(center: CenterContainer) -> void:
	var box := _page(center, "home", 520)
	box.add_child(UI.make_title("MULTIPLAYER", 52))
	_hi_label = UI.make_label("", 22, Config.COLOR_BONE)
	box.add_child(_hi_label)
	box.add_child(UI.make_label("RACE your friends, or team up in CO-OP\nand help each other to the end!", 15, Config.COLOR_MUTED))
	var host := UI.make_button("HOST A GAME", true, 300)
	host.pressed.connect(_host)
	box.add_child(_centered(host))
	var join := UI.make_button("JOIN A GAME", true, 300)
	join.pressed.connect(_show.bind("join"))
	box.add_child(_centered(join))
	_home_message = UI.make_label(" ", 16, Config.COLOR_ACCENT)
	box.add_child(_home_message)
	if not Net.available():
		host.disabled = true
		join.disabled = true
		_home_message.text = "Multiplayer works in the web browser version!"
	var row := _row(box)
	var rename := UI.make_button("CHANGE NAME", false, 200)
	rename.pressed.connect(_show.bind("name"))
	row.add_child(rename)
	var back := UI.make_button("BACK", false, 140)
	back.pressed.connect(_back)
	row.add_child(back)


func _host() -> void:
	_home_message.text = " "
	_picked = []
	_wait_label.text = "Making a game..."
	_show("wait")
	Net.host()


func _on_failed(reason: String) -> void:
	_show("home")
	_home_message.text = reason
	Net.last_error = ""
	Sfx.play("click", 0.6)


func _on_status(text: String) -> void:
	if text != "":
		_wait_label.text = text
	elif Net.state == "lobby":
		_show("lobby")


# ---------------------------------------------------------------------
#  Join: type the PIN (or tap it in on the number pad, for phones)
# ---------------------------------------------------------------------
func _build_join_page(center: CenterContainer) -> void:
	var box := _page(center, "join", 440)
	box.add_child(UI.make_title("JOIN A GAME", 48))
	box.add_child(UI.make_label("Type the game's PIN.\nThe host can see it on their screen.", 16, Config.COLOR_MUTED))
	_pin_edit = _line_edit("PIN", Net.PIN_LENGTH)
	_pin_edit.text_changed.connect(func(t: String):
		var digits := ""
		for ch in t:
			if ch >= "0" and ch <= "9":
				digits += ch
		if digits != t:
			_pin_edit.text = digits
			_pin_edit.caret_column = digits.length())
	_pin_edit.text_submitted.connect(func(_t): _join())
	UI.phone_typing(_pin_edit, "Type the game's PIN:")
	box.add_child(_centered(_pin_edit))
	var pad := GridContainer.new()
	pad.columns = 6
	pad.add_theme_constant_override("h_separation", 6)
	pad.add_theme_constant_override("v_separation", 6)
	for key in ["1", "2", "3", "4", "5", "<", "6", "7", "8", "9", "0", "OK"]:
		var b := UI.make_button(key, key == "OK", 52)
		b.custom_minimum_size = Vector2(52, 42)
		b.focus_mode = Control.FOCUS_NONE
		b.pressed.connect(_pad.bind(key))
		pad.add_child(b)
	box.add_child(_centered(pad))
	var back := UI.make_button("BACK", false, 160)
	back.pressed.connect(_back)
	box.add_child(_centered(back))


func _pad(key: String) -> void:
	if key == "OK":
		_join()
	elif key == "<":
		_pin_edit.text = _pin_edit.text.left(-1)
	elif _pin_edit.text.length() < Net.PIN_LENGTH:
		_pin_edit.text += key


func _join() -> void:
	var pin := _pin_edit.text.strip_edges()
	if pin.length() != Net.PIN_LENGTH:
		_pin_edit.placeholder_text = "%d numbers" % Net.PIN_LENGTH
		_pin_edit.text = ""
		return
	_home_message.text = " "
	_wait_label.text = "Looking for game %s..." % pin
	_show("wait")
	Net.join(pin)


func _build_wait_page(center: CenterContainer) -> void:
	var box := _page(center, "wait", 440)
	box.add_child(UI.make_title("MULTIPLAYER", 48))
	_wait_label = UI.make_label("", 18, Config.COLOR_BONE)
	box.add_child(_wait_label)
	var cancel := UI.make_button("CANCEL", false, 160)
	cancel.pressed.connect(_back)
	box.add_child(_centered(cancel))


# ---------------------------------------------------------------------
#  The lobby: who's here, the PIN, and (for the host) picking the levels
# ---------------------------------------------------------------------
func _build_lobby_page(center: CenterContainer) -> void:
	_lobby_box = _page(center, "lobby", 860)
	_lobby_box.add_theme_constant_override("separation", 8)


func _refresh_lobby() -> void:
	if not _pages["lobby"].visible:
		return
	for c in _lobby_box.get_children():
		c.queue_free()
	_level_buttons = []
	var host := Net.is_host()
	_lobby_box.add_child(UI.make_title("PIN  %s" % Net.pin, 44))
	_lobby_box.add_child(UI.make_label(("Tell your friends this PIN!   " if host
		else "You're in! Waiting for the host.   ") + _kind_text(), 15, Config.COLOR_MUTED))
	# the players
	var names := HFlowContainer.new()
	names.alignment = FlowContainer.ALIGNMENT_CENTER
	names.add_theme_constant_override("h_separation", 18)
	var ids := Net.players.keys()
	ids.sort()
	for id in ids:
		var text := Net.player_name(id)
		if id == 1:
			text += " (host)"
		var color := Config.COLOR_GOLD if id == Net.my_id() else Config.COLOR_BONE
		var clan := Net.player_clan(id)
		if clan.is_empty():
			names.add_child(UI.make_label(text, 19, color))
		else:  # the clan badge in front (a crown for last week's top clan)
			var row := HBoxContainer.new()
			row.add_theme_constant_override("separation", 4)
			row.add_child(ClansScript.Badge.new(clan["c"], clan["i"], clan["crown"], 28))
			row.add_child(UI.make_label(text, 19, color))
			row.tooltip_text = Clans.clan_name(clan["n"])
			names.add_child(row)
	_lobby_box.add_child(UI.make_label("PLAYERS  %d / %d" % [ids.size(), Net.MAX_PLAYERS], 14, Config.COLOR_ACCENT))
	_lobby_box.add_child(names)
	# the levels
	if host:
		_lobby_box.add_child(UI.make_label("Tap levels to add them to the game (in order):", 15, Config.COLOR_ACCENT))
		var grid := GridContainer.new()
		grid.columns = GRID_COLUMNS
		grid.add_theme_constant_override("h_separation", 4)
		grid.add_theme_constant_override("v_separation", 4)
		for i in Game.level_count():
			var b := UI.make_button(Game.level_tag(i), false, 50)
			b.custom_minimum_size = Vector2(50, 30)
			b.add_theme_font_size_override("font_size", 15)
			for state in ["normal", "hover", "pressed", "focus", "disabled"]:
				var sb: StyleBoxFlat = b.get_theme_stylebox(state).duplicate()
				sb.content_margin_left = 2
				sb.content_margin_right = 2
				sb.content_margin_top = 2
				sb.content_margin_bottom = 2
				b.add_theme_stylebox_override(state, sb)
			b.tooltip_text = Game.level_name(i)
			b.disabled = not Game.is_unlocked(i)  # only levels you've unlocked
			b.pressed.connect(_toggle_level.bind(i))
			grid.add_child(b)
			_level_buttons.append(b)
		_lobby_box.add_child(_centered(grid))
		_color_level_buttons()
	var race := UI.make_label(_race_text(), 16, Config.COLOR_GOLD)
	race.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	race.custom_minimum_size.x = 780
	race.name = "Race"
	_lobby_box.add_child(race)
	var row := _row(_lobby_box)
	if host:
		# race or co-op (the host picks)
		for k in [["race", "RACE"], ["coop", "CO-OP"]]:
			var kb := UI.make_button(k[1], Net.kind == k[0], 110)
			kb.pressed.connect(Net.set_kind.bind(k[0]))
			row.add_child(kb)
		var gap := Control.new()
		gap.custom_minimum_size.x = 24
		row.add_child(gap)
		var clear := UI.make_button("CLEAR", false, 110)
		clear.pressed.connect(func():
			_picked = []
			Net.set_levels(_picked))
		row.add_child(clear)
		_start_button = UI.make_button("START CO-OP" if Net.is_coop() else "START RACE", true, 210)
		_start_button.disabled = Net.levels.is_empty()
		_start_button.pressed.connect(Net.start_race)
		row.add_child(_start_button)
	var leave := UI.make_button("LEAVE", false, 120)
	leave.pressed.connect(_back)
	row.add_child(leave)
	if host and _start_button and not _start_button.disabled:
		_start_button.grab_focus()
	else:
		leave.grab_focus()


func _race_text() -> String:
	if Net.levels.is_empty():
		return "No levels picked yet." if Net.is_host() else "The host is picking the levels..."
	var parts := []
	for i in Net.levels:
		parts.append(Game.level_tag(int(i)))
	var word := "level" if Net.levels.size() == 1 else "levels"
	return "%s (%d %s):  %s" % ["CO-OP" if Net.is_coop() else "RACE", Net.levels.size(), word, "  •  ".join(parts)]


func _kind_text() -> String:
	if Net.is_coop():
		return "CO-OP: play as a team and save each other!"
	return "RACE: first to the end wins!"


func _toggle_level(i: int) -> void:
	if i in _picked:
		_picked.erase(i)
	else:
		_picked.append(i)
	Net.set_levels(_picked)


## Picked levels are red, with their place in the race.
func _color_level_buttons() -> void:
	for i in _level_buttons.size():
		var b: Button = _level_buttons[i]
		var at := _picked.find(i)
		var sb: StyleBoxFlat = b.get_theme_stylebox("normal").duplicate()
		sb.bg_color = Color(Config.COLOR_ACCENT, 0.9) if at >= 0 else Color(0, 0, 0, 0.25)
		b.add_theme_stylebox_override("normal", sb)


# ---------------------------------------------------------------------
func _line_edit(placeholder: String, max_length: int) -> LineEdit:
	var e := LineEdit.new()
	e.custom_minimum_size = Vector2(300, 48)
	e.alignment = HORIZONTAL_ALIGNMENT_CENTER
	e.max_length = max_length
	e.placeholder_text = placeholder
	e.add_theme_font_size_override("font_size", 22)
	e.add_theme_stylebox_override("normal", UI.style_box(Config.COLOR_BG_LIGHT, Config.COLOR_MUTED))
	e.add_theme_stylebox_override("focus", UI.style_box(Config.COLOR_BG_LIGHT, Config.COLOR_ACCENT))
	return e


func _row(box: VBoxContainer) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 12)
	box.add_child(row)
	return row


func _centered(c: Control) -> CenterContainer:
	var cc := CenterContainer.new()
	cc.add_child(c)
	return cc
