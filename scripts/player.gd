extends CharacterBody2D
## The runaway skull. Handles running, jumping, double jumping, dashing,
## wall jumping, ground slams, sliding on ice, upside-down gravity, dying and
## respawning at the last checkpoint.

signal died
signal respawned
signal first_move  # the first time the player presses a movement key
## A double jump, a dash or the donut's roll: a key the skull is carrying
## falls off (see key.gd).
signal fancy_move
## The skull's abilities changed (it morphed, or Risaan ate something).
signal abilities_changed

const Skins = preload("res://scripts/skins.gd")
const Abilities = preload("res://scripts/abilities.gd")
const DragonFire = preload("res://scripts/objects/dragon_fire.gd")
const Jett = preload("res://scripts/objects/jett.gd")
const SoundWave = preload("res://scripts/objects/sound_wave.gd")
const Condiment = preload("res://scripts/objects/condiment.gd")
const PoopBomb = preload("res://scripts/objects/poop_bomb.gd")
const TrainShot = preload("res://scripts/objects/train_shot.gd")
const UfoBlast = preload("res://scripts/objects/ufo_blast.gd")
const SkullArt = preload("res://scripts/skull_art.gd")
const LookArt = preload("res://scripts/look_art.gd")
const MorphMenu = preload("res://scripts/ui/morph_menu.gd")

# --- movement tuning (1 tile = 32 pixels) -----------------------------
const RUN_SPEED := 250.0
const GROUND_ACCEL := 2200.0
const AIR_ACCEL := 1500.0
const GROUND_FRICTION := 2600.0
const GRAVITY := 1800.0
const MAX_FALL_SPEED := 900.0
const JUMP_VELOCITY := -680.0  # reaches about 4 tiles high
const DOUBLE_JUMP_VELOCITY := -600.0
const JUMP_CUT := 0.45  # letting go of jump early makes a shorter hop
const STOMP_BOUNCE := -520.0
const DASH_SPEED := 640.0
const DASH_TIME := 0.16
const COYOTE_TIME := 0.1  # you can still jump just after running off a ledge
const JUMP_BUFFER := 0.12  # pressing jump just before landing still counts
const WALL_SLIDE_SPEED := 130.0  # how fast you slide down a wall you're holding
const WALL_JUMP_VELOCITY := Vector2(300.0, -640.0)
const WALL_JUMP_LOCK := 0.16  # seconds you can't steer after a wall jump
const LONE_KICK := 0.5  # a kick off a lone wall after your double jump is just a little hop
const WALL_COYOTE := 0.1
const ICE_SPEED := 250.0  # on ice you always slide at this speed
const WIND_LIFT := -340.0  # how fast soul vents carry you upward
const SLAM_SPEED := 1100.0  # ground slam: press DOWN in mid-air
const RESPAWN_DELAY := 0.8
const RESPAWN_SAFE_TIME := 1.5  # enemies can't hurt you right after respawning
const WARP_TIME := 0.12  # shrinking into a warp portal, and again growing out of the other one
const WARP_PAN_SPEED := 1100.0  # how fast the camera glides over to the other portal (pixels/s)
const CANNON_STEER := 260.0  # how much you can steer while flying out of a cannon
const BLAST_TIME := 2.0
const ROLL_SPEED := 430.0  # the donut's wall roll (hold UP at a wall)
const ROLL_TIME := 1.6  # the longest a roll lasts (about 21 tiles)
const ROLL_POP := -380.0  # the hop onto the top of the wall at the end of a roll
const LUNGE_SPEED := 720.0  # Risaan's stolen snake lunge
const LUNGE_TIME := 0.3
const POP_VELOCITY := -980.0  # stolen gremlin pop (about 8 tiles)
const ZIP_VELOCITY := -1250.0  # stolen web zip (about 13 tiles)
const FLOAT_TIME := 3.0  # stolen ghost float
const FLOAT_FALL := 110.0
const THUMP_RADIUS := 5.0 * 32.0  # stolen troll thump: stuns enemies this close
const THUMP_STUN := 3.0
const WEB_SLOW := 0.25  # stuck in a web: you move at a quarter of your speed (75% slower)...
const WEB_JUMP := 0.7  # ...jump a bit lower, and can't dash
const CHARGE_TIME := 0.35  # William's Bass Rush: hangs in the air charging up...
const RUSH_SPEED := 1150.0  # ...then rushes straight ahead (about 15 tiles)
const RUSH_TIME := 0.42
const WAVES := 8  # William's Sound Wave: how many bursts march out in front
const JET_LIFT := 330.0  # Gigatron's jetpack: climbs at this speed...
const JET_ACCEL := 2200.0
const JET_FALL := 140.0  # ...and floats down no faster than this
const SOUL_SPEED := 1.5  # the Skullrun skin's Soul Rush: runs this many times as fast...
const SOUL_REACH := 320.0  # ...and soul gems this close (10 tiles) fly to it
const SOUL_PULL := 900.0  # how fast they fly (px/s)
const SPIN_REACH := 30.0  # the T. Rex's tail spin hits enemies this close
const CAW_RADIUS := 6.0 * 32.0  # Jett's crows stun enemies this close...
const CAW_STUN := 3.0  # ...for this long

var can_double_jump := true
var can_dash := true
var can_wall_jump := true
var can_slam := true

## 1 = normal gravity, -1 = upside down (inside a reverse-gravity zone).
var gravity_dir := 1.0
## How strong gravity is in this level (a `gravity:` header line; the moon
## levels 101-110 use about 0.6, so every jump goes higher and falls are floaty).
var gravity_scale := 1.0
## Set by the level: called with the feet position when a slam lands;
## returns true if it smashed a block (the slam then keeps going).
var on_slam: Callable

## Set by the level: returns the map character at a world position.
var tile_at: Callable
var has_moved := false

var respawn_point := Vector2.ZERO
var kill_y := 100000.0
var dead := false
var frozen := false  # true when the level is finished
var stay_dead := false  # THE HORDE: out of lives, so no respawn
## Co-op (scripts/race.gd): a dead skull turns into a bubble that waits for a
## friend to touch it, so it doesn't respawn by itself.
var wait_rescue := false
## True while the Reaper is carrying the skull (he moves it himself).
var held := false
## Extra spin and size for drawing (the Reaper's big throw).
var tumble := 0.0
var draw_scale := 1.0
## Cutscenes walk the frozen skull about: -1 = left, 1 = right, 0 = stand still.
var auto_walk := 0.0
const AUTO_WALK_SPEED := 150.0

var facing := 1.0
var _air_jumps := 0
var _dash_ready := true
var _dash_time := 0.0
var _dash_dir := 1.0
var _coyote := 0.0
var _buffer := 0.0
var _launched := false
var _was_on_floor := true
var _squash := Vector2.ONE
var _trail: Array = []
var _time := 0.0
var _skin: Dictionary = Game.current_skin()  # what the skull is wearing (scripts/skins.gd)
var _on_ice := false
var _wall_side := 0.0  # -1 = touching a wall on the left, 1 = on the right
var _wall_coyote := 0.0
var _wall_lock := 0.0
var _wall_sliding := false
var _last_wall_jump_side := 0.0  # can't kick off the same side twice in a row
var _safe_time := 0.0
var _wind_time := 0.0
var _blast_time := 0.0  # flying out of a cannon: steering is only gentle
var _flip_time := 0.0
var _slamming := false
var _warp_t := -1.0  # time since stepping into a portal (-1 = not warping)
var _warp_entry := Vector2.ZERO
var _warp_exit := Vector2.ZERO
var _warp_vel := Vector2.ZERO
var _warp_scale := 1.0
## The skin the player picked (Translutional Morph can change what the skull
## is wearing right now, `_skin`, and back).
var _base_skin: Dictionary = _skin
var _morph_menu: CanvasLayer = null  # Translutional Morph's picker while it's open
## Skin abilities (scripts/abilities.gd): the ones the skull has right now, the
## key each one sits on (id -> 0, 1 or 2), seconds until each can be used
## again, and seconds left for the ones that last a while (Skull Rain...).
var abilities: Array = []
var slots := {}
var cooldowns := {}
var active := {}
## Jett's scarecrow form: enemies don't notice the skull (they check this).
var unseen := false
## Spider webs (web_patch.gd, King Goliath's web shots): seconds left stuck in
## a web. Slow, low jumps, no dash.
var webbed := 0.0
## King Goliath's hyperbeam: seconds left with LEFT and RIGHT swapped.
var confused := 0.0
## The Whispering Willow (whispering_willow.gd): `slowed` seconds left running
## at `slow_mul` of your speed (sticky sap, poison ivy), `stuck` seconds left
## glued in sap (can't move), `hexed` seconds left with skin powers, team skin
## abilities and pets switched off (her Terror scream).
var slowed := 0.0
var slow_mul := 1.0
var stuck := 0.0
var hexed := 0.0
## A sideways pull for this frame (William's black holes set it every frame;
## it's added to the skull's own speed for the move, then cleared).
var drift := Vector2.ZERO
## Risaan: the power he got from the last enemy he ate ("" = none, see
## Abilities.STOLEN), and seconds until he spits that enemy back out.
var stolen := ""
var _mouth := 0.0
var _lunge_time := 0.0
var _float_time := 0.0
var _swing_time := 0.0
var _thump_time := 0.0
var _zip_from := Vector2.ZERO
var _zip_time := 0.0
var _rolling := false
var _roll_time := 0.0
var _roll_side := 0.0
var _roll_spin := 0.0
var _charge_time := 0.0
var _jet_on := false  # the jetpack is firing
var _rush_time := 0.0
var _rush_dir := 1.0
var _caw_time := 0.0
var _mustard := false
## Perks of the skin the player picked (Skull's: "speed", "air_dash",
## "no_slow"), kept through a morph.
var _speed := 1.0
var _jump_mul := 1.0
var _air_dash := false
var _no_slow := false
var _dash_len := 1.0  # Thomas: each dash goes this many times as far
var _dash_kill := false  # Thomas: enemies he dashes into are beaten
## Sam the Ham's lives (Three Lives): a hit takes one, and he only really
## dies when they're all gone. Full again after a respawn.
const HEARTS := 3
const HEART_GRACE := 1.3
var hearts := HEARTS
var _heart_grace := 0.0
## Where the skull last stood (Sam pops back here after a fall), and
## how long ago it last popped back (falling again straight away = the checkpoint).
var _last_ground := Vector2.ZERO
var _since_pop := 99.0
## Tim the Frog's leap: counts down from FROG_LEAP after each jump, for his
## crouch-then-stretch jump pose (just a look, the jump itself isn't delayed).
const FROG_LEAP := 0.45
var _frog_t := 0.0
var _frog_pose := 0.0
## Joey's 67 Mode is on.
var six_seven := false
## Jhon the Sniper Guy. His sniper rifle (the skin's "sniper" perk) fires by
## itself at the nearest enemy he can see, even SNIPER_PAST off the screen's
## edge, then reloads for SNIPER_RELOAD seconds. Camo Cloak ("invis") makes him
## unseen (like Jett's scarecrow) and slower.
const SNIPER_RELOAD := 5.0
const SNIPER_PAST := 3 * 32.0
const SNIPER_AIM := 0.45  # seconds he holds the rifle up after a shot
const CLOAK_SLOW := 0.6  # run speed while cloaked
var _sniper := false
var _reload := 0.0
var _aim_t := 0.0
var _aim_dir := Vector2.RIGHT
var _shot: Array = []  # the bullet's trail: [from, to, age] in world coordinates
## Noah the Beaver's Beaver Chomp gnaws GNAW_TILES blocks deep, in front of
## him (or up/down with UP/DOWN held). `_chomp` = his mouth opening (1 → 0).
const GNAW_TILES := 3
var _chomp := 0.0
## Chance the Dice's Lucky Roll ("dice"): the die tumbles over his head while
## the ability's `time` runs, then lands on `_dice_face`, shown for `_dice_show`.
## The lucky powers are timed entries in `active`: "luck_star" (can't be hurt,
## enemies you touch are beaten) and "luck_fast" (run twice as fast).
var _dice_face := 0
var _dice_show := 0.0

