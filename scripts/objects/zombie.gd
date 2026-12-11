extends CharacterBody2D
## A ZOMBIE (`z` in a level). It shuffles back and forth as fast as a skeleton
## (turning at walls and ledges, and turning round if you stay close behind it).
## When the skull is in front of it, it pulls off its own head and THROWS it
## (zombie_head.gd), aimed at where the skull is right now, so keep moving.
## If the head hits another enemy on the way, that enemy turns into a zombie!
## A new head pops on a moment later.
##
## One stomp (or a slam close by) knocks it down... but not for long: it sinks
## into the ground, and 3 to 5 seconds later it climbs back out (hands first).
##
## In THE HORDE (scripts/horde.gd, `chase` set) it climbs out of a hole first
## (`rise_up`), walks after the skull like a horde skeleton (dropping off ledges,
## hopping up after it), and a stomp knocks it down for good (`defeated`).

signal defeated  # THE HORDE: stomped, slammed or burnt (it stays down)

const ZombieHead = preload("res://scripts/objects/zombie_head.gd")

const SPEED := 55.0  # the same as a skeleton
const GRAVITY := 1800.0
const FEET := 14.0  # from its middle down to its feet
const SEE := Vector2(8.0 * 32.0, 4.0 * 32.0)  # throws at a skull this close in front
const CLOSE := 1.5 * 32.0  # ... but not one right next to it
const WINDUP := 0.55
const HEADLESS := 1.6
const COOLDOWN := 1.2  # after the new head is on
const TURN_AFTER := 1.0
const BEHIND := 6.0 * 32.0
const SINK := 0.45
const DOWN_MIN := 3.0
const DOWN_MAX := 5.0
const RISE := 1.4
const TURN := 0.8  # just turned into a zombie: it can't hurt you yet
const MAX_HOP := 900.0  # THE HORDE: its highest hop after the skull (about 7 tiles)

enum State { WALK, WINDUP, HEADLESS, SINK, DOWN, RISE, TURN }

## Set by the level.
var is_solid: Callable
var player: Node2D
var level: Node
## Just hit by a zombie head: it starts by turning into a zombie.
var turning := false
var facing := -1.0
## THE HORDE: the skull to walk after (null = normal zombie), and how fast.
var chase: Node2D
var speed := SPEED
var _think := 0.0
var _hop := 1.0
var _gone := false  # THE HORDE: knocked down for good, or poofed

var state := State.WALK
var _t := 0.0
var _state_time := 0.0
var _cooldown := 0.6
var _behind := 0.0
var _down_for := 4.0
var _rest := Vector2.ZERO  # where it last stood: it climbs back out there
var _home := Vector2.ZERO
var _head_pop := 0.0
var _hitbox: Area2D


func _ready() -> void:
	add_to_group("zombie")
	collision_layer = 0
	collision_mask = 1
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(18, FEET * 2.0)
	shape.shape = rect
	add_child(shape)

	_hitbox = Area2D.new()
	_hitbox.collision_layer = 0
	_hitbox.collision_mask = 2
	_hitbox.monitorable = false
	var hs := CollisionShape2D.new()
	var hr := RectangleShape2D.new()
	hr.size = Vector2(22, 32)
	hs.shape = hr
	hs.position = Vector2(0, -1)
	_hitbox.add_child(hs)
	add_child(_hitbox)
	_t = fmod(position.x * 0.023, TAU)
	_rest = position
	_home = position
	if turning:
		_set_state(State.TURN)


func _set_state(s: State) -> void:
	state = s
	_state_time = 0.0


