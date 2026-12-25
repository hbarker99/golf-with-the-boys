"""Makes everything that dresses up the trench, the last underwater hole.
Usage: python tools/models/trench.py courses   (needs bpy, see courses/README.md)

The rock follows the roads in underwater_6-trench.json: run this again after moving them.
What a ball can hit is as big as the solid thing it stands for."""
import json, math, os, random, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from deep_kit import *

courses = sys.argv[1]; fresh(); q = random.Random(6)
pieces = {p["id"]: p for p in json.load(open(f"{courses}/underwater_6-trench.json"))["pieces"]}
save = lambda m: m.save(courses, "trench")
gulp = lambda x, a, b: (lambda t: t * t * (3 - 2 * t))(max(0, min(1, (x - a) / (b - a))))
gulp0 = lambda x: max(0, min(1, x))
def table(x, rows):
    """Reads a value off a list of (where, value), smoothly."""
    for (a, p), (b, r) in zip(rows, rows[1:]):
        if x <= b: return p + (r - p) * gulp(x, a, b)
    return rows[-1][1]
def lumps(p, k=1.0): p = Vector(p) * k; return noise.noise(p * .16) + .5 * noise.noise(p * .42) + .24 * noise.noise(p * 1.1)
def sheet(m, rows, colour="8a9ab8"):
    n = len(rows[0]); m.mesh([tuple(p) for r in rows for p in r], [(a * n + k, a * n + k + 1, a * n + n + k + 1, a * n + n + k) for a in range(len(rows) - 1) for k in range(n - 1)], colour, "plain", True)

# ---- The rock: a cliff going up on the right, and a drop on the left ----------------
line = Road(pieces["ledge"]["road"]); road = line.points; last = len(road) - 1
walled = max(i for i, r in enumerate(road) if r[6] > 1)      # the wall stops a little before the end
def up_there(i):
    (tx, ty), _ = line.wall(i, 1, .33)[0]; row = [line.spot(i, tx - .29, ty - .12), line.spot(i, tx - .35, ty + .03), line.spot(i, tx - .12, ty + .22)]; out = line.right(i)
    for k in range(1, 20):
        v = k / 19; p = line.spot(i, tx + .1 + 7.9 * v ** 1.4, ty + .2 + 27 * v ** 1.15); row.append(p + out * (2.6 * lumps(p) * gulp(v, 0, .2)))
    return row
m = Model("cliff"); first = [p for p in up_there(1)]; rows = []
for k in range(7, 0, -1): back = Vector((.9 * max(0, k - 3) ** 1.5, 0, 2.6 * k)); rows.append([p + back + Vector((1.6 * lumps(p + back * 1.7) * gulp(j, 2, 6), 0, 0)) for j, p in enumerate(first)])
rows += [up_there(i) for i in range(1, walled + 1)]
end, ahead, right = up_there(walled), (line.spot(last, 0, 0) - line.spot(last - 1, 0, 0)).normalized(), line.right(walled)
for k in range(1, 9): rows.append([p + right * (.32 * k ** 1.8) + ahead * (3.2 * math.sin(k * .2)) + right * (1.8 * lumps(p + right * k * 2) * gulp(j, 2, 6) * gulp(k, 0, 3)) for j, p in enumerate(end)])
sheet(m, rows)
def down_there(i, left=True):
    row = []
    for k in range(20):
        v = k / 19; edge = road[i][3]; p = line.spot(i, -edge - .28 * math.sin(math.pi * min(1, v * 7)) + 5 * v ** 1.5, -.33 - 28 * v ** 1.6); row.append(p - line.right(i) * (1.5 * lumps(p, 1.4) + .4) * gulp(v, 0, .14))
    return row
