extends Node2D
## Builds and runs one level from its text file (see levels/README.md).

const T := 32
const CHUNK_COLUMNS := 16

const LevelData = preload("res://scripts/level_data.gd")
const Player = preload("res://scripts/player.gd")
const Abilities = preload("res://scripts/abilities.gd")
const TileChunk = preload("res://scripts/tile_chunk.gd")
const CalvinArt = preload("res://scripts/calvin_art.gd")
const SkyBg = preload("res://scripts/sky.gd")
const Scenery = preload("res://scripts/scenery.gd")
const Hud = preload("res://scripts/ui/hud.gd")
const TouchControls = preload("res://scripts/ui/touch_controls.gd")
const Gem = preload("res://scripts/objects/gem.gd")
const Checkpoint = preload("res://scripts/objects/checkpoint.gd")
const ExitPortal = preload("res://scripts/objects/exit_portal.gd")
const Ghost = preload("res://scripts/objects/ghost.gd")
const Skeleton = preload("res://scripts/objects/skeleton.gd")
const MovingPlatform = preload("res://scripts/objects/moving_platform.gd")
const RubberDuck = preload("res://scripts/objects/rubber_duck.gd")
const CrumbleBlock = preload("res://scripts/objects/crumble_block.gd")
const JumpPad = preload("res://scripts/objects/jump_pad.gd")
const Hazard = preload("res://scripts/objects/hazard.gd")
const HintSign = preload("res://scripts/objects/hint_sign.gd")
const GriseldaGuide = preload("res://scripts/objects/griselda_guide.gd")
const BoneKing = preload("res://scripts/objects/bone_king.gd")
const SoulVent = preload("res://scripts/objects/soul_vent.gd")
const Wraith = preload("res://scripts/objects/wraith.gd")
const GravityZone = preload("res://scripts/objects/gravity_zone.gd")
const CrackedBlock = preload("res://scripts/objects/cracked_block.gd")
const SkullSpitter = preload("res://scripts/objects/skull_spitter.gd")
const WarpPortal = preload("res://scripts/objects/warp_portal.gd")
const FlameJet = preload("res://scripts/objects/flame_jet.gd")
const Reaper = preload("res://scripts/objects/reaper.gd")
const Lich = preload("res://scripts/objects/lich.gd")
const Witch = preload("res://scripts/objects/witch.gd")
const MagmaBlock = preload("res://scripts/objects/magma_block.gd")
const Cannon = preload("res://scripts/objects/cannon.gd")
const SkeletonGuard = preload("res://scripts/objects/skeleton_guard.gd")
const Alethea = preload("res://scripts/objects/alethea.gd")
const Snake = preload("res://scripts/objects/snake.gd")
const Olive = preload("res://scripts/objects/olive.gd")
const FakeWall = preload("res://scripts/objects/fake_wall.gd")
const Troll = preload("res://scripts/objects/troll.gd")
const HorseRider = preload("res://scripts/objects/horse_rider.gd")
const FallingStalactite = preload("res://scripts/objects/falling_stalactite.gd")
const Jett = preload("res://scripts/objects/jett.gd")
const ReaperBoss = preload("res://scripts/objects/reaper_boss.gd")
const WorldChoice = preload("res://scripts/objects/world_choice.gd")
const Darkness = preload("res://scripts/darkness.gd")
const PhantomRider = preload("res://scripts/objects/phantom_rider.gd")
const SkeletonCommander = preload("res://scripts/objects/skeleton_commander.gd")
const WhisperingWillow = preload("res://scripts/objects/whispering_willow.gd")
const Lunox = preload("res://scripts/objects/lunox.gd")
const StarShard = preload("res://scripts/objects/star_shard.gd")
const CaptainZorb = preload("res://scripts/objects/captain_zorb.gd")
const Frostfang = preload("res://scripts/objects/frostfang.gd")
const Charlotte = preload("res://scripts/objects/charlotte.gd")
const ShadowLamp = preload("res://scripts/objects/shadow_lamp.gd")
const Shade = preload("res://scripts/objects/shade.gd")
const Griselda = preload("res://scripts/objects/griselda.gd")
const VanishBlock = preload("res://scripts/objects/vanish_block.gd")
const UnicornCage = preload("res://scripts/objects/unicorn_cage.gd")
const Alexandra = preload("res://scripts/objects/alexandra.gd")
const KeyItem = preload("res://scripts/objects/key.gd")
const LevelPack = preload("res://scripts/level_pack.gd")
const KeyDoor = preload("res://scripts/objects/key_door.gd")
const Zombie = preload("res://scripts/objects/zombie.gd")
const Gremlin = preload("res://scripts/objects/gremlin.gd")
const Ben = preload("res://scripts/objects/ben.gd")
const KingGoliath = preload("res://scripts/objects/king_goliath.gd")
const WebPatch = preload("res://scripts/objects/web_patch.gd")
const SpiderEgg = preload("res://scripts/objects/spider_egg.gd")
const BlackWidow = preload("res://scripts/objects/black_widow.gd")
const Spider = preload("res://scripts/objects/spider.gd")
const SwitchBlocks = preload("res://scripts/objects/switch_blocks.gd")
const GlitchBlocks = preload("res://scripts/objects/glitch_blocks.gd")
const EditGod = preload("res://scripts/objects/edit_god.gd")
const Lever = preload("res://scripts/objects/lever.gd")
const Cog = preload("res://scripts/objects/cog.gd")
const Watcher = preload("res://scripts/objects/watcher.gd")
const William = preload("res://scripts/objects/william.gd")
const Horde = preload("res://scripts/horde.gd")
const IronHeart = preload("res://scripts/iron_heart.gd")
const Pet = preload("res://scripts/objects/pet.gd")
const Race = preload("res://scripts/race.gd")
const Speedrun = preload("res://scripts/speedrun.gd")

## Warp portal pairs: map letter -> colour.
const WARP_COLORS := {
	"a": Color("c77dff"), "b": Color("ffd166"), "c": Color("4ff0d0"), "d": Color("ff6b6b"),
	"e": Color("ff8fd8"), "f": Color("6ba8ff"), "g": Color("ffa94d"), "h": Color("b8ff5a"),
}

var data := {}
var colors := {}
var grid: Array = []
var _map: Array = []  # the map as written, before hidden gems/snakes get covered by fake walls
var width := 0
var height := 0

var player: Player
var hud: Hud
var boss: Node2D  # the Bone King, Mortis the Lich, Alethea the Happy Clown, Jett the Scarecrow, Alexandra, Ben, King Goliath, William, the Phantom Rider or Charlotte
var boss_name := ""
var boss_home := Vector2.ZERO  # the boss's map cell (the middle of it)
## The Shadow Realm's darkness (themes with "dark"): only a little light round
## the skull, lamps and glowing things (scripts/darkness.gd).
var darkness: Darkness
var shades: Array = []
var reaper: Reaper
var reaper_boss: ReaperBoss  # the Reaper fighting you himself, before Jett
var griselda: Griselda
var exit_portal: Area2D
var wraiths: Array = []
var spitters: Array = []
var flame_jets: Array = []
var witches: Array = []
var watchers: Array = []  # watchers `"` from the map (they come back when the skull respawns)
var packed_objects: Array = []  # things for map characters from scripts/level_pack.gd
var magma: Array = []
var guards: Array = []
var critters: Array = []  # snakes, olives and horse riders (they need to know where the player is)
var trolls: Array = []
var stalactites: Array = []
var fake_walls: Node2D
var vanish_blocks: Node2D
var switch_blocks: SwitchBlocks  # red `{` and blue `}` blocks, flipped by levers `/`
var glitch_blocks: GlitchBlocks  # `,` blocks that blink on and off on one rhythm
var cogs: Array = []
var cages: Array = []  # baby unicorns locked up in the Reaper's castle (level 50)
var cracked := {}  # Vector2i cell -> cracked block
var keys: Array = []  # keys `+` (key.gd)
var doors: Array = []  # locked doors `[` and the doors they lead to `]` (key_door.gd)
var zombies: Array = []
var gremlins: Array = []
var ducks: Array = []  # rubber ducks `w` floating on the sludge (level 60)
var spiders: Array = []
var eggs: Array = []  # spider eggs `0` (they come back when the skull respawns)
var widows: Array = []  # black widows `y` from the map (they go home when the skull respawns)
var objects: Node2D
var pet: Pet  # the pet that came with you (scripts/objects/pet.gd), or null
var pet2: Pet  # a "pair" pet's second animal (MJ and Moon), or null
var _pet_chip := 0  # pet hits on the boss since its last lost heart
var horde: Horde  # THE HORDE game mode (Game.mode == "horde"): the arena's waves
var horde_spawns: Array = []  # `@` spots the horde climbs out of
var iron: IronHeart  # IRON HEART (Game.mode == "rush", scripts/iron_heart.gd): the boss rush
var speedrun: Speedrun  # SPEEDRUN (Game.mode == "speedrun", scripts/speedrun.gd): timer, ghost, medals
var guide: Node2D  # Griselda flying along on the moon (a `guide: griselda` level, griselda_guide.gd)
var _guide_points: Array = []
var race: Race  # multiplayer (Game.mode == "race", scripts/net.gd): the other skulls
var _stunned := {}  # enemy -> [seconds left, its process mode before] (Goat Bleat, Troll Thump)
var _stun_stars: Node2D
var _backdrop: Array = []  # the sky and the scenery layers (Calvin's Comic Swap rebuilds them)
var six_seven := false  # Joey's 67 Mode is on
var comic_style := 0  # Calvin's Comic Swap: how many times the look has changed
var _restyle_wait := 0.0
var _painting := false  # Calvin's paintings are on (calvin_art.gd)

