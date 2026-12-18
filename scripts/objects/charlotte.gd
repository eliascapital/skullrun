extends Node2D
## CHARLOTTE THE MUSIC GODDESS ("Char", "Char the Sondurus"): level 100's boss. Her
## look and every attack are elias's design. Put `\` on the floor of an arena
## with a wall at each end, about 32 tiles wide with the ceiling 12 tiles up
## (her mics drop from it and her disco ball hangs from it).
##
## She can't be hurt while she sings. After every `ATTACKS_PER_REST` (5) attacks
## she LOSES HER VOICE for `VOICELESS_TIME` (4 s): that's the only time jumping
## on her hurts her. Landing on her any other time bounces you off; touching
## her hurts. 6 hits. At `FRENZY_AT` (3) she goes into DISCO FRENZY ("ALL
## RIGHT! A real challenge! IT'S GAME ON!") and uses her frenzy attacks.
##
## Phase 1 (a round = all four in a shuffled order, plus one more):
##   MIC DROP       - mini microphones drop from the ceiling (each blinks first).
##   SONDURUS SCREECH - she points her finger at you and rapid-fires lasers.
##   CD SPIN        - two CDs crossed at her chest, thrown: they rebound off walls.
##   GLOWSTICK THROW - she throws 10 glowsticks at you, one after another.
## DISCO FRENZY (all five, shuffled):
##   LASER LIGHTSHOW - a disco ball drops from the ceiling and spits lasers
##                     (thin warning lines first, then the deadly beams).
##   SUBWOOFER SMASH - sound-wave shotgun blasts, then she throws the subwoofer.
##   RAP BATTLE     - she raps into her mic; DJ faders shoot up out of the floor
##                    after a 2 second flashing warning.
##   BEAT DROP      - she glitches away, the room goes dark for 5 s with a yellow
##                    spotlight on you; when the light comes back she zooms in with
##                    a flaming mic where the spotlight was a second ago.
##   ENCORE!        - lights down, spotlight on her: she dashes madly across the
##                    stage (jump over her), leaving confetti that explodes into
##                    lasers shooting straight up.
## If the skull dies she goes back to waiting at full health.

signal defeated

const Art = preload("res://scripts/objects/charlotte_art.gd")
const CharShot = preload("res://scripts/objects/char_shot.gd")
const Darkness = preload("res://scripts/darkness.gd")

const BOSS_NAME := "CHARLOTTE THE MUSIC GODDESS"
const MAX_HP := 6
const FRENZY_AT := 3
const ATTACKS_PER_REST := 5
const VOICELESS_TIME := 4.0
const T := 32.0
const WALK_SPEED := 260.0
const DASH_SPEED := 560.0  # ENCORE
const FADER_WARN := 2.0  # RAP BATTLE: elias's 2 second flash warning
const FADER_HEIGHT := 3.5 * 32.0
const DARK_TIME := 5.0  # BEAT DROP
const SPOT_LAG := 1.0  # BEAT DROP: she strikes where the spotlight was this long ago
const BEAM_WARN := 0.8  # LASER LIGHTSHOW
const BEAM_FIRE := 0.45
const CONFETTI_GAP := 72.0  # ENCORE: a pile every this many px
const CONFETTI_FUSE := 0.9

enum State { WAIT, INTRO, MOVE, MIC_DROP, SCREECH, CD_SPIN, GLOW_THROW, LIGHTSHOW, SUBWOOFER, RAP,
	BEAT_DROP, ENCORE, VOICELESS, HURT, RAGE, DEAD }

const PHASE1 := [State.MIC_DROP, State.SCREECH, State.CD_SPIN, State.GLOW_THROW]
const FRENZY := [State.LIGHTSHOW, State.SUBWOOFER, State.RAP, State.BEAT_DROP, State.ENCORE]

var level: Node2D
var hp := MAX_HP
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
var _pending := -1  # MOVE: the attack after it
var _move_x := 0.0
var _attacks := 0  # since she last lost her voice
var _did := 0
var _rng := RandomNumberGenerator.new()
var _grace := 0.0
var _alpha := 1.0
var _hidden := false  # BEAT DROP: glitched away
var _frenzy_done := false
var _taught := {}  # first-time hint banners
var _fx: Node2D
var _dark: CanvasLayer = null
var _dark_amount := 0.0
var _dark_goal := 0.0

# LASER LIGHTSHOW
var _ball_y := 0.0  # 0 = up in the ceiling
var _beams: Array = []  # {from, to, t, warn, fire, w}
# RAP BATTLE
var _faders: Array = []  # {x, t}
# BEAT DROP
var _trail: Array = []  # [time, skull position]
var _strike := Vector2.INF
var _zoom_from := Vector2.ZERO
var _impact := 0.0
# ENCORE
var _confetti: Array = []  # {x, t}
var _dash_dir := 1.0
var _last_pile := 0.0
var _strobe := 0.0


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
	_ceil_y = _floor_y - T
	while _ceil_y > 0.0 and not level.is_solid_at(Vector2(position.x, _ceil_y - 16.0)) and _floor_y - _ceil_y < 20 * T:
		_ceil_y -= T
	_home = position
	_rng.seed = 100
	_fx = Node2D.new()
	_fx.top_level = true
	_fx.z_index = 4
	_fx.draw.connect(_draw_fx)
	add_child(_fx)


