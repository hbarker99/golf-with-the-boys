"""Paints the pinball table for gadgets/pin_look.gd: what is printed on it, the light that
everything on it throws on the floor, the backglass, the other machines' screens and the carpet.
Usage: python tools/models/pinball_print.py courses fonts   (needs Pillow)

`fonts` is a folder with Bungee-Regular.ttf and PressStart2P-Regular.ttf, both free from
Google Fonts. Run it again after moving anything on the table: the light and the printed
lamps don't move by themselves. The table is x -20..20 and v -116..46, v running down the slope."""
import json, math, random, sys
from PIL import Image, ImageChops, ImageDraw, ImageFilter, ImageFont
courses, F = sys.argv[1], sys.argv[2] + "/"; out = courses + "/textures"; random.seed(7)
K = 96  # Dots a metre, twice what gets saved, for smooth edges.
W, H = 40 * K, 162 * K
X = lambda x: (x + 20) * K
Y = lambda v: (v + 116) * K
font = lambda n, s: ImageFont.truetype(F + n, int(s))
PINK, CYAN, LIME, VIO, ORG, YEL, CREAM = "#ff4fa0", "#2fd8ff", "#5dff6a", "#9a5cff", "#ff8a2a", "#ffd21f", "#fff0d0"
def mix(a, b, t): return tuple(int(p + (q - p) * t) for p, q in zip(a, b))
def rgb(h): return tuple(int(h[i:i + 2], 16) for i in (1, 3, 5))
art = Image.new("RGB", (W, H)); d = ImageDraw.Draw(art)
stops = [(0, "#0b1440"), (.18, "#2a1160"), (.4, "#161250"), (.62, "#2b0f5a"), (.85, "#0d1746"), (1, "#0a0c30")]
for y in range(H):
    t = y / H
    for (a, ca), (b, cb) in zip(stops, stops[1:]):
        if a <= t <= b: d.line([(0, y), (W, y)], fill=mix(rgb(ca), rgb(cb), (t - a) / (b - a)))
glow = Image.new("RGB", (W, H)); g = ImageDraw.Draw(glow)

def rays(x, v, r, a, b, n=28, r0=0):
    for i in range(n):
        p, q = i * math.tau / n, (i + .5) * math.tau / n
        d.polygon([(X(x), Y(v)), (X(x + r * math.cos(p)), Y(v + r * math.sin(p))), (X(x + r * math.cos(q)), Y(v + r * math.sin(q)))], fill=a if i % 2 else b)
def disc(dr, x, v, r, **k): dr.ellipse([X(x - r), Y(v - r), X(x + r), Y(v + r)], **k)
def ball(x, v, r, base, dark):
    """A golf ball for a planet, dimples and all."""
    disc(d, x, v, r + .35, fill="#0a0628"); disc(d, x, v, r, fill=base)
    step = r / 5.2
    for i in range(-6, 7):
        for j in range(-6, 7):
            a, b = (i + (j % 2) / 2) * step, j * step * .87
            far = math.hypot(a, b) / r
            if far < .93:
                squash = math.sqrt(1 - far * far) * .5 + .5
                disc(d, x + a, v + b, step * .33 * squash, fill=dark)
def star(dr, x, v, r, fill, n=5, inner=.45, turn=-90, **k):
    dr.polygon([(X(x + (r if i % 2 == 0 else r * inner) * math.cos(math.radians(turn + 180 * i / n))), Y(v + (r if i % 2 == 0 else r * inner) * math.sin(math.radians(turn + 180 * i / n)))) for i in range(2 * n)], fill=fill, **k)
