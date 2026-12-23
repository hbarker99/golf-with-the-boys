"""Makes the dragon graveyard's models. Run with Blender's Python: python graveyard.py OUT_FOLDER
Everything is written in the game's own axes: x right, y up, z towards you."""
import bpy, bmesh, math, sys, random
from mathutils import Vector, Matrix
from mathutils.bvhtree import BVHTree

OUT = sys.argv[1]
# Colours are linear, not sRGB.
GREEN, DEEP, CREAM = (.07, .42, .22), (.03, .24, .17), (.82, .62, .34)
RED, CLAW, YELLOW, DARK = (.62, .10, .07), (.85, .74, .52), (1.0, .62, .04), (.012, .008, .016)
BONE, OLD = (.80, .70, .56), (.50, .39, .32)


class Model:
    """Loose lumps of triangles, each face with a colour."""
    def __init__(self):
        self.bm = bmesh.new()
        self.layer = self.bm.faces.layers.float_vector.new('paint')

    def face(self, points, color):
        f = self.bm.faces.new([self.bm.verts.new(p) for p in points])
        f[self.layer] = color
        return f

    def take(self, bm, color):
        """Adds the faces of another bmesh. `color` is a colour, or gives one for (middle, normal)."""
        bm.normal_update()
        for f in bm.faces:
            c = color(f.calc_center_median(), f.normal) if callable(color) else color
            self.face([v.co.copy() for v in f.verts], c)
        bm.free()

    def tube(self, path, sides, color, squash=1.0, spin=0.0):
        """A tube through [x, y, z, radius], closed at both ends."""
        bm = bmesh.new()
        pts = [Vector(p[:3]) for p in path]
        rings = []
        side = None
        for i, p in enumerate(pts):
            way = (pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)]).normalized()
            if side is None:
                side = way.cross(Vector((0, 1, 0)))
                if side.length < .1: side = way.cross(Vector((0, 0, 1)))
            side = (side - way * side.dot(way)).normalized()
            up = side.cross(way)
            r = path[i][3]
            rings.append([bm.verts.new(p + (side * math.cos(a) * r * squash + up * math.sin(a) * r))
                          for a in (math.tau * (k + spin) / sides for k in range(sides))])
        for a, b in zip(rings, rings[1:]):
            for k in range(sides):
                bm.faces.new([a[k], a[(k + 1) % sides], b[(k + 1) % sides], b[k]])
        bm.faces.new(rings[0][::-1]); bm.faces.new(rings[-1])
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        self.take(bm, color)

    def ball(self, at, size, color, detail=2, turn=None):
        bm = bmesh.new()
        bmesh.ops.create_icosphere(bm, subdivisions=detail, radius=1)
        m = Matrix.Translation(at) @ (turn or Matrix()) @ Matrix.Diagonal((*size, 1))
        bmesh.ops.transform(bm, matrix=m, verts=bm.verts)
        self.take(bm, color)

    def spike(self, at, tip, r, color, sides=4):
        self.tube([(*at, r), (*tip, r * .04)], sides, color)

    def mirror(self, build):
        """Runs build(s) for both sides, s being 1 or -1."""
        build(1); build(-1)

    def cut(self, other):
        """Cuts another model out of this one, keeping colours."""
        a, b = self.to_object('a'), other.to_object('b')
        mod = a.modifiers.new('cut', 'BOOLEAN')
        mod.object = b; mod.operation = 'DIFFERENCE'; mod.solver = 'EXACT'
        done = bpy.data.meshes.new_from_object(a.evaluated_get(bpy.context.evaluated_depsgraph_get()))
        self.bm = bmesh.new(); self.bm.from_mesh(done)
        self.layer = self.bm.faces.layers.float_vector.get('paint')
        for o in (a, b): bpy.data.objects.remove(o)

    def to_object(self, name):
        if name in 'ab':
            bmesh.ops.remove_doubles(self.bm, verts=self.bm.verts, dist=.001)
            bmesh.ops.recalc_face_normals(self.bm, faces=self.bm.faces)
        mesh = bpy.data.meshes.new(name)
        self.bm.to_mesh(mesh)
        o = bpy.data.objects.new(name, mesh)
        bpy.context.scene.collection.objects.link(o)
        bpy.context.view_layer.update()
        return o

    def save(self, name, reach=5.0):
        """Shades the corners by how boxed in they are, then writes the file."""
        bm = self.bm
        bmesh.ops.triangulate(bm, faces=bm.faces)
        bm.normal_update(); bm.verts.ensure_lookup_table(); bm.faces.ensure_lookup_table()
        tree = BVHTree.FromBMesh(bm)
        rays = []
        for i in range(40):
            y = 1 - (i + .5) / 40; a = i * 2.39996; r = math.sqrt(1 - y * y)
            rays.append(Vector((math.cos(a) * r, y, math.sin(a) * r)))
        mesh = bpy.data.meshes.new(name)
        bm.to_mesh(mesh)
        paint = mesh.color_attributes.new('Color', 'FLOAT_COLOR', 'CORNER')
        seen = {}
        for f, poly in zip(bm.faces, mesh.polygons):
            turn = Vector((0, 1, 0)).rotation_difference(f.normal)
            base = f[self.layer]
            mid = f.calc_center_median()
            for loop, v in zip(poly.loop_indices, f.verts):
                key = (tuple(round(c, 2) for c in v.co), tuple(round(c, 1) for c in f.normal))
                if key not in seen:
                    at = v.co.lerp(mid, .15) + f.normal * .03
                    seen[key] = sum(tree.ray_cast(at, turn @ d, reach)[0] is None for d in rays) / len(rays)
                light = .35 + .65 * seen[key]
                paint.data[loop].color = (*(c * light for c in base), 1)
        # Blender has z up, and the export turns that back.
        mesh.transform(Matrix.Rotation(math.pi / 2, 4, 'X'))
        o = bpy.data.objects.new(name, mesh)
        bpy.context.scene.collection.objects.link(o)
        for each in bpy.data.objects: each.select_set(each == o)
        bpy.context.view_layer.objects.active = o
        bpy.ops.export_scene.gltf(filepath=f'{OUT}/graveyard-{name}.glb', export_format='GLB', use_selection=True,
                                  export_materials='NONE', export_vertex_color='ACTIVE', export_texcoords=False)
        print(name, len(mesh.polygons), 'triangles')
        bpy.data.objects.remove(o)