var camera: Camera2D
var _particles: CPUParticles2D
var _respawn_timer: Timer


func _ready() -> void:
	collision_layer = 2
	collision_mask = 1
	floor_snap_length = 6.0
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(20, 26)
	shape.shape = rect
	add_child(shape)

	camera = Camera2D.new()
	camera.process_callback = Camera2D.CAMERA2D_PROCESS_PHYSICS
	camera.position_smoothing_enabled = true
	camera.position_smoothing_speed = 5.0
	# a small "dead zone" so the camera doesn't jiggle with every hop
	camera.drag_horizontal_enabled = true
	camera.drag_left_margin = 0.06
	camera.drag_right_margin = 0.06
	camera.drag_vertical_enabled = true
	camera.drag_top_margin = 0.3
	camera.drag_bottom_margin = 0.2
	add_child(camera)

	_particles = CPUParticles2D.new()
	_particles.emitting = false
	_particles.one_shot = true
	_particles.amount = 22
	_particles.lifetime = 0.9
	_particles.explosiveness = 1.0
	_particles.direction = Vector2.UP
	_particles.spread = 80.0
	_particles.initial_velocity_min = 160.0
	_particles.initial_velocity_max = 360.0
	_particles.gravity = Vector2(0, 900)
	_particles.scale_amount_min = 3.0
	_particles.scale_amount_max = 6.0
	_particles.color = Config.COLOR_BONE
	_particles.angular_velocity_min = -360
	_particles.angular_velocity_max = 360
	add_child(_particles)

	_respawn_timer = Timer.new()
	_respawn_timer.one_shot = true
	_respawn_timer.wait_time = RESPAWN_DELAY
	_respawn_timer.timeout.connect(respawn)
	add_child(_respawn_timer)

	respawn_point = global_position
	if Game.mode == "builder" and Game.builder_form != "" and _base_skin.has("morph"):
		var form := Skins.find(Game.builder_form)  # back from Master Builder still as Aiden
		if not form.is_empty():
			_skin = form
	_speed = float(_base_skin.get("speed", 1.0)) * (1.0 + Game.pet_buff("speed"))  # a pet's tiny buff
	_jump_mul = sqrt(1.0 + Game.pet_buff("jump"))  # jump this much higher (a frog pet)
	_air_dash = _base_skin.get("air_dash", false)
	_no_slow = _base_skin.get("no_slow", false)
	_dash_len = float(_base_skin.get("dash_len", 1.0))
	_dash_kill = _base_skin.get("dash_kill", false)
	_set_abilities()


func _physics_process(delta: float) -> void:
	_time += delta
	_squash = _squash.lerp(Vector2.ONE, 12.0 * delta)
	_frog_t = maxf(_frog_t - delta, 0.0)
	_update_trail()
	queue_redraw()
	if _safe_time > 0.0:
		_safe_time -= delta
		modulate.a = 0.55 + 0.35 * cos(_time * 12.0)  # gentle pulse, not a harsh flicker
		if _safe_time <= 0.0:
			modulate.a = 1.0

	_heart_grace -= delta
	_since_pop += delta
	# Jhon's Camo Cloak: almost see-through, with a little shimmer
	self_modulate.a = 0.22 + 0.08 * sin(_time * 7.0) if active.has("invis") else 1.0
	if dead:
		return
	if held:
		velocity = Vector2.ZERO
		return
	if _warp_t >= 0.0:
		_update_warp(delta)
		return
	_update_gravity_zone(delta)
	var g := gravity_dir
	if frozen:
		if auto_walk != 0.0:
			velocity.x = auto_walk * AUTO_WALK_SPEED
			facing = signf(auto_walk)
		else:
			velocity.x = move_toward(velocity.x, 0.0, GROUND_FRICTION * delta)
		_fall(delta, g)
		move_and_slide()
		return

	slowed -= delta
	hexed -= delta
	if stuck > 0.0:
		# glued in the Whispering Willow's sap: no running, jumping or dashing
		stuck -= delta
		velocity.x = move_toward(velocity.x, 0.0, GROUND_FRICTION * delta)
		_dash_time = 0.0
		_fall(delta, g)
		move_and_slide()
		return
	var dir := Input.get_axis("move_left", "move_right")
	if confused > 0.0:
		confused -= delta
		dir = -dir
	if webbed > 0.0:
		webbed -= delta
	if not has_moved and (not is_zero_approx(dir) or Input.is_action_just_pressed("jump")
			or Input.is_action_just_pressed("dash") or Input.is_action_just_pressed("move_down")):
		has_moved = true
		first_move.emit()

	var on_floor := is_on_floor()
	_on_ice = on_floor and _tile_below() == "I"

	if on_floor:
		_coyote = 0.0 if _on_ice else COYOTE_TIME
		_air_jumps = _max_air_jumps()
		_dash_ready = true
		_launched = false
		_last_wall_jump_side = 0.0
	else:
		_coyote -= delta

	# walls you can slide down and jump off (but not icy ones)
	var side := 0.0
	if can_wall_jump and not on_floor:
		side = _touching_wall(dir)
	if side != 0.0:
		_wall_side = side
		_wall_coyote = WALL_COYOTE
	else:
		_wall_coyote -= delta

	if Input.is_action_just_pressed("jump"):
		_buffer = JUMP_BUFFER
	else:
		_buffer -= delta

	_wall_sliding = false
	_update_abilities(delta, dir, g)
	# ground slam: press DOWN in mid-air
	if can_slam and not on_floor and not _slamming and Input.is_action_just_pressed("move_down"):
		_slamming = true
		_blast_time = 0.0
		_dash_time = 0.0
		_squash = Vector2(0.7, 1.35)
		Sfx.play("dash", 0.55)

	if _charge_time > 0.0:
		# William's Bass Rush: hanging in the air, charging up
		_charge_time -= delta
		velocity = Vector2.ZERO
		if _charge_time <= 0.0:
			_rush_time = RUSH_TIME
			_squash = Vector2(1.5, 0.65)
			Sfx.play("dash", 0.7)
			Sfx.play("boom", 1.8)
	elif _rush_time > 0.0:
		# ...and rushing ahead, knocking out everything in the way
		_rush_time -= delta
		velocity = Vector2(_rush_dir * RUSH_SPEED, 0.0)
		facing = _rush_dir
		_level_call("slam_near", [global_position, 22.0])
		if _rush_time <= 0.0 or is_on_wall():
			_rush_time = 0.0
			velocity.x = _rush_dir * RUN_SPEED * _speed
	elif _rolling:
		# rolling up the wall, pressed against it
		velocity = Vector2(_roll_side * 60.0, -ROLL_SPEED * g)
		_buffer = 0.0
	elif _lunge_time > 0.0:
		# Risaan's stolen lunge: straight ahead, knocking enemies over
		_lunge_time -= delta
		velocity = Vector2(facing * LUNGE_SPEED, 0.0)
		_level_call("slam_near", [global_position, 16.0])
		if _lunge_time <= 0.0:
			velocity.x = facing * RUN_SPEED
	elif _slamming:
		velocity = Vector2(0.0, SLAM_SPEED * g)
	elif _dash_time > 0.0:
		_dash_time -= delta
		velocity = Vector2(_dash_dir * DASH_SPEED * _speed, 0.0)
		if _dash_kill:
			_level_call("ram_near", [global_position, 18.0])  # Thomas runs them over
		if _dash_time <= 0.0:
			velocity.x = _dash_dir * RUN_SPEED * _speed
	else:
		# run
		if _blast_time > 0.0:
			# shot out of a cannon: keep most of the speed, steer just a little
			_blast_time -= delta
			# hold the way you're flying to keep your speed, push back to brake hard
			var brake := CANNON_STEER
			if not is_zero_approx(dir):
				brake = 0.0 if signf(dir) == signf(velocity.x) else CANNON_STEER * 4.0
			velocity.x = move_toward(velocity.x, dir * RUN_SPEED, brake * delta)
			# (the first moment doesn't count: you were standing at the cannon)
			if _blast_time < BLAST_TIME - 0.1 and (on_floor or is_on_wall()):
				_blast_time = 0.0
		elif _wall_lock > 0.0:
			_wall_lock -= delta
		elif _on_ice:
			# Ice: no steering. Once you're sliding you keep going until you
			# leave the ice or bump into something.
			if absf(velocity.x) < 20.0:
				velocity.x = dir * ICE_SPEED * _speed
			else:
				velocity.x = signf(velocity.x) * ICE_SPEED * _speed
		else:
			var accel := GROUND_ACCEL if on_floor else AIR_ACCEL
			if is_zero_approx(dir) and on_floor:
				accel = GROUND_FRICTION
			var top := RUN_SPEED * _speed * (WEB_SLOW if webbed > 0.0 else 1.0) \
				* (CLOAK_SLOW if active.has("invis") else 1.0) * (slow_mul if slowed > 0.0 else 1.0)
			velocity.x = move_toward(velocity.x, dir * top, accel * _speed * delta)
			if webbed > 0.0 or slowed > 0.0:
				velocity.x = clampf(velocity.x, -top, top)
		# fall (slowly, if you're pressing into a wall) - or float up a soul vent
		if _wind_time > 0.0:
			_wind_time -= delta
			var lift_accel := 7000.0 if velocity.y > 0.0 else 2600.0
			velocity.y = move_toward(velocity.y, WIND_LIFT, lift_accel * delta)
		elif active.has("jet"):
			_jet(delta, g)
		else:
			_fall(delta, g)
		if side != 0.0 and signf(dir) == side and velocity.y * g > WALL_SLIDE_SPEED:
			velocity.y = WALL_SLIDE_SPEED * g
			_wall_sliding = true
		# jump (never on ice)
		if _buffer > 0.0 and not _on_ice:
			if _coyote > 0.0:
				_jump(JUMP_VELOCITY * g)
				Sfx.play("jump")
			elif can_wall_jump and _wall_coyote > 0.0 and _wall_side != _last_wall_jump_side:
				_wall_jump()
			elif _air_jumps > 0 or "jumps" in abilities:
				if not "jumps" in abilities:
					_air_jumps -= 1
				_jump(DOUBLE_JUMP_VELOCITY * g)
				Sfx.play("double_jump")
				fancy_move.emit()
				_burst(Config.COLOR_PURPLE, 8)
		if Input.is_action_just_released("jump") and velocity.y * g < 0.0 and not _launched:
			velocity.y *= JUMP_CUT
		# dash (never on ice)
		# (Skull's "air_dash": every level, again and again, even in the air)
		if (can_dash or _air_dash) and (_dash_ready or _air_dash) and not _on_ice and webbed <= 0.0 \
				and Input.is_action_just_pressed("dash"):
			_dash_ready = _air_dash
			_dash_time = DASH_TIME * _dash_len
			_blast_time = 0.0
			_wall_lock = 0.0
			_dash_dir = signf(dir) if not is_zero_approx(dir) else facing
			_squash = Vector2(1.4, 0.7)
			Sfx.play("dash")
			fancy_move.emit()

	if _on_ice and absf(velocity.x) > 1.0:
		facing = signf(velocity.x)
	elif _wall_lock > 0.0:
		facing = signf(velocity.x)
	elif not is_zero_approx(dir):
		facing = signf(dir)

	var pulled := drift.x
	drift = Vector2.ZERO
	velocity.x += pulled
	move_and_slide()
	if not is_on_wall():
		velocity.x -= pulled

	if _slamming and is_on_floor():
		_land_slam(g)
	if is_invincible():
		# Skull Rain: everything the skull touches is beaten (Chance's Lucky
		# Star too, but not bosses)
		_level_call("smite_near", [global_position, 14.0, active.has("rain")])

	if is_on_floor() and gravity_dir > 0.0 and get_floor_normal().y < -0.7:
		_last_ground = global_position
	if is_on_floor() and not _was_on_floor:
		_squash = Vector2(1.25, 0.78)
	_was_on_floor = is_on_floor()

	# look a little ahead, but only while running, and ease in slowly
	var look_ahead := facing * 40.0 if absf(velocity.x) > 60.0 else camera.position.x
	camera.position.x = lerpf(camera.position.x, look_ahead, 1.2 * delta)

	# fell out of the bottom of the level (or out of the top while upside down)
	if global_position.y > kill_y or (gravity_dir < 0.0 and global_position.y < -320.0):
		die(true)


