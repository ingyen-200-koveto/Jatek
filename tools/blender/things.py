"""Small things for the caravan, the bus and the garden: a snail's shell, mugs, jars, books, a
notebook, pots and pans, cupboard doors. x right, y up, z towards you; see shapes.py."""
import math
import random

import numpy as np

from shapes import S, TAU, Geo, board, box, fbm, lathe, loft, mix, mul, rod, rot, screw, smooth, spline, tube, turned, unit, worn

BRASS = S(0.74, 0.57, 0.28)
FACE_Z = np.array([[1, 0, 0], [0, 0, 1], [0, 1, 0]], float)          # turns a lathe's y axis towards z


def placed(g, fn, at=(0, 0, 0), M=None, k=1.0):
    """Runs fn(g) and moves what it made."""
    s = len(g.v)
    fn(g)
    g.move((np.eye(3) if M is None else np.asarray(M, float)) * k, at, s)


def ry(a):
    return rot((0, 1, 0), a)


# ------------------------------------------------------------------ a shell

def shell(g, R, at=(0, 0, 0), M=None, base=S(0.80, 0.66, 0.46), band=S(0.45, 0.27, 0.14), turns=4.4, seg=20, step=30, seed=0.0, mat="glaze", bands=((0.35, 0.16), (1.15, 0.13), (2.0, 0.17), (-0.55, 0.12)), lip=True):
    """A Roman snail's shell about R in radius: its axis is y with the tip up, the mouth at the front
    right. bands: (where round the whorl, how wide)."""
    s0 = len(g.v)
    g.mat(mat)
    n = int(turns * step)
    rows, info = [], []
    for i in range(n + 1):
        a = -(n - i) / step * TAU
        k = 2.02 ** (a / TAU)
        rows.append(([], a, k))
    P = []
    for ring, a, k in rows:
        flare = 1.0 + (0.07 * smooth(-0.22, 0.0, a) if lip else 0.0)
        rho, r = R * 0.50 * k, R * 0.485 * k * flare
        yc = R * 0.98 * (1 - k)
        c, s = math.cos(a + 0.7), math.sin(a + 0.7)
        grow = 1 + 0.010 * math.sin(a * 46 + 2 * math.sin(a * 9)) * smooth(-9, -2, a)
        P.append([(c * (rho + r * grow * math.cos(t)), yc + r * grow * 1.02 * math.sin(t) - 0.10 * r * math.cos(t), s * (rho + r * grow * math.cos(t))) for t in np.linspace(0, TAU, seg, endpoint=False)])

    def col(p, i, j):
        t, a = TAU * j / seg, rows[i][1]
        c = mul(base, 0.92 + 0.14 * math.sin(a * 31 + 3 * math.sin(a * 4.3 + seed)) * 0.5 + 0.10 * fbm((a * 0.8, t, seed), 1.6, seed))
        for at_, w in bands:
            d = abs((t - at_ + math.pi) % TAU - math.pi)
            c = mix(c, band, 0.80 * smooth(w * 1.5, w * 0.5, d) * (0.65 + 0.35 * math.sin(a * 17 + seed * 5)))
        c = mix(c, mul(base, 1.18), 0.5 * smooth(-0.16, 0.0, a))                       # the young edge is pale
        return mix(c, mul(band, 0.8), 0.6 * smooth(-18, -26, a))                       # the tip is worn dark
    f0 = len(g.f)
    loft(g, P, col, caps=(True, False))
    mids = [np.mean(q, axis=0) for q in P]
    inside_from = 0.93
    q = [[mids[-1] + (np.asarray(p) - mids[-1]) * inside_from for p in P[-1]]]
    for b in (4, 9, 14):
        q.append([mids[-1 - b] + (np.asarray(p) - mids[-1 - b]) * 0.86 for p in P[-1 - b]])
    f1 = len(g.f)
    loft(g, [P[-1]] + q, lambda p, i, j: (S(0.90, 0.82, 0.68), S(0.86, 0.74, 0.58), S(0.46, 0.34, 0.24), S(0.16, 0.11, 0.08), S(0.05, 0.035, 0.03))[i], caps=(False, True))
    M0 = np.array(mids)
    for f, sgn in ((range(f0, f1), 1), (range(f1, len(g.f)), -1)):
        for i in f:
            v = np.array([g.v[k] for k in g.f[i]])
            m = v.mean(0)
            nn = np.zeros(3)
            for a_, b_ in zip(v, np.roll(v, -1, 0)):
                nn += np.cross(a_ - m, b_ - m)
            j = int(np.argmin(np.linalg.norm(M0 - m, axis=1)))
            if nn @ (m - M0[j]) * sgn < 0:
                g.f[i] = g.f[i][::-1]
                g.uv[i] = g.uv[i][::-1] if g.uv[i] is not None else None
            g.set[i] = True
    low = min(v[1] for v in g.v[s0:])
    g.move(np.eye(3) if M is None else M, at, s0)
    return low


# ------------------------------------------------------------------ crockery

