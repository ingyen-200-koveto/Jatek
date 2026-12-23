"""Inside the Csigabusz; built by busz.py. Boarded like the caravan it took over from, but still a bus:
the driver's corner with its clocks, seats out of the old rows, chrome rails and leather straps, the
map of route 108, and enamel plates with orders nobody can keep.

  busz_belso    the lining, the ceiling with its hoops, the floor, frames round every opening
  busz_butor    counter and kitchen, the seats, tables, shelves, the bed's box, the driver's corner
  busz_textil   curtains, rugs, cushions, the patchwork quilt, a coat
  busz_apro     crockery, books, the notebook, plates and papers on the walls; busz_bent_uveg the glass
  busz_lampa    the ceiling's opal lights, the bulbs along the eaves and over the table

Numbers the game needs are in scripts/bus_model.gd.
"""
import math
import random

import numpy as np

import busz_alak as ba
from busz_alak import AXLES, BACK, CREAM, DOOR, FAR, MID, PER, RUST, S3, SKIN, YARD, YR, P, alu, cut, normal, roof_ring, roof_y, xb_, xf_
from pics import picture
from rooms import INNER, LINEN, MOSS, MUSTARD, NAVY, OAK, PINE, RED, SAGE, WALNUT, basket, boarded, bracket, bulb, candle, lamp, leaves, tone
from shapes import S, TAU, Geo, board, box, build, fbm, lathe, lay, loft, mesh2d, mix, mul, rod, rot, rrect, screw, smooth, spline, tube, turned, unit, worn
from shed import beam, broom, iron, radio, slab, straw_hat
from soft import cushion, curtain, drape, on_hook, pillow, rag_rug, rail, sheet, yarn_snail
from things import BRASS, FACE_Z, book, cab_door, flowerpot, jar, kettle, ladle, magnifier, mug, notebook, pan, pencil, placed, planks, plate, plush, ry, shell

FT = ba.FLOOR + 0.02                            # the floor's boards
IN = SKIN + 0.004                               # how far in from the sheet metal the lining is
Z = 1.145                                       # about where the lining is over the furniture
DADO = 1.462
CTOP = 1.480                                    # the counter
CX = (-2.800, 2.750, 0.600)                     # it runs from, to, its front
SCREEN_X = 2.840                                # the partition behind the driver
SEAT_X = (1.905, 2.500)                         # the two old seats over the front wheel: the middle of each cushion
WELL_TOP = 1.188
DIN = (-0.630, -0.800)                          # the middle of the table
TABLE_Y = FT + 0.740
SHELF = (0.560, 1.420, 1.360)                   # the bookcase under the window: from, to, its top
BED = (-3.735, -2.900)                          # from, to
BOX = (-2.890, -1.700, -0.500)                  # the seat over the back wheel: from, to, its front
OX = S(0.40, 0.105, 0.070)                      # the seats' leathercloth
chrome = lambda *a: alu(a[-1], 1.14)
walnut = lambda *a: mul(WALNUT, 1 + 0.12 * fbm(a[-1], 8, 5))
ceil_y = lambda x, z: roof_y(x, z) - IN


# ------------------------------------------------------------------ the kit

def painted(g, name, at, M, w, plate=0.004, mat="busz", screws=0):
    """A piece of tools/busz_kepek.py w wide, hung in the xy plane of M, its middle at `at`."""
    from busz import flat_sheet
    M = np.asarray(M, float)
    at = np.asarray(at, float)
    if plate:
        from busz import WHERE
        h = w * WHERE[name][3] / WHERE[name][2]
        g.mat("steel")
        s0 = len(g.v)
        box(g, (0, 0, plate / 2), (w - 0.006, h - 0.006, plate), 0.001, None, S(0.30, 0.29, 0.27))
        g.move(M, at, s0)
    flat_sheet(g, name, at + M @ np.array([0, 0, plate + 0.0008]), M[:, 0], M[:, 1], w, mat)


def on(wall, a, b, off=0.006, roll=0.0):
    """A place on the lining and the axes of a thing hung flat on it: x to the right, y up the wall, z into
    the room."""
    n = -wall.out(a, b)
    u = unit(np.cross((0, 1.0, 0), n))
    return wall.at(a, b, -IN - off), np.stack([u, np.cross(n, u), n], 1) @ rot((0, 0, 1), roll)


TO_YARD = np.eye(3)                             # hangs on the far wall, faces the yard
TO_FAR = rot((0, 1, 0), math.pi)
TO_BACK = rot((0, 1, 0), -math.pi / 2)          # faces the back
TO_FRONT = rot((0, 1, 0), math.pi / 2)


# ------------------------------------------------------------------ the lining

def fine(poly, step=0.10):
    """An outline with points along its edges: the walls are bowed, a long edge would cut across."""
    out = []
    for a, b in zip(poly, poly[1:] + poly[:1]):
        a, b = np.asarray(a, float), np.asarray(b, float)
        n = max(1, int(np.linalg.norm(b - a) / step))
        out += [tuple(a + (b - a) * i / n) for i in range(n)]
    return out


def belso():
    g = Geo()
    rnd = random.Random(18)
    k1 = [rnd.uniform(0.88, 1.10) for _ in range(300)]
    k2 = [rnd.uniform(0.955, 1.035) for _ in range(300)]

    def pine(p, i, dp):
        c = mul(PINE, k1[i] * (1 + 0.10 * fbm((p[0] * 3, p[1] * 0.7, p[2] * 3), 2, i)))
        return mix(c, S(0.20, 0.12, 0.07), 0.45 * min(1.0, dp * 3) + 0.40 * dp)

    def cream(p, i, dp):
        c = mul(INNER, k2[i] * (1 + 0.025 * fbm(p, 1.5, 4)))
        return worn(mix(c, S(0.40, 0.36, 0.28), 0.45 * min(1.0, dp * 3) + 0.35 * dp), 0.15 * smooth(0.25, 0.6, fbm(p, 1.7, 14)) * smooth(1.6, 1.2, p[1]))
    inward = lambda m: np.array([-m[0] if abs(m[0]) > 3.45 else 0.0, 0.0, -m[2]])
    line = lambda s, y, off: P(s, y, -IN + off)
    d0, d1 = YARD.dom(DOOR[1], 1.5)[0], YARD.dom(DOOR[0], 1.5)[0]
    holes = ba.openings()
    door = cut(YARD, ba.door())
    # pine up to the rail: round the back, along both sides; behind the counter nobody sees any
    g.mat("beam")
    ends = xb_(1.0) + 0.60, xf_(1.0) - 0.60        # (between these the sides are flat)
    for loop, seed in ((ba.over_arches(FAR, *ends, FT - 0.01, DADO), 3), (ba.over_arches(YARD, ends[0], BED[1] + 0.12, FT - 0.01, DADO), 5),
                       (None, 7), (None, 8), (None, 9), (None, 10)):
        if loop is None:                        # the corners: from there round the back; to the nose; the door's front post
            a, b = {7: (0.0, FAR.dom(ends[0], 1.0)[0]), 8: (FAR.dom(ends[1], 1.0)[0], S3 + 0.25), 9: (YARD.dom(ends[0], 1.0)[0], PER), 10: (MID + 0.62, d0)}[seed]
            loop = fine([(a, FT - 0.01), (b, FT - 0.01), (b, DADO), (a, DADO)])
        a, b = min(q[0] for q in loop), max(q[0] for q in loop)
        boarded(g, loop, [], 0, a, b, line, pine, inward, seed=seed, across=0.28)
    # cream over it, all the way round
    g.mat("deszka")
    for a, b, seed in ((0.0, MID, 7), (MID, PER, 11)):
        inside = [h for h in holes if a <= np.mean(h, axis=0)[0] <= b]
        poly = [(a, DADO), (b, DADO), (b, YR + 0.004), (a, YR + 0.004)]
        if b == PER:                            # the doorway is open below
            x0, x1, y1 = d0, d1, DOOR[3]
            r = 0.11
            arch_ = [(x1, DADO)] + [(x1 - r + r * math.cos(t), y1 - r + r * math.sin(t)) for t in np.linspace(0, math.pi / 2, 6)] + [(x0 + r - r * math.sin(t), y1 - r + r * math.cos(t)) for t in np.linspace(0, math.pi / 2, 6)] + [(x0, DADO)]
            poly = [(a, DADO)] + arch_[::-1] + [(b, DADO), (b, YR + 0.004), (a, YR + 0.004)]
        boarded(g, fine(poly), inside, 0, a, b, line, cream, inward, seed=seed, across=0.19)
    # the ceiling: a smooth cove all round, boards along the middle, bent hoops
    from busz import EDGE
    g.mat("painted")
    smoke = lambda p, i, k: mul(INNER, 0.98 + 0.03 * fbm(p, 2, 3))
    s0 = len(g.f)
    loft(g, [[roof_ring(s, f, -IN) for s in EDGE[:-1]] for f in (0, 0.13, 0.26, 0.39, 0.52, 0.66, 0.82, 1.0)], smoke)
    g.turn(s0, lambda c: (-c[0] * 0.2, 2.2 - c[1], -c[2]))
    rim = [roof_ring(s, 1.0, -IN) for s in EDGE[:-1]]
    q = [(p[0], p[2]) for p in rim]
    zz = max(b for _, b in q)
    g.mat("deszka")
    boarded(g, q, [], 1, -zz, zz, lambda x, z, off: (x, ceil_y(x, z) + off, z), cream, (0, -1, 0), pitch=0.105, across=0.30, seed=21)
    g.mat("wood")
    for x, whole in ((2.735, True), (1.710, False), (0.590, False), (-0.410, False), (-1.410, False), (-2.640, True)):
        s_far, s_yard = FAR.dom(x, YR)[0], YARD.dom(x, YR)[0]
        path = [FAR.at(x, y, -IN - 0.008) for y in np.linspace(DADO + 0.03, YR, 8)]
        path += [roof_ring(s_far, f, -IN - 0.008) for f in np.linspace(0.08, 1, 10)]
        path += [np.array([x, ceil_y(x, z) - 0.008, z]) for z in np.linspace(-0.55, 0.55, 7)]
        path += [roof_ring(s_yard, f, -IN - 0.008) for f in np.linspace(1, 0.08 if whole else 0.20, 10)]
        if whole:
            path += [YARD.at(x, y, -IN - 0.008) for y in np.linspace(YR, DADO + 0.05, 8)]
        ax = np.array([x, 1.9, 0.0])
        tube(g, path, 0.022, 8, lambda i, j, p: worn(mul(SAGE, 1 + 0.06 * fbm(p, 6, 2)), 0.25), ry=0.0085, up=lambda i, path=path: ax - path[i], square=0.6, caps="flat")
    # mouldings: the rail, where the walls meet the cove
    for a, b in ((0.02, S3 + 0.24), (YARD.dom(CX[0], 1.4)[0], PER - 0.02), (MID + 0.62, d0 - 0.03)):
        ss = np.linspace(a, b, max(8, int((b - a) / 0.10)))
        tube(g, [P(s, DADO, -IN - 0.008) for s in ss], 0.024, 8, walnut, ry=0.010, up=lambda i, ss=ss: normal(ss[i], DADO), square=0.55, caps="flat")
    ss = np.linspace(0, PER, 200, endpoint=False)
    tube(g, [P(s, YR + 0.002, -IN - 0.006) for s in ss], 0.017, 7, walnut, closed=True, ry=0.008, up=lambda i: normal(ss[i], YR), square=0.5)
    # a frame round every opening, sills under the side windows
    for k, loop in enumerate(ba.windows(0.012)):
        N = [normal(a, b) for a, b in loop]
        tube(g, [P(a, b, -IN - 0.007) for a, b in loop], 0.0215, 8, walnut, closed=True, ry=0.0090, up=lambda i, N=N: N[i], square=0.55)
    for loop in (cut(YARD, ba.hatch(0.012)), cut(YARD, ba.door(0.014))):
        N = [normal(a, b) for a, b in loop]
        tube(g, [P(a, b, -IN - 0.007) for a, b in loop], 0.0235, 8, walnut, closed=True, ry=0.0090, up=lambda i, N=N: N[i], square=0.55)
    for wall, wins in ((FAR, ba.FAR_WINS), (YARD, ba.YARD_WINS)):
        for a, b in wins:
            y = ba.WIN[0] - 0.040
            c0, c1 = wall.at(a - 0.02, y, -IN - 0.036), wall.at(b + 0.02, y, -IN - 0.036)
            board(g, c0, c1, 0.076, 0.018, (0, 0, 1), lambda q, x, p: walnut(p), 0.005, 5, seed=a + b)
    # --- the floor: oak boards, trodden pale down the aisle
    poly = ba.floor_ring(FT, -IN)
    zz = max(b for _, b in poly)
    g.mat("deszka")
    k3 = [rnd.uniform(0.84, 1.12) for _ in range(40)]

    def oakfloor(p, i, dp):
        aisle = math.exp(-((p[2] - 0.08) / 0.30) ** 2)
        c = mul(S(0.44, 0.31, 0.195), k3[i % 40] * (1 + 0.12 * fbm((p[0] * 0.8, p[2] * 6, i), 2, i)) * (1 + 0.20 * aisle))
        return mix(c, S(0.10, 0.07, 0.05), 0.5 * min(1.0, dp * 3) + 0.4 * dp)
    boarded(g, poly, [], 1, -zz, zz, lambda x, z, off: (x, FT - off, z), oakfloor, (0, 1, 0), pitch=0.118, across=0.35, seed=31)
    g.mat("alu")
    x0, x1 = DOOR[0], DOOR[1]
    box(g, ((x0 + x1) / 2, FT + 0.001, 1.055), (x1 - x0 + 0.02, 0.006, 0.130), 0.002, None, lambda l, p: alu(p, 0.95))
    for i in range(7):
        box(g, ((x0 + x1) / 2, FT + 0.0055, 1.002 + i * 0.017), (x1 - x0 - 0.02, 0.004, 0.006), 0.001, None, lambda l, p: alu(p, 0.8))
    return [build("busz_belso", g, 40.0)]


