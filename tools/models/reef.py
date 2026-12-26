"""Everything that lives round the glass tube: coral heads, kelp, fish, the shark, the turtle,
Splash the cleaning robot and the shipwreck. Colours are painted into the corners, and the
alpha of each corner says how rough it is (1 is matt).
Usage: python tools/models/reef.py courses/models   (needs pip install bpy)"""
import math, random, sys
import bpy, bmesh
from mathutils import Euler, Matrix, Vector, noise
OUT = sys.argv[1]
V = Vector
bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene


def lin(h, k=1.0):
    c = [int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)]
    return V([k * (v / 12.92 if v <= .04045 else ((v + .055) / 1.055) ** 2.4) for v in c])


class Model:
    """Parts are added with a colour, or a function from place and facing to a colour."""
    def __init__(self): self.v, self.f, self.c, self.s = [], [], [], []

    def add(self, mesh, matrix=Matrix(), color="ffffff", rough=.8, smooth=True):
        start = len(self.v); turn = matrix.to_3x3().inverted_safe().transposed(); flip = matrix.determinant() < 0
        mesh.update()
        paint = color if callable(color) else (lambda p, n, c=lin(color): c)
        self.v += [matrix @ v.co for v in mesh.vertices]
        shades = [paint(v.co, (turn @ v.normal).normalized()) for v in mesh.vertices]
        for face in mesh.polygons:
            ids = list(face.vertices)[::-1 if flip else 1]
            self.f.append([start + i for i in ids]); self.s.append(smooth and face.use_smooth)
            self.c.append([(*shades[i], rough) for i in ids])
        return self

    def join(self, other, matrix=Matrix()):
        start = len(self.v); self.v += [matrix @ v for v in other.v]
        self.f += [[start + i for i in f] for f in other.f]; self.c += other.c; self.s += other.s

    def shade(self, fn):
        """Darkens or tints every corner by its place."""
        self.c = [[(*(V(c[:3]) * fn(self.v[i])), c[3]) for i, c in zip(f, cs)] for f, cs in zip(self.f, self.c)]

    def save(self, name, less=1.0, sharp=45):
        m = bpy.data.meshes.new(name); m.from_pydata(self.v, [], self.f)
        paint = m.color_attributes.new("Color", "FLOAT_COLOR", "CORNER")
        for f, cs, s in zip(m.polygons, self.c, self.s):
            f.use_smooth = s
            for k, c in zip(f.loop_indices, cs): paint.data[k].color = c
        m.validate(); m.set_sharp_from_angle(angle=math.radians(sharp))
        o = bpy.data.objects.new(name, m); scene.collection.objects.link(o)
        if less < 1: o.modifiers.new("less", "DECIMATE").ratio = less
        for each in bpy.data.objects: each.select_set(each == o)
        bpy.context.view_layer.objects.active = o
        bpy.ops.export_scene.gltf(filepath=f"{OUT}/reef-{name}.glb", export_format="GLB", use_selection=True, export_apply=True,
                                  export_materials="NONE", export_vertex_color="ACTIVE", export_texcoords=False)
        print(name, int(sum(len(f) - 2 for f in self.f) * less), "triangles"); bpy.data.objects.remove(o)


def shape(kind, **k):
    m = bpy.data.meshes.new(kind); b = bmesh.new(); getattr(bmesh.ops, "create_" + kind)(b, **k)
    for f in b.faces: f.smooth = kind != "cube"
    b.to_mesh(m); b.free(); return m
def raw(points, faces, smooth=True):
    m = bpy.data.meshes.new("raw"); m.from_pydata(points, [], faces)
    for f in m.polygons: f.use_smooth = smooth
    b = bmesh.new(); b.from_mesh(m); bmesh.ops.recalc_face_normals(b, faces=b.faces); b.to_mesh(m); b.free(); return m
def flat(points, faces):
    """Left as it is, because it is seen from both sides."""
    m = bpy.data.meshes.new("flat"); m.from_pydata(points, [], faces)
    for f in m.polygons: f.use_smooth = True
    return m
