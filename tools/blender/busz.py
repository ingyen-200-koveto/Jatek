"""The Snail Bus, the old school bus the caravan is traded up for: its body (this file), what is in it
(busz_bent.py) and the things standing round it (busz_udvar.py). Nothing rides on its roof.

  blender -b --factory-startup --python tools/blender/busz.py -- assets/props/busz.glb [part ...]

Origin on the ground under it, front +x, the door and the long hatch on the +z side. The shape and the
paint are in busz_alak.py; words and pictures come from tools/busz_kepek.py.
"""
import json
import math
import os
import sys

import bpy
import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import busz_alak as ba
from busz_alak import (ALU, ARCH, AXLES, BACK, BLACK, CAP, CREAM, DOOR, FAR, FLOOR, HATCH, MID, NOSE, PER, ROOF, S1, S2, S3, S4, SKIN, WHEEL_Y, Y0, YARD, YELLOW, YR,
                       P, alu, belt_y, cut, normal, roof_ring, rusty, skin)
from shapes import S, TAU, Geo, bake_ao, board, box, build, edge_dist, export, fbm, lathe, lay, loft, mesh2d, mix, mul, rod, rot, rrect, screw, smooth, spline, tris, tube, unit, worn

ARGS = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
OUT, ONLY = (ARGS[0] if ARGS else "/tmp/busz.glb"), ARGS[1:]
HERE = os.path.dirname(os.path.abspath(__file__))
WHERE = json.load(open(os.path.join(HERE, "busz.json")))           # the painted pieces: name -> x, y, w, h in pixels

RUBBER = S(0.085, 0.085, 0.082)
rub = lambda i, j, p: mul(RUBBER, 1 + 0.25 * fbm(p, 12, 4))
chrome = lambda *a: alu(a[-1], 1.14)
DARK = S(0.075, 0.075, 0.072)
FLAP = (1.02, 0.21)                             # the hatch's flap: how deep, and how far above level it stands open


# ------------------------------------------------------------------ the kit

def region(name):
    x, y, w, h = WHERE[name]
    W, H = WHERE["_"]
    return x / W, 1 - (y + h) / H, (x + w) / W, 1 - y / H


def painted_on(g, name, wall, a, b, w, nu=8, nv=2, off=0.0022, flip=False):
    """A painted piece w wide laid on the body, its middle at (a, b) of a wall. flip where the wall's
    own first axis runs to the left as you look at it."""
    u0, v0, u1, v1 = region(name)
    h = w * WHERE[name][3] / WHERE[name][2]
    g.mat("busz")
    ids = []
    for i in range(nu + 1):
        for j in range(nv + 1):
            x = (i / nu - 0.5) * w * (-1 if flip else 1)
            y = b + (j / nv - 0.5) * h
            ids.append(g.vert(wall.at(a + x, y, off), (1, 1, 1)))
    k = lambda i, j: ids[i * (nv + 1) + j]
    s0 = len(g.f)
    for i in range(nu):
        for j in range(nv):
            q = [(i, j), (i + 1, j), (i + 1, j + 1), (i, j + 1)]
            g.face([k(*c) for c in q], [(u0 + (u1 - u0) * c[0] / nu, v0 + (v1 - v0) * c[1] / nv) for c in q])
            g.set[len(g.f) - 1] = True
    g.turn(s0, wall.out(a, b))
    return h


def flat_sheet(g, name, at, U, V, w, mat="busz", nu=1, nv=1, bend=None):
    """A painted piece hanging in space: at = its middle, U to the right and V up as you look at it."""
    u0, v0, u1, v1 = region(name)
    h = w * WHERE[name][3] / WHERE[name][2]
    U, V, at = np.asarray(U, float), np.asarray(V, float), np.asarray(at, float)
    N = np.cross(U, V)
    g.mat(mat)
    ids = [[g.vert(at + U * (i / nu - 0.5) * w + V * (j / nv - 0.5) * h + N * (bend(i / nu, j / nv) if bend else 0.0), (1, 1, 1)) for j in range(nv + 1)] for i in range(nu + 1)]
    for i in range(nu):
        for j in range(nv):
            q = [(i, j), (i + 1, j), (i + 1, j + 1), (i, j + 1)]
            g.face([ids[a][b] for a, b in q], [(u0 + (u1 - u0) * a / nu, v0 + (v1 - v0) * b / nv) for a, b in q])
            g.set[len(g.f) - 1] = True
    return h


def grid(xs, ys):
    X, Y = np.meshgrid(xs, ys)
    return np.stack([X.ravel(), Y.ravel()], 1)


def onto(n, t=(0, 1, 0)):
    """Turns a lathe's y axis to n."""
    n = unit(np.asarray(n, float))
    u = np.cross(np.asarray(t, float), n)
    u = unit(u) if np.linalg.norm(u) > 1e-3 else np.array([1.0, 0, 0])
    return np.stack([u, n, np.cross(u, n)], 1)


def trimmed(g, loop, off, r, ry, col, mat, seg=8, square=0.0):
    """A moulding round an opening given in (s, y)."""
    g.mat(mat)
    U = [normal(a, b) for a, b in loop]
    tube(g, [P(a, b, off) for a, b in loop], r, seg, col, closed=True, ry=ry, up=lambda i: U[i], square=square)


def reveal(g, loop, o0, o1, col, mat):
    g.mat(mat)
    rows = [[P(a, b, o0 + (o1 - o0) * t) for a, b in loop] for t in (0, 0.5, 1.0)]
    mid = np.mean(rows[1], axis=0)
    s0 = len(g.f)
    loft(g, rows, col)
    g.turn(s0, lambda m: mid - m)


def seam(g, pts, w=0.0042):
    """The dark line between two panels, along points (s, y)."""
    g.mat("black")
    U = [normal(a, b) for a, b in pts]
    tube(g, [P(a, b, 0.0004) for a, b in pts], w, 4, S(0.055, 0.05, 0.045), ry=0.0012, up=lambda i: U[i], caps="flat")


def slab_on(g, wall, loop, o0, o1, col, bev=0.0015):
    c = np.mean(loop, axis=0)
    ins = [(a + (c[0] - a) * bev / max(abs(a - c[0]), 1e-3) if abs(a - c[0]) > bev else a, b + (c[1] - b) * bev / max(abs(b - c[1]), 1e-3) if abs(b - c[1]) > bev else b) for a, b in loop]
    o = wall.out(*c)
    s0 = len(g.f)
    mid = wall.at(c[0], c[1], (o0 + o1) / 2)
    loft(g, [[wall.at(a, b, o0) for a, b in loop], [wall.at(a, b, o1 - bev) for a, b in loop], [wall.at(a, b, o1) for a, b in ins]], col, caps=(False, True))
    g.turn(s0, lambda m: (m - mid) + o * 0.0001)


def ringed(g, at, n, prof, col, seg=28, mat=None, rmod=None):
    """A round fitting turned about n: prof [(radius, height)]."""
    if mat:
        g.mat(mat)
    lathe(g, prof, seg, col, at, onto(n), rmod=rmod, close=False)


# ------------------------------------------------------------------ the sheet metal

def steps():
    """The same places along the upper edge of the sides and round the roof."""
    out = list(np.linspace(0, S1, 13)) + list(np.linspace(S1, S2, 8))[1:] + list(np.linspace(S2, S3, 96))[1:] + list(np.linspace(S3, S4, 11))[1:] + list(np.linspace(S4, MID, 12))[1:]
    return np.array(out + [PER - s for s in out[-2::-1]])


EDGE = steps()
RAILS = ((0.835, 0.030), (0.515, 0.026))      # the lower two rub rails: how high, half how wide
NAME_Y, SMALL_Y = 1.066, 0.675                # the letters between them


