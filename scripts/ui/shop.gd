extends Control
## The skin shop (title screen → SHOP). Spend soul gems from the gem bag on
## skull skins. Four tabs:
##   SKINS     skins to buy, and MAKE YOUR OWN (opens the skull maker)
##   SEASONAL  each season's skins, while that season is on sale
##   PACKS     packs that give a random skin (rarer skins are harder to get)
##   BOUGHT    every skin you own, so seasonal and pack skins are never lost
##   PETS      the Pet Pack, and every pet: activate, bring, revive (scripts/pets.gd)
## The skins, seasons and packs themselves are listed in scripts/skins.gd.

const Abilities = preload("res://scripts/abilities.gd")
const UI = preload("res://scripts/ui/ui.gd")
const MenuBackground = preload("res://scripts/ui/menu_background.gd")
const Skins = preload("res://scripts/skins.gd")
const SkullArt = preload("res://scripts/skull_art.gd")
const Pets = preload("res://scripts/pets.gd")
const PetArt = preload("res://scripts/pet_art.gd")

const TABS := ["SKINS", "SEASONAL", "PACKS", "BOUGHT", "PETS"]
const PETS_TAB := 4
const TAB_HINTS := [
	"Every gem you carry into an exit portal goes in your gem bag.",
	"Seasonal skins are only here for their season. Once you buy one, it's yours for good!",
	"Open a pack to get a random skin! Already have it? You get half your gems back.",
	"All your skins, even when their season is over. Pick one to wear it!",
	"Open the Pet Pack, then pay to activate your pet. Some pets are scared of bosses!",
]
const COLUMNS := 6
const CARD := Vector2(136, 132)
const TILE := Vector2(96, 98)  # a skin inside a pack
const SHAKE_TIME := 1.3  # how long a pack shakes before it opens
## Skull pictures are redrawn this often (their looking about is slow, so 30 a second is
## plenty), and only the ones you can see: redrawing every card every frame made the
## shop so slow on the website that the music crackled.
const REDRAW_GAP := 1.0 / 30.0

var _cards: Array = []  # skin card Buttons (meta "skin" = id, "tile" = a skin in a pack)
var _bag_label: Label
var _hint: Label
var _pages: Array = []  # one Control per tab
var _tab_buttons: Array = []
var _tab := 0
var _bought_grid: GridContainer
var _pack_buttons := {}  # pack id -> its OPEN button
var _back: Button
var _time := 0.0
var _pics: Array = []  # skull pictures, redrawn while they're on screen
var _redraw_t := 0.0
var _scroll: ScrollContainer
var _warm: Array = []  # [pack skin, look] pixel paintings not made yet
var _pet_cards: Array = []  # pet card Buttons (meta "pet" = id, "" = no pet)
var _pet_id := ""  # the pet the pet window is showing

var _confirm_layer: ColorRect
var _confirm_box: VBoxContainer
var _confirm_id := ""
var _return_focus: Control

var _pack_layer: ColorRect
var _pull := {}  # the last pack opened: "pack", "id", "new", "refund"
var _pull_t := 0.0
var _revealed := false
var _reveal_title: Label
var _reveal_rarity: Label
var _reveal_name: Label
var _reveal_note: Label
var _reveal_buttons: HBoxContainer
var _reveal_spacer: Control
var _again: Button
var _wear: Button

var _maker_layer: ColorRect
var _bone_swatches: Array = []
var _eye_swatches: Array = []
var _hat_label: Label
var _fx_label: Label
var _done: Button


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(MenuBackground.new())

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 22)
	add_child(margin)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	margin.add_child(box)
	box.add_child(UI.make_title("SKIN SHOP", 50))

	var bag_row := HBoxContainer.new()
	bag_row.alignment = BoxContainer.ALIGNMENT_CENTER
	bag_row.add_theme_constant_override("separation", 8)
	box.add_child(bag_row)
	for t in TABS.size():
		var tab := UI.make_button(TABS[t], false, 128)
		tab.custom_minimum_size.y = 42
		tab.pressed.connect(_set_tab.bind(t, true))
		bag_row.add_child(tab)
		_tab_buttons.append(tab)
	var gap := Control.new()
	gap.custom_minimum_size.x = 26
	bag_row.add_child(gap)
	bag_row.add_child(_gem_icon())
	_bag_label = UI.make_label("", 24, Config.COLOR_GEM)
	bag_row.add_child(_bag_label)
	_hint = UI.make_label("", 14, Config.COLOR_MUTED)
	box.add_child(_hint)

	var scroll := ScrollContainer.new()
	_scroll = scroll
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(scroll)
	var center := CenterContainer.new()
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.add_child(center)
	var pages := VBoxContainer.new()
	center.add_child(pages)

	# SKINS: every skin without a season or a pack, then MAKE YOUR OWN
	var grid := _grid()
	pages.add_child(grid)
	_pages.append(grid)
	for s in Skins.SKINS:
		if not s.has("season") and not s.has("pack") and not s.has("team") and not s.has("bp"):
			grid.add_child(_card(s["id"]))
	grid.add_child(_card(Skins.CUSTOM_ID))

	# SEASONAL: a heading and a row of cards for each season on sale
	var seasons := HBoxContainer.new()
	seasons.add_theme_constant_override("separation", 30)
	pages.add_child(seasons)
	_pages.append(seasons)
	for season in Skins.SEASONS:
		if not season[3]:
			continue
		var group := VBoxContainer.new()
		group.add_theme_constant_override("separation", 8)
		seasons.add_child(group)
		group.add_child(UI.make_label(season[1], 22, season[2]))
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		group.add_child(row)
		for s in Skins.SKINS:
			if s.get("season", "") == season[0]:
				row.add_child(_card(s["id"]))
	if seasons.get_child_count() == 0:
		seasons.add_child(UI.make_label("No seasonal skins right now. Check back soon!", 20, Config.COLOR_MUTED))

	# PACKS: each pack with its skins and their chances, two packs to a row
	var packs := VBoxContainer.new()
	packs.add_theme_constant_override("separation", 16)
	pages.add_child(packs)
	_pages.append(packs)
	var pack_row: HBoxContainer = null
	for i in Skins.PACKS.size():
		if i % 2 == 0:
			pack_row = HBoxContainer.new()
			pack_row.alignment = BoxContainer.ALIGNMENT_CENTER
			pack_row.add_theme_constant_override("separation", 16)
			packs.add_child(pack_row)
		pack_row.add_child(_pack_panel(Skins.PACKS[i]))

	# BOUGHT: filled in by _fill_bought
	_bought_grid = _grid()
	pages.add_child(_bought_grid)
	_pages.append(_bought_grid)

	# PETS: the pet pack, then a card for every pet
	pages.add_child(_pets_page())

	var bottom := HBoxContainer.new()
	bottom.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_child(bottom)
	_back = UI.make_button("BACK", false, 180)
	_back.pressed.connect(Game.goto_title)
	bottom.add_child(_back)

	_build_confirm()
	_build_pack_layer()
	_build_maker()
	_fill_bought()
	var wearing := Skins.find(Game.skin_id)
	var start := 0
	if wearing.has("pack") or wearing.has("team") or wearing.has("bp") or (wearing.has("season") and not Skins.season_on_sale(wearing["season"])):
		start = 3
	elif wearing.has("season"):
		start = 1
	_set_tab(start, false)
	_focus_skin(Game.skin_id)
	for skin in Skins.SKINS:
		if skin.has("art"):
			for look in Skins.PixelSkins.LOOKS:
				_warm.append([skin, look])


