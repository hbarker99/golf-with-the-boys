"""What takes the balls from one office hole to the next, for gadgets/office_ride.gd.
Everything has its nose along +y, and balls sit in two rows from y -0.3 backwards."""
from office_kit import *

HERE = Matrix.Identity(4)


def _wheels(places, r, wide, tyre, hub):
    for x, y in places:
        cyl(x - wide / 2, y, r, r, wide, tyre, .1, (0, 90, 0), 28)
        cyl(x + math.copysign(wide / 2 - .02, x) - .03, y, r, r * .5, .06, hub, 0, (0, 90, 0), 20)


def trolley():
    with part("ride", "cart", HERE, shade=0):
        red, grey = vinyl("e8744f", .35), steel("dfe4ea", .25)
        box(0, 0, .72, 2.7, 4.8, .2, red, .1)
        for x in (-1.3, 1.3): box(x, 0, .9, .14, 4.8, .5, red, .06)
        for y in (-2.35, 2.35): box(0, y, .9, 2.7, .14, .5, red, .06)
        _wheels([(x, y) for x in (-1.05, 1.05) for y in (-1.6, 1.6)], .42, .26, vinyl("22252c", .6), grey)
        tube([(-1.2, 2.35, 1), (-1.2, 2.7, 4.4), (1.2, 2.7, 4.4), (1.2, 2.35, 1)], .11, grey, smooth=False, sides=4)
        # The post, up at the front.
        kraft, tape = mat("cf9a5e", .9), mat("f3dcae", .6)
        place(box(0, 0, 0, 1.5, 1.2, 1.2, kraft, .05), -.45, 1.5, .92); place(box(0, 0, 0, 1.52, .22, 1.22, tape, .02), -.45, 1.5, .915)
        place(box(0, 0, 0, .9, 1, .8, kraft, .05), .75, 1.45, .92, (0, 0, 9)); place(box(0, 0, 0, 1.1, .8, .5, mat("93c3fa", .8), .05), -.4, 1.5, 2.13, (0, 0, -14))
        for i in range(5): place(box(0, 0, 0, .95, .62, .06, mat("fff6e0", .8), .01), .72, 1.42, 1.74 + i * .065, (0, 0, (8, -6, 14, 2, -10)[i]))
        text("POST", 0, -2.43, 1.15, .42, mat("fff6e0", .8), (90, 0, 0)); text("(mostly late)", 1.38, 0, 1.15, .34, mat("fff6e0", .8), (90, 0, 90))


def paper_plane():
    with part("ride", "cart", HERE, shade=0):
        nose, up = 3.2, .62
        for s in (-1, 1):
            # A wing, then the side of the keel under it.
            mesh([(0, nose, up), (s * .5, -2.6, up), (s * 2.9, -2.6, up + .45), (s * .16, nose - .3, up + .02)], [(0, 1, 2, 3)], mat("fff6e0", .8, "paper"))
            mesh([(0, nose, up), (s * .5, -2.6, up), (0, -2.6, -.5), (0, nose - .5, up - .25)], [(0, 1, 2, 3)], mat("f0e2c4", .8, "paper"))
            for i in range(5):
                y = 1.2 - i * .75; a, b = .1 + (nose - y) * .1, .16 + (nose - y) * .4
                mesh([(s * a, y, up + .035 + a * .16), (s * b * .92, y, up + .035 + b * .16), (s * b * .92, y - .07, up + .035 + b * .16), (s * a, y - .07, up + .035 + a * .16)], [(0, 1, 2, 3)], vinyl("93a9c4", .8))
        mesh([(-.5, -2.6, up), (.5, -2.6, up), (0, nose, up)], [(0, 1, 2)], mat("fff6e0", .8, "paper"))
        text("AGENDA", 1.25, -2.15, up + .28, .42, vinyl("e2412f"), (0, -10, 0))


def golf_cart():
    with part("ride", "cart", HERE, shade=0):
        cream, dark, seat = vinyl("fff1d0", .25), vinyl("22252c", .5), vinyl("7a3d22", .4)
        loft([(0, 2.55, .78, .8, .2), (0, 2.35, .92, 1.05, .42), (0, 1.5, 1.0, 1.18, .52), (0, 1.1, .82, 1.2, .34), (0, -.1, .72, 1.2, .2), (0, -2.5, .72, 1.2, .2)], cream, 32, 5)
        box(0, -1.25, .78, 2.5, 2.6, .12, dark, .04)
        for x in (-1.22, 1.22): box(x, -1.25, .85, .12, 2.6, .5, cream, .05)
        box(0, -2.5, .85, 2.5, .12, .5, cream, .05)
        box(0, .32, .9, 2.0, .7, .5, seat, .15); place(box(0, 0, 0, 2.0, .24, .95, seat, .1), 0, 0.02, 1.3, (8, 0, 0))
        for x in (-1.05, 1.05):
            for y0, y1 in ((1.5, 1.2), (-.12, -.2)): tube([(x, y0, 1.0), (x, y1, 3.3)], .06, steel(), smooth=False, sides=3)
        box(0, .5, 3.28, 2.5, 2.3, .16, vinyl("e2412f", .3), .07)
        tube([(-.5, 1.4, 1.3), (-.5, 1.0, 1.75)], .05, dark, smooth=False); ring(-.5, 1.0, 1.75, .3, .05, dark, (48, 0, 0))
        _wheels([(x, y) for x in (-1.12, 1.12) for y in (-1.7, 1.6)], .46, .34, dark, steel())
        for x in (-.7, .7): ball(x, 2.38, 1.02, .16, glow("fff0b8", 1.2), n=14, rings=8)
        text("THE BOSS'S. DO NOT.", 0, -2.58, 1.12, .24, vinyl("24384f"), (90, 0, 0))
        # His clubs come too.
        for i, c in enumerate(("e2412f", "3a7fd0", "ffb958")): tube([(.75 + i * .16, -.18, 1.0), (.75 + i * .16, -.32, 2.5)], .035, steel(), smooth=False); ball(.75 + i * .16, -.33, 2.6, .15, vinyl(c), n=12, rings=8)
