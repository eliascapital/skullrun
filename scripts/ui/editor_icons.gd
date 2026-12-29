extends RefCounted
## Pictures of the map characters for the level editor (scripts/ui/editor.gd):
## the palette buttons, the thing being dragged and everything placed in the
## level. Creatures use the game's own drawing code, so they look just like in
## the game.
##
## Three kinds of characters:
## - TILE_CHARS are drawn by TileChunk, exactly as in the game.
## - CELL_CHARS fill their cell (spikes, lava, fake walls...): `draw_cell`.
## - everything else is an object: `draw_object`, drawn around its own origin,
##   which sits `offset(ch)` away from the centre of its cell.

const T := 32
const TileChunk = preload("res://scripts/tile_chunk.gd")
const SkullArt = preload("res://scripts/skull_art.gd")
const Skins = preload("res://scripts/skins.gd")
const Cannon = preload("res://scripts/objects/cannon.gd")
const KeyItem = preload("res://scripts/objects/key.gd")
const KeyDoor = preload("res://scripts/objects/key_door.gd")
const Witch = preload("res://scripts/objects/witch.gd")
const Snake = preload("res://scripts/objects/snake.gd")
const Olive = preload("res://scripts/objects/olive.gd")
const Troll = preload("res://scripts/objects/troll.gd")
const HorseRider = preload("res://scripts/objects/horse_rider.gd")
const Zombie = preload("res://scripts/objects/zombie.gd")
const Gremlin = preload("res://scripts/objects/gremlin.gd")
const Ben = preload("res://scripts/objects/ben.gd")
const Spider = preload("res://scripts/objects/spider.gd")
const SkeletonGuard = preload("res://scripts/objects/skeleton_guard.gd")
const FallingStalactite = preload("res://scripts/objects/falling_stalactite.gd")
const Lich = preload("res://scripts/objects/lich.gd")
const Alethea = preload("res://scripts/objects/alethea.gd")
const Jett = preload("res://scripts/objects/jett.gd")
const Alexandra = preload("res://scripts/objects/alexandra.gd")
const Reaper = preload("res://scripts/objects/reaper.gd")
const RubberDuck = preload("res://scripts/objects/rubber_duck.gd")
const WebPatch = preload("res://scripts/objects/web_patch.gd")
const SpiderEgg = preload("res://scripts/objects/spider_egg.gd")
const BlackWidow = preload("res://scripts/objects/black_widow.gd")
const KingGoliath = preload("res://scripts/objects/king_goliath.gd")
const SwitchBlocks = preload("res://scripts/objects/switch_blocks.gd")
const Lever = preload("res://scripts/objects/lever.gd")
const Cog = preload("res://scripts/objects/cog.gd")
const Watcher = preload("res://scripts/objects/watcher.gd")
const William = preload("res://scripts/objects/william.gd")
const PhantomRider = preload("res://scripts/objects/phantom_rider.gd")
const EditGod = preload("res://scripts/objects/edit_god.gd")
const GlitchBlocks = preload("res://scripts/objects/glitch_blocks.gd")
const SkeletonCommander = preload("res://scripts/objects/skeleton_commander.gd")
const WhisperingWillow = preload("res://scripts/objects/whispering_willow.gd")
const Lunox = preload("res://scripts/objects/lunox.gd")
const StarShard = preload("res://scripts/objects/star_shard.gd")
const CaptainZorb = preload("res://scripts/objects/captain_zorb.gd")
const Frostfang = preload("res://scripts/objects/frostfang.gd")
const Charlotte = preload("res://scripts/objects/charlotte.gd")
const ShadowLamp = preload("res://scripts/objects/shadow_lamp.gd")
const Shade = preload("res://scripts/objects/shade.gd")

const TILE_CHARS := "#-I=m"
const CELL_CHARS := "%?*:XH^v~FMVx{}|,"
const BOSS_CHARS := "KLAOunjp(_`\\$☾☠❄"
## Only one of each of these in a level (all the bosses count as one).
const UNIQUE_CHARS := "PEYZKLAOunjp(_`\\$☾☠❄"
const SIGN := "1"  # the palette's sign: placing it picks the next free number

## The warp portal colours (the same as level.gd's WARP_COLORS).
const WARP_COLORS := {
	"a": Color("c77dff"), "b": Color("ffd166"), "c": Color("4ff0d0"), "d": Color("ff6b6b"),
	"e": Color("ff8fd8"), "f": Color("6ba8ff"), "g": Color("ffa94d"), "h": Color("b8ff5a"),
}