CUBE = shape("cube", size=1)
BALL = shape("uvsphere", u_segments=20, v_segments=12, radius=1)
DOT = shape("icosphere", subdivisions=1, radius=1)
ROD = shape("cone", cap_ends=True, segments=16, radius1=1, radius2=1, depth=1)
def put(at, size=(1, 1, 1), turn=(0, 0, 0)): return Matrix.LocRotScale(V(at), Euler(turn), V(size) if hasattr(size, "__len__") else V((size,) * 3))
def pipe(points, radius, sides=6):
    """A tube through points, `radius` a number or one for each."""
    points = [V(p) for p in points]; vs, fs, side = [], [], None
    for i, p in enumerate(points):
        way = (points[min(len(points) - 1, i + 1)] - points[max(0, i - 1)]).normalized()
        side = way.orthogonal().normalized() if side is None else (side - way * side.dot(way)).normalized()
        up = way.cross(side); r = radius[i] if hasattr(radius, "__len__") else radius
        vs += [p + (side * math.cos(math.tau * k / sides) + up * math.sin(math.tau * k / sides)) * r for k in range(sides)]
    for i in range(len(points) - 1):
        fs += [(i * sides + k, i * sides + (k + 1) % sides, (i + 1) * sides + (k + 1) % sides, (i + 1) * sides + k) for k in range(sides)]
    n = len(vs); fs += [tuple(range(sides))[::-1], tuple(range(n - sides, n))]; return raw(vs, fs)
def loft(secs, seg=20, steps=5):
    """A smooth body through sections (along, up, half width, half height)."""
    n = len(secs); rows = []
    for a in range(n - 1):
        p = [secs[max(0, min(n - 1, a + d))] for d in (-1, 0, 1, 2)]
        for s in range(steps + (a == n - 2)):
            t = s / steps; rows.append([.5 * (2 * p[1][k] + (p[2][k] - p[0][k]) * t + (2 * p[0][k] - 5 * p[1][k] + 4 * p[2][k] - p[3][k]) * t * t + (3 * p[1][k] - p[0][k] - 3 * p[2][k] + p[3][k]) * t ** 3) for k in range(4)])
    vs = [(max(.002, w) * math.cos(math.tau * j / seg), y, z + max(.002, h) * math.sin(math.tau * j / seg)) for y, z, w, h in rows for j in range(seg)]
    fs = [(i * seg + j, i * seg + (j + 1) % seg, (i + 1) * seg + (j + 1) % seg, (i + 1) * seg + j) for i in range(len(rows) - 1) for j in range(seg)]
    return raw(vs, fs + [tuple(range(seg))[::-1], tuple(range((len(rows) - 1) * seg, len(rows) * seg))])
def fin(outline, thick):
    """A fin with a thick middle and thin edges. Outline in (along, up)."""
    n = len(outline); mid = sum((V(p) for p in outline), V((0, 0))) / n
    vs = [(0, y, z) for y, z in outline] + [(s * thick, mid.x + (y - mid.x) * .6, mid.y + (z - mid.y) * .6) for s in (-1, 1) for y, z in outline]
    fs = [tuple(range(n, 2 * n))[::-1], tuple(range(2 * n, 3 * n))]
    for i in range(n): j = (i + 1) % n; fs += [(i, j, n + j, n + i), (j, i, 2 * n + i, 2 * n + j)]
    return raw(vs, fs)
def two(top, belly, at=.0, soft=.35):
    a, b = lin(top), lin(belly)
    def paint(p, n): t = max(0, min(1, (n.z - at) / soft + .5)); return b.lerp(a, t * t * (3 - 2 * t))
    return paint


# ---- Coral ----------------------------------------------------------------------------
COLORS = ["ff5d73", "ff8c3a", "e255a8", "9b5cf0", "2fc4b8", "ffc93a", "ff7fb0"]
def tips(h, high, pale=.55):
    c = lin(h); w = c.lerp(V((1, 1, 1)), pale)
    return lambda p, n: (c * .5).lerp(c, min(1, p.z / high * 1.6)).lerp(w, max(0, p.z / high - .62) * 1.6)
