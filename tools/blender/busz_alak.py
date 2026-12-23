"""The Csigabusz: the shape of its body, its openings and its paint.

Its own space: x along it, the front at +x; y up from the ground; z across, the yard with the door and
the long hatch at +z. The body is a stack of slices, one for every height, rounded at all four corners
and leaning in a little towards the roof. A point on it is P(s, y): s runs once round, from the middle
of the back along the far side (-z) to the nose and home along the yard's side. The numbers the game
needs are those of scripts/world_base.gd (BUS_HW, BUS_FRONT, BUS_DOOR ...).
"""
import math

import numpy as np

from shapes import S, TAU, fbm, mix, mul, rrect, smooth, spline, unit, worn

Y0, YR = 0.40, 2.60                             # the skirt's lower edge, and where the roof begins to round
HR, RR = 0.40, 0.52                             # how high that rounding goes and how far in
BULGE = 0.080                                   # the nose is a little rounder than flat
FLOOR = 0.62
BAND = 1.30                                     # where teal turns into cream, under the belt
AXLES, WHEEL_Y, ARCH = (2.10, -2.35), 0.525, 0.63
DOOR = (2.84, 3.66, 0.60, 2.52)
HATCH = (-2.72, 1.62, 1.500, 2.540)
SKIN = 0.050                                    # how thick the walls are
IN_Z = 1.145                                    # the inner face of the sides at the height of the windows

CREAM = S(0.905, 0.862, 0.735)
TEAL = S(0.115, 0.335, 0.330)
ROOF = S(0.875, 0.855, 0.775)
RUST = S(0.72, 0.285, 0.115)
CARAMEL = S(0.80, 0.50, 0.215)
COCOA = S(0.30, 0.155, 0.085)
ALU = S(0.78, 0.79, 0.79)
MUDDY = S(0.32, 0.27, 0.20)


def _curve(q):
    P = spline(q, 500)
    return lambda y: float(np.interp(y, P[:, 0], P[:, 1]))


hw_ = _curve([(0.25, 1.150), (0.42, 1.184), (0.70, 1.210), (1.00, 1.220), (1.30, 1.220), (1.70, 1.210), (2.20, 1.186), (2.60, 1.152), (2.75, 1.136)])
xf_ = _curve([(0.25, 4.040), (0.42, 4.105), (0.70, 4.155), (1.00, 4.170), (1.30, 4.160), (1.65, 4.125), (2.10, 4.055), (2.60, 3.955), (2.75, 3.920)])
xb_ = _curve([(0.25, -3.690), (0.42, -3.745), (0.80, -3.805), (1.20, -3.820), (1.60, -3.805), (2.10, -3.750), (2.60, -3.665), (2.75, -3.632)])
rf_ = _curve([(0.25, 0.38), (1.00, 0.40), (1.70, 0.41), (2.60, 0.45)])
rb_ = _curve([(0.25, 0.32), (1.00, 0.34), (1.70, 0.36), (2.60, 0.42)])

REF = BAND
_h, _rf, _rb = hw_(REF), rf_(REF), rb_(REF)
S1 = _h - _rb                                   # the back, half of it
S2 = S1 + math.pi / 2 * _rb                     # round its corner
S3 = S2 + (xf_(REF) - _rf) - (xb_(REF) + _rb)   # the side
S4 = S3 + math.pi / 2 * _rf                     # the corner of the nose
MID = S4 + (_h - _rf)                           # the middle of the nose
PER = 2 * MID


def plan(s, hw, xf, xb, rf, rb, bulge=BULGE):
    s %= PER
    sg = -1.0
    if s > MID:
        s, sg = PER - s, 1.0
    if s <= S1:
        return xb - 0.35 * bulge * math.cos(math.pi / 2 * min(1.0, s / S1)), sg * (hw - rb) * s / S1
    if s <= S2:
        a = (s - S1) / (S2 - S1) * math.pi / 2
        return xb + rb - rb * math.cos(a), sg * (hw - rb + rb * math.sin(a))
    if s <= S3:
        return xb + rb + ((xf - rf) - (xb + rb)) * (s - S2) / (S3 - S2), sg * hw
    if s <= S4:
        a = (s - S3) / (S4 - S3) * math.pi / 2
        x, z = xf - rf + rf * math.sin(a), hw - rf + rf * math.cos(a)
    else:
        x, z = xf, (hw - rf) * (1 - (s - S4) / (MID - S4))
    return x + bulge * math.cos(math.pi / 2 * min(1.0, z / hw)), sg * z


