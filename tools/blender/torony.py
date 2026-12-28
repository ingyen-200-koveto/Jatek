"""Snail Hollow's water tower, modelled in Blender and exported to one GLB.

  blender -b --factory-startup --python tools/blender/torony.py -- assets/props/torony.glb [part ...]

  viztorony          what always stands: four legs on their footings, struts and tie rods, the pipe up the middle,
                     the floor of the walk round the tank and the ladder in its cage (at the back, -z)
  viztorony_uj       the tank as the town had it mended: white, a red roof, the town's name (towards +z and -z), the
                     snail on its sides, a whole railing, the lamps on their arms
  viztorony_regi     the tank before that: rust, a patch, half of its railing hanging
  viztorony_lampak   the glass of the lamps and the red one on the very top: they glow
  locsolo            a sprinkler on its spike, its head apart:  locsolo_fej  (what turns, its nozzle towards +x)

Every part stands on the ground at y = 0. Materials are named as in scripts/gear.gd; the painted words come from
tools/jelek.py.
"""
import json
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy  # noqa: E402
import numpy as np  # noqa: E402
from epulet import Plane  # noqa: E402
from pics import sticker  # noqa: E402
from shapes import S, TAU, Geo, bake_ao, box, build, export, fbm, lathe, mix, mul, rod, rot, screw, smooth, spline, tris, tube, unit, worn  # noqa: E402
from shed import beam  # noqa: E402
from tanya import zinc  # noqa: E402

ARGS = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
OUT = ARGS[0] if ARGS else "torony.glb"
ONLY = ARGS[1:]
SIGNS = json.load(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "jelek.json")))

WHITE = S(0.84, 0.86, 0.83)
RED = S(0.60, 0.115, 0.085)
SILVER = S(0.58, 0.61, 0.61)
RUST = S(0.40, 0.185, 0.095)
DEEP = S(0.215, 0.105, 0.065)
CEMENT = S(0.60, 0.585, 0.545)
IRON = S(0.20, 0.17, 0.15)
FOOT, NECK = 2.05, 1.40                  # half the distance between the legs, on the ground and under the tank
LEG = 6.62                               # how high they go
R, LOW, HIGH = 1.76, 6.84, 9.42          # the tank's round wall
WALK, OUT_R = 6.72, 2.46                 # the walk round it: its floor and its edge
PEAK = 10.52
CORNERS = [(-1, -1), (1, -1), (1, 1), (-1, 1)]


def leg(sx, sz, y):
    h = FOOT + (NECK - FOOT) * y / LEG
    return np.array([sx * h, y, sz * h])


def silver(p, seed=0.0, rust=0.5):
    """Aluminium paint on steel, its rust coming through where water stands."""
    a = smooth(0.05, 0.55, fbm(p, 1.3, seed + 2) + 0.35 * fbm((p[0], p[1] * 0.4, p[2]), 7.0, seed))
    c = mul(SILVER, 0.92 + 0.14 * fbm(p, 5.0, seed + 5))
    c = mix(c, S(0.33, 0.24, 0.18), 0.55 * smooth(0.5, 0.0, p[1]))
    return worn(mix(c, mix(RUST, DEEP, 0.5 * smooth(0.0, 0.5, fbm(p, 11.0, seed + 7))), min(0.92, rust * 1.5 * a)), 0.06 + 0.05 * a)


def bolted(g, p, n, r, count, size=0.013, col=IRON):
    """Bolts in a ring round p, whose flange looks along n."""
    n = unit(n)
    a = unit(np.cross(n, (0.31, 0.2, 0.93)))
    b = np.cross(n, a)
    for i in range(count):
        t = TAU * i / count
        screw(g, np.asarray(p) + (a * math.cos(t) + b * math.sin(t)) * r, n, size, col)


