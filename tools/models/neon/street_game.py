"""The street as the game has it: the picture's street, and what the pictures never showed. Built by to_game.py."""
import street_art
from street_art import *
WOODY = plain("5a2a6a", .5)
def rails(x, a, b):
    for y in (.5, .95): line([(x, y, a), (x, y, b)], .06, plain("b7a8ff", .25, .9))
    for i in range(int((a - b) / 2.2) + 1): cyl(x, .5, a - i * 2.2, .06, 1.0, plain("b7a8ff", .25, .9))
rails(9.4, 36.5, 29.2)
# The tunnel behind the tee, and the arcade you came out of.
for s in (-1, 1): box(s * 15, 9.4, 97, 12, 21.4, 18, plain("1a1238", .6)); line([(s * 9, -.3, 87.95), (s * 9, 4.4, 87.95)], .12, neon(YEL, 8))
box(0, 12.2, 97, 18, 15.6, 18, plain("1a1238", .6)); box(0, 2, 104, 18, 6, .5, plain("020106")); line([(-9, 4.4, 87.95), (9, 4.4, 87.95)], .12, neon(YEL, 8))
neon_sign("MIND THE TAXIS", 0, 6.7, 87.8, 1.5, YEL, 180, BUNGEE, 7, RED)
neon_sign("ARCADE", 15, 6.6, 87.8, 1.9, PINK, 180, MONO, 8, CYAN); box(15, 2.0, 87.96, 9, 4, .08, neon("ffb0e0", .8))
for i in range(5): box(11 + i * 2, 1.6, 87.86, 1.5, 3.2, .3, plain(("2c1656", "14346a", "561438")[i % 3], .4, 0, .6), .1); box(11 + i * 2, 1.9, 87.68, 1.1, .8, .05, neon((CYAN, LIME, YEL, PINK, ORG)[i], 4))
for s in (-1, 1): line([(s * 9, -.3, -85.95), (s * 9, 4.4, -85.95)], .12, neon(RED, 8))
line([(-9, 4.4, -85.95), (9, 4.4, -85.95)], .12, neon(RED, 8))
for s in (-1, 1): box(s * 15, 9.4, -95, 12, 21.4, 18, plain("1a1238", .6))
# A bus shelter for buses that don't come.
box(20.75, 1.3, 70.5, .5, 2.6, 7, plain("2f6a8a", .15, 0, 1)); box(19.6, 1.3, 67.15, 2.8, 2.6, .3, plain("2f6a8a", .15, 0, 1)); box(19.5, 2.7, 70.5, 3, .2, 7.6, plain("1a2a4a", .3, .5), .05); line([(18, 2.7, 66.7), (18, 2.7, 74.3)], .07, neon(CYAN, 8))
with at(20.42, 1.6, 70.5, -90): advert("watch", 0, 0, -.1, 3.2, 0, CYAN, light=False)
neon_sign("NO BUSES", 18.0, 3.4, 70.5, .7, YEL, -90, BUNGEE, 7, RED); box(20.1, .55, 70.8, .7, .12, 4.5, STEEL, .04); person(20.1, .3, 72.2, "8a7ad8", -90, high=1.05)
# A kiosk that is shut.
box(11.2, 1.6, 60, 3.2, 3.2, 6, WOODY, .08); box(11.2, 3.35, 60, 3.9, .3, 6.7, plain(PINK, .4), .08); [box(11.2, .5 + i * .32, 63.02, 2.6, .2, .08, plain("8a90a8", .3, .9), .03) for i in range(6)]
[box(9.58, .7 + i * .32, 60, .08, .2, 5.2, plain("8a90a8", .3, .9), .03) for i in range(6)]; neon_sign("SHUT", 11.2, 2.75, 63.1, .62, PINK, 0, BUNGEE, 7, CYAN); neon_sign("SHUT", 12.86, 2.0, 60, 1.0, PINK, 90, BUNGEE, 7, CYAN)
# Hydrant, bins and a cone.
lathe([(.6, 0), (.6, .14), (.42, .2), (.4, .8), (.48, .86), (.34, 1.08), (0, 1.2)], plain(RED, .3, 0, .8), 12.6, 0, 67)
for s in (-1, 1): cyl(12.6 + s * .42, .62, 67, .15, .22, plain(YEL, .3), turn=Matrix.Rotation(math.pi / 2, 4, "Y"))
for x, z, c in ((11.6, -68.5, ORG), (19.2, -70.5, CYAN)): cyl(x, .65, z, .74, 1.3, plain(c, .4, 0, .5), .8, bevel=.06); ring(x, 1.3, z, .78, .07, neon(c, 4)); ball(x, 1.25, z, (.6, .3, .6), plain("14102c", .3, 0, 1))
cyl(11.6, .06, 31.5, .5, .12, plain(ORG, .5)); cyl(11.6, .55, 31.5, .36, .9, plain(ORG, .5), .09); cyl(11.6, .55, 31.5, .29, .2, plain(WHITE, .4), .23)
# Tables at the market.
for x, z in ((-17.2, -3.8), (-19.0, -16.5), (-14.6, -24.8)):
    cyl(x, 1.02, z, .95, .14, plain("c98a4a", .4, 0, .4), bevel=.04); cyl(x, .5, z, .75, 1.0, plain("7a3a22", .6), .6); ring(x, 1.02, z, .96, .035, neon(YEL, 4))
    for k in range(3): a = k * 2.1 + x; cyl(x + .5 * math.cos(a), 1.16, z + .5 * math.sin(a), .16, .16, plain(("e0f4ff", "ffb0d0", "ffe08a")[k], .3, 0, .6), .22)
