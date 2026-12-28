"""Neon hole 5, the rooftops. Shots: cat, dish."""
from cyber import *
FAR = (50, 260, "5a1c8c", .85)
W = [windows(f"r{i}", c, chance=k, seed=i + 13, power=2.8, near=FAR) for i, (c, k) in enumerate((("30267a", .42), ("4c2478", .34), ("243a8e", .46), ("5a2264", .36)))]
CUBE = lambda h: paving(f"wall{h}", h, h, "120c30", (1.4, .5), .2, .5, plane="xz")
def felt(name, a, b, wet=.7): return paving(name, a, b, "120e2a", (2.4, 2.4), wet, 0, bump=.3, gap=.025)
def block(x, z, w, d, top, name, a, b, low=-48, m=0):
    tower(x, z, w, d, low, top - .55, W[m], (1.6, 2.1), stuff=False); box(x, top - .3, z, w + .1, .6, d + .1, felt(name, a, b))
block(-1.5, 50, 23, 20, 0, "felt-lift", "4a3a90", "40327e", m=0); block(9, 18, 26, 22, 1, "felt-vent", "2a5494", "244a84", m=2); block(14.5, -14.5, 23, 23, 2.2, "felt-cat", "7a3a86", "6c3278", m=3)
G1, G2 = "2f7a5c", "296c52"
for x, z, w, d in ((37.35, -10.5, 6.7, 39), (61.65, -10.5, 4.7, 39), (50, 1.15, 18.6, 15.7), (50, -27.65, 18.6, 4.7)): block(x, z, w, d, 2.2, "felt-dish", G1, G2, m=1)
def parapet(x, z, w, d, base, h):
    box(x, base + .24, z, max(w, .45), .5, max(d, .45), plain("2a2450", .4, 0, .5), .06); a = (w / 2 if w > d else 0, d / 2 if d > w else 0); line([(x - a[0], base + .56, z - a[1]), (x + a[0], base + .56, z + a[1])], .1, neon(h, 7))
for x, z, w, d, b, h in ((-1.5, 59.8, 23, .4, 0, PINK), (-12.8, 50, .4, 20, 0, PINK), (9.8, 54.5, .4, 11, 0, PINK), (-9.5, 40.2, 7, .4, 0, PINK), (-3.8, 22.5, .4, 13, 1, CYAN), (1, 7.2, 10, .4, 1, CYAN), (17, 28.8, 10, .4, 1, CYAN), (21.8, 24.5, .4, 9, 1, CYAN), (14.5, -25.8, 23, .4, 2.2, YEL), (3.2, -22.5, .4, 7, 2.2, YEL), (25.8, -22, .4, 8, 2.2, YEL), (6, -3.2, 6, .4, 2.2, YEL), (63.8, -10.5, .4, 39, 2.2, LIME), (54, -29.8, 20, .4, 2.2, LIME), (54, 8.8, 20, .4, 2.2, LIME)): parapet(x, z, w, d, b, h)
# The rest of town: the real towers near, and more behind them so that it never ends.
import json
for p in json.load(open(os.path.expanduser(os.environ.get("GAME", "~/g")) + "/courses/neon_5-rooftops.json"))["pieces"]:
    if p["id"].startswith("tower-") and not p["id"].endswith("-top"): n = int(p["id"].split("-")[1]); (x, y, z), (w, h, d) = p["at"], p["size"]; tower(x, z, w, d, -60, y + h / 2, W[n % 4], (1.6, 2.1), trim=ALL[n % 6], seed=n)
r = random.Random(5)
for i in range(150):
    a = r.random() * math.tau; q = r.uniform(130, 330); x, z = 25 + q * math.cos(a), q * math.sin(a); w = r.uniform(14, 26); top = r.uniform(-15, 34) * (1 + (q > 200) * .5) + (40 if r.random() < .08 else 0); tower(x, z, w, w * r.uniform(.8, 1.2), -70, top, W[i % 4], (1.7, 2.2), trim=ALL[i % 6] if r.random() < .5 else None, seed=i + 60)
