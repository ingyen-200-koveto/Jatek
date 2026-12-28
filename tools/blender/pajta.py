"""The barn on Vineyard Hill, where the grapes are pressed: board and batten in barn red on a foot of fieldstone, a
roof of two slopes with a louvred cupola, a snail for a weathercock, and on its gable the old quilt pattern that has
always been called the Snail's Trail. Used by hegy.py.

It stands where the press house stood: its length along x, the double door before +z at x -0.35."""
import math

import numpy as np

from epulet import Plane, Slope, rect
from hazak import corners, cuts, opening
from shapes import S, TAU, Geo, fbm, lathe, mix, mul, rod, rot, smooth, spline, tube, unit, worn
from usa import PAINT, bar, casing, caps, eaves, face, fieldstone, lath, louvers, paint, reveal, sash, shingles, stick

HX, HZ, PLATE = 3.1, 2.1, 2.42           # half its length and width, its walls' height
FOOT = 0.34                              # the stones it stands on
BREAK = 1.22                             # where the roof bends, from its middle
STEEP, FLAT = 1.70, 0.50                 # its two slopes
BEND = PLATE + (HZ - BREAK) * STEEP
RIDGE = BEND + BREAK * FLAT
OX, OZ = 0.26, 0.16                      # how far it reaches over the walls
BARN = S(0.485, 0.130, 0.100)
SLATE = S(0.345, 0.335, 0.325)
NAVY, CREAM, STRAW = S(0.105, 0.165, 0.335), S(0.89, 0.86, 0.77), S(0.85, 0.60, 0.20)
IRON = S(0.115, 0.110, 0.105)


def over(z):
    """The roof's height over a place."""
    z = abs(z)
    return PLATE + (HZ - z) * STEEP if z > BREAK else BEND + (BREAK - z) * FLAT


def under(z):
    """The same for the wall below it, which ends under the roof's own thickness."""
    return over(z) - 0.047 * math.hypot(1, STEEP if abs(z) > BREAK else FLAT)


def siding(g, P, x0, x1, y0, top, holes, col, seed, w=0.185):
    """Upright boards with a batten over every joint. top(x): where they end; holes: the openings in them."""
    rnd = np.random.default_rng(seed)
    n = int(round((x1 - x0) / w))
    e = (x1 - x0) / n
    H = [(min(q[0] for q in h), min(q[1] for q in h), max(q[0] for q in h), max(q[1] for q in h)) for h in holes]
    edges = sorted({q for h in H for q in (h[0], h[2])})

    def spans(m):
        out = [(y0, 99.0)]
        for a, lo, b, hi in H:
            if a - 0.002 < m < b + 0.002:
                out = [q for s, t in out for q in ((s, min(t, lo)), (max(s, hi), t)) if q[1] - q[0] > 0.01]
        return out
    g.mat("fal")
    for i in range(n):
        a, b = x0 + i * e, x0 + (i + 1) * e
        d, k, u = rnd.uniform(0.0, 0.004), rnd.uniform(0.84, 1.07), rnd.random()
        xs = [a] + [q for q in edges if a + 0.004 < q < b - 0.004] + [b]
        for p, q in zip(xs, xs[1:]):
            for lo, hi in spans((p + q) / 2):
                ta, tb = min(hi, top(p)), min(hi, top(q))
                if max(ta, tb) - lo < 0.012:
                    continue
                ta, tb = max(ta, lo), max(tb, lo)
                m = max(1, int(round((max(ta, tb) - lo) / 0.45)))
                for j in range(m):
                    s, t = j / m, (j + 1) / m
                    face(g, P, [(p, lo + (ta - lo) * s, d), (q, lo + (tb - lo) * s, d), (q, lo + (tb - lo) * t, d), (p, lo + (ta - lo) * t, d)], (0, 0, 1), col, k, uv=(1, 0), off=(u, u * 1.7))
    for i in range(1, n):
        x, u = x0 + i * e, rnd.random()
        h, k = 0.021, rnd.uniform(0.88, 1.06)
        for lo, hi in spans(x):
            hi = min(hi, top(x))
            if hi - lo < 0.02:
                continue
            m = max(1, int(round((hi - lo) / 0.45)))
            for j in range(m):
                s, t = lo + (hi - lo) * j / m, lo + (hi - lo) * (j + 1) / m
                face(g, P, [(x - h, s, 0.022), (x + h, s, 0.022), (x + h, t, 0.022), (x - h, t, 0.022)], (0, 0, 1), col, k, uv=(1, 0), off=(u, u * 2.3))
                for q in (-1, 1):
                    face(g, P, [(x + q * h, s, 0.0), (x + q * h, s, 0.022), (x + q * h, t, 0.022), (x + q * h, t, 0.0)], (q, 0, 0), col, k * 0.8, uv=(1, 2), off=(u, 0))


