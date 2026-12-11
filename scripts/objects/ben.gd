extends CharacterBody2D
## BEN THE ZOMBIE: the sewer boss (`n` in a level). The biggest zombie of them
## all, and the gremlins are his pets. Put him on the floor of an arena with a
## wall at each end, at least 30 tiles wide, with 9+ tiles of room above the
## floor (his belly flop goes high).
##
## He sits snoring against the wall until you come in. Then he shambles after
## you, belly flops (shockwaves along the floor: jump them), calls up gremlins,
## and pulls off his big head and THROWS it: at the top of its arc it splits
## into 5 small heads that fan out, bounce along the floor and then hop after
## you, chomping. While his head is off, his body stumbles about looking for
## it, and that's the only time a stomp hurts him (landing on his head any
## other time just bounces you off). Six hits. At 3 he gets ANGRY: faster,
## three belly flops in a row, more gremlins, and the small heads bounce off
## the walls, keep going and hop after you twice as often.
## If you die, he sits back down at full health.

signal defeated

const BenHead = preload("res://scripts/objects/ben_head.gd")
const Gremlin = preload("res://scripts/objects/gremlin.gd")
const BossShockwave = preload("res://scripts/objects/boss_shockwave.gd")
const FONT = preload("res://assets/fonts/rubik_medium.tres")

const BOSS_NAME := "BEN THE ZOMBIE"
const MAX_HP := 6
const ANGRY_AT := 3  # hit points left when he gets angry
const GRAVITY := 1800.0
const HALF_HEIGHT := 44.0  # from his middle to his feet
const WALK_SPEED := 70.0
const WALK_TIME := 1.6
const THROW_WINDUP := 0.7
const HEADLESS := 3.0  # how long his head stays off (the time to stomp him)
const HEADLESS_ANGRY := 2.5
const SPLIT_HEADS := 5  # the thrown head pops into this many small heads
const SPLIT_SPREAD := 105.0  # px/s between the small heads' sideways speeds
const FLOPS_ANGRY := 3  # belly flops in a row when he's angry
# belly flops: [seconds in the air, height in pixels]
const FLOP := [0.85, 150.0]
const FLOP_ANGRY := [1.05, 165.0]

enum State { SLEEP, INTRO, WALK, THROW_WINDUP, HEADLESS, HEAD_BACK, FLOP_CROUCH, FLOP, CALL, HURT, RAGE,
	DEAD }

## The level that owns us (for the player, the map, the HUD and screen shake).
var level: Node2D

var hp := MAX_HP
var state := State.SLEEP
var facing := -1.0
var has_head := true
var _state_time := 0.0
var _pattern: Array = []
var _count := 0
var _t := 0.0
var _home := Vector2.ZERO
var _floor_y := 0.0
var _arena_left := 0.0
var _arena_right := 0.0
var _heads: Array = []  # the thrown head, then the small heads it split into (ben_head.gd)
var _heads_out := 0  # small heads still on their way home
var _gremlins: Array = []
var _hitbox: Area2D
var _hit_shape: CollisionShape2D
var _air_gravity := GRAVITY
var _speech := ""
var _speech_t := 0.0
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	collision_layer = 0
	collision_mask = 1
	_home = position
	_floor_y = position.y + HALF_HEIGHT
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(44, HALF_HEIGHT * 2)
	shape.shape = rect
	add_child(shape)

	_hitbox = Area2D.new()
	_hitbox.collision_layer = 0
	_hitbox.collision_mask = 2
	_hitbox.monitorable = false
	_hit_shape = CollisionShape2D.new()
	var hr := RectangleShape2D.new()
	hr.size = Vector2(52, HALF_HEIGHT * 2 + 4)
	_hit_shape.shape = hr
	_hitbox.add_child(_hit_shape)
	add_child(_hitbox)

	# the arena: between the walls left and right of him, on his row
	var row_y := _floor_y - 16.0
	_arena_left = position.x
	while _arena_left > 0.0 and not level.is_solid_at(Vector2(_arena_left - 32.0, row_y)):
		_arena_left -= 32.0
	_arena_right = position.x
	while _arena_right < level.width * 32.0 and not level.is_solid_at(Vector2(_arena_right + 32.0, row_y)):
		_arena_right += 32.0
	_arena_left -= 16.0
	_arena_right += 16.0
	_rng.seed = 60


