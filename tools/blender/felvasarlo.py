"""The snail buyer's van and everything round it: the van from outside (this file), what is in it and
on its counter (felvasarlo_bent.py), the snail and the board on its roof (felvasarlo_teto.py).

  blender -b --factory-startup --python tools/blender/felvasarlo.py -- assets/props/felvasarlo.glb [part ...]

Origin on the ground under the middle of the van, front +x, the counter on the -z side. The shape and
the paint are in kocsi_alak.py; words and pictures come from tools/kocsi_kepek.py.
"""
import json
import math
import os
import sys

import bpy
import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import kocsi_alak as ka
from kocsi_alak import (ALU, ARCH, AXLES, BACK, BAND, COCOA, CREAM, FAR, FLOOR, HATCH, HONEY, MID, NOSE, PER, RUBBER, S1, S2, S3, S4, SHOP, SKIN, WHEEL_Y, Y0, YR,
                        P, alu, normal, roof_ring, roof_y, rusty, skin)
from shapes import S, TAU, Geo, bake_ao, board, box, build, edge_dist, export, fbm, lathe, lay, loft, mesh2d, mix, mul, rod, rot, rrect, screw, smooth, spline, tris, tube, unit, worn

ARGS = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
OUT, ONLY = (ARGS[0] if ARGS else "/tmp/felvasarlo.glb"), ARGS[1:]
HERE = os.path.dirname(os.path.abspath(__file__))
WHERE = json.load(open(os.path.join(HERE, "kocsi.json")))           # the painted pieces: name -> x, y, w, h in pixels

rub = lambda i, j, p: mul(RUBBER, 1 + 0.25 * fbm(p, 12, 4))
LAMP = (0.535, 0.645)                           # a headlamp: how far round from the middle, how high
COIL = 0.195                                    # where the band leaves the belt to wind round it


def region(name):
    x, y, w, h = WHERE[name]
    W, H = WHERE["_"]
    return x / W, 1 - (y + h) / H, (x + w) / W, 1 - y / H


def painted_on(g, name, wall, a, b, w, nu=8, nv=2, off=0.0022, flip=False):
    """A painted piece w wide laid on the body, its middle at (a, b) of a wall. flip where the wall's
    own first axis runs to the left as you look at it."""
    u0, v0, u1, v1 = region(name)
    h = w * WHERE[name][3] / WHERE[name][2]
    g.mat("kocsi")
    ids = []
    for i in range(nu + 1):
        for j in range(nv + 1):
            u, v = i / nu, j / nv
            x = (u - 0.5) * w * (-1 if flip else 1)
            ids.append(g.vert(wall.at(a + x, b + (v - 0.5) * h, off), (1, 1, 1)))
    k = lambda i, j: ids[i * (nv + 1) + j]
    s0 = len(g.f)
    for i in range(nu):
        for j in range(nv):
            q = [(i, j), (i + 1, j), (i + 1, j + 1), (i, j + 1)]
            g.face([k(*c) for c in q], [(u0 + (u1 - u0) * c[0] / nu, v0 + (v1 - v0) * c[1] / nv) for c in q])
            g.set[len(g.f) - 1] = True
    g.turn(s0, wall.out(a, b))
    return h


def flat_sheet(g, name, at, U, V, w, mat="kocsi", nu=1, nv=1, bend=None):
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
    t = np.asarray(t, float)
    u = np.cross(t, n)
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


# ------------------------------------------------------------------ the sheet metal

def steps():
    """The same places along the upper edge of the sides and round the roof."""
    out = list(np.linspace(0, S1, 14)) + list(np.linspace(S1, S2, 6))[1:] + list(np.linspace(S2, S3, 62))[1:] + list(np.linspace(S3, S4, 14))[1:] + list(np.linspace(S4, MID, 10))[1:]
    return np.array(out + [PER - s for s in out[-2::-1]])


EDGE = steps()


