extends Node2D
## CAPTAIN ZORB THE SPACE PIRATE: the boss of space (level 120, Claude's
## design). Put `☠` on the floor of an arena with a wall at each end, about
## 32 tiles wide with the ceiling 12+ tiles up.
##
## A little green alien in a pirate hat and an eye patch, flying a flying
## saucer with a cannon underneath. He guards the rocket fuel the skull needs
## to get home. Rounds of four attacks in a shuffled order:
##   CANNON    - star cannonballs lobbed at the skull; they burst where they land.
##   BEAM      - a zap beam shines down under the saucer (a thin line first),
##               and the saucer follows the skull. Keep running!
##   MINES     - space mines drop onto the floor, blink, and blow up.
##   ANCHOR    - he flies across the arena with his anchor swinging low on its
##               chain: jump over it.
##   BROADSIDE - (angry only) from one side of the arena he fires rows of
##               laser bolts, low ones (jump) and high ones (stay down).
##   OVERHEAT  - after every round the saucer's engine overheats: it drops to
##               the floor, smoking, and the dome pops open. The only time
##               jumping on him hurts him (any other time his dome bounces you
##               off, and touching the saucer hurts).
## 6 hits, ANGRY at 3. A hit clears his shots away. If the skull dies he goes
## back to waiting at full health.

signal defeated

const Shapes = preload("res://scripts/shapes.gd")

const BOSS_NAME := "CAPTAIN ZORB"
const MAP_CHAR := "☠"
const MAX_HP := 6
const ANGRY_AT := 3
const T := 32.0
const HOVER := 6.5 * T  # the saucer's middle over the floor while flying
const LOW := 22.0  # ...and when it's down on the floor
const RIM := 62.0  # half the saucer's width
const OVERHEAT_TIME := 3.2
const BALL_R := 10.0
const BOOM_R := 44.0
const MINE_FUSE := 1.7
const BOLT_SPEED := 430.0
const ANCHOR_LEN := HOVER - 36.0

const HULL := Color("9aa6c8")
const HULL_DARK := Color("4f5a7a")
const HULL_LIGHT := Color("dfe6ff")
const DOME := Color("8ff3ff")
const SKIN := Color("7ddc5a")
const SKIN_DARK := Color("3f8f2e")
const HAT := Color("1c1a26")
const LIGHTS := [Color("ff5a5a"), Color("ffd166"), Color("5ef2c2"), Color("c77dff")]
const ZAP := Color("6dff9a")
const ZAP_ANGRY := Color("ff7a3a")

enum State { WAIT, INTRO, MOVE, CANNON, BEAM, MINES, ANCHOR, BROADSIDE, OVERHEAT, LIFT, HURT, ANGRY, DEAD }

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
var _pos := Vector2.ZERO  # the saucer's middle (world)
var _queue: Array = []
var _pending := -1
var _did := 0
var _count := 0
var _rng := RandomNumberGenerator.new()
var _grace := 0.0
var _angry_done := false
var _alpha := 1.0
var _move_from := Vector2.ZERO
var _move_to := Vector2.ZERO
var _move_time := 1.0
var _beam_on := false
var _anchor := 0.0  # swing angle
var _anchor_len_k := 0.0  # 0 = pulled up, 1 = all the way down
var _balls: Array = []  # [pos, vel]
var _booms: Array = []  # [pos, life]
var _mines: Array = []  # [pos, vel y, fuse]
var _bolts: Array = []  # [pos, vel]
var _smoke: Array = []  # [pos, vel, life]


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
	_rng.seed = 120
	_pos = Vector2(position.x, _floor_y - LOW)
	position = _pos


func _player() -> Node2D:
	return level.player if level else null


func is_angry() -> bool:
	return hp <= ANGRY_AT


func _m() -> float:
	return [1.0, 1.05, 1.1, 1.22, 1.3, 1.4][clampi(MAX_HP - hp, 0, 5)]


