"""The general store of Snail Hollow: a long clapboard house behind a false front, a porch of boards before it. Used by
falu.py.

  bolt        everything of a colour of its own, with what lies in its two shop windows; bolt_szin the siding and
              bolt_disz the door and the frames of the windows (both pale, the game paints them)
  bolt_uveg   the panes, bolt_teto the roof, bolt_felirat the letters on its front

It stands like the houses: its length along x, the street before +z."""
import math

import numpy as np

from epulet import MOSS, TIN, Plane, Slope, downpipe, gutter, paint_on, panel_door, plank_door, rect
from hazak import WH, WHITE, WW, base, bracket, corners, cuts, frieze, opening
from plants import blob
from shapes import S, TAU, Geo, board, box, build, fbm, lathe, loft, mix, mul, rod, rot, smooth, spline, tube, unit, worn
from usa import (PAINT, Below, bar, beadboard, brick_chimney, caps, casing, clapboard, decking, eaves, face, flashing, lath, louvers, paint, reveal, sash, shingles, stick,
                 tin)

BX, BZ, BP = 4.95, 2.95, 2.98            # half its length and width, and the height of its walls
STEEP = 0.80
B_RIDGE = BP + BZ * STEEP
WALK = 0.155                             # the boards before the door
OUT = 1.50                               # how far they reach
TOP, PEAK = 4.12, 4.66                   # the false front, and its middle


