"""What stands round the Csigabusz (part busz_udvar, built by busz.py): two camping chairs and a folding
table under the edge of the awning, the water roller, the hook-up cable on its reel, the chocks."""
import math

import numpy as np

import outside
from aprosag import flask
from busz_alak import AXLES, BACK, CREAM, MUDDY, RUST, WHEEL_Y, alu
from rooms import PINE, tone
from shapes import S, TAU, Geo, board, build, fbm, lathe, mix, mul, rod, rot, screw, smooth, spline, tube, unit, worn
from shed import slab
from soft import sheet
from things import mug, placed, planks, plate, ry

CHAIRS = ((-3.700, 2.100, 0.50, 0), (-2.850, 2.250, -0.30, 1))      # x, z, which way it faces, its cloth
TABLE = (-3.260, 2.690)
REEL = (-4.850, 1.420)
ROLLER = (-4.330, -0.560)
tin = lambda *a: alu(a[-1], 1.02)


def chair(g, at, a, col, stripe, seed=0.0):
    """A folding camping chair: tubes crossed at the sides, a slung seat and back, wooden arms."""
    s0 = len(g.v)
    W = 0.232
    pipe = lambda pts, r=0.0095, n=26: tube(g.mat("alu"), spline(pts, n), r, 8, tin)
    post = lambda y: -0.205 - (y - 0.560) * 0.276
    for sx in (-1, 1):
        x, xx = sx * W, sx * (W + 0.021)
        pipe([(x, 0.012, 0.236), (x, 0.030, 0.222), (x, 0.200, 0.068), (x, 0.385, -0.095), (x, 0.560, -0.205), (x, 0.862, post(0.862))], n=34)
        pipe([(xx, 0.012, -0.236), (xx, 0.030, -0.222), (xx, 0.200, -0.066), (xx, 0.400, 0.122), (xx, 0.592, 0.178)])
        pipe([(x, 0.404, -0.112), (x, 0.408, 0.02), (x, 0.410, 0.176)], 0.0088, 10)
        rod(g.mat("steel"), (x - sx * 0.012, 0.133, 0.004), (xx + sx * 0.013, 0.133, 0.004), 0.0060, None, 10, S(0.55, 0.55, 0.54))
        g.mat("wood")
        board(g, (xx, 0.604, -0.222), (xx, 0.606, 0.236), 0.050, 0.020, (1, 0, 0), lambda q, t, p: mul(S(0.56, 0.38, 0.22), 1 + 0.14 * fbm((p[0] * 9, p[2] * 2, seed), 3, seed)), 0.006, 6, seed=seed + sx, ends=0.9)
        for z in (-0.196, 0.176):
            screw(g, (xx, 0.6162, z), (0, 1, 0), 0.0045, S(0.60, 0.58, 0.53))
        rod(g.mat("rubber"), (x, 0.0, 0.243), (x, 0.030, 0.216), 0.0125, None, 9, S(0.07, 0.07, 0.068))
        rod(g, (xx, 0.0, -0.243), (xx, 0.030, -0.216), 0.0125, None, 9, S(0.07, 0.07, 0.068))
    pipe([(-W, 0.060, 0.193), (0, 0.060, 0.193), (W, 0.060, 0.193)], 0.0075, 4)
    pipe([(-W - 0.021, 0.060, -0.193), (0, 0.060, -0.193), (W + 0.021, 0.060, -0.193)], 0.0075, 4)

    def cloth(p, u, v, side):
        c = stripe if min(abs(u - 0.33), abs(u - 0.67)) < 0.040 else (mul(stripe, 0.92) if min(abs(u - 0.26), abs(u - 0.74)) < 0.010 else col)
        c = mul(c, (1 + 0.08 * fbm((p[0], p[1] * 2, p[2] * 2), 5, seed)) * (0.80 if min(v, 1 - v) < 0.035 else 1.0))
        return mix(c, S(0.42, 0.38, 0.30), 0.20 * smooth(0.0, 0.6, fbm(p, 6, seed + 3)))

    def sling(path, at_v):
        way = spline(path, 48)
        L = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(way, axis=0), axis=1))])
        L /= L[-1]
        return lambda u, v: at_v(np.array([np.interp(u, L, way[:, 0]), np.interp(u, L, way[:, 1])]), v)
    e = 0.0118
    half = [(-W + 0.026, -0.0095), (-W + 0.004, -e), (-W - e, 0.0), (-W, e), (-W + 0.030, 0.0035), (-0.105, -0.026)]
    path = half + [(0.0, -0.036)] + [(-x, y) for x, y in half[::-1]]
    sheet(g, sling(path, lambda q, v: np.array([q[0], 0.4065 + q[1] * (1.0 + 0.22 * math.sin(v * math.pi)) + 0.006 * v, -0.108 + 0.280 * v])), 40, 10, cloth, 0.0024, "canvas")
    sheet(g, sling(path, lambda q, v: np.array([q[0], 0.588 + 0.262 * v, post(0.588 + 0.262 * v) + q[1] * (0.72 + 0.34 * v)])), 40, 10, cloth, 0.0024, "canvas")
    g.move(rot((0, 1, 0), a), at, s0)


