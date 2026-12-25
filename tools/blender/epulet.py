"""Building with lime and roof tiles: walls trowelled by hand with their openings, beaver-tail roofs,
ridges, chimneys, windows, doors, gutters and stones. Used by falu.py, templom.py and hid.py.

A wall is drawn flat, in metres, on a Plane: a along it, b up, and out of it towards you.
"""
import math

import numpy as np

from shapes import S, TAU, board, box, edge_dist, fbm, lathe, loft, mesh2d, mix, mul, rod, rot, smooth, tube, unit, worn

LIME = S(0.93, 0.915, 0.865)
EARTH = S(0.42, 0.34, 0.25)
GREEN_DAMP = S(0.50, 0.53, 0.36)
CLAY = S(0.660, 0.295, 0.195)
CLAY_DARK = S(0.415, 0.205, 0.155)
CLAY_NEW = S(0.76, 0.40, 0.26)
MOSS = S(0.30, 0.36, 0.14)
LARCH = S(0.47, 0.385, 0.295)
TIN = S(0.52, 0.54, 0.54)


class Plane:
    """A flat place: o its corner, x along it, y up it; its face looks along x cross y."""
    def __init__(self, o, x=(1, 0, 0), y=(0, 1, 0)):
        self.o, self.x, self.y = np.asarray(o, float), unit(x), unit(y)
        self.n = np.cross(self.x, self.y)
        self.M = np.stack([self.x, self.y, self.n], axis=1)

    def __call__(self, a, b, d=0.0):
        return self.o + self.x * a + self.y * b + self.n * d

    def at(self, a, b, d=0.0):
        """The same directions from another corner."""
        return Plane(self(a, b, d), self.x, self.y)


def rect(x0, y0, x1, y1):
    return [(x0, y0), (x1, y0), (x1, y1), (x0, y1)]


def arch(x0, y0, x1, y1, n=14, rise=None):
    """A doorway with a round head; y1 its top. rise: how high the round part is (half the width)."""
    w = (x1 - x0) / 2
    r = w if rise is None else rise
    c = (x0 + x1) / 2
    return [(x0, y0), (x1, y0)] + [(c + w * math.cos(t), y1 - r + r * math.sin(t)) for t in np.linspace(0, math.pi, n)]


def circle(cx, cy, r, n=24, ry=None):
    return [(cx + r * math.cos(t), cy + (ry or r) * math.sin(t)) for t in np.linspace(0, TAU, n, endpoint=False)]


def grow(poly, d):
    """The outline (anticlockwise) moved outwards by d."""
    P = np.asarray(poly, float)
    e0, e1 = P - np.roll(P, 1, 0), np.roll(P, -1, 0) - P
    n0 = np.stack([e0[:, 1], -e0[:, 0]], 1) / np.linalg.norm(e0, axis=1, keepdims=True)
    n1 = np.stack([e1[:, 1], -e1[:, 0]], 1) / np.linalg.norm(e1, axis=1, keepdims=True)
    m = n0 + n1
    m /= np.maximum((m * m).sum(1, keepdims=True), 0.35) / 2.0
    return [tuple(q) for q in P + m * d]


def lime(tone=LIME, seed=0.0, foot=0.0, wear=0.25, damp=0.6, top=99.0):
    """Colour of a limewashed wall at a point: splashed with earth at its foot, flaking there most."""
    def col(p):
        h = p[1] - foot
        a = fbm(p, 0.55, seed + 1)
        b = fbm(p, 2.3, seed + 2)
        c = mul(tone, 0.965 + 0.05 * a + 0.025 * b)
        splash = smooth(0.42 + 0.22 * a, 0.02, h)
        c = mix(c, mul(mix(tone, EARTH, 0.62), 0.95 + 0.1 * b), 0.72 * splash)
        c = mix(c, mul(GREEN_DAMP, 0.9 + 0.2 * b), damp * 0.55 * smooth(0.55, 0.05, h) * smooth(0.05, 0.45, a + 0.4 * b))
        # soot and rain under the eaves
        c = mul(c, 1 - 0.10 * smooth(0.5, 0.0, top - p[1]))
        w = wear * (0.25 + 0.9 * smooth(0.15, 0.55, fbm(p, 0.8, seed + 7)) + 0.75 * smooth(0.55, 0.0, h) * (0.6 + 0.6 * b))
        return worn(c, min(w, 0.92))
    return col


def wall(g, P, outline, openings=(), col=None, bump=0.014, step=0.34, depth=0.24, r=0.035, seed=0.0, mat="vakolat", back=False):
    """A plastered wall with its openings, their edges rounded, the sides of the openings reaching depth in."""
    col = col or lime()
    P0 = np.asarray(outline, float)
    lo, hi = P0.min(0), P0.max(0)
    rnd = np.random.default_rng(abs(int(seed * 97)) + 3)
    nx, ny = max(2, int((hi[0] - lo[0]) / step)), max(2, int((hi[1] - lo[1]) / step))
    pts = [(lo[0] + (i + 0.5 + rnd.uniform(-0.25, 0.25)) * (hi[0] - lo[0]) / nx, lo[1] + (j + 0.5 + rnd.uniform(-0.25, 0.25)) * (hi[1] - lo[1]) / ny) for i in range(nx) for j in range(ny)]
    holes = [grow(o, r) for o in openings]
    # a few points along the long straight edges, so that the colours have something to hold on to
    def dense(poly, m=0.45):
        out = []
        for a, b in zip(poly, list(poly[1:]) + [poly[0]]):
            n = max(1, int(math.dist(a, b) / m))
            out += [(a[0] + (b[0] - a[0]) * k / n, a[1] + (b[1] - a[1]) * k / n) for k in range(n)]
        return out
    q, T = mesh2d(dense(outline), [dense(h) for h in holes], pts, gap=0.10)
    e = edge_dist(q, outline)
    for h in holes:
        e = np.minimum(e, edge_dist(q, h))
    s0 = len(g.f)
    g.mat(mat)
    u0 = 3.1 * seed
    ids = []
    for (x, y), d in zip(q, e):
        p = P(x, y)
        z = bump * fbm(p, 0.9, seed + 11) * smooth(0.0, 0.5, d)
        p = P(x, y, z)
        ids.append(g.vert(p, col(p)))
    for t in T:
        g.face([ids[i] for i in t], [(q[i][0] + u0, q[i][1] + u0) for i in t])
    g.turn(s0, P.n)
    for o in openings:
        jamb(g, P, o, r, depth, col, u0)


