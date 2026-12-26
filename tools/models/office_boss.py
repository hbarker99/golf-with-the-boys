"""Makes the finished look of "Office 6: The boss's office".
Usage: python tools/models/office_boss.py courses   (needs bpy, see courses/README.md)"""
import sys
from office_kit import *
from office_carts import golf_cart
from office_room import NAVY, chair, clock, lamp, plant, poster, shell

P = start(sys.argv[1], "office_6-boss")
S, HERE, FLOOR = .32, Matrix.Identity(4), -1.28
OAK, GOLD, BLACK, INK, PAGE = mat("7a3220", .3, "wood"), steel("f2b83c", .2), vinyl("22252c", .35), vinyl(NAVY), mat("fff6e0", .8)
TOP = P["desk"]["at"][1] + P["desk"]["size"][1] / 2

# ---- The desk ------------------------------------------------------------------------
with part("desk", shade=8, world=True):
    w, h, l = P["desk"]["size"]; x, y = P["desk"]["at"][0], -P["desk"]["at"][2]; x0, x1, y0, y1 = x - w / 2, x + w / 2, y - l / 2, y + l / 2
    def top(): worktop(x0, x1, y0, y1, OAK, vinyl("5c2216", .3), step=.8, thick=h)
    group(top, (0, 0, TOP))
    for a in (y0 + 6, y1 - 6):
        box(x, a, FLOOR, w - 3, 9, TOP - h - FLOOR, OAK, .3, step=3)
        for k in range(3): box(x1 - 1.4, a, FLOOR + 3 + k * 6.4, .5, 7.4, 5.6, vinyl("8f3f28", .3), .2); ball(x1 - 1.0, a, FLOOR + 5.8 + k * 6.4, .4, GOLD, n=14, rings=8)
with part("blotter", floor=TOP):
    w, h, l = P["blotter"]["size"]; box(0, 0, 0, w, l, .1, mat("2c6f80", .7), .04, step=1); box(0, 0, 0, w + .5, l + .5, .06, vinyl("5c2216"), .03)
    text("THINGS TO DO:\n1. Golf", -w * .18, l * .12, .112, .9, PAGE)
with part("plate", floor=TOP):
    w, h, l = P["plate"]["size"]; box(0, 0, 0, w, l, h, GOLD, .15); text("THE BOSS", 0, -l / 2 - .02, h * .5, 1.05, BLACK, (90, 0, 0)); text("THE BOSS", 0, l / 2 + .02, h * .5, 1.05, BLACK, (90, 0, 180))
with part("books", floor=TOP):
    w, h, l = P["books"]["size"]
    for i, (c, words, far) in enumerate((("3a7fd0", "WHO MOVED MY TEE?", .32), ("e2412f", "THE 7 HABITS OF PEOPLE WHO PUTT", .36), ("4fb286", "SAYING NO", .32))):
        z = h * (0, .32, .68)[i]; t = h * far
        box(0, 0, z + .02, w - .3, l - .3, t - .04, PAGE, .02)
        for b in (z, z + t - .16): box(0, 0, b, w, l, .16, vinyl(c), .05)
        box(w / 2 - .12, 0, z, .24, l, t, vinyl(c), .08); text(words, w / 2 + .02, 0, z + t / 2, .62 if len(words) < 20 else .46, PAGE, (90, 0, 90))
    text("SAYING NO", 0, 0, h + .012, 1.1, PAGE, (0, 0, 90))
with part("in-tray", floor=TOP):
    w, h, l = P["in-tray"]["size"]; box(0, 0, 0, w, l, h, vinyl("e8744f"), .3); box(0, 0, h - .05, w - .8, l - .8, .2, PAGE, .02); text("IDEAS\n(ignored)", 0, 0, h + .17, 1.2, INK); text("IDEAS", 0, -l / 2 - .02, h * .5, 1.2, PAGE, (90, 0, 0))
with part("pen", floor=TOP):
    w, h, l = P["pen"]["size"]; r = h / 2; tube([(0, -l / 2, r), (0, l / 2 - .9, r)], r, BLACK, smooth=False, sides=5); cyl(0, l / 2 - .9, r, r, .9, GOLD, 0, (-90, 0, 0), top=.05); ring(0, l * .1, r, r, .06, GOLD, (90, 0, 0)); box(0, -l * .3, h - .06, .12, 2.4, .12, GOLD, .04)
