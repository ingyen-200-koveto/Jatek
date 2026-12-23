"""The pickers' hair, lock by lock, for tools/blender/characters.py. Material "haj" (shaders/haj.gdshader):
UV.x runs along the strands and UV.y across them, in metres; colours as in worn.py (DYE takes the hair's
colour). What goes into three meshes, because hats have to go over it:

  hair_   the cap of hair, never higher than CAP over the scalp, so that it fits under every hat
  hairm_  what is hidden under the hats that come down over the temples
  hairx_  what only shows on a bare head

  gondor() curls    oldalt() a side parting    copf() a ponytail    konty() a bun    tuske() spikes
"""
import math
import random

import numpy as np

from shapes import TAU, S, fbm, mix, smooth, spline, tube, turned, unit
from worn import DYE, FLAT, Worn, body_r, dim

C = np.array([0.0, 1.13, 0.0])           # what the strands' rows fan out round
CAP = 0.0195


def hairline(a):
    c = math.cos(a)                      # 1 in front, -1 behind
    return 1.17 + 0.035 * c if c > 0 else 1.17 + 0.13 * c


def scalp(d, off=0.0):
    """Where the head's skin is in the direction d from its middle, off over it."""
    lo, hi = 0.0, 0.5
    for _ in range(26):
        m = (lo + hi) / 2
        p = C + d * m
        if math.hypot(p[0], p[2] / FLAT) < body_r(p[1]):
            lo = m
        else:
            hi = m
    return C + d * (lo + off)


def scalp_at(a, y, off=0.0):
    r = body_r(y) + off
    return np.array([math.sin(a) * r, y, math.cos(a) * r * FLAT])


def out_of(p):
    """The scalp's normal, near enough."""
    y = p[1]
    dr = (body_r(min(1.338, y + 0.004)) - body_r(y - 0.004)) / 0.008
    n = np.array([p[0], -dr * math.hypot(p[0], p[2] / FLAT), p[2] / FLAT ** 2])
    return unit(n)


