"""Makes everything that dresses up the S.S. Mulligan, the first underwater hole.
Usage: python tools/models/ship.py courses   (needs bpy, see courses/README.md)

The houses and funnels stand exactly where the solid pieces in underwater_1-ship.json are, and
the hull follows its deck. Run this again after moving any of them."""
import json, math, os, random, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from deep_kit import *
from deep_kit import _At

courses = sys.argv[1]; fresh(); q = random.Random(4)
WHITE, RED, NAVY, BLACK, WOOD, BRASS, DARK, ROPE, ORANGE = "f3efe4", "d43c2c", "1f3f70", "23272f", "8f5128", "d9a548", "17303c", "dccda6", "f08a24"
pieces = {p["id"]: p for p in json.load(open(f"{courses}/underwater_1-ship.json"))["pieces"]}
road = pieces["deck"]["road"]
save = lambda m: m.save(courses, "ship")


# ---- Bits that go on walls. `face` is the way the wall looks, in degrees round from +z ----
def porthole(m, at, face, r=.42):
    with m.at(at, (90, face, 0) if False else (0, face, 0)):
        with m.at((0, 0, 0), (90, 0, 0)):
            m.lathe([(r * .74, 0), (r * .74, .07), (r * .82, .09), (r, .07), (r, 0)], BRASS, "brass", 20); m.lathe([(0, .025), (r * .76, .025)], DARK, "glass", 20)
            for k in range(6): m.ball((r * .88 * math.cos(TAU * k / 6), .08, r * .88 * math.sin(TAU * k / 6)), .028, BRASS, "brass", (6, 4))
def window(m, at, face, wide=1.4, high=1.0):
    with m.at(at, (0, face, 0)):
        m.box((0, 0, .02), (wide, high, .05), DARK, "glass", .0); m.box((0, -high / 2 - .06, .05), (wide + .2, .1, .14), WOOD, "wood", .03)
        for s in (-1, 1): m.box((s * (wide / 2 + .03), 0, .03), (.07, high, .07), WHITE, "paint")
        m.box((0, high / 2 + .03, .03), (wide + .13, .07, .07), WHITE, "paint")
def life_ring(m, at, face, r=.55):
    with m.at(at, (0, face, 0)): m.ring((0, 0, .12), r, .13, [WHITE, RED] * 4, "gloss", (90, 0, 22), 24, 8)
def door(m, at, face):
    with m.at(at, (0, face, 0)):
        m.box((0, 1.25, .03), (1.45, 2.5, .08), WOOD, "wood", .03); m.ball((.52, 1.2, .13), .075, BRASS, "brass", (10, 6)); m.box((0, .04, .1), (1.6, .08, .2), BRASS, "brass", .02)
        for s in (-1, 1): m.box((s * .8, 1.27, .03), (.14, 2.62, .12), WHITE, "paint", .02)
        m.box((0, 2.62, .03), (1.74, .14, .12), WHITE, "paint", .02)
    porthole(m, (at[0] + .07 * math.sin(math.radians(face)), at[1] + 1.85, at[2] + .07 * math.cos(math.radians(face))), face, .36)
def rail(m, line, high=.95):
    for y, r, c, k in ((high, .055, WOOD, "wood"), (high * .52, .03, WHITE, "gloss")): m.tube([(x, h + y, z) for x, h, z in line], r, c, k, 6)
    for a, b in zip(map(Vector, line), map(Vector, line[1:])):
        n = max(1, round((b - a).length / 1.6))
        for k in range(n): p = a.lerp(b, k / n); m.rod(p, p + Vector((0, high, 0)), .032, WHITE, "gloss", 5)
def block(m, piece, roof=RED, over=.35, thick=.16):
    """A house on deck, exactly as big as the solid piece."""
    x, y, z = piece["at"]; w, h, d = piece["size"]
    m.box((x, y, z), (w, h, d), WHITE, "paint", .05); m.box((x, y + h / 2 + thick / 2 - .01, z), (w + 2 * over, thick, d + 2 * over), roof, "paint", .06)
    m.box((x, y - h / 2 + .13, z), (w + .06, .22, d + .06), RED, "paint", .02)
    return x - w / 2, x + w / 2, y - h / 2, y + h / 2, z - d / 2, z + d / 2
