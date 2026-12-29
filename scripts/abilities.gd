extends RefCounted
## Skin abilities: what a skin can do besides looking good. A skin lists them
## in its "abilities" (scripts/skins.gd); a legendary pack skin's single
## "power" counts as a one-ability list. The player (scripts/player.gd, under
## "Skin abilities") does the actual work, the HUD shows a badge for each one
## and touch screens get a button for each one that has a key.
##
## To add an ability: add it to LIST and give it a branch in
## `player._use_ability` (and an icon in `draw_icon`).
##
## An ability's entry:
##   name, how      its name and a one-line "how to use it" for the shop
##   cooldown       seconds before it can be used again (after it ends, if it lasts)
##   time           how long it lasts once used (0 = it happens at once)
##   key            false = no key of its own (passive, or held UP for the roll)
##   slot           which key it always sits on (0 = C, 1 = V, 2 = B); others
##                  take the free keys in order
##   hint           what the HUD shows instead of a key letter

const PoopBomb = preload("res://scripts/objects/poop_bomb.gd")
const TrainShot = preload("res://scripts/objects/train_shot.gd")
const UfoBlast = preload("res://scripts/objects/ufo_blast.gd")

const LIST := {
	"fire": {"name": "Dragon fire", "how": "Press C to breathe fire!", "cooldown": 15.0},
	"roll": {"name": "Wall roll", "how": "Hold UP at a wall to roll up it!", "cooldown": 15.0,
		"key": false, "hint": "UP"},
	"triple": {"name": "Triple Jump", "how": "Jump three times before you land!",
		"key": false, "hint": "JUMP"},
	"ufo": {"name": "UFO Blast", "how": "Press C to call your UFO. ZAP! It blasts away the enemies all around you!",
		"cooldown": 15.0},
	"jet": {"name": "Jetpack", "how": "Press C, then hold JUMP to fly up for 3 seconds!",
		"cooldown": 15.0, "time": 3.0},
	"claws": {"name": "Claw Click", "how": "Press C to click your claws: hidden magma, fake walls and vanishing blocks show up for 8 seconds!",
		"cooldown": 15.0, "time": 8.0},
	"spin": {"name": "Tail Spin", "how": "Press C to spin round and whack enemies next to you with your tail!",
		"cooldown": 6.0, "time": 0.5},
	"soul": {"name": "Soul Rush", "how": "Press C to burn with soul fire: run super fast for 6 seconds and soul gems fly to you!",
		"cooldown": 15.0, "time": 6.0},
	"morph": {"name": "Translutional Morph", "how": "Press B to pick who to turn into: any of the team (or back to Skull)!",
		"cooldown": 1.0, "slot": 2},
	"rain": {"name": "Skull Rain", "how": "Can't be hurt for 1 minute, and everything you touch is beaten. Even bosses!",
		"cooldown": 30.0, "time": 60.0},
	"jumps": {"name": "Infinite Jumps", "how": "Jump again and again in the air, as high as you like!",
		"key": false, "hint": "JUMP"},
	"eat": {"name": "Goat Snack", "how": "Eat an enemy to get its power! Press it again to use the power.",
		"cooldown": 1.0},
	"bleat": {"name": "Goat Bleat", "how": "BAAA! Every enemy on the screen is stunned for 5 seconds.",
		"cooldown": 15.0, "time": 5.0},
	"scarecrow": {"name": "Scarecrow", "how": "CAW! Crows stun enemies near you, then be Jett the Scarecrow for 15 seconds. Enemies don't notice you!",
		"cooldown": 10.0, "time": 15.0},
	"bread": {"name": "Bread Boomerang", "how": "Throw bread! It flies through enemies and comes back to you.",
		"cooldown": 0.6},
	"build": {"name": "Master Builder", "how": "Stop the level and move, add or take away blocks and enemies!",
		"cooldown": 1.0},
	"wave": {"name": "Sound Wave", "how": "Sound waves burst out of the ground in front of you and knock out enemies!",
		"cooldown": 2.0},
	"rush": {"name": "Bass Rush", "how": "In the air: charge up and rush really far! Anything you hit is knocked out.",
		"cooldown": 4.0},
	"condiment": {"name": "Condiment Toss", "how": "Throw ketchup and mustard that explode with a SPLAT!",
		"cooldown": 0.7},
	"sixseven": {"name": "67 Mode", "how": "SIX SEVEN! Everything turns into 67 for 10 seconds.",
		"cooldown": 15.0, "time": 10.0},
	"comic": {"name": "Comic Swap", "how": "POW! Give every block and enemy a new look. Press again for the next one!",
		"cooldown": 0.5},
	"hearts": {"name": "Ham Lives", "how": "You have 3 lives, and any enemy that gets you is beaten. Yuck, bad ham!",
		"key": false, "hint": "x3"},
	"poop": {"name": "Exploding Poop", "how": "Throw poop that goes BOOM and leaves a pool of acid that hurts enemies!",
		"cooldown": 0.9},
	"slime": {"name": "Slime Shot", "how": "Spit a big ball of slime that knocks out enemies! SPLAT!",
		"cooldown": 0.8},
	"train": {"name": "Little Train", "how": "TOOT TOOT! A little train chugs along the floor and crashes into enemies. It even hurts bosses!",
		"cooldown": 1.5},
	"invis": {"name": "Camo Cloak", "how": "Go invisible for 15 seconds! Enemies can't see you, but you're slower. Press it again to come back.",
		"cooldown": 5.0, "time": 15.0},
	"gnaw": {"name": "Beaver Chomp", "how": "CHOMP! Gnaw a tunnel through the blocks in front of you. Hold UP or DOWN to gnaw up or down!",
		"cooldown": 0.5},
	"dice": {"name": "Lucky Roll", "how": "Roll the dice! 1 freeze, 2 zap, 3 lucky star, 4 super speed, 5 boss bonk, 6 JACKPOT!",
		"cooldown": 12.0, "time": 0.8},
}