def antler(h, seed):
    q = random.Random(seed); made = Model()
    def grow(p, d, l, r, n):
        e = p + d * l * .5 + V((q.uniform(-.06, .06), q.uniform(-.06, .06), .02)); f = e + (d + V((q.uniform(-.2, .2), q.uniform(-.2, .2), .12))) * l * .5
        made.add(pipe([p, e, f], [r, r * .85, r * (.72 if n else .45)], 5), color=tips(h, 1.5), rough=.75)
        for _ in range(q.choice([2, 2, 3]) if n else 0): grow(f, (d + V((q.uniform(-1, 1), q.uniform(-1, 1), q.uniform(-.1, .5))) * .55).normalized(), l * q.uniform(.7, .9), r * .72, n - 1)
    for _ in range(3): grow(V((0, 0, -.1)), V((q.uniform(-.8, .8), q.uniform(-.8, .8), 1)).normalized(), .6, .12, 2)
    return made
def fan(h, seed):
    q = random.Random(seed); made = Model()
    def grow(p, a, l, r, n):
        e = p + V((math.sin(a), q.uniform(-.05, .05), math.cos(a))) * l
        made.add(pipe([p, e], [r, r * .8], 4), color=tips(h, 2.0, .3), rough=.8)
        for d in (-.36, .3) if n else (): grow(e, a + d + q.uniform(-.15, .15), l * q.uniform(.8, .95), r * .78, n - 1)
    for a in (-.45, .1, .55): grow(V((0, 0, -.05)), a, .45, .07, 4)
    return made
def sponge(h, seed):
    q = random.Random(seed); vs, fs = [], []
    for _ in range(5):
        a, r, high, w = q.uniform(0, 6.3), q.uniform(.1, .42), q.uniform(.7, 1.7), q.uniform(.15, .25); tilt = V((math.cos(a), math.sin(a), 0)); n = len(vs)
        for t, s in ((0, .8), (.5, .95), (1, 1.2), (1.0, .85), (.7, .65)): vs += [tilt * (r + .25 * high * t * t) + V((math.cos(j * math.tau / 9) * w * s, math.sin(j * math.tau / 9) * w * s, high * t)) for j in range(9)]
        fs += [(n + i * 9 + j, n + i * 9 + (j + 1) % 9, n + i * 9 + 9 + (j + 1) % 9, n + i * 9 + 9 + j) for i in range(4) for j in range(9)] + [tuple(n + 36 + j for j in range(9))]
    c = lin(h); return Model().add(flat(vs, fs), color=lambda p, n: c * (.35 + .65 * min(1, p.z * 1.1)), rough=.85)
def table(h, seed):
    vs = []; o = V((seed, 0, 0)); m = 18
    for r, z in ((.17, -.1), (.12, .4), (.32, .62), (1.0, .74), (1.35, .8), (1.3, .88), (.6, .85), (.03, .81)):
        for j in range(m): w = V((math.cos(j * math.tau / m), math.sin(j * math.tau / m), 0)); vs.append(w * r * (1 + (.3 if r > .5 else 0) * noise.noise(w * 2 + o)) + V((0, 0, z)))
    c = lin(h); return Model().add(raw(vs, [(i * m + j, i * m + (j + 1) % m, i * m + m + (j + 1) % m, i * m + m + j) for i in range(7) for j in range(m)]), color=lambda p, n: (c * .35).lerp(c.lerp(V((1, 1, 1)), .25 * max(0, p.xy.length - .7)), max(0, min(1, n.z + .35))), rough=.85)
