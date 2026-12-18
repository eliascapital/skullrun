extends CanvasLayer
## In-game overlay: gem counter, timer, deaths, banners, the pause menu
## and the level-complete screen.

signal restart_requested
signal next_requested
signal menu_requested
signal move_controls_requested
signal friend_requested  # co-op: GO TO A FRIEND in the pause menu

const UI = preload("res://scripts/ui/ui.gd")
const SkullArt = preload("res://scripts/skull_art.gd")
const Skins = preload("res://scripts/skins.gd")
const Abilities = preload("res://scripts/abilities.gd")

var _level_label: Label
var _gems_label: Label
var _time_label: Label
var _deaths_label: Label
var _banner: Label
var _banner_tween: Tween
var _pause_layer: Control
var _pause_first: Button
var _exit_button: Button
var _exit_layer: Control
var _exit_first: Button
var _moving_controls := false
var _complete_layer: Control
var _complete_box: VBoxContainer
var _is_complete := false
var _boss_box: VBoxContainer
var _boss_label: Label
var _boss_bar: Control
var _boss_hp := 0
var _boss_max := 1
## The skull (set by the level): a badge for each of its skin's abilities.
var power_player: Node:
	set(p):
		power_player = p
		if p != null and _ability_row != null:
			p.abilities_changed.connect(_build_ability_badges)
			_build_ability_badges()
var _ability_row: HBoxContainer
var _badges: Array = []  # [ability id, badge Control, Label]
var _stolen_label: Label
## THE HORDE (set by the level before the HUD is added): the top bar shows the
## wave, gems earned, lives and kills instead of gems, deaths and time.
var horde := false
## A level made in the level editor (set by the level): its buttons go back to the editor.
var custom := false
var daily := false  # DAILY CHALLENGE (scripts/daily.gd): its own ranks, and MAIN MENU goes to its screen
## A multiplayer race (scripts/race.gd): leaving goes back to the multiplayer menu.
var race := false
## Co-op (a kind of multiplayer game, scripts/race.gd): GO TO A FRIEND in the pause menu.
var coop := false
## SPEEDRUN (scripts/speedrun.gd draws the big timer, so the top bar's is hidden).
var speedrun := false
## What Speedrun.finish() returned, for the level-complete screen.
var speedrun_result: Dictionary = {}


func _ready() -> void:
	layer = 10
	process_mode = Node.PROCESS_MODE_ALWAYS
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	# --- top bar --------------------------------------------------------
	var bar := MarginContainer.new()
	bar.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	for side in ["left", "right", "top"]:
		bar.add_theme_constant_override("margin_" + side, 16)
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(bar)
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.add_child(row)
	# EXIT: back to the main menu (after asking first)
	_exit_button = UI.make_button("EXIT", false, 0)
	_exit_button.custom_minimum_size = Vector2(62, 30)
	_exit_button.add_theme_font_size_override("font_size", 14)
	for state in ["normal", "hover", "pressed", "focus"]:
		var sb: StyleBoxFlat = _exit_button.get_theme_stylebox(state).duplicate()
		sb.content_margin_left = 8
		sb.content_margin_right = 8
		sb.content_margin_top = 2
		sb.content_margin_bottom = 2
		_exit_button.add_theme_stylebox_override(state, sb)
	_exit_button.focus_mode = Control.FOCUS_NONE  # so SPACE (jump) never presses it
	_exit_button.pressed.connect(show_exit_confirm.bind(true))
	row.add_child(_exit_button)
	row.add_child(_gap(10))
	_level_label = _stat_label(Config.COLOR_BONE)
	row.add_child(_level_label)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(spacer)
	# the skin's abilities: charged (with their key), or the seconds until they are
	_ability_row = HBoxContainer.new()
	_ability_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(_ability_row)
	row.add_child(_icon("gem"))
	_gems_label = _stat_label(Config.COLOR_GEM)
	row.add_child(_gems_label)
	row.add_child(_gap(22))
	row.add_child(_icon("heart" if horde else "skull"))
	_deaths_label = _stat_label(Config.COLOR_ACCENT)
	row.add_child(_deaths_label)
	row.add_child(_gap(22))
	_time_label = _stat_label(Config.COLOR_BONE)
	_time_label.custom_minimum_size.x = 64
	_time_label.visible = not speedrun
	row.add_child(_time_label)

	# --- banner (level name / new ability) -----------------------------
	_banner = UI.make_label("", 26, Config.COLOR_BONE)
	_banner.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_banner.offset_top = 70
	_banner.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_banner.add_theme_color_override("font_outline_color", Config.COLOR_BG)
	_banner.add_theme_constant_override("outline_size", 8)
	_banner.modulate.a = 0.0
	root.add_child(_banner)

	_build_boss_bar(root)
	_build_pause(root)
	_build_exit_confirm(root)
	_build_complete(root)


