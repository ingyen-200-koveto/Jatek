"""The picker's own wardrobe as it is worn: everything the Karakter screen offers besides the raincoat
(worn.py), the boots (boots.py) and the hats (hats.py). Made the same way and on the same materials.

  triko()     a ribbed vest                       pulcsi(), kapucni(up)  a hooded jumper and its hood
  ing()       a flannel shirt, sleeves rolled up  melleny()              a reflecting waistcoat, a T-shirt
  nadrag(kind, low)   jeans, shorts and dungarees; low = worn over shoes, else tucked into boots
  kant(top)   the dungarees' bib and braces, one cut to lie on each top
  tornacipo(side), szandal(side)       hatizsak()       sal(thick)

Game axes: x to the character's left, y up, z out of its face, the ground at y = 0. Angles round the
body start at the front and go towards its left arm.
"""
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np
from mathutils.bvhtree import BVHTree

import boots
from boots import NR, skin_point
from shapes import TAU, S, box, edge_dist, fbm, lay, loft, mesh2d, mix, smooth, spline, tube, turned, unit
from soft import sheet as cloth
from worn import BELLY, DYE, FLAT, NA, STEP, TOP, Cloth, Worn, arm_line, body_r, button, creases, dim, key, ring, sheet, skirt, stud

R = 0.27                                     # metres of cloth to a radian, near enough all over
WHITE = S(0.90, 0.89, 0.85) + (0.0,)
CREAM = S(0.86, 0.81, 0.68) + (0.0,)
RUBBER = S(0.88, 0.87, 0.82) + (0.0,)
DARK = S(0.075, 0.075, 0.08) + (0.0,)
BRASS = S(0.80, 0.62, 0.30)
THREAD = S(0.78, 0.47, 0.13) + (0.0,)        # the orange that jeans are sewn with
LEA = S(0.42, 0.24, 0.12)
TAPE = S(0.86, 0.88, 0.86)

near = lambda a: (a + math.pi) % TAU - math.pi


class Fit(Cloth):
    """A garment that lies closer than a coat: off its height over the skin, hang how straight it falls
    below the belly (0 follows it in, 1 falls plumb), tail how much higher the hem is at the sides, bulge
    (height, width, depth) where it sags over a band."""

    def __init__(self, hem, off, hang=0.5, seed=0, tail=0.0, bulge=None, folds=1.0):
        self.tier = 0
        self.hem, self.o, self.hang, self.seed, self.tail, self.bulge, self.k = hem, off, hang, seed, tail, bulge, folds
        rnd = random.Random(31 + seed)
        self.folds = [(0.30 + (TAU - 0.6) * k / 8 + rnd.uniform(-0.14, 0.14), rnd.uniform(0.075, 0.120), rnd.uniform(0.0035, 0.0070) * folds,
                       rnd.uniform(-0.05, 0.30), rnd.uniform(-0.12, 0.12)) for k in range(9)]
        ys = np.concatenate([np.linspace(TOP, BELLY, 200), np.linspace(BELLY, hem, 120)[1:]])
        rs = np.array([self.base(y) for y in ys])
        s = np.concatenate([[0], np.cumsum(np.hypot(np.diff(ys), np.diff(rs)))])
        n = int(round(s[-1] / STEP))
        self.s = np.linspace(0, s[-1], n + 1)
        self.P = np.array([[self.place(TAU * i / NA, float(np.interp(q, s, ys))) for i in range(NA)] for q in self.s])
        da = np.roll(self.P, -1, 1) - np.roll(self.P, 1, 1)
        N = np.cross(np.gradient(self.P, axis=0), da)
        self.N = N / np.linalg.norm(N, axis=2, keepdims=True)
        if np.sum(self.N * self.P * np.array([1, 0, 1])) < 0:
            self.N = -self.N

    def base(self, y):
        r = body_r(max(y, BELLY))
        if y < BELLY:
            r += (body_r(max(y, 0.31)) - r) * (1.0 - self.hang)
        return r + self.o

    def place(self, a, y):
        r = self.base(y)
        si, co = math.sin(a), math.cos(a)
        u = (BELLY - y) / (BELLY - self.hem)
        v = max(0.0, u)
        lift = 0.0
        if u > -0.3 and self.k:
            f = 0.0
            g = lambda q: math.exp(-abs(q) ** 1.8)
            for (c, w, d, up, lean) in self.folds:
                k = smooth(up - 0.25, 1.05, u)
                if k > 0:
                    x = near(a - c - lean * v)
                    f += d * k * (g(x / w) - 0.5 * g((x - 1.75 * w) / (0.8 * w)) - 0.5 * g((x + 1.75 * w) / (0.8 * w)))
            r += f * (1.0 - 0.55 * smooth(0.80, 0.98, abs(si)))
            r -= 0.010 * self.hang * smooth(0.0, 0.42, u) * smooth(0.72, 0.97, abs(si))
        for sx in (-1, 1):                    # pulled out of the armpits
            dx, dy = near(a - sx * math.pi / 2) * R, y - 0.685
            q = math.hypot(dx, dy)
            if q < 0.19 and dy < 0.10:
                r += 0.0026 * self.k * smooth(0.185, 0.085, q) * smooth(0.035, 0.075, q) * math.sin(math.atan2(dx, -dy) * 7.0 + sx * 0.8 + q * 9 + self.seed)
        if self.bulge:
            y0, w, d = self.bulge
            r += d * math.exp(-((y - y0) / w) ** 2) * (1.0 + 0.55 * fbm((si, 0.0, co), 3.2, 7 + self.seed))
            # and a softer roll or two above it
            r += 0.30 * d * math.sin((y - y0) * 88.0 + 1.6 * math.sin(2 * a + self.seed) + 0.9 * math.sin(3 * a)) * smooth(y0 + 0.015, y0 + 0.045, y) * smooth(y0 + 0.17, y0 + 0.07, y)
        r += 0.0011 * fbm((si, y * 3.0, co), 2.6, 4 + self.seed) * smooth(0.87, 0.80, y)
        if self.tail:
            lift = self.tail * si * si * smooth(-0.2, 1.0, u)
        return np.array([si * r, y + lift, co * r * FLAT])

    def put(self, a, y, off=0.0):
        """The place at an angle and a height, also a little above the neckline."""
        p, n = self.at(a % TAU, self.down(y, a), off)
        over = y - TOP
        if over > 0:
            d = body_r(y) - body_r(TOP)
            p = p + np.array([math.sin(a) * d, over, math.cos(a) * d * FLAT])
        return p, n


# How each top lies; the braces, the straps and the scarf are fitted on the same shapes.
FITS = {
    "triko": dict(hem=0.402, off=0.0115, hang=0.42, seed=1, folds=0.8),
    "pulcsi": dict(hem=0.394, off=0.0195, hang=0.60, seed=2, bulge=(0.430, 0.026, 0.0115), folds=0.25),
    "ing": dict(hem=0.372, off=0.0165, hang=0.62, seed=3, tail=0.026),
    "melleny": dict(hem=0.404, off=0.0240, hang=0.80, seed=4, folds=0.7),
}
_fits = {}


def fit(top):
    if top not in _fits:
        _fits[top] = Fit(**FITS[top])
    return _fits[top]


# --- sewing ----------------------------------------------------------------------------------------

def shaded(C, base=DYE, dirt=0.0):
    """The cloth's colour: uneven, darker in the bottoms of its folds and under the belly."""
    def tone(p, b=base, k0=1.0):
        k = k0 * (1.0 + 0.05 * fbm(p, 11, 2))
        y = p[1]
        if y < BELLY:
            r = math.hypot(p[0], p[2] / FLAT)
            k *= 1.0 - 0.26 * smooth(0.004, -0.008, r - C.base(y)) * smooth(BELLY, 0.42, y) - 0.16 * smooth(0.46, C.hem, y)
        c = dim(b, k)
        if dirt:
            c = mix(c, S(0.30, 0.22, 0.14) + (0.0,), dirt * smooth(0.05, 0.55, fbm(p, 26, 5) + 0.6 * smooth(C.hem + 0.09, C.hem, y) - 0.45))
        return c
    return tone


