extends Node2D
## LUNOX THE MOON GOLEM: the boss of the moon (level 110, Claude's
## design: elias asked for a boss there and left the rest to me). Put `☾` on
## the floor of an arena with a wall at each end, about 32 tiles wide with the
## ceiling 12+ tiles up. The level's low gravity is part of the fight: the
## skull floats over his shockwaves and through his rings.
##
## A giant round moon rock with craters, glowing green eyes, a crown of green
## crystals and two big rock fists that float beside him. Rounds of four
## attacks in a shuffled order, then he runs out of moon power:
##   METEORS - green marks on the floor, then meteors crash down on them.
##   FIST    - a fist rises over the skull and follows it, shakes, then slams
##             down and sends shockwaves along the floor (2 slams, angry 3).
##   LEAP    - he crouches and jumps sky high, landing near the skull with a
##             shockwave each way (angry: two leaps).
##   ORBIT   - a ring of moon rocks spins round him and spreads out, then comes
##             back. Go through the gap (or float over the ring).
##   BLACK   - (angry only) a black moon over his head pulls the skull towards
##             him and spits little rocks at it. Run the other way!
##   RECHARGE - after every round he sits down, fists on the floor, eyes dim:
##             the only time jumping on him hurts him (any other time his rocky
##             head bounces you off, and touching him hurts).
## 6 hits, ANGRY at 3. A hit clears his rocks away. If the skull dies he goes
## back to waiting at full health.

signal defeated

const BossShockwave = preload("res://scripts/objects/boss_shockwave.gd")
const Shapes = preload("res://scripts/shapes.gd")

const BOSS_NAME := "LUNOX THE MOON GOLEM"
const MAP_CHAR := "☾"
const MAX_HP := 6
const ANGRY_AT := 3
const T := 32.0
const BODY_R := 46.0  # the boulder's radius
const BODY_Y := -58.0  # its centre over his feet
const FIST_R := 22.0
const WALK_SPEED := 120.0
const RECHARGE_TIME := 3.2
const METEOR_SPEED := 820.0
const ROCK_R := 12.0
const PULL := 150.0  # BLACK: how hard the black moon pulls (px/s sideways)

const ROCK := Color("9a9fb0")
const ROCK_DARK := Color("5a5f72")
const ROCK_LIGHT := Color("d2d6e2")
const GLOW := Color("6dff9a")
const GLOW_ANGRY := Color("ff7a3a")

enum State { WAIT, INTRO, WALK, METEORS, FIST, LEAP, ORBIT, BLACK, RECHARGE, HURT, ANGRY, DEAD }

var level: Node2D
var hp := MAX_HP
var state := State.WAIT
var facing := -1.0

var _state_time := 0.0
var _t := 0.0
var _floor_y := 0.0
var _top_y := 0.0
var _left := 0.0
var _right := 0.0
var _home := Vector2.ZERO
var _queue: Array = []
var _pending := -1
var _did := 0
var _count := 0  # slams / leaps done in this attack
var _rng := RandomNumberGenerator.new()
var _grace := 0.0
var _angry_done := false
var _alpha := 1.0
var _lift := 0.0  # how high he is off the floor (LEAP)
var _leap_from := 0.0
var _leap_to := 0.0
var _fists: Array = [Vector2.ZERO, Vector2.ZERO]
var _fist_hot := [false, false]
var _which := 0  # FIST: the fist doing the slamming
var _marks: Array = []  # METEORS: floor x of each mark
var _meteors: Array = []  # [x, y] falling
var _ring: Array = []  # ORBIT: angles of the rocks
var _ring_r := 0.0
var _shots: Array = []  # BLACK: [pos, vel]
var _dust: Array = []  # little bits of moon dust: [pos, vel, life]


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
	_top_y = _floor_y - T
	while _top_y > 0.0 and not level.is_solid_at(Vector2(position.x, _top_y - 16.0)):
		_top_y -= T
	_home = position
	_rng.seed = 110
	for i in 2:
		_fists[i] = _fist_home(i)


func _player() -> Node2D:
	return level.player if level else null


func is_angry() -> bool:
	return hp <= ANGRY_AT


