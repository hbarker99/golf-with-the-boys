"""Shared parts for the concept pictures of the neon holes. Everything is in the game's own metres and directions: x right, y up, -z ahead.
A picture script does `from kit import *`, builds with these, then calls shoot(). Usage: ~/bl/bin/python street_art.py <shot> out.png [width] [samples] [threads]"""
import bpy, bmesh, math, os, random, sys
import numpy as np
from contextlib import contextmanager
from mathutils import Vector, Matrix
SHOT, OUT = sys.argv[1:3]
WIDE = int(sys.argv[3]) if len(sys.argv) > 3 else 800
SAMPLES = int(sys.argv[4]) if len(sys.argv) > 4 else 24
THREADS = int(sys.argv[5]) if len(sys.argv) > 5 else 4
random.seed(4)
HERE = os.path.dirname(os.path.abspath(__file__))
PINK, CYAN, LIME, VIO, ORG, YEL, RED, WHITE = "ff4fa0", "2fd8ff", "5dff6a", "9a5cff", "ff8a2a", "ffd21f", "ff2a3c", "ffffff"
ALL = (PINK, CYAN, YEL, LIME, ORG, VIO)
BUNGEE, MONO, PACI, PRESS = "Bungee-Regular.ttf", "Monoton-Regular.ttf", "Pacifico-Regular.ttf", "PressStart2P-Regular.ttf"
bpy.ops.wm.read_factory_settings(use_empty=True); scene = bpy.context.scene
G = lambda x, y, z: Vector((x, -z, y))
def lin(h, k=1.0):
    c = [int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)]
    return tuple(k * (v / 12.92 if v <= .04045 else ((v + .055) / 1.055) ** 2.4) for v in c) + (1,)

# ---- Where things go. `with at(x, y, z, turn):` moves everything built inside it.
FRAME = [Matrix()]
@contextmanager
def at(x=0, y=0, z=0, turn=0, tip=0, roll=0, size=1):
    FRAME.append(FRAME[-1] @ Matrix.Translation(G(x, y, z)) @ Matrix.Rotation(math.radians(turn), 4, "Z") @ Matrix.Rotation(math.radians(tip), 4, "X") @ Matrix.Rotation(math.radians(roll), 4, "Y") @ Matrix.Scale(size, 4))
    try: yield
    finally: FRAME.pop()
def add(data, name="part", local=None):
    o = bpy.data.objects.new(name, data); scene.collection.objects.link(o); o.matrix_world = FRAME[-1] @ (local or Matrix()); return o

# ---- Materials
def mat(name, **k):
    m = bpy.data.materials.get(name)
    if m: return m
    m = bpy.data.materials.new(name); m.use_nodes = True; b = m.node_tree.nodes["Principled BSDF"]
    for a, v in k.items(): b.inputs[a.replace("_", " ")].default_value = v
    return m
def plain(h, rough=.4, metal=0.0, coat=0.0, soft=0.0):
    return mat(f"plain-{h}-{rough}-{metal}-{coat}-{soft}", Base_Color=lin(h), Roughness=rough, Metallic=metal, Coat_Weight=coat, Coat_Roughness=.05, Subsurface_Weight=soft, Subsurface_Radius=(1, .6, .4), Subsurface_Scale=.4)
def neon(h, power=5.0): return mat(f"neon-{h}-{power}", Base_Color=lin(h), Emission_Color=lin(h), Emission_Strength=power, Roughness=.3)
def glass(h="dff4ff", rough=.02, glow=0.0): return mat(f"glass-{h}-{rough}-{glow}", Base_Color=lin(h), Roughness=rough, Transmission_Weight=1.0, IOR=1.08, Emission_Color=lin(h), Emission_Strength=glow)
def acrylic(h, glow=.35): return mat(f"acrylic-{h}-{glow}", Base_Color=lin(h), Roughness=.08, Transmission_Weight=.5, IOR=1.2, Emission_Color=lin(h), Emission_Strength=glow, Coat_Weight=.6)
CHROME, STEEL, BLACK, RUBBER = plain("e6e9f2", .08, 1.0), plain("8d93a8", .3, 1.0), plain("0b0a16", .35), plain("101018", .8)
def nodes(m): return m.node_tree.nodes, m.node_tree.links, m.node_tree.nodes["Principled BSDF"]
def ramp(n, stops):
    r = n.new("ShaderNodeValToRGB"); e = r.color_ramp.elements
    while len(e) < len(stops): e.new(.5)
    for q, (p, c) in zip(e, stops): q.position = p; q.color = c if isinstance(c, tuple) else lin(c)
    return r
