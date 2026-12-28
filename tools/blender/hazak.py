"""The village's houses, inside out: clapboard walls, sash windows, a roof of shingles or tin and a front porch.
Used by falu.py; the mill (videk.py) takes their measures too.

  haz_teto     what the roof of each has of wood and brick: its trim and the chimney; haz_csatorna a gutter
  haz_teto_szin (shingles), haz_teto_bado (tin), haz_nad (split cedar): what lies on it; the first two pale,
               the game gives every roof its colour
  haz_a        a farmhouse with a turned-post porch, haz_b a bungalow with tapered columns on stone piers, haz_c
               an old farmhouse nobody has painted for years, haz_d the railway depot, haz_e the fisherman's
               shack hung with cedar shingles; _szin its siding and _disz its shutters and door frames (both
               pale, for the game to paint), _uveg its window panes

A house stands on y = 0 with its length along x, the street gable at -x and the porch towards +z."""
import math

import numpy as np

from epulet import LARCH, MOSS, TIN, Plane, Slope, downpipe, gutter, plank_door, rect
from shapes import S, TAU, Geo, board, box, build, fbm, lathe, mix, mul, rod, screw, smooth, spline, tube, unit, worn
from shed import wood_tone
import shed
from usa import (BARE, BRICK, DARK, FIELD, PAINT, bar, beadboard, brick_chimney, caps, casing, clapboard, decking, eaves, face, fan_bracket, fieldstone, flashing, fret,
                 lath, louvers, paint, railing, reveal, sash, shakes, shingles, six_panels, knob, stick, tin, tin_ridge, turned_post)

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
WW, WH, SILL = 0.64, 0.86, 0.86      # the windows
DW, DH = 0.76, 1.66
DEEP = 0.21                          # how far the openings are dressed from outside; the rest from within
FOOT, SKIRT = 0.18, 0.285            # the top of the stones a house stands on, and of the board over them
UNDER = 0.067                        # how much lower than the roof its closed underside is at a wall
WEAR = {"a": 0.07, "b": 0.03, "c": 0.58, "d": 0.12, "e": 0.30}


def beam(g, *a, **k):
    shed.beam(g.mat("beam"), *a, **k)


def roof_y(z):
    return PLATE + (HZ - abs(z)) * PITCH


def opening(cx, y0, w, h):
    return rect(cx - w / 2, y0, cx + w / 2, y0 + h)


def slopes(hx=HX, over=OVER, eave=EAVE, sag=0.055):
    """The two sides of the roof: front (+z) and back."""
    W = 2 * (hx + over)
    ey = PLATE - (eave - HZ) * PITCH
    d = np.array([0.0, RIDGE - ey, -eave])
    L = float(np.linalg.norm(d))
    return (Slope((-hx - over, ey, eave), (1, 0, 0), d, W, L, sag),
            Slope((hx + over, ey, -eave), (-1, 0, 0), d * (1, 1, -1), W, L, sag))


# ------------------------------------------------------------------ the roof

def haz_teto():
    g = Geo()
    F, B = slopes()
    eaves(g, F, B, paint(PAINT, 3.0, 0.20, -9), over=OVER)
    brick_chimney(g, (1.15, -0.42), 0.46, 0.46, RIDGE - 0.85, RIDGE + 0.40, 4)
    flashing(g, (1.15, -0.42), 0.46, 0.46, roof_y)
    return build("haz_teto", g, 40.0)


def haz_csatorna():
    """The gutter along the front, falling to the pipe at the far end; the back has the same, turned round."""
    g = Geo()
    tin_ = S(0.80, 0.80, 0.77)
    ey, z, x = PLATE - (EAVE - HZ) * PITCH, EAVE + 0.082, HX + OVER - 0.20
    gutter(g, (-HX - OVER + 0.02, ey - 0.035, z), (HX + OVER - 0.02, ey - 0.095, z), (0, 0, 1), 0.055, 3.0, tin_, 1.3)
    downpipe(g, (x, ey - 0.14, z), (x - 0.18, 0.0, HZ + 0.085), (-0.18, 0, -(z - HZ - 0.085)), 0.032, tin_, 3.0)
    return build("haz_csatorna", g, 40.0)


def haz_teto_szin():
    g = Geo()
    F, B = slopes()
    for i, P in enumerate((F, B)):
        shingles(g, P, 11 + i, moss=0.10 + 0.20 * i)
    caps(g, F, B, 3)
    return build("haz_teto_szin", g, 40.0)


def haz_teto_bado():
    g = Geo()
    F, B = slopes()
    for i, P in enumerate((F, B)):
        tin(g, P, 5 + i, rust=0.50 + 0.25 * i)
    tin_ridge(g, F, B)
    return build("haz_teto_bado", g, 40.0)


def cedar(seed=0.0, green=0.35, foot=0.9):
    """Split cedar that has been rained on for years: silver, brown where it is dry."""
    def col(p):
        a, b = fbm(p, 0.8, seed + 1), fbm(p, 2.6, seed + 2)
        c = mix(S(0.50, 0.480, 0.450), S(0.455, 0.395, 0.325), 0.8 * smooth(-0.1, 0.6, a))
        c = mul(c, 0.94 + 0.16 * b)
        return mix(c, mix(mul(MOSS, 1.1), c, 0.35), green * smooth(0.10, 0.6, fbm(p, 1.0, seed + 9) + 0.2 * smooth(foot, 0.0, p[1])))
    return col


def haz_nad():
    g = Geo()
    F, B = slopes()
    for i, P in enumerate((F, B)):
        shakes(g, P, rect(-0.01, -0.03, P.W + 0.01, P.L), (), cedar(20 + i, 0.55, -9), 0.165, (0.09, 0.21), 7 + i, "beam", 0.026)
        for a in np.arange(0.0, P.W, 0.64):       # boards over the ridge, nailed one on the other
            lath(g.mat("beam"), P, (a, P.L - 0.075), (min(a + 0.66, P.W), P.L - 0.075), 0.16, 0.020, 0.046, cedar(i, 0.4, -9), 0.004, 0.5)
    return build("haz_nad", g, 40.0)


# ------------------------------------------------------------------ the walls

