"""Makes the finished look of "Office 2: Under the desks".
Usage: python tools/models/office_under.py courses   (needs bpy, see courses/README.md)"""
import sys
from office_kit import *
from office_room import CREAM, NAVY, chair, clock, lamp, plant, shell

P = start(sys.argv[1], "office_2-under")
CORAL, YELLOW, PAGE, HERE = "e8744f", "ffb958", mat("fff6e0", .8), Matrix.Identity(4)
CARPET = mat("d9806a", 1, "cloth")

c, g = P["carpet"], P["green"]
X0, X1 = c["at"][0] - c["size"][0] / 2, c["at"][0] + c["size"][0] / 2
NEAR, FAR = -c["at"][2] - c["size"][2] / 2, -c["at"][2] + c["size"][2] / 2
END = FAR + g["size"][2]
with part("carpet", shade=7, world=True): plate(X0, X1, NEAR, FAR, 0, CARPET, .55)


# ---- Feet --------------------------------------------------------------------------
def shoe(id, laces="fff6e0"):
    """The heel at the origin and the toes along +y, as gadgets/shoe.gd has it."""
    p = P[id]; leather, sole = vinyl(p["color"], .3), vinyl("24272d", .5)
    def foot():
        outline = [(-.05, 1.0), (.4, 1.42), (2, 1.5), (4.2, 1.42), (6, 1.66), (7.6, 1.68), (8.9, 1.25), (9.5, .7)]
        loft([(0, y, .2, w + .08, .2) for y, w in outline], sole, 28, 3)
        box(0, 1.5, 0, 2.7, 2.8, .42, sole, .12)
        loft([(0, .05, 1.5, .9, 1.1), (0, .35, 1.85, 1.3, 1.5), (0, 1.6, 1.98, 1.42, 1.66), (0, 3.2, 1.9, 1.4, 1.6), (0, 4.4, 1.55, 1.42, 1.25), (0, 5.8, 1.28, 1.56, .96), (0, 7.4, 1.2, 1.6, .86), (0, 8.7, 1.08, 1.22, .74), (0, 9.35, .95, .66, .5)], leather, 32, 2.5)
        ring(0, 1.95, 3.35, 1.18, .26, leather, (-14, 0, 0), (1, 1.15, 1))
        for i in range(4):
            y = 3.7 + i * .62; z = 3.36 - i * .37
            tube([(-.72, y, z - .16), (0, y + .06, z + .12), (.72, y, z - .16)], .1, vinyl(laces, .7))
        for s in (-1, 1): tube([(0, 3.5, 3.5), (s * .8, 3.6, 3.75), (s * 1.15, 3.9, 3.3), (s * .5, 3.8, 3.35), (0, 3.6, 3.5)], .1, vinyl(laces, .7))
        cyl(0, 1.95, 2.9, 1.02, 3.4, vinyl(p.get("sock", "e2412f"), .8), .1, n=24)
    def leg():
        cloth = mat(p.get("trousers", "3a5f8f"), .8)
        lathe(0, 1.95, 0, [(1.7, 5.0), (2.0, 4.95), (2.06, 5.1), (2.05, 5.8), (2.0, 5.9), (1.9, 9), (1.98, 13), (2.15, 16), (2.1, 18), (2.5, 27)], cloth, 32)
    if p["does"] == "tap":
        with part(id, "foot", HERE): foot()
        with part(id): leg()
    else:
        with part(id, "foot", HERE): foot(); leg()
for id in ("shoe-tap", "shoe-tap2", "shoe-kick", "shoe-still"): shoe(id)

# ---- The chair, as gadgets/office_chair.gd has it -----------------------------------
with part("chair", "body", HERE, shade=5):
    r, w = P["chair"]["radius"], P["chair"]["wheel"]; dark = vinyl(NAVY); top = w * 2 + .5
    for i in range(5):
        def leg():
            tube([(0, 0, top + 1.0), (0, r * .5, top + .7), (0, r, top + .1)], .62, dark, [1.35, 1.05, .8])
            cyl(0, r, w, .22, top - w, steel(), .05)
            for s in (-1, 1): cyl(s * .5 - .33, r, w, w, .66, dark, .18, (0, 90, 0), 32); cyl(s * .5 + s * .34 - .02, r, w, w * .45, .04, steel(), 0, (0, 90, 0), 24)
            box(0, r, w * 1.15, 1.5, 1.5, w * .95, dark, .3)
        group(leg, turn=(0, 0, i * 72))
    cyl(0, 0, top - .1, 1.5, 2.4, dark, .3); cyl(0, 0, top + 2, .72, 7.6, steel(), .1)
    box(0, 0, top + 9.2, 6, 6, .8, dark, .3)
    box(0, 0, top + 9.9, 14.6, 14.2, 2.8, mat(P["chair"]["color"], .7, "cloth"), 1.3, step=3)
    tube([(0, -4, top + 9.7), (0, -8.8, top + 9.8), (0, -9.6, top + 14), (0, -9.2, top + 18)], .75, dark)
    box(0, -8.3, top + 15, 13.4, 2.6, 13, mat(P["chair"]["color"], .7, "cloth"), 1.2, step=3)

