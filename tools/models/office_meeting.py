"""Makes the finished look of "Office 5: The meeting": the table and what is on it, and the room.
Usage: python tools/models/office_meeting.py courses   (needs bpy, see courses/README.md)
Run it again after moving pieces, or the soft shadows on the table stay where they were."""
import sys
from office_kit import *
from office_carts import paper_plane
from office_room import chair, clock, lamp, plant, poster, shell

courses = sys.argv[1]
P = start(courses, "office_5-meeting")
CREAM, NAVY, CORAL, YELLOW = "fff1d0", "24384f", "e8744f", "ffb958"


# ---- The table -------------------------------------------------------------------
W, FAR, NEAR = 18, 131, -8
with part("table", shade=8, world=True):
    top, edge = mat("e0a05c", .34, "wood"), vinyl("b56c35")
    # The doughnut box is let into it, at x -7 to 13, y 111 to 127.
    for x0, x1, y0, y1 in ((-W + .6, W - .6, NEAR + .6, 111), (-W + .6, -7, 111, 127), (13, W - .6, 111, 127), (-W + .6, W - .6, 127, FAR - .6)):
        plate(x0, x1, y0, y1, 0, top, .6)
    lip = [(0, 0), (.23, -.05), (.42, -.18), (.55, -.37), (.6, -.6), (.55, -.83), (.42, -1.02), (.23, -1.15), (0, -1.2)]
    corners = [(-1, -1, NEAR), (1, -1, NEAR), (1, 1, FAR), (-1, 1, FAR)]
    v = []
    for sx, sy, y in corners:
        for out, up in lip: v.append((sx * (W - .6 + out), (y + .6 - out) if sy < 0 else (y - .6 + out), up))
    n = len(lip)
    mesh(v, [(a * n + i, a * n + i + 1, (a + 1) % 4 * n + i + 1, (a + 1) % 4 * n + i) for a in range(4) for i in range(n - 1)], edge, True)
    line = mat("8c4f27", .5)
    for x in (-15.9, 15.9): box(x, 61.5, .0, .22, 134.8, .02, line, 0, step=3)
    for y in (-5.9, 128.9): box(0, y, .0, 31.6, .22, .02, line, 0, step=3)
    for i in range(3): y = -P[f"leg-{i}"]["at"][2]; box(0, y, -23, 8, 5, 21.7, vinyl("3a7885"), 1); box(0, y, -23, 20, 8, 1.4, vinyl("2c5d68"), .6)

with part("notebook"):
    cover, page, blue, ink = vinyl("24507c"), mat("fff6e0", .8), mat("8fc4e8", .8), mat("24507c", .7)
    box(0, 0, 0, 7.9, 9.7, .16, cover, .05)
    box(0, 0, .16, 7, 9, .34, page, .03, step=1)
    for i in range(12): box(0, 4.0 - i * .68, .5, 6.6, .045, .012, blue, 0)
    box(-2.4, 0, .5, .05, 8.8, .014, mat("ff7f79", .8), 0)
    text("AGENDA", 0, 3.65, .52, .62, ink)
    for i, t in enumerate(("1. Kevin", "2. Any other Kevin", "3. Doughnuts")): text(t, -2.1, 2.3 - i * .68, .52, .46, ink, align="LEFT")
    for i in range(14): ring(-3.1 + i * .48, -4.55, .36, .3, .05, steel(), (0, 90, 0))
with part("pen-back"):
    lathe(-4, 0, .725, [(.02, 0), (.1, .25), (.2, .8), (.22, 1), (.22, 7.6), (.1, 8)], vinyl("3a7fd0"), 20, (0, 90, 0))
    box(2.6, 0, .92, 2.0, .12, .1, steel(), .03)