box(25, -62, 0, 900, 1, 900, plain("120822", .8)); [line([(x, -60, -420), (x, -60, 420)], .9, neon(c, 3)) for x, c in ((-30, ORG), (28, PINK), (78, ORG), (130, PINK))]; [line([(-420, -60, z), (420, -60, z)], .9, neon(c, 3)) for z, c in ((-36, ORG), (33, PINK), (90, ORG), (-110, PINK))]
moon(-60, 95, -330, 26) if SHOT == "cat" else moon(10, 104, -330, 22) if SHOT != "game" else ball(-40, 104, -330, 24, neon("ffe9c8", 3), n=64)
for i in range(130): a = r.uniform(-math.pi, 0); e = r.uniform(.12, .8); STAR = 480 if SHOT == "game" else 1500; a *= 2 if SHOT == "game" else 1; ball(STAR * math.cos(a) * math.cos(e), STAR * math.sin(e), STAR * math.sin(a) * math.cos(e), STAR / 1500 * r.uniform(1.0, 2.6), neon(r.choice(("ffffff", "ffd8f0", "c8e0ff")), 3), None, 6)

FUR, GOLD, REDDISH = plain("fff6ec", .16, 0, 1.0, .08), plain("ffc02a", .28, .45, .8), plain("e8203a", .2, 0, 1.0)
def cat_head():
    fur, pink, ink = FUR, plain("ff7ab0", .3, 0, .6), plain("1a0c20", .2, 0, 1)
    ball(0, 0, 0, (3.35, 2.85, 3.0), fur, n=64)
    for s in (-1, 1):
        prism([(-.55, 0), (.55, 0), (.16, 2.3), (-.16, 2.3)], .1, fur) if False else None
        with at(s * 1.95, 1.85, .1, 0, 0, s * 16): lathe([(1.25, -.4), (1.05, .5), (.5, 1.65), (.12, 2.05), (0, 2.1)], fur, n=36); ball(0, .62, .62, (.62, .95, .42), pink)
        pts = [(s * 1.3 + .62 * math.cos(a), .32 + .52 * math.sin(a), 2.93 - .12 * abs(math.cos(a)) - (.1 if s * math.cos(a) > 0 else 0)) for a in [math.pi * k / 16 for k in range(17)]]; line(pts, .13, ink); ball(s * 2.15, -.55, 2.35, (.55, .34, .2), pink)
        for k in range(3): line([(s * 1.55, -.62 + k * .3, 2.75), (s * 2.7, -.75 + k * .42, 2.5), (s * 3.9, -.95 + k * .62, 2.2)], .045, ink, smooth=True)
        line([(0, -.42, 3.08), (s * .28, -.82, 3.02), (s * .68, -.72, 2.96), (s * .8, -.52, 2.92)], .085, ink, smooth=True)
    ball(0, -.22, 3.05, (.3, .2, .16), pink)
def cat_paw():
    """The paw that waves."""
    fur, pink, red = FUR, plain("ff7ab0", .3, 0, .6), REDDISH
    line([(-2.9, 5.6, .8), (-4.6, 5.9, 1.8), (-5.4, 7.2, 2.6)], 1.08, fur, smooth=True); ball(-5.5, 8.0, 2.75, (1.45, 1.6, 1.25), fur)
    [ball(-5.5 + k * .72, 9.25 - abs(k) * .22, 3.0, (.5, .55, .6), fur) for k in (-1, 0, 1)]; ball(-5.5, 7.75, 3.85, (.62, .5, .25), pink); [ball(-5.5 + k * .62, 8.62 - abs(k) * .16, 3.72, (.24, .27, .2), pink) for k in (-1, 0, 1)]; line([(-5.35 + 1.24 * math.cos(a), 6.9 + .25 * math.sin(a), 2.5 + 1.2 * math.sin(a)) for a in [i * math.tau / 30 for i in range(30)]], .2, red, True)
    for k in range(3): r_ = 6.4 + k * 0; line([(-7.4 - k * .55, 8.6 + 1.1 * math.sin(a) * (1 + k * .25), 2.6) if False else (-5.5 - (2.3 + k * .6) * math.cos(a), 8.2 + (2.3 + k * .6) * math.sin(a), 2.8) for a in [-.45 + i * .9 / 12 for i in range(13)]], .07, neon(CYAN, 6 - k * 1.6))