# ---- The hoover, nose along +y ------------------------------------------------------
with part("hoover", "body", HERE, shade=3):
    r, h = P["hoover"]["radius"], P["hoover"]["high"]; v = vinyl("fff1d0", .3)
    lathe(0, 0, 0, [(r - .35, .16), (r - .05, .3), (r, .6), (r, h - .55), (r - .12, h - .2), (r - .4, h - .02), (r * .74, h), (.01, h)], v, 56)
    lathe(0, 0, 0, [(r + .02, .7), (r + .05, .72), (r + .05, 1.0), (r + .02, 1.02)], vinyl(CORAL), 56)
    lathe(0, 0, h, [(r * .6, -.02), (r * .6, .05), (r * .57, .09), (.01, .09)], vinyl(NAVY), 44)
    # A wide mouth, and eyes that have seen what is under there.
    loft([(0, r * .8, .42, r * .62, .26), (0, r * .985, .42, r * .4, .28)], vinyl("15181c", .8), 28, 5)
    for s in (-1, 1): ball(s * .55, r * .9, h - .12, .36, mat("ffffff", .3)); ball(s * .52, r * .9 + .27, h - .06, .17, vinyl("15181c", .2)); place(box(0, 0, 0, .7, .4, .13, v, .05), s * .56, r * .9 + .06, h + .16, (18, s * 14, 0))
    text("KEVIN JR.", 0, -.12, h + .1, .56, mat("fff6e0", .5)); text("NIGHT SHIFT", 0, -.75, h + .1, .24, mat(YELLOW, .5))
    cyl(0, .75, h + .08, .3, .07, vinyl("5fa3a6"), .02)
with part("hoover", "brush", HERE, shade=0):
    cyl(0, 0, -.02, .22, .14, vinyl(NAVY), .03)
    for i in range(5): group(lambda: [tube([(0, .1, 0), (.12, .5, -.03), (.38, .85, -.06)], .06, vinyl(YELLOW, .8)), tube([(0, .1, 0), (.02, .5, -.03), (.22, .9, -.06)], .05, vinyl(YELLOW, .8))], turn=(0, 0, i * 72))


# ---- Cables ------------------------------------------------------------------------
def curve(path, fine=6):
    """The same line as gadgets/cable.gd."""
    q = [Vector((x, -z, 0)) for x, z in path]; out = []
    for i in range(len(q) - 1):
        a, b, c, d = q[max(i - 1, 0)], q[i], q[i + 1], q[min(i + 2, len(q) - 1)]
        for k in range(fine):
            t = k / fine; out.append(.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t ** 3))
    return out + [q[-1]]
def cable(id, thin):
    p = P[id]; r = p["radius"]; line = curve(p["path"])
    with part(id, world=True, shade=0):
        tube([(q.x, q.y, r) for q in line], r, vinyl(p["color"], .45), smooth=False, sides=5)
        for n, colour in enumerate(thin):
            wound, far = [], 0
            for i, q in enumerate(line):
                if i: far += (q - line[i - 1]).length
                on = (line[min(i + 1, len(line) - 1)] - line[max(i - 1, 0)]).normalized(); a = 1.57 + math.sin(far * .16 + n * 2.2) * .85
                wound.append((q.x - on.y * math.cos(a) * (r + .12), q.y + on.x * math.cos(a) * (r + .12), max(.17, r + math.sin(a) * (r + .1))))
            tube(wound, .17, vinyl(colour, .45), smooth=True, detail=3)
        for i in range(4, len(line) - 2, 9):
            on = (line[i + 1] - line[i - 1]).normalized()
            place(cyl(0, 0, -.2, r + .24, .4, vinyl(YELLOW), .08, n=24), 0, 0, 0)
            bpy.context.scene.collection.objects[-1].matrix_world = Matrix.Translation((line[i].x, line[i].y, r)) @ on.to_track_quat("Z", "Y").to_matrix().to_4x4()
