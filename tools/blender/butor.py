"""Furniture for the village's houses, one part each, so that every house can be furnished in its own way
(scripts/valley_homes.gd says which stands where).

  blender -b --python butor.py -- OUT.glb [name …]

All of it is made for our people, who are 1.34 m tall. A part stands with its foot at y = 0; what belongs
against a wall has its back at z = 0 and looks along +z, the rest stands round the origin. What hangs on a wall
is modelled at its height above the floor. The painted wood ("deszka") is white: the game gives it its colour.
"""
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy  # noqa: E402
import numpy as np  # noqa: E402
from aprosag import bell  # noqa: E402
from epulet import Plane, stone  # noqa: E402
from pics import picture  # noqa: E402
from pince_butor import preserve, spud, zsakok  # noqa: E402,F401
from rooms import LINEN, MOSS, MUSTARD, NAVY, OAK, PINE, RED, WALNUT, basket, bulb, candle, clock, leaves, tone  # noqa: E402
from shapes import S, TAU, Geo, bake_ao, board, box, build, edge_dist, export, fbm, lathe, lay, loft, mesh2d, mix, mul, rod, rot, rrect, screw, smooth, spline, tris, tube, turned, unit, worn  # noqa: E402
from shed import beam, iron, log, slab, straw_hat  # noqa: E402
from soft import curtain, cushion, drape, fringe, on_hook, pillow, rag_rug, rail, sheet  # noqa: E402
from usa import brickwork, fieldstone  # noqa: E402
from things import BRASS, FACE_Z, book, cab_door, flowerpot, jar, kettle, ladle, moka, mug, pan, pencil, placed, planks, plate, ry  # noqa: E402

ARGS = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else ["butor.glb"]
OUT, ONLY = ARGS[0], ARGS[1:]
WHITE = S(0.92, 0.92, 0.90)
CREAM = S(0.90, 0.86, 0.74)
TIN = S(0.50, 0.51, 0.52)
BRICK = S(0.60, 0.31, 0.21)
ENAMEL = S(0.90, 0.90, 0.86)
GREY = S(0.44, 0.42, 0.40)
ROOFBEAM = 1.70                          # how high over the floor the lamps' upper end is, see cord()
R90 = rot((0, 1, 0), math.pi / 2)


def used(c, w):
    """Worn, but indoors."""
    return worn(c, w * 0.42)


def painted(col, seed=0.0, k=1.0):
    return lambda q, x, p: mul(col, k * (1 + 0.05 * fbm(p, 5, seed)))


def plank(g, a, b, w, t, side, col=WHITE, seed=0.0, n=2, wear=0.30, bev=0.004, mat="deszka"):
    board(g.mat(mat), a, b, w, t, side, painted(col, seed), bev, n, 0.0, seed, ends=0.95, wear=wear * 0.42)


def leg(g, at, h, r=0.032, col=WHITE, mat="deszka", seed=0.0, sq=0.0):
    """A turned table leg: a square head, a vase and a foot."""
    x, z = at
    turned(g.mat(mat), (x, 0.0, z), (x, h, z), [(0, r * 0.55), (0.03, r * 0.72), (0.08, r * 0.50), (0.12, r * 0.78), (0.17, r * 0.52), (0.40, r * 0.86), (0.60, r * 0.98), (0.68, r * 0.62), (0.71, r * 0.95), (0.75, r * 0.62), (0.78, r * 1.0), (1.0, r * 1.0)], 14, lambda t, k, p: used(mul(col, 1 + 0.05 * fbm(p, 9, seed)), 0.25))


# ------------------------------------------------------------------ table, chairs

TW, TD, TH = 1.12, 0.68, 0.585


def asztal():
    g = Geo()
    planks(g, -TW / 2, TW / 2, -TD / 2, TD / 2, TH, 0.034, 5, tone(PINE, 0.14), "wood", 0.006, "x", 7, 3.0)
    for sx in (-1, 1):
        for sz in (-1, 1):
            leg(g, (sx * (TW / 2 - 0.085), sz * (TD / 2 - 0.075)), TH - 0.034, 0.036)
        plank(g, (sx * (TW / 2 - 0.085), TH - 0.088, -TD / 2 + 0.10), (sx * (TW / 2 - 0.085), TH - 0.088, TD / 2 - 0.10), 0.108, 0.020, (0, 1, 0), seed=sx)
    for sz in (-1, 1):
        plank(g, (-TW / 2 + 0.11, TH - 0.088, sz * (TD / 2 - 0.075)), (TW / 2 - 0.11, TH - 0.088, sz * (TD / 2 - 0.075)), 0.108, 0.020, (0, 1, 0), seed=3 + sz, n=4)
    plank(g, (-0.20, TH - 0.090, TD / 2 - 0.063), (0.20, TH - 0.090, TD / 2 - 0.063), 0.078, 0.014, (0, 1, 0), mul(WHITE, 0.94), 8.0)
    lathe(g.mat("wood"), [(0.0, 0.0), (0.008, 0.0), (0.007, 0.010), (0.017, 0.018), (0.013, 0.027), (0.0, 0.029)], 16, WALNUT, (0, TH - 0.090, TD / 2 - 0.056), FACE_Z, close=False)
    return [build("asztal", g, 45.0)]


def terito():
    """A gingham table cloth, its corners hanging in folds."""
    g = Geo()
    hw, hd, drop = TW / 2 + 0.012, TD / 2 + 0.012, 0.155
    y0 = TH + 0.004

    def fn(u, v):
        x, z = (u - 0.5) * 2 * (hw + drop), (v - 0.5) * 2 * (hd + drop)
        ox, oz = max(0.0, abs(x) - hw), max(0.0, abs(z) - hd)
        sx, sz = math.copysign(1, x), math.copysign(1, z)
        px, pz = min(abs(x), hw), min(abs(z), hd)
        if ox > 0 and oz > 0:             # the corner: it hangs down in one fold
            o = math.hypot(ox, oz)
            a = math.atan2(oz, ox)
            k = 0.030 * math.sin(a * 2) * o / drop
            return (sx * (px + 0.016 + k), y0 - min(o, drop * 1.25), sz * (pz + 0.016 + k))
        o = max(ox, oz)
        w = 0.012 * math.sin((x if oz > 0 else z) * 17 + 1.3) * smooth(0.0, drop, o)
        e = 0.014 * smooth(0.0, 0.03, o) + w
        return (sx * (px + (e if ox > 0 else 0)), y0 - o + 0.0012 * fbm((x * 3, z * 3, 0), 3, 5), sz * (pz + (e if oz > 0 else 0)))
    sheet(g, fn, 104, 74, lambda p, u, v, side: mul(WHITE, 1.04 + 0.05 * fbm(((u - 0.5) * 3, (v - 0.5) * 2, 0), 4, 2)), 0.0022, "kockas", lambda u, v: (u * 2 * (hw + drop), v * 2 * (hd + drop)))
    return [build("terito", g, 60.0)]


def szek():
    """A farm kitchen chair: a plank seat hollowed for sitting, turned legs with stretchers between them, and
    spindles under a bent crest rail."""
    g = Geo()
    hs, d = 0.340, 0.320
    half = [(0.0, d / 2), (0.110, d / 2 - 0.002), (0.160, d / 2 - 0.028), (0.172, d / 2 - 0.080), (0.160, -0.020), (0.138, -d / 2 + 0.040), (0.112, -d / 2 + 0.006), (0.0, -d / 2)]
    P = [(float(a), float(b)) for a, b in spline(half, 22)]
    loop = P + [(-a, b) for a, b in P[::-1][1:-1]]
    c = lambda p, *a: used(mul(WHITE, 1 + 0.05 * fbm(p, 6, 1)), 0.24)
    X, Z = np.meshgrid(np.linspace(-0.15, 0.15, 11), np.linspace(-0.14, 0.14, 11))
    m = mesh2d(loop, [], list(zip(X.ravel(), Z.ravel())), (), 0.014)
    ed = {(float(a), float(b)): float(e) for (a, b), e in zip(m[0], edge_dist(m[0], loop))}

    def top(x, z):                        # a hollow for either leg, the edge rolled over
        e = ed[(x, z)]
        k = math.exp(-((abs(x) - 0.062) / 0.050) ** 2 - ((z - 0.005) / 0.085) ** 2) * 0.009
        return hs - k * smooth(0.0, 0.03, e) - 0.005 * (1 - smooth(0.0, 0.008, e))
    g.mat("deszka")
    f0 = len(g.f)
    lay(g, m, lambda x, z: (x, top(x, z), z), c)
    g.turn(f0, (0, 1, 0))
    f0 = len(g.f)
    lay(g, m, lambda x, z: (x * 0.94, hs - 0.034, z * 0.94), lambda p, x, z: mul(WHITE, 0.72))
    g.turn(f0, (0, -1, 0))
    f0 = len(g.f)
    loft(g, [[(x * k, hs - y, z * k) for x, z in loop] for y, k in ((0.005, 1.0), (0.012, 1.012), (0.022, 0.995), (0.034, 0.94))], lambda p, i, k: used(mul(WHITE, (0.98, 0.95, 0.90, 0.80)[i]), 0.35))
    g.turn(f0, lambda q: (q[0], 0, q[2]))
    # the legs and what holds them apart
    prof = [(0, 0.0100), (0.10, 0.0125), (0.30, 0.0160), (0.36, 0.0115), (0.39, 0.0165), (0.42, 0.0115), (0.62, 0.0185), (0.84, 0.0125), (0.88, 0.0170), (0.92, 0.0120), (1, 0.0125)]
    ft = lambda sx, sz: np.array([sx * 0.152, 0.0, 0.150 if sz > 0 else -0.158])
    hd = lambda sx, sz: np.array([sx * 0.104, hs - 0.022, 0.098 if sz > 0 else -0.092])
    q = lambda t, k, p: used(mul(WHITE, 1 + 0.05 * fbm(p, 9, 2)), 0.30)
    for sx in (-1, 1):
        for sz in (-1, 1):
            turned(g, ft(sx, sz), hd(sx, sz), prof, 12, q)
        a, b = (ft(sx, s) * 0.62 + hd(sx, s) * 0.38 for s in (-1, 1))
        turned(g, a, b, [(0, 0.0070), (0.35, 0.0095), (0.5, 0.0130), (0.65, 0.0095), (1, 0.0070)], 10, q)
    a, b = ((ft(sx, -1) + ft(sx, 1)) / 2 * 0.62 + (hd(sx, -1) + hd(sx, 1)) / 2 * 0.38 for sx in (-1, 1))
    turned(g, a, b, [(0, 0.0070), (0.30, 0.0095), (0.44, 0.0095), (0.5, 0.0140), (0.56, 0.0095), (0.70, 0.0095), (1, 0.0070)], 10, q)
    # the back
    s0 = len(g.v)
    bend = lambda x: -0.026 * (1 - (x / 0.165) ** 2)
    for sx in (-1, 1):
        turned(g, (sx * 0.112, 0.0, 0.004), (sx * 0.146, 0.345, bend(0.146)), [(0, 0.0105), (0.10, 0.0125), (0.16, 0.0095), (0.20, 0.0140), (0.24, 0.0095), (0.55, 0.0130), (0.90, 0.0095), (1, 0.0085)], 12, q)
    for i in range(5):
        x = (i - 2) * 0.046
        turned(g, (x * 0.86, 0.0, -0.012 + 0.004 * abs(i - 2)), (x * 1.10, 0.345, bend(x * 1.1)), [(0, 0.0062), (0.30, 0.0098), (0.42, 0.0085), (1, 0.0052)], 9, q)
    rows = []
    for x in np.linspace(-0.176, 0.176, 19):
        k = 1 - (x / 0.176) ** 2
        lo, hi = 0.332 + 0.010 * (1 - k), 0.394 + 0.020 * k ** 0.6
        if abs(x) > 0.17:
            lo, hi = lo + 0.014, hi - 0.012
        t = 0.0085
        rows.append([(x, y, bend(x) + z) for y, z in ((lo, -t * 0.6), (lo - 0.002, 0.0), (lo, t * 0.6), (lo + 0.008, t), (hi - 0.010, t), (hi - 0.002, t * 0.6), (hi, 0.0), (hi - 0.002, -t * 0.6), (hi - 0.010, -t), (lo + 0.008, -t))])
    f0 = len(g.f)
    loft(g, rows, lambda p, i, k: used(mul(WHITE, 1 + 0.05 * fbm(p, 6, 4)), 0.34), caps=(True, True))
    g.turn(f0, lambda q: (q[0] * 0.2, q[1] - 0.365, (q[2] - bend(q[0])) * 4))
    g.move(rot((1, 0, 0), -0.20), (0, hs - 0.004, -d / 2 + 0.032), s0)
    return [build("szek", g, 45.0)]


def hokedli():
    g = Geo()
    h, w = 0.335, 0.300
    planks(g, -w / 2, w / 2, -w / 2, w / 2, h, 0.022, 2, lambda s: painted(WHITE, s), "deszka", 0.005, "x", 2, 1.0, wear=0.17)
    for sx in (-1, 1):
        for sz in (-1, 1):
            plank(g, (sx * 0.128, 0, sz * 0.128), (sx * 0.110, h - 0.022, sz * 0.110), 0.034, 0.034, (1, 0, 0), seed=sx + sz * 2)
        plank(g, (sx * 0.112, h - 0.060, -0.10), (sx * 0.112, h - 0.060, 0.10), 0.062, 0.016, (0, 1, 0), seed=5 + sx)
        plank(g, (-0.10, h - 0.060, sx * 0.112), (0.10, h - 0.060, sx * 0.112), 0.062, 0.016, (0, 1, 0), seed=7 + sx)
    return [build("hokedli", g, 45.0)]


def pad_belso():
    """A long bench against the wall with a carved back."""
    g = Geo()
    L, h = 1.20, 0.330
    planks(g, -L / 2, L / 2, 0.04, 0.36, h, 0.026, 2, lambda s: painted(WHITE, s), "deszka", 0.005, "x", 5, 2.0, wear=0.18)
    for sx in (-1, 1):
        for z in (0.07, 0.32):
            plank(g, (sx * (L / 2 - 0.07), 0, z), (sx * (L / 2 - 0.07), h - 0.02, z), 0.045, 0.045, (1, 0, 0), seed=sx + z)
        plank(g, (sx * (L / 2 - 0.07), h, 0.045), (sx * (L / 2 - 0.07), 0.70, 0.010), 0.045, 0.030, (1, 0, 0), seed=3 + sx)
        plank(g, (sx * (L / 2 - 0.05), 0.50, 0.02), (sx * (L / 2 - 0.05), 0.47, 0.32), 0.045, 0.024, (1, 0, 0), seed=5 + sx)
        plank(g, (sx * (L / 2 - 0.05), h, 0.31), (sx * (L / 2 - 0.05), 0.475, 0.31), 0.032, 0.026, (1, 0, 0), seed=6 + sx)
    plank(g, (-L / 2 + 0.03, 0.655, 0.014), (L / 2 - 0.03, 0.655, 0.014), 0.105, 0.020, (0, 1, 0), seed=9, n=6)
    plank(g, (-L / 2 + 0.05, 0.445, 0.030), (L / 2 - 0.05, 0.445, 0.030), 0.055, 0.016, (0, 1, 0), seed=10, n=6)
    for i in range(9):
        x = -L / 2 + 0.16 + i * (L - 0.32) / 8
        turned(g.mat("deszka"), (x, 0.468, 0.030), (x, 0.608, 0.018), [(0, 0.008), (0.3, 0.015), (0.5, 0.009), (0.7, 0.015), (1, 0.008)], 10, WHITE)
    for i, (x, c, p) in enumerate(((-0.36, RED, LINEN), (0.02, NAVY, LINEN), (0.38, MUSTARD, RED))):
        cushion(g, 0.30, 0.26, 0.045, c, p, (x, h + 0.024, 0.205), None, 0.014, [(0, 0)], 3 + i, step=0.05)
    return [build("pad_belso", g, 45.0)]


# ------------------------------------------------------------------ the bed

def quilt(g, fn, nx, ny, pattern, k=4, puff=0.007, edge=None, seed=1, mat="vaszon"):
    """Patchwork over the surface fn(u, v) (0..1 each): nx by ny patches, each a little cushion of its own.
    pattern(i, j) -> (colour, other colour, 0 whole / 1 cut along (0,0)-(1,1) / 2 cut along (1,0)-(0,1)); a cut
    patch has the first colour in its upper half. edge: the binding round it."""
    rnd = random.Random(seed)
    e = 1e-3

    def place(u, v, h):
        p = np.asarray(fn(u, v), float)
        du = np.asarray(fn(min(1, u + e), v), float) - np.asarray(fn(max(0, u - e), v), float)
        dv = np.asarray(fn(u, min(1, v + e)), float) - np.asarray(fn(u, max(0, v - e)), float)
        return p + unit(np.cross(du, dv)) * h
    for i in range(nx):
        for j in range(ny):
            A, B, cut = pattern(i, j)
            tones = [mul(A, rnd.uniform(0.90, 1.06)), mul(B, rnd.uniform(0.90, 1.06))]
            ids = {}

            def vert(side, a, b, i=i, j=j, ids=ids, tones=tones, cut=cut):
                key = (side, a, b)
                if key not in ids:
                    x, y = a / k, b / k
                    # how far from the seams
                    d = min(x, 1 - x, y, 1 - y)
                    if cut:
                        d = min(d, abs(x - y) / 1.42 if cut == 1 else abs(x + y - 1) / 1.42)
                    h = puff * (1 - math.exp(-d / 0.13))
                    u, v = (i + x) / nx, (j + y) / ny
                    ids[key] = g.vert(place(u, v, h), mul(tones[side], (0.80 + 0.20 * smooth(0.0, 0.16, d)) * (1 + 0.05 * fbm((u * 9, v * 9, seed), 2, seed))))
                return ids[key]
            g.mat(mat)
            uv = lambda a, b, i=i, j=j: ((i + a / k) * 0.08, (j + b / k) * 0.08)
            for a in range(k):
                for b in range(k):
                    q = [(a, b), (a + 1, b), (a + 1, b + 1), (a, b + 1)]
                    if cut == 1 and a == b:
                        parts = ((0, (q[0], q[1], q[2])), (1, (q[0], q[2], q[3])))
                    elif cut == 2 and a + b == k - 1:
                        parts = ((0, (q[0], q[1], q[3])), (1, (q[1], q[2], q[3])))
                    else:
                        parts = ((0 if not cut else (0 if (b < a if cut == 1 else a + b < k - 1) else 1), q),)
                    for side, l in parts:
                        g.face([vert(side, *p) for p in l], [uv(*p) for p in l])
                        g.set[len(g.f) - 1] = True
    if edge is not None:
        n = 26
        rim = [(t / n, 0.0) for t in range(n)] + [(1.0, t / n) for t in range(n)] + [(1 - t / n, 1.0) for t in range(n)] + [(0.0, 1 - t / n) for t in range(n)]
        tube(g, [place(u, v, 0.001) for u, v in rim], 0.0062, 6, edge, closed=True)