def body():
    g = Geo().mat("lemez")
    low = [(s, Y0) for s in EDGE]
    rows = np.concatenate([np.arange(Y0 + 0.045, BAND - 0.03, 0.055), np.arange(BAND + 0.055, YR - 0.02, 0.060)])
    left = [(0.0, y) for y in sorted(list(rows) + [BAND - 0.012, BAND + 0.012])]
    outline = low + [(PER, y) for _, y in left] + [(s, YR) for s in EDGE[::-1]] + left[::-1]
    holes = ka.openings() + [ka.arch(sg, x) for sg in (-1, 1) for x in AXLES]
    lines = [[(s, BAND + d) for s in EDGE[1:-1]] for d in (-0.012, 0.012)]
    m = mesh2d(outline, holes, grid(EDGE[1:-1], rows), lines, 0.017)
    near = np.minimum.reduce([edge_dist(m[0], h) for h in holes[-4:]])
    near = {(float(p[0]), float(p[1])): 0.34 * smooth(0.10, 0.0, d) for p, d in zip(m[0], near)}
    s0 = len(g.f)
    lay(g, m, lambda s, y: P(s, y), lambda p, s, y: skin(p, y, near.get((s, y), 0.0)))
    for i in range(s0, len(g.f)):
        c = np.mean([g.v[k] for k in g.f[i]], axis=0)
        a, b, d = (np.asarray(g.v[k]) for k in g.f[i][:3])
        if np.cross(b - a, d - a) @ np.array([c[0] * 0.3 if abs(c[0]) > 1.9 else 0.0, 0.0, c[2]]) < 0:
            g.f[i] = g.f[i][::-1]
            g.uv[i] = g.uv[i][::-1]
        g.set[i] = True
    # --- the rounding up to the roof, and the roof
    F = [0, 0.14, 0.28, 0.42, 0.56, 0.70, 0.85, 1.0]
    s0 = len(g.f)
    loft(g, [[roof_ring(s, f) for s in EDGE[:-1]] for f in F], lambda p, i, k: skin(p))
    rim = [roof_ring(s, 1.0) for s in EDGE[:-1]]
    q = [(p[0], p[2]) for p in rim]
    xs = np.arange(min(a for a, _ in q) + 0.07, max(a for a, _ in q), 0.11)
    cap = mesh2d(q, [], grid(xs, np.arange(-0.48, 0.5, 0.12)), (), 0.03)
    lay(g, cap, lambda x, z: (x, YR + ka.HR + ka.crown(x, z), z), lambda p, x, z: skin(p))
    g.turn(s0, lambda c: (c[0] * 0.2, c[1] - 1.2, c[2]))
    # --- the lower edge turns in, the wheel wells, the plate under the floor
    g.mat("black")
    dk = lambda p, *a: mul(S(0.15, 0.135, 0.115), 1 + 0.35 * fbm(p, 9, 2))
    s0 = len(g.f)
    loft(g, [[P(s, Y0, 0.0) for s in EDGE[:-1]], [P(s, Y0 - 0.006, -0.012) for s in EDGE[:-1]], [P(s, Y0, -0.05) for s in EDGE[:-1]]], dk)
    g.turn(s0, (0, -1, 0))
    for sg in (-1, 1):
        for ax in AXLES:
            loop = [(ax + math.cos(a) * (ARCH - 0.004), WHEEL_Y + math.sin(a) * (ARCH - 0.004)) for a in np.linspace(-0.35, math.pi + 0.35, 26)]
            s0 = len(g.f)
            loft(g, [[(x, y, sg * z) for x, y in loop] for z in (ka.hw_(0.6) - 0.004, 0.80, 0.62)], dk, closed=False)
            g.turn(s0, lambda c, ax=ax: (ax - c[0], WHEEL_Y - c[1], 0))
            s0 = len(g.f)
            lay(g, mesh2d(loop, [], ()), lambda x, y: (x, y, sg * 0.62), dk)
            g.turn(s0, (0, 0, sg))
    box(g, (0.0, 0.315, 0), (4.25, 0.05, 1.22), 0.006, None, dk)
    return g


def band(g):
    """The snail's band: a belt that comes round the van and winds up into a shell round each headlamp."""
    g.mat("lemez")
    a0, y0 = LAMP
    col = lambda i, j, p: worn(mul(COCOA, 1 + 0.10 * fbm(p, 5, 3)), 0.5 * smooth(0.15, 0.6, fbm(p, 7, 5)))
    for sg in (-1, 1):
        path = [(s, BAND) for s in np.concatenate([np.linspace(0.006, S1, 8), np.linspace(S1, S2, 7)[1:], np.linspace(S2, S3, 46)[1:], np.linspace(S3, MID - a0, 16)[1:]])]
        wd = [0.030] * len(path)
        n = 64
        for i in range(1, n + 1):
            t = i / n
            a = t * TAU * 1.36
            r = COIL * (1 - 0.30 * smooth(0, 1, t) - 0.03 * t)
            path.append((MID - a0 + math.sin(a) * r, y0 + math.cos(a) * r))
            wd.append(0.030 - 0.0215 * t)
        path = [(s if sg < 0 else PER - s, y) for s, y in path]
        U = [normal(s, y) for s, y in path]
        tube(g, [P(s, y, 0.004) for s, y in path], wd, 8, col, ry=0.0085, up=lambda i, U=U: U[i], square=0.30)
    # between the lamps a bright trim carries on where the two paints meet
    g.mat("alu")
    s = np.linspace(MID - a0 + 0.03, MID + a0 - 0.03, 22)
    U = [normal(q, BAND) for q in s]
    tube(g, [P(q, BAND, 0.003) for q in s], 0.0135, 8, lambda i, j, p: alu(p, 1.1), ry=0.008, up=lambda i: U[i], square=0.4)


def lamp(g, glass, sg):
    a0, y0 = LAMP
    c, n = P(MID + sg * a0, y0), normal(MID + sg * a0, y0)
    M = onto(n)
    g.mat("alu")
    chrome = lambda t, k, p: alu(p, 1.18)
    lathe(g, [(0.122, -0.010), (0.128, 0.010), (0.126, 0.024), (0.117, 0.033), (0.108, 0.033), (0.103, 0.026), (0.101, 0.016)], 40, chrome, c, M, close=False)
    lathe(g, [(0.101, 0.020), (0.088, -0.012), (0.060, -0.036), (0.020, -0.046), (0.0, -0.046)], 32, lambda t, k, p: mul(ALU, (1.25, 1.1, 0.95, 0.8, 0.7)[k]), c, M, close=False)
    g.mat("plastic")
    lathe(g, [(0.0, 0.010), (0.010, 0.008), (0.016, -0.004), (0.016, -0.040)], 14, S(0.92, 0.88, 0.72), c, M, close=False)
    rb = lambda t, k: (0.0016 * math.cos(t * 26) if 0 < k < 5 else 0.0)
    lathe(glass.mat("acryl"), [(0.1035, 0.026), (0.094, 0.037), (0.072, 0.047), (0.046, 0.053), (0.020, 0.056), (0.0, 0.0565)], 40, (0.80, 0.84, 0.82, 0.20), c, M, rmod=rb, close=False)
    # an amber blinker further out, on the cream
    b = P(MID + sg * 0.80, 0.985)
    M = onto(normal(MID + sg * 0.80, 0.985))
    g.mat("alu")
    lathe(g, [(0.040, -0.004), (0.041, 0.008), (0.037, 0.012), (0.034, 0.011)], 26, chrome, b, M, close=False)
    g.mat("plastic")
    lathe(g, [(0.0345, 0.008), (0.033, 0.018), (0.024, 0.027), (0.012, 0.031), (0.0, 0.032)], 26, lambda t, k, p: S(0.93, 0.40, 0.04), b, M, close=False)


