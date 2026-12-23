"""What is in the caravan and what stands round it; built by caravan.py. Its space is that of
van_body.py: the floor at y = 0.52, the far wall at z = -1, the hatch side at z = 1.

  belso     the lining, the lino, window frames, sills, battens
  butor     the sofa's box, the cupboard under the hatch, the table, the chest, the kitchen, shelves
  textil    cushions, curtains, the rug, the blanket, grandad's coat and scarf
  apro      crockery, books, the notebook, the clock and all the rest; belso_uveg the glass
  kalyha    the little stove on its hearth; parazs the glow behind its door
"""
import math
import random

import numpy as np

import van_body as vb
from pics import picture
from shapes import S, TAU, Geo, board, box, build, fbm, lathe, lay, loft, mesh2d, mix, mul, rod, rot, rrect, screw, smooth, spline, tube, turned, unit, worn
from shed import beam, broom, iron, radio, slab, steel, straw_hat, wood_tone
from soft import cushion, curtain, drape, on_hook, pillow, rag_rug, rail, yarn_snail
from things import BRASS, FACE_Z, book, cab_door, flowerpot, jar, kettle, ladle, magnifier, moka, mug, notebook, painted_flower, painted_snail, pan, pencil, placed, planks, plate, plush, ry, shell, tiles, trophy
from van_body import ALU, AXLE, B, BACK, CREAM, DADO, DOOR, FAR, FLOOR, FRONT, HATCH, HW, IN_END, IN_Z, L, MINT, RUST, STRIPE, TEAL, TOP, VENT, WINDOWS, YARD, strip

INSIDE = ("belso", "butor", "textil", "apro", "belso_uveg", "kalyha", "parazs")
PINE = S(0.70, 0.50, 0.30)
OAK = S(0.60, 0.42, 0.25)
WALNUT = S(0.40, 0.255, 0.155)
INNER = S(0.87, 0.84, 0.745)
SAGE = S(0.42, 0.60, 0.535)
LINEN = S(0.90, 0.87, 0.78)
RED = S(0.63, 0.20, 0.13)
MUSTARD = S(0.80, 0.58, 0.19)
NAVY = S(0.15, 0.25, 0.36)
MOSS = S(0.36, 0.45, 0.24)
SOFT_F = 0.10


def tone(base, amt=0.10):
    def make(seed):
        r = random.Random(int(seed * 977) & 0xffff)
        k = 0.90 + 0.20 * r.random()
        return lambda q, x, p: mul(base, k * (1 + amt * fbm((x * 0.6, q * 3.0, seed), 2.0, seed)))
    return make


# ------------------------------------------------------------------ the lining

def clip_y(poly, y0, y1):
    """A convex outline cut to y0..y1."""
    for lim, sgn in ((y0, 1), (y1, -1)):
        out = []
        for a, b in zip(poly, poly[1:] + poly[:1]):
            da, db = (a[1] - lim) * sgn, (b[1] - lim) * sgn
            if da >= 0:
                out.append(a)
            if da * db < 0:
                t = da / (da - db)
                out.append((a[0] + (b[0] - a[0]) * t, lim))
        poly = out
    return poly


def boarded(g, poly, holes, axis, lo, hi, fn, col, out, pitch=0.098, groove=0.0045, across=0.13, seed=0):
    """A wall of tongued boards cut to an outline: the boards run along the other coordinate than
    axis (0: side by side along x, 1: along y). fn(x, y, off) puts a point into the room, off into
    the wall; col(p, board number, 0..1 down in the groove)."""
    n = int(round((hi - lo) / pitch))
    d = (hi - lo) / n
    P = np.asarray(poly, float)
    a0, a1 = P[:, 1 - axis].min(), P[:, 1 - axis].max()
    ts = np.linspace(a0, a1, max(3, int((a1 - a0) / across) + 1))
    lines = []
    for i in range(1, n):
        for q in (-groove, 0.0, groove):
            c = lo + d * i + q
            lines.append([(c, t) if axis == 0 else (t, c) for t in ts])
    m = mesh2d(poly, holes, (), lines)
    rnd = random.Random(seed)
    sh = [(rnd.random() * 3, rnd.random() * 3) for _ in range(n + 1)]
    lift = [rnd.uniform(-0.0012, 0.0012) for _ in range(n + 1)]

    def deep(c):
        k = (c - lo) / d
        return (1.0 - min(1.0, abs(k - round(k)) * d / groove)) if 0 < round(k) < n else 0.0

    def place(x, y):
        c = (x, y)[axis]
        i = min(n - 1, max(0, int((c - lo) / d)))
        return fn(x, y, 0.0045 * deep(c) + lift[i])

    def shade(p, x, y):
        c = (x, y)[axis]
        return col(p, min(n - 1, max(0, int((c - lo) / d))), deep(c))

    def uv(x, y, cx, cy):
        i = min(n - 1, max(0, int(((cx, cy)[axis] - lo) / d)))
        return (((x, y)[1 - axis]) + sh[i][0], (x, y)[axis] + sh[i][1])
    f0 = len(g.f)
    lay(g, m, place, shade, uv)
    g.turn(f0, out)


def belso():
    g = Geo()
    inner = [vb.outline(s, -IN_END) for s in np.linspace(0, vb.LEN, 150)]
    rnd = random.Random(8)
    k1 = [rnd.uniform(0.90, 1.08) for _ in range(90)]
    k2 = [rnd.uniform(0.955, 1.035) for _ in range(90)]

    def pine(p, i, dp):
        c = mul(PINE, k1[i] * (1 + 0.10 * fbm((p[0] * 3, p[1] * 0.7, p[2] * 3), 2, i)))
        return mix(c, S(0.20, 0.12, 0.07), 0.45 * min(1.0, dp * 3) + 0.40 * dp)

    def cream(p, i, dp):
        c = mul(INNER, k2[i] * (1 + 0.025 * fbm(p, 1.5, 4)))
        smoke = math.exp(-((p[0] - 0.2) / 0.5) ** 2) * smooth(1.7, 2.4, p[1]) * (1 if p[2] < 0 else 0.3)
        c = mix(c, S(0.56, 0.47, 0.33), 0.30 * smoke * (0.7 + 0.5 * fbm(p, 4, 2)))
        return worn(mix(c, S(0.40, 0.36, 0.28), 0.45 * min(1.0, dp * 3) + 0.35 * dp), 0.16 * smooth(0.25, 0.6, fbm(p, 1.7, 14)) * smooth(1.5, 1.1, p[1]))
    for wall, z in ((FAR, -IN_Z), (YARD, IN_Z)):
        holes = [wall.cut(vb.window_loop(w)) for w in WINDOWS if w[0] is wall]
        if wall is YARD:
            holes = [vb.hatch_loop(), vb.door_loop()]
        fn = lambda x, y, off, z=z: (x, vb.crown(x, y), z + math.copysign(off, z))
        g.mat("beam")
        boarded(g, clip_y(inner, FLOOR - 0.005, DADO), holes, 0, -2.42, 2.42, fn, pine, (0, 0, -z), seed=int(z) + 3)
        g.mat("deszka")
        boarded(g, clip_y(inner, DADO, 3.0), holes, 0, -2.42, 2.42, fn, cream, (0, 0, -z), seed=int(z) + 7)
    # the ends and the ceiling: boards running up the back wall, along under the roof and down the front
    sb, sf = vb.S_BACK, vb.S_FRONT
    up = lambda s, z, off: strip(s, z, -IN_END + off)
    room = np.array([0.0, 1.45, 0.0])
    s_roof = float(vb.SS[np.argmin(np.abs(vb.PP[:, 0] - VENT[0]) + (vb.PP[:, 1] < TOP - 0.01) * 9)])
    vent = rrect(s_roof, 0, VENT[1], VENT[1], 0.05, 5)
    for a, b, mat, col in ((sb + FLOOR - 0.005, sb + DADO, "beam", pine), (sb + DADO, sf - DADO, "deszka", cream), (sf - DADO, sf - FLOOR + 0.005, "beam", pine)):
        g.mat(mat)
        q = np.linspace(a, b, max(4, int((b - a) / 0.06)))
        poly = [(s, -IN_Z) for s in q] + [(s, IN_Z) for s in q[::-1]]
        holes = [w[0].cut(vb.window_loop(w)) for w in WINDOWS if w[0] in (FRONT, BACK)] + [vent] if mat == "deszka" else []
        boarded(g, poly, holes, 1, -IN_Z, IN_Z, up, col, lambda m: room - m, pitch=0.1, across=0.075, seed=len(g.f) % 97)
    # --- the lino, trodden dull down the middle
    g.mat("lino")
    m = mesh2d([(-2.42, -1.015), (2.42, -1.015), (2.42, 1.012), (DOOR[1], 1.012), (DOOR[1], 1.034), (DOOR[0], 1.034), (DOOR[0], 1.012), (-2.42, 1.012)], [], np.stack(np.meshgrid(np.arange(-2.3, 2.4, 0.10), np.arange(-0.95, 1.05, 0.10)), -1).reshape(-1, 2))
    f0 = len(g.f)
    lay(g, m, lambda x, z: (x, FLOOR, z), lambda p, x, z: mul((1, 1, 1), (0.96 - 0.16 * math.exp(-((z - 0.05) / 0.42) ** 2) * (0.6 + 0.6 * fbm(p, 2.2, 3))) * (0.90 + 0.12 * fbm(p, 5, 6))))
    g.turn(f0, (0, 1, 0))
    # --- mouldings
    g.mat("wood")
    wal = lambda i, j, p: mul(WALNUT, 1 + 0.12 * fbm(p, 8, 5))
    walb = lambda q, x, p: mul(WALNUT, 1 + 0.12 * fbm(p, 8, 5))
    for z, spans in ((-IN_Z, ((-2.40, 2.40),)), (IN_Z, ((-2.40, DOOR[0] - 0.05), (DOOR[1] + 0.05, 2.40)))):
        n = -math.copysign(1, z)
        for x0, x1 in spans:
            board(g, (x0, DADO, z + n * 0.009), (x1, DADO, z + n * 0.009), 0.046, 0.018, (0, 1, 0), walb, 0.004, 10, seed=z + x0)
            tube(g, [(x0, DADO + 0.026, z + n * 0.010), (x1, DADO + 0.026, z + n * 0.010)], 0.009, 8, wal, ry=0.005, up=(0, 1, 0))
            board(g, (x0, FLOOR + 0.036, z + n * 0.007), (x1, FLOOR + 0.036, z + n * 0.007), 0.072, 0.014, (0, 1, 0), walb, 0.004, 10, seed=z + x0 + 1)
    for sx, s in ((1, sb + DADO), (-1, sf - DADO)):
        for zq in ((-0.99, 0.99),):
            x = sx * (L - IN_END - 0.009)
            board(g, (x, DADO, -0.99), (x, DADO, 0.99), 0.046, 0.018, (0, 1, 0), walb, 0.004, 6, seed=sx)
            board(g, (x + sx * 0.002, FLOOR + 0.036, -0.99), (x + sx * 0.002, FLOOR + 0.036, 0.99), 0.072, 0.014, (0, 1, 0), walb, 0.004, 6, seed=sx + 4)
    s_in = np.linspace(sb + FLOOR + 0.01, sf - FLOOR - 0.01, 120)
    for z in (-IN_Z, IN_Z):               # where the walls meet the bent boards
        P = [strip(s, z - math.copysign(0.003, z), -IN_END - 0.003) for s in s_in]
        tube(g, P, 0.0115, 6, wal, caps="flat")
    # bent battens over the ceiling and down to the dado at both sides
    for x in (-1.72, 1.40):
        s = float(vb.SS[np.argmin(np.abs(vb.PP[:, 0] - x) + (vb.PP[:, 1] < TOP - 0.01) * 9)])
        board(g, strip(s, -0.985, -IN_END - 0.007), strip(s, 0.985, -IN_END - 0.007), 0.044, 0.014, (1, 0, 0), walb, 0.004, 8, seed=x)
        for z in (-0.6, 0.0, 0.6):
            screw(g, strip(s, z, -IN_END - 0.0145), (0, -1, 0), 0.0045, mul(BRASS, 0.8))
    # --- frames round the windows, with sills; round the hatch and the door
    for w in WINDOWS:
        wall, a, b, ww, hh = w
        o = -0.050 if wall is FAR else -IN_END
        loop = vb.window_loop(w, 0.014)
        P = np.array([wall.at(x, y, o - 0.007) for x, y in loop])
        U = [-wall.out(x, y) for x, y in loop]
        tube(g, P, 0.0225, 8, wal, closed=True, ry=0.0085, up=lambda i: U[i], square=0.55)
        c0, c1 = wall.at(a - ww / 2 - 0.055, b - hh / 2 - 0.038, o - 0.040), wall.at(a + ww / 2 + 0.055, b - hh / 2 - 0.038, o - 0.040)
        nn = -wall.out(a, b - hh / 2)
        board(g, c0, c1, 0.090, 0.020, nn, walb, 0.005, 5, seed=a + b)
        tube(g, [c0 + nn * -0.030 - np.array([0, 0.018, 0]), c1 + nn * -0.030 - np.array([0, 0.018, 0])], 0.010, 8, wal)
    for loop in (vb.hatch_loop(0.014), vb.door_loop(0.016)):
        P = np.array([(x, vb.crown(x, y), IN_Z - 0.007) for x, y in loop])
        tube(g, P, 0.0240, 8, wal, closed=True, ry=0.0085, up=(0, 0, -1), square=0.55)
    g.mat("alu")
    board(g, (DOOR[0] + 0.02, DOOR[2] - 0.004, 1.025), (DOOR[1] - 0.02, DOOR[2] - 0.004, 1.025), 0.085, 0.006, (0, 0, 1), lambda q, x, p: mul(ALU, 0.9 + 0.1 * fbm(p, 20, 1)), 0.002, 4)
    for i in range(5):
        board(g, (DOOR[0] + 0.03, DOOR[2], 0.995 + i * 0.015), (DOOR[1] - 0.03, DOOR[2], 0.995 + i * 0.015), 0.005, 0.004, (0, 0, 1), mul(ALU, 0.8), 0.001, 2)
    # --- the shaft of the roof window and its frame
    f0 = len(g.f)
    g.mat("painted")
    mid = strip(s_roof, 0, -IN_END / 2)
    loft(g, [[strip(s, z, -IN_END - 0.004) for s, z in vent], [strip(s, z, 0.03) for s, z in vent]], INNER)
    g.turn(f0, lambda m: mid - m)
    g.mat("wood")
    big = rrect(s_roof, 0, VENT[1] + 0.03, VENT[1] + 0.03, 0.06, 6)
    tube(g, [strip(s, z, -IN_END - 0.007) for s, z in big], 0.024, 8, wal, closed=True, ry=0.0085, up=(0, 1, 0), square=0.55)
    return [build("belso", g, 40.0)]


