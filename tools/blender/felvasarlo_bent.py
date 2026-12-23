"""Inside the snail buyer's van and round it: boarded walls, shelves with crates of snails, the
counter with its scale, the old till, Gizi in her jar, net sacks, the chalkboard, crates, and the
folding table and lamp he takes down into the cellar. See felvasarlo.py."""
import math
import random

import numpy as np

import kocsi_alak as ka
from kocsi_alak import BACK, COCOA, CREAM, FAR, FLOOR, HATCH, SHOP, YR, alu, roof_y, rusty
from shapes import S, TAU, Geo, board, box, build, fbm, lathe, lay, loft, mesh2d, mix, mul, rod, rot, rrect, screw, smooth, spline, tube, turned, unit, worn

SAGE, SHELFW = S(0.43, 0.50, 0.33), S(0.62, 0.45, 0.27)
IN = 0.055                                      # the lining's face, this far in from the paint
X0, X1 = -2.165, 0.935
TOP_Y = 0.900                                   # the counter
ZC = (-0.665, -1.300)                           # its back and front edge
BRASS = S(0.80, 0.60, 0.28)
FACE_OUT = np.array([[-1, 0, 0], [0, 1, 0], [0, 0, -1]], float)       # turns what faces +z towards the customers


# ------------------------------------------------------------------ snails by the crate

TONES = [(S(0.80, 0.62, 0.38), S(0.40, 0.23, 0.12)), (S(0.70, 0.49, 0.27), S(0.33, 0.18, 0.10)), (S(0.90, 0.78, 0.55), S(0.52, 0.33, 0.18)), (S(0.62, 0.42, 0.24), S(0.27, 0.15, 0.09)), (S(0.86, 0.66, 0.34), S(0.36, 0.19, 0.09))]


def nut(g, R, at, M, seed, turns=1.65, seg=8, step=8):
    """A Roman snail that has gone in for the night, by the hundred: only what a heap shows of it."""
    base, band = TONES[seed % len(TONES)]
    g.mat("glaze")
    n = int(turns * step)
    rows, mids, big = [], [], 0.0
    for i in range(n + 1):
        a = -(n - i) / step * TAU
        k = 2.02 ** (a / TAU)
        rho, r = R * 0.50 * k, R * 0.485 * k
        yc = R * 0.98 * (1 - k)
        c, s = math.cos(a), math.sin(a)
        row = []
        for j in range(seg):
            t = TAU * j / seg
            p = np.asarray(at) + M @ np.array([c * (rho + r * math.cos(t)), yc + r * 1.02 * math.sin(t) - 0.10 * r * math.cos(t), s * (rho + r * math.cos(t))])
            q = mul(base, 0.90 + 0.14 * math.sin(i * 2.6 + seed) + 0.10 * fbm(p, 14, seed))
            for at_, w in ((0.70, 0.36), (2.10, 0.36)):
                d = abs((t - at_ + math.pi) % TAU - math.pi)
                q = mix(q, band, 0.80 * smooth(w * 1.7, w * 0.6, d))
            row.append(g.vert(p, mix(q, mul(base, 1.2), 0.5 * smooth(n - 2, n, i))))
        rows.append(row)
        mids.append(np.asarray(at) + M @ np.array([c * rho, yc, s * rho]))
    f = [np.array([g.v[k] for k in (rows[n - 1][0], rows[n][0], rows[n][1], rows[n - 1][1])])][0]
    out = np.cross(f[2] - f[0], f[3] - f[1]) @ (f.mean(0) - mids[n]) > 0
    for i in range(n):
        for j in range(seg):
            q = [(i, j), (i + 1, j), (i + 1, (j + 1) % seg), (i, (j + 1) % seg)]
            uv = [((i + (k in (1, 2))) * 0.02, (j + (k in (2, 3))) * 0.02) for k in range(4)]
            g.face([rows[x][y] for x, y in (q if out else q[::-1])], uv if out else uv[::-1])
    # the skin it has closed its door with
    e = [g.vert(np.asarray(g.v[k]) * 0.94 + mids[n] * 0.06, S(0.84, 0.78, 0.66)) for k in rows[n]]
    e = e if (np.cross(np.array(g.v[e[1]]) - mids[n], np.array(g.v[e[2]]) - mids[n]) @ (mids[n] - mids[n - 1])) > 0 else e[::-1]
    g.face(e, [(0.02 * math.cos(k), 0.02 * math.sin(k)) for k in range(seg)])


def heap(g, w, d, y, seed, n=14, R=0.046, rise=0.035):
    """Snails w by d wide, the lowest at height y."""
    rnd = random.Random(seed)
    g.mat("fold")
    m = 5
    s0 = len(g.f)
    lay(g, mesh2d([(-w / 2, -d / 2), (w / 2, -d / 2), (w / 2, d / 2), (-w / 2, d / 2)], [], [(a, b) for a in np.linspace(-w / 2, w / 2, m) for b in np.linspace(-d / 2, d / 2, m)]), lambda a, b: (a, y + rise * 0.5 * (1 - (2 * a / w) ** 2), b), S(0.30, 0.22, 0.15))
    g.turn(s0, (0, 1, 0))
    done = []
    for i in range(n):
        best = None
        for _ in range(24):
            a, b = rnd.uniform(-w / 2 + R, w / 2 - R), rnd.uniform(-d / 2 + R, d / 2 - R)
            q = min([math.hypot(a - p[0], b - p[1]) for p in done] or [9])
            if best is None or q > best[0]:
                best = (q, a, b)
        _, a, b = best
        done.append((a, b))
        M = rot((0, 1, 0), rnd.uniform(0, TAU)) @ rot((1, 0, 0), rnd.uniform(-1.1, 1.1)) @ rot((0, 1, 0), rnd.uniform(0, TAU))
        nut(g, R * rnd.uniform(0.82, 1.12), (a, y + R * 0.55 + rise * (1 - (2 * a / w) ** 2) * (1 - (2 * b / d) ** 2) + rnd.uniform(0, 0.012), b), M, rnd.randrange(50))


def lath(g, a, b, w, t, side, col, bev=0.0016):
    """A thin sawn lath, for what is there by the dozen: eight faces and two ends."""
    a, b = np.asarray(a, float), np.asarray(b, float)
    d = unit(b - a)
    s = unit(np.asarray(side, float))
    u = np.cross(d, s)
    X, Y = w / 2, t / 2
    ring = [(X, Y - bev), (X - bev, Y), (-X + bev, Y), (-X, Y - bev), (-X, -Y + bev), (-X + bev, -Y), (X - bev, -Y), (X, -Y + bev)]
    L = float(np.linalg.norm(b - a))
    sh = (float(a @ (3.1, 1.7, 2.3)) % 1.0, float(b @ (1.3, 2.9, 0.7)) % 1.0)
    rows = [[g.vert(p + s * x + u * y, col(q, x / X, p + s * x + u * y)) for x, y in ring] for p, q in ((a, 0.0), (b, 1.0))]
    per = np.concatenate([[0], np.cumsum([math.dist(ring[k], ring[(k + 1) % 8]) for k in range(8)])])
    for k in range(8):
        n = (k + 1) % 8
        g.face((rows[0][k], rows[0][n], rows[1][n], rows[1][k]), [(sh[0], sh[1] + per[k]), (sh[0], sh[1] + per[k + 1]), (sh[0] + L, sh[1] + per[k + 1]), (sh[0] + L, sh[1] + per[k])])
    for row, flip in ((rows[0], True), (rows[1], False)):
        q = [g.vert(g.v[i], mul(g.c[i], 0.62)) for i in row]
        uv = [(sh[0] + x * 0.15, sh[1] + y) for x, y in ring]
        g.face(q[::-1] if flip else q, uv[::-1] if flip else uv)