def nose(g, kep):
    """A grille with a smile, the badge, the bumper with the plate, wipers."""
    chrome = lambda i, j, p: alu(p, 1.12)
    W_, H_, YC = 0.285, 0.070, 0.615

    def smile(u, v):
        """u -1..1 across, v -1..1 up."""
        x = u * W_
        up = 0.050 * u * u
        h = H_ * (1 - 0.55 * abs(u) ** 2.6)
        return x, YC + up + v * h
    loop = [smile(u, 1.0) for u in np.linspace(-1, 1, 22)] + [smile(u, -1.0) for u in np.linspace(1, -1, 22)]
    loop = [q for i, q in enumerate(loop) if i == 0 or math.dist(q, loop[i - 1]) > 1e-4]
    g.mat("black")
    m = mesh2d(loop, [], [smile(u, v) for u in np.linspace(-0.9, 0.9, 12) for v in (-0.4, 0.4)], (), 0.012)
    s0 = len(g.f)
    lay(g, m, lambda a, b: NOSE.at(a, b, 0.0022), S(0.035, 0.033, 0.030))
    g.turn(s0, (1, 0, 0))
    g.mat("alu")
    for v in (-0.62, -0.21, 0.21, 0.62):
        q = [smile(u, v) for u in np.linspace(-0.965, 0.965, 20)]
        tube(g, [NOSE.at(a, b, 0.010) for a, b in q], 0.0060, 6, chrome, ry=0.0065, up=lambda i, q=q: NOSE.out(*q[i]))
    U = [NOSE.out(*q) for q in loop]
    tube(g, [NOSE.at(a, b, 0.006) for a, b in loop], 0.0115, 8, chrome, closed=True, ry=0.010, up=lambda i: U[i], square=0.3)
    # a badge on the trim: a little shield with the maker's snail
    q = rrect(0, BAND + 0.012, 0.118, 0.110, 0.045, 7)
    g.mat("alu")
    slab_on(g, NOSE, q, 0.004, 0.016, alu((0, 0, 0), 1.15), 0.003)
    g.mat("lemez")
    slab_on(g, NOSE, [(a * 0.86, BAND + 0.012 + (b - BAND - 0.012) * 0.85) for a, b in q], 0.0155, 0.0175, COCOA, 0.001)
    g.mat("alu")
    sp = [(0.004 + math.cos(a + 0.5) * r, BAND + 0.018 + math.sin(a + 0.5) * r) for a, r in ((t * TAU * 2.2, 0.031 * (1 - 0.88 * t)) for t in np.linspace(0, 1, 30))]
    tube(g, [NOSE.at(a, b, 0.0185) for a, b in sp], 0.0032, 5, chrome, ry=0.003, up=lambda i: NOSE.out(0, BAND))
    tube(g, [NOSE.at(a, b, 0.0185) for a, b in ((-0.036, BAND - 0.021), (0.0, BAND - 0.022), (0.030, BAND - 0.018), (0.043, BAND + 0.004))], [0.002, 0.0036, 0.0036, 0.0030], 5, chrome, ry=0.003, up=lambda i: NOSE.out(0, BAND))
    painted_on(kep, "jelveny", NOSE, 0.0, 0.752, 0.24, 6, 1, 0.0025, flip=True)
    # the bumper wraps round the corners
    g.mat("lemez")
    ys = 0.395
    s = np.concatenate([np.linspace(S3 + 0.10, S4, 10), np.linspace(S4, PER - S4, 16)[1:], np.linspace(PER - S4, PER - S3 - 0.10, 10)[1:]])
    prof = [(-0.055, 0.010), (-0.052, 0.040), (-0.030, 0.056), (0.0, 0.060), (0.030, 0.056), (0.050, 0.042), (0.055, 0.010)]
    bc = lambda p, i, k: rusty(p, CREAM, 0.45, 3.0) if k not in (3,) else rusty(p, mul(CREAM, 1.03), 0.3, 3.0)
    s0 = len(g.f)
    loft(g, [[P(q, ys + b, 0.012 + d) for b, d in prof] for q in s], bc, closed=False)
    for e in (0, -1):
        loft(g, [[P(s[e], ys + b, 0.012 + d) for b, d in prof], [P(s[e] + (0.03 if e else -0.03), ys + b * 0.5, 0.012 + d * 0.3) for b, d in prof]], bc, closed=False)
    g.turn(s0, lambda c: (c[0] - 1.7, (c[1] - ys) * 6, c[2]))
    g.mat("rubber")
    tube(g, [P(q, ys, 0.073) for q in s[2:-2]], 0.013, 6, rub, ry=0.007, up=lambda i: normal(s[i + 2], ys), square=0.5)
    for a in (-0.42, 0.42):                   # overriders
        g.mat("alu")
        box(g, NOSE.at(a, ys, 0.072), (0.046, 0.150, 0.050), 0.012, None, lambda l, p: alu(p, 1.1))
        g.mat("rubber")
        box(g, NOSE.at(a, ys, 0.100), (0.012, 0.110, 0.030), 0.005, None, RUBBER)
    at, n = NOSE.at(0, ys - 0.004, 0.084), NOSE.out(0, 0.6) * 0 + np.array([1.0, 0, 0])
    g.mat("plastic")
    box(g, at - n * 0.004, (0.007, 0.092, 0.395), 0.003, None, S(0.05, 0.05, 0.05))
    flat_sheet(kep, "rendszam", at + n * 0.0006, (0, 0, -1), (0, 1, 0), 0.375)
    # wipers asleep on the glass
    for sg in (-1, 1):
        g.mat("black")
        a, b = MID + sg * 0.12, MID + sg * 0.50
        s_ = lambda t: a + (b - a) * t
        base_ = P(a, 1.170, 0.012)
        rod(g, P(a, 1.170, -0.002), P(a, 1.170, 0.020), 0.012, 0.009, 12, S(0.06, 0.06, 0.06), 0.002)
        tip = P(s_(0.62), 1.262, 0.030)
        tube(g, [base_, P(s_(0.25), 1.200, 0.030), tip], [0.0055, 0.0045, 0.0035], 6, S(0.07, 0.07, 0.07))
        q = [P(s_(0.14 + 0.86 * t), 1.236 + 0.046 * t, 0.016) for t in np.linspace(0, 1, 9)]
        tube(g, q, 0.0042, 6, S(0.05, 0.05, 0.05), ry=0.009, up=lambda i: normal(s_(0.5), 1.25))


