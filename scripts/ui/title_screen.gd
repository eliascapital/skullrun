extends Control
## The opening screen: title, description and the main menu buttons.
## To change the words, edit scripts/config.gd.

const UI = preload("res://scripts/ui/ui.gd")
const ClansScript = preload("res://scripts/clans.gd")
const MenuBackground = preload("res://scripts/ui/menu_background.gd")
const Skins = preload("res://scripts/skins.gd")
const DailyWheel = preload("res://scripts/ui/daily_wheel.gd")
const IronHeart = preload("res://scripts/iron_heart.gd")
const LevelData = preload("res://scripts/level_data.gd")
const LevelPack = preload("res://scripts/level_pack.gd")

var _title: Label
var _help_layer: Control
var _credits_layer: Control  # CREDITS: who made the game, rolling up the screen
var _credits_view: Control
var _credits_roll: VBoxContainer
var _credits_y := 0.0
var _mode_layer: Control  # GAMEMODE: CLASSIC or THE HORDE
var _worlds_layer: Control  # WORLDS: CLASSIC or the SHADOW REALM
var _worlds_first: Button
var _mode_first: Button
var _iron_layer: Control  # IRON HEART: pick the worlds whose bosses are in the rush
var _iron_box: VBoxContainer
var _iron_pick := {}  # world index -> in the rush
var _iron_start: Button
var _iron_info: Label
var _code_layer: Control
var _code_edit: LineEdit
var _code_message: Label
var _play_button: Button
var _wheel_layer: DailyWheel
var _spin_button: Button
var _spin_icon: DailyWheel.Icon
var _trophy_button: Button  # ACHIEVEMENTS, top left
var _pass_button: Button  # BATTLE PASS, under it
var _typed := ""  # letters typed on the title screen, to catch the secret code
var _time := 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(MenuBackground.new())

	var center := UI.make_center()
	add_child(center)
	var box := VBoxContainer.new()
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 6)
	center.add_child(box)

	_title = UI.make_title(Config.GAME_TITLE, 124)
	_title.pivot_offset = Vector2(0, 0)
	box.add_child(_title)

	var tagline := UI.make_label(Config.TAGLINE, 17, Config.COLOR_ACCENT)
	tagline.add_theme_constant_override("outline_size", 0)
	box.add_child(tagline)

	box.add_child(_spacer(10))

	var desc := UI.make_label(Config.DESCRIPTION, 15, Config.COLOR_MUTED)
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.custom_minimum_size = Vector2(640, 0)
	desc.add_theme_constant_override("line_spacing", 4)
	box.add_child(desc)

	box.add_child(_spacer(22))

	var play_text := _play_text()
	_play_button = UI.make_button(play_text, true, 300)
	_play_button.add_theme_font_size_override("font_size", 24)
	_play_button.custom_minimum_size.y = 56
	_play_button.pressed.connect(Game.play)
	var play_row := HBoxContainer.new()
	play_row.alignment = BoxContainer.ALIGNMENT_CENTER
	play_row.add_theme_constant_override("separation", 12)
	# CREATE (the level editor) and GAMEMODE are the same width, so PLAY stays in the middle
	var create := UI.make_button("CREATE", false, 190)
	create.add_theme_font_size_override("font_size", 22)
	create.custom_minimum_size.y = 56
	create.pressed.connect(Game.goto_my_levels)
	play_row.add_child(create)
	play_row.add_child(_play_button)
	var mode := UI.make_button("GAMEMODE", false, 190)
	mode.add_theme_font_size_override("font_size", 22)
	mode.custom_minimum_size.y = 56
	mode.pressed.connect(_show_modes.bind(true))
	play_row.add_child(mode)
	box.add_child(play_row)

	box.add_child(_spacer(6))

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 12)
	box.add_child(row)
	var levels := UI.make_button("LEVELS", false, 130)
	levels.pressed.connect(Game.goto_level_select)
	row.add_child(levels)
	var worlds := UI.make_button("WORLDS", false, 130)
	worlds.pressed.connect(_show_worlds.bind(true))
	row.add_child(worlds)
	var shop := UI.make_button("SHOP", false, 110)
	shop.pressed.connect(Game.goto_shop)
	row.add_child(shop)
	var help := UI.make_button("HOW TO PLAY", false, 170)
	help.pressed.connect(_show_help.bind(true))
	row.add_child(help)
	var story := UI.make_button("STORY", false, 110)
	story.pressed.connect(Game.play_story)
	row.add_child(story)
	var code := UI.make_button("CODE", false, 100)
	code.pressed.connect(_show_code.bind(true))
	row.add_child(code)
	if OS.get_name() != "Web":
		var quit := UI.make_button("QUIT", false, 110)
		quit.pressed.connect(get_tree().quit)
		row.add_child(quit)

	var footer := UI.make_label(Config.VERSION_TEXT, 12, Color(Config.COLOR_MUTED, 0.6))
	footer.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	footer.offset_top = -28
	footer.offset_bottom = -10
	footer.grow_horizontal = Control.GROW_DIRECTION_BOTH
	add_child(footer)

	_build_spin_button()
	_build_trophy_button()
	_build_daily_button()
	_build_credits_button()
	_build_friends_button()
	_build_ideas_button()
	_build_pass_button()
	_build_clans_button()
	if Chat.is_owner():
		_build_admin_button()
	if str(Game.current_skin().get("id", "")) == "team_calvin":
		_build_studio_button()
	_build_help()
	_build_credits()
	_build_code()
	_build_modes()
	_build_iron()
	_build_worlds()
	_wheel_layer = DailyWheel.new()
	_wheel_layer.closed.connect(_wheel_closed)
	add_child(_wheel_layer)
	_play_button.grab_focus()
	if Game.world_news >= 0:
		_show_world_news(Game.world_news)
		Game.world_news = -1
	elif not Game.season_news.is_empty():
		_show_season_news(Game.season_news)
		Game.season_news = {}