## The palette, one list per tab: [map character, name, a short tip].
const TABS := [
	["BLOCKS", [
		["#", "GROUND", "Solid ground. Paint lots of it!"],
		["-", "LEDGE", "Jump up through it, stand on top."],
		["I", "ICE", "Slippery! No jumping or turning on it."],
		["X", "CRUMBLY BLOCK", "Falls apart when you stand on it."],
		["H", "CRACKED BLOCK", "A ground slam smashes it."],
		["%", "FAKE WALL", "Looks solid, but you walk right through."],
		["?", "VANISHING BLOCK", "Fades away when the skull comes close."],
		["=", "CLOUD", "A fluffy cloud you can stand on."],
		["*", "INVISIBLE BLOCK", "Solid, but nobody can see it!"],
		["{", "RED BLOCK", "Solid at the start. A lever swaps it with the blue ones."],
		["}", "BLUE BLOCK", "Solid only after you flip a lever."],
		[",", "GLITCH BLOCK", "Blinks on and off. Every glitch block blinks at the same time."],
		["M", "MOVING PLATFORM", "Moves 4 tiles right and back."],
		["V", "LIFT", "Moves 4 tiles up and back."],
	]],
	["DANGER", [
		["^", "SPIKES", "Ouch! Put them on the ground."],
		["v", "CEILING SPIKES", "Spikes that hang from a ceiling."],
		["~", "LAVA", "Deadly goo. Put ground under it."],
		["m", "HIDDEN MAGMA", "Looks like ground until you get close."],
		["F", "FLAME JET", "Blasts fire every 3 seconds."],
		["|", "SHADOW FLAME", "Shoots fire sideways out of the wall next to it, every 3 seconds."],
		["!", "STALACTITE", "Falls when you run under it. Hang it from a ceiling."],
		["T", "SKULL SPITTER", "Spits fireballs along the ground."],
		["x", "STICKY WEB", "Makes you slow, and you can't dash in it."],
		["l", "COG", "Rolls round and round the blocks it's on. Put it next to a small island!"],
	]],
	["ENEMIES", [
		["S", "SKELETON", "Walks back and forth. Stomp it!"],
		["D", "GUARD", "Stabs with his spear. Two stomps."],
		["G", "GHOST", "Floats left and right. Don't touch!"],
		["B", "BAT", "Flies up and down. Don't touch!"],
		["s", "SPIDER", "Zooms up and down through walls. Don't touch!"],
		["R", "WRAITH", "Chases you through walls!"],
		["Q", "WITCH", "Throws potions. Stomp her for a big bounce."],
		["N", "SNAKE", "Lunges when you get close."],
		["U", "OLIVE", "Charges when it sees you."],
		["t", "CAVE TROLL", "Too big to squish. Bounce on his head!"],
		["k", "HORSE RIDER", "Swings a flaming sword. Jump on the horse!"],
		["z", "ZOMBIE", "Throws its head at you!"],
		["i", "GREMLIN", "Hides until you're close, pops up under you. Jump on it!"],
		["0", "SPIDER EGG", "Jump on it before it hatches a black widow!"],
		["y", "BLACK WIDOW", "Runs after you, even up walls. Slam it twice!"],
		["\"", "WATCHER", "A floating eye that shoots shadow orbs. Jump on it for a big bounce!"],
		["'", "SHADE", "Red eyes in the dark. Chases you, but hates lamplight. Jump on it!"],
	]],
	["STUFF", [
		["P", "START", "Where the skull starts. You can move it."],
		["E", "EXIT", "Jump in to finish the level!"],
		["o", "SOUL GEM", "A shiny gem to collect."],
		["C", "CHECKPOINT", "You come back here if you fall."],
		[")", "SHADOW LAMP", "Touch it to light up the dark around it."],
		["J", "JUMP PAD", "Bounces you 8 tiles up."],
		["✦", "STAR", "Touch it in the air to get your double jump and dash back."],
		["/", "LEVER", "Run into it to swap the red and blue blocks."],
		["W", "SOUL VENT", "Wind that lifts you up."],
		[">", "CANNON", "Shoots the skull up and right."],
		["<", "CANNON", "Shoots the skull up and left."],
		["w", "RUBBER DUCK", "Put it on lava. Ride it until it bumps into something!"],
		[":", "UPSIDE DOWN", "Gravity flips in here! Touch a ceiling."],
		["+", "KEY", "Carry it to a locked door."],
		["[", "LOCKED DOOR", "Needs a key. Takes you to its other door."],
		["]", "OTHER DOOR", "Where a locked door takes you."],
		[SIGN, "SIGN", "A sign with your own words on it."],
		["a", "PORTAL", "Put two of the same colour. Walk in one, come out the other!"],
		["b", "PORTAL", "Put two of the same colour. Walk in one, come out the other!"],
		["c", "PORTAL", "Put two of the same colour. Walk in one, come out the other!"],
		["d", "PORTAL", "Put two of the same colour. Walk in one, come out the other!"],
		["e", "PORTAL", "Put two of the same colour. Walk in one, come out the other!"],
		["f", "PORTAL", "Put two of the same colour. Walk in one, come out the other!"],
		["g", "PORTAL", "Put two of the same colour. Walk in one, come out the other!"],
		["h", "PORTAL", "Put two of the same colour. Walk in one, come out the other!"],
	]],
	["BOSSES", [
		["K", "THE BONE KING", "Charges at you. Stomp him when he's dizzy. Give him walls!"],
		["L", "MORTIS THE LICH", "Casts spells, then sinks down. Stomp him then!"],
		["A", "ALETHEA THE CLOWN", "Needs a room 30 tiles wide with walls."],
		["O", "JETT THE SCARECROW", "Needs a room 30 wide with a ceiling 11 up."],
		["u", "ALEXANDRA", "The unicorn! Needs a room 30 tiles wide."],
		["n", "BEN THE ZOMBIE", "Stomp him when his head is off. Needs a room 30 wide."],
		["j", "KING GOLIATH", "The spider king! Room 30 wide, ceiling 11 up. Jump on him when he refills."],
		["p", "WILLIAM", "The Warp Demon! Room 32 wide, ceiling 12 up. Jump on his effigy when he drops it."],
		["(", "PHANTOM RIDER", "The red rider! Room 30 wide, ceiling 9 up. Jump on him when his horse throws him off."],
		["`", "THE EDIT GOD", "Turns into every boss! Room 32 wide, ceiling 12 up. Jump on him when he crashes."],
		["_", "COMMANDER", "The Skeleton Commander! Room 30 wide, ceiling 10 up. Jump on him when he's dizzy after a charge."],
		["$", "THE WILLOW", "The Whispering Willow! Room 32 wide, ceiling 12 up. Jump on her when she syphons souls."],
		["☾", "LUNOX", "The Moon Golem! Room 32 wide, ceiling 13 up. Jump on him when he sits down to recharge."],
		["☠", "CAPTAIN ZORB", "The space pirate! Room 32 wide, ceiling 12 up. Jump on him when his saucer overheats."],
		["❄", "FROSTFANG", "The Ice Dragon! Room 32 wide, ceiling 12 up. Jump on him when he freezes himself solid."],
		["\\", "CHARLOTTE", "The Music Goddess! Room 32 wide, ceiling 12 up. Jump on her when she loses her voice."],
		["Y", "REAPER CHASE", "The Reaper starts chasing you here!"],
		["Z", "CHASE END", "The Reaper stops chasing you here."],
	]],
]


