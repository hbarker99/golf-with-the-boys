"""Makes the finished look of "Office 3: The print room".
Usage: python tools/models/office_print.py courses   (needs bpy, see courses/README.md)"""
import sys
from office_kit import *
from office_room import CREAM, NAVY, chair, clock, lamp, person, plant, shell

P = start(sys.argv[1], "office_3-print")
CORAL, YELLOW, PAGE, HERE = "e8744f", "ffb958", mat("fff6e0", .8), Matrix.Identity(4)
BEIGE, DEEP, MINT, INK = vinyl("ffdfb0", .38), vinyl("2c6f80", .4), vinyl("8fd0cf", .32), vinyl(NAVY)
FLOOR = -23.7
def sides(id):
    p = P[id]; x, z, y = p["at"][0], p["at"][1], -p["at"][2]; w, h, l = p["size"]
    return x - w / 2, x + w / 2, y - l / 2, y + l / 2, z - h / 2, z + h / 2

# ---- Paper, and the copier ----------------------------------------------------------
UP = 24 * .32
with part("ream", floor=-.64):
    w, h, l = P["ream"]["size"]; q = random.Random(3); n = 26
    for i in range(n): place(box(0, 0, 0, w - q.uniform(0, .12), l - q.uniform(0, .12), h / n - .04, mat("f6ead0", .85), .02, step=1.5 if i == n - 1 else 0), 0, 0, h / n * (i + .5), (0, 0, 0 if i == n - 1 else q.uniform(-.4, .4)))
    text("THIS PAGE IS\nINTENTIONALLY\nA GOLF COURSE", .2, 1.6, h + .012, .62, INK)
with part("ream-back", world=True):
    # The blue wrapper, torn open.
    blue = vinyl("3a7fd0", .45)
    for id in ("ream-back", "ream-side"): a, b, c, d, e, f = sides(id); box((a + b) / 2, (c + d) / 2, e, b - a, d - c, f - e, blue, .1)
    a, b, c, d, e, f = sides("ream-back"); text("A4", (a + b) / 2, c - .02, 5.4, 3.2, mat("fff6e0", .6), (90, 0, 0)); text("500 sheets (499)", (a + b) / 2, c - .02, 2.6, .9, mat("fff6e0", .6), (90, 0, 0))
with part("copier", shade=8, world=True):
    a, b, c, d, e, f = sides("copier")
    box((a + b) / 2, (c + d) / 2, e, b - a, d - c, f - e, BEIGE, .35, step=1.0)
    g0, g1, g2, g3 = (P["scanner"]["at"][0] - P["scanner"]["size"][0] / 2, P["scanner"]["at"][0] + P["scanner"]["size"][0] / 2, -P["scanner"]["at"][2] - P["scanner"]["size"][2] / 2, -P["scanner"]["at"][2] + P["scanner"]["size"][2] / 2)
    for x, y, w, l in (((g0 + g1) / 2, g2 - .5, g1 - g0 + 2, 1), ((g0 + g1) / 2, g3 + .5, g1 - g0 + 2, 1), (g0 - .5, (g2 + g3) / 2, 1, g3 - g2), (g1 + .5, (g2 + g3) / 2, 1, g3 - g2)): box(x, y, f, w, l, .015, DEEP, 0, step=1)
    for i in range(30): t = g2 + .3 + i * (g3 - g2 - .6) / 29; box(g1 + .3 - (.05 if i % 5 else -.05), t, f + .016, .3 if i % 5 else .5, .05, .006, PAGE, 0)
    for t, w in ((.12, "A5"), (.5, "A4"), (.9, "PEA")): text(w, g1 + .72, g2 + (g3 - g2) * t, f + .024, .42, PAGE, (0, 0, 90))
    # What you see of it from the side.
    for i in range(3):
        y = c + (d - c) * .5; z = e + 1.2 + i * 6.2
        box(b + .05, y, z, .5, (d - c) * .86, 5.6, vinyl("ffdba4"), .3); box(b + .4, y, z + 3.6, .5, 7, .9, DEEP, .2)
        text(("EMPTY", "ALSO EMPTY", "SANDWICHES")[i], b + .32, y - (d - c) * .3, z + 2.6, 1.3, INK, (90, 0, 90))
    text("KEVINOX 3000", b + .02, c + (d - c) * .22, f - 1.6, 1.3, vinyl(CORAL), (90, 0, 90))