def big_table(h, seed):
    """The same up close: a wavy plate, with rings that it has grown in and little cups all over."""
    q = random.Random(seed); vs = []; o = V((seed, 0, 0)); m = 56; c = lin(h); white = V((1, 1, 1))
    prof = [(.20, -.1), (.13, .2), (.15, .45), (.34, .63), (.7, .71), (1.05, .76), (1.33, .82), (1.36, .86), (1.30, .89)] + [(1.24 - .11 * k, .865 + (.018 if k % 2 else -.012) - .004 * k) for k in range(11)] + [(.02, .83)]
    for r, z in prof:
        for j in range(m): a = j * math.tau / m; w = V((math.cos(a), math.sin(a), 0)); rim = max(0, r - .4); vs.append(w * r * (1 + (.34 * noise.noise(w * 1.6 + o) + .07 * noise.noise(w * 6 + o)) * min(1, rim * 1.6)) + V((0, 0, z + rim * .22 * noise.noise(w * 2.6 - o))))
    n = len(prof); fs = [(i * m + j, i * m + (j + 1) % m, i * m + m + (j + 1) % m, i * m + m + j) for i in range(n - 1) for j in range(m)]
    def paint(p, nn):
        r = p.xy.length; ring = .5 + .5 * math.cos(r * math.tau / .22); top = max(0, min(1, nn.z * 1.6 + .2)); under = c * (.30 + .10 * math.sin(math.atan2(p.y, p.x) * 24))
        return under.lerp((c * (.62 + .30 * ring)).lerp(white, .5 * max(0, min(1, (r - 1.08) * 4)) + .10 * noise.noise(p * 9)), top)
    made = Model().add(raw(vs, fs), color=paint, rough=.85)
    for _ in range(46): a, r = q.uniform(0, 6.3), 1.12 * math.sqrt(q.random()); at = V((r * math.cos(a), r * math.sin(a), .85)); made.add(pipe([at, at + V((0, 0, q.uniform(.05, .13)))], [.045, .035], 6), color=lambda p, nn: c.lerp(white, .45), rough=.8)
    return made
def brain(h, seed):
    c = lin(h); m = shape("icosphere", subdivisions=3, radius=.6)
    for v in m.vertices: v.co *= 1 + .1 * noise.noise(v.co * 2 + V((seed, 0, 0)))
    return Model().add(m, put((0, 0, .1), (1, 1, .8)), lambda p, n: c * (.55 + .75 * abs(noise.noise(p * 7))) * (.5 + .5 * max(0, n.z)), .8)
KINDS = [antler("ff5d73", 1), antler("ff8c3a", 2), antler("e255a8", 3), fan("9b5cf0", 4), fan("ff5d73", 5), fan("ffc93a", 6), sponge("2fc4b8", 7), sponge("ff8c3a", 8), sponge("e255a8", 9), table("9b5cf0", 10), table("ff7fb0", 11), table("2fc4b8", 12), brain("ffc93a", 13), brain("6fcf6a", 14)]
def rock(r, tall, seed, detail=4):
    m = shape("icosphere", subdivisions=detail, radius=1); o = V((seed * 7.1, 0, 0))
    for v in m.vertices: c = v.co.copy(); v.co *= 1 + .38 * noise.noise(c * 1.1 + o) + .16 * noise.noise(c * 2.7 + o) + .06 * noise.noise(c * 6 + o); v.co.z *= .8
    a, b, moss, pink = lin("4a4d57"), lin("8f8a83"), lin("5f8f58"), lin("a05a86")
    def paint(p, n):
        k = noise.noise(p * 3 + o); base = a.lerp(b, .5 + .9 * k); g = noise.noise(p * 1.7 - o)
        return base.lerp(moss if g > 0 else pink, max(0, min(1, n.z * 1.6 - .3)) * min(1, abs(g) * 3.2)) * (.45 + .55 * max(0, min(1, p.z + .7)))
    return Model().add(m, put((0, 0, r * .15), (r, r, r * tall)), paint, .95)
