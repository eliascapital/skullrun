extends Node2D
## WILLIAM THE WARP DEMON (`p` in a level): a giant black devil with two
## floating hands that can turn into anything. Put him on the floor of an
## arena with a wall at each end, about 32 tiles wide, with the ceiling 12+
## tiles up (he hovers about 7 tiles up; his sheath sticks to that ceiling).
##
## He can't be hurt himself. Every ATTACKS_PER_EFFIGY attacks he gets tired and
## drops his EFFIGY (a little statue of himself) on the floor: jump on it (or
## slam it) before he grabs it back to crack it. Each crack takes one of his 6
## hit points, and every 2 cracks he changes phase:
##  1. NORMAL (yellow eyes): SHADOW BLADE (a low sweep, then a chop from
##     above), SHADOW HAMMER (his hands merge into a hammer that follows the
##     skull and pounds the ground: shockwaves) and SHADOW FLAIL (a ball on a
##     chain that shoots at the skull and is pulled back).
##  2. MANIACAL (red eyes): SHADOW FLAME (a flame jet out of a portal on the
##     wall he waves at), SHADOW CLAP (clap -> a shadow orb), WATCHER SNAP (5
##     watchers that go away when he drops his effigy) and SHADOW WARP (he
##     sinks into a portal and dives out of one over the skull).
##  3. AWAKENED (white eyes, his face cracked with light): DEVIL'S TRIHORN
##     (volleys of horn spikes), GLADIUS SPIN (the sheath sticks to the
##     ceiling, he spins like a tornado shooting bolts but never goes near the
##     walls, then the sheath falls where the floor glows), LUNAR BLAST (a new
##     moon and a full moon meet over the skull and blast down), PENTACLE
##     SQUEEZE (a pentacle round the skull that snaps shut: step out!) and
##     GRAVITY WELL (a black hole in the middle pulls for 2 s, then explodes).
## At 0 hit points: EVENT HORIZON. A cutscene in a dark room ("no... it's not
## over yet"), then he turns into a black hole that pulls the skull in for
## HOLE_TIME seconds while bits of the arena fly at it. Dying there only
## restarts the black hole (it has its own checkpoint).

signal defeated

const ShadowOrb = preload("res://scripts/objects/shadow_orb.gd")
const Watcher = preload("res://scripts/objects/watcher.gd")
const BossShockwave = preload("res://scripts/objects/boss_shockwave.gd")
const Shapes = preload("res://scripts/shapes.gd")
const FONT = preload("res://assets/fonts/rubik_medium.tres")

const BOSS_NAME := "WILLIAM"
const BOSS_TITLE := "WILLIAM THE WARP DEMON"
const MAX_HP := 6
const ATTACKS_PER_EFFIGY := 5
const T := 32.0
const HOVER := 7.2 * T  # body centre, above the floor
const MOVE_SPEED := 300.0
const WEAK_TIME := 5.0  # the effigy lies on the floor this long
const HOLE_TIME := 10.0  # EVENT HORIZON
const BLADE_LEN := 100.0
const FLAIL_LEN := 13.0 * T
const FLAIL_SPEED := 640.0
const FLAME_LEN := 12.0 * T  # Shadow Flame: from the wall to a bit past the middle
const SPIN_EDGE := 7.0 * T  # the gladius spin never comes closer to a wall than this
const WELL_BLAST := 4.5 * T
const PENTACLE_R := 54.0
const EFFIGY_SCALE := 1.5
const LUNAR_W := 4.0 * T
const YELLOW := Color("ffd23a")
const RED := Color("ff2a2a")
const WHITE := Color("ffffff")
const BODY := Color("0d0812")
const RIM := Color("5a3488")
const GLOW := Color("b06cff")
const ATTACKS := [["blade", "hammer", "flail"], ["flame", "clap", "snap", "warp"],
	["trihorn", "gladius", "lunar", "pentacle", "well"]]

enum State { WAIT, RISE, INTRO, MOVE, BLADE, HAMMER, FLAIL, FLAME, CLAP, SNAP, WARP, TRIHORN, GLADIUS, LUNAR,
	PENTACLE, WELL, OFFER, WEAK, GRAB, HURT, SHIFT, FALL, HORIZON, HOLE, DEAD }

var level: Node2D
var hp := MAX_HP
var phase := 0
var state := State.WAIT
var facing := -1.0

var _state_time := 0.0
var _t := 0.0
var _floor_y := 0.0
var _ceil_y := 0.0
var _left := 0.0
var _right := 0.0
var _home := Vector2.ZERO
var _queue: Array = []
var _attacks := 0  # attacks since the effigy was last dropped
var _pending := ""  # the attack after this MOVE
var _move_to := 0.0
var _did := 0  # steps of the current attack that have happened
var _rng := RandomNumberGenerator.new()
var _eyes := 0.0  # 0 yellow, 1 red, 2 white (blends while he changes)
var _crack := 0.0  # his face cracking open (awakened)
var _alpha := 0.0
var _speech := ""
var _speech_t := 0.0
var _grace := 0.0

# the hands: 0 = left, 1 = right
var _hands := [Vector2.ZERO, Vector2.ZERO]
var _hand_to := [Vector2.ZERO, Vector2.ZERO]
var _form := ["hand", "hand"]
var _angle := [0.0, 0.0]
var _hot := [false, false]
var _free := [true, true]  # true = drifts to its rest spot by itself
var _merged := false
var _ball := Vector2.ZERO  # the flail's ball
var _ball_dir := Vector2.ZERO
var _ball_out := 0  # 0 home, 1 flying out, 2 holding, 3 pulled back
var _ball_t := 0.0
var _target := Vector2.ZERO
var _warn_x := INF  # a glowing warning line on the floor
var _shadow_x := INF  # the hammer's shadow
var _spin := false

# the effigy
var _effigy := "none"  # none, held, fall, floor, back
var _effigy_pos := Vector2.ZERO
var _effigy_vy := 0.0

# spells, drawn by the fx layer: dictionaries with a "kind"
var _spells: Array = []
var _fx: Node2D
var _scene_layer: CanvasLayer
var _scene: Node2D
var _horizon_reached := false
var _hole := Vector2.ZERO
var _hole_delay := 0.0
var _debris_t := 0.0
var _debris_side := 1.0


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
	var y := _floor_y - 48.0
	while y > 0.0 and not level.is_solid_at(Vector2(position.x, y)):
		y -= T
	_ceil_y = floorf(y / T) * T + T if y > 0.0 else _floor_y - 13.0 * T
	_home = Vector2(position.x, _floor_y - HOVER)
	position = _home
	_rng.seed = 80
	_fx = Node2D.new()
	_fx.top_level = true
	_fx.z_index = 3
	_fx.draw.connect(_draw_fx)
	add_child(_fx)
	_rest_hands(true)


func _player() -> Node2D:
	return level.player if level else null


func _mid() -> float:
	return (_left + _right) * 0.5


func _arm(i: int) -> int:
	## The hand on the side he faces (0 or 1), or the other one.
	return (1 if facing > 0.0 else 0) if i == 0 else (0 if facing > 0.0 else 1)


func _rest_spot(i: int) -> Vector2:
	var s := -1.0 if i == 0 else 1.0
	return position + Vector2(s * 104.0, 36.0 + sin(_t * 2.2 + i) * 6.0)


func _rest_hands(snap: bool = false) -> void:
	for i in 2:
		_free[i] = true
		_hot[i] = false
		_form[i] = "hand"
		_angle[i] = PI * 0.5 + (0.35 if i == 1 else -0.35)
		if snap:
			_hands[i] = _rest_spot(i)
	_merged = false
	_spin = false


# ---------------------------------------------------------------------
#  Brain
# ---------------------------------------------------------------------
func _physics_process(delta: float) -> void:
	_t += delta
	_state_time += delta
	_speech_t -= delta
	_grace -= delta
	queue_redraw()
	_fx.queue_redraw()
	var p := _player()
	if p == null:
		return
	for i in 2:
		if _free[i]:
			_hand_to[i] = _rest_spot(i)
			_hands[i] = (_hands[i] as Vector2).lerp(_hand_to[i], minf(1.0, 9.0 * delta))
	_update_spells(delta, p)
	_update_effigy(delta)
	match state:
		State.WAIT:
			_alpha = 0.0
			var px := p.global_position.x
			if not p.dead and not p.frozen and px > _left + 64.0 and px < _right - 64.0 \
					and absf(p.global_position.y - _floor_y) < 7 * T:
				_set_state(State.RISE)
				_spells.append({"kind": "portal", "pos": Vector2(_home.x, _floor_y - 4.0), "t": 0.0, "life": 2.0,
					"flat": true})
				Sfx.play("void", 1.0)
				level.hud.show_boss_bar(BOSS_NAME, MAX_HP)
		State.RISE:
			var k := clampf((_state_time - 0.3) / 1.5, 0.0, 1.0)
			position.y = lerpf(_floor_y + 60.0, _home.y, ease(k, 0.5))
			_alpha = k
			_rest_hands(true)
			if k >= 1.0:
				level.shake(10.0, 0.6)
				Sfx.play("roar", 0.6)
				_face_player()
				_set_state(State.INTRO)
				_say("So... you got through\nthe Reaper's clockworks.", 2.4)
				level.hud.show_banner("%s\nWhen he drops his effigy, jump on it!" % BOSS_TITLE, 3.0, 24)
		State.INTRO:
			if _state_time > 2.4 and _did == 0:
				_did = 1
				_say("I am WILLIAM.\nNOBODY gets past me!", 2.0)
				Sfx.play("laugh", 0.6)
			if _state_time > 4.4:
				_next()
		State.MOVE:
			_face_player()
			var dx := _move_to - position.x
			position.x += clampf(dx, -MOVE_SPEED * delta, MOVE_SPEED * delta)
			position.y = lerpf(position.y, _home.y + sin(_t * 1.7) * 8.0, minf(1.0, 4.0 * delta))
			if (absf(dx) < 6.0 and _state_time > 0.35) or _state_time > 1.2:
				_start(_pending)
		State.BLADE:
			_do_blade(p, delta)
		State.HAMMER:
			_do_hammer(p, delta)
		State.FLAIL:
			_do_flail(p, delta)
		State.FLAME:
			_do_flame(p)
		State.CLAP:
			_do_clap(p, delta)
		State.SNAP:
			_do_snap()
		State.WARP:
			_do_warp(p, delta)
		State.TRIHORN:
			_do_trihorn(p)
		State.GLADIUS:
			_do_gladius(p, delta)
		State.LUNAR:
			if _did == 0:
				_did = 1
				_lift_hands()
				_spells.append({"kind": "lunar", "t": 0.0, "x": p.global_position.x})
				_say("LUNAR BLAST!", 1.2)
				Sfx.play("cast", 0.6)
			if _state_time > 2.9:
				_done()
		State.PENTACLE:
			if _did == 0:
				_did = 1
				_lift_hands()
				_spells.append({"kind": "pentacle", "t": 0.0, "pos": p.global_position})
				_say("PENTACLE SQUEEZE!", 1.2)
				Sfx.play("cast", 0.9)
			if _state_time > 2.0:
				_done()
		State.WELL:
			if _did == 0:
				_did = 1
				_lift_hands()
				_spells.append({"kind": "well", "t": 0.0, "pos": Vector2(_mid(), _floor_y - 3.0 * T)})
				_say("GRAVITY WELL!", 1.2)
				Sfx.play("void", 1.3)
			if _state_time > 3.2:
				_done()
		State.OFFER:
			_do_offer()
		State.WEAK:
			position.y = lerpf(position.y, _home.y - 30.0 + sin(_t * 1.2) * 6.0, minf(1.0, 3.0 * delta))
			if _state_time > WEAK_TIME:
				_set_state(State.GRAB)
				_effigy = "back"
				_say("HA! TOO SLOW!", 1.4)
				Sfx.play("laugh", 0.7)
		State.GRAB:
			if _effigy == "none":
				_attacks = 0
				_next()
		State.HURT:
			if _state_time > 1.3 and _effigy == "none":
				if hp <= 0:
					_fall()
				elif hp == 4 or hp == 2:
					_shift()
				else:
					_attacks = 0
					_next()
		State.SHIFT:
			var goal := 1.0 if phase == 1 else 2.0
			_eyes = lerpf(goal - 1.0, goal, clampf(_state_time / 1.2, 0.0, 1.0))
			if phase == 2:
				_crack = clampf((_state_time - 0.4) / 1.2, 0.0, 1.0)
			if int(_state_time * 10.0) % 3 == 0:
				level.shake(5.0, 0.1)
			if _state_time > 2.8:
				_attacks = 0
				_next()
		State.FALL:
			position.y = lerpf(position.y, _floor_y - 90.0, minf(1.0, 2.0 * delta))
			if _state_time > 1.6:
				_start_horizon(p)
		State.HORIZON:
			_do_horizon(p)
		State.HOLE:
			_do_hole(p, delta)
		State.DEAD:
			if _state_time > 1.2:
				defeated.emit()
				queue_free()
				return
	_check_player(p)