# ------------------------------------------------------------------ furniture

SOFA = (-2.39, -1.80, -0.985, 0.505)            # x from, to, z from, to
CUP = (-2.39, 1.25, 0.52)                       # the cupboard under the hatch: x from, to, its front
COUNTER = 1.32
KIT = (1.50, 2.385, -0.42)                      # the kitchen: x from, to, its front
WORK = 1.395
TABLE = (-1.72, -1.05, -0.985, -0.42, 1.26)
CHEST = (0.735, 1.42, -0.985, -0.60, 0.875)
HEARTH = (-0.24, 0.64, -0.995, -0.545, 0.675)
STOVE = (0.20, -0.765)
SHELF1 = (-1.77, -0.58, 2.125)
SHELF2 = (0.50, 1.44, 2.125)


def bracket(g, x, y, z, reach, drop, col):
    """A turned-up iron shelf bracket on the far wall."""
    g.mat("black")
    tube(g, [(x, y - 0.004, z + 0.004), (x, y - 0.004, z + reach)], 0.008, 6, col, ry=0.0028, up=(0, 1, 0), square=0.8, caps="flat")
    tube(g, [(x, y, z + 0.004), (x, y - drop, z + 0.004)], 0.008, 6, col, ry=0.0028, up=(0, 0, 1), square=0.8, caps="flat")
    P = [(x, y - drop * 0.90, z + 0.008), (x, y - drop * 0.62, z + reach * 0.14), (x, y - drop * 0.34, z + reach * 0.40), (x, y - drop * 0.30, z + reach * 0.62), (x, y - drop * 0.12, z + reach * 0.80), (x, y - 0.008, z + reach * 0.86)]
    tube(g, spline(P, 20), 0.0050, 6, col, ry=0.0036, up=(1, 0, 0))


