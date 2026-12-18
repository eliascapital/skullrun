extends Node2D
## THE SKELETON COMMANDER: the Shadow Realm's second boss (elias's idea: he
## summons a bunch of skeletons and guards in all the weird colours, and has
## other cool attacks). Put `_` on the floor of an arena with a wall at each
## end, about 30 tiles wide with the ceiling 10+ tiles up.
##
## A big armoured skeleton general with a purple cape, a plumed helmet, a bone
## sword and a round shield. His glowing eyes light the dark arena a little
## (`level.darkness.lift`). Rounds of attacks in a shuffled order, each round
## ending with a SHIELD CHARGE:
##   RALLY  - blows his war horn: skeletons in weird colours climb out of the
##            ground and walk at you (stomp them).
##   GUARDS - plants his sword: two skeleton guards (weird colours too) rise up
##            with their spears. Two stomps each, or a slam.
##   VOLLEY - "ARCHERS!": red marks on the floor, then bone arrows rain down on
##            them. Stand between the marks.
##   SPIKES - stabs his sword into the floor: a line of bone spikes bursts up
##            along the floor towards you (jump it). Furious: two lines.
##   CHARGE - scrapes his feet, then charges with his shield up (jump over).
##            At the wall he crashes: DAZED, helmet spinning. That's the only
##            time jumping on him hurts him (any other time his shield bounces
##            you off). Furious: across, back and across again before the crash.
## 6 hits, FURIOUS at 3. A hit clears his soldiers away. If the skull dies he
## goes back to waiting at full health.

signal defeated

const ShadowOrb = preload("res://scripts/objects/shadow_orb.gd")
const Skeleton = preload("res://scripts/objects/skeleton.gd")
const SkeletonGuard = preload("res://scripts/objects/skeleton_guard.gd")
const Shapes = preload("res://scripts/shapes.gd")

const BOSS_NAME := "THE SKELETON COMMANDER"
const MAX_HP := 6
const FURY_AT := 3
const T := 32.0
const HEIGHT := 84.0
const HALF_W := 20.0
const WALK_SPEED := 150.0
const CHARGE_SPEED := 420.0
const DAZE_TIME := 2.6
const LIFT := 0.5
const SPIKE_STEP := 0.07  # seconds between spikes in a line
const SPIKE_LIFE := 0.45
const SPIKE_H := 30.0
const MAX_SKELETONS := [4, 6]  # alive at once (normal, furious)
const MAX_GUARDS := [2, 3]
## The weird colours his soldiers come in.
const WEIRD := [Color("39ff88"), Color("ff4fd8"), Color("4fd8ff"), Color("ffb13b"), Color("b56cff"), Color("f4ff4f")]
const EYE := Color("c060ff")
const EYE_FURY := Color("ff3030")

