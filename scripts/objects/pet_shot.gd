extends Node2D
## Things pets throw (scripts/objects/pet.gd):
##   wool   the sheep's toxic wool: flies at an enemy, the acid melts it (smite)
##   egg    the dinosaur's egg: arcs at an enemy (or the boss), lands, hatches a
##          baby dino (scripts/objects/baby_dino.gd)
##   swirl  the shapeshifter's hypno swirl: homes in on the boss (pet_hit_boss)

const PetArt = preload("res://scripts/pet_art.gd")

const SPEED := 380.0
const GRAVITY := 900.0
const LIFE := 3.0
const HATCH := 0.7

var kind := "wool"
var level: Node2D
var pet: Node2D
var target: Node2D
var _vel := Vector2.ZERO
var _t := 0.0
var _landed := -1.0  # the egg: time it landed (-1 = flying)


func _ready() -> void:
	z_index = 5


## Sets off toward the target.
func aim() -> void:
	var to: Vector2 = target.global_position - global_position
	if kind == "egg":
		var flight := clampf(absf(to.x) / 300.0, 0.45, 1.1)
		_vel = Vector2(to.x / flight, to.y / flight - 0.5 * GRAVITY * flight)
	else:
		_vel = to.normalized() * SPEED


func _physics_process(delta: float) -> void:
	_t += delta
	queue_redraw()
	if _t > LIFE + (HATCH if kind == "egg" else 0.0):
		queue_free()
		return
	if kind == "egg" and _landed >= 0.0:
		if _t - _landed >= HATCH:
			if is_instance_valid(pet):
				pet.hatch(global_position)
			Sfx.play("hatch")
			level._puff(global_position, Color("f4ecd0"))
			queue_free()
		return
	var homing := is_instance_valid(target) and not target.is_queued_for_deletion()
	if kind == "egg":
		_vel.y += GRAVITY * delta
	elif homing:
		var want: Vector2 = (target.global_position - global_position).normalized() * SPEED
		_vel = _vel.lerp(want, minf(1.0, delta * (6.0 if kind == "swirl" else 3.0)))
	var next := global_position + _vel * delta
	if level.is_solid_at(next):
		if kind == "egg" and _vel.y > 0.0:
			global_position.y = floorf(next.y / 32.0) * 32.0 - 7.0
			_landed = _t
			return
		if kind == "wool":
			level._puff(global_position, Color("9ee05a"))
			Sfx.play("splat", 1.4)
		queue_free()
		return
	global_position = next
	# hitting something
	if kind == "swirl":
		if homing and target.global_position.distance_to(global_position) < 46.0:
			level.pet_hit_boss(1)
			level._puff(global_position, Color("c890ff"))
			queue_free()
		return
	for o in level.mobs():
		if o.global_position.distance_to(global_position) < 22.0:
			if kind == "wool":
				level._puff(o.global_position, Color("9ee05a"))
				Sfx.play("fizz")
			level.smite(o)
			if kind == "wool":
				queue_free()
				return
	if kind == "egg" and homing and target == level.boss and target.global_position.distance_to(global_position) < 40.0:
		level.pet_hit_boss(1)


func _draw() -> void:
	match kind:
		"wool":
			var spin := _t * 9.0
			for i in 5:
				var a := spin + i * TAU / 5.0
				draw_circle(Vector2(cos(a), sin(a)) * 4.0, 4.5, Color("d9f2a8"))
			draw_circle(Vector2.ZERO, 4.0, Color("b8e880"))
			draw_circle(Vector2(1, -1), 1.5, Color("6ec83a"))
		"egg":
			var wob := 0.0
			if _landed >= 0.0:
				wob = sin(_t * 30.0) * 0.25
			draw_set_transform(Vector2.ZERO, wob)
			var pts := PackedVector2Array()
			for i in 14:
				var a := TAU * i / 14.0
				pts.append(Vector2(cos(a) * 6.0, sin(a) * (8.0 if sin(a) < 0.0 else 6.5)))
			draw_colored_polygon(pts, Color("0b0a10"))
			for i in pts.size():
				pts[i] *= 0.8
			draw_colored_polygon(pts, Color("f4ecd0"))
			draw_rect(Rect2(-3, -3, 2, 2), Color("7cc85a"))
			draw_rect(Rect2(1, 1, 2, 2), Color("7cc85a"))
			draw_set_transform(Vector2.ZERO)
		"swirl":
			for i in 3:
				var r := 4.0 + i * 3.0
				draw_arc(Vector2.ZERO, r, _t * 8.0 + i, _t * 8.0 + i + PI * 1.3, 10, Color("c890ff", 0.9 - i * 0.2), 2.0)
			draw_circle(Vector2.ZERO, 2.5, PetArt.MYTHIC)