func _set_state(s: State) -> void:
	state = s
	_state_time = 0.0
	_did = 0


func _say(text: String, time: float = 1.4) -> void:
	_speech = text
	_speech_t = time


func _face_player() -> void:
	var p := _player()
	if p:
		var d := p.global_position.x - position.x
		if absf(d) > 6.0:
			facing = signf(d)


## Five attacks from this phase's list, shuffled: no attack twice in a row, no
## Watcher Snap twice in one round, and Pentacle Squeeze is never followed
## straight away by Gravity Well (that would be too much at once).
func _make_queue() -> void:
	var list: Array = ATTACKS[phase]
	var last := ""
	var tries := 0
	while true:
		_queue.clear()
		var pool: Array = []
		while _queue.size() < ATTACKS_PER_EFFIGY:
			if pool.is_empty():
				pool = list.duplicate()
				for i in range(pool.size() - 1, 0, -1):
					var j := _rng.randi_range(0, i)
					var tmp = pool[i]
					pool[i] = pool[j]
					pool[j] = tmp
			_queue.append(pool.pop_back())
		var ok := true
		var prev := last
		var snaps := 0
		for a in _queue:
			if a == prev or (prev == "pentacle" and a == "well"):
				ok = false
			if a == "snap":
				snaps += 1
			prev = a
		tries += 1
		if (ok and snaps <= 1) or tries > 40:
			break


func _next() -> void:
	_rest_hands()
	_warn_x = INF
	_shadow_x = INF
	if _attacks >= ATTACKS_PER_EFFIGY:
		_set_state(State.OFFER)
		_say("*HUFF* *PUFF*...", 1.2)
		return
	if _queue.is_empty():
		_make_queue()
	_pending = _queue.pop_front()
	var p := _player()
	var side := signf(position.x - p.global_position.x + 0.01)
	var tx := p.global_position.x + side * 6.0 * T
	if tx < _left + 3.0 * T or tx > _right - 3.0 * T:
		tx = p.global_position.x - side * 6.0 * T
	_move_to = clampf(tx, _left + 3.0 * T, _right - 3.0 * T)
	if _pending in ["gladius", "well", "lunar"]:
		_move_to = clampf(_mid() + _rng.randf_range(-3.0, 3.0) * T, _left + 3.0 * T, _right - 3.0 * T)
	_set_state(State.MOVE)


func _start(attack: String) -> void:
	_face_player()
	match attack:
		"blade":
			_set_state(State.BLADE)
			_say("SHADOW BLADE!", 1.0)
		"hammer":
			_set_state(State.HAMMER)
			_say("SHADOW HAMMER!", 1.0)
		"flail":
			_set_state(State.FLAIL)
			_say("SHADOW FLAIL!", 1.0)
		"flame":
			_set_state(State.FLAME)
			_say("SHADOW FLAME!", 1.0)
		"clap":
			_set_state(State.CLAP)
			_say("SHADOW CLAP!", 1.0)
		"snap":
			if _watchers() >= 3:
				_set_state(State.CLAP)  # plenty of watchers about already
				_say("SHADOW CLAP!", 1.0)
			else:
				_set_state(State.SNAP)
				_say("WATCHERS!\nCOME TO ME!", 1.2)
		"warp":
			_set_state(State.WARP)
			_say("SHADOW WARP!", 1.0)
		"trihorn":
			_set_state(State.TRIHORN)
			_say("DEVIL'S TRIHORN!", 1.0)
		"gladius":
			_set_state(State.GLADIUS)
			_say("GLADIUS SPIN!", 1.0)
		"lunar":
			_set_state(State.LUNAR)
		"pentacle":
			_set_state(State.PENTACLE)
		"well":
			_set_state(State.WELL)


func _done() -> void:
	_attacks += 1
	_next()


func _lift_hands() -> void:
	for i in 2:
		_free[i] = false
		_form[i] = "hand"
		var s := -1.0 if i == 0 else 1.0
		_hand_to[i] = position + Vector2(s * 70.0, -120.0)
		_angle[i] = -PI * 0.5 + s * 0.3
	var tw := create_tween()
	tw.tween_method(func(k: float):
		for i in 2:
			_hands[i] = (_hands[i] as Vector2).lerp(_hand_to[i], k), 0.0, 1.0, 0.3)


# ---------------------------------------------------------------------
#  NORMAL attacks
# ---------------------------------------------------------------------
func _do_blade(p: Node2D, delta: float) -> void:
	var a := _arm(0)
	var b := _arm(1)
	var st := _state_time
	if st < 0.35:
		_form[a] = "blade"
		_form[b] = "blade"
	if st < 0.85:
		# wind-up: the sweeping blade goes down low, behind him
		_free[a] = false
		var start := Vector2(clampf(position.x - facing * 0.5 * T, _left + 20.0, _right - 20.0), _floor_y - 18.0)
		_hands[a] = (_hands[a] as Vector2).lerp(start, minf(1.0, 8.0 * delta))
		_angle[a] = 0.0 if facing > 0.0 else PI
		if st > 0.6 and _did == 0:
			_did = 1
			Sfx.play("dash", 0.6)
	elif st < 1.2:
		# slash 1: a low sweep along the floor (jump it!)
		_hot[a] = true
		var k := (st - 0.85) / 0.35
		var x0 := position.x - facing * 0.5 * T
		var x1 := clampf(position.x + facing * 9.0 * T, _left + 20.0, _right - 20.0)
		_hands[a] = Vector2(lerpf(x0, x1, k), _floor_y - 18.0)
		_angle[a] = 0.0 if facing > 0.0 else PI
	elif st < 1.9:
		# slash 2: the other blade rises over where the skull is, and chops
		_hot[a] = false
		_free[a] = true
		_free[b] = false
		if _did < 2:
			_did = 2
			_target.x = clampf(p.global_position.x, _left + 24.0, _right - 24.0)
			Sfx.play("thwip", 0.6)
		_warn_x = _target.x
		_hands[b] = (_hands[b] as Vector2).lerp(Vector2(_target.x, _floor_y - 7.0 * T), minf(1.0, 9.0 * delta))
		_angle[b] = PI * 0.5
	elif st < 2.05:
		_hot[b] = true
		var k2 := (st - 1.9) / 0.15
		_hands[b] = Vector2(_target.x, lerpf(_floor_y - 7.0 * T, _floor_y - BLADE_LEN - 6.0, k2))
		if _did < 3 and k2 > 0.9:
			_did = 3
			level.shake(8.0, 0.25)
			Sfx.play("slam", 1.2)
	elif st < 2.4:
		_hands[b] = Vector2(_target.x, _floor_y - BLADE_LEN - 6.0)
		_hot[b] = st < 2.15
		_warn_x = INF
	else:
		_done()


func _do_hammer(p: Node2D, delta: float) -> void:
	var a := _arm(0)
	var b := _arm(1)
	var st := _state_time
	_free[a] = false
	_free[b] = false
	if st < 0.45:
		# the hands come together over his head...
		var top := position + Vector2(0, -110)
		_hands[a] = (_hands[a] as Vector2).lerp(top, minf(1.0, 10.0 * delta))
		_hands[b] = (_hands[b] as Vector2).lerp(top, minf(1.0, 10.0 * delta))
		_angle[a] = PI * 0.5
		_target = top
	elif st < 1.65:
		# ...merge into one big hammer that follows the skull
		if _did == 0:
			_did = 1
			_merged = true
			_form[a] = "hammer"
			Sfx.play("morph", 0.6)
		var ty := _floor_y - 6.5 * T - (20.0 if st > 1.45 else 0.0)
		if st < 1.45:
			_target.x = move_toward(_target.x, clampf(p.global_position.x, _left + 40.0, _right - 40.0), 300.0 * delta)
		_target.y = lerpf(_target.y, ty, minf(1.0, 6.0 * delta))
		_hands[a] = _target
		_hands[b] = _target
		_angle[a] = PI * 0.5
		_shadow_x = _target.x
	elif st < 1.8:
		# POUND
		_hot[a] = true
		var k := (st - 1.65) / 0.15
		var y1 := _floor_y - 34.0 - 70.0
		_hands[a] = Vector2(_target.x, lerpf(_floor_y - 6.5 * T - 20.0, y1, k * k))
		_hands[b] = _hands[a]
	elif st < 2.4:
		_hands[a] = Vector2(_target.x, _floor_y - 104.0)
		_hands[b] = _hands[a]
		_hot[a] = st < 1.95
		_shadow_x = INF
		if _did < 2:
			_did = 2
			level.shake(14.0, 0.5)
			Sfx.play("slam", 0.6)
			Sfx.play("boom", 0.8)
			for d in [-1.0, 1.0]:
				var w := BossShockwave.new()
				w.dir = d
				w.tint = GLOW
				w.is_solid = level.is_solid_at
				w.position = Vector2(_target.x + d * 40.0, _floor_y)
				get_parent().add_child(w)
	else:
		_hot[a] = false
		_merged = false
		_done()