func _glow() -> Color:
	return ZAP_ANGRY if is_angry() else ZAP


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
	_beam_on = false
	match state:
		State.WAIT:
			var px: float = p.global_position.x
			if not p.dead and not p.frozen and px > _left + 64.0 and px < _right - 64.0 \
					and absf(p.global_position.y - _floor_y) < 10 * T:
				_set_state(State.INTRO)
				_face_player()
				Sfx.play("zap", 0.7)
				level.hud.show_boss_bar(BOSS_NAME, MAX_HP)
				level.hud.show_banner("CAPTAIN ZORB THE SPACE PIRATE\nARR! This rocket fuel be MINE!", 2.8, 22)
		State.INTRO:
			# the saucer takes off
			var k := clampf(_state_time / 1.6, 0.0, 1.0)
			_pos.y = lerpf(_floor_y - LOW, _floor_y - HOVER, k * k * (3.0 - 2.0 * k))
			if _state_time > 2.6:
				_next()
		State.MOVE:
			var k := clampf(_state_time / _move_time, 0.0, 1.0)
			_pos = _move_from.lerp(_move_to, k * k * (3.0 - 2.0 * k))
			if k >= 1.0:
				_face_player()
				_set_state(_pending)
		State.CANNON:
			_cannon_attack(p, m)
		State.BEAM:
			_beam_attack(p, m, delta)
		State.MINES:
			_mine_attack(m)
		State.ANCHOR:
			_anchor_attack(m, delta)
		State.BROADSIDE:
			_broadside_attack(m)
		State.OVERHEAT:
			# it sputters down, drifting half way towards the skull
			var fall := clampf(_state_time / 0.8, 0.0, 1.0)
			_pos.y = lerpf(_move_from.y, _floor_y - LOW, fall * fall)
			_pos.x = lerpf(_move_from.x, _move_to.x, fall * (2.0 - fall))
			if _did == 0 and fall >= 1.0:
				_did = 1
				Sfx.play("slam", 0.7)
				level.shake(6.0, 0.3)
				_puff(Vector2(_pos.x, _floor_y - 6.0), 10)
			if int(_t * 10.0) % 2 == 0:
				_smoke.append([_pos + Vector2(_rng.randf_range(-30, 30), -10), Vector2(_rng.randf_range(-20, 20), -60), 1.0])
			if _state_time > OVERHEAT_TIME * (0.85 if is_angry() else 1.0) + 0.5:
				_set_state(State.LIFT)
				Sfx.play("zap", 1.2)
		State.LIFT:
			var k := clampf(_state_time / 0.9, 0.0, 1.0)
			_pos.y = lerpf(_floor_y - LOW, _floor_y - HOVER, k * k * (3.0 - 2.0 * k))
			if k >= 1.0:
				_next()
		State.HURT:
			if _state_time > 1.0:
				_after_hit()
		State.ANGRY:
			if int(_state_time * 10.0) % 3 == 0:
				level.shake(3.0, 0.1)
			if _state_time > 1.8:
				_queue.clear()
				_set_state(State.LIFT)
		State.DEAD:
			# he zooms off into space
			_pos += Vector2(facing * 60.0, -260.0) * delta * clampf(_state_time, 0.0, 2.0)
			_alpha = maxf(0.0, 1.0 - maxf(0.0, _state_time - 1.2) / 0.9)
			if _state_time > 2.2:
				defeated.emit()
				queue_free()
				return
	position = _pos  # the node follows the saucer (pets and Thomas's train aim at it)
	_update_balls(p, delta)
	_update_mines(p, delta)
	_update_bolts(p, delta)
	_update_booms(p, delta)
	_update_smoke(delta)
	_check_player(p)


func _after_hit() -> void:
	_face_player()
	if is_angry() and not _angry_done:
		_angry_done = true
		_set_state(State.ANGRY)
		Sfx.play("roar", 1.4)
		level.hud.show_banner("ZORB IS ANGRY!\nFULL SPEED AHEAD, ME HEARTIES!", 2.6, 24)
	else:
		_set_state(State.LIFT)


func _set_state(s: int) -> void:
	state = s
	_state_time = 0.0
	_did = 0
	_count = 0


