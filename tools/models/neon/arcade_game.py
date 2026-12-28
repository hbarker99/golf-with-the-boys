"""The arcade as the game has it: the picture's arcade, and what the pictures never showed. Built by to_game.py."""
import arcade_art
from arcade_art import *
from cyber import advert, ad_look, WIDE_ADS
PICTURES = {f"screen-{i}": f"{ART}screen-{i}.png" for i in range(4)} | {"backglass": ART + "backglass.png", "carpet": ART + "carpet.png"}
BRIGHT = 1.3
def stretch(x, y, z): return ("l" if x < -11 else "r" if x > 11 else "m") + ("a" if z < -11 else "c" if z > 5 else "b")
# The sign that fell over and makes a ramp, up to the slot.
CREAM = plain("d8ccd8", .4, 0, .4)
prism([(4, 0), (-4, 1.2), (-4, .9), (4, -.2)], 4.4, CREAM, 0, 16, 0, -19, -90); box(21.75, .6, -19, 3.5, 1.2, 4.4, plain("8a6aa8", .4, 0, .4), .0); box(20.9, 1.1, -19, 1.8, .19, 4.4, CREAM)
for s in (-1, 1): line([(12, .05, -19 + s * 2.2), (20, 1.24, -19 + s * 2.2), (22, 1.24, -19 + s * 2.2)], .075, neon(RED, 5))
with at(16, .605, -19, -90, -81.5): text("ORDER", 0, -1.55, .01, 1.05, plain("e01838", .4), deep=.005); text("OUT OF", 0, .05, .01, 1.05, plain("e01838", .4), deep=.005); text("sorry", 1.1, 1.35, .01, .62, plain("4a2a8a", .4), PACI, deep=.005)
# A strip of tickets that you can roll up on to the table.
TICKET = plain("ffb040", .5)
prism([(3.75, 0), (-3.75, 1.2), (-3.75, 1.0), (3.75, -.1)], 6.4, TICKET, 0, -.25, 0, -.75, 90)
with at(-.25, .605, -.75, 90, -80.9):
    for k in (-1, 0, 1): text("ADMIT ONE", 0, k * 2.4 - .3, .01, .8, plain("a01848", .5), deep=.005); [box(-3 + i * .4, k * 2.4 + 1.2, .008, .2, .06, .01, plain("a01848", .5)) for i in range(16)] if k < 1 else None
# The rest of the hockey table.
box(-13, .83, 3.25, 18, 1.64, .5, plain("1a5a9a", .2, 0, 1), .05); [line([(x, 1.205, -4.1), (x, 1.205, 2.6)], .035, neon(h, 3)) for x, h in ((-13, RED), (-17.5, "4a6aff"), (-8.5, "4a6aff"))]; line([(-13 + 1.4 * math.cos(a), 1.205, -.75 + 1.4 * math.sin(a)) for a in [i * math.tau / 28 for i in range(28)]], .035, neon(RED, 3), True)
for s in (-1, 1): line([(-22, 1.66, -.75 + s * 3.6), (-4, 1.66, -.75 + s * 3.6)], .05, neon(CYAN, 7))
line([(-22, .1, 3.52), (-4, .1, 3.52)], .06, neon(PINK, 7)); [ball(x, .8, 3.5, .1, neon(YEL if i % 2 else WHITE, 9)) for i, x in enumerate([-21.4 + k * .8 for k in range(22)])]
# The lines between the dance pads.
for k in range(4): q = (k - 1.5) * 3.6; line([(27.5 + q, .015, 8.6), (27.5 + q, .015, 19.4)], .045, neon(WHITE, 5)); line([(22.1, .015, 14 + q), (32.9, .015, 14 + q)], .045, neon(WHITE, 5))
# Signs, adverts and two regulars.
neon_sign("INSERT BALL", -12, 6.6, -25.7, 2.6, PINK, 0, BUNGEE, 7, CYAN); neon_sign("SNACKS", -28.5, 6.4, -25.7, 1.5, LIME, 0, BUNGEE, 7)
for n, x, y, z, w, t, h in (("kevin", -20, 5.2, 25.9, 8, 180, CYAN), ("mum", -30.5, 4.8, 25.9, 3.4, 180, YEL), ("nan", -5, 5.2, 25.9, 8, 180, PINK), ("buy", 28.5, 5.2, 25.9, 7, 180, LIME), ("watch", -33.9, 6.2, 3, 7, 90, ORG), ("soup", -33.9, 6.2, -12, 7, 90, PINK), ("insure", 33.9, 6.6, 0, 7, -90, CYAN), ("cheer", 3.2, 5.0, -25.9, 3.2, 0, YEL), ("sleep", 28.5, 10.4, -25.9, 5, 0, VIO)): advert(n, x, y, z, w, t, h, 1.5)
person(-12, 1.62, 18, "2f6cff", 60, hat=ORG, high=1.25); person(12, 1.62, 13, PINK, -130, high=1.25)
# The backs of the machines, which is all you see of them from the back aisle's other side.
STICKERS = ("NOT THIS\nSIDE", None, "WIRES.\nDON'T.", None, "PROPERTY\nOF MUM", None, "MIND\nTHE GOLF", None, "YOU'RE\nLOST", None, "THIS ONE\nWORKED", None, "PLEASE\nSTOP", None, "HELLO", None)
POSTERS = ("dentist", "kevin", "bank", "nan", "caddy", "watch", "oxygen", "soup")
def back(x, z, turn, i):
    h = COL[i % 6]
    with at(x, 0, z, turn + 180):
        box(0, 2.0, 1.46, 2.9, 3.4, .04, plain(("5a3088", "2a52a8", "9a741c", "2a8a5a", "7038b0", "a84a24")[i % 6], .45), .02); [box(0, .55 + k * .16, 1.485, 1.9, .06, .02, BLACK) for k in range(4)]
        [ball(sx * 1.3, y, 1.48, .05, STEEL) for sx in (-1, 1) for y in (.45, 3.55)]; w = STICKERS[i % 16]; tilt = ((i * 37) % 11) - 5
        if w:
            with at(0, 2.35, 1.484, 0, 0, tilt): box(0, 0, 0, 2.5, 1.5, .02, plain("f0e6d8", .6), .0); [text(q, 0, (.31 if n == 0 else -.31) if "\n" in w else 0, .012, .4 if len(q) > 7 else .5 if len(q) > 6 else .62, plain(("a01848", "20308a", "a04a10")[i % 3], .5), deep=.004) for n, q in enumerate(w.split("\n"))]
        else: name = POSTERS[i // 2 % 8]; wide = name in WIDE_ADS; screen(0, 2.35, 1.49, 2.6 if wide else 1.25, 2.6 * 9 / 16 if wide else 2.5, ad_look(name, 1.1))
for i in range(10): back(-16.5 + (i - 4.5) * 3.5, 5, 0, i)
for i in range(4): back(14 + (i - 1.5) * 3.5, 5, 0, i + 10)
for i in range(16): back(6 + (i - 7.5) * 3.5, -10.5, 180, 15 - i)