enum State { WAIT, INTRO, MARCH, RALLY, GUARDS, VOLLEY, SPIKES, WINDUP, CHARGE, TURN, DAZED, HURT, FURY, DEAD }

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
var _did := 0
var _passes := 0
var _pending := -1
var _rng := RandomNumberGenerator.new()
var _grace := 0.0
var _fury_done := false
var _alpha := 1.0
var _sword := -0.6  # the sword's angle (facing right; 0 = straight forward)
var _marks: Array = []  # VOLLEY: floor x of each mark
var _spikes: Array = []  # SPIKES: [x, age] of every spike out of the floor
var _lines: Array = []  # SPIKES: running lines [x, dir, wait]
var _minions: Array = []
var _colour := 0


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
	_rng.seed = 86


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
	queue_redraw()
	var p := _player()
	if p == null:
		return
	_update_spikes(p, delta)
	var m := _m()
	match state:
		State.WAIT:
			_sword = -1.4
			var px: float = p.global_position.x
			if not p.dead and not p.frozen and px > _left + 64.0 and px < _right - 64.0 \
					and absf(p.global_position.y - _floor_y) < 9 * T:
				_set_state(State.INTRO)
				_face_player()
				Sfx.play("honk", 0.5)
				Sfx.play("roar", 0.8)
				level.shake(7.0, 0.5)
				level.hud.show_boss_bar(BOSS_NAME, MAX_HP)
				level.hud.show_banner("THE SKELETON COMMANDER: Soldiers... ATTACK!", 2.6, 22)
				if level.darkness:
					level.darkness.lift = LIFT
		State.INTRO:
			_sword = lerpf(-1.4, -2.3, clampf(_state_time / 0.5, 0.0, 1.0))
			if _state_time > 2.2:
				_next()
		State.MARCH:
			var dx := _move_to_x() - position.x
			if absf(dx) > 4.0:
				facing = signf(dx)
				position.x += signf(dx) * minf(absf(dx), WALK_SPEED * m * delta)
			if absf(dx) <= 4.0 or _state_time > 1.4:
				_face_player()
				_set_state(_pending)
		State.RALLY:
			if _did == 0 and _state_time > 0.15:
				_did = 1
				Sfx.play("honk", 0.45)
				Sfx.play("honk", 0.6)
			if _did == 1 and _state_time > 0.9:
				_did = 2
				var n := 4 if is_furious() else 3
				var room: int = MAX_SKELETONS[1 if is_furious() else 0] - _count("skeleton")
				for i in mini(n, room):
					_summon_skeleton(p)
				level.shake(4.0, 0.3)
			if _state_time > 1.6:
				_next()
		State.GUARDS:
			_sword = lerpf(-2.3, 1.4, clampf((_state_time - 0.3) / 0.15, 0.0, 1.0))
			if _did == 0 and _state_time > 0.45:
				_did = 1
				Sfx.play("slam", 0.7)
				level.shake(6.0, 0.3)
				var room: int = MAX_GUARDS[1 if is_furious() else 0] - _count("guard")
				for i in mini(2, room):
					_summon_guard(p, i)
			if _state_time > 1.5:
				_next()
		State.VOLLEY:
			_sword = -2.4
			var volleys := 2 if is_furious() else 1
			var warn := 0.9 / m
			var cycle := warn + 0.7
			var k := int(_state_time / cycle)
			var st := _state_time - k * cycle
			if k < volleys:
				if _did == k * 2:
					_did += 1
					_mark_floor(p, k)
					Sfx.play("blink", 0.5)
					if k == 0:
						level.hud.show_banner("ARCHERS!", 1.0, 22)
				if _did == k * 2 + 1 and st > warn:
					_did += 1
					_fire_arrows()
			elif _state_time > volleys * cycle + 0.4:
				_marks.clear()
				_next()
		State.SPIKES:
			_sword = lerpf(-2.3, 1.5, clampf((_state_time - 0.35) / 0.12, 0.0, 1.0))
			var lines := 2 if is_furious() else 1
			if _did < lines and _state_time > 0.5 + _did * 0.75:
				_face_player()
				_lines.append([position.x + facing * 40.0, facing, 0.0])
				Sfx.play("crumble", 0.6)
				level.shake(5.0, 0.2)
				_did += 1
			if _state_time > 0.9 + lines * 0.75:
				_next()
		State.WINDUP:
			_face_player()
			_sword = -2.0
			if _did == 0:
				_did = 1
				Sfx.play("roar", 1.0)
			if _state_time > 0.8 / m:
				_set_state(State.CHARGE)
				Sfx.play("dash", 0.5)
		State.CHARGE:
			position.x += facing * CHARGE_SPEED * m * delta
			var wall := _right - 28.0 if facing > 0.0 else _left + 28.0
			if (position.x - wall) * facing >= 0.0:
				position.x = wall
				level.shake(9.0, 0.4)
				Sfx.play("slam")
				_passes -= 1
				_set_state(State.TURN if _passes > 0 else State.DAZED)
				if state == State.DAZED:
					Sfx.play("stomp", 0.6)
		State.TURN:
			if _state_time > 0.35:
				facing = -facing
				Sfx.play("roar", 1.2)
				_set_state(State.CHARGE)
		State.DAZED:
			if _state_time > DAZE_TIME * (0.9 if is_furious() else 1.0):
				_after_hit_or_daze()
		State.HURT:
			if _state_time > 1.0:
				_after_hit_or_daze()
		State.FURY:
			_sword = -2.3 + sin(_state_time * 12.0) * 0.2
			if int(_state_time * 10.0) % 3 == 0:
				level.shake(4.0, 0.1)
			if _state_time > 1.8:
				_queue.clear()
				_next()
		State.DEAD:
			_alpha = maxf(0.0, 1.0 - maxf(0.0, _state_time - 0.6) / 1.2)
			if _state_time > 1.9:
				defeated.emit()
				queue_free()
				return
	_check_player(p)


func _after_hit_or_daze() -> void:
	_face_player()
	if hp <= FURY_AT and not _fury_done:
		_fury_done = true
		_set_state(State.FURY)
		Sfx.play("roar", 0.7)
		Sfx.play("honk", 0.4)
		level.hud.show_banner("THE SKELETON COMMANDER IS FURIOUS!\nMore soldiers, more arrows. Watch out!", 2.6, 24)
	else:
		_next()


