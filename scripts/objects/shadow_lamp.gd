extends Area2D
## A shadow lamp (`)` in a level), for the Shadow Realm's darkness. It starts
## as a tiny purple ember you can just see in the dark. Touch it and it bursts
## into a bright violet flame that lights about 6 tiles round it for the rest
## of the level (even after you respawn). Shades (shade.gd) won't come into
## a lit lamp's light. Put lamps before tricky jumps so players can light the
## way. Put it on the row above the ground (or on a post), like a checkpoint.

const LIGHT_LIT := 210.0
const LIGHT_UNLIT := 38.0
const REACH := 6.0 * 32.0  # how far a lit lamp keeps shades away

var lit := false
var _t := 0.0
var _flare := 0.0


func _ready() -> void:
	collision_layer = 0
	collision_mask = 2
	monitorable = false
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(28, 44)
	shape.shape = rect
	add_child(shape)
	add_to_group("shadow_lamp")
	body_entered.connect(_on_body_entered)
	_t = fmod(position.x * 0.013, TAU)


func _process(delta: float) -> void:
	_t += delta
	_flare = maxf(0.0, _flare - delta * 1.5)
	queue_redraw()


func _on_body_entered(body: Node2D) -> void:
	if lit or not body.is_in_group("player") or body.dead:
		return
	lit = true
	_flare = 1.0
	Sfx.play("checkpoint", 0.7)
	Sfx.play("flame", 1.4)


## Light for darkness.gd: world position + radius.
func light() -> Vector3:
	var r := LIGHT_LIT + _flare * 60.0 if lit else LIGHT_UNLIT + sin(_t * 3.0) * 4.0
	return Vector3(global_position.x, global_position.y - 8.0, r)


## True if `pos` is inside a lit lamp's light.
func shines_on(pos: Vector2) -> bool:
	return lit and pos.distance_to(global_position) < REACH


func _draw() -> void:
	draw_lamp(self, Vector2.ZERO, _t, lit)


## The lamp centred in its cell: a crooked iron post with a little cage on top.
static func draw_lamp(ci: CanvasItem, c: Vector2, t: float, is_lit: bool) -> void:
	var iron := Color("2c1d3d")
	var rim := Color("6a3fa0")
	ci.draw_rect(Rect2(c + Vector2(-2, -6), Vector2(4, 22)), iron)
	ci.draw_rect(Rect2(c + Vector2(-7, 13), Vector2(14, 3)), iron)
	# the cage
	ci.draw_rect(Rect2(c + Vector2(-8, -22), Vector2(16, 3)), rim)
	ci.draw_rect(Rect2(c + Vector2(-8, -7), Vector2(16, 3)), rim)
	ci.draw_rect(Rect2(c + Vector2(-8, -20), Vector2(2, 14)), iron)
	ci.draw_rect(Rect2(c + Vector2(6, -20), Vector2(2, 14)), iron)
	ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-6, -22), c + Vector2(0, -28), c + Vector2(6, -22)]), rim)
	var f := c + Vector2(0, -12)
	if is_lit:
		var flick := sin(t * 9.0) * 1.5
		ci.draw_circle(f, 11.0, Color(Color("b06cff"), 0.25))
		ci.draw_colored_polygon(PackedVector2Array([f + Vector2(-5, 5), f + Vector2(0, -9 + flick), f + Vector2(5, 5)]), Color("b06cff"))
		ci.draw_colored_polygon(PackedVector2Array([f + Vector2(-2.5, 5), f + Vector2(0, -4 + flick), f + Vector2(2.5, 5)]), Color("f0dcff"))
	else:
		var a := 0.55 + 0.3 * sin(t * 3.0)
		ci.draw_rect(Rect2(f + Vector2(-2, 1), Vector2(4, 4)), Color(Color("b06cff"), a))