def body():
    g = Geo().mat("lemez")
    low = [(s, Y0) for s in EDGE]
    rows = list(np.concatenate([np.arange(Y0 + 0.050, 1.25, 0.055), np.arange(ba.BAND + 0.060, YR - 0.02, 0.060)]))
    left = [(0.0, y) for y in rows]
    outline = low + [(PER, y) for _, y in left] + [(s, YR) for s in EDGE[::-1]] + left[::-1]
    holes = ba.openings() + [cut(YARD, ba.door())] + [ba.arch(sg, x) for sg in (-1, 1) for x in AXLES]
    lines = [[(s, belt_y(s) + d) for s in EDGE[1:-1]] for d in (-0.012, 0.012)]
    keep = [(a, b) for a, b in grid(EDGE[1:-1], rows) if abs(b - belt_y(a)) > 0.022]
    m = mesh2d(outline, holes, np.array(keep), lines, 0.017)
    far = np.minimum.reduce([edge_dist(m[0], h) for h in holes[-5:]])
    near = {(float(p[0]), float(p[1])): 0.34 * smooth(0.10, 0.0, d) for p, d in zip(m[0], far)}
    s0 = len(g.f)

    lay(g, m, P, lambda p, s, y: skin(p, y, near[(s, y)]))
    for i in range(s0, len(g.f)):
        c = np.mean([g.v[k] for k in g.f[i]], axis=0)
        a, b, d = (np.asarray(g.v[k]) for k in g.f[i][:3])
        x_out = 1.0 if c[0] > 3.72 else (-1.0 if c[0] < -3.42 else 0.0)
        if np.cross(b - a, d - a) @ np.array([x_out * 1.2, 0.0, c[2]]) < 0:
            g.f[i] = g.f[i][::-1]
            g.uv[i] = g.uv[i][::-1]
        g.set[i] = True
    # --- the rounding up to the roof, and the roof
    F = [0, 0.10, CAP - 0.002, CAP + 0.002, 0.31, 0.43, 0.55, 0.68, 0.83, 1.0]
    s0 = len(g.f)
    loft(g, [[roof_ring(s, f) for s in EDGE[:-1]] for f in F], lambda p, i, k: skin(p, None, 0.0, ROOF if F[i] > CAP else None))
    rim = [roof_ring(s, 1.0) for s in EDGE[:-1]]
    q = [(p[0], p[2]) for p in rim]
    xs = np.arange(min(a for a, _ in q) + 0.08, max(a for a, _ in q), 0.11)
    cap = mesh2d(q, [], grid(xs, np.arange(-0.60, 0.61, 0.12)), (), 0.03)
    lay(g, cap, lambda x, z: (x, YR + ba.HR + ba.crown(x, z), z), lambda p, x, z: skin(p, None, 0.0, ROOF))
    g.turn(s0, lambda c: (c[0] * 0.05, c[1] - 1.9, c[2]))
    # pressed ribs along the roof
    for z in (-0.52, -0.26, 0.0, 0.26, 0.52):
        for x0, x1 in ((-3.0, 3.05),):
            xx = np.linspace(x0, x1, max(4, int((x1 - x0) / 0.12)))
            tube(g, [(x, YR + ba.HR + ba.crown(x, z) - 0.001, z) for x in xx], [0.004] + [0.016] * (len(xx) - 2) + [0.004], 8, lambda i, j, p: skin(p, None, 0.0, ROOF), ry=[0.002] + [0.0075] * (len(xx) - 2) + [0.002], up=(0, 1, 0))
    # --- the lower edge turns in, the wheel wells, the plate under the floor
    g.mat("black")
    dk = lambda p, *a: mul(S(0.15, 0.135, 0.115), 1 + 0.35 * fbm(p, 9, 2))
    s0 = len(g.f)
    loft(g, [[P(s, Y0, 0.0) for s in EDGE[:-1]], [P(s, Y0 - 0.006, -0.012) for s in EDGE[:-1]], [P(s, Y0, -0.06) for s in EDGE[:-1]]], dk)
    g.turn(s0, (0, -1, 0))
    for sg in (-1, 1):
        for ax in AXLES:
            deep = ba.WELL[ax]
            r = ARCH - 0.004
            loop = [(ax + math.cos(a) * r, WHEEL_Y + math.sin(a) * r) for a in np.linspace(-0.30, math.pi + 0.30, 30)]
            s0 = len(g.f)
            loft(g, [[(x, y, sg * z) for x, y in loop] for z in (ba.hw_(0.6) - 0.004, 0.95, deep)], dk, closed=False)
            g.turn(s0, lambda c, ax=ax: (ax - c[0], WHEEL_Y - c[1], 0))
            s0 = len(g.f)
            lay(g, mesh2d(loop, [], ()), lambda x, y: (x, y, sg * deep), dk)
            g.turn(s0, (0, 0, sg))
    for x0, x1 in ((-3.68, -3.02), (-1.70, 1.45), (2.76, 4.05)):
        box(g, ((x0 + x1) / 2, 0.36, 0), (x1 - x0, 0.06, 2.24), 0.006, None, dk)
    box(g, (0.0, 0.42, 0), (7.6, 0.06, 1.06), 0.006, None, dk)
    return g


def black(p, k=1.0):
    """Black enamel, knocked down to the metal here and there."""
    return worn(mul(BLACK, k * (1 + 0.22 * fbm(p, 6, 3))), 0.42 * smooth(0.28, 0.75, fbm(p, 8, 5)))


def rub_rail(g, n, at, up, r=0.034):
    """A black rail that takes the knocks: a flat strip with two ribs pressed in it. at(i, up, out)."""
    g.mat("lemez")
    tube(g, [at(i, 0.0, 0.002) for i in range(n)], r, 8, lambda i, j, p: black(p), ry=0.0085, up=up, square=0.75, caps="flat")
    for d in (-0.42 * r, 0.42 * r):
        tube(g, [at(i, d, 0.0085) for i in range(n)], 0.0058, 6, lambda i, j, p: black(p, 1.25), ry=0.0056, up=up, caps="flat")


def trims(g):
    """The black rails, gutters, the arches' edges."""
    n = 230
    ss = np.linspace(0.0, PER, n, endpoint=False)
    path = [(s, belt_y(s)) for s in ss]
    U = [normal(s, y) for s, y in path]
    x_of = [P(s, y)[0] for s, y in path]
    hole = lambda i: YARD.sg * P(*path[i])[2] > 1.0 and DOOR[0] - 0.005 < x_of[i] < DOOR[1] + 0.005
    runs, run = [], []
    for i in list(range(n)) + [0]:
        if hole(i):
            if len(run) > 1:
                runs.append(run)
            run = []
        else:
            run.append(i)
    if len(run) > 1:
        runs.append(run)
    for q in runs:
        rub_rail(g, len(q), lambda i, d, o, q=q: P(path[q[i]][0], path[q[i]][1] + d, o), lambda i, q=q: U[q[i]])
    # gutters under the roof's rounding along both sides, with a spout at each end
    g.mat("lemez")
    for sg in (-1, 1):
        X = lambda s: s if sg < 0 else PER - s
        s = np.linspace(S2 - 0.10, S3 + 0.16, 60)
        tube(g, [P(X(q), YR + 0.012, 0.010) for q in s], 0.012, 7, lambda i, j, p: worn(mul(YELLOW, 0.93 + 0.1 * fbm(p, 8, 2)), 0.25), ry=0.016, up=lambda i: normal(X(s[i]), YR), square=0.5)
    # two more along the skirt, over and under the small letters
    for sg in (-1, 1):
        wall = FAR if sg < 0 else YARD
        for y, r in RAILS:
            a = math.sqrt(ARCH ** 2 - (y - WHEEL_Y) ** 2) + 0.045
            for x0, x1 in ((-3.44, AXLES[1] - a), (AXLES[1] + a, AXLES[0] - a), (AXLES[0] + a, 2.79 if sg > 0 else 3.74)):
                xx = np.linspace(x0, x1, max(3, int((x1 - x0) / 0.12)))
                rub_rail(g, len(xx), lambda i, d, o: wall.at(xx[i], y + d, o), lambda i: wall.out(xx[i], y), r)
    # the edges of the wheel arches: rolled out and trimmed
    for sg in (-1, 1):
        for ax in AXLES:
            loop = ba.arch(sg, ax, ARCH + 0.004, 0.41)
            g.mat("lemez")
            V = [normal(a, b) for a, b in loop]
            tube(g, [P(a, b, 0.006) for a, b in loop], 0.019, 8, lambda i, j, p: skin(p, None, 0.35), ry=0.013, up=lambda i: V[i], square=0.3, caps="flat")


def lamp(g, glass, a0, y0, r=0.148):
    c, n = NOSE.at(a0, y0), unit(NOSE.out(a0, y0) * np.array([1.6, 0.6, 1.0]))
    k = r / 0.125
    M = onto(n)
    g.mat("alu")
    f = lambda q: [(a * k, b * k) for a, b in q]
    lathe(g, f([(0.128, -0.050), (0.136, 0.006), (0.137, 0.026), (0.130, 0.038), (0.119, 0.040), (0.112, 0.033), (0.109, 0.020)]), 44, chrome, c, M, close=False)
    lathe(g, f([(0.109, 0.024), (0.095, -0.010), (0.064, -0.036), (0.022, -0.046), (0.0, -0.046)]), 34, lambda t, k, p: mul(ALU, (1.25, 1.1, 0.95, 0.8, 0.7)[k]), c, M, close=False)
    g.mat("plastic")
    lathe(g, f([(0.0, 0.010), (0.011, 0.008), (0.017, -0.004), (0.017, -0.040)]), 14, S(0.92, 0.88, 0.72), c, M, close=False)
    rb = lambda t, k: (0.0016 * math.cos(t * 28) if 0 < k < 5 else 0.0)
    lathe(glass.mat("acryl"), f([(0.1115, 0.032), (0.101, 0.043), (0.078, 0.054), (0.050, 0.061), (0.022, 0.064), (0.0, 0.0645)]), 42, (0.80, 0.84, 0.82, 0.20), c, M, rmod=rb, close=False)


