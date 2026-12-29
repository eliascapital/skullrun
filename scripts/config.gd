extends Node
## =====================================================================
##  SKULLRUN — EDITABLE SETTINGS
##  Change the title-screen text and the colours here. Everything else
##  in the game reads from this file, so you only need to edit it once.
## =====================================================================

# ---------------------------------------------------------------------
#  Title screen text
# ---------------------------------------------------------------------
const GAME_TITLE := "SKULLRUN"

const TAGLINE := "ESCAPE THE CRYPT. OUTRUN THE REAPER."

# You can write several lines. Use \n for a new line.
const DESCRIPTION := "One ordinary morning, the Reaper and his army of the dead took over the world.\nNow you're a skull, locked in a tomb deep underground... but somehow still awake.\nPush open the door, run through haunted lands and escape before the Reaper notices!"

const VERSION_TEXT := "v0.1  •  made with Godot"

# ---------------------------------------------------------------------
#  Colour scheme (used by menus and the HUD)
# ---------------------------------------------------------------------
const COLOR_BG := Color("0b0a10")        # page background
const COLOR_BG_LIGHT := Color("1b1526")  # gradient / panels
const COLOR_PANEL := Color(0.07, 0.06, 0.10, 0.92)
const COLOR_BONE := Color("ece4d0")      # main text, the skull
const COLOR_ACCENT := Color("e63946")    # blood red highlights
const COLOR_ACCENT_DARK := Color("8d1b26")
const COLOR_PURPLE := Color("9d4edd")
const COLOR_MUTED := Color("8f879e")     # secondary text
const COLOR_GEM := Color("5ef2c2")       # soul gems
const COLOR_GOLD := Color("ffd166")

# ---------------------------------------------------------------------
#  Level folder. Any file named level_XX.txt in here becomes a level,
#  in number order (level_01, level_02 … level_99, level_100).
# ---------------------------------------------------------------------
const LEVELS_DIR := "res://levels"