cable("cable-front", (CORAL, "ffe9c4", "4fb286")); cable("cable-start", ("ffe9c4",))

# ---- Things on the floor -------------------------------------------------------------
with part("brick"):
    w, h, l = P["brick"]["size"]; box(0, 0, 0, w, l, h, vinyl("3a3f49", .5), .5, seg=4)
    box(0, -l / 2 - .01, h * .2, w * .72, .05, h * .6, mat("fff6e0", .7), .02)
    text("DO NOT UNPLUG", 0, -l / 2 - .05, h * .62, .95, vinyl("e2412f"), (90, 0, 0)); text("(we don't know what it does)", 0, -l / 2 - .05, h * .36, .46, vinyl(NAVY), (90, 0, 0))
    cyl(w * .42, -l / 2 - .02, h * .5, .22, .1, glow("5bff8a", 1.2), .03, (90, 0, 0), 16)
    tube([(w / 2 - .2, 0, 1), (w / 2 + 1.2, 0, .6), (w / 2 + 3, .8, .35), (w / 2 + 5, 3, .3)], .3, vinyl("15181c"))
with part("tower"):
    w, h, l = P["tower"]["size"]; beige = vinyl("ffe9c4"); f = -l / 2
    box(0, 0, 0, w, l, h, beige, .5, step=2.5)
    box(0, f - .1, .5, w - .8, .5, h - 1, vinyl("f7dcae"), .2)
    for i in range(2): box(0, f - .32, h - 3 - i * 1.9, w - 1.8, .3, 1.5, beige, .12); box(1.6, f - .5, h - 2.5 - i * 1.9, .9, .2, .3, vinyl(NAVY), .05)
    box(0, f - 1.6, h - 7, w - 2, 3, .3, vinyl("2a2f3b"), .1); lathe(0, f - 1.7, h - 6.7, [(1.35, 0), (1.35, .05), (.25, .05)], steel("ffd0ec", .15), 32)
    for i in range(7): box(0, f - .34, 1.6 + i * .42, w - 2.6, .12, .16, vinyl(NAVY), 0)
    cyl(0, f - .3, h * .5, .75, .3, vinyl(CORAL), .1, (90, 0, 0)); cyl(1.9, f - .3, h * .5, .18, .15, glow("5bff8a", 1.2), .03, (90, 0, 0), 16)
    text("KEVINTOSH", 0, f - .38, h * .4, .72, vinyl(NAVY), (90, 0, 0))
    place(box(0, 0, 0, 2.4, .05, 2.4, mat("ffd84a", .8), 0), -w * .1, f - .4, h * .58 + 1, (0, 6, 0)); text("BACK IN\n5 MINS\n(1998)", -w * .1, f - .45, h * .58 + 1, .42, vinyl(NAVY), (90, 0, 0))
with part("drawers", shade=10):
    w, h, l = P["drawers"]["size"]; body = vinyl("8fd0cf"); f = -l / 2
    box(0, 0, 0, w, l, h, body, .4, step=2.5)
    for i, tall in enumerate((.42, .27, .24)):
        z = .5 + h * sum((.42, .27, .24)[:i]) + i * .1
        box(0, f - .15, z, w - .7, .5, h * tall - .3, vinyl("a8dfe0"), .2); tube([(-1.5, f - .4, z + h * tall * .68), (-1.4, f - .9, z + h * tall * .68), (1.4, f - .9, z + h * tall * .68), (1.5, f - .4, z + h * tall * .68)], .2, steel(), smooth=False)
        t = ("MISC", "MISC 2", "BISCUITS")[i]; box(0, f - .42, z + h * tall * .3, 4.2, .1, 1.3, PAGE, .03); text(t, 0, f - .49, z + h * tall * .3 + .65, .8, vinyl(NAVY), (90, 0, 0))
    # Things people have stuck on the side.
    s = w / 2 + .02
    for y, z, c, words in ((-3, 6, "ffd84a", "GONE\nTO\nLUNCH"), (1.2, 6.8, "ff9dbb", "STILL\nAT\nLUNCH"), (-1, 2.6, "fff6e0", "KEVIN\nWOZ ERE")): place(box(0, 0, 0, .05, 3, 3, mat(c, .8), 0), s, y, z, (4 * (y - .5), 0, 0)); text(words, s + .04, y, z, .62, vinyl(NAVY), (90, 0, 90))
