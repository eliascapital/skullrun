extends Node2D
## The pet that comes with you (scripts/pets.gd, Game.pet_for_level()). It has
## no physics: it trails the skull, standing on the ground under it when there
## is some (walkers) or hovering beside it (flyers). `position` is its feet.
##
##   sheep    throws toxic wool (PetShot "wool") at enemies, one tuft at a time
##            (3 tufts); eats an enemy to grow its wool back (5 s between
##            meals). 50 health against enemies.
##   robot    lasers out of its eyes; each shot has a 35% chance to overheat and
##            zap every enemy nearby with lightning. 25 health; when beaten it
##            catches fire and falls to the ground.
##   dino     gobbles any enemy that comes near, again and again, and spits eggs
##            that hatch baby dinos (scripts/objects/baby_dino.gd). Can't be beaten.
##   shifter  turns into an enemy and hypnotizes it: it joins your army
##            (Game.pet_army, scripts/objects/pet_ally.gd), which comes with you
##            to every level. Can't be beaten.
##   cats     MJ and Moon: two cats, one node each (`cat` = which one). They
##            wander round the skull on their own, run at enemies and swipe
##            them; DOWN on the ground calls them back for CALL_TIME seconds.
##            Can't be beaten.
##   angel    floats over you in THE HORDE (the lives are in scripts/horde.gd).
##   the rest just follow you around (their buffs are in Game.pet_buff).
## Pets with "scared" run off when a boss fight starts. The dinosaur, the
## shapeshifter's swirls and the army chip at bosses: level.pet_hit_boss().

const T := 32
const Pets = preload("res://scripts/pets.gd")
const PetArt = preload("res://scripts/pet_art.gd")
const PetShot = preload("res://scripts/objects/pet_shot.gd")
const PetAlly = preload("res://scripts/objects/pet_ally.gd")
const BabyDino = preload("res://scripts/objects/baby_dino.gd")
const Abilities = preload("res://scripts/abilities.gd")
const FONT = preload("res://assets/fonts/rubik_medium.tres")

const FLYERS := ["robot", "angel", "owl", "ladybug", "shifter"]
const MOB_HIT := 5  # health an enemy's touch takes from a pet
const HIT_GRACE := 1.0
const WOOL_MAX := 3
const EAT_WAIT := 5.0  # the sheep's wait between meals
const OVERHEAT := 0.35  # the robot's chance to overheat on each shot
const BABY_MAX := 4
const CAT_ROAM := 9 * T  # how far from the skull the cats wander
const CAT_SEE := 7 * T  # how far a cat spots an enemy
const CALL_TIME := 4.0  # seconds the cats stay by you after you call them

var level: Node2D
var player: Node2D
var id := ""
var cat := ""  # a "pair" pet's animal (its PetArt id), or ""
var art := ""  # the picture: `cat`, or the pet's own id
var data := {}
var hp := 0
var max_hp := 0
var face := 1.0
var wool := WOOL_MAX
var form := ""  # the shapeshifter's current look (an enemy's map character, "" = its own)
var allies: Array = []

var _t := 0.0
var _state := "follow"  # follow, hunt, flee, gone, dying, dead
var _state_t := 0.0
var _cool := 1.0
var _eat_cool := 0.0
var _grace := 0.0
var _hurt_t := 0.0
var _hot := 0.0  # the robot cooling down after overheating
var _hunt: Node2D = null
var _vel := Vector2.ZERO
var _beams: Array = []  # [from, to, age, colour, width]
var _bolts: Array = []  # lightning: [points, age]
var _say := ""
var _say_t := 0.0
var _babies: Array = []
var _walk := 0.0
var _size := 1.5
var _called := 0.0
var _roam := Vector2.INF
var _roam_t := 0.0
var _swipe_t := 0.0


func _ready() -> void:
	data = Pets.find(id)
	art = cat if cat != "" else id
	_size = float(data.get("size", 1.5))
	max_hp = int(data.get("hp", 0))
	hp = max_hp
	z_index = 4
	player.respawned.connect(_on_respawned)
	if id == "shifter":
		for kind in Game.pet_army:
			_add_ally(str(kind), player.global_position + Vector2(-40.0 - 24.0 * allies.size(), 0))
	_snap()


func _snap() -> void:
	position = _target()
	reset_physics_interpolation()