func _process(delta: float) -> void:
	_time += delta
	# Paint one pack skin's pixel art a frame ahead of time, so opening a tab
	# doesn't paint a whole page of them at once.
	if not _warm.is_empty():
		var w: Array = _warm.pop_back()
		Skins.PixelSkins.warm(w[0], w[1])
	_redraw_t += delta
	if _redraw_t >= REDRAW_GAP:
		_redraw_t = fmod(_redraw_t, REDRAW_GAP)
		var view := _scroll.get_global_rect()
		for p in _pics:
			if not is_instance_valid(p) or not p.is_visible_in_tree():
				continue
			if _scroll.is_ancestor_of(p) and not view.intersects(p.get_global_rect()):
				continue  # scrolled out of sight
			p.queue_redraw()
	if _pack_layer.visible:
		_pull_t += delta
		if not _revealed and _pull_t >= SHAKE_TIME:
			_reveal()


func _unhandled_input(event: InputEvent) -> void:
	if _pack_layer.visible and not _revealed and (event.is_action_pressed("ui_accept") or event.is_action_pressed("jump")):
		get_viewport().set_input_as_handled()
		_pull_t = SHAKE_TIME  # skip the shaking
		return
	if not (event.is_action_pressed("pause") or event.is_action_pressed("ui_cancel")):
		return
	get_viewport().set_input_as_handled()
	if _maker_layer.visible:
		_close_maker()
	elif _pack_layer.visible:
		if _revealed:
			_close_pack()
		else:
			_pull_t = SHAKE_TIME
	elif _confirm_layer.visible:
		_close_confirm()
	else:
		Game.goto_title()


# ---------------------------------------------------------------------
#  Tabs and skin cards
# ---------------------------------------------------------------------
func _set_tab(tab: int, focus: bool) -> void:
	_tab = tab
	if tab == 3:
		_fill_bought()
	for t in _pages.size():
		(_pages[t] as Control).visible = t == tab
	_hint.text = TAB_HINTS[tab]
	if tab == PETS_TAB:
		_update_pets()
	for t in _tab_buttons.size():
		var on := t == tab
		var b: Button = _tab_buttons[t]
		b.add_theme_stylebox_override("normal", UI.style_box(Color(Config.COLOR_ACCENT, 0.9) if on else Color(0, 0, 0, 0.25),
			Config.COLOR_ACCENT if on else Color(Config.COLOR_BONE, 0.35)))
	if focus:
		(_tab_buttons[tab] as Button).grab_focus()


func _grid() -> GridContainer:
	var grid := GridContainer.new()
	grid.columns = COLUMNS
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 12)
	return grid


## A skin card: the skull drawn above its name. `tile` = the small kind shown
## inside a pack, with the skin's rarity and chance.
func _card(id: String, tile: bool = false) -> Button:
	var size := TILE if tile else CARD
	var b := UI.make_button("", false, size.x)
	b.custom_minimum_size = size
	b.add_theme_font_size_override("font_size", 11 if tile else 15)
	b.set_meta("skin", id)
	b.set_meta("tile", tile)
	b.set_meta("phase", _cards.size() * 0.9)
	for state in ["hover", "pressed", "focus"]:
		b.add_theme_stylebox_override(state, _card_style(b.get_theme_stylebox(state), tile))
	b.pressed.connect(_on_card.bind(id))
	var pic := Control.new()
	pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pic.position = Vector2(0, 2 if tile else 4)
	pic.size = Vector2(size.x, 56 if tile else 72)
	pic.draw.connect(_draw_card_skull.bind(pic, b))
	_pics.append(pic)
	b.add_child(pic)
	_cards.append(b)
	return b


## Text sits at the bottom of a card, under the skull.
func _card_style(sb: StyleBox, tile: bool = false) -> StyleBoxFlat:
	var out: StyleBoxFlat = sb.duplicate()
	out.content_margin_top = 58 if tile else 74
	out.content_margin_bottom = 5 if tile else 6
	out.content_margin_left = 3
	out.content_margin_right = 3
	return out


func _draw_card_skull(pic: Control, b: Button) -> void:
	var id: String = b.get_meta("skin")
	var tile: bool = b.get_meta("tile")
	var look := sin(_time * 1.3 + float(b.get_meta("phase"))) * 0.7
	var r := 15.5 if tile else 20.0
	var c := Vector2(pic.size.x * 0.5, 35.0 if tile else 46.0)
	var skin: Dictionary
	if id == Skins.CUSTOM_ID:
		# not bought yet: show off what the skull maker can do
		skin = Game.custom_skin if Game.owns_skin(id) else _maker_demo()
	else:
		skin = Skins.find(id)
	var r2 := Skins.preview_radius(skin, r)
	Skins.draw_skin(pic, c + Vector2(0, (r - r2) * 0.9), r2, skin, _time, look)


