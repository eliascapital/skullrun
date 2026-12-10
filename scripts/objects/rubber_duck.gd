extends AnimatableBody2D
## A giant RUBBER DUCK (`w` in a level, put on sludge `~`): the raft of Ben's
## big drain (level 60). It bobs at home until the skull lands on its back,
## then the current carries it right at SPEED. When it bumps into something
## (ground ahead in the sludge row, or anything solid in its own row) it
## stops, wobbles, and SINKS, so jump off before it goes under! A while later
## it pops back up at home. Low things over the sludge (1 row above the duck's
## row) knock the skull off unless it hops over them; the duck ducks its head.
## Every duck goes home when the skull respawns.

const SPEED := 130.0  # the current (the skull runs at 250)
const HALF_W := 44.0  # half the back's width
const BACK := -21.0  # top of the back, from the waterline
const WOBBLE := 0.5
const SINK := 1.0
const SINK_DEPTH := 56.0
const GONE := 1.6
const RISE := 0.45

enum State { WAIT, DRIFT, WOBBLE, SINK, GONE, RISE }

## Set by the level.
var is_solid: Callable
var tile_at: Callable
var player: Node2D

var state := State.WAIT
var _home := Vector2.ZERO
var _t := 0.0
var _state_time := 0.0
var _head_down := 0.0  # 0 = head up, 1 = ducked under something
var _tilt := 0.0
var _sink := 0.0  # how far under the sludge (px)
var _squash := 0.0  # a little bounce when the skull lands
var _shape: CollisionShape2D
var _x := 0.0  # kept here: with sync_to_physics, reading position back lags a frame


func _ready() -> void:
	collision_layer = 1
	collision_mask = 0
	sync_to_physics = true
	_shape = CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(HALF_W * 2.0, 12)
	_shape.shape = rect
	_shape.position = Vector2(0, BACK + 6)
	_shape.one_way_collision = true
	add_child(_shape)
	_home = position
	_x = position.x
	_t = randf() * 6.0


func reset() -> void:
	_set_state(State.WAIT)
	position = _home
	_x = _home.x
	_sink = 0.0
	_tilt = 0.0
	_shape.set_deferred("disabled", false)
	visible = true
	reset_physics_interpolation()


func _set_state(s: State) -> void:
	state = s
	_state_time = 0.0


func _ridden() -> bool:
	if player == null or not player.is_on_floor():
		return false
	var feet: float = player.global_position.y + 13.0
	return absf(feet - (position.y + BACK)) < 5.0 and absf(player.global_position.x - _x) < HALF_W + 10.0


func _physics_process(delta: float) -> void:
	_t += delta
	_state_time += delta
	_squash = move_toward(_squash, 0.0, 4.0 * delta)
	var bob := sin(_t * 2.4) * 2.0
	match state:
		State.WAIT:
			position = _home + Vector2(0, bob)
			if _ridden():
				_squash = 1.0
				Sfx.play("honk", 1.7)
				_set_state(State.DRIFT)
		State.DRIFT:
			_x += SPEED * delta
			position = Vector2(_x, _home.y + bob)
			var front := _x + HALF_W + 4.0
			if not _floats_at(front) or is_solid.call(Vector2(front, _home.y - 16.0)):
				Sfx.play("honk", 1.2)
				_set_state(State.WOBBLE)
		State.WOBBLE:
			_tilt = sin(_state_time * 30.0) * 0.08
			if _state_time >= WOBBLE:
				Sfx.play("glug", 1.0)
				_set_state(State.SINK)
		State.SINK:
			var k := _state_time / SINK
			_tilt = lerpf(_tilt, 0.35, 4.0 * delta)
			_sink = SINK_DEPTH * k * k
			position = Vector2(_x, _home.y + _sink)
			if _state_time >= SINK:
				visible = false
				_shape.set_deferred("disabled", true)
				_set_state(State.GONE)
		State.GONE:
			if _state_time >= GONE:
				_x = _home.x
				position = _home + Vector2(0, 30)
				reset_physics_interpolation()
				_tilt = 0.0
				_sink = 30.0
				visible = true
				_shape.set_deferred("disabled", false)
				_set_state(State.RISE)
		State.RISE:
			var k := _state_time / RISE
			_sink = 30.0 * (1.0 - k)
			position = Vector2(_x, _home.y + _sink)
			if _state_time >= RISE:
				_sink = 0.0
				Sfx.play("honk", 2.0)
				_set_state(State.WAIT)
	if state == State.WAIT or state == State.DRIFT:
		_tilt = lerpf(_tilt, sin(_t * 2.0) * 0.03, 6.0 * delta)
	_head_down = move_toward(_head_down, 1.0 if _something_over_head() else 0.0, 5.0 * delta)
	queue_redraw()