def wrap(g, C, tone, lin, u=1.0):
    """The garment round the body in one piece, its hem turned up inside, and the dark under it."""
    n = len(C.s)
    rows = [[g.vert(C.P[j, i], tone(C.P[j, i])) for i in range(NA)] for j in range(n)]
    uv = lambda i, j: (TAU * i / NA * 0.28 * u, C.s[min(j, n - 1)])
    for j in range(n - 1):
        for i in range(NA):
            k = (i + 1) % NA
            o = (i + NA // 2) % NA             # the texture's seam runs down the back
            g.face((rows[j][k], rows[j][i], rows[j + 1][i], rows[j + 1][k]), [uv(o + 1, j), uv(o, j), uv(o, j + 1), uv(o + 1, j + 1)])
    under(g, rows[-1], [C.P[n - 1, i] for i in range(NA)], [C.N[n - 1, i] for i in range(NA)], [C.P[max(0, n - 6), i] for i in range(NA)], lin)
    g.mark(skirt)


def under(g, edge, P, N, up, lin, cy=0.10):
    """The inside one sees from below: edge the vertices of the hem, P and N their places and normals, up
    places a hand higher."""
    m = len(edge)
    prev = edge
    for fn, c in ((lambda i: P[i] - N[i] * 0.0016 - np.array([0, 0.0016, 0]), dim(DYE, 0.70)), (lambda i: P[i] - N[i] * 0.0045, dim(DYE, 0.42)),
                  (lambda i: up[i] - N[i] * 0.0065, dim(lin, 0.30))):
        cur = [g.vert(fn(i), c) for i in range(m)]
        for i in range(m):
            k = (i + 1) % m
            g.face((prev[k], prev[i], cur[i], cur[k]), [(i * 0.012 + 0.012, 0), (i * 0.012, 0), (i * 0.012, 0.01), (i * 0.012 + 0.012, 0.01)])
        prev = cur
    mid = g.vert((0, float(np.mean([p[1] for p in P])) + cy, 0), dim(lin, 0.08))
    for i in range(m):
        g.face((prev[(i + 1) % m], prev[i], mid), [(0, 0), (0.01, 0), (0.005, 0.01)])


def cut(g, C, lo, hi, neck, hem, holes, tone, lift=0.0, step=0.0125):
    """A piece cut out flat and wrapped round: from angle lo to hi, up to neck(a) and down to hem(a), with
    round holes (angle, height, half width, half height)."""
    n = int(round((hi - lo) * R / step))
    A = np.linspace(lo, hi, n + 1)
    side = lambda a: np.linspace(hem(a), neck(a), 35)[1:-1]
    top = [(a * R, neck(a)) for a in A[::-1]]
    outline = [(a * R, hem(a)) for a in A] + [(hi * R, y) for y in side(hi)] + top + [(lo * R, y) for y in side(lo)[::-1]]
    H = [[(a * R + rx * math.cos(t), cy + ry * math.sin(t)) for t in np.linspace(0, TAU, 48, endpoint=False)] for a, cy, rx, ry in holes]
    y0, y1 = min(hem(a) for a in A), max(neck(a) for a in A)
    pts = [(lo * R + step * (i + 0.5 * (j % 2)), y0 + step * 0.92 * j) for j in range(int((y1 - y0) / step / 0.92) + 1) for i in range(n + 2)]
    m = mesh2d(outline, H, pts, gap=step * 0.45)
    f0 = len(g.f)
    ids = lay(g, m, lambda x, y: C.put(x / R, y, lift)[0], lambda p, x, y: tone(p))
    if hi - lo > TAU - 1e-3:                  # sewn together at the back
        twin = {round(float(y), 5): ids[k] for k, (x, y) in enumerate(m[0]) if abs(x - lo * R) < 1e-6}
        swap = {ids[k]: twin[round(float(y), 5)] for k, (x, y) in enumerate(m[0]) if abs(x - hi * R) < 1e-6 and round(float(y), 5) in twin}
        for i in range(f0, len(g.f)):
            g.f[i] = tuple(swap.get(q, q) for q in g.f[i])


BIND = [(-0.0066, -0.0010, 0.50), (-0.0064, 0.0018, 0.80), (-0.0032, 0.0033, 1.0), (0.0032, 0.0033, 1.0), (0.0064, 0.0018, 0.80), (0.0066, -0.0010, 0.50)]
FLATBAND = lambda w, h: [(-w / 2, -0.0010, 0.50), (-w / 2 + 0.0003, h * 0.72, 0.78), (-w / 2 + 0.0016, h, 1.0), (-w / 2 + 0.0042, h, 1.0), (-w / 2 + 0.0050, h * 0.86, 0.66), (-w / 2 + 0.0058, h, 1.0),
                         (0.0, h * 1.03, 1.0), (w / 2 - 0.0058, h, 1.0), (w / 2 - 0.0050, h * 0.86, 0.66), (w / 2 - 0.0042, h, 1.0), (w / 2 - 0.0016, h, 1.0), (w / 2 - 0.0003, h * 0.72, 0.78), (w / 2, -0.0010, 0.50)]


def strip(g, C, path, sec, col=DYE, closed=False, lift=0.0, ends=True):
    """A band laid along a path on the cloth: path [(angle, height)], sec its section from right to left
    [(across, height over the cloth, shade)]; lift a number or fn(place along 0..1)."""
    n = len(path)
    rows, us, d = [], [], 0.0
    for i, (a, y) in enumerate(path):
        p0 = path[i - 1] if i > 0 or closed else path[i]
        p1 = path[(i + 1) % n] if i < n - 1 or closed else path[i]
        du, dv = near(p1[0] - p0[0]) * R, p1[1] - p0[1]
        L = math.hypot(du, dv)
        nx, ny = -dv / L, du / L
        d += L * (0.5 if 0 < i < n - 1 or closed else 1.0)
        o = lift(i / max(1, n - 1)) if callable(lift) else lift
        row = []
        for w, h, k in sec:
            if ends and not closed and i in (0, n - 1):
                h = min(h, 0.0) - 0.0012
                k = k * 0.6
            q, _ = C.put(a + nx * w / R, y + ny * w, h + (o if h > -0.0005 else 0.0))
            c = col(i / max(1, n - 1), w, q) if callable(col) else col
            row.append(g.vert(q, dim(c, k)))
        rows.append(row)
        us.append(d)
    for i in range(n if closed else n - 1):
        k = (i + 1) % n
        for q in range(len(sec) - 1):
            u1 = us[k] if k else us[i] + (us[1] - us[0] if n > 1 else 0.01)
            g.face((rows[i][q], rows[k][q], rows[k][q + 1], rows[i][q + 1]), [(us[i], sec[q][0]), (u1, sec[q][0]), (u1, sec[q + 1][0]), (us[i], sec[q + 1][0])])


def stitches(g, C, path, col=THREAD, off=0.0012, dash=0.0062, gap=0.0042, w=0.0017):
    """A row of stitches along a path on the cloth."""
    P = [np.array([a * R, y]) for a, y in path]
    acc, s = [0.0], 0.0
    for p, q in zip(P, P[1:]):
        s += float(np.linalg.norm(q - p))
        acc.append(s)
    P = np.array(P)
    at = lambda t: (float(np.interp(t, acc, P[:, 0])), float(np.interp(t, acc, P[:, 1])))
    t = gap
    while t + dash < s:
        (x0, y0), (x1, y1) = at(t), at(t + dash)
        L = math.hypot(x1 - x0, y1 - y0) or 1.0
        nx, ny = -(y1 - y0) / L * w / 2, (x1 - x0) / L * w / 2
        q = [g.vert(C.put(x / R, y, off)[0], col) for x, y in ((x0 - nx, y0 - ny), (x1 - nx, y1 - ny), (x1 + nx, y1 + ny), (x0 + nx, y0 + ny))]
        g.face(q, [(0, 0), (dash, 0), (dash, w), (0, w)])
        t += dash + gap


def arm(g, sx, ss, shape, col, seg=24, u=0.0165 * 22):
    """Cloth round the arm (worn.limb with its seam on the inside): u the metres of cloth round it."""
    rows, us = [], []
    for j, s in enumerate(ss):
        row = []
        for i in range(seg):
            a = TAU * i / seg + math.pi
            p, _ = ring(sx, s, a, shape(s, a, j))
            row.append(g.vert(p, col(s, a, p) if callable(col) else col))
        rows.append(row)
        us.append(s * 0.175)
    for j in range(len(ss) - 1):
        for i in range(seg):
            k = (i + 1) % seg
            f = (rows[j][i], rows[j][k], rows[j + 1][k], rows[j + 1][i])
            t = [(i / seg * u, us[j]), ((i + 1) / seg * u, us[j]), ((i + 1) / seg * u, us[j + 1]), (i / seg * u, us[j + 1])]
            g.face(f if sx > 0 else f[::-1], t if sx > 0 else t[::-1])
    return rows


def ribs(g, sx, s0, s1, r0, r1, n=26, deep=0.0013, col=DYE):
    """A knitted cuff: ribs that run along the arm, rounded off at its end and turned in."""
    ss = [s0, s0 + 0.012, s0 + 0.04] + list(np.linspace(s0 + 0.08, s1 - 0.03, 4)) + [s1 - 0.008, s1, s1 - 0.002, s1 - 0.07]
    hs = [-0.006, 0.0, 0.0016, 0.0010, 0.0004, 0.0004, 0.0014, 0.0008, -0.0016, -0.0052, -0.0085]
    ks = [0.5, 0.8, 1.0, 1.0, 1.0, 1.0, 1.0, 0.92, 0.72, 0.4, 0.15]
    rr = lambda s: r0 + (r1 - r0) * (s - s0) / (s1 - s0)
    arm(g, sx, ss, lambda s, a, j: rr(s) + hs[j] + deep * math.cos(a * n), lambda s, a, p: dim(col, (0.80 + 0.20 * math.cos(a * n))), seg=n * 3)
    return rr


def paint_rows(g, rows, ks):
    for row, k in zip(rows, ks):
        for i in row:
            g.c[i] = dim(g.c[i], k)


# --- tops ------------------------------------------------------------------------------------------

def triko():
    """A vest with rounded armholes, its edges bound with a ribbed band, the hem sewn with two threads."""
    C = fit("triko")
    g = Worn()
    g.mat("pamut")
    tone = shaded(C)
    neck = lambda a: 0.876 - 0.098 * math.exp(-(abs(near(a)) / 0.52) ** 2.6) - 0.030 * math.exp(-((math.pi - abs(near(a))) / 0.62) ** 2.6)
    HOLE = (0.737, 0.090, 0.096)
    cut(g, C, -math.pi, math.pi, neck, lambda a: C.hem, [(sx * math.pi / 2,) + HOLE for sx in (-1, 1)], tone)
    m = NA
    low = [C.put(TAU * i / m, C.hem) for i in range(m)]
    edge = [g.vert(p, tone(p)) for p, _ in low]
    under(g, edge, [p for p, _ in low], [n for _, n in low], [C.put(TAU * i / m, C.hem + 0.05)[0] for i in range(m)], S(0.35, 0.34, 0.32) + (0.0,))
    g.mark(skirt)
    for sx in (-1, 1):
        cy, rx, ry = HOLE
        strip(g, C, [(sx * math.pi / 2 + (rx - 0.001) * math.cos(t) / R, cy + (ry - 0.001) * math.sin(t)) for t in np.linspace(0, TAU, 60, endpoint=False)], BIND, dim(DYE, 0.88), closed=True)
    strip(g, C, [(a, neck(a) - 0.003) for a in np.linspace(-math.pi, math.pi, 140, endpoint=False)], BIND, dim(DYE, 0.88), closed=True)
    for y in (C.hem + 0.016, C.hem + 0.021):
        strip(g, C, [(TAU * i / 132, y) for i in range(132)], [(-0.0013, -0.0006, 0.9), (0.0, 0.0010, 0.72), (0.0013, -0.0006, 0.9)], DYE, closed=True)
    g.mark(skirt)
    return g


def pulcsi():
    """A thick jumper: ribbed at the hem and the wrists, sagging over both, a pocket in front one can put
    both hands into. Its hood is a mesh of its own (kapucni)."""
    C = fit("pulcsi")
    g = Worn()
    g.mat("kotott")
    tone = shaded(C)
    wrap(g, C, tone, S(0.30, 0.29, 0.28) + (0.0,))
    # the ribbed band that holds it at the hips
    n = 88
    seg = n * 3
    ys = [C.hem + 0.014, C.hem + 0.004, C.hem - 0.006, C.hem - 0.020, C.hem - 0.032, C.hem - 0.037, C.hem - 0.038, C.hem - 0.034, C.hem - 0.010]
    hs = [-0.006, 0.0005, 0.0034, 0.0036, 0.0036, 0.0022, -0.0010, -0.0044, -0.0070]
    ks = [0.35, 0.6, 0.95, 1.0, 1.0, 0.85, 0.6, 0.35, 0.15]
    r = lambda y: C.base(C.hem) - 0.0065 - (C.hem - y) * 0.42
    rows = []
    for j, y in enumerate(ys):
        row = []
        for i in range(seg):
            a = TAU * i / seg
            w = r(y) + hs[j] + 0.0013 * math.cos(a * n) * (j < 7)
            p = np.array([math.sin(a) * w, y, math.cos(a) * w * FLAT])
            row.append(g.vert(p, dim(DYE, ks[j] * (0.80 + 0.20 * math.cos(a * n)) * (1.0 - 0.16 * smooth(0.46, 0.36, y)))))
        rows.append(row)
    for j in range(len(ys) - 1):
        for i in range(seg):
            k = (i + 1) % seg
            g.face((rows[j][k], rows[j][i], rows[j + 1][i], rows[j + 1][k]), [((i + 1) * 0.0063, ys[j]), (i * 0.0063, ys[j]), (i * 0.0063, ys[j + 1]), ((i + 1) * 0.0063, ys[j + 1])])
    g.mark(skirt)
    # the pocket: narrower at the top, its slanting sides open
    y1, y0 = 0.590, 0.462
    s1, s0 = C.down(y1, 0.0), C.down(y0, 0.0)
    half = lambda v: 0.36 + 0.28 * smooth(0.18, 0.92, v)
    sheet(g, C, lambda u, v: ((2 * u - 1) * (half(v) + 0.030), s1 + 0.020 + (s0 - s1 - 0.022) * v), 20, 12, 0.0008, lambda a, s, p: dim(DARK, 0.6), seam=False, sides=(1, 1, 1, 1))
    sheet(g, C, lambda u, v: ((2 * u - 1) * half(v), s1 + (s0 - s1) * v), 24, 14,
          lambda a, s: 0.0052 + 0.0042 * smooth(0.30, 0.56, abs(a)) * math.sin(math.pi * min(1.0, max(0.0, (s - s1) / (s0 - s1)))), lambda a, s, p: tone(p), sides=(1, 1, 1, 1))
    for sx in (1, -1):                        # the bands along its openings
        strip(g, C, [(sx * half(v), y1 + (y0 - y1) * v) for v in np.linspace(0.12, 0.96, 18)], BIND, dim(DYE, 0.86), lift=lambda t: 0.0050 + 0.0036 * math.sin(math.pi * t))
    g.mark(skirt)
    for sx in (1, -1):
        sd = 0.4 if sx > 0 else 2.9
        side = "arm.L" if sx > 0 else "arm.R"
        shape = ((0.0, 0.0655), (0.5, 0.0625), (1.0, 0.0575), (1.35, 0.0560), (1.58, 0.0545), (1.66, 0.0430))
        rr = lambda s, a, j=0: (key(s, shape) + creases(s, a, 1.15 if s < 1.5 else 0.3, sd) + 0.0040 * math.exp(-((s - 1.53) / 0.045) ** 2) * (1 + 0.5 * math.sin(3 * a + sd))
                                - 0.0026 * math.exp(-((s - 1.42) / 0.03) ** 2) + 0.0020 * math.exp(-((s - 1.33) / 0.035) ** 2))
        arm(g, sx, list(np.linspace(0.0, 1.66, 46)), rr, lambda s, a, p: dim(DYE, (1.0 - 0.10 * smooth(0.25, 0.0, s) + 0.05 * fbm(p, 14, 3)) * (1.0 - 0.35 * smooth(1.60, 1.66, s))), seg=26)
        ribs(g, sx, 1.60, 1.83, 0.0415, 0.0405)
        g.mark(side)
    return g


def kapucni(up=True):
    """The jumper's hood lying on the back, or, when something else hangs there, only its thick edge."""
    C = fit("pulcsi")
    g = Worn()
    g.mat("kotott")
    y0 = 0.836
    slim = [(-0.004, -0.030), (0.0040, -0.026), (0.0110, -0.012), (0.0145, 0.004), (0.0150, 0.020), (0.0125, 0.033), (0.0070, 0.0395), (0.0010, 0.0385), (-0.0030, 0.031),
            (-0.0050, 0.020), (-0.0060, 0.008), (-0.0080, 0.000), (-0.0160, -0.004), (-0.0260, -0.004)]
    bag = [(-0.004, -0.104), (0.0280, -0.112), (0.0640, -0.092), (0.0880, -0.050), (0.0960, 0.000), (0.0910, 0.042), (0.0800, 0.063), (0.0690, 0.0640), (0.0620, 0.050),
           (0.0590, 0.026), (0.0540, 0.004), (0.0430, -0.012), (0.0160, -0.010), (-0.0260, 0.010)]
    lin = S(0.52, 0.50, 0.46) + (0.0,)
    N = 88
    lo, hi = -0.115, TAU + 0.10
    shade = [0.60, 0.80, 0.95, 1.0, 1.0, 1.0, 0.97, 0.80, 0.70, 0.60, 0.50, 0.40, 0.30, 0.22]
    rows, uv = [], []
    for i in range(N + 1):
        t = i / N
        a = lo + (hi - lo) * t
        b = abs(near(a))
        k = smooth(1.20, 2.35, b) if up else 0.0
        dip = -0.034 * (1 - smooth(0.05, 1.25, b))           # it meets low under the chin
        end = 0.45 + 0.55 * smooth(0.0, 0.045, min(t, 1 - t))
        p0, _ = C.put(a, y0)
        d = np.array([math.sin(a), 0.0, math.cos(a) * FLAT])
        over = 0.0085 * smooth(0.955, 1.0, t)                # one side lies over the other
        row, ur = [], []
        for q, ((ox, oy), (hx, hy)) in enumerate(zip(slim, bag)):
            o, h = ox + (hx - ox) * k, oy + (hy - oy) * k
            if k > 0:
                w = math.sin(q / 13 * math.pi)
                pt = math.exp(-((b - math.pi) / 0.34) ** 2) * k
                o += k * w * (0.0070 * math.sin(a * 8.0 + 1.0) + 0.0045 * math.sin(a * 13.0 + q * 0.5)) + 0.016 * pt * (1 if q < 7 else 0.6)
                h += k * w * 0.0065 * math.sin(a * 6.0 + 2.0) - 0.022 * pt * smooth(6, 2, q) + 0.010 * pt * (4 < q < 9)
            else:
                o += 0.0012 * math.sin(a * 10.0 + q * 0.4)
            h = h * (1.0 if h < 0 else end) + dip
            o = (o if o < 0 else o * end) + over
            y = p0[1] + h
            low = max(0.0, C.base(max(y, BELLY)) - C.base(y0)) if q < 8 else 0.0
            p = np.array([p0[0], 0, p0[2]]) + d * (o + low) + np.array([0, y, 0])
            f = shade[q] * (1.0 - 0.25 * k * (q in (10, 11, 12, 13)) + 0.04 * fbm(p, 14, 6)) * (0.86 if q == 5 else 1.0)
            row.append(g.vert(p, dim(lin if q >= 8 else DYE, f)))
            ur.append((a * 0.28, q * 0.012 * (1 + 1.5 * k)))
        rows.append(row)
        uv.append(ur)
    m = len(slim)
    for i in range(N):
        for q in range(m - 1):
            g.face((rows[i][q], rows[i + 1][q], rows[i + 1][q + 1], rows[i][q + 1]), [uv[i][q], uv[i + 1][q], uv[i + 1][q + 1], uv[i][q + 1]])
    for r_, fl in ((rows[0], False), (rows[-1], True)):
        f = r_ if fl else r_[::-1]
        g.face(list(f), [(g.v[x][0], g.v[x][1]) for x in f])
    g.mark(skirt)
    for sx in (1, -1):                        # the drawstrings come out of brass eyelets
        a = sx * 0.21
        p, n = C.put(a, 0.800, 0.0135)
        g.mat("steel")
        turned(g, p - n * 0.001, p + n * 0.0022, [(0.0, 0.0052), (0.6, 0.0052), (1.0, 0.0040), (0.7, 0.0026)], 12, BRASS)
        g.mark(skirt)
        g.mat("canvas")
        L = 0.118 if sx > 0 else 0.098
        pts = [p + n * 0.0012] + [C.put(a + 0.020 * sx * math.sin(q * 0.55) * q / 9, 0.794 - L * q / 9, 0.0040 + 0.008 * math.exp(-q * 1.1))[0] for q in range(1, 10)]
        tube(g, spline(pts, 26), 0.0030, 7, S(0.86, 0.84, 0.78))
        e = pts[-1]
        g.mark(skirt)
        g.mat("steel")
        turned(g, e + np.array([0, 0.004, 0]), e - np.array([0, 0.016, 0]), [(0, 0.0032), (0.1, 0.0036), (0.9, 0.0033), (1, 0.0022)], 10, S(0.62, 0.62, 0.60))
        g.mark(skirt)
    return g


def shirt_collar(g, C, mat, col, lin, lo=0.045, hi=TAU - 0.045, long=0.024):
    """It stands up round the neck and turns down, with two points in front."""
    g.mat(mat)
    N = 88
    rows, uv = [], []
    for i in range(N + 1):
        t = i / N
        a = lo + (hi - lo) * t
        b = abs(near(a))
        p0, _ = C.put(a, 0.846)
        d = np.array([math.sin(a), 0.0, math.cos(a) * FLAT])
        low = -0.016 * (1 - smooth(0.12, 1.2, b))
        fall = 0.046 + long * smooth(0.62, 0.06, b)
        e = 0.45 + 0.55 * smooth(0.0, 0.02, min(t, 1 - t))
        sec = [(-0.020, -0.004), (-0.009, 0.000), (-0.0055, 0.012), (-0.0036, 0.025), (0.0008, 0.0315), (0.0058, 0.0302), (0.0088, 0.0225),
               (0.0104, 0.031 - fall * 0.55), (0.0115, 0.031 - fall * 0.84), (0.0110, 0.031 - fall * 0.90), (0.0116, 0.031 - fall), (0.0085, 0.031 - fall * 0.98), (0.0055, 0.031 - fall * 0.80)]
        sh = [0.25, 0.35, 0.5, 0.72, 0.95, 1.0, 1.0, 1.0, 1.0, 0.74, 0.95, 0.5, 0.3]
        row, ur = [], []
        for q, (o, h) in enumerate(sec):
            y = p0[1] + h + low
            low_r = body_r(max(y, BELLY)) + C.o - math.hypot(p0[0], p0[2] / FLAT)
            p = np.array([p0[0], 0, p0[2]]) + d * (o * e + max(0.0, low_r) + 0.0009 * math.sin(a * 9 + q)) + np.array([0, y, 0])
            row.append(g.vert(p, dim(lin if q < 3 else col, sh[q] * (1 + 0.04 * fbm(p, 14, 6)))))
            ur.append((a * 0.28, q * 0.010))
        rows.append(row)
        uv.append(ur)
    m = len(rows[0])
    for i in range(N):
        for q in range(m - 1):
            g.face((rows[i][q], rows[i][q + 1], rows[i + 1][q + 1], rows[i + 1][q]), [uv[i][q], uv[i][q + 1], uv[i + 1][q + 1], uv[i + 1][q]])
    for r_, fl in ((rows[0], True), (rows[-1], False)):
        f = r_ if fl else r_[::-1]
        g.face(list(f), [(g.v[x][0], g.v[x][1]) for x in f])
    g.mark(skirt)


def ing():
    """A check flannel shirt, worn outside, with two breast pockets and the sleeves rolled over the elbow."""
    C = fit("ing")
    g = Worn()
    g.mat("kockas")
    tone = shaded(C)
    lin = S(0.55, 0.52, 0.46) + (0.0,)
    wrap(g, C, tone, lin)
    S_ = C.s[-1]
    sheet(g, C, lambda u, v: (-0.062 + 0.124 * u, 0.004 + (S_ - 0.0055) * v), 6, 46, 0.0030, lambda a, s, p: tone(p), sides=(1, 1, 0, 1))
    for sx in (1, -1):                        # breast pockets, their flaps pointed
        m = sx * 0.50
        y0, y1 = C.down(0.735, m), C.down(0.628, m)

        def pocket(u, v, m=m, y0=y0, y1=y1, sx=sx):
            w = 0.195
            return m + sx * (u - 0.5) * 2 * w, y0 + (y1 - y0) * v * (1.0 + 0.10 * (1 - abs(2 * u - 1)) * v)
        sheet(g, C, pocket, 12, 9, 0.0032, lambda a, s, p: tone(p, k0=0.96), sides=(1, 1, 0, 1))
        sheet(g, C, lambda u, v, m=m, y0=y0, sx=sx: (m + sx * (u - 0.5) * 0.405, y0 - 0.008 + (0.030 + 0.014 * (1 - abs(2 * u - 1))) * v), 12, 4, 0.0062, lambda a, s, p: tone(p), sides=(1, 1, 1, 1))
        g.mark(skirt)
        p, n = C.at(m % TAU, y0 + 0.024, 0.0060)
        button(g, p, n, 0.0068, S(0.88, 0.84, 0.74))
        g.mark(skirt)
        g.mat("kockas")
    for y in (0.786, 0.706, 0.624, 0.540, 0.456, 0.396):
        p, n = C.put(0.0, y, 0.0030)
        button(g, p, n, 0.0082, S(0.88, 0.84, 0.74))
    g.mark(skirt)
    shirt_collar(g, C, "kockas", DYE, lin)
    for sx in (1, -1):
        sd = 0.9 if sx > 0 else 3.6
        side = "arm.L" if sx > 0 else "arm.R"
        g.mat("kockas")
        shape = ((0.0, 0.0640), (0.45, 0.0610), (0.86, 0.0570), (1.0, 0.0560))
        r_ = lambda s, a, j=0: key(s, shape) + creases(s, a, 0.85, sd) * (0.4 + 0.6 * smooth(0.95, 0.5, s))
        arm(g, sx, list(np.linspace(0.0, 0.80, 22)), r_, lambda s, a, p: dim(DYE, 1.0 - 0.10 * smooth(0.25, 0.0, s) + 0.05 * fbm(p, 14, 3)), seg=26, u=0.04398 * 9)
        # turned up twice: the thick fold, the edge of the fold under it, then in over the arm
        ss = [0.700, 0.704, 0.722, 0.780, 0.850, 0.905, 0.925, 0.930, 0.922, 0.860]
        hs = [-0.0030, 0.0036, 0.0062, 0.0072, 0.0076, 0.0070, 0.0046, 0.0008, -0.0030, -0.0085]
        ks = [0.45, 0.70, 0.98, 1.0, 1.0, 1.0, 0.92, 0.72, 0.42, 0.18]
        rows = arm(g, sx, ss, lambda s, a, j: r_(min(s, 0.80), a) + hs[j] + 0.0014 * math.sin(3 * a + sd + s * 9) * (0 < j < 8), lambda s, a, p: dim(DYE, 1.0 + 0.05 * fbm(p, 14, 3)), seg=26, u=0.04398 * 9)
        paint_rows(g, rows, ks)
        rows = arm(g, sx, [0.660, 0.664, 0.690, 0.735, 0.750], lambda s, a, j: r_(s, a) + (-0.003, 0.0026, 0.0040, 0.0042, -0.001)[j] + 0.0010 * math.sin(2 * a + sd), DYE, seg=26, u=0.04398 * 9)
        paint_rows(g, rows, [0.5, 0.72, 0.95, 0.90, 0.6])
        g.mark(side)
    return g


def melleny():
    """The road-worker's waistcoat in a loud colour with silver tapes, over a white T-shirt; a zip, a pocket
    with two pens in it, black binding all round."""
    C = fit("melleny")
    T = Fit(0.396, 0.0110, 0.40, 5, folds=0.6)
    g = Worn()
    g.mat("pamut")
    white = S(0.90, 0.90, 0.885) + (0.0,)
    wrap(g, T, shaded(T, white), S(0.45, 0.45, 0.45) + (0.0,))
    strip(g, T, [(a, 0.853 - 0.022 * math.exp(-(near(a) / 0.6) ** 2)) for a in np.linspace(-math.pi, math.pi, 120, endpoint=False)], BIND, dim(white, 0.90), closed=True)
    g.mark(skirt)
    for sx in (1, -1):
        sd = 0.7 if sx > 0 else 3.3
        side = "arm.L" if sx > 0 else "arm.R"
        shape = ((0.0, 0.0615), (0.3, 0.0610), (0.70, 0.0605))
        ss = list(np.linspace(0.0, 0.66, 18)) + [0.676, 0.682, 0.676, 0.60]
        hs = [0.0] * 18 + [-0.0004, -0.0026, -0.0052, -0.0085]
        rows = arm(g, sx, ss, lambda s, a, j: key(s, shape) + creases(s, a, 0.75, sd) + 0.0022 * math.sin(2 * a + sd) * smooth(0.3, 0.66, s) + hs[j], lambda s, a, p: dim(white, 1.0 - 0.10 * smooth(0.25, 0.0, s) + 0.04 * fbm(p, 14, 3)), seg=26)
        paint_rows(g, rows, [1.0] * 14 + [0.97, 0.80, 0.98, 1.0, 0.9, 0.65, 0.4, 0.2])
        g.mark(side)
    g.mat("vaszon")
    tone = shaded(C)
    neck = lambda a: 0.874 - 0.158 * (1 - smooth(0.0, 0.62, abs(near(a)))) - 0.014 * math.exp(-((math.pi - abs(near(a))) / 0.62) ** 2.6)
    HOLE = (0.738, 0.094, 0.100)
    lo, hi = 0.012, TAU - 0.012
    hem = lambda a: C.hem
    cut(g, C, lo, hi, neck, hem, [(k * math.pi / 2,) + HOLE for k in (1, 3)], tone)
    m = NA
    low = [C.put(lo + (hi - lo) * i / (m - 1), C.hem) for i in range(m)]
    under(g, [g.vert(p, tone(p)) for p, _ in low], [p for p, _ in low], [n for _, n in low], [C.put(lo + (hi - lo) * i / (m - 1), C.hem + 0.05)[0] for i in range(m)], S(0.30, 0.30, 0.30) + (0.0,))
    g.mark(skirt)
    dark = S(0.12, 0.125, 0.135) + (0.0,)
    for k in (1, 3):
        cy, rx, ry = HOLE
        strip(g, C, [(k * math.pi / 2 + rx * math.cos(t) / R, cy + ry * math.sin(t)) for t in np.linspace(0, TAU, 60, endpoint=False)], BIND, dark, closed=True)
    around = [(a, C.hem + 0.003) for a in np.linspace(lo, hi, 124)]
    side_r = [(hi - 0.010, y) for y in np.linspace(C.hem + 0.012, neck(hi) - 0.010, 30)]
    side_l = [(lo + 0.010, y) for y in np.linspace(neck(lo) - 0.010, C.hem + 0.012, 30)]
    top = [(a, neck(a) - 0.003) for a in np.linspace(hi - 0.010, lo + 0.010, 124)]
    strip(g, C, around + side_r + top + side_l, BIND, dark, closed=True)
    g.mark(skirt)
    # silver tapes: two round the belly, two over the shoulders
    g.mat("reflective")
    W = 0.034
    flat = [(-W / 2, -0.0008, 0.7), (-W / 2 + 0.0008, 0.0016, 1.0), (0.0, 0.0018, 1.0), (W / 2 - 0.0008, 0.0016, 1.0), (W / 2, -0.0008, 0.7)]
    for y in (0.468, 0.578):
        strip(g, C, [(a, y) for a in np.linspace(lo + 0.032, hi - 0.032, 126)], flat, TAPE)
    for sx in (1, -1):
        for a0, a1, y1 in ((0.66, 0.80, 0.846), (math.pi - 0.66, math.pi - 0.80, 0.838)):
            strip(g, C, [(sx * (a0 + (a1 - a0) * t), 0.597 + (y1 - 0.597) * t) for t in np.linspace(0, 1, 24)], flat, TAPE)
    g.mark(skirt)
    # the zip
    g.mat("steel")
    strip(g, C, [(0.0, y) for y in np.linspace(C.hem + 0.008, neck(0.0) - 0.004, 60)], [(-0.0052, -0.001, 0.4), (-0.0048, 0.0016, 0.8), (-0.0016, 0.0030, 1.0), (0.0, 0.0022, 0.45), (0.0016, 0.0030, 1.0), (0.0048, 0.0016, 0.8), (0.0052, -0.001, 0.4)],
          lambda t, w, p: S(0.50, 0.50, 0.50) if int(t * 118) % 2 else S(0.22, 0.22, 0.23))
    p, n = C.put(0.0, neck(0.0) - 0.012, 0.0048)
    box(g, p, (0.010, 0.013, 0.005), 0.0015, None, S(0.60, 0.60, 0.60))
    tube(g, [p + n * 0.003, p + n * 0.005 - np.array([0, 0.010, 0]), p + n * 0.003 - np.array([0, 0.026, 0])], 0.0030, 7, S(0.58, 0.58, 0.58), ry=0.0011, up=n)
    g.mark(skirt)
    # a breast pocket on the heart's side with a pen and a red pencil in it
    g.mat("vaszon")
    m0, s0 = 0.36, C.down(0.700, 0.36)
    sheet(g, C, lambda u, v: (m0 + (u - 0.5) * 0.25, s0 + 0.082 * v), 8, 8, 0.0034, lambda a, s, p: tone(p, k0=0.95), sides=(1, 1, 1, 1))
    g.mark(skirt)
    for a, y1, c, tip in ((0.315, 0.728, S(0.10, 0.20, 0.48), S(0.72, 0.72, 0.70)), (0.375, 0.735, S(0.70, 0.08, 0.06), S(0.78, 0.60, 0.38))):
        g.mat("painted")
        b, e = C.put(a, 0.668, 0.0030)[0], C.put(a + 0.008, y1, 0.0040)[0]
        d = unit(e - b)
        turned(g, b, e, [(0, 0.0030), (0.9, 0.0034), (1.0, 0.0030)], 9, c)
        turned(g, e, e + d * 0.007, [(0, 0.0026), (0.6, 0.0014), (1.0, 0.0005)], 8, tip)
        g.mark(skirt)
    return g


# --- trousers ----------------------------------------------------------------------------------------

SPLIT = 0.345                                # where the legs part
LOOP_N, LOOP_M = 72, 13                      # threads round the seat, and across between the legs


def seat(sx):
    """Skin weights of the trousers' half on the side sx (0: above the legs)."""
    def rule(p):
        x, y = p[0], p[2]
        leg = max(0.40 * smooth(0.45, 0.27, y), smooth(0.365, 0.255, y))
        # between the legs the cloth stays with the body: lifted by the thighs it would leave the belly bare
        # whenever they crouch
        leg += (smooth(0.300, 0.215, y) - leg) * smooth(0.112, 0.038, abs(x))
        knee = smooth(0.250, 0.150, y)
        left = smooth(-0.11, 0.11, x)
        if sx:
            # where the legs part both move the cloth alike, or a hole would open at every step
            k = smooth(0.350, 0.300, y) * smooth(0.0, 0.034, x * sx)
            left += ((1.0 if sx > 0 else 0.0) - left) * k
        w = {}
        for s, q in (("L", left), ("R", 1.0 - left)):
            w["thigh." + s] = leg * q * (1.0 - knee)
            w["shin." + s] = leg * q * knee
        w["hips"] = 1.0 - leg
        return {b: v for b, v in w.items() if v > 0.001}
    return rule


class Trousers(Cloth):
    """Seat and legs: rings from the waist down to where the legs part, then rings round each leg."""

    def __init__(self, waist, hem, off, hang, leg, foot, tight, seed=0, folds=1.0):
        self.tier, self.hem, self.k, self.seed = 0, hem, folds, seed
        self.off, self.hang, self.legr, self.foot, self.tight = off, hang, leg, foot, tight
        self.ys = np.concatenate([np.linspace(waist, SPLIT, 11)])
        self.seat = np.array([[self.round(TAU * i / LOOP_N, y) for i in range(LOOP_N)] for y in self.ys])
        self.legs = {}
        for sx in (1, -1):
            self.legs[sx] = self.leg(sx)

    def round(self, a, y):
        si, co = math.sin(a), math.cos(a)
        r = body_r(max(y, BELLY))
        r += (body_r(max(y, 0.318)) - r) * (1.0 - self.hang)
        r += self.off
        out = 0.1125 + self.legr + 0.004
        k = 14.0                                # the hips widen to take the legs
        rx = math.log(math.exp(k * 10 * r) + math.exp(k * 10 * out)) / (k * 10) if y < BELLY else r
        rz = max(r, 0.128 / FLAT)
        n = 2.0 + 0.35 * smooth(0.42, SPLIT, y)
        m = (abs(si) ** n + abs(co) ** n) ** (-1.0 / n)
        f = 0.0020 * self.k * math.sin(6 * a + 1.3 * math.sin(3 * a + self.seed) + y * 40) * smooth(0.46, 0.37, y)
        return np.array([si * m * (rx + f), y, co * m * (rz + f) * FLAT])

    def leg(self, sx):
        """Rings down one leg. Each starts at the front's middle, goes round the outside to the back's
        middle and home between the legs."""
        half = LOOP_N // 2
        P0 = [self.round(sx * TAU * i / LOOP_N, SPLIT) for i in range(half + 1)]
        f, b = P0[0], P0[-1]
        for i in range(1, LOOP_M + 1):
            w = i / (LOOP_M + 1)
            P0.append(np.array([0.0, SPLIT - 0.062 * math.sin(math.pi * w) ** 0.75, b[2] + (f[2] - b[2]) * w]))
        P0 = np.array(P0)
        arc = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(P0[:half + 1], axis=0), axis=1))])
        inner = np.linspace(0, 1, LOOP_M + 2)[1:-1]
        th = np.concatenate([math.radians(-52) + math.radians(284) * arc / arc[-1], math.radians(232) + math.radians(76) * inner])
        n = int(round((SPLIT - self.hem) / 0.0095))
        rows = []
        for j in range(n + 1):
            t = j / n
            row = []
            for k, p in enumerate(P0):
                y = p[1] + (self.hem - p[1]) * t
                w = smooth(SPLIT, self.tight, SPLIT + (self.hem - SPLIT) * t)
                r = self.legr + (self.foot - self.legr) * t
                a = th[k]
                r += self.k * (0.0024 * math.sin(y * 105 + 1.4 * math.sin(a + sx) + self.seed) * smooth(0.0, 0.35, t) * (0.5 + 0.5 * math.sin(2 * a + 1.0 + sx))
                               + 0.0016 * math.sin(3 * a + y * 30 + sx))
                c = np.array([sx * (0.1125 + 0.0025 * t) + sx * math.sin(a) * r, y, math.cos(a) * r])
                q = np.array([p[0], y, p[2]])
                row.append(q + (c - q) * w)
            rows.append(row)
        rows = np.array(rows)
        d = np.cumsum(np.concatenate([[0], np.linalg.norm(np.diff(rows, axis=0), axis=2).mean(1)]))
        girth = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(np.vstack([rows[-1], rows[-1][:1]]), axis=0), axis=1))])
        return rows, d, girth

    def on_leg(self, sx, k, t, off=0.0):
        """A place on a leg: k round it (0..1, outside about 0.32), t down it (0..1)."""
        rows, _, _ = self.legs[sx]
        n, m = rows.shape[0] - 1, rows.shape[1]

        def at(k, t):
            i, j = (k % 1.0) * m, min(max(t, 0.0), 1.0) * n
            i0, j0 = int(i), min(int(j), n - 1)
            fi, fj = i - i0, j - j0
            i1 = (i0 + 1) % m
            i0 %= m
            return (rows[j0, i0] * (1 - fi) + rows[j0, i1] * fi) * (1 - fj) + (rows[j0 + 1, i0] * (1 - fi) + rows[j0 + 1, i1] * fi) * fj
        p = at(k, t)
        e = 0.012
        nn = unit(np.cross(at(k + e, t) - at(k - e, t), at(k, t + e) - at(k, t - e)))
        c = np.array([sx * 0.1135, p[1], 0.0])
        if nn @ (p - c) < 0:
            nn = -nn
        return p + nn * off, nn