func _do_flail(p: Node2D, delta: float) -> void:
	var a := _arm(0)
	var st := _state_time
	_free[a] = false
	_form[a] = "flail"
	var hand_at := position + Vector2(facing * 110.0, 10.0)
	_hands[a] = (_hands[a] as Vector2).lerp(hand_at, minf(1.0, 8.0 * delta))
	if _ball_out == 0:
		# winding up: the ball whirls round over his hand
		var ang := _t * 12.0
		_ball = (_hands[a] as Vector2) + Vector2(cos(ang), sin(ang) * 0.5) * 34.0 + Vector2(0, -20)
		_hot[a] = true
		if st > 1.0:
			_ball_out = 1
			_ball_t = 0.0
			_ball = _hands[a]
			_ball_dir = (p.global_position - _ball).normalized()
			Sfx.play("dash", 0.5)
	else:
		_ball_t += delta
		var reach := (_ball - (_hands[a] as Vector2)).length()
		match _ball_out:
			1:
				_ball += _ball_dir * FLAIL_SPEED * delta
				if reach > FLAIL_LEN or level.is_solid_at(_ball + _ball_dir * 14.0) or _ball.y > _floor_y - 14.0:
					_ball_out = 2
					_ball_t = 0.0
					level.shake(5.0, 0.15)
					Sfx.play("crumble", 1.2)
			2:
				if _ball_t > 0.3:
					_ball_out = 3
			3:
				_ball = _ball.move_toward(_hands[a], 640.0 * delta)
				if _ball.distance_to(_hands[a]) < 10.0:
					_ball_out = 0
					_hot[a] = false
					_done()


# ---------------------------------------------------------------------
#  MANIACAL attacks
# ---------------------------------------------------------------------
func _do_flame(p: Node2D) -> void:
	var st := _state_time
	if (st > 0.3 and _did == 0) or (st > 1.4 and _did == 1):
		var side := -1.0 if p.global_position.x < _mid() else 1.0
		if _did == 1:
			side = -side
		_did += 1
		# he waves a hand at a wall, and a flame bursts out of a portal there
		var i := 1 if side > 0.0 else 0
		_free[i] = false
		_form[i] = "hand"
		_hand_to[i] = position + Vector2(side * 140.0, -10.0)
		_angle[i] = 0.0 if side > 0.0 else PI
		var hi := i
		create_tween().tween_method(func(k: float): _hands[hi] = (_hands[hi] as Vector2).lerp(_hand_to[hi], k), 0.0, 1.0, 0.25)
		var lane := clampf(p.global_position.y, _ceil_y + 48.0, _floor_y - 16.0)
		var wall := _right if side > 0.0 else _left
		_spells.append({"kind": "flame", "t": 0.0, "pos": Vector2(wall, lane), "dir": -side, "len": FLAME_LEN})
		Sfx.play("cast", 0.7)
	if st > 0.9:
		_free[0] = true
	if st > 2.0:
		_free[1] = true
	if st > 3.0:
		_done()


func _do_clap(p: Node2D, delta: float) -> void:
	var st := _state_time
	var front := position + Vector2(facing * 80.0, 46.0)
	for i in 2:
		_free[i] = false
		_form[i] = "hand"
	for n in 2:
		var t0 := 0.15 + n * 0.85
		var s0 := st - t0
		if s0 < 0.0 or s0 > 0.85:
			continue
		if s0 < 0.4:
			# hands apart...
			_hands[0] = (_hands[0] as Vector2).lerp(front + Vector2(-70, -10), minf(1.0, 10.0 * delta))
			_hands[1] = (_hands[1] as Vector2).lerp(front + Vector2(70, -10), minf(1.0, 10.0 * delta))
			_angle[0] = 0.0
			_angle[1] = PI
		elif s0 < 0.52:
			var k := (s0 - 0.4) / 0.12
			_hands[0] = (front + Vector2(-70, -10)).lerp(front + Vector2(-16, 0), k)
			_hands[1] = (front + Vector2(70, -10)).lerp(front + Vector2(16, 0), k)
		elif _did == n:
			# ...CLAP!
			_did = n + 1
			Sfx.play("clap", 0.8)
			level.shake(4.0, 0.12)
			_spells.append({"kind": "ring", "t": 0.0, "pos": front})
			var o := ShadowOrb.new()
			o.position = front
			o.velocity = (p.global_position - front).normalized() * 330.0
			o.radius = 14.0
			o.is_solid = level.is_solid_at
			o.add_to_group("boss_projectile")
			get_parent().add_child(o)
	if st > 2.1:
		_done()


func _do_snap() -> void:
	var st := _state_time
	var a := _arm(0)
	_free[a] = false
	_form[a] = "fist"
	_hands[a] = (_hands[a] as Vector2).lerp(position + Vector2(facing * 90.0, -70.0), 0.2)
	_angle[a] = -PI * 0.5
	if st > 0.6 and _did == 0:
		_did = 1
		Sfx.play("snap", 1.0)
		_spells.append({"kind": "ring", "t": 0.0, "pos": _hands[a]})
		var w := _right - _left
		for i in 5:
			var wa := Watcher.new()
			wa.summoned = true
			wa.position = Vector2(_left + w * (i + 1) / 6.0, _floor_y - (5.0 + (i % 2) * 2.5) * T)
			wa.player = _player()
			wa.is_solid = level.is_solid_at
			get_parent().add_child(wa)
		Sfx.play("vanish", 0.6)
	if st > 1.5:
		_done()


func _watchers() -> int:
	var n := 0
	for o in get_tree().get_nodes_in_group("boss_projectile"):
		if o is Watcher and not o.is_queued_for_deletion() and not o.is_defeated():
			n += 1
	return n


func _do_warp(p: Node2D, delta: float) -> void:
	var st := _state_time
	if st < 0.5:
		# sinks into a shadow portal
		if _did == 0:
			_did = 1
			_spells.append({"kind": "portal", "t": 0.0, "pos": position + Vector2(0, 20), "life": 0.9})
			Sfx.play("warp", 0.5)
		_alpha = 1.0 - st / 0.5
	elif st < 1.25:
		if _did == 1:
			_did = 2
			_target = Vector2(clampf(p.global_position.x, _left + 2.0 * T, _right - 2.0 * T), _floor_y - 8.0 * T)
			_spells.append({"kind": "portal", "t": 0.0, "pos": _target, "life": 1.4, "flat": true})
			position = _target + Vector2(0, -40)
			reset_physics_interpolation()
			_rest_hands(true)
			Sfx.play("warp", 0.7)
		_warn_x = _target.x
		_alpha = 0.0
	elif st < 2.0:
		# ...and dives out of one over the skull
		_alpha = 1.0
		var land := _floor_y - 62.0
		if position.y < land:
			position.y = minf(land, position.y + 950.0 * delta)
			if position.y >= land and _did == 2:
				_did = 3
				_warn_x = INF
				level.shake(14.0, 0.45)
				Sfx.play("slam", 0.5)
				for d in [-1.0, 1.0]:
					var w := BossShockwave.new()
					w.dir = d
					w.tint = GLOW
					w.is_solid = level.is_solid_at
					w.position = Vector2(position.x + d * 70.0, _floor_y)
					get_parent().add_child(w)
	elif st < 2.7:
		position.y = lerpf(position.y, _home.y, minf(1.0, 4.0 * delta))
	else:
		_done()


# ---------------------------------------------------------------------
#  AWAKENED attacks
# ---------------------------------------------------------------------
func _horns() -> Vector2:
	return position + Vector2(0, -118)


func _do_trihorn(p: Node2D) -> void:
	var st := _state_time
	if st < 0.8:
		return  # the horns glow (see _draw)
	var volley := int((st - 0.8) / 0.38)
	if volley < 3 and _did == volley:
		_did += 1
		var from := _horns()
		var aim := (p.global_position - from).angle()
		var off := 0.0 if volley != 1 else 0.5
		for k in 5:
			var s := ShadowOrb.new()
			s.look = "spike"
			s.color = Color("e8d8ff")
			s.radius = 8.0
			s.position = from
			s.velocity = Vector2.from_angle(aim + (k - 2 + off) * deg_to_rad(11.0)) * 400.0
			s.is_solid = level.is_solid_at
			s.life = 4.0
			s.add_to_group("boss_projectile")
			get_parent().add_child(s)
		Sfx.play("thwip", 0.8 + volley * 0.15)
	if st > 2.3:
		_done()


