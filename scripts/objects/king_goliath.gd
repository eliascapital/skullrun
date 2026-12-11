extends Node2D
## KING GOLIATH OF THE NEST: the giant spider at the bottom of the nest (`j`
## in a level). Put him on the floor of an arena with a wall at each end, at
## least 30 tiles wide, with the ceiling about 11-12 tiles up (he climbs up
## there to lay eggs). The name is in BOSS_NAME / BOSS_TITLE only, so it's easy
## to change.
##
## He hangs from the ceiling until the skull comes in, then drops down. He has
## two modes:
##  - NORMAL (green eyes): WEB LAUNCH (a ball of silk that sticks the skull in
##    a web: slow, low jumps, no dash) always followed straight away by POISON
##    SPIT (a blob that kills; when it misses it splits into 2 globules, and
##    those into 2 droplets each).
##  - NEST MODE (red eyes, from NEST_AT hit points): EGG LAY (he runs along the
##    ceiling for 4 s dropping eggs that hatch black widows after 2 s unless
##    they're jumped on), HYPERBEAM (a red beam that swaps LEFT and RIGHT for
##    5 s, and KOs a skull that's stuck in a web), SILK CAGE (a box of silk
##    strings round the skull: flashes first, then touching it kills) and
##    PINCER SMASH (he lunges and smashes his fangs into the ground: two
##    fireballs run along the floor both ways, and his fangs are stuck for
##    2 s). He still webs and spits too.
## After every 3 attacks he's out of silk and has to REFILL: he crouches down,
## and that's the only time jumping on him hurts him (anywhere on top counts).
## 5 hits. If you die, he climbs back up to his ceiling at full health.

signal defeated

const GoliathWeb = preload("res://scripts/objects/goliath_web.gd")
const PoisonBlob = preload("res://scripts/objects/poison_blob.gd")
const SilkCage = preload("res://scripts/objects/silk_cage.gd")
const HyperBeam = preload("res://scripts/objects/hyper_beam.gd")
const SpiderEgg = preload("res://scripts/objects/spider_egg.gd")
const Fireball = preload("res://scripts/objects/fireball.gd")
const WebPatch = preload("res://scripts/objects/web_patch.gd")
const FONT = preload("res://assets/fonts/rubik_medium.tres")

## Still a prototype name: change it here (the boss bar, banners and lines use these).
const BOSS_NAME := "KING GOLIATH"
const BOSS_TITLE := "KING GOLIATH OF THE NEST"
const MAX_HP := 5
const NEST_AT := 3  # hit points left when he goes into NEST MODE
const CRAWL_SPEED := 160.0
const KEEP_AWAY := 8.0 * 32.0  # where he likes to stand, from the skull
const LUNGE_SPEED := 430.0
const STUCK := 2.0  # fangs stuck in the ground after a pincer smash
const SCUTTLE := 4.0  # egg laying, running along the ceiling
const EGG_EVERY := 0.75
const MAX_BROOD := 6  # eggs and widows about at once
const REFILL := 3.5  # the time to jump on him
const REFILL_NEST := 3.0
# Each round is three attacks, then a refill. A web is always followed by a spit.
const ROUNDS_NORMAL := [["web", "spit", "spit"], ["spit", "web", "spit"]]
const ROUNDS_NEST := [["eggs", "beam", "pincer"], ["cage", "beam", "spit"], ["web", "spit", "beam"]]
const GREEN_EYES := Color("5bff6a")
const RED_EYES := Color("ff2a3a")

enum State { WAIT, DROP_IN, INTRO, CRAWL, WEB, SPIT, PINCER_REAR, PINCER_LUNGE, PINCER_STUCK, PINCER_PULL,
	CLIMB, SCUTTLE, DROP, CAGE, BEAM, REFILL, HURT, NEST, DEAD }

