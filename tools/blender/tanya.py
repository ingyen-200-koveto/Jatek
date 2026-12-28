"""Csigaszedő: what stands on an American farm, built with the kit of usa.py. Called by mezo.py.

  szelkut          the wind pump out in the meadow: a timber tower, its platform, the pump and the round tank
                   (at +z) it fills;  the wheel's neck is at NECK
  szelkut_fej      what turns with the wind on its top: gearbox, tail and vane (the vane towards -x)
  szelkut_kerek    the wheel, its hub at the origin, looking to +x; it hangs at HUB of the head
  bala             one round bale of straw, lying along x on the ground
  megallo          the bus stop: a shelter open to +z, the sign on its post beside it
"""
import math

import numpy as np

import shed
from epulet import LARCH, TIN, Plane, Slope, rect
from plants import blob
from shapes import S, TAU, Geo, box, build, fbm, lathe, mix, mul, rod, rot, smooth, spline, tube, unit, worn
from usa import PAINT, bar, beadboard, clapboard, face, fret, lath, paint, shingles, stick

GREY = S(0.42, 0.385, 0.335)
IRON = S(0.20, 0.17, 0.15)
STRAW = S(0.70, 0.575, 0.30)
RED = S(0.50, 0.10, 0.07)
HEIGHT, BASE, NARROW = 6.10, 0.92, 0.19    # the tower: how high, half as wide as its foot, and as its top
NECK = 6.42                                 # where its head sits
HUB = (0.40, 0.42, 0.0)                     # and where the wheel hangs on that
TANK = 2.02                                 # the middle of the tank, in front of it


def old(p, k=1.0, seed=0.0):
    """Timber that has stood in the weather, silver above and darker at its foot."""
    c = mul(GREY, k * (0.86 + 0.26 * fbm((p[0] * 6, p[1] * 1.1, p[2] * 6), 1.5, seed)))
    return mix(c, S(0.23, 0.20, 0.14), 0.55 * smooth(0.45, 0.0, p[1]))


def zinc(p, rust=0.35, seed=0.0, k=1.0):
    """Galvanized sheet: dull flowers of zinc, brown where that is gone."""
    a = smooth(0.10, 0.55, fbm(p, 1.7, seed + 2) + 0.30 * fbm(p, 6.0, seed))
    c = mul(TIN, k * (0.92 + 0.16 * fbm(p, 9.0, seed + 5)))
    return worn(mix(c, S(0.34, 0.17, 0.09), min(0.9, rust * 1.5 * a)), 0.12 + 0.3 * a * rust)


def half(y):
    return BASE + (NARROW - BASE) * y / HEIGHT


