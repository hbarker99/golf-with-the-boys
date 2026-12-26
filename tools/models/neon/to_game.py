"""Turns a concept picture's own scene into models for the game, with its light baked into the colours.
Usage: ~/bl/bin/python to_game.py <picture script, such as street_art> <name, such as street> <out folder> [samples, or -1 to use the light from last time]
Builds <name>.glb: one object for each stretch of the place, with a material for each kind of surface. See city_look.gd for how each kind is drawn.
Colours: rgb is the square root of twice the light that comes off it, alpha is an extra number that depends on the kind."""
import sys, os, re, types, math, time
import numpy as np
HERE = os.path.dirname(os.path.abspath(__file__)); ART = HERE if os.path.exists(HERE + "/kit.py") else os.path.dirname(HERE) + "/concept/source"; sys.path[:0] = [ART, HERE]
SCRIPT, NAME, DEST = sys.argv[1:4]; SAMPLES = int(sys.argv[4]) if len(sys.argv) > 4 else 32
sys.argv = [SCRIPT, "game", "/tmp/none.png"]
T0 = time.time()
def say(*a): print(f"{time.time() - T0:5.0f}s", *a, flush=True)
# The same shapes with far fewer corners.
code = open(ART + "/kit.py").read()
for a, b in (("bevel_resolution = 4", "bevel_resolution = 1 if r > .06 else 0"), ("segments=4", "segments=1"), ("n=48", "n=20"), ("n=40", "n=14"), ("c.bevel_resolution = 2", "c.bevel_resolution = 0"), ("resolution_u = 6", "resolution_u = 3"),
             ("c.materials.append(m); return add(c, local=Matrix.Translation(G(x, y, z)) @ Matrix.Rotation(math.radians(turn), 4, \"Z\") @ Matrix.Rotation(math.radians(tip)", "c.resolution_u = 2; c.materials.append(m); return add(c, local=Matrix.Translation(G(x, y, z)) @ Matrix.Rotation(math.radians(turn), 4, \"Z\") @ Matrix.Rotation(math.radians(tip)")):
    assert a in code, a; code = code.replace(a, b)
kit = types.ModuleType("kit"); kit.__file__ = ART + "/kit.py"; sys.modules["kit"] = kit; exec(compile(code, "kit.py", "exec"), kit.__dict__)
kit.fog = lambda m, *a: m
import cyber
ball_ = kit.ball
def ball(x, y, z, r, m, turn=None, n=14):
    big = max(r) if isinstance(r, tuple) else r; return ball_(x, y, z, r, m, turn, 6 if big < .12 else 8 if big < .3 else 12 if big < .9 else 18 if n < 60 else 36)