def butor():
    g = Geo()
    # --- the sofa's box: drawers in front, boards behind
    x0, x1, z0, z1 = SOFA
    h = FLOOR + 0.335
    g.mat("wood")
    beam(g, (x1 - 0.022, h - 0.028, z0), (x1 - 0.022, h - 0.028, z1), 0.056, 0.040, (0, 1, 0), 1.2, OAK, 6)
    beam(g, (x1 - 0.060, FLOOR + 0.030, z0), (x1 - 0.060, FLOOR + 0.030, z1), 0.060, 0.030, (0, 1, 0), 1.6, mul(WALNUT, 0.7), 6)
    box(g, ((x0 + x1) / 2 - 0.03, h - 0.008, (z0 + z1) / 2), (x1 - x0 - 0.05, 0.014, z1 - z0), 0.002, None, mul(OAK, 0.8))
    for z in (z0 + 0.02, (z0 + z1) / 2, z1 - 0.02):
        beam(g, (x1 - 0.024, FLOOR + 0.02, z), (x1 - 0.024, h - 0.05, z), 0.040, 0.036, (0, 0, 1), z, OAK, 2)
    R = rot((0, 1, 0), math.pi / 2)
    for i in (0, 1):
        w = (z1 - z0) / 2 - 0.054
        cab_door(g, w, 0.195, SAGE, (x1 - 0.018, FLOOR + 0.165, z0 + (z1 - z0) * (i + 0.5) / 2), R, None, 11 + i, 0.022, 0.042)
        s0 = len(g.v)
        g.mat("steel")
        for q in (-0.10, 0.10):
            lathe(g, [(0.0, 0.0), (0.013, 0.0), (0.013, 0.002), (0.0, 0.004)], 14, BRASS, (q, 0, 0.011), FACE_Z, close=False)
        tube(g, spline([(-0.10, 0, 0.014), (-0.094, -0.018, 0.022), (-0.05, -0.026, 0.026), (0.05, -0.026, 0.026), (0.094, -0.018, 0.022), (0.10, 0, 0.014)], 22), 0.0042, 7, BRASS)
        g.move(R, (x1 - 0.018, FLOOR + 0.165, z0 + (z1 - z0) * (i + 0.5) / 2), s0)
    # its end against the cupboard is the cupboard's own side
    # --- the cupboard under the hatch and the counter on it
    cx0, cx1, cz = CUP
    g.mat("deszka")
    box(g, ((SOFA[1] + cx1) / 2, (FLOOR + 0.07 + 1.272) / 2, cz + 0.035 + 0.22), (cx1 - SOFA[1], 1.272 - FLOOR - 0.07, 0.44), 0.003, None, lambda l, p: mul(INNER, 0.92))
    box(g, ((cx0 + SOFA[1]) / 2, (FLOOR + 1.272) / 2, cz + 0.035 + 0.22), (SOFA[1] - cx0, 1.272 - FLOOR, 0.44), 0.003, None, lambda l, p: mul(INNER, 0.95))
    g.mat("wood")
    box(g, ((SOFA[1] + cx1) / 2, FLOOR + 0.035, cz + 0.08), (cx1 - SOFA[1], 0.07, 0.03), 0.002, None, mul(WALNUT, 0.55))
    n = 5
    W = (cx1 - SOFA[1] - 0.04) / n
    for i in range(n + 1):
        x = SOFA[1] + 0.02 + W * i
        beam(g, (x, FLOOR + 0.07, cz + 0.026), (x, 1.272, cz + 0.026), 0.046, 0.022, (1, 0, 0), i + 0.3, OAK, 3)
    for y in (FLOOR + 0.092, 1.250):
        beam(g, (SOFA[1], y, cz + 0.027), (cx1, y, cz + 0.027), 0.044, 0.020, (0, 1, 0), y, OAK, 10)
    # its end by the door is panelled like the doors in its front
    cab_door(g, 0.452, 1.272 - FLOOR - 0.072, SAGE, (cx1 + 0.0065, (FLOOR + 0.07 + 1.272) / 2, cz + 0.035 + 0.222), rot((0, 1, 0), math.pi / 2), None, 31, 0.013, 0.058)
    M = rot((0, 1, 0), math.pi)
    dh = 1.250 - (FLOOR + 0.092) - 0.052
    for i in range(n):
        x = SOFA[1] + 0.02 + W * (i + 0.5)
        kn = -1 if i % 2 else 1
        if i == 2:                        # this one has a curtain (see textil)
            continue
        else:
            cab_door(g, W - 0.054, dh, SAGE, (x, (FLOOR + 0.092 + 1.250) / 2, cz + 0.014), M, (kn * (W / 2 - 0.070), dh / 2 - 0.085), 21 + i)
    planks(g, cx0, cx1 + 0.02, cz - 0.030, 1.055, COUNTER, 0.046, 4, tone(OAK), "wood", 0.006, seed=3.0, cuts=18)
    # --- the table by the window: its top hangs on the wall and stands on one turned leg
    tx0, tx1, tz0, tz1, ty = TABLE
    planks(g, tx0, tx1, tz0, tz1, ty, 0.032, 4, tone(PINE, 0.12), "wood", 0.006, "x", 5, 9.0)
    g.mat("wood")
    beam(g, (tx0 + 0.04, ty - 0.055, tz1 - 0.05), (tx1 - 0.04, ty - 0.055, tz1 - 0.05), 0.045, 0.022, (0, 1, 0), 4.4, OAK, 3)
    beam(g, (tx0 + 0.02, ty - 0.055, tz0 + 0.012), (tx1 - 0.02, ty - 0.055, tz0 + 0.012), 0.050, 0.024, (0, 1, 0), 4.8, OAK, 3)
    for x in (tx0 + 0.05, tx1 - 0.05):
        beam(g, (x, ty - 0.055, tz0 + 0.02), (x, ty - 0.055, tz1 - 0.04), 0.045, 0.020, (0, 1, 0), x, OAK, 3)
    lx, lz = (tx0 + tx1) / 2, tz1 - 0.075
    turned(g, (lx, FLOOR + 0.012, lz), (lx, ty - 0.032, lz), [(0, 0.024), (0.02, 0.030), (0.06, 0.022), (0.09, 0.034), (0.13, 0.036), (0.17, 0.022), (0.21, 0.020), (0.45, 0.031), (0.72, 0.024), (0.76, 0.034), (0.80, 0.036), (0.84, 0.024), (0.88, 0.033), (1, 0.033)], 20, lambda t, k, p: mul(OAK, 1 + 0.1 * fbm(p, 14, 2)))
    for a in (0.5, 0.5 + TAU / 3, 0.5 + 2 * TAU / 3):
        d = np.array([math.cos(a), 0, math.sin(a)])
        tube(g, spline([np.array([lx, FLOOR + 0.095, lz]) + d * 0.022, np.array([lx, FLOOR + 0.080, lz]) + d * 0.075, np.array([lx, FLOOR + 0.030, lz]) + d * 0.130, np.array([lx, FLOOR + 0.014, lz]) + d * 0.175], 14), np.linspace(0.017, 0.013, 14), 8, OAK, ry=np.linspace(0.022, 0.013, 14), up=(0, 1, 0))
    # --- the chest under the second window
    a0, a1, b0, b1, cy = CHEST
    g.mat("wood")
    cw = a1 - a0
    for i in range(3):
        y = FLOOR + 0.035 + 0.098 * (i + 0.5)
        beam(g, (a0, y, b1 - 0.012), (a1, y, b1 - 0.012), 0.096, 0.022, (0, 1, 0), 50 + i, PINE, 4)
        for x in (a0 + 0.011, a1 - 0.011):
            beam(g, (x, y, b0), (x, y, b1 - 0.024), 0.096, 0.022, (0, 1, 0), 55 + i + x, PINE, 3)
    planks(g, a0 - 0.014, a1 + 0.014, b0, b1 + 0.018, cy - 0.008, 0.024, 3, tone(PINE, 0.12), "wood", 0.005, "x", 5, 19.0)
    for x in (a0 + 0.04, a1 - 0.04):
        for z in (b0 + 0.04, b1 - 0.045):
            turned(g, (x, FLOOR, z), (x, FLOOR + 0.036, z), [(0, 0.017), (0.5, 0.025), (1, 0.021)], 14, WALNUT)
    g.mat("iron")
    for x in (a0 + 0.10, a1 - 0.10):      # iron bands and a hasp
        box(g, (x, FLOOR + 0.18, b1 + 0.0005), (0.030, 0.275, 0.004), 0.001, None, lambda l, p: iron(p, 3))
        box(g, (x, cy - 0.006, (b0 + b1) / 2 + 0.01), (0.030, 0.0035, b1 - b0 + 0.020), 0.001, None, lambda l, p: iron(p, 4))
        for y in (FLOOR + 0.07, FLOOR + 0.18, FLOOR + 0.29):
            screw(g, (x, y, b1 + 0.002), (0, 0, 1), 0.0062, iron((x, y, 0), 5))
    mx = (a0 + a1) / 2
    box(g, (mx, FLOOR + 0.285, b1 + 0.003), (0.052, 0.075, 0.006), 0.0015, None, lambda l, p: iron(p, 6))
    tube(g, [(mx + math.cos(t) * 0.013, FLOOR + 0.262 + math.sin(t) * 0.013, b1 + 0.016) for t in np.linspace(0, TAU, 16, endpoint=False)], 0.0036, 6, iron((0, 0, 0), 7), closed=True)
    # --- the kitchen
    kx0, kx1, kz = KIT
    g.mat("deszka")
    ky = WORK - 0.150                     # below the basin
    box(g, ((kx0 + kx1) / 2, (FLOOR + 0.07 + ky) / 2, (kz - 0.030 - 0.99) / 2), (kx1 - kx0, ky - FLOOR - 0.07, 0.99 + kz - 0.030), 0.003, None, lambda l, p: mul(INNER, 0.94))
    box(g, (kx0 + 0.010, (ky + WORK - 0.04) / 2, (kz - 0.030 - 0.99) / 2), (0.020, WORK - 0.04 - ky, 0.99 + kz - 0.030), 0.002, None, lambda l, p: mul(INNER, 0.94))
    cab_door(g, 0.99 + kz - 0.012, WORK - 0.046 - FLOOR - 0.075, SAGE, (kx0 - 0.004, (WORK - 0.046 + FLOOR + 0.075) / 2, (kz - 0.012 - 0.99) / 2), rot((0, 1, 0), -math.pi / 2), None, 77, 0.018, 0.060)
    g.mat("wood")
    box(g, ((kx0 + kx1) / 2, FLOOR + 0.035, kz - 0.07), (kx1 - kx0, 0.07, 0.03), 0.002, None, mul(WALNUT, 0.55))
    kw = (kx1 - kx0) / 2
    for i in range(3):
        x = kx0 + 0.022 + (kx1 - kx0 - 0.044) * i / 2
        beam(g, (x, FLOOR + 0.07, kz - 0.020), (x, WORK - 0.04, kz - 0.020), 0.044, 0.022, (1, 0, 0), 60 + i, OAK, 3)
    for y in (FLOOR + 0.092, WORK - 0.21, WORK - 0.060):
        beam(g, (kx0, y, kz - 0.021), (kx1, y, kz - 0.021), 0.040, 0.020, (0, 1, 0), 63 + y, OAK, 5)
    for i in (0, 1):
        x = kx0 + 0.022 + (kx1 - kx0 - 0.044) * (i + 0.5) / 2
        y0, y1 = FLOOR + 0.114, WORK - 0.232
        cab_door(g, kw - 0.070, y1 - y0, SAGE, (x, (y0 + y1) / 2, kz - 0.012), None, ((0.5 - i) * 2 * (kw / 2 - 0.085), (y1 - y0) / 2 - 0.075), 31 + i)
        cab_door(g, kw - 0.070, 0.104, SAGE, (x, WORK - 0.135, kz - 0.012), None, (0, 0), 41 + i, 0.020, 0.026, pull="cup")
    # the worktop with the sink let into it
    g.mat("wood")
    sx, sz = kx0 + 0.24, -0.675
    sink = rrect(sx, sz, 0.330, 0.300, 0.055, 5)
    edge = [(kx0 - 0.012, -0.99), (kx1, -0.99), (kx1, kz + 0.030), (kx0 - 0.012, kz + 0.030)]
    m = mesh2d(edge, [sink], np.stack(np.meshgrid(np.arange(kx0, kx1, 0.06), np.arange(-0.96, kz, 0.05)), -1).reshape(-1, 2))
    f0 = len(g.f)
    wt = lambda p, x, z: mul(OAK, (1.06 + 0.10 * fbm((x * 1.5, z * 14, 0), 1.5, 3)) * (0.75 if min(abs((z + 1.0) % 0.115), 0.115 - abs((z + 1.0) % 0.115)) < 0.002 else 1.0))
    lay(g, m, lambda x, z: (x, WORK, z), wt)
    g.turn(f0, (0, 1, 0))
    for a, b, o in (((kx0 - 0.012, kz + 0.030), (kx1, kz + 0.030), (0, 0, 1)), ((kx0 - 0.012, -0.99), (kx0 - 0.012, kz + 0.030), (-1, 0, 0))):
        f0 = len(g.f)
        q = [(a[0], WORK, a[1]), (b[0], WORK, b[1]), (b[0], WORK - 0.038, b[1]), (a[0], WORK - 0.038, a[1])]
        ids = [g.vert(p, mul(OAK, 0.95 if p[1] > WORK - 0.01 else 0.8)) for p in q]
        g.face(ids, [(p[0] + p[2], p[1]) for p in q])
        g.turn(f0, o)
        tube(g, [(a[0], WORK - 0.003, a[1]), (b[0], WORK - 0.003, b[1])], 0.0052, 8, mul(OAK, 1.1))
    f0 = len(g.f)
    q = [(kx0 - 0.012, WORK - 0.038, kz + 0.030), (kx1, WORK - 0.038, kz + 0.030), (kx1, WORK - 0.038, kz - 0.03), (kx0 - 0.012, WORK - 0.038, kz - 0.03)]
    g.face([g.vert(p, mul(OAK, 0.6)) for p in q], [(p[0], p[2]) for p in q])
    g.turn(f0, (0, -1, 0))
    # the enamel basin
    g.mat("glaze")
    wh, bl = S(0.88, 0.87, 0.82), S(0.13, 0.22, 0.40)
    rings = []
    for gr, y, r in ((0.016, 0.004, 0.066), (0.018, 0.008, 0.068), (0.012, 0.011, 0.064), (0.002, 0.009, 0.056), (-0.006, -0.004, 0.050), (-0.016, -0.080, 0.050), (-0.034, -0.112, 0.050), (-0.080, -0.118, 0.040), (-0.240, -0.122, 0.020)):
        rings.append([(x, WORK + y, z) for x, z in rrect(sx, sz, 0.330 + 2 * gr, 0.300 + 2 * gr, max(0.012, r), 5)])
    f0 = len(g.f)
    loft(g, rings, lambda p, i, k: worn(bl if i in (0, 1, 2) else mix(wh, S(0.62, 0.52, 0.38), 0.25 * smooth(0.0, 0.5, fbm(p, 14, 3)) if i > 5 else 0), 0.30 if i < 3 else 0.12), caps=(False, True))
    g.turn(f0, lambda m: np.array([sx, WORK + 0.06, sz]) - m)
    g.mat("steel")
    lathe(g, [(0.0, 0.0), (0.020, 0.0), (0.022, 0.003), (0.014, 0.003), (0.012, 0.001), (0.0, 0.001)], 18, S(0.70, 0.70, 0.70), (sx, WORK - 0.122, sz), close=False)
    # the tap
    rod(g, (sx, WORK, -0.905), (sx, WORK + 0.030, -0.905), 0.021, 0.016, 16, BRASS)
    tube(g, spline([(sx, WORK + 0.02, -0.905), (sx, WORK + 0.14, -0.905), (sx, WORK + 0.205, -0.885), (sx, WORK + 0.225, -0.835), (sx, WORK + 0.205, -0.785), (sx, WORK + 0.165, -0.772)], 26), 0.0092, 12, lambda i, j, p: mul(BRASS, 1 + 0.12 * fbm(p, 20, 1)))
    rod(g, (sx, WORK + 0.168, -0.772), (sx, WORK + 0.150, -0.772), 0.0120, None, 12, mul(BRASS, 0.95))
    for s in (-1, 1):
        rod(g, (sx, WORK + 0.050, -0.905), (sx + s * 0.052, WORK + 0.050, -0.905), 0.0072, None, 10, BRASS)
        for a in (0, math.pi / 2):
            d = np.array([0, math.cos(a), math.sin(a)]) * 0.021
            rod(g, np.array([sx + s * 0.056, WORK + 0.050, -0.905]) - d, np.array([sx + s * 0.056, WORK + 0.050, -0.905]) + d, 0.0046, None, 8, BRASS)
    # the hob: two gas rings on a black enamel tray
    hx, hz = kx1 - 0.235, -0.690
    g.mat("glaze")
    f0 = len(g.f)
    rings = [[(x, WORK + y, z) for x, z in rrect(hx, hz, w, d, r, 5)] for w, d, r, y in ((0.350, 0.470, 0.022, 0.0), (0.352, 0.472, 0.024, 0.014), (0.344, 0.464, 0.020, 0.018), (0.322, 0.442, 0.018, 0.012), (0.10, 0.16, 0.01, 0.0115))]
    loft(g, rings, lambda p, i, k: worn(S(0.075, 0.07, 0.07), 0.35 * smooth(0.1, 0.6, fbm(p, 14, 3))), caps=(False, True))
    g.turn(f0, lambda m: (m[0] - hx, 0.35, m[2] - hz) if m[1] < WORK + 0.0145 else (0, 1, 0))
    for z in (hz - 0.105, hz + 0.115):
        g.mat("iron")
        lathe(g, [(0.0, 0.0), (0.040, 0.0), (0.044, 0.006), (0.040, 0.014), (0.030, 0.016), (0.030, 0.021), (0.022, 0.024), (0.0, 0.0245)], 26, lambda t, k, p: S(0.30, 0.28, 0.26) if k < 5 else S(0.13, 0.12, 0.115), (hx, WORK + 0.012, z), close=False)
        for i in range(4):
            a = math.pi / 4 + i * math.pi / 2
            d = np.array([math.cos(a), 0, math.sin(a)])
            c = np.array([hx, WORK, z])
            tube(g, [c + d * 0.112 + (0, 0.014, 0), c + d * 0.108 + (0, 0.032, 0), c + d * 0.100 + (0, 0.037, 0), c + d * 0.030 + (0, 0.037, 0)], 0.0042, 6, S(0.10, 0.095, 0.09))
        tube(g, [(hx + math.cos(t) * 0.112, WORK + 0.018, z + math.sin(t) * 0.112) for t in np.linspace(0, TAU, 30, endpoint=False)], 0.0036, 6, S(0.10, 0.095, 0.09), closed=True)
    for i, x in enumerate((hx - 0.075, hx + 0.075)):
        g.mat("black")
        box(g, (x, WORK + 0.0125, hz + 0.212), (0.001, 0.001, 0.001), 0.0002, None, S(0.08, 0.08, 0.08))
        turned(g, (x, WORK - 0.020, kz + 0.031), (x, WORK - 0.020, kz + 0.050), [(0, 0.0165), (0.4, 0.0165), (0.5, 0.0140), (1, 0.0125)], 16, S(0.10, 0.095, 0.09))
        g.mat("painted")
        box(g, (x + 0.003 * i, WORK - 0.013, kz + 0.0505), (0.0028, 0.012, 0.001), 0.0003, rot((0, 0, 1), 0.3 * i), S(0.88, 0.85, 0.76))
    # tiles up to the wall cupboard
    deco = {(1, 2): painted_snail(S(0.42, 0.36, 0.22), RUST), (6, 1): painted_snail(S(0.42, 0.36, 0.22), S(0.20, 0.36, 0.42), -1), (3, 3): painted_flower(S(0.24, 0.40, 0.46), MUSTARD), (4, 0): painted_flower(RUST, MUSTARD), (0, 0): painted_flower(S(0.24, 0.40, 0.46), MUSTARD), (7, 3): painted_flower(RUST, MUSTARD)}
    tiles(g, kx0 + 0.01, kx1, WORK + 0.002, 1.905, 0.108, lambda u, v, o: (u, v, -IN_Z + o), S(0.86, 0.85, 0.77), 3, deco)
    tiles(g, -0.98, kz + 0.01, WORK + 0.002, 1.690, 0.108, lambda u, v, o: (L - IN_END - o, v, u), S(0.86, 0.85, 0.77), 5, {(2, 1): painted_flower(S(0.24, 0.40, 0.46), MUSTARD), (4, 0): painted_snail(S(0.42, 0.36, 0.22), RUST, -1)})
    # the cupboard over it, and open shelves where the roof comes down
    y0, y1, zf = 1.935, 2.325, -0.715
    ux0, ux1 = kx0 + 0.01, 2.09
    g.mat("deszka")
    box(g, ((ux0 + ux1) / 2, (y0 + y1) / 2, (zf - 0.02 - 0.99) / 2), (ux1 - ux0, y1 - y0, 0.99 + zf - 0.02), 0.004, None, lambda l, p: mul(INNER, 0.94))
    for i in (0, 1):
        w = (ux1 - ux0) / 2
        cab_door(g, w - 0.012, y1 - y0 - 0.014, SAGE, (ux0 + w * (i + 0.5), (y0 + y1) / 2, zf - 0.010), None, ((0.5 - i) * 2 * (w / 2 - 0.036), -(y1 - y0) / 2 + 0.06), 51 + i, 0.020, 0.046)
    g.mat("wood")
    beam(g, (ux0 - 0.012, y1 + 0.012, zf + 0.004), (ux1 + 0.006, y1 + 0.012, zf + 0.004), 0.030, 0.024, (0, 1, 0), 71, WALNUT, 4)
    planks(g, ux1, 2.37, -0.985, -0.80, y0 + 0.018, 0.018, 1, tone(OAK), "wood", 0.004, "x", 3, 33.0)
    # --- shelves on the far wall
    for (a, b, y), d in ((SHELF1, 0.190), (SHELF2, 0.170)):
        planks(g, a, b, -0.992, -0.992 + d, y, 0.024, 1, tone(OAK), "wood", 0.005, "x", 8, a + 40)
        for x in (a + 0.16, b - 0.16):
            bracket(g, x, y - 0.024, -0.992, d * 0.86, 0.105, S(0.085, 0.08, 0.075))
    # --- the coat rail by the door
    X = L - IN_END
    g.mat("wood")
    beam(g, (X - 0.012, 1.835, 0.500), (X - 0.012, 1.835, 0.965), 0.085, 0.022, (0, 1, 0), 81, WALNUT, 4)
    for z in (0.560, 0.735, 0.905):
        turned(g, (X - 0.02, 1.835, z), (X - 0.100, 1.856, z), [(0, 0.013), (0.12, 0.013), (0.18, 0.0085), (0.70, 0.0095), (0.80, 0.0155), (0.95, 0.0150), (1, 0.009)], 14, mul(OAK, 1.1))
    return [build("butor", g, 40.0)]