# ------------------------------------------------------------------ the old seats

def frame_tube(g, pts, r=0.0125, n=26):
    g.mat("alu")
    tube(g, spline(pts, n), r, 9, chrome)


def seat(g, at, a=0.0, w=0.700, seed=0.0, legs=0.0, patched=False):
    """A double seat out of the bus: its front towards +x, the middle of its cushion at the origin at the
    height of the cushion's top. legs: how high it stands off what is under it."""
    s0 = len(g.v)
    ln = lambda x, z: mul(OX, 0.62 if min(abs((z + w / 2) % 0.0875), 0.0875 - abs((z + w / 2) % 0.0875)) < 0.0045 and abs(x) < 0.17 else 1.0)
    cushion(g, 0.440, w, 0.100, OX, S(0.80, 0.72, 0.54), (0.0, -0.062, 0.0), rot((0, 0, 1), 0.055), 0.020, (), seed, "leather", 0.055, 0.0292, sit=((-0.03, -w * 0.25, 0.012), (-0.03, w * 0.25, 0.010)), stripe=ln)
    # the back: the same, standing and leaning, its top in a chrome rail
    M = rot((0, 0, 1), math.pi / 2 + 0.17)
    cushion(g, 0.500, w, 0.085, OX, S(0.80, 0.72, 0.54), (-0.262, 0.232, 0.0), M, 0.018, (), seed + 2, "leather", 0.085, 0.0292, stripe=lambda x, z: ln(x * 0.75, z))
    top = np.array([-0.312, 0.490, 0.0])
    frame_tube(g, [top + (0.012, -0.120, -w / 2 - 0.004), top + (0.0, -0.030, -w / 2 - 0.004), top + (-0.006, 0.035, -w / 2 + 0.050), top + (-0.006, 0.040, 0), top + (-0.006, 0.035, w / 2 - 0.050), top + (0.0, -0.030, w / 2 + 0.004), top + (0.012, -0.120, w / 2 + 0.004)], 0.0130, 40)
    if legs > 0.05:
        y = -0.118
        for sz in (-1, 1):
            zz = sz * (w / 2 - 0.060)
            frame_tube(g, [(0.150, y, zz), (0.165, y - 0.05, zz), (0.170, y - legs * 0.6, zz), (0.172, -0.118 - legs + 0.012, zz), (0.10, -0.118 - legs + 0.010, zz), (-0.16, -0.118 - legs + 0.010, zz), (-0.215, -0.118 - legs + 0.012, zz), (-0.212, y - legs * 0.6, zz), (-0.200, y - 0.05, zz), (-0.190, y, zz)], 0.0125, 44)
        g.mat("iron")
        for x in (0.13, -0.17):
            box(g, (x, y + 0.004, 0), (0.030, 0.012, w - 0.10), 0.002, None, S(0.12, 0.11, 0.10))
    if patched:                                 # mended with tape
        g.mat("vaszon")
        for sg in (1, -1):
            sheet(g, lambda u, v, sg=sg: np.array([0.02 + (u - 0.5) * 0.105 * math.cos(0.5 * sg) - (v - 0.5) * 0.032 * math.sin(0.5 * sg), 0.0085 + 0.0008 * (sg > 0), 0.17 + (u - 0.5) * 0.105 * math.sin(0.5 * sg) + (v - 0.5) * 0.032 * math.cos(0.5 * sg)]), 5, 2, S(0.50, 0.50, 0.49), 0.0010, "vaszon")
    g.move(rot((0, 1, 0), a), at, s0)


# ------------------------------------------------------------------ furniture