def nadrag(kind, low):
    """kind: farmer (jeans), rovid (shorts), kertesz (dungarees without their bib)."""
    hem = {"farmer": 0.119, "rovid": 0.218, "kertesz": 0.108}[kind] if low or kind == "rovid" else 0.190
    spec = {
        "farmer": dict(waist=0.470, off=0.0070, hang=0.18, leg=0.0735, foot=0.0775 if low else 0.0660, seed=1, folds=1.0),
        "rovid": dict(waist=0.470, off=0.0070, hang=0.18, leg=0.0850, foot=0.0930, seed=2, folds=0.8),
        "kertesz": dict(waist=0.515, off=0.0360, hang=0.62, leg=0.0750, foot=0.0790 if low else 0.0665, seed=3, folds=1.15),
    }[kind]
    tight = 0.245 if (low or kind == "rovid") else 0.298
    T = Trousers(hem=hem, tight=tight, **spec)
    g = Worn()
    g.mat("vaszon" if kind == "rovid" else "farmer")
    worn = S(0.62, 0.66, 0.72) + (0.0,)      # where the blue has gone

    def tone(p, k=1.0):
        c = dim(DYE, k * (1.0 + 0.06 * fbm(p, 12, 2)) * (1.0 - 0.30 * smooth(0.070, 0.0, abs(p[0])) * smooth(0.36, 0.30, p[1])) * (1.0 - 0.18 * smooth(0.40, 0.44, p[1])))
        if kind != "rovid" and p[2] > 0:       # the knees and thighs are washed out
            f = math.exp(-(((abs(p[0]) - 0.115) / 0.042) ** 2) - ((p[1] - 0.205) / 0.045) ** 2) + 0.6 * math.exp(-(((abs(p[0]) - 0.12) / 0.05) ** 2) - ((p[1] - 0.345) / 0.03) ** 2)
            c = mix(c, worn, (0.22 if kind == "farmer" else 0.14) * f * (0.7 + 0.6 * fbm(p, 34, 8)))
        if low and kind != "rovid" and p[1] < 0.16:
            c = mix(c, S(0.30, 0.22, 0.14) + (0.0,), 0.24 * smooth(0.16, 0.11, p[1]) * smooth(0.0, 0.5, fbm(p, 30, 4)))
        return c
    # the seat
    rows = [[g.vert(p, tone(p)) for p in row] for row in T.seat]
    n = LOOP_N
    for j in range(len(rows) - 1):
        for i in range(n):
            k = (i + 1) % n
            uv = lambda a, b: (a * TAU / n * 0.22, -T.ys[b])
            g.face((rows[j][k], rows[j][i], rows[j + 1][i], rows[j + 1][k]), [uv(i + 1, j), uv(i, j), uv(i, j + 1), uv(i + 1, j + 1)])
    g.mark(seat(0))
    waist = rows[0]
    half = n // 2
    for sx in (1, -1):
        g.mat("vaszon" if kind == "rovid" else "farmer")
        L, d, girth = T.legs[sx]
        first = [rows[-1][(sx * i) % n] for i in range(half + 1)]
        ids = [first + [g.vert(p, tone(p, 0.6)) for p in L[0][half + 1:]]]
        for row in L[1:]:
            ids.append([g.vert(p, tone(p)) for p in row])
        m = L.shape[1]
        f0 = len(g.f)
        for j in range(len(ids) - 1):
            for i in range(m):
                k = (i + 1) % m
                g.face((ids[j][i], ids[j][k], ids[j + 1][k], ids[j + 1][i])[::-sx], [(girth[i], d[j]), (girth[i + 1], d[j]), (girth[i + 1], d[j + 1]), (girth[i], d[j + 1])][::-sx])
        # the end of the leg
        last, P = ids[-1], L[-1]
        c = P.mean(0)
        out = [unit((p - c) * np.array([1, 0, 1])) for p in P]

        def go(prev, fn, col, way=1):
            cur = [g.vert(fn(P[i], out[i], i), col(i) if callable(col) else col) for i in range(m)]
            for i in range(m):
                k = (i + 1) % m
                g.face((prev[i], prev[k], cur[k], cur[i])[::-sx * way], [(girth[i], 0.0), (girth[i + 1], 0.0), (girth[i + 1], 0.006), (girth[i], 0.006)][::-sx * way])
            return cur
        up = np.array([0, 1.0, 0])
        if low and kind != "rovid":            # turned up: one sees the paler wrong side
            pale = dim(S(0.66, 0.70, 0.75) + (0.25,), 0.95)
            wob = lambda i: 0.0012 * math.sin(i * 0.31 + sx)
            H = 0.031 if kind == "farmer" else 0.027
            q = go(last, lambda p, o, i: p + o * 0.0030 - up * 0.0030, dim(pale, 0.7), -1)
            q = go(q, lambda p, o, i: p + o * 0.0066 - up * 0.0008, dim(pale, 0.92), -1)
            q = go(q, lambda p, o, i: p + o * (0.0080 + wob(i)) + up * H * 0.45, pale, -1)
            q = go(q, lambda p, o, i: p + o * (0.0078 + wob(i)) + up * H * 0.80, pale, -1)
            q = go(q, lambda p, o, i: p + o * (0.0070 + wob(i)) + up * H * 0.84, dim(pale, 0.72), -1)
            q = go(q, lambda p, o, i: p + o * (0.0076 + wob(i)) + up * H * 0.88, pale, -1)
            q = go(q, lambda p, o, i: p + o * (0.0070 + wob(i)) + up * H, dim(pale, 0.9), -1)
            q = go(q, lambda p, o, i: p + o * 0.0010 + up * (H - 0.004), dim(pale, 0.3), -1)
        q = go(last, lambda p, o, i: p - o * 0.0030 + up * 0.0006, tone(P[0], 0.55))
        q = go(q, lambda p, o, i: p - o * 0.0060 + up * 0.030, dim(DARK, 0.6))
        mid = g.vert(c + up * 0.040, dim(DARK, 0.3))
        for i in range(m):
            f = (q[(i + 1) % m], q[i], mid)
            g.face(f if sx < 0 else f[::-1], [(0, 0), (0.01, 0), (0.005, 0.01)])
        for i in range(f0, len(g.f)):
            g.set[i] = True
        # seams down the outside with two threads, and what each kind has on it
        line = lambda k, t0, t1, off, w, col, n_=46: tube(g, [T.on_leg(sx, k, t, off)[0] for t in np.linspace(t0, t1, n_)], w, 5, col, caps="round")
        k0 = 0.318
        t1 = 0.85 if low and kind == "farmer" else (0.88 if low and kind == "kertesz" else 0.99)
        line(k0, 0.0, t1, 0.0006, 0.0016, dim(DYE, 0.62))
        for dk in (0.012, 0.022):
            if kind != "rovid":
                line(k0 + dk, 0.0, t1, 0.0010, 0.0010, THREAD)
        if kind == "rovid":
            for t in (0.86, 0.90):
                pts = [T.on_leg(sx, k, t, 0.0005)[0] for k in np.linspace(0, 1, 60, endpoint=False)]
                tube(g, pts, 0.0009, 5, dim(DYE, 0.62), closed=True)
        g.mark(seat(sx))

        def piece(k0, k1, t0, t1, off, col, nu=10, nv=8, uvs=1.0):
            """A patch sewn on the leg."""
            U = [0.0, 0.0, 0.03] + list(np.linspace(0.10, 0.90, nu)) + [0.97, 1.0, 1.0]
            Hh = [-0.0012, off * 0.7, off] + [off] * nu + [off, off * 0.7, -0.0012]
            V = [0.0, 0.0, 0.03] + list(np.linspace(0.10, 0.90, nv)) + [0.97, 1.0, 1.0]
            Hv = [-0.0012, off * 0.7, off] + [off] * nv + [off, off * 0.7, -0.0012]
            f0 = len(g.f)
            gr = [[g.vert(T.on_leg(sx, k0 + (k1 - k0) * u, t0 + (t1 - t0) * v, min(hu, hv))[0], dim(col, 0.6 if min(hu, hv) < 0 else (0.85 if min(hu, hv) < off else 1.0))) for u, hu in zip(U, Hh)] for v, hv in zip(V, Hv)]
            W, Hm = girth[-1] * abs(k1 - k0) * uvs, d[-1] * abs(t1 - t0) * uvs
            for j in range(len(V) - 1):
                for i in range(len(U) - 1):
                    g.face((gr[j][i], gr[j][i + 1], gr[j + 1][i + 1], gr[j + 1][i]), [(U[i] * W, V[j] * Hm), (U[i + 1] * W, V[j] * Hm), (U[i + 1] * W, V[j + 1] * Hm), (U[i] * W, V[j + 1] * Hm)])
            g.turn(f0, lambda m_: m_ - np.array([sx * 0.1135, m_[1], 0.0]))
        if kind == "rovid":                    # a pocket with a flap on each thigh
            piece(0.225, 0.415, 0.30, 0.80, 0.0050, dim(DYE, 0.97))
            piece(0.218, 0.422, 0.20, 0.42, 0.0084, DYE)
            p, nn = T.on_leg(sx, 0.32, 0.345, 0.0084)
            button(g, p, nn, 0.0058, S(0.30, 0.22, 0.13))
        if kind == "kertesz" and low:          # one knee has been mended with a piece of an old shirt
            if sx > 0:
                g.mat("kockas")
                piece(0.055, 0.235, 0.36, 0.72, 0.0030, DYE, uvs=1.0)
                g.mat("farmer")
                for (ka, ta), (kb, tb) in (((0.062, 0.385), (0.228, 0.385)), ((0.228, 0.385), (0.228, 0.695)), ((0.228, 0.695), (0.062, 0.695)), ((0.062, 0.695), (0.062, 0.385))):
                    for q_ in np.arange(0.04, 0.95, 0.14):
                        a_, b_ = q_, q_ + 0.085
                        tube(g, [T.on_leg(sx, ka + (kb - ka) * s_, ta + (tb - ta) * s_, 0.0034)[0] for s_ in (a_, b_)], 0.0010, 5, CREAM)
        g.mark(seat(sx))
    if kind == "kertesz":                      # the waist goes over the shirt
        top = [T.seat[0][i] for i in range(n)]
        prev = waist
        for off, dy, k in ((0.0020, 0.0030, 0.95), (-0.0010, 0.0040, 0.80), (-0.0060, 0.0010, 0.45), (-0.0120, -0.030, 0.15)):
            cur = [g.vert(p + unit(p * np.array([1, 0, 1])) * off + np.array([0, dy, 0]), dim(DYE, k)) for p in top]
            for i in range(n):
                k_ = (i + 1) % n
                g.face((prev[i], prev[k_], cur[k_], cur[i]), [(i * 0.02, 0), (i * 0.02 + 0.02, 0), (i * 0.02 + 0.02, 0.004), (i * 0.02, 0.004)])
            prev = cur
        g.mark(seat(0))
        for y, w in ((0.507, 0.0011), (0.482, 0.0011)):      # the waistband's threads
            pts = [T.round(TAU * i / n, y) * np.array([1.0052, 1, 1.0052]) for i in range(n)]
            tube(g, pts, w, 5, THREAD, closed=True)
        for sx in (1, -1):                     # it does up at the side with two buttons
            for y in (0.494, 0.462):
                p = T.round(sx * 1.32, y)
                button(g, p, unit(p * np.array([1, 0, 1 / FLAT ** 2])), 0.0092, S(0.62, 0.48, 0.24))
        g.mark(seat(0))
    return g


