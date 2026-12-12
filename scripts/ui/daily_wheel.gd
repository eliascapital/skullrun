extends ColorRect
## DAILY SPIN: once a day (by the player's own clock) the wheel on the title
## screen gives a small prize: some gems, or now and then a free pack.
## The slices and their chances are Game.WHEEL; the prize is given by
## Game.claim_spin() as soon as SPIN is pressed, so closing the game while the
## wheel turns never gives a second spin.

const UI = preload("res://scripts/ui/ui.gd")
const Skins = preload("res://scripts/skins.gd")

signal closed

var _wheel: Wheel
var _message: Label
var _spin_button: Button
var _back_button: Button
var _spinning := false
var _clock := 0.0


func _ready() -> void:
	color = Color(0, 0, 0, 0.7)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false
	var center := UI.make_center()
	add_child(center)
	var panel := UI.make_panel(460)
	center.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	panel.add_child(box)
	box.add_child(UI.make_title("DAILY SPIN", 40))
	_wheel = Wheel.new()
	_wheel.custom_minimum_size = Vector2(270, 270)
	var wc := CenterContainer.new()
	wc.add_child(_wheel)
	box.add_child(wc)
	_message = UI.make_label(" ", 18, Config.COLOR_BONE)
	_message.custom_minimum_size.y = 48
	_message.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	box.add_child(_message)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 12)
	box.add_child(row)
	_spin_button = UI.make_button("SPIN!", true, 210)
	_spin_button.pressed.connect(_spin)
	row.add_child(_spin_button)
	_back_button = UI.make_button("BACK", false, 140)
	_back_button.pressed.connect(close)
	row.add_child(_back_button)


func open() -> void:
	visible = true
	_wheel.prize_skin = {}
	_refresh()
	(_spin_button if not _spin_button.disabled else _back_button).grab_focus()


func close() -> void:
	visible = false
	closed.emit()


func _refresh() -> void:
	if _spinning:
		return
	var can := Game.can_spin()
	_spin_button.disabled = not can
	if can:
		_spin_button.text = "SPIN!"
		if _message.text == " " or _message.text.begins_with("Come back"):
			_message.text = "One free spin every day!"
			_message.add_theme_color_override("font_color", Config.COLOR_MUTED)
	else:
		_spin_button.text = "NEXT  " + _countdown()
		if not _message.text.begins_with("+") and not _message.text.begins_with("FREE"):
			_message.text = "Come back tomorrow\nfor another spin!"
			_message.add_theme_color_override("font_color", Config.COLOR_MUTED)


static func _countdown() -> String:
	var s := Game.seconds_to_next_spin()
	return "%d:%02d:%02d" % [s / 3600, (s / 60) % 60, s % 60]


func _process(delta: float) -> void:
	if not visible:
		return
	_clock += delta
	if _clock >= 0.25:
		_clock = 0.0
		_refresh()


func _unhandled_input(event: InputEvent) -> void:
	if visible and (event.is_action_pressed("pause") or event.is_action_pressed("ui_cancel")):
		close()
		get_viewport().set_input_as_handled()


func _spin() -> void:
	if _spinning or not Game.can_spin():
		return
	var index := Game.roll_wheel()
	var prize := Game.claim_spin(index)
	if prize.is_empty():
		return
	_spinning = true
	_spin_button.disabled = true
	_spin_button.text = "..."
	_message.text = "Round and round..."
	_message.add_theme_color_override("font_color", Config.COLOR_MUTED)
	_wheel.prize_skin = {}
	await _wheel.spin_to(index)
	_spinning = false
	_show_prize(prize)
	_refresh()
	_back_button.grab_focus()


func _show_prize(prize: Dictionary) -> void:
	if prize.has("gems"):
		_message.text = "+%d GEMS!\nSpend them in the SHOP." % prize["gems"]
		_message.add_theme_color_override("font_color", Config.COLOR_GEM)
		Sfx.play("win")
		return
	var skin := Skins.find(str(prize.get("id", "")))
	var pack := Skins.find_pack(str(prize.get("pack", "")))
	_wheel.prize_skin = skin
	if prize.get("new", false):
		_message.text = "FREE PACK: %s!\nYou got %s! (SHOP, BOUGHT tab)" % [str(pack["name"]).to_upper(), skin["name"]]
		_message.add_theme_color_override("font_color", Config.COLOR_GOLD)
	else:
		_message.text = "FREE PACK: %s!\nYou had %s, so +%d gems." % [str(pack["name"]).to_upper(), skin["name"], prize["refund"]]
		_message.add_theme_color_override("font_color", Config.COLOR_GEM)
	Sfx.play("win")