def cowl(m, at, turn=0, k=1.0, r=.45):
    """A vent like a trumpet, with its mouth towards -z."""
    with m.at(at, (0, turn, 0), k):
        line = curve([(0, 0, 0), (0, 1.0, 0), (0, 1.62, -.05), (0, 2.05, -.42), (0, 2.12, -.95)], 18)
        m.tube(line, lambda t: r * (1 if t < .5 else 1 + 1.05 * ((t - .5) / .5) ** 1.6), WHITE, "paint", 20, False); e = line[-1]; w = (line[-1] - line[-2]).normalized()
        with m.at(e, (math.degrees(math.atan2(w.z, w.y)), 0, 0)): m.ring((0, 0, 0), r * 2.05, .07, [RED], "paint", (0, 0, 0), 24, 8); m.lathe([(0, -.62), (r * 1.25, -.6), (r * 1.6, -.25), (r * 2.0, -.01)], RED, "paint", 20); m.lathe([(0, -.55), (r * 1.2, -.54)], "2a1512", "plain", 20)
        m.lathe([(r * 1.35, 0), (r * 1.35, .08), (r * 1.02, .14)], WHITE, "paint", 20)

# ---- The two houses --------------------------------------------------------------
m = Model("house-1"); x0, x1, y0, y1, z0, z1 = block(m, pieces["house-1"])
for z in (-22.5, -25.7, -28.9, -32.1, -35.3, -38.5, -41.7): porthole(m, (x0, 2.6, z), -90)
for z in (-24, -30, -36, -42): porthole(m, (x1, 2.6, z), 90)
for x in (-1.0, 8.4): porthole(m, (x, 2.6, z1), 0)
door(m, (3.75, 0, z1), 0); life_ring(m, (6.3, 2.1, z1), 0); life_ring(m, (.95, 2.1, z1), 0); life_ring(m, (x0, 1.5, -30.5), -90); life_ring(m, (x0, 1.5, -40.1), -90); door(m, (x0, 0, -36.9), -90)
for x in (-1, 2.4, 5.4, 8.6): porthole(m, (x, 2.6, z0), 180)
m.words("S.S. MULLIGAN", NAVY, .62, "gloss", (3.75, 3.85, z1 + .02), deep=.03)
rail(m, [(-3.2, 4.75, -44.6), (-3.2, 4.75, -19.3), (10.7, 4.75, -19.3), (10.7, 4.75, -44.6), (-3.2, 4.75, -44.6)]); save(m)

m = Model("house-1-top"); x0, x1, y0, y1, z0, z1 = block(m, pieces["house-1-top"])
for x in (.3, 2.6, 4.9, 7.2): window(m, (x, 6.4, z1), 0, 1.7, 1.15); window(m, (x, 6.4, z0), 180, 1.7, 1.15)
for z in range(-40, -22, 3): porthole(m, (x0, 6.4, z), -90); porthole(m, (x1, 6.4, z), 90)
rail(m, [(-1.4, 7.95, -42.2), (-1.4, 7.95, -21.8), (8.9, 7.95, -21.8), (8.9, 7.95, -42.2), (-1.4, 7.95, -42.2)], .85)
cowl(m, (.6, 7.9, -31.5), 200, .9); cowl(m, (6.9, 7.9, -31), 160, .9); save(m)

m = Model("funnel")      # about its own middle, 6 tall, standing on -3
m.lathe([(2.15, -3.0), (2.15, -2.75), (1.86, -2.5), (1.833, -.1)], RED, "gloss", 36); m.lathe([(1.833, -.1), (1.82, 1.0)], WHITE, "gloss", 36)      # on top of each other, never one in the other
m.lathe([(1.82, 1.0), (1.93, 1.02), (1.93, 1.2), (1.82, 1.22)], RED, "gloss", 36); m.lathe([(1.82, 1.2), (1.82, 3.9)], BLACK, "gloss", 36)
m.lathe([(1.82, 3.9), (2.0, 3.94), (2.0, 4.14), (1.6, 4.14), (1.55, 3.2), (0, 3.2)], BLACK, "gloss", 36)
for k in range(4): m.rod((1.95 * math.cos(k * 1.57 + .8), 3.3, 1.95 * math.sin(k * 1.57 + .8)), (4.2 * math.cos(k * 1.57 + .8), -2.9, 4.2 * math.sin(k * 1.57 + .8)), .025, ROPE, "plain", 4)
save(m)