def mug(g, at, r=0.040, h=0.088, col=S(0.74, 0.20, 0.13), rim=S(0.90, 0.87, 0.78), a=0.0, tea=S(0.20, 0.085, 0.03), mat="glaze", dots=None):
    s0 = len(g.v)
    g.mat(mat)
    prof = [(0.0, 0.003), (r * 0.78, 0.002), (r * 0.84, 0.0), (r * 0.90, 0.004), (r * 0.97, h * 0.22), (r, h * 0.6), (r * 1.01, h - 0.005), (r * 1.02, h - 0.001), (r * 0.985, h), (r * 0.95, h - 0.003), (r * 0.93, h * 0.6), (r * 0.88, h * 0.25), (r * 0.5, 0.010), (0.0, 0.009)]
    lathe(g, prof, 28, lambda t, k, p: rim if k in (6, 7, 8) or (k > 8) else (dots(t, p) if dots else col) or col, close=False)
    tube(g, spline([(r * 0.95, h * 0.80, 0), (r * 1.42, h * 0.83, 0), (r * 1.70, h * 0.56, 0), (r * 1.42, h * 0.24, 0), (r * 0.94, h * 0.20, 0)], 16), 0.0062, 8, col, ry=0.0046, up=(0, 0, 1))
    if tea:
        lathe(g, [(0.0, h * 0.80), (r * 0.935, h * 0.80)], 24, tea, close=False)
    g.move(ry(a), at, s0)


def plate(g, at, r=0.10, col=S(0.88, 0.86, 0.79), rim=S(0.20, 0.36, 0.42), M=None, mat="glaze"):
    s0 = len(g.v)
    g.mat(mat)
    lathe(g, [(0.0, 0.003), (r * 0.52, 0.002), (r * 0.56, 0.0), (r * 0.60, 0.003), (r * 0.72, 0.010), (r * 0.99, 0.018), (r, 0.020), (r * 0.985, 0.0215), (r * 0.70, 0.0135), (r * 0.58, 0.0065), (0.0, 0.006)], 36, lambda t, k, p: rim if k in (5, 6, 7) else col, close=False)
    g.move(np.eye(3) if M is None else M, at, s0)


def jar(g, glass, at, r, h, fill=None, lid=S(0.62, 0.12, 0.08), tint=(0.70, 0.80, 0.76, 0.09), cloth=None):
    """A preserving jar; fill(g, r, h) puts something into it (its bottom at the origin)."""
    prof = [(0.0, 0.001), (r - 0.004, 0.0), (r, 0.004), (r, h * 0.80), (r * 0.90, h * 0.89), (r * 0.86, h * 0.93), (r * 0.86, h)]
    lathe(glass.mat("jar"), prof, 24, tint, at, close=False)
    if fill:
        placed(g, lambda q: fill(q, r - 0.005, h * 0.80), at)
    if cloth:                             # a scrap of cloth tied over the lid
        g.mat("vaszon")
        lathe(g, [(0.0, h + 0.006), (r * 0.80, h + 0.005), (r * 0.92, h - 0.002), (r * 1.00, h - 0.012), (r * 1.22, h - 0.030), (r * 1.18, h - 0.032), (r * 0.96, h - 0.014)], 40,
              lambda t, k, p: mul(cloth[int(t / TAU * 20) % 2], 1.0 if k < 4 else 0.88), at, rmod=lambda t, k: (0.0035 * math.sin(t * 10) if k >= 4 else 0.0), close=False)
        g.mat("canvas")
        tube(g, [(at[0] + math.cos(t) * r * 0.955, at[1] + h - 0.010, at[2] + math.sin(t) * r * 0.955) for t in np.linspace(0, TAU, 20, endpoint=False)], 0.0016, 5, S(0.66, 0.52, 0.32), closed=True)
    elif lid:
        g.mat("painted_steel")
        lathe(g, [(0.0, h + 0.004), (r * 0.86, h + 0.004), (r * 0.91, h + 0.001), (r * 0.92, h - 0.014), (r * 0.88, h - 0.015), (r * 0.86, h - 0.002), (0.0, h - 0.002)], 24, worn(lid, 0.35), at, close=False)


def book(g, at, w, h, d, col, M=None, title=S(0.80, 0.66, 0.34)):
    """A bound book standing on its lower edge at the origin, its spine to the front (z), w thick."""
    s0 = len(g.v)
    g.mat("filc")
    for sx in (-1, 1):
        box(g, (sx * (w / 2 - 0.0016), h / 2, -d / 2), (0.0032, h, d), 0.0008, None, col)
    n = 7
    arc = [(-w / 2 + w * i / (n - 1), 0.0055 * math.sin(math.pi * i / (n - 1))) for i in range(n)]
    f0 = len(g.f)
    loft(g, [[(x, 0.0, z) for x, z in arc], [(x, h, z) for x, z in arc]], mul(col, 0.95), closed=False)
    g.turn(f0, (0, 0, 1))
    g.mat("card")
    box(g, (0, h / 2, -d / 2 - 0.001), (w - 0.0064, h - 0.008, d - 0.008), 0.0006, None, S(0.88, 0.82, 0.66))
    g.mat("painted")
    for y in (0.18, 0.80):
        tube(g, [(x * 1.01, h * y, z + 0.0004) for x, z in arc], 0.0016, 4, title, ry=0.0005, up=(0, 0, 1), caps="flat")
    if w > 0.02:
        tube(g, [(x * 0.66, h * 0.62, z * 0.95 + 0.0010) for x, z in arc], h * 0.075, 4, title, ry=0.0004, up=(0, 0, 1), square=1.0, caps="flat")
    g.move(np.eye(3) if M is None else M, at, s0)