func _build_ability_badges() -> void:
	for c in _ability_row.get_children():
		c.queue_free()
	_badges.clear()
	_stolen_label = null
	if power_player == null:
		return
	for id in power_player.abilities:
		var badge := Control.new()
		badge.custom_minimum_size = Vector2(28, 28)
		badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		badge.draw.connect(_draw_badge.bind(badge, id))
		_ability_row.add_child(badge)
		var label := _stat_label(Config.COLOR_GOLD)
		_ability_row.add_child(label)
		_badges.append([id, badge, label])
	if "eat" in power_player.abilities and power_player.stolen != "":
		_stolen_label = _stat_label(Color("ffc83a"))
		_stolen_label.text = str(Abilities.STOLEN[power_player.stolen]["name"]).to_upper() + "  "
		_ability_row.add_child(_stolen_label)


func _process(_delta: float) -> void:
	if power_player == null or not is_instance_valid(power_player):
		return
	for b in _badges:
		var id: String = b[0]
		var label: Label = b[2]
		var wait: float = power_player.ability_seconds(id)
		if wait > 0.0:
			label.text = "%d  " % ceili(wait)
			label.add_theme_color_override("font_color",
				Config.COLOR_GOLD if power_player.active.has(id) else Config.COLOR_MUTED)
		else:
			var slot: int = power_player.slots.get(id, -1)
			label.text = (Abilities.KEY_NAMES[slot] if slot >= 0 else power_player.ability_hint(id)) + "  "
			label.add_theme_color_override("font_color", Config.COLOR_GOLD)
		(b[1] as Control).queue_redraw()


func _draw_badge(badge: Control, id: String) -> void:
	if power_player == null or not is_instance_valid(power_player):
		return
	var c := badge.size * 0.5
	var wait: float = power_player.ability_wait(id)
	var ready := wait <= 0.0
	badge.draw_circle(c, 13.0, Color(0, 0, 0, 0.45))
	if ready:
		badge.draw_circle(c, 13.0, Color(Config.COLOR_GOLD, 0.18 + 0.1 * sin(Time.get_ticks_msec() * 0.006)))
	Abilities.draw_icon(badge, c, 1.0, id, 1.0 if ready else 0.45)
	if power_player.active.has(id):
		badge.draw_arc(c, 13.0, 0.0, TAU, 32, Color("ffffff"), 2.5, true)
	elif not ready:
		badge.draw_arc(c, 13.0, -PI * 0.5, -PI * 0.5 + TAU * (1.0 - wait), 32, Config.COLOR_GOLD, 2.5, true)
	else:
		badge.draw_arc(c, 13.0, 0.0, TAU, 32, Config.COLOR_GOLD, 2.0, true)


func set_level_name(text: String) -> void:
	_level_label.text = text


func update_stats(gems: int, total_gems: int, time: float, deaths: int) -> void:
	_gems_label.text = "%d/%d" % [gems, total_gems]
	_deaths_label.text = str(deaths)
	_time_label.text = Game.format_time(time)


## THE HORDE's top bar.
func update_horde(wave: int, kills: int, gems_earned: int, lives: int) -> void:
	_level_label.text = "THE HORDE  •  WAVE %d" % maxi(wave, 1)
	_gems_label.text = "+%d" % gems_earned  # from the waves cleared so far
	_deaths_label.text = str(maxi(lives, 0))
	_time_label.text = "%d KILL%s" % [kills, "" if kills == 1 else "S"]