func is_angry() -> bool:
	return hp <= ANGRY_AT


func _speed_mult() -> float:
	return [1.0, 1.1, 1.2, 1.35, 1.45, 1.6][clampi(MAX_HP - hp, 0, 5)]


func _player() -> Node2D:
	return level.player if level else null


## Where his head sits on his neck (the thrown head flies back to here).
func head_point() -> Vector2:
	return global_position + Vector2(facing * 4.0, -HALF_HEIGHT + 15.0)


# ---------------------------------------------------------------------
#  Brain
# ---------------------------------------------------------------------
func _physics_process(delta: float) -> void:
	_t += delta
	_state_time += delta
	_speech_t -= delta
	queue_redraw()
	var p := _player()
	if p == null:
		return
	if is_on_floor() and state != State.FLOP:
		_air_gravity = GRAVITY
	velocity.y = minf(velocity.y + _air_gravity * delta, 1200.0)
	var m := _speed_mult()

	match state:
		State.SLEEP:
			velocity.x = 0.0
			var px := p.global_position.x
			if not p.dead and not p.frozen and px > _arena_left + 64.0 and px < _arena_right - 64.0 \
					and absf(p.global_position.y - _floor_y) < 6 * 32:
				_set_state(State.INTRO)
				_face_player()
				Sfx.play("groan", 0.7)
				Sfx.play("burp", 0.9)
				level.shake(8.0, 0.6)
				level.hud.show_boss_bar(BOSS_NAME, MAX_HP)
				level.hud.show_banner("BEN: Mmm... a skull! I LOVE bones!\nCome here, little snack!", 2.6, 22)
		State.INTRO:
			velocity.x = 0.0
			if _state_time > 2.2:
				_next_attack()
		State.WALK:
			_face_player()
			velocity.x = facing * WALK_SPEED * m
			var dx := absf(p.global_position.x - global_position.x)
			if _state_time > WALK_TIME or (dx < 40.0 and _state_time > 0.6):
				_next_attack()
		State.THROW_WINDUP:
			velocity.x = 0.0
			if _state_time < 0.1:
				_face_player()
			if _state_time > THROW_WINDUP / m:
				_throw_head()
		State.HEADLESS:
			# stumbling about, looking for his head
			if _state_time > 0.3:
				velocity.x = facing * 45.0 * m
				if is_on_wall() or _rng.randf() < 0.6 * delta:
					facing = -facing
			else:
				velocity.x = 0.0
			if _state_time > (HEADLESS_ANGRY if is_angry() else HEADLESS):
				_call_head_back()
		State.HEAD_BACK:
			velocity.x = 0.0
			if _live_heads().is_empty():
				_head_home()
		State.FLOP_CROUCH:
			velocity.x = 0.0
			if _state_time > 0.5 / m:
				_face_player()
				var arc: Array = FLOP_ANGRY if is_angry() else FLOP
				var tx := clampf(p.global_position.x, _arena_left + 48.0, _arena_right - 48.0)
				var dx := clampf(tx - global_position.x, -300.0, 300.0)
				velocity = Vector2(dx / arc[0], _launch(arc))
				var done := _count
				_set_state(State.FLOP)
				_count = done
				Sfx.play("jump", 0.4)
		State.FLOP:
			if _state_time > 0.1 and is_on_floor():
				velocity.x = 0.0
				_land()
				_count += 1
				if is_angry() and _count < FLOPS_ANGRY:
					var done := _count
					_set_state(State.FLOP_CROUCH)
					_count = done
				else:
					_next_attack()
		State.CALL:
			velocity.x = 0.0
			if _count == 0 and _state_time > 0.6:
				_count = 1
				_call_gremlins()
			if _state_time > 1.5:
				_next_attack()
		State.HURT:
			velocity.x = 0.0
			if _state_time > 1.0:
				if hp == ANGRY_AT:
					_get_angry()
				else:
					_next_attack()
		State.RAGE:
			velocity.x = 0.0
			if int(_state_time * 10.0) % 3 == 0:
				level.shake(5.0, 0.1)
			if _state_time > 1.8:
				_next_attack()
		State.DEAD:
			velocity.x = 0.0
			if _state_time > 2.0:
				defeated.emit()
				queue_free()
				return

	move_and_slide()
	_check_player_contact(p)