## Chance the Dice's Lucky Roll: what each face does (player.gd, "Chance's dice").
const DICE_FACES := ["FREEZE!", "ZAP!", "LUCKY STAR!", "SUPER SPEED!", "BOSS BONK!", "JACKPOT!"]
const DICE_STUN := 8.0  # 1: every enemy on the screen is stunned this long
const DICE_STAR := 10.0  # 3 and 6: can't be hurt, and enemies you touch are beaten
const DICE_FAST := 10.0  # 4 and 6: run twice as fast this long
const DICE_HOP := -1150.0  # 5 with no boss fight on: a super jump (≈ 11 tiles)

## The input action for each key slot, and what the HUD calls it.
const ACTIONS := ["power", "power2", "power3"]
const KEY_NAMES := ["C", "V", "B"]

## Every enemy the abilities know about, by its script's file name: how close
## (px, from its middle) counts as touching it, and what Risaan gets for eating
## one (a STOLEN power). Bosses are never on this list.
const MOBS := {
	"skeleton": {"reach": 20.0, "steal": "bone"},
	"skeleton_guard": {"reach": 24.0, "steal": "spear"},
	"snake": {"reach": 22.0, "steal": "lunge"},
	"olive": {"reach": 20.0, "steal": "lunge"},
	"witch": {"reach": 26.0, "steal": "potion"},
	"zombie": {"reach": 24.0, "steal": "head"},
	"gremlin": {"reach": 18.0, "steal": "pop"},
	"troll": {"reach": 36.0, "steal": "thump"},
	"horse_rider": {"reach": 42.0, "steal": "sword"},
	"ghost": {"reach": 20.0, "steal": "float"},
	"wraith": {"reach": 24.0, "steal": "float"},
	"spider": {"reach": 18.0, "steal": "web"},
	"black_widow": {"reach": 16.0, "steal": "web"},
	"spider_egg": {"reach": 12.0, "steal": "web"},
	"skull_spitter": {"reach": 22.0, "steal": "fireball"},
	"cog": {"reach": 16.0, "steal": "fireball"},
	"watcher": {"reach": 18.0, "steal": "fireball"},
	"shade": {"reach": 18.0, "steal": "float"},
}

## Powers Risaan gets from eating an enemy: name and what it does ("shot" =
## throws a `look` that beats the first enemy it hits, like dragon fire).
const STOLEN := {
	"bone": {"name": "Bone Toss", "do": "shot", "look": "bone"},
	"fireball": {"name": "Fireball", "do": "shot", "look": "fire"},
	"potion": {"name": "Potion Toss", "do": "shot", "look": "potion"},
	"head": {"name": "Head Throw", "do": "shot", "look": "head"},
	"spear": {"name": "Spear Jab", "do": "sword"},
	"sword": {"name": "Flaming Sword", "do": "sword"},
	"lunge": {"name": "Lunge", "do": "lunge"},
	"pop": {"name": "Gremlin Pop", "do": "pop"},
	"web": {"name": "Web Zip", "do": "zip"},
	"thump": {"name": "Troll Thump", "do": "thump"},
	"float": {"name": "Ghost Float", "do": "float"},
}

