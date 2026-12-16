extends CharacterBody2D
## A SKELETON HORSE RIDER (`k` in a level): one of the Reaper's riders, on a
## big dark horse with a ghostly mane. The horse trots back and forth (turning
## at walls and ledges, and turning round when the skull sneaks up behind it).
## When the skull is close in front, the rider lifts his FLAMING SWORD (it
## blazes up), then swings it down in front of the horse. While the sword is
## up you can still jump on the horse's head... or back off until he's swung.
##
## Landing on the horse's head (anywhere on its front half: the rider sits on
## its back, so there's lots of room) knocks the horse out, and the rider
## tumbles off and walks on as a normal skeleton (no sword). Landing on the
## rider just bounces you off. The horse is far too big for a ground slam:
## slamming onto it only bounces you off, and a slam nearby does nothing.

const Shapes = preload("res://scripts/shapes.gd")
const Skeleton = preload("res://scripts/objects/skeleton.gd")

const TROT_SPEED := 60.0
const GRAVITY := 1800.0
const SEE := 2.6 * 32.0  # lifts the sword when the skull is this close in front
const WINDUP := 0.6
const SWING := 0.18
const REST := 0.5
const COOLDOWN := 0.6
const TURN_AFTER := 0.9  # turns round when the skull is close behind it this long
const BEHIND := 5.0 * 32.0
const BOUNCE_GRACE := 0.3
const BODY := Vector2(68, 44)  # what bumps into walls; the feet are at y = 22
# the sword's angle (0 = pointing straight ahead, negative = up)
const SWORD_REST := -1.05
const SWORD_UP := -2.2  # raised up behind his head
const SWORD_DOWN := 0.5  # swung down in front of the horse
const SWORD_LEN := 74.0
const SWORD_HIT := 18.0  # how close to the blade hurts

enum State { TROT, WINDUP, SWING, REST, DOWN }

## Set by the level.
var is_solid: Callable
var player: Node2D

var state := State.TROT
var _dir := -1.0
var _t := 0.0
var _gait := 0.0
var _state_time := 0.0
var _cooldown := 0.0
var _behind := 0.0
var _grace := 0.0
var _wobble := 0.0  # the rider wobbles when the skull bounces off him
var _sword := SWORD_REST
var _fire := 0.0  # 0 … 1: how hard the sword is blazing
var _hitbox: Area2D


func _ready() -> void:
	add_to_group("zombie_food")
	collision_layer = 0
	collision_mask = 1
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = BODY
	shape.shape = rect
	add_child(shape)

	_hitbox = Area2D.new()
	_hitbox.collision_layer = 0
	_hitbox.collision_mask = 2
	_hitbox.monitorable = false
	var hs := CollisionShape2D.new()
	var hr := RectangleShape2D.new()
	hr.size = Vector2(78, 70)  # the horse, its head and the rider on its back
	hs.shape = hr
	hs.position = Vector2(0, -13)
	_hitbox.add_child(hs)
	add_child(_hitbox)
	_t = fmod(position.x * 0.019, TAU)


func _set_state(s: State) -> void:
	state = s
	_state_time = 0.0


