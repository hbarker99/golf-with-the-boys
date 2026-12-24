"""Models for the mini planets world, made of clay: courses/models/clay-*.glb.
Run: ~/bl/bin/python tools/models/mini_planets.py  (needs `pip install bpy`)
In here z is up and y is forwards, which becomes -z in the game."""
import math
import os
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


bpy.ops.wm.read_factory_settings(use_empty=True)
for make in (buggy, astronaut, pine, bush, clubhouse, lander, ice, star):
    make()