func _player() -> Node2D:
	return level.player if level else null


func is_frenzy() -> bool:
	return hp <= FRENZY_AT


func _m() -> float:
	return [1.0, 1.05, 1.1, 1.18, 1.25, 1.32][clampi(MAX_HP - hp, 0, 5)]


# ---------------------------------------------------------------------
#  Brain
# ---------------------------------------------------------------------
func _physics_process(delta: float) -> void:
	_t += delta
	_state_time += delta
	_grace = maxf(0.0, _grace - delta)
	_impact = maxf(0.0, _impact - delta * 2.5)
	_strobe = maxf(0.0, _strobe - delta)
	queue_redraw()
	_fx.queue_redraw()
	_update_dark(delta)
	_update_beams(delta)
	_update_faders(delta)
	_update_confetti(delta)
	var p := _player()
	if p == null:
		return
	var m := _m()
	match state:
		State.WAIT:
			var px: float = p.global_position.x
			if not p.dead and not p.frozen and px > _left + 64.0 and px < _right - 64.0 \
					and absf(p.global_position.y - _floor_y) < 9 * T:
				_set_state(State.INTRO)
				_face_player()
				Sfx.play("win", 1.2)
				Sfx.play("scream", 1.3)
				level.shake(6.0, 0.4)
				level.hud.show_boss_bar(BOSS_NAME, MAX_HP)
				level.hud.show_banner("CHARLOTTE: Welcome to my show!\nLet's make some NOISE!", 2.6, 24)
		State.INTRO:
			if _state_time > 2.4:
				_next()
		State.MOVE:
			var dx := _move_x - position.x
			if absf(dx) > 4.0:
				facing = signf(dx)
				position.x += signf(dx) * minf(absf(dx), WALK_SPEED * m * delta)
			if absf(dx) <= 4.0 or _state_time > 1.5:
				_face_player()
				_set_state(_pending)
		State.MIC_DROP:
			_do_mic_drop(p)
		State.SCREECH:
			_do_screech(p)
		State.CD_SPIN:
			_do_cd_spin(p)
		State.GLOW_THROW:
			_do_glow_throw(p)
		State.LIGHTSHOW:
			_do_lightshow(p, delta)
		State.SUBWOOFER:
			_do_subwoofer(p)
		State.RAP:
			_do_rap(p)
		State.BEAT_DROP:
			_do_beat_drop(p, delta)
		State.ENCORE:
			_do_encore(p, delta)
		State.VOICELESS:
			if _did == 0:
				_did = 1
				Sfx.play("groan", 1.6)
				if not _taught.has("voice"):
					_taught["voice"] = true
					level.hud.show_banner("She lost her voice!\nJump on her NOW!", 2.2, 24)
			if int(_state_time * 10.0) % 12 == 0 and int((_state_time - delta) * 10.0) % 12 != 0:
				Sfx.play("glug", 1.8)  # a little cough
			if _state_time > VOICELESS_TIME:
				Sfx.play("cast", 1.4)
				_next()
		State.HURT:
			if _state_time > 1.0:
				if is_frenzy() and not _frenzy_done:
					_frenzy_done = true
					_set_state(State.RAGE)
					Sfx.play("scream", 1.1)
					Sfx.play("roar", 1.5)
					level.hud.show_banner("ALL RIGHT! A real challenge!\nIT'S GAME ON!", 2.8, 26)
				else:
					_next()
		State.RAGE:
			_strobe = 0.2
			if int(_state_time * 8.0) % 2 == 0:
				level.shake(3.0, 0.1)
			if _state_time > 2.8:
				_queue.clear()
				_next()
		State.DEAD:
			_alpha = maxf(0.0, 1.0 - maxf(0.0, _state_time - 1.4) / 1.2)
			if _state_time > 2.8:
				_set_dark(0.0)
				defeated.emit()
				queue_free()
				return
	_check_player(p)


func _set_state(s: int) -> void:
	state = s
	_state_time = 0.0
	_did = 0


## The next attack. After five she loses her voice.
func _next() -> void:
	if _attacks >= ATTACKS_PER_REST:
		_attacks = 0
		_set_state(State.VOICELESS)
		return
	if _queue.is_empty():
		var round: Array = (FRENZY if is_frenzy() else PHASE1).duplicate()
		for i in range(round.size() - 1, 0, -1):
			var j := _rng.randi_range(0, i)
			var tmp = round[i]
			round[i] = round[j]
			round[j] = tmp
		if not is_frenzy():
			# a fifth one, never the same as the last of the round
			var extra: int = PHASE1[_rng.randi_range(0, PHASE1.size() - 1)]
			while extra == round[round.size() - 1]:
				extra = PHASE1[_rng.randi_range(0, PHASE1.size() - 1)]
			round.append(extra)
		_queue = round
	_attacks += 1
	var nxt: int = _queue.pop_front()
	# strut away from the skull first, so there's room to dodge
	var px: float = _player().global_position.x
	if nxt != State.BEAT_DROP and nxt != State.ENCORE and absf(px - position.x) < 6 * T:
		var mid := (_left + _right) * 0.5
		_move_x = _left + 4 * T if px > mid else _right - 4 * T
		_pending = nxt
		_set_state(State.MOVE)
	else:
		_face_player()
		_set_state(nxt)