## "NEW WORLD UNLOCKED! SHADOW REALM", after the choice at the end of the classic levels.
func _show_world_news(w: int) -> void:
	var layer := ColorRect.new()
	layer.color = Color(0, 0, 0, 0.82)
	layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(layer)
	var center := UI.make_center()
	layer.add_child(center)
	var panel := UI.make_panel(560)
	center.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	panel.add_child(box)
	var news: Dictionary = Game.WORLDS[w].get("news", {})
	box.add_child(UI.make_title(news.get("title", "NEW WORLD UNLOCKED!"), 50))
	var name := UI.make_title(Game.world_label(w), 40)
	name.add_theme_color_override("font_color", (Game.WORLDS[w]["color"] as Color).lightened(0.3) if not news.is_empty() else Color("c38cff"))
	box.add_child(name)
	var text := UI.make_label(news.get("text", "A strange portal opened...\nIt's very dark in there. Stay close to the light!\nFind it any time with the WORLDS button."), 17, Config.COLOR_MUTED)
	box.add_child(text)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 12)
	box.add_child(row)
	var go := UI.make_button("GO IN", true, 170)
	go.pressed.connect(func():
		Game.set_world(w)
		Game.start_level(Game.world_first(w)))
	row.add_child(go)
	var later := UI.make_button("LATER", false, 170)
	later.pressed.connect(func():
		layer.queue_free()
		_play_button.grab_focus())
	row.add_child(later)
	Sfx.play("unlock")
	go.grab_focus()


func _process(delta: float) -> void:
	_time += delta
	if _credits_layer.visible:
		_roll_credits(delta)
	# gentle pulse on the title
	var pulse := 0.5 + 0.5 * sin(_time * 2.0)
	_title.add_theme_color_override("font_shadow_color", Config.COLOR_ACCENT_DARK.lerp(Config.COLOR_ACCENT, pulse * 0.6))
	_title.add_theme_constant_override("shadow_offset_y", int(5 + pulse * 3))
	# the DAILY SPIN button glows while today's spin is waiting
	var can := Game.can_spin()
	_spin_icon.lit = can
	var glow := 0.5 + 0.5 * sin(_time * 4.0)
	_spin_button.add_theme_color_override("font_color",
		Config.COLOR_GOLD.lerp(Color.WHITE, glow * 0.5) if can else Config.COLOR_MUTED)
	# ACHIEVEMENTS glows too while there are gems to claim
	if _trophy_button.has_meta("ready"):
		_trophy_button.add_theme_color_override("font_color", Config.COLOR_GOLD.lerp(Color.WHITE, glow * 0.5))
	if _pass_button.has_meta("ready"):
		_pass_button.add_theme_color_override("font_color", Config.COLOR_GOLD.lerp(Color.WHITE, glow * 0.5))


func _unhandled_input(event: InputEvent) -> void:
	if _wheel_layer.visible:
		return
	if _iron_layer.visible and (event.is_action_pressed("pause") or event.is_action_pressed("ui_cancel")):
		_show_iron(false)
		get_viewport().set_input_as_handled()
	elif _mode_layer.visible and (event.is_action_pressed("pause") or event.is_action_pressed("ui_cancel")):
		_show_modes(false)
		get_viewport().set_input_as_handled()
	elif _credits_layer.visible and (event.is_action_pressed("pause") or event.is_action_pressed("ui_cancel")):
		_show_credits(false)
		get_viewport().set_input_as_handled()
	elif _help_layer.visible and (event.is_action_pressed("pause") or event.is_action_pressed("ui_cancel")):
		_show_help(false)
		get_viewport().set_input_as_handled()
	elif _code_layer.visible and (event.is_action_pressed("pause") or event.is_action_pressed("ui_cancel")):
		_show_code(false)
		get_viewport().set_input_as_handled()
	elif not _code_layer.visible and event is InputEventKey and event.pressed and not event.echo \
			and event.unicode > 0:
		# typing a secret code straight onto the title screen works too
		_typed = (_typed + char(event.unicode).to_lower()).right(Game.MAX_CODE_LENGTH)
		for n in range(3, _typed.length() + 1):
			var code := _typed.right(n)
			if Game.is_code(code):
				_typed = ""
				_show_code(true)
				_submit_code(code)
				break


## DAILY SPIN, top right: opens the wheel (scripts/ui/daily_wheel.gd).
func _build_spin_button() -> void:
	_spin_button = UI.make_button("DAILY SPIN", false, 200)
	_spin_button.add_theme_stylebox_override("normal",
		UI.style_box(Color(0, 0, 0, 0.25), Color(Config.COLOR_GOLD, 0.6)))
	for state in ["normal", "hover", "pressed", "focus"]:
		_spin_button.get_theme_stylebox(state).content_margin_left = 52  # room for the wheel icon
	_spin_button.add_theme_font_size_override("font_size", 18)
	_spin_button.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	_spin_button.offset_left = -216
	_spin_button.offset_right = -16
	_spin_button.offset_top = 16
	_spin_button.offset_bottom = 56
	_spin_button.custom_minimum_size.y = 40  # short, so the side columns clear the story text
	_spin_button.pressed.connect(_open_wheel)
	add_child(_spin_button)
	_spin_icon = DailyWheel.Icon.new()
	_spin_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_spin_icon.position = Vector2(12, 4)
	_spin_icon.size = Vector2(32, 32)
	_spin_button.add_child(_spin_icon)


