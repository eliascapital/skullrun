extends Control
## ACHIEVEMENTS (title screen → ACHIEVEMENTS): the tree from scripts/achievements.gd.
## Each achievement is a square on the tree, joined to the one it grows from.
## Drag (or scroll, or use the arrow keys) to look around, tap one to see it,
## and CLAIM its gems once it's done. Gold = claimed, glowing = ready to claim,
## dark with a lock = the one before it isn't done yet.

const UI = preload("res://scripts/ui/ui.gd")
const MenuBackground = preload("res://scripts/ui/menu_background.gd")
const Achievements = preload("res://scripts/achievements.gd")
const Skins = preload("res://scripts/skins.gd")

const TOP := 78.0  # the tree sits between the title bar and the info panel
const BOTTOM := 126.0

var _tree: TreeView
var _info_icon: BigIcon
var _info_name: Label
var _info_text: Label
var _info_bar: ProgressBarView
var _info_count: Label
var _info_reward: Label
var _claim: Button
var _claim_all: Button
var _gems: Label
var _done: Label


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(MenuBackground.new())

	_tree = TreeView.new()
	_tree.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_tree.offset_top = TOP
	_tree.offset_bottom = -BOTTOM
	_tree.selected_changed.connect(_update_info)
	_tree.claim_requested.connect(_claim_selected)
	add_child(_tree)

	# title bar
	var back := UI.make_button("BACK", false, 120)
	back.focus_mode = Control.FOCUS_NONE
	back.position = Vector2(16, 16)
	back.pressed.connect(Game.goto_title)
	add_child(back)
	_claim_all = UI.make_button("CLAIM ALL", true, 150)
	_claim_all.focus_mode = Control.FOCUS_NONE
	_claim_all.position = Vector2(148, 16)
	_claim_all.pressed.connect(_claim_everything)
	add_child(_claim_all)
	var title := UI.make_title("ACHIEVEMENTS", 50)
	title.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	title.offset_top = 4
	title.grow_horizontal = Control.GROW_DIRECTION_BOTH
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(title)
	var corner := VBoxContainer.new()
	corner.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	corner.offset_left = -260
	corner.offset_right = -18
	corner.offset_top = 12
	corner.add_theme_constant_override("separation", 0)
	add_child(corner)
	_gems = UI.make_label("", 20, Config.COLOR_GEM, HORIZONTAL_ALIGNMENT_RIGHT)
	corner.add_child(_gems)
	_done = UI.make_label("", 15, Config.COLOR_MUTED, HORIZONTAL_ALIGNMENT_RIGHT)
	corner.add_child(_done)

	_build_info()
	_tree.select(_tree.start_node())
	_tree.center_on(_tree.selected, false)
	_refresh()


func _build_info() -> void:
	var panel := PanelContainer.new()
	var sb := UI.style_box(Config.COLOR_PANEL, Color(Config.COLOR_ACCENT, 0.6), 2, 12)
	sb.content_margin_left = 16
	sb.content_margin_right = 16
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	panel.add_theme_stylebox_override("panel", sb)
	panel.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	panel.offset_left = 16
	panel.offset_right = -16
	panel.offset_top = -BOTTOM + 8
	panel.offset_bottom = -10
	add_child(panel)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	panel.add_child(row)
	_info_icon = BigIcon.new()
	_info_icon.custom_minimum_size = Vector2(88, 88)
	_info_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(_info_icon)
	var words := VBoxContainer.new()
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	words.add_theme_constant_override("separation", 4)
	row.add_child(words)
	_info_name = UI.make_label("", 26, Config.COLOR_BONE, HORIZONTAL_ALIGNMENT_LEFT)
	_info_name.add_theme_font_override("font", UI.TITLE_FONT)
	words.add_child(_info_name)
	_info_text = UI.make_label("", 16, Config.COLOR_MUTED, HORIZONTAL_ALIGNMENT_LEFT)
	words.add_child(_info_text)
	var bar_row := HBoxContainer.new()
	bar_row.add_theme_constant_override("separation", 10)
	words.add_child(bar_row)
	_info_bar = ProgressBarView.new()
	_info_bar.custom_minimum_size = Vector2(240, 14)
	_info_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bar_row.add_child(_info_bar)
	_info_count = UI.make_label("", 15, Config.COLOR_BONE, HORIZONTAL_ALIGNMENT_LEFT)
	bar_row.add_child(_info_count)
	var right := VBoxContainer.new()
	right.alignment = BoxContainer.ALIGNMENT_CENTER
	right.add_theme_constant_override("separation", 6)
	row.add_child(right)
	_info_reward = UI.make_label("", 20, Config.COLOR_GEM)
	right.add_child(_info_reward)
	_claim = UI.make_button("CLAIM", true, 170)
	_claim.focus_mode = Control.FOCUS_NONE
	_claim.pressed.connect(_claim_selected)
	right.add_child(_claim)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause") or event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		Game.goto_title()


