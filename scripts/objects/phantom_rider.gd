extends Node2D
## THE PHANTOM RIDER: the first boss of the Shadow Realm (its own world). Put `(` on
## the floor of an arena with a wall at each end, about 30 tiles wide with the
## ceiling 9+ tiles up. A red rider on a black ghost horse with a burning mane,
## holding a glowing green lightsaber (the idea is elias's).
##
## His saber lights up the dark arena while he fights (`level.darkness.lift`).
## Attacks, one round after another, each round ending with a CHARGE:
##   WAVE   - slashes green crescents along the floor (jump them). Furious:
##            three, the middle one at head height (stay down for that one).
##   THROW  - throws his saber: it spins out low (jump it) and comes back high
##            (don't jump into it).
##   VANISH - fades into the dark (only his eyes show), a red mark appears on
##            the floor under the skull, and he strikes down on it (move away!).
##            Furious: twice.
##   STEEDS - (furious only) ghost horses gallop across: low ones to jump, a
##            high flying one to stay under.
##   CHARGE - the horse rears, then gallops across with the saber held out
##            (double jump over). At the far wall the horse bucks him off:
##            DISMOUNTED, sitting dazed on the floor. That's the only time
##            jumping on him hurts him (any other time he shrugs you off).
##            Furious: back and forth before the crash.
## 6 hits, FURIOUS at 3 (faster). If the skull dies he goes back to waiting.

signal defeated

const PhantomShot = preload("res://scripts/objects/phantom_shot.gd")
const Art = preload("res://scripts/objects/phantom_art.gd")

const BOSS_NAME := "THE PHANTOM RIDER"
const MAX_HP := 6
const FURY_AT := 3
const T := 32.0
const CHARGE_SPEED := 430.0
const RIDE_SPEED := 260.0  # trotting to a spot
const DISMOUNT_TIME := 2.6
const LIFT := 0.5  # how much his saber lifts the arena's darkness

enum State { WAIT, INTRO, TROT, WAVE, THROW, VANISH, STEEDS, WINDUP, CHARGE, TURN, CRASH, DISMOUNTED,
	HURT, REMOUNT, FURY, DEAD }

var level: Node2D
var hp := MAX_HP
var state := State.WAIT
var facing := -1.0

var _state_time := 0.0
var _t := 0.0
var _floor_y := 0.0
var _left := 0.0
var _right := 0.0
var _home := Vector2.ZERO
var _queue: Array = []
var _did := 0
var _passes := 0
var _rng := RandomNumberGenerator.new()
var _alpha := 1.0
var _saber_ang := -0.9  # the held saber's angle (facing right)
var _armed := true  # false while the saber is thrown or stuck in the floor
var _saber_hot := false
var _mark_x := INF  # VANISH: the red mark on the floor
var _strike := 0.0  # VANISH: the flash of the strike
var _rider := Vector2.ZERO  # where the rider sits when he's been thrown off
var _horse_a := 1.0
var _grace := 0.0
var _pending := -1  # TROT: the attack after it
var _struck := false  # VANISH: this strike has happened


func _ready() -> void:
	z_index = 1
	_floor_y = position.y
	var row_y := _floor_y - 16.0
	_left = position.x
	while _left > 0.0 and not level.is_solid_at(Vector2(_left - T, row_y)):
		_left -= T
	_right = position.x
	while _right < level.width * T and not level.is_solid_at(Vector2(_right + T, row_y)):
		_right += T
	_left -= 16.0
	_right += 16.0
	_home = position
	_rng.seed = 81


func _player() -> Node2D:
	return level.player if level else null


func is_furious() -> bool:
	return hp <= FURY_AT


func _m() -> float:
	return [1.0, 1.05, 1.1, 1.22, 1.3, 1.4][clampi(MAX_HP - hp, 0, 5)]


