extends Node2D
## Tucker the Tank Engine's Little Train: a toy train that drops to the floor
## and chugs along it the way it was thrown. It rolls off ledges onto the
## floor below, beats every enemy it runs into (and keeps going), takes a
## heart off a boss it crashes into (level.train_hit_boss), and fades away
## after a few seconds, or crashes at the first wall.
## `position` is the middle of its wheels' bottom (where it touches the floor).

const SPEED := 330.0
const GRAVITY := 1400.0
const LIFE := 3.0  # how long it chugs along
const FADE := 0.5
const REACH := 14.0  # how close an enemy must be to get run over
const BODY := Color("2e9e5b")
const BODY_DARK := Color("1d6b3c")
const TRIM := Color("ffd166")
const RED := Color("d63a2f")
const DARK := Color("1a1a22")

var dir := 1.0
var g := 1.0  # which way is down (the skull's gravity)
var level: Node  # set by the player
var _vy := 0.0
var _age := 0.0
var _fall := 0.0  # how far it has fallen since it last touched the floor
var _grounded := false
var _crashed := false
var _crash_at := 0.0
var _smoke: Array = []  # puffs: [offset, age]


func _ready() -> void:
	z_index = 4


func _physics_process(delta: float) -> void:
	_age += delta
	queue_redraw()
	for p in _smoke:
		p[1] += delta
		p[0] += Vector2(-dir * 20.0, -28.0 * g) * delta
	_smoke = _smoke.filter(func(p): return p[1] < 0.7)
	if _crashed or _age > LIFE:
		var since := _age - (_crash_at if _crashed else LIFE)
		modulate.a = clampf(1.0 - since / FADE, 0.0, 1.0)
		if modulate.a <= 0.0:
			queue_free()
		return
	# fall onto the floor (and follow it down off ledges)
	_vy += GRAVITY * g * delta
	var step := _vy * delta
	position.y += step
	if _vy * g > 0.0:
		_fall += absf(step)
	_grounded = false
	if _solid(position + Vector2(0, 0.5 * g)) and _vy * g >= 0.0:
		var row := floorf(position.y / 32.0)
		position.y = row * 32.0 if g > 0.0 else (row + 1.0) * 32.0
		_vy = 0.0
		_fall = 0.0
		_grounded = true
	if _fall > 32.0 * 20.0:
		queue_free()  # fell out of the level
		return
	# chug along
	var nx := position.x + dir * SPEED * delta
	if _solid(Vector2(nx + dir * 12.0, position.y - g * 8.0)):
		_crash()
		return
	position.x = nx
	if _grounded and fmod(_age, 0.18) < delta:
		_smoke.append([Vector2(dir * 7.0, -g * 20.0), 0.0])
	var mid := global_position - Vector2(0, 9.0 * g)
	# run over enemies (and keep going)
	if level != null and level.has_method("ram_near"):
		level.ram_near(mid, REACH)
	# crash into a boss
	if level != null and level.has_method("train_hit_boss") and level.train_hit_boss(mid):
		_crash()


func _crash() -> void:
	_crashed = true
	_crash_at = _age
	Sfx.play("boom", 1.6)
	for i in 6:
		_smoke.append([Vector2(randf_range(-10, 10), -g * randf_range(4, 16)), randf_range(0.0, 0.3)])


func _solid(p: Vector2) -> bool:
	return level != null and level.has_method("is_solid_at") and level.is_solid_at(p)


func _draw() -> void:
	for p in _smoke:
		var k: float = p[1] / 0.7
		draw_circle(p[0], 3.0 + k * 5.0, Color(1, 1, 1, 0.55 * (1.0 - k)))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(dir, g))
	draw_train(self, Vector2.ZERO, 1.0, _age)
	draw_set_transform(Vector2.ZERO)


## A little toy tank engine facing right, its wheels on `feet` (`s` = scale,
## 1 = about 28 px long and 20 px tall). `t` turns the wheels.
static func draw_train(ci: CanvasItem, feet: Vector2, s: float, t: float = 0.0, a: float = 1.0) -> void:
	var o := feet
	# cab at the back, with a window and a roof
	ci.draw_rect(Rect2(o + Vector2(-14, -19) * s, Vector2(11, 14) * s), Color(BODY_DARK, a))
	ci.draw_rect(Rect2(o + Vector2(-13, -18) * s, Vector2(9, 12) * s), Color(BODY, a))
	ci.draw_rect(Rect2(o + Vector2(-11, -16) * s, Vector2(5, 4) * s), Color(Color("bfe9ff"), a))
	ci.draw_rect(Rect2(o + Vector2(-15, -21) * s, Vector2(13, 3) * s), Color(DARK, a))
	# the tank / boiler, with gold bands
	ci.draw_rect(Rect2(o + Vector2(-4, -14) * s, Vector2(14, 9) * s), Color(BODY, a))
	ci.draw_rect(Rect2(o + Vector2(-4, -14) * s, Vector2(14, 2) * s), Color(BODY.lightened(0.25), a))
	for x in [0.0, 5.0]:
		ci.draw_rect(Rect2(o + Vector2(x, -14) * s, Vector2(1.5, 9) * s), Color(TRIM, a))
	# chimney
	ci.draw_rect(Rect2(o + Vector2(5, -20) * s, Vector2(3, 6) * s), Color(DARK, a))
	ci.draw_rect(Rect2(o + Vector2(4, -21) * s, Vector2(5, 2) * s), Color(DARK, a))
	# smokebox front with a tiny skull face
	ci.draw_rect(Rect2(o + Vector2(10, -14) * s, Vector2(4, 9) * s), Color(Color("3a3a46"), a))
	ci.draw_rect(Rect2(o + Vector2(11, -12) * s, Vector2(3, 5) * s), Color(Color("ece4d0"), a))
	ci.draw_rect(Rect2(o + Vector2(12, -11) * s, Vector2(1, 1) * s), Color(DARK, a))
	# footplate and the red buffer beam
	ci.draw_rect(Rect2(o + Vector2(-15, -6) * s, Vector2(30, 2) * s), Color(RED, a))
	ci.draw_rect(Rect2(o + Vector2(14, -7) * s, Vector2(2, 3) * s), Color(DARK, a))
	# wheels (with a spoke that turns)
	for x in [-9.0, -1.0, 7.0]:
		var c := o + Vector2(x, -3) * s
		ci.draw_circle(c, 3.2 * s, Color(DARK, a))
		ci.draw_circle(c, 1.4 * s, Color(RED, a))
		var sp := Vector2(cos(t * 18.0), sin(t * 18.0)) * 2.6 * s
		ci.draw_line(c - sp, c + sp, Color(TRIM, a), maxf(1.0, 0.8 * s))