def curve(points, count):
    """More points along a smooth line through [x, y, z, radius]."""
    out = []
    p = [points[0]] + list(points) + [points[-1]]
    for i in range(1, len(p) - 2):
        for k in range(count):
            t = k / count
            out.append(tuple(.5 * (2 * p[i][j] + (p[i + 1][j] - p[i - 1][j]) * t
                + (2 * p[i - 1][j] - 5 * p[i][j] + 4 * p[i + 1][j] - p[i + 2][j]) * t * t
                + (3 * p[i][j] - p[i - 1][j] - 3 * p[i + 1][j] + p[i + 2][j]) * t ** 3) for j in range(4)))
    return out + [tuple(points[-1])]


def dragon():
    """Sits on its plinth. The middle of the plinth's top is 0, 0, 0."""
    m = Model()
    skin = lambda at, n: CREAM if n.z > .62 and abs(at.x) < 1.9 else (DEEP if n.y < -.3 else GREEN)
    # From the hips up through the chest and down the bent neck to the head.
    spine = curve([(0, 1.2, -4.6, 1.6), (0, 2.4, -3.2, 2.9), (0, 4.6, -2.3, 2.9), (0, 6.8, -2.6, 2.1),
                   (0, 9.0, -3.2, 1.45), (0, 10.6, -2.4, 1.2), (0, 10.5, -.7, 1.1), (0, 8.6, .5, 1.1),
                   (0, 6.2, .9, 1.15), (0, 4.3, .9, 1.2)], 3)
    m.tube(spine, 9, skin, spin=.25)
    # Spines all the way down its back.
    for i in range(2, len(spine) - 3, 2):
        a, b = Vector(spine[i - 1][:3]), Vector(spine[i + 1][:3])
        back = (b - a).normalized().cross(Vector((1, 0, 0)))
        if i < 9 and back.z > 0: back = -back
        at = Vector(spine[i][:3]) + back * spine[i][3] * .8
        m.spike(at, at + back * (1.5 if i < 14 else 1.0) - (b - a).normalized() * .5, .42, RED)
    tail = curve([(0, 1.2, -4.4, 1.5), (2.6, .9, -5.4, 1.2), (5.2, .75, -4.2, .95), (6.3, .6, -1.4, .75),
                  (6.7, .1, 1.4, .6), (6.9, -1.6, 3.2, .48), (6.8, -3.6, 3.4, .36), (6.4, -5.2, 4.0, .24)], 3)
    m.tube(tail, 7, GREEN)
    for i in range(3, len(tail) - 3, 2):
        p = Vector(tail[i][:3]); m.spike(p + Vector((0, tail[i][3] * .7, 0)), p + Vector((.1, tail[i][3] + .8, 0)), .28, RED)
    tip = Vector(tail[-1][:3])
    for a, b in (((-1.1, -.6, .1), (0, -2.0, .4)), ((1.1, -.6, .1), (0, -2.0, .4))):
        m.face([tip + Vector((0, .3, 0)), tip + Vector(a), tip + Vector(b)], RED)

    def side(s):
        # Haunches, feet and arms.
        m.ball((s * 2.9, 2.1, -2.6), (1.7, 2.2, 2.5), GREEN)
        m.tube([(s * 3.3, 1.2, -2.0, 1.1), (s * 4.0, .7, .4, .85), (s * 4.0, .5, 1.8, .7)], 7, GREEN)
        m.tube(curve([(s * 2.0, 6.0, -1.4, 1.1), (s * 3.3, 4.2, -.2, .8), (s * 2.6, 2.2, 1.3, .6), (s * 2.5, .6, 2.6, .65)], 2), 7, GREEN)
        for x, z in ((4.0, 1.9), (2.5, 2.8)):
            for k in (-.45, 0, .45):
                m.spike((s * x + k, .45, z + .2), (s * x + k * 1.6, .08, z + 1.3), .24, CLAW)
        # Wings: an arm, three long fingers and the skin between them.
        root, elbow = Vector((s * 1.6, 6.4, -3.6)), Vector((s * 5.6, 11.6, -4.6))
        tips = [Vector((s * 15.4, 14.6, -5.2)), Vector((s * 15.2, 9.2, -4.6)), Vector((s * 11.2, 5.2, -4.2)), Vector((s * 5.2, 4.2, -3.9))]
        m.tube([(*root, .85), (*elbow, .5)], 6, DEEP)
        for t in tips[:3]:
            mid = elbow.lerp(t, .5) + Vector((0, .5, -.5))
            m.tube([(*elbow, .42), (*mid, .3), (*t, .08)], 5, DEEP)
        m.spike(elbow, elbow + Vector((s * -.3, 1.8, .2)), .4, CLAW)
        hang = [tips[0], tips[1], tips[2], tips[3]]
        for a, b in zip(hang, hang[1:]):
            scoop = (a + b) / 2; scoop = scoop.lerp(elbow, .28)
            ma, mb = elbow.lerp(a, .5) + Vector((0, .5, -.5)), elbow.lerp(b, .5) + Vector((0, .5, -.5)) * (b != tips[3])
            dark = tuple(c * .78 for c in RED)
            m.face([elbow, ma, mb], RED); m.face([ma, a, scoop], RED)
            m.face([ma, scoop, mb], dark); m.face([mb, scoop, b], RED)
        m.face([elbow, tips[3], root], RED)
    m.mirror(side)
    m.save('dragon')