func _physics_process(delta: float) -> void:
	_t += delta
	_state_time += delta
	_cooldown -= delta
	_grace -= delta
	_wobble = maxf(0.0, _wobble - delta * 3.0)
	if state == State.DOWN:
		return
	velocity.y = minf(velocity.y + GRAVITY * delta, 900.0)
	match state:
		State.TROT:
			velocity.x = _dir * TROT_SPEED
			_sword = move_toward(_sword, SWORD_REST, delta * 4.0)
			_fire = move_toward(_fire, 0.0, delta * 2.0)
			if _cooldown <= 0.0 and _sees_player():
				_set_state(State.WINDUP)
				Sfx.play("neigh", 1.1)
				Sfx.play("flame", 1.4)
			elif _is_behind():
				_behind += delta
				if _behind > TURN_AFTER:
					_dir = -_dir
					_behind = 0.0
			else:
				_behind = 0.0
		State.WINDUP:
			velocity.x = 0.0
			var k := clampf(_state_time / WINDUP, 0.0, 1.0)
			_sword = lerpf(SWORD_REST, SWORD_UP, 1.0 - (1.0 - k) * (1.0 - k))
			_fire = k
			if _state_time > WINDUP:
				_set_state(State.SWING)
				Sfx.play("dash", 0.7)
				Sfx.play("flame", 0.9)
		State.SWING:
			velocity.x = 0.0
			var before := _sword
			_sword = lerpf(SWORD_UP, SWORD_DOWN, clampf(_state_time / SWING, 0.0, 1.0))
			_sword_hits(before, _sword)
			if _state_time > SWING:
				_set_state(State.REST)
		State.REST:
			velocity.x = 0.0
			_fire = move_toward(_fire, 0.3, delta * 2.0)
			if _state_time > REST:
				_cooldown = COOLDOWN
				_set_state(State.TROT)
	move_and_slide()
	_gait += absf(get_real_velocity().x) * delta * 0.09
	if is_on_floor() and state == State.TROT:
		var ahead := global_position + Vector2(_dir * (BODY.x * 0.5 + 4.0), BODY.y * 0.5 + 6.0)
		if is_on_wall() or (is_solid.is_valid() and not is_solid.call(ahead)):
			_dir = -_dir
	queue_redraw()
	_check_player()


func _sees_player() -> bool:
	if player == null or player.dead or player.get("unseen"):
		return false
	var d := player.global_position - global_position
	return signf(d.x) == _dir and absf(d.x) < SEE and d.y > -120.0 and d.y < 60.0


func _is_behind() -> bool:
	if player == null or player.dead:
		return false
	var d := player.global_position - global_position
	return signf(d.x) == -_dir and absf(d.x) < BEHIND and absf(d.y) < 64.0


## Where the rider's hand holds the sword (the horse's local space).
static func sword_hand(facing: float, angle: float) -> Vector2:
	var shoulder := Vector2(-facing * 5.0, -32.0)
	return shoulder + Vector2(facing * cos(angle), sin(angle)) * 10.0


## The blade sweeps from `a0` to `a1` this frame: does it touch the skull?
func _sword_hits(a0: float, a1: float) -> void:
	if player == null or player.dead:
		return
	var p := player.global_position - global_position
	for i in 4:
		var a := lerpf(a0, a1, (i + 1) / 4.0)
		var hand := sword_hand(_dir, a)
		var tip := hand + Vector2(_dir * cos(a), sin(a)) * SWORD_LEN
		var closest := Geometry2D.get_closest_point_to_segment(p, hand, tip)
		if closest.distance_to(p) < SWORD_HIT:
			player.hurt()
			return


func _check_player() -> void:
	for body in _hitbox.get_overlapping_bodies():
		if not body.is_in_group("player") or body.dead:
			continue
		var d: Vector2 = body.global_position - global_position
		if body.is_falling_onto(global_position.y - 20.0):
			if d.x * _dir > -6.0:
				# the horse's head (its whole front half counts)
				if body.is_slamming():
					# far too big to slam: you just bounce off
					body.bounce()
					_grace = BOUNCE_GRACE
					Sfx.play("bounce", 0.6)
					Sfx.play("neigh", 1.3)
				else:
					body.bounce()
					_knock_out()
					return
			else:
				# the rider on its back: boing
				body.bounce()
				_grace = BOUNCE_GRACE
				_wobble = 1.0
				Sfx.play("bounce", 0.9)
		elif _grace <= 0.0:
			body.hurt()


## A zombie's head hit it (zombie_head.gd): can it turn into a zombie now,
## and where is its body (the zombie stands where its feet were).
func can_zombify() -> bool:
	return state != State.DOWN


func zombie_box() -> Rect2:
	return Rect2(global_position + Vector2(-36, -48), Vector2(72, 70))


## The horse is down! It fades away and the rider tumbles off, walking on as a
## normal skeleton (which can be stomped or slammed like any other).
func _knock_out() -> void:
	_set_state(State.DOWN)
	Sfx.play("stomp", 0.8)
	Sfx.play("neigh", 0.8)
	_hitbox.set_deferred("monitoring", false)
	set_deferred("collision_mask", 0)
	var sk := Skeleton.new()
	sk.is_solid = is_solid
	sk.position = position + Vector2(-_dir * 6.0, -6.0)
	get_parent().add_child(sk)
	sk.hop_off(-_dir)
	var tw := create_tween()
	tw.tween_property(self, "modulate:a", 0.0, 0.45)
	tw.tween_callback(queue_free)


