"""Inside the game, as the game has it: built from the course file, so that everything is where the ball meets it. Built by to_game.py."""
import re, json, os
from kit import *
import kit, cyber
from cyber import advert
src = open(kit.HERE + "/game_art.py").read()
def bit(start, end): exec(src[src.index(start):src.index(end, src.index(start) + 5)], globals())
bit("def candy(", "for x, z, w, d, m in ((0, 19.5"); bit("def wall(", "for x, z, w, d in ((-27.5"); bit("def backdrop(", "def sun("); bit("rr = random", "def backdrop("); bit("def sun(", "box(0, -3, 0, 400")
GAME = os.environ.get("GAME", os.path.expanduser("~/g")); ITEMS = {p["id"]: p for p in json.load(open(GAME + "/courses/neon_6-inside-the-game.json"))["pieces"]}
BRIGHT = 1.5
def stretch(x, y, z):
    if x > 100 or x < -60 or z < -30 or z > 40 or y < -4: return "far" + ("e" if x > 60 else "w" if x < -60 else "n" if z < 0 else "s")
    return ("l" if x < -14 else "r" if x > 14 else "m") + ("a" if z < -1 else "b" if z < 13 else "c")
FLOOR = {"1": F1, "2": F2, "3": F3}
for n, p in ITEMS.items():
    if p["type"] != "box": continue
    (x, y, z), (w, h, d) = p["at"], p["size"]; t = p.get("turn", [0, 0, 0])[1]; c = p["color"]
    if n.startswith("floor"): box(x, y, z, w, h, d, FLOOR[n[6]])
    elif n.startswith("wrap-floor"): box(x, y, z, w, h, d, F2)
    elif n.startswith("edge"): wall(x, z, w, d, VIO, h, 1.6, y - h / 2)
    else:
        with at(x, 0, z, t): wall(0, 0, w, d, {"8a86a8": "8a86c8"}.get(c, c), h, 1.35 if t else 2.0, y - h / 2)
# The green pipe. It is far too small for a plumber.
p = ITEMS["pipe"]; x, _, z = p["at"]; cyl(x, .9, z, 1.32, 1.8, candy("2fc85a", .3), bevel=.05); cyl(x, 2.08, z, 1.5, .64, candy("2fc85a", .4), bevel=.08); cyl(x, 2.41, z, 1.12, .02, plain("020403")); [box(x - .4 + k * .4, 1.1, z + 1.31, .2, 1.2, .06, candy("8affa8", .8)) for k in range(1)]
# Belts: the arrows are the game's own, because they move.
for n in ("belt-good", "belt-bad"):
    p = ITEMS[n]; (x, _, z), (w, _, d) = p["at"], p["size"]; box(x, .005, z, w, .03, d, plain("0c0818", .3)); [line([(x - w / 2, .03, z + s * d / 2), (x + w / 2, .03, z + s * d / 2)], .06, neon(LIME if p["speed"] > 0 else RED, 7)) for s in (-1, 1)]
# Out of one side of the screen and in at the other.
p = ITEMS["wrap"]; z = p["at"][2]; half = p["wide"] / 2; ld = p["size"][2] / 2
for s in (-1, 1):
    for k in range(6): [box(s * half, .3 + k * .56, z + e * ld, .5, .5, .5, neon(LIME, 4 if k % 2 else 2.4), .04) for e in (-1, 1)]
    for k in range(12): box(s * half, 3.3, z - ld + .27 + k * .5, .5, .44, .44, neon(LIME, 2.4 if k % 2 else 4), .04)
    m = mat("holo-p-1f8a48"); sheet([(s * half, 0, z - ld), (s * half, 3.1, z - ld), (s * half, 3.1, z + ld), (s * half, 0, z + ld)], m)
