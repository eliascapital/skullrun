extends Node2D
## THE EDIT GOD: the boss of classic level 90 (map character `` ` ``). Put him on
## the floor of an arena with a wall at each end, about 30 tiles wide with the
## ceiling 10+ tiles up. elias's idea: he can change into ANY boss and use
## their powers, and he has 6 stages: NORMAL, ANGRY and INSANE (two stages
## each; that split, and the attacks, are Claude's design).
##
## He looks like a robed god with a computer screen for a face, a crown of
## cursor arrows and a giant pencil. He fights in rounds:
##   MORPH  - a glitchy flash, and he's turned into one of the old bosses
##            (the Bone King, Mortis, Alethea, Jett, Alexandra, Ben, King
##            Goliath, William or the Reaper), still wearing his cursor crown.
##            Each copy has two of that boss's moves (FORMS below).
##   MOVE   - "cut and paste": he fades out and pops up somewhere else.
##   DELETE - his own move, at the end of each round: he drags a selection box
##            over the floor where the skull is, it flashes, then everything
##            inside is DELETED (get out of the box!). Insane: two boxes.
##   CRASH  - after DELETE he crashes: he falls to the floor with ERROR on his
##            screen. That's the only time jumping on him hurts him (any other
##            time he bounces you off).
## Stages (one per hit, 6 hits): 1-2 NORMAL (two copies a round), 3-4 ANGRY
## (three copies a round, faster), 5-6 INSANE (he flips between copies after
## every move, mixing their powers, faster still, and two DELETE boxes).
## If the skull dies he goes back to waiting at full health.

signal defeated

const FONT = preload("res://assets/fonts/rubik_medium.tres")
const BoneKing = preload("res://scripts/objects/bone_king.gd")
const Lich = preload("res://scripts/objects/lich.gd")
const Alethea = preload("res://scripts/objects/alethea.gd")
const Jett = preload("res://scripts/objects/jett.gd")
const Alexandra = preload("res://scripts/objects/alexandra.gd")
const Ben = preload("res://scripts/objects/ben.gd")
const KingGoliath = preload("res://scripts/objects/king_goliath.gd")
const William = preload("res://scripts/objects/william.gd")
const Reaper = preload("res://scripts/objects/reaper.gd")
const BossBone = preload("res://scripts/objects/boss_bone.gd")
const SoulBolt = preload("res://scripts/objects/soul_bolt.gd")
const SoulRain = preload("res://scripts/objects/soul_rain.gd")
const ClownProp = preload("res://scripts/objects/clown_prop.gd")
const Sickle = preload("res://scripts/objects/sickle.gd")
const Shockwave = preload("res://scripts/objects/boss_shockwave.gd")
const UnicornStar = preload("res://scripts/objects/unicorn_star.gd")
const ZombieHead = preload("res://scripts/objects/zombie_head.gd")
const GoliathWeb = preload("res://scripts/objects/goliath_web.gd")
const HyperBeam = preload("res://scripts/objects/hyper_beam.gd")
const ShadowOrb = preload("res://scripts/objects/shadow_orb.gd")
const ReaperSkull = preload("res://scripts/objects/reaper_skull.gd")
const GraveHand = preload("res://scripts/objects/grave_hand.gd")

const BOSS_NAME := "THE EDIT GOD"
const MAX_HP := 6
const T := 32.0
const CYAN := Color("5ff2ff")
const PINK := Color("ff5fd2")
const GOLD := Color("ffd166")
const MOODS := ["NORMAL", "ANGRY", "INSANE"]
const MOOD_COLORS := [Color("5ff2ff"), Color("ff9a3c"), Color("ff3f7f")]

## The bosses he can copy: name, their two moves, whether the copy floats
## (how high), and its body box (half width, height) for touching.
const FORMS := {
	"king": {"name": "THE BONE KING", "moves": ["bones", "charge"], "lift": 0.0, "box": Vector2(24, 84)},
	"lich": {"name": "MORTIS THE LICH", "moves": ["bolts", "rain"], "lift": 2.5 * T, "box": Vector2(22, 70)},
	"clown": {"name": "ALETHEA THE CLOWN", "moves": ["pies", "unicycle"], "lift": 0.0, "box": Vector2(24, 92)},
	"scarecrow": {"name": "JETT THE SCARECROW", "moves": ["sickle", "hop"], "lift": 0.0, "box": Vector2(24, 92)},
	"unicorn": {"name": "ALEXANDRA THE UNICORN", "moves": ["stars", "zoom"], "lift": 0.0, "box": Vector2(40, 76)},
	"zombie": {"name": "BEN THE ZOMBIE", "moves": ["flop", "heads"], "lift": 0.0, "box": Vector2(24, 88)},
	"spider": {"name": "KING GOLIATH", "moves": ["web", "beam"], "lift": 0.0, "box": Vector2(56, 64)},
	"demon": {"name": "WILLIAM THE WARP DEMON", "moves": ["orbs", "pull"], "lift": 3.0 * T, "box": Vector2(36, 80)},
	"reaper": {"name": "THE REAPER", "moves": ["skulls", "hands"], "lift": 2.0 * T, "box": Vector2(28, 90)},
}
const ALL_FORMS := ["king", "lich", "clown", "scarecrow", "unicorn", "zombie", "spider", "demon", "reaper"]
## One entry per stage (stage 1 = full health): which bosses he copies, how
## many copies a round, how fast, and whether he mixes them up (INSANE).
const STAGES := [
	{"mood": 0, "forms": ["king", "lich", "clown"], "count": 2, "speed": 1.0, "mix": false},
	{"mood": 0, "forms": ["scarecrow", "unicorn", "zombie"], "count": 2, "speed": 1.05, "mix": false},
	{"mood": 1, "forms": ["spider", "demon", "reaper"], "count": 3, "speed": 1.15, "mix": false},
	{"mood": 1, "forms": ALL_FORMS, "count": 3, "speed": 1.2, "mix": false},
	{"mood": 2, "forms": ALL_FORMS, "count": 5, "speed": 1.3, "mix": true},
	{"mood": 2, "forms": ALL_FORMS, "count": 6, "speed": 1.4, "mix": true},
]
const CRASH_TIME := [2.8, 2.4, 2.0]
const MORPH_TIME := [0.8, 0.6, 0.4]

enum State { WAIT, INTRO, MORPH, MOVE, ATTACK, CRASH, HURT, SHIFT, DEAD }

var level: Node2D
var hp := MAX_HP
var state := State.WAIT
var facing := -1.0
var form := "god"  # "god" = his own look, or a key of FORMS

