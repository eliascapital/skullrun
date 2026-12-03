extends Node2D
## The Dragon skin's power (press C): a fireball that flies straight ahead and
## beats the first enemy it touches, just like a stomp would. It only hurts
## enemies a stomp or ground slam can beat (anything with `slam_hit()`), so
## trolls, ghosts, bats, wraiths, the Reaper and the bosses shrug it off.
## Stops at walls.

const SPEED := 520.0
const LIFE := 0.9  # about 15 tiles
const REACH := Vector2(22.0, 26.0)  # how close an enemy must be to get hit

var direction := 1.0
var level: Node  # set by the player
var _age := 0.0
var _done := false


func _ready() -> void:
	z_index = 4


func _physics_process(delta: float) -> void:
	_age += delta
	queue_redraw()
	if _done:
		if _age > 0.25:
			queue_free()
		return
	position.x += direction * SPEED * delta
	if _age > LIFE or _hits_wall():
		_poof()
		return
	var objects := level.get_node_or_null("Objects") if level != null else null
	if objects == null:
		return
	for o in objects.get_children():
		if not o.has_method("slam_hit") or not o is Node2D:
			continue
		var d: Vector2 = (o as Node2D).global_position - global_position
		if absf(d.x) < REACH.x and absf(d.y) < REACH.y:
			o.slam_hit()
			_poof()
			return


func _hits_wall() -> bool:
	return level != null and level.has_method("is_solid_at") \
		and level.is_solid_at(global_position + Vector2(direction * 8.0, 0))


func _poof() -> void:
	_done = true
	_age = 0.0
	Sfx.play("boom", 1.6)


func _draw() -> void:
	if _done:
		# a puff of sparks
		var k := _age / 0.25
		for i in 8:
			var a := TAU * i / 8.0
			var p := Vector2(cos(a), sin(a)) * (6.0 + k * 22.0)
			draw_rect(Rect2(p - Vector2(2, 2), Vector2(4, 4)), Color(Color("ffb020"), 1.0 - k))
		return
	# a flickering blob of fire with a trail, in chunky pixels like the skin
	var cols := [Color("fff0a0"), Color("ffd040"), Color("ff8c2a"), Color("e0242a")]
	for i in 5:
		var s := 9.0 - i * 1.5
		var p := Vector2(-direction * i * 7.0, sin(_age * 30.0 + i * 1.7) * 2.0)
		draw_rect(Rect2(p - Vector2(s, s) * 0.5, Vector2(s, s)), Color(cols[mini(i, 3)], 1.0 - i * 0.16))
	draw_circle(Vector2.ZERO, 16.0, Color(1.0, 0.6, 0.2, 0.18))
	draw_rect(Rect2(Vector2(-6, -6), Vector2(12, 12)), Color("ff8c2a"))
	draw_rect(Rect2(Vector2(-4, -4), Vector2(8, 8)), Color("ffd040"))
	draw_rect(Rect2(Vector2(-2 + direction, -2), Vector2(4, 4)), Color("fff0a0"))
