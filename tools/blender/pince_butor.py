"""What stands in the old cellar: casks and the beams they lie on, a bin of potatoes, sacks, the shelf of
preserves, and the spring that comes out of a stone snail. See pince.py."""
import math

import numpy as np

from epulet import circle, grow
from hegy import cask
from shapes import S, TAU, Geo, board, box, build, fbm, lathe, lay, loft, mesh2d, mix, mul, rod, rot, rrect, screw, smooth, spline, tube, unit
from shed import iron, wood_tone
from things import jar

OLD_OAK = S(0.37, 0.275, 0.185)
DEAL = S(0.47, 0.375, 0.26)
KO = S(0.60, 0.555, 0.475)
CASK_H, CASK_R0, CASK_R1, CASK_Y = 1.08, 0.350, 0.438, 0.60


# ------------------------------------------------------------------ casks

def hordo(name, seed, tone, tap=False):
    """A big cask on its side round the origin, its axis along x, the head one sees towards +x."""
    g = Geo()
    cask(g, CASK_H, CASK_R0, CASK_R1, seed, 20, tone)
    g.move(rot((0, 0, 1), -math.pi / 2), (-CASK_H / 2, 0, 0), 0)
    # mould and dust: grey on top, dark where it drinks from the floor's damp
    g.paint(lambda p, c: mix(mix(c[:3], S(0.42, 0.40, 0.36), 0.38 * smooth(0.15, 0.42, p[1]) * smooth(-0.35, 0.35, fbm(p, 5.0, seed))), mul(c[:3], 0.55), smooth(-0.22, -0.42, p[1])))
    # the bung, in a rag
    lathe(g.mat("canvas"), [(0.050, 0.0), (0.046, 0.012), (0.036, 0.016), (0.0, 0.016)], 12, S(0.50, 0.45, 0.36), (0, CASK_R1 - 0.003, 0), rmod=lambda t, k: 0.006 * math.sin(t * 5 + seed), close=False)
    lathe(g.mat("beam"), [(0.030, 0.0), (0.028, 0.040), (0.022, 0.047), (0.0, 0.048)], 12, S(0.42, 0.31, 0.20), (0, CASK_R1 + 0.006, 0), close=False)
    if tap:
        P = np.array([CASK_H / 2 - 0.036, -CASK_R0 + 0.085, 0.0])
        rod(g.mat("beam"), P, P + (0.15, 0, 0), 0.021, 0.015, 12, S(0.45, 0.33, 0.21))
        rod(g, P + (0.105, 0.026, 0), P + (0.105, -0.055, 0), 0.0125, 0.0105, 10, S(0.43, 0.31, 0.20))
        rod(g, P + (0.105, 0.024, 0), P + (0.105, 0.078, 0), 0.0090, 0.0080, 9, S(0.39, 0.28, 0.18))
        rod(g, P + (0.105, 0.078, -0.036), P + (0.105, 0.078, 0.036), 0.0090, None, 9, S(0.39, 0.28, 0.18))
        # what ran down from it
        g.paint(lambda p, c: mix(c[:3], S(0.13, 0.035, 0.045), 0.7 * smooth(0.085, 0.02, abs(p[2] + 0.01 * math.sin(p[1] * 40))) * smooth(P[1], P[1] - 0.05, p[1])) if p[0] > CASK_H / 2 - 0.05 and p[1] < P[1] else c[:3])
    return build(name, g, 45.0)