with part("trophy", floor=TOP):
    r, h = P["trophy"]["size"][0] / 2 if "size" in P["trophy"] else P["trophy"]["radius"], 5 * S
    cyl(0, 0, 0, r, h, BLACK, .2, n=40); lathe(0, 0, h, [(1.1, 0), (.4, .6), (.35, 2.2), (1.3, 3.4), (1.85, 6), (1.7, 6), (1.1, 3.6), (.01, 3.2)], GOLD, 36)
    for s in (-1, 1): tube([(s * 1.7, 0, h + 5.5), (s * 2.8, 0, h + 5.2), (s * 2.6, 0, h + 3.9), (s * 1.3, 0, h + 3.5)], .16, GOLD)
    for i, ch in enumerate("BEST BOSS"): a = (i - 4) * .27; text(ch, (r + .02) * math.sin(a), -(r + .02) * math.cos(a), h * .62, .44, GOLD, (90, 0, math.degrees(a)))
    for i, ch in enumerate("(my vote)"): a = (i - 4) * .2; text(ch, (r + .02) * math.sin(a), -(r + .02) * math.cos(a), h * .3, .3, GOLD, (90, 0, math.degrees(a)))

# ---- Newton's cradle, as gadgets/newtons_cradle.gd has it --------------------------------
p = P["cradle"]; r, high, n = p["radius"], p["high"], p["count"]; long = r * n * 2 + 2.4; chrome = steel("e8edf2", .1)
with part("cradle", floor=TOP):
    for y in (-2.1, 2.1): tube([(-long / 2, y, 0), (-long / 2, y, high - .5), (-long / 2 + .5, y, high), (long / 2 - .5, y, high), (long / 2, y, high - .5), (long / 2, y, 0)], .16, chrome, smooth=False, sides=5)
    for x in (-long / 2, long / 2):
        for y in (-2.1, 2.1): cyl(x, y, 0, .4, .14, BLACK, .04)
for i in range(n):
    with part("cradle", f"balls-{i}", HERE, shade=0):
        down = -(high - r - .06); ball(0, 0, down, r, chrome, n=36, rings=20); cyl(0, 0, down + r - .05, .16, .2, chrome, .03, n=12)
        for s in (-1, 1): tube([(0, s * 2.1, 0), (0, 0, down + r + .1)], .025, INK, smooth=False, sides=1)

# ---- The organisation chart, the same sheet as gadgets/paper_slide.gd ----------------------
p = P["slide"]; pts = [Vector((a, -c, b)) for a, b, c in p["path"]]; wide, curl = p["wide"], p["curl"]
line = []
for i in range(len(pts) - 1):
    a, b, c, d = pts[max(i - 1, 0)], pts[i], pts[i + 1], pts[min(i + 2, len(pts) - 1)]
    for k in range(8): t = k / 8; line.append(.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t ** 3))
line.append(pts[-1])
def step(a, b, x): t = min(1, max(0, (x - a) / (b - a))); return t * t * (3 - 2 * t)
def frame(i):
    way = (line[min(i + 1, len(line) - 1)] - line[max(i - 1, 0)]).normalized(); across = way.cross(Vector((0, 0, 1))).normalized()
    return way, across, across.cross(way)
rows = []
for i, at in enumerate(line):
    way, across, up = frame(i); f = i / len(line); rise = curl * step(0, .12, f) * (1 - .75 * step(.86, 1, f))
    rows.append([at + across * s * (wide / 2 + math.sin(t) * curl) + up * (1 - math.cos(t)) * rise + Vector((0, 0, .01)) for s in (-1, 1) for t in [math.pi / 2 * (k if s > 0 else 5 - k) / 5 for k in range(6)]])