def leaf(g, P, x0, x1, h, red, trim, seed, parts=(0.5,), hinge=0):
    """A leaf of barn door: boards, a white frame over them and a cross in every field. hinge: at which edge its straps are."""
    n = max(3, int(round((x1 - x0) / 0.16)))
    rnd = np.random.default_rng(seed)
    g.mat("fal")
    for i in range(n):
        a, b = x0 + (x1 - x0) * i / n + 0.0012, x0 + (x1 - x0) * (i + 1) / n - 0.0012
        bar(g, P, a, 0.0, b, h, -0.012, 0.012 + rnd.uniform(-0.001, 0.001), red, 0.003, 0.4, k=rnd.uniform(0.86, 1.05))
    f, d0, d1 = 0.078, 0.010, 0.030
    ys = [0.0] + [h * q for q in parts] + [h]
    for a, b in ((x0, x0 + f), (x1 - f, x1)):
        bar(g, P, a, 0.0, b, h, d0, d1, trim, 0.004, 0.4)
    for i, y in enumerate(ys):
        c = min(max(y, f / 2), h - f / 2)
        bar(g, P, x0 + f, c - f / 2, x1 - f, c + f / 2, d0, d1 - 0.001, trim, 0.004, 0.4, (False, False))
    for lo, hi in zip(ys, ys[1:]):
        lo, hi = lo + (f if lo == 0 else f / 2), hi - (f if hi == h else f / 2)
        for s in (0, 1):
            p, q = (x0 + f, lo if s else hi), (x1 - f, hi if s else lo)
            v = unit(np.array([q[0] - p[0], q[1] - p[1]]))
            lean = v[1] / v[0]
            lath(g, P, p, q, f * 0.82, d0, d1 - 0.003 - 0.0015 * s, trim, 0.003, 0.4, (False, False), cut=(lean * 0.5, lean * 0.5))
    if hinge:
        x = x0 if hinge < 0 else x1
        for y in (h * 0.16, h * 0.84):
            pts = [(x, y), (x - hinge * 0.30, y)]
            lath(g.mat("iron"), P, *(pts if hinge < 0 else pts[::-1]), 0.034, d1 - 0.002, d1 + 0.004, IRON, 0.001, 9.0)
            for q in (0.05, 0.16, 0.27):
                lathe(g, [(0.0, 0.003), (0.006, 0.002), (0.0075, 0.0)], 8, IRON, P(x - hinge * q, y, d1 + 0.004), P.M @ rot((1, 0, 0), math.pi / 2), close=False)


