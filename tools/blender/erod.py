"""Csigaszedő: the old frontier fort on its hill, built with the kits of usa.py and epulet.py. Called by videk.py.

  var_fal_a, _b  4.2 m of the stockade, its rails on the front (+z), which looks into the yard; b has a loophole at x 0.30
  var_fal_c      the low stone wall that mends it, its top flat 1.50 m over the ground (from a friend's hands one gets up there)
  var_kapu       5.4 m of the stockade with the gate: two square posts, the beam across, what is left of its leaves
  var_torony     the blockhouse: squared logs on a stone foot, the upper storey wider than the lower, the doorway towards +z
  var_palota     a corner of the officers' house: one wall with two windows, a shorter one, the chimney
  var_ko_a, _b   fallen blocks
  agyu           the old cannon, its muzzle towards +z
  zaszlorud      the flag pole, its foot at the origin
"""
import math

import numpy as np

from epulet import MOSS, Plane, courses
from plants import blob
from shapes import S, TAU, Geo, box, build, fbm, lathe, mix, mul, rod, rot, smooth, spline, tube, turned, unit, worn
from usa import FIELD, face, fret, shakes, stick

LIMESTONE = S(0.62, 0.585, 0.51)
MORTAR = S(0.52, 0.48, 0.41)
LICHEN = S(0.40, 0.42, 0.27)
WOOD = S(0.385, 0.355, 0.310)
IRON = S(0.20, 0.165, 0.145)
CLAY = S(0.60, 0.555, 0.47)
GATE_H = 3.05                             # the underside of the gate's beam
LOW, FOOT, COURSE, LOG = 1.95, 0.30, 0.27, 0.20      # the blockhouse: half as wide below, the height of its stone foot, of a log, how thick that is
UP = 2.27                                 # half as wide above
FLOOR = FOOT + 8 * COURSE + 0.16          # its upper floor
TOP = FLOOR + 6 * COURSE
EAVE, EAVE_Y, TIP = 2.57, TOP - 0.12, TOP + 1.72


def aged(p, k=1.0, seed=0.0, foot=0.0):
    """Timber silver from a hundred and fifty winters, dark and green at its foot."""
    c = mul(WOOD, k * (0.82 + 0.32 * fbm((p[0] * 5, p[1] * 5, p[2] * 5), 1.3, seed)))
    c = mix(c, S(0.54, 0.52, 0.475), 0.60 * smooth(0.0, 0.5, fbm((p[0] * 2, p[1] * 1.2, p[2] * 2), 1.3, seed + 7)))
    c = mix(c, S(0.21, 0.185, 0.125), 0.62 * smooth(foot + 0.60, foot - 0.05, p[1] + 0.2 * fbm(p, 2.0, seed)))
    return mix(c, S(0.29, 0.33, 0.165), 0.45 * smooth(0.12, 0.55, fbm(p, 1.4, seed + 3) + 0.35 * smooth(foot + 1.0, foot, p[1])))


# ------------------------------------------------------------------ masonry