def where(n, l, scale=(1, 1, 1), turn=(0, 0, 0)):
    g = n.new("ShaderNodeNewGeometry"); m = n.new("ShaderNodeMapping"); m.inputs["Scale"].default_value = scale; m.inputs["Rotation"].default_value = turn; l.new(g.outputs["Position"], m.inputs[0]); return m.outputs[0]
def paving(name, a, b, joint, tile=(1.6, .8), wet=.75, offset=.5, turn=(0, 0, 0), bump=.35, gap=.02, glow=0.0, plane="xy"):
    """Slabs, bricks or tiles with joints, and puddles where it is wet (0 dry to 1 flooded)."""
    m = mat(name); n, l, s = nodes(m); v = where(n, l, turn=turn)
    if plane != "xy":   # walls: across and up instead of across and along
        p, q = n.new("ShaderNodeSeparateXYZ"), n.new("ShaderNodeCombineXYZ"); l.new(v, p.inputs[0]); l.new(p.outputs[plane[0].upper()], q.inputs[0]); l.new(p.outputs[plane[1].upper()], q.inputs[1]); v = q.outputs[0]
    t = n.new("ShaderNodeTexBrick"); t.offset = offset; l.new(v, t.inputs["Vector"])
    for k, c in (("Color1", a), ("Color2", b), ("Mortar", joint)): t.inputs[k].default_value = lin(c)
    for k, c in (("Scale", 1.0), ("Mortar Size", gap), ("Brick Width", tile[0]), ("Row Height", tile[1]), ("Mortar Smooth", .1)): t.inputs[k].default_value = c
    l.new(t.outputs["Color"], s.inputs["Base Color"])
    if glow: l.new(t.outputs["Color"], s.inputs["Emission Color"]); s.inputs["Emission Strength"].default_value = glow
    z = n.new("ShaderNodeTexNoise"); z.inputs["Scale"].default_value = .23; z.inputs["Detail"].default_value = 5; l.new(where(n, l), z.inputs["Vector"])
    lo = .72 - wet * .5; r = ramp(n, [(max(0, lo - .1), (.03,) * 3 + (1,)), (min(1, lo + .22), (.5 - .25 * wet,) * 3 + (1,))]); r2 = r
    inv = n.new("ShaderNodeMath"); inv.operation = "SUBTRACT"; inv.inputs[0].default_value = 1.0; l.new(z.outputs[0], inv.inputs[1]); l.new(inv.outputs[0], r.inputs[0])
    l.new(r.outputs[0], s.inputs["Roughness"])
    u = n.new("ShaderNodeBump"); u.inputs["Strength"].default_value = bump; u.inputs["Distance"].default_value = .03; u.invert = True
    f = n.new("ShaderNodeTexNoise"); f.inputs["Scale"].default_value = 9; l.new(where(n, l), f.inputs["Vector"]); a_ = n.new("ShaderNodeMath"); a_.operation = "MULTIPLY_ADD"; a_.inputs[1].default_value = .25; l.new(f.outputs[0], a_.inputs[0]); l.new(t.outputs["Fac"], a_.inputs[2]); l.new(a_.outputs[0], u.inputs["Height"])
    k = n.new("ShaderNodeMath"); k.operation = "MULTIPLY"; k.inputs[1].default_value = bump; l.new(r.outputs[0], k.inputs[0]); l.new(k.outputs[0], u.inputs["Strength"]); l.new(u.outputs[0], s.inputs["Normal"])
    s.inputs["Specular IOR Level"].default_value = .8
    return m