## ACHIEVEMENTS, top left (scripts/ui/achievements_menu.gd), with how many are
## ready to claim.
func _build_trophy_button() -> void:
	var ready := Game.claimable_count()
	_trophy_button = UI.make_button("ACHIEVEMENTS" if ready == 0 else "ACHIEVEMENTS (%d)" % ready, false, 200)
	_trophy_button.add_theme_stylebox_override("normal",
		UI.style_box(Color(0, 0, 0, 0.25), Color(Config.COLOR_GOLD, 0.6 if ready > 0 else 0.3)))
	_trophy_button.add_theme_font_size_override("font_size", 18)
	_trophy_button.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	_trophy_button.offset_left = 16
	_trophy_button.offset_right = 236
	_trophy_button.offset_top = 16
	_trophy_button.offset_bottom = 56
	_trophy_button.custom_minimum_size.y = 40  # short, so the side columns clear the story text
	if ready > 0:
		_trophy_button.set_meta("ready", true)
	_trophy_button.pressed.connect(Game.goto_achievements)
	add_child(_trophy_button)


## DAILY CHALLENGE, top left under BATTLE PASS (scripts/ui/daily_menu.gd): a new
## level every day with a board of the fastest times. Has a NEW badge until you play today's.
func _build_daily_button() -> void:
	var fresh := not Daily.played_today()
	var b := UI.make_button("DAILY CHALLENGE", false, 200)
	b.add_theme_stylebox_override("normal", UI.style_box(Color(0, 0, 0, 0.25), Color(Config.COLOR_GEM, 0.7 if fresh else 0.35)))
	if fresh:
		b.add_theme_color_override("font_color", Config.COLOR_GEM)
	b.add_theme_font_size_override("font_size", 17)
	b.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	b.offset_left = 16
	b.offset_right = 236
	b.offset_top = 108
	b.offset_bottom = 148
	b.custom_minimum_size.y = 40  # short, so the side columns clear the story text
	b.pressed.connect(Daily.open_screen)
	add_child(b)
	if fresh:  # a little NEW badge on the corner
		var badge := UI.make_label("NEW", 12, Config.COLOR_BONE)
		var sb := UI.style_box(Config.COLOR_ACCENT, Config.COLOR_ACCENT, 0, 6)
		sb.content_margin_left = 5
		sb.content_margin_right = 5
		badge.add_theme_stylebox_override("normal", sb)
		badge.position = Vector2(184, -8)
		badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(badge)


## BATTLE PASS, top left under ACHIEVEMENTS (scripts/ui/battle_pass_menu.gd),
## in this month's colour, with how many rewards are ready to claim.
func _build_pass_button() -> void:
	Game.check_season()
	var ready := Game.season_claimable_count()
	var col: Color = Game.BattlePass.info(Game.bp_season)["color"]
	_pass_button = UI.make_button("BATTLE PASS" if ready == 0 else "BATTLE PASS (%d)" % ready, false, 200)
	_pass_button.add_theme_stylebox_override("normal", UI.style_box(Color(0, 0, 0, 0.25), Color(col, 0.7 if ready > 0 else 0.4)))
	_pass_button.add_theme_color_override("font_color", col)
	_pass_button.add_theme_font_size_override("font_size", 18)
	_pass_button.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	_pass_button.offset_left = 16
	_pass_button.offset_right = 236
	_pass_button.offset_top = 62
	_pass_button.offset_bottom = 102
	_pass_button.custom_minimum_size.y = 40  # short, so the side columns clear the story text
	if ready > 0:
		_pass_button.set_meta("ready", true)
	_pass_button.pressed.connect(Game.goto_battle_pass)
	add_child(_pass_button)


## Last month's pass ended with rewards you hadn't claimed: they were given
## to you at the switch (Game.check_season), so say what you got.
func _show_season_news(news: Dictionary) -> void:
	var layer := ColorRect.new()
	layer.color = Color(0, 0, 0, 0.82)
	layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(layer)
	var center := UI.make_center()
	layer.add_child(center)
	var panel := UI.make_panel(520)
	center.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	panel.add_child(box)
	box.add_child(UI.make_title("A NEW BATTLE PASS!", 44))
	var old: Dictionary = Game.BattlePass.info(str(news["season"]))
	var lines := ["%s is over. You still had rewards to claim, so here they are:" % old["name"]]
	if int(news["gems"]) > 0:
		lines.append("+%s gems" % Skins.format_gems(int(news["gems"])))
	for id in news["skins"]:
		lines.append("the %s skin" % Skins.find(id).get("name", ""))
	if int(news["packs"]) > 0:
		lines.append("%d free pack%s (look in the shop's BOUGHT and PETS tabs)" % [news["packs"], "" if news["packs"] == 1 else "s"])
	var now: Dictionary = Game.BattlePass.info(Game.bp_season)
	lines.append("\nNow it's %s, with new skins to win!" % now["name"])
	var text := UI.make_label("\n".join(lines), 17, Config.COLOR_BONE)
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(text)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 12)
	box.add_child(row)
	var go := UI.make_button("SEE THE PASS", true, 200)
	go.pressed.connect(Game.goto_battle_pass)
	row.add_child(go)
	var later := UI.make_button("LATER", false, 150)
	later.pressed.connect(func():
		layer.queue_free()
		_play_button.grab_focus())
	row.add_child(later)
	Sfx.play("unlock")
	go.grab_focus()