def sheet(rows, m): n = len(rows[0]); return mesh([q for row in rows for q in row], [(i * n + k, i * n + k + 1, (i + 1) * n + k + 1, (i + 1) * n + k) for i in range(len(rows) - 1) for k in range(n - 1)], m, True)
def stripe(u0, u1, i0, i1, m, up=.02): sheet([[line[i] + frame(i)[1] * u + frame(i)[2] * up for u in (u0, u1)] for i in range(i0, i1 + 1)], m)
def on(words, u, i, size, m):
    way, across, up = frame(i); o = text(words, 0, 0, 0, size, m); o.rotation_euler = Matrix((across, way, up)).transposed().to_euler(); o.location = line[i] + across * u + up * .06
with part("slide", floor=0, shade=3):
    sheet(rows, mat("fff6e0", .8, "paper"))
    line_m = vinyl(NAVY, .7)
    stripe(-1.5, 1.5, 9, 12, mat("ffb958", .7), .03); on("THE BOSS", 0, 11, .5, INK)
    stripe(-.05, .05, 12, 47, line_m)
    for row, i in enumerate((17, 23, 29, 35)):
        stripe(-1.7, 1.7, i, i + 1, line_m)
        for s in (-1, 1): stripe(s * 1.7 - .75, s * 1.7 + .75, i, i + 3, mat(("93c3fa", "ff9dbb", "8fd0cf", "ffd84a")[row], .7), .03); on("KEVIN" if (row, s) != (2, 1) else "ALSO\nKEVIN", s * 1.7, i + 2, .4 if (row, s) != (2, 1) else .3, INK)
    stripe(-1.1, 1.1, 46, 49, mat("e2412f", .7), .035); on("YOU", 0, 48, .7, PAGE)

# ---- The floor -----------------------------------------------------------------------
with part("rug", world=True, alone=True, shade=16):
    w, h, l = P["rug"]["size"]; x, y = P["rug"]["at"][0], -P["rug"]["at"][2]
    plate(x - w / 2, x + w / 2, y - l / 2, y + l / 2, 0, mat("c9502f", 1, "cloth"), 1.5); box(x, y, FLOOR, w, l, -FLOOR - .01, mat("a63d24", 1, "cloth"), 0)
    q = random.Random(2)
    for s in (-1, 1):
        for i in range(int(w / .7)): box(x - w / 2 + .35 + i * .7, y + s * (l / 2 + .9), FLOOR, .35, 1.9, .3, PAGE, .1, (0, 0, q.uniform(-14, 14)))
with part("mat", world=True, alone=True, shade=5):
    w, h, l = P["mat"]["size"]; x, y = P["mat"]["at"][0], -P["mat"]["at"][2]; z = h + .003
    plate(x - w / 2, x + w / 2, y - l / 2, y + l / 2, z, mat("3fa35c", 1, "cloth"), .8); box(x, y, .001, w, l, h - .004, mat("2d7d45", 1, "cloth"), 0)
    for i in range(5): plate(x - w / 2 + .3, x + w / 2 - .3, y - l / 2 + 7 + i * 11, y - l / 2 + 7.2 + i * 11, z + .008, PAGE, 3)
    for i, words in enumerate(("30%  EFFORT", "60%  EFFORT", "AVERAGE", "MANAGEMENT")): text(words, x + w / 2 - .7, y - l / 2 + 18.9 + i * 11, z + .01, .8, PAGE, align="RIGHT")
with part("case", floor=0):
    w, h, l = P["case"]["size"]; hide = vinyl("7a3d22", .3); box(0, 0, 0, w, l, h, hide, .5, step=1.2, seg=4)
    for s in (-1, 1):
        box(0, s * (l / 2 - .01), h * .5, w - .3, .1, .1, GOLD, 0)
        for x in (-1, 1): box(x * w * .28, s * l / 2, h * .62, .9, .24, .7, GOLD, .08)
    tube([(-1.3, 0, h - .1), (-1.2, 0, h + .8), (1.2, 0, h + .8), (1.3, 0, h - .1)], .24, hide, smooth=False, sides=4)
    text("TOP SECRET", 0, -l / 2 - .02, h * .32, .8, GOLD, (90, 0, 0)); text("(sandwiches)", 0, -l / 2 - .02, h * .2, .45, GOLD, (90, 0, 0))