var total_gems := 0
var gems := 0
var deaths := 0
var time := 0.0
var running := true
var boss_beaten := false  # the boss was beaten (by you, or by a friend in co-op)
var cutscene := false  # the clock stops while someone's talking
var _ground_body: StaticBody2D  # the merged collision of the ground tiles


func _ready() -> void:
	TileChunk.six_seven = false  # Joey's 67 Mode never carries over to the next level
	TileChunk.paint = {}
	var index := Game.current_level
	if Game.level_count() == 0:
		push_error("No levels found in " + Config.LEVELS_DIR)
		Game.goto_title()
		return
	var is_horde := Game.mode == "horde"
	var is_custom := Game.mode == "custom"  # a level made in the level editor
	var path: String = Game.level_paths[index]
	if is_horde:
		path = Game.HORDE_ARENA
	elif is_custom:
		path = Game.custom_path
	elif Game.mode == "daily":
		path = Daily.LEVEL_PATH  # today's DAILY CHALLENGE (scripts/daily.gd)
	elif Game.mode == "builder":
		path = Game.BUILDER_PATH  # this level, changed with Master Builder
		time = Game.builder_time
	data = LevelData.load_level(path)
	grid = data["grid"]
	if Game.mode == "rush":
		grid = IronHeart.strip(grid)  # no chases, cages or story people in a boss rush
	_map = grid.duplicate()
	_cover_hidden_things()
	width = data["width"]
	height = data["height"]
	colors = Config.get_theme_colors(data["theme"])

	_build_background()
	_build_tiles()
	var start := _build_objects()
	if Game.mode == "rush" and boss:
		start = IronHeart.arena_start(self, boss_home)  # straight into the boss's arena
		time = Game.rush_time  # one clock for the whole rush
	_build_player(start)
	_apply_paintings()
	if colors.get("dark", false):
		darkness = Darkness.new()
		darkness.level = self
		add_child(darkness)

	hud = Hud.new()
	hud.horde = is_horde
	hud.custom = is_custom
	hud.daily = Game.mode == "daily"
	hud.race = Game.mode == "race"
	hud.coop = hud.race and Net.is_coop()
	hud.speedrun = Game.mode == "speedrun"
	add_child(hud)
	if Game.mode == "rush":
		hud.set_level_name("IRON HEART %d/%d  •  %s" % [Game.rush_stage + 1, Game.rush_levels.size(), boss_name])
	elif is_custom:
		hud.set_level_name("MY LEVEL  •  %s" % data["name"])
	elif hud.daily:
		hud.set_level_name("DAILY CHALLENGE  •  %s" % data["name"])
	elif hud.race:
		hud.set_level_name("%s %d/%d  •  %s" % ["CO-OP" if Net.is_coop() else "RACE", Net.stage + 1,
			Net.levels.size(), data["name"]])
	else:
		var tag := "%d" % Game.level_number(index) if Game.world_of(index) == 0 \
			else "%s %d" % [Game.world_label(Game.world_of(index)), Game.level_number(index)]
		hud.set_level_name("%s  •  %s" % [tag, data["name"]])
	hud.restart_requested.connect(Game.restart_level)
	hud.next_requested.connect(Game.next_level)
	hud.menu_requested.connect(Game.leave_level)
	hud.update_stats(gems, total_gems, time, deaths)
	_apply_zoom()
	get_viewport().size_changed.connect(_apply_zoom)
	var touch := TouchControls.new()
	touch.player = player
	hud.power_player = player
	touch.pause_pressed.connect(hud.set_paused.bind(true))
	touch.is_blocked = hud.covers_point
	hud.move_controls_requested.connect(touch.start_editing)
	touch.editing_finished.connect(hud.controls_moved)
	add_child(touch)
	_add_pet()
	LevelPack.level_ready(self)
	if is_horde:
		_start_horde()
		return
	if hud.race:
		race = Race.new()
		race.level = self
		race.player = player
		race.hud = hud
		add_child(race)
		hud.show_banner("%s  •  LEVEL %d OF %d\n%s" % ["CO-OP" if Net.is_coop() else "RACE",
			Net.stage + 1, Net.levels.size(), (data["name"] as String).to_upper()], 2.0, 30)
	elif is_custom:
		hud.show_banner((data["name"] as String).to_upper(), 2.0, 30)
	elif Game.mode == "rush":
		iron = IronHeart.new()
		iron.level = self
		iron.player = player
		iron.hud = hud
		add_child(iron)
		hud.show_banner("IRON HEART  •  BOSS %d OF %d\n%s" % [Game.rush_stage + 1, Game.rush_levels.size(),
			boss_name], 2.4, 30)
		return  # (no level banner: it's straight to the fight)
	else:
		if Game.mode == "speedrun":
			speedrun = Speedrun.new()
			speedrun.level = self
			speedrun.player = player
			speedrun.hud = hud
			add_child(speedrun)
		var world_tag := "" if Game.world_of(index) == 0 else Game.world_label(Game.world_of(index)) + "  •  "
		if speedrun:
			world_tag = "SPEEDRUN  •  " + world_tag
		hud.show_banner("%sLEVEL %d\n%s" % [world_tag, Game.level_number(index), (data["name"] as String).to_upper()], 2.0, 30)
	if guide and not guide.intro.is_empty():
		guide.banner = data["banner"]  # shown when Griselda has finished talking
	elif not (data["banner"] as String).is_empty():
		create_tween().tween_callback(hud.show_banner.bind(data["banner"], 4.5, 22)).set_delay(3.4)


func _process(delta: float) -> void:
	if not _stunned.is_empty():
		_update_stuns(delta)
	if six_seven or comic_style > 0 or _painting:
		_restyle_wait -= delta
		if _restyle_wait <= 0.0:
			_restyle_wait = 0.3
			_restyle_new_things()  # enemies that hatched, rose up or were thrown since
	if horde:
		return  # the horde keeps the HUD up to date itself
	# the clock only starts once you first move
	if running and player.has_moved and not cutscene:
		time += delta
	hud.update_stats(gems, total_gems, time, deaths)


## Brings the pet you picked in the shop (Game.pet_for_level()).
func _add_pet() -> void:
	var pet_data := Game.pet_for_level()
	if pet_data.is_empty():
		return
	var pair: Array = pet_data.get("pair", [""])
	for i in pair.size():
		var p := Pet.new()
		p.id = pet_data["id"]
		p.cat = pair[i]
		p.level = self
		p.player = player
		objects.add_child(p)
		if i == 0:
			pet = p
		else:
			pet2 = p


func _start_horde() -> void:
	horde = Horde.new()
	horde.level = self
	horde.player = player
	horde.hud = hud
	horde.spawn_points = horde_spawns
	add_child(horde)
	hud.show_banner("THE HORDE\nStomp them all! Clear a wave to win gems.", 2.2, 28)


## Zooms the camera in on phones (see Game.phone_zoom), again whenever the
## screen is turned.
func _apply_zoom() -> void:
	var z := Game.phone_zoom()
	player.camera.zoom = Vector2(z, z)


## True if the world position is inside a solid ground tile.
func is_solid_at(world_pos: Vector2) -> bool:
	var x := floori(world_pos.x / T)
	var y := floori(world_pos.y / T)
	if x < 0 or x >= width or y < 0:
		return false
	if y >= height:
		return true
	var c: String = (grid[y] as String)[x]
	if c == "{" or c == "}":
		return switch_blocks != null and switch_blocks.is_on(c)
	if c == ",":
		return glitch_blocks != null and glitch_blocks.on
	return c == "#" or c == "-" or c == "X" or c == "I" or c == "H" or c == "m" or c == "?" or c == "=" or c == "*"


## The map character at a world position ("." outside the map).
func tile_at(world_pos: Vector2) -> String:
	var x := floori(world_pos.x / T)
	var y := floori(world_pos.y / T)
	if x < 0 or x >= width or y < 0 or y >= height:
		return "."
	return (grid[y] as String)[x]


## Gives the camera a quick shake (used by the boss).
func shake(strength: float = 8.0, duration: float = 0.35) -> void:
	var cam := player.camera
	var tw := create_tween()
	var steps := int(duration / 0.04)
	for i in steps:
		var k := 1.0 - float(i) / steps
		tw.tween_property(cam, "offset", Vector2(randf_range(-1, 1), randf_range(-1, 1)) * strength * k, 0.04)
	tw.tween_property(cam, "offset", Vector2.ZERO, 0.04)


