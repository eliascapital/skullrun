extends Node2D
## Rosie the Golden Retriever's Exploding Poop: a poop thrown in an arc. It
## blows up on the ground, a wall or an enemy (beating every enemy close by
## that a stomp or slam beats) and leaves a bubbling pool of acid on the
## ground under it. The acid hurts enemies that walk into it, never the skull.

const GRAVITY := 1100.0
const BLAST := 50.0  # how far the explosion reaches
const REACH := 20.0  # how close an enemy must be to set it off
const LIFE := 2.0
const POOL_TIME := 5.0  # how long the acid stays
const POOL_HALF := 46.0  # the pool spreads up to this far each way
const POOL_HIT_EVERY := 0.8  # an enemy in the acid is hurt again this often
const POOP := Color("7a4a24")
const POOP_DARK := Color("4e2c12")
const ACID := Color("9cff3a")

var velocity := Vector2.ZERO
var g := 1.0  # which way is down (the skull's gravity)
var level: Node  # set by the player
var _age := 0.0
var _state := 0  # 0 flying, 1 boom, 2 acid pool
var _drops: Array = []  # explosion bits: [offset, velocity, size]
var _left := 0.0  # the pool's ends, from its middle
var _right := 0.0
var _hit_at := {}  # enemy -> when the acid can hurt it again


func _ready() -> void:
	z_index = 4


func _physics_process(delta: float) -> void:
	_age += delta
	queue_redraw()
	match _state:
		0:
			velocity.y += GRAVITY * g * delta
			position += velocity * delta
			if _age > LIFE or _solid(global_position):
				_explode()
				return
			for o in _mobs():
				if (o as Node2D).global_position.distance_to(global_position) < REACH + 12.0:
					_explode()
					return
		1:
			for d in _drops:
				d[1].y += GRAVITY * 0.6 * g * delta
				d[0] += d[1] * delta
			if _age > 0.5:
				_make_pool()
		2:
			if _age > POOL_TIME:
				queue_free()
				return
			for o in _mobs():
				var p: Vector2 = (o as Node2D).global_position - global_position
				var up := -p.y * g  # how far above the acid it is
				if p.x > _left - 8.0 and p.x < _right + 8.0 and up > -6.0 and up < 34.0:
					if _hit_at.get(o, -1.0) <= _age and o.has_method("slam_hit"):
						_hit_at[o] = _age + POOL_HIT_EVERY
						o.slam_hit()
						Sfx.play("fizz", 1.0)


func _mobs() -> Array:
	if level != null and level.has_method("mobs"):
		return level.mobs()
	return []


func _solid(p: Vector2) -> bool:
	return level != null and level.has_method("is_solid_at") and level.is_solid_at(p)


func _explode() -> void:
	_state = 1
	_age = 0.0
	position -= velocity.normalized() * 6.0  # out of the wall it hit
	Sfx.play("boom", 1.3)
	Sfx.play("splat", 0.7)
	for o in _mobs():
		if o.has_method("slam_hit") and (o as Node2D).global_position.distance_to(global_position) < BLAST:
			o.slam_hit()
	for i in 12:
		var a := randf() * TAU
		_drops.append([Vector2.ZERO, Vector2(cos(a), sin(a) - 0.6 * g) * randf_range(120.0, 300.0),
			randf_range(3.0, 6.0)])


## The acid drips down onto the first floor under the explosion (up to 6
## tiles) and spreads along it until a wall or an edge.
func _make_pool() -> void:
	var x := global_position.x
	var ground := NAN
	for i in 7 * 32 / 4:
		var y := global_position.y + g * i * 4.0
		if _solid(Vector2(x, y)):
			ground = y - g * fposmod(y, 32.0) if g > 0.0 else y + (32.0 - fposmod(y, 32.0))
			break
	if is_nan(ground):
		queue_free()  # nothing to land on (over a pit)
		return
	global_position = Vector2(x, ground)
	reset_physics_interpolation()
	_left = 0.0
	_right = 0.0
	for side: float in [-1.0, 1.0]:
		var reach := 0.0
		while reach < POOL_HALF:
			var nx := x + side * (reach + 4.0)
			if not _solid(Vector2(nx, ground + g * 3.0)) or _solid(Vector2(nx, ground - g * 3.0)):
				break
			reach += 4.0
		if side < 0.0:
			_left = -reach
		else:
			_right = reach
	_state = 2
	_age = 0.0
	Sfx.play("fizz", 0.8)


func _draw() -> void:
	match _state:
		0:
			draw_set_transform(Vector2.ZERO, _age * 10.0 * signf(velocity.x + 0.01))
			draw_poop(self, Vector2.ZERO, 1.0)
			draw_set_transform(Vector2.ZERO)
		1:
			var k := _age / 0.5
			draw_circle(Vector2.ZERO, BLAST * (0.4 + k * 0.6), Color(ACID, 0.3 * (1.0 - k)))
			draw_circle(Vector2.ZERO, 16.0 * (1.0 - k) + 4.0, Color(Color("ffd166"), 1.0 - k))
			for i in _drops.size():
				var d: Array = _drops[i]
				draw_circle(d[0], d[2] * (1.0 - k * 0.5), Color(POOP if i % 2 == 0 else ACID, 1.0 - k))
		2:
			var fade := clampf((POOL_TIME - _age) / 0.6, 0.0, 1.0) * clampf(_age / 0.25, 0.0, 1.0)
			draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, g))
			var w := _right - _left + 8.0
			draw_rect(Rect2(_left - 4.0, -5.0, w, 6.0), Color(Color("3fa01a"), 0.85 * fade))
			draw_rect(Rect2(_left - 2.0, -6.0, w - 4.0, 3.0), Color(ACID, 0.9 * fade))
			# bubbles popping up
			for i in 5:
				var t := fmod(_age * 1.3 + i * 0.37, 1.0)
				var bx := lerpf(_left, _right, fmod(i * 0.61 + 0.15, 1.0))
				draw_circle(Vector2(bx, -6.0 - t * 10.0), 2.5 * (1.0 - t) + 0.8, Color(ACID, fade * (1.0 - t)))
			draw_set_transform(Vector2.ZERO)


## A little poop swirl, centred on `c` (`s` = scale, 1 = about 16 px wide).
static func draw_poop(ci: CanvasItem, c: Vector2, s: float, a: float = 1.0) -> void:
	ci.draw_circle(c + Vector2(0, 4) * s, 7.5 * s, Color(POOP_DARK, a))
	ci.draw_circle(c + Vector2(0, 3.5) * s, 6.8 * s, Color(POOP, a))
	ci.draw_circle(c + Vector2(0, -1.5) * s, 5.2 * s, Color(POOP_DARK, a))
	ci.draw_circle(c + Vector2(0, -2) * s, 4.6 * s, Color(POOP, a))
	ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-2.5, -5) * s, c + Vector2(2.5, -5) * s,
		c + Vector2(1, -10) * s]), Color(POOP, a))
	ci.draw_circle(c + Vector2(-2, -3) * s, 1.2 * s, Color(Color("a8703c"), a))
	# a little green glow: it's going to blow!
	ci.draw_circle(c + Vector2(2.5, 3) * s, 1.0 * s, Color(ACID, a))
