"""The furniture and the walls that every office hole shares."""
from office_kit import *

CREAM, NAVY = "fff1d0", "24384f"


def chair(x, y, turn, colour="e8744f", floor=-23):
    """The seat's front faces +y before it is turned."""
    def made():
        v, m = vinyl(colour, .6), vinyl(NAVY)
        box(0, 0, -8.6, 16, 15, 2.6, v, 1.2, step=4)
        place(box(0, 0, -9, 15.4, 3.2, 18, v, 1.5, step=4), 0, -9.2, 5.4 + 0, (8, 0, 0))
        tube([(0, -6, -8), (0, -10.6, -6), (0, -10.4, 0)], .9, m)
        for s in (-1, 1): tube([(s * 8, 2, -7), (s * 9.6, 2, -3.4), (s * 9.6, -2, -2.6), (s * 9.6, -7, -2.6)], .75, m)
        cyl(0, 0, -20, 1.1, 12, m)
        for i in range(5):
            a = i * 1.257; tube([(0, 0, -20), (8 * math.cos(a), 8 * math.sin(a), -21.4)], .9, m, [1.2, .7], smooth=False)
            ball(8 * math.cos(a), 8 * math.sin(a), -22, 1.0, m, n=12, rings=8)
    group(made, (x, y, floor + 23), (0, 0, turn))


def plant(x, y, turn, size=1.0, floor=-23):
    """It has given up."""
    def made():
        lathe(0, 0, 0, [(7, 0), (9.5, 15), (10.4, 15), (10.4, 18), (9, 18), (9, 15.5), (.1, 15.5)], vinyl("ff9d6b"), 32)
        q = random.Random(4); greens = [vinyl("4fb286"), vinyl("2f8f6b"), vinyl("77c88a")]
        for i in range(22):
            a, far = i * 2.4, q.uniform(18, 34)
            tube([(0, 0, 15)] + [(math.cos(a) * far * o, math.sin(a) * far * o, 15 + far * h) for o, h in ((.22, .97), (.55, .97), (.8, .5))], 1.9, greens[i % 3], [.3, .9, 1.2, .05])
    group(made, (x, y, floor), (0, 0, turn), size)


def lamp(x, y, z, up=60):
    lathe(x, y, z, [(8.4, .2), (9, 0), (8.6, 1.6), (5.5, 6.5), (1.6, 9), (.1, 9.4)], vinyl("ffb958"), 32)
    lathe(x, y, z + .15, [(8.4, 0), (5.2, 5.8), (.1, 8)], glow("fff0c8", .95), 32); ball(x, y, z + 2.6, 2.2, glow("fff6dc", 1.3), n=16, rings=10)


def poster(x, y, z, colour):
    """On the right-hand wall."""
    box(x, y, z, 1, 22, 28, vinyl(CREAM, .5), .5); box(x - .6, y, z + 2, .5, 18, 24, mat(colour, .6), .1)
    lathe(x - .9, y, z + 14, [(6, 0), (6, .3)], mat("fff6e0", .6), 40, (0, -90, 0))


def clock(x, y, z, hour, minute=0, r=9):
    """On the far wall. The day goes on from hole to hole."""
    lathe(x, y, z, [(r, 0), (r, 1.4), (r - .5, 1.9), (r - 1.3, 1.9), (r - 1.5, 1.2)], vinyl("e2412f"), 48, (90, 0, 0))
    lathe(x, y - 1.25, z, [(r - 1.3, 0), (r - 1.3, .05)], glow("f6ecd2", .95), 48, (90, 0, 0))
    ink = mat("24384f", .5)
    for i in range(12):
        a = i * math.pi / 6; place(box(0, 0, 0, .5, .2, 1.5 if i % 3 == 0 else .9, ink, 0), x + math.sin(a) * (r - 2.4), y - 1.45, z + math.cos(a) * (r - 2.4), (0, math.degrees(a), 0))
    for a, far, fat in ((R(hour % 12 * 30 + minute / 2), r * .42, .8), (R(minute * 6), r * .68, .55)):
        place(box(0, 0, 0, fat, .2, far, ink, .05), x + math.sin(a) * far / 2, y - 1.7, z + math.cos(a) * far / 2, (0, math.degrees(a), 0))
    cyl(x, y - 1.5, z, .7, .5, ink, .1, (90, 0, 0), 16)