func _update_cards() -> void:
	_bag_label.text = "%s gems" % Game.gem_text()
	_cards = _cards.filter(func(b): return is_instance_valid(b) and not b.is_queued_for_deletion())
	for b in _cards:
		var id: String = b.get_meta("skin")
		var owned := Game.owns_skin(id)
		var wearing := id == Game.skin_id
		var bg := Color(Config.COLOR_ACCENT, 0.9) if wearing else Color(0, 0, 0, 0.25)
		var border := Config.COLOR_ACCENT if wearing else Color(Config.COLOR_BONE, 0.35)
		if b.get_meta("tile"):
			var s := Skins.find(id)
			var rarity: Array = Skins.RARITIES[s["rarity"]]
			b.text = "%s\n%s %s%%" % [s["name"], rarity[0], str(s["chance"])]
			if not wearing:
				border = Color(rarity[1], 0.85 if owned else 0.35)
			b.add_theme_stylebox_override("normal", _card_style(UI.style_box(bg, border), true))
			b.add_theme_color_override("font_color", Config.COLOR_BONE if owned else Config.COLOR_MUTED)
			(b.get_child(0) as Control).modulate = Color(1, 1, 1, 1.0 if owned else 0.4)
			continue
		var skin_name := "Make your own" if id == Skins.CUSTOM_ID else str(Skins.find(id)["name"])
		var status := ""
		if wearing:
			status = "WEARING"
		elif owned:
			status = "EDIT" if id == Skins.CUSTOM_ID else "WEAR"
		else:
			status = "%s gems" % Skins.format_gems(Skins.price(id))
		if id == Skins.CUSTOM_ID and wearing:
			status = "WEARING • EDIT"
		b.text = "%s\n%s" % [skin_name, status]
		if not owned and Game.can_afford(Skins.price(id)):
			border = Config.COLOR_GEM  # you can buy this one now
		b.add_theme_stylebox_override("normal", _card_style(UI.style_box(bg, border)))
		b.add_theme_color_override("font_color", Config.COLOR_BONE if owned or wearing
			else (Config.COLOR_GEM if Game.can_afford(Skins.price(id)) else Config.COLOR_MUTED))
	_update_pets()
	for pack_id in _pack_buttons:
		var ok := Game.can_afford(_pack_price(pack_id))
		(_pack_buttons[pack_id] as Button).add_theme_color_override("font_color", Color.WHITE if ok else Color(Config.COLOR_BONE, 0.6))


## Puts a card for every skin you own on the BOUGHT tab.
func _fill_bought() -> void:
	var focused := get_viewport().gui_get_focus_owner()
	for b in _bought_grid.get_children():
		_bought_grid.remove_child(b)
		b.queue_free()
	for id in Game.owned_skin_ids():
		_bought_grid.add_child(_card(id))
	_pics = _pics.filter(func(p): return is_instance_valid(p) and not p.is_queued_for_deletion())
	_update_cards()
	if focused != null and not is_instance_valid(focused):
		_focus_skin(Game.skin_id)


## Focuses the card for this skin on the tab that's showing (or the tab button).
func _focus_skin(id: String) -> void:
	for b in _cards:
		if is_instance_valid(b) and not b.is_queued_for_deletion() and b.get_meta("skin") == id and b.is_visible_in_tree():
			(b as Button).grab_focus()
			return
	(_tab_buttons[_tab] as Button).grab_focus()


func _on_card(id: String) -> void:
	if Game.owns_skin(id):
		Game.wear_skin(id)
		_update_cards()
		if id == Skins.CUSTOM_ID:
			_open_maker()
		else:
			Sfx.play("checkpoint")
			_show_abilities(id)
	elif Skins.price(id) >= 0:
		_open_confirm(id)


## Wearing a skin with abilities: the hint line says what they are.
func _show_abilities(id: String) -> void:
	var list: Array = Abilities.of(Skins.find(id))
	if list.is_empty():
		_hint.text = TAB_HINTS[_tab]
		return
	var slots: Dictionary = Abilities.slots(list)
	var parts := PackedStringArray()
	for a in list:
		var key: String = Abilities.KEY_NAMES[slots[a]] if slots.has(a) else str(Abilities.info(a).get("hint", ""))
		parts.append("%s (%s)" % [Abilities.info(a)["name"], key])
	_hint.text = "Powers: " + ",  ".join(parts)


# ---------------------------------------------------------------------
#  Packs
# ---------------------------------------------------------------------
func _pack_panel(pack: Dictionary) -> PanelContainer:
	var panel := PanelContainer.new()
	var sb := UI.style_box(Color(0, 0, 0, 0.3), Color(pack["color"], 0.6), 2, 12)
	for side in ["left", "right", "top", "bottom"]:
		sb.set("content_margin_" + side, 12)
	panel.add_theme_stylebox_override("panel", sb)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	panel.add_child(box)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 10)
	box.add_child(head)
	var title := UI.make_label(pack["name"], 22, pack["color"], HORIZONTAL_ALIGNMENT_LEFT)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	var open := UI.make_button("OPEN • %s gems" % Skins.format_gems(pack["price"]), true, 150)
	open.custom_minimum_size.y = 40
	open.add_theme_font_size_override("font_size", 16)
	for state in ["normal", "hover", "pressed", "focus"]:
		var st: StyleBoxFlat = open.get_theme_stylebox(state).duplicate()
		st.content_margin_left = 10
		st.content_margin_right = 10
		st.content_margin_top = 4
		st.content_margin_bottom = 4
		open.add_theme_stylebox_override(state, st)
	open.pressed.connect(_open_pack.bind(pack["id"]))
	head.add_child(open)
	_pack_buttons[pack["id"]] = open
	var skins := Skins.pack_skins(pack["id"])
	var grid := GridContainer.new()
	grid.columns = ceili(skins.size() / 2.0)
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	box.add_child(grid)
	for s in skins:
		grid.add_child(_card(s["id"], true))
	return panel


