"""The shapes that the underwater holes are made of, and how they get into the game.
Each hole has a script of its own (ship.py and so on) that builds its models from these.

Places are the game's: x, y up, z. Every part has a colour and a kind, and the kind picks how
gadgets/sea_paint.gd paints it. A fourth number can go with the colour, `extra`: what it does
depends on the kind."""
import math, os, random
import bpy, bmesh
from mathutils import Matrix, Vector, noise

TAU = 2 * math.pi


def rgb(h):
    """The game's renderer mixes colours as they are on screen, so there is nothing to convert."""
    return tuple(int(h[i:i + 2], 16) / 255 for i in (0, 2, 4))


def curve(points, n=24):
    """A smooth line through a few points."""
    p = [Vector(q) for q in points]; p = [2 * p[0] - p[1]] + p + [2 * p[-1] - p[-2]]; found = []
    for k in range(n + 1):
        t = k / n * (len(points) - 1); i = min(int(t), len(points) - 2); t -= i; a, b, c, d = p[i:i + 4]
        found.append(.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t ** 3))
    return found


class Road:
    """The line that a ship_deck.gd piece follows, to build things along the outside of it."""
    def __init__(self, points): self.points = points
    def right(self, i):
        a, b = self.points[max(0, i - 1)], self.points[min(len(self.points) - 1, i + 1)]; return Vector((a[2] - b[2], 0, b[0] - a[0])).normalized()
    def spot(self, i, across, up): return Vector(self.points[i][:3]) + self.right(i) * across + Vector((0, up, 0))
    def wall(self, i, side, back=.40):
        """The top and the foot of the wall at a point, on its outside, and which way it goes up. None where there is no wall."""
        edge, high = self.points[i][3 if side < 0 else 4], self.points[i][5 if side < 0 else 6]
        if high < .4: return None
        bend = math.radians(84) * max(0, min(1, (high - .5) / 1.2)) + math.radians(24) * max(0, min(1, (high - 3) / 2))
        x, y = edge + math.sin(bend) * 1.8, (1 - math.cos(bend)) * 1.8; way = (math.cos(bend), math.sin(bend)) if bend > math.radians(80) else (0, 1)
        long = max(.1, high - (1 - math.cos(bend)) * 1.8); out = (way[1], -way[0])
        return tuple((x + way[0] * t + out[0] * back, y + way[1] * t + out[1] * back) for t in (long, 0)), way