def words(dr, text, x, v, size, fill, f="Bungee-Regular.ttf", turn=0, stroke=0, edge="#0a0628"):
    ft = font(f, size * K); b = dr.textbbox((0, 0), text, font=ft, stroke_width=stroke)
    t = Image.new("RGBA", (b[2] - b[0] + 8, b[3] - b[1] + 8)); ImageDraw.Draw(t).text((4 - b[0], 4 - b[1]), text, font=ft, fill=fill, stroke_width=stroke, stroke_fill=edge)
    if turn: t = t.rotate(turn, expand=True, resample=Image.BICUBIC)
    dr._image.paste(t, (int(X(x) - t.width / 2), int(Y(v) - t.height / 2)), t)

# Stars everywhere, then the big shapes.
for _ in range(900):
    x, v, r = random.uniform(-20, 20), random.uniform(-116, 46), random.choice([.04, .05, .07, .12])
    disc(d, x, v, r, fill=random.choice(["#8fa0ff", "#ffffff", "#ff9ad0", "#7fe8ff"]))
for _ in range(60): star(d, random.uniform(-19, 19), random.uniform(-116, 46), random.uniform(.25, .7), random.choice([CREAM, "#7fe8ff", "#ff9ad0"]), 4, .22)
rays(0, 13, 21, "#4a1a86", "#381476"); disc(d, 0, 13, 10.6, fill="#ffb02a"); disc(d, 0, 13, 10, fill="#ff5a8a"); disc(d, 0, 13, 8.2, fill="#ffd21f")
for i in range(7): d.rectangle([X(-9), Y(14.5 + i * 1.05), X(9), Y(14.5 + i * 1.05 + .16 + i * .07)], fill="#ff5a8a")
words(d, "BIG", 0, 7.0, 4.4, "#2a0f5a", turn=0); words(d, "SHOT", 0, 11.2, 4.4, "#2a0f5a")
ball(-1, -17, 7.2, "#e9ecff", "#b9bfe8")
for k, c in enumerate((CYAN, PINK, YEL)):
    d.arc([X(-13 - k), Y(-20.5 - k * .5), X(11 + k), Y(-13.5 + k * .5)], -8, 188, fill=c, width=int(.45 * K))
# A neon city along the middle, seen the way you play.
random.seed(12); x = -20
while x < 20:
    w, h = random.uniform(1.6, 3.4), random.uniform(3, 9.5); c = random.choice(["#141048", "#1b1258", "#101a5a"])
    d.rectangle([X(x), Y(-40 - h), X(x + w), Y(-37)], fill=c, outline=random.choice([PINK, CYAN, VIO]), width=6)
    for i in range(int(w / .6)):
        for j in range(int(h / .8)):
            if random.random() < .55: d.rectangle([X(x + .25 + i * .6), Y(-39.6 - h + .8 * j + .3), X(x + .55 + i * .6), Y(-39.6 - h + .8 * j + .7)], fill=random.choice([YEL, "#ff9ad0", "#7fe8ff", "#5a4a9a"]))
    x += w + .1
rays(-1.8, -60, 9.5, "#5a1a7a", "#42146a", 24); ball(-1.8, -60, 4.2, "#ffd8ec", "#f09ac6")
rays(-1.8, -103, 15, "#125a6a", "#0f4a62", 32)
for r, c in ((9, CYAN), (7.4, "#0b1440"), (6.9, PINK), (5.4, "#0b1440"), (4.9, YEL), (3.6, "#0b1440")): disc(d, -1.8, -103, r, fill=c)
words(d, "HOLE", -1.8, -103.9, 1.7, CREAM); words(d, "IN ONE", -1.8, -102.1, 1.25, CREAM)
# Checks and stripes by the flippers and along both sides.
for i in range(40):
    for j in range(3):
        if (i + j) % 2: d.rectangle([X(-20 + i), Y(43 + j), X(-19 + i), Y(44 + j)], fill="#f4ecff")
for s in (-1, 1):
    for k, c in enumerate((PINK, "#0b0a34", CYAN)): d.rectangle([X(s * (19.9 - k * .35) - .15), 0, X(s * (19.9 - k * .35) + .15), H], fill=c)

