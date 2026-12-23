"""What grows in the garden, the greenhouse and the snails' tanks: lettuce, tomatoes, seedlings, ferns,
ivy, moss, water plants, and what lies about among them (pebbles, bark, twigs). Leaves have the material
"level" (shaders/level.gdshader): u along the leaf plus four for every leaf before it, v across it from
-1 to 1; stalks have v = -2. A leaf's fourth colour, 1 - how much the wind moves it."""
import math
import random

import numpy as np

from shapes import S, TAU, box, fbm, lathe, loft, mix, mul, rod, rot, smooth, spline, tube, turned, unit

GREEN = S(0.30, 0.50, 0.16)
STALK = S(0.44, 0.55, 0.24)


def stem(g, pts, r, col=STALK, seg=5, n=None):
    """A stalk of leaf stuff along pts."""
    f0 = len(g.f)
    g.mat("level")
    P = spline(pts, n or max(4, len(pts) * 3))
    if not np.isscalar(r):
        r = np.interp(np.linspace(0, 1, len(P)), np.linspace(0, 1, len(r)), r)
    tube(g, P, r, seg, col, caps="flat")
    for i in range(f0, len(g.f)):
        g.uv[i] = [(0.0, -2.0)] * len(g.f[i])
    return P


def number(g):
    g.leaves = getattr(g, "leaves", 0) + 1
    return g.leaves


def blade(g, at, d, L, W, col, up=(0, 1, 0), n=6, m=4, curl=0.4, cup=0.3, ruff=0.0, waves=5.0, shape=None, tip=None, foot=None, seed=0.0, roll=0.0, sway=0.0, teeth=0.0, teeth_n=6, flop=0.0):
    """One leaf from its foot `at` growing towards d. curl: how far it bends down (up if negative) along
    its length, cup: how its sides rise, ruff: how the edge is frilled, shape(t): how wide it is at t,
    tip and foot: colours there."""
    at, d = np.asarray(at, float), unit(d)
    s = np.cross(d, up)
    s = unit(s) if np.linalg.norm(s) > 1e-3 else np.array([1.0, 0.0, 0.0])
    u = np.cross(s, d)
    s, u = s * math.cos(roll) + u * math.sin(roll), u * math.cos(roll) - s * math.sin(roll)
    g.mat("level")
    k = number(g) * 4
    shape = shape or (lambda t: math.sin(math.pi * min(1.0, t * 0.90 + 0.07)) ** 0.75)
    rows = []
    c, dd = at.copy(), d.copy()
    for i in range(n + 1):
        t = i / n
        a = curl * t
        q = d * math.cos(a) - u * math.sin(a)                                     # the way it grows here
        o = u * math.cos(a) + d * math.sin(a)
        if i:
            c = c + q * (L / n)
        w = W * 0.5 * shape(t)
        row = []
        for j in range(m + 1):
            x = -1 + 2 * j / m
            e = abs(x)
            wv = ruff * L * smooth(0.35, 1.0, e) * math.sin(t * waves * TAU + (1.3 if x > 0 else 0.0) + seed * 5) * smooth(0.02, 0.25, t)
            k2 = 1.0 - (teeth * (0.5 + 0.5 * math.cos(t * teeth_n * TAU)) if e > 0.9 else 0.0)
            p = c + s * w * x * k2 + o * (cup * w * e ** 1.6 + wv - flop * w * e * e) + q * (0.10 * L * math.sin(t * waves * TAU * 0.5 + seed) * ruff * e)
            cc = col
            if foot is not None:
                cc = mix(foot, cc, smooth(0.0, 0.45, t) * smooth(-0.1, 0.75, e + t * 0.5))
            if tip is not None:
                cc = mix(cc, tip, smooth(0.45, 1.0, max(t, e * 0.9)))
            row.append(g.vert(p, tuple(cc[:3]) + (1.0 - sway * t,)))
        rows.append(row)
    for i in range(n):
        for j in range(m):
            q = (rows[i][j], rows[i][j + 1], rows[i + 1][j + 1], rows[i + 1][j])
            g.face(q, [(k + a / n, -1 + 2 * b / m) for a, b in ((i, j), (i, j + 1), (i + 1, j + 1), (i + 1, j))])
            g.set[len(g.f) - 1] = True


# ------------------------------------------------------------------ the kitchen garden

