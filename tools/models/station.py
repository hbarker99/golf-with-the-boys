"""Makes everything that dresses up the station, the fifth underwater hole.
Usage: python tools/models/station.py courses   (needs bpy, see courses/README.md)

The frames and the pipe follow underwater_5-station.json: run this again after moving them.
What a ball can hit is as big as the solid thing it stands for."""
import json, math, os, random, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from deep_kit import *

courses = sys.argv[1]; fresh(); q = random.Random(21)
pieces = {p["id"]: p for p in json.load(open(f"{courses}/underwater_5-station.json"))["pieces"]}
save = lambda m: m.save(courses, "station")
STEEL, TEAL, ORANGE, YEL, RED, BR, RUB, WD, DARK, WHITE = "dfe6e4", "2f7f86", "e8702a", "f5bd1f", "d8432c", "d9a548", "1b2026", "9a5a2c", "10242e", "fbf7ea"

# ---- Domes, hoops and lamps --------------------------------------------------------
m = Model("frames"); parts = pieces["dome"]
def lamp(at, drop):
    x, y, z = at; m.rod((x, y, z), (x, y + drop, z), .035, RUB, "plain", 5); m.lathe([(.08, .12), (.14, 0), (.6, -.30), (.62, -.36), (.52, -.33), (.1, -.06)], TEAL, "gloss", 20, at)
DOORS = {0: (-90,), 1: (82, -98)}      # where the corridors go in, so nothing crosses them
for each, (x, y, z, r, high, foot) in enumerate(parts["domes"]):
    door = lambda a, w=15: any(abs((math.degrees(a) - d + 180) % 360 - 180) < w for d in DOORS[each])
    at = lambda a, t, e=0.0: Vector((x + (r + e) * math.cos(t) * math.cos(a), y + (high + e) * math.sin(t), z + (r + e) * math.cos(t) * math.sin(a)))
    for j in range(14):
        a = TAU * (j + .5) / 14
        if door(a, 13): continue
        m.tube([at(a, t / 16 * math.pi / 2) for t in range(17)], lambda t: .19 - .06 * t, STEEL, "paint", 8)
        for t in (.08, .3, .52, .74, .96, 1.18): m.ball(at(a, t, -.18), .07, BR, "brass", (6, 4))
    for t, w, c, k in ((0, .24, BR, "brass"), (.50, .12, STEEL, "paint"), (.96, .11, STEEL, "paint")):
        run = []
        for i in range(120 + 60):      # round once, starting past the first door
            a = math.radians(DOORS[each][0]) + TAU * i / 120
            if t == 0 and door(a, 16) or i > 120:
                if len(run) > 2: m.tube(run, w, c, k, 8)
                run = []
            else: run.append(at(a, t))
    m.lathe([(0, .3), (.5, .28), (.9, .1), (.95, -.1), (.4, -.2), (0, -.2)], BR, "brass", 24, (x, y + high, z))
    m.lathe([(r + .35, -.9), (r + .5, -.55), (r + .3, .0), (r - .2, -.05)], TEAL, "paint", 56, (x, y, z)); m.lathe([(r + .3, -.9), (r * .55, -2.0), (r * .2, -2.2), (0, -2.2)], TEAL, "paint", 40, (x, y, z)) if False else None
    for j in range(6):
        a = TAU * (j + .3) / 6; p, b = Vector((x + r * .86 * math.cos(a), y - .5, z + r * .86 * math.sin(a))), Vector((x + r * 1.08 * math.cos(a), foot - .5, z + r * 1.08 * math.sin(a))); m.tube([p, b], .36, STEEL, "paint", 10); m.lathe([(1.1, 0), (.9, .5), (.4, .7)], TEAL, "paint", 14, (b.x, foot - .3, b.z))
    for dx, dy, dz in ((-6, 7.0, 3.5), (6, 7.0, 3.5), (0, 7.2, -6)): d = math.hypot(dx, dz) / r; lamp((x + dx, y + dy, z + dz), high * math.sqrt(1 - d * d) - dy)
