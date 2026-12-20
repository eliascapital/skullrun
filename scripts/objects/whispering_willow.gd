extends Node2D
## THE WHISPERING WILLOW: the Shadow Realm's third boss (elias's design: a big
## bare tree with maniacal orange eyes and a grin, that turns red "like down
## below" when it's fertilized). Put `$` on the floor of an arena with a wall
## at each end, about 32 tiles wide with the ceiling 12 tiles up.
##
## 6 hits. Every ATTACKS_PER_SYPHON (5) attacks she has to SYPHON souls out of
## the ground: she sinks her roots in and bends down, drinking. That's the only
## time jumping on her hurts her (any other time she bounces you off, and
## touching her bark hurts). At FERTILIZE_AT (3) she turns red: FERTILIZED.
##
## Phase 1 (her normal look):
##   UPROOT    - a strained look, then roots burst up out of the floor (under
##               the skull and near it) and out of both walls at its height.
##   LEAF_PIT  - shakes her branches: autumn leaf pits pile up on the floor.
##               Step on one and you fall in.
##   TREE_JUMP - stands up on her roots and jumps at you (shockwaves when she lands).
##   SAP       - barfs a long fat stream of sap that kills on touch. Where it lands
##               it leaves sticky residue for SAP_TIME (4 s): stepping in it glues
##               you for STICK_TIME (3 s) and slows you by half.
##   LEAF_SPIN - shoots red tornadoes of leaves that explode into leaves on impact.
## Fertilized (red):
##   VINE      - a huge red vine comes out of her mouth, coils like a snake and
##               strikes. Caught: it reels you slowly into her mouth. Press the
##               buttons shown, in order, to escape (a wrong one = a new set).
##   TERROR    - screams: a red wave runs along the floor (jump it). Hit: a giant
##               red smile jumpscares the screen, and skin powers, team skin
##               abilities and pets are off for HEX_TIME. Close to her (7 tiles)
##               the scream pushes you back too.
##   IVY       - 4 razor-sharp poison ivy leaves: a hit kills, and near them (5
##               tiles) you're 70% slower.
##   FERTILIZE - buffs herself: faster attacks and a shorter syphon (stacks to 3).
##   SPORES    - rapid whispering spores that drift after you and burst into red
##               smoke after 5 s (LEFT and RIGHT swap). Jump on them to pop them.
## If the skull dies she goes back to waiting at full health.

signal defeated

const Shot = preload("res://scripts/objects/willow_shot.gd")
const BossShockwave = preload("res://scripts/objects/boss_shockwave.gd")
const Shapes = preload("res://scripts/shapes.gd")
const FONT = preload("res://assets/fonts/rubik_medium.tres")

const BOSS_NAME := "THE WHISPERING WILLOW"
const MAX_HP := 6
const FERTILIZE_AT := 3
const ATTACKS_PER_SYPHON := 5
const T := 32.0
const TRUNK_H := 128.0  # her top (where a stomp lands)
const SAG_H := 92.0  # ...bent down while she syphons
const HALF_W := 30.0
const SHUFFLE_SPEED := 140.0
const SYPHON_TIME := 4.5
const SYPHON_FERT := 4.0
const SYPHON_CUT := 0.5  # each FERTILIZE takes this off the syphon
const MAX_STACKS := 3
const PIT_W := 3 * T
const PIT_TIME := 7.0
const SAP_TIME := 4.0
const STICK_TIME := 3.0
const SAP_SLOW := 0.5
const WAVE_SPEED := 460.0
const TERROR_PUSH := 7 * T
const HEX_TIME := 8.0
const SCARE_TIME := 1.5
const VINE_REACH := 15 * T
const VINE_SPEED := 950.0
const KEYS := ["move_left", "move_right", "move_down", "jump", "dash"]
const KEY_LABELS := ["◀", "▶", "▼", "JUMP", "DASH"]
const ESCAPE_KEYS := 5
const ORANGE := Color("ff8a2a")
const RED := Color("c8281e")

enum State { WAIT, INTRO, SHUFFLE, UPROOT, LEAF_PIT, TREE_JUMP, SAP, LEAF_SPIN, VINE, TERROR, IVY,
	FERTILIZE, SPORES, SYPHON, HURT, RAGE, DEAD }

const PHASE_1 := [State.UPROOT, State.LEAF_PIT, State.TREE_JUMP, State.SAP, State.LEAF_SPIN]
const PHASE_2 := [State.VINE, State.TERROR, State.IVY, State.FERTILIZE, State.SPORES]

var level: Node2D
var hp := MAX_HP
var state := State.WAIT
var facing := -1.0
var stacks := 0  # FERTILIZE buffs

var _state_time := 0.0
var _t := 0.0
var _floor_y := 0.0
var _top_y := 0.0
var _left := 0.0
var _right := 0.0
var _home := Vector2.ZERO
var _queue: Array = []
var _attacks := 0
var _did := 0
var _pending := -1
var _rng := RandomNumberGenerator.new()
var _grace := 0.0
var _fert := 0.0  # 0 = her normal look, 1 = red (fertilized)
var _alpha := 1.0
# her pose
var _lift := 0.0
var _legs := 0.0
var _mouth := 0.0
var _strain := 0.0
var _sag := 0.0
var _lean := 0.0
var _shake := 0.0
# moves
var _move_x := 0.0
var _jump_from := 0.0
var _jump_to := 0.0
var _aim := 0.0
var _vine := 0  # 0 none, 1 coil, 2 strike, 3 retract, 4 holding the skull
var _vhead := Vector2.ZERO
var _vtarget := Vector2.ZERO
var _reel := 0.0
var _seq: Array = []
var _seq_at := 0
var _seq_wrong := 0.0
var _waves: Array = []  # TERROR: x of each front, and its direction
var _wave_hit := false
var _scare := 0.0
# hazards: roots [kind, x, y, side, age, warn, length], pits [x, age], sap {column: seconds}
var _roots: Array = []
var _pits: Array = []
var _sap := {}
var _stick_cd := 0.0
var _souls: Array = []  # SYPHON: [from, age]
var _ui: CanvasLayer
var _ui_draw: Control
var _syphon_told := false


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
	_rng.seed = 151
	# the jumpscare and the escape buttons go over the dark
	_ui = CanvasLayer.new()
	_ui.layer = 12  # over the HUD: nothing hides the smile
	add_child(_ui)
	_ui_draw = Overlay.new()
	_ui_draw.boss = self
	_ui.add_child(_ui_draw)


func _player() -> Node2D:
	return level.player if level else null


func is_fertilized() -> bool:
	return hp <= FERTILIZE_AT


## How fast she is: a little faster each hit, and with every FERTILIZE.
func _m() -> float:
	return [1.0, 1.05, 1.1, 1.18, 1.25, 1.32][clampi(MAX_HP - hp, 0, 5)] * (1.0 + 0.15 * stacks)


func _syphon_time() -> float:
	var base := SYPHON_FERT if is_fertilized() else SYPHON_TIME
	return maxf(2.5, base - SYPHON_CUT * stacks)