func _pack_price(pack_id: String) -> int:
	return int(Pets.PACK["price"]) if pack_id == Pets.PACK["id"] else int(Skins.find_pack(pack_id)["price"])


func _open_pack(pack_id: String) -> void:
	var is_pet: bool = pack_id == Pets.PACK["id"]
	var pack: Dictionary = Pets.PACK if is_pet else Skins.find_pack(pack_id)
	if not Game.can_afford(pack["price"]):
		_return_focus = _pack_buttons[pack_id]
		_show_need(pack["name"], pack["price"])
		return
	_pull = Game.open_pet_pack() if is_pet else Game.open_pack(pack_id)
	_pull["pack"] = pack_id
	_pull["pet"] = is_pet
	_pull_t = 0.0
	_revealed = false
	_reveal_title.text = pack["name"]
	for l in [_reveal_rarity, _reveal_name]:
		(l as Label).modulate.a = 0.0
	_reveal_note.text = "Tap to open it!"
	_reveal_note.add_theme_color_override("font_color", Config.COLOR_MUTED)
	_reveal_buttons.visible = false
	_reveal_spacer.visible = true
	_pack_layer.visible = true
	_update_cards()
	Sfx.play("cast")


func _reveal() -> void:
	_revealed = true
	if _pull.get("pet", false):
		_reveal_pet()
		return
	_wear.text = "WEAR IT"
	var s := Skins.find(_pull["id"])
	var rarity: Array = Skins.RARITIES[s["rarity"]]
	_reveal_rarity.text = rarity[0].to_upper() + "!"
	_reveal_rarity.add_theme_color_override("font_color", rarity[1])
	_reveal_name.text = s["name"]
	if s.has("power"):
		_reveal_note.text = ("NEW! " if _pull["new"] else "") + "Its power: " + str(Abilities.info(s["power"])["how"])
		if not _pull["new"]:
			_reveal_note.text += "\nYou already have it, so you get %s gems back." % Skins.format_gems(_pull["refund"])
		_reveal_note.add_theme_color_override("font_color", Config.COLOR_GOLD)
	elif _pull["new"]:
		_reveal_note.text = "NEW! It's on your BOUGHT tab."
		_reveal_note.add_theme_color_override("font_color", Config.COLOR_GEM)
	else:
		_reveal_note.text = "You already have it, so you get %s gems back." % Skins.format_gems(_pull["refund"])
		_reveal_note.add_theme_color_override("font_color", Config.COLOR_MUTED)
	for l in [_reveal_rarity, _reveal_name, _reveal_note]:
		(l as Label).modulate.a = 1.0
	_reveal_spacer.visible = false
	_reveal_buttons.visible = true
	var price: int = Skins.find_pack(_pull["pack"])["price"]
	_again.text = "OPEN ANOTHER" if Game.can_afford(price) else "NEED %s" % Skins.format_gems(price)
	_again.disabled = not Game.can_afford(price)
	_wear.disabled = Game.skin_id == _pull["id"]
	_wear.text = "WEARING" if _wear.disabled else "WEAR IT"
	_update_cards()
	if s["rarity"] in ["rare", "epic", "legendary"]:
		Sfx.play("win")
	else:
		Sfx.play("checkpoint")
	if not _wear.disabled:
		_wear.grab_focus()
	elif not _again.disabled:
		_again.grab_focus()
	else:
		(_reveal_buttons.get_child(2) as Button).grab_focus()


## The pet pack opened: what came out.
func _reveal_pet() -> void:
	var id: String = _pull["id"]
	var pet := Pets.find(id)
	_reveal_rarity.text = Pets.rarity_name(id).to_upper() + "!"
	_reveal_rarity.add_theme_color_override("font_color", Pets.rarity_color(id))
	_reveal_name.text = pet["name"]
	if _pull["new"]:
		_reveal_note.text = "NEW PET! Activate it for %s gems." % Skins.format_gems(pet["cost"])
		_reveal_note.add_theme_color_override("font_color", Config.COLOR_GEM)
	else:
		_reveal_note.text = "You already got it, so you get %s gems back." % Skins.format_gems(_pull["refund"])
		_reveal_note.add_theme_color_override("font_color", Config.COLOR_MUTED)
	for l in [_reveal_rarity, _reveal_name, _reveal_note]:
		(l as Label).modulate.a = 1.0
	_reveal_spacer.visible = false
	_reveal_buttons.visible = true
	var price: int = Pets.PACK["price"]
	_again.text = "OPEN ANOTHER" if Game.can_afford(price) else "NEED %s" % Skins.format_gems(price)
	_again.disabled = not Game.can_afford(price)
	_wear.disabled = false
	_wear.text = "SEE IT"
	_update_cards()
	Sfx.play("win" if pet["rarity"] in ["rare", "epic", "legendary"] else "checkpoint")
	_wear.grab_focus()


func _close_pack() -> void:
	_pack_layer.visible = false
	(_pack_buttons[_pull.get("pack", Skins.PACKS[0]["id"])] as Button).grab_focus()


func _build_pack_layer() -> void:
	_pack_layer = _dim_layer()
	_pack_layer.gui_input.connect(_skip_shake)
	var panel := UI.make_panel(470)
	_pack_layer.get_child(0).add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 4)
	panel.add_child(box)
	_reveal_title = UI.make_label("", 20, Config.COLOR_MUTED)
	box.add_child(_reveal_title)
	var pic := Control.new()
	pic.custom_minimum_size = Vector2(400, 170)
	pic.mouse_filter = Control.MOUSE_FILTER_STOP
	pic.gui_input.connect(_skip_shake)
	pic.draw.connect(_draw_pull.bind(pic))
	_pics.append(pic)
	box.add_child(pic)
	_reveal_rarity = UI.make_label("", 24, Config.COLOR_BONE)
	box.add_child(_reveal_rarity)
	_reveal_name = UI.make_title("", 46)
	box.add_child(_reveal_name)
	_reveal_note = UI.make_label("", 16, Config.COLOR_MUTED)
	box.add_child(_reveal_note)
	_reveal_spacer = Control.new()
	_reveal_spacer.custom_minimum_size.y = 52
	box.add_child(_reveal_spacer)
	_reveal_buttons = HBoxContainer.new()
	_reveal_buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	_reveal_buttons.add_theme_constant_override("separation", 10)
	box.add_child(_reveal_buttons)
	_wear = UI.make_button("WEAR IT", true, 130)
	_wear.pressed.connect(func():
		if _pull.get("pet", false):
			_pack_layer.visible = false
			_open_pet(_pull["id"])
			return
		Game.wear_skin(_pull["id"])
		_update_cards()
		_close_pack()
	)
	_again = UI.make_button("OPEN ANOTHER", false, 170)
	_again.pressed.connect(func(): _open_pack(_pull["pack"]))
	var ok := UI.make_button("OK", false, 90)
	ok.pressed.connect(_close_pack)
	for b in [_wear, _again, ok]:
		_reveal_buttons.add_child(b)