def bak():
    """The beams a cask lies on: hollowed to its belly, on two sleepers."""
    g = Geo()
    foot, high, half = 0.085, 0.315, 0.485
    for x in (-0.30, 0.30):
        t = x / CASK_H + 0.5
        rr = CASK_R0 + (CASK_R1 - CASK_R0) * math.sin(math.pi * (0.02 + 0.96 * t)) ** 0.85 + 0.0065
        top = []
        for z in np.linspace(-half, half, 27):
            h = CASK_Y - math.sqrt(max(1e-6, rr * rr - z * z)) if abs(z) < rr else high
            top.append((z, min(h, high)))
        out = [(-half, foot)] + top + [(half, foot)]
        tone = lambda p, s=x: mul(wood_tone(mul(OLD_OAK, 0.82), 3 + s, 0.0)(0.5, 0.0, p), 0.9 + 0.25 * fbm(p, 7, 2))
        a, b = ([g.mat("beam").vert((x + sx * 0.062, h, z), tone((x + sx * 0.062, h, z))) for z, h in out] for sx in (-1, 1))
        a2, b2 = ([g.vert((x + sx * 0.054, h - (0.008 if 0 < i < len(out) - 1 else 0), z), tone((x + sx * 0.054, h, z))) for i, (z, h) in enumerate(out)] for sx in (-1, 1))
        k = len(out)
        for row, d in ((a, -1), (b, 1)):
            s0 = len(g.f)
            for i in range(1, k - 2):
                lo0, lo1 = (np.array(g.v[row[j]]) for j in (i, i + 1))
                f0, f1 = (g.vert((v[0], foot, v[2]), mul(tone((v[0], foot, v[2])), 0.7)) for v in (lo0, lo1))
                g.face((row[i], row[i + 1], f1, f0), [(lo0[2], lo0[1]), (lo1[2], lo1[1]), (lo1[2], foot), (lo0[2], foot)])
            g.turn(s0, (d, 0, 0))
        s0 = len(g.f)
        for i in range(k - 1):
            g.face((a[i], a[i + 1], b[i + 1], b[i]), [(out[i][0], 0), (out[i + 1][0], 0), (out[i + 1][0], 0.12), (out[i][0], 0.12)])
        g.turn(s0, lambda m: (0, 1, 0) if abs(m[2]) < half - 0.001 else (0, 0, m[2]))
        # wedges
        for s in (-1, 1):
            box(g, (x, high + 0.012, s * 0.335), (0.075, 0.050, 0.10), 0.004, rot((1, 0, 0), s * 0.55), mul(OLD_OAK, 1.15))
    for z in (-0.36, 0.36):
        board(g, (-0.46, foot / 2, z), (0.46, foot / 2, z), 0.13, foot, (0, 0, 1), wood_tone(mul(OLD_OAK, 0.7), 12 + z, 0.0), 0.005, 2, 0.002, 12.0 + z)
    return build("pince_bak", g, 38.0)


# ------------------------------------------------------------------ potatoes

def spud(g, at, R, seed, M=None):
    """One potato, still with the field on it."""
    rnd = np.random.default_rng(int(seed * 101) % 100000)
    M = rot(unit(rnd.normal(size=3)), rnd.uniform(0, 3.1)) if M is None else M
    base = mix(S(0.60, 0.50, 0.35), S(0.50, 0.40, 0.27), rnd.random())
    k = rnd.uniform(1.05, 1.45)
    prof = [(R * math.sin(t) ** 0.80, -k * R * math.cos(t)) for t in (0.0, 0.30, 0.80, 1.32, 1.84, 2.36, 2.84, math.pi)]
    prof[0], prof[-1] = (0.0, prof[0][1]), (0.0, prof[-1][1])

    def col(t, j, p):
        q = (p[0] + seed, p[1], p[2])
        c = mul(base, 0.92 + 0.18 * fbm(q, 14, seed))
        c = mix(c, S(0.25, 0.185, 0.125), 0.75 * smooth(0.05, 0.45, fbm(q, 24, seed + 3)))
        return mul(c, 0.72 + 0.28 * smooth(-0.6 * R, 0.5 * R, (M @ np.asarray(p, float))[1]))
    lathe(g.mat("clay"), prof, 9, col, at, M, rmod=lambda t, j: 0.0 if j in (0, 7) else R * 0.09 * math.sin(2 * t + seed + 0.4 * j) + R * 0.05 * math.sin(3 * t + j + seed), close=False)


