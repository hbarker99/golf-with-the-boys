"""Neon hole 4, the last train. Shots: doors, busker, lift."""
from cyber import *
GAME = SHOT == "game"; VY = 11 if GAME else 8      # in the game there is a hall up there, so the roof is higher
FLOOR = paving("floor", "4a4480", "3c3870", "1a1638", (1.6, 1.6), .62, 0, bump=.25)
TILES = paving("tiles", "3a2a86", "46309a", "120c30", (.9, .45), .85, .5, bump=.3, gap=.012, plane="yz"); TILEB = paving("tilesb", "3a2a86", "46309a", "120c30", (.9, .45), .85, .5, bump=.3, gap=.012, plane="xz"); BAND = paving("band", "c23a86", "a82f78", "2a0c30", (.9, .45), .85, .5, bump=.3, gap=.012, plane="yz")
for s in (-1, 1):
    box(s * 11.9, -1.2, 0, 14.8, 2.4, 104, FLOOR); box(s * 4.9, -.02, 0, .8, .06, 104, plain("8a86b8", .5), .02); box(s * 5.6, .012, 0, .5, .03, 104, plain(YEL, .5)); box(s * 4.47, -.2, 0, .08, .16, 104, neon(YEL, 2.2))
    for i in range(int(104 / .5)): [ball(s * 5.6 + k * .16, .03, -51.8 + i * .5, (.05, .03, .05), plain("e0b010", .5), None, 10) for k in (-1, 0, 1)] if SHOT != "lift" and abs(-51.8 + i * .5 + 14) < 34 else None
box(0, -2.9, 0, 9.6, .6, 140, plain("0b0a14", .9)); [box(s * 2, -2.3, 0, .16, .28, 140, STEEL) for s in (-1, 1)]; [box(0, -2.55, -60 + i * 1.4, 5.4, .12, .5, plain("2a2030", .9)) for i in range(86)]
box(19.2, 5 + GAME, 0 + GAME * 4, .5, 10 + GAME * 2, 104 + GAME * 8, TILES); box(-19.2, 5 + GAME, 0 + GAME * 4, .5, 14 if not GAME else 12, 104 + GAME * 8, TILES)
for s in (-1, 1):
    box(s * 18.93, 3.9, 0, .06, .9, 104, BAND); box(s * 18.88, .3, 0, .12, .6, 104, plain("1a1438", .3, 0, .5)); [line([(s * 18.8, y, -52), (s * 18.8, y, 52)], .05, neon(c, 6)) for y, c in ((4.5, CYAN), (3.32, PINK))]
# The vault over it all, with ribs of light
END = 59 if GAME else 52; arc = [(19 * math.cos(math.pi * i / 24), VY + 5.4 * math.sin(math.pi * i / 24)) for i in range(25)]; RIB = paving("vault", "2c2468", "342a78", "0e0a26", (.8, .4), .6, .5, bump=.3, gap=.014)
for (x0, y0), (x1, y1) in zip(arc, arc[1:]): sheet([(x0, y0, END), (x1, y1, END), (x1, y1, -52), (x0, y0, -52)], RIB)
for i in range(13):
    z = -48 + i * 8; c = (VIO, PINK, CYAN)[i % 3]; line([(x * .985, y - .1, z) for x, y in arc], .09, neon(c, 6)); line([(x * .99, y - .1, z + .5) for x, y in arc], .16, plain("5a50a0", .3, .5))
    for s in (-1, 1): line([(s * 18.9, 0, z), (s * 18.75, VY, z)], .09, neon(c, 6)); panel(s * 11, 9.5, z, (s * 11, 0, z), 9, 3, 330, ("c0b0ff", "ffb0e0", "b0e8ff")[i % 3]); GAME and s < 0 and z > 9 or (box(s * 11, 8.4, z + 3, 6, .14, .4, neon("e8f0ff", 6), .05), [line([(s * 11 + k, 8.4, z + 3), (s * 11 + k, 11.5, z + 3)], .03, STEEL) for k in (-2.6, 2.6)])