def bolt():
    g, c, a, glass, t = Geo(), Geo(), Geo(), Geo(), Geo()
    trim = paint(PAINT, 23.0, 0.08, -9)
    body = paint(PAINT, 21.0, 0.14, 0.28)
    grey = paint(S(0.47, 0.44, 0.39), 25.0, 0.0, -9)
    F, R, L, B = Plane((0, 0, BZ)), Plane((BX, 0, 0), (0, 0, -1)), Plane((-BX, 0, 0), (0, 0, 1)), Plane((0, 0, -BZ), (-1, 0, 0))
    e = 0.012
    # --- the front: a double door between two shop windows, and over them a wall that makes the house look taller
    door = opening(0.0, 0.16, 1.12, 1.78)
    rear = opening(2.40, 0.16, 0.86, 1.72)
    show = [rect(-3.75, 0.72, -1.55, 1.92), rect(1.55, 0.72, 3.75, 1.92)]
    clapboard(c, F, rect(-BX - 0.02, WALK, BX + 0.02, TOP), [door] + show, body, 0.112, 21)
    clapboard(c, F, rect(-2.38, TOP, 2.38, PEAK), (), body, 0.112, 22)
    for o in [door] + show:
        reveal(a, F, o, paint(WHITE, 24, 0.08, -9), d1=-0.20, foot=o is not door)
        casing(g, F, o, trim, w=0.105, head=0.125, sill=o is not door)
    bar(g.mat("beam"), F, door[0][0], 0.135, door[1][0], 0.166, -0.20, 0.05, S(0.42, 0.33, 0.24), 0.006)
    for k in (0, 1):
        panel_door(a, glass, F.at(door[0][0] + 0.56 * k, 0.16), 0.56, 1.78, -0.10, WHITE, 3.0 + k, True, 0.10, 0.9, hand=-k, posts=(k == 0, k == 1))
    for i, o in enumerate(show):
        shop_window(g, a, glass, F, o, i)
    g.mat("fal")
    for x0, x1 in cuts(-BX, BX, [(door[0][0] - 0.11, door[1][0] + 0.11)]):
        bar(g, F, x0, WALK, x1, WALK + 0.13, 0.0, 0.032, trim)
    for s in (-1, 1):
        bar(g, F, min(s * (BX + 0.034), s * (BX - 0.13)), WALK, max(s * (BX + 0.034), s * (BX - 0.13)), TOP, 0.0, 0.034, trim)
        bar(g, F, min(s * 2.40, s * 2.29), TOP, max(s * 2.40, s * 2.29), PEAK, 0.0, 0.034, trim)
    cornice(g, F, -BX - 0.05, -2.40, TOP, trim)
    cornice(g, F, 2.40, BX + 0.05, TOP, trim)
    cornice(g, F, -2.44, 2.44, PEAK, trim)
    behind(g, F)
    # the letters, on a board of their own
    P = F.at(0, 2.86)
    dark = lambda p: worn(mul(S(0.115, 0.175, 0.145), 0.92 + 0.2 * fbm(p, 3, 2)), 0.10)
    for i in range(5):
        bar(g.mat("fal"), P, -3.05, 0.206 * i + 0.002, 3.05, 0.206 * (i + 1) - 0.002, 0.0, 0.040, dark, 0.004)
    for x0, y0, x1, y1 in ((-3.11, -0.05, 3.11, 0.0), (-3.11, 1.03, 3.11, 1.08), (-3.11, 0.0, -3.05, 1.03), (3.05, 0.0, 3.11, 1.03)):
        bar(g, P, x0, y0, x1, y1, 0.0, 0.062, S(0.80, 0.70, 0.44), 0.008)
    sign_ = Geo().mat("tabla_bolt")
    for i in range(5):                    # (board by board, so that it dips into the joints as paint does)
        y0, y1 = 0.206 * i + 0.006, 0.206 * (i + 1) - 0.006
        sign_.face([sign_.vert(P(x, y, 0.0412)) for x, y in rect(-3.0, y0, 3.0, y1)], [(u, v / 1.03) for u, v in ((0, y0), (1, y0), (1, y1), (0, y1))])
    sign_.turn(0, P.n)
    # two lamps on bent pipes over it
    for x in (-1.6, 1.6):
        tube(g.mat("black"), spline([P(x, 1.15, 0.03), P(x, 1.34, 0.16), P(x, 1.38, 0.40), P(x, 1.24, 0.50)], 12), 0.013, 7, S(0.09, 0.10, 0.09), caps="flat")
        lathe(g.mat("painted_steel"), [(0.018, 0.045), (0.030, 0.035), (0.050, 0.0), (0.135, -0.055), (0.140, -0.062), (0.134, -0.060), (0.045, -0.008)], 20, lambda t_, k, p: worn(S(0.14, 0.24, 0.19), 0.15) if k < 4 else S(0.88, 0.87, 0.80), P(x, 1.22, 0.505), rot((1, 0, 0), 0.30), close=False)
    # --- the other walls
    k = 0.060
    gab = lambda s: [(-BZ + e, 0.285), (BZ - e, 0.285), (BZ - e, BP - k), (0.0, B_RIDGE - k), (-BZ + e, BP - k)]
    for i, P in enumerate((R, L)):
        w = [opening(-0.9, 0.95, WW, WH), opening(1.1, 0.95, WW, WH)]
        v = opening(0.0, BP + 0.62, 0.66, 0.48)
        clapboard(c, P, gab(1), w + [v], body, 0.112, 25 + i)
        for j, o in enumerate(w):
            reveal(g, P, o, trim, d1=-0.20)
            casing(g, P, o, trim)
            sash(g, glass, P, o, trim, over=(2, 2), under=(2, 2), seed=30 + i * 3 + j, style=0.4)
        casing(g, P, v, trim, w=0.070, head=0.085)
        louvers(g, P, v, trim, -0.020, 0.028, 0.060, -0.030)
        h = k + 0.0575 * math.hypot(1, STEEP)
        for s in (-1, 1):
            lath(g.mat("fal"), P, (s * BZ, BP - h), (0.0, B_RIDGE - h), 0.115, 0.0, 0.030, trim, 0.004, 0.6, cut=(-s * STEEP, -s * STEEP))
        base(g, P, -BZ - 0.02, BZ + 0.02, trim, 26 + i)
    w = opening(-2.2, 1.15, 0.5, 0.6)
    clapboard(c, B, rect(-BX + e, 0.285, BX - e, BP - 0.10), [rear, w], body, 0.112, 27)
    frieze(g, B, -BX, BX, BP - 0.22, BP - 0.09, trim)
    plank_door(a, B.at(*rear[0]), 0.86, 1.72, -0.08, WHITE, 5, 6, True, 0.20)
    reveal(g, B, rear, trim, d1=-0.12, foot=False)
    casing(g, B, rear, trim, w=0.100, head=0.115, sill=False)
    back_steps(g, B, 2.40)
    reveal(g, B, w, trim, d1=-0.20)
    casing(g, B, w, trim, w=0.070, head=0.085)
    sash(g, glass, B, w, trim, over=(1, 1), under=(1, 1), seed=41, style=0.9)
    base(g, B, -BX - 0.02, BX + 0.02, trim, 29, [(rear[0][0] - 0.11, rear[1][0] + 0.11)])
    corners(g, trim, [(-BX, -BZ, BP - 0.06), (BX, -BZ, BP - 0.06)])
    for P, s in ((R, -1), (L, 1)):               # the front corners, seen from the side
        bar(g.mat("fal"), P, min(s * BZ, s * (BZ - 0.105)), 0.285, max(s * BZ, s * (BZ - 0.105)), BP - 0.02, 0.0, 0.032, trim)
    veranda(g, F, trim, grey)
    goods(g)
    # --- the roof: its front runs up against the back of the false wall
    ey = BP - 0.36 * STEEP
    d = np.array([0.0, B_RIDGE - ey, -(BZ + 0.36)])
    W = 2 * (BX + 0.30)
    lo = np.array([0.0, B_RIDGE - BP - 0.12 * STEEP, -(BZ - 0.12)])
    A = Slope((-BX - 0.30, BP + 0.12 * STEEP, BZ - 0.12), (1, 0, 0), lo, W, float(np.linalg.norm(lo)), 0.04)
    Z = Slope((BX + 0.30, ey, -BZ - 0.36), (-1, 0, 0), d * (1, 1, -1), W, float(np.linalg.norm(d)), 0.04)
    slate = S(0.36, 0.33, 0.30)
    for i, P in enumerate((A, Z)):
        shingles(t, P, 31 + i, moss=0.10 + 0.2 * i, tone=slate)
    caps(t, A, Z, 5, tone=slate)
    eaves(t, A, Z, trim, reach=0.52, low=(False, True))
    z = -BZ - 0.36 - 0.082
    pale = S(0.80, 0.80, 0.77)
    gutter(t, (-BX - 0.28, ey - 0.035, z), (BX + 0.28, ey - 0.095, z), (0, 0, -1), 0.055, 3.0, pale, 1.3)
    downpipe(t, (BX + 0.12, ey - 0.14, z), (BX - 0.08, 0.0, -BZ - 0.085), (-0.20, 0, abs(z) - BZ - 0.085), 0.032, pale, 3.0)
    brick_chimney(t, (-2.4, -0.55), 0.46, 0.46, B_RIDGE - 0.9, B_RIDGE + 0.42, 6)
    flashing(t, (-2.4, -0.55), 0.46, 0.46, lambda z_: BP + (BZ - abs(z_)) * STEEP)
    return [build("bolt", g, 45.0), build("bolt_szin", c, 45.0), build("bolt_disz", a, 45.0), build("bolt_uveg", glass, 30.0, recalc=False), build("bolt_teto", t, 40.0), build("bolt_felirat", sign_, 30.0, recalc=False)]


