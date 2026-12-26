"""The shapes the office is made of, and how they get into the game.

Each office hole has a script of its own (office_meeting.py and so on) that builds its
things around the pieces in the course file, then calls save(). That shades the corners and
writes courses/models/office-<hole>.glb, with one mesh for each piece, named after the piece's
id. gadgets/office_look.gd hangs each mesh on its piece, so they move together.

Places inside a part are Blender's: x across, y away from you (the game's -z), z up. The
origin is under the middle of the piece, on the table."""
import json, math, os, random, sys
import bpy, bmesh
from mathutils import Euler, Matrix, Vector
from mathutils.bvhtree import BVHTree

R = math.radians
SANS = "/usr/share/fonts/truetype/liberation/LiberationSans-Bold.ttf"
_made, _parts, _ghosts = {}, [], []
_pieces, _ground = {}, 0.0


def start(courses, file):
    global _pieces, _courses
    bpy.ops.wm.read_factory_settings(use_empty=True)
    _made.clear(); _parts.clear(); _ghosts.clear()
    _courses = courses
    _pieces = {p["id"]: p for p in json.load(open(f"{courses}/{file}.json"))["pieces"]}
    return _pieces


# ---- Paint -----------------------------------------------------------------------
def mat(colour, rough=.6, kind="vinyl"):
    """`kind` picks how gadgets/office_look.gd paints it: vinyl, glow, wood, cloth, glass or
    steel. For glow, `rough` is how bright it is, and for glass how solid."""
    key = (colour.lstrip("#"), rough, kind)
    if key not in _made:
        m = bpy.data.materials.new("%s|%s|%s" % (kind, key[0], rough))
        _made[key] = m
    return _made[key]


def vinyl(colour, rough=.4): return mat(colour, rough)
def glow(colour, much=1.0): return mat(colour, much, "glow")
def glass(colour, much=.3): return mat(colour, much, "glass")
def steel(colour="dfe4ea", rough=.25): return mat(colour, rough, "steel")


# ---- Shapes ----------------------------------------------------------------------
def add(o, m=None):
    bpy.context.scene.collection.objects.link(o)
    if m: o.data.materials.append(m)
    return o


def mesh(points, faces, m, smooth=False):
    d = bpy.data.meshes.new("m"); d.from_pydata([tuple(p) for p in points], [], faces); d.update()
    if smooth:
        for p in d.polygons: p.use_smooth = True
    return add(bpy.data.objects.new("m", d), m)


def place(o, x, y, z, turn=(0, 0, 0)):
    o.location = (x, y, z); o.rotation_euler = [R(a) for a in turn]
    return o


def box(x, y, z, wide, long, high, m, round=.2, turn=(0, 0, 0), step=0, seg=3):
    """x and y are its middle, z its foot. With `step` it is cut up, so that it can hold soft shadows."""
    a, c, h = wide / 2, long / 2, high / 2
    o = mesh([(i * a, j * c, k * h) for i in (-1, 1) for j in (-1, 1) for k in (-1, 1)],
             [(0, 1, 3, 2), (4, 6, 7, 5), (0, 4, 5, 1), (2, 3, 7, 6), (0, 2, 6, 4), (1, 5, 7, 3)], m)
    if step:
        b = bmesh.new(); b.from_mesh(o.data)
        for axis in range(3):
            edges = [e for e in b.edges if abs((e.verts[0].co - e.verts[1].co)[axis]) > step]
            if edges:
                cuts = math.ceil(max(e.calc_length() for e in edges) / step) - 1
                bmesh.ops.subdivide_edges(b, edges=edges, cuts=cuts, use_grid_fill=True)
        b.to_mesh(o.data); b.free()
    place(o, x, y, z + h, turn)
    r = min(round, min(wide, long, high) * .45)
    if r > .004:
        b = o.modifiers.new("b", "BEVEL"); b.width = r; b.segments = seg if r > .06 else 1; b.limit_method = "ANGLE"; b.harden_normals = True
        for p in o.data.polygons: p.use_smooth = True
    return o


def plate(x0, x1, y0, y1, z, m, step=1.0):
    """A flat top on its own, cut up small enough for soft shadows."""
    nx, ny = max(1, round((x1 - x0) / step)), max(1, round((y1 - y0) / step))
    v = [(x0 + (x1 - x0) * i / nx, y0 + (y1 - y0) * j / ny, z) for j in range(ny + 1) for i in range(nx + 1)]
    return mesh(v, [(j * (nx + 1) + i, j * (nx + 1) + i + 1, (j + 1) * (nx + 1) + i + 1, (j + 1) * (nx + 1) + i) for j in range(ny) for i in range(nx)], m)