# ------------------------------------------------------------------ cloth

def textil():
    g = Geo()
    x0, x1, z0, z1 = SOFA
    y = FLOOR + 0.340
    D, W = x1 - x0 - 0.02, (z1 - z0) / 2
    pipe = S(0.84, 0.78, 0.62)
    brick = S(0.60, 0.235, 0.155)
    R = rot((0, 1, 0), math.pi / 2)
    for i in (0, 1):
        c = (x0 + D / 2 + 0.03, y + 0.052, z0 + W * (i + 0.5))
        cushion(g, W - 0.012, D + 0.02, 0.095, brick, pipe, c, R, 0.024, [(q, -0.02) for q in (-0.18, 0.18)], 3 + i, sit=((0.05 if i else -0.08, 0.10, 0.012),))
        back = rot((0, 0, 1), -math.pi / 2 + 0.16) @ R
        cushion(g, W - 0.014, 0.40, 0.088, mul(brick, 0.96), pipe, (x0 + 0.105, y + 0.285, z0 + W * (i + 0.5)), back, 0.022, [(q, 0.02) for q in (-0.20, 0.0, 0.20)], 7 + i)
    # pillows: a yarn snail, stripes, a checked one
    lean = lambda a, b, c: rot((0, 1, 0), math.pi / 2 + a) @ rot((1, 0, 0), -b) @ rot((0, 0, 1), c)
    pillow(g, 0.40, 0.38, 0.150, LINEN, MUSTARD, (x0 + 0.275, y + 0.270, -0.70), lean(-0.28, 0.36, 0.06), 2, pattern=None, front=yarn_snail(RUST, MOSS, 1.05), tassel=MUSTARD)
    pillow(g, 0.36, 0.34, 0.140, NAVY, LINEN, (x0 + 0.290, y + 0.255, -0.31), lean(0.22, 0.40, -0.05), 5, n=34, pattern=lambda u, v: LINEN if 0.36 < abs(u) < 0.60 else (MUSTARD if abs(u) < 0.10 else NAVY))
    # the blanket over the end by the cupboard, its fringe over the front
    drape(g, [(x0 + 0.235, y + 0.420), (x0 + 0.245, y + 0.180), (x0 + 0.300, y + 0.132), (x0 + 0.480, y + 0.137), (x1 + 0.010, y + 0.118), (x1 + 0.052, y + 0.040), (x1 + 0.046, y - 0.120)], 0.36, S(0.40, 0.50, 0.40), (0, 0, 0.275), None, 0.011,
          [(a, a + 0.028, LINEN) for a in (0.70, 0.78, 0.86)] + [(a, a + 0.020, RED) for a in (0.745, 0.825)] + [(0.06, 0.10, LINEN)], 2.0, ends=(False, True))
    # --- the rug
    rag_rug(g, 2.15, 0.70, (RED, S(0.83, 0.74, 0.52), NAVY, S(0.42, 0.50, 0.36), MUSTARD, S(0.55, 0.36, 0.30)), (-0.42, FLOOR + 0.001, 0.045), 0.015, 4)
    # and a little one by the door, where the slippers wait
    rag_rug(g, 0.46, 0.31, (S(0.83, 0.74, 0.52), NAVY, RUST, S(0.42, 0.50, 0.36)), (L - IN_END - 0.190, FLOOR + 0.001, 0.715), math.pi / 2 + 0.03, 9, tail=0.030)
    # --- curtains on brass rails
    trim = [(0.80, 0.815, RUST), (0.835, 0.885, RUST), (0.905, 0.92, RUST), (0.0, 0.035, LINEN)]
    for wx, ww in ((-1.20, 1.08), (1.00, 0.80)):
        a, b = wx - ww / 2 - 0.10, wx + ww / 2 + 0.10
        rings = []
        for lo, hi, side in ((a + 0.03, a + 0.03 + ww * 0.29, -1), (b - 0.03 - ww * 0.29, b - 0.03, 1)):
            curtain(g, lo, hi, 2.012, 1.449, -0.945, LINEN, trim, 0.60, wx + side, None, 0.014, side)
            rings += [(q - a) / (b - a) for q in np.linspace(lo + 0.02, hi - 0.02, 6)]
        rail(g, (a, 2.022, -0.945), (b, 2.022, -0.945), rings=rings)
        for q in (a + 0.045, b - 0.045):
            rod(g, (q, 2.022, -0.995), (q, 2.022, -0.945), 0.0048, None, 8, BRASS)
    for sx, ww, top, low in ((-1, 1.28, 1.898, 1.370), (1, 0.90, 1.925, 1.450)):
        X = sx * (L - IN_END - 0.052)
        T = rot((0, 1, 0), -sx * math.pi / 2)
        s0 = len(g.v)
        half = ww / 2 + 0.09
        rings = []
        for lo, hi, side in ((-half + 0.03, -half + 0.03 + ww * 0.23, -1), (half - 0.03 - ww * 0.23, half - 0.03, 1)):
            curtain(g, lo, hi, top - 0.010, low, 0.0, LINEN, trim, 0.60, sx * 3 + side, None, 0.013, side)
            rings += [(q + half) / (2 * half) for q in np.linspace(lo + 0.02, hi - 0.02, 6)]
        rail(g, (-half, top, 0), (half, top, 0), rings=rings)
        for q in (-half + 0.045, half - 0.045):
            rod(g, (q, top, -0.05), (q, top, 0), 0.0048, None, 8, BRASS)
        g.move(T, (X, 0, 0), s0)
    # the cupboard's middle bay has a flowered curtain on a wire instead of a door
    W5 = (CUP[1] - SOFA[1] - 0.04) / 5
    bx = SOFA[1] + 0.02 + W5 * 2.5
    curtain(g, bx - W5 / 2 + 0.024, bx + W5 / 2 - 0.024, 1.212, FLOOR + 0.118, CUP[2] + 0.008, S(0.66, 0.28, 0.20), [(0.0, 0.05, S(0.88, 0.80, 0.62)), (0.90, 0.93, S(0.88, 0.80, 0.62)), (0.95, 0.965, S(0.88, 0.80, 0.62))], None, 5.0, 11, 0.012)
    rail(g, (bx - W5 / 2 + 0.018, 1.216, CUP[2] + 0.008), (bx + W5 / 2 - 0.018, 1.216, CUP[2] + 0.008), 0.0035)
    # --- what hangs by the door: grandad's loden coat and a long scarf
    X = L - IN_END
    T = rot((0, 1, 0), -math.pi / 2)
    s0 = len(g.v)
    on_hook(g, 0.86, 0.200, 0.075, S(0.21, 0.29, 0.19), 1.3, "filc", collar=S(0.15, 0.21, 0.14), buttons=S(0.62, 0.48, 0.30))
    g.move(T, (X - 0.030, 1.842, 0.690), s0)
    s0 = len(g.v)
    st = (NAVY, MUSTARD)
    for sx, Lq in ((-0.024, 0.66), (0.030, 0.52)):
        drape(g, [(0.070, 0.004), (0.085, -0.10), (0.080, -Lq * 0.6), (0.084, -Lq)], 0.105, NAVY, (0, 0, sx), None, 0.012, [(a, a + 0.024, MUSTARD) for a in (0.62, 0.68, 0.80, 0.86)] + [(0.74, 0.755, LINEN)], 4 + sx * 9, ends=(False, True), L=0.06, wave=0.004)
    g.mat("gyapju")
    tube(g, spline([(0.072, -0.010, -0.055), (0.090, 0.006, -0.020), (0.092, 0.012, 0.010), (0.080, -0.004, 0.060)], 12), 0.030, 10, lambda i, j, p: NAVY, ry=0.017)
    g.move(rot((0, 1, 0), math.pi), (X - 0.0, 1.838, 0.905), s0)
    # a cushion on the chest, a tea towel over the kitchen's front
    a0, a1, b0, b1, cy = CHEST
    cushion(g, a1 - a0 - 0.03, b1 - b0 - 0.02, 0.058, S(0.72, 0.53, 0.19), LINEN, ((a0 + a1) / 2, cy + 0.030, (b0 + b1) / 2), None, 0.016, [(-0.17, 0.0), (0.17, 0.0)], 12)
    drape(g, [(0.0, -0.16), (0.004, -0.02), (0.012, 0.004), (0.020, -0.02), (0.026, -0.20), (0.028, -0.30)], 0.20, LINEN, (KIT[0] + 0.24, WORK - 0.070, KIT[2] + 0.012), rot((0, 1, 0), -math.pi / 2), 0.004, [(a, a + 0.018, NAVY) for a in (0.80, 0.84, 0.90, 0.30)], 8.0, "vaszon", (False, False), wave=0.003)
    return [build("textil", g, 60.0)]