def cornice(g, F, x0, x1, y, col):
    """The moulding that ends the false front, on a row of small brackets."""
    g.mat("fal")
    for lo, hi, out in ((-0.215, -0.185, 0.046), (-0.040, 0.0, 0.130), (0.0, 0.030, 0.165)):
        bar(g, F, x0 - (out - 0.034 if x0 < -2.41 else 0), y + lo, x1 + (out - 0.034 if x1 > 2.41 else 0), y + hi, -0.13, out, col, 0.008)
    bar(g, F, x0, y - 0.185, x1, y - 0.040, 0.0, 0.036, col, 0.0)
    n = max(2, int(round((x1 - x0) / 0.42)))
    for i in range(n):
        x = x0 + 0.06 + (x1 - x0 - 0.12) * i / (n - 1)
        prof = [(0.036, -0.180), (0.052, -0.172), (0.062, -0.120), (0.100, -0.072), (0.108, -0.041), (0.036, -0.041)]
        for s in (-1, 1):
            s0 = len(g.f)
            g.face([g.vert(F(x + s * 0.026, y + b, a), mul(col(F(x, y + b, a)), 0.9)) for a, b in prof], [(b, a) for a, b in prof])
            g.turn(s0, F.x * s)
        for (a0, b0), (a1, b1) in zip(prof[:-2], prof[1:-1]):
            s0 = len(g.f)
            q = [(x - 0.026, y + b0, a0), (x + 0.026, y + b0, a0), (x + 0.026, y + b1, a1), (x - 0.026, y + b1, a1)]
            g.face([g.vert(F(*p), col(F(*p))) for p in q], [(p[0], p[1]) for p in q])
            g.turn(s0, F.n)


