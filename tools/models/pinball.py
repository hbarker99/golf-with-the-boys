"""Makes what stands round the pinball table: the kid who plays it, the arcade it is in, and
the letters. Usage: python tools/models/pinball.py courses fonts   (needs bpy, see courses/README.md)

`fonts` is a folder with Bungee, Monoton and Pacifico (the -Regular.ttf of each), all free
from Google Fonts. Places are the game's: x, y up, z. Every material's name is the kind that
gadgets/pin_look.gd paints it with. Corners that get less light are shaded into the colours."""
import math, random, sys
import bpy, bmesh
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree

courses, fonts = sys.argv[1], sys.argv[2]
random.seed(4)
TAU = 2 * math.pi
PINK, CYAN, LIME, VIO, ORG, YEL = "ff4fa0", "2fd8ff", "5dff6a", "9a5cff", "ff8a2a", "ffd21f"
FLOOR = -92.0
bpy.ops.wm.read_factory_settings(use_empty=True)


def rgb(h): return tuple(int(h[i:i + 2], 16) / 255 for i in (0, 2, 4))


def turn(x=0, y=0, z=0):
    return Matrix.Rotation(math.radians(y), 3, "Y") @ Matrix.Rotation(math.radians(x), 3, "X") @ Matrix.Rotation(math.radians(z), 3, "Z")


class Model:
    """Collects parts, and saves them as one mesh with a surface for each kind."""
    def __init__(self, name):
        self.name, self.points, self.faces = name, [], []

    def mesh(self, points, faces, colour, kind="plain", smooth=False, uv=None):
        # Closed shapes have to have their outsides out.
        corners = [(Vector(points[f[0]]), Vector(points[f[i]]), Vector(points[f[i + 1]])) for f in faces for i in range(1, len(f) - 1)] if smooth else []
        if sum((a - Vector(points[0])).dot((b - a).cross(c - a)) for a, b, c in corners) < 0: faces = [f[::-1] for f in faces]
        start = len(self.points)
        self.points += [Vector(p) for p in points]
        for f in faces: self.faces.append(([start + i for i in f], kind, rgb(colour), smooth, [uv[i] for i in f] if uv else None))

    def ball(self, at, size, colour, kind="plain", way=None, detail=(20, 12), top=False):
        n, m = detail; way = way or Matrix.Identity(3); size = (size,) * 3 if not isinstance(size, tuple) else size; at = Vector(at)
        half = m // 2 if top else m
        ring = lambda j: [at + way @ Vector((size[0] * math.sin(math.pi * j / m) * math.cos(TAU * i / n), size[1] * math.cos(math.pi * j / m), size[2] * math.sin(math.pi * j / m) * math.sin(TAU * i / n))) for i in range(n)]
        points = [at + way @ Vector((0, size[1], 0))] + [p for j in range(1, half + (1 if top else 0)) for p in ring(j)]
        faces = [(0, 1 + (i + 1) % n, 1 + i) for i in range(n)]
        for j in range((len(points) - 1) // n - 1):
            a = 1 + j * n; faces += [(a + i, a + (i + 1) % n, a + n + (i + 1) % n, a + n + i) for i in range(n)]
        if not top:
            last = len(points); points.append(at - way @ Vector((0, size[1], 0))); faces += [(last, last - n + i, last - n + (i + 1) % n) for i in range(n)]
        self.mesh(points, faces, colour, kind, True)

    def tube(self, points, r, colour, kind="plain", sides=8, closed=False, bend=0):
        """A pipe through the points, rounded off between them with `bend` extra steps."""
        points = [Vector(p) for p in points]
        if bend:
            made = []
            for i in range(len(points) - 1):
                a, b, c, d = points[max(0, i - 1)], points[i], points[i + 1], points[min(len(points) - 1, i + 2)]
                for k in range(bend):
                    t = k / bend; made.append(.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t ** 3))
            points = made + [points[-1]]
        n = len(points); rings = []; side = None
        for i, p in enumerate(points):
            a, b = (points[i - 1], points[(i + 1) % n]) if closed else (points[max(0, i - 1)], points[min(n - 1, i + 1)])
            way = (b - a).normalized()
            side = way.cross((0, 1, 0) if abs(way.y) < .9 else (1, 0, 0)).normalized() if side is None else (side - way * side.dot(way)).normalized()
            up = way.cross(side); rings += [p + (side * math.cos(TAU * k / sides) + up * math.sin(TAU * k / sides)) * r for k in range(sides)]
        faces = [(i * sides + k, ((i + 1) % n) * sides + k, ((i + 1) % n) * sides + (k + 1) % sides, i * sides + (k + 1) % sides) for i in range(n if closed else n - 1) for k in range(sides)]
        if not closed: faces += [tuple(range(sides)), tuple(range((n - 1) * sides, n * sides))[::-1]]
        self.mesh(rings, faces, colour, kind, sides > 4)

    def words(self, text, at, size, colour, kind, font="Bungee", way=None, deep=.1, bevel=0.0, detail=3):
        c = bpy.data.curves.new("text", "FONT"); c.body, c.size, c.extrude, c.bevel_depth, c.align_x, c.align_y, c.resolution_u = text, size, deep, bevel, "CENTER", "CENTER", detail
        c.font = bpy.data.fonts.load(f"{fonts}/{font}-Regular.ttf", check_existing=True); o = bpy.data.objects.new("text", c); bpy.context.scene.collection.objects.link(o)
        bpy.context.view_layer.update(); m = bpy.data.meshes.new_from_object(o.evaluated_get(bpy.context.evaluated_depsgraph_get())); way = way or Matrix.Identity(3)
        self.mesh([Vector(at) + way @ v.co for v in m.vertices], [tuple(f.vertices) for f in m.polygons], colour, kind); bpy.data.objects.remove(o)

    def make(self, shade=0.0, tidy=True):
        """The finished object. `shade` is how far away something still keeps the light off a corner, 0 for not at all."""
        flip = lambda v: (v.x, -v.z, v.y)
        me = bpy.data.meshes.new(self.name); me.from_pydata([flip(p) for p in self.points], [], [f[0] for f in self.faces])
        kinds = sorted({f[1] for f in self.faces})
        for k in kinds: me.materials.append(bpy.data.materials.get(k) or bpy.data.materials.new(k))
        uvs = me.uv_layers.new(name="UVMap"); paint = me.color_attributes.new("Col", "FLOAT_COLOR", "CORNER")
        lit = [1.0] * len(self.points)
        if shade:
            tree = BVHTree.FromPolygons([tuple(p) for p in self.points], [f[0] for f in self.faces]); out = [Vector() for _ in self.points]
            for p in me.polygons:
                n = Vector((p.normal.x, p.normal.z, -p.normal.y))
                for i in p.vertices: out[i] += n * p.area
            ways = [Vector((math.sqrt(1 - z * z) * math.cos(i * 2.39996), z, math.sqrt(1 - z * z) * math.sin(i * 2.39996))) for i in range(40) for z in [1 - 2 * (i + .5) / 40]]
            for i, p in enumerate(self.points):
                if out[i].length == 0: continue
                n = out[i].normalized(); open_ = [w for w in ways if w.dot(n) > .15]
                lit[i] = 1 - .5 * sum(1 for w in open_ if tree.ray_cast(p + n * .05, w, shade)[0]) / max(1, len(open_))
        for p, f in zip(me.polygons, self.faces):
            p.material_index = kinds.index(f[1]); p.use_smooth = f[3]
            for j, li in enumerate(p.loop_indices):
                s = lit[me.loops[li].vertex_index]; paint.data[li].color = (*(c * s for c in f[2]), 1)
                if f[4]: uvs.data[li].uv = f[4][j]
        me.color_attributes.active_color = paint
        o = bpy.data.objects.new(self.name, me); bpy.context.scene.collection.objects.link(o); return o