def quilt_square(g, P, x, y, R, white):
    """The Snail's Trail: square upon square, each turned by an eighth, so that four trails wind out of the middle."""
    g.mat("painted")
    face(g, P, [(a, b, 0.030) for a, b in rect(x - R, y - R, x + R, y + R)], (0, 0, 1), CREAM)
    tone = (NAVY, CREAM, STRAW, CREAM)
    n = 6
    r = R * 0.94 * math.sqrt(2) / 2 ** (n / 2)
    at = lambda q, k, i: (x + q * math.cos(math.pi / 4 * (1 + k) + TAU * i / 4), y + q * math.sin(math.pi / 4 * (1 + k) + TAU * i / 4))
    col = lambda c, s: lambda p: worn(mul(c, 0.94 + 0.10 * fbm(p, 4.0, s)), 0.20 + 0.25 * max(0.0, fbm(p, 2.2, 7)))
    for i in range(4):                       # the four patches in the middle
        face(g, P, [(x, y, 0.0345), (*at(r, 0, i), 0.0345), (*at(r, 0, i + 1), 0.0345)], (0, 0, 1), col(tone[i], i))
    for k in range(n):
        q = r * math.sqrt(2) ** k
        for i in range(4):
            face(g, P, [(*at(q, k, i), 0.0345), (*at(q * math.sqrt(2), k + 1, i), 0.0345), (*at(q, k, i + 1), 0.0345)], (0, 0, 1), col(tone[i], i + k))
    f = 0.055
    for a, b, c, d in ((x - R - f, y - R - f, x + R + f, y - R), (x - R - f, y + R, x + R + f, y + R + f), (x - R - f, y - R, x - R, y + R), (x + R, y - R, x + R + f, y + R)):
        bar(g.mat("fal"), P, a, b, c, d, 0.0, 0.046, white, 0.006)


def vane(g, x, y, turn=0.5):
    """The weathercock is a snail."""
    g.mat("iron")
    rod(g, (x, y - 0.02, 0), (x, y + 0.62, 0), 0.0095, 0.007, 9, IRON)
    lathe(g.mat("rez"), [(0.0, -0.045), (0.030, -0.034), (0.046, 0.0), (0.030, 0.034), (0.0, 0.045)], 16, S(0.62, 0.45, 0.20), (x, y + 0.03, 0), close=False)
    g.mat("iron")
    for a in (0.0, math.pi / 2):              # north, east, south, west
        d = np.array([math.cos(a + 0.3), 0, math.sin(a + 0.3)])
        rod(g, np.array([x, y + 0.22, 0]) - d * 0.17, np.array([x, y + 0.22, 0]) + d * 0.17, 0.0055, None, 7, IRON)
        for s in (-1, 1):
            lathe(g, [(0.0, -0.014), (0.013, 0.0), (0.0, 0.014)], 10, IRON, np.array([x, y + 0.22, 0]) + d * 0.17 * s, close=False)
    M = rot((0, 1, 0), turn)
    s0 = len(g.v)
    rod(g, (-0.32, 0.0, 0), (0.36, 0.0, 0), 0.0070, None, 8, IRON)          # the arrow it creeps along
    Z = Plane((0, 0, 0))
    for q, out in (((0.36, 0.0), 1), ((-0.32, 0.0), -1)):
        for s in (-1, 1):
            pts = [(q[0] + 0.09, 0.0, 0.004 * s), (q[0] - 0.02, 0.045, 0.004 * s), (q[0], 0.0, 0.004 * s), (q[0] - 0.02, -0.045, 0.004 * s)] if out > 0 else [(q[0] + 0.05, 0.0, 0.004 * s), (q[0] - 0.02, 0.0, 0.004 * s), (q[0] - 0.06, 0.055, 0.004 * s), (q[0] + 0.015, 0.045, 0.004 * s)]
            face(g, Z, pts, (0, 0, s), IRON)
            if out < 0:
                face(g, Z, [(a, -b, c) for a, b, c in pts], (0, 0, s), IRON)
    th = np.linspace(0.0, 2.35 * TAU, 60)
    r = 0.010 + 0.118 * (th / th[-1]) ** 1.25
    wide = 0.007 + 0.024 * (th / th[-1])
    coil = [(-0.045 - math.cos(t - 0.9) * q, 0.158 + math.sin(t - 0.9) * q, 0.0) for t, q in zip(th, r)]
    tube(g, coil, list(wide), 8, IRON, ry=0.011, up=(0, 0, 1))
    foot = spline([(-0.24, 0.022, 0), (-0.08, 0.030, 0), (0.08, 0.034, 0), (0.17, 0.070, 0), (0.205, 0.150, 0)], 18)
    tube(g, foot, [0.006 + 0.022 * math.sin(math.pi * min(1.0, 0.15 + 0.6 * i / 17)) for i in range(18)], 8, IRON, ry=0.012, up=(0, 0, 1))
    for dx, dy in ((0.055, 0.085), (0.005, 0.100)):
        tube(g, [(0.205, 0.150, 0), (0.205 + dx * 0.7, 0.150 + dy * 0.6, 0), (0.205 + dx, 0.150 + dy, 0)], 0.0048, 6, IRON)
        lathe(g, [(0.0, -0.011), (0.011, 0.0), (0.0, 0.011)], 10, IRON, (0.205 + dx, 0.150 + dy, 0), close=False)
    g.move(M, (x, y + 0.44, 0), s0)