# ---------------------------------------------------------------------
#  Brain
# ---------------------------------------------------------------------
func _physics_process(delta: float) -> void:
	_t += delta
	_state_time += delta
	_grace = maxf(0.0, _grace - delta)
	_scare = maxf(0.0, _scare - delta)
	_seq_wrong = maxf(0.0, _seq_wrong - delta)
	_stick_cd -= delta
	queue_redraw()
	_ui_draw.queue_redraw()
	var p := _player()
	if p == null:
		return
	_update_hazards(p, delta)
	var m := _m()
	# ease her pose back to standing unless an attack holds it
	var hold_mouth := state in [State.SAP, State.VINE, State.TERROR, State.SPORES]
	if not hold_mouth:
		_mouth = move_toward(_mouth, 0.0, delta * 3.0)
	if state != State.UPROOT:
		_strain = move_toward(_strain, 0.0, delta * 3.0)
	if state != State.SYPHON and state != State.DEAD:
		_sag = move_toward(_sag, 0.0, delta * 2.5)
	if not state in [State.SHUFFLE, State.TREE_JUMP]:
		_legs = move_toward(_legs, 0.0, delta * 2.5)
		_lift = move_toward(_lift, 0.0, delta * 60.0)
	_lean = move_toward(_lean, 0.0, delta * 2.0)
	_shake = maxf(0.0, _shake - delta)
	match state:
		State.WAIT:
			var px: float = p.global_position.x
			if not p.dead and not p.frozen and px > _left + 64.0 and px < _right - 64.0 \
					and absf(p.global_position.y - _floor_y) < 9 * T:
				_set_state(State.INTRO)
				_face_player()
				Sfx.play("whisper", 0.8)
				Sfx.play("laugh", 0.7)
				level.shake(6.0, 0.5)
				level.hud.show_boss_bar(BOSS_NAME, MAX_HP)
				level.hud.show_banner("THE WHISPERING WILLOW: Shhh... come closer, little skull...", 2.8, 22)
				if level.darkness:
					level.darkness.lift = 0.55
		State.INTRO:
			_mouth = 0.3 + 0.2 * sin(_state_time * 8.0)
			if _state_time > 2.4:
				_next()
		State.SHUFFLE:
			# she walks on her roots
			_legs = move_toward(_legs, 1.0, delta * 4.0)
			_lift = _legs * 18.0
			if _legs >= 1.0:
				var dx := _move_x - position.x
				if absf(dx) > 4.0:
					facing = signf(dx)
					position.x += signf(dx) * minf(absf(dx), SHUFFLE_SPEED * m * delta)
				if absf(dx) <= 4.0 or _state_time > 1.8:
					_face_player()
					_set_state(_pending)
		State.UPROOT:
			var warn := 0.9 / m
			if _state_time < warn:
				_strain = minf(1.0, _state_time / warn * 1.5)
				_shake = 0.1
				if _did == 0:
					_did = 1
					Sfx.play("groan", 0.6)
			elif _did == 1:
				_did = 2
				_uproot(p)
				Sfx.play("crumble", 0.5)
				level.shake(6.0, 0.4)
			if _state_time > warn + 1.7:
				_next()
		State.LEAF_PIT:
			_shake = 0.1 if _state_time < 0.8 else 0.0
			if _did == 0:
				_did = 1
				Sfx.play("whisper", 1.1)
			if _did == 1 and _state_time > 0.8 / m:
				_did = 2
				_make_pits(p)
				Sfx.play("crumble", 1.2)
			if _state_time > 1.7 / m:
				_next()
		State.TREE_JUMP:
			var up := 0.6 / m
			var fly := 1.05 / sqrt(m)
			if _state_time < up:
				_legs = minf(1.0, _state_time / up * 1.4)
				_lift = _legs * 20.0
				_face_player()
			elif _state_time < up + fly:
				if _did == 0:
					_did = 1
					_jump_from = position.x
					_jump_to = clampf(p.global_position.x, _left + 3 * T, _right - 3 * T)
					Sfx.play("bounce", 0.4)
				var k := (_state_time - up) / fly
				position.x = lerpf(_jump_from, _jump_to, k)
				_lift = 20.0 + 3.5 * T * 4.0 * k * (1.0 - k)
			else:
				if _did == 1:
					_did = 2
					position.x = _jump_to
					_lift = 0.0
					_legs = 0.3
					level.shake(10.0, 0.4)
					Sfx.play("slam", 0.6)
					for d in [-1.0, 1.0]:
						var sw := BossShockwave.new()
						sw.dir = d
						sw.is_solid = level.is_solid_at
						sw.tint = Color("e0662a")
						sw.life = 1.2
						sw.position = Vector2(position.x + d * 40.0, _floor_y)
						get_parent().add_child(sw)
				if _state_time > up + fly + 0.6:
					_next()
		State.SAP:
			var open := 0.7 / m
			var pour := 1.3
			_mouth = minf(1.0, _state_time / open) if _state_time < open + pour else maxf(0.0, _mouth - delta * 3.0)
			if _did == 0:
				_did = 1
				Sfx.play("glug", 0.5)
				_face_player()
				_aim = p.global_position.x
			if _state_time > open and _state_time < open + pour:
				_aim = move_toward(_aim, p.global_position.x, 130.0 * delta)
				if int(_state_time / 0.035) != int((_state_time - delta) / 0.035):
					_spit_sap()
				if int(_state_time / 0.3) != int((_state_time - delta) / 0.3):
					Sfx.play("glug", 0.7 + _rng.randf() * 0.2)
			if _state_time > open + pour + 0.5:
				_next()
		State.LEAF_SPIN:
			_shake = 0.05
			_lean = sin(_state_time * 10.0) * 0.4
			var n := 3 if is_fertilized() else 2
			if _did < n and _state_time > (0.5 + _did * 0.8) / m:
				_did += 1
				_face_player()
				_spin_leaves(p)
			if _state_time > (0.6 + n * 0.8) / m:
				_next()
		State.VINE:
			_update_vine(p, delta)
		State.TERROR:
			if _state_time < 0.6:
				_mouth = _state_time / 0.6
				_lean = -0.5 * _state_time / 0.6
			elif _did == 0:
				_did = 1
				_scream(p)
			else:
				_mouth = 1.0 if _state_time < 1.4 else maxf(0.0, _mouth - delta * 2.0)
				_shake = 0.1 if _state_time < 1.4 else 0.0
			if _state_time > 2.2:
				_next()
		State.IVY:
			_lean = 0.3 * sin(_state_time * 6.0)
			if _did == 0 and _state_time > 0.55 / m:
				_did = 1
				_shoot_ivy(p)
			if _state_time > 1.4 / m:
				_next()
		State.FERTILIZE:
			_shake = 0.08
			_strain = 0.6
			if _did == 0:
				_did = 1
				Sfx.play("groan", 0.5)
				level.hud.show_banner("FERTILIZE! The Willow gets faster!", 1.8, 22)
			if _did == 1 and _state_time > 1.0:
				_did = 2
				stacks = mini(stacks + 1, MAX_STACKS)
				Sfx.play("roar", 1.3)
				level.shake(5.0, 0.3)
			if _state_time > 1.8:
				_next()
		State.SPORES:
			var n := 7 + stacks
			_mouth = 0.7
			if _did < n and _state_time > 0.4 + _did * 0.14 / m:
				_did += 1
				_shoot_spore(p)
			if _state_time > 0.8 + n * 0.14 / m:
				_next()
		State.SYPHON:
			_sag = minf(1.0, _sag + delta * 3.0)
			if int(_state_time / 0.18) != int((_state_time - delta) / 0.18):
				_souls.append([Vector2(_rng.randf_range(_left + T, _right - T), _floor_y - 4.0), 0.0])
			if int(_state_time / 0.7) != int((_state_time - delta) / 0.7):
				Sfx.play("whisper", 0.6)
			if _state_time > _syphon_time():
				_next()
		State.HURT:
			_shake = 0.2 if _state_time < 0.4 else 0.0
			if _state_time > 1.0:
				if is_fertilized() and _fert < 0.99:
					_set_state(State.RAGE)
					Sfx.play("scream", 0.7)
					level.shake(10.0, 1.0)
					level.hud.show_banner("THE WHISPERING WILLOW IS FERTILIZED!\nShe's red and angry now. Watch out!", 2.8, 24)
				else:
					_next()
		State.RAGE:
			_fert = minf(1.0, _state_time / 1.8)
			_mouth = 1.0
			_shake = 0.1
			if _state_time > 2.2:
				_fert = 1.0
				_queue.clear()
				_next()
		State.DEAD:
			_alpha = maxf(0.0, 1.0 - maxf(0.0, _state_time - 1.0) / 1.2)
			_sag = minf(1.0, _state_time)
			if _state_time > 2.4:
				defeated.emit()
				queue_free()
				return
	_check_player(p)


