# SKULLRUN

A spooky 2D platformer made with **Godot 4.3**. You play a runaway skull that
escapes a haunted crypt. You run, jump, double jump, dash, wall jump and ground slam through 120 classic levels and the dark Shadow Realm,
collect soul gems, face eight bosses, fall upward through the Abyss, and find hidden keys in the
Reaper's zombie-filled dungeons.
Spend your gems in the skin shop, or save up 500,000 of them to make your own skull.
Or press **GAMEMODE** and try **THE HORDE**: skeletons and zombies keep coming, and every wave you clear wins gems.
Or pick **MULTIPLAYER** and play online with friends: host a game with a PIN, pick the levels, and race (stomping each other on the way to the end) or team up in **CO-OP**.
Or press **CREATE** and build your own levels in the level editor.

## Play it

1. Download Godot 4.3 or newer (the standard version, not .NET) from https://godotengine.org.
2. Open Godot, click **Import**, and pick this folder's `project.godot`.
3. Press **F5** (or the ▶ button) to play.

## Website

The game has a website where anyone can play it in their browser:
**https://eliascapital.github.io/skullrun/** (landing page) and
**https://eliascapital.github.io/skullrun/play/** (the game itself).

It rebuilds automatically every time something is pushed to `main`, using the
GitHub Actions workflow in `.github/workflows/website.yml`. The landing page lives in
[`website/`](website/) (plain HTML and CSS). `website/build.sh` builds everything
into `build/` if you want to try it on your own computer.

One-time setup: on GitHub open **Settings → Pages**, and under
**Build and deployment → Source** choose **GitHub Actions**.

## Controls

| Action | Keyboard | Gamepad | Touch screen |
|--------|----------|---------|--------------|
| Move | A / D or ← / → | Left stick / D-pad | Joystick (left thumb) |
| Jump (hold for higher) | Space, W, ↑ or Z | A | Jump button (right thumb) |
| Double jump | Jump again in mid-air (from level 2) | A | Jump button |
| Dash | Shift, X or K (from level 3) | X / RB | Dash button |
| Wall jump | Jump at a wall, then jump again (from level 7) | A | Jump button |
| Ground slam | S or ↓ while in the air (from level 12) | D-pad down | Joystick down in the air |
| Pause | Esc or P | Start | Pause button (top right) |
| Restart level | R | Back | Pause, then Restart Level |

The touch controls (`scripts/ui/touch_controls.gd`) only appear on touch screens,
and hide again when you use a keyboard or gamepad. To put them somewhere more
comfortable, pause and choose **MOVE TOUCH BUTTONS**, drag them around and tap DONE;
the layout is saved. On the website, phones and tablets also get a full screen button
(`website/play/fullscreen.js`), phones held upright are asked to turn sideways, and on
phones held sideways the level is zoomed in.

The **EXIT** button in the top-left corner of every level goes back to the main
menu (it asks first).

## The levels