func show_banner(text: String, duration: float = 3.0, size: int = 26) -> void:
	_banner.text = text
	_banner.add_theme_font_size_override("font_size", size)
	# below the boss's health bar while it's showing
	_banner.offset_top = 112 if _boss_box.visible else 70
	if _banner_tween:
		_banner_tween.kill()
	_banner_tween = create_tween()
	_banner_tween.tween_property(_banner, "modulate:a", 1.0, 0.3)
	_banner_tween.tween_interval(duration)
	_banner_tween.tween_property(_banner, "modulate:a", 0.0, 0.6)


# ---------------------------------------------------------------------
#  Boss health bar
# ---------------------------------------------------------------------
func show_boss_bar(boss_name: String, max_hp: int) -> void:
	_boss_label.text = boss_name
	_boss_max = max_hp
	_boss_hp = max_hp
	_boss_bar.queue_redraw()
	_boss_box.visible = true
	_boss_box.modulate.a = 0.0
	create_tween().tween_property(_boss_box, "modulate:a", 1.0, 0.5)


func set_boss_name(boss_name: String) -> void:
	_boss_label.text = boss_name


## The name on the boss bar (the Music autoload picks the boss's track by it).
func boss_bar_name() -> String:
	return _boss_label.text


func set_boss_hp(hp: int) -> void:
	_boss_hp = hp
	_boss_bar.queue_redraw()


## True while a boss fight is on (its bar is showing).
func boss_bar_shown() -> bool:
	return _boss_box.visible


func hide_boss_bar() -> void:
	_boss_box.visible = false


func _build_boss_bar(root: Control) -> void:
	_boss_box = VBoxContainer.new()
	_boss_box.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_boss_box.offset_top = 44
	_boss_box.offset_bottom = 96
	_boss_box.offset_left = -200
	_boss_box.offset_right = 200
	_boss_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_boss_box.visible = false
	root.add_child(_boss_box)
	_boss_label = UI.make_title("", 26)
	_boss_label.add_theme_constant_override("shadow_offset_y", 3)
	_boss_box.add_child(_boss_label)
	_boss_bar = Control.new()
	_boss_bar.custom_minimum_size = Vector2(400, 16)
	_boss_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_boss_bar.draw.connect(func():
		var w := _boss_bar.size.x
		_boss_bar.draw_rect(Rect2(0, 0, w, 16), Color(0, 0, 0, 0.6))
		var seg := (w - 4.0) / _boss_max
		for i in _boss_hp:
			_boss_bar.draw_rect(Rect2(2 + i * seg + 1, 2, seg - 2, 12), Config.COLOR_ACCENT)
			_boss_bar.draw_rect(Rect2(2 + i * seg + 1, 2, seg - 2, 4), Config.COLOR_ACCENT.lightened(0.3))
		_boss_bar.draw_rect(Rect2(0, 0, w, 16), Config.COLOR_BONE, false, 2.0)
	)
	_boss_box.add_child(_boss_bar)


# ---------------------------------------------------------------------
#  Pause menu
# ---------------------------------------------------------------------
func _unhandled_input(event: InputEvent) -> void:
	if _is_complete or _moving_controls:
		return
	if _exit_layer.visible:
		if event.is_action_pressed("pause") or event.is_action_pressed("ui_cancel"):
			show_exit_confirm(false)
			get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("pause"):
		set_paused(not get_tree().paused)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("restart") and not get_tree().paused:
		restart_requested.emit()
		get_viewport().set_input_as_handled()


func set_paused(paused: bool) -> void:
	get_tree().paused = paused
	_pause_layer.visible = paused
	if paused:
		_pause_first.grab_focus()


func _build_pause(root: Control) -> void:
	_pause_layer = _dim_layer(root)
	var panel := UI.make_panel(360)
	_pause_layer.get_child(0).add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	panel.add_child(box)
	box.add_child(UI.make_title("PAUSED", 54))
	_pause_first = UI.make_button("RESUME", true)
	_pause_first.pressed.connect(set_paused.bind(false))
	box.add_child(_pause_first)
	var restart := UI.make_button("START AGAIN" if horde or Game.mode == "rush" else "RESTART LEVEL")
	restart.pressed.connect(func(): restart_requested.emit())
	box.add_child(restart)
	if coop:
		var friend := UI.make_button("GO TO A FRIEND")
		friend.pressed.connect(func(): friend_requested.emit())
		box.add_child(friend)
	var menu := UI.make_button(_custom_word() if custom else _leave_word() if race else "LEADERBOARD" if daily else "MAIN MENU")
	menu.pressed.connect(func(): menu_requested.emit())
	box.add_child(menu)
	var music := UI.make_button(_music_word())
	music.pressed.connect(func():
		Game.music_on = not Game.music_on
		Game.save_progress()
		music.text = _music_word())
	box.add_child(music)
	if DisplayServer.is_touchscreen_available():
		var move := UI.make_button("MOVE TOUCH BUTTONS")
		move.pressed.connect(_move_controls)
		box.add_child(move)


