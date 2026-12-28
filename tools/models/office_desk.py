"""Makes the finished look of "Office 1: Your desk".
Usage: python tools/models/office_desk.py courses   (needs bpy, see courses/README.md)"""
import sys
from office_kit import *
from office_room import CREAM, NAVY, chair, clock, lamp, person, plant, shell

P = start(sys.argv[1], "office_1-desk")
CORAL, YELLOW, PAGE = "e8744f", "ffb958", mat("fff6e0", .8)
S = .32

desk = P["desk"]; end = P["desk-end"]; green = P["green"]
W, NEAR, FAR = desk["size"][0] / 2, -(desk["at"][2] + desk["size"][2] / 2), -(end["at"][2] - end["size"][2] / 2)
cut = [green["at"][0] - green["size"][0] / 2, green["at"][0] + green["size"][0] / 2, -green["at"][2] - green["size"][2] / 2, -green["at"][2] + green["size"][2] / 2]
with part("desk", shade=8, world=True):
    worktop(-W, W, NEAR, FAR, mat("e0a05c", .34, "wood"), vinyl("b56c35"), cut)
    for y in (NEAR + 5, FAR - 5): box(0, y, -22.6, 2.4, 1.6, 21.4, vinyl("c4c8cc", .4), .3); box(0, y, -23.4, 2 * W - 1, 1.8, 1, vinyl("c4c8cc", .4), .3)
    # A cable that goes down the hole with you.
    x, y = green["at"][0] + green["cup"][0], -green["at"][2] - green["cup"][1]

with part("green", floor=0):
    x, y = green["cup"][0], -green["cup"][1]
    ring(x, y, .03, .93, .13, vinyl(NAVY), sides=3)
    tube([(x - .2, y + .75, -.7), (x - .3, y + 1.0, .5), (x - 1.6, y + 1.5, .25), (x - 4, y + 1.1, .2), (x - 6.3, y + 3.6, .2), (-green["size"][0] / 2 + .3, y + 4.4, .2)], .2, vinyl(NAVY), detail=10)