def doors(g):
    """The seams of the cab's doors, their handles and hinges; mirrors; the side of the van."""
    for sg in (-1, 1):
        X = lambda s: s if sg < 0 else PER - s
        a, b = S3 - 0.80, S3 + 0.185
        r = 0.06
        top = 1.845
        pts = [(a, BAND - 0.10 + 0.002)] + [(a, y) for y in np.linspace(BAND, top - r, 9)]
        pts += [(a + r - math.cos(t) * r, top - r + math.sin(t) * r) for t in np.linspace(0.3, math.pi / 2, 5)]
        pts += [(q, top) for q in np.linspace(a + 0.12, b - 0.12, 8)]
        pts += [(b - r + math.sin(t) * r, top - r + math.cos(t) * r) for t in np.linspace(0, math.pi / 2, 6)]
        pts += [(b, y) for y in np.linspace(top - 0.12, 0.46, 14)]
        seam(g, [(X(s), y) for s, y in pts])
        seam(g, [(X(s), 0.452) for s in np.linspace(b, S3 - 0.125, 6)])
        # the handle, a lock under it, two hinges in front
        g.mat("alu")
        h = [P(X(a + 0.055 + 0.135 * t), 0.985, o) for t, o in ((0, 0.0), (0.02, 0.024), (0.25, 0.032), (0.75, 0.032), (0.98, 0.024), (1.0, 0.0))]
        tube(g, spline(h, 14), 0.0095, 8, lambda i, j, p: alu(p, 1.12), ry=0.0065, up=lambda i: normal(X(a + 0.1), 0.985))
        for q in (0.055, 0.190):
            rod(g, P(X(a + q), 0.985, 0), P(X(a + q), 0.985, 0.006), 0.016, None, 14, alu((q, 1, 0), 1.1), 0.002)
        rod(g, P(X(a + 0.085), 0.935, 0), P(X(a + 0.085), 0.935, 0.005), 0.0095, None, 12, alu((0, 0, 1)), 0.0015)
        g.mat("lemez")
        for y in (0.62, 1.08):
            n = normal(X(b + 0.004), y)
            tube(g, [P(X(b + 0.004), y - 0.030, 0.006), P(X(b + 0.004), y + 0.030, 0.006)], 0.0085, 8, lambda i, j, p, y=y: skin(p, y, 0.2), up=n)
        # a mirror on a bent arm
        g.mat("black")
        root = P(X(b + 0.035), 1.235, 0.0)
        n = normal(X(b + 0.035), 1.235)
        out = unit(np.array([0.10, 0, n[2]]))
        head = root + out * 0.150 + np.array([0.045, 0.205, 0])
        tube(g, spline([root, root + out * 0.075 + (0.01, 0.03, 0), root + out * 0.135 + (0.03, 0.10, 0), head], 16), 0.0070, 8, S(0.08, 0.08, 0.08))
        rod(g, root - n * 0.004, root + n * 0.010, 0.020, 0.014, 14, S(0.08, 0.08, 0.08), 0.003)
        M = rot((0, 1, 0), sg * 0.22) @ onto((-1, 0, 0))
        shape = rrect(0, 0, 0.115, 0.175, 0.045, 6)
        rows = []
        for k, d in ((0.93, -0.004), (1.0, 0.004), (1.0, 0.014), (0.90, 0.030), (0.62, 0.040), (0.25, 0.044)):
            rows.append([head + M @ np.array([x * k, -d, y * k]) for x, y in shape])
        s0 = len(g.f)
        loft(g, rows, lambda p, i, k: mul(S(0.085, 0.085, 0.085), 1 + 0.2 * fbm(p, 14, 3)), caps=(False, True))
        g.turn(s0, lambda c: c - head)
        g.mat("steel")
        s0 = len(g.f)
        q = [g.vert(head + M @ np.array([x * 0.93, 0.003, y * 0.93]), S(0.80, 0.84, 0.86)) for x, y in shape]
        g.face(q, [(0.3, 0.3)] * len(q))
        g.turn(s0, (-1, 0, 0))
        # the filler cap, side reflectors
        g.mat("plastic")
        wall = SHOP if sg < 0 else FAR
        for x, y in ((-2.02, 0.535), (0.40, 0.420)):
            slab_on(g, wall, rrect(x, y, 0.082, 0.036, 0.014, 4), 0.0, 0.013, S(0.93, 0.40, 0.04), 0.004)
    g.mat("lemez")
    slab_on(g, FAR, rrect(0.74, 0.665, 0.15, 0.15, 0.05, 6), 0.0005, 0.004, lambda p, i, k: skin(p, 0.665, 0.05), 0.002)
    g.mat("alu")
    rod(g, FAR.at(0.79, 0.665, 0.003), FAR.at(0.79, 0.665, 0.012), 0.010, None, 12, alu((0, 1, 1)), 0.002)


