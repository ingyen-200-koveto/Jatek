"""Csigaszedő: small things the team takes along for a night, and the kettle at home, modelled in Blender
and exported to one GLB.

  blender -b --factory-startup --python tools/blender/aprosag.py -- assets/props/aprosag.glb [part ...]

  locsolo         the little watering can, its handle's top at the origin, the spout towards -z
  kolomp          a cowbell hanging from the origin by its strap
  termosz         Ilonka's flask with its cup on;  talp  a pair of studded soles tied together
  lada            the crate before the shop these stand on (its top is at y 0.30)
  bogracs         the tripod with the kettle over the fire place, bogracs_leves what is cooking in it,
  bogracs_tuz     the logs, bogracs_parazs the embers

Materials are named as in scripts/gear.gd; metres, y up.
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy  # noqa: E402
import numpy as np  # noqa: E402
import shed  # noqa: E402
from shapes import S, TAU, Geo, bake_ao, box, build, export, fbm, lathe, loft, mix, mul, rod, rot, smooth, spline, tris, tube, turned, unit, worn  # noqa: E402
from things import ry  # noqa: E402

ARGS = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
OUT = ARGS[0] if ARGS else "aprosag.glb"
ONLY = ARGS[1:]
RED = S(0.63, 0.13, 0.10)
CREAM = S(0.90, 0.84, 0.70)
GREEN = S(0.17, 0.38, 0.27)
IRON = S(0.23, 0.20, 0.18)
RUST = S(0.40, 0.22, 0.12)


def locsolo():
    """The same galvanised can as in the shed, a child's size, painted green once with a cream band."""
    g = Geo()
    n = lambda p, s: fbm((p[0], p[1], p[2]), 34, s)
    zinc = S(0.58, 0.61, 0.62)

    def coat(t, k, p):
        c = GREEN
        if 0.118 < p[1] < 0.1425:
            c = CREAM
        c = mul(c, 0.92 + 0.16 * n(p, 2))
        return worn(c, 0.30 + 0.55 * smooth(0.05, 0.0, p[1]) + 0.3 * smooth(0.2, 0.6, n(p, 5)))
    z = lambda t, k, p: mix(mul(zinc, 0.88 + 0.25 * n(p, 3)), S(0.36, 0.27, 0.18), 0.35 * smooth(0.1, 0.6, n(p, 9)))
    g.mat("painted_steel")
    lathe(g, [(0.0, 0.005), (0.090, 0.005), (0.094, 0.0), (0.096, 0.004), (0.094, 0.012), (0.092, 0.050), (0.095, 0.053), (0.092, 0.057), (0.0912, 0.090), (0.0908, 0.1165), (0.0907, 0.1185), (0.0903, 0.1420), (0.0902, 0.1440), (0.090, 0.150), (0.093, 0.154), (0.090, 0.158)], 40, coat, close=False)
    g.mat("steel")
    lathe(g, [(0.090, 0.158), (0.083, 0.156), (0.083, 0.050), (0.080, 0.010), (0.0, 0.009)], 40, z, close=False)
    lid = [(math.cos(a) * 0.091, 0.157, math.sin(a) * 0.091) for a in np.linspace(-math.pi / 2, math.pi / 2, 17)]
    g.mat("painted_steel")
    for f in (1, -1):
        dy = 0.0006 * f
        c = [g.vert((p[0], p[1] + dy, p[2]), coat(0, 0, p)) for p in lid]
        m = [g.vert((p[0] * 0.55, 0.171 + dy, p[2] * 0.90), coat(0, 0, p)) for p in lid]
        b = [g.vert((0.0, 0.173 - 0.008 * abs(p[2]) / 0.09 + dy, p[2] * 0.96), coat(0, 0, p)) for p in lid]
        for r0, r1 in ((c, m), (m, b)):
            for i in range(16):
                q = (r0[i], r1[i], r1[i + 1], r0[i + 1])
                g.face(q if f > 0 else q[::-1], [(0, 0), (0, 0.05), (0.02, 0.05), (0.02, 0)])
    P = spline([(0.086, 0.034, 0), (0.150, 0.066, 0), (0.222, 0.146, 0), (0.286, 0.232, 0)], 18)
    tube(g, P, np.linspace(0.022, 0.0105, 18), 14, lambda i, j, p: coat(j, 0, p))
    tip, d = np.array([0.286, 0.232, 0]), unit((0.075, 0.10, 0))
    rose = [(0, 0.0105), (0.30, 0.0120), (0.80, 0.0370), (0.86, 0.0395), (0.94, 0.0385), (1, 0.0300)]
    turned(g, tip - d * 0.010, tip + d * 0.046, rose, 24, lambda t, k, p: mix(mul(S(0.74, 0.55, 0.24), 0.8 + 0.3 * n(p, 4)), S(0.30, 0.22, 0.12), 0.4 * smooth(0.1, 0.6, n(p, 8))))
    g.mat("black")                          # the holes the water comes out of
    face = tip + d * 0.0468
    u, v = unit(np.cross(d, (0, 0, 1))), np.array([0, 0, 1.0])
    for r, k in ((0.0, 1), (0.010, 6), (0.020, 12), (0.029, 17)):
        for i in range(k):
            a = TAU * i / k + r * 40
            rod(g, face + u * r * math.cos(a) + v * r * math.sin(a) - d * 0.001, face + u * r * math.cos(a) + v * r * math.sin(a) + d * 0.0006 - d * 0.0035 * (r / 0.03) ** 2, 0.0016, 0.0016, 6, S(0.03, 0.03, 0.03), 0.0002)
    g.mat("steel")
    tube(g, [(0.098, 0.148, 0), (0.166, 0.156, 0), (0.216, 0.150, 0)], 0.0034, 7, zinc)
    H = spline([(0.074, 0.156, 0), (0.066, 0.216, 0), (0.0, 0.250, 0), (-0.074, 0.230, 0), (-0.128, 0.168, 0), (-0.136, 0.100, 0), (-0.100, 0.046, 0)], 40)
    tube(g, H, 0.0068, 10, lambda i, j, p: z(j, 0, p), ry=0.0052, up=(0, 0, 1))
    g.mat("cane")                           # wound where the hand goes
    for i in range(16):
        t = -0.036 + 0.0046 * i
        y = np.interp(t, sorted(q[0] for q in H[:26]), [q[1] for q in sorted(H[:26], key=lambda q: q[0])])
        tube(g, [(t, y + 0.0092 * math.cos(a), 0.0082 * math.sin(a)) for a in np.linspace(0, TAU, 12, endpoint=False)], 0.0024, 5, mul(S(0.70, 0.52, 0.30), 0.85 + 0.03 * (i % 5)), closed=True)
    g.move(rot((0, 1, 0), math.pi / 2), (0, -0.250, 0))
    return [build("locsolo", g)]