def tarmac(name="tarmac", c="0d0c16", wet=.8):
    m = mat(name); n, l, s = nodes(m); s.inputs["Base Color"].default_value = lin(c); s.inputs["Specular IOR Level"].default_value = 1.0
    z = n.new("ShaderNodeTexNoise"); z.inputs["Scale"].default_value = .16; z.inputs["Detail"].default_value = 6; l.new(where(n, l), z.inputs["Vector"]); lo = 1 - wet
    r = ramp(n, [(lo * .8 + .1, (.42,) * 3 + (1,)), (lo * .8 + .36, (.05,) * 3 + (1,))]); l.new(z.outputs[0], r.inputs[0]); l.new(r.outputs[0], s.inputs["Roughness"])
    f = n.new("ShaderNodeTexNoise"); f.inputs["Scale"].default_value = 40; l.new(where(n, l), f.inputs["Vector"]); u = n.new("ShaderNodeBump"); u.inputs["Distance"].default_value = .02
    k = n.new("ShaderNodeMath"); k.operation = "MULTIPLY"; k.inputs[1].default_value = .9; l.new(r.outputs[0], k.inputs[0]); l.new(k.outputs[0], u.inputs["Strength"]); l.new(f.outputs[0], u.inputs["Height"]); l.new(u.outputs[0], s.inputs["Normal"]); return m
def image(name, pixels):
    """A numpy picture (rows from the top, 0..1, sRGB) as a Blender image."""
    h, w = pixels.shape[:2]; i = bpy.data.images.new(name, w, h); a = np.ones((h, w, 4), "f4"); a[..., :3] = pixels[::-1]; i.pixels.foreach_set(a.ravel()); i.pack(); return i
def picture(name, img, power=0.0, rough=.3, glow=None, sharp=False, base=True, coat=0.0):
    m = bpy.data.materials.get(name)
    if m: return m
    m = mat(name); n, l, s = nodes(m); t = n.new("ShaderNodeTexImage"); t.image = img if not isinstance(img, str) else bpy.data.images.load(img); t.interpolation = "Closest" if sharp else "Linear"
    if base: l.new(t.outputs[0], s.inputs["Base Color"])
    s.inputs["Roughness"].default_value = rough; s.inputs["Coat Weight"].default_value = coat; s.inputs["Coat Roughness"].default_value = .04
    if power:
        e = t
        if glow is not None: e = n.new("ShaderNodeTexImage"); e.image = glow; e.interpolation = t.interpolation
        l.new(e.outputs[0], s.inputs["Emission Color"]); s.inputs["Emission Strength"].default_value = power
    return m
def fog(m, near, far, h, most=.85):
    """Far things fade into the city's own glow."""
    n, l, s = nodes(m); out = next(x for x in n if x.type == "OUTPUT_MATERIAL"); c = n.new("ShaderNodeCameraData"); r = n.new("ShaderNodeMapRange"); mx = n.new("ShaderNodeMixShader"); e = n.new("ShaderNodeEmission")
    r.inputs["From Min"].default_value, r.inputs["From Max"].default_value, r.inputs["To Max"].default_value = near, far, most
    e.inputs[0].default_value = lin(h); l.new(c.outputs["View Distance"], r.inputs[0]); l.new(r.outputs[0], mx.inputs[0]); l.new(s.outputs[0], mx.inputs[1]); l.new(e.outputs[0], mx.inputs[2]); l.new(mx.outputs[0], out.inputs[0]); return m

# ---- Shapes
def mesh(bm, name="part", sharp=35):
    m = bpy.data.meshes.new(name); bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    for f in bm.faces: f.smooth = True
    bm.to_mesh(m); bm.free(); m.set_sharp_from_angle(angle=math.radians(sharp)); return m
def put(data, m, local=None): data.materials.append(m); return add(data, local=local)
BOXES = {}
def box(x, y, z, w, h, d, m, r=0.0, turn=0, tip=0, roll=0):
    """A box by its middle and its size (across, up, along), with rounded edges if r."""
    key = (round(w, 3), round(h, 3), round(d, 3), r, m.name)
    if key not in BOXES:
        b = bmesh.new(); bmesh.ops.create_cube(b, size=1); bmesh.ops.scale(b, vec=(w, d, h), verts=b.verts)
        if r: bmesh.ops.bevel(b, geom=b.edges[:], offset=min(r, w / 2.01, h / 2.01, d / 2.01), segments=4, profile=.5, affect="EDGES")
        BOXES[key] = mesh(b, "box", 50 if r else 30); BOXES[key].materials.append(m)
    return add(BOXES[key], local=Matrix.Translation(G(x, y, z)) @ Matrix.Rotation(math.radians(turn), 4, "Z") @ Matrix.Rotation(math.radians(tip), 4, "X") @ Matrix.Rotation(math.radians(roll), 4, "Y"))
