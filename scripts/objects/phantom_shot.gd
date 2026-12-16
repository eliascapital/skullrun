extends Node2D
## Things the Phantom Rider (phantom_rider.gd) sends at the skull. All of them
## are in group `boss_projectile` (cleared when he's hit or the skull dies) and
## glow in the dark (`light()`).
##   "wave":  a green saber crescent sliding along the floor (`high` = at head
##            height: stay down). Stops at walls.
##   "saber": his thrown lightsaber, spinning. Flies out low to `target_x`, then
##            comes back high to `home` (a Callable giving his hand). `done`
##            is emitted when it's back.
##   "steed": a ghostly red horse galloping across (`high` = flying over at
##            head height). Gone at the far wall.

signal done

const SABER := Color("5cff6a")
const PhantomArt = preload("res://scripts/objects/phantom_art.gd")

var kind := "wave"
var dir := 1.0
var speed := 360.0
var high := false
var is_solid: Callable
var floor_y := 0.0
var target_x := 0.0
var home: Callable
var player: Node2D

var _t := 0.0
var _phase := 0  # saber: 0 out, 1 back
var _from := Vector2.ZERO
var _fade := 0.0


func _ready() -> void:
	add_to_group("boss_projectile")
	z_index = 2
	_from = position


func _physics_process(delta: float) -> void:
	_t += delta
	queue_redraw()
	match kind:
		"wave", "steed":
			position.x += dir * speed * delta
			var front := position + Vector2(dir * (18.0 if kind == "wave" else 36.0), -16.0 if not high else -70.0)
			if _fade > 0.0:
				_fade += delta
				modulate.a = maxf(0.0, 1.0 - _fade * 4.0)
				if _fade > 0.25:
					queue_free()
				return
			if is_solid.is_valid() and is_solid.call(front):
				_fade = 0.01
		"saber":
			if _phase == 0:
				var dx := target_x - position.x
				var step := speed * delta
				if absf(dx) <= step or (is_solid.is_valid() and is_solid.call(position + Vector2(signf(dx) * 26.0, 0))):
					_phase = 1
					_t = 0.0
					_from = position
					Sfx.play("dash", 0.6)
				else:
					position.x += signf(dx) * step
			else:
				# back high, in an arc
				var to: Vector2 = home.call()
				var dur := maxf(0.5, absf(to.x - _from.x) / speed)
				var k := clampf(_t / dur, 0.0, 1.0)
				var mid_y := floor_y - 120.0
				var x := lerpf(_from.x, to.x, k)
				var y := lerpf(lerpf(_from.y, mid_y, k), lerpf(mid_y, to.y, k), k)
				position = Vector2(x, y)
				if k >= 1.0:
					done.emit()
					queue_free()
					return
	_check_player()


func _check_player() -> void:
	if player == null or not is_instance_valid(player) or player.dead or _fade > 0.0:
		return
	var p: Vector2 = player.global_position
	match kind:
		"wave":
			var c := position + Vector2(0, -22.0 if not high else -76.0)
			if absf(p.x - c.x) < 12.0 + 10.0 and absf(p.y - c.y) < 22.0 + 13.0:
				player.hurt()
		"saber":
			if p.distance_to(position) < 24.0 + 10.0:
				player.hurt()
		"steed":
			var c := position + Vector2(0, -26.0 if not high else -84.0)
			if absf(p.x - c.x) < 32.0 + 10.0 and absf(p.y - c.y) < 22.0 + 13.0:
				player.hurt()


## Light for darkness.gd.
func light() -> Vector3:
	match kind:
		"wave":
			return Vector3(position.x, position.y - (22.0 if not high else 76.0), 90.0)
		"saber":
			return Vector3(position.x, position.y, 110.0)
	return Vector3(position.x, position.y - (26.0 if not high else 84.0), 100.0)


func _draw() -> void:
	match kind:
		"wave":
			var c := Vector2(0, -22.0 if not high else -76.0)
			draw_wave(self, c, dir, _t)
		"saber":
			draw_saber(self, Vector2.ZERO, _t * 14.0 * dir, 30.0)
		"steed":
			var y := 0.0 if not high else -58.0
			draw_set_transform(Vector2(0, y), 0.0, Vector2(dir, 1.0))
			modulate.a = minf(modulate.a, 0.75)
			PhantomArt.draw_horse(self, Vector2.ZERO, _t * 2.2, Color(1, 1, 1, 0.7), high)
			draw_set_transform(Vector2.ZERO)


## A glowing green crescent, `c` its middle, facing `d`.
static func draw_wave(ci: CanvasItem, c: Vector2, d: float, t: float) -> void:
	var pts := PackedVector2Array()
	for k in 9:
		var a := -1.2 + 2.4 * k / 8.0
		pts.append(c + Vector2(cos(a) * 16.0 * d, sin(a) * 26.0))
	for k in 9:
		var a := 1.2 - 2.4 * k / 8.0
		pts.append(c + Vector2((cos(a) * 7.0 - 2.0) * d, sin(a) * 20.0))
	ci.draw_colored_polygon(pts, Color(SABER, 0.35 + 0.1 * sin(t * 20.0)))
	var core := PackedVector2Array()
	for k in 9:
		var a := -1.1 + 2.2 * k / 8.0
		core.append(c + Vector2(cos(a) * 13.0 * d, sin(a) * 22.0))
	ci.draw_polyline(core, Color("eaffea"), 3.0)


## The lightsaber: a hilt at `c` and a glowing blade `len` long at angle `ang`
## (a thrown one spins round its middle, so `c` is the middle there).
static func draw_saber(ci: CanvasItem, c: Vector2, ang: float, half: float) -> void:
	var d := Vector2.from_angle(ang)
	var a := c - d * half
	var b := c + d * half
	ci.draw_line(a, b, Color(SABER, 0.25), 12.0)
	ci.draw_line(a, b, Color(SABER, 0.6), 7.0)
	ci.draw_line(a, b, Color("eaffea"), 3.0)
	ci.draw_line(c - d * (half + 10.0), c - d * half, Color("3a3a44"), 5.0)