var _t := 0.0
var _state_time := 0.0
var _did := 0
var _floor_y := 0.0
var _left := 0.0
var _right := 0.0
var _home := Vector2.ZERO
var _rng := RandomNumberGenerator.new()
var _queue: Array = []  # [form, move] pairs; ["god", "delete"] ends a round
var _move := ""
var _next_form := "god"
var _old_form := "god"
var _lift := 0.0  # how high he floats over the floor right now
var _hop := 0.0  # extra height while hopping / leaping
var _alpha := 1.0
var _grace := 0.0
var _hot := false  # touching him hurts even from above (charges, zooms)
var _passes := 0
var _from_x := 0.0
var _to_x := 0.0
var _boxes: Array = []  # DELETE: [Rect2] in world coordinates
var _box_k := 0.0  # 0 → 1 the box grows; 2 = deleting
var _sickle: Node2D
var _speech := ""
var _speech_t := 0.0
var _flash := 0.0
var _shifted := false

var _body: Node2D  # draws the boss he's copying (its own transform)
var _over: Node2D  # draws his crown, glitches and words on top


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
	_rng.seed = 90
	_body = Node2D.new()
	_body.draw.connect(_draw_body)
	add_child(_body)
	_over = Node2D.new()
	_over.draw.connect(_draw_over)
	add_child(_over)


func _player() -> Node2D:
	return level.player if level else null


func stage() -> int:
	return clampi(MAX_HP - hp, 0, STAGES.size() - 1)


func mood() -> int:
	return int(STAGES[stage()]["mood"])


func _m() -> float:
	return float(STAGES[stage()]["speed"])


## Where his eyes are (King Goliath's HYPERBEAM fires from here).
func eye_point() -> Vector2:
	return global_position + Vector2(facing * 30.0, -_lift - _hop - 40.0)


# ---------------------------------------------------------------------
#  Brain
# ---------------------------------------------------------------------
func _physics_process(delta: float) -> void:
	_t += delta
	_state_time += delta
	_grace = maxf(0.0, _grace - delta)
	_speech_t = maxf(0.0, _speech_t - delta)
	_flash = maxf(0.0, _flash - delta * 3.0)
	_body.queue_redraw()
	_over.queue_redraw()
	queue_redraw()
	var p := _player()
	if p == null:
		return
	_hot = false
	var want_lift: float = 0.0 if form == "god" or not FORMS.has(form) else float(FORMS[form]["lift"])
	if form == "god" and state in [State.ATTACK, State.MORPH, State.INTRO]:
		want_lift = 1.5 * T
	if state in [State.CRASH, State.HURT, State.DEAD, State.WAIT]:
		want_lift = 0.0
	if _move == "zoom" and _passes % 2 == 0 and mood() == 2 and state == State.ATTACK:
		want_lift = 64.0  # an insane middle pass up high: stay down!
	_lift = move_toward(_lift, want_lift, 260.0 * delta)
	match state:
		State.WAIT:
			_alpha = 0.5 + 0.15 * sin(_t * 2.0)
			var px: float = p.global_position.x
			if not p.dead and not p.frozen and px > _left + 64.0 and px < _right - 64.0 \
					and absf(p.global_position.y - _floor_y) < 9 * T:
				_set_state(State.INTRO)
				_face_player()
				Sfx.play("morph", 0.6)
				Sfx.play("zap", 0.5)
				level.shake(7.0, 0.5)
				level.hud.show_boss_bar(BOSS_NAME, MAX_HP)
				level.hud.show_banner("THE EDIT GOD: I can be ANY boss.\nLet me show you!", 2.8, 24)
		State.INTRO:
			_alpha = minf(1.0, _alpha + delta * 1.5)
			if _did == 0 and _state_time > 0.4:
				_did = 1
				_say("STAGE 1: NORMAL", 1.6)
			if _state_time > 2.6:
				_next()
		State.MORPH:
			if _did == 0:
				_did = 1
				_old_form = form
				Sfx.play("morph", 1.0 + 0.15 * mood())
			if _state_time > MORPH_TIME[mood()] * 0.5 and form != _next_form:
				form = _next_form
				level.hud.set_boss_name(BOSS_NAME if form == "god" else "EDIT GOD → " + str(FORMS[form]["name"]))
			if _state_time > MORPH_TIME[mood()]:
				_begin_move()
		State.MOVE:
			# cut ... and paste
			if _state_time < 0.22:
				_alpha = 1.0 - _state_time / 0.22
			elif _did == 0:
				_did = 1
				position.x = _to_x
				reset_physics_interpolation()
				_face_player()
				Sfx.play("click", 1.2)
			else:
				_alpha = minf(1.0, (_state_time - 0.22) / 0.2)
				if _state_time > 0.45:
					_alpha = 1.0
					_set_state(State.ATTACK)
		State.ATTACK:
			_do_move(p, delta)
		State.CRASH:
			if _state_time > CRASH_TIME[mood()]:
				Sfx.play("morph", 0.8)
				_say("REBOOTED!", 1.0)
				_next()
		State.HURT:
			if _state_time > 1.0:
				if hp in [4, 2] or not _shifted:
					_shifted = true
					_set_state(State.SHIFT)
					_shift_banner()
				else:
					_next()
		State.SHIFT:
			if int(_state_time * 10.0) % 3 == 0:
				level.shake(3.0 + 2.0 * mood(), 0.1)
			if _state_time > 1.6:
				_next()
		State.DEAD:
			_alpha = maxf(0.0, 1.0 - _state_time / 2.0)
			if _state_time > 2.2:
				defeated.emit()
				queue_free()
				return
	_check_player(p)


func _set_state(s: int) -> void:
	state = s
	_state_time = 0.0
	_did = 0


func _shift_banner() -> void:
	var n := stage() + 1
	Sfx.play("roar", 1.2 - 0.15 * mood())
	if hp == 4:
		level.hud.show_banner("THE EDIT GOD IS ANGRY!\nHe copies bosses faster!", 2.6, 24)
	elif hp == 2:
		level.hud.show_banner("THE EDIT GOD IS INSANE!\nHe mixes up every boss's powers!", 2.8, 24)
	else:
		level.hud.show_banner("STAGE %d OF 6" % n, 1.6, 26)
	_say("STAGE %d: %s" % [n, MOODS[mood()]], 1.6)


## Builds a round (copies, then DELETE) when the last one is done, and starts
## the next move: a MORPH first if it needs another look.
func _next() -> void:
	if _queue.is_empty():
		_queue = _make_round()
	var item: Array = _queue.pop_front()
	_next_form = item[0]
	_move = item[1]
	if _next_form != form:
		_set_state(State.MORPH)
	else:
		_begin_move()