# ---------------------------------------------------------------------
#  Building
# ---------------------------------------------------------------------
func _build_background() -> void:
	var sky_layer := CanvasLayer.new()
	_backdrop = [sky_layer]
	sky_layer.layer = -100
	add_child(sky_layer)
	var sky := SkyBg.new()
	sky.colors = colors
	sky_layer.add_child(sky)

	var parallax := ParallaxBackground.new()
	parallax.layer = -99
	add_child(parallax)
	_backdrop.append(parallax)
	var layers := [[0.15, colors["far"], 0.0, 3], [0.4, colors["near"], 1.0, 9]]
	for l in layers:
		var pl := ParallaxLayer.new()
		pl.motion_scale = Vector2(l[0], 0.0)
		pl.motion_mirroring = Vector2(Scenery.SEGMENT, 0)
		parallax.add_child(pl)
		var s := Scenery.new()
		s.kind = colors["scenery"]
		s.color = l[1]
		s.depth = l[2]
		s.seed_value = l[3]
		pl.add_child(s)


func _build_tiles() -> void:
	# Pictures (split into slices so off-screen slices aren't drawn)
	for x0 in range(0, width, CHUNK_COLUMNS):
		var chunk := TileChunk.new()
		chunk.grid = grid
		chunk.x_from = x0
		chunk.x_to = x0 + CHUNK_COLUMNS
		chunk.colors = colors
		add_child(chunk)

	_build_collision()


## Collision: merge tiles into as few rectangles as possible. Built again
## when Noah the Beaver gnaws blocks away (`gnaw`).
func _build_collision() -> void:
	if _ground_body != null and is_instance_valid(_ground_body):
		_ground_body.queue_free()
	var body := StaticBody2D.new()
	_ground_body = body
	body.collision_layer = 1
	body.collision_mask = 0
	add_child(body)
	for ch in ["#", "I", "-", "m", "?", "=", "*"]:
		var open := {}  # "x0,x1" -> Rect2i of rows above that can grow down
		var done: Array[Rect2i] = []
		for y in height:
			var row: String = grid[y]
			var runs := {}
			var x := 0
			while x < width:
				if row[x] == ch:
					var x0 := x
					while x < width and row[x] == ch:
						x += 1
					runs["%d,%d" % [x0, x]] = Vector2i(x0, x)
				else:
					x += 1
			var next_open := {}
			for key in runs:
				var r: Vector2i = runs[key]
				if ch != "-" and open.has(key):
					var rect: Rect2i = open[key]
					rect.size.y += 1
					next_open[key] = rect
					open.erase(key)
				else:
					next_open[key] = Rect2i(r.x, y, r.y - r.x, 1)
			for key in open:
				done.append(open[key])
			open = next_open
		for key in open:
			done.append(open[key])
		for rect in done:
			var shape := CollisionShape2D.new()
			var rs := RectangleShape2D.new()
			if ch == "-":
				rs.size = Vector2(rect.size.x * T, 10)
				shape.position = Vector2(rect.position.x * T + rect.size.x * T * 0.5, rect.position.y * T + 5)
				shape.one_way_collision = true
			else:
				rs.size = Vector2(rect.size) * T
				shape.position = Vector2(rect.position) * T + rs.size * 0.5
			shape.shape = rs
			body.add_child(shape)

	# invisible walls at both ends of the level
	for wall_x in [-T * 0.5, width * T + T * 0.5]:
		var shape := CollisionShape2D.new()
		var rs := RectangleShape2D.new()
		rs.size = Vector2(T, height * T + 4000)
		shape.shape = rs
		shape.position = Vector2(wall_x, height * T * 0.5 - 2000)
		body.add_child(shape)


## A gem or a snake inside a fake wall (a row like `%%o%o%%`, with `%` at both
## ends) gets a fake block drawn over it too, so the secret doesn't show as a hole.
## The thing itself is still built from `_map`.
func _cover_hidden_things() -> void:
	for y in grid.size():
		var row: String = grid[y]
		var x := 0
		while x < row.length():
			if row[x] != "%":
				x += 1
				continue
			var x0 := x
			while x < row.length() and row[x] in ["%", "o", "N", "+"]:
				x += 1
			var x1 := x - 1
			while x1 > x0 and row[x1] != "%":
				x1 -= 1
			for i in range(x0, x1 + 1):
				if row[i] != "%":
					row = row.substr(0, i) + "%" + row.substr(i + 1)
		grid[y] = row


## Places everything that isn't plain ground. Returns the start position.
## A thing for one of LevelPack's map characters (a boss, if it says so).
func _build_packed(c: String, center: Vector2) -> void:
	var o := LevelPack.make(c)
	if o == null:
		return
	o.position = center
	if "level" in o:
		o.level = self
	if "is_solid" in o:
		o.is_solid = is_solid_at
	if LevelPack.boss_name(c) != "":
		boss_home = center
		boss = o
		boss_name = LevelPack.boss_name(c)
		boss.defeated.connect(_on_boss_defeated)
	objects.add_child(o)
	packed_objects.append(o)


