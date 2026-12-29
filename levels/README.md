# Making SKULLRUN levels

(Just want to build a level to play? Press **CREATE** on the title screen: the level editor lets
you drag things into a level and play it straight away. It saves your levels in this same format.)

Every level is a plain text file in this folder. The game finds them on its own:
any file named `level_XX.txt` becomes a level, in number order. So to add
level 16, copy `level_15.txt` to `level_16.txt` and start editing (`level_10` and `level_20` are boss levels, so don't copy those). Use two digits
(`level_06`, `level_42`) and then three from 100 (`level_100`): the game sorts them by number.

## File layout

```
name: Moonlit Graveyard          <- shown on the level menu and HUD
theme: graveyard                 <- crypt, graveyard, bonecaves, forge, tower,
                                    frost, wells, ossuary, throne, abyss, keep,
                                    bog, cauldron, circus, serpent, olive,
                                    cave, hollow, plains, castle, dungeon,
                                    sewer, nest, clockwork, void, glitch,
                                    stage, lunar, space, shadow, deadwood
                                    or blackice
about: Double jump, skeletons     <- short description for the website's level list
abilities: jump double           <- any of: jump double dash wall slam (leave it out for all of them)
gravity: 0.6                     <- optional: how strong gravity is (1 = normal; the moon levels use 0.5-0.7,
                                    so every jump floats higher)
s_time: 45.5                     <- seconds for an S rank (tools/s_times.py works it out: run it after changing the map)
banner: NEW POWER: DOUBLE JUMP!  <- optional message shown at the start
guide: griselda                  <- optional: Griselda follows the skull and says each sign's words instead of a sign (moon levels)
guide_intro: Line one|Line two   <- optional, with guide: she flies in and says these when the skull first lands
sign1: Text for sign 1\nUse \n for a new line
sign2: ...
---                              <- everything below this line is the map
; a line starting with ; is a comment
........................................
.P...1..........o.o.o...................
########################################
########################################

........................................   <- a blank line starts a new block,
....................................E...      which is placed to the RIGHT of
########################################      the previous one
```

Blocks let you build a long level in readable pieces. They can be any width,
and different heights are fine too: shorter blocks get empty sky added on top so
that their bottoms line up.

## Map key

| Char | What it is |
|------|------------|
| `.`  | empty air (spaces work too) |
| `#`  | solid ground |
| `-`  | wooden ledge: you can jump up through it and stand on top |
| `X`  | crumbling block: falls apart shortly after you stand on it, then grows back |
| `I`  | ice: solid like ground, but on it you can't jump, dash or turn — you slide until you're off it. You can't wall jump off icy walls either |
| `^`  | spikes (deadly) |
| `v`  | hanging spikes, pointing down from a ceiling (deadly) |
| `H`  | cracked block: solid, but a ground slam smashes through it (and keeps going through a stack of them) |
| `:`  | reverse-gravity zone: fill an area with `:` and the skull falls UP inside it. One zone covers the bounding box of each connected patch of `:`, so gems or enemies inside are fine. Always let a zone touch a ceiling (`#` right above its top row), otherwise the skull bobs at the zone's top edge. Wooden ledges `-` don't hold you upside down, and checkpoints shouldn't go inside a zone |
| `~`  | lava / acid (deadly; colour comes from the theme) |
| `o`  | soul gem (collectible) |
| `P`  | player start (one per level) |
| `E`  | exit portal (one per level) |
| `C`  | checkpoint lantern |
| `G`  | ghost: floats 3 tiles left and right; can't be stomped |
| `B`  | bat: flies about 2.5 tiles up and down |
| `S`  | skeleton: walks back and forth; stomp it from above |
| `T`  | skull spitter: a totem that spits fireballs along its row when you're within 14 tiles. Jump the fireballs; stomp it or slam near it to smash it. Fireballs stop at walls, so a 1-tile post shields a checkpoint |
| `R`  | wraith: wakes up when you come within ~7 tiles and drifts after you, straight through walls. Slower than you, can't be stomped, goes home if you get 12 tiles away or respawn. Keep it 12+ tiles from checkpoints |
| `J`  | jump pad: launches you about 8 tiles up |
| `W`  | soul vent: a column of purple wind that lifts you up to 10 tiles (until it hits a ceiling). Riding it refills your double jump and dash. Put one at the very bottom of a pit to catch falling players |
| `K`  | the Bone King boss (one per level). The exit `E` stays hidden until he's defeated. Give him a flat arena with a wall at each end — he gets dizzy when he charges into a wall, and that's the only time a stomp hurts him |
| `L`  | Mortis the Lich boss (one boss per level). Put him on the floor of an arena with a wall at each end (the arena is the space between those walls). He floats around casting spells, then sinks to the floor, drained, for you to stomp. The exit `E` stays hidden until he's defeated |
| `A`  | Alethea the Happy Clown boss (one boss per level). Put her on the floor of an arena with a wall at each end, at least 30 tiles wide. She juggles, throws pies along the floor, hops with shockwaves and charges on her unicycle; she's dizzy after a charge hits a wall. 5 hits, and at 3 she goes crazy with new moves. The exit `E` stays hidden until she's defeated |
| `a`–`h` | warp portals. Put exactly two of the same letter in a level: walking (or jumping) into one pops you out of the other, still moving the way you were going. Each letter has its own colour. A portal can float in the air too |
| `F`  | flame jet: a grate that blasts fire every 3 seconds (it glows just before). On a floor it fires up, under a ceiling it fires down. The fire is 9 tiles tall (too tall to double jump over) or stops at the first solid tile. A row like `FF` is one wide jet. Every jet in a level fires at the same time, so leave a safe spot to wait between jets |
| `Y`, `Z` | the Reaper's chase: once you pass the `Y` column the Reaper appears behind you and chases you (a bit slower than you run, straight through walls). At the `Z` column he teleports next to you, says his piece about the level's boss, and leaves. Only run-forward obstacles in between, since you can't stop for long |
| `Q`  | witch: hovers on her broom and throws smiley-face potions that explode where they land (aimed at where you are, so they miss if you keep moving). Stomp her, or slam near her: stomping bounces you up and gives back your double jump, so a witch over a pit makes a trampoline. Stomped witches come back when you respawn. Leave two empty rows between her and the ground so the skull can walk underneath (and jump onto her), and keep her 13+ tiles from checkpoints and away from spots where players must wait |
| `>` `<` | cannon: touch it and it shoots you out, `>` up-right and `<` up-left. A shot goes about 7–8 tiles up and lands about 17 tiles away at the same height (about 20 if you hold forward, about 9 if you push back), and you land with your double jump and dash ready. Give the landing spot plenty of room |
| `D`  | skeleton guard: stands still, turns to face you and stabs his spear about 3 tiles out at skull height. Takes two stomps (a slam close by counts as one); after the first he holds his spear up for a moment, so don't stomp again straight away. Put him on the row above the ground |
| `N`  | evil snake: slithers back and forth (turning at walls and ledges). When you're close in front of it, it rears up and hisses, then lunges about 5 tiles. Stomp it while it slithers (not while it's rearing up) |
| `U`  | olive: waddles slowly back and forth; when you're close in front of it, it hops in surprise, then charges until it bumps into something. One stomp squishes it |
| `%`  | fake wall: looks exactly like `#`, but you (and snakes) can walk or fall straight through it. The blocks near the skull turn see-through while it's inside. A gem or snake in a row of fake blocks (like `%%o%%`, with `%` at both ends) is hidden too. Build secret rooms, hidden tunnels and fake floors with it, but never hide a snake where the player can't see it coming |
| `*`  | invisible block: solid like `#`, but it's never drawn, not even up close. For secret stairs nobody can see |
| `m`  | hidden magma: looks exactly like `#` until the skull comes within about 6 tiles, then glows (fully at 3 tiles). Touching it kills straight away. It's solid, so skeletons can walk on it. Keep patches 3 wide or less where players have to jump them |
| `M`  | moving platform (left/right). A row like `MMM` is one 3-wide platform; it moves 4 tiles right and back |
| `V`  | moving platform (up/down). Moves 4 tiles up from where you draw it, and back |
| `t`  | cave troll: a big troll that stomps back and forth (turning at walls and ledges) and thumps the ground with his club when you're in front of him, sending a rumble along the floor both ways (jump it). He's too big to squish: landing on his head bounces you about 5 tiles up and gives back your double jump, so he makes a trampoline. A falling stalactite on his head knocks him out (he gets back up when you respawn), and his thump shakes loose any stalactite right over him (so put rocks no more than 3 tiles apart over his path). Fence him in with 1-tile posts like skeletons |
| `!`  | falling stalactite: put it in the cell right under a ceiling. When the skull passes under it, it shakes for half a second and drops (deadly while falling), smashes on the ground, and grows back 3 seconds later. Running under is safe, stopping isn't, so keep them away from spots where players must wait (flame jets, moving platforms, guards) and from checkpoints |
| `r`  | the Reaper's own fight (level 40). Put him on the floor of an arena with a wall at each end and plenty of room above (he flings the skull up and away). He can't be hurt: survive 30 seconds and he throws the skull to the boss of the level, landing high over the left side of the boss's arena. So use him together with `O`, and make his arena's walls too tall to climb back out |
| `O`  | Jett the Scarecrow boss (one boss per level). Put him on the floor of an arena with a wall at each end, at least 30 tiles wide, with the ceiling about 11 tiles up (he leaps high, and when he's crazy rocks fall from that ceiling). He throws a sickle that comes back high, summons witches, hops at you and leaps to plunge his pole into the ground; it gets stuck, and that's the only time a stomp hurts him. 5 hits, and at 3 he goes crazy. The exit `E` stays hidden until he's defeated |
| `k`  | skeleton horse rider: the horse trots back and forth (turning at walls and ledges, and turning round if you sneak up behind it). When you're close in front, the rider lifts his flaming sword, then swings it down in front of the horse (about 2 tiles past its head). Jump on the horse's head to knock it out: the rider falls off and walks on as a normal skeleton `S`. Landing on the rider's back just bounces you up. It's too big for a ground slam. Needs 3 empty rows above the ground and room to turn, so fence it in with 1-tile posts. Riders don't come back when you respawn |
| `?`  | vanishing block: solid like `#`, and easy to see from far away (a ghostly glowing block), but it fades away when the skull comes within about 9 tiles and is gone completely within 5. So players see a path from a distance, remember it... and jump onto blocks they can't see any more. The block under the skull shimmers a little. Skeletons and other walkers can walk on it, and you can wall jump off it. Show the way with gems over the first blocks, and let players look at a path from at least 9 tiles away before they have to cross it |
| `=`  | cloud: solid like `#`, drawn as a fluffy white cloud (Alexandra's arena in the sky) |
| `q`  | a baby unicorn locked in a cage (level 50's cutscene). Put the cages on the floor of a hall, about 4 tiles apart, with at least 9 tiles of floor to the right of the last one (Alexandra lands there). When the skull comes within 7 tiles of the first cage, it walks up and sets that baby free... and Alexandra bursts in |
| `u`  | Alexandra the Unicorn boss (one boss per level). Put her on the floor of an arena with a wall at each end, at least 30 tiles wide and 8+ tiles tall (her rainbow rain comes from 7 tiles up). Her main attack is zooming across the arena (jump over her); after her last zoom she's dizzy, and that's the only time a stomp hurts her. With cages `q` in the level, the fight only starts after the cage cutscene, which zaps the skull into her arena, so the arena can be cut off from the rest of the level (level 50 puts it in the clouds, with `=` walls). The exit `E` stays hidden until she's won over |
| `&`  | Griselda, the witch who puts up the hint signs (end of level 38). Put her just right of a sign. When the skull comes close she tells her story (the skull waits, JUMP skips a line) and flies off |
| `+`  | key: it floats in its hiding place until the skull touches it, then it follows the skull around. A double jump or a dash (or the donut's roll) makes the skull drop it, and it floats back home (it goes home when the skull dies too). So the way from a key to its door must work with plain jumps (plan for 3 tiles up and 4 across), wall jumps, jump pads, soul vents, cannons, warps and moving platforms. Hide keys behind fake walls `%` (like `%%+%%`, it's covered just like a gem), under cracked blocks, up shafts... Any key opens any locked door |
| `[`  | locked door: put it on the row above the ground. Touch it while carrying a key: the skull stops, the key flies into the padlock, the door swings open and the skull goes through to its `]`. From then on the pair works like warp portals, both ways, and stays open even after the skull dies. The first `[` from the left leads to the first `]` from the left, and so on (each pair gets its own colour) |
| `]`  | where a locked door leads: a door with no lock (it opens when its `[` is unlocked). Usually the start of the next part, behind a wall too tall to climb |
| `z`  | zombie: walks back and forth as fast as a skeleton (turning at walls and ledges, and turning round if the skull stays close behind it). When the skull is in front of it (within 8 tiles, and less than 4 rows up or down), it pulls off its head and throws it, quick and nearly flat, at where the skull is right now. The head splats on walls and the ground, hurts the skull, and turns any skeleton, guard, snake, olive or horse rider it hits into a zombie. One stomp (or a slam nearby) knocks it down, but it climbs back out of the ground where it stood 3 to 5 seconds later. A 1-tile post doesn't always stop a head: keep zombies 9+ tiles from checkpoints, or put a 2-high wall between them |
| `i`  | gremlin: a small sneaky thing you can only see when the skull is close (it fades in from about 5 tiles). It scurries back and forth (turning at walls and ledges); when the skull comes within about 7 tiles it digs into the ground, and a moment later a crack opens right under the skull (on the ground or a ledge up to 6 tiles below it, never in spikes or lava), shakes for most of a second, and the gremlin pops up out of it (about 2.5 tiles). Then it stands there giggling. The crack stays where the skull was, so moving is the way to dodge it. Jump on its head to knock it out for good (a slam close by works too), but not while it's flying up out of its crack: that's when it hurts. A dash drops a carried key, so on a key route jump on gremlins or dodge them. It can pop up anywhere near the skull, so keep gremlins 9+ tiles from checkpoints, and don't put them where players must stand still |
| `n`  | Ben the Zombie boss (one boss per level). Put him on the floor of an arena with a wall at each end, at least 30 tiles wide with 9+ tiles of room above (his belly flop goes high). He snores until the skull comes in, then belly flops (shockwaves), calls up gremlins and throws his own head, which bounces along the floor. While his head is off, his body stumbles about: that's the only time a stomp hurts him. 6 hits, and at 3 he gets angry. The exit `E` stays hidden until he's defeated |
| `w`  | rubber duck: a giant yellow duck floating on lava/sludge `~` (put it in the row right above the `~`; it's 3 tiles wide, centred on its cell). It bobs there until the skull lands on its back, then the current carries it to the right, slower than you run. When it bumps into something (ground in the `~` row, or anything solid in its own row) it wobbles and SINKS, so hop off first! It pops back up at home a few seconds later, and every duck goes home when you respawn. Its back is a little lower than the ground beside the sludge, so make the shore where you get on one tile higher than the `~` (you step down onto it). Blocks in the row above the duck's row knock the skull off, so they make low bridges to hop over (the duck ducks its head under them); a ceiling of spikes `v` 5 rows above the `~` means "only small hops". To get from duck to duck, end one ride at a wall and put the next duck right behind it (level 60) |
| `s`  | spider: runs straight up and down its column, right through walls and ledges, much faster than a bat (about 11 tiles a second). Its track is the whole column: from the floor at the bottom (above the lowest ground) to the ceiling at the top (under the top ground, or the top of the map if there's none). At each end it stops for half a second and flips over, then shoots off again. Touching it kills; it can't be stomped, slammed or burned. It starts where you draw it, heading for the farther end, so put spiders at different heights to give them different timing. A spider's column is a gate to run past, so keep spiders off checkpoints and spots where players must wait, and 3+ tiles apart sideways |
| `x`  | sticky web: not solid, but while the skull is in it (and for a moment after) it moves at a quarter of its speed, jumps lower and can't dash. A 2-tall web on the floor is something to jump over; a row of webs under a low roof means "small hops only"; a web right before a gap means "don't walk into it, or you can't dash across" |
| `0`  | spider egg: sits on the ground. When the skull comes within 5 tiles it starts to wobble, and 2 seconds later a black widow hatches out of it. Jump on it (or slam close by) to pop it first. Eggs come back (and their widows go) when the skull respawns. Put eggs about 3 tiles apart so players can bounce from one to the next |
| `y`  | black widow: a small black spider that sleeps until the skull comes within 8 tiles, then runs after it (190 px/s: faster than any walker, a bit slower than the skull), climbing straight up walls in its way, and gives up when the skull is 16 tiles away. Touching it kills; landing on it just bounces you off. A ground slam close by flips it over (harmless for a moment), and a second slam beats it. Widows go back home when the skull respawns. A 1-tile post doesn't stop them, so keep them 9+ tiles from checkpoints |
| `j`  | King Goliath of the Nest, the giant spider king (one boss per level). Put him on the floor of an arena with a wall at each end, at least 30 tiles wide, with the ceiling 11-12 tiles up: he waits up there, and climbs back up to lay eggs. He webs and spits, and at 3 hits left goes into NEST MODE (eggs, a brain beam, a silk cage and a fang smash). After every three attacks he crouches to refill his silk: that's the only time jumping on him hurts him. 5 hits. The exit `E` stays hidden until he's defeated |
| `/`  | lever: run into it to swap the red and blue blocks (every lever swaps all of them, and they all point the same way). It flips once each time the skull comes in, so walk out and back in to flip it again. Its touch zone reaches half a tile above its cell, but a jump can still sail over it: put a floor lever right in front of the wall it opens, under a low roof, or on a post the skull has to land on. Put it on the row above the ground (or on a post) |
| `{`  | red block: solid at the start of the level. After a lever is touched it turns into a dotted outline you can pass through, until a lever is touched again |
| `}`  | blue block: the other way round, just a dotted outline at the start and solid after a lever. A block that turns solid while the skull is inside it waits until the skull has moved out. When the skull respawns, the blocks go back to how they were when it touched the checkpoint. Bridges of red/blue blocks are best flush with the floor (lava `~` one row lower), so you walk onto them without hopping over the lever before them |
| `l`  | cog: a spinning cog with teeth that rolls clockwise round and round the edge of the solid block it's next to (along the top, down the side, along the bottom, back up). Touching it kills; it can't be stomped, slammed or burned. Its track is the outline of all the ground joined to that block, so only put cogs next to small floating islands (a 3x1 island is a stepping stone you hop onto when the cog is underneath; a block hanging one tile over the floor is a gate you run under when the cog is up top). Draw it in the cell next to the island where it should start |
| `"`  | watcher: a floating eye with bat wings. It hovers in its spot and its eye follows the skull; when the skull is within 9 tiles (and nothing solid is in the way) the eye glows and it fires a slow shadow orb straight at it. Jump on it (or slam close by) to pop it: like a witch, that bounces you up and gives back your double jump, so a watcher over a pit is a trampoline. Popped watchers come back when you respawn. Keep them 9+ tiles from checkpoints |
| `\|`  | shadow flame: a flame jet on its side. Put it in the cell next to a wall (or post, or a column hanging from the ceiling): it shoots fire away from that wall, 9 tiles or until something solid. It fires on the same 3-second rhythm as `F`. A flame at floor level is a hurdle to jump (or wait on a post between two of them); in a shaft it's a gate to climb past when it stops |
| `p`  | William the Warp Demon (one boss per level). Put him on the floor of an arena with a wall at each end, about 32 tiles wide, with the ceiling 12+ tiles up: he hovers about 7 tiles up, and his flames, moons and sheath use the walls and ceiling. He can't be hurt; every 5 attacks he drops his effigy on the floor, and jumping on it (or slamming it) cracks it. 6 cracks (he changes at 4 and 2), then EVENT HORIZON: a black hole for 10 seconds, with its own checkpoint. The exit `E` stays hidden until he's beaten |
| `)`  | shadow lamp: a little lamp on a post (put it on the row above the ground). It starts as a tiny purple ember you can just see in the dark; touch it and it lights up about 6 tiles round it for the rest of the level (even after dying). Shades won't come into its light. In the dark Shadow Realm (theme `shadow`), put lamps before tricky jumps and spikes so players can see where to go |
| `'`  | shade: a little shadow with red eyes (in the dark you only see the eyes). When the skull comes within 7 tiles it floats after it, straight through walls (slower than you run), and gives up past 13 tiles. It won't go into a lit lamp's light. Touching it hurts; jump on it (or slam close by) to pop it, which bounces you up. Shades come back when you respawn. Keep them 9+ tiles from checkpoints, or put a lamp by the checkpoint |
| `(`  | the Phantom Rider (one boss per level, Shadow Realm). Put him on the floor of an arena with a wall at each end, about 30 tiles wide with the ceiling 9+ tiles up. He rides about and charges from wall to wall; when his horse crashes into a wall it throws him off, and that's the only time jumping on him hurts him. 6 hits, furious at 3. In a `shadow` level his saber lights up the arena while he fights. The exit `E` stays hidden until he's beaten |
| `_`  | the Skeleton Commander (one boss per level, Shadow Realm). Put him on the floor of an arena with a wall at each end, about 30 tiles wide with the ceiling 10+ tiles up. He calls up skeletons and guards (in weird colours), rains arrows on red marks, sends bone spikes along the floor and charges with his shield; when he crashes into a wall he's dizzy, and that's the only time jumping on him hurts him. 6 hits, furious at 3. The exit `E` stays hidden until he's beaten |
| `$`  | the Whispering Willow (one boss per level, Shadow Realm). Put her on the floor of an arena with a wall at each end, about 32 tiles wide with the ceiling 12 tiles up. She attacks with roots, leaf pits, sap, leaf tornadoes and jumps (red and fertilized at 3 hits: a grabbing vine, a scream, poison ivy, spores); every 5 attacks she syphons souls, and that's the only time jumping on her hurts her. 6 hits. The exit `E` stays hidden until she's beaten |
| `❄`  | Frostfang the Ice Dragon (one boss per level, Shadow Realm). Put him on the floor of an arena with a wall at each end, about 32 tiles wide with the ceiling 12 tiles up. He breathes ice shards, drops icicles on marks, slams his tail (shockwaves) and dives from the roof (angry at 3 hits: a blizzard); after every round he freezes himself solid, and that's the only time jumping on him hurts him. 6 hits. The exit `E` stays hidden until he's beaten. (A unicode character, like `☾`) |
| `@`  | horde spot (only in `horde.txt`, THE HORDE's arena): skeletons and zombies climb out of the ground here. Put it in the cell right above ground or a wooden ledge |
| `☾`  | Lunox the Moon Golem (one boss per level, level 110). Put him on the floor of an arena with a wall at each end, about 32 tiles wide with the ceiling 13 tiles up. Meteors, fist slams, leaps and a ring of rocks (angry at 3 hits: a black moon that pulls you in); after every round he sits down to recharge, and that's the only time jumping on him hurts him. 6 hits. The exit `E` stays hidden until he's beaten. (It's a unicode character: every free ASCII one is taken) |
| `✦`  | star shard (levels 111-120): a little star floating in the air. Touch it while your double jump or dash is used up and you get them back, then it fades and grows back 2 seconds later (touching it with nothing to give back leaves it there). Put stars every 5 tiles at the same height to make a path across the void: jump, double jump to the first star, then jump again at each star. (Unicode, like `☾`) |
| `☠`  | Captain Zorb the Space Pirate (one boss per level, level 120). Put him on the floor of an arena with a wall at each end, about 30 tiles wide (one screen) with the ceiling 12+ tiles up: his saucer flies about 6 tiles over the floor. Cannonballs, a zap beam, space mines and a swinging anchor (angry at 3 hits: rows of laser bolts); after every round his saucer overheats and lands, and that's the only time jumping on him hurts him. 6 hits. The exit `E` stays hidden until he's beaten |
| `1`–`9` | hint sign that shows the matching `signN:` text. (Since Griselda left at the end of level 38 there are no more signs after it, so later levels teach with their `banner:` instead. On the moon she's back: with `guide: griselda` she flies along and says the sign's words when the skull gets there, instead of a sign) |

Put things that stand on the ground (`P`, `E`, `C`, `S`, `J`, signs) in the row
directly above a `#`. Lava `~` usually goes in the top ground row, with `#` underneath it.

## The dark (theme `shadow`)

Theme `shadow` (the Shadow Realm, a separate world whose levels are in `levels/shadow/`, numbered from `level_01.txt`) is dark: only about 2 tiles round the skull are clear, and
it's black by 5. Gems, lanterns, portals, keys, lamps `)`, fire (flame jets glow, and light up when
they fire), watchers, horse riders' swords and shades' eyes glow through the dark. So mark the way
with gems (an arc of gems over every pit), put lamps before spikes and big jumps, and avoid blind
leaps: a player should always see a gem or a lamp where to go next.

## THE HORDE's arena

`horde.txt` isn't a numbered level, so it isn't on the level menu: it's the arena of THE HORDE
game mode (title screen → GAMEMODE). Skeletons, zombies and gremlins climb out of its `@` spots in waves
(`scripts/horde.gd`) and chase the skull: they drop off ledges and hop up (up to about 7 tiles)
after it. Keep it one wide room with no pits or hazards, 40+ tiles wide (wide screens show that
much), with wooden ledges no more than 3–4 tiles apart so the horde can follow you up.

## How far can the skull jump? (1 tile = 1 character)

| Move | Height | Gap it can clear |
|------|--------|------------------|
| Jump | about 4 tiles (plan for 3) | 4 tiles |
| Jump + double jump | about 7 tiles (plan for 6) | 6–7 tiles |
| Jump + double jump + dash | about 7 tiles | 9–10 tiles |
| Jump pad | about 8 tiles | n/a |
| Wall jump | climb any height between two stone walls 3–6 tiles apart | n/a |
| Ground slam | drills down through any number of cracked `H` blocks | n/a |

A single wall can't be climbed by itself: you can't kick off the same side twice in a
row without landing, and a kick off a lone wall uses up your double jump (or is only a
small hop if that's already gone), so one wall never gets you higher than a double jump.
Kicking back and forth between two walls gives your double jump and dash back, so a
wall-jump climb needs two walls facing each other. Walls with any ice on them can't be grabbed. A nice way to build one: a wall hanging from the top (with a gap of
at least 3 tiles under it to walk through) and a full-height wall a few tiles to its right.

Stick to the "plan for" numbers so jumps never need to be pixel-perfect.

## Tips for a good 2–4 minute level

* Around 320–440 characters wide (8–11 blocks of 40) is a good length.
* Put a checkpoint `C` every 1–2 blocks so dying doesn't feel unfair.
* Teach one new idea per level, with a sign, before mixing it with others.
* Gems in tricky spots reward players who want to explore.
* Fall-proof retries (ground under a hard jump instead of a pit) keep things friendly.
* Keep checkpoints out of enemy paths. Skeletons walk until they hit a wall or a ledge,
  so a 1-tile post (`#` on the ground) is an easy way to fence them off.
* On ice, always leave one normal `#` tile in front of a wall, or the player gets
  stuck against the wall unable to jump.

To add a brand-new theme, copy one of the blocks in `scripts/config.gd` → `THEMES`.