# ------------------------------------------------------------------ the stove

def kalyha():
    g = Geo()
    a0, a1, b0, b1, hy = HEARTH
    # the hearth over the wheel's well: brick sides, quarry tiles on top
    g.mat("deszka")
    box(g, ((a0 + a1) / 2, (FLOOR + hy) / 2 - 0.012, (b0 + b1) / 2), (a1 - a0 - 0.02, hy - FLOOR - 0.024, b1 - b0 - 0.02), 0.002, None, S(0.55, 0.50, 0.42))
    rnd = random.Random(4)
    g.mat("clay")
    brk = S(0.60, 0.31, 0.21)
    for row in range(2):
        y = FLOOR + 0.012 + 0.066 * row + 0.030
        n = 5
        w = (a1 - a0) / n
        for i in range(n + 1):
            x = a0 + w * (i + (0.0 if row else 0.5)) - w * 0.0
            xa, xb = max(a0, x - w / 2 + 0.004), min(a1, x + w / 2 - 0.004)
            if xb - xa > 0.03:
                box(g, ((xa + xb) / 2, y, b1 - 0.006), (xb - xa, 0.058, 0.030), 0.003, rot((0, 1, 0), rnd.uniform(-0.01, 0.01)), lambda l, p, k=rnd.uniform(0.80, 1.12): mul(brk, k * (1 + 0.12 * fbm(p, 20, 2))))
        for sx, x in ((-1, a0 + 0.006), (1, a1 - 0.006)):
            for i in range(3):
                z0 = b0 + (b1 - b0 - 0.02) * i / 3
                box(g, (x, y, z0 + 0.072), (0.030, 0.058, 0.138), 0.003, None, lambda l, p, k=rnd.uniform(0.80, 1.12): mul(brk, k * (1 + 0.12 * fbm(p, 20, 3))))
    tiles(g, a0 - 0.012, a1 + 0.012, b0, b1 + 0.014, 0.150, lambda u, v, o: (u, hy - 0.010 + o, v), S(0.56, 0.27, 0.17), 9, mat="clay", t=0.013)
    # a copper-coloured shield on the wall behind it
    X, Z = STOVE
    g.mat("steel")
    cop = lambda l, p: mix(mul(S(0.46, 0.465, 0.455), 1 + 0.16 * fbm(p, 6, 4)), S(0.10, 0.095, 0.09), 0.75 * math.exp(-((p[0] - X) / 0.20) ** 2) * smooth(hy + 0.35, hy + 0.66, p[1]))
    box(g, (X, hy + 0.36, -0.982), (0.60, 0.72, 0.004), 0.0015, None, cop)
    for sx in (-1, 1):
        for y in (hy + 0.03, hy + 0.36, hy + 0.69):
            screw(g, (X + sx * 0.275, y, -0.980), (0, 0, 1), 0.0070, S(0.34, 0.34, 0.33))
    # --- the stove
    grn = S(0.105, 0.215, 0.165)
    en = lambda l, p: worn(mul(grn, 1 + 0.12 * fbm(p, 9, 2)), 0.30 * smooth(0.0, 0.6, fbm(p, 16, 3)))
    ir = lambda *a: iron(a[-1], 5)
    y0 = hy + 0.075
    g.mat("iron")
    for sx in (-1, 1):
        for sz in (-1, 1):
            P = spline([(X + sx * 0.120, y0 + 0.030, Z + sz * 0.090), (X + sx * 0.160, y0 - 0.005, Z + sz * 0.118), (X + sx * 0.148, y0 - 0.045, Z + sz * 0.112), (X + sx * 0.170, hy + 0.006, Z + sz * 0.125)], 16)
            tube(g, P, np.interp(np.linspace(0, 1, 16), [0, 0.4, 0.75, 1], [0.020, 0.019, 0.011, 0.016]), 8, lambda i, j, p: iron(p, 5))
    for w, d, h, y, m, c in ((0.345, 0.272, 0.022, y0 + 0.011, "iron", ir), (0.310, 0.240, 0.330, y0 + 0.187, "glaze", en), (0.350, 0.276, 0.020, y0 + 0.362, "iron", ir)):
        g.mat(m)
        f0 = len(g.f)
        rr = [rrect(X, Z, w - 2 * e, d - 2 * e, 0.030, 5) for e in (0.005, 0.0, 0.0, 0.005)]
        ys = (y - h / 2, y - h / 2 + 0.004, y + h / 2 - 0.004, y + h / 2)
        loft(g, [[(x, yy, z) for x, z in r] for r, yy in zip(rr, ys)], lambda p, i, k, c=c: c(None, p), caps=(True, True))
        mid = np.array([X, y, Z])
        g.turn(f0, lambda q: (q - mid) * (1, 8 if h < 0.05 else 1.2, 1))
    # raised panels on its sides, the door with its mica window, the ash drawer
    g.mat("glaze")
    for sx in (-1, 1):
        for r in (0.0, 1.0):
            tube(g, [(X + sx * 0.156, y0 + 0.187 + b * (1 - 0.18 * r), Z + a * (1 - 0.18 * r)) for a, b in rrect(0, 0, 0.170, 0.250, 0.030, 5)], 0.0050, 7, lambda i, j, p: en(None, p), closed=True)
    g.mat("iron")
    zf = Z + 0.121
    dy = y0 + 0.215
    door = rrect(X, dy, 0.225, 0.205, 0.022, 5)
    hole = rrect(X, dy + 0.012, 0.145, 0.105, 0.030, 6)
    m = mesh2d(door, [hole], np.stack(np.meshgrid(np.linspace(X - 0.1, X + 0.1, 9), np.linspace(dy - 0.09, dy + 0.09, 9)), -1).reshape(-1, 2), (), 0.006)
    f0 = len(g.f)
    lay(g, m, lambda x, y: (x, y, zf + 0.014), lambda p, x, y: iron(p, 6))
    g.turn(f0, (0, 0, 1))
    for loop, z in ((door, (zf, zf + 0.014)), (hole, (zf + 0.004, zf + 0.014))):
        f0 = len(g.f)
        loft(g, [[(x, y, q) for x, y in loop] for q in z], lambda p, i, k: iron(p, 6))
        g.turn(f0, lambda q, s=(1 if loop is door else -1): ((q[0] - X) * s, (q[1] - dy) * s, 0))
    tube(g, [(x, y, zf + 0.0145) for x, y in rrect(X, dy, 0.212, 0.192, 0.018, 5)], 0.0040, 6, lambda i, j, p: iron(p, 7), closed=True)
    tube(g, [(x, y, zf + 0.0150) for x, y in rrect(X, dy + 0.012, 0.157, 0.117, 0.034, 6)], 0.0052, 6, lambda i, j, p: iron(p, 8), closed=True)
    for x in (X - 0.024, X + 0.024):      # bars over the mica
        rod(g, (x, dy - 0.042, zf + 0.013), (x, dy + 0.066, zf + 0.013), 0.0032, None, 7, iron((x, 0, 0), 9))
    for y in (dy - 0.065, dy + 0.065):    # hinges
        rod(g, (X - 0.118, y - 0.016, zf + 0.010), (X - 0.118, y + 0.016, zf + 0.010), 0.0065, None, 10, iron((0, y, 0), 10))
    g.mat("steel")                        # the latch: a wire coil that stays cool
    P = [(X + 0.112 + 0.0 * i, dy - 0.004 + 0.0050 * math.sin(i * 1.2), zf + 0.026 + 0.0026 * i + 0.0) for i in range(3)]
    rod(g, (X + 0.098, dy + 0.004, zf + 0.012), (X + 0.098, dy + 0.004, zf + 0.034), 0.0050, None, 10, S(0.55, 0.54, 0.52))
    coil = [(X + 0.098 + i * 0.0016 / 2, dy + 0.004 + math.cos(i * 0.9) * 0.0085, zf + 0.036 + math.sin(i * 0.9) * 0.0085) for i in range(46)]
    tube(g, coil, 0.0018, 5, S(0.66, 0.65, 0.62))
    g.mat("iron")
    box(g, (X, y0 + 0.062, zf + 0.006), (0.190, 0.054, 0.014), 0.004, None, lambda l, p: iron(p, 11))
    lathe(g, [(0.0, 0.0), (0.0065, 0.0), (0.0055, 0.008), (0.0105, 0.013), (0.0085, 0.020), (0.0, 0.022)], 12, S(0.60, 0.46, 0.24), (X, y0 + 0.062, zf + 0.012), FACE_Z, close=False)
    for i in range(5):
        box(g, (X - 0.058 + i * 0.029, y0 + 0.030, zf + 0.0012), (0.018, 0.0050, 0.003), 0.001, None, S(0.03, 0.028, 0.026))
    # the hot plate's rings on top
    ty = y0 + 0.3725
    lathe(g, [(0.0, 0.002), (0.030, 0.002), (0.031, 0.0005), (0.034, 0.0005), (0.035, 0.002), (0.064, 0.002), (0.065, 0.0), (0.069, 0.0)], 32, lambda t, k, p: iron(p, 12), (X + 0.02, ty, Z + 0.030), close=False)
    # --- the pipe, up through the ceiling
    pz = Z - 0.085
    g.mat("black")
    pc = lambda t, k, p: mix(S(0.105, 0.10, 0.095), S(0.26, 0.17, 0.11), 0.5 * smooth(0.2, 0.7, fbm(p, 9, 4)))
    ceil = float(strip(vb.SS[np.argmin(np.abs(vb.PP[:, 0] - X) + (vb.PP[:, 1] < TOP - 0.01) * 9)], 0, -IN_END)[1])
    lathe(g, [(0.050, ty - 0.004), (0.050, ty + 0.018), (0.041, ty + 0.022), (0.041, ty + 0.45), (0.0445, ty + 0.452), (0.0445, ty + 0.505), (0.041, ty + 0.508), (0.041, ty + 0.86), (0.0445, ty + 0.862), (0.0445, ty + 0.915), (0.041, ty + 0.918), (0.041, ceil + 0.03)], 28, pc, (X, 0, pz), close=False)
    lathe(g, [(0.044, ceil - 0.016), (0.052, ceil - 0.018), (0.090, ceil - 0.004), (0.094, ceil + 0.001)], 30, pc, (X, 0, pz), close=False)
    rod(g, (X - 0.062, ty + 0.250, pz), (X + 0.050, ty + 0.250, pz), 0.0038, None, 8, S(0.55, 0.54, 0.52))         # the damper
    tube(g, [(X - 0.066 + math.cos(t) * 0.0, ty + 0.250 + math.sin(t) * 0.012, pz + math.cos(t) * 0.012) for t in np.linspace(0, TAU, 14, endpoint=False)], 0.0028, 6, S(0.55, 0.54, 0.52), closed=True)
    # the coffee keeps warm on it; poker and shovel on a hook; split logs in a basket of straps
    moka(g, (X - 0.085, ty + 0.001, Z + 0.035), 2.5)
    bx, bz = a1 - 0.105, b1 - 0.150
    g.mat("wood")
    for i, (dx, dyy, a, r) in enumerate(((-0.062, 0.042, 0.1, 0.040), (0.026, 0.040, 1.9, 0.038), (-0.018, 0.112, 0.9, 0.039), (0.062, 0.105, 2.6, 0.034), (-0.085, 0.120, 3.5, 0.032))):
        s0 = len(g.v)
        n = 11
        half = [(math.cos(t) * r, math.sin(t) * r * 0.95) for t in np.linspace(0, math.pi, n)]
        prof = half + [(-r * 0.3, -0.004), (r * 0.3, -0.004)]
        Ln = 0.24 + 0.02 * (i % 3)
        rows = [[(x * k, y * k, z) for x, y in prof] for z, k in ((-Ln / 2, 0.97), (-Ln / 2 + 0.004, 1.0), (0, 1.0), (Ln / 2 - 0.004, 1.0), (Ln / 2, 0.97))]
        f0 = len(g.f)
        bark, core = S(0.34, 0.26, 0.19), S(0.72, 0.53, 0.33)
        loft(g, rows, lambda p, q, k: mul(core if k >= n or q in (0, 4) else bark, 0.9 + 0.2 * fbm(p, 24, i)), caps=(True, True))
        g.turn(f0, lambda q: (q[0], q[1] - r * 0.4, q[2] * 0.6 if abs(q[2]) > Ln / 2 - 0.002 else 0))
        g.move(rot((0, 0, 1), a), (bx + dx, hy + 0.012 + dyy, bz), s0)
    g.mat("iron")
    for z in (bz - 0.075, bz + 0.075):    # the log holder
        P = [(bx - 0.135, hy + 0.21, z), (bx - 0.130, hy + 0.05, z), (bx - 0.10, hy + 0.012, z), (bx, hy + 0.008, z), (bx + 0.075, hy + 0.012, z), (bx + 0.100, hy + 0.05, z), (bx + 0.104, hy + 0.21, z)]
        tube(g, spline(P, 30), 0.0055, 7, lambda i, j, p: iron(p, 13))
    for x in (bx - 0.135, bx + 0.104):
        rod(g, (x, hy + 0.208, bz - 0.080), (x, hy + 0.208, bz + 0.080), 0.0055, None, 8, iron((x, 0, 0), 14))
    # --- the glow behind the mica: burnt orange below, sooty at its edge
    p = Geo().mat("parazs")
    m = mesh2d(hole, [], np.stack(np.meshgrid(np.linspace(X - 0.07, X + 0.07, 13), np.linspace(dy - 0.04, dy + 0.07, 11)), -1).reshape(-1, 2), (), 0.004)
    f0 = len(p.f)

    def glow(q, x, y):
        e = min(1.0, float(np.min(np.hypot(np.array([a for a, _ in hole]) - x, np.array([b for _, b in hole]) - y))) / 0.030)
        h = 1 - (y - dy + 0.040) / 0.105
        return mix(S(0.35, 0.05, 0.01), mix(S(1.0, 0.36, 0.05), S(1.0, 0.72, 0.28), h * h * (0.7 + 0.5 * fbm(q, 40, 2))), e * (0.35 + 0.65 * h))
    lay(p, m, lambda x, y: (x, y, zf + 0.007), glow)
    p.turn(f0, (0, 0, 1))
    return [build("kalyha", g, 40.0), build("parazs", p, recalc=False)]


