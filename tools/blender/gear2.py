"""Csigaszedő: the better gear further up the ladder, modelled in Blender and exported to one GLB.

  blender -b --factory-startup --python tools/blender/gear2.py -- assets/props/gear2.glb [part ...]

  fogo_*      the grabber: a long aluminium tube with a trigger in the grip and two rubber jaws in front
  halo_*      the sweep net: a flat-nosed hoop on an ash pole; its bag (halo_szak) hangs by the blend
              shapes x, y and z, each a bag's length along that axis
  gurito_*    the rolling picker: a cage of springy wires on a fork; gurito_kosar turns round its own x
  taska_test  the orchard bag: canvas on a steel hoop, worn on the chest
  kanna_*     the milk can on a pack frame, its lid on a chain
  kocsi2_*    balloon tyres for the hand wagon

Like in gear.py: containers stand on their bottom at the origin, tools have the middle of the grip at
the origin and reach out along -z.
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy  # noqa: E402
import numpy as np  # noqa: E402
from gear import STEEL, handle, iron, muddy, steel  # noqa: E402
from shapes import TAU, Geo, S, bake_ao, board, box, build, export, fbm, lathe, loft, mix, mul, rod, rot, screw, smooth, spline, tris, tube, turned, unit, worn  # noqa: E402

ARGS = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
OUT = ARGS[0] if ARGS else "gear2.glb"
ONLY = ARGS[1:]

ORANGE = S(0.88, 0.33, 0.06)
ALU = S(0.70, 0.71, 0.73)
RUBBER = S(0.075, 0.075, 0.08)


# ------------------------------------------------------------------ the grabber

GRAB = 0.835                            # from the grip to the pin of the jaws


def alu(p, seed=0.0):
    c = mul(ALU, 1 + 0.06 * fbm(p, 22, seed))
    return mix(c, S(0.42, 0.38, 0.32), 0.35 * smooth(0.25, 0.8, fbm(p, 17, seed + 5)))


def fogo():
    g = Geo().mat("rubber")
    # the grip: soft foam with a waist, swelling at both ends
    n = 30
    pts, rx, ry = [], [], []
    for i in range(n):
        q = i / (n - 1)
        z = 0.080 - 0.140 * q
        fat = 0.0150 + 0.0016 * math.cos(q * TAU) + 0.0010 * math.exp(-((q - 0.03) / 0.05) ** 2) + 0.0012 * math.exp(-((q - 0.97) / 0.05) ** 2)
        ridge = 0.0005 * math.cos(q * 26 * TAU / 2) * smooth(0.12, 0.2, q) * smooth(0.88, 0.8, q)
        pts.append((0, 0.0016 * math.sin(q * math.pi), z))
        rx.append(fat * 0.94 + ridge)
        ry.append(fat * 1.10 + ridge)
    tube(g, pts, rx, 18, lambda i, j, p: mix(RUBBER, S(0.27, 0.22, 0.17), 0.35 * smooth(0.0, 0.7, fbm(p, 30, 2))), ry=ry, up=(0, 1, 0), square=0.12)
    g.mat("plastic")

    def orange(p, seed=1.0):
        return mix(mul(ORANGE, 1 + 0.05 * fbm(p, 20, seed)), S(0.36, 0.26, 0.16), 0.30 * smooth(0.2, 0.8, fbm(p, 26, seed + 4)))
    # the butt with the eye for the cord, and the collar the trigger sits in
    turned(g, (0, 0, 0.098), (0, 0, 0.074), [(0, 0.0105), (0.12, 0.0148), (0.35, 0.0168), (0.8, 0.0170), (1, 0.0150)], 20, lambda t, k, p: orange(p))
    tube(g, [(0, math.sin(a) * 0.0082, 0.1035 + math.cos(a) * 0.0082) for a in np.linspace(0, TAU, 18, endpoint=False)], 0.0026, 7, lambda i, j, p: orange(p), closed=True)
    sec = [(0.0150, 0.0172), (0.0172, 0.0205), (0.0176, 0.0230), (0.0164, 0.0215), (0.0130, 0.0165), (0.0112, 0.0125)]
    zs = [-0.056, -0.061, -0.078, -0.098, -0.116, -0.122]
    tube(g, [(0, -0.0045 * math.sin(i / 5 * math.pi), z) for i, z in enumerate(zs)], [a for a, _ in sec], 20, lambda i, j, p: orange(p, 3.0), ry=[b for _, b in sec], up=(0, 1, 0), square=0.55)
    for sx in (-1, 1):
        for z, y in ((-0.074, 0.009), (-0.102, 0.006)):
            screw(g, (sx * 0.0168, y - 0.004, z), (sx, 0, 0), 0.0036, S(0.10, 0.10, 0.11))
    # the tube, a paper band with the maker's mark, and the wire that runs along under it
    g.mat("alu")
    rod(g, (0, 0, -0.112), (0, 0, -GRAB + 0.030), 0.0088, None, 16, lambda t, k, p: alu((p[0], p[1], t), 2), 0.001)
    g.mat("wire")
    tube(g, [(0, -0.0165, -0.116), (0, -0.0132, -0.15), (0, -0.0128, -0.45), (0, -0.0132, -0.78), (0, -0.0110, -0.808)], 0.0013, 6, S(0.60, 0.60, 0.62))
    g.mat("plastic")
    for z in (-0.30, -0.56):
        tube(g, [(0, -0.0018, z - 0.007), (0, -0.0018, z + 0.007)], 0.0108, 16, lambda i, j, p: orange(p, 6.0), ry=0.0138, up=(0, 1, 0), caps="flat")
    g.mat("card")
    turned(g, (0, 0, -0.158), (0, 0, -0.226), [(0, 0.00915), (0.02, 0.0093), (0.98, 0.0093), (1, 0.00915)], 16,
           lambda t, k, p: mix(S(0.93, 0.80, 0.22), S(0.45, 0.36, 0.20), 0.35 * smooth(0.0, 0.8, fbm((p[0], p[1], t * 0.4), 60, 3))))
    # the head the jaws are pinned into
    g.mat("plastic")
    tube(g, [(0, 0, -GRAB + 0.048), (0, 0, -GRAB + 0.040), (0, 0, -GRAB + 0.012), (0, 0, -GRAB + 0.002)], [0.0112, 0.0128, 0.0170, 0.0185], 16, lambda i, j, p: orange(p, 8.0),
         ry=[0.0112, 0.0128, 0.0130, 0.0126], up=(0, 1, 0), square=0.5)
    for sy in (-1, 1):
        box(g, (0, sy * 0.0098, -GRAB - 0.005), (0.036, 0.0046, 0.024), 0.0014, None, lambda l, p: orange(p, 9.0))
        for sx in (-1, 1):
            screw(g, (sx * 0.0095, sy * 0.0122, -GRAB - 0.003), (0, sy, 0), 0.0038, STEEL)
    # a loop of cord for the wrist
    g.mat("canvas")
    cord = spline([(0.001, 0.0, 0.1100), (0.013, -0.008, 0.133), (0.015, -0.030, 0.168), (0.002, -0.044, 0.186), (-0.012, -0.032, 0.170), (-0.012, -0.009, 0.134), (-0.001, 0.0, 0.1100)], 34)
    tube(g, cord, 0.0022, 6, lambda i, j, p: mul(S(0.12, 0.13, 0.16), 1.0 + 0.5 * ((i + j) % 2)))
    body = build("fogo_test", g)

    # one jaw: a sprung strip that bows out and comes back in to a rubber cup, on its pin at the origin
    j = Geo().mat("steel")
    line = spline([(0.0015, 0, 0.012), (0.004, 0, -0.004), (0.0165, 0, -0.030), (0.0225, 0, -0.056), (0.0195, 0, -0.082), (0.0125, 0, -0.100)], 26)
    tube(j, line, 0.0062, 8, lambda i, k, p: steel(p, 4), ry=0.0013, up=lambda i: (1, 0, 0.0001), square=0.8)
    j.mat("rubber")
    out = unit(np.array([-1.0, 0.0, -0.16]))
    c = np.array([0.0128, 0, -0.096])
    M = np.stack([unit(np.cross(out, (0, 1, 0))), out, np.array([0.0, 1.0, 0.0])], axis=1)
    if np.linalg.det(M) < 0:
        M[:, 0] *= -1
    cup = [(0.0, -0.0030), (0.0070, -0.0034), (0.0092, -0.0010), (0.0125, 0.0045), (0.0172, 0.0092), (0.0178, 0.0104), (0.0166, 0.0106), (0.0112, 0.0068), (0.0060, 0.0040), (0.0, 0.0034)]
    lathe(j, cup, 22, lambda t, k, p: mix(S(0.13, 0.13, 0.14), S(0.34, 0.27, 0.19), 0.45 * smooth(0.0, 0.7, fbm((p[0] + t * 0.01, p[1], p[2]), 60, 7)) * (1.0 if k > 3 else 0.5)), c, M, close=False)
    jaw = build("fogo_pofa", j)

    # the trigger, on its pin at the origin: it lies under the fingers and closes towards the grip (+y)
    k = Geo().mat("plastic")
    lev = spline([(0, 0.004, -0.010), (0, -0.0035, 0.004), (0, -0.0095, 0.030), (0, -0.0115, 0.064), (0, -0.0095, 0.096), (0, -0.0160, 0.112)], 26)
    tube(k, lev, np.interp(np.linspace(0, 1, 26), [0, 0.2, 0.8, 1], [0.0062, 0.0085, 0.0080, 0.0058]), 12, lambda i, q, p: orange(p, 12.0),
         ry=np.interp(np.linspace(0, 1, 26), [0, 0.2, 0.8, 1], [0.0066, 0.0050, 0.0042, 0.0034]), up=(0, 1, 0), square=0.45)
    lever = build("fogo_ravasz", k)
    return [body, jaw, lever]


# ------------------------------------------------------------------ the sweep net

HOOP = np.array([0.0, 0.0, -0.800])     # the middle of the hoop
HOOP_W, HOOP_L = 0.190, 0.165
BAG = 0.265


def hoop_at(t, k=1.0):
    """Round behind, straight in front, so that it runs flat along the ground."""
    c, s = math.cos(t), math.sin(t)
    x = math.copysign(abs(c) ** 0.72, c) * HOOP_W * k
    z = s * HOOP_L * k if s > 0 else -(abs(s) ** 0.60) * HOOP_L * 0.92 * k
    return np.array([x, 0.0, HOOP[2] + z])


def halo():
    g = Geo()
    handle(g, 0.092, -0.585, 0.0142, 0.0126, S(0.66, 0.50, 0.31), 14, S(0.10, 0.22, 0.42))
    g.mat("steel")
    turned(g, (0, 0, -0.545), (0, 0, -0.632), [(0, 0.0148), (0.05, 0.0154), (0.12, 0.0148), (0.62, 0.0142), (0.82, 0.0112), (1, 0.0070)], 16, lambda t, k, p: steel((p[0], p[1], t), 2))
    screw(g, (0, 0.0142, -0.570), (0, 1, 0), 0.0040, STEEL)
    screw(g, (0, 0.0138, -0.600), (0, 1, 0), 0.0040, STEEL)
    ring = [hoop_at(TAU * i / 72) for i in range(72)]
    g.mat("painted_steel")
    blue = S(0.13, 0.27, 0.47)

    def paint(i, j, p):
        front = smooth(HOOP[2] - 0.10, HOOP[2] - 0.15, p[2])      # the front edge has been through a lot of grass
        return worn(mul(blue, 1 + 0.1 * fbm(p, 16, 2)), 0.12 + 0.75 * front * (0.5 + 0.7 * fbm(p, 24, 5)) + 0.4 * smooth(0.25, 0.8, fbm(p, 20, 9)))
    tube(g, ring, 0.0048, 9, paint, closed=True)
    for sx in (-1, 1):                  # the two tails that run back into the ferrule
        tube(g, spline([(sx * 0.0035, 0, -0.606), (sx * 0.0045, 0, -0.622), tuple(hoop_at(TAU * 0.25 - sx * 0.10)), tuple(hoop_at(TAU * 0.25 - sx * 0.42))], 16), 0.0044, 8, paint)
    # the cord that binds the bag's hem to the hoop
    g.mat("canvas")
    pts = []
    turns = 46
    for i in range(turns * 7):
        t = TAU * i / (turns * 7)
        p = hoop_at(t)
        nx = unit(hoop_at(t + 0.02) - hoop_at(t - 0.02))
        side = np.cross(nx, (0, 1, 0))
        a = TAU * i / 7
        pts.append(p + side * math.cos(a) * 0.0066 + np.array([0, 1, 0]) * (math.sin(a) * 0.0066 - 0.0008))
    tube(g, pts, 0.0012, 4, lambda i, j, p: mul(S(0.72, 0.68, 0.56), 0.9 + 0.2 * fbm(p, 60, 1)), closed=True)
    body = build("halo_test", g)

    # the bag: diamonds of string between the hem and its puckered end. The basis lies in the hoop's plane.
    b = Geo().mat("canvas")
    string = S(0.80, 0.77, 0.65)
    n, m, depth = 30, 13, []

    def at(t, s):
        """Where the string is at angle t and s 0..1 down the bag: its flat place, how far down."""
        k = (1.0 - s ** 2.3) * 0.90 + 0.10
        return hoop_at(t, k * (0.985 if s > 0 else 0.975)), s ** 0.92
    lines = []
    for way in (-1, 1):
        for i in range(n):
            lines.append([(TAU * (i + 0.5 * way * j) / n, j / m) for j in range(m + 1)])
    for s in (0.0, 1.0):
        lines.append([(TAU * i / 40, s) for i in range(41)])
    for l in lines:
        q = [at(*a) for a in l]
        P = np.array([a for a, _ in q])
        D = np.array([d for _, d in q])
        # built hanging a little, so that no string runs over another one's face
        rows = tube(b, P + np.outer(D, (0, -0.02, 0)), 0.00125, 3, lambda i, j, p: mul(string, 0.92 + 0.18 * fbm(p, 40, 3)), caps="flat")
        for r, d in zip(rows, D):
            depth.extend([d] * len(r))
    # knots
    for way_i in range(n):
        for j in range(1, m):
            t, s = TAU * (way_i + 0.5 * j) / n, j / m
            p, d = at(t, s)
            v0 = len(b.v)
            box(b, p + np.array([0, -0.02 * d, 0]), (0.0038, 0.0034, 0.0038), 0.0010, None, mul(string, 0.85))
            depth.extend([d] * (len(b.v) - v0))
    ob = build("halo_szak", b, recalc=False, weighted=False)
    ob.shape_key_add(name="Basis", from_mix=False)
    d = np.array(depth)
    for name, ax in (("x", (1, 0, 0)), ("y", (0, 1, 0)), ("z", (0, 0, 1))):
        key = ob.shape_key_add(name=name, from_mix=False)
        for i, v in enumerate(b.v):
            q = np.array(v) + np.array(ax, float) * d[i] * BAG
            key.data[i].co = (q[0], -q[2], q[1])
        key.value = 0.0
    return [body, ob]


# ------------------------------------------------------------------ the rolling picker

AXLE = np.array([0.0, -0.012, -0.965])
CAGE_R, CAGE_L = 0.122, 0.172


def gurito():
    g = Geo()
    handle(g, 0.096, -0.745, 0.0152, 0.0132, S(0.60, 0.43, 0.26), 21, S(0.55, 0.10, 0.06))
    g.mat("painted_steel")
    red = S(0.62, 0.11, 0.07)

    def paint(p, w=0.4, seed=1.0):
        return worn(mul(red, 1 + 0.08 * fbm(p, 18, seed)), w * (0.5 + 0.8 * fbm(p, 22, seed + 2)))
    turned(g, (0, 0, -0.700), (0, 0, -0.792), [(0, 0.0158), (0.05, 0.0166), (0.12, 0.0158), (0.7, 0.0150), (1, 0.0132)], 18, lambda t, k, p: paint((p[0], p[1], t), 0.7))
    screw(g, (0, 0.0150, -0.725), (0, 1, 0), 0.0042, STEEL)
    screw(g, (0, 0.0146, -0.760), (0, 1, 0), 0.0042, STEEL)
    # the fork: one flat bar bent round the cage, bolted through the ferrule's shoe
    half = [(0.0, 0.004, -0.796), (0.055, 0.003, -0.799), (0.120, 0.001, -0.806), (0.172, -0.002, -0.824), (0.1965, -0.006, -0.862), (0.2005, -0.009, -0.915), (0.2005, AXLE[1], AXLE[2] - 0.016)]
    line = spline([(-x, y, z) for x, y, z in reversed(half[1:])] + half, 60)
    tube(g, line, 0.0100, 8, lambda i, j, p: paint(p, 0.55, 3.0), ry=0.0027, up=lambda i: unit(np.array([line[i][0], 0.0, line[i][2] + 0.90]) + np.array([0, 0, 0.0001])), square=0.85)
    box(g, (0, 0.002, -0.7915), (0.046, 0.026, 0.0075), 0.0016, None, lambda l, p: paint(p, 0.7, 5.0))
    g.mat("steel")
    for sx in (-1, 1):
        screw(g, (sx * 0.0145, 0.002, -0.7875), (0, 0, 1), 0.0046, STEEL)
        rod(g, (sx * 0.1940, AXLE[1], AXLE[2]), (sx * 0.2110, AXLE[1], AXLE[2]), 0.0078, None, 6, steel((sx, 0, 0)))
        rod(g, (sx * 0.2110, AXLE[1], AXLE[2]), (sx * 0.2165, AXLE[1], AXLE[2]), 0.0046, None, 10, steel((sx, 1, 0)))
    rod(g, (-0.196, AXLE[1], AXLE[2]), (0.196, AXLE[1], AXLE[2]), 0.0036, None, 8, STEEL)
    # a scraper bar along the back of the cage that lifts the shells out of the wires
    g.mat("wire")
    tube(g, spline([(-0.197, -0.007, -0.880), (-0.150, 0.004, -0.866), (0.0, 0.010, -0.862), (0.150, 0.004, -0.866), (0.197, -0.007, -0.880)], 26), 0.0024, 6, S(0.60, 0.60, 0.62))
    body = build("gurito_nyel", g)

    # the cage itself, its middle at the origin: springy wires bowed from one hub to the other
    c = Geo().mat("steel")
    X = np.array([[0, 1, 0], [1, 0, 0], [0, 0, -1]], float)
    n = 30
    for i in range(n):
        a = TAU * i / n
        d = np.array([0.0, math.cos(a), math.sin(a)])
        side = np.array([0.0, -math.sin(a), math.cos(a)])
        pts = []
        for s in np.linspace(-1, 1, 19):
            r = 0.026 + (CAGE_R - 0.026) * (1 - abs(s) ** 3.4) ** 0.62
            wob = 0.0013 * math.sin(s * 4.0 + i * 1.7)
            pts.append(d * r + side * wob + np.array([s * CAGE_L, 0, 0]))
        tube(c, pts, 0.00175, 5, lambda i_, j, p: mix(steel(p, 7), S(0.33, 0.27, 0.18), 0.35 * smooth(0.1, 0.6, fbm(p, 14, 4))), caps="flat")
    c.mat("plastic")
    for sx in (-1, 1):
        lathe(c, [(0.0, 0.0), (0.0290, 0.0), (0.0325, 0.0030), (0.0325, 0.0125), (0.0285, 0.0155), (0.0130, 0.0165), (0.0110, 0.0205), (0.0, 0.0205)], 28,
              lambda t, k, p: mix(mul(S(0.12, 0.12, 0.13), 1.0 + 0.1 * fbm(p, 30, 1)), S(0.32, 0.25, 0.17), 0.4 * smooth(0.0, 0.7, fbm((p[0], p[1], t), 30, 6))),
              (sx * (CAGE_L - 0.006), 0, 0), X if sx > 0 else X @ np.diag([1.0, -1.0, 1.0]), close=False)
    cage = build("gurito_kosar", c)
    return [body, cage]


# ------------------------------------------------------------------ the orchard bag

BAG_TOP = 0.375


def taska_ring(t, y):
    """Its outline at height y: flat against the chest (-z), sagging out in front, its corners round."""
    q = y / BAG_TOP
    a = 0.150 + 0.012 * math.sin(min(1.0, q) * math.pi) - 0.030 * smooth(0.18, 0.0, q)
    b = 0.082 + 0.040 * math.sin(max(0.0, min(1.0, q)) ** 0.75 * math.pi) - 0.028 * smooth(0.15, 0.0, q)
    c, s = math.cos(t), math.sin(t)
    x = math.copysign(abs(c) ** 0.70, c) * a
    z = (abs(s) ** 0.82) * b if s > 0 else -(abs(s) ** 0.62) * 0.074 * (1 - 0.25 * smooth(0.15, 0.0, q))
    return x, z


def taska():
    g = Geo().mat("canvas")
    cloth = S(0.55, 0.49, 0.33)
    N = 72

    def creased(t, y):
        x, z = taska_ring(t, y)
        q = y / BAG_TOP
        front = max(0.0, math.sin(t))
        w = 0.0032 * math.sin(9 * t + 14 * q + 1.3 * math.sin(5 * t)) * math.sin(math.pi * min(1.0, q * 1.02)) * (0.35 + 0.65 * front)
        w += 0.0030 * math.sin(3 * t + 31 * q) * smooth(0.55, 0.15, q) * front
        n = unit((x / 0.0225, 0, z / 0.0075))
        return np.array([x, y, z]) + n * w

    def dye(p, i, k):
        c = mul(cloth, 1 + 0.10 * fbm(p, 9, 3) + 0.05 * fbm(p, 40, 6))
        c = mix(c, S(0.30, 0.24, 0.15), 0.55 * smooth(0.10, 0.0, p[1]) * (0.6 + 0.6 * fbm(p, 14, 2)))
        return mix(c, S(0.36, 0.30, 0.19), 0.35 * smooth(0.1, 0.7, fbm(p, 7, 8)))
    ys = np.concatenate([[0.0, 0.004, 0.012, 0.024], np.linspace(0.042, BAG_TOP - 0.006, 17)])
    outer = [[creased(TAU * j / N, y) * np.array([1, 1, 1]) for j in range(N)] for y in ys]
    for k, f in ((0, 0.90), (1, 0.965), (2, 0.99)):
        outer[k] = [np.array([p[0] * f, p[1], p[2] * f]) for p in outer[k]]
    loft(g, outer, dye, caps=(True, False))
    inner = [[p + (np.array([0, p[1], 0.012]) - p) * 0.030 for p in l] for l in outer[3:]]
    loft(g, inner, lambda p, i, k: mul(dye(p, i, k), 0.72), caps=(True, False), flip=True)
    # the hoop in the hem, bound with leather where the straps pull
    g.mat("leather")
    lt = S(0.40, 0.24, 0.13)
    rim = [np.array([*[taska_ring(TAU * j / 80, BAG_TOP)[0]], BAG_TOP, taska_ring(TAU * j / 80, BAG_TOP)[1]]) for j in range(80)]
    tube(g, rim, 0.0068, 10, lambda i, j, p: worn(mul(lt, 1 + 0.12 * fbm(p, 24, 2)), 0.25 * smooth(0.0, 0.6, fbm(p, 30, 5))), closed=True, ry=0.0092, up=(0, 1, 0))
    for sx in (-1, 1):                  # leather ears with a ring, where a hand takes it when it is off
        for z in (-0.045,):
            a = np.array([sx * 0.156, BAG_TOP - 0.050, z])
            b = np.array([sx * 0.158, BAG_TOP + 0.012, z])
            board(g, a, b, 0.034, 0.0036, (0, 0, 1), lambda q, x, p: worn(mul(lt, 1 + 0.1 * fbm(p, 20, 4)), 0.2 + 0.3 * abs(x)), bev=0.0010)
    g.mat("steel")
    for sx in (-1, 1):
        for y in (BAG_TOP - 0.040, BAG_TOP - 0.014):
            screw(g, (sx * 0.1605, y, -0.045), (sx, 0, 0), 0.0050, S(0.62, 0.50, 0.28))
    # the bottom folds up in front and hangs on two cords: let them go, and it all runs out below
    g.mat("canvas")
    flap = []
    for i, y in enumerate(np.linspace(0.010, 0.158, 9)):
        q = i / 8
        row = []
        for j in range(25):
            t = math.pi / 2 + (j / 24 - 0.5) * 1.90 * (1 - 0.10 * q)
            p = creased(t, y)
            n = unit((p[0] / 0.0225, 0, max(0.02, p[2]) / 0.0075))
            row.append(p + n * (0.0045 + 0.0022 * math.sin(j * 0.8 + i) + 0.0030 * q))
        flap.append(row)
    loft(g, flap, lambda p, i, k: mul(dye(p, i, k), 0.93 if i < 8 else 0.7), closed=False)
    loft(g, [[p - np.array([0, 0, 0.0022]) for p in r] for r in flap], lambda p, i, k: mul(dye(p, i, k), 0.6), closed=False, flip=True)
    hem = [r + np.array([0, 0.0005, 0.0006]) for r in flap[-1]]
    tube(g, hem, 0.0042, 7, lambda i, j, p: mul(cloth, 0.86 + 0.1 * fbm(p, 30, 3)))
    rope = S(0.70, 0.62, 0.44)
    for sx in (-1, 1):
        j = 12 + sx * 8
        lo = np.array(flap[-1][j]) + np.array([0, -0.006, 0.0035])
        hi_t = math.pi / 2 - sx * 0.62
        top = creased(hi_t, BAG_TOP - 0.055) + np.array([0, 0, 0.0065])
        mid = (lo + top) / 2 + np.array([sx * 0.004, 0, 0.010])
        tube(g, spline([lo, mid, top], 18), 0.0030, 7, lambda i, q, p: mul(rope, 0.85 + 0.25 * ((i + q) % 2)))
        g.mat("steel")
        tube(g, [top + np.array([math.cos(a) * 0.0085, 0.006 + math.sin(a) * 0.0085, 0.0]) for a in np.linspace(0, TAU, 16, endpoint=False)], 0.0019, 6, S(0.62, 0.50, 0.28), closed=True)
        screw(g, lo + np.array([0, 0.0, 0.0015]), (0, 0, 1), 0.0062, S(0.62, 0.50, 0.28))
        g.mat("canvas")
    # a pocket for the pencil and the tally card
    g.mat("canvas")
    pk = []
    for y in np.linspace(0.198, 0.292, 6):
        pk.append([creased(t, y) + unit((creased(t, y)[0] / 0.0225, 0, creased(t, y)[2] / 0.0075)) * 0.0040 for t in np.linspace(math.pi / 2 + 0.46, math.pi / 2 - 0.46, 15)])
    loft(g, pk, lambda p, i, k: mul(dye(p, i, k), 1.06 if i < 5 else 0.75), closed=False)
    tube(g, [p + np.array([0, 0, 0.0006]) for p in pk[-1]], 0.0026, 6, mul(cloth, 0.8))
    for e in (0, -1):
        tube(g, [r[e] + np.array([0, 0, 0.0006]) for r in pk], 0.0017, 5, mul(cloth, 0.75))
    tube(g, [p + np.array([0, 0, 0.0004]) for p in pk[0]], 0.0017, 5, mul(cloth, 0.75))
    g.mat("wood")
    c = creased(math.pi / 2 - 0.22, 0.27)
    rod(g, c + np.array([0, -0.03, 0.0035]), c + np.array([0.006, 0.056, 0.0050]), 0.0031, None, 6, S(0.82, 0.60, 0.16))
    return [build("taska_test", g, smooth_angle=60.0)]


STRAP_TOP = BAG_TOP + 0.205             # how high over the bag's bottom its straps lie on a hook


def taska_szij():
    """The bag's two shoulder straps when it hangs on a hook: up from the ears, over the hook, down again."""
    g = Geo()
    web = S(0.47, 0.41, 0.27)
    lt = S(0.40, 0.24, 0.13)
    brass = S(0.62, 0.50, 0.28)
    for k, (dz, wring, slack) in enumerate(((-0.017, 0.95, 0.0), (0.019, -0.80, 0.010))):
        foot = np.array([0.1580, BAG_TOP + 0.014, -0.045])
        top = np.array([0.0, STRAP_TOP, -0.045 + dz])
        half = []
        for s in np.linspace(0.0, 1.0, 15):          # from the ear up to where it bends over the hook
            p = foot + (top + np.array([0.0105, -0.0060, 0]) - foot) * s
            p = p + np.array([0.012, 0.010, 0]) * slack * 60 * math.sin(math.pi * s) * 0.25 + np.array([0, 0, 0.006 * math.sin(math.pi * s) * (1 if k else -1)])
            half.append((p, wring * math.sin(math.pi * min(1.0, s * 1.12)) ** 2))
        bend = [(top + np.array([math.cos(a) * 0.0105, -0.0060 + math.sin(a) * 0.0060, 0]), 0.0) for a in np.linspace(0.35, math.pi - 0.35, 5)]
        line = half + bend + [(np.array([-p[0], p[1], p[2]]), -w) for p, w in reversed(half)]
        P = [p for p, _ in line]
        T = [unit(P[min(i + 1, len(P) - 1)] - P[max(i - 1, 0)]) for i in range(len(P))]
        up = []
        for t, (_, w) in zip(T, line):                # the way the band faces: along the hook at the top, wrung on the way
            side = np.array([0.0, 0.0, 1.0])
            nrm = np.cross(t, side)
            up.append(unit(nrm * math.cos(w) + side * math.sin(w)))
        g.mat("canvas")

        def weave(i, j, p, k=k):
            c = mul(web, 1 + 0.10 * fbm(p, 30, 3 + k) + 0.06 * (1 if (i + j) % 2 else -1))
            return mix(c, S(0.27, 0.22, 0.14), 0.4 * smooth(0.0, 0.7, fbm(p, 16, 6 + k)))
        tube(g, P, 0.0150, 10, weave, ry=0.0016, up=lambda i, up=up: up[i], square=0.88, caps="flat")
        # a brass slide on one side, and the leather end that is sewn round the ear's ring
        i = 6 if k else len(P) - 8
        t, n = T[i], up[i]
        b = unit(np.cross(n, t))
        g.mat("steel")
        q = [P[i] + b * sx * 0.0185 + t * st * 0.0115 for sx, st in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
        tube(g, q, 0.0019, 6, brass, closed=True)
        rod(g, P[i] - b * 0.0185 + n * 0.0024, P[i] + b * 0.0185 + n * 0.0024, 0.0016, None, 6, brass)
        g.mat("leather")
        for e, d in ((0, 1), (len(P) - 1, -1)):
            ends = [P[e] - T[e] * d * 0.004, P[e] + T[e] * d * 0.012, P[e] + T[e] * d * 0.030]
            tube(g, ends, 0.0162, 10, lambda i_, j, p: worn(mul(lt, 1 + 0.12 * fbm(p, 24, 8)), 0.25), ry=0.0029, up=up[e], square=0.88, caps="flat")
    g.mat("steel")
    for sx in (-1, 1):
        c = np.array([sx * 0.1580, BAG_TOP + 0.0135, -0.045])
        tube(g, [c + np.array([math.cos(a) * 0.0065, math.sin(a) * 0.0065, 0]) for a in np.linspace(0, TAU, 16, endpoint=False)], 0.0017, 6, brass, closed=True)
    return [build("taska_szij", g, smooth_angle=60.0)]


# ------------------------------------------------------------------ the milk can

CAN_Z = 0.075


def kanna_r(y):
    return float(np.interp(y, [0.0, 0.02, 0.30, 0.345, 0.385, 0.420, 0.445, 0.470], [0.138, 0.141, 0.143, 0.140, 0.118, 0.092, 0.084, 0.084]))


def kanna():
    g = Geo().mat("painted_steel")
    tin = S(0.60, 0.62, 0.63)
    red = S(0.60, 0.13, 0.08)

    def dent(t, k):
        y = out[k][1] if k < len(out) else 0.0
        if k >= half:
            return 0.0
        d = 0.0
        for a, h, r, deep in ((0.6, 0.12, 0.05, 0.0065), (2.2, 0.24, 0.06, 0.0050), (1.35, 0.06, 0.04, 0.0050), (4.4, 0.2, 0.05, 0.004)):
            q = ((((t - a + math.pi) % TAU) - math.pi) * 0.14) ** 2 + (y - h) ** 2
            d -= deep * math.exp(-q / (r * 0.55) ** 2)
        return d
    out = [(0.0, 0.012), (0.120, 0.012), (0.128, 0.004), (0.134, 0.0), (0.1395, 0.002), (0.1425, 0.010), (0.1425, 0.019), (0.1395, 0.0225)]
    out += [(kanna_r(y), y) for y in np.linspace(0.030, 0.300, 14)]
    out += [(0.1475, 0.306), (0.1480, 0.314), (0.1435, 0.321)]                                  # a hoop round the shoulder
    out += [(kanna_r(y), y) for y in (0.335, 0.350, 0.365, 0.380, 0.395, 0.408, 0.420, 0.434, 0.448, 0.462)]
    out += [(0.0885, 0.472), (0.0950, 0.480), (0.0990, 0.4865), (0.0985, 0.4920), (0.0945, 0.4925)]
    half = len(out)
    out += [(0.0905, 0.484), (0.0815, 0.470)] + [(kanna_r(y) - 0.0025, y) for y in (0.448, 0.420, 0.395, 0.370, 0.345, 0.30, 0.2, 0.1, 0.03)] + [(0.125, 0.018), (0.0, 0.018)]

    def col(t, k, l):
        p = (l[0], l[1], l[2])
        inner = k >= half
        band = 0.176 < l[1] < 0.232 and not inner
        c = mul(red if band else tin, 1 + 0.08 * fbm(p, 12, 3))
        c = mix(c, S(0.34, 0.22, 0.13), 0.5 * smooth(0.25, 0.9, fbm(p, 15, 6)) * (0.5 if band else 1.0))
        c = muddy(c, p, 0.07, 0.5)
        w = 0.55 * smooth(0.0, 0.6, fbm(p, 20, 11)) if band else 0.25 * smooth(0.1, 0.7, fbm(p, 24, 12))
        return worn(mul(c, 0.55 if inner else 1.0), w)
    v0 = len(g.v)
    lathe(g, out, 64, col, (0, 0, CAN_Z), rmod=dent, close=False)
    # sharp edges for the band: paint does not fade out over a hand's breadth
    _ = v0
    for y in (0.176, 0.232):
        r = kanna_r(y)
        tube(g, [(math.cos(a) * (r + 0.0002), y, CAN_Z + math.sin(a) * (r + 0.0002)) for a in np.linspace(0, TAU, 64, endpoint=False)], 0.0016, 6, lambda i, j, p: worn(mul(tin, 0.9), 0.3), closed=True)
    # two handles on the shoulder
    g.mat("iron")
    for sx in (-1, 1):
        h = spline([(sx * 0.100, 0.392, CAN_Z - 0.030), (sx * 0.142, 0.398, CAN_Z - 0.034), (sx * 0.166, 0.392, CAN_Z - 0.024), (sx * 0.170, 0.390, CAN_Z), (sx * 0.166, 0.392, CAN_Z + 0.024),
                    (sx * 0.142, 0.398, CAN_Z + 0.034), (sx * 0.100, 0.392, CAN_Z + 0.030)], 30)
        tube(g, h, 0.0058, 8, lambda i, j, p: iron(p, 2))
        for z in (-0.030, 0.030):
            box(g, (sx * 0.1145, 0.389, CAN_Z + z), (0.030, 0.0045, 0.024), 0.0010, rot((0, 0, 1), -sx * 0.95), lambda l, p: iron(p, 5))
    # the lid hangs down behind on its chain
    g.mat("painted_steel")
    M = rot((1, 0, 0), math.radians(82)) @ rot((0, 1, 0), 0.25)
    lid = [(0.0, 0.0), (0.030, 0.001), (0.066, 0.004), (0.074, 0.008), (0.080, 0.008), (0.092, 0.006), (0.0955, 0.0025), (0.0945, -0.0015), (0.082, 0.000), (0.079, -0.026), (0.0765, -0.026), (0.0755, 0.0025), (0.0, -0.003)]
    lc = np.array([0.055, 0.262, CAN_Z + 0.1595])
    lathe(g, lid, 44, lambda t, k, l: worn(mix(mul(tin, 1 + 0.08 * fbm(l, 18, 4)), S(0.34, 0.22, 0.13), 0.45 * smooth(0.2, 0.9, fbm(l, 17, 8))), 0.2), lc, M, close=False)
    tube(g, [lc + M @ np.array([x, 0.010 + 0.020 * math.sin((x + 0.03) / 0.06 * math.pi), 0]) for x in np.linspace(-0.03, 0.03, 12)], 0.0042, 7, lambda i, j, p: worn(tin, 0.4))
    g.mat("iron")
    a, b = lc + M @ np.array([0, 0.0, -0.094]), np.array([0.052, 0.470, CAN_Z + 0.074])
    n = 9
    chain = [a + (b - a) * (i + 0.5) / n + np.array([0, 0, 0.010 * math.sin((i + 0.5) / n * math.pi)]) for i in range(n)]
    for i, c in enumerate(chain):
        d = unit(b - a)
        s = unit(np.cross(d, (0, 0, 1) if i % 2 else (1, 0, 0)))
        tube(g, [c + d * math.cos(t) * 0.0118 + s * math.sin(t) * 0.0052 for t in np.linspace(0, TAU, 12, endpoint=False)], 0.0016, 5, iron(c, 3), closed=True)
    # the pack frame: two ash uprights, slats across, a shelf it stands on, and two belts round the can
    ash = S(0.60, 0.44, 0.27)
    g.mat("wood")

    def wood(q, x, p):
        return muddy(mul(ash, 1 + 0.13 * fbm(p, 9, 3)), p, 0.03, 0.4)
    zf = CAN_Z - 0.163
    for sx in (-1, 1):
        board(g, (sx * 0.098, -0.012, zf), (sx * 0.082, 0.560, zf - 0.010), 0.030, 0.017, (1, 0, 0), wood, wear=0.0, seed=sx, bev=0.0035)
        board(g, (sx * 0.092, 0.000, zf - 0.006), (sx * 0.092, 0.000, CAN_Z + 0.095), 0.026, 0.016, (1, 0, 0), wood, seed=sx + 3, bev=0.0030)
        tube(g, spline([(sx * 0.092, -0.004, CAN_Z + 0.055), (sx * 0.093, 0.030, CAN_Z - 0.060), (sx * 0.094, 0.105, zf + 0.012)], 14), 0.0075, 8, lambda i, j, p: wood(0, 0, p), ry=0.0055, up=(1, 0, 0))
    for y in (0.055, 0.215, 0.375, 0.520):
        board(g, (-0.112, y, zf + 0.015), (0.112, y, zf + 0.015), 0.034, 0.011, (0, 1, 0), wood, seed=y * 9, bev=0.0025, warp=0.001)
    g.mat("leather")
    lt = S(0.36, 0.21, 0.12)
    for y in (0.100, 0.272):
        ring = []
        for q in np.linspace(-0.72, 0.72, 56):
            t = math.pi / 2 + q * math.pi * 1.02
            r = kanna_r(y) + 0.0022
            ring.append((math.cos(t) * r, y, CAN_Z + math.sin(t) * r))
        ring = [(0.098, y, zf + 0.004)] + ring + [(-0.098, y, zf + 0.004)] if ring[0][0] > 0 else [(-0.098, y, zf + 0.004)] + ring + [(0.098, y, zf + 0.004)]
        tube(g, ring, 0.0024, 6, lambda i, j, p: worn(mul(lt, 1 + 0.12 * fbm(p, 20, 3)), 0.25 * smooth(0, 0.7, fbm(p, 30, 4))), ry=0.0135, up=(0, 1, 0), square=0.85)
    g.mat("steel")
    for y in (0.100, 0.272):
        r = kanna_r(y) + 0.0050
        t0 = math.pi / 2 - 0.62
        q = [(math.cos(t0 + a / r) * (r + 0.001), y + b, CAN_Z + math.sin(t0 + a / r) * (r + 0.001)) for a, b in ((-0.015, -0.018), (0.015, -0.018), (0.015, 0.018), (-0.015, 0.018))]
        tube(g, q, 0.0024, 6, S(0.62, 0.50, 0.28), closed=True)
        rod(g, ((np.array(q[0]) + q[3]) / 2), ((np.array(q[1]) + q[2]) / 2 + np.array([0, 0, 0.002])), 0.0018, None, 6, S(0.62, 0.50, 0.28))
    g.mat("iron")
    for sx in (-1, 1):
        for y in (0.055, 0.215, 0.375, 0.520):
            screw(g, (sx * (0.0975 - 0.028 * y), y, zf + 0.0210), (0, 0, 1), 0.0042, iron((sx, y, 1), 2))
    return [build("kanna_test", g)]


# ------------------------------------------------------------------ balloon tyres

def tyre(name, R):
    """A fat rubber tyre on a pressed steel rim, and the hub of the old wheel; the axle runs along x."""
    g = Geo().mat("rubber")
    X = np.array([[0, 1, 0], [1, 0, 0], [0, 0, -1]], float)
    b = 0.0310                          # half its width
    r0 = R - 0.050

    def black(t, k, p):
        c = mix(S(0.085, 0.085, 0.09), S(0.34, 0.27, 0.19), 0.60 * smooth(-0.1, 0.6, fbm((math.cos(t) * 2, math.sin(t) * 2, k * 0.3), 5, 2)))
        return mul(c, 1.0)
    prof = []
    for a in np.linspace(-150, 150, 19):
        t = math.radians(a)
        prof.append((r0 + 0.0255 + math.cos(t) * 0.0235, math.sin(t) * b))
    lathe(g, prof, 60, black, (0, 0, 0), X, close=True)
    n = 34                              # its tread: two rows of blocks, one a step ahead of the other
    for i in range(n):
        for s in (-1, 1):
            a = TAU * (i + (0.5 if s > 0 else 0.0)) / n
            d = np.array([0, math.cos(a), math.sin(a)])
            f = np.array([0, -math.sin(a), math.cos(a)])
            M = np.stack([np.array([1.0, 0, 0]), d, f], axis=1) @ rot((0, 1, 0), s * 0.35)
            box(g, d * (R - 0.0030) + np.array([s * 0.0115, 0, 0]), (0.0190, 0.0068, TAU * R / n * 0.62), 0.0014, M, lambda l, p: mix(S(0.075, 0.075, 0.08), S(0.36, 0.29, 0.20), 0.45 * smooth(-0.1, 0.5, fbm(p, 24, 5))))
    for s in (-1, 1):                   # letters nobody can read any more, a raised ring on the wall
        lathe(g, [(r0 + 0.018, s * 0.0265), (r0 + 0.021, s * 0.0300), (r0 + 0.024, s * 0.0302), (r0 + 0.027, s * 0.0285)], 60, lambda t, k, p: mul(S(0.10, 0.10, 0.105), 1.0), (0, 0, 0), X, close=False)
    g.mat("painted_steel")
    cream = S(0.86, 0.80, 0.64)
    red = S(0.60, 0.12, 0.08)

    def rim(t, k, p):
        return worn(mix(mul(cream, 1 + 0.06 * fbm(p, 14, 2)), S(0.40, 0.32, 0.22), 0.45 * smooth(0.0, 0.7, fbm((p[0], math.cos(t), math.sin(t)), 5, 3))), 0.4 * smooth(0.2, 0.8, fbm(p, 26, 4)))
    lathe(g, [(r0 + 0.010, -0.0255), (r0 + 0.0125, -0.0275), (r0 + 0.0060, -0.0275), (r0 - 0.002, -0.020), (r0 - 0.006, -0.008), (r0 - 0.006, 0.008), (r0 - 0.002, 0.020), (r0 + 0.0060, 0.0275), (r0 + 0.0125, 0.0275), (r0 + 0.010, 0.0255)],
          52, rim, (0, 0, 0), X, close=False)
    for s in (-1, 1):                   # a dished plate each side with five round holes
        m = 5
        hole = (r0 - 0.012) * 0.60
        hr = (r0 - 0.012) * 0.165
        rows = []
        rr = [0.020, hole - hr * 1.5, hole - hr, hole, hole + hr, hole + hr * 1.5, r0 - 0.004]
        for q in rr:
            rows.append([(s * (0.0165 - 0.0075 * smooth(0.02, r0, q)), math.cos(TAU * j / 60) * q, math.sin(TAU * j / 60) * q) for j in range(60)])
        ids = [[g.vert(p, rim(0.0, 0, p)) for p in row] for row in rows]
        for i in range(len(rr) - 1):
            for j in range(60):
                cut = i in (2, 3) and min((j + 0.5) % 12, 12 - (j + 0.5) % 12) < 2.6
                if cut:
                    continue
                k = (j + 1) % 60
                f = (ids[i][j], ids[i][k], ids[i + 1][k], ids[i + 1][j])
                uv = [(rows[a][b][1], rows[a][b][2]) for a, b in ((i, j), (i, k), (i + 1, k), (i + 1, j))]
                g.face(f if s < 0 else f[::-1], uv if s < 0 else uv[::-1])
        turned(g, (s * 0.012, 0, 0), (s * 0.040, 0, 0), [(0, 0.026), (0.35, 0.026), (0.5, 0.0225), (0.9, 0.0215), (1, 0.018)], 22, lambda t, k, p: worn(mul(red, 1 + 0.1 * fbm(p, 20, 6)), 0.35 * smooth(0, 0.6, fbm(p, 28, 4))))
        for i in range(m):
            a = TAU * (i + 0.5) / m
            screw(g, (s * 0.0172, math.cos(a) * 0.033, math.sin(a) * 0.033), (s, 0, 0), 0.0050, STEEL)
        g.mat("iron")
        turned(g, (s * 0.040, 0, 0), (s * 0.052, 0, 0), [(0, 0.0125), (0.5, 0.0125), (0.6, 0.0105), (0.9, 0.0095), (1, 0.006)], 12, iron((s, 0, 1), 5))
        rod(g, (s * 0.0435, -0.017, 0), (s * 0.0435, 0.017, 0), 0.0024, None, 6, iron((s, 0, 2), 5))
        g.mat("painted_steel")
    # the valve
    g.mat("steel")
    rod(g, (0.014, r0 - 0.010, 0.0), (0.030, r0 - 0.020, 0.0), 0.0024, None, 8, S(0.62, 0.50, 0.28))
    return build(name, g)


def kerekek():
    return [tyre("kocsi2_kerek_h", 0.155), tyre("kocsi2_kerek_e", 0.130)]


ALL = [taska_szij, fogo, halo, gurito, taska, kanna, kerekek]


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    done = []
    for fn in ALL:
        if ONLY and fn.__name__ not in ONLY:
            continue
        parts = fn()
        alone = [o for o in parts if o.name in ("fogo_pofa", "fogo_ravasz", "gurito_kosar") or "kerek" in o.name]
        for o in alone:
            bake_ao([o], 0.7, 32, 0.06)
        rest = [o for o in parts if o not in alone and not o.data.shape_keys]
        if rest:
            bake_ao(rest, 0.8, 32, 0.14)
        for o in parts:
            print("part %-16s %6d tris  %s" % (o.name, tris(o), [m.name for m in o.data.materials]))
        done += parts
    export(OUT, done)
    print("exported", OUT)


if __name__ == "__main__":
    main()