func _set_state(s: int) -> void:
	state = s
	_state_time = 0.0
	_did = 0
	if s == State.WINDUP:
		_passes = 3 if is_furious() else 1  # odd: he crashes on the side he charged at first


## The next attack: a round is the attacks in a shuffled order, then a charge.
func _next() -> void:
	if _queue.is_empty():
		var round: Array = [State.RALLY, State.VOLLEY, State.SPIKES, State.GUARDS]
		for i in range(round.size() - 1, 0, -1):
			var j := _rng.randi_range(0, i)
			var tmp = round[i]
			round[i] = round[j]
			round[j] = tmp
		round.append(State.WINDUP)
		_queue = round
	var nxt: int = _queue.pop_front()
	# walk away from the skull a little first, so there's room to dodge
	if nxt in [State.SPIKES, State.WINDUP, State.GUARDS] and absf(_player().global_position.x - position.x) < 6 * T:
		_pending = nxt
		_set_state(State.MARCH)
	else:
		_set_state(nxt)


func _move_to_x() -> float:
	var px: float = _player().global_position.x
	var mid := (_left + _right) * 0.5
	return _left + 3 * T if px > mid else _right - 3 * T


func _face_player() -> void:
	var p := _player()
	if p:
		var d: float = p.global_position.x - position.x
		if absf(d) > 4.0:
			facing = signf(d)


# ---------------------------------------------------------------------
#  His soldiers and attacks
# ---------------------------------------------------------------------
func _count(kind: String) -> int:
	_minions = _minions.filter(func(o): return is_instance_valid(o) and not o.is_queued_for_deletion())
	var n := 0
	for o in _minions:
		if (kind == "guard") == (o is SkeletonGuard):
			n += 1
	return n


func _next_colour() -> Color:
	_colour += 1
	return WEIRD[_colour % WEIRD.size()]


## A free spot on the floor away from the skull (and from him).
func _spot(p: Node2D, near_skull: float) -> float:
	var px: float = p.global_position.x
	var best := (_left + _right) * 0.5
	for i in 20:
		var x := _rng.randf_range(_left + 2 * T, _right - 2 * T)
		if absf(x - px) > near_skull and absf(x - position.x) > 2 * T:
			var clash := false
			for o in _minions:
				if is_instance_valid(o) and absf(o.global_position.x - x) < 1.5 * T:
					clash = true
			if not clash:
				return x
		best = x
	return best


func _summon_skeleton(p: Node2D) -> void:
	var sk := Skeleton.new()
	sk.position = Vector2(_spot(p, 5 * T), _floor_y - 16.0)
	sk.is_solid = level.is_solid_at
	sk.chase = p
	sk.speed = 70.0 if is_furious() else 60.0
	sk.glow = _next_colour()
	sk.add_to_group("boss_projectile")
	get_parent().add_child(sk)
	sk.rise_up(signf(p.global_position.x - sk.position.x + 0.01))
	_minions.append(sk)


func _summon_guard(p: Node2D, i: int) -> void:
	var sg := SkeletonGuard.new()
	var px: float = p.global_position.x
	# one on each side of the skull when there's room, never right on it
	var x := px + (1.0 if i == 0 else -1.0) * _rng.randf_range(4.5, 7.0) * T
	if x < _left + 2 * T or x > _right - 2 * T:
		x = _spot(p, 4 * T)
	sg.position = Vector2(x, _floor_y - 16.0)
	sg.player = p
	sg.glow = _next_colour()
	sg.facing = signf(px - x + 0.01)
	sg.add_to_group("boss_projectile")
	get_parent().add_child(sg)
	sg.rise()
	_minions.append(sg)


func _mark_floor(p: Node2D, k: int) -> void:
	_marks.clear()
	var n := 7 if is_furious() else 5
	var px: float = p.global_position.x + (1.3 * T if k == 1 else 0.0)
	for i in n:
		var x := px + (i - n / 2) * 2.6 * T + _rng.randf_range(-8.0, 8.0)
		if x > _left + 20.0 and x < _right - 20.0:
			_marks.append(x)


func _fire_arrows() -> void:
	for x in _marks:
		var a := ShadowOrb.new()
		a.look = "arrow"
		a.color = _next_colour()
		a.radius = 8.0
		a.position = Vector2(x, _top_y + 12.0)
		a.velocity = Vector2(0, 700.0)
		a.is_solid = level.is_solid_at
		a.life = 3.0
		a.add_to_group("boss_projectile")
		get_parent().add_child(a)
	_marks.clear()
	Sfx.play("thwip", 0.7)