def cuts(a, b, holes):
    """The stretches of a..b between holes [(x0, x1) ...]."""
    out, s = [], a
    for x0, x1 in sorted(holes):
        if x0 - s > 0.02:
            out.append((s, x0))
        s = max(s, x1)
    if b - s > 0.02:
        out.append((s, b))
    return out


def base(g, P, x0, x1, col, seed, doors=(), wood=None):
    """The stones a wall stands on and the board that throws the rain off them (wood: where that goes)."""
    fieldstone(g, P, x0, x1, -0.45, FOOT, seed, -0.014)
    g = wood or g
    g.mat("fal")
    for a, b in cuts(x0, x1, doors):
        bar(g, P, a, FOOT - 0.006, b, SKIRT - 0.014, 0.0, 0.034, col, ends=(True, True))
        bar(g, P, a, SKIRT - 0.014, b, SKIRT + 0.006, 0.0, 0.052, col, 0.005)


def frieze(g, P, x0, x1, y0, y1, col, d=0.030):
    bar(g.mat("fal"), P, x0, y0, x1, y1, 0.0, d, col)


def rakes(g, P, col, w=0.115, d=0.030, low=0.0):
    """The boards that close a gable's siding under the slopes of the roof."""
    k = UNDER + w / 2 * math.hypot(1, PITCH)
    for s in (-1, 1):
        lath(g.mat("fal"), P, (s * HZ, PLATE - k + low), (0.0, RIDGE - k), w, 0.0, d, col, 0.004, 0.6, cut=(-s * PITCH, -s * PITCH))


def corners(g, col, sides, y0=SKIRT, y1=2.02, w=0.105, d=0.032):
    """Boards up the corners, at (x, z) of sides: [(x, z, top) ...]."""
    g.mat("fal")
    for x, z, top in sides:
        sx, sz = math.copysign(1, x), math.copysign(1, z)
        Z = Plane((0, 0, z), (sz, 0, 0))              # the wall that looks along z, and the one along x
        X = Plane((x, 0, 0), (0, 0, -sx))
        a = x * sz
        e = a + sx * sz * d
        bar(g, Z, min(e, a - sx * sz * w), y0, max(e, a - sx * sz * w), top, 0.0, d, col)
        b = -z * sx
        q = b + sz * sx * w
        bar(g, X, min(b, q), y0, max(b, q), top, 0.0, d, col)


LIGHTS = {"a": ((2, 1), (2, 1)), "b": ((3, 1), (1, 1)), "c": ((2, 2), (2, 2)), "d": ((2, 2), (2, 1)), "e": ((2, 1), (1, 1))}


def window(g, glass, P, o, kind, seed, col, crown=0.0, small=False, sill=True, pane=True):
    reveal(g, P, o, col, d1=-DEEP)
    casing(g, P, o, col, w=0.070 if small else 0.085, head=0.085 if small else 0.100, sill=sill, crown=crown)
    over, under = ((1, 1), (1, 1)) if small else LIGHTS[kind]
    sash(g, glass, P, o, col, over=over, under=under, seed=seed, style={"a": 0.15, "b": 0.55, "c": 0.9, "d": 0.2, "e": 0.5}[kind], pane=pane)


def doorway(g, P, o, col, crown=0.0, leaf=None, lcol=None, frame=None, slim=False):
    """An outside door: its lining, casing and sill. leaf: where to put a door that stays shut (the one that opens is a
    part of its own, haz_ajto). frame: where its casing goes, when that is painted another colour. slim: in a wall of
    stone, under a lintel."""
    f = frame or g
    x0, y0, x1, y1 = o[0][0], o[0][1], o[2][0], o[2][1]
    reveal(g, P, o, col, d1=-DEEP, foot=False)
    if slim:
        casing(f, P, o, col, 0.070, 0.024, 0.024, 0.030, False, False)
    else:
        casing(f, P, o, col, w=0.098, head=0.112, sill=False, crown=crown)
    g.mat("fal")
    for a, b in ((x0, x0 + 0.062), (x1 - 0.062, x1)):
        bar(g, P, a, y0, b, y1, -0.175, -0.072, col, ends=(False, False))
    bar(g, P, x0 + 0.062, y1 - 0.062, x1 - 0.062, y1, -0.175, -0.072, col, ends=(False, False))
    # the same seen from inside, and a stop all round for the leaf to fall against: nobody looks out past it
    for a, b, c, d in ((x0, y0, x0 + 0.062, y1), (x1 - 0.062, y0, x1, y1), (x0 + 0.062, y1 - 0.062, x1 - 0.062, y1)):
        face(g, P, [(a, b, -0.175), (c, b, -0.175), (c, d, -0.175), (a, d, -0.175)], (0, 0, -1), col, 0.92)
    for a, b, c, d in ((x0 + 0.062, y0, x0 + 0.078, y1 - 0.062), (x1 - 0.078, y0, x1 - 0.062, y1 - 0.062), (x0 + 0.078, y1 - 0.078, x1 - 0.078, y1 - 0.062)):
        bar(g, P, a, b, c, d, -0.1045, -0.086, col, 0.003, ends=(False, False))
        face(g, P, [(a, b, -0.1045), (c, b, -0.1045), (c, d, -0.1045), (a, d, -0.1045)], (0, 0, -1), col, 0.8)
    bar(g.mat("beam"), P, x0 + 0.002, y0 - 0.022, x1 - 0.002, y0 + 0.010, -DEEP, 0.045, lambda p: mul(LARCH, 0.80 + 0.2 * fbm(p, 6)), 0.006)
    if leaf is not None:
        Q = P.at(x0 + 0.066, y0 + 0.012)
        six_panels(leaf, Q, x1 - x0 - 0.132, y1 - y0 - 0.078, -0.105, lcol or col)
        knob(g, Q, x1 - x0 - 0.132 - 0.045, (y1 - y0) * 0.46, -0.105)


