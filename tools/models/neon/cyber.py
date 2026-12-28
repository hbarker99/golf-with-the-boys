"""The cyberpunk layer over kit.py: screens with adverts, holograms, flying traffic, cables, pipes, rain and haze."""
from kit import *
ADS = os.path.expanduser("~/art/ads/"); WIDE_ADS = "kevin soup eyes sleep nan insure buy watch bank caddy".split(); TALL_ADS = "dentist oxygen mum triangle cheer".split(); FONTS_J = "/usr/share/fonts/opentype/ipafont-gothic/ipag.ttf"
def kanji(t, x, y, z, size, m, tube=.0, turn=0):
    """Tall signs in Japanese. One character under another."""
    if "ja" not in FONTS: FONTS["ja"] = [bpy.data.fonts.load(FONTS_J), 1.0]
    for i, q in enumerate(t): text(q, x, y - i * size * 1.08, z, size, m, "ja", deep=.01, turn=turn, tube=size * .022)
def ad_look(name, power=1.7): return picture("ad-" + name, ADS + name + ".png", power, .25)
def advert(name, x, y, z, w, turn=0, h=PINK, power=1.7, frame=True, light=True):
    """A lit screen on a wall, `w` metres across."""
    high = w * (9 / 16 if name in WIDE_ADS else 2)
    with at(x, y, z, turn):
        screen(0, 0, .16, w, high, ad_look(name, power)); a, b = w / 2 + .14, high / 2 + .14
        if frame:
            box(0, 0, 0, w + .5, high + .5, .28, plain("0a0816", .3, .4), .06); line([(-a, -b, .17), (a, -b, .17), (a, b, .17), (-a, b, .17)], .06, neon(h, 9), True)
            for k in (-.3, .3): box(k * w, high / 2 + .42, .5, .18, .12, 1.0, STEEL, .03); ball(k * w, high / 2 + .4, 1.0, .1, neon("fff4d0", 14))
        if light: panel(0, 0, 1.0, (0, 0, 9), w, high, 26 * w * high, h)
def ghostly(name, h=None, power=2.2, img=None):
    """A hologram: bright parts glow, dark parts aren't there."""
    m = bpy.data.materials.get("holo-" + name)
    if m: return m
    m = mat("holo-" + name); n, l, s = nodes(m); out = next(x for x in n if x.type == "OUTPUT_MATERIAL"); tr, em, mx = n.new("ShaderNodeBsdfTransparent"), n.new("ShaderNodeEmission"), n.new("ShaderNodeMixShader"); em.inputs[1].default_value = power
    g = n.new("ShaderNodeNewGeometry"); p = n.new("ShaderNodeSeparateXYZ"); l.new(g.outputs["Position"], p.inputs[0]); w = n.new("ShaderNodeMath"); w.operation = "SINE"; q = n.new("ShaderNodeMath"); q.operation = "MULTIPLY"; q.inputs[1].default_value = 22; l.new(p.outputs[2], q.inputs[0]); l.new(q.outputs[0], w.inputs[0])
    r = n.new("ShaderNodeMapRange"); r.inputs[1].default_value = -1; r.inputs[3].default_value, r.inputs[4].default_value = .16, .62; l.new(w.outputs[0], r.inputs[0])
    if img: t = n.new("ShaderNodeTexImage"); t.image = bpy.data.images.load(img); l.new(t.outputs[0], em.inputs[0]); fac = r.outputs[0]
    else:
        em.inputs[0].default_value = lin(h); f = n.new("ShaderNodeLayerWeight"); f.inputs[0].default_value = .35; k = n.new("ShaderNodeMath"); k.operation = "MULTIPLY_ADD"; k.inputs[1].default_value = .8; l.new(f.outputs["Facing"], k.inputs[0]); z = n.new("ShaderNodeMath"); z.operation = "MULTIPLY"; l.new(k.outputs[0], z.inputs[0]); l.new(r.outputs[0], z.inputs[1]); k.inputs[2].default_value = .55; fac = z.outputs[0]
    l.new(fac, mx.inputs[0]); l.new(tr.outputs[0], mx.inputs[1]); l.new(em.outputs[0], mx.inputs[2]); l.new(mx.outputs[0], out.inputs[0]); return m
def holo_ad(name, x, y, z, w, turn=0, power=2.4):
    high = w * (9 / 16 if name in WIDE_ADS else 2); screen(x, y, z, w, high, ghostly(name, img=ADS + name + ".png", power=power), turn)
