extends Node2D
## FROSTFANG THE ICE DRAGON: the boss of the Shadow Realm's frozen lake
## (Shadow Realm level 20, Claude's design). Put `❄` on the floor of an arena
## with a wall at each end, about 32 tiles wide with the ceiling 12 tiles up.
##
## A big pale-blue dragon with ice crystals down his back, folded bat wings,
## a spiky tail and glowing cyan eyes. He sleeps curled up until the skull
## comes into his cave. Rounds of attacks in a shuffled order:
##   BREATH   - he rears back, then breathes fans of ice shards at the skull
##              (gaps between the shards: jump or slip through).
##   ICICLES  - he roars at the roof: blue marks on the floor, then icicles
##              crash down on them.
##   TAIL     - he turns his back and slams his tail down: ice shockwaves run
##              along the floor both ways (2 slams, angry 3).
##   DIVE     - he flies up under the roof, follows the skull, then dives down
##              onto it with a shockwave each way (angry: two dives).
##   BLIZZARD - (angry only) a freezing wind blows the skull away from him and
##              snowballs fly with it, low (jump them) and high (stay down).
##   FROZEN   - after every round his own frost catches up with him and he
##              freezes solid in a block of ice: the only time jumping on him
##              hurts him (any other time his icy back bounces you off, and
##              touching him hurts).
## 6 hits, ANGRY at 3 (purple eyes, faster). A hit clears his ice away. If
## the skull dies he goes back to sleep at full health. His glowing eyes and
## breath light up the dark, and he lifts the darkness a little for his fight.

signal defeated

const BossShockwave = preload("res://scripts/objects/boss_shockwave.gd")
const Shapes = preload("res://scripts/shapes.gd")

const BOSS_NAME := "FROSTFANG THE ICE DRAGON"
const MAP_CHAR := "❄"
const MAX_HP := 6
const ANGRY_AT := 3
const T := 32.0
const WALK_SPEED := 130.0
const FROZEN_TIME := 3.2
const SHARD_SPEED := 300.0
const ICICLE_SPEED := 760.0
const WIND := 140.0  # BLIZZARD: how hard the wind pushes (px/s sideways)
const SNOW_SPEED := 340.0
const LIFT := 0.45  # how much he lifts the darkness for his fight
const TOP := 78.0  # his back, over his feet
const ICE_TOP := 96.0  # the top of the ice block he freezes in
const ICE_BACK := 96.0  # how far it reaches behind him (his curled tail)...
const ICE_FRONT := 108.0  # ...and in front (his head)

const SCALE := Color("9ccbe8")
const SCALE_DARK := Color("4a7aa6")
const SCALE_LIGHT := Color("e4f6ff")
const BELLY := Color("cfe6f2")
const ICE := Color("bfe8ff")
const WING := Color("3a5f88")
const GLOW := Color("5ff2ff")
const GLOW_ANGRY := Color("c77dff")

enum State { WAIT, INTRO, WALK, BREATH, ICICLES, TAIL, DIVE, BLIZZARD, FROZEN, HURT, RAGE, DEAD }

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
var _count := 0
var _rng := RandomNumberGenerator.new()
var _grace := 0.0
var _rage_done := false
var _alpha := 1.0
var _lift := 0.0  # how high he flies (DIVE)
var _wings := 0.0  # 0 folded, 1 spread
var _marks: Array = []  # ICICLES: floor x of each mark
var _icicles: Array = []  # [x, y, speed]
var _shards: Array = []  # BREATH: [pos, vel]
var _snow: Array = []  # BLIZZARD: [pos, vel]
var _bits: Array = []  # ice chips and snow puffs: [pos, vel, life]
var _wind_dir := 0.0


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
	_rng.seed = 2744


func _player() -> Node2D:
	return level.player if level else null


func is_angry() -> bool:
	return hp <= ANGRY_AT


func _m() -> float:
	return [1.0, 1.05, 1.1, 1.22, 1.3, 1.4][clampi(MAX_HP - hp, 0, 5)]


func _glow() -> Color:
	return GLOW_ANGRY if is_angry() else GLOW