for i, colour in ((1, "e2412f"), (2, "3a7fd0"), (3, "ffd84a"), (4, "4fb286"), (5, "e2412f")):
    wide, high, long = P[f"pen-{i}"]["size"]; r = high / 2
    with part(f"pen-{i}"):
        paint = vinyl(colour)
        lathe(0, -long / 2, r, [(.1, 0), (r * .86, .2), (r * .88, long * .62), (r * .8, long * .62), (r * .8, long * .65), (r, long * .65), (r, long - .2), (r * .7, long)], paint, 24, (-90, 0, 0))
        lathe(0, -long * .4, r, [(r * .9, 0), (r * .9, long * .46)], mat("fff6e0", .5), 24, (-90, 0, 0))
        box(0, long * .33, r * 1.9, .14, long * .24, .12, paint, .04)

with part("phone"):
    dark = vinyl(NAVY, .3)
    shapes, spots = [cyl(0, 0, .0, 2.6, 1.6, dark, .3, top=1.95)], []
    for i in range(3):
        a = P[f"phone-foot-{i}"]["at"]; b = P["phone"]["at"]; x, y = a[0] - b[0], b[2] - a[2]; spots.append((x, y))
        shapes += [cyl(x, y, 0, 1.25, 1.1, dark, .3, top=.95), tube([(0, 0, .5), (x, y, .5)], .55, dark, smooth=False)]
    blob(shapes, dark, .11, 7, .35)
    cyl(0, 0, 1.52, 1.45, .12, vinyl("3b5673"), .04)
    for i in range(24): a = i * 2.4; r = .26 * math.sqrt(i); cyl(r * math.cos(a), r * math.sin(a), 1.63, .07, .025, mat("0f1a26", .6), 0, n=8)
    for x, y in spots: cyl(x, y, 1.05, .28, .1, glow("5bff8a", 1.2), .03, n=16)

for id, words in (("card-kevin", "KEVIN"), ("card-also", "ALSO KEVIN"), ("card-linda", "LINDA")):
    wide, high, deep = P[id].get("size", [5.4, 1.9, 2.0])
    with part(id):
        card, ink, h, d = mat("fff8e8", .7), vinyl("1d3148"), high, deep / 2
        mesh([(s * wide / 2, y, z) for s in (-1, 1) for y, z in ((-d, 0), (0, h), (d, 0))], [(0, 3, 4, 1), (1, 4, 5, 2), (0, 1, 2), (3, 5, 4)], card)
        lean = math.degrees(math.atan2(d, h)); size = min(1.05, wide * .8 / max(4, len(words)) / .7)
        for s in (1, -1): text(words, 0, -s * (d * .52 + .04), h * .48, size, ink, (90 - lean, 0, 0 if s > 0 else 180))


def mug(id, colour, words="", turn=0):
    r = P[id]["radius"]
    with part(id):
        v = vinyl(colour, .28); cup(0, 0, 0, r * .93, r * 1.03, 3.0, v, .16, n=40)
        tube([(r * .95, 0, 2.4), (r * 1.5, 0, 2.35), (r * 1.62, 0, 1.2), (r * .92, 0, .7)], .2, v)
        cyl(0, 0, 2.6, r * .93, .04, mat("4a2411", .12), 0)
        for i, w in enumerate(words.split("\n")):
            for j, c in enumerate(w):
                a = (j - (len(w) - 1) / 2) * .36 / r + R(turn)
                text(c, r * 1.035 * math.sin(a), -r * 1.035 * math.cos(a), 2.1 - i * .55, .55, mat("ffffff" if colour != "ffffff" else "24507c", .5), (90, 0, math.degrees(a)))
mug("mug-blue", "3a7fd0", "WORLD'S\nOKAYEST\nGOLFER", 2)
mug("mug-white", YELLOW)
mug("mug-boss", "ffffff", "BOSS", 30)


# ---- Laptops ---------------------------------------------------------------------
def flat(x, y, w, h, z, colour, much=.9): return box(x, y, z, w, h, .01, glow(colour, much), 0)

def sheet(w, h, c):
    flat(0, c, w, h, .05, "eafff2"); flat(0, c + h * .44, w, h * .12, .08, "2f9a63")
    text("KEVIN_hours_FINAL_v9", -w * .47, c + h * .44, .11, h * .075, glow("ffffff"), align="LEFT")
    for i in range(1, 7): flat(-w / 2 + i * w / 7, c - h * .06, .04, h * .86, .07, "a9d9bd")
    for j in range(8): flat(0, c + h * .33 - j * h * .1, w, .04, .07, "a9d9bd")
    q = random.Random(3)
    for i in range(7):
        for j in range(7):
            if q.random() < .6: text("0", -w / 2 + (i + .5) * w / 7, c + h * .28 - j * h * .1, .1, h * .07, glow("1f5a3c", .7))

