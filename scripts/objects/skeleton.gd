extends CharacterBody2D
## A walking skeleton. Jump on its head to defeat it; touching it from
## the side hurts. It turns around at walls and ledges.
## In THE HORDE (scripts/horde.gd) it climbs out of the ground first (`rise_up`)
## and walks after the skull (`chase`), dropping off ledges to get to it and
## hopping up (just high enough, at most about 7 tiles) when the skull is above it.

signal defeated  # stomped, slammed or burnt (not when it just poofs away)

const SPEED := 55.0
const GRAVITY := 1800.0
const RISE_TIME := 0.7
const MAX_HOP := 900.0  # a chasing skeleton's highest hop: about 7 tiles

## Set by the level: returns true if a world position is inside solid ground.
var is_solid: Callable
var speed := SPEED
## THE HORDE: the skull to walk after (null = just walk back and forth).
var chase: Node2D
var _think := 0.0  # a chasing skeleton only looks for the skull now and then
var _hop := 1.0  # seconds until a chasing skeleton may hop again
var _rise := 1.0  # 0 → 1 while climbing out of the ground

var _dir := -1.0
var _t := 0.0
var _dead := false
var _grace := 0.0  # can't hurt the skull yet (just fell off a horse)
var _hitbox: Area2D
## A weird colour (the Skeleton Commander's soldiers, Shadow Realm skeletons):
## tints it and makes it glow a little in the dark. Alpha 0 = a plain skeleton.
var glow := Color(0, 0, 0, 0)


func _ready() -> void:
	add_to_group("zombie_food")
	if glow.a > 0.0:
		modulate = Color(glow.r, glow.g, glow.b).lerp(Color.WHITE, 0.25)
	collision_layer = 0
	collision_mask = 1
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(18, 28)
	shape.shape = rect
	add_child(shape)

	_hitbox = Area2D.new()
	_hitbox.collision_layer = 0
	_hitbox.collision_mask = 2
	_hitbox.monitorable = false
	var hs := CollisionShape2D.new()
	var hr := RectangleShape2D.new()
	hr.size = Vector2(22, 30)
	hs.shape = hr
	_hitbox.add_child(hs)
	add_child(_hitbox)


func _physics_process(delta: float) -> void:
	if _dead:
		return
	_t += delta
	queue_redraw()
	if _rise < 1.0:
		# still climbing out of the ground: can't move, hurt or be hurt
		_rise = minf(1.0, _rise + delta / RISE_TIME)
		return
	_grace -= delta
	velocity.y = minf(velocity.y + GRAVITY * delta, 900.0)
	velocity.x = _dir * speed
	move_and_slide()
	if chase:
		_hop -= delta
	if is_on_floor():
		if chase:
			var up := chase.global_position.y - global_position.y
			if _hop <= 0.0 and up < -40.0 and absf(chase.global_position.x - global_position.x) < 160.0:
				velocity.y = -minf(sqrt(2.0 * GRAVITY * (-up + 48.0)), MAX_HOP)
				_hop = randf_range(1.2, 2.4)
			_think -= delta
			if is_on_wall():
				_dir = -_dir
				_think = randf_range(0.6, 1.2)  # walk away from the wall for a bit
			elif _think <= 0.0:
				_think = randf_range(0.3, 0.8)
				var dx := chase.global_position.x - global_position.x
				if absf(dx) > 10.0:
					_dir = signf(dx)
		else:
			var ahead := global_position + Vector2(_dir * 14.0, 22.0)
			if is_on_wall() or (is_solid.is_valid() and not is_solid.call(ahead)):
				_dir = -_dir
	for body in _hitbox.get_overlapping_bodies():
		if body.is_in_group("player") and not body.dead:
			if body.is_falling_onto(global_position.y - 8.0):
				body.bounce()
				_defeat()
				return
			if _grace <= 0.0:
				body.hurt()


## Light in the Shadow Realm's darkness (scripts/darkness.gd): a coloured one glows.
func light() -> Vector3:
	if glow.a <= 0.0 or _dead:
		return Vector3.ZERO
	return Vector3(global_position.x, global_position.y - 6.0, 46.0)