def combed(pole, locks=30, swirl=0.0, thick=0.0150, amp=0.0045, seed=0, rows=24, per=7, tips=0.007, short=1.0):
    """A cap of hair combed towards (or away from) the pole, a direction from the head's middle: every
    lock is a ridge of `per` columns that starts at the hairline with a tip of its own."""
    g = Worn()
    g.mat("haj")
    rnd = random.Random(100 + seed)
    D = unit(np.asarray(pole, float))
    e1 = unit(np.cross(D, np.array([0.0, 0.0, 1.0]) if abs(D[2]) < 0.8 else np.array([0.0, 1.0, 0.0])))
    e2 = np.cross(D, e1)
    N = locks * per
    lift = [rnd.uniform(-1, 1) for _ in range(locks)]
    tone = [rnd.uniform(0.86, 1.10) for _ in range(locks)]
    tip = [rnd.uniform(-1, 1) for _ in range(locks)]

    def ray(phi, th):
        return D * math.cos(th) + (e1 * math.cos(phi) + e2 * math.sin(phi)) * math.sin(th)

    def end(phi, low):
        lo, hi = 0.0, 3.0
        for k in range(1, 61):               # the first place on the way out that lies under the hairline
            th = 3.0 * k / 60
            p = scalp(ray(phi, th))
            if p[1] < hairline(math.atan2(p[0], p[2] / FLAT)) + low:
                lo, hi = 3.0 * (k - 1) / 60, th
                break
        for _ in range(12):
            m = (lo + hi) / 2
            p = scalp(ray(phi, m))
            if p[1] < hairline(math.atan2(p[0], p[2] / FLAT)) + low:
                hi = m
            else:
                lo = m
        return lo
    grid, cols, qs = [], [], [0.03 + 0.97 * (1 - (1 - j / rows) ** 1.25) for j in range(rows + 1)]
    ends = []
    for i in range(N):
        l, u = i // per, (i % per) / per
        phi = TAU * i / N
        point = 1 - abs(2 * u - 1)           # each lock ends in a point
        ends.append(end(phi, -tips * (point ** 0.8) - 0.5 * tips * tip[l] + 0.002))
    for j, q in enumerate(qs):
        row, cr = [], []
        for i in range(N):
            l, u = i // per, (i % per) / per
            phi = TAU * i / N
            th = ends[i] * q
            p = scalp(ray(phi + swirl * (1 - q) ** 2, th))
            arch = math.sin(math.pi * u) ** 0.55 if u > 0 else 0.0
            f = 0.5 + 0.5 * math.cos(TAU * (3 * u + 0.35 * lift[l]))
            h = thick * smooth(1.0, 0.86, q) + 0.0012 - 0.35 * amp * smooth(0.5, 0.98, q) * (1 - arch)
            h += amp * (arch * 0.80 + 0.20 * f - 0.55) + 0.0016 * lift[l] * smooth(0.0, 0.25, q)
            h = max(0.0006, min(CAP, h * short))
            row.append(p + out_of(p) * h)
            k = tone[l] * (0.44 + 0.56 * arch ** 0.7) * (0.90 + 0.12 * f) * (0.80 + 0.20 * smooth(1.0, 0.90, q))
            cr.append(dim(DYE, k))
        grid.append(row)
        cols.append(cr)
    ids = [[g.vert(p, c) for p, c in zip(r, k)] for r, k in zip(grid, cols)]
    run = np.cumsum(np.concatenate([[0], np.linalg.norm(np.diff(np.array(grid), axis=0), axis=2).mean(1)]))
    f0 = len(g.f)
    w = 1.30 / N
    for j in range(rows):
        for i in range(N):
            k = (i + 1) % N
            g.face((ids[j][i], ids[j][k], ids[j + 1][k], ids[j + 1][i]), [(run[j], i * w), (run[j], i * w + w), (run[j + 1], i * w + w), (run[j + 1], i * w)])
    m = g.vert(np.mean(grid[0], axis=0) + D * 0.001, dim(DYE, 0.7))
    for i in range(N):
        g.face((ids[0][i], ids[0][(i + 1) % N], m), [(run[0], i * w), (run[0], i * w + w), (0.0, i * w)])
    # the tips are closed on the skin
    skin = [g.vert(p - out_of(p) * 0.004, dim(DYE, 0.4)) for p in grid[-1]]
    for i in range(N):
        k = (i + 1) % N
        g.face((ids[-1][i], ids[-1][k], skin[k], skin[i]), [(0, i * w), (0, i * w + w), (0.004, i * w + w), (0.004, i * w)])
    g.turn(f0, lambda p: p - C)
    g.mark("head")
    return g


def lock(g, pts, r, flat=0.62, k=1.0, up=None, seg=8, n=20, tail=0.10):
    """One thick lock along pts: it swells out of the scalp, thins to a point, and has a groove or two."""
    P = spline(pts, n)
    t = np.linspace(0, 1, n)
    R = np.array([r * (0.55 + 0.45 * smooth(0.0, 0.22, q)) * max(tail, 1.0 - smooth(0.45, 1.0, q) ** 1.4 * (1.0 - tail)) for q in t])
    tube(g, P, R, seg, lambda i, j, p: dim(DYE, k * (0.72 + 0.34 * (0.5 + 0.5 * math.cos(TAU * j / seg * 3)))), ry=R * flat, up=up)