def bell(g, k=1.0, seed=1):
    """A cowbell bent out of one sheet of iron: flat, wider at the mouth, riveted down its sides."""
    s0 = len(g.v)

    def col(*a):
        p = a[-1]
        q = fbm(p, 70, seed)
        c = mix(IRON, S(0.52, 0.38, 0.17), 0.65 * smooth(-0.3, 0.45, fbm(p, 24, seed + 3)))      # it was brazed with brass
        return mix(mul(c, 0.85 + 0.4 * max(q, 0)), RUST, 0.55 * smooth(0.15, 0.6, fbm(p, 45, seed + 7)))

    def ringed(y, w, d, bulge=0.32):
        out = []
        for i in range(28):
            a = TAU * i / 28
            c, s = math.cos(a), math.sin(a)
            out.append((w * math.copysign(abs(c) ** (1 - bulge), c), y, d * math.copysign(abs(s) ** (1 - bulge * 0.6), s)))
        return out
    prof = [(-0.024, 0.0175, 0.0095), (-0.026, 0.0215, 0.0125), (-0.032, 0.0245, 0.0150), (-0.055, 0.0290, 0.0195), (-0.082, 0.0335, 0.0245), (-0.098, 0.0365, 0.0275), (-0.099, 0.0360, 0.0270), (-0.097, 0.0345, 0.0255), (-0.060, 0.0280, 0.0185), (-0.030, 0.0215, 0.0125)]
    g.mat("iron")
    loft(g, [ringed(*p) for p in prof], lambda p, i, j: col(p), True, (True, True))
    for sx in (-1, 1):                     # the lapped seams and their rivets
        box(g, (sx * 0.0290, -0.060, 0), (0.0032, 0.064, 0.013), 0.0008, rot((0, 0, 1), sx * 0.14), col)
        for y in (-0.040, -0.062, -0.084):
            x = sx * np.interp(-y, [0.032, 0.055, 0.082, 0.098], [0.0245, 0.0290, 0.0335, 0.0365])
            rod(g, (x - sx * 0.001, y, 0), (x + sx * 0.0042, y, 0), 0.0032, 0.0024, 8, col, 0.0008)
    tube(g, spline([(-0.012, -0.028, 0), (-0.013, -0.012, 0), (0, -0.004, 0), (0.013, -0.012, 0), (0.012, -0.028, 0)], 16), 0.0027, 8, IRON)
    rod(g, (0, -0.034, 0), (0.002, -0.094, 0.002), 0.0022, 0.0026, 7, IRON)
    lathe(g, [(0.0, -0.112), (0.006, -0.110), (0.0088, -0.103), (0.0062, -0.096), (0.0, -0.094)], 12, lambda t, i, p: col(p), at=(0.002, 0, 0.002), close=False)
    g.mat("leather")                       # the strap it hangs by, round the handle
    L = S(0.36, 0.20, 0.11)
    P = spline([(0.0, -0.016, 0.004), (0.0, -0.006, 0.0085), (0.0, 0.004, 0.0080), (0.0, 0.0085, 0.0), (0.0, 0.004, -0.0080), (0.0, -0.006, -0.0085), (0.0, -0.016, -0.004)], 22)
    tube(g, P, 0.0014, 8, lambda i, j, p: mul(L, 0.85 + 0.3 * fbm(p, 60, 2)), closed=True, ry=0.0078, up=(1, 0, 0), square=0.7)
    g.move(np.eye(3) * k, (0, 0, 0), s0)