def nose(g, glass, kep, lit, vil):
    """The snail's face: two big round lamps and a smile, under it the bumper with the plate."""
    # the grille
    W_, H_, YC = 0.455, 0.108, 0.785

    def smile(u, v):
        up = 0.088 * u * u
        return u * W_, YC + up + v * H_ * (1 - 0.58 * abs(u) ** 2.4)
    loop = [smile(u, 1.0) for u in np.linspace(-1, 1, 26)] + [smile(u, -1.0) for u in np.linspace(1, -1, 26)]
    loop = [q for i, q in enumerate(loop) if i == 0 or math.dist(q, loop[i - 1]) > 1e-4]
    g.mat("black")
    m = mesh2d(loop, [], [smile(u, v) for u in np.linspace(-0.9, 0.9, 14) for v in (-0.4, 0.4)], (), 0.012)
    s0 = len(g.f)
    lay(g, m, lambda a, b: NOSE.at(a, b, 0.0022), S(0.035, 0.033, 0.030))
    g.turn(s0, (1, 0, 0))
    g.mat("alu")
    for v in (-0.70, -0.42, -0.14, 0.14, 0.42, 0.70):
        q = [smile(u, v) for u in np.linspace(-0.965, 0.965, 26)]
        tube(g, [NOSE.at(a, b, 0.012) for a, b in q], 0.0070, 7, chrome, ry=0.0085, up=lambda i, q=q: NOSE.out(*q[i]), square=0.3)
    for u in (-0.5, 0.0, 0.5):
        q = [smile(u, v) for v in np.linspace(-0.96, 0.96, 6)]
        tube(g, [NOSE.at(a, b, 0.007) for a, b in q], 0.0060, 6, chrome)
    U = [NOSE.out(*q) for q in loop]
    tube(g, [NOSE.at(a, b, 0.008) for a, b in loop], 0.0150, 9, chrome, closed=True, ry=0.013, up=lambda i: U[i], square=0.3)
    for sg in (-1, 1):                         # dimples where the smile ends
        a, b = smile(sg * 1.0, 0.0)
        q = [(a + sg * (0.026 + 0.020 * math.sin(t)), b + 0.052 * math.cos(t) + 0.004) for t in np.linspace(0.3, math.pi - 0.3, 12)]
        tube(g, [NOSE.at(x, y, 0.004) for x, y in q], np.interp(np.linspace(0, 1, 12), [0, 0.5, 1], [0.003, 0.0085, 0.003]), 7, chrome, ry=0.006, up=lambda i: NOSE.out(a, b))
        lamp(g, glass, sg * 0.715, 0.915)
        # an amber blinker out on the corner
        c, n = NOSE.at(sg * 0.985, 0.915), NOSE.out(sg * 0.985, 0.915)
        ringed(g, c, n, [(0.050, -0.006), (0.052, 0.009), (0.047, 0.014), (0.043, 0.012)], chrome, 26, "alu")
        ringed(g, c, n, [(0.0435, 0.008), (0.041, 0.022), (0.030, 0.034), (0.015, 0.040), (0.0, 0.041)], S(0.93, 0.40, 0.04), 26, "plastic")
    # the badge where the belt dips: a coil in a ring
    y = belt_y(MID) + 0.004
    c, n = NOSE.at(0, y, 0.004), NOSE.out(0, y)
    ringed(g, c, n, [(0.092, -0.004), (0.096, 0.012), (0.090, 0.020), (0.083, 0.019), (0.080, 0.013)], chrome, 40, "alu")
    ringed(g, c, n, [(0.081, 0.013), (0.040, 0.017), (0.0, 0.018)], lambda t, k, p: S(0.52, 0.17, 0.07), 34, "lemez")
    g.mat("alu")
    M = onto(n)
    sp = [c + M @ np.array([math.cos(a) * r, 0.019, math.sin(a) * r]) for a, r in ((t * TAU * 2.4 + 0.6, 0.066 * (1 - 0.90 * t)) for t in np.linspace(0, 1, 46))]
    tube(g, sp, np.linspace(0.0068, 0.0042, 46), 7, chrome, ry=0.0050, up=n)
    # the bumper wraps round the corners, plain black steel
    g.mat("lemez")
    ys = 0.500
    e = 0.13
    s = np.concatenate([np.linspace(S3 + e, S4, 12), np.linspace(S4, PER - S4, 22)[1:], np.linspace(PER - S4, PER - S3 - e, 12)[1:]])
    prof = [(-0.078, 0.012), (-0.074, 0.052), (-0.046, 0.076), (0.0, 0.082), (0.046, 0.076), (0.070, 0.056), (0.078, 0.012)]
    bc = lambda p, i, k: rusty(p, BLACK, 0.30, 3.0)
    s0 = len(g.f)
    loft(g, [[P(q, ys + b, 0.016 + d) for b, d in prof] for q in s], bc, closed=False)
    for w in (0, -1):
        loft(g, [[P(s[w], ys + b, 0.016 + d) for b, d in prof], [P(s[w] + (0.035 if w else -0.035), ys + b * 0.5, 0.016 + d * 0.3) for b, d in prof]], bc, closed=False)
    g.turn(s0, lambda c: (c[0] - 3.4, (c[1] - ys) * 7, c[2]))
    at = NOSE.at(0, ys, 0.106)
    plate(g, kep, at, 1.0)
    # wipers asleep on the glass
    for sg in (-1, 1):
        g.mat("black")
        a, b = MID + sg * 0.16, MID + sg * 0.80
        s_ = lambda t: a + (b - a) * t
        rod(g, P(a, 1.492, -0.002), P(a, 1.492, 0.026), 0.015, 0.011, 12, DARK, 0.002)
        tube(g, [P(a, 1.492, 0.018), P(s_(0.25), 1.540, 0.044), P(s_(0.60), 1.606, 0.044)], [0.0075, 0.0060, 0.0045], 6, DARK)
        q = [P(s_(0.12 + 0.88 * t), 1.578 + 0.055 * t, 0.022) for t in np.linspace(0, 1, 12)]
        tube(g, q, 0.0050, 6, S(0.05, 0.05, 0.05), ry=0.012, up=lambda i: normal(s_(0.5), 1.6))
    # the board over the windscreen, its name lit from behind, the warning lamps on both sides of it
    header(g, lit, vil)


def plate(g, kep, at, way):
    """The number plate on its black backing, at = the middle of its face; way +1 at the front, -1 behind."""
    g.mat("plastic")
    at = np.asarray(at, float)
    box(g, at - (way * 0.005, 0, 0), (0.008, 0.160, 0.314), 0.003, None, S(0.05, 0.05, 0.05))
    flat_sheet(kep, "rendszam", at, (0, 0, -way), (0, 1, 0), 0.300)


def warning(g, vil, at, n, col, turn, r=0.070):
    """One of the lamps that stop the traffic: a lens in a black ring under a black visor. turn 0 or 0.5:
    which half of the beat it is lit in (shaders/villogo.gdshader)."""
    M = onto(unit(np.asarray(n, float)))
    g.mat("lemez")
    lathe(g, [(r + 0.016, 0.0), (r + 0.016, 0.010), (r + 0.009, 0.016), (r - 0.001, 0.014)], 30, lambda t, k, p: black(p), at, M, close=False)
    lathe(vil.mat("busz_villogo"), [(r, 0.010), (r * 0.95, 0.022), (r * 0.68, 0.033), (r * 0.34, 0.038), (0.0, 0.039)], 26, tuple(col) + (turn,), at, M, close=False)
    # the visor: deep at the top, running out at the sides
    side = np.cross((0.0, 1.0, 0.0), M[:, 1])
    side = side / np.linalg.norm(side)
    up = np.cross(M[:, 1], side)
    out = [[], [], [], []]
    for a in np.linspace(-0.30, math.pi + 0.30, 23):
        deep = 0.016 + 0.062 * smooth(-0.30, 0.95, math.sin(a))
        d = side * math.cos(a) + up * math.sin(a)
        for k, (q, h) in enumerate(((r + 0.013, 0.008), (r + 0.013, deep), (r + 0.010, deep), (r + 0.010, 0.008))):
            out[k].append(at + d * q + M[:, 1] * h)
    mid = at + M[:, 1] * 0.03
    for k, way in enumerate((lambda c: c - mid, lambda c: M[:, 1], lambda c: mid - c)):
        s0 = len(g.f)
        loft(g, [out[k], out[k + 1]], lambda p, i, j: black(p, 0.8), closed=False)
        g.turn(s0, way)


RED_LENS, AMBER_LENS = S(0.86, 0.045, 0.020), S(0.95, 0.42, 0.020)


def header(g, lit, vil):
    """The board over the windscreen, bent round the nose: SNAIL BUS where another bus says SCHOOL BUS."""
    half, yb, hb, D = 0.930, 2.522, 0.215, 0.060

    def at(a, b, d):
        p = NOSE.at(a, yb, d)
        return np.array([p[0], b, p[2]])

    def dense(loop, step=0.07):
        out = []
        for p, q in zip(loop, loop[1:] + loop[:1]):
            n = max(1, int(math.dist(p, q) / step))
            out += [(p[0] + (q[0] - p[0]) * i / n, p[1] + (q[1] - p[1]) * i / n) for i in range(n)]
        return out
    big = dense(rrect(0, yb, 2 * half, hb, 0.075, 7))
    ins = [(a * 0.991, yb + (b - yb) * 0.935) for a, b in big]
    paint = lambda p: skin((p[0], 2.5, p[2]), 2.3, 0.06)
    g.mat("lemez")
    s0 = len(g.f)
    loft(g, [[NOSE.at(a, b, -0.02) for a, b in big], [at(a, b, D - 0.010) for a, b in big], [at(a, b, D) for a, b in ins]], lambda p, i, k: paint(p))
    m = mesh2d(ins, [], grid(np.arange(-half + 0.07, half - 0.05, 0.075), (yb - 0.05, yb, yb + 0.05)), (), 0.02)
    lay(g, m, lambda a, b: at(a, b, D), lambda p, a, b: paint(p))
    c0 = NOSE.at(0, yb, 0.0)
    g.turn(s0, lambda c: ((c[0] - c0[0]) * 1.0 + 0.09, (c[1] - yb) * 3, c[2] * 0.15))
    # the sign itself, a black bead round it
    w, h = 0.930, 0.930 * WHERE["cel"][3] / WHERE["cel"][2]
    u0, v0, u1, v1 = region("cel")
    lit.mat("busz_fel")
    n = 14
    s0 = len(lit.f)
    ids = [[lit.vert(at(w / 2 - w * i / n, yb - h / 2 + h * j, D + 0.0016), (1, 1, 1)) for j in (0, 1)] for i in range(n + 1)]
    for i in range(n):
        q = [(i, 0), (i + 1, 0), (i + 1, 1), (i, 1)]
        lit.face([ids[a][b] for a, b in q], [(u0 + (u1 - u0) * a / n, v0 + (v1 - v0) * b) for a, b in q])
    for i in range(s0, len(lit.f)):
        lit.set[i] = True
    g.mat("rubber")
    bead = dense(rrect(0, yb, w + 0.004, h + 0.004, 0.012, 3))
    tube(g, [at(a, b, D + 0.002) for a, b in bead], 0.0065, 6, rub, closed=True, ry=0.0050, up=(1, 0, 0))
    for sg in (-1, 1):
        q = dense(rrect(sg * 0.7075, yb, 0.372, 0.186, 0.040, 6), 0.05)
        g.mat("lemez")
        s0 = len(g.f)
        loft(g, [[at(a, b, D - 0.004) for a, b in q], [at(a, b, D + 0.005) for a, b in q]], lambda p, i, k: black(p))
        mm = mesh2d(q, [], grid(np.arange(sg * 0.7075 - 0.13, sg * 0.7075 + 0.14, 0.065), (yb,)), (), 0.02)
        lay(g, mm, lambda a, b: at(a, b, D + 0.005), lambda p, a, b: black(p))
        c0 = at(sg * 0.7075, yb, D - 0.02)
        g.turn(s0, lambda c: (c - c0) * (1.0, 1.0, 1.0) + (0.02, 0, 0))
        for a, col in ((0.615, AMBER_LENS), (0.800, RED_LENS)):
            o = NOSE.out(sg * a, yb)
            warning(g, vil, at(sg * a, yb, D + 0.004), (1.0, 0.0, o[2] * 0.30), col, 0.0 if sg < 0 else 0.5)