static func is_tile(ch: String) -> bool:
	return ch != "" and TILE_CHARS.contains(ch)


static func is_cell(ch: String) -> bool:
	return ch != "" and CELL_CHARS.contains(ch)


## True for things that are drawn as an object (not ground or empty air).
static func is_object(ch: String) -> bool:
	return ch != "" and ch != "." and not is_tile(ch) and not is_cell(ch)


static func is_sign(ch: String) -> bool:
	return ch.length() == 1 and ch.is_valid_int() and ch != "0"


## [name, tip] for a map character.
static func describe(ch: String) -> Array:
	if is_sign(ch):
		ch = SIGN
	for tab in TABS:
		for item in tab[1]:
			if item[0] == ch:
				return [item[1], item[2]]
	return [ch, ""]


## Where an object's drawing origin sits, from the centre of its cell (the
## same spots the level puts them).
static func offset(ch: String) -> Vector2:
	match ch:
		"K", "A", "O":
			return Vector2(0, -28)
		"u":
			return Vector2(0, 16.0 - Alexandra.FEET)
		"t":
			return Vector2(0, -14)
		"k":
			return Vector2(0, -6)
		"z":
			return Vector2(0, 16.0 - Zombie.FEET)
		"i":
			return Vector2(0, 16.0 - Gremlin.FEET)
		"n":
			return Vector2(0, 16.0 - Ben.HALF_HEIGHT)
		"j":
			return Vector2(0, 16)  # his feet are on the floor
		"p":
			return Vector2(0, 16)  # the floor under him (he hovers high above it)
		"(":
			return Vector2(0, 16)  # the horse's hooves on the floor
		"`":
			return Vector2(0, 16)  # the bottom of his robe on the floor
		"_":
			return Vector2(0, 16)  # his feet on the floor
		"$":
			return Vector2(0, 16)  # her trunk on the floor
		"☾":
			return Vector2(0, 16)  # his feet on the floor
		"☠":
			return Vector2(0, 16.0 - CaptainZorb.LOW)  # his saucer, landed on the floor
		"❄":
			return Vector2(0, 16)  # his feet on the floor
		"\\":
			return Vector2(0, 16)  # her feet on the floor
		"0":
			return Vector2(0, 16.0 - SpiderEgg.RADIUS)
		"y":
			return Vector2(0, 16.0 - BlackWidow.FEET)
		"!":
			return Vector2(0, -16)
		"w":
			return Vector2(0, 16)  # its waterline is the bottom of its cell
	if is_tile(ch) or is_cell(ch):
		return Vector2(-16, -16)  # cells are drawn from their top-left corner
	return Vector2.ZERO


## Roughly the space a thing takes up, from the centre of its cell (to fit it
## into a palette button).
static func bounds(ch: String) -> Rect2:
	match ch:
		"E":
			return Rect2(-34, -66, 68, 84)
		"C":
			return Rect2(-12, -36, 26, 54)
		"S", "z":
			return Rect2(-12, -22, 24, 38)
		"i":
			return Rect2(-18, -12, 36, 28)
		"w":
			return Rect2(-56, -42, 112, 66)
		"s":
			return Rect2(-34, -24, 68, 40)
		"n":
			return Rect2(-34, -106, 68, 122)
		"j":
			return Rect2(-140, -126, 280, 142)
		"p":
			return Rect2(-84, -170, 168, 186)
		"(":
			return Rect2(-70, -130, 140, 146)
		"`":
			return Rect2(-50, -136, 100, 152)
		"_":
			return Rect2(-40, -110, 90, 126)
		"$":
			return Rect2(-100, -236, 200, 252)
		"☾":
			return Rect2(-96, -134, 192, 134)
		"☠":
			return Rect2(-64, -84, 128, 110)
		"❄":
			return Rect2(-130, -130, 260, 146)
		"\\":
			return Rect2(-40, -118, 80, 134)
		")":
			return Rect2(-10, -30, 20, 46)
		"'":
			return Rect2(-14, -16, 28, 30)
		"\"":
			return Rect2(-32, -22, 64, 40)
		"0":
			return Rect2(-14, -12, 28, 28)
		"l":
			return Rect2(-20, -20, 40, 40)
		"/":
			return Rect2(-16, -18, 32, 34)
		"y":
			return Rect2(-18, -10, 36, 24)
		"D":
			return Rect2(-22, -40, 44, 56)
		"Q":
			return Rect2(-26, -30, 52, 54)
		"N", "U":
			return Rect2(-20, -20, 40, 36)
		"t":
			return Rect2(-32, -48, 64, 64)
		"k":
			return Rect2(-42, -62, 84, 78)
		"K":
			return Rect2(-32, -84, 64, 100)
		"L":
			return Rect2(-30, -52, 60, 72)
		"A", "O":
			return Rect2(-36, -96, 72, 112)
		"u":
			return Rect2(-56, -80, 112, 96)
		"Y", "Z":
			return Rect2(-18, -44, 36, 60)
		"[", "]":
			return Rect2(-24, -44, 48, 60)
		"a", "b", "c", "d", "e", "f", "g", "h":
			return Rect2(-16, -38, 32, 54)
		"W":
			return Rect2(-14, -40, 28, 56)
		">", "<":
			return Rect2(-24, -30, 48, 46)
		"R", "G", "B":
			return Rect2(-18, -20, 36, 36)
	return Rect2(-16, -16, 32, 32)