def behind(g, F):
    """What one is not meant to see of a false front: bare boards on two rails, propped from the roof."""
    old = lambda p: mul(S(0.44, 0.38, 0.31), 0.85 + 0.25 * fbm((p[0] * 5, p[1], 0), 1.5, 4))
    Q = Plane(F(0, 0, -0.12), -F.x)
    g.mat("beam")
    beadboard(g, Q, -BX - 0.02, BP - 0.25, BX + 0.02, TOP, old, 0.19, 0.008, "beam", 1.0)
    beadboard(g, Q, -2.38, TOP, 2.38, PEAK, old, 0.19, 0.008, "beam", 1.0)
    for s in (-1, 1):
        for x, y0, y1 in ((BX + 0.02, 2.90, TOP), (2.38, TOP, PEAK)):
            face(g.mat("fal"), F, [(s * x, y0, 0.0), (s * x, y0, -0.13), (s * x, y1, -0.13), (s * x, y1, 0.0)], (s, 0, 0), paint(PAINT, 3, 0.2, -9), uv=(1, 2))
    for y in (3.35, 3.95):
        stick(g.mat("beam"), Q(-BX, y, 0.03), Q(BX, y, 0.03), 0.09, 0.045, (0, 1, 0), old)
    for x in (-3.4, -1.0, 1.0, 3.4):
        stick(g, Q(x, 3.92, 0.05), Q(x, BP + 1.30 * STEEP + 0.03, 1.18), 0.07, 0.05, (1, 0, 0), old)