QUILT = {"r": S(0.62, 0.12, 0.10), "b": S(0.13, 0.23, 0.42), "g": S(0.24, 0.38, 0.25), "y": S(0.78, 0.55, 0.18), "w": S(0.90, 0.87, 0.78), "c": S(0.80, 0.72, 0.56)}


def pinwheels(i, j):
    """Windmills of two colours, plain squares between them."""
    bi, bj = i // 2, j // 2
    if (bi + bj) % 2:
        return QUILT["c" if (i + j) % 2 else "w"], QUILT["w"], 0
    c = QUILT["rbgy"[(bi * 3 + bj) % 4]]
    x, y = i % 2, j % 2
    return {(0, 0): (c, QUILT["w"], 2), (1, 0): (QUILT["w"], c, 1), (1, 1): (QUILT["w"], c, 2), (0, 1): (c, QUILT["w"], 1)}[(x, y)]


def agy():
    """A spindle bed, its back against the wall, the head to the left (-x), under a patchwork quilt."""
    g = Geo()
    L, W = 1.60, 0.80
    q = lambda t, k, p: used(mul(WHITE, 1 + 0.05 * fbm(p, 7, 2)), 0.25)

    def spool(a, b, r, n, seg=10):
        """Turned like beads on a string, as they did it by the yard."""
        P = [(0.0, r * 0.62)]
        for i in range(n):
            for t, k in ((0.15, 0.86), (0.5, 1.0), (0.85, 0.86), (1.0, 0.60)):
                P.append(((i + t) / n, r * k))
        turned(g.mat("deszka"), a, b, P, seg, q)
    for sx, H in ((-1, 0.86), (1, 0.62)):
        x = sx * (L / 2 - 0.02)
        for z in (0.03, W - 0.03):
            turned(g.mat("deszka"), (x, 0, z), (x, H, z), [(0, 0.020), (0.05, 0.029), (0.08, 0.021), (0.11, 0.030), (0.52, 0.030), (0.55, 0.020), (0.58, 0.029), (0.66, 0.021), (0.80, 0.027), (0.84, 0.018), (0.87, 0.026), (0.89, 0.020), (0.92, 0.033), (0.955, 0.038), (0.985, 0.026), (1.0, 0.004)], 16, q)
        spool((x, H - 0.135, 0.05), (x, H - 0.135, W - 0.05), 0.021, 15, 12)
        spool((x, 0.400, 0.05), (x, 0.400, W - 0.05), 0.017, 15, 10)
        for i in range(7):
            z = 0.03 + (W - 0.06) * (i + 1) / 8
            spool((x, 0.410, z), (x, H - 0.145, z), 0.0125, 7 if sx < 0 else 4, 9)
        plank(g, (x, 0.235, 0.05), (x, 0.235, W - 0.05), 0.150, 0.024, (0, 1, 0), seed=3 + sx, n=3)
    for z in (0.03, W - 0.03):
        plank(g, (-L / 2 + 0.03, 0.235, z), (L / 2 - 0.03, 0.235, z), 0.150, 0.024, (0, 1, 0), seed=z, n=6)
    cushion(g, L - 0.10, W - 0.075, 0.130, LINEN, mul(LINEN, 0.92), (0, 0.330, W / 2), None, 0.020, (), 4, step=0.07)
    # the sheet turned back over the quilt, and the quilt itself: across the bed and down its front
    x0, x1, yb = -0.300, L / 2 - 0.065, 0.424
    down = 0.185
    long = (W - 0.045) + down

    def lie(u, v):
        x, s = x0 + (x1 - x0) * u, v * long
        z, y = 0.030 + s, yb
        r = 0.045
        turn = W + 0.006 - r - 0.030
        if s > turn:                      # over the edge
            a = min((s - turn) / r, math.pi / 2)
            rest = max(0.0, s - turn - r * math.pi / 2)
            z, y = 0.030 + turn + r * math.sin(a), yb - r * (1 - math.cos(a)) - rest
            z += 0.007 * (1 + math.sin(u * 31 + 1)) * smooth(0.0, 0.12, rest)
        y += 0.012 * math.exp(-((z - W * 0.5) / 0.26) ** 2) + 0.004 * math.sin(u * 13 + v * 4)
        y -= 0.030 * smooth(0.93, 1.0, u)
        return (x, y, z)
    s0 = len(g.f)
    quilt(g, lie, 12, 10, pinwheels, 4, 0.0075, QUILT["r"], 3)
    g.turn(s0, lambda p: (0.0, max(0.0, p[1] - 0.36) * 9 + 0.02, max(0.0, p[2] - W + 0.06) * 9))
    s0 = len(g.v)
    sheet(g, lambda u, v: (x0 - 0.070 + 0.150 * u, lie(0.02, v)[1] + 0.0135 + 0.004 * math.sin(u * math.pi) + 0.0015 * math.sin(v * 21), lie(0.02, v)[2] + (0.010 if v > 0.75 else 0.0)), 8, 44, mul(LINEN, 1.04), 0.004, "vaszon")
    for i, (x, y, a) in enumerate(((-0.545, 0.470, 0.12), (-0.640, 0.555, 0.62))):
        pillow(g, 0.60, 0.37, 0.150, mul(WHITE, 1.02), QUILT["b"] if i == 0 else QUILT["r"], (x, y, W / 2 + 0.01 * i), rot((0, 0, 1), -a) @ rot((0, 1, 0), math.pi / 2) @ rot((1, 0, 0), -math.pi / 2 + 0.05), 7 + i, n=20)
    return [build("agy", g, 48.0)]


# ------------------------------------------------------------------ chest, wardrobe, dresser

def tulipanos():
    """A blanket chest: framed panels, a star painted on the middle one, a folded blanket on its lid."""
    g = Geo()
    W, D, H = 0.86, 0.40, 0.46
    box(g.mat("deszka"), (0, 0.08 + (H - 0.10) / 2, D / 2), (W - 0.03, H - 0.10, D - 0.03), 0.004, None, lambda l, p: used(mul(WHITE, 0.86 * (1 + 0.05 * fbm(p, 4, 2))), 0.22))
    for sx in (-1, 1):
        for z in (0.03, D - 0.03):
            plank(g, (sx * (W / 2 - 0.03), 0, z), (sx * (W / 2 - 0.03), H - 0.02, z), 0.062, 0.046, (1, 0, 0), mul(WHITE, 0.98), sx + z)
    zf = D - 0.013
    for y, w in ((0.118, 0.066), (H - 0.048, 0.056)):
        plank(g, (-W / 2 + 0.05, y, zf), (W / 2 - 0.05, y, zf), w, 0.016, (0, 1, 0), WHITE, 3 + y, 5)
    for x in (-0.128, 0.128):
        plank(g, (x, 0.14, zf - 0.001), (x, H - 0.07, zf - 0.001), 0.050, 0.015, (1, 0, 0), WHITE, x, 3)
    for x, w in ((-0.262, 0.200), (0.0, 0.196), (0.262, 0.200)):
        s0 = len(g.v)
        slab(g, rrect(0, 0, w - 0.018, 0.216, 0.002, 1), 0.0, 0.010, lambda p: used(mul(WHITE, 1 + 0.05 * fbm(p, 5, 4)), 0.22), 0.009)
        g.move(np.eye(3), (x, 0.267, D - 0.018), s0)
    # the star: every point a light and a dark half
    g.mat("glaze")
    zz, R, r = D - 0.0066, 0.080, 0.031
    for i in range(5):
        a = math.pi / 2 + i * TAU / 5
        tip = (math.cos(a) * R, 0.267 + math.sin(a) * R, zz)
        for s, c in ((1, S(0.86, 0.80, 0.64)), (-1, S(0.66, 0.58, 0.42))):
            b = a + s * math.pi / 5
            f0 = len(g.f)
            v = [g.vert(q, mul(c, 0.95 + 0.1 * fbm(q, 30, 2))) for q in ((0, 0.267, zz + 0.0022), tip, (math.cos(b) * r, 0.267 + math.sin(b) * r, zz))]
            g.face(v, [(0, 0), (0.08, 0), (0.03, 0.03)])
            g.turn(f0, (0, 0, 1))
    planks(g, -W / 2 - 0.015, W / 2 + 0.015, 0.0, D + 0.02, H + 0.020, 0.024, 3, lambda s: painted(mul(WHITE, 0.95), s), "deszka", 0.006, "x", 4, 6.0, wear=0.15)
    g.mat("iron")
    for x in (-0.24, 0.24):               # its strap hinges and the lock
        box(g, (x, H + 0.022, D * 0.42), (0.022, 0.003, D * 0.7), 0.001, None, lambda l, p: iron(p, 2))
    s0 = len(g.v)
    slab(g, rrect(0, 0, 0.044, 0.050, 0.010, 4), 0.0, 0.003, lambda p: iron(p, 4), 0.001)
    g.move(np.eye(3), (0, H - 0.046, D - 0.004), s0)
    # the blanket, folded in four
    for i in range(3):
        y = H + 0.038 + i * 0.030
        cushion(g, 0.420 - 0.012 * i, 0.255 - 0.006 * i, 0.022, S(0.60, 0.15, 0.12), S(0.52, 0.12, 0.10), (-0.10 + 0.006 * i, y, 0.205 - 0.004 * i), rot((0, 1, 0), 0.06 - 0.03 * i), 0.005, (), 6 + i, "gyapju", 0.022, 0.05, (), lambda x, z: S(0.90, 0.85, 0.72) if 0.030 < x + 0.15 < 0.052 or 0.066 < x + 0.15 < 0.076 else (S(0.13, 0.22, 0.38) if x > 0.120 else S(0.60, 0.15, 0.12)))
    return [build("tulipanos", g, 45.0)]


def szekreny():
    g = Geo()
    W, D, H = 0.84, 0.42, 1.44
    box(g.mat("deszka"), (0, 0.07 + (H - 0.13) / 2, D / 2 - 0.006), (W - 0.02, H - 0.13, D - 0.03), 0.004, None, lambda l, p: mul(WHITE, 0.96 * (1 + 0.05 * fbm(p, 4, 2))))
    for x in (-W / 2 + 0.035, 0, W / 2 - 0.035):
        plank(g, (x, 0.09, D - 0.012), (x, H - 0.06, D - 0.012), 0.055 if x else 0.035, 0.016, (1, 0, 0), seed=x, n=5)
    for y in (0.115, H - 0.085):
        plank(g, (-W / 2 + 0.02, y, D - 0.011), (W / 2 - 0.02, y, D - 0.011), 0.060, 0.016, (0, 1, 0), seed=y, n=4)
    for s in (-1, 1):
        cab_door(g, W / 2 - 0.050, H - 0.285, mul(WHITE, 0.98), (s * (W / 4 - 0.004), (H + 0.03) / 2, D + 0.002), None, (-s * (W / 4 - 0.055), 0.02), 5 + s, 0.018, 0.058, mul(CREAM, 1.02), 0.11)
    # cornice and plinth
    for k, (y, h, o) in enumerate(((H - 0.045, 0.030, 0.014), (H - 0.018, 0.026, 0.032), (0.045, 0.060, 0.012))):
        box(g.mat("deszka"), (0, y, (D + o) / 2), (W + 2 * o, h, D + o), 0.007, None, lambda l, p: used(mul(WHITE, 0.92), 0.3))
    for sx in (-1, 1):
        for z in (0.05, D - 0.04):
            turned(g, (sx * (W / 2 - 0.05), 0.0, z), (sx * (W / 2 - 0.05), 0.022, z), [(0, 0.020), (0.5, 0.027), (1, 0.022)], 12, mul(WHITE, 0.85))
    # what never found another place: a suitcase and a hat box
    s0 = len(g.v)
    box(g.mat("leather"), (0, 0.075, 0), (0.44, 0.140, 0.28), 0.020, None, lambda l, p: used(S(0.38, 0.22, 0.13), 0.35))
    for x in (-0.13, 0.13):
        box(g, (x, 0.075, 0), (0.026, 0.146, 0.286), 0.004, None, S(0.24, 0.14, 0.085))
    tube(g, spline([(-0.05, 0.080, 0.142), (-0.045, 0.076, 0.162), (0.045, 0.076, 0.162), (0.05, 0.080, 0.142)], 12), 0.007, 7, S(0.24, 0.14, 0.085))
    g.move(rot((0, 1, 0), 0.14), (-0.13, H - 0.005, D / 2 + 0.01), s0)
    lathe(g.mat("card"), [(0.0, 0.0), (0.110, 0.0), (0.112, 0.004), (0.112, 0.118), (0.118, 0.119), (0.118, 0.152), (0.112, 0.156), (0.0, 0.158)], 28, lambda t, k, p: S(0.46, 0.56, 0.60) if int(t / TAU * 18) % 2 else S(0.82, 0.78, 0.68), (0.27, H - 0.005, D / 2 - 0.02), close=False)
    return [build("szekreny", g, 45.0)]


def crockery(g, z, shelves, seed=1):
    """Plates standing up behind, mugs, a jug and jars before them, on shelves [(x0, x1, y)]."""
    rnd = random.Random(seed)
    cols = (S(0.20, 0.34, 0.52), S(0.62, 0.17, 0.12), S(0.22, 0.40, 0.28), S(0.74, 0.52, 0.18))
    for n, (x0, x1, y) in enumerate(shelves):
        m = max(2, int((x1 - x0) / 0.165))
        for i in range(m):
            x = x0 + (x1 - x0) * (i + 0.5) / m
            c = cols[(i + n) % 4]
            plate(g, (x, y + 0.074, z + 0.020), 0.070, S(0.90, 0.88, 0.81), c, rot((1, 0, 0), math.pi / 2 - 0.20))
            lathe(g, [(0.0295, 0.0028), (0.0305, 0.0040), (0.0335, 0.0040), (0.0345, 0.0028)], 28, mul(c, 1.1), (x, y + 0.074, z + 0.0245), rot((1, 0, 0), math.pi / 2 - 0.20), close=False)
        for i in range(m - 1):
            x = x0 + (x1 - x0) * (i + 1.0) / m + rnd.uniform(-0.02, 0.02)
            if rnd.random() < 0.75:
                mug(g, (x, y, z + 0.085), 0.026, 0.056, cols[(i * 2 + n + 1) % 4], a=rnd.uniform(-1.2, 1.2), tea=None)


def kredenc():
    """The kitchen dresser: doors below, open shelves above, everything one eats from."""
    g = Geo()
    W, D, H = 0.96, 0.38, 1.40
    hb = 0.60
    box(g.mat("deszka"), (0, 0.06 + (hb - 0.09) / 2, D / 2 - 0.01), (W - 0.03, hb - 0.09, D - 0.03), 0.004, None, lambda l, p: mul(WHITE, 0.95))
    plank(g, (-W / 2 + 0.02, 0.035, D - 0.045), (W / 2 - 0.02, 0.035, D - 0.045), 0.070, 0.018, (0, 1, 0), mul(WHITE, 0.72), 1, 4)
    for s in (-1, 0, 1):
        w = (W - 0.03) / 3
        plank(g, (s * w - w / 2 + 0.02, hb - 0.080, D - 0.018), (s * w + w / 2 - 0.02, hb - 0.080, D - 0.018), 0.088, 0.018, (0, 1, 0), seed=s, n=2)
        lathe(g.mat("steel"), [(0.0, 0.0), (0.009, 0.0), (0.006, 0.006), (0.013, 0.013), (0.0, 0.019)], 12, BRASS, (s * w, hb - 0.080, D - 0.009), FACE_Z, close=False)
        cab_door(g, w - 0.022, hb - 0.215, WHITE, (s * w, 0.075 + (hb - 0.205) / 2, D - 0.018), None, ((w / 2 - 0.055) * (1 if s < 1 else -1), 0.06), 3 + s, 0.018, 0.046, mul(CREAM, 1.03), 0.13)
    planks(g, -W / 2 - 0.012, W / 2 + 0.012, 0.0, D + 0.022, hb + 0.018, 0.030, 3, tone(PINE, 0.13), "wood", 0.006, "x", 5, 8.0)
    # the upper part
    y0, d = hb + 0.018, 0.205
    for sx in (-1, 1):
        side = [(0.0, y0), (d + 0.03, y0), (d + 0.03, y0 + 0.05), (d - 0.05, y0 + 0.15), (d - 0.03, y0 + 0.30), (d, y0 + 0.40), (d, H - 0.02), (0.0, H - 0.02)]
        s0 = len(g.v)
        slab(g.mat("deszka"), side, -0.011, 0.011, lambda p: used(mul(WHITE, 1 + 0.05 * fbm(p, 5, sx)), 0.28), 0.004)
        g.move(np.array([[0, 0, 1], [0, 1, 0], [1, 0, 0]], float), (sx * (W / 2 - 0.035), 0, 0), s0)
    g.set = dict(g.set)
    box(g.mat("deszka"), (0, (y0 + H) / 2, 0.006), (W - 0.07, H - y0 - 0.03, 0.012), 0.002, None, lambda l, p: mul(CREAM, 0.94))
    ys = (y0 + 0.25, y0 + 0.50)
    for y in ys:
        plank(g, (-W / 2 + 0.04, y, d / 2), (W / 2 - 0.04, y, d / 2), d - 0.02, 0.018, (0, 0, 1), seed=y, n=4)
        tube(g.mat("deszka"), [(-W / 2 + 0.045, y + 0.040, d - 0.020), (W / 2 - 0.045, y + 0.040, d - 0.020)], 0.0050, 6, WHITE)
    box(g.mat("deszka"), (0, H - 0.012, d / 2 + 0.010), (W + 0.03, 0.028, d + 0.045), 0.008, None, lambda l, p: used(mul(WHITE, 0.94), 0.3))
    crockery(g, 0.014, [(-W / 2 + 0.05, W / 2 - 0.05, ys[0] + 0.009), (-W / 2 + 0.05, W / 2 - 0.05, ys[1] + 0.009)], 3)
    # on its top: the bread bin, a jug, a coffee mill
    box(g.mat("deszka"), (-0.27, y0 + 0.075, 0.150), (0.27, 0.150, 0.20), 0.030, None, lambda l, p: used(mul(CREAM, 1.02), 0.3))
    box(g.mat("wood"), (0.10, y0 + 0.050, 0.17), (0.105, 0.100, 0.105), 0.004, None, mul(WALNUT, 1.1))
    lathe(g.mat("steel"), [(0.0, 0.1), (0.045, 0.1), (0.050, 0.130), (0.046, 0.134), (0.010, 0.120), (0.0, 0.120)], 20, BRASS, (0.10, y0, 0.17), close=False)
    tube(g, spline([(0.10, y0 + 0.12, 0.17), (0.10, y0 + 0.158, 0.17), (0.13, y0 + 0.164, 0.18), (0.175, y0 + 0.166, 0.19)], 12), 0.0040, 6, TIN)
    lathe(g.mat("wood"), [(0.0, 0.0), (0.009, 0.002), (0.012, 0.016), (0.006, 0.028), (0.0, 0.029)], 12, WALNUT, (0.175, y0 + 0.165, 0.19), close=False)
    jug(g, (0.31, y0, 0.16), 0.052, 0.155, S(0.20, 0.34, 0.24))
    return [build("kredenc", g, 42.0)]