def notebook(g, at, M=None, w=0.165, d=0.225):
    """Grandad's notebook lying open: covers, two swelling blocks of pages, a ribbon, his writing."""
    s0 = len(g.v)
    g.mat("leather")
    for sx in (-1, 1):
        box(g, (sx * (w / 2 + 0.004), 0.0025, 0), (w + 0.010, 0.0040, d + 0.012), 0.0014, rot((0, 0, 1), sx * 0.02), worn(S(0.20, 0.32, 0.20), 0.25))
    g.mat("leather")
    tube(g, [(0, 0.0030, z) for z in (-d / 2 - 0.004, 0, d / 2 + 0.004)], 0.008, 8, S(0.17, 0.27, 0.17), ry=0.003, up=(0, 1, 0))
    page = S(0.93, 0.89, 0.76)
    for sx in (-1, 1):
        def prof(t):
            return sx * (0.002 + w * t), 0.0045 + 0.017 * (math.sin(min(1.0, t * 1.35 + 0.05) * math.pi) ** 0.8 * (1 - t) ** 0.35 if t < 0.72 else 0) + 0.010 * (1 - 0.35 * t)
        ts = np.linspace(0, 1, 13)
        g.mat("card")
        f0 = len(g.f)
        top = [[(prof(t)[0], prof(t)[1], z) for z in (-d / 2, -d / 6, d / 6, d / 2)] for t in ts]
        loft(g, top, lambda p, i, k: mul(page, 0.80 + 0.20 * smooth(0, 0.12, ts[i])), closed=False)
        g.turn(f0, (0, 1, 0))
        for z in (-d / 2, d / 2):
            f0 = len(g.f)
            loft(g, [[(prof(t)[0], prof(t)[1], z), (prof(t)[0], 0.0045, z)] for t in ts], lambda p, i, k: mul(page, 0.78), closed=False)
            g.turn(f0, (0, 0, z))
        f0 = len(g.f)
        x, y = prof(1.0)
        loft(g, [[(x, y, z), (x, 0.0045, z)] for z in (-d / 2, 0, d / 2)], mul(page, 0.74), closed=False)
        g.turn(f0, (sx, 0, 0))
        # lines of writing; a drawing of a shell on the right-hand page
        rnd = random.Random(3 + sx)
        ink = S(0.13, 0.14, 0.26)
        g.mat("card")
        hgt = lambda x_: float(np.interp(abs(x_), [prof(t)[0] * sx for t in ts], [prof(t)[1] for t in ts]))
        for li in range(13):
            z = -d / 2 + 0.024 + li * 0.0150
            if sx > 0 and 3 <= li <= 8:
                continue
            a, b = 0.020, w - 0.016 - (rnd.random() * 0.05 if li % 4 == 3 else rnd.random() * 0.012)
            x_ = a
            while x_ < b:                 # word by word
                e = min(b, x_ + rnd.uniform(0.010, 0.026))
                pts = [(sx * q if sx > 0 else -(w + 0.012 - q), 0, z + 0.0011 * math.sin(q * 1400 + li)) for q in np.linspace(x_, e, max(3, int((e - x_) / 0.0022)))]
                tube(g, [(p[0], hgt(p[0]) + 0.0003, p[2]) for p in pts], 0.00050, 3, ink, ry=0.0002, up=(0, 1, 0), caps="flat")
                x_ = e + 0.005
        if sx > 0:
            sp = []
            for i in range(70):
                a = i / 69 * TAU * 2.7
                r = 0.034 * (1 - i / 74)
                sp.append((w * 0.50 + math.cos(a) * r, 0, -0.004 + math.sin(a) * r * 0.92))
            tube(g, [(x, hgt(x) + 0.0004, z) for x, _, z in sp], 0.00085, 3, S(0.40, 0.20, 0.10), ry=0.0003, up=(0, 1, 0), caps="flat")
            tube(g, [(x, hgt(x) + 0.0004, z) for x, z in spline([(w * 0.18, 0.030), (w * 0.50, 0.036), (w * 0.80, 0.026), (w * 0.88, 0.006)], 20)], 0.00085, 3, S(0.40, 0.20, 0.10), ry=0.0003, up=(0, 1, 0), caps="flat")
    g.mat("vaszon")
    P = spline([(0.004, 0.017, -d / 2 + 0.004), (0.006, 0.0165, 0.0), (0.010, 0.017, d / 2 - 0.006), (0.016, 0.006, d / 2 + 0.016), (0.022, 0.0015, d / 2 + 0.045)], 24)
    tube(g, P, 0.0034, 4, S(0.62, 0.12, 0.09), ry=0.0006, up=(0, 1, 0), square=1.0, caps="flat")
    g.move(np.eye(3) if M is None else M, at, s0)


