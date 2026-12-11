extends CharacterBody2D
## A GREMLIN (`i` in a level): a small sneaky thing that lives in the Reaper's
## sewers. You can't see it from far away: it only shows up when the skull is
## close (it fades in from SHOW_DIST, fully there at FULL_DIST).
##
## It scurries back and forth (turning at walls and ledges). When the skull
## comes near, it BURROWS into the ground... and a moment later a crack opens
## in the ground right under the skull, shakes (WARN), and the gremlin pops
## up out of it (POP), which hurts. The crack stays where the skull was when it
## appeared, so keep moving! Then it stands there giggling for a moment.
##
## Jump on its head to knock it out (a ground slam close by or the dragon's
## fire works too). While it's flying up out of its crack it can't be stomped:
## that's when it hurts.
##
## In THE HORDE (scripts/horde.gd, `chase` set) and when Ben the Zombie calls
## it (ben.gd), it climbs out of a crack (`rise_up`), scurries after the skull
## and burrows at it from farther away.

signal defeated  # stomped, slammed or burnt: it's gone for good

const SPEED := 75.0
const GRAVITY := 1800.0
const FEET := 10.0  # from its middle down to its feet
const SHOW_DIST := 5.0 * 32.0  # starts to show when the skull is this close
const FULL_DIST := 2.5 * 32.0  # fully visible this close
const SEE := Vector2(7.0 * 32.0, 5.0 * 32.0)  # burrows at a skull this close (either side)
const SEE_CHASE := Vector2(14.0 * 32.0, 8.0 * 32.0)
const DIG := 0.4
const UNDER := 0.45
const WARN := 0.75  # the crack shakes under the skull for this long before it pops out
const POP_SPEED := -560.0  # about 2.7 tiles up
const GIGGLE := 1.3  # stands there laughing: jump on it now!
const COOLDOWN := 1.4
const MAX_DROP := 6  # how many tiles under the skull it looks for ground to pop out of
const UNSAFE := ["^", "~", "v", "F"]  # it won't pop out in these cells

enum State { SNEAK, DIG, UNDER, WARN, POP, GIGGLE, DEAD }

## Set by the level.
var is_solid: Callable
var player: Node2D
var level: Node
var facing := -1.0
## THE HORDE / Ben's pets: the skull to go after (null = just scurry about).
var chase: Node2D
var speed := SPEED

var state := State.SNEAK
var _t := 0.0
var _state_time := 0.0
var _cooldown := 0.8
var _hole := Vector2.ZERO  # where it went down
var _seen := 0.0  # 0 = invisible, 1 = fully visible
var _spin := 1.0
var _gone := false
var _hitbox: Area2D


func _ready() -> void:
	add_to_group("gremlin")
	collision_layer = 0
	collision_mask = 1
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(16, FEET * 2.0)
	shape.shape = rect
	add_child(shape)

	_hitbox = Area2D.new()
	_hitbox.collision_layer = 0
	_hitbox.collision_mask = 2
	_hitbox.monitorable = false
	var hs := CollisionShape2D.new()
	var hr := RectangleShape2D.new()
	hr.size = Vector2(22, 22)
	hs.shape = hr
	hs.position = Vector2(0, -1)
	_hitbox.add_child(hs)
	add_child(_hitbox)
	_t = fmod(position.x * 0.031, TAU)
	z_index = 1


func _set_state(s: State) -> void:
	state = s
	_state_time = 0.0


