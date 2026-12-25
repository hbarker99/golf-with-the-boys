"""What the rides between the holes are made of. Built by to_game.py, which cuts it up by PARTS. Used by neon_ride.gd."""
from kit import *
import cyber
from cyber import ad_look, WIDE_ADS
PARTS = {}; BRIGHT = 1.3
def part(name, *lamps):
    """`lamps` are (x, y, z, watts, colour)."""
    x = len(PARTS) * 60; PARTS[name] = x
    for a, b, c, w, h in lamps or ((-7, 7, 9, 4500, "fff0e8"), (8, 3, 9, 3000, "d8e8ff"), (0, 12, 2, 2500, "fff0e0")): lamp(x + a, b, c, w, h, 1.5)
    return at(x, 0, 0)
r = random.Random(4)
# ---- The coin chute: eight metres of shaft, from y = 0 up
def chute(h1, h2, signs):
    for s in range(4):
        with at(0, 0, 0, s * 90):
            for i in range(3):
                for j in range(3): box((i - 1) * 2.45, 1.33 + j * 2.667, -3.75, 2.38, 2.58, .2, plain(("3a2a72", "2c2060", "46307e")[(i * 2 + j + s) % 3], .35, .0, .5), .05); [ball((i - 1) * 2.45 + a * 1.05, 1.33 + j * 2.667 + b * 1.15, -3.64, .06, STEEL) for a in (-1, 1) for b in (-1, 1)]
            for y, h in ((2, h1), (6, h2)): line([(-3.55, y, -3.5), (3.55, y, -3.5)], .11, neon(h, 7)); box(0, y, -3.62, 7.2, .5, .12, STEEL, .03)
            line([(-3.45, 0, -3.45), (-3.45, 8, -3.45)], .16, plain("8a94b8", .2, 1)); line([(3.2, 0, -3.55), (3.2, 8, -3.55)], .07, plain("c02860", .4))
            for y in (.7, 4.0): [line([(k * .8 - .4, y + .9, -3.6), (k * .8, y + .45, -3.6), (k * .8 + .4, y + .9, -3.6)], .05, neon(YEL, 5)) for k in (0,)]
            w = signs[s % len(signs)]
            if w in cyber.ADS_ALL: screen(0, 4.0, -3.58, 3.4, 3.4 * 9 / 16, ad_look(w, 1.2))
            elif w: box(0, 4.0, -3.6, 3.7, 1.5, .1, plain("0c0a1a", .4), .04); [text(q, 0, 4.0 + (.33 if n == 0 else -.33) * (len(w.split("|")) > 1), -3.53, .5, neon(h1, 4), PRESS, deep=.02) for n, q in enumerate(w.split("|"))]
cyber.ADS_ALL = cyber.WIDE_ADS + cyber.TALL_ADS
IN = [(0, 4, 0, 900, "ffe8d8"), (0, .5, 0, 350, PINK), (0, 7.5, 0, 350, CYAN)]
with part("chute1", *IN): chute(PINK, CYAN, ("NO COINS|PAST HERE", "bank", None, "watch"))
with part("chute2", *IN): chute(YEL, LIME, ("buy", None, "KEEP|FALLING", "insure"))
with part("chute3", *IN): chute(VIO, ORG, (None, "1 BALL|1 GO", "kevin", "NEARLY|THERE"))
with part("coin"):       # one metre across, its faces up and down
    gold = neon("ffd23a", 2.4); cyl(0, 0, 0, .44, .08, neon("f0a010", 2.0), n=20); ring(0, 0, 0, .46, .06, gold)
    for s in (0, 180):
        with at(0, 0, 0, 0, 0, s): box(0, .045, 0, .1, .03, .44, gold, .0); box(-.07, .045, -.15, .1, .03, .1, gold, .0); box(0, .045, .22, .3, .03, .08, gold, .0)