def lathe(points, m, x=0, y=0, z=0, n=48, turn=None, wave=0, folds=0):
    """Spins an outline of (radius, up) round an upright line. wave and folds ruffle it, for cloth."""
    b = bmesh.new(); rings = []
    for r, h in points: rings.append([b.verts.new((r * (1 + wave * math.cos(folds * i * math.tau / n)) * math.cos(i * math.tau / n), r * (1 + wave * math.cos(folds * i * math.tau / n)) * math.sin(i * math.tau / n), h)) for i in range(n)])
    for p, q in zip(rings, rings[1:]):
        for i in range(n): b.faces.new((p[i], p[(i + 1) % n], q[(i + 1) % n], q[i]))
    if points[0][0] > 0.001: b.faces.new(rings[0])
    if points[-1][0] > 0.001: b.faces.new(rings[-1])
    bmesh.ops.remove_doubles(b, verts=b.verts, dist=.0005)
    return put(mesh(b, "lathe"), m, Matrix.Translation(G(x, y, z)) @ (turn or Matrix()))
def cyl(x, y, z, r, h, m, r2=None, n=40, bevel=0.0, turn=None):
    r2 = r if r2 is None else r2; e = bevel
    return lathe([(r, -h / 2), (r2, h / 2)] if not e else [(r - e, -h / 2), (r - e * .3, -h / 2 + e * .3), (r, -h / 2 + e), (r2, h / 2 - e), (r2 - e * .3, h / 2 - e * .3), (r2 - e, h / 2)], m, x, y, z, n, turn)