func _skip_shake(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and not _revealed:
		_pull_t = SHAKE_TIME


## The pack shaking, then bursting open to show the skin.
func _draw_pull(pic: Control) -> void:
	if _pull.is_empty():
		return
	var c := pic.size * 0.5 + Vector2(0, 6)
	var is_pet: bool = _pull.get("pet", false)
	var pack: Dictionary = Pets.PACK if is_pet else Skins.find_pack(_pull["pack"])
	if not _revealed:
		var t := _pull_t / SHAKE_TIME
		var off := Vector2(sin(_pull_t * 53.0), cos(_pull_t * 41.0)) * t * t * 7.0
		pic.draw_set_transform(c + off, sin(_pull_t * 37.0) * 0.09 * t, Vector2.ONE * (1.0 + t * 0.08))
		_draw_pack(pic, pack)
		pic.draw_set_transform(Vector2.ZERO)
		return
	var dt := _pull_t - SHAKE_TIME
	var s: Dictionary = Pets.find(_pull["id"]) if is_pet else Skins.find(_pull["id"])
	var col: Color = Pets.rarity_color(_pull["id"]) if is_pet else Skins.RARITIES[s["rarity"]][1]
	var big: bool = s["rarity"] in ["epic", "legendary"]
	# spinning rays and a glow in the rarity's colour
	var rays := 16 if big else 10
	for i in rays:
		var a := _time * (0.5 if big else 0.3) + TAU * i / rays
		var w := 0.11
		pic.draw_colored_polygon(PackedVector2Array([c, c + Vector2(cos(a - w), sin(a - w)) * 185.0,
			c + Vector2(cos(a + w), sin(a + w)) * 185.0]), Color(col, 0.16))
	pic.draw_circle(c, 70.0, Color(col, 0.18))
	pic.draw_circle(c, 48.0, Color(col, 0.22))
	var pop := minf(1.0, dt * 5.0) * (1.0 + 0.18 * sin(minf(dt, 1.0) * 14.0) * exp(-dt * 4.0))
	if is_pet:
		if pop > 0.05:
			PetArt.draw_fit(pic, _pull["id"], c + Vector2(0, 52), 100.0 * pop, 150.0 * pop, _time)
	else:
		var r := Skins.preview_radius(s, 38.0, 1.9) * pop
		if r > 0.5:
			Skins.draw_skin(pic, c + Vector2(0, 10), r, s, _time, sin(_time * 1.3) * 0.7)
	if dt < 0.3:
		pic.draw_rect(Rect2(Vector2.ZERO, pic.size), Color(1, 1, 1, (0.3 - dt) * 2.5))


## A sealed pack: a foil packet in the pack's colour with a big "?".
func _draw_pack(pic: Control, pack: Dictionary) -> void:
	var col: Color = pack["color"]
	var w := 92.0
	var h := 124.0
	var body := Rect2(-w * 0.5, -h * 0.5, w, h)
	pic.draw_rect(body.grow(4), Color(0, 0, 0, 0.45))
	pic.draw_rect(body, col.darkened(0.25))
	pic.draw_rect(Rect2(body.position + Vector2(6, 14), Vector2(w - 12, h - 28)), col)
	pic.draw_rect(Rect2(body.position + Vector2(10, 18), Vector2(12, h - 36)), Color(1, 1, 1, 0.22))
	# crimped ends
	for end in [-1.0, 1.0]:
		var y: float = end * h * 0.5
		var pts := PackedVector2Array()
		for i in 9:
			var x := -w * 0.5 + w * i / 8.0
			pts.append(Vector2(x, y + end * (5.0 if i % 2 == 0 else 0.0)))
		pts.append(Vector2(w * 0.5, y - end * 6.0))
		pts.append(Vector2(-w * 0.5, y - end * 6.0))
		pic.draw_colored_polygon(pts, col.darkened(0.45))
	pic.draw_circle(Vector2(0, -2), 30.0, Color(0, 0, 0, 0.55))
	SkullArt.draw_skull(pic, Vector2(0, 2), 17.0, Color(0.15, 0.13, 0.2), Color(col, 0.9))
	var font := ThemeDB.fallback_font
	pic.draw_string(font, Vector2(-30, 54), "?", HORIZONTAL_ALIGNMENT_CENTER, 60, 26, Color.WHITE)


# ---------------------------------------------------------------------
#  Buying
# ---------------------------------------------------------------------
func _build_confirm() -> void:
	_confirm_layer = _dim_layer()
	var panel := UI.make_panel(420)
	_confirm_layer.get_child(0).add_child(panel)
	_confirm_box = VBoxContainer.new()
	_confirm_box.add_theme_constant_override("separation", 10)
	panel.add_child(_confirm_box)


func _open_confirm(id: String) -> void:
	_confirm_id = id
	_return_focus = null
	for c in _confirm_box.get_children():
		c.queue_free()
	var custom := id == Skins.CUSTOM_ID
	var cost := Skins.price(id)
	var skin_name := "Make your own skull!" if custom else str(Skins.find(id)["name"])
	_confirm_box.add_child(UI.make_title(skin_name, 40 if custom else 48))
	var pic := _big_skull(110.0, 34.0, func(): return Skins.find(id) if not custom else _maker_demo())
	_confirm_box.add_child(_centered(pic))
	if custom:
		_confirm_box.add_child(UI.make_label("Pick your own colours, eyes, hat and magic.", 15, Config.COLOR_MUTED))
	_confirm_box.add_child(UI.make_label("%s gems" % Skins.format_gems(cost), 22, Config.COLOR_GEM))
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 12)
	var first: Button
	if Game.can_afford(cost):
		first = UI.make_button("BUY IT!", true, 160)
		first.pressed.connect(_buy)
		row.add_child(first)
		var no := UI.make_button("NO", false, 120)
		no.pressed.connect(_close_confirm)
		row.add_child(no)
	else:
		var need := UI.make_label("You need %s more gems.\nFinish levels to fill your gem bag!"
			% Skins.format_gems(cost - Game.gem_bag), 17, Config.COLOR_ACCENT)
		_confirm_box.add_child(need)
		first = UI.make_button("OK", true, 140)
		first.pressed.connect(_close_confirm)
		row.add_child(first)
	_confirm_box.add_child(row)
	_confirm_layer.visible = true
	first.grab_focus()