def szelkut():
    g = Geo()
    rows = [0.62, 1.95, 3.12, 4.12, 4.95, 5.62]
    # the four legs on their stones
    for sx in (-1, 1):
        for sz in (-1, 1):
            a, b = (sx * half(0.0), 0.0, sz * half(0.0)), (sx * half(HEIGHT), HEIGHT, sz * half(HEIGHT))
            d = unit(np.subtract(b, a))
            stick(g.mat("beam"), np.array(a) - d * 0.25, b, 0.115, 0.115, (1, 0, 0), lambda p, s=sx + sz * 2: old(p, 1.0, s), 0.010, 0.55, (False, True), 0.82)
            blob(g.mat("ko"), (sx * half(0), -0.03, sz * half(0)), (0.21, 0.10, 0.20), mul(S(0.56, 0.54, 0.49), 0.9 + 0.08 * sx), rot((0, 1, 0), sx + sz), 12, 7, 0.12, seed=sx * 2 + sz)
    for k in range(4):
        n = np.array([math.sin(k * math.pi / 2), 0, math.cos(k * math.pi / 2)])
        x = np.array([n[2], 0, -n[0]])
        at = lambda s, y, o=0.0: x * s * half(y) + n * (half(y) + o) + (0, y, 0)
        for i, y in enumerate(rows):
            stick(g.mat("beam"), at(-1.06, y, 0.062), at(1.06, y, 0.062), 0.032, 0.095, n, lambda p, i=i: old(p, 0.95 + 0.04 * (i % 3), i), 0.004, 0.7)
            for s in (-1, 1):
                q = at(s * 0.97, y, 0.082)
                lathe(g.mat("iron"), [(0.0, 0.007), (0.010, 0.006), (0.013, 0.0)], 6, IRON, q, np.stack([x, n, np.cross(x, n)], axis=1), close=False)
        for i, (y0, y1) in enumerate(zip(rows, rows[1:])):
            for s in (-1, 1):
                a, b = at(s * 0.98, y0 + 0.03, 0.052 + 0.010 * (s > 0)), at(-s * 0.98, y1 - 0.03, 0.052 + 0.010 * (s > 0))
                if i < 3:
                    stick(g.mat("beam"), a, b, 0.018, 0.072, n, lambda p, i=i, s=s: old(p, 0.88 + 0.05 * s, i + s), 0.0, 0.7)
                else:
                    tube(g.mat("iron"), [a, b], 0.0075, 5, worn(IRON, 0.2), caps="flat")
    # the ladder up its back
    at = lambda s, y, o=0.0: np.array([s, y, -half(y) - o])
    for s in (-0.17, 0.17):
        stick(g.mat("beam"), at(s, 0.05, 0.115), at(s, 5.75, 0.115), 0.036, 0.055, (1, 0, 0), lambda p, s=s: old(p, 1.05, s * 9), 0.004, 0.8)
    for i in range(19):
        y = 0.36 + i * 0.285
        if i == 11:                               # (one is gone)
            continue
        stick(g, at(-0.20, y, 0.140), at(0.20, y, 0.140), 0.020, 0.044, (0, 0, 1), lambda p, i=i: old(p, 1.0 + 0.06 * (i % 3), i), 0.003, 0.7)
    # the platform under the wheel
    Y = 5.16
    for i in range(11):
        x = -0.72 + 1.44 * (i + 0.5) / 11
        cut = [(-0.72, 0.72)] if abs(x) > 0.40 else [(-0.72, -0.40 if abs(x) > 0.20 else -0.72), (0.40, 0.72)]
        if i in (4, 5, 6):
            cut = [(0.40, 0.72)]                  # (the way up)
        for a, b in cut:
            if b - a > 0.05:
                stick(g.mat("beam"), (x, Y + 0.012, a), (x, Y + 0.012, b), 0.122, 0.028, (1, 0, 0), lambda p, i=i: old(p, 0.95 + 0.10 * ((i * 7) % 5) / 5, i), 0.003, 0.7)
    for z in (-0.62, 0.62):
        stick(g, (-0.74, Y - 0.034, z), (0.74, Y - 0.034, z), 0.055, 0.062, (0, 0, 1), lambda p: old(p, 0.9, 4.0), 0.004, 0.7)
    # its neck of iron, the rod that goes up and down, the pump
    tube(g.mat("iron"), [(0, HEIGHT - 0.35, 0), (0, NECK - 0.02, 0)], 0.055, 12, lambda i, k, p: worn(mul(IRON, 1.2), 0.25), caps="flat")
    for y in (HEIGHT - 0.30, HEIGHT - 0.04):
        for a in (0, 1):
            d = np.array([1, 0, 1]) if a else np.array([1, 0, -1])
            stick(g, -d * half(y) + (0, y, 0), d * half(y) + (0, y, 0), 0.050, 0.018, (0, 1, 0), worn(IRON, 0.2), 0.0, 9.0)
    red = lambda p: worn(mix(mul(RED, 0.9 + 0.2 * fbm(p, 5)), S(0.36, 0.30, 0.24), 0.5 * smooth(0.0, 0.5, fbm(p, 2.0, 3))), 0.4)
    stick(g.mat("fal"), (0, 1.10, 0), (0, HEIGHT - 0.3, 0), 0.036, 0.036, (1, 0, 0), red, 0.003, 0.8)
    face(g.mat("ko"), Plane((0, 0.06, 0), (1, 0, 0), (0, 0, -1)), [(-0.34, -0.34, 0), (0.34, -0.34, 0), (0.34, 0.34, 0), (-0.34, 0.34, 0)], (0, 0, 1), S(0.56, 0.55, 0.51))
    for k in range(4):
        P = Plane(rot((0, 1, 0), k * math.pi / 2) @ np.array([0, 0, 0.34]), rot((0, 1, 0), k * math.pi / 2) @ np.array([1.0, 0, 0]))
        face(g, P, [(-0.34, -0.2, 0), (0.34, -0.2, 0), (0.34, 0.06, 0), (-0.34, 0.06, 0)], (0, 0, 1), S(0.50, 0.49, 0.45))
    lathe(g.mat("painted_steel"), [(0.0, 0.055), (0.135, 0.055), (0.135, 0.080), (0.070, 0.095), (0.060, 0.20), (0.060, 0.62), (0.085, 0.66), (0.092, 0.80), (0.085, 0.88), (0.050, 0.93), (0.030, 0.96), (0.028, 1.02), (0.0, 1.02)], 18,
          lambda t, k, p: worn(mix(S(0.12, 0.22, 0.17), IRON, 0.5 * smooth(0.0, 0.5, fbm(p, 6))), 0.35), close=False)
    rod(g.mat("iron"), (0, 0.95, 0), (0, 1.16, 0), 0.012, None, 8, S(0.5, 0.48, 0.45))
    pipe = spline([(0, 0.74, 0.05), (0, 0.76, 0.35), (0, 0.75, 0.90), (0, 0.72, TANK - 0.78), (0, 0.62, TANK - 0.68)], 18)
    tube(g.mat("painted_steel"), pipe, 0.030, 10, lambda i, k, p: zinc(p, 0.5, 3.0, 0.8), caps="flat")
    stick(g.mat("beam"), (0, -0.2, TANK - 1.12), (0, 0.73, TANK - 1.12), 0.075, 0.075, (1, 0, 0), lambda p: old(p, 0.9, 2.0), 0.006, 0.5)
    tank(g)
    return [build("szelkut", g, 45.0)]