| # | Name | New idea |
|---|------|----------|
| 1 | The Crypt | Running, jumping, pits, spikes, wooden ledges, ghosts |
| 2 | Moonlit Graveyard | **Double jump**, skeletons to stomp, jump pads |
| 3 | Bone Caves | **Dash**, crumbling blocks, bats, moving platforms |
| 4 | The Ember Forge | Lava, rising platforms, springs over lava |
| 5 | Reaper's Gate | A mix of everything at medium difficulty |
| 6 | Frozen Catacombs | **Ice**: on it you can't jump, dash or turn |
| 7 | The Hollow Wells | **Wall jump**: climb shafts and wells |
| 8 | Glacier Tombs | Ice + wall jumps (icy walls are too slippery to grab) |
| 9 | The Ossuary | **Soul vents**: purple updrafts that lift you and refill your powers. **Wraiths**: little reapers that chase you through walls |
| 10 | Throne of Bones | **Boss**: the Bone King. Stomp his head 3 times! |
| 11 | The Upside Abyss | **Reverse-gravity zones**: fall up and walk on the ceiling |
| 12 | Shattered Depths | **Ground slam**: smash through cracked blocks and flatten enemies |
| 13 | Spitter Hollows | **Skull Spitters**: totems that spit fireballs along the ground |
| 14 | Topsy-Turvy Tombs | Gravity + slams + spitters, including slamming *up* through ceilings |
| 15 | Heart of the Abyss | Everything together, even upside-down ice |
| 16 | The Warp Gates | **Warp portals**: step into one, come out of its twin |
| 17 | The Soul Furnace | **Flame jets**: grates that blast fire in a steady rhythm |
| 18 | Halls of Echoes | Portals in the sky, wraiths, crumbling blocks and fire |
| 19 | Gates of the Keep | Everything at once: slams, wall jumps, portal chains, spitters |
| 20 | The Reaper's Tower | **The Reaper chases you!** Then the **boss**: Mortis the Lich |
| 21 | The Witch's Bog | **Witches**: they fly on brooms and throw smiley potions that explode. Keep moving, or stomp them |
| 22 | Ember Hollow | **Hidden magma**: blocks that look like stone until you get close, then glow. Touching one is deadly |
| 23 | Brewing Marsh | Witches and magma together, plus crumbling bridges and a ground slam |
| 24 | The Bubbling Cauldron | Magma, flame jets (too tall to jump over), portals and a magma lake |
| 25 | The Witches' Wood | Magic tricks: slam the trapdoor that doesn't glow, walk upside down past ceiling magma, ride a vent up a magma chimney, leap magma pillars off jump pads, and bounce off witches' heads up cliffs |
| 26 | The Circus Gates | **Cannons**: walk into one and it shoots you far and high. Hold forward to fly further, push back to land sooner |
| 27 | Bone Parade | **Skeleton guards**: they stab with long spears and take two stomps |
| 28 | The Funhouse | Mirror portals, cannons that point backwards, cannon ping-pong up a tower |
| 29 | Tightrope Terror | Crumbling tightropes, fire hoops, trapezes and cannons onto tightropes |
| 30 | Alethea's Big Top | **Boss**: Alethea the Happy Clown. Stomp her only when she's dizzy, 5 times. At 3 she goes crazy! |
| 31 | Serpent Hollow | **Evil snakes**: they rear up and hiss, then lunge. **Fake walls**: some walls (and floors) aren't really there |
| 32 | Snakes Cave | A surprise! (No hint signs on purpose. Hint: it isn't snakes, it's olives) |
| 33 | The Hidden Paths | Fake ceilings, fake floors, secret tunnels, snakes hiding inside walls, a cannon through a fake ceiling. |
| 34 | Viper Falls | Snakes with fire jets, rising platforms, a guard, a cannon and hidden magma |
| 35 | The Serpent Temple | Everything together: portals, a witch, cannons, guards, a hidden tunnel over the fire hall, and lots of snakes |
| 36 | Dripping Caverns | **Falling stalactites**: rocks shake, then drop when you pass under. Don't stop! |
| 37 | Troll Tunnels | **Cave trolls**: too big to squish. Bounce on their heads to fly high, or get them to thump under a stalactite |
| 38 | Crystal Mines | Trolls and rocks with slams, a wall-jump shaft, a portal and bats over a crumbling bridge. At the end you catch **Griselda**, the scruffy witch who's been putting up all the signs. She's too scared to go deeper into the Reaper's lands, so from here on there are **no more signs** |
| 39 | The Rumbling Deep | Everything together: snakes, rising platforms over magma, a cannon, fire jets, a guard, and a witch to bounce off |
| 40 | Jett's Hollow | **Boss**: first **the Reaper himself** (you can't hurt him: survive 30 seconds!), then he throws you far away to **Jett the Scarecrow**. Stomp Jett when his pole gets stuck, 5 times. At 3 he goes crazy! |
| 41 | The Bone Plains | Out in **the Reaper's lands**. **Skeleton riders**: when a rider lifts his flaming sword, back off or be quick! Jump on the horse's head to knock it out (it's too big to ground slam), then the rider is just a normal skeleton |
| 42 | Riders' Road | Riders on the high road, moving platforms over lava, a witch over the field, crumbling steps and a wall-jump climb |
| 43 | Windmill Hill | Up the hill: land on a rider's back to bounce up high, a jump pad, a cannon over a lava valley and a wall-jump climb up a tower |
| 44 | The Haunted Farm | A barn with fire from the ceiling and hidden magma in the floor, a cellar you slam into, and secret rooms |
| 45 | The Reaper's Gate | A witch, a moat, a cannon over the castle wall, fire grates, magma steps and riders, all the way to the castle gate |
| 46 | The Vanishing Bridge | Round the Reaper's castle. **Vanishing blocks**: you can see them from far away, but they disappear when you get close, so remember where they were! A skeleton walks on an invisible bridge |
| 47 | The Misty Moat | Vanishing stepping stones across the moat, moving platforms, crumbling blocks, a lift, riders, a witch and a bat |
| 48 | Ghost Stairs | Wall jump off walls you can't see (the gems show where they are), jump pads up to vanishing ledges, a slam into a dark room, ghosts and the ghost stairs |
| 49 | The Trick Tower | Nothing is what it seems: a cannon onto a platform that vanishes as you fly at it, hidden magma, a secret room, a walkway of vanishing blocks and glowing magma, and a guard on an invisible bridge |
| 50 | Into the Castle | **Boss**: a last stretch of vanishing stones, then into the Reaper's castle, where baby unicorns are locked in cages. While you set them free, **Alexandra the Unicorn** bursts in, thinks you're locking them up and zaps you to her arena in the clouds |
| 51 | The Locked Dungeon | Down in **the Reaper's dungeons**. **Keys and locked doors**: find the key (some are well hidden) and carry it to the locked door, which opens like a warp portal. A double jump or a dash makes you drop the key, and it floats back to its hiding place |
| 52 | Zombie Cells | **Zombies**: they pull off their heads and throw them at you. Stomp them... and they climb back out of the ground a few seconds later |
| 53 | The Rotten Halls | When a zombie's head hits another enemy (a skeleton, a guard, a snake or even a horse rider), it turns into a zombie too |
| 54 | The Locked Maze | Two keys at once, a key carried through a warp portal, vanishing stones crossed twice, and a slam into a box of cracked blocks |
| 55 | The Deepest Dungeon | Everything together: a key over a crumbling bridge, up a soul vent and in a secret room in the ceiling, a pit of zombies, skeletons and a snake, and a guard at the last door |
| 56 | Gremlin Pipes | Down in **the Reaper's sewers**. **Gremlins**: you can only see them up close. They dig into the ground and pop up right under you, so keep moving. When it stops to giggle, **jump on its head** to knock it out |
| 57 | The Sludge Works | Carry a key past the gremlins: jump on them, but a dash drops your key. Moving pipes over the sludge, a crumbling bridge and zombies |
| 58 | Gremlin Burrows | A wall-jump shaft up into the gremlins' tunnel, a key hidden inside a fake wall, and a soul vent over a wall too tall to jump |
| 59 | The Flooded Tunnels | Everything together: gremlins popping up on the ledges, a key in a box of cracked blocks, a portal over the sludge, lifts, and a crumbling bridge over a zombie pit |
| 60 | Ben's Big Drain | **Boss**: ride **giant rubber ducks** down a sludge river (hop the low bridges, and jump off before your duck sinks), then you meet **Ben the Zombie**. Stomp him while his head is off, 6 times! |
| 61 | The Spider Nest | Down in **the spiders' nest**. **Spiders** run up and down, right through the rock, much faster than bats. Don't touch them: wait until one is up high, then run past |
| 62 | Silk Ledges | Spiders running through the ledges, gremlins in the nest, a crumbling bridge over venom and a key to carry past a spider |
| 63 | The Egg Chamber | A jump pad, a wall-jump shaft, a key hidden inside the nest wall, and a soul vent over a wall too tall to jump |
| 64 | Web of Secrets | Slam into a hidden tunnel, walk through a wall that isn't there, stomp a zombie and hop the islands over the venom |
| 65 | Heart of the Nest | Everything together: rows of spiders, a crumbling bridge, a wall-jump shaft, a key under cracked rock, a zombie, a soul vent and a hidden way down |
| 66 | Sticky Webs | **Sticky webs** make you slow and stop your dash: jump over them, keep your hops small under a web roof |
| 67 | Egg Sacs | **Spider eggs**: jump on them before they hatch. What hatches is a **black widow**: ground slam it twice |
| 68 | Widow Run | Black widows chase you, even up a wall-jump shaft. Slam one through cracked rock, or outrun them |
| 69 | The Royal Nursery | Eggs, widows, webs and spiders together, and a key in the den under the rock |
| 70 | King of the Nest | **Boss**: **King Goliath of the Nest**, the giant spider king. Dodge his webs and poison spit, then his eggs, brain beam, silk cage and fang smash in NEST MODE. Jump on him while he refills his silk, 5 times! |
| 71 | Flip the Switch | Down in **the Reaper's clockworks**. Run into a **lever** to swap the **red and blue blocks**: only one colour is solid at a time. Lever walls, a lever bridge, lever stairs and lever posts over lava |
| 72 | Cog Works | **Cogs** roll round and round their islands: hop over lava on cog islands, run under cog gates, cross a lever bridge under more cogs |
| 73 | Tick Tock Tower | Lever steps past a bat, a lever window, a cog gate over a red bridge, a cog island with a lever on top and a wall-jump up the clock tower |
| 74 | Key to the Clock | Skeletons, a key carried through a lever and under a cog gate, lever bridges past ghosts, and a jump pad under a red trapdoor |
| 75 | The Great Clock | Everything together: spider gates, lever steps past a bat, cog gates over a lever bridge, the lever tunnel and the great clock's cog islands |
| 76 | Into the Void | Into **the Warp Demon's void**. **Watchers** (floating eyes) shoot shadow orbs: jump on them for a big bounce over goo and the void. A wall-jump shaft, stepping stones, a crumbling bridge, a low tunnel |
| 77 | Shadow Flames | **Shadow flames** shoot sideways out of the walls every 3 seconds: hop them, climb a shaft between them, cross goo under one, wait on posts between three, ride platforms past them |
| 78 | Warp Maze | Rooms with walls too tall to climb: find the portal to each next room (one is high up, one at the top of two flaming shafts, one past a crumbling bridge), plus a secret gem room |
| 79 | Edge of the Void | Everything together: watchers, shadow flames, flame jets, a double flaming shaft, a portal to a crumbling ledge, a flaming tunnel and rides over the void |
| 80 | William the Warp Demon | **Boss**: hop through William's **warp gates** (portals over the goo, a shadow flame, a ride and crumbling stones under a watcher), then face **William the Warp Demon**. Every 5 attacks he drops his effigy: jump on it to crack it, 6 times. He gets maniacal at 4 and awakened at 2, then there's his EVENT HORIZON. Beat him and you face a choice: the way out, or a strange portal... (the Shadow Realm opens) |
| 81 | The Edit Realm | Into **the Edit God's world**, a half-built world made of editor blocks. **Glitch blocks** blink on and off together (solid for 2.4 s, gone for 1.6 s): bridges over pink static, floating steps, glitch stairs over spikes, ghosts on a long bridge |
| 82 | Copy and Paste | Bits copied from old worlds: flame jets, crumbling blocks over static, an ice slide, skull spitters, mixed with glitch blocks |
| 83 | Glitch Shafts | Wall-jump shafts, glitch steps over spikes, and witches over the static to bounce off (or hop the glitch steps) |
| 84 | Remix Caves | Copied caves: falling stalactites, cave trolls, snakes and olives on glitch bridges |
| 85 | Missing Pieces | Vanishing blocks over the static, hidden magma, a fake wall with a secret tunnel, vanishing and glitch blocks together |
| 86 | Key Errors | Keys and locked doors past zombies and gremlins, a key carried across a glitch bridge |
| 87 | Bugs in the Code | Spider gates, sticky webs, black widows, spider eggs in a low tunnel |
| 88 | Red Blue Buffer | Copied from the clockworks: levers swap the red and blue blocks, cogs roll round floating islands |
| 89 | Watcher Code | Watchers, shadow flames in a shaft and along a glitch bridge, cannons over the static |
| 90 | The Edit God | **Boss**: glitch steps up to the throne of **the Edit God**. He turns into every boss you've beaten (with his cursor crown on) and uses two of their moves, then drags a **DELETE** box over you and crashes: jump on him then! 6 stages: normal (1-2), angry (3-4, faster, more bosses a round) and insane (5-6, he flips between bosses after every move, two DELETE boxes) |
| 91 | Backstage Pass | Into **Charlotte's concert hall**: speaker-box stacks, little electric pools, **spotlight beams** (flame jets), a crumbling bridge, a watcher bounce, skeletons |
| 92 | On the Beat | **Beat blocks**: the red and blue blocks swap **by themselves** on the beat (every 2 seconds), with three ticks before each swap. Beat bridges with stone posts to wait on, beat walls, beat stairs |
| 93 | Speaker Stacks | Climb the speaker stacks: wall-jump shafts under hanging columns, jump pads, and stone ledges with beat ledges between them |
| 94 | Mosh Pit | The crowd goes wild: skeletons, zombies, witches and watchers on stage, and cannon shots over the pit |
| 95 | Light Rig | Ride the light rig (moving platforms) over long electric pools, between rows of spotlight beams |
| 96 | Fast Tempo | The beat speeds up (a swap every 1.3 seconds): quick beat bridges, beat stairs and beat walls |
| 97 | Warp Tour | Walls too tall to climb: warp portals take you from stage to stage, with beat bridges between |
| 98 | Disco on Ice | A slippery dance floor (ice), cannons over electric pools and beat blocks |
| 99 | Soundcheck | Everything in the concert hall one last time: shafts, portals, rides, witches, beat climbs, cannons |
| 100 | Char's Big Show | **Boss**: **Charlotte the Music Goddess**. She drops mics from the ceiling, fires finger lasers, throws bouncing CDs and glowsticks. After 5 attacks she **loses her voice**: jump on her then! 6 hits, and at 3 she goes into **DISCO FRENZY** (laser lightshow, subwoofer smash, rap battle, beat drop, ENCORE!) |
| 101 | Moonfall | You dug so deep you came out the other side of the earth and fell onto **the moon**! **Griselda** flies in, follows you and tells you things (she talks where signs would be, on every moon level). **Low gravity** (a `gravity:` line), so every jump floats higher. Wide acid pits, tall moon steps, bats, skeletons |
| 102 | Crater Hop | Spiky craters with crumbling stepping stones, and hanging moon rocks with spikes underneath: a jump that's too big hits them |
| 103 | Moon Ice | Icy moon rocks: slide off the end and double jump in the air over the acid, past ghosts |
| 104 | Lunar Launch | Jump pads throw you twice as high on the moon, soul vents in acid pools, a tall climb (taller map) |
| 105 | The Dark Side | Vanishing-block paths over long acid pools, with watchers to bounce on |
| 106 | Moon Base | Keys up high that one moon jump reaches (no double jump needed), locked doors, levers and red/blue bridges |
| 107 | Orbit Station | Moving platforms, and cogs orbiting floating moon rocks, under a ceiling of spikes |
| 108 | Meteor Caves | Caves under the moon: falling rocks to run under, rocket flames from the floor and the ceiling |
| 109 | Spider Station | Spider gates, witch trampolines over the acid, and a wraith on ledges |
| 110 | The Far Side | The lowest gravity yet: spike craters, moon ice, vanishing rocks, spiders, a jump pad cliff and cog islands. Then the **boss**: **Lunox the Moon Golem**, a giant moon rock with two floating fists. Meteors, fist slams, sky-high leaps and a spinning ring of rocks; at 3 hearts he gets angry and adds a black moon that pulls you in. After every round he sits down to recharge: jump on him then! 6 hits |
| 111 | Out of Fuel | The skull takes the old rocket off the moon, but it runs dry in an **asteroid field** (theme `space`). New: **star shards** (`✦`): touch one in the air and you get your double jump and dash back, so a row of stars is a path of jumps across the void. Star gaps, a star climb up a cliff, skeletons and bats. No floor in space: fall and you float away |
| 112 | Crumbling Rocks | Crumbling asteroids over the void, a crumbling staircase up to the stars, ghosts |
| 113 | Comet Cannons | Cannons fling you across space like a comet, watchers, long star chains |
| 114 | Star Bridge | Asteroids that vanish as you come near, between chains of stars |
| 115 | Space Junk | Drifting platforms, and cogs rolling round little islands of floating space junk |
| 116 | Satellite Station | A space station: a key behind a fake wall, a key up a wall-jump shaft, doors through walls too tall to climb, and levers that swap red and blue bridges |
| 117 | Warp Nebula | Warp portals over walls and long voids, and witch trampolines in a glowing nebula |
| 118 | Starbeat | Red and blue rocks that swap on the beat (`beat: 2.0`), spiders running up to the stars |
| 119 | Meteor Storm | Jump pads on floating rocks, soul vents that catch you in the pits, rocket flames, a wraith and watchers |
| 120 | Zorb's Hideout | A space pirate's asteroid hideout. Then the **boss**: **Captain Zorb the Space Pirate**, a little green alien in a flying saucer, guarding the rocket fuel. Star cannonballs, a zap beam, space mines and a swinging anchor; at 3 hearts he gets angry and fires rows of lasers (jump the low ones, stay down for the high ones). After every round his engine overheats and the saucer crashes: jump on him then! 6 hits |

The first time you press PLAY, a short story plays (a man walking to work, the
Reaper's army taking over the world, and a skull waking up in a sealed tomb).
Skip it with Space or Esc, or watch it again with the **STORY** button.

Each level should take about 2–4 minutes the first time through, and each has
checkpoints and optional soul gems. Levels 1–38 also have hint signs (until you catch
Griselda putting them up); after that, each level's opening banner gives the hint. Your progress and best times are saved.
Finishing a level gives you a **rank** for your time: **S** if you're as fast as the level's
S time (using every power as well as you can, dash spammed the whole way), then **A** (up to
1.25× the S time), **B** (1.5×), **C** (2×), **D** (3×) and **F**. The level menu shows your
best rank next to your best time. Every rank puts gems in your gem bag each time you finish:
S 75, A 55, B 45, C 35, D 5 (an F gives none).
The level timer starts when you first move, and right after a respawn you blink
for a moment while enemies can't hurt you.

### The Bone King (level 10)

He sleeps on his throne until you drop into the arena, then cycles through attacks:
walking at you, throwing arcs of bones, and charging. When a charge ends against a
wall he's dizzy for a couple of seconds, which is the only time jumping on his head hurts him. Each hit
makes him faster, and from the second phase he also leaps and slams the ground,
sending shockwaves along the floor (jump them). If you die, he resets to full health.

### The Reaper and Jett the Scarecrow (level 40)

The Reaper finally fights you himself. He can't be hurt (landing on him just makes him laugh),
so all you can do is survive for 30 seconds: dodge his flaming skulls, jump his scythe sweep and
get off the glowing cracks before bony hands grab up out of the floor. Then he decides you're not
worth his time and flings the skull far, far away... into Jett's hollow.

Jett the Scarecrow stands still like a normal scarecrow until you come close. Then he throws his
sickle (it flies out low, so jump it, and comes back high, so stay down), calls up witches around
him, hops at you on his pole, and finally leaps high and plunges his pole into the ground, where
it gets stuck. That's the only time a stomp hurts him. At 3 hit points his head catches fire: he
throws two sickles, calls more witches, leaps twice and stamps so hard that rocks fall from the ceiling.

### Alexandra the Unicorn (level 50)

Her main attack is the **zoom**: she stamps at one end of her cloud arena, screams "ALEXANDRA!"
and zooms across to the other end and back again. Jump over her! After her last zoom she's
dizzy, and that's the only time a stomp hurts her. She also shoots stars from her horn and makes
rainbows rain from the sky (jump away from the glowing spots). At 3 hit points she gets furious:
she zooms faster and more often, and some zooms go through the air, so stay on the ground for
those. At 1 hit point she drops a cage on the skull: "EXPLAIN YOURSELF!" The skull tells its
story, she sees it was setting her babies free, and she opens the way out.

### Keys and zombies (levels 51–55)

Under the Reaper's castle, the way on is often through a **locked door**. Find its key (it
might be behind a fake wall, under cracked blocks or up a shaft) and touch it: it follows you
around. Bring it to the locked door and the door swings open and pulls you through to where it
leads. After that the two doors work like warp portals, both ways. But keys are shy: a **double
jump or a dash** shakes the key loose, and it floats back to its hiding place (it goes home when
you die too). So carry it with plain jumps, wall jumps, jump pads, soul vents and moving platforms.

**Zombies** shuffle about as fast as skeletons. When you're in front of one, it pulls off its own
head and throws it at you, aimed at where you are right now, so keep moving. If the head hits a
skeleton, a guard, a snake, an olive or a horse rider, that enemy turns into a zombie too! A stomp
knocks a zombie down, but 3 to 5 seconds later its hand pokes out of the ground and it climbs
back out.

### Gremlins and Ben the Zombie (levels 56–60)

Under the dungeons are **the Reaper's sewers**, full of **gremlins**: small sneaky things you
can only see when you're close. When you come near, a gremlin digs into the ground, and a moment
later a crack opens right under you, shakes... and the gremlin pops up out of it. The crack stays
where you were, so keep moving! When it stops to giggle, **jump on its
head** to knock it out (a slam close by works too), but not while it's popping up: that hurts.
Careful when you carry a key: a dash drops it, so jump on the gremlins or run past them.

On the way to him you ride **giant rubber ducks** down a river of sludge. A duck bobs at the
shore until you land on its back, then the current carries it along (slower than you run, so
no rushing!). Hop over the low bridges, keep your hops small under the spikes, and when your duck
bumps into a wall it wobbles and sinks: jump over the wall onto the next duck.

**Ben the Zombie** (level 60) is the biggest zombie of them all, and the gremlins are his pets.
He sits snoring until you drop into his drain. Then he shambles after you, **belly flops**
(shockwaves run along the floor: jump them), calls up **gremlins** ("Dinner time!"), and pulls off
his own head and **throws** it at you. It bounces along the floor, and while it's off, his body
stumbles about looking for it: that's the only time a stomp hurts him (landing on his head any
other time just bounces you off). Six hits. At 3 he gets **angry**: he's faster, belly flops
twice, calls more gremlins, and his head bounces off the walls and keeps going.