for k, (r, tall, many) in enumerate([(1.8, 1.0, 11), (2.4, 1.5, 15), (3.2, 1.0, 20), (3.4, 1.7, 22), (4.6, 1.2, 28), (2.8, .8, 17)]):
    q = random.Random(40 + k); head = rock(r, tall, k); surface = [(V(v), None) for v in head.v]; favourites = q.sample(range(len(KINDS)), 6)
    for i in range(many):
        a, e = i * 2.4 + q.uniform(-.4, .4), q.uniform(.05, 1.0) ** .7; way = V((math.cos(e) * math.cos(a), math.cos(e) * math.sin(a), math.sin(e) * tall * .8)).normalized()
        on = max((p for p, _ in surface), key=lambda p: p.normalized().dot(way) + .0001 * p.length)
        head.join(KINDS[q.choice(favourites)], put(on * .96, q.uniform(.95, 1.75), (q.uniform(-.3, .3) + way.y * -.4, q.uniform(-.3, .3) + way.x * .4, q.uniform(0, 6))))
    head.shade(lambda p, r=r: .55 + .45 * min(1, max(0, p.z / r + .15))); head.save(f"head-{k}"); head.save(f"head-{k}-far", .16)
for k, i in enumerate((0, 2, 4, 7, 9, 12)): (big_table("9b5cf0", 10) if i == 9 else KINDS[i]).save(f"coral-{k}")
for k in range(3): rock(1, .8, 20 + k, 3).save(f"rock-{k}")
for k in range(3):
    q = random.Random(k); vs, fs, H = [], [], 11.0
    for _ in range(4):
        x, y, a, ph, h = q.uniform(-.7, .7), q.uniform(-.7, .7), q.uniform(0, 6.3), q.uniform(0, 6), H * q.uniform(.55, 1); n = len(vs)
        for i in range(17):
            t = i / 16; w = .32 * math.sin(math.pi * min(1, t * .93 + .06)) ** .6 + .02; c = V((x + math.sin(ph + t * 4.2) * .8 * t, y + math.cos(ph + t * 3.3) * .55 * t, h * t)); d = V((math.cos(a + t * 2.2), math.sin(a + t * 2.2), 0)) * w * (1 + .3 * math.sin(i * 1.9)); vs += [c - d, c + V((.05, .05, 0)), c + d]
        fs += [(n + i * 3 + j, n + i * 3 + j + 1, n + i * 3 + j + 4, n + i * 3 + j + 3) for i in range(16) for j in (0, 1)]
    a, b = lin("2c5a2a"), lin(("8fb036", "57a052", "a39a35")[k]); Model().add(flat(vs, fs), color=lambda p, n: a.lerp(b, min(1, p.z / H + .1)), rough=.6).save(f"kelp-{k}")

# ---- Things that swim, all facing -y here, which is ahead (-z) nowhere: the game turns them -------------
AHEAD = Matrix.Rotation(0, 4, "Z")   # +y here comes out as -z in the game, which is ahead
def eyes(m, x, y, z, r, white=True, dark="0b0f13"):
    for q in (-1, 1):
        if white: m.add(BALL, put((q * x, y, z), (r * .8, r, r)), "ffffff", .2)
        m.add(BALL, put((q * (x + r * (.5 if white else 0)), y + r * .2, z), (r * .5, r * .62, r * .62)), dark, .08)
def fish(name, top, belly, tail, tall, bands=None):
    base = two(top, belly); dark = lin(bands[0]) if bands else None
    paint = (lambda p, n: dark if any(abs(p.y - at) < .055 for at in bands[1]) else base(p, n)) if bands else base
    m = Model().add(loft([(.5, 0, .005, .01), (.42, 0, .06, .09), (.2, .01, .1, .19 * tall), (-.05, .01, .09, .2 * tall), (-.3, 0, .045, .1), (-.45, 0, .012, .06)], 10, 3), color=paint, rough=.35)
    for o in ([(-.4, .03), (-.66, .24), (-.58, 0), (-.66, -.24), (-.4, -.03)], [(.15, .16 * tall), (-.02, .3 * tall), (-.25, .2 * tall), (-.25, .08)], [(.05, -.16 * tall), (-.12, -.28 * tall), (-.24, -.08)]):
        m.add(flat([(0, y, z) for y, z in o], [tuple(range(len(o)))]), color=tail, rough=.5)
    for q in (-1, 1): m.add(DOT, put((q * .08, .33, .045), .042), "ffffff", .2); m.add(DOT, put((q * .102, .335, .045), .026), "0b0f13", .1)
    m.save(name)