def magnifier(g, at, a=0.0, glass=None):
    s0 = len(g.v)
    g.mat("steel")
    tube(g, [(math.cos(t) * 0.043, 0.006, math.sin(t) * 0.043) for t in np.linspace(0, TAU, 36, endpoint=False)], 0.0040, 8, BRASS, closed=True, ry=0.0055, up=(0, 1, 0))
    rod(g, (0.045, 0.006, 0), (0.066, 0.006, 0), 0.0042, 0.0050, 10, BRASS)
    g.mat("wood")
    turned(g, (0.064, 0.007, 0), (0.150, 0.0085, 0), [(0, 0.0062), (0.12, 0.0078), (0.5, 0.0092), (0.88, 0.0085), (1, 0.0060)], 14, S(0.30, 0.16, 0.09))
    g.move(ry(a), at, s0)
    if glass is not None:
        lathe(glass.mat("jar"), [(0.0, 0.0090), (0.024, 0.0082), (0.041, 0.0062)], 28, (0.86, 0.93, 0.95, 0.16), at, close=False)


def pencil(g, a, b, col=S(0.80, 0.56, 0.08)):
    a, b = np.asarray(a, float), np.asarray(b, float)
    d = unit(b - a)
    g.mat("painted")
    rod(g, a, b - d * 0.018, 0.0037, None, 6, col, 0.0003)
    g.mat("wood")
    turned(g, b - d * 0.018, b - d * 0.004, [(0, 0.0036), (1, 0.0012)], 8, S(0.80, 0.62, 0.42))
    g.mat("plastic")
    turned(g, b - d * 0.004, b, [(0, 0.0012), (1, 0.0003)], 6, S(0.10, 0.10, 0.11))


# ------------------------------------------------------------------ pots and pans

def kettle(g, at, a=0.0, col=S(0.16, 0.36, 0.44), k=1.0):
    """An enamelled kettle with a wooden grip, the spout towards +x."""
    s0 = len(g.v)
    g.mat("glaze")
    c = lambda t, i, p: worn(mix(col, S(0.09, 0.08, 0.07), 0.55 * smooth(0.020, 0.0, p[1])), 0.45 * smooth(0.035, 0.0, p[1]) + 0.12)
    lathe(g, [(0.0, 0.0), (0.086, 0.0), (0.094, 0.005), (0.099, 0.022), (0.096, 0.052), (0.082, 0.084), (0.058, 0.104), (0.050, 0.108), (0.0485, 0.112)], 36, c, close=False)
    lathe(g, [(0.053, 0.110), (0.054, 0.114), (0.046, 0.122), (0.024, 0.131), (0.0, 0.133)], 32, lambda t, i, p: worn(col, 0.15), close=False)
    turned(g, (0, 0.132, 0), (0, 0.155, 0), [(0, 0.0055), (0.3, 0.005), (0.6, 0.0110), (0.9, 0.0095), (1, 0.004)], 14, S(0.08, 0.075, 0.07))
    P = spline([(0.078, 0.040, 0), (0.112, 0.052, 0), (0.128, 0.082, 0), (0.138, 0.112, 0), (0.156, 0.122, 0)], 18)
    tube(g, P, np.interp(np.linspace(0, 1, 18), [0, 0.35, 1], [0.021, 0.0135, 0.0095]), 12, lambda i, j, p: worn(col, 0.15 + 0.4 * smooth(0.140, 0.156, p[0])), caps="flat")
    g.mat("steel")
    for sx in (-1, 1):
        tube(g, spline([(sx * 0.062, 0.098, 0), (sx * 0.078, 0.140, 0), (sx * 0.060, 0.196, 0), (sx * 0.044, 0.208, 0)], 14), 0.0036, 7, S(0.60, 0.60, 0.60))
    g.mat("wood")
    turned(g, (-0.046, 0.209, 0), (0.046, 0.209, 0), [(0, 0.0070), (0.1, 0.0098), (0.5, 0.0120), (0.9, 0.0098), (1, 0.0070)], 14, S(0.42, 0.24, 0.12))
    g.move(ry(a) * k, at, s0)


