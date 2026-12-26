"""Neon hole 3, the street. Shots: crossing, market."""
from cyber import *
R = random.Random(8)
W = [windows(f"w{i}", c, chance=k, seed=i + 3, power=2.6, near=(30, 210, "3a1a86", .8)) for i, (c, k) in enumerate((("3c2c86", .4), ("4c2478", .32), ("2a3a8e", .45), ("5a2264", .3)))]
ROAD = -.35
# ---- Ground
box(0, ROAD - .5, 0, 18.2, 1, 230, tarmac(wet=.85))
SLABS = paving("slabs", "3a3468", "2f2a5a", "14102c", (1.5, 1.5), .7)
for s in (-1, 1):
    GAPS = s > 0 and SHOT == "game"     # the hole in the road and the green
    for a, b in ((115, 13), (-37, -72), (-86, -115)) if GAPS else ((115, -115),): box(s * 16.4, -.7, (a + b) / 2, 9.4, 1.4, a - b, SLABS)
    for a, b in ((110, 29), (15, 13), (-37, -39), (-53, -72), (-86, -110)) if GAPS else ((110, 29), (15, -39), (-53, -110)): box(s * 10.4, -.68, (a + b) / 2, 2.6, 1.4, a - b, plain("7a70b8", .35), .08); box(s * 9.08, -.12, (a + b) / 2, .1, .3, a - b, neon(VIO, 1.6), .03)
    # Where the kerb drops the pavement slopes down to the road, and nothing sticks out above the slope.
    for z in (22, -46): box(s * 10.4, -.87, z, 2.6, 1.0, 14, plain("4a4478", .4)); sheet([(s * 11.72, .004, z + s * 7), (s * 11.72, .004, z - s * 7), (s * 11.6, .004, z - s * 7), (s * 11.6, .004, z + s * 7)], plain("6a5ab0", .3)); sheet([(s * 11.6, .004, z + s * 7), (s * 11.6, .004, z - s * 7), (s * 9, ROAD + .01, z - s * 7), (s * 9, ROAD + .01, z + s * 7)], plain("6a5ab0", .3))
for z in (22, -46):
    for i in range(6): box(-7.5 + i * 3, ROAD + .01, z, 1.5, .03, 11, plain("e8e4ff", .3), 0)
    for k in (7, -7): box(0, ROAD + .01, z + k, 17.6, .025, .35, plain("e8e4ff", .35))
for i in range(40): box(0, ROAD + .01, 105 - i * 5.4, .16, .02, 2.4, neon(YEL, .7)) if abs(105 - i * 5.4 - 22) > 8 and abs(105 - i * 5.4 + 46) > 8 else None
# ---- Buildings, with shops along the bottom
def shop(x, z, w, turn, h, name, seed):
    r = random.Random(seed); col = r.choice(ALL)
    with at(x, 0, z, turn):
        box(0, 2.3, .1, w - .5, 4.6, .3, plain("16102c", .5)); n = max(2, int(w / 3.4)); s = (w - 1.4) / n
        for i in range(n):
            q = -w / 2 + .7 + s * (i + .5); c = r.choice(("ffd9a0", "ffc0e0", "b8f0ff", "ffe6b0"))
            box(q, 1.75, .26, s - .25, 2.9, .08, neon(c, r.choice((.9, 1.4, .6)))); box(q, 1.75, .36, s - .2, .07, .1, BLACK); box(q, 1.75, .36, .07, 2.9, .1, BLACK)
            for k in range(3): kx = q + r.uniform(-.35, .35) * s; kh = r.uniform(.5, 1.5); box(kx, .4 + kh / 2, .34, r.uniform(.3, .8), kh, .12, plain(r.choice(("3a1a5a", "1a2a5a", "5a1a3a", "14102a")), .7), .04)
        lamp(0, 2.2, 1.6, 90, "ffd2b0", .8); a = r.choice((PINK, CYAN, ORG, LIME, VIO))     # a striped awning over the window
        m = int((w - 1) / .7)
        for i in range(m): q = -w / 2 + .5 + (i + .5) * (w - 1) / m; sheet([(q - .36, 3.75, .3), (q - .36, 3.1, 1.9), (q + .36, 3.1, 1.9), (q + .36, 3.75, .3)], plain(a if i % 2 else "f4eeff", .6)); sheet([(q - .36, 3.1, 1.9), (q - .36, 2.8, 1.9), (q + .36, 2.8, 1.9), (q + .36, 3.1, 1.9)], plain(a if i % 2 else "f4eeff", .6))
        line([(-w / 2 + .3, 4.55, .4), (w / 2 - .3, 4.55, .4)], .06, neon(h, 7))