# ---------------------------------------------------------------------
#  Brain
# ---------------------------------------------------------------------
func _physics_process(delta: float) -> void:
	_t += delta
	_state_time += delta
	_grace = maxf(0.0, _grace - delta)
	_strike = maxf(0.0, _strike - delta * 2.5)
	queue_redraw()
	var p := _player()
	if p == null:
		return
	var m := _m()
	_saber_hot = false
	match state:
		State.WAIT:
			_alpha = 0.35 + 0.1 * sin(_t * 2.0)
			var px: float = p.global_position.x
			if not p.dead and not p.frozen and px > _left + 64.0 and px < _right - 64.0 \
					and absf(p.global_position.y - _floor_y) < 8 * T:
				_set_state(State.INTRO)
				_face_player()
				Sfx.play("neigh", 0.7)
				Sfx.play("zap", 0.6)
				level.shake(7.0, 0.5)
				level.hud.show_boss_bar(BOSS_NAME, MAX_HP)
				level.hud.show_banner("THE PHANTOM RIDER: Nobody leaves the Shadow Realm!", 2.6, 22)
				if level.darkness:
					level.darkness.lift = LIFT
		State.INTRO:
			_alpha = minf(1.0, _alpha + delta * 1.5)
			_saber_ang = lerpf(-1.6, -0.9, clampf(_state_time / 0.6, 0.0, 1.0))
			if _state_time > 2.2:
				_next()
		State.TROT:
			var dx := _move_to_x() - position.x
			if absf(dx) > 4.0:
				facing = signf(dx)
				position.x += signf(dx) * minf(absf(dx), RIDE_SPEED * m * delta)
				_saber_hot = true
			if absf(dx) <= 4.0 or _state_time > 1.6:
				_set_state(_pending)
		State.WAVE:
			_face_player()
			var count := 3 if is_furious() else 2
			var gap := 0.85 / m
			var at := 0.55 + _did * gap
			_saber_ang = lerpf(-1.5, 0.6, clampf((_state_time - at + 0.35) / 0.35, 0.0, 1.0)) if _did < count else -0.9
			if _did < count and _state_time > at:
				_send_wave(is_furious() and _did == 1)
				_did += 1
			if _state_time > 0.6 + count * gap:
				_next()
		State.THROW:
			if _did == 0:
				_face_player()
				_saber_ang = lerpf(-0.9, -2.2, clampf(_state_time / 0.5, 0.0, 1.0))
				if _state_time > 0.55:
					_did = 1
					_throw_saber()
			elif _did == 2 and _state_time > 0.4:
				_next()
		State.VANISH:
			_do_vanish(p, delta)
		State.STEEDS:
			_saber_ang = -2.0
			var count := 3
			if _did < count and _state_time > 0.6 + _did * 0.9 / m:
				_send_steed(_did == 1)
				_did += 1
			if _state_time > 1.2 + count * 0.9 / m + 1.2:
				_next()
		State.WINDUP:
			_face_player()
			_saber_ang = 0.35
			if _did == 0:
				_did = 1
				Sfx.play("neigh", 0.8)
			if _state_time > 0.85 / m:
				_set_state(State.CHARGE)
				Sfx.play("dash", 0.5)
		State.CHARGE:
			_saber_ang = 0.35
			_saber_hot = true
			position.x += facing * CHARGE_SPEED * m * delta
			var wall := _right - 48.0 if facing > 0.0 else _left + 48.0
			if (position.x - wall) * facing >= 0.0:
				position.x = wall
				level.shake(9.0, 0.4)
				Sfx.play("slam")
				_passes -= 1
				_set_state(State.TURN if _passes > 0 else State.CRASH)
		State.TURN:
			_saber_ang = -0.9
			if _state_time > 0.35:
				facing = -facing
				Sfx.play("neigh", 1.0)
				_set_state(State.CHARGE)
		State.CRASH:
			# the horse bucks and the rider flies off backwards
			var k := clampf(_state_time / 0.5, 0.0, 1.0)
			_rider = position + Vector2(-facing * (10.0 + 60.0 * k), -54.0 + 54.0 * k - sin(k * PI) * 60.0)
			_horse_a = 1.0 - k
			if _state_time > 0.5:
				_rider = position + Vector2(-facing * 70.0, 0.0)
				_rider.x = clampf(_rider.x, _left + 24.0, _right - 24.0)
				_set_state(State.DISMOUNTED)
				Sfx.play("stomp", 0.6)
		State.DISMOUNTED:
			if _state_time > DISMOUNT_TIME * (0.8 if is_furious() else 1.0):
				_set_state(State.REMOUNT)
		State.HURT:
			if _state_time > 1.0:
				_set_state(State.REMOUNT)
		State.REMOUNT:
			# the horse comes back out of the dark and he jumps on
			_horse_a = clampf(_state_time / 0.6, 0.0, 1.0)
			position.x = _rider.x
			if _state_time > 0.8:
				_horse_a = 1.0
				_armed = true
				_face_player()
				if hp == FURY_AT and not _fury_done:
					_fury_done = true
					_set_state(State.FURY)
					Sfx.play("roar", 1.1)
					level.hud.show_banner("THE PHANTOM RIDER IS FURIOUS!\nHis saber burns brighter. Watch out!", 2.6, 24)
				else:
					_next()
		State.FURY:
			_saber_ang = -1.5 + sin(_state_time * 12.0) * 0.2
			if int(_state_time * 10.0) % 3 == 0:
				level.shake(4.0, 0.1)
			if _state_time > 1.8:
				_queue.clear()
				_next()
		State.DEAD:
			_alpha = maxf(0.0, 1.0 - _state_time / 1.6)
			if _state_time > 1.8:
				defeated.emit()
				queue_free()
				return
	_check_player(p)