def shutter(a, g, P, x, y0, w, h, col, seed=0.0, askew=0.0, d=0.024):
    """One louvred leaf fixed open against the siding: x its edge next to the window's casing when w > 0 it lies to the right
    of it, else to the left. askew: it hangs by one hinge."""
    s = 1 if w > 0 else -1
    w = abs(w)
    from shapes import rot
    M = np.stack([P.x, P.y, P.n], axis=1) @ rot((0, 0, 1), askew * s)
    top = P(x, y0 + h, d)
    Q = Plane(top - M @ np.array([w * (s < 0), h, 0.0]), M[:, 0], M[:, 1])
    st = 0.040
    a.mat("fal")
    for u0, u1 in ((0.0, st), (w - st, w)):
        bar(a, Q, u0, 0.0, u1, h, 0.0, 0.024, col, 0.003)
    mid = h * 0.46
    for v0, v1 in ((0.0, 0.070), (mid - 0.027, mid + 0.027), (h - 0.055, h)):
        bar(a, Q, st, v0, w - st, v1, 0.0, 0.024, col, 0.003, ends=(False, False))
    for v0, v1 in ((0.070, mid - 0.027), (mid + 0.027, h - 0.055)):
        louvers(a, Q, rect(st, v0, w - st, v1), col, 0.002, 0.019, 0.040)
    if g is not None:
        for v in (0.10, h - 0.10):                # its hinges, and the scroll that holds it
            box(g.mat("iron"), Q(0.012 if s > 0 else w - 0.012, v, 0.026), (0.070, 0.020, 0.005), 0.001, Q.M, S(0.11, 0.105, 0.10))
        tube(g, spline([P(x + s * (w + 0.012), y0 + 0.06, 0.010), P(x + s * (w + 0.012), y0 + 0.06, d + 0.036), P(x + s * (w - 0.03), y0 + 0.055, d + 0.040), P(x + s * (w - 0.02), y0 + 0.02, d + 0.040)], 8), 0.0045, 5, S(0.11, 0.105, 0.10), caps="flat")


def pair(a, g, P, o, col, seed, askew=0.0):
    """Shutters on both sides of a window."""
    x0, y0, x1, y1 = o[0][0], o[0][1], o[2][0], o[2][1]
    w = (x1 - x0) / 2 - 0.022
    shutter(a, g, P, x0 - 0.087, y0 - 0.010, -w, y1 - y0 + 0.020, col, seed)
    shutter(a, g, P, x1 + 0.087, y0 - 0.010, w, y1 - y0 + 0.020, col, seed + 1, askew)


def vent(g, P, cx, y0, w, h, col, crown=0.0):
    """The attic's louvres."""
    o = opening(cx, y0, w, h)
    casing(g, P, o, col, w=0.070, head=0.085, crown=crown)
    louvers(g, P, o, col, -0.020, 0.028, 0.060, -0.030)


# ------------------------------------------------------------------ porches

def steps(g, P, w, col, high=0.245, out=0.36, foot=-0.30):
    """One wooden tread before a porch; P stands on the ground at the middle of its edge, looking out."""
    y = high / 2 + 0.003
    g.mat("fal")
    for i in range(2):
        z = out * (0.25 + 0.5 * i)
        stick(g, P(-w / 2, y - 0.016, z), P(w / 2, y - 0.016, z), out / 2 - 0.006, 0.032, P.n, col, 0.004, 0.4)
    for x in (-w / 2 + 0.07, 0.0, w / 2 - 0.07):
        stick(g, P(x, foot, out / 2 - 0.01), P(x, y - 0.032, out / 2 - 0.01), out - 0.05, 0.040, P.n, col, 0.0, 0.3, (False, False))
    face(g, P, [(-w / 2 + 0.05, foot, 0.02), (w / 2 - 0.05, foot, 0.02), (w / 2 - 0.05, y - 0.03, 0.02), (-w / 2 + 0.05, y - 0.03, 0.02)], (0, 0, 1), DARK)


def lattice(g, P, x0, x1, y0, y1, col, gap=0.115, w=0.030):
    """What closes the space under a porch: crossed laths over the dark."""
    face(g.mat("fal"), P, [(x0, y0, -0.07), (x1, y0, -0.07), (x1, y1, -0.07), (x0, y1, -0.07)], (0, 0, 1), DARK)
    H = y1 - y0
    for s, d in ((1, 0.0), (-1, 0.008)):
        n = int((x1 - x0 + H) / gap)
        for i in range(n + 1):
            a = x0 + (x1 - x0 + H) * (i + 0.5) / (n + 1) - (H if s > 0 else 0.0)
            # from (a, y0) to (a + s H, y1), cut to the ends
            q = []
            for u, v in ((a, y0), (a + s * H, y1)):
                q.append([u, v])
            for e in (0, 1):
                u = q[e][0]
                c = min(max(u, x0), x1)
                if c != u:
                    q[e][1] += (c - u) * s
                    q[e][0] = c
            if abs(q[1][0] - q[0][0]) < 0.03:
                continue
            e = np.array([s, 1.0]) / math.sqrt(2)
            m = np.array([-e[1], e[0]]) * w / 2
            r = [(q[0][0] - m[0], q[0][1] - m[1], d), (q[1][0] - m[0], q[1][1] - m[1], d), (q[1][0] + m[0], q[1][1] + m[1], d), (q[0][0] + m[0], q[0][1] + m[1], d)]
            face(g, P, r, (0, 0, 1), col, (0.62, 1.0, 1.0, 0.62) if d else (0.5, 0.85, 0.85, 0.5))


CEILING = S(0.66, 0.79, 0.80)            # the ceiling of a porch is painted like the sky


