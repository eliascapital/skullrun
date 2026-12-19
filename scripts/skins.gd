extends RefCounted
## Skull skins: the shop's list (title screen → SHOP) and the drawing code.
## Skins are bought with soul gems from the gem bag (`Game.gem_bag`): every
## gem you carry through a level's exit portal goes in the bag.
##
## A skin is a Dictionary: bone colour, eye colour, a hat ("" = none) and an
## extra effect ("" = none, "rainbow" or "ghost"). To add a skin to the shop,
## add a line to SKINS (keep 12 cards with the custom one: the shop grid is
## 6 wide). Skins with a "season" go on the shop's SEASONAL tab instead, under
## that season's heading (SEASONS). A new hat needs a name in HATS and a
## branch in `draw_hat` (and `draw_hat_back` for parts behind the head).
##
## Skins with a "collab" can't be bought: a collab code (Game.COLLAB_CODES)
## gives them, and then they're on the BOUGHT tab.
##
## Skins with a "pack" can't be bought on their own: they come out of that
## pack (PACKS, the shop's PACKS tab) at random, with the "chance" (in %) next
## to them. They're pixel art, drawn by scripts/pixel_skins.gd (its "art").
## Every skin you own is on the BOUGHT tab, so you keep seasonal skins after
## their season ends.
##
## Skins with a "bp" (a month, 1-12) come only from that month's BATTLE PASS
## (scripts/battle_pass.gd): never for sale, and collab codes don't give them.

const SkullArt = preload("res://scripts/skull_art.gd")
const PixelSkins = preload("res://scripts/pixel_skins.gd")
const LookArt = preload("res://scripts/look_art.gd")
const SeasonHats = preload("res://scripts/season_hats.gd")

const CUSTOM_ID := "custom"
const CUSTOM_PRICE := 500000