var _fury_done := false


func _set_state(s: int) -> void:
	state = s
	_state_time = 0.0
	_did = 0
	if s == State.WINDUP:
		_passes = 2 if is_furious() else 1


## The next attack: a round is a few attacks in a shuffled order, then a charge.
func _next() -> void:
	if _queue.is_empty():
		var round: Array = [State.WAVE, State.THROW, State.VANISH]
		if is_furious():
			round.append(State.STEEDS)
		for i in range(round.size() - 1, 0, -1):
			var j := _rng.randi_range(0, i)
			var tmp = round[i]
			round[i] = round[j]
			round[j] = tmp
		round.append(State.WINDUP)
		_queue = round
	var nxt: int = _queue.pop_front()
	# trot away from the skull a little first, so there's room to dodge
	if nxt in [State.WAVE, State.THROW, State.WINDUP] and absf(_player().global_position.x - position.x) < 5 * T:
		_pending = nxt
		_set_state(State.TROT)
	else:
		_set_state(nxt)


func _move_to_x() -> float:
	var px: float = _player().global_position.x
	var mid := (_left + _right) * 0.5
	# the side of the arena away from the skull
	return _left + 4 * T if px > mid else _right - 4 * T


func _face_player() -> void:
	var p := _player()
	if p:
		var d: float = p.global_position.x - position.x
		if absf(d) > 4.0:
			facing = signf(d)


## His sword hand and the saber's tip (world), matching Art.draw_rider.
func _saber_points() -> Array:
	var shoulder := Vector2(2, -84)
	var hand := shoulder + Vector2.from_angle(_saber_ang * 0.5 + 0.6) * 14.0
	var tip := hand + Vector2.from_angle(_saber_ang) * Art.SABER_LEN
	return [position + Vector2(hand.x * facing, hand.y), position + Vector2(tip.x * facing, tip.y)]


## Where his hand is (world), for the saber coming back.
func _hand() -> Vector2:
	return _saber_points()[0]


func _send_wave(is_high: bool) -> void:
	var w := PhantomShot.new()
	w.kind = "wave"
	w.high = is_high
	w.dir = facing
	w.speed = 340.0 * _m()
	w.is_solid = level.is_solid_at
	w.player = _player()
	w.position = Vector2(position.x + facing * 50.0, _floor_y)
	get_parent().add_child(w)
	Sfx.play("zap", 1.4)