def mirrors(g):
    """Big round-shouldered mirrors on bent arms, ahead of the windscreen's corners."""
    for sg in (-1, 1):
        g.mat("alu")
        X = lambda a: MID + sg * a
        r0, r1 = P(X(1.22), 2.44, 0.0), P(X(1.22), 1.70, 0.0)
        head = np.array([4.36, 2.02, sg * 1.42])
        for r, k in ((r0, 1), (r1, -1)):
            n = normal(X(1.22), r[1])
            ringed(g, r, n, [(0.026, -0.004), (0.028, 0.006), (0.018, 0.014), (0.0, 0.016)], chrome, 16, "alu")
            e = head + (-0.055, k * 0.155, 0)
            tube(g, spline([r, r + n * 0.07, (r + e) / 2 + (0.06, 0.03 * k, sg * 0.05), e], 18), 0.0105, 8, chrome)
        tube(g, [head + (-0.055, y, 0) for y in np.linspace(-0.20, 0.20, 5)], 0.0100, 8, chrome)
        M = rot((0, 1, 0), sg * 0.16) @ onto((-1, 0, 0))
        shape = rrect(0, 0, 0.185, 0.330, 0.075, 7)
        rows = []
        for k, d in ((0.93, -0.004), (1.0, 0.006), (1.0, 0.020), (0.92, 0.044), (0.64, 0.060), (0.25, 0.066)):
            rows.append([head + M @ np.array([x * k, -d, y * k]) for x, y in shape])
        g.mat("lemez")
        s0 = len(g.f)
        loft(g, rows, lambda p, i, k: worn(mul(BLACK, 1 + 0.20 * fbm(p, 9, 3)), 0.24 * smooth(0.0, 0.6, fbm(p, 14, 5)) + (0.2 if i == 1 else 0)), caps=(False, True))
        g.turn(s0, lambda c: c - head)
        g.mat("rubber")
        tube(g, [head + M @ np.array([x * 0.965, 0.002, y * 0.98]) for x, y in shape], 0.0075, 6, RUBBER, closed=True)
        g.mat("steel")
        s0 = len(g.f)
        q = [g.vert(head + M @ np.array([x * 0.94, 0.003, y * 0.96]), S(0.80, 0.84, 0.86)) for x, y in shape]
        g.face(q, [(0.3, 0.3)] * len(q))
        g.turn(s0, (-1, 0, 0))


def windows(g, glass):
    """Rubber round every pane, a bright strip in the rubber, the bars of the sliding halves, the panes."""
    big, small = ba.windows(0.012), ba.windows()
    for k, loop in enumerate(big):
        side = 4 <= k < len(big) - 2
        trimmed(g, loop, 0.003, 0.021, 0.013, rub, "rubber", 8)
        reveal(g, small[k], 0.002, -SKIN - 0.006, mul(YELLOW, 0.60), "lemez")
        trimmed(g, ba.windows(0.017)[k], 0.0140, 0.0046, 0.0036, lambda i, j, p: alu(p, 1.1), "alu", 6)
        if side:                                # the top third slides
            lo, hi = np.min(small[k], axis=0), np.max(small[k], axis=0)
            y = lo[1] + (hi[1] - lo[1]) * 0.66
            q = np.linspace(lo[0] + 0.010, hi[0] - 0.010, 14)
            g.mat("alu")
            tube(g, [P(a, y, -0.004) for a in q], 0.0125, 7, lambda i, j, p: alu(p, 1.05), ry=0.010, up=lambda i: normal(q[i], y), square=0.5)
            c = (lo[0] + hi[0]) / 2
            tube(g, [P(c, b, -0.006) for b in np.linspace(y, hi[1] - 0.006, 6)], 0.0105, 7, lambda i, j, p: alu(p, 1.0), ry=0.008, square=0.5)
            box(g, P(c - 0.05, y + 0.045, 0.004), (0.014, 0.034, 0.010), 0.003, None, lambda l, p: alu(p, 0.8))
            # a drip rail over it
            r = np.linspace(lo[0] - 0.05, hi[0] + 0.05, 12)
            g.mat("lemez")
            tube(g, [P(a, hi[1] + 0.062, 0.010) for a in r], [0.004] + [0.011] * 10 + [0.004], 7, lambda i, j, p: worn(mul(YELLOW, 0.94), 0.2), ry=0.012, up=lambda i: normal(r[i], hi[1]))
    # the pillar between the two halves of the windscreen
    g.mat("alu")
    tube(g, [NOSE.at(0, y, 0.004) for y in np.linspace(1.535, 2.385, 14)], 0.016, 8, lambda i, j, p: alu(p, 1.12), ry=0.011, up=lambda i: NOSE.out(0, 2.0), square=0.4)
    for k, loop in enumerate(ba.windows(0.002)):
        c = np.mean(loop, axis=0)
        lo, hi = np.min(loop, axis=0), np.max(loop, axis=0)
        m = mesh2d(loop, [], grid(np.arange(lo[0] + 0.03, hi[0], 0.085), np.arange(lo[1] + 0.03, hi[1], 0.085)), (), 0.02)
        d = edge_dist(m[0], loop)
        # clear in the middle where a sleeve has been, grimy towards the rubber
        grime = {(float(a), float(b)): 0.24 + 0.30 * smooth(0.10, 0.0, q) for (a, b), q in zip(m[0], d)}
        s0 = len(glass.f)
        lay(glass.mat("acryl"), m, lambda a, b: P(a, b, -0.002), lambda p, a, b: (0.16, 0.19, 0.18, grime[(a, b)]))
        glass.turn(s0, normal(*c))
    # the round windows' own frames, brass and with screws, as on a ship
    for sg in (-1, 1):
        trimmed(g, ba.port(sg, 0.028), 0.004, 0.020, 0.012, lambda i, j, p: mul(S(0.80, 0.60, 0.28), 1 + 0.15 * fbm(p, 9, 3)), "arany", 8, 0.4)
        for i in range(10):
            q = ba.port(sg, 0.028)[int(i * 3)]
            screw(g, P(*q, 0.0165), normal(*q), 0.0060, S(0.50, 0.36, 0.16))


