"""On top of the snail buyer's van: the big fibreglass snail that glows at night, the flap over the
counter with its board, bulbs and striped valance, and what rides on the roof rack. See felvasarlo.py."""
import json
import math
import os

import numpy as np

import kocsi_alak as ka
import oriascsiga
from kocsi_alak import COCOA, CREAM, HATCH, HONEY, alu, roof_y, rusty, skin
from shapes import S, TAU, Geo, board, box, build, fbm, lathe, lay, loft, mesh2d, mix, mul, rod, rot, rrect, screw, smooth, spline, tube, unit, worn

SNAIL = (-0.62, 0.06)                           # where it sits on the roof
RED, STRAW = S(0.62, 0.17, 0.10), S(0.95, 0.885, 0.70)
RAISE = 0.27                                    # he stands on a frame, to look out over the board
FLAP = (1.02, 0.17)                             # how deep the flap is, and how far above level it stands open


# ------------------------------------------------------------------ the snail

def stands():
    """Where the middle of the big snail's stand goes."""
    return np.array([SNAIL[0], roof_y(SNAIL[0], 0) + 0.052 + RAISE + oriascsiga.SKIRT, SNAIL[1]])


def snail():
    return oriascsiga.snail(stands())


# ------------------------------------------------------------------ the flap

def on_flap(x, d, up=0.0):
    """A place on the open flap: d out from the hinge, up off its lower side."""
    a = FLAP[1]
    y0, z0 = 1.922, -ka.hw_(1.92) + 0.004
    return np.array([x, y0 + math.sin(a) * d + math.cos(a) * up, z0 - math.cos(a) * d + math.sin(a) * up])