var level: Node2D
var hp := MAX_HP
var state := State.WAIT
var facing := -1.0
var nest_mode := false
var _red := 0.0  # 0 = green eyes, 1 = red
var _state_time := 0.0
var _t := 0.0
var _home := Vector2.ZERO
var _floor_y := 0.0
var _ceil_y := 0.0
var _arena_left := 0.0
var _arena_right := 0.0
var _on_ceiling := true
var _flip := -1.0  # 1 = standing on the floor, -1 = hanging from the ceiling (drawn upside down)
var _queue: Array = []
var _round := 0
var _did := false  # the current attack has fired
var _target_x := 0.0
var _egg_t := 0.0
var _beam: Node2D
var _grace := 0.0  # just landed: touching him pushes the skull away instead of hurting it
var _speech := ""
var _speech_t := 0.0
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	z_index = 1
	_floor_y = position.y
	_home = position
	var row_y := _floor_y - 16.0
	_arena_left = position.x
	while _arena_left > 0.0 and not level.is_solid_at(Vector2(_arena_left - 32.0, row_y)):
		_arena_left -= 32.0
	_arena_right = position.x
	while _arena_right < level.width * 32.0 and not level.is_solid_at(Vector2(_arena_right + 32.0, row_y)):
		_arena_right += 32.0
	_arena_left -= 16.0
	_arena_right += 16.0
	var y := _floor_y - 48.0
	while y > 0.0 and not level.is_solid_at(Vector2(position.x, y)):
		y -= 32.0
	_ceil_y = floorf(y / 32.0) * 32.0 + 32.0 if y > 0.0 else _floor_y - 12.0 * 32.0
	_home = Vector2(position.x, _ceil_y)
	position = _home
	_rng.seed = 70


func _player() -> Node2D:
	return level.player if level else null


func _m() -> float:
	return 1.15 if nest_mode else 1.0


## A point on his body (drawn standing on the floor, y up is negative) in the world.
func _gp(local: Vector2) -> Vector2:
	return position + Vector2(local.x, local.y * _flip)


func _crouch() -> float:
	if state == State.REFILL:
		return minf(1.0, _state_time / 0.3) * 30.0
	return 0.0


## Where the hyperbeam comes from.
func eye_point() -> Vector2:
	return _gp(Vector2(facing * 54.0, -66.0 + _crouch()))


func _mouth() -> Vector2:
	return _gp(Vector2(facing * 58.0, -48.0))