## The next attack: a round is the attacks shuffled (the broadside joins when
## he's angry), then the engine overheats.
func _next() -> void:
	if _queue.is_empty():
		var round: Array = [State.CANNON, State.BEAM, State.MINES, State.ANCHOR]
		if is_angry():
			round.append(State.BROADSIDE)
		for i in range(round.size() - 1, 0, -1):
			var j := _rng.randi_range(0, i)
			var tmp = round[i]
			round[i] = round[j]
			round[j] = tmp
		round.append(State.OVERHEAT)
		_queue = round
	var nxt: int = _queue.pop_front()
	if nxt == State.OVERHEAT:
		Sfx.play("crumble", 1.5)
		level.hud.show_banner("OVERHEATED! Jump on him!", 1.4, 22)
		_move_from = _pos
		var half := lerpf(_pos.x, _player().global_position.x, 0.5)
		_move_to = Vector2(clampf(half, _left + RIM + 8.0, _right - RIM - 8.0), _floor_y - LOW)
		_set_state(State.OVERHEAT)
		return
	# fly somewhere first (away from the skull, or to the start of the attack)
	var tx := _attack_x(nxt)
	_pending = nxt
	_move_from = _pos
	var ty := _floor_y - (3.4 * T if nxt == State.BROADSIDE else HOVER)
	_move_to = Vector2(tx, ty)
	_move_time = clampf(absf(tx - _pos.x) / (400.0 * _m()), 0.3, 1.1)
	_set_state(State.MOVE)


func _attack_x(nxt: int) -> float:
	var px: float = _player().global_position.x
	var mid := (_left + _right) * 0.5
	var far := _left + 3 * T if px > mid else _right - 3 * T
	match nxt:
		State.BEAM:
			return clampf(px + (5 * T if px < mid else -5 * T), _left + 2 * T, _right - 2 * T)
		State.ANCHOR, State.BROADSIDE:
			return far
	return far if absf(px - _pos.x) < 6 * T else _pos.x


func _face_player() -> void:
	var p := _player()
	if p:
		facing = 1.0 if p.global_position.x > _pos.x else -1.0


# ---------------------------------------------------------------------
#  Attacks
# ---------------------------------------------------------------------
func _cannon_attack(p: Node2D, m: float) -> void:
	var n := 5 if is_angry() else 3
	var gap := 0.6 / m
	if _state_time > 0.4 + _count * gap and _count < n:
		_count += 1
		_face_player()
		var from := _pos + Vector2(0, 22)
		# aim a lob that lands where the skull is now (a bit ahead if it's running)
		var target: float = p.global_position.x + p.velocity.x * 0.25
		var air := 1.0
		var vx := (target - from.x) / air
		var vy := ((_floor_y - 10.0 - from.y) - 0.5 * 700.0 * air * air) / air
		_balls.append([from, Vector2(vx, vy)])
		Sfx.play("cannon", 1.1)
	if _state_time > 0.4 + n * gap + 0.6:
		_next()


func _update_balls(p: Node2D, delta: float) -> void:
	for i in range(_balls.size() - 1, -1, -1):
		var b: Array = _balls[i]
		b[1].y += 700.0 * delta
		b[0] += b[1] * delta
		var pos: Vector2 = b[0]
		var hit: bool = not p.dead and p.global_position.distance_to(pos) < BALL_R + 12.0
		if hit or pos.y >= _floor_y - BALL_R or level.is_solid_at(pos):
			_balls.remove_at(i)
			_booms.append([Vector2(pos.x, minf(pos.y, _floor_y - BALL_R)), 0.0])
			Sfx.play("boom", 1.2)
			level.shake(3.0, 0.12)


func _update_booms(p: Node2D, delta: float) -> void:
	for i in range(_booms.size() - 1, -1, -1):
		var b: Array = _booms[i]
		b[1] += delta
		if b[1] < 0.22 and not p.dead and p.global_position.distance_to(b[0]) < BOOM_R * minf(1.0, b[1] / 0.1 + 0.4):
			p.hurt()
		if b[1] > 0.5:
			_booms.remove_at(i)


func _beam_attack(p: Node2D, m: float, delta: float) -> void:
	var warn := 0.8 / m
	var fire := 2.0
	if _did == 0:
		_did = 1
		Sfx.play("blink", 0.5)
	if _state_time > warn:
		if _did == 1:
			_did = 2
			Sfx.play("zap", 0.9)
		_beam_on = true
		var speed := (115.0 if not is_angry() else 165.0) * m
		_pos.x = move_toward(_pos.x, clampf(p.global_position.x, _left + RIM, _right - RIM), speed * delta)
		if not p.dead and absf(p.global_position.x - _pos.x) < 18.0 + 10.0 and p.global_position.y > _pos.y:
			p.hurt()
	if _state_time > warn + fire:
		_next()