func _buy() -> void:
	var id := _confirm_id
	if not Game.buy_skin(id):
		return
	Sfx.play("win")
	_confirm_layer.visible = false
	_fill_bought()
	if id == Skins.CUSTOM_ID:
		_open_maker()
	else:
		_focus_skin(id)


## "You need more gems" for something you can't buy yet.
func _show_need(what: String, cost: int) -> void:
	for c in _confirm_box.get_children():
		c.queue_free()
	_confirm_box.add_child(UI.make_title(what, 44))
	_confirm_box.add_child(UI.make_label("%s gems" % Skins.format_gems(cost), 22, Config.COLOR_GEM))
	_confirm_box.add_child(UI.make_label("You need %s more gems.\nFinish levels to fill your gem bag!"
		% Skins.format_gems(cost - Game.gem_bag), 17, Config.COLOR_ACCENT))
	var ok := UI.make_button("OK", true, 140)
	ok.pressed.connect(_close_confirm)
	_confirm_box.add_child(_centered(ok))
	_confirm_layer.visible = true
	ok.grab_focus()


func _close_confirm() -> void:
	_confirm_layer.visible = false
	_update_pets()
	if is_instance_valid(_return_focus):
		_return_focus.grab_focus()
	else:
		_focus_skin(_confirm_id)


func _maker_demo() -> Dictionary:
	var k := int(_time * 1.2)
	return {"bone": Skins.BONE_COLORS[(k * 5) % Skins.BONE_COLORS.size()],
		"eye": Skins.EYE_COLORS[(k * 3) % Skins.EYE_COLORS.size()],
		"hat": Skins.HATS[1 + k % (Skins.HATS.size() - 1)], "fx": ""}


# ---------------------------------------------------------------------
#  The skull maker (MAKE YOUR OWN)
# ---------------------------------------------------------------------
func _build_maker() -> void:
	_maker_layer = _dim_layer()
	var panel := UI.make_panel(700)
	_maker_layer.get_child(0).add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	panel.add_child(box)
	box.add_child(UI.make_title("MAKE YOUR OWN", 46))

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 22)
	box.add_child(row)
	row.add_child(_big_skull(180.0, 52.0, func(): return Game.custom_skin))

	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 12)
	grid.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(grid)

	grid.add_child(_row_label("Skull"))
	grid.add_child(_swatch_row(Skins.BONE_COLORS, "bone", _bone_swatches))
	grid.add_child(_row_label("Eyes"))
	grid.add_child(_swatch_row(Skins.EYE_COLORS, "eye", _eye_swatches))
	grid.add_child(_row_label("Hat"))
	_hat_label = UI.make_label("", 17, Config.COLOR_BONE)
	grid.add_child(_cycler(_hat_label, "hat", Skins.HATS))
	grid.add_child(_row_label("Magic"))
	_fx_label = UI.make_label("", 17, Config.COLOR_BONE)
	grid.add_child(_cycler(_fx_label, "fx", Skins.FX))

	_done = UI.make_button("DONE", true, 200)
	_done.pressed.connect(_close_maker)
	box.add_child(_centered(_done))
	_update_maker()


func _open_maker() -> void:
	_update_maker()
	_maker_layer.visible = true
	_done.grab_focus()


func _close_maker() -> void:
	_maker_layer.visible = false
	Game.wear_skin(Skins.CUSTOM_ID)  # also saves
	_fill_bought()
	_focus_skin(Skins.CUSTOM_ID)


func _update_maker() -> void:
	var skin := Game.custom_skin
	for pair in [[_bone_swatches, "bone"], [_eye_swatches, "eye"]]:
		for b in pair[0]:
			var col: Color = b.get_meta("color")
			var on: bool = col.is_equal_approx(skin[pair[1]])
			b.add_theme_stylebox_override("normal", _swatch_style(col, Config.COLOR_BONE if on else Color(0, 0, 0, 0.6), 3 if on else 2))
	_hat_label.text = Skins.HAT_NAMES[skin["hat"]]
	_fx_label.text = Skins.FX_NAMES[skin["fx"]]


func _row_label(text: String) -> Label:
	return UI.make_label(text, 17, Config.COLOR_ACCENT, HORIZONTAL_ALIGNMENT_RIGHT)


func _swatch_row(colors: Array, key: String, list: Array) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	for col in colors:
		var b := Button.new()
		b.custom_minimum_size = Vector2(30, 30)
		b.set_meta("color", col)
		b.add_theme_stylebox_override("hover", _swatch_style(col.lightened(0.15), Config.COLOR_BONE, 2))
		b.add_theme_stylebox_override("pressed", _swatch_style(col, Config.COLOR_BONE, 3))
		b.add_theme_stylebox_override("focus", _swatch_style(Color(0, 0, 0, 0), Color.WHITE, 2))
		b.pressed.connect(func():
			Game.custom_skin[key] = col
			Sfx.play("click")
			_update_maker()
		)
		b.mouse_entered.connect(func(): Sfx.play("hover"))
		row.add_child(b)
		list.append(b)
	return row


