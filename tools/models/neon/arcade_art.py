"""Neon hole 1, the arcade. Shots: claw, slot."""
from kit import *
GAME = SHOT == "game"; UP_ = 3.7 if GAME else 0      # the game needs a higher ceiling for its camera
ART = os.path.expanduser("~/art/t/")
c = picture("carpet", ART + "carpet.png", .5, .9); sheet([(-34, 0, 26), (34, 0, 26), (34, 0, -26), (-34, 0, -26)], c, [(0, 0), (4.6, 0), (4.6, 3.5), (0, 3.5)]); next(n for n in c.node_tree.nodes if n.type == "TEX_IMAGE").extension = "REPEAT"
WALL = paving("panels", "3a1f74", "321a66", "0c0620", (3, 2.2), .55, 0, bump=.3, gap=.03, plane="xz"); WALLB = paving("panelsb", "3a1f74", "321a66", "0c0620", (3, 2.2), .55, 0, bump=.3, gap=.03, plane="yz")
for z in (-26.3, 26.3): box(0, 4.5 + UP_ / 2, z, 69, 9 + UP_, .5, WALL)
for x in (-34.3, 34.3): box(x, 4.5 + UP_ / 2, 0, .5, 9 + UP_, 53, WALLB)
box(0, 9.3 + UP_, 0, 69, .3, 53, plain("0a0618", .5)); r = random.Random(2)
for i in range(9):
    x = -30 + i * 7.5; line([(x + k, 9.0 + UP_, z) for k, z in ((0, 26), (2.4, 13), (-2.4, 0), (2.4, -13), (0, -26))], .07, neon((PINK, CYAN, VIO)[i % 3], 7))
for z in (-13, 0, 14):
    for i in range(6): x = -28 + i * 11; panel(x, 8.8 + UP_, z, (x, 0, z), 6, 6, 330 + 300 * GAME, ("ffb0e0", "b0d8ff", "d0b0ff")[i % 3])
for y, h in ((7.9, PINK), (7.6, CYAN)): line([(-33.9, y, -25.9), (33.9, y, -25.9), (33.9, y, 25.9), (-33.9, y, 25.9)], .05, neon(h, 7), True)
SCREENS = [picture(f"screen-{i}", ART + f"screen-{i}.png", 2.4, .1) for i in range(4)]
def plate(words, h):
    """A little game over screen of its own."""
    return words, h
NAMES = ("ZAP", "LUCK", "FORE!", "BONK", "WHY", "PUTT"); COL = (PINK, CYAN, YEL, LIME, VIO, ORG)
def cabinet(x, z, turn, i):
    h = COL[i % 6]
    with at(x, 0, z, turn):
        side = [(-1.5, 0), (1.35, 0), (1.35, 1.25), (1.6, 1.5), (1.6, 1.72), (.95, 1.98), (.72, 2.95), (1.2, 3.15), (1.2, 3.8), (-1.5, 3.8)]; paint = plain(("46206e", "1f3f86", "7a5a14", "1f6a44", "5a2a9a", "8a3a1a")[i % 6], .3, 0, .8)
        for s in (-1, 1): prism(side, .14, paint, .03, s * 1.62); line([(s * 1.7, y, q) for q, y in side[1:9]], .045, neon(h, 7))
        prism([(-1.45, .02), (1.2, .02), (1.2, 1.3), (1.45, 1.52), (.84, 1.9), (.55, 2.98), (1.05, 3.2), (1.05, 3.74), (-1.45, 3.74)], 3.1, plain("0d0b18", .35))
        with at(0, 2.42, .74, 0, -15): screen(0, 0, .03, 2.7, .98 * 1.02, SCREENS[i % 4]); box(0, .56, .03, 2.95, .08, .06, BLACK); box(0, -.56, .03, 2.95, .08, .06, BLACK)
        with at(0, 3.47, 1.07): box(0, 0, 0, 3.0, .54, .06, neon(h, .9), .02); text(NAMES[i % 6], 0, 0, .04, .56, plain("140a28", .4), deep=.02)
        with at(0, 1.73, 1.16, 0, 24): box(0, 0, 0, 3.0, .05, .72, plain("1c1836", .3), .02); cyl(-.8, .18, 0, .035, .34, CHROME); ball(-.8, .38, 0, .11, plain(RED, .2, 0, 1)); [(cyl(.1 + k * .32, .05, (k % 2) * .14 - .07, .1, .06, neon((PINK, YEL, LIME, CYAN)[k], 2.6))) for k in range(4)]
        box(0, .72, 1.22, 1.0, .78, .05, STEEL, .03); [(box(k * .24, .8, 1.26, .16, .26, .04, neon(RED, 2.4), .02), box(k * .24, .82, 1.29, .03, .14, .02, BLACK)) for k in (-1, 1)]; lamp(0, 2.4, 2.1, 38, ("ff9ad8", "8ae0ff", "b0ffb8", "ffc090")[i % 4], .5)