def dragon_head():
    """Looks towards -z, with the mouth at 0, 0, 0."""
    m = Model()
    def loft(rows, color):
        # Each row: z, half width, top, bottom.
        bm = bmesh.new(); rings = []
        for z, w, t, b in rows:
            rings.append([bm.verts.new(p) for p in ((-w * .55, t, z), (w * .55, t, z), (w, (t * 2 + b) / 3, z), (w * .85, b, z), (-w * .85, b, z), (-w, (t * 2 + b) / 3, z))])
        for a, b in zip(rings, rings[1:]):
            for k in range(6): bm.faces.new([a[k], a[(k + 1) % 6], b[(k + 1) % 6], b[k]])
        bm.faces.new(rings[0]); bm.faces.new(rings[-1][::-1])
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        m.take(bm, color)
    loft([(-1.5, .75, .85, .25), (-.9, 1.05, 1.25, .1), (.4, 1.1, 1.3, .1), (1.7, 1.35, 1.7, 0), (2.4, 1.9, 2.5, -.2), (4.0, 2.0, 2.5, -.6), (5.4, 1.3, 1.8, -.5)], lambda at, n: DEEP if n.y < -.4 else GREEN)
    loft([(-1.0, .65, -.95, -1.35), (.4, .95, -.75, -1.35), (2.6, 1.4, -.35, -1.4), (4.4, 1.3, -.2, -1.2)], lambda at, n: RED if n.y > .5 else CREAM)
    def side(s):
        m.ball((s * 1.75, 1.75, 2.5), (.45, .62, .62), YELLOW, 1)
        m.ball((s * 2.12, 1.75, 2.25), (.14, .5, .16), DARK, 1)
        m.tube([(s * 1.0, 2.55, 1.5, .25), (s * 2.0, 2.65, 2.5, .42), (s * 2.0, 2.3, 3.6, .3)], 5, DEEP)
        m.tube(curve([(s * 1.2, 2.2, 4.2, .55), (s * 1.8, 3.5, 5.4, .42), (s * 2.0, 4.0, 7.2, .25), (s * 1.6, 5.2, 8.4, .05)], 2), 6, CLAW)
        m.ball((s * .5, 1.05, -1.3), (.24, .22, .3), DARK, 1)
        for k in range(3):
            m.face([Vector((s * 1.8, 1.4 - k * .7, 3.6)), Vector((s * 3.4, 2.4 - k * 1.2, 5.6 - k * .3)), Vector((s * 1.6, .8 - k * .7, 4.4))], RED)
        for k in range(6):
            z = -1.2 + k * .62
            m.spike((s * (.68 + .06 * k), .2, z), (s * (.7 + .06 * k), -.5 if k % 2 else -.78, z - .06), .17, CLAW)
            if k < 5: m.spike((s * (.55 + .1 * k), -.8 + .08 * k, z + .35), (s * (.6 + .1 * k), -.2, z + .3), .15, CLAW)
    m.mirror(side)
    for k in range(4):
        m.spike((0, 1.4 + .4 * k, 1.0 + k * 1.1), (0, 2.5 + .45 * k, 1.8 + k * 1.2), .3, RED)
    m.save('dragon-head', 3.0)