func _update_spikes(p: Node2D, delta: float) -> void:
	for ln in _lines:
		ln[2] -= delta
		if ln[2] <= 0.0:
			ln[2] += SPIKE_STEP / _m()
			_spikes.append([ln[0], 0.0])
			ln[0] += ln[1] * T
	_lines = _lines.filter(func(ln): return ln[0] > _left + 8.0 and ln[0] < _right - 8.0)
	for s in _spikes:
		s[1] += delta
	_spikes = _spikes.filter(func(s): return s[1] < SPIKE_LIFE)
	if p.dead or p.get("frozen"):
		return
	var pos: Vector2 = p.global_position
	for s in _spikes:
		if _spike_height(s[1]) > 0.4 and absf(pos.x - s[0]) < 14.0 + 8.0 \
				and pos.y > _floor_y - SPIKE_H * _spike_height(s[1]) - 12.0:
			p.hurt()
			return


func _spike_height(age: float) -> float:
	if age < 0.08:
		return age / 0.08
	if age > SPIKE_LIFE - 0.15:
		return maxf(0.0, (SPIKE_LIFE - age) / 0.15)
	return 1.0


# ---------------------------------------------------------------------
#  Touching him
# ---------------------------------------------------------------------
func _check_player(p: Node2D) -> void:
	if p.dead or state in [State.WAIT, State.INTRO, State.HURT, State.FURY, State.DEAD]:
		return
	var pos: Vector2 = p.global_position
	var tall := 60.0 if state == State.DAZED else HEIGHT
	var reach := HALF_W + (14.0 if state == State.CHARGE else 0.0)
	var cx := position.x + (facing * 6.0 if state == State.CHARGE else 0.0)
	if absf(pos.x - cx) > reach + 10.0 or pos.y < position.y - tall - 13.0 or pos.y > position.y + 4.0:
		return
	if state == State.DAZED:
		if p.is_falling_onto(position.y - tall + 8.0):
			_take_hit(p)
		return
	if _grace > 0.0:
		return
	if p.is_falling_onto(position.y - tall + 14.0):
		# his helmet and shield bounce you off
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
	hp -= 1
	p.bounce()
	p.knockback(signf(p.global_position.x - position.x + 0.01) * 320.0)
	level.hud.set_boss_hp(hp)
	level.shake(8.0, 0.3)
	_queue.clear()
	_clear_projectiles()
	if hp <= 0:
		Sfx.play("win", 0.7)
		Sfx.play("crumble", 0.5)
		_set_state(State.DEAD)
		level.hud.hide_boss_bar()
		if level.darkness:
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
	_minions.clear()
	_marks.clear()
	_lines.clear()
	_spikes.clear()


## Back to waiting at full health (the level calls this when the skull respawns).
func reset() -> void:
	if state == State.DEAD:
		return
	hp = MAX_HP
	position = _home
	reset_physics_interpolation()
	facing = -1.0
	_queue.clear()
	_fury_done = false
	_alpha = 1.0
	_clear_projectiles()
	_set_state(State.WAIT)
	level.hud.hide_boss_bar()
	if level.darkness:
		level.darkness.lift = 0.0


func defeat_text() -> String:
	return "THE SKELETON COMMANDER FALLS TO PIECES!\nThe way out is open."


## Light for the Shadow Realm's darkness (darkness.gd): his glowing eyes.
func light() -> Vector3:
	if state == State.WAIT:
		return Vector3(position.x, position.y - 74.0, 46.0)
	if state == State.DEAD:
		return Vector3(position.x, position.y - 40.0, 160.0 * _alpha)
	return Vector3(position.x, position.y - 60.0, 170.0)


