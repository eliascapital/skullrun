extends Area2D
## ALEXANDRA THE UNICORN: the boss of level 50 (`u`, on the floor of an arena
## with a wall at each end, at least 30 tiles wide, up in the clouds).
##
## Her story: the Reaper keeps baby unicorns locked in cages in his castle
## (`q`). When the skull comes close to them, a cutscene starts: the skull
## walks up and picks the first lock, then starts on the second... and
## Alexandra bursts in. She thinks the skull is LOCKING her babies up, and
## zaps it up into her arena in the clouds (right where `u` is).
##
## The fight: her main attack is the ZOOM. She stamps at one end of the arena,
## screams "ALEXANDRA!" and zooms across to the other end, back and forth.
## Jump over her! After her last zoom she's dizzy: that's the only time a
## stomp hurts her. She also shoots stars from her horn and makes it rain
## rainbows. 5 hit points; at 3 she gets FURIOUS (faster, more zooms, and some
## zooms go through the air: stay on the ground for those!). At 1 she drops a
## cage on the skull: "EXPLAIN YOURSELF!" The skull tells its story, she
## realises it was setting her babies free, and opens the way out.
## If you die, she starts again at full health (the cage scene never resets).
## A level with `u` but no cages just starts the fight when you walk in.

signal defeated
signal _tick

const Shapes = preload("res://scripts/shapes.gd")
const UnicornStar = preload("res://scripts/objects/unicorn_star.gd")
const RainbowDrop = preload("res://scripts/objects/rainbow_drop.gd")
const UI = preload("res://scripts/ui/ui.gd")

const BOSS_NAME := "ALEXANDRA THE UNICORN"
const MAX_HP := 5
const CRAZY_AT := 3  # hit points left when she gets furious
const FEET := 40.0  # from her middle down to her hooves
const ZOOM_SPEED := 980.0
const ZOOM_SPEED_CRAZY := 1180.0
const AIR_LANE := 92.0  # how high above the floor her hooves are when she zooms through the air
const RAIN_HEIGHT := 7.0 * 32.0
const COAT := Color("fdf2ff")
const RAINBOW := [Color("ff5a5a"), Color("ffa94d"), Color("ffe066"), Color("6bff8f"), Color("5ec8ff"),
	Color("b07cff")]
const BUBBLE_PINK := Color("ff8fd8")
const HURT_LINES := ["OW! My beautiful mane!", "Hey! Hooves OFF!", "Grrr... hold STILL!"]

# faces for draw_unicorn()
const MOOD_CALM := 0
const MOOD_ANGRY := 1
const MOOD_DIZZY := 2
const MOOD_CRAZY := 3
const MOOD_SCARED := 4
const MOOD_HAPPY := 5
const MOOD_SORRY := 6
const MOOD_SHOUT := 7

enum State { WAIT, HALL, SCENE, SLEEP, INTRO, IDLE, POOF_OUT, POOF_IN, ZOOM_WIND, ZOOM, DIZZY, STARS, RAIN_UP,
	RAIN, RAIN_DOWN, HURT, RAGE, CAGE, FRIEND }

## The level that owns us (for the player, the map, the HUD and the cages).
var level: Node2D

var hp := MAX_HP
var state := State.WAIT
var facing := -1.0
var _state_time := 0.0
var _t := 0.0
var _clock := 0.0  # cutscene clock (stops while the game is paused)
var _pattern: Array = []
var _count := 0
var _passes := 3
var _lane := 0.0  # how high above the floor this zoom goes
var _zoom_from := 0.0
var _home := Vector2.ZERO
var _floor_y := 0.0
var _arena_left := 0.0
var _arena_right := 0.0
var _mood := MOOD_CALM
var _scene_mood := -1  # a cutscene's face (-1 = pick one from the state)
var _trotting := false
var _swooping := false  # flying into the castle hall
var _horn := 0.0  # horn glow 0 … 1
var _wiggle := false  # the skull jiggling a lock
var _bolt_time := 0.0
var _cage_on := false
var _cage_at := Vector2.ZERO
var _cage_locked := false
var _cage_lift := 0.0
var _hurt_line := 0
var _rng := RandomNumberGenerator.new()
var _bubble: PanelContainer
var _bubble_label: Label
var _bubble_style: StyleBoxFlat
var _talk: Node2D
var _speaker: Node2D
var _speaker_height := 0.0
var _bubble_hide_at := -1.0
var _flash_layer: CanvasLayer
var _flash: ColorRect
var _sky_layer: CanvasLayer
var _sky: Control


func _ready() -> void:
	collision_layer = 0
	collision_mask = 2
	monitorable = false
	z_index = 4
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(76, 62)
	shape.shape = rect
	shape.position = Vector2(0, 4)
	add_child(shape)
	_floor_y = position.y + FEET
	var row_y := _floor_y - 16.0
	_arena_left = position.x
	while _arena_left > 0.0 and not level.is_solid_at(Vector2(_arena_left - 32.0, row_y)):
		_arena_left -= 32.0
	_arena_right = position.x
	while _arena_right < level.width * 32.0 and not level.is_solid_at(Vector2(_arena_right + 32.0, row_y)):
		_arena_right += 32.0
	_arena_left -= 16.0
	_arena_right += 16.0
	_home = position
	_rng.seed = 50
	_build_bubble()
	_build_layers()


func is_crazy() -> bool:
	return hp <= CRAZY_AT


func defeat_text() -> String:
	return "ALEXANDRA IS YOUR FRIEND NOW!\nThe way out is open."


## Where her zap drops the skull: high over the left part of her arena.
func drop_point() -> Vector2:
	var x := _arena_left + 8.0 * 32.0
	var y := _floor_y - 16.0
	var up := 0
	while up < 6 and not level.is_solid_at(Vector2(x, y - 32.0)):
		y -= 32.0
		up += 1
	return Vector2(x, y + 8.0)


func _set_state(s: State) -> void:
	state = s
	_state_time = 0.0
	_count = 0