func _on_respawned() -> void:
	if _state in ["follow", "hunt"]:
		_state = "follow"
		_hunt = null
		_snap()


func flying() -> bool:
	return id in FLYERS


## Where the pet wants to be: beside the skull, a little behind it.
func _target() -> Vector2:
	var feet: Vector2 = player.global_position + Vector2(0, 13)
	var back := -float(player.facing)
	var gap := 30.0 + PetArt.bounds(art).size.x * _size * 0.5
	if cat != "" and cat == data.get("pair", [""])[-1]:
		gap += 34.0  # the second cat walks behind the first
	if id == "angel":
		return feet + Vector2(back * 8.0, -52.0 + sin(_t * 2.4) * 4.0)
	if flying():
		return feet + Vector2(back * gap, -20.0 + sin(_t * 2.6) * 4.0)
	var spot := feet + Vector2(back * gap, 0)
	var ground := _ground_below(spot + Vector2(0, -6), 3)
	if ground != INF:
		spot.y = ground
	return spot


## The top of the first solid cell under `pos` (up to `tiles` down), or INF.
func _ground_below(pos: Vector2, tiles: int) -> float:
	if level.is_solid_at(pos):
		return INF
	var y := floori(pos.y / T)
	for i in tiles + 1:
		if level.is_solid_at(Vector2(pos.x, (y + i) * T + 2)):
			return float((y + i) * T)
	return INF


func center() -> Vector2:
	var b := PetArt.bounds(art)
	return global_position + (b.position + b.size * 0.5) * _size


func _physics_process(delta: float) -> void:
	_t += delta
	_state_t += delta
	_cool -= delta
	_eat_cool -= delta
	_grace -= delta
	_hurt_t -= delta
	_hot -= delta
	_say_t -= delta
	_called -= delta
	_roam_t -= delta
	_swipe_t -= delta
	for b in _beams:
		b[2] += delta
	_beams = _beams.filter(func(b): return b[2] < 0.18)
	for b in _bolts:
		b[1] += delta
	_bolts = _bolts.filter(func(b): return b[1] < 0.35)
	_babies = _babies.filter(func(b): return is_instance_valid(b))
	queue_redraw()
	match _state:
		"gone", "dead":
			return
		"dying":
			_dying(delta)
			return
		"flee":
			position.x += face * 420.0 * delta
			position.y -= 60.0 * delta
			modulate.a = maxf(0.0, 1.0 - _state_t)
			if _state_t > 1.0:
				_state = "gone"
				visible = false
			return
	if player.dead or player.held:
		return
	if _scared():
		_state = "flee"
		_state_t = 0.0
		face = -1.0 if _boss_x() > global_position.x else 1.0
		_speak("EEK! A BOSS!")
		Sfx.play("squeak", 1.3)
		return
	# far away (a warp, a cannon): pop over to the skull
	if global_position.distance_to(player.global_position) > 14 * T:
		level._puff(center(), Color(Pets.rarity_color(id), 0.8))
		_snap()
	_move(delta)
	match id:
		"sheep": _sheep()
		"robot": _robot()
		"dino": _dino()
		"shifter": _shifter()
		"cats": _cats()
	if max_hp > 0:
		_take_hits()


func _move(delta: float) -> void:
	var goal := _target() if id != "cats" else _cat_spot()
	if _state == "hunt":
		if not is_instance_valid(_hunt) or _hunt.is_queued_for_deletion() or _state_t > 2.5:
			_state = "follow"
			_hunt = null
		else:
			goal = _hunt.global_position + Vector2(0, 12)
			if not flying():
				var g := _ground_below(goal + Vector2(0, -8), 2)
				if g != INF:
					goal.y = g
	var speed := 330.0 if _state == "hunt" else 280.0
	var d := goal - global_position
	if absf(d.x) > 3.0:
		face = signf(d.x)
		_walk += delta * minf(absf(d.x), 120.0) / 18.0
	elif _state == "follow":
		face = float(player.facing)
	var k := 1.0 - exp(-delta * (5.0 if flying() else 8.0))
	position.x += clampf(d.x * k * 1.6, -speed * delta * 2.0, speed * delta * 2.0)
	position.y += d.y * k


# ---------------------------------------------------------------------
#  Enemies
# ---------------------------------------------------------------------
func _nearest(r: float, need_sight: bool = false) -> Node2D:
	var best: Node2D = null
	var best_d := r
	for o in level.mobs():
		var dist: float = o.global_position.distance_to(center())
		if dist < best_d and (not need_sight or _clear_line(center(), o.global_position)):
			best = o
			best_d = dist
	return best