def skull():
    """The giant's skull, looking towards +z. The back of it, where the neck joins, is 0, 0, 0."""
    m = Model()
    bm = bmesh.new(); rings = []
    for z, w, t, b in [(0, 4, 3.4, -3), (3, 7, 6.2, -4.6), (8, 8.6, 7.0, -4.8), (12, 7.8, 6.2, -4.2), (16, 5.6, 3.6, -3.8), (22, 4.8, 2.0, -3.6), (26, 4.0, .8, -3.4), (27.5, 2.6, -.8, -3.0)]:
        ring = []
        for k in range(12):
            a = math.tau * k / 12
            y = math.sin(a); x = math.cos(a)
            ring.append(bm.verts.new((x * w * (1 if y > -.2 else .8), (t + b) / 2 + y * (t - b) / 2, z)))
        rings.append(ring)
    for a, b in zip(rings, rings[1:]):
        for k in range(12): bm.faces.new([a[k], a[(k + 1) % 12], b[(k + 1) % 12], b[k]])
    bm.faces.new(rings[0]); bm.faces.new(rings[-1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    m.take(bm, BONE)
    holes = Model()
    for s in (1, -1):
        holes.ball((s * 7.0, 2.0, 12.2), (3.4, 2.7, 3.2), DARK)
        holes.ball((s * 2.2, .9, 25.6), (1.0, 1.5, 1.7), DARK)
        holes.ball((s * 8.2, -1.2, 4.6), (1.8, 2.6, 2.6), DARK)
    m.cut(holes)
    jaw = [(1.0, 5.6, 7.0), (6, 6.2, 10.0), (14, 4.6, 11.2), (21, 3.6, 10.6), (25, 1.6, 9.8)]
    def side(s):
        m.tube([(s * w, -d, z, 1.35 - .02 * z) for z, w, d in jaw], 6, BONE)
        m.tube([(s * 6.2, -2.4, 3.4, 1.3), (s * 5.8, -7.2, 1.6, 1.5)], 6, OLD)
        m.tube([(s * 3.4, 5.4, 9.6, .9), (s * 7.4, 5.2, 11.6, 1.3), (s * 8.0, 2.6, 15.0, .7)], 6, BONE)
        horn = curve([(s * 5.4, 5.0, 4.6, 2.1), (s * 10.6, 8.6, 1.4, 1.9), (s * 15.0, 14.6, .6, 1.4), (s * 14.6, 21.0, 4.4, .8), (s * 11.4, 24.6, 9.0, .1)], 3)
        m.tube(horn, 8, lambda at, n: BONE if int(at.y * 1.1) % 2 else OLD)
        for k in range(8):
            z = 12.4 + k * 1.9; w = 5.6 - .28 * k
            m.spike((s * w * .86, -2.8, z), (s * w * .84, -5.4 - (1.6 if k in (3, 6) else .3 * (k % 2)), z + .3), .75, CLAW, 5)
            if k < 7: m.spike((s * (4.9 - .4 * k), -10.4, z), (s * (4.9 - .4 * k), -8.0 + .4 * (k % 2), z), .62, CLAW, 5)
    m.mirror(side)
    m.ball((0, -9.9, 25.2), (2.2, 1.2, 1.5), BONE)
    m.save('skull', 9.0)


def vertebra():
    """One joint of the giant's back, 12 long with its gap."""
    m = Model()
    m.tube([(0, 0, -4.6, 1.9), (0, 0, -3.6, 2.3), (0, 0, 0, 1.6), (0, 0, 3.6, 2.3), (0, 0, 4.6, 1.9)], 8, BONE)
    m.tube([(0, 1.2, -1.4, 1.2), (0, 4.2, 0, .9), (0, 7.4, 2.4, .25)], 5, BONE, .55)
    for s in (1, -1):
        m.tube([(s * 1.0, .4, 0, 1.1), (s * 4.0, .8, .6, .8), (s * 6.0, -.4, 1.0, .5)], 5, OLD)
    m.save('vertebra', 4.0)


def bones():
    """A small skull and some bones, half sunk in the ground."""
    m = Model()
    m.ball((0, .55, 0), (.75, .68, .85), BONE); m.ball((0, .3, .7), (.48, .36, .5), BONE, 1)
    for s in (1, -1):
        m.ball((s * .34, .55, .68), (.2, .22, .22), DARK, 1)
        m.tube([(s * .5, .9, -.1, .2), (s * 1.1, 1.3, 0, .13), (s * 1.2, 1.8, .3, .02)], 5, OLD)
    for x, z, a in ((1.7, .2, .5), (-1.5, .6, 2.2)):
        d = Vector((math.cos(a), 0, math.sin(a)))
        p, q = Vector((x, .14, z)) - d * .8, Vector((x, .2, z)) + d * .8
        m.tube([(*p, .12), (*q, .12)], 5, BONE)
        for e in (p, q): m.ball(e, (.22, .18, .22), BONE, 1)
    m.save('bones', 1.0)


for each in list(bpy.data.objects): bpy.data.objects.remove(each)
for build in (dragon, dragon_head, skull, vertebra, bones): build()