for x, y, z, r, yaw in parts["hoops"]:
    c, s = math.cos(math.radians(yaw)), math.sin(math.radians(yaw)); m.tube([(x + c * (r + .15) * math.cos(a), y + (r + .15) * math.sin(a), z - s * (r + .15) * math.cos(a)) for a in [TAU * k / 36 for k in range(37)]], .17, BR, "brass", 8, False)
    m.lathe([(.0, .02), (.34, .02), (.36, -.12), (.26, -.16), (0, -.16)], STEEL, "paint", 16, (x, y + r, z))
save(m)
m = Model("bulbs")
for x, y, z, r, high, foot in parts["domes"]:
    for dx, dy, dz in ((-6, 7.0, 3.5), (6, 7.0, 3.5), (0, 7.2, -6)): m.ball((x + dx, y + dy - .25, z + dz), (.34, .2, .34), "ffffff", "glow", (12, 7))
for x, y, z, r, yaw in parts["hoops"]: m.ball((x, y + r - .17, z), (.22, .09, .22), "ffffff", "glow", (10, 6))
save(m)
m = Model("pipe"); path = [Vector(p) for p in pieces["pipe"]["path"]]; way = (path[1] - path[0]).normalized()
m.tube(curve([path[0] + Vector((0, .05, 0))] + path[1:], 70), .62, BR, "brass", 16)
for t in (.12, .3, .5, .68, .86): p = curve(path, 100); i = int(t * 100); d = (p[i + 1] - p[i - 1]).normalized(); m.tube([p[i] - d * .12, p[i] + d * .12], .78, BR, "brass", 16)
a = path[0] + Vector((0, .05, 0)); front = Vector((math.sin(math.radians(pieces["pipe"]["turn"][1])), 0, math.cos(math.radians(pieces["pipe"]["turn"][1]))))
with m.at(tuple(a), (0, pieces["pipe"]["turn"][1], 0)):
    m.lathe([(.62, -.5), (.70, -.2), (1.08, .05), (1.12, .16), (1.02, .22), (.76, .10), (.70, -.1)], BR, "brass", 28, (0, 0, 0), (90, 0, 0)); m.lathe([(.74, .06), (0, .06)], "05080c", "plain", 24, (0, 0, 0), (90, 0, 0))
    for k in range(10): g = TAU * k / 10; m.ball((.95 * math.cos(g), .95 * math.sin(g), .19), .065, STEEL, "gloss", (6, 4))
save(m)

# ---- The diver, who faces -z ----------------------------------------------------------
SUIT, SUIT2, BOOT = "e6d8b0", "c9b688", "6e4a35"
m = Model("diver"); cloth = lambda p: SUIT if noise.noise(Vector(p) * 5) > -.12 else SUIT2
m.lathe([(0, .72), (.40, .74), (.54, 1.0), (.58, 1.35), (.52, 1.72), (.40, 1.98), (.2, 2.05), (0, 2.05)], cloth, "coral", 24, size=(1, 1, .84))
m.lathe([(.585, 1.16), (.61, 1.22), (.585, 1.28)], "7a4424", "plain", 24, size=(1, 1, .84))
for s in (-1, 1):
    m.tube(curve([(s * .24, .98, 0), (s * .30, .62, -.04 * s), (s * .31, .22, -.05 * s)], 9), lambda t: .25 - .03 * t + .018 * math.sin(t * 17), cloth, "coral", 14)
    m.ball((s * .31, .15, -.14 - .05 * s), (.20, .16, .36), BOOT, "gloss", (14, 8)); m.box((s * .31, .04, -.14 - .05 * s), (.40, .08, .72), RUB, "plain", .03)