# ---------------------------------------------------------------------
#  Brain
# ---------------------------------------------------------------------
func _physics_process(delta: float) -> void:
	_t += delta
	_state_time += delta
	_speech_t -= delta
	_grace -= delta
	queue_redraw()
	var p := _player()
	if p == null:
		return
	var m := _m()
	match state:
		State.WAIT:
			var px := p.global_position.x
			if not p.dead and not p.frozen and px > _arena_left + 64.0 and px < _arena_right - 64.0 \
					and absf(p.global_position.y - _floor_y) < 6 * 32:
				_set_state(State.DROP_IN)
				Sfx.play("skitter", 0.6)
				level.hud.show_boss_bar(BOSS_NAME, MAX_HP)
		State.DROP_IN:
			if _drop(0.7):
				_grace = 0.5
				level.shake(14.0, 0.6)
				Sfx.play("slam", 0.6)
				Sfx.play("roar", 0.8)
				_face_player()
				_set_state(State.INTRO)
				level.hud.show_banner("%s:\nWho dares to come into MY nest?" % BOSS_TITLE, 2.6, 22)
		State.INTRO:
			if _state_time > 2.4:
				_next()
		State.CRAWL:
			_face_player()
			var dx := _target_x - position.x
			position.x += clampf(dx, -CRAWL_SPEED * m * delta, CRAWL_SPEED * m * delta)
			if absf(dx) < 4.0 or _state_time > 1.3:
				_next()
		State.WEB:
			if _state_time < 0.15:
				_face_player()
			if not _did and _state_time > 0.55 / m:
				_did = true
				_shoot_web(p)
			if _state_time > 0.8 / m:
				_next()
		State.SPIT:
			if _state_time < 0.15:
				_face_player()
			if not _did and _state_time > 0.5 / m:
				_did = true
				_spit(p)
			if _state_time > 0.95 / m:
				_next()
		State.PINCER_REAR:
			if _state_time < 0.1:
				_face_player()
			if _state_time > 0.6 / m:
				_set_state(State.PINCER_LUNGE)
				Sfx.play("dash", 0.5)
		State.PINCER_LUNGE:
			var tip := position.x + facing * 62.0
			var go := (p.global_position.x - tip) * facing > 0.0
			var nx := clampf(position.x + facing * LUNGE_SPEED * delta, _arena_left + 110.0, _arena_right - 110.0)
			if go and _state_time < 0.55 and not is_equal_approx(nx, position.x):
				position.x = nx
			else:
				_smash()
		State.PINCER_STUCK:
			if _state_time > STUCK:
				_set_state(State.PINCER_PULL)
				Sfx.play("crumble", 0.8)
		State.PINCER_PULL:
			if _state_time > 0.35:
				_next()
		State.CLIMB:
			var k := clampf(_state_time / 0.8, 0.0, 1.0)
			position.y = lerpf(_floor_y, _ceil_y, ease(k, 0.6))
			_flip = cos(k * PI)
			if k >= 1.0:
				_on_ceiling = true
				_flip = -1.0
				_set_state(State.SCUTTLE)
				_pick_scuttle_target()
				_egg_t = 0.3
		State.SCUTTLE:
			var dx := _target_x - position.x
			if absf(dx) < 6.0:
				_pick_scuttle_target()
				dx = _target_x - position.x
			facing = signf(dx)
			position.x += clampf(dx, -210.0 * delta, 210.0 * delta)
			_egg_t -= delta
			if _egg_t <= 0.0:
				_egg_t = EGG_EVERY
				_lay_egg()
			if _state_time > SCUTTLE:
				_face_player()
				_next()
		State.DROP:
			if _drop(0.55):
				_grace = 0.5
				level.shake(10.0, 0.4)
				Sfx.play("slam", 0.7)
				_face_player()
				_next()
		State.CAGE:
			if _state_time < 0.1:
				_face_player()
			if not _did and _state_time > 0.3:
				_did = true
				_cast_cage(p)
			if _state_time > 0.6:
				_next()
		State.BEAM:
			if not _did:
				_did = true
				_face_player()
				_beam = HyperBeam.new()
				_beam.boss = self
				_beam.player = p
				_beam.is_solid = level.is_solid_at
				get_parent().add_child(_beam)
			else:
				_face_player_slowly()
			if _beam == null or not is_instance_valid(_beam):
				_beam = null
				if _state_time > 0.3:
					_next()
		State.REFILL:
			if _state_time > (REFILL_NEST if nest_mode else REFILL):
				_say("SILK FULL!\nHERE I COME!", 1.0)
				Sfx.play("roar", 1.3)
				_round += 1
				_next()
		State.HURT:
			if _state_time > 1.0:
				if hp == NEST_AT and not nest_mode:
					_go_nest()
				else:
					_next()
		State.NEST:
			_red = clampf(_state_time / 1.2, 0.0, 1.0)
			if int(_state_time * 10.0) % 3 == 0:
				level.shake(5.0, 0.1)
			if _state_time > 2.2:
				_red = 1.0
				_next()
		State.DEAD:
			if _state_time > 2.0:
				defeated.emit()
				queue_free()
				return
	_check_player(p)


## Falls from the ceiling to the floor in `time` seconds, flipping over on the
## way. Returns true when it lands.
func _drop(time: float) -> bool:
	var k := clampf(_state_time / time, 0.0, 1.0)
	position.y = lerpf(_ceil_y, _floor_y, k * k)
	_flip = -cos(minf(k * 1.6, 1.0) * PI)
	if k >= 1.0:
		_on_ceiling = false
		_flip = 1.0
		return true
	return false


func _set_state(s: State) -> void:
	state = s
	_state_time = 0.0
	_did = false


## The next step of the round. A round is three attacks (with a crawl before
## each one, except a spit straight after a web), then a refill.
func _next() -> void:
	if _queue.is_empty():
		var rounds: Array = ROUNDS_NEST if nest_mode else ROUNDS_NORMAL
		var attacks: Array = rounds[_round % rounds.size()]
		var prev := ""
		for a in attacks:
			if not (a == "spit" and prev == "web"):
				_queue.append("crawl")
			_queue.append(a)
			prev = a
		_queue.append("refill")
	var step: String = _queue.pop_front()
	if _on_ceiling and step in ["crawl", "pincer", "refill"]:
		if step != "crawl":
			_queue.push_front(step)
		_set_state(State.DROP)
		Sfx.play("skitter", 0.8)
		return
	var p := _player()
	match step:
		"crawl":
			var side := signf(position.x - p.global_position.x + 0.01)
			var tx := clampf(p.global_position.x + side * KEEP_AWAY, _arena_left + 110.0, _arena_right - 110.0)
			if absf(tx - p.global_position.x) < 5.0 * 32.0 or signf(tx - p.global_position.x) != side:
				tx = position.x  # no room on his side: stay put
			_target_x = tx
			_set_state(State.CRAWL)
		"web":
			_set_state(State.WEB)
		"spit":
			_set_state(State.SPIT)
			Sfx.play("glug", 0.7)
		"pincer":
			_set_state(State.PINCER_REAR)
			Sfx.play("roar", 1.4)
		"eggs":
			_set_state(State.CLIMB)
			_say("MY CHILDREN!\nWAKE UP!", 1.6)
			Sfx.play("thwip", 0.5)
		"cage":
			_set_state(State.CAGE)
			_say("STAY STILL,\nLITTLE SKULL!", 1.4)
		"beam":
			_set_state(State.BEAM)
		"refill":
			_set_state(State.REFILL)
			_say("*HUFF* *PUFF*\nOUT OF SILK!", 1.8)
			Sfx.play("glug", 0.6)