const SKINS := [
	{"id": "classic", "name": "Classic", "price": 0,
		"bone": Color("ece4d0"), "eye": Color("e63946"), "hat": "", "fx": ""},
	{"id": "party", "name": "Party", "price": 50,
		"bone": Color("ece4d0"), "eye": Color("ff5fa2"), "hat": "party", "fx": ""},
	{"id": "frosty", "name": "Frosty", "price": 150,
		"bone": Color("c4e8ff"), "eye": Color("2ec4ff"), "hat": "beanie", "fx": ""},
	{"id": "pumpkin", "name": "Pumpkin", "price": 250,
		"bone": Color("ff8c2a"), "eye": Color("ffe14d"), "hat": "stem", "fx": ""},
	{"id": "witchy", "name": "Witchy", "price": 350,
		"bone": Color("94d46c"), "eye": Color("c77dff"), "hat": "witch", "fx": ""},
	{"id": "devil", "name": "Little Devil", "price": 450,
		"bone": Color("ee5a4c"), "eye": Color("ffd166"), "hat": "horns", "fx": ""},
	{"id": "angel", "name": "Angel", "price": 600,
		"bone": Color("ffffff"), "eye": Color("6ec8ff"), "hat": "halo", "fx": ""},
	{"id": "ghost", "name": "Ghost", "price": 800,
		"bone": Color("dce9ff"), "eye": Color("5ef2c2"), "hat": "", "fx": "ghost"},
	{"id": "fancy", "name": "Fancy", "price": 1000,
		"bone": Color("ece4d0"), "eye": Color("5ef2c2"), "hat": "tophat", "fx": ""},
	{"id": "king", "name": "Golden King", "price": 1500,
		"bone": Color("ffd166"), "eye": Color("e63946"), "hat": "crown", "fx": ""},
	{"id": "rainbow", "name": "Rainbow", "price": 2500,
		"bone": Color("ffffff"), "eye": Color("ffffff"), "hat": "", "fx": "rainbow"},
	# the SEASONAL tab
	{"id": "turkey", "name": "Turkey", "price": 300, "season": "thanksgiving",
		"bone": Color("b08860"), "eye": Color("ffe14d"), "hat": "turkey", "fx": ""},
	{"id": "pilgrim", "name": "Pilgrim", "price": 400, "season": "thanksgiving",
		"bone": Color("ece4d0"), "eye": Color("ff8c2a"), "hat": "pilgrim", "fx": ""},
	{"id": "pie", "name": "Pumpkin Pie", "price": 500, "season": "thanksgiving",
		"bone": Color("ffd9a0"), "eye": Color("e63946"), "hat": "pie", "fx": ""},
	{"id": "santa", "name": "Santa", "price": 600, "season": "christmas",
		"bone": Color("ece4d0"), "eye": Color("2ec4ff"), "hat": "santa", "fx": ""},
	{"id": "reindeer", "name": "Reindeer", "price": 700, "season": "christmas",
		"bone": Color("c89a6a"), "eye": Color("ffe14d"), "hat": "antlers", "fx": ""},
	{"id": "snowman", "name": "Snowman", "price": 800, "season": "christmas",
		"bone": Color("ffffff"), "eye": Color("6ec8ff"), "hat": "snowman", "fx": ""},
	{"id": "firework", "name": "Firework", "price": 600, "season": "newyear",
		"bone": Color("e8e4ff"), "eye": Color("ffd166"), "hat": "firework", "fx": ""},
	{"id": "midnight", "name": "Midnight", "price": 700, "season": "newyear",
		"bone": Color("c4c8ff"), "eye": Color("4d6bff"), "hat": "clock", "fx": ""},
	{"id": "confetti", "name": "Confetti", "price": 800, "season": "newyear",
		"bone": Color("ffffff"), "eye": Color("ff5fa2"), "hat": "confetti", "fx": ""},
	# the BATTLE PASS: two skins a month, only from that month's free track
	# (scripts/battle_pass.gd); "bp" = the month. Hats in scripts/season_hats.gd.
	{"id": "bp_icecube", "name": "Ice Cube", "bp": 1,
		"bone": Color("bfefff"), "eye": Color("2ec4ff"), "hat": "bp_icecube", "fx": ""},
	{"id": "bp_iceking", "name": "Ice King", "bp": 1,
		"bone": Color("e8faff"), "eye": Color("4aa8ff"), "hat": "bp_iceking", "fx": ""},
	{"id": "bp_sweetheart", "name": "Sweetheart", "bp": 2,
		"bone": Color("ffd0e4"), "eye": Color("ff2e7e"), "hat": "bp_sweetheart", "fx": ""},
	{"id": "bp_cupid", "name": "Cupid", "bp": 2,
		"bone": Color("ffffff"), "eye": Color("ff5fa2"), "hat": "bp_cupid", "fx": ""},
	{"id": "bp_clover", "name": "Clover", "bp": 3,
		"bone": Color("d8f5c8"), "eye": Color("3cb44b"), "hat": "bp_clover", "fx": ""},
	{"id": "bp_leprechaun", "name": "Leprechaun", "bp": 3,
		"bone": Color("ffb08a"), "eye": Color("7cff6b"), "hat": "bp_leprechaun", "fx": ""},
	{"id": "bp_raindrop", "name": "Raindrop", "bp": 4,
		"bone": Color("b8d8ff"), "eye": Color("4d8bff"), "hat": "bp_raindrop", "fx": ""},
	{"id": "bp_flowers", "name": "Flower Crown", "bp": 4,
		"bone": Color("fff0f6"), "eye": Color("ff6fa8"), "hat": "bp_flowers", "fx": ""},
	{"id": "bp_ladybug", "name": "Ladybug", "bp": 5,
		"bone": Color("ece4d0"), "eye": Color("e63946"), "hat": "bp_ladybug", "fx": ""},
	{"id": "bp_bee", "name": "Busy Bee", "bp": 5,
		"bone": Color("ffd23f"), "eye": Color("1d1a26"), "hat": "bp_bee", "fx": ""},
	{"id": "bp_sunny", "name": "Sunny", "bp": 6,
		"bone": Color("ffe9a8"), "eye": Color("ff8c2a"), "hat": "bp_sunny", "fx": ""},
	{"id": "bp_shades", "name": "Beach Shades", "bp": 6,
		"bone": Color("ffcf9a"), "eye": Color("2ec4ff"), "hat": "bp_shades", "fx": ""},
	{"id": "bp_sparkler", "name": "Sparkler", "bp": 7,
		"bone": Color("ece4d0"), "eye": Color("ff4f6d"), "hat": "bp_sparkler", "fx": ""},
	{"id": "bp_starry", "name": "Starry", "bp": 7,
		"bone": Color("2a2a5a"), "eye": Color("ffe14d"), "hat": "bp_starry", "fx": ""},
	{"id": "bp_marshmallow", "name": "Marshmallow", "bp": 8,
		"bone": Color("fff8ec"), "eye": Color("d9a25a"), "hat": "bp_marshmallow", "fx": ""},
	{"id": "bp_ranger", "name": "Ranger", "bp": 8,
		"bone": Color("d8c8a0"), "eye": Color("4caf3a"), "hat": "bp_ranger", "fx": ""},
	{"id": "bp_bookworm", "name": "Bookworm", "bp": 9,
		"bone": Color("ece4d0"), "eye": Color("6cb4ff"), "hat": "bp_bookworm", "fx": ""},
	{"id": "bp_graduate", "name": "Graduate", "bp": 9,
		"bone": Color("ece4d0"), "eye": Color("ffd166"), "hat": "bp_graduate", "fx": ""},
	{"id": "bp_moonlight", "name": "Moonlight", "bp": 10,
		"bone": Color("c8c8ff"), "eye": Color("fff2b0"), "hat": "bp_moonlight", "fx": "ghost"},
	{"id": "bp_vampire", "name": "Vampire", "bp": 10,
		"bone": Color("e8e0f0"), "eye": Color("e63946"), "hat": "bp_vampire", "fx": ""},
	{"id": "bp_corn", "name": "Corn Cob", "bp": 11,
		"bone": Color("ffe9a0"), "eye": Color("6cbf3a"), "hat": "bp_corn", "fx": ""},
	{"id": "bp_farmer", "name": "Farmer", "bp": 11,
		"bone": Color("ece4d0"), "eye": Color("8a5a2a"), "hat": "bp_farmer", "fx": ""},
	{"id": "bp_snowflake", "name": "Snowflake", "bp": 12,
		"bone": Color("e8f6ff"), "eye": Color("8fdcff"), "hat": "bp_snowflake", "fx": ""},
	{"id": "bp_gingerbread", "name": "Gingerbread", "bp": 12,
		"bone": Color("c8834a"), "eye": Color("ffffff"), "hat": "bp_gingerbread", "fx": ""},
	# the Medieval Pack (chances from the owner's slides)
	{"id": "peasant", "name": "Peasant", "pack": "medieval", "rarity": "common", "chance": 16.67,
		"art": "peasant", "bone": Color("ece4d0"), "eye": Color("8a5a2a"), "hat": "", "fx": ""},
	{"id": "royal_king", "name": "Royal King", "pack": "medieval", "rarity": "common", "chance": 16.67,
		"art": "royal_king", "bone": Color("ece4d0"), "eye": Color("1e9bff"), "hat": "", "fx": ""},
	{"id": "executioner", "name": "Executioner", "pack": "medieval", "rarity": "common", "chance": 16.67,
		"art": "executioner", "bone": Color("ece4d0"), "eye": Color("ff2a2a"), "hat": "", "fx": ""},
	{"id": "knight", "name": "Knight", "pack": "medieval", "rarity": "uncommon", "chance": 11.67,
		"art": "knight", "bone": Color("ece4d0"), "eye": Color("1e9bff"), "hat": "", "fx": ""},
	{"id": "ogre", "name": "Ogre", "pack": "medieval", "rarity": "uncommon", "chance": 11.67,
		"art": "ogre", "bone": Color("9ed860"), "eye": Color("f07a8a"), "hat": "", "fx": ""},
	{"id": "archer", "name": "Archer", "pack": "medieval", "rarity": "uncommon", "chance": 11.67,
		"art": "archer", "bone": Color("ece4d0"), "eye": Color("1e9bff"), "hat": "", "fx": ""},
	{"id": "wizard", "name": "Wizard", "pack": "medieval", "rarity": "rare", "chance": 6.0,
		"art": "wizard", "bone": Color("ece4d0"), "eye": Color("2aa860"), "hat": "", "fx": ""},
	{"id": "dark_knight", "name": "Dark Knight", "pack": "medieval", "rarity": "rare", "chance": 6.0,
		"art": "dark_knight", "bone": Color("ece4d0"), "eye": Color("f07a80"), "hat": "", "fx": ""},
	{"id": "jester", "name": "Jester", "pack": "medieval", "rarity": "epic", "chance": 2.7,
		"art": "jester", "bone": Color("ece4d0"), "eye": Color("8cd0ff"), "hat": "", "fx": ""},
	{"id": "dragon", "name": "Dragon", "pack": "medieval", "rarity": "legendary", "chance": 0.3,
		"art": "dragon", "power": "fire", "bone": Color("7ed890"), "eye": Color("ff2a2a"), "hat": "", "fx": ""},
	# The Skullsons pack
	{"id": "baby_bones", "name": "Baby Bones", "pack": "skullsons", "rarity": "common", "chance": 30.0,
		"art": "baby", "bone": Color("f2e47e"), "eye": Color("e8202a"), "hat": "", "fx": ""},
	{"id": "little_sis", "name": "Little Sis", "pack": "skullsons", "rarity": "common", "chance": 30.0,
		"art": "sis", "bone": Color("f2e47e"), "eye": Color("e8202a"), "hat": "", "fx": ""},
	{"id": "spiky_bro", "name": "Cool Bro", "pack": "skullsons", "rarity": "uncommon", "chance": 25.0,
		"art": "bro", "bone": Color("f2e47e"), "eye": Color("e8202a"), "hat": "", "fx": ""},
	{"id": "beehive_mom", "name": "Curly Mom", "pack": "skullsons", "rarity": "rare", "chance": 12.0,
		"art": "mom", "bone": Color("f2e47e"), "eye": Color("e8202a"), "hat": "", "fx": ""},
	{"id": "couch_dad", "name": "Couch Dad", "pack": "skullsons", "rarity": "epic", "chance": 2.7,
		"art": "dad", "bone": Color("f2e47e"), "eye": Color("e8202a"), "hat": "", "fx": ""},
	{"id": "sprinkles", "name": "Sprinkles", "pack": "skullsons", "rarity": "legendary", "chance": 0.3,
		"art": "donut", "power": "roll", "bone": Color("e88090"), "eye": Color("f2a0b0"), "hat": "", "fx": ""},
	# The Meme Pack (rarities and chances like The Skullsons; 8 skins)
	{"id": "troll_face", "name": "Troll Face", "pack": "meme", "rarity": "common", "chance": 20.0,
		"art": "troll", "bone": Color("f2efe6"), "eye": Color("2a2a30"), "hat": "", "fx": ""},
	{"id": "doge", "name": "Doge", "pack": "meme", "rarity": "common", "chance": 20.0,
		"art": "doge", "bone": Color("e0a050"), "eye": Color("3a2414"), "hat": "", "fx": ""},
	{"id": "mocking_sponge", "name": "Mocking SpongeBob", "pack": "meme", "rarity": "common", "chance": 20.0,
		"art": "sponge", "bone": Color("f5e04a"), "eye": Color("3aa0e8"), "hat": "", "fx": ""},
	{"id": "chill_guy", "name": "Chill Guy", "pack": "meme", "rarity": "uncommon", "chance": 12.5,
		"art": "chill", "bone": Color("c09068"), "eye": Color("2a1a10"), "hat": "", "fx": ""},
	{"id": "rick_roll", "name": "Rick Roll", "pack": "meme", "rarity": "uncommon", "chance": 12.5,
		"art": "rick", "bone": Color("ece4d0"), "eye": Color("1e9bff"), "hat": "", "fx": ""},
	{"id": "handsome_squid", "name": "Handsome Squidward", "pack": "meme", "rarity": "rare", "chance": 12.0,
		"art": "squid", "bone": Color("8cc8b8"), "eye": Color("3a2a20"), "hat": "", "fx": ""},
	{"id": "surprised_pika", "name": "Surprised Pikachu", "pack": "meme", "rarity": "epic", "chance": 2.7,
		"art": "pika", "bone": Color("f8d838"), "eye": Color("1a1410"), "hat": "", "fx": ""},
	{"id": "pepe", "name": "Pepe the Frog", "pack": "meme", "rarity": "legendary", "chance": 0.3,
		"art": "pepe", "power": "triple", "bone": Color("5aa83a"), "eye": Color("2a1a10"), "hat": "", "fx": ""},
	# The Space Pack (rarities and chances like the Meme Pack)
	{"id": "astronaut", "name": "Astronaut", "pack": "space", "rarity": "common", "chance": 20.0,
		"art": "astronaut", "bone": Color("ece4d0"), "eye": Color("2ec4ff"), "hat": "", "fx": ""},
	{"id": "moon_rock", "name": "Moon Rock", "pack": "space", "rarity": "common", "chance": 20.0,
		"art": "moon_rock", "bone": Color("b8b8c4"), "eye": Color("ffe14d"), "hat": "", "fx": ""},
	{"id": "little_alien", "name": "Little Green Alien", "pack": "space", "rarity": "common", "chance": 20.0,
		"art": "green_alien", "bone": Color("8ae070"), "eye": Color("1a1410"), "hat": "", "fx": ""},
	{"id": "rocket", "name": "Rocket Head", "pack": "space", "rarity": "uncommon", "chance": 12.5,
		"art": "rocket", "bone": Color("ece4d0"), "eye": Color("ff8c2a"), "hat": "", "fx": ""},
	{"id": "saturn", "name": "Saturn", "pack": "space", "rarity": "uncommon", "chance": 12.5,
		"art": "saturn", "bone": Color("e8b070"), "eye": Color("5a2a10"), "hat": "", "fx": ""},
	{"id": "comet", "name": "Comet", "pack": "space", "rarity": "rare", "chance": 12.0,
		"art": "comet", "bone": Color("bfe4ff"), "eye": Color("2e6bff"), "hat": "", "fx": ""},
	{"id": "galaxy", "name": "Galaxy Skull", "pack": "space", "rarity": "epic", "chance": 2.7,
		"art": "galaxy", "bone": Color("3a2a78"), "eye": Color("ffe14d"), "hat": "", "fx": ""},
	{"id": "ultimate_alien", "name": "Ultimate Alien", "pack": "space", "rarity": "legendary", "chance": 0.3,
		"art": "ultimate_alien", "power": "ufo", "bone": Color("9ad8b0"), "eye": Color("7cff6b"), "hat": "", "fx": ""},
	# The Robot Pack
	{"id": "tin_can", "name": "Tin Can", "pack": "robot", "rarity": "common", "chance": 20.0,
		"art": "tin_can", "bone": Color("a8b0bc"), "eye": Color("ff4040"), "hat": "", "fx": ""},
	{"id": "toaster", "name": "Toaster", "pack": "robot", "rarity": "common", "chance": 20.0,
		"art": "toaster", "bone": Color("d0d6e0"), "eye": Color("2ec4ff"), "hat": "", "fx": ""},
	{"id": "retro_bot", "name": "Retro Bot", "pack": "robot", "rarity": "common", "chance": 20.0,
		"art": "retro_bot", "bone": Color("5ac8c0"), "eye": Color("1a1410"), "hat": "", "fx": ""},
	{"id": "cyborg", "name": "Cyborg", "pack": "robot", "rarity": "uncommon", "chance": 12.5,
		"art": "cyborg", "bone": Color("ece4d0"), "eye": Color("1e9bff"), "hat": "", "fx": ""},
	{"id": "wind_up", "name": "Wind-Up Bot", "pack": "robot", "rarity": "uncommon", "chance": 12.5,
		"art": "wind_up", "bone": Color("f08a40"), "eye": Color("1a1410"), "hat": "", "fx": ""},
	{"id": "mech_pilot", "name": "Mech Pilot", "pack": "robot", "rarity": "rare", "chance": 12.0,
		"art": "mech_pilot", "bone": Color("ece4d0"), "eye": Color("2aa860"), "hat": "", "fx": ""},
	{"id": "mega_bot", "name": "Mega Bot", "pack": "robot", "rarity": "epic", "chance": 2.7,
		"art": "mega_bot", "bone": Color("3a6ad8"), "eye": Color("ff3b4a"), "hat": "", "fx": ""},
	{"id": "gigatron", "name": "Gigatron", "pack": "robot", "rarity": "legendary", "chance": 0.3,
		"art": "gigatron", "power": "jet", "bone": Color("d8dee8"), "eye": Color("ff3b4a"), "hat": "", "fx": ""},
	# The Dino Pack (the T. Rex is the only epic with a power)
	{"id": "dino_egg", "name": "Dino Egg", "pack": "dino", "rarity": "common", "chance": 20.0,
		"art": "dino_egg", "bone": Color("ece4d0"), "eye": Color("2aa860"), "hat": "", "fx": ""},
	{"id": "stegosaurus", "name": "Stegosaurus", "pack": "dino", "rarity": "common", "chance": 20.0,
		"art": "stegosaurus", "bone": Color("7ac860"), "eye": Color("ffe14d"), "hat": "", "fx": ""},
	{"id": "triceratops", "name": "Triceratops", "pack": "dino", "rarity": "common", "chance": 20.0,
		"art": "triceratops", "bone": Color("c8a070"), "eye": Color("1e9bff"), "hat": "", "fx": ""},
	{"id": "pterodactyl", "name": "Pterodactyl", "pack": "dino", "rarity": "uncommon", "chance": 12.5,
		"art": "pterodactyl", "bone": Color("b88a6a"), "eye": Color("ff8c2a"), "hat": "", "fx": ""},
	{"id": "ankylosaurus", "name": "Ankylosaurus", "pack": "dino", "rarity": "uncommon", "chance": 12.5,
		"art": "ankylosaurus", "bone": Color("a8a070"), "eye": Color("e8402a"), "hat": "", "fx": ""},
	{"id": "spinosaurus", "name": "Spinosaurus", "pack": "dino", "rarity": "rare", "chance": 12.0,
		"art": "spinosaurus", "bone": Color("4aa8a0"), "eye": Color("ffe14d"), "hat": "", "fx": ""},
	{"id": "t_rex", "name": "T. Rex", "pack": "dino", "rarity": "epic", "chance": 2.7,
		"art": "t_rex", "power": "spin", "bone": Color("5aa850"), "eye": Color("ffb020"), "hat": "", "fx": ""},
	{"id": "velociraptor", "name": "Velociraptor", "pack": "dino", "rarity": "legendary", "chance": 0.3,
		"art": "velociraptor", "power": "claws", "bone": Color("d89a50"), "eye": Color("ffe14d"), "hat": "", "fx": ""},
	# The Video Game Pack: skulls dressed up as heroes from games kids love
	# (drawn our own way). The legendary is Skullrun itself, with Soul Rush.
	{"id": "block_miner", "name": "Block Miner", "pack": "videogame", "rarity": "common", "chance": 20.0,
		"art": "block_miner", "bone": Color("9a6a3e"), "eye": Color("7cff6b"), "hat": "", "fx": ""},
	{"id": "dash_cube", "name": "Dash Cube", "pack": "videogame", "rarity": "common", "chance": 20.0,
		"art": "dash_cube", "bone": Color("c8f040"), "eye": Color("39e6ff"), "hat": "", "fx": ""},
	{"id": "crewmate", "name": "Space Crewmate", "pack": "videogame", "rarity": "common", "chance": 20.0,
		"art": "crewmate", "bone": Color("ece4d0"), "eye": Color("ff3b4a"), "hat": "", "fx": ""},
	{"id": "speed_hog", "name": "Speedy Hedgehog", "pack": "videogame", "rarity": "uncommon", "chance": 12.5,
		"art": "speed_hog", "bone": Color("2a6ae8"), "eye": Color("3ad860"), "hat": "", "fx": ""},
	{"id": "blocky_noob", "name": "Blocky Noob", "pack": "videogame", "rarity": "uncommon", "chance": 12.5,
		"art": "blocky_noob", "bone": Color("f5d43a"), "eye": Color("1e9bff"), "hat": "", "fx": ""},
	{"id": "party_llama", "name": "Party Llama", "pack": "videogame", "rarity": "rare", "chance": 12.0,
		"art": "party_llama", "bone": Color("b88ae8"), "eye": Color("ffe14d"), "hat": "", "fx": ""},
	{"id": "bug_knight", "name": "Bug Knight", "pack": "videogame", "rarity": "epic", "chance": 2.7,
		"art": "bug_knight", "bone": Color("f4f2ee"), "eye": Color("8ad0ff"), "hat": "", "fx": ""},
	{"id": "skullrun", "name": "Skullrun", "pack": "videogame", "rarity": "legendary", "chance": 0.3,
		"art": "skullrun", "power": "soul", "bone": Color("ece4d0"), "eye": Color("5ef2ff"), "hat": "", "fx": ""},
	# Hallow Heads collab: heads from a friend's game, redrawn as skulls. Not in
	# the shop: only the collab code gives them (Game.COLLAB_CODES), and then
	# they're on the BOUGHT tab.
	{"id": "hh_mask", "name": "Hollow Mask", "collab": "hallow",
		"bone": Color("f4f0ea"), "eye": Color("ffffff"), "hat": "hh_mask", "fx": ""},
	{"id": "hh_bonesy", "name": "Bonesy", "collab": "hallow",
		"bone": Color("f4efe2"), "eye": Color("ff4a4a"), "hat": "hh_bonesy", "fx": ""},
	{"id": "hh_shade", "name": "The Shade", "collab": "hallow",
		"bone": Color("4a5470"), "eye": Color("cfe8ff"), "hat": "hh_shade", "fx": "ghost"},
	{"id": "hh_stitches", "name": "Stitches", "collab": "hallow",
		"bone": Color("d2b282"), "eye": Color("fff0d0"), "hat": "hh_stitches", "fx": ""},
	{"id": "hh_fang", "name": "Count Fang", "collab": "hallow",
		"bone": Color("e8e0f6"), "eye": Color("ff2244"), "hat": "hh_fang", "fx": ""},
	{"id": "hh_wrapz", "name": "Wrapz", "collab": "hallow",
		"bone": Color("f0e2b8"), "eye": Color("7cf4ff"), "hat": "hh_wrapz", "fx": ""},
	{"id": "hh_rotter", "name": "The Rotter", "collab": "hallow",
		"bone": Color("a4b892"), "eye": Color("e8ff6a"), "hat": "hh_rotter", "fx": ""},
	{"id": "hh_wick", "name": "Wick", "collab": "hallow",
		"bone": Color("fff2d8"), "eye": Color("ffb347"), "hat": "hh_wick", "fx": ""},
	{"id": "hh_plague", "name": "Plague Doctor", "collab": "hallow",
		"bone": Color("d8d0b0"), "eye": Color("c8ff8a"), "hat": "hh_plague", "fx": ""},
	{"id": "hh_reaper", "name": "The Reaper", "collab": "hallow",
		"bone": Color("f0ece0"), "eye": Color("7ae8ff"), "hat": "hh_reaper", "fx": ""},
	{"id": "hh_voidcrown", "name": "Void Crown", "collab": "hallow",
		"bone": Color("3a1a5a"), "eye": Color("c890ff"), "hat": "hh_voidcrown", "fx": ""},
	{"id": "hh_olive", "name": "Screaming Olive", "collab": "hallow",
		"bone": Color("8aa83a"), "eye": Color("fffbe0"), "hat": "hh_olive", "fx": ""},
	# The team's skins. Never for sale: each has its own code (Game.SKIN_CODES),
	# and then it's on the BOUGHT tab. Their "abilities" are in
	# scripts/abilities.gd; "morph" lists the skins Translutional Morph turns
	# into; "look" is drawn by scripts/look_art.gd instead of a skull.
	# Skull's perks (player.gd): "speed" (×2), "air_dash" (dash on every level,
	# again and again, even in the air), "no_slow" (webs don't stick).
	# "slam_fx": "waves" = William's ground slam sends shockwaves out of the
	# ground (just for show); "trail": "gold" = Aiden's golden trail.
	{"id": "team_skull", "name": "Skull", "team": true, "abilities": ["rain", "jumps", "morph"],
		"morph": ["team_risaan", "team_jett", "team_aiden", "team_william", "team_cole",
			"team_joey", "team_calvin", "team_sam", "team_rosie", "team_tim", "team_jhon", "team_tucker",
			"team_noah", "team_chance"],
		"speed": 2.0, "air_dash": true, "no_slow": true,
		"bone": Color("ece4d0"), "eye": Color("ffd166"), "hat": "", "fx": ""},
	{"id": "team_risaan", "name": "Risaan the Goat", "team": true, "abilities": ["eat", "bleat"],
		"look": "goat", "bone": Color("e6e0d2"), "eye": Color("ffc83a"), "hat": "", "fx": ""},
	{"id": "team_jett", "name": "Jett the Bread", "team": true, "abilities": ["scarecrow", "bread"],
		"look": "bread", "bone": Color("f6dfa6"), "eye": Color("ffffff"), "hat": "", "fx": ""},
	{"id": "team_aiden", "name": "Aiden the Lego", "team": true, "abilities": ["build"],
		"look": "gold_lego", "trail": "gold", "bone": Color("ffc928"), "eye": Color("3a2400"), "hat": "", "fx": ""},
	{"id": "team_william", "name": "William the DJ", "team": true, "abilities": ["wave", "rush"],
		"look": "dj", "slam_fx": "waves", "bone": Color("ece4d0"), "eye": Color("39e6ff"), "hat": "", "fx": ""},
	{"id": "team_cole", "name": "Cole the Burger", "team": true, "abilities": ["condiment"],
		"look": "burger", "bone": Color("e8a24a"), "eye": Color("ffffff"), "hat": "", "fx": ""},
	{"id": "team_joey", "name": "Joey the 67", "team": true, "abilities": ["sixseven"],
		"look": "sixseven", "bone": Color("ffd166"), "eye": Color("2a1a40"), "hat": "", "fx": ""},
	{"id": "team_calvin", "name": "Calvin the Comic", "team": true, "abilities": ["comic"],
		"look": "comic", "bone": Color("f4f0e6"), "eye": Color("e63946"), "hat": "", "fx": ""},
	{"id": "team_sam", "name": "Sam the Ham", "team": true, "abilities": ["hearts"],
		"look": "ham", "bone": Color("f29a9a"), "eye": Color("ffffff"), "hat": "", "fx": ""},
	# Rosie runs fast ("speed" 1.5: faster than everyone but Skull)
	{"id": "team_rosie", "name": "Rosie the Golden Retriever", "team": true, "abilities": ["poop"], "speed": 1.5,
		"look": "retriever", "bone": Color("e0a84e"), "eye": Color("ffffff"), "hat": "", "fx": ""},
	# Tim jumps like a frog: "jump" 1.2 (each jump ×1.2 as fast = about 1.4× as
	# high) and "air_jumps" 4 (5 jumps before he lands, on every level).
	{"id": "team_tim", "name": "Tim the Frog", "team": true, "abilities": ["slime"], "jump": 1.2, "air_jumps": 4,
		"look": "frog", "bone": Color("5cc84a"), "eye": Color("ffd23a"), "hat": "", "fx": ""},
	# Thomas the Train: a little green tank engine with a skull on his
	# smokebox. Perks: "air_dash" (dash again and again, anywhere),
	# "dash_len" (each dash goes this many times as far) and "dash_kill"
	# (enemies he dashes into are beaten, and they can't hurt him mid-dash).
	{"id": "team_tucker", "name": "Thomas the Train", "team": true, "abilities": ["train"],
		"air_dash": true, "dash_len": 2.5, "dash_kill": true,
		"look": "tank_engine", "bone": Color("2e9e5b"), "eye": Color("ffd166"), "hat": "", "fx": ""},
	# Jhon the Sniper Guy: a skull in camo with a sniper rifle on his back.
	# Perk "sniper": the rifle fires by itself at the nearest enemy he can see
	# (even a bit off the screen), then reloads for 5 seconds (player.gd,
	# "Jhon's sniper"). Ability: Camo Cloak (invisible but slower).
	{"id": "team_jhon", "name": "Jhon the Sniper Guy", "team": true, "abilities": ["invis"], "sniper": true,
		"look": "sniper", "bone": Color("e4dcc0"), "eye": Color("9cff5a"), "hat": "", "fx": ""},
	# Noah the Beaver (in-person advertising): a round brown beaver whose big
	# teeth gnaw tunnels through blocks (Beaver Chomp, level.gnaw()).
	{"id": "team_noah", "name": "Noah the Beaver", "team": true, "abilities": ["gnaw"],
		"look": "beaver", "bone": Color("9a6436"), "eye": Color("ffd166"), "hat": "", "fx": ""},
	# Chance the Dice (in-person advertising): a die with skull eyes. Lucky
	# Roll rolls 1-6 for a random power (Abilities.DICE_FACES, player.gd
	# "Chance's dice").
	{"id": "team_chance", "name": "Chance the Dice", "team": true, "abilities": ["dice"],
		"look": "dice", "bone": Color("f6f2ea"), "eye": Color("39e6ff"), "hat": "", "fx": ""},
]
## The SEASONAL tab's headings, in order: season id, title, colour, on sale.
## When a season is over, set "on sale" to false (never delete its skins:
## players who bought them keep them on the BOUGHT tab).
const SEASONS := [
	["thanksgiving", "Thanksgiving", Color("ff8c2a"), false],
	["christmas", "Christmas", Color("7cff6b"), true],
	["newyear", "New Year's", Color("ffd166"), true],
]