def kolomp():
    g = Geo()
    bell(g)
    return [build("kolomp", g)]


def termosz():
    """The flask every Hungarian grandmother has: a tartan sleeve, a red cup for a lid, a carrying strap."""
    g = Geo()
    R = 0.046

    def tartan(t, k, p):
        u, v = (t / TAU * 6) % 1.0, (p[1] / 0.048) % 1.0
        c = np.array(S(0.10, 0.26, 0.20))
        for q in (u, v):
            if 0.10 < q < 0.42:
                c = c * 0.55 + np.array(S(0.60, 0.10, 0.09)) * 0.55
            if 0.60 < q < 0.655 or 0.74 < q < 0.77:
                c = c * 0.35 + np.array(S(0.92, 0.80, 0.42)) * 0.65
        return worn(tuple(c), 0.18 + 0.5 * smooth(0.25, 0.7, fbm(p, 40, 3)))
    g.mat("painted_steel")
    prof = [(R - 0.001, 0.012)] + [(R, y) for y in np.linspace(0.016, 0.214, 34)] + [(R - 0.001, 0.218)]
    lathe(g, prof, 72, tartan, close=False)
    g.mat("steel")
    s = lambda t, k, p: shed.steel(p, 4)
    lathe(g, [(0.0, 0.0), (0.040, 0.0), (0.0465, 0.002), (0.0475, 0.007), (0.0465, 0.013), (R - 0.002, 0.014)], 40, s, close=False)
    lathe(g, [(R - 0.002, 0.216), (0.0470, 0.217), (0.0470, 0.222), (0.0400, 0.232), (0.0330, 0.237), (0.0330, 0.246)], 40, s, close=False)
    g.mat("plastic")
    cup = lambda t, k, p: worn(RED, 0.10)
    lathe(g, [(0.0355, 0.240), (0.0400, 0.241), (0.0405, 0.245), (0.0390, 0.283), (0.0375, 0.290), (0.0330, 0.293), (0.0, 0.2935)], 40, cup, close=False)
    tube(g, spline([(0.038, 0.280, 0), (0.060, 0.276, 0), (0.062, 0.256, 0), (0.040, 0.250, 0)], 14), 0.0036, 8, lambda i, j, p: RED, ry=0.0062, up=(0, 0, 1))
    g.mat("leather")
    P = spline([(-0.046, 0.200, 0.004), (-0.064, 0.232, 0.010), (-0.060, 0.170, 0.050), (-0.052, 0.080, 0.048), (-0.052, 0.030, 0.010)], 26)
    tube(g, P, 0.0013, 6, lambda i, j, p: mul(S(0.38, 0.21, 0.11), 0.85 + 0.3 * fbm(p, 50, 2)), ry=0.0070, up=(0, 0, 1), square=0.7)
    return [build("termosz", g)]


