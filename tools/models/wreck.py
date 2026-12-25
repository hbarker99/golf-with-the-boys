"""Makes everything that dresses up the shipwreck, the third underwater hole.
Usage: python tools/models/wreck.py courses   (needs bpy, see courses/README.md)

The hull and the mast follow the road in underwater_3-wreck.json: run this again after moving it.
What a ball can hit is as big as the solid thing it stands for."""
import json, math, os, random, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from deep_kit import *

courses = sys.argv[1]; fresh(); q = random.Random(9)
WOOD, DARKWOOD, IRON, BRASS, ROPE, CLAY, RIM, BLUE, CREAM = "9a6d42", "6e4a2c", "5d666c", "d9a548", "b59b66", "c96f3d", "a5532b", "2467a8", "f3e4c0"
SKIN, SKIN2, GOLD = "e0563c", "f08a58", "f2b632"
pieces = {p["id"]: p for p in json.load(open(f"{courses}/underwater_3-wreck.json"))["pieces"]}
road = pieces["deck"]["road"]; save = lambda m: m.save(courses, "wreck")
def ease(t): t = max(0, min(1, t)); return t * t * (3 - 2 * t)


# ---- The hull ------------------------------------------------------------------
def right(i):
    a, b = road[max(0, i - 1)], road[min(len(road) - 1, i + 1)]; return Vector((a[2] - b[2], 0, b[0] - a[0])).normalized()
def spot(i, across, up): return Vector(road[i][:3]) + right(i) * across + Vector((0, up, 0))
def wall(i, side, back=.40):
    """The top and the foot of the wall at a point, on its outside. None where there is no wall."""
    edge, high = road[i][3 if side < 0 else 4], road[i][5 if side < 0 else 6]
    if high < .4: return None
    bend = math.radians(84) * max(0, min(1, (high - .5) / 1.2)) + math.radians(24) * max(0, min(1, (high - 3) / 2))
    x, y = edge + math.sin(bend) * 1.8, (1 - math.cos(bend)) * 1.8; way = (math.cos(bend), math.sin(bend)) if bend > math.radians(80) else (0, 1)
    long = max(.1, high - (1 - math.cos(bend)) * 1.8); out = (way[1], -way[0])
    return tuple((x + way[0] * t + out[0] * back, y + way[1] * t + out[1] * back) for t in (long, 0)), way
m = Model("hull")
def shell(first, last, sides, bottom, narrow):
    """The planks of the ship under the deck, down into the sand."""
    for side in sides:
        rows = []
        for i in range(first, last + 1):
            (_, foot), _ = wall(i, side) or ((None, (road[i][3 if side < 0 else 4] + .3, -.3)), None); y0 = road[i][1]; drop = y0 + foot[1] - bottom
            rows.append([spot(i, side * (foot[0] * (1 - narrow * (k / 7) ** 2.2) + .25 * math.sin(k / 7 * 3.1)), foot[1] - drop * k / 7) for k in range(8)])
        for k in range(7):      # each plank is a bit out of line, and a few are missing
            for a in range(0, len(rows) - 1, 5):
                if q.random() < .10 + .05 * k: continue
                b = min(len(rows) - 1, a + 5); push = q.uniform(-.05, .07); c = q.choice([WOOD, WOOD, "875c36", "a87a4c"]); pts = []
                for r in range(a, b + 1): n = right(first + r) * side; pts += [rows[r][k] + n * push, rows[r][k + 1] + n * push]
                m.mesh(pts, [(2 * j, 2 * j + 1, 2 * j + 3, 2 * j + 2) for j in range(b - a)], c, "oldwood", False)
        for r in range(0, len(rows), 4): m.tube([p - right(first + r) * side * .15 for p in rows[r]], .17, DARKWOOD, "oldwood", 6)
shell(47, 86, (-1,), -3.8, .55); shell(47, 74, (1,), -3.8, .55); shell(121, 152, (-1, 1), -3.8, .45)
for side in (-1, 1):      # ribs outside the wall, standing up past its top
    for i in range(10, 188, 3):
        got = wall(i, side)
        if not got: continue
        (top, foot), way = got; up = q.uniform(.1, 1.1) if i > 40 else q.uniform(-.2, .3); lean = q.uniform(-.1, .1)
        a, b = spot(i, side * foot[0], foot[1] - .5), spot(i, side * (top[0] + way[0] * up), top[1] + up); m.tube([a, a.lerp(b, .5), b + Vector((lean, 0, lean))], lambda t: .17 - .05 * t, DARKWOOD, "oldwood", 6)
    for i in range(12, 186, 7):      # a rail along some of it
        got = [wall(j, side) for j in (i, i + 3, i + 6)]
        if all(got) and q.random() < .6: m.tube([spot(j, side * (g[0][0][0] + .12), g[0][0][1] - .5) for j, g in zip((i, i + 3, i + 6), got)], .09, WOOD, "oldwood", 5)