def kant(top):
    """Bib, back and braces of the dungarees, lying on the given top. The braces run over the shoulders and
    cross on the back; they end in brass hooks on the bib's two buttons."""
    C = fit(top)
    g = Worn()
    g.mat("farmer")
    tone = lambda p, k=1.0: dim(DYE, k * (1.0 + 0.06 * fbm(p, 12, 2)))
    thick = 0.0040 if top == "triko" else 0.0105          # over the buttons, the pockets and the cords
    y1, y0 = 0.742, 0.478
    # below, the bib comes forward to meet the waist
    out = lambda y: thick + (0.0335 - C.o - thick) * smooth(0.60, 0.505, y)
    half = lambda y: 0.40 + 0.20 * smooth(0.735, 0.53, y) ** 1.3

    def panel(mid, hw, ya, yb, sag=0.0, nu=22, nv=26, off=0.0, k=1.0):
        s0, s1 = C.down(ya, mid), C.down(yb, mid)

        def fn(u, v):
            y = ya + (yb - ya) * v
            w = hw(y) if callable(hw) else hw
            return mid + (2 * u - 1) * w, s0 + (s1 - s0) * v + sag * math.sin(math.pi * u) * (1 - v)
        sheet(g, C, fn, nu, nv, lambda a, s: off + out(ya + (yb - ya) * (s - s0) / (s1 - s0)), lambda a, s, p: tone(p, k), sides=(1, 1, 1, 0))
    panel(0.0, half, y1, y0, sag=0.004)
    back = lambda y: 0.16 + 0.44 * smooth(0.690, 0.52, y) ** 1.2
    panel(math.pi, back, 0.690, y0)
    # the band along the bib's top, the pocket with its two compartments
    strip(g, C, [(a, y1 - 0.013 - 0.004 * math.cos(a * 3.2)) for a in np.linspace(-0.405, 0.405, 26)], FLATBAND(0.026, 0.0028), DYE, lift=thick)
    s0 = C.down(0.668, 0.0)
    sheet(g, C, lambda u, v: ((2 * u - 1) * (0.255 - 0.030 * smooth(0.75, 1.0, v)), s0 + 0.112 * v), 16, 10, lambda a, s: out(0.668 - (s - s0)) + 0.0036, lambda a, s, p: tone(p, 0.97), sides=(1, 1, 1, 1))
    for x in (-0.052, -0.040):
        stitches(g, C, [(x, y) for y in np.linspace(0.664, 0.562, 12)], THREAD, 0.0090 + 0.002)
    stitches(g, C, [(a, 0.6535) for a in np.linspace(-0.24, 0.24, 20)], THREAD, thick + 0.0050)
    for sx in (1, -1):
        stitches(g, C, [(sx * (half(y) - 0.030), y) for y in np.linspace(0.715, 0.515, 26)], THREAD, lambda_off(out, 0.0012))
    g.mark(skirt)
    # a folding rule looks out of the pocket
    g.mat("painted")
    p, e = C.put(0.150, 0.640, thick + 0.0040)[0], C.put(0.158, 0.700, thick + 0.0062)[0]
    tube(g, [p, e], 0.0072, 8, S(0.88, 0.74, 0.30), ry=0.0034, up=C.put(0.15, 0.67)[1], square=0.7, caps="flat")
    g.mark(skirt)
    way = [(0.345, 0.722), (0.385, 0.762), (0.50, 0.800), (0.72, 0.826), (1.05, 0.840), (1.45, 0.846), (1.90, 0.844), (2.30, 0.828), (2.66, 0.790), (2.95, 0.740), (3.20, 0.685), (3.40, 0.630)]
    for sx in (1, -1):
        P = spline([(a * R, y, 0) for a, y in way], 74)
        path = [(sx * q[0] / R, float(q[1])) for q in P]
        g.mat("farmer")
        lift = (lambda t: 0.0005 + thick * smooth(0.12, 0.0, t) + (0.0042 + thick) * smooth(0.72, 0.88, t)) if sx > 0 else (lambda t: 0.0005 + thick * smooth(0.12, 0.0, t) + thick * smooth(0.72, 0.88, t))
        strip(g, C, path if sx > 0 else path[::-1], FLATBAND(0.036, 0.0032), tone_strip(DYE), lift=lift if sx > 0 else (lambda t, f=lift: f(1 - t)))
        g.mark(skirt)
        # the hook: a brass loop over a button, and the slider higher up on the brace
        g.mat("steel")
        a0, yb = sx * 0.335, 0.716
        c, n = C.put(a0, yb, thick + 0.0048)
        stud(g, c, n, 0.0092, BRASS)
        e1 = unit(C.put(a0 + 0.03, yb, thick)[0] - C.put(a0 - 0.03, yb, thick)[0])
        e2 = unit(np.cross(n, e1))
        fr = [c + n * 0.0016 + e1 * x + e2 * y for x, y in ((-0.019, 0.032), (0.019, 0.032), (0.0185, 0.020), (0.0110, 0.006), (0.0085, -0.006), (0.0, -0.0135), (-0.0085, -0.006), (-0.0110, 0.006), (-0.0185, 0.020))]
        tube(g, spline(fr + fr[:1], 46)[:-1], 0.0021, 6, BRASS, closed=True)
        i = 16
        c, n = C.put(path[i][0], path[i][1], 0.0058)
        t = unit(C.put(*path[i + 1])[0] - C.put(*path[i - 1])[0])
        w = unit(np.cross(n, t))
        fr = [c + w * x + t * y for x, y in ((-0.0205, -0.0095), (0.0205, -0.0095), (0.0205, 0.0095), (-0.0205, 0.0095))]
        for q in range(4):
            tube(g, [fr[q], fr[(q + 1) % 4]], 0.0018, 6, BRASS)
        tube(g, [c - w * 0.0205, c + w * 0.0205], 0.0016, 6, BRASS)
        g.mark(skirt)
    return g


