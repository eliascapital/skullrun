extends Node2D
## A baby dino, hatched from the Giant Dinosaur's egg (scripts/objects/pet.gd).
## It scampers at the nearest enemy and bites it (smite), or nips at the boss
## in a boss fight (level.pet_hit_boss), then poofs after LIFE seconds.
## `position` is its feet. No physics: it hops along over the ground.

const T := 32
const PetArt = preload("res://scripts/pet_art.gd")

const LIFE := 8.0
const SPEED := 190.0
const SIZE := 0.75

var level: Node2D
var pet: Node2D
var _t := 0.0
var _face := 1.0
var _bite := 0.0
var _target: Node2D = null


func _ready() -> void:
	z_index = 4


func _physics_process(delta: float) -> void:
	_t += delta
	_bite -= delta
	queue_redraw()
	if _t > LIFE:
		level._puff(global_position + Vector2(0, -10), Color("4fae4a"))
		queue_free()
		return
	if _target == null or not is_instance_valid(_target) or _target.is_queued_for_deletion():
		_target = _find()
	if _target == null:
		return
	var goal: Vector2 = _target.global_position + Vector2(0, 10)
	var d := goal - global_position
	_face = signf(d.x + 0.01)
	global_position += d.limit_length(SPEED * delta)
	var is_boss: bool = _target == level.boss
	if is_boss:
		if d.length() < 48.0 and _bite <= 0.0:
			_bite = 1.2
			level.pet_hit_boss(1)
			Sfx.play("nom", 1.6)
			global_position.x -= _face * 30.0
	elif d.length() < 22.0:
		level.smite(_target)
		Sfx.play("nom", 1.5)
		_target = null


func _find() -> Node2D:
	var best: Node2D = null
	var best_d := 10.0 * T
	for o in level.mobs():
		var dist: float = o.global_position.distance_to(global_position)
		if dist < best_d:
			best = o
			best_d = dist
	if best == null and is_instance_valid(pet) and pet.fight_boss():
		return pet.fight_boss()
	return best


func _draw() -> void:
	var hop := -absf(sin(_t * 12.0)) * 4.0
	var a := clampf((LIFE - _t) * 2.0, 0.0, 1.0)
	PetArt.draw(self, "dino", Vector2(0, hop), SIZE, _face, int(_t * 8.0) % 2, 3, Color(1, 1, 1, a))