for i in range(10): cabinet(-16.5 + (i - 4.5) * 3.5, 5, 0, i)
for i in range(4): cabinet(14 + (i - 1.5) * 3.5, 5, 0, i)
for i in range(16): cabinet(6 + (i - 7.5) * 3.5, -10.5, 180, i)
def claw_hand():
    box(0, 4.72, 0, .7, .24, 1.9, plain("2a2448", .3, .5), .05); line([(0, 4.6, 0), (0, 3.35, 0)], .05, CHROME); lathe([(.12, .5), (.34, .35), (.42, .1), (.3, -.08), (0, -.1)], CHROME, 0, 3.0, 0)
    for i in range(3): a = i * math.tau / 3 + .5; line([(q * math.cos(a), y, q * math.sin(a)) for q, y in ((.25, 3.0), (.78, 2.62), (.72, 2.05), (.3, 1.74))], .075, CHROME, smooth=True)
def claw(x, z, turn=0):
    """Goes round for ever. Lets go if you come in at the wrong moment."""
    with at(x, 0, z, turn):
        red = plain("e8204a", .2, 0, 1); w, d = 6.0, 3.0
        for sx in (-1, 1):
            for sz in (-1, 1): box(sx * 2.85, 2.7, sz * 1.38, .3, 5.4, .3, red, .06); line([(sx * 3.02, .1, sz * 1.55), (sx * 3.02, 5.4, sz * 1.55)], .05, neon(PINK, 8))
        box(0, 5.55, 0, 6.3, 1.25, 3.3, red, .1); GAME or box(0, .04, 0, 5.6, .08, 2.9, plain("2fbf6a", .25, 0, .8), .02)
        for s in (0, 180):
            with at(0, 5.55, 0, s): box(0, 0, 1.67, 5.6, 1.0, .06, neon("ffe27a", .9), .03); GAME or text("GRAB!", -1.05, 0, 1.72, 1.1, plain("c01048", .3), deep=.05); GAME or text("(almost)", 1.75, -.05, 1.72, .5, plain("4a1a6a", .4), PACI, deep=.03)
            with at(0, 5.55, 0, s): n = 17; [ball(-2.95 + i * 5.9 / (n - 1), y, 1.72, .085, neon(YEL if (i + (y > 0)) % 2 else WHITE, 11)) for i in range(n) for y in (-.56, .56)]
        for s in (-1, 1): sheet([(s * 2.85, .1, -1.3), (s * 2.85, 4.9, -1.3), (s * 2.85, 4.9, 1.3), (s * 2.85, .1, 1.3)], glass("e8f6ff"))
        for k in (-1, 1): line([(-2.7, 4.75, k * .8), (2.7, 4.75, k * .8)], .05, CHROME)
        if not GAME:
            with at(.5, 0, 0): claw_hand()
        golfball(.5, 1.7, 0, "ffd84a", .3) if not GAME else None; lamp(0, 4.4, 1.0, 420, "fff0d8", .5)
        # What you'd rather have won, piled at the back
        q = random.Random(6)
        for i in range(34): s = -1 if i % 2 else 1; bx = s * q.uniform(1.75, 2.55); lv = i // 12; ball(bx, .36 + lv * .5, q.uniform(-1.05, 1.05), q.uniform(.3, .38), plain(ALL[i % 6], .2, 0, 1))
        for tx, tz, h, t in ((-2.1, .5, "c98a5a", 20), (2.15, .3, PINK, -24)):
            with at(tx, 1.35, tz, t): ball(0, .3, 0, (.42, .46, .38), plain(h, .9)); ball(0, .92, .04, (.36, .33, .33), plain(h, .9)); [(ball(k * .27, 1.2, 0, .13, plain(h, .9)), ball(k * .13, .98, .35, .045, BLACK), ball(k * .4, .4, .15, (.14, .24, .14), plain(h, .9)), ball(k * .22, .05, .3, (.17, .17, .22), plain(h, .9))) for k in (-1, 1)]; ball(0, .86, .36, (.14, .1, .08), plain("fff0e0", .8))