def veranda(g, F, trim, grey):
    """The boards before the shop and the tin roof over them."""
    z1 = BZ + OUT
    wood = lambda p: mul(mix(grey(p), S(0.52, 0.44, 0.34), 0.5 * smooth(1.6, 0.3, abs(p[0]))), 0.94 + 0.14 * fbm((p[0] * 7, p[2], 0), 1.4, 3))
    decking(g, -BX - 0.12, BX + 0.12, BZ, z1, WALK, wood, 0.135, "beam", 0.036)
    for P, a, b in ((Plane((0, 0, z1 - 0.03)), -BX - 0.10, BX + 0.10), (Plane((-BX - 0.10, 0, 0), (0, 0, 1)), BZ, z1 - 0.03), (Plane((BX + 0.10, 0, 0), (0, 0, -1)), -z1 + 0.03, -BZ)):
        bar(g.mat("beam"), P, a, -0.40, b, WALK - 0.034, -0.04, 0.0, wood, 0.004)
    y0, y1 = 2.62, 2.24                          # the roof at the wall and at its edge
    z2 = z1 + 0.02
    d = np.array([0.0, y0 - y1, -(z2 - BZ)])
    W = 2 * BX + 0.50
    P = Slope((-BX - 0.25, y1, z2), (1, 0, 0), d, W, float(np.linalg.norm(d)), 0.018)
    tin(g, P, 12, 0.46, 0.30, S(0.44, 0.45, 0.44))
    beadboard(g, Below(P, 0.008), 0.0, 0.0, W, P.L, trim, 0.100, 0.010, seg=0.6)
    E = Plane((0, 0, z2))
    n = 16
    for i in range(n):
        a, b = P(W * i / n, 0), P(W * (i + 1) / n, 0)
        lath(g.mat("fal"), E, (a[0], a[1] - 0.045), (b[0], b[1] - 0.045), 0.120, 0.0, 0.022, trim, 0.004, 9.0, (i == 0, i == n - 1))
    for x, s in ((-BX - 0.25, -1), (BX + 0.25, 1)):
        lath(g, Plane((x, 0, 0), (0, 0, -s)), (-s * z2, y1 - 0.045), (-s * BZ, y0 - 0.045), 0.120, 0.0, 0.022, trim)
    bar(g, F, -BX, y0 + 0.005, BX, y0 + 0.075, 0.0, 0.040, trim)
    zp = z1 - 0.13
    yb = y1 - 0.045
    stick(g.mat("fal"), (-BX - 0.14, yb - 0.065, zp), (BX + 0.14, yb - 0.065, zp), 0.10, 0.13, (0, 0, 1), trim, 0.005)
    Z = Plane((0, 0, zp))
    for x in (-4.80, -1.62, 1.62, 4.80):
        stick(g, (x, WALK - 0.002, zp), (x, yb - 0.13, zp), 0.115, 0.115, (1, 0, 0), trim, 0.012, 0.35, (False, False))
        stick(g, (x, WALK, zp), (x, WALK + 0.24, zp), 0.150, 0.150, (1, 0, 0), trim, 0.010, 9.0)
        stick(g, (x, yb - 0.19, zp), (x, yb - 0.13, zp), 0.150, 0.150, (1, 0, 0), trim, 0.010, 9.0)
        for s in (-1, 1):
            if abs(x + s * 0.4) < BX:
                bracket(g, Z, x + s * 0.058, yb - 0.13, s, 0.36, trim, 0.045)