# ---- The drain: a metre and a half of brick pipe, along z
def pipe(hoop=None, sign=None):
    for i in range(20):
        a, b = i * math.tau / 20, (i + 1) * math.tau / 20; sheet([(2.34 * math.cos(q), 2.34 * math.sin(q), z) for q, z in ((a, -.82), (b, -.82), (b, .82), (a, .82))], plain("0a0c16", .8))
    for j in range(3):
        for i in range(20):
            a = (i + .5 * (j % 2)) * math.tau / 20; c = r.choice(("1f6a78", "1a5468", "2a5a8a", "3a3f86", "1f7a6a")) if math.sin(a) < .75 else r.choice(("2a7a3a", "3a8a2a"))
            with at(0, 0, (j - 1) * .5, 0, 0, math.degrees(a)): box(2.2, 0, 0, .3, .64, .46, plain(c, .22, 0, 1), .04)
    box(0, -1.93, 0, 1.5, .1, 1.62, plain("5ad82a", .1, 0, 1), .0)
    if hoop: ring(0, 0, 0, 2.02, .09, neon(hoop, 8), flat=False)
    if sign: box(0, 1.45, 0, 2.3, .62, .1, plain("0c0a1a", .4), .04); [text(q, 0, 1.45 + (.13 if n == 0 else -.14), .07, .14 if n else .2, neon(LIME if n else YEL, 4), PRESS, deep=.01) for n, q in enumerate(sign)]; [line([(s * .9, 1.75, 0), (s * .9, 2.1, 0)], .03, STEEL) for s in (-1, 1)]
TUBE = [(0, .6, 0, 260, "e0fff0"), (0, .8, 2.5, 160, "a0e8ff"), (0, .8, -2.5, 160, "ffb0e0")]
with part("pipe", *TUBE): pipe()
for n, h in (("pipe-pink", PINK), ("pipe-cyan", CYAN), ("pipe-yellow", YEL)):
    with part(n, *TUBE): pipe(h)
with part("pipe-sign", *TUBE): pipe(None, ("SEWER PRO-AM", "14TH GREEN AHEAD"))
with part("pipe-rat", *TUBE):      # a spectator
    pipe()
    with at(-1.25, -1.35, 0, 35): ball(0, .28, 0, (.24, .32, .24), plain("8a7a9a", .8)); ball(0, .68, .08, (.18, .17, .22), plain("8a7a9a", .8)); ball(0, .66, .32, .05, plain(PINK, .4)); [ball(s * .15, .84, .02, .1, plain("ff9ac0", .6)) for s in (-1, 1)]; [ball(s * .08, .74, .24, .035, neon(WHITE, 5)) for s in (-1, 1)]; line([(.3, .1, .1), (.3, 1.0, .1)], .02, STEEL); sheet([(.3, 1.0, .1), (.72, .87, .1), (.3, .74, .1)], neon(LIME, 3)); ball(0, .84, .06, (.17, .08, .19), plain(RED, .5))