# ---------------------------------------------------------------------
#  Skin abilities (scripts/abilities.gd): legendary powers and team skins
# ---------------------------------------------------------------------
## Works out the abilities of what the skull is wearing right now.
func _set_abilities() -> void:
	abilities = Abilities.of(_skin)
	if _base_skin.has("morph") and not "morph" in abilities:
		abilities.append("morph")  # so a morphed skull can always change back
	slots = Abilities.slots(abilities)
	if not "scarecrow" in abilities and active.has("scarecrow"):
		_end_ability("scarecrow")
	if not "invis" in abilities and active.has("invis"):
		_end_ability("invis")
	_sniper = _skin.get("sniper", false)
	if not "eat" in abilities:
		stolen = ""
		_mouth = 0.0
	abilities_changed.emit()


## Jumps the skull gets in the air before landing again: 1 (the double jump)
## on levels that have it, 2 for Pepe's "triple" (a triple jump), 0 without.
## Tim the Frog's "air_jumps" (4) work on every level.
func _max_air_jumps() -> int:
	if hexed > 0.0:
		return 1 if can_double_jump else 0  # the Willow's Terror: no skin perks
	if _skin.has("air_jumps"):
		return int(_skin["air_jumps"])
	if not can_double_jump:
		return 0
	return 2 if "triple" in abilities else 1


## 0 when an ability is ready, else how much of its wait is left (1 → 0).
func ability_wait(id: String) -> float:
	if active.has(id):
		return 1.0
	var cd: float = Abilities.info(id).get("cooldown", 0.0)
	return clampf(cooldowns.get(id, 0.0) / cd, 0.0, 1.0) if cd > 0.0 else 0.0


## Seconds until an ability is ready (while it's going: the seconds it has left).
func ability_seconds(id: String) -> float:
	if active.has(id):
		return active[id]
	return cooldowns.get(id, 0.0)


func is_invincible() -> bool:
	return active.has("rain") or active.has("luck_star")


## What the HUD shows next to a badge with no key (Sam's lives left).
func ability_hint(id: String) -> String:
	if id == "hearts":
		return "x%d" % hearts
	return str(Abilities.info(id).get("hint", ""))


func _update_abilities(delta: float, dir: float, g: float) -> void:
	for id in cooldowns.keys():
		cooldowns[id] = maxf(0.0, cooldowns[id] - delta)
	for id in active.keys():
		active[id] -= delta
		if active[id] <= 0.0:
			_end_ability(id)
	_float_time -= delta
	_caw_time -= delta
	_swing_time -= delta
	_thump_time -= delta
	_zip_time -= delta
	_chomp = maxf(0.0, _chomp - delta * 4.0)
	_dice_show -= delta
	if hexed > 0.0:
		# the Whispering Willow's Terror: every skin power and ability is off
		for id in active.keys():
			_end_ability(id)
		return
	if _mouth > 0.0:
		_mouth -= delta
		if _mouth <= 0.0:
			_spit()
	if "roll" in abilities:
		_update_roll(delta, dir, g)
	if active.has("spin"):
		_level_call("slam_near", [global_position, SPIN_REACH])  # the T. Rex's tail
	if active.has("soul"):
		_soul_pull(delta)
	for id in slots:
		if not Input.is_action_just_pressed(Abilities.ACTIONS[slots[id]]):
			continue
		if id == "invis" and active.has("invis"):
			_end_ability("invis")  # Jhon drops his cloak early
			break
		if ability_wait(id) <= 0.0:
			_use_ability(id)
			break  # (a morph changes `slots`)
	_update_sniper(delta)


func _use_ability(id: String) -> void:
	var info := Abilities.info(id)
	cooldowns[id] = info.get("cooldown", 0.0)
	if info.get("time", 0.0) > 0.0:
		active[id] = info["time"]
	match id:
		"fire":
			_throw("fire")
			Sfx.play("flame", 1.2)
		"bread":
			_throw("bread")
			Sfx.play("jump", 0.7)
		"morph":
			cooldowns.erase("morph")  # the wait starts once it really morphs
			_open_morph_menu()
		"rain":
			Sfx.play("win", 1.2)
			_burst(Color("ffd166"), 22)
			_banner("SKULL RAIN!")
		"eat":
			_eat()
		"bleat":
			active.erase("bleat")
			Sfx.play("bleat")
			_squash = Vector2(1.3, 0.8)
			_level_call("stun_on_screen", [info["time"]])
		"scarecrow":
			unseen = true
			Sfx.play("morph", 0.8)
			_burst(Color("e0be62"), 16)
			# a flock of crows bursts out and stuns everything close by
			_caw_time = 0.8
			_level_call("stun_near", [global_position, CAW_RADIUS, CAW_STUN])
			Sfx.play("squeak", 0.6)
		"build":
			_level_call("open_builder", [])
		"wave":
			_sound_waves(true)
			_squash = Vector2(1.3, 0.8)
		"rush":
			if is_on_floor():
				cooldowns["rush"] = 0.0
				_banner("Jump first!")
				return
			_charge_time = CHARGE_TIME
			_rush_dir = facing
			_slamming = false
			_dash_time = 0.0
			_blast_time = 0.0
			_squash = Vector2(0.8, 1.25)
			Sfx.play("cast", 0.8)
		"condiment":
			_toss_condiment()
		"poop":
			_throw_poop()
		"slime":
			_throw("slime")
			Sfx.play("stomp", 0.7)
		"train":
			_send_train()
		"invis":
			unseen = true
			Sfx.play("vanish", 1.2)
			_burst(Color("7a9a4a"), 14)
		"gnaw":
			_gnaw()
		"dice":
			_dice_show = 0.0
			Sfx.play("click", 1.3)
			_squash = Vector2(0.8, 1.25)
		"ufo":
			_call_ufo()
		"jet":
			Sfx.play("dash", 0.6)
			_burst(Color("ff8c2a"), 12)
		"claws":
			# click click: hidden things show up (magma_block.gd, fake_wall.gd and
			# vanish_block.gd ask `reveals_hidden()`)
			Sfx.play("click", 0.6)
			Sfx.play("lever", 1.4)
			_squash = Vector2(1.2, 0.85)
			_burst(Color("ffb23e"), 14)
			_banner("CLICK CLICK!")
		"spin":
			Sfx.play("dash", 0.8)
			_squash = Vector2(1.3, 0.8)
		"soul":
			_speed *= SOUL_SPEED
			Sfx.play("cast", 1.2)
			Sfx.play("dash", 1.3)
			_squash = Vector2(0.8, 1.25)
			_burst(Color("39b6ff"), 18)
			_banner("SOUL RUSH!")
		"sixseven":
			six_seven = true
			_level_call("set_six_seven", [true])
			Sfx.play("win", 1.4)
			_squash = Vector2(1.3, 0.8)
			_burst(Color("ffd166"), 16)
			_banner("SIX SEVEN!")
		"comic":
			var look = _level_call("comic_swap", [])
			Sfx.play("boom", 1.6)
			_squash = Vector2(0.75, 1.3)
			_burst(Color("ffe14d"), 18)
			_banner(["POW!", "BAM!", "ZAP!", "KAPOW!", "WHAM!"][randi() % 5] + "  " + str(look).to_upper())


