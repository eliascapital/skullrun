extends Node2D
## THE HORDE game mode (title screen → GAMEMODE). The level scene builds the
## arena (levels/horde.txt) and adds this node, which sends out waves of
## enemies (skeletons, then zombies and gremlins too) from the `@` spots. Clearing a wave
## puts Game.horde_wave_gems(wave) gems in the gem bag (15 for wave 1, 305 for
## wave 30). You have LIVES lives (+5 with the Angel Soldier pet); clearing a wave
## gives one back too (up to LIVES).

const T := 32
const Skeleton = preload("res://scripts/objects/skeleton.gd")
const Zombie = preload("res://scripts/objects/zombie.gd")
const Gremlin = preload("res://scripts/objects/gremlin.gd")
const FONT = preload("res://assets/fonts/rubik_medium.tres")

const LIVES := 3
const WAVE_PAUSE := 2.5  # seconds between one wave ending and the next starting
const SAFE_SPAWN := 5.0 * T  # nothing climbs out this close to the skull
const RESPAWN_CLEAR := 4.0 * T  # enemies this close to the respawn spot poof away

## What the horde is made of. Each kind needs a script with a `defeated`
## signal, `rise_up(dir)`, `poof()` and the `chase`, `speed` and `is_solid`
## variables (see skeleton.gd and zombie.gd). New kinds go here, from the wave
## they start in; `weight` is how often one is picked (bigger = more often).
## `feet` is how far its middle is above the ground.
const KINDS := [
	{"script": Skeleton, "from_wave": 1, "weight": 3, "feet": 14.0,
		"speed": 55.0, "speed_per_wave": 6.0, "max_speed": 115.0},
	# zombies throw their heads at you, and a head that hits a skeleton turns it into a zombie
	{"script": Zombie, "from_wave": 2, "weight": 2, "feet": Zombie.FEET,
		"speed": 50.0, "speed_per_wave": 5.0, "max_speed": 100.0},
	# gremlins burrow and pop up under the skull: stomp them while they giggle
	{"script": Gremlin, "from_wave": 3, "weight": 1, "feet": Gremlin.FEET,
		"speed": 70.0, "speed_per_wave": 4.0, "max_speed": 110.0},
]

var level: Node2D  # set by the level
var player: Node2D
var hud: CanvasLayer
var spawn_points: Array = []  # world positions of the `+` cells

var wave := 0
var kills := 0
var lives := LIVES
var over := false
var _to_spawn := 0  # enemies of this wave still to climb out
var _alive: Array = []
var _spawn_wait := 0.0
var _between := 1.5  # counts down to the next wave (the first one starts soon)
var _time := 0.0
var gems_earned := 0
var _pops: Array = []  # gem pops over the skull when a wave is cleared: [position, age, gems]


func _ready() -> void:
	# the Angel Soldier pet gives extra lives (scripts/pets.gd)
	lives = LIVES + int(Game.pet_for_level().get("lives", 0))
	player.died.connect(_on_player_died)
	player.respawned.connect(_on_player_respawned)
	tree_exiting.connect(Game.save_progress)
	_update_hud()


func _physics_process(delta: float) -> void:
	_time += delta
	queue_redraw()
	for pop in _pops:
		pop[1] += delta
	_pops = _pops.filter(func(pop): return pop[1] < 1.6)
	if over:
		return
	_alive = _alive.filter(func(e): return is_instance_valid(e) and not e.is_queued_for_deletion())
	if _between > 0.0:
		_between -= delta
		if _between <= 0.0:
			_start_wave()
		return
	if _to_spawn > 0:
		_spawn_wait -= delta
		if _spawn_wait <= 0.0 and _alive.size() < _max_alive():
			_spawn()
			_spawn_wait = _spawn_gap()
	elif _alive.is_empty():
		_wave_clear()


# ---------------------------------------------------------------------
#  Waves
# ---------------------------------------------------------------------
func _wave_size() -> int:
	return 4 + 3 * (wave - 1)


func _max_alive() -> int:
	return mini(3 + wave, 12)


func _spawn_gap() -> float:
	return maxf(0.45, 1.5 - 0.1 * wave)


func _start_wave() -> void:
	wave += 1
	_to_spawn = _wave_size()
	_spawn_wait = 0.4
	hud.show_banner("WAVE %d" % wave, 1.6, 34)
	Sfx.play("checkpoint", 0.8)
	_update_hud()


func _wave_clear() -> void:
	var gems := Game.horde_wave_gems(wave)
	gems_earned += gems
	Game.best_stat("horde_wave", wave)  # for ACHIEVEMENTS
	Game.add_horde_gems(gems)  # also saves
	_pops.append([player.global_position + Vector2(0, -30), 0.0, gems])
	var text := "WAVE %d CLEAR!\n+%d GEMS" % [wave, gems]
	if lives < LIVES:
		lives += 1
		text += "  +1 LIFE"
	hud.show_banner(text, 2.0, 30)
	Sfx.play("win", 1.2)
	Sfx.play("gem")
	_between = WAVE_PAUSE
	_update_hud()