def tank(g):
    """The round stock tank, ribbed like a bucket for giants, full to a hand below its rim."""
    R, H = 0.96, 0.56
    c = np.array([0, 0, TANK])
    prof = [(R - 0.01, -0.10)]
    for i in range(6):
        y = 0.02 + i * H / 6.2
        prof += [(R, y), (R, y + 0.028), (R + 0.020, y + 0.045), (R, y + 0.062)]
    prof += [(R, H - 0.02), (R + 0.024, H - 0.010), (R + 0.030, H + 0.006), (R + 0.018, H + 0.020), (R - 0.006, H + 0.012), (R - 0.012, H - 0.03), (R - 0.012, 0.30)]
    lathe(g.mat("lemez"), prof, 44, lambda t, k, p: mix(zinc((p[0] * 1.3, p[1] * 0.5, p[2] * 1.3), 0.55, 4.0), S(0.24, 0.26, 0.15), 0.6 * smooth(0.45, 0.30, p[1]) * (k > len(prof) - 4) + 0.35 * smooth(0.10, 0.0, p[1])), c, close=False)
    for a in (0.6, 0.6 + math.pi):
        d = np.array([math.cos(a), 0, math.sin(a)])
        P = Plane(c + d * (R + 0.003), np.cross((0, 1, 0), d))
        for i in range(7):
            lathe(g.mat("iron"), [(0.0, 0.006), (0.008, 0.005), (0.010, 0.0)], 6, IRON, P(0.0, 0.05 + i * 0.078, 0.004), np.stack([P.x, P.n, np.cross(P.x, P.n)], axis=1), close=False)
    # the water, a scum of green along the edge
    s0 = len(g.f)
    lathe(g.mat("jar"), [(0.0, H - 0.090), (R - 0.02, H - 0.090)], 36, (0.045, 0.075, 0.060, 0.82), c, close=False)
    g.turn(s0, (0, 1, 0))
    rnd = np.random.default_rng(9)
    for i in range(11):                           # flat stones round it, against the mud
        a = i * TAU / 11 + rnd.uniform(-0.1, 0.1)
        if math.sin(a) < -0.75:
            continue
        r = R + 0.24 + 0.08 * rnd.random()
        blob(g.mat("ko"), c + (math.cos(a) * r, -0.015, math.sin(a) * r), (0.19 * rnd.uniform(0.7, 1.2), 0.045, 0.14 * rnd.uniform(0.7, 1.2)), mul(S(0.56, 0.54, 0.49), rnd.uniform(0.8, 1.1)), rot((0, 1, 0), rnd.uniform(0, 3)), 9, 5, 0.2, seed=i)


