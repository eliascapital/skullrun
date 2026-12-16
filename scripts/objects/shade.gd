extends Area2D
## A shade (`'` in a level): a little shadow creature of the Shadow Realm. In
## the dark you only see its two red eyes. When the skull comes within WAKE it
## glides after it, straight through walls (slower than you run), and gives
## up past GIVE_UP. It won't go into the light of a lit shadow lamp
## (shadow_lamp.gd), so lamps are safe spots. Touching it hurts; stomp it (or
## slam close by) to pop it, which bounces you up like a watcher. Shades come
## back when the skull respawns.

signal defeated

const WAKE := 7.0 * 32.0
const GIVE_UP := 13.0 * 32.0
const SPEED := 85.0
const HOME_SPEED := 60.0
const RADIUS := 11.0

var player: Node2D
var level: Node2D

var _home := Vector2.ZERO
var _chasing := false
var _vel := Vector2.ZERO
var _t := 0.0
var _dead := false
var _tween: Tween


func _ready() -> void:
	collision_layer = 0
	collision_mask = 2
	monitorable = false
	var shape := CollisionShape2D.new()
	var c := CircleShape2D.new()
	c.radius = RADIUS
	shape.shape = c
	add_child(shape)
	_home = position
	_t = fmod(position.x * 0.019, TAU)
	z_index = 5


func _physics_process(delta: float) -> void:
	if _dead:
		return
	_t += delta
	queue_redraw()
	if player == null or not is_instance_valid(player):
		return
	var to := player.global_position - global_position
	var dist := to.length()
	if player.dead or player.get("unseen"):
		_chasing = false
	elif not _chasing and dist < WAKE:
		_chasing = true
		Sfx.play("vanish", 0.5)
	elif _chasing and dist > GIVE_UP:
		_chasing = false
	var want := Vector2.ZERO
	if _chasing:
		want = to.normalized() * SPEED
	elif position.distance_to(_home) > 4.0:
		want = (_home - position).normalized() * HOME_SPEED
	_vel = _vel.move_toward(want, 240.0 * delta)
	var next := position + _vel * delta
	var lamp := _lamp_at(next)
	if lamp:
		# lamplight pushes it back out
		_vel = (global_position - lamp.global_position).normalized() * SPEED * 0.6
		next = position + _vel * delta
	position = next + Vector2(0, sin(_t * 3.0) * 0.3)

	if not monitoring:
		return
	for body in get_overlapping_bodies():
		if body.is_in_group("player") and not body.dead:
			if body.is_slamming() or body.is_falling_onto(global_position.y - 4.0):
				body.bounce()
				defeat()
				return
			body.hurt()


func _lamp_at(pos: Vector2) -> Node2D:
	for l in get_tree().get_nodes_in_group("shadow_lamp"):
		if l.shines_on(pos):
			return l
	return null


## Light for darkness.gd: just enough to see its eyes.
func light() -> Vector3:
	if _dead:
		return Vector3.ZERO
	return Vector3(global_position.x, global_position.y - 3.0, 30.0 if _chasing else 22.0)


func defeat() -> void:
	if _dead:
		return
	_dead = true
	defeated.emit()
	Sfx.play("stomp", 1.2)
	Sfx.play("vanish", 0.8)
	set_deferred("monitoring", false)
	_tween = create_tween()
	_tween.tween_property(self, "scale", Vector2(1.6, 0.3), 0.1)
	_tween.tween_property(self, "scale", Vector2(0.2, 1.8), 0.14)
	_tween.parallel().tween_property(self, "modulate:a", 0.0, 0.24)
	_tween.tween_callback(hide)


func slam_hit() -> void:
	defeat()


## The skull respawned: back home, and back again if it was popped.
func reset() -> void:
	if _tween:
		_tween.kill()
	_dead = false
	_chasing = false
	_vel = Vector2.ZERO
	position = _home
	reset_physics_interpolation()
	scale = Vector2.ONE
	modulate.a = 1.0
	show()
	set_deferred("monitoring", true)


func _draw() -> void:
	draw_shade(self, Vector2.ZERO, _t, clampf(_vel.x / SPEED, -1.0, 1.0), _chasing)


## A wispy blob of shadow with two red eyes (used by the editor and website too).
static func draw_shade(ci: CanvasItem, c: Vector2, t: float, look: float, angry: bool) -> void:
	var body := Color("0a0410")
	var edge := Color("3a1a5a")
	var pts := PackedVector2Array()
	for k in 14:
		var a := PI + PI * k / 13.0
		pts.append(c + Vector2(cos(a) * 13.0, sin(a) * 13.0 - 2.0))
	for k in 5:
		var x := 13.0 - k * 6.5
		pts.append(c + Vector2(x, 9.0 + (5.0 if k % 2 == 1 else 0.0) + sin(t * 6.0 + k) * 2.0))
	ci.draw_colored_polygon(pts, edge)
	for i in pts.size():
		pts[i] = c + (pts[i] - c) * 0.82
	ci.draw_colored_polygon(pts, body)
	var eye := Color("ff3b5c") if angry else Color("d0304e")
	var e := c + Vector2(look * 3.0, -4.0)
	ci.draw_colored_polygon(PackedVector2Array([e + Vector2(-8, -2), e + Vector2(-2, 0), e + Vector2(-7, 2)]), eye)
	ci.draw_colored_polygon(PackedVector2Array([e + Vector2(8, -2), e + Vector2(2, 0), e + Vector2(7, 2)]), eye)