for i in list(range(6, 46, 7)) + list(range(156, 190, 7)):      # posts under the road where there is no ship
    for side in (-1, 1): a = spot(i, side * (road[i][3] * .8), -.4); m.tube([a, Vector((a.x + side * right(i).x * .6, -4, a.z + side * right(i).z * .6))], .22, DARKWOOD, "oldwood", 7)
    m.tube([spot(i, -road[i][3] - .3, -.5), spot(i, road[i][4] + .3, -.5)], .2, DARKWOOD, "oldwood", 7)
save(m)

# ---- The mast, lying across the crack --------------------------------------------
m = Model("mast"); sh = math.radians(75); ex, ey = .85 + math.sin(sh) * .9, (math.cos(sh) - 1) * .9      # where the solid part stops
def under(i, t): a = math.pi * t; return spot(i, (road[i][3] + ex - .85) * math.cos(a), ey - .02 - 1.55 * math.sin(a))
rows = range(93, 121); m.mesh([under(i, k / 12) for i in rows for k in range(13)], [(r * 13 + k, r * 13 + 13 + k, r * 13 + 14 + k, r * 13 + 1 + k) for r in range(len(rows) - 1) for k in range(12)], WOOD, "oldwood", True)
for i in (95, 100, 105, 110, 115, 119):      # iron bands, a hair proud of the wood
    line = [under(i, k / 14) for k in range(15)] + [spot(i, -(road[i][3] + math.sin(a) * .92), (math.cos(a) - 1) * .92 + .0) for a in (sh * .8, sh * .55, sh * .3)] ; line2 = line + [spot(i, road[i][4] + math.sin(a) * .92, (math.cos(a) - 1) * .92) for a in (sh * .3, sh * .55, sh * .8)]
    mid = spot(i, 0, -1.0); f = Vector((0, 0, -1)).cross(right(i)).cross(right(i)); along = Vector((0, 0, .17)); n = len(line2)
    pts = [p + (p - mid).normalized() * .012 + along * s for s in (-1, 1) for p in line2]; m.mesh(pts, [(k, k + 1, n + k + 1, n + k) for k in range(n) if k + 1 < n] + [(n - 1, 0, n, 2 * n - 1)], IRON, "iron", True)
for i, side, long, drop in ((104, -1, 9, 5.0), (111, 1, 8, 3.5)):      # what is left of its yards
    a = spot(i, side * 1.5, -1.2); m.tube(curve([a, a + Vector((side * long * .5, -drop * .35, 1.2)), a + Vector((side * long, -drop, 2.0))], 10), lambda t: .3 - .13 * t, DARKWOOD, "oldwood", 8)
a = spot(111, 1.6, -1.1); hole = lambda u, v: noise.noise(Vector((u * 5, v * 4, 3))) > .22 or v > .97 - .25 * abs(math.sin(u * 14))
fn = lambda u, v: a + Vector((.6 + 6.6 * u, -.2 - 3.0 * u ** 1.4 - v * 6.0, .8 * math.sin(v * 5 + u * 3) + 1.6 * u)); N, M = 34, 20
m.mesh([fn(i / N, j / M) for i in range(N + 1) for j in range(M + 1)], [(i * (M + 1) + j, (i + 1) * (M + 1) + j, (i + 1) * (M + 1) + j + 1, i * (M + 1) + j + 1) for i in range(N) for j in range(M) if not hole((i + .5) / N, (j + .5) / M)], "b3a682", "cloth", True, lambda p: max(0, min(1, (a.y - p[1]) / 6)))
m.tube(curve([spot(98, -1.75, -.6), spot(104, -2.2, -3.2), spot(112, -1.8, -.6)], 20), .06, ROPE, "oldwood", 5); m.tube(curve([spot(101, 1.75, -.6), spot(106, 2.3, -2.6), spot(114, 1.8, -.6)], 20), .06, ROPE, "oldwood", 5); save(m)