func _clear_line(a: Vector2, b: Vector2) -> bool:
	var n := ceili(a.distance_to(b) / 12.0)
	for i in range(1, n):
		if level.is_solid_at(a.lerp(b, float(i) / n)):
			return false
	return true


func _touching(o: Node2D, r: float) -> bool:
	var reach: float = Abilities.MOBS.get(Abilities.mob_kind(o), {}).get("reach", 20.0)
	return o.global_position.distance_to(center()) < reach + r


func _take_hits() -> void:
	if _grace > 0.0:
		return
	var r := PetArt.bounds(art).size.x * _size * 0.35
	for o in level.mobs():
		if _touching(o, r) and o != _hunt:
			hp -= MOB_HIT
			_grace = HIT_GRACE
			_hurt_t = 1.5
			Sfx.play("squeak", 0.8)
			if hp <= 0:
				_beaten()
			return


func _beaten() -> void:
	hp = 0
	_state = "dying"
	_state_t = 0.0
	_vel = Vector2(-face * 60.0, -200.0)
	Game.pet_beaten(id)
	Sfx.play("death", 1.4)
	level.hud.show_banner("Your %s was beaten!\nRevive it in the SHOP." % data["name"], 2.6, 22)
	if id == "sheep":
		Sfx.play("bleat", 0.7)


## Falling over (the sheep), or on fire and dropping to the ground (the robot).
func _dying(delta: float) -> void:
	var landed: bool = level.is_solid_at(global_position + Vector2(0, 2))
	if not landed:
		_vel.y += 900.0 * delta
		position += _vel * delta
		if global_position.y > level.height * T + 64:
			landed = true
			_state_t = maxf(_state_t, 2.0)
	else:
		position.y = floorf(global_position.y / T) * T
		_vel = Vector2.ZERO
	if landed and _state_t > 1.6:
		modulate.a = maxf(0.0, 1.0 - (_state_t - 1.6))
		if modulate.a <= 0.0:
			_state = "dead"
			visible = false


## Pets afraid of bosses leave when the boss fight starts.
func _scared() -> bool:
	if not data.get("scared", false):
		return false
	for b in [level.boss, level.reaper_boss]:
		if b != null and is_instance_valid(b):
			if level.boss_fight_on() or (b as Node2D).global_position.distance_to(player.global_position) < 12 * T:
				return true
	return false


func _boss_x() -> float:
	for b in [level.boss, level.reaper_boss]:
		if b != null and is_instance_valid(b):
			return (b as Node2D).global_position.x
	return global_position.x


## The boss, if a fight is on (for the brave pets).
func fight_boss() -> Node2D:
	if level.boss != null and is_instance_valid(level.boss) and level.boss_fight_on():
		return level.boss
	return null


func _speak(text: String) -> void:
	_say = text
	_say_t = 1.4


# ---------------------------------------------------------------------
#  Sheep: toxic wool and snacks
# ---------------------------------------------------------------------
func _sheep() -> void:
	if _state == "hunt" and is_instance_valid(_hunt) and _touching(_hunt, 14.0):
		level.gobble(_hunt)
		_hunt = null
		_state = "follow"
		wool = WOOL_MAX
		_eat_cool = EAT_WAIT
		Sfx.play("nom")
		Sfx.play("bleat", 1.1)
		_speak("NOM!")
		return
	if _state == "follow" and wool < WOOL_MAX and _eat_cool <= 0.0:
		var snack := _nearest((7.0 if wool == 0 else 3.5) * T)
		if snack:
			_hunt = snack
			_state = "hunt"
			_state_t = 0.0
			return
	if wool > 0 and _cool <= 0.0:
		var target := _nearest(9.0 * T, true)
		if target:
			wool -= 1
			_cool = 1.3
			face = signf(target.global_position.x - global_position.x + 0.01)
			_shoot("wool", target)
			Sfx.play("thwip", 0.8)