# ---------------------------------------------------------------------
#  Drawing
# ---------------------------------------------------------------------
func _draw() -> void:
	# VOLLEY marks on the floor
	var pulse := 0.5 + 0.5 * sin(_t * 20.0)
	for x in _marks:
		var mx: float = x - position.x
		draw_rect(Rect2(mx - 14.0, _floor_y - position.y - 4.0, 28.0, 4.0), Color(Color("ff3030"), 0.5 + 0.4 * pulse))
		draw_colored_polygon(PackedVector2Array([Vector2(mx - 7, -30 + pulse * 4.0), Vector2(mx + 7, -30 + pulse * 4.0),
			Vector2(mx, -18 + pulse * 4.0)]), Color("ff3030"))
	# SPIKES out of the floor
	for s in _spikes:
		_draw_spike(s[0] - position.x, _floor_y - position.y, _spike_height(s[1]))
	var tint := Color(1, 1, 1, _alpha)
	if state == State.HURT:
		tint = Color(1, 0.5, 0.5, 1.0) if int(_t * 16.0) % 2 == 0 else Color.WHITE
	var pose := 0
	match state:
		State.RALLY:
			pose = 1 if _state_time > 0.1 and _state_time < 1.3 else 0
		State.CHARGE, State.WINDUP:
			pose = 2
		State.DAZED, State.DEAD:
			pose = 3
	var step := 0.0
	if state in [State.MARCH, State.CHARGE]:
		step = sin(_t * (18.0 if state == State.CHARGE else 11.0))
	elif state == State.WINDUP:
		step = sin(_t * 30.0) * 0.5
	if state == State.DEAD:
		_draw_falling_apart(tint)
		return
	draw_commander(self, Vector2.ZERO, facing, _t, _sword, pose, 1.0 if is_furious() else 0.0, step, tint)
	if state == State.DAZED:
		for i in 3:
			var a := _t * 4.0 + i * TAU / 3.0
			var sp := Vector2(cos(a) * 18.0, -70.0 + sin(a) * 4.0)
			draw_rect(Rect2(sp - Vector2(2, 2), Vector2(4, 4)), Color("ffd166"))
		var bob := sin(_t * 6.0) * 4.0
		draw_colored_polygon(PackedVector2Array([Vector2(-8, -96 + bob), Vector2(8, -96 + bob), Vector2(0, -84 + bob)]),
			Color("ffd166"))


func _draw_spike(x: float, y: float, h: float) -> void:
	if h <= 0.0:
		return
	var bone := Color("e8e0cc")
	var top := y - SPIKE_H * h
	draw_colored_polygon(PackedVector2Array([Vector2(x - 11, y), Vector2(x - 3, top + 6.0 * h), Vector2(x, top),
		Vector2(x + 3, top + 6.0 * h), Vector2(x + 11, y)]), bone)
	draw_line(Vector2(x - 2, y - 2), Vector2(x - 1, top + 8), Color("a89c84"), 2.0)
	draw_rect(Rect2(x - 13, y - 4, 26, 4), Color("5a4a6a"))


## Defeated: he crumbles into a heap of bones and armour.
func _draw_falling_apart(tint: Color) -> void:
	var k := clampf(_state_time / 0.6, 0.0, 1.0)
	var bone := Color(Color("e8e0cc"), tint.a)
	var iron := Color(Color("3b3550"), tint.a)
	for i in 9:
		var a := float(i) * 0.7
		var start := Vector2(sin(a * 3.1) * 10.0, -10.0 - i * 8.0)
		var end := Vector2(sin(a * 2.3) * 34.0, -4.0 - (i % 3) * 3.0)
		var pt := start.lerp(end, k)
		draw_set_transform(pt, a + k * 2.0 * (1.0 if i % 2 == 0 else -1.0))
		if i % 3 == 0:
			draw_rect(Rect2(-8, -4, 16, 8), iron)
		else:
			draw_line(Vector2(-7, 0), Vector2(7, 0), bone, 3.0)
			Shapes.disc(self, Vector2(-7, 0), 2.5, bone)
			Shapes.disc(self, Vector2(7, 0), 2.5, bone)
	draw_set_transform(Vector2.ZERO)
	var head := Vector2(0, -74).lerp(Vector2(facing * 18.0, -10.0), k)
	Shapes.disc(self, head, 10.0, bone)
	draw_rect(Rect2(head.x - 4, head.y - 2, 3, 3), Color(0.1, 0.05, 0.15, tint.a))
	draw_rect(Rect2(head.x + 2, head.y - 2, 3, 3), Color(0.1, 0.05, 0.15, tint.a))


