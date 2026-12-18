extends Control
## DAILY CHALLENGE (title screen, top left under ACHIEVEMENTS): today's level
## (name, theme, a little map of it, the S time, your best and your streak),
## PLAY, and the board of today's fastest times (scripts/daily.gd), with
## yesterday's winner under it.

const UI = preload("res://scripts/ui/ui.gd")
const MenuBackground = preload("res://scripts/ui/menu_background.gd")
const Skins = preload("res://scripts/skins.gd")
const LevelData = preload("res://scripts/level_data.gd")

const MONTHS := ["JAN", "FEB", "MAR", "APR", "MAY", "JUN", "JUL", "AUG", "SEP", "OCT", "NOV", "DEC"]

var _status: Label
var _info: VBoxContainer
var _board: VBoxContainer
var _map: MiniMap
var _play: Button


func _ready() -> void:
	add_child(MenuBackground.new())
	_build()
	Daily.changed.connect(_refresh)
	_refresh()
	_play.grab_focus()


func _process(_delta: float) -> void:
	_status.text = "online" if Chat.online() else "connecting..."
	_status.add_theme_color_override("font_color", Config.COLOR_GEM if Chat.online() else Config.COLOR_MUTED)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") or event.is_action_pressed("pause"):
		Game.goto_title()
		get_viewport().set_input_as_handled()


static func pretty_date(date: String) -> String:
	var parts := date.split("-")
	if parts.size() != 3:
		return date
	return "%s %d" % [MONTHS[clampi(int(parts[1]) - 1, 0, 11)], int(parts[2])]


func _build() -> void:
	var back := UI.make_button("BACK", false, 120)
	back.position = Vector2(16, 14)
	back.pressed.connect(Game.goto_title)
	add_child(back)
	var title := UI.make_title("DAILY CHALLENGE", 46)
	title.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	title.offset_top = 2
	title.grow_horizontal = Control.GROW_DIRECTION_BOTH
	add_child(title)
	_status = UI.make_label("", 14, Config.COLOR_MUTED, HORIZONTAL_ALIGNMENT_RIGHT)
	_status.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	_status.offset_left = -200
	_status.offset_right = -20
	_status.offset_top = 26
	add_child(_status)

	var left := _panel(Rect2(16, 72, 440, 452))
	var lbox := VBoxContainer.new()
	lbox.add_theme_constant_override("separation", 8)
	left.add_child(lbox)
	_info = VBoxContainer.new()
	_info.add_theme_constant_override("separation", 4)
	lbox.add_child(_info)
	_map = MiniMap.new()
	_map.custom_minimum_size = Vector2(410, 168)
	lbox.add_child(_map)
	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	lbox.add_child(spacer)
	_play = UI.make_button("PLAY", true, 300)
	_play.custom_minimum_size.y = 50
	_play.add_theme_font_size_override("font_size", 26)
	_play.pressed.connect(Daily.play)
	var c := CenterContainer.new()
	c.add_child(_play)
	lbox.add_child(c)

	var right := _panel(Rect2(472, 72, 472, 452))
	var rbox := VBoxContainer.new()
	rbox.add_theme_constant_override("separation", 4)
	right.add_child(rbox)
	rbox.add_child(UI.make_label("TODAY'S FASTEST", 20, Config.COLOR_GOLD, HORIZONTAL_ALIGNMENT_LEFT))
	_board = VBoxContainer.new()
	_board.add_theme_constant_override("separation", 2)
	rbox.add_child(_board)


func _panel(r: Rect2) -> PanelContainer:
	var p := PanelContainer.new()
	var sb := UI.style_box(Config.COLOR_PANEL, Color(Config.COLOR_GOLD, 0.45), 2, 14)
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 12
	sb.content_margin_bottom = 12
	p.add_theme_stylebox_override("panel", sb)
	p.position = r.position
	p.size = r.size
	p.custom_minimum_size = r.size
	add_child(p)
	return p