# ---------------------------------------------------------------------
#  Cells (drawn from the cell's top-left corner, p)
# ---------------------------------------------------------------------
## Draws cell (x, y) of grid `g`. The palette passes a one-cell grid.
static func draw_cell(ci: CanvasItem, g: Array, x: int, y: int, colors: Dictionary) -> void:
	var ch := (g[y] as String)[x]
	var p := Vector2(x * T, y * T)
	var hz: Color = colors["hazard"]
	var liquid: Color = colors["liquid"]
	match ch:
		"{", "}":
			SwitchBlocks.draw_switch_block(ci, p, ch == "{", true)
		",":
			GlitchBlocks.draw_glitch_block(ci, p, true)
		"x":
			WebPatch.draw_web(ci, Rect2(p, Vector2(T, T)), x * 0.7 + y * 0.3)
		"%":
			TileChunk.draw_block(ci, g, x, y, colors, 0.55)
			_dashed_box(ci, p, Color(1, 1, 1, 0.5))
		"?":
			var glow := Color("c9b8ff")
			ci.draw_rect(Rect2(p, Vector2(T, T)), Color(glow, 0.22))
			ci.draw_rect(Rect2(p + Vector2(4, 4), Vector2(T - 8, T - 8)), Color(glow, 0.25))
			ci.draw_rect(Rect2(p + Vector2(1, 1), Vector2(T - 2, T - 2)), Color(glow, 0.8), false, 2.0)
		"*":
			ci.draw_rect(Rect2(p, Vector2(T, T)), Color(1, 1, 1, 0.06))
			_dashed_box(ci, p, Color(1, 1, 1, 0.55))
		":":
			ci.draw_rect(Rect2(p, Vector2(T, T)), Color(0.35, 0.65, 1.0, 0.28))
			ci.draw_colored_polygon(PackedVector2Array([p + Vector2(16, 7), p + Vector2(23, 16),
				p + Vector2(9, 16)]), Color(0.7, 0.85, 1.0, 0.7))
			ci.draw_rect(Rect2(p + Vector2(14, 16), Vector2(4, 9)), Color(0.7, 0.85, 1.0, 0.7))
		"X":
			var c: Color = colors["tile_light"]
			ci.draw_rect(Rect2(p + Vector2(1, 1), Vector2(T - 2, T - 2)), c.darkened(0.15))
			ci.draw_rect(Rect2(p + Vector2(1, 1), Vector2(T - 2, 4)), c.lightened(0.2))
			ci.draw_polyline(PackedVector2Array([p + Vector2(6, 8), p + Vector2(13, 16), p + Vector2(10, 26)]),
				c.darkened(0.5), 2.0)
			ci.draw_polyline(PackedVector2Array([p + Vector2(24, 6), p + Vector2(19, 15), p + Vector2(25, 25)]),
				c.darkened(0.5), 2.0)
		"H":
			var c2: Color = (colors["tile_light"] as Color).lerp(Color("8a7aa0"), 0.4)
			ci.draw_rect(Rect2(p, Vector2(T, T)), c2.darkened(0.3))
			ci.draw_rect(Rect2(p + Vector2(1, 1), Vector2(T - 2, T - 2)), c2)
			ci.draw_polyline(PackedVector2Array([p + Vector2(16, 0), p + Vector2(12, 10), p + Vector2(19, 17),
				p + Vector2(14, 32)]), c2.darkened(0.55), 2.5)
			ci.draw_line(p + Vector2(19, 17), p + Vector2(29, 21), c2.darkened(0.55), 2.0)
		"^":
			for i in 2:
				var sx := p.x + i * 16.0
				ci.draw_colored_polygon(PackedVector2Array([Vector2(sx + 1, p.y + 32), Vector2(sx + 8, p.y + 14),
					Vector2(sx + 15, p.y + 32)]), hz.darkened(0.35))
				ci.draw_colored_polygon(PackedVector2Array([Vector2(sx + 4, p.y + 32), Vector2(sx + 8, p.y + 14),
					Vector2(sx + 12, p.y + 32)]), hz)
		"v":
			for i in 2:
				var sx := p.x + i * 16.0
				ci.draw_colored_polygon(PackedVector2Array([Vector2(sx + 1, p.y), Vector2(sx + 8, p.y + 18),
					Vector2(sx + 15, p.y)]), hz.darkened(0.35))
				ci.draw_colored_polygon(PackedVector2Array([Vector2(sx + 4, p.y), Vector2(sx + 8, p.y + 18),
					Vector2(sx + 12, p.y)]), hz)
		"~":
			ci.draw_rect(Rect2(p + Vector2(0, 12), Vector2(T, 20)), liquid.darkened(0.25))
			ci.draw_rect(Rect2(p + Vector2(0, 11), Vector2(T, 3)), liquid.lightened(0.4))
			ci.draw_rect(Rect2(p + Vector2(9, 20), Vector2(4, 4)), liquid.lightened(0.5))
		"|":
			# fires away from the wall next to it, so the grate sits on that side
			var side := 1.0 if TileChunk.is_solid_cell(g, x - 1, y) or not TileChunk.is_solid_cell(g, x + 1, y) else -1.0
			var gx := p.x if side > 0.0 else p.x + T - 8.0
			ci.draw_rect(Rect2(gx, p.y, 8, T), Color("2f2a3a"))
			var bx := p.x + 8.0 if side > 0.0 else p.x + T - 8.0
			ci.draw_colored_polygon(PackedVector2Array([Vector2(bx, p.y + 8), Vector2(bx + side * 22.0, p.y + 16),
				Vector2(bx, p.y + 24)]), Color(liquid, 0.6))
			ci.draw_colored_polygon(PackedVector2Array([Vector2(bx, p.y + 12), Vector2(bx + side * 12.0, p.y + 16),
				Vector2(bx, p.y + 20)]), Color(1, 0.95, 1, 0.75))
		"F":
			var iron := Color("2f2a3a")
			ci.draw_rect(Rect2(p + Vector2(0, 22), Vector2(T, 10)), iron)
			for i in 4:
				ci.draw_rect(Rect2(p + Vector2(3 + i * 7, 24), Vector2(4, 6)), Color("ff8c2a"))
			ci.draw_colored_polygon(PackedVector2Array([p + Vector2(8, 22), p + Vector2(16, 2),
				p + Vector2(24, 22)]), Color(liquid, 0.55))
			ci.draw_colored_polygon(PackedVector2Array([p + Vector2(12, 22), p + Vector2(16, 10),
				p + Vector2(20, 22)]), Color(1, 0.95, 0.7, 0.7))
		"M", "V":
			var plank: Color = colors["platform"]
			ci.draw_rect(Rect2(p + Vector2(0, 0), Vector2(T, 12)), plank.darkened(0.3))
			ci.draw_rect(Rect2(p + Vector2(0, 0), Vector2(T, 9)), plank)
			ci.draw_rect(Rect2(p, Vector2(T, 2)), plank.lightened(0.25))
			var a := Color(1, 1, 1, 0.75)
			var m := p + Vector2(16, 22)
			if ch == "M":
				ci.draw_line(m + Vector2(-10, 0), m + Vector2(10, 0), a, 2.0)
				ci.draw_colored_polygon(PackedVector2Array([m + Vector2(14, 0), m + Vector2(8, -4), m + Vector2(8, 4)]), a)
				ci.draw_colored_polygon(PackedVector2Array([m + Vector2(-14, 0), m + Vector2(-8, -4), m + Vector2(-8, 4)]), a)
			else:
				ci.draw_line(m + Vector2(0, -6), m + Vector2(0, 8), a, 2.0)
				ci.draw_colored_polygon(PackedVector2Array([m + Vector2(0, -9), m + Vector2(-4, -3), m + Vector2(4, -3)]), a)