def muted(w, h, c):
    flat(0, c, w, h, .05, "1f3c5c", .7)
    coats, skins = ("7fd0d8", "ffb958", "ff8f7a", "93c3fa", "ffe08a", "b9a3f0"), ("ffae76", "a86a43", "ffd0a8", "7c4a2e", "ffae76", "d98f5c")
    for i in range(6):
        x, y = (i % 3 - 1) * w * .32, c + h * (.24 if i < 3 else -.2)
        flat(x, y, w * .3, h * .38, .08, coats[i], .85); flat(x, y - h * .14, w * .15, h * .09, .11, coats[(i + 2) % 6], .7)
        lathe(x, y + h * .0, .11, [(h * .085, 0), (h * .085, .02)], glow(skins[i], .85), 20)
    flat(0, c - h * .44, w * .62, h * .1, .11, "d8392b", 1); text("YOU'RE ON MUTE", 0, c - h * .44, .14, h * .07, glow("ffffff"))

def updating(w, h, c):
    flat(0, c, w, h, .05, "ff8a2e"); text("UPDATING", 0, c + h * .22, .08, h * .17, glow("ffffff"))
    text("Do not turn off your golf", 0, c + h * .02, .08, h * .075, glow("ffffff"))
    flat(0, c - h * .2, w * .72, h * .1, .08, "b34f0e", .8); flat(-w * .02, c - h * .2, w * .64, h * .07, .11, "fff0c8", 1.1)

LAPTOPS = {"laptop-1": ("5f7fa6", sheet), "laptop-2": (CORAL, muted), "laptop-3": ("c23a4a", updating)}
for id, (colour, screen) in LAPTOPS.items():
    w, h, d = P[id].get("size", [11, 7.4, 7.6]); v, dark = vinyl(colour), vinyl("2a2f3b")
    # The game draws the slab itself, painted to match.
    with ghost(id): box(0, 0, 0, w + 1.5, d + 1.5, .38, v, 0)
    with part(id):
        box(0, -d * .13, .4, w * .92, d * .56, .02, dark, 0)
        for r in range(4):
            for k in range(11): box((k - 5) * w * .08, -d * .34 + r * d * .135, .41, w * .068, d * .108, .07, vinyl("fff6e0" if (r * 7 + k * 3) % 13 else "ff7f5c", .5), .03, seg=1)
        box(0, d * .33, .4, w * .3, d * .2, .03, vinyl("8d97a8"), .01)
    # The lid lies along +y from its hinge, as gadgets/laptop.gd has it.
    lid = Matrix.Translation((0, -d / 2 - .2, .45)) @ Matrix.Rotation(R(104), 4, "X") @ Matrix.Rotation(math.pi, 4, "Y")
    with part(id, "lid", lid):
        box(0, h / 2, -.3, w, h, .3, v, .12)
        # You come at them from behind, so there is a screen on both sides.
        def side(): box(0, h / 2, 0, w * .92, h * .88, .03, dark, 0); screen(w * .88, h * .82, h / 2)
        side(); group(side, (0, 0, -.3), (0, 180, 0))



# ---- Past Kevin ------------------------------------------------------------------
with ghost("kevin"):
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=f"{courses}/models/kevin.glb")
    for o in set(bpy.data.objects) - before:
        if o.name.startswith("Back"): o.data.shape_keys.key_blocks["Slump"].value = 1
        if o.name.startswith("Head"): o.location = (0, 0, 2.75)
with ghost(): plate(-9.5, 3.5, 63.5, 72.5, .3, mat("ffffff"), 6)

with part("drool", floor=0):
    lathe(0, 0, .02, [(1.02, 0), (1, .025), (.9, .05), (.01, .055)], glass("d8f3fb", .3), 40).scale = (3, 2.2, 1)

