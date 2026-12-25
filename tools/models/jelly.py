"""Makes everything that dresses up the jellyfish field, the fourth underwater hole.
Usage: python tools/models/jelly.py courses   (needs bpy, see courses/README.md)

The ridge and the island follow underwater_4-jellyfish.json: run this again after moving them.
What a ball can hit is as big as the solid thing it stands for."""
import json, math, os, random, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from deep_kit import *

courses = sys.argv[1]; fresh(); q = random.Random(12)
pieces = {p["id"]: p for p in json.load(open(f"{courses}/underwater_4-jellyfish.json"))["pieces"]}
line = Road(pieces["field"]["road"]); road = line.points; save = lambda m: m.save(courses, "jelly")
low = pieces["bed"]["at"][1] + pieces["bed"]["size"][1] / 2
ROCK, ROCK2, SHELL, SHELL2, FLESH = "7468b8", "5a4f9c", "d9c8f4", "b7a2e0", "ff5fae"
bumps = lambda p, k=1.0: noise.noise(Vector(p) * .35 * k) + .5 * noise.noise(Vector(p) * .9 * k) + .22 * noise.noise(Vector(p) * 2.3 * k)

# ---- The rock that the field is a groove in ----------------------------------------
m = Model("ridge"); rows = []
for i in range(1, len(road), 2):
    row = []
    for side in (-1, 1):
        got = line.wall(i, side, .33); (tx, ty), (fx, fy) = got[0] if got else ((road[i][4] + .4, -.1), (road[i][4] + .4, -.3)); wide = 1.0 + .8 * noise.noise((i * .11, side * 5, 1)); deep = -4.6
        half = [(tx - .05, ty - .22), (tx + wide * .5, ty - .1), (tx + wide, ty - .5), (tx + wide * 1.15, ty - 1.6), (fx + wide * 1.1, (ty + deep) * .45), (fx * .97, deep * .55), (fx * .72, deep * .82), (fx * .36, deep)]
        half = [line.spot(i, side * x, y) for x, y in half]
        for k in range(1, 8): out = (half[k] - line.spot(i, 0, 0)).normalized(); half[k] = half[k] + out * max(-.03, bumps(half[k]) + .25) * (.35 if k < 3 else .8)      # never into the groove
        row += half if side < 0 else [line.spot(i, 0, deep * 1.04)] + half[::-1]
    rows.append(row)
n = len(rows[0]); m.mesh([p for r in rows for p in r], [(a * n + k, a * n + k + 1, a * n + n + k + 1, a * n + n + k) for a in range(len(rows) - 1) for k in range(n - 1)], lambda p: ROCK if bumps(p, 1.7) > -.1 else ROCK2, "dusk", True)
def pillar(at, foot, wide, top, seed):
    """Rock down to the sea bed."""
    n, rings = 14, 9; pts = []
    for j in range(rings + 1):
        t = j / rings; r = wide + (top - wide) * t ** .7 + 1.6 * max(0, t - .75) * 4 * .4
        for k in range(n): a = TAU * k / n; pts.append((at[0] + r * math.cos(a) * (1 + .28 * noise.noise((math.cos(a) * 1.4, math.sin(a) * 1.4, t * 4 + seed))), foot + (at[1] - foot) * t, at[2] + r * math.sin(a) * (1 + .28 * noise.noise((math.cos(a) * 1.4 + 9, math.sin(a) * 1.4, t * 4 + seed)))))
    m.mesh(pts, [(j * n + k, j * n + (k + 1) % n, (j + 1) * n + (k + 1) % n, (j + 1) * n + k) for j in range(rings) for k in range(n)], lambda p: ROCK if bumps(p) > -.1 else ROCK2, "dusk", True)
for i in (9, 30, 50, 72, 95, 118, 142, 163): pillar(line.spot(i, 0, -3.6), low - 1, 5.5, 3.6 if i > 12 else 2.0, i)
b = pieces["tee-back"]; bx, by, bz = b["at"]; bw, bh, bd = b["size"]      # and a rounded back behind the tee
m.surface(lambda u, v: (bx + (bw / 2 + .25) * (2 * u - 1), by - bh / 2 - .8 + (bh + .78) * v, bz + bd / 2 + .03 + 1.7 * (math.sin(math.pi * u) * math.sin(math.pi * min(1, .25 + .75 * v))) ** .6 * (1 + .45 * noise.noise((u * 4, v * 3, 2)) + .2 * noise.noise((u * 11, v * 8, 5)))), 22, 12, lambda p: ROCK if bumps(p) > -.1 else ROCK2, "dusk")
save(m)

# ---- The rock with the green on it ---------------------------------------------------
m = Model("island"); g = pieces["green"]; gw, gt, gl = g["size"]; turn = math.radians(g["turn"][1]); top = g["at"][1] + gt; c, s = math.cos(turn), math.sin(turn)
def shore(a, grow):
    """The outline of the green, a bit rounder and further out the higher `grow` is."""
    x, z = math.cos(a), math.sin(a); r = 1 / max(abs(x) / (gw / 2 + .03), abs(z) / (gl / 2 + .03)); x, z = x * r, z * r; return x, z