# The ramp: smooth to roll on, with rails made of blocks.
p = ITEMS["ramp"]; x0, _, z0 = p["at"]; L, W = p["long"], p["wide"]; bend = L / math.sin(math.radians(p["angle"])); high = lambda x: bend - math.sqrt(bend * bend - x * x); RAIN_ = (RED, ORG, YEL, LIME, CYAN, VIO)
for i in range(24):
    a, b = L * i / 24, L * (i + 1) / 24; sheet([(x0 + a, high(a), z0 - W / 2), (x0 + b, high(b), z0 - W / 2), (x0 + b, high(b), z0 + W / 2), (x0 + a, high(a), z0 + W / 2)], candy(RAIN_[i // 2 % 6], .45))
    if i % 2 == 0: line([(x0 + a, high(a) + .012, z0 - W / 2), (x0 + a, high(a) + .012, z0 + W / 2)], .02, plain("120820"))
sheet([(x0 + L, high(L), z0 - W / 2 - .8), (x0 + L, high(L), z0 + W / 2 + .8), (x0 + L, -1.4, z0 + W / 2 + .8), (x0 + L, -1.4, z0 - W / 2 - .8)], candy(VIO, .3))
for i in range(12):
    top = high(i) + 1.3; low = -1.4
    for s in (-1, 1): z = z0 + s * (W + .8) / 2; box(x0 + i + .5, top - .5, z, .95, 1.0, .8, candy(RAIN_[i % 6], .75), .07); box(x0 + i + .5, (top - 1.03 + low) / 2, z, .95, top - 1.03 - low, .78, candy(RAIN_[i % 6], .35), .05)
for i in range(3):
    x = L * (.25 + .27 * i); g = x / math.sqrt(bend * bend - x * x); pt = lambda dx, dz: (x0 + x + dx, high(x + dx) + .03, z0 + dz); line([pt(-.9, -1.5), pt(.45, 0), pt(-.9, 1.5)], .09, neon(WHITE, 8))
# Words, in the only typeface there is
def sign(words, x, y, z, size, h, turn=0, deep=.25, power=4.5): text(words, x, y, z, size, neon(h, 2.2 if h == WHITE else power), PRESS, deep=deep, turn=turn)
sign("1UP 0004", -26, 7, -17, 2.4, WHITE); sign("HIGH SCORE: NOT YOU", 4, 17, -17, 2.1, YEL); sign("GAME OVER", 31, 6, -17, 1.7, RED); sign("(ALREADY)", 31, 4, -17, .9, PINK)
sign("INSERT COIN", -70, 12, 21, 2.8, PINK, 90); sign("NO CHANGE GIVEN", -70, 8.4, 21, 1.3, CYAN, 90)      # beyond where the tour swoops down from
for i, q in enumerate(("INSERT", "BALL")): sign(q, 60, 14 - i * 3.4, -27, 2.4, (YEL, PINK)[i], -60)
for i, q in enumerate(("OPEN", "WIDE")): sign(q, 60, 14 - i * 3.4, 11.5, 2.4, (LIME, CYAN)[i], -118)
# Adverts. You can't skip them, whatever the button says.
def ad(name, x, y, z, w, turn, h, note, c=WHITE):
    advert(name, x, y, z, w, turn, h, 1.5); high_ = w * (9 / 16 if name in cyber.WIDE_ADS else 2)
    with at(x, y - high_ / 2 - 1.15, z, turn): box(0, 0, 0, len(note) * .78 + 1.2, 1.3, .3, plain("0a0816", .4), .05); text(note, 0, 0, .18, .78, neon(c, 4), PRESS, deep=.03); line([(k * (len(note) * .39 + .5), s * .55, .17) for k, s in ((-1, -1), (1, -1), (1, 1), (-1, 1))], .04, neon(h, 6), True)
ad("kevin", 50, 8.5, 21, 9, -90, CYAN, "SKIP AD IN 9999", YEL); ad("insure", -51, 9, 2.0, 9, 90, PINK, "LOADING: 3%"); ad("buy", -12, 9.5, 34, 10, 180, LIME, "BUY 1 LIFE, LOSE 1", YEL)
ad("nan", 16, 9.5, 34, 10, 180, PINK, "NEW! PLAYER 3"); ad("bank", -51, 9, -13, 8, 90, YEL, "SPONSORED LEVEL"); ad("dentist", 36, 9, 34, 4.6, 200, CYAN, "GOOD LUCK, KEVIN", WHITE)
sign("THIS SIDE IS CHEAPER", -12, 9.5, 34.4, .62, YEL); sign("NOTHING HERE", 16, 9.5, 34.4, .8, CYAN)
# A hard night, with a sun that is mostly stripes
box(0, -8.5, 0, 420, .5, 420, grid("void", "030108", "4a1a9a", 1.0))
backdrop(0, 0, -60); sun(-8, 19, -82, 20); backdrop(180, 0, 66); backdrop(90, -96, 0); backdrop(-90, 122, 0)
for x, z, c in ((-20, 6, "7ab0ff"), (20, 6, "b08aff"), (12, -4, "ff8ac8"), (-20, -8, "ff8ac8"), (34, -8, "c0ffd0"), (-20, 20, "a0ffd0"), (20, 20, "ffd0a0")): panel(x, 26, z, (x, 0, z), 26, 14, 3800, c)
for x, y, z, c, w in ((7, 1.5, 24, LIME, 120), (-4, 1.5, 24, LIME, 120), (18, 1.5, 24, LIME, 120), (8, 1.5, 16.4, RED, 160), (-2, 1.5, 16.4, RED, 120), (18, 1.5, 16.4, RED, 120), (-40, 2, 5, LIME, 260), (40, 2, 5, LIME, 260), (40, 4, -7.5, "ffd0b0", 300), (12, 4, -8, RED, 240)): lamp(x, y, z, w, c, .6)