## The PACKS tab. Opening a pack costs "price" gems and gives one of its skins
## at random (each skin's "chance"). A skin you already have gives back half
## the price.
const PACKS := [
	{"id": "medieval", "name": "Medieval Pack", "price": 500, "color": Color("d9a441")},
	{"id": "skullsons", "name": "The Skullsons", "price": 500, "color": Color("f2e47e")},
	{"id": "meme", "name": "Meme Pack", "price": 500, "color": Color("5ad8a0")},
	{"id": "space", "name": "Space Pack", "price": 500, "color": Color("8a7bff")},
	{"id": "robot", "name": "Robot Pack", "price": 500, "color": Color("8ab4d0")},
	{"id": "dino", "name": "Dino Pack", "price": 500, "color": Color("8ad050")},
	{"id": "videogame", "name": "Video Game Pack", "price": 500, "color": Color("4dd2ff")},
]
## Legendary skins have a power (the skin's "power", an ability in
## scripts/abilities.gd: "fire", "roll", "triple", "ufo", "jet", "claws" or "soul");
## so does the Dino Pack's epic T. Rex ("spin").

## Rarity id -> [name, colour] (the colours from the owner's slides).
const RARITIES := {
	"common": ["Common", Color("9bd35a")],
	"uncommon": ["Uncommon", Color("ff4040")],
	"rare": ["Rare", Color("5470ff")],
	"epic": ["Epic", Color("e04ce8")],
	"legendary": ["Legendary", Color("ffb31a")],
}