func _spawn() -> void:
	var at := _pick_spawn_point()
	var kind: Dictionary = _pick_kind()
	var e: CharacterBody2D = kind["script"].new()
	e.position = at + Vector2(0, 16.0 - kind["feet"])
	e.is_solid = level.is_solid_at
	if "player" in e:
		e.player = player
	if "level" in e:
		e.level = level
	e.chase = player
	e.speed = minf(kind["speed"] + kind["speed_per_wave"] * (wave - 1), kind["max_speed"])
	e.defeated.connect(_on_kill.bind(e))
	level.objects.add_child(e)
	e.rise_up(signf(player.global_position.x - at.x) if player.global_position.x != at.x else 1.0)
	_alive.append(e)
	_to_spawn -= 1
	Sfx.play("crumble", 0.7)


func _pick_kind() -> Dictionary:
	var ok := KINDS.filter(func(k): return wave >= k["from_wave"])
	var total := 0
	for k in ok:
		total += int(k["weight"])
	var roll := randi() % total
	for k in ok:
		roll -= int(k["weight"])
		if roll < 0:
			return k
	return ok[0]


## A zombie's head turned one of the horde into a zombie (level.zombify):
## the new zombie takes its place in the wave.
func adopt(e: Node2D, old: Node2D) -> void:
	_alive.erase(old)
	if over:
		return
	e.chase = player
	e.speed = old.speed if "speed" in old else Zombie.SPEED
	e.defeated.connect(_on_kill.bind(e))
	_alive.append(e)


## A random `+` spot that isn't right next to the skull (or the farthest one).
func _pick_spawn_point() -> Vector2:
	var far := []
	var best: Vector2 = spawn_points[0]
	for p in spawn_points:
		var d: float = (p as Vector2).distance_to(player.global_position)
		if d > SAFE_SPAWN:
			far.append(p)
		if d > best.distance_to(player.global_position):
			best = p
	return far.pick_random() if not far.is_empty() else best


func _on_kill(e: Node2D) -> void:
	if over:
		return
	kills += 1
	_update_hud()


# ---------------------------------------------------------------------
#  Lives
# ---------------------------------------------------------------------
func _on_player_died() -> void:
	if over:
		return
	lives -= 1
	_update_hud()
	if lives <= 0:
		over = true
		player.stay_dead = true  # no respawn: the game is over
		var new_best := Game.finish_horde(kills)
		get_tree().create_timer(1.0).timeout.connect(
			hud.show_horde_over.bind(kills, gems_earned, wave, Game.horde_best, new_best))


## Coming back: anything waiting at the respawn spot poofs away (and climbs
## out again later, so the wave still has the same number to stomp).
func _on_player_respawned() -> void:
	for e in _alive:
		if is_instance_valid(e) and e.global_position.distance_to(player.global_position) < RESPAWN_CLEAR:
			e.poof()
			_to_spawn += 1


func _update_hud() -> void:
	hud.update_horde(wave, kills, gems_earned, lives)


# ---------------------------------------------------------------------
#  The holes they climb out of
# ---------------------------------------------------------------------
func _draw() -> void:
	var dirt := Color("4a3828")
	var dark := Color("140f14")
	var glow := _to_spawn > 0 and not over
	for p in spawn_points:
		var b: Vector2 = p + Vector2(0, 16)  # the ground under the spot
		# a faint green wisp rising from the hole while a wave is on
		if glow:
			var a := 0.16 + 0.08 * sin(_time * 4.0 + p.x)
			draw_colored_polygon(PackedVector2Array([b + Vector2(-9, -3), b + Vector2(9, -3),
				b + Vector2(5, -22), b + Vector2(-5, -22)]), Color(Color("7cff6b"), a))
		# a mound of dug-up dirt with a dark hole and a couple of cracks
		draw_colored_polygon(PackedVector2Array([b + Vector2(-17, 0), b + Vector2(-12, -5),
			b + Vector2(-4, -7), b + Vector2(5, -7), b + Vector2(12, -5), b + Vector2(17, 0)]), dirt)
		draw_colored_polygon(PackedVector2Array([b + Vector2(-9, -2), b + Vector2(-5, -5),
			b + Vector2(5, -5), b + Vector2(9, -2)]), dark)
		draw_line(b + Vector2(-9, -2), b + Vector2(-15, -1), dark, 1.5)
		draw_line(b + Vector2(9, -2), b + Vector2(14, -4), dark, 1.5)
		draw_rect(Rect2(b + Vector2(-14, -4), Vector2(3, 2)), dirt.lightened(0.25))
		draw_rect(Rect2(b + Vector2(11, -3), Vector2(2, 2)), dirt.lightened(0.25))
	# "+15" and a gem floating up over the skull when a wave is cleared
	var font: Font = FONT
	for pop in _pops:
		var age: float = pop[1]
		var at: Vector2 = pop[0] + Vector2(0, -age * 40.0)
		var a := clampf(3.0 - age * 2.0, 0.0, 1.0)
		var text := "+%d" % pop[2]
		var gem := Color(Config.COLOR_GEM, a)
		var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x
		var x0 := -(w + 18.0) * 0.5
		draw_colored_polygon(PackedVector2Array([at + Vector2(x0 + 6, -17), at + Vector2(x0 + 12, -9),
			at + Vector2(x0 + 6, -1), at + Vector2(x0, -9)]), gem)
		draw_string_outline(font, at + Vector2(x0 + 18, 0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, 6,
			Color(Config.COLOR_BG, a))
		draw_string(font, at + Vector2(x0 + 18, 0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, gem)