def butor():
    g = Geo()
    # --- the counter under the hatch and the kitchen at its front end
    x0, x1, cz = CX
    g.mat("deszka")
    depth = Z - 0.012 - (cz + 0.036)
    bottom, over, r = FT + 0.07, WELL_TOP - 0.010, ba.ARCH + 0.014

    def carcass(xa, xb, ya, zb):
        box(g, ((xa + xb) / 2, (ya + CTOP - 0.046) / 2, (cz + 0.036 + zb) / 2), (xb - xa, CTOP - 0.046 - ya, zb - cz - 0.036), 0.003, None, lambda l, p: mul(INNER, 0.93))
    carcass(AXLES[1] + r, AXLES[0] - r, bottom, Z - 0.012)      # between the wheel wells, and over them
    for ax, xa, xb in ((AXLES[1], x0, AXLES[1] + r), (AXLES[0], AXLES[0] - r, x1)):
        carcass(xa, xb, over, Z - 0.012)
        carcass(xa, xb, bottom, ba.WELL[ax] - 0.012)
    g.mat("wood")
    box(g, ((x0 + x1) / 2, FT + 0.035, cz + 0.040), (x1 - x0, 0.07, 0.03), 0.002, None, mul(WALNUT, 0.55))
    n = 8
    W = (x1 - x0 - 0.044) / n
    for i in range(n + 1):
        x = x0 + 0.022 + W * i
        beam(g, (x, FT + 0.07, cz + 0.026), (x, CTOP - 0.046, cz + 0.026), 0.046, 0.022, (1, 0, 0), i + 0.3, OAK, 3)
    lo, hi = FT + 0.092, CTOP - 0.066
    for y in (lo, hi):
        beam(g, (x0, y, cz + 0.027), (x1, y, cz + 0.027), 0.044, 0.020, (0, 1, 0), y, OAK, 14)
    cab_door(g, depth + 0.012, CTOP - 0.046 - FT - 0.072, SAGE, (x1 + 0.0065, (FT + 0.07 + CTOP - 0.046) / 2, cz + 0.035 + depth / 2), TO_FRONT, None, 31, 0.013, 0.058)
    low = 1.030                                 # (this end stands over the wheel, behind the foot of the bed)
    cab_door(g, depth + 0.012, CTOP - 0.046 - low, SAGE, (x0 - 0.0065, (low + CTOP - 0.046) / 2, cz + 0.035 + depth / 2), TO_BACK, None, 32, 0.013, 0.058)
    dh = hi - lo - 0.052
    for i in range(n):
        x = x0 + 0.022 + W * (i + 0.5)
        kn = -1 if i % 2 else 1
        if i == 2:                              # this one has a curtain (busz_textil)
            continue
        if i == 7:                              # and here are three drawers
            for k in range(3):
                h = dh / 3 - 0.010
                cab_door(g, W - 0.054, h, SAGE, (x, lo + 0.026 + (dh / 3) * (k + 0.5), cz + 0.014), TO_FAR, (0, 0.0), 61 + k, 0.022, 0.030, pull="cup")
            continue
        cab_door(g, W - 0.054, dh, SAGE, (x, (lo + hi) / 2, cz + 0.014), TO_FAR, (kn * (W / 2 - 0.070), dh / 2 - 0.085), 21 + i)
    # its top: four oak boards; the basin is let in near the front
    sx, sz = 2.030, 0.862
    planks(g, x0 - 0.020, sx - 0.205, cz - 0.030, Z - 0.004, CTOP, 0.046, 4, tone(OAK), "wood", 0.006, seed=3.0, cuts=22)
    planks(g, sx + 0.205, x1 + 0.022, cz - 0.030, Z - 0.004, CTOP, 0.046, 4, tone(OAK), "wood", 0.006, seed=3.0, cuts=6)
    d = (Z - 0.004 - cz + 0.030) / 4
    planks(g, sx - 0.2065, sx + 0.2065, cz - 0.030, cz - 0.030 + d, CTOP, 0.046, 1, tone(OAK), "wood", 0.006, seed=3.0, cuts=4)
    planks(g, sx - 0.2065, sx + 0.2065, Z - 0.004 - d * 0.72, Z - 0.004, CTOP, 0.046, 1, tone(OAK), "wood", 0.006, seed=8.1, cuts=4)
    _basin(g, sx, sz)
    _hob(g, 2.480, 0.865)
    # a rail with pans over the window, hooks
    g.mat("steel")
    # --- the partition behind the driver: boards, glass over them in a chrome frame, a pole by the aisle
    X, za, zb = SCREEN_X, -Z + 0.010, -0.450
    g.mat("wood")
    for i in range(6):
        z = za + (zb - za) * (i + 0.5) / 6
        beam(g, (X, FT + 0.01, z), (X, DADO, z), (zb - za) / 6 - 0.002, 0.026, (0, 0, 1), 71 + i, PINE, 3)
    beam(g, (X, DADO + 0.012, za), (X, DADO + 0.012, zb), 0.046, 0.030, (1, 0, 0), 4.0, WALNUT, 4)
    g.mat("alu")
    top = 2.160
    loop = [(X, y, z) for z, y in rrect((za + zb) / 2 - 0.004, (DADO + 0.035 + top) / 2, zb - za - 0.030, top - DADO - 0.035, 0.07, 6)]
    tube(g, loop, 0.0125, 9, chrome, closed=True)
    frame_tube(g, [(X, FT + 0.002, zb), (X, 1.6, zb), (X, 2.4, zb), (X, ceil_y(X, zb) - 0.002, zb)], 0.0160, 8)
    for y in (FT, ceil_y(X, zb)):
        lathe(g, [(0.040, 0.0), (0.040, 0.005), (0.022, 0.014), (0.016, 0.016)], 20, lambda t, k, p: chrome(p), (X, y, zb), np.eye(3) if y < 1 else np.diag([1.0, -1.0, 1.0]), close=False)
    # --- the rails over the aisle with their straps
    for z in (-0.330, 0.400):
        y = 2.560
        pts = [(x, y, z) for x in np.linspace(-2.45, 2.60, 20)]
        g.mat("alu")
        tube(g, pts, 0.0145, 9, chrome)
        for x in (-2.45, -1.41, -0.41, 0.59, 1.71, 2.60):
            rod(g, (x, y, z), (x, ceil_y(x, z) + 0.002, z), 0.0090, None, 8, lambda t, i, p: chrome(p))
            lathe(g, [(0.030, 0.0), (0.030, -0.005), (0.014, -0.014)], 16, lambda t, k, p: chrome(p), (x, ceil_y(x, z), z), close=False)
    for x, a in ((-2.02, 0.05), (-0.92, -0.04), (0.08, 0.06), (1.12, -0.05), (2.16, 0.04)):
        _strap(g, (x, 2.560, -0.330), a)
    # --- the box over the front wheel with two old seats on it
    a0, a1, zf = 1.440, 2.800, -0.500
    g.mat("wood")
    for i in range(5):
        y = FT + 0.01 + (WELL_TOP - 0.030 - FT - 0.01) * (i + 0.5) / 5
        beam(g, (a0, y, zf - 0.012), (a1, y, zf - 0.012), (WELL_TOP - 0.030 - FT - 0.01) / 5 - 0.002, 0.024, (0, 1, 0), 81 + i, PINE, 6)
        beam(g, (a0 + 0.012, y, -Z + 0.01), (a0 + 0.012, y, zf - 0.026), (WELL_TOP - 0.030 - FT - 0.01) / 5 - 0.002, 0.024, (0, 1, 0), 91 + i, PINE, 3)
    planks(g, a0 - 0.012, a1, -Z + 0.004, zf + 0.012, WELL_TOP, 0.030, 5, tone(OAK), "wood", 0.005, seed=13.0, cuts=8)
    g.mat("alu")
    board(g, (a0 - 0.010, WELL_TOP - 0.012, zf + 0.0135), (a1, WELL_TOP - 0.012, zf + 0.0135), 0.034, 0.003, (0, 1, 0), lambda q, x, p: alu(p, 1.0), 0.001, 6)
    for i, x in enumerate(SEAT_X):
        seat(g, (x, WELL_TOP + 0.142, -0.815), 0.0, 0.600, 3.0 + i, 0.024, patched=i == 0)
    # --- the bookcase under the window
    b0, b1, by = SHELF
    zf = -Z + 0.350
    g.mat("wood")
    for x in (b0 + 0.011, (b0 + b1) / 2, b1 - 0.011):
        beam(g, (x, FT, (-Z + zf) / 2), (x, by - 0.022, (-Z + zf) / 2), zf + Z - 0.004, 0.022, (0, 0, 1), x * 7, OAK, 4)
    for y in (FT + 0.075, FT + 0.385):
        planks(g, b0 + 0.02, b1 - 0.02, -Z + 0.004, zf - 0.006, y, 0.020, 2, tone(OAK), "wood", 0.003, seed=y * 9, cuts=6)
    planks(g, b0 - 0.014, b1 + 0.014, -Z + 0.002, zf + 0.014, by, 0.026, 3, tone(OAK), "wood", 0.005, seed=17.0, cuts=8)
    beam(g, (b0, FT + 0.032, zf - 0.020), (b1, FT + 0.032, zf - 0.020), 0.062, 0.020, (0, 1, 0), 17.7, mul(WALNUT, 0.8), 6)
    g.mat("deszka")
    box(g, ((b0 + b1) / 2, (FT + by) / 2, -Z + 0.010), (b1 - b0, by - FT - 0.03, 0.012), 0.001, None, mul(INNER, 0.80))
    # --- two seats and the table between them
    tx, tz = DIN
    seat(g, (tx - 0.735, FT + 0.460, tz + 0.010), 0.0, 0.640, 7.0, 0.330)
    seat(g, (tx + 0.735, FT + 0.460, tz + 0.010), math.pi, 0.640, 9.0, 0.330, patched=True)
    planks(g, tx - 0.430, tx + 0.430, -Z + 0.012, tz + 0.350, TABLE_Y, 0.032, 5, tone(PINE, 0.12), "wood", 0.006, "x", 5, 9.0)
    g.mat("alu")
    edge = [(tx - 0.432, TABLE_Y - 0.016, -Z + 0.02), (tx - 0.432, TABLE_Y - 0.016, tz + 0.352), (tx + 0.432, TABLE_Y - 0.016, tz + 0.352), (tx + 0.432, TABLE_Y - 0.016, -Z + 0.02)]
    for a, b in zip(edge, edge[1:]):
        nn = unit(np.cross(np.asarray(b) - a, (0, 1.0, 0)))
        board(g, np.asarray(a) - nn * 0.0005, np.asarray(b) - nn * 0.0005, 0.030, 0.004, (0, 1, 0), lambda q, x, p: alu(p, 1.1), 0.001, 4)
    leg = np.array([tx, 0, tz + 0.170])
    lathe(g, [(0.135, 0.0), (0.140, 0.008), (0.120, 0.020), (0.040, 0.034), (0.030, 0.050), (0.0275, 0.080), (0.0275, TABLE_Y - FT - 0.070), (0.060, TABLE_Y - FT - 0.040), (0.090, TABLE_Y - FT - 0.032)], 28, lambda t, k, p: chrome(p), leg + (0, FT, 0), close=False)
    # --- the box over the back wheel, and the bed across the back
    a0, a1, zf = BOX
    top = WELL_TOP - 0.010
    g.mat("wood")
    m = 5
    for i in range(m):
        y = FT + 0.01 + (top - 0.026 - FT - 0.01) * (i + 0.5) / m
        w_ = (top - 0.026 - FT - 0.01) / m - 0.002
        beam(g, (a0, y, zf - 0.012), (a1, y, zf - 0.012), w_, 0.024, (0, 1, 0), 101 + i, PINE, 6)
        beam(g, (a1 - 0.012, y, -Z + 0.01), (a1 - 0.012, y, zf - 0.026), w_, 0.024, (0, 1, 0), 111 + i, PINE, 3)
    planks(g, a0, a1 + 0.014, -Z + 0.004, zf + 0.014, top, 0.026, 4, tone(OAK), "wood", 0.005, seed=23.0, cuts=8)
    b0, b1 = BED
    hb = FT + 0.440
    g.mat("wood")
    beam(g, (b1 - 0.016, hb - 0.028, -Z + 0.02), (b1 - 0.016, hb - 0.028, Z - 0.02), 0.070, 0.032, (0, 1, 0), 1.2, OAK, 10)
    beam(g, (b1 - 0.050, FT + 0.032, BOX[2]), (b1 - 0.050, FT + 0.032, CX[2]), 0.064, 0.024, (0, 1, 0), 1.6, mul(WALNUT, 0.7), 6)
    box(g, ((b0 + b1) / 2, hb - 0.012, 0), (b1 - b0 - 0.03, 0.020, 2 * Z - 0.05), 0.002, None, mul(OAK, 0.75))
    mid = (BOX[2] + CX[2]) / 2
    wd = CX[2] - BOX[2] - 0.02
    for i in (0, 1):
        z = BOX[2] + 0.010 + wd * (i + 0.5) / 2
        cab_door(g, wd / 2 - 0.018, hb - 0.066 - FT - 0.080, SAGE, (b1 - 0.016, (FT + 0.074 + hb - 0.066) / 2, z), TO_FRONT, (0, 0.02), 11 + i, 0.022, 0.044, pull="cup")
    # --- a net for luggage over the seats
    g.mat("steel")
    nx0, nx1, ny, nz = 1.500, 2.660, 2.500, -0.840
    for z, y in ((nz, ny + 0.020), (-Z + 0.050, ny)):
        rod(g, (nx0, y, z), (nx1, y, z), 0.0075, None, 9, BRASS)
    for x in (nx0 + 0.06, (nx0 + nx1) / 2, nx1 - 0.06):
        tube(g, spline([(x, ny - 0.110, -Z + 0.030), (x, ny - 0.060, -Z + 0.080), (x, ny - 0.018, -Z + 0.180), (x, ny + 0.020, nz)], 14), 0.0065, 7, BRASS)
        lathe(g, [(0.0, 0.012), (0.012, 0.006), (0.012, -0.006), (0.0, -0.012)], 12, BRASS, (x, ny + 0.020, nz), close=False)
    g.mat("canvas")
    for i in range(29):
        x = nx0 + 0.02 + (nx1 - nx0 - 0.04) * i / 28
        tube(g, [(x, ny + 0.018 * k + (-0.030 * math.sin(k * math.pi)), -Z + 0.050 + (nz + Z - 0.050) * k) for k in np.linspace(0, 1, 5)], 0.0016, 4, S(0.66, 0.56, 0.38))
    for k in (0.2, 0.4, 0.6, 0.8):
        tube(g, [(x, ny + 0.018 * k - 0.030 * math.sin(k * math.pi) + 0.0012, -Z + 0.050 + (nz + Z - 0.050) * k) for x in np.linspace(nx0 + 0.02, nx1 - 0.02, 6)], 0.0016, 4, S(0.66, 0.56, 0.38))
    _driver(g)
    return [build("busz_butor", g, 40.0)]