## A horse rider whose horse was knocked out tumbles off and walks on.
func hop_off(dir: float) -> void:
	_dir = dir
	_grace = 0.6
	velocity.y = -380.0


## THE HORDE: climbs out of the ground, facing `dir`.
func rise_up(dir: float) -> void:
	_dir = dir
	_rise = 0.0


## True while it's climbing out of the ground (it can't be stomped yet).
func is_rising() -> bool:
	return _rise < 1.0


## A zombie's head hit it (zombie_head.gd): can it turn into a zombie now,
## and where is its body (the zombie stands where its feet were).
func can_zombify() -> bool:
	return not _dead and _rise >= 1.0


func zombie_box() -> Rect2:
	return Rect2(global_position + Vector2(-11, -15), Vector2(22, 29))


## Flattened by a nearby ground slam.
func slam_hit() -> void:
	if not _dead and _rise >= 1.0:
		_defeat()


## Vanishes in a puff without counting as a kill (THE HORDE clears the
## skull's respawn spot with this).
func poof() -> void:
	if _dead:
		return
	_dead = true
	set_deferred("collision_mask", 0)
	var tw := create_tween()
	tw.tween_property(self, "modulate:a", 0.0, 0.25)
	tw.tween_callback(queue_free)


func _defeat() -> void:
	_dead = true
	defeated.emit()
	Sfx.play("stomp")
	set_deferred("collision_mask", 0)
	var tw := create_tween()
	tw.tween_property(self, "scale", Vector2(1.4, 0.3), 0.12)
	tw.tween_property(self, "modulate:a", 0.0, 0.25)
	tw.tween_callback(queue_free)


func _draw() -> void:
	if _rise < 1.0:
		# dirt flying up from the hole, and the skeleton coming up out of it
		var dirt := Color("5a4632")
		for i in 5:
			var k := fmod(_rise * 3.0 + i * 0.37, 1.0)
			draw_rect(Rect2(-12 + i * 5.5, 13 - k * 22.0 + k * k * 18.0, 3, 3), Color(dirt, 1.0 - k))
		# growing up from its feet (they stay on the ground), with a wobble
		var r := ease(_rise, 0.6)
		draw_set_transform(Vector2(sin(_t * 30.0) * (1.0 - r) * 2.0, 14.0 * (1.0 - r)), 0.0, Vector2(1.0, r))
		_draw_body(sin(_t * 18.0) * 0.6)
		draw_set_transform(Vector2.ZERO)
		return
	_draw_body(sin(_t * 10.0))


func _draw_body(step: float) -> void:
	var bone := Color("d9d2bf")
	var dark := Color("17121f")
	# legs
	draw_line(Vector2(-3, 6), Vector2(-4 + step * 4, 14), bone, 3.0)
	draw_line(Vector2(3, 6), Vector2(4 - step * 4, 14), bone, 3.0)
	# spine and ribs
	draw_line(Vector2(0, -5), Vector2(0, 6), bone, 3.0)
	for i in 3:
		var y := -3.0 + i * 3.0
		draw_line(Vector2(-6, y), Vector2(6, y), bone, 2.0)
	# arms
	draw_line(Vector2(-6, -4), Vector2(-9 + _dir * 3, 4 + step * 2), bone, 2.0)
	draw_line(Vector2(6, -4), Vector2(9 + _dir * 3, 4 - step * 2), bone, 2.0)
	# head
	var h := Vector2(_dir * 1.5, -11)
	draw_circle(h, 7.5, bone)
	draw_rect(Rect2(h.x - 4.5, h.y + 3, 9, 4), bone)
	draw_circle(h + Vector2(-2.6 + _dir * 1.5, 0), 2.2, dark)
	draw_circle(h + Vector2(2.6 + _dir * 1.5, 0), 2.2, dark)
	draw_circle(h + Vector2(-2.6 + _dir * 1.8, 0), 0.9, Config.COLOR_GOLD)
	draw_circle(h + Vector2(2.6 + _dir * 1.8, 0), 0.9, Config.COLOR_GOLD)
