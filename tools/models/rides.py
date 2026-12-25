"""Makes what carries everyone from one underwater hole to the next: a manta ray, a taxi with
a claw, an escape pod, an airlock and the hole in the S.S. Mulligan.
Usage: python tools/models/rides.py courses   (needs bpy, see courses/README.md)

They are for courses/gadgets/underwater_ride.gd. Whatever goes somewhere has its nose at -z."""
import json, math, os, random, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from deep_kit import *

courses = sys.argv[1]; fresh(); q = random.Random(9)
WHITE, RED, YEL, BR, STEEL, DARK, RUB, ORANGE, WD = "f3efe4", "d43c2c", "f6c528", "d9a548", "8d99a3", "17303c", "22282c", "f07a24", "8f5128"
save = lambda m: m.save(courses, "ride")
def sharp(x): x = max(0, min(1, x)); return x * x * (3 - 2 * x)

# ---- The manta. How much a place flaps is its fourth number ------------------------------
m = Model("manta"); SPAN = 6.4
def front(s): return -2.7 + 3.3 * s ** 1.7 - .5 * math.exp(-((s - .16) / .07) ** 2)
def back(s): return 2.3 - 1.9 * s ** .7 + 1.4 * s ** 3
def wing(u, v, up):
    x = 2 * u - 1; s = abs(x) ** 1.15; a, b = front(s), max(front(s) + .02, back(s)); z = a + (b - a) * v
    thick = (.62 * (1 - s) ** 1.6 + .03) * math.sin(math.pi * min(1, v * 1.02) ** .62)
    return (SPAN * s * (1 if x > 0 else -1), thick * (1 if up else -.62) + .10 * s, z)
def top(p):
    s = abs(p[0]) / SPAN; n = noise.noise(Vector(p) * .9)
    if .10 < s < .44 and -1.7 + .9 * s + .25 * n < p[2] < -.75 + 1.4 * s + .3 * n: return "e6eef2"
    return "27365a" if n > .05 else "1f2b4a"
def belly(p):
    n = noise.noise(Vector(p) * 1.9 + Vector((3, 0, 0))); return "3a4668" if n > .42 or abs(p[0]) / SPAN > .86 else "f1f4f2"
flaps = lambda p: min(1, abs(p[0]) / SPAN) ** 1.7
m.surface(lambda u, v: wing(u, v, True), 72, 22, top, "plain", True, flaps); m.surface(lambda u, v: wing(u, v, False), 72, 22, belly, "plain", True, flaps)
for s in (-1, 1):       # the two horns that it steers its dinner with, its eyes and its gills
    m.tube(curve([(s * .95, .02, -2.6), (s * 1.12, -.05, -3.3), (s * .85, -.22, -3.9)], 10), lambda t: .24 * (1 - t) ** .6 + .06, "27365a", "plain", 12)
    m.ball((s * 1.34, .08, -2.55), .17, "f7f3df", "plain", (12, 8)); m.ball((s * 1.44, .10, -2.60), .10, "0c1020", "gloss", (10, 6))
    for k in range(5): m.tube(curve([(s * (.45 + .05 * k), -.42 + .02 * k, -1.2 + .32 * k), (s * (.95 - .05 * k), -.36 + .02 * k, -1.3 + .32 * k)], 4), .035, "56617f", "plain", 5)
m.tube(curve([(0, .05, 2.0), (0, .1, 4.2), (0, .02, 6.8)], 14), lambda t: .13 * (1 - t) + .012, "1f2b4a", "plain", 8); m.mesh([(0, .1, 1.7), (0, .62, 2.35), (0, .1, 2.5)], [(0, 1, 2)], "27365a", "plain")
save(m)

# ---- The taxi, and its claw ---------------------------------------------------------------
m = Model("taxi")
m.lathe([(0, 2.7), (.62, 2.62), (1.12, 2.1), (1.36, 1.2), (1.4, 0), (1.3, -1.1), (.92, -2.1), (.42, -2.7), (.2, -2.8)], YEL, "gloss", 36, (0, 0, 0), (-90, 0, 0), (1, 1, 1))
m.ball((0, .12, -1.72), (1.02, .92, 1.05), DARK, "glass", (24, 14)); m.lathe([(.98, -.07), (1.13, -.07), (1.13, .1), (.98, .1), (.98, -.07)], BR, "brass", 32, (0, .12, -1.86), (90, 0, 0), (1.0, 1, .94))
for z in (-.55, .55, 1.5):
    w = 1.385 if z < 1 else 1.24; m.lathe([(w, -.05), (w + .05, -.03), (w + .05, .03), (w, .05)], "d9a81c", "gloss", 36, (0, 0, z), (90, 0, 0))