def jug(g, at, r, h, col, a=0.5):
    s0 = len(g.v)
    prof = [(0.0, 0.0), (r * 0.62, 0.0), (r * 0.70, h * 0.04), (r * 0.98, h * 0.28), (r, h * 0.42), (r * 0.78, h * 0.66), (r * 0.55, h * 0.80), (r * 0.58, h * 0.92), (r * 0.70, h), (r * 0.64, h * 0.995), (r * 0.50, h * 0.90), (r * 0.46, h * 0.80), (0.0, h * 0.74)]
    lathe(g.mat("glaze"), prof, 26, lambda t, k, p: mix(col, S(0.86, 0.78, 0.56), 0.85 * (1 if abs(p[1] - at[1] * 0 - h * 0.40) < h * 0.035 else 0)), close=False)
    tube(g, spline([(r * 0.62, h * 0.93, 0), (r * 1.12, h * 0.98, 0), (r * 1.42, h * 0.74, 0), (r * 1.18, h * 0.46, 0), (r * 0.96, h * 0.40, 0)], 14), r * 0.13, 8, col, ry=r * 0.09, up=(0, 0, 1))
    g.move(ry(a), at, s0)


def polc():
    """A little wall shelf with plates and mugs, the mugs hanging under it."""
    g = Geo()
    W, y0 = 0.72, 1.02
    for y in (y0, y0 + 0.24):
        plank(g, (-W / 2, y, 0.075), (W / 2, y, 0.075), 0.145, 0.018, (0, 0, 1), seed=y, n=3)
    for sx in (-1, 1):
        s0 = len(g.v)
        P = [(0.0, y0 - 0.10), (0.04, y0 - 0.07), (0.14, y0 - 0.01), (0.145, y0 + 0.06), (0.10, y0 + 0.12), (0.145, y0 + 0.20), (0.145, y0 + 0.28), (0.08, y0 + 0.36), (0.0, y0 + 0.40)]
        slab(g.mat("deszka"), P, -0.009, 0.009, lambda p: used(WHITE, 0.3), 0.003)
        g.move(np.array([[0, 0, 1], [0, 1, 0], [1, 0, 0]], float), (sx * W / 2, 0, 0), s0)
    crockery(g, 0.004, [(-W / 2 + 0.02, W / 2 - 0.02, y0 + 0.009)], 7)
    for i, x in enumerate((-0.24, -0.08, 0.08, 0.24)):
        jar_ = (S(0.62, 0.17, 0.12), S(0.90, 0.87, 0.78), S(0.20, 0.34, 0.52), S(0.74, 0.52, 0.18))[i]
        lathe(g.mat("glaze"), [(0.0, 0.0), (0.040, 0.0), (0.043, 0.004), (0.043, 0.082), (0.036, 0.088), (0.0, 0.089)], 20, jar_, (x, y0 + 0.249, 0.075), close=False)
        lathe(g, [(0.0, 0.088), (0.040, 0.088), (0.040, 0.098), (0.010, 0.102), (0.012, 0.114), (0.0, 0.118)], 20, mul(jar_, 0.8), (x, y0 + 0.249, 0.075), close=False)
    return [build("polc", g, 45.0)]


# ------------------------------------------------------------------ fire

def sparhelt():
    """The kitchen range: enamelled front, iron rings, a kettle and a pot on it, the pipe up to the ceiling."""
    g = Geo()
    W, D, H = 0.84, 0.48, 0.565
    rnd = random.Random(2)
    # the brick plinth and the tiled wall behind it
    box(g.mat("clay"), (0, 0.035, D / 2), (W + 0.02, 0.070, D + 0.01), 0.006, None, lambda l, p: mul(BRICK, 0.85 + 0.2 * fbm(p, 12, 2)))
    tinc = lambda l, p: used(mul(S(0.80, 0.80, 0.76), 1 + 0.05 * fbm(p, 5, 3)), 0.28)
    g.mat("painted_steel")
    box(g, (0, H + 0.21, 0.004), (W + 0.10, 0.430, 0.006), 0.002, None, tinc)
    nx, ny = 8, 4
    for i in range(nx):
        for j in range(ny):
            q = 0.105
            c0 = np.array([(i - (nx - 1) / 2) * q * (W + 0.08) / (nx * q), H + 0.052 + j * q, 0.0072])
            e = q * 0.44
            tube(g, [c0 + (sx * e, sy * e, 0) for sx, sy in ((-1, -1), (1, -1), (1, 1), (-1, 1))], 0.0030, 5, S(0.82, 0.82, 0.78), closed=True)
            lathe(g, [(0.0, 0.0075), (0.007, 0.0068), (0.011, 0.0035), (0.015, 0.0030), (0.022, 0.0052), (0.027, 0.0)], 12, S(0.82, 0.82, 0.78), c0 - (0, 0, 0.001), FACE_Z, close=False)
    # the body
    box(g.mat("glaze"), (0, 0.07 + (H - 0.10) / 2, D / 2), (W - 0.02, H - 0.10, D - 0.02), 0.012, None, lambda l, p: mul(ENAMEL, 1 + 0.03 * fbm(p, 5, 2)))
    box(g.mat("iron"), (0, H - 0.014, D / 2 + 0.006), (W + 0.012, 0.028, D + 0.018), 0.006, None, lambda l, p: iron(p, 3))
    z = D - 0.006
    # doors: fire, ash, oven
    for x, y, w, h, m in ((-0.265, 0.385, 0.205, 0.150, "iron"), (-0.265, 0.205, 0.205, 0.100, "iron"), (0.100, 0.315, 0.370, 0.290, "glaze")):
        s0 = len(g.v)
        slab(g.mat(m), rrect(0, 0, w, h, 0.014, 4), 0.0, 0.016, (lambda p: iron(p, 6)) if m == "iron" else (lambda p: mul(ENAMEL, 0.98)), 0.005)
        slab(g, rrect(0, 0, w * 0.74, h * 0.62, 0.012, 4), 0.016, 0.0195, (lambda p: iron(p, 7)) if m == "iron" else (lambda p: mul(S(0.22, 0.36, 0.44), 1.0)), 0.003)
        g.move(np.eye(3), (x, y, z), s0)
        g.mat("steel")
        if m == "glaze":
            rod(g, (x - w * 0.36, y + h * 0.40, z + 0.040), (x + w * 0.36, y + h * 0.40, z + 0.040), 0.0075, None, 10, S(0.70, 0.69, 0.66))
            for sx in (-1, 1):
                rod(g, (x + sx * w * 0.33, y + h * 0.40, z + 0.010), (x + sx * w * 0.33, y + h * 0.40, z + 0.040), 0.005, None, 8, S(0.70, 0.69, 0.66))
        else:
            rod(g, (x + w * 0.38, y, z + 0.012), (x + w * 0.38, y, z + 0.034), 0.0045, None, 8, S(0.6, 0.59, 0.56))
            lathe(g, [(0.0, 0.0), (0.011, 0.002), (0.012, 0.009), (0.0, 0.014)], 12, BRASS, (x + w * 0.38, y, z + 0.032), FACE_Z, close=False)
    for i in range(5):                    # the slots of the draught slide
        box(g.mat("black"), (-0.265 - 0.056 + i * 0.028, 0.120, z + 0.0015), (0.014, 0.040, 0.004), 0.001, None, S(0.03, 0.03, 0.03))
    rod(g.mat("steel"), (-W / 2 + 0.03, H - 0.055, z + 0.052), (W / 2 - 0.03, H - 0.055, z + 0.052), 0.0080, None, 12, BRASS)
    for x in (-W / 2 + 0.05, 0, W / 2 - 0.05):
        rod(g, (x, H - 0.055, z), (x, H - 0.055, z + 0.052), 0.0060, None, 8, BRASS)
    drape(g, [(0.0, -0.15), (0.004, -0.02), (0.012, 0.006), (0.020, -0.02), (0.026, -0.19), (0.028, -0.25)], 0.17, LINEN, (0.29, H - 0.052, z + 0.040), rot((0, 1, 0), -math.pi / 2), 0.004, [(a, a + 0.018, RED) for a in (0.80, 0.84, 0.90)], 8.0, "vaszon", (False, False), wave=0.003)
    # its rings
    for x, zz, r in ((-0.235, 0.27, 0.112), (0.045, 0.27, 0.098)):
        lathe(g.mat("iron"), [(0.0, 0.0022), (r * 0.42, 0.0022), (r * 0.44, 0.0004), (r * 0.48, 0.0004), (r * 0.50, 0.0022), (r * 0.94, 0.0022), (r * 0.97, 0.0), (r, 0.0)], 36, lambda t, k, p: iron(p, 12), (x, H + 0.0002, zz), close=False)
    # pots on it
    kettle(g, (-0.235, H + 0.002, 0.27), 0.6, S(0.55, 0.13, 0.10), 1.05)
    pot(g, (0.045, H + 0.002, 0.27), 0.095, 0.105, S(0.20, 0.34, 0.46))
    # the pipe
    px, pz = 0.285, 0.12
    pc = lambda t, k, p: mix(S(0.105, 0.10, 0.095), S(0.26, 0.17, 0.11), 0.5 * smooth(0.2, 0.7, fbm(p, 9, 4)))
    prof = [(0.070, H), (0.070, H + 0.020), (0.056, H + 0.026)]
    for y in (0.95, 1.36, 1.77):
        prof += [(0.056, y), (0.061, y + 0.003), (0.061, y + 0.055), (0.056, y + 0.058)]
    lathe(g.mat("black"), prof + [(0.056, 2.02)], 26, pc, (px, 0, pz), close=False)
    lathe(g, [(0.058, 1.900), (0.120, 1.912), (0.124, 1.922), (0.058, 1.930)], 26, pc, (px, 0, pz), close=False)
    rod(g.mat("steel"), (px, 0.80, pz - 0.075), (px, 0.80, pz + 0.080), 0.0045, None, 8, S(0.55, 0.54, 0.52))
    tube(g, [(px + math.cos(t) * 0.015, 0.80 + math.sin(t) * 0.015, pz + 0.082) for t in np.linspace(0, TAU, 14, endpoint=False)], 0.0032, 6, S(0.55, 0.54, 0.52), closed=True)
    # on a rail over it: ladle, turner, pan
    rod(g, (-W / 2 + 0.02, H + 0.52, 0.032), (0.18, H + 0.52, 0.032), 0.0055, None, 10, BRASS)
    for x, k in ((-0.34, "ladle"), (-0.25, "turner"), (-0.17, "spoon")):
        ladle(g, (x, H + 0.518, 0.040), k)
    pan(g, (0.02, H + 0.520, 0.028), 0.085)
    # the glow round the fire door
    p = Geo().mat("parazs")
    for a, b, w, h in ((-0.265, 0.385 - 0.078, 0.190, 0.006), (-0.265 - 0.105, 0.385, 0.005, 0.140)):
        box(p, (a, b, z + 0.004), (w, h, 0.010), 0.001, None, S(1.0, 0.42, 0.08))
    for i in range(5):
        box(p, (-0.265 - 0.056 + i * 0.028, 0.205, z + 0.0200), (0.012, 0.045, 0.002), 0.0005, None, mix(S(1.0, 0.55, 0.14), S(0.8, 0.22, 0.03), abs(i - 2) / 2))
    return [build("sparhelt", g, 42.0), build("sparhelt_parazs", p, recalc=False)]


def pot(g, at, r, h, col, lid=True):
    s0 = len(g.v)
    prof = [(0.0, 0.002), (r * 0.94, 0.0), (r, 0.008), (r, h), (r * 1.05, h + 0.002), (r * 1.05, h + 0.006), (r * 0.96, h + 0.006), (r * 0.95, 0.012), (0.0, 0.010)]
    lathe(g.mat("glaze"), prof, 32, lambda t, k, p: S(0.10, 0.10, 0.10) if k in (4, 5) else col, close=False)
    for s in (-1, 1):
        tube(g, spline([(s * r * 0.98, h * 0.78, -0.030), (s * (r + 0.026), h * 0.82, -0.026), (s * (r + 0.026), h * 0.82, 0.026), (s * r * 0.98, h * 0.78, 0.030)], 12), 0.0050, 7, S(0.10, 0.10, 0.10))
    if lid:
        lathe(g, [(r * 1.03, h + 0.006), (r * 0.98, h + 0.012), (r * 0.4, h + 0.026), (0.012, h + 0.030), (0.009, h + 0.036), (0.018, h + 0.044), (0.012, h + 0.052), (0.0, h + 0.053)], 32, col, close=False)
    g.move(np.eye(3), at, s0)


def kemence():
    """The hearth: a chimney of field stones, a thick shelf over the fire, logs on their irons."""
    g = Geo()
    W, D, body, breast = 1.10, 0.86, 0.50, 0.36
    ow, oh, y0 = 0.60, 0.56, 0.070         # the opening, and how high the hearth stone lies
    F = Plane((0, 0, body))
    ym, top = 1.085, 2.02                  # the shelf, the ceiling
    half = 0.505
    soot = lambda p: 0.70 * math.exp(-(p[0] / 0.26) ** 2 - ((p[1] - y0 - oh) / 0.12) ** 2) * smooth(body - 0.10, body, p[2])
    fieldstone(g, F, -half, -ow / 2, y0, ym, 2, 0.0, (0.10, 0.17), (0.12, 0.21), moss=0.0, out=0.030)
    fieldstone(g, F, ow / 2, half, y0, ym, 5, 0.0, (0.10, 0.17), (0.12, 0.21), moss=0.0, out=0.030)
    fieldstone(g, F, -ow / 2, ow / 2, y0 + oh + 0.135, ym, 7, 0.0, (0.10, 0.16), (0.15, 0.30), moss=0.0, out=0.030)
    # a long stone lies over the opening
    stone(g, (0, y0 + oh + 0.066, body - 0.06), (ow + 0.20, 0.130, 0.20), None, mix(S(0.50, 0.47, 0.42), S(0.13, 0.115, 0.105), 0.35), 4.0, 0.06, 0.20)
    for s in (-1, 1):
        fieldstone(g, Plane((s * half, 0, body if s > 0 else 0.0), (0, 0, -s)), 0.0, body, y0, ym, 9 + s, 0.0, (0.10, 0.17), (0.14, 0.26), moss=0.0, out=0.030)
        fieldstone(g, Plane((s * 0.42, 0, breast if s > 0 else 0.0), (0, 0, -s)), 0.0, breast, ym, top, 12 + s, 0.0, (0.10, 0.17), (0.14, 0.26), moss=0.0, out=0.026)
    fieldstone(g, Plane((0, 0, breast)), -0.42, 0.42, ym, top, 15, 0.0, (0.11, 0.18), (0.15, 0.32), moss=0.0, out=0.030)
    # the firebox: brick, black with years of smoke
    black = lambda p: 0.62 + 0.34 * smooth(y0 + 0.05, y0 + oh * 0.8, p[1]) - 0.25 * smooth(0.20, 0.0, abs(p[0])) * smooth(y0 + 0.3, y0, p[1])
    back = 0.10
    brickwork(g, Plane((0, 0, back)), -ow / 2, y0, ow / 2, y0 + oh, 3, 0.0, w=0.12, h=0.045, soot=black)
    for s in (-1, 1):
        brickwork(g, Plane((s * ow / 2, 0, back if s > 0 else body), (0, 0, s)), 0.0, y0, body - back, y0 + oh, 4 + s, 0.0, w=0.12, h=0.045, soot=black)
    g.mat("black")
    f0 = len(g.f)
    g.face([g.vert(p, S(0.02, 0.017, 0.015)) for p in ((-ow / 2, y0 + oh, back), (ow / 2, y0 + oh, back), (ow / 2, y0 + oh, body), (-ow / 2, y0 + oh, body))], [(0, 0), (0.6, 0), (0.6, 0.4), (0, 0.4)])
    g.turn(f0, (0, -1, 0))
    # flat stones for the hearth
    rnd = random.Random(6)
    for x, z, w, d in ((-0.37, 0.68, 0.350, 0.350), (0.0, 0.70, 0.370, 0.310), (0.37, 0.67, 0.350, 0.370), (-0.02, 0.32, 0.590, 0.430)):
        t = mul(mix(S(0.47, 0.45, 0.42), S(0.52, 0.45, 0.37), rnd.random()), rnd.uniform(0.85, 1.05))
        stone(g, (x, 0.030, z), (w, 0.076, d), None, t if z > 0.5 else mul(t, 0.40), 3 + x * 7, 0.03, 0.14)
    # the shelf: a squared timber on two short ones
    shed_beam = lambda *a, **k: beam(g.mat("beam"), *a, **k)
    shed_beam((-0.60, ym + 0.050, body - 0.055), (0.60, ym + 0.050, body - 0.055), 0.100, 0.235, (0, 1, 0), 4, S(0.42, 0.30, 0.20), n=6, warp=0.006)
    for s in (-1, 1):
        shed_beam((s * 0.40, ym - 0.052, body - 0.04), (s * 0.40, ym - 0.052, body + 0.050), 0.090, 0.080, (0, 1, 0), 6 + s, S(0.38, 0.27, 0.18), n=2)
    yt = ym + 0.101
    candle(g, (-0.50, yt, body - 0.055), 0.110)
    candle(g, (0.52, yt, body - 0.045), 0.085)
    jug(g, (-0.29, yt, body - 0.050), 0.050, 0.150, S(0.42, 0.47, 0.50), 2.4)
    s0 = len(g.v)                          # a mantel clock between them
    P = [(-0.085, 0.0), (0.085, 0.0), (0.080, 0.022), (0.066, 0.026)] + [(0.064 * math.cos(t), 0.098 + 0.064 * math.sin(t)) for t in np.linspace(0, math.pi, 16)] + [(-0.066, 0.026), (-0.080, 0.022)]
    slab(g.mat("wood"), P, -0.036, 0.036, lambda p: mul(WALNUT, 1 + 0.1 * fbm(p, 9, 2)), 0.004)
    s1 = len(g.v)
    clock(g, 0.050)
    g.move(np.eye(3), (0, 0.094, 0.036), s1)
    g.move(rot((0, 1, 0), 0.10), (0.10, yt, body - 0.055), s0)
    # irons, logs, embers; the poker and the broom lean beside it
    for s in (-1, 1):
        x = s * 0.155
        tube(g.mat("iron"), spline([(x, y0 + 0.010, back + 0.06), (x, y0 + 0.055, back + 0.10), (x, y0 + 0.055, body - 0.10), (x, y0 + 0.060, body - 0.045)], 14), 0.0085, 8, lambda i, j, p: iron(p, 2))
        turned(g, (x, y0 + 0.004, body - 0.045), (x, y0 + 0.205, body - 0.045), [(0, 0.013), (0.2, 0.009), (0.45, 0.013), (0.6, 0.008), (0.78, 0.010), (0.84, 0.017), (0.92, 0.021), (0.98, 0.012), (1.0, 0.003)], 12, lambda t, k, p: iron(p, 3))
        for q in (-1, 1):
            tube(g, spline([(x, y0 + 0.055, body - 0.045), (x + q * 0.030, y0 + 0.040, body - 0.040), (x + q * 0.046, y0 + 0.005, body - 0.036)], 8), 0.0070, 7, lambda i, j, p: iron(p, 4))
    for i, (y, z, r, a, L_) in enumerate(((0.108, 0.22, 0.046, 0.05, 0.47), (0.106, 0.335, 0.042, -0.07, 0.45), (0.186, 0.275, 0.040, 0.16, 0.42))):
        s0 = len(g.v)
        log(g, (0, 0, 0), r, L_, 3 + i, 0 if i < 2 else 1)
        g.c[s0:] = [(*mix(c[:3], S(0.05, 0.04, 0.035), 0.62), *c[3:]) for c in g.c[s0:]]
        g.move(rot((0, 1, 0), math.pi / 2 + a), (0.01 * i, y0 + y - 0.010, z), s0)
    for k, (x, a) in enumerate(((0.585, 0.10), (0.625, 0.16))):
        rod(g.mat("iron"), (x, 0.035, 0.62 + 0.03 * k), (x - 0.055, 0.64, 0.545), 0.0062, None, 8, iron((0, 0, 0), 5))
        lathe(g, [(0.0, -0.012), (0.010, -0.008), (0.013, 0.004), (0.006, 0.016), (0.0, 0.018)], 10, BRASS, (x - 0.056, 0.650, 0.544), close=False)
        if k:
            lathe(g.mat("cane"), [(0.0, 0.0), (0.040, 0.0), (0.030, 0.070), (0.012, 0.120), (0.0, 0.122)], 14, S(0.66, 0.52, 0.30), (x, 0.034, 0.65), close=False)
    p = Geo().mat("parazs")
    for i in range(46):
        x, z = rnd.uniform(-0.20, 0.20), rnd.uniform(0.18, 0.40)
        r = rnd.uniform(0.010, 0.022)
        box(p, (x, y0 + 0.008 + abs(rnd.gauss(0, 0.012)), z), (r * 1.6, r, r * 1.2), 0.004, rot((0.3, 1, 0.2), rnd.uniform(0, 3)), mix(S(1.0, 0.55, 0.14), S(0.7, 0.14, 0.02), rnd.random()))
    return [build("kemence", g, 45.0), build("kemence_parazs", p, recalc=False)]


