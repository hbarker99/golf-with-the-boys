"""Things in the street that move, each at its own middle with its front towards -z. Built by to_game.py, which cuts them up by PARTS."""
from cyber import *
import types
ROAD = 0
src = open(HERE + "/street_art.py").read()
exec(src[src.index("def taxi("):src.index("def signal(")])     # the same taxis as in the picture
PARTS = {}
def part(name):
    x = len(PARTS) * 60; PARTS[name] = x
    lamp(x - 7, 8, 5, 900, PINK, 2); lamp(x + 7, 8, -5, 900, CYAN, 2); lamp(x, 11, 0, 500, "fff0e0", 3); return at(x, 0, 0)
for n, c, w, l in (("taxi", "ff8a2a", "TAXI", YEL), ("nope", "2f4cff", "NOPE", CYAN), ("busy", "c832c8", "BUSY", PINK)):
    with part(n):
        with at(0, 0, 0, 180, size=1.5): taxi(0, 0, c, w, 0, l, n == "busy")
for n, c, w in (("flyer1", ORG, "TAXI"), ("flyer2", "2f4cff", "NOPE")):
    with part(n):
        with at(0, 0, 0, 180): flyer(0, 0, 0, 0, c, w)
for n, w, c in (("drone1", "watch", LIME), ("drone2", "insure", ORG)):
    with part(n): drone(0, 0, 0, w, c)
with part("sweeper"):      # its broom is on its -x, and its head turns on its own
    lathe([(1.0, .12), (1.18, .2), (1.2, .5), (1.05, 1.5), (.85, 1.85), (0, 1.9)], plain(ORG, .3, 0, .8)); ring(0, .5, 0, 1.2, .05, neon(YEL, 7)); ring(0, 1.45, 0, 1.07, .035, neon(YEL, 7))
    for k in (-1, 1): cyl(0, .28, k * .85, .28, .3, RUBBER, turn=UP)
    box(-1.5, .5, 0, .5, .22, 4.4, plain(PINK, .4, 0, .6), .06); line([(-1.0, .7, 0), (-1.45, .55, 0)], .1, STEEL)
    for i in range(22): cyl(-1.5, .2, -2.1 + i * .2, .16, .4, plain(("ff7ac8", "ffd0ea")[i % 2], .8), .08, n=8)
    box(0, 1.0, 1.14, 1.0, .5, .2, plain("14102c", .3), .04); text("TIDY", 0, 1.0, 1.25, .3, neon(YEL, 5), BUNGEE, deep=.01)
with part("sweeper-head"):
    ball(0, 0, 0, (1.0, .82, 1.0), plain("c9a8ff", .2, 0, 1)); ball(-.36, .06, 0, (.74, .5, .78), plain("08081a", .05, 0, 1)); line([(0, .8, 0), (0, 1.3, 0)], .04, STEEL); ball(0, 1.35, 0, .1, neon(RED, 12))
    for k in (-1, 1): ball(-1.06, .12, k * .3, (.08, .17, .12), neon("9feaff", 12)); ball(0, 0, k * .98, (.26, .26, .1), plain(PINK, .3, 0, .8))
with part("rider"):
    for z in (-.95, .85): cyl(0, .32, z, .32, .16, RUBBER, turn=Matrix.Rotation(math.pi / 2, 4, "Y")); cyl(0, .32, z, .16, .18, CHROME, turn=Matrix.Rotation(math.pi / 2, 4, "Y"))
    prism([(-.95, .4), (-.75, 1.15), (-.62, 1.15), (-.55, .42), (.1, .4), (.3, .82), (1.1, .86), (1.15, .5), (.4, .3), (-.6, .28)], .5, plain("fff0d8", .25, 0, 1), .06); line([(-.42, 1.35, -.72), (.42, 1.35, -.72)], .04, CHROME); ball(0, 1.0, -.92, .15, neon("fff6d0", 16)); box(0, .92, .45, .44, .14, .7, plain("3a1a2a", .5), .05); box(0, .62, 1.16, .3, .1, .05, neon(RED, 10))
    ball(0, 1.5, .25, (.36, .55, .3), plain(PINK, .6)); ball(0, 2.3, .15, (.4, .4, .42), plain(YEL, .2, 0, 1)); ball(0, 2.24, -.13, (.3, .2, .2), plain("0a0a1a", .05, 0, 1))
    for k in (-1, 1): line([(k * .3, 1.75, .2), (k * .5, 1.45, -.2), (k * .38, 1.38, -.65)], .1, plain(PINK, .6), smooth=True); line([(k * .2, 1.05, .3), (k * .3, .95, -.3), (k * .22, .45, -.4)], .13, plain("2f3a8a", .7))
    box(0, 1.6, .95, .9, .85, .75, plain(ORG, .4, 0, .5), .06); [text("NOODLES", 0, 1.62, .95 + k * .4, .17, neon(YEL, 4), BUNGEE, deep=.01, turn=0 if k > 0 else 180) for k in (-1, 1)]; line([(.44, 2.1, .95), (.44, 2.9, .95)], .02, STEEL); sheet([(.44, 2.9, .95), (.44, 2.7, 1.4), (.44, 2.55, .95)], neon(LIME, 5))