m = Model("house-2"); x0, x1, y0, y1, z0, z1 = block(m, pieces["house-2"])
for z in (-70, -73.2, -76.4, -79.6, -82.8): porthole(m, (x1, 2.6, z), 90); 
for x in (-9, -6.8, -1.5, .9): porthole(m, (x, 2.6, z1), 0); porthole(m, (x, 2.6, z0), 180)
door(m, (-4.05, 0, z1), 0); door(m, (-4.05, 0, z0), 180); life_ring(m, (-9.4, 1.35, z0), 180); life_ring(m, (1.4, 1.35, z1), 0); life_ring(m, (x1, 1.35, -78), 90)
save(m)
m = Model("bridge"); x0, x1, y0, y1, z0, z1 = block(m, pieces["bridge"], over=.0, thick=.02)
for k in range(5): window(m, (-8.1 + 2.1 * k, 6.35, z1), 0, 1.75, 1.2); window(m, (-8.1 + 2.1 * k, 6.35, z0), 180, 1.75, 1.2)
for k in range(5): window(m, (x0, 6.35, -72.6 - 2.2 * k), -90, 1.8, 1.2); window(m, (x1, 6.35, -72.6 - 2.2 * k), 90, 1.8, 1.2)
r = pieces["bridge-roof"]; m.box(r["at"], r["size"], RED, "paint", .12); m.box((r["at"][0], 7.68, r["at"][2]), (13.08, .1, 14.08), WHITE, "paint", .03)
m.lathe([(.5, 0), (.5, .3), (.2, .4), (.2, 1.0)], BRASS, "brass", 16, (-7.5, 8.2, -80)); m.ball((-7.5, 9.35, -80), (.5, .5, .35), BRASS, "brass"); m.ball((-7.5, 9.35, -80.12), (.42, .42, .34), "fff2c0", "glow")
rail(m, [(-10.2, 8.2, -83.8), (-10.2, 8.2, -70.2), (2.4, 8.2, -70.2), (2.4, 8.2, -83.8), (-10.2, 8.2, -83.8)], .8); save(m)

# ---- Masts and flags -------------------------------------------------------------
m = Model("rigging"); top = (-3.9, 21.5, -78.4)
m.rod((-3.9, 8.1, -77), top, .2, WOOD, "wood", 10, .1); m.rod((-7.0, 17, -77.9), (-.8, 17, -77.9), .09, WOOD, "wood", 8); m.ball((-3.9, 21.6, -78.4), .17, BRASS, "brass", (10, 6)); m.lathe([(.9, 0), (.95, .8), (.88, .8), (.85, .08), (0, .08)], WHITE, "paint", 14, (-3.9, 15.0, -77.7))
m.rod((-9.3, 0, .3), (-9.3, 7.5, .5), .09, WOOD, "wood", 8)
def bunting(a, b, sag, gap=.95):
    a, b = Vector(a), Vector(b); n = int((b - a).length / gap); line = [a.lerp(b, t / (2 * n)) - Vector((0, sag * 4 * (t / (2 * n)) * (1 - t / (2 * n)), 0)) for t in range(2 * n + 1)]; m.tube(line[::2] + [line[-1]], .022, ROPE, "plain", 3, False); way = (b - a).normalized() * .33
    for k in range(n): p = line[2 * k + 1]; tip = p + Vector((0, -.85, 0)); m.mesh([p - way, p + way, tip], [(0, 1, 2)], ("e8402f", "ffc93a", "2f8fd8", "f6f3ea", "35a35a")[k % 5], "cloth", False, lambda v, y=p.y: 1.0 if v[1] < y - .5 else 0.0)
bunting(top, (3.75, 14.2, -40.2), 2.0); bunting((3.75, 14.2, -23.6), (-9.3, 7.4, .5), 2.6); bunting(top, (-3.6, 4.0, -116.5), 2.0); save(m)