def pie(g, at, r):
    """A cherry pie in its tin, strips of pastry woven over it."""
    s0 = len(g.v)
    lathe(g.mat("steel"), [(0.0, 0.0), (r * 0.74, 0.0), (r * 0.98, 0.026), (r * 1.08, 0.028), (r * 1.08, 0.030), (r * 0.96, 0.029)], 36, S(0.62, 0.62, 0.60), close=False)
    bake = lambda p, k=1.0: mul(mix(S(0.80, 0.56, 0.27), S(0.58, 0.31, 0.11), 0.5 + 0.9 * fbm(p, 30, 2)), k)
    lathe(g.mat("glaze"), [(0.0, 0.031), (r * 0.94, 0.028)], 36, lambda t, k, p: S(0.30, 0.022, 0.020), close=False)
    rnd = random.Random(2)
    for i in range(40):                    # the cherries show between the strips
        q, a = r * 0.84 * math.sqrt((i + 0.5) / 40), i * 2.4
        lathe(g, [(0.0, 0.0), (0.0080, 0.002), (0.0070, 0.0065), (0.0, 0.0090)], 8, mul(S(0.46, 0.030, 0.028), rnd.uniform(0.75, 1.2)), (math.cos(a) * q, 0.028, math.sin(a) * q), close=False)
    g.mat("clay")
    for way in (0, 1):
        for i in range(5):
            o = (i - 2) * r * 0.36
            L_ = math.sqrt(max(0.0, (r * 0.95) ** 2 - o * o))
            pts = []
            for t in np.linspace(-1, 1, 17):
                e = t * L_
                over = math.cos((e / (r * 0.36)) * math.pi) * (1 if (i + way) % 2 else -1)
                pts.append((e, 0.0385 + 0.0022 * over - 0.004 * abs(t) ** 6, o) if way == 0 else (o, 0.0385 + 0.0022 * over - 0.004 * abs(t) ** 6, e))
            tube(g, pts, 0.0078, 6, lambda i, j, p: bake(p), ry=0.0030, up=(0, 1, 0), square=0.4, caps="flat")
    n = 72                                 # its rim, pinched with two fingers all the way round
    tube(g, [(math.cos(t) * r * (0.99 + 0.018 * math.cos(t * 18)), 0.0355 + 0.0028 * math.sin(t * 18), math.sin(t) * r * (0.99 + 0.018 * math.cos(t * 18))) for t in np.linspace(0, TAU, n * 2, endpoint=False)], 0.0085, 7, lambda i, j, p: bake(p, 0.95), closed=True)
    g.move(rot((0, 1, 0), 0.4), at, s0)


def fakosar():
    """Split logs in a wicker basket."""
    g = Geo()
    basket(g, 0.165, 0.155, S(0.62, 0.44, 0.25))
    for i, (x, z, a, y, r) in enumerate(((-0.06, 0.02, 0.2, 0.09, 0.045), (0.06, -0.03, -0.3, 0.10, 0.048), (0.0, 0.05, 1.1, 0.17, 0.044), (-0.03, -0.06, 0.6, 0.18, 0.040), (0.05, 0.04, 2.2, 0.235, 0.038))):
        s0 = len(g.v)
        log(g, (0, 0, 0), r, 0.27, 3 + i, 2 if i % 2 else 1)
        g.move(rot((0, 1, 0), a) @ rot((1, 0, 0), 0.25 * (-1) ** i), (x, y, z), s0)
    return [build("fakosar", g, 45.0)]


# ------------------------------------------------------------------ on the walls and from the beams

def cord(g):
    """The flex up to the ceiling, and the rose it comes out of: 1.93 to 1.97 over the floor, as the house has it."""
    tube(g.mat("rubber"), spline([(0, ROOFBEAM, 0), (0.003, ROOFBEAM + 0.09, 0.001), (0, 1.93, 0)], 10), 0.0030, 6, S(0.14, 0.12, 0.10))
    lathe(g.mat("steel"), [(0.0, 1.892), (0.010, 1.892), (0.014, 1.902), (0.046, 1.914), (0.052, 1.926), (0.052, 1.985)], 24, BRASS, close=False)


def lampa():
    """Two lamps for the big beam: a pleated cloth shade, and an enamel one; the bulbs are parts of their own."""
    from rooms import lamp
    out = []
    g = Geo()
    lamp(g, 0.150, 0.10)
    g.move(np.eye(3), (0, ROOFBEAM + 0.01, 0), 0)
    cord(g)
    out.append(build("lampa_szoknya", g, 50.0))
    g = Geo()
    lathe(g.mat("wood"), [(0.0, 0.0), (0.030, 0.0), (0.030, -0.018), (0.012, -0.030), (0.0, -0.030)], 16, WALNUT, (0, ROOFBEAM + 0.012, 0), close=False)
    tube(g.mat("rubber"), [(0, ROOFBEAM, 0), (0.003, ROOFBEAM - 0.05, 0), (0, ROOFBEAM - 0.10, 0)], 0.0030, 6, S(0.12, 0.10, 0.09))
    cord(g)
    y = ROOFBEAM - 0.10
    prof = [(0.012, 0.0), (0.024, -0.004), (0.028, -0.040), (0.060, -0.062), (0.150, -0.110), (0.158, -0.124), (0.155, -0.126), (0.146, -0.113), (0.056, -0.066), (0.0, -0.050)]
    lathe(g.mat("glaze"), prof, 40, lambda t, k, p: S(0.16, 0.30, 0.24) if k < 5 else (S(0.10, 0.10, 0.10) if k in (5, 6) else S(0.92, 0.91, 0.86)), (0, y, 0), close=False)
    out.append(build("lampa_zomanc", g, 50.0))
    b = Geo().mat("izzo")
    bulb(b, (0, ROOFBEAM - 0.185, 0), 0.026)
    out.append(build("lampa_korte", b))
    return out


def fuggony():
    """A pair of curtains tied back, for a window 0.64 wide; the window's foot is 0.64 over the floor."""
    out = []
    for name, m, t in (("fuggony_a", "kockas", S(0.62, 0.12, 0.10)), ("fuggony_b", "kockas_kek", S(0.17, 0.28, 0.48))):
        g = Geo()
        trim = [(0.0, 0.0, t)]             # (the band that ties them back)
        a, b = -0.44, 0.44
        rings = []
        for lo, hi, side in ((a + 0.02, a + 0.22, -1), (b - 0.22, b - 0.02, 1)):
            curtain(g, lo, hi, 1.585, 0.60, 0.052, mul(WHITE, 1.05), trim, 0.62, 2.0 + side, None, 0.015, side, mat=m)
            rings += [(q - a) / (b - a) for q in np.linspace(lo + 0.02, hi - 0.02, 5)]
        rail(g, (a, 1.595, 0.052), (b, 1.595, 0.052), rings=rings)
        for q in (a + 0.03, b - 0.03):
            rod(g, (q, 1.595, 0.0), (q, 1.595, 0.052), 0.0048, None, 8, BRASS)
        out.append(build(name, g, 60.0))
    return out


def szonyeg():
    out = []
    for name, L, W, cols, sd in (("szonyeg_a", 1.50, 0.62, (RED, S(0.83, 0.74, 0.52), NAVY, S(0.42, 0.50, 0.36), MUSTARD), 4), ("szonyeg_b", 1.15, 0.58, (S(0.36, 0.48, 0.52), S(0.86, 0.80, 0.66), S(0.56, 0.36, 0.30), S(0.30, 0.34, 0.40)), 9)):
        g = Geo()
        rag_rug(g, L, W, cols, seed=sd, row=0.021)
        out.append(build(name, g, 60.0))
    return out


def kepek():
    """Things in frames: three on a parlour wall, a calendar and a recipe for the kitchen, the school's chart, the poster."""
    out = []
    E = np.eye(3)
    g = Geo()
    picture(g, "foto", (0, 1.30, 0.0), E, 0.30, S(0.34, 0.21, 0.13))
    picture(g, "kepeslap", (0.30, 1.36, 0.0), E, 0.17, S(0.56, 0.42, 0.20), wide=0.013)
    picture(g, "kepeslap2", (-0.29, 1.24, 0.0), E, 0.16, S(0.20, 0.16, 0.13), wide=0.013)
    out.append(build("kepek_szoba", g, 45.0))
    g = Geo()
    picture(g, "naptar", (0, 1.18, 0.0), E, 0.19, None, pins=(S(0.70, 0.12, 0.08),), curl=0.012)
    picture(g, "recept", (0.23, 1.12, 0.0), rot((0, 0, 1), -0.05), 0.13, None, pins=(S(0.16, 0.30, 0.55),), curl=0.016)
    out.append(build("kepek_konyha", g, 45.0))
    g = Geo()
    picture(g, "tabla", (0, 1.02, 0.0), E, 0.52, S(0.16, 0.14, 0.12), wide=0.014)
    out.append(build("kep_iskola", g, 45.0))
    g = Geo()
    picture(g, "plakat", (0, 1.10, 0.0), rot((0, 0, 1), 0.02), 0.36, None, pins=(S(0.70, 0.12, 0.08),), curl=0.010)
    out.append(build("kep_plakat", g, 45.0))
    return out


def falvedo():
    """A quilt on the wall over the bed: three stars in a row."""
    g = Geo()
    cell = 0.076
    nx, ny = 14, 6
    W, H, yc = nx * cell, ny * cell, 1.10
    bg = QUILT["w"]

    def star(i, j):
        if i in (0, nx - 1) or j in (0, ny - 1):
            return QUILT["b"], QUILT["b"], 0
        n, i, j = (i - 1) // 4, (i - 1) % 4, j - 1
        c, m = QUILT["ryr"[n]], QUILT["bgb"[n]]
        if i in (1, 2) and j in (1, 2):
            return m, m, 0
        cut = {(1, 0): (bg, c, 1), (2, 0): (bg, c, 2), (1, 3): (c, bg, 2), (2, 3): (c, bg, 1), (0, 1): (c, bg, 1), (0, 2): (bg, c, 2), (3, 1): (c, bg, 2), (3, 2): (bg, c, 1)}
        return cut.get((i, j), (bg, bg, 0))

    def hang(u, v):
        return ((u - 0.5) * W, yc + H / 2 - v * H - 0.006 * math.sin(u * math.pi * 6) ** 2 * (1 - v), 0.016 + 0.005 * math.sin(u * 19 + 0.6) * smooth(0.1, 1.0, v))
    s0 = len(g.f)
    quilt(g, hang, nx, ny, star, 4, 0.0065, QUILT["r"], 5)
    g.turn(s0, lambda p: (0, 0, 1) if p[2] > 0.0105 else (0, 0, 0.001))
    rod(g.mat("wood"), (-W / 2 - 0.045, yc + H / 2 + 0.004, 0.014), (W / 2 + 0.045, yc + H / 2 + 0.004, 0.014), 0.0085, None, 10, WALNUT)
    for sx in (-1, 1):
        lathe(g, [(0.0, 0.0), (0.012, 0.002), (0.016, 0.010), (0.010, 0.020), (0.0, 0.022)], 12, WALNUT, (sx * (W / 2 + 0.045), yc + H / 2 + 0.004, 0.014), rot((0, 0, 1), -sx * math.pi / 2), close=False)
        for x in (sx * W * 0.32,):
            rod(g.mat("iron"), (x, yc + H / 2 + 0.018, 0.0), (x, yc + H / 2 + 0.014, 0.024), 0.0030, None, 6, S(0.24, 0.23, 0.22))
    return [build("falvedo", g, 60.0)]


def ora():
    """A pendulum clock in a carved case, and a plain kitchen clock. The pendulum is a part of its own."""
    g = Geo()
    y0 = 1.02
    box(g.mat("wood"), (0, y0 + 0.21, 0.045), (0.205, 0.42, 0.090), 0.006, None, lambda l, p: mul(WALNUT, 1 + 0.1 * fbm(p, 8, 1)))
    P = [(-0.135, 0), (0.135, 0), (0.115, 0.045), (0.060, 0.060), (0.030, 0.105), (0.0, 0.118), (-0.030, 0.105), (-0.060, 0.060), (-0.115, 0.045)]
    s0 = len(g.v)
    slab(g, P, -0.045, 0.050, lambda p: mul(WALNUT, 0.95), 0.004)
    g.move(np.eye(3), (0, y0 + 0.415, 0.045), s0)
    for sx in (-1, 1):
        turned(g, (sx * 0.095, y0 + 0.015, 0.094), (sx * 0.095, y0 + 0.40, 0.094), [(0, 0.012), (0.1, 0.006), (0.5, 0.010), (0.9, 0.006), (1, 0.012)], 12, mul(WALNUT, 1.1))
    turned(g, (0, y0, 0.045), (0, y0 - 0.075, 0.045), [(0, 0.055), (0.3, 0.050), (0.6, 0.022), (0.8, 0.026), (1, 0.004)], 16, WALNUT)
    s0 = len(g.v)
    clock(g, 0.072)
    g.move(np.eye(3), (0, y0 + 0.305, 0.090), s0)
    s0 = len(g.v)
    slab(g.mat("black"), rrect(0, 0, 0.115, 0.170, 0.010, 4), 0.0, 0.0015, lambda p: S(0.030, 0.022, 0.018), 0.0005)
    g.move(np.eye(3), (0, y0 + 0.125, 0.0905), s0)
    out = [build("ora_ingas", g, 45.0)]
    g = Geo()                              # hangs from (0, 0, 0): put it at 1.24 over the floor, 0.096 from the wall
    rod(g.mat("steel"), (0, 0, 0), (0, -0.150, 0), 0.0022, None, 6, BRASS)
    lathe(g, [(0.0, -0.003), (0.022, -0.002), (0.026, 0.0), (0.022, 0.002), (0.0, 0.003)], 24, mul(BRASS, 1.15), (0, -0.160, 0), FACE_Z, close=False)
    out.append(build("ora_inga", g, 45.0))
    g = Geo()
    clock(g, 0.105)
    g.move(np.eye(3), (0, 1.32, 0), 0)
    out.append(build("ora_kerek", g, 45.0))
    return out


def fogas():
    """Pegs on a board: a loden coat, an apron, a straw hat, an umbrella under them."""
    g = Geo()
    y = 1.26
    plank(g, (-0.44, y, 0.012), (0.44, y, 0.012), 0.105, 0.020, (0, 1, 0), seed=2, n=4)
    plank(g, (-0.46, y + 0.064, 0.050), (0.46, y + 0.064, 0.050), 0.110, 0.016, (0, 0, 1), seed=3, n=4)
    for i, x in enumerate((-0.34, -0.115, 0.115, 0.34)):
        turned(g.mat("wood"), (x, y - 0.010, 0.018), (x, y + 0.020, 0.090), [(0, 0.013), (0.3, 0.009), (0.8, 0.009), (0.88, 0.016), (1, 0.010)], 12, WALNUT)
    s0 = len(g.v)
    on_hook(g, 0.70, 0.185, 0.070, mul(WHITE, 1.05), 1.3, "mackinaw", collar=S(0.30, 0.28, 0.27), buttons=S(0.10, 0.09, 0.085))
    g.move(np.eye(3), (-0.34, y - 0.012, 0.030), s0)
    s0 = len(g.v)
    on_hook(g, 0.60, 0.145, 0.045, S(0.30, 0.42, 0.56), 4.1, "vaszon", sleeves=False, folds=4)
    g.move(np.eye(3), (0.115, y - 0.012, 0.032), s0)
    s0 = len(g.v)
    straw_hat(g)
    g.move(rot((0, 0, 1), 0.10) @ rot((1, 0, 0), math.pi / 2 - 0.12) * 0.86, (0.345, y - 0.055, 0.060), s0)
    return [build("fogas", g, 50.0)]


