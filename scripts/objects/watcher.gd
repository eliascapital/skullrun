extends Area2D
## A WATCHER (`"` in a level): a floating eyeball with little bat wings, one
## of William the Warp Demon's spies. It hovers in its spot and its big eye
## follows the skull. When the skull is within RANGE and nothing solid is in
## the way, the eye glows for WINDUP seconds and then fires a slow shadow orb
## straight at where the skull is. Stomp it (or slam close by) to pop it:
## stomping bounces you up and gives back your double jump, like a witch.
## Popped watchers come back when the skull respawns.
## William's Watcher Snap summons five (`summoned`): they pop in, and vanish
## for good when they're stomped or when he drops his effigy.

const Shapes = preload("res://scripts/shapes.gd")
const ShadowOrb = preload("res://scripts/objects/shadow_orb.gd")

signal defeated

const RANGE := 9.0 * 32.0
const SUMMONED_RANGE := 16.0 * 32.0
const WINDUP := 0.7
const COOLDOWN := 2.4
const SUMMONED_COOLDOWN := 3.4
const CLOSE := 2.5 * 32.0  # won't fire at a skull this close (it'd be stomping it)
const ORB_SPEED := 170.0
const RADIUS := 13.0
const EYE := Color("ffd23a")

var player: Node2D
var is_solid: Callable
var summoned := false

var _cooldown := 1.0
var _windup := 0.0
var _t := 0.0
var _dead := false
var _tween: Tween
var _pop_in := 0.0
var _look := Vector2.LEFT


func _ready() -> void:
	collision_layer = 0
	collision_mask = 2
	monitorable = false
	var shape := CollisionShape2D.new()
	var c := CircleShape2D.new()
	c.radius = RADIUS
	shape.shape = c
	add_child(shape)
	_t = fmod(position.x * 0.01, TAU)
	_cooldown = 0.8 + fmod(position.x * 0.017, 1.2)
	if summoned:
		add_to_group("boss_projectile")
		_pop_in = 0.8
		_cooldown = 1.4 + fmod(position.x * 0.021, 2.0)
		scale = Vector2.ZERO
		create_tween().tween_property(self, "scale", Vector2.ONE, 0.4).set_trans(Tween.TRANS_BACK) \
			.set_ease(Tween.EASE_OUT)


func _physics_process(delta: float) -> void:
	if _dead:
		return
	_t += delta
	queue_redraw()
	if player == null or not is_instance_valid(player):
		return
	if _pop_in > 0.0:
		_pop_in -= delta
		return
	var d := player.global_position - global_position
	var range := SUMMONED_RANGE if summoned else RANGE
	var sees: bool = d.length() < range and not player.dead and not player.get("unseen") and _clear_line(d)
	if sees:
		_look = _look.lerp(d.normalized(), minf(1.0, 8.0 * delta))
	if _windup > 0.0:
		_windup -= delta
		if _windup <= 0.0:
			if sees and d.length() > CLOSE:
				_fire(d)
			_cooldown = SUMMONED_COOLDOWN if summoned else COOLDOWN
	else:
		_cooldown -= delta
		if sees and d.length() > CLOSE and _cooldown <= 0.0:
			_windup = WINDUP
			Sfx.play("blink", 0.7)
	if not monitoring:
		return
	for body in get_overlapping_bodies():
		if body.is_in_group("player") and not body.dead:
			if body.is_slamming() or body.is_falling_onto(global_position.y - 4.0):
				body.bounce()
				defeat()
				return
			body.hurt()


## Nothing solid between the eye and the skull.
func _clear_line(d: Vector2) -> bool:
	if not is_solid.is_valid():
		return true
	var steps := int(d.length() / 16.0)
	for i in range(1, steps):
		if is_solid.call(global_position + d * (float(i) / steps)):
			return false
	return true


func _fire(d: Vector2) -> void:
	var o := ShadowOrb.new()
	o.position = position + d.normalized() * (RADIUS + 4.0)
	o.velocity = d.normalized() * ORB_SPEED
	o.radius = 9.0
	o.is_solid = is_solid
	o.life = 7.0
	if summoned:
		o.add_to_group("boss_projectile")
	get_parent().add_child(o)
	Sfx.play("spit", 0.6)