def lettuce(g, R=0.17, seed=1, at=(0, 0, 0), kind=0, sway=0.0):
    """A head of loose-leaf lettuce R in radius. kind 1 is the red one."""
    rnd = random.Random(seed)
    at = np.asarray(at, float)
    whorls = ((7, 0.27, 1.00, 0.64, 0.42, 12), (6, 0.56, 0.92, 0.60, 0.35, 12), (5, 0.88, 0.76, 0.54, 0.05, 10), (4, 1.16, 0.58, 0.44, -0.35, 8), (3, 1.36, 0.42, 0.32, -0.75, 6))
    dark = (S(0.27, 0.50, 0.11), S(0.36, 0.60, 0.16), S(0.50, 0.71, 0.24), S(0.66, 0.80, 0.36), S(0.80, 0.87, 0.52))
    red = (S(0.42, 0.13, 0.13), S(0.47, 0.17, 0.14), S(0.48, 0.30, 0.17), S(0.55, 0.52, 0.24), S(0.70, 0.74, 0.40))
    pale = S(0.84, 0.90, 0.70)
    for w, (n, el, L, W, curl, seg) in enumerate(whorls):
        for i in range(n):
            a = TAU * (i + 0.37 * w) / n + rnd.uniform(-0.22, 0.22)
            e = el + rnd.uniform(-0.09, 0.09)
            d = (math.cos(a) * math.cos(e), math.sin(e), math.sin(a) * math.cos(e))
            l = R * L * rnd.uniform(0.90, 1.08)
            c = mul(dark[w], rnd.uniform(0.85, 1.12))
            blade(g, at + np.array([math.cos(a), 0, math.sin(a)]) * R * (0.10 - 0.017 * w) + (0, R * (0.03 + 0.05 * w), 0), d, l, R * W * 1.45, c, n=seg, m=6, curl=curl + rnd.uniform(-0.1, 0.1),
                  cup=0.42 + 0.10 * w, ruff=0.080 - 0.008 * w, waves=rnd.uniform(2.3, 3.1) * seg / 12, shape=lambda t: (0.26 + 0.74 * smooth(0.0, 0.62, t)) * math.sqrt(max(0.0, 1.0 - 0.94 * smooth(0.68, 1.03, t))),
                  foot=pale, tip=(mul(red[w], rnd.uniform(0.85, 1.15)) if kind else mul(c, 0.86)), seed=rnd.uniform(0, 9), roll=rnd.uniform(-0.25, 0.25), sway=sway)


def tomato_leaf(g, at, d, L, rnd, sway=0.0):
    """A leaf of a tomato plant: leaflets in pairs along a drooping rib."""
    at, d = np.asarray(at, float), unit(d)
    side = unit(np.cross(d, (0, 1, 0)))
    P = stem(g, [at, at + d * L * 0.45 + (0, L * 0.06, 0), at + d * L * 0.95 - (0, L * 0.18, 0)], [0.0028, 0.0022, 0.0012], STALK, 5, 7)
    col = mul(S(0.23, 0.40, 0.13), rnd.uniform(0.85, 1.2))
    for i, k in ((2, 0.30), (3, 0.42), (4, 0.42), (5, 0.36)):
        for sx in (-1, 1):
            dd = unit(d * 0.55 + side * sx + np.array([0, rnd.uniform(-0.45, 0.05), 0]))
            blade(g, P[i], dd, L * k * rnd.uniform(0.85, 1.1), L * k * 0.52, mul(col, rnd.uniform(0.9, 1.12)), n=5, m=2, curl=0.7, cup=0.35, teeth=0.34, teeth_n=2.5, ruff=0.03, seed=rnd.uniform(0, 9), sway=sway)
    blade(g, P[-1], unit(P[-1] - P[-2]), L * 0.46, L * 0.30, col, n=5, m=2, curl=0.5, cup=0.3, teeth=0.32, teeth_n=2.5, seed=rnd.uniform(0, 9), sway=sway)


def tomatoes(g, at, d, n, rnd, r=0.028):
    """A truss of fruit, ripest nearest the stem."""
    at, d = np.asarray(at, float), unit(d)
    P = stem(g, [at, at + d * 0.05 + (0, 0.005, 0), at + d * 0.09 - (0, 0.05, 0), at + d * 0.10 - (0, 0.05 + 0.030 * n, 0)], [0.0028, 0.0022, 0.0014], STALK, 5, 3 + n * 2)
    side = unit(np.cross(d, (0, 1, 0)))
    for i in range(n):
        p = P[min(len(P) - 1, 4 + 2 * i)]
        ripe = 1.0 - i / max(1, n - 1) * rnd.uniform(0.5, 1.25)
        col = mix(S(0.42, 0.58, 0.20), mix(S(0.92, 0.46, 0.10), S(0.80, 0.085, 0.045), smooth(0.35, 0.8, ripe)), smooth(0.0, 0.4, ripe))
        q = r * (0.72 + 0.28 * max(0.0, ripe) + rnd.uniform(-0.05, 0.05))
        c = p + side * (1 if i % 2 else -1) * q * 0.95 + d * rnd.uniform(-0.006, 0.010) - (0, q * 0.7, 0)
        g.mat("level")
        stem(g, [p, (p + c) / 2 + (0, 0.008, 0), c + (0, q * 0.86, 0)], 0.0016, STALK, 4, 4)
        g.mat("glaze")
        M = rot((1, 0, 0), rnd.uniform(-0.3, 0.3)) @ rot((0, 0, 1), rnd.uniform(-0.3, 0.3))
        lathe(g, [(0.0, -0.80 * q), (0.42 * q, -0.76 * q), (0.80 * q, -0.48 * q), (1.0 * q, 0.02 * q), (0.86 * q, 0.52 * q), (0.50 * q, 0.80 * q), (0.20 * q, 0.80 * q), (0.0, 0.74 * q)], 15,
              lambda t, k, l: mix(col, S(0.50, 0.56, 0.18), 0.35 * smooth(0.45, 0.85, l[1] / q) * (1.0 - 0.6 * max(0.0, ripe))), c, M, rmod=lambda t, k: -0.035 * q * abs(math.sin(t * 2.5)) * smooth(2, 6, k), close=False)
        for j in range(5):
            a = TAU * j / 5 + i
            blade(g, c + M @ np.array([0, q * 0.76, 0]), (math.cos(a), 0.30, math.sin(a)), q * 0.80, q * 0.26, S(0.28, 0.44, 0.16), n=3, m=2, curl=0.7, cup=0.2)