for i in range(5):
    with part(f"big-{i}", floor=P[f"big-{i}"]["at"][1], shade=0):
        r = P[f"big-{i}"]["radius"]; ball(0, 0, 0, r, vinyl("fffdf6", .25), n=32, rings=18); dent = vinyl("ddd6c6", .5)
        for k in range(110):
            z = 1 - 2 * (k + .5) / 110; a = k * 2.39996; o = math.sqrt(1 - z * z); v = Vector((o * math.cos(a), o * math.sin(a), z))
            d = lathe(0, 0, 0, [(.055, 0), (.055, .006)], dent, 8); d.location = v * (r - .001); d.rotation_euler = v.to_track_quat("Z", "Y").to_euler()

# ---- The boss ------------------------------------------------------------------------
from office_shoe import shoe
for id in ("shoe-left", "shoe-right"): shoe(P[id], id)
with part("putter", "club", HERE, shade=0):
    w, h, d = P["putter"]["size"]; box(0, 0, .08, w, d, h, steel("dfe4ea", .15), .4, seg=5); box(0, .1, h + .07, .12, d - .4, .03, BLACK, 0); box(0, -d / 2 - .01, .3, w * .6, .04, h * .55, BLACK, .02)
    tube([(-1.5, .2, h), (-1.7, .4, h + 1.6), (-3.2, .6, 8), (-6.6, .8, 27)], .24, steel("dfe4ea", .15), smooth=False, sides=5)

# ---- The machine ---------------------------------------------------------------------
for id in ("machine-base", "machine-back"): swap(id, BLACK, .1)
for id in ("side-left", "side-right"):
    with part(id): like(id, BLACK, .25); w, h, l = P[id]["size"]; box(0, 0, h - .02, .16, l - .6, .06, glow("ffd84a", .8), .02)
for id, words in (("flap-left", "FUN FOR EXECUTIVES"), ("flap-right", "KEEP AWAY FROM KEVIN")):
    with part(id): like(id, mat("cf9a5e", .9), .06); w, h, l = P[id]["size"]; text(words, *((w / 2 + .015, 0) if id == "flap-left" else (-w / 2 - .015, 0)), h * .5, .72, INK, (90, 0, 90 if id == "flap-left" else -90))
with part("return", floor=P["return"]["at"][1]):
    w, h, d = P["return"]["size"]; box(0, d, 0, w + 1.2, .8, h * 2 + 3, BLACK, .3); box(0, d - .41, .05, w - .5, .06, h - .05, vinyl("050506", .9), 0)
    for i in range(12): box(-w / 2 + .6 + i * (w - 1.2) / 11, d - .5, h - .5, .7, .06, .5, vinyl("3a3d45", .6), .02)
    box(0, d - .4, h + .7, w - .6, .05, 1.7, vinyl("0d0e12", .3), .02)