class Model:
    """Collects parts, and saves them as one mesh with a surface for each kind."""
    def __init__(self, name):
        self.name, self.points, self.faces, self.looks, self.stack = name, [], [], [], [Matrix.Identity(4)]

    def at(self, place, turn=(0, 0, 0), size=1.0):
        """Everything added inside `with model.at(...)` is moved there. Turns are in degrees, y first."""
        made = Matrix.Translation(place)
        for axis, a in zip("YXZ", (turn[1], turn[0], turn[2])): made = made @ Matrix.Rotation(math.radians(a), 4, axis)
        return _At(self, made @ (Matrix.Diagonal((*size, 1)) if isinstance(size, tuple) else Matrix.Scale(size, 4)))

    def mesh(self, points, faces, colour, kind="plain", smooth=False, extra=0.0):
        """`colour` can also be a function of a point, and so can `extra`."""
        start, m = len(self.points), self.stack[-1]; flip = m.determinant() < 0
        self.points += [m @ Vector(p) for p in points]
        paint = lambda i: (*rgb(colour(points[i]) if callable(colour) else colour), extra(points[i]) if callable(extra) else extra)
        paints = [paint(i) for i in range(len(points))] if callable(colour) or callable(extra) else [paint(0)] * len(points)
        for k, f in enumerate(faces):
            f = list(reversed(f)) if flip else list(f)
            self.faces.append([start + i for i in f]); self.looks.append((kind, [paints[i] for i in f], smooth if isinstance(smooth, bool) else smooth[k]))

    def box(self, at, size, colour, kind="plain", round=.0, turn=(0, 0, 0), extra=0.0):
        b = bmesh.new(); bmesh.ops.create_cube(b, size=1)
        for v in b.verts: v.co = Vector([a * s for a, s in zip(v.co, size)])
        if round: bmesh.ops.bevel(b, geom=b.edges[:], offset=min(round, min(size) * .45), segments=2, affect="EDGES", profile=.5)
        with self.at(at, turn): self.mesh([tuple(v.co) for v in b.verts], [[v.index for v in f.verts] for f in b.faces], colour, kind, [f.calc_area() < .4 * round * max(size) for f in b.faces] if round else False, extra)
        b.free()

    def rod(self, a, b, r, colour, kind="plain", sides=8, top=None, caps=True):
        self.tube([a, b], lambda t: r + ((r if top is None else top) - r) * t, colour, kind, sides, caps)

    def tube(self, points, r, colour, kind="plain", sides=8, caps=True, extra=0.0):
        """A pipe along a line. `r` can be a function of how far along it is, from 0 to 1."""
        pts = [Vector(p) for p in points]; vs, side = [], None; n = len(pts)
        for i, p in enumerate(pts):
            way = (pts[min(n - 1, i + 1)] - pts[max(0, i - 1)]).normalized()
            if side is None: side = way.cross((0, 1, 0) if abs(way.y) < .9 else (1, 0, 0))
            side = (side - way * side.dot(way)).normalized(); up = side.cross(way); w = r(i / (n - 1)) if callable(r) else r
            vs += [tuple(p + (side * math.cos(TAU * k / sides) + up * math.sin(TAU * k / sides)) * w) for k in range(sides)]
        faces = [(i * sides + k, i * sides + (k + 1) % sides, (i + 1) * sides + (k + 1) % sides, (i + 1) * sides + k) for i in range(n - 1) for k in range(sides)]
        smooth = [sides > 4] * len(faces)
        if caps: faces += [tuple(range(sides))[::-1], tuple(range((n - 1) * sides, n * sides))]; smooth += [False, False]
        self.mesh(vs, faces, colour, kind, smooth, extra)

    def lathe(self, line, colour, kind="plain", n=24, at=(0, 0, 0), turn=(0, 0, 0), size=1.0, extra=0.0):
        """A line of (radius, height) spun round. Corners sharper than 40 degrees stay sharp."""
        with self.at(at, turn, size):
            runs, run = [], [line[0]]
            for a, b, c in zip(line, line[1:], line[2:] + [None]):
                run.append(b)
                if c is None or abs(math.remainder(math.atan2(c[1] - b[1], c[0] - b[0]) - math.atan2(b[1] - a[1], b[0] - a[0]), TAU)) > .7: runs.append(run); run = [b]
            for run in runs: self.mesh([(max(r, .0005) * math.cos(TAU * k / n), h, max(r, .0005) * math.sin(TAU * k / n)) for r, h in run for k in range(n)], [(j * n + k, (j + 1) * n + k, (j + 1) * n + (k + 1) % n, j * n + (k + 1) % n) for j in range(len(run) - 1) for k in range(n)], colour, kind, True, extra)

    def ball(self, at, size, colour, kind="plain", detail=(14, 8), extra=0.0, turn=(0, 0, 0)):
        n, m = detail
        with self.at(at, turn, tuple(size) if isinstance(size, (tuple, list)) else (size,) * 3):
            pts = [(0, 1, 0)] + [(math.sin(math.pi * j / m) * math.cos(TAU * i / n), math.cos(math.pi * j / m), math.sin(math.pi * j / m) * math.sin(TAU * i / n)) for j in range(1, m) for i in range(n)] + [(0, -1, 0)]; last = len(pts) - 1
            faces = [(0, 1 + (i + 1) % n, 1 + i) for i in range(n)] + [(last, last - n + i, last - n + (i + 1) % n) for i in range(n)] + [(1 + j * n + i, 1 + j * n + (i + 1) % n, 1 + (j + 1) * n + (i + 1) % n, 1 + (j + 1) * n + i) for j in range(m - 2) for i in range(n)]
            self.mesh(pts, faces, colour, kind, True, extra)

    def surface(self, fn, nu, nv, colour, kind="plain", smooth=True, extra=0.0):
        """A sheet from fn(u, v), with u and v from 0 to 1. save() gives it its other side."""
        self.mesh([tuple(fn(i / nu, j / nv)) for i in range(nu + 1) for j in range(nv + 1)], [(i * (nv + 1) + j, (i + 1) * (nv + 1) + j, (i + 1) * (nv + 1) + j + 1, i * (nv + 1) + j + 1) for i in range(nu) for j in range(nv)], colour, kind, smooth, extra)

    def ring(self, at, wide, r, colours, kind="plain", turn=(0, 0, 0), parts=24, sides=8):
        """A ring lying flat, in stripes of the colours."""
        with self.at(at, turn):
            for c in range(len(colours)):
                n = parts // len(colours); self.tube([(wide * math.cos(TAU * (c * n + k) / parts), 0, wide * math.sin(TAU * (c * n + k) / parts)) for k in range(n + 1)], r, colours[c], kind, sides, False)

    def blob(self, seed, detail, colour, kind="rock", rough=.38, size=(1, 1, 1), at=(0, 0, 0)):
        """A lumpy ball."""
        b = bmesh.new(); bmesh.ops.create_icosphere(b, subdivisions=detail, radius=1); o = Vector((seed * 7.1, 0, 0))
        for v in b.verts: c = v.co.copy(); v.co *= 1 + rough * noise.noise(c * 1.1 + o) + rough * .42 * noise.noise(c * 2.7 + o) + rough * .13 * noise.noise(c * 7 + o)
        with self.at(at, (0, 0, 0), tuple(size)): self.mesh([tuple(v.co) for v in b.verts], [[v.index for v in f.verts] for f in b.faces], colour, kind, True)
        b.free()

    def words(self, text, colour, size, kind="plain", at=(0, 0, 0), turn=(0, 0, 0), deep=.02):
        """Reads from the side that faces +z."""
        c = bpy.data.curves.new("words", "FONT"); c.body, c.size, c.extrude, c.align_x, c.align_y, c.resolution_u = text, size, deep, "CENTER", "CENTER", 3
        o = bpy.data.objects.new("words", c); bpy.context.scene.collection.objects.link(o); bpy.context.view_layer.update()
        m = o.evaluated_get(bpy.context.evaluated_depsgraph_get()).to_mesh()
        with self.at(at, turn): self.mesh([tuple(v.co) for v in m.vertices], [tuple(p.vertices) for p in m.polygons], colour, kind)
        bpy.data.objects.remove(o)

    def save(self, courses, prefix):
        me = bpy.data.meshes.new(self.name); me.from_pydata([(p[0], -p[2], p[1]) for p in self.points], [], self.faces)
        kinds = sorted({k for k, _, _ in self.looks})
        for k in kinds: me.materials.append(bpy.data.materials.get(k) or bpy.data.materials.new(k))
        paint = me.color_attributes.new("Color", "FLOAT_COLOR", "CORNER")
        for poly, (kind, colours, smooth) in zip(me.polygons, self.looks):
            poly.material_index, poly.use_smooth = kinds.index(kind), smooth
            for i, c in zip(poly.loop_indices, colours): paint.data[i].color = c
        _both_sides(me); me.color_attributes.active_color = me.color_attributes["Color"]; me.color_attributes.render_color_index = 0
        o = bpy.data.objects.new(self.name, me); bpy.context.scene.collection.objects.link(o)
        bpy.ops.object.select_all(action="DESELECT"); o.select_set(True)
        path = f"{courses}/models/{prefix}-{self.name}.glb"
        bpy.ops.export_scene.gltf(filepath=path, use_selection=True, export_vertex_color="ACTIVE", export_all_vertex_colors=False, export_active_vertex_color_when_no_material=True, export_texcoords=False, export_yup=True)
        print(f"{self.name}: {sum(len(f) - 2 for f in self.faces)} triangles, {os.path.getsize(path) // 1024} KB, {kinds}"); bpy.data.objects.remove(o)


class _At:
    def __init__(self, model, matrix): self.model, self.matrix = model, matrix
    def __enter__(self): self.model.stack.append(self.model.stack[-1] @ self.matrix)
    def __exit__(self, *_): self.model.stack.pop()


def _both_sides(me):
    """The game only draws the fronts. Closed parts face outwards, and open ones get a copy facing the other way."""
    bm = bmesh.new(); bm.from_mesh(me); bmesh.ops.recalc_face_normals(bm, faces=bm.faces); seen, open_ones = set(), []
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


def fresh(): bpy.ops.wm.read_factory_settings(use_empty=True)