def _strap(g, at, a):
    """A leather strap over the rail with a wooden ring in it."""
    at = np.asarray(at, float)
    s0 = len(g.v)
    g.mat("leather")
    c = S(0.33, 0.175, 0.085)
    tube(g, [(0.0, 0.017, 0), (0.012, 0.012, 0), (0.014, -0.02, 0), (0.008, -0.10, 0), (0.004, -0.180, 0)], 0.0165, 6, c, ry=0.0020, up=lambda i: ((0, 1, 0), (0.7, 0.7, 0), (1, 0, 0), (1, 0, 0), (1, 0, 0))[i], square=0.8, caps="flat")
    tube(g, [(0.0, 0.017, 0), (-0.012, 0.012, 0), (-0.014, -0.02, 0), (-0.008, -0.10, 0), (-0.004, -0.180, 0)], 0.0165, 6, c, ry=0.0020, up=lambda i: ((0, 1, 0), (-0.7, 0.7, 0), (-1, 0, 0), (-1, 0, 0), (-1, 0, 0))[i], square=0.8, caps="flat")
    g.mat("steel")
    box(g, (0, -0.105, 0), (0.022, 0.012, 0.038), 0.002, None, BRASS)
    g.mat("wood")
    R = 0.052
    tube(g, [(0.0, -0.186 - R + math.cos(t) * R, math.sin(t) * R) for t in np.linspace(0, TAU, 26, endpoint=False)], 0.0095, 8, S(0.74, 0.62, 0.44), closed=True)
    g.move(rot((1, 0, 0), a) @ rot((0, 1, 0), a * 3), at, s0)


def _basin(g, sx, sz):
    """An enamel basin in the counter with a brass tap behind it."""
    g.mat("glaze")
    wh, bl = S(0.88, 0.87, 0.82), S(0.13, 0.22, 0.40)
    rings = [[(x, CTOP + y, z) for x, z in rrect(sx, sz, 0.330 + 2 * gr, 0.300 + 2 * gr, max(0.012, r), 5)] for gr, y, r in ((0.041, 0.001, 0.066), (0.043, 0.006, 0.068), (0.036, 0.010, 0.064), (0.002, 0.009, 0.056), (-0.006, -0.004, 0.050), (-0.016, -0.080, 0.050), (-0.034, -0.112, 0.050), (-0.080, -0.118, 0.040), (-0.140, -0.122, 0.020))]
    f0 = len(g.f)
    loft(g, rings, lambda p, i, k: worn(bl if i in (0, 1, 2) else mix(wh, S(0.62, 0.52, 0.38), 0.25 * smooth(0.0, 0.5, fbm(p, 14, 3)) if i > 5 else 0), 0.30 if i < 3 else 0.12), caps=(False, True))
    g.turn(f0, lambda m: np.array([sx, CTOP + 0.06, sz]) - m)
    g.mat("steel")
    lathe(g, [(0.0, 0.0), (0.020, 0.0), (0.022, 0.003), (0.014, 0.003), (0.012, 0.001), (0.0, 0.001)], 18, S(0.70, 0.70, 0.70), (sx, CTOP - 0.122, sz), close=False)
    z = 1.082
    rod(g, (sx, CTOP, z), (sx, CTOP + 0.030, z), 0.021, 0.016, 16, BRASS)
    tube(g, spline([(sx, CTOP + 0.02, z), (sx, CTOP + 0.13, z), (sx, CTOP + 0.190, z - 0.020), (sx, CTOP + 0.208, z - 0.070), (sx, CTOP + 0.190, z - 0.120), (sx, CTOP + 0.150, z - 0.133)], 26), 0.0092, 12, lambda i, j, p: mul(BRASS, 1 + 0.12 * fbm(p, 20, 1)))
    for s in (-1, 1):
        rod(g, (sx, CTOP + 0.050, z), (sx + s * 0.052, CTOP + 0.050, z), 0.0072, None, 10, BRASS)
        for a in (0, math.pi / 2):
            q = np.array([0, math.cos(a), math.sin(a)]) * 0.021
            rod(g, np.array([sx + s * 0.056, CTOP + 0.050, z]) - q, np.array([sx + s * 0.056, CTOP + 0.050, z]) + q, 0.0046, None, 8, BRASS)


def _hob(g, hx, hz):
    """Two gas rings on a black enamel tray."""
    g.mat("glaze")
    f0 = len(g.f)
    rings = [[(x, CTOP + y, z) for x, z in rrect(hx, hz, w, d, r, 5)] for w, d, r, y in ((0.300, 0.440, 0.022, 0.0), (0.302, 0.442, 0.024, 0.014), (0.294, 0.434, 0.020, 0.018), (0.272, 0.412, 0.018, 0.012), (0.10, 0.16, 0.01, 0.0115))]
    loft(g, rings, lambda p, i, k: worn(S(0.075, 0.07, 0.07), 0.35 * smooth(0.1, 0.6, fbm(p, 14, 3))), caps=(False, True))
    g.turn(f0, lambda m: (m[0] - hx, 0.35, m[2] - hz) if m[1] < CTOP + 0.0145 else (0, 1, 0))
    g.mat("iron")
    for z in (hz - 0.100, hz + 0.105):
        lathe(g, [(0.0, 0.0), (0.040, 0.0), (0.044, 0.006), (0.040, 0.014), (0.030, 0.016), (0.030, 0.021), (0.022, 0.024), (0.0, 0.0245)], 26, lambda t, k, p: S(0.30, 0.28, 0.26) if k < 5 else S(0.13, 0.12, 0.115), (hx, CTOP + 0.012, z), close=False)
        c = np.array([hx, CTOP, z])
        for i in range(4):
            a = math.pi / 4 + i * math.pi / 2
            q = np.array([math.cos(a), 0, math.sin(a)])
            tube(g, [c + q * 0.100 + (0, 0.014, 0), c + q * 0.097 + (0, 0.032, 0), c + q * 0.090 + (0, 0.037, 0), c + q * 0.030 + (0, 0.037, 0)], 0.0042, 6, S(0.10, 0.095, 0.09))
        tube(g, [(hx + math.cos(t) * 0.100, CTOP + 0.018, z + math.sin(t) * 0.100) for t in np.linspace(0, TAU, 30, endpoint=False)], 0.0036, 6, S(0.10, 0.095, 0.09), closed=True)


