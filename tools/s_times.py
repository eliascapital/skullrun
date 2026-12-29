"""Works out each level's S time: how fast the skull finishes if it uses every
ability it has in that level as well as it can (spamming dash all the way).

python3 tools/s_times.py levels/level_12.txt [more levels...] [--write] [-v]

It reuses the skull physics from check_level.py and searches for the fastest
route from P to E (Dijkstra over the places the skull can stand), with:
  - only the level's `abilities:` (no dash in level 1, and so on),
  - running with dash spammed, jumps, double jumps, air dashes, slams,
    wall-jump climbs, warps, jump pads, soul vents and cannons,
  - keys and locked doors (no double jumps or dashes while carrying a key),
  - a fixed time for each boss fight (BOSS_TIME below, read from the bosses'
    attack timings: the shortest fight, hitting the boss at every chance).
Enemies, flame jet waits and moving platforms (treated as standing still at
both ends) are ignored, so the route is a little faster than real life.
Rubber ducks `w` are a floor in the search, so each ride adds the time the
duck's slow drift really takes (DUCK_SPEED) over running it.
HUMAN_SLACK gives a bit back for reaction time, every spider `s` adds
SPIDER_TIME (even a perfect run sometimes has to wait for one to run up) and
every cog `l` COG_TIME. Red `{` and blue `}` blocks follow the levers `/`
(check_level.py keeps track of which colour is solid).

With --write it puts the result in the level file as an `s_time:` line (the
game ranks your time against it: see Game.rank_for). Change a level's
`s_time:` by hand if it feels too easy or too hard.
"""
import heapq
import itertools
import math
import os
import re
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import check_level as cl  # noqa: E402

T = cl.T
RUN = cl.RUN
DOOR_TIME = 50  # frames: the key flies into the lock and both doors open
HUMAN_SLACK = (1.1, 1.0)  # S time = route time * 1.1 + 1 s
# Tiles a second (across plus up/down) for the parts of a level the search
# can't get through (soul vents in pits, some moving platforms): about the
# speed of the fastest routes on the levels it does finish.
FALLBACK_SPEED = 12.0
DUCK_SPEED = 130.0  # rubber_duck.gd SPEED: you can't go faster than the current
# Seconds for each spider: its column is a gate that's shut for about 0.8 s
# of every 3.8 s at floor level, so a good run waits about this long on average.
SPIDER_TIME = 0.6
# Seconds for each cog `l`: hopping onto its island or under its gate often
# means waiting for it to roll out of the way.
COG_TIME = 0.5

# Seconds for the shortest fight, from waking the boss to the exit appearing.
BOSS_TIME = {
    "K": 25.0,  # the Bone King: 3 hits, a WALK/THROW/WINDUP/CHARGE round each
    "L": 35.0,  # Mortis: 3 hits, the rounds get longer (teleports, 4 volleys)
    "A": 55.0,  # Alethea: 5 hits, RAGE at 3, crazy rounds are long
    "r": 42.0,  # the Reaper: survive 30 s, then he talks, grabs and throws you
    "O": 60.0,  # Jett: 5 hits, crazy rounds with cave-ins and double leaps
    "u": 50.0,  # Alexandra: 4 hits (the cage scene comes at 1 HP), zooms
    "n": 62.0,  # Ben the Zombie: 6 hits, a WALK/FLOP/CALL/THROW round each (shorter when angry), dodging 5 split heads
    "j": 70.0,  # King Goliath: 5 hits, each after a round of 3 attacks and the start of his refill
    "p": 140.0,  # William: 6 effigy cracks, each after 5 attacks, 2 phase changes, the dark room, a 10 s black hole
    "\\": 150.0,  # Charlotte: 6 hits, each after 5 attacks and her voice going (4 s), the frenzy speech (a test run took 150 s)
    "(": 100.0,  # the Phantom Rider: 6 hits, each after a round of 3-4 attacks and a charge (a test run took 114 s)
    "`": 130.0,  # the Edit God: 6 hits, each after a round of copied boss moves, DELETE and his crash
    "_": 90.0,  # the Skeleton Commander: 6 hits, each after a round of 4 attacks and a shield charge
    "$": 110.0,  # the Whispering Willow: 6 hits, each after 5 attacks and the start of her soul syphon
    "☾": 130.0,  # Lunox: 6 hits, one each recharge (a bot fight with a stomp at every chance took ~137 s)
    "☠": 120.0,  # Captain Zorb: 6 hits, one each time his saucer overheats and lands
    "❄": 110.0,  # Frostfang: 6 hits, one each time he freezes after a round of 4-5 attacks
}
# Bosses that move the skull somewhere else when they're done (no walking):
# the Reaper throws you to Jett's arena; Alexandra zaps you to hers.
TELEPORTS = {"r": "O", "q": "u"}


