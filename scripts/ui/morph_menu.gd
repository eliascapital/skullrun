extends CanvasLayer
## Translutional Morph's picker (Skull's ability, `player._open_morph_menu`):
## every form in a grid, so you pick the one you want instead of pressing B
## again and again. The game waits while it's open (in multiplayer games it
## can't, so the skull just stands still). Arrows / WASD / the joystick pick,
## SPACE, ENTER, Z or gamepad A morphs; a tap or a click on a card morphs too.
## B (the morph key) again, ESC or a tap outside closes it.

signal picked(id: String)
signal closed

const Abilities = preload("res://scripts/abilities.gd")
const Skins = preload("res://scripts/skins.gd")
const UI = preload("res://scripts/ui/ui.gd")

const COLS := 7
const CARD := Vector2(104, 118)
const GAP := 10.0
const TOP := 64.0  # room for the title above the cards
const BOTTOM := 74.0  # room for the chosen form's abilities under them
const PAD := 22.0

## Skin dictionaries, the first one is the skin the player picked (Skull).
var forms: Array = []
var current := 0  # the form the skull is in now
var selected := 0
## true: the tree is paused while the menu is open (not in multiplayer).
var pauses := true

var _board: Control
var _time := 0.0
var _hover := -1
var _done := false


func _ready() -> void:
	layer = 12  # over the HUD (10) and the touch buttons (9)
	process_mode = Node.PROCESS_MODE_ALWAYS
	selected = current
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.55)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	dim.gui_input.connect(func(e: InputEvent):
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			close()
	)
	add_child(dim)
	_board = Control.new()
	_board.size = _board_size()
	_board.mouse_filter = Control.MOUSE_FILTER_STOP
	_board.draw.connect(_draw_board)
	_board.gui_input.connect(_board_input)
	add_child(_board)
	_place_board()
	get_viewport().size_changed.connect(_place_board)
	if pauses:
		get_tree().paused = true
	Sfx.play("click", 1.2)


func _board_size() -> Vector2:
	var rows := ceili(forms.size() / float(COLS))
	return Vector2(COLS * CARD.x + (COLS - 1) * GAP + PAD * 2.0,
		TOP + rows * CARD.y + (rows - 1) * GAP + BOTTOM + PAD)


func _place_board() -> void:
	var vp := get_viewport().get_visible_rect().size
	var s := minf(1.0, minf(vp.x / (_board.size.x + 16.0), vp.y / (_board.size.y + 16.0)))
	_board.scale = Vector2(s, s)
	_board.position = ((vp - _board.size * s) * 0.5).floor()


func _process(delta: float) -> void:
	_time += delta
	_board.queue_redraw()


## Where card `i` sits on the board. Rows are centred, so a short last row
## sits in the middle instead of leaving a hole at the end.
func _card_rect(i: int) -> Rect2:
	var row := i / COLS
	var col := i % COLS
	var in_row := mini(COLS, forms.size() - row * COLS)
	var row_w := in_row * CARD.x + (in_row - 1) * GAP
	var x0 := (_board.size.x - row_w) * 0.5
	return Rect2(Vector2(x0 + col * (CARD.x + GAP), TOP + row * (CARD.y + GAP)), CARD)


func _card_at(p: Vector2) -> int:
	for i in forms.size():
		if _card_rect(i).has_point(p):
			return i
	return -1


# ---------------------------------------------------------------------
#  Input
# ---------------------------------------------------------------------
func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton or event is InputEventMouseMotion \
			or event is InputEventScreenTouch or event is InputEventScreenDrag:
		return  # the board and the dim layer get those
	if not event.is_pressed() or event.is_echo():
		return
	var handled := true
	if event.is_action_pressed("power3") or event.is_action_pressed("pause") \
			or event.is_action_pressed("ui_cancel"):
		close()
	elif _is_pick(event):
		_pick(selected)
	elif event.is_action_pressed("move_left"):
		_move(-1, 0)
	elif event.is_action_pressed("move_right"):
		_move(1, 0)
	elif event.is_action_pressed("move_up"):
		_move(0, -1)
	elif event.is_action_pressed("move_down"):
		_move(0, 1)
	else:
		handled = false
	if handled or pauses:
		get_viewport().set_input_as_handled()


## SPACE, ENTER, Z or gamepad A. (Not the jump action: W and UP jump too, and
## here they move the highlight.)
func _is_pick(event: InputEvent) -> bool:
	if event is InputEventKey:
		return event.physical_keycode in [KEY_SPACE, KEY_ENTER, KEY_KP_ENTER, KEY_Z] \
			or event.keycode in [KEY_SPACE, KEY_ENTER, KEY_KP_ENTER, KEY_Z]
	if event is InputEventJoypadButton:
		return event.button_index == JOY_BUTTON_A
	return false


