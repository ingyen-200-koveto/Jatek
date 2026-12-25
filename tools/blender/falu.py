"""Csigaszedő: the village, modelled in Blender and exported to one GLB.

  blender -b --factory-startup --python tools/blender/falu.py -- assets/props/falu.glb [part ...]

  hazak    haz_teto the tiled roof they all share (with its chimney and gutters), and under it
           haz_a a long house with a wooden porch, haz_b one with whitewashed columns and a boarded
           gable, haz_c an old one nobody has limed for years, haz_d the railway station, haz_e the
           fisherman's cottage under its own roof of reed (haz_nad); haz_x_szin what is painted on each
           (white here: the game gives every house its own colours), haz_x_uveg its window panes
  bent     the inside of them: haz_bent_p with a porch before it, haz_bent_c without; _szin the walls,
           which the game paints; haz_ajto the leaf of the door that opens, its hinge at the origin
  bolt     the village shop: bolt, bolt_teto, bolt_uveg, bolt_cegtabla the board over its door
  oszlop   villanyoszlop the wooden pole with its lamp arm, lampa_bura the shade, lampa_ego the bulb
  utca     what stands along the street: kereszt the roadside cross, pad the bench at a gate, kut the
           wheel well, kerites one picket of a garden fence and kerites_oszlop its post, kiskapu the
           garden gate, trafik the notice board, tejeskanna, muskatli the window box

Houses stand on y = 0 with their length along x, the street gable at -x and the porch towards +z.
Materials are named as in scripts/gear.gd.
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy  # noqa: E402
import numpy as np  # noqa: E402
from epulet import (CLAY, EARTH, GREEN_DAMP, LARCH, LIME, MOSS, TIN, Plane, Slope, arch, band, chimney, circle, corner, downpipe, frame_band, grow, gutter,  # noqa: E402
                    lime, mortar, paint_on, panel_door, plank_door, rect, ridge, shutter, stone, tiles, under, wall, window)
from plants import blade, blob, geranium, stem  # noqa: E402
from shapes import S, TAU, Geo, bake_ao, board, box, build, export, fbm, lathe, loft, mix, mul, rod, rot, screw, smooth, spline, tris, tube, turned, unit, worn  # noqa: E402
import shed  # noqa: E402
from shed import wood_tone  # noqa: E402

ARGS = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
OUT = ARGS[0] if ARGS else "falu.glb"
ONLY = ARGS[1:]

HX, HZ = 4.9, 2.7                    # the walls: half their length and width
PLATE, PITCH = 2.20, 0.88            # where the roof lies on the long walls, and how steep it is
EAVE = 3.08                          # how far out it reaches
RIDGE = PLATE + HZ * PITCH
OVER = 0.30                          # the roof past the gables
ROOM = 1.35                          # the front wall of the rooms, behind the porch
FLOOR = 0.24
LOW = 0.20                           # the floor of a house without a porch
THICK = 0.24                         # its walls
CEIL = 2.17                          # and its ceiling
WHITE = S(0.93, 0.93, 0.92)          # what the game paints


def beam(g, *a, **k):
    shed.beam(g.mat("beam"), *a, **k)


def roof_y(z):
    return PLATE + (HZ - abs(z)) * PITCH


def slopes(hx=HX, over=OVER, eave=EAVE, sag=0.055):
    """The two sides of the roof: front (+z) and back."""
    W = 2 * (hx + over)
    ey = PLATE - (eave - HZ) * PITCH
    d = np.array([0.0, RIDGE - ey, -eave])
    L = float(np.linalg.norm(d))
    return (Slope((-hx - over, ey, eave), (1, 0, 0), d, W, L, sag),
            Slope((hx + over, ey, -eave), (-1, 0, 0), d * (1, 1, -1), W, L, sag))


def rafters(g, P, seed, col=LARCH, gap=0.82, lo=-0.02, hi=1.6):
    n = int(P.W / gap)
    for i in range(n + 1):
        a = 0.10 + (P.W - 0.20) * i / n
        beam(g, P(a, lo, -0.075), P(a, hi, -0.075), 0.075, 0.095, P.x, seed + i, col)


def haz_teto():
    g = Geo()
    F, B = slopes()
    for i, P in enumerate((F, B)):
        tiles(g, P, 11 + i, moss=0.35 + 0.35 * i, old=0.55)
        under(g, P, 0.02, P.W - 0.02, 0.004)
        under(g, P, 0.03, P.W - 0.03, -0.018, lambda p: mul(LARCH, 0.55 + 0.25 * fbm((p[0] * 7, p[1], p[2]), 1.5, 3)), "beam", down=True, n=26, m=2)
        rafters(g, P, 40 * i)
    # the ridge, a little sunk in its middle like everything here
    top = [F(a, F.L, 0.012) for a in np.linspace(0.0, F.W, 25)]
    ridge(g, top, seed=3)
    for sgn in (1, -1):
        mortar(g, F(0.04, F.L - 0.075 if sgn > 0 else F.L, 0.036), F(F.W - 0.04, F.L - 0.075 if sgn > 0 else F.L, 0.036), 0.020, 2.0) if sgn > 0 else mortar(g, B(0.04, B.L - 0.075, 0.036), B(B.W - 0.04, B.L - 0.075, 0.036), 0.020, 5.0)
    # wind boards along the gables, with their ends sawn into a curve
    for P in (F, B):
        for a in (-0.012, P.W + 0.012):
            cc = lambda q, x, p: worn(mul(S(0.52, 0.40, 0.29), 0.9 + 0.2 * fbm(p, 3, 4)), 0.0)
            pts = [P(a, b, -0.045) for b in np.linspace(-0.10, P.L + 0.03, 9)]
            for q0, q1 in zip(pts, pts[1:]):
                board(g.mat("beam"), q0, q1 + unit(q1 - q0) * 0.003, 0.155, 0.024, P.n, cc, 0.003, 0, seed=a)
            tube(g.mat("cserep"), [P(a, b, 0.040) for b in np.linspace(-0.04, P.L, 12)], 0.018, 6, lambda i, k, p: mul(S(0.60, 0.56, 0.48), 0.9 + 0.2 * fbm(p, 5)), caps="flat")
    # purlin ends under the gables
    for x, s in ((-HX - 0.24, 1), (HX + 0.24, -1)):
        for z, y in ((0, RIDGE - 0.24), (HZ - 0.02, PLATE - 0.13), (-HZ + 0.02, PLATE - 0.13)):
            beam(g, (x, y, z), (x + s * 0.5, y, z), 0.12, 0.13, (0, 0, 1), x + z, LARCH)
    # gutters fall towards the back end, a pipe at each
    ey = F(0, 0)[1]
    for z, sgn in ((EAVE + 0.055, 1), (-EAVE - 0.055, -1)):
        gutter(g, (-HX - OVER + 0.02, ey - 0.045, z), (HX + OVER - 0.02, ey - 0.115, z), (0, 0, sgn), seed=z)
        x = HX + OVER - 0.20
        downpipe(g, (x, ey - 0.16, z), (x, 0.0, sgn * (HZ + 0.07)), (0, 0, -sgn * (abs(z) - HZ - 0.07)), seed=z)
    chimney(g, (1.15, -0.42), 0.46, 0.46, RIDGE - 0.85, RIDGE + 0.62, 4.0)
    c = (1.15, 0, -0.42)
    y = roof_y(c[2] + 0.24)
    mortar(g, (c[0] - 0.27, y - 0.18 + 0.03, c[2] - 0.25), (c[0] + 0.27, y - 0.18 + 0.03, c[2] - 0.25), 0.028, 9.0)
    return [build("haz_teto", g, 38.0)]


def opening(cx, y0, w, h):
    return rect(cx - w / 2, y0, cx + w / 2, y0 + h)


WW, WH, SILL = 0.64, 0.86, 0.86          # the little windows
DW, DH = 0.76, 1.66


def white(seed=0.0, wear=0.25, foot=0.0, splash=0.6):
    """Painted places: near white, for the game to tint, with the dirt and the flaking left in."""
    def col(p):
        a = fbm(p, 2.0, seed)
        k = smooth(0.38, 0.0, p[1] - foot)
        c = mul(WHITE, 0.95 + 0.08 * a)
        c = mix(c, S(0.62, 0.56, 0.46), splash * k * (0.7 + 0.5 * a))
        return worn(c, wear * (0.3 + 1.1 * max(0.0, fbm(p, 1.7, seed + 3)) + 0.6 * k))
    return col


PLINTH = [(0.032, -0.45), (0.032, 0.0), (0.030, 0.36), (0.024, 0.385), (0.010, 0.402), (-0.004, 0.408)]


def plinth(g, P, x0, x1, seed=0.0, wear=0.35):
    if abs(x1 - x0) > 0.05:
        band(g, P, x0, x1, PLINTH, white(seed, wear), seed=seed)


def shutters(g, P, o, seed, wear, open_=(2.94, 2.86), slats=True):
    """A pair of leaves folded back against the wall beside an opening."""
    (x0, y0), (x1, y1) = o[0], o[2]
    w = (x1 - x0) / 2 + 0.005
    for x, sgn, k in ((x0, -1, open_[0]), (x1, 1, open_[1])):
        s0 = len(g.v)
        shutter(g, w, y1 - y0 + 0.01, WHITE, seed + sgn, wear, slats)
        # hung by its own edge: closed it covers half the window, open it has turned by k
        t = math.pi - k
        X = P.x * sgn * math.cos(t) + P.n * math.sin(t)
        Z = np.cross(X, P.y)
        if Z @ P.n < 0:
            Z = -Z
        M = np.stack([X, P.y, Z], axis=1)
        if np.linalg.det(M) < 0:
            # mirrored: turn the faces round again
            pass
        g.move(M, P(x + sgn * 0.012, y0 - 0.005, 0.016), s0)


def bench(g, at, L, yaw=0.0, col=LARCH, seed=0.0):
    s0 = len(g.v)
    beam(g, (-L / 2, 0.36, 0), (L / 2, 0.36, 0), 0.26, 0.045, (0, 0, 1), seed, col)
    for x in (-L / 2 + 0.16, L / 2 - 0.16):
        for z in (-0.085, 0.085):
            rod(g.mat("beam"), (x, 0.345, z * 0.7), (x + 0.03 * np.sign(x), 0.0, z * 1.35), 0.022, 0.018, 8, mul(col, 0.85))
    g.move(rot((0, 1, 0), yaw), at, s0)


def post_wood(g, x, z, y0, y1, seed):
    """A porch post: square foot and head, the shaft between them cut to eight sides and waisted."""
    cc = lambda i, k, p: mix(mul(LARCH, 0.90 + 0.16 * fbm((p[0] * 6, p[1] * 0.8, p[2] * 6), 2, seed)), EARTH, 0.4 * smooth(y0 + 0.30, y0, p[1]))
    H = y1 - y0
    ys = [0, 0.004, 0.34, 0.37, 0.40, 0.44, 0.62, H - 0.62, H - 0.44, H - 0.40, H - 0.37, H - 0.34, H]
    rs = [0.058, 0.062, 0.062, 0.050, 0.058, 0.046, 0.042, 0.040, 0.046, 0.058, 0.050, 0.062, 0.062]
    sq = [1, 1, 1, 1, 0, 0, 0, 0, 0, 0, 1, 1, 1]
    rows = []
    g.mat("beam")
    for y, r, q in zip(ys, rs, sq):
        row = []
        for j in range(16):
            a = TAU * (j + 0.5) / 16
            ca, sa = math.cos(a), math.sin(a)
            m = max(abs(ca), abs(sa))
            oct_ = 1.0 / max(m, (abs(ca) + abs(sa)) * 0.7071)
            k = min(1 / m, 1.30) if q else oct_
            p = np.array([x + ca * k * r, y0 + y, z + sa * k * r])
            row.append(g.vert(p, cc(0, j, p)))
        rows.append(row)
    per = TAU * 0.055 / 16
    s0 = len(g.f)
    for i in range(len(rows) - 1):
        for j in range(16):
            k = (j + 1) % 16
            g.face((rows[i][j], rows[i][k], rows[i + 1][k], rows[i + 1][j]), [(ys[i] + seed, j * per), (ys[i] + seed, (j + 1) * per), (ys[i + 1] + seed, (j + 1) * per), (ys[i + 1] + seed, j * per)])
    g.turn(s0, lambda m: m - np.array([x, m[1], z]))


def brace(g, a, b, sag, seed, w=0.055, t=0.05):
    """A bent bracket between a post and the beam."""
    a, b = np.asarray(a, float), np.asarray(b, float)
    m = (a + b) / 2 + np.array([-(b - a)[1], (b - a)[0], 0]) * sag
    pts = spline([a, m, b], 7)
    tube(g.mat("beam"), pts, w / 2, 8, lambda i, k, p: mul(LARCH, 0.88 + 0.16 * fbm(p, 6, seed)), ry=t / 2, up=(0, 0, 1), square=0.75, caps="flat")


def gable(g, x, sgn, openings, col, seed, z1=HZ, h1=None):
    """The end wall at x (sgn: the way it looks): openings in (z towards +z as a). Reaches from -HZ to z1."""
    P = Plane((x, 0, 0), (0, 0, 1) if sgn < 0 else (0, 0, -1))
    k = 1 if sgn < 0 else -1
    r = 0.055
    ap = RIDGE - 0.13
    out = [(-HZ + r, -0.42), (HZ - r, -0.42), (HZ - r, PLATE - 0.10), (0.0, ap), (-HZ + r, PLATE - 0.10)]
    wall(g, P, out, [[(a * k, b) for a, b in (o if k > 0 else o[::-1])] for o in openings], col, seed=seed, depth=0.21)
    return P, k


def haz(kind):
    g, c, glass = Geo(), Geo(), Geo()
    old = {"a": 0.22, "b": 0.12, "c": 0.62, "d": 0.18, "e": 0.34}[kind]
    seed = {"a": 1.0, "b": 2.0, "c": 3.0, "d": 4.0, "e": 5.0}[kind]
    col = lime({"c": S(0.86, 0.83, 0.75), "d": S(0.84, 0.66, 0.34), "e": S(0.90, 0.88, 0.82)}.get(kind, LIME), seed, 0.0, old, 0.6 if kind != "c" else 1.0, PLATE)
    porch = kind in "ab"
    deep = 0.21                          # how far the openings are dressed from outside; the rest from within
    r = 0.055
    # --- the street gable
    zs = (-1.42, 0.06) if porch else (-0.80, 0.80)
    wins = [opening(z, SILL, WW, WH) for z in zs]
    holes = list(wins)
    if kind == "a":
        holes += [circle(0.0, 3.30, 0.15, 20)]
    elif kind == "d":
        holes += [circle(0.0, 3.05, 0.26, 28)]
    elif not porch:
        holes += [circle(-0.24, 3.02, 0.10, 14), circle(0.24, 3.02, 0.10, 14)]
    if porch:
        door_end = arch(1.62, FLOOR, 2.42, 1.86, 14)
        holes += [door_end]
    if kind == "b":
        P = Plane((-HX, 0, 0), (0, 0, 1))
        wall(g, P, [(-HZ + r, -0.42), (HZ - r, -0.42), (HZ - r, 2.12), (-HZ + r, 2.12)], holes, col, seed=seed, depth=deep)
    else:
        P, _ = gable(g, -HX, -1, holes, col, seed)
    for i, o in enumerate(wins):
        Q = P.at(o[0][0], o[0][1])
        window(g, glass, Q, WW, WH, seed=seed * 3 + i, wear=0.25 + old, style=(0.15, 0.55, 0.9, 0.2, 0.5)["abcde".index(kind)])
        frame_band(c, P, o, 0.075, 0.016, white(seed + i, old + 0.1, -9), seed)
        if kind != "d":
            shutters(c, P, o, seed + i * 3, 0.35 + old, (2.98 - 0.25 * (i % 2) * (kind == "c"), 2.90))
        # a lintel board on the sill
        band(c, P, o[0][0] - 0.11, o[1][0] + 0.11, [(0.0, SILL - 0.105), (0.045, SILL - 0.100), (0.050, SILL - 0.060), (0.020, SILL - 0.045), (-0.002, SILL - 0.035)], white(seed + 5, old, -9), 0.3)
    if porch:
        # the plinth stops at the arch
        plinth(c, P, -HZ - 0.0, 1.60, seed, old + 0.15)
        plinth(c, P, 2.44, HZ, seed, old + 0.15)
        frame_band(c, P, door_end, 0.070, 0.014, white(seed + 9, old, 0.24), seed, open_foot=True)
    else:
        plinth(c, P, -HZ, HZ, seed, old + 0.2)
    if kind == "a":
        frame_band(c, P, circle(0.0, 3.30, 0.15, 20), 0.055, 0.014, white(8, 0.3, -9), 3.0)
        # wooden grate in the attic hole
        for t in (-0.05, 0.05):
            box(g.mat("beam"), P(t, 3.30, -0.12), (0.022, 0.32, 0.022), 0.003, P.M, mul(LARCH, 0.6))
            box(g, P(0, 3.30 + t, -0.13), (0.32, 0.022, 0.022), 0.003, P.M, mul(LARCH, 0.6))
        # a moulding where the gable begins, and the year it was built
        band(c, P, -HZ - 0.02, HZ + 0.02, [(0.0, 2.02), (0.030, 2.045), (0.045, 2.085), (0.045, 2.12), (0.018, 2.145), (-0.002, 2.16)], white(6, 0.25, -9))
    if kind == "b":
        # a boarded gable: the sun rising over the house
        ap = RIDGE - 0.10
        band(c, P, -HZ - 0.05, HZ + 0.05, [(0.0, 2.02), (0.060, 2.05), (0.085, 2.09), (0.085, 2.14), (0.030, 2.17), (-0.03, 2.175)], white(6, 0.25, -9))
        sunrise(g, c, Plane((-HX - 0.020, 2.15, 0), (0, 0, 1)), HZ - 0.02, ap - 2.15)
    if kind == "d":
        # the round window under the gable, a clock's face in it from the platform's end
        frame_band(c, P, circle(0.0, 3.05, 0.26, 28), 0.060, 0.016, white(8, 0.2, -9), 3.0)
        window(g, glass, P.at(-0.26, 2.79), 0.52, 0.52, bars=2, seed=33, wear=0.3, style=0.9, sill=False)
        band(c, P, -HZ - 0.02, HZ + 0.02, [(0.0, 2.02), (0.030, 2.045), (0.045, 2.085), (0.045, 2.12), (0.018, 2.145), (-0.002, 2.16)], white(6, 0.2, -9))
    black = S(0.02, 0.02, 0.02)
    if kind in "ace":
        q = [g.mat("wood").vert(P(a, b, -0.23), black) for a, b in rect(-0.45, 2.85, 0.45, 3.5)]
        s0 = len(g.f)
        g.face(q)
        g.turn(s0, P.n)
    # --- the far gable: an attic door, a small window
    w2 = [opening(-0.9, SILL + 0.10, 0.50, 0.62), opening(0.0, 2.55, 0.66, 0.92)]
    P2, k2 = gable(g, HX, 1, w2, col, seed + 1)
    a0 = [(a * k2, b) for a, b in w2[0][::-1]]
    window(g, glass, P2.at(min(a for a, b in a0), w2[0][0][1]), 0.50, 0.62, bars=2, seed=seed * 5, wear=0.3 + old, style=0.3)
    plank_door(g, P2.at(-0.33, 2.55), 0.66, 0.92, -0.07, seed=seed, n=4)
    plinth(c, P2, -HZ, HZ, seed + 2, old + 0.2)
    # --- the back
    P3 = Plane((0, 0, -HZ), (-1, 0, 0))
    b1, b2 = opening(-2.6, SILL + 0.12, 0.48, 0.58), opening(2.2, SILL + 0.12, 0.48, 0.58)
    wall(g, P3, rect(-HX + r, -0.42, HX - r, PLATE - 0.08), [b1, b2], col, seed=seed + 3, depth=deep)
    for i, o in enumerate((b1, b2)):
        window(g, glass, P3.at(*o[0]), 0.48, 0.58, bars=2, seed=seed * 7 + i, wear=0.3 + old, style=0.5)
    plinth(c, P3, -HX, HX, seed + 4, old + 0.25)
    # --- the front
    if porch:
        P4 = Plane((0, 0, ROOM))
        doors = [opening(-1.75, FLOOR, DW, DH), opening(2.55, FLOOR, DW, DH)]
        wins4 = [opening(-3.55, SILL + 0.05, WW, WH), opening(0.35, SILL + 0.05, WW, WH)]
        wall(g, P4, rect(-HX + 0.02, 0.10, HX - 0.02, roof_y(ROOM) - 0.10), doors + wins4, col, seed=seed + 5, depth=deep)
        for i, o in enumerate(wins4):
            window(g, glass, P4.at(*o[0]), WW, WH, seed=seed * 9 + i, wear=0.25 + old, style=0.2 + 0.4 * i)
            frame_band(c, P4, o, 0.065, 0.014, white(seed + i, old, -9), seed)
            if kind == "b":
                shutters(c, P4, o, seed + 20 + i, 0.3)
        for i, o in enumerate(doors):
            panel_door(c, glass, P4.at(*o[0]), DW, DH, -0.12, WHITE, seed + i, pane=False, wear=0.06 + old * 0.5, style=0.35, what="both" if i else "frame")
            frame_band(c, P4, o, 0.075, 0.014, white(seed + 3 + i, old, 0.24), seed, open_foot=True)
        x = -HX + 0.02
        for o in sorted(doors, key=lambda o: o[0][0]) + [None]:
            e = o[0][0] - 0.03 if o else HX - 0.02
            band(c, P4, x, e, [(0.020, FLOOR - 0.02), (0.020, FLOOR + 0.30), (0.012, FLOOR + 0.318), (-0.002, FLOOR + 0.324)], white(seed + 7, old, FLOOR, 0.4))
            x = o[1][0] + 0.03 if o else 0
        # the porch floor: rammed earth between a stone edge, brick laid on it
        porch_floor(g, seed)
        # the end walls of the porch, on the far side low
        P5 = Plane((HX, 0, 0), (0, 0, -1))
        cap = lime(LIME, 5, 0.0, 0.3, 0.6)
        if kind == "a":
            for x in (-2.45, 0.0, 2.45, HX - 0.10):
                post_wood(g, x, HZ - 0.10, FLOOR, PLATE - 0.20, seed + x)
                for s in (-1, 1):
                    if abs(x + s * 0.4) < HX:
                        brace(g, (x + s * 0.04, PLATE - 0.62, HZ - 0.10), (x + s * 0.42, PLATE - 0.225, HZ - 0.10), 0.12 * -s, seed + s + x)
            beam(g, (-HX - 0.02, PLATE - 0.135, HZ - 0.10), (HX + 0.02, PLATE - 0.135, HZ - 0.10), 0.13, 0.14, (0, 0, 1), 7, LARCH, n=6, warp=0.010)
            for x0, x1 in ((-HX + 0.03, -2.45), (0.0, 2.45), (2.45, HX - 0.10)):
                balustrade(g, x0 + 0.06, x1 - 0.06, HZ - 0.10, FLOOR, seed + x0)
        else:
            for x in (-2.45, 0.0, 2.45, HX - 0.16):
                column(g, c, x, HZ - 0.16, FLOOR, PLATE - 0.20, col, seed + x)
            beam(g, (-HX - 0.02, PLATE - 0.135, HZ - 0.16), (HX + 0.02, PLATE - 0.135, HZ - 0.16), 0.15, 0.14, (0, 0, 1), 7, LARCH, n=6, warp=0.008)
            for x0, x1 in ((-HX + 0.03, -2.45), (0.0, 2.45), (2.45, HX - 0.16)):
                parapet(g, c, x0 + 0.13 * (x0 > -HX + 0.1), x1 - 0.13, HZ - 0.16, FLOOR, col, seed + x0)
    else:
        P4 = Plane((0, 0, HZ))
        door = opening(-0.55, LOW, DW, DH)
        w4 = [opening(1.75, SILL, WW, WH), opening(-3.0, SILL, WW, WH)]
        wall(g, P4, rect(-HX + r, -0.42, HX - r, PLATE - 0.08), [door] + w4, col, seed=seed + 5, depth=deep)
        panel_door(c, glass, P4.at(*door[0]), DW, DH, -0.12, WHITE, seed, pane=False, wear=0.34, style=0.35, what="frame")
        frame_band(c, P4, door, 0.075, 0.014, white(seed + 3, old, 0.2), seed, open_foot=True)
        window(g, glass, P4.at(*w4[0][0]), WW, WH, seed=seed * 9, wear=0.8 if kind == "c" else 0.3, style=0.9 if kind == "c" else 0.4)
        if kind != "d":
            shutters(c, P4, w4[0], seed + 21, 0.8 if kind == "c" else 0.5, (2.95, 2.30 if kind == "c" else 2.9))
        window(g, glass, P4.at(*w4[1][0]), WW, WH, seed=seed * 9 + 1, wear=0.8 if kind == "c" else 0.3, style=0.9 if kind == "c" else 0.4)
        if kind != "c":
            for i, o in enumerate(w4):
                frame_band(c, P4, o, 0.075, 0.016, white(seed + i, old + 0.1, -9), seed)
        if kind == "e":
            shutters(c, P4, w4[1], seed + 23, 0.5, (2.9, 2.95))
        if kind == "d":
            station(g, c, col, seed)
        # boards nailed across the other window
        for i, (y, a) in enumerate(((SILL + 0.14, 0.05), (SILL + 0.42, -0.09), (SILL + 0.70, 0.03)) if kind == "c" else ()):
            p, q = P4(-3.0 - 0.50, y - a * 0.5, 0.022 + 0.004 * i), P4(-3.0 + 0.50, y + a * 0.5, 0.022 + 0.004 * i)
            board(g.mat("beam"), p, q, 0.13, 0.022, (0, 1, 0), lambda t, x, p: mul(S(0.50, 0.43, 0.35), 0.85 + 0.2 * fbm(p, 6)), 0.003, 1, 0.004, i)
            for e in (-0.42, 0.42):
                screw(g.mat("iron"), P4(-3.0 + e, y + a * e, 0.036 + 0.004 * i), P4.n, 0.007, S(0.25, 0.18, 0.13))
        plinth(c, P4, -HX, door[0][0] - 0.02, seed + 6, old + 0.2)
        plinth(c, P4, door[1][0] + 0.02, HX, seed + 6, old + 0.2)
        from epulet import stone
        for q in ((1, 1), (2, 1), (0, 1), (0, -1)):
            stone(g, (door[0][0] + DW / 2, 0.03, HZ + 0.24), (1.10, 0.30, 0.46), None, S(0.60, 0.57, 0.50), 5.0, 0.03, 0.10, face=q, moss=0.35)
    for x, z, a, b in ((-HX, -HZ, (-1, 0, 0), (0, 0, -1)), (HX, -HZ, (1, 0, 0), (0, 0, -1)), (-HX, HZ, (-1, 0, 0), (0, 0, 1)), (HX, HZ, (1, 0, 0), (0, 0, 1))):
        corner(g, (x, 0, z), a, b, PLATE + 0.32, r, col, -0.42, seed=seed + x + z)
    if porch:
        # the gable walls have a thickness where the porch opens
        for x, s in ((-HX, 1), (HX, -1)):
            Q = Plane((x + s * 0.24, 0, 0), (0, 0, -1) if s > 0 else (0, 0, 1))
            sg = -1 if s > 0 else 1
            out = [(sg * ROOM, 0.05), (sg * (HZ - 0.02), 0.05), (sg * (HZ - 0.02), PLATE - 0.08), (sg * ROOM, roof_y(ROOM) - 0.10)]
            hole = [[(sg * a, b) for a, b in door_end]] if s > 0 else []
            if sg < 0:
                out = out[::-1]
                hole = [h[::-1] for h in hole]
            wall(g, Q, out, hole, col, r=0.02, depth=0.03, seed=seed + 8 + s)
            if s < 0 or True:
                e = Plane((x + (0.0 if s > 0 else -0.24), 0, HZ), (1, 0, 0))
                wall(g, e, rect(0.055 if s > 0 else 0.0, -0.42, 0.24 if s > 0 else 0.185, PLATE - 0.08), (), col, seed=seed + 12 + s)
    out = [build("haz_%s" % kind, g, 48.0), build("haz_%s_szin" % kind, c, 48.0), build("haz_%s_uveg" % kind, glass, 30.0, recalc=False)]
    return out


def station(g, c, col, seed):
    """What makes a station of a house: brick quoins at its corners and doors, a moulding under the
    eaves and a roof over the platform on four posts."""
    from epulet import stone
    rnd = np.random.default_rng(12)
    brick = lambda k: mul(mix(CLAY, S(0.42, 0.20, 0.15), 0.4 * rnd.random()), k)
    for sx in (-1, 1):
        for sz in (-1, 1):
            for i in range(17):
                y = 0.36 + i * 0.105
                l, w = (0.30, 0.17) if i % 2 else (0.17, 0.30)
                k = rnd.uniform(0.82, 1.08)
                box(g.mat("cserep"), (sx * (HX - l / 2 + 0.016), y, sz * (HZ + 0.004)), (l, 0.094, 0.026), 0.004, None, lambda q, p, k=k: brick(k))
                box(g, (sx * (HX + 0.004), y, sz * (HZ - w / 2 + 0.016)), (0.026, 0.094, w), 0.004, None, lambda q, p, k=k: brick(k))
    P4 = Plane((0, 0, HZ))
    band(c, P4, -HX - 0.02, HX + 0.02, [(0.0, 1.985), (0.022, 2.0), (0.036, 2.03), (0.036, 2.06), (0.012, 2.08), (-0.002, 2.09)], white(6, 0.2, -9))
    # the platform's roof
    y0, y1, z1 = 1.86, 1.70, HZ + 2.35
    xs = (-4.55, -1.62, 1.62, 4.55)
    for i, x in enumerate(xs):
        post_wood(g, x, z1 - 0.22, 0.02, y1 - 0.055, seed + i)
        beam(g, (x, y0 - 0.02, HZ + 0.03), (x, y1 - 0.02, z1), 0.075, 0.10, (1, 0, 0), i, LARCH)
        for s in (-1, 1):
            if abs(x + s * 0.4) < HX:
                brace(g, (x + s * 0.04, y1 - 0.50, z1 - 0.22), (x + s * 0.40, y1 - 0.12, z1 - 0.22), 0.12 * -s, seed + s + x)
        brace(g, (x, y1 - 0.48, z1 - 0.26), (x, y1 - 0.06, z1 - 0.66), 0.0, seed + x)
    beam(g, (-HX, y1 - 0.075, z1 - 0.22), (HX, y1 - 0.075, z1 - 0.22), 0.10, 0.10, (0, 0, 1), 7, LARCH, n=6, warp=0.008)
    n = 52
    for i in range(n):
        x = -HX + 2 * HX * (i + 0.5) / n
        tone = mul(S(0.50, 0.42, 0.32), rnd.uniform(0.84, 1.1))
        board(g.mat("beam"), (x, y0 + 0.030, HZ + 0.01), (x, y1 + 0.030, z1 + 0.10), 2 * HX / n - 0.004, 0.020, (1, 0, 0), lambda q, a, p, t=tone: mul(t, 0.9 + 0.2 * fbm((p[0] * 9, p[1], p[2] * 1.4), 1.6, seed)), 0.002, 3, 0.002, i)
    # its valance, sawn to points like on every little station
    for i in range(98):
        x = -HX + 0.05 + i * 0.10
        s0 = len(c.f)
        q = [(x - 0.048, y1 + 0.036), (x + 0.048, y1 + 0.036), (x + 0.048, y1 - 0.085), (x, y1 - 0.150), (x - 0.048, y1 - 0.085)]
        cc = white(3, 0.3, -9)
        for z, n_ in ((z1 + 0.118, 1), (z1 + 0.100, -1)):
            f0 = len(c.f)
            c.mat("painted").face([c.vert((a, b, z), cc((a, b, z))) for a, b in q], [(a, b) for a, b in q])
            c.turn(f0, (0, 0, n_))
        loft(c, [[(a, b, z) for a, b in q] for z in (z1 + 0.100, z1 + 0.118)], lambda p, i_, k_: mul(cc(p), 0.8))
        c.turn(len(c.f) - 5, lambda m, x=x: m - np.array([x, y1 - 0.03, z1 + 0.109]))
    band(c, Plane((0, 0, z1 + 0.118)), -HX, HX, [(0.0, y1 + 0.012), (0.012, y1 + 0.016), (0.014, y1 + 0.040), (0.0, y1 + 0.046)], white(5, 0.3, -9), 1.0, mat="painted")


def haz_nad():
    """The fisherman's roof: a thick coat of reed, combed smooth, its ridge tied down with laths."""
    g = Geo()
    rnd = np.random.default_rng(5)
    F, B = slopes(sag=0.10)
    reed = S(0.56, 0.47, 0.32)

    def tone(p, a, b, L):
        k = 0.80 + 0.22 * fbm((p[0] * 7, p[1] * 1.3, p[2] * 1.3), 2.0, 3) + 0.08 * fbm((a * 40, b * 2, 1), 1.0, 5)
        c = mul(mix(reed, S(0.36, 0.33, 0.28), 0.55 * smooth(-0.1, 0.5, fbm(p, 0.7, 8))), k)
        return mix(c, MOSS, 0.55 * smooth(0.10, 0.5, fbm(p, 0.9, 21)) * smooth(1.0, 0.2, b / L))
    TH = 0.20
    for P in (F, B):
        na, nb = 64, 18
        g.mat("szalma")
        rows = []
        for i in range(na + 1):
            row = []
            for j in range(nb + 1):
                a, b = P.W * i / na, P.L * j / nb
                e = min(a, P.W - a)
                lift = TH * (0.72 + 0.28 * smooth(0.0, 0.5, e)) + 0.020 * fbm((a * 2.2, b * 2.6, 0), 1.0, 13) - 0.10 * smooth(0.16, 0.0, b)
                p = P(a, b, lift)
                row.append(g.vert(p, tone(p, a, b, P.L)))
            rows.append(row)
        s0 = len(g.f)
        for i in range(na):
            for j in range(nb):
                g.face((rows[i][j], rows[i + 1][j], rows[i + 1][j + 1], rows[i][j + 1]), [(P.L * (j + dj) / nb, P.W * (i + di) / na) for di, dj in ((0, 0), (1, 0), (1, 1), (0, 1))])
        g.turn(s0, P.n)
        # the cut edge along the eave: thousands of reed ends
        s0 = len(g.f)
        for i in range(na):
            a0, a1 = P.W * i / na, P.W * (i + 1) / na
            q = [P(a0, -0.10, -0.02), P(a1, -0.10, -0.02), P(a1, 0, 0) * 0 + g.v[rows[i + 1][0]], P(a0, 0, 0) * 0 + g.v[rows[i][0]]]
            g.face([g.vert(p, mul(mix(reed, S(0.30, 0.26, 0.20), 0.4 * rnd.random()), 0.72)) for p in q], [(a0, 0), (a1, 0), (a1, 0.2), (a0, 0.2)])
        g.turn(s0, -P.y)
        for i, sg in ((0, -1), (na, 1)):
            s0 = len(g.f)
            for j in range(nb):
                b0, b1 = P.L * j / nb, P.L * (j + 1) / nb
                a = P.W * i / na
                q = [P(a, b0 - (0.10 if j == 0 else 0), -0.02), P(a, b1, -0.02), g.v[rows[i][j + 1]], g.v[rows[i][j]]]
                g.face([g.vert(p, mul(reed, 0.70 + 0.1 * rnd.random())) for p in q], [(b0, 0), (b1, 0), (b1, 0.2), (b0, 0.2)])
            g.turn(s0, P.x * sg)
        under(g, P, 0.0, P.W, -0.018, lambda p: mul(LARCH, 0.55 + 0.25 * fbm((p[0] * 7, p[1], p[2]), 1.5, 3)), "beam", down=True, n=26, m=2)
        rafters(g, P, 40, lo=0.04, hi=1.2)
        # laths over the ridge's cover, pegged down
        for k, b in enumerate((P.L - 0.62, P.L - 0.40)):
            tube(g.mat("beam"), [P(a, b + 0.02 * math.sin(a * 1.7 + k), TH + 0.020) for a in np.linspace(0.10, P.W - 0.10, 24)], 0.016, 6, mul(LARCH, 0.95), caps="flat")
        for a in np.arange(0.35, P.W - 0.2, 0.46):
            tube(g.mat("beam"), [P(a - 0.10, P.L - 0.68, TH + 0.028), P(a + 0.16, P.L - 0.02, TH + 0.045)], 0.013, 6, mul(LARCH, 0.85), caps="flat")
    # the ridge's own roll of reed
    top = [F(a, F.L, TH - 0.01) for a in np.linspace(-0.04, F.W + 0.04, 30)]
    tube(g.mat("szalma"), top, 0.115, 12, lambda i, k, p: mul(reed, 0.82 + 0.2 * fbm((p[0] * 9, p[1] * 9, k), 1.0, 4)), caps="round", ry=0.085, up=(0, 1, 0))
    for x, s in ((-HX - 0.24, 1), (HX + 0.24, -1)):
        for z, y in ((0, RIDGE - 0.24), (HZ - 0.02, PLATE - 0.13), (-HZ + 0.02, PLATE - 0.13)):
            beam(g, (x, y, z), (x + s * 0.5, y, z), 0.12, 0.13, (0, 0, 1), x + z, LARCH)
    chimney(g, (1.15, -0.42), 0.46, 0.46, RIDGE - 0.85, RIDGE + 0.72, 4.0)
    return [build("haz_nad", g, 50.0)]