def back(g, kep):
    """The two doors at the back with their hinges and the bar that locks them, lamps, plate, step."""
    for sg in (-1, 1):
        a = 0.852
        r = 0.05
        seam(g, [BACK.dom(sg * a, y) for y in np.linspace(0.46, 1.80, 18)] + [BACK.dom(sg * (a - r + math.cos(t) * r), 1.80 + math.sin(t) * r) for t in np.linspace(0.2, math.pi / 2, 5)] + [BACK.dom(sg * q, 1.85) for q in np.linspace(a - 0.09, 0.0, 9)])
        seam(g, [BACK.dom(sg * q, 0.455) for q in np.linspace(a, 0.0, 9)])
        g.mat("lemez")
        for y in (0.60, 1.15, 1.70):
            q = [BACK.at(sg * (a - 0.13), y, 0.004), BACK.at(sg * (a - 0.02), y, 0.006), BACK.at(sg * (a + 0.012), y, 0.009)]
            tube(g, q, [0.012, 0.017, 0.017], 8, lambda i, j, p, y=y: skin(p, y, 0.25), ry=0.004, up=BACK.out(sg * 0.5, y), square=0.6)
            tube(g, [BACK.at(sg * (a + 0.012), y - 0.028, 0.008), BACK.at(sg * (a + 0.012), y + 0.028, 0.008)], 0.0085, 8, lambda i, j, p, y=y: skin(p, y, 0.25))
    seam(g, [(0.0, y) for y in np.linspace(0.455, 1.85, 12)], 0.006)
    # the locking bar with its handle
    g.mat("black")
    for y in (0.52, 1.13, 1.76):
        box(g, BACK.at(-0.055, y, 0.010), (0.022, 0.045, 0.040), 0.004, None, S(0.09, 0.085, 0.08))
    tube(g, [BACK.at(-0.055, y, 0.018) for y in np.linspace(0.47, 1.82, 12)], 0.0085, 8, lambda i, j, p: rusty(p, S(0.12, 0.115, 0.11), 0.4, 2))
    q = [BACK.at(-0.055, 1.02, 0.026), BACK.at(-0.10, 1.015, 0.034), BACK.at(-0.19, 1.02, 0.030), BACK.at(-0.235, 1.03, 0.028)]
    tube(g, q, [0.009, 0.011, 0.012, 0.009], 8, S(0.08, 0.078, 0.075), ry=0.006)
    # lamps in the corners
    for sg in (-1, 1):
        g.mat("plastic")
        slab_on(g, BACK, rrect(sg * 0.755, 0.655, 0.105, 0.275, 0.032, 5), 0.0, 0.022, S(0.075, 0.075, 0.072), 0.003)
        for b, h, col, mat in ((0.722, 0.108, None, "reflector"), (0.630, 0.060, S(0.95, 0.40, 0.03), "plastic"), (0.560, 0.055, S(0.90, 0.88, 0.84), "plastic")):
            g.mat(mat)
            slab_on(g, BACK, rrect(sg * 0.755, b, 0.082, h, 0.018, 5), 0.020, 0.038, col or (1, 1, 1), 0.006)
    g.mat("plastic")
    at = BACK.at(-0.40, 0.675, 0.006)
    n = BACK.out(-0.40, 0.675)
    box(g, at, (0.010, 0.094, 0.385), 0.003, None, S(0.05, 0.05, 0.05))
    flat_sheet(kep, "rendszam", at + n * 0.0062, (0, 0, 1), (0, 1, 0), 0.365)
    g.mat("alu")
    box(g, BACK.at(-0.40, 0.742, 0.020), (0.036, 0.022, 0.13), 0.005, None, alu((0, 0.7, 0)))
    # what every driver behind him has time to read
    painted_on(kep, "lassan", BACK, -0.440, 1.185, 0.64, 6, 1, 0.0025)
    painted_on(kep, "tovabb", BACK, 0.425, 1.185, 0.64, 6, 1, 0.0025)
    painted_on(kep, "h", BACK, -0.72, 0.965, 0.115, 2, 1, 0.0025)
    painted_on(kep, "otos", BACK, -0.545, 0.965, 0.115, 2, 1, 0.0025)
    # the step across the back, of ribbed plate
    g.mat("iron")
    st = lambda l, p: rusty(p, S(0.23, 0.225, 0.215), 0.55, 6)
    box(g, (-2.350, 0.375, 0), (0.130, 0.018, 1.30), 0.004, None, st)
    for i in range(24):
        box(g, (-2.350, 0.387, -0.61 + i * 0.053), (0.105, 0.007, 0.012), 0.002, None, st)
    g.mat("lemez")
    q = [(-2.20, -0.955), (-2.31, -0.955), (-2.375, -0.935), (-2.415, -0.88)] + [(-2.425, z) for z in np.linspace(-0.78, 0.78, 12)] + [(-2.415, 0.88), (-2.375, 0.935), (-2.31, 0.955), (-2.20, 0.955)]
    tube(g, [(a, 0.365, b) for a, b in q], 0.052, 10, lambda i, j, p: rusty(p, CREAM, 0.6, 9), ry=0.016, up=lambda i: unit(((-1.0 if abs(q[i][1]) < 0.9 else -0.4 if abs(q[i][1]) < 0.945 else 0.0), 0, (0 if abs(q[i][1]) < 0.8 else math.copysign(0.4 if abs(q[i][1]) < 0.9 else 1.0, q[i][1])))), square=0.6)
    g.mat("black")
    for z in (-0.45, 0.45):
        box(g, (-2.30, 0.345, z), (0.20, 0.045, 0.05), 0.004, None, S(0.12, 0.11, 0.10))