def krumpli():
    """A slatted bin of potatoes, its front towards +z."""
    g = Geo()
    W, D, H = 1.60, 1.08, 0.72
    rnd = np.random.default_rng(12)
    for sx in (-1, 1):
        for sz, h in ((-1, H + 0.10), (1, H)):
            board(g.mat("beam"), (sx * (W / 2 - 0.030), 0.0, sz * (D / 2 - 0.030)), (sx * (W / 2 - 0.030), h, sz * (D / 2 - 0.030)), 0.058, 0.052, (1, 0, 0), wood_tone(mul(DEAL, 0.80), 5 + sx + 3 * sz, 0.0), 0.004, 1, 0.0, 5.0 + sx + 3 * sz)
    nails = []
    for i in range(4):
        y = 0.105 + i * 0.158
        for z, s in ((D / 2 + 0.0105, 1), (-D / 2 - 0.0105, -1)):
            board(g.mat("beam"), (-W / 2 - rnd.uniform(0.0, 0.015), y, z), (W / 2 + rnd.uniform(0.0, 0.015), y + rnd.uniform(-0.006, 0.006), z), 0.108, 0.021, (0, 1, 0), wood_tone(mul(DEAL, rnd.uniform(0.85, 1.08)), 20 + i + 7 * s, 0.0), 0.003, 3, 0.003, 20.0 + i + 7 * s)
            if s > 0:
                nails += [(sx * (W / 2 - 0.030), y + d, z + 0.0105) for sx in (-1, 1) for d in (-0.024, 0.026)]
        for s in (-1, 1):
            board(g.mat("beam"), (s * (W / 2 + 0.0105), y, -D / 2), (s * (W / 2 + 0.0105), y + rnd.uniform(-0.005, 0.005), D / 2), 0.108, 0.021, (0, 1, 0), wood_tone(mul(DEAL, rnd.uniform(0.85, 1.08)), 40 + i + 7 * s, 0.0), 0.003, 2, 0.002, 40.0 + i + 7 * s)
    for p in nails:
        screw(g.mat("iron"), p, (0, 0, 1), 0.0048, S(0.17, 0.14, 0.12))
    # the dark in the middle of the heap, then the potatoes one sees
    heap = lambda x, z: 0.50 + 0.10 * (1 - (x / (W / 2)) ** 2) * (1 - (z / (D / 2)) ** 2) + 0.035 * fbm((x, 0, z), 2.6, 5)
    s0 = len(g.v)
    box(g.mat("clay"), (0, 0.26, 0), (W - 0.24, 0.42, D - 0.24), 0.06, None, S(0.085, 0.062, 0.042))
    n = 0
    for iz in range(8):
        for ix in range(13):
            R = rnd.uniform(0.037, 0.055)
            x = -W / 2 + 0.115 + (ix + 0.5 * (iz % 2)) * (W - 0.23) / 12.5 + rnd.uniform(-0.02, 0.02)
            z = -D / 2 + 0.105 + iz * (D - 0.21) / 7 + rnd.uniform(-0.02, 0.02)
            if abs(x) < W / 2 - 0.05:
                n += 1
                spud(g, (x, heap(x, z) - 0.012 + rnd.uniform(-0.012, 0.014), z), R, 100 + n)
    for iy in range(4):
        for ix in range(12):
            n += 1
            spud(g, (-W / 2 + 0.12 + (ix + 0.5 * (iy % 2)) * (W - 0.24) / 11.5 + rnd.uniform(-0.02, 0.02), 0.075 + iy * 0.118, D / 2 - 0.075 + rnd.uniform(-0.01, 0.01)), rnd.uniform(0.040, 0.055), 300 + n)
        for s in (-1, 1):
            for iz in range(6):
                n += 1
                spud(g, (s * (W / 2 - 0.075), 0.08 + iy * 0.118, -D / 2 + 0.20 + iz * 0.135 + rnd.uniform(-0.02, 0.02)), rnd.uniform(0.040, 0.052), 500 + n)
    # some have started for the light
    for i in range(16):
        x, z = rnd.uniform(-0.62, 0.62), rnd.uniform(-0.36, 0.40)
        y = heap(x, z) + 0.018
        a = rnd.uniform(0, TAU)
        l = rnd.uniform(0.035, 0.085)
        tube(g.mat("clay"), [(x, y, z), (x + math.cos(a) * l * 0.35, y + l * 0.45, z + math.sin(a) * l * 0.35), (x + math.cos(a) * l * 0.45, y + l, z + math.sin(a) * l * 0.45)], [0.0036, 0.0030, 0.0020], 5, lambda j, k, p: mix(S(0.80, 0.74, 0.62), S(0.55, 0.36, 0.46), 0.5 * j))
    return build("pince_krumpli", g, 44.0)


def _jute(p, seed, foot=0.0):
    c = mul(S(0.93, 0.88, 0.78), 0.90 + 0.22 * fbm(p, 5.0, seed))
    c = mix(c, S(0.52, 0.45, 0.36), 0.75 * smooth(0.20, 0.0, p[1] - foot + 0.05 * fbm(p, 4.0, seed + 2)))
    return mix(c, S(0.58, 0.51, 0.41), 0.45 * smooth(0.1, 0.5, fbm(p, 3.0, seed + 5)))