kit.ball = cyber.ball = ball; cyber.rain = cyber.haze = kit.haze = lambda *a, **k: None
THE = __import__(SCRIPT); PARTS = getattr(THE, "PARTS", None); say("built")     # with PARTS, a {name: x}, it is cut up into those
def stretch(x, y, z): return "far" if abs(x) > 40 or z < -105 else ("l" if x < -9 else "r" if x > 9 else "m") + str(int((z + 120) // 30))
stretch = getattr(THE, "stretch", stretch)       # which part of the place something is in: "far..." is made of bigger pieces
import bpy
from mathutils import Vector
scene = bpy.context.scene
ADS = [*cyber.WIDE_ADS, *cyber.TALL_ADS]
def ad_place(name):
    """Where an advert is on the sheet of all of them: left, bottom, width, height."""
    i = ADS.index(name)
    if i < 10: return (i % 3) * 600 / 2048, 1 - (i // 3 + 1) * 338 / 2048, 600 / 2048, 338 / 2048
    return (i - 10) * 340 / 2048, 1 - (1352 + 680) / 2048, 340 / 2048, 680 / 2048
def sheet_of_ads(path):
    from PIL import Image
    s = Image.new("RGB", (2048, 2048))
    for i, n in enumerate(ADS):
        x, y, w, h = ad_place(n); w, h = round(w * 2048), round(h * 2048); s.paste(Image.open(cyber.ADS + n + ".png").convert("RGB").resize((w, h), 1), (round(x * 2048), round((1 - y) * 2048) - h))
    s.save(path, quality=88)
GRIDS = ["g1", "g2", "g3", "void"]              # floors of light, which the game draws the lines on
PICTURES = getattr(THE, "PICTURES", {})        # {material: file}, shown as they are
def kind_of(m):
    """(kind, alpha, keeps its own colour instead of light)"""
    n = m.name
    if n.startswith("neon-"): p = float(n.split("-")[2]); return "neon", min(1, p / 16), True
    if n.startswith("plain-"): _, h, rough, metal, coat, soft = n.split("-", 5); return "metal" if float(metal) > .5 else "gloss" if float(coat) > .4 or float(rough) < .25 else "plain", max(.0, 1 - float(rough)), False
    if n.startswith("holo-"): return "holo", 1, True
    if n.startswith("ad-"): return "ad", 1, True
    if re.match(r"[wr]\d$", n): return "wall" + n[1], 1, False
    if n.startswith("glass-"): return "glass", 1, True
    if n in ("panels", "panelsb"): return "panel", 1, False
    if n.startswith("candy-"): return "gloss", 1, False
    if n in GRIDS: return "grid", (GRIDS.index(n) + 1) / 4, False
    if n == "carpet": return "carpet", 1, False
    if n in PICTURES: return "pic-" + n, 1, True
    if n in ("tiles", "tilesb", "band", "vault"): return "tile", 1, False
    if n == "floor" or n.startswith("felt-"): return "wet", 0, False
    if n in ("tarmac", "slabs"): return "wet", 1 if n == "tarmac" else 0, False
    return "plain", .5, False
def first(m):
    if m.name.startswith("holo-"):
        h = re.search(r"[0-9a-f]{6}$", m.name); return tuple(kit.lin(h.group() if h else "ffd8f0"))[:3]
    b = m.node_tree.nodes.get("Principled BSDF"); return tuple(b.inputs["Base Color"].default_value)[:3] if b else (1, 1, 1)
# ---- One big mesh out of everything, with big faces cut up so that the light can change across them.
import bmesh
FINE = globals().get("FINE", 1.6)
dg = bpy.context.evaluated_depsgraph_get()
P, F, FM, UV, CH, SM = [], [], [], [], [], []; mats, kinds = [], []; start = 0
for o in list(scene.objects):
    if o.type not in ("MESH", "CURVE", "FONT"): continue
    e = o.evaluated_get(dg); me = bpy.data.meshes.new_from_object(e, depsgraph=dg)
    if not me.polygons: continue
    me.transform(o.matrix_world); mt = o.active_material or me.materials[0]
    if mt not in mats: mats.append(mt); kinds.append(kind_of(mt))
    kind = kinds[mats.index(mt)]
    b = bmesh.new(); b.from_mesh(me)
    c = sum((v.co for v in b.verts), Vector()) / len(b.verts); area = "" if PARTS else stretch(c.x, c.z, -c.y); far = area.startswith("far")
    if not kind[2]:
        fine = .7 if PARTS else .9 if kind[0] == "wet" else 9 if far else FINE if kind[0] != "metal" else 4
        for _ in range(8):
            long = [q for q in b.edges if q.calc_length() > fine * 1.5]
            if not long or len(b.faces) > 40000: break
            bmesh.ops.subdivide_edges(b, edges=long, cuts=1, use_grid_fill=True)
    bmesh.ops.triangulate(b, faces=b.faces); b.verts.index_update(); uv = b.loops.layers.uv.active; name = mt.name
    ad = name[3:] if name.startswith("ad-") else name[7:] if name.startswith("holo-dr") else name[5:] if name.startswith("holo-") else ""
    box = ad_place(ad) if ad in ADS else None; i = mats.index(mt)
    for v in b.verts: P.append(v.co[:])
    for f in b.faces:
        F.append([v.index + start for v in f.verts]); FM.append(i); SM.append(f.smooth); m = f.calc_center_median()
        CH.append(min(PARTS, key=lambda n: abs(PARTS[n] - c.x)) if PARTS else "holo" if kind[0] == "holo" else area if far else stretch(c.x, m.z, -m.y))
        for l in f.loops:
            q = l[uv].uv if uv else (0, 0); UV.append((box[0] + q[0] * box[2], box[1] + q[1] * box[3]) if box else (q[0], q[1]) if kind[0] != "holo" else (-1, -1))
    start += len(b.verts); b.free(); bpy.data.meshes.remove(me)
say(len(F), "triangles", {k: sum(1 for i in FM if kinds[i][0] == k) for k in {q[0] for q in kinds}})
me = bpy.data.meshes.new("all"); me.from_pydata(P, [], F); FM = np.array(FM)
# Nothing shines while it is baked: metal would come out black.
for m, k in zip(mats, kinds):
    b = m.node_tree.nodes.get("Principled BSDF")
    if b and k[0] == "metal": b.inputs["Metallic"].default_value = 0
    if k[0] in ("carpet", "grid"): [m.node_tree.links.remove(l) for l in list(b.inputs["Base Color"].links)]; b.inputs["Base Color"].default_value = (.8, .8, .8, 1)     # its pattern goes on in the game
    me.materials.append(m)
me.polygons.foreach_set("material_index", FM); me.polygons.foreach_set("use_smooth", SM); u = me.uv_layers.new(name="UVMap"); u.data.foreach_set("uv", np.array(UV, "f4").ravel())
paint = me.color_attributes.new("Col", "FLOAT_COLOR", "CORNER"); me.color_attributes.active_color = paint; me.update(); me.set_sharp_from_angle(angle=math.radians(40))
for o in list(scene.objects):
    if o.type in ("MESH", "CURVE", "FONT"): bpy.data.objects.remove(o)
o = bpy.data.objects.new("all", me); scene.collection.objects.link(o)
w = bpy.data.worlds.new("w"); scene.world = w; w.use_nodes = True; w.node_tree.nodes["Background"].inputs[0].default_value = (.035, .012, .08, 1); w.node_tree.nodes["Background"].inputs[1].default_value = 1.6
scene.render.engine = "CYCLES"; c = scene.cycles; c.samples = SAMPLES; c.use_adaptive_sampling = False; c.max_bounces = 3; c.diffuse_bounces = 2; c.glossy_bounces = 1; c.sample_clamp_indirect = 3; c.sample_clamp_direct = 20; c.use_light_tree = True; c.caustics_reflective = c.caustics_refractive = False
bpy.context.view_layer.objects.active = o; o.select_set(True)
scene.render.bake.target = "VERTEX_COLORS"; scene.render.bake.use_pass_direct = scene.render.bake.use_pass_indirect = scene.render.bake.use_pass_color = True
if SAMPLES > 0: bpy.ops.object.bake(type="DIFFUSE"); say("baked")
n = len(me.loops); col = np.empty(n * 4, "f4"); paint.data.foreach_get("color", col); col = col.reshape(-1, 4)
lm = np.repeat(FM, 3); vi = np.empty(n, "i4"); me.loops.foreach_get("vertex_index", vi); nor = np.empty(n * 3, "f4"); me.corner_normals.foreach_get("vector", nor); nor = nor.reshape(-1, 3)
# Take the speckle out: corners that share a place and a direction share their light, and then their neighbours' a bit.
pts = np.array(P, "f4")[vi]; key = np.round(np.concatenate([pts * 200, nor * 3, lm[:, None]], 1)).astype("i8"); _, inv = np.unique(key, axis=0, return_inverse=True); inv = inv.ravel()
v = col[:, :3].copy(); cnt = np.bincount(inv).astype("f4")
def mean(x, i, k): return np.stack([np.bincount(i, x[:, q], k) for q in range(3)], 1)
for r in range(3):
    s = mean(v, inv, len(cnt)) / cnt[:, None]; v = s[inv]
    if r < 2: t = v.reshape(-1, 3, 3).mean(1); v = .45 * v + .55 * np.repeat(t, 3, 0)
own = np.array([first(m) for m in mats], "f4")[lm]; keeps = np.array([k[2] for k in kinds])[lm]
if not SAMPLES: v = own * .1
KEPT = f"{DEST}/{NAME}-light.npy"      # samples -1: use the light worked out last time
# Corners don't come in the same order each time, and things move a bit, so it is found again by where it was.
where = np.concatenate([pts, nor * .3], 1)
if SAMPLES < 0:
    from mathutils.kdtree import KDTree
    kept = np.load(KEPT); at, which = np.unique(np.round(kept[:, :3] * 50).astype("i8"), axis=0, return_inverse=True); which = which.ravel(); by = [[] for _ in at]
    for i, w in enumerate(which): by[w].append(i)
    t = KDTree(len(at)); [t.insert(p / 50, i) for i, p in enumerate(at)]; t.balance(); seen = {}
    for i in range(n):
        k = tuple(where[i].round(2))
        if k not in seen: g = by[t.find(where[i, :3])[1]]; seen[k] = kept[g[int(np.argmin(((kept[g, 3:6] - where[i, 3:]) ** 2).sum(1)))], 6:]
        v[i] = seen[k]
elif SAMPLES: np.save(KEPT, np.concatenate([where, v], 1))
v = v * getattr(THE, "BRIGHT", 1)
glow = np.array([float(m.name.split("-")[2]) if m.name.startswith("candy-") else 0 for m in mats], "f4")[lm]; v = v + own * glow[:, None] * .3      # sweets shine a bit by themselves
out = np.sqrt(np.clip(v * 2, 0, 1)); out[keeps] = np.sqrt(np.clip(own[keeps], 0, 1)); alpha = np.array([k[1] for k in kinds], "f4")[lm]
say("light: middle", np.median(v[~keeps]).round(3), "top tenth", np.quantile(v[~keeps], .9).round(3), "top", np.quantile(v[~keeps], .999).round(3))
# ---- Cut it into stretches and save it.
CH = np.array(CH); K = sorted({k[0] for k in kinds}); looks = {k: bpy.data.materials.new("kind-" + k) for k in K}; fk = np.array([K.index(k[0]) for k in kinds])[FM]; F = np.array(F); UV = np.array(UV, "f4"); P = np.array(P, "f4"); SM = np.array(SM); made = []
for chunk in sorted(set(CH)):
    q = np.where(CH == chunk)[0]; used, back = np.unique(F[q].ravel(), return_inverse=True); m = bpy.data.meshes.new(chunk); m.from_pydata((P[used] - np.array([PARTS[chunk] if PARTS else 0, 0, 0], "f4")).tolist(), [], back.reshape(-1, 3).tolist()); ks = sorted(set(fk[q]))
    for k in ks: m.materials.append(looks[K[k]])
    m.polygons.foreach_set("material_index", np.array([ks.index(k) for k in fk[q]])); m.polygons.foreach_set("use_smooth", SM[q]); li = (q[:, None] * 3 + np.arange(3)).ravel()
    m.uv_layers.new(name="UVMap").data.foreach_set("uv", UV[li].ravel()); a = m.color_attributes.new("Col", "FLOAT_COLOR", "CORNER"); a.data.foreach_set("color", np.concatenate([out[li], alpha[li, None]], 1).ravel()); m.color_attributes.active_color = a; m.update()
    m.normals_split_custom_set(nor[li].tolist()); ob = bpy.data.objects.new(chunk, m); scene.collection.objects.link(ob); made.append(ob)
bpy.ops.object.select_all(action="DESELECT"); [ob.select_set(True) for ob in made]
bpy.ops.export_scene.gltf(filepath=f"{DEST}/{NAME}.glb", use_selection=True, export_vertex_color="ACTIVE", export_all_vertex_colors=False, export_active_vertex_color_when_no_material=True, export_texcoords=True, export_yup=True)
from PIL import Image
for k, p in PICTURES.items(): Image.open(p).convert("RGB").save(f"{DEST}/{NAME}-{k}.png")
if not PARTS: sheet_of_ads(DEST + "/ads.jpg")
for k in K:
    if k.startswith("wall") and any(m.name == "w" + k[4:] for m in mats):
        i = next(m for m in mats if m.name == "w" + k[4:]).node_tree.nodes; i = next(x.image for x in i if x.type == "TEX_IMAGE" and x.image.name.endswith("-lit")); i.filepath_raw = f"{DEST}/{k}.png"; i.file_format = "PNG"; i.save()
say("saved", os.path.getsize(f"{DEST}/{NAME}.glb") // 1000, "kB", len(made), "stretches")