claw(4, 5)
def dance(x, z):
    q = 0; ar = (0, 0, 0, -30, 0, 25, -60, 0, 45)
    GAME or box(x, .06, z, 11.3, .12, 11.3, plain("1a1030", .2, .3, .5), .04)
    for i in range(0 if GAME else 3):
        for j in range(3):
            h = (PINK, CYAN, YEL)[(i + j) % 3]; on = (i * 3 + j) in (1, 4, 6); X, Z = x + (i - 1) * 3.65, z + (j - 1) * 3.65; box(X, .14, Z, 3.45, .1, 3.45, neon(h, 1.5 if on else .28), .05); line([(X - 1.7, .2, Z - 1.7), (X + 1.7, .2, Z - 1.7), (X + 1.7, .2, Z + 1.7), (X - 1.7, .2, Z + 1.7)], .04, neon(WHITE, 5), True)
            with at(X, .21, Z, -90 + (i * 7 + j * 5) % 4 * 0 + ar[i * 3 + j] * 0 + (0, 90, 180, 270)[(i + 2 * j) % 4]): sheet([(-.3, 0, .9), (.3, 0, .9), (.3, 0, -.1), (.85, 0, -.1), (0, 0, -1.05), (-.85, 0, -.1), (-.3, 0, -.1)], neon("ffffff", 3.5 if on else .9))
            if on: lamp(X, 1.2, Z, 90, h, .8)
    with at(33.8 if GAME else 33.2, 0, z, -90):
        box(0, 3.4, 0, 11, 6.8, 1.6, plain("2a1250", .3, 0, .8), .1); neon_sign("MOVE IT", 0, 5.8, .95, 1.5, LIME, 0, BUNGEE, 8, PINK, wide=9.6); [(ring(s * 3.9, y, .88, .85, .07, neon(PINK if y < 2 else CYAN, 8), flat=False), ball(s * 3.9, y, .75, (.72, .72, .28), plain("0a0a14", .3))) for s in (-1, 1) for y in (1.3, 3.4)]; screen(0, 2.9, .84, 4.4, 2.6, neon("2a0a4a", 1.7 if GAME else 1.0)); text("STEP. PUTT.", 0, 3.4, .9, .5, neon(YEL, 4), PRESS, deep=.01); text("REGRET.", 0, 2.5, .9, .5, neon(PINK, 4), PRESS, deep=.01)
        for s in () if GAME else (-1, 1): line([(s * 2.6, .2, 1.4), (s * 2.6, 2.0, 1.4), (s * 1.0, 2.0, 1.4), (s * 1.0, .2, 1.4)], .1, CHROME)