func _go_nest() -> void:
	nest_mode = true
	_queue.clear()
	_round = 0
	_set_state(State.NEST)
	Sfx.play("roar", 0.7)
	Sfx.play("skitter", 0.7)
	level.shake(8.0, 1.0)
	level.hud.show_banner("NEST MODE!\nHis eyes are red now: eggs, cages and a brain beam!", 3.0, 24)
	_say("ENOUGH!\nWELCOME TO MY NEST!", 2.0)


func _face_player() -> void:
	var p := _player()
	if p:
		var d := p.global_position.x - position.x
		if absf(d) > 6.0:
			facing = signf(d)


## While the beam aims he only turns round if the skull is well behind him.
func _face_player_slowly() -> void:
	var p := _player()
	if p and _beam and is_instance_valid(_beam) and not _beam.is_firing():
		var d := p.global_position.x - position.x
		if d * facing < -60.0:
			facing = -facing


func _say(text: String, time: float = 1.4) -> void:
	_speech = text
	_speech_t = time


func _pick_scuttle_target() -> void:
	var left := _arena_left + 120.0
	var right := _arena_right - 120.0
	_target_x = left if absf(position.x - left) > absf(position.x - right) else right


# ---------------------------------------------------------------------
#  Attacks
# ---------------------------------------------------------------------
func _shoot_web(p: Node2D) -> void:
	var w := GoliathWeb.new()
	w.position = _mouth()
	w.is_solid = level.is_solid_at
	w.velocity = (p.global_position - w.position).normalized() * GoliathWeb.SPEED
	get_parent().add_child(w)
	Sfx.play("thwip", 1.0)


func _spit(p: Node2D) -> void:
	var b := PoisonBlob.new()
	b.position = _mouth()
	b.is_solid = level.is_solid_at
	var d := p.global_position - b.position
	var tf := clampf(absf(d.x) / 400.0, 0.55, 1.0)
	b.velocity = Vector2(d.x / tf, (d.y - 0.5 * PoisonBlob.GRAVITY * tf * tf) / tf)
	get_parent().add_child(b)
	Sfx.play("spit", 0.8)


func _smash() -> void:
	_set_state(State.PINCER_STUCK)
	level.shake(14.0, 0.5)
	Sfx.play("slam", 0.5)
	Sfx.play("boom", 1.2)
	var at := Vector2(position.x + facing * 64.0, _floor_y - 14.0)
	for d in [-1.0, 1.0]:
		var fb := Fireball.new()
		fb.dir = d
		fb.speed = 240.0
		fb.color = Color("ff8c2a")
		fb.is_solid = level.is_solid_at
		fb.position = at + Vector2(d * 12.0, 0)
		fb.add_to_group("boss_projectile")
		get_parent().add_child(fb)


func _brood() -> int:
	var n := 0
	for o in get_tree().get_nodes_in_group("boss_projectile"):
		if (o.is_in_group("egg") or o.is_in_group("widow")) and not o.is_queued_for_deletion():
			n += 1
	return n


func _lay_egg() -> void:
	if _brood() >= MAX_BROOD:
		return
	var e := SpiderEgg.new()
	e.laid = true
	e.position = _gp(Vector2(-facing * 40.0, -40.0))
	e.is_solid = level.is_solid_at
	e.level = level
	e.player = _player()
	e.add_to_group("boss_projectile")
	get_parent().add_child(e)
	Sfx.play("glug", 1.6)