# ------------------------------------------------------------------ the small things

def clock(g, r=0.092):
    """A round kitchen clock on the wall behind it (z = 0), stopped at ten to nine: time to go picking."""
    g.mat("glaze")
    prof = [(0.0, 0.0), (r * 0.98, 0.0), (r * 1.06, 0.006), (r * 1.08, 0.016), (r * 1.02, 0.026), (r * 0.93, 0.028), (r * 0.905, 0.022), (r * 0.895, 0.0142), (r * 0.885, 0.0138), (r * 0.4, 0.0134), (0.0, 0.0134)]
    lathe(g, prof, 48, lambda t, k, p: worn(S(0.62, 0.17, 0.11), 0.10) if k < 8 else S(0.90, 0.87, 0.77), M=FACE_Z, close=False)
    g.mat("plastic")
    ink = S(0.07, 0.065, 0.06)
    for i in range(60):
        a = TAU * i / 60
        big = i % 5 == 0
        c = np.array([math.sin(a), math.cos(a), 0]) * r * (0.80 if big else 0.835)
        box(g, c + (0, 0, 0.0138), (0.0040 if big else 0.0012, 0.013 if big else 0.0050, 0.0006), 0.0001, rot((0, 0, 1), -a), ink)
    for a, ln, w in ((-TAU * (8 + 50 / 60) / 12, 0.045, 0.0050), (-TAU * 50 / 60, 0.066, 0.0034)):
        d = np.array([-math.sin(a), math.cos(a), 0.0])
        tube(g, [-d * 0.012 + (0, 0, 0.0165), d * ln * 0.6 + (0, 0, 0.0165), d * ln + (0, 0, 0.0165)], [w * 0.7, w, 0.0006], 4, ink, ry=0.0006, up=(0, 0, 1), square=1.0, caps="flat")
    lathe(g, [(0.0, 0.0150), (0.0060, 0.0150), (0.0055, 0.0190), (0.0, 0.0198)], 14, S(0.62, 0.17, 0.11), M=FACE_Z, close=False)


def lamp(g, r=0.150, drop=0.32):
    """A pleated shade on its flex under the ceiling: the hook at the origin."""
    g.mat("rubber")
    tube(g, spline([(0, 0, 0), (0.006, -drop * 0.35, 0.003), (-0.004, -drop * 0.7, 0.002), (0, -drop, 0)], 16), 0.0030, 6, S(0.30, 0.22, 0.15))
    g.mat("wood")
    turned(g, (0, 0.004, 0), (0, -0.030, 0), [(0, 0.030), (0.3, 0.030), (0.7, 0.018), (1, 0.006)], 16, WALNUT)
    g.mat("steel")
    turned(g, (0, -drop + 0.01, 0), (0, -drop - 0.055, 0), [(0, 0.006), (0.2, 0.014), (0.9, 0.016), (1, 0.014)], 14, BRASS)
    g.mat("erny")
    n = 72
    for f, k in ((1, 1.0), (-1, 1.15)):
        f0 = len(g.f)
        loops = []
        for q, y in ((0.36, -drop - 0.010), (0.62, -drop - 0.062), (0.86, -drop - 0.112), (1.0, -drop - 0.150)):
            loops.append([(math.cos(t) * (r * q + 0.0028 * (1 if i % 2 else -1) * q - 0.0008 * (f < 0)), y, math.sin(t) * (r * q + 0.0028 * (1 if i % 2 else -1) * q - 0.0008 * (f < 0))) for i, t in enumerate(np.linspace(0, TAU, n, endpoint=False))])
        loft(g, loops, lambda p, i, j: mul(S(0.90, 0.78, 0.54), k * (0.90 if j % 2 else 1.05)))
        g.turn(f0, lambda q: (q[0] * f, 0.05 * f, q[2] * f))
    for q, y, rr in ((0.36, -drop - 0.010, 0.0045), (1.0, -drop - 0.150, 0.0055)):
        tube(g, [(math.cos(t) * r * q, y, math.sin(t) * r * q) for t in np.linspace(0, TAU, 48, endpoint=False)], rr, 6, RED, closed=True)
    g.mat("canvas")
    for i in range(110):                  # its fringe
        t = TAU * i / 110
        p = np.array([math.cos(t) * r, -drop - 0.153, math.sin(t) * r])
        tube(g, [p, p + (0.0012 * math.sin(i * 2.1), -0.015, 0.0012 * math.cos(i * 1.7)), p + (0, -0.029 - 0.003 * (i % 3), 0)], [0.0017, 0.0016, 0.0021], 4, mul(S(0.80, 0.62, 0.34), 0.88 + 0.07 * (i % 4)), caps="flat")


def bulb(g, at, r=0.030):
    lathe(g, [(0.0, -r * 1.05), (r * 0.62, -r * 0.82), (r, -r * 0.05), (r * 0.72, r * 0.80), (r * 0.42, r * 1.35), (0.0, r * 1.40)], 16, (1, 1, 1), at, close=False)


def candle(g, at, h=0.085):
    g.mat("steel")
    lathe(g, [(0.0, 0.001), (0.046, 0.0), (0.050, 0.006), (0.047, 0.0075), (0.040, 0.004), (0.017, 0.004), (0.015, 0.020), (0.012, 0.020), (0.0, 0.006)], 24, BRASS, at, close=False)
    g.mat("plastic")
    lathe(g, [(0.011, 0.012), (0.011, h * 0.9), (0.0095, h), (0.007, h - 0.003), (0.0, h - 0.004)], 14, S(0.92, 0.88, 0.74), at, close=False)
    g.mat("black")
    tube(g, [(at[0], at[1] + h - 0.005, at[2]), (at[0] + 0.001, at[1] + h + 0.005, at[2])], 0.0009, 5, S(0.05, 0.045, 0.04))


def basket(g, r=0.11, h=0.10, col=S(0.70, 0.52, 0.30)):
    """A little coiled straw basket."""
    g.mat("cane")
    P = []
    t = 0.0
    while True:
        k = min(1.0, t / 3.0)
        rr = 0.012 + (r - 0.012) * k if t < 3 else r + 0.012 * math.sin(min(1.0, (t - 3) * 0.0105 / h) * math.pi) - 0.006 * (t - 3) * 0.0105 / h
        y = 0.005 if t < 3 else 0.005 + (t - 3) * 0.0105
        if y > h:
            break
        P.append((math.cos(t * TAU) * rr, y, math.sin(t * TAU) * rr))
        t += 1 / 26
    tube(g, P, 0.0056, 6, lambda i, j, p: mul(col, 0.74 if i % 3 == 0 else 1.05))