with part("copier", then="", world=True): box((a + b) / 2, (c + d) / 2, FLOOR, b - a - 2, d - c - 2, e - FLOOR, INK, .3)
with part("lid", world=True, shade=4):
    a, b, c, d, e, f = sides("lid"); low = 7.72
    box((a + b) / 2, (c + d) / 2, low, b - a, d - c, f - low, BEIGE, .28, step=2)
    box(b + .02, -14.5, low + 1.0, .12, 21, 8.4, mat("ffffff", .5), .05, step=2)
    text("PLEASE DO NOT\nPHOTOCOPY YOURSELF", b + .1, -14.5, low + 5.6, 1.35, vinyl("e2412f"), (90, 0, 90)); text("(balls: 5p a sheet)", b + .1, -14.5, low + 2.0, .8, INK, (90, 0, 90))
with part("scanner", floor=UP):
    w, _, l = P["scanner"]["size"]; box(0, 0, 0, w, l, .02, vinyl("1d3a3c", .12), 0, step=2)
with part("guide", floor=UP): like("guide", DEEP, .15)
with part("clips", floor=UP):
    w, h, l = P["clips"]["size"]; box(0, 0, 0, w, l, h, vinyl("e2412f", .5), .08); box(0, 0, h - .05, w * .8, l * .8, .06, mat("5a1a14", .9), 0)
    text("CLIPS", 0, -l / 2 - .012, h * .5, .85, PAGE, (90, 0, 0)); text("CLIPS", -w / 2 - .012, 0, h * .5, .7, PAGE, (90, 0, -90)); q = random.Random(1)
    for i in range(16): group(lambda: tube([(-.1, -.4, 0), (-.1, .4, 0), (.1, .4, 0), (.1, -.3, 0), (-.04, -.3, 0), (-.04, .25, 0)], .025, vinyl(("c4c8cc", "ffd84a", "3a7fd0", "4fb286")[i % 4], .3), smooth=False), (q.uniform(-.36, .36) * w, q.uniform(-.34, .34) * l, h + .06), (q.uniform(-14, 14), q.uniform(-14, 14), q.uniform(0, 180)))

# ---- The buttons --------------------------------------------------------------------
p = P["panel"]; r = p["radius"]
with part("panel", shade=4, floor=UP):
    xs, ys = [b[0] for b in p["buttons"]], [-b[1] for b in p["buttons"]]
    box((min(xs) + max(xs)) / 2, (min(ys) + max(ys)) / 2, -.005, max(xs) - min(xs) + 3, max(ys) - min(ys) + 3, .02, DEEP, 0, step=.6)
    for x, y in zip(xs, ys): ring(x, y, .015, r + .16, .05, INK)
    s = p["start"]; ring(s[0], -s[1], .02, r * 1.3 + .14, .07, vinyl(YELLOW)); text("START", s[0], -s[1] - r * 1.3 - .75, .01, .7, INK)
for i, (x, z) in enumerate(p["buttons"]):
    # Each hangs on a mesh whose middle is half way up the button.
    with part("panel", f"keys-{i}", HERE, shade=0):
        lathe(0, 0, -.275, [(r, 0), (r, .42), (r - .07, .52), (r - .16, .55), (.01, .55)], vinyl("fff8e6", .35), 36); text(str((i + 1) % 10), 0, 0, .285, .95, INK)
with part("panel", f"keys-{len(p['buttons'])}", HERE, shade=0):
    lathe(0, 0, -.08, [(r * 1.3, 0), (r * 1.3, .1), (r * 1.22, .16), (.01, .16)], vinyl("3fae5a", .3), 40); text("GO", 0, 0, .085, .9, PAGE)
