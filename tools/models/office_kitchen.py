"""Makes the finished look of "Office 4: The kitchen".
Usage: python tools/models/office_kitchen.py courses   (needs bpy, see courses/README.md)"""
import sys
from office_kit import *
from office_room import CREAM, NAVY, chair, clock, lamp, person, plant, shell

P = start(sys.argv[1], "office_4-kitchen")
CORAL, YELLOW, PAGE, INK, HERE = "e8744f", "ffb958", mat("fff6e0", .8), vinyl(NAVY), Matrix.Identity(4)
FLOOR = -28.8; UP = 43.4 * .32
def sides(id):
    p = P[id]; x, z, y = p["at"][0], p["at"][1], -p["at"][2]; w, h, l = p["size"]
    return x - w / 2, x + w / 2, y - l / 2, y + l / 2, z - h / 2, z + h / 2

# ---- The worktop, the cupboards and the tiles ------------------------------------------
near, far, front, back = (sides(i) for i in ("counter", "counter-far", "counter-front", "counter-back"))
with part("counter", shade=8, world=True):
    top = mat("e7d8bb", .34)
    for i, (a, b, c, d, e, f) in enumerate((near, far, front, back)): plate(a, b, c, d, f, top, .7)
    x0, x1, y0, y1, e, f = near[0], near[1], near[2], far[3], near[4], near[5]
    # A round front edge, and the cupboards under it.
    lathe_r = .64
    tube([(x1, y0, f - .64), (x1, y1, f - .64)], .64, vinyl("e7d8bb", .3), smooth=False, sides=6); tube([(x0, y1, f - .64), (x1, y1, f - .64)], .64, vinyl("e7d8bb", .3), smooth=False, sides=6); tube([(x0, y0, f - .64), (x1, y0, f - .64)], .64, vinyl("e7d8bb", .3), smooth=False, sides=6)
    n = 9; w = (y1 - y0) / n
    box((x0 + x1) / 2 - 1.2, (y0 + y1) / 2, FLOOR, x1 - x0 - 3, y1 - y0 - 1, 3, vinyl("8a3a22"), .1)
    for i in range(n):
        y = y0 + w * (i + .5)
        box((x0 + x1) / 2 - .6, y, FLOOR + 3, x1 - x0 - 1.4, w - .05, -FLOOR - 4.3 if not 4 < i < 8 else -FLOOR - 12, vinyl("d9633f"), .05)
        box(x1 - 1.2, y, FLOOR + 3.4, .7, w - .5, -FLOOR - 5.2, vinyl(CORAL, .4), .3, step=3); ball(x1 - .5, y + w * .36, -5.2, .6, steel(), n=18, rings=10)
    text("KEVIN'S SHELF", x1 - .8, y0 + w * 2.5, -8, 1.6, PAGE, (90, 0, 90)); text("NOT KEVIN'S SHELF", x1 - .8, y0 + w * 3.5, -8, 1.35, PAGE, (90, 0, 90))
    rim = steel("dfe4ea", .25); a, b, c, d = front[1] * 0 + back[1], front[0], front[2], front[3]
    for q in (([(a - .1, c, .0), (b + .1, c, .0)]), ([(a - .1, d, .0), (b + .1, d, .0)]), ([(a, c, .0), (a, d, .0)]), ([(b, c, .0), (b, d, .0)])): tube(q, .1, rim, smooth=False, sides=2)
    # The tap, which has always dripped.
    sx, sy = P["sink"]["at"][0] + P["sink"]["tap"][0], -P["sink"]["at"][2] - P["sink"]["tap"][2]; tz = P["sink"]["tap"][1]
    cyl(sx - 8.2, sy, 0, 1.0, 1.0, rim, .3); tube([(sx - 8.2, sy, .5), (sx - 8.2, sy, tz + 1.5), (sx - 6.6, sy, tz + 3.6), (sx - 3, sy, tz + 4.0), (sx - .5, sy, tz + 2.8), (sx, sy, tz + .3)], .5, rim, sides=5, detail=10)
    for s, c in ((-1, "3a7fd0"), (1, "e2412f")): cyl(sx - 8.2, sy + s * 3, 0, .7, 1.6, rim, .2); box(sx - 8.2, sy + s * 3, 1.6, 2.4, .7, .6, vinyl(c, .3), .25); box(sx - 8.2, sy + s * 3, 1.65, .7, 2.4, .5, vinyl(c, .3), .2)
