"""The station as the game has it: the picture's station, and what the pictures never showed. Built by to_game.py."""
import train_art
from train_art import *
BRIGHT = 1.8
def stretch(x, y, z): return ("l" if x < -4.4 else "r" if x > 4.4 else "m") + str(int((z + 60) // 30))
GREY = plain("241a4a", .5); DARK = plain("020106")
# Both ends of the platforms, with the tunnels between them.
box(11.75, 8, 50.25, 14.6, 16, .5, TILEB); box(0, 10.4, 50.25, 9.2, 12, .5, TILEB); box(-.4, 14, 58.25, 38, 24, .5, TILEB); box(-4.3, 13.5, 54.5, .3, 9, 8, TILES)
box(0, 8, -48.25, 38, 7.2, .5, TILEB); box(0, 14, -48.25, 38, 6, .5, TILEB); [box(s * 11.75, 2.2, -48.25, 14.6, 4.6, .5, TILEB) for s in (-1, 1)]
for z in (50.0, -48.0): k = 1 if z > 0 else -1; line([(-4.5, -.2, z - k * .04), (-4.5, 4.4, z - k * .04), (4.5, 4.4, z - k * .04), (4.5, -.2, z - k * .04)], .09, neon(PINK, 7)); neon_sign("NO GOLF" if z < 0 else "MIND THE TRAIN", 0, 5.4, z - k * .12, .9, YEL, 180 if k > 0 else 0, BUNGEE, 7, ORG)
advert("mum", 15.6, 4.4, 49.9, 2.4, 180, YEL); advert("sleep", 7.6, 4.2, 49.9, 4.6, 180, PINK); advert("kevin", 11.8, 5.2, -47.9, 9, 0, CYAN); advert("nan", -11.8, 5.2, -47.9, 9, 0, PINK)
# The pipe you fell out of.
cyl(13, 11.0, 46.5, 1.5, 11, plain("1f9a8a", .25, .1, .8)); [ring(13, y, 46.5, 1.56, .12, neon(LIME, 6)) for y in (5.6, 9)]; cyl(13, 5.45, 46.5, 1.7, .5, plain("2ac0a8", .25, .1, .8)); cyl(13, 5.3, 46.5, 1.3, .3, DARK)
neon_sign("DRAIN", 13, 7.2, 44.85, .7, LIME, 180, BUNGEE, 7)
# The ticket gates, all but their flaps.
for i in range(5):
    x = 11.75 - 7.25 + .35 + i * 3.45
    box(x, .8, 28, .7, 1.6, 3, plain("4a44a0", .25, .1, .8), .12); box(x, 1.63, 28, .5, .06, 2.7, neon(CYAN, 5), .02)
    if i < 4: box(x + .02, 1.1, 29.52, .4, .4, .05, neon(LIME, 5), .03); box(x, .5, 29.52, .4, .3, .04, plain("0a0a18"), .02)
for k in (4.85, 18.65): line([(k, 1.6, 29.3), (k, 5.2, 29.3)], .1, STEEL)      # on top of the outer gate posts, out of the way of the ball
box(11.75, 5.4, 29.6, 14.4, 1.3, .3, plain("08070f", .25, 0, .8), .08); text("TICKETS PLEASE. YES, YOU", 11.75, 5.4, 29.78, .62, neon("ffb020", 5), PRESS, deep=.01)
# The screen along the edge.
box(4.8, .85, 17.85, .3, 1.7, 23.3, plain("1a3a6a", .15, 0, 1), .05); line([(4.8, 1.75, 29.5), (4.8, 1.75, 6.2)], .07, neon(CYAN, 7)); [text("STAND BEHIND THE BALL", 4.97, .9, z, .72, neon(YEL, 4), deep=.01, turn=90) for z in (24, 11.8)]
# Boards that say when the doors close. The game writes on them.
for x, y, z, t in ((8.5, 6.2, 18, 0), (8.5, 6.2, -20, 0), (-9, 6.2, -26, 180), (-7, 6.2, 8, 180)):
    with at(x, y, z, t):
        box(0, 0, -.26, 7.4, 1.5, .4, plain("08070f", .25, 0, .8), .08); line([(-3.6, -.65, -.04), (3.6, -.65, -.04), (3.6, .65, -.04), (-3.6, .65, -.04)], .03, neon(ORG, 3), True); text("WRONG SIDE", 0, 0, -.5, .55, neon("ffb020", 4), PRESS, deep=.01, turn=180); [line([(k, .7, -.26), (k, 10, -.26)], .05, STEEL) for k in (-2.9, 2.9)]
# The way out: the escalator that only comes down, and the one that doesn't do anything.
STEP = 26 / 40
def on(t, x, up=0): return (x, 10 * t + up, 14 + 26 * t)
sheet([on(0, -18.8, -.02), on(1, -18.8, -.02), on(1, -14.0, -.02), on(0, -14.0, -.02)], plain("1c1a34", .35, .2, .5))
for s in (-1, 1):
    x = -16.4 + s * 2.6; prism([(13.7, -.3), (40.3, 9.9), (40.3, 11.5), (13.7, 1.3)], .4, plain("4c45a0", .25, .1, .8), 0, x, 0, 0) if False else None
    for lo, hi, m, w in ((-.3, 1.35, plain("3a3490", .2, 0, 1), .19),): sheet([(x + w * -s, 10 * t + h_, 14 + 26 * t) for t, h_ in ((0, lo), (1, lo), (1, hi), (0, hi))], m); sheet([(x + w * s, 10 * t + h_, 14 + 26 * t) for t, h_ in ((0, lo), (1, lo), (1, hi), (0, hi))], m)
    line([(x, 1.45, 13.8), (x, 11.45, 39.9)], .2, neon(LIME, 5)); line([(x - s * .22, .25, 14), (x - s * .22, 10.25, 40)], .05, neon(LIME, 7))
box(-9.05, 4.5, 28.25, 9.1, 9, 23.5, TILEB); box(-13.65, 4.5, 28.25, .1, 9, 23.4, TILES); box(-4.45, 4.5, 28.25, .1, 9, 23.4, TILES); line([(-13.6, 9.02, 16.45), (-4.5, 9.02, 16.45), (-4.5, 9.02, 40)], .08, neon(PINK, 6))
box(-9.05, .6, 16.2, 9.1, 1.2, .4, plain(YEL, .4), .05); [box(-13 + i * .9, .6, 15.98, .35, .95, .03, plain("14122a", .5), roll=25) for i in range(10)]; neon_sign("UP: OUT OF ORDER", -9.2, 3.4, 16.3, .8, ORG, 180, BUNGEE, 6, wide=9); neon_sign("SORRY", -9.2, 5.4, 16.3, .7, RED, 180, PACI, 5, wide=3); advert("oxygen", -5.9, 6.1, 16.3, 2.0, 180, CYAN)
# The hall at the top with the way to the lift.
box(-11.75, 8.45, 41.5, 14.5, 2.9, 3, GREY); sheet([(-19, 10, 43), (-4.5, 10, 43), (-4.5, 10, 40), (-19, 10, 40)], FLOOR); box(-11.75, 2.3, 50, 14.5, 9.2, 19.8, GREY); line([(-14, 9.95, 39.96), (-4.5, 9.95, 39.96), (-4.5, 9.95, 58)], .06, neon(CYAN, 7))
with at(-11.75, 10, 57.9, 180):
    box(0, 2, -.02, 4.4, 4, .16, plain("8ad0e8", .15, .3, .8)); line([(-2.3, 0, .1), (-2.3, 4.1, .1), (2.3, 4.1, .1), (2.3, 0, .1)], .1, neon(CYAN, 8)); line([(0, 0, .1), (0, 4, .1)], .04, BLACK); neon_sign("LIFT", 0, 4.75, .1, .7, CYAN, 0, BUNGEE, 8, PINK)
advert("watch", -18.8, 13, 50, 5, 90, ORG); advert("eyes", -11.75, 7.2, 39.8, 1, 180, PINK) if False else None; panel(-11.75, 16, 49, (-11.75, 10, 49), 12, 16, 900, "c8d8ff"); panel(-16, 14.5, 27, (-16, 5, 27), 5, 20, 700, "c8ffd8")
# People who have given up waiting.
for z, h, k in ((-16, LIME, None), (-18.4, PINK, YEL), (-36, "2f6cff", ORG)): person(18.2, .72, z, h, -90, hat=k, high=1.05)
person(-18.2, .72, -10.4, VIO, 90, hat=CYAN, high=1.05)
neon_sign("< TRAINS", 18.6, 6.9, 34, 1.3, LIME, -90, BUNGEE, 7)