## Sets the gravity for a jump that stays `arc[0]` seconds in the air and goes
## `arc[1]` pixels high, and returns the upward speed to start it with.
func _launch(arc: Array) -> float:
	var t: float = arc[0]
	var h: float = arc[1]
	_air_gravity = 8.0 * h / (t * t)
	return -4.0 * h / t


func _set_state(s: State) -> void:
	state = s
	_state_time = 0.0
	_count = 0
	# without his head, he's shorter
	var headless := not has_head
	(_hit_shape.shape as RectangleShape2D).size = Vector2(52, HALF_HEIGHT * 2 + 4 - (30.0 if headless else 0.0))
	_hit_shape.position = Vector2(0, 15.0 if headless else 0.0)


func _next_attack() -> void:
	if _pattern.is_empty():
		if is_angry():
			_pattern = [State.FLOP_CROUCH, State.CALL, State.WALK, State.THROW_WINDUP]
		else:
			_pattern = [State.WALK, State.FLOP_CROUCH, State.CALL, State.WALK, State.THROW_WINDUP]
	var s: State = _pattern.pop_front()
	if s == State.CALL and _alive_gremlins() >= _max_gremlins():
		s = State.WALK  # enough gremlins about already
	_set_state(s)
	if s == State.THROW_WINDUP:
		Sfx.play("groan", 0.8)


func _get_angry() -> void:
	_pattern.clear()
	_set_state(State.RAGE)
	Sfx.play("roar", 0.9)
	Sfx.play("burp", 0.8)
	level.hud.show_banner("BEN IS ANGRY!\nNow his heads bounce off the walls!", 2.6, 24)


func _face_player() -> void:
	var p := _player()
	if p:
		var d := p.global_position.x - global_position.x
		if absf(d) > 4.0:
			facing = signf(d)


func _say(text: String, time: float = 1.4) -> void:
	_speech = text
	_speech_t = time


## Off comes his head, thrown in an arc towards the skull. At the top it
## splits into small heads (`_split_head`).
func _throw_head() -> void:
	var p := _player()
	has_head = false
	_set_state(State.HEADLESS)
	var h := BenHead.new()
	h.position = position + Vector2(facing * 10.0, -HALF_HEIGHT - 10.0)
	h.is_solid = level.is_solid_at
	h.level = level
	h.facing = facing
	h.angry = is_angry()
	h.splits = true
	var dx := p.global_position.x - h.position.x if p else facing * 200.0
	var speed := clampf(dx / 1.2, -260.0, 260.0)
	h.velocity = Vector2(speed, -420.0)
	h.split.connect(_split_head)
	get_parent().add_child(h)
	_heads = [h]
	Sfx.play("dash", 0.7)
	Sfx.play("groan", 1.2)