def jamb(g, P, o, r, depth, col, u0=0.0):
    s0 = len(g.f)
    per = np.concatenate([[0], np.cumsum([math.dist(a, b) for a, b in zip(o, list(o[1:]) + [o[0]])])])
    loops = [[P(x, y, 0) for x, y in grow(o, r)], [P(x, y, -0.3 * r) for x, y in grow(o, 0.3 * r)],
             [P(x, y, -r) for x, y in o], [P(x, y, -depth) for x, y in o]]
    ds = [0.0, r * 0.8, r * 1.6, r * 0.6 + depth]
    loft(g, loops, lambda p, i, k: mul(col(p), (1.0, 1.0, 0.99, 0.86)[i]), uv=lambda i, k: (u0 + per[k], u0 + ds[i] + 0.4))
    c = np.mean([P(x, y) for x, y in o], axis=0)
    g.turn(s0, lambda m: (c - m) - P.n * ((c - m) @ P.n) + P.n * 0.02)


def corner(g, base, a, b, h, r, col, y0=0.0, n=5, seed=0.0, mat="vakolat"):
    """The rounded edge where two walls meet: base the point the walls would meet at, a and b the
    directions their faces look."""
    a, b, base = unit(a), unit(b), np.asarray(base, float)
    m = max(2, int(h / 0.45))
    s0 = len(g.f)
    rows = []
    g.mat(mat)
    for j in range(m + 1):
        y = y0 + h * j / m
        row = []
        for i in range(n + 1):
            t = math.pi / 2 * i / n
            d = a * math.cos(t) + b * math.sin(t)
            p = base - (a + b) * r + d * r + np.array([0, y, 0])
            row.append(g.vert(p, col(p)))
        rows.append(row)
    for j in range(m):
        for i in range(n):
            g.face((rows[j][i], rows[j][i + 1], rows[j + 1][i + 1], rows[j + 1][i]),
                   [((i + di) * r * 0.32 + seed, y0 + h * (j + dj) / m) for di, dj in ((0, 0), (1, 0), (1, 1), (0, 1))])
    g.turn(s0, a + b)


def band(g, P, x0, x1, prof, col, step=0.5, ends=True, mat="vakolat", seed=0.0):
    """A moulding along a wall from x0 to x1: prof [(out, height) ...] from its foot to its top."""
    n = max(1, int(abs(x1 - x0) / step))
    s = np.concatenate([[0], np.cumsum([math.dist(a, b) for a, b in zip(prof, prof[1:])])])
    s0 = len(g.f)
    g.mat(mat)
    rows = []
    for i in range(n + 1):
        x = x0 + (x1 - x0) * i / n
        rows.append([g.vert(P(x, h, o), col(P(x, h, o))) for o, h in prof])
    for i in range(n):
        for k in range(len(prof) - 1):
            g.face((rows[i][k], rows[i + 1][k], rows[i + 1][k + 1], rows[i][k + 1]),
                   [(seed + (x1 - x0) * (i + di) / n, seed + s[k + dk]) for di, dk in ((0, 0), (1, 0), (1, 1), (0, 1))])
    mid = np.mean([np.array([o, h]) for o, h in prof], axis=0)
    c = P((x0 + x1) / 2, mid[1], -0.3)
    g.turn(s0, lambda m: (m - c) - P.x * ((m - c) @ P.x))
    if ends:
        for x, k in ((x0, -1.0), (x1, 1.0)):
            s1 = len(g.f)
            q = [g.vert(P(x, h, o), col(P(x, h, o))) for o, h in prof] + [g.vert(P(x, prof[-1][1], -0.02), col(P(x, prof[-1][1], 0))), g.vert(P(x, prof[0][1], -0.02), col(P(x, prof[0][1], 0)))]
            g.face(q, [(prof[min(i, len(prof) - 1)][0] + seed, prof[min(i, len(prof) - 1)][1]) for i in range(len(q))])
            g.turn(s1, P.x * k * np.sign(x1 - x0))


def frame_band(g, P, o, w, t, col, seed=0.0, mat="vakolat", open_foot=False):
    """A flat band laid round an opening, w wide and t proud of the wall."""
    a, b, c = grow(o, 0.030), grow(o, 0.030 + 0.012), grow(o, 0.030 + w)
    d = grow(o, 0.030 + w + 0.010)
    if open_foot:                                     # its legs stand on the threshold, cut off square
        a, b, c, d = ([(x, o[0][1] - 0.02) if k < 2 else (x, y) for k, (x, y) in enumerate(q)] for q in (a, b, c, d))
    loops = [[P(x, y, 0.0) for x, y in a], [P(x, y, t) for x, y in b], [P(x, y, t) for x, y in c], [P(x, y, -0.004) for x, y in d]]
    s0 = len(g.f)
    g.mat(mat)
    n = len(o)
    per = np.concatenate([[0], np.cumsum([math.dist(p, q) for p, q in zip(o, list(o[1:]) + [o[0]])])])
    ds = [0, 0.02, 0.02 + w, 0.04 + w]
    rows = [[g.vert(p, col(p)) for p in l] for l in loops]
    for i in range(3):
        for k in range(n):
            if open_foot and k == 0:
                continue
            j = (k + 1) % n
            g.face((rows[i][k], rows[i][j], rows[i + 1][j], rows[i + 1][k]), [(seed + per[k], ds[i]), (seed + per[k + 1], ds[i]), (seed + per[k + 1], ds[i + 1]), (seed + per[k], ds[i + 1])])
    g.turn(s0, P.n)