## How long Risaan can keep an eaten enemy in his mouth before spitting it out.
const MOUTH_TIME := 1.0


static func info(id: String) -> Dictionary:
	return LIST.get(id, {})


## The abilities a skin has, in order.
static func of(skin: Dictionary) -> Array:
	if skin.has("abilities"):
		return (skin["abilities"] as Array).duplicate()
	if skin.get("power", "") != "":
		return [skin["power"]]
	return []


static func has_key(id: String) -> bool:
	return info(id).get("key", true)


## Which key (0 = C, 1 = V, 2 = B) each ability with a key sits on.
static func slots(list: Array) -> Dictionary:
	var out := {}
	var used := {}
	for id in list:
		if has_key(id) and info(id).has("slot"):
			out[id] = int(info(id)["slot"])
			used[out[id]] = true
	var next := 0
	for id in list:
		if not has_key(id) or out.has(id):
			continue
		while used.has(next):
			next += 1
		if next >= ACTIONS.size():
			break
		out[id] = next
		used[next] = true
	return out


## The enemy kind of a node (its script's file name), or "" if it isn't one.
static func mob_kind(node: Object) -> String:
	if node == null or not is_instance_valid(node) or node.get_script() == null:
		return ""
	if node.has_meta("mob_kind"):
		return str(node.get_meta("mob_kind")) if MOBS.has(str(node.get_meta("mob_kind"))) else ""
	var kind: String = (node.get_script() as Script).resource_path.get_file().get_basename()
	return kind if MOBS.has(kind) else ""