func _m() -> float:
	return [1.0, 1.05, 1.1, 1.22, 1.3, 1.4][clampi(MAX_HP - hp, 0, 5)]


func _body() -> Vector2:
	return position + Vector2(0, BODY_Y - _lift)


func _fist_home(i: int) -> Vector2:
	var side := -1.0 if i == 0 else 1.0
	if state == State.RECHARGE or state == State.WAIT:
		return position + Vector2(side * 66.0, -FIST_R)
	return position + Vector2(side * 70.0, -62.0 - _lift + sin(_t * 2.5 + i * 2.0) * 6.0)


# ---------------------------------------------------------------------
#  Brain
# ---------------------------------------------------------------------
func _physics_process(delta: float) -> void:
	_t += delta
	_state_time += delta
	_grace = maxf(0.0, _grace - delta)
	queue_redraw()
	var p := _player()
	if p == null:
		return
	var m := _m()
	_fist_hot = [false, false]
	match state:
		State.WAIT:
			var px: float = p.global_position.x
			if not p.dead and not p.frozen and px > _left + 64.0 and px < _right - 64.0 \
					and absf(p.global_position.y - _floor_y) < 10 * T:
				_set_state(State.INTRO)
				_face_player()
				Sfx.play("roar", 0.6)
				level.shake(8.0, 0.6)
				level.hud.show_boss_bar(BOSS_NAME, MAX_HP)
				level.hud.show_banner("LUNOX THE MOON GOLEM\nWho dares to walk on MY moon?", 2.8, 22)
		State.INTRO:
			_lift = maxf(0.0, sin(clampf(_state_time / 0.8, 0.0, 1.0) * PI) * 30.0)
			if _state_time > 2.4:
				_lift = 0.0
				_next()
		State.WALK:
			var dx := _walk_to_x() - position.x
			if absf(dx) > 4.0:
				facing = signf(dx)
				position.x += signf(dx) * minf(absf(dx), WALK_SPEED * m * delta)
			if absf(dx) <= 4.0 or _state_time > 1.5:
				_face_player()
				_set_state(_pending)
		State.METEORS:
			_meteor_attack(p, m)
		State.FIST:
			_fist_attack(p, m, delta)
		State.LEAP:
			_leap_attack(p, m)
		State.ORBIT:
			_orbit_attack(m, delta)
		State.BLACK:
			_black_attack(p, delta)
		State.RECHARGE:
			if _state_time > RECHARGE_TIME * (0.85 if is_angry() else 1.0):
				Sfx.play("roar", 1.1)
				_next()
		State.HURT:
			if _state_time > 1.0:
				_after_hit()
		State.ANGRY:
			if int(_state_time * 10.0) % 3 == 0:
				level.shake(4.0, 0.1)
			if _state_time > 1.8:
				_queue.clear()
				_next()
		State.DEAD:
			_alpha = maxf(0.0, 1.0 - maxf(0.0, _state_time - 0.8) / 1.2)
			if _state_time > 2.1:
				defeated.emit()
				queue_free()
				return
	# fists drift home when they're not busy
	for i in 2:
		if state != State.FIST or i != _which:
			_fists[i] = (_fists[i] as Vector2).lerp(_fist_home(i), minf(1.0, delta * 8.0))
	_update_meteors(p, delta)
	_update_shots(p, delta)
	_update_dust(delta)
	_check_player(p)


func _after_hit() -> void:
	_face_player()
	if is_angry() and not _angry_done:
		_angry_done = true
		_set_state(State.ANGRY)
		Sfx.play("roar", 0.5)
		level.hud.show_banner("LUNOX IS ANGRY!\nFaster fists, more meteors... and a BLACK MOON!", 2.6, 24)
	else:
		_next()


func _set_state(s: int) -> void:
	state = s
	_state_time = 0.0
	_did = 0
	_count = 0