def fej():
    """The gearbox under its hood, the tail and the vane that keeps the wheel in the wind."""
    g = Geo()
    steel = lambda t, k, p: zinc(p, 0.4, 1.0)
    lathe(g.mat("painted_steel"), [(0.0, -0.02), (0.085, -0.02), (0.085, 0.02), (0.060, 0.04), (0.055, 0.26), (0.0, 0.26)], 14, lambda t, k, p: worn(IRON, 0.25), close=False)
    hood = [(0.0, 0.0), (0.125, 0.0), (0.140, 0.03), (0.140, 0.22), (0.120, 0.32), (0.070, 0.385), (0.0, 0.40)]
    lathe(g.mat("lemez"), hood, 18, steel, (0, 0.24, 0), None, 1.25, 0.95, close=False)
    rod(g.mat("iron"), (0.10, HUB[1], 0), (HUB[0] + 0.02, HUB[1], 0), 0.030, None, 12, IRON)
    X0, X1 = -0.14, -1.92
    for y, s in ((0.36, 1), (0.50, -1)):          # two angles for a tail, laced together
        stick(g.mat("lemez"), (X0, y, 0), (-1.02, 0.43 + 0.035 * -s, 0), 0.030, 0.022, (0, 1, 0), lambda p: zinc(p, 0.5, 2.0), 0.0, 0.6)
    for i in range(4):
        x = -0.30 - i * 0.20
        stick(g, (x, 0.375, 0), (x - 0.10, 0.485, 0), 0.016, 0.006, (1, 0, 0), lambda p: zinc(p, 0.5, 2.0), 0.0, 9.0)
    # the vane, a sheet with a fold along its middle, two red bands at its end
    P = Plane((0, 0.43, 0), (1, 0, 0))
    top = lambda x: 0.13 + 0.20 * smooth(-0.95, -1.75, x)
    xs = np.linspace(-0.95, X1, 11)
    for s in (1, -1):
        s0 = len(g.f)
        R = []
        for x in xs:
            col = []
            for y in (-1.0, -0.12, 0.12, 1.0):
                p = P(x, y * top(x), (0.004 + 0.012 * (abs(y) < 0.5)) * s)
                c = zinc(p, 0.35, 6.0, 1.05)
                if -1.88 < x < -1.62:
                    c = mix(c, worn(RED, 0.3), 0.85)
                col.append(g.mat("lemez").vert(p, c))
            R.append(col)
        for i in range(len(xs) - 1):
            for j in range(3):
                g.face((R[i][j], R[i + 1][j], R[i + 1][j + 1], R[i][j + 1]), [(xs[i] + a * (xs[i + 1] - xs[i]), (j + b) * 0.16) for a, b in ((0, 0), (1, 0), (1, 1), (0, 1))])
        g.turn(s0, (0, 0, s))
    return build("szelkut_fej", g, 40.0)