def apro():
    g = Geo()
    gl = Geo()
    rnd = random.Random(6)
    # --- on the table by the window: grandad's notebook, tea, a shell, the magnifier, pencils
    tx0, tx1, tz0, tz1, ty = TABLE
    notebook(g, (-1.50, ty, -0.665), ry(0.16))
    mug(g, (-1.185, ty, -0.850), 0.041, 0.090, S(0.16, 0.34, 0.44), a=-0.7, dots=lambda t, p: S(0.90, 0.87, 0.78) if (int(t / TAU * 12) + int(p[1] * 55)) % 2 == 0 and abs((t / TAU * 12) % 1 - 0.5) < 0.28 and abs((p[1] * 55) % 1 - 0.5) < 0.30 else None)
    magnifier(g, (-1.205, ty, -0.560), 0.5, gl)
    pencil(g, (-1.300, ty + 0.0037, -0.780), (-1.265, ty + 0.0037, -0.605))
    low = shell(g, 0.026, (-1.665, ty + 0.021, -0.800), rot((0, 1, 0), 0.8) @ rot((1, 0, 0), 0.35))
    shell(g, 0.019, (-1.640, ty + 0.016, -0.520), rot((0, 1, 0), 2.4) @ rot((0, 0, 1), 0.5), S(0.86, 0.80, 0.58), S(0.52, 0.30, 0.16), seed=3)
    candle(g, (-1.215, ty, -0.930), 0.075)
    # --- the shelf over it: the radio, books, jars of shells
    a, b, y = SHELF1
    placed(g, radio, (-1.605, y, -0.885), ry(0.12))
    x = -1.440
    for w, h, d, c in ((0.030, 0.185, 0.125, S(0.42, 0.12, 0.09)), (0.022, 0.172, 0.118, S(0.14, 0.26, 0.36)), (0.038, 0.196, 0.130, S(0.20, 0.32, 0.20)), (0.024, 0.165, 0.115, S(0.70, 0.52, 0.22)), (0.018, 0.180, 0.120, S(0.60, 0.56, 0.46)), (0.034, 0.188, 0.128, S(0.33, 0.19, 0.30))):
        book(g, (x + w / 2, y, -0.850), w, h, d, c)
        x += w + 0.0015
    book(g, (x + 0.030, y + 0.004, -0.850), 0.026, 0.178, 0.120, S(0.52, 0.24, 0.12), rot((0, 0, 1), 0.24))

    def shells(q, r, h, n=26, s=(0.011, 0.017)):
        rr = random.Random(int(r * 1e4))
        lv = 0
        for i in range(n):
            R = rr.uniform(*s)
            t, k = rr.uniform(0, TAU), (r - R * 1.05) * rr.uniform(0.35, 1.0)
            yy = R * 0.9 + (h * 0.72) * i / n
            shell(q, R, (math.cos(t) * k, yy, math.sin(t) * k), rot((rr.random(), rr.random(), rr.random()), rr.uniform(0, 6)), mul(S(0.82, 0.68, 0.46), rr.uniform(0.8, 1.15)), seg=9, step=11, turns=3.2, seed=i, lip=False)
    jar(g, gl, (-1.080, y, -0.895), 0.052, 0.150, lambda q, r, h: shells(q, r, h), cloth=(S(0.62, 0.15, 0.11), S(0.90, 0.86, 0.76)))
    jar(g, gl, (-0.955, y, -0.880), 0.046, 0.128, lambda q, r, h: shells(q, r, h * 0.8, 20, (0.009, 0.014)), S(0.76, 0.58, 0.18))

    def honey(col, k=0.80):
        def f(q, r, h):
            q.mat("glaze")
            lathe(q, [(0.0, 0.003), (r, 0.003), (r, h * k), (r * 0.6, h * k + 0.0008), (0.0, h * k + 0.0008)], 22, col, close=False)
        return f
    jar(g, gl, (-0.835, y, -0.900), 0.044, 0.115, honey(S(0.62, 0.27, 0.02)), cloth=(S(0.16, 0.32, 0.42), S(0.90, 0.86, 0.76)))
    # --- the other shelf: a basket, a trailing plant's pot and a fern's (the leaves are put in by the game)
    a2, b2, y2 = SHELF2
    placed(g, basket, (1.310, y2, -0.905), None, 0.76)
    flowerpot(g, (0.655, y2, -0.905), 0.062, 0.100, S(0.86, 0.83, 0.74), True, 1.0, True)
    flowerpot(g, (0.985, y2, -0.905), 0.055, 0.090, S(0.62, 0.34, 0.22), True, 2.0, True)
    # --- the kitchen
    kx0, kx1, kz = KIT
    hx = kx1 - 0.235
    kettle(g, (hx, WORK + 0.0375, -0.795), 2.6, S(0.60, 0.17, 0.11), 1.0)
    # pots on a rail over the hob, spoons in a crock, plates in the rack
    g.mat("steel")
    ry_ = 1.880
    rod(g, (kx0 + 0.05, ry_, -0.955), (kx1 - 0.03, ry_, -0.955), 0.0056, None, 10, BRASS)
    for x in (kx0 + 0.08, kx1 - 0.06):
        rod(g, (x, ry_, -0.992), (x, ry_, -0.955), 0.0048, None, 8, BRASS)
    for i, x in enumerate((1.60, 1.70, 1.79, 1.95, 2.13)):
        g.mat("steel")
        P = [(x, ry_ - 0.026, -0.930), (x, ry_ - 0.034, -0.938), (x, ry_ - 0.026, -0.947), (x, ry_ + 0.002, -0.9475), (x, ry_ + 0.010, -0.955), (x, ry_ + 0.002, -0.9625)]
        tube(g, spline(P, 18), 0.0021, 6, BRASS)
        at = (x, ry_ - 0.034, -0.940)
        if i == 0:
            ladle(g, at, "ladle", None, 0.20)
        elif i == 1:
            ladle(g, at, "turner", None, 0.19)
        elif i == 2:
            ladle(g, at, "spoon", None, 0.20)
        elif i == 3:
            pan(g, at, 0.082, S(0.10, 0.095, 0.09), None, 0.13)
        else:
            pan(g, at, 0.070, S(0.62, 0.36, 0.20), None, 0.12, 0.040, S(0.66, 0.62, 0.56), "steel")
    g.mat("clay")
    cx, cz = 1.965, -0.905
    lathe(g, [(0.0, 0.0), (0.040, 0.0), (0.046, 0.006), (0.050, 0.060), (0.044, 0.100), (0.046, 0.108), (0.043, 0.110), (0.040, 0.102), (0.044, 0.060), (0.038, 0.012), (0.0, 0.010)], 28, lambda t, k, p: S(0.62, 0.47, 0.33) if p[1] < 0.07 else S(0.24, 0.32, 0.36), (cx, WORK, cz), close=False)
    g.mat("wood")
    for i, (dx, dz, tt) in enumerate(((0.020, 0.010, 0.10), (-0.018, 0.012, -0.12), (0.004, -0.020, 0.04))):
        d = unit((tt, 1, dz * 4))
        p0 = np.array([cx - dx * 0.4, WORK + 0.014, cz - dz * 0.4])
        e = p0 + d * (0.215 + 0.016 * i)
        tube(g, [p0, (p0 + e) / 2, e], [0.0048, 0.0052, 0.0060], 8, mul(S(0.74, 0.54, 0.33), 0.9 + 0.1 * i))
        lathe(g, [(0.0, -0.030), (0.014, -0.020), (0.020, 0.0), (0.014, 0.022), (0.0, 0.030)], 12, mul(S(0.74, 0.54, 0.33), 0.9 + 0.1 * i), e + d * 0.022, rot((0, 1, 0), i * 1.1) @ np.diag([1, 1, 0.35]), close=False)
    # a chopping board against the tiles with half an onion, a jar of salt, soap
    placed(g, lambda q: (q.mat("wood"), slab(q, rrect(0, 0.125, 0.180, 0.250, 0.022, 5), -0.008, 0.008, lambda p: mul(S(0.70, 0.50, 0.30), 0.95 + 0.12 * fbm((p[0] * 5, p[1], 0), 6, 2)), 0.002)), (1.585, WORK + 0.001, -0.905), rot((1, 0, 0), -0.17))
    jar(g, gl, (2.080, WORK, -0.930), 0.036, 0.100, honey(S(0.88, 0.87, 0.82), 0.62), S(0.70, 0.70, 0.68))
    g.mat("glaze")
    plate(g, (1.905, WORK, -0.520), 0.050, S(0.86, 0.85, 0.78), S(0.30, 0.46, 0.42))
    g.mat("plastic")
    box(g, (1.905, WORK + 0.016, -0.520), (0.056, 0.022, 0.036), 0.008, ry(0.3), S(0.52, 0.62, 0.34))
    # mugs under the little corner shelf, plates and a bowl on it
    for i, (x, c) in enumerate(((2.145, RUST), (2.235, S(0.86, 0.80, 0.62)), (2.320, S(0.20, 0.38, 0.46)))):
        g.mat("steel")
        tube(g, spline([(x, 1.936, -0.880), (x, 1.915, -0.880), (x, 1.903, -0.872), (x, 1.908, -0.862)], 10), 0.0022, 6, BRASS)
        s0 = len(g.v)
        mug(g, (0, 0, 0), 0.034, 0.072, c, tea=None, a=0.0)
        g.move(rot((0, 1, 0), 0.4 * i - 0.2) @ rot((0, 0, 1), math.pi / 2 - 0.12), (x + 0.036, 1.845, -0.868), s0)
    for i in range(4):
        plate(g, (2.190, 1.953 + 0.0085 * i, -0.895), 0.075, S(0.88, 0.86, 0.79), (S(0.20, 0.36, 0.42), RUST)[i % 2])
    # --- by the door: a hat on the first peg, slippers; the clock and the broom between hatch and door
    X = L - IN_END
    placed(g, straw_hat, (X - 0.060, 2.020, 0.700), rot((0, 1, 0), -math.pi / 2) @ rot((1, 0, 0), 0.24), 0.90)
    placed(g, clock, ((HATCH[1] + DOOR[0]) / 2, 1.985, IN_Z - 0.001), rot((0, 1, 0), math.pi))
    placed(g, broom, (1.312, FLOOR + 0.300, 0.930), rot((1, 0, 0), -0.05) @ rot((0, 0, 1), math.pi) @ rot((0, 1, 0), 0.4), 0.80)
    for i, (dx, dz, a) in enumerate(((-0.185, 0.655, -math.pi / 2 + 0.06), (-0.200, 0.770, -math.pi / 2 - 0.13))):
        placed(g, lambda q, sx=(1 if i else -1): slipper(q, sx), (X + dx, FLOOR + 0.0105, dz), rot((0, 1, 0), a))
    placed(g, plush, (SOFA[0] + 0.20, FLOOR + 0.830, 0.250), rot((0, 1, 0), 0.5) @ rot((0, 0, 1), -0.02), 0.92)
    # --- on the walls: the chart between the windows, the photograph, the calendar and a postcard
    wall = -IN_Z + 0.004
    picture(g, "tabla", (-0.330, 1.690, wall), np.eye(3), 0.400, None, pins=(RED, NAVY, MUSTARD), curl=0.02)
    picture(g, "foto", (-0.335, 2.120, wall), rot((0, 0, 1), 0.012), 0.205, S(0.30, 0.18, 0.10))
    picture(g, "naptar", (0.468, 1.690, wall + 0.003), np.eye(3), 0.150, None, pins=(BRASS,), curl=0.01)
    picture(g, "kepeslap", (1.445, 1.760, wall), rot((0, 0, 1), 0.07), 0.098, None, pins=(RED,), curl=0.03)
    # --- herbs on the sill under the back window
    for i, z in enumerate((-0.27, -0.02, 0.24)):
        flowerpot(g, (X - 0.050, 1.440, z), 0.040, 0.070, (S(0.64, 0.35, 0.22), S(0.84, 0.81, 0.70), S(0.60, 0.33, 0.22))[i], True, 5.0 + i)
        leaves(g, (X - 0.050, 1.503, z), i)
    # --- the lamps' shades
    for c, r, drop in lamps():
        placed(g, lambda q: lamp(q, r, drop), c)
    gl.mat("jar")
    return [build("apro", g, 40.0), build("belso_uveg", gl, 60.0)]