with part("tiles", world=True, shade=6):
    a, b, c, d, e, f = sides("tiles"); s = 4.0; q = random.Random(6)
    grout = mat("f4efdd", .8); box((a + b) / 2, (c + d) / 2, 0, b - a - .08, d - c + 60, f + 3, grout, 0, step=6)
    colours = [vinyl(k, .22) for k in ("8fd0cf", "86c9c8", "9ad7d4", "8fd0cf")]
    for i in range(int((d - c + 60) / s)):
        for j in range(6): box(b - .08, c - 30 + s * (i + .5), .1 + j * s, .16, s - .16, s - .16, colours[q.randrange(4)] if (i * 7 + j * 3) % 19 else vinyl(YELLOW, .25), .07)

# ---- Tee --------------------------------------------------------------------------------
with part("tin", floor=0):
    r, h = P["tin"]["radius"], P["tin"]["height"]; red = vinyl("e2412f", .3)
    lathe(0, 0, 0, [(r, 0), (r, h - .1), (r - .1, h), (r * .93, h), (r * .92, h - .03), (.01, h - .03)], red, 72)
    ring(0, 0, h * .3, r + .01, .1, steel("ffc860"), sides=2); ring(0, 0, h - .02, r * .8, .035, steel("ffc860"), sides=1)
    text("FAMILY BISCUITS", 0, .7, h - .02, .82, mat("ffe3a8", .5)); text("contents: sewing kit", 0, -.5, h - .02, .5, mat("ffe3a8", .5))
# Custard creams: their boxes are thin along z, with the middle at the origin.
for i in range(len(P["biscuits"]["path"])):
    w, h, d = P["biscuits"]["size"]
    with part("biscuits", f"boxes-{i}", HERE, shade=0):
        shell_ = mat("dba251", .85); box(0, 0, -h / 2 + .06, w - .3, d * .5, h - .12, mat("fff0c4", .7), .05)
        for s in (-1, 1):
            box(0, s * d * .36, -h / 2, w, d * .28, h, shell_, .06)
            for k in range(4): ring(0, s * d * .5, 0, .32 + k * .0, .03, mat("b87c34", .9), (90, 0, 0)) if k == 0 else tube([(math.cos(k * 1.57 + .78) * .4, s * d * .5, math.sin(k * 1.57 + .78) * .4), (math.cos(k * 1.57 + .5) * .75, s * d * .5, math.sin(k * 1.57 + .5) * .75), (math.cos(k * 1.57 + .78) * 1.05, s * d * .5, math.sin(k * 1.57 + .78) * 1.05)], .035, mat("b87c34", .9), detail=3, sides=1)
            for kx in (-1, 1): box(kx * (w / 2 - .14), s * d * .505, -h / 2 + .14, .05, .03, h - .28, mat("b87c34", .9), 0); box(0, s * d * .505, kx * (h / 2 - .14) - .025, w - .28, .03, .05, mat("b87c34", .9), 0)

# ---- The toaster --------------------------------------------------------------------------
with part("toaster"):
    w, h, l = P["toaster"]["size"]; slot = P["toaster"]["slot"]; chrome = steel("e6ebef", .2); my = -(slot[0] + slot[1]) / 2; sl = slot[1] - slot[0]
    box(0, 0, 0, w + .2, l + .1, .8, INK, .25); box(0, 0, .8, w, l, h - .8, chrome, .5, seg=5, step=1.2)
    for s in (-1, 1): box(0, s * (l / 2 - .02), .8, w + .06, .3, h - .9, vinyl(CORAL, .35), .14)
    box(0, my, h - .02, w * .72, sl + .5, .05, INK, 0)
    text("TOASTINATOR", w / 2 + .012, 0, h * .7, 1.0, vinyl("e2412f"), (90, 0, 90)); text("settings: 0 or BLACK", w / 2 + .012, 0, h * .52, .5, INK, (90, 0, 90))
    cyl(w * .28, -l / 2 - .12, h * .3, .6, .3, INK, .08, (90, 0, 0))