# ------------------------------------------------------------------ inside

def bent(kind):
    """The rooms: "p" behind a porch, "c" in a house without one. The street room on the left, the kitchen
    in the middle where one comes in, and on the right a store room whose door stays shut."""
    g, c = Geo(), Geo()
    porch = kind == "p"
    y0 = FLOOR if porch else LOW
    x0, x1, z0, z1 = -HX + THICK, HX - THICK, -HZ + THICK, (ROOM if porch else HZ) - THICK
    p1, p2 = ((-2.70, -2.54), (1.62, 1.78)) if porch else ((-2.60, -2.44), (2.95, 3.11))
    r = 0.030

    def col(p):
        # limewash, a darker foot as high as a table with a line drawn over it, soot under the ceiling
        a = fbm(p, 0.9, 4)
        h = p[1] - y0
        k = 0.96 + 0.06 * a
        q = mul(WHITE, k * (0.80 if h < 0.60 else 1.0))
        q = mix(q, S(0.50, 0.44, 0.36), 0.30 * smooth(0.10, 0.0, h) + 0.22 * smooth(0.5, 0.0, CEIL - p[1]) * (0.6 + 0.8 * a))
        return worn(q, 0.10 + 0.25 * max(0.0, fbm(p, 1.6, 9)) * smooth(0.9, 0.0, h))
    mirror = lambda o: [(-a, b) for a, b in o[::-1]]
    front = Plane((0, 0, z1), (-1, 0, 0))
    back = Plane((0, 0, z0))
    street = Plane((x0, 0, 0), (0, 0, -1))
    if porch:
        fo = [opening(-1.75, FLOOR, DW, DH), opening(-3.55, SILL + 0.05, WW, WH), opening(0.35, SILL + 0.05, WW, WH)]
        so = [opening(z, SILL, WW, WH) for z in (-1.42, 0.06)]
    else:
        fo = [opening(-0.55, LOW, DW, DH), opening(1.75, SILL, WW, WH), opening(-3.0, SILL, WW, WH)]
        so = [opening(z, SILL, WW, WH) for z in (-0.80, 0.80)]
    bo = [opening(-2.2, SILL + 0.12, 0.48, 0.58)] + ([] if porch else [opening(2.6, SILL + 0.12, 0.48, 0.58)])
    top = CEIL + 0.02
    # a wall is cut where a partition meets it, so that each room has its own
    cuts = lambda o, a, b: [q for q in o if a < (q[0][0] + q[1][0]) / 2 < b]
    for a, b in ((x0, p1[0]), (p1[1], p2[0])):
        wall(c, front, rect(-b, y0, -a, top), [mirror(q) for q in cuts(fo, a, b)], col, 0.010, 0.40, r, r, seed=2 + a)
        wall(c, back, rect(a, y0, b, top), cuts(bo, a, b), col, 0.010, 0.40, r, r, seed=5 + a)
    wall(c, street, rect(-z1, y0, -z0, top), [mirror(q) for q in so], col, 0.010, 0.40, r, r, seed=8)
    # the doorway between the two rooms, without a leaf
    way = rect(-0.98 if porch else -0.42, y0, -0.18 if porch else 0.38, y0 + 1.66)
    A, B = Plane((p1[0], 0, 0), (0, 0, 1)), Plane((p1[1], 0, 0), (0, 0, -1))
    wall(c, A, rect(z0, y0, z1, top), [way], col, 0.010, 0.40, r, p1[1] - p1[0] - r, seed=11)
    wall(c, B, rect(-z1, y0, -z0, top), [mirror(way)], col, 0.010, 0.40, r, r, seed=12)
    C = Plane((p2[0], 0, 0), (0, 0, 1))
    store = rect(-2.12, y0, -1.46, y0 + 1.50) if porch else rect(1.30, y0, 1.96, y0 + 1.50)
    wall(c, C, rect(z0, y0, z1, top), [store], col, 0.010, 0.40, r, 0.10, seed=13)
    plank_door(g, C.at(store[0][0], store[0][1]), 0.66, 1.50, -0.05, seed=4, n=5)
    # architraves of the doorways, thresholds
    wd = S(0.52, 0.40, 0.28)
    for P, o in ((A, way), (B, mirror(way)), (C, store)):
        a0, a1, h1 = o[0][0], o[1][0], o[2][1]
        for a in (a0 - 0.045, a1 + 0.045):
            beam(g, P(a, y0, 0.010), P(a, h1 + 0.09, 0.010), 0.085, 0.026, P.x, a, wd)
        beam(g, P(a0 - 0.10, h1 + 0.045, 0.012), P(a1 + 0.10, h1 + 0.045, 0.012), 0.090, 0.030, P.y, h1, wd)
    for z, w in ((0, 0),):
        box(g.mat("beam"), ((p1[0] + p1[1]) / 2, y0 + 0.006, (way[0][0] + way[1][0]) / 2), (p1[1] - p1[0] + 0.03, 0.016, way[1][0] - way[0][0]), 0.004, None, mul(wd, 0.9))
    d = fo[0]
    box(g, ((d[0][0] + d[1][0]) / 2, y0 + 0.004, z1 + THICK / 2), (DW, 0.016, THICK), 0.004, None, mul(wd, 0.8))
    # skirting, the drawn line over the dark foot
    def rail_(P, a, b, holes):
        s = a
        for h in sorted(holes) + [(b, b)]:
            if h[0] - s > 0.04:
                board(g.mat("beam"), P(s, y0 + 0.045, 0.012), P(h[0], y0 + 0.045, 0.012), 0.090, 0.018, P.y, lambda q, x, p: mul(wd, 0.85 + 0.2 * fbm(p, 5, 2)), 0.003, 3, 0.0, s)
            s = h[1]
    gap = lambda q: (q[0][0] - 0.09, q[1][0] + 0.09)
    rail_(front, -p1[0], -x0, [])
    rail_(front, -p2[0], -p1[1], [gap(mirror(fo[0]))])
    rail_(back, x0, p1[0], [])
    rail_(back, p1[1], p2[0], [])
    rail_(street, -z1, -z0, [])
    rail_(A, z0, z1, [gap(way)])
    rail_(B, -z1, -z0, [gap(mirror(way))])
    rail_(C, z0, z1, [gap(store)])
    # the floor: wide boards, trodden pale where one walks
    n = int(round((z1 - z0) / 0.165))
    rnd = np.random.default_rng(6)
    dw = (z1 - z0) / n
    for i in range(n):
        z = z0 + dw * (i + 0.5)
        tone = mul(S(0.50, 0.37, 0.25), rnd.uniform(0.82, 1.08))
        s = x0 + rnd.uniform(-1.2, 0.0)
        while s < p2[0]:
            e = min(s + rnd.uniform(2.4, 3.6), p2[0])
            if e - max(s, x0) > 0.1:
                worn_ = lambda q, x, p, t=tone: mul(mix(t, S(0.66, 0.55, 0.42), 0.35 * math.exp(-((p[0] - (d[0][0] + d[1][0]) / 2) / 0.9) ** 2)), 0.88 + 0.2 * fbm((p[0] * 1.5, p[2] * 12, 0), 1.5, 3))
                board(g.mat("wood"), (max(s, x0) + 0.001, y0 - 0.014, z), (e - 0.002, y0 - 0.014, z), dw - 0.004, 0.028, (0, 0, 1), worn_, 0.0025, 2, 0.0, i)
            s = e
    # the ceiling: boards on beams, and the big one the others lie on
    n = 46
    for i in range(n):
        x = x0 + (p2[0] - x0) * (i + 0.5) / n
        tone = mul(S(0.46, 0.34, 0.22), rnd.uniform(0.80, 1.05))
        s0 = len(g.f)
        w = (p2[0] - x0) / n / 2 - 0.002
        q = [(x - w, CEIL, z0), (x + w, CEIL, z0), (x + w, CEIL, z1), (x - w, CEIL, z1)]
        g.mat("beam").face([g.vert(p, mul(tone, 0.9 + 0.2 * fbm(p, 3, 2))) for p in q], [(p[2], p[0]) for p in q])
        g.turn(s0, (0, -1, 0))
    s0 = len(g.f)
    q = [(x0, CEIL + 0.012, z0), (p2[0], CEIL + 0.012, z0), (p2[0], CEIL + 0.012, z1), (x0, CEIL + 0.012, z1)]
    g.face([g.vert(p, S(0.05, 0.04, 0.03)) for p in q], [(p[2], p[0]) for p in q])
    g.turn(s0, (0, -1, 0))
    for i, x in enumerate(np.arange(x0 + 0.45, p2[0] - 0.1, 0.92)):
        if min(abs(x - p1[0]), abs(x - p1[1])) > 0.10:
            beam(g, (x, CEIL - 0.05, z0), (x, CEIL - 0.05, z1), 0.085, 0.10, (1, 0, 0), i, S(0.40, 0.29, 0.19), n=3, warp=0.004)
    zm = -0.62 if porch else -0.30
    for a, b in ((x0, p1[0]), (p1[1], p2[0])):
        beam(g, (a, CEIL - 0.165, zm), (b, CEIL - 0.165, zm), 0.15, 0.13, (0, 0, 1), a, S(0.40, 0.29, 0.19), n=6, warp=0.006)
    return [build("haz_bent_" + kind, g, 45.0), build("haz_bent_%s_szin" % kind, c, 48.0)]