def mosdo():
    """An iron washstand with a basin, a jug, a towel and a mirror over it."""
    g = Geo()
    c = lambda i, j, p: used(S(0.88, 0.88, 0.84), 0.30)
    zc = 0.190
    g.mat("painted_steel")
    for k in range(3):
        a = TAU * k / 3 + math.pi / 6
        d = np.array([math.cos(a), 0, math.sin(a)])
        tube(g, spline([d * 0.190 + (0, 0.0, zc), d * 0.120 + (0, 0.12, zc), d * 0.095 + (0, 0.28, zc), d * 0.150 + (0, 0.44, zc), d * 0.172 + (0, 0.520, zc)], 18), 0.0085, 8, c)
    for r, y in ((0.172, 0.520), (0.100, 0.235)):
        tube(g, [(math.cos(t) * r, y, zc + math.sin(t) * r) for t in np.linspace(0, TAU, 36, endpoint=False)], 0.0075, 8, c, closed=True)
    lathe(g, [(0.0, 0.236), (0.095, 0.236), (0.100, 0.242), (0.0, 0.243)], 24, S(0.86, 0.86, 0.82), (0, 0, zc), close=False)
    rim = S(0.17, 0.27, 0.46)
    lathe(g.mat("glaze"), [(0.0, 0.440), (0.090, 0.442), (0.150, 0.485), (0.172, 0.530), (0.196, 0.536), (0.197, 0.540), (0.170, 0.538), (0.144, 0.490), (0.086, 0.450), (0.0, 0.448)], 40, lambda t, k, p: rim if k in (4, 5) else ENAMEL, (0, 0, zc), close=False)
    lathe(g.mat("glass"), [(0.0, 0.482), (0.136, 0.482)], 24, S(0.55, 0.66, 0.70), (0, 0, zc), close=False)
    s0 = len(g.v)
    jug(g, (0, 0, 0), 0.062, 0.175, S(0.86, 0.87, 0.84))
    g.move(rot((0, 1, 0), 0.8), (0.0, 0.244, zc), s0)
    # towel rail and towel, the soap on the wall, the mirror
    drape(g, [(0.0, -0.17), (0.004, -0.02), (0.012, 0.006), (0.020, -0.02), (0.026, -0.21), (0.028, -0.27)], 0.17, LINEN, (0.200, 0.520, zc + 0.02), rot((0, 1, 0), 0.35), 0.005, [(a, a + 0.018, NAVY) for a in (0.80, 0.84, 0.90, 0.12)], 6.0, "vaszon", (False, False), wave=0.003)
    fr = S(0.36, 0.23, 0.14)
    out_, in_ = rrect(0, 0, 0.29, 0.37, 0.05, 6), rrect(0, 0, 0.225, 0.305, 0.035, 6)
    s0 = len(g.v)
    slab(g.mat("wood"), out_, 0.0, 0.020, lambda p: mul(fr, 1 + 0.1 * fbm(p, 9, 1)), 0.005)
    slab(g.mat("steel"), in_, 0.020, 0.0215, lambda p: S(0.80, 0.83, 0.85), 0.0005)
    g.move(np.eye(3), (0, 1.10, 0.0), s0)
    return [build("mosdo", g, 45.0)]