func _refresh() -> void:
	var lv := Daily.level()
	for ch in _info.get_children():
		ch.queue_free()
	_info.add_child(UI.make_label(pretty_date(Daily.today()), 15, Config.COLOR_MUTED, HORIZONTAL_ALIGNMENT_LEFT))
	_info.add_child(UI.make_label(str(lv["name"]).to_upper(), 30, Config.COLOR_BONE, HORIZONTAL_ALIGNMENT_LEFT))
	_info.add_child(UI.make_label("A brand new level, the same for everyone today!", 14, Config.COLOR_MUTED,
		HORIZONTAL_ALIGNMENT_LEFT))
	_info.add_child(_row("S rank", Game.format_time(float(lv["s_time"])), Game.rank_color("S")))
	if Daily.played_today():
		var best := Daily.best_today()
		var rank := Daily.rank_for(best)
		_info.add_child(_row("Your best", "%s   %s" % [Game.format_time(best), rank], Game.rank_color(rank)))
		_info.add_child(_row("Gems", "today's gems are in the bag!", Config.COLOR_GEM))
	else:
		_info.add_child(_row("Gems", "first finish today: soul gems + rank gems!", Config.COLOR_GEM))
	var days := Daily.current_streak()
	if days > 0:
		_info.add_child(_row("Streak", "%d day%s in a row!" % [days, "" if days == 1 else "s"], Config.COLOR_ACCENT))
	_play.text = "PLAY AGAIN" if Daily.played_today() else "PLAY"
	_map.set_text(str(lv["text"]), str(lv["theme"]))
	_fill_board()


func _row(what: String, value: String, color: Color) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	var a := UI.make_label(what, 16, Config.COLOR_MUTED, HORIZONTAL_ALIGNMENT_LEFT)
	a.custom_minimum_size.x = 90
	row.add_child(a)
	row.add_child(UI.make_label(value, 16, color, HORIZONTAL_ALIGNMENT_LEFT))
	return row


func _fill_board() -> void:
	for ch in _board.get_children():
		ch.queue_free()
	var list := Daily.board(Daily.today())
	if list.is_empty():
		var msg := "Nobody has finished yet today.\nBe the first!" if Chat.online() \
			else "Connecting to the board...\n(it needs the internet)"
		_board.add_child(UI.make_label(msg, 16, Config.COLOR_MUTED, HORIZONTAL_ALIGNMENT_LEFT))
	for i in mini(list.size(), Daily.SHOW):
		_board.add_child(_entry(i + 1, list[i]))
	var mine := Daily.my_place()
	if mine > Daily.SHOW:
		_board.add_child(UI.make_label("...", 14, Config.COLOR_MUTED, HORIZONTAL_ALIGNMENT_LEFT))
		_board.add_child(_entry(mine, list[mine - 1]))
	if list.size() > 0:
		_board.add_child(UI.make_label("%d player%s today" % [list.size(), "" if list.size() == 1 else "s"],
			13, Config.COLOR_MUTED, HORIZONTAL_ALIGNMENT_LEFT))
	var old := Daily.board(Daily.yesterday())
	if not old.is_empty():
		var gap := Control.new()
		gap.custom_minimum_size.y = 6
		_board.add_child(gap)
		_board.add_child(UI.make_label("YESTERDAY'S CHAMPION:  %s  (%s)" % [str(old[0]["name"]),
			Game.format_time(float(old[0]["t"]))], 14, Config.COLOR_GOLD, HORIZONTAL_ALIGNMENT_LEFT))