def crate_of(g, at, size, seed, a=0.0, n=14, fill=True):
    """A slatted fruit crate, full of snails or empty."""
    from shed import wood_tone
    base = S(0.70, 0.55, 0.36)
    w, h, d = size
    s0 = len(g.v)
    g.mat("wood")
    rnd = random.Random(seed)
    for sx in (-1, 1):
        for sz in (-1, 1):
            lath(g, (sx * (w / 2 - 0.014), 0, sz * (d / 2 - 0.014)), (sx * (w / 2 - 0.014), h + 0.012, sz * (d / 2 - 0.014)), 0.024, 0.024, (1, 0, 0), wood_tone(base, seed + sx + sz * 2), 0.003)
    m = max(2, int(h / 0.075))
    sl = h / m
    for i in range(m):
        y = sl * (i + 0.5)
        for sz in (-1, 1):
            t = rnd.uniform(-0.004, 0.004)
            lath(g, (-w / 2, y - t, sz * (d / 2 + 0.003)), (w / 2, y + t, sz * (d / 2 + 0.003)), sl - 0.014, 0.008, (0, 1, 0), wood_tone(base, seed + i * 1.3 + sz))
        for sx in (-1, 1):
            t = rnd.uniform(-0.004, 0.004)
            lath(g, (sx * (w / 2 + 0.003), y - t, -d / 2 + 0.004), (sx * (w / 2 + 0.003), y + t, d / 2 - 0.004), sl - 0.014, 0.008, (0, 1, 0), wood_tone(base, seed + i * 2.3 + sx))
    if fill:
        heap(g, w - 0.03, d - 0.03, h - 0.055, seed * 7 + 1, n)
    else:
        for i in range(5):
            z = -d / 2 + d * (i + 0.5) / 5
            lath(g, (-w / 2 + 0.004, 0.010, z), (w / 2 - 0.004, 0.010, z), d / 5 - 0.010, 0.008, (0, 0, 1), wood_tone(mul(base, 0.85), seed + i))
    # nail heads down the corners
    g.mat("iron")
    for sx in (-1, 1):
        for i in range(m):
            x, y, z = sx * (w / 2 - 0.014), sl * (i + 0.5), -d / 2 - 0.0074
            q = [g.vert((x + math.cos(k * TAU / 6) * 0.003, y + math.sin(k * TAU / 6) * 0.003, z), S(0.24, 0.21, 0.19)) for k in range(6)]
            g.face(q[::-1], [(0.003 * k, 0.0) for k in range(6)])
    g.move(rot((0, 1, 0), a), at, s0)


# ------------------------------------------------------------------ the room

def grid(xs, ys):
    X, Y = np.meshgrid(xs, ys)
    return np.stack([X.ravel(), Y.ravel()], 1)


