extends RefCounted
## BATTLE PASS (title screen → BATTLE PASS): a free reward track that changes
## every month (by the player's own clock, like the DAILY SPIN).
##
## Playing earns STARS (Game.add_season_stars): finishing a level (STAR_LEVEL +
## the rank's bonus, each level at most RUNS_PER_DAY times a day, so replaying
## level 1 isn't a farm), the first level of the day (STAR_DAY_BONUS), the
## daily spin, HORDE waves, IRON HEART bosses and multiplayer stages. Every
## STARS_PER_TIER stars opens the next of the TIERS rewards: gems, a free skin
## pack, a free pet pack, and two skins you can only get from that month's
## pass (the month's "mid" skin at tier 10, its "top" skin at tier 20).
## Rewards are claimed on the BATTLE PASS screen; when the month ends, any
## reward you reached but didn't claim is given to you anyway (nothing lost).
##
## Balance: the whole track is 850 gems, 2 free packs and 2 skins a month,
## about what 11 S ranks give, so it adds to the gem economy without beating
## it (the daily spin alone is ~1,350 gems a month).
##
## The month skins are normal skins in Skins.SKINS with "bp": the month (1-12).
## They're never for sale and collab codes don't give them; once you have one
## it's on the shop's BOUGHT tab for good. The same month next year brings its
## skins back (a second chance for anyone who missed them).

const STARS_PER_TIER := 75
const STAR_LEVEL := 10  # finishing a level
const RANK_STARS := {"S": 10, "A": 7, "B": 5, "C": 3, "D": 1}
const RUNS_PER_DAY := 2  # each level gives stars this many times a day
const STAR_DAY_BONUS := 20  # the first level you finish each day
const STAR_SPIN := 10  # the daily spin
const STAR_HORDE_WAVE := 4  # each HORDE wave cleared
const STAR_RUSH_BOSS := 10  # each boss in a finished IRON HEART run
const STAR_RACE_STAGE := 5  # each multiplayer stage finished

## The track, tier 1 first: {"gems": n}, {"pack": "skin"} (a random skin
## pack), {"pack": "pet"} (the pet pack) or {"skin": "mid"/"top"} (this
## month's skins).
const TIERS := [
	{"gems": 25}, {"gems": 25}, {"gems": 50}, {"gems": 25}, {"pack": "skin"},
	{"gems": 50}, {"gems": 25}, {"gems": 50}, {"gems": 75}, {"skin": "mid"},
	{"gems": 50}, {"gems": 25}, {"gems": 75}, {"gems": 50}, {"pack": "pet"},
	{"gems": 75}, {"gems": 50}, {"gems": 100}, {"gems": 100}, {"skin": "top"},
]

## Month (1-12) -> the season: name, colour, its two skins (ids in Skins.SKINS).
const MONTHS := {
	1: {"name": "Frost Season", "color": Color("8fdcff"), "mid": "bp_icecube", "top": "bp_iceking"},
	2: {"name": "Heart Season", "color": Color("ff5fa2"), "mid": "bp_sweetheart", "top": "bp_cupid"},
	3: {"name": "Lucky Season", "color": Color("4cd964"), "mid": "bp_clover", "top": "bp_leprechaun"},
	4: {"name": "Bloom Season", "color": Color("ff9ad5"), "mid": "bp_raindrop", "top": "bp_flowers"},
	5: {"name": "Buzz Season", "color": Color("ffd23f"), "mid": "bp_ladybug", "top": "bp_bee"},
	6: {"name": "Beach Season", "color": Color("2ec4ff"), "mid": "bp_sunny", "top": "bp_shades"},
	7: {"name": "Sparkle Season", "color": Color("ff4f6d"), "mid": "bp_sparkler", "top": "bp_starry"},
	8: {"name": "Camp Season", "color": Color("8bc34a"), "mid": "bp_marshmallow", "top": "bp_ranger"},
	9: {"name": "School Season", "color": Color("ffb347"), "mid": "bp_bookworm", "top": "bp_graduate"},
	10: {"name": "Spooky Season", "color": Color("b366ff"), "mid": "bp_moonlight", "top": "bp_vampire"},
	11: {"name": "Harvest Season", "color": Color("e8a23a"), "mid": "bp_corn", "top": "bp_farmer"},
	12: {"name": "Snow Season", "color": Color("dff4ff"), "mid": "bp_snowflake", "top": "bp_gingerbread"},
}


static func tier_count() -> int:
	return TIERS.size()


static func max_stars() -> int:
	return TIERS.size() * STARS_PER_TIER


## The season id for a date "YYYY-MM-DD": "YYYY-MM".
static func season_of(date: String) -> String:
	return date.left(7)


static func month_of(season: String) -> int:
	return clampi(int(season.right(2)), 1, 12)


static func info(season: String) -> Dictionary:
	return MONTHS[month_of(season)]


## How many tiers `stars` stars have opened.
static func tiers_reached(stars: int) -> int:
	return mini(stars / STARS_PER_TIER, TIERS.size())


## The skin id a tier gives this season ("" if it gives something else).
static func tier_skin(season: String, tier: int) -> String:
	var t: Dictionary = TIERS[tier]
	if not t.has("skin"):
		return ""
	return info(season)[t["skin"]]


## Stars a finished level gives for this rank.
static func level_stars(rank: String) -> int:
	return STAR_LEVEL + int(RANK_STARS.get(rank, 0))


## Whole days left in the season, counting today (the player's clock).
static func days_left() -> int:
	var d := Time.get_date_dict_from_system()
	var y := int(d["year"])
	var m := int(d["month"])
	var days := [31, 29 if (y % 4 == 0 and (y % 100 != 0 or y % 400 == 0)) else 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31]
	return int(days[m - 1]) - int(d["day"]) + 1
