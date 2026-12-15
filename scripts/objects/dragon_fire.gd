extends Node2D
## The Dragon skin's power (press C): a fireball that flies straight ahead and
## beats the first enemy it touches, just like a stomp would. It only hurts
## enemies a stomp or ground slam can beat (anything with `slam_hit()`), so
## trolls, ghosts, bats, wraiths, the Reaper and the bosses shrug it off.
## Stops at walls. Team skin abilities throw it too, with another `look`
## ("bread", "bone", "potion", "head", "slime" for Tim the Frog, or "spit"
## for what Risaan spits out).

const Abilities = preload("res://scripts/abilities.gd")
const SPEED := 520.0
const LIFE := 0.9  # about 15 tiles
const REACH := Vector2(22.0, 26.0)  # how close an enemy must be to get hit

var direction := 1.0
var look := "fire"
var level: Node  # set by the player
## Jett's bread: flies out, then comes back to him (`thrower`), going through
## every enemy and hitting each one once.
var boomerang := false
var thrower: Node2D
const OUT_TIME := 0.5
var _back := false
var _hit: Array = []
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
	if boomerang:
		_fly_boomerang(delta)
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


func _fly_boomerang(delta: float) -> void:
	if not _back:
		position.x += direction * SPEED * 1.1 * delta
		if _age > OUT_TIME or _hits_wall():
			_back = true
	elif thrower == null or not is_instance_valid(thrower) or _age > 3.0:
		_poof()
		return
	else:
		var to := thrower.global_position - global_position
		if to.length() < 18.0:
			queue_free()
			return
		global_position += to.normalized() * SPEED * 1.2 * delta
	var objects := level.get_node_or_null("Objects") if level != null else null
	if objects == null:
		return
	for o in objects.get_children():
		if o in _hit or not o.has_method("slam_hit") or not o is Node2D:
			continue
		var d: Vector2 = (o as Node2D).global_position - global_position
		if absf(d.x) < REACH.x and absf(d.y) < REACH.y:
			_hit.append(o)
			o.slam_hit()
			Sfx.play("stomp", 1.6)


func _hits_wall() -> bool:
	return level != null and level.has_method("is_solid_at") \
		and level.is_solid_at(global_position + Vector2(direction * 8.0, 0))


func _poof() -> void:
	_done = true
	_age = 0.0
	Sfx.play("boom" if look == "fire" else "stomp", 1.6)


func _draw() -> void:
	if _done:
		# a puff of sparks
		var k := _age / 0.25
		var spark := Color("ffb020") if look == "fire" else Color("f6dfa6") if look == "bread" \
			else Color("6fe04a") if look == "slime" else Color(0.85, 0.85, 0.8)
		for i in 8:
			var a := TAU * i / 8.0
			var p := Vector2(cos(a), sin(a)) * (6.0 + k * 22.0)
			draw_rect(Rect2(p - Vector2(2, 2), Vector2(4, 4)), Color(spark, 1.0 - k))
		return
	if look == "slime":
		# Tim's slime wobbles instead of spinning, with drops flying off behind
		for i in 3:
			var p := Vector2(-direction * (10.0 + i * 7.0), sin(_age * 25.0 + i * 2.0) * 3.0)
			draw_circle(p, 3.0 - i * 0.7, Color(Color("6fe04a"), 0.8 - i * 0.2))
		var w := 1.0 + sin(_age * 30.0) * 0.12
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(w, 2.0 - w))
		Abilities.draw_slime(self, Vector2.ZERO, 1.1, 1.0)
		draw_set_transform(Vector2.ZERO)
		return
	if look != "fire":
		_draw_thrown()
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


## Everything that isn't fire spins as it flies.
func _draw_thrown() -> void:
	draw_set_transform(Vector2.ZERO, _age * 14.0 * direction)
	match look:
		"bread":
			draw_rect(Rect2(-9, -4, 18, 11), Color("b8742e"))
			draw_circle(Vector2(-4.5, -4), 5.0, Color("b8742e"))
			draw_circle(Vector2(4.5, -4), 5.0, Color("b8742e"))
			draw_rect(Rect2(-7, -3, 14, 8), Color("f6dfa6"))
			draw_circle(Vector2(-4.5, -4), 3.4, Color("f6dfa6"))
			draw_circle(Vector2(4.5, -4), 3.4, Color("f6dfa6"))
		"bone":
			draw_line(Vector2(-9, 0), Vector2(9, 0), Color("ece4d0"), 4.0)
			for x in [-9.0, 9.0]:
				draw_circle(Vector2(x, -2.5), 3.0, Color("ece4d0"))
				draw_circle(Vector2(x, 2.5), 3.0, Color("ece4d0"))
		"potion":
			draw_circle(Vector2(0, 2), 7.0, Color("c77dff"))
			draw_rect(Rect2(-2.5, -9, 5, 6), Color("8a6a3a"))
			draw_circle(Vector2(-2, 0), 2.0, Color(1, 1, 1, 0.6))
		"head":
			draw_circle(Vector2.ZERO, 9.0, Color("8fbf6a"))
			draw_rect(Rect2(-5, -3, 3, 3), Color("2a1a10"))
			draw_rect(Rect2(2, -3, 3, 3), Color("2a1a10"))
		_:  # "spit": a slobbery ball of whatever Risaan ate
			draw_circle(Vector2.ZERO, 10.0, Color("9a93aa"))
			draw_circle(Vector2(-3, -3), 4.0, Color("c8c2d6"))
			draw_circle(Vector2(5, 4), 3.0, Color("7cd0a0"))
	draw_set_transform(Vector2.ZERO)