## Where his mouth is (breath comes out here).
func mouth() -> Vector2:
	return position + Vector2(facing * 104.0, -86.0 - _lift)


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
	var want_wings := 1.0 if state == State.DIVE and _lift > 4.0 else 0.0
	_wings = move_toward(_wings, want_wings, delta * 4.0)
	match state:
		State.WAIT:
			var px: float = p.global_position.x
			if not p.dead and not p.frozen and px > _left + 64.0 and px < _right - 64.0 \
					and absf(p.global_position.y - _floor_y) < 10 * T:
				_set_state(State.INTRO)
				_face_player()
				Sfx.play("roar", 0.55)
				level.shake(8.0, 0.7)
				level.hud.show_boss_bar(BOSS_NAME, MAX_HP)
				level.hud.show_banner("FROSTFANG THE ICE DRAGON\nWho woke me up? I'll freeze you solid!", 2.8, 22)
				if level.get("darkness"):
					level.darkness.lift = LIFT
		State.INTRO:
			_lift = maxf(0.0, sin(clampf(_state_time / 0.9, 0.0, 1.0) * PI) * 24.0)
			if _state_time > 2.4:
				_lift = 0.0
				_next()
		State.WALK:
			var dx := _walk_to_x() - position.x
			if absf(dx) > 4.0:
				facing = signf(dx)
				position.x += signf(dx) * minf(absf(dx), WALK_SPEED * m * delta)
			if absf(dx) <= 4.0 or _state_time > 1.6:
				_face_player()
				_set_state(_pending)
		State.BREATH:
			_breath_attack(p, m)
		State.ICICLES:
			_icicle_attack(p, m)
		State.TAIL:
			_tail_attack(p, m)
		State.DIVE:
			_dive_attack(p, m, delta)
		State.BLIZZARD:
			_blizzard_attack(p, delta)
		State.FROZEN:
			if _state_time > FROZEN_TIME * (0.85 if is_angry() else 1.0):
				Sfx.play("crumble", 1.3)
				Sfx.play("roar", 1.0)
				_chips(position + Vector2(0, -60), 14)
				_next()
		State.HURT:
			if _state_time > 1.0:
				_after_hit()
		State.RAGE:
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
	_update_icicles(p, delta)
	_update_shards(p, delta)
	_update_snow(p, delta)
	_update_bits(delta)
	_check_player(p)


func _after_hit() -> void:
	_face_player()
	if is_angry() and not _rage_done:
		_rage_done = true
		_set_state(State.RAGE)
		Sfx.play("roar", 0.45)
		level.hud.show_banner("FROSTFANG IS ANGRY!\nFaster ice... and a freezing BLIZZARD!", 2.6, 24)
	else:
		_next()


func _set_state(s: int) -> void:
	state = s
	_state_time = 0.0
	_did = 0
	_count = 0


## The next attack: a round is the attacks shuffled (the blizzard joins when
## he's angry), then he freezes himself solid.
func _next() -> void:
	if _queue.is_empty():
		var round: Array = [State.BREATH, State.ICICLES, State.TAIL, State.DIVE]
		if is_angry():
			round.append(State.BLIZZARD)
		for i in range(round.size() - 1, 0, -1):
			var j := _rng.randi_range(0, i)
			var tmp = round[i]
			round[i] = round[j]
			round[j] = tmp
		round.append(State.FROZEN)
		_queue = round
	var nxt: int = _queue.pop_front()
	if nxt == State.FROZEN:
		Sfx.play("zap", 0.5)
		level.hud.show_banner("FROSTFANG FROZE HIMSELF!\nJump on him!", 1.4, 22)
		_chips(position + Vector2(0, -60), 18)
	# step away from the skull first, so there's room to dodge
	if nxt in [State.BREATH, State.ICICLES, State.BLIZZARD] \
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
func _breath_attack(p: Node2D, m: float) -> void:
	var rear := 0.7 / m
	var gap := 0.5 / m
	var volleys := 4 if is_angry() else 3
	if _did == 0:
		_did = 1
		_face_player()
		Sfx.play("hiss", 0.6)
	if _state_time < rear:
		return
	var k := int((_state_time - rear) / gap)
	if k < volleys and k >= _count:
		_count = k + 1
		var from := mouth()
		var aim: Vector2 = (p.global_position + Vector2(0, -6) - from)
		var a := aim.angle()
		# keep the fan pointing roughly forwards (never straight back over his head)
		var off := (0.12 if k % 2 == 0 else -0.12)
		for i in 5:
			var ang := a + (i - 2) * 0.2 + off
			_shards.append([from, Vector2.from_angle(ang) * SHARD_SPEED * m])
		Sfx.play("whoosh", 1.4)
	if _state_time > rear + volleys * gap + 0.4:
		_next()