## Hidden magma `m` looks like ground in the game: the editor shows it glowing.
static func draw_magma_glow(ci: CanvasItem, p: Vector2) -> void:
	ci.draw_rect(Rect2(p + Vector2(3, 7), Vector2(26, 22)), Color(Color("ff5a1f"), 0.4))
	ci.draw_rect(Rect2(p + Vector2(9, 13), Vector2(14, 10)), Color(Color("ffd166"), 0.55))


static func _dashed_box(ci: CanvasItem, p: Vector2, col: Color) -> void:
	var a := p + Vector2(1, 1)
	var b := p + Vector2(T - 1, 1)
	var c := p + Vector2(T - 1, T - 1)
	var d := p + Vector2(1, T - 1)
	for pair in [[a, b], [b, c], [c, d], [d, a]]:
		ci.draw_dashed_line(pair[0], pair[1], col, 2.0, 4.0)


# ---------------------------------------------------------------------
#  Objects (drawn around their own origin)
# ---------------------------------------------------------------------
static func draw_object(ci: CanvasItem, ch: String, colors: Dictionary) -> void:
	match ch:
		"P":
			ci.draw_circle(Vector2.ZERO, 20.0, Color(Config.COLOR_GOLD, 0.15))
			Skins.draw_skin(ci, Vector2(0, 0.5), 12.5, Game.current_skin(), 0.0, 1.0)
		"E":
			_draw_exit(ci)
		"o":
			if colors.get("style", "") == "olive":
				ci.draw_circle(Vector2.ZERO, 9.0, Color("4e5a18"))
				ci.draw_circle(Vector2(-0.5, -0.5), 7.5, Color("8fa032"))
				ci.draw_circle(Vector2(5, 0), 3.0, Color("c8302a"))
			else:
				var c := Config.COLOR_GEM
				ci.draw_circle(Vector2.ZERO, 13.0, Color(c, 0.14))
				ci.draw_colored_polygon(PackedVector2Array([Vector2(0, -10), Vector2(7, 0), Vector2(0, 10),
					Vector2(-7, 0)]), c)
				ci.draw_colored_polygon(PackedVector2Array([Vector2(0, -10), Vector2(7, 0), Vector2(0, 0)]),
					c.lightened(0.5))
		"C":
			_draw_checkpoint(ci)
		"J":
			var base := Color("2a2236")
			ci.draw_rect(Rect2(-14, 12, 28, 4), base)
			ci.draw_line(Vector2(-8, 12), Vector2(8, 8), Config.COLOR_BONE, 2.0)
			ci.draw_line(Vector2(8, 8), Vector2(-8, 4), Config.COLOR_BONE, 2.0)
			ci.draw_rect(Rect2(-14, 0, 28, 5), Config.COLOR_ACCENT)
			ci.draw_rect(Rect2(-14, 0, 28, 2), Config.COLOR_ACCENT.lightened(0.35))
		"W":
			var purple := Config.COLOR_PURPLE
			ci.draw_rect(Rect2(-12, -40, 24, 50), Color(purple, 0.18))
			for i in 3:
				var x := -7.0 + i * 7.0
				ci.draw_line(Vector2(x, 6 - i * 6), Vector2(x + 3, -34 + i * 5), Color(purple.lightened(0.4), 0.7), 2.0)
			ci.draw_rect(Rect2(-14, 10, 28, 6), Color("2a2236"))
			ci.draw_rect(Rect2(-10, 8, 20, 3), purple)
		">", "<":
			var dir := 1.0 if ch == ">" else -1.0
			Cannon.draw_cannon(ci, dir, -Cannon.ANGLE if dir > 0.0 else PI + Cannon.ANGLE, 0.0, 0.0)
		"+":
			KeyItem.draw_key(ci, Vector2.ZERO, 1.0, KeyItem.GOLD)
		"[", "]":
			KeyDoor.draw_door(ci, Vector2(0, 16), 0.0, 0.0, ch == "[", KeyDoor.PAIR_COLORS[0])
		"a", "b", "c", "d", "e", "f", "g", "h":
			_draw_portal(ci, WARP_COLORS[ch])
		"S":
			_draw_skeleton(ci)
		"D":
			SkeletonGuard.draw_guard(ci, -1.0, 0.0, 0.0, 0, true, false)
		"G":
			_draw_ghost(ci)
		"B":
			_draw_bat(ci)
		"R":
			_draw_wraith(ci)
		"Q":
			Witch.draw_witch(ci, -1.0, 0.0, 0.0, Color("8cff5a"))
		"N":
			ci.draw_set_transform(Vector2(0, -4.8), 0.0, Vector2(1.3, 1.3))
			Snake.draw_snake(ci, -1.0, 0.0, 0.0, false)
			ci.draw_set_transform(Vector2.ZERO)
		"U":
			ci.draw_set_transform(Vector2(0, -3.75), 0.0, Vector2(1.25, 1.25))
			Olive.draw_olive(ci, -1.0, 0.0, false, false)
			ci.draw_set_transform(Vector2.ZERO)
		"t":
			Troll.draw_troll(ci, -1.0, 0.0, 0.0, false)
		"k":
			HorseRider.draw_rider(ci, -1.0, 0.0, 0.0, true, 0.0)
		"z":
			Zombie.draw_zombie(ci, Vector2.ZERO, -1.0, 0.0, 0, 1.0, false)
		"i":
			Gremlin.draw_gremlin(ci, Vector2.ZERO, -1.0, 0.0, 0)
		"w":
			RubberDuck.draw_duck(ci, 1.0, 0.0, 0.0)
		"s":
			Spider.draw_spider(ci, Vector2.ZERO, 0.0, 0.0)
		"l":
			Cog.draw_cog(ci, Vector2.ZERO, 0.0)
		"/":
			Lever.draw_lever(ci, Vector2.ZERO, -1.0)
		"n":
			Ben.draw_ben(ci, -1.0, 0.0, 0, true, false)
		"j":
			KingGoliath.draw_goliath(ci, -1.0, 0.0, 0.0)
		"p":
			ci.draw_set_transform(Vector2(0, -78), 0.0, Vector2(0.62, 0.62))
			William.draw_william(ci, 0.0, William.YELLOW)
			William.draw_hand(ci, Vector2(-104, 36), PI * 0.5 - 0.35, "hand", 0.0)
			William.draw_hand(ci, Vector2(104, 36), PI * 0.5 + 0.35, "hand", 0.0)
			ci.draw_set_transform(Vector2.ZERO)
		"\"":
			Watcher.draw_watcher(ci, Vector2.ZERO, Vector2(-1, 0.3), 0.0, 0.0)
		"(":
			ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2(-1, 1))
			PhantomRider.draw_phantom_rider(ci, Vector2.ZERO, 0.0)
			ci.draw_set_transform(Vector2.ZERO)
		"`":
			EditGod.draw_edit_god(ci, 0.0, 0, 0, -1.0)
		"_":
			SkeletonCommander.draw_commander(ci, Vector2.ZERO, -1.0, 0.0, -0.7, 0)
		"$":
			WhisperingWillow.draw_willow(ci, Vector2.ZERO, -1.0, 0.0, 0.0, 0.25)
		"☠":
			CaptainZorb.draw_zorb(ci, Vector2.ZERO, -1.0, 0.0)
		"✦":
			StarShard.draw_star(ci, Vector2.ZERO, 14.0, 0.0)
		"☾":
			Lunox.draw_lunox(ci, Vector2.ZERO, -1.0, 0.0)
			Lunox.draw_fist(ci, Vector2(-70, -62), -1.0, 0.0)
			Lunox.draw_fist(ci, Vector2(70, -62), 1.0, 0.0)
		"❄":
			Frostfang.draw_frostfang(ci, Vector2.ZERO, -1.0, 0.0)
		"\\":
			ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2(-1, 1))
			Charlotte.draw_charlotte(ci, Vector2.ZERO, 0.0)
			ci.draw_set_transform(Vector2.ZERO)
		")":
			ShadowLamp.draw_lamp(ci, Vector2.ZERO, 0.0, true)
		"'":
			Shade.draw_shade(ci, Vector2.ZERO, 0.0, -0.5, false)
		"0":
			SpiderEgg.draw_egg(ci, Vector2.ZERO)
		"y":
			BlackWidow.draw_widow(ci, Vector2.ZERO, -1.0, 0.0, 0.0)
		"!":
			FallingStalactite.draw_stalactite(ci, colors["tile_light"], false)
		"T":
			_draw_spitter(ci)
		"K":
			_draw_bone_king(ci)
		"L":
			Lich.draw_lich(ci, -1.0, 0.0, 1, false, false, false)
		"A":
			Alethea.draw_alethea(ci, -1.0, 0.0, 0.0, false, 0)
		"O":
			Jett.draw_jett(ci, -1.0, 0.0, 0.0, false, 0, true)
		"u":
			Alexandra.draw_unicorn(ci, Vector2.ZERO, 1.0, -1.0, 0.0, 0.0, 0, 0.0, Alexandra.RAINBOW, Alexandra.COAT)
		"Y", "Z":
			_draw_chase_flag(ci, ch == "Y")
		_:
			if is_sign(ch):
				_draw_sign(ci, ch)