hands = [(.18, 1.36, -.94), (-.06, .98, -1.16)]
m.tube(curve([(.44, 1.84, 0), (.76, 1.50, -.32), hands[0]], 10), lambda t: .185 - .03 * t + .014 * math.sin(t * 17), cloth, "coral", 12); m.tube(curve([(-.44, 1.84, 0), (-.66, 1.32, -.46), hands[1]], 10), lambda t: .185 - .03 * t + .014 * math.sin(t * 17), cloth, "coral", 12)
for p in hands: m.ball(p, (.16, .17, .18), "8a4b2a", "plain", (12, 7))
m.box((0, 1.52, -.47), (.5, .38, .14), "7e8790", "gloss", .05, (-6, 0, 0))
C = Vector((0, 2.52, 0)); m.lathe([(.62, -.55), (.60, -.44), (.42, -.36), (.42, -.28), (.50, -.12), (.545, .1), (.50, .32), (.36, .48), (.14, .55), (0, .56)], BR, "brass", 28, tuple(C))
for d, r in (((0, .05, -1), .27), ((1, .1, -.12), .17), ((-1, .1, -.12), .17), ((0, .9, -.55), .14)):
    d = Vector(d).normalized(); yaw, pitch = math.degrees(math.atan2(d.x, d.z)), -math.degrees(math.asin(d.y))
    with m.at(tuple(C + d * .50 + Vector((0, .05, 0))), (pitch, yaw, 0)):
        m.ball((0, 0, .02), (r * .92, r * .92, .07), DARK, "gloss", (14, 8)); m.lathe([(r * .9, 0), (r * 1.2, 0), (r * 1.25, .10), (r * .95, .12), (r * .9, 0)], BR, "brass", 20, (0, 0, 0), (90, 0, 0))
        for j in range(6): m.ball((r * 1.12 * math.cos(j * math.pi / 3), r * 1.12 * math.sin(j * math.pi / 3), .12), .03, BR, "brass", (6, 4))
m.tube(curve([(.05, 2.7, .5), (.1, 2.7, 1.0), (.2, 1.8, 1.5), (.0, .9, 1.35), (.0, .2, .75), (.05, .1, .5)], 26), .065, RUB, "plain", 8); save(m)
m = Model("mop"); reach = pieces["mopper"]["reach"]; a, b = Vector((.42, 1.86, -.60)), Vector((0, .22, -reach + 1.25)); m.tube([a, b], .045, WD, "wood", 8); m.box(tuple(b), (.5, .1, .14), WD, "wood", .03)
for k in range(54):
    u = q.uniform(-1, 1); long = q.uniform(.8, 1.2); m.tube(curve([b + Vector((u * .2, .02, 0)), b + Vector((u * .3, .02 + .1 * q.random(), -.45 * long)), b + Vector((u * .34 + q.uniform(-.05, .05), -.17, -1.18 * long))], 5), .042, q.choice(["f4efe2", "e6dfcc", "d3d3c0"]), "plain", 5)
save(m)

# ---- What stands about ---------------------------------------------------------------
m = Model("bench"); m.box((0, .56, 0), (2.4, 1.12, 1.1), TEAL, "paint", .06); m.box((0, 1.16, .04), (2.36, .08, 1.0), BR, "brass", .02); m.box((0, 1.55, -.18), (2.2, .78, .42), STEEL, "paint", .06, (-14, 0, 0))
for k in range(9): m.ball((-.95 + k * .24, 1.22, .36), .055, ("ff5a3a", "ffd23a", "57e08a")[k % 3], "glow", (8, 5))
with m.at((0, 1.55, -.18), (-14, 0, 0)):
    for k in range(3):
        x = -.72 + .72 * k; m.lathe([(.27, .0), (.33, .0), (.33, .07), (.27, .07), (.27, .02), (0, .02)], BR, "brass", 20, (x, 0, .20), (90, 0, 0)); m.lathe([(.27, .025), (0, .025)], "fffbe8", "plain", 20, (x, 0, .20), (90, 0, 0)); g = k * 2 + .6; m.rod((x, 0, .24), (x + .18 * math.cos(g), .18 * math.sin(g), .24), .018, "c0281c", "plain", 5)