## Light in the Shadow Realm's darkness (scripts/darkness.gd): the flaming sword.
func light() -> Vector3:
	return Vector3(global_position.x, global_position.y - 30.0, 70.0 + _fire * 50.0)


func _draw() -> void:
	if state == State.DOWN:
		# the horse topples over as it fades (the rider has hopped off)
		var k := clampf(_state_time / 0.3, 0.0, 1.0)
		draw_set_transform(Vector2(0, k * 10.0), -_dir * k * 0.5, Vector2(1.0, 1.0 - k * 0.3))
		draw_rider(self, _dir, _gait, 0.0, false, _t, 0.0)
		draw_set_transform(Vector2.ZERO)
		return
	# the horse lifts its front legs a little while the sword goes up
	var rear := 0.0
	if state == State.WINDUP:
		rear = clampf(_state_time / WINDUP, 0.0, 1.0) * 0.4
	elif state == State.SWING:
		rear = 0.4 * (1.0 - clampf(_state_time / SWING, 0.0, 1.0))
	var shake := Vector2(sin(_t * 60.0) * 1.2, 0) if state == State.WINDUP else Vector2.ZERO
	draw_set_transform(shake, 0.0, Vector2.ONE)
	draw_rider(self, _dir, _gait, rear, true, _t, _wobble, _sword, _fire)
	draw_set_transform(Vector2.ZERO)
	# a trail of fire behind the blade as it swings
	if state == State.SWING or (state == State.REST and _state_time < 0.25):
		var fade := 1.0 if state == State.SWING else 1.0 - _state_time / 0.25
		var a0 := SWORD_UP
		var a1 := _sword
		var pts := PackedVector2Array()
		for i in 9:
			var a := lerpf(a0, a1, i / 8.0)
			var hand := sword_hand(_dir, a)
			pts.append(hand + Vector2(_dir * cos(a), sin(a)) * (SWORD_LEN + 4.0))
		for i in 9:
			var a := lerpf(a1, a0, i / 8.0)
			var hand := sword_hand(_dir, a)
			pts.append(hand + Vector2(_dir * cos(a), sin(a)) * (SWORD_LEN * 0.55))
		draw_colored_polygon(pts, Color(1.0, 0.55, 0.15, 0.35 * fade))