with part("partition", floor=0):
    t = P["partition"]["size"]; box(0, 0, -23, t[0], t[2], 36, mat("5fa3a6", 1, "cloth"), .1, step=5); box(0, 0, 13, t[0] + .5, t[2] + .4, 1, vinyl(CORAL), .4)
    q = random.Random(3)
    for i in range(11):
        c = ("ffd84a", "ff9dbb", "8fd0cf", YELLOW)[i % 4]; y = -8 + (i % 6) * 4.6 + q.uniform(-.6, .6)
        place(box(0, 0, 0, .06, 3.2, 3.2, mat(c, .8), 0), .84, y, 9.2 - (i // 6) * 4.4 + q.uniform(-.4, .4), (q.uniform(-7, 7), 0, 0))
    for y, words in ((-34, "HANG\nIN\nTHERE"), (33, "DAYS SINCE\nLAST MEETING\n0")):
        box(.86, y, 1.6, .1, 8.6, 9.6, mat("fff6e0", .7), .03)
        for i, w in enumerate(words.split("\n")): text(w, .93, y, 9 - i * 2.6, 1.15 if len(w) > 5 else 2.0, vinyl(NAVY), (90, 0, 90))

with part("tray"):
    w, h, l = P["tray"]["size"]; wire = vinyl(NAVY)
    for i in range(5): place(box(0, 0, 0, w - .15 * (i % 2), l - .1 * (i % 3), h / 5 - .02, PAGE, .02, step=2.5 if i == 4 else 0), 0, 0, h / 5 * (i + .5) - .01, (0, 0, (.5, -.7, .3, -.4, 0)[i]))
    text("Welcome to the team!", 0, 2.6, h + .012, .8, vinyl(NAVY)); text("(you are a ball now)", 0, 1.4, h + .012, .5, vinyl(NAVY))
for id in ("tray-side", "tray-back"): swap(id, vinyl(NAVY), .15)

# ---- The keyboard, with the same rows as gadgets/keyboard.gd -------------------------
wide, high, long = P["keyboard"]["size"]; UP = .2
half = (wide / 2 - .35, long / 2 - .35); pitch = ((half[0] * 2 - .3) / 5, (half[1] * 2 - .3) / 15); n = 0
with ghost("keyboard"): box(0, 0, 0, wide + .7, long + .7, high, PAGE, 0)
def key(type, row, column, length, rows=1.0):
    global n
    at = Matrix.Translation((-half[0] + .15 + (row + .5) * pitch[0], -half[1] + .15 + (column + length / 2) * pitch[1], high + UP / 2))
    special = type == "" or len(type) > 1; w, l = pitch[0] * rows - .1, length * pitch[1] - .1
    with part("keyboard", f"keys-{n}", at, shade=1.2):
        box(0, 0, -UP / 2, w, l, UP, vinyl(YELLOW if special else "fff8e6", .45), .09)
        if type.strip(): text(type, 0, 0, UP / 2 + .012, .5, vinyl(NAVY), (0, 0, 90))
    n += 1
for r, line in enumerate(("1234567890-=", "QWERTYUIOP[]", "ASDFGHJKL;'#", "ZXCVBNM,./<>")):
    for i, c in enumerate(line): key(c, r, i + r * .33, 1)
for i in range(2): key("<" if i == 0 else "#", i, 12 + i * .33, 2.9 - i * .33)
key("ENTER", 2.5, 12.99, 2, 2); key(" ", 4, 3, 7)
for i in range(3): key("", 4, i, 1)
for i in range(5): key("", 4, 10 + i, 1)

with part("monitor", floor=0):
    w, h, d = P["monitor"]["size"]; foot = P["monitor-foot"]["size"]; beige = vinyl("ffe9c4"); up = P["monitor-foot"]["size"][1]
    box(0, 0, 0, foot[0], foot[2], up + .3, vinyl(CORAL), .5)
    box(0, 0, up, w, d, h, beige, .9, seg=4)
    loft([(0, d / 2 - .3, up + h / 2, w * .42, h * .42), (0, d / 2 + 2.6, up + h / 2, w * .34, h * .34), (0, d / 2 + 4.0, up + h / 2 - .4, w * .24, h * .24)], beige, p=5)
    s = P["screen"]["size"]; mid = P["screen"]["at"][1]
    # A frame round the screen, which the game writes on itself.
    for sx in (-1, 1): box(sx * (s[0] / 2 + .3), -d / 2 - .02, mid - s[1] / 2 - .6, .6, .4, s[1] + 1.2, vinyl("2a2f3b"), .1)
    for sz in (-1, 1): box(0, -d / 2 - .02, mid + sz * (s[1] / 2 + .3) - .3, s[0], .4, .6, vinyl("2a2f3b"), .1)
    cyl(foot[0] * .4, -foot[2] / 2, up * .5, .2, .1, glow("5bff8a", 1.2), .03, (90, 0, 0), 16)
    text("KEVINTOSH", 0, -foot[2] / 2 - .012, up * .5, .7, mat("fff6e0", .5), (90, 0, 0))

# ---- Somebody else's hand ----------------------------------------------------------
with part("mouse", "body", Matrix.Identity(4), shade=3):
    # Lying along x with its nose at -x, as gadgets/desk_mouse.gd has it.
    beige, skin, shirt = vinyl("ffe9c4"), vinyl("ffae76", .45), vinyl("93c3fa", .6)
    def mouse(): loft([(0, -2.02, .55, .55, .5), (0, -1.9, .6, .9, .6), (0, -1, .66, 1.12, .64), (0, .6, .66, 1.15, .64), (0, 1.7, .58, .95, .56), (0, 2.02, .5, .5, .42)], beige, 32, 3)
    group(mouse, (0, 0, 0), (0, 0, 90))
    for y in (-.45, .45): box(-1.2, y, 1.2, 1.3, .82, .12, vinyl("fff8e6"), .05)
    tube([(-1.95, 0, .5), (-3.2, .3, .2), (-5, 1.8, .16), (-7.5, 2.0, .16), (-12, 6, .16)], .14, vinyl(CORAL))
    def hand():
        o = [loft([(0, -2.2, 0, .75, .6), (0, -.6, .05, .95, .6), (0, .8, .1, 1.35, .62), (0, 2, .05, 1.35, .5), (0, 2.5, 0, 1.1, .38)], skin)]
        for x, far in ((-1.0, 1.7), (-.34, 2.15), (.34, 2.0), (1.0, 1.4)): o.append(tube([(x, 1.9, .05), (x * 1.1, 1.9 + far * .5, .22), (x * 1.15, 1.9 + far * .85, -.12), (x * 1.15, 1.9 + far, -.4)], .36, skin, [1.1, 1, .92, .8]))
        o.append(tube([(1.0, -.2, -.1), (1.7, .7, -.35), (1.85, 1.7, -.6)], .42, skin, [1.2, 1, .8]))
        blob(o, skin, .12, 7, .4)
        for x, far in ((-1.0, 1.7), (-.34, 2.15), (.34, 2.0), (1.0, 1.4)): ball(x * 1.15, 1.9 + far * .92, .06, .2, vinyl("ffd9b8", .3), (.9, 1.2, .5), 10, 6)
    group(hand, (.9, 0, 1.75), (0, 0, 90))
    tube([(2.9, 0, 1.75), (3.4, 0, 1.8), (9, .1, 3.2), (16, .6, 6.2), (29, 2.2, 10.0)], 1, shirt, [1.0, 1.25, 1.55, 2.1, 2.9], detail=10, sides=5)
    group(lambda: lathe(0, 0, 0, [(1.05, 0), (1.34, .05), (1.36, .9), (1.0, .95)], vinyl("f4f4f0", .6), 28), (2.6, 0, 1.7), (0, 82, 0))
with ghost("mouse"): box(0, 0, 0, 5, 2.4, 1.3, PAGE, .3)

with part():
    # Also Kevin. It's nine in the morning.
    def him(): person("93c3fa", nod=-8)
    group(him, (25.5, -.6, 1.5), (0, 0, 90))
    group(lambda: chair(0, 0, 90, CORAL, -23), (37, -1, -1), size=1.2)

# ---- The rest of the desk ------------------------------------------------------------
swap("notes-pink", mat("ff9dbb", .8), .04); swap("notes-yellow", mat("ffd84a", .8), .04)
with part("notes-pink"): text("CALL\nKEVIN", 0, .1, P["notes-pink"]["size"][1] + .012, .9, vinyl(NAVY))
with part("pen-pot"):
    r, h = P["pen-pot"]["radius"], P["pen-pot"]["height"]; cup(0, 0, 0, r, r, h, vinyl("5fa3a6"), .2)
    for i, c in enumerate(("ffd84a", "e2412f", "3a7fd0", "4fb286")): tube([(.5 * math.cos(i * 1.6), .5 * math.sin(i * 1.6), .4), (1.5 * math.cos(i * 1.6 + .3), 1.5 * math.sin(i * 1.6 + .3), 7.4 + i * .3)], .24, vinyl(c), smooth=False)
with part("mug"):
    r, h = P["mug"]["radius"], P["mug"]["height"]; v = vinyl("ffffff", .28)
    cup(0, 0, 0, r * .96, r * 1.02, h, v, .16, n=44); cyl(0, 0, h * .84, r * .93, .04, mat("4a2411", .12), 0, n=40)
    t = P["mug-handle"]["at"]; x = t[0] - P["mug"]["at"][0]; s = 1 if x > 0 else -1
    tube([(s * r * .95, 0, h * .8), (s * r * 1.5, 0, h * .78), (s * r * 1.58, 0, h * .38), (s * r * .94, 0, h * .2)], .27, v, sides=4)
    for i, w in enumerate(("WORLD'S", "OKAYEST", "GOLFER")):
        for j, c in enumerate(w):
            a = (j - (len(w) - 1) / 2) * .26; text(c, r * 1.035 * math.sin(a), -r * 1.035 * math.cos(a), h * .64 - i * .72, .72, vinyl("24507c"), (90, 0, math.degrees(a)))

def pile(id, seed, words):
    w, h, l = P[id]["size"]; q = random.Random(seed); many = round(h / .26)
    with part(id):
        for i in range(many):
            last = i == many - 1; d = 0 if last else q.uniform(.0, .22)
            place(box(0, 0, 0, w - d, l - d, h / many - .035, mat("fff6e0" if i % 5 else "ffe3b0", .8), .02, step=2.5 if last else 0), 0, 0, h / many * (i + .5), (0, 0, 0 if last else q.uniform(-.5, .5)))
        for i, (t, size) in enumerate(words): text(t, 0, l * .3 - i * 1.5, h + .012, size, vinyl(NAVY), align="CENTER")
        for i in range(6): box(0, l * .3 - len(words) * 1.5 - i * .7, h, w * .7 - (i % 3), .16, .012, mat("9fb0c0", .8), 0)
pile("stack-front", 1, (("TO DO", 1.6), ("(part 1 of 9)", .8)))
pile("stack-back", 2, (("DONE", 1.6), ("(all of it)", .8)))
with part("ruler"):
    w, h, l = P["ruler"]["size"]; tilt = math.degrees(math.atan2(h, l)); far = math.hypot(h, l); ink = vinyl(NAVY)
    def marks():
        for i in range(4, 28): t = .9 if i % 5 else 1.4; box(-w / 2 + t / 2 + .05, far * i / 28, .012, t * .6, .06, .01, ink, 0)
        for i in range(5, 28, 5): text(str(i), .1, far * i / 28, .03, .55, ink)
        text("SHATTERPROOF", w * .3, far * .5, .03, .5, ink, (0, 0, 90))
    group(marks, (0, 0, .02), (tilt, 0, 0))
with part("stapler"):
    # Red, and somebody's favourite.
    w, h, l = P["stapler"]["size"]; box(0, 0, 0, w, l, .3, vinyl(NAVY), .1); box(0, 0, .3, w * .9, l, h - .3, vinyl("e2412f", .3), .3)

for i in range(len(P["floppies"]["path"])):
    w, h, d = P["floppies"]["size"]; c = ("24384f", "3a7fd0", "e2412f", YELLOW)[i % 4]
    # Its box in the game is thin along z, with its middle at the origin.
    with part("floppies", f"boxes-{i}", Matrix.Identity(4), shade=0):
        box(0, 0, -h / 2, w, d * .9, h, vinyl(c, .5), .04)
        for s in (-1, 1):
            box(0, s * d * .47, -h / 2 + .1, w * .72, .02, h * .48, mat("fff6e0", .8), 0); box(.15, s * d * .47, h / 2 - .95, w * .5, .02, .9, steel(), 0)
            text(("TAXES", "BACKUP", "BACKUP 2", "KEVIN", "GAMES", "NOT GAMES", "WORK", "DO NOT KNOCK")[i % 8], 0, s * (d * .47 + .025), -h / 2 + .9, .3, vinyl(NAVY), (90, 0, 0 if s < 0 else 180))

with part("phone"):
    w, h, d = P["phone"]["size"]; beige = vinyl("ffe9c4"); box(0, 0, 0, w, d, h, beige, .4)
    # The handset lies along x at the back, which is the game's -z.
    for i in range(12): box((i % 4 - 1.5) * 1.1, -d * (.05 + .13 * (i // 4)), h, .8, .7, .2, vinyl("fff8e6"), .07); text("123 456 789 *0# "[i + i // 3] if False else "1234567890*#"[i], (i % 4 - 1.5) * 1.1, -d * (.05 + .13 * (i // 4)), h + .212, .42, vinyl(NAVY))
    box(0, -d * .44, h, w * .6, .5, .05, mat("fff6e0"), 0)
with part("phone", "handset", Matrix.Translation((0, P["phone"]["size"][2] * .28, P["phone"]["size"][1]))):
    w = P["phone"]["size"][0]; c = vinyl(CORAL)
    blob([tube([(-w * .4, 0, .55), (-w * .25, 0, .95), (0, 0, 1.1), (w * .25, 0, .95), (w * .4, 0, .55)], .55, c, [1.2, .85, .8, .85, 1.2])] + [cyl(s * w * .4, 0, 0, 1.05, .75, c, .25) for s in (-1, 1)], c, .12, 5, .4)

for i in range(3):
    w, h, l = P[f"pencil-{i}"]["size"]; r = w / 2
    with part(f"pencil-{i}"):
        lathe(0, -l / 2, r, [(r * .95, 0), (r, .1), (r, l * .1)], mat("ff9dbb", .8), 6, (-90, 30, 0), False); lathe(0, -l * .4, r, [(r * 1.02, 0), (r * 1.02, l * .06)], steel(), 12, (-90, 0, 0))
        lathe(0, -l * .34, r, [(r, 0), (r, l * .68)], vinyl(P[f"pencil-{i}"]["color"]), 6, (-90, 30, 0), False)
        lathe(0, l * .34, r, [(r, 0), (r * .35, l * .12)], mat("ffd9a8", .8), 12, (-90, 0, 0)); lathe(0, l * .46, r, [(r * .35, 0), (.02, l * .04)], vinyl(NAVY), 12, (-90, 0, 0))
with part("books"):
    w, h, d = P["books"]["size"]; x = -w / 2; q = random.Random(4)
    for i, (t, c) in enumerate((("GOLF FOR MANAGERS", "3a7fd0"), ("SYNERGY", "e2412f"), ("LEAN", "4fb286"), ("LEANER", "ffd84a"), ("SPREADSHEETS I'VE LOVED", "e8744f"), ("KEVIN: A HISTORY", NAVY))):
        wide = w / 6; tall = h * (1, .86, .94, .8, 1, .9)[i]
        box(x + wide / 2, 0, 0, wide - .04, d, tall, vinyl(c, .5), .1); text(t, x + wide / 2, -d / 2 - .012, tall / 2, min(.62, tall * 1.45 / len(t)), mat("fff6e0", .5), (90, -90, 0)); x += wide

# ---- The room ------------------------------------------------------------------------
shell(-90, 80, -70, 150, -24, 74, side=1)
with part():
    for x, y, turn, c in ((-34, 34, 0, YELLOW), (44, 70, -60, YELLOW), (-46, 80, 160, CORAL)): chair(x, y, turn, c, -24)
    plant(56, 128, 0, 1.2, -24); plant(-60, 118, 30, 1.1, -24)
    for y in (10, 60, 110): lamp(18, y, 52)
    # The next desks along.
    for x, y in ((-40, 20), (24, 108)): box(x, y, -1.2, 26, 60 if x < 0 else 26, 1.2, mat("dc9a56", .4), .4, step=8)
    box(10, 92, -23.5, 60, 1.6, 34, mat(YELLOW, 1, "cloth"), .1, step=6); box(10, 92, 10.5, 60.4, 2, 1, vinyl(CORAL), .4)
with part("room", "still"):
    for y in (10, 60, 110): cyl(18, y, 61, .3, 14, vinyl(NAVY), 0, n=8)
    clock(-20, 149, 40, 9, r=11)

save("desk")