with part("plug"):
    w, h, l = P["plug"]["size"]; box(0, 0, 0, w, l, h, vinyl("3a3f49", .5), .5, seg=4); text("PULL", 0, -l * .1, h + .01, .8, mat("fff6e0", .6))
with part("trunk-side", world=True):
    # The plastic trunking: a channel with a lid that somebody has lost.
    a, b, k = P["trunk-side"], P["trunk-floor"], P["trunk-back"]; v = vinyl("fff8e6", .35)
    for q in (a, b, k): box(q["at"][0], -q["at"][2], q["at"][1] - q["size"][1] / 2, q["size"][0], q["size"][2], q["size"][1], v, .1 if q is not b else 0, step=1 if q is b else 0)
for id in ("skirting-left", "skirting-end", "skirting-back"): swap(id, vinyl(CREAM), .06)
with part("skirting-left"):
    w, h, l = P["skirting-left"]["size"]
    # The socket that the plug is in, and a mouse who has done well for itself.
    box(w / 2 + .05, -(-P["plug"]["at"][2]) * 0 + (-P["plug"]["at"][2]) - (-P["skirting-left"]["at"][2]), .3, .3, 4, 3, vinyl("ffffff"), .1)
    y = 14 - (-P["skirting-left"]["at"][2]) - 58
    lathe(w / 2 - .1, y, .1, [(1.1, 0), (1.1, .16)], vinyl("15181c", .9), 32, (0, 90, 0)); ring(w / 2 + .06, y, .1, 1.15, .14, vinyl(CORAL), (0, 90, 0)); text("NO GOLF", w / 2 + .03, y, 2.2, .7, vinyl(NAVY), (90, 0, 90))
with part("hump-top"):
    w, h, l = P["hump-top"]["size"]
    box(0, 0, 0, w, l, h, vinyl(NAVY, .6), 0)
    for i in range(14): place(box(0, 0, 0, .5, l * 1.05, .02, vinyl(YELLOW), 0), -w / 2 + .9 + i * w / 14, 0, h + .012, (0, 0, -22))
with part("report"):
    w, h, l = P["report"]["size"]; tilt = math.degrees(math.atan2(h, l)); far = math.hypot(h, l)
    # Its foot is at the origin, and it goes up along +y.
    def words():
        text("ANNUAL REPORT", 0, far * .7, .02, .42, vinyl(NAVY)); text("we had one", 0, far * .5, .02, .4, vinyl(NAVY))
    group(words, (0, 0, .02), (tilt, 0, 0))
    for i in range(6): box(0, l + .03, .08 + i * h / 6.4, w - .1, .1, h / 7, PAGE, 0)
q = random.Random(2)
for i in range(7):
    with part(f"ball-{i}", floor=0):
        r = P[f"ball-{i}"]["radius"]; o = ball(0, 0, r * .9, r * 1.03, mat("fff6e0", .85), n=11, rings=8)
        for v in o.data.vertices: v.co *= q.uniform(.86, 1.08)
        for f in o.data.polygons: f.use_smooth = False
with part("crumbs", floor=0):
    w, _, l = P["crumbs"]["size"]
    for i in range(190):
        a, far = q.uniform(0, 6.28), q.random() ** .6; r = q.uniform(.03, .1)
        place(ball(0, 0, 0, r, mat(("ffb958", "f0a040", "ffd07a")[i % 3], .8), (1.2, 1, .6), 6, 4), math.cos(a) * far * w / 2, math.sin(a) * far * l / 2, .02, (0, 0, q.uniform(0, 180)))
    for x, y, a in ((-1.2, .8, 20), (1.5, -.9, 80), (.4, 1.4, 130)):
        # Crisps, dropped by the red socks.
        def crisp():
            v = [(u * .75 * math.sqrt(max(0, 1 - (t * .8) ** 2)), t * 1.0, .1 + .28 * t * t - .1 * u * u) for t in [j / 4 for j in range(-4, 5)] for u in [k / 4 for k in range(-4, 5)]]
            o = mesh(v, [(j * 9 + k, j * 9 + k + 1, j * 9 + k + 10, j * 9 + k + 9) for j in range(8) for k in range(8)], vinyl(YELLOW, .7), True); m = o.modifiers.new("s", "SOLIDIFY"); m.thickness = .05
        group(crisp, (x, y, .02), (0, 0, a))