def flap():
    """The side of the van that swings up into a roof over the counter."""
    g, kep, izz = Geo(), Geo(), Geo()
    x0, x1, _, _ = HATCH
    D, A = FLAP
    xm, W = (x0 + x1) / 2, x1 - x0 - 0.016
    t = 0.030
    loop = rrect(xm, D / 2, W, D, 0.05, 5)
    # the outer skin keeps the van's paint: honey was at the bottom, so it is at the outer edge now
    was = lambda p, d: skin((p[0], 1.92 - d * 0.98, -0.95), 1.92 - d * 0.98, 0.05)
    g.mat("lemez")
    m = mesh2d(loop, [], [(a, b) for a in np.arange(x0, x1, 0.12) for b in np.arange(0.0, D, 0.10)], (), 0.03)
    s0 = len(g.f)
    lay(g, m, lambda a, b: on_flap(a, b, t), lambda p, a, b: was(p, b))
    g.turn(s0, (0, 1, 0))
    s0 = len(g.f)
    mid = on_flap(xm, D / 2, t / 2)
    loft(g, [[on_flap(a, b, t) for a, b in loop], [on_flap(a, b, 0) for a, b in loop]], lambda p, i, k: mul(CREAM, 0.8))
    g.turn(s0, lambda c: c - mid)
    g.mat("alu")
    tube(g, [on_flap(a, b, t * 0.5) for a, b in loop], 0.0085, 8, lambda i, j, p: alu(p), closed=True, ry=0.019, up=on_flap(0, 0, 1) - on_flap(0, 0, 0), square=0.6)
    # its lower side is boarded and painted, lit from the lamps
    g.mat("deszka")
    n = 11
    U = on_flap(0, 0, 1) - on_flap(0, 0, 0)
    for i in range(n):
        d = 0.045 + (D - 0.09) * (i + 0.5) / n
        board(g, on_flap(x0 + 0.03, d, -0.004), on_flap(x1 - 0.03, d, -0.004), (D - 0.09) / n - 0.003, 0.010, (0, 0, 1), lambda q, x, p, i=i: mul(S(0.88, 0.84, 0.70), 0.93 + 0.05 * math.sin(i * 5.1) + 0.08 * fbm(p, 2.4, i)), 0.003, 1, 0, i * 1.7, wear=0.18)
    g.mat("painted")
    for x in (x0 + 0.42, x1 - 0.42):
        board(g, on_flap(x, 0.03, -0.018), on_flap(x, D - 0.03, -0.018), 0.045, 0.020, (1, 0, 0), S(0.80, 0.75, 0.60), 0.004, 1, 0, x, wear=0.3)
    # hinges, and the props that hold it up
    g.mat("iron")
    for x in (x0 + 0.20, xm, x1 - 0.20):
        tube(g, [on_flap(x - 0.06, -0.006, 0.018), on_flap(x + 0.06, -0.006, 0.018)], 0.011, 9, lambda i, j, p: rusty(p, S(0.42, 0.40, 0.36), 0.4, 2), caps="flat")
        board(g, on_flap(x, 0.0, t + 0.003), on_flap(x, 0.13, t + 0.003), 0.06, 0.005, (1, 0, 0), rusty((x, 1, 0), S(0.42, 0.40, 0.36), 0.4, 2), 0.001)
    for x in (x0 + 0.035, x1 - 0.035):
        a, b = np.array([x, 1.36, -ka.hw_(1.36) - 0.004]), on_flap(x, 0.66, -0.012)
        d = unit(b - a)
        L = np.linalg.norm(b - a)
        g.mat("black")
        tube(g, [a, a + d * L * 0.56], 0.0125, 10, S(0.075, 0.072, 0.068), caps="flat")
        g.mat("steel")
        tube(g, [a + d * L * 0.55, b], 0.0065, 8, S(0.72, 0.73, 0.74), caps="flat")
        for q in (a, b):
            rod(g, q - (0.016, 0, 0), q + (0.016, 0, 0), 0.013, None, 10, S(0.30, 0.29, 0.27), 0.002)
    # --- the board along its edge
    e = on_flap(xm, D + 0.012, 0.0)
    yb, zb = e[1] - 0.030, e[2] - 0.018
    H, WB = 0.335, W + 0.09
    g.mat("fal")
    for k in range(3):
        y = yb - H / 2 + H * (k + 0.5) / 3
        board(g, (xm - WB / 2, y, zb), (xm + WB / 2, y, zb), H / 3 - 0.0015, 0.020, (0, 1, 0), lambda q, x, p, k=k: mul(STRAW, 0.94 + 0.05 * math.sin(k * 4) + 0.10 * fbm(p, 2, k)), 0.003, 4, 0.0015, k + 0.5, wear=0.45)
    q = rrect(xm, yb, WB + 0.01, H + 0.01, 0.012, 3)
    tube(g, [(a, b, zb - 0.004) for a, b in q], 0.026, 8, lambda i, j, p: worn(mul(COCOA, 1 + 0.2 * fbm(p, 4, 2)), 0.45 * smooth(0, 0.5, fbm(p, 6, 4))), closed=True, ry=0.018, up=(0, 0, -1), square=0.75)
    board(g, (xm - WB / 2, yb, zb + 0.020), (xm + WB / 2, yb, zb + 0.020), 0.05, 0.020, (0, 1, 0), S(0.45, 0.35, 0.24), 0.003)
    g.mat("iron")
    for x in (x0 + 0.24, xm, x1 - 0.24):
        tube(g, [on_flap(x, D - 0.14, t + 0.004), on_flap(x, D - 0.02, t + 0.010), (x, yb - 0.02, zb + 0.034), (x, yb + 0.10, zb + 0.034)], 0.010, 6, lambda i, j, p: rusty(p, S(0.20, 0.19, 0.18), 0.5, 4), ry=0.0035, square=0.7)
    from felvasarlo import flat_sheet
    flat_sheet(kep, "tabla", (xm, yb + 0.004, zb - 0.0125), (-1, 0, 0), (0, 1, 0), 1.98, nu=10)
    # bulbs all along its frame; vertex alpha is each one's turn when they run round
    spots = []
    nx = 19
    for i in range(nx):
        spots.append((xm - WB / 2 + WB * i / (nx - 1), yb + H / 2 + 0.004))
    for y in (0.18, 0.0, -0.18):
        spots.append((xm + WB / 2 + 0.004, yb + y * H / 0.52))
    for i in range(nx):
        spots.append((xm + WB / 2 - WB * i / (nx - 1), yb - H / 2 - 0.004))
    for y in (-0.18, 0.0, 0.18):
        spots.append((xm - WB / 2 - 0.004, yb + y * H / 0.52))
    g.mat("black")
    M = np.array([[1, 0, 0], [0, 0, 1], [0, -1, 0]], float)           # y -> -z
    for i, (x, y) in enumerate(spots):
        lathe(g, [(0.0145, 0.0), (0.0140, 0.012), (0.011, 0.014)], 9, S(0.09, 0.085, 0.08), (x, y, zb - 0.020), M, close=False)
        al = (i % 3) / 3.0 * 0.9
        lathe(izz.mat("izzosor"), [(0.010, 0.010), (0.0175, 0.022), (0.0185, 0.031), (0.0125, 0.043), (0.0, 0.047)], 10, (1.0, 0.86, 0.60, al), (x, y, zb - 0.020), M, close=False)
    # --- the valance: a striped cloth with a scalloped hem along three sides
    g.mat("vaszon")
    under = yb - H / 2 - 0.012

    def cloth(at, N_, w, seed):
        """at(u, v): a place u along, v down the cloth."""
        for i in range(N_):
            c = (RED if i % 2 else S(0.93, 0.88, 0.74))
            for sg in (1, -1):
                rows = []
                for a in np.linspace(0, 1, 7):
                    u = (i + a) / N_
                    hem = 0.120 + 0.048 * math.sin(a * math.pi) ** 0.6
                    rows.append([at(u, v * hem, sg * 0.0008) for v in np.linspace(0, 1, 5)])
                s5 = len(g.f)
                loft(g, rows, lambda p, i_, k: mul(c, (0.93, 0.98, 1.0, 1.0, 0.97, 0.95, 0.92)[i_] * (0.95 + 0.10 * fbm(p, 3, seed + i)) * (1.0 - 0.13 * smooth(0.5, 1.0, k / 4))), closed=False)
                g.turn(s5, at(0.5, 0.05, sg * 1.0) - at(0.5, 0.05, 0.0))
    fold = lambda u, v, k: 0.012 * math.sin(u * k + 0.6) * smooth(0.0, 0.14, v) + 0.006 * math.sin(u * k * 2.7) * smooth(0.0, 0.14, v)
    cloth(lambda u, v, o: np.array([xm - WB / 2 + 0.012 + (WB - 0.024) * u, under - v, zb + 0.004 + fold(u, v, 31) - o]), 20, WB, 3)
    for x, sg in ((xm - W / 2 + 0.006, -1), (xm + W / 2 - 0.006, 1)):
        cloth(lambda u, v, o, x=x, sg=sg: on_flap(x, D * (1 - u), -0.008) + np.array([sg * (0.010 + fold(u, v, 16) + o), -v, 0]), 9, D, 40 + sg)
    # --- three lamps in enamel shades on short pipes
    for x in (x0 + 0.33, xm, x1 - 0.33):
        a = on_flap(x, 0.50, -0.018)
        g.mat("black")
        rod(g, a + (0, 0.004, 0), a - (0, 0.012, 0), 0.034, 0.030, 16, S(0.08, 0.075, 0.07), 0.003)
        tube(g, [a, a - (0, 0.055, 0)], 0.007, 8, S(0.08, 0.075, 0.07), caps="flat")
        c = a - np.array([0, 0.055, 0])
        g.mat("glaze")
        prof = [(0.022, 0.004), (0.030, -0.006), (0.042, -0.018), (0.112, -0.066), (0.119, -0.073), (0.116, -0.075), (0.108, -0.069), (0.040, -0.024), (0.0, -0.014)]
        lathe(g, prof, 36, lambda t, k, p: worn(S(0.055, 0.17, 0.12), 0.25 * smooth(0, 0.5, fbm((math.cos(t), math.sin(t), k), 2, x))) if k < 4 else (S(0.93, 0.91, 0.84) if k > 5 else S(0.07, 0.07, 0.07)), c, close=False)
        lathe(izz.mat("izzosor"), [(0.012, -0.020), (0.020, -0.034), (0.027, -0.052), (0.022, -0.068), (0.010, -0.077), (0.0, -0.079)], 14, (1.0, 0.80, 0.50, 1.0), c, close=False)
    oriascsiga.lens(izz, stands())
    oriascsiga.footlights(g, izz, stands())
    return [build("kocsi_csapo", g, 42.0), build("kocsi_izzok", izz, 60.0), build("kocsi_cegtabla_kepek", kep, 60.0, weighted=False)]


