"""Makes everything that dresses up the seaside pier: the boardwalk, the seafront town,
the cruise ship, the carousel horses, the boats and all the little lights.
Usage: python tools/models/pier.py courses   (needs bpy, see courses/README.md)

Places are the game's: x, y up, z. Every part has a colour and a kind, which picks how
gadgets/pier_look.gd paints it. A fourth number goes with the colour: for "cloth" and
"wing" how much it moves, for "bulb" and "window" a number that sets each one apart."""
import json, math, os, random, sys
import bpy, bmesh
from mathutils import Matrix, Vector

courses = sys.argv[1]
random.seed(5)
TAU = 2 * math.pi
WHITE, RED, BLUE, YELLOW, GREEN, PINK, NAVY, WOOD = "f4eee0", "d9483a", "3f8fc4", "f0c24b", "6db58a", "e58fa8", "24406e", "a9794d"
BRASS, DARK, ROPE = "e9b949", "20242c", "e9dcc0"
BULBS = ("ffd98a", "ff8f7a", "8fd6ff", "a8f0a0")
WARM = ("ffdf9a",)


def rgb(h):
    """The game's renderer mixes colours as they are on screen, so there is nothing to convert."""
    return tuple(int(h[i:i + 2], 16) / 255 for i in (0, 2, 4))


class Model:
    """Collects parts, and saves them as one mesh with a surface for each kind."""
    def __init__(self, name):
        self.name, self.points, self.faces, self.looks, self.stack = name, [], [], [], [Matrix.Identity(4)]

    def at(self, place, turn=(0, 0, 0), size=1.0):
        """Everything added inside `with model.at(...)` is moved there. Turns are in degrees."""
        made = Matrix.Translation(place)
        for axis, a in zip("YXZ", (turn[1], turn[0], turn[2])): made = made @ Matrix.Rotation(math.radians(a), 4, axis)
        return _At(self, made @ Matrix.Scale(size, 4) if not isinstance(size, tuple) else made @ Matrix.Diagonal((*size, 1)))

    def mesh(self, points, faces, colour, kind="plain", smooth=False, extra=0.0):
        start, m = len(self.points), self.stack[-1]
        flip = m.determinant() < 0
        self.points += [m @ Vector(p) for p in points]
        paint = (*rgb(colour), extra)
        for k, f in enumerate(faces):
            self.faces.append([start + i for i in (reversed(f) if flip else f)])
            self.looks.append((kind, paint, smooth if isinstance(smooth, bool) else smooth[k]))

    def box(self, at, size, colour, kind="plain", turn=(0, 0, 0), extra=0.0):
        x, y, z = (v / 2 for v in size)
        with self.at(at, turn):
            self.mesh([(-x, -y, -z), (x, -y, -z), (x, y, -z), (-x, y, -z), (-x, -y, z), (x, -y, z), (x, y, z), (-x, y, z)],
                      [(3, 2, 1, 0), (4, 5, 6, 7), (0, 1, 5, 4), (2, 3, 7, 6), (1, 2, 6, 5), (3, 0, 4, 7)], colour, kind, False, extra)

    def rod(self, a, b, r, colour, kind="plain", sides=8, top=None, caps=True):
        a, b = Vector(a), Vector(b); way = (b - a).normalized()
        across = way.cross((0, 1, 0) if abs(way.y) < .9 else (1, 0, 0)).normalized(); up = across.cross(way)
        ring = [across * math.cos(TAU * i / sides) + up * math.sin(TAU * i / sides) for i in range(sides)]
        top = r if top is None else top
        faces = [(i, (i + 1) % sides, sides + (i + 1) % sides, sides + i) for i in range(sides)]
        smooth = [sides > 4] * sides
        if caps: faces += [tuple(range(sides))[::-1], tuple(range(sides, 2 * sides))]; smooth += [False, False]
        self.mesh([a + v * r for v in ring] + [b + v * top for v in ring], faces, colour, kind, smooth)

    def ball(self, at, size, colour, kind="plain", detail=(12, 7), extra=0.0):
        n, m = detail; size = (size,) * 3 if not isinstance(size, tuple) else size
        points = [(at[0], at[1] + size[1], at[2])]
        for j in range(1, m):
            up = math.pi * j / m
            points += [(at[0] + size[0] * math.sin(up) * math.cos(TAU * i / n), at[1] + size[1] * math.cos(up), at[2] + size[2] * math.sin(up) * math.sin(TAU * i / n)) for i in range(n)]
        points.append((at[0], at[1] - size[1], at[2])); last = len(points) - 1
        faces = [(0, 1 + (i + 1) % n, 1 + i) for i in range(n)] + [(last, last - n + i, last - n + (i + 1) % n) for i in range(n)]
        for j in range(m - 2):
            a = 1 + j * n
            faces += [(a + i, a + (i + 1) % n, a + n + (i + 1) % n, a + n + i) for i in range(n)]
        self.mesh(points, faces, colour, kind, True, extra)

    def sheet(self, points, faces, colour, kind="cloth", extra=0.0):
        """Something thin. save() gives it its other side."""
        self.mesh(points, faces, colour, kind, False, extra)

    def bulbs(self, line, gap, r=.075, colours=WARM):
        """Little lights every `gap` metres along a line."""
        done, n = 0.0, 0
        for a, b in zip(map(Vector, line), map(Vector, line[1:])):
            long = (b - a).length
            while done <= long:
                self.ball(tuple(a.lerp(b, done / long if long else 0)), r, colours[n % len(colours)], "bulb", (6, 4), (n % 4) / 4); n += 1; done += gap
            done -= long

    def festoon(self, a, b, drop=.8, gap=.75):
        line = sag(a, b, drop)
        for p, q in zip(line, line[1:]): self.rod(p, q, .015, DARK, sides=3, caps=False)
        self.bulbs([(x, y - .08, z) for x, y, z in line], gap, .085, BULBS)

    def bunting(self, a, b, drop=.7, gap=.55):
        line = sag(a, b, drop, 20)
        for p, q in zip(line, line[1:]): self.rod(p, q, .012, WHITE, sides=3, caps=False)
        done, n = 0.0, 0
        for p, q in zip(map(Vector, line), map(Vector, line[1:])):
            long, way = (q - p).length, (q - p).normalized()
            while done <= long:
                at = p + way * done; half = way * .19; c = (RED, WHITE, BLUE, YELLOW, GREEN)[n % 5]; n += 1; done += gap
                start = len(self.points); self.sheet([at - half, at + half, at + Vector((0, -.46, 0))], [(0, 1, 2)], c)
                self.moves = getattr(self, "moves", {}); self.moves[start + 2] = 1.0      # only the tip blows about
            done -= long

    def words(self, text, at, size, colour, kind="plain", turn=0.0, deep=.07):
        curve = bpy.data.curves.new("words", "FONT")
        curve.body, curve.size, curve.extrude, curve.align_x, curve.align_y, curve.resolution_u = text, size, deep, "CENTER", "CENTER", 3
        o = bpy.data.objects.new("words", curve); bpy.context.scene.collection.objects.link(o); bpy.context.view_layer.update()
        m = o.evaluated_get(bpy.context.evaluated_depsgraph_get()).to_mesh()
        with self.at(at, (0, turn, 0)): self.mesh([tuple(v.co) for v in m.vertices], [tuple(p.vertices) for p in m.polygons], colour, kind)
        bpy.data.objects.remove(o)

    def save(self):
        me = bpy.data.meshes.new(self.name)
        me.from_pydata([(p[0], -p[2], p[1]) for p in self.points], [], self.faces)
        kinds = sorted({k for k, _, _ in self.looks})
        for k in kinds: me.materials.append(bpy.data.materials.get(k) or bpy.data.materials.new(k))
        paint = me.color_attributes.new("Color", "FLOAT_COLOR", "CORNER"); moves = getattr(self, "moves", {})
        for poly, (kind, colour, smooth) in zip(me.polygons, self.looks):
            poly.material_index, poly.use_smooth = kinds.index(kind), smooth
            for i, v in zip(poly.loop_indices, poly.vertices): paint.data[i].color = (*colour[:3], moves.get(v, colour[3]))
        _both_sides(me); paint = me.color_attributes["Color"]
        me.color_attributes.active_color = paint; me.color_attributes.render_color_index = 0
        o = bpy.data.objects.new(self.name, me); bpy.context.scene.collection.objects.link(o)
        bpy.ops.object.select_all(action="DESELECT"); o.select_set(True)
        path = f"{courses}/models/pier-{self.name}.glb"
        bpy.ops.export_scene.gltf(filepath=path, use_selection=True, export_vertex_color="ACTIVE", export_all_vertex_colors=False, export_active_vertex_color_when_no_material=True, export_texcoords=False, export_yup=True)
        print(f"{self.name}: {sum(len(f) - 2 for f in self.faces)} triangles, {os.path.getsize(path) // 1024} KB, {kinds}")
        bpy.data.objects.remove(o)