func _custom_word() -> String:
	return "BACK TO LEVEL SHARE" if Game.shared_play else "BACK TO EDITOR"


func _music_word() -> String:
	return "MUSIC: ON" if Game.music_on else "MUSIC: OFF"


## Hides the pause menu (the game stays paused) while the touch buttons are moved.
func _move_controls() -> void:
	_moving_controls = true
	_pause_layer.visible = false
	move_controls_requested.emit()


## The touch buttons are where the player wants them: back to the pause menu.
func controls_moved() -> void:
	_moving_controls = false
	set_paused(true)


# ---------------------------------------------------------------------
#  Exit to the main menu
# ---------------------------------------------------------------------
func _leave_word() -> String:
	return "LEAVE GAME" if coop else "LEAVE RACE"


func show_exit_confirm(show: bool) -> void:
	if _is_complete:
		return
	_exit_layer.visible = show
	_pause_layer.visible = false
	get_tree().paused = show
	if show:
		_exit_first.grab_focus()


## True if a screen point is on the EXIT button (the touch controls leave it alone).
func covers_point(p: Vector2) -> bool:
	return _exit_button.is_visible_in_tree() and _exit_button.get_global_rect().grow(6.0).has_point(p)


func _build_exit_confirm(root: Control) -> void:
	_exit_layer = _dim_layer(root)
	var panel := UI.make_panel(360)
	_exit_layer.get_child(0).add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	panel.add_child(box)
	box.add_child(UI.make_title("LEAVE?" if horde else _leave_word() + "?" if race else "LEAVE LEVEL?", 46))
	var why := "You'll go back to the main menu\nand lose your progress in this level."
	if horde:
		why = "You'll go back to the main menu.\nYour gems are already in the bag!"
	elif Game.mode == "rush":
		why = "You'll go back to the main menu\nand your boss rush will end."
	elif custom:
		why = "You'll go back to LEVEL SHARE." if Game.shared_play else "You'll go back to the level editor."
	elif daily:
		why = "You'll go back to the DAILY CHALLENGE\nand lose this run."
	elif coop:
		why = "You'll leave the game\nand your team will play on without you."
	elif race:
		why = "You'll leave the game\nand the others will race on without you."
	box.add_child(UI.make_label(why, 16, Config.COLOR_MUTED))
	_exit_first = UI.make_button("KEEP PLAYING", true)
	_exit_first.pressed.connect(show_exit_confirm.bind(false))
	box.add_child(_exit_first)
	var leave := UI.make_button(_custom_word() if custom else _leave_word() if race else "LEADERBOARD" if daily else "MAIN MENU")
	leave.pressed.connect(func(): menu_requested.emit())
	box.add_child(leave)