def back(g, glass, kep, vil):
    """The lid over the engine, tall lamps, the plate, the ladder, the bumper; what he has to say to
    whoever is stuck behind him."""
    # the engine's lid: a seam, louvres, hinges, a latch
    a, y0, y1, r = 0.60, 0.640, 1.215, 0.055
    loop = rrect(0, (y0 + y1) / 2, 2 * a, y1 - y0, r, 6)
    seam(g, [BACK.dom(p, q) for p, q in loop + loop[:1]], 0.0052)
    g.mat("lemez")
    for z in (-0.285, 0.285):
        for i in range(6):
            y = 0.735 + i * 0.062
            q = np.linspace(z - 0.215, z + 0.215, 9)
            tube(g, [BACK.at(b, y, 0.002) for b in q], [0.006] + [0.022] * 7 + [0.006], 7, lambda i, j, p, y=y: mix(skin(p, y, 0.15), S(0.03, 0.03, 0.03), 0.75 if j in (0, 1, 6) else 0.0), ry=[0.003] + [0.013] * 7 + [0.003], up=BACK.out(z, y))
    for z in (-0.40, 0.40):
        tube(g, [BACK.at(z - 0.05, y1 + 0.004, 0.009), BACK.at(z + 0.05, y1 + 0.004, 0.009)], 0.0115, 9, lambda i, j, p: skin(p, 1.2, 0.35))
    g.mat("alu")
    box(g, BACK.at(0, y0 + 0.050, 0.012), (0.026, 0.040, 0.110), 0.008, None, lambda l, p: alu(p, 1.05))
    # lamps in the corners
    for sg in (-1, 1):
        z = sg * 0.795
        g.mat("alu")
        slab_on(g, BACK, rrect(z, 0.925, 0.136, 0.436, 0.062, 7), 0.0, 0.020, lambda p, i, k: alu(p, 1.1), 0.006)
        for b, h, col, mat in ((1.035, 0.150, None, "reflector"), (0.905, 0.085, S(0.95, 0.40, 0.03), "plastic"), (0.805, 0.085, S(0.90, 0.88, 0.84), "plastic")):
            g.mat(mat)
            slab_on(g, BACK, rrect(z, b, 0.100, h, 0.040, 6), 0.018, 0.044, col or (1, 1, 1), 0.010)
    # the plate over the lid with its lamp
    plate(g, kep, BACK.at(0, 1.405, 0.012), -1.0)
    g.mat("alu")
    box(g, BACK.at(0, 1.498, 0.022), (0.040, 0.022, 0.16), 0.006, None, lambda l, p: alu(p, 1.05))
    painted_on(kep, "hatul", BACK, 0.0, 1.652, 1.02, 12, 3, 0.0025)
    painted_on(kep, "zaszlo", BACK, -0.725, 1.655, 0.230, 4, 2, 0.0025)
    painted_on(kep, "szam", BACK, 0.725, 1.655, 0.250, 4, 2, 0.0025)
    painted_on(kep, "elozz", BACK, -0.545, 1.410, 0.420, 6, 1, 0.0025)
    # over the windows what another bus says there too, and the lamps
    painted_on(kep, "hatul1", BACK, -0.400, 2.500, 0.430, 6, 2, 0.0025)
    painted_on(kep, "hatul2", BACK, 0.365, 2.500, 0.430 * WHERE["hatul2"][2] / WHERE["hatul1"][2], 6, 2, 0.0025)
    for sg in (-1, 1):
        q = rrect(sg * 0.812, 2.500, 0.372, 0.180, 0.040, 6)
        g.mat("lemez")
        slab_on(g, BACK, q, -0.002, 0.006, lambda p, i, k: black(p), 0.002)
        for z, col in ((0.720, AMBER_LENS), (0.905, RED_LENS)):
            o = BACK.out(sg * z, 2.500)
            warning(g, vil, BACK.at(sg * z, 2.500, 0.005), (-1.0, 0.0, o[2] * 0.45), col, 0.0 if sg < 0 else 0.5)
    # the ladder up the back, between the windows; its rails hook over the edge of the roof
    g.mat("alu")
    for z in (-0.135, 0.135):
        pts = [BACK.at(z, y, 0.085) for y in np.linspace(1.83, 2.52, 7)]
        x = pts[-1][0]
        pts += [np.array([x + 0.02, 2.70, z]), np.array([x + 0.08, 2.92, z]), np.array([x + 0.20, 3.07, z]), np.array([x + 0.36, 3.10, z]), np.array([x + 0.46, 3.03, z]), np.array([x + 0.48, 2.95, z])]
        tube(g, spline(pts, 44), 0.0135, 9, chrome)
        for y in (1.90, 2.46):
            rod(g, BACK.at(z, y, 0.0), BACK.at(z, y, 0.085), 0.010, None, 8, lambda t, i, p: alu(p, 1.0))
            ringed(g, BACK.at(z, y, 0.0), BACK.out(z, y), [(0.024, 0.0), (0.024, 0.005), (0.012, 0.010)], chrome, 14)
    for y in (1.90, 2.10, 2.30, 2.50):
        c = BACK.at(0, y, 0.085)
        rod(g, c - (0, 0, 0.135), c + (0, 0, 0.135), 0.0115, None, 9, lambda t, i, p: alu(p, 1.05))
    c = BACK.at(0, 2.50, 0.085) + (0.030, 0.23, 0)
    rod(g, c - (0, 0, 0.135), c + (0, 0, 0.135), 0.0115, None, 9, lambda t, i, p: alu(p, 1.05))
    # its lower half, folded up
    for z in (-0.105, 0.105):
        tube(g, [BACK.at(z, y, 0.112) for y in (1.86, 2.36)], 0.0100, 8, chrome)
    for y in (1.88, 2.12, 2.35):
        rod(g, BACK.at(-0.105, y, 0.112), BACK.at(0.105, y, 0.112), 0.0090, None, 8, lambda t, i, p: alu(p, 1.0))
    # the bumper
    g.mat("lemez")
    ys = 0.500
    e = 0.12
    s = np.concatenate([np.linspace(-S2 + e, -S1, 12), np.linspace(-S1, S1, 20)[1:], np.linspace(S1, S2 - e, 12)[1:]])
    prof = [(-0.070, 0.012), (-0.066, 0.046), (-0.040, 0.068), (0.0, 0.074), (0.040, 0.068), (0.064, 0.050), (0.070, 0.012)]
    s0 = len(g.f)
    loft(g, [[P(q, ys + b, 0.016 + d) for b, d in prof] for q in s], lambda p, i, k: rusty(p, BLACK, 0.34, 9.0), closed=False)
    g.turn(s0, lambda c: (c[0] + 3.0, (c[1] - ys) * 7, c[2]))
    g.mat("rubber")
    tube(g, [P(q, ys + 0.010, 0.090) for q in s[2:-2]], 0.017, 7, rub, ry=0.008, up=lambda i: normal(s[i + 2], ys), square=0.5)
    # the socket he is plugged in by, on the yard's side
    g.mat("plastic")
    slab_on(g, BACK, rrect(0.500, 1.420, 0.110, 0.130, 0.022, 5), 0.0, 0.022, S(0.84, 0.83, 0.78), 0.004)
    slab_on(g, BACK, rrect(0.500, 1.436, 0.086, 0.078, 0.016, 5), 0.021, 0.032, S(0.30, 0.42, 0.55), 0.004)


def sides(g, kep):
    """Flaps, vents, reflectors along the skirts; the name on both sides."""
    for sg, wall in ((-1, FAR), (1, YARD)):
        for x in (-3.36, -1.45, 1.10, 3.72 if sg < 0 else 1.32):      # amber side lights
            if sg > 0 and x == 1.10:
                continue
            g.mat("alu")
            slab_on(g, wall, rrect(x, 0.930, 0.106, 0.060, 0.024, 5), 0.0, 0.009, lambda p, i, k: alu(p, 1.05), 0.003)
            g.mat("plastic")
            slab_on(g, wall, rrect(x, 0.930, 0.084, 0.040, 0.016, 5), 0.008, 0.021, S(0.93, 0.40, 0.04), 0.005)
        # the luggage flaps under the floor: seams, a handle each
        for x0, x1 in ((-1.62, -0.66), (-0.62, 0.36), (0.40, 1.36)):
            q = rrect((x0 + x1) / 2, SMALL_Y, x1 - x0, 0.230, 0.030, 4)
            seam(g, cut(wall, q + q[:1]), 0.0036)
            g.mat("alu")
            c = (x0 + x1) / 2
            box(g, wall.at(c, 0.578, 0.006), (0.100, 0.022, 0.012), 0.005, None, lambda l, p: alu(p, 1.08))
    # the diesel's filler on the far side, a grating for the heater on the yard's
    g.mat("lemez")
    slab_on(g, FAR, rrect(-3.18, SMALL_Y, 0.19, 0.19, 0.05, 6), 0.0005, 0.005, lambda p, i, k: skin(p, 0.665, 0.05), 0.002)
    ringed(g, FAR.at(-3.11, SMALL_Y, 0.003), FAR.out(-3.11, SMALL_Y), [(0.013, 0.0), (0.013, 0.008), (0.008, 0.011), (0.0, 0.011)], chrome, 14, "alu")
    for wall, name, x, fl in ((FAR, "nev2", 0.0, True), (YARD, "nev", -0.13, False)):
        painted_on(kep, name, wall, x, NAME_Y, 1.92, 24, 6, 0.0025, flip=fl)
        painted_on(kep, "alcim", wall, x, SMALL_Y, 2.46, 24, 2, 0.0025, flip=fl)
        painted_on(kep, "szam", wall, -3.00, NAME_Y, 0.300, 4, 2, 0.0025, flip=fl)