def room():
    from rooms import boarded
    from felvasarlo import flat_sheet
    g, kep = Geo(), Geo()
    rnd = random.Random(5)
    k1 = [rnd.uniform(0.92, 1.06) for _ in range(90)]

    def green(p, i, dp):
        c = mul(SAGE, k1[i % 90] * (1 + 0.05 * fbm(p, 1.6, 4)))
        c = mix(c, S(0.35, 0.30, 0.20), 0.30 * smooth(0.0, 0.5, fbm(p, 2.4, 9)) * smooth(1.0, 0.45, p[1]))
        return worn(mix(c, S(0.17, 0.18, 0.12), 0.45 * min(1.0, dp * 3) + 0.35 * dp), 0.20 * smooth(0.2, 0.6, fbm(p, 1.7, 14)) + 0.25 * smooth(0.62, 0.44, p[1]))

    def pale(p, i, dp):
        c = mul(S(0.86, 0.81, 0.66), k1[(i + 40) % 90] * (1 + 0.04 * fbm(p, 1.6, 4)))
        c = mix(c, S(0.52, 0.42, 0.27), 0.45 * math.exp(-((p[0] + 0.44) / 0.35) ** 2 - (p[2] / 0.35) ** 2) * (0.7 + 0.5 * fbm(p, 4, 2)))
        return mix(c, S(0.36, 0.32, 0.24), 0.45 * min(1.0, dp * 3) + 0.35 * dp)
    g.mat("deszka")
    box_ = [(X0 + 0.03, FLOOR), (X1, FLOOR), (X1, YR + 0.02), (X0 + 0.03, YR + 0.02)]
    x, y, r = ka.PORT
    port = [(x + math.cos(t) * r, y + math.sin(t) * r) for t in np.linspace(0, TAU, 30, endpoint=False)]
    boarded(g, box_, [port], 1, FLOOR, YR + 0.02, lambda a, b, off: FAR.at(a, b, -IN + off), green, (0, 0, -1), pitch=0.105, across=0.20, seed=3)
    boarded(g, box_, [ka.hatch()], 1, FLOOR, YR + 0.02, lambda a, b, off: SHOP.at(a, b, -IN + off), green, (0, 0, 1), pitch=0.105, across=0.20, seed=4)
    zz = 0.875
    arc = [(-(ka.hw_(YR) - 0.05) + (ka.RR - 0.03) * (1 - math.cos(q)), YR + (ka.HR - 0.045) * math.sin(q)) for q in np.linspace(0, math.pi / 2, 9)]
    arc += [(z, roof_y(-0.6, z) - 0.050) for z in np.linspace(-0.42, 0.42, 7)] + [(-z, q) for z, q in arc[::-1]]
    arc = np.array(arc)
    top = [(z, float(np.interp(z, arc[:, 0], arc[:, 1])) + 0.012) for z in np.linspace(zz, -zz, 25)]
    ends = [(-zz, FLOOR), (zz, FLOOR)] + top
    a, b, w, h = ka.REAR
    boarded(g, ends, [rrect(sg * a, b, w, h, 0.07, 6) for sg in (-1, 1)], 0, -zz, zz, lambda z, q, off: (ka.xb_(q) + IN - off, q, z), green, (1, 0, 0), pitch=0.105, across=0.20, seed=5)
    boarded(g, ends, [], 0, -zz, zz, lambda z, q, off: (X1 + off, q, z), green, (-1, 0, 0), pitch=0.105, across=0.25, seed=6)
    # the ceiling follows the roof
    L = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(arc, axis=0), axis=1))])
    boarded(g, [(X0, 0), (X1, 0), (X1, L[-1]), (X0, L[-1])], [], 1, 0, L[-1], lambda q, t, off: (q, float(np.interp(t, L, arc[:, 1])) + off, float(np.interp(t, L, arc[:, 0]))), pale, (0, -1, 0), pitch=0.115, across=0.6, seed=7)
    # corner posts and a rail where the green ends
    g.mat("painted")
    for x_ in (X0 + 0.035, X1 - 0.018):         # they lean in with the walls
        for sg in (-1, 1):
            q = [(x_ + (ka.xb_(y_) - ka.xb_(FLOOR) if x_ < 0 else 0.0), y_, sg * (ka.hw_(y_) - IN - 0.030)) for y_ in (FLOOR, 1.0, 1.5, YR)]
            for a_, b_ in zip(q[:-1], q[1:]):
                board(g, a_, b_, 0.055, 0.055, (1, 0, 0), mul(SAGE, 0.82), 0.005, 1, 0, sg, wear=0.35, ends=1.0)
    for sg, wall in ((1, FAR), (-1, SHOP)):
        board(g, wall.at(X0 + 0.05, YR + 0.004, -IN - 0.010), wall.at(X1 - 0.01, YR + 0.004, -IN - 0.010), 0.045, 0.020, (0, 1, 0), mul(SAGE, 0.80), 0.004, 3, 0, sg, wear=0.3)
    for f in (lambda y_: ka.xb_(y_) + IN + 0.012, lambda y_: X1 - 0.012):
        tube(g, [(f(y_), y_ - 0.014, z) for z, y_ in arc], 0.018, 6, lambda i, j, p: worn(mul(SAGE, 0.80 + 0.1 * fbm(p, 9, 2)), 0.2), ry=0.016, up=(0, 1, 0), square=0.7, caps="flat")
    # the floor
    g.mat("wood")
    for i in range(10):
        z = -0.80 + 1.60 * (i + 0.5) / 10
        board(g, (X0 + 0.02, FLOOR - 0.012, z), (X1, FLOOR - 0.012, z), 0.157, 0.024, (0, 0, 1), lambda q, x_, p, i=i: mix(mul(S(0.44, 0.31, 0.19), 0.9 + 0.10 * math.sin(i * 7.1) + 0.12 * fbm(p, 3, i)), S(0.22, 0.17, 0.12), 0.4 * smooth(0.0, 0.5, fbm(p, 2.2, 7))), 0.003, 3, 0.001, i * 1.3)
    # --- shelves on the far wall
    wall_z = lambda y_: ka.hw_(y_) - IN - 0.004
    wood = lambda q, x_, p: mul(SHELFW, 0.92 + 0.16 * fbm(p, 6, 3))
    for y_, xa, xb, d in ((1.170, -2.05, 0.10, 0.34), (1.560, -2.05, 0.10, 0.27)):
        z = wall_z(y_)
        g.mat("wood")
        board(g, (xa, y_, z - d / 2), (xb, y_, z - d / 2), d, 0.026, (0, 0, 1), wood, 0.004, 4, 0.002, y_, wear=0.0)
        board(g, (xa, y_ + 0.020, z - d + 0.008), (xb, y_ + 0.020, z - d + 0.008), 0.036, 0.012, (0, 1, 0), lambda q, x_, p: mul(SHELFW, 0.85 + 0.16 * fbm(p, 6, 5)), 0.003, 3)
        g.mat("iron")
        for x_ in np.linspace(xa + 0.12, xb - 0.12, 4):
            st = lambda i, j, p: rusty(p, S(0.13, 0.125, 0.12), 0.4, 2)
            tube(g, [(x_, y_ - 0.016, z - d + 0.05), (x_, y_ - 0.016, z), (x_, y_ - 0.17, z)], 0.012, 6, st, ry=0.004, up=lambda i: (0, 1, 0) if i == 0 else (0, 0, -1), square=0.7)
            tube(g, spline([(x_, y_ - 0.022, z - d + 0.07), (x_, y_ - 0.070, z - d * 0.40), (x_, y_ - 0.16, z - 0.008)], 9), 0.006, 6, st)
    # crates of the night's snails: two rows on the floor, three on the lower shelf
    zf = 0.575
    for i, (x_, n) in enumerate(((-1.82, 0), (-1.26, 0), (-0.70, 0), (-0.14, 0))):
        crate_of(g, (x_, FLOOR + 0.012, zf), (0.50, 0.24, 0.40), 11 + i, 0.02 * (-1) ** i, 0, False)
    for i, x_ in enumerate((-1.80, -1.24, -0.68, -0.13)):
        crate_of(g, (x_, FLOOR + 0.270, zf - 0.01), (0.50, 0.21, 0.40), 21 + i, 0.03 * (-1) ** (i + 1), 16)
    zs = wall_z(1.17) - 0.18
    for i, (x_, n) in enumerate(((-1.76, 11), (-1.22, 11), (-0.16, 11))):
        crate_of(g, (x_, 1.184, zs), (0.46, 0.17, 0.29), 31 + i, 0.03 * (-1) ** i, n)
    # a stack of empty tins and cups between them; jars of what his wife makes of the small ones
    from shed import tin
    from things import jar, placed
    glass = Geo()
    tin(g, (-0.80, 1.184, zs - 0.02), 0.062, 0.155, S(0.55, 0.16, 0.10), S(0.90, 0.84, 0.66), seed=4)
    tin(g, (-0.655, 1.184, zs + 0.05), 0.052, 0.120, S(0.16, 0.30, 0.36), S(0.88, 0.82, 0.66), seed=6)
    tin(g, (-0.66, 1.184, zs - 0.07), 0.045, 0.085, S(0.60, 0.44, 0.14), S(0.90, 0.84, 0.66), seed=8)
    zj = wall_z(1.56) - 0.135

    def pate(q, r_, h_):
        q.mat("fold")
        lathe(q, [(0.0, 0.0), (r_, 0.0), (r_, h_ * 0.94), (r_ * 0.6, h_ * 0.97), (0.0, h_ * 0.965)], 16, lambda t, k, p: mul(S(0.60, 0.40, 0.22), 0.8 + 0.4 * fbm(p, 60, 3)), close=False)

    def greens(q, r_, h_):
        q.mat("glaze")
        lathe(q, [(0.0, 0.0), (r_, 0.0), (r_, h_ * 0.9), (0.0, h_ * 0.9)], 16, lambda t, k, p: mul(S(0.30, 0.40, 0.12), 0.7 + 0.5 * fbm(p, 50, 3)), close=False)
    lids = (S(0.62, 0.12, 0.08), S(0.80, 0.62, 0.20), S(0.88, 0.85, 0.76), S(0.18, 0.34, 0.24))
    rnd = random.Random(9)
    x_ = -1.98
    i = 0
    while x_ < 0.02:
        r_, h_ = rnd.choice(((0.045, 0.135), (0.040, 0.105), (0.052, 0.165), (0.036, 0.090)))
        if rnd.random() < 0.86:
            q = (x_ + r_, 1.573, zj + rnd.uniform(-0.045, 0.055))
            jar(g, glass, q, r_, h_, rnd.choice((pate, pate, greens)), lids[i % 4], (0.72, 0.80, 0.74, 0.10), ((S(0.72, 0.16, 0.12), S(0.92, 0.88, 0.78)) if i % 5 == 1 else None))
        x_ += 2 * r_ + rnd.uniform(0.012, 0.05)
        i += 1
    # his licence in a frame by the round window; a calendar would only hurry him
    n_ = -unit(np.array([0, 0, 1.0]))
    at = FAR.at(0.785, 1.555, -IN - 0.012)
    flat_sheet(kep, "engedely", at, (-1, 0, 0), (0, 1, 0), 0.185)
    g.mat("wood")
    q = rrect(0.785, 1.555, 0.197, 0.266, 0.003, 1)
    tube(g, [FAR.at(a_, b_, -IN - 0.010) for a_, b_ in q], 0.011, 6, S(0.30, 0.18, 0.10), closed=True, ry=0.010, up=(0, 0, -1), square=0.7)
    # a lamp over it all, on its flex
    g.mat("glaze")
    c = np.array([-0.44, 1.985, 0.10])
    lathe(g, [(0.020, 0.0), (0.030, -0.010), (0.042, -0.022), (0.125, -0.072), (0.133, -0.080), (0.129, -0.082), (0.118, -0.074), (0.040, -0.028), (0.0, -0.018)], 32, lambda t, k, p: worn(S(0.055, 0.17, 0.12), 0.25) if k < 4 else (S(0.93, 0.91, 0.84) if k > 5 else S(0.07, 0.07, 0.07)), c, close=False)
    g.mat("black")
    tube(g, [c, c + (0, 0.09, 0)], 0.005, 6, S(0.06, 0.06, 0.06))
    bulb = Geo().mat("izzosor")
    lathe(bulb, [(0.012, -0.022), (0.022, -0.038), (0.029, -0.058), (0.024, -0.074), (0.010, -0.084), (0.0, -0.086)], 14, (1.0, 0.80, 0.50, 1.0), c, close=False)
    # net sacks hanging by the front wall
    for (x_, z, y_, sd) in ((0.74, 0.42, 1.86, 3), (0.60, 0.70, 1.84, 5)):
        g.mat("wire")
        tube(g, spline([(x_, y_ + 0.17, z), (x_, y_ + 0.05, z), (x_ + 0.012, y_ + 0.012, z), (x_, y_ - 0.008, z), (x_ - 0.012, y_ + 0.008, z)], 12), 0.0035, 6, S(0.50, 0.49, 0.46))
        sack_of(g, (x_, y_ - 0.46, z), sd, 0.80)
    return [build("kocsi_bent", g, 42.0), build("kocsi_bent_uveg", glass, 60.0), build("kocsi_bent_izzo", bulb, 60.0), build("kocsi_bent_kepek", kep, 60.0, weighted=False)]