## A little picture of an ability (HUD badges and touch buttons), centred on `c`.
static func draw_icon(ci: CanvasItem, c: Vector2, s: float, id: String, a: float) -> void:
	match id:
		"fire":
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(0, -9) * s, c + Vector2(5, -1) * s,
				c + Vector2(6, 4) * s, c + Vector2(0, 8) * s, c + Vector2(-6, 4) * s, c + Vector2(-5, -2) * s,
				c + Vector2(-2, 1) * s]), Color(Color("ff8c2a"), a))
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(0, -1) * s, c + Vector2(3, 4) * s,
				c + Vector2(0, 7) * s, c + Vector2(-3, 4) * s]), Color(Color("ffe14d"), a))
		"roll":
			ci.draw_arc(c, 6.5 * s, 0.0, TAU, 20, Color(Color("e88090"), a), 5.0 * s, true)
			ci.draw_arc(c, 9.0 * s, 0.0, TAU, 20, Color(Color("e8dcc8"), a), 1.5 * s, true)
		"morph":
			# two arrows chasing each other round
			ci.draw_arc(c, 6.5 * s, 0.3, PI - 0.3, 12, Color(Color("c77dff"), a), 2.5 * s, true)
			ci.draw_arc(c, 6.5 * s, PI + 0.3, TAU - 0.3, 12, Color(Color("5ef2c2"), a), 2.5 * s, true)
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-9, -1) * s, c + Vector2(-4, -1) * s,
				c + Vector2(-6.5, 3) * s]), Color(Color("c77dff"), a))
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(9, 1) * s, c + Vector2(4, 1) * s,
				c + Vector2(6.5, -3) * s]), Color(Color("5ef2c2"), a))
		"rain":
			for p in [Vector2(-4, -4), Vector2(4, -1), Vector2(-2, 5)]:
				ci.draw_circle(c + p * s, 3.2 * s, Color(Color("ece4d0"), a))
				ci.draw_rect(Rect2(c + (p + Vector2(-1.6, -0.6)) * s, Vector2(1.2, 1.2) * s), Color(Color("e63946"), a))
				ci.draw_rect(Rect2(c + (p + Vector2(0.4, -0.6)) * s, Vector2(1.2, 1.2) * s), Color(Color("e63946"), a))
		"jumps", "triple":
			for dy in [-5.0, 0.0, 5.0]:
				ci.draw_polyline(PackedVector2Array([c + Vector2(-6, dy + 3) * s, c + Vector2(0, dy - 3) * s,
					c + Vector2(6, dy + 3) * s]), Color(Color("7cff6b"), a), 2.0 * s, true)
		"eat":
			# an open mouth with teeth
			ci.draw_circle(c, 8.0 * s, Color(Color("d8d0c0"), a))
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(0, 0), c + Vector2(9, -6) * s,
				c + Vector2(9, 6) * s]), Color(0.1, 0.05, 0.05, a))
			ci.draw_circle(c + Vector2(-2, -4) * s, 1.5 * s, Color(0.1, 0.05, 0.05, a))
		"bleat":
			# sound rings
			for i in 3:
				ci.draw_arc(c + Vector2(-6, 0) * s, (4.0 + i * 3.5) * s, -0.8, 0.8, 10, Color(Color("ffe14d"), a), 1.8 * s, true)
		"scarecrow":
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-9, -2) * s, c + Vector2(0, -10) * s,
				c + Vector2(9, -2) * s]), Color(Color("8a6a3a"), a))
			ci.draw_circle(c + Vector2(0, 3) * s, 6.0 * s, Color(Color("f08a24"), a))
			ci.draw_rect(Rect2(c + Vector2(-3, 1) * s, Vector2(2, 2) * s), Color(Color("ffd166"), a))
			ci.draw_rect(Rect2(c + Vector2(1, 1) * s, Vector2(2, 2) * s), Color(Color("ffd166"), a))
		"bread":
			ci.draw_rect(Rect2(c + Vector2(-8, -4) * s, Vector2(16, 10) * s), Color(Color("c8843a"), a))
			ci.draw_circle(c + Vector2(-4, -4) * s, 4.5 * s, Color(Color("c8843a"), a))
			ci.draw_circle(c + Vector2(4, -4) * s, 4.5 * s, Color(Color("c8843a"), a))
			ci.draw_rect(Rect2(c + Vector2(-6, -3) * s, Vector2(12, 7) * s), Color(Color("f4dca0"), a))
		"build":
			# a lego brick
			ci.draw_rect(Rect2(c + Vector2(-9, -3) * s, Vector2(18, 10) * s), Color(Color("e8302a"), a))
			for x in [-5.0, 5.0]:
				ci.draw_rect(Rect2(c + Vector2(x - 2.5, -6.5) * s, Vector2(5, 3.5) * s), Color(Color("ff6a5a"), a))
		"wave":
			# rings rising out of the ground
			ci.draw_line(c + Vector2(-9, 7) * s, c + Vector2(9, 7) * s, Color(Color("8a7a9a"), a), 2.0 * s)
			for i in 3:
				ci.draw_arc(c + Vector2(0, 7 - i * 5) * s, (4.0 + i * 2.5) * s, PI + 0.3, TAU - 0.3, 10,
					Color(Color("39e6ff") if i % 2 == 0 else Color("ff4fd8"), a), 2.0 * s, true)
		"rush":
			# a speeding note
			for i in 3:
				ci.draw_line(c + Vector2(-9, -3 + i * 3) * s, c + Vector2(-3, -3 + i * 3) * s,
					Color(Color("39e6ff"), a), 1.5 * s)
			ci.draw_circle(c + Vector2(2, 4) * s, 3.5 * s, Color(Color("ff4fd8"), a))
			ci.draw_line(c + Vector2(5, 4) * s, c + Vector2(5, -7) * s, Color(Color("ff4fd8"), a), 2.0 * s)
			ci.draw_line(c + Vector2(5, -7) * s, c + Vector2(9, -4) * s, Color(Color("ff4fd8"), a), 2.0 * s)
		"condiment":
			ci.draw_rect(Rect2(c + Vector2(-4, -3) * s, Vector2(8, 11) * s), Color(Color("e0241e"), a))
			ci.draw_rect(Rect2(c + Vector2(-1.5, -8) * s, Vector2(3, 5) * s), Color(Color("f4f0e8"), a))
			ci.draw_circle(c + Vector2(6, -6) * s, 2.0 * s, Color(Color("e0241e"), a))
			ci.draw_circle(c + Vector2(8, -2) * s, 1.4 * s, Color(Color("ffcf1a"), a))
		"sixseven":
			draw_67(ci, c + Vector2(0, 4.5) * s, 13.0 * s, Color(Color("ffd166"), a), Color(0, 0, 0, a))
		"comic":
			# a POW burst
			var pts := PackedVector2Array()
			for i in 12:
				var ang := TAU * i / 12.0
				pts.append(c + Vector2(cos(ang), sin(ang)) * (9.5 if i % 2 == 0 else 5.0) * s)
			ci.draw_colored_polygon(pts, Color(Color("ffe14d"), a))
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-3, -4) * s, c + Vector2(4, -1) * s,
				c + Vector2(-1, 0) * s, c + Vector2(3, 5) * s, c + Vector2(-4, 0) * s, c + Vector2(1, -1) * s]),
				Color(Color("e63946"), a))
		"hearts":
			draw_heart(ci, c, 8.0 * s, Color(Color("ff5a7a"), a))
		"poop":
			ci.draw_rect(Rect2(c + Vector2(-9, 6) * s, Vector2(18, 3) * s), Color(PoopBomb.ACID, a))
			PoopBomb.draw_poop(ci, c + Vector2(0, -0.5) * s, 0.85 * s, a)
		"slime":
			draw_slime(ci, c, s, a)
		"train":
			TrainShot.draw_train(ci, c + Vector2(0, 9) * s, 0.62 * s, 0.0, a)
		"ufo":
			UfoBlast.draw_ufo(ci, c + Vector2(0, -1) * s, 0.42 * s, 0.0, a)
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-2, 2) * s, c + Vector2(2, 2) * s,
				c + Vector2(6, 10) * s, c + Vector2(-6, 10) * s]), Color(Color("7cff6b"), 0.5 * a))
		"jet":
			ci.draw_rect(Rect2(c + Vector2(-7, -8) * s, Vector2(5, 11) * s), Color(Color("a8b0bc"), a))
			ci.draw_rect(Rect2(c + Vector2(2, -8) * s, Vector2(5, 11) * s), Color(Color("a8b0bc"), a))
			for x in [-4.5, 4.5]:
				ci.draw_colored_polygon(PackedVector2Array([c + Vector2(x - 2.5, 3) * s, c + Vector2(x + 2.5, 3) * s,
					c + Vector2(x, 10) * s]), Color(Color("ff8c2a"), a))
				ci.draw_colored_polygon(PackedVector2Array([c + Vector2(x - 1.2, 3) * s, c + Vector2(x + 1.2, 3) * s,
					c + Vector2(x, 7) * s]), Color(Color("ffe14d"), a))
		"claws":
			for i in 3:
				var x := -5.0 + i * 5.0
				ci.draw_polyline(PackedVector2Array([c + Vector2(x - 1, 8) * s, c + Vector2(x, 0) * s,
					c + Vector2(x + 2.5, -6) * s, c + Vector2(x + 4, -8) * s]), Color(Color("f4ecd4"), a), 2.2 * s, true)
			ci.draw_arc(c, 10.0 * s, -2.4, -0.7, 10, Color(Color("ffb23e"), a), 1.5 * s, true)
		"invis":
			# a see-through skull with a dotted outline
			ci.draw_circle(c + Vector2(0, -1) * s, 7.5 * s, Color(Color("7a9a4a"), 0.35 * a))
			for i in 10:
				var ang := TAU * i / 10.0
				ci.draw_arc(c + Vector2(0, -1) * s, 8.0 * s, ang, ang + 0.35, 3, Color(Color("b8e07a"), a), 1.8 * s, true)
			for x in [-3.0, 3.0]:
				ci.draw_circle(c + Vector2(x, -1) * s, 1.8 * s, Color(Color("9cff5a"), a))
		"spin":
			ci.draw_arc(c, 7.0 * s, 0.0, 4.8, 16, Color(Color("5aa850"), a), 3.5 * s, true)
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(7, -5) * s, c + Vector2(10, 1) * s,
				c + Vector2(4, 0) * s]), Color(Color("5aa850"), a))
		"soul":
			# a soul gem with blue soul fire rushing up behind it
			for i in 3:
				var x := -5.0 + i * 5.0
				ci.draw_colored_polygon(PackedVector2Array([c + Vector2(x - 3, 2) * s, c + Vector2(x + 3, 2) * s,
					c + Vector2(x, -10 + absf(x) * 0.4) * s]), Color(Color("39b6ff"), a))
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(0, -5) * s, c + Vector2(5, 2) * s,
				c + Vector2(0, 9) * s, c + Vector2(-5, 2) * s]), Color(Color("5ef2ff"), a))
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(0, -5) * s, c + Vector2(5, 2) * s,
				c + Vector2(0, 2) * s]), Color(Color("d8fbff"), a))
		"gnaw":
			# two big beaver teeth and a bitten block
			ci.draw_rect(Rect2(c + Vector2(1, -8) * s, Vector2(9, 16) * s), Color(Color("8a6a4a"), a))
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(1, -8) * s, c + Vector2(5, -3) * s,
				c + Vector2(2, 1) * s, c + Vector2(5, 5) * s, c + Vector2(1, 8) * s]), Color(Color("3a2414"), a))
			for x in [-8.0, -3.5]:
				ci.draw_rect(Rect2(c + Vector2(x, -6) * s, Vector2(4, 9) * s), Color(Color("fff4d8"), a))
				ci.draw_rect(Rect2(c + Vector2(x, 2) * s, Vector2(4, 1.2) * s), Color(Color("d8c49a"), a))
		"dice":
			draw_die(ci, c, 8.0 * s, 5, Color(Color("f6f2ea"), a), Color(Color("e63946"), a), 0.2)
		_:
			ci.draw_circle(c, 5.0 * s, Color(Config.COLOR_GOLD, a))


