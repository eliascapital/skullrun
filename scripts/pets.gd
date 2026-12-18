extends RefCounted
## Pets (title screen → SHOP → PETS). A pet follows the skull through levels.
##
## How you get one: open the PET PACK (it picks a pet by its "chance", like the
## skin packs), then pay the pet's "cost" to ACTIVATE it. Only activated pets
## can come with you, and only one at a time (Game.pet_id).
##
## A pet's entry:
##   rarity, chance   its rarity (RARITIES) and its chance in the pet pack (%)
##   cost             gems to activate it once you've got it
##   how              one line for the shop
##   buff, amount     the little pets: "gems" (+amount gems when you finish a
##                    level), "speed" / "jump" (run / jump that much more, ×)
##   hp, revive       pets that can be beaten (scripts/objects/pet.gd): their
##                    health against enemies, and gems to bring them back
##   scared           afraid of bosses: it runs off when a boss fight starts
##   horde_only       only comes with you in THE HORDE
##   lives            extra lives in THE HORDE (the Angel Soldier)
##   admin            not in the pack: only admins can activate it (a player who
##                    has a team skin, Game.is_admin())
##   size             how big it's drawn in levels (pixels per art pixel)
##   pair             two animals in one pet: each gets its own node in a level
##                    (their pictures are these PetArt ids)
## Pictures: scripts/pet_art.gd. What each one does in a level:
## scripts/objects/pet.gd.

const PACK := {"id": "pet_pack", "name": "Pet Pack", "price": 300, "color": Color("7ad39a")}

const NONE := ""  # no pet

## Pet rarities: the skin rarities plus Mythic.
const RARITIES := {
	"common": ["Common", Color("9bd35a")],
	"uncommon": ["Uncommon", Color("ff4040")],
	"rare": ["Rare", Color("5470ff")],
	"epic": ["Epic", Color("e04ce8")],
	"legendary": ["Legendary", Color("ffb31a")],
	"mythic": ["Mythic", Color("2ef0e6")],
}

const PETS := [
	{"id": "pet_rock", "name": "Pet Rock", "rarity": "common", "chance": 23.9, "cost": 500,
		"buff": "gems", "amount": 1, "how": "+1 gem every time you finish a level.", "size": 1.5},
	{"id": "snail", "name": "Snail", "rarity": "common", "chance": 24.0, "cost": 500,
		"buff": "speed", "amount": 0.02, "how": "You run 2% faster. Yes, really!", "size": 1.5},
	{"id": "frog", "name": "Frog", "rarity": "uncommon", "chance": 16.0, "cost": 750,
		"buff": "jump", "amount": 0.02, "how": "You jump 2% higher.", "size": 1.5},
	{"id": "ladybug", "name": "Ladybug", "rarity": "uncommon", "chance": 16.0, "cost": 750,
		"buff": "gems", "amount": 2, "how": "+2 gems every time you finish a level.", "size": 1.5},
	{"id": "owl", "name": "Owl", "rarity": "rare", "chance": 7.0, "cost": 1500,
		"buff": "gems", "amount": 4, "how": "+4 gems every time you finish a level.", "size": 1.5},
	{"id": "bunny", "name": "Bunny", "rarity": "rare", "chance": 7.0, "cost": 1500,
		"buff": "speed", "amount": 0.04, "how": "You run 4% faster.", "size": 1.5},
	{"id": "angel", "name": "Angel Soldier", "rarity": "epic", "chance": 4.0, "cost": 10000,
		"horde_only": true, "lives": 5,
		"how": "Floats over you and gives you 5 extra lives. Only in THE HORDE. Can't attack, can't be beaten.",
		"size": 1.6},
	{"id": "sheep", "name": "Sheep", "rarity": "legendary", "chance": 1.0, "cost": 6500,
		"hp": 50, "revive": 3000, "scared": true,
		"how": "Throws toxic wool that melts enemies, and eats enemies to grow it back. 50 health.",
		"size": 1.9},
	{"id": "robot", "name": "Robot", "rarity": "legendary", "chance": 1.0, "cost": 5000,
		"hp": 25, "revive": 1500, "scared": true,
		"how": "Shoots lasers out of its eyes. 35% of the time it overheats and zaps every enemy near it! 25 health.",
		"size": 1.6},
	{"id": "dino", "name": "Giant Dinosaur", "rarity": "mythic", "cost": 20000, "admin": true,
		"how": "Gobbles up ANY enemy, again and again, and spits eggs that hatch baby dinos. Helps with bosses! Can't be beaten.",
		"size": 2.0},
	{"id": "shifter", "name": "Shapeshifter", "rarity": "mythic", "cost": 50000, "admin": true,
		"how": "Turns into an enemy and hypnotizes it to join your army. Your army comes with you everywhere! Helps with bosses! Can't be beaten.",
		"size": 1.7},
	# elias's cats: one pet, two cats. Mythic, but in the pack (not admins only).
	{"id": "cats", "name": "MJ and Moon", "rarity": "mythic", "chance": 0.1, "cost": 10000,
		"pair": ["cat_mj", "cat_moon"],
		"how": "Two cats who run all over the level and swipe at every enemy they find, then come back to you! Press DOWN on the ground to call them back. Can't be beaten.",
		"size": 1.7},
]

const ARMY_MAX := 8  # the Shapeshifter's army


static func find(id: String) -> Dictionary:
	for p in PETS:
		if p["id"] == id:
			return p
	return {}


static func exists(id: String) -> bool:
	return not find(id).is_empty()


## The pets that can come out of the pet pack.
static func pack_pets() -> Array:
	return PETS.filter(func(p): return p.has("chance"))


static func roll() -> String:
	var pets := pack_pets()
	var total := 0.0
	for p in pets:
		total += float(p["chance"])
	var pick := randf() * total
	for p in pets:
		pick -= float(p["chance"])
		if pick < 0.0:
			return p["id"]
	return pets[0]["id"]


static func rarity_name(id: String) -> String:
	return RARITIES[find(id).get("rarity", "common")][0]


static func rarity_color(id: String) -> Color:
	return RARITIES[find(id).get("rarity", "common")][1]


## Pets that are never beaten and that fight bosses with you.
static func brave(id: String) -> bool:
	return not find(id).get("scared", false) and not find(id).get("horde_only", false)
