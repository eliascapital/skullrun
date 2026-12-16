extends Node2D
## A KEY (`+` in a level), hidden somewhere for the skull to find. Touch it and
## it follows the skull around. Carry it to a locked door `[` and the door
## opens (key_door.gd). But a double jump or a dash (or the donut's roll)
## shakes it loose: it stops, wobbles, and floats back to its hiding place.
## It goes home when the skull dies too. Any key opens any locked door.

enum State { HOME, FOLLOW, LOST, RETURN, USED }

const PICK_UP := Vector2(26.0, 30.0)  # how close the skull must be to grab it
const FOLLOW_SPEED := 10.0
const LOST_TIME := 0.5  # wobbling in the air before it floats home
const RETURN_SPEED := 420.0
const SNAP := 260.0  # farther behind than this (a warp), it just jumps to the skull
const GOLD := Color("ffd166")

## Set by the level.
var level: Node
var player: Node2D

var home := Vector2.ZERO
var state := State.HOME
var _t := 0.0
var _state_time := 0.0
var _door: Node2D  # the door it's flying into
var _from := Vector2.ZERO


func _ready() -> void:
	z_index = 3
	home = position
	_t = fmod(position.x * 0.021, TAU)


func _set_state(s: State) -> void:
	state = s
	_state_time = 0.0


func _physics_process(delta: float) -> void:
	_t += delta
	_state_time += delta
	queue_redraw()
	match state:
		State.HOME:
			if player and not player.dead and not player.frozen:
				var d: Vector2 = player.global_position - global_position
				if absf(d.x) < PICK_UP.x and absf(d.y) < PICK_UP.y:
					_set_state(State.FOLLOW)
					Sfx.play("key")
		State.FOLLOW:
			var slot: int = level.key_slot(self) if level else 0
			var g: float = player.gravity_dir
			var target: Vector2 = player.global_position \
				+ Vector2(-player.facing * (26.0 + slot * 22.0), (-20.0 + sin(_t * 4.0 + slot) * 3.0) * g)
			if global_position.distance_to(target) > SNAP:
				global_position = target
				reset_physics_interpolation()
			else:
				global_position = global_position.lerp(target, 1.0 - exp(-FOLLOW_SPEED * delta))
		State.LOST:
			if _state_time >= LOST_TIME:
				_set_state(State.RETURN)
		State.RETURN:
			var to_home := home - global_position
			var step := maxf(RETURN_SPEED, to_home.length() * 1.2) * delta
			if to_home.length() <= step:
				global_position = home
				_set_state(State.HOME)
				Sfx.play("click", 1.6)
			else:
				global_position += to_home.normalized() * step
		State.USED:
			var k := minf(1.0, _state_time / 0.3)
			global_position = _from.lerp(_door.lock_point(), k * k * (3.0 - 2.0 * k))
			if k >= 1.0:
				_door.unlock()
				queue_free()


func is_carried() -> bool:
	return state == State.FOLLOW


## A double jump or a dash: the key falls off and goes home.
func drop() -> void:
	if state == State.FOLLOW:
		_set_state(State.LOST)
		Sfx.play("key_lost")


## The skull died: the key goes straight home.
func send_home() -> void:
	if state == State.FOLLOW or state == State.LOST:
		_set_state(State.RETURN)


## Carried to a locked door: fly into its lock.
func use_on(door: Node2D) -> void:
	_door = door
	_from = global_position
	_set_state(State.USED)
	Sfx.play("unlock")


## Light in the Shadow Realm's darkness (scripts/darkness.gd).
func light() -> Vector3:
	return Vector3(global_position.x, global_position.y, 60.0)


func _draw() -> void:
	var y := 0.0
	var tilt := 0.0
	var flash := 0.0
	match state:
		State.HOME:
			y = sin(_t * 3.0) * 3.0
			tilt = sin(_t * 1.7) * 0.15
		State.FOLLOW:
			tilt = sin(_t * 5.0) * 0.2
		State.LOST:
			tilt = sin(_state_time * 40.0) * 0.35
			flash = 0.5 + 0.5 * sin(_state_time * 30.0)
		State.RETURN:
			tilt = _t * 8.0
		State.USED:
			tilt = -PI * 0.5 * minf(1.0, _state_time / 0.3)
	# glow and sparkles, so it's easy to spot in its hiding place
	draw_circle(Vector2(0, y), 18.0, Color(GOLD, 0.12))
	if state == State.HOME:
		for i in 3:
			var f := fmod(_t * 0.7 + i / 3.0, 1.0)
			var a := i * TAU / 3.0 + _t * 0.5
			var p := Vector2(cos(a) * 14.0, sin(a) * 10.0 + y - f * 10.0)
			draw_rect(Rect2(p - Vector2(1.5, 1.5), Vector2(3, 3)), Color(1, 1, 1, 0.8 * (1.0 - f)))
	draw_set_transform(Vector2(0, y), tilt)
	draw_key(self, Vector2.ZERO, 1.0, GOLD.lerp(Color("ff5a5a"), flash))
	draw_set_transform(Vector2.ZERO)


## A big golden key lying on its side: round handle on the left, teeth on the
## right. Also used for the picture on the website.
static func draw_key(ci: CanvasItem, c: Vector2, sc: float, col: Color) -> void:
	var dark := col.darkened(0.45)
	var light := col.lightened(0.45)
	# shaft and teeth
	ci.draw_rect(Rect2(c + Vector2(-3, -2.5) * sc, Vector2(16, 5) * sc), dark)
	ci.draw_rect(Rect2(c + Vector2(-3, -1.5) * sc, Vector2(15, 3) * sc), col)
	ci.draw_rect(Rect2(c + Vector2(7, 1) * sc, Vector2(3, 5) * sc), col)
	ci.draw_rect(Rect2(c + Vector2(11, 1) * sc, Vector2(3, 7) * sc), col)
	# the round handle with a hole
	ci.draw_circle(c + Vector2(-8, 0) * sc, 7.5 * sc, dark)
	ci.draw_circle(c + Vector2(-8, 0) * sc, 6.0 * sc, col)
	ci.draw_circle(c + Vector2(-8, 0) * sc, 2.6 * sc, dark)
	ci.draw_circle(c + Vector2(-10, -3) * sc, 1.6 * sc, light)
	ci.draw_rect(Rect2(c + Vector2(-2, -1.5) * sc, Vector2(10, 1) * sc), light)