## The next attack: a round is the attacks shuffled (the black moon joins
## when he's angry), then he sits down to recharge.
func _next() -> void:
	if _queue.is_empty():
		var round: Array = [State.METEORS, State.FIST, State.LEAP, State.ORBIT]
		if is_angry():
			round.append(State.BLACK)
		for i in range(round.size() - 1, 0, -1):
			var j := _rng.randi_range(0, i)
			var tmp = round[i]
			round[i] = round[j]
			round[j] = tmp
		round.append(State.RECHARGE)
		_queue = round
	var nxt: int = _queue.pop_front()
	if nxt == State.RECHARGE:
		Sfx.play("slam", 0.6)
		level.shake(5.0, 0.3)
	# step away from the skull a little first, so there's room to dodge
	if nxt in [State.METEORS, State.ORBIT, State.BLACK, State.RECHARGE] \
			and absf(_player().global_position.x - position.x) < 6 * T:
		_pending = nxt
		_set_state(State.WALK)
	else:
		_set_state(nxt)


func _walk_to_x() -> float:
	var px: float = _player().global_position.x
	var mid := (_left + _right) * 0.5
	return _left + 4 * T if px > mid else _right - 4 * T


func _face_player() -> void:
	var p := _player()
	if p:
		facing = 1.0 if p.global_position.x > position.x else -1.0


# ---------------------------------------------------------------------
#  Attacks
# ---------------------------------------------------------------------
func _meteor_attack(p: Node2D, m: float) -> void:
	var warn := 1.1 / m
	if _did == 0:
		_did = 1
		_marks.clear()
		var n := 6 if is_angry() else 4
		_marks.append(clampf(p.global_position.x, _left + 24.0, _right - 24.0))
		var tries := 0
		while _marks.size() < n and tries < 60:
			tries += 1
			var x := _rng.randf_range(_left + 24.0, _right - 24.0)
			var ok := true
			for mx in _marks:
				if absf(x - mx) < 2.5 * T:
					ok = false
			if ok:
				_marks.append(x)
		Sfx.play("blink", 0.4)
		level.hud.show_banner("METEOR SHOWER!", 1.0, 22)
	if _did == 1 and _state_time > warn:
		_did = 2
		for x in _marks:
			_meteors.append([x, _top_y + 8.0 - _rng.randf_range(0.0, 60.0)])
		Sfx.play("whoosh", 0.5)
	if _did == 2 and _state_time > warn + 0.25:
		_marks.clear()
	if _state_time > warn + 1.3:
		_next()


func _update_meteors(p: Node2D, delta: float) -> void:
	for i in range(_meteors.size() - 1, -1, -1):
		var mt: Array = _meteors[i]
		mt[1] += METEOR_SPEED * delta
		var pos := Vector2(mt[0], mt[1])
		if not p.dead and p.global_position.distance_to(pos) < ROCK_R + 4.0 + 12.0:
			p.hurt()
		if mt[1] >= _floor_y - 14.0:
			_meteors.remove_at(i)
			_puff(Vector2(mt[0], _floor_y - 4.0), 8)
			level.shake(3.0, 0.12)
			Sfx.play("crumble", 0.9)


func _fist_attack(p: Node2D, m: float, delta: float) -> void:
	var slams := 3 if is_angry() else 2
	var track := 1.0 / m
	var cycle := track + 0.3 + 0.45 + 0.45
	var k := int(_state_time / cycle)
	var st := _state_time - k * cycle
	if k >= slams:
		if _state_time > slams * cycle + 0.2:
			_next()
		return
	if k != _count:
		_count = k
		_which = 1 - _which
		_did = 0
	var f: Vector2 = _fists[_which]
	var high := _floor_y - 7.5 * T
	if st < track:
		# rise over the skull and follow it
		var tx := clampf(p.global_position.x, _left + 30.0, _right - 30.0)
		f.x = move_toward(f.x, tx, 320.0 * m * delta)
		f.y = move_toward(f.y, high, 500.0 * delta)
		if _did == 0:
			_did = 1
			Sfx.play("whoosh", 0.7)
	elif st < track + 0.3:
		# shaking: get ready to slam
		f.y = high + sin(_t * 60.0) * 2.0
	elif st < track + 0.75:
		f.y = minf(_floor_y - FIST_R, f.y + 1300.0 * delta)
		_fist_hot[_which] = true
		if f.y >= _floor_y - FIST_R and _did == 1:
			_did = 2
			Sfx.play("slam", 0.8)
			level.shake(8.0, 0.3)
			_puff(Vector2(f.x, _floor_y - 4.0), 10)
			for d in [-1.0, 1.0]:
				_shockwave(f.x + d * 26.0, d)
	_fists[_which] = f
	if st < track + 0.75:
		_fist_hot[_which] = true