func _cast_cage(p: Node2D) -> void:
	var c := SilkCage.new()
	c.player = p
	c.floor_y = _floor_y
	c.min_x = _arena_left
	c.max_x = _arena_right
	get_parent().add_child(c)
	Sfx.play("thwip", 0.7)


# ---------------------------------------------------------------------
#  Touching him
# ---------------------------------------------------------------------
## The parts of his body: [centre in the world, radius].
func _parts() -> Array:
	var cr := _crouch()
	return [[_gp(Vector2(-facing * 38.0, -74.0 + cr)), 44.0], [_gp(Vector2(facing * 30.0, -58.0 + cr)), 30.0],
		[_gp(Vector2(facing * 52.0, -60.0 + cr)), 18.0]]


## Where his fangs point now (in his own drawing space).
func _fang_tip() -> Vector2:
	match state:
		State.PINCER_REAR:
			return Vector2(facing * 64.0, -84.0)
		State.PINCER_LUNGE:
			return Vector2(facing * 70.0, -34.0)
		State.PINCER_STUCK:
			return Vector2(facing * 64.0, 2.0)
		State.PINCER_PULL:
			return Vector2(facing * 62.0, -12.0)
	return Vector2(facing * 56.0, -24.0 + _crouch())


func _check_player(p: Node2D) -> void:
	if p.dead or state in [State.WAIT, State.DROP_IN, State.DROP, State.INTRO, State.HURT, State.NEST, State.DEAD]:
		return
	var pos := p.global_position
	# the fangs (teeth kill!)
	if state in [State.PINCER_REAR, State.PINCER_LUNGE, State.PINCER_STUCK, State.PINCER_PULL]:
		var a := _gp(Vector2(facing * 50.0, -46.0))
		var b := _gp(_fang_tip())
		var ab := b - a
		var k := clampf((pos - a).dot(ab) / ab.length_squared(), 0.0, 1.0)
		if pos.distance_to(a + ab * k) < 14.0:
			p.hurt()
			return
	var touching := false
	var top := INF
	for part in _parts():
		var c: Vector2 = part[0]
		var r: float = part[1]
		if pos.distance_to(c) < r + 11.0:
			touching = true
		top = minf(top, c.y - r * 0.35)
	if not touching:
		return
	if _grace > 0.0:
		# he just dropped down next to (or onto) the skull: it gets pushed out of the way
		p.knockback(signf(pos.x - position.x + 0.01) * 420.0)
		return
	if not _on_ceiling and _flip > 0.9 and p.is_falling_onto(top):
		if state == State.REFILL:
			_take_hit(p)
		else:
			# not now: he shrugs the skull off
			p.bounce()
			p.knockback(signf(pos.x - position.x + 0.01) * 340.0)
			Sfx.play("bounce", 0.8)
	elif state != State.REFILL:
		p.hurt()


## Skull Rain (a team skin's ability) beats a boss in one touch.
func smite(p: Node2D) -> void:
	if hp > 0:
		hp = 1
		_take_hit(p)


func _take_hit(p: Node2D) -> void:
	hp -= 1
	p.bounce()
	p.knockback(signf(p.global_position.x - position.x + 0.01) * 340.0)
	p.webbed = 0.0
	p.confused = 0.0
	level.hud.set_boss_hp(hp)
	level.shake(10.0, 0.35)
	_queue.clear()
	_round += 1  # the next round is a different one
	_clear_projectiles()
	if hp <= 0:
		Sfx.play("win", 0.7)
		_set_state(State.DEAD)
		level.hud.hide_boss_bar()
		_say("MY... NEST...", 2.0)
	else:
		Sfx.play("boss_hit")
		Sfx.play("skitter", 1.4)
		_set_state(State.HURT)
		_say(["OWW! MY CROWN!", "NOT THE HEAD!", "YOU LITTLE...!", "STOP THAT!"][hp % 4], 1.0)


## Webs, spit, eggs, widows, cages and beams all go away.
func _clear_projectiles() -> void:
	for proj in get_tree().get_nodes_in_group("boss_projectile"):
		proj.queue_free()
	_beam = null


## Back up to his ceiling at full health (the level calls this when the player respawns).
func reset() -> void:
	if state == State.DEAD:
		return
	hp = MAX_HP
	nest_mode = false
	_red = 0.0
	position = _home
	reset_physics_interpolation()
	_on_ceiling = true
	_flip = -1.0
	facing = -1.0
	_queue.clear()
	_round = 0
	_clear_projectiles()
	_speech_t = 0.0
	_set_state(State.WAIT)
	if level.hud:
		level.hud.hide_boss_bar()