for s in (-1, 1): m.lathe([(0, 0), (.2, 0), (.26, .36), (.28, .36), (.24, .33), (.19, .28), (0, .28)], "4f8fd6", "gloss", 18, (.8, 1.2, .1)) if s > 0 else None
save(m)
m = Model("pool")      # round a hole 4 by 4: a flat border, and a shaft down to the water
def stripes(x0, x1, z0, z1, along):
    n = 14
    for k in range(n):
        u0, u1 = k / n, (k + 1) / n; c = YEL if k % 2 else RUB
        if along: m.mesh([(x0 + (x1 - x0) * u, .013, z) for u in (u0, u1) for z in (z0, z1)], [(0, 1, 3, 2)], c, "gloss")
        else: m.mesh([(x, .013, z0 + (z1 - z0) * u) for u in (u0, u1) for x in (x0, x1)], [(0, 1, 3, 2)], c, "gloss")
stripes(-2.4, 2.4, -2.4, -2.0, True); stripes(-2.4, 2.4, 2.0, 2.4, True); stripes(-2.4, -2.0, -2.0, 2.0, False); stripes(2.0, 2.4, -2.0, 2.0, False)
for a, b in (((-2.02, -2.02), (2.02, -2.02)), ((2.02, -2.02), (2.02, 2.02)), ((2.02, 2.02), (-2.02, 2.02)), ((-2.02, 2.02), (-2.02, -2.02))): m.mesh([(a[0], -.01, a[1]), (b[0], -.01, b[1]), (b[0], -1.9, b[1]), (a[0], -1.9, a[1])], [(0, 1, 2, 3)], TEAL, "paint")
save(m)
m = Model("sub")       # its top is flat, and level with the floor
m.box((0, -.3, 0), (3.9, .6, 3.9), YEL, "paint", .0)
m.lathe([(0, 1.75), (.5, 1.7), (.9, 1.2), (1.0, 0), (.92, -1.4), (.62, -2.4), (.3, -2.9), (0, -3.0)], YEL, "paint", 32, (0, -1.35, .2), (90, 0, 0), (2.35, 1.5, 1.28)); m.ball((0, -1.35, 2.35), (1.35, .95, .8), DARK, "gloss", (20, 10)); m.lathe([(.66, -.06), (.74, -.06), (.74, .08), (.66, .08), (.66, -.06)], BR, "brass", 28, (0, -1.35, 2.35), (90, 0, 0), (2.0, 1.42, 1.5))
for s in (-1, 1):
    for z in (-1.5, -.4, .7): x = 2.28 * s * (1 - .05 * abs(z)); m.lathe([(.27, -.06), (.36, -.06), (.36, .09), (.27, .09), (.27, -.06)], BR, "brass", 18, (x, -1.25, z), (0, 0, -90 * s)); m.ball((x, -1.25, z), (.07, .27, .27), "ffe9b0", "glow", (12, 7))
    m.box((s * 1.6, -1.5, -3.2), (1.7, .1, 1.0), RED, "gloss", .04, (0, s * 14, 0))
m.box((0, -2.2, -3.4), (.1, 1.5, 1.1), RED, "gloss", .04)
flat = lambda x0, x1, z0, z1, y, c, k="gloss": m.mesh([(x0, y, z0), (x1, y, z0), (x1, y, z1), (x0, y, z1)], [(0, 1, 2, 3)], c, k)
m.lathe([(.86, .004), (.72, .008), (.0, .008)], BR, "brass", 28, (0, 0, -.35)); m.lathe([(.62, .018), (0, .018)], "c49a1c", "gloss", 24, (0, 0, -.35))
for k in range(3): g = TAU * k / 3; m.mesh([(.5 * math.cos(g) + .05 * math.sin(g) * s, .030, -.35 + .5 * math.sin(g) - .05 * math.cos(g) * s) for s in (-1, 1)] + [(-.5 * math.cos(g) + .05 * math.sin(g) * s, .030, -.35 - .5 * math.sin(g) - .05 * math.cos(g) * s) for s in (1, -1)], [(0, 1, 2, 3)], RUB, "gloss")
for k in range(16): m.ball((1.78 * (1 if k % 4 < 2 else -1) if k < 8 else (-1.4 + .4 * (k - 8)), -.012, (-1.4 + .4 * k) if k < 8 else -1.8), .035, "c49a1c", "gloss", (6, 4))
with m.at((.95, .014, 1.05), (0, 14, 0)):
    flat(-.72, .72, -.46, .46, 0, WHITE, "plain"); m.words("PARKING FINE", "c0281c", .19, "plain", (0, .012, -.14), (-90, 0, 0), .001); m.words("(see dent)", "22282c", .17, "plain", (0, .012, .18), (-90, 0, 0), .001)