# ---------------------------------------------------------------------
#  Make your own: the choices in the skull maker
# ---------------------------------------------------------------------
const BONE_COLORS := [
	Color("ece4d0"), Color("ffffff"), Color("ffd166"), Color("ff8c2a"),
	Color("ee5a4c"), Color("ff7ac8"), Color("c77dff"), Color("6ec8ff"),
	Color("5ef2c2"), Color("94d46c"), Color("b08860"), Color("9a93aa"),
]
const EYE_COLORS := [
	Color("e63946"), Color("ff8c2a"), Color("ffe14d"), Color("7cff6b"), Color("5ef2c2"),
	Color("2ec4ff"), Color("4d6bff"), Color("c77dff"), Color("ff5fa2"), Color("ffffff"),
]
const HATS := ["", "party", "crown", "tophat", "witch", "horns", "halo", "bow", "beanie", "cap", "stem",
	"turkey", "pilgrim", "pie", "santa", "antlers", "snowman", "firework", "clock", "confetti"]
const HAT_NAMES := {
	"": "No hat", "party": "Party hat", "crown": "Crown", "tophat": "Top hat",
	"witch": "Witch hat", "horns": "Horns", "halo": "Halo", "bow": "Bow",
	"beanie": "Woolly hat", "cap": "Cap", "stem": "Pumpkin stem",
	"turkey": "Turkey", "pilgrim": "Pilgrim hat", "pie": "Pumpkin pie",
	"santa": "Santa hat", "antlers": "Antlers", "snowman": "Snowman",
	"firework": "Firework", "clock": "Midnight clock", "confetti": "Confetti hat",
}
const FX := ["", "rainbow", "ghost"]
const FX_NAMES := {"": "None", "rainbow": "Rainbow", "ghost": "Ghost"}

const DEFAULT_CUSTOM := {"bone": Color("ece4d0"), "eye": Color("e63946"), "hat": "", "fx": ""}


## The shop entry with this id, or an empty Dictionary.
static func find(id: String) -> Dictionary:
	for s in SKINS:
		if s["id"] == id:
			return s
	return {}


static func price(id: String) -> int:
	if id == CUSTOM_ID:
		return CUSTOM_PRICE
	return int(find(id).get("price", -1))


static func exists(id: String) -> bool:
	return id == CUSTOM_ID or not find(id).is_empty()


static func find_pack(id: String) -> Dictionary:
	for p in PACKS:
		if p["id"] == id:
			return p
	return {}


## The skins in a pack, rarest last.
static func pack_skins(pack_id: String) -> Array:
	return SKINS.filter(func(s): return s.get("pack", "") == pack_id)


## Picks a skin out of a pack at random, using each skin's chance.
static func roll(pack_id: String) -> String:
	var skins := pack_skins(pack_id)
	var total := 0.0
	for s in skins:
		total += float(s["chance"])
	var pick := randf() * total
	for s in skins:
		pick -= float(s["chance"])
		if pick < 0.0:
			return s["id"]
	return skins[0]["id"]


## Whether a season's skins are in the shop right now.
static func season_on_sale(season_id: String) -> bool:
	for season in SEASONS:
		if season[0] == season_id:
			return season[3]
	return false


## A head radius that keeps a tall skin (the beehive) inside a shop card.
static func preview_radius(skin: Dictionary, r: float, max_top: float = 2.15) -> float:
	if not skin.has("art"):
		return r
	return r * minf(1.0, max_top / PixelSkins.top(skin))


## A custom skin from the save file, with anything broken or missing set back
## to the default.
static func clean_custom(d) -> Dictionary:
	var out := DEFAULT_CUSTOM.duplicate()
	if typeof(d) != TYPE_DICTIONARY:
		return out
	if d.get("bone") is Color:
		out["bone"] = Color(d["bone"], 1.0)
	if d.get("eye") is Color:
		out["eye"] = Color(d["eye"], 1.0)
	if str(d.get("hat", "")) in HATS:
		out["hat"] = str(d.get("hat", ""))
	if str(d.get("fx", "")) in FX:
		out["fx"] = str(d.get("fx", ""))
	return out