def gondor():
    """Curls: fat ringlets side by side, each wound up like a snail's shell, over a close dark cap."""
    rnd = random.Random(3)
    parts = [combed((0, 1, 0), 30, 0.5, 0.0085, 0.0020, 1, rows=12, per=5), Worn(), Worn()]
    parts[0].c = [tuple(np.array(c[:3]) * 0.55) + (c[3],) for c in parts[0].c] if len(parts[0].c[0]) == 4 else parts[0].c
    for g in parts[1:]:
        g.mat("haj")
    n = 340                                      # that many would go round the whole ball
    for i in range(n):
        h = 1 - 2 * (i + 0.5) / n
        a = i * math.pi * (3 - math.sqrt(5))
        r = math.sqrt(max(0.0, 1 - h * h))
        p = scalp(unit(np.array([math.cos(a) * r, h, math.sin(a) * r]) + np.array([rnd.uniform(-1, 1), 0, rnd.uniform(-1, 1)]) * 0.022))
        y = p[1]
        if y < hairline(math.atan2(p[0], p[2] / FLAT)) + 0.012:
            continue
        g = parts[2] if y > 1.188 else (parts[1] if y > 1.142 else parts[0])
        low = y < 1.188                          # flatter where a hat sits
        nn = out_of(p)
        lean = 0.10 if low else 0.42
        ax = unit(nn + np.array([rnd.uniform(-lean, lean), rnd.uniform(-lean, 0.4 * lean), rnd.uniform(-lean, lean)]))
        s = unit(np.cross(ax, np.array([0.3, 1, 0.2])))
        t = np.cross(ax, s)
        thick = 0.0085 if low else rnd.uniform(0.0110, 0.0126)
        R, turns, ph = rnd.uniform(0.0232, 0.0264) - thick * 0.25, rnd.uniform(1.40, 1.65), rnd.uniform(0, TAU)
        d = rnd.choice((-1, 1))
        L = 0.003 if low else rnd.uniform(0.010, 0.016)
        m = 18
        pts, rr = [], []
        for k in range(m):
            q = k / (m - 1)
            w = ph + d * TAU * turns * q ** 0.90
            pts.append(p + ax * (thick * 0.55 + L * q ** 1.3) + (s * math.cos(w) + t * math.sin(w)) * R * (1.0 - 0.86 * q ** 1.10))
            rr.append(thick * (0.45 + 0.55 * smooth(0.0, 0.16, q)) * (1.0 - 0.22 * q))
        k_ = rnd.uniform(0.88, 1.12)
        tube(g, pts, rr, 6, lambda i_, j_, q_, k=k_: dim(DYE, k * (0.64 + 0.36 * (0.5 + 0.5 * math.cos(TAU * j_ / 6))) * (0.84 + 0.22 * i_ / m)), ry=[x * 0.92 for x in rr], up=lambda i_, ax=ax: ax)
    for g in parts:
        g.mark("head")
    return parts