# ---------------------------------------------------------------------
#  Robot: eye lasers and overheating
# ---------------------------------------------------------------------
func _robot() -> void:
	if _cool > 0.0 or _hot > 0.0:
		return
	var target := _nearest(9.0 * T, true)
	if target == null:
		return
	face = signf(target.global_position.x - global_position.x + 0.01)
	var eyes := global_position + Vector2(face * 2.0, -17.0) * _size
	_beams.append([eyes - global_position, target.global_position - global_position, 0.0, Color("ff3a3a"), 3.0])
	level.smite(target)
	Sfx.play("beam", 1.4)
	_cool = 1.2
	if randf() < OVERHEAT:
		_hot = 2.2
		_speak("OVERHEAT!")
		get_tree().create_timer(0.25).timeout.connect(_lightning)


## Overheated: lightning strikes every enemy near the robot.
func _lightning() -> void:
	if not is_inside_tree():
		return
	Sfx.play("zap", 0.8)
	level.shake(4.0, 0.25)
	for o in level.mobs():
		if o.global_position.distance_to(global_position) < 10 * T:
			var top: Vector2 = o.global_position - global_position + Vector2(randf_range(-30, 30), -300)
			var pts := PackedVector2Array()
			for i in 7:
				var k := i / 6.0
				var q: Vector2 = top.lerp(o.global_position - global_position, k)
				if i > 0 and i < 6:
					q.x += randf_range(-12, 12)
				pts.append(q)
			_bolts.append([pts, 0.0])
			level.smite(o)


# ---------------------------------------------------------------------
#  MJ and Moon: two cats that go where they like and swipe at enemies
# ---------------------------------------------------------------------
## Where a cat is heading when it isn't chasing anything: by the skull if it
## was called back, otherwise a spot of its own somewhere near the skull.
func _cat_spot() -> Vector2:
	if _called > 0.0:
		return _target()
	var boss := fight_boss()
	if boss:
		var at: Vector2 = boss.global_position + Vector2((-1.0 if cat == data["pair"][0] else 1.0) * 20.0, 0)
		var g := _ground_below(at + Vector2(0, -8), 6)
		if g != INF:
			at.y = g
		return at
	var feet: Vector2 = player.global_position + Vector2(0, 13)
	if _roam == Vector2.INF or _roam_t <= 0.0 or _roam.distance_to(feet) > CAT_ROAM * 1.3:
		var x := feet.x + randf_range(-CAT_ROAM, CAT_ROAM)
		var g := _ground_below(Vector2(x, feet.y - 3 * T), 7)
		_roam_t = randf_range(1.5, 4.0)
		_roam = Vector2(x, g) if g != INF else Vector2.INF
		if g == INF:
			_roam_t = 0.2  # no floor there: try again soon
	return _roam if _roam != Vector2.INF else _target()


func _cats() -> void:
	# DOWN on the ground calls them back (one MEOW for the pair)
	if player.is_on_floor() and Input.is_action_just_pressed("move_down"):
		if _called <= 0.0 and cat == data["pair"][0]:
			_speak("MEOW!")
			Sfx.play("meow", 1.0)
		_called = CALL_TIME
		_hunt = null
		_state = "follow"
		_roam = Vector2.INF
	if _state == "hunt" and is_instance_valid(_hunt) and _touching(_hunt, 12.0):
		_swipe(_hunt.global_position)
		level.smite(_hunt)
		_hunt = null
		_state = "follow"
		_cool = 0.7
		return
	var boss := fight_boss()
	if boss and _cool <= 0.0 and _called <= 0.0 and boss.global_position.distance_to(center()) < 46.0:
		_swipe(boss.global_position)
		level.pet_hit_boss()
		_cool = 1.2
		return
	if _state == "follow" and _called <= 0.0 and _cool <= 0.0:
		var target := _nearest(CAT_SEE)
		if target and target.global_position.distance_to(player.global_position) < CAT_ROAM + 3 * T:
			_hunt = target
			_state = "hunt"
			_state_t = 0.0


func _swipe(at: Vector2) -> void:
	face = signf(at.x - global_position.x + 0.01)
	_swipe_t = 0.3
	Sfx.play("hiss" if randf() < 0.5 else "meow", randf_range(1.1, 1.4))
	_speak(["SWIPE!", "HISS!", "MEOW!"][randi() % 3])


# ---------------------------------------------------------------------
#  Giant Dinosaur: gobbling and eggs
# ---------------------------------------------------------------------
func _mouth() -> Vector2:
	return global_position + Vector2(face * 15.0, -26.0) * _size


