extends Node2D
## A multiplayer race level (Game.mode == "race", see scripts/net.gd). The
## level adds this node: it sends where your skull is, draws the other skulls
## in the same level (with their names), lets you stomp them (land on one and
## it loses a life), keeps a scoreboard, and shows who won.
## Every player runs their own copy of the level (enemies aren't shared).

const Skins = preload("res://scripts/skins.gd")
const UI = preload("res://scripts/ui/ui.gd")
const FONT = preload("res://assets/fonts/rubik_medium.tres")

const SEND_EVERY := 6  # physics frames (10 times a second; the others smooth it out)
const LOST_AFTER := 2000  # ms without news: stop drawing that skull
const SMOOTH := 14.0
const STOMP_REACH := 22.0  # how far apart sideways skulls can be for a stomp
const STOMP_COOLDOWN := 0.6

var level: Node2D  # set by the level
var player: CharacterBody2D
var hud: CanvasLayer

var kills := 0
var _frame := 0
var _time := 0.0
var _shown := {}  # peer id -> where its skull is drawn (smoothed)
var _cooldown := {}  # peer id -> seconds until it can be stomped again
var _layer: CanvasLayer
var _board: Label
var _feed: Label
var _feed_lines: Array = []  # [text, seconds left]
var _over_layer: Control


func _ready() -> void:
	z_index = 20
	process_mode = Node.PROCESS_MODE_ALWAYS
	kills = int(Net.me().get("kills", 0))
	Net.stomped.connect(_on_stomped)
	Net.kill_feed.connect(_on_kill_feed)
	Net.race_over.connect(_on_race_over)
	Net.failed.connect(_on_failed)
	_build_ui()
	if Net.state == "over":
		_on_race_over(Net.winner)


func _physics_process(delta: float) -> void:
	if get_tree().paused:
		return
	_time += delta
	for id in _cooldown.keys():
		_cooldown[id] -= delta
		if _cooldown[id] <= 0.0:
			_cooldown.erase(id)
	_frame += 1
	if _frame % SEND_EVERY == 0:
		var flags := 0
		if player.dead:
			flags |= 1
		if player.is_safe() or player.is_warping() or player.is_invincible() or player.frozen:
			flags |= 2
		if player.is_slamming():
			flags |= 4
		Net.send_skull(player.global_position, player.velocity, player.facing, flags, kills)
	_check_stomps()


func _process(delta: float) -> void:
	var now := Time.get_ticks_msec()
	for id in _others():
		var p: Dictionary = Net.players[id]
		var age := clampf((now - int(p["seen"])) / 1000.0, 0.0, 0.25)
		var target: Vector2 = p["pos"] + (p["vel"] as Vector2) * age
		if not _shown.has(id) or _shown[id].distance_to(target) > 400.0:
			_shown[id] = target  # first sight, a respawn or a warp: jump there
		else:
			_shown[id] = (_shown[id] as Vector2).lerp(target, 1.0 - exp(-SMOOTH * delta))
	for i in range(_feed_lines.size() - 1, -1, -1):
		_feed_lines[i][1] -= delta
		if _feed_lines[i][1] <= 0.0:
			_feed_lines.remove_at(i)
	_update_board()
	queue_redraw()


## The other players in this race level that we've heard from lately.
func _others() -> Array:
	var out := []
	var now := Time.get_ticks_msec()
	for id in Net.players:
		var p: Dictionary = Net.players[id]
		if id == Net.my_id() or not p.has("pos") or int(p.get("stage", -1)) != Net.stage:
			continue
		if now - int(p["seen"]) > LOST_AFTER:
			continue
		out.append(id)
	return out


# ---------------------------------------------------------------------
#  Stomping
# ---------------------------------------------------------------------
func _check_stomps() -> void:
	if player.dead or player.frozen or player.is_warping() or player.gravity_dir < 0.0:
		return
	for id in _others():
		var p: Dictionary = Net.players[id]
		if int(p.get("flags", 0)) & 3 or _cooldown.has(id) or not _shown.has(id):
			continue
		var them: Vector2 = _shown[id]
		var d := them - player.global_position
		# you're above them, falling, and close enough sideways
		if absf(d.x) < STOMP_REACH and d.y > 6.0 and d.y < 34.0 and player.is_falling_onto(them.y - 6.0):
			_cooldown[id] = STOMP_COOLDOWN
			player.bounce()
			Sfx.play("stomp")
			Net.stomp(id)


func _on_stomped(by: int) -> void:
	if player.dead or player.frozen or player.is_safe() or player.is_warping():
		return
	player.die()
	if player.dead:
		Net.report_kill(by)
		hud.show_banner("%s STOMPED YOU!" % Net.player_name(by).to_upper(), 1.6, 26)


func _on_kill_feed(killer: int, victim: int) -> void:
	if killer == Net.my_id():
		kills += 1
		Net.me()["kills"] = kills
		hud.show_banner("YOU STOMPED %s!" % Net.player_name(victim).to_upper(), 1.4, 26)
		Sfx.play("win", 1.4)
	var who := "You" if killer == Net.my_id() else Net.player_name(killer)
	var whom := "you" if victim == Net.my_id() else Net.player_name(victim)
	_feed_lines.append(["%s stomped %s" % [who, whom], 4.0])
	if _feed_lines.size() > 4:
		_feed_lines.pop_front()