def shell(x0=-70, x1=80, y0=-50, y1=170, floor=-23, high=75, side=-1, wall="5fa3a6", low="3a7885", carpet="d9806a"):
    """Walls with a darker, panelled lower half, and tall windows down the left (or the right, if `side` is 1)."""
    wall, low, cream = vinyl(wall, .85), vinyl(low, .8), vinyl(CREAM, .6)
    ym, xm, wide, long = (y0 + y1) / 2, (x0 + x1) / 2, x1 - x0, y1 - y0
    with part("room", "still", shade=16, alone=True):
        plate(x0, x1, y0, y1, floor, mat(carpet, 1, "cloth"), 5)
        up = high - floor
        for x, face in ((x0, 90), (x1, -90)): group(lambda: plate(-long / 2, long / 2, 0, up, 0, wall, 7), (x, ym, floor), (90, 0, face))
        group(lambda: plate(-wide / 2, wide / 2, 0, up, 0, wall, 7), (xm, y1, floor), (90, 0, 0))
        group(lambda: plate(-wide / 2, wide / 2, 0, up, 0, wall, 7), (xm, y0, floor), (90, 0, 180))
        for x, s in ((x0, 1), (x1, -1)): box(x + s * .4, ym, floor, .8, long, 30, low, .2, step=7); box(x + s * .8, ym, floor + 29.5, 1.6, long, 1.6, cream, .4)
        for y, s in ((y1, -1), (y0, 1)): box(xm, y + s * .4, floor, wide, .8, 30, low, .2, step=7); box(xm, y + s * .8, floor + 29.5, wide, 1.6, 1.6, cream, .4)
        group(lambda: plate(-wide / 2, wide / 2, -long / 2, long / 2, 0, mat("f4e6c8", .9), 12), (xm, ym, high), (180, 0, 0))
    X = lambda far: x1 - far if side > 0 else x0 + far
    with part("room", "windows", shade=0):
        for i in range(int(long / 42) + 1):
            y = y0 + 22 + i * 42
            if y > y1 - 14: break
            box(X(.3), y, 17, .6, 30, 46, glow("fff0b8", 1.05), 0); q = random.Random(i + 2)
            for k in range(7):
                box(X(.8), y - 13 + k * 4.3, 17, .3, q.uniform(3, 4.4), q.uniform(8, 30), glow(("8fd8dc", "ffc98a", "f7a58c", "a8dfe4")[(k + i) % 4], .92), 0)
            for a, b in ((-15.5, 1.6), (15.5, 1.6), (0, .9)): box(X(1.4), y + a, 16, 1.6, b, 48, cream, .3)
            for z in (16, 40, 63): box(X(1.4), y, z, 1.7, 32, 1.4, cream, .3)
            for k in range(6): box(X(3), y, 61.5 - k * 1.7, 1.6, 31, .25, mat("fff6e0", .6), 0, (0, -28 * side, 0))


def person(shirt="93c3fa", hair=None, head=(0, -7.6, 15.6), nod=0):
    """One of the Kevins, sat up but not awake, facing +y over a desk's edge at the origin."""
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../courses/models/kevin.glb"))
    swap_to = {"blue": shirt}
    if hair: swap_to["hair"] = hair
    made = set(bpy.data.objects) - before
    for o in made: o.parent = None
    for o in made:
        name = o.name.split(".")[0]
        if name.startswith("Arm"): bpy.data.objects.remove(o); continue
        if o.type != "MESH": continue
        for s in o.material_slots:
            b = s.material.node_tree.nodes["Principled BSDF"]; c = b.inputs["Base Color"].default_value
            hexed = "".join("%02x" % round(255 * (v * 12.92 if v < .0031 else 1.055 * v ** (1 / 2.4) - .055)) for v in c[:3])
            plain = s.material.name.split(".")[0]
            s.material = mat(swap_to.get(plain, hexed), round(max(.3, b.inputs["Roughness"].default_value * .8), 2))
        o.rotation_mode = "XYZ"
        if name in ("Head", "Mouth"):
            turn = Matrix.Rotation(R(-nod), 4, "X"); o.location = Vector(head) + turn @ Vector((0, 0, 0) if name == "Head" else (0, 2.65, -1.55)); o.rotation_euler = turn.to_euler()
    tube([(0, head[1] + .4, head[2] - 4.4), (0, head[1] + .2, head[2] - 1.6)], 1.9, vinyl("ffae76", .45), smooth=False)