fish("fish-0", "f59b1c", "ffd873", "ff7a1a", 1.0)
fish("fish-1", "ff6a1f", "ff9a4a", "ff6a1f", 1.05, ("ffffff", (.24, -.04, -.3)))
fish("fish-2", "2b62e0", "5fa0ff", "ffd23a", 1.25)
fish("fish-3", "b9d3dd", "f4fbff", "9db9c6", .75)
fish("fish-4", "f6d32c", "fff3a0", "f6d32c", 1.6, ("26262c", (.18, -.24)))

skin = two("4f7690", "eef3f0", -.12, .3); m = Model()
m.add(loft([(3.6, .12, .02, .02), (3.35, .1, .36, .24), (2.6, .05, .72, .56), (1.4, 0, .98, .9), (0, 0, 1.0, .98), (-1.6, .06, .74, .74), (-3.0, .14, .36, .4), (-3.9, .2, .15, .2)], 28), color=skin, rough=.35)
m.add(fin([(.75, -.1), (.2, .75), (-.35, 1.35), (-.5, 1.3), (-.35, .7), (-.42, -.1)], .07), put((0, .2, .85)), "4a6f88", .4)
for q in (-1, 1): m.add(fin([(.55, 0), (-.1, 1.0), (-.85, 1.9), (-1.0, 1.85), (-.75, .8), (-.55, 0)], .07), put((q * .75, 1.5, -.35), 1, (0, q * math.radians(112), 0)), "4a6f88", .4)
eyes(m, .6, 2.72, .26, .16)
for q in (-1, 1):
    for g in range(4): m.add(CUBE, put((q * (.955 + .012 * g), 1.75 - g * .16, 0), (.03, .025, .5), (.12, 0, 0)), "2f4c5e", .9)
grin = [(math.sin(a) * .6, 2.92 - (1 - math.cos(a)) * .75 + .22 * math.cos(a), -.27 + .16 * (1 - math.cos(a))) for a in [-1.35 + 2.7 * k / 20 for k in range(21)]]
m.add(pipe(grin, .035), color="5c1f24")
for k in range(1, 20): x, y, z = grin[k]; m.add(shape("cone", segments=6, radius1=.04, radius2=.004, depth=.11, cap_ends=True), put((x * 1.01, y + .01, z + .03), 1, (math.pi, 0, 0)), "fffdf4", .3)
m.save("shark")
m = Model().add(loft([(.35, 0, .2, .26), (0, 0, .15, .2), (-.45, .02, .09, .15)], 16), color=skin, rough=.35)
for o in ([(.35, 0), (-.35, 1.0), (-.95, 1.95), (-1.1, 1.9), (-.85, 1.0), (-.65, .1), (-.4, 0)], [(.3, 0), (-.3, -.7), (-.75, -1.15), (-.85, -1.05), (-.7, -.5), (-.5, 0)]): m.add(fin(o, .06), color="4a6f88", rough=.4)
m.save("shark-tail")