### The spiders' nest (levels 61–65)

Even deeper, under the sewers, is **the spiders' nest**: dark rock wrapped in silk, webs
everywhere and pools of purple venom. **Spiders** run straight up and down, right through the
rock and the ledges, much faster than bats. At the floor a spider flips upside down and shoots up
to the ceiling, then flips back and drops down again. Touching one is the end of you, and you
can't stomp it, so watch it: when it's up high, run past!

Deeper in (levels 66–70) the nest gets sticky. **Sticky webs** make the skull slow, low-jumping and
unable to dash, so jump over them. **Spider eggs** wobble when you come near and hatch two seconds
later, so jump on them first. What hatches is a **black widow**: it runs after you (a little slower
than you run) and climbs up walls. Touching it is the end of you and jumping on it just bounces you
off: **ground slam it twice**.

**King Goliath of the Nest** (level 70) is the giant spider king. He hangs from the ceiling of his
throne room until you come in. With **green eyes** he shoots **webs** (stuck = slow, no dash), and
right after a web comes his **poison spit**: a blob that splits into two globules when it misses,
and each of those into two droplets. At 3 hits left his eyes go **red: NEST MODE**. He climbs to the
ceiling and **lays eggs**, fires a red **hyperbeam** that swaps LEFT and RIGHT for 5 seconds (and
knocks out a skull that's stuck in a web), traps you in a flashing **silk cage** (touch the strings
and you're out) and **smashes his fangs** into the floor, sending fireballs both ways. After every
three attacks he's out of silk and crouches down to refill: jump on him then. Five hits.

### The Reaper's clockworks (levels 71–75)

Under the spiders' nest the skull finds **the Reaper's clockworks**: iron plates, huge turning gears
and giant hourglasses that tick away the time of every soul. Here the blocks come in two colours,
**red** and **blue**, and only one colour is solid at a time (red at the start; the other one is
just a dotted outline). Run into a **lever** and they swap! Every lever flips all of them, so think
before you touch one. **Cogs** with sharp teeth roll round and round the edge of their blocks:
along the top, down the side, upside down along the bottom and back up. Don't touch them: wait
until one rolls out of the way, then hop onto its island or run under it.

### The Warp Demon's void (levels 76–80)

Under the clockworks there's nothing at all: **the Warp Demon's void**, black glassy rock glowing
with purple cracks, floating islands and swirling shadow portals. **Watchers** float here: big eyes
with bat wings that follow you and shoot slow shadow orbs. Jump on one to pop it (it bounces you up
and gives you your double jump back, so watchers over pits are trampolines). **Shadow flames** shoot
sideways out of the walls on the same 3-second rhythm as flame jets.

On the way down to him you hop through his **warp gates**. At the bottom waits **William the Warp Demon**, a giant shadow devil with two floating hands that turn
into anything. He can't be hurt, but every five attacks he's worn out and drops his **effigy**: jump
on it (or slam it) to crack it before he grabs it back. Six cracks, and every two he changes phase:
- **Normal** (yellow eyes): Shadow Blade (a low sweep to jump, then a chop from above), Shadow
  Hammer (it follows you and pounds the floor: shockwaves) and Shadow Flail (a ball on a chain).
- **Maniacal** (red eyes): Shadow Flame (out of a portal on a wall), Shadow Clap (an orb), Watcher
  Snap (five watchers, gone when he drops his effigy) and Shadow Warp (he dives out of a portal).
- **Awakened** (white eyes, his face cracked with light): Devil's Trihorn (spike volleys), Gladius
  Spin (a tornado that never goes near the walls, then the sheath falls where the floor glows),
  Lunar Blast (two moons meet over you and blast down), Pentacle Squeeze (step out before it snaps)
  and Gravity Well (a black hole pulls you for 2 seconds, then explodes).

After the sixth crack: **EVENT HORIZON**. In a dark room William kneels over his broken effigy and
whispers "no, ... it's not over yet"... then he becomes a black hole that pulls you in for 10
seconds while bits of the arena fly at you. Dying there only restarts the black hole.

### The Edit God's world (levels 81–90)

Past William's void the normal way, the skull finds a world that isn't finished: **the Edit God's
world**, made of glowing editor blocks, floating palettes and giant cursor arrows, with pink static
for lava. **Glitch blocks** blink on and off, all at the same time: solid for 2.4 seconds (they
flicker just before they go), then gone for 1.6. The Edit God copied bits of every world into his
own, so the levels mix old things together: flame jets, ice, witches, trolls, vanishing blocks,
keys, spiders, levers and watchers.

At the top waits **the Edit God**: a robed god with a computer screen for a face, a crown of cursor
arrows and a giant pencil. He can turn into **any boss**: the Bone King (bones, charge), Mortis
(soul bolts, soul rain), Alethea (pies, unicycle), Jett (sickle, hops), Alexandra (stars, zoom), Ben
(belly flops, heads), King Goliath (webs, hyper beam), William (a ring of spikes, a black hole) and
the Reaper (homing skulls, grave hands). After every round he drags a **DELETE** box over the floor
where you are (get out!), then **crashes** with ERROR on his screen: that's the only time jumping on
him hurts him. He has **6 stages**, one per hit: NORMAL (1-2), ANGRY (3-4: more bosses a round,
faster) and INSANE (5-6: he flips between bosses after every move and makes two DELETE boxes).
### Charlotte's concert hall (levels 91–100)

Theme `stage`: a dark concert hall with neon lights, a cheering crowd far off, speaker-box blocks
with a neon strip on top and electric cyan pools. **Beat blocks**: in a level with a `beat:` line
(seconds) the red `{` and blue `}` blocks swap by themselves on the beat, no lever needed. They blink
and tick three times just before each swap, and the beat starts again from the top when you respawn.

**Charlotte the Music Goddess** ("Char", elias's design and attacks) waits on her stage in level 100:
big black hair like a visor, headphones with green notes, orange hair and a headset mic. She can't be
hurt while she sings. **After every 5 attacks she loses her voice for 4 seconds**: that's the only
time jumping on her hurts her (any other time she shrugs you off, and touching her hurts).

- **Mic drop**: mini microphones drop from the ceiling (each one blinks first).
- **Sondurus screech**: she points her finger at you and rapid-fires lasers.
- **CD spin**: two CDs crossed at her chest, thrown at you: they rebound off the walls.
- **Glowstick throw**: she throws 10 glowsticks at you, one after another. Keep moving!

At 3 hits left she goes into **DISCO FRENZY** ("ALL RIGHT! A real challenge! IT'S GAME ON!"):

- **Laser lightshow**: a disco ball drops from the ceiling and spits deadly lasers (thin flickering
  lines show where they'll go first).
- **Subwoofer smash**: sound-wave shotgun blasts, then she throws the giant subwoofer at you.
- **Rap battle**: she raps into her mic and DJ faders shoot up out of the floor after a 2 second
  flashing warning.
- **Beat drop**: she glitches away and the room goes dark for 5 seconds, with a yellow spotlight on
  you. When the light comes back she zooms in with a flaming mic where the spotlight was a second ago.
- **ENCORE!**: the lights go down and a spotlight shines on her: she dashes madly across the stage
  (double jump over her), leaving confetti that explodes into lasers shooting straight up.

### The moon (levels 101–110)

Theme `lunar`: the skull dug so far down that it came out the other side of the earth, flew up into
the sky and fell onto the moon. Grey moon rock with craters and dusty tops, a black starry sky with a
big ringed planet in it, mountains and an old rocket far off, antennas and a skull flag close by, and
glowing green moon acid. These levels have **low gravity**: a level's `gravity:` header line (1 =
normal) makes the skull's gravity weaker (0.7 down to 0.5 on level 110), so every jump floats higher
and further, and falls are slower. The moon remixes old things (ice, vanishing blocks, keys, levers,
cogs, spiders, jump pads, falling rocks) with jumps you could never make on the ground.

**Griselda is back!** She saw the skull fall onto the moon and flew after it. A `guide: griselda`
header line makes her follow the skull on her broom: every sign number (`1`-`9`) in the map becomes a
spot where she says that sign's words in a speech bubble, instead of a hint sign. `guide_intro:`
lines (split by `|`) are a little scene when the skull first lands (level 101).

At the end of level 110 waits **Lunox the Moon Golem** (`☾`), a giant moon rock with glowing green
eyes, a crown of crystals and two floating rock fists. Rounds of four attacks in a shuffled order:
**meteors** (green marks on the floor, then rocks crash down on them), **fist slam** (a fist follows
you, then slams down with shockwaves), **leap** (he jumps sky high and lands near you) and **orbit**
(a ring of rocks spins out from him: go through the gap or float over it). At 3 hearts he gets
**angry** (orange eyes, faster, more slams and leaps) and adds a **black moon** that pulls you
towards him and spits rocks. After every round he sits down to **recharge**: that's when you jump
on him. 6 hits.

### Space (levels 111–120)

Theme `space`: after beating Lunox, the skull climbs into the old rocket on the moon and flies off
towards home... but it runs out of fuel in an asteroid field. Brown asteroid rock with metal flecks
and glowing cyan crystals, a purple nebula sky with the sun and the earth far away, floating rocks, a
satellite and the empty rocket drifting by. There's no floor in space: fall between the asteroids and
you float away. Normal gravity again (the asteroids are heavy).

**Star shards** (`✦`, `scripts/objects/star_shard.gd`) float in the void. Touch one in the air while
your double jump or dash is used up and you get them back (`player.recharge()`), then it fades and
grows back 2 seconds later. Touching it with nothing to give back leaves it there. Stars every 5
tiles at the same height make a path: jump, double jump to the first star, then jump again at each
star. `tools/check_level.py` knows about them (and treats the bottom of the map as a pit now).

At the end of level 120 waits **Captain Zorb the Space Pirate** (`☠`, `captain_zorb.gd`), a little
green alien in a pirate hat and an eye patch, flying a saucer with a cannon underneath. He guards the
rocket fuel the skull needs to get home. Rounds of four attacks in a shuffled order: **cannonballs**
(lobbed at you, they burst where they land), **zap beam** (a thin line, then a beam under the saucer
as it follows you), **space mines** (they drop onto the floor, blink and blow up) and **anchor** (he
flies across with his anchor swinging low: jump it). At 3 hearts he gets **angry** (faster) and adds
a **broadside**: rows of laser bolts from one side, low (jump) and high (stay down). After every round
his engine **overheats**, the saucer crashes down and the dome pops open: that's when you jump on him.
6 hits.

### Worlds, and the Shadow Realm

The main menu's **WORLDS** button picks a world: **CLASSIC** (the 120 levels above) or the
**SHADOW REALM**, a new world with its own levels, numbered from 1, and its own level menu.
The Shadow Realm stays locked until you beat William the Warp Demon (classic level 80; CLASSIC goes on after him the normal way, and each world keeps its own progress). When you beat William the Warp Demon, the skull looks at its two ways out: the normal way, and a
strange dark portal. Everything goes black ("You are faced with a choice...") and you're back on the
title screen: **NEW WORLD UNLOCKED! SHADOW REALM** (GO IN starts its first level).

| # | Name | What's new |
|---|------|------------|
| 1 | Into the Shadows | **The Shadow Realm begins**. It's so dark you only see a little way round the skull. **Shadow lamps**: touch one to light up the dark round it. Glowing gems show the way over pits, steps, ledges, a crumbling bridge |
| 2 | Red Eyes | **Shades**: red eyes in the dark that float after you through walls. They hate lamplight, and one stomp pops them. Hills, ledges, a low tunnel with spikes, a crumbling bridge, a wall-jump shaft |
| 3 | Lamplight Leaps | Big leaps between lamp-lit pillars, shadow flames (fire lights up the dark when it shoots), a watcher over a pit, crumbling steps, a flaming shaft |
| 4 | The Phantom's Road | The Phantom Rider's soldiers: skeleton riders with flaming swords in the dark, shades over steps, shadow flames, watchers over pillars, a long climb |
| 5 | The Phantom Rider | **Boss**: **the Phantom Rider**, a red rider on a ghost horse with a glowing green lightsaber. Jump his saber waves, dodge his thrown saber and his vanishing strike, double jump over his charge. When his horse throws him off at the wall, jump on him! 6 hits, furious at 3 (ghost horses too) |
| 6 | Bone Barracks | **The Skeleton Commander's soldiers**: in the dark, skeletons glow in weird colours. Soldiers on bunks and steps, pits between them, a walkway over spikes, a parade ground |
| 7 | Guard Posts | Skeleton guards in weird colours: on posts, between spikes, on top of a tower, at a gate with a shade, after pit leaps |
| 8 | Fort of Flames | Flame jets in the yard, a shadow-flame corridor with soldiers, watchers over a gap, an armoury of skeletons and guards, a crumbling climb |
| 9 | The Army Marches | The whole army: skeleton riders on the road, a crumbling bridge under a watcher, guards on the steps, a dark hall with a shade, riders and flames |
| 10 | The Skeleton Commander | **Boss**: **the Skeleton Commander** calls up skeletons and guards in weird colours, rains bone arrows, sends bone spikes along the floor and charges with his shield. When he crashes into the wall he's dizzy: jump on him! 6 hits, furious at 3 |
| 11 | The Whispering Woods | **The dead woods**: a new dark forest of bare trees, red sap and falling leaves. Branches over drops, snake hollows, a tall dead tree to climb |
| 12 | Rotten Logs | Rotten logs crumble over pools of red sap, zombies shuffle through the woods, stepping logs and high logs |
| 13 | Witch Hollow | Witches throw potions in a dark hollow: jump on them over the drops for a big bounce. Thorny steps and a cauldron pit |
| 14 | Thorn Thicket | Thorns everywhere, a jump pad over a thorn bed, a soul vent pit, thorn walls and watchers |
| 15 | The Whispering Willow | **Boss**: **the Whispering Willow**, a giant dead tree with a maniacal orange face. Roots, leaf pits, a sap stream, leaf tornadoes and a tree jump. At 3 hearts she's **fertilized** and turns red: a vine that grabs you (press the buttons shown to escape!), a scream with a jumpscare, poison ivy, whispering spores. Every 5 attacks she syphons souls: jump on her then! 6 hits |
| 16 | Black Ice | **The black ice**: the Shadow Realm frozen solid. Slippery ice (no jumping until you slide off), icicles over the ice, thin ice over freezing water, icy steps and a long slide to a spike jump |
| 17 | Icicle Caves | Icicles fall when you run under them (don't stop!), trolls that shake them loose, a frozen wall-jump shaft, bats over ice spikes |
| 18 | The Frozen Lake | Thin ice cracks over a freezing lake, witches to bounce on over the water, stepping stones, an ice slide to a soul vent |
| 19 | Frozen Gates | Keys hidden in the ice open frozen gates, vanishing ice blocks you only see from far away, shades on the ice |
| 20 | Frostfang | **Boss**: **Frostfang the Ice Dragon** breathes fans of ice shards, drops icicles on blue marks, slams his tail (shockwaves) and dives from the roof. At 3 hearts he gets angry: a blizzard that blows you back with snowballs (jump the low ones, stay under the high ones). After every round he freezes himself solid: jump on him then! 6 hits |

The Shadow Realm is all purple and black, and **so dark** you only see about two blocks round the
skull. Glowing things shine through the dark: gems (follow them!), lanterns, portals, fire and enemies'
eyes. **Shadow lamps** start as a tiny ember: touch one and it lights up the dark round it for the
rest of the level. **Shades** are little shadows with red eyes that float after you through walls,
but they won't come into lamplight. Stomp them to pop them.

At the end waits **the Phantom Rider** (an idea from elias): a red rider on a black ghost horse with
a burning mane, holding a glowing green lightsaber. His saber lights up his arena a bit while he fights.
He slashes **saber waves** along the floor (jump them), **throws his saber** (it comes back high, so
don't jump into it), **vanishes** into the dark and strikes down on a red mark under you (move!), and
**charges** across the arena (double jump over him). When his horse crashes into the wall it throws
him off: he sits dazed on the floor, and that's the only time jumping on him hurts him. 6 hits; at 3
he gets **furious**: faster, two waves become three (the middle one high: stay down), two vanishing
strikes, a charge back and forth, and **ghost horses** galloping across (a flying one to stay under).

Deeper in waits **the Skeleton Commander** (an idea from elias), and in the dark his soldiers glow in
weird colours: green, pink, cyan, orange, violet and yellow skeletons and skeleton guards. He's a big
armoured skeleton with a red plume, a bone sword and a round shield, and his glowing eyes light up his
arena a little. He blows his **war horn** (skeletons climb out of the ground and walk at you), plants
his sword to raise **two guards**, shouts **"ARCHERS!"** (red marks on the floor, then bone arrows rain
down on them: stand between the marks), stabs the floor so a **line of bone spikes** bursts up towards
you (jump it), and every round ends with a **shield charge** (jump over him). When he crashes into the
wall he sits down dizzy: that's the only time jumping on him hurts him (his helmet bounces you off any
other time). A hit clears his soldiers away. 6 hits; at 3 he gets **furious**: faster, more soldiers,
two volleys, two spike lines, and a charge across, back and across again before he crashes.

Past the army lie **the dead woods** (theme `deadwood`): bare black trees, red sap instead of goo,
falling red leaves, and faces in the far-off trees. At the end grows **the Whispering Willow** (elias's
design): a giant leafless willow with maniacal orange eyes and a jagged grin. She can't be hurt while
she attacks: every **5 attacks** she has to **syphon souls** out of the ground (she bends down, her
eyes go dim and souls fly into her mouth), and that's the only time jumping on her hurts her.
Her attacks: **Uproot** (a strained face, then roots burst out of the floor and both walls),
**Leaf Pit** (piles of autumn leaves on the floor: step on one and you fall in), **Tree Jump** (she
stands up on her roots and jumps at you), **Sap Spit** (a long fat stream of sap that kills; where it
lands it leaves sticky sap for 4 s that glues you for 3 s and slows you by half) and **Leaf Spin** (red
tornadoes of leaves that burst into leaves when they hit). At 3 hearts she's **fertilized** and turns
red with a red and yellow face: **Vine Cling** (a red vine coils like a snake and strikes; if it grabs
you it reels you into her mouth, unless you press the buttons shown in order: one wrong press and you
get a new set), **Terror** (she screams and a red wave runs along the floor: if it hits you a giant red
smile jumps at the screen and your skin powers, team skin abilities and pets are off for 8 s; close to
her the scream pushes you back too), **Poison Ivy** (4 razor leaves: a hit kills, and near them you're
70% slower), **Fertilize** (she gets faster and her syphon gets shorter, up to 3 times) and
**Whispering Spores** (spores that drift after you and burst into red smoke after 5 s, swapping LEFT
and RIGHT: jump on them to pop them).

Past the woods the Shadow Realm freezes over: **the black ice** (theme `blackice`), a frozen black lake
and icicle caves under green and blue lights in the sky. On ice you can't jump or turn (slide to the
end first), thin ice cracks under you, and icicles drop when you run under them. In a cave at the end
sleeps **Frostfang the Ice Dragon** (Claude's design): a big pale-blue dragon with ice crystals down
his back and glowing cyan eyes. He breathes **fans of ice shards** (slip through the gaps), roars until
**icicles** crash down on blue marks, turns round and **slams his tail** (shockwaves both ways), and
**flies up under the roof** to follow you and dive (move!). After every round his own frost catches up
with him and he **freezes solid** in a block of ice: that's the only time jumping on him hurts him (his
icy back bounces you off any other time). 6 hits; at 3 he gets **angry** (purple eyes): faster, more
icicles, three tail slams, two dives, and a **blizzard** that blows you away from him with snowballs.

### THE HORDE (GAMEMODE on the title screen)

**GAMEMODE** has five choices: **CLASSIC** (the levels, the same as PLAY), **THE HORDE**, **MULTIPLAYER**, **IRON HEART** (a boss rush) and **SPEEDRUN**.
In THE HORDE you're in one graveyard arena ([`levels/horde.txt`](levels/horde.txt)) and skeletons
climb out of the ground in waves, with zombies too from wave 2 (they throw their heads, and turn
skeletons into zombies) and gremlins from wave 3 (they pop up under you: jump on them). They walk after you, drop off ledges and hop up after you. In THE HORDE a
stomped zombie stays down. Stomp (or slam, or burn) them all to clear the wave: each wave you clear
puts gems in your gem bag, **15 for wave 1** and 10 more for each wave after that (305 for wave 30).
You have 3 lives, and clearing a wave gives one back too. Each wave has more of them, and they get faster. Your best
number of kills is saved and shown on the GAMEMODE screen. The waves are in
[`scripts/horde.gd`](scripts/horde.gd) (`KINDS` lists what the horde is made of).

### IRON HEART (GAMEMODE on the title screen)

A boss rush. Pick which worlds' bosses you want (each world is in only if you've got to one of its
bosses), then fight them back to back on one clock: you start inside each boss's arena (no level
to run through, no Reaper chase, no cages), and beating it takes you straight to the next one. You
have **one life**: die and the rush is over, so you start again from the first boss. Finishing puts
**25 gems per boss** in your gem bag, and your best time is saved for each pick of worlds. The level
side is in [`scripts/iron_heart.gd`](scripts/iron_heart.gd).