func _set_state(s: int) -> void:
	state = s
	_state_time = 0.0
	_did = 0


## The next attack: rounds of her phase's attacks in a shuffled order. Every
## ATTACKS_PER_SYPHON attacks she has to syphon souls.
func _next() -> void:
	if _attacks >= ATTACKS_PER_SYPHON:
		_attacks = 0
		_set_state(State.SYPHON)
		Sfx.play("groan", 0.4)
		if not _syphon_told:
			_syphon_told = true
			level.hud.show_banner("She's syphoning souls! JUMP ON HER NOW!", 2.0, 24)
		return
	if _queue.is_empty():
		var round: Array = (PHASE_2 if is_fertilized() else PHASE_1).duplicate()
		for i in range(round.size() - 1, 0, -1):
			var j := _rng.randi_range(0, i)
			var tmp = round[i]
			round[i] = round[j]
			round[j] = tmp
		_queue = round
	var nxt: int = _queue.pop_front()
	if nxt == State.FERTILIZE and stacks >= MAX_STACKS:
		nxt = [State.VINE, State.IVY, State.SPORES][_rng.randi() % 3]
	_attacks += 1
	# shuffle away from the skull first, so there's room to dodge
	if nxt in [State.SAP, State.VINE, State.IVY, State.LEAF_SPIN, State.SPORES] \
			and absf(_player().global_position.x - position.x) < 5 * T:
		_pending = nxt
		var mid := (_left + _right) * 0.5
		_move_x = _left + 4 * T if _player().global_position.x > mid else _right - 4 * T
		_set_state(State.SHUFFLE)
	else:
		_set_state(nxt)


func _face_player() -> void:
	var p := _player()
	if p:
		var d: float = p.global_position.x - position.x
		if absf(d) > 4.0:
			facing = signf(d)


func _mouth_pos() -> Vector2:
	return Vector2(position.x + facing * 4.0, position.y - _lift - 58.0)


func _crown_pos() -> Vector2:
	return Vector2(position.x, position.y - _lift - 150.0)


# ---------------------------------------------------------------------
#  Phase 1 attacks
# ---------------------------------------------------------------------
func _uproot(p: Node2D) -> void:
	var px: float = p.global_position.x
	var xs := [px]
	var side := 1.0 if _rng.randf() < 0.5 else -1.0
	xs.append(px + side * _rng.randf_range(3.0, 4.5) * T)
	xs.append(px - side * _rng.randf_range(5.0, 7.0) * T)
	if is_fertilized():
		xs.append(px + side * _rng.randf_range(8.0, 10.0) * T)
	for x in xs:
		if x > _left + 20.0 and x < _right - 20.0:
			_roots.append(["floor", x, _floor_y, 0.0, 0.0, 0.6 / _m(), 2.6 * T])
	# and out of both walls, at the skull's height
	var y := clampf(p.global_position.y, _floor_y - 5 * T, _floor_y - 14.0)
	for s in [-1.0, 1.0]:
		var wx := _left if s < 0.0 else _right
		_roots.append(["wall", wx, y, -s, 0.0, 0.75 / _m(), 9 * T])


func _make_pits(p: Node2D) -> void:
	var px: float = p.global_position.x
	var want := [px, px + _rng.randf_range(4.0, 6.0) * T, px - _rng.randf_range(4.0, 6.0) * T]
	if is_fertilized():
		want.append(px + (9.0 if _rng.randf() < 0.5 else -9.0) * T)
	for x in want:
		var cx := clampf(x, _left + PIT_W * 0.5 + T, _right - PIT_W * 0.5 - T)
		if absf(cx - position.x) < 3.5 * T:
			continue  # never right by her: you need to reach her to syphon-stomp
		var clash := false
		for pit in _pits:
			if absf(pit[0] - cx) < PIT_W + T:
				clash = true
		if not clash:
			_pits.append([cx, 0.0])


func _spit_sap() -> void:
	var s := Shot.new()
	s.kind = "sap"
	s.player = _player()
	s.is_solid = level.is_solid_at
	s.on_land = _sap_land
	var from := _mouth_pos() + Vector2(facing * 14.0, 6.0)
	var tf := 0.55
	var to := Vector2(_aim + _rng.randf_range(-6.0, 6.0), _floor_y - 6.0)
	s.position = from
	s.velocity = Vector2((to.x - from.x) / tf, (to.y - from.y - 0.5 * Shot.GRAVITY * tf * tf) / tf)
	get_parent().add_child(s)


func _sap_land(at: Vector2) -> void:
	if at.y < _floor_y - T:
		return  # stuck on a wall: no puddle
	var col := int(floor(at.x / T))
	for c in [col - 1, col, col + 1]:
		var x: float = (c + 0.5) * T
		if x > _left and x < _right:
			_sap[c] = SAP_TIME


func _spin_leaves(p: Node2D) -> void:
	var s := Shot.new()
	s.kind = "spin"
	s.player = p
	s.is_solid = level.is_solid_at
	s.life = 4.0
	var dir := signf(p.global_position.x - position.x + 0.01)
	s.position = Vector2(position.x + dir * 50.0, _floor_y - 2.0)
	s.velocity = Vector2(dir * 240.0 * _m(), 0.0)
	get_parent().add_child(s)
	Sfx.play("dash", 0.6)
	Sfx.play("whisper", 1.4)


