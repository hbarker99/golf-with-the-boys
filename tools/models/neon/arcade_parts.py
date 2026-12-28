"""Things in the arcade that move, each with its front towards -z. Built by to_game.py, which cuts them up by PARTS."""
from cyber import *
src = open(HERE + "/arcade_art.py").read(); exec(src[src.index("def claw_hand("):src.index("def claw(")]); exec(src[src.index("def rocket("):src.index("def big_shot(")])
PARTS = {}
def part(name):
    x = len(PARTS) * 60; PARTS[name] = x
    lamp(x - 6, 7, 6, 700, PINK, 2); lamp(x + 6, 7, -6, 700, CYAN, 2); lamp(x, 10, 0, 700, "fff0e0", 3); return at(x, 0, 0)
with part("claw"):          # its middle is the ball it holds
    with at(0, -1.7, 0): claw_hand()
with part("rocket"): rocket(0, 0, 90)
for n, c in (("paddle1", "3fd860"), ("paddle2", RED)):
    with part(n): lathe([(0, 0), (1.05, 0), (1.1, .12), (1.06, .42), (.9, .52), (.5, .5), (.42, .6), (.42, .95), (.36, 1.08), (0, 1.12)], plain(c, .2, 0, 1), n=32); ring(0, .3, 0, 1.1, .05, neon(c, 6))
with part("puck"): cyl(0, 0, 0, .5, .14, plain("f0d020", .3, 0, .6), bevel=.03); ring(0, .06, 0, .42, .03, neon(YEL, 9))