for z in () if GAME else (52, -52): box(0, 6, z, 40, 16, .5, TILEB)
box(0, 1, -51.6, 9, 6.8, .2, plain("020106")); box(0, 1, 51.6, 9, 6.8, .2, plain("020106"))
# Posters
def poster(s, z, words, a, b, art):
    with at(s * 18.8, 2.05, z, -90 if s > 0 else 90):
        box(0, 0, 0, 4.4, 2.3, .1, STEEL, .04); box(0, 0, .05, 4.15, 2.05, .06, neon(a, .75)); n = len(words); [text(w, .55, .55 - i * .62, .1, .52 if len(w) < 9 else .36, plain(b, .5), deep=.01) for i, w in enumerate(words)]
        if art == "ball": ball(-1.45, .0, .12, (.42, .42, .05), neon("ffffff", 1)); [ball(-1.45 + .2 * math.cos(k * 1.05), .2 * math.sin(k * 1.05), .17, (.04, .04, .01), plain("8a86a8")) for k in range(6)]
        if art == "flag": line([(-1.6, -.8, .1), (-1.6, .8, .1)], .04, neon(WHITE, 1)); sheet([(-1.6, .8, .11), (-.9, .5, .11), (-1.6, .2, .11)], neon(RED, 1.4))
        if art == "cat": ball(-1.45, -.1, .1, (.42, .38, .04), neon("ffffff", 1)); [sheet([(-1.45 + k * .4, .1, .11), (-1.45 + k * .36, .5, .11), (-1.45 + k * .08, .25, .11)], neon("ffffff", 1)) for k in (-1, 1)]; [ball(-1.45 + k * .15, -.02, .15, (.05, .03, .02), BLACK) for k in (-1, 1)]
POSTERS = [(("PUTT", "RESPONSIBLY"), YEL, "1a1038", "ball"), (("LOST A BALL?", "UNLUCKY"), CYAN, "0a1030", "ball"), (("VISIT", "THE GREEN"), LIME, "0a2014", "flag"), (("LUCKY CAT", "RESULTS VARY"), PINK, "2a0a20", "cat"), (("DELAYS", "BY YOU"), ORG, "2a1008", "flag")]
PLAN = "kevin nan insure soup watch bank eyes caddy sleep buy".split()
for i in range(9):
    z = 39 - i * 10.5
    if abs(z) < 50: advert(PLAN[(i * 3) % 10], 18.72, 2.05, z, 4.0, -90, ALL[i % 6], 1.5)
    if z < 1: advert(PLAN[(i * 3 + 5) % 10], -18.72, 2.05, z, 4.0, 90, ALL[(i + 3) % 6], 1.5)
for i, z in enumerate((-24, -12.5, 14)): [advert(TALL_ADS[(i * 2 + (s > 0)) % 5], s * 14.2, 6.6, z, 1.7, t, ALL[i], 1.8, light=False) for s in (-1, 1) for t in (0, 180) if not (GAME and s < 0 and z > 0)]; [line([(s * 14.2 + k, 8.4, z), (s * 14.2 + k, 11, z)], .04, STEEL) for s in (-1, 1) for k in (-.6, .6) if not (GAME and s < 0 and z > 0)]
neon_sign("LAST TRAIN", -18.6, 7.2, -16, 2.6, YEL, 90, BUNGEE, 7, PINK, wide=20); neon_sign("MIND THE EVERYTHING", 18.6, 6.9, -14, 1.7, PINK, -90, BUNGEE, 7, CYAN, wide=25); neon_sign("WAY OUT", -18.6, 6.6, 8, 1.3, LIME, 90, BUNGEE, 7, wide=9) if SHOT != "lift" else None
def board(x, z, words, turn):
    if GAME: return
    with at(x, 6.3, z, turn):
        box(0, 0, 0, 6.6, 1.15, .4, plain("08070f", .25, 0, .8), .08); text(words, 0, 0, .23, .5, neon("ffb020", 5), PRESS, deep=.01); line([(-3.2, -.5, .22), (3.2, -.5, .22), (3.2, .5, .22), (-3.2, .5, .22)], .025, neon(ORG, 2), True)
        for k in (-2.6, 2.6): line([(k, .5, 0), (k, 5.4, 0)], .05, STEEL)
board(8.9, -5.5, "DOORS CLOSE 5", 0); board(-11.6, -14, "LAST ONE. RUN", 180); board(-9.4, -40, "DOORS CLOSE 5", 180)
for x, z in ((7.4, -10.5), (7.4, -27.5), (-7.4, -2), (-7.4, -19), (-7.4, -36), (7.4, 6.5))[:5 if GAME else 6]:
    cyl(x, 8, z, .7, 16, plain("6a4ac0", .15, 0, 1)); [ring(x, y, z, .73, .05, neon(c, 7)) for y, c in ((1.0, CYAN), (4.6, PINK), (4.85, PINK))]; cyl(x, .15, z, .86, .3, STEEL, bevel=.06)