def tomato_plant(g, h=1.45, seed=1, at=(0, 0, 0), sway=0.15, fruit=4):
    """Tied up a hazel stick."""
    rnd = random.Random(seed)
    at = np.asarray(at, float)
    g.mat("wood")
    turned(g, at + (0.012, -0.05, 0), at + (0.012 + rnd.uniform(-0.03, 0.03), h + 0.10, rnd.uniform(-0.02, 0.02)), [(0, 0.011), (0.2, 0.0105), (0.21, 0.0120), (0.23, 0.0105), (0.55, 0.0095), (0.56, 0.0112), (0.58, 0.0093), (1, 0.0075)], 9, lambda t, k, p: mul(S(0.50, 0.38, 0.24), 0.9 + 0.2 * rnd.random()))
    pts = [at + (0.0, 0, 0.012)]
    n = 8
    for i in range(1, n + 1):
        y = h * i / n
        pts.append(at + np.array([0.012 + 0.020 * math.cos(i * 1.9 + seed), y, 0.020 * math.sin(i * 1.9 + seed) + 0.006]))
    P = stem(g, pts, np.linspace(0.0085, 0.0030, 5), S(0.42, 0.50, 0.24), 7, 40)
    for i in range(2, n, 2):                                             # tied with string
        g.mat("canvas")
        c = P[int(len(P) * (i + 0.3) / (n + 0.3)) - 1]
        q = np.array([at[0] + 0.012, c[1], at[2]])
        m = (c + q) / 2
        tube(g, [m + (0.022 * math.cos(t), 0.003 * math.sin(3 * t), 0.022 * math.sin(t)) for t in np.linspace(0, TAU, 14, endpoint=False)], 0.0016, 4, S(0.72, 0.60, 0.38), closed=True)
    a = seed * 1.3
    for i in range(11):
        t = 0.10 + 0.86 * i / 10
        c = P[int(t * (len(P) - 1))]
        a += 2.4
        el = 0.30 + 0.45 * t
        L = (0.20 + 0.10 * math.sin(math.pi * min(1, t * 1.1))) * rnd.uniform(0.9, 1.1) * (1.0 if t < 0.8 else 0.65)
        tomato_leaf(g, c, (math.cos(a) * math.cos(el), math.sin(el), math.sin(a) * math.cos(el)), L, rnd, sway)
    for i in range(fruit):
        t = 0.24 + 0.17 * i
        c = P[int(t * (len(P) - 1))]
        a = seed + i * 2.2 + 0.7
        tomatoes(g, c, (math.cos(a), 0.15, math.sin(a)), 5 - i % 3, rnd, 0.030 if i < 2 else 0.024)
    c = P[-1]
    for i in range(4):                                                   # flowers at the top
        a = TAU * i / 4 + 0.5
        q = c + (math.cos(a) * 0.035, 0.010 + 0.012 * (i % 2), math.sin(a) * 0.035)
        stem(g, [c - (0, 0.02, 0), (c + q) / 2 + (0, 0.012, 0), q], 0.0014, STALK, 4, 4)
        for j in range(5):
            b = TAU * j / 5
            blade(g, q, (math.cos(b), -0.15, math.sin(b)), 0.013, 0.007, S(0.94, 0.78, 0.12), n=2, m=2, curl=0.3)


def seedling(g, at, kind=0, k=1.0, seed=1, sway=0.0):
    """0 a lettuce, 1 a tomato, 2 a courgette, 3 a sunflower."""
    rnd = random.Random(seed * 7 + kind)
    at = np.asarray(at, float)
    if kind == 0:
        for i in range(6):
            a = TAU * i / 6 * 1.62 + seed
            blade(g, at + (0, 0.004, 0), (math.cos(a), 0.55 + 0.16 * i, math.sin(a)), 0.050 * k * rnd.uniform(0.8, 1.1), 0.036 * k, mul(S(0.42, 0.62, 0.20), rnd.uniform(0.9, 1.15)), n=5, m=4, curl=0.35, cup=0.4, ruff=0.06, waves=3, foot=S(0.80, 0.88, 0.62), seed=i + seed, sway=sway)
        return
    h = (0.075, 0.075, 0.060, 0.150)[kind] * k * rnd.uniform(0.9, 1.1)
    lean = np.array([rnd.uniform(-0.12, 0.12) * h, 0, rnd.uniform(-0.12, 0.12) * h])
    P = stem(g, [at, at + lean * 0.4 + (0, h * 0.5, 0), at + lean + (0, h, 0)], [0.0024 * k, 0.0018 * k], S(0.46, 0.56, 0.28), 5, 6)
    top = P[-1]
    a0 = seed * 1.1
    pairs = ((0.45, 0.030, 0.012, 0.15), (1.0, 0.045, 0.030, 0.55)) if kind == 1 else ((0.62, 0.036, 0.022, 0.2), (1.0, 0.060, 0.050, 0.5)) if kind == 2 else ((0.35, 0.040, 0.020, 0.2), (0.70, 0.070, 0.045, 0.35), (1.0, 0.055, 0.032, 0.7))
    for i, (t, L, W, el) in enumerate(pairs):
        c = P[int(t * (len(P) - 1))]
        for s in (0, 1):
            a = a0 + i * math.pi / 2 + s * math.pi
            blade(g, c, (math.cos(a), el, math.sin(a)), L * k, W * k, mul(S(0.33, 0.54, 0.17), rnd.uniform(0.9, 1.15)), n=5, m=4, curl=0.7, cup=0.25, teeth=0.0 if i == 0 else 0.18, teeth_n=4, seed=seed + i, sway=sway)


