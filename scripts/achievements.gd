extends RefCounted
## ACHIEVEMENTS (title screen → ACHIEVEMENTS, scripts/ui/achievements_menu.gd).
## A tree: each achievement hangs off its "parent", and the menu draws the
## lines between them. Finish one's goal, then claim its gems on the menu.
##
## "goal" is [what's counted, how many]: Game.achievement_value() counts it
## (levels finished, bosses beaten, S ranks...; -1 = every boss level).
## "at" is the spot in the tree: x = column (left to right), y = row.
## Gems are one-off rewards, so keep them small next to the levels themselves
## (a full run of the game is ~1,300 gems plus ~3,000 from ranks): all of
## these together are about 7,000.
##
## Adding one: a line here (a new "goal" also needs counting in
## Game.achievement_value, or a Game.add_stat() where it happens).

const LIST := [
	{"id": "first_level", "name": "First Steps", "text": "Beat level 1 (that unlocks level 2!)",
		"icon": "portal", "gems": 50, "goal": ["levels", 1], "at": Vector2(0, 7)},

	# levels
	{"id": "levels_5", "parent": "first_level", "name": "On the Run", "text": "Beat 5 levels.",
		"icon": "portal", "gems": 50, "goal": ["levels", 5], "at": Vector2(1, 0)},
	{"id": "levels_10", "parent": "levels_5", "name": "Bone Runner", "text": "Beat 10 levels.",
		"icon": "portal", "gems": 100, "goal": ["levels", 10], "at": Vector2(2, 0)},
	{"id": "levels_25", "parent": "levels_10", "name": "Deep Down", "text": "Beat 25 levels.",
		"icon": "portal", "gems": 200, "goal": ["levels", 25], "at": Vector2(3, 0)},
	{"id": "levels_50", "parent": "levels_25", "name": "Halfway Hero", "text": "Beat 50 levels.",
		"icon": "portal", "gems": 350, "goal": ["levels", 50], "at": Vector2(4, 0)},
	{"id": "levels_75", "parent": "levels_50", "name": "Unstoppable", "text": "Beat 75 levels.",
		"icon": "crown", "gems": 600, "goal": ["levels", 75], "at": Vector2(5, 0)},
	{"id": "levels_100", "parent": "levels_75", "name": "One Hundred!", "text": "Beat 100 levels.",
		"icon": "crown", "gems": 750, "goal": ["levels", 100], "at": Vector2(6, 0)},

	# ranks
	{"id": "rank_a", "parent": "levels_5", "name": "Speedy", "text": "Get an A rank (or better) on a level.",
		"icon": "rank_a", "gems": 50, "goal": ["rank_a", 1], "at": Vector2(2, 1)},
	{"id": "rank_s", "parent": "rank_a", "name": "S Rank!", "text": "Get an S rank on a level.",
		"icon": "rank_s", "gems": 100, "goal": ["rank_s", 1], "at": Vector2(3, 1)},
	{"id": "s_10", "parent": "rank_s", "name": "Speed Demon", "text": "Get an S rank on 10 levels.",
		"icon": "rank_s", "gems": 250, "goal": ["rank_s", 10], "at": Vector2(4, 1)},
	{"id": "s_25", "parent": "s_10", "name": "Lightning Skull", "text": "Get an S rank on 25 levels.",
		"icon": "bolt", "gems": 500, "goal": ["rank_s", 25], "at": Vector2(5, 1)},

	# bosses
	{"id": "boss_1", "parent": "first_level", "name": "Boss Bonker", "text": "Beat your first boss.",
		"icon": "sword", "gems": 100, "goal": ["bosses", 1], "at": Vector2(1, 2)},
	{"id": "boss_3", "parent": "boss_1", "name": "Big Trouble", "text": "Beat 3 bosses.",
		"icon": "sword", "gems": 200, "goal": ["bosses", 3], "at": Vector2(2, 2)},
	{"id": "boss_5", "parent": "boss_3", "name": "Boss Hunter", "text": "Beat 5 bosses.",
		"icon": "crown", "gems": 350, "goal": ["bosses", 5], "at": Vector2(3, 2)},
	{"id": "boss_all", "parent": "boss_5", "name": "Boss Legend", "text": "Beat every boss in the game.",
		"icon": "crown", "gems": 750, "goal": ["bosses", -1], "at": Vector2(4, 2)},
	{"id": "reaper", "parent": "boss_3", "name": "Still Standing", "text": "Survive the Reaper's fight.",
		"icon": "scythe", "gems": 200, "goal": ["reaper", 1], "at": Vector2(3, 3)},

	# skill
	{"id": "flawless", "parent": "first_level", "name": "Not a Scratch", "text": "Beat a level without dying.",
		"icon": "heart", "gems": 50, "goal": ["flawless", 1], "at": Vector2(1, 4)},
	{"id": "all_gems", "parent": "flawless", "name": "Gem Grabber", "text": "Get every gem in a level.",
		"icon": "gem", "gems": 50, "goal": ["all_gems", 1], "at": Vector2(2, 4)},
	{"id": "flawless_10", "parent": "all_gems", "name": "Super Skull", "text": "Beat 10 different levels without dying.",
		"icon": "heart", "gems": 200, "goal": ["flawless", 10], "at": Vector2(3, 4)},
	{"id": "all_gems_10", "parent": "flawless_10", "name": "Gem Hoarder", "text": "Get every gem in 10 different levels.",
		"icon": "gem", "gems": 200, "goal": ["all_gems", 10], "at": Vector2(4, 4)},

	# stomps and falls
	{"id": "stomp_50", "parent": "first_level", "name": "Boing!", "text": "Bounce on 50 enemies.",
		"icon": "boot", "gems": 50, "goal": ["stomps", 50], "at": Vector2(1, 5)},
	{"id": "stomp_500", "parent": "stomp_50", "name": "Bounce House", "text": "Bounce on 500 enemies.",
		"icon": "boot", "gems": 150, "goal": ["stomps", 500], "at": Vector2(2, 5)},
	{"id": "die_100", "parent": "first_level", "name": "Never Give Up", "text": "Get back up 100 times.",
		"icon": "grave", "gems": 50, "goal": ["deaths", 100], "at": Vector2(1, 6)},
	{"id": "die_1000", "parent": "die_100", "name": "Bouncy Bones", "text": "Get back up 1,000 times.",
		"icon": "grave", "gems": 150, "goal": ["deaths", 1000], "at": Vector2(2, 6)},

	# shop
	{"id": "first_skin", "parent": "first_level", "name": "New Look", "text": "Get a new skin.",
		"icon": "skull", "gems": 50, "goal": ["skins", 1], "at": Vector2(1, 8)},
	{"id": "skins_5", "parent": "first_skin", "name": "Dress Up", "text": "Get 5 skins.",
		"icon": "skull", "gems": 150, "goal": ["skins", 5], "at": Vector2(2, 8)},
	{"id": "skins_12", "parent": "skins_5", "name": "Fashion Skull", "text": "Get 12 skins.",
		"icon": "crown", "gems": 300, "goal": ["skins", 12], "at": Vector2(3, 8)},
	{"id": "first_pack", "parent": "first_skin", "name": "Lucky Dip", "text": "Open a skin pack.",
		"icon": "box", "gems": 50, "goal": ["packs", 1], "at": Vector2(2, 9)},
	{"id": "packs_10", "parent": "first_pack", "name": "Pack Rat", "text": "Open 10 skin packs.",
		"icon": "box", "gems": 250, "goal": ["packs", 10], "at": Vector2(3, 9)},
	{"id": "pet_pack", "parent": "first_skin", "name": "New Friend", "text": "Open the Pet Pack.",
		"icon": "paw", "gems": 50, "goal": ["pet_packs", 1], "at": Vector2(2, 10)},
	{"id": "pet_active", "parent": "pet_pack", "name": "Best Buddy", "text": "Bring a pet to life (activate it).",
		"icon": "paw", "gems": 150, "goal": ["pets", 1], "at": Vector2(3, 10)},

	# daily spin
	{"id": "spin_1", "parent": "first_level", "name": "Spin to Win", "text": "Spin the DAILY SPIN wheel.",
		"icon": "wheel", "gems": 25, "goal": ["spins", 1], "at": Vector2(1, 11)},
	{"id": "spin_7", "parent": "spin_1", "name": "Week of Spins", "text": "Spin the wheel on 7 days.",
		"icon": "wheel", "gems": 75, "goal": ["spins", 7], "at": Vector2(2, 11)},
	{"id": "spin_30", "parent": "spin_7", "name": "Wheel Master", "text": "Spin the wheel on 30 days.",
		"icon": "wheel", "gems": 200, "goal": ["spins", 30], "at": Vector2(3, 11)},

	# THE HORDE
	{"id": "horde_1", "parent": "first_level", "name": "Here They Come", "text": "Clear wave 1 of THE HORDE.",
		"icon": "horde", "gems": 25, "goal": ["horde_wave", 1], "at": Vector2(1, 12)},
	{"id": "horde_5", "parent": "horde_1", "name": "Hold the Line", "text": "Clear wave 5 of THE HORDE.",
		"icon": "horde", "gems": 100, "goal": ["horde_wave", 5], "at": Vector2(2, 12)},
	{"id": "horde_10", "parent": "horde_5", "name": "Horde Hero", "text": "Clear wave 10 of THE HORDE.",
		"icon": "horde", "gems": 250, "goal": ["horde_wave", 10], "at": Vector2(3, 12)},
	{"id": "horde_kills", "parent": "horde_10", "name": "Skeleton Smasher", "text": "Stomp 75 enemies in one game of THE HORDE.",
		"icon": "boot", "gems": 200, "goal": ["horde_kills", 75], "at": Vector2(4, 12)},

	# multiplayer
	{"id": "race_1", "parent": "first_level", "name": "Ready, Set, Go!", "text": "Finish a MULTIPLAYER game.",
		"icon": "flag", "gems": 50, "goal": ["races", 1], "at": Vector2(1, 13)},
	{"id": "race_win", "parent": "race_1", "name": "Winner!", "text": "Win a RACE.",
		"icon": "flag", "gems": 150, "goal": ["race_wins", 1], "at": Vector2(2, 13)},
	{"id": "coop", "parent": "race_1", "name": "Team Player", "text": "Clear a CO-OP game with friends.",
		"icon": "hands", "gems": 100, "goal": ["coop", 1], "at": Vector2(2, 14)},

	# the level editor
	{"id": "make_level", "parent": "first_level", "name": "Level Maker", "text": "Make your own level (CREATE).",
		"icon": "hammer", "gems": 50, "goal": ["made", 1], "at": Vector2(1, 15)},
	{"id": "share_level", "parent": "make_level", "name": "Sharing Is Caring", "text": "SHARE one of your levels.",
		"icon": "flag", "gems": 50, "goal": ["shared", 1], "at": Vector2(2, 15)},
	{"id": "top_level", "parent": "share_level", "name": "Top Level!", "text": "Get your level picked as the TOP LEVEL.",
		"icon": "crown", "gems": 300, "goal": ["top_level", 1], "at": Vector2(3, 15)},

	# IRON HEART (the boss rush)
	{"id": "iron_1", "parent": "first_level", "name": "Iron Heart", "text": "Finish an IRON HEART boss rush.",
		"icon": "iron", "gems": 150, "goal": ["iron_hearts", 1], "at": Vector2(1, 16)},
	{"id": "iron_all", "parent": "iron_1", "name": "Heart of Steel", "text": "Beat every boss in one IRON HEART rush.",
		"icon": "iron", "gems": 500, "goal": ["iron_bosses", -1], "at": Vector2(2, 16)},

	# CLANS
	{"id": "clan_join", "parent": "first_level", "name": "Clan Up", "text": "Make or join a CLAN.",
		"icon": "hands", "gems": 50, "goal": ["clan_joined", 1], "at": Vector2(1, 17)},
	{"id": "clan_crown", "parent": "clan_join", "name": "Top Clan", "text": "Be in the clan that wins the week.",
		"icon": "crown", "gems": 250, "goal": ["clan_crowns", 1], "at": Vector2(2, 17)},

	# BATTLE PASS (the most tiers reached in one month)
	{"id": "pass_5", "parent": "first_level", "name": "Star Catcher", "text": "Reach tier 5 of a BATTLE PASS.",
		"icon": "star", "gems": 50, "goal": ["bp_tier", 5], "at": Vector2(1, 18)},
	{"id": "pass_10", "parent": "pass_5", "name": "Pass Climber", "text": "Reach tier 10 of a BATTLE PASS.",
		"icon": "star", "gems": 150, "goal": ["bp_tier", 10], "at": Vector2(2, 18)},
	{"id": "pass_20", "parent": "pass_10", "name": "Pass Master", "text": "Finish a whole BATTLE PASS (tier 20) in one month.",
		"icon": "star", "gems": 350, "goal": ["bp_tier", 20], "at": Vector2(3, 18)},

	# SPEEDRUN (medals)
	{"id": "medal_1", "parent": "first_level", "name": "On Your Marks", "text": "Win a medal in SPEEDRUN.",
		"icon": "medal", "gems": 50, "goal": ["medals", 1], "at": Vector2(1, 19)},
	{"id": "medal_gold", "parent": "medal_1", "name": "Golden Bones", "text": "Win 10 gold medals in SPEEDRUN.",
		"icon": "medal", "gems": 250, "goal": ["gold_medals", 10], "at": Vector2(2, 19)},
	{"id": "medal_skull", "parent": "medal_gold", "name": "Faster Than Fast", "text": "Win a SKULL medal in SPEEDRUN.",
		"icon": "medal", "gems": 300, "goal": ["skull_medals", 1], "at": Vector2(3, 19)},

	# DAILY CHALLENGE
	{"id": "daily_1", "parent": "first_level", "name": "Daily Runner", "text": "Finish a DAILY CHALLENGE.",
		"icon": "flag", "gems": 50, "goal": ["dailies", 1], "at": Vector2(1, 20)},
	{"id": "daily_7", "parent": "daily_1", "name": "Every Day!", "text": "Finish 7 DAILY CHALLENGES.",
		"icon": "flag", "gems": 200, "goal": ["dailies", 7], "at": Vector2(2, 20)},
]