func _leap_attack(p: Node2D, m: float) -> void:
	var leaps := 2 if is_angry() else 1
	var crouch := 0.55 / m
	var air := 1.25 / m
	var cycle := crouch + air + 0.5
	var k := int(_state_time / cycle)
	var st := _state_time - k * cycle
	if k >= leaps:
		_lift = 0.0
		if _state_time > leaps * cycle:
			_next()
		return
	if st < crouch:
		_lift = 0.0
		_face_player()
		if _did != k * 3 + 1:
			_did = k * 3 + 1
	elif st < crouch + air:
		if _did == k * 3 + 1:
			_did = k * 3 + 2
			_leap_from = position.x
			var tx: float = p.global_position.x + p.velocity.x * 0.3
			_leap_to = clampf(tx, _left + BODY_R + 8.0, _right - BODY_R - 8.0)
			Sfx.play("jump", 0.5)
		var a := (st - crouch) / air
		position.x = lerpf(_leap_from, _leap_to, a)
		_lift = sin(a * PI) * 8.0 * T
	else:
		if _did == k * 3 + 2:
			_did = k * 3 + 3
			_lift = 0.0
			position.x = _leap_to
			Sfx.play("slam", 0.5)
			Sfx.play("crumble", 0.6)
			level.shake(10.0, 0.4)
			_puff(Vector2(position.x, _floor_y - 4.0), 16)
			for d in [-1.0, 1.0]:
				_shockwave(position.x + d * (BODY_R + 6.0), d)


func _orbit_attack(m: float, delta: float) -> void:
	var grow := 2.0
	var hold := 0.6
	var back := 1.5
	var big := 7.0 * T
	if _did == 0:
		_did = 1
		_ring.clear()
		var n := 12
		var gap := _rng.randi_range(0, n - 1)
		for i in n:
			if i == gap or i == (gap + 1) % n:
				continue
			_ring.append(TAU * i / n)
		Sfx.play("whoosh", 0.4)
	var spin := (1.5 if not is_angry() else 2.1) * m
	for i in _ring.size():
		_ring[i] = float(_ring[i]) + spin * delta * facing
	if _state_time < grow:
		_ring_r = lerpf(BODY_R + 20.0, big, _state_time / grow)
	elif _state_time < grow + hold:
		_ring_r = big
	elif _state_time < grow + hold + back:
		_ring_r = lerpf(big, BODY_R + 20.0, (_state_time - grow - hold) / back)
	else:
		_ring.clear()
		_next()


func _black_attack(p: Node2D, delta: float) -> void:
	var dur := 3.4
	var orb := _black_pos()
	if _did == 0:
		_did = 1
		Sfx.play("roar", 0.4)
		level.hud.show_banner("BLACK MOON!", 1.2, 22)
	if _state_time > 0.5 and _state_time < dur and not p.dead and not p.frozen:
		var dx: float = position.x - p.global_position.x
		if absf(dx) > 8.0:
			p.drift.x += signf(dx) * PULL
	# little rocks spat at the skull
	if _state_time > 0.8 and _state_time < dur and int((_state_time - 0.8) / 0.7) >= _count:
		_count += 1
		var v: Vector2 = (p.global_position - orb).normalized() * 230.0
		_shots.append([orb, v])
		Sfx.play("blink", 0.6)
	if _state_time > dur + 0.4:
		_next()


func _black_pos() -> Vector2:
	return position + Vector2(0, BODY_Y - BODY_R - 70.0)


func _update_shots(p: Node2D, delta: float) -> void:
	for i in range(_shots.size() - 1, -1, -1):
		var s: Array = _shots[i]
		s[0] += s[1] * delta
		var pos: Vector2 = s[0]
		if not p.dead and p.global_position.distance_to(pos) < 8.0 + 12.0:
			p.hurt()
		if level.is_solid_at(pos) or pos.x < _left - 40.0 or pos.x > _right + 40.0 or pos.y > _floor_y + 20.0:
			_shots.remove_at(i)
			_puff(pos, 4)