def mauer(g, L, tops, T, seed, holes=(), y0=-0.55, row=(0.20, 0.34), length=(0.34, 0.80), moss=0.75, caps=False):
    """A wall of coursed rubble along x round the origin, T thick (z), its height following tops. holes:
    [(middle, fn(y) -> half width or None)]. caps: good flat stones lie along its top."""
    rnd = np.random.default_rng(seed)
    ht = lambda s: float(np.interp(s, np.linspace(-L / 2, L / 2, len(tops)), tops))

    def cut(x, y, w, h):
        """What is left of a stone where there are openings."""
        parts = [(x - w / 2, x + w / 2)]
        for c, fn in holes:
            hw = max((fn(q) or 0.0) for q in (y - h * 0.4, y, y + h * 0.4))
            if hw <= 0:
                continue
            new = []
            for a, b in parts:
                if b <= c - hw or a >= c + hw:
                    new.append((a, b))
                else:
                    if a < c - hw:
                        new.append((a, c - hw))
                    if b > c + hw:
                        new.append((c + hw, b))
            parts = new
        return [(a, b) for a, b in parts if b - a > 0.09]
    top = max(tops)
    leaf = min(0.30, T * 0.46)
    for side in (1, -1):
        for x, y, w, h in courses(-L / 2, L / 2, y0, top, seed * 10 + (side > 0), row, length):
            lim = ht(x) + 0.09 * math.sin(x * 5 + seed + side)
            if y - h / 2 > lim - (0.02 if caps else 0.07):
                continue
            if caps and y + h / 2 > ht(x) - 0.13:
                h2 = ht(x) - 0.13 - (y - h / 2)
                if h2 < 0.07:
                    continue
                y, h = y - h / 2 + h2 / 2, h2
            for a, b in cut(x, y, w, h):
                xm, wm = (a + b) / 2, b - a
                loose = y + h > lim - 0.05 and not caps
                t = leaf * rnd.uniform(0.94, 1.10)
                tone = mul(mix(LIMESTONE, S(0.50, 0.49, 0.46), rnd.random()), rnd.uniform(0.78, 1.10))
                sd = rnd.uniform(0, 90)
                M = rot((0, 1, 0), rnd.normal(0, 0.06 if loose else 0.010)) @ rot((0, 0, 1), rnd.normal(0, 0.06 if loose else 0.008))
                k = rnd.uniform(-1, 1, 8) * 0.06

                def shape(l, k=k):
                    i = (l[0] > 0) * 1 + (l[1] > 0) * 2 + (l[2] > 0) * 4
                    return l * (1 + k[i], 1 + k[(i + 3) % 8], 1 + 0.5 * k[(i + 5) % 8])

                def col(l, p, tone=tone, sd=sd, h=h, loose=loose):
                    m = smooth(-0.02, 0.46, fbm(p, 1.1, 4.0) + 0.30 * (l[1] > h * 0.3) + 0.45 * smooth(0.7, 0.0, p[1]) + (0.22 if loose else 0.0))
                    return mix(mul(tone, 0.88 + 0.2 * fbm(p, 4, sd)), mul(LICHEN, 0.75 + 0.4 * fbm(p, 7, 2)), moss * m)
                box(g.mat("ko"), (xm, y, side * (T / 2 - t / 2 + rnd.uniform(-0.012, 0.018))), (wm - 0.014, h - 0.013, t), min(wm, h) * 0.13, M, col, shape)
    # mortar and rubble inside it, with the reveals of its openings
    n = max(4, int(L / 0.20))
    xs = np.linspace(-L / 2 + 0.05, L / 2 - 0.05, n + 1)
    g.mat("ko")
    dark = mul(MORTAR, 0.70)
    for i in range(n):
        xm = (xs[i] + xs[i + 1]) / 2
        t = max(0.0, ht(xm) - (0.13 if caps else 0.17))
        gaps = []
        for c, fn in holes:
            ys = [q for q in np.arange(y0, top + 0.1, 0.05) if (fn(q) or 0.0) > abs(xm - c) - 0.04]
            if ys:
                gaps.append((min(ys) - 0.02, max(ys) + 0.05))
        spans, lo = [], y0
        for a, b in sorted(gaps):
            if a > lo:
                spans.append((lo, min(a, t)))
            lo = b
        if t > lo:
            spans.append((lo, t))
        for a, b in spans:
            if b - a < 0.05:
                continue
            q = []
            for x, z, y in ((xs[i], 1, a), (xs[i + 1], 1, a), (xs[i + 1], 1, b), (xs[i], 1, b), (xs[i], -1, a), (xs[i + 1], -1, a), (xs[i + 1], -1, b), (xs[i], -1, b)):
                q.append(g.vert((x, y + (0.05 * math.sin(x * 9 + seed) if y == t and not caps else 0), z * (T / 2 - 0.055)), mul(dark, 0.9 + 0.25 * fbm((x, y, z), 3, seed))))
            X, N = np.array([1.0, 0, 0]), np.array([0, 0, 1.0])
            for f, d in (((0, 1, 2, 3), N), ((5, 4, 7, 6), -N), ((3, 2, 6, 7), np.array([0, 1.0, 0])), ((4, 5, 1, 0), np.array([0, -1.0, 0])), ((4, 0, 3, 7), -X), ((1, 5, 6, 2), X)):
                s0 = len(g.f)
                g.face([q[j] for j in f], [(g.v[q[j]][0] + g.v[q[j]][2], g.v[q[j]][1]) for j in f])
                g.turn(s0, d)
    # what one sees between the two rows at its ends
    if T - 2 * leaf > 0.05:
        own = np.random.default_rng(seed + 500)
        for s in (-1, 1):
            y, end = y0, ht(s * (L / 2 - 0.1)) - (0.14 if caps else 0.10)
            while y < end - 0.06:
                h = min(own.uniform(*row), end - y)
                tone = mul(LIMESTONE, own.uniform(0.78, 1.10))
                box(g.mat("ko"), (s * (L / 2 - 0.10 + own.uniform(-0.01, 0.012)), y + h / 2, 0), (0.20, h - 0.014, T - 2 * leaf + 0.02), 0.022, rot((0, 1, 0), own.normal(0, 0.02)),
                    lambda l, p, tone=tone: mix(mul(tone, 0.88 + 0.2 * fbm(p, 4, 9)), LICHEN, 0.6 * smooth(-0.02, 0.46, fbm(p, 1.1, 4.0) + 0.4 * smooth(0.7, 0.0, p[1]))))
                y += h
    # rubble lying on its broken top, or good flat stones
    x = -L / 2 + 0.05
    while x < L / 2 - 0.1:
        w = rnd.uniform(0.42, 0.75) if caps else rnd.uniform(0.18, 0.40)
        w = min(w, L / 2 - x)
        h = ht(x + w / 2)
        tone = mul(LIMESTONE, rnd.uniform(0.85, 1.10))
        solid_ = not any((fn(h - 0.1) or 0) > abs(x + w / 2 - c) for c, fn in holes)
        if caps and w > 0.15:
            box(g.mat("ko"), (x + w / 2, h - 0.066, 0), (w - 0.012, 0.132, T + 0.09), 0.020, rot((0, 1, 0), rnd.normal(0, 0.008)), lambda l, p, tone=tone: mix(mul(tone, 0.9 + 0.2 * fbm(p, 4, 3)), mul(LICHEN, 0.9), 0.55 * smooth(-0.1, 0.45, fbm(p, 1.7, 6.0) + 0.2 * (l[1] > 0))))
        elif not caps and solid_ and h > 0.3:
            for _ in range(2):
                s = rnd.uniform(0.14, 0.26)
                box(g.mat("ko"), (*(lambda z, q: (x + w / 2 + q, h - 0.10 + s * 0.2, z))(rnd.uniform(-T * 0.28, T * 0.28), rnd.uniform(-0.1, 0.1)),), (s * 1.5, s, s * 1.2), s * 0.18, rot((0, 1, 0), rnd.uniform(0, 3)) @ rot((1, 0, 0), rnd.normal(0, 0.25)),
                    lambda l, p, tone=tone: mix(mul(tone, 0.88 + 0.2 * fbm(p, 6)), MOSS, 0.8 * smooth(-0.05, 0.4, fbm(p, 2.0, 6.0) + 0.3 * (l[1] > 0))))
        x += w


def square(cx, half, foot, top):
    """An opening with a beam over it."""
    return cx, lambda y: half if foot <= y <= top else None


# ------------------------------------------------------------------ the stockade

def pale(g, x, r, y1, seed, end="point", y0=-0.55, lean=0.0, z=0.0):
    """One log set upright in the ground: hewn to a point, broken off (`stump`) or sawn (`flat`)."""
    rnd = np.random.default_rng(int(seed * 17) + 3)
    n = 9
    a0 = rnd.uniform(0, TAU)
    own = [r * rnd.uniform(0.94, 1.05) for _ in range(n)]
    k = rnd.uniform(0.84, 1.14)
    tip = rnd.uniform(0.24, 0.34)
    ys = [y0] + ([0.0] if y0 < 0 else []) + [y for y in np.arange(max(y0, 0) + 0.5, y1 - tip - 0.15, 0.55)] + [y1 - tip]
    at = lambda i, y, f=1.0: (x + math.cos(a0 + TAU * i / n) * own[i] * f + lean * max(y, 0) + 0.010 * math.sin(y * 1.7 + seed), y, z + math.sin(a0 + TAU * i / n) * own[i] * f)
    u0, v0, per = rnd.random(), rnd.random(), TAU * r / n
    rows = []
    for y in ys:
        w = 1.0 - 0.018 * max(y, 0)                 # (the thinner end is up)
        rows.append([g.vert(at(i, y, w), aged(at(i, y, w), k, seed)) for i in range(n)])
    hs = list(ys)
    if end == "point":
        rows.append([g.vert(at(i, y1, 0.13), mul(aged(at(i, y1, 0.13), k, seed), 1.12)) for i in range(n)])
        hs.append(y1)
    elif end == "stump":
        top = [y1 + rnd.uniform(-0.20, 0.10) for _ in range(n)]
        rows.append([g.vert(at(i, top[i], 0.97), mul(aged(at(i, top[i]), k, seed), 0.95)) for i in range(n)])
        hs.append(y1)
    g.mat("beam")
    for j in range(len(rows) - 1):
        for i in range(n):
            q = (i + 1) % n
            s0 = len(g.f)
            ids = (rows[j][i], rows[j][q], rows[j + 1][q], rows[j + 1][i])
            g.face(ids, [(u0 + g.v[a][1], v0 + per * b) for a, b in zip(ids, (i, i + 1, i + 1, i))])
            m = np.mean([g.v[a] for a in ids], axis=0)
            g.turn(s0, (m[0] - x - lean * max(m[1], 0), 0.05, m[2] - z))
    heart = lambda f, i: mix(aged(at(i, y1), k, seed), S(0.17, 0.135, 0.095), f)
    if end == "stump":                              # the splintered bowl it broke with
        c = g.vert((x + lean * y1, y1 - 0.20, z), S(0.15, 0.12, 0.085))
        rim = [g.vert(g.v[a], heart(0.35, i)) for i, a in enumerate(rows[-1])]
        for i in range(n):
            s0 = len(g.f)
            g.face((rim[i], rim[(i + 1) % n], c), [(u0, i * 0.03), (u0, i * 0.03 + 0.03), (u0 + 0.12, i * 0.03)])
            g.turn(s0, (0, 1, 0))
    else:
        rim = [g.vert(g.v[a], heart(0.0 if end == "point" else 0.25, i)) for i, a in enumerate(rows[-1])]
        s0 = len(g.f)
        g.face(rim, [(g.v[a][0], g.v[a][2]) for a in rim])
        g.turn(s0, (0, 1, 0))