# ---- Things in it ----------------------------------------------------------------
m = Model("barrel")      # 1 high and .84 across
m.lathe([(0, -.5), (.35, -.5), (.40, -.3), (.42, 0), (.40, .3), (.35, .5), (.33, .46), (0, .46)], "a4553a", "oldwood", 22)
for y, r in ((-.43, .372), (-.2, .412), (.2, .412), (.43, .372)): m.lathe([(r, y - .045), (r + .02, y - .04), (r + .02, y + .04), (r, y + .045)], IRON, "iron", 22)
with m.at((0, 0, .425)): m.box((0, 0, 0), (.3, .3, .02), "f2ead8", "plain", .0, (0, 0, 45))
m.words("BANG", "a4321f", .11, "plain", (0, 0, .438), deep=.004); save(m)

m = Model("anchor")      # hangs from 0, and is 12 long
L = pieces["anchor"]["length"]
for k in range(int((L - 3.8) / .42)):
    with m.at((0, -.2 - k * .42, 0), (0, 90 * (k % 2), 0)): m.tube([(.13 * math.cos(TAU * j / 12), .27 * math.sin(TAU * j / 12), 0) for j in range(13)], .05, IRON, "iron", 5, False)
with m.at((0, -L, 0)):
    m.ring((0, 4.0, 0), .33, .08, [IRON], "iron", (90, 0, 0), 20, 7); m.tube([(0, 3.8, 0), (0, .5, 0)], lambda t: .19 + .07 * t, IRON, "iron", 12); m.tube([(-.95, 3.5, 0), (.95, 3.5, 0)], .15, DARKWOOD, "oldwood", 10)
    for s in (-1, 1): m.ball((s * .97, 3.5, 0), .2, IRON, "iron", (10, 6))
    m.tube(curve([(-1.62, 1.3, 0), (-1.3, .75, 0), (-.7, .35, 0), (0, .2, 0), (.7, .35, 0), (1.3, .75, 0), (1.62, 1.3, 0)], 26), lambda t: .12 + .17 * math.sin(math.pi * t), IRON, "iron", 12)
    for s in (-1, 1):
        with m.at((s * 1.42, 1.12, 0), (0, 0, s * -28)): m.mesh([(0, .5, .05), (.0, -.05, .32), (0, -.35, .05), (0, -.05, -.32), (s * .13, .0, 0), (s * -.13, .0, 0)], [(0, 1, 4), (1, 2, 4), (2, 3, 4), (3, 0, 4), (1, 0, 5), (2, 1, 5), (3, 2, 5), (0, 3, 5)], IRON, "iron")
save(m)

m = Model("cannon")      # lies along +z from -.4 to 3, .8 to .95 across, about its own middle
with m.at((0, 0, 0), (90, 0, 0)):
    m.lathe([(0, -1.25), (.13, -1.2), (.18, -1.06), (.1, -.94), (.55, -.85), (.9, -.6), (.95, -.4), (.95, -.2), (.88, -.15), (.86, .7), (.92, .74), (.92, .95), (.84, 1.0), (.72, 2.45), (.82, 2.6), (.86, 2.85), (.8, 3.0), (.62, 3.0), (.6, 2.0)], IRON, "iron", 30); m.lathe([(0, 2.1), (.61, 2.1)], "06080a", "plain", 20)
for s in (-1, 1): m.lathe([(0, 0), (.16, 0), (.16, .32), (0, .32)], IRON, "iron", 12, (s * .8, 0, .6), (0, 0, -90 * s))
save(m)
m = Model("carriage")      # stands on 0, under the cannon
for s in (-1, 1):
    m.box((s * 1.1, .42, .3), (.22, .62, 2.2), WOOD, "oldwood", .04); m.box((s * 1.1, .8, .55), (.22, .3, .9), WOOD, "oldwood", .04)
    for z in (-.55, 1.15): m.lathe([(0, 0), (.4, 0), (.42, .1), (.4, .2), (0, .2)], DARKWOOD, "oldwood", 18, (s * 1.22, .4, z), (0, 0, -90 * s)); m.ball((s * 1.44, .4, z), .09, IRON, "iron", (8, 5))
for z in (-.55, 1.15): m.tube([(-1.2, .4, z), (1.2, .4, z)], .09, DARKWOOD, "oldwood", 8)
m.lathe([(1.0, 0), (1.0, .1), (0, .1)], IRON, "iron", 24); save(m)