func _make_round() -> Array:
	var st: Dictionary = STAGES[stage()]
	var pool: Array = (st["forms"] as Array).duplicate()
	_shuffle(pool)
	var out: Array = []
	var count := mini(int(st["count"]), pool.size())
	for i in count:
		var f: String = pool[i]
		var moves: Array = FORMS[f]["moves"]
		if st["mix"]:
			out.append([f, moves[_rng.randi_range(0, 1)]])
		else:
			out.append([f, moves[0]])
			out.append([f, moves[1]])
	out.append(["god", "delete"])
	return out


func _shuffle(a: Array) -> void:
	for i in range(a.size() - 1, 0, -1):
		var j := _rng.randi_range(0, i)
		var tmp = a[i]
		a[i] = a[j]
		a[j] = tmp


## Before a move: cut and paste himself somewhere better, if he needs to.
func _begin_move() -> void:
	var p := _player()
	var px: float = p.global_position.x
	var far := _left + 3.5 * T if px > (_left + _right) * 0.5 else _right - 3.5 * T
	var need := false
	match _move:
		"charge", "unicycle", "zoom", "pies", "sickle":
			need = absf(px - far) > 6.0 * T and absf(position.x - far) > T  # start from the far side
		"delete", "flop", "hands", "rain":
			need = false
		_:
			need = absf(px - position.x) < 5.0 * T
	if need:
		_to_x = far
		_set_state(State.MOVE)
	else:
		_face_player()
		_set_state(State.ATTACK)


func _face_player() -> void:
	var p := _player()
	if p:
		var d: float = p.global_position.x - position.x
		if absf(d) > 4.0:
			facing = signf(d)


func _say(text: String, time: float = 1.4) -> void:
	_speech = text
	_speech_t = time


func _wall_ahead() -> float:
	return _right - 48.0 if facing > 0.0 else _left + 48.0


func _arena_x(x: float, margin: float = 40.0) -> float:
	return clampf(x, _left + margin, _right - margin)


## The middle of his body (world), for things he shoots.
func _core() -> Vector2:
	var h := 50.0 if not FORMS.has(form) else float(FORMS[form]["box"].y) * 0.6
	return global_position + Vector2(0, -_lift - _hop - h)