func _shockwave(x: float, d: float) -> void:
	var w := BossShockwave.new()
	w.dir = d
	w.tint = GLOW
	w.life = 2.2
	w.is_solid = level.is_solid_at
	w.position = Vector2(x, _floor_y)
	get_parent().add_child(w)


func _puff(at: Vector2, n: int) -> void:
	for i in n:
		_dust.append([at, Vector2(_rng.randf_range(-140, 140), _rng.randf_range(-180, -40)), 0.6])


func _update_dust(delta: float) -> void:
	for i in range(_dust.size() - 1, -1, -1):
		var d: Array = _dust[i]
		d[2] -= delta
		d[1].y += 300.0 * delta
		d[0] += d[1] * delta
		if d[2] <= 0.0:
			_dust.remove_at(i)


# ---------------------------------------------------------------------
#  Touching him (and his fists and rings)
# ---------------------------------------------------------------------
func _check_player(p: Node2D) -> void:
	if p.dead or state in [State.WAIT, State.INTRO, State.HURT, State.ANGRY, State.DEAD]:
		return
	var pos: Vector2 = p.global_position
	# the ring of moon rocks
	for a in _ring:
		var rp := _body() + Vector2(cos(a), sin(a)) * _ring_r
		if pos.distance_to(rp) < ROCK_R + 11.0:
			p.hurt()
			return
	# the black moon itself
	if state == State.BLACK and pos.distance_to(_black_pos()) < 30.0:
		p.hurt()
		return
	# his fists
	if state != State.RECHARGE:
		for i in 2:
			if pos.distance_to(_fists[i]) < FIST_R + 10.0:
				p.hurt()
				return
	# his body
	var c := _body()
	var r := BODY_R - (8.0 if state == State.RECHARGE else 0.0)
	var cy := c.y + (10.0 if state == State.RECHARGE else 0.0)
	var d := pos - Vector2(c.x, cy)
	if d.length() > r + 12.0 and not (absf(d.x) < 30.0 and pos.y > cy and pos.y < position.y - _lift + 4.0):
		return
	var top := cy - r
	if state == State.RECHARGE:
		if p.is_falling_onto(top + 16.0):
			_take_hit(p)
		return
	if _grace > 0.0:
		return
	if p.is_falling_onto(top + 18.0):
		# his rocky head bounces you off
		p.bounce()
		p.knockback(signf(pos.x - c.x + 0.01) * 360.0)
		Sfx.play("bounce", 0.6)
		_grace = 0.3
		return
	p.hurt()


## Skull Rain (a team skin's ability) beats a boss in one touch.
func smite(p: Node2D) -> void:
	if hp > 0 and state != State.DEAD:
		hp = 1
		_take_hit(p)


func _take_hit(p: Node2D) -> void:
	hp -= 1
	p.bounce()
	p.knockback(signf(p.global_position.x - position.x + 0.01) * 320.0)
	level.hud.set_boss_hp(hp)
	level.shake(8.0, 0.3)
	_queue.clear()
	_clear_projectiles()
	_puff(_body() + Vector2(0, -BODY_R), 12)
	if hp <= 0:
		Sfx.play("win", 0.7)
		Sfx.play("crumble", 0.4)
		_set_state(State.DEAD)
		level.hud.hide_boss_bar()
	else:
		Sfx.play("boss_hit")
		_set_state(State.HURT)


func _clear_projectiles() -> void:
	for proj in get_tree().get_nodes_in_group("boss_projectile"):
		if proj.has_method("poof"):
			proj.poof()
		else:
			proj.queue_free()
	_marks.clear()
	_meteors.clear()
	_ring.clear()
	_shots.clear()
	_lift = 0.0