func _mine_attack(m: float) -> void:
	var n := 6 if is_angry() else 4
	if _did == 0:
		_did = 1
		Sfx.play("whoosh", 0.8)
		# mines are spread over the arena, one near where the skull is
		var xs: Array = [clampf(_player().global_position.x, _left + 24.0, _right - 24.0)]
		var tries := 0
		while xs.size() < n and tries < 60:
			tries += 1
			var x := _rng.randf_range(_left + 24.0, _right - 24.0)
			var ok := true
			for ox in xs:
				if absf(x - ox) < 3.2 * T:
					ok = false
			if ok:
				xs.append(x)
		for x in xs:
			_mines.append([Vector2(x, _pos.y + 20.0), 0.0, MINE_FUSE / m + 0.5])
	if _state_time > MINE_FUSE / m + 0.9:
		_next()


func _update_mines(p: Node2D, delta: float) -> void:
	for i in range(_mines.size() - 1, -1, -1):
		var mn: Array = _mines[i]
		var pos: Vector2 = mn[0]
		if pos.y < _floor_y - 10.0:
			mn[1] += 900.0 * delta
			pos.y = minf(_floor_y - 10.0, pos.y + mn[1] * delta)
			mn[0] = pos
			if not p.dead and p.global_position.distance_to(pos) < 10.0 + 12.0:
				p.hurt()
		mn[2] -= delta
		if mn[2] <= 0.0:
			_mines.remove_at(i)
			_booms.append([pos, 0.0])
			Sfx.play("boom", 0.9)


func _anchor_attack(m: float, delta: float) -> void:
	# fly to the far side with the anchor swinging low
	var dir := 1.0 if _pos.x < (_left + _right) * 0.5 else -1.0
	if _did == 0:
		_did = 1
		_count = int(dir)
		Sfx.play("whoosh", 0.6)
		level.hud.show_banner("ANCHORS AWEIGH!", 1.0, 22)
	var go := float(_count)
	var lower := clampf(_state_time / 0.5, 0.0, 1.0)
	_anchor = sin(_t * 3.2 * m) * 0.45
	if _state_time > 0.6:
		_pos.x += go * 290.0 * m * delta
	var done := (go > 0 and _pos.x > _right - 3 * T) or (go < 0 and _pos.x < _left + 3 * T)
	_pos.x = clampf(_pos.x, _left + 2 * T, _right - 2 * T)
	if done or _state_time > 8.0:
		_anchor = 0.0
		_next()
	_anchor_len_k = lower


func _anchor_pos() -> Vector2:
	return _pos + Vector2(sin(_anchor), cos(_anchor)) * ANCHOR_LEN * _anchor_len_k


func _broadside_attack(m: float) -> void:
	var volleys := 4
	var gap := 0.85 / m
	var dir := 1.0 if _pos.x < (_left + _right) * 0.5 else -1.0
	facing = dir
	if _state_time > 0.5 + _count * gap and _count < volleys:
		# low (jump it) and high (stay down) in turn
		var y := _floor_y - 14.0 if _count % 2 == 0 else _floor_y - 74.0
		_bolts.append([Vector2(_pos.x + dir * RIM, y), Vector2(dir * BOLT_SPEED * m, 0)])
		_count += 1
		Sfx.play("zap", 1.4)
	if _state_time > 0.5 + volleys * gap + 0.8:
		_next()


func _update_bolts(p: Node2D, delta: float) -> void:
	for i in range(_bolts.size() - 1, -1, -1):
		var b: Array = _bolts[i]
		b[0] += b[1] * delta
		var pos: Vector2 = b[0]
		if not p.dead and absf(p.global_position.x - pos.x) < 22.0 + 10.0 and absf(p.global_position.y - pos.y) < 6.0 + 13.0:
			p.hurt()
		if pos.x < _left - 20.0 or pos.x > _right + 20.0:
			_bolts.remove_at(i)


func _puff(at: Vector2, n: int) -> void:
	for i in n:
		_smoke.append([at, Vector2(_rng.randf_range(-140, 140), _rng.randf_range(-160, -30)), 0.6])