def _both_sides(me):
    """The game only draws the fronts. Closed parts face outwards, and open ones get a copy facing the other way."""
    bm = bmesh.new(); bm.from_mesh(me)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    seen, open_ones = set(), []
    for first in list(bm.faces):
        if first in seen: continue
        part, todo = [], [first]; seen.add(first)
        while todo:
            f = todo.pop(); part.append(f)
            for e in f.edges:
                for g in e.link_faces:
                    if g not in seen: seen.add(g); todo.append(g)
        if any(len(e.link_faces) == 1 for f in part for e in f.edges): open_ones += part
    if open_ones:
        corners = list({v for f in open_ones for v in f.verts}); lines = list({e for f in open_ones for e in f.edges})
        made = bmesh.ops.duplicate(bm, geom=corners + lines + open_ones)["geom"]
        bmesh.ops.reverse_faces(bm, faces=[g for g in made if isinstance(g, bmesh.types.BMFace)])
    bm.to_mesh(me); bm.free()


class _At:
    def __init__(self, model, matrix): self.model, self.matrix = model, matrix
    def __enter__(self): self.model.stack.append(self.model.stack[-1] @ self.matrix)
    def __exit__(self, *_): self.model.stack.pop()


def sag(a, b, drop, n=14):
    return [(a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t - drop * 4 * t * (1 - t), a[2] + (b[2] - a[2]) * t) for t in [i / n for i in range(n + 1)]]


def road(file, id):
    return next(p for p in json.load(open(f"{courses}/{file}.json"))["pieces"] if p["id"] == id)["road"]


def rail_bulbs(m, file, id, colours=WARM, first=0, up=.57):
    """Bulbs along the top of a lane's rails, where it isn't banked."""
    line_road = road(file, id)
    for s in (-1, 1):
        line = []
        for i, r in enumerate(line_road):
            a, b = line_road[max(0, i - 1)], line_road[min(len(line_road) - 1, i + 1)]
            x, z = a[2] - b[2], b[0] - a[0]; n = math.hypot(x, z) or 1
            if (r[4] if s < 0 else r[5]) > .05 or i < first:
                if len(line) > 1: m.bulbs(line, 1.0, .07, colours)
                line = []; continue
            line.append((r[0] + x / n * s * (r[3] + .17), r[1] + up, r[2] + z / n * s * (r[3] + .17)))
        if len(line) > 1: m.bulbs(line, 1.0, .07, colours)


# ---- The boardwalk ---------------------------------------------------------------
X, WIDE, TOP, START, END = -20.5, 3.5, -.25, 8, -76
def deckchair(m, x, y, z, turn, a):
    with m.at((x, y, z), (0, turn, 0)):
        for s in (-.3, .3): m.rod((s, 0, .45), (s, 1.0, -.5), .025, WOOD, sides=4); m.rod((s, 0, -.45), (s, .55, .5), .025, WOOD, sides=4)
        m.rod((-.3, 1.0, -.5), (.3, 1.0, -.5), .025, WOOD, sides=4); m.rod((-.3, .55, .5), (.3, .55, .5), .025, WOOD, sides=4)
        line = sag((0, 1.0, -.5), (0, .55, .5), .38, 6)
        for k in range(6):
            u, v = -.27 + .09 * k, -.18 + .09 * k
            m.sheet([(w, p[1], p[2]) for p in line for w in (u, v)], [(2 * i, 2 * i + 1, 2 * i + 3, 2 * i + 2) for i in range(6)], a if k % 2 else WHITE)

def sitting_gull(m, x, y, z, turn):
    with m.at((x, y, z), (0, turn, 0)):
        m.ball((0, .28, 0), (.13, .13, .3), "f7f5ef", detail=(8, 6)); m.ball((0, .45, -.27), (.09, .09, .1), "f7f5ef", detail=(8, 6)); m.rod((0, .43, -.34), (0, .42, -.48), .025, YELLOW, top=.005, sides=5)
        for s in (-1, 1): m.ball((s * .1, .3, .05), (.05, .1, .27), "9aa3ab", detail=(8, 6)); m.rod((s * .05, 0, 0), (s * .05, .18, 0), .012, YELLOW, sides=3)