for s in (-1, 1):
    for k in range(9): c = RUB if k % 2 else WHITE; m.box((s * 1.415, .33, -.98 + .245 * k), (.03, .12, .245), c, "gloss"); m.box((s * 1.415, .21, -.98 + .245 * k), (.03, .12, .245), WHITE if k % 2 else RUB, "gloss")
    for z in (-.25, 1.0): m.lathe([(.25, -.05), (.34, -.05), (.34, .09), (.25, .09), (.25, -.05)], BR, "brass", 20, (s * 1.32, -.28, z), (0, 0, -90 * s)); m.ball((s * 1.34, -.28, z), (.08, .26, .26), "ffe9b0", "glow", (12, 7))
    m.box((s * 1.25, 0, 2.25), (1.1, .09, .75), RED, "gloss", .04, (0, s * -16, 0)); m.lathe([(.0, -.28), (.24, -.2), (.3, .1), (.3, .16), (.24, .14)], BR, "brass", 18, (s * .92, -.92, -1.75), (90, 0, 0)); m.ball((s * .92, -.92, -1.9), (.24, .24, .1), "fff6cc", "glow", (14, 8))
for s in (-1, 1): m.box((0, s * .95, 2.3), (.09, .95, .75), RED, "gloss", .04)
m.lathe([(.62, 0), (.6, .75), (.66, .8), (.66, .9), (0, .92)], YEL, "gloss", 28, (0, 1.2, .15), size=(1, 1, 1.45)); m.lathe([(.67, .78), (.67, .9)], BR, "brass", 28, (0, 1.2, .15), size=(1, 1, 1.45))
m.box((0, 2.42, .1), (1.5, .5, .42), "fff0b8", "glow", .08)
for s in (-1, 1): m.words("TAXI", RUB, .42, "plain", (0, 2.42, .1 + s * .215), (0, 0 if s > 0 else 180, 0), .008)
m.tube(curve([(.3, 2.0, .75), (.3, 3.1, .75), (.3, 3.3, .62), (.3, 3.3, .35)], 10), .07, STEEL, "gloss", 10); m.ball((.3, 3.3, .32), (.09, .09, .04), DARK, "gloss", (10, 6))
m.lathe([(.5, 0), (.56, -.12), (.42, -.2), (.42, -.24)], STEEL, "gloss", 24, (0, -1.28, .1)); save(m)
m = Model("propeller")
for k in range(3):
    with m.at((0, 0, 0), (0, 0, 120 * k)): m.surface(lambda u, v: ((.24 * math.sin(math.pi * v) - .12) * (1.4 - u * .3) * 1.5, .1 + .72 * u, .14 * (v - .5) * 2), 8, 6, BR, "brass")
m.ball((0, 0, 0), (.16, .16, .24), BR, "brass", (12, 8)); save(m)
m = Model("claw")       # hangs from 0; its fingers turn on a ring .3 out and .42 down
m.lathe([(.05, 0), (.12, -.05), (.12, -.22), (.34, -.3), (.36, -.44), (.2, -.5), (0, -.5)], STEEL, "gloss", 24)
for k in range(3): a = TAU * k / 3; m.ball((.32 * math.cos(a), -.42, .32 * math.sin(a)), .085, BR, "brass", (10, 6))
save(m)
m = Model("finger"); m.tube(curve([(0, 0, 0), (.22, -.16, 0), (.30, -.42, 0), (.16, -.66, 0), (.02, -.72, 0)], 14), lambda t: .062 - .03 * t, STEEL, "gloss", 8); m.ball((.24, -.2, 0), .075, BR, "brass", (8, 6)); save(m)

# ---- The escape pod, whose floor is at 0 -----------------------------------------------------
m = Model("pod"); R = 1.45
m.lathe([(0, 0), (.9, 0), (1.22, .16), (R, .62), (R, 1.0)], ORANGE, "gloss", 40); m.lathe([(R, .74), (R + .05, .76), (R + .05, 1.0), (R, 1.02)], WHITE, "gloss", 40); m.lathe([(R - .08, 1.0), (R + .11, 1.0), (R + .11, 1.16), (R - .08, 1.16), (R - .08, 1.0)], BR, "brass", 40)
m.lathe([(R - .06, 1.0), (1.18, .34), (.9, .16), (0, .16)], "c9b688", "wood", 40)
for k in range(5):
    a = TAU * (k + .5) / 5; m.tube([(math.cos(a) * R * math.cos(b), 1.1 + 1.55 * math.sin(b), math.sin(a) * R * math.cos(b)) for b in [math.pi / 2 * .9 * j / 12 for j in range(13)]], .055, BR, "brass", 8); m.ball((math.cos(a) * (R + .11), 1.08, math.sin(a) * (R + .11)), .06, BR, "brass", (8, 6))