## Also used for the editor and the website picture. `o` = his feet. `sword` =
## the sword's angle (facing right, 0 = straight ahead, negative = up). `pose`:
## 0 standing, 1 blowing his horn, 2 shield charge, 3 dazed (sitting).
static func draw_commander(ci: CanvasItem, o: Vector2, facing: float, t: float, sword: float, pose: int,
		fury: float = 0.0, step: float = 0.0, tint: Color = Color.WHITE) -> void:
	var a := tint.a
	var bone := Color(Color("e8e0cc"), a) * Color(tint.r, tint.g, tint.b)
	var bone_dk := Color(Color("a89c84"), a)
	var iron := Color(Color("3b3550"), a)
	var iron_lt := Color(Color("8a80a8"), a)
	var gold := Color(Color("e8b84a"), a)
	var cape := Color(Color("5a1f8a"), a).lerp(Color(Color("8a1f2a"), a), fury)
	var cape_dk := Color(Color("33104f"), a).lerp(Color(Color("4a0d14"), a), fury)
	var plume := Color(Color("d62839"), a)
	var eye := EYE.lerp(EYE_FURY, fury)
	var dark := Color(0.06, 0.02, 0.1, a)
	ci.draw_set_transform(o, 0.0, Vector2(facing, 1.0))
	var sit := 22.0 if pose == 3 else 0.0  # dazed: he's down on his bottom
	var body := Vector2(0, sit)
	var wave := sin(t * 3.0)
	# cape, behind everything
	var cp := PackedVector2Array([body + Vector2(-12, -64), body + Vector2(8, -64),
		body + Vector2(-4 + wave * 2.0, -24), body + Vector2(-14 + wave * 3.0, -6 - sit * 0.4),
		body + Vector2(-22 + wave * 4.0, -10 - sit * 0.4), body + Vector2(-30 + wave * 4.0, -4 - sit * 0.4),
		body + Vector2(-26 + wave * 2.0, -40)])
	if pose == 2:
		# streaming out behind in the charge
		cp = PackedVector2Array([body + Vector2(-12, -64), body + Vector2(8, -64), body + Vector2(-10, -40),
			body + Vector2(-38 + wave * 3.0, -30), body + Vector2(-50 + wave * 5.0, -44),
			body + Vector2(-44 + wave * 3.0, -56), body + Vector2(-26, -64)])
	ci.draw_colored_polygon(cp, cape)
	ci.draw_polyline(PackedVector2Array([cp[2], cp[3], cp[4], cp[5]]), cape_dk, 2.0)
	if fury > 0.0:
		# the cape's hem burns
		for i in 4:
			var f := cp[3].lerp(cp[5], i / 3.0)
			var fl := 5.0 + 3.0 * sin(t * 20.0 + i)
			ci.draw_colored_polygon(PackedVector2Array([f + Vector2(-3, 0), f + Vector2(0, -fl), f + Vector2(3, 0)]),
				Color(Color("ff7a30"), a))
	# legs
	if pose == 3:
		ci.draw_line(Vector2(-6, -12), Vector2(14, -6), bone, 4.0)
		ci.draw_line(Vector2(4, -12), Vector2(22, -8), bone, 4.0)
		ci.draw_rect(Rect2(14, -12, 12, 9), iron)
		ci.draw_rect(Rect2(22, -14, 10, 9), iron)
	else:
		for s in [-1.0, 1.0]:
			var hip := Vector2(s * 7.0, -36)
			var foot := Vector2(s * 8.0 + step * s * 7.0, -6)
			var knee := (hip + foot) * 0.5 + Vector2(3, 0)
			ci.draw_line(hip, knee, bone, 4.0)
			ci.draw_line(knee, foot, bone, 4.0)
			ci.draw_rect(Rect2(knee.x - 5, knee.y - 4, 10, 8), iron_lt)  # knee guard
			ci.draw_rect(Rect2(foot.x - 7, foot.y - 2, 16, 8), iron)  # boot
			ci.draw_rect(Rect2(foot.x - 7, foot.y - 2, 16, 2), iron_lt)
	# tassets (armour skirt) and belt
	ci.draw_colored_polygon(PackedVector2Array([body + Vector2(-13, -42), body + Vector2(13, -42),
		body + Vector2(15, -30), body + Vector2(-15, -30)]), iron)
	ci.draw_line(body + Vector2(0, -42), body + Vector2(0, -30), iron_lt, 1.5)
	ci.draw_rect(Rect2(body + Vector2(-13, -44), Vector2(26, 4)), Color(Color("2a1f18"), a))
	ci.draw_rect(Rect2(body + Vector2(-3, -45), Vector2(6, 6)), gold)
	# the war horn on his belt (at his lips when he blows it)
	if pose != 1:
		_horn(ci, body + Vector2(-14, -40), 0.6, bone, gold)
	# breastplate
	var chest := PackedVector2Array([body + Vector2(-15, -66), body + Vector2(15, -66), body + Vector2(12, -44),
		body + Vector2(-12, -44)])
	ci.draw_colored_polygon(chest, iron)
	ci.draw_polyline(PackedVector2Array([chest[0], chest[1], chest[2], chest[3], chest[0]]), iron_lt, 1.5)
	# a bone skull emblem on the chest
	Shapes.disc(ci, body + Vector2(0, -57), 5.0, bone)
	ci.draw_rect(Rect2(body + Vector2(-3, -54), Vector2(6, 4)), bone)
	ci.draw_rect(Rect2(body + Vector2(-3, -58), Vector2(2, 2)), dark)
	ci.draw_rect(Rect2(body + Vector2(1, -58), Vector2(2, 2)), dark)
	# spiked bone pauldrons
	for s in [-1.0, 1.0]:
		var sh := body + Vector2(s * 15.0, -64)
		ci.draw_colored_polygon(PackedVector2Array([sh + Vector2(-9, 4), sh + Vector2(-8, -4), sh + Vector2(0, -7),
			sh + Vector2(8, -4), sh + Vector2(9, 4)]), iron_lt)
		for k in 3:
			var b := sh + Vector2(-5 + k * 5, -5)
			ci.draw_colored_polygon(PackedVector2Array([b + Vector2(-2, 1), b + Vector2(s * 1.0, -7), b + Vector2(2, 1)]),
				bone)
	# head: a skull in a plumed helmet
	var hd := body + Vector2(2, -76)
	if pose == 3:
		hd += Vector2(0, 2)
	# plume (behind the helmet)
	var pl := PackedVector2Array()
	for i in 7:
		var k := i / 6.0
		pl.append(hd + Vector2(6.0 - 26.0 * k, -14.0 - sin(k * PI) * 10.0 + k * 10.0 + sin(t * 4.0 + k * 3.0) * 1.5))
	for i in range(6, -1, -1):
		var k := i / 6.0
		pl.append(hd + Vector2(6.0 - 26.0 * k, -10.0 - sin(k * PI) * 4.0 + k * 14.0))
	ci.draw_colored_polygon(pl, plume)
	Shapes.disc(ci, hd, 11.0, bone)
	ci.draw_rect(Rect2(hd + Vector2(-6, 6), Vector2(12, 6)), bone)  # jaw
	for k in 4:
		ci.draw_line(hd + Vector2(-5 + k * 3.3, 7), hd + Vector2(-5 + k * 3.3, 11), bone_dk, 1.0)
	# glowing eyes
	var glow := 0.75 + 0.25 * sin(t * 6.0)
	if pose == 3:
		# dazed: little spirals
		for s in [-1.0, 1.0]:
			ci.draw_arc(hd + Vector2(s * 4.5 + 2, 0), 3.0, t * 8.0, t * 8.0 + 4.5, 8, eye, 1.5)
	else:
		for s in [-1.0, 1.0]:
			var e := hd + Vector2(s * 4.5 + 2, 0)
			Shapes.disc(ci, e, 3.6, dark)
			Shapes.disc(ci, e, 5.5, Color(eye, 0.25 * glow * a))
			Shapes.disc(ci, e, 2.2, Color(eye, a))
		# angry brows of the helmet's visor
		ci.draw_line(hd + Vector2(-8, -5), hd + Vector2(0, -3), iron, 2.5)
		ci.draw_line(hd + Vector2(12, -5), hd + Vector2(4, -3), iron, 2.5)
	ci.draw_rect(Rect2(hd + Vector2(-1, 3), Vector2(3, 2)), dark)  # nose
	# helmet dome with a gold band (tipped back when he's dazed)
	var tip := 0.5 * sin(t * 6.0) if pose == 3 else 0.0
	var hp := PackedVector2Array()
	for i in 9:
		var ang := PI + i * PI / 8.0 + tip
		hp.append(hd + Vector2(cos(ang) * 12.5, sin(ang) * 12.5 - 2.0))
	ci.draw_colored_polygon(hp, iron)
	ci.draw_line(hp[0], hp[8], gold, 3.0)
	ci.draw_line(hd + Vector2(cos(PI * 1.5 + tip) * 12.0, -14), hd + Vector2(cos(PI * 1.5 + tip) * 12.0, -2), iron_lt, 2.0)
	# the arm behind him with the sword
	var sh_b := body + Vector2(-11, -62)
	var hand_b := sh_b + Vector2.from_angle(sword * 0.4 + 1.0) * 18.0
	if pose == 1:
		hand_b = body + Vector2(-8, -48)
	elif pose == 3:
		hand_b = body + Vector2(-22, -16)
	ci.draw_line(sh_b, hand_b, bone, 4.0)
	if pose == 1:
		# the horn up to his mouth
		_horn(ci, hd + Vector2(12, 8), -0.5, bone, gold, 1.4)
		ci.draw_line(body + Vector2(12, -62), hd + Vector2(14, 12), bone, 4.0)
		for k in 3:
			var r := 10.0 + fmod(t * 40.0 + k * 10.0, 30.0)
			ci.draw_arc(hd + Vector2(32, 0), r, -0.6, 0.6, 8, Color(Color("ffe8a0"), 0.6 * a * (1.0 - r / 40.0)), 2.0)
	else:
		_sword_draw(ci, hand_b, sword if pose != 3 else PI - 0.05, bone, gold, iron_lt, eye)
	# front arm with the shield
	if pose != 1:
		var sh_f := body + Vector2(12, -62)
		var shield := body + (Vector2(22, -46) if pose == 2 else Vector2(16, -40))
		if pose == 3:
			shield = body + Vector2(26, -18)
		ci.draw_line(sh_f, shield + Vector2(-4, 0), bone, 4.0)
		draw_shield(ci, shield, 15.0, a, eye)
	ci.draw_set_transform(Vector2.ZERO)