def belt_y(s):
    """The belt's height: level all round, but it dips in the middle of the nose like a moustache."""
    a = abs((s % PER) - MID)
    return BAND - 0.170 * (0.5 + 0.5 * math.cos(math.pi * min(1.0, a / 0.86)))


def base(s, y):
    x, z = plan(s, hw_(y), xf_(y), xb_(y), rf_(y), rb_(y))
    return np.array([x, y, z])


def normal(s, y):
    e = 0.004
    n = np.cross(base(s + e, y) - base(s - e, y), base(s, y + e) - base(s, y - e))
    p = base(s, y)
    n = unit(n)
    return n if n[0] * p[0] * 0.3 + n[2] * p[2] > 0 else -n


def P(s, y, off=0.0):
    p = base(s, y)
    return p + normal(s, y) * off if off else p


# ------------------------------------------------------------------ the roof

LEAN = (xf_(YR - 0.03) - xf_(YR)) / 0.03
LEANB = (xb_(YR) - xb_(YR - 0.03)) / 0.03
LEANZ = (hw_(YR - 0.03) - hw_(YR)) / 0.03


def crown(x, z):
    return 0.050 * (1 - (z / 1.15) ** 2) * max(0.0, 1 - (x / 4.2) ** 4)


def roof_ring(s, f, off=0.0):
    """f 0..1 over the rounding; off along the way out."""
    a = f * math.pi / 2
    d = RR * (1 - math.cos(a)) - off * math.cos(a)
    y = YR + HR * math.sin(a) + off * math.sin(a)
    lean = HR * math.sin(a) * math.cos(a)        # it sets off the way the walls were going
    x, z = plan(s, hw_(YR) - d - LEANZ * lean, xf_(YR) - d * 1.05 - LEAN * lean, xb_(YR) + d + LEANB * lean, max(rf_(YR) - 0.42 * d, 0.16), max(rb_(YR) - 0.40 * d, 0.16))
    return np.array([x, y + crown(x, z) * smooth(0, 1, f), z])


def roof_y(x, z):
    """How high the roof is over a place well inside it."""
    d = hw_(YR) - abs(z)
    a = math.acos(max(0.0, 1 - max(d, 0.0) / RR)) if d < RR else math.pi / 2
    return YR + HR * math.sin(a) + crown(x, z)


# ------------------------------------------------------------------ its sides, to draw on

class Side:
    """The far side (sg -1) or the yard's (1), seen from outside: a = x, b = y."""

    def __init__(self, sg):
        self.sg = sg

    def dom(self, a, b):
        x0, x1 = xb_(b) + rb_(b), xf_(b) - rf_(b)
        s = S2 + (a - x0) / (x1 - x0) * (S3 - S2)
        return (s if self.sg < 0 else PER - s), b

    def at(self, a, b, off=0.0):
        return P(*self.dom(a, b), off)

    def out(self, a, b):
        return normal(*self.dom(a, b))


class Back:
    """The back: a = z, b = y."""

    def dom(self, a, b):
        s = abs(a) / (hw_(b) - rb_(b)) * S1
        return (s if a < 0 else PER - s), b

    def at(self, a, b, off=0.0):
        return P(*self.dom(a, b), off)

    def out(self, a, b):
        return normal(*self.dom(a, b))


class Nose:
    """The front: a = how far round from the middle, towards +z, b = y."""

    def dom(self, a, b):
        return MID + a, b

    def at(self, a, b, off=0.0):
        return P(MID + a, b, off)

    def out(self, a, b):
        return normal(MID + a, b)


FAR, YARD, BACK, NOSE = Side(-1), Side(1), Back(), Nose()


def cut(wall, loop):
    return [wall.dom(a, b) for a, b in loop]


# ------------------------------------------------------------------ the round windows

PORTS = (-3.205, 1.985)                         # the round windows over the bed
PORT = 0.185


# ------------------------------------------------------------------ the openings: outlines in (s, y)