def porch(g, kind, col, seed):
    grey = paint(S(0.50, 0.51, 0.50), seed + 4, 0.35, FLOOR, 0.3)
    zf = HZ + 0.050
    decking(g, -HX - 0.030, HX + 0.030, ROOM, zf, 0.245, grey)
    F, L, R = Plane((0, 0, zf - 0.022)), Plane((-HX - 0.008, 0, 0), (0, 0, 1)), Plane((HX + 0.008, 0, 0), (0, 0, -1))
    ztop = 0.216
    for P, a, b in ((F, -HX - 0.008, HX + 0.008), (L, ROOM, zf - 0.022), (R, -(zf - 0.022), -ROOM)):
        bar(g.mat("fal"), P, a, 0.085, b, ztop, -0.030, 0.0, col)
        lattice(g, P.at(0, 0, -0.024), a + 0.02, b - 0.02, -0.40, 0.09, col)
    # its ceiling
    beadboard(g, Plane((0, 2.165, 0), (1, 0, 0), (0, 0, 1)), -HX + 0.02, ROOM - 0.01, HX - 0.02, 2.56, paint(CEILING, seed, 0.10, -9), 0.088, 0.010, seg=1.2, up=False)
    # the beam all round it on its posts
    zb = 2.60
    boxed = [((-HX - 0.004, 2.125, zb), (HX + 0.004, 2.125, zb), 0.13)]
    for a, b, t in boxed:
        stick(g.mat("fal"), a, b, t, 0.165, (0, 0, 1), col, 0.005, 0.6)
    for x in (-HX + 0.060, HX - 0.060):
        stick(g, (x, 2.125, ROOM), (x, 2.125, zb), 0.12, 0.165, (1, 0, 0), col, 0.005, 0.6)
    xs = (-HX + 0.080, -2.45, 0.0, 2.45, HX - 0.080)
    if kind == "a":
        P = Plane((0, 0, zb))
        for i, x in enumerate(xs):
            turned_post(g, x, zb, 0.243, 2.045, col)
            for s in (-1, 1):
                if abs(x + s * 0.3) < HX:
                    fan_bracket(g, P, x + s * 0.052, 2.046, s, 0.30, col)
        for x, s in ((xs[0], 1), (xs[-1], -1)):      # and towards the wall
            fan_bracket(g, Plane((x, 0, 0), (0, 0, 1)), zb - 0.052, 2.046, -1, 0.30, col)
            stick(g.mat("fal"), (x, 0.245, ROOM + 0.045), (x, 2.045, ROOM + 0.045), 0.09, 0.055, (1, 0, 0), col, 0.004, 0.5, (False, False))
        for a, b in ((xs[0], xs[1]), (xs[2], xs[3]), (xs[3], xs[4])):
            railing(g, (a + 0.05, 0.245, zb), (b - 0.05, 0.245, zb), col)
        railing(g, (xs[-1], 0.245, zb - 0.05), (xs[-1], 0.245, ROOM + 0.07), col)
    else:
        xs = (-HX + 0.150, -2.45, 0.0, 2.45, HX - 0.150)
        z0 = zb - 0.035
        for i, x in enumerate(xs):
            pier(g, x, z0, 0.34, -0.40, 0.245 + 0.56, seed + i)
            column(g, x, z0, 0.245 + 0.615, 2.045, col)
        for a, b in ((xs[0], xs[1]), (xs[2], xs[3]), (xs[3], xs[4])):
            railing(g, (a + 0.17, 0.245, z0), (b - 0.17, 0.245, z0), col, high=0.52, gap=0.125, flat=True, grip=0.085)
        railing(g, (xs[-1], 0.245, z0 - 0.17), (xs[-1], 0.245, ROOM + 0.03), col, high=0.52, gap=0.125, flat=True, grip=0.085)
    for P, w in ((Plane((-1.22, 0, zf)), 1.16), (Plane((-HX - 0.030, 0, 1.98), (0, 0, 1)), 0.92)):
        steps(g, P, w, grey)


def pier(g, x, z, w, y0, y1, seed):
    """Round stones laid up square, with a slab on top."""
    for i, (o, u) in enumerate((((x - w / 2, 0, z + w / 2), (1, 0, 0)), ((x + w / 2, 0, z + w / 2), (0, 0, -1)), ((x + w / 2, 0, z - w / 2), (-1, 0, 0)), ((x - w / 2, 0, z - w / 2), (0, 0, 1)))):
        fieldstone(g, Plane(o, u), 0.0, w, y0, y1, seed * 3 + i, -0.012, (0.10, 0.16), (0.10, 0.20), moss=0.25, out=0.030)
    box(g.mat("ko"), (x, y1 + 0.026, z), (w + 0.09, 0.055, w + 0.09), 0.012, None, lambda l, p: mul(S(0.62, 0.60, 0.55), 0.90 + 0.18 * fbm(p, 4, seed)))


def column(g, x, z, y0, y1, col, w0=0.245, w1=0.165):
    """Square and tapering, a plinth below and a cap above."""
    g.mat("fal")
    up = (1, 0, 0)
    stick(g, (x, y0 - 0.002, z), (x, y0 + 0.055, z), w0 + 0.05, w0 + 0.05, up, col, 0.006, 9.0)
    stick(g, (x, y0 + 0.055, z), (x, y1 - 0.085, z), w0, w0, up, col, 0.005, 0.35, (False, False), w1 / w0)
    stick(g, (x, y1 - 0.085, z), (x, y1 - 0.045, z), w1 + 0.045, w1 + 0.045, up, col, 0.006, 9.0)
    stick(g, (x, y1 - 0.045, z), (x, y1, z), w1 + 0.09, w1 + 0.09, up, col, 0.006, 9.0)


# ------------------------------------------------------------------ under the gable