def rail(g, x0, x1, y, seed, z=0.158, side=1):
    """What the logs are pegged to: a hewn beam along their inner side."""
    stick(g.mat("beam"), (x0, y, side * z), (x1, y + 0.012 * math.sin(seed), side * z), 0.150, 0.082, (0, 1, 0), lambda p: aged(p, 0.92, seed), 0.012, 0.45)


def stockade(g, x0, x1, seed, low=(), lost=(), loops=(), H=2.72, rails=((0.78, None), (1.98, None))):
    """Logs side by side. low [(from, to, how high they still are)], lost [(from, to)], loops [x of the gun slits],
    rails [(height, None or (from, to))]."""
    rnd = np.random.default_rng(int(seed * 7) + 1)
    x, i = x0, 0
    while x < x1 - 0.02:
        d = rnd.uniform(0.205, 0.262)
        if x1 - x - d < 0.17:
            d = x1 - x
        c = x + d / 2
        r = min(d, 0.27) * 0.515
        h, end = H + rnd.normal(0, 0.045), "point"
        for a, b, hh in low:
            if a < c < b:
                h, end = hh + rnd.uniform(-0.22, 0.22), "stump"
        gone = any(a < c < b for a, b in lost)
        slit = any(abs(c - q) < d / 2 for q in loops)
        if slit:
            pale(g, c, r, 1.22, seed * 50 + i, "flat")
            pale(g, c, r, h, seed * 50 + i, end, 1.56)
        elif not gone:
            pale(g, c, r, h, seed * 50 + i, end, -0.55, rnd.normal(0, 0.006))
        if not gone and end == "point":
            for y, _ in rails:                      # the pegs
                if y < h - 0.35:
                    lathe(g.mat("beam"), [(0.0, 0.030), (0.017, 0.026), (0.021, 0.0)], 6, mul(WOOD, 0.62), (c + 0.02 * math.sin(i * 3.1), y + 0.03 * math.sin(i * 1.7), 0.196), np.array([[1, 0, 0], [0, 0, 1], [0, -1, 0]], float).T, close=False)
        x += d * 0.99
        i += 1
    for k, (y, part) in enumerate(rails):
        a, b = part or (x0 + 0.03, x1 - 0.03)
        rail(g, a, b, y, seed + k)


# ------------------------------------------------------------------ the blockhouse

def hewn(g, P, a0, a1, b, seed, n0=True, n1=True, h=COURSE, t=LOG, half=None):
    """A squared log on the wall P from a0 to a1, its foot at b, its outer side at d = 0. n0, n1: that end goes
    through the corner, half as high as the rest. half: only its lower part (the first log on a side)."""
    rnd = np.random.default_rng(int(seed * 23) + 9)
    g_, bev = 0.011, 0.016
    h = half or h
    k = rnd.uniform(0.82, 1.14)
    cuts = [(a0, n0)]
    if n0:
        cuts += [(a0 + t + 0.004, True), (a0 + t + 0.004, False)]
    c0, c1 = a0 + (t if n0 else 0), a1 - (t if n1 else 0)
    n = max(1, int(round((c1 - c0) / 0.5)))
    cuts += [(c0 + (c1 - c0) * i / n, False) for i in range(1, n)]
    if n1:
        cuts += [(a1 - t - 0.004, False), (a1 - t - 0.004, True)]
    cuts += [(a1, n1)]
    if not n0:
        cuts[0] = (a0, False)
    u0, v0 = rnd.random() * 3, rnd.random() * 3
    rows, us = [], []
    for a, small in cuts:
        lo, hi = b + g_, b + (h / 2 if small and not half else h) - g_
        w = 0.007 * fbm((a * 1.3, seed, 0.0), 1.5, seed)
        o = 0.012 * fbm((a * 0.9, seed, 5.0), 1.3, seed + 4)
        ring = [(lo + bev, o), (hi - bev + w, o), (hi + w, o - bev), (hi + w, -t + bev), (hi - bev + w, -t), (lo + bev, -t), (lo, -t + bev), (lo, o - bev)]
        rows.append([g.vert(P(a, y, d), aged(P(a, y, d), k * (0.70 if j in (2, 3, 6, 7) else 1.0), seed, FOOT)) for j, (y, d) in enumerate(ring)])
        us.append(u0 + a)
    v = [0.0, h - 0.05, h - 0.03, h + 0.13, h + 0.15, 2 * h + 0.1, 2 * h + 0.12, 2 * h + 0.28, 2 * h + 0.3]
    g.mat("beam")
    for j in range(len(rows) - 1):
        for i in range(8):
            q = (i + 1) % 8
            s0 = len(g.f)
            ids = (rows[j][i], rows[j][q], rows[j + 1][q], rows[j + 1][i])
            p = [np.asarray(g.v[e]) for e in ids]
            if np.linalg.norm(np.cross(p[2] - p[0], p[3] - p[1])) < 1e-9:
                continue
            g.face(ids, [(us[j], v0 + v[i]), (us[j], v0 + v[i + 1]), (us[j + 1], v0 + v[i + 1]), (us[j + 1], v0 + v[i])])
            mid = P((cuts[j][0] + cuts[j + 1][0]) / 2, b + h / 2, -t / 2)
            step = cuts[j][0] == cuts[j + 1][0]
            g.turn(s0, (P.x * (1 if cuts[j + 1][1] else -1)) if step else np.mean(p, axis=0) - mid - P.x * float((np.mean(p, axis=0) - mid) @ P.x))
    for row, s, small in ((rows[0], -1, n0), (rows[-1], 1, n1)):
        q = [g.vert(g.v[i], mix(mul(g.c[i], 0.78), S(0.20, 0.155, 0.105), 0.35)) for i in row]
        s0 = len(g.f)
        g.face(q, [(float(np.asarray(g.v[i]) @ (0.3, 1.0, 0.2)), float(np.asarray(g.v[i]) @ (1.0, 0.1, 1.0))) for i in q])
        g.turn(s0, P.x * s)