rows = [down_there(i) for i in range(0, last + 1)]
sheet(m, rows)
# the two ends of the ledge: they hang over, so there is room for the whale
for i, way in ((0, -1), (last, 1)):
    go = (line.spot(1, 0, 0) - line.spot(0, 0, 0)).normalized() * -1 if way < 0 else ahead; wide = road[i][3]; rows = []
    for a in range(15):
        x = -wide + (2 * wide + (5 if way < 0 else 0)) * a / 14; row = []
        for k in range(18):
            v = k / 17; p = line.spot(i, x + 5 * v ** 1.5 * (1 - a / 14), -.33 - 28 * v ** 1.6) + go * (.25 * math.sin(math.pi * min(1, v * 7)) - (7 if way > 0 else 2) * v ** .8); row.append(p + go * 1.3 * lumps(p, 1.3) * gulp(v, 0, .16))
        rows.append([line.spot(i, x, -.01) + go * .012, line.spot(i, x, -.34) + go * .012] + row)
    sheet(m, rows)
sheet(m, [[line.spot(i, road[i][4], -.01)] + [(lambda p: p + line.right(i) * (.3 + .8 * lumps(p, 1.4)) * gulp(k, 0, 3))(line.spot(i, road[i][4], -.33 - 28 * (k / 17) ** 1.6) - ahead * (7 * (k / 17) ** .8 if i == last else 0)) for k in range(18)] for i in range(walled - 2, last + 1)])
# and where a wall stops, its cut edge
def cut(i, side, go):
    edge, high = road[i][3 if side < 0 else 4], road[i][5 if side < 0 else 6]; bend = math.radians(84) * gulp0((high - .5) / 1.2); rows = []
    line_ = [(edge + math.sin(bend * k / 8) * 1.8, (1 - math.cos(bend * k / 8)) * 1.8, bend * k / 8) for k in range(9)]; x, y, _ = line_[-1]; line_.append((x + math.cos(bend) * (high - y), y + math.sin(bend) * (high - y), bend))
    for x, y, a in line_: rows.append([line.spot(i, side * (x + math.sin(a) * d), y - math.cos(a) * d) + go * .012 for d in (0, .36)])
    sheet(m, rows)
back_ = (line.spot(0, 0, 0) - line.spot(1, 0, 0)).normalized()
cut(0, -1, back_); cut(0, 1, back_); cut(walled, 1, ahead)
save(m)

m = Model("far")        # the other side of the trench, only just there
def yonder(u, v):
    a = -1.95 + 3.9 * u; p = Vector((-14 + 72 * math.sin(a), -45 + 95 * v, -95 - 112 * math.cos(a) + 45 * gulp(-a, .9, 1.95))); return p + Vector((-math.sin(a), 0, math.cos(a))) * (9 * lumps(p, .45) + 3 * lumps(p, 1.5) - 9 * v)
m.surface(yonder, 120, 34, "8a9ab8"); save(m)

# ---- The two spurs: a shelf that gets thin, because something lives under it ---------
m = Model("spurs")
for name in ("spur-1", "spur-2"):
    r = Road(pieces[name]["road"]); n = len(r.points) - 1; rows = []
    for i in range(n + 1):
        half = r.points[i][3]; deep = .55 + 6.5 * (1 - gulp(i, 0, 12)); row = []
        for k in range(17):
            a = math.pi * k / 16; p = r.spot(i, -math.cos(a) * (half + .02), -.33 - deep * math.sin(a) ** .7); row.append(p + (Vector((0, -1, 0)) * .5 + r.right(i) * -math.cos(a)) * (.5 * lumps(p, 2.2) + .22) * math.sin(a) ** .5 * min(1, deep))
        rows.append(row)
    tip = [r.spot(n, 0, -.5) + (r.spot(n, 0, 0) - r.spot(n - 1, 0, 0)) * .3] * 17; sheet(m, rows + [[(p + t) / 2 + (r.spot(n, 0, 0) - r.spot(n - 1, 0, 0)) * .25 for p, t in zip(rows[-1], tip)], tip])
save(m)