with part("console", floor=UP):
    w, h, l = P["console"]["size"]; box(0, 0, 0, w, l, h, BEIGE, .3, seg=4, step=1.5); d = p["display"]; x = p["at"][0] + d[0] - P["console"]["at"][0]; z = p["at"][1] + d[1] - (P["console"]["at"][1] - h / 2)
    for s in (-1, 1): box(x + s * (d[3] / 2 + .2), -l / 2 - .02, z - d[4] / 2 - .3, .4, .3, d[4] + .6, INK, .08); box(x, -l / 2 - .02, z + s * (d[4] / 2 + .15) - .15, d[3], .3, .3, INK, .08)
    text("OUT OF ORDER", 0, -l * .12, h + .012, 1.1, vinyl("e2412f")); text("(since Tuesday)", 0, l * .22, h + .012, .6, INK)

with part("feed", floor=UP):
    w, h, l = P["feed"]["size"]
    for s in (-1, 1): box(s * (w / 2 + .3), 0, 0, .6, l, h + 1.2, vinyl(CORAL, .35), .22)
    box(0, .1, h + .95, w + .9, l * .6, .3, vinyl(CORAL, .35), .1); text("THIS WAY", 0, -l * .22, h + 1.1, .42, PAGE, (90, 0, 0))
    for s in (-1, 0, 1): box(s * .7, -l * .9, .0, .12, 1.0, .012, vinyl(CORAL), 0)
for name in ("low", "top"):
    with part("feed", name, HERE, shade=0):
        cyl(-w / 2, 0, 0, .52, w, vinyl("2a2f3b", .7), .05, (0, 90, 0), 24)
        for i in range(6): a = i * math.tau / 6; box(0, .52 * math.cos(a), .52 * math.sin(a) - .05, w * .96, .12, .1, vinyl(YELLOW), .03)

# ---- The table ------------------------------------------------------------------------
with part("table", shade=8, world=True):
    a, b, c, d, e, f = sides("table"); steel_leg = vinyl("c4c8cc", .4)
    box((a + b) / 2, (c + d) / 2, e, b - a, d - c, f - e, MINT, .0, step=.8)
    g = P["green"]; c1 = -g["at"][2] + g["size"][2] / 2
    for y in (d - 8, c1 - 4): box((a + b) / 2, y, FLOOR, 2, 2, -FLOOR - 1.3, steel_leg, .3); box((a + b) / 2, y, FLOOR, b - a - 4, 2.4, 1, steel_leg, .4)
    a, b, c, d, e, f = sides("table-left"); box((a + b) / 2, (c + d) / 2 - .0, e, b - a, d - c, f - e, MINT, .15, step=2); box((a + b) / 2, c + 2, FLOOR, b - a - 4, 1.5, -FLOOR - 1.4, steel_leg, .3)
with part("shredder"):
    w, h, l = P["shredder"]["size"]; m = P["shredder"]["mouth"]; dark = vinyl(NAVY, .35)
    # Its mouth is on the +y side.
    box(0, -.2, 1.5, w, l - .4, h - 1.5, dark, .5, seg=4, step=1.5)
    for s in (-1, 1): box(s * (m / 2 + (w - m) / 4), 0, 0, (w - m) / 2, l, 1.8, dark, .12)
    box(0, -l * .3, 0, m + .2, l * .35, 1.6, dark, 0); box(0, l / 2 - .35, 1.42, w - .1, .6, .5, vinyl(CORAL), .15)
    box(0, 0, h, m, .6, .03, mat("0b0c0e", .9), 0); place(box(0, 0, 0, 4.6, .03, 4.4, PAGE, 0), .4, 0, h + 2.0, (4, 3, 0)); text("BUDGET", .4, .18, h + 3.1, .7, INK, (90, 0, 180))
    text("HUNGRY", -m * .1, l / 2 - .185, h * .62, .95, PAGE, (90, 0, 180)); 
    for s in (-1, 1): ball(s * 1.1 - .2, l / 2 - .2, h * .84, .55, mat("ffffff", .3)); ball(s * 1.05 - .2, l / 2 + .22, h * .82, .22, vinyl("15181c", .2)); place(box(0, 0, 0, 1.3, .3, .22, dark, .05), s * 1.1 - .2, l / 2 + .1, h * .84 + .55, (0, s * 16, 0))
with part("shredder", "teeth", HERE, shade=0):
    n = int(m / .5)
    box(0, -.75, -.7, m, .1, 1.4, mat("0b0c0e", .9), 0)
    for i in range(n): lathe(-m / 2 + .25 + i * .5 - .06, -.35, 0, [(.62 if i % 2 else .52, 0), (.62 if i % 2 else .52, .12)], steel(), 7, (0, 90, 0), False)