## PIXEL STUDIO, top left under DAILY CHALLENGE, only while wearing Calvin the Comic.
func _build_studio_button() -> void:
	var b := UI.make_button("PIXEL STUDIO", false, 200)
	b.add_theme_stylebox_override("normal", UI.style_box(Color(0, 0, 0, 0.25), Color("ffe14d", 0.7)))
	b.add_theme_color_override("font_color", Color("ffe14d"))
	b.add_theme_font_size_override("font_size", 18)
	b.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	b.offset_left = 16
	b.offset_right = 236
	b.offset_top = 154
	b.offset_bottom = 194
	b.custom_minimum_size.y = 40  # short, so the side columns clear the story text
	b.pressed.connect(Game.goto_pixel_studio)
	add_child(b)


## CREDITS, top right under DAILY SPIN: opens the credits panel.
func _build_credits_button() -> void:
	var b := UI.make_button("CREDITS", false, 200)
	b.add_theme_stylebox_override("normal", UI.style_box(Color(0, 0, 0, 0.25), Color(Config.COLOR_ACCENT, 0.4)))
	b.add_theme_font_size_override("font_size", 18)
	b.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	b.offset_left = -216
	b.offset_right = -16
	b.offset_top = 62
	b.offset_bottom = 102
	b.custom_minimum_size.y = 40  # short, so the side columns clear the story text
	b.pressed.connect(_show_credits.bind(true))
	add_child(b)


## FRIENDS, top right under CREDITS: friend codes and chat (scripts/ui/friends_menu.gd),
## with how many new messages and requests are waiting.
func _build_friends_button() -> void:
	var waiting := Chat.unread_total()
	var b := UI.make_button("FRIENDS" if waiting == 0 else "FRIENDS (%d)" % waiting, false, 200)
	b.add_theme_stylebox_override("normal", UI.style_box(Color(0, 0, 0, 0.25), Color(Config.COLOR_GEM, 0.7 if waiting > 0 else 0.4)))
	if waiting > 0:
		b.add_theme_color_override("font_color", Config.COLOR_GEM)
	b.add_theme_font_size_override("font_size", 18)
	b.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	b.offset_left = -216
	b.offset_right = -16
	b.offset_top = 108
	b.offset_bottom = 148
	b.custom_minimum_size.y = 40  # short, so the side columns clear the story text
	b.pressed.connect(Game.goto_friends)
	add_child(b)


## CLANS, top right under IDEAS: make or join a clan (scripts/ui/clans_menu.gd),
## with your clan's badge on the button (and the crown if it won last week).
func _build_clans_button() -> void:
	var crown := Clans.has_crown()
	var b := UI.make_button("CLANS", false, 200)
	b.add_theme_stylebox_override("normal", UI.style_box(Color(0, 0, 0, 0.25), Color(Config.COLOR_GOLD if crown else Config.COLOR_GEM, 0.7 if crown else 0.4)))
	if crown:
		b.add_theme_color_override("font_color", Config.COLOR_GOLD)
	b.add_theme_font_size_override("font_size", 18)
	b.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	b.offset_left = -216
	b.offset_right = -16
	b.offset_top = 200
	b.offset_bottom = 240
	b.custom_minimum_size.y = 40  # short, so the side columns clear the story text
	b.pressed.connect(Game.goto_clans)
	add_child(b)
	if Clans.in_clan():
		var badge := ClansScript.Badge.new(Clans.clan["c"], Clans.clan["i"], crown, 34)
		badge.position = Vector2(8, 3)
		badge.size = Vector2(34, 34)
		b.add_child(badge)


## ADMIN, top right under CLANS, only on the owner's device: who's online, and
## gifts for them (scripts/ui/admin_menu.gd).
func _build_admin_button() -> void:
	var b := UI.make_button("ADMIN", false, 120)  # narrow, so it clears the story text
	b.add_theme_stylebox_override("normal", UI.style_box(Color(0, 0, 0, 0.25), Color(Config.COLOR_GOLD, 0.7)))
	b.add_theme_color_override("font_color", Config.COLOR_GOLD)
	b.add_theme_font_size_override("font_size", 18)
	b.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	b.offset_left = -136
	b.offset_right = -16
	b.offset_top = 246
	b.offset_bottom = 286
	b.custom_minimum_size.y = 40  # short, so the side columns clear the story text
	b.pressed.connect(Game.goto_admin)
	add_child(b)


## The team, by department (elias's list; keep the names spelled as he gave them).
## IDEAS, top right under FRIENDS: send ideas to the owner (scripts/ui/ideas_menu.gd).
## The owner sees how many new ideas are waiting.
func _build_ideas_button() -> void:
	var waiting := Ideas.new_count() if Chat.is_owner() else Ideas.unread_replies
	var b := UI.make_button("IDEAS" if waiting == 0 else "IDEAS (%d)" % waiting, false, 200)
	b.add_theme_stylebox_override("normal", UI.style_box(Color(0, 0, 0, 0.25), Color(Config.COLOR_GOLD, 0.7 if waiting > 0 else 0.4)))
	if waiting > 0:
		b.add_theme_color_override("font_color", Config.COLOR_GOLD)
	b.add_theme_font_size_override("font_size", 18)
	b.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	b.offset_left = -216
	b.offset_right = -16
	b.offset_top = 154
	b.offset_bottom = 194
	b.custom_minimum_size.y = 40  # short, so the side columns clear the story text
	b.pressed.connect(Game.goto_ideas)
	add_child(b)