def goods(g):
    """Before the left window: two barrels, one of them full of apples, brooms in the other."""
    oak = S(0.50, 0.37, 0.24)
    prof = [(0.0, 0.0), (0.185, 0.0), (0.190, 0.012), (0.222, 0.16), (0.232, 0.30), (0.222, 0.44), (0.192, 0.585), (0.180, 0.585), (0.205, 0.44), (0.205, 0.36)]
    for i, (x, z) in enumerate(((-4.38, BZ + 0.34), (-3.86, BZ + 0.31))):
        at = np.array([x, WALK, z])
        lathe(g.mat("beam"), prof, 30, lambda t, k, p, i=i: mul(oak, (0.80 if int(t / TAU * 15 + 0.01) % 2 else 0.96) * (0.9 + 0.15 * math.sin(int(t / TAU * 15 + 0.01) * 2.7 + i))), at, close=False)
        for y, r in ((0.055, 0.203), (0.150, 0.224), (0.440, 0.2245), (0.545, 0.2045)):
            lathe(g.mat("iron"), [(r, y - 0.020), (r + 0.005, y - 0.020), (r + 0.005, y + 0.020), (r, y + 0.020)], 30, S(0.22, 0.20, 0.19), at, close=False)
    rnd = np.random.default_rng(5)
    at = np.array([-4.38, WALK + 0.50, BZ + 0.34])
    for k in range(34):
        a, r = k * 2.39996, 0.150 * math.sqrt((k + 0.4) / 34)
        red = mix(S(0.66, 0.10, 0.07), S(0.80, 0.52, 0.14), 0.7 * rnd.random() ** 2)
        blob(g.mat("glaze"), at + (math.cos(a) * r, 0.085 - r * 0.42 + rnd.uniform(-0.006, 0.006), math.sin(a) * r), (0.040, 0.036, 0.040), lambda p, d_, c=red: mul(c, 0.8 + 0.3 * d_[1]), None, 10, 7, 0.05, seed=k)
    lathe(g.mat("black"), [(0.0, 0.0), (0.195, 0.0)], 20, S(0.05, 0.03, 0.02), at, close=False)
    foot = np.array([-3.86, WALK + 0.14, BZ + 0.31])
    lathe(g.mat("black"), [(0.0, 0.30), (0.200, 0.30)], 20, S(0.04, 0.03, 0.02), foot - (0, 0.10, 0), close=False)
    for k, (dx, dz, lean) in enumerate(((0.05, 0.04, 0.10), (-0.07, 0.0, -0.09), (0.0, -0.07, 0.03))):
        a = foot + np.array([dx, 0, dz])
        d = unit(np.array([lean, 1.0, -0.10]))
        rod(g.mat("wood"), a, a + d * 0.86, 0.011, None, 8, S(0.68, 0.56, 0.38))
        s = unit(np.cross(d, (0, 0, 1)))
        for j in range(11):                       # corn brooms, the brush up
            u = (j - 5) / 5
            b = a + d * 0.84 + s * u * 0.030
            tube(g.mat("szalma"), [b, b + d * 0.10 + s * u * 0.045, b + d * 0.27 + s * u * 0.085], [0.010, 0.014, 0.006], 5, mul(S(0.72, 0.60, 0.36), 0.8 + 0.25 * ((j * 7) % 5) / 5), caps="flat", ry=0.008)
        tube(g.mat("canvas"), [a + d * 0.90 - s * 0.045, a + d * 0.90 + s * 0.045], 0.017, 6, S(0.55, 0.18, 0.13), caps="flat")


def back_steps(g, P, x):
    """Behind the shop the ground falls away: a landing of concrete before the back door with three steps
    down beside it, an iron rail, and a slanting roof of tin on two brackets over it."""
    grey = lambda l, p: mul(S(0.60, 0.585, 0.55), 0.84 + 0.20 * fbm(p, 3.1, 8) - 0.16 * smooth(0.1, -0.5, p[1]))
    g.mat("ko")
    box(g, P(x, -0.30, 0.44), (1.30, 0.88, 0.88), 0.018, P.M, grey)
    for i in range(3):
        y = -0.01 - 0.165 * i
        box(g, P(x - 0.65 - 0.14 - 0.28 * i, (y - 0.80) / 2, 0.46), (0.30, y + 0.80, 0.80), 0.016, P.M, grey)
    g.mat("iron")
    rail = [(x + 0.60, 0.13), (x + 0.60, 0.98), (x - 0.62, 0.98), (x - 0.62, 0.13)]
    tube(g, spline([P(a, b, 0.82) for a, b in (rail[0], (x + 0.60, 0.60), (x + 0.585, 0.95), (x + 0.52, 0.985), (x - 0.10, 0.985), (x - 0.54, 0.985), (x - 0.605, 0.95), (x - 0.62, 0.60), rail[3])], 34), 0.016, 8, S(0.27, 0.30, 0.27))
    for y in (0.45, 0.72):
        tube(g, [P(x + 0.60, y, 0.82), P(x - 0.62, y, 0.82)], 0.008, 6, S(0.27, 0.30, 0.27), caps="flat")
    # the roof over it
    for sx in (-0.56, 0.56):
        tube(g, [P(x + sx, 2.02, 0.02), P(x + sx, 2.20, 0.62)], 0.012, 6, S(0.20, 0.19, 0.18), caps="flat")
        tube(g, spline([P(x + sx, 1.66, 0.02), P(x + sx, 1.80, 0.16), P(x + sx, 2.06, 0.34), P(x + sx, 2.17, 0.55)], 12), 0.009, 6, S(0.20, 0.19, 0.18), caps="flat")
    g.mat("lemez")
    lo, hi = P(x, 2.17, 0.74), P(x, 2.40, 0.012)
    for k, dy in ((1, 0.0), (-1, -0.010)):
        s0 = len(g.f)
        rows = []
        for t in (0.0, 0.5, 1.0):
            c = hi + (lo - hi) * t
            rows.append([c + P.x * (-0.74 + 1.48 * i / 36) + np.array([0, dy + 0.009 * math.cos(i * math.pi / 2), 0]) for i in range(37)])
        loft(g, rows, lambda p, i, q: worn(mul(TIN, 0.80 + 0.22 * fbm(p, 4, 3)), 0.25 + 0.3 * smooth(0.2, 0.7, fbm(p, 2.2, 5))), closed=False)
        g.turn(s0, np.array([0, 1.0, 0]) * k)