WIN = (1.600, 2.420)
FAR_WINS = [(2.74, 3.50), (1.68, 2.56), (0.68, 1.50), (-0.32, 0.50), (-1.32, -0.50), (-2.46, -1.50)]
YARD_WINS = [(1.80, 2.66)]
R_WIN = 0.105
SCREEN = (0.20, 1.545, 2.375)                   # the windscreen: how far round the corner it starts, its foot and head
REAR = (0.505, 2.090, 0.680, 0.500)             # the two windows in the back


def hatch(grow=0.0):
    x0, x1, y0, y1 = HATCH
    return rrect((x0 + x1) / 2, (y0 + y1) / 2, x1 - x0 + 2 * grow, y1 - y0 + 2 * grow, 0.060 + max(grow, -0.03), 5)


def door(grow=0.0):
    x0, x1, y0, y1 = DOOR
    return rrect((x0 + x1) / 2, (y0 + y1) / 2, x1 - x0 + 2 * grow, y1 - y0 + 2 * grow, 0.110 + max(grow, -0.03), 6)


def side_win(sg, w, grow=0.0):
    q = rrect((w[0] + w[1]) / 2, (WIN[0] + WIN[1]) / 2, w[1] - w[0] + 2 * grow, WIN[1] - WIN[0] + 2 * grow, R_WIN + grow, 6)
    return cut(FAR if sg < 0 else YARD, q)


def screen(sg, grow=0.0):
    s0, y0, y1 = SCREEN
    q = rrect((S3 + s0 + MID - 0.032) / 2, (y0 + y1) / 2, MID - 0.032 - S3 - s0 + 2 * grow, y1 - y0 + 2 * grow, 0.13 + grow, 7)
    return [(s if sg < 0 else PER - s, y) for s, y in q]


def rear(sg, grow=0.0):
    a, b, w, h = REAR
    return cut(BACK, rrect(sg * a, b, w + 2 * grow, h + 2 * grow, 0.115 + grow, 7))


def port(sg, grow=0.0, n=30):
    return cut(FAR if sg < 0 else YARD, [(PORTS[0] + math.cos(t) * (PORT + grow), PORTS[1] + math.sin(t) * (PORT + grow)) for t in np.linspace(0, TAU, n, endpoint=False)])


def arch(sg, x, r=ARCH, low=Y0 - 0.05, n=34):
    a0 = math.asin((low - WHEEL_Y) / r)
    return cut(FAR if sg < 0 else YARD, [(x + math.cos(a) * r, WHEEL_Y + math.sin(a) * r) for a in np.linspace(a0, math.pi - a0, n)])


WELL = {2.10: 0.800, -2.35: 0.665}              # the wheel wells: how far from the middle their inner walls are


def floor_ring(y=FLOOR, off=0.0, grow=0.014):
    """The floor's outline [(x, z)], with the wheel wells cut out of it."""
    ring = [(p[0], p[2]) for p in (P(s, y, off) for s in np.linspace(0, PER, 300, endpoint=False))]

    def well(x, z):
        for ax, deep in WELL.items():
            if abs(x - ax) < ARCH + grow and abs(z) > deep - grow:
                return ax, deep
        return None
    out, was = [], None
    for x, z in ring:
        w = well(x, z)
        if w and not was:
            sg, way = (1 if z > 0 else -1), (-1 if x < w[0] else 1)
            xa, xb, zi = w[0] + way * (ARCH + grow), w[0] - way * (ARCH + grow), sg * (w[1] - grow)
            out += [(xa, z), (xa, zi), (xb, zi), (xb, z)]
        elif not w:
            out.append((x, z))
        was = w
    return out


def over_arches(wall, x0, x1, lo, hi, r=ARCH + 0.014, step=0.10):
    """A stretch of wall in (s, y) from x0 to x1, its lower edge going round the wheel arches in it."""
    a0 = math.asin((lo - WHEEL_Y) / r)

    def foot(x):
        for ax in AXLES:
            if abs(x - ax) < r * math.cos(a0):
                return WHEEL_Y + math.sqrt(r * r - (x - ax) ** 2)
        return lo
    low = [(x0, foot(x0))]
    for ax in sorted(AXLES):
        low += [q for q in ((ax + math.cos(a) * r, WHEEL_Y + math.sin(a) * r) for a in np.linspace(math.pi - a0, a0, 26)) if x0 + 0.004 < q[0] < x1 - 0.004]
    low.append((x1, foot(x1)))
    loop = low + [(x1, hi), (x0, hi)]
    out = []
    for a, b in zip(loop, loop[1:] + loop[:1]):
        n = max(1, int(math.hypot(b[0] - a[0], b[1] - a[1]) / step))
        out += [(a[0] + (b[0] - a[0]) * i / n, a[1] + (b[1] - a[1]) * i / n) for i in range(n)]
    return cut(wall, out)