def swept(locks=11, per=8, nv=34, seed=5):
    """A quiff: hair from the parting on the left laid over the forehead to the right, highest in front."""
    g = Worn()
    g.mat("haj")
    rnd = random.Random(seed)
    N = locks * per
    lift = [rnd.uniform(-1, 1) for _ in range(locks + 1)]
    tone = [rnd.uniform(0.88, 1.10) for _ in range(locks + 1)]
    ends = [rnd.uniform(-0.045, 0.03) for _ in range(locks + 1)]
    grid, cols = [], []
    for i in range(N + 1):
        l, w = min(locks - 1, i // per), (i % per) / per
        if i == N:
            l, w = locks - 1, 1.0
        u = i / N
        arch = math.sin(math.pi * w) ** 0.55 if 0 < w < 1 else 0.0
        row, cr = [], []
        far = 0.93 + ends[l] + 0.075 * arch
        for j in range(nv + 1):
            v = j / nv
            q = v * far
            el = math.radians(20.0 + 57.0 * u + (15.0 - 9.0 * u) * max(0.0, 1.0 - q) ** 1.6 + (3.0 + 13.0 * (1 - u)) * smooth(0.55, 1.0, q) ** 1.3)
            x = 0.40 - 1.32 * q + 0.05 * math.sin(q * 5.0 + u * 2.0)
            d = unit(np.array([x, math.sin(el), math.cos(el)]))
            p = scalp(d)
            prof = smooth(0.0, 0.17, u) * (1.0 - 0.80 * smooth(0.26, 1.0, u))
            body = smooth(0.0, 0.24, q) * (1.0 - 0.80 * smooth(0.46, 0.98, q))
            h = 0.0040 + 0.0480 * prof * body + 0.0065 * smooth(0.0, 0.10, q) * smooth(0.0, 0.05, u)
            f = 0.5 + 0.5 * math.cos(TAU * 3 * w)
            h += (0.0062 * arch + 0.0012 * f + 0.0022 * lift[l] * arch) * smooth(0.0, 0.12, q) * (1.0 - 0.5 * smooth(0.8, 1.0, v))
            h *= 1.0 - 0.92 * smooth(0.90, 1.0, v)
            p = p + out_of(p) * h + np.array([0.0, 0.0, 0.0150 * prof * body])
            row.append(p)
            cr.append(dim(DYE, tone[l] * (0.40 + 0.60 * arch ** 0.7) * (0.90 + 0.12 * f) * (0.72 + 0.28 * smooth(0.0, 0.10, u))))
        grid.append(row)
        cols.append(cr)
    ids = [[g.vert(p, c) for p, c in zip(r, k)] for r, k in zip(grid, cols)]
    G = np.array(grid)
    run = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(G, axis=1), axis=2).mean(0))])
    wide = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(G[:, nv // 2], axis=0), axis=1))])
    f0 = len(g.f)
    for i in range(N):
        for j in range(nv):
            g.face((ids[i][j], ids[i + 1][j], ids[i + 1][j + 1], ids[i][j + 1]), [(run[j], wide[i]), (run[j], wide[i + 1]), (run[j + 1], wide[i + 1]), (run[j + 1], wide[i])])
    g.turn(f0, lambda p: p - C)
    g.mark("head")
    return g


def oldalt():
    """Parted on its left side; on a bare head a quiff is swept over to the right."""
    return combed((0.42, 1.0, -0.22), 34, 0.35, 0.0150, 0.0044, 2), swept()


def copf():
    """Combed back and tied: the tail is a bundle of six locks."""
    tie = scalp_at(math.pi, 1.205, 0.012)
    g = combed(tie - C, 36, 0.0, 0.0125, 0.0040, 3)
    rnd = random.Random(8)
    core = spline([tie + np.array([0, 0.002, 0.004]), tie + np.array([0, 0.006, -0.026]), tie + np.array([0.006, -0.014, -0.064]), tie + np.array([0.012, -0.080, -0.092]),
                   tie + np.array([0.004, -0.165, -0.090]), tie + np.array([-0.012, -0.240, -0.070]), tie + np.array([-0.016, -0.272, -0.080])], 26)
    for i in range(10):
        a = TAU * i / 9
        w = 0.0 if i == 9 else 1.0
        pts = []
        for j, p in enumerate(core):
            q = j / (len(core) - 1)
            t = unit(core[min(j + 1, len(core) - 1)] - core[max(0, j - 1)])
            s = np.array([1.0, 0, 0])
            b = np.cross(t, s)
            R = (0.0115 + 0.0155 * smooth(0.08, 0.42, q) * smooth(1.04, 0.60, q)) * w
            pts.append(p + (s * math.cos(a + 1.5 * q) + b * math.sin(a + 1.5 * q)) * R)
        L = 1.0 - 0.09 * (i % 3) if i < 9 else 1.0
        lock(g, pts[:max(6, int(len(pts) * L))], 0.0165, 0.85, rnd.uniform(0.86, 1.08), seg=7, n=20, tail=0.10)
    g.mark("head")
    # the band round it: wool, red whatever the hair is
    g.mat("kotott")
    red = S(0.68, 0.10, 0.12) + (0.0,)
    c = core[5]
    t = unit(core[6] - core[4])
    s = np.array([1.0, 0, 0])
    b = np.cross(t, s)
    for d in (-0.0062, 0.0, 0.0062):
        tube(g, [c + t * d + (s * math.cos(q) + b * math.sin(q)) * 0.0300 for q in np.linspace(0, TAU, 26, endpoint=False)], 0.0046, 7, red, closed=True)
    g.mark("head")
    return g


def konty():
    """Combed up to a bun: a rope of hair laid round and round."""
    g = combed((0, 1, -0.06), 34, 0.0, 0.0125, 0.0042, 4)
    x = Worn()
    x.mat("haj")
    top = np.array([0.0, 1.340, -0.018])
    for i in range(3):                       # three strands twisted together
        pts = []
        n = 66
        for j in range(n):
            q = j / (n - 1)
            w = 0.6 + TAU * 2.35 * q
            R = 0.0520 * (1 - q) ** 0.62 + 0.004
            y = 0.012 + 0.058 * q ** 0.85
            c = top + np.array([math.cos(w) * R, y, math.sin(w) * R])
            rad, up = np.array([math.cos(w), 0.25, math.sin(w)]), np.array([0, 1.0, 0])
            tw = TAU * (i / 3 + 4.6 * q)
            c = c + (rad * math.cos(tw) + up * math.sin(tw)) * 0.0100
            pts.append(c)
        tube(x, pts, [0.0130 * (1 - 0.35 * smooth(0.85, 1.0, j / (n - 1))) for j in range(n)], 7, lambda i_, j_, p, i=i: dim(DYE, (0.90 + 0.08 * i) * (0.70 + 0.34 * (0.5 + 0.5 * math.cos(TAU * j_ / 7 * 2)))))
    x.mark("head")
    x.mat("kotott")
    teal = S(0.12, 0.42, 0.40) + (0.0,)
    for y in (0.004, 0.012):
        tube(x, [top + np.array([math.cos(t) * 0.0590, y, math.sin(t) * 0.0590]) for t in np.linspace(0, TAU, 34, endpoint=False)], 0.0056, 7, teal, closed=True)
    x.mark("head")
    return g, x


def tuske():
    """Short and gelled: spikes that lean outwards from the crown."""
    g = combed((0, 1, 0), 40, 0.0, 0.0085, 0.0034, 5, rows=16, tips=0.009)
    x = Worn()
    x.mat("haj")
    rnd = random.Random(9)
    done = []
    for ring, (th, n, L) in enumerate(((0.10, 3, 0.066), (0.34, 8, 0.066), (0.60, 13, 0.062), (0.86, 17, 0.054), (1.09, 19, 0.042))):
        for i in range(n):
            ph = TAU * (i + 0.5 * (ring % 2)) / n + rnd.uniform(-0.10, 0.10)
            d = np.array([math.sin(ph) * math.sin(th), math.cos(th), math.cos(ph) * math.sin(th)])
            p = scalp(d)
            if p[1] < hairline(math.atan2(p[0], p[2] / FLAT)) + 0.018:
                continue
            nn = out_of(p)
            l = L * rnd.uniform(0.82, 1.15)
            lean = unit(nn + np.array([rnd.uniform(-0.18, 0.18), 0.34, rnd.uniform(-0.18, 0.18) + 0.10]))
            side = unit(np.cross(lean, nn) + np.array([1e-4, 0, 0]))
            pts = [p + nn * 0.002, p + nn * 0.010 + lean * l * 0.22, p + lean * l * 0.62 + nn * 0.004, p + lean * l + side * 0.002]
            P = spline(pts, 8)
            r = 0.0190
            k = rnd.uniform(0.86, 1.12)
            tube(x, P, [r * (1 - q) ** 0.82 + 0.0012 for q in np.linspace(0, 1, 8)], 9, lambda i_, j, q_, k=k: dim(DYE, k * (0.62 + 0.40 * (0.5 + 0.5 * math.cos(TAU * j / 9 * 3))) * (0.80 + 0.30 * i_ / 8)), caps="round")
    x.mark("head")
    return g, x