def slipper(g, sx=1, L_=0.235):
    """Grandad's felt slipper: a rubber sole, a closed toe with a snail stitched on it, the seam in thick
    mustard thread, a rolled fleece collar round the opening. Its toe towards +z."""
    n, m = 34, 9
    red, wool, thread = S(0.56, 0.150, 0.105), S(0.86, 0.81, 0.69), S(0.84, 0.62, 0.22)
    # the sole seen from above, heel first, the ball of the foot bent a little inwards
    half = spline([(-0.500, 0.000), (-0.470, 0.019), (-0.400, 0.031), (-0.250, 0.0325), (-0.080, 0.0335), (0.100, 0.0410), (0.260, 0.0455), (0.390, 0.0395), (0.470, 0.0225), (0.500, 0.000)], n // 2 + 1)
    way = lambda z: 0.0070 * sx * smooth(-0.10, 0.32, z / L_)
    sole = [(w + way(z * L_), z * L_) for z, w in half] + [(-w + way(z * L_), z * L_) for z, w in half[-2:0:-1]]
    g.mat("rubber")
    slab_y(g, [(x * 1.06, z * 1.025) for x, z in sole], 0.0, 0.011, S(0.13, 0.10, 0.085))
    # every point of the sole's edge has its way up the side, or over the toes, to the edge of the opening
    paths = []
    for k, (x, z) in enumerate(sole):
        a = TAU * k / n                                       # 0 at the heel, pi at the toe
        front = max(0.0, -math.cos(a))
        rim = np.array([0.0265 * math.sin(a) * (1.0 - 0.10 * front) + way(z) * 0.5, 0.0560 + 0.0080 * front ** 2 + 0.0050 * max(0.0, math.cos(a)) ** 2 - 0.0060 * math.sin(a) ** 2, -0.0460 - 0.0560 * math.cos(a)])
        out = unit((x - way(z), 0, z * 0.55))
        p0 = np.array([x, 0.0095, z])
        p1 = p0 + out * 0.0050 + np.array([0, 0.026 + 0.010 * front, 0.004 * front])
        p2 = rim + (1 - front) * (out * 0.0080 + np.array([0, -0.016, 0])) + front * np.array([math.sin(a) * 0.026, 0.0050 - 0.008 * abs(math.sin(a)), 0.062])
        paths.append((p0, p1, p2, rim))

    def skin(k, t, push=0.0):
        p0, p1, p2, p3 = paths[k % n]
        q = (1 - t) ** 3 * p0 + 3 * (1 - t) ** 2 * t * p1 + 3 * (1 - t) * t * t * p2 + t ** 3 * p3
        return q if not push else q + unit(q - np.array([0, 0.026, -0.02 + 0.6 * max(0.0, q[2])])) * push
    g.mat("filc")
    felt = lambda p, i, k: mul(red, 0.80 + 0.035 * i + 0.10 * fbm(p, 30, 3) + (0.10 if i > 5 else 0.0))
    f0 = len(g.f)
    loft(g, [[skin(k, i / m) for k in range(n)] for i in range(m + 1)], felt)
    g.turn(f0, lambda q: q - np.array([0, 0.026, min(0.05, max(-0.06, q[2]))]))
    # inside: down to the insole, under the toes too
    f0 = len(g.f)
    dark = lambda p, i, k: mul(wool, (0.92, 0.62, 0.50)[min(i, 2)] * (1 - 0.55 * smooth(-0.01, 0.06, p[2])))
    loft(g, [[skin(k, t, -0.0035) for k in range(n)] for t in (1.0, 0.72, 0.34)] + [[(x * 0.90, 0.0135, z * 0.94) for x, z in sole]], dark, caps=(False, True))
    g.turn(f0, lambda q: np.array([0, 0.030, min(0.05, max(-0.06, q[2]))]) - q if q[1] > 0.016 else (0, 1, 0))
    # the collar
    g.mat("gyapju")
    tube(g, [paths[k][3] + np.array([0, 0.0015, 0]) for k in range(n)], 0.0068, 7, lambda i, j, p: mul(wool, 0.92 + 0.16 * (((i * 7 + j * 5) % 5) / 4.0)), closed=True)
    # the seam: a stitch every other step, up from the sole
    for k in range(n):
        a, b = skin(k, 0.035, 0.0008), skin(k, 0.20, 0.0008)
        tube(g, [a, (a + b) / 2 + unit(b - np.array([0, 0.02, b[2] * 0.7])) * 0.0008, b], 0.0013, 4, thread, caps="flat")
    # the snail on the toe: its shell's coil and its foot, laid on the felt
    top = [(skin(k, t)) for k in range(n) for t in np.linspace(0.40, 1.0, 13) if math.cos(TAU * k / n) < 0.1]
    P = np.array(top)

    def lay_on(x, z):
        d = (P[:, 0] - x) ** 2 + (P[:, 2] - z) ** 2
        i = np.argsort(d)[:5]
        w = 1.0 / (d[i] + 1e-7)
        return (x, float((P[i, 1] * w).sum() / w.sum()) + 0.0010, z)
    c = np.array([way(0.05), 0.044])
    coil = [(c[0] + math.cos(a) * r, c[1] + math.sin(a) * r) for a, r in ((TAU * 2.1 * i / 27 + 0.6, 0.0150 * (1 - i / 30.0) ** 0.9) for i in range(28))]
    tube(g, [lay_on(x, z) for x, z in coil], 0.0014, 4, wool)
    tube(g, [lay_on(c[0] + x, c[1] + z) for x, z in spline([(-0.019, 0.017), (-0.004, 0.0205), (0.013, 0.018), (0.0195, 0.009)], 9)], 0.0017, 4, thread)


def slab_y(g, loop, y0, y1, col):
    """A flat shape lying on the floor."""
    s0 = len(g.v)
    slab(g, [(x, -z) for x, z in loop], y0, y1, col, 0.002)
    g.move(np.array([[1, 0, 0], [0, 0, 1], [0, -1, 0]], float), (0, 0, 0), s0)


def lamps():
    """The two lamps: where they hang from the ceiling, how wide and how far down."""
    at = lambda x, z: strip(vb.SS[np.argmin(np.abs(vb.PP[:, 0] - x) + (vb.PP[:, 1] < TOP - 0.01) * 9)], z, -IN_END)
    return ((at(-1.38, -0.60), 0.140, 0.19), (at(0.72, 0.02), 0.160, 0.10))


def korte():
    """The lit bulbs in the two lampshades."""
    g = Geo().mat("izzo")
    for c, r, drop in lamps():
        p = np.asarray(c, float) - (0, drop + 0.085, 0)
        bulb(g, p, 0.026)
        print("bulb at", p.round(3))
    return [build("korte", g)]


def kupa():
    """The Golden Snail and the photograph that goes with it, for when grandad's notebook is done."""
    g = Geo()
    trophy(g)
    h = Geo()
    picture(h, "foto87", (0, 0, 0), np.eye(3), 0.150, S(0.30, 0.18, 0.10))
    return [build("kupa", g, 50.0), build("foto87", h)]


def leaves(g, at, kind):
    """Kitchen herbs: basil, chives, parsley."""
    rnd = random.Random(kind + 2)
    at = np.asarray(at, float)
    g.mat("level")
    if kind == 1:
        for i in range(26):
            a, r = rnd.uniform(0, TAU), rnd.uniform(0, 0.020)
            p = at + (math.cos(a) * r, 0, math.sin(a) * r)
            o = np.array([math.cos(a), 0, math.sin(a)]) * rnd.uniform(0.01, 0.045)
            h = rnd.uniform(0.09, 0.15)
            tube(g, [p, p + o * 0.3 + (0, h * 0.6, 0), p + o + (0, h, 0)], [0.0022, 0.0020, 0.0006], 4, mul(S(0.30, 0.50, 0.17), rnd.uniform(0.8, 1.2)), caps="flat")
        return
    for i in range(15 if kind == 0 else 22):
        a, r = rnd.uniform(0, TAU), rnd.uniform(0.004, 0.026)
        d = np.array([math.cos(a), 0, math.sin(a)])
        h = rnd.uniform(0.020, 0.095)
        p = at + d * r + (0, h, 0)
        if i < 7:
            tube(g, [at + d * r * 0.3, at + d * r * 0.7 + (0, h * 0.6, 0), p], 0.0014, 4, S(0.32, 0.44, 0.18), caps="flat")
        L_ = rnd.uniform(0.026, 0.042) * (1.0 if kind == 0 else 0.72)
        leaf(g, p, unit(d + (0, rnd.uniform(0.1, 0.9), 0)), L_, L_ * (0.62 if kind == 0 else 0.80), mul(S(0.27, 0.47, 0.13), rnd.uniform(0.75, 1.25)), rnd.uniform(-0.4, 0.4), 0.3)


def leaf(g, at, d, L_, W_, col, roll=0.0, curl=0.3, n=5, vein=0.75, ruff=0.0, seed=0.0):
    """One leaf from its foot at `at` growing towards d."""
    at, d = np.asarray(at, float), unit(d)
    side = np.cross(d, (0, 1, 0))
    side = unit(side) if np.linalg.norm(side) > 1e-3 else np.array([1.0, 0, 0])
    up = np.cross(side, d)
    side, up = side * math.cos(roll) + up * math.sin(roll), up * math.cos(roll) - side * math.sin(roll)
    rows = []
    for i in range(n + 1):
        t = i / n
        w = W_ * 0.5 * math.sin(math.pi * min(1.0, t * 0.92 + 0.06)) ** 0.8
        c = at + d * L_ * t * (1 - 0.15 * curl * t) - up * L_ * curl * t * t * 0.55
        row = []
        for q in (-1.0, -0.5, 0.0, 0.5, 1.0):
            r = ruff * math.sin(t * 17 + q * 3 + seed) * abs(q) ** 2
            p = c + side * w * q + up * (abs(q) * w * 0.35 + r)
            row.append(g.vert(p, mul(col, (vein * 1.35 if q == 0 else 1.0) * (0.85 + 0.25 * t))))
        rows.append(row)
    for a, b in zip(rows, rows[1:]):
        for k in range(4):
            q = (a[k], a[k + 1], b[k + 1], b[k])
            g.face(q, [(0.25 * j, 0.2 * i) for j, i in ((k, 0), (k + 1, 0), (k + 1, 1), (k, 1))])
            g.set[len(g.f) - 1] = True


ALL = [belso, butor, textil, kalyha, apro, korte, kupa]