## POP! The big head becomes 5 small ones fanning out (with gaps to jump
## through), all a little faster when he's angry.
func _split_head(at: Vector2, vel: Vector2) -> void:
	_heads.clear()
	Sfx.play("burp", 1.5)
	Sfx.play("splat", 1.6)
	level.shake(4.0, 0.15)
	var angry := is_angry()
	var spread := SPLIT_SPREAD * (1.15 if angry else 1.0)
	for i in SPLIT_HEADS:
		var k := i - (SPLIT_HEADS - 1) * 0.5
		var h := BenHead.new()
		h.position = at
		h.is_solid = level.is_solid_at
		h.level = level
		h.size = BenHead.SMALL
		h.angry = angry
		h.bounces = 3 if angry else 2
		h.hop_wait = 0.7 if angry else 1.3
		h.velocity = Vector2(vel.x * 0.6 + k * spread, -260.0 + absf(k) * 40.0)
		h.facing = signf(h.velocity.x + 0.01)
		get_parent().add_child.call_deferred(h)
		_heads.append(h)


func _live_heads() -> Array:
	_heads = _heads.filter(func(h): return is_instance_valid(h) and not h.is_queued_for_deletion())
	return _heads


func _call_head_back() -> void:
	_set_state(State.HEAD_BACK)
	var heads := _live_heads()
	_heads_out = heads.size()
	if heads.is_empty():
		_head_home()
		return
	for h in heads:
		h.splits = false
		h.home.connect(_one_head_home, CONNECT_ONE_SHOT)
		h.call_back(self)


func _one_head_home() -> void:
	_heads_out -= 1
	if _heads_out <= 0:
		_head_home()


func _head_home() -> void:
	if has_head:
		return
	has_head = true
	_heads.clear()
	Sfx.play("click", 0.5)
	_next_attack()


func _max_gremlins() -> int:
	return 3 if is_angry() else 2


func _alive_gremlins() -> int:
	_gremlins = _gremlins.filter(func(g): return is_instance_valid(g) and not g.is_down())
	return _gremlins.size()


## "Gremlins! Dinner time!" They climb out of cracks in the floor, away from the skull.
func _call_gremlins() -> void:
	var p := _player()
	_say("GREMLINS!\nDINNER TIME!")
	Sfx.play("burp", 1.2)
	var want := _max_gremlins() - _alive_gremlins()
	var spots: Array = []
	var x := _arena_left + 64.0
	while x < _arena_right - 64.0:
		if absf(x - p.global_position.x) > 5.0 * 32.0 and absf(x - position.x) > 48.0:
			spots.append(x)
		x += 32.0
	spots.shuffle()
	var placed: Array = []
	for sx in spots:
		if placed.size() >= want:
			break
		var near := false
		for o in placed:
			if absf(o - sx) < 4.0 * 32.0:
				near = true
		if near:
			continue
		placed.append(sx)
		var g := Gremlin.new()
		g.position = Vector2(floorf(sx / 32.0) * 32.0 + 16.0, _floor_y - Gremlin.FEET)
		g.is_solid = level.is_solid_at
		g.level = level
		g.player = p
		g.chase = p
		g.add_to_group("boss_projectile")
		get_parent().add_child(g)
		g.rise_up(signf(p.global_position.x - g.position.x + 0.01))
		_gremlins.append(g)


func _land() -> void:
	Sfx.play("slam", 0.8)
	Sfx.play("burp", 1.0)
	level.shake(12.0, 0.45)
	for d in [-1.0, 1.0]:
		var w := BossShockwave.new()
		w.dir = d
		w.tint = Color("8cff5a")
		w.is_solid = level.is_solid_at
		w.position = Vector2(position.x + d * 34.0, _floor_y)
		get_parent().add_child(w)


func _check_player_contact(p: Node2D) -> void:
	if p.dead or state in [State.SLEEP, State.INTRO, State.HURT, State.RAGE, State.DEAD]:
		return
	for body in _hitbox.get_overlapping_bodies():
		if body != p:
			continue
		if not has_head:
			# no head: land on his shoulders!
			if p.is_falling_onto(global_position.y - HALF_HEIGHT + 40.0):
				_take_hit(p)
			else:
				p.hurt()
		elif p.is_falling_onto(global_position.y - HALF_HEIGHT + 22.0) and state != State.FLOP:
			# his big hard head: you just bounce off
			p.bounce()
			p.knockback(signf(p.global_position.x - global_position.x + 0.01) * 320.0)
			Sfx.play("bounce", 0.9)
			_say("OW! MY HEAD!", 0.8)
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
	if hp <= 0:
		Sfx.play("win", 0.7)
		_set_state(State.DEAD)
		level.hud.hide_boss_bar()
		_say("BLEHHH...", 2.0)
	else:
		Sfx.play("boss_hit")
		Sfx.play("groan", 1.4)
		_set_state(State.HURT)
		_say("HEY! GIVE ME\nMY HEAD BACK!", 1.0)