def chink(g, P, a0, a1, b, seed):
    """Clay between two logs, fallen out here and there."""
    n = max(1, int((a1 - a0) / 0.30))
    for i in range(n):
        x0, x1 = a0 + (a1 - a0) * i / n, a0 + (a1 - a0) * (i + 1) / n
        gone = fbm((x0 * 1.9, b * 2.3, seed), 1.0, 5.0) > 0.16
        for d, out in ((-0.028, 1), (-LOG + 0.028, -1)):
            c = S(0.075, 0.062, 0.05) if gone else mul(CLAY, 0.82 + 0.3 * fbm((x0, b, seed), 3.0, 2.0))
            face(g.mat("ko"), P, [(x0, b - 0.026, d - out * 0.03 * gone), (x1, b - 0.026, d - out * 0.03 * gone), (x1, b + 0.026, d - out * 0.03 * gone), (x0, b + 0.026, d - out * 0.03 * gone)], (0, 0, out), c)


def log_wall(g, k, half, y0, n, seed, doors=(), slits=(), short={}, long=0.0):
    """One of four walls, k quarter turns from the front: the logs of the sides lie half a log higher, and at the
    corners they go through each other. doors [(from, to, to which log)], slits [(which log, x)], short {log: end}."""
    M = rot((0, 1, 0), k * math.pi / 2)
    P = Plane(M @ np.array([0.0, 0, half]), M[:, 0])
    side = k % 2 == 1
    e = 0.014                                       # (their ends stand out a finger's breadth)
    A = half + e
    rows = [(y0 + (i + 0.5 * side) * COURSE, None) for i in range(n - side)]
    if side:
        rows = [(y0, COURSE / 2)] + rows + [(y0 + (n - 0.5) * COURSE, COURSE / 2)]
    under = []
    for i, (b, part) in enumerate(rows):
        inner = part is not None                    # (half a log at the foot and at the top of a side wall: between the corners)
        a0, a1 = -A, A
        if inner and i == 0:
            a0, a1 = -half + LOG, half - LOG
        last = i == len(rows) - 1
        if long and last and not side:
            a0, a1 = a0 - long, a1 + long
        cut = short.get(i)
        spans = [(a0, a1, not (inner and i == 0), not (inner and i == 0))]
        if long and last and not side:
            spans = [(a0, a1, False, False)]
        if cut is not None:
            a, s = cut
            spans = [(a0, a, True, False)] if s > 0 else [(a, a1, False, True)]
        for d0, d1, upto in doors:
            if i < upto:
                spans = [q for x0, x1, f0, f1 in spans for q in ((x0, d0, f0, False), (d1, x1, False, f1))]
        for j, x in slits:
            if i == j:
                spans = [q for x0, x1, f0, f1 in spans for q in (((x0, x - 0.075, f0, False), (x + 0.075, x1, False, f1)) if x0 < x - 0.3 and x1 > x + 0.3 else ((x0, x1, f0, f1),))]
        for q, (x0, x1, f0, f1) in enumerate(spans):
            if x1 - x0 > 0.12:
                hewn(g, P, x0, x1, b, seed * 40 + k * 100 + i * 5 + q, f0, f1, half=part)
        for x0, x1, _, _ in spans:
            for w0, w1, _, _ in under:              # (there is only clay where a log lies on a log)
                if min(x1, w1) - max(x0, w0) > 0.1:
                    chink(g, P, max(x0, w0, -half + LOG), min(x1, w1, half - LOG), b, seed + k)
        under = spans


def blockhouse():
    g = Geo()
    # its foot of stones
    W = 2 * LOW + 0.14
    for k in range(4):
        M = rot((0, 1, 0), k * math.pi / 2)
        L = W if k % 2 == 0 else W - 0.86
        for x, l in ((-(W / 2 + 0.48) / 2, W / 2 - 0.48), ((W / 2 + 0.48) / 2, W / 2 - 0.48)) if k == 0 else ((0.0, L),):
            s0 = len(g.v)
            mauer(g, l, [FOOT, FOOT], 0.42, 31 + k + (x > 0) * 7, row=(0.18, 0.28), length=(0.30, 0.66), caps=True)
            g.move(M, M @ np.array([x, 0, LOW - 0.15]), s0)
    # the lower storey, its door at the front
    for k in range(4):
        log_wall(g, k, LOW, FOOT, 8, 1.0, [(-0.46, 0.46, 6)] if k == 0 else (), {0: [(4, -1.30), (4, 1.30)], 1: [(5, 0.6)], 2: [(4, -0.7), (4, 0.7)], 3: [(5, -0.5)]}[k], long=UP - LOW)
    d = FOOT + 6 * COURSE
    for s in (-1, 1):
        stick(g.mat("beam"), (s * 0.43, -0.10, LOW - 0.10), (s * 0.43, d, LOW - 0.10), 0.085, 0.27, (1, 0, 0), lambda p, s=s: aged(p, 0.95, s), 0.010, 0.4)
    # its door, thrown open against the wall for good
    P = Plane((-1.52, 0.06, LOW + 0.045), (1, 0, 0))
    for i in range(5):
        x0, x1 = i * 0.186, (i + 1) * 0.186 - 0.006
        y0, y1 = [0.10, 0.02, 0.0, 0.05, 0.22][i], 1.78
        stick(g.mat("beam"), P((x0 + x1) / 2, y0, 0), P((x0 + x1) / 2, y1, 0), x1 - x0, 0.036, P.x, lambda p, i=i: aged(p, 0.88 + 0.07 * (i * 3 % 4), i + 30.0), 0.005, 0.4)
    for y in (0.34, 1.42):
        stick(g, P(0.0, y, 0.034), P(0.93, y, 0.034), 0.13, 0.030, (0, 1, 0), lambda p: aged(p, 0.80, 3.0), 0.005, 0.4)
        fret(g, P, [(0.10, y - 0.026), (0.80, y - 0.014), (0.86, y), (0.80, y + 0.014), (0.10, y + 0.026)], 0.049, 0.056, lambda p: worn(mul(IRON, 1.1), 0.08), mat="iron")
    # joists through both walls, the boards on them
    J = FLOOR - 0.08
    for i, x in enumerate((-2.17, -1.62, -1.08, -0.54, 0.0, 0.54, 1.08, 1.62, 2.17)):
        stick(g.mat("beam"), (x, J, -UP - 0.02), (x, J, UP + 0.02), 0.15, 0.158, (1, 0, 0), lambda p, i=i: aged(p, 0.86 + 0.05 * (i % 4), i + 60.0, 1.0), 0.010, 0.5)
    n = 21
    for i in range(n):
        z = -UP + LOG + 0.02 + (2 * (UP - LOG) - 0.04) * (i + 0.5) / n
        w = (2 * (UP - LOG) - 0.04) / n - 0.006
        spans = [(-UP + 0.03, UP - 0.03)]
        if 6 <= i <= 9:
            spans = [(-UP + 0.03, -0.30), (0.42, UP - 0.03)]                  # the way up
        if i in (1, 4):
            spans = [(-UP + 0.03, 0.5 + 0.2 * i)]
        if i in (0, 3, 14):
            continue
        for a, b in spans:
            stick(g.mat("beam"), (a, FLOOR + 0.004, z), (b, FLOOR + 0.004 + 0.008 * math.sin(i * 2.3), z), w, 0.034, (0, 0, 1), lambda p, i=i: aged(p, 0.84 + 0.08 * (i * 5 % 4), i + 80.0, 1.0), 0.003, 0.5)
    # the upper storey; at the back right corner snow has pressed it in
    y = FLOOR + 0.02
    log_wall(g, 0, UP, y, 6, 2.0, (), [(3, -1.25), (3, 0.0), (3, 1.25)])
    log_wall(g, 1, UP, y, 6, 3.0, (), [(3, -1.0), (3, 0.5)], {4: (1.55, 1), 5: (1.02, 1), 6: (0.55, 1)})
    log_wall(g, 2, UP, y, 6, 4.0, (), [(3, 0.0), (3, 1.2)], {3: (-1.72, -1), 4: (-1.10, -1), 5: (-0.45, -1)})
    log_wall(g, 3, UP, y, 6, 5.0, (), [(3, -1.0), (3, 1.0)])
    roof(g)
    return build("var_torony", g, 40.0)