def gingerbread(g, col):
    """What the carpenter sawed for the peak of the farmhouse: a collar, a turned drop, half a wheel, and scallops down
    both slopes."""
    P = Plane((-HX - OVER + 0.030, 0, 0), (0, 0, 1))
    top = RIDGE - 0.125 * 1.332 - 0.02
    y = RIDGE - 0.78
    half = (RIDGE - 0.16 - y) / PITCH
    bar(g.mat("fal"), P, -half, y - 0.030, half, y + 0.030, -0.018, 0.018, col)
    stick(g, P(0, y - 0.20, 0), P(0, top + 0.05, 0), 0.055, 0.055, P.x, col, 0.004, 0.4)
    lathe(g.mat("painted"), [(0.0, -0.075), (0.016, -0.068), (0.026, -0.048), (0.020, -0.026), (0.014, -0.016), (0.030, -0.008), (0.030, 0.0), (0.0, 0.0)], 10, lambda t, k, p: col(p), P(0, y - 0.20, 0), close=False)
    R = 0.40
    for s in (-1, 1):                             # half a wheel over the collar
        for i in range(4):
            a = math.pi / 2 - s * (0.36 + 0.36 * i)
            stick(g.mat("fal"), P(math.cos(a) * 0.09, y + 0.03 + math.sin(a) * 0.09, 0), P(math.cos(a) * R, y + 0.03 + math.sin(a) * R, 0), 0.026, 0.020, np.cross(P.n, P.x * math.cos(a) + P.y * math.sin(a)), col, 0.0, 9.0, (False, False))
    ang = np.linspace(0.05, math.pi - 0.05, 21)
    ring = [(R * math.cos(t), y + 0.03 + R * math.sin(t)) for t in ang] + [((R - 0.035) * math.cos(t), y + 0.03 + (R - 0.035) * math.sin(t)) for t in ang[::-1]]
    keep = lambda q: abs(q[0]) < (RIDGE - 0.17 - q[1]) / PITCH
    if all(keep(q) for q in ring):
        fret(g, P, ring, -0.012, 0.012, col)
    # the scallops
    d = 0.125
    n = 21
    for s in (-1, 1):
        ex, ey = s * math.cos(math.atan(PITCH)), -math.sin(math.atan(PITCH))
        L = 3.55
        foot = np.array([0.0, RIDGE - d * 1.332 + 0.012])
        for i in range(n):
            a0, a1 = 0.45 + (L - 0.45) * i / n, 0.45 + (L - 0.45) * (i + 1) / n
            r = (a1 - a0) / 2
            m = foot + np.array([ex, ey]) * (a0 + a1) / 2
            nx, ny = (ey * s, -ex * s)            # down, away from the roof
            if ny > 0:
                nx, ny = -nx, -ny
            q = [m - np.array([ex, ey]) * r, *[m + np.array([ex, ey]) * r * -math.cos(t) + np.array([nx, ny]) * (0.012 + r * 0.75 * math.sin(t)) for t in np.linspace(0, math.pi, 6)], m + np.array([ex, ey]) * r]
            ids = [g.mat("fal").vert(P(u[0], u[1], 0.004), mul(col(P(*u)), 0.96)) for u in q]
            g.face(ids, [tuple(u) for u in q])
            g.turn(len(g.f) - 1, P.n)


def braces(g, P, col):
    """Three brackets that hold up the overhanging gable of the bungalow."""
    out = OVER + 0.005
    for z in (0.0, HZ - 0.10, -HZ + 0.10):
        y = roof_y(z) - UNDER - (0.125 if z == 0 else 0.045)
        g.mat("fal")
        stick(g, P(z, y - 0.50, 0.045), P(z, y - 0.01, 0.045), 0.085, 0.075, P.x, col, 0.005, 9.0)
        stick(g, P(z, y - 0.045, 0.02), P(z, y - 0.045, out), 0.085, 0.085, P.x, col, 0.005, 9.0)
        stick(g, P(z, y - 0.40, 0.055), P(z, y - 0.075, out - 0.055), 0.062, 0.062, P.x, col, 0.004, 9.0, (False, False))