## Achievements with this many gems or more get the big, spiky frame.
const BIG := 350


static func find(id: String) -> Dictionary:
	for a in LIST:
		if a["id"] == id:
			return a
	return {}


static func total_gems() -> int:
	var n := 0
	for a in LIST:
		n += int(a["gems"])
	return n


# ---------------------------------------------------------------------
#  Icons (drawn in code like everything else). `r` is about half the size.
# ---------------------------------------------------------------------
static func draw_icon(ci: CanvasItem, kind: String, c: Vector2, r: float, lit: bool) -> void:
	var dark := Color(0.12, 0.1, 0.16)
	var bone := Config.COLOR_BONE if lit else Color("4a4456")
	var red := Config.COLOR_ACCENT if lit else Color("3c3446")
	var gold := Config.COLOR_GOLD if lit else Color("514a5c")
	var gem := Config.COLOR_GEM if lit else Color("3d4a52")
	var purple := Config.COLOR_PURPLE if lit else Color("3e3550")
	match kind:
		"medal":
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-r * 0.6, -r * 0.85), c + Vector2(-r * 0.2, -r * 0.85),
				c + Vector2(r * 0.1, -r * 0.1), c + Vector2(-r * 0.3, -r * 0.1)]), red)
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(r * 0.6, -r * 0.85), c + Vector2(r * 0.2, -r * 0.85),
				c + Vector2(-r * 0.1, -r * 0.1), c + Vector2(r * 0.3, -r * 0.1)]), red.darkened(0.25))
			ci.draw_circle(c + Vector2(0, r * 0.3), r * 0.55, gold.darkened(0.3))
			ci.draw_circle(c + Vector2(0, r * 0.3), r * 0.45, gold)
			ci.draw_arc(c + Vector2(0, r * 0.3), r * 0.25, 0.0, TAU, 12, gold.lightened(0.4), r * 0.08)
		"portal":
			for i in 3:
				ci.draw_arc(c, r * (0.85 - i * 0.25), i * 1.3, i * 1.3 + TAU * 0.8, 20,
					[purple, gem, bone][i], r * 0.16, true)
			ci.draw_circle(c, r * 0.12, bone)
		"crown":
			var pts := PackedVector2Array([
				c + Vector2(-r * 0.85, r * 0.55), c + Vector2(-r * 0.85, -r * 0.35),
				c + Vector2(-r * 0.42, r * 0.05), c + Vector2(0, -r * 0.6),
				c + Vector2(r * 0.42, r * 0.05), c + Vector2(r * 0.85, -r * 0.35),
				c + Vector2(r * 0.85, r * 0.55)])
			ci.draw_colored_polygon(pts, gold)
			ci.draw_circle(c + Vector2(0, r * 0.25), r * 0.14, red)
			ci.draw_rect(Rect2(c + Vector2(-r * 0.85, r * 0.55), Vector2(r * 1.7, r * 0.18)), gold.darkened(0.25))
		"rank_a", "rank_s":
			ci.draw_circle(c, r * 0.82, Color("5ef2c2") if kind == "rank_a" and lit else gold if lit else dark)
			ci.draw_arc(c, r * 0.82, 0, TAU, 24, bone, r * 0.1, true)
			var f := ThemeDB.fallback_font
			var size := int(r * 1.2)
			var letter := "A" if kind == "rank_a" else "S"
			var w := f.get_string_size(letter, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
			ci.draw_string(f, c + Vector2(-w / 2.0, size * 0.36), letter, HORIZONTAL_ALIGNMENT_LEFT, -1, size,
				dark if lit else bone)
		"bolt":
			ci.draw_colored_polygon(PackedVector2Array([
				c + Vector2(r * 0.2, -r * 0.9), c + Vector2(-r * 0.55, r * 0.1), c + Vector2(-r * 0.05, r * 0.1),
				c + Vector2(-r * 0.25, r * 0.9), c + Vector2(r * 0.55, -r * 0.15), c + Vector2(r * 0.05, -r * 0.15)]), gold)
		"sword":
			var a := c + Vector2(-r * 0.6, r * 0.6)
			var b := c + Vector2(r * 0.7, -r * 0.7)
			ci.draw_line(a, b, bone, r * 0.24)
			ci.draw_line(c + Vector2(-r * 0.6, 0), c + Vector2(0, r * 0.6), gold, r * 0.2)
			ci.draw_line(a, a + Vector2(-r * 0.25, r * 0.25), red, r * 0.24)
		"scythe":
			ci.draw_line(c + Vector2(r * 0.4, -r * 0.8), c + Vector2(-r * 0.3, r * 0.9), Color("7a5a3a") if lit else bone, r * 0.16)
			ci.draw_arc(c + Vector2(-r * 0.1, -r * 0.35), r * 0.62, PI * 1.05, PI * 1.85, 14, bone, r * 0.22)
			ci.draw_circle(c + Vector2(r * 0.4, -r * 0.8), r * 0.1, purple)
		"heart":
			ci.draw_circle(c + Vector2(-r * 0.36, -r * 0.2), r * 0.42, red)
			ci.draw_circle(c + Vector2(r * 0.36, -r * 0.2), r * 0.42, red)
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-r * 0.76, -r * 0.08),
				c + Vector2(r * 0.76, -r * 0.08), c + Vector2(0, r * 0.8)]), red)
			ci.draw_circle(c + Vector2(-r * 0.4, -r * 0.32), r * 0.12, Color(1, 1, 1, 0.5 if lit else 0.1))
		"iron":
			var steel := Color("aab4c3") if lit else Color("4a4456")
			ci.draw_circle(c + Vector2(-r * 0.36, -r * 0.2), r * 0.42, steel)
			ci.draw_circle(c + Vector2(r * 0.36, -r * 0.2), r * 0.42, steel)
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-r * 0.76, -r * 0.08),
				c + Vector2(r * 0.76, -r * 0.08), c + Vector2(0, r * 0.8)]), steel)
			ci.draw_line(c + Vector2(-r * 0.15, -r * 0.45), c + Vector2(r * 0.1, -r * 0.05), dark, r * 0.1)
			ci.draw_line(c + Vector2(r * 0.1, -r * 0.05), c + Vector2(-r * 0.1, r * 0.3), dark, r * 0.1)
			for p in [Vector2(-0.5, -0.25), Vector2(0.5, -0.25), Vector2(0, 0.5)]:
				ci.draw_circle(c + p * r, r * 0.08, red)
		"gem":
			var pts := PackedVector2Array([c + Vector2(0, -r * 0.8), c + Vector2(r * 0.62, -r * 0.1),
				c + Vector2(0, r * 0.85), c + Vector2(-r * 0.62, -r * 0.1)])
			ci.draw_colored_polygon(pts, gem)
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(0, -r * 0.8), c + Vector2(r * 0.62, -r * 0.1),
				c + Vector2(0, -r * 0.05)]), Color(1, 1, 1, 0.35 if lit else 0.08))
		"boot":
			# a skull bouncing on a skeleton's head
			ci.draw_circle(c + Vector2(0, -r * 0.35), r * 0.42, bone)
			ci.draw_circle(c + Vector2(-r * 0.15, -r * 0.38), r * 0.09, dark)
			ci.draw_circle(c + Vector2(r * 0.15, -r * 0.38), r * 0.09, dark)
			ci.draw_rect(Rect2(c + Vector2(-r * 0.75, r * 0.45), Vector2(r * 1.5, r * 0.3)), red)
			for s in [-1, 1]:
				ci.draw_line(c + Vector2(s * r * 0.55, r * 0.05), c + Vector2(s * r * 0.8, -r * 0.15), gold, r * 0.1)
		"grave":
			var top := c + Vector2(0, -r * 0.3)
			ci.draw_circle(top, r * 0.55, Color("8f879e") if lit else bone)
			ci.draw_rect(Rect2(c + Vector2(-r * 0.55, -r * 0.3), Vector2(r * 1.1, r * 1.0)), Color("8f879e") if lit else bone)
			ci.draw_rect(Rect2(c + Vector2(-r * 0.85, r * 0.62), Vector2(r * 1.7, r * 0.2)), Color("3a7a40") if lit else dark)
			ci.draw_line(top + Vector2(0, -r * 0.3), top + Vector2(0, r * 0.45), dark, r * 0.12)
			ci.draw_line(top + Vector2(-r * 0.22, -r * 0.05), top + Vector2(r * 0.22, -r * 0.05), dark, r * 0.12)
		"skull":
			ci.draw_circle(c + Vector2(0, -r * 0.1), r * 0.7, bone)
			ci.draw_rect(Rect2(c + Vector2(-r * 0.38, r * 0.3), Vector2(r * 0.76, r * 0.42)), bone)
			ci.draw_circle(c + Vector2(-r * 0.26, -r * 0.1), r * 0.17, red if lit else dark)
			ci.draw_circle(c + Vector2(r * 0.26, -r * 0.1), r * 0.17, red if lit else dark)
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-r * 0.5, -r * 0.62), c + Vector2(0, -r * 1.1),
				c + Vector2(r * 0.5, -r * 0.62)]), purple)
		"box":
			ci.draw_rect(Rect2(c + Vector2(-r * 0.7, -r * 0.25), Vector2(r * 1.4, r * 0.95)), purple)
			ci.draw_rect(Rect2(c + Vector2(-r * 0.8, -r * 0.5), Vector2(r * 1.6, r * 0.3)), purple.lightened(0.2))
			ci.draw_rect(Rect2(c + Vector2(-r * 0.12, -r * 0.5), Vector2(r * 0.24, r * 1.2)), gold)
			ci.draw_string(ThemeDB.fallback_font, c + Vector2(r * 0.25, -r * 0.6), "?", HORIZONTAL_ALIGNMENT_LEFT,
				-1, int(r * 0.8), gem)
		"paw":
			ci.draw_circle(c + Vector2(0, r * 0.3), r * 0.42, bone)
			for p in [Vector2(-0.55, -0.15), Vector2(-0.2, -0.55), Vector2(0.2, -0.55), Vector2(0.55, -0.15)]:
				ci.draw_circle(c + p * r, r * 0.18, bone)
		"wheel":
			var n: int = Game.WHEEL.size()
			for i in n:
				var pts := PackedVector2Array([c])
				for k in 5:
					pts.append(c + Vector2.from_angle(i * TAU / n + TAU / n * k / 4.0) * r * 0.82)
				var col: Color = Game.WHEEL[i]["color"]
				ci.draw_colored_polygon(pts, col if lit else col.darkened(0.6))
			ci.draw_arc(c, r * 0.82, 0, TAU, 24, gold, r * 0.1, true)
			ci.draw_circle(c, r * 0.12, bone)
		"horde":
			for i in 3:
				var p := c + Vector2((i - 1) * r * 0.55, (0.2 if i != 1 else -0.1) * r)
				ci.draw_circle(p, r * 0.3, bone if i == 1 else bone.darkened(0.25))
				ci.draw_circle(p + Vector2(-r * 0.1, 0), r * 0.06, red)
				ci.draw_circle(p + Vector2(r * 0.1, 0), r * 0.06, red)
			ci.draw_rect(Rect2(c + Vector2(-r * 0.9, r * 0.55), Vector2(r * 1.8, r * 0.22)), Color("4a3a2a") if lit else dark)
		"flag":
			ci.draw_line(c + Vector2(-r * 0.55, -r * 0.85), c + Vector2(-r * 0.55, r * 0.85), bone, r * 0.12)
			for row in 3:
				for col in 4:
					var sq := Rect2(c + Vector2(-r * 0.5 + col * r * 0.3, -r * 0.8 + row * r * 0.3), Vector2(r * 0.3, r * 0.3))
					ci.draw_rect(sq, bone if (row + col) % 2 == 0 else dark)
		"hands":
			ci.draw_circle(c + Vector2(-r * 0.4, -r * 0.1), r * 0.4, bone)
			ci.draw_circle(c + Vector2(r * 0.4, -r * 0.1), r * 0.4, gem)
			ci.draw_line(c + Vector2(-r * 0.2, r * 0.5), c + Vector2(r * 0.2, r * 0.5), gold, r * 0.22)
			ci.draw_circle(c + Vector2(-r * 0.5, -r * 0.12), r * 0.07, dark)
			ci.draw_circle(c + Vector2(r * 0.3, -r * 0.12), r * 0.07, dark)
		"star":
			var pts := PackedVector2Array()
			for i in 10:
				var a := i * PI / 5.0 - PI * 0.5
				pts.append(c + Vector2(cos(a), sin(a)) * r * (0.85 if i % 2 == 0 else 0.38))
			ci.draw_colored_polygon(pts, gold)
		"hammer":
			ci.draw_line(c + Vector2(-r * 0.55, r * 0.75), c + Vector2(r * 0.25, -r * 0.2), Color("a07850") if lit else bone, r * 0.18)
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-r * 0.05, -r * 0.75), c + Vector2(r * 0.85, r * 0.0),
				c + Vector2(r * 0.6, r * 0.28), c + Vector2(-r * 0.3, -r * 0.48)]), Color("8f879e") if lit else bone.darkened(0.2))
			ci.draw_rect(Rect2(c + Vector2(-r * 0.85, r * 0.55), Vector2(r * 0.5, r * 0.3)), gold)
		_:
			ci.draw_circle(c, r * 0.6, bone)