for id in ("cyan", "magenta", "yellow", "black"):
    with part("ink-" + id):
        p = P["ink-" + id]; r, h = p["radius"], p["height"]; v = vinyl(p["color"], .3)
        lathe(0, 0, 0, [(r - .12, 0), (r, .15), (r, h * .72), (r * .9, h * .8), (r * .62, h * .86), (r * .62, h * .88), (.01, h * .88)], v, 44); lathe(0, 0, h * .87, [(r * .7, 0), (r * .7, h * .13 - .08), (r * .6, h * .13), (.01, h * .13)], mat("fff6e0", .4), 30)
        ring(0, 0, h * .2, r + .02, .16, mat("fff6e0", .5), sides=3)
        for j, c in enumerate(id.upper()): k = (j - (len(id) - 1) / 2) * .33; text(c, (r + .02) * math.sin(k), -(r + .02) * math.cos(k), h * .48, .72, PAGE if id != "yellow" else INK, (90, 0, math.degrees(k)))
for i in range(2):
    with part(f"stamp-{i}", floor=0):
        r, h = P[f"stamp-{i}"]["radius"], P[f"stamp-{i}"]["height"]; wood = vinyl("b5562c", .3)
        cyl(0, 0, 0, r, h, INK, .1); lathe(0, 0, h, [(r * .85, 0), (r * .35, .5), (r * .42, 1.3), (r * .72, 2.0), (r * .66, 2.5), (.01, 2.75)], wood, 32)
        place(box(0, 0, 0, 2.6, .9, .01, mat("8fd0cf", .4), 0), 0, -2.0, .01, (0, 0, 8)); text(("APPROVED", "DENIED")[i], 0, -2.0, .02, .5, vinyl("e2412f"), (0, 0, 8))
with part("punch"):
    w, h, l = P["punch"]["size"]; v = vinyl("3a7fd0", .3)
    box(0, 0, 0, w, l, .5, INK, .12); box(0, 0, .5, w * .92, l * .9, h * .45, v, .25); place(box(0, 0, 0, w * .86, l * .95, h * .32, v, .28), 0, .05, h * .76, (7, 0, 0)); text("HOLES (small)", 0, -l * .45 - .02, h * .4, .42, PAGE, (90, 0, 0))
with part("stop"):
    w, h, l = P["stop"]["size"]; box(0, 0, 0, w, l, h, vinyl(CORAL), .2); text("THE END OF THE TABLE", 0, -l / 2 - .012, h / 2, .75, PAGE, (90, 0, 0))
with part("pencil"):
    w, h, l = P["pencil"]["size"]; r = w / 2; lathe(0, -l * .42, r, [(r, 0), (r, l * .8)], vinyl(YELLOW), 6, (-90, 30, 0), False); lathe(0, l * .38, r, [(r, 0), (r * .3, l * .1)], mat("ffd9a8", .8), 12, (-90, 0, 0)); lathe(0, l * .475, r, [(r * .32, 0), (.01, l * .025)], INK, 12, (-90, 0, 0)); cyl(0, -l / 2, r, r, l * .08, vinyl("ff9dbb"), .05, (-90, 0, 0))
with part("heap", floor=0, shade=3):
    w, _, l = P["heap"]["size"]; q = random.Random(9)
    for i in range(230):
        k, far = q.uniform(0, 6.28), q.random() ** .55; x, y = math.cos(k) * far * w / 2, math.sin(k) * far * l / 2; t = q.uniform(0, 6.28); L = q.uniform(.4, .9); z = .02 + (1 - far) * q.uniform(0, .28)
        tube([(x - math.cos(t) * L, y - math.sin(t) * L, .02), (x + q.uniform(-.25, .25), y + q.uniform(-.25, .25), z + .1), (x + math.cos(t) * L, y + math.sin(t) * L, z)], .035, mat(("fff6e0", "fff6e0", "fff6e0", "ff9dbb", "8fd8ff")[i % 5], .8), detail=2, sides=0)
