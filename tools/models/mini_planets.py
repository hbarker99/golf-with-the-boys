"""Models for the mini planets world, made of clay: courses/models/clay-*.glb.
Run: ~/bl/bin/python tools/models/mini_planets.py  (needs `pip install bpy`)
Add names, such as cargo, to make only those.
In here z is up and y is forwards, which becomes -z in the game."""
import math
import os
import sys
import bpy
from mathutils import Matrix, Quaternion, Vector as V, noise

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '../../courses/models')
WHITE, DARK, ORANGE, RED = 'f1ead9', '3d4256', 'f08a3c', 'd8503f'
STEEL, TEAL, YELLOW, BROWN = 'c9c4d6', '2f9f9a', 'f0b040', '8a5a3c'
parts = []


def linear(code):
    made = [int(code[i:i + 2], 16) / 255 for i in (0, 2, 4)]
    return [c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4 for c in made] + [1.0]


def add(kind, color, at, turn=(0, 0, 0), scale=1.0, soft=0.0, **more):
    getattr(bpy.ops.mesh, f'primitive_{kind}_add')(**more)
    shape = bpy.context.object
    if isinstance(turn, Quaternion):
        shape.rotation_mode = 'QUATERNION'
        shape.rotation_quaternion = turn
    else:
        shape.rotation_euler = turn
    shape.location = at
    shape.scale = (scale,) * 3 if isinstance(scale, (int, float)) else scale
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    if soft:
        edge = shape.modifiers.new('soft', 'BEVEL')
        edge.width, edge.segments, edge.limit_method = soft, 3, 'ANGLE'
    shape['paint'] = color
    parts.append(shape)
    return shape


def box(color, at, size, turn=(0, 0, 0), soft=0.07):
    return add('cube', color, at, turn, size, min(soft, min(size) * 0.45), size=1)


def rod(color, a, b, r, r2=None, sides=14):
    a, b = V(a), V(b)
    way = b - a
    return add('cone', color, (a + b) / 2, way.to_track_quat('Z', 'Y'), 1, r * 0.35, vertices=sides,
               radius1=r, radius2=r if r2 is None else r2, depth=way.length)