def cat(x, z, turn=0):
    """Lucky. Eight metres of plaster and confidence. Its paw comes down every three seconds."""
    fur, gold, red = plain("fff6ec", .16, 0, 1.0, .08), plain("ffc02a", .28, .45, .8), plain("e8203a", .2, 0, 1.0); pink = plain("ff7ab0", .3, 0, .6); ink = plain("1a0c20", .2, 0, 1)
    with at(x, 2.2, z, turn):
        lathe([(5.0, 0), (5.1, .12), (5.1, .5), (4.9, .66)], red); ring(0, .42, 0, 5.14, .07, neon(YEL, 7))
        with at(0, .6, 0):
            lathe([(3.6, 0), (4.15, .7), (4.3, 2.2), (4.05, 3.9), (3.3, 5.6), (2.55, 6.7), (2.3, 7.2)], fur, n=64); ball(0, 2.9, 1.15, (3.1, 2.9, 3.3), fur, n=64)
            for s in (-1, 1):
                ball(s * 2.3, .75, 3.5, (1.35, .95, 1.75), fur); [ball(s * 2.3 + k * .55, .75, 5.1, (.3, .5, .2), fur) for k in (-1, 0, 1)]; [line([(s * 2.3 + k * .28, .5, 5.18), (s * 2.3 + k * .28, 1.05, 5.12)], .045, ink) for k in (-1, 1)]
            lathe([(2.45, -.35), (2.72, -.2), (2.76, .1), (2.5, .32)], red, 0, 6.95, .05, 56); [ball(2.74 * math.sin(a), 6.93, .05 + 2.74 * math.cos(a), .14, gold) for a in [i * math.tau / 26 for i in range(26)] if math.cos(a) > -.4]; ball(0, 6.35, 2.75, .72, gold); line([(-.42, 6.2, 3.36), (.42, 6.2, 3.36)], .05, ink); ball(0, 6.03, 3.36, .11, ink)
            # The bib, for style
            ball(0, 5.4, 2.05, (1.9, 1.5, 1.1), plain("ff5fa0", .4, 0, .5)); [ball(1.85 * math.cos(a), 5.3 + 1.42 * math.sin(a), 2.3, .2, plain("ffffff", .5)) for a in [math.pi + i * math.pi / 14 for i in range(15)]]
            # A coin, worth ten million, or not
            with at(1.9, 3.1, 4.35, 10, -10, -12): ball(0, 0, 0, (1.35, 1.95, .24), gold, n=56); line([(1.12 * math.cos(a), 1.68 * math.sin(a), .19) for a in [i * math.tau / 50 for i in range(50)]], .06, gold, True); text("LUCK", 0, .28, .22, .62, plain("8a1420", .3), deep=.04); text("(NO REFUNDS)", 0, -.42, .23, .2, plain("8a1420", .3), deep=.03)
            line([(3.1, 5.4, .8), (3.7, 4.2, 2.2), (3.1, 3.2, 4.2)], 1.0, fur, smooth=True); ball(2.95, 3.1, 4.45, (.95, .9, .85), fur)
            if SHOT != "game":     # there they are models of their own
                with at(0, 9.6, 0, 0, 3): cat_head()
                cat_paw()
    ring(x - 7, 2.24, z + 5, 1.95, .09, neon(PINK, 9)); ring(x - 7, 2.24, z + 5, 1.35, .06, neon(PINK, 7)); lamp(x - 7, 3, z + 5, 60, PINK)
    for q, w, c in (((x - 9, 3.4, z + 11), 3600, "ffd0e4"), ((x + 9, 3, z + 10), 2200, "ffe0b8")): panel(*q, (x, 9, z), 3, 3, w, c); SHOT == "game" or box(q[0], 2.5, q[2], .9, .6, .7, BLACK, .08)