# ------------------------------------------------------------------ woodland

def geranium(g, at, R=0.15, H=0.19, n=34, heads=6, seed=1, red=S(0.78, 0.06, 0.05), sway=0.2, sx=1.0, up=0.09):
    """A geranium in flower: round scalloped leaves with their dark ring, each on its own stalk, heads of
    five-petalled flowers above them, some still in bud. R how far it spreads (sx times that along x), H how high
    the leaves stand, up how far the flowers stand over them."""
    rnd = random.Random(seed)
    at = np.asarray(at, float)

    def moves(c, y):
        return (*c[:3], 1.0 - sway * min(1.0, max(0.0, y / H)) ** 1.5)
    woody, green = S(0.40, 0.33, 0.20), S(0.36, 0.47, 0.20)
    tips = []
    for i in range(5):
        a = TAU * i / 5 + rnd.uniform(-0.4, 0.4)
        q = at + (math.cos(a) * R * 0.34 * sx, H * rnd.uniform(0.42, 0.62), math.sin(a) * R * 0.34)
        b = at + (math.cos(a) * R * 0.12 * sx, -0.01, math.sin(a) * R * 0.12)
        stem(g, [b, (b + q) / 2 + (0, H * 0.07, 0), q], [0.0050, 0.0036], lambda k, j, p: moves(mix(woody, green, smooth(0.0, H * 0.5, p[1] - at[1])), p[1] - at[1]), 6, 6)
        tips.append(q)
    for i in range(n):
        # from the middle of the plant outwards: on top they lie nearly flat, the lowest hang over the rim of the pot
        k = (i + 0.5) / n
        a = i * 2.39996 + rnd.uniform(-0.3, 0.3)
        r = R * math.sqrt(k) * rnd.uniform(0.86, 1.06)
        c = at + (math.cos(a) * r * sx, H * (1.0 - 0.86 * k ** 1.7) * rnd.uniform(0.86, 1.08), math.sin(a) * r)
        out = np.array([math.cos(a), 0.0, math.sin(a)])
        nrm = unit(out * (0.12 + 0.85 * k) + (rnd.uniform(-0.22, 0.22), 1.0 - 0.35 * k, rnd.uniform(-0.22, 0.22)))
        s = rnd.uniform(0.026, 0.039) * (1.0 if k > 0.12 else 0.72)
        root = min(tips, key=lambda t: np.linalg.norm(t - c))
        u = unit(out - nrm * (out @ nrm))                  # points away from the stalk
        v = np.cross(nrm, u)
        stem(g, [root, (root + c) / 2 + (0, 0.012, 0), c - nrm * 0.002], 0.0015, moves(green, c[1] - at[1]), 4, 5)
        col = mix(S(0.20, 0.37, 0.10), S(0.38, 0.52, 0.17), rnd.random() ** 1.4)
        if k > 0.8 and rnd.random() < 0.16:
            col = mix(col, S(0.66, 0.54, 0.16), 0.75)      # an old one going yellow
        dark = mix(mul(col, 0.50), S(0.20, 0.15, 0.08), 0.30)
        g.mat("level")
        number(g)
        m, lobes, ph = 16, 8, rnd.uniform(0, 6)
        mid = g.vert(c - nrm * s * 0.10, moves(mul(col, 1.18), c[1] - at[1]))
        rows = []
        for q, h, cc in ((0.40, -0.03, mul(col, 1.06)), (0.60, 0.01, dark), (0.76, 0.05, mul(col, 0.94)), (1.0, 0.07, mul(col, 1.10))):
            row = []
            for j in range(m):
                t = TAU * j / m
                f = q * (1.0 - 0.62 * math.exp(-((t - math.pi) / 0.30) ** 2)) * (1.0 + (0.065 * q * q) * math.cos(t * lobes))
                w = h + 0.10 * q * q * math.sin(2 * t + ph) + 0.035 * q * math.cos(t * lobes)
                row.append(g.vert(c + (u * math.cos(t) + v * math.sin(t)) * s * f + nrm * s * w, moves(cc, c[1] - at[1])))
            rows.append(row)
        f0 = len(g.f)
        plain = [(0.0, -2.0)] * 4
        for j in range(m):
            j2 = (j + 1) % m
            g.face((mid, rows[0][j], rows[0][j2]), plain[:3])
            for a_, b_ in zip(rows, rows[1:]):
                g.face((a_[j], b_[j], b_[j2], a_[j2]), plain)
        g.turn(f0, nrm)
    for i in range(heads):
        a = TAU * i / heads * 1.0 + rnd.uniform(-0.5, 0.5)
        r = R * (0.25 + 0.5 * rnd.random())
        top = at + (math.cos(a) * r * sx, H + up * rnd.uniform(0.55, 1.25), math.sin(a) * r)
        root = min(tips, key=lambda t: np.linalg.norm((t - top) * (1, 0, 1)))
        hh = top[1] - at[1]
        stem(g, [root, (root + top) / 2 + (0, 0.02, 0), top], [0.0024, 0.0018], moves(green, hh), 5, 7)
        young = i % 4 == 3
        blob(g.mat("level"), top + (0, 0.004, 0), 0.0075, moves(green, hh), None, 6, 4, 0.0)
        for i2 in range(len(g.f) - 24, len(g.f)):
            g.uv[i2] = [(0.0, -2.0)] * len(g.f[i2])
        for j in range(5 if young else 15):
            y = 1.0 - (j + 0.5) / 15 * 1.25
            t = j * 2.39996 + i
            d = unit(np.array([math.cos(t) * math.sqrt(max(0.0, 1 - y * y)), y, math.sin(t) * math.sqrt(max(0.0, 1 - y * y))]))
            c = top + d * (0.021 if not young else 0.014) + (0, 0.003, 0)
            e1 = unit(np.cross(d, (0.31, 0.2, 0.93)))
            e2 = np.cross(d, e1)
            shade = mul(mix(red, S(0.98, 0.92, 0.90), 0.10 * rnd.random()), rnd.uniform(0.82, 1.12))
            eye = mix(shade, S(0.99, 0.95, 0.90), 0.55)
            f0 = len(g.f)
            for p in range(5):
                t2 = TAU * p / 5 + j
                w = e1 * math.cos(t2) + e2 * math.sin(t2)
                x = np.cross(d, w)
                L = rnd.uniform(0.0098, 0.0118)
                pts = [(c, eye), (c + w * L * 0.62 - x * L * 0.36 + d * L * 0.14, shade), (c + w * L + d * L * 0.05, mul(shade, 1.08)), (c + w * L * 0.62 + x * L * 0.36 + d * L * 0.14, shade)]
                g.mat("level").face([g.vert(q, moves(cc, hh)) for q, cc in pts], [(0.0, -2.0)] * 4)
            g.turn(f0, d)
        for j in range(4 if young else 2):                 # buds, hanging till their turn comes
            t = j * 2.1 + i * 1.3
            q = top + (math.cos(t) * 0.014, -0.012 - 0.003 * j, math.sin(t) * 0.014)
            stem(g, [top, (top + q) / 2 + (0, 0.006, 0), q], 0.0008, moves(green, hh), 3, 3)
            f1 = len(g.f)
            blob(g.mat("level"), q - (0, 0.004, 0), (0.0030, 0.0062, 0.0030), lambda p, q=q: moves(mix(green, red, smooth(q[1] - 0.003, q[1] - 0.008, p[1])), hh), None, 5, 4, 0.0)
            for i2 in range(f1, len(g.f)):
                g.uv[i2] = [(0.0, -2.0)] * len(g.f[i2])