def haz_ajto():
    """The leaf of a front door, white for the game to paint. It turns round the origin, inwards by +y."""
    g = Geo()
    panel_door(g, None, Plane((-0.066, 0, 0.124)), DW, DH, -0.12, WHITE, 3, pane=False, wear=0.16, what="leaf")
    return [build("haz_ajto", g, 45.0)]


def belul():
    return bent("p") + bent("c") + haz_ajto()


def porch_floor(g, seed):
    rnd = np.random.default_rng(abs(int(seed)) + 70)
    z0, z1 = ROOM, HZ + 0.02
    # bricks on their flat, two by two
    x = -HX + 0.24
    k = 0
    while x < HX - 0.02:
        for j in range(5):
            z = z0 + (z1 - 0.22 - z0) * (j + 0.5) / 5
            w, d = 0.262, (z1 - 0.22 - z0) / 5
            if (k + j) % 2 == 0:
                for i in (-1, 1):
                    box(g.mat("cserep"), (x + 0.131, FLOOR - 0.022 + rnd.normal(0, 0.0016), z + i * d / 4), (w - 0.006, 0.05, d / 2 - 0.005), 0.005, rot((0, 1, 0), rnd.normal(0, 0.006)), mul(mix(CLAY, S(0.42, 0.30, 0.24), 0.35 + 0.4 * rnd.random()), rnd.uniform(0.7, 1.0)))
            else:
                for i in (-1, 1):
                    box(g.mat("cserep"), (x + 0.131 + i * w / 4, FLOOR - 0.022 + rnd.normal(0, 0.0016), z), (w / 2 - 0.005, 0.05, d - 0.006), 0.005, rot((0, 1, 0), rnd.normal(0, 0.006)), mul(mix(CLAY, S(0.42, 0.30, 0.24), 0.35 + 0.4 * rnd.random()), rnd.uniform(0.7, 1.0)))
        x += 0.262
        k += 1
    from epulet import stone
    x = -HX
    while x < HX - 0.05:
        w = min(rnd.uniform(0.55, 0.95), HX - x)
        if HX - x - w < 0.3:
            w = HX - x
        stone(g, (x + w / 2, FLOOR - 0.165, z1 - 0.08), (w - 0.012, 0.35, 0.28), None, S(0.62, 0.59, 0.52), x + 3.0, 0.03, 0.10, face=(1, 1), moss=0.35)
        stone(g, (x + w / 2, FLOOR - 0.165, z1 - 0.08), (w - 0.012, 0.33, 0.28), None, S(0.62, 0.59, 0.52), x + 3.0, 0.03, 0.10, face=(2, 1), moss=0.7)
        x += w
    # a step up from the yard
    stone(g, (-1.22, 0.02, z1 + 0.22), (1.15, 0.20, 0.36), None, S(0.60, 0.57, 0.50), 5.0, 0.05, face=(1, 1), moss=0.4)
    stone(g, (-1.22, 0.02, z1 + 0.22), (1.15, 0.19, 0.36), None, S(0.60, 0.57, 0.50), 5.0, 0.05, face=(2, 1), moss=0.7)