## Back to waiting at full health (the level calls this when the skull respawns).
func reset() -> void:
	if state == State.DEAD:
		return
	hp = MAX_HP
	position = _home
	reset_physics_interpolation()
	facing = -1.0
	_queue.clear()
	_angry_done = false
	_alpha = 1.0
	_clear_projectiles()
	_set_state(State.WAIT)
	for i in 2:
		_fists[i] = _fist_home(i)
	level.hud.hide_boss_bar()


func defeat_text() -> String:
	return "LUNOX CRUMBLES INTO MOON DUST!\nThe way out is open."


# ---------------------------------------------------------------------
#  Drawing
# ---------------------------------------------------------------------
func _draw() -> void:
	var o := -position
	var glow := GLOW_ANGRY if is_angry() else GLOW
	var pulse := 0.5 + 0.5 * sin(_t * 18.0)
	# meteor marks on the floor
	for x in _marks:
		var mx: float = x + o.x
		draw_rect(Rect2(mx - 16.0, _floor_y + o.y - 4.0, 32.0, 4.0), Color(glow, 0.45 + 0.45 * pulse))
		draw_arc(Vector2(mx, _floor_y + o.y - 2.0), 10.0 + pulse * 6.0, PI, TAU, 12, Color(glow, 0.6), 2.0)
		draw_colored_polygon(PackedVector2Array([Vector2(mx - 7, -40 + pulse * 5.0 + _floor_y + o.y),
			Vector2(mx + 7, -40 + pulse * 5.0 + _floor_y + o.y), Vector2(mx, -28 + pulse * 5.0 + _floor_y + o.y)]), glow)
	# falling meteors with fiery tails
	for mt in _meteors:
		var mp := Vector2(mt[0], mt[1]) + o
		draw_colored_polygon(PackedVector2Array([mp + Vector2(-9, 0), mp + Vector2(9, 0), mp + Vector2(0, -60)]),
			Color(glow, 0.45))
		draw_meteor(self, mp, ROCK_R + 4.0, _t)
	if state == State.DEAD:
		_draw_crumbling(o)
		return
	var tint := Color(1, 1, 1, _alpha)
	if state == State.HURT:
		tint = Color(1, 0.5, 0.5, 1.0) if int(_t * 16.0) % 2 == 0 else Color.WHITE
	var pose := 0
	if state == State.RECHARGE:
		pose = 2
	elif state == State.LEAP and _lift < 1.0:
		pose = 1
	# the black moon
	if state == State.BLACK:
		var bp := _black_pos() + o
		var grow := clampf(_state_time / 0.5, 0.0, 1.0)
		for k in 4:
			draw_arc(bp, (26.0 + k * 12.0) * grow, _t * 3.0 + k, _t * 3.0 + k + 4.4, 20, Color(glow, 0.25 - k * 0.05), 4.0)
		Shapes.disc(self, bp, 22.0 * grow, Color(0.02, 0.0, 0.06))
		draw_arc(bp, 22.0 * grow, 0.0, TAU, 24, Color(glow, 0.8), 2.0)
	draw_lunox(self, Vector2(0, -_lift), facing, _t, pose, is_angry(), tint)
	# fists
	for i in 2:
		var hot: bool = _fist_hot[i] and state == State.FIST
		draw_fist(self, (_fists[i] as Vector2) + o, -1.0 if i == 0 else 1.0, _t, is_angry(), tint, hot)
	# the ring
	for a in _ring:
		var rp := _body() + Vector2(cos(a), sin(a)) * _ring_r + o
		draw_meteor(self, rp, ROCK_R, _t + a)
	for s in _shots:
		draw_meteor(self, (s[0] as Vector2) + o, 8.0, _t)
	for d in _dust:
		var dp: Vector2 = (d[0] as Vector2) + o
		draw_rect(Rect2(dp - Vector2(2, 2), Vector2(4, 4)), Color(ROCK_LIGHT, clampf(d[2] / 0.6, 0.0, 1.0)))
	if state == State.RECHARGE:
		# little "low power" sparks over his crown
		for i in 3:
			var sp := Vector2(-20 + i * 20, BODY_Y - BODY_R - 18.0 - fmod(_t * 30.0 + i * 9.0, 24.0) + 10.0)
			draw_rect(Rect2(sp - Vector2(2, 2), Vector2(4, 4)), Color(glow, 0.7))


