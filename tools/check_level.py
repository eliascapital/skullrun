"""Rough reachability check for SKULLRUN levels, simulating the skull's physics.

python3 tools/check_level.py levels/level_51.txt [-v] [-c]

-c lets cannons `<` `>` fire (off by default: they're rough to simulate).

From P it tries runs, falls, jumps (short/full, with or without a double jump
or dash at a few moments), wall-jump climbs and slams from every place the
skull can stand. It reports whether E, every gem and every key can be reached.
Locked doors `[` open if a key can be carried to them WITHOUT double jumps or
dashes (key mode); then the door pair works like a warp.
Enemies are ignored. Moving platforms are treated as standing still at both
ends of their path (rough). A rubber duck `w` is treated as a floor along the
whole stretch of sludge it drifts down (rough: its back is really 11 px lower).
Red `{` and blue `}` blocks: each skull remembers which colour is solid
(red at the start) and running into a lever `/` swaps it, so every standing
spot is searched once per colour. Cogs `l` are ignored like the other enemies.
Star shards `✦` (levels 111-120) give back the double jump and dash in mid-air
(and grow back after STAR_REGROW s); levels with stars get extra programs that
jump or dash again right after touching one.
"""
import math
import sys

T = 32
DT = 1.0 / 60.0
RUN = 250.0
GA, AA, GF = 2200.0, 1500.0, 2600.0
G, MAXF = 1800.0, 900.0
JV, DJV, CUT = -680.0, -600.0, 0.45
DASH, DASHT = 640.0, 0.16
WSLIDE = 130.0
WJ = (300.0, -640.0)
WLOCK = 0.16
SLAM = 1100.0
PAD = -1000.0
HW, HH = 10.0, 13.0  # half size of the skull
STAR_R = 20.0  # star_shard.gd RADIUS
STAR_REGROW = 2.0
FLOATY = False  # low gravity (more double jump / dash moments)
STARS = False  # the level has star shards

SOLID = set("#Im?=*HX,")  # glitch blocks `,` count as solid (wait for them to blink on)


def header_value(path, key, default):
    """A number from the level's header (`beat:`, `gravity:`)."""
    for raw in open(path, encoding="utf-8"):
        line = raw.strip()
        if line == "---":
            break
        if line.lower().startswith(key + ":"):
            try:
                return float(line.split(":", 1)[1])
            except ValueError:
                return default
    return default


def header_beat(path):
    """The level's `beat:` (seconds between red/blue swaps, 0 = levers only)."""
    return header_value(path, "beat", 0.0)


def set_gravity(path):
    """`gravity:` levels (the moon, 101-110) scale the skull's gravity, and its
    top falling speed by the square root (like player.gd)."""
    global G, MAXF
    k = min(1.5, max(0.3, header_value(path, "gravity", 1.0)))
    G = 1800.0 * k
    MAXF = 900.0 * (math.sqrt(k) if k < 1.0 else 1.0)
    global FLOATY
    FLOATY = k < 1.0
    rebuild_programs()


def set_stars(lv):
    """Levels with star shards `✦` get the star programs too."""
    global STARS
    STARS = bool(lv.stars)
    rebuild_programs()


def rebuild_programs():
    PROGS[False] = programs(False, FLOATY)
    PROGS[True] = programs(True, FLOATY)


def load(path):
    lines = open(path, encoding="utf-8").read().replace("\r", "").split("\n")
    i = 0
    while i < len(lines):
        if lines[i].strip() == "---":
            i += 1
            break
        i += 1
    blocks, cur = [], []
    for raw in lines[i:]:
        row = raw.rstrip()
        if not row:
            if cur:
                blocks.append(cur)
                cur = []
            continue
        if row.startswith(";"):
            continue
        cur.append(row)
    if cur:
        blocks.append(cur)
    h = max([20] + [len(b) for b in blocks])
    grid = [""] * h
    for b in blocks:
        w = max(len(r) for r in b)
        pad = h - len(b)
        for y in range(h):
            r = b[y - pad] if y >= pad else ""
            grid[y] += r.replace(" ", ".").ljust(w, ".")
    w = max(len(r) for r in grid)
    grid = [r.ljust(w, ".") for r in grid]
    return grid