# ---- A rib, standing on the right, and a bone of the back ----------------------------
R = pieces["ribs"]; half, high = R.get("half", 3.2), R.get("high", 4.6)
def along(t): a = math.pi / 2 * t; return Vector((-half * (1 - math.cos(a)) + .5 * math.sin(a * 2), -.4 + high * math.sin(a), 0))
BONE, OLD = "ece2c6", "a89a78"; worn = lambda p: OLD if lumps(p, 3.1) > .12 else BONE
m = Model("rib"); pts = [Vector((.12, -.9, 0))] + [along(k / 26) for k in range(27)]
m.tube(pts, lambda t: (.31 - .13 * t) * (1 + .10 * noise.noise((t * 9, 3, 1))) + .10 * gulp(t, .12, 0) + .05 * gulp(t, .93, 1), worn, "clay", 12); save(m)
m = Model("spine"); m.lathe([(0, -.52), (.40, -.50), (.44, -.42), (.30, -.2), (.28, .2), (.44, .42), (.40, .50), (0, .52)], worn, "clay", 16, turn=(90, 0, 0))
m.tube(curve([(0, .1, .05), (0, .75, .15), (0, 1.35, .42)], 8), lambda t: .19 - .13 * t, worn, "clay", 8)
for s in (-1, 1): m.tube(curve([(0, .02, 0), (s * .5, .12, .05), (s * .85, .02, .16)], 6), lambda t: .15 - .09 * t, worn, "clay", 7)
save(m)

# ---- Plants that glow. How much a part glows is its fourth number ---------------------
for kind in range(4):
    m = Model(f"plant-{kind}"); n = (2, 3, 4, 3)[kind]
    for j in range(n):
        a = TAU * j / n + q.uniform(-.5, .5) + kind; hi = q.uniform(.55, 1.0) if j else 1.05; x, z = math.cos(a), math.sin(a); tip = Vector((x * .36 * hi, hi, z * .36 * hi))
        m.tube(curve([(x * .07, -.35, z * .07), (x * .09, hi * .5, z * .09), tip], 7), lambda t: .036 - .014 * t, "ffffff", "plain", 6, False, lambda p: .10 + .35 * max(0, p[1]))
        r = q.uniform(.13, .20); m.lathe([(0, .62 * r), (.55 * r, .5 * r), (.95 * r, .1 * r), (r, -.15 * r), (.7 * r, -.2 * r), (0, 0)], "ffffff", "plain", 12, tip, extra=1.0)
        for i in range(5): e = i * TAU / 5; m.rod(tip + Vector((.7 * r * math.cos(e), -.15 * r, .7 * r * math.sin(e))), tip + Vector((.85 * r * math.cos(e), -1.2 * r, .85 * r * math.sin(e))), .013, "ffffff", "plain", 4, caps=False)
    save(m)

# ---- The flag that both of them have, and the edge of a hole ---------------------------
m = Model("flag"); m.rod((0, -1.0, 0), (0, 3.6, 0), .05, "fbf6e6", "glow", 8)
m.ball((0, 3.68, 0), .13, "fff2b0", "glow", (12, 8)); m.surface(lambda u, v: (.05 + 1.3 * u, 2.8 + .8 * v, .09 * math.sin(u * 6.5) * u), 14, 2, "ffc24a", "glow"); save(m)
m = Model("hole"); m.lathe([(.70, .012), (.72, .028), (.82, .028), (.86, .004)], "d8d0b4", "clay", 32); save(m)

# ---- The anglerfish, in two halves that turn on its jaw. Its mouth is towards +z --------
HIDE, HIDE2, GUM, IN, TOOTH = "5a2f86", "7a3f9e", "c03058", "5c0f24", "f6edcc"
W, D, HI, Z = 3.6, 4.5, 3.35, .6
def hide(p):
    return HIDE2 if lumps(p, 2.5) > .1 else HIDE