class Sim(cl.Sim):
    can_double = True
    can_dash = True
    can_wall = True

    def __init__(self, lv, x, y, vx, key_mode, flip=False):
        super().__init__(lv, x, y, vx, key_mode, flip)
        self._fix()

    def _fix(self):
        if not self.can_double:
            self.air = 0
        if not self.can_dash:
            self.dash_ready = False

    def wall_side(self, d):
        return super().wall_side(d) if self.can_wall else 0

    def step(self, inp):
        super().step(inp)
        self._fix()


def make_programs(abilities, key_mode):
    """check_level's programs, without the moves this level doesn't have,
    plus running with dash spammed."""
    out = []
    for name, d, prog in cl.programs(key_mode, cl.G < 1800.0):
        if name in ("double", "double-back") and "double" not in abilities:
            continue
        if name in ("dash", "rundash") and "dash" not in abilities:
            continue
        if name in ("slam", "dropslam") and "slam" not in abilities:
            continue
        if name == "star" and ("double" not in abilities or "dash" not in abilities):
            continue
        if name == "climb" and "wall" not in abilities:
            continue
        out.append((name, d, prog))
    if "dash" in abilities and not key_mode:
        for d in (-1, 1):
            # mash dash: a new dash as soon as the last one ends (on the ground)
            out.append(("dashrun", d, lambda f, s, d=d: (d, False, False, f % 11 == 1, False)))
            # dash spam, then a jump (and a double jump) on the way
            for tj in (12, 23):
                def p(f, s, d=d, tj=tj):
                    return (d, f == tj or f == tj + 16, tj <= f < tj + 40, f % 11 == 1 and f < tj, False)
                out.append(("dashjump", d, p))
    return out


def header(path):
    info = {}
    for line in open(path, encoding="utf-8").read().replace("\r", "").split("\n"):
        if line.strip() == "---":
            break
        if ":" in line and not line.startswith(";"):
            k, v = line.split(":", 1)
            info[k.strip().lower()] = v.strip()
    return info


def settle(lv, x, y):
    s = Sim(lv, x, y, 0, False)
    for _ in range(120):
        s.step((0, False, False, False, False))
        if s.on_floor:
            break
    return s.x, s.y