def _driver(g):
    """The driver's corner: a dashboard right across with its clocks let into a cowl, the big thin wheel,
    his seat, the levers."""
    zq = -0.660                                 # the middle of his place
    dash = lambda p, *a: worn(mul(S(0.085, 0.175, 0.170), 1 + 0.08 * fbm(p, 7, 3)), 0.22 * smooth(0.1, 0.6, fbm(p, 9, 6)))
    g.mat("lemez")
    # its section from the floor up, over the top and to the glass, drawn along z; the nose's curve in front
    front = lambda z: 0.055 * math.cos(math.pi / 2 * min(1.0, abs(z) / 1.1))
    def section(z):
        hood = math.exp(-((z - zq) / 0.290) ** 4)       # it swells up round the clocks
        k = front(z)
        x_glass = ba.NOSE.at(z, 1.50, -IN)[0] if abs(z) < 0.80 else 4.10 - 0.20 * ((abs(z) - 0.80) / 0.33) ** 2 * 1.0
        return [(3.905 + k, FT), (3.895 + k, FT + 0.30), (3.790 + k, FT + 0.560), (3.722 + k - 0.050 * hood, FT + 0.640 + 0.010 * hood), (3.722 + k - 0.040 * hood, FT + 0.690 + 0.030 * hood), (3.750 + k + 0.012 * hood, FT + 0.780 + 0.125 * hood), (3.790 + k + 0.020 * hood, FT + 0.812 + 0.135 * hood), (3.870 + k, FT + 0.822 + 0.085 * hood), (x_glass + 0.01, FT + 0.832)]
    zs = np.concatenate([np.linspace(-1.125, -0.30, 26), np.linspace(-0.26, 0.80, 15), np.linspace(0.87, 1.125, 6)])
    s0 = len(g.f)
    loft(g, [[(x, y, z) for x, y in section(z)] for z in zs], dash, closed=False)
    g.turn(s0, lambda c: (c[0] - 4.02, 0.55 * (c[1] - FT - 0.62), 0))
    g.mat("alu")
    tube(g, [(section(z)[3][0] - 0.004, section(z)[3][1] - 0.012, z) for z in zs], 0.0085, 7, chrome, ry=0.005, up=(0, 1, 0))
    # the clocks lie in the slope of the cowl
    U, V = np.array([0, 0, 1.0]), None
    a, b = np.array(section(zq)[4]), np.array(section(zq)[5])
    d = unit(np.array([b[0] - a[0], b[1] - a[1], 0]))
    n = np.array([-d[1], d[0], 0.0])
    T = np.stack([np.cross(d, n), d, n], 1)     # x to the right as the driver sees it, y up the slope, z to him
    if T[2, 0] < 0:
        T[:, 0] *= -1
    mid = np.array([(a[0] + b[0]) / 2, (a[1] + b[1]) / 2, zq])
    for name, du, dv, w in (("sebesseg", 0.0, 0.010, 0.158), ("nyalka", -0.150, 0.006, 0.098), ("eso", 0.150, 0.006, 0.098), ("ora", 0.262, 0.002, 0.086)):
        k = math.exp(-((du) / 0.290) ** 4)
        qa, qb = np.array(section(zq + du)[4]), np.array(section(zq + du)[5])
        c = np.array([(qa[0] + qb[0]) / 2, (qa[1] + qb[1]) / 2, zq + du]) + d * dv + n * 0.012
        g.mat("alu")
        N = np.stack([T[:, 0], n, np.cross(T[:, 0], n)], 1)
        lathe(g, [(w * 0.50 + 0.012, -0.030), (w * 0.50 + 0.012, 0.004), (w * 0.50 + 0.006, 0.010), (w * 0.50 - 0.002, 0.006), (w * 0.50 - 0.003, 0.000)], 34, lambda t, k_, p: chrome(p), c, N, close=False)
        from busz import flat_sheet
        flat_sheet(g, name, c + n * 0.0015, T[:, 0], d, w - 0.002, "busz_fel")
    # switches in a row, a bell push, the radio with its two knobs in the middle
    for i in range(6):
        z = 0.02 + i * 0.052
        x, y = section(z)[3]
        g.mat("alu")
        lathe(g, [(0.0145, -0.004), (0.0150, 0.004), (0.009, 0.008), (0.0, 0.008)], 14, lambda t, k, p: chrome(p), (x + 0.004, y + 0.028, z), rot((0, 0, 1), math.pi / 2 - 0.1), close=False)
        g.mat("plastic")
        lathe(g, [(0.0055, 0.006), (0.0055, 0.022), (0.0105, 0.030), (0.0095, 0.040), (0.0, 0.043)], 12, (S(0.88, 0.85, 0.74), S(0.66, 0.12, 0.07), S(0.88, 0.85, 0.74), S(0.86, 0.52, 0.06), S(0.88, 0.85, 0.74), S(0.13, 0.32, 0.22))[i], (x + 0.004, y + 0.028, z), rot((0, 0, 1), math.pi / 2 - 0.1), close=False)
    g.mat("black")
    c = np.array([3.846 + front(0.1), FT + 0.462, 0.10])
    A = rot((0, 0, 1), 0.38)
    box(g, c, (0.050, 0.075, 0.230), 0.006, A, S(0.05, 0.05, 0.05))
    g.mat("feny")
    box(g, c + A @ np.array([-0.0262, 0.014, 0.0]), (0.002, 0.018, 0.110), 0.0005, A, (1, 1, 1))
    g.mat("alu")
    for z in (-0.088, 0.088):
        lathe(g, [(0.017, 0.0), (0.017, 0.012), (0.012, 0.018), (0.0, 0.018)], 16, lambda t, k, p: chrome(p), c + A @ np.array([-0.026, 0.0, z]), A @ rot((0, 0, 1), math.pi / 2), close=False)
    # the wheel on its column
    hub = np.array([3.560, FT + 0.835, zq])
    ax = unit(np.array([-0.62, 0.785, 0]))
    g.mat("black")
    rod(g, hub - ax * 0.02, hub - ax * 0.70, 0.026, 0.034, 14, S(0.06, 0.06, 0.058))
    u = np.array([0, 0, 1.0])
    v = np.cross(ax, u)
    R = 0.252
    rim = lambda t: hub + ax * 0.035 + (u * math.cos(t) + v * math.sin(t)) * R
    tube(g, [rim(t) for t in np.linspace(0, TAU, 56, endpoint=False)], 0.0135, 10, lambda i, j, p: mul(S(0.88, 0.84, 0.70), 0.96 + 0.08 * fbm(p, 9, 2)), closed=True)
    for k in range(3):
        t = math.pi / 2 + k * TAU / 3
        g.mat("alu")
        for o in (-0.055, 0.055):
            tube(g, spline([hub + ax * 0.004 + (u * math.cos(t + o * 2) + v * math.sin(t + o * 2)) * 0.040, hub + ax * 0.010 + (u * math.cos(t + o) + v * math.sin(t + o)) * R * 0.55, rim(t + o * 0.8)], 10), 0.0052, 7, chrome)
    g.mat("alu")
    M = np.stack([u, ax, np.cross(u, ax)], 1)
    lathe(g, [(0.056, -0.022), (0.058, 0.002), (0.050, 0.014), (0.0, 0.016)], 26, lambda t, k, p: chrome(p), hub, M, close=False)
    g.mat("plastic")
    lathe(g, [(0.040, 0.014), (0.038, 0.022), (0.022, 0.028), (0.0, 0.030)], 24, S(0.62, 0.20, 0.09), hub, M, close=False)
    g.mat("alu")
    tube(g, [hub + ax * 0.0315 + (u * math.cos(t) + v * math.sin(t)) * (0.026 * (1 - t / 15.5)) for t in np.linspace(0, 14.5, 40)], 0.0020, 5, chrome)
    # the gear lever and the handbrake
    g.mat("rubber")
    lathe(g, [(0.085, 0.0), (0.080, 0.012), (0.055, 0.030), (0.058, 0.038), (0.036, 0.055), (0.038, 0.062), (0.018, 0.080)], 22, S(0.07, 0.07, 0.068), (3.500, FT, -0.215), close=False)
    g.mat("steel")
    tube(g, spline([(3.500, FT + 0.06, -0.215), (3.505, FT + 0.24, -0.225), (3.470, FT + 0.42, -0.245), (3.440, FT + 0.560, -0.255)], 18), 0.0085, 9, S(0.62, 0.62, 0.61))
    g.mat("glaze")
    lathe(g, [(0.010, -0.012), (0.026, 0.002), (0.030, 0.018), (0.024, 0.036), (0.0, 0.044)], 20, S(0.80, 0.44, 0.10), (3.440, FT + 0.560, -0.255), close=False)
    g.mat("iron")
    tube(g, [(3.330, FT + 0.04, -0.300), (3.250, FT + 0.30, -0.300)], 0.012, 8, lambda i, j, p: iron(p, 4), ry=0.006)
    g.mat("rubber")
    tube(g, [(3.262, FT + 0.262, -0.300), (3.218, FT + 0.400, -0.300)], 0.016, 9, S(0.07, 0.07, 0.068))
    for i, z in enumerate((-0.86, -0.72, -0.56)):       # pedals
        g.mat("iron")
        tube(g, [(3.860, FT + 0.10, z), (3.800, FT + 0.075, z)], 0.008, 6, S(0.14, 0.13, 0.12))
        g.mat("rubber")
        box(g, (3.785, FT + 0.085, z), (0.016, 0.110 if i == 2 else 0.080, 0.070 if i == 2 else 0.085), 0.006, rot((0, 0, 1), 0.55), S(0.08, 0.08, 0.078))
    # his seat on its spring, with a crocheted square on the back
    c = np.array([3.180, FT + 0.500, zq])
    g.mat("iron")
    lathe(g, [(0.17, 0.0), (0.175, 0.010), (0.12, 0.030), (0.075, 0.040), (0.070, 0.250), (0.150, 0.300), (0.200, 0.310), (0.200, 0.330)], 26, lambda t, k, p: S(0.11, 0.105, 0.10), (c[0], FT, zq), close=False)
    g.mat("steel")
    tube(g, [(c[0] + math.cos(t) * 0.095, FT + 0.060 + t / TAU * 0.036, zq + math.sin(t) * 0.095) for t in np.linspace(0, TAU * 5.4, 110)], 0.0085, 6, S(0.50, 0.50, 0.49))
    ln = lambda x, z: mul(OX, 0.62 if min(abs((z + 0.25) % 0.0833), 0.0833 - abs((z + 0.25) % 0.0833)) < 0.0045 and abs(x) < 0.17 else 1.0)
    pipe = S(0.80, 0.72, 0.54)
    cushion(g, 0.460, 0.500, 0.115, OX, pipe, c + (0, -0.070, 0), rot((0, 0, 1), 0.06), 0.024, (), 5.0, "leather", 0.070, 0.0278, sit=((-0.02, 0.0, 0.020),), stripe=ln)
    cushion(g, 0.580, 0.480, 0.095, OX, pipe, c + (-0.262, 0.270, 0), rot((0, 0, 1), math.pi / 2 + 0.15), 0.022, (), 6.0, "leather", 0.110, 0.0278, stripe=lambda x, z: ln(x * 0.7, z))
    g.mat("alu")
    for sz in (-1, 1):
        zz = zq + sz * 0.285
        tube(g, spline([(c[0] - 0.225, c[1] + 0.030, zz), (c[0] - 0.260, c[1] + 0.150, zz), (c[0] - 0.225, c[1] + 0.215, zz), (c[0] - 0.150, c[1] + 0.225, zz), (c[0] + 0.080, c[1] + 0.222, zz), (c[0] + 0.130, c[1] + 0.200, zz)], 24), 0.0105, 8, chrome)
        g.mat("leather")
        tube(g, [(c[0] - 0.150, c[1] + 0.236, zz), (c[0] + 0.080, c[1] + 0.234, zz)], 0.026, 9, mul(OX, 0.9), ry=0.016)
        g.mat("alu")
    # a mirror over the glass, the sun blind rolled up
    box(g, (3.842, 2.445, -0.12), (0.016, 0.085, 0.330), 0.007, rot((0, 0, 1), 0.28), lambda l, p: alu(p, 1.0))
    g.mat("steel")
    f0 = len(g.f)
    q = [np.array([3.842, 2.445, -0.12]) + rot((0, 0, 1), 0.28) @ np.array([-0.0088, y, z]) for z, y in ((-0.155, -0.034), (0.155, -0.034), (0.155, 0.034), (-0.155, 0.034))]
    g.face([g.vert(p, S(0.80, 0.84, 0.86)) for p in q], [(0.3, 0.3)] * 4)
    g.turn(f0, (-1, 0, 0))