def roof(g):
    """Four slopes of split shakes that meet in a point; over the broken corner the rafters are bare."""
    grey = lambda p: mix(mul(S(0.330, 0.320, 0.300), 0.80 + 0.45 * fbm((p[0] * 3, p[1] * 2, p[2] * 3), 1.2, 3)), mul(MOSS, 1.15), 0.55 * smooth(0.05, 0.5, fbm(p, 1.1, 8.0) + 0.2 * smooth(TIP, EAVE_Y, p[1])))
    L = math.hypot(EAVE, TIP - EAVE_Y)
    hip = lambda y: EAVE * (1 - y / L)
    ragged = [(0.62, 0.0), (0.98, 0.10), (0.70, 0.24), (0.86, 0.38), (0.46, 0.52), (0.52, 0.66), (0.20, 0.78)]
    whole = [(-EAVE, 0.0), (EAVE, 0.0), (0.0, L)]
    right = [(-EAVE, 0.0)] + [(x, y * L) for x, y in ragged] + [(0.0, L)]
    back = [(-x, y * L) for x, y in [(0.95, 0.0), (1.25, 0.09), (0.85, 0.20), (1.02, 0.33), (0.62, 0.47), (0.70, 0.60), (0.30, 0.74)]] 
    back = back[:1] + [(EAVE, 0.0), (0.0, L)] + back[:0:-1]
    for k, outline in enumerate((whole, right, back, whole)):
        M = rot((0, 1, 0), k * math.pi / 2)
        n, x = M[:, 2], M[:, 0]
        o = n * EAVE + (0, EAVE_Y, 0)
        P = Plane(o, x, unit(np.array([0, TIP, 0]) - o))
        shakes(g, P, outline, (), grey, 0.215, (0.09, 0.20), 11 + k, "beam", 0.022, 0.30, edge=False)
        s0 = len(g.f)                             # their undersides
        g.mat("beam").face([g.vert(P(a, b, -0.016), S(0.17, 0.14, 0.105)) for a, b in outline], outline)
        g.turn(s0, -P.n)
        for i, a in enumerate((-1.95, -1.17, -0.39, 0.39, 1.17, 1.95)):
            b = L * (1 - abs(a) / EAVE)
            if k == 1 and i == 4:
                b *= 0.55                           # (broken off)
            stick(g.mat("beam"), P(a, 0.03, -0.066), P(a, b, -0.066), 0.075, 0.095, P.x, lambda p, i=i: aged(p, 0.85 + 0.05 * (i % 3), i + k * 9.0, 1.0), 0.006, 0.5)
        if k in (1, 2):                             # the laths
            s = 1 if k == 1 else -1
            for j in range(1, 9):
                y = j * L / 9.6
                a = s * (hip(y) - 0.05 - (0.35 if j in (3, 6) else 0.0))
                if abs(a) > 0.45:
                    stick(g.mat("beam"), P(0.0, y, -0.020), P(a, y, -0.020), 0.062, 0.020, P.y, lambda p, j=j: aged(p, 0.95 + 0.06 * (j % 3), j + 20.0, 1.0), 0.0, 0.6)
        c = M @ np.array([1.0, 0, 1.0])
        stick(g.mat("beam"), c * (EAVE - 0.02) + (0, EAVE_Y - 0.055, 0), (0, TIP - 0.055, 0), 0.10, 0.115, np.cross(c, (0, 1, 0)), lambda p: aged(p, 0.9, k + 50.0, 1.0), 0.008, 0.5)
        # split shakes laid over the edge where two slopes meet
        if k != 1:
            e = unit(np.array([0, TIP, 0]) - (c * EAVE + (0, EAVE_Y, 0)))
            up = unit(np.cross(np.cross(c, (0, 1, 0)), e))
            up = up if up[1] > 0 else -up
            q0, D = c * EAVE + (0, EAVE_Y, 0), float(np.linalg.norm(np.array([0, TIP, 0]) - (c * EAVE + (0, EAVE_Y, 0))))
            for j in range(int(D / 0.24)):
                for s in (-1, 1):
                    w = unit(np.cross(e, up) * s - up * 0.42)
                    m = q0 + e * (j * 0.24 - 0.02) + up * (0.030 + 0.004 * (j % 2)) + w * 0.075
                    stick(g, m, m + e * 0.29 - up * 0.016, 0.155, 0.014, w, lambda p, j=j: mul(grey(p), 0.85 + 0.09 * (j * 7 % 4)), 0.0, 0.5, (True, False))
    lathe(g.mat("beam"), [(0.10, TIP - 0.06), (0.09, TIP + 0.05), (0.045, TIP + 0.10), (0.05, TIP + 0.16), (0.0, TIP + 0.20)], 10, lambda t, k, p: aged(p, 0.9, 2.0, 1.0), close=False)


# ------------------------------------------------------------------ the gate, the cannon, the flag pole