def wallstuff(x, z, w, turn, high, seed):
    """Pipes, air conditioners and little balconies, so that the walls aren't bare."""
    r = random.Random(seed)
    with at(x, 0, z, turn):
        for i in range(int(w / 3)):
            q = r.uniform(-w / 2 + 1, w / 2 - 1); y = 16 + r.random() * max(1, min(14, high - 18)); box(q, y, .45, 1.1, .8, .8, plain("6a688c", .6), .06); cyl(q, y, .87, .3, .04, BLACK, turn=UP); ring(q, y, .9, .3, .03, STEEL, flat=False)
        for q in (-w / 2 + .5, w / 2 - .6): line([(q, 4.6, .25), (q, high - 1, .25)], .1, plain("3a3560", .5))
        for i in range(2): q = r.uniform(-w / 2 + 3, w / 2 - 3); line([(q - 1.4, 16, .5), (q + 1.4, 16, .5), (q + 1.4, high - 2, .5), (q - 1.4, high - 2, .5)], .035, STEEL, True); [line([(q - 1.4, 16 + 2.4 * k, .5), (q + 1.4, 16 + 2.4 * k, .5)], .03, STEEL) for k in range(int((high - 18) / 2.4))]
SIGNS = {"l": {23: ("KARAOKE", LIME, BUNGEE), -1: ("HOTEL", YEL, MONO), -26: ("OPEN 25 HRS", PINK, BUNGEE), -48: ("LUCK", ORG, BUNGEE), -72: ("NOODLES", CYAN, BUNGEE), 48: ("VERY GOOD FISH", CYAN, PACI), 72: ("NOODLES", ORG, BUNGEE), 94: ("LUCK", PINK, BUNGEE), -95: ("VERY GOOD FISH", LIME, PACI)},
         "r": {23: ("LUCK", YEL, BUNGEE), -2: ("NOODLES", PINK, BUNGEE), -24: ("VERY GOOD FISH", ORG, PACI), -48: ("KARAOKE", CYAN, BUNGEE), -73: ("HOTEL", LIME, MONO), 47: ("OPEN 25 HRS", LIME, BUNGEE), 72: ("HOTEL", CYAN, MONO), 96: ("KARAOKE", ORG, BUNGEE), -94: ("OPEN 25 HRS", YEL, BUNGEE)}}
