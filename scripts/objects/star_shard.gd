extends Node2D
## `✦` star shard (levels 111-120): a little glowing star floating in space.
## Touch it while your double jump or dash is used up and you get them back
## (like landing, but in mid-air), then it fades and grows back after REGROW
## seconds. Touching it with nothing to refill leaves it where it is, so a
## row of stars is a path of jumps across the void.

const Shapes = preload("res://scripts/shapes.gd")

const RADIUS := 20.0  # how close the skull's middle has to come
const REGROW := 2.0
const GOLD := Color("ffe066")
const GLOW := Color("8ff3ff")

var level: Node2D
var _used := 0.0  # seconds until it's back (0 = ready)
var _t := 0.0
var _pop := 0.0  # the sparkle burst when it's taken


func _ready() -> void:
	z_index = 2
	_t = fmod(position.x * 0.013, TAU)


func _physics_process(delta: float) -> void:
	_t += delta
	_pop = maxf(0.0, _pop - delta * 3.0)
	if _used > 0.0:
		_used = maxf(0.0, _used - delta)
		if _used == 0.0:
			Sfx.play("blink", 1.6)
	elif level and level.player:
		var p: Node2D = level.player
		if not p.dead and not p.frozen and p.global_position.distance_to(global_position) < RADIUS \
				and p.recharge():
			_used = REGROW
			_pop = 1.0
			Sfx.play("gem", 1.4)
	queue_redraw()


func is_ready() -> bool:
	return _used <= 0.0


## Shines in the dark (darkness.gd), in case a star is ever used in a dark level.
func light() -> Vector3:
	return Vector3(global_position.x, global_position.y, 46.0) if _used <= 0.0 else Vector3.ZERO


func reset() -> void:
	_used = 0.0


func _draw() -> void:
	if _pop > 0.0:
		for i in 8:
			var a := TAU * i / 8.0 + _t
			var d := 10.0 + (1.0 - _pop) * 26.0
			draw_rect(Rect2(Vector2(cos(a), sin(a)) * d - Vector2(2, 2), Vector2(4, 4)), Color(GOLD, _pop))
	if _used > 0.0:
		# growing back: a faint outline that fills in
		var k := 1.0 - _used / REGROW
		draw_star(self, Vector2.ZERO, 6.0 + k * 6.0, _t, 0.25 + k * 0.25, true)
		return
	draw_star(self, Vector2(0, sin(_t * 2.5) * 3.0), 16.0, _t, 1.0)


## The star: a glow, four long points and four short ones, a white middle.
## outline = only its edge (growing back).
static func draw_star(ci: CanvasItem, c: Vector2, r: float, t: float, alpha: float = 1.0,
		outline: bool = false) -> void:
	var pts := PackedVector2Array()
	var spin := sin(t * 1.5) * 0.25
	for i in 8:
		var a := TAU * i / 8.0 - PI * 0.5 + spin
		var rr := r if i % 2 == 0 else r * 0.42
		pts.append(c + Vector2(cos(a), sin(a)) * rr)
	if outline:
		pts.append(pts[0])
		ci.draw_polyline(pts, Color(GOLD, alpha), 2.0)
		return
	var pulse := 0.5 + 0.5 * sin(t * 5.0)
	Shapes.disc(ci, c, r * 1.4, Color(GLOW, (0.12 + 0.08 * pulse) * alpha))
	ci.draw_colored_polygon(pts, Color(GOLD, alpha))
	var inner := PackedVector2Array()
	for p in pts:
		inner.append(c + (p - c) * 0.55)
	ci.draw_colored_polygon(inner, Color(1, 1, 0.9, alpha))
	ci.draw_rect(Rect2(c - Vector2(1.5, 1.5), Vector2(3, 3)), Color(1, 1, 1, alpha))