func _update_smoke(delta: float) -> void:
	for i in range(_smoke.size() - 1, -1, -1):
		var d: Array = _smoke[i]
		d[2] -= delta
		d[0] += d[1] * delta
		if d[2] <= 0.0:
			_smoke.remove_at(i)


# ---------------------------------------------------------------------
#  Touching him
# ---------------------------------------------------------------------
func _check_player(p: Node2D) -> void:
	if p.dead or state in [State.WAIT, State.INTRO, State.HURT, State.ANGRY, State.DEAD]:
		return
	var pos: Vector2 = p.global_position
	if state == State.ANCHOR and _anchor_len_k > 0.5 and pos.distance_to(_anchor_pos()) < 18.0 + 11.0:
		p.hurt()
		return
	var d := pos - _pos
	var in_saucer := absf(d.x) < RIM + 8.0 and d.y > -22.0 and d.y < 20.0
	var in_dome := absf(d.x) < 34.0 and d.y > -56.0 and d.y <= -22.0
	if not in_saucer and not in_dome:
		return
	var top := _pos.y - 44.0
	if state == State.OVERHEAT and _did == 1:
		if in_dome and p.is_falling_onto(top + 18.0):
			_take_hit(p)
		elif p.is_falling_onto(_pos.y - 4.0):
			# standing on the rim of a crashed saucer: just a hop
			p.bounce()
		return
	if _grace > 0.0:
		return
	if p.is_falling_onto(top + 16.0) or (in_saucer and p.is_falling_onto(_pos.y - 10.0)):
		# his glass dome (and the saucer's top) bounces you off
		p.bounce()
		p.knockback(signf(d.x + 0.01) * 360.0)
		Sfx.play("bounce", 1.2)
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
	p.knockback(signf(p.global_position.x - _pos.x + 0.01) * 320.0)
	level.hud.set_boss_hp(hp)
	level.shake(8.0, 0.3)
	_queue.clear()
	_clear_projectiles()
	_puff(_pos + Vector2(0, -40), 12)
	if hp <= 0:
		Sfx.play("win", 0.7)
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
	_balls.clear()
	_mines.clear()
	_bolts.clear()
	_booms.clear()
	_anchor_len_k = 0.0


## Back to waiting at full health (the level calls this when the skull respawns).
func reset() -> void:
	if state == State.DEAD:
		return
	hp = MAX_HP
	_pos = Vector2(_home.x, _floor_y - LOW)
	position = _pos
	reset_physics_interpolation()
	facing = -1.0
	_queue.clear()
	_angry_done = false
	_alpha = 1.0
	_clear_projectiles()
	_set_state(State.WAIT)
	level.hud.hide_boss_bar()


func defeat_text() -> String:
	return "CAPTAIN ZORB ZOOMS AWAY!\nHe left his rocket fuel behind!"