func _dino() -> void:
	# gobble anything close, no waiting
	for o in level.mobs():
		if o.global_position.distance_to(_mouth()) < 40.0 or _touching(o, 18.0):
			level.gobble(o)
			Sfx.play("nom", 0.7)
			_speak("CHOMP!")
	# and whatever a boss throws
	for proj in get_tree().get_nodes_in_group("boss_projectile"):
		if proj is Node2D and is_instance_valid(proj) and not proj.is_queued_for_deletion() \
				and (proj as Node2D).global_position.distance_to(_mouth()) < 44.0:
			level._puff((proj as Node2D).global_position, Color("4fae4a"))
			proj.queue_free()
			Sfx.play("nom", 0.6)
	if _state == "follow":
		var food := _nearest(6.0 * T)
		if food:
			_hunt = food
			_state = "hunt"
			_state_t = 0.0
	if _cool <= 0.0 and _babies.size() < BABY_MAX:
		var target: Node2D = _nearest(12.0 * T)
		var boss := fight_boss()
		if target == null and boss:
			target = boss
		if target:
			_cool = 3.0
			face = signf(target.global_position.x - global_position.x + 0.01)
			_shoot("egg", target)
			Sfx.play("spit", 0.8)


func hatch(at: Vector2) -> void:
	var baby := BabyDino.new()
	baby.level = level
	baby.pet = self
	level.objects.add_child(baby)
	baby.global_position = at
	baby.reset_physics_interpolation()
	_babies.append(baby)


# ---------------------------------------------------------------------
#  Shapeshifter: hypnotize enemies into an army
# ---------------------------------------------------------------------
func _shifter() -> void:
	if _state == "hunt" and is_instance_valid(_hunt) and _touching(_hunt, 26.0):
		var kind := Abilities.mob_kind(_hunt)
		var at: Vector2 = _hunt.global_position
		form = kind
		self_modulate = PetAlly.TINT
		Sfx.play("morph")
		_speak("YOU WORK FOR ME NOW!")
		if Game.add_to_army(kind):
			Game.save_progress()
			_add_ally(kind, at + Vector2(0, 12))
		level.gobble(_hunt)  # THE HORDE counts it
		level._puff(at, Color("c890ff"))
		_hunt = null
		_state = "follow"
		_cool = 4.0
		return
	if _state == "follow" and _cool <= 0.0:
		var target := _nearest(8.0 * T)
		if target:
			_hunt = target
			_state = "hunt"
			_state_t = 0.0
			return
		var boss := fight_boss()
		if boss and boss.global_position.distance_to(global_position) < 14 * T:
			_cool = 2.2
			_shoot("swirl", boss)
			Sfx.play("cast", 1.3)


func _add_ally(kind: String, at: Vector2) -> void:
	var ally := PetAlly.new()
	ally.kind = kind
	ally.level = level
	ally.player = player
	ally.slot = allies.size()
	level.objects.add_child(ally)
	ally.global_position = at
	ally.reset_physics_interpolation()
	allies.append(ally)


func _shoot(kind: String, target: Node2D) -> void:
	var shot := PetShot.new()
	shot.kind = kind
	shot.level = level
	shot.pet = self
	shot.target = target
	var from := center()
	if kind == "egg":
		from = _mouth()
	level.objects.add_child(shot)
	shot.global_position = from
	shot.reset_physics_interpolation()
	shot.aim()