def sack_of(g, at, seed, k=1.0):
    """An onion net crammed with snails, standing (or hanging) by its knotted neck."""
    rnd = random.Random(seed)
    at = np.asarray(at, float)
    H, R = 0.40 * k, 0.150 * k
    line = spline([(0.0, 0.60, 0), (0.05, 0.84, 0), (0.14, 0.98, 0), (0.28, 1.03, 0), (0.42, 0.95, 0), (0.55, 0.74, 0), (0.66, 0.45, 0), (0.75, 0.22, 0), (0.83, 0.12, 0), (0.90, 0.15, 0), (1.0, 0.27, 0)], 60)
    prof = lambda t: R * float(np.interp(t, line[:, 0], line[:, 1]))
    # deep in the heap one sees nothing but shade
    lathe(g.mat("filc"), [(0.0, 0.012)] + [(max(0.003, prof(t) - 0.040 * k), t * H + 0.006) for t in np.linspace(0.05, 0.66, 8)] + [(0.0, 0.69 * H)], 12, S(0.105, 0.070, 0.045), at, close=False)
    # one against the other all the way round, tighter towards the neck
    n = 74
    ts = np.linspace(0.03, 0.70, 200)
    area = np.cumsum([prof(t) for t in ts])
    for i in range(n):
        t = float(np.interp((i + 0.5) / n * area[-1], area, ts))
        a = i * 2.39996 + seed
        r = max(0.0, prof(t) - 0.027 * k)
        M = rot((0, 1, 0), -a + math.pi / 2) @ rot((1, 0, 0), rnd.uniform(0.5, 1.9)) @ rot((0, 1, 0), rnd.uniform(0, TAU))
        nut(g, 0.0415 * k * rnd.uniform(0.88, 1.12), at + (math.cos(a) * r, max(0.030 * k, t * H), math.sin(a) * r), M, rnd.randrange(50), 1.25, 7, 7)
    g.mat("canvas")
    red = S(0.62, 0.17, 0.07)
    N = 15
    for s in (-1, 1):
        for i in range(N):
            P = []
            for t in np.linspace(0.0, 1.0, 17):
                a = TAU * i / N + s * t * 1.9
                r = prof(t) + 0.0065 * k + 0.0015 * math.sin(i * 2.1 + t * 40)
                P.append(at + (math.cos(a) * r, max(0.0015, t * H + 0.002), math.sin(a) * r))
            tube(g, P, 0.0014, 3, lambda i_, k_, p: mul(red, 0.85 + 0.3 * rnd.random()), caps=None)
    for y in (0.822, 0.842):
        tube(g, [at + (math.cos(a) * (prof(y) + 0.008 * k), y * H, math.sin(a) * (prof(y) + 0.008 * k)) for a in np.linspace(0, TAU, 12, endpoint=False)], 0.0036, 5, S(0.80, 0.74, 0.56), closed=True)


def zsak():
    g = Geo()
    sack_of(g, (0, 0, 0), 11, 1.0)
    return [build("zsak", g, 50.0)]


# ------------------------------------------------------------------ the counter

def pult():
    """The counter itself: a thick board on brackets that sticks out of the hatch."""
    g = Geo().mat("wood")
    x0, x1 = HATCH[0] - 0.035, HATCH[1] + 0.035
    n = 4
    dz = (ZC[0] - ZC[1]) / n
    oak = S(0.60, 0.42, 0.245)

    def top(q, x, p):
        c = mul(oak, 1 + 0.12 * fbm(p, 6, 2))
        c = mix(c, S(0.20, 0.13, 0.08), 0.55 * smooth(0.22, 0.60, fbm((p[0], 0, p[2]), 4.2, 4)))          # thirty years of wet buckets
        for cx, cz, r in ((-0.88, -1.02, 0.105), (-0.70, -1.14, 0.100), (-0.20, -1.06, 0.040)):
            d = abs(math.hypot(p[0] - cx, p[2] - cz) - r)
            c = mix(c, S(0.17, 0.11, 0.07), 0.55 * smooth(0.012, 0.003, d))
        return mix(c, mul(oak, 1.35), 0.45 * smooth(ZC[1] + 0.05, ZC[1], p[2]))
    for i in range(n):
        z = ZC[1] + dz * (i + 0.5)
        board(g, (x0, TOP_Y - 0.020, z), (x1, TOP_Y - 0.020, z), dz - 0.003, 0.040, (0, 0, 1), top, 0.006, 34, 0.0006, i * 2.2)
    g.mat("alu")
    tube(g, [(x, TOP_Y - 0.020, ZC[1] - 0.004) for x in np.linspace(x0 + 0.01, x1 - 0.01, 12)], 0.021, 6, lambda i, j, p: alu(p, 1.05), ry=0.004, up=(0, 0, -1), square=0.7, caps="flat")
    for x in np.linspace(x0 + 0.08, x1 - 0.08, 9):
        screw(g, (x, TOP_Y - 0.020, ZC[1] - 0.0085), (0, 0, -1), 0.0045, mul(ka.ALU, 0.6))
    g.mat("iron")
    st = lambda i, j, p: rusty(p, S(0.14, 0.13, 0.125), 0.45, 2)
    for x in (x0 + 0.16, (x0 + x1) / 2, x1 - 0.16):
        z = -ka.hw_(0.70)
        a, b, c = (x, TOP_Y - 0.043, ZC[1] + 0.05), (x, TOP_Y - 0.043, -0.95), (x, 0.700, z - 0.004)
        tube(g, [a, b, c], 0.016, 6, st, ry=0.005, up=lambda i: (0, 1, 0) if i == 0 else (0, 0, -1), square=0.7)
        P = spline([a, (x, 0.826, -1.14), (x, 0.765, -1.005), c], 14)
        tube(g, P, 0.0075, 7, st)
        # a snail wrought into the bracket
        sp = [(x, 0.818 + math.cos(t * TAU * 1.7) * 0.027 * (1 - 0.8 * t), -1.032 + math.sin(t * TAU * 1.7) * 0.027 * (1 - 0.8 * t)) for t in np.linspace(0, 1, 22)]
        tube(g, sp, 0.0055, 6, st)
    return [build("pult", g, 42.0)]


# ------------------------------------------------------------------ what stands on it (its own origin: the middle of the board's top)