with part("toaster", "toast", HERE, shade=0):
    lw = sl * .8
    loft([(-w * .02 + w * .2 - .25, 0, 0, .01, .01)] * 0 + [(w * .2, y, 0 + (0 if abs(y) < lw * .45 else -.12), .24, 1.8 if abs(y) < lw * .45 else 1.6) for y in (-lw / 2, -lw * .42, 0, lw * .42, lw / 2)], mat("d99a4e", .9), 20, 6)
with part("toaster", "lever", HERE, shade=0): box(0, -.1, -.25, 1.6, .8, .5, INK, .2)
with part("toast-stop", floor=P["toaster"]["size"][1]):
    w, h, l = P["toast-stop"]["size"]
    box(0, 0, 0, w, l * .92, h, mat("b5702c", .9), .28); box(0, -l * .3, .3, w - .6, l * .46, h - .6, mat("f0c98a", .95), .1)
    for s in (-1, 1): ball(s * .7, -l / 2 - .05, h * .62, .16, mat("8a4a1c", .9), n=12, rings=8)
    tube([(-.7, -l / 2 - .03, h * .32), (0, -l / 2 - .03, h * .22), (.7, -l / 2 - .03, h * .32)], .08, mat("8a4a1c", .9))

# ---- The shelf ----------------------------------------------------------------------------
with part("shelf", world=True, shade=6):
    a, b, c, d, e, f = sides("shelf"); wood = mat("e0a05c", .36, "wood"); box((a + b) / 2, (c + d) / 2, e, b - a, d - c, f - e, wood, .22, step=1)
    for y in (c + 4, (c + d) / 2, d - 4): tube([(a + .1, y, e - 4.6), (a + 1.4, y, e - 3.4), (b - 1.4, y, e - .1)], .3, vinyl("fff8e6"), sides=4)
for id, words in (("tea", "TEA"), ("also-tea", "ALSO\nTEA"), ("sugar", "SUGAR\n(tea)")):
    with part("jar-" + id, floor=UP):
        p = P["jar-" + id]; r, h = p["radius"], p["height"]; lathe(0, 0, 0, [(r - .1, 0), (r, .1), (r, h * .84), (r - .05, h * .86)], vinyl(p["color"], .3), 44); lathe(0, 0, h * .84, [(r + .06, 0), (r + .06, h * .13), (r - .1, h * .16), (.01, h * .16)], steel("e6ebef", .22), 44)
        for k, line in enumerate(words.split("\n")):
            for j, ch in enumerate(line): t = (j - (len(line) - 1) / 2) * .4 + 1.57 * .55; s = 1.05 if k == 0 else .8; text(ch, (r + .02) * math.sin(t), -(r + .02) * math.cos(t), h * .56 - k * 1.15, s, PAGE, (90, 0, math.degrees(t)))