# ------------------------------------------------------------------ cloth

def textil():
    g = Geo()
    # --- curtains, each caught back to its post
    trim = [(0.78, 0.795, NAVY), (0.815, 0.865, MUSTARD), (0.885, 0.90, NAVY), (0.0, 0.035, S(0.80, 0.74, 0.60))]
    top, low = ba.WIN[1] - 0.010, ba.WIN[0] + 0.012

    def pair(wall, a, b, z, seed, which=(-1, 1)):
        w = b - a
        rings = []
        x0, x1 = a + 0.005, b - 0.005
        for side in which:
            lo, hi = (x0, x0 + w * 0.27) if side < 0 else (x1 - w * 0.27, x1)
            curtain(g, lo, hi, top, low, z, LINEN, trim, 0.60, seed + side, 3, 0.012, side)
            rings += [(q - x0) / (x1 - x0) for q in np.linspace(lo + 0.02, hi - 0.02, 4)]
        rail(g, (x0 - 0.03, top + 0.010, z), (x1 + 0.03, top + 0.010, z), 0.0055, rings=rings)
        for q in (x0 - 0.018, x1 + 0.018):
            rod(g, (q, top + 0.010, z), (q, top + 0.010, z + math.copysign(0.050, z)), 0.0042, None, 7, BRASS)
    for i, (a, b) in enumerate(ba.FAR_WINS[1:]):
        pair(FAR, a, b, -1.092, 3.0 + i * 2.7)
    a, b = ba.YARD_WINS[0]
    pair(YARD, a, b, 1.092, 23.0)
    # --- the bay in the counter: flowered cloth on a wire
    n = 8
    W = (CX[1] - CX[0] - 0.044) / n
    bx = CX[0] + 0.022 + W * 2.5
    curtain(g, bx - W / 2 + 0.024, bx + W / 2 - 0.024, CTOP - 0.106, FT + 0.118, CX[2] + 0.008, S(0.66, 0.28, 0.20), [(0.0, 0.05, S(0.88, 0.80, 0.62)), (0.90, 0.93, S(0.88, 0.80, 0.62)), (0.95, 0.965, S(0.88, 0.80, 0.62))], None, 5.0, 11, 0.012)
    rail(g, (bx - W / 2 + 0.018, CTOP - 0.102, CX[2] + 0.008), (bx + W / 2 - 0.018, CTOP - 0.102, CX[2] + 0.008), 0.0035)
    # --- the runner down the aisle, a small one by the bed
    cream = S(0.83, 0.74, 0.52)
    rag_rug(g, 3.30, 0.62, (RED, cream, NAVY, S(0.42, 0.50, 0.36), MUSTARD, S(0.55, 0.36, 0.30)), (0.18, FT + 0.001, 0.060), 0.008, 14)
    rag_rug(g, 0.78, 0.44, (cream, NAVY, RUST, S(0.42, 0.50, 0.36)), (-2.36, FT + 0.001, 0.055), math.pi / 2 - 0.04, 19, tail=0.036)
    # --- the bed: mattress, a patchwork quilt turned back at the pillows
    b0, b1 = BED
    y = FT + 0.440
    cushion(g, b1 - b0 - 0.020, 2 * Z - 0.060, 0.150, LINEN, NAVY, ((b0 + b1) / 2 - 0.006, y + 0.075, 0.0), None, 0.012, (), 2, "vaszon", 0.06, 0.070, stripe=lambda x, z: NAVY if abs((z * 9.0) % 1.0 - 0.5) < 0.05 else LINEN)
    cols = (S(0.62, 0.22, 0.14), S(0.88, 0.76, 0.46), S(0.26, 0.42, 0.42), S(0.86, 0.84, 0.76), S(0.17, 0.26, 0.38), S(0.44, 0.52, 0.32), S(0.78, 0.46, 0.18), S(0.52, 0.27, 0.32))
    n, m = 8, 5
    way = spline([(b0 + 0.030, y + 0.178), (b0 + 0.30, y + 0.184), (b1 - 0.10, y + 0.180), (b1 - 0.020, y + 0.160), (b1 + 0.018, y + 0.100), (b1 + 0.020, y - 0.030)], 60)
    zs = (-0.42, Z - 0.045)

    def quilt(u, v):
        k = u * 59
        i = min(58, int(k))
        x, yy = way[i] + (way[i + 1] - way[i]) * (k - i)
        z = zs[0] + (zs[1] - zs[0]) * v
        puff = abs(math.sin(u * m * math.pi)) ** 0.5 * abs(math.sin(v * n * math.pi)) ** 0.5
        d = unit(way[min(59, i + 1)] - way[max(0, i - 1)])
        w = 0.016 * puff + 0.006 * math.sin(z * 9 + u * 3) * smooth(0.6, 1.0, u)
        return np.array([x - d[1] * w, yy + d[0] * w, z])

    def patch(p, u, v, side):
        if side > 0:                            # (its lining: u runs forward, v to the yard, so side 1 is below)
            return S(0.70, 0.62, 0.48)
        i, j = min(m - 1, int(u * m)), min(n - 1, int(v * n))
        c = cols[(i * 3 + j * 5 + (i * j) % 3) % 8]
        k = (i * 7 + j * 3) % 4
        fu, fv = (u * m) % 1.0, (v * n) % 1.0
        if k == 1 and int(fu * 6) % 2:
            c = mix(c, LINEN, 0.45)
        elif k == 2 and (int(fu * 5) + int(fv * 5)) % 2:
            c = mix(c, LINEN, 0.40)
        elif k == 3 and math.hypot((fu * 3) % 1 - 0.5, (fv * 3) % 1 - 0.5) < 0.24:
            c = mix(c, LINEN, 0.75)
        edge = min(fu, 1 - fu, fv, 1 - fv)
        return mul(c, (0.62 + 0.38 * smooth(0.0, 0.07, edge)) * (1 + 0.05 * fbm(p, 7, 3)))
    sheet(g, quilt, 60, 88, patch, 0.012, "vaszon")
    # the sheet folded back over it
    def fold(u, v):
        x, yy = b0 + 0.030 + (b1 + 0.004 - b0 - 0.030) * v, y + 0.186 + 0.004 * math.sin(v * 21)
        z = -0.42 - 0.030 + u * 0.200
        r = 0.018 * math.sin(min(1.0, u * 2.0) * math.pi / 2)
        dip = smooth(0.90, 1.0, v) * 0.030
        return np.array([x, yy + r + 0.004 * math.sin(v * 15 + u * 4) - dip, z])
    sheet(g, fold, 10, 26, lambda p, u, v, side: mul(LINEN, 1.0 + 0.05 * fbm(p, 5, 2)), 0.008, "vaszon")
    lie = lambda a, b=0.0: rot((0, 1, 0), a) @ rot((1, 0, 0), -math.pi / 2 + 0.16) @ rot((0, 0, 1), b)
    pillow(g, 0.40, 0.46, 0.150, LINEN, NAVY, (b0 + 0.225, y + 0.235, -0.780), lie(0.05, 0.02), 2, n=22, pattern=lambda u, v: NAVY if 0.80 < abs(v) < 0.86 else LINEN)
    pillow(g, 0.38, 0.44, 0.145, LINEN, MUSTARD, (b0 + 0.610, y + 0.232, -0.790), lie(-0.07, -0.03), 5, n=22)
    # a yarn snail on the box seat, a cushion, the blanket over its end
    a0, a1, zf = BOX
    yb = WELL_TOP - 0.010
    cushion(g, a1 - a0 - 0.05, zf + Z - 0.035, 0.085, S(0.24, 0.42, 0.40), S(0.86, 0.80, 0.62), ((a0 + a1) / 2, yb + 0.044, (zf - Z) / 2 + 0.004), None, 0.022, [(-0.36, 0.0), (0.0, 0.0), (0.36, 0.0)], 12)
    lean = lambda a, b, c: rot((0, 1, 0), a) @ rot((1, 0, 0), -b) @ rot((0, 0, 1), c)
    pillow(g, 0.38, 0.36, 0.145, S(0.62, 0.235, 0.155), LINEN, (a0 + 0.300, yb + 0.265, -Z + 0.140), lean(0.20, 0.32, 0.05), 3, front=yarn_snail(MUSTARD, LINEN, 1.0), tassel=LINEN)
    pillow(g, 0.34, 0.33, 0.135, MUSTARD, NAVY, (a0 + 0.660, yb + 0.245, -Z + 0.130), lean(-0.16, 0.34, -0.05), 5, n=30, pattern=lambda u, v: NAVY if 0.36 < abs(u) < 0.52 else MUSTARD)
    drape(g, [(-Z + 0.085, yb + 0.330), (-Z + 0.100, yb + 0.140), (-Z + 0.160, yb + 0.110), (-0.70, yb + 0.112), (zf - 0.030, yb + 0.100), (zf + 0.024, yb + 0.050), (zf + 0.026, yb - 0.140)], 0.34, S(0.46, 0.52, 0.40), (a1 - 0.230, 0, 0), rot((0, 1, 0), -math.pi / 2), 0.011, [(a, a + 0.028, LINEN) for a in (0.70, 0.78, 0.86)] + [(a, a + 0.020, RED) for a in (0.745, 0.825)], 2.0, ends=(False, True))
    # --- the raincoat behind the driver
    s0 = len(g.v)
    on_hook(g, 0.74, 0.190, 0.070, S(0.80, 0.56, 0.10), 1.3, "filc", collar=S(0.64, 0.42, 0.07), buttons=S(0.22, 0.15, 0.09))
    g.move(TO_FRONT, (SCREEN_X + 0.024, 2.140, -0.925), s0)
    # a tea towel over the drawers' rail
    drape(g, [(0.0, -0.16), (0.004, -0.02), (0.012, 0.004), (0.020, -0.02), (0.026, -0.20), (0.028, -0.30)], 0.20, LINEN, (1.350, CTOP - 0.070, CX[2] - 0.016), rot((0, 1, 0), math.pi / 2), 0.004, [(a, a + 0.018, S(0.62, 0.20, 0.13)) for a in (0.80, 0.84, 0.90, 0.30)], 8.0, "vaszon", (False, False), wave=0.003)
    return [build("busz_textil", g, 60.0)]