# ---------------------------------------------------------------------
#  Drawing
# ---------------------------------------------------------------------
func _draw() -> void:
	var o := -position
	var glow := _glow()
	var pulse := 0.5 + 0.5 * sin(_t * 18.0)
	# the zap beam (a thin warning line first)
	if state == State.BEAM:
		var bx := _pos.x + o.x
		var y0 := _pos.y + 14.0 + o.y
		var y1 := _floor_y + o.y
		if _beam_on:
			draw_rect(Rect2(bx - 18.0, y0, 36.0, y1 - y0), Color(glow, 0.25 + 0.15 * pulse))
			draw_rect(Rect2(bx - 8.0, y0, 16.0, y1 - y0), Color(glow, 0.6))
			draw_rect(Rect2(bx - 3.0, y0, 6.0, y1 - y0), Color(1, 1, 1, 0.8))
			draw_rect(Rect2(bx - 26.0, y1 - 6.0, 52.0, 6.0), Color(glow, 0.5))
		else:
			draw_line(Vector2(bx, y0), Vector2(bx, y1), Color(glow, 0.3 + 0.5 * pulse), 2.0)
	# the anchor and its chain
	if state == State.ANCHOR and _anchor_len_k > 0.0:
		var a := _anchor_pos() + o
		var s := _pos + Vector2(0, 16) + o
		for i in 10:
			var cp := s.lerp(a, i / 10.0)
			draw_rect(Rect2(cp - Vector2(3, 3), Vector2(6, 6)), HULL_DARK)
		draw_anchor(self, a, _anchor)
	for b in _balls:
		draw_cannonball(self, (b[0] as Vector2) + o, BALL_R, _t)
	for mn in _mines:
		draw_mine(self, (mn[0] as Vector2) + o, _t, float(mn[2]) < 0.7)
	for b in _bolts:
		var bp: Vector2 = (b[0] as Vector2) + o
		draw_rect(Rect2(bp - Vector2(22, 5), Vector2(44, 10)), Color(glow, 0.5))
		draw_rect(Rect2(bp - Vector2(18, 2), Vector2(36, 4)), Color(1, 1, 1, 0.9))
	for b in _booms:
		var k: float = clampf(b[1] / 0.5, 0.0, 1.0)
		Shapes.disc(self, (b[0] as Vector2) + o, BOOM_R * (0.4 + k * 0.8), Color(Color("ffd166"), 0.7 * (1.0 - k)))
		Shapes.disc(self, (b[0] as Vector2) + o, BOOM_R * (0.2 + k * 0.5), Color(1, 1, 1, 0.8 * (1.0 - k)))
	for d in _smoke:
		var dp: Vector2 = (d[0] as Vector2) + o
		var r := 4.0 + (1.0 - float(d[2])) * 8.0
		draw_rect(Rect2(dp - Vector2(r, r) * 0.5, Vector2(r, r)), Color(0.6, 0.6, 0.7, clampf(float(d[2]), 0.0, 1.0) * 0.5))
	var tint := Color(1, 1, 1, _alpha)
	if state == State.HURT:
		tint = Color(1, 0.5, 0.5, 1.0) if int(_t * 16.0) % 2 == 0 else Color.WHITE
	var pose := 0
	if state == State.OVERHEAT and _did == 1 or state == State.HURT:
		pose = 1
	draw_zorb(self, _pos + o, facing, _t, pose, is_angry(), tint)