def dragon_link(i):
    for k in range(3): z = (k - 1) * .75; c = (RED, "ff5a1a", YEL)[k]; ball(0, 1.35, z, (.92, .92, .62), plain(c, .35, .1, .6)); prism([(-.35, 0), (.25, 0), (-.25, .75)], .1, neon((LIME, CYAN)[(i + k) % 2], 1.8), .03, 0, 2.2, z)
    ring(0, 1.35, 0, .97, .06, neon(YEL, 5), flat=False); line([(0, 1.2, 0), (0, .9, 0)], .05, STEEL); person(0, -.25, 0, (PINK, CYAN)[i], 180, high=.85)
for i in (0, 1):
    with part(f"dragon{i + 1}"): dragon_link(i)
with part("dragon-head"):
    a = src.index("    with at(x + .1, y + .35"); b = src.index("for x, z, w in ((-17, 7, 5)") if "for x, z, w in ((-17, 7, 5)" in src else len(src)
    body = src[a:src.index("\nfor i, z in enumerate((70", a)]; x, y, z = .0, 1.2, -.9; gold = plain(YEL, .25, .7, .5); red = plain(RED, .3, 0, 1)
    with at(0, 0, 0, 180): exec("if 1:\n" + body.replace("z + .7", "0").replace("x + .1", "0").replace("y + .35", "1.6"))
    dragon_link(0)
with part("can"): cyl(0, 0, 0, .5, 1.4, plain(PINK, .25, .3, 1), bevel=.08); cyl(0, 0, 0, .51, .5, plain(WHITE, .4)); cyl(0, .7, 0, .38, .03, CHROME); [text("FIZZ", 0, 0, .0, .3, plain(PINK, .4), BUNGEE, deep=.52)]
with part("vending"):
    box(0, 2.75, 0, 3.6, 5.5, 2.4, plain("2f8cff", .3, 0, .8), .14); box(-.35, 3.45, 1.2, 2.5, 3.1, .06, neon("e8f8ff", 1.0)); r = random.Random(5)
    for j in range(4):
        box(-.35, 2.15 + j * .76, 1.26, 2.5, .06, .1, STEEL)
        for i in range(6): c = r.choice(ALL); cyl(-1.35 + i * .4, 2.42 + j * .76, 1.3, .13, .44, plain(c, .3, 0, .6)); cyl(-1.35 + i * .4, 2.66 + j * .76, 1.3, .1, .03, STEEL)
    box(1.35, 3.6, 1.22, .55, 1.3, .06, plain("14102c", .3, 0, .6), .03); box(1.35, 4.0, 1.27, .4, .2, .03, neon(LIME, 5)); [box(1.25 + (i % 2) * .2, 3.55 - i // 2 * .2, 1.27, .13, .12, .04, plain("d8d0f0", .4)) for i in range(6)]
    neon_sign("ICE COLD", 0, 5.15, 1.3, .42, PINK, 0, BUNGEE, 7, CYAN); line([(-1.75, .1, 1.22), (-1.75, 5.4, 1.22), (1.75, 5.4, 1.22), (1.75, .1, 1.22)], .05, neon(CYAN, 8), True); text("NO REFUNDS", 0, 1.5, 1.22, .22, plain("ffffff", .5), BUNGEE, deep=.01)