def viztorony():
    g = Geo()
    # --- what it stands on
    for i, (sx, sz) in enumerate(CORNERS):
        q = leg(sx, sz, 0.0)
        box(g.mat("ko"), q + (0, 0.02, 0), (0.78, 0.52, 0.78), 0.030, None, lambda l, p, i=i: mix(mul(CEMENT, 0.84 + 0.26 * fbm(p, 3.2, i)), S(0.30, 0.34, 0.20), 0.60 * smooth(0.10, 0.55, fbm(p, 2.6, i + 4) + 0.8 * (0.12 - p[1]))))
        box(g.mat("painted_steel"), q + (0, 0.295, 0), (0.40, 0.034, 0.40), 0.004, None, lambda l, p, i=i: silver(p, i, 0.9))
        for a in (-1, 1):
            for b in (-1, 1):
                rod(g.mat("iron"), q + (a * 0.145, 0.30, b * 0.145), q + (a * 0.145, 0.365, b * 0.145), 0.014, None, 7, IRON)
        # the leg: a thick pipe, flanged where the struts meet it
        d = unit(leg(sx, sz, LEG) - leg(sx, sz, 0.3))
        P = [leg(sx, sz, y) for y in (0.30, 1.3, 2.25, 3.3, 4.45, 5.5, LEG)]
        tube(g.mat("painted_steel"), P, 0.088, 14, lambda k, j, p, i=i: silver(p, i * 1.7, 0.55), caps="flat")
        for y in (0.34, 2.25, 4.45, LEG - 0.10):
            c = leg(sx, sz, y)
            M = np.stack([unit(np.cross(d, (0, 0, 1))), d, unit(np.cross((1, 0, 0), d))], axis=1)
            lathe(g, [(0.086, -0.052), (0.132, -0.052), (0.132, -0.004), (0.132, 0.004), (0.132, 0.052), (0.086, 0.052)], 16, lambda t, k, p, i=i: mul(silver(p, i + 3, 0.8), 0.93), c, M, close=False)
            bolted(g.mat("iron"), c + d * 0.052, d, 0.110, 8)
    # --- struts and tie rods
    levels = (0.30, 2.25, 4.45, LEG - 0.10)
    for i in range(4):
        a, b = CORNERS[i], CORNERS[(i + 1) % 4]
        for y in levels[1:]:
            p, q = leg(*a, y), leg(*b, y)
            u = unit(q - p)
            tube(g.mat("painted_steel"), [p + u * 0.08, (p + q) / 2, q - u * 0.08], 0.042, 10, lambda k, j, p, i=i: silver(p, i * 2.3 + 9, 0.6), caps="flat")
        for k, (y0, y1) in enumerate(zip(levels, levels[1:])):
            for s in (0, 1):
                p, q = leg(*(a if s else b), y0 + 0.10), leg(*(b if s else a), y1 - 0.10)
                o = unit(np.cross(q - p, (0, 1, 0))) * (0.018 if s else -0.018)
                rod(g.mat("iron"), p + o, q + o, 0.0125, None, 7, lambda *a_: worn(mul(RUST, 0.8 + 0.3 * fbm(a_[-1], 4, i)), 0.2))
                m = p + (q - p) * 0.34 + o                 # the turnbuckle that tightens it
                w = unit(q - p)
                rod(g, m - w * 0.10, m + w * 0.10, 0.030, None, 6, worn(IRON, 0.2))
    # --- the pipe up its middle, the wheel that shuts it, the drain
    pipe = lambda t, k, p: silver(p, 21.0, 0.75)
    lathe(g.mat("ko"), [(0.0, 0.20), (0.50, 0.20), (0.535, 0.17), (0.545, -0.2)], 24, lambda t, k, p: mix(mul(CEMENT, 0.85 + 0.22 * fbm(p, 3, 6)), S(0.30, 0.34, 0.20), 0.5 * smooth(0.0, 0.5, fbm(p, 3, 8))), close=False)
    prof = [(0.26, 0.20), (0.26, 0.25), (0.175, 0.26)]
    for y in (1.62, 3.42, 5.20):
        prof += [(0.175, y - 0.05), (0.245, y - 0.05), (0.245, y + 0.05), (0.175, y + 0.05)]
    prof += [(0.175, 6.05)]
    lathe(g.mat("painted_steel"), prof, 20, pipe, close=False)
    for y in (0.25, 1.67, 3.47, 5.25):
        bolted(g.mat("iron"), (0, y, 0), (0, 1, 0), 0.215 if y > 1 else 0.225, 10)
    v = np.array([0.0, 0.92, 0.0])
    tube(g.mat("painted_steel"), [v, v + (0, 0, 0.34)], 0.070, 14, lambda i, j, p: silver(p, 23.0, 0.7), caps="flat")
    lathe(g, [(0.0, 0.0), (0.105, 0.0), (0.105, 0.030), (0.045, 0.045), (0.030, 0.10), (0.0, 0.10)], 14, lambda t, k, p: silver(p, 25.0, 0.8), v + (0, 0, 0.34), rot((1, 0, 0), math.pi / 2), close=False)
    ring = [v + (math.cos(t) * 0.150, math.sin(t) * 0.150, 0.455) for t in np.linspace(0, TAU, 28, endpoint=False)]
    red = lambda i, j, p: worn(mix(mul(RED, 0.95), RUST, 0.5 * smooth(0.0, 0.5, fbm(p, 9, 2))), 0.35)
    tube(g, ring, 0.0125, 8, red, closed=True)
    for k in range(5):
        t = TAU * k / 5 + 0.3
        tube(g, [v + (0, 0, 0.45), v + (math.cos(t) * 0.145, math.sin(t) * 0.145, 0.455)], 0.0085, 6, red, caps="flat")
    tube(g, spline([(0.10, 0.52, 0), (0.42, 0.52, 0), (0.62, 0.42, 0), (0.64, 0.10, 0)], 14), 0.034, 10, lambda i, j, p: silver(p, 27.0, 0.9), caps="flat")
    # --- the floor of the walk, on brackets
    n = 40
    for i in range(20):
        a = TAU * (i + 0.5) / 20
        d = np.array([math.sin(a), 0, math.cos(a)])
        tube(g.mat("painted_steel"), [d * (R - 0.02) + (0, WALK - 0.40, 0), d * (OUT_R - 0.05) + (0, WALK - 0.06, 0)], 0.022, 6, lambda k, j, p: silver(p, 31.0, 0.7), caps="flat")
        beam_ = [d * (R - 0.05) + (0, WALK - 0.052, 0), d * OUT_R + (0, WALK - 0.052, 0)]
        tube(g, beam_, 0.030, 4, lambda k, j, p: silver(p, 33.0, 0.7), caps="flat", ry=0.024, square=1.0)
    lathe(g, [(R - 0.03, WALK - 0.030), (OUT_R, WALK - 0.030), (OUT_R + 0.012, WALK - 0.060), (OUT_R + 0.012, WALK + 0.085), (OUT_R, WALK + 0.085), (OUT_R - 0.004, WALK), (R - 0.03, WALK)], n, lambda t, k, p: mul(silver(p, 35.0, 0.75), 0.92 if k in (0, 1) else 1.0))
    # a rib every hand's breadth, so that nobody slips
    for i in range(80):
        a = TAU * i / 80
        d = np.array([math.sin(a), 0, math.cos(a)])
        tube(g, [d * (R + 0.03) + (0, WALK + 0.004, 0), d * (OUT_R - 0.03) + (0, WALK + 0.004, 0)], 0.006, 4, lambda k, j, p: silver(p, 37.0, 0.9), caps="flat")
    # --- the ladder at the back, in its cage
    z0, z1 = -FOOT - 0.10, -OUT_R - 0.12
    at = lambda y, x=0.0, o=0.0: np.array([x, y, z0 + (z1 - z0) * smooth(0.0, 6.0, y) - o])
    for s in (-0.19, 0.19):
        tube(g.mat("painted_steel"), [at(y, s) for y in np.linspace(1.25, WALK + 0.72, 12)], 0.021, 7, lambda k, j, p, s=s: silver(p, 41.0 + s, 0.8), caps="flat")
    for i in range(20):
        y = 1.42 + i * 0.285
        tube(g, [at(y, -0.19), at(y, 0.19)], 0.0125, 6, lambda k, j, p, i=i: silver(p, 43.0 + i, 0.9), caps="flat")
    for i in range(6):
        y = 2.70 + i * 0.78
        hoop = [at(y) + (math.sin(t) * 0.34, 0, 0.02 - math.cos(t) * 0.40 - 0.18) for t in np.linspace(-2.35, 2.35, 17)]
        tube(g, hoop, 0.012, 6, lambda k, j, p, i=i: silver(p, 45.0 + i, 0.8), ry=0.020, up=(0, 1, 0), caps="flat")
    for t in (-1.5, -0.75, 0.0, 0.75, 1.5):
        tube(g, [at(y) + (math.sin(t) * 0.34, 0, 0.02 - math.cos(t) * 0.40 - 0.18) for y in np.linspace(2.68, 6.62, 8)], 0.009, 5, lambda k, j, p, t=t: silver(p, 47.0 + t, 0.8), caps="flat")
    for y in (1.70, 4.45):
        for s in (-0.19, 0.19):
            q = at(y, s)
            tube(g, [q, (q[0], y, -(FOOT + (NECK - FOOT) * y / LEG))], 0.013, 5, lambda k, j, p: silver(p, 49.0, 0.8), caps="flat")
    # --- a warning nobody it is meant for can read
    P = Plane((0.0, 1.46, FOOT + (NECK - FOOT) * 1.46 / LEG + 0.03), (1, 0, 0))
    for sx in (-1, 1):
        rod(g.mat("iron"), P(sx * 0.18, 0.12, 0.0), leg(sx, 1, 2.25) * (0.115, 1, 1) + (0, 0.0, 0.0), 0.0045, None, 5, IRON)
    box(g.mat("painted_steel"), P(0, 0, 0), (0.50, 0.205, 0.010), 0.003, None, lambda l, p: worn(mix(mul(S(0.86, 0.80, 0.60), 0.95 + 0.08 * fbm(p, 6, 1)), RUST, 0.75 * smooth(0.10, 0.02, 0.1025 - abs(l[1])) * smooth(-0.2, 0.5, fbm(p, 9, 2))), 0.15))
    painted(g, "ne_mass", P, 0, 0, 0.455, 0.0065)
    return [build("viztorony", g, 40.0)]