# Lamps set into the table: a dark rim, the coloured plastic, and light in it.
def lamp(x, v, r, c, on=True, kind="disc", turn=0):
    if kind == "disc": put = lambda dr, k, f: disc(dr, x, v, r * k, fill=f)
    elif kind == "star": put = lambda dr, k, f: star(dr, x, v, r * k, f)
    else:
        def put(dr, k, f):
            pts = [(0, -1.5), (1, .1), (.42, .1), (.42, 1.4), (-.42, 1.4), (-.42, .1), (-1, .1)]; a = math.radians(turn)
            dr.polygon([(X(x + r * k * (p * math.cos(a) - q * math.sin(a))), Y(v + r * k * (p * math.sin(a) + q * math.cos(a)))) for p, q in pts], fill=f)
    put(d, 1.28, "#d8d4ea"); put(d, 1.16, "#120a30"); put(d, 1, c if on else mix(rgb(c), (10, 8, 40), .6))
    if on: put(g, 1, c); put(g, .55, mix(rgb(c), (255, 255, 255), .35))
def trail(pts, gap, r, cols, every=1):
    n, done = 0, 0
    for (a, b), (c, e) in zip(pts, pts[1:]):
        long = math.hypot(c - a, e - b)
        while done < long:
            lamp(a + (c - a) * done / long, b + (e - b) * done / long, r, cols[n % len(cols)], n % every == 0); n += 1; done += gap
        done -= long
trail([(-3, 30), (-9, 16), (-13, 2)], 2.2, .42, [LIME]); trail([(3, 30), (10.5, 17), (13.7, 3)], 2.2, .42, [ORG])
trail([(-12.8, -14), (-12.8, -24), (-8, -36), (2, -44), (10, -54), (15, -66), (15.5, -76)], 2.3, .42, [YEL, YEL, CREAM])
trail([(13, -84), (4, -88), (-1.8, -90), (-1.8, -97)], 1.9, .42, [CYAN]); trail([(-1.8, -68), (-1.8, -73)], 1.5, .42, [YEL])
lamp(-10.2, .6, 1.0, LIME, kind="arrow", turn=40); lamp(13.7, 3.4, 1.0, ORG, kind="arrow"); lamp(-18.6, -36.5, .9, PINK, kind="arrow"); lamp(-1.8, -86, 1.1, YEL, kind="arrow"); lamp(-12.7, -19, 1.1, YEL, kind="arrow"); lamp(16, -69.5, 1.1, YEL, kind="arrow")
for i, (t, c) in enumerate((("BOGEY", CREAM), ("PAR", CYAN), ("BIRDIE", LIME), ("EAGLE", ORG), ("ALBATROSS", PINK))):
    v = 38.6 - i * 2.5; lamp(0, v, .78, c, i < 3); words(d, t, 0, v - 1.22, .55, c)
