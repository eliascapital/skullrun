# SKULLRUN — notes for Claude

A Godot 4.3 platformer about a cursed skull escaping the Reaper. two worlds (CLASSIC: 120 levels, SHADOW REALM: 20 so far), sixteen bosses (plus the Reaper fight),
playable in the browser (also on phones). Levels are text files in `levels/` (format in
`levels/README.md`). The website (`website/`) is published to GitHub Pages by
`.github/workflows/website.yml` on every push to `main`.

The owner merges pull requests themselves; changes land on `main` through PRs. The players
are kids, so in-game text, hint signs and the website use short, friendly words.

## Keep the website in sync

The owner wants the website to grow with the game, with no empty placeholder slots.

- **New level:** give the level file an `about:` line. The website's level list and level
  count are generated from the level files at build time (`website/gen_levels.py`),
  so nothing else is needed. A new theme also needs its colour in `THEME_COLORS` there,
  and a new boss character needs adding to its boss detection (it looks for `K`, `L`, `A`, `O`, `u`, `n`, `j`, `p`, `(`, `_`, `` ` ``, `\`, `$`, `☾`, `☠` and `❄`)
  and to `LevelData.BOSS_CHARS` (the achievements count boss levels with it).
- **New power/ability:** add a card to the `#powers` section of `website/index.html`
  (icon, name, one-line description, the level it unlocks in), and add it to the
  controls section and the in-game How to Play panel (`scripts/ui/title_screen.gd`) if it has a key.
- **New mechanic or hazard:** add a pill to "Strange places" in `#powers`.
- **New enemy or boss:** add a card to `#enemies` with a picture rendered from the
  game's own drawing code, cropped and saved as `website/img/e_<name>.webp`.
  Give drawing code a `static func draw_<name>(ci: CanvasItem, ...)` so it can be reused
  for that picture (see `reaper.gd`, `lich.gd`). The enemy grid is 4 columns (2 on phones):
  keep the rows full, or the last row has a hole. Cards with class `wide` (the witch, the
  Reaper, the troll and the first four bosses) fill 2 columns, so count them as 2 (it's 24 now: 6 small + 9 wide;
  keep the small ones even too, for the 2-column phone layout). A card with class `full` (the skeleton
  rider, the zombie, the gremlin, the spider, the black widow, the cog, the watcher, the shade, and Alexandra the Unicorn, Ben the Zombie, King Goliath, William the Warp Demon, the Edit God, the Phantom Rider, Charlotte the Music Goddess, the Skeleton Commander, the Whispering Willow, Lunox the Moon Golem, Captain Zorb and Frostfang the Ice Dragon as `full boss-card`s) fills a whole row on its own (picture left,
  words right), so it never leaves a hole.
- **New skin:** add it to `SKINS` in `scripts/skins.gd` and re-render `website/img/skins.webp`
  (the shop grid is 6 wide and the picture shows 6 per row, so add skins in sixes; the custom
  card counts as one). Skins with a `"season"` go on the SEASONAL tab under that season's
  heading (`SEASONS`: Christmas, 3 skins; New Year's (`newyear`), 3 skins: Firework, Midnight, Confetti). Thanksgiving was taken out for good (elias, 2026-12-19: its skins are gone,
  `Game.SKIN_REVOKES` 2 takes them from saves; the skull maker keeps the turkey/pilgrim/pie hats).
  When a season is over, set its "on sale" flag in `SEASONS` to false; never delete its skins
  (owners keep them on the BOUGHT tab, which lists every skin you own).
- **New pack skin:** skins with a `"pack"` (`PACKS`: Medieval Pack, The Skullsons, Meme, Space, Robot, Dino and Video Game Packs) can't be
  bought alone; opening the pack picks one by its `"chance"` (%, the owner gives these) and
  `"rarity"` (`RARITIES`, colours from the owner's slides). They're pixel art: an `"art"` painter
  in `scripts/pixel_skins.gd` (a small grid, head radius 8 px, shaded and outlined, cached as runs).
  Re-render `website/img/packs.webp` (every pack, names and chances, transparent, 900 wide; the
  Meme, Space, Robot, Dino and Video Game Packs are 4×2 blocks stacked under the first two; 900×1673 now). The shop
  shows packs two to a row.
- **Legendary powers** (a skin's `"power"`, `Skins.POWERS`, `POWER_COOLDOWN` 15 s, in `player.gd`
  under "Legendary skin powers"): `fire` (Dragon): C / gamepad Y / a touch fire button shoots
  `dragon_fire.gd`, which calls `slam_hit()` on the first enemy it touches (so it only beats what a
  stomp or slam can: never trolls, ghosts, bats, spiders, wraiths, gremlins, the Reaper or bosses), stops at walls.
  `roll` (donut): holding `move_up` (W/UP, also jump; joystick up) while pushing into a non-icy wall
  rolls up it at 430 px/s for up to 1.6 s (≈21 tiles), then hops onto the ledge. The cooldown starts
  when the roll ends. `triple` (Pepe the Frog, Meme Pack): no key, no cooldown; `player._max_air_jumps()`
  gives 2 air jumps instead of 1, only on levels that have the double jump.
  `ufo` (Ultimate Alien, Space Pack): `ufo_blast.gd` swoops over the skull and `level.smite`s every enemy in
  `level.mobs()` within `RADIUS` (10 tiles) of it (never bosses). `jet` (Gigatron, Robot Pack): 3 s; holding
  jump/UP climbs at `JET_LIFT`, letting go floats down at most `JET_FALL` (`player._jet`). `claws`
  (Velociraptor, Dino Pack): 8 s of `player.reveals_hidden()`, which `magma_block.gd` (full glow),
  `vanish_block.gd` (fully shown) and `fake_wall.gd` (see-through with an orange outline) check. `spin`
  (the Dino Pack's epic T. Rex, the only epic with a power; 0.5 s, 6 s cooldown): `level.slam_near` within
  `SPIN_REACH` every frame. `soul` (Skullrun, the Video Game Pack's legendary; 6 s): `_speed` × `SOUL_SPEED` (1.5)
  and `player._soul_pull` flies every gem (group `soul_gem`) within `SOUL_REACH` (10 tiles) to the skull.
  The Video Game Pack's skins are original skull homages to popular games: no copied art, logos or names. The HUD shows a power badge with the seconds left.
- **Pets** (shop → PETS; `scripts/pets.gd` `PETS`, `PACK` 300 gems; art `scripts/pet_art.gd`, pixel art on
  `PixelSkins.Canvas`, feet at (0, 0), facing right; in levels `scripts/objects/pet.gd`, added by `level._add_pet()`):
  open the pack (`Game.open_pet_pack`, `"chance"` %) → `got_pets`; pay `"cost"` to activate (`activate_pet`) →
  `active_pets`; one comes along (`Game.pet_id`, `pet_for_level()`: none in races, the Angel only in THE HORDE).
  The owner's pets: Sheep (legendary, 6,500: toxic wool `pet_shot.gd` "wool" smites, eats an enemy to regrow wool,
  5 s between meals, 50 hp, revive 3,000), Robot (legendary, 5,000: eye laser smites, 35% overheat = lightning on
  every enemy within 10 tiles, 25 hp, burns and falls when beaten, revive 1,500), Angel Soldier (epic, 10,000:
  +5 horde lives, `horde.gd`), Giant Dinosaur (mythic, 20,000: gobbles any enemy near its mouth and boss
  projectiles, eggs hatch `baby_dino.gd`), Shapeshifter (mythic, 50,000: starts as a hooded wraith, hypnotizes an
  enemy into `Game.pet_army` (max 8, saved) = `pet_ally.gd`, drawn with the editor's enemy pictures in purple).
  Mythic = `"admin"`: only `Game.is_admin()` (owns a team skin) can activate them; they're not in the pack.
  MJ and Moon (mythic, 0.1% in the pack, 10,000, NOT admin-only: elias's cats, one pet with `"pair"`: `level._add_pet`
  makes a `pet.gd` node per cat (`cat` = `cat_mj` grey tabby / `cat_moon` black; `level.pet`, `level.pet2`)): once
  `player.has_moved` (elias: so the level isn't wiped out before you play), each runs (`CAT_RUN`, through walls) to its
  nearest enemy anywhere in the level and `smite`s it with a swipe, again and again; with no enemies left they come
  back to the skull. They swipe at a fighting boss (`pet_hit_boss`), and DOWN on the ground calls them back for
  `CALL_TIME` (4 s). Can't be beaten.
  Common/uncommon/rare pets (500/750/1,500) only have a tiny `"buff"` (`Game.pet_buff`: gems per level, speed, jump).
  `"scared"` pets run off near a boss / in a boss fight ("afraid of bosses"). Enemies' touches take `MOB_HIT` (5)
  from pets with `"hp"`; a beaten pet is in `dead_pets` until revived. The brave pets chip at bosses through
  `level.pet_hit_boss()` (`PET_CHIP` 10 hits = 1 heart, never the last one; `PetStandIn` takes the boss's
  bounce/knockback). Website: `website/img/pets.webp` (the pack's pets, one slot each across 900 px; the admin-only mythics stay off the website).
- **Team skins** (`"team"` in `SKINS`: Skull, Risaan the Goat, Jett the Bread, Aiden the Lego,
  William the DJ, Cole the Burger, Joey the 67, Calvin the Comic, Sam the Ham, Rosie the Golden Retriever (Ben's),
  Thomas the Train (named after elias's friend Thomas; an original green engine, id `team_tucker` kept so saves still own it), Tim the Frog,
  Jhon the Sniper Guy (Jhon Ransom, testing team), Noah the Beaver and Chance the Dice (in-person advertising); heads of departments get 2 abilities, everyone else 1): never
  for sale and not on the website; each one comes from its own code in `Game.SKIN_CODES` (salted
  SHA-256 hashes only, `SKIN_SALT`), then it's on the BOUGHT tab.
  Their `"abilities"` are in `scripts/abilities.gd` (`LIST`: name, how, cooldown, time, key slot;
  keys C / V / B = actions `power`, `power2`, `power3`, gamepad Y / B / LB, touch buttons), done in
  `player.gd` under "Skin abilities" (`_use_ability`), and reach into the level through
  `level.gd`'s ability section (`mobs()`, `smite`, `stun`, `open_builder`). Adding a skin = a line
  in `SKINS` plus a hash; adding an ability = a `LIST` entry, a branch in `_use_ability`, an icon in
  `Abilities.draw_icon`. A skin's `"look"` (goat, bread, lego) is drawn by `scripts/look_art.gd`.
  Enemies abilities can touch are listed in `Abilities.MOBS` (by script file name; add new enemies
  there, with what Risaan gets for eating one, `STOLEN`). Enemies check `player.unseen` (Jett's
  scarecrow) in their "sees the skull" code; bosses have `smite(p)` (Skull Rain beats them).
  Skull's Translutional Morph (B) opens a picker (`scripts/ui/morph_menu.gd`, a CanvasLayer that pauses the game,
  or freezes the skull in multiplayer) with every skin in its `"morph"` list: a new team skin goes in that list too.
  Skull's perks (keys in its `SKINS` entry, read from the picked skin so they stay through a morph):
  `"speed"` 2 (run, ice and dash), `"air_dash"` (dash on every level, again and again), `"no_slow"`
  (`player.web()` does nothing). William: `wave` (`sound_wave.gd` bursts marching out along the ground,
  `slam_hit`), `rush` (air only: hang 0.35 s, rush ~15 tiles, `slam_near` on the way, can't be hurt),
  and `"slam_fx": "waves"` (harmless sound waves when he slams). Cole: `condiment` (`condiment.gd`,
  an arcing bottle that splats with `slam_hit` within 52 px). Aiden is a gold brick with `"trail": "gold"`.
  Joey: `sixseven` (67 Mode for 10 s: `level.set_six_seven`, `TileChunk.six_seven` draws blocks as "67",
  every object gets a `Sticker67` and its own drawing hidden with `self_modulate`; he can be hurt normally).
  Calvin: `comic` (`level.comic_swap()`: blocks and backdrop take the next theme's look, enemies get
  `COMIC_SHADER`, a hue shift + posterize). While wearing Calvin, the title screen has PIXEL STUDIO
  (`scripts/ui/pixel_studio.gd`): repaint any palette thing (`CalvinArt.tabs()`) as pixel art, starting from
  the editor icon rendered in a SubViewport; saved as PNGs in `user://calvin_art/` (`scripts/calvin_art.gd`).
  Levels show them while wearing Calvin: `TileChunk.paint` for ground/ledge/ice/cloud/fake walls, a
  `CalvinArt.Sticker` on objects (tagged `map_char` in `_build_objects`; spawned enemies by `KIND_CHAR`). Sam: `hearts` (3 lives, `player.hearts`, the HUD shows
  `ability_hint`; whatever gets him is `smite`n, never a boss). Joey, Calvin and Sam have 1 ability each.
  Rosie: `"speed": 1.5` (fast, but less than Skull's 2) and `poop` (`poop_bomb.gd`: an arcing poop that
  explodes with `slam_hit` within 50 px, then leaves an acid pool on the floor for 5 s that `slam_hit`s
  enemies in it every 0.8 s; never hurts the skull). Her `"look": "retriever"` has a little brown dog on her back.
  Tim the Frog: perks `"jump": 1.2` (each jump ×1.2 as fast, ≈1.4× as high) and `"air_jumps": 4`
  (5 jumps before landing, on every level; read from the worn skin in `_max_air_jumps()`), and
  `slime` (a `dragon_fire.gd` shot with `look` "slime", `Abilities.draw_slime`). His `"look": "frog"`
  is `LookArt.draw_frog(..., pose)`: the player passes a leg pose (`_frog_leg_pose()`: crouched for
  the first moment of each jump, then legs stretched out behind; just a look, the jump isn't delayed).
  Thomas the Train: perks `"air_dash"`, `"dash_len": 2.5` (each dash 2.5× as long) and `"dash_kill"`
  (`level.ram_near` smites enemies he dashes into; `hurt()` does nothing mid-dash; bosses aren't rammed) + 1
  ability `train` (`train_shot.gd`: a toy train that drops to the floor, chugs along it for 3 s (off ledges too),
  smites enemies it runs into, crashes at walls, and `level.train_hit_boss()` takes a heart off a fighting boss,
  at most once a second, never while it's asleep/talking/hurt). His `"look": "tank_engine"` is a green engine
  with a skull on the smokebox.
  Jhon the Sniper Guy (`"look": "sniper"`, `LookArt.draw_sniper` + `draw_rifle`): perk `"sniper"` (read from the worn
  skin, `player._update_sniper` under "Jhon's sniper"): once the player has moved, the rifle fires by itself at the
  nearest enemy in `level.mobs()` that's on screen or up to `SNIPER_PAST` (3 tiles) past its edge with nothing solid
  in between (`level.smite`, never bosses), then reloads for `SNIPER_RELOAD` (5 s: bolt back, rounds in, bolt
  forward, a ring over his head). 1 ability `invis` (Camo Cloak, 15 s, 5 s cooldown, press again to end early):
  `player.unseen` like Jett's scarecrow, run speed × `CLOAK_SLOW` (0.6), drawn see-through with `self_modulate`.
  Noah the Beaver (`"look": "beaver"`, `LookArt.draw_beaver(..., chomp)`): 1 ability `gnaw` (Beaver Chomp, 0.5 s):
  `player._gnaw()` hands `level.gnaw(cells)` the cells `GNAW_TILES` (3) deep in front of him as tall as his body
  (UP/DOWN held: above/under him, as wide as his body); `level.GNAWABLE` (`#`, `=`, cracked `H`) turn into `.`,
  never the map's bottom row, and `_build_collision()` remakes the ground's collision. Tunnels stay for the level.
  Chance the Dice (`"look": "dice"`, `Abilities.draw_die`): 1 ability `dice` (Lucky Roll, 12 s cooldown): the die
  tumbles over him for the ability's 0.8 s, then `_roll_dice()` lands on 1-6 (`Abilities.DICE_FACES`): 1 stun the
  screen, 2 `level.smite_on_screen()`, 3 `active["luck_star"]` (can't be hurt, `smite_near` without bosses), 4
  `active["luck_fast"]` (`_speed` ×2), 5 `_boss_bonk()` (a heart off a fighting boss through `train_hit_boss`, else a
  super jump), 6 all of them.
  Jett's bread is a boomerang (`dragon_fire.gd` `boomerang`: out 0.5 s, back to him, through every
  enemy); his Scarecrow starts with crows that stun enemies within 6 tiles for 3 s.
  Master Builder copies the level (with `P` at the skull) to `Game.BUILDER_PATH`, opens the editor,
  and PLAY / BACK return in `"builder"` mode, which counts like the real level.
- **New map character:** add it to `LevelData.KNOWN_CHARS` and the level editor's palette too (`TABS` in
  `scripts/ui/editor_icons.gd`, with a picture in `draw_object` or `draw_cell`, and its
  `offset`/`bounds` if it isn't one tile big). Story-only characters (`&`, `q`, `r`, `@`) stay out.
- **THE HORDE:** new kinds of horde enemies go in `KINDS` in `scripts/horde.gd` (skeletons,
  zombies from wave 2, gremlins from wave 3); mention them in the `#horde` section of the website.
- **New world/theme:** consider adding a screenshot to the gallery (`website/img/<name>.webp`,
  1280×720 in-game capture with the HUD). The gallery is 3 wide: add shots in threes.
- **New level, or a changed map:** run `python3 tools/s_times.py levels/level_XX.txt --write` to
  give it an `s_time:` line (the rank's S time, see "Ranks" below).
- Also update the level table in `README.md`, and hint signs that name keys should
  mention the touch controls too ("SPACE (or the jump button)").
- **No hint signs after level 38** (except Griselda talking on the moon, see levels 101-110). The story: Griselda (`&`, the witch who puts up the signs) is
  caught hammering in her last sign at the end of level 38 and is too scared to go deeper into
  the Reaper's lands. Later levels teach new things with their `banner:` line instead. Don't add
  signs to levels 39+.
- The Reaper's line "I will let <boss> deal with you" belongs to the chase (`Y`/`Z`). Don't reuse
  it elsewhere (level 40's Reaper fight has its own lines).

## How the game is put together

Everything is drawn in code with `_draw()` (no sprite art), and sounds are generated in
code (`scripts/sfx.gd`, `Sfx.play("name", pitch)`). Music is the exception: elias's own tracks are OGGs in
`assets/music/` (converted from his WAV/MP3s, loudness evened out to about -14 LUFS), played by the
`Music` autoload (`scripts/music.gd`): `base` everywhere, and a boss's track while its boss bar shows
(`BOSS_TRACKS`, matched by the bar's name: Mortis, Alethea, Jett; a new boss track goes there).
Tracks cross-fade and carry on where they stopped. The music players use `PLAYBACK_TYPE_STREAM`: Godot 4.3's web default ("sample") unpacks a whole
track into browser memory (~70 MB a track, plus ~70 MB of JS heap), which crashed Chrome ("Aw, Snap!"); keep long sounds streamed. On the website the browser plays the music instead (`website/play/music.js`, loaded by the
Web export's head include; `Music` only calls `skullMusic.want(track, volume)`): the web export has no threads, so Godot mixes
sound on the game's thread and any slow frame (the shop, busy levels) made the music stutter. `website/web_music.py` (run by
`build.sh`, needs ffmpeg; the workflow installs it) turns every `assets/music/*.ogg` into a hashed MP3 + `music/tracks.json`,
so a new track needs nothing extra. Pause menu → MUSIC: ON/OFF (`Game.music_on`, saved). Autoloads: `Config` (colours, themes,
title text), `Game` (level list, save file, scene changes, input map, phone zoom), `Sfx`, `Music`, `Net` (multiplayer), `Chat` (FRIENDS chat), `Ideas`, `Clans`, `Share`, `Daily`, `Admin`.

- `scripts/level.gd` builds a level from its text file: `level_data.gd` parses it (blocks
  are placed left to right, bottom-aligned, min height 20), `tile_chunk.gd` draws tiles in
  16-column slices, solid tiles are merged into as few collision rectangles as possible,
  then every map character becomes an object in `_build_objects()`. It also wires up warp
  pairs, the Reaper, the boss, the HUD and the touch controls.
- `scripts/player.gd` is the skull: movement, powers, death/respawn, warping, drawing.
- `scripts/objects/` one file per thing (enemies, hazards, platforms, bosses, projectiles).
- `scripts/ui/` HUD, title screen (and How to Play panel), level select, story intro,
  touch controls, `ui.gd` (button/label/panel helpers in the game's style).
- Secret codes: the title screen's CODE button (or typing one on the title screen) calls
  `Game.try_code()`, which unlocks every level, sets `Game.code_best` (the code score shown on
  every level; real `best_times` are kept) and saves. `Game.GEM_CODES` (salted hash with `GEM_SALT` → gems; one 5,000-gem code now) are codes that
  put gems in the gem bag instead, once per save (`used_gem_codes`); `Game.INFINITE_CODE` (a hash) turns
  `Game.infinite_gems` on; `Game.is_code()` checks every kind. `Game.BAN_CODE` (salted hash, `BAN_SALT`) bans the save for good (`Game.banned`, saved in
  `[progress]`): `Game._process` swaps any scene for `scenes/banned.tscn` (`banned_screen.gd`, no buttons).
  elias: it can't be undone, so there's no unban code. Bumping `Game.GEM_RESET` empties every
  save's gem bag once (and turns infinite gems off; bought skins are kept). The level menu's SCORES: REAL / CODE button
  (only there once a code was used) flips `Game.show_code_scores`; `Game.shown_best(i)` picks. `Game.CODES` holds only SHA-256 hashes of the codes. **Never write a code itself
  anywhere on GitHub** (code, comments, docs, commit messages, PRs): the owner keeps them secret.
- No collab codes: the Hallow Heads collab code leaked, so elias had it, its 12 Hallow Heads skins and level 50's
  collab picture (`$`) and invisible stairs taken out (2026-12-19; `SKIN_REVOKES` 2 takes the skins from saves).
- Skins (`scripts/skins.gd`, shop in `scripts/ui/shop.gd`, title screen → SHOP; tabs SKINS,
  SEASONAL, PACKS, BOUGHT): gems carried
  into the exit portal go in `Game.gem_bag` (`complete_level`). `Skins.draw_skin(ci, c, r, skin, time, look)`
  draws a skull wearing a skin (bone, eye, hat, fx `rainbow`/`ghost`; `draw_hat_back` for hat parts
  behind the head, like the turkey's feathers); the player draws itself
  with `Game.current_skin()`. MAKE YOUR OWN costs `CUSTOM_PRICE` (500,000, the owner's choice; a
  full run of the game is about 1,300 gems) and opens the skull maker (`Game.custom_skin`).
- Ranks: finishing a level gives S/A/B/C/D/F for the time (`Game.RANKS`, `Game.rank_for(index, time)`):
  S up to the level's `s_time:` (header line, `Game.s_time(i)`), A up to 1.25×, B 1.5×, C 2×, D 3×,
  F slower. Each rank also gives gems every time you finish (`RANKS`' 4th value, `Game.rank_gems()`:
  S 75, A 55, B 45, D 5, F 0 are the owner's numbers, C 35), added in `complete_level` (`rank_gems_added`).
  The level-complete screen shows the letter, its gems, and the time to beat for the next rank;
  the level menu shows the best time's rank (worked out from `best_times`, nothing extra saved); levels made in the editor have no S time, so no rank (`hud.custom`).
  The S time is "every power used as well as you can, dash spammed the whole way":
  `tools/s_times.py` finds the fastest route with the level's abilities (Dijkstra over
  check_level.py's physics, with dash-spam running, cannons, warps, keys and doors), adds a fixed
  `BOSS_TIME` per boss, and gives back a little for people (`HUMAN_SLACK`: ×1.1 + 1 s). Parts the
  search can't get through (vents in pits, gravity zones, witch/troll bounces) are guessed at
  `FALLBACK_SPEED`. The owner can change any level's `s_time:` by hand.
- ACHIEVEMENTS (title screen, top left; `scripts/ui/achievements_menu.gd`, a tree like a block game's
  advancement screen but drawn in our style): `scripts/achievements.gd` `LIST` (id, parent, name, text,
  icon, gems, `goal` [counter, number], `at` = column/row in the tree). Counters: `Game.achievement_value()`
  works out levels/bosses/ranks from `best_times` (real runs only, so codes don't give gems), pets from the
  pet lists; the rest are `Game.stats` (saved), bumped with `Game.add_stat()` where they happen (deaths and
  stomps in levels, skins/packs in the shop, spins, horde waves, races, levels made; "flawless" and
  "all_gems" are lists of level indices). Claiming (`claim_achievement`) puts the gems in the bag; claimed
  ids are `Game.claimed_achievements`. Boss levels come from `LevelData.BOSS_CHARS` (read in `read_header`):
  **a new boss's map character goes there too**. Gems are one-off: all of them together are ~7,000 (keep
  new ones in line: 25-100 small, 150-350 medium, 500-750 for the biggest). New features (a new mode,
  pack or world) can get a branch: add `LIST` entries hanging off `first_level` in a free row.
- BATTLE PASS (title screen, top left under ACHIEVEMENTS; `scripts/battle_pass.gd`, screen
  `scripts/ui/battle_pass_menu.gd`, `scenes/battle_pass.tscn`): a free track that changes every calendar month
  by the player's clock (`Game.bp_season` = "YYYY-MM"; `Game.check_season()` at load/claims starts a new one and gives
  last month's unclaimed rewards, shown once on the title screen via `Game.season_news`). Stars (`Game.add_season_stars`):
  levels in `complete_level` (`season_level_stars`: `STAR_LEVEL` + `RANK_STARS`, each level `RUNS_PER_DAY` (2) times a
  day, `STAR_DAY_BONUS` for the day's first; `Game.stars_added` for the HUD's "Pass stars" row), daily spin, HORDE waves,
  IRON HEART bosses, race stages. `TIERS` (20, `STARS_PER_TIER` 75): 850 gems, a free skin pack, a free pet pack, and
  the month's two skins (`MONTHS[m]` "mid" at tier 10, "top" at 20). Month skins are in `SKINS` with `"bp"`: the month;
  never for sale, they come back the same month next year. Their hats start with `bp_`
  and are drawn in `scripts/season_hats.gd` (not in the skull maker's `HATS`). Saved: `bp_season`, `bp_stars`,
  `bp_claimed`, `bp_runs` in `[progress]`. Achievements `pass_5/10/20` count `stats["bp_tier"]` (best tier in a month).
  Website: `website/img/battle_pass.webp` (every month's pair, 900 wide) in `#skins`.
- CREDITS (title screen, top right under DAILY SPIN; `CREDITS` in `scripts/ui/title_screen.gd`): rolls the team up the screen by
  department, as elias gave it (keep the spellings), with "Made with the help of Claude" at the bottom.
- DAILY SPIN (title screen, top right; `scripts/ui/daily_wheel.gd`, wheel drawn in code): once a day by
  the player's clock (`Game.last_spin` = `Game.today()`). Slices are `Game.WHEEL` (gems or `"pack"`, a
  `"weight"` out of 100); `roll_wheel()` picks, `claim_spin()` gives the prize and saves *before* the wheel
  turns. The pack slice is `open_pack(id, true)` (free; a skin you own gives half back). The owner said
  "don't make it too OP": it averages ~45 gems a day (less than one S rank), so keep prizes small.
- Save file: `user://skullrun_save.cfg` — `[progress]` (unlocked, best times/gems, code_best,
  seen_intro, gem_bag, owned_skins, used_gem_codes, admin_gifts, horde_best, speed_best, last_spin, got_pets, active_pets, dead_pets, pet_army,
  stats, achievements) and `[settings]` (touch_layout, show_code_scores, skin, custom_skin, username, pet, music_on). `Game.save_progress()` writes both.

### Player numbers (1 tile = 32 px)
Jump ≈ 4 tiles (plan for 3), + double jump ≈ 7 (plan for 6), dash+double clears 9–10 tiles.
Physics runs at 60 ticks with **physics interpolation on**: after teleporting anything
(respawn, warp, boss teleport) call `reset_physics_interpolation()`, and
`camera.reset_smoothing()` for the player.

Wall jumps: you can't kick off the same side twice without landing. Kicking back and forth
up a shaft refills double jump and dash; a kick off a *lone* wall uses up the double jump
instead (or is a half-strength hop if it's gone), so one wall never gets you higher than a
double jump (~7.5 tiles). Walls with any ice beside the body can't be grabbed.
Walls 10+ tiles tall are used in levels as "can't climb this".

### Map characters added in levels 16–20
- `a`–`h` warp portals (exactly two of a letter). The player shrinks into the portal,
  reappears at its twin with the same velocity, and the camera glides over (offset tween).
  The arriving portal ignores the player for a moment so they don't bounce back.
- `F` flame jet: fires up from floors / down from ceilings, 9 tiles (taller than a double
  jump) or until the first solid tile (`level._flame_length`); every jet in a
  level shares one 3-second rhythm (glows at 1.6 s, fires 2.0–3.0 s).
- `Y` / `Z` the Reaper chase (`reaper.gd`): past column Y he chases through walls at 150 px/s
  (player runs 250), catching up fast if more than ~14 tiles behind (less on zoomed phones,
  so he stays visible); stop for ~2.5 s and he catches you. At column Z he teleports next to
  the skull, freezes it, says "I will let <boss> deal with you", and is gone for good.
  Only put run-forward obstacles between Y and Z (no waiting puzzles, no backtracking).
- `L` Mortis the Lich (`lich.gd`): arena = space between the walls left/right of `L` on its
  row. Floats, casts soul bolts / soul rain, teleports from round 2, then sinks "drained"
  (always to a spot with nothing overhead) to be stomped. 3 hits. `K` is the Bone King.
  Each boss has `BOSS_NAME`; the level keeps `boss_name`; the exit stays hidden until the
  boss is beaten; on player respawn the boss resets.

### Map characters added in levels 21–25
- `Q` witch (`witch.gd`, drawing in `draw_witch`): hovers on a broom, throws a potion
  (`potion.gd`, smiley face in `draw_potion`) every 2.6 s when the skull is within 12×8 tiles,
  aimed to land where the skull is now, so it misses a skull that keeps moving. It explodes on
  ground, walls or the skull (blast radius 46 px). She won't throw at a skull within 3 tiles
  (the potion would pop out inside it as it stomps her). Stomp or slam to defeat her; she
  comes back when the skull respawns (`reset`), so level 25 uses witches over magma pits as
  trampolines (bounce + double jump up cliffs too tall to double jump). Her hitbox
  spans about 1.5 tiles under her centre, so place her with two empty rows above the ground.
  Never put witches where players must stand still (jet waits, moving platforms).
- `m` hidden magma (`magma_block.gd`): solid like `#` and drawn as a plain block by the tile
  slices; each block fades in a glow when the skull is within 6 tiles (full at 3) and kills on
  touch. Single jumps over patches wider than 3 get tight, so keep jumped patches ≤ 3 wide.

### Map characters added in levels 26–30
- `>` / `<` cannon (`cannon.gd`): touching it calls `player.blast()`, which moves the skull to
  the muzzle and fires it at 55° and 1100 px/s, with double jump and dash refilled. While
  `_blast_time` runs the skull keeps its speed: holding forward keeps it, no input slows it
  gently, pushing back brakes hard. Landing at the same height: about 17 tiles out (20 holding
  forward, 9 braking), about 7.7 tiles high at the top. Don't put ceilings over the barrel.
- `D` skeleton guard (`skeleton_guard.gd`, `draw_guard`): stationary, turns to face you after
  0.35 s behind him; stabs (0.45 s wind-up) when you're within 3 tiles at his height. 2 HP:
  after the first stomp (knockback + 0.35 s grace) he holds his spear up for 1.3 s.
- `A` Alethea the Happy Clown (`alethea.gd`, `draw_alethea`; props in `clown_prop.gd`,
  springs in `jack_box.gd`): 5 HP, crazy at 3 (`CRAZY_AT`: RAGE banner, faster, adds
  confetti, jack-in-the-box springs and a double charge). Only hittable while DIZZY after a
  charge ends at a wall; a charge that starts against a wall just turns her round.
- All three bosses only take a stomp when they're down (Bone King STUNNED, Mortis DRAINED,
  Alethea DIZZY); landing on them any other time bounces the skull off without hurting either.
  The HUD banner moves below the boss bar while the bar is showing.

### Map characters added in levels 31–35
- `N` evil snake (`snake.gd`, `draw_snake`): slithers at 60 px/s, turns at walls and ledges;
  sees you 4.5 tiles ahead at its height, rears up 0.45 s (can't be stomped then), lunges
  at 470 px/s for 0.32 s, rests 0.7 s. One stomp or a nearby slam.
- `U` olive (`olive.gd`, `draw_olive`): waddles at 35 px/s; sees you 5 tiles ahead, hops,
  then charges at 300 px/s until a wall or ledge (then dizzy 0.8 s). One stomp. Level 32
  ("Snakes Cave") is all olives with no signs or banner on purpose: keep it that way.
- `%` fake wall (`fake_wall.gd`): no collision, not solid for `level.is_solid_at` (so snakes,
  skeletons and fire pass through), but drawn like ground (above everything, `z_index` 5) by
  `TileChunk.draw_block`, fading near the skull. `level._cover_hidden_things()` turns gems/snakes
  inside a `%` run into `%` in `grid` (objects are still built from `_map`).
- Themes `serpent` and `olive`. The olive theme sets `"style": "olive"`, which makes
  `TileChunk.draw_block` draw olives, gems draw as olives and spikes as olive toothpicks.

### Map characters added in levels 36–40 (themes `cave` and `hollow`)
- Themes `cave` and `hollow` set `"style": "stone"`: `TileChunk.draw_block` draws rough rock
  (`_draw_stone_block`: lumps, cracks, pebbles, moss/crystal tops, drips under ceilings) instead
  of bricks. Cave rooms are about 15 tiles tall; only the puzzle tunnels are low.
- **Tile drawing must stay cheap**: caves are mostly rock and every visible cell is drawn every
  frame. No `draw_circle` in tile code (one circle is a big polygon; circles per cell made the
  cave levels 3-7x slower). Use rects and small polygons (`_lump`), and keep deep rock plain.
  Objects that sit still (hanging stalactites) shouldn't `queue_redraw()` every frame.
- `!` falling stalactite (`falling_stalactite.gd`, `draw_stalactite`): in the cell under a ceiling.
  Triggers when the skull is under it (±40 px, up to 16 tiles down, nothing solid between),
  shakes 0.5 s, falls (deadly only while falling), shatters, regrows after 3 s. Running under
  is safe; keep them away from wait spots and checkpoints. `once` mode (Jett's cave-in) drops
  straight away and doesn't regrow. Listed in `level.stalactites`.
- `t` cave troll (`troll.gd`, `draw_troll`): 40×58, walks 45 px/s, turns at walls/ledges. Sees
  6 tiles ahead → 0.7 s wind-up → thump: two shockwaves (`BossShockwave`, `life` 1 s) and every
  stalactite within 52 px (sideways) above him is triggered (`trigger()`). Landing on his head calls
  `player.launch(-760)` (≈5 tiles, refills double jump); landing anywhere on his top half counts,
  and touching him doesn't hurt for 0.3 s after a bounce (the skull is still inside his hitbox for
  a frame or two on the way up). Only a falling stalactite KOs him (`level.trolls`, `covers()`,
  `crush()`). Like witches, every troll comes back (`reset()`) when the skull respawns, so a
  route that needs a troll bounce never breaks. Don't hang rocks over a troll that's needed as
  a trampoline (his own thump would drop them on him).
- `O` Jett the Scarecrow (`jett.gd`, `draw_jett`; `sickle.gd`): 5 HP, crazy at 3. Sickle goes out
  low (20 px up) and back high (100 px up). Summons witches (`witch.summoned`: pop in, in group
  `boss_projectile`, freed when stomped; max 2, crazy 3). Hops (shockwaves), then a leap aimed at
  the skull → STUCK (2.4 s, 1.9 crazy): the only stompable state. Crazy adds CAVE_IN (6 `once`
  stalactites from the ceiling, one over the skull) and a double leap. Needs ~11 tiles of headroom.
- `r` the Reaper's fight (`reaper_boss.gd`, `grave_hand.gd`, `reaper_skull.gd`): can't be hurt
  (stomping bounces you off, he laughs). Survive 30 s (the boss bar counts down, the label shows
  the seconds) of homing skulls, grave hands and a low scythe sweep. Then he talks, grabs the skull
  (`player.held` = the Reaper moves it; `player.tumble`/`draw_scale` spin and shrink it), flings
  it into the distance (twinkle), fades to black ("Far, far away..."), and drops it at
  `level.boss.drop_point()` (left side of Jett's arena), which becomes the respawn point.
  Dying during the fight restarts the 30 s.
- `&` Griselda (`griselda.gd`, `draw_griselda`): hammers a sign; when the skull comes within
  6 tiles she freezes it (`player.frozen`, `level.cutscene` stops the clock), talks (JUMP skips a
  line) and flies off.

### Map characters added in levels 41–45 (theme `plains`: the Reaper's lands)
- Theme `plains`: dusky red sky, a moon, scenery `fields` (the Reaper's castle far away on the
  far layer, dead trees, broken fences, windmills on the near layer). Normal brick tiles.
- `k` skeleton horse rider (`horse_rider.gd`, `draw_rider`): body 68×44 (feet at y = 22), trots at
  60 px/s, turns at walls/ledges, turns to face the skull after 0.9 s close behind. Skull within
  2.6 tiles in front (and up to ~3.5 tiles above) → WINDUP 0.6 s (flaming sword raised behind his
  head, not dangerous) → SWING 0.18 s (the blade from `sword_hand()`, 74 px long, hurts within 18 px;
  reaches ~2 tiles past the head at skull height) → REST 0.5 s → 0.6 s cooldown. Landing on the front
  60% of the horse (`d.x * dir > -6`) knocks it out and spawns a normal `Skeleton` (`hop_off()`:
  0.6 s when it can't hurt you); landing on the rider's back bounces you without hurting anything.
  Slamming onto it just bounces (no `slam_hit`). Riders are in `level.critters` and don't reset on
  respawn, so never make a route depend on one.

### Map characters added in levels 46–50 (theme `castle`: round the Reaper's castle)
- Theme `castle`: grey-violet stone, lilac tops, purple moat, a moon, scenery `ramparts` (towers
  on the far layer, the castle wall with battlements, windows and banners on the near layer).
- `?` vanishing block (`vanish_block.gd`, one node for all of them, like `fake_wall.gd`): solid
  (merged into the level's collision like `#`, and `is_solid_at` counts it, so walkers walk on it
  and you can wall jump off it), but not drawn by the tile slices. Fully visible farther than
  `SHOW_DIST` (9 tiles), gone within `HIDE_DIST` (5 tiles): you see a path from far away and cross
  it from memory. The block under the skull's feet shimmers for a moment. Gems over the first
  blocks show the way; let players see a path from 9+ tiles away before they must cross it.
- `=` cloud: solid, drawn by `TileChunk._draw_cloud` (rects and `_lump`s only, no circles).
- `q` caged baby unicorn (`unicorn_cage.gd`, in `level.cages`): `jiggle()`, `open()` (the baby
  hops out and prances). Drawn with `Alexandra.draw_unicorn` at `BABY_SCALE`.
- `u` Alexandra the Unicorn (`alexandra.gd`, `draw_unicorn`, `unicorn_star.gd`, `rainbow_drop.gd`):
  5 HP, furious at 3. Her cutscenes are coroutines driven by her own `_tick` signal (emitted from
  `_physics_process`, so they stop while paused); `_line()` shows a speech bubble over her or the
  skull (JUMP skips). With cages in the level she hides until the skull comes within 7 tiles of the
  first cage: the skull walks over (`player.auto_walk`, a frozen skull walking), frees baby 1,
  starts on lock 2, she swoops in, talks, ZAPS (white flash): the skull and she move to her arena
  (`drop_point()`), `_sky_layer` (a bright sky, CanvasLayer -98) turns on, the drop spot becomes
  the respawn point. Fight: ZOOM is the main attack (poof to the far wall, wind-up, scream
  "ALEXANDRAAA!" (`_scream()`, a rainbow label, `Sfx "scream"`), zoom across at 980 px/s (1180
  furious), back and forth 3 times (5 furious; furious odd passes go through the air at
  `AIR_LANE`, so stay down), then DIZZY: the only stompable state. Also STARS (horn volleys) and
  RAIN (rainbow drops with floor warnings). At 1 HP: `_cage_scene()` drops a golden cage on the
  skull, "EXPLAIN YOURSELF!", the skull tells its story, she says sorry, `defeated` is emitted
  (`defeat_text()`: "ALEXANDRA IS YOUR FRIEND NOW!"). Dying resets her to 5 HP; the cutscenes
  never replay. Her arena should be ~30 tiles wide (one screen), so you always see her zoom.

### Map characters added in levels 51–55 (theme `dungeon`: under the Reaper's castle)
- Theme `dungeon`: dark green-grey stone, mossy tops, green slime, no moon, scenery `dungeon`
  (a vaulted roof and barred cells on the far layer, chains and torches on the near layer).
  Levels 51-55 have a 2-row ceiling and the floor at row 18.
- `+` key (`key.gd`, `draw_key`): HOME (bobbing, sparkles) → touched: FOLLOW (trails behind the
  skull, in a line if there are several; jumps to the skull if it's 260+ px away, e.g. after a
  warp) → the player's `fancy_move` signal (double jump, dash, the donut's roll) → LOST (wobbles
  0.5 s) → RETURN (floats home). `player.died` sends carried keys home too. `level.keys`,
  `carried_keys()`, `key_slot()`, `take_key()`. Any key opens any door. `_cover_hidden_things`
  covers keys inside `%` runs like gems.
- `[` locked door / `]` where it leads (`key_door.gd`, `draw_door`): background objects on the
  floor (no collision). Paired in order from the left (`level._pair_doors`), each pair coloured
  from `PAIR_COLORS`. Touching `[` with a key: the skull is `frozen` (can't be hurt), the key flies
  into the padlock (0.3 s), both doors open (0.5 s), then the skull warps to the partner
  (`player.warp_to`). Open doors are a two-way warp pair (rising edge of the skull entering, plus
  `arrive()` cooldown so you don't bounce back); they stay open after a respawn. Routes from a key
  to its door must not need a double jump or dash: `tools/check_level.py` checks that ("key mode").
- `z` zombie (`zombie.gd`, `draw_zombie`; `zombie_head.gd`, `draw_head`): 55 px/s like a skeleton,
  turns at walls/ledges and turns round after 1 s with the skull close behind. Skull in front
  (1.5-8 tiles, < 4 rows) → WINDUP 0.55 s → throws its head (gravity 450, flight `|dx|/420` s, so
  nearly flat) → HEADLESS 1.6 s (stumbles on) → new head pops on, 1.2 s cooldown. The head hurts the
  skull, splats on solids, and calls `level.zombify(enemy)` on anything in group `zombie_food` it
  touches (`can_zombify()`, `zombie_box()` on Skeleton, SkeletonGuard, Snake, Olive, HorseRider):
  the enemy is freed and a zombie in state TURN (0.8 s, harmless) stands where its feet were.
  Stomp/slam/dragon fire → SINK (squash into a dirt mound) → DOWN 3-5 s → RISE 1.4 s (a hand pokes
  out, then it grows up out of the ground) at the last spot it stood. Zombies never reset or die
  for good. A head can fly over a 1-tile post: use 2-high posts between zombies and checkpoints.

### Map characters added in levels 56–60 (theme `sewer`: under the dungeons)
- Theme `sewer`: brown brick, teal slime tops, yellow-green sludge (`~`), no moon, scenery `sewer`
  (a flat wall with big round tunnels on the far layer, pipes dripping sludge and round grates on
  the near layer). Like the dungeon: 2-row ceiling, floor at row 18.
- `i` gremlin (`gremlin.gd`, `draw_gremlin`): small (feet at `FEET` = 10 px under its middle), only
  visible near the skull (fades in from `SHOW_DIST` 5 tiles, full at 2.5). SNEAK 75 px/s, turns at
  walls/ledges. Skull within `SEE` (7×5 tiles, either side) and there's ground under it → DIG 0.4 s →
  UNDER 0.45 s → WARN 0.75 s: moved to the ground under the skull (`_spot_under_skull()`: first
  solid cell up to 6 tiles down, not when the cell above it is spikes/lava/a flame jet, so never
  under moving platforms over sludge), a big shaking crack and two eyes → POP (−560 px/s, ≈2.7
  tiles, hurts) → GIGGLE 1.3 s → 1.4 s cooldown. No skull spot for 1.5 s: it comes back up where it
  dug. A stomp (`is_falling_onto` + `bounce()`) knocks it out (`defeated`, freed), except in POP
  while it's still flying up (`_stompable()`); `slam_hit()` (a nearby slam, dragon fire) does too,
  unless it's underground. Dashing does nothing special (the old dash knock-out is gone). Touching it otherwise hurts. Gremlins never reset. In group
  `gremlin`; not zombie food. Keep them 9+ tiles from checkpoints (1-tile posts fence them in) and
  away from wait spots; a dash drops keys, so on a key route gremlins are stomped or dodged.
- `n` Ben the Zombie (`ben.gd`, `draw_ben`; `ben_head.gd`, `draw_head`): 6 HP, angry at 3
  (`ANGRY_AT`). SLEEP (snoring, wakes like Jett when the skull is in the arena) → INTRO → pattern
  WALK, FLOP_CROUCH, CALL, WALK, THROW_WINDUP (angry: FLOP ×3 (`FLOPS_ANGRY`), CALL, WALK, THROW). FLOP: a leap at
  the skull with green shockwaves on landing. CALL: up to 2 (angry 3) gremlins with `chase` set, in
  group `boss_projectile`, rise out of the floor 5+ tiles from the skull. THROW: his head
  (`BenHead`, `splits`) flies up toward the skull and at the top of its arc splits (`split` signal,
  `_split_head`) into `SPLIT_HEADS` (5) small heads (`size` = `BenHead.SMALL`) fanned out
  `SPLIT_SPREAD` px/s apart, so there are gaps to jump through. They bounce (2 floor bounces, angry
  3, always off the walls), rest chomping, and hop after the skull every `hop_wait` s (1.3, angry
  0.7); they hurt on touch. The body is HEADLESS 3.0 s (2.5 angry), stumbling, with a
  shorter hitbox: the only stompable state (land on his shoulders). Then HEAD_BACK: every small
  head hops home (`call_back`, `home` signal, `_one_head_home`). Landing on his head otherwise bounces you off. A hit pops the
  head back on and clears shockwaves and gremlins. Needs a 30-wide arena with 9+ tiles of headroom.
  Level 60 has the rubber duck river (`w`) before his arena (it replaced a Reaper chase).
- `w` rubber duck (`rubber_duck.gd`, `draw_duck`): an `AnimatableBody2D` (one-way back, 88 px wide,
  `BACK` 21 px over the waterline = the bottom of its cell; put it in the row above `~`). WAIT (bobs)
  → the skull stands on it → DRIFT right at `SPEED` 130 px/s → front reaches a cell whose `~` row
  isn't `~` or whose own row is solid → WOBBLE 0.5 s → SINK 1 s (a rider sinks into the sludge) →
  GONE 1.6 s → RISE at home. `reset()` on respawn. Keep its x in `_x` (reading `position` back with
  `sync_to_physics` lags, so `position.x +=` never moves it). Solids one row above its row knock the
  skull off (low bridges to hop; the head tucks under them); shores you board from are 1 tile above
  the `~` (the back is 11 px under that). `check_level.py` treats a ride as floor; `s_times.py` adds
  the drift time (`DUCK_SPEED`).

### Levels 61–65 (theme `nest`: the spiders' nest under the sewers)
- Theme `nest`: dark violet rock, silk-white tops (`tile_top`), purple venom (`~`), no moon,
  `"style": "web"`: `TileChunk.draw_block` draws the stone block and then `_draw_webbing` (strands
  sagging under ceilings, loose threads with egg sacs, corner webs (`_corner_web`) where a ceiling
  meets a wall, silk on the sides, tufts on top; lines and `_lump`s only). Scenery `nest`: a cave
  roof with big round webs (`_web`) on the far layer, threads with wrapped bundles and egg clusters
  on the near layer. Like the sewer: 2-row ceiling, floor at row 18. No boss in 65.
- Spider columns are timing gates: keep them 3+ tiles from checkpoints, wait spots and each other.
  A low tunnel (its roof joined to the top ceiling) gives a short, fast spider. Spiders all start
  where they're drawn: spiders drawn in the same row move together (easy), different rows stagger.
  `tools/s_times.py` adds `SPIDER_TIME` (0.6 s) per spider.

### The spider (`s`, for levels 61–65)
- `s` spider (`spider.gd`, `draw_spider`, an `Area2D` like the bat): runs straight up and down its
  column through anything solid at `SPEED` 360 px/s (a bat peaks at ~110). Track: `level.gd` scans the
  column from the top of the map past solid cells (`top_y`, legs up under the ceiling) and from the
  bottom up past solid cells (`bottom_y`, standing on the floor); no ceiling = the top of the map.
  At each end TURN (0.55 s: flips over in the first `FLIP` 0.22 s, then the legs twitch), then RUN
  feet first, trailing a faint silk line, with a `skitter` sound when the skull is within 11 tiles.
  Starts where it's drawn, heading for the farther end (that's how levels stagger spiders). Touch
  hurts (`RADIUS` 13); no stomp, slam or dragon fire. Never resets. `level.spiders`. Keep spider
  columns off checkpoints and wait spots.

### Levels 66–70 (still theme `nest`): webs, eggs, black widows and King Goliath
- `x` sticky web (`web_patch.gd`, `draw_web`; an `Area2D` the size of `size`): while the skull overlaps it,
  `player.web(STICK)` keeps `player.webbed` topped up (0.35 s). Webbed (`player.gd`, `WEB_SLOW`/`WEB_JUMP`):
  run speed ×0.25, every jump ×0.7, no dash. `life` > 0 = it melts away (the boss's webs, 5 s).
- `0` spider egg (`spider_egg.gd`, `draw_egg`): wobbles from `WAKE` (5 tiles), hatches a widow after `HATCH`
  (2 s). Popped by a stomp (bounce) or a slam close by. Map eggs `reset()` on respawn; `laid` ones (the boss's)
  start their timer at once, fall to the floor and are freed. Group `egg`.
- `y` black widow (`black_widow.gd`, `draw_widow`): CharacterBody2D, sleeps until `WAKE` (8 tiles), then
  CHASE at `SPEED` 190 (re-aims every 0.22 s, so it overshoots a skull that jumps over it), climbs walls
  in its way (`CLIMB`, up to 2.5 s), gives up past `GIVE_UP` (16 tiles). Touch kills; a stomp just bounces;
  `slam_hit()` → FLIPPED (1.6 s, harmless), second slam → `defeated`. A slamming skull is never hurt by it.
  Map widows `reset()` home; `hatched` ones are freed on respawn. Group `widow`. In `Abilities.MOBS`.
- `j` King Goliath of the Nest (`king_goliath.gd`, `draw_goliath`; `goliath_web.gd`, `poison_blob.gd`,
  `silk_cage.gd`, `hyper_beam.gd`, orange `fireball.gd`s). **The name is a prototype**: it lives in `BOSS_NAME`
  / `BOSS_TITLE` (and level 70's banner and README/website text). A Node2D with no physics: `position` is his
  feet, on the floor or the ceiling (`_flip` 1 / -1 draws him upside down; `_gp()` maps body points).
  WAIT on the ceiling → DROP_IN when the skull is in the arena → rounds of 3 attacks then REFILL
  (`ROUNDS_NORMAL`, `ROUNDS_NEST`; a crawl before each attack except a spit straight after a web). REFILL
  (3.5 s, 3.0 nest) is the only time landing on top hurts him (any other time it bounces you off; touching
  him hurts, except during REFILL). At `NEST_AT` (3) → NEST (eyes green → red, corner webs). Attacks:
  WEB (web patch where it hits, 5 s), SPIT (blob → 2 globules → 4 droplets on missing), PINCER (rear, lunge,
  smash: 2 fireballs, fangs STUCK 2 s; the fang segment kills), EGGS (CLIMB to the ceiling, SCUTTLE 4 s
  laying an egg every 0.75 s, `MAX_BROOD` 6), CAGE (`silk_cage.gd`: follows the skull 0.6 s, stops and
  flashes 0.6 s, then 3.4 s of strings that kill: 8 wide, 6 tall, no floor string), BEAM (`hyper_beam.gd`:
  AIM 1 s, LOCK 0.35 s, FIRE 0.45 s; confuses for 5 s (`player.confuse`, LEFT/RIGHT swapped) or kills a
  webbed skull). Everything he makes is in group `boss_projectile` and is cleared on a hit or a reset.
  Level 70's arena is 32 wide with the ceiling 12 tiles up.

### Levels 71–75 (theme `clockwork`: the Reaper's clockworks under the nest)
- Theme `clockwork`: iron plates, brass tops, molten orange `~`, no moon, `"style": "metal"`
  (`TileChunk._draw_metal_block`: rivets, vents, a brass trim with hazard stripes; rects only). Scenery
  `clockwork`: a cave roof and big gears (`Scenery._gear`) far off; pipes, hourglasses and pendulums near.
  Like the nest: 2-row ceiling, floor at row 18. No boss (the next one is at 80).
- `{` red / `}` blue blocks (`switch_blocks.gd`, one node for all of them, `level.switch_blocks`): only
  one colour is solid (`red_on`, true at the start); the other is a dotted outline. One collision shape per
  run in a row, switched with `set_deferred("disabled")`. A shape that turns solid with the skull inside
  waits in `_pending` until the skull is out. `level.is_solid_at` follows the state. `save()` on every
  checkpoint, `restore()` on respawn. Not drawn by `TileChunk`; Calvin can't paint them.
- `/` lever (`lever.gd`): an Area2D (24×48, half a tile taller than its cell); entering it calls
  `switch_blocks.flip()` (0.35 s cooldown); it points left/red or right/blue. Floor levers go right in
  front of the wall they open, under a low roof or on a post you land on (a hop sails over a lone
  floor lever: a test run did exactly that before a lava pit). Bridges sit flush with the floor (lava
  one row lower). `check_level.py`/`s_times.py` keep a `flip` per search state (`Level.levers_touching`).
- `l` cog (`cog.gd`, `draw_cog`): rolls clockwise round the outline of the solid ground next to it
  (`SOLID` "#Im=*", picked below, above, left, right), `GAP` 15 px out, round outer corners, `SPEED`
  95 px/s, hurts on touch (`HIT` 12), can't be stomped. The outline is of everything joined to that
  block, so only put cogs by floating islands (3×1 stepping stones, or blocks hanging one row over a
  floor = gates). In `Abilities.MOBS`; `s_times.py` adds `COG_TIME` per cog.

### Levels 76–80 (theme `void`: the Warp Demon's void under the clockworks)
- Theme `void`: black glassy rock with violet cracks (`"style": "void"`, `TileChunk._draw_void_block`, rects and small
  polygons only), violet tops, purple goo `~`, no moon, scenery `void` (stars, shadow portals, rocks far off; floating
  islands with chains near). Like the clockworks: 2-row ceiling, floor at row 18.
- `"` watcher (`watcher.gd`, `draw_watcher`, an `Area2D` like the witch, `level.watchers`): hovers, eye follows the
  skull; within `RANGE` (9 tiles) with a clear line → glows `WINDUP` 0.7 s → a `ShadowOrb` (170 px/s) → `COOLDOWN`
  2.4 s; not at a skull within `CLOSE`. Stomp/slam → `defeat()` + `bounce()` (a trampoline, like witches); `reset()`
  on respawn. `summoned` ones (William's Watcher Snap) are `boss_projectile`s and `poof()` when he drops his effigy.
  In `Abilities.MOBS`.
- `|` shadow flame: a `FlameJet` turned on its side (`rotation` ±90°, see `level.gd`), firing away from the solid
  cell left or right of it, `_side_flame_length` (9 max), the same 3 s rhythm as `F`. The editor draws it in `draw_cell`.
- `shadow_orb.gd`: a straight shot that hurts and pops on solids; looks `orb`, `spike`, `bolt` (`max_dist`).
- `p` William the Warp Demon (`william.gd`; `draw_william`, `draw_hand`, `draw_effigy`, `draw_sheath`). The design is
  elias's. `position` = his body centre (he hovers `HOVER` 7.2 tiles over the floor); hands are separate points
  (`_hands`, `_form`: hand/fist/blade/hammer/flail/gladius, `_hot` = hurts). He can't be hurt (landing on his head
  bounces you off): every `ATTACKS_PER_EFFIGY` (5) attacks → OFFER → the effigy falls → WEAK (`WEAK_TIME` 5 s): a stomp
  or slam on it → `_take_hit` (6 HP; phase changes at 4 and 2 = SHIFT). Attacks per phase in `ATTACKS`, 5 shuffled per
  round by `_make_queue` (no repeats, one Watcher Snap at most, never Pentacle then Gravity Well), a MOVE before each.
  Spells (flame lane, lunar blast, pentacle, gravity well, sheath, debris, portals) are dictionaries in `_spells`,
  updated in `_update_spells` and drawn by the `_fx` child (`top_level`, world coordinates). Black holes pull with
  `player.drift` (a sideways speed added for one frame's move). At 0 HP: FALL → HORIZON (a `CanvasLayer` dark room,
  `level.cutscene`, `player.frozen`) → HOLE (`HOLE_TIME` 10 s, elias agreed to 10 instead of 20): `respawn_point` moves
  into the arena, and `reset()` after that only restarts the hole. Thomas's train doesn't reach him (he's 7 tiles up);
  pets' chips crack the effigy like other bosses' hearts. Level 80 has warp gates (portals `a`, `b`) before his arena,
  not a Reaper chase (elias: the chase is level 20's, keep it there only).

### Levels 81–90 (theme `glitch`: the Edit God's half-built world, past William the normal way)
- Theme `glitch`: dark blue editor tiles with a glowing grid line and cyan tops (`"style": "grid"`,
  `TileChunk._draw_grid_block`, rects only), pink static `~`, no moon, scenery `glitch` (a faint grid and floating
  palette panels far off; giant cursor arrows, half-drawn blocks and loose pixels near). 2-row ceiling, floor at
  row 18. The levels remix old worlds' things (flame jets, ice, witches, trolls, vanishing blocks, keys, spiders,
  levers, watchers) with glitch blocks. Levels were laid out with a small python generator (40-wide blocks).
- `,` glitch block (`glitch_blocks.gd`, one node for all of them, like `switch_blocks.gd`, `level.glitch_blocks`):
  every glitch block blinks on one shared rhythm, `CYCLE` 4 s: solid for `ON_TIME` 2.4 s (flickering for the last
  `WARN` 0.7 s), then gone (a dotted outline). One collision shape per run; one that comes back with the skull
  inside waits until it's out. `level.is_solid_at` follows `on`. Bridges are flush with the floor over a 1-row
  static pit (`.` at row 18, `~` at row 19). `check_level.py`/`s_times.py` count them as solid (wait for them).
- `` ` `` the Edit God (`edit_god.gd`, `draw_edit_god`, `draw_cursor_crown`). elias's idea: he changes into any boss
  and uses their powers, 6 stages "normal, angry and insane" (Claude's reading: one stage per hit, 1-2 NORMAL,
  3-4 ANGRY, 5-6 INSANE; `STAGES`). `position` = the bottom of his robe on the floor; `_lift` floats him, `_hop`
  for hops/leaps. He copies a boss (`FORMS`: name, two moves, lift, body box) by drawing it with that boss's own
  `static func draw_*` on a child node (`_body`, so their own transforms work; `BoneKing.draw_bone_king` was split
  out of bone_king.gd for this) under a little cursor crown (`_over`), and its moves reuse the bosses' projectile
  scripts (boss_bone, soul_bolt/soul_rain, clown_prop pies, sickle, boss_shockwave, unicorn_star, zombie_head,
  goliath_web, hyper_beam (needs `eye_point()`), shadow_orb, reaper_skull, grave_hand; William's pull is
  `player.drift`). A round (`_make_round`): 2 copies × 2 moves (normal), 3 × 2 (angry), 5-6 single moves from
  different copies (insane), then his own DELETE (a selection box over the floor round the skull, 6×4 tiles, two
  when insane: grows, flashes, hurts for 0.3 s) → CRASH (`CRASH_TIME` 2.8/2.4/2.0 s, ERROR on his screen): the only
  stompable state. MORPH (glitchy swap, `MORPH_TIME`) between looks, MOVE = cut and paste (fade out, pop up across
  the arena). Landing on him any other time bounces you off; charges/zooms (`_hot`) just hurt. Each hit → HURT →
  SHIFT (a banner: stage n, ANGRY at 4 HP, INSANE at 2). Arena like level 90's: 32 wide, ceiling 16 up. A test
  fight hitting him at every crash took ~130 s (`BOSS_TIME` 130).
### Levels 91–100 (theme `stage`: Charlotte the Music Goddess's concert hall)
- Theme `stage`: dark purple, neon, `"style": "stage"` (`TileChunk._draw_stage_block`: speaker boxes with pixel
  speaker cones or grilles, a neon strip on every top in `STAGE_NEON` order; rects only), electric cyan `~`, no moon,
  scenery `stage` (a crowd with glowsticks and light beams far off; a truss with lights and speaker stacks near).
  2-row ceiling, floor at row 18. Built with a python section builder (sections: pools, flames, beat bridges...).
- Level files past 99 are `level_100.txt` etc.: `LevelData.list_level_files` and `gen_levels.py` sort by number.
- **Beat blocks**: a `beat:` header line (seconds, `LevelData` → `data["beat"]` → `switch_blocks.beat`) makes the
  red/blue blocks swap by themselves; the last `BEAT_WARN` (0.6 s) blinks and ticks 3 times; `restore()` restarts
  the beat (red solid) on respawn. No levers in beat levels. `check_level.py`/`s_times.py` read `beat:`
  (`header_beat`) and let the skull wait on any standing spot for the swap (s_times adds half a beat).
- `\` Charlotte the Music Goddess (`charlotte.gd`; art in `charlotte_art.gd`: `draw_charlotte(ci, c, t, pose)`,
  props `draw_mic`, `draw_cd`, `draw_glowstick`, `draw_subwoofer`, `draw_disco_ball`, `draw_fader`; shots in
  `char_shot.gd`: "mic", "laser", "cd", "glow", "wave", "sub"). Her look and attacks are elias's. Feet at `position`,
  ~112 px tall. 6 HP, `FRENZY_AT` 3 (RAGE: "ALL RIGHT! A real challenge! IT'S GAME ON!"). Can't be hurt while singing:
  every `ATTACKS_PER_REST` (5) attacks → VOICELESS (`VOICELESS_TIME` 4 s, "..." bubble): the only stompable state.
  Phase 1 rounds: MIC_DROP, SCREECH, CD_SPIN, GLOW_THROW shuffled + one more. Frenzy rounds: LIGHTSHOW (disco ball,
  volleys of 4 beams, `BEAM_WARN` thin lines then `BEAM_FIRE`), SUBWOOFER (wave fans, then the thrown sub with
  shockwaves), RAP (faders in alternating 2-tile stripes, `FADER_WARN` 2 s flashing, elias's number), BEAT_DROP
  (`DARK_TIME` 5 s of dark with a yellow spotlight on the skull, then she zooms in with a flaming mic where the skull
  was `SPOT_LAG` 1 s before), ENCORE (dims, dashes wall to wall at `DASH_SPEED`, confetti every `CONFETTI_GAP` that
  fires a laser up after `CONFETTI_FUSE`). The dark is her own `darkness.gd` node (`_set_dark`). Arena effects
  (beams, faders, confetti, spotlights) are drawn by the `_fx` child in world coordinates. MOVE struts away from a
  skull within 6 tiles before an attack. A test fight with a stomp at every chance takes ~150 s (`BOSS_TIME`).
  Level 100's arena: 32 wide, ceiling 12 up, entered through a gap in the left wall 5 tiles over the floor.

### Levels 101–110 (theme `lunar`: the moon, after Charlotte's concert hall)
- Story (elias): the skull dug so far underground that it came out the other side of the earth and fell onto the
  moon (level 101 starts high up, so it falls in). **No Reaper on the moon** (elias: "just no reaper"): no Reaper
  names, banners or scenery there.
- Theme `lunar`: grey moon rock (`"style": "moon"`, `TileChunk._draw_moon_block`: craters, dusty tops, rects and one
  small polygon), green moon acid `~`, `"moon": false` but `"planet": true` (`sky.gd` draws a big ringed planet),
  scenery `moon` (mountains and an old rocket far off; crater rims, antennas and a skull flag near). Open sky
  (no ceiling), floor at the map's bottom two rows; maps are 24 tall (104: 30, 110: 26). Levels remix ice, `?`,
  keys/doors, levers, cogs, spiders, `J`, `W`, `!`, `F`, witches.
- **Low gravity**: a `gravity:` header line (`LevelData` → `data["gravity"]` → `player.gravity_scale`, clamped 0.3-1.5)
  scales the skull's gravity, and its top falling speed by the square root (`player._fall`). Enemies keep theirs.
  0.7 (101-103), 0.6 (104-108), 0.55 (109), 0.5 (110). At 0.6 a jump is ~6.7 tiles high and ~9 across, a double
  ~12 high, a jump pad ~15. `check_level.py`/`s_times.py` read it (`set_gravity`) and add later double jumps and
  dashes to their programs (`programs(key_mode, floaty)`). The level editor doesn't write `gravity:`.
  The moon levels were laid out with a small python canvas generator (not kept).
- **Griselda guides** (elias's idea; the one exception to "no signs after 38"): a `guide: griselda` header line makes
  `level.gd` add `griselda_guide.gd` (`level.guide`) instead of hint signs: every `1`-`9` cell becomes a talk point
  and she says that `signN:` text in a speech bubble when the skull's x gets within `REACH` (1.5 tiles), while she
  follows the skull on her broom (`FOLLOW`, higher `BOSS_FOLLOW` in a boss fight). `guide_intro:` (lines split by `|`)
  is a scene once the skull first lands: the skull is frozen, `level.cutscene` stops the clock, JUMP skips a line;
  the level's `banner:` waits until it's over. Not in IRON HEART; no intro in races. Every moon level has it.
- `☾` Lunox the Moon Golem (`lunox.gd`, `draw_lunox`, `draw_fist`, `draw_meteor`; Claude's design, elias asked for a
  boss on 110). A unicode map character because no free ASCII one was left (every tool reads levels as UTF-8).
  `position` = his feet on the floor; arena found from the walls on his row (`_left`/`_right`) and the roof (`_top_y`).
  6 HP, `ANGRY_AT` 3 (orange eyes, `_m()` speeds up). Rounds of METEORS (floor marks, then rocks fall), FIST (follows the
  skull, slams, `BossShockwave`s), LEAP (lands near the skull, shockwaves) and ORBIT (a ring of rocks with a gap spreads
  out and back) shuffled, plus BLACK when angry (`player.drift` pull + spat rocks), then RECHARGE (`RECHARGE_TIME`
  3.2 s): the only stompable state; any other time his top bounces you off and touching him hurts. A bot fight with a
  stomp at every recharge took ~137 s (`BOSS_TIME` 130). Level 110's arena: 34 wide, roof 13 up, entered through a
  gap in the left wall from a ledge with a checkpoint.

### Levels 111–120 (theme `space`: the asteroid field, after the moon)
- Story: after Lunox the skull flies the old moon rocket (the one in the moon scenery) towards home, runs out of fuel
  in an asteroid field and hops from rock to rock; Captain Zorb guards the rocket fuel on 120. No Griselda guide here
  (her exception is the moon), so new things are taught by `banner:` lines. Normal gravity (no `gravity:` line).
- Theme `space`: brown asteroid rock (`"style": "asteroid"`, `TileChunk._draw_asteroid_block`, rects + one small
  polygon), cyan crystal tops, orange `~` (unused so far), `"nebula": true` (`sky.gd`: nebula clouds, a sun, the earth
  and the moon), scenery `space` (`Scenery._space`: no ground line, floating rocks far off; a satellite and the empty
  rocket near). No floor or ceiling: open void, pits fall out of the bottom of the map. Maps are 24 tall, ground top at
  row 22. Laid out with a small python builder (copy in the project files folder, `levels-111-120/gen.py`).
- `✦` star shard (`star_shard.gd`, `draw_star`; unicode because no ASCII char is free): touched in the air while the
  double jump or dash is used up → `player.recharge()` gives both back (false = nothing to give, the star stays), it
  fades and regrows after `REGROW` (2 s). Pattern: stars every 5 tiles at the same height, the first ~7 tiles out from
  the edge and 6 rows over the ground top (jump, double jump, then jump at each star). One star crosses a ~16 gap.
  `check_level.py` models them (`STAR_R`, `STAR_REGROW`, the "star" programs that jump/dash again after a refill) and
  treats rows under the map as air (pits), so its old "solid under the map" gaps are gone. `-c` turns cannons on.
- `☠` Captain Zorb the Space Pirate (`captain_zorb.gd`, `draw_zorb`, `draw_cannonball`, `draw_mine`, `draw_anchor`;
  Claude's design). The node's `position` follows the saucer's middle (`_pos`; `_floor_y` is the floor), so pets and
  Thomas's train aim at the saucer. Arena from the walls on his row; level 120's is 30 wide (one screen) with the roof
  13 up, entered through a gap in the left wall from a ledge with a checkpoint. 6 HP, `ANGRY_AT` 3. Rounds of CANNON
  (lobs aimed at the skull, `BOOM_R` bursts), BEAM (warning line, then a zap beam as the saucer follows the skull), MINES,
  ANCHOR (flies across with the anchor swinging low) shuffled, + BROADSIDE when angry (low/high laser bolts), then
  OVERHEAT (drifts half way to the skull and lands, dome open, `OVERHEAT_TIME` 3.2 s): the only stompable state; any
  other time his dome bounces you off and touching the saucer hurts. A bot fight with a stomp at every chance took
  ~126 s (`BOSS_TIME` 120).

### Worlds (title screen → WORLDS: CLASSIC or SHADOW REALM) and the Shadow Realm (theme `shadow`)
- elias: the Shadow Realm is NOT levels 81+: it's its own world, picked with the WORLDS button on the home
  screen, with its own level numbers (1, 2, 3...) and level menu. Files: classic levels in `levels/level_XX.txt`,
  Shadow Realm levels in `levels/shadow/level_XX.txt` (from `level_01`). `Game.WORLDS` (name, `dir`, colour, text).
- Inside the game it's still one list: `level_paths` = every classic level, then every Shadow Realm level, so
  `best_times`, `unlocked` and ranks are keyed by that global index. `world_of(i)`, `world_first(w)`,
  `world_end(w)`, `world_unlocked(w)` (= `unlocked > world_first(w)`), `world_label(w)`, `level_number(i)` (1-based
  inside its world), `level_tag(i)` ("12" or "S3", used by the multiplayer lobby). `Game.world` is the picked world
  (saved in `[settings]` "world"; `set_world`); the level menu, PLAY/CONTINUE and `next_level` stay inside it
  (`is_last_level` = last of its world). **Adding levels to a world moves every later world's indices**: the save keeps
  `world_sizes` (older saves: `classic_count`), and `Game._load_opened` moves `best_times`/`best_gems` keys and the
  `flawless`/`all_gems` stat lists to where each level is now, so nothing else is needed. `Game.WORLDS` is
  `BASE_WORLDS` plus any worlds packed in `scripts/level_pack.gd` (packed levels are read through
  `LevelData.read_text`; use it instead of `FileAccess` for level files). A world with `"hidden"` stays off the
  WORLDS screen, the IRON HEART picker and codes until `Game.find_world(w)`.
- Progress is per world: `Game.opened[w]` = how many of world w's levels you can play (0 = locked; saved as
  `opened`, older saves' single `unlocked` count is moved over). Use `Game.is_unlocked(i)`, `world_unlocked(w)`,
  `open_count(w)`, `has_progress()`, never a global count. A world opens when its `"gate"` (in `Game.WORLDS`: the
  CLASSIC level number, 80 for the Shadow Realm) is beaten; CLASSIC goes on after the gate the normal way. On load,
  every beaten level opens the next one (so new levels after your last one open) and a used code opens everything.
- Beating the boss of a world's gate level (`level._ends_world()` = `Game.world_gated_by()`, level 80; classic/builder mode only) plays
  `world_choice.gd` instead of opening the way out: the skull looks at the exit ("the normal way") and
  a `shadow_portal.gd` mirrored across the boss's cell (`level.boss_home`), fade to black, "You are
  faced with a choice...", then `level._finish_world()` calls `complete_level` and goes to the title
  with `Game.world_news` set, which shows NEW WORLD UNLOCKED! SHADOW REALM (GO IN / LATER) once.
  Saves that beat level 80 before worlds existed have to beat William again to see it.
- Theme `shadow`: purple/black, `"style": "void"` tiles, scenery `shadow`, and `"dark": true`, which makes
  `level.gd` add `scripts/darkness.gd`: a CanvasLayer (layer 5, under the touch buttons and HUD) with a
  shader drawing black with holes of light (up to 32, `MAX_LIGHTS`): round the skull (`SKULL_LIGHT`, clear
  to ~2 tiles) and round anything in `level.objects` with `light()` → `Vector3(world x, world y, radius)`
  (gems, checkpoints, exit, warp portals, keys, lamps, flame jets, watchers, horse riders, shadow orbs,
  shades, the Phantom Rider and his shots). New glowing things: give them a `light()`. `darkness.lift`
  (0-1) thins the dark (the Phantom Rider sets `LIFT` 0.5 for his fight). Levels mark every pit with gems
  and put lamps before spikes and big jumps: no blind leaps.
- `)` shadow lamp (`shadow_lamp.gd`, `draw_lamp`, group `shadow_lamp`): touched → lit for the rest of the
  level (light `LIGHT_LIT`), `shines_on(pos)` within `REACH` (6 tiles).
- `'` shade (`shade.gd`, `draw_shade`, `level.shades`): wakes at `WAKE` 7 tiles, glides at `SPEED` 85 through
  walls, gives up past 13, pushed out of lit lamps' light, stomp/slam → `defeat()` + bounce, `reset()` on
  respawn. In `Abilities.MOBS`.
- `(` the Phantom Rider (`phantom_rider.gd`; art in `phantom_art.gd`: `draw_horse`, `draw_rider`,
  `draw_held_saber`; shots in `phantom_shot.gd`: "wave", "saber", "steed"). elias's idea: a red rider who
  clutches a glowing green lightsaber, about William's difficulty. A Node2D, `position` = the horse's hooves.
  6 HP, `FURY_AT` 3. Rounds of WAVE / THROW / VANISH (+ STEEDS when furious) shuffled, then WINDUP → CHARGE
  (2 passes furious) → CRASH → DISMOUNTED (the only stompable state, `_rider` is where he sits) → REMOUNT.
  TROT moves him away from a skull within 5 tiles first. Landing on him while he rides bounces you off.
  A test fight with a stomp at every chance takes ~114 s (`BOSS_TIME` 100 in `s_times.py`).
- Shadow Realm levels 6-10 (still theme `shadow`): the Skeleton Commander's army. In a `"dark"` theme every map
  `S` skeleton and `D` guard gets a weird colour (`level._weird_colour`, from `SkeletonCommander.WEIRD`): their `glow`
  tints them (`modulate`) and gives them a small `light()`. Level 9 is the army marching (riders, guards, shades).
- `_` the Skeleton Commander (`skeleton_commander.gd`, `draw_commander`; elias's idea: summons lots of skeletons and
  guards in all the weird colours, plus other cool attacks of my design). A Node2D, `position` = his feet. Arena ~30 wide,
  ceiling 10+ up (`_top_y` is found for the arrows). 6 HP, `FURY_AT` 3. Rounds of RALLY (horn: skeletons with `chase`
  `rise_up`, max `MAX_SKELETONS`), GUARDS (2 guards `rise()` beside the skull, max `MAX_GUARDS`), VOLLEY (red floor marks,
  then `ShadowOrb` look `arrow`s fall from the ceiling; furious: 2 volleys) and SPIKES (a line of bone spikes running
  along the floor, drawn and checked by the boss itself; furious: 2 lines), shuffled, then WINDUP → CHARGE (furious: 3
  passes, so he crashes on the side he charged at first) → DAZED (the only stompable state). Landing on him otherwise
  bounces you off. Every soldier is a `boss_projectile`, cleared on a hit. A bot fight with a stomp at every chance took
  ~94 s (`BOSS_TIME` 90).

### Shadow Realm levels 11-15 (theme `deadwood`): the dead woods and the Whispering Willow
- Theme `deadwood`: black-brown rough rock (`"style": "stone"`), rust-orange tops, red sap `~`, `"dark": true`, scenery
  `deadwood` (bare willows far off, some with a faint orange face; hanging dead branches and falling red leaves near).
  Normal shadow-level layout (2-row ceiling, floor at row 18, pits fall out of the map). Levels 11-14 reuse old things
  (crumbling logs `X` over sap, snakes, zombies, witches, thorns, jump pads, a soul vent, watchers, shades, lamps); they
  were laid out with a small python block generator (kept only in /tmp).
- `$` the Whispering Willow (`whispering_willow.gd`, `draw_willow`, `draw_scare_face`; shots in `willow_shot.gd`: "sap",
  "spin", "leaf", "ivy", "spore"). elias's design: a big bare tree with maniacal orange eyes and smile, red with a
  red/yellow face when FERTILIZED (at `FERTILIZE_AT` 3 HP, the RAGE state), 6 HP, every `ATTACKS_PER_SYPHON` (5) attacks
  SYPHON (souls fly into her mouth, she bends down: `_sag`): the only stompable state; any other time her top bounces you
  off and her bark hurts. `position` = the bottom of her trunk on the floor; `_top()` is the stomp height (`TRUNK_H` 128,
  `SAG_H` 92). Phase 1 rounds = `PHASE_1` shuffled (UPROOT, LEAF_PIT, TREE_JUMP, SAP, LEAF_SPIN), fertilized = `PHASE_2`
  (VINE, TERROR, IVY, FERTILIZE, SPORES); SHUFFLE (she walks on her roots) moves her away from a close skull first.
  Roots, leaf pits, sap puddles (per floor column, `SAP_TIME` 4 s: `player.stick(STICK_TIME 3)` + `player.slow(0.5)`) and
  the scream's floor wave are drawn and checked by the boss itself, and lit through `lights()`. VINE: coil, strike at
  where the skull was, `player.held` while it reels the skull to her mouth (`_reel`, 4.5-8 s); `_read_escape` reads
  `KEYS` (LEFT, RIGHT, DOWN, JUMP, DASH) in the order shown on her `Overlay` (a CanvasLayer at layer 12, over the HUD);
  a wrong press = a new sequence. TERROR: pushes a skull within 7 tiles back; the wave hitting it = jumpscare
  (`SCARE_TIME`) + `player.hex(HEX_TIME 8 s)`. FERTILIZE adds a `stacks` buff (max 3): `_m()` ×1.15 each, syphon
  `SYPHON_CUT` shorter. A bot fight with a stomp at every syphon took ~105 s (`BOSS_TIME` 110).
- `player.gd`: `slowed`/`slow_mul` (`slow()`), `stuck` (`stick()`: no running, jumping or dashing), `hexed` (`hex()`:
  `_update_abilities` ends every active ability and skips keys and Jhon's rifle, `_max_air_jumps` ignores skin perks;
  `pet.gd` and `pet_ally.gd` stop attacking). Skull's `no_slow` ignores sap and ivy unless hexed.
- `darkness.gd` also takes `lights()` (an Array of `Vector3`) from an object, for things that shine in several places.

### Shadow Realm levels 16-20 (theme `blackice`): the black ice and Frostfang the Ice Dragon
- Theme `blackice`: blue-black rough rock (`"style": "stone"`), pale ice-blue tops, freezing water `~`, `"dark": true`,
  scenery `blackice` (ice peaks under faint aurora bands far off; icicles and snowflakes near). Normal shadow-level
  layout (2-row ceiling, floor at row 18, pits fall out of the map). No new map characters besides the boss: thin ice is
  `X`, icicles are `!`; levels use ice `I`, trolls, bats, witches, keys/doors, `?`, shades, watchers, lamps. Laid out with a
  small python canvas generator (kept only in /tmp). Routes never need a witch bounce (stepping stones under them).
- `❄` Frostfang the Ice Dragon (`frostfang.gd`, `draw_frostfang`, `draw_icicle`, `draw_shard`; Claude's design, a unicode
  map character like `☾`). A Node2D, `position` = his feet; arena from the walls on his row and the roof (`_top_y`).
  6 HP, `ANGRY_AT` 3 (purple eyes, `_m()` faster). WAIT (asleep, curled, Z's) → INTRO (lifts the dark to `LIFT`) → rounds of
  BREATH (fans of 5 ice shards at the skull), ICICLES (floor marks, then icicles fall from the roof), TAIL (turns his tail to
  the skull, slams: `BossShockwave`s), DIVE (flies up under the roof, follows the skull, dives: shockwaves) shuffled, plus
  BLIZZARD when angry (`player.drift` wind + low/high snowballs), then FROZEN (`FROZEN_TIME` 3.2 s, an ice block
  `ICE_BACK`/`ICE_FRONT` wide, `ICE_TOP` tall): the only stompable state; its sides push the skull out harmlessly. Any other
  time his back bounces you off and touching him (or his head) hurts. `light()`/`lights()` for the dark. A bot fight with a
  stomp at every freeze took ~108 s (`BOSS_TIME` 110). Level 20's arena: 34 wide, roof 12 up, entered through a gap in the
  left wall from a ledge with a checkpoint.

### THE HORDE game mode (title screen → GAMEMODE → CLASSIC or THE HORDE)
- `Game.mode` is `"classic"` or `"horde"`; `Game.start_horde()` loads the level scene, which then
  builds `levels/horde.txt` (`Game.HORDE_ARENA`, not a `level_XX` file, so it's on no level list)
  and adds `scripts/horde.gd` instead of the level banner. `Game.restart_level()` follows the mode.
- `@` in the arena = a spawn spot (`+` is a key) (the cell above ground or a `-` ledge, `level.horde_spawns`).
  Waves: `4 + 3·(wave−1)` enemies, at most `min(3 + wave, 12)` at once, never spawning within 5
  tiles of the skull. Clearing a wave gives a life back (3 max). Out of lives: `player.stay_dead`
  stops the respawn and the HUD shows `show_horde_over`. Respawning poofs enemies within 4 tiles
  (they spawn again later).
- Kills (the enemy's `defeated` signal: stomp, slam or dragon fire) are counted, but gems come
  per wave: clearing wave n puts `Game.horde_wave_gems(n)` = 5 + 10·n in `Game.gem_bag` (15 for
  wave 1, 305 for wave 30: the owner's choice) and saves. `Game.horde_best` is the most kills.
- Horde enemies need `defeated`, `rise_up(dir)`, `poof()`, `chase`, `speed`, `is_solid`
  (see `skeleton.gd`, `zombie.gd`; `player` and `level` are set too if they have them): they climb out of the ground (`RISE_TIME`, can't hurt or be hurt), walk at
  the skull (dropping off ledges), and hop up at it when it's above them (just high enough, at
  most ~7 tiles), so a skull can't hide on a ledge. Add new kinds to `KINDS` in `horde.gd`
  (`from_wave`, `weight`, `feet`, speeds). Gremlins (from wave 3) don't hop: they burrow at a skull up to
  14 tiles away. Zombies join from wave 2; with `chase` set a stomped
  zombie is `defeated` and freed after SINK instead of coming back, and throws a bit less often.
  A head that zombifies a horde skeleton: `level.zombify` calls `horde.adopt(zombie, skeleton)`,
  so the new zombie is part of the wave (the skeleton gives no gems).
- The HUD (`hud.horde`) shows wave, gems earned, hearts (lives) and kills instead.

### IRON HEART (title screen → GAMEMODE → IRON HEART): the boss rush
- elias's idea: a speedrun of the bosses, one life (die = start the rush again), and a picker for which
  worlds' bosses are in it. The picker (`title_screen.gd` `_build_iron`/`_fill_iron`) lists
  `Game.rush_worlds()`: each world's boss levels (`level_headers[i]["boss"]`) the player has got to
  (`i < unlocked`); a world with none can't be picked. Boss names come from `IronHeart.BOSSES` (by map
  character): **a new boss goes there too**.
- `Game.start_rush(levels, key)` → `Game.mode == "rush"`, `rush_levels`/`rush_stage`/`rush_time`;
  `rush_key` = the picked worlds ("0", "0,1"), `iron_best[key]` = best time (saved in `[progress]`).
  `restart_level()` always starts from the first boss.
- `level.gd` in a rush: the map loses `IronHeart.SKIP` (`Y Z r q &`: chases, the Reaper's fight,
  Alexandra's cages, story people), the skull starts `START_IN` tiles in from the arena's left wall on the
  boss's row (`IronHeart.arena_start`), the clock starts at `Game.rush_time`, and `scripts/iron_heart.gd`
  is added: `player.stay_dead` (one life; Sam's hearts don't count), `boss_down()` from
  `_on_boss_defeated` (no exit portal: banner, then `Game.rush_next()`), the HUD's `show_iron_over` /
  `show_iron_done`. A new boss must start fighting when the skull is dropped in its arena.
- Finishing: `Game.finish_rush` gives `IRON_GEMS_PER_BOSS` (25, my pick, not the owner's) per boss and the
  stats `iron_hearts` / `iron_bosses` (achievements `iron_1`, `iron_all`). Nothing else is saved or unlocked.

### SPEEDRUN (title screen → GAMEMODE → SPEEDRUN): timer, ghost replays, medals
- `Game.goto_speedrun_select()` opens the level menu with `Game.speedrun_menu` set (heading SPEEDRUN, each button
  shows the speedrun best and a medal, `Hud.draw_medal`); a level starts with `Game.start_speedrun(i)` →
  `Game.mode == "speedrun"`, which plays like classic (normal gems, ranks, `best_times`, unlocks) except
  `level._ends_world()` (no world-choice cutscene) and restart/next/leave stay in speedrun.
- `level.gd` adds `scripts/speedrun.gd` (`level.speedrun`): a big timer with hundredths (`Game.format_split`) at the
  bottom centre (the HUD's own clock is hidden, `hud.speedrun`), a ghost recorded against `level.time` (`RATE` 30
  frames/s: t, x, y, facing; 0 = dead) and drawn see-through with the skin worn then (`GhostSkull`), splits at each
  checkpoint (`level._on_checkpoint` → `speedrun.checkpoint`, keyed by its position), `finish(time)` from
  `_on_exit_reached` → `Game.finish_speedrun` + `hud.speedrun_result` (the level-complete screen's medal row).
- `Game.MEDALS` (bronze 1.5×, silver 1.25×, gold 1.0×, skull 0.9× the level's S time; gems 5/10/15/25, my picks, once
  each), `medal_for`, `medal_of`, `medal_count`. Speedrun bests (`speed_best`, saved in `[progress]`) and ghosts
  (`user://ghosts/*.ghost`, compressed `store_var`) are keyed by `Game.level_key(i)` (the level's file), not its index.
  Achievements `medal_1`, `medal_gold`, `medal_skull` (row 19).

### DAILY CHALLENGE (title screen, top left under BATTLE PASS)
- `Daily` autoload (`scripts/daily.gd`), screen `scenes/daily.tscn` (`scripts/ui/daily_menu.gd`). One new level a day,
  the same for everyone on that calendar date (the player's own clock, so it changes at their midnight).
- The level: `Daily.make_level(date)` glues pieces from `levels/daily/chunks.txt` (start, `PIECES` 4 easy, rest/checkpoint,
  4 medium, rest, 3 hard, exit) picked and shuffled by `Dice` (our own xorshift seeded by the date's SHA-256, so every
  device makes the same level), plus a theme (`THEMES`, no dark `shadow`), enemies for the stand-ins (`1` walker, `2`
  flyer, `3` maybe a gem) and a name. Pieces start and end on the floor; `once` pieces (lever, warp) change the level.
  S time = the pieces' par times (on their `===` lines) + `BASE_TIME`, with s_times.py's slack.
  **After changing or adding a piece run `python3 tools/daily_check.py --write`** (checks each piece between the start
  and exit with check_level.py, cannons on, and writes its par from s_times.py). `Daily.dump_days(dir, n)` + `--days`
  checks whole days.
- `Game.mode == "daily"`: the level scene loads `Daily.LEVEL_PATH`; `hud.daily` (its own ranks via `Daily.rank_for`,
  LEADERBOARD instead of MAIN MENU); the exit calls `Daily.finished()`: the first finish of a day gives the soul gems +
  rank gems (`rewarded`), later ones only improve the time; `streak`, stat `dailies` (achievements `daily_1`, `daily_7`).
  No Master Builder there. Saved in its own file `user://skullrun_daily.cfg` (bests, rewarded, streak, last_done).
- The board rides on Chat's MQTT connection: one retained message per player per day on
  `Chat.TOPIC_ROOT + "daily/<date>/<friend code>"` ({v, name, t ms, skin}); every game subscribes to today's and
  yesterday's (YESTERDAY'S CHAMPION), re-sends its own on connect, and clears its messages older than `KEEP_DAYS`.
  Nothing can prove a time is real; times under `MIN_PART` of the S time are dropped, names go through
  `Net.clean_name` + `Ideas.check`. A new day (checked every 5 s) calls `Chat.restart()` to subscribe again.

### MULTIPLAYER (title screen → GAMEMODE → MULTIPLAYER): RACE or CO-OP
- `scenes/multiplayer.tscn` (`multiplayer_menu.gd`): username (`Game.username`, saved in `[settings]`;
  `Net.clean_name`, RANDOM NAME for phones), HOST A GAME / JOIN A GAME (6-digit PIN, a number pad for
  phones), the lobby (players; the host taps levels in race order from their unlocked ones; START RACE).
- `Net` autoload (`scripts/net.gd`) + `scripts/mqtt_peer.gd` (a GDScript `MultiplayerPeerExtension`):
  everything goes through a free public MQTT server over WSS (`MqttPeer.BROKERS`: EMQX, then HiveMQ; a
  joiner tries each until the host answers), so it works on any network with no NAT trouble and no
  account. (The first version used WebRTC + PeerJS and failed to connect for real players.) Topics
  `TOPIC_ROOT/<pin>/h` (to the host), `c/<id>` (to one player), `all`; messages carry kind/from/except.
  HELLO → WELCOME or REFUSE (`accept_check`: race started, full), PINGs every 2 s, 12 s silent = gone,
  BYE on leave. Host = peer 1 with server relay. All RPCs live on `Net`. `players` (by peer id) is the
  host's truth, sent with `_lobby`. A tiny MQTT 3.1.1 client (QoS 0) is at the bottom of `mqtt_peer.gd`.
- Race: `Game.mode == "race"`, `Net.levels`/`Net.stage`; `level.gd` adds `scripts/race.gd`: sends the
  skull 10×/s (`_skull`), draws other skulls in the same stage (`Skins.draw_skin` + name),
  stomps (`is_falling_onto` over another skull → `bounce()`, `Net.stomp` → the victim `die()`s unless
  safe/warping and reports the kill), scoreboard, kill feed, the winner panel (host: BACK TO LOBBY).
  The exit portal calls `Net.stage_done()` (next level, or `_finished` → host → `_over`). No gems or
  unlocks from races. Each player runs their own enemies.
- CO-OP (`Net.kind` "race" or "coop", the host picks it in the lobby (`set_kind`), sent with `_lobby`/`_start`;
  `Game.mode` stays `"race"`, `hud.coop` is set): `race.gd` turns stomps into a boost (`player.launch(BOOST)`),
  sets `player.wait_rescue` (a dead skull doesn't respawn by itself) and makes it a bubble (flag 8 in `_skull`)
  after `BUBBLE_WAIT`: the bubble moves `player.global_position` itself (the skull's collision layer is 0
  meanwhile, so no gems/portals/keys), a friend within `RESCUE_REACH` sends `Net.rescue` → `player.revive_at`
  (their position; no `respawned`, so nothing resets). `BUBBLE_TIME` (15 s) or every friend dead → `respawn()`.
  The exit calls `Net.coop_arrived()` (players' `"exit"` = stage; the skull isn't frozen); the host's
  `_check_team` sends `_next_stage` or `_over(0)` (winner 0 = team clear). `level._on_boss_defeated` sends
  `Net.coop_boss_beaten()`; the others' `level.team_beat_boss()` hides and stops the boss (not freed: level 40's
  Reaper asks it for `drop_point()`) and opens the exit, once `level.cutscene` and `player.frozen` are off.
  Pause → GO TO A FRIEND (`hud.friend_requested`) `warp_to`s the friend furthest right who's still on the way.
- Testing: run a local MQTT broker over WebSocket (`npm i aedes ws`; aedes + `ws`'s
  `createWebSocketStream` on `/mqtt`), set `Net.brokers = ["ws://127.0.0.1:8083/mqtt"]`, and run two
  Godot instances (headless works), or a web export in two Playwright pages.
- Text boxes on phones/iPads: the web export shows no keyboard, so `UI.phone_typing(edit, question)`
  makes a tap open the browser's `window.prompt` (LineEdit gets text_changed + text_submitted). Use it
  on every new LineEdit/TextEdit.

### FRIENDS chat (title screen, top right under CREDITS)
- `Chat` autoload (`scripts/chat.gd`), screen `scenes/friends.tscn` (`scripts/ui/friends_menu.gd`), banner
  `scripts/ui/chat_banner.gd` (a CanvasLayer at layer 120 that slides down like a phone's text banner; a tap
  outside levels opens that chat via `Chat.open_with` + `Game.goto_friends()`). Saved in its own file,
  `user://skullrun_chat.cfg` (friend code, friends, requests, blocked, history, owner key), not the main save.
- Same public MQTT servers as MULTIPLAYER, both at once (`Chat.Client`, a tiny MQTT client with retained
  publishes and reconnects). Topic `skullrun/chat/v1/u/<to>/<from>` holds one retained JSON "envelope" per
  pair (state `req`/`ok`/`bye`, `at`, the last `KEEP_SENT` messages), so offline friends get messages later;
  `.../all` holds the latest owner message (retained, shown for `NEWS_DAYS`). Friends only: a stranger's
  envelope can only be a request (name only); MUTE (no banners), BLOCK (ignore everything, sends `bye`),
  declined requests stay hidden until a newer one (`declined` keeps its `at`).
- Owner: messages are RSA-signed (`scripts/owner_key.gd`: `PUBLIC_KEY`, and the private key AES-locked with
  the owner code, `CHECK` = its salted hash). Typing the owner code in CODE (`Chat.try_owner_code`) unlocks it
  on that device. The owner gets EVERYONE (`Chat.send_news`) and their DMs carry `sig` (shown gold "OWNER" only
  if it checks out). The owner code, like every code, is never written on GitHub. Friend codes are the only
  identity for normal players (no per-player keys), so knowing two codes would let someone fake a normal DM.
- Tests: `Chat.brokers = ["ws://127.0.0.1:8083/mqtt"]; Chat.restart()`, and give each Godot instance its own
  `XDG_DATA_HOME` so they have different saves/friend codes.

### IDEAS (title screen, top right under FRIENDS)
- elias's idea: players send ideas, the owner picks the best few. `Ideas` autoload (`scripts/ideas.gd`), screen
  `scenes/ideas.tscn` (`scripts/ui/ideas_menu.gd`), saved in `user://skullrun_ideas.cfg`. Rides on `Chat`'s MQTT
  connection (`Chat._start` adds `Ideas.topics()`, `_on_message` hands `ideas/...` to `Ideas.on_message`).
- A player's last `KEEP_SENT` ideas are one retained message on `ideas/in/<friend code>`, each idea RSA-locked with the
  owner's PUBLIC key (`box`, at most `BOX_BYTES`), so only the owner's device can read them (players never see others'
  ideas). Re-sent every time the game connects (public servers may forget retained messages), for `MAX_AGE` days.
- Kid-safe: `IDEA_LENGTH` 140, `Ideas.check()` (rude words, links, emails, phone numbers; the owner's game checks
  again), one idea per `SEND_GAP` (60 s).
- The owner (owner code in CODE; `try_owner_code` restarts Chat so it subscribes to `ideas/in/+`) gets NEW / HIDDEN /
  BLOCKED with PICK, HIDE, BLOCK. Picks (max `MAX_PICKED` 10) are a signed retained message on `ideas/picked`
  (`_picked_text` is what's signed); every player sees them, and the sender (`who` = salted hash of their code)
  gets a "YOUR IDEA WAS PICKED!" banner once. The title button shows the owner how many new ideas wait.
- REPLY (elias): the owner answers one idea; only its sender sees it. `Ideas.send_reply` keeps the last
  `KEEP_REPLIES` per player in `sent_replies` and publishes them (retained, each signed, `_reply_text`) on
  `ideas/reply/<friend code>`; the player's game verifies them, shows them in gold under that idea, banners
  "THE OWNER REPLIED TO YOUR IDEA!", and the title button shows `unread_replies`.

### CLANS (title screen, top right under IDEAS)
- elias picked it from a list ("players join a team, earn points together, and the top clan gets a badge"); the
  details are my design. `Clans` autoload (`scripts/clans.gd`), screen `scenes/clans.tscn` (`scripts/ui/clans_menu.gd`),
  saved in `user://skullrun_clan.cfg`. Rides on `Chat`'s MQTT connection (`Chat._start` adds `Clans.topics()`,
  `_on_message` hands `clans/...` to `Clans.on_message`, `_on_ready` → `Clans.on_ready` sends ours again).
- No server: every clan player keeps ONE retained message on `clans/m/<friend code>` (clan code, name word numbers
  `n`, colour `c`, icon `i`, maker `by`, week `wk`, `pts`, `prev`); every game listens to `clans/m/+` and adds them up
  (`board()`). Leaving sends `clan: ""`. Kid-safe: names are two picked words (`FIRST`, `SECOND`), never typed.
- Points = gems won playing: `Game.complete_level` (gems + rank gems), `add_horde_gems`, `finish_rush` call
  `Clans.add_points`. Weeks start Monday 00:00 UTC (`week_now()`). Joining/making a clan starts your points at 0.
  `MAX_WEEK_POINTS` (15,000) caps one player's week. The clan with the most points LAST week has the crown
  (`top_clan()`, `has_crown()`): drawn on `Clans.draw_badge` (also `Clans.Badge`, a Control; use it through
  `preload("res://scripts/clans.gd").Badge`), the title button, the MULTIPLAYER lobby and race names
  (`Net.player_clan`; the tag rides in the hello's custom dict as `"_clan"` so older hosts ignore it).
  First time you see your clan crowned in a week: banner + `Game.stats` `clan_crowns`. Achievements `clan_join`, `clan_crown`.
- Like chat, anyone can fake messages on a public server (an edited game could post a fake clan); the cap limits it.
- Testing: the local aedes broker (see MULTIPLAYER), `Chat.brokers = [...]; Chat.restart()`, a different
  `XDG_DATA_HOME` per instance; publish fake members with `Chat._publish(Chat.TOPIC_ROOT + "clans/m/<code>", ...)`.

### ADMIN (title screen, top right under CLANS, a narrow button; only on the owner's device)
- elias: "see everyone who is online and give them things". `Admin` autoload (`scripts/admin.gd`), screen
  `scenes/admin.tscn` (`scripts/ui/admin_menu.gd`), the owner's lists in `user://skullrun_admin.cfg`. Rides on `Chat`'s
  MQTT connection (`Chat._start` adds `Admin.topics()`, `_on_message` hands `admin/...` to `Admin.on_message`, `_on_ready`
  → `Admin.on_ready`).
- Who's online: while the screen is open it sends a signed `admin/ping` every `PING_GAP` (15 s); every game answers on
  `admin/here/<code>` (not retained, at most every `ANSWER_GAP`, also once on connect) with name, skin, `where_now()`,
  gems and clan RSA-locked with the owner's PUBLIC key (like IDEAS), so only the owner can read who's playing. Online =
  answered within `ONLINE_FOR` (40 s); RECENT keeps players seen in the last `SEEN_DAYS`.
- Gifts (`Admin.give(codes, kind, what, n)`): "gems", "skin", "pack" (free open), "petpack", "pet" (activated). Each is
  signed (`_gift_text`) and kept retained on `admin/gift/<code>` (last `KEEP_GIFTS`, re-sent on connect), so offline
  players get it later (within `MAX_AGE` 30 days). Given ids go in `Game.admin_gifts` (main save) so each is given once;
  a banner says what came. Targets: the picked player, EVERYONE ONLINE, MY CLAN (`Clans.my_board()` members); the
  two big ones ask "SURE?" once. Team skins and admin-only pets can't be given (`gift_blocker`: they stay with codes).
- TAKE BACK GEMS (`Admin.undo_gems(codes)`): an "undo" gift per gem gift not yet undone (`w` = its id): takes its gems
  back (never below 0) if it came, else marks the id as done so it never comes. CLAN POINTS (`give_clan_points`):
  elias wanted his clan first on the board, so the owner adds bonus points to a clan's week: signed, retained on
  `clans/bonus/<clan code>` (`Clans.bonus_text`, `bonus`, `bonus_points`), added in `Clans.board()` past the player cap.

### LEVEL SHARE (title screen → CREATE → SHARE / LEVEL SHARE)
- `Share` autoload (`scripts/level_share.gd`), screen `scenes/level_share.tscn` (`scripts/ui/level_share_menu.gd`),
  saved in `user://skullrun_share.cfg`; fetched levels in `user://shared_levels/<CODE>.txt`. Rides on `Chat`'s MQTT
  connection (`Chat._start` adds `Share.topics()`, `_on_message` hands `share/...` to `Share.on_message`, payloads up to
  `MAX_PAYLOAD`; `Chat.watch(topic)` subscribes on the fly, which is how a code is fetched: the retained level arrives).
- SHARE (My Levels row) → `share_level(path)`: `clean_level()` (known map chars, no `NOT_SHARED` story chars, size caps,
  `Ideas.check_words` on name/banner/signs, needs `P` and `E`), a 6-char code (`Chat.CODE_CHARS`) kept per path in `mine`
  (sharing again updates the same code), retained `share/lvl/<CODE>` (deflated + base64) and `share/info/<CODE>`; all of
  `mine` is re-sent on every connect. Playing: `Game.play_shared(path)` = `"custom"` mode with `Game.shared_play`
  (BACK goes to LEVEL SHARE, no Master Builder, no gems). LIKE (level-complete screen and the list) = retained
  `share/like/<CODE>/<friend code>`; makers watch their own codes' likes, the owner watches all.
- Kid-safe by design: no browsing other players' levels; only a code you were given or the TOP LEVEL.
- TOP LEVEL: the owner (owner code) sees ALL shared levels (most liked first), must PLAY one before PICK
  (`pick_top`): signed retained `share/top` with the last `KEEP_TOP` picks and the newest pick's level itself (checked by
  hash), so nobody can swap it. "OF THE WEEK" while under 7 days old; the owner gets a reminder after that. The maker's game
  (`who` = `Ideas.who_of(code)`) shows a banner and bumps stat `top_level` (achievement "Top Level!", 300 gems; `shared`
  → "Sharing Is Caring", 50: my picks, not the owner's).
- Limit: anyone can publish to a public MQTT topic, so a code's level could be overwritten by someone who knows the code
  (the TOP LEVEL can't: it's signed). Tests: same as IDEAS (local aedes broker, test owner key).

### The level editor (title screen → CREATE)
- `scenes/my_levels.tscn` (`my_levels.gd`): MY LEVELS, the player's levels (newest first), NEW LEVEL /
  PLAY / EDIT / DELETE. They're text files in `Game.MY_LEVELS_DIR` (`user://my_levels/level_NNN.txt`),
  the normal level format, written by `LevelData.to_text()`. `Game.new_my_level()` makes one (60×20,
  floor, `P` and `E`).
- `scenes/editor.tscn` (`editor.gd`): edits `Game.custom_path`. PLAY is centred at the top. The level is
  drawn with the game's `TileChunk`s plus a `CellLayer` per slice (spikes, fake walls, vanishing,
  invisible blocks...) and one `Icon` node per object; pictures come from `editor_icons.gd` (`TABS` is the
  palette: BLOCKS, DANGER, ENEMIES, STUFF, BOSSES), reusing the objects' `static func draw_*`.
  All pointer input goes through `_input` (presses over the top bar / palette are left to the buttons):
  BUILD paints the brush, a press on a placed object drags it (dropping it on the palette deletes it,
  a tap on a sign edits its words), ERASE, MOVE pans (right/middle drag, arrows/WASD, wheel zoom too).
  Every stroke is one undo step (a snapshot of the grid and settings) and saves the file. Rules kept by
  `_place()`: one `P` (can't be erased, only moved), one `E`, one boss (`K L A O u n j p ( _ `` ` `` \ $ ☾ ☠ ❄`), one `Y`/`Z`, two
  portals per letter, signs numbered 1-9. Building near the right end adds 20 columns; SETTINGS
  changes name, theme, abilities, height (20-40, rows added at the top) and the start banner.
- PLAY saves, keeps the camera in `Game.editor_view`, and calls `Game.play_custom()`: `Game.mode` is
  `"custom"`, the level scene loads `Game.custom_path`, `hud.custom` swaps MAIN MENU for BACK TO
  EDITOR (`Game.leave_level()`), and finishing never touches progress or the gem bag (no gem farming).

### Touch screens and phones
- `touch_controls.gd`: joystick + jump + dash + pause, pressing the normal input actions
  (`Input.action_press`). Shown only on touch screens; hidden when a key/gamepad is used.
  A touch goes to whichever of joystick/jump is nearer (so swapped layouts work).
  Pause menu → MOVE TOUCH BUTTONS lets players drag them; positions are saved in
  `Game.touch_layout` as offsets from each control's screen corner (`CORNERS`).
- Menus are tapped through Godot's touch → mouse emulation. HUD buttons that sit in the
  play area must be excluded from the joystick (`touch.is_blocked = hud.covers_point`).
- HUD buttons in levels must use `focus_mode = FOCUS_NONE`, or SPACE (jump) presses them.
- Phones held sideways are short, so `Game.phone_zoom()` zooms the level camera in
  (≈1.33× at 390 CSS px tall, 1.0 on iPads/computers). Menus are not scaled — the How to
  Play panel already nearly fills a 540 px tall screen.
- Upright screens (taller than wide) switch the window to the "keep" aspect, so they show
  the normal 960×540 view with bars instead of a huge tall slice (`Game._fit_to_screen`).
- Website-only: `website/play/fullscreen.js` (loaded via the Web export's `head_include`
  in `export_presets.cfg`) adds a full-screen button on touch devices, top-left under the
  level name (iPhones can't go full screen; it shows "Add to Home Screen" instead), and on
  phones held upright covers the game with "Turn your phone sideways". Web pages can't
  force the turn themselves.

## Website build
`website/build.sh [godot]` exports the game to `build/play/`, renames the `.pck` by content
hash (`cache_bust.py`, so browsers don't keep an old game), copies `website/`, and fills
in the level list (`gen_levels.py`). The workflow downloads Godot 4.3 + web templates.

## Testing (there is no test suite — run the game)
Godot isn't installed in the container. Download it into the scratchpad:
`https://github.com/godotengine/godot/releases/download/4.3-stable/Godot_v4.3-stable_linux.x86_64.zip`.
Copy the project to the scratchpad (so `.godot/` and test files stay out of the repo), run
`godot --headless --path . --import` once (font errors on the first import are normal), and
add a test autoload script (`Tester="*res://tester.gd"` in the copy's `project.godot`) that
starts levels and drives the player.
- Screenshots: `xvfb-run -a -s "-screen 0 1400x900x24" godot --path . --rendering-driver opengl3 --audio-driver Dummy`
  and `get_viewport().get_texture().get_image().save_png(...)`.
- Fast, deterministic bot runs: `godot --headless --fixed-fps 60 --path . --audio-driver Dummy`
  (no real-time waiting).
- Redirect output to a file; if the process is killed by `timeout`, piped output is lost.
- Fake input: `Input.action_press/_release`; hold a press for **two** physics frames or
  `is_action_just_pressed` never sees it. Touches: `Input.parse_input_event(InputEventScreenTouch…)`.
- `levels/README.md` jump limits are trustworthy for level design; a rough reachability
  check (P → E and gems, with warps, slams, shafts and moving platforms) catches broken gaps:
  `python3 tools/check_level.py levels/level_XX.txt -v` (about 10-40 s a level; it simulates the
  skull's physics, ignores enemies, and carries each key to a door without double jumps or dashes).

### GDScript / Godot 4.3 gotchas met so far
- `draw_circle()` has no width/outline argument in 4.3 (use `draw_arc` for rings).
- A self-intersecting polygon in `draw_colored_polygon` prints "triangulation failed" every frame.
- Calling a coroutine needs `await`; a lambda can't see a function's local `const`.
- `Camera2D.get_screen_center_position()` doesn't update until the camera's next update,
  even after `force_update_scroll()` — compute the target yourself when you need it now.

## Git
Develop on the session's `claude/...` branch and open PRs into `main`. If a PR from the
branch was already merged, restart the branch from `origin/main`. Force-pushes are blocked,
so bring `main` in with a normal merge instead of rebasing.