# ------------------------------------------------------------------ roofs

class Slope:
    """One side of a roof: a along the eave, b up the slope. sag: how far the middle has sunk."""
    def __init__(self, o, x, up, W, L, sag=0.0):
        self.o, self.x, self.y = np.asarray(o, float), unit(x), unit(up)
        self.n = np.cross(self.x, self.y)
        self.W, self.L, self.sag = W, L, sag

    def __call__(self, a, b, d=0.0):
        k = 1 - (2 * a / self.W - 1) ** 2
        return self.o + self.x * a + self.y * b + self.n * d - np.array([0, self.sag * k * (0.35 + 0.65 * b / self.L), 0])


def tiles(g, P, seed=0, w=0.19, e=0.172, gone=0.0, moss=0.5, x0=0.0, x1=None, cut=None, tone=CLAY, old=0.5):
    """Beaver-tail tiles up a slope. cut(a, b): True where there is no roof (a chimney, a hole); gone: how
    many have slipped off. tone the clay, old how much darker some of them have gone."""
    rnd = np.random.default_rng(seed)
    x1 = P.W if x1 is None else x1
    rows = int(math.ceil((P.L + 0.02) / e))
    e = (P.L + 0.02) / rows
    cols = int(round((x1 - x0) / w))
    w = (x1 - x0) / cols
    g.mat("cserep")
    t = 0.017
    for r in range(rows):
        off = 0.5 * (r % 2)
        for c in range(cols + (r % 2)):
            a0, a1 = x0 + (c - off) * w, x0 + (c - off + 1) * w
            a0, a1 = max(a0, x0), min(a1, x1)
            if a1 - a0 < 0.03:
                continue
            am = (a0 + a1) / 2
            b0 = r * e - 0.035 + rnd.normal(0, 0.0035)
            if cut and cut(am, b0 + e * 0.6):
                continue
            if rnd.random() < gone:
                continue
            slip = 0.0
            if rnd.random() < 0.012 + gone * 1.5:
                slip = -rnd.uniform(0.02, 0.07)
            b0 += slip
            b1 = min(b0 + e + 0.05, P.L + 0.01)
            gap = 0.0022 + 0.0015 * rnd.random()
            lift = 0.024 + rnd.uniform(-0.002, 0.004)
            tilt = rnd.normal(0, 0.0022)
            h = (a1 - a0) / 2 - gap
            skew = rnd.normal(0, 0.0045)
            arc = [(-1.0, 0.052), (-0.52, 0.012), (0.0, 0.0), (0.52, 0.012), (1.0, 0.052)]
            p = P(am, b0)
            q = fbm(p, 0.9, 3.0 + seed)
            k = rnd.random()
            cl = mix(tone, CLAY_DARK, old * (0.25 + 0.75 * rnd.random() ** 1.5) * (0.7 + 0.6 * q + 0.3))
            if k < 0.025:
                cl = CLAY_NEW
            cl = mul(cl, rnd.uniform(0.86, 1.10))
            green = moss * (smooth(0.0, 0.5, fbm(p, 0.7, 9.0 + seed) + 0.28 * (1 - 2 * b0 / P.L)))
            top, rim = [], []
            for (u, v) in arc:
                at = P(am + u * h + skew * 0.3, b0 + v, lift + tilt * u)
                cc = mix(cl, MOSS, 0.55 * green * (0.5 + 0.8 * rnd.random()))
                top.append(g.vert(at, mul(cc, 0.93)))
                rim.append(g.vert(at - P.n * t - P.y * 0.002, mix(mul(cl, 0.50), mul(MOSS, 0.7), 0.8 * green)))
            hi = [g.vert(P(am + u * h + skew, b1, 0.007 + tilt * u), mul(mix(cl, MOSS, 0.35 * green), 1.0)) for u in (1.0, -1.0)]
            f = top + hi
            uv = [(b0 + arc[i][1], am + arc[i][0] * h) for i in range(5)] + [(b1, am + h), (b1, am - h)]
            g.face(f, uv)
            g.set[len(g.f) - 1] = True
            for i in range(4):
                g.face((rim[i], rim[i + 1], top[i + 1], top[i]), [(b0 - t, am + arc[i][0] * h), (b0 - t, am + arc[i + 1][0] * h), (b0, am + arc[i + 1][0] * h), (b0, am + arc[i][0] * h)])
                g.set[len(g.f) - 1] = True


def under(g, P, x0, x1, lift=0.0, col=S(0.13, 0.10, 0.08), mat="wood", cut=None, down=False, n=12, m=1):
    """The dark skin beneath the tiles (or, down, the boards one sees from below)."""
    s0 = len(g.f)
    g.mat(mat)
    ids = [[g.vert(P(x0 + (x1 - x0) * i / n, P.L * j / m, lift), col(P(x0 + (x1 - x0) * i / n, P.L * j / m)) if callable(col) else col) for j in range(m + 1)] for i in range(n + 1)]
    for i in range(n):
        for j in range(m):
            g.face((ids[i][j], ids[i + 1][j], ids[i + 1][j + 1], ids[i][j + 1]), [((x0 + (x1 - x0) * (i + di) / n), P.L * (j + dj) / m) for di, dj in ((0, 0), (1, 0), (1, 1), (0, 1))])
    g.turn(s0, -P.n if down else P.n)


