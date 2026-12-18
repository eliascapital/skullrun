extends Node2D
## A multiplayer race level (Game.mode == "race", see scripts/net.gd). The
## level adds this node: it sends where your skull is, draws the other skulls
## in the same level (with their names), lets you stomp them (land on one and
## it loses a life), keeps a scoreboard, and shows who won.
## Every player runs their own copy of the level (enemies aren't shared).
##
## CO-OP (Net.is_coop()): no stomping. Landing on a friend gives you a big
## boost. A skull that dies turns into a bubble you can steer (through walls,
## it's a ghost); a friend touching it brings you back right there. If nobody
## comes (BUBBLE_TIME) or the whole team is bubbles, you go back to your
## checkpoint. A boss beaten by anyone is beaten for everyone, and the next
## level starts once the whole team has reached the exit (you can still run
## about and help after you get there). GO TO A FRIEND in the pause menu warps
## you to a friend, so nobody gets stuck.

const Skins = preload("res://scripts/skins.gd")
const UI = preload("res://scripts/ui/ui.gd")
const FONT = preload("res://assets/fonts/rubik_medium.tres")

const SEND_EVERY := 6  # physics frames (10 times a second; the others smooth it out)
const LOST_AFTER := 2000  # ms without news: stop drawing that skull
const SMOOTH := 14.0
const STOMP_REACH := 22.0  # how far apart sideways skulls can be for a stomp
const STOMP_COOLDOWN := 0.6
const BOOST := -760.0  # co-op: landing on a friend (like bouncing off a troll, ≈5 tiles)
const BUBBLE_WAIT := 0.7  # co-op: the death puff, then the bubble
const BUBBLE_TIME := 15.0  # nobody came: back to the checkpoint
const BUBBLE_SPEED := 120.0
const BUBBLE_RADIUS := 19.0
const RESCUE_REACH := 34.0
const TEAM_DOWN_WAIT := 1.0  # every friend's a bubble too: back to the checkpoint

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
var _coop := false
var _bubble := -1.0  # co-op: seconds since you turned into a bubble (-1: you're not one)
var _team_down := 0.0
var _boss_by := 0  # co-op: a friend beat the boss (waits until nobody's talking)
var _layer_saved := -1  # the skull's collision layer, while a bubble has none


func _ready() -> void:
	z_index = 20
	process_mode = Node.PROCESS_MODE_ALWAYS
	kills = int(Net.me().get("kills", 0))
	_coop = Net.is_coop()
	if _coop:
		player.wait_rescue = true
		player.died.connect(_on_died)
		player.respawned.connect(_end_bubble)
		hud.friend_requested.connect(_go_to_friend)
		Net.team_boss_beaten.connect(func(by): _boss_by = by)
		Net.rescued_by.connect(_on_rescued)
		Net.rescue_feed.connect(_on_rescue_feed)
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
		if _bubble >= BUBBLE_WAIT:
			flags |= 8  # a bubble a friend can pop
		Net.send_skull(player.global_position, player.velocity, player.facing, flags, kills)
	if _coop:
		_coop_tick(delta)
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
		# (co-op: you can bounce off a friend who's just come back, too)
		if int(p.get("flags", 0)) & (1 if _coop else 3) or _cooldown.has(id) or not _shown.has(id):
			continue
		var them: Vector2 = _shown[id]
		var d := them - player.global_position
		# you're above them, falling, and close enough sideways
		if absf(d.x) < STOMP_REACH and d.y > 6.0 and d.y < 34.0 and player.is_falling_onto(them.y - 6.0):
			_cooldown[id] = STOMP_COOLDOWN
			if _coop:
				player.launch(BOOST * player.gravity_dir)
				Sfx.play("jump", 1.5)
				continue
			player.bounce()
			Sfx.play("stomp")
			Net.stomp(id)


func _on_stomped(by: int) -> void:
	if _coop or player.dead or player.frozen or player.is_safe() or player.is_warping():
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
	if _bubble >= BUBBLE_WAIT:
		# your own bubble (the skull itself draws nothing while it's dead)
		var at := player.global_position
		_draw_bubble(at, Game.current_skin(), player.facing)
		var left := ceili(BUBBLE_TIME - _bubble)
		var text := "HELP! %d" % left
		var w := FONT.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
		draw_string_outline(FONT, at + Vector2(-w * 0.5, -30), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, 4, Config.COLOR_BG)
		draw_string(FONT, at + Vector2(-w * 0.5, -30), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Config.COLOR_GOLD)
	for id in _others():
		var p: Dictionary = Net.players[id]
		if not _shown.has(id):
			continue
		var at: Vector2 = _shown[id]
		if int(p.get("flags", 0)) & 8:
			_draw_bubble(at, Net.player_skin(id), float(p.get("facing", 1.0)))
			_draw_name(at + Vector2(0, -8), Net.player_name(id) + "  needs help!")
			continue
		if int(p.get("flags", 0)) & 1:
			continue
		# a skull that can't be stomped right now (just respawned) blinks
		var blink := int(p["flags"]) & 2 and sin(_time * 22.0) < 0.0
		if not blink:
			Skins.draw_skin(self, at + Vector2(0, 0.5), 12.5, Net.player_skin(id), _time,
				float(p.get("facing", 1.0)))
		_draw_name(at, Net.player_name(id), Net.player_clan(id))