dance(27.5, 14)
def stool(x, z, h, high=1.6, r_=.9): cyl(x, high - .14, z, r_, .3, plain(h, .3, 0, .8), bevel=.12); ring(x, high - .14, z, r_ + .02, .05, CHROME); cyl(x, high / 2, z, .13, high, CHROME); lathe([(r_ * .75, 0), (r_ * .72, .06), (.15, .16)], CHROME, x, 0, z)
for x, z, h in ((-12, 18, PINK), (12, 13, CYAN)): stool(x, z, h)
stool(-8, -6.8, YEL, r_=.7); stool(-18, -6.2, PINK, r_=.7)
with at(-32.2, 0, 14.5, 90): box(0, 2.2, 0, 5, 4.4, 3, plain("1f8a5a", .3, 0, .8), .12); neon_sign("CHANGE", 0, 3.4, 1.6, .95, LIME, 0, BUNGEE, 7, wide=4.6); text("(IS HARD)", 0, 2.35, 1.56, .36, neon(YEL, 3), PRESS, deep=.01)
# Air hockey, over the middle row
box(-13, .6, -.75, 18, 1.2, 7.5, plain("bfe4ff", .1, 0, 1), .05); [box(-13, 1.42, z, 18, .45, .3, neon(CYAN, 2.2), .05) for z in (-4.35, 2.85)]
def rocket(x, z, turn):
    with at(x, 0, z, turn):
        cyl(0, .3, 0, 1.0, .6, plain("2a2448", .3, .4), 1.1, bevel=.08); cyl(0, .9, 0, .28, .9, CHROME)
        with at(0, 2.0, 0, 0, 0, -14):
            tip = Matrix.Rotation(math.radians(90), 4, "Y"); lathe([(.5, -1.9), (.78, -1.4), (.95, -.2), (.88, .8), (.5, 1.75), (0, 2.3)], plain("fff4f0", .15, 0, 1), 0, 0, 0, 48, tip); lathe([(.79, 1.05), (.51, 1.76), (0, 2.33)], plain(RED, .15, 0, 1), .01, 0, 0, 48, tip)
            [box(-1.4, 1.05 * math.cos(a), 1.05 * math.sin(a), 1.2, .12 + .9 * abs(math.cos(a)), .12 + .9 * abs(math.sin(a)), plain(RED, .2, 0, 1), .05) for a in (0, math.pi / 2, -math.pi / 2)]; [(ring(.2, .1, s * .92, .34, .06, CHROME, flat=False), ball(.2, .1, s * .88, (.32, .32, .1), neon(CYAN, 1.6))) for s in (-1, 1)]; [ball(-2.1 - k * .45, 0, 0, (.4, .36 - k * .09, .36 - k * .09), neon((YEL, ORG, RED)[k], 7 - k * 2)) for k in range(3)]; box(.0, .95, 0, 1.0, .18, .7, plain("3a1a6a", .5), .08)
        lamp(-2.4, 2, 0, 60, ORG)
def big_shot():
    """The front of the pinball table, which is the way in to the next hole."""
    deep = plain("5a1a78", .22, 0, 1); trim = plain("e6e9f2", .08, 1.0)
    for z, d in ((-22.95, 6.2), (-15.05, 6.2)): box(28, 2.1, z, 12, 4.2, d, deep, .08)
    box(28, 3.45, -19, 12, 1.5, 1.72, deep); box(28.75, .6, -19, 10.5, 1.2, 1.72, deep); box(28, 4.28, -19, 12.3, .2, 14.4, trim, .08); box(30, 2, -19, .2, 2, 2, plain("020104"))
    with at(21.95, 0, -19, -90):
        for s in (-1, 1): box(s * 6.95, 2.1, .02, .34, 4.3, .34, trim, .1); line([(s * 6.7, .2, .1), (s * 6.7, 4.1, .1)], .07, neon(PINK if s < 0 else CYAN, 9))
        # Painted rays, a big flipper button each side, and the coin door
        for i in range(18):
            a, b = math.pi * i / 18, math.pi * (i + .5) / 18; pts = [(1.6 * math.cos(a), 1.0 + 1.2 * math.sin(a)), (1.6 * math.cos(b), 1.0 + 1.2 * math.sin(b))]; R_ = lambda t: min(6.6 / max(.001, abs(math.cos(t))), 3.1 / max(.001, abs(math.sin(t)))); sheet([(pts[0][0], pts[0][1], .03), (R_(a) * math.cos(a), 1.0 + R_(a) * math.sin(a), .03), (R_(b) * math.cos(b), 1.0 + R_(b) * math.sin(b), .03), (pts[1][0], pts[1][1], .03)], neon((PINK, ORG)[i % 2], .55))
        box(0, 2.1, .06, 4.2, 3.6, .16, STEEL, .08) if False else None
        for x, w, y, h in ((-1.32, .95, 1.95, 1.75), (1.32, .95, 1.95, 1.75), (0, 3.6, 3.12, .62)): box(x, y, .12, w, h, .3, trim, .07)
        GAME or line([(-.86, 1.18, .3), (-.86, 2.78, .3), (.86, 2.78, .3), (.86, 1.18, .3)], .085, neon(YEL, 14)); line([(-1.9, 1.0, .2), (-1.9, 3.5, .2), (1.9, 3.5, .2), (1.9, 1.0, .2)], .06, neon(PINK, 10))
        GAME or text("INSERT BALL", 0, 3.12, .3, .43, neon(RED, 5), deep=.02); [text(q, s * 1.32, 1.95 + k * .32, .28, .2, plain("2a1040", .4), deep=.01) for s, w in ((-1, ("1", "BALL", "1 GO")), (1, ("NO", "RE-", "FUNDS"))) for k, q in zip((1, 0, -1), w)]
        [(cyl(s * 5.2, 2.6, .2, .52, .3, neon(RED, 1.6), turn=UP, bevel=.08), ring(s * 5.2, 2.6, .2, .66, .1, trim, flat=False)) for s in (-1, 1)]; lamp(0, 2.0, 1.4, 160, "ffd890", .4); lamp(0, 2.0, -1.0, 90, YEL, .3)
        # The plunger
        cyl(3.6, 1.6, .8, .12, 1.4, trim, turn=UP); ball(3.6, 1.6, 1.6, (.36, .36, .28), plain(RED, .15, 0, 1))
    with at(32.4, 0, -19, -90):
        w, y0, y1 = 12.4, 4.6, 9.0; box(0, (y0 + y1) / 2, -.7, w + .6, y1 - y0 + .5, 1.4, deep, .1); screen(0, (y0 + y1) / 2, .06, w, y1 - y0, picture("backglass", ART + "backglass.png", 2.6, .08)); a = w / 2 + .1; [ball(x, y, .1, .11, neon((YEL, WHITE, PINK)[i % 3], 10)) for i, (x, y) in enumerate([(-a + k * 2 * a / 26, yy) for yy in (y0 - .02, y1 + .02) for k in range(27)])]; lamp(0, 7, 3, 260, "ff9ad0", 1.5)