def save(name, *objects):
    bpy.ops.object.select_all(action="DESELECT")
    for o in objects: o.select_set(True)
    path = f"{courses}/models/pin-{name}.glb"
    bpy.ops.export_scene.gltf(filepath=path, use_selection=True, export_vertex_color="ACTIVE", export_all_vertex_colors=False, export_active_vertex_color_when_no_material=True, export_texcoords=True, export_yup=True)
    print(name, sum(len(p.vertices) - 2 for o in objects for p in o.data.polygons), "triangles")


# ---- The kid. The head's middle is at 0, looking up the table (-z).
SKIN, CHEEK, HAIR, CAP, HOOD = "f0a988", "f29a82", "7a3a1a", "ff3b6a", "2f6cff"
h = Model("head")
h.ball((0, 0, 0), (8.6, 9.4, 8.4), SKIN, "skin", detail=(40, 26)); h.ball((0, -4, -1), (6.9, 5.9, 7.2), SKIN, "skin", detail=(36, 22))
for s in (-1, 1):
    h.ball((s * 4.3, -3, -4.3), (3.1, 2.6, 2.4), CHEEK, "skin"); h.ball((s * 8.6, -.4, .6), (1.2, 2.5, 1.8), SKIN, "skin")
    h.ball((s * 3, .6, -6.9), (2, 2.35, 1.7), "ffffff", "gloss", detail=(24, 16)); h.ball((s * 2.8, .15, -8.05), (1.15, 1.25, .7), "3f8f5a", "gloss"); h.ball((s * 2.75, .05, -8.55), (.66, .74, .35), "050508", "gloss")
    h.ball((s * 2.75 + .5, .75, -8.85), (.24, .24, .15), "ffffff", "neon", detail=(8, 6)); h.ball((s * 3, 2.6, -6.6), (2.2, 1.0, 1.8), SKIN, "skin", turn(z=s * -8))
    h.tube([(s * 1, 3, -8.75), (s * 2.8, 4, -8.6), (s * 5.2, 4.1, -7.4)], .5, "4a2414", "hair", 8, bend=4)
    for i in range(5): h.ball((s * (3 + (i % 3) * .95), -1.7 - (i // 3) * .7 - (i % 2) * .3, -7.75 + (i % 3) * .42), (.17, .15, .08), "d28a66", "skin", detail=(8, 6))
h.ball((0, -1.5, -8.9), (1.35, 1.2, 1.3), SKIN, "skin")
h.ball((.1, -5, -6.75), (3.4, 2.1, 1.9), "4a0f1e", "skin", turn(z=8)); h.ball((.1, -4.1, -7.75), (2.4, .75, .5), "ffffff", "gloss", turn(z=8)); h.ball((1.5, -5.75, -8.1), (.95, 1.25, .6), "ff5f86", "gloss", turn(x=-14))
random.seed(9); h.ball((0, 1, 2), (8.95, 8.7, 8), HAIR, "hair", detail=(28, 16))
for i in range(70):
    a = random.uniform(-2.7, 2.7); x, z = 8.3 * math.sin(a), -8.3 * math.cos(a) * .92
    if abs(a) < .85: y = random.uniform(5.4, 6.6); k = (1.15, 1.5, .64); z += 1.6
    else: y = random.uniform(-.4, 5); k = (1.03, 1.7, .88)
    h.ball((x * .97, y, z), k, HAIR, "hair", turn(y=-math.degrees(a), z=random.uniform(-34, 34)), (10, 7))
tip = turn(x=8); h.ball((0, 4.9, .4), (9.1, 6.4, 9), CAP, "cloth", tip, (40, 24), top=True); h.ball((0, 3.2, 11), (5.4, .5, 5.5), CAP, "cloth"); h.ball((0, 11.3, 1.4), (.8, .5, .8), YEL, "cloth", detail=(12, 8))

# The rest of him, from where the head is. Each sleeve ends at a wrist, which the game puts by the hands.
b = Model("body")
b.ball((0, -25, 8), (18, 16, 10.5), HOOD, "cloth", detail=(40, 24)); b.tube([(0, -13, 6.5), (0, -6, 6.5)], 3.6, SKIN, "skin", 20)
b.tube([(9.5 * math.cos(t), -11.4 + math.sin(t), 5 + 7.5 * math.sin(t)) for t in [i * TAU / 40 for i in range(40)]], 2, HOOD, "cloth", 14, True)
for s in (-1, 1): b.tube([(s * 2.2, -12.4, -2.6), (s * 2.5, -17, -4.4), (s * 2.3, -21, -5.4)], .28, "ffffff", "cloth", 8, bend=4); b.ball((s * 14, -17, 8), (6.5, 5.5, 6.5), HOOD, "cloth")

# A hand, the left one. Its middle is the palm's, with the table's edge under its fingers.
n = Model("hand"); s = -1
n.ball((s * .4, -.5, 6), (4.1, 3.9, 1.6), "1f4fd0", "cloth"); n.ball((0, 0, 0), (2.9, 4.1, 5.2), SKIN, "skin", detail=(24, 16))
for i in range(4):
    z = -4.2 + i * 2.25; end = (-s * 6.4, 4.9, z - .5)
    n.tube([(-s * .3, 2.4, z), (-s * 1.7, 4.6, z - .3), (-s * 4.6, 5.6, z - .5), end], 1.13, SKIN, "skin", 14, bend=5); n.ball(end, 1.13, SKIN, "skin", detail=(14, 10)); n.ball((-s * 6.9, 5.5, z - .5), (.6, .45, .7), "ffd2c0", "gloss", detail=(12, 8))
n.ball((-s * 2.6, 1.2, 4.2), (1.5, 2.4, 2), SKIN, "skin", turn(y=s * 40))
save("kid", h.make(4), b.make(7), n.make(4))

# ---- The arcade.
a = Model("arcade")
a.mesh([(-420, FLOOR, 300), (420, FLOOR, 300), (420, FLOOR, -430), (-420, FLOOR, -430)], [(0, 1, 2, 3)], "ffffff", "carpet", uv=[(0, 0), (4.2, 0), (4.2, 3.65), (0, 3.65)])
def cabinet(x, z, facing, i):
    """Stands on the carpet with its screen facing along its own +z."""
    way = turn(y=facing); G = lambda x_, y, z_: Vector((x, FLOOR, z)) + way @ Vector((x_, y, z_)); c = (PINK, CYAN, LIME, YEL, VIO, ORG)[i % 6]
    side = [(-22, 0), (20, 0), (20, 38), (28, 46), (28, 52), (10, 60), (4, 98), (16, 104), (16, 122), (-22, 122)]; m = len(side)
    for s in (-1, 1):
        points = [G(s * 22, y, zz) for zz, y in side] + [G(s * 20.4, y, zz) for zz, y in side]
        a.mesh(points, [tuple(range(m)), tuple(range(2 * m - 1, m - 1, -1))] + [(k, (k + 1) % m, m + (k + 1) % m, m + k) for k in range(m)], ("2c1656", "14346a", "561438", "184a38")[i % 4]); a.tube(points[1:9], .6, c, "neon", 5)
    def face(p, q, colour, kind="plain", uv=None, inset=0): w = 20.4 - inset; a.mesh([G(-w, p[1], p[0]), G(w, p[1], p[0]), G(w, q[1], q[0]), G(-w, q[1], q[0])], [(0, 1, 2, 3)], colour, kind, uv=uv)
    for p, q in zip(side[1:], side[2:]): face(p, q, "0f0c1e")
    k = i % 4; face((9.6, 63), (4.8, 95), "ffffff", "screen", [(k / 4, 0), (k / 4 + .25, 0), (k / 4 + .25, 1), (k / 4, 1)], 3); face((16.3, 105.5), (16.3, 120.5), c, "neon", inset=1.5); face((-22, 0), (-22, 122), "0f0c1e")
    a.words(("PUTT RACER", "BUNKER INVADERS", "HOLE MUNCHER", "CADDY FIGHTER")[k], G(0, 113, 16.8), 6.2 if k != 1 else 4.3, "0a0628", "plain", way=way, deep=.05, detail=1)
    a.tube([G(-9, 52, 22), G(-9, 57, 22)], .6, "c8ccda", "chrome", 6); a.ball(G(-9, 58, 22), 2, "ff3b4a", "gloss", detail=(12, 8))
    for q in range(4): a.ball(G(3 + (q % 2) * 6, 53.4 + (q // 2) * 2, 24 - (q // 2) * 5), (1.7, .9, 1.7), (PINK, YEL, LIME, CYAN)[q], "neon", detail=(10, 6))
for i, z in enumerate((-300, -238, -176, -114, -52, 10, 72)): cabinet(-128, z, 90, i); cabinet(132, z, -90, i + 2)
for i, x in enumerate((-190, -128, -66, 66, 128, 190)): cabinet(x, -360, 0, i + 1)
for i, x in enumerate((-150, -92, 92, 150)): cabinet(x, 190, 180, i + 3)
for i in range(9):
    z = 240 - i * 78; a.tube([(-250, 184, z), (-90, 184, z - 26), (0, 184, z), (90, 184, z - 26), (250, 184, z)], 1.5, (PINK, CYAN, VIO)[i % 3], "neon", 6)
a.words("ARCADE", (0, 104, -426), 74, PINK, "neon", "Monoton", deep=.8, detail=1); a.words("OPEN TILL YOU'RE GOOD", (0, 62, -426), 17, CYAN, "neon", "Pacifico", deep=.5)
a.words("NO REFUNDS", (-130, 88, 296), 30, LIME, "neon", "Monoton", turn(y=180), .8, detail=1); a.words("SNACKS", (122, 90, 296), 34, ORG, "neon", "Monoton", turn(y=180), .8, detail=1)
for s in (-1, 1):   # A neon flag, for luck.
    G = lambda x_, y: (s * 256, 70 + y, -140 - s * x_ * -1)
    a.tube([G(0, -40), G(0, 50)], 1.6, "ffffff", "neon", 6); a.tube([G(0, 50), G(46, 34), G(0, 18)], 1.6, PINK, "neon", 6); a.tube([G(34 * math.cos(t), -40 + 8 * math.sin(t)) for t in [k * TAU / 32 for k in range(32)]], 1.5, LIME, "neon", 6, True)
save("arcade", a.make())

# ---- Letters, each round its own middle, a metre high or so. `side` is the name down the machine.
made = []
for letter in "LUCKY": m = Model(letter); m.words(letter, (0, 0, 0), 1.4, "ffffff", "neon", deep=.05, bevel=.012, detail=4); made.append(m.make())
m = Model("side"); m.words("BIG SHOT", (0, 0, 0), 11, "ffffff", "neon", "Monoton", deep=.1, detail=2); made.append(m.make())
save("letters", *made)