func _entry(place: int, e: Dictionary) -> Control:
	var me: bool = e["code"] == Chat.my_code
	var friend := Chat.friends.has(e["code"])
	var color := Config.COLOR_GOLD if me else Config.COLOR_GEM if friend else Config.COLOR_BONE
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	var num := UI.make_label("#%d" % place, 17, Game.rank_color("S") if place == 1 else Config.COLOR_MUTED,
		HORIZONTAL_ALIGNMENT_RIGHT)
	num.custom_minimum_size.x = 40
	row.add_child(num)
	var icon := SkullIcon.new()
	icon.skin = Skins.find(str(e.get("skin", "")))
	icon.custom_minimum_size = Vector2(26, 26)
	row.add_child(icon)
	var name := UI.make_label(str(e["name"]) + ("  (you)" if me else ""), 17, color, HORIZONTAL_ALIGNMENT_LEFT)
	name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name.clip_text = true
	row.add_child(name)
	row.add_child(UI.make_label(Game.format_time(float(e["t"])), 17, color, HORIZONTAL_ALIGNMENT_RIGHT))
	return row


## A player's skull on the board, in the skin they finished in.
class SkullIcon:
	extends Control
	var skin := {}

	func _draw() -> void:
		if skin.is_empty():
			skin = Skins.SKINS[0]
		if skin.is_empty() or skin.get("id", "") == Skins.CUSTOM_ID:
			draw_circle(size / 2.0, 9.0, Config.COLOR_BONE)
			return
		Skins.draw_skin(self, size / 2.0 + Vector2(0, 2), 9.0, skin, 0.0, 0.0)


## A tiny picture of today's level: ground, danger and the exit.
class MiniMap:
	extends Control
	const STRIPS := 3
	var _grid: Array = []
	var _colors := {}

	func set_text(text: String, theme: String) -> void:
		var path := "user://daily_preview.txt"
		var f := FileAccess.open(path, FileAccess.WRITE)
		if f == null:
			return
		f.store_string(text)
		f.close()
		_grid = LevelData.load_level(path)["grid"]
		_colors = Config.get_theme_colors(theme)
		queue_redraw()

	func _draw() -> void:
		if _grid.is_empty():
			return
		# the level is long, so it's cut into STRIPS pieces, one under the other
		var h := _grid.size()
		var w := (_grid[0] as String).length()
		var part := ceili(float(w) / STRIPS)
		var gap := 6.0
		var cell := minf(size.x / part, (size.y - gap * (STRIPS - 1)) / (h * STRIPS))
		for i in STRIPS:
			var off := Vector2((size.x - cell * part) / 2.0, i * (h * cell + gap))
			_draw_strip(off, cell, i * part, mini(w, (i + 1) * part))

	func _draw_strip(off: Vector2, cell: float, x0: int, x1: int) -> void:
		var h := _grid.size()
		draw_rect(Rect2(off, Vector2(cell * (x1 - x0), cell * h)), _colors.get("sky_bottom", Color.BLACK))
		var ground: Color = _colors.get("tile_light", Config.COLOR_BONE)
		var danger: Color = _colors.get("liquid", Config.COLOR_ACCENT)
		for y in h:
			var row: String = _grid[y]
			var run_start := -1
			for x in range(x0, x1 + 1):
				var solid := x < x1 and row[x] in "#IX?=H%m{}"
				if solid and run_start < 0:
					run_start = x
				elif not solid and run_start >= 0:
					draw_rect(Rect2(off + Vector2((run_start - x0) * cell, y * cell), Vector2((x - run_start) * cell, cell)), ground)
					run_start = -1
				if x < x1:
					var ch := row[x]
					var at := off + Vector2((x - x0) * cell, y * cell)
					if ch in "~^vF!":
						draw_rect(Rect2(at, Vector2(cell, cell)), danger)
					elif ch == "o":
						draw_rect(Rect2(at + Vector2(cell * 0.25, cell * 0.25), Vector2(cell * 0.5, cell * 0.5)), Config.COLOR_GEM)
					elif ch == "C":
						draw_rect(Rect2(at, Vector2(cell, cell)), Config.COLOR_GOLD)
					elif ch == "E" or ch == "P":
						draw_rect(Rect2(at - Vector2(0, cell), Vector2(cell * 1.5, cell * 2)),
							Config.COLOR_ACCENT if ch == "E" else Config.COLOR_BONE)