const CREDITS := [
	["CO-CEOS", ["Elias", "Ben", "Thomas", "Rishaan"]],
	["ADVERTISING", ["In person: Noah, Chance", "Online: Jett"]],
	["IDEAS", ["Head: Rishaan", "Aiden, Cole, Tim", "and the people on 2061"]],
	["GRAPHIC DESIGN", ["Ben", "Thomas", "Elias"]],
	["TESTING", ["Head: Ben", "Mateo", "Jhon Ransom"]],
	["SOUNDS", ["Head: William", "Mateo"]],
]


const CREDITS_SPEED := 55.0  # px/s the credits roll up (holding DOWN rolls faster)


func _build_credits() -> void:
	_credits_layer = ColorRect.new()
	(_credits_layer as ColorRect).color = Color(0, 0, 0, 0.95)
	_credits_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_credits_layer.visible = false
	add_child(_credits_layer)
	# the window the credits roll through (everything outside it is cut off)
	_credits_view = Control.new()
	_credits_view.clip_contents = true
	_credits_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_credits_view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_credits_view.offset_bottom = -84
	_credits_layer.add_child(_credits_view)
	_credits_roll = VBoxContainer.new()
	_credits_roll.add_theme_constant_override("separation", 4)
	_credits_roll.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_credits_view.add_child(_credits_roll)
	_credits_roll.add_child(UI.make_title("CREDITS", 64))
	for section in CREDITS:
		_credits_roll.add_child(_spacer(26))
		_credits_roll.add_child(UI.make_label(section[0], 24, Config.COLOR_ACCENT))
		for who in section[1]:
			_credits_roll.add_child(UI.make_label(who, 20, Config.COLOR_BONE))
	_credits_roll.add_child(_spacer(60))
	_credits_roll.add_child(UI.make_label("Made with the help of Claude", 18, Config.COLOR_MUTED))
	_credits_roll.add_child(UI.make_label("Thanks for playing SKULLRUN!", 20, Config.COLOR_GOLD))
	var back := UI.make_button("BACK", true, 180)
	back.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	back.offset_left = -90
	back.offset_right = 90
	back.offset_top = -70
	back.offset_bottom = -18
	back.pressed.connect(_show_credits.bind(false))
	_credits_layer.add_child(back)


## Rolls the credits up the screen; once they're all gone, they start again from the bottom.
func _roll_credits(delta: float) -> void:
	var view := _credits_view.size
	var roll_size := _credits_roll.get_combined_minimum_size()
	_credits_roll.size = Vector2(view.x, roll_size.y)
	var fast := Input.is_action_pressed("ui_down")
	_credits_y -= delta * CREDITS_SPEED * (4.0 if fast else 1.0)
	if _credits_y < -roll_size.y:
		_credits_y = view.y
	_credits_roll.position = Vector2(0, _credits_y)


func _show_credits(show: bool) -> void:
	_credits_layer.visible = show
	if show:
		_credits_y = _credits_view.size.y  # start just under the bottom
		_roll_credits(0.0)
		(_credits_layer.find_children("*", "Button", true, false)[0] as Button).grab_focus()
	else:
		_play_button.grab_focus()


func _open_wheel() -> void:
	_wheel_layer.open()


func _wheel_closed() -> void:
	_spin_button.grab_focus()


func _build_help() -> void:
	_help_layer = ColorRect.new()
	(_help_layer as ColorRect).color = Color(0, 0, 0, 0.7)
	_help_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_help_layer.visible = false
	add_child(_help_layer)
	var center := UI.make_center()
	_help_layer.add_child(center)
	var panel := UI.make_panel(560)
	center.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	panel.add_child(box)
	var heading := UI.make_title("HOW TO PLAY", 46)
	box.add_child(heading)
	var lines := [
		["Move", "A / D  or  Left / Right arrows"],
		["Jump", "SPACE, W or Up arrow  (hold for a higher jump)"],
		["Double jump", "Jump again in mid-air  (from level 2)"],
		["Dash", "SHIFT / X  (from level 3)"],
		["Wall jump", "Jump at a wall, then jump again  (from level 7)"],
		["Ground slam", "S / Down arrow in mid-air  (from level 12)"],
		["Pause", "ESC / P"],
		["Restart level", "R"],
		["Legendary skins", "C: fire, UFO, jetpack, claws, tail spin, soul rush.  Donut: UP at a wall.  Pepe: triple jump"],
		["Touch screen", "Joystick to move (down in mid-air to slam), buttons to\njump and dash (and fire). Move them: pause, MOVE TOUCH BUTTONS"],
	]
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 24)
	grid.add_theme_constant_override("v_separation", 6)
	for l in lines:
		grid.add_child(UI.make_label(l[0], 16, Config.COLOR_ACCENT, HORIZONTAL_ALIGNMENT_RIGHT))
		grid.add_child(UI.make_label(l[1], 16, Config.COLOR_BONE, HORIZONTAL_ALIGNMENT_LEFT))
	box.add_child(grid)
	box.add_child(_spacer(6))
	var tips := UI.make_label("Collect the glowing soul gems, light the lanterns (checkpoints)\nand jump into the swirling portal to finish each level.\nStomp skeletons, but never touch ghosts! Ice: no jumping or turning.\nVents lift you, blue zones flip gravity, coloured portals warp you.", 14, Config.COLOR_MUTED)
	box.add_child(tips)
	box.add_child(_spacer(8))
	var back := UI.make_button("GOT IT", true, 180)
	back.pressed.connect(_show_help.bind(false))
	box.add_child(_centered(back))