def gate():
    g = Geo()
    stockade(g, -2.70, -1.42, 21, low=[(-2.75, -2.20, 2.25)], rails=((0.78, (-2.68, -1.36)), (1.98, (-2.35, -1.36))))
    stockade(g, 1.42, 2.70, 23, low=[(1.9, 2.2, 1.5)], rails=((0.78, (1.36, 2.68)), (1.98, (1.36, 2.68))))
    for s in (-1, 1):
        a = lambda p, s=s: aged(p, 0.96, s + 5.0)
        stick(g.mat("beam"), (s * 1.27, -0.6, 0), (s * 1.27, 3.62, 0), 0.31, 0.31, (1, 0, 0), a, 0.022, 0.42, (False, False))
        P = lambda q, y: (s * 1.27 + q[0], y, q[1])
        for k in range(4):                          # a point on top, so that no rain stays on it
            q0, q1 = [(0.155, 0.155), (0.155, -0.155), (-0.155, -0.155), (-0.155, 0.155)][k], [(0.155, -0.155), (-0.155, -0.155), (-0.155, 0.155), (0.155, 0.155)][k]
            s0 = len(g.f)
            v = [g.vert(P(q0, 3.62), a(P(q0, 3.62))), g.vert(P(q1, 3.62), a(P(q1, 3.62))), g.vert(P((0, 0), 3.80), mul(a(P((0, 0), 3.8)), 1.1))]
            g.face(v, [(0, 0), (0.3, 0), (0.15, 0.2)])
            g.turn(s0, ((q0[0] + q1[0]), 0.4, (q0[1] + q1[1])))
        # a brace from the post to the beam
        stick(g, (s * 1.13, GATE_H - 0.52, 0), (s * 0.62, GATE_H + 0.02, 0), 0.12, 0.11, (0, 0, 1), lambda p: aged(p, 0.88, 9.0, 1.0), 0.010, 0.4)
    # the beam, let into the posts, and over it the plank with its carving
    stick(g, (-1.86, GATE_H + 0.13, 0.0), (1.86, GATE_H + 0.13, 0.0), 0.26, 0.225, (0, 1, 0), lambda p: aged(p, 1.0, 12.0, 1.0), 0.018, 0.42)
    for s in (-1, 1):
        for y in (0.07, 0.19):
            lathe(g.mat("iron"), [(0.0, 0.020), (0.020, 0.016), (0.026, 0.0)], 8, worn(IRON, 0.2), (s * 1.27 + 0.05 * (1 if y > 0.1 else -1), GATE_H + y, 0.156), np.array([[1, 0, 0], [0, 0, 1], [0, -1, 0]], float).T, close=False)
    for side in (1, -1):                            # a snail cut into it, some say; so worn that nobody can tell
        P = Plane((0, GATE_H + 0.52, side * 0.055), (side, 0, 0))
        sh = [(-0.62, -0.235), (0.60, -0.245), (0.64, 0.02), (0.56, 0.23), (0.0, 0.29), (-0.55, 0.235), (-0.65, 0.0)]
        fret(g, P, sh, 0.0, 0.040, lambda p: aged(p, 1.10, 14.0, 1.0), mat="beam")
        cut = S(0.115, 0.095, 0.07)
        sp = [(0.030 * math.exp(0.150 * t) * math.cos(t) * 0.92 + 0.02, 0.035 + 0.030 * math.exp(0.150 * t) * math.sin(t) * 0.86) for t in np.linspace(0.5, 11.4, 50)]
        for line, r in ((sp, 0.013), ([(-0.36, -0.145), (-0.10, -0.160), (0.20, -0.155), (0.33, -0.10), (0.40, 0.02), (0.43, 0.10)], 0.016), ([(0.42, 0.08), (0.49, 0.16)], 0.009), ([(0.39, 0.07), (0.41, 0.17)], 0.009)):
            tube(g, [P(x, y, 0.0385) for x, y in line], r, 5, cut, ry=0.004, up=P.n, caps="flat")
        for x in (-0.50, 0.50):
            stick(g, P(x, -0.27, 0.052), P(x, 0.10, 0.052), 0.07, 0.024, P.x, lambda p: aged(p, 0.8, 4.0, 1.0), 0.004, 0.4)
    # one leaf still hangs, swung into the yard; the other leans on the stockade
    leaf(g, Plane((1.10, 0.10, 0.17), (0, 0, 1)), 1.06, 2.42, 3)
    M = rot((1, 0, 0), -0.13)
    leaf(g, Plane((-2.62, 0.02, 0.62), (1, 0, 0), M @ np.array([0, 1.0, 0])), 1.06, 2.30, 5)
    return build("var_kapu", g, 40.0)


def leaf(g, P, w, h, seed):
    """Upright boards on a frame with a brace from corner to corner."""
    n = 6
    for i in range(n):
        x = (i + 0.5) * w / n
        top = h - 0.03 * (i % 2) - (0.30 if i == (seed * 2) % n else 0.0)
        stick(g.mat("beam"), P(x, 0.05 * (i % 3), 0.0), P(x, top, 0.0), w / n - 0.007, 0.040, P.x, lambda p, i=i: aged(p, 0.84 + 0.08 * (i * 5 % 4), i + seed * 10.0), 0.005, 0.42)
    c = lambda p: aged(p, 0.80, seed + 0.5)
    for y in (0.30, h - 0.38):
        stick(g, P(0.0, y, 0.043), P(w, y, 0.043), 0.155, 0.045, P.y, c, 0.006, 0.42)
        stick(g.mat("iron"), P(-0.09, y, 0.070), P(0.66, y, 0.070), 0.048, 0.008, P.y, worn(IRON, 0.25), 0.0, 0.3, taper=0.5)
        g.mat("beam")
    stick(g, P(0.05, 0.40, 0.043), P(w - 0.05, h - 0.48, 0.043), 0.135, 0.040, P.x, c, 0.005, 0.42)