func _end_ability(id: String) -> void:
	active.erase(id)
	cooldowns[id] = Abilities.info(id).get("cooldown", 0.0)
	if id == "sixseven":
		six_seven = false
		_level_call("set_six_seven", [false])
		Sfx.play("morph", 1.4)
	if id == "scarecrow":
		unseen = false
		_burst(Color("e0be62"), 12)
	if id == "invis":
		unseen = false
		Sfx.play("blink", 1.0)
		_burst(Color("7a9a4a"), 10)
	if id == "dice":
		_roll_dice()
	if id == "luck_fast":
		_speed /= 2.0
	if id == "soul":
		_speed /= SOUL_SPEED
		_burst(Color("39b6ff"), 10)
	if id == "luck_star":
		Sfx.play("blink", 0.8)


# ---------------------------------------------------------------------
#  Noah the Beaver's teeth and Chance the Dice's dice
# ---------------------------------------------------------------------
## Beaver Chomp: gnaws away the blocks in front of Noah (UP/DOWN: above or
## under him), GNAW_TILES deep and as wide as his body (level.gnaw()).
func _gnaw() -> void:
	_chomp = 1.0
	var up := Input.is_action_pressed("move_up") and not Input.is_action_pressed("move_down")
	var down := Input.is_action_pressed("move_down") and not up
	var p := global_position
	var cells: Array = []
	if up or down:
		var dy := (-1.0 if up else 1.0) * gravity_dir
		var row0 := floori((p.y + dy * 14.0) / 32.0)
		for cx in range(floori((p.x - 11.0) / 32.0), floori((p.x + 11.0) / 32.0) + 1):
			for k in GNAW_TILES:
				cells.append(Vector2i(cx, row0 + int(dy) * k))
	else:
		var col0 := floori((p.x + facing * 14.0) / 32.0)
		for cy in range(floori((p.y - 12.0) / 32.0), floori((p.y + 11.0) / 32.0) + 1):
			for k in GNAW_TILES:
				cells.append(Vector2i(col0 + int(facing) * k, cy))
	var n = _level_call("gnaw", [cells])
	if n != null and int(n) > 0:
		Sfx.play("crumble", 1.3)
		_squash = Vector2(1.25, 0.8)
		_banner("CHOMP!")
	else:
		Sfx.play("click", 0.8)


## Lucky Roll landed: a random face, 1-6 (Abilities.DICE_FACES).
func _roll_dice() -> void:
	var face := randi_range(1, 6)
	_dice_face = face
	_dice_show = 1.6
	var words: String = Abilities.DICE_FACES[face - 1]
	Sfx.play("win" if face == 6 else "gem", 1.0 + face * 0.08)
	_burst(Color("ffd166") if face == 6 else Color("f6f2ea"), 10 + face * 2)
	match face:
		1:
			_level_call("stun_on_screen", [Abilities.DICE_STUN])
		2:
			_level_call("smite_on_screen", [])
		3:
			_lucky_star(Abilities.DICE_STAR)
		4:
			_lucky_fast(Abilities.DICE_FAST)
		5:
			if not _boss_bonk():
				words = "SUPER JUMP!"
				launch(Abilities.DICE_HOP)
		6:
			_level_call("smite_on_screen", [])
			_boss_bonk()
			_lucky_star(Abilities.DICE_STAR)
			_lucky_fast(Abilities.DICE_FAST)
	_banner("%d  %s" % [face, words])


func _lucky_star(seconds: float) -> void:
	active["luck_star"] = maxf(active.get("luck_star", 0.0), seconds)


func _lucky_fast(seconds: float) -> void:
	if not active.has("luck_fast"):
		_speed *= 2.0
	active["luck_fast"] = maxf(active.get("luck_fast", 0.0), seconds)


## Takes a heart off a fighting boss, like a stomp (not while it's asleep,
## talking or already hurt). True if it hit.
func _boss_bonk() -> bool:
	var lv := get_parent()
	if lv == null or not lv.has_method("train_hit_boss"):
		return false
	var b = lv.get("boss")
	if b == null or not is_instance_valid(b):
		return false
	return bool(lv.train_hit_boss((b as Node2D).global_position))


## Translutional Morph: opens the picker (scripts/ui/morph_menu.gd) with the
## base skin and every skin in its "morph" list.
func _open_morph_menu() -> void:
	if is_instance_valid(_morph_menu):
		return
	var forms: Array = [_base_skin]
	for id in _base_skin.get("morph", []):
		var s := Skins.find(id)
		if not s.is_empty():
			forms.append(s)
	var menu := MorphMenu.new()
	menu.forms = forms
	for i in forms.size():
		if forms[i].get("id", "") == _skin.get("id", ""):
			menu.current = i
	# a multiplayer game can't wait: the skull just stands still meanwhile
	menu.pauses = Game.mode != "race"
	if not menu.pauses and not frozen:
		frozen = true
		menu.tree_exited.connect(func(): frozen = false)
	menu.picked.connect(_morph_into)
	_morph_menu = menu
	add_child(menu)  # a CanvasLayer: the skull's position doesn't move it


## Turns the skull into the skin `id` (its own picked skin for the base id).
func _morph_into(id: String) -> void:
	if id == _skin.get("id", ""):
		return
	var next := _base_skin if id == _base_skin.get("id", "") else Skins.find(id)
	_skin = next if not next.is_empty() else _base_skin
	_set_abilities()
	cooldowns["morph"] = Abilities.info("morph").get("cooldown", 0.0)
	Sfx.play("morph")
	_squash = Vector2(0.6, 1.4)
	_burst(Color("c77dff"), 18)
	_banner(str(_skin.get("name", "")).to_upper())


## William's sound waves: bursts out of the ground marching ahead of him
## (`hurts`), or for show only, both ways from a ground slam.
func _sound_waves(hurts: bool) -> void:
	var lv := get_parent()
	if lv == null or not lv.has_method("is_solid_at"):
		return
	var sides: Array = [facing] if hurts else [-1.0, 1.0]
	if not hurts:
		_spawn_wave(lv, global_position.x, false, 0.0)
	for side: float in sides:
		var steps := WAVES if hurts else 3
		for i in steps:
			var x := global_position.x + side * 34.0 * (i + 1)
			if lv.is_solid_at(Vector2(x, global_position.y)):
				break  # a wall stops them
			_spawn_wave(lv, x, hurts, 0.07 * (i + 1))
	if hurts:
		Sfx.play("boom", 2.0)


func _spawn_wave(lv: Node, x: float, hurts: bool, delay: float) -> void:
	var feet := global_position.y + 13.0 * gravity_dir
	var ground := NAN
	if gravity_dir > 0.0:
		var row := floori(feet / 32.0)
		for k in range(-1, 4):
			var top := float(row + k) * 32.0
			if lv.is_solid_at(Vector2(x, top + 2.0)) and not lv.is_solid_at(Vector2(x, top - 2.0)):
				ground = top
				break
	else:
		ground = feet
	if is_nan(ground):
		return
	var w := SoundWave.new()
	w.hurts = hurts
	w.level = lv
	w.delay = delay
	w.size = 1.25 if hurts else 0.8
	if gravity_dir < 0.0:
		w.scale.y = -1.0
	lv.add_child(w)
	w.global_position = Vector2(x, ground)
	w.reset_physics_interpolation()


## Cole the Burger's Condiment Toss: ketchup, then mustard, in an arc.
func _toss_condiment() -> void:
	var c := Condiment.new()
	c.velocity = Vector2(facing * 380.0 + velocity.x * 0.3, -260.0 * gravity_dir)
	c.mustard = _mustard
	_mustard = not _mustard
	c.level = get_parent()
	get_parent().add_child(c)
	c.global_position = global_position + Vector2(facing * 12.0, -6.0 * gravity_dir)
	c.reset_physics_interpolation()
	_squash = Vector2(1.2, 0.85)
	Sfx.play("jump", 0.8)


## Rosie the Golden Retriever's Exploding Poop, thrown in an arc the way Rosie faces.
func _throw_poop() -> void:
	var p := PoopBomb.new()
	p.velocity = Vector2(facing * 320.0 + velocity.x * 0.3, -230.0 * gravity_dir)
	p.g = gravity_dir
	p.level = get_parent()
	get_parent().add_child(p)
	p.global_position = global_position + Vector2(facing * 12.0, -4.0 * gravity_dir)
	p.reset_physics_interpolation()
	_squash = Vector2(1.2, 0.85)
	Sfx.play("bark", 1.0)


## Thomas's Little Train: it drops to the floor and chugs off the way he faces.
func _send_train() -> void:
	var t := TrainShot.new()
	t.dir = facing
	t.g = gravity_dir
	t.level = get_parent()
	get_parent().add_child(t)
	t.global_position = global_position + Vector2(facing * 16.0, 0.0)
	t.reset_physics_interpolation()
	_squash = Vector2(1.2, 0.85)
	Sfx.play("toot", 1.0)


## The Ultimate Alien's UFO Blast: a UFO flies in over the skull and zaps
## every enemy within UfoBlast.RADIUS (never bosses).
func _call_ufo() -> void:
	var u := UfoBlast.new()
	u.level = get_parent()
	u.player = self
	get_parent().add_child(u)
	u.global_position = global_position + Vector2(0, -UfoBlast.HOVER)
	u.reset_physics_interpolation()
	Sfx.play("cast", 1.4)
	_banner("UFO BLAST!")


## Gigatron's jetpack: holding JUMP (or UP) flies up; letting go floats down slowly.
func _jet(delta: float, g: float) -> void:
	if Input.is_action_pressed("jump") or Input.is_action_pressed("move_up"):
		velocity.y = move_toward(velocity.y, -JET_LIFT * g, JET_ACCEL * delta)
		_launched = true  # (letting go of JUMP doesn't cut the climb short)
		_jet_on = true
	else:
		_fall(delta, g)
		if velocity.y * g > JET_FALL:
			velocity.y = JET_FALL * g
		_jet_on = false