# ---------------------------------------------------------------------
#  Moves
# ---------------------------------------------------------------------
func _do_move(p: Node2D, delta: float) -> void:
	var m := _m()
	var st := _state_time
	var extra := mood()  # more of everything when he's angry or insane
	match _move:
		"bones":
			var n := 3 + extra
			var gap := 0.35 / m
			if _did < n and st > 0.35 + _did * gap:
				_did += 1
				_throw_bone(p)
			if st > 0.35 + n * gap + 0.6:
				_next()
		"charge", "unicycle":
			var speed := (520.0 if _move == "charge" else 600.0) * m
			if _did == 0:
				_passes = 2 if extra == 2 else 1
				_did = 1
				Sfx.play("roar" if _move == "charge" else "honk", 1.2)
			if _did == 1:
				if st > 0.6 / m:
					_did = 2
					Sfx.play("dash", 0.6)
			elif _did == 2:
				_hot = true
				position.x += facing * speed * delta
				var wall := _wall_ahead()
				if (position.x - wall) * facing >= 0.0:
					position.x = wall
					level.shake(8.0, 0.3)
					Sfx.play("slam")
					_passes -= 1
					_did = 3
					_state_time = 0.0
			elif _did == 3:
				if st > 0.4:
					if _passes > 0:
						facing = -facing
						_did = 2
					else:
						_next()
		"bolts":
			var volleys := 2 + (1 if extra == 2 else 0)
			var gap := 0.7 / m
			if _did < volleys and st > 0.5 + _did * gap:
				_did += 1
				_face_player()
				var n := 3 if extra == 0 else 5
				var aim: float = (p.global_position - _core()).angle()
				for k in n:
					var b := SoulBolt.new()
					b.velocity = Vector2.from_angle(aim + (k - (n - 1) * 0.5) * 0.26) * 250.0 * m
					b.is_solid = level.is_solid_at
					b.position = _core()
					get_parent().add_child(b)
				Sfx.play("cast", 1.1)
			if st > 0.5 + volleys * gap + 0.4:
				_next()
		"rain":
			if _did == 0 and st > 0.35:
				_did = 1
				var px: float = p.global_position.x
				var spots := [-2, -1, 0, 1, 2] if extra > 0 else [-1, 0, 1]
				for k in spots:
					var x := _arena_x(px + k * 2.6 * T + _rng.randf_range(-12, 12), 24.0)
					var r := SoulRain.new()
					r.position = Vector2(x, _floor_y)
					get_parent().add_child(r)
				Sfx.play("cast", 0.8)
			if st > 1.9:
				_next()
		"pies":
			var n := 3 + extra
			var gap := 0.55 / m
			if _did < n and st > 0.35 + _did * gap:
				_did += 1
				var pie := ClownProp.new()
				pie.kind = "pie"
				pie.color = PINK if _did % 2 == 0 else CYAN
				pie.velocity = Vector2(facing * 300.0 * m, 0)
				pie.is_solid = level.is_solid_at
				pie.position = Vector2(position.x + facing * 34.0, _floor_y - 9.0)
				get_parent().add_child(pie)
				Sfx.play("honk", 1.4)
			if st > 0.35 + n * gap + 0.5:
				_next()
		"sickle":
			if _did == 0 and st > 0.4:
				_did = 1
				_face_player()
				var s := Sickle.new()
				s.dir = facing
				s.speed = 380.0 * m
				s.floor_y = _floor_y
				s.home_x = position.x
				s.max_x = _wall_ahead()
				s.is_solid = level.is_solid_at
				s.position = Vector2(position.x + facing * 30.0, _floor_y - 20.0)
				get_parent().add_child(s)
				_sickle = s
				Sfx.play("dash", 1.3)
			if _did == 1 and (_sickle == null or not is_instance_valid(_sickle) or st > 4.0):
				_did = 2
				_state_time = 0.0
			if _did == 2 and _state_time > 0.3:
				_next()
		"hop":
			var hops := 2 + (1 if extra == 2 else 0)
			var dur := 0.6 / m
			var k := st / dur - _did
			if _did < hops:
				_hop = sin(clampf(k, 0.0, 1.0) * PI) * 2.0 * T
				if k >= 1.0:
					_did += 1
					_hop = 0.0
					_land_waves(Color("ffb23e"))
			elif st > hops * dur + 0.4:
				_next()
		"stars":
			var volleys := 2
			var gap := 0.8 / m
			if _did < volleys and st > 0.45 + _did * gap:
				_did += 1
				_face_player()
				var n := 5 + extra
				var from := global_position + Vector2(facing * 40.0, -_lift - 64.0)
				var aim: float = (p.global_position - from).angle()
				for i in n:
					var s := UnicornStar.new()
					s.velocity = Vector2.from_angle(aim + (i - (n - 1) * 0.5) * 0.2) * 300.0 * m
					s.is_solid = level.is_solid_at
					s.tint = [Color("ff5a5a"), Color("ffe066"), Color("6bff8f"), Color("5ec8ff"), Color("c58cff")][i % 5]
					s.position = from
					get_parent().add_child(s)
				Sfx.play("zap", 1.6)
			if st > 0.45 + volleys * gap + 0.4:
				_next()
		"zoom":
			if _did == 0:
				_passes = 3 if extra == 2 else 2
				_did = 1
				Sfx.play("scream", 1.0)
				_say("EDIIIIT!", 1.0)
			if _did == 1:
				if st > 0.7 / m:
					_did = 2
			elif _did == 2:
				_hot = true
				position.x += facing * 900.0 * m * delta
				var wall := _wall_ahead()
				if (position.x - wall) * facing >= 0.0:
					position.x = wall
					_passes -= 1
					_did = 3
					_state_time = 0.0
					Sfx.play("dash", 1.2)
			elif _did == 3:
				if st > 0.3:
					if _passes > 0:
						facing = -facing
						_did = 2
					else:
						_next()
		"flop":
			var leaps := 2 + (1 if extra == 2 else 0)
			var dur := 0.8 / m
			if _did < leaps:
				var k := (st - 0.2) / dur
				if k < 0.0:
					_from_x = position.x
					_to_x = _arena_x(p.global_position.x, 48.0)
					facing = signf(_to_x - _from_x + 0.01)
				else:
					position.x = lerpf(_from_x, _to_x, clampf(k, 0.0, 1.0))
					_hop = sin(clampf(k, 0.0, 1.0) * PI) * 4.0 * T
					if k >= 1.0:
						_hop = 0.0
						_did += 1
						_state_time = 0.0
						_land_waves(Color("8cff5a"))
			elif st > 0.6:
				_next()
		"heads":
			var n := 3 + extra
			var gap := 0.4 / m
			if _did < n and st > 0.4 + _did * gap:
				_did += 1
				_face_player()
				var from := global_position + Vector2(facing * 16.0, -_lift - 80.0)
				var tx: float = p.global_position.x + _rng.randf_range(-1.5, 1.5) * T
				var h := ZombieHead.new()
				h.velocity = _arc_to(from, Vector2(tx, _floor_y - 10.0), -320.0, ZombieHead.GRAVITY)
				h.is_solid = level.is_solid_at
				h.level = level
				h.thrower = self
				h.position = from
				h.add_to_group("boss_projectile")
				get_parent().add_child(h)
				Sfx.play("groan", 1.2)
			if st > 0.4 + n * gap + 0.8:
				_next()
		"web":
			var n := 2 + (1 if extra > 0 else 0)
			var gap := 0.45 / m
			if _did < n and st > 0.4 + _did * gap:
				_did += 1
				_face_player()
				var w := GoliathWeb.new()
				var from := eye_point() + Vector2(0, 16)
				w.velocity = (p.global_position - from).normalized() * GoliathWeb.SPEED
				w.is_solid = level.is_solid_at
				w.position = from
				get_parent().add_child(w)
				Sfx.play("thwip", 1.0)
			if st > 0.4 + n * gap + 0.5:
				_next()
		"beam":
			if _did == 0:
				_did = 1
				_face_player()
				var b := HyperBeam.new()
				b.boss = self
				b.player = p
				b.is_solid = level.is_solid_at
				get_parent().add_child(b)
			elif st < HyperBeam.AIM:
				_face_player()
			if st > HyperBeam.AIM + HyperBeam.LOCK + HyperBeam.FIRE + 0.3:
				_next()
		"orbs":
			var rings := 1 + (1 if extra > 0 else 0)
			if _did < rings and st > 0.5 + _did * 0.6 / m:
				_did += 1
				var n := 10
				for i in n:
					var o := ShadowOrb.new()
					var a := TAU * (i + 0.5 * (_did - 1)) / n
					o.velocity = Vector2.from_angle(a) * 190.0 * m
					o.look = "spike"
					o.is_solid = level.is_solid_at
					o.position = _core()
					get_parent().add_child(o)
				Sfx.play("void", 1.0)
			if st > 0.5 + rings * 0.6 / m + 1.0:
				_next()
		"pull":
			var dur := 2.6
			if st < dur:
				var d: float = position.x - p.global_position.x
				if absf(d) > 8.0 and not p.dead:
					p.drift = Vector2(signf(d) * minf(150.0 * m, absf(d) * 4.0), 0)
				if extra > 0 and _did < 2 and st > 0.8 + _did * 0.8:
					_did += 1
					var o := ShadowOrb.new()
					o.velocity = (p.global_position - _core()).normalized() * 220.0 * m
					o.is_solid = level.is_solid_at
					o.position = _core()
					get_parent().add_child(o)
				if int(st * 10.0) != int((st - delta) * 10.0) and int(st * 10.0) % 4 == 0:
					Sfx.play("void", 0.6)
			elif st > dur + 0.3:
				_next()
		"skulls":
			var n := 3 + extra
			if _did == 0 and st > 0.4:
				_did = 1
				for i in n:
					var s := ReaperSkull.new()
					s.velocity = Vector2.from_angle(-PI * 0.5 + (i - (n - 1) * 0.5) * 0.55) * ReaperSkull.SPEED
					s.player = p
					s.is_solid = level.is_solid_at
					s.position = _core()
					get_parent().add_child(s)
				Sfx.play("laugh", 0.8)
			if st > 2.6:
				_next()
		"hands":
			var n := 3 + extra
			var gap := 0.5 / m
			if _did < n and st > 0.3 + _did * gap:
				_did += 1
				var h := GraveHand.new()
				h.position = Vector2(_arena_x(p.global_position.x, 24.0), _floor_y)
				get_parent().add_child(h)
			if st > 0.3 + n * gap + 1.4:
				_next()
		"delete":
			_do_delete(p)
		_:
			_next()


