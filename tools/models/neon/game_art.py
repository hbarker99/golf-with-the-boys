"""Neon hole 6, inside the game. Shots: boss, invaders."""
from kit import *
def candy(h, glow=.45): return mat(f"candy-{h}-{glow}", Base_Color=lin(h), Roughness=.22, Coat_Weight=1.0, Coat_Roughness=.05, Emission_Color=lin(h), Emission_Strength=glow)
def cube(x, y, z, s, m, d=None): box(x, y, z, s * .95, s * .95, (d or s) * .95, m, s * .07)
def grid(name, a, joint, glow): return paving(name, a, a, joint, (2, 2), .95, 0, bump=.25, gap=.03, glow=glow)
F1, F2, F3 = grid("g1", "04140c", "1fd06a", 1.6), grid("g2", "040a1c", "2f8cff", 1.8), grid("g3", "16041c", "e03ad0", 1.8)
for x, z, w, d, m in ((0, 19.5, 84, 13, F1), (0, 6, 90, 14, F2), (-20.5, -7.5, 43, 13, F3), (12, -8.75, 22, 10.5, F3), (27.5, -7.5, 9, 13, F3), (34, -5.25, 4, 8.5, F3), (39, -7.5, 6, 13, F3), (34, -13.75, 4, .5, F3)): box(x, -.5, z, w, 1, d, m)
def wall(x, z, w, d, h, high=1.6, step=2.0, base=0):
    """A wall made of blocks, like everything else."""
    nx, nz, ny = max(1, round(w / step)), max(1, round(d / step)), max(1, round(high / step)); m, m2 = candy(h, .35), candy(h, .7)
    for i in range(nx):
        for k in range(nz):
            for j in range(ny): box(x - w / 2 + (i + .5) * w / nx, base + (j + .5) * high / ny, z - d / 2 + (k + .5) * d / nz, w / nx * .96, high / ny * .96, d / nz * .96, m if (i + j + k) % 5 else m2, .07)
for x, z, w, d in ((-27.5, 26.5, 31, 1), (33.5, 26.5, 19, 1), (-42.5, 17, 1, 18), (-42.5, -6, 1, 16), (42.5, 17, 1, 18), *(((42.5, -6, 1, 16),) if SHOT != 'mouth' else ((42.5, -.5, 1, 5), (42.5, -13, 1, 2))), (0, -14.5, 86, 1)): wall(x, z, w, d, VIO, 1.6, 1.6)
def piece(cells, h, x, z, s=2.0): [cube(x + i * s, .9, z + k * s, s, candy(h, .5)) for i, k in cells]
piece(((-1, 0), (0, 0), (1, 0), (0, 1), (0, 2)), VIO, -25, 15); piece(((0, 0), (0, 1), (0, 2), (-1, 2)), CYAN, -12, 21); piece(((0, 0), (0, 1), (1, 1), (1, 2)), LIME, 4, 18); piece(((0, 0), (0, 1), (0, 2), (0, 3)), ORG, 26, 14.6); piece(((0, 0), (0, 1), (0, 2), (1, -1)), YEL, 24, -12.6 + 1.4) if SHOT != "mouth" else None
def bricks(x0, z, n, cols, gone):
    for i in range(n):
        for j in range(2):
            if (i, j) in gone or (i, "all") in gone: continue
            q = x0 + (i - (n - 1) / 2) * 2; gold = (z > 5 and (q < -9 or q > 25)) or (z < 5 and (q < -27 or q > -11 and False)); c = "8a86c8" if gold else cols[(i + j) % 2]; box(q + (.0 if j else 0), .42 + j * .82, z, 1.93, .78, .96, candy(c, .5 if not gold else .15), .09)
SHARDS = random.Random(3)
def shards(x, z, cols, n=26, y=1.4, wide=2.2, r=.34):
    for i in range(n): s = SHARDS.uniform(.1, r); box(x + SHARDS.gauss(0, wide), y + SHARDS.uniform(-1.2, 2.2), z + SHARDS.gauss(0, wide * .8), s, s, s, candy(SHARDS.choice(cols), 1.2), s * .1, SHARDS.uniform(0, 90), SHARDS.uniform(0, 90), SHARDS.uniform(0, 90))