def sign(name):
    x, y, w, h = SIGNS[name]
    W, H = SIGNS["_"]
    return (x / W, 1 - (y + h) / H, (x + w) / W, 1 - y / H), w / h


def painted(g, name, P, x, y, w, d=0.0, mat="jelek"):
    r, k = sign(name)
    h = w / k
    g.mat(mat)
    s0 = len(g.f)
    sticker(g, lambda u, v: P(x + (u - 0.5) * w, y + (v - 0.5) * h, d), 1, 1, r)
    g.turn(s0, P.n)


def on_tank(g, name, a, y, w, d=0.006, mat="jelek"):
    """A piece painted on the round wall: a its middle (0 = +z), w its width along the wall."""
    r, k = sign(name)
    h = w / k
    rr = R + d
    g.mat(mat)
    for i in range(16):                          # in strips, each turned out for itself
        u0, u1 = i / 16, (i + 1) / 16
        t = a + ((u0 + u1) / 2 - 0.5) * w / rr
        s0 = len(g.f)

        def at(u, v):
            q = a + (u0 + (u1 - u0) * u - 0.5) * w / rr
            return (math.sin(q) * rr, y + (v - 0.5) * h, math.cos(q) * rr)
        sticker(g, at, 1, 2, (r[0] + (r[2] - r[0]) * u0, r[1], r[0] + (r[2] - r[0]) * u1, r[3]))
        g.turn(s0, (math.sin(t), 0, math.cos(t)))