def haz(kind):
    g, c, a, glass = Geo(), Geo(), Geo(), Geo()
    old = WEAR[kind]
    seed = {"a": 1.0, "b": 2.0, "c": 3.0, "d": 4.0, "e": 5.0}[kind]
    front_porch = kind in "ab"
    trim = paint(PAINT, seed + 7, 0.05 + old * 0.8, -9)
    low = paint(PAINT, seed + 7, 0.10 + old * 0.8, 0.0)
    accent = paint(S(0.92, 0.92, 0.91), seed + 5, 0.06 + old * 0.7, FLOOR)
    body = paint(PAINT, seed, 0.06 + old, SKIRT)
    t = a if kind == "d" else g                   # the depot's trim is all of its second colour
    if kind == "e":
        body = cedar(seed, 0.30, 0.9)

    def siding(P, outline, holes, s):
        if kind == "e":
            shakes(c, P, outline, holes, body, 0.150, (0.085, 0.185), seed + s, "beam", 0.020)
        elif kind == "d":                         # upright boards below, clapboard over them
            lo = min(q[1] for q in outline)
            x0, x1 = min(q[0] for q in outline), max(q[0] for q in outline)
            if lo < 0.5:
                boards(c, t, P, x0, x1, lo, 0.80, holes, body, trim)
                outline = [(x, max(y, 0.83)) for x, y in outline]
            clapboard(c, P, outline, holes, body, 0.104, seed + s)
        else:
            clapboard(c, P, outline, holes, body, {"a": 0.100, "b": 0.128, "c": 0.112}[kind], seed + s, gone=0.10 if kind == "c" else 0.0)
    P1, P2, P3 = Plane((-HX, 0, 0), (0, 0, 1)), Plane((HX, 0, 0), (0, 0, -1)), Plane((0, 0, -HZ), (-1, 0, 0))
    under = lambda z: roof_y(z) - UNDER
    e = 0.012
    # --- the street gable
    zs = (-1.42, 0.06) if front_porch else (-0.80, 0.80)
    wins = [opening(z, SILL, WW, WH) for z in zs]
    peak = 2.16 if front_porch else SKIRT
    z1 = ROOM if front_porch else HZ
    crown = 0.075 if kind == "a" else 0.0
    if front_porch:
        siding(P1, rect(-HZ + e, SKIRT, ROOM - e, 2.08), wins, 0)
        frieze(t, P1, -HZ, HZ, 2.060, 2.185, trim, 0.034)
        bar(t.mat("fal"), P1, -HZ + 0.07, 2.185, HZ - 0.07, 2.205, 0.0, 0.060, trim, 0.006)
        gab = [(-HZ + 0.03, 2.20), (HZ - 0.03, 2.20), (0.0, under(0))]
        if kind == "a":
            attic = opening(0.0, 2.58, 0.52, 0.70)
            shakes(c, P1, gab, [attic], body, 0.105, (0.112, 0.112), 1, "fal", 0.018, 0.07, scale=True, edge=False)
            window(t, glass, P1, attic, kind, 5, trim, 0.070, small=True)
        else:
            shakes(c, P1, gab, [opening(0.0, 2.60, 0.80, 0.52)], body, 0.125, (0.08, 0.17), 2, "fal", 0.018)
            vent(t, P1, 0.0, 2.60, 0.80, 0.52, trim)
            braces(t, P1, trim)
    else:
        gab = [(-HZ + e, SKIRT), (HZ - e, SKIRT), (HZ - e, PLATE - UNDER), (0.0, under(0)), (-HZ + e, PLATE - UNDER)]
        siding(P1, gab, wins + [opening(0.0, 2.62, 0.56, 0.44)], 0)
        vent(t, P1, 0.0, 2.62, 0.56, 0.44, trim)
        if kind == "d":
            frieze(t, P1, -HZ, HZ, 2.075, 2.185, trim)
            braces(t, P1, trim)
    rakes(t, P1, trim)
    for i, o in enumerate(wins):
        window(t, glass, P1, o, kind, seed * 3 + i, trim, crown)
        if kind in "ac":
            pair(a, g, P1, o, accent, seed + i, 0.0 if kind == "a" or i == 0 else 0.20)
    base(g, P1, -HZ - 0.02, z1 + 0.02, low, seed, wood=t)
    # --- the far gable: a door to the loft, a small window
    w2 = [opening(0.9, SILL + 0.10, 0.50, 0.62), opening(0.0, 2.55, 0.66, 0.92)]
    if front_porch:
        siding(P2, rect(-ROOM + e, SKIRT, HZ - e, 2.08), w2[:1], 1)
        frieze(t, P2, -HZ, HZ, 2.060, 2.185, trim, 0.034)
        siding(P2, [(-HZ + 0.03, 2.185), (HZ - 0.03, 2.185), (0.0, under(0))], w2[1:], 1.5)
    else:
        siding(P2, [(-HZ + e, SKIRT), (HZ - e, SKIRT), (HZ - e, PLATE - UNDER), (0.0, under(0)), (-HZ + e, PLATE - UNDER)], w2, 1)
    rakes(t, P2, trim)
    window(t, glass, P2, w2[0], kind, seed * 5, trim, small=True)
    casing(t, P2, w2[1], trim, w=0.075, head=0.090)
    reveal(t, P2, w2[1], trim, d1=-0.10)
    plank_door(a, P2.at(*w2[1][0]), 0.66, 0.92, -0.045, S(0.90, 0.90, 0.88), seed, 5, True, 0.25 + old * 0.6)
    base(g, P2, -z1 - 0.02, HZ + 0.02, low, seed + 1, wood=t)
    # --- the back
    bw = [opening(-2.6, SILL + 0.12, 0.48, 0.58), opening(2.2, SILL + 0.12, 0.48, 0.58)]
    siding(P3, rect(-HX + e, SKIRT, HX - e, 2.03), bw, 2)
    frieze(t, P3, -HX, HX, 1.985, 2.115, trim)
    for i, o in enumerate(bw):
        window(t, glass, P3, o, kind, seed * 7 + i, trim, small=True)
    base(g, P3, -HX - 0.02, HX + 0.02, low, seed + 2, wood=t)
    # --- the front
    if front_porch:
        P4 = Plane((0, 0, ROOM))
        doors = [opening(-1.75, FLOOR, DW, DH), opening(2.55, FLOOR, DW, DH)]
        w4 = [opening(-3.55, SILL + 0.05, WW, WH), opening(0.35, SILL + 0.05, WW, WH)]
        siding(P4, rect(-HX + e, FLOOR + 0.09, HX - e, 2.165), doors + w4, 3)
        for x0, x1 in cuts(-HX, HX, [(o[0][0] - 0.10, o[1][0] + 0.10) for o in doors]):
            bar(t.mat("fal"), P4, x0, FLOOR, x1, FLOOR + 0.115, 0.0, 0.030, trim)
        frieze(t, P4, -HX, HX, 2.085, 2.165, trim)
        for i, o in enumerate(w4):
            window(t, glass, P4, o, kind, seed * 9 + i, trim)
            if kind == "a":
                pair(a, g, P4, o, accent, seed + 20 + i)
        for i, o in enumerate(doors):
            doorway(t, P4, o, trim, 0.0, a if i else None, accent)
        corners(t, trim, [(-HX, -HZ, 2.075), (HX, -HZ, 2.075)])
        for x in (-HX, HX):                       # where the walls meet the porch
            s = math.copysign(1, x)
            X = Plane((x, 0, 0), (0, 0, -s))
            bar(t.mat("fal"), X, min(-s * ROOM, -s * (ROOM - 0.105)), SKIRT, max(-s * ROOM, -s * (ROOM - 0.105)), 2.075, 0.0, 0.032, trim)
            bar(t, P4, min(x + s * 0.032, x - s * 0.09), FLOOR, max(x + s * 0.032, x - s * 0.09), 2.12, 0.0, 0.032, trim)
        porch(g, kind, trim, seed)
        if kind == "a":
            gingerbread(g, trim)
    else:
        P4 = Plane((0, 0, HZ))
        door = opening(-0.55, LOW, DW, DH)
        w4 = [opening(1.75, SILL, WW, WH), opening(-3.0, SILL, WW, WH)]
        siding(P4, rect(-HX + e, SKIRT, HX - e, 2.03), [door] + w4, 3)
        frieze(t, P4, -HX, HX, 1.990, 2.115, trim)
        doorway(t, P4, door, trim, frame=a if kind == "e" else None)
        for i, o in enumerate(w4):
            window(t, glass, P4, o, kind, seed * 9 + i, trim, crown if i else 0.0)
        if kind == "c":
            pair(a, g, P4, w4[0], accent, seed + 21, 0.13)
            for i, (y, k) in enumerate(((SILL + 0.14, 0.05), (SILL + 0.42, -0.09), (SILL + 0.70, 0.03))):       # nobody has mended that one
                p, q = P4(-3.0 - 0.52, y - k * 0.5, 0.062 + 0.004 * i), P4(-3.0 + 0.52, y + k * 0.5, 0.062 + 0.004 * i)
                board(g.mat("beam"), p, q, 0.13, 0.022, (0, 1, 0), lambda t_, x, p_: mul(S(0.50, 0.43, 0.35), 0.85 + 0.2 * fbm(p_, 6)), 0.003, 1, 0.004, i)
                for s in (-0.42, 0.42):
                    screw(g.mat("iron"), P4(-3.0 + s, y + k * s, 0.076 + 0.004 * i), P4.n, 0.007, S(0.25, 0.18, 0.13))
        elif kind == "e":
            fishing(g, P1, P4)
        elif kind == "d":
            depot(g, t, trim, seed)
        base(g, P4, -HX - 0.02, HX + 0.02, low, seed + 3, [(door[0][0] - 0.10, door[1][0] + 0.10)], t)
        corners(t, trim, [(x, z, 2.02) for x in (-HX, HX) for z in (-HZ, HZ)])
        for P in (P1, P2):                        # and on up to the roof in the gables
            for s in (-1, 1):
                bar(t.mat("fal"), P, min(s * HZ, s * (HZ - 0.105)), 2.00, max(s * HZ, s * (HZ - 0.105)), PLATE - UNDER - 0.02, 0.0, 0.032, trim)
        stoop(g, door, seed)
    out = [build("haz_" + kind, g, 45.0), build("haz_%s_szin" % kind, c, 45.0)]
    if a.f:
        out.append(build("haz_%s_disz" % kind, a, 45.0))
    return out + [build("haz_%s_uveg" % kind, glass, 30.0, recalc=False)]