save(m)
m = Model("leaf"); w, h, t = 2.35, 3.0, .4; m.box((0, h / 2, 0), (w, h, t), ORANGE, "paint", .05)
for y in (.35, 1.15): m.box((0, y, 0), (w * .82, .15, t + .06), STEEL, "paint", .03)
for s in (-1, 1): m.lathe([(.32, 0), (.44, 0), (.44, .06), (.32, .06), (.32, 0)], BR, "brass", 22, (0, 2.1, s * t / 2), (90 * s, 0, 0)); m.lathe([(.33, .015), (0, .015)], "ffe0a0", "glow", 22, (0, 2.1, s * t / 2), (90 * s, 0, 0))
save(m)
for name, words in (("beam-1", "AUTHORISED GOLF ONLY"), ("beam-2", "NO SQUID BEYOND THIS POINT")):
    m = Model(name); m.box((0, 3.25, 0), (5.5, .5, .8), STEEL, "paint", .06); m.box((0, 3.80, 0), (4.2, .5, .12), WHITE, "gloss", .03)
    for x in (-1.7, 1.7): m.rod((x, 3.45, 0), (x, 3.6, 0), .05, BR, "brass", 6)
    m.words(words, "22282c", .27, "plain", (0, 3.80, .064), (0, 0, 0), .004); save(m)

m = Model("notice"); m.box((0, 0, 0), (3.5, 1.7, .1), YEL, "gloss", .04); m.box((0, 0, 0), (3.3, 1.5, .11), "f8d84a", "gloss", .02)
for x in (-1.45, 1.45): m.rod((x, .8, 0), (x, 4.5, 0), .025, STEEL, "paint", 5)
for y, words in ((.45, "CAUTION"), (0, "WET"), (-.45, "EVERYTHING")): m.words(words, RUB, .42, "plain", (0, y, .062), (0, 0, 0), .006)
save(m)

# ---- The squid ---------------------------------------------------------------------------
SQ, SQ2, SUCK = "8a1f54", "b23a74", "d99a9c"; hide = lambda p: SQ2 if noise.noise(Vector(p) * .16) > .02 else SQ
def tentacle(m, points, r0, r1, under, n=60, every=1, sides=14):
    ln = curve(points, n); rf = lambda t: r0 * (1 - t) ** .8 + r1; m.tube(ln, rf, hide, "skin", sides)
    for k in range(3, n - 1, every):
        t = k / n; r = rf(t); d = (ln[k + 1] - ln[k - 1]).normalized(); u = (under(ln[k]) if callable(under) else Vector(under)); u = (u - d * u.dot(d)).normalized(); s_ = d.cross(u)
        if r < .12: continue
        for s in (-1, 1):
            w = (u + s_ * s * .5).normalized(); yaw, pitch = math.degrees(math.atan2(w.x, w.z)), -math.degrees(math.asin(max(-1, min(1, w.y))))
            m.lathe([(.0, .02 * r), (.18 * r, .03 * r), (.26 * r, .14 * r), (.34 * r, .08 * r), (.30 * r, -.1 * r)], SUCK, "skin", 9, tuple(ln[k] + w * r * .95), (pitch + 90, yaw, 0), 1.0, 1.0)