## GAMEMODE: CLASSIC (the levels, what PLAY does), THE HORDE (scripts/horde.gd)
## or MULTIPLAYER (scripts/ui/multiplayer_menu.gd, scripts/net.gd).
func _build_modes() -> void:
	_mode_layer = ColorRect.new()
	(_mode_layer as ColorRect).color = Color(0, 0, 0, 0.7)
	_mode_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_mode_layer.visible = false
	add_child(_mode_layer)
	var center := UI.make_center()
	_mode_layer.add_child(center)
	var panel := UI.make_panel(920)
	center.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	panel.add_child(box)
	box.add_child(UI.make_title("GAMEMODE", 50))
	# (a flow, so more modes wrap onto a second row, centred)
	var row := HFlowContainer.new()
	row.alignment = FlowContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("h_separation", 10)
	row.add_theme_constant_override("v_separation", 14)
	box.add_child(row)
	var best := "Best: %d kills" % Game.horde_best if Game.horde_best > 0 else "Can you beat wave 5?"
	_mode_first = _mode_card(row, "CLASSIC",
		"Run through %d levels\nand escape the Reaper!" % Game.world_end(0), "", Game.play)
	_mode_card(row, "THE HORDE",
		"Skeletons and zombies\nkeep coming! Clear a wave\nto win gems (more each wave)!", best, Game.start_horde)
	_mode_card(row, "MULTIPLAYER",
		"Play online with friends!\nRACE to the end, or team\nup in CO-OP!", "Host a game with a PIN", Game.goto_multiplayer)
	_mode_card(row, "IRON HEART",
		"Every boss, one after\nanother, on one clock.\nDie once and start over!", "A boss rush!", _show_iron.bind(true))
	var golds := Game.medal_count(3)
	_mode_card(row, "SPEEDRUN",
		"Race the clock and the\nghost of your best run.\nWin medals!", "%d gold medal%s" % [golds, "" if golds == 1 else "s"] \
		if golds > 0 else "Bronze, silver, gold, SKULL", Game.goto_speedrun_select)
	var back := UI.make_button("BACK", false, 160)
	back.pressed.connect(_show_modes.bind(false))
	box.add_child(_centered(back))


func _mode_card(row: Container, title: String, text: String, extra: String, start: Callable) -> Button:
	var card := VBoxContainer.new()
	card.custom_minimum_size = Vector2(212, 0)
	card.add_theme_constant_override("separation", 8)
	row.add_child(card)
	var desc := UI.make_label(text, 15, Config.COLOR_BONE)
	desc.custom_minimum_size.y = 72
	desc.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	card.add_child(desc)
	card.add_child(UI.make_label(extra if extra != "" else " ", 15, Config.COLOR_GOLD))
	var b := UI.make_button(title, true, 205)
	b.custom_minimum_size.y = 52
	b.add_theme_font_size_override("font_size", 21)
	b.pressed.connect(start)
	card.add_child(_centered(b))
	return b


## IRON HEART (scripts/iron_heart.gd): tap the worlds whose bosses you want in
## the rush, then START. Only bosses you've got to are in it.
func _build_iron() -> void:
	_iron_layer = ColorRect.new()
	(_iron_layer as ColorRect).color = Color(0, 0, 0, 0.75)
	_iron_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_iron_layer.visible = false
	add_child(_iron_layer)
	var center := UI.make_center()
	_iron_layer.add_child(center)
	var panel := UI.make_panel(640)
	center.add_child(panel)
	_iron_box = VBoxContainer.new()
	_iron_box.add_theme_constant_override("separation", 10)
	panel.add_child(_iron_box)


func _fill_iron() -> void:
	for c in _iron_box.get_children():
		c.queue_free()
	_iron_box.add_child(UI.make_title("IRON HEART", 50))
	_iron_box.add_child(UI.make_label("Beat the bosses back to back, as fast as you can.\nYou only get ONE life!",
		16, Config.COLOR_MUTED))
	_iron_box.add_child(UI.make_label("Which worlds' bosses do you want?", 18, Config.COLOR_BONE))
	var first: Button = null
	for w in Game.rush_worlds():
		var n: int = (w["levels"] as Array).size()
		var idx: int = w["world"]
		if not _iron_pick.has(idx):
			_iron_pick[idx] = n > 0
		if n == 0:
			_iron_pick[idx] = false
		var b := UI.make_button("", false, 440)
		b.toggle_mode = true
		b.disabled = n == 0
		b.button_pressed = _iron_pick[idx]
		b.add_theme_stylebox_override("pressed", UI.style_box(Color(Config.COLOR_ACCENT, 0.9), Config.COLOR_GOLD, 3))
		b.add_theme_stylebox_override("hover_pressed", UI.style_box(Config.COLOR_ACCENT.lightened(0.1), Config.COLOR_GOLD, 3))
		_iron_text(b, w)
		b.toggled.connect(func(on: bool):
			_iron_pick[idx] = on
			_iron_text(b, w)
			_iron_update())
		_iron_box.add_child(_centered(b))
		var names: Array = []
		for i in w["levels"]:
			names.append(_boss_of(i))
		var who := UI.make_label(", ".join(names) if n > 0 else "Get to a boss in this world first!", 13,
			Config.COLOR_MUTED)
		who.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		who.custom_minimum_size.x = 560
		_iron_box.add_child(who)
		if first == null and n > 0:
			first = b
	_iron_info = UI.make_label(" ", 17, Config.COLOR_GOLD)
	_iron_box.add_child(_iron_info)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 12)
	_iron_box.add_child(row)
	_iron_start = UI.make_button("START RUSH", true, 220)
	_iron_start.pressed.connect(_start_iron)
	row.add_child(_iron_start)
	var back := UI.make_button("BACK", false, 160)
	back.pressed.connect(_show_iron.bind(false))
	row.add_child(back)
	_iron_update()
	if not _iron_start.disabled:
		_iron_start.grab_focus.call_deferred()
	elif first:
		first.grab_focus.call_deferred()
	else:
		back.grab_focus.call_deferred()