# ---------------------------------------------------------------------
#  Level complete
# ---------------------------------------------------------------------
func show_complete(time: float, gems: int, total_gems: int, deaths: int, new_best: bool, is_last: bool) -> void:
	_is_complete = true
	_exit_button.visible = false  # the level-complete screen has its own MAIN MENU
	for c in _complete_box.get_children():
		c.queue_free()
	_complete_box.add_child(UI.make_title("LEVEL CLEAR!", 56))
	var stats := GridContainer.new()
	stats.columns = 2
	stats.add_theme_constant_override("h_separation", 30)
	stats.add_theme_constant_override("v_separation", 4)
	var time_text := Game.format_time(time) + ("   NEW BEST!" if new_best else "")
	if speedrun:
		time_text = Game.format_split(time)
		if speedrun_result.get("best", false) and float(speedrun_result.get("old", -1.0)) >= 0.0:
			time_text += "   NEW BEST!"
		elif float(speedrun_result.get("old", -1.0)) >= 0.0:
			time_text += "   (best %s)" % Game.format_split(float(speedrun_result["old"]))
	var gem_text := "%d / %d" % [gems, total_gems] + ("   ALL FOUND!" if gems == total_gems and total_gems > 0 else "")
	var bag_text := "+%d   (%s in the bag)" % [Game.gems_added, Game.gem_text().to_lower()]
	if daily and Game.gems_added == 0:
		bag_text = "today's gems are in the bag!"
	var rows := [["Time", time_text], ["Soul gems", gem_text], ["Gem bag", bag_text], ["Deaths", str(deaths)]]
	if custom:
		rows.remove_at(2)  # gems in your own levels don't go in the bag
	else:
		# BATTLE PASS stars (each level gives them twice a day)
		var bp := Game.BattlePass
		var star_text := "+%d   (tier %d of %d)" % [Game.stars_added, bp.tiers_reached(Game.bp_stars), bp.tier_count()]
		if Game.stars_added == 0:
			star_text = "full pass!" if Game.bp_stars >= bp.max_stars() else "today's stars are in!" if daily \
				else "none (try another level today)"
		rows.insert(3, ["Pass stars", star_text])
	for pair in rows:
		stats.add_child(UI.make_label(pair[0], 18, Config.COLOR_MUTED, HORIZONTAL_ALIGNMENT_RIGHT))
		stats.add_child(UI.make_label(pair[1], 18, Config.COLOR_BONE, HORIZONTAL_ALIGNMENT_LEFT))
	# (your own levels have no S time, so no rank)
	var rank := "" if custom else Daily.rank_for(time) if daily else Game.rank_for(Game.current_level, time)
	if rank != "":
		_add_rank_row(stats, rank, time)
	if speedrun and not speedrun_result.is_empty() and Game.s_time(Game.current_level) > 0.0:
		_add_medal_row(stats, time)
	var center := CenterContainer.new()
	center.add_child(stats)
	_complete_box.add_child(center)
	if daily:
		var place := Daily.my_place()
		var where := "You're #%d today!" % place if place > 0 else "Your time is on today's board!"
		_complete_box.add_child(UI.make_label(where if Chat.online() else "Go online to join the board!", 16, Config.COLOR_GOLD))
	elif is_last and not custom:
		var more := UI.make_label("That's every level for now —\nmore are coming soon!", 16, Config.COLOR_GOLD)
		_complete_box.add_child(more)
	var spacer := Control.new()
	spacer.custom_minimum_size.y = 6
	_complete_box.add_child(spacer)
	var first: Button
	if not is_last:
		first = UI.make_button("NEXT LEVEL", true)
		first.pressed.connect(func(): next_requested.emit())
		_complete_box.add_child(first)
	var retry := UI.make_button("PLAY AGAIN", is_last and not custom and not daily)
	retry.pressed.connect(func(): restart_requested.emit())
	if daily:
		first = UI.make_button("LEADERBOARD", true)
		first.pressed.connect(func(): menu_requested.emit())
		_complete_box.add_child(first)
	if custom:
		first = UI.make_button(_custom_word(), true)
		first.pressed.connect(func(): menu_requested.emit())
		_complete_box.add_child(first)
	var code := Game.custom_path.get_file().get_basename()
	if custom and Game.shared_play and Share.played.has(code):
		# LEVEL SHARE: like the level you just played (the owner sees the likes)
		var like := UI.make_button("", false)
		var show_like := func(): like.text = "YOU LIKE IT!" if Share.played[code]["liked"] else "LIKE THIS LEVEL"
		show_like.call()
		like.pressed.connect(func():
			Share.like(code, not Share.played[code]["liked"])
			show_like.call())
		_complete_box.add_child(like)
	_complete_box.add_child(retry)
	var menu := UI.make_button("MAIN MENU")
	menu.visible = not custom
	menu.pressed.connect(func(): Game.goto_title() if daily else menu_requested.emit())
	_complete_box.add_child(menu)
	if first == null:
		first = retry
	_complete_layer.visible = true
	_complete_layer.modulate.a = 0.0
	create_tween().tween_property(_complete_layer, "modulate:a", 1.0, 0.4)
	first.grab_focus()


