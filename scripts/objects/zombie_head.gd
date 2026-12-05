extends Node2D
## A zombie's head, thrown at the skull (zombie.gd). It flies in an arc and
## goes SPLAT on the ground, a wall or the skull (which hurts). If it hits
## another enemy on the way (a skeleton, a guard, a snake, an olive or a
## horse rider), that enemy turns into a zombie too!

const GRAVITY := 450.0
const RADIUS := 8.0
const SPLAT_TIME := 0.35

var velocity := Vector2.ZERO
var is_solid: Callable
var level: Node
var thrower: Node2D
var spin := 1.0

var _age := 0.0
var _rot := 0.0
var _splat := -1.0  # time since it went splat (-1 = still flying)


func _ready() -> void:
	z_index = 2


func _physics_process(delta: float) -> void:
	_age += delta
	queue_redraw()
	if _splat >= 0.0:
		_splat += delta
		if _splat >= SPLAT_TIME:
			queue_free()
		return
	velocity.y = minf(velocity.y + GRAVITY * delta, 700.0)
	position += velocity * delta
	_rot += delta * 10.0 * spin
	if _age > 4.0:
		_go_splat()
		return
	# the skull
	var p: Node2D = level.player if level else null
	if p and not p.dead:
		var d: Vector2 = p.global_position - global_position
		if absf(d.x) < 10.0 + RADIUS and absf(d.y) < 13.0 + RADIUS:
			p.hurt()
			_go_splat()
			return
	# another enemy: it turns into a zombie
	for e in get_tree().get_nodes_in_group("zombie_food"):
		if e.can_zombify() and (e.zombie_box() as Rect2).grow(RADIUS + 3.0).has_point(global_position):
			level.zombify(e)
			_go_splat()
			return
	if is_solid.is_valid() and is_solid.call(global_position + velocity.normalized() * RADIUS):
		_go_splat()


func _go_splat() -> void:
	_splat = 0.0
	velocity = Vector2.ZERO
	Sfx.play("splat", randf_range(0.9, 1.2))


func _draw() -> void:
	if _splat >= 0.0:
		var k := _splat / SPLAT_TIME
		for i in 7:
			var a := i * TAU / 7.0 + 0.4
			var p := Vector2(cos(a), sin(a)) * (4.0 + k * 20.0)
			draw_rect(Rect2(p - Vector2(2.5, 2.5) * (1.0 - k), Vector2(5, 5) * (1.0 - k)), Color(Color("7fae55"), 1.0 - k))
		draw_circle(Vector2.ZERO, 10.0 * (1.0 - k), Color(Color("8cff5a"), 0.3 * (1.0 - k)))
		return
	draw_circle(Vector2.ZERO, 13.0, Color(Color("8cff5a"), 0.12))
	draw_head(self, Vector2.ZERO, spin, 1.0, _rot)


## The zombie's head on its own (it gets thrown, and zombie.gd draws it on the zombie).
static func draw_head(ci: CanvasItem, c: Vector2, f: float, sc: float, rot: float) -> void:
	var skin := Color("7fae55")
	var skin_dark := Color("557a38")
	var dark := Color("17121f")
	var r := 8.0 * sc
	ci.draw_circle(c, r, skin_dark)
	ci.draw_circle(c + Vector2(-0.5, -0.5) * sc, r - 1.2 * sc, skin)
	var rr := Vector2(cos(rot), sin(rot))
	var up := Vector2(-rr.y, rr.x)
	var at := func(v: Vector2) -> Vector2: return c + (rr * v.x * f + up * v.y) * sc
	# messy hair
	for i in 3:
		ci.draw_line(at.call(Vector2(-4 + i * 3.5, -6.5)), at.call(Vector2(-5 + i * 3.5, -10.0)), Color("2e3a1e"), 2.0 * sc)
	# one big eye, one droopy eye
	ci.draw_circle(at.call(Vector2(3.0, -1.5)), 2.8 * sc, Color("f4f0d8"))
	ci.draw_circle(at.call(Vector2(3.6, -1.2)), 1.3 * sc, dark)
	ci.draw_line(at.call(Vector2(-3.8, -1.0)), at.call(Vector2(-1.2, -0.4)), dark, 1.6 * sc)
	# open mouth with a tooth, and stitches
	ci.draw_rect(Rect2(at.call(Vector2(-1.5, 3.0)) - Vector2(2, 1.5) * sc, Vector2(5, 3) * sc), dark)
	ci.draw_rect(Rect2(at.call(Vector2(-0.5, 2.6)) - Vector2(0.8, 0.5) * sc, Vector2(1.6, 1.4) * sc), Color("f4f0d8"))
	ci.draw_line(at.call(Vector2(-6.0, -4.0)), at.call(Vector2(-3.0, -6.5)), skin_dark.darkened(0.3), 1.0 * sc)
	for i in 2:
		var p: Vector2 = at.call(Vector2(-5.2 + i * 1.6, -4.4 - i * 1.4))
		ci.draw_line(p + up * -1.2 * sc, p + up * 1.2 * sc, skin_dark.darkened(0.3), 1.0 * sc)