# ---- The hull, which hugs the outside of the deck ----------------------------------
def outside(i, side):
    """How far out the deck's wall reaches at a point, and how high it is."""
    i = max(0, min(len(road) - 1, i)); edge, high = road[i][3], road[i][5 if side < 0 else 6]
    bend = math.radians(84) * max(0, min(1, (high - .5) / 1.2)); return edge + math.sin(bend) * 1.8 + (.42 if high > .1 else .05), max(high, -.02 if high > .1 else 0), edge
def ease(t): t = max(0, min(1, t)); return t * t * (3 - 2 * t)
END = len(road) - 1; TIP = END + 7.0
def skin(s, v, side, out=0.0):
    """s in metres from the stern, v from 0 at the top edge to 1 at the keel."""
    wide, high, _ = outside(round(s), side)
    if s > END: t = (s - END) / (TIP - END); wide = wide * (1 - t ** 1.25) + .12; high = high * (1 - ease(t * 6)) - .45 * ease(t * 6)
    y = high + (-11.5 - high) * v; deep = max(0, -y / 11.5)
    wide *= (1 - .42 * deep ** 2.4) * (1 - .30 * deep * ease((s - 70) / 50))
    return (side * (wide + out), y, -s + (0 if s < 60 else 5.0 * deep * ease((s - 80) / 45)) - (0 if s > 12 else 3.2 * deep * (1 - s / 12)))
m = Model("hull"); rows = [k * 1.0 for k in range(END + 1)] + [END + 7 * t for t in (.05, .12, .22, .34, .46, .58, .7, .8, .88, .95, 1)]
bands = [(None, -1.25, WHITE), (-1.25, -1.5, "e8c35a"), (-1.5, -6.1, NAVY), (-6.1, -6.45, WHITE), (-6.45, -11.5, RED)]
for side in (-1, 1):
    for a, b, colour in bands:
        n = 3 if colour in (NAVY, RED) else 2 if a is None else 1; pts = []
        for s in rows:
            _, high, _ = outside(round(s), side); high = high if s <= END else skin(s, 0, side)[1]
            for k in range(n + 1): y = (high if a is None else a) + (b - (high if a is None else a)) * k / n; pts.append(skin(s, (y - high) / (-11.5 - high), side, .03 if colour == "e8c35a" else 0))
        w = n + 1; m.mesh(pts, [(i * w + k, (i + 1) * w + k, (i + 1) * w + k + 1, i * w + k + 1) for i in range(len(rows) - 1) for k in range(n)], colour, "paint", True)
    # a wooden cap on top of the wall, just wide enough to hide where it meets the hull
    run = []
    def cap(run):
        if len(run) > 1: m.mesh([p for r in run for p in r], [(i * 4 + k, (i + 1) * 4 + k, (i + 1) * 4 + (k + 1) % 4, i * 4 + (k + 1) % 4) for i in range(len(run) - 1) for k in range(4)] + [(0, 1, 2, 3), tuple(len(run) * 4 - 1 - k for k in range(4))], WOOD, "wood")
    for i in range(END + 1):
        wide, high, edge = outside(i, side)
        if high < .1: cap(run); run = []; continue
        a, b = wide - .47, wide + .06; run.append([(side * a, high - .03, -i), (side * a, high + .05, -i), (side * b, high + .05, -i), (side * b, high - .03, -i)])
    cap(run)
    for s in range(8, 84, 4): x, y, z = skin(s, (2.6 + outside(s, side)[1]) / (11.5 + outside(s, side)[1]), side); porthole(m, (x, y, z), 90 * side, .5)
    for j, ch in enumerate("S.S. MULLIGAN"):
        s = 97 + side * (6 - j) * 1.4 * (-1)
        if ch == " ": continue
        v = lambda y: (outside(round(s), side)[1] - y) / (11.5 + outside(round(s), side)[1]); p, a, b, u, d = [Vector(skin(s_, v(y_), side, .03)) for s_, y_ in ((s, -2.9), (s - 1, -2.9), (s + 1, -2.9), (s, -2.2), (s, -3.6))]
        across = (b - a).normalized() * -side * -1; up = (u - d).normalized(); out = across.cross(up).normalized(); up = out.cross(across); mat = Matrix((across, up, out)).transposed().to_4x4(); mat.translation = p
        with _At(m, mat): m.words(ch, "ffe9a8", 1.9, "gloss", deep=.05)
