extends Node2D
## The end of the classic levels (level 80, after William the Warp Demon is beaten).
## The skull looks at its two ways out: the normal way (the exit portal) and
## a strange dark portal that has torn open on the other side of the arena.
## Then everything goes black: "You are faced with a choice..." and the level
## calls back (`finished`) to send you to the title screen, where
## "NEW WORLD UNLOCKED! SHADOW REALM" is waiting.

signal finished

const ShadowPortal = preload("res://scripts/objects/shadow_portal.gd")
const FONT := preload("res://assets/fonts/Creepster-Regular.ttf")

var level: Node2D
var exit_pos := Vector2.ZERO
var portal_pos := Vector2.ZERO

var _portal: Node2D
var _layer: CanvasLayer
var _black: ColorRect
var _words: Label


func start() -> void:
	var p: Node2D = level.player
	level.cutscene = true
	p.frozen = true
	_portal = ShadowPortal.new()
	_portal.position = portal_pos
	_portal.scale = Vector2.ZERO
	level.objects.add_child(_portal)
	await _wait(1.6)
	# a crack in the dark tears open behind the skull
	Sfx.play("warp", 0.5)
	Sfx.play("vanish", 0.6)
	level.shake(6.0, 0.5)
	create_tween().tween_property(_portal, "scale", Vector2.ONE, 0.9).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	await _wait(1.0)
	# the normal way...
	_look(1.0 if exit_pos.x > p.global_position.x else -1.0)
	_pan_to(exit_pos)
	level.hud.show_banner("The normal way out...", 2.2, 26)
	await _wait(2.4)
	# ...or the portal?
	_look(1.0 if portal_pos.x > p.global_position.x else -1.0)
	_pan_to(portal_pos)
	level.hud.show_banner("...or a strange dark portal?", 2.2, 26)
	Sfx.play("warp", 0.4)
	await _wait(2.4)
	_pan_to(p.global_position)
	await _wait(0.6)
	for i in 4:
		_look(-p.facing)
		await _wait(0.35)
	await _wait(0.4)
	_fade_out()
	await _wait(1.2)
	var tw := create_tween()
	tw.tween_property(_words, "modulate:a", 1.0, 1.0)
	await _wait(3.6)
	finished.emit()


## A timer that stops while the game is paused.
func _wait(t: float) -> Signal:
	return get_tree().create_timer(t, false).timeout


func _look(dir: float) -> void:
	level.player.facing = dir
	level.player.queue_redraw()


## Glides the camera over to `world` (and back, when it's the skull).
func _pan_to(world: Vector2) -> void:
	var cam: Camera2D = level.player.camera
	var to: Vector2 = world - level.player.global_position + Vector2(0, -20)
	if world == level.player.global_position:
		to = Vector2.ZERO
	create_tween().tween_property(cam, "offset", to, 1.0).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


func _fade_out() -> void:
	_layer = CanvasLayer.new()
	_layer.layer = 30
	add_child(_layer)
	_black = ColorRect.new()
	_black.color = Color(0, 0, 0, 0)
	_black.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_black.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layer.add_child(_black)
	_words = Label.new()
	_words.text = "You are faced with a choice..."
	_words.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_words.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_words.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_words.add_theme_font_override("font", FONT)
	_words.add_theme_font_size_override("font_size", 52)
	_words.add_theme_color_override("font_color", Color("e8d0ff"))
	_words.modulate.a = 0.0
	_layer.add_child(_words)
	create_tween().tween_property(_black, "color:a", 1.0, 1.1)