def skin(new):
    """Colour of the tank's steel: fresh paint, or what thirty years have made of it."""
    def col(p, k=1.0):
        a = math.atan2(p[0], p[2])
        run = fbm((a * 5.5, p[1] * 0.22, 3.0), 1.0, 5)                          # what has run down it
        if new:
            c = mul(WHITE, k * (0.965 + 0.05 * fbm(p, 1.6, 4)))
            c = mix(c, S(0.62, 0.60, 0.52), 0.30 * smooth(0.10, 0.55, run) + 0.18 * smooth(LOW + 0.25, LOW, p[1]))
            return worn(c, 0.05 + 0.10 * smooth(0.2, 0.6, fbm(p, 7, 2)))
        r = smooth(-0.30, 0.38, 0.72 * run + 0.62 * fbm(p, 1.15, 8) + 0.22 * fbm(p, 6.0, 1) + 0.18 * smooth(HIGH, LOW, p[1]))
        c = mix(mul(S(0.66, 0.655, 0.60), 0.86 + 0.18 * fbm(p, 2.0, 4)), mix(RUST, DEEP, smooth(-0.1, 0.55, fbm(p, 3.0, 12))), r)
        return worn(mul(c, k), 0.05)
    return col


def tank(g, new):
    col = skin(new)
    seams = [LOW, LOW + 0.86, LOW + 1.72, HIGH]
    prof = [(0.17, 5.98), (0.30, 6.02), (0.75, 6.14), (1.20, 6.34), (1.53, 6.58), (R - 0.02, LOW - 0.02)]
    for i, y in enumerate(seams[:-1]):          # the plates of one ring lie over those of the next
        o = 0.006 * (i % 2)
        prof += [(R + o, y + (seams[i + 1] - y) * k / 6) for k in range(7)]
    uv = lambda t, k: (prof[min(k, len(prof) - 1)][1], t * R)
    lathe(g.mat("painted_steel"), prof, 84, lambda t, k, p: col(p, 0.80 if k < 5 else 1.0), uv=uv, close=False)
    # rivets along every seam
    plates = 9
    for i, y in enumerate(seams):
        for e in ((0.030,) if i == 0 else (-0.030,) if i == 3 else (-0.032, 0.032)):
            for j in range(84):
                a = TAU * (j + 0.5 * (e > 0)) / 84
                d = np.array([math.sin(a), 0, math.cos(a)])
                p = d * (R + 0.004) + (0, y + e, 0)
                rivet(g, p, d, 0.0135, mul(col(p), 0.92))
    for i in range(3):
        for j in range(plates):
            a = TAU * (j + 0.5 * (i % 2)) / plates + 0.18
            d = np.array([math.sin(a), 0, math.cos(a)])
            s = np.array([math.cos(a), 0, -math.sin(a)])
            box(g, d * (R + 0.006) + (0, (seams[i] + seams[i + 1]) / 2, 0), (0.105, seams[1] - seams[0] - 0.09, 0.008), 0.002, np.stack([s, (0, 1, 0), d], axis=1), lambda l, p: mul(col(p), 0.97))
            for k in range(9):
                for q in (-0.034, 0.034):
                    p = d * (R + 0.010) + s * q + (0, seams[i] + 0.085 + k * 0.0865, 0)
                    rivet(g, p, d, 0.0115, mul(col(p), 0.92))
    # --- its roof: twelve sheets to a cone, their seams standing up
    red = lambda p, k=1.0: worn(mul(RED, k * (0.94 + 0.10 * fbm(p, 2.2, 6))), 0.08 + 0.12 * smooth(0.2, 0.6, fbm(p, 6, 3))) if new else mul(col((p[0], LOW + 0.5, p[2])), 0.90 * k)
    E = R + 0.16
    lathe(g, [(R - 0.03, HIGH - 0.015), (E, HIGH - 0.035), (E + 0.010, HIGH - 0.030), (E + 0.010, HIGH + 0.040), (E - 0.02, HIGH + 0.055), (1.30, HIGH + 0.055 + (PEAK - HIGH - 0.055) * (E - 0.02 - 1.30) / (E - 0.02 - 0.16)), (0.70, HIGH + 0.055 + (PEAK - HIGH - 0.055) * (E - 0.02 - 0.70) / (E - 0.02 - 0.16)), (0.16, PEAK)], 48, lambda t, k, p: red(p, 0.55 if k == 0 else 1.0), close=False)
    for i in range(12):
        a = TAU * (i + 0.5) / 12
        d = np.array([math.sin(a), 0, math.cos(a)])
        tube(g, [d * (E - 0.01) + (0, HIGH + 0.066, 0), d * 0.17 + (0, PEAK + 0.010, 0)], 0.012, 5, lambda k, j, p: red(p, 1.06), caps="flat", ry=0.020)
    # the vent on its top and the rod with the lamp
    lathe(g, [(0.155, PEAK - 0.03), (0.155, PEAK + 0.15), (0.25, PEAK + 0.13), (0.26, PEAK + 0.15), (0.18, PEAK + 0.23), (0.05, PEAK + 0.275), (0.0, PEAK + 0.28)], 20, lambda t, k, p: red(p, 0.96), close=False)
    rod(g.mat("iron"), (0, PEAK + 0.25, 0), (0, PEAK + 0.62, 0), 0.016, None, 8, IRON)
    lathe(g.mat("painted_steel"), [(0.0, PEAK + 0.60), (0.052, PEAK + 0.60), (0.056, PEAK + 0.625), (0.052, PEAK + 0.645), (0.0, PEAK + 0.645)], 12, worn(IRON, 0.3), close=False)
    # a hatch in the roof, for whoever has to see how much there is in it
    a = -2.4
    d = np.array([math.sin(a), 0, math.cos(a)])
    fall = (PEAK - HIGH - 0.055) / (E - 0.02 - 0.16)
    up = unit(np.array([d[0] * fall, 1.0, d[2] * fall]))
    s = np.array([math.cos(a), 0, -math.sin(a)])
    c = d * 1.12 + (0, HIGH + 0.055 + fall * (E - 0.02 - 1.12), 0)
    box(g, c + up * 0.040, (0.46, 0.080, 0.46), 0.008, np.stack([s, up, np.cross(s, up)], axis=1), lambda l, p: red(p, 1.05 if l[1] > 0 else 0.8))
    tube(g.mat("iron"), [c + up * 0.08 + s * 0.07, c + up * 0.115 + s * 0.05, c + up * 0.115 - s * 0.05, c + up * 0.08 - s * 0.07], 0.007, 5, IRON, caps="flat")
    # the gauge: a painted ruler, its pointer goes down as the tank fills up
    a = 0.98
    d = np.array([math.sin(a), 0, math.cos(a)])
    P = Plane(d * (R + 0.050) + (0, LOW + 0.20, 0), np.cross((0, 1, 0), d))
    box(g.mat("fal"), P(0, 1.05, 0), (0.15, 2.10, 0.020), 0.003, np.stack([P.x, P.y, P.n], axis=1), lambda l, p: worn(mul(S(0.88, 0.86, 0.80), 0.95 + 0.06 * fbm(p, 4)) if new else mul(S(0.60, 0.55, 0.47), 0.9 + 0.2 * fbm(p, 4)), 0.10 if new else 0.55))
    for k in range(11):
        w = 0.10 if k % 5 == 0 else 0.055
        box(g.mat("painted_steel"), P(-0.065 + w / 2, 0.06 + k * 0.198, 0.0115), (w, 0.014, 0.002), 0.0, np.stack([P.x, P.y, P.n], axis=1), S(0.10, 0.10, 0.11))
    y = 0.50 if new else 1.86
    box(g, P(0.045, y, 0.022), (0.060, 0.075, 0.012), 0.002, np.stack([P.x, P.y, P.n], axis=1), worn(RED, 0.1))
    rod(g.mat("iron"), P(0.045, y, 0.022), P(0.045, 2.16, 0.022), 0.0035, None, 5, IRON)