def shell(a, t, k=1.0, up=1.0): s = math.sin(a); c = math.cos(t) ** .8; return Vector((W * k * math.cos(a) * c, up * HI * k * math.sin(t) ** .85, Z + (D if s > 0 else 6.2) * k * s * c))
def half_mouth(m, up):
    tall = 1.0 if up > 0 else .86
    m.surface(lambda u, v: (lambda p: p + p.normalized() * .16 * noise.noise(p * .8))(shell(TAU * u, v * math.pi / 2, 1.0, up * tall)), 60, 16, hide, "skin")
    m.surface(lambda u, v: shell(TAU * u, v * math.pi / 2, .92, up * tall * (.90 if up > 0 else .55)), 40, 10, IN, "flesh"); A = [-.3 + (math.pi + .6) * k / 40 for k in range(41)]
    m.tube([shell(a, 0, .985) for a in A], .24, hide, "skin", 10); m.tube([shell(a, 0, .925) + Vector((0, -.05 * up, 0)) for a in A], .17, GUM, "flesh", 8)
    n = 17 if up > 0 else 16
    for j in range(n):
        a = .06 + j * (math.pi - .12) / (n - 1); L = (.45 + .75 * abs(math.sin(j * 1.9 + (0 if up > 0 else 1)))) * (.7 if 7 <= j <= 9 else 1); b = shell(a, 0, .925); into = Vector((-math.cos(a), 0, -math.sin(a)))
        m.tube(curve([b, b + Vector((0, -up * L * .55, 0)) - into * .05, b + Vector((0, -up * L, 0)) + into * .13], 7), lambda t: .15 * (1 - t) ** .8 + .008, TOOTH, "pearl", 8)
m = Model("angler-top"); half_mouth(m, 1)
for s in (-1, 1):
    e = Vector((s * 1.95, 3.55, 1.7)); m.tube([(s * 1.5, 1.9, .9), e + Vector((0, -.45, -.25))], lambda t: 1.0 - .2 * t, hide, "skin", 14); m.ball(e + Vector((0, -.12, -.18)), .84, hide, "skin", (18, 12)); m.ball(e, .72, "fff3c8", "flesh", (20, 12))
    m.surface(lambda u, v: e + Matrix.Rotation(.24 * s, 3, "Z") @ Matrix.Rotation(-.55 + 1.05 * v, 3, "X") @ Vector((.79 * math.cos(math.pi * u), .79 * math.sin(math.pi * u), 0)), 20, 6, HIDE2, "skin")
    look = Vector((-s * .24, -.10, 1)).normalized(); turn = look.to_track_quat("Z", "Y").to_matrix()
    for r, far, c, kind in ((.50, .74, "c8f03a", "glow"), (.24, .76, "07060c", "plain")):
        m.mesh([tuple(e + turn @ Vector((r * d * math.cos(TAU * k / 20), r * d * math.sin(TAU * k / 20), math.sqrt(far * far - (r * d) ** 2)))) for d in (.02, .5, 1) for k in range(20)], [(j * 20 + k, j * 20 + (k + 1) % 20, (j + 1) * 20 + (k + 1) % 20, (j + 1) * 20 + k) for j in range(2) for k in range(20)], c, kind, True)
    m.surface(lambda u, v: Vector((s * (W * .92 + 2.0 * v), .6 + .16 * math.sin(u * 28) * v + .7 * v, -1.2 - 2.2 * (u - .5) * (1 - .25 * v) - .5 * v)), 36, 6, lambda p: HIDE2 if abs(p[0]) > 4.6 else HIDE, "skin")
for j in range(18): p = shell(q.uniform(.1, 3.0), q.uniform(.15, .75), 1.02); m.ball(p, q.uniform(.08, .2), HIDE2, "skin", (8, 6))
m.tube(curve([(0, .6, -4.2), (0, .5, -6.6), (0, .7, -8.4)], 8), lambda t: 1.7 - 1.3 * t, hide, "skin", 14); m.surface(lambda u, v: (.12 * math.sin(v * 20) * u, .7 + (2 * v - 1) * (.35 + 1.9 * u), -8.2 - 2.2 * u + .7 * abs(2 * v - 1) * -u), 8, 24, HIDE2, "skin")
save(m)
m = Model("angler-jaw"); half_mouth(m, -1); save(m)
m = Model("angler-throat"); m.ball((0, .1, -3.3), (3.05, 2.7, 2.6), lambda p: IN if p[2] > .1 else HIDE, "skin", (24, 16)); save(m)