func _face_player() -> void:
	var p := _player()
	if p:
		var d: float = p.global_position.x - position.x
		if absf(d) > 4.0:
			facing = signf(d)


func _shot(kind: String, from: Vector2, vel: Vector2) -> CharShot:
	var s := CharShot.new()
	s.kind = kind
	s.position = from
	s.velocity = vel
	s.player = _player()
	s.is_solid = level.is_solid_at
	get_parent().add_child(s)
	return s


func _skull() -> Vector2:
	return _player().global_position + Vector2(0, -4)


# ---------------------------------------------------------------------
#  Phase 1
# ---------------------------------------------------------------------
func _do_mic_drop(p: Node2D) -> void:
	var count := 8
	var at := 0.45 + _did * 0.2
	if _did < count and _state_time > at:
		var x: float
		if _did % 2 == 0:
			x = p.global_position.x + _rng.randf_range(-1.0, 1.0) * T
		else:
			x = _rng.randf_range(_left + 24.0, _right - 24.0)
		x = clampf(x, _left + 20.0, _right - 20.0)
		var s := _shot("mic", Vector2(x, _ceil_y + 10.0), Vector2.ZERO)
		s.delay = 0.75
		s.floor_y = _floor_y
		s.color = Art.NEON[_did % Art.NEON.size()]
		Sfx.play("blink", 1.4)
		_did += 1
	if _state_time > 0.45 + count * 0.2 + 1.4:
		_next()


func _do_screech(p: Node2D) -> void:
	_face_player()
	var count := 10
	var gap := 0.13 / _m()
	var at := 0.6 + _did * gap
	if _did == 0 and _state_time < 0.05:
		Sfx.play("scream", 1.6)
	if _did < count and _state_time > at:
		var from := _finger()
		var vel := (_skull() - from).normalized() * 560.0
		var s := _shot("laser", from, vel)
		s.color = Color("ff4fd8") if _did % 2 == 0 else Color("39e6ff")
		Sfx.play("zap", 1.8)
		_did += 1
	if _state_time > 0.6 + count * gap + 0.5:
		_next()


func _finger() -> Vector2:
	return position + Vector2(facing * 46.0, -66.0)


func _do_cd_spin(p: Node2D) -> void:
	if _did == 0:
		_face_player()
		if int(_state_time * 12.0) % 3 == 0:
			Sfx.play("tick", 2.0)
		if _state_time > 0.7:
			_did = 1
			var from := position + Vector2(facing * 26.0, -60.0)
			var base := (_skull() - from).angle()
			for off in [-0.35, 0.35]:
				var s := _shot("cd", from, Vector2.from_angle(base + off) * 300.0 * _m())
				s.bounces = 4
				s.life = 5.0
				s.color = Color("d9dde6")
			Sfx.play("dash", 1.3)
	elif _state_time > 2.2:
		_next()


func _do_glow_throw(p: Node2D) -> void:
	var count := 10
	var gap := 0.15 / _m()
	if _did < count and _state_time > 0.45 + _did * gap:
		_face_player()
		var from := position + Vector2(facing * 22.0, -76.0)
		var tx := clampf(p.global_position.x + _rng.randf_range(-1.2, 1.2) * T, _left + 20.0, _right - 20.0)
		var ty := _floor_y - 10.0
		var tau := 0.85
		var vx := (tx - from.x) / tau
		var vy := ((ty - from.y) - 0.5 * CharShot.GRAVITY * tau * tau) / tau
		var s := _shot("glow", from, Vector2(vx, vy))
		s.color = Art.NEON[_did % Art.NEON.size()]
		Sfx.play("dash", 1.8)
		_did += 1
	if _state_time > 0.45 + count * gap + 1.1:
		_next()


# ---------------------------------------------------------------------
#  DISCO FRENZY
# ---------------------------------------------------------------------
func _ball_pos() -> Vector2:
	var low := minf(_ceil_y + 3.5 * T, _floor_y - 6 * T)
	return Vector2((_left + _right) * 0.5, lerpf(_ceil_y - 30.0, low, _ball_y))


func _do_lightshow(p: Node2D, delta: float) -> void:
	var volleys := 3
	var gap := 1.5 / _m()
	if _state_time < 0.9:
		_ball_y = clampf(_state_time / 0.8, 0.0, 1.0)
		if _did == 0:
			_did = 1
			Sfx.play("win", 0.9)
			if not _taught.has("ball"):
				_taught["ball"] = true
				level.hud.show_banner("LASER LIGHTSHOW!\nGet out of the thin lines!", 2.0, 22)
		return
	var v := int((_state_time - 0.9) / gap)
	if v < volleys and _did - 1 <= v:
		_did += 1
		var from := _ball_pos()
		var aim := (_skull() - from).angle()
		var angles: Array = [aim]
		var tries := 0
		while angles.size() < 4 and tries < 60:
			tries += 1
			var a := _rng.randf_range(PI * 0.1, PI * 0.9)
			var ok := true
			for b in angles:
				if absf(a - b) < 0.42:
					ok = false
			if ok:
				angles.append(a)
		for a in angles:
			_beams.append({"from": from, "to": _ray(from, a), "t": 0.0, "warn": BEAM_WARN, "fire": BEAM_FIRE, "w": 12.0})
		Sfx.play("cast", 1.7)
	var end := 0.9 + volleys * gap + 0.3
	if _state_time > end:
		_ball_y = clampf(1.0 - (_state_time - end) / 0.6, 0.0, 1.0)
		if _state_time > end + 0.6:
			_ball_y = 0.0
			_next()