# ---------------------------------------------------------------------
#  Brain
# ---------------------------------------------------------------------
func _physics_process(delta: float) -> void:
	_t += delta
	_state_time += delta
	_clock += delta
	_bolt_time = maxf(0.0, _bolt_time - delta)
	queue_redraw()
	var p: Node2D = level.player
	if p == null:
		return
	if _wiggle:
		p.tumble = sin(_t * 30.0) * 0.14
	if _cage_on:
		_update_cage(p, delta)
	var horn_want := 0.0

	match state:
		State.WAIT:
			# a story level (with cages): hide until the skull finds the babies
			if level.cages.is_empty():
				_set_state(State.SLEEP)
			else:
				visible = false
				_set_state(State.HALL)
		State.HALL:
			var first := _first_cage()
			var d: Vector2 = p.global_position - first.global_position
			if not p.dead and absf(d.x) < 7 * 32 and absf(d.y) < 3 * 32:
				_hall_scene()
		State.SLEEP:
			var px: float = p.global_position.x
			if not p.dead and px > _arena_left + 64.0 and px < _arena_right - 64.0 \
					and absf(p.global_position.y - _floor_y) < 6 * 32:
				_start_fight()
		State.INTRO:
			_face(p)
			if _state_time > 2.0:
				_next_attack()
		State.IDLE:
			_face(p)
			_land(delta)
			if _state_time > (0.4 if is_crazy() else 0.6):
				_next_attack()
		State.POOF_OUT:
			modulate.a = 1.0 - clampf(_state_time / 0.25, 0.0, 1.0)
			if _state_time > 0.25:
				# pop up again at the end of the arena farther from the skull
				var mid := (_arena_left + _arena_right) * 0.5
				var from_right: bool = p.global_position.x < mid
				position = Vector2(_arena_right - 44.0 if from_right else _arena_left + 44.0, _floor_y - FEET)
				reset_physics_interpolation()
				facing = -1.0 if from_right else 1.0
				_set_state(State.POOF_IN)
				Sfx.play("warp", 1.3)
		State.POOF_IN:
			modulate.a = clampf(_state_time / 0.25, 0.0, 1.0)
			if _state_time > 0.25:
				_start_pass(0)
		State.ZOOM_WIND:
			horn_want = 1.0
			var want_y := _floor_y - FEET - _lane
			position.y = move_toward(position.y, want_y, 520.0 * delta)
			var wind := 0.9 if _count == 0 else (0.45 if is_crazy() else 0.6)
			if _state_time > wind and absf(position.y - want_y) < 1.0:
				_set_state_keep(State.ZOOM)
				_zoom_from = position.x
				_scream()
		State.ZOOM:
			var to := _arena_right - 44.0 if facing > 0.0 else _arena_left + 44.0
			position.x = move_toward(position.x, to, (ZOOM_SPEED_CRAZY if is_crazy() else ZOOM_SPEED) * delta)
			if absf(position.x - to) < 1.0:
				level.shake(5.0, 0.2)
				Sfx.play("stomp", 0.6)
				facing = -facing
				if _count + 1 < _passes:
					_start_pass(_count + 1)
				else:
					_set_state(State.DIZZY)
					Sfx.play("bounce", 0.5)
		State.DIZZY:
			_land(delta)
			if _state_time > (2.0 if is_crazy() else 2.5):
				_set_state(State.IDLE)
		State.STARS:
			_face(p)
			horn_want = 1.0
			var volleys := 3 if is_crazy() else 2
			if _count < volleys and _state_time > 0.7 + _count * 0.8:
				_shoot_stars(p)
				_count += 1
			if _state_time > 0.7 + volleys * 0.8 + 0.3:
				_set_state(State.IDLE)
		State.RAIN_UP:
			horn_want = 1.0
			var target := Vector2((_arena_left + _arena_right) * 0.5, _floor_y - FEET - RAIN_HEIGHT)
			position = position.move_toward(target, 420.0 * delta)
			_face(p)
			if position.distance_to(target) < 1.0:
				_set_state(State.RAIN)
		State.RAIN:
			horn_want = 1.0
			_face(p)
			position.y = _floor_y - FEET - RAIN_HEIGHT + sin(_t * 2.5) * 6.0
			var waves := 3 if is_crazy() else 2
			if _count < waves and _state_time > 0.2 + _count * 1.2:
				_rain(p, 5 if is_crazy() else 4)
				_count += 1
			if _state_time > 0.2 + waves * 1.2 + 0.6:
				_set_state(State.RAIN_DOWN)
		State.RAIN_DOWN:
			_face(p)
			position.y = move_toward(position.y, _floor_y - FEET, 420.0 * delta)
			if absf(position.y - (_floor_y - FEET)) < 1.0:
				_set_state(State.IDLE)
		State.HURT:
			_land(delta)
			if _state_time > 1.0:
				if hp <= 1:
					_cage_scene()
				elif hp == CRAZY_AT:
					_go_crazy()
				else:
					_set_state(State.IDLE)
		State.RAGE:
			if int(_state_time * 10.0) % 3 == 0:
				level.shake(5.0, 0.1)
			if _state_time > 1.8:
				_next_attack()
		State.FRIEND:
			_face(p)

	_horn = move_toward(_horn, horn_want, delta * 3.0)
	if state in [State.IDLE, State.ZOOM_WIND, State.ZOOM, State.DIZZY, State.STARS, State.RAIN_UP, State.RAIN,
			State.RAIN_DOWN]:
		_check_player(p)
	_tick.emit()


func _process(_delta: float) -> void:
	_place_bubble()
	if _sky_layer.visible:
		_sky.queue_redraw()


## Like _set_state, but keeps counting zoom passes.
func _set_state_keep(s: State) -> void:
	var c := _count
	_set_state(s)
	_count = c


func _start_pass(i: int) -> void:
	_set_state(State.ZOOM_WIND)
	_count = i
	# furious: every other zoom goes through the air (the last one is always on the ground)
	_lane = AIR_LANE if is_crazy() and i % 2 == 1 and i + 1 < _passes else 0.0
	Sfx.play("stomp", 1.2)


func _land(delta: float) -> void:
	position.y = move_toward(position.y, _floor_y - FEET, 500.0 * delta)


func _face(p: Node2D) -> void:
	var d: float = p.global_position.x - global_position.x
	if absf(d) > 6.0:
		facing = signf(d)


