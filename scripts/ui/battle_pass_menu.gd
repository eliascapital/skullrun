extends Control
## BATTLE PASS (title screen → BATTLE PASS): this month's free reward track
## (scripts/battle_pass.gd). A star bar shows how far you are; the track is a
## row of tier cards you scroll along (drag, scroll wheel, or arrow keys). A
## card you've reached glows with CLAIM; the two month skins are the big
## prizes at tiers 10 and 20. Stars come from playing (see the line at the bottom).

const UI = preload("res://scripts/ui/ui.gd")
const MenuBackground = preload("res://scripts/ui/menu_background.gd")
const BattlePass = preload("res://scripts/battle_pass.gd")
const Skins = preload("res://scripts/skins.gd")
const Pets = preload("res://scripts/pets.gd")
const PetArt = preload("res://scripts/pet_art.gd")

const CARD := Vector2(132, 214)

var _time := 0.0
var _season := ""
var _info: Dictionary
var _scroll: ScrollContainer
var _row: HBoxContainer
var _cards: Array = []  # one Button per tier
var _pics: Array = []
var _bar: StarBar
var _stars_label: Label
var _gems: Label
var _days: Label
var _claim_all: Button
var _popup: ColorRect
var _popup_pic: Control
var _popup_title: Label
var _popup_text: Label
var _popup_ok: Button
var _popup_skin := {}
var _popup_pet := ""


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(MenuBackground.new())
	if Game.check_season():
		Game.save_progress()
	_season = Game.bp_season
	_info = BattlePass.info(_season)

	var back := UI.make_button("BACK", false, 120)
	back.position = Vector2(16, 16)
	back.pressed.connect(Game.goto_title)
	add_child(back)
	_claim_all = UI.make_button("CLAIM ALL", true, 150)
	_claim_all.position = Vector2(148, 16)
	_claim_all.pressed.connect(_claim_everything)
	add_child(_claim_all)
	var title := UI.make_title("BATTLE PASS", 50)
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
	_days = UI.make_label("", 15, Config.COLOR_MUTED, HORIZONTAL_ALIGNMENT_RIGHT)
	corner.add_child(_days)

	var top := VBoxContainer.new()
	top.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	top.offset_top = 76
	top.offset_left = 40
	top.offset_right = -40
	top.add_theme_constant_override("separation", 4)
	add_child(top)
	var name := UI.make_title(str(_info["name"]).to_upper(), 30)
	name.add_theme_color_override("font_color", _info["color"])
	name.add_theme_constant_override("shadow_offset_y", 3)
	name.add_theme_constant_override("outline_size", 6)
	top.add_child(name)
	_bar = StarBar.new()
	_bar.custom_minimum_size = Vector2(0, 22)
	_bar.color = _info["color"]
	top.add_child(_bar)
	_stars_label = UI.make_label("", 16, Config.COLOR_BONE)
	top.add_child(_stars_label)

	_scroll = ScrollContainer.new()
	_scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_scroll.offset_top = 182
	_scroll.offset_bottom = -58
	_scroll.offset_left = 16
	_scroll.offset_right = -16
	_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.follow_focus = true
	add_child(_scroll)
	var center := CenterContainer.new()
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.add_child(center)
	_row = HBoxContainer.new()
	_row.add_theme_constant_override("separation", 10)
	center.add_child(_row)
	for t in BattlePass.tier_count():
		_row.add_child(_card(t))

	var how := UI.make_label("Earn stars: finish levels (better rank = more stars)  •  first level of the day +%d  •  daily spin  •  HORDE waves  •  IRON HEART  •  races" \
		% BattlePass.STAR_DAY_BONUS, 14, Config.COLOR_MUTED)
	how.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	how.offset_top = -50
	how.offset_bottom = -28
	add_child(how)
	var note := UI.make_label("A new pass with new skins every month! Rewards you reach but don't claim are given to you when the month ends.",
		12, Color(Config.COLOR_MUTED, 0.75))
	note.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	note.offset_top = -28
	note.offset_bottom = -8
	add_child(note)

	_build_popup()
	_refresh()
	# start at the first tier still to claim (or the one you're working on)
	var focus := mini(BattlePass.tiers_reached(Game.bp_stars), BattlePass.tier_count() - 1)
	for t in BattlePass.tier_count():
		if Game.season_tier_ready(t):
			focus = t
			break
	_cards[focus].grab_focus()
	await get_tree().process_frame
	_scroll.scroll_horizontal = maxi(0, int(_cards[focus].position.x - _scroll.size.x * 0.5 + CARD.x * 0.5))