func _do_gladius(p: Node2D, delta: float) -> void:
	var st := _state_time
	var a := _arm(0)
	var b := _arm(1)
	if st < 0.5:
		_free[a] = false
		_form[a] = "gladius"
		_angle[a] = -PI * 0.5
		_hands[a] = (_hands[a] as Vector2).lerp(position + Vector2(facing * 90.0, -40.0), minf(1.0, 8.0 * delta))
	elif _did == 0:
		# the sheath flies up and sticks in the ceiling
		_did = 1
		var sx := clampf(p.global_position.x, _left + 8.0 * T, _right - 8.0 * T)
		_spells.append({"kind": "sheath", "t": 0.0, "pos": _hands[b], "from": _hands[b], "x": sx,
			"fall": 4.9, "y": _ceil_y + 34.0})
		Sfx.play("thwip", 0.5)
	if st < 1.0:
		_warn_x = clampf(position.x, _left + SPIN_EDGE, _right - SPIN_EDGE)  # he's coming down here
	if st > 0.5 and st < 1.0:
		position = position.lerp(Vector2(clampf(position.x, _left + SPIN_EDGE, _right - SPIN_EDGE), _floor_y - 62.0),
			minf(1.0, 6.0 * delta))
	elif st >= 1.0 and st < 5.0:
		# SPIN like a tornado, shooting bolts (never near the walls)
		if not _spin:
			_spin = true
			_warn_x = INF
			_move_to = _right - SPIN_EDGE if p.global_position.x > position.x else _left + SPIN_EDGE
			Sfx.play("roar", 1.3)
		var dx := _move_to - position.x
		position.x += clampf(dx, -230.0 * delta, 230.0 * delta)
		position.y = _floor_y - 62.0
		if absf(dx) < 4.0:
			_move_to = _left + SPIN_EDGE if _move_to > _mid() else _right - SPIN_EDGE
		for i in 2:
			_free[i] = false
			var ang := _t * 16.0 + i * PI
			_hands[i] = position + Vector2(cos(ang) * 60.0, sin(ang) * 14.0 - 10.0)
		if int(st / 0.2) != int((st - delta) / 0.2):
			var bolt := ShadowOrb.new()
			bolt.look = "bolt"
			bolt.color = Color("d8c0ff")
			bolt.radius = 6.0
			var ang2 := _rng.randf_range(-PI * 0.95, -PI * 0.05)
			bolt.position = position + Vector2.from_angle(ang2) * 40.0
			bolt.velocity = Vector2.from_angle(ang2) * 320.0
			bolt.max_dist = 2.5 * T
			bolt.is_solid = level.is_solid_at
			bolt.add_to_group("boss_projectile")
			get_parent().add_child(bolt)
		if int(st * 4.0) != int((st - delta) * 4.0):
			Sfx.play("dash", 0.4)
	elif st >= 5.0 and st < 6.0:
		_spin = false
		_rest_hands()
		position.y = lerpf(position.y, _home.y, minf(1.0, 4.0 * delta))
	elif st >= 6.0:
		_done()


# ---------------------------------------------------------------------
#  The effigy
# ---------------------------------------------------------------------
func _do_offer() -> void:
	var st := _state_time
	var i := 1
	_free[i] = false
	_hands[i] = (_hands[i] as Vector2).lerp(position + Vector2(40.0, -150.0), 0.15)
	_angle[i] = -PI * 0.5
	if _did == 0:
		_did = 1
		_effigy = "held"
	if st > 0.8 and _did == 1:
		# he's worn out, and it slips out of his hand
		_did = 2
		_effigy = "fall"
		_effigy_vy = 0.0
		_clear_projectiles()
		_say("NO! MY EFFIGY!", 1.4)
		Sfx.play("groan", 0.6)
	if st > 1.0 and _effigy == "floor":
		_rest_hands()
		_set_state(State.WEAK)


func _update_effigy(delta: float) -> void:
	match _effigy:
		"held":
			_effigy_pos = (_hands[1] as Vector2) + Vector2(0, -18)
		"fall":
			_effigy_vy += 1500.0 * delta
			_effigy_pos.y += _effigy_vy * delta
			_effigy_pos.x = clampf(_effigy_pos.x, _left + 24.0, _right - 24.0)
			if _effigy_pos.y >= _floor_y:
				_effigy_pos.y = _floor_y
				_effigy = "floor"
				level.shake(4.0, 0.15)
				Sfx.play("crumble", 0.8)
		"back":
			_effigy_pos = _effigy_pos.move_toward(position, 700.0 * delta)
			if _effigy_pos.distance_to(position) < 12.0:
				_effigy = "none"


## The skull on the effigy (a stomp or a slam) cracks it.
func _check_effigy(p: Node2D) -> void:
	if state != State.WEAK or _effigy != "floor":
		return
	var d: Vector2 = p.global_position - _effigy_pos
	var stomp: bool = absf(d.x) < 28.0 and d.y > -72.0 and p.is_falling_onto(_floor_y - 40.0)
	var slam: bool = p.is_slamming() and absf(d.x) < 48.0 and d.y > -80.0
	if stomp or slam:
		_take_hit(p)


func _take_hit(p: Node2D) -> void:
	if hp <= 0:
		return
	hp -= 1
	p.bounce()
	p.knockback(signf(p.global_position.x - _effigy_pos.x + 0.01) * 300.0)
	level.hud.set_boss_hp(hp)
	level.shake(10.0, 0.35)
	_clear_projectiles()
	_queue.clear()
	_rest_hands()
	_warn_x = INF
	_shadow_x = INF
	_alpha = 1.0
	_ball_out = 0
	if _effigy == "none":
		_effigy_pos = position + Vector2(0, 40)
	Sfx.play("boss_hit")
	Sfx.play("crumble", 0.6)
	if hp <= 0:
		_effigy = "floor" if _effigy == "floor" else "fall"
		_effigy_vy = 0.0
		_set_state(State.FALL)
		level.hud.hide_boss_bar()
		_say("NO... NO!", 1.6)
		Sfx.play("roar", 0.5)
		return
	_effigy = "back"
	_set_state(State.HURT)
	_say(["AAARGH! MY EFFIGY!", "HOW DARE YOU!", "STOP THAT!", "YOU'LL PAY FOR THAT!", "NOOO!"][hp % 5], 1.2)
	Sfx.play("roar", 1.1)


func _shift() -> void:
	phase = 1 if hp == 4 else 2
	_queue.clear()
	_set_state(State.SHIFT)
	Sfx.play("roar", 0.5)
	level.shake(8.0, 1.0)
	if phase == 1:
		level.hud.show_banner("WILLIAM IS MANIACAL!\nRed eyes: flames, claps, watchers and warps!", 3.0, 24)
		_say("ENOUGH GAMES!\nNO MORE PLAYING!", 2.4)
	else:
		level.hud.show_banner("WILLIAM HAS AWAKENED!\nHe will not let you pass!", 3.0, 24)
		_say("YOU... WILL... NOT...\nPASS!", 2.6)


## Skull Rain (a team skin's ability) cracks the effigy wide open.
func smite(p: Node2D) -> void:
	if hp > 0 and state not in [State.FALL, State.HORIZON, State.HOLE, State.DEAD]:
		hp = 1
		_take_hit(p)


# ---------------------------------------------------------------------
#  EVENT HORIZON
# ---------------------------------------------------------------------
func _fall() -> void:
	_set_state(State.FALL)


func _start_horizon(p: Node2D) -> void:
	_set_state(State.HORIZON)
	_horizon_reached = true
	_clear_projectiles()
	level.cutscene = true
	p.frozen = true
	p.velocity = Vector2.ZERO
	_scene_layer = CanvasLayer.new()
	_scene_layer.layer = 20
	_scene = Node2D.new()
	_scene.draw.connect(_draw_scene.bind(_scene))
	_scene_layer.add_child(_scene)
	add_child(_scene_layer)
	Sfx.play("void", 0.7)


func _do_horizon(p: Node2D) -> void:
	var st := _state_time
	if _scene:
		_scene.queue_redraw()
	if st > 2.0 and _did == 0:
		_did = 1
		Sfx.play("whisper", 0.8)
	if st > 5.2 and _did == 1:
		# LIGHT BURSTS... and he's a black hole
		_did = 2
		Sfx.play("zap", 0.5)
		Sfx.play("boom", 0.5)
		level.shake(16.0, 0.8)
		_alpha = 0.0
		_effigy = "none"
	if st > 5.9:
		if _scene_layer:
			_scene_layer.queue_free()
		_scene_layer = null
		_scene = null
		level.cutscene = false
		p.frozen = false
		# the black hole has its own checkpoint: the side of the arena the skull is on
		var side := -1.0 if p.global_position.x < _mid() else 1.0
		var wall := _left if side < 0.0 else _right
		p.respawn_point = Vector2(wall - side * 2.5 * T, _floor_y - 16.0)
		level.hud.show_banner("EVENT HORIZON!\nDon't get sucked in! Dodge the flying rocks!", 3.0, 24)
		_begin_hole(0.6)


func _begin_hole(delay: float) -> void:
	_set_state(State.HOLE)
	_hole = Vector2(_mid(), _floor_y - 2.0 * T)
	position = _hole
	reset_physics_interpolation()
	_alpha = 0.0
	_hole_delay = delay
	_debris_t = 0.9
	level.hud.show_boss_bar("EVENT HORIZON", int(HOLE_TIME))


func _hole_k() -> float:
	return clampf(_state_time / HOLE_TIME, 0.0, 1.0)


func _hole_r() -> float:
	return 44.0 + 12.0 * _hole_k()


func _do_hole(p: Node2D, delta: float) -> void:
	if _hole_delay > 0.0:
		_hole_delay -= delta
		_state_time = 0.0
		return
	var st := _state_time
	var secs := int(ceil(HOLE_TIME - st))
	level.hud.set_boss_name("EVENT HORIZON  •  SURVIVE %d" % maxi(secs, 0))
	level.hud.set_boss_hp(maxi(secs, 0))
	if st >= HOLE_TIME:
		if _did == 0:
			_did = 1
			_spells = _spells.filter(func(s): return s["kind"] != "debris")
			Sfx.play("vanish", 0.4)
			Sfx.play("win", 0.7)
			level.hud.hide_boss_bar()
			level.shake(10.0, 0.6)
		if st > HOLE_TIME + 0.9:
			_set_state(State.DEAD)
		return
	if not p.dead:
		# the pull: always toward the middle, stronger close up
		var dx := _hole.x - p.global_position.x
		if absf(dx) > 3.0:
			var pull := 115.0 + 55.0 * _hole_k() + (60.0 if absf(dx) < 3.0 * T else 0.0)
			p.drift.x = signf(dx) * pull
		if p.global_position.distance_to(_hole) < _hole_r() + 6.0:
			p.hurt()
	# bits of the arena tear loose and fly into the hole
	_debris_t -= delta
	if _debris_t <= 0.0:
		_debris_t = lerpf(0.9, 0.6, _hole_k())
		var side := (-1.0 if p.global_position.x < _hole.x else 1.0) if _rng.randf() < 0.7 else -_debris_side
		_debris_side = side
		var lanes := [_floor_y - 18.0, _floor_y - 18.0, _floor_y - 88.0, _floor_y - 150.0]
		var y: float = lanes[_rng.randi_range(0, lanes.size() - 1)]
		var wall := _right if side > 0.0 else _left
		_spells.append({"kind": "debris", "t": 0.0, "pos": Vector2(wall - side * 14.0, y), "dir": -side,
			"speed": 250.0 + 60.0 * _hole_k(), "spin": _rng.randf_range(-6.0, 6.0), "size": _rng.randf_range(20.0, 28.0)})
		Sfx.play("crumble", 1.4)
	if int(st * 1.25) != int((st - delta) * 1.25):
		Sfx.play("void", 0.6 + _hole_k() * 0.3)