# ---- The whale. Its back is the green, whose edge is an oval; from there it goes on down --
G = pieces["whale"]; wide, drop, long = G["size"][0] / 2, G["size"][1], G["size"][2] / 2; cup = G["cup"]
def back(x, z): return -drop * (abs(x / wide) ** 4 + .6 * abs(z / long) ** 6) + .012 * min((x - cup[0]) ** 2 + (z - cup[1]) ** 2, 20)
side = lambda z: table(z, [(-25, 0), (-24.6, 1.5), (-23, 3.4), (-19, 5.9), (-13, 7.9), (-5, 9.0), (3, 8.9), (10, 7.6), (17, 5.0), (24, 2.3), (30, 1.0), (31, 0)])
middle = lambda z: table(z, [(-25, -5.6), (-15, -5.4), (0, -5.2), (12, -5.4), (22, -6.4), (31, -7.6)])
belly = lambda z: table(z, [(-25, .3), (-22, 1.6), (-14, 3.6), (0, 5.0), (10, 4.0), (20, 1.8), (31, .5)])
def body(t, v):
    """t goes round it from the nose, v from the edge of the green (0) to the widest (.5) to its keel (1)."""
    a = TAU * t; z = -math.cos(a); z = 3 + 28 * (abs(z) ** .8 * (1 if z > 0 else -1)); s = 1 if math.sin(a) >= 0 else -1; out = Vector((s * side(z), middle(z), z))
    edge = Vector((wide * math.sin(a), 0, -long * math.cos(a))) * .985; edge.y = back(edge.x, edge.z) - .04
    if v < .5: b = v * math.pi; k = math.sin(b); return Vector((edge.x + (out.x - edge.x) * k, out.y + (edge.y - out.y) * math.cos(b), edge.z + (out.z - edge.z) * k))
    b = (v - .5) * math.pi; p = Vector((out.x * math.cos(b), out.y - belly(z) * math.sin(b), z))
    if -21 < z < 4 and .56 < v < .97: p.y += .09 * math.sin(v * 150) * gulp(z, 4, 0) * gulp(z, -21, -18)
    return p
BLUE, BLUE2, PALE, INK = "4a86cc", "3a6cb8", "d8f0fa", "0c1226"
def coat(p):
    pale = p[1] < middle(p[2]) + .1 - .5 * noise.noise(Vector(p) * .4); return PALE if pale else BLUE2 if lumps(p, 1.6) > .05 else BLUE
m = Model("whale"); m.surface(body, 128, 40, coat, "plain")
def skin_at(s, z, v):   # a place on its side, and which way is out
    best = min((k / 2000 for k in range(1000)), key=lambda t: abs(body(t, v).z - z)); f = lambda t, w: Vector((s * abs(body(t, w).x), *body(t, w)[1:])); p = f(best, v); n = (f(best + .004, v) - f(best - .004, v)).cross(f(best, v + .01) - f(best, v - .01)).normalized(); return p, n if n.x * s > 0 else -n
for s in (-1, 1):
    e, n = skin_at(s, -17.5, .46); al = Vector((0, 0, -1)); al = (al - n * al.dot(n)).normalized(); up = n.cross(al); up = up if up.y > 0 else -up
    lid = lambda a, k=1.0: e + al * 1.15 * k * math.cos(a) + up * (-.10 - .52 * k * math.sin(a)) + n * (.36 * math.sin(a) + .05)
    M = Matrix((al, up, n)).transposed(); m.mesh([tuple(e + M @ Vector((1.25 * math.sin(b) * math.cos(TAU * k / 20), .85 * math.sin(b) * math.sin(TAU * k / 20), .42 * math.cos(b)))) for b in (.01, .4, .8, 1.2, 1.57) for k in range(20)], [(j * 20 + k, j * 20 + (k + 1) % 20, (j + 1) * 20 + (k + 1) % 20, (j + 1) * 20 + k) for j in range(4) for k in range(20)], BLUE2, "plain", True)
    m.tube([lid(math.pi * k / 16) for k in range(17)], .07, INK, "plain", 6)
    for j in range(6): a = .35 + j * .49; m.tube([lid(a), lid(a) + n * .26 - up * .26 + al * .2 * math.cos(a)], lambda t: .045 * (1 - .8 * t), INK, "plain", 5)
    m.tube([(lambda p, n: p + n * .02)(*skin_at(s, z, .555 - .035 * gulp(z, -14, -12.5) - .03 * gulp(z, -20, -24.5))) for z in (-12.5, -13.2, -14, -15.5, -17, -18.5, -20, -21.5, -23, -24.2, -24.9)], .06, INK, "plain", 6)
    f, _ = skin_at(s, -8.0, .60)
    m.surface(lambda u, v: f + Vector((s * (-.6 + 6.4 * u - .8 * u * u), -5.2 * u ** 1.25 + .3 * math.sin(math.pi * v), 3.0 * (v - .5) * (1 - .62 * u) + 4.0 * u * u)), 18, 8, lambda p: BLUE, "plain")
    m.surface(lambda u, v: Vector((s * 6.6 * u, -7.4 + .7 * u + .25 * math.sin(math.pi * v), 28.6 + 4.6 * u ** .8 - .6 * u + 3.0 * v * (1 - .85 * u))), 18, 8, lambda p: BLUE2, "plain")