def moka(g, at, a=0.0):
    """A little aluminium coffee maker."""
    s0 = len(g.v)
    g.mat("alu")
    al = S(0.70, 0.71, 0.72)
    lathe(g, [(0.0, 0.0), (0.040, 0.0), (0.043, 0.004), (0.036, 0.062), (0.034, 0.066), (0.037, 0.070), (0.037, 0.078), (0.032, 0.084), (0.042, 0.140), (0.043, 0.143), (0.0, 0.145)], 8, lambda t, k, p: mul(al, 0.92 + 0.10 * (int(t / TAU * 8) % 2)), close=False)
    lathe(g, [(0.043, 0.144), (0.038, 0.150), (0.012, 0.158), (0.0, 0.159)], 8, al, close=False)
    tube(g, [(0.036, 0.116, 0), (0.050, 0.132, 0), (0.056, 0.144, 0)], [0.012, 0.009, 0.004], 8, al)
    g.mat("black")
    turned(g, (0, 0.158, 0), (0, 0.176, 0), [(0, 0.004), (0.4, 0.008), (0.9, 0.007), (1, 0.003)], 10, S(0.08, 0.075, 0.07))
    tube(g, spline([(-0.036, 0.136, 0), (-0.066, 0.136, 0), (-0.074, 0.112, 0), (-0.064, 0.080, 0)], 14), 0.0068, 8, S(0.08, 0.075, 0.07), ry=0.0055, up=(0, 0, 1))
    g.move(ry(a), at, s0)


def pan(g, at, r=0.10, col=S(0.10, 0.095, 0.09), M=None, L=0.17, deep=0.034, inner=None, mat="iron"):
    """A frying pan hanging by its handle: the hole at the origin, the pan below, its hollow to the wall."""
    s0 = len(g.v)
    g.mat(mat)
    s1 = len(g.v)
    lathe(g, [(0.0, 0.0), (r * 0.80, 0.0), (r * 0.84, 0.003), (r, deep), (r * 1.01, deep + 0.002), (r * 0.985, deep + 0.003), (r * 0.82, 0.006), (0.0, 0.0042)], 36, lambda t, k, p: (inner or col) if k > 5 else col, close=False)
    g.move(np.array([[1, 0, 0], [0, 0, 1], [0, -1, 0]], float), (0, -L - r, deep), s1)
    tube(g, [(0, -L - 0.004, 0.012), (0, -L * 0.6, 0.007), (0, -L * 0.2, 0.0045), (0, 0.004, 0.0040)], [0.012, 0.0105, 0.0125, 0.0100], 8, col, ry=[0.004, 0.0036, 0.0036, 0.0032], up=(0, 0, 1))
    g.move(np.eye(3) if M is None else M, at, s0)


def ladle(g, at, kind="ladle", M=None, L=0.24, col=S(0.62, 0.62, 0.62)):
    s0 = len(g.v)
    g.mat("steel")
    tube(g, [(0, 0.004, 0.0), (0, -L * 0.35, 0.002), (0, -L, 0.0)], [0.0048, 0.0036, 0.0042], 7, col, ry=0.0022, up=(0, 0, 1))
    if kind == "ladle":
        s1 = len(g.v)
        lathe(g, [(0.0, 0.0), (0.020, 0.003), (0.032, 0.014), (0.036, 0.030), (0.0345, 0.0302), (0.0305, 0.015), (0.019, 0.0045), (0.0, 0.0018)], 24, col, close=False)
        g.move(rot((1, 0, 0), 0.5), (0, -L - 0.030, -0.006), s1)
    elif kind == "turner":
        box(g, (0, -L - 0.040, 0.003), (0.062, 0.085, 0.0018), 0.0006, None, col)
        for x in (-0.016, 0, 0.016):
            box(g, (x, -L - 0.042, 0.0040), (0.005, 0.050, 0.0006), 0.0002, None, S(0.10, 0.10, 0.10))
    else:                                 # a wooden spoon
        g.mat("wood")
        lathe(g, [(0.0, -0.004), (0.016, -0.002), (0.024, 0.003), (0.016, 0.006), (0.0, 0.004)], 18, S(0.70, 0.50, 0.30), (0, -L - 0.026, 0), np.array([[1, 0, 0], [0, 0, 1.45], [0, 1, 0]], float), close=False)
    g.move(np.eye(3) if M is None else M, at, s0)


def flowerpot(g, at, r=0.055, h=0.10, col=S(0.66, 0.36, 0.23), soil=True, seed=0.0, saucer=False):
    g.mat("clay")
    c = lambda t, k, p: mix(mul(col, 0.92 + 0.14 * fbm(p, 24, seed)), S(0.80, 0.74, 0.64), 0.4 * smooth(0.1, 0.6, fbm(p, 18, 7 + seed)))
    y = 0.010 if saucer else 0.0
    if saucer:
        lathe(g, [(0.0, 0.0), (r * 0.80, 0.0), (r * 1.10, 0.016), (r * 1.13, 0.018), (r * 1.06, 0.018), (r * 0.78, 0.006), (0.0, 0.005)], 24, c, at, close=False)
    lathe(g, [(0.0, 0.004), (r * 0.62, 0.002), (r * 0.64, 0.0), (r * 0.66, 0.003), (r * 0.90, h * 0.74), (r * 0.985, h * 0.75), (r * 1.0, h * 0.98), (r * 0.98, h), (r * 0.90, h), (r * 0.86, h * 0.74), (r * 0.80, h * 0.5)], 24, c, (at[0], at[1] + y, at[2]), close=False)
    if soil:
        g.mat("fold")
        lathe(g, [(r * 0.88, h * 0.84), (r * 0.5, h * 0.875), (0.0, h * 0.89)], 14, lambda t, k, p: mul(S(0.40, 0.32, 0.25), 0.9 + 0.3 * fbm(p, 60, seed)), (at[0], at[1] + y, at[2]), close=False)
    return at[1] + y + h * 0.88