def lathe(x, y, z, line, m, n=28, turn=(0, 0, 0), smooth=True):
    """A line of (radius, height) spun round."""
    v, f = [], []
    for r, h in line: v += [(r * math.cos(i * math.tau / n), r * math.sin(i * math.tau / n), h) for i in range(n)]
    for j in range(len(line) - 1):
        for i in range(n): k = (i + 1) % n; f.append((j * n + i, j * n + k, (j + 1) * n + k, (j + 1) * n + i))
    f.append(tuple(range(n))[::-1]); f.append(tuple(range((len(line) - 1) * n, len(line) * n)))
    o = place(mesh(v, f, m, smooth), x, y, z, turn)
    if smooth: e = o.modifiers.new("e", "EDGE_SPLIT"); e.split_angle = R(40)
    return o


def cyl(x, y, z, r, h, m, round=.15, turn=(0, 0, 0), n=28, top=None):
    top = r if top is None else top
    b = min(round, r * .4, h * .4)
    if b < .01: return lathe(x, y, z, [(r, 0), (top, h)], m, n, turn)
    return lathe(x, y, z, [(r - b, 0), (r - b * .3, b * .3), (r, b), (top, h - b), (top - b * .3, h - b * .3), (top - b, h)], m, n, turn)


def cup(x, y, z, r1, r2, h, m, t=.35, turn=(0, 0, 0), n=32):
    return lathe(x, y, z, [(r1 - .06, 0), (r1, .08), (r2, h), (r2 - t, h), (r1 - t, t), (.01, t)], m, n, turn)


def ball(x, y, z, r, m, size=(1, 1, 1), n=20, rings=12):
    o = lathe(x, y, z, [(max(.001, r * math.sin(i * math.pi / rings)), -r * math.cos(i * math.pi / rings)) for i in range(rings + 1)], m, n)
    o.scale = size
    return o


def tube(line, r, m, radii=None, smooth=True, loop=False, detail=6, sides=3):
    c = bpy.data.curves.new("c", "CURVE"); c.dimensions = "3D"; c.bevel_depth = r; c.bevel_resolution = sides; c.use_fill_caps = True
    if smooth:
        s = c.splines.new("BEZIER"); s.bezier_points.add(len(line) - 1)
        for i, p in enumerate(line):
            q = s.bezier_points[i]; q.co = p; q.handle_left_type = q.handle_right_type = "AUTO"; q.radius = radii[i] if radii else 1
    else:
        s = c.splines.new("POLY"); s.points.add(len(line) - 1)
        for i, p in enumerate(line): s.points[i].co = (*p, 1); s.points[i].radius = radii[i] if radii else 1
    s.use_cyclic_u = loop; s.resolution_u = detail; s.use_smooth = True
    return add(bpy.data.objects.new("c", c), m)


def ring(x, y, z, wide, r, m, turn=(0, 0, 0), size=(1, 1, 1), sides=2):
    o = tube([(wide * math.cos(a * math.pi / 6), wide * math.sin(a * math.pi / 6), 0) for a in range(12)], r, m, loop=True, detail=3, sides=sides)
    place(o, x, y, z, turn).scale = size
    return o


def text(words, x, y, z, size, m, turn=(0, 0, 0), align="CENTER", deep=0.0, font=SANS):
    """Printed flat, or standing out if it is `deep`."""
    c = bpy.data.curves.new("t", "FONT"); c.body = words; c.size = size; c.align_x = align; c.align_y = "CENTER"; c.extrude = deep; c.resolution_u = 3
    c.font = bpy.data.fonts.load(font, check_existing=True)
    return place(add(bpy.data.objects.new("t", c), m), x, y, z, turn)


def loft(rings, m, n=24, p=2.6, smooth=True):
    """Rounded squares across x and z, one after another along y: (x, y, z, half wide, half high)."""
    v, f = [], []
    for cx, cy, cz, a, h in rings:
        for i in range(n):
            c, s = math.cos(i * math.tau / n), math.sin(i * math.tau / n)
            v.append((cx + a * math.copysign(abs(c) ** (2 / p), c), cy, cz + h * math.copysign(abs(s) ** (2 / p), s)))
    for j in range(len(rings) - 1):
        for i in range(n): k = (i + 1) % n; f.append((j * n + i, (j + 1) * n + i, (j + 1) * n + k, j * n + k))
    f += [tuple(range(n)), tuple(range((len(rings) - 1) * n, len(rings) * n))[::-1]]
    return mesh(v, f, m, smooth)


def evaluated(o):
    bpy.context.view_layer.update()
    return bpy.data.meshes.new_from_object(o.evaluated_get(bpy.context.evaluated_depsgraph_get()))