def ear(g, at, d, L=0.150, r=0.0185, seed=1, husk=True):
    """An ear of flint corn hanging from its husks along d: every kernel its own colour."""
    rnd = random.Random(seed)
    cols = rnd.choice(((S(0.50, 0.09, 0.07), S(0.30, 0.07, 0.08), S(0.78, 0.46, 0.12)), (S(0.82, 0.55, 0.16), S(0.86, 0.68, 0.32), S(0.60, 0.20, 0.10)), (S(0.16, 0.17, 0.28), S(0.30, 0.12, 0.18), S(0.84, 0.74, 0.54))))
    seg, n = 16, 24
    s0 = len(g.v)
    pick = [[rnd.choices(cols, (6, 3, 1))[0] for _ in range(seg // 2)] for _ in range(n)]
    prof = [(0.0, 0.0)] + [(r * (0.30 + 0.70 * smooth(0, 0.12, t)) * (1 - 0.55 * smooth(0.72, 1.0, t)) * (1.0 if k % 2 else 0.90), t * L) for k, t in enumerate(np.linspace(0.01, 1, n))] + [(0.0, L * 1.012)]
    lathe(g.mat("glaze"), prof, seg, lambda t, k, p: mul(pick[min(n - 1, max(0, k - 1))][int(t / TAU * seg + 0.5) % seg // 2], 1.0 if k % 2 else 0.72), rmod=lambda t, k: -0.0016 * (int(t / TAU * seg + 0.5) % 2), close=False)
    g.mat("card")
    if husk:
        for i in range(7):                # the husks turned back, dry and pale
            a = TAU * i / 7 + rnd.uniform(-0.2, 0.2)
            o = np.array([math.cos(a), 0, math.sin(a)])
            l = rnd.uniform(0.09, 0.13)
            c = mul(S(0.80, 0.69, 0.46), rnd.uniform(0.82, 1.08))
            tube(g, spline([o * 0.006 + (0, 0.004, 0), o * 0.018 - (0, 0.016, 0), o * 0.032 - (0, l * 0.55, 0), o * rnd.uniform(0.040, 0.060) - (0, l, 0)], 9), np.interp(np.linspace(0, 1, 9), [0, 0.35, 1], [0.006, 0.0125, 0.0015]), 6, lambda i, j, p, c=c: mul(c, 0.86 if j % 2 else 1.05), ry=0.0012, up=o)
    y = unit(d)
    x = unit(np.cross(y, (0.3, 0.1, 1.0)))
    g.move(np.stack([x, y, np.cross(x, y)], 1), at, s0)


def fuzer():
    """Harvest things on their nails: a braid of garlic, a bunch of coloured corn, lavender hung up to dry."""
    g = Geo()
    rnd = random.Random(8)
    y0 = 1.50
    for sx in (-0.17, 0.0, 0.17):
        rod(g.mat("iron"), (sx, y0, 0.0), (sx, y0 + 0.004, 0.030), 0.0030, None, 6, S(0.30, 0.28, 0.26))
    # the garlic
    L_ = 0.44
    tube(g.mat("canvas"), [(-0.17, y0, 0.026), (-0.166, y0 - L_ * 0.5, 0.034), (-0.17, y0 - L_, 0.036)], 0.0085, 7, lambda i, j, p: mul(S(0.76, 0.68, 0.48), 0.85 + 0.15 * math.sin(p[1] * 210 + j)))
    for i in range(26):
        y = y0 - 0.06 - (L_ - 0.07) * i / 26
        a = i * 2.4
        d = unit((math.cos(a), -0.45, abs(math.sin(a)) * 0.9 + 0.12))
        q = np.array([-0.17, y, 0.034]) + d * 0.022
        c = mul(S(0.88, 0.83, 0.75), rnd.uniform(0.85, 1.05))
        lathe(g.mat("card"), [(0.0, -0.014), (0.012, -0.013), (0.0185, -0.004), (0.0165, 0.007), (0.006, 0.016), (0.003, 0.024), (0.0, 0.024)], 12, lambda t, k, p, c=c: mix(c, S(0.62, 0.42, 0.50), 0.4 * max(0, math.sin(t * 6)) ** 3), q, rmod=lambda t, k: 0.0012 * math.sin(t * 6), close=False)
    # the corn, four ears tied by their husks
    tube(g.mat("canvas"), [(0.0, y0, 0.026), (0.002, y0 - 0.03, 0.036), (0.0, y0 - 0.07, 0.038)], 0.0034, 6, S(0.66, 0.55, 0.36))
    for i, (x, dx, dz, k) in enumerate(((-0.034, -0.34, 0.16, 1.0), (0.034, 0.32, 0.18, 0.94), (-0.004, -0.04, 0.34, 1.06))):
        at = np.array([x * 0.5, y0 - 0.175 - 0.014 * i, 0.044 + 0.010 * i])
        s0 = len(g.v)
        ear(g, at, (dx, -1.0, dz), 0.150 * k, 0.0195, 3 + i * 5, False)
        g.mat("card")
        for j in range(6):                # its husks go up to the knot and flare over it
            a = rnd.uniform(-1.2, 1.2)
            top = np.array([math.sin(a) * rnd.uniform(0.05, 0.10), y0 - 0.075 + rnd.uniform(0.02, 0.085), 0.040 + 0.045 * math.cos(a)])
            c = mul(S(0.80, 0.69, 0.46), rnd.uniform(0.80, 1.08))
            tube(g, spline([at + (rnd.uniform(-0.012, 0.012), -0.012, 0.012), at * 0.5 + np.array([0.0, y0 - 0.100, 0.040]) * 0.5 + (rnd.uniform(-0.01, 0.01), 0, 0.012), (rnd.uniform(-0.006, 0.006), y0 - 0.092, 0.046), top], 11), np.interp(np.linspace(0, 1, 11), [0, 0.35, 0.72, 0.85, 1], [0.011, 0.013, 0.006, 0.011, 0.0015]), 6, lambda i, j, p, c=c: mul(c, 0.86 if j % 2 else 1.05), ry=0.0012, up=(0, 0, 1))
    tube(g.mat("canvas"), [(math.cos(t) * 0.013, y0 - 0.092 + 0.0015 * t, 0.044 + math.sin(t) * 0.012) for t in np.linspace(0, TAU * 2.5, 34)], 0.0022, 5, S(0.52, 0.16, 0.12))
    # the lavender, heads down
    tube(g.mat("canvas"), [(0.17, y0, 0.026), (0.17, y0 - 0.050, 0.034)], 0.0024, 5, S(0.66, 0.55, 0.36))
    for i in range(30):
        a, q = i * 2.4, math.sqrt((i + 0.5) / 30)
        o = np.array([math.cos(a) * q, 0.0, math.sin(a) * q])
        foot = np.array([0.17, y0 - 0.020, 0.040]) + o * 0.020
        knot = np.array([0.17, y0 - 0.055, 0.040]) + o * 0.009
        tip = np.array([0.17, y0 - 0.055 - rnd.uniform(0.17, 0.23), 0.054]) + o * (0.058, 0, 0.036)
        tip[2] = max(tip[2], 0.014)
        tube(g.mat("level"), [foot, knot, (knot + tip) / 2 + o * 0.006, tip], 0.0013, 4, mul(S(0.42, 0.46, 0.30), rnd.uniform(0.85, 1.1)))
        d = unit(tip - knot)
        c = mul(S(0.36, 0.29, 0.50), rnd.uniform(0.80, 1.15))
        tube(g.mat("card"), [tip + d * t for t in np.linspace(0, 0.052, 8)], [0.0022, 0.0052, 0.0038, 0.0056, 0.0038, 0.0050, 0.0032, 0.0010], 6, c)
    tube(g.mat("canvas"), [(0.17 + math.cos(t) * 0.012, y0 - 0.056 + 0.0015 * t, 0.040 + math.sin(t) * 0.012) for t in np.linspace(0, TAU * 2.5, 34)], 0.0022, 5, S(0.88, 0.84, 0.72))
    return [build("fuzer", g, 50.0)]


def teriteken():
    """What stands on a kitchen table: a loaf on its board with a knife, a jug, two mugs, a bowl of eggs."""
    g = Geo()
    y = TH + 0.007
    s0 = len(g.v)
    slab(g.mat("wood"), rrect(0, 0, 0.27, 0.19, 0.030, 5), 0.0, 0.016, lambda p: mul(PINE, 0.95 + 0.15 * fbm(p, 9, 3)), 0.004)
    g.move(rot((1, 0, 0), -math.pi / 2), (-0.20, y, 0.03), s0)
    pie(g, (-0.215, y + 0.016, 0.028), 0.086)
    s0 = len(g.v)
    slab(g.mat("steel"), [(0, -0.010), (0.125, -0.004), (0.135, 0.002), (0.0, 0.011)], 0.0, 0.0020, S(0.72, 0.72, 0.70), 0.0006)
    tube(g.mat("wood"), [(0.0, 0.0005, 0.001), (-0.045, 0.002, 0.001), (-0.090, 0.0, 0.001)], [0.0085, 0.0100, 0.0085], 8, WALNUT, ry=0.0060, up=(0, 0, 1))
    g.move(rot((0, 1, 0), 0.5) @ rot((1, 0, 0), -math.pi / 2), (-0.09, y + 0.018, 0.105), s0)
    jug(g, (0.19, y, -0.10), 0.058, 0.170, S(0.17, 0.30, 0.46), 2.2)
    mug(g, (0.13, y, 0.12), 0.030, 0.062, S(0.62, 0.17, 0.12), a=0.6)
    mug(g, (0.33, y, 0.05), 0.030, 0.062, S(0.88, 0.85, 0.76), a=2.4)
    lathe(g.mat("glaze"), [(0.0, 0.004), (0.036, 0.0), (0.040, 0.004), (0.076, 0.044), (0.080, 0.048), (0.074, 0.047), (0.036, 0.012), (0.0, 0.010)], 30, lambda t, k, p: S(0.20, 0.36, 0.28) if k in (3, 4) else S(0.88, 0.85, 0.76), (0.02, y, -0.16), close=False)
    for i, (x, z) in enumerate(((0.0, 0.0), (0.034, 0.010), (-0.030, 0.016), (0.004, -0.034), (0.010, 0.036))):
        lathe(g.mat("plastic"), [(0.0, -0.020), (0.012, -0.015), (0.0165, -0.002), (0.013, 0.012), (0.006, 0.0195), (0.0, 0.021)], 14, mix(S(0.80, 0.58, 0.40), S(0.92, 0.86, 0.76), (i * 0.37) % 1), (0.02 + x, y + 0.034, -0.16 + z), rot((1, 0, 0), 1.2 + i), close=False)
    return [build("teriteken", g, 45.0)]


# ------------------------------------------------------------------ what tells whose house it is

def karosszek():
    """A low club chair, wide enough for the people of this valley: who sits in it has his feet on the floor and his
    forearms on its arms (scripts/villager.gd: armchair)."""
    g = Geo()
    c, p = S(0.36, 0.44, 0.30), S(0.72, 0.64, 0.42)
    box(g.mat("filc"), (0, 0.0725, 0.005), (0.68, 0.075, 0.48), 0.026, None, lambda l, q: mul(c, 0.9 + 0.1 * fbm(q, 9, 1)))
    cushion(g, 0.46, 0.44, 0.110, c, p, (0, 0.162, 0.035), None, 0.030, (), 3, "gyapju", step=0.05, sit=((0, 0.02, 0.016),))
    lean, back = 0.16, (0.430, -0.170)                # the backrest: how far it leans, and its middle (y, z)
    cushion(g, 0.47, 0.56, 0.110, c, p, (0, *back), rot((1, 0, 0), math.pi / 2 - lean), 0.030, [(-0.12, -0.02), (0.12, -0.02), (0, 0.13), (0, -0.15)], 5, "gyapju", step=0.05)
    for s in (-1, 1):
        cushion(g, 0.44, 0.26, 0.110, c, p, (s * 0.295, 0.215, 0.03), rot((0, 0, 1), s * math.pi / 2) @ R90, 0.024, (), 7 + s, "gyapju", step=0.06)
        for z in (-0.19, 0.20):
            turned(g.mat("wood"), (s * 0.285, 0.0, z), (s * 0.275, 0.045, z), [(0, 0.015), (0.5, 0.023), (1, 0.022)], 12, WALNUT)
    # a crocheted cloth over its back: up behind it, over the top and a hand's breadth down in front
    at = lambda u, v: (back[1] - u * math.sin(lean) + v * math.cos(lean), back[0] + u * math.cos(lean) + v * math.sin(lean))
    drape(g, [at(0.05, -0.084), at(0.20, -0.080), at(0.272, -0.066), at(0.296, -0.030), at(0.298, 0.030), at(0.274, 0.070), at(0.20, 0.090), at(0.09, 0.095)], 0.32, LINEN, (0, 0, 0), rot((0, 1, 0), -math.pi / 2), 0.004,
          [(a, a + 0.02, RED) for a in (0.06, 0.12, 0.84, 0.90)], 4.0, "vaszon", (True, True), 0.035, 0.002)
    return [build("karosszek", g, 48.0)]


def tevedoboz():
    """A television from the seventies on a little chest; its picture is a part of its own (uv 0..1)."""
    g = Geo()
    planks(g, -0.33, 0.33, 0.02, 0.36, 0.400, 0.020, 2, tone(WALNUT, 0.1), "wood", 0.005, "x", 3, 4.0)
    for sx in (-1, 1):
        for z in (0.07, 0.31):
            turned(g.mat("wood"), (sx * 0.29, 0.0, z), (sx * 0.25, 0.385, z), [(0, 0.010), (1, 0.020)], 10, WALNUT)
    plank(g, (-0.28, 0.150, 0.19), (0.28, 0.150, 0.19), 0.22, 0.014, (0, 0, 1), WALNUT, 2, 3, mat="wood")
    y0 = 0.402
    box(g.mat("wood"), (0, y0 + 0.200, 0.19), (0.60, 0.380, 0.300), 0.014, None, lambda l, p: mul(mix(WALNUT, S(0.46, 0.26, 0.14), 0.5), 1 + 0.12 * fbm((p[0] * 2, p[1] * 14, p[2]), 2, 1)))
    s0 = len(g.v)
    slab(g.mat("plastic"), rrect(-0.072, 0, 0.415, 0.335, 0.045, 6), 0.0, 0.012, lambda p: S(0.10, 0.095, 0.09), 0.005)
    slab(g, rrect(0.212, 0, 0.125, 0.335, 0.010, 4), 0.0, 0.008, lambda p: S(0.17, 0.16, 0.15), 0.002)
    g.move(np.eye(3), (0, y0 + 0.200, 0.340), s0)
    for y in (0.300, 0.235):
        lathe(g.mat("steel"), [(0.0, 0.0), (0.024, 0.0), (0.024, 0.003), (0.019, 0.004), (0.018, 0.018), (0.0, 0.019)], 20, S(0.72, 0.70, 0.66), (0.212, y0 + y, 0.348), FACE_Z, close=False)
    for i in range(7):
        box(g.mat("black"), (0.212, y0 + 0.165 - i * 0.014, 0.3485), (0.092, 0.005, 0.002), 0.0005, None, S(0.03, 0.03, 0.03))
    for s in (-1, 1):                     # rabbit ears
        rod(g.mat("steel"), (0.02, y0 + 0.400, 0.16), (0.02 + s * 0.20, y0 + 0.72, 0.13), 0.0030, 0.0016, 6, S(0.75, 0.75, 0.74))
    lathe(g.mat("plastic"), [(0.0, 0.0), (0.045, 0.0), (0.042, 0.010), (0.018, 0.022), (0.0, 0.024)], 20, S(0.12, 0.11, 0.10), (0.02, y0 + 0.392, 0.16), close=False)
    lathe(g.mat("vaszon"), [(0.0, 0.0), (0.12, 0.0), (0.122, 0.002), (0.0, 0.003)], 30, LINEN, (-0.15, y0 + 0.391, 0.19), close=False)
    p = Geo().mat("tv_kep")
    x0, x1, h = -0.072 - 0.180, -0.072 + 0.180, 0.142
    n = 10
    f0 = len(p.f)
    ids = [[p.vert((x0 + (x1 - x0) * i / n, y0 + 0.200 - h + 2 * h * j / n, 0.3535 + 0.012 * (1 - (2 * i / n - 1) ** 2) * (1 - (2 * j / n - 1) ** 2)), (1, 1, 1)) for j in range(n + 1)] for i in range(n + 1)]
    for i in range(n):
        for j in range(n):
            k = [(i, j), (i + 1, j), (i + 1, j + 1), (i, j + 1)]
            p.face([ids[a][b] for a, b in k], [(a / n, b / n) for a, b in k])
    p.turn(f0, (0, 0, 1))
    return [build("teve", g, 42.0), build("teve_kep", p, recalc=False)]


def konyvespolc():
    g = Geo()
    W, D, H = 0.80, 0.23, 1.36
    rnd = random.Random(11)
    for sx in (-1, 1):
        plank(g, (sx * (W / 2 - 0.01), 0, D / 2), (sx * (W / 2 - 0.01), H, D / 2), D, 0.020, (0, 0, 1), seed=sx, n=4)
    ys = [0.06, 0.36, 0.64, 0.92, 1.18]
    for y in ys + [H - 0.010]:
        plank(g, (-W / 2 + 0.02, y, D / 2), (W / 2 - 0.02, y, D / 2), D - 0.006, 0.018, (0, 0, 1), seed=y, n=3)
    box(g.mat("deszka"), (0, H / 2, 0.004), (W - 0.03, H - 0.02, 0.008), 0.001, None, mul(WHITE, 0.8))
    cols = [S(0.42, 0.11, 0.08), S(0.12, 0.20, 0.32), S(0.16, 0.28, 0.17), S(0.46, 0.32, 0.14), S(0.30, 0.18, 0.12), S(0.60, 0.54, 0.42), S(0.24, 0.14, 0.26), S(0.13, 0.12, 0.12)]
    for k, y in enumerate(ys):
        x = -W / 2 + 0.035
        end = W / 2 - 0.035
        gap = rnd.uniform(0.25, 0.7) if k in (1, 3) else 9
        while x < end - 0.02:
            w = rnd.uniform(0.018, 0.040)
            if (x + W / 2) / W > gap:
                gap = 9
                x += 0.17 if k == 1 else 0.13
                continue
            if x + w > end:
                break
            h = min(rnd.uniform(0.15, 0.225), (ys[k + 1] if k + 1 < len(ys) else H) - y - 0.035)
            lean = rnd.uniform(-0.01, 0.01) if rnd.random() < 0.85 else -0.16
            book(g, (x + w / 2, y + 0.009, 0.180 + rnd.uniform(-0.012, 0.008)), w, h, min(0.15, h * 0.72), mul(rnd.choice(cols), rnd.uniform(0.8, 1.25)), rot((0, 0, 1), lean))
            x += w + 0.0015 + (0.03 if lean < -0.1 else 0)
    # a globe and an egg timer in the gaps, a big shell on the top
    from things import shell
    shell(g, 0.075, (0.20, H + 0.003, 0.12), rot((1, 0, 0), -0.5), seed=2)
    globe(g, (-0.20, H, 0.12), 0.085)
    return [build("konyvespolc", g, 42.0)]


def globe(g, at, R):
    s0 = len(g.v)
    lathe(g.mat("wood"), [(0.0, 0.012), (R * 0.72, 0.010), (R * 0.78, 0.0), (R * 0.72, 0.014), (R * 0.2, 0.026), (R * 0.12, 0.040), (0.0, 0.040)], 24, WALNUT, close=False)
    yc = 0.045 + R
    sea, land = S(0.24, 0.42, 0.52), S(0.62, 0.56, 0.32)

    def col(t, k, p):
        n = fbm((p[0] / R * 1.1, p[1] / R * 1.1, p[2] / R * 1.1), 1.2, 3)
        return mix(sea, land, smooth(0.04, 0.12, n))
    prof = [(R * math.sin(a), -R * math.cos(a)) for a in np.linspace(0, math.pi, 26)]
    lathe(g.mat("plastic"), prof, 44, col, (0, yc, 0), rot((0, 0, 1), 0.41), close=False)
    A = [(math.cos(a) * (R + 0.008), yc + math.sin(a) * (R + 0.008), 0) for a in np.linspace(-math.pi / 2 - 0.41, math.pi / 2 - 0.41, 24)]
    tube(g.mat("steel"), A, 0.0040, 6, BRASS)
    rod(g, (0, 0.035, 0), (0, 0.045, 0), 0.006, None, 8, BRASS)
    g.move(np.eye(3), at, s0)


def iroasztal():
    """A desk by a wall: papers, a lamp with a green shade, an inkwell, letters in a rack."""
    g = Geo()
    W, D, H = 0.98, 0.50, 0.585
    planks(g, -W / 2, W / 2, 0.0, D, H, 0.028, 4, tone(WALNUT, 0.12), "wood", 0.006, "x", 6, 5.0)
    box(g.mat("wood"), (W / 2 - 0.16, 0.05 + (H - 0.09) / 2, D / 2), (0.29, H - 0.085, D - 0.05), 0.004, None, mul(WALNUT, 0.95))
    for i in range(3):
        y = 0.135 + i * 0.158
        plank(g, (W / 2 - 0.29, y, D - 0.022), (W / 2 - 0.03, y, D - 0.022), 0.142, 0.014, (0, 1, 0), mul(WALNUT, 1.15), i, 2, mat="wood", wear=0.0)
        lathe(g.mat("steel"), [(0.0, 0.0), (0.010, 0.0), (0.007, 0.006), (0.014, 0.014), (0.0, 0.020)], 12, BRASS, (W / 2 - 0.16, y, D - 0.015), FACE_Z, close=False)
    for z in (0.05, D - 0.05):
        plank(g, (-W / 2 + 0.05, 0, z), (-W / 2 + 0.05, H - 0.028, z), 0.050, 0.050, (1, 0, 0), WALNUT, z, 3, mat="wood", wear=0.0)
    plank(g, (-W / 2 + 0.07, H - 0.075, D - 0.05), (W / 2 - 0.30, H - 0.075, D - 0.05), 0.085, 0.018, (0, 1, 0), WALNUT, 3, 4, mat="wood", wear=0.0)
    # the lamp
    lx, lz = -W / 2 + 0.17, 0.15
    lathe(g.mat("steel"), [(0.0, 0.0), (0.060, 0.0), (0.062, 0.008), (0.040, 0.016), (0.010, 0.024), (0.0065, 0.040), (0.0065, 0.235), (0.0, 0.240)], 26, BRASS, (lx, H, lz), close=False)
    lathe(g.mat("glaze"), [(0.020, 0.268), (0.050, 0.262), (0.100, 0.205), (0.104, 0.196), (0.098, 0.200), (0.046, 0.255), (0.020, 0.262)], 32, lambda t, k, p: S(0.10, 0.30, 0.20) if k < 4 else S(0.90, 0.90, 0.84), (lx, H, lz), close=False)
    # papers, a book, ink and pen, a rack of letters
    for i, (x, z, a) in enumerate(((0.02, 0.30, 0.08), (0.045, 0.285, -0.12), (0.20, 0.24, 0.35))):
        box(g.mat("card"), (x, H + 0.0012 + 0.0012 * i, z), (0.150, 0.0012, 0.205), 0.0003, ry(a), S(0.90, 0.87, 0.77))
    for i in range(9):
        box(g.mat("plastic"), (0.045 + 0.004 * math.sin(i * 2.1), H + 0.0042, 0.215 + i * 0.016), (0.090 + 0.02 * math.sin(i * 3.3), 0.0004, 0.0022), 0.0001, ry(-0.12), S(0.12, 0.17, 0.34))
    lathe(g.mat("glaze"), [(0.0, 0.0), (0.026, 0.0), (0.026, 0.030), (0.012, 0.036), (0.013, 0.044), (0.0, 0.044)], 18, S(0.06, 0.08, 0.14), (-0.10, H, 0.12), close=False)
    pencil(g, (0.10, H + 0.009, 0.34), (0.19, H + 0.009, 0.40), S(0.60, 0.14, 0.09))
    for k in range(3):
        box(g.mat("wood"), (0.30, H + 0.055, 0.060 + k * 0.034), (0.21, 0.080 + 0.012 * (2 - k), 0.006), 0.002, None, WALNUT)
        box(g.mat("card"), (0.30 + 0.01 * (k - 1), H + 0.075, 0.077 + k * 0.034), (0.165, 0.105, 0.010), 0.001, rot((0, 0, 1), 0.04 * (k - 1)), S(0.88, 0.82, 0.68))
    book(g, (-0.18, H + 0.036, 0.40), 0.034, 0.21, 0.15, S(0.40, 0.12, 0.09), rot((0, 1, 0), 0.4) @ rot((0, 0, 1), -math.pi / 2) @ rot((0, 0, 1), 0))
    return [build("iroasztal", g, 42.0)]


def halo():
    """The fisherman's wall: a net hung up to dry with its corks, two oars, a creel."""
    g = Geo()
    c = S(0.52, 0.44, 0.30)
    W, top = 1.15, 1.52

    def at(u, v):
        x = (u - 0.5) * W * (1 - 0.10 * v)
        sag = 0.10 * (1 - (2 * ((u * 3) % 1) - 1) ** 2) * (1 - 0.5 * v)
        return np.array([x, top - sag - v * 0.72 * (0.90 + 0.14 * math.sin(u * 7)), 0.030 + 0.022 * math.sin(u * 19 + v * 4)])
    nu, nv = 24, 13
    g.mat("canvas")
    for i in range(nu + 1):
        for s in (-1, 1):                 # two families of threads make its diamonds
            P = []
            for j in range(nv + 1):
                k = i + s * j * 0.9
                if 0 <= k <= nu:
                    P.append(at(k / nu, j / nv))
            if len(P) > 1:
                tube(g, P, 0.0016, 3, c, caps="flat")
    tube(g, [at(u, 0.0) for u in np.linspace(0, 1, 40)], 0.0050, 6, S(0.62, 0.53, 0.36))
    for i in range(12):
        q = at((i + 0.5) / 12, 0.0)
        turned(g.mat("cane"), q - (0.022, 0, 0), q + (0.022, 0, 0), [(0, 0.012), (0.2, 0.019), (0.8, 0.019), (1, 0.012)], 10, S(0.62, 0.42, 0.24))
    for x in (-W / 2, -W / 6, W / 6, W / 2):
        rod(g.mat("wood"), (x, top + 0.004, 0.0), (x, top + 0.016, 0.055), 0.0095, 0.0075, 9, WALNUT)
    # the oars lean in the corner
    for i, x in enumerate((0.70, 0.79)):
        s0 = len(g.v)
        turned(g.mat("wood"), (0, 0.36, 0), (0, 1.62, 0), [(0, 0.015), (0.8, 0.017), (0.86, 0.013), (1, 0.013)], 12, lambda t, k, p: mul(PINE, 0.95 + 0.15 * fbm(p, 6, i)))
        slab(g, [(-0.016, 0.40), (0.016, 0.40), (0.052, 0.26), (0.056, 0.04), (0.040, 0.0), (-0.040, 0.0), (-0.056, 0.04), (-0.052, 0.26)], -0.008, 0.008, lambda p: S(0.62, 0.17, 0.12) if p[1] < 0.13 else mul(PINE, 0.95), 0.004)
        g.move(rot((0, 0, 1), 0.06 - 0.05 * i) @ rot((1, 0, 0), -0.10), (x, 0.0, 0.20), s0)
    s0 = len(g.v)
    basket(g, 0.105, 0.17, S(0.58, 0.43, 0.26))
    g.move(np.eye(3) * 1.1, (-0.44, 0.0, 0.20), s0)
    return [build("halo", g, 50.0)]


def varrogep():
    """A treadle sewing machine on its iron stand, a shirt under the needle, reels of thread."""
    g = Geo()
    W, D, H = 0.72, 0.36, 0.545
    ir = lambda i, j, p: iron(p, 3)
    planks(g, -W / 2, W / 2, 0.02, 0.02 + D, H, 0.024, 2, tone(OAK, 0.12), "wood", 0.006, "x", 4, 4.0)
    zc = 0.02 + D / 2
    g.mat("iron")
    for sx in (-1, 1):
        x = sx * 0.265
        for s in (-1, 1):                 # each side: two curling legs and scrolls between them
            tube(g, spline([(x, H - 0.024, zc + s * 0.075), (x, 0.36, zc + s * 0.045), (x, 0.20, zc + s * 0.090), (x, 0.05, zc + s * 0.150), (x, 0.010, zc + s * 0.175)], 20), 0.011, 8, ir)
            tube(g, [(x, 0.29 + 0.035 * math.sin(t), zc + s * (0.050 + 0.030 * math.cos(t))) for t in np.linspace(0, TAU, 16, endpoint=False)], 0.0050, 6, ir, closed=True)
        for y in (0.13, 0.42):
            rod(g, (x, y, zc - 0.10), (x, y, zc + 0.10), 0.008, None, 8, iron((x, y, 0), 4))
    rod(g, (-0.265, 0.13, zc), (0.265, 0.13, zc), 0.0085, None, 8, iron((0, 0, 0), 4))
    rod(g, (-0.265, 0.42, zc - 0.06), (0.265, 0.42, zc - 0.06), 0.0070, None, 8, iron((0, 0, 0), 4))
    s0 = len(g.v)                          # the treadle, a grid
    for i in range(7):
        box(g, (0, 0, -0.09 + i * 0.030), (0.24, 0.008, 0.009), 0.002, None, iron((0, 0, i), 5))
    for x in (-0.12, 0.0, 0.12):
        box(g, (x, 0, 0), (0.010, 0.010, 0.20), 0.002, None, iron((x, 0, 0), 6))
    g.move(rot((1, 0, 0), 0.16), (0, 0.105, zc + 0.01), s0)
    wheel = [(0.205, 0.28 + 0.125 * math.sin(t), zc + 0.125 * math.cos(t)) for t in np.linspace(0, TAU, 40, endpoint=False)]
    tube(g, wheel, 0.0095, 7, ir, closed=True)
    for a in np.linspace(0, TAU, 6, endpoint=False):
        rod(g, (0.205, 0.28, zc), (0.205, 0.28 + 0.120 * math.sin(a), zc + 0.120 * math.cos(a)), 0.0050, None, 6, iron((a, 0, 0), 4))
    # the machine
    enam = lambda *a: S(0.045, 0.045, 0.048)
    gold = S(0.80, 0.60, 0.24)
    y0 = H
    box(g.mat("glaze"), (0, y0 + 0.012, zc), (0.37, 0.024, 0.155), 0.006, None, enam)
    body = spline([(0.135, y0 + 0.02, zc), (0.135, y0 + 0.10, zc), (0.115, y0 + 0.175, zc), (0.04, y0 + 0.200, zc), (-0.06, y0 + 0.192, zc), (-0.130, y0 + 0.180, zc)], 26)
    tube(g, body, np.interp(np.linspace(0, 1, 26), [0, 0.3, 0.6, 1], [0.040, 0.031, 0.024, 0.026]), 14, enam, ry=0.030)
    box(g, (-0.135, y0 + 0.155, zc), (0.036, 0.120, 0.050), 0.010, None, enam)
    for k in (0.35, 0.5, 0.65):           # flourishes in gold
        q = body[int(k * 25)]
        tube(g.mat("arany"), [(q[0] + 0.018 * math.cos(t), q[1] + 0.010 * math.sin(t), zc + 0.0305) for t in np.linspace(0, TAU, 14, endpoint=False)], 0.0016, 4, gold, closed=True, ry=0.0006, up=(0, 0, 1))
    rod(g.mat("steel"), (-0.135, y0 + 0.024, zc), (-0.135, y0 + 0.10, zc), 0.0030, None, 7, S(0.75, 0.75, 0.75))
    for t0 in (0.0,):
        s0 = len(g.v)
        lathe(g, [(0.040, -0.010), (0.052, -0.008), (0.055, 0.0), (0.052, 0.008), (0.040, 0.010), (0.038, 0.0)], 30, S(0.70, 0.69, 0.66))
        for a in np.linspace(0, TAU, 5, endpoint=False):
            rod(g, (0, 0, 0), (0.044 * math.cos(a), 0, 0.044 * math.sin(a)), 0.0045, None, 6, S(0.05, 0.05, 0.05))
        g.move(rot((0, 0, 1), math.pi / 2), (0.185, y0 + 0.145, zc), s0)
    for i, (x, z, c_) in enumerate(((0.27, 0.09, RED), (0.31, 0.13, NAVY), (0.25, 0.15, MUSTARD), (0.02, zc + 0.0, S(0.86, 0.84, 0.78)))):
        yy = y0 if i < 3 else y0 + 0.222
        lathe(g.mat("wood"), [(0.0, 0.0), (0.014, 0.0), (0.014, 0.004), (0.006, 0.005), (0.006, 0.033), (0.014, 0.034), (0.014, 0.038), (0.0, 0.038)], 14, PINE, (x, yy, z), close=False)
        lathe(g.mat("canvas"), [(0.006, 0.005), (0.0125, 0.007), (0.0125, 0.031), (0.006, 0.033)], 14, c_, (x, yy, z), close=False)
    # the shirt being sewn
    sheet(g, lambda u, v: (-0.30 + 0.34 * u, y0 + 0.027 + 0.010 * math.sin(u * 9 + v * 3) ** 2 - (0.16 * smooth(0.62, 1.0, v)), 0.05 + 0.36 * v + 0.01 * math.sin(u * 11)), 20, 22, lambda p, u, v, s: S(0.72, 0.18, 0.14) if (u * 9) % 1 < 0.35 else S(0.90, 0.86, 0.76), 0.003, "vaszon")
    return [build("varrogep", g, 45.0)]


def rokka():
    """A spinning wheel, wool on its distaff."""
    g = Geo()
    c = lambda t, k, p: mul(OAK, 0.9 + 0.2 * fbm(p, 9, 2))
    s0 = len(g.v)
    beam(g.mat("wood"), (-0.24, 0.30, 0), (0.26, 0.22, 0), 0.105, 0.030, (0, 0, 1), 3, OAK, 3)
    for x, z in ((-0.22, 0.10), (-0.22, -0.10), (0.24, 0.0)):
        turned(g, (x, 0.0, z * 1.6), (x * 0.85, 0.28 if x < 0 else 0.23, z * 0.5), [(0, 0.010), (0.3, 0.016), (0.5, 0.011), (0.8, 0.016), (1, 0.010)], 10, c)
    R, wc = 0.225, np.array([0.13, 0.52, 0.0])
    for z in (-0.045, 0.045):
        turned(g, (0.17, 0.24, z), (0.13, 0.53, z), [(0, 0.012), (0.3, 0.017), (0.6, 0.011), (1, 0.013)], 10, c)
    tube(g, [wc + (math.cos(t) * R, math.sin(t) * R, 0) for t in np.linspace(0, TAU, 44, endpoint=False)], 0.017, 8, lambda i, j, p: mul(OAK, 0.95), closed=True, ry=0.012, up=(0, 0, 1), square=0.4)
    lathe(g, [(0.0, -0.030), (0.020, -0.030), (0.030, -0.010), (0.030, 0.010), (0.020, 0.030), (0.0, 0.030)], 18, c, wc, FACE_Z, close=False)
    for a in np.linspace(0, TAU, 10, endpoint=False):
        d = np.array([math.cos(a), math.sin(a), 0])
        turned(g, wc + d * 0.024, wc + d * (R - 0.012), [(0, 0.006), (0.3, 0.011), (0.5, 0.006), (0.7, 0.010), (1, 0.006)], 8, c)
    rod(g.mat("steel"), wc - (0, 0, 0.055), wc + (0, 0, 0.055), 0.005, None, 8, TIN)
    # the flyer's posts, the bobbin with its yarn, the distaff with a cloud of wool
    for z in (-0.040, 0.050):
        turned(g.mat("wood"), (-0.17, 0.29, z), (-0.17, 0.46, z), [(0, 0.011), (0.5, 0.015), (1, 0.009)], 10, c)
    rod(g, (-0.17, 0.44, -0.06), (-0.17, 0.44, 0.09), 0.0055, None, 8, OAK)
    lathe(g.mat("gyapju"), [(0.006, -0.030), (0.020, -0.028), (0.026, 0.0), (0.020, 0.028), (0.006, 0.030)], 18, S(0.88, 0.83, 0.72), (-0.17, 0.44, 0.005), FACE_Z, close=False)
    turned(g.mat("wood"), (-0.22, 0.31, -0.06), (-0.26, 0.86, -0.10), [(0, 0.010), (0.4, 0.008), (1, 0.006)], 9, c)
    rnd = random.Random(3)
    from plants import blob
    lathe(g.mat("gyapju"), [(0.0, -0.10), (0.030, -0.09), (0.058, -0.03), (0.062, 0.03), (0.040, 0.09), (0.0, 0.115)], 26, lambda t, k, p: mul(S(0.90, 0.86, 0.76), 0.85 + 0.25 * fbm(p, 30, 2)), (-0.255, 0.78, -0.096), rmod=lambda t, k: 0.010 * math.sin(t * 5 + k * 2) + 0.006 * math.sin(t * 11 - k * 3), close=False)
    tube(g.mat("canvas"), spline([(-0.245, 0.70, -0.08), (-0.22, 0.58, -0.03), (-0.17, 0.465, 0.005)], 14), 0.0016, 4, S(0.88, 0.83, 0.72))
    # a basket of balls of wool beside it
    s0 = len(g.v)
    basket(g, 0.085, 0.075)
    for i, (x, z, c_) in enumerate(((0.0, 0.03, RED), (0.04, -0.025, S(0.88, 0.83, 0.72)), (-0.04, -0.02, NAVY))):
        lathe(g.mat("gyapju"), [(0.036 * math.sin(a), -0.036 * math.cos(a)) for a in np.linspace(0, math.pi, 12)], 16, c_, (x, 0.070, z), rot((1, 0, 1), 0.7 + i), close=False)
    g.move(np.eye(3), (-0.05, 0.0, 0.24), s0)
    return [build("rokka", g, 45.0)]


def mezes():
    """The beekeeper's corner: the honey spinner, a stand of jars, frames of comb."""
    g, glass = Geo(), Geo()
    zc = 0.24
    lathe(g.mat("steel"), [(0.0, 0.17), (0.195, 0.17), (0.200, 0.175), (0.200, 0.36), (0.204, 0.365), (0.200, 0.370), (0.200, 0.66), (0.208, 0.668), (0.200, 0.674), (0.192, 0.668), (0.192, 0.19), (0.0, 0.19)], 48, lambda t, k, p: S(0.70, 0.71, 0.70), (-0.32, 0, zc), close=False)
    for a in (0.4, 0.4 + TAU / 3, 0.4 + 2 * TAU / 3):
        d = np.array([math.cos(a), 0, math.sin(a)])
        rod(g.mat("iron"), np.array([-0.32, 0.30, zc]) + d * 0.205, np.array([-0.32, 0.0, zc]) + d * 0.225, 0.0110, None, 9, iron((a, 0, 0), 2))
    beam(g.mat("wood"), (-0.55, 0.690, zc), (-0.09, 0.690, zc), 0.060, 0.026, (0, 0, 1), 2, OAK, 3)
    g.mat("iron")
    rod(g, (-0.32, 0.68, zc), (-0.32, 0.76, zc), 0.011, None, 10, iron((0, 0, 0), 3))
    lathe(g, [(0.0, -0.012), (0.050, -0.012), (0.056, 0.0), (0.050, 0.012), (0.0, 0.012)], 26, lambda t, k, p: iron(p, 3), (-0.24, 0.745, zc), rot((0, 0, 1), math.pi / 2), close=False)
    tube(g, spline([(-0.235, 0.745, zc), (-0.19, 0.745, zc), (-0.185, 0.80, zc + 0.03), (-0.18, 0.835, zc + 0.045)], 12), 0.0065, 7, lambda i, j, p: iron(p, 3))
    rod(g.mat("wood"), (-0.185, 0.835, zc + 0.045), (-0.105, 0.835, zc + 0.045), 0.0125, None, 10, WALNUT)
    tube(g.mat("steel"), [(-0.32, 0.215, zc + 0.198), (-0.32, 0.215, zc + 0.250), (-0.32, 0.190, zc + 0.262)], [0.018, 0.018, 0.016], 12, BRASS)
    # the jars: honey, dark to light
    for y, d in ((0.24, 0.20), (0.56, 0.20)):
        planks(g, 0.02, 0.62, 0.02, 0.02 + d, y, 0.020, 1, lambda s: painted(WHITE, s), "deszka", 0.004, "x", 3, y, wear=0.13)
    for sx in (0.035, 0.605):
        for z in (0.04, 0.20):
            plank(g, (sx, 0, z), (sx, 0.78, z), 0.028, 0.028, (1, 0, 0), seed=sx + z, n=3)
    rnd = random.Random(4)
    for y in (0.24, 0.56):
        for i in range(5):
            for k in range(2):
                hon = mix(S(0.86, 0.52, 0.10), S(0.48, 0.20, 0.035), rnd.random())
                x, z = 0.090 + i * 0.112, 0.070 + k * 0.095
                r, h = 0.040, 0.118
                lathe(g.mat("glaze"), [(0.0, 0.003), (r - 0.005, 0.002), (r - 0.002, 0.006), (r - 0.002, h * 0.78), (0.0, h * 0.78)], 18, hon, (x, y, z), close=False)
                jar(g, glass, (x, y, z), r, h, None, S(0.72, 0.52, 0.18) if (i + k) % 3 else S(0.60, 0.14, 0.09))
    # frames of comb leaning against it
    for i, x in enumerate((0.10, 0.17)):
        s0 = len(g.v)
        for a, b, w in (((-0.17, 0), (0.17, 0), 0.022), ((-0.20, 0.24), (0.20, 0.24), 0.024), ((-0.16, 0), (-0.16, 0.24), 0.020), ((0.16, 0), (0.16, 0.24), 0.020)):
            beam(g.mat("wood"), (a[0], a[1], 0), (b[0], b[1], 0), w, 0.012, (0, 0, 1), 3 + i, PINE, 1)
        box(g.mat("card"), (0, 0.12, 0), (0.31, 0.215, 0.016), 0.004, None, lambda l, p: mix(S(0.78, 0.52, 0.16), S(0.50, 0.28, 0.07), smooth(-0.2, 0.4, fbm(p, 18, 3))))
        g.move(rot((0, 1, 0), 0.25 * i) @ rot((1, 0, 0), -0.24), (0.34 + 0.02 * i, 0.012, 0.34 + 0.055 * i), s0)
    return [build("mezes", g, 45.0), build("mezes_uveg", glass, 60.0, recalc=True)]


def festo():
    """The city girl's easel with a half-finished picture of the valley, tubes and brushes, boxes not yet unpacked."""
    g = Geo()
    P = lambda a, b: beam(g.mat("wood"), a, b, 0.028, 0.018, (1, 0, 0), a[0], PINE, 3)
    for x in (-0.20, 0.20):
        P((x * 1.35, 0.0, 0.10), (x * 0.35, 1.22, -0.10))
    P((0, 0.0, -0.38), (0, 1.12, -0.10))
    beam(g, (-0.30, 0.46, 0.055), (0.30, 0.46, 0.055), 0.050, 0.020, (0, 0, 1), 3, PINE, 3)
    W, H = 0.62, 0.46

    def paint(p, x, y):
        u, v = x / W + 0.5, y / H + 0.5
        c = mix(S(0.95, 0.66, 0.38), S(0.36, 0.42, 0.62), smooth(0.45, 1.0, v))
        c = mix(c, S(1.0, 0.86, 0.55), 0.9 * smooth(0.075, 0.045, math.hypot((u - 0.68) * 1.35, v - 0.66)))
        if v < 0.60 + 0.05 * math.sin(u * 5) + 0.02 * math.sin(u * 13):
            c = S(0.30, 0.34, 0.46)
        if v < 0.50 + 0.06 * math.sin(u * 4 + 2):
            c = S(0.30, 0.40, 0.22)
        if v < 0.36 + 0.02 * math.sin(u * 7) and u > 0.35:
            c = mix(S(0.86, 0.60, 0.42), S(0.28, 0.40, 0.52), abs(math.sin(v * 46)) * 0.8)       # the lake
        if v < 0.22 + 0.03 * math.sin(u * 9):
            c = S(0.24, 0.33, 0.14)
        X, Y = (u - 0.27) / 0.125, (v - 0.285) / 0.17
        if X * X + Y * Y < 1:             # and of course a snail before it
            a = math.atan2(Y, X)
            r = math.hypot(X, Y)
            c = mix(S(0.80, 0.52, 0.26), S(0.40, 0.20, 0.10), smooth(-0.2, 0.3, math.sin(r * 13 - a)))
        elif abs(v - 0.135 - 0.02 * math.sin(u * 20)) < 0.028 and 0.13 < u < 0.50 or (0.44 < u < 0.50 and 0.13 < v < 0.24):
            c = S(0.72, 0.60, 0.44)
        k = 0.9 + 0.2 * fbm((u * 22, v * 9, 0), 2, 4)
        return mul(mix(c, S(0.88, 0.85, 0.76), smooth(0.80, 0.97, u + 0.05 * math.sin(v * 25))), k)      # not finished on the right
    s0 = len(g.v)
    box(g.mat("vaszon"), (0, 0, -0.008), (W, H, 0.016), 0.003, None, S(0.84, 0.80, 0.70))
    n, m = 124, 92
    f0 = len(g.f)
    ids = [[g.vert(((i / n - 0.5) * W * 0.995, (j / m - 0.5) * H * 0.995, 0.0012), paint(None, (i / n - 0.5) * W, (j / m - 0.5) * H)) for j in range(m + 1)] for i in range(n + 1)]
    g.mat("vaszon")
    for i in range(n):
        for j in range(m):
            k = [(i, j), (i + 1, j), (i + 1, j + 1), (i, j + 1)]
            g.face([ids[a][b] for a, b in k], [(a / n * W, b / m * H) for a, b in k])
    g.turn(f0, (0, 0, 1))
    g.move(rot((1, 0, 0), -0.155), (0, 0.475 + H / 2, 0.040), s0)
    # a jar of brushes on a box of paints
    box(g.mat("card"), (0.46, 0.12, -0.08), (0.36, 0.24, 0.30), 0.006, None, lambda l, p: S(0.62, 0.47, 0.30))
    box(g, (0.44, 0.33, -0.10), (0.30, 0.18, 0.26), 0.006, ry(0.25), lambda l, p: S(0.66, 0.51, 0.33))
    for q in ((0.46, 0.2405, -0.08, 0.0), (0.44, 0.4205, -0.10, 0.25)):
        box(g.mat("plastic"), (q[0], q[1], q[2]), (0.045, 0.001, 0.305 if q[3] == 0 else 0.262), 0.0002, ry(q[3]), S(0.74, 0.62, 0.42))
    lathe(g.mat("glaze"), [(0.0, 0.0), (0.030, 0.0), (0.033, 0.070), (0.029, 0.070), (0.027, 0.006), (0.0, 0.006)], 18, S(0.30, 0.46, 0.52), (0.42, 0.421, -0.09), close=False)
    for i in range(6):
        a = i * 1.05
        b = np.array([0.42, 0.430, -0.09])
        d = np.array([math.cos(a) * 0.20, 1.0, math.sin(a) * 0.20])
        rod(g.mat("wood"), b, b + d * 0.135, 0.0026, None, 6, (S(0.62, 0.17, 0.12), S(0.75, 0.55, 0.20), S(0.2, 0.3, 0.4))[i % 3])
        tube(g.mat("canvas"), [b + d * 0.135, b + d * 0.150, b + d * 0.165], [0.0035, 0.0050, 0.0010], 6, (RED, NAVY, S(0.30, 0.40, 0.22), S(0.9, 0.86, 0.76), MUSTARD, S(0.2, 0.15, 0.12))[i])
    return [build("festo", g, 42.0)]


def harangok():
    """The bell-ringer's shelf: bells from a cow's to a chapel's, a rope coiled on a peg."""
    g = Geo()
    y0 = 0.96
    plank(g, (-0.52, y0, 0.090), (0.52, y0, 0.090), 0.170, 0.024, (0, 0, 1), seed=1, n=5)
    for x in (-0.42, 0.42):
        s0 = len(g.v)
        slab(g.mat("deszka"), [(0, 0), (0.15, 0), (0.10, -0.03), (0.045, -0.10), (0.03, -0.16), (0, -0.17)], -0.010, 0.010, lambda p: used(WHITE, 0.3), 0.003)
        g.move(np.array([[0, 0, 1], [0, 1, 0], [1, 0, 0]], float), (x, y0 - 0.012, 0), s0)
    bronze = S(0.52, 0.40, 0.20)
    for i, (x, R) in enumerate(((-0.36, 0.095), (-0.13, 0.075), (0.06, 0.058), (0.205, 0.044))):
        prof = [(0.0, 1.62), (0.18, 1.60), (0.42, 1.52), (0.54, 1.38), (0.60, 1.05), (0.66, 0.65), (0.78, 0.30), (0.95, 0.08), (1.0, 0.0), (0.93, 0.0), (0.74, 0.28), (0.60, 0.65), (0.0, 1.30)]
        lathe(g.mat("arany"), [(r * R, h * R) for r, h in prof], 36, lambda t, k, p, i=i: mul(mix(bronze, S(0.24, 0.36, 0.28), 0.55 * smooth(0.05, 0.5, fbm(p, 26, i))), 0.9), (x, y0 + 0.014, 0.10), close=False)
        for h in (0.42, 1.12):
            tube(g, [(x + math.cos(t) * R * (0.73 if h < 1 else 0.595), y0 + 0.014 + h * R, 0.10 + math.sin(t) * R * (0.73 if h < 1 else 0.595)) for t in np.linspace(0, TAU, 30, endpoint=False)], R * 0.022, 6, bronze, closed=True)
        tube(g, spline([(x - R * 0.2, y0 + 0.014 + R * 1.58, 0.10), (x - R * 0.16, y0 + 0.014 + R * 1.86, 0.10), (x + R * 0.16, y0 + 0.014 + R * 1.86, 0.10), (x + R * 0.2, y0 + 0.014 + R * 1.58, 0.10)], 12), R * 0.075, 7, bronze)
    s0 = len(g.v)
    bell(g, 1.0)
    g.move(np.eye(3), (0.34, y0 + 0.128, 0.10), s0)
    s0 = len(g.v)
    bell(g, 0.8, 4)
    g.move(rot((0, 1, 0), 0.6), (0.45, y0 + 0.106, 0.09), s0)
    # the old bell rope
    rod(g.mat("wood"), (0.30, y0 - 0.12, 0.0), (0.30, y0 - 0.105, 0.080), 0.012, 0.010, 10, WALNUT)
    for k in range(4):
        L_ = 0.30 + 0.016 * k
        tube(g.mat("canvas"), [(0.30 + math.sin(t) * (0.055 + 0.008 * k), y0 - 0.12 - L_ / 2 + math.cos(t) * L_ / 2, 0.045 + 0.010 * (k % 2) + 0.004 * math.sin(t * 3)) for t in np.linspace(0, TAU, 40, endpoint=False)], 0.0085, 7, lambda i, j, p: mul(S(0.72, 0.60, 0.40), 0.82 + 0.25 * ((i + j) % 2)), closed=True)
    tube(g.mat("gyapju"), [(0.30, y0 - 0.44, 0.07), (0.302, y0 - 0.52, 0.07), (0.30, y0 - 0.60, 0.07)], [0.010, 0.017, 0.013], 10, lambda i, j, p: (RED, LINEN, S(0.24, 0.40, 0.26))[int((p[1] + 5) / 0.022) % 3])
    return [build("harangok", g, 45.0)]


def vadasz():
    """The forester's wall: antlers that were shed, a rucksack, field glasses, boots under it."""
    g = Geo()
    y0 = 1.28
    rnd = random.Random(6)
    for x, k, m in ((-0.30, 1.0, 1), (0.16, 0.78, -1)):
        s0 = len(g.v)
        slab(g.mat("wood"), [(0, -0.12), (0.055, -0.07), (0.075, 0.02), (0.05, 0.08), (0, 0.095), (-0.05, 0.08), (-0.075, 0.02), (-0.055, -0.07)], 0.0, 0.018, lambda p: mul(WALNUT, 1.1), 0.005)
        for s in (-1, 1):
            bone = lambda i, j, p: mix(S(0.56, 0.44, 0.30), S(0.86, 0.80, 0.68), smooth(0.05, 0.30, p[1]) * 0.8)
            B = spline([(s * 0.022, 0.02, 0.018), (s * 0.050, 0.07, 0.055), (s * 0.125, 0.15, 0.080), (s * 0.165, 0.27, 0.070), (s * 0.130, 0.37, 0.060)], 24)
            tube(g.mat("cane"), B, np.linspace(0.0145, 0.0045, 24), 9, bone)
            for t, v in ((3, (s * 0.02, 0.055, 0.080)), (10, (s * 0.030, 0.075, 0.075)), (17, (-s * 0.055, 0.085, 0.030))):
                tube(g, spline([B[t], B[t] + np.array(v) * 0.6, B[t] + np.array(v) * (1.1, 1.35, 0.9)], 9), np.linspace(0.0095, 0.0022, 9), 7, bone)
        g.move(np.eye(3) * k, (x, y0 - (0.02 if m > 0 else 0.10), 0.0), s0)
    # the rucksack and the field glasses on pegs
    plank(g, (-0.46, 0.92, 0.012), (0.56, 0.92, 0.012), 0.070, 0.020, (0, 1, 0), seed=2, n=5)
    for x in (-0.28, 0.06, 0.40):
        turned(g.mat("wood"), (x, 0.915, 0.018), (x, 0.935, 0.085), [(0, 0.012), (0.8, 0.009), (0.88, 0.015), (1, 0.010)], 10, WALNUT)
    s0 = len(g.v)
    lathe(g.mat("canvas"), [(0.0, -0.30), (0.085, -0.295), (0.120, -0.25), (0.128, -0.14), (0.110, -0.05), (0.062, -0.020), (0.0, -0.016)], 30, lambda t, k, p: mul(S(0.34, 0.36, 0.22), 0.85 + 0.3 * fbm(p, 14, 2)), sz=0.62, rmod=lambda t, k: 0.006 * math.sin(t * 7 + k), close=False)
    box(g.mat("canvas"), (0, -0.17, 0.082), (0.125, 0.105, 0.034), 0.014, None, S(0.31, 0.33, 0.20))
    for sx in (-1, 1):
        box(g.mat("leather"), (sx * 0.045, -0.095, 0.078), (0.016, 0.110, 0.006), 0.002, rot((1, 0, 0), -0.22), S(0.34, 0.20, 0.11))
    tube(g.mat("leather"), spline([(-0.03, -0.03, 0.0), (0, 0.012, 0.004), (0.03, -0.03, 0.0)], 10), 0.007, 6, S(0.34, 0.20, 0.11))
    g.move(np.eye(3), (-0.28, 0.915, 0.085), s0)
    s0 = len(g.v)
    for sx in (-1, 1):
        lathe(g.mat("black"), [(0.0, 0.0), (0.017, 0.0), (0.019, 0.010), (0.019, 0.030), (0.026, 0.055), (0.030, 0.100), (0.031, 0.112), (0.026, 0.112), (0.0, 0.104)], 20, lambda t, k, p: S(0.07, 0.07, 0.07) if k not in (6, 7) else BRASS, (sx * 0.034, -0.300, 0.0), close=False)
    rod(g, (-0.02, -0.255, 0), (0.02, -0.255, 0), 0.010, None, 10, S(0.07, 0.07, 0.07))
    tube(g.mat("leather"), spline([(-0.055, -0.24, 0), (-0.045, -0.10, 0.004), (0.0, 0.010, 0.006), (0.045, -0.10, 0.004), (0.055, -0.24, 0)], 26), 0.0042, 6, S(0.26, 0.15, 0.09))
    g.move(np.eye(3), (0.06, 0.915, 0.055), s0)
    s0 = len(g.v)
    on_hook(g, 0.62, 0.165, 0.060, S(0.24, 0.32, 0.20), 5.3, "filc", collar=S(0.40, 0.42, 0.22), buttons=S(0.80, 0.72, 0.55))
    g.move(np.eye(3), (0.40, 0.910, 0.030), s0)
    # boots under it
    for i, x in enumerate((-0.33, -0.21)):
        s0 = len(g.v)
        lathe(g.mat("rubber"), [(0.044, 0.24), (0.047, 0.235), (0.045, 0.10), (0.047, 0.045), (0.040, 0.012), (0.0, 0.010)], 22, S(0.17, 0.24, 0.14), close=False)
        tube(g, spline([(0, 0.045, 0.0), (0, 0.040, 0.05), (0, 0.030, 0.10)], 9), [0.043, 0.045, 0.045, 0.044, 0.043, 0.041, 0.038, 0.032, 0.022], 14, S(0.17, 0.24, 0.14), ry=[0.040, 0.038, 0.035, 0.033, 0.031, 0.029, 0.027, 0.023, 0.016], up=(0, 1, 0))
        box(g, (0, 0.008, 0.045), (0.082, 0.016, 0.195), 0.007, None, S(0.09, 0.10, 0.08))
        g.move(rot((0, 1, 0), 0.1 - 0.35 * i), (x, 0.0, 0.10), s0)
    return [build("vadasz", g, 45.0)]


def allomasi():
    """The station-master's table: the telegraph, the bell telephone, a hand lamp, his signal disc, the ticket rack over it."""
    g = Geo()
    W, D, H = 0.98, 0.46, 0.585
    planks(g, -W / 2, W / 2, 0.0, D, H, 0.028, 4, tone(OAK, 0.12), "wood", 0.006, "x", 6, 7.0)
    for sx in (-1, 1):
        for z in (0.05, D - 0.05):
            leg(g, (sx * (W / 2 - 0.07), z), H - 0.028, 0.034, OAK, "wood")
    plank(g, (-W / 2 + 0.09, H - 0.075, D - 0.05), (W / 2 - 0.09, H - 0.075, D - 0.05), 0.090, 0.018, (0, 1, 0), OAK, 3, 5, mat="wood", wear=0.0)
    # the telegraph: base, reel of paper, key
    x0 = -0.24
    box(g.mat("wood"), (x0, H + 0.018, 0.23), (0.32, 0.036, 0.20), 0.006, None, mul(WALNUT, 1.05))
    box(g.mat("steel"), (x0 - 0.06, H + 0.085, 0.22), (0.110, 0.098, 0.080), 0.006, None, BRASS)
    lathe(g.mat("card"), [(0.0, -0.007), (0.058, -0.007), (0.058, 0.007), (0.0, 0.007)], 32, S(0.90, 0.85, 0.70), (x0 + 0.075, H + 0.110, 0.20), FACE_Z, close=False)
    lathe(g.mat("steel"), [(0.0, -0.010), (0.013, -0.010), (0.013, 0.012), (0.0, 0.012)], 14, BRASS, (x0 + 0.075, H + 0.110, 0.20), FACE_Z, close=False)
    rod(g, (x0 + 0.075, H + 0.036, 0.185), (x0 + 0.075, H + 0.110, 0.185), 0.006, None, 8, BRASS)
    strip_ = spline([(x0 + 0.05, H + 0.160, 0.20), (x0 - 0.02, H + 0.146, 0.215), (x0 - 0.14, H + 0.125, 0.235), (x0 - 0.20, H + 0.060, 0.28), (x0 - 0.17, H + 0.006, 0.34), (x0 - 0.05, H + 0.004, 0.38)], 30)
    tube(g.mat("card"), strip_, 0.0012, 4, S(0.92, 0.88, 0.74), ry=0.0065, up=(0, 0, 1), square=1.0, caps="flat")
    lever = [(x0 + 0.02, H + 0.052, 0.29), (x0 + 0.13, H + 0.058, 0.29)]
    tube(g.mat("steel"), lever, 0.0050, 8, BRASS)
    lathe(g.mat("black"), [(0.0, 0.0), (0.006, 0.0), (0.005, 0.010), (0.015, 0.014), (0.014, 0.020), (0.0, 0.022)], 14, S(0.05, 0.05, 0.05), (x0 + 0.13, H + 0.060, 0.29), close=False)
    # the lamp with a red and a green glass
    lx, lz = 0.18, 0.16
    lathe(g.mat("painted_steel"), [(0.0, 0.0), (0.052, 0.0), (0.054, 0.006), (0.054, 0.120), (0.048, 0.128), (0.030, 0.150), (0.030, 0.165), (0.036, 0.170), (0.0, 0.182)], 28, S(0.12, 0.13, 0.13), (lx, H, lz), close=False)
    tube(g.mat("steel"), spline([(lx - 0.050, H + 0.12, lz), (lx - 0.058, H + 0.19, lz), (lx, H + 0.230, lz), (lx + 0.058, H + 0.19, lz), (lx + 0.050, H + 0.12, lz)], 22), 0.0036, 6, TIN)
    for a, c in ((math.pi / 2, S(0.95, 0.90, 0.70)), (math.pi / 2 + 2.1, S(0.75, 0.05, 0.03)), (math.pi / 2 - 2.1, S(0.05, 0.50, 0.18))):
        d = np.array([math.cos(a), 0, math.sin(a)])
        M = np.stack([np.cross((0, 1, 0), d), d, np.cross(np.cross((0, 1, 0), d), d)], 1)
        lathe(g.mat("steel"), [(0.030, 0.0), (0.033, 0.006), (0.027, 0.009), (0.025, 0.005)], 22, BRASS, np.array([lx, H + 0.066, lz]) + d * 0.050, M, close=False)
        lathe(g.mat("glaze"), [(0.026, 0.004), (0.015, 0.010), (0.0, 0.012)], 18, c, np.array([lx, H + 0.066, lz]) + d * 0.050, M, close=False)
    # the signal disc, a punch, tickets
    s0 = len(g.v)
    lathe(g.mat("painted_steel"), [(0.0, 0.0), (0.066, 0.0), (0.070, 0.003), (0.066, 0.006), (0.0, 0.006)], 32, lambda t, k, p: S(0.92, 0.91, 0.86) if math.hypot(p[0], p[2]) > 0.046 else S(0.10, 0.42, 0.20), (0, 0, 0), close=False)
    rod(g.mat("wood"), (0.066, 0.003, 0), (0.215, 0.003, 0), 0.0080, 0.0095, 10, WALNUT)
    g.move(rot((0, 1, 0), 0.5), (0.20, H + 0.004, 0.35), s0)
    y1 = 0.98
    box(g.mat("wood"), (0.10, y1 + 0.19, 0.05), (0.56, 0.38, 0.10), 0.004, None, mul(WALNUT, 0.8))
    for i in range(7):
        for k in range(4):
            c = (S(0.86, 0.80, 0.62), S(0.72, 0.42, 0.30), S(0.52, 0.62, 0.52), S(0.52, 0.56, 0.68))[(i + k) % 4]
            x, y = 0.10 - 0.231 + i * 0.077, y1 + 0.052 + k * 0.092
            box(g.mat("black"), (x, y, 0.1005), (0.066, 0.080, 0.002), 0.001, None, S(0.05, 0.04, 0.03))
            box(g.mat("card"), (x, y - 0.012, 0.1025), (0.050, 0.046 + 0.004 * ((i * 3 + k) % 3), 0.004), 0.001, None, c)
    # his flag in a tube beside it, a bench clock over it
    s0 = len(g.v)
    clock(g, 0.090)
    g.move(np.eye(3), (-0.33, 1.24, 0), s0)
    return [build("allomasi", g, 42.0)]


def muhely():
    """The tractor driver's bench: a carburettor in pieces, tins, a wheel leaning on the wall."""
    g = Geo()
    W, D, H = 1.05, 0.44, 0.585
    planks(g, -W / 2, W / 2, 0.02, D, H, 0.040, 3, tone(S(0.50, 0.38, 0.25), 0.2), "wood", 0.006, "x", 7, 3.0)
    for sx in (-1, 1):
        for z in (0.07, D - 0.05):
            plank(g, (sx * (W / 2 - 0.06), 0, z), (sx * (W / 2 - 0.06), H - 0.04, z), 0.062, 0.062, (1, 0, 0), S(0.50, 0.38, 0.25), z, 3, mat="wood", wear=0.0)
        plank(g, (sx * (W / 2 - 0.06), 0.16, 0.07), (sx * (W / 2 - 0.06), 0.16, D - 0.05), 0.050, 0.022, (0, 1, 0), S(0.48, 0.36, 0.24), sx, 2, mat="wood", wear=0.0)
    planks(g, -W / 2 + 0.05, W / 2 - 0.05, 0.05, D - 0.04, 0.200, 0.020, 2, tone(S(0.46, 0.35, 0.23), 0.2), "wood", 0.004, "x", 5, 6.0)
    from shed import oil_can, toolbox, vice
    for fn, at, a, k in ((toolbox, (-0.22, 0.201, 0.22), 0.1, 1.0), (vice, (-0.36, H + 0.001, 0.30), 0.0, 1.0), (oil_can, (0.24, H + 0.001, 0.14), 0.7, 1.0)):
        placed(g, fn, at, ry(a), k)
    # the engine part
    al = lambda t, k, p: mul(S(0.60, 0.60, 0.58), 0.8 + 0.3 * fbm(p, 20, 2))
    s0 = len(g.v)
    lathe(g.mat("alu"), [(0.0, 0.0), (0.050, 0.0), (0.052, 0.010), (0.046, 0.014), (0.046, 0.050), (0.055, 0.054), (0.055, 0.062), (0.030, 0.066), (0.028, 0.105), (0.0, 0.106)], 24, al, close=False)
    lathe(g, [(0.018, -0.050), (0.034, -0.050), (0.034, -0.040), (0.022, -0.036), (0.022, 0.050), (0.034, 0.054), (0.034, 0.062), (0.018, 0.062)], 20, al, (0, 0.036, 0), FACE_Z, close=False)
    g.move(ry(0.4), (0.02, H + 0.001, 0.26), s0)
    for i, (x, z) in enumerate(((0.12, 0.30), (0.15, 0.24), (0.11, 0.35), (0.19, 0.32))):
        lathe(g.mat("steel"), [(0.006, 0.0), (0.012, 0.0), (0.012, 0.008), (0.006, 0.008)], 6 if i % 2 else 16, S(0.62, 0.61, 0.58), (x, H + 0.001, z), close=True)
    for i, (x, c, h) in enumerate(((0.36, S(0.60, 0.14, 0.09), 0.13), (0.46, S(0.16, 0.28, 0.44), 0.10))):
        lathe(g.mat("painted_steel"), [(0.0, 0.0), (0.040, 0.0), (0.042, 0.004), (0.042, h - 0.004), (0.040, h), (0.034, h), (0.034, h - 0.006), (0.0, h - 0.006)], 26, used(c, 0.3), (x, H + 0.001, 0.15), close=False)
    # a front wheel of the tractor
    s0 = len(g.v)
    tube(g.mat("rubber"), [(math.cos(t) * 0.205, math.sin(t) * 0.205, 0) for t in np.linspace(0, TAU, 40, endpoint=False)], 0.058, 14, lambda i, j, p: mul(S(0.10, 0.098, 0.095), 1 + 0.2 * fbm(p, 14, 2)), closed=True, ry=0.050, up=(0, 0, 1))
    for i in range(3):
        tube(g, [(math.cos(t) * 0.262, math.sin(t) * 0.262, -0.026 + i * 0.026) for t in np.linspace(0, TAU, 40, endpoint=False)], 0.0070, 5, S(0.085, 0.083, 0.08), closed=True)
    lathe(g.mat("painted_steel"), [(0.0, 0.010), (0.055, 0.012), (0.075, -0.010), (0.140, -0.016), (0.155, 0.030), (0.162, 0.030), (0.150, -0.030), (0.0, -0.022)], 34, used(S(0.66, 0.16, 0.08), 0.35), M=FACE_Z, close=False)
    g.move(rot((1, 0, 0), -0.22) @ rot((0, 0, 1), 0.3), (0.74, 0.262, 0.145), s0)
    return [build("muhely", g, 45.0)]


def lisztes():
    """The miller's sacks, the biggest with its scoop in it, and a sieve on the wall."""
    g = Geo()
    prof = [(0.0, 0.0), (0.10, 0.0), (0.150, 0.004), (0.182, 0.026), (0.196, 0.070), (0.204, 0.13), (0.206, 0.22), (0.200, 0.32), (0.180, 0.40), (0.140, 0.455), (0.090, 0.490), (0.050, 0.512), (0.034, 0.530), (0.036, 0.545), (0.060, 0.580), (0.076, 0.610), (0.040, 0.565), (0.0, 0.550)]
    fl = S(0.90, 0.86, 0.76)
    for i, (x, z, a, k) in enumerate(((-0.40, 0.22, 0.3, 1.0), (0.02, 0.23, 1.7, 1.05), (-0.18, 0.58, 2.9, 0.88))):
        s0 = len(g.v)
        c = lambda t, k_, p, i=i: mix(mul(fl, 0.86 + 0.18 * fbm(p, 6, i)), S(0.22, 0.32, 0.48), 0.75 if abs(p[1] - 0.24) < 0.012 or abs(p[1] - 0.275) < 0.006 else 0.0)
        lathe(g.mat("canvas"), prof, 40, c, rmod=lambda t, j, i=i: (0.012 * math.sin(t * 3 + i) + 0.006 * math.sin(t * 7 + j)) * (1 if 1 < j < 10 else 0.3) + (0.006 * math.sin(t * 11) if j > 9 else 0), close=False)
        tube(g.mat("canvas"), [(math.cos(t) * 0.040, 0.536, math.sin(t) * 0.040) for t in np.linspace(0, TAU, 16, endpoint=False)], 0.0045, 6, S(0.62, 0.50, 0.32), closed=True)
        g.move(ry(a) * k, (x, 0, z), s0)
    # an open one
    s0 = len(g.v)
    lathe(g.mat("canvas"), [(0.0, 0.0), (0.12, 0.0), (0.180, 0.012), (0.200, 0.08), (0.204, 0.22), (0.196, 0.30), (0.214, 0.325), (0.226, 0.305), (0.222, 0.270), (0.226, 0.320), (0.206, 0.345), (0.184, 0.320), (0.182, 0.28)], 40, lambda t, k, p: mul(fl, 0.84 + 0.2 * fbm(p, 6, 9)), rmod=lambda t, j: 0.008 * math.sin(t * 5 + j) if j < 12 else 0, close=False)
    lathe(g.mat("card"), [(0.186, 0.285), (0.12, 0.318), (0.0, 0.335)], 26, lambda t, k, p: mul(S(0.95, 0.93, 0.87), 0.95 + 0.06 * fbm(p, 30, 2)), rmod=lambda t, k: 0.0, close=False)
    tube(g.mat("wood"), [(0.03, 0.30, 0.02), (0.07, 0.40, 0.05), (0.11, 0.48, 0.08)], [0.020, 0.011, 0.012], 10, PINE)
    g.move(np.eye(3), (0.44, 0, 0.26), s0)
    # the sieve
    s0 = len(g.v)
    lathe(g.mat("wood"), [(0.155, 0.0), (0.162, 0.0), (0.162, 0.075), (0.155, 0.075)], 44, mul(PINE, 0.95), close=True)
    lathe(g.mat("canvas"), [(0.0, 0.012), (0.156, 0.012)], 24, S(0.80, 0.76, 0.66), close=False)
    g.move(FACE_Z, (0.36, 1.16, 0.0), s0)
    return [build("lisztes", g, 50.0)]


ALL = [asztal, terito, szek, hokedli, pad_belso, agy, tulipanos, szekreny, kredenc, polc, sparhelt, kemence, fakosar, lampa, fuggony, szonyeg, kepek, falvedo, ora, fogas, mosdo, fuzer, teriteken,
       karosszek, tevedoboz, konyvespolc, iroasztal, halo, varrogep, rokka, mezes, festo, harangok, vadasz, allomasi, muhely, lisztes]
PLAIN = ("_parazs", "_korte", "_kep", "_uveg")          # nothing to shade on these


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    done = []
    for fn in ALL:
        if not ONLY or fn.__name__ in ONLY:
            print("making", fn.__name__, flush=True)
            done += fn()
    for o in done:
        if not o.name.endswith(PLAIN) and not o.name.startswith(("szonyeg", "terito", "falvedo", "fuggony")):
            bake_ao([o], 0.8, 16, 0.18, 0.22)
    for o in done:
        print("part %-18s %6d tris  %s" % (o.name, tris(o), [m.name for m in o.data.materials]))
    export(OUT, done)
    print("exported", OUT)


if __name__ == "__main__":
    main()