## The Skullrun skin's Soul Rush: soul gems within SOUL_REACH fly into the skull
## (gem.gd collects them when they touch it).
func _soul_pull(delta: float) -> void:
	if dead:
		return
	for gem in get_tree().get_nodes_in_group("soul_gem"):
		var g := gem as Node2D
		var to := global_position - g.global_position
		var d := to.length()
		if d > SOUL_REACH or d < 1.0:
			continue
		g.global_position += to / d * minf(d, SOUL_PULL * delta)


## True while the Velociraptor's Claw Click is showing hidden magma, fake
## walls and vanishing blocks.
func reveals_hidden() -> bool:
	return active.has("claws")


## Throws a dragon_fire.gd shot that looks like `look` the way the skull faces.
func _throw(look: String) -> void:
	var shot := DragonFire.new()
	shot.direction = facing
	shot.look = look
	if look == "bread":
		shot.boomerang = true  # Jett's bread comes back, through everything
		shot.thrower = self
	shot.level = get_parent()
	get_parent().add_child(shot)
	shot.global_position = global_position + Vector2(facing * 14.0, 2.0 * gravity_dir)
	shot.reset_physics_interpolation()
	_squash = Vector2(1.2, 0.85)


## Risaan's snack: eat the enemy in front of him (he gets its power), or if
## there's none, use the power he already has.
func _eat() -> void:
	var mob = _level_call("mob_in_reach", [global_position + Vector2(facing * 20.0, 0.0), 20.0])
	if mob != null and _mouth <= 0.0:
		var kind := Abilities.mob_kind(mob)
		_level_call("gobble", [mob])
		stolen = Abilities.MOBS[kind]["steal"]
		_mouth = Abilities.MOUTH_TIME
		_squash = Vector2(1.3, 0.8)
		Sfx.play("nom")
		_banner("YUM! " + str(Abilities.STOLEN[stolen]["name"]).to_upper())
		abilities_changed.emit()
	elif stolen != "":
		_use_stolen()
	else:
		cooldowns["eat"] = 0.3
		Sfx.play("nom", 1.4)


## Risaan can't keep an enemy in his mouth: out it comes, flying ahead.
func _spit() -> void:
	_throw("spit")
	Sfx.play("spit")


func _use_stolen() -> void:
	var s: Dictionary = Abilities.STOLEN.get(stolen, {})
	match s.get("do", ""):
		"shot":
			_throw(s["look"])
			Sfx.play("flame" if s["look"] == "fire" else "jump", 1.0)
		"sword":
			_swing_time = 0.22
			_level_call("slam_near", [global_position + Vector2(facing * 34.0, 0.0), 34.0])
			Sfx.play("dash", 1.6)
		"lunge":
			_lunge_time = LUNGE_TIME
			_dash_time = 0.0
			_slamming = false
			Sfx.play("dash", 0.9)
		"pop":
			velocity.y = POP_VELOCITY * gravity_dir
			_launched = true
			_slamming = false
			Sfx.play("squeak")
		"zip":
			_zip_from = global_position
			_zip_time = 0.4
			velocity.y = ZIP_VELOCITY * gravity_dir
			_launched = true
			_slamming = false
			Sfx.play("skitter")
		"thump":
			_thump_time = 0.4
			_level_call("stun_near", [global_position, THUMP_RADIUS, THUMP_STUN])
			_level_call("shake", [8.0, 0.3])
			Sfx.play("slam")
		"float":
			_float_time = FLOAT_TIME
			Sfx.play("vanish", 1.4)


func _update_roll(delta: float, dir: float, g: float) -> void:
	var wall := _roll_wall(dir)
	if _rolling:
		_roll_time -= delta
		_roll_spin += delta * 16.0
		if wall == 0.0:
			# over the top: hop onto the ledge
			velocity = Vector2(_roll_side * 170.0, ROLL_POP * g)
			_launched = true
			_end_roll()
		elif not Input.is_action_pressed("move_up") or _roll_time <= 0.0 or _slamming:
			_end_roll()
	elif ability_wait("roll") <= 0.0 and wall != 0.0 and Input.is_action_pressed("move_up") and not _slamming:
		_rolling = true
		_roll_side = wall
		_roll_time = ROLL_TIME
		_dash_time = 0.0
		_blast_time = 0.0
		_wall_lock = 0.0
		Sfx.play("dash", 1.4)
		fancy_move.emit()


## The wall the donut can roll up: one it's pushing against (not icy), or 0.
func _roll_wall(dir: float) -> float:
	var s := signf(dir) if not is_zero_approx(dir) else (_roll_side if _rolling else 0.0)
	if s == 0.0:
		return 0.0
	if test_move(global_transform, Vector2(s * 3.0, 0.0)) and not _icy_wall(s):
		return s
	return 0.0


func _end_roll() -> void:
	_rolling = false
	_roll_spin = 0.0
	cooldowns["roll"] = Abilities.info("roll")["cooldown"]
	_squash = Vector2(0.8, 1.2)


## Calls a level function if the skull is in a level that has it.
func _level_call(method: String, args: Array):
	var lv := get_parent()
	if lv != null and lv.has_method(method):
		return lv.callv(method, args)
	return null


func _banner(text: String) -> void:
	var lv := get_parent()
	if lv != null and lv.get("hud") != null:
		lv.hud.show_banner(text, 1.4, 24)


func _fall(delta: float, g: float) -> void:
	velocity.y += GRAVITY * gravity_scale * g * delta
	var most := MAX_FALL_SPEED if _float_time <= 0.0 else FLOAT_FALL
	if gravity_scale < 1.0:
		most *= sqrt(gravity_scale)
	if velocity.y * g > most:
		velocity.y = most * g


func _land_slam(g: float) -> void:
	var feet := global_position + Vector2(0, 13.0 * g)
	var smashed: bool = on_slam.is_valid() and on_slam.call(feet)
	if smashed:
		# broke through a cracked block: keep drilling
		velocity = Vector2(0.0, SLAM_SPEED * g)
		return
	_slamming = false
	velocity = Vector2.ZERO
	_squash = Vector2(1.45, 0.6)
	_burst(_bone(), 14)
	Sfx.play("slam", 1.3)
	if _skin.get("slam_fx", "") == "waves":
		_sound_waves(false)  # William: shockwaves out of the ground, just for show


## Reverse-gravity zones call this every frame while the skull is inside.
func in_flip_zone() -> void:
	_flip_time = 0.05


func _update_gravity_zone(delta: float) -> void:
	_flip_time -= delta
	var want := -1.0 if _flip_time > 0.0 else 1.0
	if want != gravity_dir and not dead:
		_set_gravity(want)
		Sfx.play("wall_jump", 0.6 if want < 0.0 else 0.8)
		_squash = Vector2(0.8, 1.2)


func _set_gravity(g: float) -> void:
	gravity_dir = g
	up_direction = Vector2(0, -g)
	_slamming = false


func _tile_below() -> String:
	if not tile_at.is_valid():
		return ""
	return tile_at.call(global_position + Vector2(0, 20 * gravity_dir))


## Returns -1 or 1 if a (non-icy) wall is right next to us, preferring the
## side the player is pushing towards, else 0.
func _touching_wall(dir: float) -> float:
	var sides := [signf(dir), -signf(dir)] if not is_zero_approx(dir) else [facing, -facing]
	for s in sides:
		if test_move(global_transform, Vector2(s * 3.0, 0.0)) and not _icy_wall(s):
			return s
	return 0.0


## True if any part of the wall beside us (level with our top, middle or
## feet) is ice, so walls that are only partly icy can't be grabbed either.
func _icy_wall(side: float) -> bool:
	if not tile_at.is_valid():
		return false
	for dy in [-15.0, -5.0, 5.0, 15.0]:
		if tile_at.call(global_position + Vector2(side * 18.0, dy)) == "I":
			return true
	return false


func _wall_jump() -> void:
	# Kicking back and forth up a shaft gives you your double jump and dash
	# back. A kick off a lone wall doesn't: it uses up your double jump instead,
	# and if that's already gone it's only a little hop, so one wall on its own
	# never takes you higher than a double jump would.
	var in_shaft := _last_wall_jump_side == -_wall_side
	var up := WALL_JUMP_VELOCITY.y
	if not in_shaft:
		if _air_jumps > 0:
			_air_jumps = 0
		else:
			up *= LONE_KICK
	velocity = Vector2(-_wall_side * WALL_JUMP_VELOCITY.x, up * gravity_dir)
	_last_wall_jump_side = _wall_side
	_wall_lock = WALL_JUMP_LOCK
	_wall_coyote = 0.0
	_coyote = 0.0
	_buffer = 0.0
	_launched = false
	if in_shaft:
		_air_jumps = _max_air_jumps()
		_dash_ready = true
	facing = -_wall_side
	_squash = Vector2(0.75, 1.3)
	Sfx.play("wall_jump")
	_burst(_bone(), 6)


func _jump(v: float) -> void:
	velocity.y = v * (WEB_JUMP if webbed > 0.0 else 1.0) * _jump_mul * float(_skin.get("jump", 1.0))
	_coyote = 0.0
	_buffer = 0.0
	_launched = false
	_squash = Vector2(0.75, 1.3)
	if _skin.get("look", "") == "frog":
		_frog_t = FROG_LEAP
		_squash = Vector2(1.35, 0.7)  # crouch first, the stretch comes as the squash springs back


## Called by star shards `✦`: gives back the double jump and dash in mid-air.
## Returns false (the star stays) when there's nothing to give back.
func recharge() -> bool:
	if is_on_floor() or (_air_jumps >= _max_air_jumps() and (_dash_ready or not can_dash)):
		return false
	_air_jumps = _max_air_jumps()
	_dash_ready = true
	_squash = Vector2(1.2, 0.85)
	return true


## Called by jump pads.
func launch(v: float) -> void:
	velocity.y = v
	_launched = true
	_slamming = false
	_air_jumps = _max_air_jumps()
	_dash_ready = true
	_dash_time = 0.0
	_squash = Vector2(0.7, 1.35)


## Sticks the skull in a spider web for at least `seconds` (web_patch.gd
## calls this every frame the skull is in a web).
func web(seconds: float) -> void:
	if _no_slow:
		return  # nothing slows Skull down
	if webbed <= 0.0:
		_dash_time = 0.0
		_rolling = false
	webbed = maxf(webbed, seconds)


func is_webbed() -> bool:
	return webbed > 0.0