func _refresh() -> void:
	_gems.text = "%s gems" % Game.gem_text()
	var claimed := 0
	for a in Achievements.LIST:
		if Game.achievement_claimed(a["id"]):
			claimed += 1
	_done.text = "%d / %d claimed" % [claimed, Achievements.LIST.size()]
	var ready := Game.claimable_count()
	_claim_all.visible = ready >= 2
	_claim_all.text = "CLAIM ALL (%d)" % ready
	_update_info()
	_tree.queue_redraw()


func _update_info() -> void:
	var a := Achievements.find(_tree.selected)
	if a.is_empty():
		return
	var id: String = a["id"]
	var target := Game.achievement_target(a)
	var value := mini(Game.achievement_value(a["goal"][0]), target)
	_info_icon.kind = a["icon"]
	_info_icon.state = _tree.state_of(id)
	_info_icon.queue_redraw()
	_info_name.text = a["name"]
	_info_text.text = a["text"]
	_info_bar.value = float(value) / float(target)
	_info_bar.queue_redraw()
	_info_count.text = "%s / %s" % [Skins.format_gems(value), Skins.format_gems(target)]
	_info_reward.text = "+%s GEMS" % Skins.format_gems(a["gems"])
	if Game.achievement_claimed(id):
		_claim.text = "CLAIMED"
		_claim.disabled = true
		_info_reward.add_theme_color_override("font_color", Config.COLOR_GOLD)
	elif Game.can_claim(id):
		_claim.text = "CLAIM!"
		_claim.disabled = false
		_info_reward.add_theme_color_override("font_color", Config.COLOR_GEM)
	else:
		_claim.text = "NOT YET"
		_claim.disabled = true
		_info_reward.add_theme_color_override("font_color", Config.COLOR_MUTED)


func _claim_selected() -> void:
	var gems := Game.claim_achievement(_tree.selected)
	if gems > 0:
		_tree.celebrate(_tree.selected, gems)
		Sfx.play("win", 1.1)
		_refresh()


func _claim_everything() -> void:
	var total := 0
	for a in Achievements.LIST:
		var gems := Game.claim_achievement(a["id"])
		if gems > 0:
			total += gems
			_tree.celebrate(a["id"], gems)
	if total > 0:
		Sfx.play("win", 1.1)
		_refresh()