def lambda_off(fn, more):
    """Stitches take one height for the whole row: the middle one."""
    return fn(0.62) + more


def tone_strip(base):
    return lambda t, w, p: dim(base, 1.0 + 0.06 * fbm(p, 12, 2))


# --- shoes ------------------------------------------------------------------------------------------

def ankle(side):
    """The foot turns at the ankle, the sock's top goes with the shin."""
    def rule(p):
        f = smooth(0.125, 0.070, p[2])
        return {b: v for b, v in (("foot." + side, f), ("shin." + side, 1.0 - f)) if v > 0.001}
    return rule


def last(m):
    """From the middle of the foot (or the leg above it) to a place on the shoe."""
    z = min(0.120, max(-0.045, m[2]))
    c = np.array([0.0, 0.040 if z > 0.03 else 0.055, z]) if m[1] < 0.075 or m[2] > 0.075 else np.array([0.0, m[1], 0.004])
    return m - c


K_TOE = 2.80


def round_toe(g, ring, col, f=((0.74, 0.0016), (0.42, 0.0027)), tip=0.0032):
    """Closes a shoe's nose softly in front of its last ring."""
    P = np.array([g.v[i] for i in ring])
    c = P.mean(0)
    n = len(ring)
    prev = ring
    for k, dz in f:
        cur = [g.vert(c + (p - c) * np.array([k, k, 1.0]) + np.array([0, 0, dz]), col(p) if callable(col) else col) for p in P]
        for j in range(n):
            q = (j + 1) % n
            g.face((prev[j], prev[q], cur[q], cur[j]), [(j * 0.004, 0), (j * 0.004 + 0.004, 0), (j * 0.004 + 0.004, 0.005), (j * 0.004, 0.005)])
        prev = cur
    m = g.vert(c + np.array([0, 0, tip]), col(c) if callable(col) else col)
    for j in range(n):
        g.face((prev[j], prev[(j + 1) % n], m), [(0, 0), (0.004, 0), (0.002, 0.004)])


def shrunk(P, kx, kz):
    """An outline (x, z) drawn in towards its middle line."""
    zc = float(np.mean([z for _, z in P]))
    return [(boots.bend(z) + (x - boots.bend(z)) * kx, zc + (z - zc) * kz) for x, z in P]


def mirrored(g, side):
    if side < 0:
        g.v = [(-x, y, z) for x, y, z in g.v]
        g.f = [f[::-1] for f in g.f]
        g.uv = [u[::-1] if u is not None else None for u in g.uv]
    return g


def sock(g, y0, y1, r, col, bands, low=None, n=20):
    """A ribbed sock round the ankle, its top turned over; bands [(from, to, colour)] of its height."""
    seg = n * 3
    f0 = len(g.f)
    ys = list(np.linspace(y0, y1 - 0.006, 13)) + [y1 - 0.002, y1, y1 - 0.003, y1 - 0.030]
    hs = [0.0] * 13 + [0.0006, -0.0010, -0.0038, -0.0070]
    ks = [1.0] * 13 + [1.0, 0.9, 0.5, 0.25]
    rows = []
    for j, y in enumerate(ys):
        row = []
        c = col
        for a, b, q in bands:
            if a <= y <= b and j < 14:
                c = q
        t = smooth(0.105, 0.065, y)
        for i in range(seg):
            a = TAU * i / seg
            w = r + hs[j] + 0.0010 * math.cos(a * n) * (j < 14) + 0.0012 * math.sin(y * 150 + 2 * math.sin(a)) * smooth(0.13, 0.09, y)
            row.append(g.vert((math.sin(a) * w, y, math.cos(a) * w * (1.0 + 0.18 * t) - 0.002 + 0.010 * t), dim(c, ks[j] * (0.86 + 0.14 * math.cos(a * n)))))
        rows.append(row)
    for j in range(len(ys) - 1):
        for i in range(seg):
            k = (i + 1) % seg
            g.face((rows[j][i], rows[j][k], rows[j + 1][k], rows[j + 1][i]), [(i * 0.006, ys[j]), (i * 0.006 + 0.006, ys[j]), (i * 0.006 + 0.006, ys[j + 1]), (i * 0.006, ys[j + 1])])
    g.turn(f0, lambda m: m * np.array([1, 0, 1]))