def fern(g, at, R=0.20, seed=1, n=9, col=S(0.26, 0.46, 0.13), rise=0.9, arc=TAU, a0=0.0, sway=0.0):
    rnd = random.Random(seed)
    at = np.asarray(at, float)
    for i in range(n):
        a = a0 + arc * i / n + rnd.uniform(-0.2, 0.2)
        L = R * rnd.uniform(0.78, 1.12)
        o = np.array([math.cos(a), 0, math.sin(a)])
        e = rise * rnd.uniform(0.85, 1.15)
        P = stem(g, [at + o * 0.006, at + o * L * 0.30 + (0, L * 0.50 * e, 0), at + o * L * 0.70 + (0, L * 0.66 * e, 0), at + o * L + (0, L * 0.48 * e, 0)], [0.0022, 0.0016, 0.0006], S(0.34, 0.40, 0.16), 4, 18)
        c = mul(col, rnd.uniform(0.82, 1.2))
        for j in range(3, 18):
            t = j / 17
            w = L * 0.34 * math.sin(math.pi * min(1.0, 0.16 + 0.86 * t)) ** 1.0 * (1.0 - 0.35 * t)
            d = unit(P[min(j + 1, 17)] - P[j - 1])
            side = unit(np.cross(d, (0, 1, 0)))
            for s in (-1, 1):
                blade(g, P[j], unit(side * s + d * 0.45), w, w * 0.30, mul(c, 0.92 + 0.25 * t), up=unit(np.cross(side, d)), n=4, m=2, curl=0.45, cup=0.15, teeth=0.42, teeth_n=3.5, sway=sway)