## Captain Zorb in his saucer. c = the saucer's middle. pose 0 flying, 1 crashed
## (dome open, dizzy).
static func draw_zorb(ci: CanvasItem, c: Vector2, facing: float, t: float, pose: int = 0, angry: bool = false,
		tint: Color = Color.WHITE) -> void:
	var a := tint.a
	var glow := ZAP_ANGRY if angry else ZAP
	var bob := 0.0 if pose == 1 else sin(t * 3.0) * 3.0
	var s := c + Vector2(0, bob)
	# engine glow under the saucer
	if pose == 0:
		Shapes.disc(ci, s + Vector2(0, 16), 20.0 + sin(t * 20.0) * 2.0, Color(glow, 0.25 * a))
	# the alien, sitting in the dome
	var head := s + Vector2(facing * 2.0, -30.0)
	if pose == 1:
		head += Vector2(sin(t * 6.0) * 3.0, 2.0)
	# body
	ci.draw_rect(Rect2(s + Vector2(-12, -22), Vector2(24, 12)), Color(Color("3a2f6a") * tint, a))
	ci.draw_rect(Rect2(s + Vector2(-4, -22), Vector2(8, 12)), Color(Color("ffd166") * tint, a))
	# head
	Shapes.disc(ci, head, 15.0, Color(SKIN_DARK * tint, a))
	Shapes.disc(ci, head + Vector2(-1, -1), 13.5, Color(SKIN * tint, a))
	# antennae
	for sd in [-1.0, 1.0]:
		var tip: Vector2 = head + Vector2(sd * 12.0, -26.0 + sin(t * 4.0 + sd) * 2.0)
		ci.draw_line(head + Vector2(sd * 6.0, -12.0), tip, Color(SKIN_DARK * tint, a), 2.0)
		Shapes.disc(ci, tip, 3.5, Color(glow, a))
	# pirate hat with a little skull and crossbones
	var hat := head + Vector2(0, -12)
	ci.draw_colored_polygon(PackedVector2Array([hat + Vector2(-20, 2), hat + Vector2(-12, -10), hat + Vector2(0, -6),
		hat + Vector2(12, -10), hat + Vector2(20, 2), hat + Vector2(0, 4)]), Color(HAT * tint, a))
	ci.draw_line(hat + Vector2(-18, 1), hat + Vector2(18, 1), Color(Color("ffd166") * tint, a), 2.0)
	Shapes.disc(ci, hat + Vector2(0, -4), 3.0, Color(Color.WHITE * tint, a))
	ci.draw_line(hat + Vector2(-4, 0), hat + Vector2(4, -7), Color(Color.WHITE * tint, a), 1.5)
	ci.draw_line(hat + Vector2(4, 0), hat + Vector2(-4, -7), Color(Color.WHITE * tint, a), 1.5)
	# face: one big eye, one eye patch, a grin
	var eye := head + Vector2(facing * 5.0, 1.0)
	var patch := head + Vector2(-facing * 5.0, 1.0)
	if pose == 1:
		# dizzy: spirals instead of an eye
		ci.draw_arc(eye, 4.0, t * 8.0, t * 8.0 + 5.0, 8, Color(0.1, 0.1, 0.1, a), 2.0)
		for i in 3:
			var ang := t * 4.0 + TAU * i / 3.0
			var sp := head + Vector2(cos(ang) * 20.0, -24.0 + sin(ang) * 5.0)
			ci.draw_rect(Rect2(sp - Vector2(2, 2), Vector2(4, 4)), Color(Color("ffd166"), a))
	else:
		Shapes.disc(ci, eye, 5.0, Color(Color.WHITE * tint, a))
		Shapes.disc(ci, eye + Vector2(facing * 1.5, 0), 2.5, Color(0.05, 0.05, 0.1, a))
		if angry:
			ci.draw_line(eye + Vector2(-6, -7), eye + Vector2(6, -4) if facing > 0 else eye + Vector2(6, -7),
				Color(SKIN_DARK.darkened(0.4) * tint, a), 2.5)
	Shapes.disc(ci, patch, 4.5, Color(HAT * tint, a))
	ci.draw_line(patch + Vector2(-6, -6), patch + Vector2(8, 3), Color(HAT * tint, a), 1.5)
	var mouth := head + Vector2(facing * 2.0, 8.0)
	ci.draw_arc(mouth, 5.0, 0.2, PI - 0.2, 8, Color(0.1, 0.2, 0.1, a), 2.0)
	ci.draw_rect(Rect2(mouth + Vector2(1, 2), Vector2(2, 3)), Color(Color.WHITE * tint, a))
	# the glass dome (open when crashed)
	if pose == 1:
		var lid := PackedVector2Array()
		for i in 9:
			var ang := PI + PI * i / 8.0
			lid.append(s + Vector2(-34, -12) + Vector2(cos(ang), sin(ang)).rotated(-1.1) * 30.0 + Vector2(-8, 0))
		ci.draw_polyline(lid, Color(DOME, 0.6 * a), 3.0)
	else:
		ci.draw_arc(s + Vector2(0, -14), 34.0, PI, TAU, 18, Color(DOME, 0.7 * a), 3.0)
		ci.draw_arc(s + Vector2(-8, -22), 22.0, PI * 1.15, PI * 1.45, 6, Color(1, 1, 1, 0.6 * a), 3.0)
		var glass := PackedVector2Array()
		for i in 13:
			var ang := PI + PI * i / 12.0
			glass.append(s + Vector2(0, -14) + Vector2(cos(ang), sin(ang)) * 33.0)
		ci.draw_colored_polygon(glass, Color(DOME, 0.12 * a))
	# the saucer: a wide disc with a rim of lights, a cannon underneath
	var hull := PackedVector2Array()
	for i in 20:
		var ang := TAU * i / 20.0
		hull.append(s + Vector2(cos(ang) * RIM, sin(ang) * 15.0 + (4.0 if sin(ang) > 0 else 0.0)))
	ci.draw_colored_polygon(hull, Color(HULL_DARK * tint, a))
	var top := PackedVector2Array()
	for i in 11:
		var ang := PI + PI * i / 10.0
		top.append(s + Vector2(cos(ang) * (RIM - 4.0), sin(ang) * 12.0 - 1.0))
	top.append(s + Vector2(RIM - 4.0, 2))
	top.append(s + Vector2(-RIM + 4.0, 2))
	ci.draw_colored_polygon(top, Color(HULL * tint, a))
	ci.draw_line(s + Vector2(-RIM + 10, -6), s + Vector2(-RIM * 0.3, -10), Color(HULL_LIGHT * tint, a), 2.0)
	for i in 7:
		var lx := -RIM + 14.0 + i * (RIM * 2.0 - 28.0) / 6.0
		var on := pose == 0 and int(t * 8.0 + i) % 4 != 0
		var col: Color = LIGHTS[i % 4]
		Shapes.disc(ci, s + Vector2(lx, 6), 4.0, Color(col if on else col.darkened(0.6), a))
	# a little skull flag on the back
	var fp := s + Vector2(-facing * (RIM - 10.0), -10)
	ci.draw_line(fp, fp + Vector2(0, -30), Color(HULL_DARK * tint, a), 2.0)
	var wave := sin(t * 6.0) * 2.0
	ci.draw_colored_polygon(PackedVector2Array([fp + Vector2(0, -30), fp + Vector2(-facing * 18.0, -28 + wave),
		fp + Vector2(-facing * 18.0, -18 + wave), fp + Vector2(0, -20)]), Color(HAT * tint, a))
	Shapes.disc(ci, fp + Vector2(-facing * 9.0, -24 + wave * 0.5), 2.5, Color(Color.WHITE * tint, a))
	# the cannon
	ci.draw_rect(Rect2(s + Vector2(-7, 14), Vector2(14, 10)), Color(HAT * tint, a))
	ci.draw_rect(Rect2(s + Vector2(-9, 22), Vector2(18, 4)), Color(HULL_DARK * tint, a))