BLOCKS = {"l": ((94, 24, 26), (72, 20, 22), (48, 28, 30), (23, 22, 38), (-1, 26, 44), (-26, 24, 26), (-48, 20, 22), (-72, 28, 30), (-95, 18, 38)), "r": ((96, 20, 38), (72, 28, 44), (47, 22, 26), (23, 26, 22), (-2, 24, 30), (-24, 20, 38), (-48, 28, 44), (-73, 22, 26), (-94, 20, 22))}
for side, s in (("l", -1), ("r", 1)):
    for i, (z, d, top) in enumerate(BLOCKS[side]):
        tower(s * 28, z, 14, d - .3, 4.6, top, W[(i + (s > 0)) % 4], (1.7, 2.1), trim=ALL[(i * 2 + (s > 0)) % 6], seed=i + 40 * (s > 0)); box(s * 28, 2.3, z, 13.6, 4.6, d - .3, plain("120c26", .6))
        t = 90 if s < 0 else -90; shop(s * 21.0, z, d - .3, t, ALL[(i + 3) % 6], "", i * 3 + (s > 0)); wallstuff(s * 21.0, z, d - .3, t, top, i * 5 + 90 * (s > 0))
        w, h, f = SIGNS[side][z]; y = {0: 8.6, 1: 11, 2: 13}[i % 3]; high = 2.5 if len(w) < 9 else 1.9
        neon_sign(w, s * 19.8, y, z, high, h, t, f, 7, ALL[(i + 1) % 6], wide=len(w) * high * {BUNGEE: .72, MONO: .75, PACI: .5}[f] + high)
        # A tall sign sticking out over the pavement, read from the top down.
        word = ("BAR", "GOLF", "SUSHI", "FUN", "SOCKS", "EELS", "TEA", "24H", "ZZZ")[(i * 2 + (s > 0) * 5) % 9]; c = ALL[(i * 5 + (s > 0) + 2) % 6]; zz = z - d * .36; n = len(word); ww = 1.5
        box(s * 19.7, 7.2 + n * .6, zz, ww + .3, n * 1.35 + .7, .4, plain("100a20", .3, 0, .6), .1)
        jp = {'BAR': '酒場', 'SUSHI': '寿司', 'FUN': '遊戯', 'EELS': '鰻', 'TEA': '茶', 'ZZZ': '睡眠'}.get(word)
        for face in (1, -1):
            with at(s * 19.7, 7.2 + n * .6, zz + face * .22, 0 if face > 0 else 180):
                if jp: kanji(jp, 0, (len(jp) - 1) * .78, .05, 1.45, neon(c, 6))
                else: [text(q, 0, (n - 1) / 2 * 1.32 - k * 1.32, .03, 1.35, neon(c, 4.5), deep=.02) for k, q in enumerate(word)]
                a, b = ww / 2, n * .675 + .2; line([(-a, -b, .04), (a, -b, .04), (a, b, .04), (-a, b, .04)], .05, neon(ALL[(i + 4) % 6], 8), True)
        line([(s * 21, 8 + n * .6, zz), (s * 20.3, 8 + n * .6, zz)], .06, STEEL)
# Tall ones further off, where the street ends, and the tunnel under them.
for x, z, w, top, m in ((-15, -100, 12, 46, 2), (15, -100, 12, 54, 0), (0, -112, 20, 78, 1), (-34, -130, 18, 90, 3), (30, -128, 18, 84, 2), (-52, -40, 20, 70, 1), (54, -30, 20, 76, 0), (-54, 10, 18, 86, 2), (-50, -84, 20, 62, 0), (52, -80, 20, 66, 3)): tower(x, z, w, w, 5, top, W[m], (1.6, 2.1), trim=ALL[abs(x) % 6])
box(0, 11, -97, 18.4, 12, 18, plain("1a1238", .6)); box(0, 2, -104, 18, 6, .5, plain("020106")); neon_sign("NO GOLF", 0, 7.2, -87.7, 2.4, YEL, 0, BUNGEE, 7, RED)
# ---- Things in the street
def taxi(x, z, h, sign, turn=0, lit=YEL, busy=False):
    """Nose towards +z before the turn."""
    with at(x, ROAD, z, turn):
        paint, dark = plain(h, .45, 0, 1.0), plain("080814", .06, 0, 1)
        prism([(-2.45, .42), (2.42, .42), (2.5, .62), (2.42, .98), (1.25, 1.12), (-2.3, 1.16), (-2.5, .95)], 2.05, paint, .12)
        prism([(1.2, 1.08), (.45, 1.72), (-1.15, 1.76), (-2.0, 1.1)], 1.78, dark, .1); prism([(.5, 1.66), (.38, 1.82), (-1.05, 1.85), (-1.25, 1.68)], 1.72, paint, .06)
        for s in (-1, 1):
            for zz in (1.5, -1.5):
                cyl(s * .93, .4, zz, .43, .3, RUBBER, turn=Matrix.Rotation(math.pi / 2, 4, "Y"), bevel=.06); cyl(s * 1.07, .4, zz, .25, .06, CHROME, turn=Matrix.Rotation(math.pi / 2, 4, "Y"), bevel=.02)
                line([(s * 1.05, .4 + .5 * math.sin(t), zz + .52 * math.cos(t)) for t in [math.pi * k / 14 for k in range(15)]], .05, BLACK)
            line([(s * 1.05, .68, 2.2), (s * 1.05, .68, -2.25)], .035, neon(lit, 3)); line([(s * .9, 1.12, -.3), (s * .86, 1.74, -.35)], .045, paint)
            box(s * .7, .8, 2.45, .5, .24, .14, neon("fff4d8", 14), .06); box(s * .72, .84, -2.47, .46, .2, .1, neon(RED, 9), .04); box(s * 1.12, 1.2, .85, .2, .16, .12, paint, .04)
            for k in range(8): box(s * 1.045, .86, -1.75 + k * .45, .02, .11, .22, plain("101010" if k % 2 else "ffffff", .4))
        box(0, .74, 2.5, .8, .2, .08, CHROME, .03); box(0, .52, 2.5, 1.9, .12, .12, CHROME, .05); box(0, .5, 2.55, .5, .16, .05, plain("f4f0d0", .4)); box(0, .55, -2.52, 1.9, .14, .1, CHROME, .05)
        box(0, 2.02, -.3, 1.5, .4, .42, neon("ffe9a0", 1.6) if not busy else neon("ff9ab0", 1.0), .1)
        for s in (0, 180):
            with at(0, 2.02, -.3, s): text(sign, 0, 0, .24, .36, plain("150a20", .5), deep=.01)
        lamp(.0, .3, 0, 25, lit, .6)
        for s in (-1, 1): panel(s * .7, .8, 2.7, (s * .9, 0, 9), .4, .3, 160, "fff0d0")