def ivy(g, pts, n=14, size=0.028, seed=1, col=S(0.15, 0.31, 0.11), out=(0, 1, 0)):
    """A runner with its lobed leaves."""
    rnd = random.Random(seed)
    P = stem(g, pts, [0.0022, 0.0012], S(0.33, 0.28, 0.16), 5, max(12, n * 2))
    lobes = lambda t: (0.35 + 0.65 * smooth(0, 0.22, t)) * (1.0 if t < 0.34 else 0.62 + 0.38 * smooth(0.52, 0.40, t)) * (1.0 - smooth(0.62, 1.0, t))
    for i in range(n):
        p = P[min(len(P) - 1, int((i + 0.6) / n * len(P)))]
        a = rnd.uniform(0, TAU)
        d = unit(np.array([math.cos(a), rnd.uniform(-0.5, 0.3), math.sin(a)]) + np.asarray(out, float) * 0.6)
        q = p + d * 0.014
        stem(g, [p, q], 0.0010, S(0.40, 0.36, 0.18), 3, 3)
        L = size * rnd.uniform(0.7, 1.2)
        blade(g, q, unit(d + (0, -0.35, 0)), L, L * 1.05, mul(col, rnd.uniform(0.8, 1.35)), n=6, m=4, curl=0.4, cup=0.10, shape=lobes, foot=S(0.36, 0.46, 0.22), seed=i)


def blob(g, c, r, col, M=None, seg=12, rings=7, rough=0.10, freq=1.4, seed=0.0, flat=None):
    """A pebble or a lump: a ball r = (rx, ry, rz) pushed about by noise; flat: nothing below this height."""
    c = np.asarray(c, float)
    r = np.asarray((r, r, r) if np.isscalar(r) else r, float)
    M = np.eye(3) if M is None else M
    u0, v0 = fbm(c, 31, 2) % 1.0, fbm(c, 37, 5) % 1.0
    rows, uvs = [], []
    k = float(r.mean())
    for i in range(rings + 1):
        ph = math.pi * i / rings
        row, uv = [], []
        for j in range(1 if i in (0, rings) else seg):
            th = TAU * j / seg
            d = np.array([math.sin(ph) * math.cos(th), math.cos(ph), math.sin(ph) * math.sin(th)])
            p = d * r * (1 + rough * fbm(d * freq, 1.0, seed) + rough * 0.4 * fbm(d * freq * 3, 1.0, seed + 3))
            p = M @ p + c
            if flat is not None and p[1] < flat:
                p[1] = flat
            row.append(g.vert(p, col(p, d) if callable(col) else col))
            uv.append((u0 + th * k, v0 + ph * k))
        rows.append(row)
        uvs.append(uv)
    for i in range(rings):
        a, b, ua, ub = rows[i], rows[i + 1], uvs[i], uvs[i + 1]
        for j in range(seg):
            e = (j + 1) % seg
            if len(a) == 1:
                g.face((a[0], b[e], b[j]), [ua[0], (ub[j][0] + TAU / seg * k, ub[e][1]), ub[j]])
            elif len(b) == 1:
                g.face((a[j], a[e], b[0]), [ua[j], (ua[j][0] + TAU / seg * k, ua[e][1]), ub[0]])
            else:
                g.face((a[j], a[e], b[e], b[j]), [ua[j], (ua[j][0] + TAU / seg * k, ua[e][1]), (ub[j][0] + TAU / seg * k, ub[e][1]), ub[j]])


def moss(g, c, R, H=None, col=S(0.275, 0.325, 0.125), seed=1, stalks=0, seg=26, rings=6, sx=1.0, sz=1.0):
    """A cushion of moss R wide and H high on flat ground at c, with its spore stalks."""
    c = np.asarray(c, float)
    H = R * 0.45 if H is None else H
    rnd = random.Random(seed)
    g.mat("parna")
    rows, flat = [], {}                                   # the picture is wrapped over it, not dropped on it from above
    for i in range(rings + 1):
        q = i / rings
        row = []
        for j in range(1 if i == 0 else seg):
            t = TAU * j / seg
            w = R * q * (1 + 0.24 * fbm((math.cos(t) * 1.3, seed, math.sin(t) * 1.3), 1.0, seed))
            x, z = math.cos(t) * w * sx, math.sin(t) * w * sz
            h = H * (1 - q ** 2.6) ** 0.62 * (1 + 0.26 * fbm((x / R * 2.2, seed * 2.0, z / R * 2.2), 1.0, seed)) + 0.05 * H * fbm((x / R * 9, 0, z / R * 9), 1.0, seed) * (1 - q)
            k = 0.78 + 0.30 * (1 - q) + 0.18 * fbm((x, 0, z), 30, seed)
            v = g.vert(c + (x, max(h, 0.0) - (0.004 if i == rings else 0.0), z), mul(col, k))
            row.append(v)
            if i == 0:
                flat[v] = (c[0], c[2], 0.0)
            else:
                o = rows[-1][j % len(rows[-1])]
                far = flat[o][2] + float(np.linalg.norm(np.subtract(g.v[v], g.v[o])))
                flat[v] = (c[0] + math.cos(t) * far, c[2] + math.sin(t) * far, far)
        rows.append(row)
    f0 = len(g.f)
    uv = lambda i: flat[i][:2]
    for i in range(rings):
        a, b = rows[i], rows[i + 1]
        for j in range(seg):
            e = (j + 1) % seg
            f = (a[0], b[e], b[j]) if i == 0 else (a[j], a[e], b[e], b[j])
            g.face(f, [uv(k) for k in f])
    g.turn(f0, lambda m: (m[0] - c[0], 0.5 * R, m[2] - c[2]))
    for i in range(stalks):
        a, q = rnd.uniform(0, TAU), rnd.uniform(0, 0.75)
        p = c + (math.cos(a) * R * q * sx, H * (1 - q ** 2.6) ** 0.62 * 0.9, math.sin(a) * R * q * sz)
        h = rnd.uniform(0.014, 0.026)
        o = np.array([rnd.uniform(-1, 1), 0, rnd.uniform(-1, 1)]) * h * 0.25
        stem(g, [p, p + o * 0.5 + (0, h * 0.7, 0), p + o + (0, h, 0)], 0.00045, S(0.45, 0.22, 0.10), 3, 4)
        g.mat("level")
        t = p + o + np.array([0, h, 0])
        f1 = len(g.f)
        tube(g, [t, t + (0, 0.0022, 0), t + (0, 0.0044, 0)], [0.0007, 0.0013, 0.0006], 5, S(0.50, 0.34, 0.12), caps="flat")
        for q in range(f1, len(g.f)):
            g.uv[q] = [(0.0, -2.0)] * len(g.f[q])