def walls(g, sr, n, step=0.006):
    """Joins rings of n vertices, listed from the bottom up."""
    f0 = len(g.f)
    for r in range(len(sr) - 1):
        for i in range(n):
            ii = (i + 1) % n
            g.face((sr[r][i], sr[r + 1][i], sr[r + 1][ii], sr[r][ii]), [(i * step, r * 0.005), (i * step, r * 0.005 + 0.005), (i * step + step, r * 0.005 + 0.005), (i * step + step, r * 0.005)])
    g.turn(f0, lambda m: np.array([m[0] * 1.6, 0.35 * (m[1] - 0.012), m[2] - 0.045]))


def tornacipo(side=1):
    """A canvas gym shoe: rubber toe cap and sole with a stripe in it, eyelets, white laces, a sock."""
    g = Worn()
    g.mat("vaszon")
    SLIM = -0.0036

    def opening(q):
        c = math.cos(TAU * q)
        return 1.14 + 0.18 * smooth(-0.95, 0.35, c) + 0.12 * smooth(0.55, 1.0, c)

    def skin(t, q, off=0.0):
        k0 = opening(q)
        return skin_point(k0 + (K_TOE - k0) * t, q, 0, SLIM + off)
    dusty = S(0.36, 0.30, 0.22) + (0.0,)
    shade = lambda p, k=1.0: mix(dim(DYE, k * (1.0 + 0.07 * fbm(p, 19, 3))), dusty, 0.30 * smooth(0.040, 0.018, p[1]) * smooth(-0.2, 0.4, fbm(p, 30, 6)))
    T = [0.0, 0.012, 0.05] + list(np.linspace(0.11, 0.62, 13)) + list(np.linspace(0.67, 0.97, 9)) + [1.0]
    rows = []
    for t in T:
        row = []
        for j in range(NR):
            q = j / NR
            c = math.cos(TAU * q)
            o = 0.0016 if t < 0.02 else 0.0
            o += 0.0016 * math.sin(t * 58.0 + math.sin(TAU * q)) * smooth(0.18, 0.30, t) * smooth(0.60, 0.46, t) * smooth(0.0, 0.8, c)
            p = skin(t, q, o)
            row.append(g.vert(p, shade(p, 0.80 if t < 0.02 else 1.0)))
        rows.append(row)
    uv = lambda i, j: (T[i] * 0.22, j / NR * 0.42)
    f0 = len(g.f)
    for i in range(len(rows) - 1):
        for j in range(NR):
            jj = (j + 1) % NR
            g.face((rows[i][j], rows[i][jj], rows[i + 1][jj], rows[i + 1][j]), [uv(i, j), uv(i, j + 1), uv(i + 1, j + 1), uv(i + 1, j)])
    g.turn(f0, last)
    f0 = len(g.f)
    prev = rows[0]                              # the lining
    for t, off, f in ((0.0, -0.0040, 0.9), (0.10, -0.0060, 0.5), (0.22, -0.0070, 0.2)):
        cur = [g.vert(skin(t, j / NR, off), dim(S(0.62, 0.60, 0.54) + (0.0,), f)) for j in range(NR)]
        for j in range(NR):
            jj = (j + 1) % NR
            g.face((prev[jj], prev[j], cur[j], cur[jj]), [((j + 1) / NR * 0.4, 0), (j / NR * 0.4, 0), (j / NR * 0.4, 0.01), ((j + 1) / NR * 0.4, 0.01)])
        prev = cur
    g.face(prev[::-1], [(0, 0)] * NR)
    g.turn(f0, lambda m: np.array([0.0, 1.0, 0.25]) - 6.0 * m * np.array([1, 0, 1]))
    # facings on both sides of the laces and a strip up the heel, each sewn down
    for sx in (-1, 1):
        for d_, k in ((0.0, 0.78), (0.030, 0.62)):
            edge = [skin(t, sx * (0.034 + d_ + 0.030 * smooth(0.36, 0.05, t)), 0.0008) for t in np.linspace(0.02, 0.42, 14)]
            tube(g, edge, 0.0016 if d_ == 0.0 else 0.0009, 5, dim(DYE, k), caps="round")
    for q in (0.455, 0.545):
        tube(g, [skin_point(k, q, 0, SLIM + 0.0006) for k in np.linspace(1.17, 1.86, 12)], 0.0010, 5, dim(DYE, 0.62), caps="round")
    g.mark(None)
    # the rubber over the toes, ribbed where it meets the canvas
    g.mat("kabat")
    cap = lambda q: 0.735 + 0.075 * abs(math.sin(TAU * q)) ** 2
    ts = [0.0, 0.0, 0.05, 0.12, 0.30, 0.50, 0.70, 0.86, 1.0]
    hs = [-0.0010, 0.0014, 0.0024, 0.0018, 0.0018, 0.0018, 0.0018, 0.0018, 0.0018]
    grub = lambda p, k=1.0: mix(dim(RUBBER, k * (1.0 + 0.05 * fbm(p, 24, 3))), dusty, 0.34 * smooth(0.10, 0.5, fbm(p, 34, 9)) + 0.20 * smooth(0.022, 0.006, p[1]))
    cr = []
    for t, h in zip(ts, hs):
        cr.append([])
        for j in range(NR):
            q = j / NR
            p = skin(cap(q) + (1.0 - cap(q)) * t, q, h)
            cr[-1].append(g.vert(p, grub(p, 0.7 if h < 0 else 1.0)))
    f0 = len(g.f)
    for i in range(len(cr) - 1):
        for j in range(NR):
            jj = (j + 1) % NR
            g.face((cr[i][j], cr[i][jj], cr[i + 1][jj], cr[i + 1][j]), [(ts[i] * 0.06, j * 0.012), (ts[i] * 0.06, j * 0.012 + 0.012), (ts[i + 1] * 0.06, j * 0.012 + 0.012), (ts[i + 1] * 0.06, j * 0.012)])
    round_toe(g, cr[-1], grub)
    g.turn(f0, lambda m: m - np.array([0.0, 0.042, 0.095]))
    # the sole's rubber wall with a coloured stripe, dark underneath
    n = 72
    O = lambda gr: boots.outline(n, gr)
    band = lambda P, y, c: [g.vert((x, y + 0.004 * smooth(0.13, 0.17, z), z), c((x, y, z)) if callable(c) else c) for x, z in P]
    sole = dim(S(0.30, 0.22, 0.14) + (0.0,), 0.8)
    stripe = dim(DYE, 0.95)
    sr = [band(O(-0.004), 0.0, dim(sole, 0.5)), band(O(0.0012), 0.0012, sole), band(O(0.0028), 0.0045, grub), band(O(0.0028), 0.0150, grub), band(O(0.0034), 0.0154, stripe), band(O(0.0034), 0.0186, stripe),
          band(O(0.0028), 0.0190, grub), band(O(0.0026), 0.0262, grub), band(O(0.0012), 0.0278, lambda p: grub(p, 0.95)), band(O(-0.0020), 0.0284, lambda p: grub(p, 0.9))]
    walls(g, sr, n)
    f0 = len(g.f)                               # the welt, in to the canvas
    welt = band(shrunk(O(0.0), 0.70, 0.93), 0.0296, lambda p: grub(p, 0.45))
    for i in range(n):
        ii = (i + 1) % n
        g.face((sr[-1][i], sr[-1][ii], welt[ii], welt[i]), [(i * 0.006, 0.05), (i * 0.006 + 0.006, 0.05), (i * 0.006 + 0.006, 0.06), (i * 0.006, 0.06)])
    g.turn(f0, (0, 1, 0))
    f0 = len(g.f)
    g.face(sr[0], [(x, z) for x, z in O(-0.004)])
    g.turn(f0, (0, -1, 0))
    g.mark(None)
    # eyelets and laces: five crossings and a bow
    ts = (0.055, 0.135, 0.215, 0.295, 0.375)
    wide = lambda t: 0.047 + 0.030 * smooth(0.36, 0.05, t)
    g.mat("steel")
    for t in ts:
        for sx in (-1, 1):
            p, q = skin(t, sx * wide(t), 0.0002), skin(t, sx * wide(t), 0.0018)
            turned(g, p, q, [(0, 0.0034), (0.8, 0.0034), (1.0, 0.0026), (0.7, 0.0016)], 9, S(0.70, 0.70, 0.68))
    g.mat("canvas")
    LACE = S(0.90, 0.89, 0.85)
    for a, b in zip(ts, ts[1:]):
        for sx in (-1, 1):
            tube(g, [skin(a + (b - a) * u, sx * (wide(a) + (-wide(b) - wide(a)) * u), 0.0030 + 0.0020 * math.sin(math.pi * u) + (0.0016 if sx > 0 else 0.0) * math.sin(math.pi * u)) for u in np.linspace(0, 1, 8)], 0.0021, 6, LACE, ry=0.0012, up=(0, 1, 0.6))
    tube(g, [skin(ts[-1], q, 0.0024) for q in np.linspace(-wide(ts[-1]), wide(ts[-1]), 7)], 0.0021, 6, LACE, ry=0.0012, up=(0, 1, 0.6))
    knot = skin(0.030, 0.0, 0.0065)
    for sx in (-1, 1):
        tube(g, [skin(ts[0], sx * wide(ts[0]), 0.0020), knot], 0.0021, 6, LACE)
        loop_ = [knot, knot + np.array([sx * 0.013, 0.008, 0.005]), knot + np.array([sx * 0.028, 0.004, 0.009]), knot + np.array([sx * 0.032, -0.006, 0.012]),
                 knot + np.array([sx * 0.019, -0.008, 0.010]), knot + np.array([sx * 0.004, -0.002, 0.003])]
        tube(g, spline(loop_, 18), 0.0019, 6, LACE)
        tube(g, spline([knot, knot + np.array([sx * 0.008, -0.006, 0.010]), knot + np.array([sx * 0.016, -0.022, 0.018])], 9), 0.0019, 6, LACE)
    turned(g, knot + np.array([-0.005, 0, 0]), knot + np.array([0.005, 0, 0]), [(0, 0.0028), (0.3, 0.0046), (0.7, 0.0046), (1, 0.0028)], 8, LACE)
    g.mark(None)
    k = len(g.v)
    g.mat("kotott")
    sock(g, 0.060, 0.158, 0.0585, WHITE, [(0.128, 0.137, S(0.62, 0.09, 0.08) + (0.0,)), (0.142, 0.149, S(0.10, 0.20, 0.44) + (0.0,))])
    g.mark("sock")
    return mirrored(g, side)