def rivet(g, p, n, r, col):
    """Five faces and a cap: there are hundreds of them."""
    a = unit(np.cross(n, (0, 1, 0)))
    b = np.cross(n, a)
    s0 = len(g.f)
    V = [g.vert(p + (a * math.cos(t) + b * math.sin(t)) * r, col) for t in np.arange(5) * TAU / 5]
    c = g.vert(p + n * r * 0.62, col)
    for i in range(5):
        g.face((V[i], V[(i + 1) % 5], c), [(0, 0), (0.01, 0), (0.005, 0.01)])
    g.turn(s0, n)


def railing(g, new):
    """Posts and two rails round the walk, a gap where the ladder comes up."""
    tone = (lambda p, k=0.0: worn(mul(RED, 0.92 + 0.12 * fbm(p, 3, k)), 0.12)) if new else (lambda p, k=0.0: silver(p, 60.0 + k, 1.0))
    q = OUT_R - 0.02
    n = 24
    gap = math.pi
    pos = [gap + 0.16 + (TAU - 0.32) * i / n for i in range(n + 1)]
    at = lambda a, y, o=0.0: np.array([math.sin(a) * (q + o), WALK + y, math.cos(a) * (q + o)])
    gone = () if new else (15, 16)               # (one length of it hangs by a bolt)
    g.mat("painted_steel")
    for i, a in enumerate(pos):
        if i in gone:
            continue
        lean = 0.0 if new else 0.05 * math.sin(i * 2.1)
        tube(g, [at(a, 0.02), at(a, 0.66, lean)], 0.016, 7, lambda k, j, p, i=i: tone(p, i), caps="flat")
    spans = [(0, n)] if new else [(0, 14), (17, n)]
    for i0, i1 in spans:
        for y, r in ((0.34, 0.012), (0.67, 0.019)):
            m = (i1 - i0) * 2 + 1
            P = []
            for k in range(m):
                t = i0 + (i1 - i0) * k / (m - 1)
                a = gap + 0.16 + (TAU - 0.32) * t / n
                P.append(at(a, y, 0.0 if new else 0.05 * math.sin(t * 2.1) * y / 0.66))
            tube(g, P, r, 7, lambda k, j, p, y=y: tone(p, y), caps="round")
    if not new:
        a0 = gap + 0.16 + (TAU - 0.32) * 14 / n
        for y, r, drop in ((0.34, 0.012, 1.25), (0.67, 0.019, 1.05)):
            p = at(a0, y)
            tube(g, spline([p, at(a0 + 0.10, y - 0.10, 0.06), at(a0 + 0.24, y - 0.55 * drop, 0.16), at(a0 + 0.30, y - drop, 0.14)], 12), r, 7, lambda k, j, p_, y=y: tone(p_, y), caps="round")
        for i, y in ((15, -0.42),):
            a = a0 + 0.23
            tube(g, [at(a, y - 0.05, 0.10), at(a + 0.05, y + 0.55, 0.17)], 0.016, 7, lambda k, j, p: tone(p, 2.0), caps="flat")
    for s in (-1, 1):                            # the two one holds on to when one steps off the ladder
        a = gap + s * 0.16
        tube(g, spline([at(a, 0.67), at(a, 0.86, 0.02), at(a, 0.90, 0.14), at(a, 0.72, 0.18)], 10), 0.014, 7, lambda k, j, p: tone(p, 3.0), caps="round")


