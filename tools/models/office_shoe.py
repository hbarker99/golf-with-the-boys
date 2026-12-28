"""A giant's shoe, with a leg in it."""
from office_kit import *


def shoe(p, id, laces="fff6e0"):
    """The heel at the origin and the toes along +y, as gadgets/shoe.gd has it."""
    leather, sole = vinyl(p["color"], .3), vinyl("24272d", .5)
    def foot():
        outline = [(-.05, 1.0), (.4, 1.42), (2, 1.5), (4.2, 1.42), (6, 1.66), (7.6, 1.68), (8.9, 1.25), (9.5, .7)]
        loft([(0, y, .2, w + .08, .2) for y, w in outline], sole, 28, 3)
        box(0, 1.5, 0, 2.7, 2.8, .42, sole, .12)
        loft([(0, .05, 1.5, .9, 1.1), (0, .35, 1.85, 1.3, 1.5), (0, 1.6, 1.98, 1.42, 1.66), (0, 3.2, 1.9, 1.4, 1.6), (0, 4.4, 1.55, 1.42, 1.25), (0, 5.8, 1.28, 1.56, .96), (0, 7.4, 1.2, 1.6, .86), (0, 8.7, 1.08, 1.22, .74), (0, 9.35, .95, .66, .5)], leather, 32, 2.5)
        ring(0, 1.95, 3.35, 1.18, .26, leather, (-14, 0, 0), (1, 1.15, 1))
        for i in range(4):
            y = 3.7 + i * .62; z = 3.36 - i * .37
            tube([(-.72, y, z - .16), (0, y + .06, z + .12), (.72, y, z - .16)], .1, vinyl(laces, .7))
        for s in (-1, 1): tube([(0, 3.5, 3.5), (s * .8, 3.6, 3.75), (s * 1.15, 3.9, 3.3), (s * .5, 3.8, 3.35), (0, 3.6, 3.5)], .1, vinyl(laces, .7))
        cyl(0, 1.95, 2.9, 1.02, 3.4, vinyl(p.get("sock", "e2412f"), .8), .1, n=24)
    def leg():
        cloth = mat(p.get("trousers", "3a5f8f"), .8)
        lathe(0, 1.95, 0, [(1.7, 5.0), (2.0, 4.95), (2.06, 5.1), (2.05, 5.8), (2.0, 5.9), (1.9, 9), (1.98, 13), (2.15, 16), (2.1, 18), (2.5, 27)], cloth, 32)
    if p["does"] == "tap":
        with part(id, "foot", Matrix.Identity(4)): foot()
        with part(id): leg()
    else:
        with part(id, "foot", Matrix.Identity(4)): foot(); leg()