# ---------------------------------------------------------------------
#  The tree itself
# ---------------------------------------------------------------------
class TreeView extends Control:
	signal selected_changed
	signal claim_requested

	const CELL := Vector2(132, 78)
	const NODE := 54.0
	const PAD := Vector2(56, 44)
	const DRAG_START := 8.0

	var selected := ""
	var pan := Vector2.ZERO  # where the tree's top-left corner is drawn
	var _hover := ""
	var _time := 0.0
	var _press_at := Vector2.ZERO
	var _pressing := false
	var _dragging := false
	var _pan_tween: Tween
	var _pops: Array = []  # [world position, age, gems]
	var _sparks: Array = []  # [world position, velocity, age, colour]

	func _ready() -> void:
		clip_contents = true
		mouse_filter = Control.MOUSE_FILTER_STOP
		resized.connect(func(): pan = _clamp_pan(pan))

	func _process(delta: float) -> void:
		_time += delta
		for p in _pops:
			p[1] += delta
		_pops = _pops.filter(func(p): return p[1] < 1.4)
		for s in _sparks:
			s[0] += s[1] * delta
			s[1].y += 300.0 * delta
			s[2] += delta
		_sparks = _sparks.filter(func(s): return s[2] < 0.9)
		queue_redraw()

	# --- where things are -------------------------------------------------
	func _world(a: Dictionary) -> Vector2:
		return PAD + a["at"] * CELL

	func _tree_size() -> Vector2:
		var most := Vector2.ZERO
		for a in Achievements.LIST:
			most = most.max(a["at"])
		return PAD * 2.0 + most * CELL

	func _clamp_pan(p: Vector2) -> Vector2:
		var t := _tree_size()
		var out := p
		for axis in 2:
			if t[axis] <= size[axis]:
				out[axis] = (size[axis] - t[axis]) / 2.0  # fits: centred
			else:
				out[axis] = clampf(p[axis], size[axis] - t[axis], 0.0)
		return out

	func _node_at(screen: Vector2) -> String:
		for a in Achievements.LIST:
			var c := pan + _world(a)
			if absf(screen.x - c.x) <= NODE * 0.6 and absf(screen.y - c.y) <= NODE * 0.6:
				return a["id"]
		return ""

	## "claimed", "ready", "open" (can work on it) or "locked" (the one before isn't done).
	func state_of(id: String) -> String:
		if Game.achievement_claimed(id):
			return "claimed"
		if Game.can_claim(id):
			return "ready"
		var a := Achievements.find(id)
		if a.has("parent") and not Game.achievement_done(a["parent"]):
			return "locked"
		return "open"

	## Where to start: something to claim, else the first one to work on.
	func start_node() -> String:
		for a in Achievements.LIST:
			if Game.can_claim(a["id"]):
				return a["id"]
		for a in Achievements.LIST:
			if state_of(a["id"]) == "open":
				return a["id"]
		return Achievements.LIST[0]["id"]

	func select(id: String) -> void:
		if id == "" or id == selected:
			return
		selected = id
		selected_changed.emit()

	func center_on(id: String, smooth: bool = true) -> void:
		var a := Achievements.find(id)
		if a.is_empty():
			return
		var target := _clamp_pan(size / 2.0 - _world(a))
		if size == Vector2.ZERO:
			# not laid out yet: try again once it is
			await get_tree().process_frame
			target = _clamp_pan(size / 2.0 - _world(a))
		if _pan_tween:
			_pan_tween.kill()
		if smooth:
			_pan_tween = create_tween()
			_pan_tween.tween_property(self, "pan", target, 0.25).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		else:
			pan = target

	## Keeps the picked one on screen (only moves when it's near an edge).
	func _show(id: String) -> void:
		var c := pan + _world(Achievements.find(id))
		var m := NODE * 1.2
		if c.x < m or c.y < m or c.x > size.x - m or c.y > size.y - m:
			center_on(id)

	func celebrate(id: String, gems: int) -> void:
		var w := _world(Achievements.find(id))
		_pops.append([w, 0.0, gems])
		for i in 18:
			var v := Vector2.from_angle(randf() * TAU) * randf_range(80, 220) + Vector2(0, -120)
			_sparks.append([w, v, 0.0, [Config.COLOR_GOLD, Config.COLOR_GEM, Color.WHITE].pick_random()])

	# --- input --------------------------------------------------------------
	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseButton:
			var mb := event as InputEventMouseButton
			if mb.button_index == MOUSE_BUTTON_LEFT:
				if mb.pressed:
					_pressing = true
					_dragging = false
					_press_at = mb.position
				elif _pressing:
					_pressing = false
					if not _dragging:
						var id := _node_at(mb.position)
						if id != "":
							if id == selected and Game.can_claim(id):
								claim_requested.emit()  # a second tap on a glowing one claims it
							select(id)
							Sfx.play("click")
				accept_event()
			elif mb.pressed and mb.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN,
					MOUSE_BUTTON_WHEEL_LEFT, MOUSE_BUTTON_WHEEL_RIGHT]:
				var step := 60.0 * maxf(mb.factor, 1.0)
				var d := Vector2.ZERO
				match mb.button_index:
					MOUSE_BUTTON_WHEEL_UP: d.y = step
					MOUSE_BUTTON_WHEEL_DOWN: d.y = -step
					MOUSE_BUTTON_WHEEL_LEFT: d.x = step
					MOUSE_BUTTON_WHEEL_RIGHT: d.x = -step
				if mb.shift_pressed:
					d = Vector2(d.y, d.x)
				_stop_tween()
				pan = _clamp_pan(pan + d)
				accept_event()
		elif event is InputEventMouseMotion:
			var mm := event as InputEventMouseMotion
			if _pressing and (_dragging or mm.position.distance_to(_press_at) > DRAG_START):
				_dragging = true
				_stop_tween()
				pan = _clamp_pan(pan + mm.relative)
			_hover = _node_at(mm.position)
			mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if _hover != "" else Control.CURSOR_ARROW
		elif event is InputEventPanGesture:
			_stop_tween()
			pan = _clamp_pan(pan - (event as InputEventPanGesture).delta * 20.0)

	func _unhandled_input(event: InputEvent) -> void:
		var dir := Vector2.ZERO
		if event.is_action_pressed("ui_left") or event.is_action_pressed("move_left"):
			dir = Vector2.LEFT
		elif event.is_action_pressed("ui_right") or event.is_action_pressed("move_right"):
			dir = Vector2.RIGHT
		elif event.is_action_pressed("ui_up") or event.is_action_pressed("move_up"):
			dir = Vector2.UP
		elif event.is_action_pressed("ui_down") or event.is_action_pressed("move_down"):
			dir = Vector2.DOWN
		elif event.is_action_pressed("ui_accept") or event.is_action_pressed("jump"):
			claim_requested.emit()
			get_viewport().set_input_as_handled()
			return
		if dir == Vector2.ZERO:
			return
		get_viewport().set_input_as_handled()
		var next := _neighbour(dir)
		if next != "":
			select(next)
			_show(next)
			Sfx.play("hover")

	## The nearest achievement in that direction (straight lines first).
	func _neighbour(dir: Vector2) -> String:
		var from: Vector2 = Achievements.find(selected).get("at", Vector2.ZERO)
		var best := ""
		var best_score := INF
		for a in Achievements.LIST:
			var d: Vector2 = a["at"] - from
			var along := d.dot(dir)
			if along <= 0.01:
				continue
			var side := absf(d.dot(Vector2(dir.y, -dir.x)))
			var score := along + side * 2.5
			if score < best_score:
				best_score = score
				best = a["id"]
		return best

	func _stop_tween() -> void:
		if _pan_tween:
			_pan_tween.kill()
			_pan_tween = null

	# --- drawing ------------------------------------------------------------
	func _draw() -> void:
		# lines first, under the squares: out from the parent, down, then in
		for a in Achievements.LIST:
			if not a.has("parent"):
				continue
			var p := Achievements.find(a["parent"])
			var from := pan + _world(p) + Vector2(NODE / 2.0, 0)
			var to := pan + _world(a) - Vector2(NODE / 2.0, 0)
			var mid := (from.x + to.x) / 2.0
			var pts := PackedVector2Array([from, Vector2(mid, from.y), Vector2(mid, to.y), to])
			var state := state_of(a["id"])
			var col := Color(Config.COLOR_MUTED, 0.35)
			if state == "claimed" or state == "ready":
				col = Config.COLOR_GOLD
			elif state == "open":
				col = Color(Config.COLOR_BONE, 0.7)
			draw_polyline(pts, Color(0, 0, 0, 0.7), 7.0)
			draw_polyline(pts, col, 3.0)
		for a in Achievements.LIST:
			_draw_node(a, pan + _world(a))
		var font := ThemeDB.fallback_font
		for p in _pops:
			var t: float = p[1]
			var text := "+%d" % p[2]
			var at: Vector2 = pan + p[0] + Vector2(0, -NODE * 0.7 - t * 50.0)
			var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x
			var alpha := clampf(1.6 - t * 1.2, 0.0, 1.0)
			draw_string_outline(font, at - Vector2(w / 2.0, 0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, 6,
				Color(0, 0, 0, alpha))
			draw_string(font, at - Vector2(w / 2.0, 0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 24,
				Color(Config.COLOR_GEM, alpha))
		for s in _sparks:
			var c: Color = s[3]
			draw_rect(Rect2(pan + s[0] - Vector2(2, 2), Vector2(4, 4)), Color(c, 1.0 - s[2] / 0.9))

	func _draw_node(a: Dictionary, c: Vector2) -> void:
		var id: String = a["id"]
		var state := state_of(id)
		var big: bool = a["gems"] >= Achievements.BIG
		var h := NODE / 2.0
		var bg := Color("1b1526")
		var border := Color(Config.COLOR_BONE, 0.55)
		match state:
			"claimed":
				bg = Color("4a3412")
				border = Config.COLOR_GOLD
			"ready":
				var pulse := 0.5 + 0.5 * sin(_time * 5.0)
				draw_circle(c, h * (1.25 + 0.15 * pulse), Color(Config.COLOR_GOLD, 0.18 + 0.18 * pulse))
				bg = Color("2c2440").lerp(Color("5a4416"), pulse)
				border = Config.COLOR_GOLD.lerp(Color.WHITE, pulse)
			"locked":
				bg = Color("0f0c16")
				border = Color(Config.COLOR_MUTED, 0.3)
		if big:
			# the big ones get a spiky frame (a square and a turned square)
			var star := PackedVector2Array()
			for i in 16:
				var rr := h * (1.22 if i % 2 == 0 else 0.98)
				star.append(c + Vector2.from_angle(i * TAU / 16.0 - PI / 2.0) * rr)
			draw_colored_polygon(star, border.darkened(0.35))
			star.append(star[0])
			draw_polyline(star, border, 2.0, true)
		var sb := StyleBoxFlat.new()
		sb.bg_color = bg
		sb.border_color = border
		sb.set_border_width_all(3)
		sb.set_corner_radius_all(10)
		sb.shadow_color = Color(0, 0, 0, 0.5)
		sb.shadow_size = 4
		draw_style_box(sb, Rect2(c - Vector2(h, h), Vector2(NODE, NODE)))
		Achievements.draw_icon(self, a["icon"], c, h * 0.68, state != "locked")
		# its name underneath, small
		var name_col := Config.COLOR_GOLD if state in ["claimed", "ready"] else \
			(Color(Config.COLOR_BONE, 0.85) if state == "open" else Color(Config.COLOR_MUTED, 0.6))
		_text(str(a["name"]), c + Vector2(0, h + 17), 12, name_col, true)
		# progress under the ones being worked on
		if state == "open":
			var target := Game.achievement_target(a)
			var f := clampf(float(Game.achievement_value(a["goal"][0])) / float(target), 0.0, 1.0)
			if f > 0.0:
				var r := Rect2(c + Vector2(-h + 6, h - 9), Vector2(NODE - 12, 4))
				draw_rect(r, Color(0, 0, 0, 0.6))
				draw_rect(Rect2(r.position, Vector2(r.size.x * f, r.size.y)), Config.COLOR_GEM)
		# badges
		var corner := c + Vector2(h - 4, -h + 4)
		match state:
			"ready":
				var bob := sin(_time * 6.0) * 2.0
				draw_circle(corner + Vector2(0, bob), 9.0, Config.COLOR_ACCENT)
				draw_circle(corner + Vector2(0, bob), 9.0, Color.WHITE, false, 1.5, true)
				_text("!", corner + Vector2(0, bob + 5), 15, Color.WHITE)
			"claimed":
				var b := c + Vector2(h - 4, h - 4)
				draw_circle(b, 9.0, Color("2f8f53"))
				draw_polyline(PackedVector2Array([b + Vector2(-4, 0), b + Vector2(-1, 3), b + Vector2(4, -3)]),
					Color.WHITE, 2.5)
			"locked":
				var l := c + Vector2(h - 4, h - 4)
				draw_arc(l + Vector2(0, -3), 4.0, PI, TAU, 8, Config.COLOR_MUTED, 2.0)
				draw_rect(Rect2(l + Vector2(-6, -3), Vector2(12, 9)), Config.COLOR_MUTED)
		if id == selected or id == _hover:
			var grow := 5.0 + (sin(_time * 4.0) * 1.5 if id == selected else 0.0)
			draw_rect(Rect2(c - Vector2(h + grow, h + grow), Vector2(NODE + grow * 2, NODE + grow * 2)),
				Color(1, 1, 1, 0.9 if id == selected else 0.4), false, 2.0)

	func _text(s: String, centre: Vector2, size: int, col: Color, outline: bool = false) -> void:
		var font := ThemeDB.fallback_font
		var w := font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
		if outline:
			draw_string_outline(font, centre - Vector2(w / 2.0, 0), s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 4,
				Color(0, 0, 0, 0.8))
		draw_string(font, centre - Vector2(w / 2.0, 0), s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)


## The selected achievement's picture in the info panel.
class BigIcon extends Control:
	var kind := ""
	var state := "open"

	func _draw() -> void:
		var c := size / 2.0
		var h := minf(size.x, size.y) / 2.0 - 4.0
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color("4a3412") if state == "claimed" else Color("1b1526")
		sb.border_color = Config.COLOR_GOLD if state in ["claimed", "ready"] else Color(Config.COLOR_BONE, 0.5)
		sb.set_border_width_all(3)
		sb.set_corner_radius_all(14)
		draw_style_box(sb, Rect2(c - Vector2(h, h), Vector2(h, h) * 2.0))
		Achievements.draw_icon(self, kind, c, h * 0.68, state != "locked")


class ProgressBarView extends Control:
	var value := 0.0

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, 0.6))
		draw_rect(Rect2(Vector2.ZERO, Vector2(size.x * clampf(value, 0.0, 1.0), size.y)),
			Config.COLOR_GOLD if value >= 1.0 else Config.COLOR_GEM)
		draw_rect(Rect2(Vector2.ZERO, size), Color(Config.COLOR_BONE, 0.4), false, 1.0)