def blimp(x, y, z, turn, size=1.0):
    with at(x, y, z, turn, size=size):
        skin = plain("7a3ad0", .3, .1, .8); lathe([(.05, -9), (1.2, -8.4), (2.6, -6.6), (3.5, -3.8), (3.9, 0), (3.7, 3.4), (2.9, 6.6), (1.5, 8.6), (.05, 9.2)], skin, 0, 0, 0, 40, Matrix.Rotation(math.radians(90), 4, "Y"))
        [line([(k, 3.9 * f_ * math.cos(a), 3.9 * f_ * math.sin(a)) for a in [i * math.tau / 48 for i in range(48)]], .09, neon(c, 6), True) for k, f_, c in ((-5.2, .845, PINK), (5.2, .86, PINK))]
        for s in (0, 180):
            with at(0, .3, 0, s): text("YOU ARE HERE", 0, 0, 3.98, 1.35, neon(YEL, 6), deep=.03)
        for s in (0, 1, 2, 3):
            a = s * math.pi / 2; box(-7.6, 2.4 * math.cos(a), 2.4 * math.sin(a), 2.6, 3.0 if s % 2 == 0 else .15, .15 if s % 2 == 0 else 3.0, plain(PINK, .4), .06)
        box(.4, -4.35, 0, 4.4, 1.2, 1.5, plain("2a2450", .3, 0, .8), .3); box(.4, -4.25, 0, 3.9, .5, 1.56, neon("ffe6b0", 2.5), .1); lamp(0, -6, 0, 250, "ffe6b0", 1); [ball(k, -3.95 if k == 0 else -3.4, 0, .16, neon(RED, 12)) for k in (0,)]
def cradle(x, y, z, turn=0):
    with at(x, y, z, turn):
        box(0, -.12, 0, 7.7, .25, 5.6, plain("c8a010", .4, .3), .04); [box(-3.6 + i * .6, .02, 0, .5, .05, 5.5, plain("e8d8b0", .6), .02) for i in range(13)]
        for s in (-1, 1): [line([(-3.8, k, s * 2.75), (3.8, k, s * 2.75)], .07, plain(YEL, .3, .3)) for k in (.5, 1.0)]; [line([(k, 0, s * 2.75), (k, 1.05, s * 2.75)], .07, plain(YEL, .3, .3)) for k in (-3.8, -1.9, 0, 1.9, 3.8)]; line([(-3.8, -.1, s * 2.82), (3.8, -.1, s * 2.82)], .06, neon(YEL, 7)); [line([(k, 0, s * 2.7), (k, 34, s * 2.7)], .05, STEEL) for k in (-3.7, 3.7)]
        person(-2.0, .05, -1.2, "2f7cff", 40, hat=YEL, high=1.35); cyl(-.4, .38, -1.6, .34, .6, plain(CYAN, .3), .42); [ball(-.4 + .2 * math.cos(k), .72 + .08 * (k % 3), -1.6 + .2 * math.sin(k), .17, plain("ffffff", .2, 0, 1)) for k in range(8)]; line([(-1.35, .2, -.7), (-1.6, 2.9, -.5)], .05, plain("b07a40", .5)); box(-1.62, 2.95, -.5, 1.1, .16, .2, plain("2a2a3a", .5), .05)
def aircon(x, y, z, w, h, d):
    box(x, y + h / 2, z, w, h, d, plain("8a88b8", .45, .3), .1); [box(x, y + .3 + k * .22, z + d / 2 + .02, w * .86, .07, .06, plain("3a3860", .5)) for k in range(int(h / .26))]; cyl(x, y + h + .06, z, min(w, d) * .36, .14, plain("22203a", .4, .5), bevel=.04); [box(x, y + h + .15, z, min(w, d) * .62, .04, .14, STEEL, turn=k * 60) for k in range(3)]; SHOT == "game" or line([(x - w / 2, y + h * .5, z), (x - w / 2 - .8, y + h * .5, z), (x - w / 2 - .8, y, z)], .12, STEEL)
def awning(x, y, z, h):
    for i in range(11): q = x - 4 + i * 8 / 11; m = plain(h if i % 2 else "fff4f0", .55); sheet([(q, y + .8, z - 3.7), (q, y - .3, z + 3.7), (q + 8 / 11, y - .3, z + 3.7), (q + 8 / 11, y + .8, z - 3.7)], m)
    line([(x - 4, y - .35, z + 3.75), (x + 4, y - .35, z + 3.75)], .08, neon(h, 6))
