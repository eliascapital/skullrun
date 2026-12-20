extends Node2D
## The Whispering Willow's things that fly about (whispering_willow.gd):
##   "sap"   - one blob of her long fat SAP SPIT stream, flying in an arc. Kills
##             on touch; where it lands it leaves sticky residue (`on_land`).
##   "spin"  - a red tornado of leaves (LEAF SPIN) rolling along the floor. It
##             explodes into a burst of leaves when it hits a wall or the skull.
##   "leaf"  - one leaf from that burst. Pops on walls.
##   "ivy"   - a razor-sharp POISON IVY leaf: a direct hit kills, and while it
##             flies (and a moment after it sticks in a wall) a skull within
##             IVY_REACH runs at IVY_SLOW of its speed.
##   "spore" - a WHISPERING SPORE: drifts after the skull, and after `fuse`
##             seconds (or when it touches the skull) bursts into a red plume of
##             smoke that swaps LEFT and RIGHT. Jumping on it pops it for good.
## Everything is in group `boss_projectile` (cleared when she's hit or the
## skull respawns).

const Shapes = preload("res://scripts/shapes.gd")

const T := 32.0
const GRAVITY := 1100.0
const IVY_REACH := 5 * T
const IVY_SLOW := 0.3  # 70% slower
const SMOKE_R := 76.0
const SMOKE_TIME := 2.2
const CONFUSE_TIME := 5.0
const RED := Color("c8281e")
const ORANGE := Color("e0662a")

var kind := "sap"
var velocity := Vector2.ZERO
var player: Node2D
var is_solid: Callable
var on_land: Callable  # "sap": called with the landing spot
var fuse := 5.0  # "spore": seconds before it bursts
var life := 6.0

var _t := 0.0
var _gone := -1.0  # >= 0: popping (spores: smoke)
var _stuck := -1.0  # "ivy": seconds since it stuck in a wall
var _spin := 0.0
var _smoke := false
var _hit := false


func _ready() -> void:
	add_to_group("boss_projectile")
	z_index = 3


func _radius() -> float:
	match kind:
		"sap": return 9.0
		"spin": return 18.0
		"leaf": return 5.0
		"ivy": return 7.0
		"spore": return 9.0
	return 8.0


func _solid(at: Vector2) -> bool:
	return is_solid.is_valid() and is_solid.call(at)


func _physics_process(delta: float) -> void:
	_t += delta
	_spin += delta * 10.0
	queue_redraw()
	var p := player
	if _gone >= 0.0:
		_gone += delta
		if _smoke:
			_smoke_touch(p)
		if _gone > (SMOKE_TIME if _smoke else 0.25):
			queue_free()
		return
	if _t > life and kind != "spore":
		_pop()
		return
	match kind:
		"sap":
			velocity.y += GRAVITY * delta
			var nxt := position + velocity * delta
			if _solid(nxt + Vector2(0, 6)) or _solid(nxt + Vector2(signf(velocity.x) * 6.0, 0)):
				if on_land.is_valid():
					on_land.call(nxt)
				_pop()
				return
			position = nxt
		"spin":
			position.x += velocity.x * delta
			if _solid(position + Vector2(signf(velocity.x) * 20.0, -14)):
				_burst()
				return
		"leaf":
			velocity.y += 300.0 * delta
			position += velocity * delta
			if _solid(position):
				_pop()
				return
		"ivy":
			if _stuck >= 0.0:
				_stuck += delta
				if _stuck > 1.0:
					_pop()
					return
			else:
				var nxt := position + velocity * delta
				if _solid(nxt):
					_stuck = 0.0
					Sfx.play("thwip", 1.6)
				else:
					position = nxt
			if p and not p.dead and position.distance_to(p.global_position) < IVY_REACH and p.has_method("slow"):
				p.slow(IVY_SLOW, 0.15)
		"spore":
			if _t > fuse:
				_puff_smoke()
				return
			# drift after the skull, slowing down to a hover
			if p and not p.dead:
				var want: Vector2 = (p.global_position + Vector2(0, -10) - position).normalized() * 70.0
				velocity = velocity.lerp(want, 1.0 - exp(-delta * 1.4))
			position += velocity * delta + Vector2(0, sin(_t * 4.0 + position.x) * 10.0 * delta)
			if _solid(position):
				position -= velocity * delta
				velocity *= -0.4
	if p == null or p.dead or (_stuck >= 0.0):
		return
	var d: Vector2 = p.global_position - position
	var r := _radius() + 11.0
	if kind == "spin":
		if absf(d.x) < 22.0 and d.y > -46.0 and d.y < 10.0:
			p.hurt()
			_burst()
		return
	if kind == "spore":
		if d.length() < r + 2.0:
			if d.y < -4.0 and p.is_falling_onto(position.y):
				# jumped on: popped for good
				p.bounce()
				Sfx.play("stomp", 1.5)
				_pop()
			else:
				_puff_smoke()
		return
	if d.length() < r:
		p.hurt()
		_pop()


