extends Control
## The BANNED screen: all a banned save ever shows (see Game._process and
## Game.try_ban_code). No buttons, nothing to press: there's no way back.

const UI = preload("res://scripts/ui/ui.gd")

var _time := 0.0
var _title: Label


func _ready() -> void:
	var bg := ColorRect.new()
	bg.color = Color("120507")
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var center := UI.make_center()
	add_child(center)
	var box := VBoxContainer.new()
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 18)
	center.add_child(box)
	_title = UI.make_title("BANNED", 130)
	_title.add_theme_color_override("font_color", Config.COLOR_ACCENT)
	box.add_child(_title)
	box.add_child(UI.make_label("You are banned from SKULLRUN.", 26, Config.COLOR_BONE))
	box.add_child(UI.make_label("No levels. No shop. No skins. No packs. No pets.", 20, Config.COLOR_MUTED))
	box.add_child(UI.make_label("The Reaper took it all.", 20, Config.COLOR_MUTED))
	Sfx.play("click", 0.5)


func _process(delta: float) -> void:
	_time += delta
	_title.modulate.a = 0.75 + 0.25 * sin(_time * 2.0)