# ------------------------------------------------------------------ small things

def apro():
    g, gl = Geo(), Geo()
    rnd = random.Random(16)
    # --- the table: grandad's notebook, tea, a shell, the magnifier, a pencil
    tx, tz = DIN
    ty = TABLE_Y
    notebook(g, (tx - 0.080, ty, tz + 0.080), ry(0.20))
    dots = lambda t, p: S(0.90, 0.87, 0.78) if (int(t / TAU * 12) + int(p[1] * 55)) % 2 == 0 and abs((t / TAU * 12) % 1 - 0.5) < 0.28 and abs((p[1] * 55) % 1 - 0.5) < 0.30 else None
    mug(g, (tx + 0.270, ty, tz - 0.080), 0.041, 0.090, S(0.62, 0.17, 0.11), a=-0.7, dots=dots)
    magnifier(g, (tx + 0.200, ty, tz + 0.190), 0.7, gl)
    pencil(g, (tx + 0.085, ty + 0.0037, tz - 0.020), (tx + 0.118, ty + 0.0037, tz + 0.150))
    shell(g, 0.028, (tx - 0.335, ty + 0.022, tz + 0.060), rot((0, 1, 0), 0.8) @ rot((1, 0, 0), 0.35))
    candle(g, (tx + 0.020, ty, tz - 0.255), 0.085)
    plate(g, (tx - 0.310, ty, tz - 0.190), 0.085, S(0.88, 0.86, 0.79), S(0.20, 0.36, 0.42))
    g.mat("clay")
    for i, (dx, dz) in enumerate(((-0.018, 0.0), (0.026, 0.020), (0.012, -0.030))):      # pogácsa
        lathe(g, [(0.0, 0.0), (0.021, 0.0), (0.024, 0.010), (0.021, 0.022), (0.012, 0.026), (0.0, 0.0265)], 14, lambda t, k, p: S(0.80, 0.56, 0.26) if k < 3 else S(0.68, 0.40, 0.14), (tx - 0.310 + dx, ty + 0.010, tz - 0.190 + dz), close=False)
    # --- the bookcase: the radio, books, jars with shells, a basket
    b0, b1, by = SHELF
    zs = -Z + 0.175
    x = b0 + 0.040
    colr = (S(0.42, 0.12, 0.09), S(0.14, 0.26, 0.36), S(0.20, 0.32, 0.20), S(0.70, 0.52, 0.22), S(0.60, 0.56, 0.46), S(0.33, 0.19, 0.30), S(0.52, 0.24, 0.12))
    y = FT + 0.385
    i = 0
    while x < (b0 + b1) / 2 - 0.080:
        w, h = rnd.uniform(0.020, 0.040), rnd.uniform(0.175, 0.225)
        book(g, (x + w / 2, y, zs), w, h, rnd.uniform(0.130, 0.165), mul(colr[i % 7], rnd.uniform(0.85, 1.15)))
        x += w + 0.0015
        i += 1
    book(g, (x + 0.036, y + 0.004, zs), 0.026, 0.190, 0.140, S(0.52, 0.24, 0.12), rot((0, 0, 1), 0.26))
    x = (b0 + b1) / 2 + 0.045
    for w, h in ((0.034, 0.215), (0.026, 0.190), (0.030, 0.205), (0.042, 0.222)):
        book(g, (x + w / 2, FT + 0.075, zs), w, h, 0.160, mul(colr[(i * 2) % 7], rnd.uniform(0.85, 1.15)))
        x += w + 0.0015
        i += 1
    placed(g, basket, ((b0 + b1) / 2 + 0.300, FT + 0.077, zs + 0.010), None, 1.05)
    placed(g, basket, (b0 + 0.200, FT + 0.077, zs), None, 1.25)

    def shells(q, r, h, n=26, s=(0.011, 0.017)):
        rr = random.Random(int(r * 1e4))
        for i in range(n):
            R = rr.uniform(*s)
            t, k = rr.uniform(0, TAU), (r - R * 1.05) * rr.uniform(0.35, 1.0)
            shell(q, R, (math.cos(t) * k, R * 0.9 + (h * 0.72) * i / n, math.sin(t) * k), rot((rr.random(), rr.random(), rr.random()), rr.uniform(0, 6)), mul(S(0.82, 0.68, 0.46), rr.uniform(0.8, 1.15)), seg=9, step=11, turns=3.2, seed=i, lip=False)

    def honey(col, k=0.80):
        def f(q, r, h):
            q.mat("glaze")
            lathe(q, [(0.0, 0.003), (r, 0.003), (r, h * k), (r * 0.6, h * k + 0.0008), (0.0, h * k + 0.0008)], 22, col, close=False)
        return f
    jar(g, gl, ((b0 + b1) / 2 + 0.090, FT + 0.387, zs), 0.050, 0.140, lambda q, r, h: shells(q, r, h, 22), cloth=(S(0.62, 0.15, 0.11), S(0.90, 0.86, 0.76)))
    jar(g, gl, ((b0 + b1) / 2 + 0.215, FT + 0.387, zs - 0.010), 0.044, 0.120, honey(S(0.62, 0.27, 0.02)), cloth=(S(0.16, 0.32, 0.42), S(0.90, 0.86, 0.76)))
    jar(g, gl, ((b0 + b1) / 2 + 0.325, FT + 0.387, zs + 0.012), 0.044, 0.120, honey(S(0.48, 0.05, 0.05)), S(0.76, 0.58, 0.18))
    placed(g, radio, (b0 + 0.170, by, -Z + 0.150), ry(0.10))
    # --- the kitchen: the kettle, spoons in a crock, jars along the sill, herbs, plates, soap
    hx, hz = 2.480, 0.865
    kettle(g, (hx, CTOP + 0.0375, hz + 0.105), 0.5, S(0.60, 0.17, 0.11), 1.0)
    pan(g, (hx, CTOP + 0.040, hz - 0.100), 0.082, S(0.10, 0.095, 0.09), ry(2.0), 0.13)
    g.mat("clay")
    cx, cz = 1.765, 1.030
    lathe(g, [(0.0, 0.0), (0.040, 0.0), (0.046, 0.006), (0.050, 0.060), (0.044, 0.100), (0.046, 0.108), (0.043, 0.110), (0.040, 0.102), (0.044, 0.060), (0.038, 0.012), (0.0, 0.010)], 28, lambda t, k, p: S(0.62, 0.47, 0.33) if p[1] < CTOP + 0.07 else S(0.24, 0.32, 0.36), (cx, CTOP, cz), close=False)
    g.mat("wood")
    for i, (dx, dz, tt) in enumerate(((0.020, 0.010, 0.10), (-0.018, 0.012, -0.12), (0.004, -0.020, 0.04))):
        d = unit((tt, 1, dz * 4))
        p0 = np.array([cx - dx * 0.4, CTOP + 0.014, cz - dz * 0.4])
        e = p0 + d * (0.215 + 0.016 * i)
        tube(g, [p0, (p0 + e) / 2, e], [0.0048, 0.0052, 0.0060], 8, mul(S(0.74, 0.54, 0.33), 0.9 + 0.1 * i))
        lathe(g, [(0.0, -0.030), (0.014, -0.020), (0.020, 0.0), (0.014, 0.022), (0.0, 0.030)], 12, mul(S(0.74, 0.54, 0.33), 0.9 + 0.1 * i), e + d * 0.022, ry(i * 1.1) @ np.diag([1, 1, 0.35]), close=False)
    for i, x in enumerate((2.300, 2.225)):
        g.mat("glaze")
        jar(g, gl, (x, CTOP, 1.085), 0.030, 0.085, honey((S(0.62, 0.10, 0.04), S(0.88, 0.87, 0.82))[i], 0.66), S(0.70, 0.70, 0.68))
    plate(g, (1.900, CTOP, 0.665), 0.050, S(0.86, 0.85, 0.78), S(0.30, 0.46, 0.42))
    g.mat("plastic")
    box(g, (1.900, CTOP + 0.016, 0.665), (0.056, 0.022, 0.036), 0.008, ry(0.3), S(0.52, 0.62, 0.34))
    for i, x in enumerate((1.930, 2.230, 2.530)):
        flowerpot(g, (x, ba.WIN[0] - 0.031, 1.108), 0.036, 0.062, (S(0.64, 0.35, 0.22), S(0.84, 0.81, 0.70), S(0.60, 0.33, 0.22))[i], True, 5.0 + i)
        leaves(g, (x, ba.WIN[0] + 0.025, 1.108), i)
    # mugs and pans on hooks under a rail over the kitchen's window
    g.mat("steel")
    ry_, rz = 2.520, 1.030
    rod(g, (1.78, ry_, rz), (2.68, ry_, rz), 0.0058, None, 10, BRASS)
    for x in (1.82, 2.64):
        rod(g, (x, ry_, rz), (x, ry_ + 0.055, rz + 0.075), 0.0048, None, 8, BRASS)
    for i, x in enumerate((1.90, 1.99, 2.08, 2.20, 2.34, 2.47, 2.57)):
        g.mat("steel")
        hook = [(x, ry_ - 0.026, rz - 0.020), (x, ry_ - 0.034, rz - 0.012), (x, ry_ - 0.026, rz - 0.003), (x, ry_ + 0.002, rz - 0.0070), (x, ry_ + 0.010, rz), (x, ry_ + 0.002, rz + 0.0075)]
        tube(g, spline(hook, 18), 0.0021, 6, BRASS)
        at = (x, ry_ - 0.034, rz - 0.014)
        if i < 3:
            s0 = len(g.v)
            mug(g, (0, 0, 0), 0.034, 0.072, (RUST, S(0.86, 0.80, 0.62), S(0.20, 0.38, 0.46))[i], tea=None, a=0.0)
            g.move(ry(0.4 * i - 0.2 + math.pi / 2) @ rot((0, 0, 1), math.pi / 2 - 0.12), (x, ry_ - 0.098, rz - 0.034), s0)
        elif i == 3:
            ladle(g, at, "ladle", TO_FAR, 0.20)
        elif i == 4:
            pan(g, at, 0.070, S(0.62, 0.36, 0.20), TO_FAR, 0.12, 0.040, S(0.66, 0.62, 0.56), "steel")
        elif i == 5:
            ladle(g, at, "turner", TO_FAR, 0.19)
        else:
            ladle(g, at, "spoon", TO_FAR, 0.20)
    # --- plates and papers with the bus's own orders
    k = Geo()
    painted(k, "vonal", *on(FAR, 0.090, 2.516, 0.010), 0.780)
    painted(k, "leszallas", YARD.at((DOOR[0] + DOOR[1]) / 2, 2.600, -IN - 0.030), TO_FAR @ rot((1, 0, 0), 0.24), 0.250)
    painted(k, "ulohely", YARD.at(-0.55, 2.602, -IN - 0.030), TO_FAR @ rot((1, 0, 0), 0.24), 0.200)
    painted(k, "veszkijarat", *on(BACK, 0.0, 2.470, 0.008), 0.250)
    painted(k, "vezeto", (3.905, 2.560, -0.560), TO_BACK @ rot((1, 0, 0), 0.62), 0.260)
    painted(k, "kapaszkodj", (SCREEN_X - 0.0145, DADO - 0.120, -0.620), TO_BACK, 0.220)
    painted(k, "csengo", *on(FAR, 1.590, 2.050, 0.006), 0.082)
    painted(k, "menetrend", (SCREEN_X - 0.0080, 1.835, -0.625), TO_BACK, 0.205, 0.0)
    painted(k, "jegy1", (SCREEN_X - 0.0085, 1.615, -0.880), TO_BACK @ rot((0, 0, 1), 0.12), 0.080, 0.0)
    painted(k, "jegy2", (SCREEN_X - 0.0095, 1.580, -0.820), TO_BACK @ rot((0, 0, 1), -0.16), 0.080, 0.0)
    # --- pictures: the photograph, the calendar, a poster, the postcards by the driver
    picture(g, "foto", *on(BACK, 0.0, 2.100, 0.010, 0.02), 0.150, S(0.30, 0.18, 0.10))
    picture(g, "naptar", *on(FAR, -2.810, 2.060, 0.005), 0.190, None, pins=(BRASS,), curl=0.01)
    picture(g, "plakat", *on(YARD, -2.878, 2.010, 0.005, -0.015), 0.190, None, pins=(RED, NAVY, MUSTARD, RED), curl=0.02)
    picture(g, "recept", *on(YARD, 1.710, 2.020, 0.005, 0.03), 0.110, None, pins=(BRASS,), curl=0.02)
    picture(g, "kepeslap", (3.873, 2.440, -0.910), TO_BACK @ rot((1, 0, 0), 0.30) @ rot((0, 0, 1), 0.07), 0.110, None, pins=(RED,), curl=0.02)
    # --- on the net over the seats: a hat, a case, a rolled blanket
    placed(g, straw_hat, (1.700, 2.505, -0.960), ry(0.4), 0.88)
    from soft import fringe
    s0 = len(g.v)
    g.mat("leather")
    f0 = len(g.f)
    w, h, d = 0.46, 0.130, 0.235
    ring = lambda y, k_: [(x, y, z) for x, z in rrect(0, 0, w - 2 * k_, d - 2 * k_, 0.022, 4)]
    tan = S(0.42, 0.235, 0.115)
    loft(g, [ring(0.0, 0.008), ring(0.006, 0.0), ring(h * 0.62 - 0.003, 0.0), ring(h * 0.62, 0.003), ring(h * 0.62 + 0.003, 0.0), ring(h - 0.006, 0.0), ring(h, 0.008)], lambda p, i, k_: mul(tan, (0.55 if i == 3 else 1.0) * (0.92 + 0.22 * fbm(p, 9, 5))), caps=(True, True))
    g.turn(f0, lambda c: (c[0], (c[1] - h / 2) * 3, c[2]))
    g.mat("steel")
    for sx in (-0.13, 0.13):
        box(g, (sx, h * 0.60, d / 2 + 0.002), (0.030, 0.034, 0.006), 0.001, None, BRASS)
    for sx in (-1, 1):
        for sz in (-1, 1):
            box(g, (sx * (w / 2 - 0.014), 0.012, sz * (d / 2 - 0.014)), (0.032, 0.028, 0.032), 0.008, None, BRASS)
            box(g, (sx * (w / 2 - 0.014), h - 0.012, sz * (d / 2 - 0.014)), (0.032, 0.028, 0.032), 0.008, None, BRASS)
    g.mat("leather")
    tube(g, spline([(-0.050, h * 0.45, d / 2), (-0.045, h * 0.42, d / 2 + 0.022), (0, h * 0.40, d / 2 + 0.028), (0.045, h * 0.42, d / 2 + 0.022), (0.050, h * 0.45, d / 2)], 14), 0.0065, 7, mul(tan, 0.7))
    g.move(ry(0.04), (2.250, 2.505, -0.985), s0)
    # --- on the dashboard: a yarn snail that nods, sunflower seeds in a tin; a plush one on the bed
    placed(g, plush, (3.985, FT + 0.835, 0.300), ry(-math.pi / 2 - 0.5), 0.52)
    placed(g, lambda q: plush(q, S(0.80, 0.62, 0.34), S(0.24, 0.42, 0.44)), (BED[0] + 0.30, FT + 0.655, 0.500), ry(0.9), 0.95)
    # --- slippers by the bed, a broom by the door
    from rooms import slipper
    for i, (dx, dz, a) in enumerate(((-2.720, -0.340, math.pi / 2 - 0.10), (-2.735, -0.225, math.pi / 2 + 0.16))):
        placed(g, lambda q, sx=(1 if i else -1): slipper(q, sx), (dx, FT + 0.003, dz), ry(a))
    placed(g, broom, (2.830, FT + 0.300, 1.030), rot((1, 0, 0), -0.03) @ rot((0, 0, 1), math.pi) @ ry(0.4), 0.80)
    # --- the lamp over the table
    placed(g, lambda q: lamp(q, 0.140, 0.300), (tx, ceil_y(tx, tz + 0.10), tz + 0.10))
    gl.mat("jar")
    # the partition's pane
    za, zb = -Z + 0.010, -0.450
    m = mesh2d(rrect((za + zb) / 2 - 0.004, (DADO + 0.035 + 2.160) / 2, zb - za - 0.040, 2.160 - DADO - 0.045, 0.065, 6), [], (), (), 0.02)
    f0 = len(gl.f)
    lay(gl.mat("acryl"), m, lambda z, y: (SCREEN_X, y, z), lambda p, z, y: (0.16, 0.19, 0.18, 0.16))
    gl.turn(f0, (1, 0, 0))
    print("lamp over the table: bulb at", (tx, round(ceil_y(tx, tz + 0.10) - 0.385, 3), round(tz + 0.10, 3)))
    return [build("busz_apro", g, 40.0), build("busz_bent_uveg", gl, 60.0), build("busz_bent_kepek", k, 60.0, weighted=False)]