def ball(color, at, r, scale=(1, 1, 1), detail=18):
    return add('uv_sphere', color, at, scale=[r * s for s in scale], segments=detail, ring_count=detail // 2 + 1)


def ring(color, at, r, thick, turn=(0, 0, 0)):
    return add('torus', color, at, turn, major_radius=r, minor_radius=thick, major_segments=24, minor_segments=8)


def save(name, lumpy=0.03, base=(0, 0, 0)):
    """Joins it all up, with every corner nudged a little, as if by hand."""
    bpy.ops.object.select_all(action='DESELECT')
    for shape in parts:
        shape.select_set(True)
    bpy.context.view_layer.objects.active = parts[0]
    bpy.ops.object.convert(target='MESH')
    for shape in parts:
        paint = shape.data.color_attributes.new('Color', 'FLOAT_COLOR', 'CORNER')
        paint.data.foreach_set('color', linear(shape['paint']) * len(paint.data))
        shape.data.polygons.foreach_set('use_smooth', [True] * len(shape.data.polygons))
    bpy.ops.object.join()
    made = bpy.context.object
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    for corner in made.data.vertices:
        corner.co += noise.noise_vector(corner.co * 1.7 + V((3, 1, 7))) * lumpy - V(base)
    made.data.validate()
    bpy.ops.object.shade_auto_smooth(angle=math.radians(50))
    bpy.ops.export_scene.gltf(filepath=f'{OUT}/clay-{name}.glb', export_format='GLB', use_selection=True,
                              export_materials='NONE', export_vertex_color='ACTIVE', export_texcoords=False,
                              export_apply=True)
    print(name, len(made.data.vertices))
    bpy.data.objects.remove(made)
    parts.clear()


def buggy():
    box(ORANGE, (0, 0, 0.75), (1.5, 2.6, 0.38))
    box(WHITE, (0, 1.1, 1.08), (1.4, 0.6, 0.5))
    box(DARK, (0, -0.2, 1.12), (1.3, 0.6, 0.24))
    box(DARK, (0, -0.52, 1.5), (1.3, 0.18, 0.75))
    for x in (-0.85, 0.85):
        for y in (-0.95, 0.95):
            rod(DARK, (x - 0.18, y, 0.5), (x + 0.18, y, 0.5), 0.5, sides=22)
            rod(STEEL, (x * 1.1 - 0.17, y, 0.5), (x * 1.1 + 0.17, y, 0.5), 0.25)
        for y in (-0.6, 0.75):
            rod(STEEL, (x * 0.8, y, 0.95), (x * 0.8, y, 2.65), 0.06, sides=8)
    box(WHITE, (0, 0.08, 2.7), (1.75, 1.95, 0.16))
    for x, color in ((-0.3, RED), (0.27, TEAL)):
        rod(color, (x, -1.05, 0.9), (x, -1.25, 2.0), 0.25)
        for i in range(3):
            rod(STEEL, (x + i * 0.11 - 0.11, -1.2, 1.9), (x + i * 0.2 - 0.2, -1.33, 2.5), 0.035, sides=6)
            ball(DARK, (x + i * 0.2 - 0.2, -1.33, 2.52), 0.07, detail=8)
    ring(DARK, (-0.32, 0.55, 1.6), 0.22, 0.04, (-1.0, 0, 0))
    save('buggy')


def astronaut():
    """The body, and the arms with the club, which swing round the shoulders."""
    for k in (-1, 1):
        rod(WHITE, (k * 0.24, 0, 0.12), (k * 0.2, 0, 0.85), 0.2, 0.23)
        box(DARK, (k * 0.24, 0.08, 0.1), (0.3, 0.52, 0.22))
    ball(WHITE, (0, 0, 1.15), 0.47, (1, 0.85, 1.15))
    box(STEEL, (0, -0.45, 1.25), (0.66, 0.32, 0.8), soft=0.1)
    box(RED, (0, -0.62, 1.25), (0.3, 0.08, 0.3))
    ball(WHITE, (0, 0, 1.98), 0.5, detail=24)
    ball(YELLOW, (0, 0.17, 1.98), 0.42, (1, 0.9, 0.85), 24)
    ring(RED, (0, 0, 1.56), 0.36, 0.08)
    save('astronaut', 0.02)
    hands = V((0, 0.62, 0.95))
    for k in (-1, 1):
        rod(WHITE, (k * 0.45, 0, 1.42), (k * 0.1, 0.6, 0.98), 0.16, 0.14)
        ball(DARK, (k * 0.08, 0.62, 0.95), 0.16, detail=12)
    rod(STEEL, hands + V((0, -0.1, 0.15)), (0, 1.12, 0.1), 0.05, sides=8)
    box(DARK, (0, 1.16, 0.09), (0.4, 0.14, 0.16))
    save('astronaut-arms', 0.0, (0, 0, 1.42))


def pine():
    rod(BROWN, (0, 0, -0.2), (0, 0, 0.9), 0.17, 0.12)
    for i in range(3):
        rod(('2f7d3a', '3a9142', '49a34a')[i], (0, 0, 0.7 + 0.6 * i), (0, 0, 1.85 + 0.6 * i), 0.88 - 0.2 * i, 0.03, 18)
    save('pine', 0.06)


def bush():
    rod(BROWN, (0, 0, -0.2), (0, 0, 1.1), 0.17, 0.12)
    ball('3f9a45', (0, 0, 1.7), 0.82)
    ball('4aa84c', (0.48, 0.1, 1.98), 0.52)
    ball('378a40', (-0.42, -0.15, 2.05), 0.52)
    save('bush', 0.07)


def clubhouse():
    box(WHITE, (0, 0, 0.7), (2.6, 1.7, 1.8), soft=0.1)
    add('cone', RED, (0, 0, 2.05), (0, 0, math.pi / 4), 1, 0.08, vertices=4, radius1=2.0, radius2=0.12, depth=1.15)
    rod(RED, (0.8, 0.2, 1.9), (0.8, 0.2, 2.95), 0.18)
    box('6a4632', (0, 0.87, 0.55), (0.52, 0.1, 1.1))
    ball(YELLOW, (0.17, 0.95, 0.55), 0.06, detail=8)
    for x in (-0.85, 0.85):
        box('ffe08a', (x, 0.86, 0.95), (0.52, 0.09, 0.52))
        box(WHITE, (x, 0.92, 0.95), (0.07, 0.07, 0.52), soft=0.02)
        box(WHITE, (x, 0.92, 0.95), (0.52, 0.07, 0.07), soft=0.02)
    save('clubhouse', 0.05)


def lander():
    rod(YELLOW, (0, 0, 0.95), (0, 0, 2.05), 1.5, sides=8)
    rod(WHITE, (0, 0, 2.05), (0, 0, 3.35), 1.05, sides=8)
    ball(WHITE, (0, 0, 3.35), 0.95, (1, 1, 0.6))
    rod(DARK, (0, 0.95, 2.8), (0, 1.15, 2.8), 0.36)
    rod(DARK, (0, 0, 0.4), (0, 0, 1.0), 0.7, 0.35)
    for i in range(4):
        a = i * math.pi / 2 + math.pi / 4
        foot = V((math.cos(a) * 2.3, math.sin(a) * 2.3, 0.1))
        rod(STEEL, (math.cos(a) * 1.3, math.sin(a) * 1.3, 1.5), foot, 0.09, sides=8)
        rod(STEEL, foot - V((0, 0, 0.08)), foot + V((0, 0, 0.08)), 0.42)
    rod(STEEL, (0.5, 0, 3.7), (0.5, 0, 4.9), 0.04, sides=6)
    ball(RED, (0.5, 0, 4.9), 0.14, detail=10)
    save('lander')


def ice():
    for i, (x, y, r, h, lean) in enumerate(((0, 0, 0.42, 3.0, 0.1), (0.5, 0.2, 0.32, 2.1, 0.45),
                                            (-0.45, 0.25, 0.3, 1.9, -0.4), (0.05, -0.5, 0.28, 1.6, 0.1))):
        rod(('b9f4ee', '9fe8e2', 'd6fbf3', 'a9eee8')[i], (x, y, -0.3), (x + lean * h * 0.6, y * 1.6, h), r, 0.03, 6)
    save('ice', 0.05)


def star():
    corners, faces = [], []
    for side in (-0.28, 0.28):
        for i in range(10):
            r, a = (1.0 if i % 2 == 0 else 0.5), i * math.pi / 5 + math.pi / 2
            corners.append((r * math.cos(a), side * (0.6 if i % 2 == 0 else 1), r * math.sin(a)))
    faces = [tuple(range(10)), tuple(range(19, 9, -1))] + [(i, i + 10, (i + 1) % 10 + 10, (i + 1) % 10) for i in range(10)]
    mesh = bpy.data.meshes.new('star')
    mesh.from_pydata(corners, [], faces)
    shape = bpy.data.objects.new('star', mesh)
    bpy.context.scene.collection.objects.link(shape)
    bpy.context.view_layer.objects.active = shape
    edge = shape.modifiers.new('soft', 'BEVEL')
    edge.width, edge.segments, edge.limit_method = 0.09, 2, 'ANGLE'
    shape['paint'] = 'ffd35a'
    parts.append(shape)
    save('star', 0.04)


# --- The Wheel ------------------------------------------------------------------
# These take the place of plain blocks, so each fills the block the ball really hits.

def cargo():
    """6.2 wide, 1.8 high and 0.8 deep: three containers strapped side by side."""
    for x, color, edge in ((-2.07, TEAL, '237a77'), (0, ORANGE, 'c96a28'), (2.07, 'd9b04a', 'ab8430')):
        box(color, (x, 0, 0), (1.94, 0.64, 1.66), soft=0.04)
        for i in range(7):
            box(color, (x - 0.72 + 0.24 * i, 0, 0), (0.11, 0.76, 1.4), soft=0.04)
        for z in (-0.82, 0.82):
            box(edge, (x, 0, z), (2.0, 0.8, 0.16), soft=0.04)
        for k in (-0.95, 0.95):
            box(edge, (x + k, 0, 0), (0.14, 0.8, 1.8), soft=0.04)
        for k in (-1, 1):
            box(WHITE, (x - 0.35, k * 0.385, 0.35), (0.62, 0.03, 0.36), soft=0.01)
            for n in range(3):
                box(DARK, (x - 0.5 + 0.14 * n, k * 0.4, 0.35), (0.06, 0.02, 0.22), soft=0.0)
    save('cargo', 0.02)


def bulkhead():
    """9 wide, 4.5 high and 1 deep: a wall with a big round door that nobody is opening."""
    box('8d86b8', (0, 0, 0), (8.94, 0.72, 4.44), soft=0.08)
    for x in (-4.3, -2.45, 2.45, 4.3):
        box('6a5fa5', (x, 0, 0), (0.36, 0.97, 4.47), soft=0.08)
    box('6a5fa5', (0, 0, 2.08), (9, 1.0, 0.34), soft=0.08)
    for k in (-1, 1):
        turn = (math.pi / 2, 0, 0)
        ring(STEEL, (0, k * 0.36, 0.15), 1.72, 0.15, turn)
        rod('b9b4cc', (0, k * 0.2, 0.15), (0, k * 0.44, 0.15), 1.62, sides=32)
        for i in range(10):
            a = i * math.pi / 5
            ball(DARK, (1.38 * math.cos(a), k * 0.44, 0.15 + 1.38 * math.sin(a)), 0.1, detail=8)
        ring(RED, (0, k * 0.46, 0.15), 0.62, 0.075, turn)
        for i in range(3):
            a = i * math.pi / 3
            way = V((0.6 * math.cos(a), 0, 0.6 * math.sin(a)))
            rod(RED, V((0, k * 0.46, 0.15)) - way, V((0, k * 0.46, 0.15)) + way, 0.05, sides=8)
        for x in (-3.38, 3.38):
            rod(DARK, (x, k * 0.3, 0.75), (x, k * 0.4, 0.75), 0.62, sides=26)
            rod('ffdc84', (x, k * 0.34, 0.75), (x, k * 0.42, 0.75), 0.48, sides=26)
            rod(STEEL, (x - 0.5, k * 0.42, -0.35), (x + 0.5, k * 0.42, -0.35), 0.07, sides=8)
            rod(STEEL, (x - 0.5, k * 0.42, -0.62), (x + 0.5, k * 0.42, -0.62), 0.07, sides=8)
        for i in range(14):
            box(('f0b040', DARK)[i % 2], (-4.18 + 0.643 * i, k * 0.42, -1.86), (0.643, 0.14, 0.5), soft=0.02)
    save('bulkhead', 0.03)


def planter():
    """Radius 0.8 and 1.4 high: a tub of station tomatoes."""
    rod('b8643c', (0, 0, -0.7), (0, 0, -0.08), 0.7, 0.8, 26)
    ring('c9744a', (0, 0, -0.1), 0.73, 0.075)
    rod(DARK, (0, 0, -0.45), (0, 0, -0.33), 0.765, 0.775, 26)
    for i in range(11):
        a, r = i * 2.4, 0.2 + 0.1 * (i % 4)
        ball(('3f9a45', '55ad4c', '2f7d3a')[i % 3], (r * math.cos(a), r * math.sin(a), 0.12 + 0.13 * (i % 5)), 0.33, detail=12)
    for i in range(9):
        a = i * 2.05
        ball((RED, RED, YELLOW)[i % 3], (0.66 * math.cos(a), 0.66 * math.sin(a), 0.08 + 0.12 * (i % 5)), 0.12, detail=10)
    save('planter', 0.03)


def slide():
    """4.4 wide, 2.2 high and 0.8 deep: a door that never stays shut."""
    box(RED, (0, 0, 0), (4.34, 0.6, 2.14), soft=0.08)
    for x in (-2.08, 2.08):
        box('a83a30', (x, 0, 0), (0.24, 0.77, 2.17), soft=0.06)
    box('a83a30', (0, 0, 0.98), (4.4, 0.8, 0.24), soft=0.06)
    for k in (-1, 1):
        for x in (-1.1, 1.1):
            rod(DARK, (x, k * 0.25, 0.3), (x, k * 0.36, 0.3), 0.44, sides=22)
            rod('9fdcec', (x, k * 0.3, 0.3), (x, k * 0.385, 0.3), 0.33, sides=22)
        rod(STEEL, (-0.0, k * 0.36, -0.15), (0.0, k * 0.36, 0.7), 0.07, sides=8)
        for i in range(8):
            box((YELLOW, DARK)[i % 2], (-1.73 + 0.494 * i, k * 0.33, -0.85), (0.494, 0.13, 0.42), soft=0.02)
    save('slide', 0.02)


def ramp():
    """Trim for a ramp 2 wide, 2.4 high and 5 long, from the middle of its foot."""
    slope = math.atan2(2.4, 5)
    for x in (-0.93, 0.93):
        for i in range(8):
            t = 0.22 + 0.1 * i
            box((YELLOW, DARK)[i % 2], (x, 5 * t, 2.4 * t + 0.012), (0.14, 0.555, 0.03), (slope, 0, 0), 0.0)
        side = math.copysign(1.0, x)
        for a, b in (((1.6, 0.12), (4.85, 0.12)), ((4.85, 0.12), (4.85, 2.15)), ((3.2, 0.12), (4.85, 1.35)), ((3.2, 1.35), (3.2, 0.12))):
            rod('b0581f', (side, a[0], a[1]), (side, b[0], b[1]), 0.07, sides=8)
    for i in range(3):
        t = 0.36 + 0.2 * i
        for k in (-1, 1):
            box(WHITE, (k * 0.26, 5 * t, 2.4 * t + 0.012), (0.66, 0.17, 0.03), Quaternion((1, 0, 0), slope) @ Quaternion((0, 0, 1), -k * 0.7), 0.0)
    save('ramp', 0.0)


def hatch():
    """The frame round an airlock, for an opening 3 wide and 3.8 long."""
    for k in (-1, 1):
        for i in range(9):
            box((YELLOW, DARK)[i % 2], (k * 1.62, -1.86 + 0.465 * i, 0.03), (0.24, 0.465, 0.07), soft=0.01)
        for i in range(7):
            box((DARK, YELLOW)[i % 2], (-1.29 + 0.43 * i, k * 2.02, 0.03), (0.43, 0.24, 0.07), soft=0.01)
        for y in (-2.02, 2.02):
            rod(STEEL, (k * 1.62, y, 0), (k * 1.62, y, 0.1), 0.2)
    save('hatch', 0.0)


def hatch_door():
    """Half of the airlock's door, 1.5 wide and 3.8 long."""
    box('8e9bb0', (0, 0, 0), (1.5, 3.8, 0.03), soft=0.0)
    for i in range(4):
        box('74819a', (0, -1.42 + 0.95 * i, 0.012), (1.3, 0.62, 0.03), soft=0.0)
    for y in range(8):
        box((YELLOW, DARK)[y % 2], (-0.68, -1.66 + 0.475 * y, 0.018), (0.14, 0.475, 0.03), soft=0.0)
    save('hatch-door', 0.0)


def hub():
    """The middle of the wheel, along x: 15 long and 3.4 across the radius."""
    rod('d5d2dc', (-7.5, 0, 0), (7.5, 0, 0), 3.2, sides=36)
    for x in (-7.2, -4.6, -1.6, 1.6, 4.6, 7.2):
        rod(ORANGE if abs(x) > 4 else 'a9a5ba', (x - 0.35, 0, 0), (x + 0.35, 0, 0), 3.4, sides=36)
    for x in (-3.1, 0, 3.1):
        for i in range(10):
            a = i * math.pi / 5
            way = V((0, math.cos(a), math.sin(a)))
            rod(DARK, V((x, 0, 0)) + way * 3.0, V((x, 0, 0)) + way * 3.28, 0.55, sides=18)
            rod('ffdc84', V((x, 0, 0)) + way * 3.0, V((x, 0, 0)) + way * 3.34, 0.42, sides=18)
    for k in (-1, 1):
        rod('a9a5ba', (k * 7.5, 0, 0), (k * 8.6, 0, 0), 2.7, 1.6, 30)
        rod(DARK, (k * 8.5, 0, 0), (k * 8.9, 0, 0), 1.3, sides=24)
        rod(STEEL, (k * 8.7, 0, 0), (k * 15, 0, 0), 0.32, sides=10)
        for up in (-1, 1):
            rod(STEEL, (k * 12.5, 0, 0), (k * 12.5, 0, up * 3), 0.2, sides=8)
            box(WHITE, (k * 12.5, 0, up * 7.6), (4.9, 0.3, 9.7), soft=0.08)
            for i in range(2):
                for j in range(4):
                    box(('2f52b8', '3a62cc')[(i + j) % 2], (k * 12.5 - 1.17 + 2.34 * i, 0, up * 4.03 + up * 2.38 * j), (2.16, 0.42, 2.18), soft=0.05)
        ball(RED, (k * 15.1, 0, 0), 0.5)
    save('hub', 0.05)


def spoke():
    """30 long, upwards from the middle of the hub."""
    rod('d5d2dc', (0, 0, 2.5), (0, 0, 29.5), 0.5, sides=16)
    for i in range(8):
        z = 4.6 + 3.3 * i
        rod(ORANGE if i % 3 == 1 else 'a9a5ba', (0, 0, z - 0.22), (0, 0, z + 0.22), 0.66, sides=16)
        if i < 7:
            for k in (-1, 1):
                box('ffdc84', (0, k * 0.46, z + 1.65), (0.34, 0.14, 0.9), soft=0.06)
    for k in (-1, 1):
        rod(STEEL, (k * 0.72, 0, 3), (k * 0.72, 0, 29), 0.08, sides=6)
    save('spoke', 0.02)


def module():
    """A room on the outside of the wheel, which is up here. 5 long, along y."""
    rod('d5d2dc', (0, -2.2, 1.2), (0, 2.2, 1.2), 1.35, sides=24)
    for y in (-2.2, 0, 2.2):
        rod(ORANGE, (0, y - 0.18, 1.2), (0, y + 0.18, 1.2), 1.48, sides=24)
    for k in (-1, 1):
        for y in (-1.1, 1.1):
            rod(DARK, (k * 1.2, y, 1.45), (k * 1.36, y, 1.45), 0.48, sides=18)
            rod('ffdc84', (k * 1.2, y, 1.45), (k * 1.42, y, 1.45), 0.36, sides=18)
    rod(STEEL, (0.4, 0.9, 2.4), (0.4, 0.9, 3.7), 0.06, sides=6)
    ball(RED, (0.4, 0.9, 3.7), 0.16, detail=10)
    rod(WHITE, (-0.3, -1, 2.5), (-0.3, -1.15, 3.1), 0.15, 0.7, 18)
    save('module', 0.03)


# --- The Mine --------------------------------------------------------------------

def crystal(name, light, mid, deep):
    """Radius 1.1 and 1.6 high, in a collar of rock that is as wide as what the ball hits."""
    rod('6f5f74', (0, 0, -0.8), (0, 0, -0.32), 1.1, 0.98, 13)
    for i in range(9):
        a = i * math.tau / 9
        ball(('7c6a7e', '63546c')[i % 2], (0.84 * math.cos(a), 0.84 * math.sin(a), -0.42), 0.27, detail=8)
    for i, (r, a, thick, high) in enumerate(((0, 0, 0.44, 2.05), (0.5, 0.3, 0.33, 1.5), (0.52, 1.6, 0.3, 1.25), (0.5, 2.8, 0.34, 1.6),
                                             (0.52, 4.0, 0.29, 1.15), (0.5, 5.2, 0.32, 1.4))):
        x, y = r * math.cos(a), r * math.sin(a)
        foot, tip = V((x, y, -0.6)), V((x * 1.45, y * 1.45, -0.6 + high))
        rod((light, mid, deep)[i % 3], foot, tip, thick * 0.85, thick, 6)
        rod((mid, light, mid)[i % 3], tip, tip + (tip - foot).normalized() * thick * 1.3, thick, 0.03, 6)
    save(f'crystal-{name}', 0.02)


def logs():
    """4.6 wide, 1.6 high and 0.8 deep: pit props, roped together."""
    for row in range(4):
        for k in (-1, 1):
            z, y = -0.6 + 0.4 * row, k * 0.2
            short = 0.09 * ((row + k) % 3)
            rod(('bd9068', 'cc9f74', 'a87c56')[(row * 2 + k) % 3], (-2.3 + short, y, z), (2.3 - short, y, z), 0.2, sides=12)
            for end in (-1, 1):
                rod('ecc995', (end * (2.22 - short), y, z), (end * (2.31 - short), y, z), 0.15, sides=12)
    for x in (-1.5, 1.5):
        box('4a5060', (x, 0, 0), (0.24, 0.82, 1.62), soft=0.03)
    save('logs', 0.02)


def boards():
    """8 wide, 3 high and 0.8 deep: a boarded up end, with buffers for the carts."""
    for i in range(6):
        box(('bd9068', 'cc9f74', 'ae825c')[i % 3], (0, 0, -1.25 + 0.5 * i), (8, 0.5, 0.46), (0, 0.012 * (i % 3 - 1), 0), 0.05)
    for x in (-3.7, 0, 3.7):
        box('96704f', (x, 0, 0), (0.5, 0.8, 3), soft=0.06)
    for k in (-1, 1):
        for x in (-1.85, 1.85):
            box(YELLOW, (x, k * 0.3, 0.25), (3.3, 0.16, 0.34), (0, math.copysign(0.42, x), 0), 0.03)
    save('boards', 0.03)


def cart():
    """An ore cart, 2.4 long along y, standing on its rail."""
    for x in (-0.5, 0.5):
        for y in (-0.7, 0.7):
            rod(DARK, (x - 0.1, y, 0.3), (x + 0.1, y, 0.3), 0.3, sides=18)
            rod(STEEL, (x * 1.25 - 0.03, y, 0.3), (x * 1.25 + 0.03, y, 0.3), 0.13, sides=10)
    box('4a5060', (0, 0, 0.5), (0.9, 2.3, 0.2))
    add('cone', 'd07a4e', (0, 0, 1.1), (0, 0, math.pi / 4), (0.62, 1.0, 1), 0.05, vertices=4, radius1=1.05, radius2=1.5, depth=1.1)
    for y in (-0.55, 0.55):
        box('4a5060', (0, y, 1.1), (1.24, 0.14, 0.9), soft=0.03)
    for i in range(12):
        a = i * 2.4
        r = 0.16 * math.sqrt(i)
        ball(('4fd0c8', 'e8b04a', '7c6a7e', 'c76fd8')[i % 4], (r * 0.95 * math.cos(a), r * 1.6 * math.sin(a), 1.72 - 0.35 * r), 0.27, detail=8)
    save('cart', 0.03)


def lantern():
    """Stands on top of a wall. The light itself is added in the game."""
    rod('96704f', (0, 0, -0.1), (0, 0, 1.5), 0.1, sides=8)
    rod('96704f', (0, 0, 1.4), (0, 0.55, 1.5), 0.07, sides=8)
    rod(DARK, (0, 0.5, 1.5), (0, 0.5, 1.36), 0.05, 0.24, 12)
    rod(DARK, (0, 0.5, 0.86), (0, 0.5, 0.94), 0.2, sides=12)
    for i in range(4):
        a = i * math.pi / 2
        rod(DARK, (0.17 * math.cos(a), 0.5 + 0.17 * math.sin(a), 0.9), (0.17 * math.cos(a), 0.5 + 0.17 * math.sin(a), 1.38), 0.022, sides=6)
    save('lantern', 0.0)


def frame():
    """Pit props over a road 8 wide. They stand outside the walls, well above the ball."""
    for x in (-5.15, 5.15):
        rod('bd9068', (x, 0, -1.6), (x, 0, 7.4), 0.36, 0.32, 12)
        rod('96704f', (x * 0.98, 0, 5.4), (x * 0.68, 0, 7.05), 0.2, sides=10)
        rod(STEEL, (x, 0, 6.6), (x, 0, 6.85), 0.4, sides=12)
        rod(STEEL, (x, 0, -0.5), (x, 0, -0.2), 0.42, sides=12)
    rod('cc9f74', (-6, 0, 7.3), (6, 0, 7.3), 0.36, sides=12)
    box('96704f', (0, 0, -1.15), (10.6, 0.5, 0.5))
    save('frame', 0.04)


def crusher():
    """A jaw of radius 2.3, biting towards x, and the ram that pushes it, which goes the other way."""
    ball('d07a4e', (0, 0, 0), 2.3, detail=36)
    for x in (-1.2, -0.1):
        ring('a4583a', (x, 0, 0), math.sqrt(2.3 ** 2 - x * x) - 0.04, 0.15, (0, math.pi / 2, 0))
    for i in range(16):
        a = i * math.tau / 16
        ball(STEEL, (-0.65, 2.17 * math.cos(a), 2.17 * math.sin(a)), 0.15, detail=8)
    rod(DARK, (-2.6, 0, 0), (-1.7, 0, 0), 1.3, 1.6, 22)
    rod('cfcad8', (-8.4, 0, 0), (-2.4, 0, 0), 0.62, sides=18)
    save('crusher', 0.03)


def ram():
    """What the crusher's ram slides in, and the girder that holds it to the road, which is towards x."""
    rod('4a5060', (-3.28, 0, 0), (1.68, 0, 0), 1.05, sides=20)
    for x in (-3.0, -0.7, 1.4):
        rod(YELLOW, (x - 0.2, 0, 0), (x + 0.2, 0, 0), 1.2, sides=20)
    for y in (-0.9, 0.9):
        rod('d07a4e', (-0.7, y, 0), (-0.7, y, -3.1), 0.22, sides=8)
        rod('d07a4e', (-0.7, y, -3.1), (7.2, y, -2.2), 0.22, sides=8)
        rod('d07a4e', (-0.7, y, -0.8), (4.2, y, -2.6), 0.16, sides=8)
    save('ram', 0.02)


# --- The Black Hole ----------------------------------------------------------------

def satellite():
    """1.2 across, 2.2 high and 8 long along y: a dead one, going round for ever."""
    rod('e0a83c', (0, 0, -1.1), (0, 0, 0.75), 0.86, sides=8)
    rod('b98428', (0, 0, -0.3), (0, 0, -0.12), 0.93, sides=8)
    rod(WHITE, (0, 0, 0.72), (0, 0, 1.02), 0.6, 0.45, 16)
    rod(WHITE, (0, 0, 1.0), (0.15, 0, 1.45), 0.12, 0.85, 22)
    rod(RED, (0, 0, 1.2), (0.32, 0, 1.95), 0.05, sides=6)
    ball(RED, (0.32, 0, 1.95), 0.13, detail=10)
    for k in (-1, 1):
        rod(STEEL, (0, k * 0.7, 0), (0, k * 1.4, 0), 0.16, sides=8)
        box(WHITE, (0, k * 2.62, 0), (0.24, 2.76, 2.1), soft=0.05)
        for i in range(3):
            for j in range(2):
                if k == 1 and i == 2 and j == 1:
                    continue  # one has come off
                box(('2f52b8', '3f6fd8')[(i + j) % 2], (0, k * (1.75 + 0.88 * i), -0.49 + 0.98 * j), (0.38, 0.78, 0.86), soft=0.04)
    save('satellite', 0.03)


ALL = {make.__name__: make for make in (buggy, astronaut, pine, bush, clubhouse, lander, ice, star, cargo, bulkhead, planter,
                                       slide, ramp, hatch, hatch_door, hub, spoke, module, logs, boards, cart, lantern, frame, crusher, ram, satellite)}
ALL['crystal'] = lambda: [crystal(*each) for each in (('teal', 'a4f0e8', '4fd0c8', '2f9fa4'), ('purple', 'e6a8ee', 'c76fd8', '8f46b0'),
                                                      ('gold', 'ffe08a', 'e8b04a', 'c0822a'))]
bpy.ops.wm.read_factory_settings(use_empty=True)
for name in sys.argv[1:] or ALL:
    ALL[name]()
