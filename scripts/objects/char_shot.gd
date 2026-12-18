extends Node2D
## Charlotte the Music Goddess's things that fly about (charlotte.gd):
##   "mic"   - a mini microphone dropping from the ceiling (MIC DROP). It shows a
##             warning at the ceiling and a shadow on the floor first (`delay`).
##   "laser" - a quick pink laser bolt (SONDURUS SCREECH). Pops on walls.
##   "cd"    - a spinning CD (CD SPIN) that rebounds off walls, floor and ceiling
##             `bounces` times, then flies off and pops at the next wall.
##   "glow"  - a glowstick thrown in an arc (GLOWSTICK THROW). It lands and lies
##             on the floor glowing (harmless) before it fades.
##   "wave"  - a sound wave from the subwoofer (SUBWOOFER SMASH). Pops on walls.
##   "sub"   - the subwoofer itself, thrown in an arc. It lands with a boom and
##             sends shockwaves along the floor.
## Everything hurts the skull while it flies, and is in group `boss_projectile`
## (cleared when she's hit or the skull respawns).

const Art = preload("res://scripts/objects/charlotte_art.gd")
const BossShockwave = preload("res://scripts/objects/boss_shockwave.gd")

const GRAVITY := 1300.0

var kind := "laser"
var velocity := Vector2.ZERO
var player: Node2D
var is_solid: Callable
var delay := 0.0  # "mic": the warning before it falls
var floor_y := 0.0  # "mic": where its shadow goes
var bounces := 4  # "cd"
var color := Color("ff4fd8")
var life := 6.0

var _t := 0.0
var _gone := -1.0  # >= 0: popping / lying on the floor
var _landed := false
var _spin := 0.0
var _home := Vector2.ZERO


func _ready() -> void:
	add_to_group("boss_projectile")
	z_index = 3
	_home = position


func _radius() -> float:
	match kind:
		"mic": return 9.0
		"laser": return 5.0
		"cd": return 10.0
		"glow": return 8.0
		"wave": return 14.0
		"sub": return 30.0
	return 8.0


func _physics_process(delta: float) -> void:
	_t += delta
	queue_redraw()
	if _gone >= 0.0:
		_gone += delta
		if _gone > (1.2 if kind == "glow" and _landed else 0.25):
			queue_free()
		return
	if _t > life:
		_pop()
		return
	_spin += delta * (14.0 if kind == "cd" else 9.0)
	match kind:
		"mic":
			if _t < delay:
				return
			velocity.y += GRAVITY * delta
			position += velocity * delta
			if _solid(position + Vector2(0, 8)):
				Sfx.play("crumble", 1.6)
				_pop()
				return
		"glow", "sub":
			velocity.y += GRAVITY * (0.8 if kind == "sub" else 1.0) * delta
			var nxt := position + velocity * delta
			if _solid(nxt + Vector2(0, _radius() * 0.6)) and velocity.y > 0.0:
				_land()
				return
			if _solid(nxt):
				velocity.x = -velocity.x * 0.3
				nxt.x = position.x
			position = nxt
		"cd":
			var nx := position + Vector2(velocity.x * delta, 0)
			if _solid(nx + Vector2(signf(velocity.x) * 10.0, 0)):
				if not _bounce():
					return
				velocity.x = -velocity.x
			else:
				position.x = nx.x
			var ny := position + Vector2(0, velocity.y * delta)
			if _solid(ny + Vector2(0, signf(velocity.y) * 10.0)):
				if not _bounce():
					return
				velocity.y = -velocity.y
			else:
				position.y = ny.y
		_:
			position += velocity * delta
			if _solid(position):
				_pop()
				return
	_hit_player()


func _bounce() -> bool:
	bounces -= 1
	if bounces < 0:
		_pop()
		return false
	Sfx.play("click", 1.6)
	return true


func _solid(p: Vector2) -> bool:
	return is_solid.is_valid() and is_solid.call(p)


