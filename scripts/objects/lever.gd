extends Area2D
## A lever (`/` in a level): run into it to flip it. Every lever swaps the
## red `{` and blue `}` blocks (switch_blocks.gd) and points the same way:
## left with a red knob while red blocks are solid, right with a blue knob
## while blue ones are. Walk out and back in to flip it again.
## In levels, put a lever right in front of the wall it opens (so you can't
## hop over it by mistake), or on a post that you have to land on.

const SwitchBlocks = preload("res://scripts/objects/switch_blocks.gd")
const COOLDOWN := 0.35

var blocks: Node2D  # the level's SwitchBlocks

var _swing := 0.0  # where the handle points: -1 left (red) .. 1 right (blue)
var _cool := 0.0
var _t := 0.0


func _ready() -> void:
	collision_layer = 0
	collision_mask = 2
	monitorable = false
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	# a bit taller than it looks (up to half a tile over its cell), so a
	# little hop doesn't sail over it
	rect.size = Vector2(24, 48)
	shape.shape = rect
	shape.position = Vector2(0, -8)
	add_child(shape)
	body_entered.connect(_on_body_entered)
	_swing = -1.0 if blocks == null or blocks.red_on else 1.0


func _on_body_entered(body: Node2D) -> void:
	if not body.is_in_group("player") or body.dead or _cool > 0.0 or blocks == null:
		return
	_cool = COOLDOWN
	blocks.flip()


func _process(delta: float) -> void:
	_t += delta
	_cool = maxf(0.0, _cool - delta)
	var want := -1.0 if blocks == null or blocks.red_on else 1.0
	if _swing != want:
		_swing = move_toward(_swing, want, delta * 9.0)
		queue_redraw()


func _draw() -> void:
	draw_lever(self, Vector2.ZERO, _swing)


## Draws a lever standing on the floor of the cell centred on `c`. `swing` -1
## points it left (red knob), 1 right (blue knob).
static func draw_lever(ci: CanvasItem, c: Vector2, swing: float) -> void:
	var metal := Color("6a6870")
	var dark := Color("2c2a30")
	var knob := SwitchBlocks.RED if swing < 0.0 else SwitchBlocks.BLUE
	# a glow in the colour that's solid now
	ci.draw_circle(c + Vector2(0, 4), 18.0, Color(knob, 0.12))
	# the base: a little metal box with a slot
	ci.draw_rect(Rect2(c + Vector2(-12, 7), Vector2(24, 9)), dark)
	ci.draw_rect(Rect2(c + Vector2(-11, 8), Vector2(22, 7)), metal)
	ci.draw_rect(Rect2(c + Vector2(-11, 8), Vector2(22, 2)), metal.lightened(0.3))
	ci.draw_rect(Rect2(c + Vector2(-6, 7), Vector2(12, 3)), dark)
	# a red mark on the left and a blue one on the right
	ci.draw_rect(Rect2(c + Vector2(-10, 11), Vector2(4, 3)), SwitchBlocks.RED)
	ci.draw_rect(Rect2(c + Vector2(6, 11), Vector2(4, 3)), SwitchBlocks.BLUE)
	# the handle, tipped over to one side
	var pivot := c + Vector2(0, 8)
	var tip := pivot + Vector2(0, -20).rotated(swing * 0.6)
	ci.draw_line(pivot, tip, dark, 5.0)
	ci.draw_line(pivot, tip, Color("b8b4c0"), 3.0)
	ci.draw_circle(tip, 6.0, knob.darkened(0.4))
	ci.draw_circle(tip, 4.8, knob)
	ci.draw_circle(tip + Vector2(-1.5, -1.5), 1.6, Color(1, 1, 1, 0.7))