# ---------------------------------------------------------------------
#  Drawing the other skulls
# ---------------------------------------------------------------------
func _draw() -> void:
	for id in _others():
		var p: Dictionary = Net.players[id]
		if int(p.get("flags", 0)) & 1 or not _shown.has(id):
			continue
		var at: Vector2 = _shown[id]
		# a skull that can't be stomped right now (just respawned) blinks
		var blink := int(p["flags"]) & 2 and sin(_time * 22.0) < 0.0
		if not blink:
			Skins.draw_skin(self, at + Vector2(0, 0.5), 12.5, Net.player_skin(id), _time,
				float(p.get("facing", 1.0)))
		var nick := Net.player_name(id)
		var w := FONT.get_string_size(nick, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
		var pos := at + Vector2(-w * 0.5, -26)
		draw_string_outline(FONT, pos, nick, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, 4, Config.COLOR_BG)
		draw_string(FONT, pos, nick, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Config.COLOR_GOLD)


# ---------------------------------------------------------------------
#  Scoreboard, kill feed and the end of the race
# ---------------------------------------------------------------------
func _build_ui() -> void:
	_layer = CanvasLayer.new()
	_layer.layer = 11
	_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_layer)
	_board = UI.make_label("", 14, Config.COLOR_BONE, HORIZONTAL_ALIGNMENT_LEFT)
	_board.position = Vector2(18, 56)
	_board.add_theme_color_override("font_outline_color", Config.COLOR_BG)
	_board.add_theme_constant_override("outline_size", 6)
	_board.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layer.add_child(_board)
	_feed = UI.make_label("", 14, Config.COLOR_MUTED, HORIZONTAL_ALIGNMENT_RIGHT)
	_feed.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	_feed.offset_left = -360
	_feed.offset_right = -18
	_feed.offset_top = 56
	_feed.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_feed.add_theme_color_override("font_outline_color", Config.COLOR_BG)
	_feed.add_theme_constant_override("outline_size", 6)
	_feed.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layer.add_child(_feed)


## Everyone, furthest along first: "1. NAME  level 2/5  stomps 3".
func _standings() -> Array:
	var ids := Net.players.keys()
	ids.sort_custom(func(a, b):
		var pa: Dictionary = Net.players[a]
		var pb: Dictionary = Net.players[b]
		if a == Net.winner or b == Net.winner:
			return a == Net.winner
		if int(pa.get("stage", 0)) != int(pb.get("stage", 0)):
			return int(pa.get("stage", 0)) > int(pb.get("stage", 0))
		return int(pa.get("kills", 0)) > int(pb.get("kills", 0)))
	return ids


func _update_board() -> void:
	var lines := []
	var total := Net.levels.size()
	for id in _standings():
		var p: Dictionary = Net.players[id]
		var you := "  (you)" if id == Net.my_id() else ""
		lines.append("%s%s   level %d/%d   stomps %d" % [Net.player_name(id), you,
			mini(int(p.get("stage", 0)) + 1, total), total, int(p.get("kills", 0))])
	_board.text = "\n".join(lines)
	var feed := []
	for f in _feed_lines:
		feed.append(f[0])
	_feed.text = "\n".join(feed)


func _on_race_over(winner: int) -> void:
	if _over_layer:
		return
	hud.show_exit_confirm(false)  # closes the pause menu too and unpauses
	get_tree().paused = false
	player.frozen = true
	level.running = false
	var won := winner == Net.my_id()
	Sfx.play("win" if won else "death", 1.0 if won else 0.7)
	_over_layer = ColorRect.new()
	(_over_layer as ColorRect).color = Color(0, 0, 0, 0.7)
	_over_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_layer.add_child(_over_layer)
	var center := UI.make_center()
	_over_layer.add_child(center)
	var panel := UI.make_panel(460)
	center.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	panel.add_child(box)
	box.add_child(UI.make_title("YOU WIN!" if won else "%s WINS!" % Net.player_name(winner).to_upper(), 50))
	box.add_child(UI.make_label("Race time: %s" % Game.format_time(Net.race_time()), 16, Config.COLOR_MUTED))
	var place := 1
	var lines := []
	for id in _standings():
		var n := int(Net.players[id].get("kills", 0))
		lines.append("%d.  %s   (%d %s)" % [place, Net.player_name(id), n, "stomp" if n == 1 else "stomps"])
		place += 1
	box.add_child(UI.make_label("\n".join(lines), 18, Config.COLOR_BONE))
	if Net.is_host():
		var again := UI.make_button("BACK TO LOBBY", true)
		again.pressed.connect(Net.back_to_lobby)
		box.add_child(again)
		again.grab_focus()
	else:
		box.add_child(UI.make_label("Waiting for the host...", 15, Config.COLOR_MUTED))
	var leave := UI.make_button("LEAVE")
	leave.pressed.connect(Game.leave_level)
	box.add_child(leave)
	if not Net.is_host():
		leave.grab_focus()


func _on_failed(_reason: String) -> void:
	Game.goto_multiplayer()  # the menu shows what went wrong