def wheel(g, x, z, sg, front, turn=0.0, wide=1.0):
    """A coach's wheel: a ribbed tyre, a cream rim with hand holes, nuts; bright spiral caps in front."""
    c = np.array([x, WHEEL_Y, sg * z])
    M = onto((0, 0, sg)) @ rot((0, 1, 0), turn)
    R, w = WHEEL_Y + 0.004, 0.125
    g.mat("rubber")
    mudc = S(0.30, 0.245, 0.17)
    tc = lambda t, k, p: mix(mul(RUBBER, 1.15 + 0.25 * fbm(p, 10, 2)), mudc, 0.62 * smooth(-0.1, 0.5, fbm(p, 6, 5 + x)) * (1.0 if 3 <= k <= 9 else 0.60))
    prof = [(0.290, 0.0), (0.318, 0.026), (0.390, 0.034), (0.465, 0.020), (R - 0.008, -0.014), (R, -0.042), (R, -0.085), (R - 0.013, -0.088), (R - 0.013, -0.104), (R, -0.107), (R, -0.150), (R - 0.013, -0.153), (R - 0.013, -0.169), (R, -0.172), (R, -0.215), (R - 0.008, -0.236), (0.46, -0.262), (0.31, -0.262)]
    prof = [(a, b if b > -0.05 else -0.05 + (b + 0.05) * wide) for a, b in prof]
    lathe(g, prof, 96, tc, c, M, rmod=lambda t, k: (0.0065 if int(t / TAU * 96 + 0.5 + (k > 9)) // 2 % 2 else -0.0045) if k in (4, 5, 14, 15) else 0.0, close=False)
    g.mat("lemez")
    rc = lambda t, k, p: rusty(p, CREAM, 0.55, x)
    if front:
        lathe(g, [(0.300, -0.004), (0.306, 0.008), (0.298, 0.014), (0.282, 0.004), (0.272, -0.046), (0.200, -0.030), (0.172, 0.006), (0.150, 0.014), (0.0, 0.014)], 48, rc, c, M, close=False)
    else:                                       # twins: the rim is dished deep
        lathe(g, [(0.300, -0.004), (0.306, 0.008), (0.298, 0.014)], 48, rc, c, M, close=False)
        s0 = len(g.f)
        lathe(g, [(0.298, 0.014), (0.282, 0.004), (0.272, -0.120), (0.200, -0.135), (0.150, -0.130), (0.0, -0.130)], 48, rc, c, M, close=False)
        front_of = c + M @ np.array([0, 0.30, 0])
        g.turn(s0, lambda m: front_of - m)
    deep = 0.0 if front else -0.122
    g.mat("black")
    for i in range(10):
        a = TAU * i / 10 + 0.2
        r = 0.236
        y = -0.0365 if front else -0.1255
        q = rot((0, 1, 0), -a - math.pi / 2)
        ringed(g, c + M @ np.array([math.cos(a) * r, y, math.sin(a) * r]), M @ np.array([0, 1.0, 0]), [(0.026, 0.0), (0.024, 0.004), (0.0, 0.004)], S(0.04, 0.038, 0.035), 14)
    g.mat("iron")
    for i in range(10):
        a = TAU * i / 10
        p = c + M @ np.array([math.cos(a) * 0.150, (0.014 if front else -0.131), math.sin(a) * 0.150])
        o = M @ np.array([0, 1.0, 0])
        rod(g, p, p + o * 0.016, 0.0145, None, 6, lambda t, i, p: rusty(p, S(0.42, 0.40, 0.37), 0.5, 4), 0.003)
        rod(g, p + o * 0.012, p + o * 0.026, 0.0070, None, 8, S(0.40, 0.38, 0.35), 0.002)
    g.mat("alu")
    if front:
        lathe(g, [(0.126, 0.012), (0.128, 0.030), (0.118, 0.044), (0.088, 0.058), (0.046, 0.067), (0.0, 0.070)], 40, lambda t, k, p: alu(p, 1.12), c, M, close=False)
        sp = []
        for t in np.linspace(0, 1, 46):
            r = 0.108 * (1 - t) ** 0.85 + 0.005
            a = t * TAU * 2.6
            sp.append(c + M @ np.array([math.cos(a) * r, float(np.interp(r, [0, 0.046, 0.088, 0.118], [0.071, 0.068, 0.059, 0.045])) + 0.0012, math.sin(a) * r]))
        tube(g, sp, np.linspace(0.0064, 0.0034, 46), 6, lambda i, j, p: alu(p, 0.75), ry=0.0036, up=M @ np.array([0, 1.0, 0]))
    else:
        lathe(g, [(0.108, -0.131), (0.110, -0.030), (0.100, -0.008), (0.070, 0.002), (0.0, 0.004)], 36, lambda t, k, p: rusty(p, S(0.45, 0.43, 0.40), 0.5, 6), c, M, close=False)


def under(g):
    """Axles, springs, the exhaust, mud flaps: what shows between the wheels."""
    g.mat("black")
    dk = lambda i, j, p: rusty(p, S(0.12, 0.11, 0.10), 0.5, 4)
    for x in AXLES:
        rod(g, (x, WHEEL_Y, -1.0), (x, WHEEL_Y, 1.0), 0.050, None, 12, S(0.10, 0.09, 0.08))
        for z in (-0.46, 0.46):
            for k in range(4):
                L = 0.52 - k * 0.10
                tube(g, [(x + t * L, WHEEL_Y - 0.075 + 0.055 * t * t - 0.011 * k, z) for t in np.linspace(-1, 1, 9)], 0.034, 4, dk, ry=0.0050, up=(0, 1, 0), square=1.0, caps="flat")
    for z in (-0.40, 0.40):
        box(g, (0, 0.335, z), (7.3, 0.11, 0.07), 0.006, None, S(0.11, 0.10, 0.09))
    # the floor from below
    m = mesh2d(ba.floor_ring(0.56, -0.010), [], (), (), 0.02)
    s0 = len(g.f)
    lay(g, m, lambda x, z: (x, 0.560, z), lambda p, x, z: rusty((x, 0.5, z), S(0.12, 0.11, 0.10), 0.4, 7))
    g.turn(s0, (0, -1, 0))
    g.mat("iron")
    tube(g, spline([(-1.2, 0.27, -0.70), (-2.2, 0.26, -0.74), (-3.0, 0.27, -0.80), (-3.6, 0.285, -0.84), (-3.86, 0.290, -0.85)], 26), 0.032, 10, dk, caps="flat")
    ringed(g, (-3.84, 0.290, -0.850), (-1, 0, 0), [(0.036, -0.10), (0.042, -0.02), (0.042, 0.050), (0.036, 0.052), (0.034, 0.0)], chrome, 18, "alu")
    g.mat("rubber")
    for sg in (-1, 1):
        for x in AXLES:
            w = 0.30 if x > 0 else 0.44
            box(g, (x - ARCH - 0.035, 0.315, sg * (1.17 - w / 2)), (0.014, 0.33, w), 0.004, rot((0, 0, 1), 0.05), lambda l, p: mix(S(0.075, 0.074, 0.07), S(0.30, 0.245, 0.17), 0.60 * smooth(-0.2, 0.4, fbm(p, 9, 3)) * smooth(0.44, 0.20, p[1])))


# ------------------------------------------------------------------ the hatch and the door

def opening(g):
    """The frames of the hatch and the doorway."""
    h, d = cut(YARD, ba.hatch(0.012)), cut(YARD, ba.door(0.012))
    trimmed(g, h, 0.003, 0.022, 0.0060, lambda i, j, p: alu(p), "alu", 8, 0.7)
    trimmed(g, cut(YARD, ba.hatch(-0.003)), -0.006, 0.0080, 0.0090, rub, "rubber", 6)
    reveal(g, cut(YARD, ba.hatch()), 0.002, -SKIN - 0.012, lambda p, i, k: mul(S(0.80, 0.75, 0.60), 0.9 + 0.15 * fbm(p, 5, 3)), "painted")
    trimmed(g, d, 0.003, 0.020, 0.011, rub, "rubber", 8)
    trimmed(g, cut(YARD, ba.door(0.032)), 0.002, 0.0070, 0.0050, lambda i, j, p: alu(p, 1.08), "alu", 7, 0.4)
    reveal(g, cut(YARD, ba.door()), 0.002, -SKIN - 0.012, lambda p, i, k: skin((p[0], p[1], 0.9), p[1], 0.10), "lemez")
    # the sill: ribbed aluminium, a yellow edge
    x0, x1, y0, _ = DOOR
    g.mat("alu")
    box(g, ((x0 + x1) / 2, y0 - 0.002, 1.165), (x1 - x0 - 0.01, 0.036, 0.110), 0.004, None, lambda l, p: alu(p, 0.95))
    for i in range(6):
        box(g, ((x0 + x1) / 2, y0 + 0.0185, 1.125 + i * 0.015), (x1 - x0 - 0.05, 0.005, 0.0055), 0.0015, None, lambda l, p: alu(p, 0.80))
    g.mat("rubber")
    box(g, ((x0 + x1) / 2, y0 + 0.006, 1.2225), (x1 - x0 - 0.01, 0.026, 0.012), 0.003, None, S(0.88, 0.62, 0.08))


def ajto():
    """The folding door, both halves folded back to the front post."""
    g, glass = Geo(), Geo()
    x0, x1, y0, y1 = DOOR
    W, H = (x1 - x0) / 2 - 0.012, y1 - y0 - 0.050
    t = 0.030

    def half(M, at, seed, handle):
        """One half in the xy plane: x 0..W from its hinge, y 0..H."""
        s0, s1 = len(g.v), len(glass.v)
        loop = rrect(W / 2, H / 2, W, H, 0.055, 6)
        up, low = rrect(W / 2, 1.215, W - 0.118, 1.050, 0.070, 7), rrect(W / 2, 0.390, W - 0.118, 0.420, 0.055, 6)
        for f, z in ((1, t / 2), (-1, -t / 2)):
            g.mat("lemez")
            m = mesh2d(loop, [up, low], grid(np.arange(0.03, W, 0.05), np.arange(0.04, H, 0.08)), (), 0.012)
            f0 = len(g.f)
            lay(g, m, lambda x, y, z=z: (x, y, z), lambda p, x, y, f=f: worn(mul(YELLOW, 1 + 0.08 * fbm((x, y, seed), 4, seed)), 0.18 + 0.5 * smooth(0.02, 0.0, min(x, W - x, y)) + 0.35 * math.exp(-((y - 0.95) / 0.10) ** 2) * smooth(0.10, 0.0, abs(x - W + 0.03))))
            g.turn(f0, (0, 0, f))
            for q in (up, low):
                g.mat("rubber")
                tube(g, [(x, y, z) for x, y in q], 0.0135, 8, rub, closed=True, ry=0.0085, up=(0, 0, f))
            g.mat("alu")
            board(g, (0.03, 0.090, z + f * 0.002), (W - 0.03, 0.090, z + f * 0.002), 0.120, 0.004, (0, 1, 0), lambda q, x, p: alu(p, 0.95), 0.0010, 2)
        g.mat("lemez")
        f0 = len(g.f)
        loft(g, [[(x, y, z) for x, y in loop] for z in (-t / 2, t / 2)], lambda p, i, k: worn(mul(YELLOW, 0.8), 0.5))
        g.turn(f0, lambda c: (c[0] - W / 2, c[1] - H / 2, 0))
        g.mat("rubber")                         # the soft lips the two halves meet with
        for x in (0.0, W):
            tube(g, [(x, y, 0) for y in np.linspace(0.06, H - 0.06, 6)], 0.0125, 7, RUBBER, ry=0.010)
        for q in (up, low):
            m = mesh2d(q, [], grid(np.arange(0.06, W, 0.09), np.arange(0.1, H, 0.10)), (), 0.02)
            d = edge_dist(m[0], q)
            gr = {(float(a), float(b)): 0.22 + 0.30 * smooth(0.09, 0.0, e) for (a, b), e in zip(m[0], d)}
            f0 = len(glass.f)
            lay(glass.mat("acryl"), m, lambda x, y: (x, y, 0.0), lambda p, x, y: (0.16, 0.19, 0.18, gr[(x, y)]))
            glass.turn(f0, (0, 0, 1))
        if handle:                              # a grab rail across the glass
            g.mat("alu")
            for f in (-1, 1):
                q = spline([(0.050, 0.700, f * t / 2), (0.052, 0.706, f * 0.052), (0.085, 0.735, f * 0.060), (W - 0.085, 1.105, f * 0.060), (W - 0.052, 1.134, f * 0.052), (W - 0.050, 1.140, f * t / 2)], 26)
                tube(g, q, 0.0125, 9, chrome)
        g.move(M, at, s0)
        glass.move(M, at, s1)
    z = ba.hw_(1.4)
    # the first half hangs on the post, the second lies folded against it
    half(rot((0, 1, 0), -math.pi / 2 + 0.10), (x1 - 0.034, y0 + 0.028, z + 0.004), 2.0, True)
    half(rot((0, 1, 0), -math.pi / 2 - 0.02), (x1 - 0.098, y0 + 0.028, z + 0.002), 5.0, False)
    g.mat("iron")
    for y in (y0 + 0.20, (y0 + y1) / 2, y1 - 0.16):
        rod(g, (x1 - 0.034, y - 0.05, z + 0.004), (x1 - 0.034, y + 0.05, z + 0.004), 0.013, None, 10, S(0.30, 0.29, 0.27))
        c = np.array([x1 - 0.066, y, z + W - 0.004])
        rod(g, c - (0, 0.04, 0), c + (0, 0.04, 0), 0.012, None, 10, S(0.30, 0.29, 0.27))
    # the arm that works them, up under the lintel
    g.mat("alu")
    tube(g, spline([(x0 + 0.10, y1 - 0.045, 1.055), (x0 + 0.42, y1 - 0.050, 1.090), (x1 - 0.070, y1 - 0.060, z + 0.160)], 14), 0.0105, 8, chrome)
    return [build("busz_ajto", g, 42.0), build("busz_ajto_uveg", glass, 60.0, merge=1e-5)]


def on_flap(x, d, up=0.0):
    """A place on the open flap: d out from the hinge, up off its lower side."""
    a = FLAP[1]
    y0, z0 = HATCH[3] + 0.012, ba.hw_(HATCH[3]) + 0.004
    return np.array([x, y0 + math.sin(a) * d + math.cos(a) * up, z0 + math.cos(a) * d - math.sin(a) * up])


SAIL, STRIPE = S(0.93, 0.90, 0.82), S(0.64, 0.120, 0.085)


def csapo():
    """The side of the bus that swings up into a roof over the counter; the striped valance, the bulbs."""
    g, v, izz = Geo(), Geo(), Geo()
    x0, x1, _, _ = HATCH
    D, A = FLAP
    xm, W = (x0 + x1) / 2, x1 - x0 - 0.016
    t = 0.032
    loop = rrect(xm, D / 2, W, D, 0.055, 5)
    # the outer skin keeps the bus's paint
    was = lambda p, d: skin((p[0], HATCH[3] - d * 0.98, 1.19), HATCH[3] - d * 0.98, 0.05)
    g.mat("lemez")
    m = mesh2d(loop, [], grid(np.arange(x0 + 0.06, x1, 0.12), np.arange(0.06, D, 0.10)), (), 0.03)
    s0 = len(g.f)
    lay(g, m, lambda a, b: on_flap(a, b, t), lambda p, a, b: was(p, b))
    g.turn(s0, (0, 1, 0))
    s0 = len(g.f)
    mid = on_flap(xm, D / 2, t / 2)
    loft(g, [[on_flap(a, b, t) for a, b in loop], [on_flap(a, b, 0) for a, b in loop]], lambda p, i, k: mul(YELLOW, 0.8))
    g.turn(s0, lambda c: c - mid)
    g.mat("alu")
    tube(g, [on_flap(a, b, t * 0.5) for a, b in loop], 0.0090, 8, lambda i, j, p: alu(p), closed=True, ry=0.021, up=on_flap(0, 0, 1) - on_flap(0, 0, 0), square=0.6)
    tube(g, [on_flap(a, 0.002, t + 0.004) for a in np.linspace(x0 + 0.03, x1 - 0.03, 20)], 0.0110, 8, lambda i, j, p: alu(p, 0.95))
    # underneath: striped canvas on laths
    n = 23
    pw = W / n
    for i in range(n):
        a = x0 + 0.008 + pw * i
        c = STRIPE if i % 2 == 0 else SAIL
        g.mat("vaszon")
        q = [[g.vert(on_flap(a + pw * u, 0.010 + (D - 0.02) * w, -0.004 - 0.012 * math.sin(math.pi * ((w * 4) % 1.0)) * (0.7 + 0.3 * math.sin(a * 5))), mul(c, 0.92 + 0.06 * fbm((a + pw * u, w * 3, 1), 3, 4))) for w in np.linspace(0, 1, 17)] for u in (0, 1)]
        s0 = len(g.f)
        for k in range(16):
            g.face((q[0][k], q[1][k], q[1][k + 1], q[0][k + 1]), [(a, k * 0.06), (a + pw, k * 0.06), (a + pw, k * 0.06 + 0.06), (a, k * 0.06 + 0.06)])
        g.turn(s0, (0, -1, 0))
    g.mat("wood")
    for k in range(5):
        b = 0.012 + (D - 0.024) * k / 4
        board(g, on_flap(x0 + 0.02, b, -0.012), on_flap(x1 - 0.02, b, -0.012), 0.026, 0.016, on_flap(0, 1, 0) - on_flap(0, 0, 0), lambda q, x, p: mul(S(0.62, 0.46, 0.29), 1 + 0.14 * fbm((p[0] * 1.5, q * 6, 1), 2, 6)), 0.003, 20)
    # --- the props: a rod in a tube with a thumb screw
    for x in (x0 + 0.050, xm - 0.72, xm + 0.72, x1 - 0.050):
        a = np.array([x, HATCH[2] - 0.115, ba.hw_(HATCH[2]) + 0.012])
        b = on_flap(x, D * 0.80, -0.024)
        d = unit(b - a)
        g.mat("steel")
        rod(g, a, a + (b - a) * 0.56, 0.0115, None, 12, S(0.56, 0.56, 0.55))
        rod(g, a + (b - a) * 0.54, b, 0.0078, None, 10, S(0.68, 0.68, 0.67))
        c = a + (b - a) * 0.56
        rod(g, c - d * 0.018, c + d * 0.012, 0.0160, None, 12, S(0.50, 0.50, 0.49))
        rod(g, c, c + (0.030, 0, 0), 0.0046, None, 8, S(0.60, 0.60, 0.59))
        box(g, c + (0.036, 0, 0), (0.007, 0.028, 0.013), 0.002, None, S(0.60, 0.60, 0.59))
        for p, nn in ((a, (0, 0, 1)), (b, on_flap(0, 0, 1) - on_flap(0, 0, 0))):
            nn = np.asarray(nn, float)
            rod(g, p - nn * 0.016, p + nn * 0.010, 0.0145, None, 12, S(0.52, 0.52, 0.51))
    # --- the valance: a scallop to each stripe
    from soft import sheet
    v.mat("vaszon")
    e = on_flap(0, D, 0.0)
    for i in range(n):
        a = x0 + 0.008 + pw * i
        c = STRIPE if i % 2 == 0 else SAIL

        def fn(u, w, a=a):
            x = a + pw * u
            drop = 0.100 + 0.066 * math.sin(math.pi * u) ** 0.8
            z = e[2] + 0.018 + 0.010 * math.sin(math.pi * u) * w + 0.012 * w * w + 0.006 * math.sin(x * 5.1) * w
            return (x, e[1] + 0.012 - drop * w, z)
        sheet(v, fn, 9, 6, lambda q, u, w, side, c=c, i=i: mix(mul(c, (0.96 + 0.05 * fbm(q, 7, i)) * (0.90 + 0.10 * smooth(0, 0.3, w))), S(0.36, 0.40, 0.24), 0.20 * smooth(0.0, 0.6, fbm(q, 4, 9))), 0.0018, "vaszon", close=False)
        tube(v, [np.array(fn(u, 1.0)) for u in np.linspace(0.0, 1.0, 11)], 0.0036, 6, SAIL if i % 2 == 0 else STRIPE, caps="flat")
    v.mat("alu")
    board(v, (x0 + 0.01, e[1] + 0.006, e[2] + 0.0215), (x1 - 0.01, e[1] + 0.006, e[2] + 0.0215), 0.016, 0.004, (0, 1, 0), lambda q, x, p: alu(p, 0.95), 0.001, 6)
    # --- bulbs on a wire along the front
    izz.mat("izzo")
    g.mat("rubber")
    posts = np.linspace(x0 + 0.03, x1 - 0.03, 9)
    wire = []
    for k in range(8):
        for q in np.linspace(0, 1, 11)[(1 if k else 0):]:
            x = posts[k] + (posts[k + 1] - posts[k]) * q
            wire.append((x, e[1] - 0.004 - 0.080 * 4 * q * (1 - q), e[2] + 0.036 + 0.006 * math.sin(x * 9)))
    tube(g, wire, 0.0034, 5, S(0.05, 0.055, 0.05))
    for x in posts:
        rod(g, (x, e[1] + 0.010, e[2] + 0.018), (x, e[1] - 0.003, e[2] + 0.038), 0.0028, None, 6, S(0.60, 0.60, 0.58))
    Q = np.array(wire)
    for k in range(25):
        x = x0 + 0.115 + (x1 - x0 - 0.23) * k / 24
        c = Q[int(np.argmin(np.abs(Q[:, 0] - x)))] - (0, 0.004, 0)
        rod(g, c, c - (0, 0.030, 0), 0.0098, 0.0110, 10, S(0.06, 0.06, 0.055))
        rr = 0.0195
        lathe(izz, [(0.0, -0.030 - rr * 2.1), (rr * 0.62, -0.030 - rr * 1.86), (rr, -0.030 - rr * 1.10), (rr * 0.74, -0.030 - rr * 0.36), (rr * 0.50, -0.030)], 12, (1, 1, 1), c, close=False)
    # --- the ledge under the hatch on turned iron brackets
    from shed import iron
    g.mat("wood")
    oak = lambda q, x, p: mix(mul(S(0.52, 0.38, 0.24), 1 + 0.16 * fbm((p[0] * 1.5, q * 8, 1), 2, 6)), S(0.40, 0.38, 0.33), 0.45 * smooth(-0.1, 0.6, fbm(p, 4.0, 5)))
    zw = ba.hw_(1.46)
    for dz, w in ((0.066, 0.108), (0.180, 0.108)):
        board(g, (x0 - 0.02, HATCH[2] - 0.034, zw + dz), (x1 + 0.02, HATCH[2] - 0.034, zw + dz), w, 0.030, (0, 0, 1), oak, 0.005, 24, 0.0006, 3.0 + dz, wear=0.2)
    g.mat("iron")
    for x in np.linspace(x0 + 0.26, x1 - 0.26, 6):
        y = HATCH[2] - 0.052
        tube(g, [(x, y, zw + 0.010), (x, y, zw + 0.215)], 0.012, 6, lambda i, j, p: iron(p, 3), ry=0.0032, up=(0, 1, 0), square=0.8, caps="flat")
        tube(g, [(x, y + 0.002, zw + 0.012), (x, y - 0.150, zw + 0.016)], 0.012, 6, lambda i, j, p: iron(p, 3), ry=0.0032, up=(0, 0, 1), square=0.8, caps="flat")
        tube(g, spline([(x, y - 0.145, zw + 0.018), (x, y - 0.100, zw + 0.032), (x, y - 0.060, zw + 0.088), (x, y - 0.040, zw + 0.140), (x, y - 0.008, zw + 0.178), (x, y - 0.004, zw + 0.200)], 18), 0.0055, 7, lambda i, j, p: iron(p, 4))
        sp = [(x, y - 0.040 + math.cos(a) * r, zw + 0.058 + math.sin(a) * r) for a, r in ((i / 30 * TAU * 1.7 + 2.2, 0.029 * (1 - i / 36)) for i in range(31))]
        tube(g, sp, 0.0042, 6, lambda i, j, p: iron(p, 5))
    # --- the porch lamp over the door: a bulkhead light in its cage, a drip rail
    cx, cy = (DOOR[0] + DOOR[1]) / 2, 2.640
    s0, s1 = len(g.v), len(izz.v)
    from shed import slab
    g.mat("black")
    slab(g, rrect(0, 0, 0.220, 0.112, 0.048, 6), 0.0, 0.026, S(0.09, 0.10, 0.10), 0.004)
    f0 = len(izz.f)
    loft(izz, [[(x, y, d) for x, y in rrect(0, 0, 0.180 * k, 0.078 * k, 0.036 * k, 6)] for k, d in ((1.0, 0.024), (0.98, 0.040), (0.84, 0.052), (0.5, 0.058))], (1, 1, 1), caps=(False, True))
    izz.turn(f0, lambda q: (q[0], q[1], 0.05))
    for x in (-0.05, 0.0, 0.05):
        tube(g, spline([(x, -0.047, 0.024), (x, -0.038, 0.056), (x, 0.0, 0.066), (x, 0.038, 0.056), (x, 0.047, 0.024)], 12), 0.0030, 6, S(0.09, 0.10, 0.10))
    tube(g, spline([(-0.102, 0, 0.024), (-0.086, 0, 0.056), (0, 0, 0.069), (0.086, 0, 0.056), (0.102, 0, 0.024)], 14), 0.0030, 6, S(0.09, 0.10, 0.10))
    f = 0.10
    at = ba.roof_ring(PER - (S2 + (cx - ba.xb_(YR) - ba.rb_(YR))), f)
    tilt = rot((1, 0, 0), -0.16)
    g.move(tilt, (cx, cy, at[2] + 0.001), s0)
    izz.move(tilt, (cx, cy, at[2] + 0.001), s1)
    return [build("busz_csapo", g, 42.0), build("busz_csipke", v, 60.0), build("busz_izzok", izz, 60.0)]


def stop():
    """The arm on the driver's side with its red octagon, folded back flat: the hinge at the origin, the
    bus's side at z = 0 behind it, the arm along -x. scripts/stop_arm.gd swings it out."""
    g = Geo()
    cx, R, d = -0.275, 0.190, -0.048              # the octagon: its middle, half its width, how far off the side
    g.mat("lemez")
    box(g, (0.006, 0, -0.006), (0.070, 0.300, 0.012), 0.004, None, lambda l, p: black(p))
    for y in (-0.110, 0.110):
        rod(g, (0, y - 0.034, d + 0.018), (0, y + 0.034, d + 0.018), 0.0130, None, 12, lambda t, i, p: black(p, 1.1), 0.002)
        box(g, (0.0, y, -0.018), (0.020, 0.044, 0.026), 0.004, None, lambda l, p: black(p))
        tube(g, [(0.0, y, d + 0.018), (-0.050, y, d + 0.010), (cx + 0.10, y * 0.80, d + 0.010), (cx - 0.06, y * 0.74, d + 0.010)], 0.0115, 7, lambda i, j, p: black(p), ry=0.0050, up=(0, 0, 1), square=0.6, caps="flat")
    k = R / math.cos(math.pi / 8)
    loop = [(cx + k * math.cos(math.pi / 8 + i * math.pi / 4), k * math.sin(math.pi / 8 + i * math.pi / 4)) for i in range(8)]
    s0 = len(g.f)
    loft(g, [[(x, y, d + t) for x, y in loop] for t in (-0.004, 0.004)], lambda p, i, k: S(0.60, 0.60, 0.58), caps=(True, True))
    g.turn(s0, lambda c: (c[0] - cx, c[1], (c[2] - d) * 40))
    for way in (-1.0, 1.0):
        flat_sheet(g, "stop", (cx, 0, d + way * 0.0046), (way, 0, 0), (0, 1, 0), 2 * R)
        for y, turn in ((0.128, 0.0), (-0.128, 0.5)):
            lathe(g.mat("rubber"), [(0.034, 0.0), (0.034, 0.008), (0.029, 0.010)], 20, RUBBER, (cx, y, d + way * 0.004), onto((0, 0, way)), close=False)
            lathe(g.mat("busz_villogo"), [(0.030, 0.006), (0.026, 0.013), (0.014, 0.018), (0.0, 0.019)], 18, RED_LENS + (turn,), (cx, y, d + way * 0.004), onto((0, 0, way)), close=False)
    return [build("busz_stop", g, 42.0, weighted=False)]


def busz():
    g, glass, kep, lit, vil = body(), Geo(), Geo(), Geo(), Geo()
    trims(g)
    windows(g, glass)
    nose(g, glass, kep, lit, vil)
    mirrors(g)
    back(g, glass, kep, vil)
    sides(g, kep)
    opening(g)
    g2 = Geo()
    under(g2)
    for sg in (-1, 1):
        wheel(g2, AXLES[0], 1.105, sg, True, 0.4 + sg)
        wheel(g2, AXLES[1], 1.140, sg, False, 1.1 + sg, 0.79)
        wheel(g2, AXLES[1], 0.908, sg, False, 0.2 + sg, 0.79)
    return [build("busz", g, 42.0, merge=1e-5), build("busz_alvaz", g2, 42.0), build("busz_uveg", glass, 60.0, merge=1e-5), build("busz_kepek", kep, 60.0, weighted=False), build("busz_cel", lit, 60.0, weighted=False), build("busz_villogo", vil, 60.0, weighted=False)]


OUTSIDE = [busz, stop, ajto, csapo]


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    parts = [("kint", OUTSIDE)]
    for mod, name in (("busz_bent", "bent"), ("busz_udvar", "udvar")):
        if os.path.exists(os.path.join(HERE, mod + ".py")):
            parts.append((name, __import__(mod).ALL))
    done = {}
    for group, fns in parts:
        for fn in fns:
            if not ONLY or group in ONLY or fn.__name__ in ONLY:
                done[fn.__name__] = fn()
    clear = ("uveg", "kepek", "feny", "izzo", "cel", "korte", "parazs", "villogo", "stop")
    every = [o for v in done.values() for o in v]
    solid = [o for o in every if not any(c in o.name for c in clear)]
    for o in solid:
        if o.name == "busz":
            bake_ao([o], 0.72, 16, 0.26, 0.14)
        else:
            bake_ao([o], 0.80, 16, 0.22, 0.14)
    for o in every:
        print("part %-18s %6d tris  %s" % (o.name, tris(o), [m.name for m in o.data.materials]))
    export(OUT, every)
    print("exported", OUT)


if __name__ == "__main__":
    main()
