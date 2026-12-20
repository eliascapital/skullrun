extends Node2D
## GRISELDA ON THE MOON (levels 101-110, elias's idea). The witch who put up
## the hint signs left at level 38, too scared to go on. But she could see the
## skull when it dug so deep it came out the other side of the earth and fell
## to the moon, so she flies with it there: she follows the skull on her broom
## and tells it things where a sign would be.
##
## A level with a `guide: griselda` header line gets one of these instead of
## its hint signs: every sign cell `1`-`9` becomes a talk point, and when the
## skull reaches its column she says that sign's words in a speech bubble
## (the skull keeps going: nothing stops). `guide_intro:` lines (split by `|`)
## are a little scene at the start: once the skull has landed it stands still,
## she flies in and talks (JUMP skips a line), then she follows it.

const Griselda = preload("res://scripts/objects/griselda.gd")

const T := 32.0
const SCALE := 1.3
const FOLLOW := Vector2(-56.0, -78.0)  # where she flies, from the skull (facing right)
const BOSS_FOLLOW := Vector2(-40.0, -130.0)  # higher up and out of the way in a boss fight
const INTRO_LINE := 3.6
const REACH := 1.5 * T  # how close (sideways) the skull comes to a talk point
const REACH_Y := 9.0 * T

enum State { WAIT, ARRIVE, INTRO, FOLLOW }

## Set by the level.
var player: Node2D
var level: Node2D
var intro: Array = []  # lines for the start
var points: Array = []  # [x, y, text] talk points, left to right
var banner := ""  # the level's banner, shown after the intro

var state := State.WAIT
var facing := 1.0
var _state_time := 0.0
var _t := 0.0
var _line := 0
var _said := {}
var _queue: Array = []
var _talk_time := 0.0  # seconds the current bubble has left
var _bubble: PanelContainer
var _label: Label


func _ready() -> void:
	z_index = 4
	_build_bubble()
	visible = false


func _set_state(s: State) -> void:
	state = s
	_state_time = 0.0


func _physics_process(delta: float) -> void:
	_t += delta
	_state_time += delta
	queue_redraw()
	if player == null:
		return
	match state:
		State.WAIT:
			# start once the skull is on the ground (it falls onto the moon in 101)
			if _state_time > 0.3 and player.is_on_floor():
				if intro.is_empty():
					_appear(player.global_position + _offset())
					_set_state(State.FOLLOW)
				else:
					player.frozen = true
					level.cutscene = true
					_appear(player.global_position + Vector2(-9.0 * T, -7.0 * T))
					_set_state(State.ARRIVE)
		State.ARRIVE:
			var target: Vector2 = player.global_position + Vector2(60.0, -40.0)
			position = position.lerp(target, minf(1.0, delta * 2.5))
			facing = -1.0 if player.global_position.x < position.x else 1.0
			if position.distance_to(target) < 12.0 or _state_time > 2.5:
				_set_state(State.INTRO)
				_say(intro[0], 999.0)
				_line = 0
		State.INTRO:
			position = position.lerp(player.global_position + Vector2(60.0, -40.0) + Vector2(0, sin(_t * 3.0) * 4.0),
				minf(1.0, delta * 4.0))
			facing = -1.0
			if _state_time > INTRO_LINE or (_state_time > 0.4 and Input.is_action_just_pressed("jump")):
				_line += 1
				_state_time = 0.0
				if _line < intro.size():
					_say(intro[_line], 999.0)
				else:
					_bubble.visible = false
					_talk_time = 0.0
					player.frozen = false
					level.cutscene = false
					if banner != "":
						level.hud.show_banner(banner, 4.5, 22)
					_set_state(State.FOLLOW)
		State.FOLLOW:
			var target: Vector2 = player.global_position + _offset() + Vector2(0, sin(_t * 2.6) * 6.0)
			var d := position.distance_to(target)
			if d > 30.0 * T:
				position = target  # the skull warped or respawned far away: catch up at once
				reset_physics_interpolation()
			else:
				position = position.lerp(target, minf(1.0, delta * 3.0))
			var vx: float = player.velocity.x
			if absf(vx) > 20.0:
				facing = signf(vx)
			_check_points()
			if _talk_time > 0.0:
				_talk_time -= delta
				if _talk_time <= 0.0:
					_bubble.visible = false
			if _talk_time <= 0.0 and not _queue.is_empty():
				var text: String = _queue.pop_front()
				_say(text, 2.2 + text.length() * 0.055)


func _offset() -> Vector2:
	var f: float = facing
	if level.boss_fight_on():
		return Vector2(BOSS_FOLLOW.x * f, BOSS_FOLLOW.y)
	return Vector2(FOLLOW.x * f, FOLLOW.y)


func _appear(at: Vector2) -> void:
	position = at
	reset_physics_interpolation()
	visible = true
	Sfx.play("vanish", 1.4)


func _check_points() -> void:
	if player.dead or player.frozen:
		return
	var p: Vector2 = player.global_position
	for i in points.size():
		if _said.has(i):
			continue
		var pt: Array = points[i]
		if absf(p.x - float(pt[0])) < REACH and absf(p.y - float(pt[1])) < REACH_Y:
			_said[i] = true
			_queue.append(pt[2])


func _say(text: String, time: float) -> void:
	_label.text = text
	_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if text.length() > 28 else TextServer.AUTOWRAP_OFF
	_label.custom_minimum_size.x = 250.0 if text.length() > 28 else 0.0
	_bubble.visible = true
	_bubble.reset_size()
	var s := _bubble.get_combined_minimum_size()
	_bubble.size = s
	_bubble.position = Vector2(-s.x * 0.5, -70.0 - s.y)
	_talk_time = time
	Sfx.play("click", 1.4)


func _build_bubble() -> void:
	_bubble = PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.06, 0.05, 0.03, 0.94)
	sb.border_color = Color("8cff5a")
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(8)
	sb.set_content_margin_all(10)
	_bubble.add_theme_stylebox_override("panel", sb)
	_label = Label.new()
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.add_theme_font_size_override("font_size", 15)
	_label.add_theme_color_override("font_color", Config.COLOR_BONE)
	_bubble.add_child(_label)
	_bubble.z_index = 50
	_bubble.visible = false
	add_child(_bubble)


func _draw() -> void:
	var talking := _bubble != null and _bubble.visible
	draw_set_transform(Vector2(0, -16.0 * (SCALE - 1.0)), 0.0, Vector2(SCALE, SCALE))
	Griselda.draw_griselda(self, facing, _t, 0.0, talking, true)
	draw_set_transform(Vector2.ZERO)