m.lathe([(.42, 2.56), (.46, 2.66), (.3, 2.82), (.12, 2.86), (.12, 3.0), (0, 3.0)], ORANGE, "gloss", 24); m.ring((0, 3.16, 0), .17, .045, [BR], "brass", (90, 0, 0), 20, 8)
for k, t in enumerate("EMERGENCY USE ONLY"):
    a = math.radians(-52 + 104 * k / 17); 
    if t != " ": m.words(t, RUB, .19, "plain", (math.sin(a) * (R + .055), .88, math.cos(a) * (R + .055)), (0, math.degrees(a), 0), .008)
for k in range(3):
    a = TAU * (k + .25) / 3; m.tube([(math.cos(a) * .95, .1, math.sin(a) * .95), (math.cos(a) * 1.35, -.32, math.sin(a) * 1.35)], .09, STEEL, "gloss", 8); m.lathe([(.26, 0), (.22, .08), (.08, .1)], RUB, "plain", 14, (math.cos(a) * 1.35, -.4, math.sin(a) * 1.35))
save(m)
m = Model("ring"); m.lathe([(1.72, .0), (1.72, .09), (1.62, .13), (1.54, .09), (1.54, -.4)], BR, "brass", 40)
for k in range(12): a = TAU * k / 12; m.ball((1.64 * math.cos(a), .12, 1.64 * math.sin(a)), .05, STEEL, "gloss", (8, 5))
save(m)

# ---- The airlock: a lid over the cup, its wheel, a post with two lamps and the way out ----------
m = Model("lid"); m.lathe([(.82, 0), (.86, .05), (.80, .13), (.55, .19), (0, .22)], RED, "gloss", 36); m.lathe([(.80, .13), (.86, .16), (.92, .1), (.92, .0)], BR, "brass", 36)
for k in range(8): a = TAU * k / 8; m.ball((.70 * math.cos(a), .16, .70 * math.sin(a)), .045, BR, "brass", (8, 5))
save(m)
m = Model("wheel"); m.lathe([(.07, 0), (.07, .22), (0, .24)], STEEL, "gloss", 12); m.ring((0, .19, 0), .36, .04, [BR], "brass", (0, 0, 0), 28, 8)
for k in range(4): a = TAU * k / 4; m.rod((0, .19, 0), (.36 * math.cos(a), .19, .36 * math.sin(a)), .028, BR, "brass", 6)
save(m)
m = Model("post"); m.lathe([(.26, 0), (.26, .06), (.1, .12), (.07, .2), (.07, 1.5)], BR, "brass", 20); m.box((0, 1.75, 0), (.5, .92, .3), "2f4a56", "gloss", .06)
for y in (1.97, 1.55): m.lathe([(.17, 0), (.21, 0), (.21, .1), (.17, .1), (.17, 0)], BR, "brass", 20, (0, y, .15), (90, 0, 0))
m.box((0, 2.42, 0), (1.34, .34, .07), WHITE, "gloss", .03); m.words("AIRLOCK", RUB, .24, "plain", (0, 2.42, .04), (0, 0, 0), .004); save(m)
m = Model("nozzle")     # comes out of the wall at +z and ends at 0
m.lathe([(.62, -.0), (.80, .0), (.80, .3), (.62, .42), (.56, .5), (.56, 2.2), (.7, 2.3), (.7, 2.6), (.56, 2.7), (.56, 5.0)], BR, "brass", 28, turn=(90, 0, 0)); m.lathe([(.62, 0), (.5, .05), (.48, 1.5), (0, 1.5)], "0a1216", "plain", 28, turn=(90, 0, 0))
for z in (.15, 2.45):
    for k in range(10): a = TAU * k / 10; r = .81 if z < 1 else .71; m.ball((r * math.cos(a), r * math.sin(a), z), .05, STEEL, "gloss", (6, 4))
save(m)

# ---- What the rock does to the ship: a hole that faces +z, 2.2 across --------------------------
m = Model("gash"); N = 22; rim = [Vector(((1.65 + (.55 if k % 2 else -.25) + q.uniform(-.2, .2)) * math.cos(TAU * k / N) * 1.25, (1.65 + (.55 if k % 2 else -.25) + q.uniform(-.2, .2)) * math.sin(TAU * k / N), 0)) for k in range(N)]
m.mesh([(0, 0, .16)] + [tuple(p + Vector((0, 0, .06))) for p in rim], [(0, 1 + k, 1 + (k + 1) % N) for k in range(N)], "05080c", "plain")
for k in range(N):      # plating, peeled back
    a, b = rim[k], rim[(k + 1) % N]; mid = (a + b) / 2; out = mid.normalized(); long = q.uniform(.4, 1.0)
    m.mesh([tuple(a), tuple(b), tuple(mid + out * long * .6 + Vector((0, 0, long * .9)))], [(0, 1, 2)], "1f3f70" if mid.y > -.6 else "f3efe4" if k % 3 else RED, "paint")