func _hit_player() -> void:
	if player == null or player.dead:
		return
	var d: Vector2 = player.global_position - position
	if kind == "wave":
		# a wide ring: only its front edge hurts
		var r := _radius()
		if d.length() < r + 9.0:
			player.hurt()
		return
	var r := _radius()
	if absf(d.x) < r + 9.0 and absf(d.y) < r + 11.0:
		player.hurt()
		if kind == "laser" or kind == "glow" or kind == "mic":
			_pop()


func _land() -> void:
	_landed = true
	if kind == "sub":
		Sfx.play("boom", 0.6)
		Sfx.play("slam", 0.7)
		var lvl := get_parent().get_parent()
		if lvl and lvl.has_method("shake"):
			lvl.shake(12.0, 0.4)
		for d in [-1.0, 1.0]:
			var w := BossShockwave.new()
			w.dir = d
			w.tint = Art.GREEN
			w.is_solid = is_solid
			w.position = Vector2(position.x + d * 34.0, _floor_under())
			get_parent().add_child(w)
		_gone = 0.0
		return
	# a glowstick lies where it fell
	position.y = _floor_under() - 3.0
	velocity = Vector2.ZERO
	_gone = 0.0
	Sfx.play("tick", 1.4)


func _floor_under() -> float:
	var y := position.y
	for i in 12:
		if _solid(Vector2(position.x, y + 4.0)):
			break
		y += 4.0
	return floorf((y + 4.0) / 32.0) * 32.0


func _pop() -> void:
	if _gone < 0.0:
		_gone = 0.0


func light() -> Vector3:
	return Vector3(position.x, position.y, 40.0)


func _draw() -> void:
	var fade := 1.0
	if _gone >= 0.0:
		if kind == "glow" and _landed:
			fade = 1.0 - _gone / 1.2
			Art.draw_glowstick(self, Vector2.ZERO, 0.0, Color(color, fade), 1.0)
			return
		fade = 1.0 - _gone / 0.25
		draw_circle(Vector2.ZERO, _radius() * (1.0 + (1.0 - fade)), Color(color, 0.4 * fade))
		return
	match kind:
		"mic":
			if _t < delay:
				# a blinking warning at the ceiling and its shadow on the floor
				var on := int(_t * 10.0) % 2 == 0
				draw_colored_polygon(PackedVector2Array([Vector2(-8, -2), Vector2(8, -2), Vector2(0, 10)]),
					Color("ffd23f") if on else Color("ff4fd8"))
				var fy := floor_y - position.y
				var k := clampf(_t / maxf(delay, 0.01), 0.0, 1.0)
				draw_rect(Rect2(-6 - 6 * k, fy - 3, 12 + 12 * k, 3), Color(0, 0, 0, 0.25 + 0.35 * k))
				draw_rect(Rect2(-2, fy - 3, 4, 3), Color("ff4fd8") if on else Color("ffd23f"))
				return
			Art.draw_mic(self, Vector2(0, 6), -PI * 0.5, 1.0, false, _t)
		"laser":
			var d := velocity.normalized() * 16.0
			draw_line(-d, d, Color(color, 0.35), 9.0)
			draw_line(-d, d, color, 4.0)
			draw_line(-d * 0.6, d * 0.6, Color.WHITE, 2.0)
		"cd":
			Art.draw_cd(self, Vector2.ZERO, _spin, 1.0)
		"glow":
			Art.draw_glowstick(self, Vector2.ZERO, _spin, color, 1.0)
		"wave":
			var a := velocity.angle()
			var r := _radius()
			draw_arc(Vector2.ZERO - velocity.normalized() * r, r * 1.4, a - 0.8, a + 0.8, 10, Color(Art.GREEN, 0.35), 9.0)
			draw_arc(Vector2.ZERO - velocity.normalized() * r, r * 1.4, a - 0.8, a + 0.8, 10, Art.GREEN.lightened(0.3), 3.0)
			Art.draw_note(self, Vector2(0, 2), 0.9, Color.WHITE)
		"sub":
			draw_set_transform(Vector2.ZERO, _spin * 0.25, Vector2.ONE)
			Art.draw_subwoofer(self, Vector2.ZERO, 60.0, sin(_t * 20.0), _t)
			draw_set_transform(Vector2.ZERO)