func _process(delta: float) -> void:
	_time += delta
	for p in _pics:
		p.queue_redraw()
	if _popup.visible:
		_popup_pic.queue_redraw()
	var glow := 0.5 + 0.5 * sin(_time * 4.0)
	for t in _cards.size():
		if Game.season_tier_ready(t):
			_cards[t].add_theme_color_override("font_color", Config.COLOR_GOLD.lerp(Color.WHITE, glow * 0.6))


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause") or event.is_action_pressed("ui_cancel"):
		if _popup.visible:
			_close_popup()
		else:
			Game.goto_title()
		get_viewport().set_input_as_handled()


# ---------------------------------------------------------------------
#  The tier cards
# ---------------------------------------------------------------------
func _card(t: int) -> Button:
	var b := UI.make_button("", false, CARD.x)
	b.custom_minimum_size = CARD
	b.add_theme_font_size_override("font_size", 15)
	for state in ["normal", "hover", "pressed", "focus", "disabled"]:
		var sb: StyleBoxFlat = b.get_theme_stylebox(state).duplicate()
		sb.content_margin_top = CARD.y - 34
		sb.content_margin_bottom = 8
		b.add_theme_stylebox_override(state, sb)
	b.pressed.connect(_on_card.bind(t))
	var pic := Control.new()
	pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pic.size = Vector2(CARD.x, CARD.y - 36)
	pic.draw.connect(_draw_card.bind(pic, t))
	b.add_child(pic)
	_pics.append(pic)
	_cards.append(b)
	return b


func _refresh() -> void:
	var stars := Game.bp_stars
	var reached := BattlePass.tiers_reached(stars)
	_gems.text = "%s gems" % Game.gem_text()
	var days := BattlePass.days_left()
	_days.text = "1 day left!" if days == 1 else "%d days left" % days
	if reached >= BattlePass.tier_count():
		_bar.value = 1.0
		_stars_label.text = "%d stars  •  the whole pass is done! New one next month." % stars
	else:
		var into := stars - reached * BattlePass.STARS_PER_TIER
		_bar.value = float(into) / BattlePass.STARS_PER_TIER
		_stars_label.text = "%d stars  •  tier %d of %d  •  %d more for the next reward" \
			% [stars, reached, BattlePass.tier_count(), BattlePass.STARS_PER_TIER - into]
	_bar.tiers = reached
	_bar.queue_redraw()
	for t in _cards.size():
		var b: Button = _cards[t]
		b.remove_theme_color_override("font_color")
		if t in Game.bp_claimed:
			b.text = "CLAIMED"
			b.add_theme_color_override("font_color", Config.COLOR_GEM)
		elif t < reached:
			b.text = "CLAIM!"
		else:
			b.text = "%d stars" % ((t + 1) * BattlePass.STARS_PER_TIER)
			b.add_theme_color_override("font_color", Config.COLOR_MUTED)
		var sb: StyleBoxFlat = b.get_theme_stylebox("normal")
		var big: bool = BattlePass.TIERS[t].has("skin")
		var edge: Color = _info["color"] if big else Color(Config.COLOR_ACCENT, 0.5)
		if Game.season_tier_ready(t):
			edge = Config.COLOR_GOLD
		elif t in Game.bp_claimed:
			edge = Color(Config.COLOR_GEM, 0.6)
		sb.border_color = edge
		sb.bg_color = Color(_info["color"], 0.14) if big else Color(0, 0, 0, 0.35)
	_claim_all.disabled = Game.season_claimable_count() == 0