func _icicle_attack(p: Node2D, m: float) -> void:
	var warn := 1.1 / m
	if _did == 0:
		_did = 1
		_marks.clear()
		var n := 7 if is_angry() else 5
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
		Sfx.play("roar", 0.8)
		level.shake(5.0, 0.4)
		level.hud.show_banner("ICICLES!", 1.0, 22)
	if _did == 1 and _state_time > warn:
		_did = 2
		for x in _marks:
			_icicles.append([x, _top_y + 4.0 - _rng.randf_range(0.0, 50.0), 200.0])
		Sfx.play("crumble", 1.4)
	if _did == 2 and _state_time > warn + 0.3:
		_marks.clear()
	if _state_time > warn + 1.3:
		_next()


func _update_icicles(p: Node2D, delta: float) -> void:
	for i in range(_icicles.size() - 1, -1, -1):
		var ic: Array = _icicles[i]
		ic[2] = minf(ICICLE_SPEED, ic[2] + 1800.0 * delta)
		ic[1] += ic[2] * delta
		var tip := Vector2(ic[0], ic[1])
		if not p.dead and absf(p.global_position.x - tip.x) < 18.0 \
				and p.global_position.y > tip.y - 40.0 and p.global_position.y < tip.y + 14.0:
			p.hurt()
		if ic[1] >= _floor_y - 4.0:
			_icicles.remove_at(i)
			_chips(Vector2(ic[0], _floor_y - 6.0), 8)
			Sfx.play("crumble", 1.2)


func _tail_attack(p: Node2D, m: float) -> void:
	var slams := 3 if is_angry() else 2
	var wind := 0.55 / m
	var cycle := wind + 0.45
	if _did == 0:
		_did = 1
		# turn the tail towards the skull
		facing = -1.0 if p.global_position.x > position.x else 1.0
	var k := int(_state_time / cycle)
	if k >= slams:
		if _state_time > slams * cycle + 0.3:
			_face_player()
			_next()
		return
	var st := _state_time - k * cycle
	if st >= wind and _count <= k:
		_count = k + 1
		var tip := position + Vector2(-facing * 118.0, -6.0)
		tip.x = clampf(tip.x, _left + 20.0, _right - 20.0)
		Sfx.play("slam", 0.7)
		level.shake(7.0, 0.3)
		_chips(Vector2(tip.x, _floor_y - 6.0), 10)
		for d in [-1.0, 1.0]:
			_shockwave(tip.x + d * 20.0, d)


func _dive_attack(p: Node2D, m: float, delta: float) -> void:
	var dives := 2 if is_angry() else 1
	var up := 0.8
	var hunt := 1.1 / m
	var shake := 0.35
	var high := maxf(3.0 * T, _floor_y - _top_y - 4.5 * T)
	var cycle := up + hunt + shake + 0.35 + 0.5
	var k := int(_state_time / cycle)
	if k >= dives:
		_lift = 0.0
		if _state_time > dives * cycle:
			_next()
		return
	var st := _state_time - k * cycle
	if st < up:
		if _did != k * 4 + 1:
			_did = k * 4 + 1
			Sfx.play("whoosh", 0.6)
		_lift = lerpf(_lift, high, minf(1.0, delta * 5.0))
	elif st < up + hunt:
		_lift = high + sin(_t * 5.0) * 6.0
		var tx := clampf(p.global_position.x, _left + 70.0, _right - 70.0)
		var dx := tx - position.x
		if absf(dx) > 2.0:
			facing = signf(dx)
		position.x = move_toward(position.x, tx, 300.0 * m * delta)
	elif st < up + hunt + shake:
		_lift = high + sin(_t * 60.0) * 3.0
	elif st < up + hunt + shake + 0.35:
		_lift = maxf(0.0, _lift - 1500.0 * delta)
		if _lift <= 0.0 and _did != k * 4 + 3:
			_did = k * 4 + 3
			Sfx.play("slam", 0.5)
			Sfx.play("crumble", 0.8)
			level.shake(10.0, 0.4)
			_chips(Vector2(position.x, _floor_y - 6.0), 16)
			for d in [-1.0, 1.0]:
				_shockwave(position.x + d * 70.0, d)
	else:
		_lift = 0.0


func _blizzard_attack(p: Node2D, delta: float) -> void:
	var dur := 3.6
	if _did == 0:
		_did = 1
		_face_player()
		_wind_dir = facing
		Sfx.play("roar", 0.7)
		level.hud.show_banner("BLIZZARD!", 1.2, 22)
	if _state_time > 0.4 and _state_time < dur and not p.dead and not p.frozen:
		p.drift.x += _wind_dir * WIND
	# snowballs flying with the wind: low ones to jump, high ones to stay under
	if _state_time > 0.6 and _state_time < dur and int((_state_time - 0.6) / 0.55) >= _count:
		_count += 1
		var low := _count % 2 == 1
		var y := _floor_y - (16.0 if low else 84.0)
		var x := position.x + _wind_dir * 70.0
		_snow.append([Vector2(x, y), Vector2(_wind_dir * SNOW_SPEED, 0.0)])
		Sfx.play("whoosh", 1.2)
	if _state_time > dur + 0.5:
		_wind_dir = 0.0
		_next()