green, pale, line = lin("6f8a3f"), lin("a9b765"), lin("3f5226")
def shell(p, n): c = noise.cell_vector(V((p.x * 2.2, p.y * 2.2, 0))); return green.lerp(pale, c.x * .7) if n.z > -.1 else lin("d9cf9a")
sk = two("7f9a5a", "e6dfae"); m = Model().add(loft([(1.0, 0, .02, .01), (.85, .02, .45, .2), (.3, .05, .82, .4), (-.4, .04, .75, .36), (-1.0, 0, .25, .12), (-1.1, 0, .02, .01)], 24), color=shell, rough=.6)
m.add(loft([(1.65, .06, .03, .03), (1.5, .08, .17, .15), (1.2, .06, .2, .18), (.8, 0, .16, .13)], 14), color=sk, rough=.6); eyes(m, .15, 1.42, .14, .05, False)
for q in (-1, 1): m.add(fin([(.15, 0), (-.1, .45), (-.4, .7), (-.35, .2), (-.2, 0)], .05), put((q * .5, -.75, 0), 1, (0, math.radians(q * 105), 0)), sk, .6)
m.save("turtle"); Model().add(fin([(.25, 0), (.1, .7), (-.35, 1.45), (-.5, 1.4), (-.3, .6), (-.2, 0)], .06), put((0, 0, 0), 1, (0, math.radians(90), 0)), sk, .6).save("turtle-flipper")

# ---- Splash. The same size as the shape that balls hit -------------------------------------------------------
def ring(r, h, z, color, rough=.4): return ROD, put((0, 0, z), (r, r, h)), color, rough
m = Model(); m.add(loft([(0, 0, 1.13, 1.13), (.18, 0, 1.15, 1.15), (.42, 0, 1.02, 1.02), (.58, 0, .74, .74), (.66, 0, .3, .3), (.67, 0, .0, .0)], 36), put((0, 0, .14), 1, (math.pi / 2, 0, 0)), "ffc81f", .3)
m.add(*ring(1.165, .07, .3, "c98f3c", .3))
for j in range(12): a = j * math.tau / 12; m.add(DOT, put((1.06 * math.cos(a), 1.06 * math.sin(a), .5), .045), "d9a24a", .3)
m.add(BALL, put((0, -.1, .98), (.45, .42, .43)), "ffc81f", .3); m.add(BALL, put((0, .04, .97), .42), "fbfaf4", .15); m.add(BALL, put((0, .33, 1.02), (.21, .15, .21)), "15181c", .05); m.add(DOT, put((.07, .47, 1.11), .045), "ffffff", .1)
m.add(ROD, put((0, -.12, 1.62), (.025, .025, .6)), "33383f", .4)
words = bpy.data.curves.new("words", "FONT"); words.body, words.size, words.extrude, words.align_x, words.align_y, words.resolution_u = "SPLASH", .25, .012, "CENTER", "CENTER", 2
o = bpy.data.objects.new("words", words); scene.collection.objects.link(o); bpy.context.view_layer.update(); flatwords = bpy.data.meshes.new_from_object(o)
def bent(turn):   # wrapped round the shell
    t = flatwords.copy()
    for v in t.vertices: a, r = v.co.x / 1.1, 1.135 - (v.co.y + .02) * .38 + v.co.z; v.co = V((math.sin(a) * r, math.cos(a) * r, .47 + v.co.y * .9))
    for v in t.vertices: v.co.x = -v.co.x
    return t, put((0, 0, 0), 1, (0, 0, turn)), "2467d8", .5
for turn in (0, math.pi): m.add(*bent(turn), smooth=False)
m.save("splash", sharp=40)
m = Model().add(*ring(1.1, .16, .13, "2467d8", .8))
for j in range(40): a = j * math.tau / 40; m.add(CUBE, put((1.1 * math.cos(a), 1.1 * math.sin(a), .1), (.1, .06, .18), (0, 0, a)), "2467d8" if j % 4 else "fbfaf4", .9)
m.save("splash-brush")

# ---- Bits of the tube: a lamp in a cage, and the wheel on a flood door ----------------------------------------------
m = Model().add(ROD, put((0, 0, -.06), (.24, .24, .14)), "b98238", .35)
for j in range(6): a = j * math.pi / 3; m.add(pipe([V((math.cos(a) * r, math.sin(a) * r, -d)) for r, d in ((.2, .08), (.25, .3), (.2, .55), (0, .66))], .016, 4), color="c08a3e", rough=.35)
m.save("lamp")
m = Model().add(pipe([V((math.cos(t * math.tau / 24), math.sin(t * math.tau / 24), 0)) * .55 for t in range(25)], .045, 8), color="d9a24a", rough=.3)
for t in range(3): d = V((math.cos(t * math.pi / 3 + .3), math.sin(t * math.pi / 3 + .3), 0)); m.add(pipe([d * -.55, d * .55], .03), color="d9a24a", rough=.3)
m.add(ROD, put((0, 0, 0), (.11, .11, .09)), "b98238", .3); m.save("wheel")