for a, b, colour in bands:      # the stern
    v = lambda y: (outside(0, 1)[1] - y) / (11.5 + outside(0, 1)[1]); a = -.03 if a is None else a
    m.mesh([tuple(Vector(skin(0, v(y), side)) + Vector((0, 0, .01))) for y in (a, b) for side in (-1, 1)], [(0, 1, 3, 2)], colour, "paint")
m.words("S.S. MULLIGAN", "ffe9a8", 1.5, "gloss", (0, -2.6, -.66), (15.5, 0, 0), .04); m.words("LOST BALLS, 1923", "ffe9a8", .7, "gloss", (0, -4.0, -1.05), (15.5, 0, 0), .04)
m.mesh([(side * (outside(i, side)[2]) * .93, -5.0, -i) for i in range(1, END) for side in (-1, 1)], [(2 * i, 2 * i + 1, 2 * i + 3, 2 * i + 2) for i in range(END - 2)], "10161c", "plain")
save(m)

# ---- Things in many places ---------------------------------------------------------
m = Model("lifeboat")      # as big as the solid one: 2.66 wide, 5.1 long, with its top edge at 0
def side_of(u, v): e = abs(2 * u - 1); w = max(0, 1 - e ** 2.8) ** .55; return (1.3 * math.sin((v - .5) * math.pi) * w, .02 + .22 * e ** 3 - 1.42 * math.cos((v - .5) * math.pi) * max(.0, 1 - e ** 4) ** .5, 5.2 * (u - .5))
m.surface(side_of, 26, 14, ORANGE, "gloss"); m.surface(lambda u, v: (lambda p: (p[0] * .93, p[1] * .92 + .02, p[2] * .97))(side_of(u, v)), 26, 14, "c96a18", "wood")
for s in (0, 1): m.tube([side_of(u / 26, s) for u in range(27)], .085, WHITE, "gloss", 6)
for z in (-1.5, 0, 1.5): m.box((0, -.32, z), (2.2, .07, .42), WOOD, "wood", .02)
for s in (-1, 1): m.words("FORE", WHITE, .72, "gloss", (s * 1.235, -.42, 0), (12, 90 * s, 0), .05)
save(m)
m = Model("davit")      # stands at 0 and reaches 2 out towards -x, 6 up
m.tube(curve([(0, -1.6, 0), (0, 2.6, 0), (-.25, 4.3, 0), (-1.0, 5.0, 0), (-2.0, 5.1, 0)], 22), .13, WHITE, "gloss", 10); m.ball((-2.0, 5.0, 0), .2, BRASS, "brass", (10, 6)); m.lathe([(.3, 0), (.3, .12), (.16, .2)], RED, "gloss", 14); save(m)
m = Model("cowl"); cowl(m, (0, 0, 0), 0, 1.18, .58); save(m)
m = Model("capstan")      # .8 across and 1.1 high, about its middle
m.lathe([(.8, -.55), (.8, -.4), (.55, -.32), (.5, .12), (.74, .22), (.8, .34), (.74, .47), (.5, .55), (0, .56)], "f0b429", "gloss", 30)
for k in range(5): m.ring((0, -.27 + k * .085, 0), .555, .05, [ROPE], "cloth", (0, 0, 0), 24, 6)
for k in range(6): m.ball((.6 * math.cos(k * TAU / 6), .5, .6 * math.sin(k * TAU / 6)), .06, BRASS, "brass", (8, 5))
save(m)

m = Model("chair")      # .95 wide, .8 high, 1.9 long; the back is at -z
for s in (-1, 1):
    x = s * .42; m.rod((x, .3, .92), (x, .42, -.35), .035, WOOD, "wood", 6); m.rod((x, .4, -.2), (x, .92, -.92), .035, WOOD, "wood", 6); m.rod((x, .02, .7), (x, .36, .3), .032, WOOD, "wood", 6); m.rod((x, .02, -.75), (x, .42, -.25), .032, WOOD, "wood", 6)