func _update_shards(p: Node2D, delta: float) -> void:
	for i in range(_shards.size() - 1, -1, -1):
		var s: Array = _shards[i]
		s[0] += s[1] * delta
		var pos: Vector2 = s[0]
		if not p.dead and p.global_position.distance_to(pos) < 7.0 + 11.0:
			p.hurt()
		if level.is_solid_at(pos) or pos.x < _left - 40.0 or pos.x > _right + 40.0 or pos.y > _floor_y + 10.0 \
				or pos.y < _top_y - 20.0:
			_shards.remove_at(i)
			_chips(pos, 3)


func _update_snow(p: Node2D, delta: float) -> void:
	for i in range(_snow.size() - 1, -1, -1):
		var s: Array = _snow[i]
		s[0] += s[1] * delta
		var pos: Vector2 = s[0]
		if not p.dead and p.global_position.distance_to(pos) < 10.0 + 11.0:
			p.hurt()
		if level.is_solid_at(pos) or pos.x < _left - 20.0 or pos.x > _right + 20.0:
			_snow.remove_at(i)
			_chips(pos, 5)


func _shockwave(x: float, d: float) -> void:
	var w := BossShockwave.new()
	w.dir = d
	w.tint = _glow()
	w.life = 2.2
	w.is_solid = level.is_solid_at
	w.position = Vector2(x, _floor_y)
	get_parent().add_child(w)


func _chips(at: Vector2, n: int) -> void:
	for i in n:
		_bits.append([at, Vector2(_rng.randf_range(-150, 150), _rng.randf_range(-220, -40)), 0.6])


func _update_bits(delta: float) -> void:
	for i in range(_bits.size() - 1, -1, -1):
		var d: Array = _bits[i]
		d[2] -= delta
		d[1].y += 700.0 * delta
		d[0] += d[1] * delta
		if d[2] <= 0.0:
			_bits.remove_at(i)


# ---------------------------------------------------------------------
#  Touching him
# ---------------------------------------------------------------------
func _check_player(p: Node2D) -> void:
	if p.dead or state in [State.WAIT, State.INTRO, State.HURT, State.RAGE, State.DEAD]:
		return
	var pos: Vector2 = p.global_position
	var feet := position.y - _lift
	var frozen := state == State.FROZEN
	var top := feet - (ICE_TOP if frozen else TOP)
	var dx := pos.x - position.x
	var reach := 62.0
	if frozen:
		reach = ICE_FRONT if dx * facing > 0.0 else ICE_BACK
	var hit_body := absf(dx) < reach + 10.0 and pos.y > top - 14.0 and pos.y < feet + 6.0
	# his head and neck stick out the way he faces
	var head := mouth() + Vector2(-facing * 14.0, 0)
	var hit_head := not frozen and pos.distance_to(head) < 26.0
	if not hit_body and not hit_head:
		return
	if frozen:
		if p.is_falling_onto(top + 16.0):
			_take_hit(p)
		elif hit_body and pos.y > top + 10.0:
			# the ice block is a wall: push the skull out sideways, no harm
			p.knockback(signf(dx + 0.01) * 220.0)
		return
	if _grace > 0.0:
		return
	if hit_body and p.is_falling_onto(top + 18.0):
		# his icy back bounces you off
		p.bounce()
		p.knockback(signf(dx + 0.01) * 360.0)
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
	_chips(position + Vector2(0, -70), 20)
	Sfx.play("crumble", 1.5)
	if hp <= 0:
		Sfx.play("win", 0.7)
		_set_state(State.DEAD)
		level.hud.hide_boss_bar()
		if level.get("darkness"):
			level.darkness.lift = 0.7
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
	_icicles.clear()
	_shards.clear()
	_snow.clear()
	_wind_dir = 0.0
	_lift = 0.0


## Back to sleep at full health (the level calls this when the skull respawns).
func reset() -> void:
	if state == State.DEAD:
		return
	hp = MAX_HP
	position = _home
	reset_physics_interpolation()
	facing = -1.0
	_queue.clear()
	_rage_done = false
	_alpha = 1.0
	_wings = 0.0
	_clear_projectiles()
	_set_state(State.WAIT)
	level.hud.hide_boss_bar()
	if level.get("darkness"):
		level.darkness.lift = 0.0