## The rank row of the level-complete screen: a big letter that pops in, and
## the time to beat for the next rank up.
func _add_rank_row(stats: GridContainer, rank: String, time: float) -> void:
	stats.add_child(UI.make_label("Rank", 18, Config.COLOR_MUTED, HORIZONTAL_ALIGNMENT_RIGHT))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	# (in a plain Control, so the row doesn't undo the letter's pop)
	var letter := UI.make_label(rank, 34, Game.rank_color(rank))
	var holder := Control.new()
	holder.custom_minimum_size = Vector2(28, 30)
	letter.position = Vector2(0, -10)
	letter.size = Vector2(28, 46)
	letter.pivot_offset = letter.size / 2.0
	holder.add_child(letter)
	row.add_child(holder)
	var words := VBoxContainer.new()
	words.add_theme_constant_override("separation", 0)
	if Game.rank_gems_added > 0:  # (an F gives none; nor does a DAILY CHALLENGE played again)
		words.add_child(UI.make_label("+%d gems!" % Game.rank_gems_added, 16, Config.COLOR_GOLD, HORIZONTAL_ALIGNMENT_LEFT))
	var goal := Daily.next_rank_time(time) if daily else Game.next_rank_time(Game.current_level, time)
	var why := "the best there is!" if rank == "S" else ""
	if goal > 0.0:
		var next: String = Game.RANKS[maxi(0, "SABCDF".find(rank) - 1)][0]
		why = "beat %s for %s (+%d)" % [Game.format_time(goal), next, Game.rank_gems(next)]
	words.add_child(UI.make_label(why, 14, Config.COLOR_MUTED, HORIZONTAL_ALIGNMENT_LEFT))
	row.add_child(words)
	stats.add_child(row)
	letter.scale = Vector2(2.6, 2.6)
	letter.modulate.a = 0.0
	var tw := create_tween().set_parallel()
	tw.tween_property(letter, "scale", Vector2.ONE, 0.45).set_delay(0.5) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(letter, "modulate:a", 1.0, 0.2).set_delay(0.5)
	tw.tween_callback(Sfx.play.bind("gem", 0.8 if rank == "S" else 0.6)).set_delay(0.5)


## SPEEDRUN: the medal this run got (or the best one you have), the gems for
## a new medal, and the time to beat for the next one.
func _add_medal_row(stats: GridContainer, time: float) -> void:
	stats.add_child(UI.make_label("Medal", 18, Config.COLOR_MUTED, HORIZONTAL_ALIGNMENT_RIGHT))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	var m: int = speedrun_result.get("run_medal", 0)
	var pic := Control.new()
	pic.custom_minimum_size = Vector2(30, 34)
	pic.draw.connect(func(): draw_medal(pic, Vector2(15, 17), 13.0, m))
	row.add_child(pic)
	var words := VBoxContainer.new()
	words.add_theme_constant_override("separation", 0)
	var name_text: String = Game.MEDALS[m - 1][0] + "!" if m > 0 else "no medal yet"
	var name_color: Color = Game.MEDALS[m - 1][2] if m > 0 else Config.COLOR_MUTED
	var gems: int = speedrun_result.get("gems", 0)
	if gems > 0:
		name_text += "   +%d gems!" % gems
	words.add_child(UI.make_label(name_text, 16, name_color, HORIZONTAL_ALIGNMENT_LEFT))
	var goal := Game.next_medal_time(Game.current_level, time)
	var why := "the fastest medal there is!"
	if goal > 0.0:
		why = "beat %s for %s" % [Game.format_split(goal), (Game.MEDALS[m][0] as String).to_lower()]
	words.add_child(UI.make_label(why, 14, Config.COLOR_MUTED, HORIZONTAL_ALIGNMENT_LEFT))
	row.add_child(words)
	stats.add_child(row)
	if m > 0:
		pic.pivot_offset = pic.custom_minimum_size / 2.0
		pic.scale = Vector2(2.4, 2.4)
		pic.modulate.a = 0.0
		var tw := create_tween().set_parallel()
		tw.tween_property(pic, "scale", Vector2.ONE, 0.45).set_delay(0.9) \
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_property(pic, "modulate:a", 1.0, 0.2).set_delay(0.9)
		tw.tween_callback(Sfx.play.bind("gem", 0.7 + 0.1 * m)).set_delay(0.9)