for x, y, z, h in () if SHOT == "game" else ((-1.5, -7, 34.5, PINK), (11, -7, 34.5, LIME), (8, -6, 2, ORG), (22, -6, 2, CYAN), (30, -9, -2.5, ORG), (30, -9, -18, LIME)): awning(x, y, z, h)
# The sign that fell over and became a bridge
prism([(5.5, 0), (-5.5, 1.0), (-5.5, .55), (5.5, -.45)], 5, plain("3a1408", .4, 0, .6), .06, 4.6, .02, 34.6); line([(2.05, -.05, 40), (7.15, -.05, 40), (7.15, .93, 29.2), (2.05, .93, 29.2)], .1, neon(ORG, 8), True)
for i, q in enumerate("NOODLES"): z = 39.0 - i * 1.5; text(q, 4.6, .035 + (40 - z) * .0935, z, 1.9, neon(ORG, 5 if q != "D" else .25), deep=.01, turn=0, tip=-84.7)
aircon(9.25, 1, 20, 4.5, 2, 3); aircon(18.5, 1, 22.5, 4, 1.6, 3)
def tank(x, z): [line([(x + k * 1.2, 1, z + j * 1.2), (x + k * 1.2, 2.2, z + j * 1.2)], .1, STEEL) for k in (-1, 1) for j in (-1, 1)]; cyl(x, 3.5, z, 2, 2.7, plain("8a5a3a", .7), 1.9); [ring(x, 2.5 + k * .9, z, 2.0, .05, STEEL) for k in range(3)]; lathe([(2.2, 0), (0, 1.3)], plain("5a3a8a", .5), x, 4.85, z)
tank(.5, 13)
prism([(5, 0), (-5, 1.2), (-5, 1.0), (5, -.2)], 4.6, plain("8a5a3a", .6), .03, 15, 1.03, 2); [line([(15 + s * 2.36, .95, 7), (15 + s * 2.36, 2.15, -3)], .08, neon(CYAN, 7)) for s in (-1, 1)]
neon_sign("24HR DENTIST", 12, -3, -27.4, 2, CYAN, 180, BUNGEE, 7); neon_sign("LUCK (NO REFUNDS)", 14.5, -2.2, -2.5, 1.5, YEL, 0, BUNGEE, 7, PINK, wide=20)
def dish(x, z):
    """Nine metres of satellite dish with the hole at the bottom of it."""
    with at(x, .6, z):
        n = 72; prof = [(1.7, 0)] + [(1.7 + (9.3 - 1.7) * t, 5.0 * t ** 1.9 * .62 + .02) for t in [i / 12 for i in range(1, 13)]]; lathe(prof + [(9.42, 3.2), (9.3, 2.9)] + [(r_, h_ - .3) for r_, h_ in prof[-3:0:-1]], plain("e8ecff", .28, .35, .6), n=n); up = lambda r_: 5.0 * max(0, (r_ - 1.7) / 7.6) ** 1.9 * .62 + .05
        ring(0, 3.2, 0, 9.42, .12, neon(LIME, 8), n=96); [ring(0, up(r_) + .02, 0, r_, .055, neon(LIME, 5), n=80) for r_ in (3.4, 5.4, 7.4)]; [line([(r_ * math.cos(a), up(r_), r_ * math.sin(a)) for r_ in (1.8, 3, 4.5, 6, 7.5, 9.2)], .035, plain("8a90b8", .4, .5)) for a in [i * math.tau / 24 for i in range(24)]]
        cyl(0, .02, 0, 1.75, .06, plain("2fa04c", .95)); flag(0, .04, 0, 3.6)
        for a in (.5, 2.6, 4.71): line([(9.1 * math.cos(a), 3.1, 9.1 * math.sin(a)), (0, 10.8, 0)], .13, STEEL)
        lathe([(.2, -.8), (.75, -.5), (.85, .1), (.4, .6), (0, .7)], plain("ffffff", .3, 0, .8), 0, 10.9, 0); ball(0, 9.95, 0, .3, neon(RED, 14)); lamp(0, 9.4, 0, 260, "ffb0c0", .4); [ring(0, 9.2 - k * 1.5, 0, .5 + k * .5, .04, neon(CYAN, 6 - k)) for k in range(4)]
        lamp(0, 4.6, 2, 160, "d8ffe8", 1)