BALLS = {}
def ball(x, y, z, r, m, turn=None, n=40):
    """r is one number, or (across, up, along)."""
    if (m.name, n) not in BALLS: b = bmesh.new(); bmesh.ops.create_uvsphere(b, u_segments=n, v_segments=n * 2 // 3, radius=1); BALLS[m.name, n] = mesh(b, "ball", 80); BALLS[m.name, n].materials.append(m)
    s = (r, r, r) if not isinstance(r, tuple) else (r[0], r[2], r[1]); return add(BALLS[m.name, n], local=Matrix.Translation(G(x, y, z)) @ (turn or Matrix()) @ Matrix.Diagonal((*s, 1)))
def line(points, r, m, closed=False, smooth=False):
    """A tube through points."""
    c = bpy.data.curves.new("tube", "CURVE"); c.dimensions = "3D"; c.bevel_depth = r; c.bevel_resolution = 4; c.use_fill_caps = True
    if smooth:
        s = c.splines.new("NURBS"); s.points.add(len(points) - 1); s.use_endpoint_u = not closed; s.order_u = 4; s.resolution_u = 6
    else: s = c.splines.new("POLY"); s.points.add(len(points) - 1)
    s.use_cyclic_u = closed
    for p, q in zip(s.points, points): p.co = (*G(*q), 1)
    c.materials.append(m); return add(c)
def ring(x, y, z, r, thick, m, turn=None, n=48, flat=True):
    """A hoop: lying down if flat, otherwise facing along z."""
    pts = [(x + r * math.cos(i * math.tau / n), y + (0 if flat else r * math.sin(i * math.tau / n)), z + (r * math.sin(i * math.tau / n) if flat else 0)) for i in range(n)]
    return line(pts, thick, m, True)
def sheet(pts, m, uv=None, faces=None):
    me = bpy.data.meshes.new("sheet"); me.from_pydata([G(*p) for p in pts], [], faces or [tuple(range(len(pts)))]); me.update()
    if uv:
        u = me.uv_layers.new()
        for p in me.polygons:
            for li in p.loop_indices: u.data[li].uv = uv[me.loops[li].vertex_index]
    return put(me, m)
def screen(x, y, z, w, h, m, turn=0, tip=0, times=(1, 1)):
    """A flat picture standing up, facing +z."""
    with at(x, y, z, turn, tip): return sheet([(-w / 2, -h / 2, 0), (w / 2, -h / 2, 0), (w / 2, h / 2, 0), (-w / 2, h / 2, 0)], m, [(0, 0), (times[0], 0), times, (0, times[1])])
def prism(side, w, m, r=0.0, x=0, y=0, z=0, turn=0, seg=3):
    """An outline of (along z, up) pulled out sideways to width w."""
    b = bmesh.new(); a = [b.verts.new((-w / 2, -zz, yy)) for zz, yy in side]; c = [b.verts.new((w / 2, -zz, yy)) for zz, yy in side]; n = len(side)
    b.faces.new(a); b.faces.new(c[::-1])
    for i in range(n): b.faces.new((a[i], c[i], c[(i + 1) % n], a[(i + 1) % n]))
    if r: bmesh.ops.bevel(b, geom=b.edges[:], offset=r, segments=seg, profile=.5, affect="EDGES", clamp_overlap=True)
    return put(mesh(b, "prism", 40), m, Matrix.Translation(G(x, y, z)) @ Matrix.Rotation(math.radians(turn), 4, "Z"))
def lamp(x, y, z, power, h, size=.4):
    l = bpy.data.lights.new("lamp", "POINT"); l.energy, l.color, l.shadow_soft_size = power, lin(h)[:3], size; return add(l, local=Matrix.Translation(G(x, y, z)))
def panel(x, y, z, to, w, h, power, col):
    l = bpy.data.lights.new("panel", "AREA"); l.shape = "RECTANGLE"; l.size, l.size_y, l.energy, l.color = w, h, power, lin(col)[:3]
    a = G(x, y, z); o = add(l, local=Matrix.Translation(a) @ (G(*to) - a).to_track_quat("-Z", "Y").to_matrix().to_4x4()); o.visible_camera = False; o.visible_glossy = False; return o
FONTS = {}
UP = Matrix.Rotation(math.radians(90), 4, "X")
def text(t, x, y, z, size, m, f=BUNGEE, deep=.04, turn=0, tip=0, tube=0.0, align="CENTER", space=1.0, lean=None):
    """Letters standing up, facing +z. tube draws them as bent glass tube instead of solid."""
    if f not in FONTS:
        FONTS[f] = [bpy.data.fonts.load(HERE + "/fonts/" + f), 1]; c = bpy.data.curves.new("cap", "FONT"); c.body, c.font = "H", FONTS[f][0]
        o = bpy.data.objects.new("cap", c); scene.collection.objects.link(o); bpy.context.view_layer.update(); FONTS[f][1] = .72 / o.dimensions.y; bpy.data.objects.remove(o)   # every font at the same height
    c = bpy.data.curves.new("text", "FONT"); c.body, c.font, c.size, c.align_x, c.align_y, c.space_character = t, FONTS[f][0], size * FONTS[f][1], align, "CENTER", space
    if tube: c.fill_mode = "NONE"; c.bevel_depth = tube; c.bevel_resolution = 2; c.extrude = 0
    else: c.extrude = deep
    c.materials.append(m); return add(c, local=Matrix.Translation(G(x, y, z)) @ Matrix.Rotation(math.radians(turn), 4, "Z") @ Matrix.Rotation(math.radians(tip), 4, "X") @ (lean or Matrix()) @ UP)
def neon_sign(t, x, y, z, high, h, turn=0, f=BUNGEE, power=9.0, frame=None, back=True, wide=None, glowing=True):
    """Tube letters on a dark board, held off the wall, with a frame of tube round it. Faces +z before the turn."""
    with at(x, y, z, turn):
        w = wide or len(t) * high * .74 + high * .5
        if back: box(0, 0, -.1, w + .2, high * 1.55, .16, plain("0c0818", .3, 0, .6), .05)
        text(t, 0, 0, .12, high, neon(h, power if glowing else .15), f, tube=high * .028)
        text(t, 0, 0, .03, high * 1.0, neon(h, .5), f, deep=.01)
        if frame:
            a, b = w / 2, high * .72; line([(-a, -b, .06), (a, -b, .06), (a, b, .06), (-a, b, .06)], high * .035, neon(frame, power * .8), True)
        if glowing: lamp(0, 0, 1.8, 60 * high * high, h, .8)
def golfball(x, y, z, col="ffffff", big=.3):
    """Bigger than life, so that you can find it in a picture. y is the ground under it."""
    m = plain(col, .3, 0, .7); b = bmesh.new(); bmesh.ops.create_icosphere(b, subdivisions=5, radius=1); n = 90; dirs = []
    for i in range(n): q = 1 - 2 * (i + .5) / n; t = i * 2.39996; dirs.append(Vector((math.sqrt(1 - q * q) * math.cos(t), math.sqrt(1 - q * q) * math.sin(t), q)))
    for w in b.verts: far = min((w.co - q).length for q in dirs); w.co *= 1 - .07 * max(0, 1 - far / .15) ** .6
    lamp(x + .3, y + big * 5, z + big * 5, 520 * big * big, "fff4ea", .5)
    return put(mesh(b, "golfball", 80), m, Matrix.Translation(G(x, y + big, z)) @ Matrix.Scale(big, 4))
def flag(x, y, z, high=3.4, h=LIME):
    """The hole: a dark cup with a lit rim, and a flag you can see from the tee."""
    cyl(x, y + .01, z, .42, .03, plain("020104", .9)); ring(x, y + .03, z, .47, .045, neon(WHITE, 6)); ring(x, y + .02, z, .85, .03, neon(h, 7))
    cyl(x, y + high / 2, z, .045, high, neon(WHITE, 2.2)); b = [(x, y + high, z)]
    n = 10; top = [(x + 1.5 * i / n, y + high - .32 * i / n, z + .1 * math.sin(i * .8)) for i in range(n + 1)]; low = [(x + 1.5 * i / n, y + high - 1.0 + .4 * i / n, z + .1 * math.sin(i * .8)) for i in range(n + 1)]
    sheet(top + low, neon(h, 3.0), faces=[(i, i + 1, n + 2 + i, n + 1 + i) for i in range(n)]); lamp(x + .4, y + high, z + .8, 60, h, .5)

# ---- The city
def windows(name, base, lit=(PINK, CYAN, YEL, "ffe6b0", "ffe6b0", "b8d8ff", VIO), chance=.38, seed=1, cols=16, rows=32, power=3.0, near=None):
    """A wall of windows, some with a light on. One repeat of the picture is `cols` by `rows` windows."""
    if near is None: near = (60, 420, "2a1050", .8)
    r = random.Random(seed); s = 16; c0 = np.array([int(base[i:i + 2], 16) / 255 for i in (0, 2, 4)]); a = np.ones((rows * s, cols * s, 3)) * c0; e = np.zeros_like(a)
    for j in range(rows):
        whole = r.random() < .08
        for i in range(cols):
            y, x = j * s + 4, i * s + 3; a[y:y + 9, x:x + 10] = c0 * .35 + .02
            if whole or r.random() < chance:
                h = r.choice(lit); k = r.uniform(.25, 1); v = np.array([int(h[q:q + 2], 16) / 255 for q in (0, 2, 4)]) * k; a[y:y + 9, x:x + 10] = v; e[y:y + 9, x:x + 10] = v
                if r.random() < .5: e[y:y + r.randint(2, 6), x:x + 10] *= .45     # a blind, half down
                if r.random() < .3: q = x + r.randint(1, 6); e[y + 3:y + 9, q:q + 3] *= .12   # someone at home
    return fog(picture(name, image(name, a), power, .35, image(name + "-lit", e)), *near)
def tower(x, z, w, d, low, high, m, cell=(1.5, 1.9), cols=16, rows=32, trim=None, stuff=True, seed=0):
    """A block with windows on its four sides, a lit edge round the top, and roof clutter."""
    r = random.Random(seed or int(x * 7 + z * 13)); h = high - low; o = r.random()
    for wide, off, turn in ((w, d / 2, 0), (w, d / 2, 180), (d, w / 2, 90), (d, w / 2, -90)):
        with at(x, 0, z, turn): u = max(1, round(wide / cell[0])) / cols; v = h / cell[1] / rows; k = r.randrange(cols) / cols; t = r.randrange(rows) / rows; sheet([(-wide / 2, low, off), (wide / 2, low, off), (wide / 2, high, off), (-wide / 2, high, off)], m, [(k, t), (k + u, t), (k + u, t + v), (k, t + v)])
    dark = plain("0d0a1c", .7); box(x, high + .1, z, w + .3, .5, d + .3, dark)
    if trim: a, b = w / 2 + .2, d / 2 + .2; line([(x - a, high + .4, z - b), (x + a, high + .4, z - b), (x + a, high + .4, z + b), (x - a, high + .4, z + b)], .1, neon(trim, 7), True)
    if stuff:
        for i in range(3): ww = r.uniform(.12, .3) * w; hh = r.uniform(1, 3); box(x + r.uniform(-.3, .3) * w, high + hh / 2, z + r.uniform(-.3, .3) * d, ww, hh, ww, dark)
        if r.random() < .5: hh = r.uniform(4, 10); cyl(x + r.uniform(-.2, .2) * w, high + hh / 2, z, .09, hh, dark); ball(x, high + hh, z, .01, dark)
def moon(x, y, z, r, h="ffe9c8"):
    ball(x, y, z, r, neon(h, 1.4))
def person(x, y, z, h, turn=0, face="e8b090", hat=None, high=1.0):
    """A rounded little figure, like a board game piece with opinions."""
    with at(x, y, z, turn, size=high):
        lathe([(.36, 0), (.42, .06), (.4, .5), (.3, 1.05), (.2, 1.22), (0, 1.25)], plain(h, .6)); ball(0, 1.52, 0, .3, plain(face, .5, 0, 0, .2))
        for s in (-1, 1): ball(s * .11, 1.56, .26, .035, BLACK); ball(s * .36, .85, .1, (.1, .28, .12), plain(h, .6))
        if hat: lathe([(.34, 0), (.34, .05), (.24, .08), (.22, .26), (0, .3)], plain(hat, .6), 0, 1.7, 0)

def kid(x, y, z, turn=0, size=1.0, tip=0, body=True, wide=False):
    """The kid from the pinball table, looking along +z, nine units from the middle of the head to its edge."""
    skin = mat("skin", Base_Color=lin("f0a988"), Roughness=.5, Subsurface_Weight=.25, Subsurface_Radius=(1.2, .5, .3), Subsurface_Scale=.6); hood = plain("2f6cff", .85); hair = plain("7a3a1a", .7); capm = plain("ff3b6a", .75); RX = lambda d, a: Matrix.Rotation(math.radians(d), 4, a)
    with at(x, y, z, turn, tip, size=size):
        with at(turn=180):
            b = lambda px, py, pz, r, m, t=None: ball(px, py, pz, r, m, t, 48)
            head = [b(0, 0, 0, (8.6, 9.4, 8.4), skin), b(0, -4 - 1.6 * wide, -1, (6.9, 5.9 + 1.0 * wide, 7.2), skin)]
            if wide:
                cut = lathe([(3.45, -4), (3.4, 1.2), (3.0, 4.0), (2.2, 7.5), (0, 8.0)], skin, 0, -4.6, -8.3, 56, Matrix.Rotation(math.radians(90), 4, "X")); cut.hide_render = True
                for o in head: o.data = o.data.copy(); q = o.modifiers.new("mouth", "BOOLEAN"); q.operation = "DIFFERENCE"; q.object = cut; q.solver = "EXACT"
            for s in (-1, 1):
                b(s * 4.3, -3, -4.3, (3.1, 2.6, 2.4), plain("f2a086", .5, 0, 0, .3)); b(s * 8.6, -.4, .6, (1.2, 2.5, 1.8), skin); b(s * 3, .6, -6.9, (2, 2.35, 1.7), plain("ffffff", .08, 0, 1)); b(s * 2.8, .15, -8.05, (1.15, 1.25, .7), plain("3f8f5a", .15, 0, 1)); b(s * 2.75, .05, -8.55, (.66, .74, .35), plain("050508", .05, 0, 1)); b(s * 2.75 + .5, .75, -8.85, (.24, .24, .15), neon("ffffff", 5))
                b(s * 3, 2.6, -6.6, (2.2, 1.0, 1.8), skin, RX(s * 8, "Y")); line([(s * 1.0, 3.0, -8.75), (s * 2.8, 4.0, -8.6), (s * 5.2, 4.1, -7.4)], .5, plain("4a2414", .8)); [b(s * (3 + (i % 3) * .95), -1.7 - (i // 3) * .7 - (i % 2) * .3, -7.75 + (i % 3) * .42, (.17, .15, .08), plain("d28a66", .6)) for i in range(5)]
            b(0, -1.5 + 1.0 * wide, -8.9, (1.35, 1.2, 1.3), skin)
            if wide:   # Wide open, which is where the hole is
                dark = plain("4a0a18", .6); lathe([(3.5, 0), (3.4, 1.2), (3.0, 4.0), (2.2, 7.5), (0, 8.0)], dark, 0, -4.6, -8.3, 56, Matrix.Rotation(math.radians(90), 4, "X")); ring(0, -4.6, -8.55, 3.55, .5, plain("e0503f", .3, 0, .7), flat=False)
                b(0, -7.0, -7.0, (2.2, .8, 3.2), plain("ff5f86", .25, 0, .8)); [box(k * .95, -2.0, -8.35, 1.7, 2.0, .7, plain("fff4d8", .15, 0, 1), .3) for k in (-1, 1)]; b(0, -3.2, -2.4, (.5, 1.1, .5), plain("ff5f86", .25, 0, .8))
            else:
                b(.1, -5, -6.75, (3.4, 2.1, 1.9), plain("4a0f1e", .5), RX(8, "Y")); [box(k * .72, -4.25, -8.35, 1.3, 1.35, .6, plain("fff4d8", .15, 0, 1), .22) for k in (-1, 1)]; b(1.5, -5.75, -8.1, (.95, 1.25, .6), plain("ff5f86", .25, 0, .8), RX(-14, "Y"))
            b(0, 1, 2, (8.95, 8.7, 8), hair); q = random.Random(9)
            for i in range(60):
                a = q.uniform(-2.7, 2.7); px, pz = 8.3 * math.sin(a), -8.3 * math.cos(a) * .92
                if abs(a) < .85: b(px * .97, q.uniform(5.4, 6.6), pz + 1.6, (1.15, 1.5, .64), hair, RX(q.uniform(-34, 34), "Y") @ Matrix.Rotation(-a, 4, "Z"))
                else: b(px * .97, q.uniform(-.4, 5), pz, (1.0, 1.7, .88), hair, RX(q.uniform(-34, 34), "Y") @ Matrix.Rotation(-a, 4, "Z"))
            b(0, 5.2, .6, (9.2, 6.3, 9.1), capm); b(0, 3.2, 11, (5.4, .5, 5.5), capm); b(0, 11.4, 1.0, (.8, .5, .8), plain("ffd21f", .5))
            if body: b(0, -18, 6, (20, 12, 10), hood); cyl(0, -9, 3, 3.6, 6, skin); line([(9.5 * math.cos(t), -10.6 + 1.0 * math.sin(t), 2 + 7.5 * math.sin(t)) for t in [i * math.tau / 40 for i in range(40)]], 2.0, hood, True)

# ---- The picture
def shoot(eye, look, lens, sky=("0a0420", "3a1260"), strength=.35, exposure=.2, dof=None, tilt=0):
    w = bpy.data.worlds.new("w"); scene.world = w; w.use_nodes = True; n, l = w.node_tree.nodes, w.node_tree.links; b = n["Background"]; b.inputs["Strength"].default_value = strength
    t = n.new("ShaderNodeTexCoord"); s = n.new("ShaderNodeSeparateXYZ"); r = ramp(n, [(0.0, sky[1]), (.45, sky[0])]); l.new(t.outputs["Generated"], s.inputs[0]); l.new(s.outputs[2], r.inputs[0]); l.new(r.outputs[0], b.inputs["Color"])
    cam = bpy.data.cameras.new("cam"); cam.lens, cam.clip_end = lens, 4000; co = bpy.data.objects.new("cam", cam); scene.collection.objects.link(co); scene.camera = co; e, k = G(*eye), G(*look)
    co.location = e; co.rotation_euler = ((k - e).to_track_quat("-Z", "Y").to_matrix() @ Matrix.Rotation(math.radians(tilt), 3, "Z")).to_euler()
    if dof: cam.dof.use_dof = True; cam.dof.focus_distance, cam.dof.aperture_fstop = dof
    q = scene.render; q.engine = "CYCLES"; q.resolution_x, q.resolution_y = WIDE, WIDE * 9 // 16; q.filepath = OUT; q.threads_mode = "FIXED"; q.threads = THREADS
    c = scene.cycles; c.samples, c.use_adaptive_sampling, c.adaptive_threshold, c.use_denoising, c.max_bounces, c.diffuse_bounces, c.glossy_bounces, c.transmission_bounces, c.transparent_max_bounces = SAMPLES, True, .03, True, 8, 2, 4, 6, 12
    c.sample_clamp_indirect, c.sample_clamp_direct, c.caustics_reflective, c.caustics_refractive, c.use_light_tree = 3, 14, False, False, True
    scene.view_settings.view_transform = "AgX"; scene.view_settings.look = "AgX - Punchy"; scene.view_settings.exposure = exposure
    bpy.ops.render.render(write_still=True)