func _build_objects() -> Vector2:
	var start := Vector2(2 * T, (height - 3) * T)
	objects = Node2D.new()
	objects.name = "Objects"
	add_child(objects)
	var signs: Dictionary = data["signs"]
	var guide_on := str(data.get("guide", "")) == "griselda" and Game.mode != "rush"
	_guide_points = []
	for row in grid:
		if (row as String).contains("{") or (row as String).contains("}") or (row as String).contains("/"):
			switch_blocks = SwitchBlocks.new()
			switch_blocks.grid = grid
			switch_blocks.beat = data.get("beat", 0.0)
			add_child(switch_blocks)
			break
	for row in grid:
		if (row as String).contains(","):
			glitch_blocks = GlitchBlocks.new()
			glitch_blocks.grid = grid
			add_child(glitch_blocks)
			break
	var warps := {}  # letter -> portals
	var chase_from := -1.0
	var chase_to := -1.0

	for y in height:
		var row: String = _map[y]
		var x := 0
		while x < width:
			var c := row[x]
			var center := Vector2(x * T + T * 0.5, y * T + T * 0.5)
			var corner := Vector2(x * T, y * T)
			var run := 1
			if c in ["^", "v", "~", "M", "V", "F", "m"]:
				while x + run < width and row[x + run] == c:
					run += 1
			var made := objects.get_child_count()
			match c:
				"P":
					start = center
				"@":
					horde_spawns.append(center)
				"o":
					var g := Gem.new()
					g.position = center
					g.olive = colors.get("style", "") == "olive"
					g.collected.connect(_on_gem_collected)
					objects.add_child(g)
					total_gems += 1
				"C":
					var cp := Checkpoint.new()
					cp.position = center
					cp.activated.connect(_on_checkpoint)
					objects.add_child(cp)
				"E":
					exit_portal = ExitPortal.new()
					exit_portal.position = center
					exit_portal.reached.connect(_on_exit_reached)
					objects.add_child(exit_portal)
				"K", "L", "A", "O", "u", "n", "j", "p", "(", "_", "`", "\\", "$", "☾", "☠", "❄":
					boss_home = center
					if c == "K":
						boss = BoneKing.new()
						boss.position = center + Vector2(0, -28)
						boss_name = BoneKing.BOSS_NAME
					elif c == "A":
						boss = Alethea.new()
						boss.position = center + Vector2(0, -28)
						boss_name = Alethea.BOSS_NAME
					elif c == "O":
						boss = Jett.new()
						boss.position = center + Vector2(0, -28)
						boss_name = Jett.BOSS_NAME
					elif c == "u":
						boss = Alexandra.new()
						boss.position = center + Vector2(0, 16.0 - Alexandra.FEET)
						boss_name = Alexandra.BOSS_NAME
					elif c == "p":
						boss = William.new()
						boss.position = center + Vector2(0, 16.0)
						boss_name = William.BOSS_NAME
					elif c == "`":
						boss = EditGod.new()
						boss.position = center + Vector2(0, 16.0)
						boss_name = EditGod.BOSS_NAME
					elif c == "\\":
						boss = Charlotte.new()
						boss.position = center + Vector2(0, 16.0)
						boss_name = Charlotte.BOSS_NAME
					elif c == "(":
						boss = PhantomRider.new()
						boss.position = center + Vector2(0, 16.0)
						boss_name = PhantomRider.BOSS_NAME
					elif c == "_":
						boss = SkeletonCommander.new()
						boss.position = center + Vector2(0, 16.0)
						boss_name = SkeletonCommander.BOSS_NAME
					elif c == CaptainZorb.MAP_CHAR:
						boss = CaptainZorb.new()
						boss.position = center + Vector2(0, 16.0)
						boss_name = CaptainZorb.BOSS_NAME
					elif c == Lunox.MAP_CHAR:
						boss = Lunox.new()
						boss.position = center + Vector2(0, 16.0)
						boss_name = Lunox.BOSS_NAME
					elif c == Frostfang.MAP_CHAR:
						boss = Frostfang.new()
						boss.position = center + Vector2(0, 16.0)
						boss_name = Frostfang.BOSS_NAME
					elif c == "$":
						boss = WhisperingWillow.new()
						boss.position = center + Vector2(0, 16.0)
						boss_name = WhisperingWillow.BOSS_NAME
					elif c == "j":
						boss = KingGoliath.new()
						boss.position = center + Vector2(0, 16.0)
						boss_name = KingGoliath.BOSS_NAME
					elif c == "n":
						boss = Ben.new()
						boss.position = center + Vector2(0, 16.0 - Ben.HALF_HEIGHT)
						boss_name = Ben.BOSS_NAME
					else:
						boss = Lich.new()
						boss.position = center
						boss_name = Lich.BOSS_NAME
					boss.level = self
					boss.defeated.connect(_on_boss_defeated)
					objects.add_child(boss)
				"a", "b", "c", "d", "e", "f", "g", "h":
					var wp := WarpPortal.new()
					wp.position = center
					wp.color = WARP_COLORS[c]
					objects.add_child(wp)
					if not warps.has(c):
						warps[c] = []
					warps[c].append(wp)
				"F":
					var fj := FlameJet.new()
					fj.width_tiles = run
					fj.dir = 1.0 if is_solid_at(center + Vector2(0, T)) or not is_solid_at(center + Vector2(0, -T)) else -1.0
					fj.length_tiles = _flame_length(x, y, run, fj.dir)
					fj.color = colors["liquid"]
					fj.position = corner
					objects.add_child(fj)
					flame_jets.append(fj)
				"|":
					# a sideways shadow flame: fires away from the wall it's on
					var sj := FlameJet.new()
					var side := 1.0 if is_solid_at(center + Vector2(-T, 0)) or not is_solid_at(center + Vector2(T, 0)) else -1.0
					sj.length_tiles = _side_flame_length(x, y, side)
					sj.color = colors["liquid"]
					sj.rotation = side * PI * 0.5  # the jet is drawn firing "up", turned on its side
					sj.position = corner + (Vector2(T, 0) if side > 0.0 else Vector2(0, T))
					objects.add_child(sj)
					flame_jets.append(sj)
				"\"":
					var wa := Watcher.new()
					wa.position = center
					wa.is_solid = is_solid_at
					objects.add_child(wa)
					watchers.append(wa)
				"Y":
					chase_from = center.x
				"Z":
					chase_to = center.x
				"G", "B":
					var gh := Ghost.new()
					gh.kind = "bat" if c == "B" else "ghost"
					gh.travel = 80.0 if c == "B" else 96.0
					gh.position = center
					objects.add_child(gh)
				"N", "U":
					var cr: CharacterBody2D = Snake.new() if c == "N" else Olive.new()
					cr.position = center
					cr.is_solid = is_solid_at
					objects.add_child(cr)
					critters.append(cr)
				"k":
					var hr := HorseRider.new()
					hr.position = center + Vector2(0, -6)
					hr.is_solid = is_solid_at
					objects.add_child(hr)
					critters.append(hr)
				"t":
					var tr := Troll.new()
					tr.position = center + Vector2(0, -14)
					tr.is_solid = is_solid_at
					tr.level = self
					objects.add_child(tr)
					trolls.append(tr)
				"!":
					var st := FallingStalactite.new()
					st.level = self
					st.color = colors["tile_light"]
					st.position = corner
					objects.add_child(st)
					stalactites.append(st)
				"r":
					reaper_boss = ReaperBoss.new()
					reaper_boss.level = self
					reaper_boss.position = center
					objects.add_child(reaper_boss)
				"q":
					var cage := UnicornCage.new()
					cage.position = center + Vector2(0, 16)
					cage.index = cages.size()
					objects.add_child(cage)
					cages.append(cage)
				"&":
					griselda = Griselda.new()
					griselda.level = self
					griselda.position = center
					objects.add_child(griselda)
				"S":
					var sk := Skeleton.new()
					sk.position = center
					sk.is_solid = is_solid_at
					sk.glow = _weird_colour(x, y)
					objects.add_child(sk)
				"X":
					var cb := CrumbleBlock.new()
					cb.position = corner
					cb.color = colors["tile_light"]
					objects.add_child(cb)
				"H":
					var cb2 := CrackedBlock.new()
					cb2.position = corner
					cb2.color = (colors["tile_light"] as Color).lerp(Color("8a7aa0"), 0.4)
					objects.add_child(cb2)
					cracked[Vector2i(x, y)] = cb2
				"T":
					var sp := SkullSpitter.new()
					sp.position = center
					sp.is_solid = is_solid_at
					objects.add_child(sp)
					spitters.append(sp)
				"Q":
					var wi := Witch.new()
					wi.position = center
					wi.is_solid = is_solid_at
					objects.add_child(wi)
					witches.append(wi)
				">", "<":
					var cn := Cannon.new()
					cn.dir = 1.0 if c == ">" else -1.0
					cn.position = center
					objects.add_child(cn)
				"D":
					var sg := SkeletonGuard.new()
					sg.position = center
					sg.glow = _weird_colour(x, y)
					objects.add_child(sg)
					guards.append(sg)
				"m":
					var mb := MagmaBlock.new()
					mb.width_tiles = run
					mb.position = corner
					objects.add_child(mb)
					magma.append(mb)
				")":
					var lamp := ShadowLamp.new()
					lamp.position = center
					objects.add_child(lamp)
				"'":
					var sh := Shade.new()
					sh.position = center
					objects.add_child(sh)
					shades.append(sh)
				"R":
					var wr := Wraith.new()
					wr.position = center
					objects.add_child(wr)
					wraiths.append(wr)
				"W":
					var v := SoulVent.new()
					var h := 0
					while h < 9 and y - h - 1 >= 0 and not is_solid_at(center + Vector2(0, -(h + 1) * T)):
						h += 1
					v.height_tiles = h + 1
					v.position = center
					objects.add_child(v)
				"✦":
					var st := StarShard.new()
					st.position = center
					st.level = self
					objects.add_child(st)
				"J":
					var jp := JumpPad.new()
					jp.position = center
					objects.add_child(jp)
				"^", "v", "~":
					var hz := Hazard.new()
					hz.kind = {"^": "spikes", "v": "ceiling_spikes", "~": "liquid"}[c]
					hz.width_tiles = run
					hz.color = colors["liquid"] if c == "~" else colors["hazard"]
					hz.olive = colors.get("style", "") == "olive"
					hz.position = corner
					objects.add_child(hz)
				"M", "V":
					var mp := MovingPlatform.new()
					mp.axis = "v" if c == "V" else "h"
					mp.width_tiles = run
					mp.travel = 4 * T
					mp.period = 4.0
					mp.color = colors["platform"]
					mp.position = corner
					objects.add_child(mp)
				"w":
					var dk := RubberDuck.new()
					dk.position = Vector2(center.x, (y + 1) * T)
					dk.is_solid = is_solid_at
					dk.tile_at = tile_at
					objects.add_child(dk)
					ducks.append(dk)
				"+":
					var ky := KeyItem.new()
					ky.position = center
					ky.level = self
					objects.add_child(ky)
					keys.append(ky)
				"[", "]":
					var dr := KeyDoor.new()
					dr.position = center
					dr.locked = c == "["
					dr.level = self
					objects.add_child(dr)
					doors.append(dr)
				"z":
					var zb := Zombie.new()
					zb.position = center + Vector2(0, 16.0 - Zombie.FEET)
					zb.is_solid = is_solid_at
					zb.level = self
					objects.add_child(zb)
					zombies.append(zb)
				"i":
					var gr := Gremlin.new()
					gr.position = center + Vector2(0, 16.0 - Gremlin.FEET)
					gr.is_solid = is_solid_at
					gr.level = self
					objects.add_child(gr)
					gremlins.append(gr)
				"s":
					var sp_top := 0
					while sp_top < height - 1 and is_solid_at(Vector2(center.x, sp_top * T + 16)):
						sp_top += 1
					var sp_bottom := height - 1
					while sp_bottom > sp_top and is_solid_at(Vector2(center.x, sp_bottom * T + 16)):
						sp_bottom -= 1
					var spd := Spider.new()
					spd.top_y = sp_top * T + Spider.FEET
					spd.bottom_y = (sp_bottom + 1) * T - Spider.FEET
					spd.position = Vector2(center.x, clampf(center.y, spd.top_y, spd.bottom_y))
					objects.add_child(spd)
					spiders.append(spd)
				"x":
					var wb := WebPatch.new()
					wb.position = corner
					objects.add_child(wb)
				"0":
					var egg := SpiderEgg.new()
					egg.position = center + Vector2(0, 16.0 - SpiderEgg.RADIUS)
					egg.is_solid = is_solid_at
					egg.level = self
					objects.add_child(egg)
					eggs.append(egg)
				"y":
					var bw := BlackWidow.new()
					bw.position = center + Vector2(0, 16.0 - BlackWidow.FEET)
					bw.is_solid = is_solid_at
					bw.level = self
					objects.add_child(bw)
					widows.append(bw)
				"/":
					var lv := Lever.new()
					lv.position = center
					lv.blocks = switch_blocks
					objects.add_child(lv)
				"l":
					var cg := Cog.new()
					cg.position = center
					cg.grid = grid
					objects.add_child(cg)
					cogs.append(cg)
				_:
					if LevelPack.chars().has(c):
						_build_packed(c, center)
					elif c.is_valid_int() and c != "0" and guide_on:
						_guide_points.append([center.x, center.y, signs.get(c, "")])  # Griselda says it instead
					elif c.is_valid_int() and c != "0":
						var s := HintSign.new()
						s.text = signs.get(c, "")
						s.position = center
						s.min_x = 8.0
						s.max_x = width * T - 8.0
						objects.add_child(s)
			for i in range(made, objects.get_child_count()):
				objects.get_child(i).set_meta("map_char", c)  # Calvin's paintings find things by this
				objects.get_child(i).set_meta("map_run", run)
			x += run
	_build_gravity_zones(objects)
	if guide_on:
		guide = GriseldaGuide.new()
		guide.points = _guide_points
		if Game.mode != "race":
			guide.intro = data.get("guide_intro", [])
		objects.add_child(guide)
	var has_fake := false
	var has_vanish := false
	for row in grid:
		if (row as String).contains("%"):
			has_fake = true
		if (row as String).contains("?"):
			has_vanish = true
	if has_fake:
		fake_walls = FakeWall.new()
		fake_walls.grid = grid
		fake_walls.colors = colors
		add_child(fake_walls)
	if has_vanish:
		vanish_blocks = VanishBlock.new()
		vanish_blocks.grid = grid
		add_child(vanish_blocks)
	_pair_doors()
	for letter in warps:
		var pair: Array = warps[letter]
		if pair.size() != 2:
			push_warning("Warp portal '%s' needs exactly 2 in the level (found %d)" % [letter, pair.size()])
			continue
		pair[0].partner = pair[1]
		pair[1].partner = pair[0]
	if chase_from >= 0.0 and chase_to >= 0.0:
		reaper = Reaper.new()
		reaper.level = self
		reaper.start_x = chase_from
		reaper.end_x = chase_to
		reaper.boss_name = boss_name if boss_name != "" else "my servants"
		objects.add_child(reaper)
	# in a boss level the exit only appears once the boss is beaten
	if boss and exit_portal:
		exit_portal.visible = false
		exit_portal.process_mode = Node.PROCESS_MODE_DISABLED
	return start