## A medal (1 bronze, 2 silver, 3 gold, 4 skull; 0 = an empty slot) on a ribbon.
static func draw_medal(ci: CanvasItem, c: Vector2, r: float, m: int) -> void:
	if m <= 0:
		ci.draw_arc(c + Vector2(0, r * 0.15), r * 0.75, 0.0, TAU, 20, Color(1, 1, 1, 0.25), 2.0)
		return
	var col: Color = Game.MEDALS[m - 1][2]
	var ribbon := Config.COLOR_ACCENT if m < 4 else Config.COLOR_PURPLE
	ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-r * 0.7, -r), c + Vector2(-r * 0.25, -r),
		c + Vector2(r * 0.05, -r * 0.1), c + Vector2(-r * 0.35, -r * 0.1)]), ribbon)
	ci.draw_colored_polygon(PackedVector2Array([c + Vector2(r * 0.7, -r), c + Vector2(r * 0.25, -r),
		c + Vector2(-r * 0.05, -r * 0.1), c + Vector2(r * 0.35, -r * 0.1)]), ribbon.darkened(0.25))
	var mc := c + Vector2(0, r * 0.3)
	ci.draw_circle(mc, r * 0.72, col.darkened(0.35))
	ci.draw_circle(mc, r * 0.6, col)
	if m == 4:
		SkullArt.draw_skull(ci, mc + Vector2(0, -r * 0.04), r * 0.36, Config.COLOR_BG, col)
	else:
		# a star
		var pts := PackedVector2Array()
		for i in 10:
			var a := -PI / 2.0 + i * PI / 5.0
			pts.append(mc + Vector2(cos(a), sin(a)) * (r * 0.4 if i % 2 == 0 else r * 0.17))
		ci.draw_colored_polygon(pts, col.lightened(0.45))
	ci.draw_arc(mc + Vector2(-r * 0.2, -r * 0.2), r * 0.3, PI, PI * 1.5, 6, Color(1, 1, 1, 0.5), 1.5)


## THE HORDE is over: out of lives.
func show_horde_over(kills: int, gems_earned: int, wave: int, best: int, new_best: bool) -> void:
	_is_complete = true
	_exit_button.visible = false
	for c in _complete_box.get_children():
		c.queue_free()
	_complete_box.add_child(UI.make_title("THE HORDE GOT YOU!", 48))
	var stats := GridContainer.new()
	stats.columns = 2
	stats.add_theme_constant_override("h_separation", 30)
	stats.add_theme_constant_override("v_separation", 4)
	var kill_text := str(kills) + ("   NEW BEST!" if new_best and kills > 0 else "")
	var bag_text := "+%d   (%s in the bag)" % [gems_earned, Game.gem_text().to_lower()]
	for pair in [["Kills", kill_text], ["Wave", str(wave)], ["Gems", bag_text], ["Best", "%d kills" % best]]:
		stats.add_child(UI.make_label(pair[0], 18, Config.COLOR_MUTED, HORIZONTAL_ALIGNMENT_RIGHT))
		stats.add_child(UI.make_label(pair[1], 18, Config.COLOR_BONE, HORIZONTAL_ALIGNMENT_LEFT))
	var center := CenterContainer.new()
	center.add_child(stats)
	_complete_box.add_child(center)
	var spacer := Control.new()
	spacer.custom_minimum_size.y = 6
	_complete_box.add_child(spacer)
	var again := UI.make_button("PLAY AGAIN", true)
	again.pressed.connect(func(): restart_requested.emit())
	_complete_box.add_child(again)
	var menu := UI.make_button("MAIN MENU")
	menu.pressed.connect(func(): menu_requested.emit())
	_complete_box.add_child(menu)
	_complete_layer.visible = true
	_complete_layer.modulate.a = 0.0
	create_tween().tween_property(_complete_layer, "modulate:a", 1.0, 0.4)
	again.grab_focus()