func _physics_process(delta: float) -> void:
	_t += delta
	_state_time += delta
	_cooldown -= delta
	_update_seen(delta)
	queue_redraw()
	match state:
		State.DEAD:
			# knocked flying, spinning away
			velocity.y += GRAVITY * 0.6 * delta
			position += velocity * delta
			rotation += _spin * 14.0 * delta
			modulate.a = maxf(0.0, 1.0 - _state_time / 0.6)
			if _state_time > 0.6:
				queue_free()
			return
		State.UNDER:
			if _state_time >= UNDER:
				var spot := _spot_under_skull()
				if spot != Vector2.INF:
					_come_up_at(spot)
				elif _state_time >= UNDER + 1.5:
					_come_up_at(_hole)  # nowhere to go: back up where it went down
			return
		State.WARN:
			if _state_time >= WARN:
				_set_state(State.POP)
				_hole = global_position + Vector2(0, FEET)
				velocity = Vector2(0.0, POP_SPEED)
				_hitbox.set_deferred("monitoring", true)
				Sfx.play("dig", 1.4)
				Sfx.play("giggle", 1.15)
			return
	velocity.y = minf(velocity.y + GRAVITY * delta, 900.0)
	match state:
		State.SNEAK:
			velocity.x = facing * speed
			if chase:
				var dx := chase.global_position.x - global_position.x
				if absf(dx) > 12.0 and _state_time > 0.4:
					facing = signf(dx)
			if _cooldown <= 0.0 and is_on_floor() and _sees_player():
				_set_state(State.DIG)
				velocity.x = 0.0
				Sfx.play("dig", 1.2)
		State.DIG:
			velocity.x = 0.0
			if _state_time >= DIG:
				_hole = global_position + Vector2(0, FEET)
				_set_state(State.UNDER)
				_hitbox.set_deferred("monitoring", false)
				return
		State.POP:
			velocity.x = 0.0
			if _state_time > 0.15 and is_on_floor():
				_set_state(State.GIGGLE)
		State.GIGGLE:
			velocity.x = 0.0
			if _state_time >= GIGGLE:
				_set_state(State.SNEAK)
				_cooldown = COOLDOWN + (randf_range(0.2, 1.2) if chase else 0.0)
	move_and_slide()
	if is_on_floor() and state == State.SNEAK:
		var ahead := global_position + Vector2(facing * 10.0, FEET + 8.0)
		if is_on_wall() or (not chase and is_solid.is_valid() and not is_solid.call(ahead)):
			facing = -facing
	# fell out of the level
	if level and global_position.y > level.height * 32 + 64:
		_gone = true
		queue_free()
		return
	_check_skull()


func _check_skull() -> void:
	if state == State.DIG and _state_time > DIG * 0.5:
		return  # mostly underground already
	for body in _hitbox.get_overlapping_bodies():
		if not body.is_in_group("player") or body.dead:
			continue
		if _stompable() and body.is_falling_onto(global_position.y - 4.0):
			body.bounce()
			_knock_out(body)
			return
		body.hurt()


## It can be stomped unless it's on its way up out of its crack.
func _stompable() -> bool:
	return state != State.POP or velocity.y > 0.0


## Flattened by a nearby ground slam (or the dragon's fire), unless it's underground.
func slam_hit() -> void:
	if state in [State.SNEAK, State.GIGGLE, State.POP] or (state == State.DIG and _state_time < DIG * 0.5):
		_knock_out(player if player else self)


## How visible it is: only when the skull is close.
func _update_seen(delta: float) -> void:
	var p := _skull()
	var want := 0.0
	if p and not p.dead:
		var d: float = p.global_position.distance_to(global_position)
		want = clampf((SHOW_DIST - d) / (SHOW_DIST - FULL_DIST), 0.0, 1.0)
	_seen = move_toward(_seen, want, delta * 4.0)


func _skull() -> Node2D:
	if chase:
		return chase
	return player


func _sees_player() -> bool:
	var p := _skull()
	if p == null or p.dead or p.frozen or p.get("unseen"):
		return false
	var see := SEE_CHASE if chase else SEE
	var d: Vector2 = p.global_position - global_position
	return absf(d.x) < see.x and absf(d.y) < see.y and _spot_under_skull() != Vector2.INF