## From `from` along angle `a` to the first solid cell.
func _ray(from: Vector2, a: float) -> Vector2:
	var d := Vector2.from_angle(a)
	var pt := from
	for i in 220:
		pt += d * 8.0
		if level.is_solid_at(pt):
			return pt
	return pt


func _do_subwoofer(p: Node2D) -> void:
	_face_player()
	var blasts := 3
	var at := 0.6 + _did * 0.5 / _m()
	if _did < blasts and _state_time > at:
		var from := position + Vector2(facing * 44.0, -52.0)
		var aim := (_skull() - from).angle()
		var offs: Array = [-0.54, -0.18, 0.18, 0.54] if _did % 2 == 0 else [-0.5, -0.25, 0.0, 0.25, 0.5]
		for o in offs:
			_shot("wave", from, Vector2.from_angle(aim + o) * 300.0 * _m())
		Sfx.play("boom", 1.4)
		level.shake(4.0, 0.15)
		_did += 1
	elif _did == blasts and _state_time > 2.3:
		_did += 1
		var from := position + Vector2(facing * 30.0, -90.0)
		var tx := clampf(p.global_position.x, _left + 40.0, _right - 40.0)
		var tau := 1.0
		var vx := (tx - from.x) / tau
		var vy := ((_floor_y - 30.0 - from.y) - 0.5 * CharShot.GRAVITY * 0.8 * tau * tau) / tau
		var s := _shot("sub", from, Vector2(vx, vy))
		s.life = 3.0
		Sfx.play("dash", 0.6)
	if _state_time > 3.7:
		_next()


func _holding_sub() -> bool:
	return state == State.SUBWOOFER and _did <= 3


func _do_rap(p: Node2D) -> void:
	var waves := 3
	var gap := 2.5
	var at := 0.3 + _did * gap
	if _did < waves and _state_time > at:
		var x0 := int((_left + 16.0) / T)
		var x1 := int((_right - 16.0) / T)
		for cx in range(x0, x1 + 1):
			if ((cx - x0) / 2 + _did) % 2 == 0:
				_faders.append({"x": cx * T + 16.0, "t": 0.0})
		Sfx.play("blink", 1.0)
		if _did == 0 and not _taught.has("rap"):
			_taught["rap"] = true
			level.hud.show_banner("RAP BATTLE!\nDon't stand where the floor flashes!", 2.0, 22)
		_did += 1
	if int(_state_time * 4.0) != int((_state_time - get_physics_process_delta_time()) * 4.0):
		Sfx.play("honk", 0.8 + 0.2 * (int(_state_time * 4.0) % 3))
	if _state_time > 0.3 + (waves - 1) * gap + FADER_WARN + 1.0:
		_next()


func _do_beat_drop(p: Node2D, delta: float) -> void:
	var st := _state_time
	if st < 0.5:
		if _did == 0:
			_did = 1
			Sfx.play("zap", 0.5)
			Sfx.play("vanish", 0.7)
		return
	if st < 0.5 + DARK_TIME:
		if not _hidden:
			_hidden = true
			_dark_goal = 0.93
			if not _taught.has("drop"):
				_taught["drop"] = true
				level.hud.show_banner("BEAT DROP!\nKeep moving!", 1.8, 24)
		_trail.append([_t, p.global_position])
		while _trail.size() > 2 and _trail[0][0] < _t - SPOT_LAG - 0.2:
			_trail.pop_front()
		if int(st * 2.0) != int((st - delta) * 2.0):
			Sfx.play("boom", 0.5)  # the beat in the dark
		return
	if _strike == Vector2.INF:
		# the light's back: she goes for where the spotlight was a second ago
		_dark_goal = 0.0
		var spot: Vector2 = p.global_position
		for e in _trail:
			if e[0] <= _t - SPOT_LAG:
				spot = e[1]
		_strike = Vector2(clampf(spot.x, _left + 24.0, _right - 24.0), _floor_y)
		_trail.clear()
		_zoom_from = Vector2(_strike.x - signf(p.global_position.x - _strike.x + 0.01) * 260.0, _floor_y - 220.0)
		Sfx.play("scream", 1.5)
	var zt := st - 0.5 - DARK_TIME
	if zt < 0.3:
		return  # the mark flashes
	if _hidden:
		_hidden = false
		facing = signf(_strike.x - _zoom_from.x)
	var k := clampf((zt - 0.3) / 0.22, 0.0, 1.0)
	position = _zoom_from.lerp(_strike, k)
	if k >= 1.0 and _did == 1:
		_did = 2
		reset_physics_interpolation()
		_impact = 1.0
		level.shake(12.0, 0.4)
		Sfx.play("boom", 0.8)
		Sfx.play("flame", 0.8)
		var d: Vector2 = p.global_position - _strike
		if absf(d.x) < 50.0 and d.y > -120.0 and d.y < 10.0:
			p.hurt()
	if zt > 1.3:
		_strike = Vector2.INF
		_next()