def zsakok():
    """Two jute sacks of potatoes: one tied, one with its mouth rolled down."""
    out = []
    g = Geo()
    prof = [(0.0, 0.0), (0.12, 0.0), (0.185, 0.004), (0.226, 0.026), (0.246, 0.070), (0.256, 0.13), (0.262, 0.20), (0.260, 0.27), (0.252, 0.34), (0.236, 0.41), (0.208, 0.48), (0.165, 0.54), (0.112, 0.585),
            (0.066, 0.615), (0.047, 0.640), (0.045, 0.655), (0.062, 0.685), (0.092, 0.730), (0.108, 0.770), (0.100, 0.772), (0.055, 0.700), (0.0, 0.680)]

    def lumps(t, k, seed, prof=prof, neck=0.52):
        if k == 0:
            return 0.0
        r, y = prof[k]
        p = (math.cos(t) * r, y, math.sin(t) * r)
        a = 0.021 * max(-0.25, fbm(p, 8.5, seed)) * smooth(0.0, 0.07, y) * smooth(neck + 0.06, neck - 0.08, y)
        fold = smooth(neck - 0.12, neck + 0.06, y) * min(0.018, r * 0.22)
        return a + fold * math.sin(9 * t + 2.0 * math.sin(2 * t + seed)) * (0.6 + 0.4 * math.sin(4 * t + seed))
    lathe(g.mat("burlap"), prof, 56, lambda t, k, p: mul(_jute(p, 3.0), 0.72 if k > 19 else 1.0), rmod=lambda t, k: lumps(t, k, 3.0), close=False)
    for d, w in ((0.0, 0.0), (0.007, 1.2)):
        tube(g.mat("canvas"), [(math.cos(a) * 0.052, 0.644 + d + 0.003 * math.sin(3 * a + w), math.sin(a) * 0.052) for a in np.linspace(0, TAU, 18, endpoint=False)], 0.0042, 6, S(0.62, 0.52, 0.36), closed=True)
    tube(g, spline([(0.052, 0.646, 0.010), (0.085, 0.640, 0.030), (0.100, 0.585, 0.050), (0.112, 0.560, 0.046)], 12), 0.0036, 6, S(0.62, 0.52, 0.36))
    g.v = [(x + 0.055 * (y / 0.7) ** 2, y - 0.018 * smooth(0.1, 0.6, y) * (z / 0.25), z) for x, y, z in g.v]
    out.append(build("pince_zsak1", g, 70.0))

    g = Geo()
    prof = [(0.0, 0.0), (0.12, 0.0), (0.190, 0.004), (0.232, 0.026), (0.250, 0.070), (0.258, 0.13), (0.262, 0.20), (0.258, 0.27), (0.252, 0.33), (0.248, 0.40)]
    lathe(g.mat("burlap"), prof, 56, lambda t, k, p: _jute(p, 8.0), rmod=lambda t, k: lumps(t, k, 8.0, prof, 0.9) if k < 9 else 0.0, close=False)
    # its mouth, rolled outwards: a ring of its own, hollow side to the sack
    wave = lambda t, k: 0.006 * math.sin(7 * t + 0.6) + 0.004 * math.sin(13 * t) + (0.006 * math.sin(5 * t + 2.0) if 4 < k < 8 else 0.0)
    lathe(g, [(0.226, 0.300), (0.232, 0.385), (0.240, 0.422), (0.256, 0.437), (0.276, 0.428), (0.287, 0.402), (0.288, 0.366), (0.282, 0.338), (0.272, 0.334), (0.262, 0.350), (0.250, 0.360), (0.240, 0.300)], 56,
          lambda t, k, p: mul(_jute(p, 8.0), 0.62 if k < 2 else (0.95 if k < 8 else 0.55)), rmod=wave)
    lathe(g.mat("clay"), [(0.234, 0.315), (0.16, 0.345), (0.0, 0.365)], 20, S(0.085, 0.062, 0.042), close=False)
    rnd = np.random.default_rng(5)
    for i in range(34):
        d = 0.176 * math.sqrt((i + 0.5) / 34)
        a = i * 2.39996
        spud(g, (math.cos(a) * d, 0.380 + 0.048 * (1 - (d / 0.18) ** 2) + rnd.uniform(-0.008, 0.012), math.sin(a) * d), rnd.uniform(0.036, 0.050), 700 + i)
    out.append(build("pince_zsak2", g, 60.0))
    return out


# ------------------------------------------------------------------ the shelf of preserves

KINDS = [   # the fruit, what it swims in, how big the pieces are
    (S(0.20, 0.05, 0.10), S(0.26, 0.07, 0.10), 44), (S(0.82, 0.45, 0.13), S(0.72, 0.40, 0.14), 36), (S(0.36, 0.41, 0.14), S(0.52, 0.52, 0.30), 30), (S(0.56, 0.10, 0.05), S(0.50, 0.09, 0.045), 10),
    (S(0.30, 0.03, 0.05), S(0.38, 0.06, 0.07), 60), (S(0.78, 0.68, 0.42), S(0.70, 0.60, 0.38), 34), (S(0.70, 0.27, 0.09), S(0.58, 0.20, 0.07), 42)]