func _draw_card(pic: Control, t: int) -> void:
	var tier: Dictionary = BattlePass.TIERS[t]
	var w := pic.size.x
	var reached := t < BattlePass.tiers_reached(Game.bp_stars)
	var claimed := t in Game.bp_claimed
	var font := ThemeDB.fallback_font
	var label_col: Color = Config.COLOR_BONE if reached else Config.COLOR_MUTED
	pic.draw_string(font, Vector2(0, 24), "TIER %d" % (t + 1), HORIZONTAL_ALIGNMENT_CENTER, w, 15,
		Config.COLOR_GOLD if reached else Config.COLOR_MUTED)
	var c := Vector2(w * 0.5, 94)
	var name := ""
	if tier.has("gems"):
		_draw_gem(pic, c, 26.0 + float(tier["gems"]) * 0.08, _time + t)
		name = "%d gems" % tier["gems"]
	elif tier.has("skin"):
		var skin := Skins.find(BattlePass.tier_skin(_season, t))
		var r := 30.0 if tier["skin"] == "top" else 26.0
		# a glow behind the month's skins
		pic.draw_circle(c, r * 1.9, Color(_info["color"], 0.10 + 0.05 * sin(_time * 3.0)))
		Skins.draw_skin(pic, c + Vector2(0, 8), r, skin, _time, sin(_time * 1.3 + t) * 0.7)
		name = str(skin.get("name", ""))
	elif tier.get("pack", "") == "pet":
		_draw_box(pic, c, Pets.PACK["color"], "PET")
		name = "Pet Pack"
	else:
		_draw_box(pic, c, Config.COLOR_GOLD, "SKIN")
		name = "Skin Pack"
	pic.draw_string(font, Vector2(4, 162), name, HORIZONTAL_ALIGNMENT_CENTER, w - 8, 15, label_col)
	if claimed:
		# a tick in the corner
		pic.draw_polyline(PackedVector2Array([Vector2(w - 30, 18), Vector2(w - 22, 26), Vector2(w - 10, 10)]),
			Config.COLOR_GEM, 4.0)
	elif not reached:
		_draw_lock(pic, Vector2(w - 20, 18))


## A soul gem (a diamond with a shine).
func _draw_gem(ci: CanvasItem, c: Vector2, s: float, time: float) -> void:
	var bob := sin(time * 2.5) * 3.0
	c.y += bob
	ci.draw_circle(c, s * 1.1, Color(Config.COLOR_GEM, 0.10))
	var pts := PackedVector2Array([c + Vector2(0, -s), c + Vector2(s * 0.75, -s * 0.2), c + Vector2(0, s),
		c + Vector2(-s * 0.75, -s * 0.2)])
	ci.draw_colored_polygon(pts, Config.COLOR_GEM.darkened(0.25))
	ci.draw_colored_polygon(PackedVector2Array([c + Vector2(0, -s), c + Vector2(s * 0.75, -s * 0.2), c + Vector2(0, -s * 0.05)]),
		Config.COLOR_GEM)
	ci.draw_colored_polygon(PackedVector2Array([c + Vector2(0, -s), c + Vector2(-s * 0.4, -s * 0.3), c + Vector2(0, -s * 0.05)]),
		Config.COLOR_GEM.lightened(0.45))


## A wrapped pack box with a word on it.
func _draw_box(ci: CanvasItem, c: Vector2, col: Color, word: String) -> void:
	var wob := sin(_time * 3.0) * 0.05
	var w := 64.0
	var h := 60.0
	var r := Rect2(c.x - w * 0.5, c.y - h * 0.5 + 6, w, h)
	ci.draw_set_transform(c, wob, Vector2.ONE)
	r.position -= c
	ci.draw_rect(r, col.darkened(0.25))
	ci.draw_rect(Rect2(r.position.x - 4, r.position.y - 12, w + 8, 16), col)
	ci.draw_rect(Rect2(-6, r.position.y - 12, 12, h + 12), Config.COLOR_ACCENT)
	ci.draw_string(ThemeDB.fallback_font, Vector2(r.position.x, r.position.y + h - 10), word,
		HORIZONTAL_ALIGNMENT_CENTER, w, 14, Color.WHITE)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_lock(ci: CanvasItem, c: Vector2) -> void:
	var col := Color(Config.COLOR_MUTED, 0.8)
	ci.draw_arc(c + Vector2(0, -3), 5.5, PI, TAU, 10, col, 2.5)
	ci.draw_rect(Rect2(c.x - 8, c.y - 3, 16, 12), col)


# ---------------------------------------------------------------------
#  Claiming
# ---------------------------------------------------------------------
func _on_card(t: int) -> void:
	if not Game.season_tier_ready(t):
		var tier: Dictionary = BattlePass.TIERS[t]
		if tier.has("skin") and not t in Game.bp_claimed:
			# show off the skin you're playing for
			_show_popup("TIER %d" % (t + 1), Skins.find(BattlePass.tier_skin(_season, t)), "",
				"Get %d stars this month to win it!\nYou can only get it from this pass." % ((t + 1) * BattlePass.STARS_PER_TIER))
		return
	var got := Game.claim_season_tier(t)
	_refresh()
	_show_reward(got)


func _claim_everything() -> void:
	var gems := 0
	var last := {}
	var skins: Array = []
	for t in BattlePass.tier_count():
		if not Game.season_tier_ready(t):
			continue
		var got := Game.claim_season_tier(t)
		if got.has("gems"):
			gems += int(got["gems"])
		else:
			last = got
			if got.has("skin") or (got.has("pack") and got.get("new", false) and got["pack"] != "pet"):
				skins.append(got.get("skin", got.get("id", "")))
	_refresh()
	if last.is_empty():
		if gems > 0:
			Sfx.play("gem")
			_show_popup("+%d GEMS!" % gems, {}, "", "They're in your gem bag.")
		return
	var text := ""
	if gems > 0:
		text = "+%d gems too!" % gems
	_show_reward(last, text)