# ---------------------------------------------------------------------
#  Drawing
# ---------------------------------------------------------------------
## The bone colour right now (the rainbow skin keeps changing).
static func bone_color(skin: Dictionary, time: float) -> Color:
	if skin.get("fx", "") == "rainbow":
		return Color.from_hsv(fmod(time * 0.25, 1.0), 0.42, 1.0)
	return skin.get("bone", Config.COLOR_BONE)


## The eye colour, gently pulsing like the classic skull's.
static func eye_color(skin: Dictionary, time: float) -> Color:
	var eye: Color = skin.get("eye", Config.COLOR_ACCENT)
	if skin.get("fx", "") == "rainbow":
		eye = Color.from_hsv(fmod(time * 0.25 + 0.5, 1.0), 0.7, 1.0)
	return eye.lerp(Color.WHITE, 0.25 + 0.15 * sin(time * 6.0))


## Draws a skull wearing `skin`, centred on `c` (`r` = head radius, `look` -1 … 1
## = where it's facing). `eye` replaces the eye colour (the player turns its
## eyes purple while the dash is used up); leave it transparent for the skin's own.
static func draw_skin(ci: CanvasItem, c: Vector2, r: float, skin: Dictionary, time: float,
		look: float = 0.0, eye: Color = Color(0, 0, 0, 0)) -> void:
	if skin.has("art"):
		PixelSkins.draw(ci, c, r, skin, time, look, eye)
		return
	var bone := bone_color(skin, time)
	if eye.a == 0.0:
		eye = eye_color(skin, time)
	if skin.has("look"):
		LookArt.draw(ci, c, r, skin["look"], bone, eye, time, look)
		return
	if skin.get("fx", "") == "ghost":
		_draw_ghost_wisps(ci, c, r, bone, time, look)
	draw_hat_back(ci, c, r, str(skin.get("hat", "")), time, look)
	SkullArt.draw_skull(ci, c, r, bone, eye, look)
	draw_hat(ci, c, r, str(skin.get("hat", "")), time, look)


## A soft glow and little wisps of spirit trailing behind the head.
static func _draw_ghost_wisps(ci: CanvasItem, c: Vector2, r: float, bone: Color, time: float, look: float) -> void:
	ci.draw_circle(c + Vector2(0, -r * 0.1), r * 1.6, Color(bone, 0.10))
	ci.draw_circle(c + Vector2(0, -r * 0.1), r * 1.3, Color(bone, 0.12))
	var back := -1.0 if look > 0.05 else 1.0
	for i in 4:
		var t := float(i + 1)
		var p := c + Vector2(back * r * (0.7 + t * 0.42), r * (0.1 + sin(time * 5.0 + t) * 0.18))
		ci.draw_circle(p, r * (0.5 - t * 0.09), Color(bone, 0.42 - t * 0.08))


## The parts of a hat that go behind the head (the turkey's tail feathers).
static func draw_hat_back(ci: CanvasItem, c: Vector2, r: float, hat: String, time: float, look: float = 0.0) -> void:
	if hat.begins_with("hh_"):
		_draw_hallow_back(ci, c, r, hat, time, look)
		return
	if hat.begins_with("bp_"):
		SeasonHats.draw_back(ci, c, r, hat, time, look)
		return
	if hat == "turkey":
		var cols := [Color("c0392b"), Color("ff8c2a"), Color("ffd166"), Color("ff8c2a"), Color("c0392b")]
		var base := c + Vector2(0, -r * 0.1)
		for i in 5:
			var a := -PI * 0.5 + (i - 2) * 0.42 + sin(time * 2.0) * 0.03
			var d := Vector2(cos(a), sin(a))
			var side := Vector2(-d.y, d.x)
			var tip := base + d * r * 1.75
			ci.draw_colored_polygon(PackedVector2Array([base + side * r * 0.22, tip + side * r * 0.26,
				tip + d * r * 0.18, tip - side * r * 0.26, base - side * r * 0.22]), cols[i])
			ci.draw_circle(tip - d * r * 0.1, r * 0.1, Color("3a2a1a"))