# ------------------------------------------------------------------ the rest of the roof

def rack():
    """The snail's cradle with its wires, a roof rack in front of it with crates and a rolled cover,
    a vent and the gutters."""
    g = Geo().mat("iron")
    st = lambda i, j, p: rusty(p, S(0.20, 0.19, 0.175), 0.55, 3)
    X, Z = SNAIL
    for dx in (-0.86, -0.28, 0.36):
        x = X + dx
        q = [(x, roof_y(x, z) + (0.012 if abs(z) > 0.55 else 0.040), z) for z in np.linspace(-0.60, 0.60, 11)]
        tube(g, q, 0.022, 6, st, ry=0.013, up=(0, 1, 0), square=0.8)
    for z in (-0.17, 0.17):
        tube(g, [(X - 1.02, roof_y(X - 1.02, z) + 0.046, z), (X + 0.52, roof_y(X + 0.52, z) + 0.046, z)], 0.018, 6, st, ry=0.010, up=(0, 1, 0), square=0.8)
    # the frame he stands on
    base = roof_y(X, 0) + 0.050
    top_ = base + RAISE - 0.006
    for z in (-0.17, 0.17):
        xs = np.linspace(X - 0.98, X + 0.46, 7)
        tube(g, [(X - 1.04, top_, z), (X + 0.52, top_, z)], 0.018, 6, st, ry=0.012, up=(0, 1, 0), square=0.8, caps="flat")
        for i, x in enumerate(xs):
            if i % 2 == 0:
                tube(g, [(x, roof_y(x, z) + 0.040, z), (x, top_, z)], 0.0125, 6, st, square=0.8, up=(1, 0, 0))
            if i < 6:
                a, b = (roof_y(xs[i], z) + 0.050, top_ - 0.010)
                tube(g, [(xs[i], a if i % 2 == 0 else b, z), (xs[i + 1], b if i % 2 == 0 else a, z)], 0.0085, 6, st)
    for x in (X - 0.98, X - 0.26, X + 0.46):
        tube(g, [(x, top_, -0.23), (x, top_, 0.23)], 0.016, 6, st, ry=0.010, up=(0, 1, 0), square=0.8, caps="flat")
        tube(g, [(x, roof_y(x, 0.17) + 0.050, -0.17), (x, top_ - 0.010, 0.17)], 0.0075, 6, st)
    g.mat("wire")
    for (dx, dz), (p, n) in zip(((-0.62, -0.64), (-0.62, 0.64), (0.40, -0.64), (0.40, 0.64)), oriascsiga.anchors()):
        a = np.array([X + dx, roof_y(X + dx, dz) + 0.012, dz])
        b = stands() + p + n * 0.040
        d = unit(b - a)
        screw(g, a, (0, 1, 0), 0.012, S(0.45, 0.43, 0.38))
        tube(g, [a, a + d * 0.05, a + d * 0.06, a + d * 0.13, a + d * 0.14], [0.0040, 0.0040, 0.0085, 0.0085, 0.0040], 8, S(0.56, 0.55, 0.50), caps="flat")
        tube(g, [a + d * 0.13, b], 0.0024, 5, S(0.52, 0.51, 0.47))
        tube(g, [b - d * 0.10, b - d * 0.03], 0.0046, 6, S(0.60, 0.58, 0.53))
    # the rack over the cab
    rk = lambda i, j, p: alu(p, 0.95)
    g.mat("alu")
    x0, x1, zz, up = 0.34, 1.58, 0.60, 0.13
    for z in (-zz, zz):
        for y in (0.055, up):
            tube(g, [(x, roof_y(1.0, zz) + y, z) for x in np.linspace(x0, x1, 5)], 0.0105, 8, rk)
        for x in np.linspace(x0, x1, 4):
            tube(g, [(x, roof_y(x, z) - 0.004, z), (x, roof_y(1.0, zz) + up, z)], 0.0085, 7, rk)
            box(g, (x, roof_y(x, z) + 0.006, z), (0.05, 0.012, 0.035), 0.003, None, lambda l, p: alu(p, 0.8))
    for x in (x0, x1):
        tube(g, [(x, roof_y(1.0, zz) + up, z) for z in np.linspace(-zz, zz, 5)], 0.0105, 8, rk)
    for x in np.linspace(x0, x1, 7):
        tube(g, [(x, roof_y(1.0, zz) + 0.055, -zz), (x, roof_y(1.0, zz) + 0.062, 0), (x, roof_y(1.0, zz) + 0.055, zz)], 0.0085, 7, rk)
    f = roof_y(1.0, zz) + 0.066
    from shed import crate
    for at, sz, seed, a in (((0.63, f, 0.16), (0.42, 0.17, 0.62), 3, 0.05), ((0.65, f + 0.185, 0.19), (0.40, 0.16, 0.58), 8, -0.07)):
        crate(g, at, sz, seed, a)
    # a rolled ground sheet with two straps
    g.mat("vaszon")
    c = np.array([1.24, f + 0.098, 0.0])
    grn = S(0.23, 0.30, 0.20)
    P = [(math.cos(t) * (0.022 + 0.074 * t / (TAU * 3.0)), math.sin(t) * (0.022 + 0.074 * t / (TAU * 3.0))) for t in np.linspace(0, TAU * 3.0, 54)]
    zs = np.linspace(-0.52, 0.52, 9)
    for sg in (1, -1):
        s0 = len(g.f)
        loft(g, [[c + (a * (1 + 0.05 * sg * 0), b, z + 0.01 * math.sin(z * 9)) for a, b in P] for z in zs], lambda p, i, k: mul(grn, 0.85 + 0.2 * fbm(p, 5, 3) + 0.12 * math.sin(k * 0.9)), closed=False, flip=sg < 0)
        for i in range(s0, len(g.f)):
            g.set[i] = True
    g.mat("leather")
    for z in (-0.27, 0.27):
        tube(g, [c + (math.cos(t) * 0.0985, math.sin(t) * 0.0985, z) for t in np.linspace(0, TAU, 26, endpoint=False)], 0.017, 6, S(0.30, 0.17, 0.09), closed=True, ry=0.003, up=lambda i: (math.cos(i / 26 * TAU), math.sin(i / 26 * TAU), 0), square=0.7)
        box(g, c + (0.070, 0.074, z), (0.030, 0.006, 0.040), 0.002, rot((0, 0, 1), -0.78), S(0.60, 0.48, 0.26))
    # a mushroom vent behind the snail, and gutters along both sides
    g.mat("lemez")
    vx = -1.86
    y = roof_y(vx, 0)
    lathe(g, [(0.070, -0.01), (0.068, 0.045), (0.112, 0.050), (0.120, 0.058), (0.104, 0.082), (0.050, 0.098), (0.0, 0.102)], 28, lambda t, k, p: rusty(p, CREAM, 0.6, 5), (vx, y, 0.05), close=False)
    for sg in (-1, 1):
        q = []
        for x in np.linspace(-2.02, 1.62, 26):
            a = ka.roof_ring(ka.SHOP.dom(x, ka.YR)[0] if sg < 0 else ka.FAR.dom(x, ka.YR)[0], 0.30, 0.007)
            q.append(a)
        tube(g, q, 0.013, 6, lambda i, j, p: skin(p, 1.5, 0.15), ry=0.008, up=(0, 0.5, sg), square=0.5)
    return [build("kocsi_teto", g, 42.0)]


ALL = [snail, flap, rack]