def signal(x, z, turn, go=True, cars=None):
    """The crossing light: a green golf flag to go, a red ball to wait. Lights for the cars face the cars."""
    with at(x, 0, z, turn):
        cyl(0, 1.9, 0, .11, 3.8, plain("2a2548", .3, .6)); cyl(0, .12, 0, .26, .24, plain("2a2548", .3, .6), bevel=.05); box(0, 4.4, 0, 1.35, 2.5, .5, plain("0d0a1a", .3, 0, .8), .12)
        for y, on, c in ((5.0, not go, RED), (3.8, go, LIME)):
            box(0, y, .24, 1.05, 1.05, .04, plain("050409", .2, 0, 1), .05); line([(-.55, y - .55, .27), (.55, y - .55, .27), (.55, y + .55, .27), (-.55, y + .55, .27)], .025, neon(WHITE, 2), True)
            m = neon(c, 9 if on else .06)
            if c == RED: ball(0, y, .28, (.3, .3, .05), m)
            else: line([(-.16, y - .36, .3), (-.16, y + .38, .3)], .045, m); sheet([(-.13, y + .4, .3), (.36, y + .2, .3), (-.13, y, .3)], m); line([(-.16 + .3 * math.cos(t), y - .36 + .08 * math.sin(t), .3) for t in [k * math.tau / 24 for k in range(24)]], .03, m, True)
        lamp(0, 4.2, 1.2, 60, LIME if go else RED, .4)
def carlight(x, z, turn, red=True):
    with at(x, 0, z, turn):
        cyl(0, 2.6, 0, .1, 5.2, plain("2a2548", .3, .6)); box(0, 5.0, .05, .8, 2.1, .5, plain("0d0a1a", .3, 0, .8), .12)
        for i, c in enumerate((RED, YEL, LIME)): ball(0, 5.65 - i * .64, .3, (.24, .24, .08), neon(c, 12 if (i == 0) == red and i != 1 else .08)); lathe([(.28, 0), (.27, .22)], BLACK, 0, 5.65 - i * .64, .3, 24, UP)
def umbrella(x, z, h, seed=0):
    r = random.Random(seed + 3)
    cyl(x, .5, z, .92, 1.0, plain(h, .35, 0, .5), 1.0, bevel=.1); ring(x, 1.0, z, .98, .05, neon(h, 4)); cyl(x, 2.2, z, .07, 3.6, plain("d8d0f0", .3, .8))
    n = 40; prof = [(0, 1.05), (.6, .92), (1.4, .62), (2.1, .25), (2.55, -.02)]
    lathe(prof, plain(h, .5, 0, 0, .15), x, 3.35, z, n, None, .03, 8); lathe([(2.5, .0), (2.62, -.3)], plain("fff4ff", .6), x, 3.35, z, n, None, .03, 8)
    ball(x, 4.45, z, .12, neon(YEL, 4)); ring(x, 3.32, z, 2.58, .035, neon(h, 6))
    for i in range(8): a = i * math.tau / 8; ball(x + 2.0 * math.cos(a), 3.1, z + 2.0 * math.sin(a), .1, neon("ffdf9a", 9))
    lamp(x, 2.9, z, 70, "ffc890", .5)
    for i in range(4): a = i * math.tau / 4 + .4; c = r.choice(("e0f4ff", "ffb0d0", "ffe08a")); cyl(x + .55 * math.cos(a), 1.08, z + .55 * math.sin(a), .17, .14, plain(c, .3, 0, .6), .22); ball(x + .55 * math.cos(a), 1.13, z + .55 * math.sin(a), (.18, .06, .18), plain("ffb45a", .4))