m = Model("capstan")      # a drum .8 across and 1.8 high, with four bars out to 2.7
m.lathe([(1.0, 0), (1.0, .06), (.8, .1), (.74, .5), (.74, 1.35), (.8, 1.72), (1.05, 1.8), (1.05, 2.1), (.9, 2.2), (0, 2.24)], WOOD, "oldwood", 26); m.lathe([(.32, 2.23), (.3, 2.34), (0, 2.38)], BRASS, "brass", 16)
for k in range(6): a = TAU * k / 6; m.box((.77 * math.cos(a), 1.0, .77 * math.sin(a)), (.12, 1.1, .16), DARKWOOD, "oldwood", .02, (0, -math.degrees(a), 0))
for y in (.32, 1.62): m.lathe([(.82, y - .06), (.85, y - .05), (.85, y + .05), (.82, y + .06)], IRON, "iron", 26)
for k in range(4):
    with m.at((0, 0, 0), (0, 90 * k, 0)): m.box((0, .3, -1.65), (.3, .4, 2.1), WOOD, "oldwood", .06); m.box((0, .3, -2.62), (.32, .42, .1), IRON, "iron", .02)
save(m)

m = Model("pot")      # 1.3 across at its widest and 2.4 high, with its way in towards +z
prof = [(.80, 0), (1.05, .12), (1.24, .6), (1.3, 1.05), (1.2, 1.5), (.95, 1.86), (.72, 2.02), (.68, 2.14), (.88, 2.28), (.92, 2.4), (.78, 2.44), (.58, 2.3), (.55, 2.05), (0, 1.9)]
line = [(a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t) for a, b in zip(prof, prof[1:]) for t in (0, .5)] + [prof[-1]]
def rad(y):
    for a, b in zip(prof, prof[1:]):
        if a[1] <= y <= b[1]: return a[0] + (b[0] - a[0]) * (y - a[1]) / (b[1] - a[1])
    return .8
m.lathe(prof, CLAY, "clay", 36); m.lathe([(0, 1.95), (.56, 1.95)], "1a100b", "plain", 16)
for y0, y1, c in ((1.34, 1.40, BLUE), (1.42, 1.58, CREAM), (1.60, 1.66, BLUE)): m.lathe([(rad(y0) + .012, y0), (rad((y0 + y1) / 2) + .016, (y0 + y1) / 2), (rad(y1) + .012, y1)], c, "clay", 36)
for k in range(18): a = TAU * k / 18; m.ball(((rad(1.5) + .015) * math.cos(a), 1.5, (rad(1.5) + .015) * math.sin(a)), .05, BLUE, "clay", (6, 4))
arch = [(.72 * math.cos(math.pi * k / 16), .62 + .62 * math.sin(math.pi * k / 16)) for k in range(17)] + [(-.72, .04), (.72, .04)]; n = len(arch)
on = lambda x, y, out: (x, y, math.sqrt(max(.01, (rad(y) + out) ** 2 - x * x)))
m.mesh([on(x * f, .6 + (y - .6) * f, .02) for f in (1, .85, .7, .55, .4, .25, .1, .01) for x, y in arch], [(i * n + j, i * n + (j + 1) % n, (i + 1) * n + (j + 1) % n, (i + 1) * n + j) for i in range(7) for j in range(n)], "0a0806", "plain"); m.tube([on(x, y, .03) for x, y in [(.72, .04)] + arch[:17] + [(-.72, .04)]], .07, RIM, "clay", 7)
for s in (-1, 1): m.tube(curve([(s * .74, 2.2, 0), (s * 1.2, 2.2, 0), (s * 1.42, 1.85, 0), (s * 1.24, 1.45, 0)], 12), .085, RIM, "clay", 8)
save(m)

# ---- The octopus. Its eyes and its arms are the game's -------------------------------
m = Model("octopus"); K = 1.3; b = bmesh.new(); bmesh.ops.create_icosphere(b, subdivisions=5, radius=1); pts = []
for v in b.verts:
    x, z, y = v.co; w = 1 + .42 * ease((y + .1) / .85) - .16 * math.exp(-((y + .18) / .25) ** 2)
    p = Vector((x * 1.75 * w, 1.7 + y * (2.9 if y > 0 else 1.9), z * 1.6 * w - .95 * max(0, y) ** 1.6)); pts.append(tuple((p + p.normalized() * .1 * noise.noise(v.co * .9)) * K))