func _do_encore(p: Node2D, delta: float) -> void:
	var st := _state_time
	if _did == 0:
		_did = 1
		_dark_goal = 0.75
		Sfx.play("vanish", 1.2)
		# off to the side away from the skull, so she dashes right past it
		var mid := (_left + _right) * 0.5
		var to_left: bool = p.global_position.x > mid
		position.x = _left + 2 * T if to_left else _right - 2 * T
		reset_physics_interpolation()
		_dash_dir = 1.0 if to_left else -1.0
		facing = _dash_dir
		_last_pile = position.x
	if st < 1.2:
		if _did == 1 and st > 0.5:
			_did = 2
			Sfx.play("scream", 1.2)
			level.hud.show_banner("ENCORE!", 1.0, 34)
		return
	if _did == 2:
		var end := _right - 2 * T if _dash_dir > 0.0 else _left + 2 * T
		position.x += _dash_dir * DASH_SPEED * _m() * delta
		if absf(position.x - _last_pile) >= CONFETTI_GAP:
			_last_pile += _dash_dir * CONFETTI_GAP
			_confetti.append({"x": _last_pile, "t": 0.0})
			Sfx.play("tick", 1.6)
		if (position.x - end) * _dash_dir >= 0.0:
			position.x = end
			_did = 3
			_state_time = 1.2
			Sfx.play("slam", 1.2)
		return
	# waiting for the last confetti to go off
	if _confetti.is_empty() and st > 1.6:
		_dark_goal = 0.0
		_next()


func _dashing() -> bool:
	return state == State.ENCORE and _did == 2


# ---------------------------------------------------------------------
#  Effects that live in the arena
# ---------------------------------------------------------------------
func _update_beams(delta: float) -> void:
	var p := _player()
	for i in range(_beams.size() - 1, -1, -1):
		var b: Dictionary = _beams[i]
		b["t"] += delta
		var t: float = b["t"]
		if t > b["warn"] + b["fire"]:
			_beams.remove_at(i)
			continue
		if t > b["warn"] and p and not p.dead:
			if _seg_dist(p.global_position + Vector2(0, -2), b["from"], b["to"]) < b["w"] * 0.5 + 9.0:
				p.hurt()
	if _beams.is_empty() and state != State.LIGHTSHOW:
		_ball_y = maxf(0.0, _ball_y - delta * 2.0)


func _update_faders(delta: float) -> void:
	var p := _player()
	for i in range(_faders.size() - 1, -1, -1):
		var f: Dictionary = _faders[i]
		var was: float = f["t"]
		f["t"] += delta
		if was < FADER_WARN and f["t"] >= FADER_WARN and i == 0:
			Sfx.play("slam", 1.4)
			level.shake(5.0, 0.2)
		var up := _fader_up(f["t"])
		if up < 0.0:
			_faders.remove_at(i)
			continue
		if up > 0.3 and p and not p.dead:
			var d: Vector2 = p.global_position - Vector2(f["x"], _floor_y)
			if absf(d.x) < 12.0 + 9.0 and d.y > -FADER_HEIGHT * up - 12.0:
				p.hurt()


## How far up a fader is at time `t` (0-1), or -1 when it's done.
func _fader_up(t: float) -> float:
	var r := t - FADER_WARN
	if r < 0.0:
		return 0.0
	if r < 0.12:
		return r / 0.12
	if r < 0.7:
		return 1.0
	if r < 0.95:
		return 1.0 - (r - 0.7) / 0.25
	return -1.0


func _update_confetti(delta: float) -> void:
	for i in range(_confetti.size() - 1, -1, -1):
		var c: Dictionary = _confetti[i]
		var was: float = c["t"]
		c["t"] += delta
		if was < CONFETTI_FUSE and c["t"] >= CONFETTI_FUSE:
			Sfx.play("zap", 1.3)
			_beams.append({"from": Vector2(c["x"], _floor_y), "to": _ray(Vector2(c["x"], _floor_y - 4.0), -PI * 0.5),
				"t": BEAM_WARN, "warn": BEAM_WARN, "fire": 0.45, "w": 16.0})
		if c["t"] > CONFETTI_FUSE + 0.1:
			_confetti.remove_at(i)


func _update_dark(delta: float) -> void:
	_dark_amount = move_toward(_dark_amount, _dark_goal, delta * 3.5)
	_set_dark(_dark_amount)


func _set_dark(a: float) -> void:
	if a <= 0.0 and _dark == null:
		return
	if _dark == null:
		_dark = Darkness.new()
		_dark.level = level
		level.add_child(_dark)
	_dark.lift = 1.0 - a
	_dark._lift = 1.0 - a
	_dark.visible = a > 0.0