def spare(g):
    """The spare wheel on the right-hand door under a painted cover: a snail's shell, of course."""
    c = BACK.at(0.415, 0.735, 0.0)
    n = np.array([-1.0, 0, 0])
    M = onto(n)
    R = 0.265
    g.mat("rubber")
    lathe(g, [(R - 0.05, 0.012), (R, 0.022), (R + 0.004, 0.060), (R, 0.100), (R - 0.02, 0.118)], 40, lambda t, k, p: mul(RUBBER, 1 + 0.2 * fbm(p, 12, 2)), c, M, close=False)
    g.mat("lemez")
    hub, edge_ = S(0.93, 0.80, 0.52), S(0.86, 0.60, 0.24)

    def shell_col(t, k, p):
        r, a = math.hypot(p[0], p[2]), math.atan2(p[2], p[0])
        w_ = M @ np.asarray(p) + c
        k_ = math.log(max(r, 0.012) / R) / math.log(2.05) - a / TAU
        f = k_ - math.floor(k_)
        col = mix(edge_, hub, 0.5 + 0.5 * math.cos((f - 0.55) * TAU))
        for at, w in ((0.30, 0.10), (0.62, 0.085)):
            col = mix(col, COCOA, 0.95 * smooth(w + 0.035, w - 0.035, abs(f - at)))
        col = mix(col, mul(COCOA, 0.6), 0.9 * smooth(0.055, 0.015, min(f, 1 - f)))
        col = mix(col, S(0.33, 0.27, 0.195), 0.55 * smooth(-0.1, 0.5, fbm(p, 5, 3)) * smooth(0.80, 0.52, w_[1]))
        return worn(col, 0.35 * smooth(0.1, 0.55, fbm(p, 8, 5)))
    rr = list(np.linspace(0.0, R - 0.025, 24))
    prof = [(r, 0.122 + 0.030 * (1 - (r / R) ** 2)) for r in rr] + [(R - 0.010, 0.120), (R + 0.004, 0.108), (R + 0.007, 0.092), (R + 0.006, 0.086)]
    lathe(g, prof, 84, shell_col, c, M, close=False)
    g.mat("alu")
    rod(g, c + n * 0.150, c + n * 0.162, 0.018, None, 14, alu((0, 0, 0)), 0.003)
    box(g, c + n * 0.165, (0.010, 0.012, 0.046), 0.003, None, alu((0, 0, 1)))


def wheel(g, x, sg, turn=0.0):
    """A fat tyre on a cream rim with a hubcap pressed into a spiral."""
    c = np.array([x, WHEEL_Y, sg * 0.905])
    M = onto((0, 0, sg)) @ rot((0, 1, 0), turn)
    R, w = WHEEL_Y + 0.004, 0.088
    g.mat("rubber")
    mudc = S(0.30, 0.245, 0.17)
    tc = lambda t, k, p: mix(mul(RUBBER, 1.15 + 0.25 * fbm(p, 10, 2)), mudc, 0.62 * smooth(-0.1, 0.5, fbm(p, 8, 5 + x)) * (1.0 if k in (3, 4, 5, 6) else 0.65))
    prof = [(0.185, 0.0), (0.205, 0.020), (0.255, 0.028), (0.300, 0.016), (R - 0.006, -0.012), (R, -0.040), (R, -w), (R - 0.006, -w * 2 + 0.03), (0.290, -w * 2), (0.20, -w * 2 + 0.01)]
    lathe(g, prof, 48, tc, c, M, rmod=lambda t, k: (0.0045 * (1 if math.sin(t * 40 + (k % 2) * 1.6) > 0 else -1) if k in (4, 5, 6) else 0.0), close=False)
    g.mat("lemez")
    rc = lambda t, k, p: rusty(p, CREAM, 0.55, x)
    lathe(g, [(0.192, -0.004), (0.196, 0.006), (0.190, 0.010), (0.178, 0.004), (0.170, -0.020), (0.120, -0.026), (0.105, -0.012), (0.070, -0.010), (0.0, -0.010)], 36, rc, c, M, close=False)
    g.mat("black")
    for i in range(8):
        a = TAU * i / 8 + 0.2
        box(g, c + M @ np.array([math.cos(a) * 0.146, -0.0215, math.sin(a) * 0.146]), (0.040, 0.005, 0.017), 0.002, M @ rot((0, 1, 0), -a - math.pi / 2), S(0.05, 0.045, 0.04))
    g.mat("alu")
    lathe(g, [(0.103, -0.012), (0.104, 0.002), (0.095, 0.012), (0.070, 0.022), (0.038, 0.029), (0.0, 0.032)], 36, lambda t, k, p: alu(p, 1.12), c, M, close=False)
    sp = []
    for t in np.linspace(0, 1, 40):
        r = 0.088 * (1 - t) ** 0.85 + 0.004
        a = t * TAU * 2.6
        sp.append(c + M @ np.array([math.cos(a) * r, float(np.interp(r, [0, 0.038, 0.070, 0.095], [0.033, 0.030, 0.023, 0.013])) + 0.0012, math.sin(a) * r]))
    tube(g, sp, np.linspace(0.0052, 0.0028, 40), 6, lambda i, j, p: alu(p, 0.75), ry=0.003, up=M @ np.array([0, 1.0, 0]))