func _move(dx: int, dy: int) -> void:
	var n := forms.size()
	if dy == 0:
		selected = (selected + dx + n) % n
	else:
		var col := _card_rect(selected).get_center().x
		var row := selected / COLS + dy
		var rows := ceili(n / float(COLS))
		row = (row + rows) % rows
		# the card in that row nearest to the same spot across
		var best := selected
		var best_d := INF
		for i in range(row * COLS, mini(n, row * COLS + COLS)):
			var d := absf(_card_rect(i).get_center().x - col)
			if d < best_d:
				best_d = d
				best = i
		selected = best
	Sfx.play("hover")


func _board_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		var i := _card_at(event.position)
		if i != _hover and i >= 0:
			selected = i
			Sfx.play("hover")
		_hover = i
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var i := _card_at(event.position)
		if i >= 0:
			_pick(i)
		_board.accept_event()


func _pick(i: int) -> void:
	var id: String = forms[i].get("id", "")
	_finish()
	picked.emit(id)
	queue_free()


func close() -> void:
	Sfx.play("click", 0.8)
	_finish()
	closed.emit()
	queue_free()


func _finish() -> void:
	if pauses and not _done:
		get_tree().paused = false
	_done = true
	set_process_input(false)


func _exit_tree() -> void:
	_finish()  # (the level was left with the menu open)


# ---------------------------------------------------------------------
#  Drawing
# ---------------------------------------------------------------------
func _draw_board() -> void:
	var b := _board
	var font := b.get_theme_default_font()
	var sb := UI.style_box(Config.COLOR_PANEL, Color(Config.COLOR_PURPLE, 0.8), 2, 14)
	sb.shadow_color = Color(0, 0, 0, 0.6)
	sb.shadow_size = 18
	b.draw_style_box(sb, Rect2(Vector2.ZERO, b.size))
	b.draw_string(UI.TITLE_FONT, Vector2(0, 46), "TRANSLUTIONAL MORPH", HORIZONTAL_ALIGNMENT_CENTER,
		b.size.x, 36, Config.COLOR_BONE)
	for i in forms.size():
		_draw_card(b, font, i)
	# the highlighted form: its name and what it can do
	var skin: Dictionary = forms[selected]
	var y := b.size.y - BOTTOM - PAD + 34.0
	b.draw_string(font, Vector2(0, y), str(skin.get("name", "")).to_upper(),
		HORIZONTAL_ALIGNMENT_CENTER, b.size.x, 20, Config.COLOR_GOLD)
	var names: Array = []
	for id in Abilities.of(skin):
		names.append(str(Abilities.info(id).get("name", id)))
	if names.is_empty():
		names.append("No powers")
	b.draw_string(font, Vector2(0, y + 24), "  •  ".join(names), HORIZONTAL_ALIGNMENT_CENTER,
		b.size.x, 15, Config.COLOR_BONE)
	var hint := "Tap one to turn into it" if DisplayServer.is_touchscreen_available() \
		else "ARROWS to pick  •  SPACE to morph  •  B to close"
	b.draw_string(font, Vector2(0, y + 46), hint, HORIZONTAL_ALIGNMENT_CENTER, b.size.x, 13,
		Config.COLOR_MUTED)


func _draw_card(b: Control, font: Font, i: int) -> void:
	var r := _card_rect(i)
	var skin: Dictionary = forms[i]
	var on := i == selected
	var bg := Color(Config.COLOR_PURPLE, 0.35) if on else Color(0, 0, 0, 0.3)
	var edge := Config.COLOR_GOLD if on else Color(Config.COLOR_BONE, 0.25)
	b.draw_style_box(UI.style_box(bg, edge, 3 if on else 2, 10), r)
	var pop := 1.0 + (0.08 + 0.03 * sin(_time * 6.0) if on else 0.0)
	var head := Skins.preview_radius(skin, 22.0, 1.9) * pop
	var look := sin(_time * 1.3 + i) * 0.7 if on else 0.0
	Skins.draw_skin(b, r.position + Vector2(CARD.x * 0.5, 50 + (22.0 - head) * 0.9), head, skin, _time, look)
	var short := str(skin.get("name", "")).split(" ")[0]
	b.draw_string(font, r.position + Vector2(0, 94), short, HORIZONTAL_ALIGNMENT_CENTER, CARD.x, 15,
		Config.COLOR_BONE if on else Color(Config.COLOR_BONE, 0.8))
	# little ability icons along the bottom
	var ids: Array = Abilities.of(skin).filter(func(id): return id != "morph")
	var w := 18.0
	var x0 := r.position.x + (CARD.x - ids.size() * w) * 0.5 + w * 0.5
	for k in ids.size():
		Abilities.draw_icon(b, Vector2(x0 + k * w, r.position.y + 106), 0.75, ids[k], 1.0)
	if i == current:
		var tag := Rect2(r.position + Vector2(CARD.x - 40, 4), Vector2(36, 16))
		b.draw_style_box(UI.style_box(Config.COLOR_GEM.darkened(0.4), Config.COLOR_GEM, 1, 6), tag)
		b.draw_string(font, tag.position + Vector2(0, 12.5), "NOW", HORIZONTAL_ALIGNMENT_CENTER, tag.size.x,
			11, Color.WHITE)