## The wheel itself, drawn in code. The pointer is at the top.
class Wheel extends Control:
	const SPIN_TIME := 4.2
	const TURNS := 5
	var turn := 0.0  # radians the wheel has turned (clockwise)
	var prize_skin := {}  # a skin won from a pack, shown in the middle
	var _time := 0.0
	var _last_slice := 0

	func _process(delta: float) -> void:
		_time += delta
		queue_redraw()

	func step() -> float:
		return TAU / Game.WHEEL.size()

	## Turns the wheel so slice `index` stops under the pointer.
	func spin_to(index: int) -> void:
		var target := -(index + 0.5) * step() + randf_range(-0.35, 0.35) * step()
		target = fposmod(target, TAU)
		var start := fposmod(turn, TAU)
		var end := start + TURNS * TAU + fposmod(target - start, TAU)
		turn = start
		_last_slice = int(floor(turn / step()))
		var tween := create_tween()
		tween.tween_method(_set_turn, start, end, SPIN_TIME) \
			.set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
		await tween.finished

	func _set_turn(t: float) -> void:
		turn = t
		var s := int(floor(turn / step()))
		if s != _last_slice:
			_last_slice = s
			Sfx.play("tick", randf_range(0.95, 1.05))

	func _draw() -> void:
		var c := size / 2.0
		var r := minf(size.x, size.y) / 2.0 - 12.0
		var font := get_theme_default_font()
		var n: int = Game.WHEEL.size()
		var st := step()
		# rim
		draw_circle(c, r + 9.0, Config.COLOR_BG)
		draw_arc(c, r + 9.0, 0.0, TAU, 64, Config.COLOR_GOLD, 3.0, true)
		for i in n:
			var w: Dictionary = Game.WHEEL[i]
			var a0 := -PI / 2.0 + turn + i * st
			var pts := PackedVector2Array([c])
			for k in 13:
				pts.append(c + Vector2.from_angle(a0 + st * k / 12.0) * r)
			draw_colored_polygon(pts, w["color"])
			draw_line(c, c + Vector2.from_angle(a0) * r, Color(Config.COLOR_BG, 0.8), 2.0, true)
			# the label, along the slice's middle, never upside down
			var mid := a0 + st / 2.0
			var flip := cos(mid) < -0.01
			draw_set_transform(c, mid + (PI if flip else 0.0), Vector2.ONE)
			var pack: bool = w.get("pack", false)
			var text := "PACK" if pack else str(w["gems"])
			var fs := 20 if pack else 24
			var tw := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
			var x := -(r - 26.0) if flip else r - 26.0 - tw
			var ink := Config.COLOR_BG if pack else Config.COLOR_BONE
			if not pack:
				draw_string_outline(font, Vector2(x, fs * 0.36), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 4,
					Color(0, 0, 0, 0.5))
			draw_string(font, Vector2(x, fs * 0.36), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, ink)
			_gem(Vector2((r - 15.0) * (-1.0 if flip else 1.0), 0.0), 6.0, Config.COLOR_BG if pack else Config.COLOR_GEM)
			draw_set_transform(Vector2.ZERO)
		# bulbs round the rim, twinkling
		for k in 16:
			var p := c + Vector2.from_angle(k * TAU / 16.0) * (r + 9.0)
			var on := int(_time * 4.0 + k) % 2 == 0
			draw_circle(p, 3.0, Config.COLOR_GOLD if on else Color(Config.COLOR_GOLD, 0.35))
		# the hub: the skull (or the skin just won)
		draw_circle(c, 34.0, Config.COLOR_BG)
		draw_arc(c, 34.0, 0.0, TAU, 40, Config.COLOR_GOLD, 3.0, true)
		var skin: Dictionary = prize_skin if not prize_skin.is_empty() else Game.current_skin()
		Skins.draw_skin(self, c + Vector2(0, 3), Skins.preview_radius(skin, 20.0), skin, _time)
		# the pointer
		var top := Vector2(c.x, c.y - r - 4.0)
		var tri := PackedVector2Array([top + Vector2(-13, -16), top + Vector2(13, -16), top + Vector2(0, 12)])
		draw_colored_polygon(tri, Config.COLOR_ACCENT)
		draw_polyline(PackedVector2Array([tri[0], tri[1], tri[2], tri[0]]), Config.COLOR_BONE, 2.0, true)

	func _gem(p: Vector2, s: float, col: Color = Config.COLOR_GEM) -> void:
		draw_colored_polygon(PackedVector2Array([p + Vector2(-s, 0), p + Vector2(0, -s * 0.8),
			p + Vector2(s, 0), p + Vector2(0, s * 0.8)]), col)


## A small wheel that turns slowly: the icon on the title screen's DAILY SPIN button.
class Icon extends Control:
	var lit := false
	var _time := 0.0

	func _process(delta: float) -> void:
		_time += delta
		queue_redraw()

	func _draw() -> void:
		var c := size / 2.0
		var r := minf(size.x, size.y) / 2.0 - 2.0
		var n: int = Game.WHEEL.size()
		var turn := _time * (1.6 if lit else 0.0)
		for i in n:
			var a0 := turn + i * TAU / n
			var pts := PackedVector2Array([c])
			for k in 5:
				pts.append(c + Vector2.from_angle(a0 + TAU / n * k / 4.0) * r)
			var col: Color = Game.WHEEL[i]["color"]
			draw_colored_polygon(pts, col if lit else col.darkened(0.5))
		draw_arc(c, r, 0.0, TAU, 24, Config.COLOR_GOLD if lit else Config.COLOR_MUTED, 2.0, true)
		draw_circle(c, 3.0, Config.COLOR_BONE)