## The first locked door `[` from the left goes with the first `]` from the
## left, the second with the second, and so on.
func _pair_doors() -> void:
	var locked := doors.filter(func(d): return d.locked)
	var far := doors.filter(func(d): return not d.locked)
	var by_x := func(a, b): return a.position.x < b.position.x
	locked.sort_custom(by_x)
	far.sort_custom(by_x)
	if locked.size() != far.size():
		push_warning("Every locked door '[' needs a door ']' to lead to (found %d and %d)" % [locked.size(), far.size()])
	for i in mini(locked.size(), far.size()):
		var col: Color = KeyDoor.PAIR_COLORS[i % KeyDoor.PAIR_COLORS.size()]
		locked[i].partner = far[i]
		far[i].partner = locked[i]
		locked[i].color = col
		far[i].color = col


## How many tiles a flame jet at (x, y), `run` tiles wide, reaches before its
## fire hits something solid (it counts its own tile).
func _flame_length(x: int, y: int, run: int, dir: float) -> int:
	var n := 1
	while n < FlameJet.MAX_TILES:
		var row_y := (y - dir * n) * T + T * 0.5
		for i in run:
			if is_solid_at(Vector2((x + i) * T + T * 0.5, row_y)):
				return n
		n += 1
	return n


## How far a sideways flame `|` reaches before something solid (at most FlameJet.MAX_TILES).
## In the dark (the Shadow Realm) skeletons and guards are the Skeleton
## Commander's soldiers: they come in weird colours and glow a little.
func _weird_colour(x: int, y: int) -> Color:
	if not colors.get("dark", false):
		return Color(0, 0, 0, 0)
	return SkeletonCommander.WEIRD[(x * 7 + y * 3) % SkeletonCommander.WEIRD.size()]


func _side_flame_length(x: int, y: int, side: float) -> int:
	var n := 1
	while n < FlameJet.MAX_TILES:
		if is_solid_at(Vector2((x + side * n) * T + T * 0.5, y * T + T * 0.5)):
			return n
		n += 1
	return n


func _build_player(start: Vector2) -> void:
	player = Player.new()
	player.add_to_group("player")
	player.position = start
	var abilities: String = data["abilities"]
	player.gravity_scale = clampf(data.get("gravity", 1.0), 0.3, 1.5)
	player.can_double_jump = abilities.contains("double")
	player.can_dash = abilities.contains("dash")
	player.can_wall_jump = abilities.contains("wall")
	player.can_slam = abilities.contains("slam")
	player.on_slam = _on_slam
	player.tile_at = tile_at
	player.kill_y = height * T + 64
	player.died.connect(func():
		deaths += 1
		if Game.mode != "custom":
			Game.add_stat("deaths")  # for ACHIEVEMENTS
			Game.save_progress()
	)
	add_child(player)
	if guide:
		guide.player = player
		guide.level = self
	if boss:
		player.respawned.connect(boss.reset)
	for sp in spitters:
		sp.player = player
	for fj in flame_jets:
		fj.player = player
	for wi in witches:
		wi.player = player
		player.respawned.connect(wi.reset)
	for wa in watchers:
		wa.player = player
		player.respawned.connect(wa.reset)
	for po in packed_objects:
		if "player" in po:
			po.player = player
		if po != boss and po.has_method("reset"):
			player.respawned.connect(po.reset)
	for mb in magma:
		mb.player = player
	for sg in guards:
		sg.player = player
	for cr in critters:
		cr.player = player
	for tr in trolls:
		tr.player = player
		player.respawned.connect(tr.reset)
	for st in stalactites:
		st.player = player
	for sd in spiders:
		sd.player = player
	for cg in cogs:
		cg.player = player
	if glitch_blocks:
		glitch_blocks.player = player
	if switch_blocks:
		switch_blocks.player = player
		player.respawned.connect(switch_blocks.restore)
	for ky in keys:
		ky.player = player
	if not keys.is_empty():
		player.fancy_move.connect(_drop_keys)
		player.died.connect(_keys_home)
	for dr in doors:
		dr.player = player
	for zb in zombies:
		zb.player = player
	for gr in gremlins:
		gr.player = player
	for eg in eggs:
		eg.player = player
		player.respawned.connect(eg.reset)
	for bw in widows:
		bw.player = player
		player.respawned.connect(bw.reset)
	for dk in ducks:
		dk.player = player
		player.respawned.connect(dk.reset)
	if reaper_boss:
		reaper_boss.player = player
		player.respawned.connect(reaper_boss.reset)
	if griselda:
		griselda.player = player
	if fake_walls:
		fake_walls.player = player
	if vanish_blocks:
		vanish_blocks.player = player
	if reaper:
		reaper.player = player
		player.respawned.connect(reaper.reset)
	for wr in wraiths:
		wr.player = player
		player.respawned.connect(wr.reset)
	for sh in shades:
		sh.player = player
		sh.level = self
		player.respawned.connect(sh.reset)
	var cam: Camera2D = player.camera
	cam.limit_left = 0
	cam.limit_right = width * T
	cam.limit_bottom = height * T
	cam.reset_smoothing()


# ---------------------------------------------------------------------
#  Events
# ---------------------------------------------------------------------
func _on_gem_collected() -> void:
	gems += 1


func _on_checkpoint(cp: Node2D) -> void:
	player.respawn_point = cp.global_position
	if speedrun:
		speedrun.checkpoint(cp)
	if switch_blocks:
		switch_blocks.save()


## One reverse-gravity zone per connected patch of `:` cells (covering the
## patch's bounding box, so gems or enemies inside a patch are fine).
func _build_gravity_zones(parent: Node) -> void:
	var seen := {}
	for y in height:
		for x in width:
			if seen.has(Vector2i(x, y)) or (grid[y] as String)[x] != ":":
				continue
			var lo := Vector2i(x, y)
			var hi := Vector2i(x, y)
			var stack := [Vector2i(x, y)]
			seen[Vector2i(x, y)] = true
			while not stack.is_empty():
				var c: Vector2i = stack.pop_back()
				lo = Vector2i(mini(lo.x, c.x), mini(lo.y, c.y))
				hi = Vector2i(maxi(hi.x, c.x), maxi(hi.y, c.y))
				for dy in [-1, 0, 1]:
					for dx in [-1, 0, 1]:
						var n := c + Vector2i(dx, dy)
						if n.x < 0 or n.y < 0 or n.x >= width or n.y >= height or seen.has(n):
							continue
						if (grid[n.y] as String)[n.x] == ":":
							seen[n] = true
							stack.append(n)
			var z := GravityZone.new()
			z.position = Vector2(lo) * T
			z.size = Vector2(hi - lo + Vector2i.ONE) * T
			parent.add_child(z)