with part("tube"):
    p = P["tube"]; z = p.get("high", 3.4); tall = p.get("tall", 26); brass = steel("ffc860", .3); g = glass("bfe8f0", .28)
    lathe(0, 0, z, [(2.3, 0), (2.0, .8), (1.42, 1.7), (1.3, 2.2), (1.3, 2.2 + tall)], g, 40)
    for r, h in ((2.32, 0), (1.36, 2.2), (1.36, 2.2 + tall * .33), (1.36, 2.2 + tall * .66)): ring(0, 0, z + h, r, .12, brass, sides=3)
    # Held up from behind.
    for h in (9, 20): tube([(-1.35, 0, z + h), (-7, 0, z + h), (-12, 4, z + h)], .22, brass)
with part("green", floor=0, shade=0): ring(P["green"]["cup"][0], -P["green"]["cup"][1], .0, .52, .06, steel("ffc860", .3), size=(1, 1, .5))

# ---- The notice board and the room -----------------------------------------------------
with part("wall", world=True, shade=3):
    a, b, c, d, e, f = sides("wall"); x = b
    box((a + b) / 2, (c + d) / 2, .0, b - a, d - c, f, mat("e0a86a", 1, "cloth"), .1, step=3)
    for y in (c + .3, d - .3): box(x, y, 0, .4, .6, f, vinyl("b56c35"), .1)
    for z in (0, f - .6): box(x, (c + d) / 2, z, .4, d - c, .6, vinyl("b56c35"), .1)
    q = random.Random(5)
    for i, (y, z, w, h, col, words, size) in enumerate(((22, 6.8, 7, 8, "fff6e0", "LOST:\none ball\n(small)", 1.15), (31, 7, 7.4, 6.4, "ffd84a", "FOUND:\n400 balls", 1.15), (40.5, 6.6, 8, 8.6, "fff6e0", "EMPLOYEE\nOF THE\nMONTH:\nthe copier", 1.1), (50.5, 7.2, 6.6, 6.6, "ff9dbb", "FANTASY\nGOLF\nsign here", 1.05), (59.5, 6.8, 7.4, 8, "8fd8ff", "KEVIN'S\nLEAVING DO\n(cancelled)", .95), (69.5, 7, 7.4, 7, "fff6e0", "PLEASE STOP\nPUTTING IN\nTHE PRINT\nROOM", .9))):
        t = q.uniform(-4, 4); place(box(0, 0, 0, .06, w, h, mat(col, .8), 0), x + .05, y, z, (t, 0, 0)); place(text(words, 0, 0, 0, size, INK), x + .1, y, z, (90 + 0, 0, 90)); ball(x + .15, y, z + h / 2 - .5, .28, vinyl(("e2412f", "3a7fd0", "4fb286")[i % 3], .3), n=14, rings=8)
shell(-17.2, 80, -80, 108, FLOOR, 74, side=1)
with part():
    for x, y, t, col in ((44, -30, 80, CORAL), (52, 22, 200, YELLOW), (40, 60, 120, "4fb286")): chair(x, y, t, col, FLOOR)
    plant(66, 74, 0, 1.2, FLOOR); plant(62, -62, 30, 1.2, FLOOR)
    # Next in the queue. He has been there since Monday.
    box(1, 87, FLOOR, 34, 5, 22.6, vinyl("3a7885"), .4, step=4); box(1, 87, -1.2, 36, 8, 1.2, mat("dc9a56", .4), .4, step=3)
    def him(): person("ff9dbb", nod=-10)
    group(him, (3, 92.5, 1.5), (0, 0, 180))
    for y in (-30, 40): lamp(30, y, 54)
    for i, z in enumerate((0, 7.4, 14.8)): box(50, 98, FLOOR + z, 15 - i, 11, 7.2, mat("d99a5a", .8), .15); box(50, 92.4, FLOOR + z + 2.6, 6, .1, 2.2, PAGE, 0); text(("PAPER", "MORE PAPER", "KEVIN")[i], 50, 92.3, FLOOR + z + 3.7, 1.0, INK, (90, 0, 0))
with part("room", "still"):
    for y in (-30, 40): cyl(30, y, 63, .3, 12, INK, 0, n=8)
    clock(34, 107.3, 38, 11, 45, r=11)

save("print")