## The ground right under the skull (the top of the first solid cell, up to
## MAX_DROP tiles down), or Vector2.INF if there's none (or it's spikes or lava).
func _spot_under_skull() -> Vector2:
	var p := _skull()
	if p == null or p.dead or not is_solid.is_valid():
		return Vector2.INF
	var x: float = p.global_position.x
	var y := floorf((p.global_position.y + 13.0) / 32.0) * 32.0 + 16.0  # the cell of the skull's feet
	for i in MAX_DROP + 1:
		var c := Vector2(x, y + i * 32.0)
		if is_solid.call(c):
			if i == 0 or is_solid.call(c - Vector2(0, 32)):
				return Vector2.INF  # the skull is inside a wall?
			if level and level.has_method("tile_at") and level.tile_at(c - Vector2(0, 32)) in UNSAFE:
				return Vector2.INF
			return Vector2(x, c.y - 16.0)
	return Vector2.INF


## The crack opens at `ground` (where its feet will be).
func _come_up_at(ground: Vector2) -> void:
	global_position = ground - Vector2(0, FEET)
	reset_physics_interpolation()
	velocity = Vector2.ZERO
	var p := _skull()
	if p:
		var dx: float = p.global_position.x - global_position.x
		if absf(dx) > 2.0:
			facing = signf(dx)
	_set_state(State.WARN)
	Sfx.play("dig", 0.8)


## Stomped (or slammed): off it flies.
func _knock_out(p: Node2D) -> void:
	_set_state(State.DEAD)
	_spin = signf(global_position.x - p.global_position.x + 0.01)
	velocity = Vector2(_spin * 260.0, -380.0)
	_hitbox.set_deferred("monitoring", false)
	collision_mask = 0
	Sfx.play("squeak", randf_range(0.95, 1.1))
	Sfx.play("stomp", 1.3)
	if not _gone:
		_gone = true
		defeated.emit()


func is_down() -> bool:
	return state == State.DEAD


## THE HORDE (and Ben's call): climbs out of a crack in the ground, facing `dir`.
func rise_up(dir: float) -> void:
	facing = dir
	_cooldown = 1.2
	_set_state(State.WARN)
	if is_inside_tree():
		_hitbox.set_deferred("monitoring", false)
	else:
		ready.connect(func(): _hitbox.monitoring = false, CONNECT_ONE_SHOT)


## THE HORDE: vanishes in a puff without counting as a kill.
func poof() -> void:
	if _gone:
		return
	_gone = true
	set_physics_process(false)
	_hitbox.set_deferred("monitoring", false)
	var tw := create_tween()
	tw.tween_property(self, "modulate:a", 0.0, 0.25)
	tw.tween_callback(queue_free)


func _draw() -> void:
	var feet := Vector2(0, FEET)
	match state:
		State.UNDER:
			return
		State.WARN:
			# a crack under the skull, shaking, with two eyes peeking out at the end
			var k := _state_time / WARN
			var j := sin(_t * 60.0) * 1.5 * k
			_crack(feet + Vector2(j, 0), 0.7 + k * 0.3, 1.0)
			_dirt(feet, 1.0, 1.0)
			if k > 0.55:
				var e := (k - 0.55) / 0.45
				var eyes := feet + Vector2(0, 1.0 - e * 5.0)
				for s in [-1.0, 1.0]:
					draw_circle(eyes + Vector2(s * 3.5, 0), 2.2, Color("ffe14a"))
					draw_line(eyes + Vector2(s * 3.5, -1.4), eyes + Vector2(s * 3.5, 1.4), Color("1a1010"), 1.0)
			return
		State.DIG:
			var k := _state_time / DIG
			draw_set_transform(feet * k, 0.0, Vector2(1.0, 1.0 - k))
			draw_gremlin(self, Vector2.ZERO, facing, _t, 3, _seen)
			draw_set_transform(Vector2.ZERO)
			_crack(feet, minf(1.0, k * 2.0) * _seen)
			_dirt(feet, _seen)
			return
	var pose := 0
	if state == State.POP:
		pose = 2
	elif state == State.GIGGLE or state == State.DEAD:
		pose = 1
	var a := 1.0 if state == State.DEAD else _seen
	if state == State.POP:
		# the hole it came out of
		_crack(_hole - global_position, 1.0 - minf(1.0, _state_time * 2.0))
	draw_gremlin(self, Vector2.ZERO, facing, _t, pose, a)
	draw_set_transform(Vector2.ZERO)