# ---------------------------------------------------------------------
#  Spells
# ---------------------------------------------------------------------
func _update_spells(delta: float, p: Node2D) -> void:
	var keep: Array = []
	var pos: Vector2 = p.global_position
	var alive: bool = not p.dead
	for s in _spells:
		s["t"] += delta
		var t: float = s["t"]
		var gone := false
		match s["kind"]:
			"portal":
				gone = t > float(s.get("life", 1.0))
			"ring":
				gone = t > 0.35
			"flame":
				# warn 0.9 s, fire 1.0 s
				if t > 0.9 and t < 1.9 and alive:
					var o: Vector2 = s["pos"]
					var dir: float = s["dir"]
					var along := (pos.x - o.x) * dir
					if along > 0.0 and along < float(s["len"]) and absf(pos.y - o.y) < 16.0 + 10.0:
						p.hurt()
				if absf(t - 0.9) < delta:
					Sfx.play("flame", 0.7)
				gone = t > 2.0
			"lunar":
				# two moons glide over the skull (1.4 s), merge, the column glows
				# (0.8 s), then BLAST (0.6 s)
				if t < 1.4:
					s["x"] = move_toward(float(s["x"]), clampf(pos.x, _left + 2.0 * T, _right - 2.0 * T), 260.0 * delta)
				if absf(t - 1.4) < delta:
					Sfx.play("zap", 1.2)
				if absf(t - 2.2) < delta:
					Sfx.play("beam", 0.6)
					level.shake(12.0, 0.5)
				if t > 2.2 and t < 2.8 and alive and absf(pos.x - float(s["x"])) < LUNAR_W * 0.5 - 6.0:
					p.hurt()
				gone = t > 3.2
			"pentacle":
				# follows the skull 0.9 s, locks and flashes 0.7 s, snaps shut
				if t < 0.9:
					s["pos"] = (s["pos"] as Vector2).lerp(pos, minf(1.0, 10.0 * delta))
				if absf(t - 1.6) < delta:
					Sfx.play("clap", 0.5)
					if alive and pos.distance_to(s["pos"]) < PENTACLE_R:
						p.hurt()
				gone = t > 2.0
			"well":
				# forms 0.6 s, pulls 2 s, explodes
				var c: Vector2 = s["pos"]
				if t > 0.6 and t < 2.6 and alive:
					var dx := c.x - pos.x
					if absf(dx) > 3.0:
						p.drift.x = signf(dx) * 165.0
					if pos.distance_to(c) < 34.0:
						p.hurt()
				if absf(t - 2.6) < delta:
					Sfx.play("boom", 0.5)
					level.shake(14.0, 0.5)
					if alive and pos.distance_to(c) < WELL_BLAST:
						p.hurt()
				gone = t > 3.0
			"sheath":
				# flies up, sticks in the ceiling, the floor under it glows 2 s, it falls
				var fall: float = s["fall"]
				var top := Vector2(float(s["x"]), float(s["y"]))
				if t < 0.35:
					s["pos"] = (s["from"] as Vector2).lerp(top, t / 0.35)
				elif t < fall:
					s["pos"] = top
				else:
					var ft := t - fall
					var y: float = minf(top.y + 0.5 * 2600.0 * ft * ft, _floor_y - 34.0)
					var was_falling: bool = (s["pos"] as Vector2).y < _floor_y - 34.0
					s["pos"] = Vector2(top.x, y)
					if was_falling and alive and absf(pos.x - top.x) < 20.0 and pos.y > y - 40.0 and pos.y < y + 40.0:
						p.hurt()
					if was_falling and y >= _floor_y - 34.0:
						level.shake(8.0, 0.25)
						Sfx.play("slam", 1.4)
				gone = t > fall + 1.4
			"debris":
				var dp: Vector2 = s["pos"]
				if t > 0.7:
					dp.x += float(s["dir"]) * float(s["speed"]) * delta
					dp.y = move_toward(dp.y, _hole.y, 18.0 * delta)
					s["pos"] = dp
					if alive and pos.distance_to(dp) < float(s["size"]) * 0.5 + 9.0:
						p.hurt()
				gone = absf(dp.x - _hole.x) < _hole_r() or t > 8.0
		if not gone:
			keep.append(s)
	_spells = keep


## Every orb, spike, bolt, shockwave and watcher goes away, and so do his spells.
func _clear_projectiles() -> void:
	for proj in get_tree().get_nodes_in_group("boss_projectile"):
		if proj is Watcher:
			proj.poof()
		else:
			proj.queue_free()
	_spells = _spells.filter(func(s): return s["kind"] in ["portal", "ring"])


## Back to the start at full health (the level calls this when the skull
## respawns). After EVENT HORIZON has begun, only the black hole starts over.
func reset() -> void:
	if state == State.DEAD:
		return
	_clear_projectiles()
	_spells.clear()
	_speech_t = 0.0
	_queue.clear()
	_attacks = 0
	_ball_out = 0
	_warn_x = INF
	_shadow_x = INF
	_rest_hands(true)
	if _scene_layer:
		_scene_layer.queue_free()
		_scene_layer = null
		_scene = null
		level.cutscene = false
	if _horizon_reached:
		hp = 0
		_effigy = "none"
		_begin_hole(1.6)
		level.hud.show_banner("IT'S NOT OVER YET...", 1.6, 24)
		return
	hp = MAX_HP
	phase = 0
	_eyes = 0.0
	_crack = 0.0
	_effigy = "none"
	position = _home
	reset_physics_interpolation()
	_rest_hands(true)
	_alpha = 0.0
	facing = -1.0
	_set_state(State.WAIT)
	if level.hud:
		level.hud.hide_boss_bar()


func defeat_text() -> String:
	return "%s IS DEFEATED!\nThe black hole is gone. The way out is open." % BOSS_TITLE


# ---------------------------------------------------------------------
#  Touching him
# ---------------------------------------------------------------------
func _check_player(p: Node2D) -> void:
	if p.dead:
		return
	_check_effigy(p)
	if state in [State.WAIT, State.RISE, State.INTRO, State.OFFER, State.WEAK, State.GRAB, State.HURT, State.SHIFT,
			State.FALL, State.HORIZON, State.HOLE, State.DEAD] or _alpha < 0.5:
		return
	var pos: Vector2 = p.global_position
	# his weapons
	for i in 2:
		if not _hot[i]:
			continue
		var h: Vector2 = _hands[i]
		match _form[i]:
			"blade":
				var tip := h + Vector2.from_angle(_angle[i]) * BLADE_LEN
				if _seg_dist(pos, h, tip) < 9.0 + 10.0:
					p.hurt()
					return
			"hammer":
				if pos.distance_to(h + Vector2(0, 70)) < 36.0 + 10.0:
					p.hurt()
					return
			"flail":
				if pos.distance_to(_ball) < 16.0 + 10.0:
					p.hurt()
					return
	# his body
	if _spin:
		if pos.distance_to(position) < 56.0 + 10.0:
			p.hurt()
		return
	var head := position + Vector2(0, -62)
	var torso := position + Vector2(0, 8)
	var on_head: bool = pos.distance_to(head) < 32.0 + 12.0
	var on_body: bool = pos.distance_to(torso) < 50.0 + 11.0
	if not on_head and not on_body:
		return
	if on_head and p.is_falling_onto(head.y - 20.0):
		# no use jumping on him: he shrugs the skull off
		p.bounce()
		p.knockback(signf(pos.x - position.x + 0.01) * 340.0)
		Sfx.play("bounce", 0.7)
		_say("HAHAHA! THAT TICKLES!", 1.0)
		return
	p.hurt()


static func _seg_dist(pt: Vector2, a: Vector2, b: Vector2) -> float:
	var ab := b - a
	var k := clampf((pt - a).dot(ab) / maxf(ab.length_squared(), 0.001), 0.0, 1.0)
	return pt.distance_to(a + ab * k)


# ---------------------------------------------------------------------
#  Drawing
# ---------------------------------------------------------------------
func _eye_color() -> Color:
	if _eyes <= 1.0:
		return YELLOW.lerp(RED, _eyes)
	return RED.lerp(WHITE, _eyes - 1.0)


func _draw() -> void:
	var weak := state in [State.WEAK, State.OFFER, State.GRAB]
	var flash := state == State.HURT and int(_t * 14.0) % 2 == 0
	if state == State.HOLE or state == State.DEAD or state == State.HORIZON and _did >= 2:
		_draw_speech()
		return
	modulate = Color(1, 0.6, 0.6) if flash else Color.WHITE
	if _alpha > 0.01:
		var a := _alpha
		var glow := 0.0
		if state == State.TRIHORN and _state_time < 0.8:
			glow = _state_time / 0.8
		var shake := Vector2.ZERO
		if state == State.SHIFT:
			shake = Vector2(sin(_t * 70.0), cos(_t * 61.0)) * 3.0
		if _spin:
			_draw_tornado()
		else:
			draw_set_transform(shake)
			draw_william(self, _t, _eye_color(), _crack, glow, weak, a, state == State.FALL)
			draw_set_transform(Vector2.ZERO)
		# the hands (and the flail's chain)
		for i in 2:
			if _merged and i == _arm(1):
				continue
			var h: Vector2 = (_hands[i] as Vector2) - position
			if _form[i] == "flail":
				_draw_chain(h, _ball - position)
			draw_hand(self, h, _angle[i], _form[i], _t, a, _hot[i])
		if state == State.GLADIUS and _state_time < 0.5:
			var b := _arm(1)
			draw_sheath(self, (_hands[b] as Vector2) - position + Vector2(0, -20), 0.0)
	if _effigy != "none":
		draw_set_transform(_effigy_pos - position, 0.0, Vector2(EFFIGY_SCALE, EFFIGY_SCALE))
		draw_effigy(self, Vector2.ZERO, MAX_HP - hp, _t, state == State.WEAK)
		draw_set_transform(Vector2.ZERO)
	_draw_speech()


func _draw_speech() -> void:
	if _speech_t <= 0.0 or _speech == "":
		return
	# beside him, on the side toward the middle of the arena (the top of the
	# screen is the boss bar's and the banner's)
	var lines := _speech.split("\n")
	var size := 17
	var side := 1.0 if position.x < _mid() else -1.0
	var y := -14.0 - (lines.size() - 1) * 9.5  # by his chest, under the banners
	if state == State.HOLE or state == State.DEAD:
		side = 0.0
		y = -110.0
	for line in lines:
		var w := FONT.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
		var at := Vector2(side * (96.0 + w * 0.5) - w * 0.5, y)
		draw_string_outline(FONT, at, line, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 6, Color(0.04, 0.02, 0.06))
		draw_string(FONT, at, line, HORIZONTAL_ALIGNMENT_LEFT, -1, size, Color("e8d0ff").lerp(_eye_color(), 0.35))
		y += 19.0