def merleg():
    """The shop scale with its big face to the customers. The needle and the pan are parts of their own."""
    from felvasarlo import region
    g, kep = Geo(), Geo()
    g.mat("glaze")
    red = S(0.60, 0.115, 0.075)
    c_ = lambda p, *a: worn(mul(red, 1 + 0.08 * fbm(p, 8, 2)), 0.16 + 0.35 * smooth(0.1, 0.5, fbm(p, 12, 5)))
    # its foot
    loops = []
    for y, w, d, r in ((0.0, 0.250, 0.200, 0.030), (0.010, 0.254, 0.204, 0.032), (0.030, 0.246, 0.196, 0.032), (0.045, 0.200, 0.150, 0.034), (0.070, 0.150, 0.110, 0.034), (0.105, 0.126, 0.092, 0.032)):
        loops.append([(x, y, z) for x, z in rrect(0, 0, w, d, r, 5)])
    s0 = len(g.f)
    loft(g, loops, c_)
    g.turn(s0, lambda c: (c[0], 0.05, c[2]))
    # a round head like a clock
    yc, R = 0.215, 0.128
    M = np.array([[1, 0, 0], [0, 0, 1], [0, -1, 0]], float)      # y -> -z
    lathe(g, [(0.0, -0.052), (0.080, -0.050), (0.112, -0.038), (R, -0.012), (R + 0.002, 0.030), (R - 0.006, 0.040)], 44, lambda t, k, p: c_(M @ np.asarray(p)), (0, yc, 0), M, close=False)
    g.mat("alu")
    lathe(g, [(R - 0.004, 0.034), (R + 0.004, 0.040), (R + 0.002, 0.050), (R - 0.008, 0.053), (R - 0.014, 0.046), (R - 0.014, 0.036)], 44, lambda t, k, p: alu(p, 1.12), (0, yc, 0), M, close=False)
    u0, v0, u1, v1 = region("szamlap")
    kep.mat("kocsi")
    s0 = len(kep.f)
    mid = kep.vert((0, yc, -0.0375), (1, 1, 1))
    ring = [(math.cos(a), math.sin(a)) for a in np.linspace(0, TAU, 44, endpoint=False)]
    ids = [kep.vert((-a * (R - 0.012), yc + b * (R - 0.012), -0.0375), (1, 1, 1)) for a, b in ring]
    uv = lambda a, b: (u0 + (u1 - u0) * (0.5 + 0.485 * a), v0 + (v1 - v0) * (0.5 + 0.485 * b))
    for i in range(len(ring)):
        j = (i + 1) % len(ring)
        kep.face([mid, ids[i], ids[j]], [uv(0, 0), uv(*ring[i]), uv(*ring[j])])
    kep.turn(s0, (0, 0, -1))
    # the neck and the cross the pan rests on; brass maker's plate; levelling feet
    g.mat("steel")
    lathe(g, [(0.016, 0.0), (0.014, 0.03), (0.014, 0.062), (0.022, 0.066), (0.0, 0.068)], 18, S(0.70, 0.70, 0.71), (0, yc + R - 0.012, 0), close=False)
    g.mat("arany")
    box(g, (0, 0.034, -0.0985), (0.090, 0.020, 0.004), 0.0015, rot((1, 0, 0), 0.0), BRASS)
    g.mat("black")
    for sx in (-1, 1):
        for sz in (-1, 1):
            rod(g, (sx * 0.100, -0.0, sz * 0.075), (sx * 0.100, 0.006, sz * 0.075), 0.014, None, 12, S(0.06, 0.06, 0.06), 0.002)
    glass = Geo().mat("jar")
    lathe(glass, [(R - 0.013, 0.047), (R * 0.6, 0.0515), (0.0, 0.053)], 36, (0.86, 0.92, 0.92, 0.07), (0, yc, 0), M, close=False)
    # needle: turns about its own origin, z towards the back; pan: its middle at the origin
    n = Geo().mat("plastic")
    s0 = len(n.f)
    loft(n, [[(0.0, 0.092, 0), (0.0045, 0.074, 0), (0.0030, 0.0, 0), (0.0050, -0.028, 0), (-0.0050, -0.028, 0), (-0.0030, 0.0, 0), (-0.0045, 0.074, 0)], [(0.0, 0.092, -0.0012), (0.0045, 0.074, -0.0012), (0.0030, 0.0, -0.0012), (0.0050, -0.028, -0.0012), (-0.0050, -0.028, -0.0012), (-0.0030, 0.0, -0.0012), (-0.0045, 0.074, -0.0012)]], S(0.72, 0.08, 0.05), caps=(True, True))
    lathe(n, [(0.0125, 0.0), (0.0120, 0.003), (0.006, 0.0045), (0.0, 0.0048)], 18, S(0.10, 0.10, 0.10), (0, 0, 0), M, close=False)
    p = Geo().mat("steel")
    rr = 0.172
    lathe(p, [(0.0, 0.0), (0.060, 0.001), (0.110, 0.006), (0.150, 0.018), (rr, 0.036), (rr + 0.005, 0.040), (rr + 0.004, 0.043), (rr - 0.004, 0.040), (0.148, 0.022), (0.108, 0.010), (0.060, 0.005), (0.0, 0.004)], 48, lambda t, k, q: mul(S(0.76, 0.76, 0.75), 0.92 + 0.14 * fbm(q, 10, 3)), close=False)
    return [build("merleg", g, 42.0), build("merleg_kepek", kep, 60.0, weighted=False), build("merleg_uveg", glass, 60.0), build("merleg_mutato", n, 40.0), build("merleg_tanyer", p, 60.0)]


