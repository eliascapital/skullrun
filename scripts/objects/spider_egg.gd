extends Area2D
## A SPIDER EGG (`0` in a level, or laid by King Goliath): a lumpy white egg
## sac stuck to the ground. When the skull comes within WAKE tiles (or as soon
## as King Goliath lays it), it starts to wobble, and HATCH seconds later a
## black widow (black_widow.gd) bursts out. Jump on it (or slam close by)
## before then to pop it.
##
## An egg in the map comes back when the skull respawns (and its widow goes);
## a laid egg (`laid`) is gone for good once it pops or hatches.

signal defeated  # popped by the skull

const BlackWidow = preload("res://scripts/objects/black_widow.gd")

const HATCH := 2.0
const WAKE := 5.0 * 32.0
const RADIUS := 11.0
const DRAW_SCALE := 1.4  # drawn bigger than draw_egg's own size, growing up from its bottom

var is_solid: Callable
var level: Node2D
var player: Node2D
var laid := false
var _timer := -1.0  # counting down to hatching (-1 = not yet)
var _t := 0.0
var _gone := false
var _widow: Node2D
var _fall := 0.0  # a laid egg drops to the ground first


func _ready() -> void:
	add_to_group("egg")
	collision_layer = 0
	collision_mask = 2
	monitorable = false
	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = RADIUS + 2.0
	shape.shape = circle
	add_child(shape)
	_t = fmod(position.x * 0.07, TAU)
	if laid:
		_timer = HATCH


func _physics_process(delta: float) -> void:
	_t += delta
	if _gone:
		return
	queue_redraw()
	if laid and is_solid.is_valid() and not is_solid.call(position + Vector2(0, RADIUS + 2.0)):
		# falling from King Goliath down to the ground
		_fall = minf(_fall + 1800.0 * delta, 700.0)
		position.y += _fall * delta
		if is_solid.call(position + Vector2(0, RADIUS + 2.0)):
			position.y = floorf((position.y + RADIUS + 2.0) / 32.0) * 32.0 - RADIUS + 1.0
	if _timer < 0.0:
		if player and not player.dead and player.global_position.distance_to(global_position) < WAKE:
			_timer = HATCH
	else:
		_timer -= delta
		if _timer <= 0.0:
			_hatch()
			return
	for body in get_overlapping_bodies():
		if body.is_in_group("player") and not body.dead:
			if body.is_falling_onto(global_position.y + 4.0) or body.is_slamming():
				if not body.is_slamming():
					body.bounce()
				pop()
				return


## Squished!
func pop() -> void:
	if _gone:
		return
	_gone = true
	defeated.emit()
	Sfx.play("splat", 1.5)
	_hide()


## Popped by a ground slam close by.
func slam_hit() -> void:
	pop()


func _hatch() -> void:
	_gone = true
	Sfx.play("hatch", randf_range(0.9, 1.1))
	var w := BlackWidow.new()
	w.position = position + Vector2(0, RADIUS - BlackWidow.FEET)
	w.is_solid = is_solid
	w.level = level
	w.player = player
	w.hatched = true
	if is_in_group("boss_projectile"):
		w.add_to_group("boss_projectile")
	if player:
		w.facing = signf(player.global_position.x - position.x + 0.01)
	get_parent().add_child(w)
	if player and player.has_signal("respawned"):
		player.respawned.connect(w.reset)
	_widow = w
	_hide()


func _hide() -> void:
	visible = false
	set_deferred("monitoring", false)
	if laid:
		queue_free()


## Respawn: an egg from the map is back, unhatched.
func reset() -> void:
	if laid:
		queue_free()
		return
	_gone = false
	_timer = -1.0
	visible = true
	set_deferred("monitoring", true)


func _draw() -> void:
	var wob := 0.0
	var crack := 0.0
	if _timer >= 0.0:
		var k := 1.0 - _timer / HATCH  # 0 → 1 as it gets ready to hatch
		wob = sin(_t * (14.0 + k * 26.0)) * (0.05 + k * 0.18)
		crack = k
	draw_set_transform(Vector2(0, RADIUS * (1.0 - DRAW_SCALE)), 0.0, Vector2(DRAW_SCALE, DRAW_SCALE))
	draw_egg(self, Vector2.ZERO, wob, crack, _t)
	draw_set_transform(Vector2.ZERO)


## A spider egg sac around `c` (bottom at y = RADIUS). `crack` 0 → 1 as it's
## about to hatch (cracks and a shadow of the widow inside). Also used by the
## editor and the website.
static func draw_egg(ci: CanvasItem, c: Vector2, wobble: float = 0.0, crack: float = 0.0, t: float = 0.0) -> void:
	var xf := Transform2D(wobble, c + Vector2(0, RADIUS)) * Transform2D(0.0, Vector2(0, -RADIUS))
	var shell := Color("ece6f2")
	var shade := Color("b9aec8")
	# silk holding it to the ground
	for s in [-1.0, 1.0]:
		ci.draw_line(c + Vector2(s * 6.0, RADIUS - 3.0), c + Vector2(s * 15.0, RADIUS), Color(1, 1, 1, 0.6), 1.0)
	var pts := PackedVector2Array()
	var inner := PackedVector2Array()
	for i in 20:
		var a := i * TAU / 20.0
		var r := Vector2(cos(a) * 9.5, sin(a) * 11.0)
		r *= 1.0 + 0.06 * sin(a * 5.0 + 1.0)
		pts.append(xf * r)
		inner.append(xf * (r * 0.86 + Vector2(-1.2, -1.2)))
	ci.draw_colored_polygon(pts, shade)
	ci.draw_colored_polygon(inner, shell)
	if crack > 0.0:
		# a dark widow shape inside and the red of its hourglass
		ci.draw_circle(xf * Vector2(0, 2), 4.0 + crack * 2.0, Color(0.1, 0.08, 0.12, 0.35 * crack))
		if crack > 0.4:
			ci.draw_circle(xf * Vector2(0, 2), 1.6, Color(1.0, 0.2, 0.25, (crack - 0.4) * 1.5))
		var cr := Color(0.25, 0.2, 0.3, minf(1.0, crack * 1.5))
		ci.draw_polyline(xf * PackedVector2Array([Vector2(-6, -6), Vector2(-2, -2), Vector2(-4, 2), Vector2(0, 6)]), cr, 1.2)
		if crack > 0.5:
			ci.draw_polyline(xf * PackedVector2Array([Vector2(6, -4), Vector2(2, 0), Vector2(5, 4)]), cr, 1.2)
	# a strand of silk wound round it
	ci.draw_line(xf * Vector2(-9, -2), xf * Vector2(9, 3), Color(1, 1, 1, 0.5), 1.0)
	ci.draw_line(xf * Vector2(-8, 5), xf * Vector2(8, -6), Color(1, 1, 1, 0.4), 1.0)
	ci.draw_circle(xf * Vector2(-3.5, -5), 2.0, Color(1, 1, 1, 0.8))