m.mesh(pts, [[v.index for v in f.verts] for f in b.faces], lambda p: SKIN if p[1] > 1.6 or noise.noise(Vector(p)) > 0 else "d84a3a", "skin", True); b.free()
for s in (-1, 1):
    with m.at((s * .98 * K, 2.05 * K, 1.5 * K), (0, 0, 0), K):      # heavy eyelids: it has done this a thousand times
        m.surface(lambda u, v: (.70 * math.cos(math.pi * u) * math.cos(v * 1.25 - .15), .10 + s * .13 * math.cos(math.pi * u) * (1 - v) + .62 * math.sin(v * 1.35), .62 * math.sin(math.pi * u) * math.cos(v * 1.25 - .15)), 18, 8, "c9432f", "skin")
        m.surface(lambda u, v: (.68 * math.cos(math.pi * u) * math.cos(v * 1.2), -.36 - .30 * math.sin(v * 1.5), .58 * math.sin(math.pi * u) * math.cos(v * 1.2)), 18, 5, "c9432f", "skin")
m.tube([Vector(p) * K for p in curve([(-.55, .98, 1.72), (-.1, .84, 1.9), (.45, 1.08, 1.78), (.62, 1.24, 1.66)], 12)], .06, "6d1424", "plain", 6)
HAT = "262b38"
with m.at((.1, 4.52 * K, -.75 * K), (8, 0, -7), 1.28):      # a captain's hat it has found
    brim = lambda u, v, up=0: (lambda a, r: (r * math.cos(a) * 1.5, (.62 * ((r - .9) / .9) * (1.15 - .95 * math.cos(2 * a)) if r > .9 else 0) + up, r * math.sin(a) * .95))(TAU * u, .3 + 1.35 * v)
    m.surface(brim, 40, 10, HAT, "plain"); m.lathe([(1.0, -.1), (1.02, .35), (.85, .85), (.5, 1.05), (0, 1.1)], HAT, "plain", 28, (0, 0, 0), (0, 0, 0), (1.15, 1, .85)); m.tube([brim(k / 48, 1, .02) for k in range(49)], .06, GOLD, "brass", 6, False); m.ring((0, .12, 0), .98, .06, [GOLD], "brass", (0, 0, 0), 28, 6)
    m.ball((0, .78, 1.02), (.24, .24, .08), GOLD, "brass", (14, 8)); m.words("$", HAT, .36, "plain", (0, .78, 1.1), deep=.01)
save(m)

m = Model("lantern")      # hangs from 0
m.rod((0, 0, 0), (0, -.5, 0), .025, IRON, "iron", 5); m.lathe([(0, -.42), (.1, -.44), (.27, -.58), (.28, -.63), (0, -.63)], BRASS, "brass", 14); m.lathe([(0, -1.06), (.25, -1.06), (.25, -.99), (0, -.99)], BRASS, "brass", 14); m.ball((0, -.81, 0), (.13, .17, .13), "ffd890", "glow", (10, 7))
for k in range(6): a = TAU * k / 6; m.rod((.22 * math.cos(a), -.62, .22 * math.sin(a)), (.22 * math.cos(a), -1.0, .22 * math.sin(a)), .018, BRASS, "brass", 4)
save(m)
m = Model("chest")
m.box((0, .5, 0), (2.0, 1.0, 1.2), WOOD, "oldwood", .05); m.surface(lambda u, v: ((u - .5) * 2.0, 1.0 + 1.2 * v, -.62 - .55 * math.sin(v * math.pi)), 8, 10, WOOD, "oldwood")
for x in (-.8, .8): m.box((x, .5, 0), (.14, 1.04, 1.26), BRASS, "brass", .02)
for k in range(70): a, r = q.uniform(0, TAU), q.random() ** .6; m.lathe([(0, 0), (.15, 0), (.15, .035), (0, .035)], GOLD, "brass", 9, (r * .85 * math.cos(a), 1.0 + .45 * (1 - r), r * .48 * math.sin(a)), (q.uniform(-35, 35), 0, q.uniform(-35, 35)))
for k in range(26): m.lathe([(0, 0), (.15, 0), (.15, .035), (0, .035)], GOLD, "brass", 9, (q.gauss(0, .9), .03, 1.0 + abs(q.gauss(0, .5))), (q.uniform(-14, 14), 0, q.uniform(-14, 14)))
for k, c in enumerate(("f7f7f2", "ff6fae", "ffd23f", "8bd35a", "4fb4f2")): m.ball((-.7 + .33 * k, .16, .85 + .1 * (k % 2)), .16, c, "gloss", (12, 8))
save(m)