CAPS = [(S(0.40, 0.19, 0.16), S(0.60, 0.55, 0.45)), (S(0.26, 0.31, 0.37), S(0.59, 0.56, 0.48)), (S(0.34, 0.36, 0.25), S(0.57, 0.53, 0.42)), (S(0.50, 0.44, 0.33), S(0.56, 0.50, 0.39))]


def preserve(g, glass, at, r, h, seed):
    rnd = np.random.default_rng(seed)
    fruit, syrup, big = KINDS[rnd.integers(len(KINDS))]
    full = rnd.uniform(0.84, 0.95)

    def fill(q, R, H):
        ys = np.linspace(0.006, H * full, 9)
        prof = [(0.0, 0.004), (R * 0.95, 0.004)] + [(R, y) for y in ys] + [(R * 0.95, H * full + 0.002), (0.0, H * full + 0.002)]

        def col(t, k, p):
            v = fbm((p[0] + seed, p[1], p[2]), big, seed)
            c = mix(syrup, fruit, smooth(-0.15, 0.20, v))
            c = mix(c, mul(fruit, 1.5), 0.5 * smooth(0.30, 0.55, v))
            return mul(c, (0.62 + 0.38 * smooth(0.0, 0.5, p[1] / H)) * (0.8 if k > 10 else 1.0))
        lathe(q.mat("glaze"), prof, 20, col, close=False)
    style = rnd.random()
    jar(g, glass, at, r, h, fill, lid=mix(S(0.42, 0.33, 0.24), S(0.55, 0.52, 0.44), rnd.random()) if style > 0.45 else None, tint=(0.42, 0.46, 0.40, 0.13), cloth=CAPS[rnd.integers(len(CAPS))] if style <= 0.45 else None)
    if rnd.random() < 0.6:
        # a paper label with a year on it that nobody can read any more
        y0, y1, a0 = h * 0.26, h * 0.56, math.pi / 2 + rnd.uniform(-0.5, 0.5)
        s0 = len(g.f)
        rows = [[(at[0] + math.cos(a) * (r + 0.0012), at[1] + y, at[2] + math.sin(a) * (r + 0.0012)) for a in np.linspace(a0 - 0.62, a0 + 0.62, 7)] for y in (y0, y1)]
        loft(g.mat("card"), rows, lambda p, i, k: mul(S(0.80, 0.71, 0.53), 0.86 + 0.24 * fbm(p, 40, seed)), closed=False)
        g.turn(s0, (math.cos(a0), 0, math.sin(a0)))
        for y, w in ((0.68, 0.40), (0.42, 0.28)):
            tube(g.mat("canvas"), [(at[0] + math.cos(a) * (r + 0.0016), at[1] + y0 + (y1 - y0) * y + 0.0012 * math.sin(a * 60), at[2] + math.sin(a) * (r + 0.0016)) for a in np.linspace(a0 - w, a0 + w, 11)], 0.0008, 3, S(0.16, 0.13, 0.17))