## A dark crack in the ground with bits of rubble (wider and brighter while
## it warns that the gremlin is coming up: `wide` 0 … 1).
func _crack(feet: Vector2, a: float, wide: float = 0.0) -> void:
	if a <= 0.0:
		return
	var w := 1.0 + wide * 0.7
	var dark := Color(0.06, 0.04, 0.05, a)
	var dirt := Color(Color("6a5036").lightened(wide * 0.25), a)
	if wide > 0.0:
		draw_rect(Rect2(feet + Vector2(-22 * w, -2), Vector2(44 * w, 4)), Color(Color("ffe14a"), 0.25 * a * wide))
	draw_colored_polygon(PackedVector2Array([feet + Vector2(-13 * w, 1), feet + Vector2(-7 * w, -3 - 3 * wide),
		feet + Vector2(0, -4 - 4 * wide), feet + Vector2(8 * w, -3 - 3 * wide), feet + Vector2(13 * w, 1)]), dirt)
	draw_colored_polygon(PackedVector2Array([feet + Vector2(-8 * w, 0), feet + Vector2(-3 * w, -2), feet + Vector2(4 * w, -2),
		feet + Vector2(8 * w, 0)]), dark)
	draw_line(feet + Vector2(-8 * w, 0), feet + Vector2(-16 * w, 2), dark, 2.0)
	draw_line(feet + Vector2(8 * w, 0), feet + Vector2(17 * w, -1), dark, 2.0)


## Bits of dirt jumping up (higher while it warns: `big`).
func _dirt(feet: Vector2, a: float, big: float = 0.0) -> void:
	var n := 4 + int(big * 4.0)
	for i in n:
		var f := fmod(_t * 2.6 + i * 0.29, 1.0)
		var x := (i - (n - 1) * 0.5) * (5.0 + big * 2.0)
		var hgt := 18.0 + big * 22.0
		var p := feet + Vector2(x * (1.0 + f), -f * hgt + f * f * hgt * 0.9)
		var sz := 3.0 + big
		draw_rect(Rect2(p - Vector2(sz, sz) * 0.5, Vector2(sz, sz)), Color(Color("7a5c3c"), a * (1.0 - f)))