bricks(-5, 13, 37, ("ff2d8a", "ff7a1a"), set()); wall(-37, -1, 10, 2, "8a86c8", 1.6)
B2 = {"mouth": set(), "boss": {(q, "all") for q in (15, 16)} | {(14, 1), (17, 1), (18, 1)}, "invaders": set()}[SHOT]; bricks(9, -1, 33, (CYAN, "8a4dff"), B2)
SHAPES = [["..#..#..", ".######.", "##.##.##", "########", ".#.##.#.", "#......#"], [".#....#.", "..####..", ".######.", "##.##.##", "########", "#.#..#.#"]]
def invader(x, z, h, kind, turn=90, s=.42, y=0):
    with at(x, y, z, turn): [cube((c - 3.5) * s, (5.6 - r) * s, 0, s, candy(h, .9), s * 2.4) for r in range(6) for c in range(8) if SHAPES[kind][r][c] == "#"]
    lamp(x + 1.2, 2.2, z, 45, h, .5)
LOOKS = ["...##......##...", "....##....##....", "...##########...", "..############..", ".###WW####WW###.", ".###WK####KW###.", "################", "##.##########.##", "##.#..RRRR..#.##", "...##RRRRRR##...", "..###......###..", ".##..........##."]
def boss(x, z, hit=()):
    c = .85; red, deep = candy("ff2438", .38), candy("ff5a4a", .75); m = {"W": neon("ffffff", 2.6), "K": plain("08080c", .1, 0, 1), "R": candy("5a0010", .3)}
    with at(x, 0, z):
        for r, row in enumerate(LOOKS):
            for k, q in enumerate(row):
                if q == "." or (r, k) in hit: continue
                d = 3.4 if q != "R" else 2.2; box((k - 7.5) * c, (11.5 - r) * c, 0, c * .95, c * .95, d, m.get(q) or (red if (r * 7 + k * 3) % 11 else deep), .07)
        for i in range(6): box((i - 2.5) * 1.6, 12.4, 0, 1.4, .7, .4, neon(LIME, 3.4) if i < 4 else plain("2a1018", .4), .06)
        line([(-5.1, 11.9, .1), (5.1, 11.9, .1), (5.1, 12.9, .1), (-5.1, 12.9, .1)], .05, neon(WHITE, 4), True); lamp(0, 2.6, 4, 420, "ff4a3a", 1.5); lamp(0, 9, 5, 300, "ff8a9a", 1.5)
def throw(x, z, y=1.05): cube(x, y, z, 1.9, candy(ORG, 1.0)); lamp(x, y + 1.5, z + 1.4, 60, ORG, .5); [box(x, y + .1 * k, z - 1.6 - k * 1.1, 1.3 - k * .3, 1.3 - k * .3, .12, neon(ORG, 2.5 - k * .7), .04) for k in range(3)]
def belt(x, z, w, d, h, way):
    box(x, .03, z, w, .06, d, plain("08060f", .2, 0, 1)); [line([(x - w / 2, .08, z + s * d / 2), (x + w / 2, .08, z + s * d / 2)], .07, neon(h, 7)) for s in (-1, 1)]
    for i in range(int(w / 2.4)): q = x - w / 2 + 1.2 + i * 2.4; line([(q - way * .5, .1, z - d * .28), (q + way * .3, .1, z), (q - way * .5, .1, z + d * .28)], .09, neon(h, 6))
belt(7, 24, 34, 3.6, LIME, 1); belt(8, 16.4, 28, 4, RED, -1)
for s in ((-1, 1) if SHOT != "mouth" else (-1,)):   # off one side of the screen, back on at the other
    for k in range(9): box(s * 42.6, .3 + k * .6, 2.2, .6, .5, .6, candy(LIME, 1.6), .05); box(s * 42.6, .3 + k * .6, 7.8, .6, .5, .6, candy(LIME, 1.6), .05)
    for k in range(9): box(s * 42.6, 5.5, 2.6 + k * .6, .6, .5, .5, candy(LIME, 1.6), .05)
    sheet([(s * 42.8, 0, 2.2), (s * 42.8, 5.3, 2.2), (s * 42.8, 5.3, 7.8), (s * 42.8, 0, 7.8)], neon("30ff80", .2))
if SHOT == 'mouth': cyl = lambda *a, **k: None
cyl(31, 1.1, -5.4, 1.35, 2.2, candy("2fc85a", .3), bevel=.05); cyl(31, 2.2, -5.4, 1.6, .7, candy("2fc85a", .3), bevel=.08); cyl(31, 2.56, -5.4, 1.2, .04, plain("020403"))
for i in range(4 if SHOT != 'mouth' else 0): cube(29.5 + i * .55, 3.6 + .35 * abs(i - 1.5), -5.4, .5, neon(YEL, 2.4))
if SHOT != "mouth": flag(34, .02, -11.5, 5.2, LIME); lamp(34, 3, -9, 120, LIME, 1)
def coin(x, y, z, turn=0):
    with at(x, y, z, turn): cyl(0, 0, 0, .62, .16, candy(YEL, .55), turn=UP, bevel=.04); box(0, 0, .1, .16, .62, .06, neon(ORG, 2), .02)