## Called by the player when a ground slam lands. Smashes cracked blocks under
## the skull's feet and flattens enemies close by. Returns true if a block broke.
func _on_slam(feet: Vector2) -> bool:
	var g := player.gravity_dir
	var broke := false
	for dx in [-9.0, 0.0, 9.0]:
		var p := feet + Vector2(dx, 6.0 * g)
		var cell := Vector2i(floori(p.x / T), floori(p.y / T))
		if cracked.has(cell):
			var block: Node = cracked[cell]
			cracked.erase(cell)
			_set_cell(cell, ".")
			if is_instance_valid(block):
				block.smash()
			broke = true
	if not broke:
		shake(6.0, 0.25)
		for o in get_node("Objects").get_children():
			if o.has_method("slam_hit") and o.global_position.distance_to(feet) < 2.6 * T:
				o.slam_hit()
	return broke


# ---------------------------------------------------------------------
#  Keys, doors and zombies
# ---------------------------------------------------------------------
## The keys the skull is carrying, in the order it picked them up.
func carried_keys() -> Array:
	return keys.filter(func(k): return is_instance_valid(k) and k.is_carried())


## Where a carried key goes in the line behind the skull (0 = closest).
func key_slot(key: Node2D) -> int:
	return maxi(0, carried_keys().find(key))


## A locked door takes the key that's been carried longest (null if none).
func take_key() -> Node2D:
	var carried := carried_keys()
	if carried.is_empty():
		return null
	var key: Node2D = carried[0]
	keys.erase(key)
	return key


## A double jump or a dash shakes every carried key loose.
func _drop_keys() -> void:
	for k in carried_keys():
		k.drop()


func _keys_home() -> void:
	for k in keys:
		if is_instance_valid(k):
			k.send_home()


## A zombie's head hit another enemy: it turns into a zombie.
func zombify(enemy: Node2D) -> void:
	if not is_instance_valid(enemy) or not enemy.can_zombify():
		return
	var box: Rect2 = enemy.zombie_box()
	var zb := Zombie.new()
	zb.position = Vector2(box.get_center().x, box.end.y - Zombie.FEET - 1.0)
	zb.is_solid = is_solid_at
	zb.level = self
	zb.player = player
	zb.turning = true
	zb.facing = signf(player.global_position.x - zb.position.x) if player else -1.0
	if zb.facing == 0.0:
		zb.facing = -1.0
	objects.add_child(zb)
	zombies.append(zb)
	if horde:
		horde.adopt(zb, enemy)  # it's still part of the wave
	enemy.remove_from_group("zombie_food")
	enemy.queue_free()
	Sfx.play("groan", 0.8)


func _set_cell(cell: Vector2i, c: String) -> void:
	var row: String = grid[cell.y]
	grid[cell.y] = row.substr(0, cell.x) + c + row.substr(cell.x + 1)


## Co-op: a friend beat this level's boss, so it's beaten here too. The boss
## is hidden and stopped (not freed: the Reaper's fight in level 40 still asks
## it where to drop the skull), and the exit opens.
func team_beat_boss(friend: String) -> void:
	if boss == null or not is_instance_valid(boss) or boss_beaten:
		return
	boss_beaten = true
	_puff(boss.global_position, Config.COLOR_GOLD)
	if player.respawned.is_connected(boss.reset):
		player.respawned.disconnect(boss.reset)
	boss.visible = false
	boss.process_mode = Node.PROCESS_MODE_DISABLED
	hud.hide_boss_bar()
	for proj in get_tree().get_nodes_in_group("boss_projectile"):
		proj.queue_free()
	hud.show_banner("%s BEAT %s!\nThe way out is open." % [friend.to_upper(), boss_name], 3.5, 26)
	if exit_portal:
		exit_portal.visible = true
		exit_portal.process_mode = Node.PROCESS_MODE_INHERIT
		exit_portal.scale = Vector2.ZERO
		create_tween().tween_property(exit_portal, "scale", Vector2.ONE, 0.6) \
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _on_boss_defeated() -> void:
	if boss_beaten:
		return
	boss_beaten = true
	if iron:
		iron.boss_down()  # IRON HEART: on to the next boss
		return
	if race and Net.is_coop():
		Net.coop_boss_beaten()  # beaten for the whole team
	var text := "%s IS DEFEATED!\nThe way out is open." % boss_name
	if boss and boss.has_method("defeat_text"):
		text = boss.defeat_text()
	hud.show_banner(text, 3.5, 26)
	if _ends_world():
		_start_world_choice()
	if exit_portal:
		exit_portal.visible = true
		exit_portal.process_mode = Node.PROCESS_MODE_INHERIT
		exit_portal.scale = Vector2.ZERO
		create_tween().tween_property(exit_portal, "scale", Vector2.ONE, 0.6) \
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## True on the level that opens another world (classic level 80, William),
## played for real: beating its boss ends with a choice.
func _ends_world() -> bool:
	if race or not (Game.mode == "classic" or Game.mode == "builder"):
		return false
	return Game.world_gated_by(Game.current_level) > 0


## The skull looks at the way out and at a dark portal, then it all goes black
## and you're back on the title screen with the next world open.
func _start_world_choice() -> void:
	var choice := WorldChoice.new()
	choice.level = self
	choice.exit_pos = exit_portal.global_position if exit_portal else boss_home
	choice.portal_pos = Vector2(2.0 * boss_home.x - choice.exit_pos.x, choice.exit_pos.y + 16.0)
	if exit_portal == null:
		choice.portal_pos = boss_home + Vector2(-12 * T, 16.0)
	choice.finished.connect(_finish_world)
	add_child(choice)
	choice.start()


func _finish_world() -> void:
	running = false
	var next := Game.world_gated_by(Game.current_level)
	var was_open := Game.world_unlocked(next)
	Game.complete_level(Game.current_level, time, gems, deaths, total_gems)
	if not was_open and Game.world_unlocked(next):
		Game.world_news = next
	Game.goto_title()


func _on_exit_reached() -> void:
	if not running:
		return
	running = false
	if race and Net.is_coop():
		# co-op: you made it! You can still run about (and help your friends)
		# while the rest of the team gets here (scripts/race.gd)
		Sfx.play("win")
		Net.coop_arrived()
		race.arrived()
		return
	player.frozen = true
	if race:
		# multiplayer: straight on to the race's next level (no gems, nothing unlocked)
		var last := Net.stage + 1 >= Net.levels.size()
		hud.show_banner("FINISHED!" if last else "NEXT LEVEL!", 1.0, 34)
		Game.add_season_stars(Game.BattlePass.STAR_RACE_STAGE)  # BATTLE PASS stars
		Game.save_progress()
		Sfx.play("win")
		create_tween().tween_callback(Net.stage_done).set_delay(0.0 if last else 0.8)
		return
	if Game.mode == "custom":
		# your own level: no gems for the bag, nothing to unlock
		hud.update_stats(gems, total_gems, time, deaths)
		create_tween().tween_callback(hud.show_complete.bind(time, gems, total_gems, deaths, false, true)) \
			.set_delay(0.6)
		return
	if Game.mode == "daily":
		# DAILY CHALLENGE: gems only on the first finish of the day; the time goes on the board
		var best := Daily.finished(time, gems)
		hud.update_stats(gems, total_gems, time, deaths)
		create_tween().tween_callback(hud.show_complete.bind(time, gems, total_gems, deaths, best, true)) \
			.set_delay(0.6)
		return
	var key := str(Game.current_level)
	var new_best: bool = Game.best_times.has(key) and time < Game.best_times[key]
	Game.complete_level(Game.current_level, time, gems, deaths, total_gems)
	if speedrun:
		hud.speedrun_result = speedrun.finish(time)
	hud.update_stats(gems, total_gems, time, deaths)
	create_tween().tween_callback(hud.show_complete.bind(time, gems, total_gems, deaths, new_best,
		Game.is_last_level(Game.current_level))).set_delay(0.6)


# ---------------------------------------------------------------------
#  Skin abilities (scripts/abilities.gd) reach into the level through these
# ---------------------------------------------------------------------
## Every enemy in the level that abilities can touch (bosses aren't).
func mobs() -> Array:
	var out: Array = []
	if objects == null:
		return out
	for o in objects.get_children():
		if Abilities.mob_kind(o) != "" and not o.is_queued_for_deletion() and o != boss:
			out.append(o)
	return out


func _mob_close(o: Node2D, pos: Vector2, r: float) -> bool:
	var reach: float = Abilities.MOBS[Abilities.mob_kind(o)]["reach"]
	return o.global_position.distance_to(pos) < reach + r