def kassza():
    """An old shop till: cast fronts, round keys, a glass-topped window for the sum, a crank. The drawer
    is a part of its own. It faces +z."""
    g = Geo().mat("painted_steel")
    body = S(0.33, 0.12, 0.085)
    gold = lambda p, k=1.0: mul(BRASS, k * (0.92 + 0.16 * fbm(p, 14, 3)))
    W, D = 0.30, 0.30
    g.mat("wood")
    w_ = lambda l, p: mul(S(0.32, 0.17, 0.09), 0.9 + 0.2 * fbm(p, 7, 2))
    for y, h in ((0.006, 0.012), (0.094, 0.012)):
        box(g, (0, y, 0), (W + 0.024, h, D + 0.024), 0.003, None, w_)
    for sx in (-1, 1):
        box(g, (sx * (W / 2 - 0.006), 0.050, 0), (0.014, 0.078, D), 0.002, None, w_)
    box(g, (0, 0.050, -D / 2 + 0.006), (W, 0.078, 0.014), 0.002, None, w_)
    g.mat("glaze")
    c_ = lambda p, *a: worn(mul(body, 1 + 0.08 * fbm(p, 8, 2)), 0.12 + 0.30 * smooth(0.1, 0.5, fbm(p, 12, 5)))
    side = spline([(0.142, 0.100), (0.140, 0.128), (0.112, 0.168), (0.070, 0.205), (0.052, 0.236), (0.050, 0.262)], 18)
    prof = [(z, y) for z, y in side] + [(0.050, 0.300), (0.044, 0.312), (-0.096, 0.312), (-0.104, 0.302), (-0.108, 0.100)]
    s0 = len(g.f)
    rows = [[(x, y, z) for z, y in prof] for x in np.linspace(-W / 2 + 0.012, W / 2 - 0.012, 9)]
    loft(g, rows, c_, closed=False)
    g.turn(s0, lambda c: (0, (c[1] - 0.2) * 1.2, c[2]))
    for sx in (-1, 1):
        x = sx * (W / 2 - 0.012)
        s0 = len(g.f)
        lay(g, mesh2d(prof, [], [(0.0, 0.15), (0.0, 0.2), (-0.05, 0.25), (0.05, 0.15)]), lambda a, b: (x, b, a), c_)
        g.turn(s0, (sx, 0, 0))
    g.mat("arany")
    for sx in (-1, 1):
        x = sx * (W / 2 - 0.012)
        q = prof
        tube(g, [(x, y, z) for z, y in q], 0.0065, 6, lambda i, j, p: gold(p))
        sp = [(x + sx * 0.002, 0.196 + math.cos(t * TAU * 2.1) * 0.052 * (1 - 0.86 * t), -0.036 + math.sin(t * TAU * 2.1) * 0.052 * (1 - 0.86 * t)) for t in np.linspace(0, 1, 34)]
        tube(g, sp, np.linspace(0.0050, 0.0030, 34), 6, lambda i, j, p: gold(p, 0.9))
    # keys in rows down the slope
    for r_ in range(4):
        t = 0.16 + r_ * 0.185
        i = int(t * 17)
        z, y = side[i]
        dz, dy = side[i + 1] - side[i - 1]
        n = unit(np.array([0, dz, -dy]) * -1) if False else unit(np.array([0, -dz, dy]))
        n = n if n[2] > 0 else -n
        for k in range(6):
            x = -0.105 + 0.042 * k
            a = np.array([x, y, z])
            g.mat("steel")
            rod(g, a - n * 0.004, a + n * 0.016, 0.0035, None, 6, S(0.6, 0.6, 0.6))
            g.mat("plastic")
            rod(g, a + n * 0.014, a + n * 0.021, 0.0125, 0.0120, 12, (S(0.90, 0.87, 0.76) if (k + r_) % 6 else S(0.62, 0.12, 0.08)), 0.002)
    # the window with the sum: he has never changed it
    g.mat("black")
    box(g, (0, 0.276, 0.0505), (0.205, 0.040, 0.004), 0.001, None, S(0.04, 0.038, 0.035))
    g.mat("arany")
    tube(g, [(a, b, 0.053) for a, b in rrect(0, 0.276, 0.212, 0.046, 0.008, 4)], 0.0050, 6, lambda i, j, p: gold(p), closed=True)
    g.mat("plastic")
    for k, x in enumerate((-0.066, -0.022, 0.022, 0.066)):
        box(g, (x, 0.276, 0.0535), (0.036, 0.032, 0.003), 0.001, None, S(0.92, 0.89, 0.79))
        for (a, b) in {0: ((0.0, 0.010), (0.0, -0.010)), 1: ((-0.007, 0.008), (0.007, 0.008), (0.007, -0.010)), 2: ((-0.006, 0.0), (0.006, 0.0)), 3: ((-0.007, 0.009), (0.007, 0.009), (-0.004, -0.010))}[k][:0] or ():
            pass
    g.mat("black")
    ink = S(0.05, 0.045, 0.04)
    strokes = {0: [[(-0.004, 0.006), (0.001, 0.010), (0.001, -0.010)]], 1: [[(0.006, 0.001), (0.0, -0.001), (-0.006, 0.004), (0.0, 0.010), (0.006, 0.005), (0.005, -0.004), (-0.001, -0.010)]],
               2: [[(0.0, 0.0005), (0.0055, 0.005), (0.0, 0.010), (-0.0055, 0.005), (0.0, 0.0005), (0.006, -0.005), (0.0, -0.010), (-0.006, -0.005), (0.0, 0.0005)]], 3: [[(-0.006, 0.010), (0.006, 0.010), (-0.001, -0.010)]]}
    for k, x in enumerate((-0.066, -0.022, 0.022, 0.066)):
        for l in strokes[k]:
            tube(g, [(x + a, 0.276 + b, 0.0556) for a, b in l], 0.0017, 5, ink, ry=0.0008, up=(0, 0, 1))
    g.mat("arany")
    tube(g, spline([(-0.12, 0.312, -0.03), (-0.06, 0.326, -0.03), (0.0, 0.346, -0.03), (0.06, 0.326, -0.03), (0.12, 0.312, -0.03)], 22), 0.007, 6, lambda i, j, p: gold(p))
    lathe(g, [(0.0, 0.0), (0.016, 0.002), (0.020, 0.010), (0.012, 0.022), (0.0, 0.026)], 14, lambda t, k, p: gold(p), (0, 0.342, -0.03), close=False)
    # the crank on its right-hand side
    g.mat("steel")
    a = np.array([W / 2 - 0.012, 0.150, 0.045])
    rod(g, a, a + (0.030, 0, 0), 0.011, None, 12, S(0.62, 0.62, 0.62), 0.002)
    tube(g, [a + (0.026, 0, 0), a + (0.030, 0.050, 0.030)], [0.008, 0.006], 8, S(0.66, 0.66, 0.66))
    g.mat("wood")
    turned(g, a + (0.026, 0.050, 0.030), a + (0.082, 0.050, 0.030), [(0, 0.008), (0.2, 0.0125), (0.6, 0.0140), (0.9, 0.0115), (1, 0.005)], 14, S(0.30, 0.16, 0.08))
    # --- the drawer: opens towards +z
    f = Geo().mat("wood")
    box(f, (0, 0.050, D / 2 + 0.004), (W - 0.018, 0.074, 0.014), 0.003, None, w_)
    box(f, (0, 0.020, 0), (W - 0.040, 0.006, D - 0.030), 0.001, None, w_)
    for sx in (-1, 1):
        box(f, (sx * (W / 2 - 0.024), 0.040, 0), (0.008, 0.040, D - 0.030), 0.001, None, w_)
    for x in (-0.045, 0.045):
        box(f, (x, 0.036, 0), (0.005, 0.030, D - 0.034), 0.001, None, w_)
    f.mat("arany")
    lathe(f, [(0.0, 0.028), (0.010, 0.026), (0.013, 0.020), (0.006, 0.010), (0.006, 0.0)], 14, lambda t, k, p: gold(p), (0, 0.050, D / 2 + 0.011), np.array([[1, 0, 0], [0, 0, 1], [0, 1, 0]], float), close=False)
    rnd = random.Random(4)
    for (x, col, r) in ((-0.090, S(0.86, 0.66, 0.24), 0.012), (0.0, S(0.80, 0.80, 0.78), 0.011), (0.090, S(0.74, 0.44, 0.24), 0.010)):
        f.mat("arany")
        for i in range(9):
            q = np.array([x + rnd.uniform(-0.028, 0.028), 0.026 + i * 0.0012, rnd.uniform(0.04, 0.125)])
            rod(f, q, q + rot((1, 0, 0), rnd.uniform(-0.2, 0.2)) @ np.array([0, 0.002, 0]), r, None, 10, col)
    f.mat("card")
    for x, col in ((-0.090, S(0.46, 0.55, 0.42)), (0.0, S(0.62, 0.42, 0.32)), (0.090, S(0.42, 0.46, 0.60))):
        for i in range(3):
            box(f, (x + rnd.uniform(-0.003, 0.003), 0.027 + i * 0.003, -0.06), (0.066, 0.0022, 0.120), 0.0005, rot((0, 1, 0), rnd.uniform(-0.05, 0.05)), mul(col, 1 - 0.06 * i))
    return [build("kassza", g, 42.0), build("kassza_fiok", f, 42.0)]