if SHOT != "game": box(50, .3, -16, 18.8, .3, 18.8, felt("felt-dish", G1, G2))
if SHOT != "game": dish(50, -16); prism([(2.85, 0), (-2.85, 1.0), (-2.85, .7), (2.85, -.05)], 4.4, plain("6a62b8", .4, .3), .03, 50, 2.22, -2.9); [line([(50 + s * 2.2, 2.35, -.1), (50 + s * 2.2, 3.35, -5.8)], .08, neon(VIO, 8)) for s in (-1, 1)]
for z in (24, 0, -20): panel(12, 34, z, (12, 0, z), 26, 22, 5200, ("ff9ad8", "9aa8ff", "c08aff")[int(z) % 3])
panel(50, 34, -8, (50, 0, -10), 26, 26, 4200, "a0c8ff")
# ---- The cyberpunk of it all
TOWERS = [p for p in json.load(open(os.path.expanduser(os.environ.get("GAME", "~/g")) + "/courses/neon_5-rooftops.json"))["pieces"] if p["id"].startswith("tower-") and not p["id"].endswith("-top")]
EYE = Vector((13, 0, 5)) if SHOT == "cat" else Vector((25, 0, 2)) if SHOT == "game" else Vector((55, 0, 7))
for k, p in enumerate(TOWERS):
    (x, y, z), (w, h, d) = p["at"], p["size"]; top = y + h / 2; spire(x, z, w * .7, top, ALL[k % 6], k)
    if z > 0 and SHOT != "game": continue
    # Whichever side faces you gets the advert.
    dx, dz = EYE.x - x, EYE.z - z; t, ox, oz = ((0, 0, d / 2) if dz > 0 else (180, 0, -d / 2)) if abs(dz) > abs(dx) else ((90, w / 2, 0) if dx > 0 else (-90, -w / 2, 0)); name = ("soup", "kevin", "eyes", "mum", "nan", "oxygen", "sleep", "insure", "buy")[k % 9]; ww = w * (.9 if name in WIDE_ADS else .5); advert(name, x + ox * 1.03, top - ww * (.36 if name in WIDE_ADS else 1.1) - 1.5, z + oz * 1.03, ww, t, ALL[(k + 2) % 6], 1.8, light=False)
for i, (a, b) in enumerate((((-120, 12, -75), (160, 16, -80)), ((160, 24, -100), (-120, 28, -92)), ((-130, 4, -62), (170, 2, -66)), ((-40, 34, -160), (190, 30, -120)))): lane(a, b, 40, i, 1.1)
for x, y, z, w, h, c in ((10, -8, -95, 260, 60, "d030b0"), (60, 0, -140, 340, 90, "2080e0"), (-60, 6, -190, 340, 100, "c02a90")): haze(x, y, z, w, h, c, .42)
rain(((-10, 72), (2, 30), (-46, -5)), 4200, thick=.009)
if SHOT == "cat":
    cat(17, -20.5); cradle(30, 3.2, -10); blimp(44, 22.5, -36, -30, 1.15); golfball(14.6, 2.2, -5.2, WHITE, .36); golfball(12.4, 2.2, -10.6, "8fe8ff", .36)
    aircon(23.6, 2.2, -8.4, 2.4, 1.4, 1.8)
    holo_golfer(-10, -14, -72, 4.2, 20, CYAN); holo_koi(39, 13.5, -48, 2.2, 160, ORG); flyer(3.5, 12.5, -20, 62, ORG, "TAXI", 1.1); flyer(27.5, 7.6, -24, -110, "2f4cff", "NOPE", 1.1); drone(9.2, 6.0, -5.5, "bank", RED, 14)
    shoot((12.9, 4.0, 4.6), (18.6, 8.0, -20), 20, ("0a0630", "a02aa0"), .8, .35)
if SHOT == "dish":
    cat(17, -20.5, 40); cradle(30.5, 2.6, -10); blimp(64, 24, -60, 2, 1.0); golfball(51.6, 2.2, 1.0, WHITE, .34); golfball(48.9, 2.95, -3.7, "ff7ab8", .34);
    holo_koi(66, 13, -52, 2.0, 200, ORG); holo_golfer(28, -22, -78, 4.4, -10, PINK); flyer(37, 9.8, -22, 74, ORG, "TAXI", 1.2); flyer(58, 15, -34, -100, "2f4cff", "NOPE", 1.2); drone(58.5, 6.9, -4.5, "insure", ORG, -10)
    shoot((55.2, 8.6, 6.6), (45.4, 4.6, -16), 20, ("0a0630", "a02aa0"), .8, .35)