# ---------------------------------------------------------------------
#  Touching her
# ---------------------------------------------------------------------
func _check_player(p: Node2D) -> void:
	if p.dead or _hidden or state in [State.WAIT, State.INTRO, State.HURT, State.RAGE, State.DEAD]:
		return
	var pos: Vector2 = p.global_position
	var on_her := absf(pos.x - position.x) < 17.0 + 10.0 and pos.y > position.y - Art.HEIGHT - 13.0 and pos.y < position.y + 4.0
	if not on_her:
		return
	if state == State.VOICELESS:
		if p.is_falling_onto(position.y - 70.0):
			_take_hit(p)
		return
	if _grace > 0.0:
		return
	if not _dashing() and _impact <= 0.0 and p.is_falling_onto(position.y - 80.0):
		# no good jumping on her while she's singing: she shrugs you off
		p.bounce()
		p.knockback(signf(pos.x - position.x + 0.01) * 360.0)
		Sfx.play("bounce", 0.8)
		_grace = 0.3
		return
	p.hurt()


static func _seg_dist(pt: Vector2, a: Vector2, b: Vector2) -> float:
	var ab := b - a
	var k := clampf((pt - a).dot(ab) / maxf(ab.length_squared(), 0.001), 0.0, 1.0)
	return pt.distance_to(a + ab * k)


## Skull Rain (a team skin's ability) beats a boss in one touch.
func smite(p: Node2D) -> void:
	if hp > 0 and state != State.DEAD and not _hidden:
		hp = 1
		_take_hit(p)


func _take_hit(p: Node2D) -> void:
	if _hidden or state == State.DEAD or state == State.HURT:
		return
	hp -= 1
	p.bounce()
	p.knockback(signf(p.global_position.x - position.x + 0.01) * 320.0)
	level.hud.set_boss_hp(hp)
	level.shake(8.0, 0.3)
	_queue.clear()
	_attacks = 0
	_clear_projectiles()
	if hp <= 0:
		Sfx.play("win", 0.8)
		Sfx.play("scream", 0.9)
		_set_state(State.DEAD)
		level.hud.hide_boss_bar()
	else:
		Sfx.play("boss_hit")
		_set_state(State.HURT)


func _clear_projectiles() -> void:
	for proj in get_tree().get_nodes_in_group("boss_projectile"):
		proj.queue_free()
	_beams.clear()
	_faders.clear()
	_confetti.clear()
	_trail.clear()
	_strike = Vector2.INF
	_hidden = false
	_dark_goal = 0.0
	_ball_y = 0.0


## Back to waiting at full health (the level calls this when the skull respawns).
func reset() -> void:
	if state == State.DEAD:
		return
	hp = MAX_HP
	position = _home
	reset_physics_interpolation()
	facing = -1.0
	_queue.clear()
	_attacks = 0
	_alpha = 1.0
	_frenzy_done = false
	_clear_projectiles()
	_dark_amount = 0.0
	_set_dark(0.0)
	_set_state(State.WAIT)
	level.hud.hide_boss_bar()


func defeat_text() -> String:
	return "CHARLOTTE TAKES A BOW!\nWhat a show! The way out is open."


## Light (only matters in the dark of BEAT DROP and ENCORE, darkness.gd).
func light() -> Vector3:
	if _hidden:
		return Vector3.ZERO
	if state == State.ENCORE:
		return Vector3(position.x, position.y - 56.0, 150.0)
	return Vector3(position.x, position.y - 56.0, 90.0)


# ---------------------------------------------------------------------
#  Drawing
# ---------------------------------------------------------------------
func _pose() -> Dictionary:
	var eyes := "angry" if is_frenzy() else "happy"
	var bob := sin(_t * 6.0) * 1.5
	match state:
		State.WAIT:
			return {"arm_f": 2.6 + sin(_t * 4.0) * 0.3, "arm_b": 2.6 - sin(_t * 4.0) * 0.3, "eyes": "closed",
				"bob": absf(sin(_t * 4.0)) * -4.0}
		State.INTRO:
			return {"arm_f": 2.3, "arm_b": 0.6, "held": "mic", "mouth": 0.5 + 0.5 * absf(sin(_t * 14.0)), "eyes": eyes}
		State.MOVE:
			return {"arm_f": 0.6 + sin(_t * 14.0) * 0.4, "arm_b": 0.6 - sin(_t * 14.0) * 0.4, "eyes": eyes,
				"bob": absf(sin(_t * 14.0)) * -4.0}
		State.MIC_DROP:
			return {"arm_f": PI - 0.2, "arm_b": PI - 0.4, "held": "mic", "mouth": 0.4, "eyes": eyes}
		State.SCREECH:
			var shake := sin(_t * 60.0) * 0.05 if _state_time > 0.6 else 0.0
			return {"arm_f": PI * 0.5 + shake, "arm_b": 0.3, "held": "point", "mouth": 1.0 if _state_time > 0.3 else 0.3,
				"eyes": "angry"}
		State.CD_SPIN:
			if _did == 0:
				return {"arm_f": 1.3, "arm_b": 1.3, "held": "cd2", "eyes": eyes}
			return {"arm_f": PI * 0.55, "arm_b": 0.5, "eyes": eyes, "mouth": 0.4}
		State.GLOW_THROW:
			var swing := fmod(_state_time * 6.5, 1.0)
			return {"arm_f": lerpf(PI * 0.9, PI * 0.35, swing), "arm_b": 0.4, "held": "glow", "eyes": eyes}
		State.LIGHTSHOW:
			return {"arm_f": PI - 0.1, "arm_b": PI - 0.1, "eyes": eyes, "mouth": 0.6, "bob": absf(sin(_t * 8.0)) * -3.0}
		State.SUBWOOFER:
			return {"arm_f": 1.5, "arm_b": 1.5, "eyes": eyes, "mouth": 0.8 if _did > 0 else 0.2}
		State.RAP:
			return {"arm_f": 2.3, "arm_b": 1.2 + sin(_t * 10.0) * 0.5, "held": "mic",
				"mouth": absf(sin(_t * 16.0)), "eyes": eyes, "bob": absf(sin(_t * 8.0)) * -3.0}
		State.BEAT_DROP:
			if _strike != Vector2.INF:
				return {"arm_f": PI - 0.3, "arm_b": 0.8, "held": "flame_mic", "mouth": 1.0, "eyes": "angry"}
			return {"arm_f": 0.3, "arm_b": 0.3, "eyes": eyes}
		State.ENCORE:
			if _dashing():
				return {"arm_f": 2.0, "arm_b": 0.2, "held": "mic", "mouth": 1.0, "eyes": "angry",
					"bob": absf(sin(_t * 24.0)) * -4.0}
			return {"arm_f": 2.8, "arm_b": 2.8, "held": "mic", "mouth": 0.6, "eyes": eyes}
		State.VOICELESS:
			return {"arm_f": PI * 0.78, "arm_b": 0.2, "eyes": "tired", "mouth": 0.0, "bob": sin(_t * 3.0) * 1.0}
		State.HURT:
			return {"arm_f": 2.6, "arm_b": 2.6, "eyes": "closed", "mouth": 0.6}
		State.RAGE:
			return {"arm_f": PI - 0.1 + sin(_t * 18.0) * 0.2, "arm_b": PI - 0.1 - sin(_t * 18.0) * 0.2, "held": "mic",
				"mouth": 1.0, "eyes": "angry", "bob": absf(sin(_t * 10.0)) * -10.0}
		State.DEAD:
			return {"arm_f": 2.0, "arm_b": 0.3, "eyes": "closed", "mouth": 0.3}
	return {"eyes": eyes, "bob": bob}