rings = [(-.03, 0, 0), (-.06, .45, 0), (-.16, .8, .4), (-.7, 1.2, .7), (-1.8, .3, .8), (-3.2, -1.2, .9), (-5, -2.6, 1), (-7, -3.0, 1), (-9, -2.4, 1), (low - 1 - top, -1.0, 1)]; n = 56; pts = []
for y, out, rough in rings:
    for k in range(n):
        a = TAU * k / n; x, z = shore(a, 0); d = math.hypot(x, z); w = Vector((x, y, z)); f = (d + out + rough * 1.1 * bumps(w)) / d if out or rough else 1; f = max(1.0, f) if y > -1 else f; x, z = x * f, z * f
        pts.append((g["at"][0] + x * c + z * s, top + y, g["at"][2] - x * s + z * c))
m.mesh(pts, [(j * n + k, j * n + (k + 1) % n, (j + 1) * n + (k + 1) % n, (j + 1) * n + k) for j in range(len(rings) - 1) for k in range(n)], lambda p: ROCK if bumps(p) > -.1 else ROCK2, "dusk", True)
save(m)

# ---- Jellyfish: 1 in radius, with its rim at 0 ----------------------------------------
# Green says how white a part is, and red how freely it moves.
m = Model("jelly"); white = lambda f: "ff%02xff" % round(255 * f)
m.lathe([(1.0 * math.cos(a) ** .82 if a < 1.57 else 0, math.sin(a)) for a in [k / 10 * math.pi / 2 for k in range(11)]], "ffffff", "bell", 32)
m.lathe([(.94, .0), (.98, -.07), (1.0, 0.0)], "ffffff", "bell", 32)
for k in range(16):
    a = TAU * k / 16; x, z = math.cos(a), math.sin(a); long = .92 + .2 * math.sin(k * 5.1)
    m.ball((x * .97, -.03, z * .97), .065, white(.35), "strands", (8, 5)); m.tube([(x * (.95 - .10 * math.sin(t * 2.6 + k)), -.05 - long * t, z * (.95 - .10 * math.sin(t * 2.6 + k))) for t in [j / 9 for j in range(10)]], lambda t: .030 * (1 - .65 * t), white(0), "strands", 5)
for k in range(5):      # the frilly bits in the middle
    a = TAU * (k + .3) / 5; x, z = math.cos(a), math.sin(a)
    fn = lambda u, v: ((.16 + .10 * u + .05 * math.sin(u * 9 + k)) * x + (v - .5) * -z * (.26 - .16 * u) + .05 * math.sin(u * 17 + v * 3 + k) * x, .30 - 1.05 * u, (.16 + .10 * u + .05 * math.sin(u * 9 + k)) * z + (v - .5) * x * (.26 - .16 * u) + .05 * math.sin(u * 17 + v * 3 + k) * z)
    m.surface(fn, 14, 2, white(.8), "strands")
m.ball((0, .34, 0), (.27, .20, .27), white(.6), "strands", (14, 7)); save(m)

m = Model("jelly-far")      # the same, but simpler, for the many that only drift past
m.lathe([(1.0 * math.cos(a) ** .82 if a < 1.57 else 0, math.sin(a)) for a in [k / 6 * math.pi / 2 for k in range(7)]], "ffffff", "bell", 20)
for k in range(16):
    a = TAU * k / 16; x, z = math.cos(a), math.sin(a); long = .92 + .2 * math.sin(k * 5.1)
    m.tube([(x * (.95 - .10 * math.sin(t * 2.6 + k)), -.05 - long * t, z * (.95 - .10 * math.sin(t * 2.6 + k))) for t in [j / 4 for j in range(5)]], lambda t: .034 * (1 - .65 * t), white(0), "strands", 3, False)
for k in range(5):
    a = TAU * (k + .3) / 5; x, z = math.cos(a), math.sin(a)
    m.surface(lambda u, v: ((.16 + .10 * u + .05 * math.sin(u * 9 + k)) * x + (v - .5) * -z * (.26 - .16 * u), .30 - 1.05 * u, (.16 + .10 * u + .05 * math.sin(u * 9 + k)) * z + (v - .5) * x * (.26 - .16 * u)), 6, 1, white(.8), "strands")
m.ball((0, .34, 0), (.27, .20, .27), white(.6), "strands", (8, 5)); save(m)

# ---- Clams, with a floor that a ball rolls onto ---------------------------------------
R = 2.2; fan = lambda a, v: 1 + .055 * math.cos(a * 11) * v
def half(high, back, name, kind, colours, inner=False):
    """The fan of a shell: v goes from the hinge at the back out to the lip."""
    def fn(u, v):
        a = TAU * u; r = R * v * fan(a, v * v) * (.90 if inner else 1.0); dome = (1 - v ** 2.4)
        return (r * math.sin(a), high * dome + (.07 * math.cos(a * 11) + (.08 if name == "low" else 0)) * v ** 3, back + r * math.cos(a))
    m.surface(fn, 88, 9, colours, kind)