# ---- The kettle, with its spout along +y ------------------------------------------------------
with part("kettle"):
    r, h = P["kettle"]["radius"], P["kettle"]["high"]; v = vinyl("fff1d6", .25)
    lathe(0, 0, 0, [(r - .1, 0), (r, .2), (r * .99, h * .2), (r * .93, h * .55), (r * .82, h * .85), (r * .72, h - .08), (r * .68, h)], v, 56); lathe(0, 0, 0, [(r + .05, .0), (r + .05, .7), (r - .1, .75)], vinyl(CORAL, .3), 56)
    loft([(0, r * .72, h * .4, .95, 1.1), (0, r * 1.05, h * .53, .75, .8), (0, r * 1.3, h * .62, .6, .55), (0, r * 1.36, h * .645, .62, .56)], v, 24, 2); loft([(0, r * 1.355, h * .645, .42, .36), (0, r * 1.37, h * .648, .42, .36)], INK, 20, 2)
    tube([(0, -r * .7, h * .9), (0, -r * 1.35, h * .95), (0, -r * 1.65, h * .62), (0, -r * 1.35, h * .28), (0, -r * .9, h * .2)], .5, INK, sides=5)
    # Three guesses what kind of day it is having.
    s = 1
    for y in (-1.1, 1.1): ball(-r * .93, y, h * .6, .62, mat("ffffff", .3)); ball(-r * .93 - .46, y * .9, h * .59, .26, vinyl("15181c", .2)); place(box(0, 0, 0, .5, 1.5, .24, INK, .06), -r * .93 - .25, y, h * .685, (y * -16, 0, 0))
    tube([(-r * .985, -.7, h * .43), (-r * 1.0, 0, h * .47), (-r * .985, .7, h * .43)], .12, INK)
with part("kettle", "lid", HERE, shade=0):
    lathe(0, 0, 0, [(r * .7, -.02), (r * .7, .15), (r * .45, .5), (.01, .66)], INK, 44); ball(0, 0, 1.05, .52, vinyl(CORAL, .3)); cyl(0, 0, .5, .2, .4, INK, 0)

# ---- Things on the worktop ----------------------------------------------------------------
with part("milk"):
    w, h, l = P["milk"]["size"]; W = vinyl("fff8ea", .4)
    # On its side, its top towards +x.
    box(-.6, 0, 0, w - 1.2, l, h, W, .06); mesh([(w / 2 - 1.2, -l / 2, 0), (w / 2 - 1.2, l / 2, 0), (w / 2 - 1.2, l / 2, h), (w / 2 - 1.2, -l / 2, h), (w / 2, -l / 2, h / 2), (w / 2, l / 2, h / 2)], [(0, 1, 5, 4), (3, 4, 5, 2), (0, 4, 3), (1, 2, 5)], vinyl("3a7fd0", .4))
    box(-.6, 0, -.0, w - 1.6, l + .03, h * .3, vinyl("3a7fd0", .4), 0); box(-w * .2, 0, h * .0, w * .3, l + .035, h + .012, vinyl("3a7fd0", .4), 0)
    text("MILK", .9, -l / 2 - .03, h * .62, 1.3, INK, (90, 0, 0)); text("MILK", .9, 0, h + .012, 1.3, INK); text("BEST BEFORE: YES", .9, -l / 2 - .03, h * .38, .34, vinyl("e2412f"), (90, 0, 0))
with part("spoon"):
    w, h, l = P["spoon"]["size"]; wd = mat("dc9a56", .7, "wood"); tube([(0, -l * .5, h / 2), (0, l * .2, h / 2)], h / 2, wd, [.7, .62], smooth=False, sides=5); o = ball(0, l * .36, h * .5, 1, wd, (w * .85, l * .16, h * .5))
with part("socket"):
    w, h, l = P["socket"]["size"]; box(0, 0, 0, w, l, h, vinyl("c9b08a", .8), .15); box(0, -l * 0, h, w * .8, l * .8, .05, vinyl("a98c64"), 0); text("BREAD (crusts)", w / 2 + .012, 0, h * .5, .42, INK, (90, 0, 90))