## Is there sludge under this x (in the duck's sludge row)?
func _floats_at(x: float) -> bool:
	return tile_at.call(Vector2(x, _home.y + 16.0)) == "~"


func _something_over_head() -> bool:
	for dx in [12.0, 30.0, 48.0, 66.0]:
		if is_solid.call(Vector2(_x + dx, _home.y - 48.0)):
			return true
	return false


func _draw() -> void:
	draw_set_transform(Vector2.ZERO, _tilt, Vector2(1.0 + _squash * 0.06, 1.0 - _squash * 0.08))
	draw_duck(self, 1.0, _head_down, _t)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## A big yellow rubber duck facing right, its waterline at the origin.
## head_down 0..1 tucks the head down (to pass under low things).
static func draw_duck(ci: CanvasItem, sc: float, head_down: float, t: float) -> void:
	var yellow := Color("ffd23f")
	var shade := Color("e0a91c")
	var dark := Color("8a5a10")
	var orange := Color("ff8a1e")
	# body: a round tub with a tail flicking up at the back
	var body := PackedVector2Array()
	for i in 24:
		var a := PI + TAU * i / 24.0
		var p := Vector2(cos(a) * 46.0, sin(a) * 22.0 - 2.0)
		if p.y > 6.0:
			p.y = 6.0 + (p.y - 6.0) * 0.4  # flat-ish bottom
		body.append(p * sc)
	var tail := PackedVector2Array([Vector2(-34, -16) * sc, Vector2(-54, -34) * sc, Vector2(-44, -8) * sc])
	ci.draw_colored_polygon(tail, shade)
	ci.draw_colored_polygon(body, yellow)
	# shine on the back and shade under the belly
	ci.draw_rect(Rect2(Vector2(-30, -21) * sc, Vector2(40, 3) * sc), Color(1, 1, 1, 0.45))
	ci.draw_rect(Rect2(Vector2(-40, 2) * sc, Vector2(80, 4) * sc), shade)
	# wing
	var wing := PackedVector2Array([Vector2(-22, -10) * sc, Vector2(4, -14) * sc, Vector2(12, -6) * sc,
			Vector2(-4, 0) * sc, Vector2(-18, -2) * sc])
	ci.draw_colored_polygon(wing, shade)
	ci.draw_polyline(PackedVector2Array([Vector2(-18, -6) * sc, Vector2(0, -8) * sc]), dark, 1.5)
	# head on a short neck (tucks down under low things)
	var hy := lerpf(-40.0, -18.0, head_down) + sin(t * 3.0) * 0.8
	var head := Vector2(26.0, hy) * sc
	ci.draw_rect(Rect2(Vector2(16, hy) * sc, Vector2(20, -hy - 14.0) * sc), yellow)
	ci.draw_circle(head, 15.0 * sc, yellow)
	ci.draw_rect(Rect2(head + Vector2(-9, -11) * sc, Vector2(8, 3) * sc), Color(1, 1, 1, 0.45))
	# beak
	var beak := PackedVector2Array([head + Vector2(10, -2) * sc, head + Vector2(27, 1) * sc,
			head + Vector2(25, 5) * sc, head + Vector2(10, 7) * sc])
	ci.draw_colored_polygon(beak, orange)
	ci.draw_line(head + Vector2(11, 3) * sc, head + Vector2(25, 3) * sc, orange.darkened(0.35), 1.5 * sc)
	# eye (blinks now and then)
	var eye := head + Vector2(5, -5) * sc
	if fmod(t, 3.7) < 0.12:
		ci.draw_line(eye + Vector2(-3, 0) * sc, eye + Vector2(3, 0) * sc, Color("1a1a1a"), 2.0 * sc)
	else:
		ci.draw_circle(eye, 3.6 * sc, Color("1a1a1a"))
		ci.draw_circle(eye + Vector2(1.2, -1.2) * sc, 1.2 * sc, Color.WHITE)