def sole(g, sx, at, M):
    """An iron-studded overshoe sole of rubber with two straps."""
    s0 = len(g.v)
    half = spline([(0.0, 0, -0.120), (0.026, 0, -0.112), (0.041, 0, -0.082), (0.045, 0, -0.050), (0.037, 0, 0.0), (0.030, 0, 0.040), (0.034, 0, 0.080), (0.025, 0, 0.110), (0.0, 0, 0.119)], 26)
    out = [(x, z) for x, y, z in half] + [(-x, z) for x, y, z in half[-2:0:-1]]
    out = [(x + sx * 0.006 * math.cos(z * 18), z) for x, z in out]
    g.mat("rubber")
    loops = [[(x * k, y, z * k) for x, z in out] for y, k in ((0.0, 0.96), (0.002, 1.0), (0.011, 1.0), (0.013, 0.97))]
    loft(g, loops, lambda p, i, k: mul(S(0.085, 0.078, 0.070), 0.8 + 0.5 * fbm(p, 60, 3)), True, (True, True))
    g.mat("steel")
    for x, z in ((-0.020, -0.082), (0.020, -0.082), (-0.028, -0.045), (0.026, -0.045), (0.0, -0.062), (-0.018, 0.060), (0.018, 0.060), (-0.012, 0.092), (0.012, 0.092), (0.0, -0.020)):
        turned(g, (x, 0.0, z), (x, -0.013, z), [(0, 0.0062), (0.25, 0.0058), (0.35, 0.0036), (1, 0.0010)], 8, lambda t, k, p: shed.steel(p, 2))
    g.mat("leather")
    for z, w in ((-0.050, 0.043), (0.055, 0.032)):
        P = spline([(-w, 0.006, z), (-w * 0.92, 0.040, z + 0.004), (0, 0.062, z + 0.008), (w * 0.92, 0.040, z + 0.004), (w, 0.006, z)], 20)
        tube(g, P, 0.0014, 6, lambda i, j, p: mul(S(0.46, 0.27, 0.14), 0.85 + 0.3 * fbm(p, 50, 6)), ry=0.0085, up=(0, 0, 1), square=0.7)
    g.move(M, at, s0)


def talp():
    g = Geo()
    sole(g, -1, (-0.050, 0.013, 0.0), ry(0.12))
    sole(g, 1, (0.056, 0.040, 0.004), ry(-0.42) @ rot((0, 0, 1), 0.30))
    return [build("talp", g)]