# ------------------------------------------------------------------ joinery

def cab_door(g, w, h, col, at=(0, 0, 0), M=None, knob=None, seed=0.0, t=0.020, frame=0.052, inner=None, wear=0.30, pull="china"):
    """A framed cupboard door, its middle at the origin, facing +z. knob: (x, y) on it."""
    s0 = len(g.v)
    g.mat("deszka")
    tone = lambda k: (lambda q, x, p: mul(col, k * (1 + 0.04 * fbm(p, 6, seed))))
    f = frame
    for sx in (-1, 1):
        board(g, (sx * (w / 2 - f / 2), -h / 2, 0), (sx * (w / 2 - f / 2), h / 2, 0), f, t, (1, 0, 0), tone(1.0), 0.0022, 2, seed=seed + sx, ends=0.95, wear=wear)
    for sy in (-1, 1):
        board(g, (-w / 2 + f - 0.0005, sy * (h / 2 - f / 2), -0.0004), (w / 2 - f + 0.0005, sy * (h / 2 - f / 2), -0.0004), f, t - 0.0004, (0, 1, 0), tone(0.98), 0.0022, 2, seed=seed + 3 + sy, ends=0.95, wear=wear)
    pc = inner or mul(col, 0.94)
    board(g, (0, -h / 2 + f - 0.004, -0.004), (0, h / 2 - f + 0.004, -0.004), w - 2 * f + 0.008, 0.008, (1, 0, 0), lambda q, x, p: mul(pc, 1 + 0.05 * fbm(p, 5, seed + 2)), 0.001, 2, seed=seed + 7, wear=wear * 0.6)
    ix, iy = w / 2 - f - 0.004, h / 2 - f - 0.004
    P = [(-ix, -iy), (ix, -iy), (ix, iy), (-ix, iy)]
    for a, b in zip(P, P[1:] + P[:1]):
        tube(g, [(a[0], a[1], 0.0040), (b[0], b[1], 0.0040)], 0.0052, 6, mul(col, 0.92), caps="flat")
    if knob:
        x, y = knob
        s1 = len(g.v)
        if pull == "china":
            g.mat("steel")
            lathe(g, [(0.0, 0.0), (0.0105, 0.0), (0.0105, 0.002), (0.0055, 0.004), (0.0050, 0.012), (0.0, 0.012)], 14, BRASS, close=False)
            g.mat("glaze")
            lathe(g, [(0.0050, 0.010), (0.0130, 0.014), (0.0165, 0.021), (0.0140, 0.028), (0.0065, 0.0315), (0.0, 0.032)], 20, S(0.90, 0.88, 0.81), close=False)
            g.move(FACE_Z, (x, y, t / 2), s1)
        else:                             # a cup pull
            g.mat("steel")
            f0 = len(g.f)
            loops = []
            for a in np.linspace(0.0, math.pi / 2, 6):
                loops.append([(x + math.cos(b) * 0.036 * (0.70 + 0.30 * math.cos(a)), y + 0.012 - math.sin(a) * 0.0 - 0.018 * math.sin(b) * math.cos(a) - 0.004 * math.sin(a), t / 2 + 0.020 * math.sin(a)) for b in np.linspace(-0.2, math.pi + 0.2, 13)])
            loft(g, loops, BRASS, closed=False)
            g.turn(f0, (0, 0.3, 1))
            box(g, (x, y + 0.016, t / 2 + 0.010), (0.074, 0.003, 0.022), 0.001, None, BRASS)
    g.move(np.eye(3) if M is None else M, at, s0)


def planks(g, x0, x1, z0, z1, y, t, n, tone, mat="wood", bev=0.004, along="x", cuts=8, seed=0.0, wear=0.0, gap=0.0015):
    """A top glued up from n boards; y is its upper face. tone(seed) gives a board its colour function."""
    g.mat(mat)
    for i in range(n):
        if along == "x":
            d = (z1 - z0) / n
            z = z0 + d * (i + 0.5)
            board(g, (x0, y - t / 2, z), (x1, y - t / 2, z), d - gap, t, (0, 0, 1), tone(seed + i * 1.7), bev, cuts, 0.0004, seed + i, wear=wear)
        else:
            d = (x1 - x0) / n
            x = x0 + d * (i + 0.5)
            board(g, (x, y - t / 2, z0), (x, y - t / 2, z1), d - gap, t, (1, 0, 0), tone(seed + i * 1.7), bev, cuts, 0.0004, seed + i, wear=wear)