func _draw() -> void:
	if _hidden:
		return
	var tint := Color(1, 1, 1, _alpha)
	if state == State.HURT:
		tint = Color(1, 0.5, 0.5, 1.0) if int(_t * 16.0) % 2 == 0 else Color.WHITE
	# BEAT DROP: she glitches before she goes (coloured copies jumping about)
	if state == State.BEAT_DROP and _state_time < 0.5 and int(_t * 30.0) % 2 == 0:
		var j := Vector2(_rng.randf_range(-6, 6), 0)
		draw_set_transform(j, 0.0, Vector2(facing, 1.0))
		Art.draw_charlotte(self, Vector2.ZERO, _t, _pose(), Color(0.3, 1, 1, 0.6))
		draw_set_transform(-j, 0.0, Vector2(facing, 1.0))
		Art.draw_charlotte(self, Vector2.ZERO, _t, _pose(), Color(1, 0.3, 1, 0.6))
		draw_set_transform(Vector2.ZERO)
		return
	# ENCORE: an after-image trail while she dashes
	if _dashing():
		for i in 3:
			draw_set_transform(Vector2(-_dash_dir * 26.0 * (i + 1), 0), 0.0, Vector2(facing, 1.0))
			Art.draw_charlotte(self, Vector2.ZERO, _t, _pose(), Color(Art.NEON[i], 0.35 - i * 0.1))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(facing, 1.0))
	Art.draw_charlotte(self, Vector2.ZERO, _t, _pose(), tint)
	if _holding_sub():
		Art.draw_subwoofer(self, Vector2(40, -54), 46.0, 1.0 if _state_time > 0.6 and fmod(_state_time - 0.6, 0.5) < 0.15 else 0.0, _t)
	draw_set_transform(Vector2.ZERO)
	if state == State.VOICELESS:
		# "..." in a speech bubble, and a hint arrow: jump on her now!
		var b := Vector2(0, -Art.HEIGHT - 22.0)
		draw_rect(Rect2(b + Vector2(-20, -12), Vector2(40, 22)), Color.WHITE)
		draw_rect(Rect2(b + Vector2(-20, -12), Vector2(40, 22)), Art.OUTLINE, false, 2.0)
		draw_colored_polygon(PackedVector2Array([b + Vector2(-4, 10), b + Vector2(6, 10), b + Vector2(-2, 18)]), Color.WHITE)
		for i in 3:
			var on := int(_t * 3.0) % 4 > i
			draw_rect(Rect2(b + Vector2(-11 + i * 9, -2), Vector2(4, 4)), Art.OUTLINE if on else Color("c0c0c8"))
		var bob := sin(_t * 6.0) * 4.0
		draw_colored_polygon(PackedVector2Array([Vector2(-9, -Art.HEIGHT - 58 + bob), Vector2(9, -Art.HEIGHT - 58 + bob),
			Vector2(0, -Art.HEIGHT - 44 + bob)]), Color("ffd166"))
	if state == State.DEAD:
		# she takes a bow: little hearts and notes float up
		for i in 4:
			var ft := fmod(_state_time * 0.7 + i * 0.25, 1.0)
			Art.draw_note(self, Vector2(-30 + i * 20, -Art.HEIGHT - ft * 50.0), 1.2, Color(Art.NEON[i], 1.0 - ft))