# ---- The glass lift, five metres square, its floor at 0. In front (-z) is the way you look
with part("cabin", (0, 3.6, 0, 380, "ffe6d0"), (0, 9, 6, 1200, CYAN), (-8, 2, 6, 700, PINK), (8, 2, -6, 700, "b0d8ff")):
    box(0, -.12, 0, 5.1, .2, 5.1, STEEL, .05); [box((i - 2) * .96, -.01, (j - 2) * .96, .93, .03, .93, plain(("2a2048", "3a2c66")[(i + j) % 2], .2, 0, 1), .01) for i in range(5) for j in range(5)]
    box(0, 4.5, 0, 5.1, .22, 5.1, plain("241a48", .3, .3), .05); [box((i - .5) * 2.2, 4.37, (j - .5) * 2.2, 1.7, .05, 1.7, neon("ffe8c8", 1.6), .03) for i in range(2) for j in range(2)]
    for x in (-1, 1):
        for z in (-1, 1): box(x * 2.45, 2.2, z * 2.45, .16, 4.4, .16, plain("8a94b8", .2, 1), .03); line([(x * 2.55, .1, z * 2.55), (x * 2.55, 4.4, z * 2.55)], .045, neon(CYAN, 8))
        line([(x * 2.3, 1.05, -2.2), (x * 2.3, 1.05, 2.2)], .05, plain("ffbe2a", .2, 1)); sheet([(x * 2.45, 0, -2.4), (x * 2.45, 4.4, -2.4), (x * 2.45, 4.4, 2.4), (x * 2.45, 0, 2.4)], glass("e8f6ff"))
    for z in (-1, 1): sheet([(-2.4, 0, z * 2.45), (2.4, 0, z * 2.45), (2.4, 4.4, z * 2.45), (-2.4, 4.4, z * 2.45)], glass("e8f6ff"))
    line([(-2.2, 1.05, -2.3), (2.2, 1.05, -2.3)], .05, plain("ffbe2a", .2, 1))
    box(0, 3.95, -2.3, 3.2, .62, .1, plain("0c0a1a", .4), .04); text("GOING UP", 0, 3.95, -2.23, .32, neon(LIME, 5), PRESS, deep=.02); [line([(s * 1.85 - .16, 3.85, -2.24), (s * 1.85, 4.05, -2.24), (s * 1.85 + .16, 3.85, -2.24)], .035, neon(ORG, 7)) for s in (-1, 1)]
    with at(2.28, 0, -1.55, -90):        # The buttons
        box(0, 1.95, 0, .95, 1.9, .1, STEEL, .04)
        for i, q in enumerate(("ROOF", "SPA", "SOUP", "MUM", "EXIT?")): y = 2.65 - i * .33; cyl(-.32, y, .08, .09, .05, neon(LIME if i == 0 else "ffd8a0", 5 if i == 0 else 1.7), turn=UP); text(q, .14, y, .07, .12, plain("1a1030", .4), PRESS, deep=.005)
    for x in (-1.2, 1.2): line([(x, 4.6, 0), (x, 30, 0)], .05, plain("8a94b8", .2, 1))
    box(0, 4.8, 0, 3.0, .4, .5, plain("ffbe2a", .3, .5), .05)
# ---- Bits of the arcade's window
for n, pts in (("shard1", ((-.5, -.4), (.55, -.2), (.1, .5))), ("shard2", ((-.6, .1), (-.1, -.45), (.5, .3))), ("shard3", ((-.35, -.5), (.3, -.35), (.45, .4), (-.2, .3)))):
    with part(n): sheet([(x, y, 0) for x, y in pts], glass("e8f6ff")); line([(x, y, 0) for x, y in pts], .012, neon("6ab8f0", 1.8), True)
# ---- Words
def big(q, size, h, h2, face=BUNGEE, y=0): text(q, 0, y, 0, size, neon(h, 4), face, deep=.12); text(q, .06, y - .07, -.16, size, neon(h2, 1.8), face, deep=.05)
with part("jackpot"): big("JACKPOT!", 2.8, YEL, PINK); [ball((k - 8) * 1.0, s * 1.75, 0, .13, neon(WHITE if k % 2 else YEL, 9)) for k in range(17) for s in (-1, 1)]
for n, q in (("ready1", "PLAYER READY"), ("ready2", "PLAYERS READY")):
    with part(n): big(q, 1.0, LIME, "0a7a4a", PRESS)
# ---- The high score board, its feet at 0
def frame(w=22.0, h=13.5, y0=.65):
    box(0, y0 + h / 2, -.1, w, h, .5, plain("0a0720", .4), .05); C = (RED, ORG, YEL, LIME, CYAN, VIO, PINK)
    n = round(w / 1.1); m = round(h / 1.1)
    for i in range(n + 2):
        for y in (y0 - .3, y0 + h + .3): box((i - (n + 1) / 2) * w / n, y, 0, 1.04, 1.04, 1.1, neon(C[i % 7], 1.7), .08)
    for j in range(m):
        for s in (-1, 1): box(s * (w / 2 + .52), y0 + (j + .5) * h / m, 0, 1.04, h / m * .95, 1.1, neon(C[j % 7], 1.7), .08)
    for k in range(27): box(0, y0 + .25 + k * .5, .17, w - .6, .05, .02, neon("1c1250", 1.7))
    for s in (-1, 1): box(s * 7, y0 - 1.6, -.1, 1.4, 2.2, 1.0, plain("2a1a60", .3, .3), .08)