LAMPS = [(-0.42, 1), (0.42, 1), (math.pi - 0.42, 1), (math.pi + 0.42, 1)]      # where along the walk they stand


def lamp_at(a):
    """A lamp's middle and the way it looks: from an arm out over the railing, up at the letters."""
    d = np.array([math.sin(a), 0, math.cos(a)])
    p = d * (OUT_R + 0.62) + (0, WALK + 0.52, 0)
    return p, unit(np.array([math.sin(a) * R, LOW + 1.45, math.cos(a) * R]) - p), d


def viztorony_uj():
    g = Geo()
    tank(g, True)
    railing(g, True)
    for a in (0.0, math.pi):
        on_tank(g, "torony_a", a, 8.92, 1.98)
        on_tank(g, "torony_b", a, 8.25, 2.62)
        on_tank(g, "torony_al", a, 7.74, 2.80)
    for a in (-math.pi / 2, math.pi / 2):
        on_tank(g, "torony_csiga", a, 8.28, 2.40)
    for a, _ in LAMPS:
        p, n, d = lamp_at(a)
        tube(g.mat("painted_steel"), spline([d * OUT_R + (0, WALK + 0.05, 0), d * (OUT_R + 0.20) + (0, WALK - 0.02, 0), d * (OUT_R + 0.55) + (0, WALK + 0.10, 0), p - n * 0.10], 12), 0.016, 7, worn(IRON, 0.25), caps="flat")
        M = np.stack([unit(np.cross(n, (0.0, 1.0, 0.001))), n, unit(np.cross(unit(np.cross(n, (0.0, 1.0, 0.001))), n))], axis=1)
        lathe(g, [(0.0, -0.12), (0.045, -0.11), (0.060, -0.06), (0.125, 0.045), (0.130, 0.055), (0.118, 0.050), (0.055, -0.04), (0.0, -0.05)], 16, lambda t, k, p_: worn(S(0.12, 0.22, 0.17) if k < 5 else S(0.80, 0.80, 0.76), 0.12), p, M, close=False)
    return [build("viztorony_uj", g, 38.0)]