def szandal(side=1):
    """Leather sandals over long grey socks, as every fisherman knows is right."""
    g = Worn()
    grey = S(0.62, 0.61, 0.57) + (0.0,)
    g.mat("kotott")
    off = lambda k: -0.0150 + 0.0060 * smooth(1.0, 2.1, k)
    up = np.array([0.0, 0.0075, 0.0])
    foot = lambda k, q, o=0.0: skin_point(k, q, 0, off(k) + o) * np.array([1.0, 0.93, 0.97]) + up
    K = list(np.linspace(1.0, 2.0, 12)) + list(np.linspace(2.08, 2.72, 8)) + [K_TOE]
    rows = []
    darn = S(0.15, 0.22, 0.37) + (0.0,)
    for k in K:
        row = []
        for j in range(NR):
            p = foot(k, j / NR)
            c = mix(grey, darn, smooth(2.56, 2.60, k))         # toe and stripes in another wool
            row.append(g.vert(p, dim(c, 1.0 + 0.06 * fbm(p, 22, 3) - 0.10 * smooth(0.3, -0.6, math.cos(TAU * j / NR)))))
        rows.append(row)
    f0 = len(g.f)
    for i in range(len(rows) - 1):
        for j in range(NR):
            jj = (j + 1) % NR
            g.face((rows[i][j], rows[i][jj], rows[i + 1][jj], rows[i + 1][j]), [(j * 0.013, K[i] * 0.10), (j * 0.013 + 0.013, K[i] * 0.10), (j * 0.013 + 0.013, K[i + 1] * 0.10), (j * 0.013, K[i + 1] * 0.10)])
    round_toe(g, rows[-1], darn)
    g.turn(f0, last)
    g.mark(None)
    sock(g, 0.100, 0.198, 0.0592, grey, [(0.166, 0.174, darn), (0.180, 0.187, darn)])
    g.mark("sock")
    sock_faces = len(g.f)
    # the sole: dark rubber, a layer of cork, the leather one stands on
    g.mat("kabat")
    n = 72
    O = lambda gr: boots.outline(n, gr)
    band = lambda P, y, c: [g.vert((x, y + 0.004 * smooth(0.13, 0.17, z), z), c) for x, z in P]
    black, cork, tan = S(0.12, 0.11, 0.10) + (0.0,), S(0.66, 0.49, 0.31) + (0.0,), S(0.52, 0.34, 0.20) + (0.0,)
    sr = [band(O(-0.003), 0.0, dim(black, 0.6)), band(O(0.0020), 0.0014, black), band(O(0.0030), 0.0090, black), band(O(0.0016), 0.0096, dim(cork, 0.8)), band(O(0.0020), 0.0160, cork), band(O(0.0030), 0.0166, dim(tan, 0.9)),
          band(O(0.0026), 0.0205, tan), band(O(0.0008), 0.0218, dim(tan, 1.05))]
    walls(g, sr, n)
    f0 = len(g.f)
    g.face(sr[0], [(x, z) for x, z in O(-0.003)])
    g.turn(f0, (0, -1, 0))
    f0 = len(g.f)
    bed = [tuple(q) for q in O(0.0008)]
    m = mesh2d(bed, [], [(x, z) for x in np.arange(-0.07, 0.08, 0.012) for z in np.arange(-0.08, 0.17, 0.012)], (), 0.006)
    lay(g, m, lambda x, z: (x, 0.0218 + 0.004 * smooth(0.13, 0.17, z) - 0.0012 * smooth(0.004, 0.016, float(edge_dist(np.array([[x, z]]), bed)[0])), z),
        lambda p, x, z: dim(tan, (0.98 + 0.10 * fbm(p, 26, 5)) * (1.0 - 0.30 * smooth(0.05, 0.0, math.hypot((x - boots.bend(z)) * 1.2, z + 0.045)) - 0.25 * smooth(0.045, 0.0, math.hypot(x - boots.bend(z), z - 0.105)))))
    g.turn(f0, (0, 1, 0))
    g.mark(None)

    tree = BVHTree.FromPolygons([tuple(map(float, v)) for v in g.v], [list(map(int, f)) for f in g.f[:sock_faces]])

    def rests(p, n0):
        """The nearest place on the sock as it was made, and which way is out there."""
        q, n, _, _ = tree.find_nearest(tuple(map(float, p)))
        n = np.array(n)
        return np.array(q), n if n @ n0 > 0 else -n

    def soft(A, times, keep=0):
        for _ in range(times):
            B = A.copy()
            B[1:-1] = (A[:-2] + 2 * A[1:-1] + A[2:]) / 4
            A = B
            if A.shape[1] > 2 and not keep:
                B = A.copy()
                B[:, 1:-1] = (A[:, :-2] + 2 * A[:, 1:-1] + A[:, 2:]) / 4
                A = B
        return A

    def belt(line, wide, col=DYE, thick=0.0028):
        """A strap lying on the sock along line(t) -> (k, q)."""
        N = 26
        sec = [(-1.0, -0.0008, 0.5), (-1.0, 0.65, 0.8), (-0.86, 1.0, 1.0), (-0.70, 1.0, 1.0), (-0.62, 0.84, 0.66), (-0.54, 1.0, 1.0), (0.0, 1.06, 1.0), (0.54, 1.0, 1.0), (0.62, 0.84, 0.66), (0.70, 1.0, 1.0), (0.86, 1.0, 1.0), (1.0, 0.65, 0.8), (1.0, -0.0008, 0.5)]
        T = np.linspace(0, 1, N)
        U = [unit(foot(*line(t), 0.004) - foot(*line(t), 0.0)) for t in T]
        C_ = soft(np.array([[rests(foot(*line(t)), u)[0]] for t, u in zip(T, U)]), 3)[:, 0]
        # how high the sock stands over the flat strap at each of its places, felt from outside
        P, H = np.zeros((N, len(sec), 3)), np.zeros((N, len(sec), 1))
        for i in range(N):
            d_ = unit(C_[min(i + 1, N - 1)] - C_[max(i - 1, 0)])
            w = unit(np.cross(U[i], d_))
            for a, (x, h, s_) in enumerate(sec):
                P[i, a] = C_[i] + w * x * wide / 2
                hit = tree.ray_cast(tuple(map(float, P[i, a] + U[i] * 0.05)), tuple(map(float, -U[i])))
                H[i, a] = 0.05 - hit[3] if hit[0] is not None else (H[i, a - 1] if a else 0.0)
        H = soft(np.maximum(H, soft(H, 5)), 1)
        rs = []
        for i in range(N):
            rs.append([g.vert(P[i, a] + U[i] * (H[i, a, 0] + (0.0009 + h * thick if h > 0 else -0.0015)), dim(col, s_)) for a, (x, h, s_) in enumerate(sec)])
        f0 = len(g.f)
        for i in range(N - 1):
            for q in range(len(sec) - 1):
                g.face((rs[i][q], rs[i + 1][q], rs[i + 1][q + 1], rs[i][q + 1]), [(i * 0.006, q * 0.003), (i * 0.006 + 0.006, q * 0.003), (i * 0.006 + 0.006, q * 0.003 + 0.003), (i * 0.006, q * 0.003 + 0.003)])
        g.turn(f0, last)
        return C_
    g.mat("kabat")
    belt(lambda t: (2.50 - 0.05 * math.sin(math.pi * t), -0.285 + 0.57 * t), 0.030)
    belt(lambda t: (2.02 - 0.06 * math.sin(math.pi * t), -0.275 + 0.55 * t), 0.030)
    belt(lambda t: (1.98 - 0.62 * math.sin(math.pi * t) ** 0.8, 0.235 + 0.53 * t), 0.020)
    belt(lambda t: (2.46 - 0.42 * t, 0.002), 0.018, dim(DYE, 0.92))
    g.mark(None)
    g.mat("steel")
    nn = unit(foot(1.985, 0.205, 0.006) - foot(1.985, 0.205, 0.0))
    c = rests(foot(1.985, 0.205), nn)[0] + nn * 0.0046
    d_ = unit(foot(1.985, 0.225) - foot(1.985, 0.185))
    w = unit(np.cross(nn, d_))
    fr = [c + w * (0.0185 * math.copysign(abs(math.cos(u)) ** 0.4, math.cos(u))) + d_ * (0.0110 * math.copysign(abs(math.sin(u)) ** 0.4, math.sin(u))) for u in np.linspace(0, TAU, 26, endpoint=False)]
    tube(g, fr, 0.0020, 6, S(0.76, 0.68, 0.48), closed=True)
    tube(g, [c - d_ * 0.011, c + nn * 0.0022, c + d_ * 0.0125], 0.0015, 6, S(0.76, 0.68, 0.48))
    g.mark(None)
    return mirrored(g, side)


# --- on the back and round the neck ---------------------------------------------------------------------

def back_z(x, y, off):
    """The picker's back (z) at a height, off over the skin."""
    r = body_r(y) + off
    return -FLAT * math.sqrt(max(1e-4, r * r - x * x))


def hatizsak():
    """An old canvas rucksack: a flap with two leather straps, a pocket in front, a flask on one side, a
    rolled blanket under it, a snail sewn on the flap. Its leather shoulder straps are the basket's
    (characters.py: build_straps). The game moves it out by the thickness of the coat."""
    g = Worn()
    OFF = 0.0150
    CAN, DEEP = S(0.40, 0.42, 0.27), S(0.27, 0.29, 0.18)
    y0, y1 = 0.462, 0.798
    n = 60
    hw = lambda y: 0.150 - 0.020 * smooth(y0, y1, y)
    deep = lambda y: 0.112 + 0.020 * math.sin(math.pi * min(1.0, max(0.0, (y - y0) / (y1 - y0)))) ** 0.8 - 0.030 * smooth(0.70, y1, y)

    def body(x_, q, y, k=1.0, off=0.0):
        """x_ across (-1..1), q from the picker's back (0) outwards (1)."""
        x = x_ * hw(y) * k
        return np.array([x, y, back_z(x, max(0.47, y), OFF) - deep(y) * (0.5 + (q - 0.5) * k) - off])

    def loop_(y, k=1.0):
        pts = []
        for i in range(n):
            t = TAU * i / n
            c, s = math.cos(t), math.sin(t)
            x_, q = math.copysign(abs(c) ** 0.46, c), 0.5 - 0.5 * math.copysign(abs(s) ** 0.46, s)
            p = body(x_, q, y, k)
            v = (y - y0) / (y1 - y0)
            o = 0.0045 * fbm((x_, y * 9, q), 2.2, 3) + 0.0030 * math.sin(y * 90 + 2.4 * x_ + 2 * q) * smooth(0.25, 0.7, q) * (1 - v)
            pts.append(p + unit((c, 0, -s)) * o)
        return pts
    tone = lambda p, i=0, k=0: dim(CAN, (1.0 + 0.10 * fbm(p, 16, 4)) * (0.82 + 0.18 * smooth(y0, y0 + 0.05, p[1])))
    g.mat("canvas")
    f0 = len(g.f)
    lv = [(y0 - 0.004, 0.70), (y0 - 0.002, 0.86), (y0 + 0.006, 0.955), (y0 + 0.020, 1.0)] + [(y, 1.0) for y in np.linspace(y0 + 0.045, y1 - 0.02, 13)] + [(y1 - 0.006, 0.97), (y1 + 0.004, 0.86), (y1 + 0.006, 0.60)]
    loft(g, [loop_(y, k) for y, k in lv], tone, caps=(True, True))
    mid = np.array([0, 0.63, back_z(0, 0.63, OFF) - 0.06])
    g.turn(f0, lambda m: (m - mid) * np.array([1, 0.45, 1.4]))
    # the seams up its two outer edges
    for sx in (1, -1):
        tube(g, [body(sx * 0.93, 0.965, y, 1.0, 0.0) + np.array([sx * 0.003, 0, -0.003]) for y in np.linspace(y0 + 0.02, y1 - 0.03, 18)], 0.0032, 6, DEEP)
    # the flap, over the top and down in front
    way = spline([(0.785, 0.00, 0), (0.815, 0.10, 0), (0.829, 0.38, 0), (0.824, 0.74, 0), (0.798, 1.00, 0), (0.755, 1.095, 0), (0.700, 1.10, 0), (0.648, 1.07, 0)], 40)

    def flap(u, v):
        i = min(int(v * 39), 38)
        w = way[i] + (way[i + 1] - way[i]) * (v * 39 - i)
        y, q = float(w[0]), float(w[1])
        x_ = (2 * u - 1) * (0.96 + 0.05 * smooth(0.4, 0.8, v)) * (1.0 - 0.16 * max(0.0, abs(2 * u - 1) - 0.72) / 0.28 * smooth(0.86, 1.0, v))
        yy = min(y, y1)
        p = body(x_, q, yy)
        ar = abs(2 * u - 1)
        p[1] = y - 0.020 * smooth(0.70, 1.0, ar) * smooth(0.75, 0.3, v) - 0.006 * math.sin(math.pi * u) * smooth(0.9, 1.0, v)
        p[2] += (0.018 * smooth(0.80, 1.0, ar) - 0.0035 * math.sin(u * 9 + 1) * smooth(0.5, 1.0, v)) * smooth(0.35, 0.8, v)
        return p
    cloth(g, flap, 26, 34, lambda p, u, v, side: dim(CAN if side > 0 else DEEP, (1.04 + 0.10 * fbm(p, 16, 4)) * (0.92 if 0.03 < min(u, 1 - u, 1 - v) < 0.05 else 1.0)), 0.0044, "canvas")
    f1 = [flap(0.012, v) for v in np.linspace(0.16, 0.985, 26)] + [flap(u, 0.988) for u in np.linspace(0.05, 0.95, 24)] + [flap(0.988, v) for v in np.linspace(0.985, 0.16, 26)]
    g.mat("leather")
    tube(g, f1, 0.0042, 7, LEA)
    # two straps with buckles from the flap down
    SIDE = 1.0 if np.cross(flap(0.52, 0.8) - flap(0.48, 0.8), flap(0.5, 0.81) - flap(0.5, 0.79))[2] < 0 else -1.0
    for x_ in (-0.46, 0.46):
        u = 0.5 + x_ / 2
        pts = [flap(u, v) + unit(np.cross(flap(u + 0.02, v) - flap(u - 0.02, v), flap(u, v + 0.01) - flap(u, v - 0.01))) * SIDE * 0.0058 for v in np.linspace(0.30, 0.98, 26)]
        low = [body(x_, 1.0, y, 1.0, 0.0050) for y in (0.634, 0.618, 0.602)]
        tube(g, spline(pts + low, 60), 0.0118, 8, lambda i, j, p: dim(LEA, 0.95 + 0.12 * fbm(p, 40, 6)), ry=0.0021, up=(0, 0.15, -1), square=0.8)
        g.mat("steel")
        c = body(x_, 1.0, 0.626, 1.0, 0.0070)
        ex, ey, ez = np.array([1.0, 0, 0]), np.array([0, 1.0, 0]), np.array([0, 0, -1.0])
        fr = [c + ex * (0.0168 * math.copysign(abs(math.cos(t)) ** 0.4, math.cos(t))) + ey * (0.0125 * math.copysign(abs(math.sin(t)) ** 0.4, math.sin(t))) for t in np.linspace(0, TAU, 26, endpoint=False)]
        tube(g, fr, 0.0022, 6, BRASS, closed=True)
        tube(g, [c + ey * 0.0125, c + ez * 0.003, c - ey * 0.0135], 0.0016, 6, BRASS)
        g.mat("leather")
    # the pocket in front with its own flap
    g.mat("canvas")

    def pocket(x_, yk, d, y_lo=0.478, y_hi=0.582, w=0.092):
        y = y_lo + (y_hi - y_lo) * yk
        base = body(x_ * w / hw(y), 1.0, y)
        return base + np.array([0, 0, -d])
    f0 = len(g.f)
    loops = []
    m_ = 40
    for d, k in ((-0.004, 1.0), (0.010, 1.0), (0.022, 0.985), (0.029, 0.93), (0.032, 0.80), (0.033, 0.45)):
        lp = []
        for i in range(m_):
            t = TAU * i / m_
            c, s = math.cos(t), math.sin(t)
            lp.append(pocket(math.copysign(abs(c) ** 0.42, c) * k, 0.5 + 0.5 * math.copysign(abs(s) ** 0.42, s) * k, d + 0.0015 * math.sin(5 * t + d * 200)))
        loops.append(lp)
    loft(g, loops, lambda p, i, k: dim(CAN, (0.98 + 0.10 * fbm(p, 16, 7)) * (0.7 if i == 0 else 1.0)), caps=(False, True))
    g.turn(f0, lambda m: m - pocket(0.0, 0.5, 0.010))
    lid = lambda u, v: pocket((2 * u - 1) * 1.07, 1.06 - 0.46 * v - 0.05 * math.sin(math.pi * u) * v, 0.006 + 0.034 * smooth(0.0, 0.35, v) - 0.004 * smooth(0.8, 1.0, abs(2 * u - 1)))
    cloth(g, lid, 16, 10, lambda p, u, v, side: dim(CAN if side > 0 else DEEP, 1.03 + 0.10 * fbm(p, 16, 5)), 0.0040, "canvas")
    g.mat("leather")
    tube(g, [lid(0.0, v) for v in np.linspace(0.1, 1, 8)] + [lid(u, 1.0) for u in np.linspace(0.06, 0.94, 14)] + [lid(1.0, v) for v in np.linspace(1, 0.1, 8)], 0.0034, 6, LEA)
    c = lid(0.5, 0.80) + np.array([0, 0, -0.003])
    tube(g, [c + np.array([0, 0.022, 0.0005]), c, c - np.array([0, 0.024, -0.0005])], 0.0085, 8, LEA, ry=0.0020, up=(0, 0, -1), square=0.7)
    g.mat("steel")
    stud(g, c + np.array([0, -0.010, -0.0016]), np.array([0, 0, -1.0]), 0.0064, BRASS)
    # the loop one carries it by
    g.mat("leather")
    z0 = back_z(0, 0.80, OFF)
    tube(g, spline([(-0.030, 0.806, z0 - 0.012), (-0.026, 0.838, z0 - 0.006), (0.0, 0.852, z0 - 0.004), (0.026, 0.838, z0 - 0.006), (0.030, 0.806, z0 - 0.012)], 20), 0.0060, 8, LEA, ry=0.0028, up=(0, 1, 0))
    # a snail sewn on the flap
    g.mat("canvas")
    ctr = 0.712

    def pz(x, y):
        lo, hi = 0.45, 1.0                    # the flap hangs down: the further along it, the lower
        for _ in range(22):
            m = (lo + hi) / 2
            lo, hi = (m, hi) if flap(0.5 + x / (2 * hw(ctr)), m)[1] > y else (lo, m)
        return flap(0.5 + x / (2 * hw(ctr)), lo)[2] - 0.0062
    disc = [(0.034 * math.cos(t), ctr + 0.034 * math.sin(t)) for t in np.linspace(0, TAU, 40, endpoint=False)]
    f0 = len(g.f)
    lay(g, mesh2d(disc, [], [(x, ctr + y) for x in np.arange(-0.03, 0.03, 0.009) for y in np.arange(-0.03, 0.03, 0.009)], gap=0.004), lambda x, y: (x, y, pz(x, y)), S(0.85, 0.78, 0.58))
    g.turn(f0, (0, 0, -1))
    edge = [np.array([x, y, pz(x, y) - 0.0004]) for x, y in disc]
    tube(g, edge, 0.0022, 6, S(0.55, 0.16, 0.10), closed=True)
    at = lambda x, y: np.array([x, ctr + y, pz(x, ctr + y) - 0.0018])
    tube(g, spline([at(0.023, 0.010), at(0.021, -0.006), at(0.010, -0.014), at(-0.008, -0.0155), at(-0.024, -0.015)], 20), [0.0026] * 4 + [0.0030] * 10 + [0.0024, 0.0020, 0.0016, 0.0012, 0.0010, 0.0008], 6, S(0.30, 0.22, 0.13))
    tube(g, [at(-0.003 + math.cos(t) * r, 0.002 + math.sin(t) * r) for t, r in ((-1.2 + 0.42 * i, 0.0145 * (1 - i / 38) ** 0.9) for i in range(35))], 0.0020, 6, S(0.62, 0.36, 0.15))
    for dx in (0.0, 0.007):
        tube(g, [at(0.021 + dx * 0.5, 0.010), at(0.024 + dx, 0.020)], 0.0011, 5, S(0.30, 0.22, 0.13))
    # a felt-covered flask at the picker's right side
    fx, fy = -(hw(0.55) + 0.026), 0.556
    fz = back_z(-0.12, 0.55, OFF) - 0.070
    prof = [(0.000, 0.010), (0.006, 0.036), (0.020, 0.046), (0.060, 0.050), (0.095, 0.046), (0.112, 0.030), (0.118, 0.016)]
    f0 = len(g.f)
    loops = [[np.array([fx + 0.56 * r * math.cos(t), fy - 0.06 + h, fz + r * math.sin(t)]) for t in np.linspace(0, TAU, 26, endpoint=False)] for h, r in prof]
    g.mat("canvas")
    loft(g, loops, lambda p, i, k: dim(S(0.34, 0.24, 0.16), 1.0 + 0.10 * fbm(p, 24, 3)), caps=(True, True))
    g.turn(f0, lambda m: m - np.array([fx, fy, fz]))
    g.mat("alu")
    turned(g, np.array([fx, fy + 0.056, fz]), np.array([fx, fy + 0.084, fz]), [(0, 0.013), (0.4, 0.013), (0.42, 0.0165), (0.95, 0.0165), (1.0, 0.0140)], 16, S(0.70, 0.71, 0.72))
    g.mat("leather")
    for y in (fy - 0.030, fy + 0.026):
        tube(g, [np.array([fx + (0.56 * 0.052) * math.cos(t), y, fz + 0.052 * math.sin(t)]) for t in np.linspace(0, TAU, 30, endpoint=False)], 0.0020, 8, LEA, ry=0.0068, up=(0, 1, 0), closed=True, square=0.7)
    # the blanket rolled up under it, two straps round it
    by, br = 0.420, 0.043
    bz = back_z(0, 0.47, OFF) - 0.066
    wool, line = S(0.50, 0.15, 0.10), S(0.84, 0.78, 0.62)
    g.mat("gyapju")
    f0 = len(g.f)
    xs = [-0.158, -0.157, -0.150] + list(np.linspace(-0.140, 0.140, 29)) + [0.150, 0.157, 0.158]
    rs = [0.80, 0.95, 1.0] + [1.0] * 29 + [1.0, 0.95, 0.80]
    pinch = lambda x: 1.0 - 0.13 * (math.exp(-((x - 0.080) / 0.016) ** 2) + math.exp(-((x + 0.080) / 0.016) ** 2))
    sec = 30
    curl = lambda t: 1.0 + 0.10 * ((t / TAU) % 1.0) - 0.05       # the edge of the last turn shows
    loops = [[np.array([x, by + br * k * pinch(x) * curl(t) * math.sin(t), bz + br * k * pinch(x) * curl(t) * math.cos(t)]) for t in np.linspace(0.6, 0.6 + TAU, sec, endpoint=False)] for x, k in zip(xs, rs)]
    loft(g, loops, lambda p, i, k: dim(line if any(abs(abs(p[0]) - q) < 0.0065 for q in (0.108, 0.124, 0.0)) else wool, 1.0 + 0.08 * fbm(p, 20, 4)), caps=(False, False))
    g.turn(f0, lambda m: m - np.array([m[0], by, bz]))
    for sx in (1, -1):                        # the ends show how it is rolled
        f0 = len(g.f)
        c = np.array([sx * 0.1575, by, bz])
        turns = 3.2
        a_, b_ = [], []
        for i in range(74):
            t = i / 73 * turns * TAU
            r = br * 0.80 * (i / 73)
            for lst, w in ((a_, 0.0), (b_, br * 0.80 / turns * 0.94)):
                q = min(br * 0.86, r + w)
                lst.append(g.vert(c + np.array([sx * (0.0030 if w == 0.0 else -0.0035), math.sin(t) * q, math.cos(t) * q]), dim(wool, 1.05 if w == 0.0 else 0.35)))
        for i in range(73):
            g.face((a_[i], a_[i + 1], b_[i + 1], b_[i]), [(i * 0.006, 0), (i * 0.006 + 0.006, 0), (i * 0.006 + 0.006, 0.01), (i * 0.006, 0.01)])
        disc_ = [g.vert(c + np.array([-sx * 0.0040, math.sin(t) * br * 0.84, math.cos(t) * br * 0.84]), dim(wool, 0.22)) for t in np.linspace(0, TAU, 24, endpoint=False)]
        g.face(disc_, [(math.cos(t) * br, math.sin(t) * br) for t in np.linspace(0, TAU, 24, endpoint=False)])
        g.turn(f0, (sx, 0, 0))
    g.mat("leather")
    for sx in (1, -1):
        x = sx * 0.080
        top_ = np.array([x, y0 + 0.012, bz - 0.030])
        rr = br * 0.90
        pts = [np.array([x, by + rr * math.sin(t), bz + rr * math.cos(t)]) for t in np.linspace(0.0, TAU, 30, endpoint=False)]
        tube(g, pts, 0.0090, 8, LEA, ry=0.0019, up=lambda i, p=pts: p[i] - np.array([x, by, bz]), closed=True, square=0.8)
        tube(g, [pts[7], top_ + np.array([0, 0.016, 0.0])], 0.0090, 8, LEA, ry=0.0019, up=(0, 0, -1), square=0.8)
    g.mark("spine")
    return g