def balustrade(g, x0, x1, z, y0, seed):
    """Boards sawn to a pattern between two rails."""
    y1 = y0 + 0.60
    for y in (y0 + 0.09, y1 - 0.02):
        beam(g, (x0, y, z), (x1, y, z), 0.055, 0.045, (0, 0, 1), seed + y, LARCH)
    n = int(round((x1 - x0) / 0.125))
    w = 0.050
    prof = [(1.0, 0.0), (1.0, 0.09), (0.60, 0.13), (0.45, 0.17), (0.80, 0.215), (1.0, 0.255), (0.80, 0.295), (0.45, 0.34), (0.60, 0.38), (1.0, 0.42), (1.0, 0.485)]
    for i in range(n):
        x = x0 + (x1 - x0) * (i + 0.5) / n
        out = [(k * w, y) for k, y in prof] + [(-k * w, y) for k, y in prof[::-1]]
        tone = mul(LARCH, 0.86 + 0.24 * abs(math.sin(i * 7.3 + seed)))
        loops = [[(x + a, y0 + 0.10 + b, z + d) for a, b in out] for d in (-0.011, 0.011)]
        s0 = len(g.f)
        loft(g.mat("beam"), loops, lambda p, i, k, t=tone: mul(t, 0.9 + 0.2 * fbm(p, 9, seed)), uv=lambda i, k: (k * 0.05, i * 0.02))
        g.turn(s0, lambda m, x=x: m - np.array([x, m[1], z]))
        for d, sg in ((-0.011, -1), (0.011, 1)):
            s0 = len(g.f)
            for k in range(len(prof) - 1):
                (a0, b0), (a1, b1) = prof[k], prof[k + 1]
                q = [g.vert((x + a * w, y0 + 0.10 + b, z + d), mul(tone, 0.9 + 0.2 * fbm((x + a * w, b, d), 9, seed))) for a, b in ((-a0, b0), (a0, b0), (a1, b1), (-a1, b1))]
                g.face(q, [(b0 + i * 0.37, -a0 * w), (b0 + i * 0.37, a0 * w), (b1 + i * 0.37, a1 * w), (b1 + i * 0.37, -a1 * w)])
            g.turn(s0, (0, 0, sg))