def stall(z, name, h):
    with at(-20.0, 0, z, 90):
        box(0, .8, 0, 5, 1.6, 1.8, plain("7a3a22", .6), .05); box(0, 1.66, .1, 5.3, .12, 2.1, plain("ffd9a8", .3, 0, .6), .04); [box(-2.2 + i * .63, .8, .92, .06, 1.4, .05, plain("4a2014", .6)) for i in range(8)]
        for x in (-2.5, 2.5): cyl(x, 2.6, .8, .06, 2.2, STEEL)
        for i in range(9): sheet([(-3 + i * .667, 4.2, -.9), (-3 + i * .667, 3.55, 1.7), (-2.333 + i * .667, 3.55, 1.7), (-2.333 + i * .667, 4.2, -.9)], plain(h if i % 2 else "fff4e8", .6)); sheet([(-3 + i * .667, 3.55, 1.7), (-2.67 + i * .667, 3.25, 1.7), (-2.333 + i * .667, 3.55, 1.7)], plain(h if i % 2 else "fff4e8", .6))
        neon_sign(name, 0, 2.95, 1.55, .62, YEL, 0, BUNGEE, 7, h); person(.3, .5, -.5, "ffffff", 0, "e8b090", "ffffff", 1.15); lamp(0, 3.1, .4, 130, "ffc080", .4)
        for i in range(5): cyl(-1.9 + i * .9, 1.86, .4, .3, .3, plain("c8ccd8", .2, 1), .34); [ball(-1.9 + i * .9 + .15 * math.cos(k * 2.1), 2.02, .4 + .15 * math.sin(k * 2.1), .12, plain("fff2dc" if "GOLF" in name else "ffb066", .4)) for k in range(3)]
def lanterns(x0, y0, z0, x1, y1, z1, n, sag=1.2, cols=(RED, YEL, PINK)):
    pts = [(x0 + (x1 - x0) * t, y0 + (y1 - y0) * t - sag * 4 * t * (1 - t), z0 + (z1 - z0) * t) for t in [i / 30 for i in range(31)]]; line(pts, .025, BLACK)
    for i in range(n):
        x, y, z = pts[round((i + .5) / n * 30)]; c = cols[i % len(cols)]; ball(x, y - .5, z, (.42, .36, .42), neon(c, 2.6)); cyl(x, y - .14, z, .16, .1, plain(YEL, .3, .8)); cyl(x, y - .86, z, .16, .1, plain(YEL, .3, .8)); line([(x, y - .9, z), (x, y - 1.3, z)], .03, plain(YEL, .4))
def bollard(x, z): cyl(x, ROAD + .55, z, .42, 1.1, plain(YEL, .3, 0, .8), .36, bevel=.08); ball(x, ROAD + 1.15, z, (.36, .2, .36), neon(YEL, 5)); ring(x, ROAD + .75, z, .42, .05, neon(WHITE, 4))
def hoarding(a, b, h, words):
    (x0, z0), (x1, z1) = a, b; w = math.hypot(x1 - x0, z1 - z0); turn = math.degrees(math.atan2(-(z1 - z0), x1 - x0))
    with at((x0 + x1) / 2, 0, (z0 + z1) / 2, turn):
        box(0, 1.5, 0, w, 3, .4, plain(h, .4, 0, .4), .06); n = int(w / 1.5)
        for s, t in ((.22, 0), (-.22, 180)):
            for i in range(n): sheet([(-w / 2 + i * w / n + .1, .12, s * 1.0), (-w / 2 + (i + .5) * w / n, .12, s), (-w / 2 + (i + 1) * w / n, .75, s), (-w / 2 + (i + .5) * w / n + .1, .75, s)], plain("14102c", .5))
            with at(0, 1.85, s, t): text(words, 0, 0, .02, min(1.0, w / len(words) * 1.25), plain("14102c", .5), deep=.02)
        for i in range(int(w / 2.2) + 1): ball(-w / 2 + .3 + i * 2.2, 3.12, 0, .13, neon("ffcf6a", 9))