with part("coffee", floor=0, shade=0):
    w, _, l = P["coffee"]["size"]; q = random.Random(4); dark = vinyl("3f1d0c", .08)
    pts = [(math.cos(a) * w / 2 * (1 + .12 * math.sin(a * 3 + 1)), math.sin(a) * l / 2 * (1 + .1 * math.sin(a * 5))) for a in [i * math.tau / 60 for i in range(60)]]
    n = len(pts); mesh([(0, 0, .045)] + [(x * .97, y * .97, .045) for x, y in pts] + [(x, y, .004) for x, y in pts], [(0, 1 + i, 1 + (i + 1) % n) for i in range(n)] + [(1 + i, 1 + n + i, 1 + n + (i + 1) % n, 1 + (i + 1) % n) for i in range(n)], dark, True)
    for x, y, r in ((3.6, 2.4, .5), (-3.4, -3.2, .4), (3.4, -4.4, .3)): lathe(x, y, 0, [(r, .004), (r * .9, .04), (.01, .045)], dark, 24)
colours = ("e2412f", "3a7fd0", "ffb958", "4fb286", "fff6e0", "e8744f", "ff9dbb", "8fd0cf"); words = ("KEVIN", "NOT KEVIN", "I LOVE\nMONDAYS", "BOSS", "GOLF", "DO NOT\nWASH", "MUM", "TEA", "WHO?", "No 1\nPUTT")
for i in range(sum(P["mugs"]["rows"])):
    with part("mugs", f"mugs-{i}", HERE, shade=0):
        r, h = P["mugs"]["radius"], P["mugs"]["high"]; c = colours[i % 8]; v = vinyl(c, .25)
        cup(0, 0, -h / 2, r * .97, r, h, v, .13, n=40); cyl(0, 0, h * .2, r * .87, .03, mat("4a2411", .15), 0, n=28)
        tube([(r * .95, 0, h * .3), (r * 1.5, 0, h * .28), (r * 1.55, 0, -h * .16), (r * .95, 0, -h * .28)], .2, v, sides=4)
        for k, line in enumerate(words[i].split("\n")):
            for j, ch in enumerate(line): t = (j - (len(line) - 1) / 2) * .32 + 3.14 - i * .9; text(ch, (r * .99 + .02) * math.sin(t), -(r * .99 + .02) * math.cos(t), .1 - k * .6, .52, INK if c in ("fff6e0", "ffb958", "8fd0cf", "ff9dbb") else PAGE, (90, 0, math.degrees(t)))
with part("sponge"):
    w, h, l = P["sponge"]["size"]; box(0, 0, 0, w, l, h * .72, mat("ffd84a", 1), .15, step=.5); box(0, 0, h * .7, w, l, h * .3, mat("4fb286", 1, "cloth"), .1)
    for i in range(26): place(cyl(0, 0, 0, random.uniform(.05, .13), .02, mat("d9a92a", 1), 0, n=8), w / 2 + .002, random.uniform(-.45, .45) * l, random.uniform(.12, .62) * h, (0, 90, 0))