## "<  Crown  >": steps through a list of choices.
func _cycler(label: Label, key: String, choices: Array) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	label.custom_minimum_size = Vector2(170, 0)
	for step in [-1, 1]:
		var b := UI.make_button("<" if step < 0 else ">", false, 54)
		b.custom_minimum_size = Vector2(54, 40)
		for state in ["normal", "hover", "pressed", "focus"]:
			var sb: StyleBoxFlat = b.get_theme_stylebox(state).duplicate()
			sb.content_margin_left = 4
			sb.content_margin_right = 4
			sb.content_margin_top = 2
			sb.content_margin_bottom = 2
			b.add_theme_stylebox_override(state, sb)
		b.pressed.connect(func():
			var i := choices.find(Game.custom_skin[key])
			Game.custom_skin[key] = choices[posmod(i + step, choices.size())]
			_update_maker()
		)
		row.add_child(b)
		if step < 0:
			row.add_child(label)
	return row


func _swatch_style(bg: Color, border: Color, width: int) -> StyleBoxFlat:
	var sb := UI.style_box(bg, border, width, 6)
	sb.content_margin_left = 0
	sb.content_margin_right = 0
	sb.content_margin_top = 0
	sb.content_margin_bottom = 0
	return sb


# ---------------------------------------------------------------------
#  Pets (scripts/pets.gd): open the pack, activate, bring one along, revive
# ---------------------------------------------------------------------
func _pets_page() -> VBoxContainer:
	var page := VBoxContainer.new()
	page.add_theme_constant_override("separation", 10)
	_pages.append(page)
	var head := HBoxContainer.new()
	head.alignment = BoxContainer.ALIGNMENT_CENTER
	head.add_theme_constant_override("separation", 14)
	page.add_child(head)
	head.add_child(UI.make_label(Pets.PACK["name"].to_upper(), 24, Pets.PACK["color"]))
	var open := UI.make_button("OPEN • %s gems" % Skins.format_gems(Pets.PACK["price"]), true, 170)
	open.custom_minimum_size.y = 40
	open.add_theme_font_size_override("font_size", 16)
	open.pressed.connect(_open_pack.bind(Pets.PACK["id"]))
	head.add_child(open)
	_pack_buttons[Pets.PACK["id"]] = open
	var grid := _grid()
	page.add_child(grid)
	grid.add_child(_pet_card(Pets.NONE))
	for pet in Pets.PETS:
		grid.add_child(_pet_card(pet["id"]))
	return page


func _pet_card(id: String) -> Button:
	var b := UI.make_button("", false, CARD.x)
	b.custom_minimum_size = CARD
	b.add_theme_font_size_override("font_size", 14)
	b.set_meta("pet", id)
	for state in ["hover", "pressed", "focus"]:
		b.add_theme_stylebox_override(state, _card_style(b.get_theme_stylebox(state)))
	b.pressed.connect(_on_pet_card.bind(id))
	var pic := Control.new()
	pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pic.position = Vector2(0, 4)
	pic.size = Vector2(CARD.x, 72)
	pic.draw.connect(_draw_pet_card.bind(pic, b))
	_pics.append(pic)
	b.add_child(pic)
	_pet_cards.append(b)
	return b


func _draw_pet_card(pic: Control, b: Button) -> void:
	var id: String = b.get_meta("pet")
	if id == Pets.NONE:
		pic.draw_arc(Vector2(pic.size.x * 0.5, 40), 22.0, 0.0, TAU, 28, Color(Config.COLOR_BONE, 0.4), 3.0)
		pic.draw_line(Vector2(pic.size.x * 0.5 - 15, 55), Vector2(pic.size.x * 0.5 + 15, 25), Color(Config.COLOR_BONE, 0.4), 3.0)
		return
	var known: bool = Game.got_pet(id) or Pets.find(id).get("admin", false)
	var tint := Color.WHITE if known else Color(0.1, 0.08, 0.15, 0.9)  # not got yet: a mystery shadow
	PetArt.draw_fit(pic, id, Vector2(pic.size.x * 0.5, 68), 58.0, 110.0, _time, tint)
	if not known:
		pic.draw_string(ThemeDB.fallback_font, Vector2(pic.size.x * 0.5 - 20, 50), "?", HORIZONTAL_ALIGNMENT_CENTER, 40, 26,
			Color(Config.COLOR_BONE, 0.7))


func _pet_status(id: String) -> String:
	if id == Pets.NONE:
		return "BRINGING" if Game.pet_id == "" else "BRING NONE"
	var pet := Pets.find(id)
	if Game.owns_pet(id):
		if Game.pet_is_dead(id):
			return "REVIVE %s" % Skins.format_gems(pet["revive"])
		return "WITH YOU" if Game.pet_id == id else "BRING IT"
	if pet.get("admin", false):
		return "ADMINS ONLY" if not Game.is_admin() else "%s gems" % Skins.format_gems(pet["cost"])
	if Game.got_pet(id):
		return "ACTIVATE %s" % Skins.format_gems(pet["cost"])
	return "%s %s%%" % [Pets.rarity_name(id), str(pet["chance"])]


func _update_pets() -> void:
	for b in _pet_cards:
		var id: String = b.get_meta("pet")
		var on: bool = Game.pet_id == id and (id == Pets.NONE or Game.owns_pet(id))
		var title := "No pet" if id == Pets.NONE else str(Pets.find(id)["name"])
		b.text = "%s\n%s" % [title, _pet_status(id)]
		var border := Config.COLOR_ACCENT if on else Color(Config.COLOR_BONE, 0.35)
		if id != Pets.NONE and not on:
			border = Color(Pets.rarity_color(id), 0.85 if Game.owns_pet(id) else 0.45)
		b.add_theme_stylebox_override("normal", _card_style(UI.style_box(
			Color(Config.COLOR_ACCENT, 0.9) if on else Color(0, 0, 0, 0.25), border)))
		var ready_to_buy := id != Pets.NONE and not Game.owns_pet(id) and Game.pet_blocker(id) == "" \
			and Game.can_afford(Pets.find(id)["cost"])
		b.add_theme_color_override("font_color", Config.COLOR_GEM if ready_to_buy
			else (Config.COLOR_BONE if id == Pets.NONE or Game.owns_pet(id) or Game.got_pet(id) else Config.COLOR_MUTED))