## A die showing `face` (1-6), centred on `c`, `h` = half its width, turned
## `rot` radians. Chance the Dice's look, his ability icon and his rolls.
static func draw_die(ci: CanvasItem, c: Vector2, h: float, face: int, body: Color, pip: Color, rot: float) -> void:
	var xf := Transform2D(rot, c)
	var outline := Color(body.darkened(0.45), body.a)
	var corner := h * 0.3
	for k in 2:
		var hh := h - k * maxf(1.0, h * 0.1)
		var pts := PackedVector2Array()
		for q in 4:
			var cc := Vector2(1 if q == 0 or q == 3 else -1, 1 if q < 2 else -1) * (hh - corner)
			for i in 4:
				var ang := PI * 0.5 * q + PI * 0.5 * i / 3.0
				pts.append(xf * (cc + Vector2(cos(ang), sin(ang)) * corner))
		ci.draw_colored_polygon(pts, outline if k == 0 else body)
	var spots := {
		1: [Vector2.ZERO], 2: [Vector2(-1, -1), Vector2(1, 1)], 3: [Vector2(-1, -1), Vector2.ZERO, Vector2(1, 1)],
		4: [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)],
		5: [Vector2(-1, -1), Vector2(1, -1), Vector2.ZERO, Vector2(-1, 1), Vector2(1, 1)],
		6: [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 0), Vector2(1, 0), Vector2(-1, 1), Vector2(1, 1)],
	}
	for p: Vector2 in spots.get(clampi(face, 1, 6)):
		ci.draw_circle(xf * (p * h * 0.5), h * 0.17, pip)