func defeat_text() -> String:
	return "FROSTFANG MELTS AWAY!\nThe ice is breaking. The way out is open."


## Light for the Shadow Realm's darkness (darkness.gd): his glowing eyes...
func light() -> Vector3:
	var eye := mouth() + Vector2(-facing * 20.0, -6.0)
	if state == State.WAIT:
		return Vector3(position.x, position.y - 40.0, 60.0)
	return Vector3(eye.x, eye.y, 170.0 * _alpha)


## ...and his icicle marks, shards and snowballs.
func lights() -> Array:
	var out := []
	for x in _marks:
		out.append(Vector3(x, _floor_y - 10.0, 60.0))
	for ic in _icicles:
		out.append(Vector3(ic[0], ic[1] - 20.0, 50.0))
	var n := 0
	for s in _shards:
		n += 1
		if n % 2 == 0:
			out.append(Vector3(s[0].x, s[0].y, 40.0))
	for s in _snow:
		out.append(Vector3(s[0].x, s[0].y, 50.0))
	if state == State.FROZEN:
		out.append(Vector3(position.x, position.y - 50.0, 130.0))
	return out


# ---------------------------------------------------------------------
#  Drawing
# ---------------------------------------------------------------------
func _draw() -> void:
	var o := -position
	var glow := _glow()
	var pulse := 0.5 + 0.5 * sin(_t * 18.0)
	# icicle marks on the floor
	for x in _marks:
		var mx: float = x + o.x
		draw_rect(Rect2(mx - 14.0, _floor_y + o.y - 4.0, 28.0, 4.0), Color(glow, 0.45 + 0.45 * pulse))
		draw_arc(Vector2(mx, _floor_y + o.y - 2.0), 9.0 + pulse * 6.0, PI, TAU, 12, Color(glow, 0.6), 2.0)
		draw_icicle(self, Vector2(mx, _top_y + o.y + 2.0), 0.6 + 0.1 * pulse)
	for ic in _icicles:
		draw_icicle(self, Vector2(ic[0], ic[1]) + o - Vector2(0, 44.0), 1.0)
	if state == State.DEAD:
		_draw_melting(o)
		return
	var tint := Color(1, 1, 1, _alpha)
	if state == State.HURT:
		tint = Color(1, 0.5, 0.5, 1.0) if int(_t * 16.0) % 2 == 0 else Color.WHITE
	var pose := 0
	if state == State.WAIT:
		pose = 3
	elif state == State.BREATH and _state_time < 0.7 / _m():
		pose = 1
	elif state == State.BREATH or state == State.ICICLES or state == State.BLIZZARD:
		pose = 2
	elif state == State.TAIL:
		pose = 4
	elif state == State.FROZEN:
		pose = 5
	# the blizzard's wind streaks
	if state == State.BLIZZARD and _wind_dir != 0.0:
		for i in 12:
			var y := _floor_y - 20.0 - fmod(i * 37.0, 300.0)
			var x := fmod(_t * 600.0 * _wind_dir + i * 211.0, _right - _left)
			if x < 0.0:
				x += _right - _left
			var sx := _left + x
			draw_line(Vector2(sx, y) + o, Vector2(sx - _wind_dir * 40.0, y) + o, Color(SCALE_LIGHT, 0.35), 2.0)
	draw_frostfang(self, Vector2(0, -_lift), facing, _t, pose, is_angry(), tint, _wings)
	if state == State.BREATH and _state_time < 0.7 / _m():
		# the cold gathering in his mouth
		var mp := mouth() + o
		Shapes.disc(self, mp, 6.0 + pulse * 5.0, Color(glow, 0.5))
		Shapes.disc(self, mp, 4.0, Color(1, 1, 1, 0.9))
	if state == State.FROZEN:
		_draw_ice_block(o)
	for s in _shards:
		draw_shard(self, (s[0] as Vector2) + o, (s[1] as Vector2).angle())
	for s in _snow:
		var sp: Vector2 = (s[0] as Vector2) + o
		Shapes.disc(self, sp, 11.0, SCALE_DARK)
		Shapes.disc(self, sp + Vector2(-1, -1), 9.5, SCALE_LIGHT)
		draw_rect(Rect2(sp + Vector2(-4, -5), Vector2(3, 3)), Color.WHITE)
	for d in _bits:
		var dp: Vector2 = (d[0] as Vector2) + o
		draw_rect(Rect2(dp - Vector2(2, 2), Vector2(4, 4)), Color(ICE, clampf(d[2] / 0.6, 0.0, 1.0)))
	if state == State.WAIT:
		# little "Z"s while he sleeps
		for i in 3:
			var k := fmod(_t * 0.6 + i / 3.0, 1.0)
			var zp := Vector2(facing * 70.0 + k * 20.0, -70.0 - k * 50.0)
			var zc := Color(glow, 0.7 * (1.0 - k))
			var s := 5.0 + k * 4.0
			draw_polyline(PackedVector2Array([zp + Vector2(-s, -s), zp + Vector2(s, -s), zp + Vector2(-s, s),
				zp + Vector2(s, s)]), zc, 2.0)