func _pop() -> void:
	if _gone >= 0.0:
		return
	_gone = 0.0
	if kind == "sap":
		Sfx.play("splat", 1.3)


## LEAF SPIN: bursts into leaves flying out all round.
func _burst() -> void:
	if _gone >= 0.0:
		return
	Sfx.play("crumble", 1.4)
	for i in 8:
		var a := PI + i * PI / 7.0
		var lf = get_script().new()
		lf.kind = "leaf"
		lf.player = player
		lf.is_solid = is_solid
		lf.life = 1.2
		lf.position = position + Vector2(0, -20)
		lf.velocity = Vector2.from_angle(a) * 260.0
		get_parent().add_child(lf)
	_pop()


func _puff_smoke() -> void:
	if _gone >= 0.0:
		return
	_smoke = true
	_gone = 0.0
	Sfx.play("fizz", 0.6)


func _smoke_touch(p: Node2D) -> void:
	if p == null or p.dead or _hit:
		return
	if p.global_position.distance_to(position) < SMOKE_R * clampf(_gone / 0.3, 0.3, 1.0):
		_hit = true
		p.confuse(CONFUSE_TIME)


## Popped when the Willow is hit or the skull respawns.
func poof() -> void:
	queue_free()


## A little red glow in the Shadow Realm's dark.
func light() -> Vector3:
	match kind:
		"sap": return Vector3(global_position.x, global_position.y, 30.0)
		"spin": return Vector3(global_position.x, global_position.y - 20.0, 70.0)
		"spore": return Vector3(global_position.x, global_position.y, 110.0 if _smoke else 40.0)
		"ivy": return Vector3(global_position.x, global_position.y, 44.0)
	return Vector3.ZERO