func defeat_text() -> String:
	return "%s IS DEFEATED!\nThe nest is yours. The way out is open." % BOSS_NAME


# ---------------------------------------------------------------------
#  Drawing
# ---------------------------------------------------------------------
func _draw() -> void:
	if nest_mode:
		_draw_nest_webs()
	if state == State.DEAD:
		var k := clampf(_state_time / 1.8, 0.0, 1.0)
		modulate.a = 1.0 - k * k
	elif state == State.HURT:
		modulate = Color(1, 0.5, 0.5) if int(_t * 16.0) % 2 == 0 else Color.WHITE
	else:
		modulate = Color.WHITE
	if state == State.CLIMB:
		draw_line(Vector2(0, 0), Vector2(0, (_ceil_y - position.y)), Color(1, 1, 1, 0.5), 2.0)
	if state in [State.DROP, State.DROP_IN] or (_on_ceiling and state == State.SCUTTLE):
		# his shadow on the floor
		var fy := _floor_y - position.y
		draw_colored_polygon(_shadow(fy), Color(0, 0, 0, 0.3))
	var shake := Vector2.ZERO
	if state == State.NEST or state == State.PINCER_STUCK:
		shake = Vector2(sin(_t * 70.0), cos(_t * 63.0)) * (2.5 if state == State.NEST else 1.2)
	var walking := state in [State.CRAWL, State.SCUTTLE, State.PINCER_LUNGE]
	var fangs := 0
	match state:
		State.PINCER_REAR:
			fangs = 1
		State.PINCER_LUNGE:
			fangs = 3
		State.PINCER_STUCK, State.PINCER_PULL:
			fangs = 2
	var glow := 0.0
	var glow_color := GREEN_EYES
	if state == State.SPIT and not _did:
		glow = _state_time / 0.5
		glow_color = Color("8cff3a")
	elif state == State.WEB and not _did:
		glow = _state_time / 0.55
		glow_color = Color.WHITE
	elif state == State.BEAM and _beam and is_instance_valid(_beam):
		glow = 1.0
		glow_color = RED_EYES
	var legs_up := state in [State.CAGE, State.NEST, State.INTRO] or (state == State.WAIT)
	draw_set_transform(shake, 0.0, Vector2(1.0, _flip))
	draw_goliath(self, facing, _t if walking else 0.0, _t, _crouch(), fangs, _red, glow, glow_color, legs_up,
		state == State.REFILL)
	draw_set_transform(Vector2.ZERO)
	if _speech_t > 0.0 and _speech != "":
		var lines := _speech.split("\n")
		var size := 16
		var y := (-150.0 if not _on_ceiling else 150.0 + 20.0) - (lines.size() - 1) * 18.0
		for line in lines:
			var w := FONT.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
			var at := Vector2(-w * 0.5, y)
			draw_string_outline(FONT, at, line, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 6, Color(0.06, 0.03, 0.08))
			draw_string(FONT, at, line, HORIZONTAL_ALIGNMENT_LEFT, -1, size, Color("e8c8ff").lerp(Color("ff9aa4"), _red))
			y += 18.0


static func _shadow(fy: float) -> PackedVector2Array:
	return _ellipse(Vector2(0, fy - 2.0), 110.0, 8.0, 18)


## In NEST MODE big webs fill the top corners of his arena.
func _draw_nest_webs() -> void:
	var a := clampf(_red, 0.0, 1.0)
	for x0 in [_arena_left, _arena_right - 6.0 * 32.0]:
		var box := Rect2(Vector2(x0, _ceil_y) - position, Vector2(6.0 * 32.0, 5.0 * 32.0))
		WebPatch.draw_web(self, box, x0 * 0.01, 0.6 * a)