walk = Model("walk")
walk.box((X, TOP - .06, (START + END) / 2), (2 * WIDE, .12, START - END), WOOD, "deck")
for s in (-1, 1): walk.box((X + s * (WIDE - .5), TOP - .32, (START + END) / 2), (.3, .4, START - END - .1), WOOD, "timber")
# The boat goes under between these rows, so check its routes before moving any.
for z in (6, 0, -11.5, -17.5, -24, -37, -43, -48, -65, -69, -73):
    for s in (-1, 1): walk.rod((X + s * 3, -6, z), (X + s * 3, TOP - .13, z), .24, WOOD, "timber", 8)
    walk.rod((X - 3, -3.2, z), (X + 3, -.7, z), .09, WOOD, "timber", 5); walk.rod((X + 3, -3.2, z), (X - 3, -.7, z), .09, WOOD, "timber", 5)
for s in (-1, 1):
    x = X + s * (WIDE - .08)
    for i in range(43): z = START - .1 - i * 1.995; walk.rod((x, TOP, z), (x, TOP + 1.0, z), .04, WHITE, "gloss", 5); walk.ball((x, TOP + 1.05, z), .08, WHITE, "gloss", (6, 4))
    for h in (.45, .95): walk.rod((x, TOP + h, START), (x, TOP + h, END), .03, WHITE, "gloss", 5)
lamps = [(X + (1 if i % 2 else -1) * 3.3, 6.5 - i * 9.1) for i in range(10)]
clear = lambda z: not -53 < z < -40      # the camera on the fourth tee sits here
for x, z in lamps:
    if not clear(z): continue
    walk.rod((x, .4, z), (x, 4.25, z), .07, "2f5d6e", "gloss", 8); walk.rod((x, TOP, z), (x, .4, z), .13, "2f5d6e", "gloss", 8); walk.rod((x, 4.2, z), (x, 4.32, z), .16, "2f5d6e", "gloss", 8)
    walk.ball((x, 4.55, z), .27, "fff0cc", "bulb", (12, 8))
for a, b in zip(lamps, lamps[1:]):
    if clear(a[1]) and clear(b[1]): walk.festoon((a[0], 4.2, a[1]), (b[0], 4.2, b[1]), .9)
for i, (z, c) in enumerate([(-5.5, RED), (-14.5, BLUE), (-30, YELLOW), (-52, GREEN), (-73, RED)]):
    deckchair(walk, X + 2.4 * (1 if i % 2 == 0 else -1), TOP, z, 90 if i % 2 == 0 else -90, c)
for i in range(7):      # what the huts were missing
    z = 4 - i * 6
    walk.ball((-19.9, .9, z + .45), .05, BRASS, "brass", (6, 5))
    for s in (-1, 1): walk.box((-19.98, 1.35, z + s * 1.15), (.06, .8, .6), "3b5468", "window", extra=.9); walk.box((-19.97, .9, z + s * 1.15), (.12, .09, .75), WHITE, "gloss")
for i, c in enumerate([BLUE, PINK, GREEN, YELLOW, RED]):      # an awning and a counter for each stall
    z = -42 - i * 7
    for k in range(8):
        a, b = z - 1.6 + .4 * k, z - 1.2 + .4 * k; pts = [(-19.2, 2.42, a), (-19.2, 2.42, b), (-17.95, 1.85, b), (-17.95, 1.85, a), (-17.95, 1.6, b), (-17.95, 1.6, a)]
        walk.sheet(pts, [(0, 1, 2, 3), (3, 2, 4, 5)], c if k % 2 else WHITE)
    walk.box((-19.15, 1.35, z), (.08, .9, 2.0), "2c3a44", "window", extra=.05); walk.box((-19.0, .85, z), (.5, .08, 2.2), WOOD, "wood")
    for k, toy in enumerate((RED, YELLOW, BLUE, PINK)): walk.ball((-18.95, 1.02, z - .75 + .5 * k), .13, toy, "gloss", (8, 6))
walk.bunting((-17.2, 4.1, -2.6), (-23.8, 4.1, -11.7), .7)
for x, y, z, t in ((-17.2, 4.82, -20.8, 30), (-23.4, 1.35 - .35, -74, 80), (X + .6, TOP, -26, 200)): sitting_gull(walk, x, y, z, t)
walk.save()

# ---- The shore and the town -------------------------------------------------------
shore = Model("shore")
pts, faces, n = [], [], 60
for i in range(n + 1):
    x = -240 + 480 * i / n; wave = 1.6 * math.sin(i * .9) + 1.2 * math.sin(i * .37)
    pts += [(x, y, d + wave * k) for d, y, k in ((11, -4.8, 1), (20, -3.3, 1), (30, -2.7, 1), (53, -1.9, 0))]
for i in range(n):
    for j in range(3): a = i * 4 + j; faces.append((a, a + 1, a + 5, a + 4))