def grass(g, at, n=22, h=0.12, R=0.03, col=S(0.36, 0.52, 0.16), seed=1, sway=0.0, lean=0.5):
    rnd = random.Random(seed)
    at = np.asarray(at, float)
    for i in range(n):
        a, q = rnd.uniform(0, TAU), R * math.sqrt(rnd.random())
        L = h * rnd.uniform(0.55, 1.1)
        d = unit((math.cos(a) * lean * rnd.random(), 1.0, math.sin(a) * lean * rnd.random()))
        blade(g, at + (math.cos(a) * q, 0, math.sin(a) * q), d, L, 0.0050 + 0.012 * h, mul(col, rnd.uniform(0.75, 1.25)), n=5, m=2, curl=rnd.uniform(0.3, 1.2), cup=0.3, shape=lambda t: (1 - t) ** 0.6, foot=S(0.62, 0.68, 0.38), up=(math.cos(a), 0.2, math.sin(a)), sway=sway)


def sedum(g, at, R=0.030, seed=1, col=S(0.46, 0.58, 0.36), tip=S(0.62, 0.28, 0.24)):
    """A houseleek's rosette."""
    rnd = random.Random(seed)
    at = np.asarray(at, float)
    for w, (n, el, L) in enumerate(((9, 0.12, 1.0), (8, 0.45, 0.84), (7, 0.80, 0.64), (5, 1.12, 0.44))):
        for i in range(n):
            a = TAU * (i + 0.5 * (w % 2)) / n + rnd.uniform(-0.05, 0.05)
            d = (math.cos(a) * math.cos(el), math.sin(el), math.sin(a) * math.cos(el))
            blade(g, at + (0, R * 0.10 * w, 0), d, R * L, R * 0.42 * (1 - 0.1 * w), mul(col, 1 + 0.08 * w), n=4, m=2, curl=-0.35, cup=0.55, tip=tip, shape=lambda t: 0.55 + 0.45 * math.sin(math.pi * min(1, t * 1.05)) - 0.55 * smooth(0.70, 1.0, t))


def bark_piece(g, a, b, r, span=2.6, up=(0, 1, 0), t=0.010, seed=1, col=S(0.52, 0.42, 0.31), inner=S(0.60, 0.44, 0.27)):
    """A half tube of cork oak bark from a to b, its hollow side down."""
    a, b = np.asarray(a, float), np.asarray(b, float)
    d = unit(b - a)
    s = unit(np.cross(d, up))
    u = np.cross(s, d)
    L = float(np.linalg.norm(b - a))
    n, m = max(8, int(L / 0.016)), 18

    def pt(q, k, off):
        w = (k - 0.5) * span * (1 + 0.10 * math.sin(q * 5 + seed) + 0.10 * fbm((q * 4, k * 3, seed), 1.0, seed))
        e = 0.018 * fbm((k * 5, seed, 0), 1.0, seed) if q in (0.0, 1.0) else 0.0
        rr = r * (1 + 0.10 * math.sin(q * 3.3 + seed)) + off
        if off > 0:
            rr += t * 0.75 * fbm((q * L * 26, k * 7, seed), 1.0, seed + 2)
        return a + d * (L * q + e) + s * math.sin(w) * rr + u * (math.cos(w) - math.cos(span / 2)) * rr
    f0 = len(g.f)
    g.mat("kereg")
    out = [[pt(i / n, k / m, t) for k in range(m + 1)] for i in range(n + 1)]
    loft(g, out, lambda p, i, k: mul(col, 0.80 + 0.45 * fbm(p, 60, seed)), closed=False)
    axis = lambda p: p - (a + d * ((p - a) @ d) - u * math.cos(span / 2) * r)
    g.turn(f0, axis)
    across(g, f0)
    g.mat("wood")
    f0 = len(g.f)
    inn = [[pt(i / n, k / m, 0.0) for k in range(m + 1)] for i in range(n + 1)]
    loft(g, inn, lambda p, i, k: mul(inner, 0.75 + 0.3 * fbm(p, 24, seed)), closed=False)
    g.turn(f0, lambda p: -axis(p))
    for e in (0, m):                      # its long edges and its ends
        f0 = len(g.f)
        loft(g, [[row[e] for row in out], [row[e] for row in inn]], mul(inner, 0.8), closed=False)
        side = s * (1 if e == m else -1) - u * 0.3
        g.turn(f0, side)
    for i, sg in ((0, -1), (n, 1)):
        f0 = len(g.f)
        loft(g, [out[i], inn[i]], mul(inner, 0.95), closed=False)
        g.turn(f0, d * sg)