func _first_cage() -> Node2D:
	var best: Node2D = null
	for c in level.cages:
		if best == null or c.position.x < best.position.x:
			best = c
	return best


func _next_attack() -> void:
	if _pattern.is_empty():
		if is_crazy():
			_pattern = ["zoom", "rain", "zoom", "stars"]
		else:
			_pattern = ["zoom", "stars", "zoom", "rain"]
	var a: String = _pattern.pop_front()
	match a:
		"zoom":
			_passes = 5 if is_crazy() else 3
			_set_state(State.POOF_OUT)
			Sfx.play("vanish", 1.4)
		"stars":
			_set_state(State.STARS)
			Sfx.play("cast", 1.4)
		"rain":
			_set_state(State.RAIN_UP)
			Sfx.play("cast", 1.1)


func _go_crazy() -> void:
	_pattern.clear()
	_set_state(State.RAGE)
	Sfx.play("scream", 0.8)
	level.hud.show_banner("ALEXANDRA IS FURIOUS!\nWhen she zooms through the air,\nstay on the ground!", 3.0, 22)


## "ALEXANDRAAA!" She screams her own name every time she zooms.
func _scream() -> void:
	Sfx.play("scream", _rng.randf_range(0.95, 1.1))
	level.shake(4.0, 0.25)
	var holder := Node2D.new()
	holder.z_index = 40
	level.add_child(holder)
	holder.global_position = global_position + Vector2(0, -96)
	var label := RichTextLabel.new()
	label.bbcode_enabled = true
	label.text = "[center][rainbow freq=0.6 sat=0.75 val=1.0]ALEXANDRAAA![/rainbow][/center]"
	label.scroll_active = false
	label.fit_content = true
	label.autowrap_mode = TextServer.AUTOWRAP_OFF
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_override("normal_font", UI.TITLE_FONT)
	label.add_theme_font_size_override("normal_font_size", 34)
	label.add_theme_constant_override("outline_size", 10)
	label.add_theme_color_override("font_outline_color", Color("3a1240"))
	label.size = Vector2(340, 50)
	label.position = Vector2(-170, -25)
	holder.add_child(label)
	holder.scale = Vector2(0.4, 0.4)
	var tw := holder.create_tween()
	tw.tween_property(holder, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(holder, "position:y", holder.position.y - 30.0, 1.0)
	tw.tween_property(holder, "modulate:a", 0.0, 0.35).set_delay(0.45)
	tw.tween_callback(holder.queue_free)


func _horn_tip() -> Vector2:
	return global_position + Vector2(facing * 56.0, -78.0)


func _shoot_stars(p: Node2D) -> void:
	var count := 4 if is_crazy() else 3
	var tip := _horn_tip()
	var aim: float = (p.global_position - tip).angle()
	# every other volley is shifted half a step, so the gaps move
	var shift := 0.5 if _count % 2 == 1 else 0.0
	for i in count:
		var s := UnicornStar.new()
		var a := aim + (i - (count - 1) * 0.5 + shift * 0.5) * 0.24
		s.velocity = Vector2(cos(a), sin(a)) * (370.0 if is_crazy() else 320.0)
		s.is_solid = level.is_solid_at
		s.tint = RAINBOW[(i * 2 + _count) % RAINBOW.size()]
		s.position = tip
		get_parent().add_child(s)
	Sfx.play("cast", 1.6)


## Rainbow drops fall from the sky: one over the skull, the rest spread out,
## always with gaps to stand in.
func _rain(p: Node2D, count: int) -> void:
	var spots: Array = [clampf(p.global_position.x, _arena_left + 24.0, _arena_right - 24.0)]
	var width := _arena_right - _arena_left - 48.0
	for i in count - 1:
		var x := _arena_left + 24.0 + (i + _rng.randf_range(0.2, 0.8)) * width / (count - 1)
		if absf(x - spots[0]) > 80.0:
			spots.append(x)
	for i in spots.size():
		var d := RainbowDrop.new()
		d.color_index = i + _count
		d.position = Vector2(spots[i], _floor_y)
		get_parent().add_child(d)
	Sfx.play("gem", 0.7)


func _check_player(p: Node2D) -> void:
	for body in get_overlapping_bodies():
		if body != p or p.dead:
			continue
		var on_top: bool = p.is_falling_onto(global_position.y - 12.0)
		if state == State.DIZZY:
			if on_top:
				_take_hit(p)
		elif on_top:
			# a bouncy unicorn back: it doesn't hurt her (only when she's dizzy)
			p.bounce()
			p.knockback(signf(p.global_position.x - global_position.x + 0.01) * 300.0)
			Sfx.play("bounce", 1.4)
		else:
			p.hurt()


## Skull Rain (a team skin's ability) beats a boss in one touch.
func smite(p: Node2D) -> void:
	if hp > 0:
		hp = 1
		_take_hit(p)


func _take_hit(p: Node2D) -> void:
	hp -= 1
	p.bounce()
	p.knockback(signf(p.global_position.x - global_position.x + 0.01) * 320.0)
	level.hud.set_boss_hp(hp)
	level.shake(8.0, 0.3)
	_pattern.clear()
	_clear_projectiles()
	Sfx.play("boss_hit")
	Sfx.play("neigh", 1.2)
	_set_state(State.HURT)
	if hp > 1 and hp != CRAZY_AT:
		_say_for(self, HURT_LINES[_hurt_line % HURT_LINES.size()], 1.6)
		_hurt_line += 1


func _clear_projectiles() -> void:
	for proj in get_tree().get_nodes_in_group("boss_projectile"):
		proj.queue_free()


## Back to full health (the level calls this when the skull respawns). The
## cutscenes don't reset: you only see the zap and the cage once.
func reset() -> void:
	if state in [State.WAIT, State.HALL, State.SCENE, State.SLEEP, State.CAGE, State.FRIEND]:
		return
	hp = MAX_HP
	position = _home
	reset_physics_interpolation()
	modulate.a = 1.0
	_pattern.clear()
	_clear_projectiles()
	_set_state(State.INTRO)
	level.hud.show_boss_bar(BOSS_NAME, MAX_HP)
	_say_for(self, "Back for more, are you?", 1.8)


func _start_fight() -> void:
	visible = true
	modulate.a = 1.0
	_set_state(State.INTRO)
	_face(level.player)
	Sfx.play("neigh", 0.9)
	level.shake(8.0, 0.5)
	level.hud.show_boss_bar(BOSS_NAME, MAX_HP)
	level.hud.show_banner("ALEXANDRA THE UNICORN!\nJump over her when she zooms.\nStomp her when she's dizzy!", 3.4, 22)
	_say_for(self, "Welcome to MY arena,\nlittle skull!", 2.0)


# ---------------------------------------------------------------------
#  Cutscenes (coroutines, driven by _tick so they stop while paused)
# ---------------------------------------------------------------------
func _wait(seconds: float) -> void:
	var end := _clock + seconds
	while _clock < end:
		await _tick


## Someone says a line. It stays up for `seconds`, or until JUMP is pressed.
func _line(who: Node2D, text: String, seconds: float) -> void:
	_show_bubble(who, text)
	var start := _clock
	while true:
		await _tick
		var el := _clock - start
		if el > seconds or (el > 0.4 and Input.is_action_just_pressed("jump")):
			break


func _walk_player_to(x: float) -> void:
	var p: Node2D = level.player
	var dir := signf(x - p.global_position.x)
	if dir == 0.0:
		return
	p.auto_walk = dir
	var start := _clock
	while (x - p.global_position.x) * dir > 2.0 and _clock - start < 5.0:
		await _tick
	p.auto_walk = 0.0


func _trot_to(x: float, speed: float = 260.0) -> void:
	_trotting = true
	facing = signf(x - position.x + 0.01)
	while absf(position.x - x) > 1.0:
		position.x = move_toward(position.x, x, speed * get_physics_process_delta_time())
		await _tick
	_trotting = false


## The skull finds the babies in their cages, sets the first one free... and
## Alexandra bursts in and zaps it up into her arena in the clouds.
func _hall_scene() -> void:
	_set_state(State.SCENE)
	var p: Node2D = level.player
	p.frozen = true
	level.cutscene = true
	var cages: Array = level.cages.duplicate()
	cages.sort_custom(func(a, b): return a.position.x < b.position.x)
	p.facing = signf(cages[0].position.x - p.global_position.x + 0.01)
	await _wait(0.5)
	await _line(p, "Baby unicorns?!\nLocked up in cages?", 2.6)
	await _line(p, "Don't worry, little ones.\nI'll get you out!", 2.6)
	_hide_bubble()
	for i in cages.size():
		var cage: Node2D = cages[i]
		await _walk_player_to(cage.position.x - 42.0)
		p.facing = 1.0
		cage.jiggle(true)
		_wiggle = true
		if i > 0:
			# picking the second lock... CLICK... click...
			for k in 3:
				await _wait(0.35)
				Sfx.play("click", 1.0 + k * 0.15)
			break
		for k in 4:
			await _wait(0.4)
			Sfx.play("click", 1.0 + k * 0.15)
		_wiggle = false
		p.tumble = 0.0
		cage.open()
		await _wait(1.6)
		await _line(p, "There you go!\nYou're free!", 2.0)
		_hide_bubble()

	# here she comes!
	var last: Node2D = cages[cages.size() - 1]
	var land := Vector2(last.position.x + 4.5 * 32.0, last.position.y - FEET)
	var from := land + Vector2(10.0 * 32.0, -7.0 * 32.0)
	position = from
	reset_physics_interpolation()
	visible = true
	modulate.a = 1.0
	facing = -1.0
	_scene_mood = MOOD_ANGRY
	Sfx.play("neigh", 0.8)
	level.shake(6.0, 0.8)
	var k := 0.0
	_swooping = true
	while k < 1.0:
		k = minf(1.0, k + get_physics_process_delta_time() / 0.9)
		position = from.lerp(land, k) + Vector2(0, -sin(k * PI) * 40.0)
		await _tick
	_swooping = false
	Sfx.play("slam")
	level.shake(10.0, 0.4)
	_wiggle = false
	p.tumble = 0.0
	for c in cages:
		c.jiggle(false)
	p.facing = 1.0
	await _line(self, "STOP RIGHT THERE!", 1.8)
	await _line(self, "Locking up my babies, are you?!\nFor the REAPER?!", 2.8)
	await _line(p, "What? No, wait!\nI'm trying to get them OUT!", 2.6)
	await _line(self, "I'm ALEXANDRA, and nobody\ntouches my babies!", 2.6)
	await _line(self, "Let's see how YOU like it\nup in the CLOUDS!", 2.6)
	_hide_bubble()

	# ZAP!
	_scene_mood = MOOD_SHOUT
	_horn = 0.0
	var glow_start := _clock
	while _clock - glow_start < 0.6:
		_horn = (_clock - glow_start) / 0.6
		await _tick
	_bolt_time = 0.5
	Sfx.play("zap")
	level.shake(10.0, 0.5)
	_flash_layer.visible = true
	var flash_start := _clock
	while _clock - flash_start < 0.35:
		var f := (_clock - flash_start) / 0.35
		_flash.color.a = f
		p.draw_scale = 1.0 - f * 0.7
		p.tumble += 0.5
		await _tick
	_flash.color.a = 1.0
	# while the screen is white: the skull goes up to the clouds, and so does she
	p.held = true
	p.global_position = drop_point()
	p.reset_physics_interpolation()
	p.camera.reset_smoothing()
	p.tumble = 0.0
	p.draw_scale = 1.0
	position = _home
	reset_physics_interpolation()
	facing = -1.0
	_horn = 0.0
	_scene_mood = -1
	_sky_layer.visible = true
	await _wait(0.6)
	p.held = false
	p.velocity = Vector2(0, 120)
	var fade_start := _clock
	while _clock - fade_start < 0.6 or (not p.is_on_floor() and _clock - fade_start < 4.0):
		_flash.color.a = 1.0 - clampf((_clock - fade_start) / 0.6, 0.0, 1.0)
		await _tick
	_flash_layer.visible = false
	p.respawn_point = p.global_position
	Sfx.play("slam")
	level.shake(8.0, 0.3)
	p.frozen = false
	level.cutscene = false
	_start_fight()


## At 1 hit point left she drops a cage on the skull: "EXPLAIN YOURSELF!"
func _cage_scene() -> void:
	_set_state(State.CAGE)
	_clear_projectiles()
	var p: Node2D = level.player
	_scene_mood = MOOD_ANGRY
	_face(p)
	_say_for(self, "ENOUGH! Into a cage\nwith YOU!", 1.8)
	Sfx.play("cast", 0.9)
	_cage_on = true
	_cage_locked = false
	_cage_lift = 0.0
	var start := _clock
	while _clock - start < 1.0:
		# the cage hovers over the skull, following it, getting lower...
		_horn = 1.0
		_cage_at = p.global_position + Vector2(0, 13.0 - lerpf(170.0, 120.0, (_clock - start) / 1.0))
		await _tick
	start = _clock
	var drop_from := _cage_at
	while _clock - start < 0.12:
		_cage_at = drop_from.lerp(p.global_position + Vector2(0, 13), (_clock - start) / 0.12)
		await _tick
	# CLANG! Caught.
	_cage_locked = true
	_horn = 0.0
	p.frozen = true
	level.cutscene = true
	Sfx.play("slam", 1.3)
	Sfx.play("click", 0.7)
	level.shake(8.0, 0.3)
	_hide_bubble()
	await _wait(0.9)
	while not p.is_on_floor() and _clock - start < 3.0:
		await _tick
	# she trots up to the cage
	await _land_now()
	var side := signf(position.x - p.global_position.x + 0.01)
	# far enough away that the skull's speech bubble doesn't cover her face
	var to := clampf(p.global_position.x + side * 6.0 * 32.0, _arena_left + 44.0, _arena_right - 44.0)
	if absf(to - p.global_position.x) < 5.0 * 32.0:
		side = -side
		to = clampf(p.global_position.x + side * 6.0 * 32.0, _arena_left + 44.0, _arena_right - 44.0)
	await _trot_to(to)
	_face(p)
	p.facing = signf(position.x - p.global_position.x + 0.01)
	_scene_mood = MOOD_SHOUT
	Sfx.play("scream", 0.7)
	level.shake(6.0, 0.4)
	await _line(self, "EXPLAIN YOURSELF!", 2.2)
	_scene_mood = MOOD_ANGRY
	await _line(p, "I'm not working for the Reaper!\nI'm running AWAY from him!", 3.2)
	await _line(p, "One morning he took over the world,\nand I woke up as a skull in a tomb.", 3.6)
	await _line(p, "I've run all the way here, past his\nskeletons, his witches and his bosses.", 3.6)
	await _line(p, "Then I found your babies locked in cages.\nI was trying to set them FREE!", 3.6)
	_scene_mood = MOOD_SORRY
	await _line(self, "...You were setting\nmy babies FREE?", 2.6)
	await _line(self, "Oh no. And I zapped you up into the sky!\nI'm so sorry, little skull.", 3.4)
	_scene_mood = MOOD_HAPPY
	await _line(self, "The Reaper locked them up, not you.\nYou're a HERO!", 3.0)
	# the cage lifts away
	Sfx.play("vanish", 1.2)
	start = _clock
	while _clock - start < 0.7:
		_cage_lift = (_clock - start) / 0.7
		await _tick
	_cage_on = false
	await _line(self, "I'll set the others free myself.\nNow GO, before the Reaper finds you!", 3.4)
	_hide_bubble()
	p.frozen = false
	level.cutscene = false
	_set_state(State.FRIEND)
	level.hud.hide_boss_bar()
	Sfx.play("win")
	defeated.emit()


func _land_now() -> void:
	while absf(position.y - (_floor_y - FEET)) > 1.0:
		_land(get_physics_process_delta_time())
		await _tick


func _update_cage(p: Node2D, _delta: float) -> void:
	if _cage_locked and _cage_lift <= 0.0:
		_cage_at = p.global_position + Vector2(0, 13)


# ---------------------------------------------------------------------
#  Speech bubbles, the white flash and the sky up in the clouds
# ---------------------------------------------------------------------
func _show_bubble(who: Node2D, text: String) -> void:
	_speaker = who
	_speaker_height = 104.0 if who == self else 30.0
	_bubble_label.text = text
	_bubble_style.border_color = BUBBLE_PINK if who == self else Config.COLOR_BONE
	_bubble.visible = true
	_bubble.reset_size()
	_bubble.size = _bubble.get_combined_minimum_size()
	_bubble_hide_at = -1.0
	_place_bubble()
	Sfx.play("click", 1.6 if who == self else 1.2)


## A line that goes away by itself (during the fight).
func _say_for(who: Node2D, text: String, seconds: float) -> void:
	_show_bubble(who, text)
	_bubble_hide_at = _clock + seconds


func _hide_bubble() -> void:
	_bubble.visible = false


func _place_bubble() -> void:
	if not _bubble.visible:
		return
	if _bubble_hide_at >= 0.0 and _clock > _bubble_hide_at:
		_bubble.visible = false
		return
	if not is_instance_valid(_speaker):
		return
	var head := _speaker.global_position + Vector2(0, -_speaker_height)
	_talk.global_position = head
	var s := _bubble.size
	var xf := get_viewport().get_canvas_transform()
	var zoom := xf.get_scale().x
	var screen := xf * head
	var view_w := get_viewport_rect().size.x
	var left := screen.x - s.x * 0.5 * zoom
	var shift := 0.0
	if left < 12.0:
		shift = (12.0 - left) / zoom
	elif left + s.x * zoom > view_w - 12.0:
		shift = -(left + s.x * zoom - view_w + 12.0) / zoom
	_bubble.position = Vector2(-s.x * 0.5 + shift, -s.y)


func _build_bubble() -> void:
	_talk = Node2D.new()
	_talk.z_index = 50
	level.add_child.call_deferred(_talk)
	_bubble = PanelContainer.new()
	_bubble_style = StyleBoxFlat.new()
	_bubble_style.bg_color = Color(0.08, 0.04, 0.1, 0.94)
	_bubble_style.border_color = BUBBLE_PINK
	_bubble_style.set_border_width_all(2)
	_bubble_style.set_corner_radius_all(8)
	_bubble_style.set_content_margin_all(12)
	_bubble.add_theme_stylebox_override("panel", _bubble_style)
	_bubble_label = Label.new()
	_bubble_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_bubble_label.add_theme_font_size_override("font_size", 16)
	_bubble_label.add_theme_color_override("font_color", Config.COLOR_BONE)
	_bubble.add_child(_bubble_label)
	_bubble.visible = false
	_talk.add_child(_bubble)


func _build_layers() -> void:
	# the white flash of her zap (only shown while it's used)
	_flash_layer = CanvasLayer.new()
	_flash_layer.layer = 60
	_flash_layer.visible = false
	level.add_child.call_deferred(_flash_layer)
	_flash = ColorRect.new()
	_flash.color = Color(1, 1, 1, 0)
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_flash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_flash_layer.add_child(_flash)
	# a bright sky with drifting clouds for her arena, over the castle's own sky
	_sky_layer = CanvasLayer.new()
	_sky_layer.layer = -98
	_sky_layer.visible = false
	level.add_child.call_deferred(_sky_layer)
	_sky = Control.new()
	_sky.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sky.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_sky.draw.connect(_draw_sky)
	_sky_layer.add_child(_sky)


func _draw_sky() -> void:
	var w := _sky.size.x
	var h := _sky.size.y
	var top := Color("6ab4ff")
	var bottom := Color("ffd0ec")
	_sky.draw_polygon(PackedVector2Array([Vector2(0, 0), Vector2(w, 0), Vector2(w, h), Vector2(0, h)]),
		PackedColorArray([top, top, bottom, bottom]))
	# a soft sun and a faint rainbow
	Shapes.disc(_sky, Vector2(w * 0.8, h * 0.18), 70.0, Color(1, 1, 0.9, 0.25))
	Shapes.disc(_sky, Vector2(w * 0.8, h * 0.18), 42.0, Color(1, 1, 0.92, 0.8))
	for i in RAINBOW.size():
		_sky.draw_arc(Vector2(w * 0.3, h * 0.95), h * 0.62 - i * 9.0, PI * 1.08, PI * 1.92, 48,
			Color(RAINBOW[i], 0.22), 9.0)
	# drifting clouds
	for i in 7:
		var speed := 8.0 + (i % 3) * 6.0
		var x := fmod(i * 197.0 + _t * speed, w + 300.0) - 150.0
		var y := h * (0.12 + (i % 4) * 0.13)
		var r := 26.0 + (i % 3) * 10.0
		var col := Color(1, 1, 1, 0.55 + (i % 2) * 0.2)
		Shapes.disc(_sky, Vector2(x, y), r, col)
		Shapes.disc(_sky, Vector2(x + r * 0.9, y + r * 0.2), r * 0.8, col)
		Shapes.disc(_sky, Vector2(x - r * 0.9, y + r * 0.25), r * 0.7, col)


# ---------------------------------------------------------------------
#  Drawing
# ---------------------------------------------------------------------
func _draw() -> void:
	if state in [State.WAIT, State.HALL]:
		_draw_cage_and_bolt()
		return
	var mood := MOOD_CALM
	if _scene_mood >= 0:
		mood = _scene_mood
	elif state in [State.ZOOM, State.RAGE]:
		mood = MOOD_SHOUT
	elif state == State.DIZZY:
		mood = MOOD_DIZZY
	elif state == State.FRIEND:
		mood = MOOD_HAPPY
	elif is_crazy() or state == State.HURT:
		mood = MOOD_CRAZY if state != State.HURT else MOOD_SCARED
	else:
		mood = MOOD_ANGRY
	if state == State.HURT:
		modulate = Color(1, 0.55, 0.7, modulate.a) if int(_t * 16.0) % 2 == 0 else Color(1, 1, 1, modulate.a)
	else:
		modulate = Color(1, 1, 1, modulate.a)
	var run := 0.0
	if state == State.ZOOM:
		run = 1.6
	elif _trotting:
		run = 0.8
	var lift := 0.0 if state == State.SCENE else _floor_y - FEET - position.y
	# her shadow on the floor (shows where she is when she's up in the air)
	if lift > 4.0 and state != State.SCENE:
		var sh := clampf(1.0 - lift / 300.0, 0.3, 1.0)
		draw_rect(Rect2(-30 * sh, lift + FEET - 3, 60 * sh, 5), Color(0.2, 0.1, 0.3, 0.25))
	# a rainbow trail as she zooms
	if state == State.ZOOM:
		var back := clampf(absf(position.x - _zoom_from), 0.0, 340.0)
		for i in RAINBOW.size():
			for seg in 4:
				var x0 := -facing * (30.0 + back * seg / 4.0)
				var x1 := -facing * (30.0 + back * (seg + 1) / 4.0)
				draw_rect(Rect2(minf(x0, x1), -22.0 + i * 6.0, absf(x1 - x0), 6.0),
					Color(RAINBOW[i], 0.7 * (1.0 - seg / 4.0)))
	var tilt := 0.0
	if state in [State.STARS, State.RAGE] or (state == State.ZOOM_WIND and _lane == 0.0):
		tilt = 0.2 + sin(_t * 10.0) * 0.04
	var shake := Vector2.ZERO
	if state == State.RAGE:
		shake = Vector2(sin(_t * 70.0), cos(_t * 63.0)) * 2.0
	var mane: Array = RAINBOW
	draw_unicorn(self, shake, 1.0, facing, _t, run, mood, maxf(_horn, 1.0 if state == State.RAGE else 0.0),
		mane, COAT.lerp(Color("ffc8dc"), 0.5) if is_crazy() and state != State.FRIEND else COAT, tilt,
		lift > 4.0 or _swooping)
	if state == State.DIZZY:
		# stars going round her head
		for k in 3:
			var a := _t * 5.0 + k * TAU / 3.0
			UnicornStar.draw_star(self, Vector2(facing * 44.0 + cos(a) * 22.0, -76.0 + sin(a) * 7.0), 6.0, _t * 4.0,
				Color("ffe066"))
	if state == State.FRIEND:
		for k in 2:
			var d := fmod(_t * 0.6 + k * 0.5, 1.0)
			var hc := Vector2(facing * 30.0 + k * 14.0 - 7.0, -90.0 - d * 40.0)
			Shapes.disc(self, hc + Vector2(-3, 0), 4.0, Color(Color("ff6fae"), 1.0 - d))
			Shapes.disc(self, hc + Vector2(3, 0), 4.0, Color(Color("ff6fae"), 1.0 - d))
			draw_colored_polygon(PackedVector2Array([hc + Vector2(-7, 1), hc + Vector2(7, 1), hc + Vector2(0, 9)]),
				Color(Color("ff6fae"), 1.0 - d))
	_draw_cage_and_bolt()


func _draw_cage_and_bolt() -> void:
	var p: Node2D = level.player if level else null
	if _bolt_time > 0.0 and p:
		# a crackling zap from her horn to the skull
		var from := Vector2(facing * 56.0, -78.0)
		var to := to_local(p.global_position)
		var pts := PackedVector2Array([from])
		for i in range(1, 8):
			var k := i / 8.0
			pts.append(from.lerp(to, k) + Vector2(randf_range(-10, 10), randf_range(-10, 10)))
		pts.append(to)
		draw_polyline(pts, Color(Color("ff8fd8"), 0.6), 9.0)
		draw_polyline(pts, Color("fff6ff"), 3.0)
	if _cage_on:
		var c := to_local(_cage_at) + Vector2(0, -_cage_lift * 140.0)
		draw_trap_cage(self, c, 1.0 - _cage_lift)


## The golden cage she drops on the skull. `c` is the middle of its floor.
static func draw_trap_cage(ci: CanvasItem, c: Vector2, alpha: float) -> void:
	var gold := Color(Color("ffd166"), alpha)
	var dark := Color(Color("b8862e"), alpha)
	var w := 44.0
	var h := 50.0
	ci.draw_rect(Rect2(c + Vector2(-w * 0.5 - 3, -4), Vector2(w + 6, 5)), dark)
	for k in 6:
		var x := -w * 0.5 + k * w / 5.0
		ci.draw_line(c + Vector2(x, -2), c + Vector2(x, -h + 8), gold, 3.0)
	ci.draw_arc(c + Vector2(0, -h + 8), w * 0.5, PI, TAU, 12, gold, 4.0)
	ci.draw_rect(Rect2(c + Vector2(-w * 0.5, -h + 6), Vector2(w, 4)), gold)
	ci.draw_arc(c + Vector2(0, -h - w * 0.5 + 6), 5.0, 0.0, TAU, 10, gold, 2.0)
	# a little heart-shaped lock
	ci.draw_rect(Rect2(c + Vector2(-5, -26), Vector2(10, 9)), Color(Color("ff6fae"), alpha))


## A unicorn, drawn from simple shapes. Also used for the baby unicorns in
## their cages (scaled down) and for the picture on the website.
## `origin` is the middle of the body; the hooves are FEET (40) below it at
## scale 1. `run` 0 stands still, 1 trots, more gallops. `rear` > 0 lifts the
## head (rearing up). `flying` tucks the legs in.
static func draw_unicorn(ci: CanvasItem, origin: Vector2, sc: float, facing: float, t: float, run: float, mood: int,
		horn_glow: float, mane: Array, coat: Color, rear: float = 0.0, flying: bool = false) -> void:
	var f := facing
	var xf := Transform2D(-rear * f, Vector2(sc * f, sc), 0.0, origin)
	var coat_dark := coat.darkened(0.14)
	var coat_far := coat.darkened(0.24)
	var gold := Color("ffd166")
	var gold_dark := Color("d89a30")
	var ink := Color("2a1a3a")
	var pink := Color("ff9ec8")
	var crazy := mood == MOOD_CRAZY
	var n := mane.size()

	# tail (behind everything)
	var tb := Vector2(-33, -10)
	for i in n:
		var sway := sin(t * 4.0 + i * 0.6) * 3.0 + (sin(t * 16.0 + i) * 5.0 if run > 0.0 else 0.0)
		if crazy:
			sway += sin(t * 25.0 + i) * 3.0
		var pts := PackedVector2Array([tb + Vector2(0, i * 2.2), tb + Vector2(-14, 2 + i * 3.0 + sway * 0.4),
			tb + Vector2(-22 + sway, 16 + i * 3.4), tb + Vector2(-18 + sway * 1.5, 30 + i * 2.0)])
		ci.draw_polyline(xf * pts, mane[i], 4.5 * sc)

	# legs: far side first (darker), then the body, then the near side
	var hips := [Vector2(-16, 6), Vector2(20, 6), Vector2(-25, 8), Vector2(13, 8)]
	var phases := [PI, PI * 1.5, 0.0, PI * 0.5]
	for i in 4:
		if i == 2:
			_draw_body(ci, xf, coat, coat_dark)
		var hip: Vector2 = hips[i]
		var a := 0.0
		if flying:
			a = 0.9 if hip.x < 0.0 else -0.9
		elif run > 0.0:
			a = sin(t * 9.0 * run + phases[i]) * (0.35 + 0.25 * minf(run, 1.6))
		elif mood == MOOD_DIZZY:
			a = sin(t * 3.0 + i) * 0.12
		var dir := Vector2(sin(a), cos(a))
		var foot := hip + dir * 32.0
		ci.draw_line(xf * hip, xf * foot, coat_far if i < 2 else coat, 8.0 * sc)
		ci.draw_line(xf * (foot - dir * 5.0), xf * (foot + dir * 1.0), gold_dark if i < 2 else gold, 9.0 * sc)

	# neck and head
	ci.draw_colored_polygon(xf * PackedVector2Array([Vector2(14, -14), Vector2(32, -4), Vector2(50, -34),
		Vector2(33, -50)]), coat)
	# the rainbow mane down the back of the neck
	for i in n:
		var k := float(i) / maxf(n - 1, 1)
		var s := Vector2(34, -52).lerp(Vector2(12, -12), k)
		var sway := sin(t * 5.0 + i * 0.8) * 2.5 + (sin(t * 18.0 + i) * 4.0 if run > 0.0 else 0.0)
		var tip := s + Vector2(-14 + sway, 6)
		if crazy:
			tip = s + Vector2(-12 + sway, -12 - sin(t * 20.0 + i) * 4.0)  # standing on end
		var mid := s.lerp(tip, 0.5) + Vector2(-2, -3)
		ci.draw_polyline(xf * PackedVector2Array([s, mid, tip]), mane[i], 6.0 * sc)
	_oval(ci, xf, Vector2(46, -42), 15.0, 12.0, 0.35, coat)
	_oval(ci, xf, Vector2(56, -33), 9.5, 7.5, 0.2, coat.lerp(pink, 0.35))
	Shapes.disc(ci, xf * Vector2(61, -34), 1.6 * sc, coat_dark.darkened(0.3))
	# ear
	ci.draw_colored_polygon(xf * PackedVector2Array([Vector2(37, -51), Vector2(40, -66), Vector2(46, -53)]), coat)
	ci.draw_colored_polygon(xf * PackedVector2Array([Vector2(39.5, -53), Vector2(40.5, -62), Vector2(44, -54)]), pink)
	# the golden horn, with a spiral, glowing when she's doing magic
	var base := Vector2(47, -53)
	var tip_h := Vector2(56, -80)
	if horn_glow > 0.0:
		Shapes.disc(ci, xf * tip_h, (8.0 + horn_glow * 12.0) * sc, Color(Color("fff1b0"), 0.25 * horn_glow))
		Shapes.disc(ci, xf * tip_h, (3.0 + horn_glow * 4.0) * sc, Color(Color.WHITE, 0.8 * horn_glow))
	ci.draw_colored_polygon(xf * PackedVector2Array([base + Vector2(-4, 1), base + Vector2(4, -2), tip_h]), gold)
	for k in 3:
		var a := base.lerp(tip_h, 0.2 + k * 0.25)
		ci.draw_line(xf * (a + Vector2(-3.5 + k, 1)), xf * (a + Vector2(3.0 - k, -3)), gold_dark, 1.5 * sc)
	# a forelock
	for i in mini(3, n):
		ci.draw_polyline(xf * PackedVector2Array([Vector2(43 - i * 2, -55), Vector2(48 - i * 2, -50 + i),
			Vector2(50 - i * 3, -44 + i * 2)]), mane[i], 3.5 * sc)
	# the face
	var eye := Vector2(49, -43)
	match mood:
		MOOD_HAPPY:
			ci.draw_polyline(xf * PackedVector2Array([eye + Vector2(-4, 1), eye + Vector2(0, -3), eye + Vector2(4, 1)]),
				ink, 2.5 * sc)
		MOOD_DIZZY:
			for k in 6:
				var a := t * 8.0 + k * 1.1
				Shapes.disc(ci, xf * (eye + Vector2(cos(a), sin(a)) * (0.7 * k)), 1.3 * sc, ink)
		MOOD_SCARED, MOOD_SORRY:
			_oval(ci, xf, eye, 4.5, 5.5, 0.0, ink)
			Shapes.disc(ci, xf * (eye + Vector2(1.5, -2.5)), 2.0 * sc, Color.WHITE)
			ci.draw_line(xf * (eye + Vector2(-5, -8)), xf * (eye + Vector2(4, -11)), ink, 2.0 * sc)
			if mood == MOOD_SCARED:
				var d := fmod(t * 0.9, 1.0)
				Shapes.disc(ci, xf * (eye + Vector2(-2, 7 + d * 8.0)), 1.8 * sc, Color(Color("8fd8f0"), 1.0 - d))
		_:
			var iris := Color("ff3b5c") if mood == MOOD_CRAZY else ink
			_oval(ci, xf, eye, 3.6, 4.6 if mood == MOOD_CALM else 3.6, 0.0, iris)
			Shapes.disc(ci, xf * (eye + Vector2(1.2, -1.8)), 1.4 * sc, Color.WHITE)
			if mood == MOOD_CALM:
				for k in 2:
					ci.draw_line(xf * (eye + Vector2(-2 - k * 2, -4)), xf * (eye + Vector2(-4 - k * 3, -7)), ink, 1.2 * sc)
			else:
				# cross eyebrows
				ci.draw_line(xf * (eye + Vector2(-6, -9)), xf * (eye + Vector2(5, -5)), ink, 3.0 * sc)
	Shapes.disc(ci, xf * Vector2(52, -36), 3.2 * sc, Color(pink, 0.6))
	var m := Vector2(57, -29)
	if mood in [MOOD_SHOUT, MOOD_CRAZY, MOOD_SCARED, MOOD_DIZZY]:
		_oval(ci, xf, m, 3.2, 2.6, 0.0, ink)
		if mood in [MOOD_SHOUT, MOOD_CRAZY]:
			_oval(ci, xf, m + Vector2(0, 1), 1.8, 1.2, 0.0, Color("ff6f8f"))
	elif mood == MOOD_ANGRY:
		ci.draw_polyline(xf * PackedVector2Array([m + Vector2(-4, 1), m + Vector2(0, -1), m + Vector2(4, 1)]), ink, 1.5 * sc)
	else:
		ci.draw_polyline(xf * PackedVector2Array([m + Vector2(-4, -1), m + Vector2(0, 1.5), m + Vector2(4, -1)]), ink, 1.5 * sc)


static func _draw_body(ci: CanvasItem, xf: Transform2D, coat: Color, coat_dark: Color) -> void:
	_oval(ci, xf, Vector2.ZERO, 38.0, 22.0, 0.0, coat_dark)
	_oval(ci, xf, Vector2(0, -1), 36.0, 20.0, 0.0, coat)
	_oval(ci, xf, Vector2(2, 9), 28.0, 9.0, 0.0, coat.lerp(coat_dark, 0.5))
	_oval(ci, xf, Vector2(-6, -11), 18.0, 4.0, 0.0, Color(1, 1, 1, 0.55))


static func _oval(ci: CanvasItem, xf: Transform2D, c: Vector2, rx: float, ry: float, rot: float, col: Color) -> void:
	var pts := PackedVector2Array()
	for i in 14:
		var a := TAU * i / 14.0
		pts.append(xf * (c + Vector2(cos(a) * rx, sin(a) * ry).rotated(rot)))
	ci.draw_colored_polygon(pts, col)