## His head pops back on; shockwaves and gremlins go away.
func _clear_projectiles() -> void:
	for h in _heads:
		if is_instance_valid(h):
			h.queue_free()
	_heads.clear()
	has_head = true
	for proj in get_tree().get_nodes_in_group("boss_projectile"):
		proj.queue_free()
	_gremlins.clear()


## Back to snoring at full health (the level calls this when the player respawns).
func reset() -> void:
	if state == State.DEAD:
		return
	hp = MAX_HP
	position = _home
	reset_physics_interpolation()
	velocity = Vector2.ZERO
	facing = -1.0
	_pattern.clear()
	_clear_projectiles()
	_speech_t = 0.0
	_set_state(State.SLEEP)
	if level.hud:
		level.hud.hide_boss_bar()


func defeat_text() -> String:
	return "BEN THE ZOMBIE IS DEFEATED!\nHe just wanted a snack. The way out is open."


# ---------------------------------------------------------------------
#  Drawing
# ---------------------------------------------------------------------
func _draw() -> void:
	if state == State.DEAD:
		var k := clampf(_state_time / 1.8, 0.0, 1.0)
		modulate.a = 1.0 - k * k
		draw_set_transform(Vector2(0, k * HALF_HEIGHT * 0.8), sin(_t * 12.0) * 0.1 * (1.0 - k),
			Vector2(1.0 + k * 0.5, 1.0 - k * 0.7))
	elif state == State.HURT:
		modulate = Color(1, 0.5, 0.5) if int(_t * 16.0) % 2 == 0 else Color.WHITE
	else:
		modulate = Color.WHITE
	var pose := 0
	match state:
		State.SLEEP:
			pose = 4
		State.INTRO, State.CALL, State.RAGE, State.HEAD_BACK:
			pose = 1
		State.FLOP_CROUCH:
			pose = 2
		State.THROW_WINDUP:
			pose = 3
		State.HEADLESS:
			pose = 5
		State.FLOP:
			pose = 1 if velocity.y < 0.0 else 2
	var shake := Vector2.ZERO
	if state == State.RAGE:
		shake = Vector2(sin(_t * 70.0), cos(_t * 63.0)) * 2.0
	if state != State.DEAD:
		draw_set_transform(shake)
	var walking := state == State.WALK or state == State.HEADLESS
	draw_ben(self, facing, _t if walking else 0.0, pose, has_head, is_angry() and state != State.HURT, _t)
	draw_set_transform(Vector2.ZERO)
	if state == State.SLEEP:
		# Z z z
		for i in 3:
			var k := fmod(_t * 0.5 + i / 3.0, 1.0)
			var at := Vector2(facing * 10.0 + k * 26.0, -50.0 - k * 40.0)
			draw_string_outline(FONT, at, "Z", HORIZONTAL_ALIGNMENT_LEFT, -1, int(12 + k * 10), 4,
				Color(0, 0, 0, 0.6 * (1.0 - k)))
			draw_string(FONT, at, "Z", HORIZONTAL_ALIGNMENT_LEFT, -1, int(12 + k * 10), Color(1, 1, 1, 1.0 - k))
	if _speech_t > 0.0 and _speech != "":
		var lines := _speech.split("\n")
		var size := 16
		var y := -HALF_HEIGHT - 34.0 - (lines.size() - 1) * 18.0
		for line in lines:
			var w := FONT.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
			var at := Vector2(-w * 0.5, y)
			draw_string_outline(FONT, at, line, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 6, Color(0.05, 0.08, 0.04))
			draw_string(FONT, at, line, HORIZONTAL_ALIGNMENT_LEFT, -1, size, Color("b8ff7a"))
			y += 18.0