def pixels(rows, x, y, z, s, h, turn=0, glow=2.0):
    with at(x, y, z, turn): [box((k - len(row) / 2 + .5) * s, (len(rows) / 2 - r) * s, 0, s * .96, s * .96, s * .8, neon(h, glow)) for r, row in enumerate(rows) for k, q in enumerate(row) if q == "#"]
# Beyond the walls: a pixel night, with a sun that is mostly stripes
rr = random.Random(12)
def backdrop(turn, x, z):
    with at(x, 0, z, turn):
        for i in range(110): s = rr.choice((.35, .35, .6)); box(rr.uniform(-130, 130), rr.uniform(6, 72), rr.uniform(-22, -4), s, s, s, neon(rr.choice(("ffffff", "ffc8f0", "a8e0ff", YEL)), 4))
        for i in range(46): w = 5.6; x_ = -128 + i * w; h_ = 4 + 2 * int(3.5 * abs(math.sin(i * .9)) + 3 * abs(math.sin(i * .37 + 1))); box(x_, h_ / 2 - 2, -16, w * .98, h_, 5, plain("1a0c44", .5)); line([(x_ - w / 2, h_ - 2, -13.4), (x_ + w / 2, h_ - 2, -13.4)], .12, neon(VIO, 5)); [box(x_ + rr.uniform(-2, 2), rr.uniform(0, max(1, h_ - 3)), -13.4, .7, .7, .1, neon(rr.choice((PINK, CYAN, YEL)), 2)) for k in range(2)]
def sun(x, y, z, r, turn=0):
    with at(x, y, z, turn):
        n = 26
        for j in range(n):
            y_ = (j - n / 2 + .5) * 2 * r / n
            if y_ < 0 and j % 3 == 0: continue
            w = 2 * round(math.sqrt(max(0, r * r - y_ * y_)) / (2 * r / n)) * 2 * r / n / 1; t = j / n; c = ("ff2f8a", "ff4f7a", "ff7a5a", "ffa040", "ffc83a")[min(4, int(t * 5))]; box(0, y_, 0, w, 2 * r / n * .92, .5, neon(c, 1.7))
box(0, -3, 0, 400, .5, 400, grid("void", "030108", "4a1a9a", 1.0))
for x, z, c in ((-20, 6, "7ab0ff"), (20, 6, "b08aff"), (12, -4, "ff8ac8"), (-20, -8, "ff8ac8"), (34, -8, "c0ffd0")): panel(x, 26, z, (x, 0, z), 26, 14, 3800, c)
if SHOT == "boss": text("HIGH SCORE: NOT YOU", 13.4, 18.4, -17, 1.75, neon(YEL, 4), PRESS, deep=.3); text("GAME OVER", 43.8, 6.5, -8, 1.8, neon(RED, 5), PRESS, deep=.3, turn=-90)
if SHOT == "boss":
    backdrop(0, 0, -44); sun(-8, 17, -66, 19); boss(12, -12.3, {(2, 12), (3, 13), (3, 12), (4, 14), (7, 15), (6, 15), (6, 14)}); shards(17.6, -9.6, (RED, "ff5a4a", YEL), 24, 6.5, 1.1, .7)
    throw(7, -5.6); throw(12.4, -8.2, 1.3); shards(8.0, -.4, (CYAN, "8a4dff", "ffffff"), 34, 1.3, 1.6); golfball(8.2, .5, 2.0, WHITE, .42); golfball(3.4, 0, 3.0, "ff7ab8", .36); [coin(20 + i * 1.7, 1.4, -6.4, 20 + i * 24) for i in range(4)]
    shoot((5.6, 3.4, 10.2), (14.8, 6.9, -12), 20, ("060218", "2a0c5a"), .5, .25)
