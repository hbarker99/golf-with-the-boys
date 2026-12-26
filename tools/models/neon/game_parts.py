"""What moves inside the game, and Kevin Junior. Built by to_game.py, which cuts them up by PARTS. The head has the same shape as in kid_mouth.gd, so what you see is what the ball hits."""
from kit import *
PARTS = {}; BRIGHT = 1.25
def part(name): x = len(PARTS) * 80; PARTS[name] = x; return at(x, 0, 0)
def light(x): panel(x - 30, 22, 20, (x, 7, 0), 20, 14, 11000, "fff0e0"); panel(x - 26, 0, -24, (x, 6, 0), 18, 12, 6500, "ff7ad0"); panel(x - 10, 34, -14, (x, 10, 0), 20, 14, 5000, "8ac8ff"); lamp(x - 9, 4.5, 0, 500, "ffb090", 1)
ROUND = 48; FRONT, HIGH, HY, HX = -5.5, 4.5, 2.8, 3.1; HEAD = Vector((3.4, 7.6, 0)); SKULL = Vector((10.0, 11.5, 8.8))
SKIN = mat("skin", Base_Color=lin("f0a988"), Roughness=.5); HAIR = plain("7a3a1a", .7); CAP = plain("ff2d8a", .75); LIPS = plain("e84058", .3, 0, .7); TONGUE = plain("ff6a8e", .3, 0, .6)
def lip(i, x, out=0.0, drop=0.0): t = math.tau * i / ROUND; return Vector((x, HIGH - drop + math.cos(t) * (HY + out), math.sin(t) * (HX + out)))
def skin(rings, m, hole=None, steps=1):
    b = bmesh.new(); rows = []
    for r in range(len(rings) - 1):
        for s in range(steps + (r == len(rings) - 2)): a = s / steps; rows.append([b.verts.new(G(*(rings[r][i].lerp(rings[r + 1][i], a)))) for i in range(ROUND)])
    for p, q in zip(rows, rows[1:]):
        for i in range(ROUND):
            j = (i + 1) % ROUND; f = (p[i], p[j], q[j], q[i]); c = sum((v.co for v in f), Vector()) / 4
            if hole and hole(c.x, c.z, -c.y): continue
            b.faces.new(f).smooth = True
    me = bpy.data.meshes.new("skin"); b.to_mesh(me); b.free(); me.materials.append(m); return add(me)