big_shot()
if not GAME:
    prism([(4, 0), (-4, 1.2), (-4, 1.02), (4, -.1)], 4.4, plain("d8ccd8", .4, 0, .4), .03, 12, .02, -19, -90); box(19.0, 1.11, -19, 6.2, .18, 4.4, plain("d8ccd8", .4, 0, .4), .04); [cyl(x, .5, z, .09, 1.0, STEEL) for x in (16.4, 21.4) for z in (-17.2, -20.8)]
    for s in (-1, 1): line([(8, .12, -19 + s * 2.2), (16, 1.32, -19 + s * 2.2), (22, 1.32, -19 + s * 2.2)], .075, neon(RED, 5))
    with at(12, .72, -19, -90, -81.5): text("ORDER", 0, -1.55, .06, 1.05, plain("e01838", .4), deep=.01); text("OUT OF", 0, .05, .06, 1.05, plain("e01838", .4), deep=.01); text("sorry", 1.1, 1.35, .06, .62, plain("4a2a8a", .4), PACI, deep=.01)
neon_sign("NO REFUNDS", 17.5, 6.0, -25.8, 1.7, YEL, 0, BUNGEE, 7, ORG); neon_sign("SNACKS", -4, 5.6, -25.8, 1.7, LIME, 0, BUNGEE, 7) if SHOT == "slot" else None; neon_sign("OPEN TILL YOU'RE GOOD", 15, 6.0, 25.8, 1.7, CYAN, 180, PACI, 7)
if SHOT == "claw":
    neon_sign("INSERT BALL", -12, 6.3, -25.8, 2.6, PINK, 0, BUNGEE, 7); golfball(3.2, 0, 10.6, WHITE, .3); golfball(-6.4, 0, 9.9, "8fe8ff", .3); person(-10.4, 0, 8.6, "2f6cff", 180, hat=ORG, high=1.35); person(16.9, 0, 8.4, PINK, 180, high=1.35)
    shoot((-2.2, 2.5, 16.0), (9.0, 3.15, 5.4), 19, ("05020f", "1c0a3a"), .3, .3)
if SHOT == "slot":
    rocket(5.4, -22.6, 10); golfball(9.4, .24, -17.9, WHITE, .3); golfball(18.2, 1.2, -19.7, "ff7ab8", .3); person(17.6, 0, -14.6, "2f6cff", 0, hat=ORG, high=1.35)
    shoot((2.2, 4.7, -17.5), (24, 2.9, -19.0), 21, ("05020f", "1c0a3a"), .3, .3)