def ridge(g, line, r=0.105, L=0.34, seed=0, tone=CLAY, old=0.4, moss=0.4, down=0.045):
    """Half-round tiles along the ridge: line a list of points."""
    rnd = np.random.default_rng(seed + 50)
    Q = np.asarray(line, float)
    s = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(Q, axis=0), axis=1))])
    n = max(1, int(round(s[-1] / L)))
    at = lambda q: np.array([np.interp(q, s, Q[:, k]) for k in range(3)])
    g.mat("cserep")
    for i in range(n):
        a, b = at(s[-1] * i / n), at(min(s[-1] * (i + 1) / n + 0.05, s[-1] + 0.02))
        d = unit(b - a)
        side = unit(np.cross(d, (0, 1, 0)))
        up = np.cross(side, d)
        cl = mul(mix(tone, CLAY_DARK, old * rnd.random()), rnd.uniform(0.86, 1.08))
        green = moss * rnd.random()
        loops = []
        ang = np.linspace(-0.10, math.pi + 0.10, 9)
        j = rnd.normal(0, 0.004, 3)
        for t, k, inn in ((0.0, 1.0, 1.0), (0.0, 1.0, 0.0), (0.06, 1.0, 0.0), (1.0, 0.86, 0.0)):
            rr = r * k - 0.013 * inn
            loops.append([a + (b - a) * t + side * math.cos(q) * rr + up * (math.sin(q) * rr * 0.92 - down) + j for q in ang])
        s0 = len(g.f)
        c = (a + b) / 2 - up * 0.10
        loft(g, loops, lambda p, i, k: mul(mix(cl, MOSS, 0.5 * green * (1 if 0 < k < 8 else 1.4)), (0.55, 0.85, 1.0, 0.92)[i]), closed=False)
        g.turn(s0, lambda m: (m - c) - d * ((m - c) @ d) * 0.0)
        # its open end, seen from the gable
    return n


def mortar(g, a, b, r, seed=0.0, tone=S(0.66, 0.62, 0.55)):
    """A smear of mortar under the ridge or round a chimney's foot."""
    tube(g.mat("ko"), [np.asarray(a) + (np.asarray(b) - np.asarray(a)) * t + np.array([0, 0.004 * math.sin(t * 40 + seed), 0]) for t in np.linspace(0, 1, 16)], r, 8,
         lambda i, k, p: mul(tone, 0.85 + 0.25 * fbm(p, 6, seed)), caps="flat")


def gutter(g, a, b, out, r=0.062, seed=0.0, col=TIN, hooks=0.75):
    """A half-round gutter from a down to b, with its hooks; out the way from the wall."""
    a, b, out = np.asarray(a, float), np.asarray(b, float), unit(out)
    n = max(2, int(np.linalg.norm(b - a) / 0.9))
    loops = []
    ang = np.linspace(math.pi, TAU, 9)
    prof = [(math.cos(t) * r, math.sin(t) * r) for t in ang] + [(math.cos(t) * (r - 0.005), math.sin(t) * (r - 0.005)) for t in ang[::-1]]
    for i in range(n + 1):
        c = a + (b - a) * i / n + np.array([0, -0.006 * math.sin(i * 1.9 + seed), 0])
        loops.append([c + out * x + np.array([0, y, 0]) for x, y in prof])
    loft(g.mat("lemez"), loops, lambda p, i, k: worn(mul(col, 0.9 + 0.2 * fbm(p, 1.7, seed)), 0.25 + 0.35 * max(0.0, fbm(p, 1.1, seed + 3))), caps=(True, True))
    L = np.linalg.norm(b - a)
    for i in range(int(L / hooks) + 1):
        c = a + (b - a) * min(0.99, (0.1 + i * hooks) / L)
        tube(g.mat("iron"), [c - out * (r + 0.05) + np.array([0, 0.035, 0]), c - out * (r + 0.004)] + [c + out * math.cos(t) * (r + 0.004) + np.array([0, math.sin(t) * (r + 0.004), 0]) for t in np.linspace(math.pi, TAU, 8)][1:], 0.0045, 5, S(0.22, 0.21, 0.20), caps="flat")
    # the outer edge is rolled
    tube(g.mat("lemez"), [a + out * r, b + out * r], 0.008, 6, worn(mul(col, 1.05), 0.3), caps="flat")


def downpipe(g, top, foot, wall_dir, r=0.040, col=TIN, seed=0.0):
    """From under the gutter back to the wall, down it, and a kick at the foot. wall_dir: towards the wall."""
    top, foot, w = np.asarray(top, float), np.asarray(foot, float), np.asarray(wall_dir, float)
    pts = [top, top - (0, 0.10, 0), top - (0, 0.24, 0) + w, foot + (0, 0.30, 0), foot + (0, 0.16, 0), foot + (0, 0.05, 0) - unit(w) * 0.13]
    from shapes import spline
    P = [pts[0], pts[1]] + list(spline([pts[1], pts[1] * 0.5 + pts[2] * 0.5, pts[2]], 6))[1:] + [pts[3]] + list(spline([pts[3], pts[4], pts[5]], 6))[1:]
    tube(g.mat("lemez"), P, r, 12, lambda i, k, p: worn(mul(col, 0.9 + 0.2 * fbm(p, 2, seed)), 0.25 + 0.4 * max(0.0, fbm(p, 1.6, seed + 2))), caps="flat")
    for t in (0.25, 0.8):
        c = pts[2] * (1 - t) + pts[3] * t
        lathe(g.mat("iron"), [(r + 0.001, -0.012), (r + 0.006, -0.012), (r + 0.006, 0.012), (r + 0.001, 0.012)], 14, S(0.22, 0.21, 0.20), c)


