"""The rooftops as the game has them: the picture's roofs, and what the pictures never showed. Built by to_game.py."""
import roofs_art
from roofs_art import *
ROUND = (25, 6, 0)      # where the wet roofs' reflections are drawn from
def stretch(x, y, z):
    if -24 < x < 74 and -36 < z < 68: return f"at{int((x + 24) // 33)}{int((z + 36) // 35)}"
    return "far" + str(int((math.atan2(z, x - 25) / math.tau + .5) * 7.99))
cat(17, -20.5); ball(17 - 3.0, 2.2 + 5.7, -19.6, 1.3, FUR)
# The dish, in just the shape that the ball rolls on: see gadgets/roof_dish.gd.
R, MID, NEAR, FARTHEST = 9.0, 1.7, 2.5, 5.2
def rim(a): return NEAR + (FARTHEST - NEAR) * (.5 - .5 * math.cos(a))
def bowl(r_, a): return rim(a) * ((r_ - MID) / (R - MID)) ** 1.7
def loop(points, m, faces): 
    b = bmesh.new(); v = [b.verts.new(G(*p)) for p in points]; [b.faces.new([v[i] for i in f]) for f in faces]; return put(mesh(b, "dish", 40), m)
N = 48; turns = [math.tau * i / N for i in range(N)]
with at(50, .6, -16):
    rows = [MID + (R - MID) * i / 9 for i in range(10)]
    loop([(math.sin(a) * r_, bowl(r_, a), math.cos(a) * r_) for r_ in rows for a in turns], plain("e8ecff", .28, .35, .6), [(i * N + k, i * N + (k + 1) % N, (i + 1) * N + (k + 1) % N, (i + 1) * N + k) for i in range(9) for k in range(N)])
    loop([(math.sin(a) * R, h_, math.cos(a) * R) for h_ in (0, 1) for a in turns] and [(math.sin(a) * R, rim(a) if t else 1.6, math.cos(a) * R) for t in (0, 1) for a in turns], plain("9aa0d0", .3, .3, .6), [(k, (k + 1) % N, N + (k + 1) % N, N + k) for k in range(N)])
    square = lambda a: 9.3 / max(abs(math.sin(a)), abs(math.cos(a)))
    loop([(math.sin(a) * (square(a) if t else R), 1.6, math.cos(a) * (square(a) if t else R)) for t in (0, 1) for a in turns], felt("felt-dish", G1, G2), [(k, (k + 1) % N, N + (k + 1) % N, N + k) for k in range(N)])
    cyl(0, -.05, 0, 1.75, .04, plain("14102c", .6))
    for r_, w, p in ((3.4, .05, 5), (5.4, .05, 5), (7.4, .05, 5), (R, .1, 8)): line([(math.sin(a) * r_, bowl(r_, a) + (.0 if r_ == R else -.02), math.cos(a) * r_) for a in turns], w, neon(LIME, p), True)
    for a in turns[::2]: line([(math.sin(a) * r_, bowl(r_, a) - .015, math.cos(a) * r_) for r_ in rows], .03, plain("6a70a8", .4, .5))
    for i in range(3): a = math.tau * (i + .5) / 3; line([(math.sin(a) * R, rim(a), math.cos(a) * R), (0, 11, 0)], .13, STEEL)
    lathe([(.2, -.8), (.75, -.5), (.85, .1), (.4, .6), (0, .7)], plain("ffffff", .3, 0, .8), 0, 11.1, 0); ball(0, 10.1, 0, .3, neon(RED, 14)); lamp(0, 9.4, 0, 260, "ffb0c0", .4); [ring(0, 9.2 - k * 1.5, 0, .5 + k * .5, .04, neon(CYAN, 6 - k)) for k in range(4)]; lamp(0, 5.6, 2, 220, "d8ffe8", 1)
prism([(0, 0), (-5.7, .9), (-5.7, .5), (0, -.1)], 4.4, plain("6a62b8", .4, .3), .0, 50, 2.2, -1.6); [line([(50 + s * 2.2, 2.25, -1.6), (50 + s * 2.2, 3.15, -7.3)], .07, neon(VIO, 8)) for s in (-1, 1)]
prism([(5.1, 0), (-5.1, 1.224), (-5.1, .33), (5.1, -.9)], .3, plain("2a6a9a", .3, 0, .6), .04, 17.45, 1.95, 2)
# The glass lift you came up in.
with at(-11.8, 0, 57.4):
    box(0, .1, 0, 2.4, .2, 4, plain("3a3468", .3, .5), .04); box(0, 4.9, 0, 2.5, .3, 4.1, plain("3a3468", .3, .5), .05); box(-.9, 2.5, 0, .1, 4.6, 3.8, neon("bfeaff", .9))
    for sx in (-1, 1):
        for sz in (-1, 1): line([(sx * 1.2, .1, sz * 2), (sx * 1.2, 4.9, sz * 2)], .08, neon(CYAN, 7))
    for k in range(3): line([(1.22, 1.2 + k * 1.2, -2), (1.22, 1.2 + k * 1.2, 2)], .035, STEEL)
    person(-.3, .2, 1.1, "c86ad8", 90, high=1.25); neon_sign("LIFT", 1.3, 4.2, 0, .9, WHITE, 90, BUNGEE, 6, CYAN); lamp(.2, 4.2, 0, 120, "bfeaff", .5)
neon_sign("VERY GOOD FISH", -13.3, -6, 50, 2.2, ORG, -90, PACI, 7, PINK); neon_sign("NO SIGNAL", 33.8, -2, -22, 1.9, LIME, -90, BUNGEE, 7, CYAN)
# Company, and what floats about.
person(8.4, 3.1, 20, "ff7a4a", 20, hat=CYAN, high=1.2); cyl(.5, 1.6, 13, 1.97, 1.2, plain("3a2a5a", .6)); ring(.5, 1.1, 13, 2.0, .05, neon(CYAN, 5))
holo_golfer(-10, -14, -72, 4.2, 20, CYAN); holo_koi(39, 13.5, -48, 2.2, 160, ORG); holo_koi(-32, 10, 30, 2.4, 60, CYAN)
for x, z, c in ((-1.5, 50, "ff9ad8"), (50, 0, "a0c8ff"), (9, 18, "9ac8ff"), (14, -10, "ffb0e0")): panel(x, 20, z + 6, (x, 0, z), 16, 16, 1500, c)