def lada():
    """The fruit crate by the shop's door, a checked cloth over it: tonight's goods."""
    g = Geo()
    shed.crate(g, (0, 0, 0), (0.62, 0.285, 0.40), 5)
    crate = build("lada", g)
    g = Geo()
    g.mat("vaszon")
    n, m = 34, 24
    P = {}
    for i in range(n + 1):
        for j in range(m + 1):
            x, z = -0.442 + 0.884 * i / n, -0.24 + 0.624 * j / m
            over, front = max(0.0, abs(x) - 0.318), max(0.0, z - 0.208)
            y = 0.300 - over * 0.985 - front * 0.985
            px = math.copysign(min(abs(x), 0.318 + over * 0.12), x) + 0.006 * math.sin(z * 40) * (over > 0)
            pz = min(z, 0.208 + front * 0.12) + 0.009 * math.sin(x * 34) * min(1.0, front / 0.05)
            P[i, j] = np.array((px, y + 0.0015 * math.sin(x * 21 + z * 17), pz))
    for i in range(n):                     # every check has its own corners, or the colours would run together
        for j in range(m):
            q = [P[i, j], P[i, j + 1], P[i + 1, j + 1], P[i + 1, j]]
            c = [S(0.90, 0.87, 0.78), S(0.74, 0.40, 0.36), S(0.60, 0.09, 0.08)][i % 2 + j % 2]
            w = [(i * 0.026, j * 0.026), (i * 0.026, (j + 1) * 0.026), ((i + 1) * 0.026, (j + 1) * 0.026), ((i + 1) * 0.026, j * 0.026)]
            for f in (1, -1):
                idx = [g.vert(v + np.array((0, 0.0009 * f, 0.0005 * f)), (*mul(c, 0.94 + 0.1 * fbm(v, 9, 3))[:3], 0.94)) for v in q]
                g.face(idx if f > 0 else idx[::-1], w if f > 0 else w[::-1])
    cloth = build("abrosz", g, 180.0, weighted=False, recalc=False)
    # the checks do not share their corners, so the folds get their soft light from the whole cloth
    N = {}
    for i in range(n + 1):
        for j in range(m + 1):
            a = P[min(n, i + 1), j] - P[max(0, i - 1), j]
            b = P[i, min(m, j + 1)] - P[i, max(0, j - 1)]
            v = np.cross(b, a)
            N[i, j] = v / max(1e-9, np.linalg.norm(v))
    keys = list(P)
    where = np.array([P[k] for k in keys])
    me = cloth.data
    me.use_auto_smooth = True
    split = []
    for poly in me.polygons:
        # Blender's own axes: x right, y away, z up
        up = np.array((poly.normal.x, poly.normal.z, -poly.normal.y))
        for li in poly.loop_indices:
            c = me.vertices[me.loops[li].vertex_index].co
            k = keys[int(np.argmin(((where - np.array((c.x, c.z, -c.y))) ** 2).sum(1)))]
            v = N[k] * (1.0 if np.dot(N[k], up) >= 0.0 else -1.0)
            split.append((v[0], -v[2], v[1]))
    me.normals_split_custom_set(split)
    return [crate, cloth]