with part("microwave"):
    w, h, l = P["microwave"]["size"]; box(0, 0, 0, w, l, h, vinyl("fff1d6", .3), .6, seg=4, step=2)
    box(w / 2 + .02, -l * .13, h * .14, .2, l * .62, h * .7, INK, .1); box(w / 2 + .1, -l * .13, h * .24, .16, l * .5, h * .5, glow("ffcf7a", .5), .05)
    box(w / 2 + .06, l * .33, h * .72, .2, l * .24, h * .12, glow("5bff8a", .5), .03); text("13:00", w / 2 + .18, l * .33, h * .78, .8, INK, (90, 0, 90))
    for i in range(9): box(w / 2 + .1, l * .33 + (i % 3 - 1) * 1.0, h * .5 - (i // 3) * 1.0, .16, .75, .7, vinyl(CREAM), .08)
    place(box(0, 0, 0, .05, 4.2, 3.2, mat("ffd84a", .8), 0), 0, -l / 2 - .03, h * .55, (0, 0, 90)); text("WHOEVER DID THE FISH:\nwe know", 0, -l / 2 - .07, h * .55, .38, INK, (90, 0, 0))
with part("rack"):
    w, h, l = P["rack"]["size"]; wire = vinyl("3a7fd0", .35)
    box(0, 0, 0, w, l, .35, wire, .1)
    for z in (h * .5, h - .12): 
        for s in (-1, 1): tube([(s * (w / 2 - .15), -l / 2 + .15, z), (s * (w / 2 - .15), l / 2 - .15, z)], .14, wire, smooth=False); tube([(-w / 2 + .15, s * (l / 2 - .15), z), (w / 2 - .15, s * (l / 2 - .15), z)], .14, wire, smooth=False)
    for sx in (-1, 0, 1):
        for sy in (-1, 1): cyl(sx * (w / 2 - .15), sy * (l / 2 - .15), 0, .14, h, wire, 0, n=8)
    for i in range(6): lathe(0, -l * .36 + i * l * .14, 2.9, [(1.5, 0), (2.7, .25), (2.75, .33), (1.5, .14), (.01, .14)], vinyl(("ffffff", "8fd8ff", "ffd9c4")[i % 3], .22), 36, (80, 0, 0))

# ---- The room --------------------------------------------------------------------------------
shell(-13.6, 80, -92, 100, FLOOR, 72, side=1, wall="e59a62", low="c9552f", carpet="f0d6a2")
with part():
    def lunch():
        # A table to eat at, and somebody who has.
        box(44, 14, -6.2, 30, 40, 1.4, mat("e0a05c", .4), .5, step=5); cyl(44, 14, FLOOR, 1.6, -FLOOR - 6.2, vinyl("c4c8cc", .4)); cyl(44, 14, FLOOR, 9, .8, vinyl("c4c8cc", .4), .3, n=36)
        group(lambda: person("4fb286", nod=-6), (60.5, 14, -3.3), (0, 0, 90))
        lathe(36, 20, -4.8, [(3, 0), (5.4, .9), (5.5, 1.1), (3, .4), (.01, .4)], vinyl("ffffff", .25), 40); tube([(33.5, 20, -4.2), (36, 20.5, -3.6), (38.4, 20, -4.2)], .9, mat("d99a4e", .9)); cup(35, 7, -4.8, 1.5, 1.7, 3, vinyl(CORAL, .3), .16)
        for x, y, t, c in ((26, 24, 250, YELLOW), (28, 0, 290, "4fb286"), (48, 48, 180, CORAL)): chair(x, y, t, c, FLOOR)
    group(lunch, (9, 0, 0))
    plant(66, 84, 0, 1.2, FLOOR); plant(64, -70, 30, 1.2, FLOOR)
    # The fridge has rules.
    fx, fy = -2.5, 76; box(fx, fy, FLOOR, 21, 18, 52, vinyl("fff1d6", .3), 1.2, seg=5, step=3); box(fx + 10.6, fy, FLOOR + 32, .3, 17, .4, INK, 0)
    for z0, z1 in ((FLOOR + 14, FLOOR + 27), (FLOOR + 35, FLOOR + 45)): tube([(fx + 10.4, fy - 7, z0), (fx + 11.8, fy - 7, z0 + .6), (fx + 11.8, fy - 7, z1 - .6), (fx + 10.4, fy - 7, z1)], .45, steel(), smooth=False)
    for x, z, c, w in ((-6, 14, "ffd84a", "THIS IS NOT\nYOUR YOGHURT"), (2, 15.5, "ff9dbb", "IT WAS\nMY YOGHURT"), (-1, 8, "fff6e0", "YOGHURT\nAMNESTY\nFRIDAY")): place(box(0, 0, 0, 7, .06, 6, mat(c, .8), 0), fx + x, fy - 9.05, z, (0, x * .8, 0)); text(w, fx + x, fy - 9.1, z, .82, INK, (90, 0, 0)); ball(fx + x, fy - 9.15, z + 2.5, .35, vinyl("e2412f", .3), n=14, rings=8)
    for y in (-30, 34): lamp(34, y, 50)
with part("room", "still"):
    for y in (-30, 34): cyl(34, y, 59, .3, 14, INK, 0, n=8)
    clock(38, 99.2, 34, 13, 0, r=11)

save("kitchen")