func _on_pet_card(id: String) -> void:
	if id == Pets.NONE:
		Game.bring_pet("")
		Sfx.play("click")
		_update_pets()
		return
	_open_pet(id)


## The pet window: what it does, and the button to activate / bring / revive it.
func _open_pet(id: String) -> void:
	_pet_id = id
	_confirm_id = ""
	_return_focus = null
	for b in _pet_cards:
		if b.get_meta("pet") == id:
			_return_focus = b
	for c in _confirm_box.get_children():
		c.queue_free()
	var pet := Pets.find(id)
	_confirm_box.add_child(UI.make_title(pet["name"], 44))
	var rarity := Pets.rarity_name(id).to_upper()
	if pet.has("chance"):
		rarity += "  •  %s%% in the Pet Pack" % str(pet["chance"])
	else:
		rarity += "  •  ADMINS ONLY"
	_confirm_box.add_child(UI.make_label(rarity, 16, Pets.rarity_color(id)))
	var pic := Control.new()
	pic.custom_minimum_size = Vector2(240, 96)
	pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pic.draw.connect(func():
		var known: bool = Game.got_pet(id) or pet.get("admin", false)
		PetArt.draw_fit(pic, id, Vector2(pic.size.x * 0.5, pic.size.y - 4), 86.0, 200.0, _time,
			Color.WHITE if known else Color(0.1, 0.08, 0.15, 0.9))
	)
	_pics.append(pic)
	_confirm_box.add_child(_centered(pic))
	var how := UI.make_label(pet["how"], 15, Config.COLOR_BONE)
	how.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	how.custom_minimum_size.x = 380
	_confirm_box.add_child(how)
	if pet.get("scared", false):
		_confirm_box.add_child(UI.make_label("Scared of bosses: it runs off when a boss fight starts.", 14, Config.COLOR_MUTED))
	if id == "shifter" and not Game.pet_army.is_empty():
		_confirm_box.add_child(UI.make_label("Your army: %d of %d" % [Game.pet_army.size(), Pets.ARMY_MAX], 15, Color("c890ff")))
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 12)
	var first: Button
	var blocker := Game.pet_blocker(id)
	if Game.owns_pet(id) and Game.pet_is_dead(id):
		var cost: int = pet["revive"]
		_confirm_box.add_child(UI.make_label("Your %s was beaten. Revive it?" % pet["name"], 16, Config.COLOR_ACCENT))
		first = _pet_action_button("REVIVE • %s" % Skins.format_gems(cost), cost, func():
			if Game.revive_pet(id):
				Sfx.play("win")
				Game.bring_pet(id)
				_open_pet(id)
		)
		row.add_child(first)
	elif Game.owns_pet(id):
		if Game.pet_id == id:
			first = UI.make_button("LEAVE AT HOME", false, 200)
			first.pressed.connect(func():
				Game.bring_pet("")
				_close_confirm()
			)
		else:
			first = UI.make_button("BRING IT!", true, 180)
			first.pressed.connect(func():
				Game.bring_pet(id)
				Sfx.play("checkpoint")
				_close_confirm()
			)
		row.add_child(first)
		if id == "shifter" and not Game.pet_army.is_empty():
			var free := UI.make_button("SEND ARMY HOME", false, 200)
			free.pressed.connect(func():
				Game.pet_army.clear()
				Game.save_progress()
				_open_pet(id)
			)
			row.add_child(free)
	elif blocker == "":
		var cost: int = pet["cost"]
		first = _pet_action_button("ACTIVATE • %s" % Skins.format_gems(cost), cost, func():
			if Game.activate_pet(id):
				Sfx.play("win")
				_open_pet(id)
		)
		row.add_child(first)
	else:
		var why := "Only admins can have this pet." if blocker == "ADMINS ONLY" else blocker
		_confirm_box.add_child(UI.make_label(why, 16, Config.COLOR_ACCENT))
	var close := UI.make_button("OK" if first == null else "BACK", false, 120)
	close.pressed.connect(_close_confirm)
	row.add_child(close)
	_confirm_box.add_child(row)
	_confirm_layer.visible = true
	_update_cards()
	(first if first != null and not first.disabled else close).grab_focus()


## A button that spends gems, or says how many more you need.
func _pet_action_button(text: String, cost: int, action: Callable) -> Button:
	if Game.can_afford(cost):
		var b := UI.make_button(text, true, 240)
		b.pressed.connect(action)
		return b
	var need := UI.make_button("NEED %s MORE" % Skins.format_gems(cost - Game.gem_bag), false, 240)
	need.disabled = true
	return need


# ---------------------------------------------------------------------
#  Helpers
# ---------------------------------------------------------------------
## A big, gently turning skull. `get_skin` returns the skin to draw.
func _big_skull(size_px: float, r: float, get_skin: Callable) -> Control:
	var pic := Control.new()
	pic.custom_minimum_size = Vector2(size_px, size_px * 0.95)
	pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pic.draw.connect(func():
		var c := Vector2(pic.size.x * 0.5, pic.size.y * 0.58)
		Skins.draw_skin(pic, c, r, get_skin.call(), _time, sin(_time * 1.3) * 0.7)
	)
	_pics = _pics.filter(func(p): return is_instance_valid(p))
	_pics.append(pic)
	return pic


func _gem_icon() -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(22, 30)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.draw.connect(func():
		var m := Vector2(11, 15)
		c.draw_colored_polygon(PackedVector2Array([m + Vector2(0, -12), m + Vector2(9, 0), m + Vector2(0, 12), m + Vector2(-9, 0)]), Config.COLOR_GEM)
		c.draw_colored_polygon(PackedVector2Array([m + Vector2(0, -12), m + Vector2(9, 0), m]), Config.COLOR_GEM.lightened(0.5))
	)
	return c


func _dim_layer() -> ColorRect:
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.72)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.visible = false
	add_child(dim)
	dim.add_child(UI.make_center())
	return dim


func _centered(c: Control) -> CenterContainer:
	var cc := CenterContainer.new()
	cc.add_child(c)
	return cc