# ---------------------------------------------------------------------
#  Level themes. Set `theme: name` at the top of a level file.
#  Add your own theme by copying one of these blocks.
# ---------------------------------------------------------------------
const THEMES := {
	"crypt": {
		"sky_top": Color("120d1c"), "sky_bottom": Color("2a2038"),
		"far": Color("1c1529"), "near": Color("251c35"),
		"tile": Color("3b3350"), "tile_dark": Color("2a2440"), "tile_light": Color("4a4163"),
		"tile_top": Color("6d5f8f"), "platform": Color("7a6450"),
		"hazard": Color("ece4d0"), "liquid": Color("7cff6b"),
		"moon": false, "scenery": "arches",
	},
	"graveyard": {
		"sky_top": Color("0a1020"), "sky_bottom": Color("23314a"),
		"far": Color("17213a"), "near": Color("1d2a3f"),
		"tile": Color("3a3a48"), "tile_dark": Color("2a2a36"), "tile_light": Color("4a4a5a"),
		"tile_top": Color("3f7a4a"), "platform": Color("6e5640"),
		"hazard": Color("d9d4c5"), "liquid": Color("7cff6b"),
		"moon": true, "scenery": "graves",
	},
	"bonecaves": {
		"sky_top": Color("120c08"), "sky_bottom": Color("2c1f16"),
		"far": Color("1e150f"), "near": Color("2a1e15"),
		"tile": Color("5a4636"), "tile_dark": Color("3f3126"), "tile_light": Color("6e5844"),
		"tile_top": Color("d8c9a8"), "platform": Color("c9b48a"),
		"hazard": Color("ece4d0"), "liquid": Color("5ef2c2"),
		"moon": false, "scenery": "stalactites",
	},
	"forge": {
		"sky_top": Color("1a0606"), "sky_bottom": Color("4a1408"),
		"far": Color("2a0a08"), "near": Color("3a0e0a"),
		"tile": Color("3a2626"), "tile_dark": Color("261818"), "tile_light": Color("4c3232"),
		"tile_top": Color("ff7b2e"), "platform": Color("6a4a3a"),
		"hazard": Color("ffd2a0"), "liquid": Color("ff5a1f"),
		"moon": false, "scenery": "chimneys",
	},
	"tower": {
		"sky_top": Color("0d0718"), "sky_bottom": Color("3a1430"),
		"far": Color("1a0e2a"), "near": Color("26123a"),
		"tile": Color("2e2440"), "tile_dark": Color("1f182e"), "tile_light": Color("3d3155"),
		"tile_top": Color("e63946"), "platform": Color("5a3d5c"),
		"hazard": Color("ece4d0"), "liquid": Color("c13cff"),
		"moon": true, "scenery": "spires",
	},
	"frost": {
		"sky_top": Color("0a1428"), "sky_bottom": Color("2b4a6a"),
		"far": Color("1a2c46"), "near": Color("223a58"),
		"tile": Color("3c4a63"), "tile_dark": Color("2a3448"), "tile_light": Color("52627e"),
		"tile_top": Color("e8f6ff"), "platform": Color("7a8aa0"),
		"hazard": Color("cfefff"), "liquid": Color("5ec8ff"),
		"moon": true, "scenery": "icepeaks",
	},
	"wells": {
		"sky_top": Color("071410"), "sky_bottom": Color("17302a"),
		"far": Color("0f221d"), "near": Color("152c25"),
		"tile": Color("2f4040"), "tile_dark": Color("1f2c2c"), "tile_light": Color("405656"),
		"tile_top": Color("6bd49a"), "platform": Color("6b5a44"),
		"hazard": Color("e6efe0"), "liquid": Color("7cff6b"),
		"moon": false, "scenery": "arches",
	},
	"ossuary": {
		"sky_top": Color("140e14"), "sky_bottom": Color("33242e"),
		"far": Color("201720"), "near": Color("2a1e28"),
		"tile": Color("6a5a4c"), "tile_dark": Color("4a3e34"), "tile_light": Color("806c5a"),
		"tile_top": Color("efe4cc"), "platform": Color("b8a27e"),
		"hazard": Color("efe4cc"), "liquid": Color("c13cff"),
		"moon": false, "scenery": "skulls",
	},
	"throne": {
		"sky_top": Color("100508"), "sky_bottom": Color("3a0c16"),
		"far": Color("220a10"), "near": Color("2e0d16"),
		"tile": Color("3a2a30"), "tile_dark": Color("281c22"), "tile_light": Color("4e3840"),
		"tile_top": Color("ffd166"), "platform": Color("7a4a3a"),
		"hazard": Color("ffe6b0"), "liquid": Color("ff3b3b"),
		"moon": true, "scenery": "pillars",
	},
	"abyss": {
		"sky_top": Color("04070f"), "sky_bottom": Color("1d1640"),
		"far": Color("0e1230"), "near": Color("151a3e"),
		"tile": Color("2b3150"), "tile_dark": Color("1c2036"), "tile_light": Color("3c446c"),
		"tile_top": Color("4ff0d0"), "platform": Color("5a6890"),
		"hazard": Color("d8f0ff"), "liquid": Color("ff4fd8"),
		"moon": false, "scenery": "islands",
	},
	"keep": {
		"sky_top": Color("06040c"), "sky_bottom": Color("1e1430"),
		"far": Color("120c1e"), "near": Color("1a1128"),
		"tile": Color("2c2636"), "tile_dark": Color("1d1926"), "tile_light": Color("3c3449"),
		"tile_top": Color("59ff8a"), "platform": Color("4a3a52"),
		"hazard": Color("d6ffe2"), "liquid": Color("59ff8a"),
		"moon": true, "scenery": "spires",
	},
	"bog": {
		"sky_top": Color("070d0c"), "sky_bottom": Color("23362a"),
		"far": Color("12201a"), "near": Color("182a20"),
		"tile": Color("38392e"), "tile_dark": Color("26271f"), "tile_light": Color("4a4b3c"),
		"tile_top": Color("a3d94a"), "platform": Color("6a5034"),
		"hazard": Color("e4ecc8"), "liquid": Color("c46bff"),
		"moon": true, "scenery": "bog",
	},
	"cauldron": {
		"sky_top": Color("0e0610"), "sky_bottom": Color("3a1224"),
		"far": Color("1e0a18"), "near": Color("2a0e1e"),
		"tile": Color("34303a"), "tile_dark": Color("232028"), "tile_light": Color("46404e"),
		"tile_top": Color("b07cff"), "platform": Color("5a3e48"),
		"hazard": Color("f0dcff"), "liquid": Color("ff4fd8"),
		"moon": false, "scenery": "cauldrons",
	},
	"circus": {
		"sky_top": Color("0c0818"), "sky_bottom": Color("3a1838"),
		"far": Color("1e1030"), "near": Color("2a1438"),
		"tile": Color("3a2c44"), "tile_dark": Color("281e30"), "tile_light": Color("4c3c58"),
		"tile_top": Color("ffd166"), "platform": Color("b0452e"),
		"hazard": Color("fff1d6"), "liquid": Color("ff5fd2"),
		"moon": true, "scenery": "tents",
	},
	"serpent": {
		"sky_top": Color("04100e"), "sky_bottom": Color("123a30"),
		"far": Color("0a2420"), "near": Color("0e2e28"),
		"tile": Color("3a4038"), "tile_dark": Color("282e28"), "tile_light": Color("4c5448"),
		"tile_top": Color("c8a040"), "platform": Color("6a5034"),
		"hazard": Color("e8e0c8"), "liquid": Color("7cff6b"),
		"moon": false, "scenery": "jungle",
	},
	# Everything is olives. The tiles are drawn as olives too ("style").
	"olive": {
		"sky_top": Color("1c2008"), "sky_bottom": Color("5a6a1c"),
		"far": Color("2e3610"), "near": Color("3a4414"),
		"tile": Color("8fa032"), "tile_dark": Color("2a300c"), "tile_light": Color("a8b848"),
		"tile_top": Color("e8d860"), "platform": Color("7a6a30"),
		"hazard": Color("d8b880"), "liquid": Color("d8c840"),
		"moon": false, "scenery": "olives", "style": "olive",
	},
	# Deep caves: falling stalactites and cave trolls (levels 36-39)
	"cave": {
		"sky_top": Color("05090e"), "sky_bottom": Color("182632"),
		"far": Color("0c1620"), "near": Color("121e2a"),
		"tile": Color("3c444e"), "tile_dark": Color("292f37"), "tile_light": Color("58626e"),
		"tile_top": Color("6ad8e8"), "platform": Color("6a5a48"),
		"hazard": Color("d8eef4"), "liquid": Color("5ec8ff"),
		"moon": false, "scenery": "crystals", "style": "stone",
	},
	# Jett the Scarecrow's pumpkin cave (level 40)
	"hollow": {
		"sky_top": Color("0c0705"), "sky_bottom": Color("3a1c0c"),
		"far": Color("201008"), "near": Color("2c160a"),
		"tile": Color("4a3e36"), "tile_dark": Color("322a24"), "tile_light": Color("62544a"),
		"tile_top": Color("ffb23e"), "platform": Color("7a5a34"),
		"hazard": Color("f4e4c8"), "liquid": Color("ff7a1f"),
		"moon": false, "scenery": "pumpkins", "style": "stone",
	},
	# The Reaper's lands: open plains where his skeleton riders patrol (levels 41-45)
	"plains": {
		"sky_top": Color("100814"), "sky_bottom": Color("4a1a26"),
		"far": Color("22101c"), "near": Color("2c1520"),
		"tile": Color("4a3c34"), "tile_dark": Color("322822"), "tile_light": Color("62524a"),
		"tile_top": Color("c9a35a"), "platform": Color("7a5a3a"),
		"hazard": Color("eee0c8"), "liquid": Color("ff5a3a"),
		"moon": true, "scenery": "fields",
	},
	# Round the Reaper's castle walls, with vanishing blocks (levels 46-50)
	"castle": {
		"sky_top": Color("0a0816"), "sky_bottom": Color("2e2446"),
		"far": Color("171226"), "near": Color("201a32"),
		"tile": Color("47445a"), "tile_dark": Color("312f40"), "tile_light": Color("5e5a74"),
		"tile_top": Color("a898e0"), "platform": Color("6a5a48"),
		"hazard": Color("e8e2f6"), "liquid": Color("b07cff"),
		"moon": true, "scenery": "ramparts",
	},
	# Under the Reaper's castle: locked doors, hidden keys and zombies (levels 51-55)
	"dungeon": {
		"sky_top": Color("060808"), "sky_bottom": Color("1a2622"),
		"far": Color("0e1614"), "near": Color("141e1b"),
		"tile": Color("3e4542"), "tile_dark": Color("2a302d"), "tile_light": Color("555e59"),
		"tile_top": Color("8fc46a"), "platform": Color("6a5038"),
		"hazard": Color("e0e6d8"), "liquid": Color("9cff3a"),
		"moon": false, "scenery": "dungeon",
	},
	# The sewers under the dungeons: gremlins and Ben the Zombie (levels 56-60)
	"sewer": {
		"sky_top": Color("05080a"), "sky_bottom": Color("16242a"),
		"far": Color("0c1518"), "near": Color("121d21"),
		"tile": Color("4a4038"), "tile_dark": Color("322a25"), "tile_light": Color("62564c"),
		"tile_top": Color("5ad8b0"), "platform": Color("5a6a6e"),
		"hazard": Color("dce8e0"), "liquid": Color("b8d83a"),
		"moon": false, "scenery": "sewer",
	},
	# The spiders' nest under the sewers: webs everywhere (levels 61-65)
	"nest": {
		"sky_top": Color("07060c"), "sky_bottom": Color("1f1a2b"),
		"far": Color("120f1a"), "near": Color("18141f"),
		"tile": Color("3e3848"), "tile_dark": Color("29242f"), "tile_light": Color("575062"),
		"tile_top": Color("d9d4e8"), "platform": Color("857868"),
		"hazard": Color("e8e4f0"), "liquid": Color("b65cff"),
		"moon": false, "scenery": "nest", "style": "web",
	},
	# The Reaper's clockworks under the spiders' nest: levers, red and blue
	# blocks and spinning cogs (levels 71-75)
	"clockwork": {
		"sky_top": Color("0b0806"), "sky_bottom": Color("2a1c12"),
		"far": Color("1a120c"), "near": Color("221810"),
		"tile": Color("4c4a50"), "tile_dark": Color("333137"), "tile_light": Color("6a6870"),
		"tile_top": Color("e0a050"), "platform": Color("8a6a3a"),
		"hazard": Color("e8e0d4"), "liquid": Color("ff8a2a"),
		"moon": false, "scenery": "clockwork", "style": "metal",
	},
	# The Warp Demon's void under the clockworks: shadow flames, watchers and
	# William the Warp Demon himself (levels 76-80)
	"void": {
		"sky_top": Color("04020a"), "sky_bottom": Color("1e1036"),
		"far": Color("130a24"), "near": Color("1a1030"),
		"tile": Color("2e2640"), "tile_dark": Color("1c1728"), "tile_light": Color("4c4064"),
		"tile_top": Color("c38cff"), "platform": Color("5e4c80"),
		"hazard": Color("ecdcff"), "liquid": Color("9a4cff"),
		"moon": false, "scenery": "void", "style": "void",
	},
	# The Edit God's world under the void (levels 81-90): a half-built world
	# made of editor tiles, blinking glitch blocks `,` and bits copied from
	# every other world.
	"glitch": {
		"sky_top": Color("060a1c"), "sky_bottom": Color("17204a"),
		"far": Color("0e1534"), "near": Color("141c40"),
		"tile": Color("22305e"), "tile_dark": Color("141d3e"), "tile_light": Color("3f58a0"),
		"tile_top": Color("5ff2ff"), "platform": Color("4a5fa8"),
		"hazard": Color("ff5fd2"), "liquid": Color("ff3fb4"),
		"moon": false, "scenery": "glitch", "style": "grid",
	},
	# Charlotte the Music Goddess's concert hall (levels 91-100): a dark stage
	# with neon lights, speaker-box blocks and electric cyan pools.
	"stage": {
		"sky_top": Color("07040f"), "sky_bottom": Color("2a0f3d"),
		"far": Color("150a24"), "near": Color("1e0f30"),
		"tile": Color("2a2238"), "tile_dark": Color("16121f"), "tile_light": Color("4a3d63"),
		"tile_top": Color("ff4fd8"), "platform": Color("6b4fa0"),
		"hazard": Color("f0e6ff"), "liquid": Color("39e6ff"),
		"moon": false, "scenery": "stage", "style": "stage",
	},
	# The moon (levels 101-110): the skull came out the other side of the earth
	# and fell up here. Grey moon rock with craters ("style": "moon"), a black starry sky with
	# a big planet in it ("planet"), glowing green moon acid. The levels use a
	# `gravity:` header, so every jump floats higher.
	"lunar": {
		"sky_top": Color("02030a"), "sky_bottom": Color("111a33"),
		"far": Color("1a2034"), "near": Color("262c40"),
		"tile": Color("8a8fa0"), "tile_dark": Color("4c5062"), "tile_light": Color("c3c7d4"),
		"tile_top": Color("e4e6ee"), "platform": Color("7b84a8"),
		"hazard": Color("f2f4ff"), "liquid": Color("6dff9a"),
		"moon": false, "planet": true, "scenery": "moon", "style": "moon",
	},
	# Space (levels 111-120): the skull flies the old moon rocket home, runs out
	# of fuel in an asteroid field and hops from rock to rock. Brown asteroid
	# rock with glowing crystals ("style": "asteroid"), a purple nebula sky with
	# the earth far away ("nebula"), floating rocks and satellites ("space").
	"space": {
		"sky_top": Color("04020c"), "sky_bottom": Color("1e0b3c"),
		"far": Color("1a1232"), "near": Color("261a44"),
		"tile": Color("7a6252"), "tile_dark": Color("3e302b"), "tile_light": Color("b0937a"),
		"tile_top": Color("8ff3ff"), "platform": Color("8a7cc8"),
		"hazard": Color("eef4ff"), "liquid": Color("ff8a3c"),
		"moon": false, "nebula": true, "scenery": "space", "style": "asteroid",
	},
	# The Shadow Realm (its own world, levels/shadow/, opened by the portal after William):
	# all purple and black, and so dark you only see a little way round the
	# skull ("dark": scripts/darkness.gd). Lamps `)` light the way.
	"shadow": {
		"sky_top": Color("020006"), "sky_bottom": Color("140722"),
		"far": Color("0d0517"), "near": Color("12071f"),
		"tile": Color("21122f"), "tile_dark": Color("12091c"), "tile_light": Color("3a1f55"),
		"tile_top": Color("a855ff"), "platform": Color("4a2a6a"),
		"hazard": Color("e0c0ff"), "liquid": Color("7a22d6"),
		"moon": false, "scenery": "shadow", "style": "void", "dark": true,
	},
	"deadwood": {
		# the Shadow Realm's dead forest, where the Whispering Willow grows
		"sky_top": Color("040102"), "sky_bottom": Color("1c0806"),
		"far": Color("140504"), "near": Color("1a0806"),
		"tile": Color("2a1712"), "tile_dark": Color("150a08"), "tile_light": Color("4a2a1e"),
		"tile_top": Color("d2552a"), "platform": Color("5a3220"),
		"hazard": Color("e8c8a0"), "liquid": Color("c8281e"),
		"moon": false, "scenery": "deadwood", "style": "stone", "dark": true,
	},
	"blackice": {
		# the Shadow Realm's frozen black lake and icicle caves, past the dead
		# woods, where Frostfang the Ice Dragon sleeps (Shadow Realm 16-20)
		"sky_top": Color("01030a"), "sky_bottom": Color("08182c"),
		"far": Color("061224"), "near": Color("0a1a30"),
		"tile": Color("1c2a3e"), "tile_dark": Color("0e1624"), "tile_light": Color("34506e"),
		"tile_top": Color("bfe8ff"), "platform": Color("3a5a7a"),
		"hazard": Color("d8f4ff"), "liquid": Color("2a8ad8"),
		"moon": false, "scenery": "blackice", "style": "stone", "dark": true,
	},
}

const DEFAULT_THEME := "crypt"


func get_theme_colors(theme_name: String) -> Dictionary:
	if not THEMES.has(theme_name):
		var packed: Dictionary = preload("res://scripts/level_pack.gd").theme(theme_name)
		if not packed.is_empty():
			return packed
	return THEMES.get(theme_name, THEMES[DEFAULT_THEME])