func _iron_text(b: Button, w: Dictionary) -> void:
	var n: int = (w["levels"] as Array).size()
	var on: bool = _iron_pick.get(w["world"], false)
	b.text = "%s   •   %d BOSS%s   %s" % [w["label"], n, "" if n == 1 else "ES", "(IN)" if on else "(OUT)"]


## The boss of a level, by its map character (IronHeart.BOSSES).
func _boss_of(index: int) -> String:
	var path: String = Game.level_paths[index]
	var text := LevelData.read_text(path)
	var map := text.substr(text.find("\n---"))
	for line in map.split("\n"):
		if line.begins_with(";"):
			continue
		for ch in IronHeart.BOSSES:
			if line.contains(ch):
				return IronHeart.BOSSES[ch]
		for ch in LevelPack.boss_chars():
			if line.contains(ch):
				return LevelPack.boss_name(ch)
	return Game.level_name(index).to_upper()


## The levels and the key (which worlds) of the rush as picked now.
func _iron_choice() -> Array:
	var levels: Array = []
	var picked: Array = []
	for w in Game.rush_worlds():
		if _iron_pick.get(w["world"], false):
			levels.append_array(w["levels"])
			picked.append(str(w["world"]))
	return [levels, ",".join(picked)]


func _iron_update() -> void:
	var choice := _iron_choice()
	var n: int = (choice[0] as Array).size()
	_iron_start.disabled = n == 0
	if n == 0:
		_iron_info.text = "Pick at least one world!"
	elif Game.iron_best.has(choice[1]):
		_iron_info.text = "%d bosses   •   Best: %s" % [n, Game.format_time(float(Game.iron_best[choice[1]]))]
	else:
		_iron_info.text = "%d boss%s   •   Win %d gems if you make it!" % [n, "" if n == 1 else "es",
			n * Game.IRON_GEMS_PER_BOSS]


func _start_iron() -> void:
	var choice := _iron_choice()
	Game.start_rush(choice[0], choice[1])


func _show_iron(show: bool) -> void:
	_iron_layer.visible = show
	_mode_layer.visible = not show  # BACK goes back to GAMEMODE
	if show:
		_fill_iron()
	else:
		_mode_first.grab_focus()


func _play_text() -> String:
	if not Game.has_progress():
		return "PLAY"
	var i := Game.continue_level()
	if Game.world_of(i) == 0:
		return "CONTINUE  •  LEVEL %d" % Game.level_number(i)
	if Game.world_of(i) == 1:
		return "CONTINUE  •  SHADOW %d" % Game.level_number(i)
	return "CONTINUE  •  %s %d" % [Game.world_label(Game.world_of(i)), Game.level_number(i)]


# ---------------------------------------------------------------------
#  WORLDS: CLASSIC or the SHADOW REALM (opens when William is beaten)
# ---------------------------------------------------------------------
func _build_worlds() -> void:
	_worlds_layer = ColorRect.new()
	(_worlds_layer as ColorRect).color = Color(0, 0, 0, 0.75)
	_worlds_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_worlds_layer.visible = false
	add_child(_worlds_layer)
	var center := UI.make_center()
	_worlds_layer.add_child(center)
	var shown: Array = []
	for w in Game.world_count():
		if not Game.world_hidden(w) or Game.world_unlocked(w):
			shown.append(w)
	var panel := UI.make_panel(maxi(640, 64 + 276 * shown.size()))
	center.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	panel.add_child(box)
	box.add_child(UI.make_title("WORLDS", 50))
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 16)
	box.add_child(row)
	for w in shown:
		var open := Game.world_unlocked(w)
		var card := VBoxContainer.new()
		card.custom_minimum_size = Vector2(260, 0)
		card.add_theme_constant_override("separation", 8)
		row.add_child(card)
		var text: String = Game.WORLDS[w]["text"] if open else "Locked!\nBeat William the Warp Demon\nin CLASSIC level %d." % int(Game.WORLDS[w].get("gate", 80))
		var desc := UI.make_label(text, 16, Config.COLOR_BONE if open else Config.COLOR_MUTED)
		desc.custom_minimum_size.y = 72
		desc.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		card.add_child(desc)
		var n := Game.world_end(w) - Game.world_first(w)
		card.add_child(UI.make_label("%d levels" % n + ("  •  you're here" if w == Game.world else ""), 15, Config.COLOR_GOLD))
		var b := UI.make_button(Game.world_label(w) if open else "LOCKED", open, 230)
		b.custom_minimum_size.y = 52
		b.add_theme_font_size_override("font_size", 22)
		b.disabled = not open
		if open and w > 0:
			var col: Color = Game.WORLDS[w]["color"]
			for st in ["normal", "hover", "focus", "pressed"]:
				var sb: StyleBoxFlat = b.get_theme_stylebox(st).duplicate()
				sb.bg_color = col.darkened(0.35 if st == "normal" else 0.15)
				sb.border_color = col.lightened(0.2)
				b.add_theme_stylebox_override(st, sb)
		b.pressed.connect(_pick_world.bind(w))
		card.add_child(_centered(b))
		if w == 0:
			_worlds_first = b
	var back := UI.make_button("BACK", false, 160)
	back.pressed.connect(_show_worlds.bind(false))
	box.add_child(_centered(back))