## Lunox's boulder body, feet at `c`. pose: 0 standing, 1 crouching (about to
## leap), 2 sitting down to recharge (eyes dim, lower).
static func draw_lunox(ci: CanvasItem, c: Vector2, facing: float, t: float, pose: int = 0, angry: bool = false,
		tint: Color = Color.WHITE) -> void:
	var glow := GLOW_ANGRY if angry else GLOW
	var squash := 1.0
	var drop := 0.0
	if pose == 1:
		squash = 0.86
		drop = 6.0
	elif pose == 2:
		squash = 0.82
		drop = 12.0
	var a := tint.a
	var body := c + Vector2(0, BODY_Y + drop + (BODY_R - BODY_R * squash))
	# stubby rock legs
	if pose != 2:
		for s in [-1.0, 1.0]:
			ci.draw_rect(Rect2(c + Vector2(s * 22.0 - 10.0, -18.0), Vector2(20, 18)), Color(ROCK_DARK * tint, a))
			ci.draw_rect(Rect2(c + Vector2(s * 22.0 - 13.0, -6.0), Vector2(26, 6)), Color(ROCK * tint, a))
	# the boulder: a lumpy circle
	var pts := PackedVector2Array()
	for i in 20:
		var ang := TAU * i / 20.0
		var r := BODY_R * (1.0 + 0.06 * sin(ang * 3.0 + 1.0) + 0.04 * sin(ang * 5.0))
		pts.append(body + Vector2(cos(ang) * r, sin(ang) * r * squash))
	ci.draw_colored_polygon(pts, Color(ROCK_DARK * tint, a))
	var inner := PackedVector2Array()
	for p in pts:
		inner.append(body + (p - body) * 0.9 + Vector2(-3, -3))
	ci.draw_colored_polygon(inner, Color(ROCK * tint, a))
	# a light rim at the top left
	ci.draw_arc(body + Vector2(-4, -4), BODY_R * 0.78, PI * 1.05, PI * 1.6, 10, Color(ROCK_LIGHT * tint, a * 0.8), 4.0)
	# craters
	for cr in [Vector2(-26, -18), Vector2(24, 20), Vector2(-14, 26), Vector2(30, -12)]:
		var cp: Vector2 = body + Vector2(cr.x, cr.y * squash)
		Shapes.disc(ci, cp, 7.0, Color(ROCK_DARK * tint, a))
		ci.draw_arc(cp + Vector2(1, 1), 7.0, 0.2, 1.8, 6, Color(ROCK_LIGHT * tint, a * 0.7), 2.0)
	# the crack across his belly, glowing with moon power
	var power := 0.35 + 0.15 * sin(t * 3.0) if pose == 2 else 0.85 + 0.15 * sin(t * 6.0)
	var k := body + Vector2(0, 24.0 * squash)
	ci.draw_polyline(PackedVector2Array([k + Vector2(-24, -2), k + Vector2(-10, 4), k + Vector2(0, -3), k + Vector2(12, 4),
		k + Vector2(24, -1)]), Color(glow, a * power), 3.0)
	# a crown of green crystals
	var top := body + Vector2(0, -BODY_R * squash + 4.0)
	for i in 3:
		var x := (i - 1) * 16.0
		var h := 22.0 if i == 1 else 15.0
		ci.draw_colored_polygon(PackedVector2Array([top + Vector2(x - 7, 2), top + Vector2(x, -h), top + Vector2(x + 7, 2)]),
			Color(glow.darkened(0.2), a))
		ci.draw_line(top + Vector2(x - 1, -2), top + Vector2(x, -h + 4), Color(1, 1, 1, a * 0.7), 2.0)
	# the face: two deep eye craters with glowing eyes, looking the way he faces
	var look := facing * 6.0
	for s in [-1.0, 1.0]:
		var ep := body + Vector2(s * 15.0 + look, -8.0 * squash)
		Shapes.disc(ci, ep, 10.0, Color(0.1, 0.1, 0.16, a))
		var eye := 5.5 if pose != 2 else 3.0
		Shapes.disc(ci, ep + Vector2(facing * 2.0, 0), eye + 3.0, Color(glow, a * 0.3 * power))
		Shapes.disc(ci, ep + Vector2(facing * 2.0, 0), eye, Color(glow, a * power))
		if angry and pose != 2:
			# angry brows
			ci.draw_line(ep + Vector2(-10 * s, -14), ep + Vector2(9 * s, -9), Color(ROCK_DARK.darkened(0.4) * tint, a), 4.0)
	# a craggy mouth
	var mp := body + Vector2(look, 12.0 * squash)
	if pose == 2:
		ci.draw_line(mp + Vector2(-8, 0), mp + Vector2(8, 0), Color(0.1, 0.1, 0.16, a), 3.0)
	else:
		ci.draw_colored_polygon(PackedVector2Array([mp + Vector2(-12, -3), mp + Vector2(12, -3), mp + Vector2(6, 6),
			mp + Vector2(-6, 6)]), Color(0.1, 0.1, 0.16, a))
		ci.draw_rect(Rect2(mp + Vector2(-8, -3), Vector2(4, 4)), Color(ROCK_LIGHT * tint, a))
		ci.draw_rect(Rect2(mp + Vector2(4, -3), Vector2(4, 4)), Color(ROCK_LIGHT * tint, a))