def fastest(lv, start, goals, progs, kprogs, keys=(), doors=(), verbose=False):
    """Fewest frames from start (pixels) until the skull touches a goal cell.
    keys: key cells. doors: [(locked cell, partner cell)] in pairs."""
    goals = set(goals)
    door_of = {dl: i for i, (dl, _) in enumerate(doors)}
    best = math.inf
    dist = {}
    heap = [(0, 0, start[0], start[1], frozenset(), frozenset(), False)]
    done = set()
    reached = {}
    count = 0
    order = itertools.count(1)
    while heap:
        d, _, x, y, ktaken, dopen, flip = heapq.heappop(heap)
        if d >= best:
            break
        state = (int(x // T), int(y // T), ktaken, dopen, flip)
        if state in done:
            continue
        done.add(state)
        reached[state] = d
        count += 1
        if count > 60000:
            break
        carrying = len(ktaken) - len(dopen)
        lv.open_doors = {}
        for i in dopen:
            dl, df = doors[i]
            lv.open_doors[dl] = df
            lv.open_doors[df] = dl

        def push(cost, px, py, kt=ktaken, do=dopen, fl=flip):
            st = (int(px // T), int(py // T), kt, do, fl)
            if st in done or dist.get(st, math.inf) <= cost:
                return
            dist[st] = cost
            heapq.heappush(heap, (cost, next(order), px, py, kt, do, fl))

        if lv.beat > 0:
            # beat blocks: wait half a beat (on average) for the swap
            w = Sim(lv, x, y, 0, carrying > 0, not flip)
            for _ in range(120):
                w.step((0, False, False, False, False))
                if w.on_floor or w.dead:
                    break
            if not w.dead and w.on_floor:
                push(d + int(lv.beat * 30), w.x, w.y, ktaken, dopen, not flip)
        for name, dd, prog in (kprogs if carrying else progs):
            s = Sim(lv, x, y, dd * RUN, carrying > 0, flip)
            s.levers = lv.levers_touching(x - cl.HW, y - cl.HH, x + cl.HW, y + cl.HH)
            s.on_floor = True
            got = set()
            stuck = 0
            for f in range(1, 241):
                s.step(prog(f - 1, s))
                if s.dead:
                    break
                if goals & s.touched:
                    best = min(best, d + f)
                    break
                for k in keys:
                    if k not in ktaken and k not in got and k in s.touched:
                        got.add(k)
                kt = ktaken | got
                # a locked door, with a key in hand: open it and go through
                if len(kt) > len(dopen):
                    hit = None
                    for dl, i in door_of.items():
                        if i not in dopen and dl in s.touched:
                            hit = i
                            break
                    if hit is not None:
                        df = doors[hit][1]
                        push(d + f + DOOR_TIME, *settle(lv, df[0] * T + 16, df[1] * T + 16), kt, dopen | {hit}, s.flip)
                        break
                if s.on_floor and f > 2:
                    if name in ("walk", "dashrun"):
                        push(d + f, s.x, s.y, kt, dopen, s.flip)
                        stuck = stuck + 1 if abs(s.vx) < 1 else 0
                        if stuck > 10 or f > 90:
                            break
                        continue
                    push(d + f, s.x, s.y, kt, dopen, s.flip)
                    break
    if verbose:
        print("    searched %d spots" % count)
    if best == math.inf:
        # no full route (the search is rough: see check_level.py): the
        # fastest time to the closest spot it did reach, then the rest of
        # the way at the speed found on levels it could finish
        gx = sum(g[0] for g in goals) / len(goals)
        gy = sum(g[1] for g in goals) / len(goals)
        for (cx, cy, _, _, _), t in reached.items():
            rest = (abs(cx - gx) + abs(cy - gy)) / FALLBACK_SPEED * 60.0
            best = min(best, t + rest)
        if verbose:
            print("    (no full route: guessed the rest)")
    return best


def s_time(path, verbose=False):
    info = header(path)
    abilities = info.get("abilities", "jump double dash wall slam").split()
    Sim.can_double = "double" in abilities
    Sim.can_dash = "dash" in abilities
    Sim.can_wall = "wall" in abilities
    lv = cl.Level(cl.load(path))
    lv.beat = cl.header_beat(path)
    cl.set_gravity(path)
    cl.set_stars(lv)
    lv.cannons = True
    progs = make_programs(abilities, False)
    kprogs = make_programs(abilities, True)
    find = lambda chars: cl.find(lv, chars)  # noqa: E731
    keys = find("+")
    doors = list(zip(sorted(find("["), key=lambda c: c[0]), sorted(find("]"), key=lambda c: c[0])))

    # the route: P, then each boss (or the cages before Alexandra), then E
    stops = [("P", find("P")[0])]
    for c in "qKLAruOnjp(_`\\$☾☠❄":
        cells = find(c)
        if cells:
            stops.append((c, cells[0]))
    stops.append(("E", find("E")[0]))
    total = 0.0
    i = 0
    while i < len(stops) - 1:
        c, cell = stops[i]
        if c in TELEPORTS:
            # thrown / zapped into the next arena
            dest = find(TELEPORTS[c])[0]
            total += BOSS_TIME.get(c, 0.0)
            start_cell = dest
            if stops[i + 1][0] == TELEPORTS[c]:
                i += 1
            c = TELEPORTS[c]
        else:
            start_cell = cell
        total += BOSS_TIME.get(c, 0.0)
        start = settle(lv, start_cell[0] * T + 16, start_cell[1] * T + 16)
        target = stops[i + 1][1]
        # a boss counts as reached once you're next to it
        goals = {(target[0] + dx, target[1] + dy) for dx in (-1, 0, 1) for dy in (-1, 0, 1)}
        frames = fastest(lv, start, goals, progs, kprogs, keys, doors, verbose)
        if verbose:
            print("  %s -> %s: %s" % (c, stops[i + 1][0], "%.1f s" % (frames / 60.0) if frames < math.inf else "NOT REACHED"))
        if frames == math.inf:
            return None
        total += frames / 60.0
        i += 1
    total += sum(px / DUCK_SPEED - px / RUN for px in lv.duck_rides)
    total += SPIDER_TIME * len(find("s"))
    total += COG_TIME * len(find("l"))
    slack = total * HUMAN_SLACK[0] + HUMAN_SLACK[1]
    return math.ceil(slack * 2.0) / 2.0  # round up to half seconds


def write(path, t):
    text = open(path, encoding="utf-8").read()
    head, sep, body = text.partition("\n---")
    line = "s_time: %.1f" % t
    if re.search(r"(?m)^s_time:.*$", head):
        head = re.sub(r"(?m)^s_time:.*$", line, head)
    else:
        # after the abilities line (or the about line)
        m = re.search(r"(?m)^abilities:.*$", head) or re.search(r"(?m)^about:.*$", head)
        if m:
            head = head[:m.end()] + "\n" + line + head[m.end():]
        else:
            head = head + "\n" + line
    open(path, "w", encoding="utf-8").write(head + sep + body)


def main():
    paths = [a for a in sys.argv[1:] if not a.startswith("-")]
    verbose = "-v" in sys.argv
    for path in paths:
        t = s_time(path, verbose)
        name = os.path.basename(path)
        if t is None:
            print("%s: no route found (s_time not changed)" % name)
            continue
        print("%s: S time %.1f s" % (name, t))
        if "--write" in sys.argv:
            write(path, t)


if __name__ == "__main__":
    main()