def kerek():
    """The wheel: eighteen curved blades between two rings of flat iron, on six pairs of spokes."""
    g = Geo()
    n, r0, r1 = 18, 0.40, 1.14
    lathe(g.mat("painted_steel"), [(0.0, -0.05), (0.055, -0.05), (0.065, -0.03), (0.065, 0.10), (0.050, 0.13), (0.0, 0.14)], 14, lambda t, k, p: worn(mul(RED, 0.9), 0.35), (0, 0, 0), rot((0, 0, 1), -math.pi / 2), close=False)
    ring = lambda r, x: [(x, math.cos(a) * r, math.sin(a) * r) for a in np.linspace(0, TAU, 36, endpoint=False)]
    for r in (0.52, 0.99):
        tube(g.mat("lemez"), ring(r, 0.012), 0.011, 5, lambda i, k, p: zinc(p, 0.5, 5.0, 0.85), closed=True)
    for i in range(6):
        a = TAU * (i + 0.25) / 6
        d = np.array([0, math.cos(a), math.sin(a)])
        for x in (-0.03, 0.10):
            tube(g.mat("iron"), [d * 0.05 + (x, 0, 0), d * 0.99 + (0.012, 0, 0)], 0.0075, 5, lambda j, k, p: zinc(p, 0.6, 1.0, 0.7), caps="flat")
    for i in range(n):
        if i == 7:                                # (a storm took this one)
            continue
        a = TAU * i / n
        d, t = np.array([0, math.cos(a), math.sin(a)]), np.array([0, -math.sin(a), math.cos(a)])
        if i == 12:                               # (and has bent that one)
            d = unit(d + np.array([-0.20, 0, 0]) + t * 0.06)
        k = 0.92 + 0.13 * ((i * 5) % 7) / 7
        R = []
        for r in np.linspace(r0, r1, 5):
            w = 0.055 + 0.125 * (r - r0) / (r1 - r0)
            pitch = 0.90 - 0.42 * (r - r0) / (r1 - r0)            # it stands steeper near the hub
            u = t * math.cos(pitch) + np.array([1.0, 0, 0]) * math.sin(pitch)
            m = np.cross(d, u)
            R.append([(d * r + u * w * q + m * 0.028 * (1 - q * q), q) for q in (-1.0, -0.4, 0.4, 1.0)])
        for s in (1, -1):
            s0 = len(g.f)
            V = [[g.mat("lemez").vert(p + unit(np.cross(d, t)) * 0.0008 * s, zinc(p, 0.40, i * 1.7, k * (1.0 if s > 0 else 0.8))) for p, q in row] for row in R]
            for y in range(4):
                for x in range(3):
                    g.face((V[y][x], V[y][x + 1], V[y + 1][x + 1], V[y + 1][x]) if s > 0 else (V[y][x + 1], V[y][x], V[y + 1][x], V[y + 1][x + 1]), [(0.2 * (y + b) + i * 0.13, 0.06 * (x + c)) for b, c in (((0, 0), (0, 1), (1, 1), (1, 0)) if s > 0 else ((0, 1), (0, 0), (1, 0), (1, 1)))])
    return build("szelkut_kerek", g, 40.0)