shore.mesh(pts, faces, "dcc48f", "rough", True)
shore.box((0, -1.0, 54), (480, 3.4, 3), "b9b3a6", "rough"); shore.box((0, .6, 62), (480, .3, 15), "cfc8ba", "rough")
for i in range(80): shore.rod((-237 + 6 * i, .7, 53), (-237 + 6 * i, 1.7, 53), .06, WHITE, sides=4)
shore.rod((-240, 1.7, 53), (240, 1.7, 53), .06, WHITE, sides=4)
walls = ["e9c9b8", "f3e3b3", "b7d3dd", "f2ece0", "cfe0c3", "e9b5bd", "d9cbe6"]
x, k = -200, 0
while x < 195:
    w, h = random.uniform(8, 12), random.uniform(10, 16); c = walls[k % 7]; k += 1; r = h + .7; m = x + w / 2; e = w / 2 - .08
    shore.box((m, .7 + h / 2, 75), (2 * e, h, 10), c, "rough")
    shore.mesh([(x, r, 69.6), (x + w, r, 69.6), (x + w, r, 80.4), (x, r, 80.4), (m, r + 3.4, 69.6), (m, r + 3.4, 80.4)], [(4, 1, 0), (1, 4, 5, 2), (3, 2, 5), (3, 5, 4, 0)], "7b5148" if k % 3 else "59636f", "rough")
    for floor in range(int(h // 3.2)):
        for s in (.28, .72):
            shore.box((x + w * s, 2.5 + floor * 3.2, 69.95), (1.5, 1.9, .3), "3b5468", "window", extra=random.random()); shore.box((x + w * s, 1.45 + floor * 3.2, 69.8), (1.9, .18, .5), WHITE)
    for j in range(6):
        a, b = m + w * .8 * (j / 6 - .5), m + w * .8 * ((j + 1) / 6 - .5)
        shore.mesh([(a, 3.9, 69.9), (b, 3.9, 69.9), (b, 3.3, 68.3), (a, 3.3, 68.3)], [(0, 1, 2, 3)], WHITE if j % 2 else (RED if k % 2 else BLUE))
    x += w
for i in range(24): deckchair(shore, random.uniform(-90, 90), -2.42, random.uniform(33, 44), random.uniform(-30, 30), random.choice([RED, BLUE, YELLOW, GREEN]))
for i in range(22):
    x, z, c = random.uniform(-110, 95), random.uniform(33, 45), random.choice([RED, BLUE, YELLOW, PINK]); shore.rod((x, -2.6, z), (x, .3, z), .05, WHITE, sides=4)
    for s in range(8):
        a, b = s * TAU / 8, (s + 1) * TAU / 8
        shore.sheet([(x, .6, z), (x + 1.7 * math.cos(a), -.1, z + 1.7 * math.sin(a)), (x + 1.7 * math.cos(b), -.1, z + 1.7 * math.sin(b))], [(0, 1, 2)], c if s % 2 else WHITE)
for i in range(9): shore.ball((-260 + 65 * i, -8, 150 + 20 * (i % 3)), (75, 26 + 9 * (i * 7 % 4), 40), "7fa88a", "rough", (28, 12))
shore.save()

# ---- What stands by each hole ----------------------------------------------------
holes = Model("holes")
def lighthouse(m):
    x, z = 6.0, -17.5
    for i in range(12):
        a, b = i * TAU / 12, (i + 1) * TAU / 12; p, q = (x + 1.55 * math.cos(a), z + 1.55 * math.sin(a)), (x + 1.55 * math.cos(b), z + 1.55 * math.sin(b))
        m.rod((p[0], 9.3, p[1]), (p[0], 10.05, p[1]), .03, WHITE, "gloss", 4); m.rod((p[0], 10.05, p[1]), (q[0], 10.05, q[1]), .03, WHITE, "gloss", 4)
    m.rod((x, 9.18, z), (x, 9.36, z), 1.7, WOOD, "timber", 20)
    for i in range(44):      # rocks at its foot
        a, d, r = random.uniform(0, TAU), random.uniform(3.0, 5.0), random.uniform(.4, 1.0)
        with m.at((x + d * math.cos(a), -3.3 + (5 - d) * .7, z + d * math.sin(a)), [random.uniform(0, 360) for _ in range(3)]): m.ball((0, 0, 0), (r, r * .75, r * .8), random.choice(["8d8a86", "7d7a78", "9a968e"]), "rough", (7, 5))
    m.bunting((-17.2, 4.2, -8), (-13.2, 3.4, -7.0), .4); m.bunting((-13.2, 3.4, -7.0), (-4.2, 3.4, -7.0), .8)      # beside the green, clear of the view from the tee
    for x in (-13.2, -4.2): m.rod((x, -4.5, -6.8), (x, 3.5, -6.8), .06, WHITE, "gloss", 6); m.ball((x, 3.55, -6.8), .1, BRASS, "brass", (8, 6))
def skelter(m):
    x, z = -40.0, -10.0
    m.rod((x, 18.4, z), (x, 21.2, z), .06, WHITE, "gloss", 5); start = len(m.points); m.sheet([(x, 21.1, z), (x, 20.0, z), (x + 2.2, 20.55, z)], [(0, 1, 2)], RED); m.moves[start + 2] = 1.6
    line = []
    for r in road("seaside-pier_2-helter-skelter", "h2-lane")[::2]:
        d = math.hypot(r[0] - x, r[2] - z); k = (d + 2.75) / d
        if r[5] > .9 or r[4] > .9: line.append((x + (r[0] - x) * k, r[1] + 2.05, z + (r[2] - z) * k))
    m.bulbs(line, .9, .09)
def swing(m):
    for s in (-1, 1):
        for t in (-1, 1): m.festoon((5, 8.3, -66 + s * 7.3), (5 + t * 9, .75, -66 + s * 2.05), .5, .8)
    m.ball((5, 8.4, -58.5), .4, BRASS, "brass"); m.ball((5, 8.4, -73.5), .4, BRASS, "brass")
def coins(m):
    x, z, y = 16.4, -92.0, 3.4      # a curved arcade sign on the cabinet
    front = [(x, y + 3.75, z - 6.2)] + [(x, y + 4.6 + 2.0 * math.sin(math.pi * i / 24), z - 6.2 + 12.4 * i / 24) for i in range(25)] + [(x, y + 3.75, z + 6.2)]
    n = len(front); back = [(p[0] + .35, p[1], p[2]) for p in front]
    m.mesh(front + back, [tuple(range(n)), tuple(range(n, 2 * n))[::-1]] + [(i, n + i, n + (i + 1) % n, (i + 1) % n) for i in range(n)], "b8322f", "paint")
    m.bulbs([(p[0] - .06, p[1], p[2]) for p in front], .5, .1); m.words("PENNY FALLS", (x - .06, y + 5.2, z), 1.3, "ffd35a", "brass", -90)
    for s in (-1, 1): m.rod((x - .12, y + 4.72, z + s * 5.35), (x + .02, y + 4.72, z + s * 5.35), .45, BRASS, "brass", 20)
    for k in range(9): m.box((17.95 + .12, y + 1.95, z - 5.4 + k * 1.35), (.16, 2.1, .72), "f3dfae" if k % 2 else "8e2320", "gloss")
def dipper(m):
    line = road("seaside-pier_7-big-dipper", "h7-lane")
    for i in range(1, len(line) - 6, 6):      # cross braces, like a real wooden coaster
        a, b = line[i], line[i + 6]
        for s in (-1, 1):
            h = -2.4
            while h + 2.2 < min(a[1], b[1]) - .4: m.rod((a[0] + s * 2.1, h, a[2]), (b[0] + s * 2.1, h + 2.2, b[2]), .07, WHITE, "paint", 4); h += 2.2
    for a in range(24): t = a * TAU / 24; m.ball((-20.5 + 5.2 * math.cos(t), 4.12, -155 + 5.2 * math.sin(t)), .1, RED if a % 2 else "ffdf9a", "bulb", (6, 4), a % 4 / 4)
for each in (lighthouse, skelter, swing, coins, dipper): each(holes)
for file, id, first in (("seaside-pier_3-swing-boat", "h3-lane", 0), ("seaside-pier_4-broken-boards", "h4-run-up", 0), ("seaside-pier_4-broken-boards", "h4-landing", 0), ("seaside-pier_5-penny-falls", "h5-lane", 0), ("seaside-pier_6-carousel", "h6-lane", 0), ("seaside-pier_7-big-dipper", "h7-lane", 0)): rail_bulbs(holes, file, id, first=first)
rail_bulbs(holes, "seaside-pier", "lane")
holes.save()
# These go see-through along with what they are on, so they are models of their own.
def lighthouse_windows(m):
    x, z = 6.0, -17.5
    for y, a in ((2.6, 40), (5.0, 86), (7.4, 52)):
        r = 2.17 - .11 * y; t = math.radians(a); m.box((x + r * math.cos(t), y, z + r * math.sin(t)), (.2, .85, .6), WHITE, "gloss", (0, -a, 0)); m.box((x + (r + .05) * math.cos(t), y, z + (r + .05) * math.sin(t)), (.2, .65, .4), "24405a", "window", (0, -a, 0), .1)
def skelter_windows(m):
    x, z = -40.0, -10.0
    for k in range(5): a = 57 + k * 86; t = math.radians(a); r = 2.87 - .055 * k * 2.4; y = 1.2 + 2.6 * k; m.box((x + r * math.cos(t), y, z + r * math.sin(t)), (.2, 1.2, .8), WHITE, "gloss", (0, -a, 0)); m.box((x + (r + .05) * math.cos(t), y, z + (r + .05) * math.sin(t)), (.2, 1.0, .6), "24405a", "window", (0, -a, 0), .1)
def boards(m):
    x, z = -43.5, -46.0      # MIND THE GAP, on a painted board between two poles, high enough for the camera to go under
    for s in (-1, 1): m.rod((x, -4.5, z + s * 2.6), (x, 6.7, z + s * 2.6), .13, WHITE, "gloss", 8); m.ball((x, 6.8, z + s * 2.6), .2, BRASS, "brass", (10, 7))
    m.box((x, 5.8, z), (.16, 1.3, 5.2), RED, "paint")
    for s in (-1, 1): m.words("MIND THE GAP", (x + s * .09, 5.78, z), .68, WHITE, "gloss", 90 * s, .02)
    m.bulbs([(x, 6.5, z - 2.4), (x, 6.5, z + 2.4)], .48, .07)
for name, make in (("panes-1", lighthouse_windows), ("panes-2", skelter_windows), ("gap", boards)): made = Model(name); made.moves = {}; make(made); made.save()

# An arch over the start of the big dipper. It is on its own so that it can turn see-through.
arch = Model("arch"); z, n = -90.5, 28
for s in (-1, 1): arch.rod((-20.5 + s * 2.75, -4.5, z), (-20.5 + s * 2.75, 5.4, z), .16, RED, "gloss", 10)
pts = [(-20.5 + 3.3 * math.cos(math.pi * i / n), 5.3 + 2.5 * math.sin(math.pi * i / n), z) for i in range(n + 1)] + [(-20.5 + 2.6 * math.cos(math.pi * i / n), 5.0 + .8 * math.sin(math.pi * i / n), z) for i in range(n, -1, -1)]
m = len(pts)
for side, dz in ((1, 0), (-1, -.3)):
    half = [(p[0], p[1], p[2] + dz) for p in pts]
    for i in range(n): q = (i, i + 1, m - 2 - i, m - 1 - i); arch.mesh([half[k] for k in q], [(0, 1, 2, 3)[::side]], NAVY, "paint")
arch.mesh(pts + [(p[0], p[1], p[2] - .3) for p in pts], [(i, m + i, m + (i + 1) % m, (i + 1) % m) for i in range(m)], YELLOW, "gloss")
arch.bulbs([(p[0], p[1] - .05, p[2] + .06) for p in pts[:n + 1]], .42, .09)
arch.words("BIG", (-20.5, 7.12, z + .05), .62, "ffd98a", "bulb"); arch.words("DIPPER", (-20.5, 6.38, z + .05), .82, "ffd98a", "bulb")
arch.save()

# ---- The cruise ship, sailing towards +x ------------------------------------------
ship = Model("ship")
rings = [(-70, -66, 6, 8, 10), (-60, -60, 10, 10.5, 10), (30, 30, 10, 10.5, 10), (48, 52, 7, 9.5, 10.8), (60, 68, 2.5, 6, 12), (65, 77, .15, .4, 13.5)]
for low, high, c in ((0, .8, "2b4d78"), (.8, 1.0, WHITE)):
    pts = [(ua + (ub - ua) * t, -.4 + (top + .4) * t, s * (wa + (wb - wa) * t)) for ua, ub, wa, wb, top in rings for s in (1, -1) for t in (low, high)]
    n = len(rings); faces = []
    for i in range(n - 1): a, b = i * 4, i * 4 + 4; faces += [(a, b, b + 1, a + 1), (a + 2, a + 3, b + 3, b + 2), (a + 1, b + 1, b + 3, a + 3)]
    ship.mesh(pts, faces + [(0, 1, 3, 2)], c)
y = 10.0
for d in range(7):
    back, front, w = -62 + d * 2.2, 46 - d * 3.6, 20.4 - (d > 4) * 2; mid, long = (back + front) / 2, front - back
    ship.box((mid, y + 1.5, 0), (long, 3.0, w), WHITE); ship.box((mid, y + 3.0, 0), (long + 1.6, .3, w + 1.8), WHITE)
    for i in range(int(long / 3.2)):
        for s in (1, -1): u = back + 2 + i * 3.2; o = random.random(); ship.mesh([(u - 1, y + .7, s * (w / 2 + .1)), (u + 1, y + .7, s * (w / 2 + .1)), (u + 1, y + 2.3, s * (w / 2 + .1)), (u - 1, y + 2.3, s * (w / 2 + .1))], [(0, 1, 2, 3)[::s]], "2f4a63", "window", False, o)
    for v in range(-4, 5): ship.mesh([(front + .1, y + .9, v * 2.1 - .8), (front + .1, y + .9, v * 2.1 + .8), (front + .1, y + 2.3, v * 2.1 + .8), (front + .1, y + 2.3, v * 2.1 - .8)], [(3, 2, 1, 0)], "2f4a63", "window", False, .3)
    y += 3.1
for u in range(-44, 34, 11):
    for s in (1, -1): ship.ball((u, 12.2, s * 12), (3.4, 1.2, 1.2), "f08a3c", detail=(8, 5))
ship.box((14, y + 1.4, 0), (9, 2.8, 22), WHITE); ship.box((18.6, y + 1.6, 0), (.2, 1.4, 21), "2f4a63", "window", extra=.1)
for u, h in ((-20, 13), (-36, 11)):
    for lo, hi, c in ((0, .62, RED), (.62, .78, YELLOW), (.78, 1, NAVY)): ship.rod((u - 3.5 * lo, y + h * lo, 0), (u - 3.5 * hi, y + h * hi, 0), 3.6, c, sides=16)
ship.rod((8, y + 2, 0), (6, y + 15, 0), .35, WHITE, sides=6); ship.rod((7, y + 9, -4), (7, y + 9, 4), .2, WHITE, sides=5)
ship.bulbs([(76, 14, 0), (6, y + 15, 0), (-24, y + 13.5, 0), (-68, 11, 0)], 3.2, .5, ("ffdf9a", "ff8a6a", "8fd0ff", "ffe9b0"))
ship.save()

# ---- Little boats, buoys and gulls ------------------------------------------------
sail = Model("sail")      # sails towards +x, sits on the water
sail.ball((.4, .25, 0), (3, .7, .9), WHITE, "gloss", (14, 8)); sail.rod((0, .5, 0), (0, 8.7, 0), .07, WOOD, sides=6)
for s in (1, -1): d = .02 * s; sail.mesh([(-.1, 1.4, d), (-.1, 8.5, d), (-3.0, 1.5, d + .5)], [(0, 1, 2)[::-s]], WHITE); sail.mesh([(.15, 1.2, d), (.15, 7.2, d), (2.6, 1.0, d + .2)], [(0, 1, 2)[::s]], RED)
sail.save()
buoy = Model("buoy"); buoy.ball((0, .2, 0), (.5, .55, .5), RED, "gloss"); buoy.rod((0, .5, 0), (0, 1.6, 0), .06, WHITE, sides=5); buoy.ball((0, 1.65, 0), .1, "ff8f7a", "bulb", (6, 4)); buoy.save()
gull = Model("gull")      # flies towards -z
gull.ball((0, 0, 0), (.13, .13, .32), "f7f5ef", detail=(8, 6)); gull.ball((0, .06, -.3), (.09, .09, .11), "f7f5ef", detail=(8, 6)); gull.rod((0, .05, -.38), (0, .03, -.53), .025, YELLOW, top=.005, sides=5)
gull.moves = {}
for s in (-1, 1):
    start = len(gull.points)
    gull.sheet([(s * .08, .05, -.13), (s * .08, .05, .13), (s * .55, .14, -.12), (s * .55, .14, .1), (s * 1.05, .06, .08), (s * 1.0, .06, .16)], [(0, 1, 3, 2), (2, 3, 5, 4)], "aeb6bd", "wing")
    for k, v in ((0, 0), (1, 0), (2, .35), (3, .35), (4, 1), (5, 1)): gull.moves[start + k] = v
gull.save()

# ---- The carousel -----------------------------------------------------------------
def galloper():
    """Grown from a skeleton. Its nose is at -z. The game picks the coat, mane and saddle."""
    pts = {"rump": (0, -.62, 0, .3), "belly": (0, -.05, -.05, .3), "chest": (0, .5, .06, .28), "neck": (0, .82, .42, .19), "poll": (0, 1.0, .78, .14), "nose": (0, 1.38, .58, .085),
           "fl1": (.14, .62, -.3, .1), "fl2": (.14, .98, -.42, .065), "fl3": (.14, .82, -.75, .05), "fl4": (.14, .74, -.84, .07), "fr1": (-.14, .6, -.35, .1), "fr2": (-.14, .85, -.62, .065), "fr3": (-.14, .55, -.86, .05), "fr4": (-.14, .47, -.94, .07),
           "bl1": (.15, -.72, -.36, .13), "bl2": (.15, -.98, -.6, .07), "bl3": (.15, -1.22, -.86, .05), "bl4": (.15, -1.3, -.95, .07), "br1": (-.15, -.62, -.38, .13), "br2": (-.15, -.82, -.68, .07), "br3": (-.15, -1.02, -.94, .05), "br4": (-.15, -1.09, -1.03, .07)}
    names = list(pts); joins = [("rump", "belly"), ("belly", "chest"), ("chest", "neck"), ("neck", "poll"), ("poll", "nose")]
    for l, to in (("fl", "chest"), ("fr", "chest"), ("bl", "rump"), ("br", "rump")): joins += [(to, l + "1"), (l + "1", l + "2"), (l + "2", l + "3"), (l + "3", l + "4")]
    me = bpy.data.meshes.new("horse"); me.from_pydata([pts[n][:3] for n in names], [(names.index(a), names.index(b)) for a, b in joins], [])
    o = bpy.data.objects.new("horse", me); bpy.context.scene.collection.objects.link(o); o.modifiers.new("s", "SKIN")
    for i, n in enumerate(names): o.data.skin_vertices[0].data[i].radius = (pts[n][3],) * 2
    o.data.skin_vertices[0].data[1].use_root = True; s = o.modifiers.new("d", "SUBSURF"); s.levels = 2; bpy.context.view_layer.update()
    got = o.evaluated_get(bpy.context.evaluated_depsgraph_get()).to_mesh(); g = lambda x, y, z: (x, z, -y)
    h = Model("horse"); h.mesh([g(*v.co) for v in got.vertices], [tuple(p.vertices) for p in got.polygons], "ffffff", "coat", True); bpy.data.objects.remove(o)
    def blob(x, y, z, a, b, c, colour, kind, turn=0):
        with h.at(g(x, y, z), (-turn, 0, 0)): h.ball((0, 0, 0), (a, c, b), colour, kind, (10, 7))
    blob(0, -.08, .2, .27, .3, .13, "ffffff", "saddle"); blob(0, .12, .33, .1, .06, .1, BRASS, "brass"); blob(0, -.32, .32, .2, .06, .1, BRASS, "brass")
    for i in range(7): t = i / 6; blob(0, .55 + .43 * t, .42 + .5 * t, .05, .13, .15, "ffffff", "mane", 28)
    for i in range(6): t = i / 5; blob(0, -.9 - .35 * t, .1 - .45 * t * t, .09 - .03 * t, .15, .1, "ffffff", "mane", -23 - 34 * t)
    for s in (-1, 1): h.rod(g(s * .07, .97, .86), g(s * .08, .97, 1.02), .035, "ffffff", "coat", 6, .005); h.ball(g(s * .105, 1.12, .76), .03, "15171b", "gloss", (6, 5))
    h.rod(g(0, .47, .03), g(0, .56, .01), .31, "ffffff", "saddle", 16)
    for i in range(5): h.ball(g(.2 * math.cos(i * .8 - 1.6), .58, .2 * math.sin(i * .8 + 3.6) + .02), .05, (RED, YELLOW, BLUE, WHITE, PINK)[i], "gloss", (6, 5))
    h.save()
galloper()
ROOF, R = 5.4, 6.0
ring = Model("carousel")      # everything that turns with the floor, whose top is y 0
for i in range(16):
    a, b = TAU * i / 16, TAU * (i + 1) / 16; r = R + .5; p, q = (r * math.cos(a), ROOF, r * math.sin(a)), (r * math.cos(b), ROOF, r * math.sin(b)); top = (0, ROOF + 2.0, 0)
    ring.mesh([top, p, q], [(0, 2, 1)], PINK if i % 2 else WHITE); ring.mesh([(0, ROOF + 1.9, 0), p, q], [(0, 1, 2)], "f3e3c4")
    ring.bulbs([(r * .96 * math.cos(a), ROOF + .14, r * .96 * math.sin(a)), (.5 * math.cos(a), ROOF + 1.92, .5 * math.sin(a))], .85, .055)
for i in range(32):
    a0, a1, r, m = TAU * i / 32, TAU * (i + 1) / 32, R + .56, 7; arc = [a0 + (a1 - a0) * k / (m - 1) for k in range(m)]
    pts = [(r * math.cos(a), ROOF - .02, r * math.sin(a)) for a in arc] + [(r * math.cos(a), ROOF - .28 - .32 * math.sin(math.pi * k / (m - 1)), r * math.sin(a)) for k, a in enumerate(arc)]
    ring.sheet(pts, [(k, k + 1, m + k + 1, m + k) for k in range(m - 1)], RED if i % 2 else WHITE, "gloss")
ring.bulbs([((R + .7) * math.cos(TAU * a / 60), ROOF + .04, (R + .7) * math.sin(TAU * a / 60)) for a in range(61)], .62, .085)
for i in range(16): a = TAU * (i + .5) / 16; ring.box((1.3 * math.cos(a), .45, 1.3 * math.sin(a)), (.06, .6, .36), "dfe9ee", "brass", (0, -math.degrees(a), 0))
for i in range(6):
    a = TAU * i / 6; x, z = R * .68 * math.cos(a), R * .68 * math.sin(a); turns, n = 9, 90; pts = []      # twisted brass poles
    for k in range(n + 1): t = TAU * turns * k / n; pts.append((x + .075 * math.cos(t), .1 + 5.2 * k / n, z + .075 * math.sin(t)))
    for p, q in zip(pts, pts[1:]): ring.rod(p, q, .045, BRASS, "brass", 5, caps=False)
ring.save()

# ---- The swing boat: hangs from y 0, bottom of the hull at -8.2 ---------------------
boat = Model("swing"); n = 16
def keel(u): return -8.2 + 1.2 * abs(u) ** 2.4
def half_wide(u): return 1.1 * (1 - .45 * abs(u) ** 3)
sections = [(-1 + 2 * i / n) for i in range(n + 1)]; m = 7
for band, (lo, hi, c) in enumerate(((0, .55, RED), (.55, .8, WHITE), (.8, 1.0, RED))):
    for s in (1, -1):
        pts = []
        for u in sections:
            for k in range(3): t = lo + (hi - lo) * k / 2; up = keel(u) + (-7.0 + .25 * u * u - keel(u)) * t; pts.append((2.1 * u * (1 + .06 * t), up, s * half_wide(u) * (.55 + .45 * math.sin(t * math.pi / 2))))
        boat.mesh(pts, [f[::s] for i in range(n) for k in range(2) for f in [(i * 3 + k, i * 3 + 3 + k, i * 3 + 4 + k, i * 3 + 1 + k)]], c, "gloss", True)
under = [(2.1 * u, keel(u), s * half_wide(u) * .55) for u in sections for s in (1, -1)]
boat.mesh(under, [(2 * i, 2 * i + 1, 2 * i + 3, 2 * i + 2) for i in range(n)], RED, "gloss", True)
for u in (0, n): i = u * 3; e = sections[u]; boat.sheet([(2.1 * e, keel(e), -half_wide(e) * .55), (2.1 * e, keel(e), half_wide(e) * .55), (2.226 * e, -6.75, half_wide(e)), (2.226 * e, -6.75, -half_wide(e))], [(0, 1, 2, 3)], RED, "gloss")
for s in (1, -1):
    line = [(2.226 * u, -7.0 + .25 * u * u, s * half_wide(u)) for u in sections]
    for p, q in zip(line, line[1:]): boat.rod(p, q, .07, BRASS, "brass", 6, caps=False)
for e in (-1, 1): boat.rod((2.226 * e, -6.75, -.6), (2.226 * e, -6.75, .6), .07, BRASS, "brass", 6); boat.ball((2.3 * e, -6.7, 0), .2, BRASS, "brass")
boat.box((0, -7.35, 0), (3.6, .06, 1.8), WOOD, "wood")
for u in (-1.2, -.4, .4, 1.2): boat.box((u, -7.1, 0), (.35, .08, 1.9), YELLOW, "gloss")
for s in (-1, 1):
    for t in (-1, 1): boat.rod((s * 1.6, -6.9, t * .85), (0, 0, t * .3), .055, WHITE, "gloss", 6)
boat.rod((0, 0, -.5), (0, 0, .5), .22, BRASS, "brass", 12); boat.save()

# ---- The ferry between holes: bow at +x, the water at y 0 --------------------------
ferry = Model("ferry"); L, n = 3.0, 14
def plan(u): return 1.2 * (1 - max(0, u) ** 3.2) * (1 - .18 * max(0, -u) ** 3) + .03
us = [-1 + 2 * i / n for i in range(n + 1)]
for lo, hi, c in ((0, .35, NAVY), (.35, .8, WHITE), (.8, 1.0, RED)):
    for s in (1, -1):
        pts = [(L * u * (.9 + .1 * t) + .12 * t, -.45 + (1.27 + .28 * max(0, u) ** 2) * t, s * plan(u) * (.72 + .28 * t ** .6)) for u in us for t in (lo, (lo + hi) / 2, hi)]
        ferry.mesh(pts, [(i * 3 + k, i * 3 + 3 + k, i * 3 + 4 + k, i * 3 + 1 + k)[::s] for i in range(n) for k in range(2)], c, "gloss", True)
for lo, hi, c in ((0, .35, NAVY), (.35, .8, WHITE), (.8, 1.0, RED)):      # the back, which meets the sides all the way up
    ferry.sheet([(-L * (.9 + .1 * t) + .12 * t, -.45 + 1.27 * t, s * plan(-1) * (.72 + .28 * t ** .6)) for t in (lo, (lo + hi) / 2, hi) for s in (-1, 1)], [(0, 1, 3, 2), (2, 3, 5, 4)], c, "gloss")
ferry.mesh([(L * u * .97 + .1, .8, s * (plan(u) - .05)) for u in us for s in (1, -1)], [(2 * i + 1, 2 * i, 2 * i + 2, 2 * i + 3) for i in range(n)], WOOD, "deck")
for s in (1, -1):
    line = [(L * u + .12, .84 + .28 * max(0, u) ** 2, s * plan(u)) for u in us]
    for p, q in zip(line, line[1:]): ferry.rod(p, q, .06, WOOD, "wood", 6, caps=False)
    for x in (.35, 2.05): ferry.rod((x, .8, s * .85), (x, 1.72, s * .85), .035, BRASS, "brass", 6)
    with ferry.at((-1.6, .45, s * 1.24), (90, 0, 0)):      # life rings
        for i in range(16):
            a, b = TAU * i / 16, TAU * (i + 1) / 16; ferry.rod((.3 * math.cos(a), 0, .3 * math.sin(a)), (.3 * math.cos(b), 0, .3 * math.sin(b)), .075, RED if i // 2 % 2 else WHITE, "gloss", 6, caps=False)
for k in range(10):      # a stripy canopy at the front, so you can see who's sitting at the back
    a, b = .15 + .21 * k, .36 + .21 * k; m = 6; arc = [(-1.05 + 2.1 * j / m) for j in range(m + 1)]
    ferry.sheet([(x, 1.95 - .22 * (z / 1.05) ** 2, z) for x in (a, b) for z in arc], [(j, j + 1, m + 2 + j, m + 1 + j) for j in range(m)], RED if k % 2 else WHITE)
ferry.bulbs([(.15, 1.72, 1.07), (2.25, 1.72, 1.07)], .3, .05); ferry.bulbs([(.15, 1.72, -1.07), (2.25, 1.72, -1.07)], .3, .05)
ferry.rod((-2.7, .8, 0), (-2.9, 2.1, 0), .03, WOOD, "wood", 5); ferry.moves = {}
start = len(ferry.points); ferry.sheet([(-2.88, 2.05, 0), (-2.82, 1.6, 0), (-3.65, 1.75, 0)], [(0, 1, 2)], BLUE); ferry.moves[start + 2] = .5; ferry.save()

# ---- The chopper, nose at -z, standing on y 0. The game makes its rotors ------------
chop = Model("chopper"); n = 18
spine = [(-1.95, 1.55, .1), (-1.75, 1.62, .55), (-1.2, 1.75, 1.0), (-.4, 1.85, 1.24), (.5, 1.9, 1.24), (1.3, 2.0, .95), (2.0, 2.12, .5), (3.2, 2.2, .3), (5.0, 2.35, .18)]
def hull(z0, z1, c, kind, grow=1.0, arc=(0, n)):
    ring_ = [(z, y, r) for z, y, r in spine if z0 <= z <= z1]
    pts = [(math.cos(TAU * k / n) * r * grow, y + math.sin(TAU * k / n) * r * (1.05 if r > .6 else 1) * grow, z - (grow - 1) * 1.6) for z, y, r in ring_ for k in range(n)]
    chop.mesh(pts, [(i * n + k % n, i * n + (k + 1) % n, i * n + n + (k + 1) % n, i * n + n + k % n) for i in range(len(ring_) - 1) for k in range(*arc)], c, kind, True)
hull(-2, -1.2, RED, "gloss"); hull(-1.2, 3.2, RED, "gloss", 1, (-1, 10)); hull(-1.2, 3.2, WHITE, "gloss", 1, (10, 17)); hull(3.2, 5.1, RED, "gloss"); hull(-1.95, -.4, "8cc6dc", "glass", 1.015, (-1, 10));
for arc in ((0, 3), (6, 9)): hull(.5, 1.3, "8cc6dc", "glass", 1.015, arc)
chop.ball((0, 2.35, 5.0), .2, RED, "gloss", (12, 8))
for s in (-1, 1):
    chop.rod((s * .95, .1, -1.9), (s * .95, .1, 1.7), .07, "5c6470", "gloss", 8); chop.rod((s * .95, .1, -1.9), (s * .95, .32, -2.2), .07, "5c6470", "gloss", 8)
    for z in (-.8, .9): chop.rod((s * .95, .1, z), (s * .6, 1.1, z), .05, "5c6470", "gloss", 6)
chop.rod((0, 2.9, 0), (0, 3.5, 0), .16, "5c6470", "gloss", 10); chop.box((0, 3.05, .35), (.8, .5, 1.5), RED, "gloss")
chop.mesh([(s * .05, y, z) for s in (1, -1) for y, z in ((2.3, 4.3), (2.3, 5.1), (3.6, 5.45), (3.6, 4.95))], [(0, 3, 2, 1), (4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)], WHITE, "gloss")
chop.box((0, 2.5, 4.3), (1.9, .06, .5), WHITE, "gloss"); chop.ball((0, .75, -.6), .12, "ffdf9a", "bulb", (8, 6)); chop.ball((0, 3.68, 5.2), .08, "ff6a5a", "bulb", (6, 4)); chop.save()