def chimney(g, at, w, d, y0, y1, seed=0.0, tone=LIME):
    """Plastered, with a cap of two brick courses and a tin hood. at (x, z)."""
    x, z = at
    col = lime(tone, seed, y0 - 1.0, 0.45, 0.0)
    soot = lambda p: mix(col(p), S(0.20, 0.18, 0.17), 0.55 * smooth(y1 - 0.75, y1, p[1])) + (1.0,)
    for o, u, W, D in (((x - w / 2, y0, z + d / 2), (1, 0, 0), w, d), ((x + w / 2, y0, z + d / 2), (0, 0, -1), d, w), ((x + w / 2, y0, z - d / 2), (-1, 0, 0), w, d), ((x - w / 2, y0, z - d / 2), (0, 0, 1), d, w)):
        P = Plane(o, u)
        wall(g, P, rect(0.02, 0, W - 0.02, y1 - y0), (), lambda p: (lambda c: (c[0], c[1], c[2], col(p)[3]))(soot(p)), 0.010, 0.25, seed=seed + u[0])
    for sx in (-1, 1):
        for sz in (-1, 1):
            corner(g, (x + sx * w / 2, 0, z + sz * d / 2), (sx, 0, 0), (0, 0, sz), y1 - y0, 0.02, soot, y0, 3, seed)
    rnd = np.random.default_rng(abs(int(seed)) + 7)
    for c in range(3):
        o = 0.035 if c == 1 else 0.012
        W, D, y = w + 2 * o, d + 2 * o, y1 + 0.034 + c * 0.068
        bl = 0.24
        for ax, sgn, L in ((0, 1, W), (0, -1, W), (1, 1, D), (1, -1, D)):
            n = max(1, round(L / bl))
            for i in range(n):
                a = -L / 2 + L * (i + 0.5) / n
                pos = (x + a, y, z + sgn * (D / 2 - 0.055)) if ax == 0 else (x + sgn * (W / 2 - 0.055), y, z + a)
                size = (L / n - 0.008, 0.058, 0.11) if ax == 0 else (0.11, 0.058, L / n - 0.008)
                k = rnd.uniform(0.75, 1.1)
                box(g.mat("cserep"), pos, size, 0.006, rot((0, 1, 0), rnd.normal(0, 0.01)), lambda l, p, k=k: mul(mix(CLAY, S(0.16, 0.13, 0.12), 0.45 + 0.25 * fbm(p, 6, seed)), k))
    box(g.mat("ko"), (x, y1 + 0.215, z), (w + 0.10, 0.045, d + 0.10), 0.008, None, S(0.50, 0.48, 0.44))
    box(g.mat("black"), (x, y1 + 0.245, z), (w - 0.16, 0.03, d - 0.16), 0.004, None, S(0.05, 0.045, 0.04))


# ------------------------------------------------------------------ windows and doors

def paint_on(base, seed=0.0, wear=0.35, foot=None):
    def col(l, p):
        c = mul(base, 0.92 + 0.12 * fbm(p, 5, seed))
        k = wear * (0.35 + 0.9 * max(0.0, fbm(p, 7, seed + 4)))
        if foot is not None:
            k += 0.35 * smooth(0.25, 0.0, p[1] - foot)
        return worn(c, k)
    return col


def window(g, glass, P, w, h, d=-0.12, col=S(0.88, 0.87, 0.80), bars=3, leaves=2, seed=0.0, wear=0.3, style=0.0, sill=True):
    """Casements in an opening w by h whose lower left corner is P's origin, d deep in the wall. The
    panes are one sheet of glass in `glass`: its texture coordinates run 0..1 over the whole window,
    its colour holds the style of the curtain and a number for the house."""
    c = paint_on(col, seed, wear)
    M = P.M
    f = 0.050
    for a, b, W, H in ((f / 2, h / 2, f, h), (w - f / 2, h / 2, f, h), (w / 2, f / 2, w - 2 * f, f), (w / 2, h - f / 2, w - 2 * f, f)):
        box(g.mat("painted"), P(a, b, d), (W, H, 0.070), 0.005, M, c)
    lw = (w - 2 * f) / leaves
    st = 0.038
    for i in range(leaves):
        x0 = f + i * lw
        z = d + 0.012 + 0.002 * i
        for a, b, W, H in ((x0 + st / 2 + 0.001, h / 2, st, h - 2 * f - 0.004), (x0 + lw - st / 2 - 0.001, h / 2, st, h - 2 * f - 0.004),
                           (x0 + lw / 2, f + st / 2 + 0.002, lw - 2 * st, st), (x0 + lw / 2, h - f - st / 2 - 0.002, lw - 2 * st, st)):
            box(g, P(a, b, z), (W, H, 0.044), 0.005, M, c)
        for k in range(1, bars):
            box(g, P(x0 + lw / 2, f + st + (h - 2 * f - 2 * st) * k / bars, z), (lw - 2 * st, 0.020, 0.030), 0.004, M, c)
    if leaves == 2:
        box(g, P(w / 2, h / 2, d + 0.040), (0.030, h - 2 * f - 0.02, 0.016), 0.004, M, c)
        rod(g.mat("iron"), P(w / 2 + 0.002, h * 0.46, d + 0.046), P(w / 2 + 0.002, h * 0.46, d + 0.066), 0.006, None, 8, S(0.30, 0.27, 0.22))
        rod(g, P(w / 2 + 0.002, h * 0.46 + 0.006, d + 0.066), P(w / 2 + 0.002, h * 0.46 - 0.055, d + 0.068), 0.0055, None, 8, S(0.30, 0.27, 0.22))
    if glass is not None:
        q = [glass.vert(P(a, b, d + 0.004), (style, (seed * 0.137) % 1.0, 0.0, 1.0)) for a, b in rect(f * 0.8, f * 0.8, w - f * 0.8, h - f * 0.8)]
        glass.mat("ablak").face(q, [(0, 0), (1, 0), (1, 1), (0, 1)])
        glass.set[len(glass.f) - 1] = True
        if P.n @ np.cross(P.x, P.y) < 0:
            glass.f[-1] = glass.f[-1][::-1]
    if sill:
        box(g.mat("lemez"), P(w / 2, -0.012, d * 0.5 + 0.045), (w + 0.05, 0.012, abs(d) + 0.10), 0.003, M @ rot((1, 0, 0), 0.16), lambda l, p: worn(mul(TIN, 0.9 + 0.2 * fbm(p, 3, seed)), 0.35 + 0.3 * fbm(p, 4, seed)))