def polc():
    """The shelf: 2.8 m of boards on ledges, its front towards +z, and what is left of forty summers."""
    g, glass = Geo(), Geo()
    L, D = 2.80, 0.36
    ys = (0.34, 0.78, 1.22, 1.64)
    rnd = np.random.default_rng(3)
    for x in (-L / 2 + 0.035, 0.0, L / 2 - 0.035):
        for z in (-D / 2 + 0.026, D / 2 - 0.026):
            board(g.mat("beam"), (x, 0, z), (x + rnd.uniform(-0.006, 0.006), 1.80 + rnd.uniform(-0.02, 0.02), z), 0.054, 0.046, (1, 0, 0), wood_tone(mul(DEAL, 0.74), 3 + x + z, 0.0), 0.004, 3, 0.002, 3.0 + x * 2 + z)
        for y in ys:
            board(g, (x + 0.036, y - 0.044, -D / 2 + 0.004), (x + 0.036, y - 0.044, D / 2 - 0.004), 0.050, 0.022, (0, 1, 0), wood_tone(mul(DEAL, 0.70), 9 + y, None), 0.003, 1, 0.0, 9.0 + y + x)
    sag = lambda x, y: -0.010 * (1 - (abs(x) / (L / 2) * 2 - 1) ** 2) * (1.0 if y > 0.5 else 0.6)
    for i, y in enumerate(ys):
        for j, z in enumerate((-0.092, 0.092)):
            s0 = len(g.v)
            board(g.mat("beam"), (-L / 2 - rnd.uniform(0.01, 0.04), y - 0.009, z), (L / 2 + rnd.uniform(0.01, 0.04), y - 0.009, z), 0.176, 0.021, (0, 0, 1), wood_tone(mul(DEAL, rnd.uniform(0.82, 1.02)), 30 + 3 * i + j, None), 0.003, 9, 0.0, 30.0 + 3 * i + j)
            g.v[s0:] = [(p[0], p[1] + sag(p[0], y), p[2]) for p in g.v[s0:]]
    # a brace across the back
    board(g, (-L / 2 + 0.06, 0.16, -D / 2 - 0.004), (L / 2 - 0.06, 1.74, -D / 2 - 0.004), 0.075, 0.018, (0, 1, 0), wood_tone(mul(DEAL, 0.72), 71, None), 0.003, 3, 0.0, 71.0)
    seed = 10
    for i, y in enumerate(ys):
        for row, z in ((0, 0.070), (1, -0.060)):
            x = -L / 2 + 0.13 + 0.05 * row
            while x < L / 2 - 0.10:
                seed += 1
                r = rnd.uniform(0.040, 0.055)
                if abs(x) > r + 0.035 and rnd.random() < (0.64, 0.30)[row] * (1.0, 1.0, 1.05, 0.7)[i]:
                    preserve(g, glass, (x, y + 0.002 + sag(x, y), z + rnd.uniform(-0.012, 0.012)), r, rnd.uniform(0.125, 0.185), seed)
                x += 2 * r + rnd.uniform(0.008, 0.05)
    # two empty ones on the floor under it, on their sides
    M = rot((0, 1, 0), 0.7) @ rot((0, 0, 1), math.pi / 2)
    for x, z in ((-0.62, 0.02), (-0.47, 0.09)):
        prof = [(0.0, 0.001), (0.044, 0.0), (0.048, 0.004), (0.048, 0.12), (0.043, 0.134), (0.041, 0.140), (0.041, 0.150)]
        lathe(glass.mat("jar"), prof, 20, (0.46, 0.50, 0.44, 0.15), (x, 0.052, z), M, close=False)
    return [build("pince_polc", g, 46.0), build("pince_polc_uveg", glass, 60.0)]


# ------------------------------------------------------------------ the spring

LIP = (0.214, 0.905, 0.150)                      # where the water leaves the stone snail (the game hangs its stream there)


def _ko(p, seed=0.0, k=1.0):
    c = mul(KO, k * (0.88 + 0.20 * fbm(p, 4.0, seed) + 0.10 * fbm(p, 17.0, seed + 1)))
    c = mix(c, mul(c, 0.55), smooth(0.30, 0.0, p[1] + 0.12 * fbm(p, 3.0, 7.0)))
    return mix(c, S(0.215, 0.285, 0.115), 0.62 * smooth(0.00, 0.42, fbm(p, 3.1, seed + 9)) * smooth(1.25, 0.25, p[1]))


def _even(poly, step):
    """The closed outline with a point at least every `step`."""
    out = []
    for i in range(len(poly)):
        a, b = np.asarray(poly[i], float), np.asarray(poly[(i + 1) % len(poly)], float)
        n = max(1, int(math.ceil(np.linalg.norm(b - a) / step)))
        out += [tuple(a + (b - a) * k / n) for k in range(n)]
    return out