# ---------------------------------------------------------------------
#  Fertilized attacks
# ---------------------------------------------------------------------
func _update_vine(p: Node2D, delta: float) -> void:
	var m := _m()
	var mouth := _mouth_pos()
	match _vine:
		0:
			_mouth = minf(1.0, _state_time / 0.5)
			if _state_time > 0.5:
				_vine = 1
				_vhead = mouth
				Sfx.play("hiss", 0.6)
		1:
			# coiled up by her mouth, swaying like a snake, watching the skull
			var to_skull: Vector2 = (p.global_position - mouth).normalized()
			_vhead = mouth + to_skull * 64.0 + Vector2(sin(_t * 5.0) * 14.0, cos(_t * 4.0) * 12.0)
			if _state_time < 1.35 / m + 0.5:
				_vtarget = p.global_position
			if _state_time > 1.6 / m + 0.5:
				_vine = 2
				Sfx.play("snap", 0.7)
				Sfx.play("dash", 0.5)
		2:
			var dir := (_vtarget - mouth).normalized()
			_vhead += dir * VINE_SPEED * delta
			if not p.dead and _vhead.distance_to(p.global_position) < 22.0 and not p.is_safe() \
					and not p.is_warping() and not p.is_invincible():
				_grab(p)
			elif _vhead.distance_to(mouth) > minf(VINE_REACH, (_vtarget - mouth).length() + 3 * T) \
					or level.is_solid_at(_vhead):
				_vine = 3
		3:
			_vhead = _vhead.move_toward(mouth, 760.0 * delta)
			if _vhead.distance_to(mouth) < 6.0:
				_vine = 0
				_mouth = 0.6
				_next()
		4:
			# reeling the skull in; the buttons shown set it free
			if p.dead or not p.held:
				_vine = 3
				return
			var d: Vector2 = mouth - p.global_position
			if d.length() < 18.0:
				_release(p)
				Sfx.play("nom", 0.5)
				p.die()
				_vine = 3
				return
			p.global_position += d.normalized() * minf(d.length(), _reel * delta)
			_vhead = p.global_position
			_read_escape(p)


func _grab(p: Node2D) -> void:
	_vine = 4
	p.held = true
	p.velocity = Vector2.ZERO
	var dist: float = (_mouth_pos() - p.global_position).length()
	_reel = dist / clampf(dist / 45.0, 4.5, 8.0)
	_new_sequence()
	Sfx.play("snap", 0.5)
	level.hud.show_banner("CAUGHT! Press the buttons to escape!", 1.6, 22)


func _new_sequence() -> void:
	_seq.clear()
	_seq_at = 0
	var last := -1
	for i in ESCAPE_KEYS:
		var k := _rng.randi() % KEYS.size()
		if k == last:
			k = (k + 1 + _rng.randi() % (KEYS.size() - 1)) % KEYS.size()
		_seq.append(k)
		last = k


func _read_escape(p: Node2D) -> void:
	for k in KEYS.size():
		if not Input.is_action_just_pressed(KEYS[k]):
			continue
		if k == _seq[_seq_at]:
			_seq_at += 1
			Sfx.play("click", 1.0 + _seq_at * 0.15)
			if _seq_at >= _seq.size():
				# free! the vine snaps and she flinches
				_release(p)
				p.velocity = Vector2(signf(p.global_position.x - position.x + 0.01) * 380.0, -520.0)
				Sfx.play("snap", 1.2)
				level.hud.show_banner("YOU ESCAPED!", 1.2, 24)
				_vine = 3
			return
		else:
			_seq_wrong = 0.4
			Sfx.play("blink", 0.5)
			_new_sequence()
			return


func _release(p: Node2D) -> void:
	if p and p.held:
		p.held = false
		p.reset_physics_interpolation()


func _scream(p: Node2D) -> void:
	Sfx.play("scream", 0.55)
	Sfx.play("roar", 0.6)
	level.shake(12.0, 0.6)
	_waves = [[position.x - 30.0, -1.0], [position.x + 30.0, 1.0]]
	_wave_hit = false
	var d: Vector2 = p.global_position - position
	if not p.dead and absf(d.x) < TERROR_PUSH and absf(d.y) < 6 * T:
		p.knockback(signf(d.x + 0.01) * 720.0)
		p.velocity.y = minf(p.velocity.y, -260.0)


func _shoot_ivy(p: Node2D) -> void:
	var from := _crown_pos() + Vector2(0, 40)
	var base: float = (p.global_position - from).angle()
	for i in 4:
		var s := Shot.new()
		s.kind = "ivy"
		s.player = p
		s.is_solid = level.is_solid_at
		s.life = 3.0
		s.position = from
		s.velocity = Vector2.from_angle(base + (i - 1.5) * 0.2) * 430.0 * _m()
		get_parent().add_child(s)
	Sfx.play("thwip", 0.9)
	Sfx.play("whisper", 1.2)


func _shoot_spore(p: Node2D) -> void:
	var s := Shot.new()
	s.kind = "spore"
	s.player = p
	s.is_solid = level.is_solid_at
	s.fuse = 5.0
	s.position = _mouth_pos() + Vector2(facing * 12.0, 0)
	var a: float = (p.global_position - s.position).angle() + _rng.randf_range(-0.6, 0.6)
	s.velocity = Vector2.from_angle(a) * _rng.randf_range(180.0, 260.0)
	get_parent().add_child(s)
	Sfx.play("spit", 1.4 + _rng.randf() * 0.3)


# ---------------------------------------------------------------------
#  Roots, leaf pits, sap and the scream's wave
# ---------------------------------------------------------------------
## 0..1: how far a root is out (0 while it's only a warning crack).
func _root_out(r: Array) -> float:
	var age: float = r[4] - r[5]
	if age < 0.0:
		return 0.0
	if age < 0.1:
		return age / 0.1
	if age > 0.8:
		return maxf(0.0, 1.0 - (age - 0.8) / 0.25)
	return 1.0


func _update_hazards(p: Node2D, delta: float) -> void:
	for r in _roots:
		r[4] += delta
	_roots = _roots.filter(func(r): return r[4] < r[5] + 1.05)
	for pit in _pits:
		pit[1] += delta
	_pits = _pits.filter(func(pit): return pit[1] < PIT_TIME)
	for c in _sap.keys():
		_sap[c] -= delta
		if _sap[c] <= 0.0:
			_sap.erase(c)
	for w in _waves:
		w[0] += w[1] * WAVE_SPEED * delta
	_waves = _waves.filter(func(w): return w[0] > _left and w[0] < _right)
	for s in _souls:
		s[1] += delta
	_souls = _souls.filter(func(s): return s[1] < 0.9)
	if p.dead or p.get("frozen") or p.held:
		return
	var pos: Vector2 = p.global_position
	for r in _roots:
		var k := _root_out(r)
		if k < 0.5:
			continue
		if r[0] == "floor":
			if absf(pos.x - r[1]) < 12.0 + 9.0 and pos.y > _floor_y - r[6] * k - 12.0:
				p.hurt()
				return
		else:
			var tip: float = r[1] + r[3] * r[6] * k
			if absf(pos.y - r[2]) < 10.0 + 11.0 and (pos.x - r[1]) * r[3] > 0.0 and (pos.x - tip) * r[3] < 10.0:
				p.hurt()
				return
	var on_floor: bool = p.is_on_floor() and pos.y > _floor_y - 24.0
	for pit in _pits:
		if pit[1] > 0.8 and on_floor and absf(pos.x - pit[0]) < PIT_W * 0.5 - 6.0:
			# into the leaves you go
			Sfx.play("crumble", 0.7)
			p.hurt()
			return
	if on_floor and _sap.has(int(floor(pos.x / T))):
		p.slow(SAP_SLOW, 0.3)
		if _stick_cd <= 0.0:
			_stick_cd = STICK_TIME + 1.5  # a moment to walk out before it glues you again
			p.stick(STICK_TIME)
	if not _wave_hit:
		for w in _waves:
			if absf(pos.x - w[0]) < 22.0 and pos.y > _floor_y - 36.0:
				_wave_hit = true
				_terrify(p)
				break


