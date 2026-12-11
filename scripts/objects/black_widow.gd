extends CharacterBody2D
## A BLACK WIDOW (`y` in a level, or hatched from a spider egg `0`): a small,
## shiny black spider with a red hourglass on its back. Spiders `s` only run
## up and down their column; a widow runs after the skull instead, faster than
## any other walker (but a little slower than the skull runs), and climbs
## straight up walls that are in its way.
##
## Touching it kills. Landing on it just bounces the skull off (it's too
## tough to squish), so a ground slam is the only way to beat it: the first
## slam flips it over onto its back for a moment (harmless, legs kicking),
## the second one beats it for good.
##
## A widow in the map sleeps until the skull comes within WAKE tiles, gives up
## when the skull gets more than GIVE_UP tiles away, and goes back home when
## the skull respawns. A hatched widow (`hatched`) is freed on respawn instead.

signal defeated  # beaten by its second slam (or an ability)

const SPEED := 190.0  # px/s: faster than every other walker, slower than the skull (250)
const CLIMB := 210.0  # up walls
const GRAVITY := 1800.0
const FEET := 9.0  # from its middle to its feet
const WAKE := 8.0 * 32.0
const GIVE_UP := 16.0 * 32.0
const FLIPPED_TIME := 1.6  # on its back after the first slam
const MAX_HP := 2
const DRAW_SCALE := 1.3  # drawn bigger than draw_widow's own size, around its feet

enum State { SLEEP, HATCH, CHASE, FLIPPED, DEAD }

var is_solid: Callable
var level: Node2D
var player: Node2D
var hatched := false  # came out of an egg (freed on respawn)
var state := State.SLEEP
var hp := MAX_HP
var facing := -1.0
var _home := Vector2.ZERO
var _t := 0.0
var _state_time := 0.0
var _think := 0.0
var _climb := 0.0  # seconds spent climbing this wall
var _hitbox: Area2D


func _ready() -> void:
	add_to_group("widow")
	collision_layer = 0
	collision_mask = 1
	floor_snap_length = 4.0
	_home = position
	_t = fmod(position.x * 0.013, TAU)
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(22, FEET * 2.0)
	shape.shape = rect
	add_child(shape)
	_hitbox = Area2D.new()
	_hitbox.collision_layer = 0
	_hitbox.collision_mask = 2
	_hitbox.monitorable = false
	var hs := CollisionShape2D.new()
	var hr := RectangleShape2D.new()
	hr.size = Vector2(28, 18)
	hs.shape = hr
	hs.position = Vector2(0, -1)
	_hitbox.add_child(hs)
	add_child(_hitbox)
	if hatched:
		_set_state(State.HATCH)


func _set_state(s: State) -> void:
	state = s
	_state_time = 0.0


func _physics_process(delta: float) -> void:
	_t += delta
	_state_time += delta
	queue_redraw()
	if state == State.DEAD:
		return
	var p := player
	var climbing := false
	match state:
		State.SLEEP:
			velocity.x = 0.0
			if _sees(p, WAKE):
				_set_state(State.CHASE)
				Sfx.play("skitter", 1.3)
		State.HATCH:
			velocity.x = 0.0
			if _state_time > 0.35:
				_set_state(State.CHASE)
		State.FLIPPED:
			velocity.x = move_toward(velocity.x, 0.0, 600.0 * delta)
			if _state_time > FLIPPED_TIME:
				_set_state(State.CHASE)
		State.CHASE:
			if not _sees(p, GIVE_UP):
				_set_state(State.SLEEP)
				velocity.x = 0.0
			else:
				_think -= delta
				var dx := p.global_position.x - global_position.x
				if _think <= 0.0 and absf(dx) > 6.0:
					# it re-aims now and then, so it overshoots a skull that jumps over it
					facing = signf(dx)
					_think = 0.22
				velocity.x = facing * SPEED
				var dy := p.global_position.y - global_position.y
				if is_on_wall() and _climb < 2.5 and (dy < 40.0 or not is_on_floor()):
					climbing = true
					_climb += delta
					velocity.y = -CLIMB
				elif is_on_floor():
					_climb = 0.0
				if _climb >= 2.5 and is_on_floor():
					_climb = 0.0
	if not climbing:
		velocity.y = minf(velocity.y + GRAVITY * delta, 900.0)
	move_and_slide()
	_check_player(p)


func _sees(p: Node2D, dist: float) -> bool:
	if p == null or p.dead or (p.get("unseen") and not _boss_fight()):
		return false
	return p.global_position.distance_to(global_position) < dist


func _boss_fight() -> bool:
	return level != null and level.has_method("boss_fight_on") and level.boss_fight_on()


