extends Area2D
## A SPIDER (`s` in a level): a big hairy spider that runs straight up and
## down its column, right through walls and ledges, much faster than a bat.
##
## Its track is the whole column: from the floor at the bottom (the lowest
## open cell above the bottom ground) to the ceiling at the top (the highest
## open cell under the top ground; the top of the map if there's no ceiling).
## At each end it stops for a moment (TURN): its legs twitch, it flips over,
## and then it RUNs to the other end, feet first. So it stands on the floor,
## flips upside down, shoots up to the ceiling and hangs there, flips back,
## and drops down again.
##
## Touching it kills the skull. It can't be stomped, slammed or burned.
## It starts where it's drawn in the map, heading for the farther end, so
## spiders placed at different heights don't all move together.

const SPEED := 360.0  # px/s (a bat tops out at about 110)
const TURN := 0.55  # the stop at each end, flip included
const FLIP := 0.22  # the flip at the start of TURN
const FEET := 12.0  # from its middle to the tips of its legs
const RADIUS := 13.0
const SKITTER_DIST := 11.0 * 32.0  # plays its skitter sound when the skull is this close

enum State { RUN, TURN }

## Set by the level: the y of its middle at the top and bottom of its track.
var top_y := 0.0
var bottom_y := 0.0
var player: Node2D

var state := State.RUN
var dir := 1.0  # +1 = going down (feet first: legs down), -1 = going up (upside down)
var _t := 0.0
var _state_time := 0.0
var _flip := 0.0  # 0 = legs down, 1 = legs up


func _ready() -> void:
	collision_layer = 0
	collision_mask = 2
	monitorable = false
	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = RADIUS
	shape.shape = circle
	add_child(shape)
	_t = fmod(position.x * 0.021, TAU)
	if bottom_y <= top_y:
		bottom_y = top_y + 1.0
	# head for the farther end
	dir = 1.0 if position.y - top_y < bottom_y - position.y else -1.0
	_flip = 0.0 if dir > 0.0 else 1.0


func _physics_process(delta: float) -> void:
	_t += delta
	_state_time += delta
	match state:
		State.RUN:
			position.y += dir * SPEED * delta
			if dir > 0.0 and position.y >= bottom_y:
				position.y = bottom_y
				_turn()
			elif dir < 0.0 and position.y <= top_y:
				position.y = top_y
				_turn()
		State.TURN:
			# flip over at the start of the stop, then twitch before running off
			var k := clampf(_state_time / FLIP, 0.0, 1.0)
			_flip = k if dir < 0.0 else 1.0 - k
			if _state_time >= TURN:
				state = State.RUN
				_state_time = 0.0
				_flip = 1.0 if dir < 0.0 else 0.0
				if player and player.global_position.distance_to(global_position) < SKITTER_DIST:
					Sfx.play("skitter", randf_range(0.9, 1.15))
	queue_redraw()
	# checked every frame so it still counts after the respawn grace period
	for body in get_overlapping_bodies():
		if body.is_in_group("player"):
			body.hurt()


func _turn() -> void:
	state = State.TURN
	_state_time = 0.0
	dir = -dir


func _draw() -> void:
	var twitch := 0.0
	if state == State.TURN and _state_time > FLIP:
		twitch = 1.0
	# a strand of silk back to where it came from
	var from := (top_y if dir > 0.0 else bottom_y) - position.y
	if state == State.RUN and absf(from) > 4.0:
		draw_line(Vector2(0, from), Vector2.ZERO, Color(1, 1, 1, 0.22), 1.0)
	draw_spider(self, Vector2.ZERO, _flip, _t, twitch, state == State.RUN)


## Draws a spider around `c`. `flip` 0 = legs down (standing on a floor),
## 1 = legs up (hanging from a ceiling), in between = turning over.
## `twitch` 1 makes the legs jitter (about to run), `running` scurries them.
static func draw_spider(ci: CanvasItem, c: Vector2, flip: float, t: float, twitch: float = 0.0, running: bool = false) -> void:
	var xf := Transform2D(flip * PI, c)
	var body := Color("3b2350")
	var rim := Color("9a6cc0")
	var leg := Color("2a1838")
	ci.draw_circle(xf * Vector2(0, -2), 26.0, Color(Config.COLOR_ACCENT, 0.08))
	# eight legs: four each side, bent high at the knee, tips at FEET below the middle
	for side in [-1.0, 1.0]:
		for i in 4:
			var a := float(i)
			var wig := 0.0
			if running:
				wig = sin(t * 34.0 + a * 1.7 + side) * 3.0
			elif twitch > 0.0:
				wig = sin(t * 60.0 + a * 2.3 + side * 1.3) * 2.0 * twitch
			var root := Vector2(side * 6.0, -7.0 + a * 3.0)
			var knee := Vector2(side * (15.0 + a * 1.5), -15.0 + a * 4.0 + wig)
			var tip := Vector2(side * (25.0 - a * 3.0 - wig * 0.5), FEET)
			var pts := PackedVector2Array([xf * root, xf * knee, xf * tip])
			ci.draw_polyline(pts, rim, 4.6)
			ci.draw_polyline(pts, leg, 3.0)
	# big round back end with a red skull mark
	ci.draw_circle(xf * Vector2(0, -9), 12.5, rim)
	ci.draw_circle(xf * Vector2(0, -9), 11.0, body)
	ci.draw_circle(xf * Vector2(-3.5, -13), 3.5, body.lightened(0.15))
	var mark := Config.COLOR_ACCENT
	ci.draw_circle(xf * Vector2(0, -10), 4.4, mark)
	ci.draw_colored_polygon(xf * PackedVector2Array([Vector2(-2.6, -7.5), Vector2(2.6, -7.5), Vector2(2.6, -4.5), Vector2(-2.6, -4.5)]), mark)
	ci.draw_circle(xf * Vector2(-1.7, -10.4), 1.3, body)
	ci.draw_circle(xf * Vector2(1.7, -10.4), 1.3, body)
	# head in front
	ci.draw_circle(xf * Vector2(0, 3), 8.0, rim)
	ci.draw_circle(xf * Vector2(0, 3), 6.8, body.lightened(0.06))
	# fangs
	ci.draw_colored_polygon(xf * PackedVector2Array([Vector2(-4.5, 8), Vector2(-1.5, 8), Vector2(-2.8, 13)]), Config.COLOR_BONE)
	ci.draw_colored_polygon(xf * PackedVector2Array([Vector2(4.5, 8), Vector2(1.5, 8), Vector2(2.8, 13)]), Config.COLOR_BONE)
	# eyes: two big, four small, glowing red
	var eye := Color("ff4d5e")
	ci.draw_circle(xf * Vector2(-2.6, 3.2), 2.2, eye)
	ci.draw_circle(xf * Vector2(2.6, 3.2), 2.2, eye)
	for e in [Vector2(-5.2, 1.0), Vector2(5.2, 1.0), Vector2(-1.5, 0.0), Vector2(1.5, 0.0)]:
		ci.draw_circle(xf * e, 1.1, eye)
	ci.draw_circle(xf * Vector2(-2.0, 2.5), 0.7, Color(1, 1, 1, 0.85))
	ci.draw_circle(xf * Vector2(3.2, 2.5), 0.7, Color(1, 1, 1, 0.85))