with part("kid"):
    start = [lip(i, FRONT, .3) for i in range(ROUND)]; rings = [start]
    for r in range(1, 17):
        row = []
        for p in start:
            d = p - HEAD; f = Vector((d.x / SKULL.x, d.y / SKULL.y, d.z / SKULL.z)).normalized().slerp(Vector((.9998, .02, 0)).normalized(), r / 16); row.append(HEAD + Vector((f.x * SKULL.x, f.y * SKULL.y, f.z * SKULL.z)))
        rings.append(row)
    skin(rings, SKIN)
    X0 = PARTS["kid"]; bowl = [[Vector((-math.cos(math.tau * i / ROUND) * w, y, math.sin(math.tau * i / ROUND) * w)) for i in range(ROUND)] for w, y in ((1.7, 0), (2.6, .45), (3.7, 1.05), (4.7, 1.55), (4.7, 7.2), (3.4, 8.8), (.1, 9.4))]
    throat = [[lip(i, FRONT) for i in range(ROUND)], []]
    for i in range(ROUND): e = lip(i, 0, 0, .15); e.x = -math.sqrt(4.7 ** 2 - e.z ** 2) + .1; throat[1].append(e)
    skin(throat, plain("c23a50", .4)); skin(bowl, plain("a82840", .45), lambda x, y, z: x < 0 and y > 1.55 and math.hypot(z / HX, (y - HIGH + .15) / HY) < 1, 12)
    with at(-3.1, 1.12, 0, 0, 0, -24): ball(0, 0, 0, (2.0, .22, 1.7), TONGUE)
    b = lambda x, y, z, r, m, t=None: ball(x, y, z, r, m, t, 48)
    line([tuple(lip(i, FRONT, .3)) for i in range(0, ROUND, 2)], .42, LIPS, True)
    q = random.Random(9)
    for s in (-1, 1):
        b(-4.0, 11.6, s * 3.3, 2.1, plain("ffffff", .08, 0, 1)); b(-3.6, 12.9, s * 3.3, (1.75, 1.0, 2.3), SKIN)
        line([(-5.2, 14.0, s * 1.6), (-5.0, 15.0, s * 3.2), (-3.6, 14.9, s * 5.4)], .5, plain("4a2414", .8)); b(3.4, 8.0, s * 8.9, (1.8, 2.4, 1.2), SKIN); b(2.6, 8.0, s * 9.4, (1.0, 1.5, .8), plain("d8806a", .5)); b(-3.35, 7.5, s * 5.2, (1.75, 1.7, 2.1), plain("f2a288", .5))
        for i in range(6): b(-5.45 + (i % 3) * .34, 9.0 - (i // 3) * .75 - (i % 2) * .25, s * (4.0 + (i % 3) * .75), (.12, .16, .18), plain("c87a56", .6))
        for i in range(34): a = q.uniform(.1, 2.6); b(3.4 - 9.4 * math.cos(a) * (.85 if a < .9 else 1), q.uniform(13.4, 15.0) if a < .9 else q.uniform(8.6, 14), s * 8.6 * math.sin(a), (.9, 1.7, 1.0) if a > .9 else (.7, 1.3, 1.1), HAIR, Matrix.Rotation(q.uniform(-.5, .5), 4, "Y"))
    b(-6.4, 9.6, 0, (1.4, 1.2, 1.4), SKIN)
    b(4.2, 14.4, 0, (9.8, 6.2, 8.9), CAP); b(14.5, 13.0, 0, (5.8, .55, 5.6), CAP); b(4.2, 20.6, 0, (.9, .5, .9), plain("ffd21f", .5)); [line([(4.2 + 9.86 * math.cos(t) * math.cos(a), 14.4 + 6.24 * math.sin(t), 8.96 * math.cos(t) * math.sin(a)) for t in [k * math.pi / 2 / 9 for k in range(10)]], .06, plain("b01a60", .7)) for a in [k * math.tau / 6 + .5 for k in range(6)]]
    line([(4.2 + 9.7 * math.cos(a), 14.1, 8.85 * math.sin(a)) for a in [k * math.tau / 32 for k in range(32)]], .28, plain("c01c68", .7), True)
    cyl(6, -2.6, 0, 3.6, 8, SKIN); b(9, -12.5, 0, (11, 9.5, 19), plain("2f6cff", .85)); line([(6 + 7 * math.cos(a), -3.9 + .9 * math.cos(a), 9 * math.sin(a)) for a in [k * math.tau / 28 for k in range(28)]], 1.7, plain("2f6cff", .85), True)
    for s in (-1, 1): line([(-1.2, -4.6, s * 2.2), (-2.4, -8.2, s * 2.4), (-2.6, -10.4, s * 2.3)], .22, plain("f4f0ff", .5))
    with at(-3.6, -10.0, 0, -90): text("KEVIN JR", 0, 0, 0, 2.2, plain("ffd21f", .5), PRESS, deep=.4)
light(PARTS["kid"])
with part("kid-lip"): box(0, HY / 2, 0, .7, HY, HX * 2, LIPS, .08)          # one half of the shut mouth, standing up
light(PARTS["kid-lip"])
with part("kid-teeth"): [box(-.35, .1, k * .68, .5, 1.5, 1.25, plain("fff8e0", .12, 0, 1), .16) for k in (-1, 1)]
light(PARTS["kid-teeth"])
with part("kid-iris"):       # looks along -z, round the middle of the eye
    ball(0, 0, -1.3, 1.0, plain("3f9f62", .15, 0, 1)); ball(0, 0, -1.98, (.58, .58, .45), plain("050508", .05, 0, 1)); ball(.34, .42, -2.22, .2, neon(WHITE, 6))
light(PARTS["kid-iris"])