def boards(c, t, P, x0, x1, y0, y1, holes, body, trim, w=0.205):
    """Upright boards with a lath over every joint, and the rail that ends them."""
    n = int(round((x1 - x0) / w))
    f = (x1 - x0) / n
    H = [(h[0][0], h[0][1], h[1][0], h[2][1]) for h in holes]
    rnd = np.random.default_rng(int(abs(x0) * 10 + n))

    def spans(xm):
        s = [(y0, y1)]
        for h in H:
            if h[0] - 0.01 < xm < h[2] + 0.01:
                s = [q for lo, hi in s for q in ((lo, min(hi, h[1])), (max(lo, h[3]), hi)) if q[1] - q[0] > 0.02]
        return s
    c.mat("fal")
    for i in range(n):
        a, b = x0 + f * i, x0 + f * (i + 1)
        k = rnd.uniform(0.95, 1.03)
        xs = sorted({a, b} | {x for h in H for x in (h[0], h[2]) if a < x < b})
        for q0, q1 in zip(xs, xs[1:]):
            for lo, hi in spans((q0 + q1) / 2):
                for m in range(2):
                    l0, l1 = lo + (hi - lo) * m / 2, lo + (hi - lo) * (m + 1) / 2
                    face(c, P, [(q0, l0, 0.006), (q1, l0, 0.006), (q1, l1, 0.006), (q0, l1, 0.006)], (0, 0, 1), body, k, uv=(1, 0), off=(i * 0.37, 0))
        for lo, hi in spans(a + 0.001) if i else ():
            bar(c, P, a - 0.022, lo, a + 0.022, hi, 0.0, 0.024, body, 0.004, 0.4)
    for a, b in cuts(x0, x1, [(h[0] - 0.112, h[2] + 0.112) for h in H if h[1] < y1 + 0.15]):
        bar(t.mat("fal"), P, a, y1 - 0.030, b, y1 + 0.045, 0.0, 0.034, trim)
        bar(t, P, a, y1 + 0.045, b, y1 + 0.063, 0.0, 0.050, trim, 0.005)


def stoop(g, door, seed):
    """Two flat stones before the door."""
    x = (door[0][0] + door[1][0]) / 2
    for (w, h, d), y, z in (((1.10, 0.30, 0.46), 0.03, 0.24),):
        box(g.mat("ko"), (x, y, HZ + z), (w, h, d), 0.030, None, lambda l, p: mix(mul(S(0.60, 0.58, 0.52), 0.88 + 0.2 * fbm(p, 3.0, seed)), MOSS, 0.3 * smooth(0.0, 0.5, fbm(p, 2.0, 4))), lambda l: l + np.array([0.02 * math.sin(l[2] * 9), 0.0, 0.02 * math.sin(l[0] * 6)]))


def fishing(g, P1, P4):
    """What hangs on the fisherman's shack: floats in a row, the net they belong to, a pair of oars."""
    reds = [S(0.78, 0.16, 0.10), S(0.90, 0.88, 0.80), S(0.16, 0.34, 0.52), S(0.90, 0.62, 0.12)]
    M = lambda P: np.stack([P.x, P.y, P.n], axis=1)
    for i, (z, y, k, tilt) in enumerate(((-1.95, 2.02, 0, 0.10), (-1.70, 1.93, 2, -0.06), (-1.47, 2.06, 3, 0.05), (1.62, 1.98, 1, -0.10), (1.88, 1.90, 0, 0.07))):
        a, b = reds[k], reds[1 if k != 1 else 2]
        from shapes import rot
        lathe(g.mat("painted"), [(0.0, -0.33), (0.016, -0.33), (0.016, -0.13), (0.030, -0.125), (0.062, -0.085), (0.072, -0.03), (0.072, 0.03), (0.062, 0.085), (0.030, 0.12), (0.014, 0.125), (0.014, 0.19), (0.0, 0.19)], 14,
              lambda t, k_, p, a=a, b=b: worn(S(0.60, 0.48, 0.34) if k_ < 3 or k_ > 8 else (b if k_ in (5, 6) else a), 0.22), P1(z, y - 0.28, 0.090), M(P1) @ rot((0, 0, 1), tilt), close=False)
        tube(g.mat("canvas"), [P1(z + tilt * -0.2, y - 0.10, 0.09), P1(z, y + 0.02, 0.035)], 0.004, 5, S(0.62, 0.56, 0.44), caps="flat")
        box(g.mat("iron"), P1(z, y + 0.02, 0.026), (0.012, 0.012, 0.03), 0.001, P1.M, S(0.2, 0.17, 0.15))
    # the oars, standing against the front wall
    for i, x in enumerate((3.35, 3.62)):
        foot, top = P4(x, 0.02, 0.34), P4(x + 0.10 - 0.05 * i, 1.94, 0.055)
        d = unit(top - foot)
        wood = lambda i_, k, p: mul(S(0.60, 0.47, 0.31), 0.88 + 0.2 * fbm((p[0] * 6, p[1], p[2] * 6), 2.0, 3))
        L = float(np.linalg.norm(top - foot))
        tube(g.mat("wood"), [foot + d * L * k for k in (0.0, 0.25, 0.5, 0.75, 1.0)], [0.017, 0.019, 0.020, 0.018, 0.014], 9, wood, caps="flat")
        s = unit(np.cross(d, P4.n))
        blade_ = [(0.018, 0.0), (0.060, 0.08), (0.066, 0.24), (0.060, 0.44), (0.018, 0.56)]
        for z, sg in ((0.008, 1), (-0.008, -1)):
            for (w0, a0), (w1, a1) in zip(blade_, blade_[1:]):
                b0, b1 = foot + d * (L - 0.56 + a0 + 0.02) + P4.n * z, foot + d * (L - 0.56 + a1 + 0.02) + P4.n * z
                s0 = len(g.f)
                g.mat("painted").face([g.vert(q, worn(S(0.24, 0.42, 0.55), 0.3)) for q in (b0 - s * w0, b0 + s * w0, b1 + s * w1, b1 - s * w1)], [(0, 0), (0, 0.1), (0.2, 0.1), (0.2, 0)])
                g.turn(s0, P4.n * sg)