def table(g, at, a):
    s0 = len(g.v)
    hx, hz, y = 0.315, 0.225, 0.590
    planks(g, -hx + 0.012, hx - 0.012, -hz + 0.012, hz - 0.012, y, 0.014, 6, tone(PINE, 0.10), "wood", 0.003, "x", 5, 4.0, gap=0.004)
    g.mat("alu")
    P = [(-hx, -hz), (hx, -hz), (hx, hz), (-hx, hz)]
    for p, q in zip(P, P[1:] + P[:1]):
        side = unit(np.array([p[1] - q[1], 0, q[0] - p[0]]))
        board(g, (p[0], y - 0.006, p[1]), (q[0], y - 0.006, q[1]), 0.024, 0.010, (0, 1, 0), lambda i, t, c: alu(c, 1.05), 0.003, 3)
    pipe = lambda pts, r=0.0095: tube(g, spline(pts, 22), r, 8, tin)
    for sz in (-1, 1):
        z, zz = sz * (hz - 0.030), sz * (hz - 0.050)
        pipe([(-0.250, 0.010, z), (-0.236, 0.030, z), (0.0, 0.300, z), (0.236, 0.565, z), (0.250, 0.576, z)])
        pipe([(0.250, 0.010, zz), (0.236, 0.030, zz), (0.0, 0.300, zz), (-0.236, 0.565, zz), (-0.250, 0.576, zz)])
        rod(g, (0.0, 0.300, z + sz * 0.012), (0.0, 0.300, zz - sz * 0.012), 0.0058, None, 9, S(0.55, 0.55, 0.54))
    for x, z in ((-0.236, hz - 0.030), (0.236, hz - 0.050)):
        pipe([(x, 0.040, -z), (x, 0.040, 0), (x, 0.040, z)], 0.0075)
    # tea is out
    mug(g, (-0.155, y, 0.070), 0.040, 0.078, S(0.62, 0.17, 0.11), a=0.8)
    mug(g, (0.055, y, -0.095), 0.040, 0.078, S(0.86, 0.82, 0.70), a=-2.0)
    placed(g, flask, (0.205, y, 0.060), ry(0.7), 1.0)
    plate(g, (-0.075, y, -0.085), 0.070, S(0.88, 0.86, 0.79), S(0.20, 0.36, 0.42))
    g.mat("clay")
    for dx, dz in ((-0.016, 0.004), (0.020, 0.014), (0.006, -0.024)):       # pogácsa
        lathe(g, [(0.0, 0.0), (0.019, 0.0), (0.0215, 0.009), (0.019, 0.019), (0.011, 0.023), (0.0, 0.0235)], 14, lambda t, k, p: S(0.80, 0.56, 0.26) if k < 3 else S(0.68, 0.40, 0.14), (-0.075 + dx, y + 0.009, -0.085 + dz), close=False)
    g.move(rot((0, 1, 0), a), at, s0)


def chock(g, x, z, toward):
    """A yellow wedge pushed under a wheel whose middle is at x; toward: the side it stands on."""
    s0 = len(g.v)
    ylw = S(0.86, 0.60, 0.05)
    g.mat("painted_steel")
    slab(g, [(-0.120, 0.0), (0.120, 0.0), (0.112, 0.022), (0.060, 0.050), (0.0, 0.088), (-0.052, 0.128), (-0.086, 0.128), (-0.120, 0.090)], -0.085, 0.085, lambda p: worn(mix(ylw, MUDDY, 0.55 * smooth(0.06, 0.0, p[1])), 0.35), 0.004)
    g.move(rot((0, 1, 0), math.pi if toward > 0 else 0.0), (x + toward * 0.270, 0.004, z), s0)


def cable(g):
    """The orange hook-up cable from its socket on the back down to the reel in the grass."""
    org = S(0.82, 0.24, 0.025)
    p = BACK.at(0.500, 1.436, 0.055)
    g.mat("plastic")
    n = BACK.out(0.500, 1.436)
    rod(g, p - n * 0.024, p + n * 0.010 - (0, 0.004, 0), 0.026, 0.022, 14, S(0.10, 0.22, 0.46), 0.004)
    q = p + n * 0.030 - (0, 0.030, 0)
    rod(g, p + n * 0.008, q, 0.021, 0.014, 12, S(0.10, 0.22, 0.46), 0.003)
    g.mat("rubber")
    x, z = REEL
    P = spline([tuple(p + n * 0.020 - (0, 0.018, 0)), (q[0] - 0.012, q[1] - 0.06, 0.503), (-3.965, 1.05, 0.520), (-3.985, 0.55, 0.560), (-4.010, 0.16, 0.610), (-4.075, 0.024, 0.665), (-4.200, 0.013, 0.760),
                (-4.330, 0.013, 0.930), (-4.300, 0.013, 1.140), (-4.420, 0.013, 1.290), (x + 0.200, 0.020, z - 0.030), (x + 0.125, 0.100, z + 0.010)], 110)
    tube(g, P, 0.0078, 7, lambda i, j, c: mix(org, MUDDY, 0.4 * smooth(0.06, 0.0, c[1])))
    outside.cable_reel(g, (x, 0.0, z), 0.35)


def udvar():
    g = Geo()
    cream = mul(CREAM, 0.92)
    for (x, z, a, k) in CHAIRS:
        chair(g, (x, 0.0, z), a, (S(0.110, 0.320, 0.313), S(0.60, 0.120, 0.085))[k], cream, 3.0 + k * 5)
    table(g, (TABLE[0], 0.0, TABLE[1]), 0.12)
    chock(g, AXLES[0], 1.010, -1)
    chock(g, AXLES[1], 1.010, 1)
    chock(g, AXLES[0], -1.010, -1)
    chock(g, AXLES[1], -1.010, 1)
    cable(g)
    placed(g, lambda q: outside._roller(q, (0, 0, 0)), (ROLLER[0], 0.0, ROLLER[1]), ry(math.pi / 2 + 0.15))
    return [build("busz_udvar", g, 45.0)]


ALL = [udvar]