func _throw_saber() -> void:
	_armed = false
	var p := _player()
	var s := PhantomShot.new()
	s.kind = "saber"
	s.speed = 420.0 * _m()
	s.is_solid = level.is_solid_at
	s.player = p
	s.floor_y = _floor_y
	s.home = _hand
	s.dir = facing
	s.position = Vector2(position.x + facing * 40.0, _floor_y - 26.0)
	# out past the skull, but not into the wall
	var tx: float = p.global_position.x + facing * 3 * T
	s.target_x = clampf(tx, _left + 40.0, _right - 40.0)
	s.done.connect(func():
		_armed = true
		_did = 2
		_state_time = 0.0)
	get_parent().add_child(s)
	Sfx.play("dash", 0.8)


func _send_steed(is_high: bool) -> void:
	var p := _player()
	var from_left: bool = p.global_position.x > (_left + _right) * 0.5
	var s := PhantomShot.new()
	s.kind = "steed"
	s.high = is_high
	s.dir = 1.0 if from_left else -1.0
	s.speed = 330.0 * _m()
	s.is_solid = level.is_solid_at
	s.player = p
	s.position = Vector2(_left + 40.0 if from_left else _right - 40.0, _floor_y)
	get_parent().add_child(s)
	Sfx.play("neigh", 1.3 if is_high else 1.1)


## VANISH: fade out, mark the floor under the skull, strike down on the mark.
func _do_vanish(p: Node2D, delta: float) -> void:
	var strikes := 2 if is_furious() else 1
	var warn := 0.75 / _m()
	var cycle := 0.5 + warn + 0.6
	var st := _state_time - _did * cycle
	if st < 0.5:
		_alpha = maxf(0.0, _alpha - delta * 3.0)
		if st < delta * 1.5:
			Sfx.play("vanish", 0.6)
	elif st < 0.5 + warn:
		if _mark_x == INF:
			_mark_x = clampf(p.global_position.x, _left + 40.0, _right - 40.0)
			Sfx.play("blink", 0.6)
	else:
		if not _struck:
			_struck = true
			# he's there: strike!
			position.x = _mark_x
			reset_physics_interpolation()
			facing = -facing if absf(p.global_position.x - _mark_x) < 1.0 else signf(p.global_position.x - _mark_x)
			_alpha = 1.0
			_strike = 1.0
			Sfx.play("zap", 0.9)
			level.shake(6.0, 0.25)
			var pd: Vector2 = p.global_position - Vector2(_mark_x, _floor_y)
			if absf(pd.x) < 56.0 + 10.0 and pd.y > -150.0:
				p.hurt()
		_saber_ang = lerpf(-1.6, 1.2, clampf((st - 0.5 - warn) / 0.15, 0.0, 1.0))
		if st > cycle:
			_mark_x = INF
			_struck = false
			_did += 1
			if _did >= strikes:
				_next()


# ---------------------------------------------------------------------
#  Touching him
# ---------------------------------------------------------------------
func _check_player(p: Node2D) -> void:
	if p.dead or state in [State.WAIT, State.INTRO, State.HURT, State.REMOUNT, State.FURY, State.DEAD]:
		return
	var pos: Vector2 = p.global_position
	if state == State.DISMOUNTED or state == State.CRASH:
		if state == State.DISMOUNTED and absf(pos.x - _rider.x) < 20.0 + 10.0 and pos.y > _rider.y - 48.0 - 13.0 \
				and pos.y < _rider.y and p.is_falling_onto(_rider.y - 26.0):
			_take_hit(p)
		return
	if _alpha < 0.6:
		return
	# the saber
	if _armed and (_saber_hot or state in [State.WAVE, State.THROW]):
		var sp := _saber_points()
		if _seg_dist(pos, sp[0], sp[1]) < 6.0 + 10.0:
			p.hurt()
			return
	# the horse and rider
	var on_horse := absf(pos.x - position.x) < 42.0 + 10.0 and pos.y > position.y - 58.0 - 13.0 and pos.y < position.y
	var on_rider := absf(pos.x - (position.x - facing * 4.0)) < 13.0 + 10.0 and pos.y > position.y - 110.0 - 13.0 \
		and pos.y <= position.y - 58.0 - 13.0
	if not on_horse and not on_rider:
		return
	if _grace > 0.0:
		return
	if p.is_falling_onto(position.y - 60.0 if on_horse else position.y - 100.0):
		# no good jumping on him while he's riding: he shrugs you off
		p.bounce()
		p.knockback(signf(pos.x - position.x + 0.01) * 360.0)
		Sfx.play("bounce", 0.7)
		_grace = 0.3
		return
	p.hurt()