def depot(g, t, trim, seed):
    """The roof over the platform on its four posts, with the big brackets every small station had."""
    y0, y1, z0, z1 = 1.875, 1.70, HZ + 0.30, HZ + 2.35          # it goes on from under the eaves, flatter
    xs = (-4.55, -1.62, 1.62, 4.55)
    zp = z1 - 0.22
    Z = Plane((0, 0, zp))
    for i, x in enumerate(xs):
        t.mat("fal")
        stick(t, (x, 0.02, zp), (x, y1 - 0.125, zp), 0.125, 0.125, (1, 0, 0), trim, 0.012, 0.35, (False, False))
        stick(t, (x, 0.02, zp), (x, 0.30, zp), 0.165, 0.165, (1, 0, 0), trim, 0.010, 9.0)
        stick(t, (x, y0 - 0.055, HZ + 0.02), (x, y1 - 0.055, z1), 0.075, 0.11, (1, 0, 0), trim, 0.004, 0.6)
        X = Plane((x, 0, 0), (0, 0, 1))
        for sg in (-1, 1):
            if abs(x + sg * 0.6) < HX:
                bracket(t, Z, x + sg * 0.062, y1 - 0.125, sg, 0.50, trim)
            if sg < 0:
                bracket(t, X, zp - 0.062, y1 - 0.105, sg, 0.50, trim)
    stick(t.mat("fal"), (-HX, y1 - 0.075, zp), (HX, y1 - 0.075, zp), 0.105, 0.110, (0, 0, 1), trim, 0.005, 0.6)
    # the boards under it, the tin on it
    d = np.array([0.0, y0 - y1, -(z1 + 0.10 - z0)])
    W, L = 2 * HX + 0.10, float(np.linalg.norm(d))
    R = Slope((-HX - 0.05, y1 + 0.022, z1 + 0.10), (1, 0, 0), d, W, L, 0.012)
    from usa import Below
    beadboard(g, Below(R, 0.0), 0.0, 0.0, W, L, paint(PAINT, 9, 0.25, -9), 0.098, 0.010, seg=0.6, up=True)
    tin(g, R, 9, 0.46, 0.35, S(0.36, 0.42, 0.38))
    P = Plane((0, 0, z1 + 0.100))
    n = 16
    for i in range(n):
        a, b = -HX - 0.05 + W * i / n, -HX - 0.05 + W * (i + 1) / n
        bar(t.mat("fal"), P, a, y1 - 0.075, b, y1 + 0.050, 0.0, 0.024, trim, ends=(i == 0, i == n - 1))
    for x, s in ((-HX - 0.05, -1), (HX + 0.05, 1)):
        Q = Plane((x, 0, 0), (0, 0, -s))
        lath(t, Q, (-s * (z1 + 0.10), y1 - 0.012), (-s * z0, y0 - 0.012), 0.125, 0.0, 0.024, trim)


def bracket(g, P, x, y, sg, R, col, w=0.055):
    """A knee of three timbers between a post and the beam over it, its long one bent."""
    g.mat("fal")
    lath(g, P, (x, y - 0.028), (x + sg * R, y - 0.028), w, -0.030, 0.030, col, 0.004, 9.0) if sg > 0 else lath(g, P, (x + sg * R, y - 0.028), (x, y - 0.028), w, -0.030, 0.030, col, 0.004, 9.0)
    m = 7
    pts = [(x + sg * (0.02 + (R - 0.05) * (1 - math.cos(a))), y - 0.02 - (R - 0.05) * (1 - math.sin(a))) for a in np.linspace(0.0, math.pi / 2, m)]
    for p, q in zip(pts, pts[1:]):
        stick(g, P(*p), P(*q), w, 0.055, np.cross(P.n, P(*q) - P(*p)), col, 0.0, 9.0, (False, False))


def haz_ajto():
    """The leaf of a front door, white for the game to paint. It turns round the origin, inwards by +y."""
    g = Geo()
    P = Plane((0.004, 0.012, 0.0))
    w, h = DW - 0.132, DH - 0.078
    six_panels(g, P, w, h, 0.018, paint(S(0.92, 0.92, 0.91), 3, 0.10, 0.0, 0.3), back=True)
    for s in (1, -1):
        knob(g, P, w - 0.045, h * 0.47, 0.018 * s, s)
        box(g.mat("rez"), P(w - 0.045, h * 0.47 - 0.055, 0.0185 * s), (0.030, 0.075, 0.003), 0.001, P.M, S(0.55, 0.42, 0.20))
    return [build("haz_ajto", g, 45.0)]


def hazak():
    out = [haz_teto(), haz_teto_szin(), haz_teto_bado(), haz_nad(), haz_csatorna()]
    for k in "abcde":
        out += haz(k)
    return out