def forras():
    """The spring: out of the mouth of a snail cut in a slab on the wall, into a trough hewn from one stone.
    Its back is the wall at z = 0; it looks towards +z."""
    g = Geo()
    # the slab
    w, spring, top = 0.52, 1.18, 1.52
    out = [(-w, -0.05), (w, -0.05), (w, spring)] + [(w * math.cos(t), spring + (top - spring) * math.sin(t)) for t in np.linspace(0, math.pi, 17)[1:-1]] + [(-w, spring)]
    out = _even(out, 0.075)
    rough = lambda p, s: 0.0045 * fbm(p, 7.0, s) + 0.0025 * fbm(p, 22.0, s + 1)
    f = 0.095
    loops = []
    for d, z in ((0.0, -0.02), (0.0, f - 0.018), (-0.006, f - 0.005), (-0.018, f)):
        loops.append([(x + 0.006 * fbm((x, y, z), 6, 3), y + 0.004 * fbm((x, y, z), 6, 8), z) for x, y in (grow(out, d) if d else out)])
    s0 = len(g.f)
    loft(g.mat("ko"), loops, lambda p, i, k: _ko(p, 2.0))
    g.turn(s0, lambda m: (m[0], m[1] - 0.7, 0.15))
    s0 = len(g.f)
    inner = grow(out, -0.018)
    pts = [(x, y) for x in np.arange(-0.48, 0.49, 0.045) for y in np.arange(0.0, 1.50, 0.045)]
    m = mesh2d(inner, (), pts)
    panel = lambda x, y: -0.014 * smooth(0.030, 0.062, min(0.40 - abs(x), y - 0.52, 1.385 - math.hypot(x * 0.55, max(0.0, y - 1.05)) - 0.0 if y < 1.05 else 0.36 - (y - 1.05) * 1.0 - 0.25 * (x / 0.4) ** 2 * 0.36 + 0.0))
    streak = lambda x, y: math.exp(-((x - LIP[0] + 0.02 * math.sin(y * 9)) / 0.055) ** 2) * smooth(LIP[1] + 0.03, LIP[1] - 0.08, y)
    lay(g, m, lambda x, y: (x, y, f + rough((x, y, 0), 4.0) + panel(x, y)), lambda p, x, y: mix(mul(_ko((x, y, f), 2.0), 1.0 + 9.0 * panel(x, y)), S(0.62, 0.56, 0.43), 0.65 * streak(x, y)))
    g.turn(s0, (0, 0, 1))
    # the snail: its whorls wind in from the mouth, down on the right, over the top
    C = np.array([-0.010, 1.045])
    R0, a0, turns, shrink = 0.238, -0.42, 2.55, 2.12
    n = 84
    P, rx, ry = [], [], []
    for i in range(n):
        a = a0 + TAU * turns * (i / (n - 1)) ** 0.92
        r = R0 * shrink ** (-(a - a0) / TAU)
        rib = 1.0 + 0.030 * math.sin(a * 17.0) * smooth(0.0, 0.4, i / n * 6)
        flare = 1.0 + 0.16 * smooth(0.22, 0.0, a - a0)
        P.append((C[0] + r * math.cos(a), C[1] + r * math.sin(a), f + 0.24 * r))
        rx.append(0.475 * r * rib * flare)
        ry.append(0.40 * r * rib * flare)
    tube(g, P[::-1], rx[::-1], 14, lambda i, k, p: mix(mul(_ko(p, 5.0), 0.74 + 0.36 * smooth(f - 0.01, f + 0.11, p[2])), S(0.66, 0.60, 0.46), 0.5 * streak(p[0], p[1] - 0.10)), caps=None, ry=ry[::-1], up=(0, 0, 1))
    # its mouth: a dark hollow a little way in
    d = unit(np.array(P[0]) - np.array(P[1]))
    side = unit(np.cross((0, 0, 1), d))
    ring = lambda k, e: [tuple(np.array(P[0]) + d * e + side * math.cos(t) * rx[0] * k + np.array((0, 0, 1)) * math.sin(t) * ry[0] * k) for t in np.linspace(0, TAU, 14, endpoint=False)]
    s0 = len(g.f)
    loft(g, [ring(1.0, 0.0), ring(0.93, 0.004), ring(0.74, 0.002), ring(0.66, -0.030), ring(0.50, -0.075)], lambda p, i, k: mul(_ko(p, 5.0), (1.0, 1.0, 0.75, 0.22, 0.06)[i]), caps=(False, True))
    g.turn(s0, lambda m, q=np.array(P[0]): d if np.linalg.norm(np.cross(m - q, d)) > rx[0] * 0.76 or (m - q) @ d < -0.05 else -(m - q) + d * ((m - q) @ d) + d * 0.05)
    # the trough
    cz = f + 0.355
    steps = [(1.44, 0.63, -0.03, 0.06), (1.48, 0.665, 0.10, 0.07), (1.505, 0.685, 0.30, 0.07), (1.52, 0.70, 0.50, 0.07), (1.52, 0.70, 0.553, 0.07), (1.500, 0.68, 0.572, 0.06), (1.300, 0.485, 0.574, 0.05), (1.275, 0.460, 0.558, 0.05), (1.235, 0.425, 0.36, 0.06), (1.180, 0.380, 0.17, 0.07), (1.05, 0.26, 0.145, 0.05)]
    base = _even(rrect(0, 0, 1.52, 0.70, 0.07, 5), 0.042)
    loops = []
    for wx, wz, y, _r in steps:
        l = []
        for x, z in base:
            p = np.array((x * wx / 1.52, y, cz + z * wz / 0.70))
            e = rough(p, 11.0) * (1.6 if y > 0.0 else 0.0)
            q = np.array((x, z)) / max(1e-6, math.hypot(x, z))
            p += (q[0] * e, 0.6 * e, q[1] * e)
            # where it runs over
            if y > 0.52:
                p[1] -= 0.034 * math.exp(-((x - 0.52) / 0.085) ** 2) * smooth(0.10, 0.22, z)
            l.append(tuple(p))
        loops.append(l)
    s0 = len(g.f)
    over = lambda p: math.exp(-((p[0] - 0.52) / 0.075) ** 2) * smooth(cz + 0.27, cz + 0.33, p[2]) * smooth(0.60, 0.45, p[1])
    loft(g, loops, lambda p, i, k: mix(mul(_ko(p, 12.0), 1.0 if i < 7 else (0.80, 0.55, 0.36, 0.30)[min(3, i - 7)]), S(0.13, 0.18, 0.075), 0.7 * over(p) + (0.45 * smooth(0.47, 0.545, p[1]) * smooth(-0.2, 0.4, fbm(p, 9, 2)) if i > 6 else 0.0)), caps=(False, True))
    g.turn(s0, lambda m: (m[0], 0.0, (m[2] - cz) * 2.0) if m[1] < 0.56 and (abs(m[0]) > 0.69 or abs(m[2] - cz) > 0.29) else ((0, 1, 0) if m[1] > 0.555 or m[1] < 0.165 else (-m[0] if abs(m[0]) > 0.585 else 0.0, 0.05, -(m[2] - cz) * 2.0 if abs(m[2] - cz) > 0.17 else 0.0)))
    # flags round its foot
    rnd = np.random.default_rng(4)
    for x0, x1, z0, z1 in ((-1.05, -0.32, 0.02, 1.16), (-0.31, 0.46, 0.02, 1.21), (0.47, 1.10, 0.02, 1.13)):
        s0 = len(g.v)
        box(g, ((x0 + x1) / 2, -0.020, (z0 + z1) / 2), (x1 - x0, 0.085, z1 - z0), 0.012, None, lambda l, p: _ko((p[0], p[1] + 0.12, p[2]), 21.0, 0.86))
        dy = rnd.uniform(-0.006, 0.004)
        g.v[s0:] = [(p[0], p[1] + dy + 0.006 * fbm(p, 3.0, 2.0), p[2]) for p in g.v[s0:]]
    return build("pince_forras", g, 50.0)