hoarding((21, 24), (13, 15), ORG, "SHORTCUT CLOSED"); hoarding((-21, 21), (-13, 31), CYAN, "THIS WAY"); hoarding((-21, -41.5), (-11.4, -52), ORG, "NOT THIS WAY")
for i, (x, z, h) in enumerate(((-14.6, 9.5, PINK), (-17.8, 3, YEL), (-12.6, -5.5, CYAN), (-16.6, -11, ORG), (-12, -18.5, LIME), (-17.4, -23.5, PINK), (-13.6, -30.5, VIO))): umbrella(x, z, h, i)
stall(-9, "FISH BALLS", ORG); stall(-32, "GOLF BALLS", PINK)
[bollard(.7 if i % 2 == 0 else -.7, 10 - i * 7.333) for i in range(7) if SHOT != "market" or i > 4]
for x, z, c in ((-7.75, -3, "a85a30"), (-7.75, -25, "2a8a8a"), (7.75, 3, "6a48b0"), (7.75, -19, "a85a30")): taxi(x, z, c, "ZZZ", 0 if x < 0 else 180, VIO, True)
for z in ((5, -9, -23, -37) if SHOT != 'market' else (12, -12, -23, -34, -45)): lanterns(-20.5, 8.6, z, 20.5, 9.4, z - 3, 13, 1.7)
if SHOT == 'game': signal = carlight = lambda *a, **k: None   # the game has its own, that change
for s, z, t in ((1, 15.6, 180), (-1, 15.6, 60)): signal(s * 9.9, z, -52 if s > 0 else 62) if False else None
signal(9.9, 15.7, 38); signal(-10.2, 28.6, 90) if SHOT != "crossing" else None; signal(-10.0, 15.8, 58) if SHOT == "crossing" else None
carlight(-9.7, 14.6, 0); carlight(9.7, 29.4, 180) if SHOT != "crossing" else None; carlight(-9.7, -53, 0); carlight(9.7, -38.5, 180); signal(9.9, -53, 0)
if SHOT != "game": cyl(15.4, 2.75, -63, .01, .01, BLACK); box(15.4, 2.75, -63, 3.6, 5.5, 2.4, plain(CYAN, .3, 0, .8), .15); box(15.1, 3.4, -61.75, 2.5, 3, .06, neon("e8f8ff", 1.6))
None if SHOT == "game" else [flag(16.6, 0, -80.2), box(15, .02, -79, 12, .05, 14, plain("2f9a4c", .95))]
# The barriers along the kerb
for x, a, b in ((9.4, 88, 44), (-9.4, 88, 29.5), (9.4, -56, -86)):
    for y in (.5, .95): line([(x, y, a), (x, y, b)], .06, plain("b7a8ff", .25, .9))
    for i in range(int((a - b) / 2.2) + 1): cyl(x, .5, a - i * 2.2, .06, 1.0, plain("b7a8ff", .25, .9))