def bench(s, z):
    for i in range(5):
        with at(s * 18.2, 0, z - 2.4 + i * 1.2, -90 * s): box(0, .75, 0, 1.0, .12, .9, plain(PINK, .3, 0, .8), .05); box(0, 1.2, -.42, 1.0, .85, .1, plain(PINK, .3, 0, .8), .05, tip=8)
    if GAME: box(s * 18.12, .36, z, 1.8, .7, 6, plain("2c2470", .25, 0, 1), .05); line([(s * 17.21, .62, z - 2.95), (s * 17.21, .62, z + 2.95)], .035, neon(PINK, 6))        # solid down to the floor, like the block it stands for
    box(s * 18.2, .62, z, .3, .12, 6, STEEL); [cyl(s * 18.2, .3, z + k, .06, .6, STEEL) for k in (-2, 2)]
bench(1, -17); bench(1, -37); bench(-1, -11)
# ---- The train, with its doors open
BODY, TRIM = plain("2f46c8", .22, .3, 1), neon(CYAN, 7)
def carriage(z, doors=True, roof=True):
    with at(0, 0, z):
        box(0, -.08, 0, 8.97, .16, 16, plain("50508a", .3)); box(0, -.9, 0, 8.3, 1.6, 15.8, plain("15142a", .5)); roof and prism([(-4.35, 3.35), (-4.2, 3.75), (-3.4, 4.15), (3.4, 4.15), (4.2, 3.75), (4.35, 3.35)], 16.2, plain("d8dcf0", .25, .6), 0, 0, 0, 0, 90)
        for x in (-2.2, 2.2): box(x, 3.28, 0, .5, .08, 15, neon("fff2dc", 7), .03); roof and box(x, 4.3, 0, 1.4, .4, 9, plain("8a8eb0", .4, .5), .08)
        panel(0, 3.2, 0, (0, 0, 0), 6, 15, 420, "fff0dc")
        for s in (-1, 1):
            for a, b in ((-8, -5.9), (-2.1, 2.1), (5.9, 8)):
                m, w = (a + b) / 2, b - a; box(s * 4.25, .62, m, .2, 1.24, w, BODY, .04); box(s * 4.25, 2.95, m, .2, .85, w, BODY, .04); box(s * 4.37, 1.12, m, .03, .1, w, neon(PINK, 5)); [box(s * 4.25, 1.9, q, .2, 1.4, .24, BODY, .03) for q in (a + .12, b - .12)]; box(s * 4.25, 1.9, m, .05, 1.35, w - .3, glass("d8ecff"))
                if w > 3: box(s * 3.55, .55, m, .9, .5, w, plain(PINK, .7), .12); box(s * 3.95, 1.05, m, .2, .8, w, plain(PINK, .7), .08)
            for d in (-4, 4):
                line([(s * 4.4, 0, d - 1.88), (s * 4.4, 3.1, d - 1.88), (s * 4.4, 3.1, d + 1.88), (s * 4.4, 0, d + 1.88)], .06, TRIM); box(s * 4.28, 3.3, d, .2, .35, 3.8, BODY, .04); box(s * 4.4, 3.32, d, .06, .2, .6, neon(LIME, 6), .03); lamp(s * 4.9, 2.8, d, 26, "bff0ff", .4)
                for k in (-1, 1) if doors else (): box(s * 4.47, 1.55, d + k * 2.6, .07, 3.0, 1.35, plain("3a55e0", .2, .3, 1), .03); box(s * 4.52, 2.05, d + k * 2.6, .04, 1.3, .9, glass("c8e4ff", .02, .12), .02)
            for d in (-6, -2, 2, 6): cyl(s * 2.6, 1.7, d, .045, 3.2, plain(YEL, .2, .5))
            line([(s * 1.6, 2.85, -7.8), (s * 1.6, 2.85, 7.8)], .04, plain(YEL, .2, .5)); [(line([(s * 1.6, 2.85, q), (s * 1.6, 2.5, q)], .03, BLACK), ring(s * 1.6, 2.38, q, .13, .025, plain(WHITE, .4), flat=False)) for q in [-7 + i * 1.55 for i in range(10)]]
        for s in (-8, 8): box(0, 1.8, s, 8.4, 3.6, .15, plain("26389a", .3), .03); box(0, 1.7, s - .1 * (1 if s > 0 else -1), 1.6, 2.6, .1, plain("14142c", .2, 0, 1))
        for x, q, h, t in ((3.5, -1.2, LIME, -90), (3.5, .9, ORG, -90), (-3.5, .2, VIO, 90), (-3.5, -1.3, "2f6cff", 90)): person(x, .75 if abs(x) > 3 else .08, q, h, t, high=.95)