def viztorony_regi():
    g = Geo()
    tank(g, False)
    railing(g, False)
    for a in (0.0, math.pi):
        on_tank(g, "regi_a", a, 8.92, 1.98)
        on_tank(g, "regi_b", a, 8.25, 2.62)
    # a board where it leaked, and the wedge that was to hold for a week
    a = 0.62
    d = np.array([math.sin(a), 0, math.cos(a)])
    s = np.array([math.cos(a), 0, -math.sin(a)])
    for k, (y, t) in enumerate(((7.22, 0.10), (7.40, -0.06), (7.58, 0.03))):
        w = s * math.cos(t) + np.array([0, math.sin(t), 0])
        p = d * (R + 0.032) + (0, y, 0)
        beam(g.mat("beam"), p - w * 0.36, p + w * 0.36, 0.150, 0.030, np.cross(d, w), 5.0 + k, S(0.56, 0.44, 0.31), 3, 0.004)
        for q in (-0.30, 0.30):
            screw(g.mat("iron"), p + w * q + d * 0.016, d, 0.012, IRON)
    return [build("viztorony_regi", g, 38.0)]


def viztorony_lampak():
    """Only what glows: four panes towards the tank, the red glass on the top."""
    g = Geo()
    for a, _ in LAMPS:
        p, n, d = lamp_at(a)
        M = np.stack([unit(np.cross(n, (0.0, 1.0, 0.001))), n, unit(np.cross(unit(np.cross(n, (0.0, 1.0, 0.001))), n))], axis=1)
        lathe(g.mat("izzo"), [(0.0, 0.050), (0.075, 0.046), (0.112, 0.036)], 14, S(1.0, 0.90, 0.72), p, M, close=False)
    lathe(g.mat("jelzo"), [(0.046, PEAK + 0.645), (0.052, PEAK + 0.70), (0.044, PEAK + 0.765), (0.022, PEAK + 0.80), (0.0, PEAK + 0.805)], 14, S(1.0, 0.10, 0.06), close=False)
    return [build("viztorony_lampak", g, 60.0)]


