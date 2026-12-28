"""Things in the station that move, each with its front towards -z. Built by to_game.py, which cuts them up by PARTS."""
from cyber import *
src = open(HERE + "/train_art.py").read(); exec(src[src.index("BODY, TRIM ="):src.index("for z in () if GAME else (-2")]); exec(src[src.index("def inspector("):src.index("def case(")]); exec(src[src.index("def vending("):src.index("GAME or vending(")])
PARTS = {}
def part(name):
    x = len(PARTS) * 60; PARTS[name] = x
    lamp(x - 8, 7, 6, 900, PINK, 2); lamp(x + 8, 7, -6, 900, CYAN, 2); lamp(x, 12, 0, 700, "fff0e0", 3); lamp(x + 3, 5, -9, 500, "ffe8f0", 2); return at(x, 0, 0)
with part("car"):
    carriage(0, doors=False, roof=False)
    for s in (-1, 1): line([(s * 4.35, 3.6, -8), (s * 4.35, 3.6, 8)], .16, BODY); line([(s * 4.45, 3.62, -8), (s * 4.45, 3.62, 8)], .05, neon(CYAN, 7)); line([(-4.35, 3.6, s * 8), (4.35, 3.6, s * 8)], .16, BODY)
    for k in (-4, 0, 4): line([(-4.35, 3.6, k), (4.35, 3.6, k)], .07, STEEL)
with part("leaf"):          # half a door, 1.8 long
    for y, h in ((-1.0, 1.55), (1.45, .65)): box(0, y, 0, .12, h, 1.76, plain("3a55e0", .2, .3, 1), .03)
    for k in (-1, 1): box(0, .45, k * .8, .12, 1.45, .16, plain("3a55e0", .2, .3, 1), .03)
    box(0, .45, 0, .04, 1.4, 1.5, glass("c8e4ff")); [box(s * .07, -.55, 0, .02, .08, 1.7, neon(YEL, 6)) for s in (-1, 1)]
with part("inspector"):
    with at(0, 0, 0, 180): inspector(0, 0, 0, "body")
with part("inspector-hat"):
    with at(0, -4.68, 0, 180): inspector(0, 0, 0, "hat")
with part("inspector-arm"):
    with at(.95, -2.8, 0, 180): inspector(0, 0, 0, "arm")
with part("busker"):        # only the amplifier: whoever plays sits on it
    with at(0, 0, 0, 180):
        box(0, 1.3, 0, 3.0, 2.6, 1.2, plain("14121e", .8), .1); box(0, 1.15, .6, 2.7, 2.0, .05, plain("3a3444", .95), .02); box(0, 2.38, .62, 2.5, .2, .04, STEEL); [cyl(-1.05 + k * .35, 2.38, .68, .06, .08, plain(WHITE), turn=UP) for k in range(7)]; text("LOUD", .95, .4, .66, .3, neon(YEL, 4), PACI, deep=.01)
        box(2.4, .1, .4, 1.4, .2, .8, plain("3a1420", .7), .08, turn=24) if False else None
with part("woofer"): ring(0, 0, 0, .95, .07, neon(ORG, 9), flat=False); ball(0, 0, .1, (.88, .88, .2), plain("16121e", .4)); ball(0, 0, 0, (.3, .3, .16), plain("4a4454", .3, 0, .6))
with part("player"):
    with at(0, -1.7 * 1.2, 0, 180, size=1.2): busker(0, 0, 0, "player")
with part("noise"): [line([((1.9 - i * .35) * math.sin(a), .5 + i * .02, (1.4 - i * .3) * (1 - math.cos(a)) + i * .55) for a in [-.95 + k * 1.9 / 16 for k in range(17)]], .07 - i * .015, neon(ORG, 9 - i * 2.5)) for i in range(3)]
with part("vending"): vending(0, 0, 0, ORG)
with part("can"): cyl(0, 0, 0, .5, 1.4, plain(ORG, .25, .3, 1), bevel=.08); cyl(0, 0, 0, .51, .5, plain(WHITE, .4)); cyl(0, .7, 0, .38, .03, CHROME)
with part("step"): box(0, .02, 0, 4.6, .05, .5, plain("4a4a6a", .3, .6)); [box(-2.1 + i * .3, .055, 0, .12, .03, .5, plain("22223a", .4)) for i in range(15)]; box(0, .06, .24, 4.6, .05, .05, neon(YEL, 5))
with part("drone1"): drone(0, 0, 0, "insure", ORG)
with part("drone2"): drone(0, 0, 0, "watch", LIME)