## Ben the Zombie, drawn around his middle (feet at y = 44). `pose`: 0 walking,
## 1 arms up, 2 crouching, 3 holding his head up to throw it, 4 sitting asleep,
## 5 headless, arms waving about. `t` moves his legs (0 = standing still),
## `t2` is the time for everything else. Also used for the editor and the
## picture on the website.
static func draw_ben(ci: CanvasItem, f: float, t: float, pose: int, has_head: bool, angry: bool,
		t2: float = 0.0) -> void:
	var skin := Color("7fae55")
	var skin_dark := Color("557a38")
	var shirt := Color("d8d0b8")
	var shirt_dark := Color("a89f88")
	var overalls := Color("4a5f8a")
	var overalls_dark := Color("34446a")
	var patch := Color("b0703a")
	var sit := pose == 4
	var crouch := pose == 2
	var drop := 10.0 if crouch else (14.0 if sit else 0.0)  # how far his body sinks
	var step := sin(t * 6.0) if t > 0.0 else 0.0
	# legs
	if sit:
		for s in [-1.0, 1.0]:
			ci.draw_line(Vector2(s * 10.0, 28), Vector2(s * 10.0 + f * 16.0, 34), overalls_dark, 11.0)
			ci.draw_rect(Rect2(Vector2(s * 10.0 + f * 16.0 - 7, 34), Vector2(14, 10)), skin_dark)
	else:
		var knee := 6.0 if crouch else 0.0
		ci.draw_line(Vector2(-11, 22 + drop), Vector2(-12 - knee + step * 5.0, 40), overalls_dark, 11.0)
		ci.draw_line(Vector2(11, 22 + drop), Vector2(12 + knee - step * 5.0, 40), overalls_dark, 11.0)
		ci.draw_rect(Rect2(Vector2(-20 - knee + step * 5.0, 38), Vector2(15, 6)), skin_dark)
		ci.draw_rect(Rect2(Vector2(5 + knee - step * 5.0, 38), Vector2(15, 6)), skin_dark)
	var b := Vector2(0, drop)  # body offset
	# the back arm
	var wave := sin(t2 * 9.0)
	var back_hand := b + Vector2(f * 22.0, 2.0 + sin(t2 * 3.0) * 2.0)
	var front_hand := b + Vector2(f * 28.0, -2.0 + sin(t2 * 3.0 + 1.0) * 2.0)
	match pose:
		1:
			back_hand = b + Vector2(-f * 26.0, -38.0 + wave * 3.0)
			front_hand = b + Vector2(f * 26.0, -38.0 - wave * 3.0)
		2:
			back_hand = b + Vector2(-f * 24.0, 8.0)
			front_hand = b + Vector2(f * 24.0, 8.0)
		3:
			back_hand = b + Vector2(-f * 13.0, -42.0)
			front_hand = b + Vector2(f * 17.0, -42.0)
		4:
			back_hand = b + Vector2(-f * 22.0, 22.0)
			front_hand = b + Vector2(f * 18.0, 24.0)
		5:
			back_hand = b + Vector2(-f * 24.0, -24.0 + wave * 10.0)
			front_hand = b + Vector2(f * 26.0, -20.0 - wave * 10.0)
	if pose == 3:
		# elbows out, hands up by his head
		var be := b + Vector2(-f * 27.0, -24.0)
		ci.draw_line(b + Vector2(-f * 14.0, -12), be, skin_dark, 9.0)
		ci.draw_line(be, back_hand, skin_dark, 8.0)
		ci.draw_circle(be, 4.5, skin_dark)
	else:
		ci.draw_line(b + Vector2(-f * 14.0, -12), back_hand, skin_dark, 9.0)
	ci.draw_circle(back_hand, 6.0, skin_dark)
	# a big round body in a dirty shirt...
	var body := PackedVector2Array([b + Vector2(-17, -18), b + Vector2(17, -18), b + Vector2(24, -4),
		b + Vector2(25, 12), b + Vector2(18, 26), b + Vector2(-18, 26), b + Vector2(-25, 12), b + Vector2(-24, -4)])
	ci.draw_colored_polygon(body, shirt)
	ci.draw_rect(Rect2(b + Vector2(-17, -18), Vector2(34, 4)), shirt_dark)
	ci.draw_line(b + Vector2(-20, -6), b + Vector2(-13, 0), shirt_dark, 2.0)  # a tear
	# ...and patched overalls with a name tag
	var bib := PackedVector2Array([b + Vector2(-14, -6), b + Vector2(14, -6), b + Vector2(15, 4), b + Vector2(25, 10),
		b + Vector2(25, 14), b + Vector2(18, 28), b + Vector2(-18, 28), b + Vector2(-25, 14), b + Vector2(-25, 10),
		b + Vector2(-15, 4)])
	ci.draw_colored_polygon(bib, overalls)
	for s in [-1.0, 1.0]:
		ci.draw_line(b + Vector2(s * 11.0, -6), b + Vector2(s * 13.0, -18), overalls, 4.0)
		ci.draw_rect(Rect2(b + Vector2(s * 11.0 - 2.0, -8), Vector2(4, 4)), Color("d8c060"))
	ci.draw_rect(Rect2(b + Vector2(f * 6.0 - 5.0, 16), Vector2(10, 8)), patch)
	ci.draw_line(b + Vector2(f * 6.0 - 5.0, 16), b + Vector2(f * 6.0 + 5.0, 24), patch.darkened(0.3), 1.0)
	ci.draw_rect(Rect2(b + Vector2(-11, -4), Vector2(22, 11)), Color("f4f0e4"))
	ci.draw_rect(Rect2(b + Vector2(-11, -4), Vector2(22, 11)), Color("c8302a"), false, 1.5)
	ci.draw_string(FONT, b + Vector2(-11, 5.5), "BEN", HORIZONTAL_ALIGNMENT_CENTER, 22, 10, Color("2a2030"))
	# the front arm
	if pose == 3:
		var fe := b + Vector2(f * 29.0, -24.0)
		ci.draw_line(b + Vector2(f * 14.0, -12), fe, skin, 9.0)
		ci.draw_line(fe, front_hand, skin, 8.0)
		ci.draw_circle(fe, 4.5, skin)
	else:
		ci.draw_line(b + Vector2(f * 14.0, -12), front_hand, skin, 9.0)
	ci.draw_circle(front_hand, 6.0, skin)
	# the head (or just his neck)
	var neck := b + Vector2(f * 4.0, -18)
	if not has_head or pose == 3:
		ci.draw_rect(Rect2(neck + Vector2(-7, -6), Vector2(14, 7)), skin_dark)
		ci.draw_rect(Rect2(neck + Vector2(-5, -8), Vector2(10, 3)), Color("8a2a2a"))
		if not has_head:
			return
	var head := b + Vector2(f * 4.0, -HALF_HEIGHT + 15.0)
	var rot := 0.0
	if pose == 3:
		head = b + Vector2(f * 2.0, -48.0)  # pulled off, held up in both hands
	elif sit:
		head += Vector2(f * 4.0, 4.0)
		rot = 0.35 * f
	elif crouch:
		head += Vector2(0, 4.0)
	var chomp := 0.0
	if pose == 1:
		chomp = absf(sin(t2 * 8.0))
	BenHead.draw_head(ci, head, f, rot, chomp, angry)
	if pose == 3:
		# his hands over the head
		ci.draw_circle(back_hand, 6.0, skin_dark)
		ci.draw_circle(front_hand, 6.0, skin)