func _draw_ice_block(o: Vector2) -> void:
	var k := clampf(_state_time / 0.3, 0.0, 1.0)
	var h := ICE_TOP * k
	var r := Rect2(Vector2(-ICE_BACK if facing > 0.0 else -ICE_FRONT, -h), Vector2(ICE_BACK + ICE_FRONT, h))
	draw_rect(r, Color(ICE, 0.35))
	draw_rect(r, Color(SCALE_LIGHT, 0.8), false, 3.0)
	# shine streaks and cracks
	draw_line(Vector2(-60, -h + 10), Vector2(-40, -h + 40), Color(1, 1, 1, 0.6), 3.0)
	draw_line(Vector2(-50, -h + 8), Vector2(-36, -h + 26), Color(1, 1, 1, 0.4), 2.0)
	if hp < MAX_HP:
		var c := Color(1, 1, 1, 0.5)
		draw_polyline(PackedVector2Array([Vector2(30, -h), Vector2(22, -h + 20), Vector2(36, -h + 36), Vector2(26, -h + 60)]), c, 2.0)
	# frosty top edge
	for i in 9:
		var x := r.position.x + 4.0 + i * (r.size.x - 28.0) / 8.0
		draw_colored_polygon(PackedVector2Array([Vector2(x, -h), Vector2(x + 10, -h - 8), Vector2(x + 20, -h)]),
			Color(SCALE_LIGHT, 0.7))