## King Goliath, drawn standing with his feet at y = 0 (`f` = which way he
## faces). `t` moves his legs (0 = standing still), `t2` is the time for
## everything else. `crouch` lowers his body (refilling), `fangs`: 0 down, 1
## reared up, 2 smashed into the ground, 3 thrust forward. `red` turns his
## eyes from green to red (NEST MODE). `glow` lights up his mouth (a spit or
## web coming). Also used for the editor and the website picture.
static func draw_goliath(ci: CanvasItem, f: float, t: float, t2: float, crouch: float = 0.0, fangs: int = 0,
		red: float = 0.0, glow: float = 0.0, glow_color: Color = Color.WHITE, legs_up: bool = false,
		refilling: bool = false) -> void:
	var body := Color("231530")
	var body_hi := Color("3d2752")
	var rim := Color("8a5cb8")
	var leg := Color("1a0f24")
	var leg_rim := Color("6a4590")
	var cr := crouch
	# legs: four on the far side (darker), four on the near side, then the body over them
	for side in [-1.0, 1.0]:
		for i in 4:
			var a := float(i)
			var root := Vector2(f * (34.0 - a * 9.0), -60.0 + cr + a * 2.0)
			var tip_x: float = [128.0, 80.0, -64.0, -126.0][i]
			var tip := Vector2(f * tip_x + side * 6.0, 0.0)
			if t > 0.0:
				var ph := t * 11.0 + a * PI * 0.5 + (0.0 if side > 0.0 else PI * 0.5)
				tip.x += sin(ph) * 12.0
				tip.y -= maxf(0.0, cos(ph)) * 10.0
			var knee := root.lerp(tip, 0.42) + Vector2(0, -78.0 - (1.0 - absf(a - 1.5) / 1.5) * 18.0 + cr * 0.4)
			if legs_up and i < 2:
				tip = root + Vector2(f * (60.0 + a * 10.0), -70.0 + sin(t2 * 8.0 + a) * 8.0)
				knee = root.lerp(tip, 0.5) + Vector2(f * 16.0, -30.0)
			var c := leg if side > 0.0 else leg.darkened(0.3)
			var rc := leg_rim if side > 0.0 else leg_rim.darkened(0.45)
			var pts := PackedVector2Array([root, knee, tip])
			ci.draw_polyline(pts, rc, 9.0 if side > 0.0 else 8.0)
			ci.draw_polyline(pts, c, 6.0 if side > 0.0 else 5.5)
			ci.draw_circle(knee, 4.5, rc)
			# hairy bits
			for h in 3:
				var q := root.lerp(knee, 0.3 + h * 0.25)
				ci.draw_line(q, q + Vector2(-f * 3.0, -6.0), rc, 1.2)
	_draw_body(ci, f, t2, cr, body, body_hi, rim, red, refilling)
	# the fangs (pincers)
	var base := Vector2(f * 50.0, -46.0 + cr)
	var tip: Vector2 = Vector2(f * 56.0, -24.0 + cr)
	match fangs:
		1:
			tip = Vector2(f * 64.0, -84.0)
		2:
			tip = Vector2(f * 64.0, 2.0)
		3:
			tip = Vector2(f * 70.0, -34.0)
	for s in [-1.0, 1.0]:
		var b := base + Vector2(s * 5.0, 0)
		var tp := tip + Vector2(s * 5.0, 0)
		var mid := b.lerp(tp, 0.5) + Vector2(f * 8.0, 0)
		ci.draw_polyline(PackedVector2Array([b, mid, tp]), Color("5a1a1a"), 9.0)
		ci.draw_polyline(PackedVector2Array([b, mid, tp]), Color("e8dcc8"), 6.0)
		ci.draw_line(mid.lerp(tp, 0.5), tp, Color("b0303a"), 4.0)
	if fangs == 2:
		# cracks and dust where they hit the floor
		for i in 3:
			var d := Vector2(f * 64.0 + (i - 1) * 14.0, 0)
			ci.draw_line(d, d + Vector2((i - 1) * 10.0, -6.0 - i * 3.0), Color(0.6, 0.55, 0.7, 0.6), 2.0)
	# the mouth lights up before a spit or a web
	if glow > 0.0:
		var m := Vector2(f * 58.0, -48.0 + cr)
		ci.draw_circle(m, 6.0 + glow * 8.0, Color(glow_color, 0.25 * glow))
		ci.draw_circle(m, 3.0 + glow * 4.0, Color(glow_color, 0.8 * minf(glow, 1.0)))


static func _ellipse(c: Vector2, rx: float, ry: float, n: int = 26) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in n:
		var a := i * TAU / n
		pts.append(c + Vector2(cos(a) * rx, sin(a) * ry))
	return pts