# ---- The paper cup that is the hole ---------------------------------------------------
def band(r0, r1, high, m):
    v = [(r * math.cos(a), r * math.sin(a), z) for r, z in ((r0, 0), (r1, high)) for a in [i * math.tau / 48 for i in range(48)]]
    return mesh(v, [(i, (i + 1) % 48, (i + 1) % 48 + 48, i + 48) for i in range(48)], m, True)
with part("cup-end", world=True):
    a, b, e = P["cup-side-1"], P["cup-side1"], P["cup-end"]; x = (a["at"][0] + b["at"][0]) / 2
    mouth, back = -a["at"][2] - a["size"][2] / 2 - .1, -e["at"][2] + e["size"][2] / 2 - .1; long = back - mouth; low = .95
    paper, teal = mat("ffffff", .7), vinyl("5fa3a6", .6)
    def r(t): return 1.98 - .22 * t
    lathe(x, mouth, low, [(.01, long - .3), (r(1) - .06, long - .3), (r(0) - .06, 0), (r(0), 0), (r(1) + .02, long), (.01, long)], paper, 48, (-90, 0, 0))
    lathe(x, mouth, low, [(.01, long - .34), (r(1) - .08, long - .34), (r(0) - .08, .04), (r(0) - .07, .04), (r(1) - .07, long - .32), (.01, long - .32)], glow("ffe6c0", .85), 48, (-90, 0, 0))
    group(lambda: band(r(.38) + .02, r(.72) + .02, long * .34, teal), (x, mouth + long * .38, low), (-90, 0, 0)); ring(x, mouth, low, r(0) - .02, .12, paper, (90, 0, 0), sides=3)
    for j, ch in enumerate("COFFEE"):
        k = (j - 2.5) * .3; text(ch, x + math.sin(k) * (r(.55) + .05), mouth + long * .55, low + math.cos(k) * (r(.55) + .05), .75, mat("fff6e0", .6), (0, math.degrees(k), 0))
with part("green", floor=0, shade=0):
    # A splash of cold coffee round it. The hole itself is the game's.
    ring(g["cup"][0], -g["cup"][1], .0, .5, .035, vinyl("4a2411", .2), size=(1, 1, .5))

# ---- The bin, the desks over your head and the room --------------------------------------
shell(X0 - 1.6, 75, NEAR - 14, END + 1.6, -1.25, 74, side=1)
with part():
    def bin(): cup(0, 0, 0, 3.4, 4.3, 9.2, vinyl(YELLOW, .5), .16, n=40); ring(0, 0, 9.2, 4.25, .16, vinyl("e09a3c")) 
    group(bin, (15.6, 36, 4.2), (0, 97, 28))
    wood, edge = mat("dc9a56", .4), vinyl("b56c35")
    for x, y, t, col in ((36, -20, 200, YELLOW), (44, 22, 20, CORAL), (62, 44, 150, "4fb286")): chair(x, y, t, col, 0)
    plant(66, -48, 0, 1.2, 0); plant(27, 52, 30, .9, 0)
    for y in (-30, 24): lamp(34, y, 58)
with part("room", "still"):
    # They would keep all the light out, so they have no shadow in the game.
    for y0, y1 in ((-37, 1), (18, 43)):
        box(-1.2, (y0 + y1) / 2, 23.4, 31, y1 - y0, 1.2, wood, .4, step=6)
        for y in (y0 + 2, y1 - 2): box(14, y, 0, 1.0, 1.0, 23.4, vinyl("c4c8cc", .4), .2); box(-1, y, 22.2, 30, 1.0, 1.2, vinyl("c4c8cc", .4), .2)
        # Where all the chewing gum goes.
        for i in range(7): ball(q.uniform(-12, 12), q.uniform(y0 + 3, y1 - 3), 23.35, .5, vinyl(("ff9dbb", "8fd0cf", "fff6e0")[i % 3], .6), (1, 1.2, .4), 12, 6)
    for x0, y0 in ((30, -34), (52, 8)): box(x0 + 14, y0 + 16, 23.4, 26, 34, 1.2, wood, .4, step=8); [box(x0 + 14 + a * 12, y0 + 16 + b * 16, 0, 1, 1, 23.4, vinyl("c4c8cc", .4), .2) for a in (-1, 1) for b in (-1, 1)]
    for y in (-30, 24): cyl(34, y, 67, .3, 8, vinyl(NAVY), 0, n=8)
    clock(36, END - .2, 44, 10, 30, r=11)

save("under")