static func _seg_dist(pt: Vector2, a: Vector2, b: Vector2) -> float:
	var ab := b - a
	var k := clampf((pt - a).dot(ab) / maxf(ab.length_squared(), 0.001), 0.0, 1.0)
	return pt.distance_to(a + ab * k)


## Skull Rain (a team skin's ability) beats a boss in one touch.
func smite(p: Node2D) -> void:
	if hp > 0 and state != State.DEAD:
		hp = 1
		_take_hit(p)


func _take_hit(p: Node2D) -> void:
	hp -= 1
	p.bounce()
	p.knockback(signf(p.global_position.x - _rider.x + 0.01) * 320.0)
	level.hud.set_boss_hp(hp)
	level.shake(8.0, 0.3)
	_queue.clear()
	_clear_projectiles()
	_armed = false
	if state != State.DISMOUNTED:
		_rider = position  # a pet or a train hit him while riding
		_horse_a = 0.0
	if hp <= 0:
		Sfx.play("win", 0.7)
		Sfx.play("vanish", 0.4)
		_set_state(State.DEAD)
		level.hud.hide_boss_bar()
		if level.darkness:
			level.darkness.lift = 0.7
	else:
		Sfx.play("boss_hit")
		_set_state(State.HURT)


func _clear_projectiles() -> void:
	for proj in get_tree().get_nodes_in_group("boss_projectile"):
		proj.queue_free()


## Back to waiting at full health (the level calls this when the skull respawns).
func reset() -> void:
	if state == State.DEAD:
		return
	hp = MAX_HP
	position = _home
	reset_physics_interpolation()
	facing = -1.0
	_queue.clear()
	_armed = true
	_horse_a = 1.0
	_alpha = 0.4
	_mark_x = INF
	_struck = false
	_fury_done = false
	_clear_projectiles()
	_set_state(State.WAIT)
	level.hud.hide_boss_bar()
	if level.darkness:
		level.darkness.lift = 0.0


func defeat_text() -> String:
	return "THE PHANTOM RIDER FADES AWAY!\nThe way out is open."


## Light for the Shadow Realm's darkness (darkness.gd): his saber.
func light() -> Vector3:
	if state == State.WAIT:
		return Vector3(position.x, position.y - 90.0, 40.0)
	if state in [State.DISMOUNTED, State.HURT, State.CRASH]:
		return Vector3(_rider.x, _rider.y - 30.0, 120.0)
	if state == State.DEAD:
		return Vector3(position.x, position.y - 60.0, 160.0 * _alpha)
	return Vector3(position.x, position.y - 70.0, maxf(60.0, 190.0 * _alpha))