func _physics_process(delta: float) -> void:
	_t += delta
	_state_time += delta
	_cooldown -= delta
	_head_pop = maxf(0.0, _head_pop - delta * 4.0)
	queue_redraw()
	match state:
		State.SINK:
			if _state_time >= SINK:
				if chase:
					queue_free()  # THE HORDE: it stays down
					return
				_set_state(State.DOWN)
			return
		State.DOWN:
			if _state_time >= _down_for:
				_rise()
			return
		State.RISE:
			if _state_time >= RISE:
				_set_state(State.WALK)
				_cooldown = 0.8
				Sfx.play("groan", randf_range(0.9, 1.1))
			return
	velocity.y = minf(velocity.y + GRAVITY * delta, 900.0)
	match state:
		State.TURN:
			velocity.x = 0.0
			if _state_time >= TURN:
				_set_state(State.WALK)
		State.WALK:
			velocity.x = facing * speed
			if chase:
				_chase(delta)
			else:
				_look_around(delta)
			if _cooldown <= 0.0 and _sees_player():
				_set_state(State.WINDUP)
				Sfx.play("groan", randf_range(1.0, 1.2))
		State.WINDUP:
			velocity.x = 0.0
			if _state_time >= WINDUP:
				_throw()
		State.HEADLESS:
			velocity.x = facing * speed * 0.6  # stumbling about without its head
			if _state_time >= HEADLESS:
				_set_state(State.WALK)
				_cooldown = COOLDOWN + (randf_range(0.5, 2.0) if chase else 0.0)
				_head_pop = 1.0
				Sfx.play("click", 0.7)
	move_and_slide()
	if is_on_floor():
		_rest = global_position
		if chase:
			if is_on_wall():
				facing = -facing
				_think = randf_range(0.6, 1.2)  # walk away from the wall for a bit
		elif state == State.WALK or state == State.HEADLESS:
			var ahead := global_position + Vector2(facing * 14.0, FEET + 8.0)
			if is_on_wall() or (is_solid.is_valid() and not is_solid.call(ahead)):
				facing = -facing
	# fell out of the level: climb back out at home
	if level and global_position.y > level.height * 32 + 64:
		_rest = _home
		_knock_down(false)
		return
	if state == State.TURN:
		return
	for body in _hitbox.get_overlapping_bodies():
		if body.is_in_group("player") and not body.dead:
			if body.is_falling_onto(global_position.y - 8.0):
				body.bounce()
				_knock_down(true)
				return
			body.hurt()


## THE HORDE: walks at the skull, and hops up after it when it's above.
func _chase(delta: float) -> void:
	_hop -= delta
	if not is_on_floor():
		return
	var d := chase.global_position - global_position
	if _hop <= 0.0 and d.y < -40.0 and absf(d.x) < 160.0:
		velocity.y = -minf(sqrt(2.0 * GRAVITY * (-d.y + 48.0)), MAX_HOP)
		_hop = randf_range(1.2, 2.4)
	_think -= delta
	if _think <= 0.0:
		_think = randf_range(0.3, 0.8)
		if absf(d.x) > 10.0:
			facing = signf(d.x)


## THE HORDE: climbs out of the ground (hand first), facing `dir`.
func rise_up(dir: float) -> void:
	facing = dir
	_set_state(State.RISE)
	_cooldown = 1.0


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


## Turns round when the skull stays close behind it for a while.
func _look_around(delta: float) -> void:
	if player == null or player.dead:
		_behind = 0.0
		return
	var d := player.global_position - global_position
	if signf(d.x) == -facing and absf(d.x) < BEHIND and absf(d.y) < 64.0:
		_behind += delta
		if _behind >= TURN_AFTER:
			facing = -facing
			_behind = 0.0
	else:
		_behind = 0.0


func _sees_player() -> bool:
	if player == null or player.dead or player.get("unseen"):
		return false
	var d := player.global_position - global_position
	return signf(d.x) == facing and absf(d.x) < SEE.x and absf(d.x) > CLOSE and absf(d.y) < SEE.y


## Off comes the head: it flies in an arc to where the skull is right now.
func _throw() -> void:
	_set_state(State.HEADLESS)
	if player == null:
		return
	var h := ZombieHead.new()
	h.position = position + Vector2(facing * 6.0, -12.0)
	h.is_solid = is_solid
	h.level = level
	h.thrower = self
	h.spin = facing
	# a flat, quick throw (so it hits anything standing in the way) that lands
	# where the skull is now
	var d: Vector2 = player.global_position - h.position
	var flight := clampf(absf(d.x) / 420.0, 0.3, 0.9)
	h.velocity = Vector2(d.x / flight, d.y / flight - 0.5 * ZombieHead.GRAVITY * flight)
	get_parent().add_child(h)
	Sfx.play("dash", 0.8)