def bogracs():
    """Three poles tied at the top, a chain, and the black kettle everybody eats from."""
    g = Geo()
    top = np.array([0.0, 1.36, 0.0])
    bark = lambda i, j, p: mix(mul(S(0.42, 0.33, 0.24), 0.8 + 0.5 * fbm(p, 9, 3)), S(0.14, 0.12, 0.10), 0.75 * smooth(0.55, 0.15, p[1]) * smooth(0.6, 0.2, abs(p[0]) + abs(p[2])))
    for i in range(3):
        a = TAU * i / 3 + 0.5
        foot = np.array([math.cos(a) * 0.62, -0.05, math.sin(a) * 0.62])
        d = unit(top - foot)
        side = unit(np.cross(d, (0, 1, 0)))
        end = top + d * (0.15 + 0.03 * i) + side * 0.030
        g.mat("bark")
        P = [foot + (end - foot) * t + side * 0.012 * math.sin(t * 9 + i) for t in np.linspace(0, 1, 16)]
        tube(g, P, np.linspace(0.024, 0.017, 16), 10, bark, caps="flat")
    g.mat("burlap")
    for k in range(5):
        y = 1.352 + 0.011 * k
        tube(g, [(0.041 * math.cos(a) * (1 + 0.1 * math.sin(3 * a)), y + 0.004 * math.sin(2 * a + k), 0.041 * math.sin(a) * (1 + 0.1 * math.sin(3 * a))) for a in np.linspace(0, TAU, 20, endpoint=False)], 0.0058, 6, S(0.62, 0.50, 0.33), closed=True)
    g.mat("iron")
    y0, y1 = 0.775, 1.36
    n = 17
    for i in range(n):                    # chain links, each turned against the last
        y = y0 + (y1 - y0) * (i + 0.5) / n
        h = (y1 - y0) / n * 0.72
        P = [(0.0085 * math.cos(t) * (1 if i % 2 else 0), y + h * math.sin(t), 0.0085 * math.cos(t) * (0 if i % 2 else 1)) for t in np.linspace(0, TAU, 14, endpoint=False)]
        tube(g, P, 0.0026, 6, lambda a, b, p: mul(IRON, 0.8 + 0.5 * fbm(p, 60, 2)), closed=True)
    tube(g, spline([(0, 0.790, 0), (0, 0.772, 0.0), (0.008, 0.758, 0), (0.0, 0.746, 0), (-0.009, 0.756, 0)], 14), 0.0036, 7, IRON)
    P = spline([(0.166, 0.560, 0), (0.160, 0.640, 0), (0.090, 0.724, 0), (0.0, 0.748, 0), (-0.090, 0.724, 0), (-0.160, 0.640, 0), (-0.166, 0.560, 0)], 34)
    tube(g, P, 0.0046, 8, lambda i, j, p: mul(IRON, 0.8 + 0.5 * fbm(p, 60, 2)))
    for sx in (-1, 1):
        rod(g, (sx * 0.150, 0.560, 0), (sx * 0.178, 0.560, 0), 0.0072, 0.0072, 10, IRON, 0.001)
    g.mat("iron")
    soot = lambda t, k, p: mix(S(0.045, 0.042, 0.040), S(0.17, 0.14, 0.12), 0.5 * smooth(0.0, 0.6, fbm(p, 16, 4)))
    lathe(g, [(0.0, 0.360), (0.060, 0.363), (0.112, 0.384), (0.148, 0.424), (0.164, 0.476), (0.166, 0.520), (0.158, 0.566), (0.162, 0.576), (0.172, 0.579), (0.172, 0.583), (0.158, 0.581), (0.152, 0.566), (0.160, 0.520), (0.158, 0.478), (0.142, 0.428), (0.108, 0.390), (0.058, 0.369), (0.0, 0.366)], 56, soot, close=False)
    out = [build("bogracs", g)]

    g = Geo()                             # paprika potatoes: red gravy, potato, sausage, green pepper rings
    r = np.random.default_rng(4)
    g.mat("glaze")

    def gravy(p):
        q = fbm(p, 26, 2)
        return mix(S(0.55, 0.11, 0.035), S(0.80, 0.30, 0.06), 0.8 * smooth(0.0, 0.55, q))
    rings = [0.1575, 0.152, 0.143, 0.131, 0.117, 0.102, 0.086, 0.069, 0.051, 0.033, 0.016, 0.0]
    lathe(g, [(q, 0.5262 + 0.0012 * math.sin(q * 90)) for q in rings], 60, lambda t, k, p: gravy(p), close=False)
    laid = []
    for i in range(300):
        a, d = r.uniform(0, TAU), 0.137 * math.sqrt(r.uniform(0, 1))
        c = (math.cos(a) * d, 0.5262 + r.uniform(-0.009, 0.002), math.sin(a) * d)
        if any((c[0] - q[0]) ** 2 + (c[2] - q[2]) ** 2 < 0.031 ** 2 for q in laid):
            continue
        laid.append(c)
        M = rot(unit(r.normal(size=3) + np.array([0, 1.2, 0])), r.uniform(0, 3))
        k = r.uniform(0.016, 0.021)
        if len(laid) % 4 == 3:             # slices of sausage
            rod(g, np.array(c) - M @ np.array([0, 0.005, 0]), np.array(c) + M @ np.array([0, 0.005, 0]), 0.0155, 0.0155, 16, lambda *q: mix(S(0.50, 0.12, 0.07), S(0.78, 0.55, 0.42), 0.55 * smooth(0.25, 0.6, fbm(q[-1], 160, 3))), 0.0015)
        else:                              # potatoes, cut anyhow
            box(g, c, (k * 1.7, k * 1.2, k * 1.35), k * 0.16, M, lambda *q: mix(S(0.86, 0.60, 0.20), S(0.72, 0.24, 0.05), 0.30 + 0.5 * smooth(-0.2, 0.5, fbm(q[-1], 60, 5))))
    for i in range(7):
        a, d = r.uniform(0, TAU), r.uniform(0.02, 0.12)
        R = r.uniform(0.013, 0.019)
        c = np.array([math.cos(a) * d, 0.531, math.sin(a) * d])
        tube(g, [c + np.array([math.cos(t) * R * (1 + 0.12 * math.cos(3 * t)), 0.002 * math.sin(2 * t), math.sin(t) * R * (1 + 0.12 * math.cos(3 * t))]) for t in np.linspace(0, TAU, 20, endpoint=False)], 0.0019, 6, [S(0.24, 0.48, 0.12), S(0.74, 0.10, 0.05)][i % 2], closed=True, ry=0.0042)
    g.mat("wood")                         # grandad's ladle left in it
    P = spline([(0.050, 0.500, 0.030), (0.075, 0.545, 0.045), (0.125, 0.640, 0.074), (0.176, 0.735, 0.104)], 18)
    tube(g, P, np.interp(np.linspace(0, 1, 18), [0, 0.2, 0.8, 1], [0.013, 0.0072, 0.0075, 0.0095]), 9, lambda i, j, p: mix(S(0.60, 0.42, 0.24), S(0.62, 0.20, 0.08), 0.8 * smooth(0.60, 0.53, p[1])))
    out.append(build("bogracs_leves", g))

    g = Geo()                             # the fire place: a ring of stones, half-burnt logs
    g.mat("ko")
    for i in range(12):
        a = TAU * i / 12 + r.uniform(-0.08, 0.08)
        s0 = len(g.v)
        k = r.uniform(0.052, 0.072)
        M = rot(unit(r.normal(size=3)), r.uniform(0, 3)) @ np.diag([1.0, 0.78, 0.86])
        prof = [(math.sin(t) * k, -math.cos(t) * k) for t in np.linspace(0, math.pi, 9)]
        lathe(g, prof, 14, lambda t, q, p: mix(mul(S(0.50, 0.48, 0.45), 0.8 + 0.3 * fbm(p, 18, 3)), S(0.10, 0.09, 0.085), 0.6), close=False, rmod=lambda t, q, i=i: k * 0.14 * math.sin(2 * t + i) + k * 0.08 * math.sin(3 * t + 2 * i))
        g.move(M, (math.cos(a) * 0.315, 0.022, math.sin(a) * 0.315), s0)
    for i in range(6):
        a = TAU * i / 6 + 0.3
        A = np.array([math.cos(a) * 0.275, 0.035 + 0.014 * (i % 2), math.sin(a) * 0.275])
        B = np.array([math.cos(a + 0.25) * 0.045, 0.125 + 0.014 * (i % 3), math.sin(a + 0.25) * 0.045])
        g.mat("bark")
        P = [A + (B - A) * t + np.array([0, 0.004 * math.sin(7 * t + i), 0]) for t in np.linspace(0, 1, 12)]
        tube(g, P, [0.026 + 0.003 * math.sin(4 * t + i) - 0.007 * t for t in np.linspace(0, 1, 12)], 9, lambda k, j, p: mix(mul(S(0.36, 0.28, 0.20), 0.8 + 0.5 * fbm(p, 14, 3)), S(0.035, 0.032, 0.030), smooth(0.24, 0.13, math.hypot(p[0], p[2]))), caps="flat")
    out.append(build("bogracs_tuz", g))

    g = Geo()                             # embers glow by themselves
    g.mat("parazs")
    for i in range(60):
        a, d = r.uniform(0, TAU), 0.19 * math.sqrt(r.uniform(0, 1))
        k = r.uniform(0.010, 0.024)
        hot = smooth(0.20, 0.02, d) * r.uniform(0.4, 1.0)
        box(g, (math.cos(a) * d, 0.010 + 0.034 * (1 - d / 0.2) * r.uniform(0.3, 1.0), math.sin(a) * d), (k, k * 0.7, k * 0.85), k * 0.2, rot(unit(r.normal(size=3)), r.uniform(0, 3)), mix(S(0.35, 0.04, 0.01), S(1.0, 0.45, 0.10), hot))
    out.append(build("bogracs_parazs", g))
    return out


ALL = [locsolo, kolomp, termosz, talp, lada, bogracs]


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    done = []
    for fn in ALL:
        if ONLY and fn.__name__ not in ONLY:
            continue
        done += fn()
    for o in done:
        if o.name not in ("bogracs_parazs", "bogracs_leves"):
            bake_ao([o], 0.80, 20, 0.12 if o.name != "bogracs" else 0.25, 0.16)
        print("part %-16s %6d tris  %s" % (o.name, tris(o), [m.name for m in o.data.materials]))
    export(OUT, done)
    print("exported", OUT)


if __name__ == "__main__":
    main()