### SPEEDRUN (GAMEMODE on the title screen)

The normal levels (the ones you've unlocked) against the clock. A big timer with hundredths sits at
the bottom of the screen, and a see-through **ghost** of your fastest speedrun on that level runs
beside you (it's recorded against the level clock, so it always lines up). Every lantern shows a
split: green if you're ahead of your ghost, red if you're behind. Your time gets a **medal**:
bronze (1.5× the level's S time), silver (1.25×), gold (the S time) or **SKULL** (0.9×), and each
medal puts gems in the bag the first time you win it (5, 10, 15, 25). R starts the level again.
Speedrun times and ghosts are saved by level file (`user://ghosts/`), so new levels never mix
them up. The level side is in [`scripts/speedrun.gd`](scripts/speedrun.gd).

### DAILY CHALLENGE (top left of the title screen)

A brand new level every day, the same for everyone on that date. The game builds it from the pieces
in [`levels/daily/chunks.txt`](levels/daily/chunks.txt) (easy, then medium, then hard, with two
checkpoints), and the date picks the pieces, the theme, the enemies and the name. Your fastest time
goes on the board of the day's fastest players (over the same free online servers as FRIENDS), next
to yesterday's champion. The first finish each day puts your soul gems and your rank's gems in the
bag; after that you can keep playing to beat your time. After changing the pieces, run
`python3 tools/daily_check.py --write` (it checks every piece and works out its par time).

### MULTIPLAYER (GAMEMODE on the title screen)

Pick a username (saved; **CHANGE NAME** to change it), then **HOST A GAME** or **JOIN A GAME**.
The host gets a 6-number **PIN** and taps the levels for the race (in order, from the levels they've
unlocked). Friends type the PIN (there's a number pad for phones) and wait in the lobby (up to 8
players). When the host presses **START RACE**, everyone plays the first level; the exit portal takes you
straight to the next one. You see the other skulls in your level with their names and skins, and a
scoreboard. Land on another skull to **stomp** it: it loses a life and goes back to its lantern
(a skull that just came back blinks and can't be stomped). The first skull through the last exit wins.
Races don't give gems or unlock levels. Enemies aren't shared: everyone has their own copy of each level.

**CO-OP** (the host picks RACE or CO-OP in the lobby): the same levels, played as a team. Landing on a
friend gives you a big boost (about 5 tiles) instead of a stomp. A skull that dies turns into a **bubble**
it can float about (through walls); a friend touching the bubble brings it back right where the friend is,
with nothing in the level reset. If nobody comes within 15 seconds, or the whole team is in bubbles, you go
back to your lantern. A boss beaten by anyone is beaten for everyone (the exit opens). Reaching the exit
says you made it, and you can still run about to help; the next level starts once the whole team is there.
The pause menu's **GO TO A FRIEND** warps you to a friend who's still on the way, so nobody gets stuck.

How it connects ([`scripts/net.gd`](scripts/net.gd), [`scripts/mqtt_peer.gd`](scripts/mqtt_peer.gd)):
the game is a static website, so the players' games talk through a free public **MQTT** server
(broker.emqx.io, or broker.hivemq.com if that one can't be reached) over a secure WebSocket. No account
or server is needed, and it works on any network. The PIN names the game's topics on that server. If
both servers are down, nobody can start or join a game. `MqttPeer.BROKERS` can point at your own broker.

### The level editor (CREATE on the title screen)

**CREATE** opens **MY LEVELS**: make a **NEW LEVEL**, or **PLAY**, **EDIT** or **DELETE** one you
made. In the editor, pick something from the palette at the bottom (tabs **BLOCKS**, **DANGER**,
**ENEMIES**, **STUFF** and **BOSSES**) and drag it into the level, or keep the button pressed and
paint with it. Drag things that are already in the level to move them, or drop them back on the
palette to throw them away. **ERASE** rubs things out, **MOVE** slides the view (so does the right
mouse button, the arrow keys or WASD), the mouse wheel or **- / +** zoom, and **UNDO** / **REDO**
(Ctrl+Z / Ctrl+Y) fix mistakes. Tap a sign to write on it. **SETTINGS** has the name, the world,
the powers, the height and a message for the start. Press **PLAY** at the top to try your level.
Your levels are saved as you build them, as text files in the same format as the game's levels
(in Godot's `user://my_levels/` folder). Gems in your own levels don't go in the gem bag.
The editor is [`scripts/ui/editor.gd`](scripts/ui/editor.gd); its palette and pictures are in
[`scripts/ui/editor_icons.gd`](scripts/ui/editor_icons.gd).

**LEVEL SHARE**: press **SHARE** next to one of your levels to get a 6-letter code (press it again
after you change the level to send the new version under the same code). Friends type the code in
**LEVEL SHARE** (the button at the bottom of MY LEVELS) to play it, and can **LIKE** it. Every week
the owner picks a **TOP LEVEL** that every player sees there. There's no way to browse strangers'
levels: only a code you were given, or the TOP LEVEL. It runs over the same public servers as
FRIENDS chat ([`scripts/level_share.gd`](scripts/level_share.gd)).

## Editing the game

* **Title-screen text**: change `GAME_TITLE`, `TAGLINE` and `DESCRIPTION` at the top
  of [`scripts/config.gd`](scripts/config.gd).
* **Colours**: also in `scripts/config.gd`, both the menu colours and the per-level themes.
* **Levels**: the levels are plain text files in [`levels/`](levels/). Read
  [`levels/README.md`](levels/README.md) to learn how to make new ones. To add
  level 16, create `levels/level_16.txt` and it shows up in the game automatically.
* **Controls**: `_setup_input()` in `scripts/game.gd`.
* **Secret codes**: on the title screen, press **CODE** and type a secret code (or just type it
  on the title screen) to unlock every level and get a "code score" on every level. Your real
  best times are kept too: the **SCORES: REAL / CODE** button on the level menu switches
  between them. The codes are kept secret: `scripts/game.gd` only stores their SHA-256
  hashes (`CODES`).
* **Daily spin**: the **DAILY SPIN** button (top right of the title screen) turns a prize wheel
  once a day (by the player's own clock): 10 to 100 gems, or (3% of spins) a free pack.
  The slices and chances are `Game.WHEEL`; on average it's about 45 gems a day.
* **Battle Pass**: the **BATTLE PASS** button (top left of the title screen) is a free reward
  track that changes every month (by the player's own clock). Playing earns stars (levels, with
  more for better ranks and a bonus for the first level of the day; the daily spin, HORDE waves,
  IRON HEART and races); every 75 stars opens one of 20 rewards: 850 gems in all, a free skin
  pack, a free pet pack, and two skins you can only get from that month's pass (24 in all, one
  pair per month). Unclaimed rewards are given when the month ends. `scripts/battle_pass.gd`.
* **Friends**: the **FRIENDS** button (top right of the title screen) shows your friend code;
  add friends by theirs, and chat once they say yes (friends only: strangers can only send a
  request; MUTE and BLOCK). New messages slide down at the top of the screen like a phone's text
  banner, even in levels. The owner's messages (gold, with OWNER) are signed, so nobody can fake them;
  the owner can also send an **OWNER MESSAGE** to every player. `scripts/chat.gd`.
* **Clans**: the **CLANS** button (top right, under IDEAS) lets you make a clan (pick two words,
  a colour and an icon: names are never typed) or join one with its 6-letter clan code. Every gem
  you win in levels, THE HORDE and IRON HEART is a point for your clan. Weeks start on Monday; the
  clan with the most points last week wears the crown (on its badge, the title button, and next to
  its players' names in MULTIPLAYER). `scripts/clans.gd`, over the same MQTT servers as chat.
* **Achievements**: the **ACHIEVEMENTS** button (top left of the title screen) opens a tree of
  achievements (first level, first boss, 5 bosses, S ranks, skins, packs, pets, spins, THE HORDE,
  multiplayer, making a level...). Each one's gems are claimed on that screen once it's done.
  The list is `scripts/achievements.gd`; the counters are in `Game` (`stats`, `achievement_value`).
* **Skins**: every gem you carry into an exit portal goes in your gem bag, and the **SHOP**
  on the title screen spends them on skull skins. **Make your own** (500,000 gems) opens the
  skull maker: pick the skull colour, eyes, hat and magic. The **SEASONAL** tab has Christmas
  and New Year's skins (Firework, Midnight and Confetti). The **PACKS** tab sells packs (the Medieval Pack, The Skullsons, the Meme Pack, the Space Pack, the Robot Pack, the Dino Pack and the Video Game Pack) that
  give a random pixel-art skin, each with its own chance (Common to Legendary); a skin you already
  have gives back half the price. Legendary skins have a power with a 15-second cooldown: the
  Dragon breathes fire (**C**, or the fire button on phones) that beats an enemy like a stomp,
  and the donut rolls up walls (hold **UP** at a wall). Pepe the Frog (the Meme Pack's legendary)
  can triple jump on every level that has the double jump. The Ultimate Alien (Space Pack) calls a UFO
  that blasts away every enemy near you (**C**), Gigatron (Robot Pack) flies with a jetpack for 3 seconds
  (**C**, then hold **JUMP**), the Velociraptor (Dino Pack) clicks its claws (**C**) to show hidden magma,
  fake walls and vanishing blocks for 8 seconds, and the Dino Pack's epic T. Rex does a tail spin (**C**). Skullrun, the Video Game Pack's legendary,
  uses Soul Rush (**C**): 6 seconds of running 1.5× as fast while soul gems within 10 tiles fly to him. The **BOUGHT** tab shows every skin you own, so seasonal skins
  stay yours after their season ends. The skins, their prices, seasons and the maker's choices are in
  [`scripts/skins.gd`](scripts/skins.gd). Some secret codes fill the gem bag instead
  (once per save; `GEM_CODES` in `scripts/game.gd`, also kept only as hashes).
* **Pets**: the shop's **PETS** tab. Open the Pet Pack (300 gems) to get a random pet, then pay its
  price to activate it; one pet comes with you (not in races). Common to Rare pets give a tiny boost;
  the Legendary Sheep (toxic wool, eats enemies, 50 health) and Robot (eye lasers, 35% overheat
  lightning, 25 health) can be beaten (revive them in the shop) and run off from bosses; the Epic
  Angel Soldier gives 5 extra lives in THE HORDE. The Mythic Giant Dinosaur and Shapeshifter are for
  admins only (players with a team skin) and help with bosses. Pets are in
  [`scripts/pets.gd`](scripts/pets.gd), their art in `scripts/pet_art.gd`, what they do in
  `scripts/objects/pet.gd`.
* **How the skull moves** (speed, jump height, dash): the constants at the top of `scripts/player.gd`.

## Project layout

```
project.godot          Godot project settings
scenes/                title screen, level select, skin shop, level, level editor, my levels
scripts/config.gd      ← text and colours you'll want to edit
scripts/game.gd        progress, saving, scene changes, controls
scripts/level.gd       builds a level from its text file
scripts/player.gd      the skull
scripts/skins.gd       skull skins: the shop list, hats, and their drawing code
scripts/pixel_skins.gd the pixel-art pack skins (Medieval, Skullsons, Meme, Space, Robot, Dino)
scripts/objects/       gems, checkpoints, enemies, platforms, hazards…
scripts/ui/            menus and the in-game HUD
levels/                level_01.txt … level_75.txt, and horde.txt (THE HORDE's arena)
scripts/horde.gd       THE HORDE game mode: waves, kills, lives
scripts/iron_heart.gd  IRON HEART game mode: the boss rush (one life, one clock)
scripts/speedrun.gd    SPEEDRUN game mode: the big timer, ghost replays, splits, medals
scripts/daily.gd       DAILY CHALLENGE: builds the day's level from levels/daily/, the board of fastest times
scripts/net.gd         MULTIPLAYER: hosting/joining by PIN (WebRTC), the lobby, the race
scripts/chat.gd        FRIENDS chat: friend codes, requests, messages, signed owner messages (MQTT)
scripts/clans.gd       CLANS: making/joining clans, weekly points, the crown (rides on chat's MQTT)
scripts/race.gd        MULTIPLAYER in a level: other skulls, stomping them, scoreboard, winner; CO-OP bubbles and rescues
assets/fonts/          Creepster (title) and Rubik (text), both free OFL fonts
```

All graphics and sounds are drawn or generated in code, so the game has no image or audio files.

## Exporting

The project already has a **Web** export preset (`export_presets.cfg`) that includes
the level files. If you add another preset (for example Windows), open its
**Resources** tab and enter `levels/*.txt` in "Filters to export non-resource files",
otherwise the levels are left out of the exported game.

## More ideas for later levels

* **The Reaper chase**: the Grim Reaper slowly sweeps in from the left, so you can't dawdle.
* **Collapsing floors** that crumble one after another behind you as you run.
* **More bosses** every 10 levels (the Bone King's code in `scripts/objects/bone_king.gd` is a good starting point).
* **Swamps** that slow you down, and **switches** that flip platforms on and off.
* **Music**: a spooky chiptune loop per theme.