for k in range(90):     # barnacles on its cheeks
    s, z = q.choice((-1, 1)), q.choice((q.gauss(-20, 2), q.uniform(-22, 12))); v = q.uniform(.16, .50)
    if abs(z + 17.5) < 1.9 and v > .33 or z < -23: continue
    p, n = skin_at(s, z, v); r = q.uniform(.10, .26); M = n.to_track_quat("Y", "X").to_matrix(); ring = [(r, -.05), (r * .62, r * .8), (r * .42, r * .8), (r * .3, r * .3), (0, r * .3)]
    m.mesh([tuple(p + M @ Vector((max(a, .001) * math.cos(TAU * i / 9), h, max(a, .001) * math.sin(TAU * i / 9)))) for a, h in ring for i in range(9)], [(j * 9 + i, j * 9 + (i + 1) % 9, (j + 1) * 9 + (i + 1) % 9, (j + 1) * 9 + i) for j in range(4) for i in range(9)], "d6ded8", "clay", False)
save(m)
m = Model("barnacle")
def crust(at, r, h, n): m.lathe([(r * 1.04, -.12), (r, .02), (r * .46, h), (r * .34, h - .03), (r * .24, h * .55), (0, h * .5)], lambda p: "d6ded8" if math.sin(math.atan2(p[2], p[0]) * 5) > -.3 else "9fb0b4", "clay", n, at)
crust((0, 0, 0), .55, .8, 20)
for k in range(6): a = TAU * k / 6 + q.uniform(-.3, .3); crust((.62 * math.cos(a), 0, .62 * math.sin(a)), q.uniform(.10, .17), q.uniform(.1, .16), 10)
save(m)
# Its eyes, for when it wakes up. Their middle is at 0, and where they go is printed.
for s in (-1, 1):
    e, n = skin_at(s, -17.5, .46); al = Vector((0, 0, -1)); al = (al - n * al.dot(n)).normalized(); up = n.cross(al); up = up if up.y > 0 else -up; M = Matrix((al, up, n)).transposed(); m = Model(f"whale-eye-{'left' if s < 0 else 'right'}")
    dome = lambda r, tall, h, c, k, o=0: m.mesh([tuple(M @ Vector((o + r * math.sin(b) * math.cos(TAU * j / 24), tall * math.sin(b) * math.sin(TAU * j / 24), h * math.cos(b)))) for b in (.01, .3, .6, .9, 1.2, 1.57) for j in range(24)], [(i * 24 + j, i * 24 + (j + 1) % 24, (i + 1) * 24 + (j + 1) % 24, (i + 1) * 24 + j) for i in range(5) for j in range(24)], c, k, True)
    dome(1.16, .80, .56, "f8f6ea", "plain"); dome(.62, .62, .66, "6a4a2a", "plain", .18); dome(.36, .36, .70, INK, "plain", .22); dome(.13, .13, .74, "ffffff", "plain", .36); print("eye", [round(v, 2) for v in e]); save(m)