for i, c in enumerate((PINK, ORG, YEL, LIME, CYAN)): lamp(-5.8 + i * 2, -70.6, .7, c, True); words(d, "LUCKY"[i], -5.8 + i * 2, -70.6, .9, "#1a0a3a")
for x, v, c in ((-6, 21, PINK), (6, 21, CYAN), (-16, -10, VIO), (17, -14, VIO), (18, -52, PINK), (-15, -66, CYAN), (17, -92, ORG), (-16, -100, LIME), (13, -110, YEL)): lamp(x, v, 1.0, c, kind="star")
for t, x, v, s, c, r in (("JACKPOT", 15.5, -57, 1.2, YEL, 90), ("DOUBLE PAR", -18.3, -14, 1.1, PINK, 90), ("FORE!", -14.6, -58, 1.7, CYAN, 18), ("MULLIGAN", 15.8, 20.6, .9, LIME, 64), ("EXTRA BALL", -16, 20.8, .8, YEL, -64), ("MIND THE GAP", 0, 42.1, .8, CREAM, 0)): words(d, t, x, v, s, c, turn=r, stroke=4)
# How much each spot shines goes in the alpha. Never quite 0, or the colour under it could get lost.
shine = ImageChops.lighter(ImageChops.lighter(*glow.split()[:2]), glow.split()[2]).point(lambda v: 20 + v * 235 // 255)
art.putalpha(shine); art.reduce(2).save(out + "/pin-field.png")

# The light on the floor, 8 dots a metre. The alpha is how much of the room's light gets there.
k = 8; lw, lh = 40 * k, 162 * k; pieces = {p["id"]: p for p in json.load(open(courses + "/neon_2-pinball.json"))["pieces"]}; tilt = math.radians(5)
def spread(shapes, blurs):
    """Adds up the same shapes, blurred by each (metres, strength)."""
    im = Image.new("RGB", (lw, lh)); q = ImageDraw.Draw(im); shapes(q); total = Image.new("RGB", (lw, lh))
    for r, s in blurs: total = ImageChops.add(total, im.filter(ImageFilter.GaussianBlur(r * k)).point(lambda v: min(255, int(v * s))))
    return total
at = lambda x, v: ((x + 20) * k, (v + 116) * k)
def on_table(p): y, z = p["at"][1], p["at"][2]; return p["at"][0], z * math.cos(tilt) - y * math.sin(tilt)
def pools(q):
    for p in pieces.values():
        c = "#" + p.get("color", "ffffff")
        if p["type"] == "bumper": (x, v), r = on_table(p), p["radius"] * 1.15; a, b = at(x, v); q.ellipse([a - r * k, b - r * k, a + r * k, b + r * k], fill=c)
        elif p.get("file") == "pin_saucer.gd": x, v = on_table(p); a, b = at(x, v); q.ellipse([a - 1.7 * k, b - 1.7 * k, a + 1.7 * k, b + 1.7 * k], fill=c)
def lines(q):
    for p in pieces.values():
        if p.get("file") == "pin_rail.gd" and not p.get("clear") and p["id"] != "ramp-skirt" and p["id"] != "tee-back": q.line([at(a[0], a[1]) for a in p["points"]], fill="#" + p["color"], width=5)
    for n, c in (("snake", LIME), ("corkscrew", ORG), ("ramp", PINK)): q.line([at(a[0], a[2]) for a in pieces[n]["road"]], fill=c, width=7)
    q.line([(1, 0), (1, lh)], fill=PINK, width=4); q.line([(lw - 2, 0), (lw - 2, lh)], fill=CYAN, width=4)
light = ImageChops.add(spread(pools, [(1.2, .8), (3.2, 1.1)]), spread(lines, [(.5, .7), (1.8, 1.5)]))
dark = Image.new("L", (lw, lh), 255); q = ImageDraw.Draw(dark)
for p in pieces.values():
    if p["type"] in ("bumper", "cylinder"): (x, v), r = on_table(p), p["radius"] * 1.05; a, b = at(x, v); q.ellipse([a - r * k, b - r * k, a + r * k, b + r * k], fill=20)
    elif p.get("file") == "pin_rail.gd" and not p.get("clear") and p["id"] != "ramp-skirt": q.line([at(a[0], a[1]) for a in p["points"]], fill=40, width=8)
    elif p.get("file") == "pier_lane.gd" and p["id"] != "tee-ledge": q.line([at(a[0], a[2]) for a in p["road"]], fill=120, width=16)
light.putalpha(dark.filter(ImageFilter.GaussianBlur(.5 * k)).point(lambda v: max(v, 1))); light.save(out + "/pin-light.png")

# The backglass: 46 x 27.
w, h = 1840, 1080; b = Image.new("RGB", (w, h)); D = ImageDraw.Draw(b)
for y in range(h): D.line([(0, y), (w, y)], fill=mix(rgb("#1a0640"), rgb("#c0206a"), (y / h) ** 1.6))
for i in range(36):
    a, c = i * math.tau / 36, (i + .5) * math.tau / 36
    D.polygon([(w / 2, 620), (w / 2 + 1500 * math.cos(a), 620 + 1500 * math.sin(a)), (w / 2 + 1500 * math.cos(c), 620 + 1500 * math.sin(c))], fill="#3a0f78" if i % 2 else "#5a1590")
D.ellipse([w / 2 - 400, 230, w / 2 + 400, 1030], fill="#ffb02a"); D.ellipse([w / 2 - 370, 260, w / 2 + 370, 1000], fill="#ffd84a")
for i in range(8): D.rectangle([w / 2 - 400, 660 + i * 45, w / 2 + 400, 668 + i * 45 + i * 3], fill="#e0407a")
random.seed(3); x = 0
while x < w:
    bw, bh = random.randint(60, 150), random.randint(90, 330) + int(abs(x - w / 2) * .22)
    D.rectangle([x, h - 150 - bh, x + bw, h], fill="#12083a", outline="#ff4fa0" if random.random() < .5 else "#2fd8ff", width=4)
    for i in range(bw // 26):
        for j in range(bh // 34):
            if random.random() < .6: D.rectangle([x + 10 + i * 26, h - 140 - bh + j * 34, x + 22 + i * 26, h - 122 - bh + j * 34], fill=random.choice(["#ffd21f", "#ff9ad0", "#7fe8ff"]))
    x += bw + 6
# A golf ball on its way out of the city.
bx, by, r = w / 2 + 20, 560, 150
for k in range(26): D.ellipse([bx - r * .8 * (1 - k / 30) - k * 13, by + k * 15 - r * (1 - k / 30) * .8, bx + r * .8 * (1 - k / 30) - k * 13, by + k * 15 + r * (1 - k / 30) * .8], fill=mix(rgb("#ff4fa0"), rgb("#ffd21f"), 1 - k / 26))
D.ellipse([bx - r - 8, by - r - 8, bx + r + 8, by + r + 8], fill="#14062a"); D.ellipse([bx - r, by - r, bx + r, by + r], fill="#ffffff")
for i in range(-6, 7):
    for j in range(-6, 7):
        p, q = (i + (j % 2) / 2) * 32, j * 28
        if math.hypot(p, q) < r * .9: D.ellipse([bx + p - 9, by + q - 9, bx + p + 9, by + q + 9], fill="#c4c8e6")
def title(t, y, s, fill, edge, f="Bungee-Regular.ttf", sw=16):
    ft = font(f, s); q = D.textbbox((0, 0), t, font=ft); D.text((w / 2 - (q[2] + q[0]) / 2, y), t, font=ft, fill=fill, stroke_width=sw, stroke_fill=edge)
title("BIG SHOT", 70, 270, "#ff3b8a", "#14062a", sw=26); title("BIG SHOT", 58, 270, "#7ff0ff", "#ffffff", sw=5)
D.rectangle([420, 890, w - 420, 1040], fill="#1a0a06", outline="#ffd21f", width=8); title("BALL 1  0004200", 933, 62, "#ff9a2a", "#1a0a06", "PressStart2P-Regular.ttf", 0)
b.save(out + "/pin-backglass.png")

# Screens for the other machines, side by side.
screens = Image.new("RGB", (1920, 380))
def grid(sw, sh, c, back):
    im = Image.new("RGB", (sw, sh), back); q = ImageDraw.Draw(im)
    for i in range(12): q.line([(sw / 2, sh * .5), (sw * (i / 11 * 3 - 1), sh)], fill=c, width=3)
    for i in range(9): q.line([(0, sh * (.5 + .5 * (i / 8) ** 2)), (sw, sh * (.5 + .5 * (i / 8) ** 2))], fill=c, width=3)
    return im, q
def shout(q, t, x, y, s, c): f = font("PressStart2P-Regular.ttf", s); b = q.textbbox((0, 0), t, font=f); q.text((x - b[2] / 2, y), t, font=f, fill=c)
im, q = grid(480, 380, PINK, "#120428"); q.ellipse([160, 40, 320, 200], fill="#ffb02a"); shout(q, "PUTT RACER", 240, 215, 38, "#7ff0ff"); shout(q, "INSERT COIN", 240, 330, 24, YEL); screens.paste(im, (0, 0))
im = Image.new("RGB", (480, 380), "#02040e"); q = ImageDraw.Draw(im)
inv = ["00100100", "01111110", "11011011", "11111111", "10100101"]
for r_ in range(4):
    for c_ in range(6):
        for y, row in enumerate(inv):
            for x, on in enumerate(row):
                if on == "1": q.rectangle([40 + c_ * 70 + x * 6, 60 + r_ * 50 + y * 6, 45 + c_ * 70 + x * 6, 65 + r_ * 50 + y * 6], fill=[LIME, CYAN, PINK, YEL][r_])
q.ellipse([228, 330, 252, 354], fill="#ffffff"); shout(q, "BUNKER INVADERS", 240, 18, 26, "#ffffff"); screens.paste(im, (480, 0))
im = Image.new("RGB", (480, 380), "#0a0a2a"); q = ImageDraw.Draw(im)
for x in range(12):
    for y in range(8):
        q.rectangle([x * 40, y * 40 + 60, x * 40 + 37, y * 40 + 97], fill=[None, "#1e2a8a", None, "#1e2a8a"][(x * 7 + y * 5) % 4] or "#0a0a2a")
        if (x * 3 + y) % 4: q.ellipse([x * 40 + 15, y * 40 + 75, x * 40 + 23, y * 40 + 83], fill="#ffe9a0")
q.pieslice([190, 170, 290, 270], 30, 330, fill="#ffffff"); q.line([(240, 170), (240, 120)], fill="#ffffff", width=5); q.polygon([(240, 120), (278, 133), (240, 146)], fill="#ff3b4a"); shout(q, "HOLE MUNCHER", 240, 16, 32, PINK); screens.paste(im, (960, 0))
im = Image.new("RGB", (480, 380), "#2a0410"); q = ImageDraw.Draw(im)
for i, c in enumerate((CYAN, PINK)):
    x = 130 + i * 220; q.ellipse([x - 26, 110, x + 26, 162], fill="#ffc9a0"); q.rectangle([x - 30, 165, x + 30, 260], fill=c); q.rectangle([x - 28, 260, x - 6, 330], fill="#22224a"); q.rectangle([x + 6, 260, x + 28, 330], fill="#22224a"); q.line([(x + (30 if i == 0 else -30), 185), (x + (95 if i == 0 else -95), 150)], fill="#e8e8ff", width=9)
q.rectangle([30, 70, 220, 92], fill=YEL); q.rectangle([260, 70, 350, 92], fill=YEL); shout(q, "CADDY FIGHTER", 240, 16, 30, "#ffffff"); screens.paste(im, (1440, 0)); screens.save(out + "/pin-screens.png")

# Arcade carpet.
n = 1024; c = Image.new("RGB", (n, n), "#0c0a2e"); q = ImageDraw.Draw(c); random.seed(5)
for _ in range(95):
    x, y, s, col, t = random.randint(0, n), random.randint(0, n), random.randint(18, 60), random.choice([PINK, CYAN, LIME, ORG, YEL, VIO]), random.random()
    if t < .35: q.line([(x + i * s * .4, y + (s * .5 if i % 2 else 0)) for i in range(6)], fill=col, width=9)
    elif t < .6: q.ellipse([x - s, y - s, x + s, y + s], outline=col, width=9)
    elif t < .8: q.polygon([(x, y - s), (x + s, y + s * .7), (x - s, y + s * .7)], outline=col, width=9)
    else: q.ellipse([x - s * .4, y - s * .4, x + s * .4, y + s * .4], fill=col)
c.save(out + "/pin-carpet.png")