## The Whispering Willow's sap and poison ivy: run at `mul` of your speed for
## at least `seconds` (the slowest slow wins while two overlap).
func slow(mul: float, seconds: float) -> void:
	if _no_slow and hexed <= 0.0:
		return  # nothing slows Skull down
	if slowed <= 0.0 or mul < slow_mul:
		slow_mul = mul
	slowed = maxf(slowed, seconds)


## The Whispering Willow's sap: glued to the spot for `seconds`.
func stick(seconds: float) -> void:
	if _no_slow and hexed <= 0.0:
		return
	if stuck <= 0.0:
		Sfx.play("glug", 0.6)
		_dash_time = 0.0
		_rolling = false
		_slamming = false
	stuck = maxf(stuck, seconds)


## The Whispering Willow's Terror: skin powers, abilities and pets off.
func hex(seconds: float) -> void:
	hexed = maxf(hexed, seconds)
	for id in active.keys():
		_end_ability(id)


## King Goliath's hyperbeam: LEFT and RIGHT are swapped for `seconds`.
func confuse(seconds: float) -> void:
	if confused <= 0.0:
		Sfx.play("warp", 0.6)
	confused = maxf(confused, seconds)


## Called when the skull lands on an enemy's head.
func bounce() -> void:
	if Game.mode != "custom":
		Game.add_stat("stomps")  # for ACHIEVEMENTS (saved with the next save)
	velocity.y = STOMP_BOUNCE * gravity_dir * (1.3 if Input.is_action_pressed("jump") else 1.0)
	_launched = true
	_slamming = false
	_air_jumps = _max_air_jumps()
	_dash_ready = true
	_dash_time = 0.0
	_squash = Vector2(0.8, 1.25)


## Called every frame by a soul vent the skull is inside.
func ride_wind() -> void:
	if dead or frozen:
		return
	_wind_time = 0.05
	_slamming = false
	_air_jumps = _max_air_jumps()
	_dash_ready = true
	_launched = true


## Called by cannons: fly off at `v` (much faster than you can run), with your
## double jump and dash ready for the landing.
func blast(from: Vector2, v: float, angle: float) -> void:
	global_position = from
	reset_physics_interpolation()
	velocity = Vector2.RIGHT.rotated(angle) * v
	_blast_time = BLAST_TIME
	_launched = true
	_slamming = false
	_air_jumps = _max_air_jumps()
	_dash_ready = true
	_dash_time = 0.0
	_wall_lock = 0.0
	_squash = Vector2(1.4, 0.7)
	_burst(Color("ffd166"), 12)


## Pushes the skull sideways (e.g. off the boss after a stomp).
func knockback(vx: float) -> void:
	velocity.x = vx
	_wall_lock = 0.25


func is_falling_onto(target_y: float) -> bool:
	if gravity_dir < 0.0:
		return false
	return velocity.y > -50.0 and global_position.y < target_y


## True while a ground slam is crashing down.
func is_slamming() -> bool:
	return _slamming


## True for a moment after respawning, while enemies can't hurt you.
func is_safe() -> bool:
	return _safe_time > 0.0


## Called by enemies. Ignored right after a respawn, during Skull Rain, and
## while enemies don't notice the scarecrow (bosses aren't fooled).
func hurt() -> void:
	if is_safe() or is_warping() or is_invincible() or _rush_time > 0.0:
		return
	if _dash_kill and _dash_time > 0.0:
		return  # Thomas mid-dash: he runs them over instead
	if unseen and _level_call("boss_fight_on", []):
		die()
	elif not unseen:
		die()


## `fell` = fell out of the level (Skull Rain doesn't save you from that).
func die(fell: bool = false) -> void:
	if dead or frozen or is_warping():
		return
	if is_invincible() and not fell:
		return
	if "hearts" in abilities and not fell:
		# Sam the Ham: whatever got him is beaten (bad ham!)
		var eater = _level_call("mob_in_reach", [global_position, 30.0])
		if eater != null:
			_level_call("smite", [eater])
			Sfx.play("spit", 0.8)
	if "hearts" in abilities and not stay_dead:
		if _heart_grace > 0.0 and not fell:
			return  # just lost a life: a moment to get away
		if hearts > 1:
			_lose_heart(fell)
			return
	dead = true
	_rolling = false
	_charge_time = 0.0
	_rush_time = 0.0
	_lunge_time = 0.0
	_float_time = 0.0
	webbed = 0.0
	confused = 0.0
	slowed = 0.0
	stuck = 0.0
	hexed = 0.0
	velocity = Vector2.ZERO
	_dash_time = 0.0
	_slamming = false
	_trail.clear()
	Sfx.play("death")
	_burst(_bone(), 22)
	died.emit()
	if not stay_dead and not wait_rescue:
		_respawn_timer.start()


## Sam loses one of his lives instead of dying: a hop up (or back to solid
## ground after a fall) and a moment where nothing can hurt him.
func _lose_heart(fell: bool) -> void:
	hearts -= 1
	_heart_grace = HEART_GRACE
	_safe_time = HEART_GRACE
	_slamming = false
	_dash_time = 0.0
	webbed = 0.0
	if fell:
		_pop_back()
	else:
		velocity = Vector2(-facing * 160.0, -480.0 * gravity_dir)
		_launched = true
	Sfx.play("death", 1.6)
	_burst(Color("ff5a7a"), 14)
	_banner("%d %s LEFT!" % [hearts, "LIFE" if hearts == 1 else "LIVES"])


## Back onto the last solid ground after falling out of the level (or to the
## checkpoint if that ground has gone, e.g. a crumbling platform).
func _pop_back() -> void:
	var to := _last_ground
	if _since_pop < 2.0 or to == Vector2.ZERO:
		to = respawn_point
	_since_pop = 0.0
	global_position = to
	velocity = Vector2.ZERO
	_set_gravity(1.0)
	_slamming = false
	_dash_time = 0.0
	reset_physics_interpolation()
	camera.reset_smoothing()
	_squash = Vector2(0.6, 1.4)
	_burst(_bone(), 10)
	Sfx.play("warp", 1.2)


## Co-op: a friend popped your bubble, so you're back right where they are
## (nothing in the level resets, unlike a respawn at the checkpoint).
func revive_at(pos: Vector2) -> void:
	if not dead:
		return
	global_position = pos
	reset_physics_interpolation()
	camera.reset_smoothing()
	velocity = Vector2(0, -300.0 * gravity_dir)
	dead = false
	hearts = HEARTS
	_squash = Vector2(0.6, 1.4)
	_safe_time = RESPAWN_SAFE_TIME
	_air_jumps = _max_air_jumps()
	_dash_ready = true
	_burst(Config.COLOR_GOLD, 16)


func respawn() -> void:
	hearts = HEARTS
	_heart_grace = 0.0
	global_position = respawn_point
	reset_physics_interpolation()
	velocity = Vector2.ZERO
	dead = false
	_blast_time = 0.0
	_squash = Vector2(0.6, 1.4)
	_was_on_floor = false
	_wall_lock = 0.0
	_last_wall_jump_side = 0.0
	_set_gravity(1.0)
	_flip_time = 0.0
	_warp_t = -1.0
	_warp_scale = 1.0
	held = false
	tumble = 0.0
	draw_scale = 1.0
	auto_walk = 0.0
	_rolling = false
	_roll_spin = 0.0
	_safe_time = RESPAWN_SAFE_TIME
	webbed = 0.0
	confused = 0.0
	slowed = 0.0
	stuck = 0.0
	hexed = 0.0
	camera.reset_smoothing()
	respawned.emit()


## Called by warp portals: get pulled into the portal at `entry`, then pop
## out at `exit` with the speed you went in with, while the camera glides over.
func warp_to(entry: Vector2, exit: Vector2) -> void:
	_warp_t = 0.0
	_warp_entry = entry
	_warp_exit = exit
	_warp_vel = velocity
	velocity = Vector2.ZERO
	_trail.clear()


func is_warping() -> bool:
	return _warp_t >= 0.0


func _update_warp(delta: float) -> void:
	var was := _warp_t
	_warp_t += delta
	if _warp_t < WARP_TIME:
		# sucked into the swirl, shrinking as we go
		var k := _warp_t / WARP_TIME
		global_position = global_position.lerp(_warp_entry, minf(1.0, k * 1.5))
		_warp_scale = 1.0 - k
		return
	if was < WARP_TIME:
		# through! jump to the other portal, and let the camera catch up smoothly
		var from_view := camera.get_screen_center_position()
		global_position = _warp_exit
		reset_physics_interpolation()
		camera.reset_smoothing()
		camera.force_update_scroll()
		# where the camera lands (its target kept inside the level), so we can
		# start the view where it was and glide it over from there
		var half := get_viewport_rect().size / camera.zoom * 0.5
		var target := camera.get_target_position()
		var to_view := Vector2(
			clampf(target.x, camera.limit_left + half.x, maxf(camera.limit_left + half.x, camera.limit_right - half.x)),
			clampf(target.y, camera.limit_top + half.y, maxf(camera.limit_top + half.y, camera.limit_bottom - half.y)))
		camera.offset = from_view - to_view
		var tw := create_tween()
		var pan_time := clampf(camera.offset.length() / WARP_PAN_SPEED, 0.25, 0.7)
		tw.tween_property(camera, "offset", Vector2.ZERO, pan_time) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		_warp_scale = 0.0
		_burst(Config.COLOR_PURPLE, 10)
		return
	if _warp_t < WARP_TIME * 2.0:
		_warp_scale = (_warp_t - WARP_TIME) / WARP_TIME
		return
	# out the other side, still moving the way we went in
	_warp_t = -1.0
	_warp_scale = 1.0
	velocity = _warp_vel
	_squash = Vector2(0.7, 1.3)


## The skin's bone colour (bits of bone, slam lines and wall dust use it).
func _bone() -> Color:
	return Skins.bone_color(_skin, _time)


func _burst(color: Color, amount: int) -> void:
	_particles.color = color
	_particles.amount = amount
	_particles.restart()
	_particles.emitting = true


func _update_trail() -> void:
	var gold: bool = _skin.get("trail", "") == "gold"
	if _dash_time > 0.0 or _rush_time > 0.0 or (absf(velocity.x) > RUN_SPEED * _speed * 1.05 and not dead) \
			or (gold and not dead and velocity.length() > 40.0):
		_trail.push_front(global_position)
	elif not _trail.is_empty():
		_trail.pop_back()
	while _trail.size() > (14 if gold else 6):
		_trail.pop_back()