def dragon():
    """The parade: somebody's cloth dragon, borrowed for the evening."""
    f = lambda t: (.9 + 2.6 * math.sin(t * 1.0 + .2), ROAD + 2.9 + .8 * math.sin(t * 1.9 + 1), 1.5 - t * 3.0); n = 84
    for i in range(n):
        t = i * .118; x, y, z = f(t); x2, y2, z2 = f(t + .05); d = Vector((x2 - x, -(z2 - z), y2 - y)).to_track_quat("Z", "Y").to_matrix().to_4x4(); r = .82 * (1 - .55 * max(0, i / n - .72) / .28) * (1 + .06 * (i % 3 == 0)); c = (RED, "ff5a1a", YEL)[i % 3]
        ball(x, y, z, (r, r, .3) if False else (r * 1.0, r * 1.0, r * .62), plain(c, .35, .1, .6))
        if i % 3 == 0: ring_pts = [G(x, y, z) + (d @ Vector((r * 1.03 * math.cos(a), r * 1.03 * math.sin(a), 0))) for a in [k * math.tau / 28 for k in range(28)]]; line([(p.x, p.z, -p.y) for p in ring_pts], .045, neon(YEL, 3.5), True)
        if i % 2 == 0: prism([(-.35, 0), (.25, 0), (-.25, .75)], .1, neon(LIME if i % 4 else CYAN, 1.8), .03, x, y + r * .9, z)
        if i % 11 == 5: line([(x, y, z), (x, ROAD + 1.2, z)], .05, STEEL); person(x + .1, ROAD, z, (PINK, CYAN, LIME, VIO)[i // 11 % 4], 0, "e8b090", None, .92)
    x, y, z = f(-.1); gold = plain(YEL, .25, .7, .5); red = plain(RED, .3, 0, 1)
    with at(x + .1, y + .35, z + .7, 0, 6, size=1.5):
        ball(0, .1, 0, (1.05, .85, .95), red); ball(0, -.12, .85, (.72, .42, .72), red); ball(0, .12, 1.4, (.5, .26, .26), gold); ball(0, -.7, .62, (.62, .2, .7), plain("c8102a", .4)); box(0, -.45, .8, 1.0, .3, .9, plain("3a0410", .6), .1); ball(0, -.52, .95, (.32, .07, .75), plain(PINK, .3, 0, .6))
        for s in (-1, 1):
            ball(s * .5, .72, .55, .36, plain("ffffff", .1, 0, 1)); ball(s * .53, .74, .82, .17, plain("050508", .05, 0, 1)); ball(s * .58, .82, .95, .05, neon(WHITE, 6)); ring(s * .5, .72, .6, .39, .06, neon(YEL, 5), flat=False); ball(s * .2, .26, 1.6, .1, plain("5a0a14", .5))
            line([(s * .45, .95, -.1), (s * .8, 1.6, -.35), (s * .7, 2.0, -.9), (s * 1.05, 2.4, -1.1)], .11, gold, smooth=True); line([(s * .5, .0, 1.35), (s * 1.3, .1, 1.7), (s * 1.6, -.5, 1.5), (s * 2.0, -.35, 1.3)], .045, neon(YEL, 4), smooth=True)
            for k in range(4): prism([(-.08, 0), (.08, 0), (0, -.24)], .12, plain("fffaf0", .2), .02, s * (.2 + k * .13), -.32, 1.42 - k * .16)
            for k in range(6): a = -.9 + k * .42; ball(s * (1.0 + .28 * math.cos(a)), .3 + .75 * math.sin(a), -.35, (.38, .16, .12), neon((LIME, CYAN)[k % 2], 1.6), Matrix.Rotation(-s * a, 4, "Y") if s > 0 else Matrix.Rotation(a, 4, "Y"))
        for k in range(7): ball((k - 3) * .19, -.95, .95, (.09, .34, .09), plain("fff4e8", .6))
        lamp(0, 1.4, 2.4, 160, "ffd0a0", .6)

for i, z in enumerate((70, 44, 18, -8, -34, -60)): panel(0, 26, z, (0, 0, z), 16, 14, 1700, ("ff7ac8", "7ab8ff", "b08aff")[i % 3]); [panel(-s * 7, 12, z, (s * 21, 9, z), 14, 8, 950, ("ff7ac8", "7a9aff", "b08aff")[(i + s) % 3]) for s in (-1, 1)]
# ---- The cyberpunk of it all
WALLADS = {"l": {23: ("kevin", 13), -1: ("nan", 14), -26: ("eyes", 11), -48: ("buy", 10), -72: ("soup", 14)}, "r": {23: ("bank", 12), -2: ("caddy", 12), -24: ("sleep", 13), -48: ("watch", 15), -73: ("insure", 11)}}
for side, s in (("l", -1), ("r", 1)):
    for i, (z, d, top) in enumerate(BLOCKS[side]):
        if z > 40 or z < -80: continue
        name, w = WALLADS[side][z]; y = min(19.5, top - w * .3 - 1.2) + (1.5 if i % 2 else 0); t = 90 if s < 0 else -90; advert(name, s * 19.8, y, z + 1, w, t, ALL[(i * 2 + 1) % 6], 1.5); pipes(s * 20.9, z, t, d, top, i + 7 * (s > 0)); spire(s * 28, z, 10, top, ALL[(i * 3 + (s > 0)) % 6], i + 3)
        tall = TALL_ADS[(i + 2 * (s > 0)) % 5]
        with at(s * 18.7, 13.2, z - d * .46, 0): advert(tall, 0, 0, 0, 2.9, 0, ALL[i % 6], 1.8, light=False); line([(s * 2.2, 2.4, -.1), (0, 2.4, -.1)], .09, STEEL); line([(s * 2.2, -2, -.1), (0, -2, -.1)], .09, STEEL)
for z, y, h in ((-20, 31, CYAN), (-62, 27, PINK)): bridge((-22, y, z), (22, y + 1.5, z - 5), 3.4, 2.8, h)
for z in (0, -12, -28, -44, -60): cables((-21, 12 + (z % 5), z), (21, 14 + (z % 4), z - 6), 4, 1.6, int(z) + 90)
for i, (a, b) in enumerate((((-5, 25, -100), (-4, 27, -8)), ((5, 28, -4), (4, 23, -100)), ((-70, 36, -50), (70, 40, -62)), ((70, 47, -30), (-70, 44, -36)))): lane(a, b, 13, i, 1.0 if i > 1 else .6)
for z in (-30, -52, -76, -99): haze(0, 9, z, 110, 60, ("c030c0", "1890d0", "d03090", "2070e0")[int(-z) // 23 % 4], .34)
for x, z, w in ((-17, 7, 5), (13, 9, 6), (-13, -17, 6)): haze(x, 1.1, z, w, 3.2, "a0b8ff", .22)
holo_koi(3, 17, -30, 1.7, 28, ORG); holo_golfer(2, 1, -74, 3.3, 14, CYAN)
rain(((-22, 12), (0, 18), (-46, 20 if SHOT == 'crossing' else 8)), 5200)
if SHOT == "crossing":
    taxi(3.9, 11.6, "c832c8", "BUSY", 0, PINK, True); taxi(3.9, 4.6, "c832c8", "BUSY", 0, PINK, True); taxi(-3.9, 5, "2f4cff", "NOPE", 180, CYAN); taxi(-3.9, -10, ORG, "TAXI", 180); taxi(3.9, -16, "c832c8", "BUSY", 0, PINK, True)
    flyer(1.5, 9.0, 4.5, 28, ORG, "TAXI"); flyer(9, 13.5, -14, -152, "2f4cff", "NOPE"); drone(-1.0, 5.6, 17, "watch", LIME, 40)
    golfball(12.9, 0, 24.6, WHITE, .34); golfball(-1.8, ROAD, 21.4, "ff7ab8", .34); umbrella_person(-11.8, 0, 25.5, "2f6cff", 100, PINK, 1.3); umbrella_person(-13, 0, 17.6, "c03a8a", 80, CYAN, 1.3); umbrella_person(-12.6, 0, 13.8, "3aa85a", 120, YEL, 1.3)
    shoot((17.4, 2.2, 30.6), (-6.6, 7.4, 10.0), 18.5, ("08081c", "7a1a8a"), .5, exposure=.3)
if SHOT == "market":
    dragon(); taxi(-3.9, -37, ORG, "TAXI", 180); taxi(4.4, -34, "c832c8", "BUSY", 0, PINK, True); flyer(-2, 9.5, -16, 12, ORG, "TAXI"); flyer(6, 14, -34, 190, "2f4cff", "NOPE"); drone(-6.0, 5.4, 3.6, "insure", ORG, -14)
    golfball(-10.9, 0, 8.6, WHITE, .3); golfball(-15.4, 0, 6.2, "8fe8ff", .3)
    for i, (x, z, h, t) in enumerate(((-18.4, -4.4, "2f6cff", 150), (-14.4, -8.4, "3aa85a", 200), (-10.4, 1.4, ORG, 90), (-10.6, -1.0, VIO, 90), (-10.3, -10.4, "2a9ac0", 90), (-10.5, -13, "c0a020", 90))): (umbrella_person(x, 0, z, h, t, ALL[i], 1.05) if i % 2 == 0 else person(x, 0, z, h, t))
    shoot((-11.9, 2.3, 14.0), (-4.0, 5.2, -8), 19, ("08081c", "7a1a8a"), .5, exposure=.3)