def bala():
    """A round bale: straw wound up like a snail's shell, a bit flat where it lies."""
    g = Geo()
    rnd = np.random.default_rng(21)
    R, L = 0.62, 1.14
    tone = lambda p: mix(mul(STRAW, 0.80 + 0.34 * fbm(p, 2.2, 6)), S(0.40, 0.34, 0.24), 0.55 * smooth(-0.35, -0.62, p[1]) + 0.22 * smooth(0.1, 0.5, fbm(p, 1.1, 9)))
    sag = lambda p: np.array([p[0], max(p[1], -R + 0.045) if p[1] < 0 else p[1], p[2] * (1.0 + 0.05 * smooth(0.0, -0.6, p[1]))])
    seg = 40
    xs = [-L / 2 - 0.0, -L / 2 + 0.035, -L / 2 + 0.10, -0.32, -0.12, 0.10, 0.31, L / 2 - 0.10, L / 2 - 0.035, L / 2]
    rr = [0.90, 0.965, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 0.965, 0.90]
    g.mat("szalma")
    V = []
    for x, k in zip(xs, rr):
        row = []
        for j in range(seg):
            a = TAU * j / seg
            r = R * k * (1 + 0.022 * fbm((x * 3, math.cos(a) * 3, math.sin(a) * 3), 1.0, 2))
            p = sag(np.array([x, math.cos(a) * r, math.sin(a) * r]))
            row.append(g.vert(p + (0, R - 0.045, 0), tone(p)))
        V.append(row)
    s0 = len(g.f)
    for i in range(len(xs) - 1):
        for j in range(seg):
            q = (j + 1) % seg
            g.face((V[i][j], V[i][q], V[i + 1][q], V[i + 1][j]), [((j + a) * TAU / seg * R, xs[i + b]) for a, b in ((0, 0), (1, 0), (1, 1), (0, 1))])
    g.turn(s0, lambda m: m - np.array([m[0], R - 0.045, 0]))
    # its two ends: the straw goes round and round
    turns = 5
    for sx in (-1, 1):
        s0 = len(g.f)
        rings = 26
        W = []
        for i in range(rings + 1):
            k = 0.90 * (1 - i / rings)
            row = []
            for j in range(seg):
                a = TAU * j / seg
                w = 0.5 + 0.5 * math.cos(TAU * (turns * (i / rings) * 1.0 + sx * j / seg))
                p = sag(np.array([sx * (L / 2 + 0.030 * w * min(1.0, i / 2) - 0.02 * (1 - i / rings) ** 2), math.cos(a) * R * k, math.sin(a) * R * k]))
                row.append(g.vert(p + (0, R - 0.045, 0), mul(tone(p), 0.62 + 0.48 * w)))
            W.append(row)
        for i in range(rings):
            for j in range(seg):
                q = (j + 1) % seg
                g.face((W[i][j], W[i][q], W[i + 1][q], W[i + 1][j]), [((j + a) * TAU / seg * 0.45, 0.6 * (i + b) / rings * R) for a, b in ((0, 0), (1, 0), (1, 1), (0, 1))])
        g.turn(s0, (sx, 0, 0))
    for x in (-0.42, -0.21, 0.02, 0.22, 0.43):    # twine
        tube(g.mat("wire"), [sag(np.array([x + 0.02 * math.sin(a * 2 + x * 9), math.cos(a) * (R + 0.002), math.sin(a) * (R + 0.002)])) + (0, R - 0.045, 0) for a in np.linspace(0, TAU, 30, endpoint=False)], 0.0042, 4, S(0.62, 0.42, 0.20), closed=True)
    # what stands out of it: along its two edges most of all
    g.mat("szalma")
    for i in range(330):
        a = rnd.uniform(0, TAU)
        rim = rnd.random() < 0.6
        x = (1 if rnd.random() < 0.5 else -1) * (L / 2 - rnd.random() * 0.06) if rim else rnd.uniform(-L / 2, L / 2)
        o = np.array([0, math.cos(a), math.sin(a)])
        p = sag(np.array([x, 0, 0]) + o * R * (0.955 if rim else 1.0))
        if p[1] < -0.52:
            continue
        out = unit(o + np.array([(1 if x > 0 else -1) * rnd.uniform(0.2, 1.2) if rim else rnd.normal(0, 0.3), 0, 0]))
        t = unit(np.cross((1, 0, 0), o) * rnd.choice([-1, 1]) + np.array([rnd.normal(0, 0.5), 0, 0]) + out * rnd.uniform(0.15, 0.75))
        l, w = rnd.uniform(0.07, 0.19), rnd.uniform(0.003, 0.0065)
        s = unit(np.cross(t, out)) * w
        c = mul(tone(p), rnd.uniform(0.75, 1.30))
        p = p + (0, R - 0.045, 0)
        u = rnd.random()
        m, e = p + t * l * 0.55 + out * 0.012, p + t * l + out * l * rnd.uniform(-0.05, 0.25)
        for k in (1, -1):
            s0 = len(g.f)
            g.face([g.vert(q + out * 0.0004 * k, c) for q in (p - s, p + s, m + s * 0.8, e, m - s * 0.8)], [(u, 0), (u + 0.01, 0), (u + 0.01, l * 0.55), (u + 0.005, l), (u, l * 0.55)])
            g.turn(s0, out * k)
    return [build("bala", g, 60.0)]