def holo_koi(x, y, z, s=1, turn=0, h=ORG):
    """A fish, made of light, as long as a bus."""
    a, b = ghostly("koi" + h, h, 3.0), ghostly("koi-w", "fff0f8", 2.6)
    with at(x, y, z, turn, size=s):
        P = [(-4.2 + i * .5, .5 * math.sin(i * .42), .0 + .9 * math.sin(i * .36)) for i in range(18)]
        for i, (q, u, v) in enumerate(P): r = 1.25 * math.sin(math.pi * min(1, (i + 1.2) / 17.5) ** .62) + .1; ball(q, u, v, (.52, r, r * .72), a if i % 5 < 3 else b, None, 20)
        for k in (-1, 1): q, u, v = P[0]; sheet([(q, u, v), (q - 2.4, u + k * 1.8, v - .5), (q - 1.5, u + k * .2, v)], a); q, u, v = P[11]; sheet([(q, u - .4, v + k * .7), (q - 1.8, u - 1.2, v + k * 2.4), (q - .9, u - .6, v + k * .8)], b)
        q, u, v = P[8]; sheet([(q + .8, u + 1.0, v), (q - 1.4, u + 2.1, v), (q - 1.8, u + .9, v)], b); [ball(P[15][0] + .4, P[15][1] + .35, P[15][2] + k * .55, .16, neon("101020", .1)) for k in (-1, 1)]
def holo_golfer(x, y, z, s=1, turn=0, h=CYAN):
    """Forty metres tall and still can't putt."""
    m = ghostly("golfer" + h, h, 6.0); w = ghostly("golfer-w", "ffd0f0", 6.0)
    with at(x, y, z, turn, size=s):
        ball(0, 8.2, 0, (1.0, 1.15, 1.0), w, None, 28); ball(0, 9.0, .1, (1.15, .5, 1.15), m, None, 24); ball(0, 8.9, 1.1, (.8, .1, .7), m, None, 16); ball(0, 5.4, 0, (1.6, 2.1, 1.1), m, None, 28)
        for k in (-1, 1): line([(k * .7, 3.6, 0), (k * .95, 1.8, .2), (k * .9, .2, 0)], .5, m); ball(k * .95, .1, .3, (.45, .3, .8), w, None, 16); line([(k * 1.3, 6.6, .1), (k * 1.2, 5.0, 1.2), (.15 * k, 4.2, 1.7)], .34, m)
        line([(0, 4.6, 1.7), (.3, .3, 2.6)], .09, w); box(.75, .2, 2.6, 1.1, .3, .3, w)
def flyer(x, y, z, turn, h=ORG, sign=None, s=1.0, trail=9):
    """A taxi that has given up on roads."""
    with at(x, y, z, turn, size=s):
        prism([(-2.4, .3), (2.3, .25), (2.6, .55), (1.3, 1.0), (.4, 1.5), (-1.2, 1.55), (-2.5, 1.0)], 2.1, plain(h, .3, 0, 1), .16); prism([(1.15, 1.02), (.42, 1.44), (-1.1, 1.5), (-1.7, 1.2)], 2.14, plain("06060e", .05, 0, 1), .05)
        for k in (-1, 1):
            for q in (1.5, -1.6): cyl(k * 1.15, .3, q, .5, .26, plain("16142a", .3, .6), bevel=.05); cyl(k * 1.15, .14, q, .4, .1, neon(CYAN, 12))
            box(k * .7, .62, 2.5, .5, .14, .12, neon("fff6e0", 18)); box(k * .7, .8, -2.52, .5, .12, .1, neon(RED, 12)); line([(k * .7, .8, -2.6), (k * .7, .8, -2.6 - trail)], .035, neon(RED, 5))
        if sign: box(0, 1.85, -.3, 1.6, .42, .4, neon("ffe9a0", 2.2), .08); [text(sign, 0, 1.85, -.3 + k * .21, .36, plain("150a20", .5), deep=.01, turn=0 if k > 0 else 180) for k in (-1, 1)]
        lamp(0, -.4, 0, 40, CYAN, .5)
def lane(a, b, n, seed=0, s=1.0, spread=1.6):
    """A stream of far-off traffic in the air: white lights one way, red the other."""
    r = random.Random(seed); A, B = Vector(a), Vector(b); d = (B - A).normalized()
    for i in range(n):
        p = A.lerp(B, (i + r.random() * .8) / n) + Vector((r.uniform(-1, 1) * spread, r.uniform(-1, 1) * spread * .5, r.uniform(-1, 1) * spread)); q = p + d * r.uniform(1.4, 4) * s; line([tuple(p), tuple(q)], .16 * s, neon(("fff0d8", RED)[i % 2], 9)); ball(*p, .26 * s, neon(("fff0d8", RED)[i % 2], 14), None, 8)
