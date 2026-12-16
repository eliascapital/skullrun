extends Node2D
## The Ultimate Alien's UFO Blast (Space Pack legendary, power "ufo"): a UFO
## swoops in over the skull, charges up, then a big green beam ZAPS every
## enemy within RADIUS of the skull (level.smite, so they're gone for good).
## Bosses are never hit (level.mobs() leaves them out). Then it zooms away.

const RADIUS := 10.0 * 32.0  # enemies this close to the skull are blasted
const HOVER := 140.0  # how far above the skull it hovers
const IN_TIME := 0.45
const CHARGE_TIME := 0.55
const BEAM_TIME := 0.6
const OUT_TIME := 0.5

var level: Node
var player: Node2D

var _t := 0.0
var _blasted := false
var _centre := Vector2.ZERO  # where the blast was (global)


func _ready() -> void:
	z_index = 6


func _physics_process(delta: float) -> void:
	_t += delta
	var target := global_position
	if player != null and is_instance_valid(player):
		target = player.global_position + Vector2(0, -HOVER)
	if _t < IN_TIME:
		# swoop down from high up
		var k := _t / IN_TIME
		global_position = target + Vector2(-220.0 * (1.0 - k), -260.0 * (1.0 - k) * (1.0 - k))
	elif _t < IN_TIME + CHARGE_TIME + BEAM_TIME:
		global_position = global_position.lerp(target, minf(1.0, 10.0 * delta))
	else:
		var k := (_t - IN_TIME - CHARGE_TIME - BEAM_TIME) / OUT_TIME
		global_position += Vector2(700.0, -500.0) * delta * (0.4 + k)
	if not _blasted and _t >= IN_TIME + CHARGE_TIME:
		_blast()
	if _t >= IN_TIME + CHARGE_TIME + BEAM_TIME + OUT_TIME:
		queue_free()
	queue_redraw()


func _blast() -> void:
	_blasted = true
	_centre = player.global_position if player != null and is_instance_valid(player) else global_position
	Sfx.play("zap", 0.8)
	Sfx.play("boom", 0.7)
	if level == null or not level.has_method("mobs"):
		return
	for o in level.mobs():
		if (o as Node2D).global_position.distance_to(_centre) < RADIUS:
			level.smite(o)
	if level.has_method("shake"):
		level.shake(8.0, 0.4)


func _draw() -> void:
	var beam_k := _t - IN_TIME - CHARGE_TIME
	if _t >= IN_TIME and beam_k < 0.0:
		# charging: a thin flickering beam
		var a := 0.25 + 0.25 * sin(_t * 40.0)
		draw_colored_polygon(PackedVector2Array([Vector2(-5, 8), Vector2(5, 8), Vector2(14, HOVER + 10),
			Vector2(-14, HOVER + 10)]), Color(Color("7cff6b"), a))
	elif beam_k >= 0.0 and beam_k < BEAM_TIME:
		var k := beam_k / BEAM_TIME
		var a := 1.0 - k
		draw_colored_polygon(PackedVector2Array([Vector2(-12, 8), Vector2(12, 8), Vector2(70, HOVER + 30),
			Vector2(-70, HOVER + 30)]), Color(Color("7cff6b"), 0.45 * a))
		draw_colored_polygon(PackedVector2Array([Vector2(-5, 8), Vector2(5, 8), Vector2(26, HOVER + 30),
			Vector2(-26, HOVER + 30)]), Color(Color("e8ffd8"), 0.6 * a))
		# the blast ring rushing out
		var c := to_local(_centre)
		var r := RADIUS * minf(1.0, k * 2.2)
		draw_arc(c, r, 0.0, TAU, 64, Color(Color("7cff6b"), 0.8 * a), 6.0, true)
		draw_arc(c, r * 0.8, 0.0, TAU, 48, Color(Color("e8ffd8"), 0.5 * a), 3.0, true)
	draw_ufo(self, Vector2.ZERO, 1.0, _t, 1.0)


## A flying saucer with a little alien in the dome, centred on `c` (`s` = scale).
static func draw_ufo(ci: CanvasItem, c: Vector2, s: float, time: float, a: float) -> void:
	var glass := Color(Color("9ae8ff"), 0.75 * a)
	# the dome, with the pilot inside
	var dome := PackedVector2Array()
	for i in 13:
		var ang := PI + PI * i / 12.0
		dome.append(c + Vector2(cos(ang) * 14.0, sin(ang) * 13.0 - 2.0) * s)
	ci.draw_colored_polygon(dome, glass)
	ci.draw_circle(c + Vector2(0, -6) * s, 5.0 * s, Color(Color("9ad8b0"), a))
	ci.draw_circle(c + Vector2(-2, -6.5) * s, 1.6 * s, Color(Color("0b0a14"), a))
	ci.draw_circle(c + Vector2(2, -6.5) * s, 1.6 * s, Color(Color("0b0a14"), a))
	ci.draw_line(c + Vector2(-8, -10) * s, c + Vector2(-5, -6) * s, Color(1, 1, 1, 0.6 * a), 2.0 * s)
	# the saucer
	var disc := PackedVector2Array()
	for i in 24:
		var ang := TAU * i / 24.0
		disc.append(c + Vector2(cos(ang) * 30.0, sin(ang) * 7.0) * s)
	ci.draw_colored_polygon(disc, Color(Color("8a92a2"), a))
	var top := PackedVector2Array()
	for i in 13:
		var ang := PI + PI * i / 12.0
		top.append(c + Vector2(cos(ang) * 28.0, sin(ang) * 5.0 - 1.0) * s)
	ci.draw_colored_polygon(top, Color(Color("c8ccd8"), a))
	# blinking lights round the rim
	for i in 7:
		var x := -24.0 + i * 8.0
		var on := int(time * 8.0 + i) % 3 == 0
		ci.draw_circle(c + Vector2(x, 3.0) * s, 2.2 * s,
			Color(Color("ffe14d") if on else Color("ff5a7a"), a))