def sal(thick):
    """A knitted scarf, twice round the neck and its two ends down the chest. thick: over a coat's collar."""
    g = Worn()
    g.mat("kotott")
    off = 0.0345 if thick else 0.0165
    red, cream = S(0.70, 0.09, 0.08) + (0.0,), S(0.90, 0.87, 0.78) + (0.0,)
    N, K = 150, 22
    yc = lambda a: 0.842 + 0.017 * (1 - math.cos(a)) + 0.0035 * math.sin(3 * a + 0.6)
    H, T_ = 0.0325, 0.0165
    for turn_, (dy, do, tw) in enumerate(((-0.0115, 0.0, 0.0), (0.0115, 0.0025, 1.9))):
        rows = []
        for i in range(N):
            a = TAU * i / N
            sl = 0.0075 * math.sin(a - 0.9 + turn_ * math.pi)          # the two turns slip over each other
            y = yc(a) + dy + sl
            d = np.array([math.sin(a), 0.0, math.cos(a) * FLAT])
            row = []
            for k in range(K):
                t = TAU * k / K
                w = 1.0 + 0.17 * math.cos(4 * t + 2.0 * math.sin(a * 1.5 + tw) + tw) + 0.06 * math.sin(7 * t + 5 * a)
                h, o = H * 0.62 * w * math.sin(t), T_ * w * math.cos(t)
                yy = y + h
                base = body_r(max(yy, BELLY)) + off + T_ * 0.55 + do + 0.004 * (dy < 0)
                p = np.array([0, yy, 0]) + d * (base + o)
                along = a * R + turn_ * 0.9
                c = cream if (along / 0.075) % 1.0 < 0.34 else red
                row.append(g.vert(p, dim(c, (0.66 + 0.34 * smooth(0.86, 1.12, w)) * (1.0 + 0.05 * fbm(p, 20, 3)))))
            rows.append(row)
        for i in range(N):
            j = (i + 1) % N
            for k in range(K):
                q = (k + 1) % K
                g.face((rows[i][k], rows[j][k], rows[j][q], rows[i][q]), [(i * 0.0118, k * 0.0055), (i * 0.0118 + 0.0118, k * 0.0055), (i * 0.0118 + 0.0118, k * 0.0055 + 0.0055), (i * 0.0118, k * 0.0055 + 0.0055)])
    g.mark(skirt)
    # the ends come out from under it and hang clear of what is under them: the shirt (thin), or the
    # thickest of the coats and vests with its flap, strips and strings (thick)
    lie = 0.0335 if thick else 0.0215
    for a0, a1, y1, o2, sd in ((0.50, 0.42, 0.592, 0.0, 0.0), (0.33, 0.20, 0.648, 0.0085, 2.0)):
        rows = []
        n = 30
        wd = 0.066
        m = 12
        for side in (1, -1):
            rs = []
            for i in range(n + 1):
                t = i / n
                y = 0.836 - (0.836 - y1) * t
                am = a0 + (a1 - a0) * t + 0.03 * math.sin(t * 5 + sd)
                w = wd * (0.72 + 0.28 * smooth(0.0, 0.35, t))
                row = []
                for j in range(m + 1):
                    u = j / m - 0.5
                    a = am + u * w / R
                    r = body_r(max(y, BELLY)) + lie + o2 + 0.0040 * math.sin(u * 11 + t * 3 + sd) * (1 - 0.5 * t) + 0.012 * smooth(0.16, 0.0, t)
                    r += side * 0.0036 * (1 - (2 * abs(u)) ** 6)
                    y_ = y - (0.004 * math.sin(u * 5 + sd) if i == n else 0)
                    L = t * (0.836 - y1)
                    c = cream if ((L + 0.012) / 0.050) % 1.0 < 0.36 else red
                    row.append(g.vert((math.sin(a) * r, y_, math.cos(a) * r * FLAT), dim(c, (1.0 if side > 0 else 0.55) * (1.0 + 0.05 * math.cos(j * math.pi)))))
                rs.append(row)
            for i in range(n):
                for j in range(m):
                    f = (rs[i][j], rs[i + 1][j], rs[i + 1][j + 1], rs[i][j + 1])
                    uv = [(j * 0.006, i * 0.008), (j * 0.006, i * 0.008 + 0.008), (j * 0.006 + 0.006, i * 0.008 + 0.008), (j * 0.006 + 0.006, i * 0.008)]
                    g.face(f if side > 0 else f[::-1], uv if side > 0 else uv[::-1])
            rows.append(rs)
        A, B = rows
        rim = [(i, 0) for i in range(n)] + [(n, j) for j in range(m)] + [(i, m) for i in range(n, 0, -1)] + [(0, j) for j in range(m, 0, -1)]
        f0 = len(g.f)
        for q in range(len(rim)):
            (i, j), (k, l) = rim[q], rim[(q + 1) % len(rim)]
            g.face((A[i][j], B[i][j], B[k][l], A[k][l]), [(0, 0), (0.004, 0), (0.004, 0.006), (0, 0.006)])
        cen = np.array([math.sin((a0 + a1) / 2) * 0.27, (0.836 + y1) / 2, math.cos((a0 + a1) / 2) * 0.25])
        g.turn(f0, lambda p, c=cen: (p - c) * np.array([1.0, 0.4, 0.2]))
        for j in range(0, m + 1, 2):          # the fringe
            p = np.array(g.v[A[n][j]]) * 0.5 + np.array(g.v[B[n][j]]) * 0.5
            nn = unit(p * np.array([1, 0, 1]))
            sw = 0.004 * math.sin(j * 1.9 + sd)
            c = cream if (j // 2) % 2 else red
            tube(g, [p + np.array([0, 0.004, 0]), p + np.array([sw * 0.4, -0.012, 0]) + nn * 0.001, p + np.array([sw, -0.030, 0]) + nn * 0.0015], [0.0030, 0.0026, 0.0014], 6, c)
        g.mark(skirt)
    return g