# ---- The wreck, where the next hole is ---------------------------------------------------------------------------------
m = Model(); L = 17.0; w = random.Random(5); dark, lit, moss = lin("33251a"), lin("7f6146"), lin("5d7a4a")
def rib(y, t, s):
    b = 4.3 * max(.06, 1 - max(0, (y - 3) / (L - 3)) ** 2.2) * (1 - .12 * max(0, -y / L))
    return V((s * b * math.sin(t * 1.5) ** .75, y + max(0, y - 9) * .25 * t, 7.2 * (1 - math.cos(t * 1.5)) * .98 + max(0, abs(y) - 7) ** 1.5 * .11 * t))
def wood(p, n): k = noise.noise(p * .45); g = noise.noise(V((p.x * 3, p.y * .5, p.z * 5))); return dark.lerp(lit, .5 + g).lerp(moss, max(0, min(1, (k - .05) * 3)) * .7)
for s in (-1, 1):
    for y in range(-14, 17, 2): m.add(pipe([rib(y, .03 + .97 * k / 7, s) for k in range(8)], .2, 5), color=wood, rough=.9)
    for r in range(13):
        t0, t1, y = r / 13 + .01, (r + .93) / 13, -14.5
        while y < 16.4:
            l = w.uniform(2.5, 6); e = min(16.6, y + l)
            if not (w.random() < .2 or (s > 0 and -5 < y + l / 2 < 1 and 3 < r < 10)):
                n = 4; v = [rib(y + (e - y - .06) * k / n, t, s) + V((s * x, 0, 0)) for x in (.13, .27) for k in range(n + 1) for t in (t0, t1)]; o = 2 * n + 2
                f = [(2 * k + a, 2 * k + 1 + a, 2 * k + 3 + a, 2 * k + 2 + a) for a in (0, o) for k in range(n)] + [(2 * k + a, 2 * k + 2 + a, 2 * k + 2 + a + o, 2 * k + a + o) for a in (0, 1) for k in range(n)] + [(0, 1, 1 + o, o), (2 * n, 2 * n + 1, 2 * n + 1 + o, 2 * n + o)]
                m.add(raw(v, f, False), color=wood, rough=.9)
            y = e
for a, b, r0, r1 in (((0, 4, 2), (.8, 3, 24), .42, .26), ((-6.5, 3.3, 16), (7.5, 3.3, 17.5), .2, .15), ((0, -6, 2), (-.6, -7, 13), .4, .32), ((0, 15, 7), (0, 24, 11), .32, .16)): m.add(pipe([V(a).lerp(V(b), k / 6) for k in range(7)], [r0 + (r1 - r0) * k / 6 for k in range(7)], 9), color=wood, rough=.9)
sail = [(-5.8 + 12 * u, 3.6 + 1.6 * math.sin(math.pi * u) * math.sin(math.pi * min(1, v * 1.1)), 16.1 + 1.4 * u - 7.5 * v * (1 - .35 * abs(math.sin(u * 17)) * v)) for v in [k / 14 for k in range(15)] for u in [j / 24 for j in range(25)]]
m.add(flat(sail, [(a * 25 + b, a * 25 + b + 1, a * 25 + b + 26, a * 25 + b + 25) for a in range(14) for b in range(24) if noise.noise(V((a * .35, b * .35, 3))) <= .22]), color=lambda p, n: lin("b8ad8c") * (.7 + .5 * noise.noise(p)), rough=.95)
m.save("wreck", sharp=30)