## The nearest enemy within `r` of `pos` (plus its own size), or null.
func mob_in_reach(pos: Vector2, r: float) -> Node2D:
	var best: Node2D = null
	var best_d := INF
	for o in mobs():
		var d: float = o.global_position.distance_to(pos)
		if _mob_close(o, pos, r) and d < best_d:
			best = o
			best_d = d
	return best


## True while a boss fight is on (bosses aren't fooled by the scarecrow).
func boss_fight_on() -> bool:
	return hud != null and hud.boss_bar_shown()


## Beats an enemy for good (it doesn't come back), in a puff of bone dust.
func smite(o: Node2D) -> void:
	if not is_instance_valid(o) or o.is_queued_for_deletion():
		return
	_stunned.erase(o)
	if o.has_signal("defeated"):
		o.emit_signal("defeated")  # THE HORDE counts it
	_puff(o.global_position, Color(Config.COLOR_BONE))
	o.queue_free()


## Risaan eats an enemy: gone, like smite, but into his mouth.
func gobble(o: Node2D) -> void:
	if not is_instance_valid(o):
		return
	_stunned.erase(o)
	if o.has_signal("defeated"):
		o.emit_signal("defeated")
	o.queue_free()


## Skull Rain: beats every enemy the skull touches, and any boss outright.
## `bosses` false = enemies only (Chance the Dice's Lucky Star).
func smite_near(pos: Vector2, r: float, bosses: bool = true) -> void:
	for o in mobs():
		if _mob_close(o, pos, r):
			smite(o)
			Sfx.play("stomp", 1.2)
	if not bosses:
		return
	for b in [boss, reaper_boss]:
		if b != null and is_instance_valid(b) and boss_fight_on() and b.has_method("smite") \
				and (b as Node2D).global_position.distance_to(pos) < 56.0:
			b.smite(player)


## The dinosaur's babies, the shapeshifter's swirls and its army chip at the
## boss: every PET_CHIP pet hits take one heart. They never take the last one
## (that's yours), and never while someone's talking.
const PET_CHIP := 10


func pet_hit_boss(n: int = 1) -> void:
	if boss == null or not is_instance_valid(boss) or not boss_fight_on() or cutscene:
		return
	if not boss.has_method("_take_hit") or int(boss.get("hp")) <= 1:
		return
	_pet_chip += n
	if _pet_chip < PET_CHIP:
		return
	_pet_chip = 0
	var stand_in := PetStandIn.new()  # the boss pushes this away, not the skull
	add_child(stand_in)
	stand_in.global_position = player.global_position
	boss._take_hit(stand_in)
	stand_in.queue_free()


## What a boss gets instead of the skull when a pet hits it.
class PetStandIn extends Node2D:
	var webbed := 0.0
	var confused := 0.0

	func bounce() -> void:
		pass

	func knockback(_vx: float) -> void:
		pass


## Thomas the Train (his dash and his Little Train): every enemy near
## `pos` is beaten for good. Bosses aren't (only the train hurts them).
func ram_near(pos: Vector2, r: float) -> void:
	for o in mobs():
		if _mob_close(o, pos, r):
			smite(o)
			Sfx.play("stomp", 1.3)


## Thomas's Little Train crashing into the boss: takes one heart, like a
## stomp. Only while the boss is fighting (not asleep, talking, already hurt
## or beaten), and at most once every TRAIN_GAP seconds. `pos` = the middle of
## the train. True if it hit.
const TRAIN_GAP := 1.0
const TRAIN_SKIP := ["WAIT", "HALL", "SCENE", "SLEEP", "INTRO", "HURT", "RAGE", "NEST", "CAGE", "FRIEND",
	"DROP_IN", "DEAD", "RISE", "SHIFT", "FALL", "HORIZON", "HOLE"]
var _train_hit_ms := -100000


func train_hit_boss(pos: Vector2) -> bool:
	if boss == null or not is_instance_valid(boss) or not boss_fight_on() or cutscene:
		return false
	if not boss.has_method("_take_hit") or int(boss.get("hp")) <= 0:
		return false
	var d: Vector2 = (boss as Node2D).global_position - pos
	if absf(d.x) > 44.0 or d.y < -80.0 or d.y > 24.0:
		return false
	var states: Dictionary = boss.get_script().get_script_constant_map().get("State", {})
	var state = boss.get("state")
	for name in TRAIN_SKIP:
		if states.get(name, -1) == state:
			return false
	if Time.get_ticks_msec() - _train_hit_ms < TRAIN_GAP * 1000.0:
		return false
	_train_hit_ms = Time.get_ticks_msec()
	Sfx.play("boss_hit")
	var stand_in := PetStandIn.new()  # the boss pushes this away, not the skull
	add_child(stand_in)
	stand_in.global_position = pos
	boss._take_hit(stand_in)
	stand_in.queue_free()
	return true


## Hits enemies near `pos` like a ground slam would (stolen swords, lunges).
func slam_near(pos: Vector2, r: float) -> void:
	for o in mobs():
		if o.has_method("slam_hit") and _mob_close(o, pos, r):
			o.slam_hit()


## The part of the world the camera shows right now (a little bigger).
func _view_rect() -> Rect2:
	var cam := player.camera
	var size := get_viewport_rect().size / cam.zoom
	return Rect2(cam.get_screen_center_position() - size * 0.5, size).grow(32.0)


## Chance the Dice's ZAP: beats every enemy on the screen (never bosses).
func smite_on_screen() -> int:
	var view := _view_rect()
	var n := 0
	for o in mobs():
		if view.has_point(o.global_position):
			smite(o)
			n += 1
	shake(6.0, 0.3)
	return n


## Blocks Noah the Beaver can gnaw through: ground, clouds and cracked blocks
## (not hidden magma, vanishing or invisible blocks, switch blocks or ledges).
const GNAWABLE := "#=H"

## Noah the Beaver's Beaver Chomp: gnaws away every gnawable block in `cells`
## (map cells), except the bottom row of the map (so he can't chew a hole out
## of the world). The tunnel stays for the rest of the level. Returns how
## many blocks went.
func gnaw(cells: Array) -> int:
	var n := 0
	for cell: Vector2i in cells:
		if cell.x < 0 or cell.x >= width or cell.y < 0 or cell.y >= height - 1:
			continue
		var c: String = (grid[cell.y] as String)[cell.x]
		if not c in GNAWABLE:
			continue
		if c == "H":
			var block: Node = cracked.get(cell)
			cracked.erase(cell)
			if block != null and is_instance_valid(block):
				block.smash()
		_set_cell(cell, ".")
		_puff((Vector2(cell) + Vector2(0.5, 0.5)) * T, Color("b07a3c"))
		n += 1
	if n > 0:
		_build_collision()
		_redraw_tiles()
	return n


## Goat Bleat: stuns every enemy on the screen.
func stun_on_screen(seconds: float) -> void:
	var view := _view_rect()
	for o in mobs():
		if view.has_point(o.global_position):
			stun(o, seconds)
	shake(5.0, 0.3)


func stun_near(pos: Vector2, r: float, seconds: float) -> void:
	for o in mobs():
		if _mob_close(o, pos, r):
			stun(o, seconds)


## A stunned enemy stops completely (and can't hurt you) until it wakes up.
func stun(o: Node2D, seconds: float) -> void:
	if _stunned.has(o):
		_stunned[o][0] = maxf(_stunned[o][0], seconds)
		return
	_stunned[o] = [seconds, o.process_mode]
	o.process_mode = Node.PROCESS_MODE_DISABLED
	if _stun_stars == null:
		_stun_stars = Node2D.new()
		_stun_stars.z_index = 6
		_stun_stars.draw.connect(_draw_stun_stars)
		add_child(_stun_stars)


func _update_stuns(delta: float) -> void:
	for o in _stunned.keys():
		if not is_instance_valid(o):
			_stunned.erase(o)
			continue
		_stunned[o][0] -= delta
		if _stunned[o][0] <= 0.0:
			o.process_mode = _stunned[o][1]
			_stunned.erase(o)
	if _stun_stars:
		_stun_stars.queue_redraw()


## Little stars circling over every stunned enemy.
func _draw_stun_stars() -> void:
	var t := Time.get_ticks_msec() * 0.004
	for o in _stunned:
		if not is_instance_valid(o):
			continue
		var top: Vector2 = (o as Node2D).global_position + Vector2(0, -26)
		for i in 3:
			var a := t + i * TAU / 3.0
			var p := top + Vector2(cos(a) * 12.0, sin(a) * 4.0)
			_stun_stars.draw_colored_polygon(PackedVector2Array([p + Vector2(0, -4), p + Vector2(1.2, -1.2),
				p + Vector2(4, 0), p + Vector2(1.2, 1.2), p + Vector2(0, 4), p + Vector2(-1.2, 1.2),
				p + Vector2(-4, 0), p + Vector2(-1.2, -1.2)]), Color("ffe14d"))