static func _draw_exit(ci: CanvasItem) -> void:
	var c := Vector2(0, -14)
	for i in 5:
		ci.draw_circle(c, 50.0 - i * 8.0, Color(Config.COLOR_PURPLE, 0.03 + i * 0.015))
	var stone := Color("2a2236")
	ci.draw_rect(Rect2(-30, -52, 8, 70), stone)
	ci.draw_rect(Rect2(22, -52, 8, 70), stone)
	ci.draw_rect(Rect2(-34, -60, 68, 10), stone)
	ci.draw_rect(Rect2(-6, -66, 12, 8), Config.COLOR_ACCENT)
	ci.draw_set_transform(c, 0.0, Vector2(0.75, 1.15))
	ci.draw_circle(Vector2.ZERO, 26.0, Color("1a0b2a"))
	for i in 4:
		var r := 24.0 - i * 5.5
		ci.draw_arc(Vector2.ZERO, r, i * 1.3, i * 1.3 + PI * 1.3, 24,
			Config.COLOR_PURPLE.lerp(Config.COLOR_ACCENT, i / 4.0), 3.0)
	ci.draw_circle(Vector2.ZERO, 4.0, Config.COLOR_BONE)
	ci.draw_set_transform(Vector2.ZERO)


static func _draw_checkpoint(ci: CanvasItem) -> void:
	var wood := Color("3a2c22")
	ci.draw_rect(Rect2(-2, -30, 4, 46), wood)
	ci.draw_rect(Rect2(-12, 14, 24, 4), wood)
	ci.draw_rect(Rect2(-2, -34, 14, 3), wood)
	var lp := Vector2(10, -20)
	var frame := Color("1a1420")
	ci.draw_rect(Rect2(lp.x - 7, lp.y - 9, 14, 18), frame)
	ci.draw_circle(lp, 12.0, Color(Config.COLOR_GEM, 0.18))
	ci.draw_rect(Rect2(lp.x - 5, lp.y - 7, 10, 14), Config.COLOR_GEM.lightened(0.3))
	ci.draw_rect(Rect2(lp.x - 8, lp.y - 11, 16, 3), frame)