class Level:
    def __init__(self, grid):
        self.g = [list(r) for r in grid]
        self.h = len(grid)
        self.w = len(grid[0])
        self.broken = set()
        self.plats = set()  # one-way platform cells (x, y)
        self.duck_rides = []  # px each rubber duck `w` drifts before it sinks
        for y in range(self.h):
            x = 0
            while x < self.w:
                c = self.g[y][x]
                if c in "MV":
                    x0 = x
                    while x < self.w and self.g[y][x] == c:
                        x += 1
                    for xx in range(x0, x):
                        self.plats.add((xx, y))
                        if c == "M":
                            self.plats.add((xx + 4, y))
                        else:
                            self.plats.add((xx, y - 4))
                    continue
                if c == "-":
                    self.plats.add((x, y))
                if c == "w":
                    # it drifts right until the sludge ends or something solid is in its row
                    xx = x + 1
                    while xx + 1 < self.w and self.g[y + 1][xx + 2] == "~" and self.g[y][xx + 2] not in SOLID:
                        xx += 1
                    for cx in range(x - 1, xx + 2):
                        self.plats.add((cx, y))
                    self.duck_rides.append((xx - x) * T)
                x += 1
        self.pits = not any(":" in "".join(r) for r in self.g)
        self.stars = set()  # star shard cells
        for y in range(self.h):
            for x in range(self.w):
                if self.g[y][x] == "✦":
                    self.stars.add((x, y))
        self.warps = {}
        for y in range(self.h):
            for x in range(self.w):
                c = self.g[y][x]
                if c in "abcdefgh":
                    self.warps.setdefault(c, []).append((x, y))
        self.open_doors = {}  # door cell -> partner cell (both ways once open)
        self.beat = 0.0  # `beat:` levels swap red and blue blocks by themselves
        self.cannons = False  # tools/s_times.py turns cannons (< >) on

    def at(self, x, y):
        if x < 0 or x >= self.w:
            return "#"
        if y < 0:
            return "."
        if y >= self.h:
            # pits fall out of the bottom of the map; levels with gravity zones
            # `:` (which this can't simulate) keep a floor under the map, so a
            # zone over a pit doesn't look like a dead end
            return "." if self.pits else "#"
        return self.g[y][x]

    def solid(self, x, y, slamming=False, flip=False):
        c = self.at(x, y)
        if c == "H" and ((x, y) in self.broken or slamming):
            return False
        if c == "{":
            return not flip
        if c == "}":
            return flip
        return c in SOLID

    def levers_touching(self, l, t, r, b):
        """Lever cells whose trigger (lever.gd: 24 wide, from half a tile over
        its cell to the bottom of it) overlaps the box."""
        out = set()
        for cy in range(int(t // T), int((b + 16) // T) + 1):
            for cx in range(int((l - 4) // T), int((r + 4) // T) + 1):
                if self.at(cx, cy) == "/":
                    if l < cx * T + 28 and r > cx * T + 4 and t < cy * T + 32 and b > cy * T - 16:
                        out.add((cx, cy))
        return out

    def deadly(self, l, t, r, b):
        for cy in range(int(t // T), int(b // T) + 1):
            for cx in range(int(l // T), int(r // T) + 1):
                c = self.at(cx, cy)
                if c == "^":
                    box = (cx * T + 5, cy * T + 19, cx * T + 27, cy * T + 31)
                elif c == "v":
                    box = (cx * T + 5, cy * T + 1, cx * T + 27, cy * T + 13)
                elif c == "~":
                    box = (cx * T + 2, cy * T + 13, cx * T + 30, cy * T + 31)
                else:
                    continue
                if l < box[2] and r > box[0] and t < box[3] and b > box[1]:
                    return True
        return False


class Sim:
    """One skull, driven by a program (a function of the sim returning inputs)."""

    def __init__(self, lv, x, y, vx, key_mode, flip=False):
        self.lv = lv
        self.flip = flip  # False: red blocks are solid, True: blue ones
        self.levers = set()  # lever cells the skull is touching
        self.x, self.y = x, y
        self.vx, self.vy = vx, 0.0
        self.key = key_mode
        self.on_floor = True
        self.air = 0 if key_mode else 1
        self.dash_ready = not key_mode
        self.dash_t = 0.0
        self.lock = 0.0
        self.last_side = 0
        self.slam = False
        self.launched = False
        self.time = 0.0
        self.touched = set()
        self.dead = False
        self.warp_cool = 0.0
        self.jump_held = False
        self.slammed_h = set()
        self.blast = 0.0  # flying out of a cannon
        self.star_used = {}  # star cell -> time it was taken
        self.star_hit = False  # set for one frame when a star refills

    def wall_side(self, d):
        sides = [d, -d] if d else [1, -1]
        for s in sides:
            if s == 0:
                continue
            if self.blocked(self.x + s * 3, self.y):
                # icy walls can't be grabbed
                return s
        return 0

    def blocked(self, x, y):
        l, r, t, b = x - HW, x + HW, y - HH, y + HH
        for cy in range(int(t // T), int((b - 0.01) // T) + 1):
            for cx in range(int(l // T), int((r - 0.01) // T) + 1):
                if self.lv.solid(cx, cy, self.slam, self.flip):
                    return True
        return False

    def step(self, inp):
        """inp: (dir, jump_pressed, jump_held, dash_pressed, slam_pressed)"""
        d, jp, jh, dp, sp = inp
        lv = self.lv
        self.time += DT
        self.warp_cool -= DT
        if self.on_floor:
            self.air = 0 if self.key else 1
            self.dash_ready = not self.key
            self.launched = False
            self.last_side = 0
        side = 0 if self.on_floor else self.wall_side(d)
        if sp and not self.on_floor and not self.slam:
            self.slam = True
            self.dash_t = 0
        if self.slam:
            self.vx, self.vy = 0.0, SLAM
        elif self.dash_t > 0:
            self.dash_t -= DT
            self.vx, self.vy = self.dash_dir * DASH, 0.0
            if self.dash_t <= 0:
                self.vx = self.dash_dir * RUN
        else:
            if self.blast > 0:
                # shot out of a cannon: hold forward to keep the speed
                self.blast -= DT
                brake = 260.0
                if d:
                    brake = 0.0 if (d > 0) == (self.vx > 0) else 1040.0
                tgt = d * RUN
                if self.vx < tgt:
                    self.vx = min(tgt, self.vx + brake * DT)
                else:
                    self.vx = max(tgt, self.vx - brake * DT)
                if self.blast < 1.9 and (self.on_floor or self.blocked(self.x + (3 if self.vx > 0 else -3), self.y)):
                    self.blast = 0.0
            elif self.lock > 0:
                self.lock -= DT
            else:
                acc = GA if self.on_floor else AA
                if d == 0 and self.on_floor:
                    acc = GF
                tgt = d * RUN
                if self.vx < tgt:
                    self.vx = min(tgt, self.vx + acc * DT)
                else:
                    self.vx = max(tgt, self.vx - acc * DT)
            # wind (soul vents)
            c = lv.at(int(self.x // T), int(self.y // T))
            in_wind = self.in_vent()
            if in_wind:
                la = 7000.0 if self.vy > 0 else 2600.0
                self.vy = max(-340.0, self.vy - la * DT) if self.vy > -340 else min(-340.0, self.vy + la * DT)
                self.air = 0 if self.key else 1
                self.dash_ready = not self.key
                self.launched = True
            else:
                self.vy = min(MAXF, self.vy + G * DT)
            if side and d == side and self.vy > WSLIDE:
                self.vy = WSLIDE
            if jp:
                if self.on_floor:
                    self.vy = JV
                elif side and side != self.last_side:
                    in_shaft = self.last_side == -side
                    up = WJ[1]
                    if not in_shaft:
                        if self.air > 0:
                            self.air = 0
                        else:
                            up *= 0.5
                    self.vx, self.vy = -side * WJ[0], up
                    self.last_side = side
                    self.lock = WLOCK
                    self.launched = False
                    if in_shaft:
                        self.air = 0 if self.key else 1
                        self.dash_ready = not self.key
                elif self.air > 0:
                    self.air -= 1
                    self.vy = DJV
            if self.jump_held and not jh and self.vy < 0 and not self.launched:
                self.vy *= CUT
            if dp and self.dash_ready:
                self.blast = 0.0
                self.dash_ready = False
                self.dash_t = DASHT
                self.dash_dir = d if d else 1
                self.lock = 0
        self.jump_held = jh
        self.move()
        self.mark()

    def in_vent(self):
        cx = int(self.x // T)
        for dx in (-1, 0, 1):
            x = cx + dx
            for y in range(int(self.y // T), min(self.lv.h, int(self.y // T) + 11)):
                if self.lv.at(x, y) == "W":
                    # vent column: 26 wide, up to 10 tiles or a ceiling
                    vx = x * T + 16
                    if abs(self.x - vx) < 13 + HW:
                        top = y
                        n = 0
                        while n < 9 and not self.lv.solid(x, top - 1):
                            top -= 1
                            n += 1
                        if self.y + HH > top * T and self.y - HH < (y + 1) * T:
                            return True
                    break
                if self.lv.solid(x, y):
                    break
        return False

    def move(self):
        lv = self.lv
        # x
        nx = self.x + self.vx * DT
        if self.blocked(nx, self.y):
            # slide up to the wall
            s = 1 if self.vx > 0 else -1
            while not self.blocked(self.x + s, self.y) and abs(self.x - nx) >= 1:
                self.x += s
            self.vx = 0
        else:
            self.x = nx
        # y
        ny = self.y + self.vy * DT
        self.on_floor = False
        if self.vy >= 0:
            # land on solids or one-way platforms
            if self.blocked(self.x, ny) or self.on_plat(self.y, ny):
                while not self.blocked(self.x, self.y + 1) and not self.on_plat(self.y, self.y + 1):
                    self.y += 1
                    if self.y > ny:
                        break
                if self.slam:
                    self.land_slam()
                self.vy = 0
                self.on_floor = True
            else:
                self.y = ny
        else:
            if self.blocked(self.x, ny):
                while not self.blocked(self.x, self.y - 1):
                    self.y -= 1
                self.vy = 0
            else:
                self.y = ny

    def land_slam(self):
        # break cracked blocks right under the feet, keep going
        cy = int((self.y + HH + 2) // T)
        hit = False
        for dx in (-9, 0, 9):
            cx = int((self.x + dx) // T)
            if self.lv.at(cx, cy) == "H" and (cx, cy) not in self.lv.broken:
                self.slammed_h.add((cx, cy))
                hit = True
        self.slam = False

    def on_plat(self, y0, y1):
        b0, b1 = y0 + HH, y1 + HH
        for cx in range(int((self.x - HW) // T), int((self.x + HW - 0.01) // T) + 1):
            cy = int(b1 // T)
            if (cx, cy) in self.lv.plats:
                top = cy * T
                if b0 <= top + 0.5 and b1 >= top:
                    return True
        return False

    def mark(self):
        lv = self.lv
        l, r, t, b = self.x - HW, self.x + HW, self.y - HH, self.y + HH
        # levers: running into one swaps the red and blue blocks
        levers = lv.levers_touching(l, t, r, b)
        if levers - self.levers:
            self.flip = not self.flip
        self.levers = levers
        for cy in range(int(t // T), int((b - 0.01) // T) + 1):
            for cx in range(int(l // T), int((r - 0.01) // T) + 1):
                self.touched.add((cx, cy))
                c = lv.at(cx, cy)
                if c == "J" and self.vy >= 0 and b > cy * T + 4:
                    self.vy = PAD
                    self.launched = True
                    self.air = 0 if self.key else 1
                    self.dash_ready = not self.key
                if c in "<>" and lv.cannons and self.warp_cool <= 0:
                    a = -math.radians(55.0) if c == ">" else math.pi + math.radians(55.0)
                    self.x = cx * T + 16 + math.cos(a) * 30.0
                    self.y = cy * T + 14 + math.sin(a) * 30.0
                    self.vx, self.vy = math.cos(a) * 1100.0, math.sin(a) * 1100.0
                    self.blast = 2.0
                    self.slam = False
                    self.dash_t = 0.0
                    self.lock = 0.0
                    self.launched = True
                    self.air = 0 if self.key else 1
                    self.dash_ready = not self.key
                    self.warp_cool = 0.5
                    return
                if c in "abcdefgh" and self.warp_cool <= 0:
                    pair = lv.warps.get(c, [])
                    if len(pair) == 2:
                        other = pair[1] if pair[0] == (cx, cy) else pair[0]
                        self.x, self.y = other[0] * T + 16, other[1] * T + 16
                        self.warp_cool = 0.7
                        return
                if (cx, cy) in lv.open_doors and self.warp_cool <= 0:
                    other = lv.open_doors[(cx, cy)]
                    self.x, self.y = other[0] * T + 16, other[1] * T + 16
                    self.warp_cool = 0.7
                    return
        if lv.stars and not self.on_floor and not self.key and (self.air < 1 or not self.dash_ready):
            cx0, cy0 = int(self.x // T), int(self.y // T)
            for cy in (cy0 - 1, cy0, cy0 + 1):
                for cx in (cx0 - 1, cx0, cx0 + 1):
                    if (cx, cy) in lv.stars and self.time - self.star_used.get((cx, cy), -99.0) >= STAR_REGROW:
                        if math.hypot(self.x - (cx * T + 16), self.y - (cy * T + 16)) < STAR_R:
                            self.star_used[(cx, cy)] = self.time
                            self.air = 1
                            self.dash_ready = True
                            self.star_hit = True
        if lv.deadly(l, t, r, b) or self.y > lv.h * T + 64:
            self.dead = True


def programs(key_mode, floaty=False):
    """Input programs: each is a function(frame, sim) -> inputs. `floaty`
    (low-gravity levels) adds later double jumps and dashes, since every jump
    lasts longer there."""
    progs = []
    for d in (-1, 1, 0):
        progs.append(("walk", d, lambda f, s, d=d: (d, False, False, False, False)))
        for hold in (8, 40):
            for switch in ((None,) if d == 0 else (None, 15)):
                def p(f, s, d=d, hold=hold, switch=switch):
                    dd = d
                    if switch is not None and f > switch:
                        dd = 0
                    return (dd, f == 0, f < hold, False, False)
                progs.append(("jump", d, p))
        if d != 0:
            progs.append(("jump-back", d, lambda f, s, d=d: (d if f < 12 else -d, f == 0, f < 40, False, False)))
            progs.append(("jump-late", d, lambda f, s, d=d: (d if f > 8 else 0, f == 0, f < 40, False, False)))
        if not key_mode:
            for t2 in ((10, 20, 30, 40, 50) if floaty else (10, 20, 30)):
                def p(f, s, d=d, t2=t2):
                    return (d, f == 0 or f == t2, f < 30 or (t2 < f < t2 + 30), False, False)
                progs.append(("double", d, p))
                if d != 0:
                    def p2(f, s, d=d, t2=t2):
                        dd = d if f < t2 else -d
                        return (dd, f == 0 or f == t2, f < 30 or (t2 < f < t2 + 30), False, False)
                    progs.append(("double-back", d, p2))
            if d != 0:
                for td in ((8, 24, 40, 60) if floaty else (8, 24)):
                    for t2 in ((None, 16, 30) if floaty else (None, 16)):
                        def p(f, s, d=d, td=td, t2=t2):
                            return (d, f == 0 or f == t2, f < 40, f == td, False)
                        progs.append(("dash", d, p))
                progs.append(("rundash", d, lambda f, s, d=d: (d, False, False, f == 2, False)))
        for ts in (10, 22):
            progs.append(("slam", d, lambda f, s, d=d, ts=ts: (d if f < ts else 0, f == 0, f < 20, False, f == ts)))
        progs.append(("dropslam", d, lambda f, s, d=d: (d, False, False, False, f > 3)))
    if STARS and not key_mode:
        # star shards: jump (or dash, or both) again right after touching one
        for d in (-1, 1, 0):
            for t2 in (None, 12, 24):
                for delay in (2, 10):
                    for act in (("jump",) if d == 0 else ("jump", "dash", "both")):
                        def p(f, s, d=d, t2=t2, delay=delay, act=act):
                            if f == 0:
                                s.sq = -100
                            if s.star_hit:
                                s.star_hit = False
                                s.sq = f + delay
                            jp = f == 0 or f == t2 or (f == s.sq and act != "dash")
                            dp = (f == s.sq and act == "dash") or (f == s.sq + 14 and act == "both")
                            return (d, jp, True, dp, False)
                        progs.append(("star", d, p))
    # wall-jump climbing: hold towards a wall, kick whenever touching one
    for d in (-1, 1):
        for delay in (0, 8):
            for drift in (0, -1, 1):
                def p2(f, s, d=d, drift=drift, delay=delay):
                    if not hasattr(s, "cd"):
                        s.cd = d
                        s.kick_wait = 0
                        s.best_y = s.y
                        s.stuck = 0
                    side = 0 if s.on_floor else s.wall_side(s.cd)
                    s.kick_wait -= 1
                    if s.y < s.best_y - 1:
                        s.best_y = s.y
                        s.stuck = 0
                    else:
                        s.stuck += 1
                    if drift and s.stuck > 25:
                        return (drift, False, True, False, False)
                    if side == s.cd and side != s.last_side and s.kick_wait <= 0 and f > 2:
                        s.kick_wait = delay
                        s.cd = -side
                        return (s.cd, True, True, False, False)
                    return (s.cd, f == 0, True, False, False)
                progs.append(("climb", d, p2))
    return progs


PROGS = {False: programs(False), True: programs(True)}


def standing(lv, x, y):
    s = Sim(lv, x, y, 0, False)
    return s.blocked(x, y + 1) or s.on_plat(y, y + 1)


def explore(lv, starts, key_mode, max_nodes=3000):
    """BFS over standing spots (one per tile and colour). starts: list of
    (x, y) or (x, y, flip) pixel positions.
    Returns (nodes, touched cells, slammed H cells)."""
    seen = set()
    touched = set()
    slammed = set()
    queue = [st if len(st) == 3 else (st[0], st[1], False) for st in starts]
    while queue and len(seen) < max_nodes:
        x, y, flip = queue.pop()
        key = (int(x // T), int(y // T), flip)
        if key in seen:
            continue
        seen.add(key)
        if lv.beat > 0:
            # beat blocks: wait here for the swap (falling if the floor goes)
            w = Sim(lv, x, y, 0, key_mode, not flip)
            for _ in range(120):
                w.step((0, False, False, False, False))
                if w.on_floor or w.dead:
                    break
            if not w.dead and w.on_floor:
                queue.append((w.x, w.y, not flip))
        for name, d, prog in PROGS[key_mode]:
            vx0 = d * RUN if name not in ("walk",) else 0.0
            s = Sim(lv, x, y, vx0, key_mode, flip)
            s.levers = lv.levers_touching(x - HW, y - HH, x + HW, y + HH)
            s.on_floor = True
            f = 0
            landed = None
            while f < 240:
                s.step(prog(f, s))
                f += 1
                if s.dead:
                    break
                if s.on_floor and f > 2:
                    if name == "walk":
                        k2 = (int(s.x // T), int(s.y // T), s.flip)
                        if k2 not in seen:
                            queue.append((s.x, s.y, s.flip))
                            break
                        if abs(s.vx) < 1 and f > 10:
                            break
                        continue
                    landed = (s.x, s.y, s.flip)
                    break
            touched |= s.touched
            if s.dead:
                continue
            slammed |= s.slammed_h
            if landed:
                k2 = (int(landed[0] // T), int(landed[1] // T), landed[2])
                if k2 not in seen:
                    queue.append(landed)
    return seen, touched, slammed


def find(lv, chars):
    out = []
    for y in range(lv.h):
        for x in range(lv.w):
            if lv.g[y][x] in chars:
                out.append((x, y))
    return out


def main():
    path = sys.argv[1]
    verbose = "-v" in sys.argv
    lv = Level(load(path))
    lv.beat = header_beat(path)
    lv.cannons = "-c" in sys.argv
    set_gravity(path)
    set_stars(lv)
    p = find(lv, "P")[0]
    start = (p[0] * T + 16, p[1] * T + 16 + 2)
    # settle the start onto the ground
    s = Sim(lv, *start, 0, False)
    for _ in range(120):
        s.step((0, False, False, False, False))
    starts = [(s.x, s.y)]
    locked = sorted(find(lv, "["))
    far = sorted(find(lv, "]"))
    locked.sort(key=lambda c: c[0])
    far.sort(key=lambda c: c[0])
    pairs = list(zip(locked, far))
    keys = find(lv, "+")
    used_keys = set()
    opened = set()
    touched_all = set()
    rounds = 0
    while True:
        rounds += 1
        nodes, touched, slammed = explore(lv, starts, False)
        touched_all |= touched
        changed = False
        if slammed - lv.broken:
            lv.broken |= slammed
            changed = True
        # keys: carry each reachable key to a door without double jumps/dashes
        for k in keys:
            if k in used_keys or k not in touched:
                continue
            # start key mode from the key's cell (and the spots under it)
            kx, ky = k[0] * T + 16, k[1] * T + 16
            kstarts = []
            for kflip in (False, True):
                ks = Sim(lv, kx, ky, 0, True, kflip)
                for _ in range(120):
                    ks.step((0, False, False, False, False))
                kstarts.append((ks.x, ks.y, kflip))
            knodes, ktouched, kslam = explore(lv, kstarts, True)
            for (dl, dfar) in pairs:
                if dl in opened:
                    continue
                if dl in ktouched:
                    opened.add(dl)
                    used_keys.add(k)
                    lv.open_doors[dl] = dfar
                    lv.open_doors[dfar] = dl
                    changed = True
                    if verbose:
                        print("key %s opens door %s -> %s" % (k, dl, dfar))
                    break
            if verbose and k not in used_keys:
                print("key %s: picked up, but can't be carried to a locked door" % (k,))
        if not changed:
            break
    ok = True
    e = find(lv, "E")
    if not e or e[0] not in touched_all:
        print("  EXIT NOT REACHED")
        ok = False
    gems = find(lv, "o")
    missing = [g for g in gems if g not in touched_all]
    for k in keys:
        if k not in touched_all:
            print("  key not reached:", k)
            ok = False
    for dl, dfar in pairs:
        if dl not in opened:
            print("  door never opened:", dl)
            ok = False
    if len(locked) != len(far):
        print("  door count mismatch", len(locked), len(far))
    print("%s: exit %s, gems %d/%d%s, doors %d/%d, rounds %d" % (
        path.split("/")[-1], "OK" if e and e[0] in touched_all else "NO", len(gems) - len(missing), len(gems),
        (" missing " + str(missing)) if missing else "", len(opened), len(pairs), rounds))


if __name__ == "__main__":
    main()