static func _horn(ci: CanvasItem, at: Vector2, ang: float, bone: Color, gold: Color, s: float = 1.0) -> void:
	var pts := PackedVector2Array()
	var d := Vector2.from_angle(ang)
	var n := Vector2(-d.y, d.x)
	for i in 6:
		var k := i / 5.0
		pts.append(at + d * k * 16.0 * s + n * (sin(k * PI) * 4.0 * s - (1.5 + k * 4.0) * s))
	for i in range(5, -1, -1):
		var k := i / 5.0
		pts.append(at + d * k * 16.0 * s + n * (sin(k * PI) * 4.0 * s + (1.5 + k * 4.0) * s))
	ci.draw_colored_polygon(pts, bone)
	ci.draw_line(at + d * 16.0 * s + n * (-5.5 * s), at + d * 16.0 * s + n * (5.5 * s), gold, 2.5)


static func _sword_draw(ci: CanvasItem, hand: Vector2, ang: float, bone: Color, gold: Color, guard: Color,
		edge: Color) -> void:
	var d := Vector2.from_angle(ang)
	var n := Vector2(-d.y, d.x)
	ci.draw_line(hand - d * 7.0, hand + d * 2.0, Color("2a1f18"), 4.0)  # grip
	Shapes.disc(ci, hand - d * 8.0, 2.5, gold)
	ci.draw_line(hand + d * 3.0 + n * 9.0, hand + d * 3.0 - n * 9.0, guard, 4.0)
	var blade := PackedVector2Array([hand + d * 4.0 + n * 4.0, hand + d * 46.0 + n * 3.0, hand + d * 56.0,
		hand + d * 46.0 - n * 3.0, hand + d * 4.0 - n * 4.0])
	ci.draw_colored_polygon(blade, bone)
	ci.draw_line(hand + d * 6.0, hand + d * 50.0, Color(edge, 0.7 * bone.a), 1.5)
	# notches, like it's made of a big bone
	for k in 3:
		var at := hand + d * (16.0 + k * 11.0)
		ci.draw_line(at + n * 4.0, at + n * 1.5, Color("a89c84"), 1.5)


