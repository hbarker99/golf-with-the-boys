"""Things on the rooftops that move. Built by to_game.py, which cuts them up by PARTS."""
from cyber import *
src = open(HERE + "/roofs_art.py").read(); exec(src[src.index("FUR, GOLD"):src.index("for x, y, z, h in ()")])
PARTS = {}
def part(name):
    x = len(PARTS) * 60; PARTS[name] = x
    if name.startswith("cat"): lamp(x - 7, 6, 8, 1500, "ffd0e4", 2); lamp(x + 7, 5, 8, 1300, "ffe6cc", 2); lamp(x, 11, 0, 700, "ffe8f0", 3); return at(x, 0, 0)
    lamp(x - 7, 8, 7, 1300, PINK, 2); lamp(x + 7, 8, 5, 1300, "ffd0a0", 2); lamp(x, 11, 0, 700, "fff0e0", 3); lamp(x, 6, -8, 500, CYAN, 2); return at(x, 0, 0)
with part("cat-head"): cat_head()
with part("cat-paw"):       # its pads face +z, and its middle is the middle of the gadget's paw
    fur, pink = FUR, plain("ff7ab0", .3, 0, .6)
    with at(0, 0, 0, size=1.15): ball(0, -.25, 0, (1.45, 1.6, 1.25), fur); [ball(k * .72, 1.0 - abs(k) * .22, .25, (.5, .55, .6), fur) for k in (-1, 0, 1)]; ball(0, -.45, 1.0, (.62, .5, .35), pink); [ball(k * .62, .42 - abs(k) * .16, .97, (.24, .27, .24), pink) for k in (-1, 0, 1)]; line([(1.2 * math.cos(a), -1.35, 1.1 * math.sin(a)) for a in [i * math.tau / 30 for i in range(30)]], .2, REDDISH, True)
with part("cat-arm"): lathe([(0, 0), (1.12, .0), (1.14, .3), (1.12, .7), (1.0, 1.0)], FUR, n=24, turn=Matrix.Rotation(math.radians(90), 4, "X").inverted())
with part("cradle"): cradle(0, 0, 0)
with part("blimp"): blimp(0, -3.75, 0, 90, .94)
with part("vent"):          # it blows towards -z
    box(0, 1, .7, 2.8, 2, 1.4, plain("5a54a0", .35, .2, .5), .1); box(0, 1, -.0, 2.4, 1.5, .08, plain("0c0a1c", .4)); [box(0, .42 + k * .23, -.05, 2.3, .06, .1, plain("c0c8f0", .3, .6), .02) for k in range(6)]; line([(-1.25, .22, -.03), (1.25, .22, -.03), (1.25, 1.78, -.03), (-1.25, 1.78, -.03)], .05, neon(CYAN, 8), True)
    cyl(0, 2.05, .7, .5, .12, STEEL); box(0, 2.13, .7, .9, .04, .14, STEEL, turn=30); [box(s * 1.42, .3, .7, .04, .3, 1.0, plain(YEL, .4)) for s in (-1, 1)]
for n, c, w in (("flyer1", ORG, "TAXI"), ("flyer2", "2f4cff", "NOPE")):
    with part(n):
        with at(0, 0, 0, 180): flyer(0, 0, 0, 0, c, w)
for n, w, c in (("drone1", "watch", LIME), ("drone2", "insure", ORG)):
    with part(n): drone(0, 0, 0, w, c)