func _check_player(p: Node2D) -> void:
	if p == null or p.dead or state in [State.HATCH, State.DEAD]:
		return
	for body in _hitbox.get_overlapping_bodies():
		if body != p:
			continue
		if p.is_slamming():
			return  # the slam lands and hits it (`slam_hit`)
		if state == State.FLIPPED:
			return  # on its back: harmless
		if p.is_falling_onto(global_position.y - 2.0):
			# too tough to squish: bounces the skull off
			p.bounce()
			Sfx.play("bounce", 1.4)
			if state == State.SLEEP:
				_set_state(State.CHASE)
			return
		p.hurt()


## A ground slam close by: flips it over, and the second one beats it.
func slam_hit() -> void:
	if state in [State.DEAD, State.HATCH]:
		return
	hp -= 1
	if hp <= 0:
		_defeat()
		return
	Sfx.play("stomp", 1.4)
	_set_state(State.FLIPPED)
	velocity = Vector2(0.0, -260.0)


func _defeat() -> void:
	_set_state(State.DEAD)
	defeated.emit()
	Sfx.play("stomp", 0.9)
	set_deferred("collision_mask", 0)
	var tw := create_tween()
	tw.tween_property(self, "scale", Vector2(1.5, 0.25), 0.12)
	tw.tween_property(self, "modulate:a", 0.0, 0.25)
	tw.tween_callback(queue_free)


## Respawn: a widow from the map goes home to sleep, a hatched one is gone.
func reset() -> void:
	if hatched:
		queue_free()
		return
	if state == State.DEAD:
		return
	position = _home
	reset_physics_interpolation()
	velocity = Vector2.ZERO
	hp = MAX_HP
	_climb = 0.0
	_set_state(State.SLEEP)


func _draw() -> void:
	var flip := 0.0
	if state == State.FLIPPED:
		flip = 1.0
	var running := state == State.CHASE
	var k := 1.0
	if state == State.HATCH:
		k = 0.5 + 0.5 * clampf(_state_time / 0.35, 0.0, 1.0)
	var sc := DRAW_SCALE * k
	draw_set_transform(Vector2(0, FEET * (1.0 - sc)), 0.0, Vector2(sc, sc))
	draw_widow(self, Vector2.ZERO, facing, flip, _t, running, state == State.SLEEP)
	draw_set_transform(Vector2.ZERO)


## A black widow around `c` (feet at y = FEET). `flip` 1 = on its back.
## Also used by the editor and the website.
static func draw_widow(ci: CanvasItem, c: Vector2, f: float, flip: float, t: float, running: bool = false,
		sleeping: bool = false) -> void:
	var xf := Transform2D(flip * PI, c)
	var body := Color("16121c")
	var shine := Color("3a3448")
	var leg := Color("0c0a10")
	var red := Color("ff2a3a")
	for side in [-1.0, 1.0]:
		for i in 4:
			var a := float(i)
			var wig := 0.0
			if running:
				wig = sin(t * 40.0 + a * 1.9 + side) * 2.5
			elif flip > 0.5:
				wig = sin(t * 30.0 + a * 2.0 + side) * 4.0  # kicking on its back
			var root := Vector2(side * 4.0 + (a - 1.5) * 2.0, -2.0)
			var knee := Vector2(side * (9.0 + a * 1.2) + (a - 1.5) * 3.0, -9.0 + a * 1.5 + wig)
			var tip := Vector2(side * (14.0 + a * 0.5) + (a - 1.5) * 4.0 - wig * 0.4, FEET)
			if sleeping:
				knee.y += 3.0
			ci.draw_polyline(xf * PackedVector2Array([root, knee, tip]), leg, 2.2)
	# a glossy round back end with the red hourglass, a small head in front
	var back := Vector2(-f * 4.0, -3.0)
	ci.draw_circle(xf * back, 8.5, body)
	ci.draw_circle(xf * (back + Vector2(-2.5, -3.0)), 3.0, shine)
	var hg := xf * (back + Vector2(0, -0.5))
	ci.draw_colored_polygon(PackedVector2Array([hg + Vector2(-3, -4), hg + Vector2(3, -4), hg, hg + Vector2(3, 4),
		hg + Vector2(-3, 4), hg]), red)
	var head := xf * Vector2(f * 7.0, 0.0)
	ci.draw_circle(head, 5.0, body)
	# fangs and red eyes
	ci.draw_line(head + Vector2(f * 3.0, 3.0), head + Vector2(f * 4.0, 6.0), Color("d8d0c0"), 1.5)
	var eye := Color("ff4d5e")
	if not sleeping:
		ci.draw_circle(head + Vector2(f * 2.0, -1.5), 1.3, eye)
		ci.draw_circle(head + Vector2(f * 3.8, -0.5), 1.0, eye)
	else:
		ci.draw_line(head + Vector2(f * 1.0, -1.5), head + Vector2(f * 3.5, -1.0), eye, 1.0)