## "67" written big and bold, centred on `c` (`h` = how tall), with an outline.
static func draw_67(ci: CanvasItem, c: Vector2, h: float, col: Color, outline: Color) -> void:
	var font := ThemeDB.fallback_font
	var size := maxi(6, int(h * 1.25))
	var w := font.get_string_size("67", HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var pos := c + Vector2(-w * 0.5, h * 0.42)
	if outline.a > 0.0:
		ci.draw_string_outline(font, pos, "67", HORIZONTAL_ALIGNMENT_LEFT, -1, size, maxi(2, int(h * 0.18)), outline)
	ci.draw_string(font, pos, "67", HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)


## A heart (Sam's lives), centred on `c`, `r` = half its width.
static func draw_heart(ci: CanvasItem, c: Vector2, r: float, col: Color) -> void:
	ci.draw_circle(c + Vector2(-r * 0.48, -r * 0.25), r * 0.52, col)
	ci.draw_circle(c + Vector2(r * 0.48, -r * 0.25), r * 0.52, col)
	ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-r * 0.98, -r * 0.1), c + Vector2(r * 0.98, -r * 0.1),
		c + Vector2(0, r * 0.95)]), col)


## Tim the Frog's slime: a green blob with drips (`s` = scale), for his shot and its icon.
static func draw_slime(ci: CanvasItem, c: Vector2, s: float, a: float) -> void:
	var dark := Color(Color("2f8a2a"), a)
	var mid := Color(Color("6fe04a"), a)
	ci.draw_circle(c, 8.0 * s, dark)
	ci.draw_circle(c + Vector2(0, -0.5) * s, 6.8 * s, mid)
	for d in [Vector2(-4, 6), Vector2(1, 7.5), Vector2(5, 5.5)]:
		ci.draw_rect(Rect2(c + (d - Vector2(1.2, 2.5)) * s, Vector2(2.4, 3.0) * s), mid)
		ci.draw_circle(c + d * s, 1.4 * s, mid)
	ci.draw_circle(c + Vector2(-2.5, -3) * s, 2.2 * s, Color(Color("d8ffb0"), a))