def lampa():
    """The opal domes in chrome rings down the ceiling, and the string of bulbs along both eaves."""
    g, r, w = Geo().mat("feny"), Geo(), Geo()
    for x in (-1.600, 0.150, 1.900, 3.300):
        y = ceil_y(x, 0.035)
        k = 0.72 if x > 3 else 1.0
        lathe(g, [(0.118 * k, -0.004), (0.114 * k, -0.026), (0.092 * k, -0.046), (0.055 * k, -0.058), (0.0, -0.062)], 30, (1, 1, 1), (x, y, 0.035), close=False)
        lathe(r.mat("alu"), [(0.150 * k, 0.004), (0.152 * k, -0.008), (0.140 * k, -0.018), (0.122 * k, -0.020), (0.116 * k, -0.012)], 36, lambda t, i, p: chrome(p), (x, y, 0.035), close=False)
        print("dome", (x, round(y, 3), 0.035))
    bulb(g.mat("izzo"), (DIN[0], ceil_y(DIN[0], DIN[1] + 0.10) - 0.385, DIN[1] + 0.10), 0.026)
    w.mat("rubber")
    for wall in (FAR, YARD):
        xs = np.linspace(-3.30, 2.70, 9)
        f = 0.36
        for a, b in zip(xs, xs[1:]):
            line = []
            for q in np.linspace(0, 1, 9):
                x = a + (b - a) * q
                p = roof_ring(wall.dom(x, YR)[0], f, -IN - 0.012)
                line.append(p - np.array([0, 0.075 * 4 * q * (1 - q), 0]))
            tube(w, line, 0.0024, 4, S(0.06, 0.07, 0.06))
            for q in (0.10, 0.30, 0.50, 0.70, 0.90):
                i = int(q * 8)
                p = line[i] + (line[i + 1] - line[i]) * (q * 8 - i)
                rod(w, p, p - (0, 0.016, 0), 0.0060, 0.0068, 7, S(0.06, 0.07, 0.06))
                lathe(g.mat("izzo"), [(0.0, -0.046), (0.0075, -0.041), (0.0110, -0.030), (0.0070, -0.017), (0.0055, -0.014)], 8, (1, 1, 1), p, close=False)
    return [build("busz_korte", g, 60.0), build("busz_lampa", r, 60.0), build("busz_fuzer", w, 60.0)]


ALL = [belso, butor, textil, apro, lampa]