## Stomped, or caught by a nearby ground slam (or dragon fire).
func defeat() -> void:
	if _dead:
		return
	_dead = true
	defeated.emit()
	Sfx.play("stomp", 1.3)
	Sfx.play("vanish", 1.1)
	set_deferred("monitoring", false)
	_tween = create_tween()
	_tween.tween_property(self, "scale", Vector2(1.5, 0.3), 0.1)
	_tween.tween_property(self, "scale", Vector2(0.2, 1.7), 0.14)
	_tween.parallel().tween_property(self, "modulate:a", 0.0, 0.24)
	_tween.tween_callback(queue_free if summoned else hide)


## William drops his effigy: his watchers blink away.
func poof() -> void:
	if _dead:
		return
	_dead = true
	set_deferred("monitoring", false)
	_tween = create_tween()
	_tween.tween_property(self, "scale", Vector2.ZERO, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	_tween.tween_callback(queue_free)


func slam_hit() -> void:
	defeat()


func is_defeated() -> bool:
	return _dead


## Called when the skull respawns: a popped watcher floats back.
func reset() -> void:
	if not _dead or summoned:
		return
	if _tween:
		_tween.kill()
	_dead = false
	_windup = 0.0
	_cooldown = 1.0
	scale = Vector2.ONE
	modulate.a = 1.0
	show()
	set_deferred("monitoring", true)


## Light in the Shadow Realm's darkness (scripts/darkness.gd): its glowing eye.
func light() -> Vector3:
	if _dead:
		return Vector3.ZERO
	return Vector3(global_position.x, global_position.y, 34.0 + (30.0 if _windup > 0.0 else 0.0))


func _draw() -> void:
	if _pop_in > 0.0:
		for i in 8:
			var a := i * TAU / 8.0 + _t * 3.0
			var r := 10.0 + (0.8 - _pop_in) * 30.0
			draw_line(Vector2.from_angle(a) * r, Vector2.from_angle(a) * (r + 8.0), Color("9a4cff"), 2.0)
	var charge := 0.0
	if _windup > 0.0:
		charge = 1.0 - _windup / WINDUP
	draw_watcher(self, Vector2(0, sin(_t * 2.6) * 3.0), _look, _t, charge)


## Also used for the editor and the website picture. `look` = where the eye
## looks (a direction), `charge` (0 … 1) = the eye glowing before a shot.
static func draw_watcher(ci: CanvasItem, o: Vector2, look: Vector2, t: float, charge: float) -> void:
	var body := Color("231833")
	var rim := Color("6a4a9a")
	var wing := Color("1a1026")
	var flap := sin(t * 14.0)
	# bat wings
	for s in [-1.0, 1.0]:
		var root := o + Vector2(s * 10.0, -2.0)
		var tip := o + Vector2(s * 30.0, -12.0 - flap * 8.0)
		ci.draw_colored_polygon(PackedVector2Array([root + Vector2(0, -6), tip, o + Vector2(s * 26.0, 2.0 - flap * 3.0),
			o + Vector2(s * 20.0, -2.0 - flap * 2.0), o + Vector2(s * 15.0, 6.0), root + Vector2(0, 5)]), wing)
		ci.draw_line(root + Vector2(0, -4), tip, rim, 1.5)
	# two little horns
	for s in [-1.0, 1.0]:
		ci.draw_colored_polygon(PackedVector2Array([o + Vector2(s * 5.0, -11.0), o + Vector2(s * 11.0, -19.0),
			o + Vector2(s * 9.0, -9.0)]), Color("3a2a50"))
	# the eyeball
	Shapes.disc(ci, o, RADIUS + 2.0, rim)
	Shapes.disc(ci, o, RADIUS, body)
	Shapes.disc(ci, o, RADIUS - 3.0, Color("efe6ff"))
	var lk := look.normalized() if look.length() > 0.01 else Vector2.LEFT
	var iris := o + lk * 4.0
	var col := EYE.lerp(Color("c060ff"), charge)
	if charge > 0.0:
		Shapes.disc(ci, iris, 7.0 + charge * 8.0, Color(Color("c060ff"), 0.3 * charge))
	Shapes.disc(ci, iris, 6.0, col)
	Shapes.disc(ci, iris, 2.6 + charge, Color("12081c"))
	Shapes.disc(ci, iris + Vector2(-2, -2), 1.3, Color(1, 1, 1, 0.9))
	# a heavy lid
	ci.draw_arc(o, RADIUS - 2.0, PI * 1.1, PI * 1.9, 10, body, 4.0)