def cannon():
    g = Geo()
    Y, R = 0.70, 0.47
    black = lambda t, k, p: worn(mix(mul(S(0.105, 0.110, 0.105), 0.9 + 0.35 * fbm(p, 6)), S(0.30, 0.165, 0.095), 0.55 * smooth(0.0, 0.5, fbm(p, 2.6, 4))), 0.10)
    Z = np.array([[1, 0, 0], [0, 0, 1], [0, -1, 0]], float).T          # lathe's y -> +z
    prof = [(0.0, -0.555), (0.030, -0.550), (0.044, -0.525), (0.040, -0.495), (0.026, -0.478), (0.034, -0.462), (0.095, -0.450), (0.122, -0.432), (0.126, -0.415), (0.126, -0.385), (0.117, -0.378), (0.115, -0.13),
            (0.120, -0.122), (0.120, -0.095), (0.106, -0.088), (0.102, 0.12), (0.107, 0.127), (0.107, 0.150), (0.095, 0.158), (0.078, 0.500), (0.086, 0.508), (0.086, 0.524), (0.080, 0.532), (0.088, 0.575), (0.094, 0.605), (0.088, 0.622), (0.047, 0.624), (0.045, 0.60), (0.043, 0.30), (0.0, 0.29)]
    up = rot((1, 0, 0), -0.07)                      # (looking a little over the hills)
    lathe(g.mat("iron"), prof, 26, lambda t, k, p: black(t, k, p) if k < len(prof) - 3 else S(0.02, 0.02, 0.02), (0, Y, 0.05), up @ Z, close=False)
    rod(g, (-0.20, Y - 0.012, 0.03), (0.20, Y - 0.012, 0.03), 0.040, None, 12, S(0.12, 0.115, 0.11))
    # the carriage: two cheeks on the trail, the axle, the iron over the trunnions
    old = lambda s: (lambda p: aged(p, 0.98, s))
    for s in (-1, 1):
        P = Plane((s * 0.150, 0, 0), (0, 0, 1))
        cheek = [(-0.62, 0.40), (0.26, 0.42), (0.30, 0.56), (0.16, 0.685), (-0.04, 0.690), (-0.12, 0.60), (-0.40, 0.555)]
        fret(g, P, cheek, -0.034, 0.034, old(s), mat="beam")
        tube(g.mat("iron"), [(s * 0.150, Y - 0.05, -0.055), (s * 0.150, Y + 0.026, -0.030), (s * 0.150, Y + 0.040, 0.03), (s * 0.150, Y + 0.026, 0.09), (s * 0.150, Y - 0.04, 0.13)], 0.009, 6, worn(IRON, 0.25), ry=0.030, up=(1, 0, 0), caps="flat")
        for z, y in ((-0.50, 0.46), (-0.20, 0.52), (0.18, 0.50)):
            lathe(g, [(0.0, 0.012), (0.018, 0.009), (0.024, 0.0)], 8, worn(IRON, 0.25), (s * 0.184, y, z), np.array([[0, -s, 0], [s, 0, 0], [0, 0, 1]], float).T, close=False)
    stick(g.mat("beam"), (0, 0.47, 0.20), (0, 0.075, -1.46), 0.215, 0.200, (1, 0, 0), old(3.0), 0.016, 0.4, (True, True), 0.72)
    for z0 in (-1.36, -0.98):
        t = (0.20 - z0) / 1.66
        y, w = 0.47 - 0.395 * t, 0.110 * (1 - 0.28 * t)
        tube(g.mat("iron"), [(-w, y - w, z0), (w, y - w, z0), (w, y + w * 0.95, z0), (-w, y + w * 0.95, z0)], 0.006, 5, worn(IRON, 0.25), closed=True, ry=0.022, up=(0, 0, 1))
    tube(g, spline([(0.0, 0.17, -1.40), (0.0, 0.27, -1.47), (0.0, 0.29, -1.55), (0.0, 0.20, -1.60), (0.0, 0.11, -1.52)], 14), 0.013, 7, worn(IRON, 0.25))
    stick(g.mat("beam"), (-0.46, R - 0.005, 0.03), (0.46, R - 0.005, 0.03), 0.115, 0.115, (0, 1, 0), old(4.0), 0.010, 0.4)
    for s in (-1, 1):
        spoked(g, s * 0.56, R, 0.03, s)
    # a heap of balls beside it
    rust = lambda p, d: mix(mul(S(0.13, 0.12, 0.115), 0.9 + 0.4 * fbm(p, 9)), S(0.30, 0.175, 0.105), 0.45 * smooth(0.0, 0.45, fbm(p, 4.0, 4)))
    q = 0.054
    for j, row in enumerate(([(x, z) for x in (-1, 0, 1) for z in (-1, 0, 1)], [(-0.5, -0.5), (0.5, -0.5), (-0.5, 0.5), (0.5, 0.5)], [(0.0, 0.0)])):
        for x, z in row:
            blob(g.mat("iron"), (0.98 + x * q * 2, q * 0.85 + j * q * 1.42, -0.42 + z * q * 2), (q, q, q), rust, None, 10, 7, 0.0)
    return build("agyu", g, 42.0)


def spoked(g, x, R, z, s):
    """A cannon's wheel: twelve spokes, a stout hub, an iron tyre."""
    X = np.array([[0, 1, 0], [1, 0, 0], [0, 0, -1]], float)            # lathe's y -> x
    c = np.array([x, R - 0.01, z])
    wood = lambda t, k, p: aged(p, 0.98, s * 3.0)
    lathe(g.mat("beam"), [(R - 0.012, -0.034), (R - 0.066, -0.034), (R - 0.070, -0.028), (R - 0.070, 0.028), (R - 0.066, 0.034), (R - 0.012, 0.034)], 36, wood, c, X, close=True)
    for i in range(12):
        a = TAU * (i + 0.5) / 12 + s * 0.2
        d = np.array([0, math.cos(a), math.sin(a)])
        turned(g, c + d * 0.06, c + d * (R - 0.066), [(0, 0.024), (0.3, 0.021), (0.7, 0.016), (1, 0.019)], 7, lambda t, k, p, i=i: aged(p, 0.92 + 0.05 * (i % 4), i))
    turned(g, c - (0.125, 0, 0), c + (0.125, 0, 0), [(0, 0.045), (0.08, 0.052), (0.30, 0.060), (0.38, 0.080), (0.62, 0.080), (0.70, 0.060), (0.92, 0.052), (1, 0.045)], 14, lambda t, k, p: aged(p, 0.9, 7.0))
    g.mat("iron")
    lathe(g, [(R - 0.013, -0.036), (R, -0.035), (R, 0.035), (R - 0.013, 0.036)], 36, lambda t, k, p: worn(mix(IRON, S(0.33, 0.18, 0.10), 0.6 * smooth(0.0, 0.4, fbm(p, 6, 2))), 0.25), c, X, close=True)
    for e in (-0.095, 0.095):
        tube(g, [(c[0] + e, c[1] + math.cos(a) * 0.056, c[2] + math.sin(a) * 0.056) for a in np.linspace(0, TAU, 14, endpoint=False)], 0.006, 5, worn(IRON, 0.25), closed=True, ry=0.013, up=(1, 0, 0))
    turned(g, c + (s * 0.12, 0, 0), c + (s * 0.165, 0, 0), [(0, 0.030), (0.6, 0.030), (1, 0.018)], 10, worn(IRON, 0.25))