func _draw_tornado() -> void:
	var c := Color(0.06, 0.03, 0.1, 0.9)
	for k in 7:
		var y := 50.0 - k * 18.0
		var w := 26.0 + k * 7.0
		var off := sin(_t * 20.0 + k * 1.3) * 8.0
		draw_arc(Vector2(off, y), w, 0, TAU, 18, Color(c, 0.85), 9.0)
		draw_arc(Vector2(off, y), w, _t * 14.0 + k, _t * 14.0 + k + 2.0, 8, Color(GLOW, 0.7), 3.0)
	# his white eyes in the middle of the storm
	for s in [-1.0, 1.0]:
		Shapes.disc(self, Vector2(s * 9.0 + sin(_t * 20.0) * 6.0, -40), 4.0, _eye_color())


func _draw_chain(a: Vector2, b: Vector2) -> void:
	var n := int(a.distance_to(b) / 12.0)
	for k in n:
		var q := a.lerp(b, (k + 0.5) / maxf(n, 1))
		draw_rect(Rect2(q - Vector2(3, 3), Vector2(6, 6)), Color("3a2a52") if k % 2 == 0 else Color("241834"))
	_draw_ball(self, b, _t)


static func _draw_ball(ci: CanvasItem, c: Vector2, t: float) -> void:
	for k in 8:
		var a := k * TAU / 8.0 + t * 3.0
		ci.draw_colored_polygon(PackedVector2Array([c + Vector2.from_angle(a - 0.25) * 14.0,
			c + Vector2.from_angle(a) * 24.0, c + Vector2.from_angle(a + 0.25) * 14.0]), Color("2a1c3c"))
	Shapes.disc(ci, c, 17.0, RIM)
	Shapes.disc(ci, c, 15.0, BODY)
	Shapes.disc(ci, c + Vector2(-4, -4), 4.0, Color(GLOW, 0.6))


## The fx layer (world coordinates, over everything): warnings and spells.
func _draw_fx() -> void:
	var ci := _fx
	if _warn_x < INF:
		var pulse := 0.5 + 0.5 * sin(_t * 24.0)
		ci.draw_rect(Rect2(_warn_x - 22.0, _floor_y - 6.0, 44.0, 6.0), Color(GLOW, 0.5 + 0.4 * pulse))
		ci.draw_rect(Rect2(_warn_x - 3.0, _floor_y - 7.0 * T, 6.0, 7.0 * T), Color(GLOW, 0.08 + 0.08 * pulse))
	if _shadow_x < INF:
		Shapes.disc(ci, Vector2(_shadow_x, _floor_y - 3.0), 0.0, Color.BLACK)
		ci.draw_colored_polygon(_ellipse(Vector2(_shadow_x, _floor_y - 3.0), 42.0, 7.0), Color(0, 0, 0, 0.45))
	for s in _spells:
		var t: float = s["t"]
		match s["kind"]:
			"portal":
				var life: float = s.get("life", 1.0)
				var k := minf(t / 0.25, 1.0) * minf((life - t) / 0.25, 1.0)
				var c: Vector2 = s["pos"]
				var flat: bool = s.get("flat", false)
				for r in 3:
					var rx := (58.0 - r * 14.0) * k
					var ry := (16.0 - r * 4.0) * k if flat else (80.0 - r * 18.0) * k
					ci.draw_colored_polygon(_ellipse(c, rx, ry), Color(GLOW, 0.3 + r * 0.2) if r < 2 else Color(0.02, 0, 0.05, 0.95))
			"ring":
				var c2: Vector2 = s["pos"]
				ci.draw_arc(c2, 10.0 + t * 120.0, 0, TAU, 20, Color(GLOW, 1.0 - t / 0.35), 4.0)
			"flame":
				_draw_flame_lane(ci, s)
			"lunar":
				_draw_lunar(ci, s)
			"pentacle":
				_draw_pentacle(ci, s)
			"well":
				_draw_well(ci, s)
			"sheath":
				var sp: Vector2 = s["pos"]
				var fall: float = s["fall"]
				if t > fall - 2.0 and t < fall + 0.2:
					var pulse2 := 0.5 + 0.5 * sin(t * (10.0 + (t - fall + 2.0) * 8.0))
					ci.draw_rect(Rect2(float(s["x"]) - 26.0, _floor_y - 5.0, 52.0, 5.0), Color(WHITE, 0.4 + 0.5 * pulse2))
					ci.draw_rect(Rect2(float(s["x"]) - 20.0, _floor_y - 10.0 * T, 40.0, 10.0 * T), Color(WHITE, 0.05 + 0.07 * pulse2))
				draw_sheath(ci, sp, 0.0)
			"debris":
				var dp: Vector2 = s["pos"]
				var size: float = s["size"]
				if t < 0.7:
					# shaking loose from the wall
					var j := Vector2(sin(t * 60.0), cos(t * 53.0)) * 2.0
					ci.draw_rect(Rect2(dp - Vector2(size, size) * 0.5 + j, Vector2(size, size)), Color(GLOW, 0.25 + 0.5 * fmod(t * 6.0, 1.0)))
				_draw_debris(ci, dp, size, t * float(s["spin"]))
	if state == State.HOLE or state == State.DEAD:
		_draw_hole(ci)


func _draw_flame_lane(ci: CanvasItem, s: Dictionary) -> void:
	var t: float = s["t"]
	var o: Vector2 = s["pos"]
	var dir: float = s["dir"]
	var length: float = s["len"]
	# the portal on the wall
	var k := minf(t / 0.3, 1.0) * minf((2.0 - t) / 0.2, 1.0)
	ci.draw_colored_polygon(_ellipse(o, 10.0 * k, 30.0 * k), Color(GLOW, 0.7))
	ci.draw_colored_polygon(_ellipse(o, 5.0 * k, 22.0 * k), Color(0.02, 0, 0.05))
	if t < 0.9:
		var pulse := 0.5 + 0.5 * sin(t * 30.0)
		for i in int(length / 24.0):
			ci.draw_rect(Rect2(o.x + dir * (i * 24.0 + 6.0) - 4.0, o.y - 2.0, 8.0, 4.0), Color(GLOW, 0.15 + 0.35 * pulse))
		return
	if t > 1.9:
		return
	var grow := clampf((t - 0.9) / 0.12, 0.1, 1.0)
	var len := length * grow
	for layer in 3:
		var hh: float = [20.0, 14.0, 6.0][layer]
		var col: Color = [Color(GLOW, 0.6), Color("d9a8ff"), Color("fff4ff")][layer]
		var pts := PackedVector2Array()
		var steps := 14
		for i in steps + 1:
			var x := o.x + dir * len * i / steps
			pts.append(Vector2(x, o.y - hh * (0.8 + 0.2 * sin(_t * 30.0 + i * 1.7 + layer))))
		for i in range(steps, -1, -1):
			var x := o.x + dir * len * i / steps
			pts.append(Vector2(x, o.y + hh * (0.8 + 0.2 * sin(_t * 27.0 + i * 2.1 + layer))))
		ci.draw_colored_polygon(pts, col)


func _draw_lunar(ci: CanvasItem, s: Dictionary) -> void:
	var t: float = s["t"]
	var x: float = s["x"]
	var sky := _ceil_y + 48.0
	if t < 1.4:
		var k := ease(t / 1.4, 0.6)
		var full := Vector2(lerpf(_left + 3.0 * T, x, k), sky)
		var new := Vector2(lerpf(_right - 3.0 * T, x, k), sky)
		Shapes.disc(ci, full, 34.0, Color(1, 1, 1, 0.15))
		Shapes.disc(ci, full, 24.0, Color("f4ecff"))
		Shapes.disc(ci, full + Vector2(-7, -5), 5.0, Color("d4c8ec"))
		Shapes.disc(ci, full + Vector2(8, 6), 4.0, Color("d4c8ec"))
		Shapes.disc(ci, new, 26.0, Color(GLOW, 0.6))
		Shapes.disc(ci, new, 24.0, Color("120a20"))
		return
	var c := Vector2(x, sky)
	var lock := clampf((t - 1.4) / 0.8, 0.0, 1.0)
	Shapes.disc(ci, c, 30.0 + 10.0 * lock, Color(1, 1, 1, 0.25))
	Shapes.disc(ci, c, 26.0, Color("fbf6ff"))
	if t < 2.2:
		var pulse := 0.5 + 0.5 * sin(t * (20.0 + lock * 20.0))
		ci.draw_rect(Rect2(x - LUNAR_W * 0.5, sky, LUNAR_W, _floor_y - sky), Color(WHITE, 0.05 + 0.12 * pulse * lock))
		ci.draw_rect(Rect2(x - LUNAR_W * 0.5, _floor_y - 5.0, LUNAR_W, 5.0), Color(WHITE, 0.3 + 0.5 * pulse))
	elif t < 2.8:
		var f := 1.0 - (t - 2.2) / 0.6 * 0.4
		ci.draw_rect(Rect2(x - LUNAR_W * 0.5, sky, LUNAR_W, _floor_y - sky), Color(GLOW, 0.55 * f))
		ci.draw_rect(Rect2(x - LUNAR_W * 0.33, sky, LUNAR_W * 0.66, _floor_y - sky), Color("e8d4ff", 0.85 * f))
		ci.draw_rect(Rect2(x - LUNAR_W * 0.12, sky, LUNAR_W * 0.24, _floor_y - sky), Color(1, 1, 1, f))
	else:
		var f2 := 1.0 - (t - 2.8) / 0.4
		ci.draw_rect(Rect2(x - LUNAR_W * 0.5, sky, LUNAR_W, _floor_y - sky), Color(GLOW, 0.3 * f2))


func _draw_pentacle(ci: CanvasItem, s: Dictionary) -> void:
	var t: float = s["t"]
	var c: Vector2 = s["pos"]
	var r := PENTACLE_R
	var col := Color(GLOW, 0.8)
	if t > 0.9 and t < 1.6:
		col = Color(1, 0.4, 0.4).lerp(WHITE, 0.5 + 0.5 * sin(t * 40.0))
	if t > 1.6:
		r *= maxf(0.0, 1.0 - (t - 1.6) / 0.15)
		col = WHITE
	var a := 1.0 if t < 1.8 else 1.0 - (t - 1.8) / 0.2
	ci.draw_arc(c, r, 0, TAU, 28, Color(col, a), 3.0)
	ci.draw_arc(c, r - 6.0, 0, TAU, 28, Color(col, 0.5 * a), 1.5)
	var pts := []
	for k in 5:
		pts.append(c + Vector2.from_angle(-PI * 0.5 + k * TAU / 5.0) * (r - 6.0))
	for k in 5:
		ci.draw_line(pts[k], pts[(k + 2) % 5], Color(col, a), 2.0)
	ci.draw_arc(c, r, _t * 4.0, _t * 4.0 + 1.2, 8, Color(1, 1, 1, 0.6 * a), 3.0)