def column(g, c, x, z, y0, y1, col, seed):
    """A stout round column, square at foot and head."""
    H = y1 - y0
    prof = [(0.150, 0.60), (0.150, 0.64), (0.142, 0.66), (0.146, 1.0), (0.139, H - 0.24), (0.150, H - 0.215), (0.150, H - 0.18), (0.135, H - 0.165), (0.135, H - 0.12)]
    s0 = len(g.f)
    lathe(g.mat("vakolat"), prof, 20, lambda t, k, p: col(np.array([x, y0, z]) + p), (x, y0, z), close=False, uv=lambda t, k: (t * 0.14 + seed, prof[min(k, len(prof) - 1)][1]))
    g.turn(s0, lambda m: m - np.array([x, m[1], z]))
    for h0, h1, w in ((-0.05, 0.60, 0.33), (H - 0.12, H, 0.34)):
        for u, n in (((1, 0, 0), (0, 0, 1)), ((0, 0, -1), (1, 0, 0)), ((-1, 0, 0), (0, 0, -1)), ((0, 0, 1), (-1, 0, 0))):
            P = Plane(np.array([x, y0 + h0, z]) + np.array(n) * w / 2 - np.array(u) * w / 2, u)
            wall(g, P, rect(0.018, 0, w - 0.018, h1 - h0), (), col, 0.004, 0.2, seed=seed)
        for sx in (-1, 1):
            for sz in (-1, 1):
                corner(g, (x + sx * w / 2, 0, z + sz * w / 2), (sx, 0, 0), (0, 0, sz), h1 - h0, 0.018, col, y0 + h0, 3, seed)
        for y, up in ((y0 + h1, 1), (y0 + h0, -1)):
            s0 = len(g.f)
            g.mat("vakolat").face([g.vert((x + a, y, z + b), col((x + a, y, z + b))) for a, b in rect(-w / 2, -w / 2, w / 2, w / 2)], [(a, b) for a, b in rect(-w / 2, -w / 2, w / 2, w / 2)])
            g.turn(s0, (0, up, 0))


def parapet(g, c, x0, x1, z, y0, col, seed):
    t, h = 0.17, 0.56
    for s in (1, -1):
        P = Plane((x0 if s > 0 else x1, y0 - 0.05, z + s * t / 2), (s, 0, 0))
        wall(g, P, rect(0, 0, x1 - x0, h + 0.05), (), col, 0.006, 0.3, seed=seed + s)
    cc = lambda q, x, p: mul(LARCH, 0.92 + 0.18 * fbm((p[0], p[1] * 5, p[2] * 9), 1.6, seed))
    board(g.mat("beam"), (x0 - 0.01, y0 + h + 0.018, z), (x1 + 0.01, y0 + h + 0.018, z), t + 0.07, 0.036, (0, 0, 1), cc, 0.005, 3, 0.002, seed)