## Hats sit on the top of the head. Only rects, small polygons and a few
## circles, so they're cheap to draw every frame.
static func draw_hat(ci: CanvasItem, c: Vector2, r: float, hat: String, time: float, look: float = 0.0) -> void:
	if hat == "":
		return
	if hat.begins_with("hh_"):
		_draw_hallow_front(ci, c, r, hat, time, look)
		return
	if hat.begins_with("bp_"):
		SeasonHats.draw_front(ci, c, r, hat, time, look)
		return
	var x := c.x + look * r * 0.06
	var by := c.y - r * 0.8  # where a hat sits on the head
	match hat:
		"party":
			var cone := PackedVector2Array([Vector2(x - r * 0.5, by + r * 0.05),
				Vector2(x + r * 0.45, by + r * 0.05), Vector2(x + r * 0.15, by - r * 1.3)])
			ci.draw_colored_polygon(cone, Color("ff5fa2"))
			ci.draw_colored_polygon(PackedVector2Array([Vector2(x - r * 0.5, by + r * 0.05),
				Vector2(x - r * 0.08, by + r * 0.05), Vector2(x + r * 0.15, by - r * 1.3)]), Color("ff8cc0"))
			ci.draw_circle(Vector2(x - r * 0.12, by - r * 0.35), r * 0.09, Color("ffd166"))
			ci.draw_circle(Vector2(x + r * 0.15, by - r * 0.6), r * 0.09, Color("5ef2c2"))
			ci.draw_circle(Vector2(x + r * 0.15, by - r * 1.3), r * 0.17, Color("ffd166"))
		"crown":
			var gold := Color("ffc43d")
			var y := by - r * 0.05
			ci.draw_colored_polygon(PackedVector2Array([
				Vector2(x - r * 0.62, y + r * 0.1), Vector2(x - r * 0.62, y - r * 0.8),
				Vector2(x - r * 0.3, y - r * 0.38), Vector2(x, y - r * 0.92),
				Vector2(x + r * 0.3, y - r * 0.38), Vector2(x + r * 0.62, y - r * 0.8),
				Vector2(x + r * 0.62, y + r * 0.1)]), gold)
			ci.draw_rect(Rect2(x - r * 0.62, y - r * 0.12, r * 1.24, r * 0.22), gold.darkened(0.2))
			ci.draw_circle(Vector2(x, y - r * 0.01), r * 0.1, Color("e63946"))
			ci.draw_circle(Vector2(x - r * 0.36, y - r * 0.01), r * 0.08, Color("2ec4ff"))
			ci.draw_circle(Vector2(x + r * 0.36, y - r * 0.01), r * 0.08, Color("7cff6b"))
		"tophat":
			var black := Color("1d1a26")
			ci.draw_rect(Rect2(x - r * 0.85, by - r * 0.1, r * 1.7, r * 0.2), black)
			ci.draw_rect(Rect2(x - r * 0.5, by - r * 1.15, r * 1.0, r * 1.1), black)
			ci.draw_rect(Rect2(x - r * 0.5, by - r * 0.38, r * 1.0, r * 0.2), Color("e63946"))
			ci.draw_rect(Rect2(x - r * 0.42, by - r * 1.1, r * 0.14, r * 0.6), Color(1, 1, 1, 0.12))
		"witch":
			var hat_c := Color("3b2160")
			ci.draw_colored_polygon(_ellipse(Vector2(x, by), r * 1.05, r * 0.2, 12), hat_c.darkened(0.2))
			ci.draw_colored_polygon(PackedVector2Array([
				Vector2(x - r * 0.55, by), Vector2(x + r * 0.55, by), Vector2(x + r * 0.35, by - r * 0.9),
				Vector2(x + r * 0.95, by - r * 1.45), Vector2(x + r * 0.05, by - r * 1.0)]), hat_c)
			ci.draw_colored_polygon(PackedVector2Array([
				Vector2(x - r * 0.46, by - r * 0.15), Vector2(x + r * 0.52, by - r * 0.15),
				Vector2(x + r * 0.48, by - r * 0.3), Vector2(x - r * 0.37, by - r * 0.3)]), Color("7cff6b"))
		"horns":
			var horn := Color("5a0e18")
			for s in [-1.0, 1.0]:
				ci.draw_colored_polygon(PackedVector2Array([
					Vector2(x + s * r * 0.62, by + r * 0.25), Vector2(x + s * r * 0.28, by + r * 0.02),
					Vector2(x + s * r * 0.58, by - r * 0.4), Vector2(x + s * r * 0.95, by - r * 0.85),
					Vector2(x + s * r * 0.82, by - r * 0.28)]), horn)
		"halo":
			var hy := by - r * 0.6 + sin(time * 3.0) * r * 0.08
			var ring := _ellipse(Vector2(x, hy), r * 0.72, r * 0.2, 18)
			ring.append(ring[0])
			ci.draw_polyline(ring, Color("ffe08a", 0.3), maxf(2.0, r * 0.32))
			ci.draw_polyline(ring, Color("ffe08a"), maxf(1.5, r * 0.14))
		"bow":
			var b := Vector2(x + r * 0.5, by - r * 0.05)
			var pink := Color("ff5fa2")
			ci.draw_colored_polygon(PackedVector2Array([b, b + Vector2(-r * 0.5, -r * 0.34), b + Vector2(-r * 0.5, r * 0.3)]), pink)
			ci.draw_colored_polygon(PackedVector2Array([b, b + Vector2(r * 0.5, r * 0.3), b + Vector2(r * 0.5, -r * 0.34)]), pink)
			ci.draw_circle(b, r * 0.15, pink.darkened(0.25))
		"beanie":
			var blue := Color("3a7bd5")
			ci.draw_colored_polygon(_dome(Vector2(x, by + r * 0.1), r * 0.84, r * 0.78, 12), blue)
			ci.draw_rect(Rect2(x - r * 0.88, by - r * 0.05, r * 1.76, r * 0.3), Color("e8f4ff"))
			ci.draw_circle(Vector2(x, by - r * 0.72), r * 0.24, Color("e8f4ff"))
		"cap":
			var red := Color("e63946")
			var s := -1.0 if look < -0.05 else 1.0
			ci.draw_colored_polygon(_dome(Vector2(x, by + r * 0.15), r * 0.82, r * 0.7, 12), red)
			ci.draw_colored_polygon(PackedVector2Array([
				Vector2(x + s * r * 0.3, by + r * 0.02), Vector2(x + s * r * 1.2, by + r * 0.1),
				Vector2(x + s * r * 1.15, by + r * 0.24), Vector2(x + s * r * 0.3, by + r * 0.24)]), red.darkened(0.3))
			ci.draw_circle(Vector2(x, by - r * 0.52), r * 0.1, red.darkened(0.3))
		"turkey":
			# beak and wattle (the feathers are drawn behind the head)
			var n := Vector2(x + look * r * 0.08, c.y + r * 0.42)
			var s := 1.0 if look >= 0.0 else -1.0
			ci.draw_colored_polygon(PackedVector2Array([n + Vector2(-s * r * 0.14, -r * 0.14),
				n + Vector2(s * r * 0.34, r * 0.02), n + Vector2(-s * r * 0.14, r * 0.12)]), Color("ffb020"))
			ci.draw_colored_polygon(PackedVector2Array([n + Vector2(0, r * 0.08), n + Vector2(s * r * 0.12, r * 0.12),
				n + Vector2(s * r * 0.06, r * 0.5), n + Vector2(-s * r * 0.04, r * 0.44)]), Color("e63946"))
		"pilgrim":
			var black := Color("1d1a26")
			ci.draw_rect(Rect2(x - r * 0.95, by - r * 0.08, r * 1.9, r * 0.18), black)
			ci.draw_colored_polygon(PackedVector2Array([Vector2(x - r * 0.58, by), Vector2(x + r * 0.58, by),
				Vector2(x + r * 0.46, by - r * 1.05), Vector2(x - r * 0.46, by - r * 1.05)]), black)
			ci.draw_rect(Rect2(x - r * 0.56, by - r * 0.34, r * 1.12, r * 0.22), Color("4a3a2a"))
			ci.draw_rect(Rect2(x - r * 0.17, by - r * 0.4, r * 0.34, r * 0.34), Color("ffd166"))
			ci.draw_rect(Rect2(x - r * 0.08, by - r * 0.31, r * 0.16, r * 0.16), Color("4a3a2a"))
		"pie":
			# a slice of pumpkin pie with a blob of cream
			var y := by - r * 0.05
			ci.draw_colored_polygon(PackedVector2Array([Vector2(x - r * 0.75, y + r * 0.08),
				Vector2(x + r * 0.75, y + r * 0.08), Vector2(x + r * 0.75, y - r * 0.32),
				Vector2(x - r * 0.75, y - r * 0.12)]), Color("ff8c2a"))
			ci.draw_rect(Rect2(x - r * 0.8, y - r * 0.02, r * 1.6, r * 0.2), Color("c98a4a"))
			ci.draw_colored_polygon(PackedVector2Array([Vector2(x + r * 0.6, y + r * 0.08),
				Vector2(x + r * 0.86, y + r * 0.08), Vector2(x + r * 0.86, y - r * 0.4), Vector2(x + r * 0.6, y - r * 0.36)]), Color("c98a4a"))
			ci.draw_circle(Vector2(x - r * 0.05, y - r * 0.38), r * 0.24, Color("fff8ec"))
			ci.draw_circle(Vector2(x + r * 0.12, y - r * 0.5), r * 0.16, Color("fff8ec"))
		"santa":
			var red := Color("e0303a")
			var s := -1.0 if look < -0.05 else 1.0
			var tip := Vector2(x + s * r * 1.0, by - r * 0.45 + sin(time * 3.0) * r * 0.05)
			# flops over to the side the skull is looking
			ci.draw_colored_polygon(PackedVector2Array([Vector2(x - s * r * 0.7, by + r * 0.05),
				Vector2(x + s * r * 0.7, by + r * 0.05), Vector2(x + s * r * 0.55, by - r * 0.55), tip,
				Vector2(x + s * r * 0.2, by - r * 1.05)]), red)
			ci.draw_rect(Rect2(x - r * 0.82, by - r * 0.1, r * 1.64, r * 0.3), Color("ffffff"))
			ci.draw_circle(tip, r * 0.2, Color("ffffff"))
			# a fluffy white beard under the jaw
			for i in 5:
				var bx := x + (i - 2) * r * 0.28
				ci.draw_circle(Vector2(bx, c.y + r * (0.86 - absf(i - 2) * 0.12)), r * 0.22, Color("ffffff"))
		"antlers":
			var brown := Color("7a4e2a")
			var w := maxf(1.5, r * 0.13)
			for s in [-1.0, 1.0]:
				var b := Vector2(x + s * r * 0.4, by + r * 0.05)
				var t := b + Vector2(s * r * 0.45, -r * 0.95)
				ci.draw_line(b, t, brown, w)
				ci.draw_line(b.lerp(t, 0.45), b.lerp(t, 0.45) + Vector2(s * r * 0.4, -r * 0.2), brown, w)
				ci.draw_line(b.lerp(t, 0.7), b.lerp(t, 0.7) + Vector2(-s * r * 0.15, -r * 0.35), brown, w)
			# the shiny red nose
			var n := Vector2(x + look * r * 0.08, c.y + r * 0.38)
			ci.draw_circle(n, r * 0.3, Color(1.0, 0.2, 0.2, 0.25 + 0.15 * sin(time * 4.0)))
			ci.draw_circle(n, r * 0.17, Color("ff2a2a"))
			ci.draw_circle(n + Vector2(-r * 0.05, -r * 0.05), r * 0.06, Color(1, 1, 1, 0.8))
		"snowman":
			var black := Color("1d1a26")
			ci.draw_rect(Rect2(x - r * 0.75, by - r * 0.08, r * 1.5, r * 0.16), black)
			ci.draw_rect(Rect2(x - r * 0.44, by - r * 0.85, r * 0.88, r * 0.8), black)
			ci.draw_rect(Rect2(x - r * 0.44, by - r * 0.28, r * 0.88, r * 0.16), Color("2e9e4a"))
			# carrot nose, pointing the way it looks
			var n := Vector2(x + look * r * 0.08, c.y + r * 0.4)
			var s := 1.0 if look >= 0.0 else -1.0
			ci.draw_colored_polygon(PackedVector2Array([n + Vector2(0, -r * 0.1),
				n + Vector2(s * r * 0.55, r * 0.02), n + Vector2(0, r * 0.1)]), Color("ff8c2a"))
			# scarf
			var red := Color("e0303a")
			ci.draw_rect(Rect2(c.x - r * 0.7, c.y + r * 0.78, r * 1.4, r * 0.2), red)
			ci.draw_rect(Rect2(c.x - s * r * 0.45 - r * 0.12, c.y + r * 0.82, r * 0.24, r * 0.3), red.darkened(0.15))
		"firework":
			# a rocket standing on the head, and a burst of sparks over it every second
			var red := Color("e0303a")
			ci.draw_rect(Rect2(x - r * 0.2, by - r * 0.8, r * 0.4, r * 0.85), red)
			ci.draw_rect(Rect2(x - r * 0.2, by - r * 0.5, r * 0.4, r * 0.14), Color("ffffff"))
			ci.draw_colored_polygon(PackedVector2Array([Vector2(x - r * 0.28, by - r * 0.78),
				Vector2(x + r * 0.28, by - r * 0.78), Vector2(x, by - r * 1.18)]), Color("ffd166"))
			for s in [-1.0, 1.0]:
				ci.draw_colored_polygon(PackedVector2Array([Vector2(x + s * r * 0.2, by - r * 0.3),
					Vector2(x + s * r * 0.42, by + r * 0.05), Vector2(x + s * r * 0.2, by + r * 0.05)]), Color("3a7bd5"))
			var t := fmod(time, 1.1) / 1.1
			var hub := Vector2(x, by - r * 1.75)
			var spark_cols := [Color("ffd166"), Color("ff5fa2"), Color("5ef2c2"), Color("7cff6b")]
			var col: Color = spark_cols[int(time / 1.1) % spark_cols.size()]
			var spread := r * (0.15 + t * 0.6)
			var size := maxf(1.0, r * 0.18 * (1.0 - t * 0.5))
			var fade := 1.0 - maxf(0.0, t - 0.5) * 2.0
			for i in 8:
				var a := TAU * i / 8.0
				var p := hub + Vector2(cos(a), sin(a)) * spread
				ci.draw_rect(Rect2(p.x - size * 0.5, p.y - size * 0.5, size, size), Color(col, fade))
				var q := hub + Vector2(cos(a), sin(a)) * spread * 0.55
				ci.draw_rect(Rect2(q.x - size * 0.3, q.y - size * 0.3, size * 0.6, size * 0.6), Color(1, 1, 1, fade * 0.8))
		"clock":
			# a gold alarm clock: the minute hand sweeps round to midnight
			var gold := Color("ffc43d")
			var cc := Vector2(x, by - r * 0.55)
			for s in [-1.0, 1.0]:
				ci.draw_circle(cc + Vector2(s * r * 0.42, -r * 0.42), r * 0.18, gold.darkened(0.15))
				ci.draw_line(cc + Vector2(s * r * 0.3, r * 0.4), cc + Vector2(s * r * 0.42, r * 0.58), gold.darkened(0.3), maxf(1.5, r * 0.1))
			ci.draw_circle(cc, r * 0.58, gold)
			ci.draw_circle(cc, r * 0.46, Color("fff8ec"))
			for i in 4:
				var a := TAU * i / 4.0
				var m := cc + Vector2(sin(a), -cos(a)) * r * 0.36
				ci.draw_rect(Rect2(m.x - r * 0.04, m.y - r * 0.04, r * 0.08, r * 0.08), Color("1d1a26"))
			var w := maxf(1.2, r * 0.08)
			ci.draw_line(cc, cc + Vector2(0, -r * 0.24), Color("1d1a26"), w)
			var ma := fmod(time * 0.6, TAU)
			ci.draw_line(cc, cc + Vector2(sin(ma), -cos(ma)) * r * 0.36, Color("e0303a"), w)
		"confetti":
			# a glittery gold top hat, with confetti falling round the head
			var gold := Color("ffc43d")
			ci.draw_rect(Rect2(x - r * 0.8, by - r * 0.08, r * 1.6, r * 0.16), gold.darkened(0.2))
			ci.draw_rect(Rect2(x - r * 0.46, by - r * 1.02, r * 0.92, r * 0.96), gold)
			ci.draw_rect(Rect2(x - r * 0.46, by - r * 0.32, r * 0.92, r * 0.16), Color("ff5fa2"))
			for i in 4:
				var twinkle := 0.5 + 0.5 * sin(time * 5.0 + i * 1.7)
				var g := Vector2(x - r * 0.3 + (i % 2) * r * 0.5 + i * r * 0.04, by - r * (0.5 + 0.18 * floorf(i / 2.0)))
				var gs := r * 0.08 * (0.5 + twinkle)
				ci.draw_rect(Rect2(g.x - gs * 0.5, g.y - gs * 0.5, gs, gs), Color(1, 1, 1, 0.5 + 0.5 * twinkle))
			var bits := [Color("ff5fa2"), Color("5ef2c2"), Color("ffd166"), Color("6ec8ff"), Color("7cff6b"), Color("c77dff")]
			for i in 6:
				var fall := fmod(time * 0.5 + i * 0.37, 1.0)
				var px := c.x + (float(i) - 2.5) * r * 0.42 + sin(time * 3.0 + i) * r * 0.1
				var py := c.y - r * 1.3 + fall * r * 2.4
				var wide := r * 0.22 * absf(cos(time * 6.0 + i))
				ci.draw_rect(Rect2(px - wide * 0.5, py - r * 0.06, maxf(1.0, wide), r * 0.12), Color(bits[i], 1.0 - fall * 0.5))
		"stem":
			var top := c.y - r * 1.15
			ci.draw_rect(Rect2(x - r * 0.1, top - r * 0.38, r * 0.22, r * 0.45), Color("5a3a1a"))
			ci.draw_colored_polygon(PackedVector2Array([Vector2(x + r * 0.1, top - r * 0.12),
				Vector2(x + r * 0.62, top - r * 0.46), Vector2(x + r * 0.5, top + r * 0.02)]), Color("4caf3a"))