static func _draw_portal(ci: CanvasItem, color: Color) -> void:
	var c := Vector2(0, -10)
	ci.draw_circle(c, 30.0, Color(color, 0.08))
	ci.draw_set_transform(c, 0.0, Vector2(0.55, 1.0))
	ci.draw_circle(Vector2.ZERO, 26.0, Color(color.darkened(0.8), 0.95))
	for i in 4:
		var r := 25.0 - i * 5.5
		ci.draw_arc(Vector2.ZERO, r, i * 1.7, i * 1.7 + PI * 1.4, 24, color.lerp(Color.WHITE, i * 0.18), 3.5)
	ci.draw_arc(Vector2.ZERO, 27.0, 0.0, TAU, 40, Color(color, 0.9), 2.0)
	ci.draw_set_transform(Vector2.ZERO)


static func _draw_skeleton(ci: CanvasItem) -> void:
	var bone := Color("d9d2bf")
	var dark := Color("17121f")
	ci.draw_line(Vector2(-3, 6), Vector2(-5, 14), bone, 3.0)
	ci.draw_line(Vector2(3, 6), Vector2(5, 14), bone, 3.0)
	ci.draw_line(Vector2(0, -5), Vector2(0, 6), bone, 3.0)
	for i in 3:
		var y := -3.0 + i * 3.0
		ci.draw_line(Vector2(-6, y), Vector2(6, y), bone, 2.0)
	ci.draw_line(Vector2(-6, -4), Vector2(-12, 4), bone, 2.0)
	ci.draw_line(Vector2(6, -4), Vector2(6, 4), bone, 2.0)
	var h := Vector2(-1.5, -11)
	ci.draw_circle(h, 7.5, bone)
	ci.draw_rect(Rect2(h.x - 4.5, h.y + 3, 9, 4), bone)
	for side in [-1.0, 1.0]:
		ci.draw_circle(h + Vector2(side * 2.6 - 1.5, 0), 2.2, dark)
		ci.draw_circle(h + Vector2(side * 2.6 - 1.8, 0), 0.9, Config.COLOR_GOLD)


static func _draw_ghost(ci: CanvasItem) -> void:
	var body := Color(0.88, 0.92, 1.0, 0.75)
	ci.draw_circle(Vector2(0, -3), 12.0, body)
	var pts := PackedVector2Array([Vector2(-12, -3), Vector2(12, -3)])
	for i in 7:
		pts.append(Vector2(12.0 - i * 4.0, 12.0 + (3.0 if i % 2 == 0 else -1.0)))
	ci.draw_colored_polygon(pts, body)
	var eye := Color("1a1030")
	ci.draw_circle(Vector2(-4, -4), 2.6, eye)
	ci.draw_circle(Vector2(4, -4), 2.6, eye)
	ci.draw_circle(Vector2(0, 3), 2.5, eye)