with part("board"): frame()
with part("word-scores"): big("HIGH SCORES", 1.7, YEL, RED, PRESS); [box(s * 10.0 + (k - 1) * .0, 0, 0, .1, .1, .1, neon(WHITE, 1)) for s in (-1, 1) for k in (0,)] if False else None
with part("word-over"): big("GAME OVER", 2.0, RED, VIO, PRESS); text("CONTINUE?", 0, -4.2, 0, 1.0, neon(CYAN, 4), PRESS, deep=.06); text("NO COINS LEFT", 0, -6.0, 0, .9, neon(YEL, 4), PRESS, deep=.06); text("(SAME AS EVER)", 0, -7.6, 0, .6, neon(PINK, 3), PRESS, deep=.06)
with part("ticket"):       # 4.6 by 1.9, its middle at 0
    t = plain("ffb84a", .5); box(0, 0, 0, 4.4, 1.9, .06, t, .0); [box(s * 2.26, (k - 3) * .27, 0, .14, .15, .06, t, .0) for s in (-1, 1) for k in range(7)]; ink = plain("9a1240", .5)
    for z, turn in ((.034, 0), (-.034, 180)):
        with at(0, 0, 0, turn): text("1 TICKET", .25, .42, .034, .42, ink, PRESS, deep=.004); text("CERTIFICATE OF ATTENDANCE", .25, -.12, .034, .155, ink, PRESS, deep=.004); text("redeemable for nothing", .25, -.5, .034, .3, ink, PACI, deep=.004); line([(-1.72, -.85, .034), (-1.72, .85, .034)], .012, ink); [box(-1.98, -.7 + k * .1, .036, .3, .03 + .03 * ((k * 5) % 3), .004, ink, .0) for k in range(15)]
with part("teddy", (-6, 8, 9, 5000, "fff0e0"), (8, 4, 8, 2200, "ffb0d8"), (0, 9, -6, 1500, CYAN)):
    f = plain("d8924a", .9); pale = plain("ffe0b0", .9); e = plain("120a10", .1, 0, 1)
    ball(0, 1.5, 0, (1.5, 1.55, 1.35), f); ball(0, 1.45, .55, (1.05, 1.1, .95), pale); ball(0, 3.6, 0, (1.2, 1.1, 1.08), f)
    for s in (-1, 1): ball(s * .92, 4.45, 0, (.46, .46, .3), f); ball(s * .92, 4.42, .2, (.27, .27, .16), pale); ball(s * 1.5, 2.0, .5, (.48, .85, .5), f, Matrix.Rotation(s * .7, 4, "Y")); ball(s * .95, .5, 1.25, (.6, .62, .75), f); ball(s * .98, .55, 1.86, (.4, .42, .16), pale); ball(s * .42, 3.9, .93, .14, e); ball(s * .42 + .05, 3.96, 1.05, .04, neon(WHITE, 6)); ball(s * .42, 2.62, 1.05, (.42, .26, .16), plain(RED, .4))
    ball(0, 3.35, .92, (.5, .4, .4), pale); ball(0, 3.52, 1.3, (.17, .12, .1), e); line([(-.2, 3.24, 1.27), (0, 3.15, 1.31), (.2, 3.24, 1.27)], .035, e); ball(0, 2.62, 1.12, .15, plain(RED, .4))
    with at(0, 1.55, 1.62, 0, -14): cyl(0, 0, 0, .52, .1, plain("ffbe2a", .2, 1), turn=UP); text("1ST", 0, 0, .08, .36, plain("8a1a10", .4), deep=.02); [sheet([(s * .12, .4, -.02), (s * .42, .4, -.02), (s * .62, 1.05, -.12), (s * .32, 1.05, -.12)], plain("e02a50", .5)) for s in (-1, 1)]