## TERROR's wave: no harm done, but... the smile. And no powers for a while.
func _terrify(p: Node2D) -> void:
	_scare = SCARE_TIME
	Sfx.play("scream", 0.9)
	Sfx.play("laugh", 0.5)
	if p.has_method("hex"):
		p.hex(HEX_TIME)
	level.hud.show_banner("TERRIFIED! No powers and no pets for a while!", 2.0, 22)


# ---------------------------------------------------------------------
#  Touching her
# ---------------------------------------------------------------------
func _top() -> float:
	return position.y - _lift - lerpf(TRUNK_H, SAG_H, _sag)


func _check_player(p: Node2D) -> void:
	if p.dead or p.held or state in [State.WAIT, State.INTRO, State.HURT, State.RAGE, State.DEAD]:
		return
	var pos: Vector2 = p.global_position
	var top := _top()
	if absf(pos.x - position.x) > HALF_W + 10.0 or pos.y < top - 13.0 or pos.y > position.y - _lift + 4.0:
		return
	if state == State.SYPHON:
		if p.is_falling_onto(top + 8.0):
			_take_hit(p)
		return  # drinking souls: her bark doesn't hurt now
	if _grace > 0.0:
		return
	if p.is_falling_onto(top + 14.0):
		# her hard bark bounces you off
		p.bounce()
		p.knockback(signf(pos.x - position.x + 0.01) * 360.0)
		Sfx.play("bounce", 0.6)
		Sfx.play("laugh", 1.1)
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
	_attacks = 0
	_clear_attacks()
	if hp <= 0:
		Sfx.play("win", 0.7)
		Sfx.play("scream", 0.4)
		_set_state(State.DEAD)
		level.hud.hide_boss_bar()
		if level.darkness:
			level.darkness.lift = 0.7
	else:
		Sfx.play("boss_hit")
		_set_state(State.HURT)


func _clear_attacks() -> void:
	for proj in get_tree().get_nodes_in_group("boss_projectile"):
		if proj.has_method("poof"):
			proj.poof()
		else:
			proj.queue_free()
	_release(_player())
	_vine = 0
	_roots.clear()
	_pits.clear()
	_sap.clear()
	_waves.clear()
	_souls.clear()


## Back to waiting at full health (the level calls this when the skull respawns).
func reset() -> void:
	if state == State.DEAD:
		return
	hp = MAX_HP
	stacks = 0
	position = _home
	reset_physics_interpolation()
	facing = -1.0
	_queue.clear()
	_attacks = 0
	_fert = 0.0
	_alpha = 1.0
	_lift = 0.0
	_legs = 0.0
	_scare = 0.0
	_clear_attacks()
	_set_state(State.WAIT)
	level.hud.hide_boss_bar()
	if level.darkness:
		level.darkness.lift = 0.0


func defeat_text() -> String:
	return "THE WHISPERING WILLOW WILTS AWAY!\nThe souls are free. The way out is open."


## Light for the Shadow Realm's darkness (darkness.gd): her glowing face...
func light() -> Vector3:
	var face := Vector2(position.x, position.y - _lift - 82.0)
	if state == State.WAIT:
		return Vector3(face.x, face.y, 70.0)
	return Vector3(face.x, face.y, 190.0 * _alpha)


## ...and her roots, leaf pits, sap and the scream's wave.
func lights() -> Array:
	var out := []
	for r in _roots:
		if r[0] == "floor":
			out.append(Vector3(r[1], _floor_y - 20.0, 50.0))
		else:
			out.append(Vector3(r[1] + r[3] * 2.0 * T, r[2], 60.0))
	for pit in _pits:
		out.append(Vector3(pit[0], _floor_y - 8.0, 70.0))
	var cols := 0
	for c in _sap.keys():
		cols += 1
		if cols % 3 == 0:
			out.append(Vector3((c + 0.5) * T, _floor_y - 4.0, 46.0))
	for w in _waves:
		out.append(Vector3(w[0], _floor_y - 20.0, 80.0))
	if _vine > 0:
		out.append(Vector3(_vhead.x, _vhead.y, 60.0))
	return out


# ---------------------------------------------------------------------
#  Drawing
# ---------------------------------------------------------------------
func _draw() -> void:
	var fy := _floor_y - position.y
	# leaf pits
	for pit in _pits:
		_draw_pit(pit[0] - position.x, fy, pit[1])
	# sticky sap on the floor
	for c in _sap.keys():
		var x: float = (c + 0.5) * T - position.x
		var a: float = clampf(_sap[c] / 0.6, 0.0, 1.0)
		draw_rect(Rect2(x - 16, fy - 5, 32, 5), Color(Color("8a1410"), 0.9 * a))
		draw_rect(Rect2(x - 12, fy - 7, 14, 3), Color(Color("c8281e"), 0.8 * a))
		Shapes.disc(self, Vector2(x + float(c % 3) * 5.0 - 5.0, fy - 6), 3.0, Color(Color("e04a3a"), 0.7 * a))
	# roots
	for r in _roots:
		_draw_root(r)
	# souls rising to her
	var mouth := _mouth_pos() - position
	for s in _souls:
		var k: float = s[1] / 0.9
		var from: Vector2 = s[0] - position
		var pt := from.lerp(mouth, k * k) + Vector2(sin(k * 9.0 + from.x) * 12.0 * (1.0 - k), 0)
		Shapes.disc(self, pt, 6.0 * (1.0 - k * 0.5), Color(Color("b8ffd8"), 0.35))
		Shapes.disc(self, pt, 3.0, Color(Color("eafff4"), 0.9))
	# the scream's wave along the floor
	for w in _waves:
		var wx: float = w[0] - position.x
		for k in 3:
			var h := 26.0 - k * 7.0
			draw_colored_polygon(PackedVector2Array([Vector2(wx - w[1] * (18 + k * 10), fy), Vector2(wx - w[1] * (6 + k * 10), fy - h),
				Vector2(wx + w[1] * (8 - k * 10), fy)]), Color(Color("ff1e1e"), 0.75 - k * 0.2))
	var tint := Color(1, 1, 1, _alpha)
	if state == State.HURT and int(_t * 16.0) % 2 == 0:
		tint = Color(1, 0.6, 0.6, 1.0)
	var jitter := Vector2(sin(_t * 70.0), cos(_t * 63.0)) * 2.0 if _shake > 0.0 else Vector2.ZERO
	draw_willow(self, Vector2(0, -_lift) + jitter, facing, _t, _fert, _mouth, _strain, _sag, _legs, _lean, tint, _lift)
	if _vine > 0:
		_draw_vine(mouth, _vhead - position)
	if state == State.SYPHON:
		# a down arrow over her: jump on her!
		var bob := sin(_t * 6.0) * 4.0
		var top := _top() - position.y
		draw_colored_polygon(PackedVector2Array([Vector2(-9, top - 46 + bob), Vector2(9, top - 46 + bob), Vector2(0, top - 32 + bob)]),
			Color("b8ffd8"))