def tiles(g, u0, u1, v0, v1, size, place, col, seed=0, deco=None, gap=0.003, t=0.007, mat="glaze", grout=S(0.60, 0.56, 0.48)):
    """Glazed tiles over a rectangle: place(u, v, off) puts a point on the wall. deco: {(i, j): fn(g,
    place of the tile's middle, its axes, size)}."""
    rnd = random.Random(seed)
    nu, nv = max(1, round((u1 - u0) / size)), max(1, round((v1 - v0) / size))
    du, dv = (u1 - u0) / nu, (v1 - v0) / nv
    o = np.asarray(place(u0, v0, 0.0), float)
    U, V, N = unit(np.asarray(place(u1, v0, 0.0)) - o), unit(np.asarray(place(u0, v1, 0.0)) - o), unit(np.asarray(place(u0, v0, 1.0)) - o)
    M = np.stack([U, V, N], 1)
    g.mat("clay")
    box(g, place((u0 + u1) / 2, (v0 + v1) / 2, t * 0.30), (u1 - u0, v1 - v0, t * 0.6), 0.0005, M, grout)
    for i in range(nu):
        for j in range(nv):
            c = mul(col, rnd.uniform(0.92, 1.06))
            g.mat(mat)
            R = M @ rot((0, 0, 1), rnd.uniform(-0.006, 0.006)) @ rot((1, 0, 0), rnd.uniform(-0.010, 0.010)) @ rot((0, 1, 0), rnd.uniform(-0.010, 0.010))
            p = np.asarray(place(u0 + du * (i + 0.5), v0 + dv * (j + 0.5), t / 2 + 0.0012), float)
            box(g, p, (du - gap, dv - gap, t), 0.0016, R, c)
            if deco and (i, j) in deco:
                deco[(i, j)](g, p + N * (t / 2 + 0.0002), U, V, N, min(du, dv))


def painted_snail(col, line, flip=1):
    """A brushed snail on a tile, for tiles(deco=...)."""
    def paint(g, c, U, V, N, s):
        g.mat("glaze")

        def stroke(pts, w, k):
            P = spline(pts, 26)
            tube(g, [c + U * (x * s * flip) + V * (y * s) for x, y in P], w * s, 4, k, ry=0.0003, up=N, square=0.6, caps="flat")
        stroke([(-0.34, -0.20), (-0.05, -0.22), (0.22, -0.18), (0.31, -0.02), (0.33, 0.06)], 0.040, col)
        stroke([(0.33, 0.06), (0.37, 0.15), (0.39, 0.21)], 0.014, col)
        stroke([(0.29, 0.05), (0.29, 0.13), (0.28, 0.19)], 0.014, col)
        sp = [(-0.06 + math.cos(a - 1.2) * r, 0.03 + math.sin(a - 1.2) * r) for a, r in ((i / 40 * TAU * 2.4, 0.215 * (1 - i / 43)) for i in range(41))]
        stroke(sp, 0.026, line)
    return paint


def painted_flower(col, line):
    def paint(g, c, U, V, N, s):
        g.mat("glaze")
        for k in range(5):
            a = TAU * k / 5 + 0.3
            d = U * math.cos(a) + V * math.sin(a)
            tube(g, [c + d * s * 0.07, c + d * s * 0.16, c + d * s * 0.25], [0.018 * s, 0.060 * s, 0.030 * s], 5, col, ry=0.0003, up=N, caps="flat")
        tube(g, [c - U * s * 0.03, c + U * s * 0.03], 0.040 * s, 6, line, ry=0.0005, up=N, caps="flat")
        for sx in (-1, 1):
            for sy in (-1, 1):
                q = c + U * sx * s * 0.36 + V * sy * s * 0.36
                tube(g, [q, q - U * sx * s * 0.08 - V * sy * s * 0.08], [0.030 * s, 0.010 * s], 5, line, ry=0.0003, up=N, caps="flat")
    return paint


# ------------------------------------------------------------------ snails to stand on things