## Stomped, slammed or burnt: down it goes... for now.
func _knock_down(squish: bool) -> void:
	if state == State.SINK or state == State.DOWN or state == State.RISE:
		return
	_set_state(State.SINK)
	velocity = Vector2.ZERO
	if chase and not _gone:
		_gone = true
		defeated.emit()
	_down_for = randf_range(DOWN_MIN, DOWN_MAX)
	if squish:
		Sfx.play("stomp", 0.9)
	_hitbox.set_deferred("monitoring", false)


## Back out of the ground where it last stood.
func _rise() -> void:
	global_position = _rest
	reset_physics_interpolation()
	velocity = Vector2.ZERO
	_set_state(State.RISE)
	_hitbox.set_deferred("monitoring", true)
	Sfx.play("dig", randf_range(0.9, 1.1))


## Flattened by a nearby ground slam (or the dragon's fire).
func slam_hit() -> void:
	if state == State.WALK or state == State.WINDUP or state == State.HEADLESS:
		_knock_down(true)


func is_down() -> bool:
	return state == State.SINK or state == State.DOWN or state == State.RISE


func _draw() -> void:
	var feet := Vector2(0, FEET)
	match state:
		State.SINK:
			# squashed, then sinking into the ground
			var k := _state_time / SINK
			_mound(feet, minf(1.0, k * 2.0))
			draw_set_transform(feet * k, 0.0, Vector2(1.0 + k * 0.4, 1.0 - k))
			draw_zombie(self, Vector2.ZERO, facing, _t, 0, 1.0, true)
			draw_set_transform(Vector2.ZERO)
			return
		State.DOWN:
			_mound(feet, 1.0)
			# just before it comes back, the dirt starts to shake
			var left := _down_for - _state_time
			if left < 0.8:
				var j := sin(_t * 50.0) * 1.5
				_mound(feet + Vector2(j, 0), 1.0)
			return
		State.RISE:
			var k := _state_time / RISE
			if k < 0.4:
				# a hand pokes out of the dirt, grabbing at the air
				var hk := k / 0.4
				_mound(feet, 1.0)
				var hand := feet + Vector2(facing * 4.0, -hk * 14.0)
				draw_line(feet + Vector2(facing * 4.0, 0), hand, Color("6f9a4a"), 4.0)
				for f in 3:
					var a := -PI * 0.5 + (f - 1) * 0.5 + sin(_t * 14.0 + f) * 0.2
					draw_line(hand, hand + Vector2(cos(a), sin(a)) * 5.0, Color("7fae55"), 2.0)
				_dirt(feet, hk)
				return
			# climbing out: it grows up out of the ground, wobbling
			var ck := (k - 0.4) / 0.6
			draw_set_transform(feet * (1.0 - ck), sin(_t * 20.0) * 0.1 * (1.0 - ck), Vector2(1.0, ck))
			draw_zombie(self, Vector2.ZERO, facing, _t, 2, 1.0, false)
			draw_set_transform(Vector2.ZERO)
			_mound(feet, 1.0 - ck)
			_dirt(feet, 0.5 + ck * 0.5)
			return
		State.TURN:
			# a green swirl as it changes
			var k := _state_time / TURN
			for i in 6:
				var a := i * TAU / 6.0 + _t * 6.0
				draw_circle(Vector2(cos(a) * 16.0, sin(a) * 18.0 - 2.0), 3.0 * (1.0 - k), Color(Color("8cff5a"), 0.7))
			draw_set_transform(Vector2.ZERO, sin(_t * 30.0) * 0.12 * (1.0 - k))
			draw_zombie(self, Vector2.ZERO, facing, _t, 1, 1.0, false)
			draw_set_transform(Vector2.ZERO)
			return
	var pose := 0
	if state == State.WINDUP:
		pose = 1
	elif state == State.HEADLESS:
		pose = 3
	draw_zombie(self, Vector2.ZERO, facing, _t, pose, 1.0 + _head_pop * 0.4, false)