# ---------------------------------------------------------------------
#  Hallow Heads collab: costumes for heads from a friend's game
# ---------------------------------------------------------------------
## Behind the head: hoods, capes, a loose bandage, auras.
static func _draw_hallow_back(ci: CanvasItem, c: Vector2, r: float, hat: String, time: float, look: float) -> void:
	var back := -1.0 if look > 0.05 else 1.0  # the side away from where it looks
	match hat:
		"hh_mask":
			# a dark hood round the white mask
			var hood := Color("2a2438")
			ci.draw_colored_polygon(_ellipse(c + Vector2(0, -r * 0.1), r * 1.32, r * 1.38, 20), hood.darkened(0.35))
			ci.draw_colored_polygon(_ellipse(c + Vector2(0, -r * 0.12), r * 1.22, r * 1.28, 20), hood)
		"hh_shade":
			# a tattered cloak that flaps under the hood
			var cloak := Color("1e2232")
			var pts := _arc_points(c + Vector2(0, -r * 0.2), r * 1.15, PI, TAU, 10)
			var n := 7
			for i in n + 1:
				var t := float(i) / n
				var px := r * 1.15 - t * r * 2.3
				var py := r * (1.15 if i % 2 == 0 else 0.8) + sin(time * 4.0 + i) * r * 0.08
				pts.append(c + Vector2(px, py))
			ci.draw_colored_polygon(pts, cloak)
		"hh_fang":
			# a tall cape collar, red inside
			for side in [-1.0, 1.0]:
				ci.draw_colored_polygon(PackedVector2Array([c + Vector2(side * r * 0.35, r * 0.85),
					c + Vector2(side * r * 1.35, -r * 0.25), c + Vector2(side * r * 1.15, r * 0.95)]), Color("14101c"))
				ci.draw_colored_polygon(PackedVector2Array([c + Vector2(side * r * 0.45, r * 0.8),
					c + Vector2(side * r * 1.2, -r * 0.05), c + Vector2(side * r * 1.05, r * 0.85)]), Color("b01a30"))
		"hh_wrapz":
			# a loose bandage end, waving behind
			var pts := PackedVector2Array()
			for i in 6:
				var t := float(i) / 5.0
				pts.append(c + Vector2(back * r * (0.6 + t * 1.1), r * (0.15 + t * 0.15) + sin(time * 6.0 + t * 3.0) * r * 0.18 * t))
			ci.draw_polyline(pts, Color("c8b88e"), maxf(2.0, r * 0.26))
		"hh_reaper":
			# the big dark hood
			var hood := Color("2a2a36")
			var pts := PackedVector2Array([c + Vector2(-r * 1.3, r * 1.15)])
			pts.append_array(_arc_points(c + Vector2(0, -r * 0.15), r * 1.3, PI, TAU, 12))
			pts.append(c + Vector2(r * 1.3, r * 1.15))
			ci.draw_colored_polygon(pts, hood)
			# the peak of the hood
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-r * 0.5, -r * 1.25),
				c + Vector2(back * r * 0.55, -r * 1.75), c + Vector2(r * 0.5, -r * 1.25)]), hood)
		"hh_voidcrown":
			ci.draw_circle(c + Vector2(0, -r * 0.15), r * 1.4, Color(0.62, 0.3, 1.0, 0.12 + 0.05 * sin(time * 2.0)))