def megallo():
    """The bus stop: a little house without a front, a bench, the timetable of a bus that comes no more, the sign."""
    g = Geo()
    W, D, H = 1.45, 0.72, 2.02
    white = paint(PAINT, 5.0, 0.30, 0.05)
    tone = paint(S(0.42, 0.55, 0.52), 7.0, 0.42, 0.05)
    dim = paint(S(0.66, 0.66, 0.60), 9.0, 0.30, 0.05)
    fall = 0.20                                   # the roof goes down to the back
    top = lambda z: H + fall * (z / D) * 0.5
    B = Plane((0, 0, -D), (-1, 0, 0))
    clapboard(g, B, rect(-W, 0.10, W, top(-D) - 0.03), (), tone, 0.118, 3, seg=0.6)
    I = Plane((0, 0, -D + 0.055), (1, 0, 0))
    beadboard(g, I, -W + 0.05, 0.08, W - 0.05, top(-D) - 0.05, dim, 0.105)
    for s in (-1, 1):
        P = Plane((s * W, 0, 0), (0, 0, -s))
        z = lambda a: -a * s                      # its measure along the wall runs towards -z on the right side
        q = [(-D, 0.10), (D, 0.10), (D, top(z(D)) - 0.03), (-D, top(z(-D)) - 0.03)]
        clapboard(g, P, q, (), tone, 0.118, 5 + s, seg=0.6)
        Q = Plane((s * (W - 0.055), 0, 0), (0, 0, s))
        beadboard(g, Q, -D + 0.05, 0.08, D - 0.05, H - 0.14, dim, 0.105)
        for z_ in (-D, D):                        # its corners
            stick(g.mat("fal"), (s * (W - 0.018), -0.15, z_ - 0.018 * (1 if z_ > 0 else -1)), (s * (W - 0.018), top(z_) - 0.02, z_ - 0.018 * (1 if z_ > 0 else -1)), 0.115, 0.115, (1, 0, 0), white, 0.008, 0.5)
        bar(g, P, -D, 0.03, D, 0.13, 0.0, 0.040, white, 0.005)
    bar(g.mat("fal"), B, -W, 0.03, W, 0.13, 0.0, 0.040, white, 0.005)
    stick(g, (-W - 0.02, H + 0.035, D - 0.02), (W + 0.02, H + 0.035, D - 0.02), 0.060, 0.15, (0, 0, 1), white, 0.006, 0.6)
    # the roof: one slope of shingles on boards
    d = np.array([0.0, fall * (2 * D + 0.50) / (2 * D), 2 * D + 0.50])
    A = Slope((W + 0.24, top(-D) - fall * 0.22 / (2 * D) + 0.045, -D - 0.22), (-1, 0, 0), d, 2 * W + 0.48, float(np.linalg.norm(d)), 0.05)
    shingles(g, A, 8, moss=0.4, tone=S(0.36, 0.40, 0.36))
    face(g.mat("fal"), A, [(0.01, 0.0, -0.022), (A.W - 0.01, 0.0, -0.022), (A.W - 0.01, A.L, -0.022), (0.01, A.L, -0.022)], (0, 0, -1), dim, 0.8)
    for a0, b0, a1, b1 in ((0, 0, A.W, 0), (0, A.L, A.W, A.L), (0, 0, 0, A.L), (A.W, 0, A.W, A.L)):
        stick(g, A(a0, b0, -0.030), A(a1, b1, -0.030), 0.075, 0.026, A.n, white, 0.004, 0.7)
    # a bench along the back
    for i in range(3):
        stick(g, (-W + 0.07, 0.42, -D + 0.135 + i * 0.118), (W - 0.07, 0.42, -D + 0.135 + i * 0.118), 0.106, 0.034, (0, 0, 1), paint(S(0.42, 0.55, 0.52), 11.0 + i, 0.55), 0.005, 0.45)
    for x in (-1.0, 0.0, 1.0):
        stick(g, (x, 0.0, -D + 0.25), (x, 0.40, -D + 0.25), 0.05, 0.30, (1, 0, 0), dim, 0.005, 0.5)
    # the timetable, and what people have pinned up beside it
    rnd = np.random.default_rng(6)
    P = Plane((0.52, 1.24, -D + 0.070), (1, 0, 0))
    bar(g.mat("fal"), P, -0.26, -0.33, 0.26, 0.33, 0.0, 0.022, white, 0.004)
    face(g.mat("card"), P, [(-0.21, -0.28, 0.0235), (0.21, -0.28, 0.0235), (0.21, 0.28, 0.0235), (-0.21, 0.28, 0.0235)], (0, 0, 1), S(0.86, 0.83, 0.74))
    bar(g, P, -0.21, 0.20, 0.21, 0.28, 0.0235, 0.0245, S(0.10, 0.22, 0.42), 0.0)
    for i in range(9):
        for c, w in ((-0.10, 0.13), (0.08, 0.10)):
            q = w * rnd.uniform(0.6, 1.0)
            bar(g, P, c - q / 2, 0.145 - i * 0.045, c + q / 2, 0.153 - i * 0.045, 0.0235, 0.0243, S(0.20, 0.20, 0.24), 0.0)
    P = Plane((-0.46, 1.26, -D + 0.070), (1, 0, 0))
    for x, y, w, h, c, a in ((0.0, 0.05, 0.19, 0.25, S(0.88, 0.80, 0.42), 0.05), (0.24, -0.05, 0.15, 0.20, S(0.84, 0.84, 0.80), -0.09), (-0.20, -0.08, 0.13, 0.17, S(0.72, 0.84, 0.86), 0.12)):
        M = rot((0, 0, 1), a)
        Q = Plane(P(x, y, 0.004), M @ np.array([1.0, 0, 0]), M @ np.array([0, 1.0, 0]))
        face(g.mat("card"), Q, [(-w / 2, -h / 2, 0.0), (w / 2, -h / 2, 0.012), (w / 2, h / 2, 0.0), (-w / 2, h / 2, 0.0)], (0, 0, 1), c)
        for i in range(4):
            bar(g, Q, -w * 0.36, h * (0.28 - 0.17 * i), w * (0.36 - 0.18 * (i == 3)), h * (0.28 - 0.17 * i) + 0.007, 0.002, 0.0065, S(0.24, 0.22, 0.24), 0.0)
        lathe(g.mat("painted_steel"), [(0.0, 0.010), (0.007, 0.008), (0.008, 0.0)], 8, S(0.70, 0.12, 0.10), Q(0, h * 0.42, 0.002), np.stack([Q.x, Q.n, np.cross(Q.x, Q.n)], axis=1), close=False)
    sign(g, W + 0.75, D + 0.2)
    return [build("megallo", g, 45.0)]


