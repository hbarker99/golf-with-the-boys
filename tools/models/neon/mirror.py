"""What a wet floor sees: both sides of a street as flat pictures, left over right. Usage: python mirror.py <picture script> <out.jpg> [samples]
Each covers z from -115 to 115 and y from -0.35 to 41, seen from the middle."""
import sys, os, types
HERE = os.path.dirname(os.path.abspath(__file__)); ART = HERE if os.path.exists(HERE + "/kit.py") else os.path.dirname(HERE) + "/concept/source"; sys.path[:0] = [ART, HERE]
SCRIPT, OUTPUT = sys.argv[1:3]; N = int(sys.argv[3]) if len(sys.argv) > 3 else 12; sys.argv = [SCRIPT, "game", "/tmp/none.png"]
import kit, cyber
cyber.rain = cyber.haze = lambda *a, **k: None
THE = __import__(SCRIPT); import bpy, math; from mathutils import Matrix; from PIL import Image
s = bpy.context.scene; w = bpy.data.worlds.new("w"); s.world = w; w.use_nodes = True; w.node_tree.nodes["Background"].inputs[0].default_value = (.09, .02, .16, 1); w.node_tree.nodes["Background"].inputs[1].default_value = .7
q = s.render; q.engine = "CYCLES"; q.resolution_x, q.resolution_y = 2048, 368; c = s.cycles; c.samples, c.use_denoising, c.max_bounces = N, True, 2; s.view_settings.view_transform = "Standard"
if hasattr(THE, "ROUND"):       # an open place: everything further than 35 m from there, all the way round, from level to straight up
    x, y, z = THE.ROUND; q.resolution_x, q.resolution_y = 2048, 512
    for o in s.objects:
        if o.type in ("MESH", "CURVE", "FONT"): p = o.matrix_world.translation; o.hide_render = math.hypot(p.x - x, p.y + z) < 35 and o.dimensions.length < 60
    cam = bpy.data.cameras.new("c"); cam.type = "PANO"; cam.clip_end = 3000; pano = cam if hasattr(cam, "panorama_type") else cam.cycles; pano.panorama_type = "EQUIRECTANGULAR"; pano.latitude_min, pano.latitude_max = 0, math.pi / 2; pano.longitude_min, pano.longitude_max = -math.pi, math.pi
    o = bpy.data.objects.new("c", cam); s.collection.objects.link(o); s.camera = o; o.matrix_world = Matrix.Translation((x, -z, y)) @ Matrix.Rotation(math.radians(90), 4, "X")
    q.filepath = "/tmp/mirror.png"; bpy.ops.render.render(write_still=True); Image.open(q.filepath).convert("RGB").save(OUTPUT, quality=88); sys.exit()
cam = bpy.data.cameras.new("c"); cam.type = "ORTHO"; cam.ortho_scale = 230; cam.clip_start, cam.clip_end = 8.6, 200; o = bpy.data.objects.new("c", cam); s.collection.objects.link(o); s.camera = o; made = []
for side in (-1, 1):
    o.matrix_world = Matrix.Translation((0, 0, 20.3)) @ Matrix.Rotation(math.radians(-90 * side), 4, "Z") @ Matrix.Rotation(math.radians(90), 4, "X"); q.filepath = f"/tmp/mirror{side}.png"; bpy.ops.render.render(write_still=True); made.append(Image.open(q.filepath).convert("RGB"))
sheet = Image.new("RGB", (2048, 736)); sheet.paste(made[0], (0, 0)); sheet.paste(made[1], (0, 368)); sheet.save(OUTPUT, quality=88)