## Frostfang, feet at `c`. pose: 0 standing, 1 rearing back (breath coming),
## 2 roaring/breathing (mouth open), 3 asleep (curled up, eyes shut),
## 4 tail up (about to slam), 5 frozen (curled up like asleep, eyes open).
## wings: 0 folded, 1 spread (flying).
static func draw_frostfang(ci: CanvasItem, c: Vector2, facing: float, t: float, pose: int = 0,
		angry: bool = false, tint: Color = Color.WHITE, wings: float = 0.0) -> void:
	var glow := GLOW_ANGRY if angry else GLOW
	var a := tint.a
	var f := facing
	var sc := Color(SCALE * tint, a)
	var dk := Color(SCALE_DARK * tint, a)
	var lt := Color(SCALE_LIGHT * tint, a)
	var bl := Color(BELLY * tint, a)
	var wg := Color(WING * tint, a)
	var sleep := pose == 3 or pose == 5
	var drop := 14.0 if sleep else 0.0
	var breathe := 0.0 if pose == 5 else sin(t * (1.5 if sleep else 3.0)) * 2.0
	var P := func(x: float, y: float) -> Vector2:
		return c + Vector2(x * f, y + drop)
	# far wing (behind the body)
	var w := wings
	var wing_root: Vector2 = P.call(-4.0, -64.0)
	var far_tip: Vector2 = P.call(-30.0 + w * 10.0, -110.0 - w * 40.0 + sin(t * 9.0) * 14.0 * w)
	ci.draw_colored_polygon(PackedVector2Array([wing_root, far_tip, P.call(-60.0 - w * 30.0, -70.0 - w * 20.0)]),
		Color(wg.darkened(0.3), a))
	# tail: a curve of shrinking segments with ice spikes
	var tail_up := 1.0 if pose == 4 else 0.0
	var prev: Vector2 = P.call(-46.0, -40.0)
	for i in 8:
		var k := (i + 1) / 8.0
		var tx := -46.0 - k * 74.0
		var ty := -40.0 + k * 36.0 - tail_up * sin(k * PI) * 50.0 + sin(t * 2.0 + k * 3.0) * 4.0
		if sleep:
			tx = -46.0 - sin(k * 2.6) * 40.0
			ty = -14.0 + k * 10.0
		var pt: Vector2 = P.call(tx, ty)
		ci.draw_line(prev, pt, dk, 18.0 * (1.0 - k * 0.7) + 4.0)
		ci.draw_line(prev, pt, sc, 14.0 * (1.0 - k * 0.7) + 2.0)
		if i % 2 == 1:
			var n := (pt - prev).normalized().orthogonal() * (-1.0 if f > 0 else 1.0)
			ci.draw_colored_polygon(PackedVector2Array([pt - (pt - prev) * 0.4, pt + n * 12.0, pt]), lt)
		prev = pt
	# tail tip: an ice crystal
	ci.draw_colored_polygon(PackedVector2Array([prev + Vector2(-6, 0), prev + Vector2(0, -12), prev + Vector2(6, 0),
		prev + Vector2(0, 8)]), Color(glow, a * 0.9))
	# legs (back pair darker)
	if not sleep:
		for lx in [-34.0, 24.0]:
			ci.draw_rect(Rect2(P.call(lx - 4.0, -30.0) - Vector2(8, 0), Vector2(16, 30)), Color(dk.darkened(0.2), a))
		for lx in [-24.0, 36.0]:
			var lp: Vector2 = P.call(lx, -30.0)
			ci.draw_rect(Rect2(lp - Vector2(9, 0), Vector2(18, 30)), dk)
			ci.draw_rect(Rect2(lp + Vector2(-8, 2), Vector2(14, 22)), sc)
			# claws
			for k in 3:
				var cx: Vector2 = lp + Vector2((-6.0 + k * 6.0) * f + f * 4.0, 30.0)
				ci.draw_colored_polygon(PackedVector2Array([cx + Vector2(-2, 0), cx + Vector2(f * 6.0, 0), cx + Vector2(0, -5)]), lt)
	# body: a big oval
	var body: Vector2 = P.call(0.0, -50.0 + breathe * 0.5)
	var pts := PackedVector2Array()
	for i in 22:
		var ang := TAU * i / 22.0
		pts.append(body + Vector2(cos(ang) * 60.0, sin(ang) * (32.0 + breathe)))
	ci.draw_colored_polygon(pts, dk)
	var inner := PackedVector2Array()
	for p in pts:
		inner.append(body + (p - body) * 0.9 + Vector2(0, -2))
	ci.draw_colored_polygon(inner, sc)
	# belly plates
	for i in 5:
		var bx := -30.0 + i * 15.0
		var bp: Vector2 = P.call(bx, -30.0 + breathe * 0.5)
		ci.draw_rect(Rect2(bp - Vector2(6, 4), Vector2(12, 8)), bl)
	# ice crystals down his back
	for i in 6:
		var sx := -44.0 + i * 16.0
		var h := 20.0 if i % 2 == 0 else 14.0
		var base: Vector2 = P.call(sx, -78.0 + absf(sx) * 0.12 + breathe * 0.5)
		ci.draw_colored_polygon(PackedVector2Array([base + Vector2(-6, 4), base + Vector2(0, -h), base + Vector2(6, 4)]),
			Color(ICE * tint, a))
		ci.draw_line(base + Vector2(-1, 0), base + Vector2(0, -h + 4), Color(1, 1, 1, a * 0.7), 1.5)
	# near wing
	var near_tip: Vector2 = P.call(10.0 + w * 20.0, -104.0 - w * 52.0 + sin(t * 9.0 + 0.5) * 16.0 * w)
	var near_back: Vector2 = P.call(-44.0 - w * 40.0, -64.0 - w * 26.0)
	ci.draw_colored_polygon(PackedVector2Array([P.call(6.0, -66.0), near_tip, near_back]), wg)
	ci.draw_line(P.call(6.0, -66.0), near_tip, lt, 3.0)
	ci.draw_line(near_tip, (near_tip + near_back) * 0.5 + Vector2(0, 6), Color(lt, a * 0.6), 2.0)
	# neck and head
	var rear := -10.0 if pose == 1 else 0.0
	var neck_base: Vector2 = P.call(44.0, -60.0)
	var head: Vector2 = P.call(80.0 + rear, -88.0 + breathe * 0.4)
	if sleep:
		head = P.call(70.0, -30.0)
	ci.draw_line(neck_base, head, dk, 26.0)
	ci.draw_line(neck_base, head, sc, 20.0)
	ci.draw_line(neck_base + Vector2(f * 4.0, 8.0), head + Vector2(f * 2.0, 10.0), bl, 6.0)
	# the head: a wedge snout
	var open := 0.0
	if pose == 2:
		open = 10.0 + sin(t * 20.0) * 2.0
	var hp_ := func(x: float, y: float) -> Vector2:
		return head + Vector2(x * f, y)
	var top_jaw := PackedVector2Array([hp_.call(-16.0, -14.0), hp_.call(6.0, -16.0), hp_.call(30.0, -6.0 - open * 0.3),
		hp_.call(30.0, 2.0 - open * 0.3), hp_.call(-14.0, 6.0)])
	var low_jaw := PackedVector2Array([hp_.call(-12.0, 4.0), hp_.call(26.0, 4.0 + open), hp_.call(22.0, 10.0 + open),
		hp_.call(-10.0, 12.0)])
	if open > 0.0:
		ci.draw_colored_polygon(PackedVector2Array([hp_.call(-8.0, 2.0), hp_.call(28.0, 1.0 - open * 0.3),
			hp_.call(24.0, 6.0 + open)]), Color(0.05, 0.1, 0.2, a))
		Shapes.disc(ci, hp_.call(16.0, 4.0 + open * 0.3), 5.0, Color(glow, a * 0.8))
	ci.draw_colored_polygon(low_jaw, dk)
	ci.draw_colored_polygon(top_jaw, sc)
	# teeth
	for k in 3:
		var tp: Vector2 = hp_.call(10.0 + k * 7.0, 2.0 - open * 0.3)
		ci.draw_colored_polygon(PackedVector2Array([tp, tp + Vector2(f * 4.0, 0), tp + Vector2(f * 2.0, 5)]), lt)
	# horns: two ice horns swept back
	for k in 2:
		var hb: Vector2 = hp_.call(-8.0 - k * 6.0, -14.0)
		ci.draw_colored_polygon(PackedVector2Array([hb, hb + Vector2(-f * 22.0, -14.0 + k * 6.0), hb + Vector2(f * 6.0, 0)]),
			Color(ICE * tint, a))
	# nostril and eye
	ci.draw_rect(Rect2(hp_.call(24.0, -6.0) - Vector2(2, 1), Vector2(4, 3)), Color(0.05, 0.1, 0.2, a))
	var ep: Vector2 = hp_.call(0.0, -6.0)
	if pose == 3:
		ci.draw_line(ep + Vector2(-5, 0), ep + Vector2(5, 1), Color(0.05, 0.1, 0.2, a), 2.0)
	else:
		Shapes.disc(ci, ep, 8.0, Color(glow, a * 0.3))
		Shapes.disc(ci, ep, 5.0, Color(glow, a))
		ci.draw_rect(Rect2(ep - Vector2(1, 3), Vector2(2, 6)), Color(0.05, 0.1, 0.2, a))
		if angry:
			ci.draw_line(ep + Vector2(-f * 8.0, -10.0), ep + Vector2(f * 8.0, -6.0), Color(dk.darkened(0.4), a), 3.0)
	# frosty breath puffs from the nose
	if not sleep and pose != 2:
		var k := fmod(t * 0.8, 1.0)
		Shapes.disc(ci, hp_.call(34.0 + k * 14.0, -6.0 - k * 10.0), 3.0 + k * 4.0, Color(1, 1, 1, a * 0.3 * (1.0 - k)))