## One of Lunox's floating rock fists. side: -1 left, 1 right. hot = slamming.
static func draw_fist(ci: CanvasItem, c: Vector2, side: float, t: float, angry: bool = false,
		tint: Color = Color.WHITE, hot: bool = false) -> void:
	var glow := GLOW_ANGRY if angry else GLOW
	var a := tint.a
	if hot:
		Shapes.disc(ci, c, FIST_R + 8.0, Color(glow, a * 0.25))
	Shapes.disc(ci, c, FIST_R, Color(ROCK_DARK * tint, a))
	Shapes.disc(ci, c + Vector2(-2, -2), FIST_R - 3.0, Color(ROCK * tint, a))
	# knuckles
	for i in 4:
		var kp := c + Vector2(-12.0 + i * 8.0, -FIST_R + 6.0)
		Shapes.disc(ci, kp, 5.0, Color(ROCK_LIGHT * tint, a))
		Shapes.disc(ci, kp + Vector2(0, 2), 4.0, Color(ROCK * tint, a))
	# thumb
	Shapes.disc(ci, c + Vector2(-side * 16.0, 4.0), 7.0, Color(ROCK * tint, a))
	# a glowing crack
	ci.draw_line(c + Vector2(-8, 6), c + Vector2(2, 10), Color(glow, a * 0.8), 2.0)
	ci.draw_line(c + Vector2(2, 10), c + Vector2(10, 5), Color(glow, a * 0.8), 2.0)


## A moon rock (meteors, the ring, the black moon's spit).
static func draw_meteor(ci: CanvasItem, c: Vector2, r: float, t: float) -> void:
	Shapes.disc(ci, c, r, ROCK_DARK)
	Shapes.disc(ci, c + Vector2(-1.5, -1.5), r * 0.8, ROCK)
	Shapes.disc(ci, c + Vector2(r * 0.3, r * 0.2), r * 0.28, ROCK_DARK)
	ci.draw_rect(Rect2(c + Vector2(-r * 0.5, -r * 0.6), Vector2(3, 2)), ROCK_LIGHT)


## Beaten: he cracks and falls apart into moon rocks.
func _draw_crumbling(o: Vector2) -> void:
	var k := clampf(_state_time / 0.8, 0.0, 1.0)
	var base := _home.x
	for i in 10:
		var a := float(i) * 0.63
		var start := Vector2(sin(a * 3.0) * 24.0, BODY_Y + cos(a * 2.0) * 30.0)
		var end := Vector2(sin(a * 2.1) * 70.0, -10.0 - (i % 3) * 6.0)
		var pt := start.lerp(end, k)
		var r := 10.0 + (i % 4) * 3.0
		draw_meteor(self, pt, r, _t)
	var glow := GLOW_ANGRY if is_angry() else GLOW
	Shapes.disc(self, Vector2(0, BODY_Y), 30.0 * (1.0 - k), Color(glow, 0.5 * _alpha))