func _draw_pit(x: float, fy: float, age: float) -> void:
	var form := clampf(age / 0.8, 0.0, 1.0)
	var fade := clampf((PIT_TIME - age) / 0.5, 0.0, 1.0)
	var hw := PIT_W * 0.5
	# a dark hole under a mound of autumn leaves
	draw_rect(Rect2(x - hw, fy - 3, PIT_W, 3), Color(0, 0, 0, 0.8 * form * fade))
	var cols := [Color("c8281e"), Color("e0662a"), Color("a8341a"), Color("f0a040")]
	for i in 16:
		var lx := x - hw + 6.0 + float(i) * (PIT_W - 12.0) / 15.0
		var h := sin(float(i) / 15.0 * PI) * 12.0
		var drop := (1.0 - form) * (60.0 + float(i % 4) * 25.0)
		var ly := fy - 4.0 - h * form - drop + sin(_t * 3.0 + i) * 1.5
		Shot.draw_leaf(self, Vector2(lx, ly), float(i) * 1.7 + _t * (1.0 - form) * 4.0, 9.0, Color(cols[i % 4], fade * (0.4 + form * 0.6)))
	if form >= 1.0:
		# a faint swirl warns you it's a pit
		draw_arc(Vector2(x, fy - 6), hw * 0.6, _t * 2.0, _t * 2.0 + 2.0, 12, Color(Color("ffb060"), 0.35 * fade), 2.0)


func _draw_root(r: Array) -> void:
	var k := _root_out(r)
	var warn: bool = r[4] < r[5]
	var bark := Color("4a3028").lerp(Color("6a1a14"), _fert)
	var bark_lt := Color("7a5040").lerp(Color("a83020"), _fert)
	if r[0] == "floor":
		var x: float = r[1] - position.x
		var fy := _floor_y - position.y
		if warn:
			var pulse := 0.5 + 0.5 * sin(_t * 30.0)
			draw_line(Vector2(x - 12, fy - 1), Vector2(x - 2, fy - 4), Color(ORANGE, 0.5 + 0.5 * pulse), 2.0)
			draw_line(Vector2(x - 2, fy - 4), Vector2(x + 12, fy - 1), Color(ORANGE, 0.5 + 0.5 * pulse), 2.0)
			for i in 3:
				draw_rect(Rect2(x - 8 + i * 6, fy - 6 - pulse * 4.0 - i * 2, 3, 3), Color("6a4a3a"))
			return
		var h: float = r[6] * k
		if h < 4.0:
			return
		draw_colored_polygon(PackedVector2Array([Vector2(x - 13, fy), Vector2(x - 6, fy - h * 0.6), Vector2(x - 2, fy - h),
			Vector2(x + 4, fy - h * 0.75), Vector2(x + 13, fy)]), bark)
		draw_line(Vector2(x - 4, fy - 4), Vector2(x - 2, fy - h + 6), bark_lt, 2.0)
		draw_line(Vector2(x + 2, fy - h * 0.5), Vector2(x + 10, fy - h * 0.6), bark, 3.0)
	else:
		var x: float = r[1] - position.x
		var y: float = r[2] - position.y
		var s: float = r[3]
		if warn:
			var pulse := 0.5 + 0.5 * sin(_t * 30.0)
			draw_line(Vector2(x, y - 12), Vector2(x + s * 4, y), Color(ORANGE, 0.5 + 0.5 * pulse), 2.0)
			draw_line(Vector2(x + s * 4, y), Vector2(x, y + 12), Color(ORANGE, 0.5 + 0.5 * pulse), 2.0)
			return
		var l: float = r[6] * k
		if l < 4.0:
			return
		draw_colored_polygon(PackedVector2Array([Vector2(x, y - 11), Vector2(x + s * l * 0.7, y - 6), Vector2(x + s * l, y + 1),
			Vector2(x + s * l * 0.6, y + 7), Vector2(x, y + 11)]), bark)
		draw_line(Vector2(x + s * 6, y - 3), Vector2(x + s * (l - 10), y), bark_lt, 2.0)
		for i in 3:
			var bx := x + s * l * (0.25 + i * 0.22)
			draw_line(Vector2(bx, y - 5), Vector2(bx + s * 8, y - 14), bark, 2.0)


## The red vine: from her mouth to its striking head.
func _draw_vine(from: Vector2, head: Vector2) -> void:
	var pts := PackedVector2Array()
	var d := head - from
	var n := d.orthogonal().normalized()
	var coil := 1.0 if _vine == 1 else 0.25
	for i in 17:
		var k := i / 16.0
		var wig := sin(k * TAU * 1.5 + _t * 8.0) * 14.0 * coil * sin(k * PI)
		pts.append(from + d * k + n * wig)
	if _vine == 1:
		# coiled loops by her mouth
		for i in 3:
			draw_arc(from + Vector2(facing * 22.0, 16.0 + i * 11.0), 15.0 - i * 3.0, _t * 3.0 + i, _t * 3.0 + i + 5.0, 12,
				Color("9a1010"), 8.0)
	draw_polyline(pts, Color("5a0808"), 11.0)
	draw_polyline(pts, Color("c8281e"), 7.0)
	for i in range(2, 16, 3):
		var a := pts[i]
		draw_line(a, a + n * 7.0, Color("5a0808"), 2.0)
		draw_line(a, a - n * 7.0, Color("5a0808"), 2.0)
	# its head: a snake-like bud with a mouth
	var dir := d.normalized() if d.length() > 1.0 else Vector2(facing, 0)
	var hn := dir.orthogonal()
	draw_colored_polygon(PackedVector2Array([head - dir * 8.0 + hn * 9.0, head + dir * 14.0, head - dir * 8.0 - hn * 9.0]),
		Color("e0362a"))
	draw_line(head + dir * 2.0, head + dir * 14.0, Color("3a0404"), 2.0)
	Shapes.disc(self, head - dir * 2.0 + hn * 4.0, 2.0, Color("ffd23a"))
	Shapes.disc(self, head - dir * 2.0 - hn * 4.0, 2.0, Color("ffd23a"))
	if _vine == 1 and _state_time > 1.35 / _m() + 0.5:
		# about to strike: a flash on the target
		var tg := _vtarget - position
		draw_arc(tg, 14.0, 0.0, TAU, 16, Color(Color("ff3030"), 0.8), 2.0)