def blob(shapes, m, fine=.35, soften=6, thin=0):
    """Melts several shapes into one."""
    v, f = [], []
    for o in shapes:
        me = evaluated(o); k = len(v)
        v += [o.matrix_world @ p.co for p in me.vertices]; f += [tuple(i + k for i in p.vertices) for p in me.polygons]
    for o in shapes: bpy.data.objects.remove(o)
    n = mesh(v, f, m, True)
    r = n.modifiers.new("r", "REMESH"); r.mode = "VOXEL"; r.voxel_size = fine; r.use_smooth_shade = True
    s = n.modifiers.new("s", "SMOOTH"); s.iterations = soften; s.factor = .5
    if thin: d = n.modifiers.new("d", "DECIMATE"); d.ratio = thin
    return n


def group(fn, at=(0, 0, 0), turn=(0, 0, 0), size=1):
    """Runs fn, then moves everything it made."""
    before = set(bpy.context.scene.collection.objects)
    fn(); bpy.context.view_layer.update()
    m = Matrix.Translation(at) @ Euler([R(a) for a in turn]).to_matrix().to_4x4() @ Matrix.Scale(size, 4)
    for o in set(bpy.context.scene.collection.objects) - before: o.matrix_world = m @ o.matrix_world
    bpy.context.view_layer.update()


# ---- Parts -----------------------------------------------------------------------
def _spot(id):
    """Where a piece stands: turned like it is, and the same but down on the table."""
    p = _pieces[id]; x, y, z = p["at"]; t = p.get("turn", [0, 0, 0])
    # The game turns y first, then x, then z, and its y is Blender's z.
    turn = Matrix.Rotation(R(t[1]), 4, "Z") @ Matrix.Rotation(R(t[0]), 4, "X") @ Matrix.Rotation(R(-t[2]), 4, "Y")
    return Matrix.Translation((x, -z, y)) @ turn, Matrix.Translation((x, -z, 0)) @ Matrix.Rotation(R(t[1]), 4, "Z")


class part:
    """`with part("mug-blue"):` everything made inside hangs on that piece. `then` is for a bit
    of a gadget that moves on its own, such as a laptop's lid, and `inside` where that sits.
    `with part():` is for things that belong to the room. `shade` is how far away something
    can be and still darken it, or 0 for none at all. `world` is for places in the room's own
    numbers, and `alone` for big flat things that only their own corners should darken."""
    def __init__(self, id="room", then="", inside=None, shade=6.0, floor=None, world=False, alone=False):
        self.name = id + ("--" + then if then else "")
        full, flat = _spot(id) if id in _pieces else (Matrix.Identity(4), Matrix.Identity(4))
        if floor is not None: flat = Matrix.Translation((flat[0][3], flat[1][3], floor)) @ flat.to_3x3().to_4x4()
        self.home = flat @ inside if inside else full
        self.stand = flat @ inside if inside else flat
        if world: self.stand = Matrix.Identity(4)
        self.shade, self.alone = shade, alone

    def __enter__(self): self.before = set(bpy.context.scene.collection.objects)

    def __exit__(self, *_):
        bpy.context.view_layer.update()
        self.shapes = [o for o in bpy.context.scene.collection.objects if o not in self.before]
        for o in self.shapes: o.matrix_world = self.stand @ o.matrix_world
        bpy.context.view_layer.update()
        _parts.append(self)


class ghost:
    """Things the game draws itself. They only darken what is round them."""
    def __init__(self, id=None): self.stand = _spot(id)[1] if id else Matrix.Identity(4)
    def __enter__(self): self.before = set(bpy.context.scene.collection.objects)
    def __exit__(self, *_):
        bpy.context.view_layer.update()
        made = [o for o in bpy.context.scene.collection.objects if o not in self.before]
        for o in made: o.matrix_world = self.stand @ o.matrix_world
        _ghosts.extend(made)


def like(id, m, round=.15, **k):
    """A rounded box in place of a piece's plain one. Call it inside that piece's part."""
    wide, high, long = _pieces[id]["size"]
    return box(0, 0, 0, wide, long, high, m, round, **k)


def swap(id, m, round=.15, **k):
    with part(id): like(id, m, round, **k)


def worktop(x0, x1, y0, y1, m, edge, cut=None, step=.6, thick=1.2):
    """A top with a round lip. `cut` is a hole in it, [x0, x1, y0, y1], that something else fills."""
    a, b, c, d = x0 + .6, x1 - .6, y0 + .6, y1 - .6
    if cut:
        e, f, g, h = cut
        for q in ((a, b, c, g), (a, e, g, h), (f, b, g, h), (a, b, h, d)):
            if q[1] - q[0] > .01 and q[3] - q[2] > .01: plate(*q, 0, m, step)
    else: plate(a, b, c, d, 0, m, step)
    lip = [(0, 0), (.23, -.05), (.42, -.18), (.55, -.37), (.6, -.6), (.55, -.83), (.42, -1.02), (.23, -1.15), (0, -1.2)]
    v = [(sx * out + (b if sx > 0 else a), sy * out + (d if sy > 0 else c), up * thick / 1.2) for sx, sy in ((-1, -1), (1, -1), (1, 1), (-1, 1)) for out, up in lip]
    n = len(lip)
    mesh(v, [(q * n + i, q * n + i + 1, (q + 1) % 4 * n + i + 1, (q + 1) % 4 * n + i) for q in range(4) for i in range(n - 1)], edge, True)