# ---------------------------------------------------------------------
#  Drawing
# ---------------------------------------------------------------------
func _draw() -> void:
	if _state in ["gone", "dead"]:
		return
	var frame := int(_walk) % 2
	if flying():
		frame = int(_t * 4.0) % 2
	var tint := Color.WHITE
	if _hurt_t > 0.0 and _grace > 0.0 and int(_t * 16.0) % 2 == 0:
		tint = Color(1, 0.5, 0.5)
	if _hot > 0.0:
		tint = tint * Color(1.0, 0.75, 0.6)
	var at := Vector2.ZERO
	var tilt := 0.0
	if _state == "dying":
		tilt = minf(_state_t * 3.0, PI * 0.5) * -face
	if tilt != 0.0:
		draw_set_transform(Vector2(0, -6), tilt)
	if id == "robot" and _state != "dying":
		_draw_jet(at)
	if id == "angel":
		draw_circle(at + Vector2(0, -14) * _size, 22.0, Color(1, 0.95, 0.6, 0.12 + 0.05 * sin(_t * 3.0)))
	if id == "shifter" and form != "":
		_draw_form(at)
	else:
		PetArt.draw(self, art, at, _size, face, frame, wool, tint)
	if _state == "dying" and id == "robot":
		_draw_fire(at)
	if _swipe_t > 0.0:
		# claw marks slashing in front of the cat
		var k := 1.0 - _swipe_t / 0.3
		var o := at + Vector2(face * 18.0, -12.0)
		for i in 3:
			var y := -6.0 + i * 5.0
			draw_line(o + Vector2(-face * 6.0, y - 6.0 + k * 4.0), o + Vector2(face * 8.0, y + 4.0 + k * 4.0),
				Color(1, 1, 1, 1.0 - k), 2.0)
	if tilt != 0.0:
		draw_set_transform(Vector2.ZERO)
	if _hot > 0.0 and _state != "dying":
		for i in 3:
			var k := fmod(_t * 0.9 + i * 0.33, 1.0)
			draw_circle(Vector2(sin(i * 2.0 + _t) * 6.0, -40.0 - k * 26.0), 3.0 + k * 4.0, Color(0.7, 0.7, 0.75, 0.5 * (1.0 - k)))
	for b in _beams:
		var a: float = 1.0 - b[2] / 0.18
		draw_line(b[0], b[1], Color(b[3], a), b[4] + 2.0)
		draw_line(b[0], b[1], Color(1, 1, 1, a), 1.0)
	for b in _bolts:
		var a: float = 1.0 - b[1] / 0.35
		draw_polyline(b[0], Color(0.6, 0.85, 1.0, a * 0.5), 6.0)
		draw_polyline(b[0], Color(1, 1, 1, a), 2.0)
	if max_hp > 0 and hp < max_hp and _state != "dying":
		var top := PetArt.bounds(art).position.y * _size - 8.0
		var w := 28.0
		draw_rect(Rect2(-w * 0.5 - 1, top - 1, w + 2, 5), Color(0, 0, 0, 0.6))
		draw_rect(Rect2(-w * 0.5, top, w * float(hp) / max_hp, 3), Color("7cff6b") if hp * 2 > max_hp else Color("ff5a4a"))
	if _say_t > 0.0 and _say != "":
		var top := PetArt.bounds(art).position.y * _size - 16.0
		var size := FONT.get_string_size(_say, HORIZONTAL_ALIGNMENT_LEFT, -1, 12)
		draw_rect(Rect2(-size.x * 0.5 - 4, top - 14, size.x + 8, 18), Color(0, 0, 0, 0.6 * minf(1.0, _say_t * 3.0)))
		draw_string(FONT, Vector2(-size.x * 0.5, top), _say, HORIZONTAL_ALIGNMENT_LEFT, -1, 12,
			Color(1, 1, 1, minf(1.0, _say_t * 3.0)))


func _draw_jet(at: Vector2) -> void:
	var flick := 0.7 + 0.3 * sin(_t * 40.0)
	var base := at + Vector2(0, -1) * _size
	draw_colored_polygon(PackedVector2Array([base + Vector2(-3, 0), base + Vector2(3, 0),
		base + Vector2(0, 12.0 * flick)]), Color("ffb347"))
	draw_colored_polygon(PackedVector2Array([base + Vector2(-1.5, 0), base + Vector2(1.5, 0),
		base + Vector2(0, 7.0 * flick)]), Color("fff2a0"))


func _draw_fire(at: Vector2) -> void:
	for i in 5:
		var k := fmod(_t * 2.0 + i * 0.2, 1.0)
		var x := (i - 2) * 5.0
		var y := -10.0 - k * 26.0
		draw_circle(at + Vector2(x + sin(_t * 9.0 + i) * 2.0, y), 5.0 * (1.0 - k) + 1.0,
			Color(1.0, 0.45 + 0.4 * (1.0 - k), 0.1, 0.85 * (1.0 - k)))


## The shapeshifter wearing an enemy's shape (drawn like the army, with its
## own glowing eyes on top).
func _draw_form(at: Vector2) -> void:
	PetAlly.draw_kind(self, form, at, 0.85, face, level.colors)
	var b := PetArt.bounds(art)
	draw_circle(at + Vector2(0, (b.position.y + 4.0) * _size), 5.0, Color(PetArt.MYTHIC, 0.35 + 0.2 * sin(_t * 5.0)))