## A star cannonball: a dark ball with a little star on it and a sparkly fuse.
static func draw_cannonball(ci: CanvasItem, c: Vector2, r: float, t: float) -> void:
	Shapes.disc(ci, c, r, Color("1c1a26"))
	Shapes.disc(ci, c + Vector2(-r * 0.3, -r * 0.3), r * 0.35, Color("4f5a7a"))
	ci.draw_rect(Rect2(c + Vector2(-1, -r - 5), Vector2(2, 5)), Color("b08a5a"))
	var sp := c + Vector2(0, -r - 6)
	ci.draw_rect(Rect2(sp - Vector2(2, 2), Vector2(4, 4)), Color("ffd166") if int(t * 20.0) % 2 == 0 else Color.WHITE)


## A space mine sitting on the floor: blinks red, faster near the end.
static func draw_mine(ci: CanvasItem, c: Vector2, t: float, soon: bool = false) -> void:
	for i in 6:
		var ang := TAU * i / 6.0
		ci.draw_line(c, c + Vector2(cos(ang), sin(ang)) * 14.0, Color("4f5a7a"), 3.0)
	Shapes.disc(ci, c, 10.0, Color("2a2f45"))
	var on := int(t * (14.0 if soon else 4.0)) % 2 == 0
	Shapes.disc(ci, c + Vector2(0, -2), 4.0, Color("ff5a5a") if on else Color("6a2020"))


## The pirate anchor (angle = how far it's swung).
static func draw_anchor(ci: CanvasItem, c: Vector2, angle: float) -> void:
	var up := Vector2(sin(angle), cos(angle))  # from the saucer down to the anchor
	var side := Vector2(up.y, -up.x)
	var col := Color("4f5a7a")
	ci.draw_line(c - up * 18.0, c + up * 12.0, col, 5.0)
	ci.draw_line(c - up * 10.0 - side * 9.0, c - up * 10.0 + side * 9.0, col, 4.0)
	Shapes.disc(ci, c - up * 20.0, 4.0, col)
	var arc := PackedVector2Array()
	for i in 9:
		var k := -1.0 + i / 4.0
		arc.append(c + up * 12.0 + side * k * 16.0 - up * (k * k) * 10.0)
	ci.draw_polyline(arc, col, 5.0)
	for sd in [-1.0, 1.0]:
		var tip: Vector2 = c + up * 2.0 + side * sd * 16.0
		ci.draw_colored_polygon(PackedVector2Array([tip, tip + side * sd * 6.0 + up * 2.0, tip - up * 8.0]), col)