def gizi():
    """The jar on the counter where Gizi lives. The snail herself crawls in the game."""
    from felvasarlo import flat_sheet
    from plants import moss
    from rooms import leaf
    g, glass, kep = Geo(), Geo(), Geo()
    R, H = 0.105, 0.205
    lathe(glass.mat("jar"), [(0.0, 0.002), (R - 0.006, 0.0), (R, 0.006), (R, H * 0.84), (R * 0.93, H * 0.92), (R * 0.90, H * 0.95), (R * 0.90, H), (R * 0.93, H + 0.003), (R * 0.93, H + 0.010), (R * 0.88, H + 0.010)], 40, (0.80, 0.90, 0.86, 0.09), close=False)
    g.mat("fold")
    lathe(g, [(0.0, 0.004), (R - 0.006, 0.004), (R - 0.005, 0.034), (R * 0.6, 0.040), (0.0, 0.038)], 24, lambda t, k, p: mul(S(0.36, 0.27, 0.19), 0.85 + 0.4 * fbm(p, 50, 2)), close=False)
    moss(g, (-0.035, 0.036, 0.030), 0.050, 0.018, seed=3)
    moss(g, (0.048, 0.036, 0.040), 0.036, 0.013, seed=5)
    g.mat("wood")
    tube(g, spline([(-0.060, 0.036, 0.010), (-0.020, 0.085, 0.020), (0.030, 0.120, 0.012), (0.078, 0.158, -0.004)], 14), np.linspace(0.0065, 0.0040, 14), 8, lambda i, j, p: mul(S(0.34, 0.24, 0.15), 0.85 + 0.4 * fbm(p, 60, 2)))
    g.mat("level")
    leaf(g, (0.030, 0.038, -0.030), unit((0.75, 0.55, -0.15)), 0.090, 0.052, S(0.42, 0.60, 0.20), 0.5, 0.5, 6, 0.8, 0.10, 2)
    leaf(g, (0.000, 0.038, -0.040), unit((-0.60, 0.42, -0.25)), 0.075, 0.046, S(0.48, 0.64, 0.24), -0.4, 0.6, 6, 0.8, 0.12, 5)
    g.mat("vaszon")                          # a scrap of net over the mouth, a string round it
    lathe(g, [(R * 0.95, H + 0.013), (R * 1.00, H + 0.004), (R * 1.03, H - 0.016), (R * 1.20, H - 0.034)], 36, lambda t, k, p: mul((S(0.72, 0.16, 0.12), S(0.93, 0.88, 0.78))[int(t / TAU * 18) % 2], 1.0 if k < 3 else 0.9), rmod=lambda t, k: (0.005 * math.sin(t * 9) if k == 3 else 0.0), close=False)
    g.mat("canvas")
    tube(g, [(math.cos(t) * R * 1.035, H - 0.014, math.sin(t) * R * 1.035) for t in np.linspace(0, TAU, 26, endpoint=False)], 0.0028, 5, S(0.70, 0.56, 0.34), closed=True)
    flat = lambda u, v: -(R + 0.002) * (1 - math.cos((u - 0.5) * 1.30)) + (R + 0.0016) - 0.0
    u_w = 0.128
    flat_sheet(kep, "gizi", (0.0, 0.085, 0.0), (-1, 0, 0), (0, 1, 0), u_w, nu=8, bend=lambda u, v: math.sqrt(max((R + 0.0018) ** 2 - ((u - 0.5) * u_w) ** 2, 1e-6)))
    return [build("gizi", g, 50.0), build("gizi_uveg", glass, 60.0), build("gizi_kepek", kep, 60.0, weighted=False)]


def holmik():
    """The rest of the counter: his ledger and pencil, a mug, a brass bell, the wireless, wrapping paper."""
    from shed import radio
    from things import mug, notebook, pencil, placed
    g = Geo()
    notebook(g, (0.055, 0.0, 0.115), rot((0, 1, 0), 0.14))
    pencil(g, (0.125, 0.024, 0.02), (0.02, 0.026, 0.06))
    mug(g, (-0.215, 0.0, 0.14), 0.040, 0.086, S(0.18, 0.33, 0.40), S(0.90, 0.87, 0.78), 2.2)
    placed(g, radio, (-1.000, 0.0, 0.07), FACE_OUT @ rot((0, 1, 0), 0.24))
    # the bell
    at = np.array([-0.300, 0.0, -0.225])
    g.mat("wood")
    lathe(g, [(0.0, 0.0), (0.046, 0.0), (0.049, 0.004), (0.047, 0.010), (0.040, 0.013), (0.0, 0.013)], 26, S(0.26, 0.14, 0.08), at, close=False)
    g.mat("arany")
    lathe(g, [(0.043, 0.017), (0.044, 0.020), (0.039, 0.036), (0.024, 0.049), (0.006, 0.053), (0.0, 0.053)], 28, lambda t, k, p: mul(BRASS, 1.05), at, close=False)
    rod(g, at + (0, 0.050, 0), at + (0, 0.064, 0), 0.0055, None, 10, BRASS, 0.001)
    # a stack of paper bags with a snail stamped on them, weighed down with a shell
    g.mat("card")
    b = np.array([0.355, 0.0, -0.215])
    for i in range(7):
        box(g, b + (0.002 * math.sin(i * 3), 0.0022 + i * 0.0038, 0.002 * math.cos(i * 5)), (0.150, 0.0034, 0.190), 0.001, rot((0, 1, 0), 0.10 + 0.03 * math.sin(i * 2.3)), S(0.66, 0.50, 0.32))
    g.mat("glaze")
    nut(g, 0.044, b + (0.01, 0.052, 0.0), rot((0, 1, 0), 0.8) @ rot((1, 0, 0), 0.35), 2, 3.2, 14, 16)
    return [build("holmik", g, 45.0)]


# ------------------------------------------------------------------ what stands round the van

def kreta():
    """The chalkboard on its two legs; the writing is put on in the game. Origin on the ground, face -z."""
    g = Geo()
    frame = lambda q, x, p: mul(S(0.50, 0.33, 0.19), 0.85 + 0.25 * fbm(p, 6, 3))
    lean = 0.17
    W, H = 0.60, 0.98
    for sg, name in ((-1, "front"), (1, "back")):
        s0 = len(g.v)
        g.mat("wood")
        for sx in (-1, 1):
            board(g, (sx * (W / 2 - 0.022), 0, 0), (sx * (W / 2 - 0.022), H, 0), 0.044, 0.024, (1, 0, 0), frame, 0.004, 2, 0.001, sx + sg, wear=0.0)
        for y in ((0.155, H - 0.030) if sg < 0 else (0.20,)):
            board(g, (-W / 2 + 0.044, y, 0), (W / 2 - 0.044, y, 0), 0.046, 0.022, (0, 1, 0), frame, 0.004, 1, 0, y)
        if sg < 0:
            board(g, (-W / 2 + 0.03, 0.180, -0.026), (W / 2 - 0.03, 0.180, -0.026), 0.034, 0.010, (0, 0, 1), frame, 0.002)
            g.mat("card")
            s1 = len(g.f)
            m = mesh2d(rrect(0, 0.56, W - 0.085, 0.77, 0.004, 1), [], grid(np.arange(-0.24, 0.25, 0.06), np.arange(0.20, 0.95, 0.06)))
            lay(g, m, lambda x, y: (x, y, -0.004), lambda p, x, y: mix(S(0.055, 0.060, 0.058), S(0.30, 0.31, 0.30), 0.30 * smooth(-0.2, 0.6, fbm((x, y * 0.6, 0), 5, 4))))
            g.turn(s1, (0, 0, -1))
            s1 = len(g.f)
            lay(g, m, lambda x, y: (x, y, 0.004), lambda p, x, y: mul(S(0.52, 0.40, 0.27), 0.85 + 0.25 * fbm((x * 2, y * 9, 0), 3, 7)))
            g.turn(s1, (0, 0, 1))
            g.mat("plastic")
            for x, c in ((-0.12, S(0.93, 0.92, 0.88)), (-0.03, S(0.95, 0.80, 0.35)), (0.10, S(0.93, 0.92, 0.88))):
                rod(g, (x, 0.191, -0.030), (x + 0.050, 0.191, -0.026), 0.0052, None, 8, c, 0.001)
            # a snail sawn out of board sits on top
            g.mat("fal")
            s2 = len(g.v)
            shape = [(-0.115, 0.0), (0.105, 0.0), (0.118, 0.022), (0.112, 0.060), (0.120, 0.098), (0.108, 0.099), (0.098, 0.066), (0.090, 0.066), (0.086, 0.099), (0.074, 0.098), (0.074, 0.058), (0.060, 0.034), (0.048, 0.030)]
            shape += [(-0.012 + math.cos(a) * 0.062, 0.052 + math.sin(a) * 0.056) for a in np.linspace(-0.3, math.pi + 0.55, 16)] + [(-0.092, 0.016)]
            for z, flip in ((-0.010, False), (0.010, True)):
                s1 = len(g.f)
                lay(g, mesh2d(shape, []), lambda x, y, z=z: (x, y, z), lambda p, x, y: worn(S(0.82, 0.56, 0.22) if math.hypot(x + 0.012, y - 0.052) < 0.063 and y > 0.012 else S(0.86, 0.76, 0.54), 0.35))
                g.turn(s1, (0, 0, -1 if z < 0 else 1))
            s1 = len(g.f)
            loft(g, [[(x, y, -0.010) for x, y in shape], [(x, y, 0.010) for x, y in shape]], S(0.55, 0.42, 0.28))
            g.mat("glaze")
            sp = [(-0.012 + math.cos(t * TAU * 2.0) * 0.048 * (1 - 0.88 * t), 0.052 + math.sin(t * TAU * 2.0) * 0.044 * (1 - 0.88 * t), -0.0115) for t in np.linspace(0, 1, 32)]
            tube(g, sp, 0.0042, 5, S(0.30, 0.15, 0.08), ry=0.002, up=(0, 0, -1))
            g.move(rot((0, 0, 1), 0.0), (0, H - 0.008, 0), s2)
        # each leg leans away from the other
        g.move(rot((1, 0, 0), lean * (1 if sg < 0 else -1) * 1.0), (0, 0, sg * math.sin(lean) * H), s0)
    g.mat("wire")
    for sx in (-1, 1):
        tube(g, spline([(sx * (W / 2 - 0.02), 0.36, -0.105), (sx * (W / 2 - 0.02), 0.315, 0.0), (sx * (W / 2 - 0.02), 0.36, 0.105)], 12), 0.0028, 5, S(0.45, 0.44, 0.40))
    return [build("kreta", g, 42.0)]