for z in () if GAME else (-2, -19, -36): carriage(z)
if not GAME: [box(0, 1.8, z, 5, 3.0, 1.2, plain("0c0b18", .8)) for z in (-10.5, -27.5)]; box(0, 3.62, 6.12, 5.4, .5, .1, plain("08070f", .3)); text("DEPOT", 0, 3.62, 6.2, .36, neon("ffb020", 5), PRESS, deep=.01)
for s in () if GAME else (-1, 1): ball(s * 3.2, .8, 6.1, (.3, .3, .1), neon("fff4d8", 16)); ball(s * 2.4, .8, 6.1, (.2, .2, .08), neon(RED, 8))
# ---- People
def inspector(x, z, turn, part="all"):
    coat = plain("24409c", .55)
    with at(x, 0, z, turn):
        if part in ("all", "body"):
            lathe([(1.2, 0), (1.26, .1), (1.2, .9), (1.02, 2.2), (.86, 3.2), (.5, 3.42), (0, 3.45)], coat); lathe([(1.13, 2.0), (1.16, 2.05), (1.12, 2.28), (1.06, 2.3)], plain(YEL, .3, .3)); box(0, 2.15, 1.12, .5, .34, .1, plain(YEL, .15, 1), .04); [ball(0, 1.0 + i * .42, 1.2 - i * .045, .09, plain(YEL, .15, 1)) for i in (0, 1, 4)]
            ball(0, 4.1, 0, (.98, .95, .95), plain("f0b8a0", .5, 0, 0, .2)); ball(0, 4.0, .95, (.24, .22, .24), plain("e88a80", .5, 0, 0, .2))
            for s in (-1, 1):
                ball(s * .36, 4.24, .82, (.2, .24, .12), plain("ffffff", .1, 0, 1)); ball(s * .33, 4.18, .94, (.09, .1, .05), BLACK); box(s * .38, 4.46, .86, .5, .16, .16, plain("3a2418", .8), .06, roll=s * 16); ball(s * .3, 3.76, .92, (.36, .13, .16), plain("4a2c1a", .8), Matrix.Rotation(s * .25, 4, "Y")); ball(s * .97, 4.1, 0, (.12, .22, .16), plain("f0b8a0", .5, 0, 0, .2))
        if part in ("all", "hat"):
            with at(0, 4.68, -.05, 0, 6): lathe([(1.0, -.05), (1.0, .28), (1.22, .55), (1.16, .72), (.6, .82), (0, .84)], coat); lathe([(1.02, .02), (1.03, .24)], plain(YEL, .3, .3)); ball(0, .02, .92, (.72, .06, .5), plain("0a0a14", .1, 0, 1)); ball(0, .48, 1.14, (.17, .2, .06), plain(YEL, .15, 1))
        if part in ("all", "body"): line([(-.95, 2.8, .1), (-1.35, 2.1, .5), (-1.15, 1.7, 1.0)], .27, coat, smooth=True); ball(-1.12, 1.68, 1.1, .27, plain("ffffff", .6))
        if part in ("all", "arm"):
            line([(.95, 2.8, .1), (1.4, 2.6, .8), (1.3, 2.9, 1.5)], .27, coat, smooth=True); ball(1.3, 2.95, 1.6, .27, plain("ffffff", .6))
            with at(1.3, 3.55, 1.72, 8): box(0, 0, 0, 1.25, 1.0, .1, plain("ffffff", .4), .06); box(0, .32, .06, 1.1, .22, .02, neon(RED, 1.2)); text("TICKETS", 0, .32, .08, .15, plain("ffffff"), deep=.005); text("PLEASE", 0, 0, .06, .22, plain("1a1a3a"), deep=.005); text("(OR ELSE)", 0, -.3, .06, .13, plain("1a1a3a"), deep=.005)