def shutter(g, w, h, col, seed=0.0, wear=0.45, slats=True):
    """One leaf of a pair of shutters: its hinge edge along x = 0, reaching to +x, its back on z = 0."""
    c = paint_on(col, seed, wear)
    s, t = 0.062, 0.030
    for a, b, W, H in ((s / 2, h / 2, s, h), (w - s / 2, h / 2, s, h), (w / 2, s / 2 + 0.004, w - 2 * s, s + 0.008), (w / 2, h - s / 2, w - 2 * s, s), (w / 2, h * 0.50, w - 2 * s, s)):
        box(g.mat("painted"), (a, b, t / 2), (W, H, t), 0.004, None, c)
    for y0, y1 in ((s + 0.010, h * 0.50 - s / 2), (h * 0.50 + s / 2, h - s)):
        if slats:
            n = int((y1 - y0) / 0.042)
            for i in range(n):
                y = y0 + (y1 - y0) * (i + 0.5) / n
                box(g, (w / 2, y, t / 2), (w - 2 * s + 0.004, 0.050, 0.007), 0.0015, rot((1, 0, 0), 0.62), c)
        else:
            box(g, (w / 2, (y0 + y1) / 2, t / 2), (w - 2 * s + 0.004, y1 - y0, 0.012), 0.002, None, c)
    for y in (h * 0.14, h * 0.86):
        box(g.mat("iron"), (0.09, y, t + 0.003), (0.20, 0.026, 0.005), 0.0015, None, S(0.16, 0.15, 0.15))
        rod(g, (0.0, y - 0.022, t + 0.004), (0.0, y + 0.022, t + 0.004), 0.008, None, 8, S(0.16, 0.15, 0.15))


def panel_door(g, glass, P, w, h, d=-0.14, col=S(0.30, 0.42, 0.34), seed=0.0, pane=True, wear=0.4, style=0.0, hand=1, posts=(True, True), what="both"):
    """A joiner's door in an opening w by h: frame, leaf with panels, a pane at head height, a latch.
    hand: the handle is on the right (1), on the left (-1), or there is none (0: the leaf that stays
    shut). posts: on which sides the frame has a post; none where two leaves meet. what: only its
    "frame", or only its "leaf" (which then has a back to it as well, for it opens)."""
    old = paint_on(col, seed, wear)
    c = lambda l, p: worn(old(l, p), 1.0 - old(l, p)[3] + 0.10 * smooth(0.22, 0.0, p[1] - P.o[1]))
    M = P.M
    f = 0.062
    fl, fr = f * posts[0], f * posts[1]
    for a, b, W, H in () if what == "leaf" else ((f / 2, h / 2, f, h), (w - f / 2, h / 2, f, h), ((fl + w - fr) / 2, h - f / 2, w - fl - fr, f)):
        if W != f or (posts[0] if a < w / 2 else posts[1]):
            box(g.mat("painted"), P(a, b, d), (W, H, 0.10), 0.006, M, c)
    if what == "frame":
        return
    g.mat("painted")
    x0, x1, y1 = fl + (0.004 if posts[0] else 0.0015), w - fr - (0.004 if posts[1] else 0.0015), h - f - 0.004
    lw, xm = x1 - x0, (x0 + x1) / 2
    z = d - 0.004
    st = 0.105
    mid = h * 0.50
    parts = [(x0 + st / 2, y1 / 2, st, y1 - 0.008), (x1 - st / 2, y1 / 2, st, y1 - 0.008), (xm, 0.10, lw - 2 * st, 0.20), (xm, y1 - st / 2, lw - 2 * st, st), (xm, mid, lw - 2 * st, 0.13)]
    for a, b, W, H in parts:
        box(g, P(a, b, z), (W, H, 0.042), 0.004, M, c)
    lo0, lo1, hi0, hi1 = 0.20, mid - 0.065, mid + 0.065, y1 - st
    pw = lw - 2 * st
    # each panel lies a finger deep between the stiles and rises in its middle
    fields = [(lo0, lo1)] + ([] if pane else [(hi0, hi1)])
    for a0, a1 in fields:
        if what == "leaf":
            box(g, P(xm, (a0 + a1) / 2, z - 0.006), (pw + 0.006, a1 - a0 + 0.006, 0.010), 0.002, M, c)
        rows = []
        for inset, dz in ((-0.003, 0.004), (0.014, 0.004), (0.030, 0.010), (0.052, 0.016), (0.060, 0.0165)):
            q = rect(xm - pw / 2 + inset, a0 + inset, xm + pw / 2 - inset, a1 - inset)
            rows.append([P(u[0] + (v[0] - u[0]) * t / 4, u[1] + (v[1] - u[1]) * t / 4, z + dz) for u, v in zip(q, q[1:] + q[:1]) for t in range(4)])
        s0 = len(g.f)
        loft(g, rows, lambda p, i, k: c(None, p), caps=(False, True))
        g.turn(s0, P.n)
    if pane:
        q = [glass.vert(P(a, b, z - 0.002), (style, (seed * 0.31) % 1.0, 0.0, 1.0)) for a, b in rect(xm - pw / 2 - 0.004, hi0 - 0.004, xm + pw / 2 + 0.004, hi1 + 0.004)]
        glass.mat("ablak").face(q, [(0, 0), (1, 0), (1, 1), (0, 1)])
        glass.set[len(glass.f) - 1] = True
        box(g, P(xm, (hi0 + hi1) / 2, z), (0.022, hi1 - hi0, 0.028), 0.003, M, c)
        box(g, P(xm, (hi0 + hi1) / 2, z), (pw, 0.022, 0.028), 0.003, M, c)
    if hand < 0:                          # the strip that covers the joint between two leaves
        box(g, P(x0 + 0.002, y1 / 2, z + 0.026), (0.040, y1 - 0.012, 0.012), 0.004, M, c)
    if hand == 0:
        return
    ax = x1 - st * 0.45 if hand > 0 else x0 + st * 0.55
    if what == "leaf":
        box(g.mat("iron"), P(ax, mid + 0.02, z - 0.024), (0.040, 0.22, 0.004), 0.0015, M, S(0.20, 0.18, 0.16))
        tube(g, [P(ax, mid + 0.05, z - 0.024), P(ax, mid + 0.05, z - 0.062), P(ax - 0.03 * hand, mid + 0.05, z - 0.070), P(ax - 0.11 * hand, mid + 0.046, z - 0.068)], [0.008, 0.008, 0.008, 0.0065], 8, S(0.36, 0.30, 0.20))
    box(g.mat("iron"), P(ax, mid + 0.02, z + 0.024), (0.040, 0.22, 0.004), 0.0015, M, S(0.20, 0.18, 0.16))
    tube(g, [P(ax, mid + 0.05, z + 0.024), P(ax, mid + 0.05, z + 0.062), P(ax - 0.03 * hand, mid + 0.05, z + 0.070), P(ax - 0.11 * hand, mid + 0.046, z + 0.068)], [0.008, 0.008, 0.008, 0.0065], 8, S(0.36, 0.30, 0.20))
    lathe(g, [(0.0, 0.0), (0.009, 0.0), (0.009, 0.003), (0.0, 0.003)], 10, S(0.05, 0.05, 0.05), P(ax, mid - 0.05, z + 0.026), P.M @ rot((1, 0, 0), math.pi / 2), close=False)