for k in range(9):
    a = TAU * k / 9 + q.uniform(-.3, .3); p = Vector((1.5 * math.cos(a), 1.1 * math.sin(a), .1)); w = Vector((math.cos(a), math.sin(a), q.uniform(.5, 1.4))).normalized(); m.box(tuple(p + w * .55), (.26, 1.7, .07), WD, "oldwood", 0, (math.degrees(math.atan2(w.z, abs(w.y) + .01)) * (1 if w.y > 0 else -1), 0, math.degrees(-w.x)))
save(m)
m = Model("plank"); m.mesh([(-.14, 0, -.8), (.14, 0, -.9), (.14, 0, .7), (.02, 0, .95), (-.14, 0, .75)] + [(-.14, .07, -.8), (.14, .07, -.9), (.14, .07, .7), (.02, .07, .95), (-.14, .07, .75)], [(0, 1, 2, 3, 4), (9, 8, 7, 6, 5)] + [(k, (k + 1) % 5, 5 + (k + 1) % 5, 5 + k) for k in range(5)], WD, "wood"); save(m)

# ---- The open top of the glass tube, 3 across, whose rim is at 0 ---------------------------------
m = Model("mouth"); m.lathe([(3.0, -1.4), (3.05, -1.0), (3.7, -.1), (3.85, 0), (3.75, .14), (3.5, .06), (2.94, -.9), (2.94, -1.4)], BR, "brass", 48)
for y in (-4.5, -8.0, -11.5): m.lathe([(2.95, y), (3.16, y), (3.16, y + .3), (2.95, y + .3), (2.95, y)], BR, "brass", 48)
for k in range(16): a = TAU * k / 16; m.ball((3.72 * math.cos(a), .12, 3.72 * math.sin(a)), .08, BR, "brass", (8, 5))
with m.at((0, .05, 3.8)):
    for s in (-1, 1): m.rod((s * .9, -.4, 0), (s * .9, 1.0, 0), .05, STEEL, "gloss", 8)
    m.box((0, .95, .05), (2.7, 1.0, .08), WHITE, "gloss", .04); m.words("NO DIVING", RED, .42, "plain", (0, 1.1, .1), (0, 0, 0), .004); m.words("(sinking is fine)", RUB, .22, "plain", (0, .68, .1), (0, 0, 0), .004)
save(m)

# ---- The deck of what is left of the ship, for far away ------------------------------------------
m = Model("deck"); road = {p["id"]: p for p in json.load(open(f"{courses}/underwater_1-ship.json"))["pieces"]}["deck"]["road"]
m.mesh([(s * (r[3] + 1.2), r[1] + .02, r[2]) for r in road for s in (-1, 1)], [(2 * i, 2 * i + 1, 2 * i + 3, 2 * i + 2) for i in range(len(road) - 1)], "c98e58", "wood"); save(m)
m = Model("paper"); m.box((0, 0, 0), (1.5, 1.05, .02), "fbf3d8", "plain"); m.box((0, 0, .012), (1.38, .93, .004), "b98a2c", "plain"); m.box((0, 0, .015), (1.33, .88, .004), "fbf3d8", "plain")
for t, y, s, c in (("CERTIFICATE", .24, .17, "7a1030"), ("OF ATTENDANCE", .07, .13, "7a1030"), ("was present throughout", -.12, .09, RUB)): m.words(t, c, s, "plain", (0, y, .02), (0, 0, 0), .002)
m.lathe([(0, .03), (.11, .03), (.12, 0)], RED, "gloss", 16, (.42, -.29, .012), (90, 0, 0)); save(m)

# ---- A stretch of the side of the trench, 34 high, for the pod to go down past. They fit on top of
# each other, so it is the same at the top and the bottom.
m = Model("cliff-face")
def face(u, v):
    x, y, r = 90 * (u - .5), -34 * v, 5.4; a = TAU * v; w = Vector((x * .09, r * math.cos(a), r * math.sin(a))); n = noise.noise(w * .55) * 3.4 + noise.noise(w * 1.3) * 1.7 + noise.noise(w * 3.1) * .7
    return (x + n * .4, y, -9.5 + n - .010 * (x if abs(x) > 12 else 12) ** 2 * (-1 if abs(x) > 12 else 0) * .35)
m.surface(face, 90, 34, "a8b4c8", "clay"); save(m)