for z, y in ((.9, .3), (-.9, .91), (-.72, .04)): m.rod((-.42, y, z), (.42, y, z), .03, WOOD, "wood", 6)
def sling(u): return (.31 - .03 * math.sin(u * 5) + .09 * u, .88 - 1.9 * u * .62) if u < .6 else (.36 + (u - .6) * 1.36, .17 - (u - .6) * 2.66)
for k in range(7): m.surface(lambda u, v: (-.385 + .11 * (k + v), *sling(u)), 12, 1, WHITE, "stripe", True, 1.0 if k % 2 == 0 else 0.0)
save(m)

m = Model("piano")      # 2.6 wide, 2.4 deep, its keys at +z
line = [(-1.28, 1.15), (1.28, 1.15), (1.28, .2), (1.2, -.25), (.75, -.5), (.45, -.85), (.1, -1.12), (-.5, -1.2), (-1.1, -1.05), (-1.28, -.7)]
def slab(y0, y1, k=1.0, front=1.15): n = len(line); m.mesh([(x * k, y, min(z, front) * k) for y in (y0, y1) for x, z in line], [tuple(range(n)), tuple(range(n, 2 * n))[::-1]] + [(i, n + i, n + (i + 1) % n, (i + 1) % n) for i in range(n)], "101116", "gloss")
slab(1.0, 1.5, 1, .62); m.box((0, 1.1, .9), (2.56, .2, .55), "101116", "gloss", .04)
for s in (-1, 1): m.box((s * 1.2, 1.25, .88), (.16, .3, .55), "101116", "gloss", .04)
m.box((0, 1.215, .93), (2.2, .05, .4), "fffdf2", "gloss", .01)
for k in range(21):
    if k % 7 not in (2, 6): m.box((-1.02 + k * .1, 1.26, .86), (.055, .05, .24), "101116", "gloss")
with m.at((-1.28, 1.51, 0), (0, 0, 33)):
    with m.at((1.28, 0, 0)): slab(0, .05, 1, .62)
m.rod((.75, 1.5, 0), (.55, 2.75, 0), .03, BRASS, "brass", 6); m.box((0, 1.52, -.1), (2.1, .02, 1.3), "b98a3a", "brass")
for x, z in ((-1.0, .85), (1.0, .85), (-.3, -.85)): m.lathe([(.13, 0), (.1, .12), (.07, .3), (.13, .85), (.16, 1.0)], "101116", "gloss", 12, (x, .02, z)); m.ball((x, .08, z), .085, BRASS, "brass", (8, 5))
save(m)

# ---- Out at sea --------------------------------------------------------------------
for n in range(3):      # a stack of rock 1 wide and 1 high, with its foot at 0 and more below
    m = Model(f"rock-{n}"); b = bmesh.new(); bmesh.ops.create_icosphere(b, subdivisions=5, radius=1); o = Vector((n * 3.3 + 1, 1, 5)); pts = []
    for v in b.verts:
        c = v.co.copy(); t = (c.z + 1) / 2; a = Vector((c.x, c.y, 0)); a = a.normalized() * min(1, a.length * 1.35) if a.length > 1e-4 else a
        k = 1 + .26 * noise.noise(Vector((c.x * 1.3, c.y * 1.3, t * 1.2)) + o) + .15 * noise.noise(Vector((c.x * 3.4, c.y * 3.4, t * 1.6)) + o) + .07 * noise.noise(Vector((c.x * 8, c.y * 8, t * 7)) + o) + .03 * math.sin(t * 32 + 3 * noise.noise(c * 1.5 + o))
        pts.append((a.x * (1.08 - .5 * t ** .8) * k, -.22 + 1.2 * t + .1 * t * noise.noise(Vector((c.x * 1.6, c.y * 1.6, 3)) + o), a.y * (1.08 - .5 * t ** .8) * k))
    m.mesh(pts, [[v.index for v in f.verts] for f in b.faces], "c4aa88", "stack", True); b.free(); save(m)
for n in range(2):
    m = Model(f"cloud-{n}"); q = random.Random(n + 2)
    for k in range(11): u = q.uniform(-1, 1); r = (.42 - .24 * abs(u)) * q.uniform(.75, 1.15); m.blob(k + n * 20, 3, "ffffff", "cloud", .42, (r, r * .85, r), (u, r * .45 + q.uniform(0, .12), q.uniform(-.18, .18)))
    save(m)
m = Model("puff"); m.blob(3, 3, "ffffff", "cloud", .4); save(m)