def plank_door(g, P, w, h, d=-0.10, col=LARCH, seed=0.0, n=5, painted=False, wear=0.4, stop=True):
    """Boards on battens, with long strap hinges and a ring. Laths behind them close the joints; stop: it
    shuts against a rebate, so that no light comes past its edges (not for a leaf that stands open)."""
    pw = w / n
    rnd = np.random.default_rng(abs(int(seed * 13)) + 1)
    for i in range(n):
        tone = mul(col, rnd.uniform(0.84, 1.08))
        cc = (lambda q, x, p, t=tone, s=seed + i: worn(mul(mix(t, EARTH, 0.5 * smooth(0.35, 0.0, p[1] - P.o[1])), 0.90 + 0.16 * fbm((p[0] * 9, p[1] * 1.2, p[2] * 9), 1.6, s)), wear * (0.3 + 0.6 * smooth(0.5, 0.0, p[1] - P.o[1])) if painted else 0.0))
        board(g.mat("fal" if painted else "beam"), P((i + 0.5) * pw, 0.015, d), P((i + 0.5) * pw, h - 0.01, d), pw - 0.006, 0.030, P.x, cc, 0.0035, 3, 0.002, seed + i)
    dark = mul(col, 0.42)
    for i in range(1, n):
        box(g.mat("fal" if painted else "beam"), P(i * pw, h / 2 + 0.002, d - 0.0175), (0.026, h - 0.03, 0.006), 0.0012, P.M, dark)
    for y in (h * 0.17, h * 0.80):
        box(g, P(w / 2, y, d - 0.029), (w - 0.05, 0.085, 0.018), 0.003, P.M, dark)
    if stop:
        for a, b, W, H in ((0.006, h / 2, 0.050, h + 0.03), (w - 0.006, h / 2, 0.050, h + 0.03), (w / 2, h, w, 0.050), (w / 2, 0.006, w, 0.040)):
            box(g, P(a, b, d - 0.0235), (W, H, 0.012), 0.002, P.M, dark)
    for y in (h * 0.17, h * 0.80):
        tube(g.mat("iron"), [P(0.01, y, d + 0.020), P(w * 0.55, y, d + 0.020), P(w * 0.70, y, d + 0.019)], [0.020, 0.013, 0.004], 6, S(0.15, 0.14, 0.14), ry=[0.004, 0.004, 0.002], up=P.n)
        for k in (0.10, 0.30, 0.50):
            from shapes import screw
            screw(g, P(w * k, y, d + 0.022), P.n, 0.009, S(0.13, 0.12, 0.12))
    ring = [P(w * 0.88 + 0.035 * math.cos(t), h * 0.48 - 0.035 + 0.035 * math.sin(t), d + 0.026) for t in np.linspace(0, TAU, 16, endpoint=False)]
    tube(g, ring, 0.005, 6, S(0.17, 0.16, 0.15), closed=True)
    box(g, P(w * 0.88, h * 0.48, d + 0.018), (0.05, 0.07, 0.006), 0.002, P.M, S(0.17, 0.16, 0.15))


# ------------------------------------------------------------------ stones