def across(g, f0):
    """The furrows of bark run along a stick, not round it."""
    for i in range(f0, len(g.f)):
        g.uv[i] = [(v, u) for u, v in g.uv[i]]


def branch(g, pts, r0, r1, seed=1, col=S(0.36, 0.29, 0.22), twigs=(), seg=10, knots=3):
    """A crooked stick; twigs: (where along it, direction, length)."""
    P = spline(pts, max(16, len(pts) * 7))
    n = len(P)
    rnd = random.Random(seed)
    kn = [(rnd.uniform(0.1, 0.9), rnd.uniform(0.2, 0.45)) for _ in range(knots)]
    R = [(r0 + (r1 - r0) * i / (n - 1)) * (1 + 0.10 * fbm((i * 0.6, seed, 0), 1.0, seed) + sum(k * math.exp(-((i / (n - 1) - c) / 0.03) ** 2) for c, k in kn)) for i in range(n)]
    g.mat("kereg")
    f0 = len(g.f)
    tube(g, P, R, seg, lambda i, j, p: mul(col, 0.78 + 0.5 * fbm(p, 45, seed)))
    for t, d, L in twigs:
        i = int(t * (n - 1))
        d = unit(d)
        q = P[i]
        r = R[i] * 0.55
        side = unit(np.cross(d, (0.3, 1, 0.2)))
        tube(g, spline([q, q + d * L * 0.4 + side * L * 0.06, q + d * L * 0.75 - side * L * 0.03, q + d * L], 9), np.linspace(r, r * 0.35, 9), 7, lambda i, j, p: mul(col, 0.78 + 0.5 * fbm(p, 45, seed)))
    across(g, f0)
    return P


# ------------------------------------------------------------------ under water

def ribbons(g, at, n=9, h=0.30, seed=1, col=S(0.28, 0.50, 0.18), R=0.018, top=None):
    """Tape grass: long ribbons that bend over where they reach the surface at height `top`."""
    rnd = random.Random(seed)
    at = np.asarray(at, float)
    for i in range(n):
        a = rnd.uniform(0, TAU)
        L = h * rnd.uniform(0.65, 1.25)
        p = at + (math.cos(a) * R * rnd.random(), 0, math.sin(a) * R * rnd.random())
        o = np.array([math.cos(a), 0, math.sin(a)])
        side = unit((-math.sin(a) + 0.4, 0, math.cos(a)))
        N, w = 12, 0.0058 * rnd.uniform(0.75, 1.2)
        rows = []
        g.mat("level")
        k = number(g) * 4
        c = mul(col, rnd.uniform(0.75, 1.3))
        q = p.copy()
        ph = rnd.uniform(0, 6)
        for j in range(N + 1):
            t = j / N
            d = unit(np.array([0, 1.0, 0]) + o * (0.10 + 0.25 * t) + np.array([math.sin(ph + t * 5), 0, math.cos(ph + t * 4)]) * 0.16)
            if top is not None and q[1] > top - 0.006:
                d = unit(o + np.array([0, 0.0, 0]))
            q = q + d * L / N if j else q
            if top is not None:
                q[1] = min(q[1], top)
            ww = w * (1 - 0.75 * smooth(0.7, 1.0, t))
            rows.append([g.vert(q + side * ww * x + unit(np.cross(side, d)) * ww * 0.25 * abs(x), mul(c, 0.7 + 0.5 * t)) for x in (-1, 0, 1)])
        for j in range(N):
            for b in range(2):
                g.face((rows[j][b], rows[j][b + 1], rows[j + 1][b + 1], rows[j + 1][b]), [(k + x / N, -1 + y) for x, y in ((j, b), (j, b + 1), (j + 1, b + 1), (j + 1, b))])
                g.set[len(g.f) - 1] = True


def anubias(g, at, n=7, L=0.075, seed=1, col=S(0.15, 0.34, 0.12), up=(0, 1, 0)):
    """Broad dark leaves on short stalks."""
    rnd = random.Random(seed)
    at = np.asarray(at, float)
    for i in range(n):
        a = TAU * i / n * 1.62 + seed
        d = unit(np.array([math.cos(a), rnd.uniform(0.6, 1.5), math.sin(a)]) + np.asarray(up, float) * 0.3)
        q = at + d * L * rnd.uniform(0.5, 0.9)
        stem(g, [at, at + d * L * 0.3 + (0, 0.006, 0), q], 0.0016, S(0.28, 0.40, 0.16), 4, 5)
        blade(g, q, unit(d * (1, 0.2, 1) + (0, 0.05, 0)), L * rnd.uniform(0.85, 1.15), L * 0.55, mul(col, rnd.uniform(0.85, 1.35)), n=6, m=4, curl=0.7, cup=0.16, ruff=0.012, waves=2, seed=i)