def snail_body(g, L, col, lift=0.34, wide=0.15, tall=0.13, seg=18, n=34, horns=True, eye=None, rough=0.0):
    """A snail's body without its shell, L long, creeping towards +x on y = 0, its head up."""
    s0 = len(g.v)
    ts = np.linspace(0, 1, n)
    P = spline([(-0.60, 0.012, 0), (-0.42, 0.030, 0), (-0.15, 0.060, 0), (0.12, 0.070, 0), (0.30, 0.085, 0), (0.42, 0.085 + 0.45 * lift, 0), (0.50, 0.085 + lift * 0.9, 0), (0.560, 0.085 + lift, 0)], n) * L
    w = np.interp(ts, [0, 0.10, 0.35, 0.60, 0.80, 0.93, 1.0], [0.012, 0.055, 0.125, 0.135, 0.100, 0.088, 0.030]) * L * wide / 0.15
    h = np.interp(ts, [0, 0.10, 0.35, 0.60, 0.80, 0.93, 1.0], [0.006, 0.026, 0.056, 0.068, 0.078, 0.080, 0.026]) * L * tall / 0.13
    T = np.gradient(P, axis=0)
    T /= np.linalg.norm(T, axis=1, keepdims=True)
    loops = []
    for i in range(n):
        up = np.array([-T[i][1], T[i][0], 0])
        ring = []
        flat = 1 - smooth(0.62, 0.80, ts[i])
        for j in range(seg):
            a = TAU * j / seg
            y, z = math.sin(a), math.cos(a)
            if y < 0:
                y *= 1 - 0.55 * flat
                z *= 1 + 0.22 * flat * abs(y)
            q = P[i] + up * y * h[i] + np.array([0, 0, 1.0]) * z * w[i]
            if flat > 0 and q[1] < 0.002 * L:
                q[1] = 0.002 * L * 0
            ring.append(q)
        loops.append(ring)
    loft(g, loops, (lambda p, i, k: col(p)) if callable(col) else col, caps=(True, True))
    if horns:
        top = P[-3]
        cc = (lambda i, j, p: col(p)) if callable(col) else col
        for sz in (-1, 1):
            a = top + np.array([0.00, 0.050, sz * 0.040]) * L
            e = a + np.array([0.070, 0.200, sz * 0.055]) * L
            tube(g, spline([a - (0, 0.03 * L, 0), (a + e) / 2 + np.array([-0.012, 0, sz * 0.008]) * L, e], 10), np.linspace(0.021, 0.012, 10) * L, 9, cc)
            lathe(g, [(0.0, -0.021 * L), (0.015 * L, -0.013 * L), (0.020 * L, 0.0), (0.014 * L, 0.014 * L), (0.0, 0.020 * L)], 12, eye or (col(e) if callable(col) else col), e, close=False)
            b = top + np.array([0.055, 0.0, sz * 0.036]) * L
            tube(g, [b, b + np.array([0.045, -0.018, sz * 0.012]) * L, b + np.array([0.080, -0.045, sz * 0.016]) * L], [0.012 * L, 0.010 * L, 0.0085 * L], 8, cc)
    return s0


SIDE = np.array([[1, 0, 0], [0, 0, -1], [0, 1, 0]], float).T        # turns a shell's axis to lie across, its spiral to the viewer


def trophy(g):
    """The Golden Snail of the village festival, '87: a gilt snail on a turned plinth with its plate."""
    gold = S(1.0, 0.74, 0.27)
    g.mat("wood")
    wal = lambda t, k, p: mul(S(0.22, 0.12, 0.07), 1 + 0.12 * fbm(p, 20, 3))
    lathe(g, [(0.0, 0.0), (0.062, 0.0), (0.066, 0.005), (0.066, 0.013), (0.057, 0.020), (0.050, 0.026), (0.048, 0.050), (0.052, 0.056), (0.056, 0.060), (0.056, 0.066), (0.052, 0.070), (0.0, 0.070)], 36, wal, close=False)
    g.mat("arany")
    s0 = len(g.v)
    pl = [(math.sin(a) * 0.0505, y, math.cos(a) * 0.0505) for y in (0.030, 0.046) for a in np.linspace(-0.42, 0.42, 9)]
    loft(g, [pl[:9], pl[9:]], gold, closed=False)
    g.turn(len(g.f) - 8, (0, 0, 1))
    lathe(g, [(0.036, 0.070), (0.038, 0.073), (0.022, 0.078), (0.011, 0.088), (0.0095, 0.100), (0.016, 0.106), (0.022, 0.110), (0.0, 0.112)], 28, gold, close=False)
    s1 = snail_body(g, 0.155, gold, 0.30)
    g.move(np.eye(3), (0.0, 0.110, 0.0), s1)
    shell(g, 0.046, (-0.010, 0.166, 0.002), rot((0, 0, 1), -0.25) @ rot((1, 0, 0), math.pi / 2 - 0.35) @ rot((0, 1, 0), 0.3), gold, mul(gold, 0.72), turns=3.9, seg=22, step=30, mat="arany", lip=True)


def plush(g, body=S(0.52, 0.66, 0.36), wool=S(0.80, 0.42, 0.48), k=1.0):
    """A knitted snail: a soft body, a striped shell, button eyes."""
    s = len(g.v)
    g.mat("gyapju")
    snail_body(g, 0.26, body, 0.30, 0.20, 0.19, 16, 26, eye=S(0.05, 0.045, 0.04))
    P, R = [], []
    n = 84
    for i in range(n):
        t = i / (n - 1)
        a = t * TAU * 2.35
        r = 0.068 * (1 - t) ** 0.80 + 0.002
        P.append((-0.030 + math.cos(a - 1.9) * r, 0.108 + math.sin(a - 1.9) * r, 0.0))
        R.append(0.030 * (1 - t) ** 0.62 + 0.008)
    tube(g, P, [q * 0.92 for q in R], 14, lambda i, j, p: wool if (i // 7) % 2 else S(0.90, 0.84, 0.68), ry=[q * 1.45 for q in R], up=(0, 0, 1))
    g.move(np.eye(3) * k, (0, 0, 0), s)