def windows(grow=0.0):
    return [screen(-1, grow), screen(1, grow), rear(-1, grow), rear(1, grow)] + [side_win(-1, w, grow) for w in FAR_WINS] + [side_win(1, w, grow) for w in YARD_WINS] + [port(-1, grow), port(1, grow)]


def openings():
    return windows() + [cut(YARD, hatch())]


# ------------------------------------------------------------------ the paint

def dented(y):
    """What is pressed into the skirt: two flutes and the crease over them."""
    d = 0.0
    for c in (0.660, 0.760, 0.860):
        d += 0.0085 * math.exp(-((y - c) / 0.020) ** 2)
    return d


def skin(p, y=None, rubbed=0.0, base_=None):
    """Teal below, cream above, and what the roads and the rain of forty years have done to it."""
    x, yy, z = float(p[0]), float(p[1]), float(p[2])
    y = yy if y is None else y
    c = base_ or (TEAL if y < BAND else mix(CREAM, ROOF, smooth(2.55, 2.75, y)))
    c = mul(c, 1 + 0.060 * fbm(p, 0.8, 2) + 0.030 * fbm(p, 5.0, 3))
    if base_ is None and y < BAND:              # the sun has been at the teal
        c = mix(c, S(0.33, 0.50, 0.47), 0.20 * smooth(-0.1, 0.6, fbm(p, 0.9, 41)) * smooth(0.6, 1.25, y))
    side = abs(z) > 1.02
    u = x if side else z + 9.0
    if y > BAND:
        st = fbm((u * 5.5, y * 0.36, 1.0 if z > 0 else 4.0), 1.0, 5, 4)
        c = mix(c, S(0.47, 0.42, 0.29), 0.32 * smooth(0.10, 0.62, st) * smooth(1.45, 2.65, y))
        c = mix(c, S(0.38, 0.42, 0.23), 0.42 * smooth(0.05, 0.55, fbm(p, 1.7, 9)) * smooth(2.72, 2.98, y))
    d = 0.60 * smooth(Y0 + 0.50, Y0, y + 0.12 * fbm(p, 3.0, 11))
    for ax in AXLES:
        if side:
            d += 0.62 * math.exp(-((x - ax + 0.86) / 0.40) ** 2) * smooth(1.12, 0.55, y + 0.20 * fbm(p, 5.0, 13))
    if x > 3.6:
        d += 0.18 * smooth(1.05, 0.45, y + 0.18 * fbm(p, 5.0, 15))
    if x < -3.5:
        d += 0.40 * smooth(1.35, 0.55, y + 0.24 * fbm(p, 4.0, 17))
    c = mix(c, MUDDY, min(0.78, d) * (0.60 + 0.40 * smooth(-0.35, 0.45, fbm(p, 17, 21))))
    w = 0.20 * smooth(0.28, 0.62, fbm(p, 1.5, 33)) + 0.42 * smooth(Y0 + 0.12, Y0, y) + rubbed
    return worn(c, w * (0.45 + 0.85 * smooth(-0.3, 0.5, fbm(p, 9, 31))))


def rusty(p, base_, k=0.5, seed=0.0):
    """Painted iron that has started to go."""
    c = mul(base_, 1 + 0.10 * fbm(p, 9, seed))
    c = mix(c, S(0.42, 0.215, 0.105), k * smooth(0.02, 0.55, fbm(p, 7, seed + 4)))
    return worn(c, 0.8 * k * smooth(0.0, 0.5, fbm(p, 13, seed + 6)))


alu = lambda p, k=1.0: mix(mul(ALU, k * (1 + 0.08 * fbm(p, 24, 3))), S(0.42, 0.38, 0.30), 0.24 * smooth(0.1, 0.6, fbm(p, 9, 8)))