## The jumpscare and the escape buttons (on a CanvasLayer over the dark).
func draw_overlay(c: Control) -> void:
	var size := c.get_viewport_rect().size
	if _scare > 0.0:
		var a := clampf(_scare / 0.5, 0.0, 1.0)
		var pop := 1.0 + 0.15 * clampf((_scare - (SCARE_TIME - 0.12)) / 0.12, 0.0, 1.0)
		c.draw_rect(Rect2(Vector2.ZERO, size), Color(0.35, 0.0, 0.0, 0.45 * a))
		draw_scare_face(c, Vector2(size.x * 0.5, size.y * 0.36) + Vector2(sin(_t * 50.0), cos(_t * 47.0)) * 6.0,
			minf(size.x * 0.38, size.y * 0.6) * pop, a)
	if _vine == 4 and not _seq.is_empty():
		var w := 72.0
		var gap := 10.0
		var total := _seq.size() * w + (_seq.size() - 1) * gap
		var top := Vector2((size.x - total) * 0.5, 240.0)
		var shake := Vector2(sin(_t * 60.0) * 6.0, 0) if _seq_wrong > 0.0 else Vector2.ZERO
		c.draw_rect(Rect2(top - Vector2(20, 46) + shake, Vector2(total + 40, w + 62)), Color(0.08, 0.0, 0.02, 0.8))
		c.draw_string_outline(FONT, top + Vector2(0, -16) + shake, "ESCAPE! PRESS:", HORIZONTAL_ALIGNMENT_CENTER, total, 24, 6,
			Color(0, 0, 0))
		c.draw_string(FONT, top + Vector2(0, -16) + shake, "ESCAPE! PRESS:", HORIZONTAL_ALIGNMENT_CENTER, total, 24,
			Color("ffd23a"))
		for i in _seq.size():
			var r := Rect2(top + Vector2(i * (w + gap), 0) + shake, Vector2(w, w))
			var done := i < _seq_at
			var now := i == _seq_at
			var col := Color("2fd35b") if done else (Color("ff3030") if _seq_wrong > 0.0 else Color("3a1010"))
			if now and _seq_wrong <= 0.0:
				col = Color("c8281e").lerp(Color("ff8a2a"), 0.5 + 0.5 * sin(_t * 10.0))
			c.draw_rect(r, col)
			c.draw_rect(r, Color("ffd8c0"), false, 3.0)
			var label: String = KEY_LABELS[_seq[i]]
			var fs := 30 if label.length() == 1 else 20
			c.draw_string(FONT, r.position + Vector2(0, w * 0.5 + fs * 0.35), label, HORIZONTAL_ALIGNMENT_CENTER, w, fs,
				Color.WHITE)


## The giant red smile that jumps at the screen (TERROR).
static func draw_scare_face(ci: CanvasItem, c: Vector2, r: float, a: float) -> void:
	var red := Color(Color("ff1e1e"), a)
	var dark := Color(0.12, 0.0, 0.0, a)
	var yel := Color(Color("ffd23a"), a)
	# eyes: two slanted triangles
	for s in [-1.0, 1.0]:
		var e := c + Vector2(s * r * 0.42, -r * 0.32)
		ci.draw_colored_polygon(PackedVector2Array([e + Vector2(-s * r * 0.24, -r * 0.12), e + Vector2(s * r * 0.2, r * 0.02),
			e + Vector2(-s * r * 0.16, r * 0.1)]), yel)
		ci.draw_rect(Rect2(e - Vector2(r * 0.025, r * 0.02), Vector2(r * 0.05, r * 0.05)), dark)
	# the smile: a huge crescent with jagged teeth
	var top := PackedVector2Array()
	var bot := PackedVector2Array()
	for i in 21:
		var k := i / 20.0
		var x := lerpf(-r, r, k)
		top.append(c + Vector2(x, r * 0.08 + sin(k * PI) * r * 0.18))
		bot.append(c + Vector2(x, r * 0.08 + sin(k * PI) * r * 0.62))
	var mouth := PackedVector2Array(top)
	for i in range(bot.size() - 2, 0, -1):
		mouth.append(bot[i])
	ci.draw_colored_polygon(mouth, dark)
	ci.draw_polyline(top, red, r * 0.05)
	ci.draw_polyline(bot, red, r * 0.05)
	for i in 9:
		var k := (i + 0.5) / 9.0
		var tx := lerpf(-r * 0.9, r * 0.9, k)
		var ty := r * 0.08 + sin(k * PI) * r * 0.18
		ci.draw_colored_polygon(PackedVector2Array([c + Vector2(tx - r * 0.07, ty), c + Vector2(tx + r * 0.07, ty),
			c + Vector2(tx, ty + r * 0.16)]), Color(Color("fff0d8"), a))
		var by := r * 0.08 + sin(k * PI) * r * 0.6
		ci.draw_colored_polygon(PackedVector2Array([c + Vector2(tx - r * 0.06, by), c + Vector2(tx + r * 0.06, by),
			c + Vector2(tx, by - r * 0.12)]), Color(Color("fff0d8"), a))