## His round shield: iron with a gold rim and a glowing skull on it.
static func draw_shield(ci: CanvasItem, c: Vector2, r: float, a: float = 1.0, eye: Color = EYE) -> void:
	Shapes.disc(ci, c, r + 2.0, Color(Color("e8b84a"), a))
	Shapes.disc(ci, c, r, Color(Color("2e2840"), a))
	Shapes.disc(ci, c, r - 4.0, Color(Color("3b3550"), a))
	Shapes.disc(ci, c + Vector2(0, -1), 5.5, Color(Color("e8e0cc"), a))
	ci.draw_rect(Rect2(c + Vector2(-3.5, 2), Vector2(7, 4)), Color(Color("e8e0cc"), a))
	ci.draw_rect(Rect2(c + Vector2(-3.5, -2), Vector2(2.5, 2.5)), Color(eye, a))
	ci.draw_rect(Rect2(c + Vector2(1, -2), Vector2(2.5, 2.5)), Color(eye, a))
	for k in 4:
		var ang := k * TAU / 4.0 + PI * 0.25
		Shapes.disc(ci, c + Vector2.from_angle(ang) * (r - 2.0), 1.5, Color(Color("e8b84a"), a))


## The website and editor picture.
static func draw_skeleton_commander(ci: CanvasItem, c: Vector2, t: float, fury: float = 0.0) -> void:
	draw_commander(ci, c, 1.0, t, -1.2, 0, fury)