## Also used for the picture on the website. `gait` moves the legs, `rear`
## 0 … 1 lifts the front legs, `wobble` 0 … 1 squashes the rider. The hooves
## are at y = 22.
static func draw_rider(ci: CanvasItem, facing: float, gait: float, rear: float, rider: bool, t: float,
		wobble: float = 0.0, sword: float = SWORD_REST, fire: float = 0.0) -> void:
	var f := facing
	var coat := Color("2c2436")
	var coat_dark := Color("1c1724")
	var coat_light := Color("463a56")
	var mask := Color("ddd3bd")
	var flame := Color("9dff8a")
	var flame_dark := Color("3fbf6a")
	var bone := Color("e6dcc4")
	var shade := bone.darkened(0.25)
	var dark := Color("14101c")
	var red := Color("c0303a")
	var iron := Color("6e6a82")
	var leather := Color("7a3a2a")
	var bob := sin(gait * 2.0) * 1.5
	var o := Vector2(0, bob)
	# the ghostly flame tail
	for k in 3:
		var wave := sin(t * 9.0 + k * 1.7) * 3.0
		var root := o + Vector2(-f * 22.0, -8.0 + k * 2.0)
		ci.draw_colored_polygon(PackedVector2Array([root + Vector2(0, -4), root + Vector2(-f * (14.0 + k * 3.0), 4.0 + wave),
			root + Vector2(-f * 6.0, 12.0 - k * 2.0), root + Vector2(0, 4)]), flame_dark if k == 1 else flame)
	# legs: the far pair first (darker), then the near pair
	for pass_i in 2:
		var col := coat_dark if pass_i == 0 else coat
		var ph := 0.0 if pass_i == 0 else PI
		for end in [-1.0, 1.0]:
			var hip := o + Vector2(end * f * 15.0 + (-2.0 if pass_i == 0 else 2.0) * f, 4.0)
			var swing := sin(gait + ph + (0.0 if end > 0.0 else 1.3))
			var knee := hip + Vector2(f * swing * 5.0, 9.0)
			var hoof := Vector2(hip.x + f * swing * 7.0, 20.0)
			if end > 0.0 and rear > 0.0:
				# front legs kick up in the air
				knee = knee.lerp(hip + Vector2(f * 9.0, 2.0), rear)
				hoof = hoof.lerp(hip + Vector2(f * 8.0, 12.0), rear)
			ci.draw_line(hip, knee, col, 6.0)
			ci.draw_line(knee, hoof, col, 4.5)
			ci.draw_rect(Rect2(hoof.x - 3.5, hoof.y - 1, 7, 3), mask.darkened(0.4))
	# the body
	_oval(ci, o + Vector2(0, -3), 24.0, 11.0, coat)
	_oval(ci, o + Vector2(f * 2.0, -7), 18.0, 5.0, coat_light)
	# neck and head
	var neck := PackedVector2Array([o + Vector2(f * 10.0, -10), o + Vector2(f * 22.0, -2),
		o + Vector2(f * 32.0, -22), o + Vector2(f * 23.0, -31)])
	ci.draw_colored_polygon(neck, coat)
	var head := o + Vector2(f * 31.0, -28)
	ci.draw_colored_polygon(PackedVector2Array([head + Vector2(-f * 9.0, -6), head + Vector2(f * 1.0, -9),
		head + Vector2(f * 13.0, 3), head + Vector2(f * 11.0, 8), head + Vector2(f * 1.0, 6), head + Vector2(-f * 7.0, 3)]), coat)
	# a bony face mask
	ci.draw_colored_polygon(PackedVector2Array([head + Vector2(-f * 3.0, -7), head + Vector2(f * 2.0, -8),
		head + Vector2(f * 12.0, 3), head + Vector2(f * 9.0, 6), head + Vector2(f * 3.0, 2)]), mask)
	Shapes.disc(ci, head + Vector2(f * 10.0, 4), 1.4, dark)  # nostril
	# ears
	for k in 2:
		var e := head + Vector2(-f * (5.0 + k * 3.0), -6)
		ci.draw_colored_polygon(PackedVector2Array([e + Vector2(-2, 1), e + Vector2(-f * 2.0, -9), e + Vector2(f * 3.0, 0)]),
			coat_dark if k == 1 else coat)
	# a glowing red eye
	var eye := head + Vector2(f * 1.0, -2)
	Shapes.disc(ci, eye, 3.0, dark)
	Shapes.disc(ci, eye + Vector2(f * 0.6, 0), 1.6, Color("ff4a4a"))
	# the ghostly flame mane along the neck
	for k in 5:
		var a := float(k) / 4.0
		var root := o + Vector2(f * (12.0 + a * 12.0), -12.0 - a * 19.0)
		var flick := sin(t * 11.0 + k * 1.9) * 2.5
		ci.draw_colored_polygon(PackedVector2Array([root + Vector2(f * 4.0, 0), root + Vector2(-f * (11.0 - a * 3.0), -2.0 + flick),
			root + Vector2(-f * 1.0, 5.0)]), flame if k % 2 == 0 else flame_dark)
	# reins and saddle
	ci.draw_rect(Rect2(o.x - f * 8.0 - 11.0, o.y - 15.0, 22, 5), leather)
	ci.draw_rect(Rect2(o.x - f * 6.0 - 3.0, o.y - 10.0, 6, 9), leather.darkened(0.2))
	if not rider:
		return
	# the rider: a skeleton sitting on the horse's back
	var sq := wobble * 4.0
	var hip := o + Vector2(-f * 9.0, -15)
	var knee := hip + Vector2(f * 9.0, 2)
	var foot := knee + Vector2(-f * 1.0, 11)
	ci.draw_line(hip, knee, bone, 3.5)
	ci.draw_line(knee, foot, bone, 3.0)
	ci.draw_rect(Rect2(foot.x - 3.0, foot.y - 1.0, 7, 3), iron)
	var chest := hip + Vector2(0, -11 + sq)
	ci.draw_line(hip, chest + Vector2(0, -4), shade, 3.0)
	for k in 3:
		var y := chest.y - 3.0 + k * 3.5
		ci.draw_line(Vector2(chest.x - 6, y), Vector2(chest.x + 6, y), bone, 2.0)
	# one hand holds the reins out to the horse's neck
	var hand := chest + Vector2(f * 15.0, 5)
	ci.draw_line(chest + Vector2(-f * 4.0, -4), hand, shade, 2.5)
	ci.draw_line(hand, o + Vector2(f * 26.0, -26), leather, 1.5)
	# skull with a helmet and red plume
	var head2 := chest + Vector2(f * 1.0, -11 + sq * 0.5)
	Shapes.disc(ci, head2, 8.0, bone)
	ci.draw_rect(Rect2(head2.x - 5, head2.y + 3, 10, 5), bone)
	for s in [-1.0, 1.0]:
		Shapes.disc(ci, head2 + Vector2(s * 3.2 + f * 1.5, 1), 2.4, dark)
		Shapes.disc(ci, head2 + Vector2(s * 3.2 + f * 1.8, 1), 1.0, red)
	ci.draw_colored_polygon(PackedVector2Array([head2 + Vector2(-10, -1), head2 + Vector2(-9, -7),
		head2 + Vector2(0, -11), head2 + Vector2(9, -7), head2 + Vector2(10, -1)]), iron)
	var plume := head2 + Vector2(0, -10)
	ci.draw_colored_polygon(PackedVector2Array([plume + Vector2(-2, 0), plume + Vector2(-f * 4.0, -8),
		plume + Vector2(-f * 14.0, -4 + sin(t * 8.0) * 1.5), plume + Vector2(-f * 8.0, 1), plume + Vector2(2, 0)]), red)
	# the other hand holds up his FLAMING SWORD
	var dir := Vector2(f * cos(sword), sin(sword))
	var side := Vector2(-dir.y, dir.x)
	var grip := sword_hand(f, sword) + o
	ci.draw_line(o + Vector2(-f * 5.0, -32) + Vector2(0, sq), grip, bone, 2.5)
	var tip := grip + dir * SWORD_LEN
	# flames licking up off the blade (bigger when it blazes up)
	var n := side if side.y < 0.0 else -side
	var flame_size := 5.0 + fire * 8.0
	for k in 6:
		var a := (k + 1.0) / 7.0
		var at := grip + dir * (SWORD_LEN * (0.25 + a * 0.75))
		var lick := sin(t * 14.0 + k * 2.1) * 2.5
		var tipf := at + n * flame_size * (0.7 + 0.4 * sin(t * 9.0 + k)) + Vector2(lick, -absf(lick))
		var w := dir * (3.0 + fire * 1.5)
		ci.draw_colored_polygon(PackedVector2Array([at - w, tipf, at + w]),
			Color("ff7a1f") if k % 2 == 0 else Color("ffc93e"))
	ci.draw_line(grip + dir * 6.0, tip, Color("ffe7b0") if fire > 0.5 else Color("c8ccd8"), 4.0)
	ci.draw_line(grip + dir * 6.0, tip, Color("fff6dc"), 1.5)
	ci.draw_line(grip + side * 6.0, grip - side * 6.0, Color("ffd166"), 3.0)  # the cross-guard
	ci.draw_line(grip - dir * 4.0, grip + dir * 2.0, Color("7a5236"), 3.0)  # the handle
	Shapes.disc(ci, tip, 2.0 + fire * 2.5, Color(1.0, 0.85, 0.4, 0.9))
	Shapes.disc(ci, grip, 3.0, bone)


static func _oval(ci: CanvasItem, c: Vector2, rx: float, ry: float, col: Color) -> void:
	var pts := PackedVector2Array()
	for i in 14:
		var a := TAU * i / 14.0
		pts.append(c + Vector2(cos(a) * rx, sin(a) * ry))
	ci.draw_colored_polygon(pts, col)