def racs():
    """The drain the overflow runs to: an iron grid in a stone frame, level with the floor."""
    g = Geo()
    s0 = len(g.f)
    loops = [_even(rrect(0, 0, w, w, r, 3), 0.08) for w, r in ((0.50, 0.03), (0.49, 0.03), (0.37, 0.012), (0.36, 0.010))]
    n = min(len(l) for l in loops)
    square = lambda w: [(w / 2 * a, w / 2 * b) for a, b in _even([(-1, -1), (1, -1), (1, 1), (-1, 1)], 0.25)]
    loft(g.mat("ko"), [[(x, y, z) for x, z in square(w)] for w, y in ((0.52, -0.05), (0.50, 0.012), (0.375, 0.012), (0.36, 0.0), (0.355, -0.09))], lambda p, i, k: _ko((p[0], p[1] + 0.05, p[2]), 31.0, 0.8 if i < 4 else 0.15))
    g.turn(s0, lambda m: (0, 1, 0) if m[1] > 0.004 else (m[0], 0, m[2]) if max(abs(m[0]), abs(m[2])) > 0.2 else (-m[0], 0, -m[2]))
    s0 = len(g.f)
    q = [g.vert((x, -0.085, z), S(0.012, 0.012, 0.010)) for x, z in ((-0.18, -0.18), (0.18, -0.18), (0.18, 0.18), (-0.18, 0.18))]
    g.face(q)
    g.turn(s0, (0, 1, 0))
    for i in range(8):
        z = -0.145 + i * 0.0415
        box(g.mat("iron"), (0, -0.002, z), (0.365, 0.013, 0.015), 0.002, None, lambda l, p: iron(p, 3))
    for x in (-0.12, 0.12):
        box(g, (x, -0.009, 0), (0.020, 0.010, 0.34), 0.002, None, lambda l, p: iron(p, 5))
    return build("pince_racs", g, 42.0)


ALL = {
    "pince_hordo1": lambda: hordo("pince_hordo1", 4, OLD_OAK),
    "pince_hordo2": lambda: hordo("pince_hordo2", 9, mul(OLD_OAK, 0.80)),
    "pince_hordo3": lambda: hordo("pince_hordo3", 15, mix(OLD_OAK, S(0.42, 0.36, 0.28), 0.5), True),
    "pince_bak": bak, "pince_krumpli": krumpli, "pince_zsak": zsakok, "pince_polc": polc, "pince_forras": forras, "pince_racs": racs}