def _dirs(n):
    out = []
    for i in range(n):
        z = math.sqrt((i + .5) / n); a = i * 2.39996; r = math.sqrt(1 - z * z)
        out.append(Vector((r * math.cos(a), r * math.sin(a), z)))
    return out


def save(name, rays=40, deep=.62):
    bpy.context.view_layer.update()
    ready, all_of = [], ([], [])
    def solid(me, m, v, f):
        k = len(v); v.extend(m @ p.co for p in me.vertices)
        for p in me.polygons:
            if not me.materials or not me.materials[p.material_index] or not me.materials[p.material_index].name.startswith("glass"):
                f.append([i + k for i in p.vertices])
    for each in _parts:
        for o in each.shapes:
            me = evaluated(o); ready.append((each, o, me)); solid(me, o.matrix_world, *all_of)
    for o in _ghosts:
        if o.type in ("MESH", "CURVE"): solid(evaluated(o), o.matrix_world, *all_of)
    whole = BVHTree.FromPolygons(*all_of); ways = _dirs(rays); total = 0; out = []
    for each in _parts:
        points, faces, looks, normals = [], [], [], []
        home, tree = each.home.inverted(), whole
        if each.alone:
            own = ([], [])
            for e, o, me in ready:
                if e is each: solid(me, o.matrix_world, *own)
            tree = BVHTree.FromPolygons(*own)
        for e, o, me in ready:
            if e is not each: continue
            m = o.matrix_world; k = len(points); flip = m.determinant() < 0
            turn = m.to_3x3().inverted().transposed(); there = home.to_3x3() @ turn
            points += [home @ m @ p.co for p in me.vertices]
            shades = {}
            corner = me.corner_normals
            for p in me.polygons:
                kind, colour, rough = me.materials[p.material_index].name.split("|")[:3]
                rough = float(rough.split(".0")[0] if rough.endswith(".001") else rough)
                rgb = [int(colour[i:i + 2], 16) / 255 for i in (0, 2, 4)]
                order = list(p.loop_indices); order = order[::-1] if flip else order
                paint = []
                for l in order:
                    i = me.loops[l].vertex_index; n = (turn @ corner[l].vector).normalized(); lit = 1.0
                    if each.shade and kind not in ("glow", "glass"):
                        key = (i, round(n.x, 1), round(n.y, 1), round(n.z, 1))
                        if key not in shades:
                            at = m @ me.vertices[i].co + n * .03; q = n.to_track_quat("Z", "Y"); dark = 0.0
                            for w in ways:
                                hit = tree.ray_cast(at, q @ w, each.shade)
                                if hit[0] is not None: dark += 1 - (hit[3] / each.shade) ** .7
                            shades[key] = 1 - deep * dark / rays
                        lit = shades[key]
                    # Shade goes warm rather than grey.
                    paint.append((rgb[0] * lit ** .85, rgb[1] * lit, rgb[2] * lit ** 1.05, rough / 10 if kind == "glow" else rough))
                    normals.append((there @ corner[l].vector).normalized())
                faces.append([me.loops[l].vertex_index + k for l in order]); looks.append((kind, paint))
        if not faces: continue
        made = bpy.data.meshes.new(each.name); made.from_pydata(points, [], faces)
        kinds = sorted({k for k, _ in looks})
        for k in kinds: made.materials.append(bpy.data.materials.get("=" + k) or bpy.data.materials.new("=" + k))
        layer = made.color_attributes.new("Color", "FLOAT_COLOR", "CORNER")
        for p, (kind, paint) in zip(made.polygons, looks):
            p.material_index = kinds.index(kind); p.use_smooth = True
            for i, c in zip(p.loop_indices, paint): layer.data[i].color = c
        made.normals_split_custom_set(normals)
        made.color_attributes.active_color = layer; made.color_attributes.render_color_index = 0
        o = bpy.data.objects.new(each.name, made); bpy.context.scene.collection.objects.link(o); out.append(o)
        total += sum(len(x) - 2 for x in faces)
    bpy.ops.object.select_all(action="DESELECT")
    for o in out: o.select_set(True)
    path = f"{_courses}/models/office-{name}.glb"
    bpy.ops.export_scene.gltf(filepath=path, use_selection=True, export_vertex_color="ACTIVE", export_all_vertex_colors=False, export_active_vertex_color_when_no_material=True, export_texcoords=False, export_yup=True)
    print(f"{name}: {len(out)} parts, {total} triangles, {os.path.getsize(path) // 1024} KB")