# ---- The room --------------------------------------------------------------------------
shell(-60, 46, -86, 122, FLOOR, 90, side=-1, wall="4c8068", low="6e2f1f", carpet="e07a55")
with part():
    orange = vinyl("f0701e", .45)
    def sofa():
        box(0, 0, 2, 52, 19, 9, orange, 2.4, step=4, seg=4); box(0, 8.5, 5, 52, 8, 19, orange, 3, step=4, seg=4)
        for s in (-1, 1): box(s * 25, 0, 2, 7, 21, 14, orange, 3, step=4, seg=4); box(s * 11, -1, 10.5, 21, 16, 3.4, orange, 1.4, step=3, seg=4)
        for x in (-22, 22):
            for y in (-7, 9): cyl(x, y, 0, 1, 2.4, GOLD, .1)
        place(box(0, 0, 0, 10, 3, 10, vinyl("8fd0cf", .7), 1.3, seg=4), 16, 1.5, 14, (-18, 8, 0))
    group(sofa, (-44, 52, FLOOR), (0, 0, 90))
    plant(-46, 92, 0, 1.35, FLOOR); plant(36, 94, 40, 1.1, FLOOR)
    chair(-29, -44, -90, "7a3d22", FLOOR)
    # A sideboard with a globe on it, and a bag of clubs.
    box(39, 4, FLOOR, 12, 46, 24, OAK, .6, step=4); box(39, 4, FLOOR + 24, 13, 47, 1, vinyl("5c2216", .3), .3)
    for i in range(3): box(32.8, -11 + i * 15, FLOOR + 3, .4, 13.6, 19, vinyl("8f3f28", .3), .2); ball(32.3, -6 + i * 15, FLOOR + 13, .5, GOLD, n=14, rings=8)
    lathe(39, -10, FLOOR + 25, [(3.6, 0), (3.6, .8), (.6, 1.4), (.6, 3), (.01, 3)], GOLD, 32); ball(39, -10, FLOOR + 33, 5.4, vinyl("3a9fd0", .25), n=36, rings=20); ring(39, -10, FLOOR + 33, 6, .25, GOLD, (90, 0, 60))
    for a, b, c in ((-3, 2, 2.6), (-3.6, -2, -1), (-1, 3.4, -2), (-4, 0, 2)): ball(39 + a * 1.05, -10 + b * 1.05, FLOOR + 33 + c * 1.05, 1.9, vinyl("4fb286", .5), (.6, 1, .8), 14, 8)
    for i, c in enumerate(("e2412f", "3a7fd0", "ffb958", "4fb286")): cyl(39, 6 + i * 5, FLOOR + 25, 1.7, .6, BLACK, .1); lathe(39, 6 + i * 5, FLOOR + 25.6, [(.4, 0), (.35, 2), (1.4, 3.4), (1.7, 6), (1.5, 6), (.01, 3.4)], GOLD, 24)
    def bag():
        cyl(0, 0, 0, 4.4, 26, vinyl("e2412f", .5), .8, n=36); ring(0, 0, 25.5, 4.4, .6, vinyl("fff6e0")); ring(0, 0, 8, 4.4, .5, vinyl("fff6e0")); box(0, -4, 6, 5.5, 3, 11, vinyl("b8301f", .5), 1)
        for x, y, h in ((-2, 1, 9), (1, 2, 12), (2, -1, 8), (-1, -1.6, 10.5)): cyl(x, y, 25, .25, h, steel(), 0, n=10); ball(x, y, 25 + h, 1.5, vinyl(("ffb958", "3a7fd0", "4fb286", "ff9dbb")[int(h) % 4], .5), (1, 1.4, .9), 18, 10)
    group(bag, (36, 44, FLOOR), (6, -8, 30))
    # The way home. The doors are the ride's own, so that they open.
    d = P["ride"]["doors"]; x, z, wide, high = d[0], -d[2], d[3], d[4]; near = z - 1.6
    for a, b in ((-60, x - wide / 2 - 1), (x + wide / 2 + 1, 46)):
        m = (a + b) / 2; box(m, near + .5, FLOOR, b - a, 1, 91, vinyl("4c8068", .85), 0, step=7); box(m, near - .3, FLOOR, b - a, .8, 30, vinyl("6e2f1f", .8), .2, step=7); box(m, near - .7, FLOOR + 29.5, b - a, 1.6, 1.6, vinyl("fff1d0", .6), .4)
    box(x, near + .5, FLOOR + high, wide + 2.1, 1, 91 - high, vinyl("4c8068", .85), 0, step=7)
    for s in (-1, 1): box(x + s * (wide / 2 + 1.4), near - .6, FLOOR, 3.4, 2.4, high + 2, GOLD, .4)
    box(x, near - .6, FLOOR + high - .6, wide + 6.2, 2.4, 3.4, GOLD, .4)
    box(x, near - 1, FLOOR + high + 4.4, 26, 2, 6, BLACK, .5); text("GOING HOME", x, near - 2.1, FLOOR + high + 7.4, 3.3, glow("ff6a45", 1.3), (90, 0, 0))
    cyl(x + wide / 2 + 6.5, near - .1, FLOOR + 34, 1.3, 1, GOLD, .2, (90, 0, 0)); cyl(x + wide / 2 + 6.5, near - 1.1, FLOOR + 34, .8, .3, glow("ffd84a", 1.1), .05, (90, 0, 0))
    # Inside it: panels, a rail, a mirror, and buttons for anybody small enough to need them.
    wood, trim = mat("a8683c", .35, "wood"), mat("6e3a20", .4, "wood"); back = 121.0
    box(x, 121.4, FLOOR, wide + 1, .8, high, trim, .1, step=5)
    for i in range(5): box(x + (i - 2) * 6.8, back, FLOOR + 3.4, 6.1, .5, 25, wood, .25, step=3); box(x + (i - 2) * 6.8, back - .2, FLOOR + 5, 4.6, .3, 21.6, mat("c4824c", .3, "wood"), .2, step=3)
    box(x, back - .2, FLOOR, wide, .5, 2.6, GOLD, .15); text("NO MORE THAN 8 PERSONS OR 40,000 BALLS", x, back - .47, FLOOR + 1.35, 1.0, BLACK, (90, 0, 0))
    for s in (-1, 1): box(x + s * (wide / 2 - .2), 117, FLOOR, .5, 8, high, wood, .1, step=4); box(x + s * (wide / 2 - .5), 117, FLOOR, .3, 8, 2.6, GOLD, .1)
    tube([(x - wide / 2 + 1, 119.4, FLOOR + 30.5), (x + wide / 2 - 1, 119.4, FLOOR + 30.5)], .6, GOLD, smooth=False); box(x, back - .1, FLOOR + 34, wide - 6, .3, 28, steel("dfe8ee", .08), .1)
    for i in range(12):
        for j in range(3): box(x + (i - 5.5) * 2.83, 114.4 + j * 2.83, FLOOR + .01, 2.8, 2.8, .05, vinyl(("f2e6cc", "3a7885")[(i + j) % 2], .2), 0)
    px = x + 6.8; box(px, back - .55, FLOOR + 3.6, 4.4, .35, 7.4, GOLD, .15); box(px, back - .75, FLOOR + 9.1, 3.4, .1, 1.3, BLACK, .05); text("17:30", px, back - .82, FLOOR + 9.75, .95, glow("ff6a45", 1.3), (90, 0, 0))
    for i, words in enumerate(("HOME", "KEVIN", "WORK")):
        z0 = FLOOR + 8.1 - i * 1.55; cyl(px - 1.25, back - .7, z0, .5, .3, glow("ffd84a", 1.2) if i == 0 else vinyl("fff6e0", .4), .06, (90, 0, 0), 24); text(words, px + .45, back - .75, z0, .72, BLACK, (90, 0, 0))
    ball(x - 11, 118.8, FLOOR + .74, .68, vinyl("fffdf6", .25), n=28, rings=16)
    # The mat in front of it.
    box(x, near - 7.5, FLOOR, 17, 6, .14, mat("24384f", 1, "cloth"), .05); text("HOME TIME", x, near - 7.5, FLOOR + .16, 2.3, PAGE)
    for i, (y, c, w) in enumerate(((-30, "8fd0cf", "EMPLOYEE\nOF THE MONTH"), (4, "ffb958", "EMPLOYEE\nOF THE MONTH"), (38, "ff9dbb", "EMPLOYEE\nOF THE MONTH"))):
        poster(45.4, y, 42, c); text(w, 44.3, y, 47, 2.2, PAGE, (90, 0, -90)); text(("(me)", "(me again)", "(guess)")[i], 44.3, y, 64.5, 1.8, INK, (90, 0, -90))
    for y in (-46, 8, 62): lamp(-8, y, 70)
with part("room", "still"):
    for y in (-46, 8, 62): cyl(-8, y, 79, .3, 12, INK, 0, n=8)
    clock(31, -P["ride"]["doors"][2] - 2.4, 66, 17, 30, r=8)
    # The city, late in the day.
for i, s in enumerate((-1, 1)):
    with part("ride", f"doors-{i}", HERE, shade=0):
        w, h = P["ride"]["doors"][3] / 2, P["ride"]["doors"][4]; box(0, 0, 0, w, .6, h, steel("d8d2c8", .35), .12)
        for k in range(3): box(s * (k - 1) * w * .28, -.31, 2, .16, .06, h - 4, steel("b9b2a6", .4), .02)
golf_cart()
save("boss")