with part("binder-spine", floor=0):
    red, dark = vinyl("e2412f"), vinyl("b52b22")
    for s in (-1, 1):
        def side(): box(0, 0, -3.85, .4, 9, 7.7, red, .15); box(-s * .22, 0, -3.5, .05, 8.4, 6.9, mat("fff6e0", .7), 0)
        group(side, (s * 3.0, 0, 3.6), (0, s * -20, 0))
    box(0, 0, 7.0, 2.6, 9, .42, dark, .18)
    for y in (-2.6, 2.6): ring(0, y, 6.3, .85, .11, steel(), (90, 0, 0), sides=3)
    group(lambda: box(.22, 0, -.8, .05, 5, 1.7, mat("fff6e0", .7), 0), (3.0, 0, 3.6), (0, -20, 0))

for i in range(3):
    with part(f"glass-{i}"):
        r = P[f"glass-{i}"]["radius"]
        lathe(0, 0, 0, [(r * .88, 0), (r, 3.4), (r - .12, 3.4), (r * .8, .2), (.01, .2)], glass("d8f4fb", .22), 28)
        cyl(0, 0, .2, r * .84, 2.0, glass("8fd6ee", .42), .05)


# ---- The doughnuts ---------------------------------------------------------------
SPRINKLES = ("fff6e0", "ffd84a", "5aa9e6", "4fb286", "ff7f5c")
def dough(r, t, bite, colour, seed=1):
    """The same ring as gadgets/doughnut.gd: the dough's middle is r out and .8 t up, with the bite facing +y."""
    half, start_at, arc = R(bite) / 2, R(90) + R(bite) / 2, math.tau - R(bite); n = 56; q = random.Random(seed)
    def sweep(section, m, close):
        v = [p for i in range(n + 1) for p in section(start_at + arc * i / n)]; k = len(v) // (n + 1); f = []
        for i in range(n):
            for j in range(k if close else k - 1): j2 = (j + 1) % k; f.append((i * k + j, (i + 1) * k + j, (i + 1) * k + j2, i * k + j2))
        if close: f += [tuple(range(k))[::-1], tuple(range(n * k, n * k + k))]
        mesh(v, f, m, True)
    def at(a, p, fat): return ((r + t * fat * math.cos(p)) * math.cos(a), (r + t * fat * math.cos(p)) * math.sin(a), max(.01, t * .8 + t * .9 * fat * math.sin(p)))
    sweep(lambda a: [at(a, math.tau * j / 16, 1.0) for j in range(16)], vinyl("e2a255", .55), True)
    def ice(a):
        low, far = -.12 - .22 * math.sin(a * 5 + seed) - .12 * math.sin(a * 11), math.pi + .12 + .2 * math.sin(a * 6)
        return [at(a, low + (far - low) * j / 13, 1.045 if 0 < j < 13 else .97) for j in range(14)]
    sweep(ice, vinyl(colour, .22), False)
    for i in range(60):
        a, p = start_at + .12 + (arc - .24) * q.random(), q.uniform(.5, 2.6)
        o = cyl(0, 0, -.17, .06, .34, vinyl(SPRINKLES[i % 5]), .02, n=6); x = at(a, p, 1.07)
        place(o, *x); o.rotation_euler = Euler((R(90), 0, q.uniform(0, 3))).to_matrix().to_euler()

with part("doughnut"): dough(P["doughnut"]["radius"], P["doughnut"]["thick"], P["doughnut"]["bite"], "ff6fa5")