func _puff(pos: Vector2, color: Color) -> void:
	var fx := CPUParticles2D.new()
	fx.one_shot = true
	fx.amount = 14
	fx.lifetime = 0.6
	fx.explosiveness = 1.0
	fx.spread = 180.0
	fx.initial_velocity_min = 80.0
	fx.initial_velocity_max = 220.0
	fx.gravity = Vector2(0, 500)
	fx.scale_amount_min = 2.0
	fx.scale_amount_max = 4.0
	fx.color = color
	fx.z_index = 5
	add_child(fx)
	fx.global_position = pos
	fx.emitting = true
	get_tree().create_timer(1.0).timeout.connect(fx.queue_free)


## Master Builder: stops the level and opens it in the level editor, starting
## again where the skull is when you come back.
func open_builder() -> void:
	if race:
		hud.show_banner("No building in a race!", 1.4, 24)
		return
	if horde:
		hud.show_banner("No building in THE HORDE!", 1.4, 24)
		return
	if iron:
		hud.show_banner("No building in IRON HEART!", 1.4, 24)
		return
	if Game.mode == "daily":
		hud.show_banner("No building in the DAILY CHALLENGE!", 1.4, 24)
		return
	if Game.mode == "custom" and Game.shared_play:
		hud.show_banner("No building in shared levels!", 1.4, 24)
		return
	if Game.mode == "custom":
		Game.open_editor(Game.custom_path)
		return
	var map: Array = _map.duplicate()
	var cell := Vector2i(floori(player.global_position.x / T), floori(player.global_position.y / T))
	if cell.y >= 0 and cell.y < height and cell.x >= 0 and cell.x < width and (map[cell.y] as String)[cell.x] == ".":
		for y in height:
			map[y] = (map[y] as String).replace("P", ".")
		var row: String = map[cell.y]
		map[cell.y] = row.substr(0, cell.x) + "P" + row.substr(cell.x + 1)
	player.frozen = true
	Game.open_builder(LevelData.to_text(data, map), time, str(player._skin.get("id", "")))


# ---------------------------------------------------------------------
#  Joey's 67 Mode and Calvin's Comic Swap: the whole level gets a new look
# ---------------------------------------------------------------------
const COMIC_SHADER := """shader_type canvas_item;
uniform float hue = 0.0;
uniform float steps = 4.0;
vec3 to_hsv(vec3 c) {
	vec4 K = vec4(0.0, -1.0 / 3.0, 2.0 / 3.0, -1.0);
	vec4 p = mix(vec4(c.bg, K.wz), vec4(c.gb, K.xy), step(c.b, c.g));
	vec4 q = mix(vec4(p.xyw, c.r), vec4(c.r, p.yzx), step(p.x, c.r));
	float d = q.x - min(q.w, q.y);
	return vec3(abs(q.z + (q.w - q.y) / (6.0 * d + 1e-10)), d / (q.x + 1e-10), q.x);
}
vec3 to_rgb(vec3 c) {
	vec3 p = abs(fract(c.xxx + vec3(1.0, 2.0 / 3.0, 1.0 / 3.0)) * 6.0 - 3.0);
	return c.z * mix(vec3(1.0), clamp(p - 1.0, 0.0, 1.0), c.y);
}
void fragment() {
	vec3 h = to_hsv(COLOR.rgb);
	h.x = fract(h.x + hue);
	h.y = clamp(h.y * 1.4 + 0.15, 0.0, 1.0);
	h.z = clamp(ceil(h.z * steps) / steps, 0.0, 1.0);
	COLOR.rgb = to_rgb(h);
}
"""
var _comic_material: ShaderMaterial


## Something the restyles change: enemies, gems, hazards, platforms... (not the
## skull, the tiles (they redraw themselves) or the HUD).
func _restyle_targets() -> Array:
	var out: Array = []
	var pools: Array = [get_children()]
	if objects:
		pools.append(objects.get_children())
	for pool in pools:
		for o in pool:
			if not o is Node2D or o == player or o == objects or o.is_queued_for_deletion():
				continue
			var sc: Script = o.get_script()
			if sc == null or not sc.resource_path.begins_with("res://scripts/objects/"):
				continue
			var kind := sc.resource_path.get_file().get_basename()
			if kind == "fake_wall" or kind == "vanish_block":
				continue  # drawn with TileChunk.draw_block, which does it itself
			out.append(o)
	return out


func _restyle_new_things() -> void:
	for o in _restyle_targets():
		if _painting and not o.has_meta("painted"):
			_paint(o)
		if six_seven and not o.has_meta("sixseven"):
			_put_67_on(o)
		if comic_style > 0 and (Abilities.mob_kind(o) != "" or o == boss) and o.material != _comic_material:
			o.material = _comic_material


## Joey's 67 Mode: every block and thing in the level is a big "67".
func set_six_seven(on: bool) -> void:
	six_seven = on
	TileChunk.six_seven = on
	_redraw_tiles()
	for o in _restyle_targets():
		if on:
			_put_67_on(o)
		elif o.has_meta("sixseven"):
			var sticker = o.get_meta("sixseven")
			if is_instance_valid(sticker):
				sticker.queue_free()
			o.self_modulate = o.get_meta("sixseven_was", Color.WHITE)
			o.remove_meta("sixseven")
	_restyle_wait = 0.3


func _put_67_on(o: Node2D) -> void:
	var sticker := Sticker67.new()
	sticker.big = o == boss
	o.add_child(sticker)
	o.set_meta("sixseven", sticker)
	o.set_meta("sixseven_was", o.self_modulate)
	o.self_modulate = Color(o.self_modulate, 0.0)  # hides its own drawing, not the sticker


func _redraw_tiles() -> void:
	for c in get_children():
		if c is TileChunk:
			c.colors = colors
			c.queue_redraw()
	if fake_walls:
		fake_walls.colors = colors
		fake_walls.queue_redraw()
	if vanish_blocks:
		vanish_blocks.queue_redraw()


## Calvin the Comic's paintings from the PIXEL STUDIO (calvin_art.gd): while
## the skull wears Calvin, blocks and things are drawn as his pixel art.
func _exit_tree() -> void:
	TileChunk.paint = {}  # the level editor and the next level start plain
	TileChunk.six_seven = false


func _apply_paintings() -> void:
	if not CalvinArt.active():
		return
	var tiles := {}
	for ch in ["#", "-", "I", "=", "%"]:
		var tex := CalvinArt.texture(ch)
		if tex:
			tiles[ch] = tex
	TileChunk.paint = tiles
	_painting = not CalvinArt.painted().is_empty()
	if not _painting:
		return
	for c in get_children():
		if c is TileChunk or c == fake_walls:
			(c as CanvasItem).texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_redraw_tiles()
	for o in _restyle_targets():
		_paint(o)


func _paint(o: Node2D) -> void:
	o.set_meta("painted", true)
	var ch := str(o.get_meta("map_char", ""))
	if ch == "" and o.get_script():
		ch = CalvinArt.KIND_CHAR.get((o.get_script() as Script).resource_path.get_file().get_basename(), "")
	if ch == "" or (ch == "m" or CalvinArt.Icons.is_tile(ch)):
		return  # ground-like things are drawn by the tile slices
	var tex := CalvinArt.texture(ch)
	if tex == null:
		return
	var st := CalvinArt.Sticker.new()
	st.tex = tex
	var b := CalvinArt.Icons.bounds(ch)
	st.rect = Rect2(b.position - CalvinArt.Icons.offset(ch), b.size)
	st.run = int(o.get_meta("map_run", 1)) if CalvinArt.Icons.is_cell(ch) else 1
	o.add_child(st)
	o.self_modulate = Color(o.self_modulate, 0.0)  # hides its own drawing, not the painting


## Calvin's Comic Swap: the blocks and the sky take the look of the next world,
## and every enemy gets new comic-book colours. Returns the new look's name.
func comic_swap() -> String:
	var names: Array = Config.THEMES.keys()
	var at := names.find(data.get("theme", Config.DEFAULT_THEME))
	comic_style += 1
	var theme_name: String = names[(maxi(at, 0) + comic_style) % names.size()]
	colors = Config.get_theme_colors(theme_name)
	for n in _backdrop:
		n.queue_free()
	_build_background()
	_redraw_tiles()
	if _comic_material == null:
		var sh := Shader.new()
		sh.code = COMIC_SHADER
		_comic_material = ShaderMaterial.new()
		_comic_material.shader = sh
	_comic_material.set_shader_parameter("hue", fmod(comic_style * 0.23, 1.0))
	_comic_material.set_shader_parameter("steps", 3.0 + float(comic_style % 3))
	_restyle_new_things()
	_restyle_wait = 0.3
	return theme_name


## The "67" that stands in for something in 67 Mode.
class Sticker67 extends Node2D:
	const Abilities = preload("res://scripts/abilities.gd")
	var big := false

	func _ready() -> void:
		z_index = 1

	func _draw() -> void:
		Abilities.draw_67(self, Vector2.ZERO, 44.0 if big else 18.0, Color("ffd166"), Color("2a1a40"))