## Everything in the arena, in world coordinates (the `_fx` child).
func _draw_fx() -> void:
	var ci := _fx
	# DISCO FRENZY: spotlights sweeping from the ceiling
	if is_frenzy() and state != State.DEAD and state != State.WAIT:
		for i in 3:
			var x := lerpf(_left, _right, (i + 0.5) / 3.0)
			var a := PI * 0.5 + sin(_t * (0.9 + i * 0.3) + i * 2.0) * 0.5
			var top := Vector2(x, _ceil_y)
			var d := Vector2.from_angle(a) * (_floor_y - _ceil_y) / maxf(sin(a), 0.3)
			var side := Vector2.from_angle(a + PI * 0.5) * 40.0
			ci.draw_colored_polygon(PackedVector2Array([top, top + d + side, top + d - side]), Color(Art.NEON[i], 0.07))
	if _strobe > 0.0 and int(_t * 12.0) % 2 == 0:
		ci.draw_rect(Rect2(_left, _ceil_y, _right - _left, _floor_y - _ceil_y), Color(Art.NEON[int(_t * 6.0) % 5], 0.12))
	# the disco ball
	if _ball_y > 0.0:
		Art.draw_disco_ball(ci, _ball_pos(), 22.0, _t)
	# laser beams: thin flickering lines first, then the real thing
	for b in _beams:
		var t: float = b["t"]
		var col: Color = Art.NEON[int(b["from"].x + b["to"].x) % 5]
		if t < b["warn"]:
			if int(t * 14.0) % 2 == 0:
				ci.draw_line(b["from"], b["to"], Color(col, 0.6), 2.0)
		else:
			var w: float = b["w"] * (1.0 - 0.3 * (t - b["warn"]) / b["fire"])
			ci.draw_line(b["from"], b["to"], Color(col, 0.35), w * 1.8)
			ci.draw_line(b["from"], b["to"], col, w)
			ci.draw_line(b["from"], b["to"], Color.WHITE, w * 0.35)
	# RAP BATTLE: flashing floor, then the faders shoot up
	for f in _faders:
		var t: float = f["t"]
		var x: float = f["x"]
		if t < FADER_WARN:
			var fast := t > FADER_WARN - 0.6
			if int(t * (16.0 if fast else 7.0)) % 2 == 0:
				ci.draw_rect(Rect2(x - 15, _floor_y - 6, 30, 6), Color("ff4fd8"))
				ci.draw_rect(Rect2(x - 15, _floor_y - 40, 30, 34), Color(Color("ff4fd8"), 0.12))
			else:
				ci.draw_rect(Rect2(x - 15, _floor_y - 4, 30, 4), Color("ffd23f"))
		else:
			Art.draw_fader(ci, Vector2(x, _floor_y), FADER_HEIGHT, maxf(0.0, _fader_up(t)), _t)
	# ENCORE: confetti piles fizzing before they go off
	for c in _confetti:
		var x: float = c["x"]
		var k := clampf(c["t"] / CONFETTI_FUSE, 0.0, 1.0)
		for i in 7:
			var a := i * 0.9 + _t * (3.0 + 6.0 * k)
			var r := 4.0 + 6.0 * k
			var pt := Vector2(x + cos(a) * r, _floor_y - 6.0 - absf(sin(a * 1.3)) * (4.0 + 10.0 * k))
			ci.draw_rect(Rect2(pt - Vector2(2, 2), Vector2(4, 4)), Art.NEON[i % 5])
	# BEAT DROP: the yellow spotlight on the skull, and the mark where she'll strike
	if state == State.BEAT_DROP and _hidden and _strike == Vector2.INF and _player():
		var pp: Vector2 = _player().global_position
		ci.draw_colored_polygon(PackedVector2Array([pp + Vector2(-6, -300), pp + Vector2(6, -300),
			pp + Vector2(34, 14), pp + Vector2(-34, 14)]), Color(1.0, 0.92, 0.3, 0.18))
		ci.draw_rect(Rect2(pp + Vector2(-30, 10), Vector2(60, 5)), Color(1.0, 0.9, 0.3, 0.55))
	if _strike != Vector2.INF and state == State.BEAT_DROP:
		var on := int(_t * 16.0) % 2 == 0
		ci.draw_rect(Rect2(_strike + Vector2(-48, -5), Vector2(96, 5)), Color("ffd23f") if on else Color("ff7a1f"))
		ci.draw_colored_polygon(PackedVector2Array([_strike + Vector2(-48, 0), _strike + Vector2(48, 0),
			_strike + Vector2(8, -300), _strike + Vector2(-8, -300)]), Color(1.0, 0.92, 0.3, 0.16))
	if _impact > 0.0:
		var c := _strike if _strike != Vector2.INF else position
		for i in 8:
			var a := PI + i * PI / 7.0
			var r := 20.0 + 60.0 * (1.0 - _impact)
			ci.draw_circle(c + Vector2(cos(a) * r, sin(a) * r * 0.6), 6.0 * _impact + 2.0, Color(1.0, 0.5 + 0.3 * (i % 2), 0.1, _impact))


## The website / editor picture.
static func draw_charlotte(ci: CanvasItem, c: Vector2, t: float, frenzy: bool = false) -> void:
	Art.draw_portrait(ci, c, t, frenzy)