func _show_reward(got: Dictionary, extra: String = "") -> void:
	if got.is_empty():
		return
	Sfx.play("unlock")
	var more := ("\n" + extra) if extra != "" else ""
	if got.has("gems"):
		Sfx.play("gem")
		_show_popup("+%d GEMS!" % got["gems"], {}, "", "They're in your gem bag." + more)
	elif got.has("skin"):
		var skin := Skins.find(got["skin"])
		_show_popup("NEW SKIN!", skin, "", "%s is yours for good!\nWear it from the shop's BOUGHT tab." % skin.get("name", "") + more)
	elif got.get("pack", "") == "pet":
		var pet := Pets.find(str(got.get("id", "")))
		var line := "You got a %s!" % pet.get("name", "pet") if got.get("new", false) \
			else "%s again... +%d gems back." % [pet.get("name", "A pet"), got.get("refund", 0)]
		_show_popup("PET PACK!", {}, str(got.get("id", "")), line + "\nActivate it in the shop's PETS tab." + more)
	else:
		var skin := Skins.find(str(got.get("id", "")))
		var line := "You got %s!" % skin.get("name", "") if got.get("new", false) \
			else "%s again... +%d gems back." % [skin.get("name", ""), got.get("refund", 0)]
		_show_popup("SKIN PACK!", skin, "", line + more)


# ---------------------------------------------------------------------
#  The reward popup
# ---------------------------------------------------------------------
func _build_popup() -> void:
	_popup = ColorRect.new()
	_popup.color = Color(0, 0, 0, 0.75)
	_popup.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_popup.visible = false
	add_child(_popup)
	var center := UI.make_center()
	_popup.add_child(center)
	var panel := UI.make_panel(420)
	center.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	panel.add_child(box)
	_popup_title = UI.make_title("", 40)
	box.add_child(_popup_title)
	_popup_pic = Control.new()
	_popup_pic.custom_minimum_size = Vector2(0, 150)
	_popup_pic.draw.connect(_draw_popup)
	box.add_child(_popup_pic)
	_popup_text = UI.make_label("", 17, Config.COLOR_BONE)
	_popup_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(_popup_text)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_child(row)
	_popup_ok = UI.make_button("OK", true, 160)
	_popup_ok.pressed.connect(_close_popup)
	row.add_child(_popup_ok)


func _show_popup(title: String, skin: Dictionary, pet: String, text: String) -> void:
	_popup_title.text = title
	_popup_skin = skin
	_popup_pet = pet
	_popup_text.text = text
	_popup.visible = true
	_popup_ok.grab_focus()


func _close_popup() -> void:
	_popup.visible = false
	for t in _cards.size():
		if Game.season_tier_ready(t) or t >= BattlePass.tiers_reached(Game.bp_stars):
			_cards[t].grab_focus()
			return
	_cards[-1].grab_focus()


func _draw_popup() -> void:
	var c := Vector2(_popup_pic.size.x * 0.5, 82)
	_popup_pic.draw_circle(c, 70, Color(_info["color"], 0.12 + 0.05 * sin(_time * 3.0)))
	if not _popup_skin.is_empty():
		var r := Skins.preview_radius(_popup_skin, 44.0)
		Skins.draw_skin(_popup_pic, c + Vector2(0, 8), r, _popup_skin, _time, sin(_time * 1.3) * 0.7)
	elif _popup_pet != "":
		PetArt.draw_fit(_popup_pic, _popup_pet, c + Vector2(0, 60), 110, 160, _time)
	else:
		_draw_gem(_popup_pic, c, 50.0, _time)


## The star bar: how far into the next tier you are, with the tier count.
class StarBar extends Control:
	var value := 0.0
	var tiers := 0
	var color := Color.WHITE

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		draw_rect(r, Color(0, 0, 0, 0.5))
		draw_rect(Rect2(r.position, Vector2(r.size.x * clampf(value, 0.0, 1.0), r.size.y)), color)
		draw_rect(Rect2(r.position, Vector2(r.size.x * clampf(value, 0.0, 1.0), r.size.y * 0.35)), Color(1, 1, 1, 0.2))
		draw_rect(r, Color(Config.COLOR_BONE, 0.5), false, 2.0)