def stone(g, c, size, M=None, col=S(0.62, 0.58, 0.50), seed=0.0, rough=0.10, bev=0.22, mat="ko", n=2, moss=0.0, face=None):
    """A hewn block, no two alike: a box with worn edges and a slightly lumpy face. face: only the side
    looking that way (local axis, sign) and its bevels are made; the rest is buried in the wall."""
    M = np.eye(3) if M is None else np.asarray(M, float)
    c = np.asarray(c, float)
    h = np.asarray(size, float) / 2
    b = min(h) * bev * 1.6
    g.mat(mat)
    ax, sgn = face if face else (2, 1)
    u, v = (ax + 1) % 3, (ax + 2) % 3
    rnd = np.random.default_rng(int(abs(seed) * 1009) % 100000)
    j = rnd.uniform(-1, 1, (4, 2)) * min(h[u], h[v]) * rough
    corners = np.array([(-h[u], -h[v]), (h[u], -h[v]), (h[u], h[v]), (-h[u], h[v])]) + j
    tone = mul(col, rnd.uniform(0.82, 1.14))
    tone = mix(tone, mul(S(0.70, 0.60, 0.44), 0.95), 0.25 * rnd.random())

    def ring(k, m):
        """m points a side, the outline shrunk by k."""
        q = corners * (1 - k / np.array([h[u], h[v]]))
        out = []
        for i in range(4):
            a, d = q[i], q[(i + 1) % 4]
            for t in range(m):
                p = a + (d - a) * t / m
                # round the corners off
                s = t / m
                r = 0.10 * min(h[u], h[v]) * max(0.0, 1 - min(s, 1 - s) * m * 0.9)
                p = p * (1 - r / (np.linalg.norm(p) + 1e-9))
                out.append(p)
        return out
    m = n + 1
    loops = [(ring(0.0, m), -h[ax] * 0.9), (ring(0.0, m), h[ax] - b), (ring(b * 0.35, m), h[ax] - b * 0.32), (ring(b * 1.1, m), h[ax])]
    rows = []
    u0, v0 = rnd.uniform(0, 1, 2)
    uvs = []
    for k, (l, z) in enumerate(loops):
        row, uv = [], []
        for p in l:
            q = np.zeros(3)
            q[u], q[v], q[ax] = p[0], p[1], z * sgn
            w = M @ q + c
            if k == 3:
                w = w + M[:, ax] * sgn * 0.10 * b * fbm(w, 9.0, seed)
            wet = mix(tone, MOSS, moss * smooth(-0.1, 0.5, fbm(w, 2.6, 5.0) + 0.3 * (w[1] - c[1]) / h[1]) * (0.9 if k < 3 else 0.55))
            row.append(g.vert(w, mul(wet, (0.52, 0.72, 0.95, 1.0)[k] * (0.94 + 0.12 * fbm(w, 5, seed)))))
            uv.append((u0 + p[0], v0 + p[1] + (0.0 if k > 1 else 0.05 * (2 - k))))
        rows.append(row)
        uvs.append(uv)
    N = 4 * m
    s0 = len(g.f)
    for k in range(3):
        for i in range(N):
            q = (i + 1) % N
            g.face((rows[k][i], rows[k][q], rows[k + 1][q], rows[k + 1][i]), [uvs[k][i], uvs[k][q], uvs[k + 1][q], uvs[k + 1][i]])
    mid = np.zeros(3)
    mid[ax] = sgn * h[ax] * (1.0 + 0.06 * rnd.random())
    mw = M @ mid + c
    i0 = g.vert(mw, tone)
    for i in range(N):
        g.face((rows[3][i], rows[3][(i + 1) % N], i0), [uvs[3][i], uvs[3][(i + 1) % N], (u0, v0)])
    inner = c - M[:, ax] * sgn * h[ax] * 0.8
    g.turn(s0, lambda p: p - inner)


def courses(x0, x1, y0, y1, seed=0, row=(0.16, 0.26), length=(0.24, 0.52)):
    """Rubble laid in rough courses: (x, y, w, h) of every stone filling a rectangle."""
    rnd = np.random.default_rng(seed)
    out = []
    y = y0
    while y < y1 - 0.02:
        h = min(rnd.uniform(*row), y1 - y)
        if y1 - y - h < row[0] * 0.6:
            h = y1 - y
        x = x0 - rnd.uniform(0, length[0])
        while x < x1:
            w = rnd.uniform(*length)
            a, b = max(x, x0), min(x + w, x1)
            if x1 - b < length[0] * 0.45:
                b = x1
            if b - a > 0.07:
                if h > 0.20 and rnd.random() < 0.18 and b - a < 0.36:       # two flat ones over each other
                    k = rnd.uniform(0.4, 0.6)
                    out.append(((a + b) / 2, y + h * k / 2, b - a, h * k))
                    out.append(((a + b) / 2, y + h * (k + (1 - k) / 2), b - a, h * (1 - k)))
                else:
                    out.append(((a + b) / 2, y + h / 2, b - a, h))
            x = b if b >= x1 else x + w
            if b >= x1:
                break
        y += h
    return out


def run(g, P, path, prof, col, mat="vakolat", seed=0.0, ends=True):
    """A moulding along any line drawn on a wall: path [(a, b) ...], prof [(out, height) ...] measured
    square to the line. Its mitres follow the line's corners."""
    Q = np.asarray(path, float)
    d0 = np.diff(Q, axis=0)
    d0 /= np.linalg.norm(d0, axis=1, keepdims=True)
    N = np.stack([-d0[:, 1], d0[:, 0]], 1)
    n = np.vstack([N[:1], N[:-1] + N[1:], N[-1:]])
    n[1:-1] /= np.maximum((n[1:-1] ** 2).sum(1, keepdims=True), 0.5) / 2.0
    s = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(Q, axis=0), axis=1))])
    v = np.concatenate([[0], np.cumsum([math.dist(a, b) for a, b in zip(prof, prof[1:])])])
    g.mat(mat)
    s0 = len(g.f)
    rows = [[g.vert(P(q[0] + m[0] * h, q[1] + m[1] * h, o), col(P(q[0] + m[0] * h, q[1] + m[1] * h, o))) for o, h in prof] for q, m in zip(Q, n)]
    for i in range(len(Q) - 1):
        for k in range(len(prof) - 1):
            s1 = len(g.f)
            g.face((rows[i][k], rows[i + 1][k], rows[i + 1][k + 1], rows[i][k + 1]), [(seed + s[i + a], seed + v[k + b]) for a, b in ((0, 0), (1, 0), (1, 1), (0, 1))])
            hm = np.mean([h for _, h in prof])
            c = P(*((Q[i] + Q[i + 1]) / 2 + N[i] * hm), -0.35)
            g.turn(s1, lambda m, c=c, i=i: (m - c) - (P.x * d0[i][0] + P.y * d0[i][1]) * ((m - c) @ (P.x * d0[i][0] + P.y * d0[i][1])))
    if ends:
        for i, k in ((0, -1.0), (len(Q) - 1, 1.0)):
            s1 = len(g.f)
            q = [g.vert(P(Q[i][0] + n[i][0] * h, Q[i][1] + n[i][1] * h, o), col(P(Q[i][0], Q[i][1] + h, o))) for o, h in [(-0.01, prof[0][1])] + list(prof) + [(-0.01, prof[-1][1])]]
            g.face(q)
            g.turn(s1, (P.x * d0[max(0, i - 1)][0] + P.y * d0[max(0, i - 1)][1]) * k)