def locsolo():
    """The sprinkler of every lawn and field: a spike, a riser with its hose, the brass head that knocks its way round."""
    g = Geo()
    brass = lambda t, k, p: worn(mul(S(0.74, 0.55, 0.24), 0.86 + 0.24 * fbm(p, 22, 2)), 0.1)
    rod(g.mat("painted_steel"), (0, -0.22, 0), (0, 0.34, 0), 0.011, None, 8, lambda *a: zinc(a[-1], 0.5, 3.0, 0.9))
    for s in (-1, 1):
        tube(g, spline([(0, 0.17, 0), (s * 0.05, 0.13, 0.02 * s), (s * 0.10, 0.0, 0.04 * s), (s * 0.115, -0.10, 0.05 * s)], 10), 0.007, 6, lambda i, j, p: zinc(p, 0.5, 5.0, 0.8), caps="flat")
    lathe(g.mat("rez"), [(0.0, 0.325), (0.020, 0.325), (0.022, 0.345), (0.022, 0.370), (0.014, 0.378), (0.0, 0.378)], 12, brass, close=False)
    tube(g, [(0, 0.10, 0), (0.0, 0.10, 0.045)], 0.013, 9, S(0.70, 0.52, 0.22), caps="flat")
    hose = spline([(0, 0.10, 0.045), (0.01, 0.085, 0.13), (0.06, 0.018, 0.26), (0.30, 0.014, 0.38), (0.62, 0.014, 0.30), (0.95, 0.012, 0.42), (1.30, -0.03, 0.40)], 40)
    tube(g.mat("rubber"), hose, 0.0135, 8, lambda i, j, p: mul(S(0.16, 0.36, 0.20), 0.9 + 0.2 * fbm(p, 6, 3)), caps="flat")
    h = Geo()                                    # its foot at the origin: it sits at y = 0.378
    lathe(h.mat("rez"), [(0.0, 0.0), (0.013, 0.0), (0.013, 0.012), (0.020, 0.018), (0.020, 0.034), (0.012, 0.042), (0.012, 0.050), (0.0, 0.052)], 12, brass, close=False)
    u = unit(np.array([1.0, 0.50, 0.0]))
    turned_ = [(0.0, 0.026, 0.0)] + [tuple(np.array([0, 0.026, 0]) + u * t) for t in (0.03, 0.062)]
    tube(h, turned_, [0.0125, 0.0105, 0.0070], 10, S(0.76, 0.57, 0.25), caps="flat")
    back = unit(np.array([-1.0, 0.35, 0.0]))
    tube(h, [(0, 0.026, 0), tuple(np.array([0, 0.026, 0]) + back * 0.035)], [0.010, 0.006], 8, S(0.70, 0.52, 0.23), caps="flat")
    # the arm that knocks against the jet, on its spring
    tube(h, spline([(-0.030, 0.062, 0.020), (0.0, 0.066, 0.016), (0.040, 0.066, 0.014), (0.070, 0.060, 0.006), (0.082, 0.060, -0.008)], 14), 0.0052, 6, S(0.66, 0.48, 0.20), ry=0.008, caps="round")
    box(h, (0.083, 0.058, -0.008), (0.006, 0.026, 0.024), 0.001, rot((0, 1, 0), 0.5), S(0.70, 0.52, 0.23))
    coil = [(math.cos(t) * 0.0105, 0.050 + 0.0165 * t / (4 * TAU), math.sin(t) * 0.0105) for t in np.linspace(0, 4 * TAU, 44)]
    tube(h.mat("steel"), coil, 0.0012, 4, S(0.62, 0.62, 0.60), caps="flat")
    rod(h.mat("rez"), (0, 0.050, 0), (0, 0.074, 0), 0.0040, None, 8, S(0.72, 0.54, 0.24))
    return [build("locsolo", g, 45.0), build("locsolo_fej", h, 45.0)]


ALL = [viztorony, viztorony_uj, viztorony_regi, viztorony_lampak, locsolo]


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    done = []
    for fn in ALL:
        if not ONLY or fn.__name__ in ONLY:
            done += fn()
    for o in done:
        if o.name != "viztorony_lampak":
            bake_ao([o], 0.85, 16, 0.02 if o.name.startswith("locsolo") else 0.45, 0.14)
    for o in done:
        print("part %-16s %6d tris  %s" % (o.name, tris(o), [m.name for m in o.data.materials]))
    export(OUT, done)
    print("exported", OUT)


if __name__ == "__main__":
    main()