# ---------------------------------------------------------------------
#  Drawing
# ---------------------------------------------------------------------
func _draw() -> void:
	var fury := 1.0 if is_furious() else 0.0
	# VANISH: the red mark on the floor
	if _mark_x != INF:
		var mx := _mark_x - position.x
		var pulse := 0.5 + 0.5 * sin(_t * 20.0)
		draw_rect(Rect2(mx - 56.0, -4, 112.0, 4), Color(Color("ff3030"), 0.5 + 0.4 * pulse))
		draw_line(Vector2(mx - 12, -22), Vector2(mx + 12, -2), Color("ff3030"), 4.0)
		draw_line(Vector2(mx + 12, -22), Vector2(mx - 12, -2), Color("ff3030"), 4.0)
	if _strike > 0.0:
		draw_rect(Rect2(-56.0, -150.0, 112.0, 150.0), Color(Art.SABER, 0.35 * _strike))
	var tint := Color(1, 1, 1, _alpha)
	if state == State.HURT:
		tint = Color(1, 0.5, 0.5, 1.0) if int(_t * 16.0) % 2 == 0 else Color.WHITE
	if state in [State.CRASH, State.DISMOUNTED, State.HURT, State.REMOUNT] or (state == State.DEAD and _horse_a < 0.5):
		_draw_unhorsed(tint, fury)
		return
	if _alpha < 0.05:
		# only his eyes in the dark
		var e := Vector2(facing * 4.0, -100.0)
		draw_rect(Rect2(e + Vector2(-4, 0), Vector2(3, 2)), Color("ff3030"))
		draw_rect(Rect2(e + Vector2(2, 0), Vector2(3, 2)), Color("ff3030"))
		return
	var rear := 0.0
	if state == State.WINDUP:
		rear = clampf(_state_time / 0.3, 0.0, 1.0)
	var gait := _t * (3.0 if state in [State.CHARGE] else (1.6 if state == State.TROT else 0.0))
	var hind := Vector2(-facing * 24.0, 0.0)
	draw_set_transform(hind, -0.32 * rear * facing, Vector2(facing, 1.0))
	var hd := Vector2(24.0, 0.0)
	Art.draw_horse(self, hd, gait, tint, false, rear)
	Art.draw_rider(self, hd + Vector2(-4, -54), _t, _saber_ang, _armed, tint, fury)
	draw_set_transform(Vector2.ZERO)


## Thrown off the horse: sitting on the floor, dazed, saber stuck in the floor.
func _draw_unhorsed(tint: Color, fury: float) -> void:
	var r := _rider - position
	if state == State.REMOUNT or state == State.CRASH:
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(facing, 1.0))
		Art.draw_horse(self, Vector2.ZERO, 0.0, Color(1, 1, 1, _horse_a * 0.9))
		draw_set_transform(Vector2.ZERO)
	if state == State.CRASH:
		draw_set_transform(r, _state_time * 10.0 * -facing, Vector2(facing, 1.0))
		Art.draw_rider(self, Vector2(0, 30), _t, -0.9, false, tint, fury)
		draw_set_transform(Vector2.ZERO)
		return
	draw_set_transform(r + Vector2(0, 0), 0.0, Vector2(facing, 1.0))
	Art.draw_rider(self, Vector2(0, -4), _t, -0.9, false, tint, fury)
	draw_set_transform(Vector2.ZERO)
	# his saber stuck in the floor next to him, flickering
	if state == State.DISMOUNTED:
		Art.draw_held_saber(self, r + Vector2(facing * 34.0, -48.0), PI * 0.5 - 0.15 * facing, 0.6)
		# dizzy stars
		for i in 3:
			var a := _t * 4.0 + i * TAU / 3.0
			var sp := r + Vector2(cos(a) * 16.0, -58.0 + sin(a) * 4.0)
			draw_rect(Rect2(sp - Vector2(2, 2), Vector2(4, 4)), Color("ffd166"))
		# a hint arrow: jump on him now!
		var bob := sin(_t * 6.0) * 4.0
		draw_colored_polygon(PackedVector2Array([r + Vector2(-8, -84 + bob), r + Vector2(8, -84 + bob),
			r + Vector2(0, -72 + bob)]), Color("ffd166"))


## The website picture: the rider on his horse.
static func draw_phantom_rider(ci: CanvasItem, c: Vector2, t: float, fury: float = 0.0) -> void:
	Art.draw_mounted(ci, c, t, -0.9, fury)