def barn(door):
    """[(the walls), (the panes), (the roof)] as Geos; door: (its middle, half its width, its top)."""
    g, glass, t = Geo(), Geo(), Geo()
    red = paint(BARN, 51.0, 0.12, FOOT)
    trim = paint(PAINT, 53.0, 0.20, FOOT)
    dx, dw, dh = door
    F, R, L, B = Plane((0, 0, HZ)), Plane((HX, 0, 0), (0, 0, -1)), Plane((-HX, 0, 0), (0, 0, 1)), Plane((0, 0, -HZ), (-1, 0, 0))
    way = rect(dx - dw, 0.06, dx + dw, dh)
    win = [opening(-2.20, 0.95, 0.56, 0.72), opening(1.95, 0.95, 0.56, 0.72)]
    side = under(HZ)
    # --- the long walls
    siding(g, F, -HX, HX, FOOT, lambda x: side, [way] + win, red, 51)
    siding(g, B, -HX, HX, FOOT, lambda x: side, [opening(0.9, 0.95, 0.56, 0.72)], red, 52)
    for P, holes in ((F, [(dx - dw - 0.10, dx + dw + 0.10)]), (B, [])):
        bar(g.mat("fal"), P, -HX, side - 0.150, HX, side, 0.0, 0.034, trim)
        for a, b in cuts(-HX - 0.02, HX + 0.02, holes):
            fieldstone(g, P, a, b, -0.45, FOOT, 61 + a, 0.0, (0.13, 0.21), (0.20, 0.44))
            bar(g.mat("fal"), P, a, FOOT - 0.012, b, FOOT + 0.022, 0.0, 0.052, red, 0.008)
    fieldstone(g, F, dx - dw - 0.10, dx + dw + 0.10, -0.45, 0.045, 63, -0.03)
    # --- the gables: a hay door under its beam in one, the quilt on the other
    hay = opening(0.0, 2.50, 0.84, 0.94)
    lower = [opening(-0.95, 0.95, 0.56, 0.72), opening(0.95, 0.95, 0.56, 0.72)]
    for P, holes, seed in ((R, [hay] + lower[:1], 54), (L, lower, 55)):
        siding(g, P, -HZ, HZ, FOOT, under, holes, red, seed)
        fieldstone(g, P, -HZ - 0.02, HZ + 0.02, -0.45, FOOT, seed, 0.0, (0.13, 0.21), (0.20, 0.44))
        bar(g.mat("fal"), P, -HZ - 0.02, FOOT - 0.012, HZ + 0.02, FOOT + 0.022, 0.0, 0.052, red, 0.008)
        for s in (-1, 1):                    # boards along the slopes
            w = 0.125
            for a, ya, b, yb, q in ((HZ, PLATE, BREAK, BEND, STEEP), (BREAK, BEND, 0.0, RIDGE, FLAT)):
                k = (0.047 + w / 2) * math.hypot(1, q)
                lath(g, P, (s * a, ya - k), (s * b, yb - k), w, 0.0, 0.032, trim, 0.004, 0.6)
    corners(g, trim, [(sx * HX, sz * HZ, side) for sx in (-1, 1) for sz in (-1, 1)], FOOT + 0.02, side, 0.118, 0.034)
    quilt_square(g, L, 0.0, 2.92, 0.47, trim)
    reveal(g, R, hay, trim, d1=-0.10)
    casing(g, R, hay, trim, w=0.080, head=0.095)
    for a, b, s in ((-0.418, -0.003, -1), (0.003, 0.418, 1)):
        leaf(g, R.at(0, 2.505), a, b, 0.930, red, trim, 58 + s, (), s)
    # the beam the bales go up on: a pulley, its rope and a hook
    wood = lambda p: mul(S(0.42, 0.355, 0.28), 0.85 + 0.25 * fbm((p[0] * 2, p[1] * 7, p[2] * 7), 1.5, 4))
    y = RIDGE - 0.30
    stick(g.mat("beam"), (HX - 0.4, y, 0), (HX + 0.78, y, 0), 0.10, 0.125, (0, 0, 1), wood, 0.008, 0.4)
    X = rot((1, 0, 0), math.pi / 2)
    px, py = HX + 0.66, y - 0.185
    g.mat("iron")
    for s in (-1, 1):
        lath(g, Plane((px, 0, s * 0.024 + (0.003 if s > 0 else -0.003)), (s, 0, 0)), (0.0, py - 0.045), (0.0, y - 0.05), 0.026, -0.003, 0.003, IRON, 0.001, 9.0)
    lathe(g.mat("beam"), [(0.0, -0.016), (0.072, -0.016), (0.062, 0.0), (0.072, 0.016), (0.0, 0.016)], 26, S(0.36, 0.28, 0.20), (px, py, 0), X, close=False)
    rope = lambda i, k, p: mul(S(0.68, 0.62, 0.49), 0.80 + 0.30 * ((i + k) % 2))
    arc = [(px + math.cos(a) * 0.071, py + math.sin(a) * 0.071, 0) for a in np.linspace(math.pi, 0, 11)]
    tube(g.mat("burlap"), [(px - 0.071, 0.66, 0.0)] + [(px - 0.071, 0.66 + (py - 0.66) * i / 26, 0.004 * math.sin(i * 0.9)) for i in range(1, 26)] + arc + [(px + 0.071, py - 0.30 * i, 0) for i in (0.4, 1.0, 1.6)], 0.0095, 7, rope, caps="flat")
    tube(g.mat("iron"), spline([(px + 0.071, py - 0.47, 0), (px + 0.071, py - 0.53, 0), (px + 0.105, py - 0.58, 0), (px + 0.080, py - 0.63, 0), (px + 0.040, py - 0.60, 0)], 16), 0.0075, 7, IRON)
    # the end of the rope lies in a coil on the grass
    coil = [(px - 0.071 + math.cos(a) * (0.13 + 0.004 * a), 0.66 - 0.60 * smooth(0, 3.0, a) - 0.02 * (a > 9), math.sin(a) * (0.13 + 0.004 * a) * smooth(0, 2.0, a)) for a in np.linspace(0, 3.2 * TAU, 74)]
    tube(g.mat("burlap"), [(px - 0.071, 0.66, 0.0)] + coil[2:], 0.0095, 6, rope, caps="flat")
    # --- windows
    for P, os_, seed in ((F, win, 71), (R, lower[:1], 73), (L, lower, 74), (B, [opening(0.9, 0.95, 0.56, 0.72)], 76)):
        for i, o in enumerate(os_):
            reveal(g, P, o, trim, d1=-0.16)
            casing(g, P, o, trim, w=0.085, head=0.105)
            sash(g, glass, P, o, trim, over=(2, 2), under=(2, 2), seed=seed + i, style=0.75)
    # --- the double door: the right leaf a hand open, and it is dark inside
    reveal(g, F, way, trim, d0=0.03, d1=-0.30, foot=False)
    casing(g, F, way, trim, w=0.105, head=0.130, sill=False)
    leaf(g, F.at(dx - dw + 0.004, 0.072, -0.075), 0.0, dw - 0.007, dh - 0.080, red, trim, 81, (0.5,), -1)
    s0 = len(g.v)
    leaf(g, Plane((0, 0, 0)), -dw + 0.007, 0.0, dh - 0.080, red, trim, 82, (0.5,), 1)
    g.move(rot((0, 1, 0), -0.62), (dx + dw - 0.004, 0.072, HZ - 0.075), s0)
    ring = [(math.cos(a) * 0.036, math.sin(a) * 0.036 - 0.036, 0.0) for a in np.linspace(0, TAU, 18, endpoint=False)]
    q = F(dx - 0.040, 0.84, -0.036)
    lathe(g.mat("iron"), [(0.0, 0.010), (0.014, 0.008), (0.018, 0.0)], 12, IRON, q, X, close=False)
    tube(g, [q + np.array(p) + (0, 0, 0.010) for p in ring], 0.0050, 6, IRON, closed=True)
    s0 = len(g.f)
    g.face([g.mat("filc").vert(F(a, b, -0.95), S(0.030, 0.022, 0.016)) for a, b in rect(dx - dw - 0.5, 0.0, dx + dw + 0.5, dh + 0.4)])
    g.turn(s0, F.n)
    s0 = len(g.f)
    g.face([g.mat("wood").vert((a, 0.058, z), S(0.17, 0.13, 0.09)) for a, z in ((dx - dw - 0.3, HZ - 0.02), (dx + dw + 0.3, HZ - 0.02), (dx + dw + 0.3, HZ - 0.95), (dx - dw - 0.3, HZ - 0.95))], [(0, 0), (2, 0), (2, 1), (0, 1)])
    g.turn(s0, (0, 1, 0))
    # a horseshoe over it, open upwards so that the luck stays in
    shoe = spline([(-0.052, 0.075, 0), (-0.066, 0.020, 0), (-0.045, -0.045, 0), (0.0, -0.068, 0), (0.045, -0.045, 0), (0.066, 0.020, 0), (0.052, 0.075, 0)], 26)
    tube(g.mat("iron"), [F(dx, dh + 0.068, 0.050) + p * 0.72 for p in shoe], 0.010, 7, lambda i, k, p: mix(IRON, S(0.36, 0.18, 0.10), 0.5 * smooth(0.0, 0.5, fbm(p, 14, 2))), ry=0.004, up=(0, 0, 1), caps="flat")
    # the walls from inside, black: no light finds its way through the barn and out between the battens
    g.mat("filc")
    gable = [(-HZ, 0.0), (HZ, 0.0), (HZ, PLATE), (BREAK, BEND), (0.0, RIDGE), (-BREAK, BEND), (-HZ, PLATE)]
    for P, shapes in ((B, [rect(-HX, 0.0, HX, PLATE)]), (F, [rect(-HX, 0.0, dx - dw, PLATE), rect(dx - dw, dh, dx + dw, PLATE), rect(dx + dw, 0.0, HX, PLATE)]), (R, [gable]), (L, [gable])):
        for q in shapes:
            face(g, P, [(a, b, -0.025) for a, b in q], (0, 0, -1), S(0.03, 0.022, 0.016))
    # --- the roof
    red_edge = paint(PAINT, 3.0, 0.22, -9)
    W = 2 * (HX + OX)
    ze, ye = HZ + OZ, PLATE - OZ * STEEP
    lo = np.array([0.0, BEND - ye, BREAK - ze])
    zu, yu = BREAK + 0.075, BEND - 0.075 * FLAT + 0.030
    hi = np.array([0.0, RIDGE + 0.030 - yu, -zu])
    A = Slope((-HX - OX, ye, ze), (1, 0, 0), lo, W, float(np.linalg.norm(lo)), 0.02)
    Z = Slope((HX + OX, ye, -ze), (-1, 0, 0), lo * (1, 1, -1), W, float(np.linalg.norm(lo)), 0.02)
    A2 = Slope((-HX - OX, yu, zu), (1, 0, 0), hi, W, float(np.linalg.norm(hi)), 0.02)
    Z2 = Slope((HX + OX, yu, -zu), (-1, 0, 0), hi * (1, 1, -1), W, float(np.linalg.norm(hi)), 0.02)
    for i, P in enumerate((A, Z, A2, Z2)):
        shingles(t, P, 41 + i, moss=0.10 + 0.16 * (i % 2), old=0.5, tone=SLATE)
    caps(t, A2, Z2, 6, tone=SLATE)
    eaves(t, A, Z, red_edge, 0.130, OX, 0.34)
    eaves(t, A2, Z2, red_edge, 0.130, OX, 0.30, low=(False, False))
    for P, s in ((A2, 1), (Z2, -1)):         # the edge where the upper slope hangs over the lower one
        lath(t.mat("fal"), Plane((0, 0, P(0, 0)[2]), (s, 0, 0)), (-HX - OX if s > 0 else -HX - OX, P(0, 0)[1] - 0.030), (HX + OX, P(0, 0)[1] - 0.030), 0.055, -0.02, 0.006, red_edge, 0.003, 0.6)
    # the cupola that lets the warm air out, tin on its roof
    cx, c = 0.35, 0.27
    y0, y1 = RIDGE - 0.20, RIDGE + 0.50
    for o, x in (((cx, 0, c), (1, 0, 0)), ((cx + c, 0, 0), (0, 0, -1)), ((cx, 0, -c), (-1, 0, 0)), ((cx - c, 0, 0), (0, 0, 1))):
        P = Plane(o, x)
        hole = rect(-c + 0.075, RIDGE + 0.085, c - 0.075, y1 - 0.075)
        for a, b, e, f in ((-c, y0, c, hole[0][1]), (-c, hole[2][1], c, y1), (-c, hole[0][1], hole[0][0], hole[2][1]), (hole[1][0], hole[0][1], c, hole[2][1])):
            bar(t.mat("fal"), P, a, b, e, f, -0.03, 0.0, red_edge, 0.002, 0.4)
        louvers(t, P, hole, red_edge, -0.030, 0.008, 0.052, -0.045)
        bar(t.mat("fal"), P, -c - 0.030, y1 - 0.02, c + 0.030, y1 + 0.022, 0.0, 0.032, red_edge, 0.004)
        bar(t, P, -c - 0.014, RIDGE + 0.058, c + 0.014, RIDGE + 0.080, 0.0, 0.016, red_edge, 0.003)
    e, top = c + 0.095, y1 + 0.33
    tin = lambda p: worn(mix(S(0.30, 0.34, 0.33), S(0.42, 0.22, 0.12), 0.35 * smooth(0.1, 0.6, fbm(p, 3, 2))), 0.12)
    for k in range(4):
        a, b = math.pi / 4 + k * math.pi / 2, math.pi / 4 + (k + 1) * math.pi / 2
        p, q = np.array([cx + math.cos(a) * e * math.sqrt(2), y1 + 0.012, math.sin(a) * e * math.sqrt(2)]), np.array([cx + math.cos(b) * e * math.sqrt(2), y1 + 0.012, math.sin(b) * e * math.sqrt(2)])
        tip = np.array([cx, top, 0.0])
        out = (p + q) / 2 - (cx, y1, 0)
        rows = [[p + (tip - p) * v ** 0.85 + (0, -0.030 * math.sin(math.pi * v), 0), q + (tip - q) * v ** 0.85 + (0, -0.030 * math.sin(math.pi * v), 0)] for v in np.linspace(0, 1, 6)]
        for r0, r1 in zip(rows, rows[1:]):
            s0 = len(t.f)
            pts = [r0[0], r0[1], r1[1], r1[0]] if np.linalg.norm(r1[0] - r1[1]) > 1e-6 else [r0[0], r0[1], r1[0]]
            t.mat("lemez").face([t.vert(v, tin(v)) for v in pts], [(float(v @ unit(q - p)), v[1]) for v in pts])
            t.turn(s0, out + (0, 1.0, 0))
        s0 = len(t.f)
        t.face([t.vert(v, mul(tin(v), 0.35)) for v in (p, q, np.array([cx, y1 + 0.012, 0]))], [(0, 0), (1, 0), (0.5, 0.5)])
        t.turn(s0, (0, -1, 0))
        tube(t, [r[0] for r in rows], 0.010, 6, lambda i, k, p: tin(p), caps="flat")
    vane(t, cx, top, 0.55)
    return g, glass, t