func _throw_bone(p: Node2D) -> void:
	_face_player()
	var from := global_position + Vector2(facing * 22.0, -80.0)
	var tx: float = p.global_position.x + _rng.randf_range(-24, 24)
	var b := BossBone.new()
	b.velocity = _arc_to(from, Vector2(tx, _floor_y - 6.0), -480.0, BossBone.GRAVITY)
	b.is_solid = level.is_solid_at
	b.position = from
	get_parent().add_child(b)
	Sfx.play("dash", 1.5)


## The velocity that throws something from `from` with upward speed `vy`
## so it comes down on `to` (under `gravity`).
static func _arc_to(from: Vector2, to: Vector2, vy: float, gravity: float) -> Vector2:
	var dy := to.y - from.y
	var tf := (-vy + sqrt(maxf(vy * vy + 2.0 * gravity * dy, 1.0))) / gravity
	return Vector2((to.x - from.x) / maxf(tf, 0.2), vy)


## A hop or leap lands: two shockwaves run out along the floor.
func _land_waves(tint: Color) -> void:
	level.shake(7.0, 0.25)
	Sfx.play("stomp", 0.7)
	for dir in [-1.0, 1.0]:
		var w := Shockwave.new()
		w.dir = dir
		w.tint = tint
		w.life = 1.4
		w.is_solid = level.is_solid_at
		w.position = Vector2(position.x + dir * 30.0, _floor_y)
		get_parent().add_child(w)


## DELETE: a selection box over the floor where the skull is (two when
## he's insane): it grows, flashes, then everything inside is deleted.
func _do_delete(p: Node2D) -> void:
	var warn := 0.95 / _m()
	var st := _state_time
	if _did == 0:
		_did = 1
		_face_player()
		_boxes.clear()
		var px: float = p.global_position.x
		var w := 6.0 * T
		var h := 4.0 * T
		var x0 := clampf(px - w * 0.5, _left + 16.0, _right - 16.0 - w)
		_boxes.append(Rect2(x0, _floor_y - h, w, h))
		if mood() == 2:
			# a second box on the other side of the arena from the first
			var mid := (_left + _right) * 0.5
			var x1 := x0 + (8.0 * T if px < mid else -8.0 * T)
			x1 = clampf(x1, _left + 16.0, _right - 16.0 - w)
			_boxes.append(Rect2(x1, _floor_y - h, w, h))
		_say("SELECT...", 0.8)
		Sfx.play("click", 0.9)
	_box_k = clampf(st / 0.35, 0.0, 1.0)
	if _did == 1 and st > 0.35 + warn:
		_did = 2
		_box_k = 2.0
		_say("DELETE!", 0.8)
		Sfx.play("zap", 0.5)
		Sfx.play("crumble", 0.8)
		level.shake(6.0, 0.25)
	if _did == 2:
		_box_k = 2.0
		if st < 0.35 + warn + 0.3 and not p.dead:
			for r in _boxes:
				if (r as Rect2).grow(-4.0).has_point(p.global_position):
					p.hurt()
		if st > 0.35 + warn + 0.45:
			_boxes.clear()
			_box_k = 0.0
			_set_state(State.CRASH)
			Sfx.play("boss_hit", 0.5)
			_say("ERROR!", 1.2)


# ---------------------------------------------------------------------
#  Touching him
# ---------------------------------------------------------------------
func _check_player(p: Node2D) -> void:
	if p.dead or state in [State.WAIT, State.INTRO, State.MORPH, State.HURT, State.SHIFT, State.DEAD]:
		return
	var pos: Vector2 = p.global_position
	if state == State.CRASH:
		# crashed on the floor: jump on him now!
		if absf(pos.x - position.x) < 30.0 + 10.0 and pos.y > position.y - 70.0 - 13.0 and pos.y < position.y \
				and p.is_falling_onto(position.y - 60.0):
			_take_hit(p)
		return
	if _alpha < 0.6:
		return
	var box := Vector2(26, 100)
	if FORMS.has(form):
		box = FORMS[form]["box"]
	var feet := position.y - _lift - _hop
	if absf(pos.x - position.x) >= box.x + 10.0 or pos.y <= feet - box.y - 13.0 or pos.y >= feet + 13.0:
		return
	if _grace > 0.0:
		return
	if not _hot and p.is_falling_onto(feet - box.y + 14.0):
		# no good jumping on him now: he bounces you off
		p.bounce()
		p.knockback(signf(pos.x - position.x + 0.01) * 360.0)
		Sfx.play("bounce", 0.7)
		_grace = 0.3
		return
	p.hurt()


## Skull Rain (a team skin's ability) beats a boss in one touch.
func smite(p: Node2D) -> void:
	if hp > 0 and state != State.DEAD:
		hp = 1
		_take_hit(p)


func _take_hit(p: Node2D) -> void:
	if hp <= 0:
		return
	hp -= 1
	p.bounce()
	p.knockback(signf(p.global_position.x - position.x + 0.01) * 320.0)
	level.hud.set_boss_hp(hp)
	level.shake(9.0, 0.35)
	_queue.clear()
	_clear_projectiles()
	_boxes.clear()
	_hop = 0.0
	_alpha = 1.0
	_flash = 1.0
	form = "god"
	_next_form = "god"
	level.hud.set_boss_name(BOSS_NAME)
	if hp <= 0:
		Sfx.play("win", 0.7)
		Sfx.play("morph", 0.4)
		_say("FATAL ERROR...", 2.0)
		_set_state(State.DEAD)
		level.hud.hide_boss_bar()
	else:
		Sfx.play("boss_hit")
		_say(["NO! MY CODE!", "YOU CAN'T EDIT ME!", "UNDO! UNDO!", "THAT'S NOT IN MY PLAN!", "STOP THAT!"][hp % 5], 1.0)
		_shifted = false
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
	form = "god"
	_next_form = "god"
	_queue.clear()
	_boxes.clear()
	_hop = 0.0
	_lift = 0.0
	_alpha = 0.5
	_speech_t = 0.0
	_clear_projectiles()
	_set_state(State.WAIT)
	level.hud.hide_boss_bar()


func defeat_text() -> String:
	return "THE EDIT GOD CRASHED FOR GOOD!\nThe way out is open."