## A name over a skull, with its clan badge in front (a crown for last week's top clan).
func _draw_name(at: Vector2, nick: String, clan := {}) -> void:
	var w := FONT.get_string_size(nick, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
	var badge := 0.0 if clan.is_empty() else 16.0
	var pos := at + Vector2(-(w + badge) * 0.5 + badge, -26)
	if not clan.is_empty():
		Clans.draw_badge(self, pos + Vector2(-9, -5), 6.0, clan["c"], clan["i"], clan["crown"])
	draw_string_outline(FONT, pos, nick, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, 4, Config.COLOR_BG)
	draw_string(FONT, pos, nick, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Config.COLOR_GOLD)


## Co-op: a skull waiting in a bubble (small and see-through, with a shine).
func _draw_bubble(at: Vector2, skin: Dictionary, facing: float) -> void:
	var wob := Vector2(1.0 + 0.05 * sin(_time * 5.0), 1.0 + 0.05 * cos(_time * 5.0))
	draw_set_transform(at, 0.0, wob)
	draw_circle(Vector2.ZERO, BUBBLE_RADIUS, Color(0.55, 0.85, 1.0, 0.22))
	draw_set_transform(Vector2.ZERO)
	Skins.draw_skin(self, at + Vector2(0, 1), 10.0, skin, _time, facing)
	draw_set_transform(at, 0.0, wob)
	draw_arc(Vector2.ZERO, BUBBLE_RADIUS, 0.0, TAU, 32, Color(0.75, 0.95, 1.0, 0.9), 2.0)
	draw_arc(Vector2.ZERO, BUBBLE_RADIUS - 5.0, PI * 1.1, PI * 1.45, 8, Color(1, 1, 1, 0.8), 3.0)
	draw_set_transform(Vector2.ZERO)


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
	if _coop:
		_update_team_board()
		return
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


## Co-op: "TEAM  2/3 at the exit", then everyone and how they're doing.
func _update_team_board() -> void:
	var team := Net.team_at_exit()
	var lines := ["TEAM   %d / %d at the exit" % [team.x, team.y]]
	var ids := Net.players.keys()
	ids.sort()
	for id in ids:
		var you := "  (you)" if id == Net.my_id() else ""
		var how := "on the way"
		if Net.at_exit(id):
			how = "made it!"
		elif id == Net.my_id() and _bubble >= 0.0:
			how = "in a bubble"
		elif int(Net.players[id].get("flags", 0)) & 8 and id in _others():
			how = "in a bubble"
		lines.append("%s%s   %s" % [Net.player_name(id), you, how])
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
	var won := winner == Net.my_id() or _coop
	# for ACHIEVEMENTS
	Game.add_stat("races")
	if _coop:
		Game.add_stat("coop")
	elif won:
		Game.add_stat("race_wins")
	Game.save_progress()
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
	if _coop:
		box.add_child(UI.make_title("TEAM CLEAR!", 50))
		box.add_child(UI.make_label("You made it through %d %s together!" % [Net.levels.size(),
			"level" if Net.levels.size() == 1 else "levels"], 17, Config.COLOR_BONE))
		box.add_child(UI.make_label("Team time: %s" % Game.format_time(Net.race_time()), 16, Config.COLOR_MUTED))
		var names := []
		for id in Net.players:
			names.append(Net.player_name(id))
		box.add_child(UI.make_label("  •  ".join(names), 18, Config.COLOR_GOLD))
	else:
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


# ---------------------------------------------------------------------
#  Co-op: bubbles, rescues, the exit and the shared boss
# ---------------------------------------------------------------------
func _coop_tick(delta: float) -> void:
	# a friend beat the boss: it's beaten here too (once nobody's talking)
	if _boss_by != 0 and not level.cutscene and not player.frozen and not player.held:
		level.team_beat_boss(Net.player_name(_boss_by))
		_boss_by = 0
	if _bubble >= 0.0:
		_bubble_tick(delta)
		return
	if player.dead or player.frozen or player.is_warping():
		return
	# touch a friend's bubble to bring them back
	for id in _others():
		var p: Dictionary = Net.players[id]
		if not int(p.get("flags", 0)) & 8 or _cooldown.has(id) or not _shown.has(id):
			continue
		if player.global_position.distance_to(_shown[id]) < RESCUE_REACH:
			_cooldown[id] = 1.0
			Net.rescue(id, player.global_position)


func _on_died() -> void:
	if player.stay_dead:
		return
	_bubble = 0.0
	_team_down = 0.0


func _bubble_tick(delta: float) -> void:
	if not player.dead:
		_end_bubble()
		return
	_bubble += delta
	if _bubble < BUBBLE_WAIT:
		return
	if _bubble - delta < BUBBLE_WAIT:
		# a bubble floats through things: no gems, keys, portals or checkpoints
		_layer_saved = player.collision_layer
		player.collision_layer = 0
		Sfx.play("warp", 1.4)
		if _others().is_empty():
			hud.show_banner("Nobody's here to help!", 1.2, 24)
		else:
			hud.show_banner("YOU'RE IN A BUBBLE!\nWait for a friend to touch you.", 2.4, 24)
	# float about (a ghost goes through walls), kept inside the level
	var move := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	var cam: Camera2D = player.camera
	var to := player.global_position + move * BUBBLE_SPEED * delta + Vector2(0, sin(_bubble * 3.0) * 6.0 * delta)
	to.x = clampf(to.x, cam.limit_left + 24.0, cam.limit_right - 24.0)
	to.y = clampf(to.y, cam.limit_top + 24.0, cam.limit_bottom - 48.0)
	player.global_position = to
	# nobody came, or every friend's a bubble too: back to the checkpoint
	var helper := false
	for id in _others():
		if not int(Net.players[id].get("flags", 0)) & 1:
			helper = true
	_team_down = 0.0 if helper else _team_down + delta
	if _bubble >= BUBBLE_TIME or _team_down >= TEAM_DOWN_WAIT:
		if not _others().is_empty():
			hud.show_banner("Back to the checkpoint!", 1.4, 24)
		player.respawn()


func _end_bubble() -> void:
	if _layer_saved >= 0:
		player.collision_layer = _layer_saved
		_layer_saved = -1
	_bubble = -1.0
	_team_down = 0.0


func _on_rescued(by: int, at: Vector2) -> void:
	if _bubble < BUBBLE_WAIT or not player.dead:
		return
	player.revive_at(at)
	_end_bubble()
	Sfx.play("win", 1.6)
	hud.show_banner("%s SAVED YOU!" % Net.player_name(by).to_upper(), 1.6, 26)
	Net.report_rescue(by)


func _on_rescue_feed(by: int, saved: int) -> void:
	if by == Net.my_id():
		hud.show_banner("YOU SAVED %s!" % Net.player_name(saved).to_upper(), 1.4, 26)
		Sfx.play("win", 1.4)
	var who := "You" if by == Net.my_id() else Net.player_name(by)
	var whom := "you" if saved == Net.my_id() else Net.player_name(saved)
	_feed_lines.append(["%s saved %s" % [who, whom], 4.0])
	if _feed_lines.size() > 4:
		_feed_lines.pop_front()


## You reached the exit of this co-op level (the level calls this).
func arrived() -> void:
	var team := Net.team_at_exit()
	if team.x < team.y:
		hud.show_banner("YOU MADE IT!\nWait for your team, or go back and help!", 3.0, 26)


## GO TO A FRIEND (pause menu): warp to a friend who's still on the way (or
## anyone, if they've all made it).
func _go_to_friend() -> void:
	hud.set_paused(false)
	if player.dead or player.frozen or player.is_warping() or player.held:
		return
	var best := -1
	var best_x := -INF
	for want_on_the_way in [true, false]:
		for id in _others():
			var p: Dictionary = Net.players[id]
			if int(p.get("flags", 0)) & 1 or not _shown.has(id):
				continue
			if want_on_the_way and Net.at_exit(id):
				continue
			if (_shown[id] as Vector2).x > best_x:
				best_x = (_shown[id] as Vector2).x
				best = id
		if best != -1:
			break
	if best == -1:
		hud.show_banner("No friend to go to!", 1.4, 24)
		return
	Sfx.play("warp")
	player.warp_to(player.global_position, _shown[best])
	hud.show_banner("OFF TO %s!" % Net.player_name(best).to_upper(), 1.2, 24)