func _draw_well(ci: CanvasItem, s: Dictionary) -> void:
	var t: float = s["t"]
	var c: Vector2 = s["pos"]
	if t < 2.6:
		var k := minf(t / 0.6, 1.0)
		var pulse := 0.5 + 0.5 * sin(t * 16.0)
		# the blast's reach, as a dashed ring
		for i in 24:
			var a0 := i * TAU / 24.0 + t * 0.6
			ci.draw_arc(c, WELL_BLAST, a0, a0 + 0.13, 3, Color(1, 0.5, 0.5, 0.3 + 0.4 * pulse), 2.0)
		for i in 6:
			var a1 := i * TAU / 6.0 - t * 5.0
			var rr := 30.0 + fmod(t * 90.0 + i * 25.0, 110.0)
			ci.draw_arc(c, rr, a1, a1 + 0.9, 8, Color(GLOW, 0.5 * (1.0 - rr / 140.0)), 2.0)
		Shapes.disc(ci, c, 40.0 * k, Color(GLOW, 0.5))
		Shapes.disc(ci, c, 32.0 * k, Color(0.01, 0, 0.03))
	else:
		var e := (t - 2.6) / 0.4
		ci.draw_arc(c, WELL_BLAST * (0.4 + 0.6 * e), 0, TAU, 32, Color(1, 1, 1, 1.0 - e), 10.0)
		Shapes.disc(ci, c, WELL_BLAST * (0.4 + 0.6 * e), Color(GLOW, 0.35 * (1.0 - e)))


func _draw_hole(ci: CanvasItem) -> void:
	var c := _hole
	var k := 1.0
	if _hole_delay > 0.0:
		k = 1.0 - _hole_delay / 1.6 * 0.6
	var r := _hole_r() * k
	if state == State.DEAD or (state == State.HOLE and _state_time >= HOLE_TIME):
		var e := clampf((_state_time - (HOLE_TIME if state == State.HOLE else 0.0)) / 0.9, 0.0, 1.0)
		if state == State.DEAD:
			e = 1.0
		r *= 1.0 - e
		ci.draw_arc(c, 20.0 + e * 300.0, 0, TAU, 32, Color(1, 1, 1, 1.0 - e), 8.0)
	# swirling light being pulled in
	for i in 10:
		var a := i * TAU / 10.0 + _t * 3.0
		var rr := r + 10.0 + fmod(_t * 160.0 + i * 37.0, 220.0)
		var fade := 1.0 - rr / (r + 240.0)
		ci.draw_arc(c, rr, a, a + 0.7, 8, Color(GLOW, 0.6 * fade), 3.0)
	Shapes.disc(ci, c, r + 18.0, Color(GLOW, 0.35))
	Shapes.disc(ci, c, r + 8.0, Color("e8d8ff"))
	Shapes.disc(ci, c, r, Color(0, 0, 0))


static func _draw_debris(ci: CanvasItem, c: Vector2, size: float, ang: float) -> void:
	var h := size * 0.5
	var pts := PackedVector2Array()
	for v in [Vector2(-h, -h), Vector2(h * 0.8, -h), Vector2(h, h * 0.7), Vector2(-h * 0.6, h)]:
		pts.append(c + (v as Vector2).rotated(ang))
	ci.draw_colored_polygon(pts, Color("2e2640"))
	ci.draw_polyline(pts + PackedVector2Array([pts[0]]), Color("c38cff"), 2.0)


## The dark room of EVENT HORIZON (screen coordinates, on its own CanvasLayer).
func _draw_scene(ci: Node2D) -> void:
	var vs := ci.get_viewport_rect().size
	var st := _state_time
	var fade := clampf(st / 0.6, 0.0, 1.0)
	ci.draw_rect(Rect2(Vector2.ZERO, vs), Color(0, 0, 0, fade))
	if st > 0.6:
		var room := clampf((st - 0.6) / 0.8, 0.0, 1.0)
		var fy := vs.y * 0.76
		var cx := vs.x * 0.5
		ci.draw_colored_polygon(PackedVector2Array([Vector2(cx - 50, 0), Vector2(cx + 50, 0), Vector2(cx + 230, fy),
			Vector2(cx - 230, fy)]), Color(0.8, 0.7, 1.0, 0.07 * room))
		ci.draw_rect(Rect2(0, fy, vs.x, vs.y - fy), Color(0.04, 0.03, 0.06, room))
		ci.draw_colored_polygon(_ellipse(Vector2(cx, fy + 4), 220.0, 18.0), Color(0.8, 0.7, 1.0, 0.08 * room))
		# William, kneeling over his cracked effigy
		ci.draw_set_transform(Vector2(cx - 40, fy - 96), 0.3, Vector2(1.3, 1.3))
		draw_william(ci, _t, Color(1, 1, 1, 0.8), 1.0, 0.0, true, room, true)
		draw_hand(ci, Vector2(70, 62), 0.5, "hand", _t, room, false)
		draw_hand(ci, Vector2(-60, 70), 1.2, "hand", _t, room, false)
		Shapes.disc(ci, Vector2(cx + 70, fy - 40), 70.0, Color(GLOW, 0.12 * room))
		Shapes.disc(ci, Vector2(cx + 70, fy - 40), 40.0, Color(GLOW, 0.15 * room))
		ci.draw_set_transform(Vector2(cx + 70, fy), 0.0, Vector2(2.4, 2.4))
		draw_effigy(ci, Vector2.ZERO, MAX_HP, _t, false, room)
		ci.draw_set_transform(Vector2.ZERO)
		var text := "no, ... it's not over yet"
		var n := clampi(int((st - 2.0) / 2.4 * text.length()), 0, text.length())
		if n > 0:
			var line := text.substr(0, n)
			var size := 26
			var w := FONT.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
			ci.draw_string(FONT, Vector2(cx - w * 0.5, vs.y * 0.9), line, HORIZONTAL_ALIGNMENT_LEFT, -1, size,
				Color(0.85, 0.8, 0.95, 0.85))
	if st > 5.2:
		var burst := 1.0 - clampf((st - 5.2) / 0.7, 0.0, 1.0)
		ci.draw_rect(Rect2(Vector2.ZERO, vs), Color(1, 1, 1, burst))


static func _ellipse(c: Vector2, rx: float, ry: float, n: int = 20) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in n:
		var a := TAU * i / n
		pts.append(c + Vector2(cos(a) * rx, sin(a) * ry))
	return pts


static func _scaled(pts: PackedVector2Array, k: float, c: Vector2) -> PackedVector2Array:
	var out := PackedVector2Array()
	for q in pts:
		out.append(c + (q - c) * k)
	return out


## William's body (no hands), centred on (0, 0): a smoky tail, broad
## shoulders, a horned head. `eye` = his eye colour (yellow, red or white),
## `crack` (0 … 1) = his face cracking in half with light seeping out,
## `glow` (0 … 1) = his horns charging, `tired` droops him, `kneel` bows his
## head (the EVENT HORIZON scene). Also used for the website picture.
static func draw_william(ci: CanvasItem, t: float, eye: Color, crack: float = 0.0, glow: float = 0.0,
		tired: bool = false, alpha: float = 1.0, kneel: bool = false) -> void:
	var body := Color(BODY, alpha)
	var rim := Color(RIM, alpha)
	var droop := 8.0 if tired else 0.0
	var w1 := sin(t * 3.0) * 6.0
	var w2 := sin(t * 2.3 + 1.0) * 8.0
	# the smoky tail
	var tail := PackedVector2Array([Vector2(-38, 44), Vector2(38, 44), Vector2(26 + w1, 78), Vector2(10 + w2, 104),
		Vector2(2 + w1, 128), Vector2(-8 + w2, 102), Vector2(-26 + w1, 76)])
	ci.draw_colored_polygon(_scaled(tail, 1.08, Vector2(0, 80)), Color(rim, 0.6 * alpha))
	ci.draw_colored_polygon(tail, body)
	for k in 3:
		var y := 70.0 + k * 18.0
		Shapes.disc(ci, Vector2(sin(t * 2.0 + k * 2.0) * 20.0, y + fmod(t * 20.0 + k * 9.0, 18.0)), 6.0 - k,
			Color(GLOW, 0.25 * alpha))
	# the torso
	var torso := PackedVector2Array([Vector2(-34, -40), Vector2(-62, -30 + droop), Vector2(-78, -12 + droop),
		Vector2(-70, 6 + droop), Vector2(-50, 18), Vector2(-40, 46), Vector2(-22, 62), Vector2(0, 66), Vector2(22, 62),
		Vector2(40, 46), Vector2(50, 18), Vector2(70, 6 + droop), Vector2(78, -12 + droop), Vector2(62, -30 + droop),
		Vector2(34, -40), Vector2(0, -34)])
	ci.draw_colored_polygon(_scaled(torso, 1.07, Vector2(0, 10)), rim)
	ci.draw_colored_polygon(torso, body)
	# a rune glowing on his chest
	var rune := Color(eye, 0.35 * alpha)
	ci.draw_arc(Vector2(0, 10), 16.0, 0, TAU, 16, rune, 2.0)
	for k in 5:
		var a0 := -PI * 0.5 + k * TAU / 5.0
		var a1 := -PI * 0.5 + (k + 2) * TAU / 5.0
		ci.draw_line(Vector2(0, 10) + Vector2.from_angle(a0) * 14.0, Vector2(0, 10) + Vector2.from_angle(a1) * 14.0, rune, 1.5)
	# smoky wisps off his shoulders (no arms: his hands float on their own)
	for s in [-1.0, 1.0]:
		ci.draw_colored_polygon(PackedVector2Array([Vector2(s * 72, -16 + droop), Vector2(s * 92, -8 + droop + w1 * 0.5),
			Vector2(s * 84, 4 + droop), Vector2(s * 68, 4 + droop)]), body)
	var hd := Vector2(0, (14.0 if kneel else 0.0) + droop * 0.5)
	# the horns
	for s in [-1.0, 1.0]:
		var horn := PackedVector2Array([hd + Vector2(s * 16, -90), hd + Vector2(s * 28, -82), hd + Vector2(s * 46, -96),
			hd + Vector2(s * 58, -116), hd + Vector2(s * 54, -142), hd + Vector2(s * 46, -118), hd + Vector2(s * 34, -102)])
		if s > 0.0:
			horn.reverse()
		ci.draw_colored_polygon(_scaled(horn, 1.06, hd + Vector2(s * 40, -110)), rim)
		ci.draw_colored_polygon(horn, Color(Color("2a1e38"), alpha))
		ci.draw_line(hd + Vector2(s * 30, -86), hd + Vector2(s * 52, -126), Color(Color("4a3a60"), alpha), 2.0)
		if glow > 0.0:
			Shapes.disc(ci, hd + Vector2(s * 54, -138), 6.0 + glow * 10.0, Color(WHITE, 0.4 * glow * alpha))
			Shapes.disc(ci, hd + Vector2(s * 54, -138), 3.0 + glow * 3.0, Color(WHITE, alpha))
	# the head
	var head := PackedVector2Array([hd + Vector2(-28, -80), hd + Vector2(-32, -62), hd + Vector2(-26, -44),
		hd + Vector2(-12, -32), hd + Vector2(0, -28), hd + Vector2(12, -32), hd + Vector2(26, -44), hd + Vector2(32, -62),
		hd + Vector2(28, -80), hd + Vector2(14, -92), hd + Vector2(0, -94), hd + Vector2(-14, -92)])
	ci.draw_colored_polygon(_scaled(head, 1.08, hd + Vector2(0, -62)), rim)
	ci.draw_colored_polygon(head, body)
	# eyes
	for s in [-1.0, 1.0]:
		var ec := hd + Vector2(s * 14, -61)
		Shapes.disc(ci, ec, 11.0, Color(eye, 0.3 * alpha))
		var e := PackedVector2Array([hd + Vector2(s * 23, -66), hd + Vector2(s * 6, -61), hd + Vector2(s * 9, -56),
			hd + Vector2(s * 20, -57)])
		if s > 0.0:
			e.reverse()
		ci.draw_colored_polygon(e, Color(eye, alpha))
	# a jagged grin
	var mouth := PackedVector2Array([hd + Vector2(-18, -46), hd + Vector2(18, -46), hd + Vector2(12, -38),
		hd + Vector2(0, -35), hd + Vector2(-12, -38)])
	ci.draw_colored_polygon(mouth, Color(Color("2a0018"), alpha))
	for k in 5:
		var x := -15.0 + k * 7.0
		ci.draw_colored_polygon(PackedVector2Array([hd + Vector2(x, -46), hd + Vector2(x + 5, -46),
			hd + Vector2(x + 2.5, -41)]), Color(Color("e0d4ee"), alpha))
	# AWAKENED: his face cracks in half, white light seeping out
	if crack > 0.0:
		var pts := [Vector2(2, -94), Vector2(-4, -83), Vector2(5, -72), Vector2(-3, -62), Vector2(4, -50),
			Vector2(-2, -40), Vector2(3, -29)]
		var n := 1 + int(crack * (pts.size() - 1))
		var line := PackedVector2Array()
		for k in n:
			line.append(hd + (pts[k] as Vector2))
		if line.size() >= 2:
			ci.draw_polyline(line, Color(WHITE, 0.3 * alpha), 10.0)
			ci.draw_polyline(line, Color(WHITE, alpha), 3.0)
			for k in range(1, line.size()):
				var q := line[k]
				var side := 1.0 if k % 2 == 0 else -1.0
				ci.draw_line(q, q + Vector2(side * (8.0 + 4.0 * sin(t * 6.0 + k)), -2.0), Color(WHITE, 0.45 * alpha), 2.0)