static func _draw_bat(ci: CanvasItem) -> void:
	var c := Color("4b2a63")
	for side in [-1.0, 1.0]:
		ci.draw_colored_polygon(PackedVector2Array([
			Vector2(side * 5, -2), Vector2(side * 20, -12), Vector2(side * 16, 3),
			Vector2(side * 11, -1), Vector2(side * 7, 5)]), c)
	ci.draw_circle(Vector2.ZERO, 8.0, c.lightened(0.1))
	ci.draw_colored_polygon(PackedVector2Array([Vector2(-6, -5), Vector2(-3, -12), Vector2(-1, -6)]), c)
	ci.draw_colored_polygon(PackedVector2Array([Vector2(6, -5), Vector2(3, -12), Vector2(1, -6)]), c)
	ci.draw_circle(Vector2(-3, -1), 1.8, Config.COLOR_ACCENT)
	ci.draw_circle(Vector2(3, -1), 1.8, Config.COLOR_ACCENT)


static func _draw_wraith(ci: CanvasItem) -> void:
	var cloak := Color("1c1226")
	var edge := Color("6a4590")
	var pts := PackedVector2Array([Vector2(-11, -6), Vector2(0, -18), Vector2(11, -6)])
	for i in 6:
		pts.append(Vector2(12.0 - i * 4.8, 13.0 + (4.0 if i % 2 == 0 else 0.0)))
	ci.draw_colored_polygon(pts, edge)
	for i in pts.size():
		pts[i] = pts[i] * 0.86 + Vector2(0, -1)
	ci.draw_colored_polygon(pts, cloak)
	ci.draw_circle(Vector2(0, -6), 6.5, Color("07040a"))
	ci.draw_circle(Vector2(-2.4, -6), 1.6, Config.COLOR_GEM)
	ci.draw_circle(Vector2(2.4, -6), 1.6, Config.COLOR_GEM)
	ci.draw_line(Vector2(10, 12), Vector2(10, -14), Color("6b5040"), 2.0)
	ci.draw_arc(Vector2(4, -14), 7.0, PI, PI * 1.75, 8, Color("d8d2c4"), 2.5)


static func _draw_spitter(ci: CanvasItem) -> void:
	var stone := Color("5b5470")
	var dark := Color("2a2436")
	ci.draw_rect(Rect2(-10, 0, 20, 16), stone.darkened(0.2))
	ci.draw_rect(Rect2(-12, 12, 24, 4), dark)
	var head := Vector2(-1, -6)
	ci.draw_circle(head, 11.0, stone.lightened(0.15))
	ci.draw_rect(Rect2(head.x - 7, head.y + 3, 14, 7), stone.lightened(0.15))
	for side in [-1.0, 1.0]:
		var e := head + Vector2(side * 4.5 - 2.0, -1.0)
		ci.draw_circle(e, 3.2, dark)
		ci.draw_circle(e, 1.4, Color(Color("8cff5a"), 0.6))
	ci.draw_circle(head + Vector2(-6, 6), 3.0, dark)


static func _draw_bone_king(ci: CanvasItem) -> void:
	var bone := Color("e6dcc4")
	var cape := Color("5a1a3a")
	var gold := Config.COLOR_GOLD
	ci.draw_circle(Vector2(0, -6), 50.0, Color(Config.COLOR_ACCENT, 0.06))
	ci.draw_colored_polygon(PackedVector2Array([Vector2(-18, -14), Vector2(18, -14), Vector2(30, 36),
		Vector2(8, 30), Vector2(-4, 38), Vector2(-16, 30), Vector2(-22, 36)]), cape)
	ci.draw_line(Vector2(-9, 16), Vector2(-11, 44), bone, 7.0)
	ci.draw_line(Vector2(9, 16), Vector2(11, 44), bone, 7.0)
	ci.draw_rect(Rect2(-15, 10, 30, 9), bone)
	ci.draw_line(Vector2(0, -14), Vector2(0, 14), bone, 7.0)
	for i in 4:
		ci.draw_line(Vector2(-14, -10 + i * 6), Vector2(14, -10 + i * 6), bone, 4.0)
	ci.draw_line(Vector2(-16, -12), Vector2(-26, 12), bone, 6.0)
	ci.draw_line(Vector2(16, -12), Vector2(26, 12), bone, 6.0)
	var head := Vector2(-3, -26)
	SkullArt.draw_skull(ci, head, 15.0, bone, Config.COLOR_ACCENT)
	ci.draw_colored_polygon(PackedVector2Array([head + Vector2(-14, -10), head + Vector2(-14, -26),
		head + Vector2(-7, -18), head + Vector2(0, -30), head + Vector2(7, -18), head + Vector2(14, -26),
		head + Vector2(14, -10)]), gold)


static func _draw_chase_flag(ci: CanvasItem, start: bool) -> void:
	Reaper.draw_reaper(ci, Vector2(0, -6), 0.22, 0.0, 0.0)
	var col := Color("6bff8f") if start else Config.COLOR_ACCENT
	ci.draw_rect(Rect2(10, -40, 3, 56), Color("3a2c22"))
	ci.draw_colored_polygon(PackedVector2Array([Vector2(13, -40), Vector2(28, -34), Vector2(13, -28)]), col)


static func _draw_sign(ci: CanvasItem, num: String) -> void:
	var wood := Color("7a5a3a")
	var dark := Color("4a3420")
	ci.draw_rect(Rect2(-2, -2, 4, 18), dark)
	ci.draw_rect(Rect2(-14, -16, 28, 18), dark)
	ci.draw_rect(Rect2(-12, -14, 24, 14), wood)
	var font := ThemeDB.fallback_font
	ci.draw_string(font, Vector2(-12, -3), num, HORIZONTAL_ALIGNMENT_CENTER, 24, 13, Config.COLOR_BONE)