func _draw() -> void:
	# dash after-images
	var gold: bool = _skin.get("trail", "") == "gold"
	for i in _trail.size():
		var a := 0.25 * (1.0 - float(i) / _trail.size())
		var p: Vector2 = to_local(_trail[i])
		if gold:
			# Aiden's golden trail: shrinking gold bricks with a twinkle
			var s := 14.0 * (1.0 - float(i) / _trail.size()) + 3.0
			draw_rect(Rect2(p - Vector2(s, s * 0.7) * 0.5, Vector2(s, s * 0.7)), Color(Color("ffc928"), a * 2.6))
			if (i + int(_time * 10.0)) % 4 == 0:
				draw_line(p + Vector2(-4, -8), p + Vector2(4, -8), Color(1, 1, 0.8, a * 3.0), 1.5)
				draw_line(p + Vector2(0, -12), p + Vector2(0, -4), Color(1, 1, 0.8, a * 3.0), 1.5)
		else:
			draw_circle(p + Vector2(0, -2), 12.0, Color(Config.COLOR_PURPLE, a))
	if dead:
		return
	# soft glow
	draw_circle(Vector2(0, 0), 18.0, Color(Config.COLOR_ACCENT, 0.08))
	# squash & stretch around the feet, lean into the run
	var g := gravity_dir
	if _slamming:
		for i in 4:
			var x := -9.0 + i * 6.0
			draw_line(Vector2(x, -18.0 * g), Vector2(x, -40.0 * g), Color(_bone(), 0.35), 2.0)
	var lean := clampf(velocity.x / (RUN_SPEED * _speed), -1.0, 1.0) * 0.12 * g + (1.0 - _warp_scale) * TAU + tumble \
		- _roll_side * _roll_spin
	if active.has("spin"):
		lean += (1.0 - active["spin"] / Abilities.info("spin")["time"]) * TAU * 2.0 * facing
	var bob := 0.0
	if is_on_floor() and absf(velocity.x) > 20.0:
		bob = absf(sin(_time * 16.0)) * -2.5
	var body_offset := Vector2(0, (13.0 * (1.0 - _squash.y) + bob) * g)
	var body_scale := Vector2(_squash.x, _squash.y * g) * _warp_scale * draw_scale
	draw_set_transform(body_offset, lean, body_scale)
	var eye := Color(0, 0, 0, 0)  # the skin's own eyes
	if not _dash_ready and can_dash and not _air_dash:
		# purple eyes = dash used up (grey if the skin's eyes are purple already)
		var own: Color = _skin.get("eye", Config.COLOR_ACCENT)
		var purple_eyes := absf(own.h - Config.COLOR_PURPLE.h) < 0.08 and own.s > 0.3
		eye = Color("5c566e") if purple_eyes or _skin.get("fx", "") == "rainbow" else Config.COLOR_PURPLE
	if _wall_sliding:
		draw_set_transform(Vector2(0, 0))
		for i in 3:
			var y := fmod(_time * 90.0 + i * 9.0, 26.0) - 13.0
			draw_circle(Vector2(_wall_side * 11.0, y), 1.5, Color(_bone(), 0.5))
		draw_set_transform(body_offset, lean, body_scale)
	if active.has("scarecrow"):
		# Jett the Scarecrow, small enough to fit the skull's body
		draw_set_transform(body_offset + Vector2(0, -5.0 * g), lean, body_scale * 0.36)
		Jett.draw_jett(self, facing, _time, 0.0, false, 0, true)
	elif _skin.get("look", "") == "sniper":
		LookArt.draw_sniper(self, Vector2(0, 0.5), 12.5, Skins.bone_color(_skin, _time),
			eye if eye.a > 0.0 else Skins.eye_color(_skin, _time), facing, not _rifle_out())
	elif _skin.get("look", "") == "frog":
		LookArt.draw_frog(self, Vector2(0, 0.5), 12.5, Skins.bone_color(_skin, _time),
			eye if eye.a > 0.0 else Skins.eye_color(_skin, _time), _time, facing, _frog_leg_pose())
	elif _skin.get("look", "") == "beaver":
		LookArt.draw_beaver(self, Vector2(0, 0.5), 12.5, Skins.bone_color(_skin, _time),
			eye if eye.a > 0.0 else Skins.eye_color(_skin, _time), _time, facing, sin(_chomp * PI))
	else:
		Skins.draw_skin(self, Vector2(0, 0.5), 12.5, _skin, _time, facing, eye)
		if _mouth > 0.0:
			# Risaan's cheeks, stuffed with an enemy
			for side in [-1.0, 1.0]:
				draw_circle(Vector2(side * 10.0 + facing * 2.0, 6.0), 5.5, _bone().darkened(0.08))
	draw_set_transform(Vector2.ZERO)
	_draw_ability_fx()
	_draw_sniper_fx()
	if webbed > 0.0:
		draw_web_wrap(self, Vector2.ZERO, _time, minf(webbed / 0.4, 1.0))
	if stuck > 0.0 or (slowed > 0.0 and slow_mul <= 0.5):
		# blobs of the Willow's red sap stuck on the skull
		var sap := Color(Color("c8281e"), 0.85 if stuck > 0.0 else 0.5)
		for k in 5:
			var a := k * 1.3 + 0.4
			draw_circle(Vector2(cos(a) * 11.0, 6.0 + sin(a) * 6.0), 4.0 + (k % 2) * 2.0, sap)
		if stuck > 0.0:
			draw_rect(Rect2(-12, 8, 24, 6), sap)
	if hexed > 0.0:
		# a little red grin floating over the skull: powers are off
		var ha := 0.55 + 0.25 * sin(_time * 5.0)
		var grin := Color(Color("ff2a1e"), ha)
		draw_polyline(PackedVector2Array([Vector2(-8, -30), Vector2(-4, -26), Vector2(0, -28), Vector2(4, -26),
			Vector2(8, -30)]), grin, 2.0)
	if confused > 0.0:
		# a red swirl and swapped arrows over the skull
		var a := 1.0 if confused > 1.0 else 0.5 + 0.5 * sin(_time * 20.0)
		var red := Color(Color("ff3b4a"), 0.85 * a)
		draw_arc(Vector2(0, -26), 7.0, _time * 6.0, _time * 6.0 + 4.5, 12, red, 2.5, true)
		draw_arc(Vector2(0, -26), 3.0, _time * 6.0 + PI, _time * 6.0 + PI + 4.0, 8, red, 2.0, true)
		for s in [-1.0, 1.0]:
			var tip := Vector2(s * 20.0, -26.0)
			draw_colored_polygon(PackedVector2Array([tip, tip + Vector2(-s * 6.0, -4.0), tip + Vector2(-s * 6.0, 4.0)]), red)


## Tim the Frog's legs: -1 crouched, 0 sitting, 1 stretched out behind him.
## A jump starts crouched, then kicks out straight; falling, they tuck back in.
func _frog_leg_pose() -> float:
	var want := 0.0
	if _frog_t > 0.0:
		var k := 1.0 - _frog_t / FROG_LEAP
		want = -1.0 if k < 0.15 else 1.0
	elif not is_on_floor():
		want = 1.0 if velocity.y * gravity_dir < 0.0 else 0.35
	_frog_pose = move_toward(_frog_pose, want, 0.34)
	return _frog_pose


## White silk strands wrapped round the skull (`a` fades them in and out).
static func draw_web_wrap(ci: CanvasItem, c: Vector2, t: float, a: float) -> void:
	var silk := Color(0.95, 0.95, 1.0, 0.75 * a)
	for i in 5:
		var ang := i * 0.63 + sin(t * 2.0 + i) * 0.08
		var d := Vector2(cos(ang), sin(ang)) * 17.0
		ci.draw_line(c - d, c + d, silk, 1.3)
	ci.draw_arc(c, 11.0, 0.0, TAU, 14, Color(silk, 0.5 * a), 1.0)
	ci.draw_arc(c, 16.0, 0.0, TAU, 18, Color(silk, 0.4 * a), 1.0)