def under(g):
    """Axles, exhaust, mud flaps, the jack point: only what shows between the wheels."""
    g.mat("black")
    dk = lambda i, j, p: rusty(p, S(0.12, 0.11, 0.10), 0.5, 4)
    for x in AXLES:
        rod(g, (x, WHEEL_Y - 0.02, -0.80), (x, WHEEL_Y - 0.02, 0.80), 0.032, None, 10, S(0.10, 0.09, 0.08))
    for z in (-0.42, 0.42):
        box(g, (0, 0.285, z), (4.1, 0.055, 0.06), 0.004, None, S(0.11, 0.10, 0.09))
    g.mat("iron")
    tube(g, spline([(0.9, 0.23, 0.30), (-0.6, 0.22, 0.32), (-0.9, 0.22, 0.32), (-1.9, 0.225, 0.52), (-2.37, 0.235, 0.56)], 26), 0.021, 9, dk, caps="flat")
    tube(g, [(-0.10, 0.22, 0.31), (-0.05, 0.22, 0.31), (-0.65, 0.22, 0.32), (-0.70, 0.22, 0.32)][1:3], 0.058, 14, dk, ry=0.040, up=(0, 1, 0))
    rod(g, (-2.35, 0.235, 0.56), (-2.415, 0.236, 0.563), 0.027, None, 14, S(0.45, 0.43, 0.40), 0.003)
    g.mat("rubber")
    for sg in (-1, 1):
        for x in AXLES:
            box(g, (x - 0.405, 0.265, sg * 0.86), (0.012, 0.26, 0.20), 0.004, rot((0, 0, 1), 0.05), lambda l, p: mix(S(0.075, 0.074, 0.07), S(0.30, 0.245, 0.17), 0.55 * smooth(-0.2, 0.4, fbm(p, 9, 3)) * smooth(0.36, 0.18, p[1])))


def cab(g):
    """What shows of the cab through its windows: a bench, the wheel, the dashboard with company on it."""
    g.mat("vaszon")
    seat = lambda l, p: mul(S(0.44, 0.26, 0.16), 1 + 0.12 * fbm(p, 9, 3))
    for z in (-0.40, 0.40):
        box(g, (1.36, 0.90, z), (0.46, 0.13, 0.62), 0.045, rot((0, 0, 1), 0.06), seat)
        box(g, (1.12, 1.18, z), (0.12, 0.52, 0.60), 0.045, rot((0, 0, 1), 0.14), seat)
    g.mat("plastic")
    dk = lambda l, p: mul(S(0.20, 0.155, 0.12), 1 + 0.2 * fbm(p, 6, 3))
    box(g, (1.98, 1.06, 0), (0.30, 0.20, 1.58), 0.05, None, dk)
    box(g, (1.86, 1.165, 0.42), (0.14, 0.09, 0.36), 0.035, None, dk)
    c, n = np.array([1.74, 1.19, 0.42]), unit((-0.62, 0.78, 0))
    U, V = np.array([0, 0, 1.0]), np.cross((0, 0, 1.0), n)
    tube(g, [c + (U * math.cos(a) + V * math.sin(a)) * 0.165 for a in np.linspace(0, TAU, 28, endpoint=False)], 0.0125, 8, S(0.085, 0.08, 0.075), closed=True)
    for a in (0.2, math.pi - 0.2, -math.pi / 2):
        tube(g, [c - n * 0.03, c + (U * math.cos(a) + V * math.sin(a)) * 0.16], [0.016, 0.010], 6, S(0.10, 0.095, 0.09))
    rod(g, c - n * 0.35, c - n * 0.01, 0.022, None, 10, S(0.09, 0.085, 0.08))
    # the wall behind it, and its floor
    g.mat("painted")
    wall = lambda p, x, y: mul(S(0.70, 0.66, 0.53), 0.85 + 0.12 * fbm(p, 2.0, 3))
    x = ka.WALL_X
    loop = [(-(ka.hw_(y) - 0.02), y) for y in np.linspace(0.40, YR, 9)]
    loop += [(-0.62, 2.09), (0.62, 2.09)] + [(-a, b) for a, b in loop[::-1]]
    m = mesh2d(loop, [], grid(np.arange(-0.8, 0.81, 0.16), np.arange(0.5, 2.0, 0.16)), (), 0.03)
    s0 = len(g.f)
    lay(g, m, lambda z, y: (x, y, z), wall)
    g.turn(s0, (1, 0, 0))
    g.mat("black")
    box(g, (1.55, 0.60, 0), (1.20, 0.02, 1.66), 0.003, None, S(0.09, 0.085, 0.08))
    from things import plush, placed
    placed(g, lambda q: plush(q, S(0.50, 0.62, 0.34), S(0.80, 0.42, 0.20), 0.62), (2.02, 1.150, -0.34), rot((0, 1, 0), 0.35))