## One of his hands at `c`, pointing along `ang`: "hand" (claws), "fist",
## "blade", "hammer", "flail" (the fist holding the chain) or "gladius".
static func draw_hand(ci: CanvasItem, c: Vector2, ang: float, form: String, t: float, alpha: float = 1.0,
		hot: bool = false) -> void:
	var body := Color(BODY, alpha)
	var rim := Color(RIM, alpha)
	var edge := Color(Color("e0c8ff") if hot else GLOW, alpha)
	var xf := func(v: Vector2) -> Vector2: return c + v.rotated(ang)
	var poly := func(list: Array, col: Color) -> void:
		var pts := PackedVector2Array()
		for v in list:
			pts.append(xf.call(v))
		ci.draw_colored_polygon(pts, col)
	match form:
		"blade":
			poly.call([Vector2(4, -10), Vector2(40, -13), Vector2(80, -9), Vector2(104, 0), Vector2(80, 4), Vector2(40, 6),
				Vector2(4, 8)], rim)
			poly.call([Vector2(6, -8), Vector2(40, -10), Vector2(78, -7), Vector2(98, 0), Vector2(78, 2), Vector2(40, 4),
				Vector2(6, 6)], body)
			ci.draw_line(xf.call(Vector2(10, -9)), xf.call(Vector2(100, -1)), edge, 2.0)
		"hammer":
			ci.draw_line(xf.call(Vector2(0, 0)), xf.call(Vector2(56, 0)), rim, 12.0)
			ci.draw_line(xf.call(Vector2(0, 0)), xf.call(Vector2(56, 0)), body, 8.0)
			poly.call([Vector2(44, -42), Vector2(98, -40), Vector2(100, 40), Vector2(44, 42)], rim)
			poly.call([Vector2(48, -38), Vector2(95, -36), Vector2(96, 36), Vector2(48, 38)], body)
			ci.draw_line(xf.call(Vector2(95, -34)), xf.call(Vector2(96, 34)), edge, 3.0)
			for k in 3:
				ci.draw_line(xf.call(Vector2(56 + k * 12, -30)), xf.call(Vector2(56 + k * 12, 30)), Color(GLOW, 0.3 * alpha), 2.0)
		"gladius":
			poly.call([Vector2(10, -4), Vector2(56, -6), Vector2(70, 0), Vector2(56, 6), Vector2(10, 4)], Color(Color("d8d0e8"), alpha))
			ci.draw_line(xf.call(Vector2(14, 0)), xf.call(Vector2(60, 0)), Color(Color("a098b8"), alpha), 1.5)
			ci.draw_line(xf.call(Vector2(8, -12)), xf.call(Vector2(8, 12)), Color(Color("d9a840"), alpha), 5.0)
	# the hand itself
	var fist := form in ["fist", "flail", "hammer", "gladius", "blade"]
	poly.call([Vector2(-16, -16), Vector2(11, -18), Vector2(16, 0), Vector2(11, 18), Vector2(-16, 16), Vector2(-21, 0)], rim)
	poly.call([Vector2(-14, -14), Vector2(10, -15), Vector2(14, 0), Vector2(10, 15), Vector2(-14, 14), Vector2(-18, 0)], body)
	if not fist:
		for y in [-11.0, -4.0, 4.0, 11.0]:
			poly.call([Vector2(9, y - 3), Vector2(26, y - 2.5), Vector2(36, y + sin(t * 4.0 + y) * 1.5), Vector2(26, y + 2.5),
				Vector2(9, y + 3)], body)
			ci.draw_line(xf.call(Vector2(30, y)), xf.call(Vector2(36, y)), edge, 1.5)
		poly.call([Vector2(-4, -14), Vector2(10, -26), Vector2(14, -22), Vector2(4, -10)], body)
	else:
		for y in [-10.0, -3.5, 3.5, 10.0]:
			ci.draw_line(xf.call(Vector2(8, y)), xf.call(Vector2(14, y)), Color(GLOW, 0.5 * alpha), 2.0)
	if form == "flail":
		Shapes.disc(ci, xf.call(Vector2(14, 0)), 4.0, Color(Color("3a2a52"), alpha))


## His sheath, hanging point down, centred on `c`.
static func draw_sheath(ci: CanvasItem, c: Vector2, _t: float) -> void:
	ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-8, -34), c + Vector2(8, -34), c + Vector2(7, 24),
		c + Vector2(0, 36), c + Vector2(-7, 24)]), Color("2a1830"))
	ci.draw_rect(Rect2(c + Vector2(-9, -34), Vector2(18, 6)), Color("d9a840"))
	ci.draw_rect(Rect2(c + Vector2(-8, 0), Vector2(16, 4)), Color("d9a840"))
	ci.draw_line(c + Vector2(-3, -26), c + Vector2(-3, 22), Color("4a2e52"), 2.0)


## The effigy: a little horned statue of William, standing on (0, 0).
## `cracks` (0 … 6) cracks, `lit` = glowing on the floor (stomp it now!).
static func draw_effigy(ci: CanvasItem, c: Vector2, cracks: int, t: float, lit: bool, alpha: float = 1.0) -> void:
	if lit:
		var pulse := 0.5 + 0.5 * sin(t * 8.0)
		Shapes.disc(ci, c + Vector2(0, -18), 26.0 + pulse * 6.0, Color(YELLOW, 0.18 * alpha))
		ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-6, -56 - pulse * 4.0), c + Vector2(6, -56 - pulse * 4.0),
			c + Vector2(0, -46 - pulse * 4.0)]), Color(YELLOW, alpha))
	var stone := Color(Color("3a2e48"), alpha)
	var dark := Color(Color("151020"), alpha)
	ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-15, 0), c + Vector2(15, 0), c + Vector2(13, -6),
		c + Vector2(-13, -6)]), stone)
	ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-11, -6), c + Vector2(11, -6), c + Vector2(8, -22),
		c + Vector2(-8, -22)]), dark)
	for s in [-1.0, 1.0]:
		ci.draw_colored_polygon(PackedVector2Array([c + Vector2(s * 4, -32), c + Vector2(s * 12, -42),
			c + Vector2(s * 8, -30)]), stone)
	Shapes.disc(ci, c + Vector2(0, -28), 8.0, dark)
	var eye := Color(YELLOW, alpha) if cracks < MAX_HP else Color(0.3, 0.3, 0.3, alpha)
	Shapes.disc(ci, c + Vector2(-3, -29), 1.6, eye)
	Shapes.disc(ci, c + Vector2(3, -29), 1.6, eye)
	var lines := [[Vector2(-2, -36), Vector2(1, -30), Vector2(-1, -25)], [Vector2(6, -18), Vector2(2, -13), Vector2(5, -8)],
		[Vector2(-7, -16), Vector2(-3, -11), Vector2(-6, -7)], [Vector2(1, -25), Vector2(-2, -18), Vector2(1, -12)],
		[Vector2(-10, -3), Vector2(-4, -1), Vector2(-1, -5)], [Vector2(1, -12), Vector2(-1, -6), Vector2(2, 0)]]
	for k in mini(cracks, lines.size()):
		var pl := PackedVector2Array()
		for v in lines[k]:
			pl.append(c + (v as Vector2))
		ci.draw_polyline(pl, Color(Color("fff2c0"), alpha), 1.5)