## IRON HEART (scripts/iron_heart.gd): the skull died, so the rush is over.
func show_iron_over(beaten: int, total: int, time: float, boss: String) -> void:
	var rows := [["Bosses beaten", "%d of %d" % [beaten, total]], ["Beaten by", boss],
		["Time", Game.format_time(time)]]
	_iron_panel("YOUR IRON HEART BROKE!", "One life only! Start the rush again.", rows, "TRY AGAIN")


## IRON HEART: every boss beaten!
func show_iron_done(time: float, total: int, best: float, new_best: bool, gems_won: int) -> void:
	var rows := [["Time", Game.format_time(time) + ("   NEW BEST!" if new_best else "")],
		["Best", Game.format_time(best)], ["Bosses", str(total)],
		["Gems", "+%d   (%s in the bag)" % [gems_won, Game.gem_text().to_lower()]]]
	_iron_panel("IRON HEART!", "You beat every boss without dying!", rows, "RUSH AGAIN")


func _iron_panel(title: String, text: String, rows: Array, again_text: String) -> void:
	_is_complete = true
	_exit_button.visible = false
	for c in _complete_box.get_children():
		c.queue_free()
	_complete_box.add_child(UI.make_title(title, 44))
	_complete_box.add_child(UI.make_label(text, 16, Config.COLOR_MUTED))
	var stats := GridContainer.new()
	stats.columns = 2
	stats.add_theme_constant_override("h_separation", 30)
	stats.add_theme_constant_override("v_separation", 4)
	for pair in rows:
		stats.add_child(UI.make_label(pair[0], 18, Config.COLOR_MUTED, HORIZONTAL_ALIGNMENT_RIGHT))
		stats.add_child(UI.make_label(pair[1], 18, Config.COLOR_BONE, HORIZONTAL_ALIGNMENT_LEFT))
	var center := CenterContainer.new()
	center.add_child(stats)
	_complete_box.add_child(center)
	var again := UI.make_button(again_text, true)
	again.pressed.connect(func(): restart_requested.emit())
	_complete_box.add_child(again)
	var menu := UI.make_button("MAIN MENU")
	menu.pressed.connect(func(): menu_requested.emit())
	_complete_box.add_child(menu)
	_complete_layer.visible = true
	_complete_layer.modulate.a = 0.0
	create_tween().tween_property(_complete_layer, "modulate:a", 1.0, 0.4)
	again.grab_focus()


func _build_complete(root: Control) -> void:
	_complete_layer = _dim_layer(root)
	var panel := UI.make_panel(420)
	_complete_layer.get_child(0).add_child(panel)
	_complete_box = VBoxContainer.new()
	_complete_box.add_theme_constant_override("separation", 10)
	panel.add_child(_complete_box)


# ---------------------------------------------------------------------
func _dim_layer(root: Control) -> ColorRect:
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.6)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.visible = false
	root.add_child(dim)
	dim.add_child(UI.make_center())
	return dim


func _stat_label(color: Color) -> Label:
	var l := UI.make_label("", 18, color, HORIZONTAL_ALIGNMENT_LEFT)
	l.add_theme_color_override("font_outline_color", Config.COLOR_BG)
	l.add_theme_constant_override("outline_size", 6)
	return l


func _icon(kind: String) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(26, 24)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.draw.connect(func():
		var m := Vector2(11, 12)
		if kind == "gem":
			c.draw_colored_polygon(PackedVector2Array([m + Vector2(0, -9), m + Vector2(7, 0), m + Vector2(0, 9), m + Vector2(-7, 0)]), Config.COLOR_GEM)
		elif kind == "heart":
			c.draw_colored_polygon(PackedVector2Array([m + Vector2(0, 8), m + Vector2(-8, -1), m + Vector2(-8, -5),
				m + Vector2(-5, -8), m + Vector2(-2, -8), m + Vector2(0, -5), m + Vector2(2, -8), m + Vector2(5, -8),
				m + Vector2(8, -5), m + Vector2(8, -1)]), Config.COLOR_ACCENT)
		else:
			SkullArt.draw_skull(c, m + Vector2(0, -1), 8.0, Config.COLOR_BONE, Config.COLOR_ACCENT)
	)
	return c


func _gap(w: float) -> Control:
	var c := Control.new()
	c.custom_minimum_size.x = w
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c