SIGN = (0.165, 0.235, 1.98)                 # half as wide and as high as the plate, and how high its middle


def sign(g, x, z):
    """A plate with round corners on a post of folded steel: a blue band for the word, a bus under it."""
    hw, hh, y = SIGN
    P = Plane((x, y, z), (1, 0, 0))
    for a, b in ((-0.022, -0.006), (0.006, 0.022)):
        bar(g.mat("lemez"), P, a, -y - 0.3, b, hh + 0.05, -0.030, -0.006, lambda p: zinc(p, 0.45, 2.0, 0.9), 0.0, 1.0)
    bar(g, P, -0.024, -y - 0.3, 0.024, hh + 0.05, -0.034, -0.028, lambda p: zinc(p, 0.45, 2.0, 0.8), 0.0, 1.0)
    r = 0.030
    out = [(sx * (hw - r) + r * math.cos(t), sy * (hh - r) + r * math.sin(t)) for sx, sy, t0 in ((1, -1, -math.pi / 2), (1, 1, 0.0), (-1, 1, math.pi / 2), (-1, -1, math.pi)) for t in np.linspace(t0, t0 + math.pi / 2, 5)]
    white = lambda p: worn(mul(S(0.88, 0.88, 0.85), 0.95 + 0.08 * fbm(p, 6)), 0.18)
    blue = lambda p: worn(mul(S(0.055, 0.16, 0.40), 0.95 + 0.08 * fbm(p, 6)), 0.18)
    fret(g, P, out, -0.006, 0.0, white, mat="painted_steel")
    for side in (1, -1):                          # painted on both sides, so one can read it from up the road and from down
        Q = P if side > 0 else Plane(P(0, 0, -0.006), -P.x)
        flat = lambda pts, c, d=0.0012: face(g.mat("painted_steel"), Q, [(a, b, d) for a, b in pts], (0, 0, 1), c)
        flat(rect(-hw + 0.012, 0.070, hw - 0.012, hh - 0.012), blue)
        flat(rect(-0.115, -0.150, 0.115, 0.030), blue)
        for i in range(4):
            flat(rect(-0.100 + i * 0.051, -0.045, -0.060 + i * 0.051, 0.012), white, 0.0024)
        flat(rect(-0.100, -0.118, 0.100, -0.108), white, 0.0024)
        for a in (-0.065, 0.065):
            for q, c in ((0.030, white), (0.022, blue)):
                flat([(a + q * math.cos(t), -0.150 + q * math.sin(t)) for t in np.linspace(0, TAU, 16, endpoint=False)], c, 0.0030 + 0.0010 * (q < 0.03))


def szelkut_all():
    return szelkut() + [fej(), kerek()]