def busker(x, z, turn, part="all"):
    with at(x, 0, z, turn):
        if part == "all":
            box(0, .85, 0, 2.6, 1.7, 1.5, plain("14121e", .8), .1); box(0, .8, .76, 2.3, 1.35, .05, plain("3a3444", .95), .02); [ball(k * .58, .72, .78, (.45, .45, .08), plain("08080c", .4)) for k in (-1, 1)]; [ring(k * .58, .72, .82, .46, .04, neon(ORG, 6), flat=False) for k in (-1, 1)]; box(0, 1.55, .79, 2.2, .16, .04, STEEL); [cyl(-.9 + k * .3, 1.55, .84, .05, .08, plain(WHITE), turn=UP) for k in range(7)]
            text("LOUD", 0, 1.28, .82, .2, neon(YEL, 3), PACI, deep=.01)
        if part in ("all", "player"):
            with at(0, 1.7, 0):
                lathe([(.66, 0), (.7, .1), (.6, .8), (.46, 1.4), (0, 1.55)], plain("5a2a9a", .7)); ball(0, 1.98, .05, (.56, .58, .54), plain("e8a088", .5, 0, 0, .2)); [ball(.5 * math.cos(a), 2.2 + .28 * math.sin(a * 2.0) * .5 + .15, -.05 + .42 * math.sin(a), (.3, .34, .3), plain(LIME, .8)) for a in [i * math.tau / 11 for i in range(11)]]; ball(0, 2.45, 0, (.42, .3, .4), plain(LIME, .8))
                [box(s * .2, 2.04, .54, .32, .2, .08, plain("08080c", .05, 0, 1), .05) for s in (-1, 1)]; ball(0, 1.72, .5, (.2, .14, .1), plain("4a0f1e", .5))
                with at(.05, 1.0, .72, 0, 0, -18): ball(-.45, -.05, 0, (.5, .42, .14), plain(ORG, .15, 0, 1)); ball(.05, 0, 0, (.4, .33, .13), plain(ORG, .15, 0, 1)); box(1.0, .02, .02, 1.7, .14, .09, plain("5a2c14", .4)); box(2.0, .02, .02, .4, .26, .08, plain("1a1020", .3), .03); cyl(-.1, 0, .13, .16, .03, BLACK, turn=UP); [line([(-.5, q * .03, .16), (1.95, q * .03, .1)], .008, CHROME) for q in (-1, 0, 1)]
                line([(.55, 1.2, 0), (.95, .75, .4), (1.05, 1.0, .8)], .15, plain("5a2a9a", .7), smooth=True); ball(1.05, 1.03, .84, .15, plain("e8a088", .5)); line([(-.55, 1.2, 0), (-.9, .7, .4), (-.35, .85, .9)], .15, plain("5a2a9a", .7), smooth=True); ball(-.33, .86, .92, .15, plain("e8a088", .5))
        if part == "all":
            # The noise, which is what moves your ball.
            for i in range(4): r = 2.6 + i * 1.5; line([(r * math.sin(a), .75, .7 + r * math.cos(a)) for a in [-.62 + k * 1.24 / 20 for k in range(21)]], .07 - i * .012, neon(ORG, 9 - i * 2))
            for i, (x_, y_, z_) in enumerate(((-1.7, 3.6, 1.5), (1.9, 4.3, .7), (.7, 5.0, 1.8))): c = neon((PINK, CYAN, YEL)[i], 6); ball(x_, y_, z_, (.17, .13, .06), c); line([(x_ + .15, y_, z_), (x_ + .15, y_ + .7, z_), (x_ + .42, y_ + .5, z_)], .04, c)
            box(1.9, .1, 2.2, 1.9, .2, .8, plain("3a1420", .7), .08, turn=24); [cyl(1.5 + k * .17, .22, 2.3 - k * .09, .09, .03, plain(YEL, .2, 1)) for k in range(5)]