def cables(a, b, n=5, sag=2.0, seed=0):
    r = random.Random(seed)
    for k in range(n):
        o = [r.uniform(-.8, .8) for _ in range(4)]; line([(a[0] + (b[0] - a[0]) * t, a[1] + o[0] + (b[1] + o[1] - a[1] - o[0]) * t - sag * (1 + k * .25) * 4 * t * (1 - t), a[2] + o[2] + (b[2] + o[3] - a[2] - o[2]) * t) for t in [i / 16 for i in range(17)]], r.uniform(.03, .07), BLACK)
def bridge(a, b, w=4, high=3.4, h=CYAN):
    """A covered walkway between two towers, lit from inside."""
    A, B = Vector(a), Vector(b); m = (A + B) / 2; l = (B - A).length; turn = math.degrees(math.atan2(-(b[2] - a[2]), b[0] - a[0]))
    with at(m.x, m.y, m.z, turn):
        box(0, 0, 0, l, .5, w, plain("15122a", .4, .4), .08); box(0, high, 0, l, .5, w, plain("15122a", .4, .4), .08); [box(0, high / 2, k * w * .47, l, high - .5, .05, neon(h, .22)) for k in (-1, 1)]
        for i in range(int(l / 2.2) + 1): [box(-l / 2 + i * 2.2, high / 2, k * w * .49, .16, high, .16, plain("15122a", .4, .4)) for k in (-1, 1)]
        for k in (-1, 1): line([(-l / 2, -.28, k * w * .5), (l / 2, -.28, k * w * .5)], .07, neon(h, 9))
def pipes(x, z, turn, w, high, seed=0):
    """Fat pipes and ducts up a wall."""
    r = random.Random(seed)
    with at(x, 0, z, turn):
        for i in range(max(2, int(w / 5))):
            q = r.uniform(-w / 2 + .6, w / 2 - .6); t = r.uniform(.14, .34); y0 = 4.8; y1 = r.uniform(high * .6, high); k = r.uniform(y0 + 3, y1 - 2); s = r.choice((-1, 1)) * r.uniform(.8, 2); m = plain(r.choice(("4a3a78", "2f4a78", "6a3a5a")), .35, .6)
            line([(q, y0, .45), (q, k, .45), (q + s, k + .8, .45), (q + s, y1, .45)], t, m); [cyl(q, y, .45, t * 1.35, .18, m) for y in (y0 + 1, k - .8)]
        for i in range(2): y = r.uniform(high * .4, high * .85); box(0, y, .2, w, .5, .5, plain("1a1632", .4, .4), .06); line([(-w / 2, y - .3, .4), (w / 2, y - .3, .4)], .05, neon(r.choice(ALL), 7))
def spire(x, z, w, top, h, seed=0):
    """What makes a block a megatower: lit ribs up its corners, narrower storeys on top and a mast with a red light."""
    r = random.Random(seed); a = w / 2 + .12
    for sx in (-1, 1):
        for sz in (-1, 1): line([(x + sx * a, 5, z + sz * a), (x + sx * a, top, z + sz * a)], .09, neon(h, 6))
    y = top
    for k in range(r.choice((1, 2, 3))): w *= r.uniform(.55, .75); hh = r.uniform(5, 13); box(x, y + hh / 2, z, w, hh, w, plain("1c1640", .4, .3), .1); [line([(x - w / 2, y + hh * q, z + w / 2 + .06), (x + w / 2, y + hh * q, z + w / 2 + .06)], .1, neon(h, 7)) for q in (.25, .5, .75, 1)]; [line([(x + s * w / 2, y + hh * q, z - w / 2), (x + s * w / 2, y + hh * q, z + w / 2)], .1, neon(h, 7)) for q in (.25, .5, .75, 1) for s in (-1, 1)]; y += hh
    cyl(x, y + 6, z, .16, 12, STEEL); ball(x, y + 12, z, .45, neon(RED, 16))