if SHOT == "mouth":
    # The end of lane three. The wall is gone, there is a ramp made of blocks, and he's hungry.
    backdrop(-90, 108, 0); boss(12, -12.3); w = 6.0; n = 9
    for i in range(n):
        x = 31 + i * 1.5; y = .1 + 3.9 * (i / (n - 1)) ** 1.7; [box(x, y / 2, -7.5 + (k - 1.5) * w / 4, 1.46, y + .1, w / 4 * .97, candy((PINK, ORG, YEL, LIME, CYAN, VIO)[(i + 0) % 6], .4 if (i + k) % 4 else .8), .06) for k in range(4)]
        for s in (-1, 1): box(x, y + .35, -7.5 + s * (w / 2 + .25), 1.46, .8, .46, candy(WHITE if i % 2 else RED, .7), .06)
    for i in range(3): x = 33.4 + i * 3.4; k = (x - 31) / 12; y = .32 + 3.9 * max(0, k) ** 1.7; sl = 3.9 * 1.7 * max(.01, k) ** .7 / 12; line([(x - .9, y - .9 * sl, -9.4), (x + .5, y + .5 * sl, -7.5), (x - .9, y - .9 * sl, -5.6)], .16, neon(WHITE, 8))
    kid(74, 17.6, -7.5, -90, 1.75, -6, wide=True); lamp(58.4, 12.5, -7.5, 1500, "ffb090", 1); panel(46, 26, 8, (72, 16, -7), 22, 16, 16000, "fff0e0"); panel(44, 4, -26, (70, 14, -8), 16, 12, 9000, "ff8ad8"); panel(48, 30, -22, (74, 22, -8), 16, 12, 7000, "8ac8ff")
    flag(61.4, 6.9, -6.4, 4.6, LIME); lamp(61.0, 12.0, -7.5, 700, "ffe0c0", .5)
    arc = [(43.6 + 17.6 * t, 4.9 + 11.6 * t - 7.6 * t * t, -7.5) for t in [i / 9 for i in range(9)]]; [box(*p, .34, .34, .34, neon(YEL, 5), .03) for p in arc[1:-2]]
    text("FEED ME", 56, 35.5, -7.5, 4.4, neon(YEL, 5), PRESS, deep=.5, turn=-90) if False else None
    for i, q in enumerate(("INSERT", "BALL")): text(q, 60, 24 - i * 4.4, 17.2, 3.0, neon((YEL, PINK)[i], 5), PRESS, deep=.4, turn=-90)
    for i, q in enumerate(("OPEN", "WIDE")): text(q, 60, 24 - i * 4.4, -32, 3.0, neon((LIME, CYAN)[i], 5), PRESS, deep=.4, turn=-90)
    golfball(31.6, .2, -7.0, WHITE, .5); golfball(50.4, 8.0, -7.5, "ff7ab8", .62)
    shoot((16.6, 4.3, -2.6), (50, 10.6, -7.9), 22, ("060218", "2a0c5a"), .5, .25)
if SHOT == "invaders":
    backdrop(90, -84, 0); boss(12, -12.3)
    for (dx, dz), h, k in zip(((0, -3), (0, 3), (7, 0), (14, -3), (14, 3)), (CYAN, YEL, PINK, YEL, LIME), (0, 1, 0, 1, 0)): invader(-14 + dx * 1.15, 6 + dz * 1.35, h, k, 90, .5) if dx < 14 or dz < 0 else (shards(3, 6 + dz * 1.2, (LIME, "c0ffc8"), 40, 1.6, .9, .5), lamp(4, 2, 6 + dz, 200, LIME))
    text("HIGH", -58, 34, 38, 4.6, neon(YEL, 4), PRESS, deep=.6, turn=90); text("SCORE", -58, 27, 38, 4.6, neon(YEL, 4), PRESS, deep=.6, turn=90); text("NOT", -58, 34, -34, 4.6, neon(PINK, 4), PRESS, deep=.6, turn=90); text("YOU", -58, 27, -34, 4.6, neon(PINK, 4), PRESS, deep=.6, turn=90)
    # Someone out there is playing this. The glass of the screen is between you.
    kid(-104, 34, 2, 90, 3.1, 8); panel(-58, 40, 14, (-104, 34, 2), 40, 30, 70000, "b8e0ff"); panel(-60, 10, -20, (-104, 28, 2), 30, 20, 26000, "ff8ad8")
    golfball(4.2, 0, 6.6, WHITE, .42); golfball(3.4, 0, 3.0, "ff7ab8", .36); [coin(8 - i * 2.2, 1.3, 1.4, 90) for i in range(3)]
    shoot((18.5, 4.3, 7.4), (-14, 9.2, 5.6), 20, ("060218", "2a0c5a"), .5, .25)