## An icicle hanging point down, its base at `c`.
static func draw_icicle(ci: CanvasItem, c: Vector2, s: float = 1.0) -> void:
	ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-9, 0) * s, c + Vector2(9, 0) * s, c + Vector2(0, 44) * s]),
		ICE)
	ci.draw_line(c + Vector2(-3, 4) * s, c + Vector2(-1, 30) * s, Color(1, 1, 1, 0.7), 2.0)


## An ice shard flying at angle `ang`.
static func draw_shard(ci: CanvasItem, c: Vector2, ang: float) -> void:
	var d := Vector2.from_angle(ang)
	var n := d.orthogonal()
	ci.draw_colored_polygon(PackedVector2Array([c + d * 12.0, c + n * 4.0, c - d * 8.0, c - n * 4.0]), ICE)
	ci.draw_line(c - d * 6.0, c + d * 10.0, Color(1, 1, 1, 0.8), 1.5)


## Beaten: he melts into a puddle with a few ice chunks.
func _draw_melting(o: Vector2) -> void:
	var k := clampf(_state_time / 1.2, 0.0, 1.0)
	var squash := 1.0 - k * 0.85
	draw_set_transform(Vector2(0, 0), 0.0, Vector2(1.0, squash))
	draw_frostfang(self, Vector2.ZERO, facing, _t, 3, is_angry(), Color(1, 1, 1, _alpha))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	var pw := 40.0 + k * 90.0
	draw_rect(Rect2(Vector2(-pw, -4.0), Vector2(pw * 2.0, 4.0)), Color(GLOW, 0.5 * _alpha))
	for i in 5:
		var ip := Vector2(-60.0 + i * 30.0, -8.0 - (i % 2) * 6.0)
		draw_colored_polygon(PackedVector2Array([ip + Vector2(-7, 6), ip + Vector2(0, -8), ip + Vector2(7, 6)]),
			Color(ICE, _alpha * k))