## Also used for the editor and the website picture. `o` = the bottom of her
## trunk. `fert` 0 = her normal look (orange face), 1 = fertilized (red bark, a
## red/yellow face). `mouth` 0..1 open, `strain` 0..1 (Uproot's strained look),
## `sag` 0..1 (bent down, syphoning), `legs` 0..1 (standing up on her roots,
## `lift` px above the floor), `lean` -1..1.
static func draw_willow(ci: CanvasItem, o: Vector2, facing: float, t: float, fert: float = 0.0, mouth: float = 0.0,
		strain: float = 0.0, sag: float = 0.0, legs: float = 0.0, lean: float = 0.0, tint: Color = Color.WHITE,
		lift: float = 0.0) -> void:
	var a := tint.a
	var tm := Color(tint.r, tint.g, tint.b)
	var bark := Color(Color("3d302b").lerp(Color("6e1c15"), fert), a) * tm
	var bark_dk := Color(Color("1e1714").lerp(Color("360a06"), fert), a) * tm
	var bark_lt := Color(Color("66524a").lerp(Color("b03a22"), fert), a) * tm
	var eye := Color(ORANGE.lerp(Color("ffd23a"), fert), a)
	var glow := Color(Color("ff6a1a").lerp(Color("ff2a1e"), fert), a)
	var dark := Color(0.06, 0.02, 0.02, a)
	ci.draw_set_transform(o, 0.0, Vector2(facing, 1.0))
	var h := lerpf(TRUNK_H, SAG_H, sag)
	var top := Vector2(lean * 16.0 + sag * 12.0, -h)
	var sway := sin(t * 1.6)
	# roots: splayed on the ground, or legs she stands on (dangling in a jump)
	for s in [-1.0, -0.4, 0.4, 1.0]:
		var base := Vector2(s * 30.0, -6.0)
		if legs > 0.0:
			var foot := Vector2(s * 50.0 + sin(t * 9.0 + s * 3.0) * 4.0 * legs, minf(lift, 26.0))
			var knee := base.lerp(foot, 0.5) + Vector2(s * 14.0, -6.0 * legs)
			ci.draw_polyline(PackedVector2Array([base, knee, foot]), bark_dk, 11.0)
			ci.draw_polyline(PackedVector2Array([base, knee, foot]), bark, 6.0)
			ci.draw_line(foot, foot + Vector2(s * 10.0, 2.0), bark_dk, 4.0)
		else:
			ci.draw_colored_polygon(PackedVector2Array([base + Vector2(-9, -4), base + Vector2(9, -4),
				base + Vector2(s * 40.0, 6.0)]), bark_dk)
			ci.draw_line(base + Vector2(0, -2), base + Vector2(s * 34.0, 4.5), bark, 3.0)
	# crown: thick gnarled branches up, long thin willow strands drooping down
	var crown := [Vector2(-96, -54), Vector2(-70, -88), Vector2(-34, -106), Vector2(4, -112), Vector2(40, -104),
		Vector2(74, -84), Vector2(98, -50)]
	var tips := []
	for i in crown.size():
		var c: Vector2 = top + crown[i] * (1.0 - sag * 0.25) + Vector2(sway * 4.0, 0)
		var mid := top.lerp(c, 0.45) + Vector2(0, -22)
		ci.draw_polyline(PackedVector2Array([top + Vector2(0, 14), mid, c]), bark_dk, 13.0 - absf(i - 3.0) * 1.5)
		ci.draw_polyline(PackedVector2Array([top + Vector2(0, 14), mid, c]), bark, 9.0 - absf(i - 3.0) * 1.2)
		# twigs
		ci.draw_line(mid, mid + (mid - top) * 0.45 + Vector2(0, -18), bark, 3.0)
		ci.draw_line(c, c + (c - mid).normalized() * 18.0 + Vector2(0, -10), bark, 2.0)
		tips.append([c, mid])
	for i in tips.size():
		var c: Vector2 = tips[i][0]
		var mid: Vector2 = tips[i][1]
		# the drooping strands (whispering in the wind)
		for k in 4:
			var st := c.lerp(mid, k * 0.25)
			var hang := 70.0 + float((i * 3 + k) % 5) * 18.0 - sag * 24.0
			var wave := sin(t * 2.2 + i + k * 1.3) * 9.0
			var out := (c.x - top.x) * 0.08
			var pts := PackedVector2Array([st, st + Vector2(out + wave * 0.3, hang * 0.35),
				st + Vector2(out * 1.5 + wave * 0.7, hang * 0.7), st + Vector2(out * 1.8 + wave, hang)])
			ci.draw_polyline(pts, bark_lt, 1.8)
			if fert > 0.0:
				Shapes.disc(ci, pts[3], 2.4, Color(Color("ff3a1e"), a * fert * (0.6 + 0.4 * sin(t * 5.0 + i + k))))
	# trunk: a big gnarled trunk, wide at the roots, leaning
	var mx := top.x * 0.5
	var trunk := PackedVector2Array([Vector2(-50, 0), Vector2(-34, -16), Vector2(-30, -h * 0.35) + Vector2(mx * 0.6, 0),
		Vector2(-34, -h * 0.62) + Vector2(mx, 0), top + Vector2(-30, 10), top + Vector2(-18, -8), top + Vector2(-4, -2),
		top + Vector2(12, -10), top + Vector2(30, 8), Vector2(33, -h * 0.62) + Vector2(mx, 0),
		Vector2(29, -h * 0.35) + Vector2(mx * 0.6, 0), Vector2(35, -16), Vector2(51, 0)])
	ci.draw_colored_polygon(trunk, bark)
	ci.draw_polyline(trunk, bark_dk, 2.5)
	# light down one side, bark lines, a hollow knot
	ci.draw_colored_polygon(PackedVector2Array([Vector2(-30, -16), Vector2(-26, -h * 0.35) + Vector2(mx * 0.6, 0),
		Vector2(-29, -h * 0.62) + Vector2(mx, 0), top + Vector2(-24, 10), top + Vector2(-16, 12),
		Vector2(-20, -h * 0.62) + Vector2(mx, 0), Vector2(-18, -h * 0.35) + Vector2(mx * 0.6, 0), Vector2(-22, -16)]),
		Color(bark_lt, 0.45 * a))
	for i in 5:
		var x := -22.0 + i * 11.0
		ci.draw_polyline(PackedVector2Array([Vector2(x * 1.2, -6), Vector2(x + mx * 0.4 + sin(i * 2.0) * 3.0, -h * 0.25),
			Vector2(x * 0.9 + mx * 0.7, -h * 0.4 - (i % 2) * 10.0)]), bark_dk, 2.0)
	var knot := Vector2(16, -24) + Vector2(mx * 0.2, 0)
	Shapes.disc(ci, knot, 7.0, bark_dk)
	Shapes.disc(ci, knot, 4.0, Color(glow, 0.35 * a))
	ci.draw_line(top + Vector2(-20, 4), top + Vector2(20, 4), bark_lt, 2.0)
	# the face: big maniacal slanted eyes and a grin
	var f := top.lerp(Vector2(0, 0), 0.36) + Vector2(5, 0)
	var squint := strain * 5.0
	var drink := sag > 0.5
	for s in [-1.0, 1.0]:
		var e := f + Vector2(s * 14.0, -17.0)
		Shapes.disc(ci, e, 14.0, Color(glow, 0.22 * a * (0.35 if drink else 1.0)))
		if drink:
			# hollow and dim while she drinks souls
			ci.draw_colored_polygon(PackedVector2Array([e + Vector2(-6, -4), e + Vector2(6, -4), e + Vector2(5, 5),
				e + Vector2(-5, 5)]), dark)
			continue
		ci.draw_colored_polygon(PackedVector2Array([e + Vector2(-s * 11.0, -7.0 + squint), e + Vector2(s * 10.0, 1.0),
			e + Vector2(-s * 7.0, 5.0 - squint * 0.5)]), eye)
		ci.draw_rect(Rect2(e + Vector2(s * 1.0 - 2.0, -2.0), Vector2(4, 4)), dark)
		# brows: angry, and screwed up tight when she strains
		ci.draw_line(e + Vector2(-s * 13.0, -12.0 + squint * 0.6), e + Vector2(s * 9.0, -5.0 + strain * 3.0), bark_dk, 4.0)
	var my := f.y + 8.0
	if drink:
		# a little "o", sucking souls in
		Shapes.disc(ci, Vector2(f.x, my + 6.0), 9.0, Color(glow, 0.4 * a))
		Shapes.disc(ci, Vector2(f.x, my + 6.0), 6.0, dark)
	else:
		var open := mouth * 18.0
		var up := PackedVector2Array()
		var lo := PackedVector2Array()
		for i in 11:
			var k := i / 10.0
			var x := lerpf(-27.0, 27.0, k)
			var curve := sin(k * PI)
			up.append(Vector2(f.x + x, my - 5.0 + curve * 4.0 - (1.0 - curve) * 8.0 + strain * curve * 3.0))
			lo.append(Vector2(f.x + x, my - 5.0 + curve * (13.0 + open) - (1.0 - curve) * 8.0))
		var m_pts := PackedVector2Array(up)
		for i in range(lo.size() - 2, 0, -1):
			m_pts.append(lo[i])
		ci.draw_colored_polygon(m_pts, dark)
		if mouth > 0.2:
			Shapes.disc(ci, Vector2(f.x, my + 5.0 + open * 0.4), 3.0 + open * 0.35, Color(glow, 0.6 * a))
		ci.draw_polyline(up, Color(eye, a), 2.5)
		ci.draw_polyline(lo, Color(eye, a), 2.5)
		# jagged teeth, top and bottom
		for i in 5:
			var p1: Vector2 = up[1 + i * 2]
			ci.draw_colored_polygon(PackedVector2Array([p1 + Vector2(-3.5, 0), p1 + Vector2(3.5, 0), p1 + Vector2(0, 6)]),
				Color(Color("f0d8b0"), a))
		for i in 4:
			var p2: Vector2 = lo[2 + i * 2]
			ci.draw_colored_polygon(PackedVector2Array([p2 + Vector2(-3, 0), p2 + Vector2(0, -5), p2 + Vector2(3, 0)]),
				Color(Color("f0d8b0"), a))
	ci.draw_set_transform(Vector2.ZERO)


## The website and editor picture.
static func draw_whispering_willow(ci: CanvasItem, c: Vector2, t: float, fert: float = 0.0) -> void:
	draw_willow(ci, c, 1.0, t, fert, 0.25)


## Draws the jumpscare and the escape buttons for her.
class Overlay extends Control:
	var boss: Node2D

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_anchors_preset(Control.PRESET_FULL_RECT)

	func _draw() -> void:
		if is_instance_valid(boss):
			boss.draw_overlay(self)