for id, colour, stripe in (("doughnut-choc", "5b2c18", "fff1dc"), ("doughnut-white", "fff1dc", "5b2c18")):
    wide, high = P[id]["radius"] + P[id]["thick"], P[id]["thick"] * 1.7
    with part(id):
        up = lambda s: high * (.35 + .65 * s)
        lathe(0, 0, 0, [(wide * .84, 0), (wide * .93, high * .12), (wide, high * .34), (wide * .97, high * .42)], vinyl("e2a255", .55), 40)
        lathe(0, 0, 0, [(wide * 1.0, high * .33)] + [(wide * 1.004 * math.cos(R(a)), up(math.sin(R(a)))) for a in range(4, 90, 8)] + [(.01, high)], vinyl(colour, .22), 40)
        ball(wide * .9, 0, high * .45, .4, vinyl("c81e3a", .12))
        line, r = [], wide * .93
        for i in range(11):
            x = (-.8 + i * .16) * r
            for s in ((-1, 1) if i % 2 else (1, -1)): line.append((x, s * .7 * math.sqrt(r * r - x * x)))
        fine = [(a[0] + (b[0] - a[0]) * k / 6, a[1] + (b[1] - a[1]) * k / 6) for a, b in zip(line, line[1:]) for k in range(6)]
        tube([(x, y, up(math.sqrt(max(0, 1 - (x * x + y * y) / wide ** 2))) + .01) for x, y in fine], .07, vinyl(stripe, .3), smooth=False, sides=1)

with part("box-lid", floor=0):
    # Lined up with the box, not with the leaning piece.
    pink, dark, words = vinyl("ff9dbb", .5), vinyl("e86f98", .5), mat("fff6e0", .5)
    y = -127.3 - P["box-lid"]["at"][2]
    def lid():
        box(0, 0, 0, 20.6, .3, 15.5, dark, .12, step=2.5)
        for s in (-1, 1): box(s * 10.1, -.9, 0, .3, 1.6, 15.5, pk, .12)
        box(0, -.9, 15.2, 20.6, 1.6, .3, pk, .12)
        text("ONE EACH", 0, -.19, 8.6, 3.1, words, (90, 0, 0), deep=.03); text("(we count them)", 0, -.19, 5.9, 1.05, words, (90, 0, 0), deep=.03)
    pk = pink; group(lid, (0, -y, 2.1), (-16, 0, 0))
for id in ("box-left", "box-right", "box-back"):
    wide, high, long = P[id]["size"]
    with part(id): box(0, 0, 0, wide, long, high, vinyl("ff9dbb", .5), .12, step=1.5)
with part("green", floor=0):
    x, y = P["green"]["cup"][0], -P["green"]["cup"][1]
    q = random.Random(6)
    for i in range(26): ball(x + q.uniform(-3.8, -.8), y + q.uniform(-4.5, -1), .04, q.uniform(.04, .1), mat("e2a255", .9), n=6, rings=4)


# ---- The room --------------------------------------------------------------------
shell()
with part():
    for x, z, turn, colour in ((-31, -14, -90, CORAL), (-31, -46, -96, YELLOW), (31, -20, 90, YELLOW), (31, -60, 84, CORAL), (31, -98, 95, YELLOW), (-38, -87, -90, CORAL)): chair(x, -z, turn, colour)
    plant(-54, 154, 0, 1.15); plant(54, 152, 50, 1.0)
    for y in (20, 65, 110): lamp(0, y, 56)
with part("room", "still"):
    for y, colour in ((30, YELLOW), (75, "ff9dbb"), (120, "ffd84a")): poster(78.4, y, 20, colour)
    for y in (20, 65, 110): cyl(0, y, 65, .3, 30, vinyl(NAVY), 0, n=8)
    clock(44, 169, 45, 15)
    box(0, 169.4, 12, 64, 1, 42, vinyl(NAVY), .5); box(0, 168.8, 14, 60, .4, 38, mat("fffaf0", .6), .05)
    text("SYNERGY", -4, 168.4, 45.5, 6, mat("24507c", .6), (90, 0, 0))
    bars = ("5fb4f0", "4cc48a", "ffd35a", "ffb468", "ff8068", "e2412f")
    for i, h in enumerate((22, 20, 16, 11, 7, 3)): box(-20 + i * 8.3, 168.4, 16.5, 5.6, .5, h, mat(bars[i], .5), .15)
    line = [(-24, 167.6, 43.5), (-8, 167.6, 41.5), (8, 167.6, 34), (24.5, 167.6, 18.5)]
    tube(line, .5, mat("e2412f", .5)); mesh([(27.5, 167.5, 15.5), (22.3, 167.5, 18.4), (25.6, 167.5, 21)], [(0, 1, 2)], mat("e2412f", .5))

paper_plane()
save("meeting")