func _draw() -> void:
	if _gone >= 0.0:
		if _smoke:
			# a red plume of smoke
			var k := clampf(_gone / 0.3, 0.0, 1.0)
			var fade := clampf((SMOKE_TIME - _gone) / 0.8, 0.0, 1.0)
			for i in 7:
				var a := i * TAU / 7.0 + _gone * 0.8
				var c := Vector2.from_angle(a) * SMOKE_R * 0.5 * k + Vector2(0, -_gone * 10.0)
				Shapes.disc(self, c, SMOKE_R * 0.45 * k, Color(Color("d02a3a"), 0.18 * fade))
			Shapes.disc(self, Vector2(0, -_gone * 10.0), SMOKE_R * 0.5 * k, Color(Color("ff4a5a"), 0.14 * fade))
			# swapped arrows in the smoke
			var red := Color(Color("ffd0d0"), 0.7 * fade)
			for s in [-1.0, 1.0]:
				var tip := Vector2(s * 16.0, -_gone * 10.0)
				draw_colored_polygon(PackedVector2Array([tip, tip + Vector2(-s * 8.0, -5.0), tip + Vector2(-s * 8.0, 5.0)]), red)
			return
		var k2 := _gone / 0.25
		for i in 6:
			var a := i * TAU / 6.0
			draw_rect(Rect2(Vector2.from_angle(a) * 16.0 * k2 - Vector2(2, 2), Vector2(4, 4)),
				Color(RED if kind != "leaf" else ORANGE, 1.0 - k2))
		return
	match kind:
		"sap":
			var d := velocity.normalized() if velocity.length() > 1.0 else Vector2.DOWN
			draw_colored_polygon(PackedVector2Array([-d * 16.0 + d.orthogonal() * 4.0, d * 8.0 + d.orthogonal() * 9.0,
				d * 12.0, d * 8.0 - d.orthogonal() * 9.0, -d * 16.0 - d.orthogonal() * 4.0]), Color("9a1410"))
			Shapes.disc(self, d * 3.0, 8.0, RED)
			Shapes.disc(self, d * 5.0 + Vector2(-2, -3), 2.5, Color("ff8a6a"))
		"spin":
			draw_tornado(self, Vector2.ZERO, _spin)
		"leaf":
			draw_leaf(self, Vector2.ZERO, _spin, 7.0, ORANGE)
		"ivy":
			var ang := velocity.angle()
			draw_leaf(self, Vector2.ZERO, ang, 13.0, Color("b0182a"), true)
			if _stuck < 0.0:
				draw_line(-velocity.normalized() * 30.0, -velocity.normalized() * 14.0, Color(Color("ff6a6a"), 0.4), 2.0)
		"spore":
			var pulse := 0.5 + 0.5 * sin(_t * (6.0 + _t * 3.0))
			Shapes.disc(self, Vector2.ZERO, 11.0, Color(Color("ff3040"), 0.18 + 0.2 * pulse))
			Shapes.disc(self, Vector2.ZERO, 8.0, Color("7a1420"))
			Shapes.disc(self, Vector2.ZERO, 5.5, Color("d0303e"))
			for i in 5:
				var a := i * TAU / 5.0 + _t
				draw_rect(Rect2(Vector2.from_angle(a) * 6.0 - Vector2(1, 1), Vector2(2, 2)), Color("ffb0a0"))


## A red tornado of leaves, its foot at `o`.
static func draw_tornado(ci: CanvasItem, o: Vector2, spin: float) -> void:
	for i in 6:
		var y := -6.0 - i * 8.0
		var w := 6.0 + i * 3.2
		ci.draw_arc(o + Vector2(sin(spin * 0.7 + i) * 3.0, y), w, spin + i, spin + i + 4.2, 12,
			Color(Color("c8281e"), 0.75 - i * 0.06), 3.0)
	for i in 8:
		var a := spin * 1.5 + i * TAU / 8.0
		var y := -8.0 - fmod(i * 5.7 + spin * 6.0, 44.0)
		var r := 6.0 + (-y) * 0.35
		draw_leaf(ci, o + Vector2(cos(a) * r, y), a, 5.0, Color("e0662a") if i % 2 == 0 else Color("c8281e"))


## A pointed leaf of length `l` at `c`, pointing along `ang`.
static func draw_leaf(ci: CanvasItem, c: Vector2, ang: float, l: float, col: Color, sharp: bool = false) -> void:
	var d := Vector2.from_angle(ang)
	var n := d.orthogonal()
	var w := l * (0.28 if sharp else 0.4)
	ci.draw_colored_polygon(PackedVector2Array([c - d * l * 0.5, c + n * w, c + d * l * 0.5, c - n * w]), col)
	ci.draw_line(c - d * l * 0.55, c + d * l * 0.4, col.darkened(0.4), 1.0)
	if sharp:
		ci.draw_line(c + d * l * 0.2 + n * w * 0.5, c + d * l * 0.5, Color(1, 0.85, 0.85, 0.8), 1.0)