def windows(g, glass):
    """Rubber round every pane, a bright strip in the rubber of the windscreen, and the panes."""
    for k, loop in enumerate(ka.windows(0.011)):
        trimmed(g, loop, 0.003, 0.019, 0.012, rub, "rubber", 8)
        reveal(g, ka.windows()[k], 0.002, -0.040, mul(CREAM, 0.5), "lemez")
        if k < 2:
            trimmed(g, ka.windows(0.015)[k], 0.0125, 0.0042, 0.0032, lambda i, j, p: alu(p, 1.1), "alu", 6)
    for k, loop in enumerate(ka.windows(0.002)):
        c = np.mean(loop, axis=0)
        lo, hi = np.min(loop, axis=0), np.max(loop, axis=0)
        m = mesh2d(loop, [], grid(np.arange(lo[0] + 0.03, hi[0], 0.055), np.arange(lo[1] + 0.03, hi[1], 0.055)), (), 0.02)
        d = edge_dist(m[0], loop)
        # clear in the middle where the wipers and a sleeve have been, grimy towards the rubber
        grime = {(float(a), float(b)): 0.26 + 0.34 * smooth(0.085, 0.0, q) for (a, b), q in zip(m[0], d)}
        s0 = len(glass.f)
        lay(glass.mat("acryl"), m, lambda a, b: P(a, b, -0.002), lambda p, a, b: (0.16, 0.19, 0.18, grime[(a, b)]))
        glass.turn(s0, normal(*c))
    # the round window's own frame, bright and with screws, as on a boat
    g.mat("arany")
    trimmed(g, ka.port(0.026), 0.004, 0.017, 0.010, lambda i, j, p: mul(S(0.80, 0.60, 0.28), 1 + 0.15 * fbm(p, 9, 3)), "arany", 8, 0.4)
    for i in range(8):
        q = ka.port(0.026)[int(i * 30 / 8)]
        screw(g, P(*q, 0.0145), normal(*q), 0.0055, S(0.50, 0.36, 0.16))


def opening(g):
    """The hatch the snails are bought through: a bright frame, painted sides."""
    trimmed(g, cut_(ka.hatch(0.010)), 0.003, 0.020, 0.0055, lambda i, j, p: alu(p), "alu", 8, 0.7)
    trimmed(g, cut_(ka.hatch(-0.003)), -0.006, 0.0070, 0.0080, rub, "rubber", 6)
    reveal(g, cut_(ka.hatch()), 0.002, -SKIN - 0.012, lambda p, i, k: mul(S(0.80, 0.75, 0.60), 0.9 + 0.15 * fbm(p, 5, 3)), "painted")


def cut_(loop):
    return ka.cut(SHOP, loop)


def side_art(kep):
    """The big advert on the far side."""
    painted_on(kep, "oldal", FAR, -0.855, 1.385, 2.16, 16, 6, 0.0025)
    painted_on(kep, "pult", SHOP, 0.02, 0.578, 1.62, 12, 1, 0.0025, flip=True)
    painted_on(kep, "ajto", SHOP, 0.905, 0.950, 0.28, 3, 1, 0.0025, flip=True)


def kocsi():
    g, glass, kep = body(), Geo(), Geo()
    band(g)
    for sg in (-1, 1):
        lamp(g, glass, sg)
    windows(g, glass)
    nose(g, kep)
    doors(g)
    back(g, kep)
    spare(g)
    cab(g)
    opening(g)
    side_art(kep)
    g2 = Geo()
    under(g2)
    for i, x in enumerate(AXLES):
        for sg in (-1, 1):
            wheel(g2, x, sg, 0.7 * i + 1.3 * sg)
    return [build("kocsi", g, 42.0, merge=1e-5), build("kocsi_alvaz", g2, 42.0), build("kocsi_uveg", glass, 60.0, merge=1e-5), build("kocsi_kepek", kep, 60.0, weighted=False)]


OUTSIDE = [kocsi]


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    parts = [("kint", OUTSIDE)]
    for mod, name in (("felvasarlo_teto", "teto"), ("felvasarlo_bent", "bent")):
        if os.path.exists(os.path.join(HERE, mod + ".py")):
            parts.append((name, __import__(mod).ALL))
    done = {}
    for group, fns in parts:
        for fn in fns:
            if not ONLY or group in ONLY or fn.__name__ in ONLY:
                done[fn.__name__] = fn()
    clear = ("uveg", "kepek", "feny", "izzo")
    every = [o for v in done.values() for o in v]
    solid = [o for o in every if not any(c in o.name for c in clear)]
    van = [o for o in solid if o.name in ("kocsi", "kocsi_alvaz")]
    if van:
        bake_ao(van, 0.72, 16, 0.26, 0.14)
    for o in solid:
        if o not in van:
            bake_ao([o], 0.80, 16, 0.22, 0.14)
    for o in every:
        print("part %-18s %6d tris  %s" % (o.name, tris(o), [m.name for m in o.data.materials]))
    export(OUT, every)
    print("exported", OUT)


if __name__ == "__main__":
    main()