def shop_window(g, c, glass, F, o, i):
    """A niche behind the pane with three shelves in it: the whole village's shopping."""
    (x0, y0), (x1, y1) = o[0], o[2]
    w, h = x1 - x0, y1 - y0
    P = F.at(x0, y0)
    depth = -0.62
    back = S(0.46, 0.50, 0.40)
    # the box
    for q, n in ((rect(0, 0, w, h), None),):
        s0 = len(g.f)
        g.mat("painted")
        ids = [g.vert(P(a, b, depth), back) for a, b in q]
        g.face(ids, [(a, b) for a, b in q])
        g.turn(s0, F.n)
    for a, b, wd, hh, u in ((0, h / 2, 0.02, h, 0), (w, h / 2, 0.02, h, 0), (w / 2, 0, w, 0.02, 1), (w / 2, h, w, 0.02, 1)):
        box(g.mat("painted"), P(a, b, depth / 2 - 0.08), (wd + 0.01, hh + 0.01, -depth - 0.16), 0.002, F.M, mul(back, 0.9))
    rnd = np.random.default_rng(100 + i)
    for k, y in enumerate((0.03, 0.44, 0.80)):
        dz = (-0.30, -0.42, -0.46)[k]
        if k:
            board(g.mat("wood"), P(0.02, y - 0.012, dz), P(w - 0.02, y - 0.012, dz), 0.24, 0.018, F.n, S(0.62, 0.52, 0.38), 0.002)
        x = 0.10
        while x < w - 0.12:
            kind = rnd.integers(0, 6)
            at = P(x, y, dz + rnd.uniform(-0.03, 0.03))
            tone = [S(0.70, 0.16, 0.10), S(0.86, 0.68, 0.22), S(0.24, 0.42, 0.52), S(0.88, 0.85, 0.76), S(0.28, 0.44, 0.24), S(0.62, 0.36, 0.20)][rnd.integers(0, 6)]
            if kind == 0:                 # tins
                for m in range(3 if k < 2 else 2):
                    q = at + np.array([rnd.normal(0, 0.004), 0.084 * m, 0])
                    lathe(g.mat("painted_steel"), [(0.0, 0.002), (0.034, 0.001), (0.036, 0.004), (0.0345, 0.008), (0.0345, 0.074), (0.036, 0.078), (0.034, 0.080), (0.031, 0.077), (0.0, 0.077)], 18, lambda t, k, p, q0=tone: q0 if 3 <= k <= 4 else S(0.70, 0.70, 0.68), q, close=False)
                    lathe(g.mat("card"), [(0.0349, 0.030), (0.0349, 0.056)], 18, S(0.90, 0.86, 0.74), q, close=False)
                x += 0.10
            elif kind == 1:               # paper bags of flour and sugar
                for m in range(2):
                    q = at + F.x * 0.10 * m
                    box(g.mat("card"), q + np.array([0, 0.075, 0]), (0.085, 0.15, 0.055), 0.010, rot((0, 1, 0), rnd.normal(0, 0.08)) @ F.M, lambda l, p, t=tone: mix(S(0.86, 0.82, 0.72), t, 0.85 * (0.02 < l[1] < 0.05 or -0.06 < l[1] < -0.045)))
                x += 0.21
            elif kind == 2:               # bottles
                for m in range(2):
                    q = at + F.x * 0.075 * m
                    lathe(g.mat("glaze"), [(0.0, 0.001), (0.026, 0.0), (0.029, 0.006), (0.029, 0.105), (0.024, 0.130), (0.011, 0.155), (0.010, 0.195), (0.013, 0.197), (0.013, 0.206), (0.0, 0.207)], 16, lambda t, k, p, q0=tone: S(0.80, 0.74, 0.60) if k in (3,) else (mul(q0, 0.55) if k < 7 else S(0.72, 0.60, 0.30)), q, close=False)
                x += 0.17
            elif kind == 3:               # a heap of apples or peppers in a basket's place
                for m in range(7):
                    a = m * 2.4
                    q = at + np.array([math.cos(a) * 0.045 * (m > 0), 0.030 + 0.034 * (m > 4), math.sin(a) * 0.045 * (m > 0)]) + F.x * 0.05
                    blob(g.mat("glaze"), q, (0.034, 0.031, 0.034), lambda p, d_, t=tone: mul(t, 0.8 + 0.3 * d_[1]), None, 12, 8, 0.05, seed=m + x)
                x += 0.19
            elif kind == 4:               # jars of jam
                for m in range(3):
                    q = at + F.x * 0.066 * m
                    lathe(g.mat("glaze"), [(0.0, 0.001), (0.026, 0.0), (0.028, 0.004), (0.028, 0.055), (0.024, 0.064)], 14, mul(tone, 0.6), q, close=False)
                    lathe(g.mat("canvas"), [(0.026, 0.056), (0.030, 0.052), (0.027, 0.066), (0.020, 0.073), (0.0, 0.074)], 14, S(0.82, 0.78, 0.68), q, close=False)
                x += 0.22
            else:                         # soap in boxes, matches
                n = rnd.integers(2, 5)
                for m in range(n):
                    box(g.mat("card"), at + F.x * 0.05 + np.array([rnd.normal(0, 0.003), 0.022 + 0.043 * m, 0]), (0.095, 0.041, 0.060), 0.002, F.M, mul(tone, rnd.uniform(0.85, 1.05)))
                x += 0.14
    # frame and pane
    cc = paint_on(WHITE, 60 + i, 0.4)
    f = 0.06
    for a, b, W, H in ((f / 2, h / 2, f, h), (w - f / 2, h / 2, f, h), (w / 2, f / 2, w - 2 * f, f), (w / 2, h - f / 2, w - 2 * f, f), (w / 2, h / 2, 0.045, h - 2 * f), (w / 2, h * 0.76, w - 2 * f, 0.035)):
        box(c.mat("painted"), P(a, b, -0.10), (W, H, 0.055), 0.005, F.M, cc)
    s0 = len(glass.f)
    glass.mat("jar").face([glass.vert(P(a, b, -0.105), (0.70, 0.80, 0.80, 0.10)) for a, b in rect(f, f, w - f, h - f)], [(a, b) for a, b in rect(f, f, w - f, h - f)])
    glass.turn(s0, F.n)
    box(g.mat("lemez"), P(w / 2, -0.012, -0.02), (w + 0.06, 0.012, 0.22), 0.003, F.M @ rot((1, 0, 0), 0.14), worn(TIN, 0.4))
