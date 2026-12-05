extends Node2D
## THE HORDE game mode (title screen → GAMEMODE). The level scene builds the
## arena (levels/horde.txt) and adds this node, which sends out waves of
## enemies from the `+` spots. Every kill puts Game.HORDE_GEMS_PER_KILL gems in
## the gem bag. You have LIVES lives; clearing a wave gives one back.

const T := 32
const Skeleton = preload("res://scripts/objects/skeleton.gd")
const FONT = preload("res://assets/fonts/rubik_medium.tres")

const LIVES := 3
const WAVE_PAUSE := 2.5  # seconds between one wave ending and the next starting
const SAFE_SPAWN := 5.0 * T  # nothing climbs out this close to the skull
const RESPAWN_CLEAR := 4.0 * T  # enemies this close to the respawn spot poof away

## What the horde is made of. Each kind needs a script with a `defeated`
## signal, `rise_up(dir)`, `poof()` and the `chase`, `speed` and `is_solid`
## variables (see skeleton.gd). New kinds go here, from the wave they start in.
const KINDS := [
	{"script": Skeleton, "from_wave": 1, "speed": 55.0, "speed_per_wave": 6.0, "max_speed": 115.0},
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
var _pops: Array = []  # "+2" gem pops where a kill happened: [position, age]


func _ready() -> void:
	player.died.connect(_on_player_died)
	player.respawned.connect(_on_player_respawned)
	tree_exiting.connect(Game.save_progress)  # gems from kills are already in the bag
	_update_hud()


func _physics_process(delta: float) -> void:
	_time += delta
	queue_redraw()
	for pop in _pops:
		pop[1] += delta
	_pops = _pops.filter(func(pop): return pop[1] < 0.9)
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
	var text := "WAVE %d CLEAR!" % wave
	if lives < LIVES:
		lives += 1
		text += "\n+1 LIFE"
	hud.show_banner(text, 1.6, 30)
	Sfx.play("win", 1.2)
	Game.save_progress()
	_between = WAVE_PAUSE
	_update_hud()


func _spawn() -> void:
	var at := _pick_spawn_point()
	var kind: Dictionary = _pick_kind()
	var e: CharacterBody2D = kind["script"].new()
	e.position = at
	e.is_solid = level.is_solid_at
	e.chase = player
	e.speed = minf(kind["speed"] + kind["speed_per_wave"] * (wave - 1), kind["max_speed"])
	e.defeated.connect(_on_kill.bind(e))
	level.get_node("Objects").add_child(e)
	e.rise_up(signf(player.global_position.x - at.x) if player.global_position.x != at.x else 1.0)
	_alive.append(e)
	_to_spawn -= 1
	Sfx.play("crumble", 0.7)


func _pick_kind() -> Dictionary:
	var ok := KINDS.filter(func(k): return wave >= k["from_wave"])
	return ok.pick_random()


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
	Game.add_horde_gems()
	_pops.append([e.global_position + Vector2(0, -20), 0.0])
	Sfx.play("gem", 1.1)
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
			hud.show_horde_over.bind(kills, kills * Game.HORDE_GEMS_PER_KILL, wave, Game.horde_best, new_best))


## Coming back: anything waiting at the respawn spot poofs away (and climbs
## out again later, so the wave still has the same number to stomp).
func _on_player_respawned() -> void:
	for e in _alive:
		if is_instance_valid(e) and e.global_position.distance_to(player.global_position) < RESPAWN_CLEAR:
			e.poof()
			_to_spawn += 1


func _update_hud() -> void:
	hud.update_horde(wave, kills, kills * Game.HORDE_GEMS_PER_KILL, lives)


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
	# "+2" and a gem floating up where each kill happened
	var font: Font = FONT
	for pop in _pops:
		var age: float = pop[1]
		var at: Vector2 = pop[0] + Vector2(0, -age * 50.0)
		var a := clampf(2.0 - age * 2.2, 0.0, 1.0)
		var gem := Color(Config.COLOR_GEM, a)
		draw_colored_polygon(PackedVector2Array([at + Vector2(-14, -12), at + Vector2(-9, -6),
			at + Vector2(-14, 0), at + Vector2(-19, -6)]), gem)
		draw_string_outline(font, at + Vector2(-6, 0), "+%d" % Game.HORDE_GEMS_PER_KILL,
			HORIZONTAL_ALIGNMENT_LEFT, -1, 18, 5, Color(Config.COLOR_BG, a))
		draw_string(font, at + Vector2(-6, 0), "+%d" % Game.HORDE_GEMS_PER_KILL,
			HORIZONTAL_ALIGNMENT_LEFT, -1, 18, gem)
