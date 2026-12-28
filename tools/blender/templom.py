"""Csigaszedő: the white church of Snail Hollow, modelled in Blender and exported to one GLB.

  blender -b --factory-startup --python tools/blender/templom.py -- assets/props/templom.glb [part ...]

  templom          the walls of clapboard, the trim, the doors, the foundation
  templom_teto     the shingles of nave, chancel and steeple, what turns with the wind on its top
  templom_uveg     the panes (COLOR.b = 1: leaded glass)
  templom_ora      one dial, facing +z, its middle at the origin (it goes on three sides of the tower)
  templom_mutato_o, templom_mutato_p   the hands, pointing up
  templom_harang   the bell, hung at the origin

The nave runs along x, the tower stands at its -x end with the great door to -x. Metres, y up; materials
are named as in scripts/gear.gd.
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy  # noqa: E402
import numpy as np  # noqa: E402
import shed  # noqa: E402
from epulet import Plane, Slope, downpipe, grow, gutter, panel_door, rect, stone  # noqa: E402
from plants import blob  # noqa: E402
from shapes import S, TAU, Geo, bake_ao, box, build, export, fbm, lathe, loft, mix, mul, rod, rot, smooth, spline, tris, tube, unit, worn  # noqa: E402
from usa import (DARK, PAINT, bar, brick_chimney, caps, casing, clapboard, eaves, face, fieldstone, flashing, fret, lath, louvers, paint, reveal, shakes, shingles,  # noqa: E402
                 stick)

ARGS = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
OUT = ARGS[0] if ARGS else "templom.glb"
ONLY = ARGS[1:]

TX, TW = -6.8, 2.2                          # the tower's middle, half its width
SHAFT = 7.15                                # where its shaft ends and the cornice begins
UW, UX = 1.72, 11.0                         # the part with the bell and the clock: half its width, where the steeple starts on it
CLOCK, BELL = 9.98, 8.62                    # how high the clocks are, and where the bell hangs
TIP = 18.4                                  # the top of the steeple
NX0, NX1, NZ, NP = -4.6, 5.9, 3.7, 4.40     # the nave: its ends, half its width, its walls' height
PITCH = 0.80
RIDGE = NP + NZ * PITCH
CX, CZ, CP = 8.10, 2.05, 3.15               # the chancel behind it: where it ends, half its width, its height
FOOT = 0.40                                 # the top of the stones
STONE = S(0.60, 0.58, 0.53)
GOLD = S(0.95, 0.72, 0.30)
RED = S(0.44, 0.085, 0.065)
EXPO = 0.125


def beam(g, *a, **k):
    shed.beam(g.mat("beam"), *a, **k)


def gothic(cx, half, y0, spring, n=9):
    """A pointed opening, anticlockwise from its lower left corner."""
    r = half * 2 * 0.98
    top = math.sqrt(r * r - (r - half) ** 2)
    out = [(cx - half, y0), (cx + half, y0)]
    a1 = math.asin(top / r)
    for t in np.linspace(0, a1, n):
        out.append((cx + half - r + r * math.cos(t), spring + r * math.sin(t)))
    for t in np.linspace(a1, 0, n)[1:]:
        out.append((cx - half + r - r * math.cos(t), spring + r * math.sin(t)))
    return out


def box_of(o, m=0.0):
    q = np.asarray(o, float)
    return rect(q[:, 0].min() - m, q[:, 1].min() - (m if m else 0), q[:, 0].max() + m, q[:, 1].max() + m)


def lights(g, glass, P, o, d, num, col, bars=(1, 4)):
    """Coloured glass in the pointed opening o, held by a wooden frame and its bars."""
    Q = np.asarray(o, float)
    lo, hi = Q.min(0), Q.max(0)
    inner = grow(o, -0.045)
    s0 = len(g.f)
    loft(g.mat("painted"), [[P(x, y, d - 0.03) for x, y in o], [P(x, y, d + 0.035) for x, y in o], [P(x, y, d + 0.030) for x, y in inner], [P(x, y, d - 0.03) for x, y in inner]],
         lambda p, i, k: col(p))
    g.turn(s0, P.n)
    s0 = len(glass.f)
    q = [glass.vert(P(x, y, d), (1.0, (num * 0.137) % 1.0, 1.0, 1.0)) for x, y in inner]
    glass.mat("ablak").face(q, [((x - lo[0]) / (hi[0] - lo[0]), (y - lo[1]) / (hi[1] - lo[1])) for x, y in inner])
    glass.turn(s0, P.n)
    w, h = hi - lo
    cx = (lo[0] + hi[0]) / 2

    def half(y):
        xs = [x for (x, y_), (x2, y2) in zip(o, o[1:] + o[:1]) for x in ([x + (x2 - x) * (y - y_) / (y2 - y_)] if (y_ - y) * (y2 - y) < 0 else [])]
        return (max(xs) - min(xs)) / 2 if len(xs) > 1 else 0.0
    g.mat("painted")
    for i in range(bars[0]):
        x = lo[0] + w * (i + 1) / (bars[0] + 1)
        bar(g, P, x - 0.013, lo[1], x + 0.013, hi[1] - 0.05, d - 0.005, d + 0.028, col, 0.003, ends=(False, False))
    for i in range(1, bars[1] + 1):
        y = lo[1] + h * i / (bars[1] + 1)
        a = half(y) - 0.02
        if a > 0.05:
            bar(g, P, cx - a, y - 0.011, cx + a, y + 0.011, d - 0.005, d + 0.024, col, 0.003, ends=(False, False))


def surround(g, P, o, col, w=0.115, d=0.040, sill=True, deep=-0.24):
    """The boards round a pointed window: the siding stops at a square, the boards fill it up to the point."""
    x0, y0, x1, y1 = (lambda q: (q[0][0], q[0][1], q[2][0], q[2][1]))(box_of(o))
    outer = rect(x0 - w, y0, x1 + w, y1 + w * 0.8)
    # two halves, so that no piece goes all the way round the hole
    top = [q for q in o[2:]]
    k = len(top) // 2
    cx, peak = top[k]
    g.mat("fal")
    left = [(x0 - w, y0), (x0, y0)] + top[k:][::-1] + [(cx, y1 + w * 0.8), (x0 - w, y1 + w * 0.8)]
    right = [(x1 + w, y1 + w * 0.8), (cx, y1 + w * 0.8)] + top[:k + 1][::-1] + [(x1, y0), (x1 + w, y0)]
    for l in (left, right):
        fret(g, P, l, 0.0, d, col)
    s0 = len(g.f)                                 # its lining
    n = len(o)
    for i in range(1, n):
        a, b = o[i], o[(i + 1) % n]
        if i == 0:
            continue
        q = [P(*a, d), P(*b, d), P(*b, deep), P(*a, deep)]
        g.mat("fal").face([g.vert(p, mul(col(p), k_)) for p, k_ in zip(q, (0.95, 0.95, 0.6, 0.6))], [(0, 0), (0.2, 0), (0.2, 0.2), (0, 0.2)])
        e = np.array(b, float) - a
        g.turn(len(g.f) - 1, P.x * -e[1] + P.y * e[0])
    bar(g, P, x0 - w - 0.045, y1 + w * 0.8, x1 + w + 0.045, y1 + w * 0.8 + 0.030, 0.0, d + 0.050, col, 0.007)
    if sill:
        bar(g, P, x0 - w - 0.035, y0 - 0.050, x1 + w + 0.035, y0, deep, d + 0.055, col, 0.008)
        bar(g, P, x0 - w * 0.9, y0 - 0.130, x1 + w * 0.9, y0 - 0.050, 0.0, d * 0.8, col)


def pilaster(g, P, x0, x1, y0, y1, col, d=0.050):
    """A flat post up a corner, with a base and a cap."""
    bar(g.mat("fal"), P, x0, y0, x1, y1, 0.0, d, col, 0.006)
    a, b = min(x0, x1), max(x0, x1)
    bar(g, P, a - 0.018, y0, b + 0.018, y0 + 0.20, 0.0, d + 0.020, col, 0.008)
    bar(g, P, a - 0.012, y1 - 0.20, b + 0.012, y1 - 0.165, 0.0, d + 0.016, col, 0.006)
    bar(g, P, a - 0.025, y1 - 0.070, b + 0.025, y1, 0.0, d + 0.030, col, 0.008)


def crown(g, sides, hw, y, col, out=0.26, h=0.42):
    """A cornice right round a square tower: a flat board, a row of blocks, the moulding that throws the rain off.
    sides: the planes it runs along, hw: half as wide as the tower."""
    steps_ = ((0.0, h * 0.42, 0.030), (h * 0.42, h * 0.50, 0.062), (h * 0.74, h * 0.86, out * 0.80), (h * 0.86, h, out))
    for P in sides:
        for lo, hi, o in steps_:
            bar(g.mat("fal"), P, -hw - o, y + lo, hw + o, y + hi, -0.05, o, col, 0.008, ends=(False, False))
        n = int(2 * hw / 0.30)
        for i in range(n + 1):
            x = -hw + 2 * hw * i / n
            bar(g, P, x - 0.050, y + h * 0.50, x + 0.050, y + h * 0.74, 0.0, out * 0.66, col, 0.004)
        face(g, P, [(-hw - out, y + h * 0.74, 0.0), (hw + out, y + h * 0.74, 0.0), (hw + out * 0.8, y + h * 0.74, out * 0.8), (-hw - out * 0.8, y + h * 0.74, out * 0.8)], (0, -1, 0), col, 0.6)


def tower(g, glass, t):
    trim = paint(PAINT, 23.0, 0.05, -9)
    low = paint(PAINT, 23.0, 0.10, FOOT)
    body = paint(S(0.875, 0.870, 0.835), 21.0, 0.05, FOOT)
    side = lambda w: {"w": Plane((TX - w, 0, 0), (0, 0, 1)), "s": Plane((TX, 0, w), (1, 0, 0)), "n": Plane((TX, 0, -w), (-1, 0, 0)), "e": Plane((TX + w, 0, 0), (0, 0, -1))}
    A, U = side(TW), side(UW)
    door = rect(-0.80, 0.34, 0.80, 3.05)
    high = gothic(0.0, 0.42, 4.55, 5.75)
    for k, P in A.items():
        holes = {"w": [door, box_of(high)], "e": []}.get(k, [box_of(gothic(0.0, 0.42, 2.0, 3.9))])
        y0 = FOOT + 0.13 if k != "e" else 4.0
        clapboard(g, P, rect(-TW, y0, TW, SHAFT), holes, body, EXPO, 20 + ord(k) % 7, seg=0.45)
        for x0, x1 in ((-TW - 0.050, -TW + 0.36), (TW - 0.36, TW + 0.050)):
            pilaster(g, P, x0, x1, FOOT + 0.10 if k != "e" else 4.0, SHAFT, trim)
        if k == "e":
            continue
        fieldstone(g, P, -TW - 0.05, TW + 0.05, -0.45, FOOT, ord(k), 0.0)
        for a, b in ([(-TW, -1.12), (1.12, TW)] if k == "w" else [(-TW, TW)]):
            bar(g.mat("fal"), P, a - 0.05 * (a == -TW), FOOT, b + 0.05 * (b == TW), FOOT + 0.14, 0.0, 0.055, low, 0.006)
            bar(g, P, a - 0.075 * (a == -TW), FOOT + 0.14, b + 0.075 * (b == TW), FOOT + 0.165, 0.0, 0.080, low, 0.007)
        o = high if k == "w" else gothic(0.0, 0.42, 2.0, 3.9)
        surround(g, P, o, trim)
        lights(g, glass, P, o, -0.12, 11 + ord(k), trim, (1, 3 if k == "w" else 5))
    crown(g, A.values(), TW, SHAFT, trim)
    y = SHAFT + 0.42
    tin_ = S(0.50, 0.52, 0.52)
    P = Plane((TX, y + 0.004, 0), (1, 0, 0), (0, 0, -1))
    face(t.mat("lemez"), P, rect_(-TW - 0.27, TW + 0.27), (0, 0, 1), lambda p: worn(mul(tin_, 0.9 + 0.2 * fbm(p, 2)), 0.3))
    # a railing round it, a ball on each of its corners
    r = TW - 0.02
    for sx in (-1, 1):
        for sz in (-1, 1):
            stick(g.mat("fal"), (TX + sx * r, y, sz * r), (TX + sx * r, y + 0.66, sz * r), 0.17, 0.17, (1, 0, 0), trim, 0.010, 9.0, (False, True))
            stick(g, (TX + sx * r, y + 0.66, sz * r), (TX + sx * r, y + 0.70, sz * r), 0.23, 0.23, (1, 0, 0), trim, 0.008)
            blob(g, (TX + sx * r, y + 0.80, sz * r), (0.095, 0.105, 0.095), lambda p, d_: trim(p), None, 14, 10, 0.0)
    for k, P in side(r).items():
        for v, w_, h_ in ((0.10, 0.060, 0.045), (0.55, 0.085, 0.055)):
            stick(g.mat("fal"), P(-r + 0.08, y + v, 0), P(r - 0.08, y + v, 0), w_, h_, P.n, trim, 0.004, 1.2, (False, False))
        n = 24
        for i in range(n):
            x = -r + 0.09 + (2 * r - 0.18) * (i + 0.5) / n
            stick(g, P(x, y + 0.12, 0), P(x, y + 0.53, 0), 0.036, 0.036, P.x, trim, 0.0, 9.0, (False, False))
    # the part with bell and clock
    arch = gothic(0.0, 0.62, y + 0.10, y + 0.78)
    for k, P in U.items():
        clapboard(g, P, rect(-UW, y, UW, UX), [box_of(arch)], body, EXPO, 40 + ord(k) % 7, seg=0.45)
        for x0, x1 in ((-UW - 0.045, -UW + 0.27), (UW - 0.27, UW + 0.045)):
            pilaster(g, P, x0, x1, y, 9.18, trim, 0.045)
            bar(g.mat("fal"), P, x0, 9.27, x1, UX, 0.0, 0.045, trim, 0.005)
        surround(g, P, arch, trim, 0.13, 0.045, deep=-0.20)
        bar(g.mat("fal"), P, -UW - 0.08, 9.18, UW + 0.08, 9.27, 0.0, 0.085, trim, 0.012)
        # the room of the bell from inside, a low railing in the opening
        Q = Plane(P(0, 0, -0.20), -P.x)
        inn = lambda p: mul(S(0.40, 0.36, 0.30), 0.8 + 0.25 * fbm(p, 2.0, 5.0))
        for a, b, c_, e in ((-UW, y, -0.62, 9.3), (0.62, y, UW, 9.3), (-0.62, arch[len(arch) // 2 + 1][1], 0.62, 9.3)):
            face(g.mat("beam"), Q, [(a, b, 0), (c_, b, 0), (c_, e, 0), (a, e, 0)], (0, 0, 1), inn)
        for i in range(9):
            x = -0.62 + 1.24 * (i + 0.5) / 9
            stick(g.mat("fal"), P(x, y + 0.10, -0.06), P(x, y + 0.40, -0.06), 0.034, 0.034, P.x, trim, 0.0, 9.0, (False, False))
        stick(g, P(-0.62, y + 0.42, -0.06), P(0.62, y + 0.42, -0.06), 0.075, 0.045, P.n, trim, 0.004, 9.0, (False, False))
        # a board of its own behind the clock
        ring = [(0.80 * math.cos(q), CLOCK + 0.80 * math.sin(q)) for q in np.linspace(0, TAU, 40, endpoint=False)]
        if k != "e":
            fret(g, P, ring, 0.0, 0.042, trim)
    for yy, n_ in ((y + 0.02, 1), (9.22, -1)):
        P = Plane((TX, yy, 0), (1, 0, 0), (0, 0, -1))
        face(g.mat("beam"), P, rect_(-UW + 0.02, UW - 0.02), (0, 0, n_), S(0.30, 0.25, 0.20))
    for z in (-0.62, 0.62):                       # the frame the bell hangs in
        beam(g, (TX - UW + 0.1, BELL + 0.06, z), (TX + UW - 0.1, BELL + 0.06, z), 0.18, 0.16, (0, 1, 0), z, S(0.30, 0.25, 0.20))
    crown(g, U.values(), UW, UX, trim, 0.24, 0.36)
    entrance(g, glass, A["w"], trim)
    steeple(t, UX + 0.36)


def rect_(a, b):
    return [(a, a, 0.0), (b, a, 0.0), (b, b, 0.0), (a, b, 0.0)]


def entrance(g, glass, W, trim):
    """Two red doors under a row of panes, between flat columns that carry a gable; three steps up to them."""
    door = rect(-0.80, 0.34, 0.80, 3.05)
    reveal(g, W, door, trim, d1=-0.24, foot=False)
    for k in (0, 1):
        panel_door(g, None, W.at(-0.80 + 0.80 * k, 0.34), 0.80, 2.18, -0.16, RED, 61.0 + k, False, 0.06, hand=-k, posts=(k == 0, k == 1))
    bar(g.mat("fal"), W, -0.80, 2.52, 0.80, 2.60, -0.24, -0.06, trim, 0.006)
    s0 = len(glass.f)
    q = rect(-0.78, 2.60, 0.78, 3.03)
    glass.mat("ablak").face([glass.vert(W(x, y, -0.15), (0.9, 0.41, 0.0, 1.0)) for x, y in q], [((x + 0.78) / 1.56, (y - 2.60) / 0.43 * 0.4) for x, y in q])
    glass.turn(s0, W.n)
    for i in range(6):
        x = -0.80 + 1.60 * i / 5
        bar(g, W, x - 0.016, 2.60, x + 0.016, 3.05, -0.17, -0.12, trim, 0.003)
    bar(g, W, -0.80, 3.01, 0.80, 3.05, -0.17, -0.12, trim, 0.003)
    for s in (-1, 1):
        pilaster(g, W, *sorted((s * 0.82, s * 1.10)), 0.34, 3.12, trim, 0.10)
    bar(g.mat("fal"), W, -1.12, 3.12, 1.12, 3.40, 0.0, 0.11, trim, 0.006)
    bar(g, W, -1.24, 3.40, 1.24, 3.46, 0.0, 0.24, trim, 0.010)
    top = 3.46 + 0.52
    face(g, W, [(-1.20, 3.46, 0.10), (1.20, 3.46, 0.10), (0.0, top, 0.10)], (0, 0, 1), trim)
    for s in (-1, 1):
        lath(g, W, (s * 1.26, 3.475), (0.0, top + 0.035), 0.075, 0.0, 0.25, trim, 0.008, 0.6, (True, False))
    for i in range(3):
        w, d, y = 3.0 - 0.52 * i, 1.02 - 0.32 * i, 0.10 + 0.105 * i
        for f in ((1, 1), (0, -1), (2, 1), (2, -1)):
            stone(g, (TX - TW - d / 2 + 0.03, y - 0.10, 0), (d, 0.20 if i else 0.3, w), None, STONE, 4.0 + i, 0.012, 0.10, face=f, moss=0.2)
    a = W(1.55, 2.62, 0.0)                        # what the lantern hangs from
    tube(g.mat("black"), spline([a, a + (-0.14, 0.13, 0), a + (-0.29, 0.10, 0), a + (-0.33, 0.0, 0)], 14), 0.012, 6, S(0.08, 0.08, 0.08), caps="flat")
    lathe(g, [(0.0, 0.012), (0.035, 0.010), (0.045, 0.0)], 12, S(0.08, 0.08, 0.08), a, rot((0, 0, 1), math.pi / 2), close=False)
    print("the lantern hangs at", (a + (-0.33, -0.02, 0)).round(3))


def steeple(t, y):
    """Eight sides of shingles from a square foot to a point; on its top a gilded snail turns with the wind."""
    r0, r1, y1 = UW + 0.20, 1.30, y + 1.05
    grey = lambda p: mul(mix(S(0.235, 0.245, 0.255), S(0.330, 0.325, 0.310), 0.5 + 0.8 * fbm((p[0] * 3, p[1] * 1.5, p[2] * 3), 1.2, 3)), 0.85 + 0.35 * fbm((p[0] * 7, p[1] * 7, p[2] * 7), 1.0, 9))
    c = np.array([TX, 0.0, 0.0])
    k = math.tan(math.pi / 8)
    tip = c + (0, TIP, 0)
    for i in range(8):
        a = TAU * i / 8
        n = np.array([math.cos(a), 0, math.sin(a)])
        x = np.cross((0, 1, 0), n)
        hw = r1 * k
        if i % 2 == 0:                            # the four that stand on the sides of the tower
            foot, wide = c + n * r0 + (0, y, 0), r0
            knee = c + n * r1 + (0, y1, 0)
            up = unit(knee - foot)
            P = Plane(foot, x, up)
            L = float(np.linalg.norm(knee - foot))
            shakes(t, P, [(-wide, 0.0), (wide, 0.0), (hw, L), (-hw, L)], (), grey, 0.175, (0.10, 0.20), i, "beam", 0.020, edge=False)
        else:                                     # and the four that grow out of its corners
            m = c + n * r1 + (0, y1, 0)
            foot = c + n * (r0 * math.sqrt(2)) + (0, y, 0)
            up = unit(m - foot)
            L = float(np.linalg.norm(m - foot))
            shakes(t, Plane(foot, x, up), [(0.0, 0.0), (hw, L), (-hw, L)], (), grey, 0.175, (0.10, 0.20), i + 20, "beam", 0.020, edge=False)
        m = c + n * r1 + (0, y1, 0)
        up = unit(tip - m)
        L = float(np.linalg.norm(tip - m))
        shakes(t, Plane(m, x, up), [(-hw, 0.0), (hw, 0.0), (0.012, L), (-0.012, L)], (), grey, 0.175, (0.10, 0.20), i + 40, "beam", 0.020, edge=False)
        # a strip of tin down each edge
        e = c + n * r1 + x * hw + (0, y1, 0)
        d = unit(n + unit(np.array([math.cos(a + TAU / 8), 0, math.sin(a + TAU / 8)])))
        stick(t.mat("lemez"), e + d * 0.018, tip + d * 0.018, 0.075, 0.022, np.cross(d, (0, 1, 0)), worn(S(0.33, 0.35, 0.36), 0.2), 0.0, 1.5, (False, False), 0.45)
    lathe(t.mat("lemez"), [(0.16, TIP - 0.75), (0.085, TIP - 0.10), (0.075, TIP + 0.05), (0.0, TIP + 0.06)], 16, worn(S(0.40, 0.42, 0.42), 0.2), c, close=False)
    # rod, ball, the four quarters, the snail
    y = TIP + 0.02
    rod(t.mat("iron"), c + (0, y, 0), c + (0, y + 1.42, 0), 0.020, None, 8, S(0.12, 0.11, 0.11))
    blob(t.mat("arany"), c + (0, y + 0.22, 0), (0.135, 0.135, 0.135), GOLD, None, 18, 12, 0.0)
    for i in range(4):
        d = np.array([math.cos(i * math.pi / 2), 0, math.sin(i * math.pi / 2)])
        rod(t.mat("iron"), c + (0, y + 0.55, 0), c + d * 0.42 + (0, y + 0.55, 0), 0.011, None, 6, S(0.12, 0.11, 0.11))
        blob(t.mat("arany"), c + d * 0.44 + (0, y + 0.55, 0), (0.032, 0.032, 0.032), GOLD, None, 10, 7, 0.0)
    M = rot((0, 1, 0), 0.55)
    o = c + (0, y + 0.86, 0)
    P = Plane(o, M[:, 0], (0, 1, 0))
    body = [(-0.62, 0.0), (0.30, 0.0), (0.46, 0.05), (0.52, 0.16), (0.56, 0.34), (0.66, 0.42), (0.62, 0.50), (0.50, 0.49), (0.42, 0.40), (0.36, 0.20), (0.24, 0.12), (-0.20, 0.11), (-0.45, 0.07)]
    fret(t, P, body, -0.013, 0.013, lambda p: GOLD, mat="arany")
    for x0, y0, x1_, y1_ in ((0.60, 0.48, 0.70, 0.64), (0.53, 0.48, 0.56, 0.66)):
        rod(t.mat("arany"), P(x0, y0), P(x1_, y1_), 0.010, None, 6, GOLD)
        blob(t, P(x1_, y1_), (0.022, 0.022, 0.022), GOLD, None, 8, 6, 0.0)
    m = P(-0.06, 0.36)
    lathe(t.mat("arany"), [(0.0, 0.055), (0.12, 0.050), (0.24, 0.028), (0.285, 0.0), (0.24, -0.028), (0.12, -0.050), (0.0, -0.055)], 28, lambda t_, k_, p: GOLD, m, M @ rot((1, 0, 0), math.pi / 2), close=False)
    for s in (1, -1):
        sp = [m + M @ np.array([math.cos(q) * r_, math.sin(q) * r_, s * (0.054 - r_ * 0.10)]) for q, r_ in ((TAU * 2.3 * i / 50 + 0.5, 0.26 * (1 - i / 50) ** 0.8 + 0.01) for i in range(50))]
        tube(t, sp, 0.013, 6, mul(GOLD, 0.8), caps="flat")
    print("top of the snail", round(float(m[1] + 0.29), 2))


def nave(g, glass, t):
    trim = paint(PAINT, 33.0, 0.05, -9)
    low = paint(PAINT, 33.0, 0.10, FOOT)
    body = paint(S(0.875, 0.870, 0.835), 31.0, 0.05, FOOT)
    e = 0.012
    L = NX1 - NX0
    k = 0.062
    under = lambda z: RIDGE - abs(z) * PITCH - k
    for sg in (1, -1):
        P = Plane((0, 0, sg * NZ), (sg, 0, 0))
        wins = [gothic(sg * (NX0 + L * (i + 0.5) / 3), 0.50, 1.35, 3.0) for i in range(3)]
        a, b = sorted((sg * NX0, sg * NX1))
        clapboard(g, P, rect(a + e, FOOT + 0.13, b - e, NP - 0.20), [box_of(o) for o in wins], body, EXPO, 50 + sg, seg=0.45)
        for i, o in enumerate(wins):
            surround(g, P, o, trim)
            lights(g, glass, P, o, -0.14, 21 + i + (sg > 0) * 5, trim, (1, 5))
        bar(g.mat("fal"), P, a, NP - 0.46, b, NP - 0.12, 0.0, 0.040, trim, 0.005)
        bar(g, P, a, NP - 0.50, b, NP - 0.46, 0.0, 0.070, trim, 0.010)
        wall_foot(g, P, a, b, low, 71 + sg)
        gutter(t, (NX0 + 0.05, NP - 0.36 * PITCH - 0.035, sg * (NZ + 0.36 + 0.082)), (NX1 + 0.28, NP - 0.36 * PITCH - 0.12, sg * (NZ + 0.36 + 0.082)), (0, 0, sg), 0.062, 3.0, S(0.80, 0.80, 0.77), 1.3)
        downpipe(t, (NX1 + 0.14, NP - 0.36 * PITCH - 0.17, sg * (NZ + 0.442)), (NX1 - 0.10, 0.0, sg * (NZ + 0.09)), (-0.24, 0, -sg * 0.352), 0.036, S(0.80, 0.80, 0.77), 3.0)
    for x, sg in ((NX1, 1), (NX0, -1)):
        P = Plane((x, 0, 0), (0, 0, -sg))
        gab = [(-NZ + e, FOOT + 0.13), (NZ - e, FOOT + 0.13), (NZ - e, NP - k), (0.0, under(0)), (-NZ + e, NP - k)]
        clapboard(g, P, gab, (), body, EXPO, 60 + sg, seg=0.45)
        h = k + 0.0875 * math.hypot(1, PITCH)
        for s in (-1, 1):
            lath(g.mat("fal"), P, (s * NZ, NP - h), (0.0, RIDGE - h), 0.175, 0.0, 0.034, trim, 0.005, 0.7, cut=(-s * PITCH, -s * PITCH))
            pilaster(g, P, *sorted((s * (NZ + 0.050), s * (NZ - 0.30))), FOOT + 0.10, NP - 0.14, trim)
            Q = Plane((0, 0, s * NZ), (s, 0, 0))
            pilaster(g, Q, *sorted((s * (x + sg * 0.050), s * (x - sg * 0.30))), FOOT + 0.10, NP - 0.46, trim)
        wall_foot(g, P, -NZ, NZ, low, 80 + sg)
    over = 0.36
    W = L + 0.60
    d = np.array([0.0, (NZ + over) * PITCH, -(NZ + over)])
    LL = float(np.linalg.norm(d))
    A = Slope((NX0 - 0.30, NP - over * PITCH, NZ + over), (1, 0, 0), d, W, LL, 0.05)
    B = Slope((NX1 + 0.30, NP - over * PITCH, -NZ - over), (-1, 0, 0), d * (1, 1, -1), W, LL, 0.05)
    roof(t, A, B, trim, 91, 0.72)
    # the chancel, a lower house of its own
    CR = CP + CZ * PITCH
    P = Plane((CX, 0, 0), (0, 0, -1))
    o = gothic(0.0, 0.46, 1.45, 2.65)
    clapboard(g, P, [(-CZ + e, FOOT + 0.13), (CZ - e, FOOT + 0.13), (CZ - e, CP - k), (0.0, CR - k), (-CZ + e, CP - k)], [box_of(o)], body, EXPO, 65, seg=0.45)
    surround(g, P, o, trim)
    lights(g, glass, P, o, -0.14, 44, trim, (1, 4))
    h = k + 0.07 * math.hypot(1, PITCH)
    for s in (-1, 1):
        lath(g.mat("fal"), P, (s * CZ, CP - h), (0.0, CR - h), 0.140, 0.0, 0.034, trim, 0.005, 0.7, cut=(-s * PITCH, -s * PITCH))
        bar(g, P, *mm(s * (CZ + 0.04), s * (CZ - 0.16), FOOT + 0.10, CP - 0.10), 0.0, 0.040, trim, 0.005)
        Q = Plane((0, 0, s * CZ), (s, 0, 0))
        clapboard(g, Q, rect(min(s * NX1, s * (CX - e)), FOOT + 0.13, max(s * NX1, s * (CX - e)), CP - 0.14), (), body, EXPO, 66 + s, seg=0.45)
        bar(g.mat("fal"), Q, *mm(s * (CX + 0.04), s * (CX - 0.16), FOOT + 0.10, CP - 0.10), 0.0, 0.040, trim, 0.005)
        bar(g, Q, *mm(s * NX1, s * CX, CP - 0.30, CP - 0.10), 0.0, 0.034, trim, 0.005)
        wall_foot(g, Q, *sorted((s * NX1, s * CX)), low, 95 + s)
    wall_foot(g, P, -CZ, CZ, low, 97)
    over = 0.28
    W = CX - NX1 + 0.28
    d = np.array([0.0, (CZ + over) * PITCH, -(CZ + over)])
    LL = float(np.linalg.norm(d))
    A = Slope((NX1, CP - over * PITCH, CZ + over), (1, 0, 0), d, W, LL, 0.01)
    B = Slope((NX1 + W, CP - over * PITCH, -CZ - over), (-1, 0, 0), d * (1, 1, -1), W, LL, 0.01)
    roof(t, A, B, trim, 95, 0.52)
    brick_chimney(t, (NX1 - 1.0, 1.15), 0.50, 0.50, RIDGE - 1.9, RIDGE + 0.55, 8)
    flashing(t, (NX1 - 1.0, 1.15), 0.50, 0.50, lambda z: RIDGE - abs(z) * PITCH)


def mm(x0, x1, y0, y1):
    return min(x0, x1), y0, max(x0, x1), y1


def wall_foot(g, P, a, b, low, seed):
    fieldstone(g, P, a - 0.02, b + 0.02, -0.45, FOOT, seed, 0.0)
    bar(g.mat("fal"), P, a - 0.05, FOOT, b + 0.05, FOOT + 0.14, 0.0, 0.050, low, 0.006)
    bar(g, P, a - 0.075, FOOT + 0.14, b + 0.075, FOOT + 0.165, 0.0, 0.078, low, 0.007)


def roof(t, A, B, trim, seed, reach):
    slate = S(0.285, 0.290, 0.300)
    for i, P in enumerate((A, B)):
        shingles(t, P, seed + i, moss=0.06 + 0.12 * i, tone=slate)
    caps(t, A, B, seed, tone=slate)
    eaves(t, A, B, trim, reach=reach)


STROKES = {"I": [((0, 0), (0, 1))], "V": [((-0.36, 1), (0, 0)), ((0.36, 1), (0, 0))], "X": [((-0.36, 0), (0.36, 1)), ((0.36, 0), (-0.36, 1))]}
WIDE = {"I": 0.34, "V": 0.86, "X": 0.86}


def ora():
    g = Geo()
    R = 0.60
    ink = S(0.055, 0.050, 0.055)
    face = lambda t, k, p: mix(mul(S(0.90, 0.875, 0.79), 0.93 + 0.10 * fbm(p, 3, 2)), S(0.52, 0.40, 0.26), 0.35 * smooth(0.25, 0.55, fbm((p[0], p[2] * 0.5, 1), 4, 3)))
    M = rot((1, 0, 0), math.pi / 2)
    lathe(g.mat("painted_steel"), [(R, 0.0), (R, 0.018), (R * 0.97, 0.022), (R * 0.40, 0.026), (0.0, 0.027)], 48, face, (0, 0, 0), M, close=False)
    lathe(g.mat("arany"), [(R - 0.012, 0.018), (R - 0.004, 0.044), (R + 0.022, 0.052), (R + 0.046, 0.040), (R + 0.052, 0.0)], 48, GOLD, (0, 0, 0), M, close=False)
    for r_, w in ((R * 0.915, 0.006), (R * 0.645, 0.006)):
        lathe(g.mat("painted_steel"), [(r_ - w, 0.0245), (r_ - w, 0.0262), (r_ + w, 0.0262), (r_ + w, 0.0245)], 48, ink, (0, 0, 0), M, close=False)
    for i in range(60):
        a = TAU * i / 60
        d = np.array([math.sin(a), math.cos(a), 0])
        w = 0.020 if i % 5 == 0 else 0.008
        box(g.mat("painted_steel"), d * R * 0.885 + (0, 0, 0.0235), (w, 0.030, 0.006), 0.001, rot((0, 0, 1), -a), ink)
    for h, num in enumerate(("XII", "I", "II", "III", "IIII", "V", "VI", "VII", "VIII", "IX", "X", "XI")):
        a = TAU * h / 12
        d = np.array([math.sin(a), math.cos(a), 0])
        e = np.array([math.cos(a), -math.sin(a), 0])
        H, k = 0.115, 0.115
        W = sum(WIDE[c] for c in num) * k
        x = -W / 2
        for c in num:
            x += WIDE[c] * k / 2
            for j, (p, q) in enumerate(STROKES[c]):
                p0 = d * (R * 0.78 + (p[1] - 0.5) * H) + e * (x + p[0] * k) + (0, 0, 0.0250)
                p1 = d * (R * 0.78 + (q[1] - 0.5) * H) + e * (x + q[0] * k) + (0, 0, 0.0250)
                m = unit(p1 - p0)
                M_ = np.stack([np.cross(m, (0, 0, 1)), m, np.array([0, 0, 1.0])], axis=1)
                box(g, (p0 + p1) / 2, ((0.020 if (c == "I" or j == (0 if c == "V" else 1)) else 0.009), np.linalg.norm(p1 - p0) + 0.006, 0.006), 0.001, M_, ink)
            x += WIDE[c] * k / 2
    out = [build("templom_ora", g, 40.0)]
    for name, L, w, z in (("templom_mutato_o", 0.315, 0.036, 0.040), ("templom_mutato_p", 0.480, 0.024, 0.052)):
        g = Geo()
        P = [(-w * 0.55, -0.11), (w * 0.55, -0.11), (w * 0.45, 0.0), (w * 0.50, L * 0.55), (w * 1.55, L * 0.68), (w * 0.9, L * 0.80), (0.0, L), (-w * 0.9, L * 0.80), (-w * 1.55, L * 0.68), (-w * 0.50, L * 0.55), (-w * 0.45, 0.0)]
        for s in (1, -1):
            s0 = len(g.f)
            c = g.mat("black").vert((0, L * 0.4, z + s * 0.004), ink)
            ids = [g.vert((x, y, z + s * 0.004), ink) for x, y in P]
            for i in range(len(P)):
                g.face((c, ids[i], ids[(i + 1) % len(P)]))
            g.turn(s0, (0, 0, s))
        lathe(g.mat("arany"), [(0.0, z + 0.012), (0.022, z + 0.010), (0.030, z - 0.004)], 14, GOLD, (0, 0, 0), M, close=False)
        out.append(build(name, g, 30.0))
    return out


def harang():
    g = Geo()
    bronze = lambda t, k, p: mix(mul(S(0.46, 0.33, 0.17), 0.85 + 0.25 * fbm(p, 4)), S(0.24, 0.40, 0.33), 0.45 * smooth(-0.1, 0.5, fbm(p, 2.4, 3)))
    prof = [(0.0, -0.10), (0.16, -0.10), (0.22, -0.13), (0.25, -0.20), (0.27, -0.36), (0.32, -0.54), (0.40, -0.68), (0.475, -0.78), (0.485, -0.82), (0.455, -0.825), (0.38, -0.72), (0.29, -0.54), (0.23, -0.22), (0.0, -0.16)]
    lathe(g.mat("arany"), prof, 36, bronze, close=False)
    for y, r_ in ((-0.215, 0.262), (-0.62, 0.372), (-0.655, 0.392)):
        lathe(g, [(r_ - 0.012, y - 0.010), (r_ + 0.008, y - 0.006), (r_ + 0.008, y + 0.006), (r_ - 0.012, y + 0.010)], 36, bronze, close=False)
    for i in range(6):
        a = TAU * i / 6
        tube(g, spline([(0.10 * math.cos(a), -0.11, 0.10 * math.sin(a)), (0.13 * math.cos(a), -0.03, 0.13 * math.sin(a)), (0.03 * math.cos(a), 0.03, 0.03 * math.sin(a))], 8), 0.022, 7, bronze(0, 0, (a, 0, 0)), caps="flat")
    beam(g, (0, 0.10, -0.66), (0, 0.10, 0.66), 0.20, 0.17, (0, 1, 0), 3, S(0.30, 0.24, 0.18))
    for z in (-0.10, 0.10):
        tube(g.mat("iron"), [(-0.105, 0.0, z), (-0.105, 0.215, z), (0.105, 0.215, z), (0.105, 0.0, z)], 0.014, 6, S(0.18, 0.15, 0.13), caps="flat")
    rod(g.mat("iron"), (0, -0.12, 0), (0, -0.74, 0), 0.016, None, 8, S(0.18, 0.15, 0.13))
    blob(g, (0, -0.76, 0), (0.060, 0.080, 0.060), S(0.18, 0.15, 0.13), None, 12, 8, 0.0)
    return [build("templom_harang", g, 40.0)]


def templom():
    g, glass, t = Geo(), Geo(), Geo()
    tower(g, glass, t)
    nave(g, glass, t)
    return [build("templom", g, 45.0), build("templom_teto", t, 40.0), build("templom_uveg", glass, 30.0, recalc=False)]


ALL = [templom, ora, harang]


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    done = []
    for fn in ALL:
        if not ONLY or fn.__name__ in ONLY:
            done += fn()
    names = {o.name: o for o in done}
    if "templom" in names:
        bake_ao([names["templom"]], 0.8, 24, 0.7, 0.25, others=[names["templom_teto"]])
        bake_ao([names["templom_teto"]], 0.7, 12, 0.6, 0.3, others=[names["templom"]])
    if "templom_harang" in names:
        bake_ao([names["templom_harang"]], 0.7, 20, 0.3, 0.25)
    for o in done:
        print("part %-18s %6d tris  %s" % (o.name, tris(o), [m.name for m in o.data.materials]))
    export(OUT, done)
    print("exported", OUT)


if __name__ == "__main__":
    main()