func _show_worlds(show: bool) -> void:
	_worlds_layer.visible = show
	if show:
		_worlds_first.grab_focus()
	else:
		_play_button.grab_focus()


## Picks a world: PLAY and the level menu follow it, and its level menu opens.
func _pick_world(w: int) -> void:
	Sfx.play("click")
	Game.set_world(w)
	Game.goto_level_select()


func _show_modes(show: bool) -> void:
	_mode_layer.visible = show
	if show:
		_mode_first.grab_focus()
	else:
		_play_button.grab_focus()


func _build_code() -> void:
	_code_layer = ColorRect.new()
	(_code_layer as ColorRect).color = Color(0, 0, 0, 0.7)
	_code_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_code_layer.visible = false
	add_child(_code_layer)
	var center := UI.make_center()
	_code_layer.add_child(center)
	var panel := UI.make_panel(440)
	center.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	panel.add_child(box)
	box.add_child(UI.make_title("SECRET CODE", 46))
	box.add_child(UI.make_label("Know a secret code? Type it in!", 16, Config.COLOR_MUTED))
	_code_edit = LineEdit.new()
	_code_edit.custom_minimum_size = Vector2(300, 48)
	_code_edit.alignment = HORIZONTAL_ALIGNMENT_CENTER
	_code_edit.max_length = 24
	_code_edit.placeholder_text = "type the code here"
	_code_edit.add_theme_font_size_override("font_size", 22)
	_code_edit.add_theme_stylebox_override("normal", UI.style_box(Config.COLOR_BG_LIGHT, Config.COLOR_MUTED))
	_code_edit.add_theme_stylebox_override("focus", UI.style_box(Config.COLOR_BG_LIGHT, Config.COLOR_ACCENT))
	_code_edit.text_submitted.connect(_submit_code)
	UI.phone_typing(_code_edit, "Type the secret code:")
	box.add_child(_centered(_code_edit))
	_code_message = UI.make_label(" ", 18, Config.COLOR_BONE)
	box.add_child(_code_message)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 12)
	box.add_child(row)
	var ok := UI.make_button("OK", true, 140)
	ok.pressed.connect(func(): _submit_code(_code_edit.text))
	row.add_child(ok)
	var back := UI.make_button("BACK", false, 140)
	back.pressed.connect(_show_code.bind(false))
	row.add_child(back)


func _show_code(show: bool) -> void:
	_code_layer.visible = show
	if show:
		_code_edit.text = ""
		_code_message.text = " "
		_code_edit.grab_focus()
	else:
		_play_button.grab_focus()


func _submit_code(code: String) -> void:
	if Game.try_ban_code(code):
		return  # the BANNED screen takes over (Game._process)
	var owner := Chat.try_owner_code(code)
	if owner >= 0:
		_code_message.text = "OWNER MODE ON!\nSend OWNER MESSAGES to everyone in FRIENDS." if owner > 0 \
			else "Owner mode is already on."
		_code_message.add_theme_color_override("font_color", Config.COLOR_GOLD)
		Sfx.play("win" if owner > 0 else "click")
		return
	var infinite := Game.try_infinite_code(code)
	if infinite >= 0:
		_code_message.text = "INFINITE GEMS!\nBuy anything in the SHOP." if infinite > 0 \
			else "You already have infinite gems!"
		_code_message.add_theme_color_override("font_color", Config.COLOR_GEM)
		Sfx.play("win" if infinite > 0 else "click")
		return
	var skin_id := Game.try_skin_code(code)
	if skin_id != "":
		_code_message.text = "%s!\nYou're wearing it now. Find it in the SHOP (BOUGHT tab)." \
			% str(Skins.find(skin_id)["name"]).to_upper()
		_code_message.add_theme_color_override("font_color", Config.COLOR_GOLD)
		Sfx.play("win")
		return
	var gems := Game.try_gem_code(code)
	if gems > 0:
		_code_message.text = "+%s GEMS!\nSpend them in the SHOP." % Skins.format_gems(gems)
		_code_message.add_theme_color_override("font_color", Config.COLOR_GEM)
		Sfx.play("win")
	elif gems == 0:
		_code_message.text = "You already got the gems from that code."
		_code_message.add_theme_color_override("font_color", Config.COLOR_MUTED)
		Sfx.play("click", 0.6)
	elif Game.try_code(code):
		_code_message.text = "ALL LEVELS UNLOCKED!\nCode score on every level: %s\n(Switch REAL / CODE scores on the level menu.)" \
			% Game.format_time(Game.code_time(code))
		_code_message.add_theme_color_override("font_color", Config.COLOR_GOLD)
		_play_button.text = _play_text()
		Sfx.play("win")
	else:
		_code_message.text = "Hmm, that's not a code."
		_code_message.add_theme_color_override("font_color", Config.COLOR_ACCENT)
		Sfx.play("click", 0.6)
		_code_edit.select_all()
		_code_edit.grab_focus()


func _show_help(show: bool) -> void:
	_help_layer.visible = show
	if show:
		(_help_layer.find_children("*", "Button", true, false)[0] as Button).grab_focus()
	else:
		_play_button.grab_focus()


func _spacer(h: float) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(0, h)
	return c


func _centered(c: Control) -> CenterContainer:
	var cc := CenterContainer.new()
	cc.add_child(c)
	return cc