def pole():
    """The pole: white once, a gilded ball on it, the line and its cleat, stones round its foot."""
    g = Geo()
    H = 7.6
    white = lambda t, k, p: worn(mix(S(0.80, 0.79, 0.75), S(0.52, 0.50, 0.44), 0.55 * smooth(-0.1, 0.5, fbm((p[0] * 9, p[1] * 0.8, p[2] * 9), 1.4, 2)) + 0.4 * smooth(0.6, 0.0, p[1])), 0.10 + 0.5 * smooth(0.05, 0.5, fbm((p[0] * 7, p[1] * 1.2, p[2] * 7), 1.6, 6)))
    prof = [(0.058, -0.3), (0.058, 0.0)] + [(0.058 - 0.026 * y / H, y) for y in np.arange(0.5, H, 0.55)] + [(0.032, H)]
    lathe(g.mat("fal"), prof, 12, white, close=False)
    lathe(g.mat("painted_steel"), [(0.0, H - 0.01), (0.052, H), (0.055, H + 0.03), (0.030, H + 0.045), (0.0, H + 0.05)], 14, lambda t, k, p: worn(S(0.55, 0.54, 0.50), 0.3), close=False)
    blob(g.mat("arany"), (0, H + 0.115, 0), (0.078, 0.078, 0.078), S(0.80, 0.56, 0.18), None, 16, 11, 0.0)
    line = lambda y: 0.058 - 0.026 * y / H + 0.022 + 0.012 * math.sin(y * 0.9)
    for s in (-1, 1):
        tube(g.mat("canvas"), [(s * 0.012, y, line(y) + (0.010 if s > 0 else 0.0)) for y in (1.12, 2.4, 3.7, 5.0, 6.3, H - 0.03)], 0.0055, 5, S(0.80, 0.78, 0.72), caps="flat")
    stick(g.mat("iron"), (0, 1.02, 0.078), (0, 1.22, 0.078), 0.018, 0.018, (1, 0, 0), worn(IRON, 0.3), 0.003, 0.3)
    for i in range(4):                              # the rest of the line, wound round the cleat
        tube(g.mat("canvas"), [(math.cos(a) * 0.022, 1.12 + math.sin(a) * (0.085 + 0.008 * i), 0.094 + 0.007 * i) for a in np.linspace(0, TAU, 14, endpoint=False)], 0.0055, 5, S(0.78, 0.76, 0.70), closed=True)
    rnd = np.random.default_rng(12)
    for i in range(9):
        a = TAU * i / 9 + rnd.uniform(-0.12, 0.12)
        r = rnd.uniform(0.29, 0.34)
        blob(g.mat("ko"), (math.cos(a) * r, 0.03, math.sin(a) * r), (rnd.uniform(0.10, 0.14), 0.10, rnd.uniform(0.09, 0.12)), mul(mix(LIMESTONE, FIELD, rnd.random()), rnd.uniform(0.8, 1.1)), rot((0, 1, 0), -a + math.pi / 2), 11, 7, 0.14, seed=i)
    return build("zaszlorud", g, 42.0)


# ------------------------------------------------------------------ all of it

def house():
    """A corner of the officers' house: one wall with two windows, a shorter one, the chimney between them still whole."""
    g = Geo()
    wins = [square(-1.25, 0.42, 1.05, 2.20), square(0.72, 0.42, 1.05, 2.20)]
    mauer(g, 5.2, [1.5, 2.3, 2.7, 2.75, 2.75, 2.9, 2.95, 2.75], 0.75, 17, wins)
    for c in (-1.25, 0.72):
        for z in (-0.25, 0.02, 0.27):
            stick(g.mat("beam"), (c - 0.66, 2.29, z), (c + 0.66, 2.29, z), 0.18, 0.225, (0, 1, 0), lambda p, z=z: aged(p, 0.9, c + z * 9, 1.0), 0.012, 0.3)
        box(g.mat("ko"), (c, 1.00, 0.0), (1.06, 0.12, 0.90), 0.02, None, lambda l, p: mix(mul(LIMESTONE, 1.08), LICHEN, 0.5 * smooth(0, 0.5, fbm(p, 2, 4))))
        for s in (-1, 1):                           # what is left of the frame
            stick(g.mat("beam"), (c + s * 0.39, 1.05, 0.05), (c + s * 0.39, 2.20 if s * c > 0 else 1.72, 0.05), 0.06, 0.13, (1, 0, 0), lambda p: aged(p, 1.0, c, 1.0), 0.005, 0.3)
    s0 = len(g.v)
    mauer(g, 3.4, [2.9, 2.6, 1.9, 1.3, 0.7], 0.75, 19)
    g.move(rot((0, 1, 0), -math.pi / 2), (2.6 - 0.375, 0, 1.70 + 0.1), s0)
    # the chimney stands in the corner, its hearth towards the yard
    s0 = len(g.v)
    mauer(g, 1.36, [2.05, 2.05], 0.86, 23, [square(0.0, 0.40, -0.6, 0.98)], row=(0.20, 0.32), length=(0.30, 0.62))
    g.move(rot((0, 1, 0), -math.pi / 2), (1.62, 0, 1.15), s0)
    stick(g.mat("beam"), (1.62 - 0.455, 1.08, 0.48), (1.62 - 0.455, 1.08, 1.82), 0.20, 0.14, (0, 1, 0), lambda p: aged(p, 0.75, 6.0, 1.0), 0.012, 0.3)
    s0 = len(g.v)
    mauer(g, 0.98, [4.9, 5.05, 5.0], 0.74, 27, y0=1.95, row=(0.18, 0.28), length=(0.26, 0.52), moss=0.5)
    g.move(rot((0, 1, 0), -math.pi / 2), (1.62, 0, 1.15), s0)
    return build("var_palota", g, 42.0)


def var():
    out = []
    g = Geo()
    stockade(g, -2.1, 2.1, 3, low=[(1.25, 2.2, 1.55)], lost=[(0.86, 1.10)], rails=((0.78, None), (1.98, (-2.07, 1.12))))
    out.append(build("var_fal_a", g, 40.0))
    g = Geo()
    stockade(g, -2.1, 2.1, 5, low=[(-2.2, -1.72, 1.9)], loops=(0.30,), rails=((0.78, None), (1.98, None)))
    out.append(build("var_fal_b", g, 40.0))
    g = Geo()
    mauer(g, 3.4, [1.50, 1.50], 0.80, 7, caps=True, row=(0.19, 0.30))
    out.append(build("var_fal_c", g, 42.0))
    out += [blockhouse(), gate(), house(), cannon(), pole()]
    # blocks that have come down
    for name, sd, n, R_ in (("var_ko_a", 3, 11, 1.0), ("var_ko_b", 8, 7, 0.75)):
        g = Geo()
        rnd = np.random.default_rng(sd)
        for i in range(n):
            a, r = i * 2.4, R_ * math.sqrt((i + 0.3) / n)
            s = rnd.uniform(0.20, 0.42) * (1.25 - 0.6 * r / R_)
            up = 0.22 if i < 3 else 0.0
            tone = mul(mix(LIMESTONE, S(0.50, 0.49, 0.46), rnd.random()), rnd.uniform(0.78, 1.05))
            kk = rnd.uniform(-1, 1, 8) * 0.12
            box(g.mat("ko"), (math.cos(a) * r, s * 0.26 + up, math.sin(a) * r), (s * rnd.uniform(1.1, 1.7), s * 0.85, s * 1.05), s * 0.13, rot((0, 1, 0), rnd.uniform(0, 3)) @ rot((1, 0, 0), rnd.normal(0, 0.30)),
                lambda l, p, tone=tone: mix(mul(tone, 0.88 + 0.2 * fbm(p, 6)), MOSS, 0.85 * smooth(-0.05, 0.4, fbm(p, 1.8, 6.0) + 0.3 * (l[1] > 0))),
                lambda l, kk=kk: l * (1 + kk[(l[0] > 0) * 1 + (l[2] > 0) * 2], 1, 1 + kk[4 + (l[0] > 0) * 1 + (l[2] > 0) * 2]))
        out.append(build(name, g, 42.0))
    return out
