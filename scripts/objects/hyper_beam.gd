extends Node2D
## King Goliath's HYPERBEAM: a red brainwave beam from his eyes. First a thin
## line AIMs at the skull, then it LOCKs (stops following and flashes), then
## it FIREs along that line until it hits rock. A skull it hits has LEFT and
## RIGHT swapped for CONFUSE seconds... and a skull stuck in a web is KO'd.

const AIM := 1.0
const LOCK := 0.35
const FIRE := 0.45
const CONFUSE := 5.0
const REACH := 1600.0
const WIDTH := 14.0  # half the beam's width, skull included

var boss: Node2D  # has eye_point()
var player: Node2D
var is_solid: Callable
var _t := 0.0
var _dir := Vector2.RIGHT
var _hit := false
var _end := Vector2.ZERO


func _ready() -> void:
	add_to_group("boss_projectile")
	z_index = 5
	top_level = true
	Sfx.play("beam", 1.4)


func _physics_process(delta: float) -> void:
	_t += delta
	if boss == null or not is_instance_valid(boss):
		queue_free()
		return
	global_position = boss.eye_point()
	if _t < AIM and player:
		_dir = (player.global_position - global_position).normalized()
	_end = _ray_end()
	queue_redraw()
	if _t >= AIM + LOCK and _t - delta < AIM + LOCK:
		Sfx.play("beam", 0.8)
		Sfx.play("zap", 0.6)
	if _t >= AIM + LOCK and not _hit and player and not player.dead and not player.is_safe():
		if _segment_dist(player.global_position) < WIDTH:
			_hit = true
			if player.is_webbed():
				player.hurt()
			else:
				player.confuse(CONFUSE)
	if _t >= AIM + LOCK + FIRE:
		queue_free()


func is_firing() -> bool:
	return _t >= AIM + LOCK


func _ray_end() -> Vector2:
	var p := global_position
	var step := _dir * 8.0
	var d := 0.0
	# start a little way out, so the boss's own rock never stops it
	p += _dir * 24.0
	while d < REACH:
		if is_solid.is_valid() and is_solid.call(p):
			return p
		p += step
		d += 8.0
	return p


func _segment_dist(q: Vector2) -> float:
	var a := global_position
	var ab := _end - a
	var k := clampf((q - a).dot(ab) / maxf(ab.length_squared(), 1.0), 0.0, 1.0)
	return q.distance_to(a + ab * k)


func _draw() -> void:
	var end := _end - global_position
	if _t < AIM:
		var a := 0.35 + 0.25 * sin(_t * 30.0)
		draw_line(Vector2.ZERO, end, Color(1.0, 0.15, 0.2, a), 2.5)
	elif _t < AIM + LOCK:
		var on := int(_t * 20.0) % 2 == 0
		draw_line(Vector2.ZERO, end, Color(1.0, 0.2, 0.25, 0.9 if on else 0.3), 3.0)
	else:
		var k := (_t - AIM - LOCK) / FIRE
		var w := 22.0 * (1.0 - k * 0.6)
		draw_line(Vector2.ZERO, end, Color(1.0, 0.1, 0.15, 0.3), w + 12.0)
		draw_line(Vector2.ZERO, end, Color(1.0, 0.15, 0.2, 0.85), w)
		draw_line(Vector2.ZERO, end, Color(1.0, 0.75, 0.75), w * 0.35)
		# brainwaves rippling along it
		var n := int(end.length() / 26.0)
		var side := _dir.orthogonal()
		for i in n:
			var q := _dir * (i * 26.0 + fmod(_t * 400.0, 26.0))
			draw_line(q - side * w * 0.8, q + side * w * 0.8 + _dir * 6.0, Color(1, 0.6, 0.6, 0.5), 2.0)
		draw_circle(end, w * 0.7, Color(1.0, 0.3, 0.3, 0.6))