# ---------------------------------------------------------------------
#  Drawing
# ---------------------------------------------------------------------
## Behind him: the DELETE boxes and William's pull.
func _draw() -> void:
	for r in _boxes:
		var box := Rect2((r as Rect2).position - position, (r as Rect2).size)
		if _box_k >= 2.0:
			draw_rect(box, Color(Color("ff3030"), 0.45))
			draw_rect(box.grow(-6.0), Color(1, 1, 1, 0.25))
			continue
		var k := _box_k
		var shown := Rect2(box.position, Vector2(box.size.x * k, box.size.y * k))
		shown.position.y = box.end.y - shown.size.y
		var pulse := 0.5 + 0.5 * sin(_t * 18.0)
		draw_rect(shown, Color(CYAN, 0.08 + 0.1 * pulse))
		_dashed_rect(shown, Color(CYAN, 0.7 + 0.3 * pulse))
		if k >= 1.0:
			var txt := "DELETE?"
			var w := FONT.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x
			var at := Vector2(box.get_center().x - w * 0.5, box.position.y - 8.0)
			draw_string_outline(FONT, at, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, 5, Color(0.02, 0.03, 0.1))
			draw_string(FONT, at, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color("ff5f5f").lerp(Color.WHITE, pulse * 0.4))
	if state == State.ATTACK and _move == "pull" and _state_time < 2.6:
		var c := Vector2(0, -_lift - 50.0)
		for i in 4:
			var r := fmod(_t * 120.0 + i * 40.0, 160.0)
			draw_arc(c, 160.0 - r, 0.0, TAU, 32, Color(Color("9a4cff"), 0.1 + 0.06 * i), 3.0)


func _dashed_rect(r: Rect2, col: Color) -> void:
	var step := 12.0
	var off := fmod(_t * 30.0, step)
	var x := r.position.x - off
	while x < r.end.x:
		var a := maxf(x, r.position.x)
		var b := minf(x + step * 0.5, r.end.x)
		if b > a:
			draw_rect(Rect2(a, r.position.y, b - a, 2), col)
			draw_rect(Rect2(a, r.end.y - 2, b - a, 2), col)
		x += step
	var y := r.position.y - off
	while y < r.end.y:
		var a := maxf(y, r.position.y)
		var b := minf(y + step * 0.5, r.end.y)
		if b > a:
			draw_rect(Rect2(r.position.x, a, 2, b - a), col)
			draw_rect(Rect2(r.end.x - 2, a, 2, b - a), col)
		y += step


## The body: his own look, or the boss he's copying, drawn with that boss's
## own drawing code (each in its own place and size on the _body node).
func _draw_body() -> void:
	var a := _alpha
	var tint := Color(1, 1, 1, a)
	if state == State.HURT and int(_t * 16.0) % 2 == 0:
		tint = Color(1, 0.5, 0.5, 1.0)
	var f := form
	if state == State.MORPH and _state_time < MORPH_TIME[mood()] * 0.5:
		f = _old_form
	# during a MORPH the two looks flicker
	if state == State.MORPH and int(_t * 20.0) % 3 == 0:
		f = _next_form if f == _old_form else _old_form
	_body.modulate = tint
	var lift := _lift + _hop
	var jitter := Vector2.ZERO
	if state == State.MORPH or mood() == 2 and int(_t * 7.0) % 9 == 0:
		jitter = Vector2(_rng.randf_range(-3, 3), 0)
	var t := _t
	var crashed := state in [State.CRASH, State.DEAD]
	if f == "god" or crashed or not FORMS.has(f):
		_place(Vector2(0, -lift) + jitter, 1.0, 1.0)
		var pose := 1 if crashed else (2 if state == State.ATTACK and _move == "delete" else 0)
		draw_edit_god(_body, t, mood(), pose, facing)
		return
	var moving := state == State.ATTACK and _move in ["charge", "unicycle", "zoom"] and _did == 2
	match f:
		"king":
			_place(Vector2(0, -lift - BoneKing.HALF_HEIGHT) + jitter, 1.0, 1.0)
			var walk := sin(t * 14.0) if moving else 0.0
			var arm := Vector2(facing * 32.0, 10.0 - walk * 6.0)
			if _move == "bones":
				arm = Vector2(facing * 20.0, -52.0) if fmod(_state_time, 0.32) < 0.16 else Vector2(facing * 38.0, -20.0)
			BoneKing.draw_bone_king(_body, facing, t, walk, arm, Vector2(facing * 3.0, -26.0), false, false, 1 + stage(),
				Config.COLOR_ACCENT)
		"lich":
			_place(Vector2(0, -lift - 24.0) + jitter, 1.0, 1.0)
			Lich.draw_lich(_body, facing, t, clampi(stage() / 2 + 1, 1, 3), false, false, _move in ["bolts", "rain"])
		"clown":
			_place(Vector2(0, -lift - 44.0) + jitter, 1.0, 1.0)
			Alethea.draw_alethea(_body, facing, t, 0.35 * mood(), false, 2 if _move == "unicycle" else 1)
		"scarecrow":
			_place(Vector2(0, -lift - 44.0) + jitter, 1.0, 1.0)
			Jett.draw_jett(_body, facing, t, 0.35 * mood(), false, 3 if _move == "sickle" else 1, true)
		"unicorn":
			_place(Vector2(0, -lift) + jitter, 1.0, 1.0)
			Alexandra.draw_unicorn(_body, Vector2(0, -Alexandra.FEET), 1.0, facing, t, 3.0 if moving else 0.0,
				1 if mood() > 0 else 0, 1.0 if _move == "stars" else 0.3, Alexandra.RAINBOW, Alexandra.COAT, 0.0,
				_lift > 4.0)
		"zombie":
			_place(Vector2(0, -lift - Ben.HALF_HEIGHT) + jitter, 1.0, 1.0)
			Ben.draw_ben(_body, facing, 0.0, 3 if _move == "heads" else (2 if _hop > 0.0 else 1), true, mood() > 0, t)
		"spider":
			_place(Vector2(0, -lift) + jitter, 0.55, 1.0)
			KingGoliath.draw_goliath(_body, facing, 0.0, t, 0.0, 1 if _move == "beam" else 0, 0.5 * mood(),
				1.0 if _move == "web" else 0.0, Color("e8f0ff"))
		"demon":
			_place(Vector2(0, -lift - 50.0) + jitter, 0.55, 1.0)
			William.draw_william(_body, t, [William.YELLOW, William.RED, Color.WHITE][mood()], 0.0,
				1.0 if _move == "pull" else 0.0)
			William.draw_hand(_body, Vector2(-100, 40), PI * 0.5 - 0.35, "fist" if _move == "orbs" else "hand", t)
			William.draw_hand(_body, Vector2(100, 40), PI * 0.5 + 0.35, "fist" if _move == "orbs" else "hand", t)
		"reaper":
			_place(Vector2(0, -lift - 46.0) + jitter, 1.0, facing)
			Reaper.draw_reaper(_body, Vector2.ZERO, 0.4, 0.6 if _move == "hands" else 0.0, t)