## A little gremlin: big bat ears, big yellow eyes, a wide toothy grin and a
## tail. `pose`: 0 scurrying, 1 giggling (arms up), 2 popping up, 3 digging
## (head down). `a` fades it (it's hard to see). Its feet are at c.y + 10.
## Also used for the editor and the picture on the website.
static func draw_gremlin(ci: CanvasItem, c: Vector2, f: float, t: float, pose: int, a: float = 1.0) -> void:
	if a <= 0.01:
		return
	var skin := Color(Color("6e8c7a"), a)
	var dark := Color(Color("44604f"), a)
	var belly := Color(Color("aebc8e"), a)
	var ear_in := Color(Color("c98a8a"), a)
	var eye := Color(Color("ffe14a"), a)
	var black := Color(Color("1a1010"), a)
	var tooth := Color(Color("f4f0d8"), a)
	var step := sin(t * 18.0) if pose == 0 else 0.0
	# legs and clawed feet
	ci.draw_line(c + Vector2(-3, 4), c + Vector2(-4 + step * 2.5, 9), dark, 3.0)
	ci.draw_line(c + Vector2(3, 4), c + Vector2(4 - step * 2.5, 9), dark, 3.0)
	ci.draw_rect(Rect2(c + Vector2(-6 + step * 2.5, 8), Vector2(5, 2)), dark)
	ci.draw_rect(Rect2(c + Vector2(2 - step * 2.5, 8), Vector2(5, 2)), dark)
	# a thin tail with an arrow tip
	var tw := sin(t * 6.0) * 2.0
	var tail := PackedVector2Array([c + Vector2(-f * 5, 4), c + Vector2(-f * 10, 3 + tw), c + Vector2(-f * 13, -2 + tw)])
	ci.draw_polyline(tail, dark, 2.0)
	var tip := c + Vector2(-f * 13, -2 + tw)
	ci.draw_colored_polygon(PackedVector2Array([tip + Vector2(-3, 1), tip + Vector2(0, -4), tip + Vector2(3, 1)]), dark)
	# body
	ci.draw_circle(c + Vector2(0, 2), 6.5, skin)
	ci.draw_circle(c + Vector2(f * 1.0, 3), 4.0, belly)
	# arms
	if pose == 1 or pose == 2:
		var wave := sin(t * 20.0) * 2.0
		for s in [-1.0, 1.0]:
			var hand := c + Vector2(s * 9.0, -9.0 + wave * s)
			ci.draw_line(c + Vector2(s * 4.0, 0), hand, skin, 2.5)
			for k in 3:
				var ang: float = -PI * 0.5 + (k - 1) * 0.45 + s * 0.3
				ci.draw_line(hand, hand + Vector2(cos(ang), sin(ang)) * 3.0, dark, 1.2)
	else:
		var reach := 2.0 if pose == 3 else 0.0
		for s in [-1.0, 1.0]:
			var hand := c + Vector2(f * (5.0 + reach) + s * 2.0, 5.0 + reach)
			ci.draw_line(c + Vector2(s * 4.0, 0), hand, skin, 2.5)
			ci.draw_line(hand, hand + Vector2(f * 2.5, 1.5), dark, 1.2)
	# head (lower and forward while digging)
	var h := c + Vector2(f * 1.0, -6.0)
	if pose == 3:
		h = c + Vector2(f * 4.0, -1.0)
	elif pose == 2:
		h = c + Vector2(0, -8.0)
	# big bat ears
	for s in [-1.0, 1.0]:
		var droop := sin(t * 5.0 + s) * 1.0
		ci.draw_colored_polygon(PackedVector2Array([h + Vector2(s * 4.0, -4.0), h + Vector2(s * 17.0, -9.0 + droop),
			h + Vector2(s * 13.0, -2.0 + droop), h + Vector2(s * 6.0, 1.0)]), skin)
		ci.draw_colored_polygon(PackedVector2Array([h + Vector2(s * 6.0, -3.0), h + Vector2(s * 14.0, -7.0 + droop),
			h + Vector2(s * 11.5, -2.5 + droop), h + Vector2(s * 6.5, -0.5)]), ear_in)
	ci.draw_circle(h, 7.5, skin)
	ci.draw_rect(Rect2(h + Vector2(-5, -7.5), Vector2(10, 2)), dark)
	# big yellow eyes with slit pupils
	for s in [-1.0, 1.0]:
		var e := h + Vector2(s * 3.2 + f * 0.8, -1.5)
		ci.draw_circle(e, 2.8, eye)
		ci.draw_line(e + Vector2(f * 0.6, -2.0), e + Vector2(f * 0.6, 2.0), black, 1.2)
	# a wide grin full of little teeth (wide open while giggling)
	var open := 3.5 if pose == 1 or pose == 2 else 1.6
	var m := h + Vector2(f * 0.5, 3.0)
	ci.draw_colored_polygon(PackedVector2Array([m + Vector2(-4.5, -0.5), m + Vector2(4.5, -0.5),
		m + Vector2(2.5, open), m + Vector2(-2.5, open)]), black)
	for k in 4:
		var tx := -3.6 + k * 2.4
		ci.draw_colored_polygon(PackedVector2Array([m + Vector2(tx - 0.9, -0.5), m + Vector2(tx + 0.9, -0.5),
			m + Vector2(tx, 1.2)]), tooth)
