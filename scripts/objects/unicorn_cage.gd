extends Node2D
## A baby unicorn locked in an iron cage (`q` in a level, standing on the
## floor). The Reaper keeps them in his castle. In level 50 the skull tries to
## set them free: Alexandra the Unicorn (`u`) runs the cutscene and calls
## jiggle() and open(). Cages are numbered left to right (`index`).

const Shapes = preload("res://scripts/shapes.gd")
const Alexandra = preload("res://scripts/objects/alexandra.gd")

const W := 60.0
const H := 66.0
const BABY_SCALE := 0.42
const COATS := [Color("ffc8e6"), Color("c8f5e0"), Color("c8e2ff")]
const IRON := Color("5a5868")
const IRON_LIGHT := Color("8e8ca0")

enum State { LOCKED, JIGGLE, OPEN }

var index := 0
var state := State.LOCKED
var _t := 0.0
var _open_time := 0.0
var _baby := Vector2(0, 0)  # where the baby stands, from the cage's floor point
var _baby_facing := -1.0


func _ready() -> void:
	z_index = 2
	_t = index * 1.3


func jiggle(on: bool) -> void:
	if state != State.OPEN:
		state = State.JIGGLE if on else State.LOCKED


func open() -> void:
	state = State.OPEN
	_open_time = 0.0
	Sfx.play("click", 0.8)
	Sfx.play("checkpoint", 1.3)


func is_open() -> bool:
	return state == State.OPEN


func _process(delta: float) -> void:
	_t += delta
	if state == State.OPEN:
		_open_time += delta
		# the baby hops out, then prances about happily behind the skull
		var k := clampf((_open_time - 0.4) / 0.8, 0.0, 1.0)
		var hop := sin(k * PI) * 34.0
		var x := lerpf(0.0, -76.0, k)
		if k >= 1.0:
			hop = absf(sin(_t * 5.0)) * 10.0
			x = -76.0 + sin(_t * 1.2) * 14.0
			_baby_facing = 1.0 if cos(_t * 1.2) > 0.0 else -1.0
		_baby = Vector2(x, -hop)
	queue_redraw()


func _draw() -> void:
	var coat: Color = COATS[index % COATS.size()]
	var half := W * 0.5
	# the cage's floor plate
	draw_rect(Rect2(-half - 4, -6, W + 8, 6), IRON.darkened(0.3))
	draw_rect(Rect2(-half - 4, -6, W + 8, 2), IRON_LIGHT)
	# back bars (behind the baby)
	for k in 7:
		var bx := -half + 4.0 + k * (W - 8.0) / 6.0
		draw_line(Vector2(bx, -6), Vector2(bx, -H + 8), IRON.darkened(0.35), 2.0)
	# the baby: scared in the cage, happy once it's out
	var mood := Alexandra.MOOD_SCARED if state != State.OPEN else Alexandra.MOOD_HAPPY
	var feet := Vector2(0, -2) + _baby
	Alexandra.draw_unicorn(self, feet - Vector2(0, Alexandra.FEET * BABY_SCALE), BABY_SCALE,
		_baby_facing, _t, 1.0 if state == State.OPEN and _open_time > 1.2 else 0.0, mood, 0.0,
		Alexandra.RAINBOW, coat)
	if state == State.OPEN and _open_time > 1.0:
		# little hearts
		for k in 2:
			var d := fmod(_t * 0.7 + k * 0.5, 1.0)
			_heart(feet + Vector2(8.0 - k * 16.0, -34.0 - d * 26.0), 4.0, Color(Color("ff6fae"), 1.0 - d))
	# the dome on top, with a ring to hang it from
	draw_arc(Vector2(0, -H + 8), half, PI, TAU, 14, IRON, 4.0)
	draw_arc(Vector2(0, -H - half + 6), 5.0, 0.0, TAU, 10, IRON_LIGHT, 2.0)
	draw_rect(Rect2(-half, -H + 6, W, 4), IRON)
	draw_rect(Rect2(-half, -24, W, 3), IRON)
	# the front bars: they're the door, which swings open to the left
	var swing := 0.0
	if state == State.OPEN:
		swing = clampf(_open_time / 0.35, 0.0, 1.0)
	var door_w := (W - 8.0) * cos(swing * 1.35)
	for k in 7:
		var bx := -half + 4.0 + k * door_w / 6.0
		draw_line(Vector2(bx, -6), Vector2(bx, -H + 8), IRON_LIGHT, 3.0)
	draw_line(Vector2(-half + 4, -H + 10), Vector2(-half + 4 + door_w, -H + 10), IRON_LIGHT, 3.0)
	# the padlock (shakes while the skull works on it)
	var lock := Vector2(-half + 4 + door_w, -30)
	if state == State.JIGGLE:
		lock += Vector2(sin(_t * 40.0) * 2.0, cos(_t * 33.0) * 1.5)
		for k in 3:
			var a := _t * 6.0 + k * TAU / 3.0
			var sp := lock + Vector2(cos(a), sin(a)) * 14.0
			draw_rect(Rect2(sp - Vector2(1.5, 1.5), Vector2(3, 3)), Color("fff1b0"))
	if state != State.OPEN:
		draw_arc(lock + Vector2(0, -6), 5.0, PI, TAU, 8, Color("c9a040"), 3.0)
		draw_rect(Rect2(lock + Vector2(-7, -6), Vector2(14, 12)), Color("ffd166"))
		draw_rect(Rect2(lock + Vector2(-7, -6), Vector2(14, 3)), Color("fff1b0"))
		draw_rect(Rect2(lock + Vector2(-1.5, -1), Vector2(3, 5)), Color("5a3a10"))
	else:
		# the open lock dropped on the floor
		var fall := clampf(_open_time / 0.3, 0.0, 1.0)
		var lp := Vector2(-half - 10, lerpf(-30.0, -12.0, fall))
		draw_rect(Rect2(lp + Vector2(-6, -5), Vector2(12, 10)), Color("ffd166"))
		draw_arc(lp + Vector2(4, -7), 4.0, PI, TAU, 8, Color("c9a040"), 2.0)


func _heart(c: Vector2, r: float, col: Color) -> void:
	Shapes.disc(self, c + Vector2(-r * 0.5, 0), r * 0.6, col)
	Shapes.disc(self, c + Vector2(r * 0.5, 0), r * 0.6, col)
	draw_colored_polygon(PackedVector2Array([c + Vector2(-r * 1.05, r * 0.2), c + Vector2(r * 1.05, r * 0.2),
		c + Vector2(0, r * 1.3)]), col)