ridge = lambda p: SHELL if math.cos(math.atan2(p[0], p[2]) * 11) > -.2 else SHELL2
m = Model("clam"); half(.0, 0, "low", "gloss", ridge)
with m.at((0, .11, 0), (0, 0, 0), (1, 1, 1)): m.lathe([(R * .92, -.12), (R * .88, .02), (R * .8, -.01), (R * .6, .0), (0, .0)], FLESH, "flesh", 44)
m.ball((0, .16, -1.35), (.95, .20, .5), "ff8cc6", "flesh"); m.ball((0, .46, -1.25), .30, "fff4ee", "pearl"); save(m)
m = Model("clam-lid"); lid = lambda p: SHELL if math.cos(math.atan2(p[0], p[2] - R) * 11) > -.2 else SHELL2
half(1.62, R, "lid", "gloss", lid)
m.surface(lambda u, v: (R * .91 * v * math.sin(TAU * u), .10 + 1.3 * (1 - v ** 2.2), R + R * .91 * v * math.cos(TAU * u)), 44, 8, FLESH, "flesh"); save(m)

# ---- Chimneys, plumes and the foot of the lift ------------------------------------------
def chimney(name, r0, r1, high, seed, rough):
    m = Model(name); n, rings = 22, 16; pts = []
    for j in range(rings + 1):
        t = j / rings
        for k in range(n): a = TAU * k / n; w = 1 + rough * (.8 * noise.noise((math.cos(a) * 1.7, math.sin(a) * 1.7, t * 4 + seed)) + .5 * noise.noise((math.cos(a) * 4, math.sin(a) * 4, t * 11 + seed))); r = (r0 + (r1 - r0) * t ** .8) * w; pts.append((r * math.cos(a), high * t, r * math.sin(a)))
    top = rings * n
    for k in range(n): a = TAU * k / n; pts.append((r1 * .72 * math.cos(a), high * .985, r1 * .72 * math.sin(a)))
    m.mesh(pts, [(j * n + k, j * n + (k + 1) % n, (j + 1) * n + (k + 1) % n, (j + 1) * n + k) for j in range(rings + 1) for k in range(n)], lambda p: ROCK if bumps(p, 2 if high > 2 else 9) > -.15 else ROCK2, "dusk", True)
    m.lathe([(r1 * .74, high * .985), (0, high * .97)], "ff8a3c", "glow", 22); return m
m = chimney("vent", 1.95, .92, 6.0, 3, .10); save(m)
save(chimney("chimney-0", .30, .115, 1.0, 1, .34)); save(chimney("chimney-1", .26, .12, 1.0, 8, .4))
m = Model("butte"); n, rings = 20, 14      # a column of rock to put a reef on, 1 high
pts = [((.24 + .10 * math.cos(t * 5) + .10 * t * t) * (1 + .3 * noise.noise((math.cos(a) * 1.5, math.sin(a) * 1.5, t * 5))) * math.cos(a), t, (.24 + .10 * math.cos(t * 5) + .10 * t * t) * (1 + .3 * noise.noise((math.cos(a) * 1.5, math.sin(a) * 1.5, t * 5))) * math.sin(a)) for t in [j / rings for j in range(rings + 1)] for a in [TAU * k / n for k in range(n)]] + [(0, 1.02, 0)]
m.mesh(pts, [(j * n + k, j * n + (k + 1) % n, (j + 1) * n + (k + 1) % n, (j + 1) * n + k) for j in range(rings) for k in range(n)] + [(rings * n + k, rings * n + (k + 1) % n, len(pts) - 1) for k in range(n)], lambda p: ROCK if bumps(p, 9) > -.15 else ROCK2, "dusk", True); save(m)
m = Model("plume"); m.lathe([(.10 + .42 * t ** .8 * (1 if t < .86 else math.sqrt(max(0, 1 - ((t - .86) / .14) ** 2))), t) for t in [j / 34 for j in range(35)]], "6d62a8", "plume", 20); save(m)
m = Model("nozzles")
for k in range(12):
    a = TAU * k / 12; at = (2.55 * math.cos(a), 0, 2.55 * math.sin(a)); m.lathe([(.36, -.1), (.30, .18), (.20, .34), (.13, .34)], ROCK, "dusk", 12, at); m.lathe([(.14, .335), (0, .335)], "8ffcff", "glow", 12, at)
save(m)
m = Model("anemone")
for j in range(26):
    a = j * 2.4; r = .42 * math.sqrt(j / 26); b = Vector((math.cos(a), 0, math.sin(a))) * r; tip = b * 2.1 + Vector((.08 * math.sin(j), .9 + .1 * math.sin(j * 3), .08 * math.cos(j)))
    m.tube(curve([b, b * 1.5 + Vector((0, .5, 0)), tip], 5), lambda t: .06 * (1 - .4 * t), "ffffff", "lit", 6); m.ball(tip, .07, "ffffff", "glow", (8, 5))
save(m)