def sunrise(g, c, P, w, h):
    """The boarded gable of the old Szeged houses: rays of a sun rising from the middle of its foot."""
    rnd = np.random.default_rng(8)
    n = 15
    R0, R1 = 0.62, 0.70
    edge = lambda t: 1.0 / max(1e-6, math.sin(t) / h + abs(math.cos(t)) / w)
    ang = np.linspace(0, math.pi, n + 1)
    for i in range(n):
        a0, a1 = ang[i] + 0.004, ang[i + 1] - 0.004
        tone = mul(LARCH if i % 2 else S(0.55, 0.44, 0.33), rnd.uniform(0.86, 1.06))
        z = 0.012 + 0.006 * (i % 2)
        m = 5
        rows = []
        g.mat("beam")
        apex = math.pi / 2
        ts = list(np.linspace(a0, a1, m))
        if a0 < apex < a1:
            ts[m // 2] = apex
        for k in range(2):
            rows.append([g.vert(P(math.cos(t) * r_, math.sin(t) * r_, z), mul(tone, 0.92 + 0.14 * fbm((t * 9, k, 0), 2))) for t, r_ in ((t, R1 if k == 0 else edge(t) - 0.03) for t in ts)])
        s0 = len(g.f)
        for j in range(m - 1):
            t = (a0 + a1) / 2
            uv = [((R1 if k == 0 else 2.0) + i * 0.7, (ts[q] - t) * (R1 if k == 0 else 2.0)) for k, q in ((0, j), (0, j + 1), (1, j + 1), (1, j))]
            g.face((rows[0][j], rows[0][j + 1], rows[1][j + 1], rows[1][j]), uv)
        g.turn(s0, P.n)
        # each ray stands a finger off the next: its long edges
        for t, sg in ((a0, -1), (a1, 1)):
            s0 = len(g.f)
            p = [P(math.cos(t) * R1, math.sin(t) * R1, z), P(math.cos(t) * (edge(t) - 0.03), math.sin(t) * (edge(t) - 0.03), z)]
            q = [p_ - P.n * 0.02 for p_ in p]
            g.face([g.vert(v, mul(tone, 0.7)) for v in (p[0], p[1], q[1], q[0])], [(0, 0), (1.5, 0), (1.5, 0.02), (0, 0.02)])
            side = P.x * -math.sin(t) * sg + P.y * math.cos(t) * sg
            g.turn(s0, side)
    # the sun itself: a rim of scallops and a dark hole behind a carved rosette
    out = [(math.cos(t) * (R1 + 0.055 * abs(math.sin(t * 7.5))), math.sin(t) * (R1 + 0.055 * abs(math.sin(t * 7.5)))) for t in np.linspace(0, math.pi, 61)]
    half_disc(c, P, out, 0.034, white(3, 0.3, -9), 0.026)
    half_disc(g, P, [(math.cos(t) * 0.50, 0.03 + math.sin(t) * 0.50) for t in np.linspace(0, math.pi, 25)], 0.036, lambda p: S(0.03, 0.03, 0.03), 0.001, "wood")
    for i in range(7):
        t = math.pi * (i + 0.5) / 7
        pts = [P(0, 0.03, 0.045), P(math.cos(t) * 0.26, 0.03 + math.sin(t) * 0.26, 0.048), P(math.cos(t) * 0.505, 0.03 + math.sin(t) * 0.505, 0.044)]
        tube(c.mat("painted"), pts, [0.018, 0.034, 0.014], 6, white(4, 0.3, -9)(P(0, 1)), ry=0.012, up=P.n, caps="flat")
    out = [(math.cos(t) * 0.15, math.sin(t) * 0.15) for t in np.linspace(0, math.pi, 17)]
    half_disc(c, P, out, 0.058, white(5, 0.3, -9), 0.02)
    # a skin behind the boards
    s0 = len(g.f)
    g.mat("wood").face([g.vert(P(a, b, -0.012), S(0.05, 0.04, 0.03)) for a, b in ((-w, 0), (w, 0), (0, h))])
    g.turn(s0, P.n)


def half_disc(g, P, out, z, col, t, mat="painted"):
    s0 = len(g.f)
    g.mat(mat)
    c = g.vert(P(0, 0, z), col(P(0, 0, z)))
    row = [g.vert(P(a, b, z), col(P(a, b, z))) for a, b in out]
    low = [g.vert(P(a, b, z - t), mul(col(P(a, b, z)), 0.7)) for a, b in out]
    for i in range(len(out) - 1):
        g.face((c, row[i], row[i + 1]), [(0, 0), out[i], out[i + 1]])
    g.turn(s0, P.n)
    s0 = len(g.f)
    for i in range(len(out) - 1):
        g.face((row[i], low[i], low[i + 1], row[i + 1]), [(i * 0.03, 0), (i * 0.03, t), (i * 0.03 + 0.03, t), (i * 0.03 + 0.03, 0)])
    o = P(0, 0, z)
    g.turn(s0, lambda m: m - o)


def hazak():
    out = haz_teto() + haz_nad()
    for k in "abcde":
        out += haz(k)
    return out


# ------------------------------------------------------------------ the shop

BX, BZ, BP = 4.95, 2.95, 2.98            # half its length and width, and the height of its walls
B_RIDGE = BP + BZ * 0.80


def bolt():
    g, c, glass, t = Geo(), Geo(), Geo(), Geo()
    warm = S(0.90, 0.80, 0.60)
    col = lime(warm, 21.0, 0.0, 0.22, 0.7, BP)
    trim = lime(S(0.93, 0.90, 0.83), 23.0, 0.0, 0.18, 0.4, BP)
    r = 0.055
    # --- the front: a double door between two shop windows
    F = Plane((0, 0, BZ))
    door = opening(0.0, 0.16, 1.12, 1.78)
    rear = opening(2.40, 0.16, 0.86, 1.72)
    show = [rect(-3.75, 0.72, -1.55, 1.92), rect(1.55, 0.72, 3.75, 1.92)]
    wall(g, F, rect(-BX + r, -0.45, BX - r, BP + 0.02), [door] + show, col, depth=0.20, seed=21)
    for o in [door] + show:
        frame_band(g, F, o, 0.10, 0.024, trim, 21, open_foot=o is door)
    for k in (0, 1):
        s0, s1 = len(c.v), len(glass.v)
        panel_door(c, glass, F.at(door[0][0] + 0.56 * k, 0.16), 0.56, 1.78, -0.10, WHITE, 3.0 + k, True, 0.12, 0.9, hand=-k, posts=(k == 0, k == 1))
    for i, o in enumerate(show):
        shop_window(g, c, glass, F, o, i)
    # corner strips and a cornice, as on the better houses of 1910
    for x in (-BX + 0.20, BX - 0.20):
        for y in np.arange(0.62, BP - 0.35, 0.31):
            box(g.mat("vakolat"), F(x, y + 0.13, 0.012), (0.36, 0.255, 0.05), 0.014, None, lambda l, p: trim(p))
    P2 = [(0.0, BP - 0.30), (0.030, BP - 0.28), (0.040, BP - 0.21), (0.075, BP - 0.17), (0.085, BP - 0.10), (0.050, BP - 0.07), (-0.002, BP - 0.05)]
    sides = [(F, -BX, BX), (Plane((BX, 0, 0), (0, 0, -1)), -BZ, BZ), (Plane((-BX, 0, 0), (0, 0, 1)), -BZ, BZ), (Plane((0, 0, -BZ), (-1, 0, 0)), -BX, BX)]
    for i, (P, a, b) in enumerate(sides):
        band(g, P, a - 0.05, b + 0.05, P2, trim, 0.4, seed=i)
        cuts = [(a, b)] if i in (1, 2) else [(a, rear[0][0] - 0.10), (rear[1][0] + 0.10, b)] if i else [(a, door[0][0] - 0.03), (door[1][0] + 0.03, b)]
        for q0, q1 in cuts:
            band(g, P, q0, q1, [(0.045, -0.45), (0.045, 0.44), (0.030, 0.475), (-0.004, 0.485)], lambda p: worn(mul(S(0.47, 0.44, 0.40), 0.9 + 0.2 * fbm(p, 2, 4)), 0.25 + 0.3 * smooth(0.35, 0.0, p[1])), 0.4, seed=i + 3)
    # --- the other walls
    ap = B_RIDGE - 0.12
    for i, (P, a, b) in enumerate(sides[1:]):
        if i < 2:
            sg = 1 if i == 1 else -1
            w = [opening(-0.9, 0.95, WW, WH), opening(1.1, 0.95, WW, WH)] + [circle(0, BP + 0.75, 0.16, 18)]
            wall(g, P, [(-BZ + r, -0.45), (BZ - r, -0.45), (BZ - r, BP - 0.02), (0, ap), (-BZ + r, BP - 0.02)], w, col, seed=22 + i)
            for j, o in enumerate(w[:2]):
                window(g, glass, P.at(*o[0]), WW, WH, seed=30 + i * 3 + j, wear=0.4, style=0.4)
                frame_band(g, P, o, 0.075, 0.016, trim, 30 + j)
            q = [g.mat("wood").vert(P(x, y, -0.2), S(0.02, 0.02, 0.02)) for x, y in rect(-0.3, BP + 0.5, 0.3, BP + 1.0)]
            s0 = len(g.f)
            g.face(q)
            g.turn(s0, P.n)
        else:
            w = [rear, opening(-2.2, 1.15, 0.5, 0.6)]
            wall(g, P, rect(-BX + r, -0.45, BX - r, BP + 0.02), w, col, seed=25)
            plank_door(g, P.at(*w[0][0]), 0.86, 1.72, -0.08, S(0.40, 0.47, 0.42), 5, 6, True, 0.30)
            frame_band(g, P, w[0], 0.10, 0.050, trim, 27, open_foot=True)
            back_steps(g, P, 2.40)
            window(g, glass, P.at(*w[1][0]), 0.5, 0.6, bars=2, seed=41, wear=0.5, style=0.9)
    for x, z, a, b in ((-BX, -BZ, (-1, 0, 0), (0, 0, -1)), (BX, -BZ, (1, 0, 0), (0, 0, -1)), (-BX, BZ, (-1, 0, 0), (0, 0, 1)), (BX, BZ, (1, 0, 0), (0, 0, 1))):
        corner(g, (x, 0, z), a, b, BP + 0.47, r, col, -0.45, seed=x + z)
    # the steps up to the door, worn hollow in the middle
    for i, (w, d, y) in enumerate(((1.9, 0.72, 0.0), (1.55, 0.36, 0.135))):
        for f in ((1, 1), (2, 1)):
            stone(g, (0, y - 0.06, BZ + 0.05 + d / 2), (w, 0.26, d), None, S(0.62, 0.60, 0.54), 8.0 + i, 0.02, 0.10, face=f, moss=0.3)
    # the board over the door, and the bulb that lights it
    B = F.at(0, 2.02, 0.03)
    for i in range(2):
        board(g.mat("fal"), B(-1.95, 0.105 + 0.20 * i, 0.025), B(1.95, 0.105 + 0.20 * i, 0.025), 0.196, 0.030, (0, 1, 0), lambda q, x, p: mul(S(0.13, 0.26, 0.20), 0.9 + 0.2 * fbm(p, 4, 2)), 0.004, 3, 0.0, i, wear=0.35)
    for x in (-1.98, 1.98):
        board(g.mat("fal"), B(x, -0.01, 0.028), B(x, 0.42, 0.028), 0.05, 0.045, (1, 0, 0), S(0.80, 0.70, 0.44), 0.004, 1, wear=0.4)
    for y in (-0.012, 0.422):
        board(g.mat("fal"), B(-2.0, y, 0.028), B(2.0, y, 0.028), 0.05, 0.045, (0, 1, 0), S(0.80, 0.70, 0.44), 0.004, 2, wear=0.4)
    sign_ = Geo().mat("tabla_bolt")
    q = [sign_.vert(B(x, y, 0.0425)) for x, y in rect(-1.72, 0.045, 1.72, 0.365)]
    sign_.face(q, [(0, 0), (1, 0), (1, 1), (0, 1)])
    sign_.turn(0, B.n)
    # the awning over the left window: a tin of stripes faded by forty summers
    awning(g, F, -3.95, -1.35, 2.10, 0.95)
    # --- the roof
    W, ey = 2 * (BX + 0.38), BP - 0.36 * 0.80
    d = np.array([0.0, B_RIDGE - ey, -(BZ + 0.36)])
    L = float(np.linalg.norm(d))
    A = Slope((-BX - 0.38, ey, BZ + 0.36), (1, 0, 0), d, W, L, 0.04)
    Z = Slope((BX + 0.38, ey, -BZ - 0.36), (-1, 0, 0), d * (1, 1, -1), W, L, 0.04)
    for i, P in enumerate((A, Z)):
        tiles(t, P, 31 + i, moss=0.30 + 0.35 * i, old=0.75)
        under(t, P, 0.02, W - 0.02, 0.004)
        under(t, P, 0.03, W - 0.03, -0.018, lambda p: mul(LARCH, 0.55 + 0.25 * fbm((p[0] * 7, p[1], p[2]), 1.5, 3)), "beam", down=True, n=26, m=2)
        rafters(t, P, 90 * i, hi=1.0)
        for a in (-0.012, W + 0.012):
            pts = [P(a, b, -0.045) for b in np.linspace(-0.10, L + 0.03, 9)]
            for q0, q1 in zip(pts, pts[1:]):
                board(t.mat("beam"), q0, q1 + unit(q1 - q0) * 0.003, 0.155, 0.024, P.n, lambda q, x, p: mul(S(0.30, 0.36, 0.30), 0.9 + 0.2 * fbm(p, 3, 4)), 0.003, 0, seed=a)
    ridge(t, [A(a, L, 0.012) for a in np.linspace(0, W, 25)], seed=5)
    for z, sgn in ((BZ + 0.415, 1), (-BZ - 0.415, -1)):
        gutter(t, (-BX - 0.36, ey - 0.045, z), (BX + 0.36, ey - 0.115, z), (0, 0, sgn), seed=z)
        downpipe(t, (BX + 0.16, ey - 0.16, z), (BX - 0.10, 0.0, sgn * (BZ + 0.09)), (-0.10 * 0, 0, -sgn * (abs(z) - BZ - 0.09)), seed=z)
    chimney(t, (-2.4, -0.55), 0.52, 0.52, B_RIDGE - 0.9, B_RIDGE + 0.55, 6.0)
    return [build("bolt", g, 48.0), build("bolt_szin", c, 48.0), build("bolt_uveg", glass, 30.0, recalc=False), build("bolt_teto", t, 38.0), build("bolt_felirat", sign_, 30.0, recalc=False)]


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


def awning(g, F, x0, x1, y, out):
    """Canvas on an iron frame, sagging between its bars, with a scalloped edge."""
    n, m = 40, 6
    drop = 0.42
    red, cream = S(0.62, 0.17, 0.12), S(0.87, 0.82, 0.69)
    g.mat("canvas")
    for side in (1, -1):
        s0 = len(g.f)
        rows = []
        for i in range(n + 1):
            x = x0 + (x1 - x0) * i / n
            bar = abs(math.sin(math.pi * 3 * i / n))
            row = []
            for j in range(m + 3):
                k = min(j / m, 1.0)
                q = F(x, y - drop * k - 0.030 * bar * math.sin(math.pi * k), 0.02 + out * k)
                if j == m + 1:
                    q = q - np.array([0, 0.070, 0])
                if j == m + 2:
                    q = q - np.array([0, 0.095 + 0.040 * abs(math.sin(math.pi * i / 2.0 * 0.5)), 0])
                q = q - (np.array([0, 0.003, 0]) if side < 0 else 0)
                stripe = red if (i // 4) % 2 == 0 else cream
                row.append(g.vert(q, mul(stripe, (0.80 + 0.22 * fbm(q, 3, 2)) * (0.62 if side < 0 else 1.0))))
            rows.append(row)
        for i in range(n):
            stripe = red if (i // 4) % 2 == 0 else cream
            for j in range(m + 2):
                g.face((rows[i][j], rows[i + 1][j], rows[i + 1][j + 1], rows[i][j + 1]), [((i + a) * (x1 - x0) / n, (j + b) * 0.16) for a, b in ((0, 0), (1, 0), (1, 1), (0, 1))])
        g.turn(s0, np.array([0, 0.8, 0]) * side + F.n * 0.6 * side)
    for x in np.linspace(x0 + 0.01, x1 - 0.01, 4):
        tube(g.mat("black"), [F(x, y, 0.0), F(x, y - drop, 0.02 + out)], 0.010, 6, S(0.10, 0.10, 0.10), caps="flat")
        if x in (x0 + 0.01, x1 - 0.01) or True:
            tube(g, [F(x, y - drop - 0.45, 0.0), F(x, y - drop, 0.0 + out)], 0.008, 6, S(0.10, 0.10, 0.10), caps="flat")
    tube(g, [F(x0, y - drop, 0.02 + out), F(x1, y - drop, 0.02 + out)], 0.010, 6, S(0.10, 0.10, 0.10), caps="flat")


# ------------------------------------------------------------------ the street

def oszlop():
    g = Geo()
    H = 5.6
    pole = S(0.40, 0.335, 0.265)
    # a concrete foot, the pole bolted to it
    beam_col = lambda l, p: mix(mul(S(0.58, 0.565, 0.53), 0.9 + 0.2 * fbm(p, 5)), MOSS, 0.35 * smooth(0.6, 0.0, p[1]) * smooth(-0.1, 0.4, fbm(p, 3, 2)))
    box(g.mat("ko"), (0.0, 0.42, -0.135), (0.17, 1.75, 0.13), 0.014, None, beam_col)
    for y in (0.62, 1.10):
        for t in (0, 1):
            lathe(g.mat("iron"), [(0.115, -0.018 + y), (0.121, -0.018 + y), (0.121, 0.018 + y), (0.115, 0.018 + y)], 18, S(0.26, 0.20, 0.16), (0, 0, -0.045), sz=1.42)
    n = 15
    pts = [(0.010 * math.sin(i * 0.9), 0.10 + (H - 0.10) * i / n, 0.008 * math.cos(i * 1.3)) for i in range(n + 1)]
    tube(g.mat("beam"), pts, [0.095 - 0.030 * i / n for i in range(n + 1)], 14, lambda i, k, p: mul(mix(pole, S(0.30, 0.31, 0.28), 0.3 * smooth(-0.2, 0.4, fbm((p[0] * 9, p[1] * 0.7, p[2] * 9), 2))), 0.92 + 0.2 * fbm((p[0] * 14, p[1], p[2] * 14), 2, 3)), caps="flat")
    lathe(g.mat("lemez"), [(0.0, H + 0.055), (0.080, H + 0.005), (0.084, H - 0.010), (0.0, H - 0.005)], 16, worn(TIN, 0.4), (pts[-1][0], 0, pts[-1][2]))
    # the cross arm and its porcelain: a part of its own, turned to where the wires go
    k = Geo()
    lathe(k.mat("iron"), [(0.071, -0.016), (0.077, -0.016), (0.077, 0.016), (0.071, 0.016)], 16, S(0.2, 0.17, 0.15), (pts[-2][0], H - 0.42, pts[-2][2]))
    beam(k, (-0.52, H - 0.42, 0.085), (0.52, H - 0.42, 0.085), 0.085, 0.075, (0, 1, 0), 4.0, pole)
    for s in (-1, 1):
        tube(k.mat("iron"), [(s * 0.36, H - 0.45, 0.080), (0, H - 0.82, 0.072)], 0.009, 6, S(0.20, 0.17, 0.15), caps="flat")
    for x in (-0.46, -0.22, 0.22, 0.46):
        rod(k.mat("iron"), (x, H - 0.38, 0.085), (x, H - 0.28, 0.085), 0.007, None, 8, S(0.2, 0.17, 0.15))
        lathe(k.mat("glaze"), [(0.0, 0.0), (0.030, 0.002), (0.034, 0.012), (0.026, 0.028), (0.028, 0.040), (0.030, 0.048), (0.018, 0.058), (0.022, 0.070), (0.020, 0.080), (0.0, 0.084)], 14, S(0.86, 0.84, 0.77), (x, H - 0.31, 0.085), close=False)
    # the lamp's arm, bent like a crook
    arm = spline([(0.0, H - 1.55, 0.07), (0.0, H - 1.05, 0.30), (0.0, H - 0.92, 0.78), (0.0, H - 1.06, 1.12), (0.0, H - 1.16, 1.18)], 26)
    tube(g.mat("black"), arm, 0.017, 8, worn(S(0.18, 0.22, 0.19), 0.25), caps="flat")
    tube(g, [(0.0, H - 1.95, 0.075), (0.0, H - 1.02, 0.52)], 0.011, 8, worn(S(0.18, 0.22, 0.19), 0.25), caps="flat")
    tube(g.mat("rubber"), spline([(0.0, H - 0.40, 0.09), (0.05, H - 0.85, 0.14), (0.03, H - 1.0, 0.40), (0.0, H - 0.90, 0.75)], 18), 0.006, 6, S(0.06, 0.06, 0.06), caps="flat")
    for y in (H - 1.55, H - 1.95):
        lathe(g.mat("iron"), [(0.082, -0.014), (0.088, -0.014), (0.088, 0.014), (0.082, 0.014)], 16, S(0.2, 0.17, 0.15), (0, y, 0))
    # a tin number, and the lightning no child is to touch
    box(g.mat("painted_steel"), (0.0, 1.55, 0.093), (0.085, 0.11, 0.002), 0.001, None, S(0.82, 0.72, 0.20))
    zig = [(0.010, 0.040), (-0.012, 0.002), (0.004, 0.004), (-0.008, -0.036), (0.018, 0.012), (0.002, 0.010), (0.022, 0.040)]
    s0 = len(g.f)
    g.mat("plastic").face([g.vert((x, 1.55 + y, 0.0945), S(0.10, 0.08, 0.08)) for x, y in zig])
    g.turn(s0, (0, 0, 1))
    b = Geo()
    c = np.array([0.0, H - 1.16, 1.18])
    prof = [(0.020, 0.030), (0.045, 0.026), (0.052, -0.030), (0.075, -0.050), (0.215, -0.105), (0.222, -0.112), (0.218, -0.114), (0.072, -0.060), (0.045, -0.040)]
    lathe(b.mat("painted_steel"), prof, 32, lambda t, k, p: worn(S(0.16, 0.27, 0.22), 0.25) if k < 6 else worn(S(0.90, 0.89, 0.83), 0.12), c, close=False)
    b.f = [f[::-1] for f in b.f]
    b.uv = [u[::-1] if u is not None else None for u in b.uv]
    e = Geo()
    blob(e.mat("izzo"), c - (0, 0.115, 0), (0.038, 0.050, 0.038), S(1.0, 0.86, 0.60), None, 14, 10, 0.0)
    lathe(e, [(0.0, -0.045), (0.018, -0.046), (0.018, -0.080), (0.0, -0.081)], 12, S(1.0, 0.86, 0.60), c, close=False)
    print("lamp at", (c - (0, 0.12, 0)).round(3), "wires at y", round(H - 0.24, 3), "z 0.085")
    return [build("villanyoszlop", g, 45.0), build("villanykar", k, 45.0), build("lampa_bura", b, 40.0, recalc=False), build("lampa_ego", e, 60.0)]


def utca():
    out = []
    # --- the cross where the roads part, under its little tin roof
    g = Geo()
    oak = S(0.36, 0.29, 0.22)
    stone(g, (0, 0.13, 0), (0.95, 0.40, 0.95), None, S(0.62, 0.60, 0.54), 3.0, 0.05, 0.16, face=(1, 1), moss=0.8)
    for sx, sz, f in ((0, 1, (2, 1)), (0, -1, (2, -1)), (1, 0, (0, 1)), (-1, 0, (0, -1))):
        stone(g, (0, 0.13, 0), (0.95, 0.40, 0.95), None, S(0.62, 0.60, 0.54), 3.0, 0.05, 0.12, face=f, moss=0.9)
    beam(g, (0, 0.20, 0), (0, 3.05, 0), 0.16, 0.14, (1, 0, 0), 1.0, oak, n=4, warp=0.012)
    beam(g, (-0.62, 2.28, 0.03), (0.62, 2.28, 0.03), 0.14, 0.12, (0, 1, 0), 2.0, oak)
    for s in (-1, 1):
        roof = [(s * 0.86, 2.62), (s * 0.55, 2.94), (0.0, 3.30)]
        for q0, q1 in zip(roof, roof[1:]):
            d = unit(np.array([q1[0] - q0[0], q1[1] - q0[1], 0]))
            board(g.mat("lemez"), (q0[0], q0[1], 0.02), (q1[0], q1[1], 0.02), 0.40, 0.012, (0, 0, 1), lambda q, x, p: worn(mul(S(0.33, 0.45, 0.40), 0.9 + 0.2 * fbm(p, 4)), 0.45), 0.002, 1)
        tube(g.mat("beam"), [(s * 0.07, 2.62, 0.0), (s * 0.60, 2.86, 0.0)], 0.022, 6, mul(oak, 0.9), caps="flat")
    # a wreath hung on it, a jar with flowers at its foot
    rnd = np.random.default_rng(3)
    for i in range(46):
        a = TAU * i / 46
        p = np.array([math.cos(a) * 0.20, 2.28 + math.sin(a) * 0.20, 0.13])
        blob(g.mat("filc"), p + rnd.normal(0, 0.012, 3), (0.030, 0.026, 0.024), mul(S(0.22, 0.32, 0.14), rnd.uniform(0.7, 1.3)), None, 7, 5, 0.3, seed=i)
        if i % 5 == 0:
            blob(g.mat("filc"), p + np.array([0, 0, 0.028]), (0.027, 0.027, 0.018), [S(0.78, 0.16, 0.12), S(0.88, 0.80, 0.62), S(0.84, 0.60, 0.16)][i // 5 % 3], None, 9, 6, 0.3, seed=i + 90)
    out.append(build("kereszt", g, 45.0))
    # --- the bench at the gate
    g = Geo()
    L = 1.45
    for z in (-0.075, 0.075):
        beam(g, (-L / 2, 0.375, z), (L / 2, 0.375, z), 0.14, 0.038, (0, 0, 1), 3.0 + z, LARCH, n=3, warp=0.004)
    for x in (-L / 2 + 0.22, L / 2 - 0.22):
        beam(g, (x, -0.05, 0.0), (x, 0.355, 0.0), 0.24, 0.05, (0, 0, 1), x, LARCH)
    beam(g, (-L / 2 + 0.20, 0.16, 0), (L / 2 - 0.20, 0.16, 0), 0.07, 0.032, (0, 1, 0), 8.0, LARCH)
    out.append(build("pad", g, 45.0))
    # --- a garden fence, its little gate
    g = Geo()
    c = lambda q, x, p: mul(S(0.50, 0.43, 0.34), 0.86 + 0.24 * fbm((p[0] * 9, p[1], p[2] * 9), 2.0))
    board(g.mat("beam"), (0, 0.06, 0), (0, 0.90, 0), 0.082, 0.020, (1, 0, 0), c, 0.004, 1)
    s0 = len(g.f)
    top = [g.vert((x, y, z), mul(S(0.50, 0.43, 0.34), 0.9)) for z in (0.010, -0.010) for x, y in ((-0.040, 0.895), (0.040, 0.895), (0.0, 0.965))]
    g.face((top[0], top[1], top[2]), [(0, 0), (0, 0.08), (0.07, 0.04)])
    g.face((top[4], top[3], top[5]), [(0, 0), (0, 0.08), (0.07, 0.04)])
    g.face((top[1], top[4], top[5], top[2]), [(0, 0), (0, 0.02), (0.07, 0.02), (0.07, 0)])
    g.face((top[3], top[0], top[2], top[5]), [(0, 0), (0, 0.02), (0.07, 0.02), (0.07, 0)])
    g.turn(s0, lambda m: m - np.array([0, 0.91, 0]))
    out.append(build("kerites", g, 45.0))
    g = Geo()
    beam(g, (0, -0.4, 0), (0, 1.06, 0), 0.105, 0.105, (1, 0, 0), 2.0, S(0.42, 0.35, 0.27), n=2, warp=0.006)
    out.append(build("kerites_oszlop", g, 45.0))
    g = Geo()
    for i in range(7):
        x = 0.07 + i * 0.135
        h = 0.92 + 0.10 * math.sin(math.pi * (i + 0.5) / 7)
        board(g.mat("beam"), (x, 0.08, 0), (x, h, 0), 0.090, 0.020, (1, 0, 0), c, 0.004, 1, seed=i)
    for y in (0.26, 0.74):
        beam(g, (0.0, y, -0.028), (0.95, y, -0.028), 0.075, 0.034, (0, 1, 0), y, S(0.44, 0.37, 0.28))
    beam(g, (0.04, 0.28, -0.030), (0.90, 0.72, -0.030), 0.065, 0.030, (0, 1, 0), 5.0, S(0.44, 0.37, 0.28))
    for y in (0.26, 0.74):
        tube(g.mat("iron"), [(-0.03, y, 0.016), (0.42, y, 0.016)], [0.012, 0.006], 6, S(0.18, 0.15, 0.13), ry=0.003, up=(0, 0, 1))
    out.append(build("kiskapu", g, 45.0))
    # --- the wheel well: a ring of concrete under a little roof
    g = Geo()
    ring_ = lambda t, k, p: mix(mul(S(0.62, 0.60, 0.55), 0.88 + 0.22 * fbm(p, 4)), MOSS, 0.5 * smooth(0.5, 0.0, p[1]) * smooth(-0.1, 0.4, fbm(p, 2.5, 3)))
    lathe(g.mat("ko"), [(0.50, -0.3), (0.50, 0.66), (0.495, 0.70), (0.475, 0.715), (0.42, 0.715), (0.405, 0.70), (0.40, 0.66), (0.40, -0.1)], 36, ring_, close=False)
    lathe(g.mat("black"), [(0.0, 0.02), (0.41, 0.02)], 24, S(0.01, 0.012, 0.012), close=False)
    for s in (-1, 1):
        beam(g, (s * 0.56, -0.3, 0), (s * 0.56, 1.78, 0), 0.10, 0.10, (1, 0, 0), s + 4.0, LARCH, n=2)
        for z in (-1, 1):
            board(g.mat("beam"), (s * 0.56, 1.74, 0), (s * 0.56, 1.38, z * 0.52), 0.07, 0.04, (1, 0, 0), lambda q, x, p: mul(LARCH, 0.85), 0.004)
    for z in (-1, 1):
        for i in range(5):
            y0, z0 = 1.86 - i * 0.105, i * 0.125
            board(g.mat("beam"), (-0.86, y0 - 0.045, z * (z0 + 0.065)), (0.86, y0 - 0.045, z * (z0 + 0.065)), 0.165, 0.016, unit((0, -0.105, z * 0.125)), lambda q, x, p, i=i: mul(S(0.44, 0.37, 0.30), 0.8 + 0.1 * (i % 3) + 0.2 * fbm(p, 4, i)), 0.003, 2, 0.003, i)
    rod(g.mat("beam"), (-0.62, 1.18, 0), (0.62, 1.18, 0), 0.075, None, 16, lambda t, k, p: mul(LARCH, 0.8))
    tube(g.mat("wire"), [(0.16 * math.sin(i * 0.02) - 0.14 + i * 0.0022, 1.18 + 0.082 * math.cos(i * 0.6), 0.082 * math.sin(i * 0.6)) for i in range(120)], 0.0055, 5, S(0.42, 0.38, 0.33), caps="flat")
    tube(g, [(0.04, 1.17, 0.082), (0.04, 0.80, 0.082)], 0.0055, 5, S(0.42, 0.38, 0.33), caps="flat")
    W = np.array([0.70, 1.18, 0])
    tube(g.mat("iron"), [W + (0, math.cos(a) * 0.40, math.sin(a) * 0.40) for a in np.linspace(0, TAU, 44, endpoint=False)], 0.013, 8, S(0.26, 0.19, 0.15), closed=True)
    for i in range(6):
        a = TAU * i / 6
        tube(g, [W + (0, math.cos(a) * 0.05, math.sin(a) * 0.05), W + (0, math.cos(a) * 0.39, math.sin(a) * 0.39)], 0.009, 6, S(0.26, 0.19, 0.15), caps="flat")
    rod(g, W - (0.10, 0, 0), W + (0.05, 0, 0), 0.05, None, 14, S(0.24, 0.18, 0.15))
    rod(g.mat("wood"), W + (0.0, 0.38, 0), W + (0.15, 0.38, 0), 0.016, None, 10, S(0.52, 0.40, 0.27))
    lathe(g.mat("lemez"), [(0.0, 0.0), (0.095, 0.0), (0.100, 0.006), (0.125, 0.22), (0.130, 0.225), (0.125, 0.230), (0.118, 0.22), (0.094, 0.012), (0.0, 0.010)], 24, lambda t, k, p: worn(mul(TIN, 0.9), 0.35), (0.04, 0.725, 0.30), close=False)
    tube(g.mat("iron"), [(0.04 + math.cos(t) * 0.128, 0.945 + math.sin(t) * 0.10, 0.30) for t in np.linspace(0, math.pi, 16)], 0.0045, 6, S(0.26, 0.22, 0.19), caps="flat")
    out.append(build("kut", g, 45.0))
    # --- a milk can
    g = Geo()
    lathe(g.mat("alu"), [(0.0, 0.002), (0.108, 0.0), (0.115, 0.006), (0.115, 0.30), (0.108, 0.33), (0.066, 0.385), (0.062, 0.42), (0.070, 0.455), (0.074, 0.462), (0.070, 0.468), (0.0, 0.47)], 28, lambda t, k, p: mul(S(0.66, 0.67, 0.66), 0.85 + 0.2 * fbm(p, 9)), close=False)
    lathe(g, [(0.0, 0.50), (0.052, 0.498), (0.078, 0.486), (0.082, 0.470), (0.078, 0.462), (0.0, 0.462)], 28, mul(S(0.66, 0.67, 0.66), 0.95), close=False)
    for s in (-1, 1):
        tube(g, spline([(s * 0.070, 0.44, 0), (s * 0.128, 0.445, 0), (s * 0.140, 0.38, 0), (s * 0.112, 0.31, 0)], 14), 0.007, 8, S(0.56, 0.57, 0.56), caps="flat")
    out.append(build("tejeskanna", g, 50.0))
    # --- a box of geraniums for a window sill
    out.append(muskatli())
    return out


def muskatli():
    g = Geo()
    L = 0.60
    c = lambda q, x, p: worn(mul(S(0.36, 0.46, 0.33), 0.9 + 0.2 * fbm(p, 9)), 0.35)
    for z in (-0.070, 0.070):
        board(g.mat("fal"), (-L / 2, 0.065, z), (L / 2, 0.065, z), 0.125, 0.014, (0, 1, 0), c, 0.002)
    for x in (-L / 2 + 0.007, L / 2 - 0.007):
        board(g.mat("fal"), (x, 0.065, -0.065), (x, 0.065, 0.065), 0.125, 0.014, (0, 1, 0), c, 0.002)
    s0 = len(g.f)
    g.mat("fold").face([g.vert((x, 0.112, z), S(0.26, 0.20, 0.15)) for x, z in rect(-L / 2, -0.065, L / 2, 0.065)], [(x, z) for x, z in rect(-L / 2, -0.065, L / 2, 0.065)])
    g.turn(s0, (0, 1, 0))
    s0 = len(g.f)
    g.mat("fal").face([g.vert((x, 0.004, z), mul(S(0.36, 0.46, 0.33), 0.7)) for x, z in rect(-L / 2, -0.070, L / 2, 0.070)], [(x, z) for x, z in rect(-L / 2, -0.070, L / 2, 0.070)])
    g.turn(s0, (0, -1, 0))
    for i, (x, red) in enumerate(((-0.195, S(0.78, 0.06, 0.05)), (0.0, S(0.86, 0.30, 0.38)), (0.195, S(0.80, 0.08, 0.06)))):
        geranium(g, (x, 0.112, 0.004), 0.118, 0.150, 20, 4, 21 + i, red, 0.15, 1.05, 0.075)
    return build("muskatli", g, 60.0)


ALL = [hazak, belul, bolt, oszlop, utca]


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    done = []
    for fn in ALL:
        if not ONLY or fn.__name__ in ONLY:
            done += fn()
    by = {o.name: o for o in done}
    roofs = [o for o in done if o.name.endswith(("_teto", "_nad"))]
    for o in done:
        if o.name.endswith(("_uveg", "_teto", "_nad", "_szin", "_felirat", "lampa_ego", "lampa_bura")):
            continue
        if o.name == "haz_ajto" or not o.name.startswith(("haz_", "bolt")):
            bake_ao([o], 0.8, 24, 0.25, 0.2)
            continue
        group = [o] + [by[n] for n in (o.name + "_szin",) if n in by]
        if o.name.startswith("haz_bent"):
            bake_ao(group, 0.85, 24, 0.55, 0.25)
            continue
        t = by.get("haz_nad" if o.name == "haz_e" else "haz_teto") if o.name.startswith("haz_") else by.get(o.name + "_teto")
        # under the eaves it is dark: the roof stands in while the walls are baked
        bake_ao(group, 0.8, 24, 0.7, 0.25, [t] if t else [])
    for o in roofs:
        bake_ao([o], 0.75, 10, 0.16, 0.25)
    for o in done:
        print("part %-18s %6d tris  %s" % (o.name, tris(o), [m.name for m in o.data.materials]))
    export(OUT, done)
    print("exported", OUT)


if __name__ == "__main__":
    main()