def rain(box_, n=1500, seed=2, slant=.12, long=(.5, 1.3), thick=.007):
    """Fine streaks, in one mesh."""
    r = random.Random(seed); (x0, x1), (y0, y1), (z0, z1) = box_; v, f = [], []
    for i in range(n):
        x, y, z, l = r.uniform(x0, x1), r.uniform(y0, y1), r.uniform(z0, z1), r.uniform(*long); k = len(v); t = thick * r.uniform(.6, 1.4)
        v += [(x - t, y, z), (x + t, y, z), (x + t + slant * l, y + l, z), (x - t + slant * l, y + l, z), (x, y, z - t), (x, y, z + t), (x + slant * l, y + l, z + t), (x + slant * l, y + l, z - t)]; f += [(k, k + 1, k + 2, k + 3), (k + 4, k + 5, k + 6, k + 7)]
    m = mat("rain"); q, l_, s = nodes(m)
    if len(q) < 3: out = next(e for e in q if e.type == "OUTPUT_MATERIAL"); mx, tr, em = q.new("ShaderNodeMixShader"), q.new("ShaderNodeBsdfTransparent"), q.new("ShaderNodeEmission"); em.inputs[0].default_value = lin("b8d0ff"); em.inputs[1].default_value = .9; mx.inputs[0].default_value = .32; l_.new(tr.outputs[0], mx.inputs[1]); l_.new(em.outputs[0], mx.inputs[2]); l_.new(mx.outputs[0], out.inputs[0])
    o = sheet(v, m, faces=f); o.visible_shadow = False; o.visible_diffuse = False
def haze(x, y, z, w, h, col, thick=.3, turn=0):
    """A soft bank of lit mist, brightest at its middle."""
    n_ = f"haze-{col}-{thick}"; m = bpy.data.materials.get(n_)
    if not m:
        m = mat(n_); n, l, s = nodes(m); out = next(e for e in n if e.type == "OUTPUT_MATERIAL"); c = n.new("ShaderNodeTexCoord"); mp = n.new("ShaderNodeMapping"); mp.inputs["Location"].default_value = (-1, -1, 0); mp.inputs["Scale"].default_value = (2, 2, 0); g = n.new("ShaderNodeTexGradient"); g.gradient_type = "SPHERICAL"; k = n.new("ShaderNodeMath"); k.operation = "MULTIPLY"; k.inputs[1].default_value = thick
        l.new(c.outputs["UV"], mp.inputs[0]); l.new(mp.outputs[0], g.inputs[0]); l.new(g.outputs[1], k.inputs[0]); tr, em, mx = n.new("ShaderNodeBsdfTransparent"), n.new("ShaderNodeEmission"), n.new("ShaderNodeMixShader"); em.inputs[0].default_value = lin(col); em.inputs[1].default_value = .8; l.new(k.outputs[0], mx.inputs[0]); l.new(tr.outputs[0], mx.inputs[1]); l.new(em.outputs[0], mx.inputs[2]); l.new(mx.outputs[0], out.inputs[0])
    with at(x, y, z, turn): o = sheet([(-w / 2, -h / 2, 0), (w / 2, -h / 2, 0), (w / 2, h / 2, 0), (-w / 2, h / 2, 0)], m, [(0, 0), (1, 0), (1, 1), (0, 1)])
    o.visible_shadow = o.visible_diffuse = o.visible_glossy = False
def drone(x, y, z, words=None, h=CYAN, turn=0):
    """Hovers about with a small advert, whether you like it or not."""
    with at(x, y, z, turn):
        ball(0, 0, 0, (.5, .26, .5), plain("20203a", .2, .5, 1)); ball(0, -.02, .42, .13, neon(RED, 12)); [(line([(0, .05, 0), (k * .95, .16, j * .95)], .05, STEEL), ring(k * .95, .2, j * .95, .42, .035, neon(h, 7))) for k in (-1, 1) for j in (-1, 1)]
        if words: screen(0, -1.25, 0, 2.7, 1.52, ghostly("dr" + words, img=ADS + words + ".png", power=3.0)); lamp(0, -1, 1, 18, h)
def umbrella_person(x, y, z, h, turn=0, lit=CYAN, high=1.1):
    """A townsperson with a visor and a glowing umbrella."""
    person(x, y, z, h, turn, high=high)
    with at(x, y, z, turn, size=high): line([(-.3, 1.58, .22), (0, 1.6, .33), (.3, 1.58, .22)], .055, neon(lit, 9)); line([(.42, .8, .1), (.42, 2.35, .1)], .03, STEEL); lathe([(0, .42), (.4, .36), (.8, .14), (.98, -.08)], ghostly("brolly" + lit, lit, 1.6), .3, 2.05, .05, 24); ring(.3, 1.97, .05, .98, .025, neon(lit, 6))