# The hole in the road, and who is sorry about it.
for (x, z, w, d) in ((15, 12.9, 12, .1), (15, -36.9, 12, .1), (20.95, -12, .1, 50), (9.05, -12, .1, 50)): box(x, -3, z, w, 5.4, d, plain("4a3420", .9))
box(15, -5.6, -12, 12, .3, 50, plain("3a2a18", .9)); [ball(10 + (i * 37 % 100) / 10, -5.4, 11 - i * 1.6, (.7 + i % 3 * .4, .5, .6 + i % 4 * .3), plain("5a4028", .9)) for i in range(30)]
for z in (6, -10, -26): line([(9.2, -3.2, z), (20.8, -3.2, z)], .3, plain("7a5a9a", .4, .6)); lamp(15, -2.5, z - 4, 160, ORG, .5)
box(15, .6, -37.4, 11.8, 1.2, .5, plain(YEL, .4), .05)
for i in range(9): sheet([(9.6 + i * 1.3, .1, -37.66), (10.2 + i * 1.3, .1, -37.66), (10.6 + i * 1.3, 1.1, -37.66), (10.0 + i * 1.3, 1.1, -37.66)], plain("14102c", .5))
for i in range(5): ball(10 + i * 2.5, 1.35, -37.4, .16, neon(ORG, 9))
neon_sign("SORRY ABOUT THIS", 15, 2.6, -36.9, .8, YEL, 180, BUNGEE, 7, ORG)
hoarding((21, -47), (13.4, -37.5), CYAN, "BRIDGE OUT")
# The sign that came down and makes a ramp.
with at(-11.2, 0, 2.5, -28):
    prism([(2.6, 0), (-2.6, 0), (-2.6, 1.28)], 2.76, plain("0c0818", .3, 0, .6)); line([(-1.3, .06, 2.5), (-1.3, 1.32, -2.55), (1.3, 1.32, -2.55), (1.3, .06, 2.5)], .05, neon(PINK, 7), True)
    text("KARAO", 0, .70, -.1, .68, neon(PINK, 6), BUNGEE, deep=.02, tip=-76); [line([(k * .9, .16, 2.0), (k * .9, .4, 1.2)], .04, neon(CYAN, 5)) for k in (-1, 1)]
# The end walls, which are the last thing you look at.
advert("cheer", 19.0, 6.4, -85.8, 3.0, 0, YEL); advert("bank", 13.6, 8.6, -85.8, 7.4, 0, PINK); neon_sign("LAST ORDERS", 14.0, 3.4, -85.8, 1.0, CYAN, 0, BUNGEE, 7, PINK)
advert("buy", -15, 8.4, -85.8, 9, 0, LIME); neon_sign("STILL OPEN", -15, 3.6, -85.8, 1.3, ORG, 0, BUNGEE, 7, CYAN)
advert("soup", -15, 8.4, 87.8, 9, 180, ORG)