## Skull Rain, sword swings, thumps and web lines (drawn around the skull).
func _draw_ability_fx() -> void:
	var g0 := gravity_dir
	if active.has("dice"):
		# Chance's die tumbling over his head, its face flickering
		var k: float = 1.0 - active["dice"] / Abilities.info("dice")["time"]
		var hop := -36.0 - sin(k * PI) * 18.0
		Abilities.draw_die(self, Vector2(0, hop * g0), 9.0, int(_time * 16.0) % 6 + 1, Color("f6f2ea"),
			Color("e63946"), k * TAU * 2.0)
	elif _dice_show > 0.0:
		# then it lands on a face and fades away
		var a := clampf(_dice_show / 0.4, 0.0, 1.0)
		var pop := 1.0 + maxf(0.0, _dice_show - 1.3) * 1.5
		Abilities.draw_die(self, Vector2(0, -40.0 * g0), 10.0 * pop, _dice_face,
			Color(Color("ffd166") if _dice_face == 6 else Color("f6f2ea"), a), Color(Color("e63946"), a), 0.0)
	if active.has("jet"):
		# Gigatron's jetpack: two jets on the back, firing while you climb
		var g := gravity_dir
		var left: float = active["jet"]
		var blink := 1.0 if left > 0.8 else 0.5 + 0.5 * sin(_time * 24.0)
		for x in [-14.0, 14.0]:
			draw_rect(Rect2(Vector2(x - 2.5, -1.0 * g - (0.0 if g > 0.0 else 10.0)), Vector2(5, 10)), Color("8a92a2"))
			var flame := (14.0 if _jet_on else 6.0) + 3.0 * sin(_time * 40.0 + x)
			var base := Vector2(x, 9.0 * g)
			draw_colored_polygon(PackedVector2Array([base + Vector2(-3, 0), base + Vector2(3, 0),
				base + Vector2(0, flame * g)]), Color(Color("ff8c2a"), blink))
			draw_colored_polygon(PackedVector2Array([base + Vector2(-1.5, 0), base + Vector2(1.5, 0),
				base + Vector2(0, flame * 0.55 * g)]), Color(Color("ffe14d"), blink))
	if active.has("spin"):
		# the T. Rex's tail whooshing round
		var k: float = 1.0 - active["spin"] / Abilities.info("spin")["time"]
		var a0: float = k * TAU * 2.5
		draw_arc(Vector2.ZERO, SPIN_REACH, a0, a0 + 2.6, 16, Color(Color("5aa850"), 0.85), 6.0, true)
		draw_arc(Vector2.ZERO, SPIN_REACH + 5.0, a0 + 0.4, a0 + 2.2, 12, Color(1, 1, 1, 0.35), 2.0, true)
	if active.has("soul"):
		# Soul Rush: blue soul fire licking up round the skull
		var left: float = active["soul"]
		var a := 1.0 if left > 1.0 else 0.5 + 0.5 * sin(_time * 24.0)
		var g := gravity_dir
		for i in 5:
			var x := -14.0 + i * 7.0
			var h := 28.0 + 7.0 * sin(_time * 18.0 + i * 1.7) - absf(x) * 0.5
			draw_colored_polygon(PackedVector2Array([Vector2(x - 5.0, 8.0 * g), Vector2(x + 5.0, 8.0 * g),
				Vector2(x - facing * 5.0, (8.0 - h) * g)]), Color(Color("39b6ff"), 0.55 * a))
		draw_arc(Vector2.ZERO, 22.0, 0.0, TAU, 24, Color(Color("5ef2ff"), 0.35 * a), 2.0, true)
	if active.has("claws"):
		# a faint orange glow while hidden things are showing
		draw_arc(Vector2.ZERO, 22.0, 0.0, TAU, 24, Color(Color("ffb23e"), 0.25 + 0.15 * sin(_time * 5.0)), 2.0, true)
	if is_invincible():
		var left: float = active.get("rain", active.get("luck_star", 0.0))
		var a := 1.0 if left > 3.0 else 0.5 + 0.5 * sin(_time * 20.0)  # blinks as it runs out
		draw_circle(Vector2.ZERO, 20.0 + 2.0 * sin(_time * 8.0), Color(Color("ffd166"), 0.25 * a))
		draw_arc(Vector2.ZERO, 21.0, 0.0, TAU, 24, Color(Color("ffd166"), 0.7 * a), 2.0, true)
		# little skulls raining down all round
		for i in 14:
			var sx := fmod(i * 137.0, 900.0) - 450.0
			var sy := fmod(_time * (180.0 + (i % 4) * 40.0) + i * 97.0, 640.0) - 340.0
			if active.has("rain"):
				SkullArt.draw_skull(self, Vector2(sx, sy), 5.0, Color(Config.COLOR_BONE, 0.75 * a),
					Color(Color("ffd166"), a), 0.0)
			else:
				# Chance's Lucky Star rains little dice instead
				Abilities.draw_die(self, Vector2(sx, sy), 4.5, i % 6 + 1, Color(Color("f6f2ea"), 0.75 * a),
					Color(Color("e63946"), a), _time * 3.0 + i)
	if _swing_time > 0.0:
		var k := 1.0 - _swing_time / 0.22
		var from := -PI * 0.5 if facing > 0.0 else -PI * 0.5
		draw_arc(Vector2.ZERO, 34.0, from - facing * 0.3, from + facing * (0.3 + k * 2.2), 16,
			Color(Color("ff8c2a"), 1.0 - k * 0.5), 6.0, true)
	if _thump_time > 0.0:
		var k := 1.0 - _thump_time / 0.4
		draw_arc(Vector2(0, 12), THUMP_RADIUS * k, PI, TAU, 32, Color(Config.COLOR_BONE, 1.0 - k), 4.0, true)
	if _zip_time > 0.0:
		draw_line(Vector2.ZERO, to_local(_zip_from), Color(1, 1, 1, _zip_time / 0.4 * 0.8), 2.0)
	if _float_time > 0.0:
		draw_circle(Vector2.ZERO, 18.0, Color(Color("dce9ff"), 0.18))
	if _charge_time > 0.0:
		# William charging up: rings closing in
		var k := 1.0 - _charge_time / CHARGE_TIME
		for i in 2:
			var rr := 30.0 * (1.0 - fmod(k * 2.0 + i * 0.5, 1.0)) + 8.0
			draw_arc(Vector2.ZERO, rr, 0.0, TAU, 20, Color(Color("39e6ff") if i == 0 else Color("ff4fd8"), 0.8), 2.5, true)
	if _rush_time > 0.0:
		for i in 4:
			var y := -10.0 + i * 7.0
			draw_line(Vector2(-_rush_dir * 14.0, y), Vector2(-_rush_dir * (40.0 + i * 8.0), y),
				Color(Color("39e6ff") if i % 2 == 0 else Color("ff4fd8"), 0.7), 2.5)
	if _caw_time > 0.0:
		# Jett's crows flapping off in every direction
		var k := 1.0 - _caw_time / 0.8
		for i in 7:
			var a := TAU * i / 7.0 + 0.3
			var p := Vector2(cos(a), sin(a) * 0.6 - 0.4) * (14.0 + k * CAW_RADIUS * 0.8)
			var flap := sin(_time * 30.0 + i) * 4.0
			var col := Color(0.08, 0.06, 0.1, 1.0 - k * 0.7)
			draw_line(p, p + Vector2(-7, -3 + flap), col, 2.5)
			draw_line(p, p + Vector2(7, -3 + flap), col, 2.5)


# ---------------------------------------------------------------------
#  Jhon's sniper
# ---------------------------------------------------------------------
## Fires at the nearest enemy in sight (on the screen or up to SNIPER_PAST
## past its edge) whenever the rifle is loaded, then reloads.
func _update_sniper(delta: float) -> void:
	_aim_t -= delta
	if not _shot.is_empty():
		_shot[2] += delta
		if _shot[2] > 0.3:
			_shot = []
	if not _sniper or not has_moved:
		return  # (not before the player starts: the level's banner is still up)
	if _reload > 0.0:
		var was := _reload
		_reload = maxf(0.0, _reload - delta)
		# the reload's sounds: bolt back, four rounds in, bolt forward
		for at: float in [4.5, 3.6, 3.0, 2.4, 1.8, 0.5]:
			if was > at and _reload <= at:
				Sfx.play("lever" if at == 0.5 else "click", 0.8 if at == 4.5 else 1.3)
		return
	var lv := get_parent()
	if lv == null or not lv.has_method("mobs") or camera == null:
		return
	var view := _view_rect().grow(SNIPER_PAST)
	var from := global_position + Vector2(0, 2)
	var seen: Array = []
	for o in lv.mobs():
		if view.has_point((o as Node2D).global_position):
			seen.append(o)
	seen.sort_custom(func(a, b): return from.distance_squared_to(a.global_position) < from.distance_squared_to(b.global_position))
	for o in seen:
		var to: Vector2 = (o as Node2D).global_position
		if _clear_shot(lv, from, to):
			_aim_dir = (to - from).normalized()
			_shot = [from + _aim_dir * 36.0, to, 0.0]
			lv.smite(o)
			_reload = SNIPER_RELOAD
			_aim_t = SNIPER_AIM
			Sfx.play("snipe")
			return


## What the camera shows right now, in world coordinates.
func _view_rect() -> Rect2:
	var size := get_viewport_rect().size / camera.zoom
	return Rect2(camera.get_screen_center_position() - size * 0.5, size)


## Nothing solid between the rifle and the enemy (the last bit is skipped: an
## enemy's middle can sit low, near the ground it stands on).
func _clear_shot(lv: Node, from: Vector2, to: Vector2) -> bool:
	var dist := from.distance_to(to) - 14.0
	var step := 12.0
	var k := step
	while k < dist:
		if lv.is_solid_at(from.move_toward(to, k)):
			return false
		k += step
	return true


## The rifle is in his hands (aiming or reloading), not on his back.
func _rifle_out() -> bool:
	return _sniper and (_aim_t > 0.0 or _reload > 0.0)


func _draw_sniper_fx() -> void:
	if not _shot.is_empty():
		var a: float = 1.0 - _shot[2] / 0.3
		var p0 := to_local(_shot[0])
		var p1 := to_local(_shot[1])
		draw_line(p0, p1, Color(1.0, 0.9, 0.5, 0.35 * a), 4.0)
		draw_line(p0, p1, Color(1, 1, 1, 0.9 * a), 1.5)
		draw_circle(p1, 10.0 * a + 2.0, Color(1.0, 0.85, 0.4, 0.6 * a))
	if not _rifle_out() or dead:
		return
	var dir := _aim_dir
	var bolt := 0.0
	var kick := 0.0
	if _aim_t > 0.0:
		kick = maxf(0.0, _aim_t - (SNIPER_AIM - 0.12)) / 0.12  # recoil right after the shot
	else:
		# reloading: rifle held low in front, working the bolt
		dir = Vector2(facing, -0.25).normalized()
		var t := SNIPER_RELOAD - _reload
		if t < 0.5:
			bolt = t / 0.5
		elif _reload > 0.5:
			bolt = 1.0
		else:
			bolt = _reload / 0.5
	var left := dir.x < 0.0
	var grip := Vector2(signf(dir.x + 0.001) * 5.0, 5.0) - dir * kick * 5.0
	var a := 1.0  # (self_modulate already fades him while cloaked)
	LookArt.draw_rifle(self, Transform2D(dir.angle(), Vector2(1.0, -1.0 if left else 1.0), 0.0, grip), bolt, a)
	if _aim_t > 0.0 and _aim_t > SNIPER_AIM - 0.08:
		var m := grip + dir * 38.0
		draw_circle(m, 6.0, Color(1.0, 0.8, 0.3, 0.9))
		draw_circle(m, 3.0, Color(1, 1, 0.9))
	if _reload > 0.0 and _aim_t <= 0.0:
		var t := SNIPER_RELOAD - _reload
		if t > 0.9 and _reload > 1.4:
			# a round dropping into the rifle
			var k := fmod(t - 0.9, 0.6) / 0.6
			var at := grip + dir * 8.0 + Vector2(0, -16.0 * (1.0 - k) - 4.0)
			draw_rect(Rect2(at - Vector2(1.5, 3.5), Vector2(3, 7)), Color(Color("e0b040"), a))
			draw_rect(Rect2(at - Vector2(1.5, 3.5), Vector2(3, 2)), Color(Color("b06a30"), a))
		# how long until it's loaded again
		var c := Vector2(0, -30.0 * gravity_dir)
		draw_arc(c, 6.0, 0.0, TAU, 16, Color(0, 0, 0, 0.45 * a), 3.5, true)
		draw_arc(c, 6.0, -PI * 0.5, -PI * 0.5 + TAU * (t / SNIPER_RELOAD), 16, Color(Config.COLOR_GOLD, a), 2.5, true)