func _place(at: Vector2, sc: float, flip: float) -> void:
	_body.position = at
	_body.scale = Vector2(sc * flip, sc)


## On top: his cursor crown over whatever he looks like, glitch bars, the
## dizzy ERROR stars and what he says.
func _draw_over() -> void:
	var lift := _lift + _hop
	var crashed := state in [State.CRASH, State.DEAD]
	var top := -lift - (112.0 if form == "god" or crashed or not FORMS.has(form) else float(FORMS[form]["box"].y) + 6.0)
	if crashed:
		top = -64.0
	var col: Color = MOOD_COLORS[mood()]
	if form != "god" and FORMS.has(form) and not crashed:
		# a little gold cursor crown floating over the copy: it's still him!
		draw_cursor_crown(_over, Vector2(0, top - 10.0 + sin(_t * 4.0) * 3.0), 0.8)
	# glitch bars
	var bars := 0
	if state == State.MORPH:
		bars = 6
	elif mood() == 2:
		bars = 2
	elif mood() == 1 and int(_t * 3.0) % 4 == 0:
		bars = 1
	for i in bars:
		var y := top + fmod(_t * 230.0 + i * 37.0, -top + 10.0)
		var w := 30.0 + fmod(i * 23.0 + _t * 50.0, 40.0)
		var x := -w * 0.5 + sin(_t * 31.0 + i) * 18.0
		_over.draw_rect(Rect2(x, y, w, 3), Color(CYAN if i % 2 == 0 else PINK, 0.55 * _alpha))
	if state == State.CRASH:
		for i in 3:
			var a := _t * 4.0 + i * TAU / 3.0
			var sp := Vector2(cos(a) * 22.0, -82.0 + sin(a) * 5.0)
			_over.draw_rect(Rect2(sp - Vector2(3, 3), Vector2(6, 6)), GOLD if i != 1 else PINK)
		var bob := sin(_t * 6.0) * 4.0
		_over.draw_colored_polygon(PackedVector2Array([Vector2(-8, -106 + bob), Vector2(8, -106 + bob),
			Vector2(0, -94 + bob)]), GOLD)
	if state == State.DEAD:
		# breaking up into pixels
		var k := _state_time / 2.0
		for i in 24:
			var a := i * 2.4
			var d := k * (40.0 + (i % 5) * 26.0)
			var sp := Vector2(cos(a) * d, -50.0 + sin(a) * d * 0.7 - k * 30.0)
			_over.draw_rect(Rect2(sp, Vector2(6, 6)), Color(CYAN if i % 3 else PINK, 1.0 - k))
	if _flash > 0.0:
		_over.draw_rect(Rect2(-60, top - 10.0, 120, -top + 14.0), Color(1, 1, 1, 0.4 * _flash))
	# what he says
	if _speech_t > 0.0 and _speech != "":
		var size := 18
		var w := FONT.get_string_size(_speech, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
		var at := Vector2(-w * 0.5, top - 30.0)
		_over.draw_string_outline(FONT, at, _speech, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 6, Color(0.02, 0.03, 0.1))
		_over.draw_string(FONT, at, _speech, HORIZONTAL_ALIGNMENT_LEFT, -1, size, col.lerp(Color.WHITE, 0.3))


## A crown of three gold cursor arrows, its bottom middle at `c`.
static func draw_cursor_crown(ci: CanvasItem, c: Vector2, sc: float = 1.0) -> void:
	ci.draw_rect(Rect2(c + Vector2(-16, -5) * sc, Vector2(32, 6) * sc), GOLD.darkened(0.25))
	for i in 3:
		var x := (i - 1) * 11.0
		var tip := c + Vector2(x, -22.0 + (4.0 if i != 1 else 0.0)) * sc
		var pts := PackedVector2Array([tip, tip + Vector2(-6, 13) * sc, tip + Vector2(-2, 12) * sc,
			tip + Vector2(-2, 17) * sc, tip + Vector2(2, 17) * sc, tip + Vector2(2, 12) * sc, tip + Vector2(6, 13) * sc])
		ci.draw_colored_polygon(pts, GOLD)
		ci.draw_polyline(PackedVector2Array([pts[0], pts[1], pts[2], pts[3], pts[4], pts[5], pts[6], pts[0]]),
			GOLD.darkened(0.45), 1.5)
	ci.draw_rect(Rect2(c + Vector2(-3, -4) * sc, Vector2(6, 3) * sc), PINK)


## The Edit God himself, standing (floating) with the bottom of his robe at
## (0, 0): a royal-blue robe with a glowing grid, a computer screen for a face
## (its colour shows his mood: 0 cyan, 1 orange, 2 pink-red), a crown of
## cursor arrows and a giant pencil. `pose`: 0 floating, 1 crashed on the
## floor (ERROR on the screen), 2 pointing his pencil (DELETE). Also used
## for the editor and the website picture.
static func draw_edit_god(ci: CanvasItem, t: float, mood_n: int, pose: int = 0, f: float = 1.0) -> void:
	var robe := Color("2b2f8c")
	var robe_dark := Color("1a1c5a")
	var trim := CYAN
	var scr: Color = MOOD_COLORS[clampi(mood_n, 0, 2)]
	var crashed := pose == 1
	var sink := 30.0 if crashed else 0.0
	var tilt := 0.0
	# aura
	ci.draw_circle(Vector2(0, -60 + sink), 64.0, Color(scr, 0.06 + 0.03 * sin(t * 3.0)))
	# robe: wide at the bottom, dissolving into pixels
	var sway := sin(t * 2.0) * 3.0
	var robe_pts := PackedVector2Array([Vector2(-18, -74 + sink), Vector2(18, -74 + sink),
		Vector2(34 + sway, -6), Vector2(-34 + sway, -6)])
	if crashed:
		robe_pts = PackedVector2Array([Vector2(-20, -44), Vector2(20, -44), Vector2(42, -2), Vector2(-42, -2)])
	ci.draw_colored_polygon(robe_pts, robe)
	ci.draw_colored_polygon(PackedVector2Array([robe_pts[0], robe_pts[1], (robe_pts[1] + robe_pts[2]) * 0.5,
		(robe_pts[0] + robe_pts[3]) * 0.5]), robe.lightened(0.08))
	# the grid on the robe
	for i in 5:
		var k := (i + 1) / 6.0
		var a := robe_pts[0].lerp(robe_pts[1], k)
		var b := robe_pts[3].lerp(robe_pts[2], k)
		ci.draw_line(a, b, Color(trim, 0.25), 1.0)
	for j in 3:
		var k := (j + 1) / 4.0
		ci.draw_line(robe_pts[0].lerp(robe_pts[3], k), robe_pts[1].lerp(robe_pts[2], k), Color(trim, 0.25), 1.0)
	ci.draw_line(robe_pts[0], robe_pts[3], trim, 2.0)
	ci.draw_line(robe_pts[1], robe_pts[2], trim, 2.0)
	# the pixel hem
	for i in 9:
		var x := robe_pts[3].x + (robe_pts[2].x - robe_pts[3].x) * (i + 0.5) / 9.0
		var drop := fmod(t * 20.0 + i * 7.0, 10.0) if not crashed else 0.0
		ci.draw_rect(Rect2(x - 3, -6 + drop * 0.6, 6, 6), Color(robe_dark if i % 2 else trim, 1.0 - drop / 12.0))
	# shoulders and a collar
	var sh := Vector2(0, -74 + sink)
	ci.draw_rect(Rect2(sh + Vector2(-26, -4), Vector2(52, 10)), robe_dark)
	ci.draw_rect(Rect2(sh + Vector2(-26, -4), Vector2(52, 3)), GOLD)
	# the pencil arm (front) and the cursor hand (back)
	var hand_f := sh + Vector2(f * 34.0, 22.0)
	var pencil_ang := -1.1 if pose == 0 else (0.15 if pose == 2 else 0.9)
	if crashed:
		hand_f = Vector2(f * 40.0, -10)
	ci.draw_line(sh + Vector2(f * 22.0, 2), hand_f, robe, 9.0)
	var pd := Vector2.from_angle(pencil_ang) * Vector2(f, 1.0)
	var pa := hand_f - pd * 18.0
	var pb := hand_f + pd * 40.0
	ci.draw_line(pa, pb, Color("ffcc3d"), 8.0)
	ci.draw_line(pa, pa - pd * 8.0, Color("c0c0c8"), 8.0)
	ci.draw_line(pa - pd * 8.0, pa - pd * 16.0, PINK, 8.0)
	var side := Vector2(-pd.y, pd.x) * 4.0
	ci.draw_colored_polygon(PackedVector2Array([pb + side, pb - side, pb + pd * 12.0]), Color("f2d7a8"))
	ci.draw_colored_polygon(PackedVector2Array([pb + pd * 7.0 + side * 0.45, pb + pd * 7.0 - side * 0.45,
		pb + pd * 12.0]), Color("22223a"))
	ci.draw_circle(hand_f, 6.0, Color("c8d4ff"))
	var hand_b := sh + Vector2(-f * 32.0, 18.0 + sin(t * 3.0) * 4.0)
	if crashed:
		hand_b = Vector2(-f * 38.0, -8)
	ci.draw_line(sh + Vector2(-f * 22.0, 2), hand_b, robe, 9.0)
	ci.draw_circle(hand_b, 6.0, Color("c8d4ff"))
	# a little glowing cursor over his back hand
	var cur := hand_b + Vector2(-f * 4.0, -24.0)
	ci.draw_colored_polygon(PackedVector2Array([cur, cur + Vector2(0, 16), cur + Vector2(4, 12), cur + Vector2(7, 18),
		cur + Vector2(9, 17), cur + Vector2(6, 11), cur + Vector2(11, 11)]), Color(1, 1, 1, 0.9))
	# the screen head
	var head := sh + Vector2(0, -24)
	if crashed:
		head = Vector2(f * 10.0, -60)
		tilt = 0.3 * f
	var hx := Transform2D(tilt, head)
	var corners := [Vector2(-24, -18), Vector2(24, -18), Vector2(24, 18), Vector2(-24, 18)]
	var bez := PackedVector2Array()
	for cp in corners:
		bez.append(hx * cp)
	ci.draw_colored_polygon(bez, Color("15162a"))
	var inner := PackedVector2Array()
	for cp in corners:
		inner.append(hx * (cp * Vector2(0.82, 0.74)))
	var screen := scr.darkened(0.7)
	ci.draw_colored_polygon(inner, screen)
	ci.draw_polyline(PackedVector2Array([bez[0], bez[1], bez[2], bez[3], bez[0]]), Color(scr, 0.8), 2.0)
	# scanlines
	for i in 4:
		var y := -10.0 + i * 6.0
		ci.draw_line(hx * Vector2(-19, y), hx * Vector2(19, y), Color(scr, 0.12), 1.0)
	if crashed:
		# X X eyes and ERROR
		for ex in [-9.0, 9.0]:
			ci.draw_line(hx * Vector2(ex - 4, -8), hx * Vector2(ex + 4, 0), Color("ff4040"), 2.5)
			ci.draw_line(hx * Vector2(ex + 4, -8), hx * Vector2(ex - 4, 0), Color("ff4040"), 2.5)
		ci.draw_string(FONT, hx * Vector2(-17, 11), "ERROR", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color("ff4040"))
	else:
		# pixel eyes (angry: slanted brows; insane: static)
		var blink := 1.0 if fmod(t, 3.3) > 0.12 else 0.2
		for ex in [-9.0, 9.0]:
			var e := hx * Vector2(ex + f * 2.0, -3)
			ci.draw_rect(Rect2(e - Vector2(3, 4 * blink), Vector2(6, 8 * blink)), scr.lightened(0.5))
		if mood_n >= 1:
			ci.draw_line(hx * Vector2(-14, -11), hx * Vector2(-4, -7), scr.lightened(0.5), 2.5)
			ci.draw_line(hx * Vector2(14, -11), hx * Vector2(4, -7), scr.lightened(0.5), 2.5)
		# mouth
		var mw := 10.0 if mood_n == 0 else 14.0
		ci.draw_rect(Rect2(hx * Vector2(-mw * 0.5, 7), Vector2(mw, 2.5)), scr.lightened(0.4))
		if mood_n == 2:
			for i in 10:
				var sp := Vector2(fposmod(sin(t * 37.0 + i * 3.1) * 19.0, 38.0) - 19.0,
					fposmod(cos(t * 29.0 + i * 1.7) * 13.0, 26.0) - 13.0)
				ci.draw_rect(Rect2(hx * sp, Vector2(2, 2)), Color(1, 1, 1, 0.5))
	# the crown on top of the screen
	draw_cursor_crown(ci, hx * Vector2(0, -18), 1.0)