## A little heap of dirt where a zombie went down.
func _mound(feet: Vector2, k: float) -> void:
	if k <= 0.0:
		return
	var dirt := Color("4a3a2a")
	draw_colored_polygon(PackedVector2Array([feet + Vector2(-14, 0), feet + Vector2(-8, -5 * k), feet + Vector2(0, -7 * k),
		feet + Vector2(9, -5 * k), feet + Vector2(14, 0)]), dirt)
	draw_rect(Rect2(feet + Vector2(-5, -4 * k), Vector2(3, 2)), dirt.lightened(0.2))
	draw_rect(Rect2(feet + Vector2(4, -3 * k), Vector2(3, 2)), dirt.lightened(0.2))


## Bits of dirt flying up.
func _dirt(feet: Vector2, k: float) -> void:
	for i in 5:
		var f := fmod(_t * 2.2 + i * 0.37, 1.0)
		var x := (i - 2) * 5.0 + sin(i * 3.1) * 3.0
		var p := feet + Vector2(x * (1.0 + f), -f * 26.0 + f * f * 22.0)
		draw_rect(Rect2(p - Vector2(1.5, 1.5), Vector2(3, 3)), Color(Color("6a5036"), k * (1.0 - f)))


## A shuffling green zombie with its arms out in front. `pose`: 0 walking,
## 1 pulling its head off (arms up), 2 climbing out, 3 headless. `head_scale`
## makes a new head pop on. Also used for the picture on the website.
static func draw_zombie(ci: CanvasItem, c: Vector2, f: float, t: float, pose: int, head_scale: float,
		squashed: bool) -> void:
	var skin := Color("7fae55")
	var skin_dark := Color("557a38")
	var shirt := Color("5a4a78")
	var shirt_dark := Color("3e3258")
	var pants := Color("4a3a2a")
	var step := sin(t * 7.0)
	# legs, one dragging
	ci.draw_line(c + Vector2(-3, 6), c + Vector2(-4 + step * 3.0, 14), pants, 4.0)
	ci.draw_line(c + Vector2(3, 6), c + Vector2(4 - step * 3.0, 14), pants, 4.0)
	ci.draw_rect(Rect2(c + Vector2(-6 + step * 3.0, 12), Vector2(5, 2)), skin_dark)
	ci.draw_rect(Rect2(c + Vector2(2 - step * 3.0, 12), Vector2(5, 2)), skin_dark)
	# the back arm
	var sway := sin(t * 3.0) * 2.0
	var arm_end := c + Vector2(f * 15.0, -3.0 + sway)
	if pose == 1:
		arm_end = c + Vector2(f * 4.0, -20.0)
	ci.draw_line(c + Vector2(-f * 2.0, -4), arm_end + Vector2(-f * 2.0, -2), skin_dark, 4.0)
	# a torn shirt
	var body := PackedVector2Array([c + Vector2(-7, -7), c + Vector2(7, -7), c + Vector2(8, 4), c + Vector2(4, 7),
		c + Vector2(1, 5), c + Vector2(-3, 8), c + Vector2(-8, 5)])
	ci.draw_colored_polygon(body, shirt)
	ci.draw_rect(Rect2(c + Vector2(-7, -7), Vector2(14, 3)), shirt_dark)
	ci.draw_line(c + Vector2(-2, -2), c + Vector2(2, 2), skin_dark, 1.5)  # a tear
	# the front arm
	ci.draw_line(c + Vector2(f * 3.0, -4), arm_end, skin, 4.0)
	ci.draw_circle(arm_end, 2.5, skin)
	# the head
	if pose == 3:
		# just a neck stump
		ci.draw_rect(Rect2(c + Vector2(-3, -10), Vector2(6, 4)), skin_dark)
		ci.draw_rect(Rect2(c + Vector2(-2, -11), Vector2(4, 2)), Color("8a2a2a"))
		return
	var head := c + Vector2(f * 1.5, -14)
	if pose == 1:
		head = c + Vector2(f * 3.0, -20.0 - sin(t * 30.0))
	if squashed:
		head += Vector2(0, 2)
	ZombieHead.draw_head(ci, head, f, head_scale, 0.0)