def case(x, z, h): box(x, .72, z, 1.2, 1.05, .6, plain(h, .3, 0, .8), .12, turn=x * 40); [cyl(x + k * .4, .1, z, .1, .1, RUBBER) for k in (-1, 1)]; line([(x - .25, 1.2, z), (x - .25, 1.75, z), (x + .25, 1.75, z), (x + .25, 1.2, z)], .035, CHROME)
for x, z, h in ((-13.2, -11.5, ORG), (-10.6, 3.5, CYAN), (-15.6, 2, PINK)): case(x, z, h)
def vending(x, z, turn, h):
    with at(x, 0, z, turn):
        box(0, 2.2, 0, 2.4, 4.4, 2.2, plain(h, .3, 0, .8), .12); box(-.2, 2.75, 1.08, 1.7, 2.5, .08, neon("eaf6ff", 1.3)); [cyl(-.75 + i * .37, 1.95 + j * .75, 1.2, .13, .45, plain(ALL[(i + j) % 6], .25, .4), bevel=.03) for i in range(4) for j in range(3)]; box(0, .6, 1.1, 1.6, .5, .08, plain("08080f")); text("DRINK", 0, 4.18, 1.14, .3, neon(WHITE, 3), deep=.01); lamp(0, 2.6, 2.0, 70, "e8f4ff", .5)
GAME or vending(17.8, -26, -90, ORG)
# ---- Way out: the escalator that only comes down, and the hall with the lift
if SHOT == "busker":
    box(-9.2, 4.5, 28, 9.3, 9, 23.5, TILEB); box(-9.2, 11.6, 16.6, 9.3, 5.4, .6, TILEB); box(-16.4, 13.2, 16.6, 5.4, 2.4, .6, TILEB); line([(-19, 11.9, 16.2), (-13.9, 11.9, 16.2), (-13.9, .2, 16.2)], .08, neon(LIME, 7))
    n = 40
    for i in range(n): t = i / n; box(-16.4, 10 * t + .1, 1 + 26 * t, 3.7, .45, .72, plain("30304a", .3, .7)); box(-16.4, 10 * t + .33, 1 + 26 * t - .34, 3.7, .035, .06, neon(RED if i % 8 == 3 else YEL, 3 if i % 8 == 3 else 1.6))
    for s in (-1, 1): x = -16.4 + s * 2.05; sheet([(x, 0, .6), (x, 10, 27), (x, 11.2, 27), (x, 1.2, .6)], glass("c0ffd0", .02, .25)); line([(x, 1.25, .2), (x, 11.25, 27)], .11, neon(LIME, 5)); line([(x, .1, .4), (x, 10, 27)], .06, neon(LIME, 7))
    lamp(-16.4, 13, 28, 900, CYAN, 1); neon_sign("LIFT", -16.4, 12.9, 16.1, 1.0, CYAN, 180, BUNGEE, 8, wide=4.5)
    box(-9.05, .95, 15.6, 8.6, .5, .3, plain(YEL, .4), .05); [box(-13 + i * .9, .95, 15.44, .4, .44, .03, plain("14122a", .5), roll=30) for i in range(9)]; [cyl(-13 + k * 4, .5, 15.6, .08, 1, STEEL) for k in range(3)]; neon_sign("UP: OUT OF ORDER", -9.2, 3.4, 16.1, .8, ORG, 180, BUNGEE, 6, wide=9); neon_sign("SORRY", -9.2, 5.4, 16.1, .7, RED, 180, PACI, 5, wide=3)
    busker(-17.0, -28.5, 128); golfball(-11.8, 0, -29.4, WHITE, .3); golfball(-9.6, 0, -19.5, "ff7ab8", .3); person(-11.2, 0, -7.5, "2f6cff", 200, hat=ORG); person(-10.2, 0, -6.6, YEL, 210); person(-8.9, 0, 5, PINK, 180)
    shoot((-9.4, 2.35, -37.4), (-14.1, 3.3, -14), 20.5, ("05030f", "1c0a3c"), .3, .3)
if SHOT == "doors":
    drone(12.6, 4.6, -1.4, "nan", PINK, 12) if False else None
    # The left platform goes on behind the train, so close it off.
    inspector(10.9, -6.0, 50); golfball(11.0, 0, -.6, WHITE, .3); golfball(-.6, .08, -5.2, "ffd84a", .3); golfball(14.6, 0, -3.8, "8fe8ff", .3); person(16.8, 0, -11.5, PINK, -60); person(16.6, 0, -13.2, LIME, -100, hat=YEL); busker(-17.0, -11, 90)
    [box(-15 + k * .1, .02, -6, .01, .01, .01, BLACK) for k in range(1)]
    shoot((15.2, 2.4, 5.0), (4.2, 2.75, -7.6), 20.5, ("05030f", "1c0a3c"), .3, .3)
