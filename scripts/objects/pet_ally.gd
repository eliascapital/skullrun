extends Node2D
## One of the Shapeshifter's hypnotized enemies (scripts/objects/pet.gd). The
## army is saved (Game.pet_army), so it follows you into every level. Allies
## trail the skull in a line, dart at enemies nearby and beat them (smite),
## and chip at bosses (level.pet_hit_boss). They can't be beaten. They're drawn
## with the level editor's pictures of the enemy, in hypno purple, with
## swirly eyes. `position` is its feet.

const T := 32
const EditorIcons = preload("res://scripts/ui/editor_icons.gd")
const CalvinArt = preload("res://scripts/calvin_art.gd")

const SCALE := 0.75
const SPEED := 300.0
const TINT := Color(0.78, 0.6, 1.0)

var kind := ""
var slot := 0
var level: Node2D
var player: Node2D
var _t := 0.0
var _face := 1.0
var _cool := 0.5
var _target: Node2D = null


func _ready() -> void:
	z_index = 3
	self_modulate = TINT


func _physics_process(delta: float) -> void:
	_t += delta
	_cool -= delta
	queue_redraw()
	if player.dead or player.held:
		return
	if float(player.get("hexed")) > 0.0:
		_target = null  # the Whispering Willow's Terror: no fighting
	if _target != null and (not is_instance_valid(_target) or _target.is_queued_for_deletion()):
		_target = null
	if _target == null and _cool <= 0.0 and float(player.get("hexed")) <= 0.0:
		_target = _find()
	var goal: Vector2
	if _target:
		goal = _target.global_position + Vector2(0, 12)
	else:
		var back := -float(player.facing)
		goal = player.global_position + Vector2(back * (70.0 + 30.0 * slot), 13.0 - 10.0 * (slot % 2))
	if global_position.distance_to(player.global_position) > 15 * T:
		global_position = goal
		reset_physics_interpolation()
	var d := goal - global_position
	if absf(d.x) > 2.0:
		_face = signf(d.x)
	if _target:
		global_position += d.limit_length(SPEED * delta)
		if _target == level.boss:
			if d.length() < 56.0:
				level.pet_hit_boss(1)
				_target = null
				_cool = 2.5
				Sfx.play("stomp", 1.4)
		elif d.length() < 24.0:
			level.smite(_target)
			_target = null
			_cool = 1.4
			Sfx.play("stomp", 1.3)
	else:
		global_position += d * minf(1.0, delta * 5.0)


func _find() -> Node2D:
	var best: Node2D = null
	var best_d := 6.0 * T
	for o in level.mobs():
		var dist: float = o.global_position.distance_to(player.global_position)
		if dist < best_d:
			best = o
			best_d = dist
	if best == null and level.boss != null and is_instance_valid(level.boss) and level.boss_fight_on() \
			and (level.boss as Node2D).global_position.distance_to(player.global_position) < 9 * T:
		return level.boss
	return best


func _draw() -> void:
	draw_kind(self, kind, Vector2(0, -absf(sin(_t * 8.0)) * 2.0), SCALE, _face, level.colors)
	# swirly hypno eyes over its head
	var top := Vector2(0, -bottom_height(kind) * SCALE - 6.0)
	draw_arc(top, 4.0, _t * 6.0, _t * 6.0 + PI * 1.5, 8, Color("c890ff"), 1.5)
	draw_arc(top, 2.0, -_t * 6.0, -_t * 6.0 + PI * 1.5, 6, Color("2ef0e6"), 1.5)


## How far the enemy's picture reaches above its feet.
static func bottom_height(k: String) -> float:
	var ch: String = CalvinArt.KIND_CHAR.get(k, "S")
	var b := EditorIcons.bounds(ch)
	return b.size.y


## Draws enemy `k` (a script name, like "skeleton") standing on `feet`
## (the hypno tint is the node's self_modulate).
static func draw_kind(ci: CanvasItem, k: String, feet: Vector2, s: float, face: float, colors: Dictionary) -> void:
	var ch: String = CalvinArt.KIND_CHAR.get(k, "S")
	var b := EditorIcons.bounds(ch)
	var off := EditorIcons.offset(ch)
	var mid_x := b.position.x + b.size.x * 0.5 - off.x
	var bottom := b.end.y - off.y
	var sc := Vector2(s * (1.0 if face >= 0.0 else -1.0), s)
	ci.draw_set_transform(feet - Vector2(mid_x * sc.x, bottom * s), 0.0, sc)
	EditorIcons.draw_object(ci, ch, colors)
	ci.draw_set_transform(Vector2.ZERO)