def ladak():
    """Empty crates waiting for the night's snails, one of them full, a storm lantern's place on top."""
    g = Geo()
    crate_of(g, (0.0, 0.0, 0.0), (0.56, 0.26, 0.42), 41, 0.03, 0, False)
    crate_of(g, (0.02, 0.275, 0.01), (0.56, 0.26, 0.42), 43, -0.06, 0, False)
    crate_of(g, (-0.01, 0.55, 0.0), (0.54, 0.20, 0.40), 45, 0.05, 17)
    crate_of(g, (-0.64, 0.0, 0.03), (0.54, 0.24, 0.42), 47, 0.12, 17)
    return [build("ladak_felv", g, 42.0)]


def allvany():
    """A work light on three legs, for where the van can't go. Its head looks towards -z."""
    g, b = Geo().mat("black"), Geo()
    dk = lambda i, j, p: rusty(p, S(0.16, 0.155, 0.15), 0.35, 3)
    for k in range(3):
        a = TAU * k / 3 + 0.5
        f = np.array([math.cos(a) * 0.34, 0.012, math.sin(a) * 0.34])
        tube(g, [(math.cos(a) * 0.03, 0.72, math.sin(a) * 0.03), f], [0.012, 0.010], 7, dk)
        g.mat("rubber")
        rod(g, f, f + (0, 0.03, 0), 0.016, 0.012, 10, S(0.08, 0.08, 0.08), 0.003)
        g.mat("black")
        tube(g, [(math.cos(a) * 0.02, 0.36, math.sin(a) * 0.02), f * 0.52 + np.array([0, 0.34, 0])], 0.006, 6, dk)
    tube(g, [(0, 0.30, 0), (0, 1.72, 0)], 0.013, 9, dk)
    rod(g, (0, 0.70, 0), (0, 0.76, 0), 0.030, None, 12, S(0.60, 0.16, 0.08), 0.004)
    M = rot((1, 0, 0), -0.42) @ np.array([[1, 0, 0], [0, 0, 1], [0, -1, 0]], float)
    at = np.array([0, 1.76, 0])
    g.mat("glaze")
    lathe(g, [(0.0, -0.060), (0.040, -0.058), (0.058, -0.035), (0.105, 0.030), (0.112, 0.036), (0.106, 0.036), (0.054, -0.024), (0.0, -0.036)], 32, lambda t, k, p: worn(S(0.72, 0.42, 0.07), 0.3) if k < 5 else S(0.92, 0.90, 0.82), at, M, close=False)
    lathe(b.mat("izzosor"), [(0.018, -0.030), (0.034, -0.012), (0.036, 0.008), (0.022, 0.026), (0.0, 0.030)], 16, (1.0, 0.86, 0.62, 1.0), at, M, close=False)
    g.mat("wire")
    for k in range(6):
        a = math.pi * k / 6
        tube(g, [at + M @ np.array([math.cos(a) * q, 0.040 + 0.012 * (1 - (q / 0.108) ** 2), math.sin(a) * q]) for q in np.linspace(-0.108, 0.108, 7)], 0.0018, 5, S(0.55, 0.54, 0.50))
    return [build("allvany", g, 42.0), build("allvany_izzo", b, 60.0)]


def asztal():
    """Three boards on two trestles, for the cellar: its top 0.86 high, 1.70 by 0.62."""
    g = Geo().mat("wood")
    H, L, D = 0.86, 1.76, 0.62
    oak = S(0.52, 0.37, 0.22)
    for i in range(3):
        z = -D / 2 + D * (i + 0.5) / 3
        board(g, (-L / 2, H - 0.016, z), (L / 2, H - 0.016, z), D / 3 - 0.004, 0.032, (0, 0, 1), lambda q, x, p, i=i: mix(mul(oak, 0.92 + 0.10 * math.sin(i * 4) + 0.16 * fbm(p, 6, i)), S(0.18, 0.12, 0.08), 0.5 * smooth(0.2, 0.6, fbm((p[0], 0, p[2]), 4, 4))), 0.005, 8, 0.001, i)
    leg = lambda q, x, p: mul(S(0.46, 0.33, 0.20), 0.85 + 0.25 * fbm(p, 6, 3))
    for x in (-0.62, 0.62):
        board(g, (x, H - 0.062, -0.29), (x, H - 0.062, 0.29), 0.060, 0.060, (1, 0, 0), leg, 0.005)
        for sz in (-1, 1):
            for sx in (-1, 1):
                board(g, (x + sx * 0.030, H - 0.05, sz * 0.24), (x + sx * 0.150, 0.0, sz * 0.27), 0.050, 0.026, (0, 0, 1), leg, 0.004, 1, 0, sx + sz)
            board(g, (x - 0.12, 0.26, sz * 0.262), (x + 0.12, 0.26, sz * 0.262), 0.045, 0.020, (0, 1, 0), leg, 0.003)
    return [build("asztal_felv", g, 42.0)]


def nyitva():
    """The OPEN card on its string, the hook at the origin, facing -z."""
    from felvasarlo import flat_sheet
    g, kep = Geo(), Geo()
    h = 0.17 * 116 / 280
    y = -0.085 - h / 2
    g.mat("painted")
    box(g, (0, y, 0.0045), (0.176, h + 0.006, 0.007), 0.002, None, S(0.80, 0.74, 0.58))
    flat_sheet(kep, "nyitva", (0, y, -0.0004), (-1, 0, 0), (0, 1, 0), 0.17)
    g.mat("canvas")
    tube(g, [(-0.070, y + h / 2, 0.002), (0, 0.002, 0.0), (0.070, y + h / 2, 0.002)], 0.0020, 5, S(0.62, 0.50, 0.32))
    g.mat("arany")
    tube(g, spline([(0, 0.0, 0.028), (0, 0.004, 0.006), (0, -0.004, -0.004), (0, 0.006, -0.010)], 10), 0.0030, 6, BRASS)
    return [build("nyitva", g, 42.0), build("nyitva_kepek", kep, 60.0, weighted=False)]


ALL = [room, pult, merleg, kassza, gizi, holmik, zsak, kreta, ladak, allvany, asztal, nyitva]