## In front of the head: masks, hair, goggles, drips and flames.
static func _draw_hallow_front(ci: CanvasItem, c: Vector2, r: float, hat: String, time: float, look: float) -> void:
	var x := c.x + look * r * 0.06
	var ex := look * r * 0.14  # how far the eyes are turned
	var s := 1.0 if look >= 0.0 else -1.0
	var dark := Color("0b0a10")
	var top := c + Vector2(0, -r * 0.15)  # centre of the cranium
	match hat:
		"hh_mask":
			# a crack, and a dark drip from one eye
			ci.draw_polyline(PackedVector2Array([top + Vector2(r * 0.5, -r * 0.82), top + Vector2(r * 0.3, -r * 0.45),
				top + Vector2(r * 0.55, -r * 0.25), top + Vector2(r * 0.42, 0.0)]), Color("5e584c"), maxf(1.0, r * 0.07))
			var drip := 0.18 + 0.1 * sin(time * 1.5)
			ci.draw_rect(Rect2(c.x - r * 0.46 + ex, c.y + r * 0.3, r * 0.1, r * drip), dark)
			ci.draw_circle(Vector2(c.x - r * 0.41 + ex, c.y + r * (0.32 + drip)), r * 0.07, dark)
		"hh_bonesy":
			# a crack on top and a red glow in the eyes
			ci.draw_polyline(PackedVector2Array([top + Vector2(-r * 0.25, -r * 1.0), top + Vector2(-r * 0.1, -r * 0.65),
				top + Vector2(-r * 0.32, -r * 0.42), top + Vector2(-r * 0.22, -r * 0.28)]), Color("6e6553"), maxf(1.0, r * 0.07))
			for side in [-1.0, 1.0]:
				ci.draw_circle(c + Vector2(side * r * 0.4 + ex + look * r * 0.06, r * 0.1), r * 0.2, Color(1.0, 0.15, 0.15, 0.3))
		"hh_shade":
			# the front edge of the hood
			ci.draw_arc(top, r * 1.05, PI * 1.08, PI * 1.92, 12, Color("1e2232"), maxf(2.0, r * 0.22))
		"hh_stitches":
			var thread := Color("3a2810")
			var w := maxf(1.0, r * 0.07)
			# sack cloth lines
			for i in 4:
				var dy := (-0.75 + i * 0.25) * r
				var half := sqrt(maxf(0.0, r * r - dy * dy)) * 0.9
				ci.draw_line(top + Vector2(-half, dy), top + Vector2(half, dy + r * 0.04), Color(0.24, 0.16, 0.08, 0.22), w)
			# a button for one eye, a stitched X for the other
			var le := c + Vector2(-r * 0.4 + ex, r * 0.08)
			ci.draw_circle(le, r * 0.27, Color("5a5460"))
			ci.draw_circle(le, r * 0.2, Color("6a6470"))
			for d in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
				ci.draw_circle(le + d * r * 0.06, r * 0.035, dark)
			var re := c + Vector2(r * 0.4 + ex, r * 0.08)
			ci.draw_rect(Rect2(re - Vector2(r * 0.29, r * 0.29), Vector2(r * 0.58, r * 0.58)), Color("d2b282"))
			ci.draw_line(re + Vector2(-r * 0.2, -r * 0.2), re + Vector2(r * 0.2, r * 0.2), thread, maxf(1.5, r * 0.1))
			ci.draw_line(re + Vector2(r * 0.2, -r * 0.2), re + Vector2(-r * 0.2, r * 0.2), thread, maxf(1.5, r * 0.1))
			# a stitched smile across the teeth
			var m0 := c + Vector2(-r * 0.45, r * 0.68)
			var m1 := c + Vector2(r * 0.45, r * 0.68)
			ci.draw_line(m0, m1, thread, w)
			for i in 5:
				var p := m0.lerp(m1, (i + 0.5) / 5.0)
				ci.draw_line(p + Vector2(0, -r * 0.1), p + Vector2(0, r * 0.1), thread, w)
			# the tied-off top of the sack
			ci.draw_colored_polygon(PackedVector2Array([Vector2(x - r * 0.22, c.y - r * 1.05),
				Vector2(x + r * 0.22, c.y - r * 1.05), Vector2(x + r * 0.08, c.y - r * 1.5)]), Color("b08a50"))
		"hh_fang":
			# slicked-back hair with a pointy middle
			var pts := _arc_points(top, r * 1.03, PI * 1.02, PI * 1.98, 12)
			pts.append(top + Vector2(r * 0.85, -r * 0.1))
			pts.append(Vector2(x + r * 0.3, top.y - r * 0.5))
			pts.append(Vector2(x, top.y - r * 0.15))
			pts.append(Vector2(x - r * 0.3, top.y - r * 0.5))
			pts.append(top + Vector2(-r * 0.85, -r * 0.1))
			ci.draw_colored_polygon(pts, Color("1a1424"))
			ci.draw_arc(top + Vector2(-r * 0.05, -r * 0.1), r * 0.7, PI * 1.25, PI * 1.5, 6, Color(0.63, 0.59, 0.78, 0.5), maxf(1.0, r * 0.07))
			# fangs
			for side in [-1.0, 1.0]:
				var fx: float = c.x + side * r * 0.2 + ex * 0.4
				ci.draw_colored_polygon(PackedVector2Array([Vector2(fx - r * 0.08, c.y + r * 0.84),
					Vector2(fx + r * 0.08, c.y + r * 0.84), Vector2(fx, c.y + r * 1.08)]), Color("ffffff"))
		"hh_wrapz":
			# bandages wrapped round the head (the eyes peek out between them)
			var band := Color("b8a67a")
			for dy in [-0.8, -0.48, 0.5]:
				var yy: float = dy * r
				var half := sqrt(maxf(0.0, r * r - yy * yy))
				var tilt := r * 0.08 * (1.0 if dy < 0.0 else -1.0)
				ci.draw_line(top + Vector2(-half, yy - tilt), top + Vector2(half, yy + tilt), band, maxf(1.5, r * 0.13))
			ci.draw_line(c + Vector2(-r * 0.56, r * 0.48), c + Vector2(r * 0.56, r * 0.4), band, maxf(1.5, r * 0.13))
		"hh_rotter":
			# a few hairs, rotten spots, and one bulging eyeball
			for i in 4:
				var hx := x + (i - 1.5) * r * 0.25
				ci.draw_line(Vector2(hx, c.y - r * 1.05), Vector2(hx - r * 0.12 + sin(time * 2.0 + i) * r * 0.06, c.y - r * 1.45),
					Color("1a1a16"), maxf(1.0, r * 0.06))
			ci.draw_colored_polygon(_ellipse(top + Vector2(-r * 0.5, -r * 0.45), r * 0.2, r * 0.13, 8), Color(0.24, 0.12, 0.16, 0.45))
			ci.draw_colored_polygon(_ellipse(top + Vector2(r * 0.55, -r * 0.6), r * 0.13, r * 0.1, 8), Color(0.24, 0.12, 0.16, 0.45))
			var re := c + Vector2(r * 0.4 + ex, r * 0.06)
			ci.draw_circle(re, r * 0.3, Color("f4ecdc"))
			ci.draw_line(re + Vector2(-r * 0.28, r * 0.05), re + Vector2(-r * 0.1, 0), Color(0.7, 0.08, 0.12, 0.8), maxf(1.0, r * 0.04))
			ci.draw_line(re + Vector2(r * 0.25, -r * 0.15), re + Vector2(r * 0.08, -r * 0.06), Color(0.7, 0.08, 0.12, 0.8), maxf(1.0, r * 0.04))
			ci.draw_circle(re + Vector2(look * r * 0.1, r * 0.03), r * 0.12, dark)
		"hh_wick":
			# melted wax running down from the top, a wick and its flame
			var wax := Color("fffbee")
			ci.draw_colored_polygon(_ellipse(top + Vector2(0, -r * 0.82), r * 0.62, r * 0.2, 12), wax)
			for d in [[-0.5, 0.45], [0.42, 0.65], [0.05, 0.32]]:
				var dx: float = d[0] * r
				var dl: float = d[1] * r
				ci.draw_rect(Rect2(top.x + dx - r * 0.08, top.y - r * 0.85, r * 0.16, dl), wax)
				ci.draw_circle(Vector2(top.x + dx, top.y - r * 0.85 + dl), r * 0.08, wax)
			var wick_top := Vector2(x, c.y - r * 1.5)
			ci.draw_line(Vector2(x, c.y - r * 1.12), wick_top, Color("222222"), maxf(1.0, r * 0.08))
			var flick := sin(time * 14.0) * 0.8 + sin(time * 23.0) * 0.5
			var tip := wick_top + Vector2(flick * r * 0.08, -r * 0.75)
			ci.draw_circle(wick_top + Vector2(0, -r * 0.25), r * 0.5, Color(1.0, 0.68, 0.16, 0.18))
			ci.draw_colored_polygon(PackedVector2Array([wick_top + Vector2(0, r * 0.05), wick_top + Vector2(-r * 0.2, -r * 0.2),
				tip, wick_top + Vector2(r * 0.2, -r * 0.2)]), Color("ff8a1a"))
			ci.draw_colored_polygon(PackedVector2Array([wick_top, wick_top + Vector2(-r * 0.1, -r * 0.18),
				wick_top.lerp(tip, 0.7), wick_top + Vector2(r * 0.1, -r * 0.18)]), Color("fff8d0"))
		"hh_plague":
			var eye := eye_color({"eye": Color("c8ff8a")}, time)
			# round goggles over the eyes
			for side in [-1.0, 1.0]:
				var p := c + Vector2(side * r * 0.4 + ex, r * 0.08)
				ci.draw_circle(p, r * 0.33, Color("6a5a2a"))
				ci.draw_circle(p, r * 0.23, eye)
				ci.draw_circle(p + Vector2(-r * 0.07, -r * 0.07), r * 0.06, Color(1, 1, 1, 0.7))
			# the long beak, pointing the way it looks
			var n := Vector2(c.x + ex * 0.6, c.y + r * 0.32)
			ci.draw_colored_polygon(PackedVector2Array([n + Vector2(-s * r * 0.2, -r * 0.1), n + Vector2(s * r * 0.2, -r * 0.12),
				n + Vector2(s * r * 1.15, r * 0.6), n + Vector2(-s * r * 0.1, r * 0.42)]), Color("c8c0a0"))
			ci.draw_line(n + Vector2(s * r * 0.1, r * 0.15), n + Vector2(s * r * 1.1, r * 0.58), Color("8a8060"), maxf(1.0, r * 0.06))
			# a wide black hat
			var hy := c.y - r * 0.95
			var black := Color("1a1a14")
			ci.draw_colored_polygon(_ellipse(Vector2(x, hy), r * 1.25, r * 0.2, 14), black)
			ci.draw_rect(Rect2(x - r * 0.55, hy - r * 0.75, r * 1.1, r * 0.75), black)
			ci.draw_rect(Rect2(x - r * 0.55, hy - r * 0.3, r * 1.1, r * 0.16), Color("3a3a2a"))
		"hh_reaper":
			# the hood's edge comes down over the forehead
			var pts := _arc_points(top, r * 1.08, PI * 1.0, PI * 2.0, 14)
			pts.append(top + Vector2(r * 0.75, -r * 0.2))
			pts.append(top + Vector2(r * 0.4, -r * 0.55))
			pts.append(top + Vector2(0, -r * 0.62))
			pts.append(top + Vector2(-r * 0.4, -r * 0.55))
			pts.append(top + Vector2(-r * 0.75, -r * 0.2))
			ci.draw_colored_polygon(pts, Color("2a2a36"))
		"hh_voidcrown":
			# a crown of spikes floating over the head
			var bob := sin(time * 2.0) * r * 0.08
			var purple := Color("c890ff")
			for k in [[-0.62, 0.35], [-0.32, 0.5], [0.0, 0.66], [0.32, 0.5], [0.62, 0.35]]:
				var kx: float = x + k[0] * r
				var kb: float = c.y - r * 1.3 + bob + absf(k[0]) * r * 0.25
				ci.draw_colored_polygon(PackedVector2Array([Vector2(kx - r * 0.12, kb), Vector2(kx + r * 0.12, kb),
					Vector2(kx, kb - k[1] * r)]), purple)
		"hh_olive":
			# a stem and leaf on top, and a mouth that screams now and then
			ci.draw_rect(Rect2(x - r * 0.08, c.y - r * 1.5, r * 0.18, r * 0.4), Color("4a3a1a"))
			ci.draw_colored_polygon(_ellipse(Vector2(x + r * 0.38, c.y - r * 1.42), r * 0.32, r * 0.13, 10), Color("7a9a5a"))
			var scream := clampf((sin(time * 2.0) - 0.4) * 2.5, 0.0, 1.0)
			if scream > 0.0:
				ci.draw_colored_polygon(_ellipse(Vector2(c.x + ex * 0.4, c.y + r * 0.66), r * 0.26, r * (0.08 + 0.22 * scream), 12), Color("3a0a10"))


## Points along a circle from angle a0 to a1 (radians, clockwise on screen).
static func _arc_points(centre: Vector2, radius: float, a0: float, a1: float, n: int) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in n + 1:
		var a := lerpf(a0, a1, float(i) / n)
		pts.append(centre + Vector2(cos(a), sin(a)) * radius)
	return pts


## Top half of an ellipse, closed along its flat bottom.
static func _dome(centre: Vector2, rx: float, ry: float, n: int) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in n + 1:
		var a := PI + PI * float(i) / n
		pts.append(centre + Vector2(cos(a) * rx, sin(a) * ry))
	return pts


static func _ellipse(centre: Vector2, rx: float, ry: float, n: int) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in n:
		var a := TAU * float(i) / n
		pts.append(centre + Vector2(cos(a) * rx, sin(a) * ry))
	return pts


static func format_gems(n: int) -> String:
	var s := str(absi(n))
	var out := ""
	while s.length() > 3:
		out = "," + s.right(3) + out
		s = s.left(s.length() - 3)
	return ("-" if n < 0 else "") + s + out