m = Model("squid"); prof = [(0, 25), (1.2, 23.6), (3.6, 19), (6.0, 13), (7.6, 7), (8.0, 1), (7.6, -4), (6.0, -7.4), (4.6, -8.8), (0, -9.4)]; line = [Vector((r, y, 0)) for r, y in prof]; fine = curve(line, 44)
pts = [(p.x * (1 + .06 * noise.noise((math.cos(a) * 1.5, math.sin(a) * 1.5, p.y * .2))) * math.cos(a), p.y, max(.001, p.x) * (1 + .06 * noise.noise((math.cos(a) * 1.5, math.sin(a) * 1.5, p.y * .2))) * math.sin(a)) for p in fine for a in [TAU * k / 36 for k in range(36)]]
m.mesh(pts, [(j * 36 + k, j * 36 + (k + 1) % 36, (j + 1) * 36 + (k + 1) % 36, (j + 1) * 36 + k) for j in range(44) for k in range(36)], hide, "skin", True)
for s in (-1, 1): m.surface(lambda u, v: (s * (2.0 + 3.6 * (1 - u) + 5.6 * math.sin(math.pi * u) * v), 11 + 12 * u, 1.2 * math.sin(u * 9) * v), 24, 6, hide, "skin")
for k in range(8):
    a = TAU * (k + .5) / 8; c, s = math.cos(a), math.sin(a); tentacle(m, [(4.0 * c, -7.0, 4.0 * s), (6.4 * c, -11, 6.4 * s), (8.5 * c + 2 * math.sin(k * 2), -14.0, 8.5 * s + 2 * math.cos(k)), (12 * c + 3 * math.sin(k * 3), -15.5 + 1.5 * math.sin(k), 12 * s), (14 * c, -12.5 + 2.5 * math.sin(k * 2), 14 * s + 3 * math.cos(k * 2))], 1.7, .14, (0, 1, 0), 44, 3, 11)
save(m)
m = Model("squid-eye")      # looks towards -z, with its middle in the middle of the ball
m.ball((0, 0, 0), 3.0, "fff3d8", "gloss", (30, 18)); m.ball((0, 0, -1.25), (2.05, 2.05, 1.95), "ffb52a", "gloss", (28, 14)); m.ball((0, 0, -2.35), (1.35, .62, .92), "07080b", "gloss", (22, 10))
for s, low in ((1, .50), (-1, .85)):
    m.surface(lambda u, v: Matrix.Rotation(-s * (.12 + v * (math.pi / 2 - low)) + (math.pi if s < 0 else 0) * 0, 3, "X") @ Vector((3.22 * math.cos(math.pi * u), 3.22 * math.sin(math.pi * u) * s, 0)), 26, 10, hide, "skin")
save(m)
m = Model("coil"); R, w = 3.56, .60; n = 100      # round the corridor, one and a half times
line = [Vector((R * math.cos(a), R * math.sin(a), .9 - 1.8 * k / n)) for k in range(n + 1) for a in [2.2 + 1.5 * TAU * k / n]]; end = line[-1]; tail = curve([line[-2], line[-1], end + Vector((1.0, -.6, -.5)), end + Vector((1.9, .5, -.7)), end + Vector((2.2, 1.6, -.4))], 18)[5:]; start = curve([line[0] + Vector((9, 5, 1.0)), line[0] + Vector((5, 3.4, .8)), line[0] + Vector((1.4, 1.2, .3)), line[1]], 24)[:-1]
line = start + line + tail; N = len(line) - 1; rf = lambda t: .16 + (w - .16) * min(1, (1 - t) * 4) + .35 * max(0, .2 - t) ; m.tube(line, rf, hide, "skin", 14)
for k in range(20, N - 5, 2):
    p = line[k]; r = rf(k / N); d = (line[k + 1] - line[k - 1]).normalized(); u = Vector((-p.x, -p.y, 0)); u = (u - d * u.dot(d)).normalized(); s_ = d.cross(u)
    for s in (-1, 1): v = (u * .55 + s_ * s).normalized(); yaw, pitch = math.degrees(math.atan2(v.x, v.z)), -math.degrees(math.asin(max(-1, min(1, v.y)))); m.lathe([(.0, .02 * r), (.18 * r, .03 * r), (.25 * r, .14 * r), (.33 * r, .08 * r), (.28 * r, -.1 * r)], SUCK, "skin", 8, tuple(p + v * r * .95), (pitch + 90, yaw, 0), 1.0, 1.0)
save(m)