static func _draw_body(ci: CanvasItem, f: float, t2: float, cr: float, body: Color, body_hi: Color, rim: Color,
		red: float, refilling: bool) -> void:
	# the big round back end (abdomen), breathing in and out while it refills
	var pulse := 1.0 + (0.06 * sin(t2 * 9.0) if refilling else 0.015 * sin(t2 * 2.0))
	var ab := Vector2(-f * 38.0, -74.0 + cr)
	ci.draw_colored_polygon(_ellipse(ab, 54.0 * pulse, 46.0 * pulse), rim)
	ci.draw_colored_polygon(_ellipse(ab, 50.0 * pulse, 42.0 * pulse), body)
	ci.draw_colored_polygon(_ellipse(ab + Vector2(-f * 6.0, -14.0), 26.0, 16.0), body_hi)
	# a red hourglass-skull mark
	var mk := ab + Vector2(-f * 6.0, 2.0)
	var mark := Color("e0243a")
	ci.draw_colored_polygon(PackedVector2Array([mk + Vector2(-12, -16), mk + Vector2(12, -16), mk + Vector2(2, 0),
		mk + Vector2(12, 16), mk + Vector2(-12, 16), mk + Vector2(-2, 0)]), mark)
	ci.draw_circle(mk + Vector2(-4, -9), 2.5, body)
	ci.draw_circle(mk + Vector2(4, -9), 2.5, body)
	# bristles
	for i in 9:
		var a := -2.6 + i * 0.32
		var p := ab + Vector2(cos(a) * 50.0 * -f, sin(a) * 42.0)
		ci.draw_line(p, p + (p - ab).normalized() * 7.0, rim, 1.5)
	# spinnerets at the back, sucking silk back in while it refills
	var sp := ab + Vector2(-f * 52.0, 8.0)
	ci.draw_circle(sp, 6.0, rim)
	if refilling:
		for i in 5:
			var k := fmod(t2 * 1.6 + i * 0.2, 1.0)
			var from := sp + Vector2(-f * (80.0 - k * 80.0), -50.0 + i * 22.0 - (1.0 - k) * 20.0)
			ci.draw_line(from, from.lerp(sp, 0.3), Color(1, 1, 1, 0.7 * (1.0 - k)), 1.5)
	# the front body and head
	var th := Vector2(f * 30.0, -58.0 + cr)
	ci.draw_circle(th, 32.0, rim)
	ci.draw_circle(th, 29.0, body)
	ci.draw_circle(th + Vector2(-f * 6.0, -10.0), 12.0, body_hi)
	var hd := Vector2(f * 52.0, -60.0 + cr)
	ci.draw_circle(hd, 20.0, rim)
	ci.draw_circle(hd, 17.5, body)
	# eyes: two big ones and four small ones, green, or red in NEST MODE
	var eye := GREEN_EYES.lerp(RED_EYES, clampf(red, 0.0, 1.0))
	var e1 := hd + Vector2(f * 6.0, -6.0)
	var e2 := hd + Vector2(f * 13.0, -3.0)
	for e in [e1, e2]:
		ci.draw_circle(e, 8.0, Color(eye, 0.22))
		ci.draw_circle(e, 5.0, eye)
		ci.draw_circle(e + Vector2(f * 1.5, -1.5), 1.6, Color(1, 1, 1, 0.9))
	for e in [Vector2(f * -4.0, -11.0), Vector2(f * 3.0, -14.0), Vector2(f * 14.0, -11.0), Vector2(f * 17.0, 4.0)]:
		ci.draw_circle(hd + e, 2.2, eye)
	# a little gold crown: he IS the king
	var cw := hd + Vector2(-f * 2.0, -19.0)
	var gold := Color("ffd166")
	var crown := PackedVector2Array([cw + Vector2(-14, 4), cw + Vector2(-15, -10), cw + Vector2(-8, -3),
		cw + Vector2(0, -14), cw + Vector2(8, -3), cw + Vector2(15, -10), cw + Vector2(14, 4)])
	ci.draw_colored_polygon(crown, gold)
	ci.draw_polyline(crown, Color("b8862a"), 1.5)
	ci.draw_circle(cw + Vector2(0, -1), 2.5, Color("e0243a"))
	ci.draw_circle(cw + Vector2(-9, 0), 1.8, Color("5ef2c2"))
	ci.draw_circle(cw + Vector2(9, 0), 1.8, Color("5ef2c2"))
