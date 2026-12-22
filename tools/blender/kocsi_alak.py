"""The snail buyer's van, "Cammogó" by make: the shape of its body, its openings and its paint.

Its own space: x along it, the front at +x; y up from the ground; z across, the counter on the -z
side. The body is a stack of slices, one for every height: rounded at the nose, squarer behind, a
little narrower towards the roof. A point on it is P(s, y): s runs once round, from the middle of the
back along the counter's side to the nose and home along the other side.
"""
import math

import numpy as np

from shapes import S, fbm, mix, mul, rrect, smooth, spline, unit, worn

Y0, YR = 0.34, 1.93                             # the body's lower edge, and where the roof begins to round
HR, RR = 0.205, 0.36                            # how high that rounding goes and how far in
RB, BULGE = 0.15, 0.055
FLOOR = 0.42
BAND = 0.84                                     # where honey turns into cream, under the snail's band
AXLES, WHEEL_Y, ARCH = (-1.28, 1.42), 0.325, 0.385
HATCH = (-1.50, 0.62, 0.90, 1.905)
SKIN = 0.045                                    # how thick the walls are
WALL_X = 0.95                                   # the wall behind the cab

CREAM = S(0.93, 0.875, 0.70)
HONEY = S(0.80, 0.545, 0.20)
COCOA = S(0.255, 0.135, 0.085)
ALU = S(0.78, 0.79, 0.79)
MUDDY = S(0.33, 0.27, 0.195)
RUBBER = S(0.10, 0.10, 0.098)


def _curve(q):
    P = spline(q, 500)
    return lambda y: float(np.interp(y, P[:, 0], P[:, 1]))


hw_ = _curve([(0.25, 0.905), (0.45, 0.935), (0.70, 0.955), (0.95, 0.960), (1.20, 0.952), (1.50, 0.930), (1.75, 0.906), (1.96, 0.884)])
xf_ = _curve([(0.25, 2.235), (0.42, 2.290), (0.62, 2.345), (0.85, 2.372), (1.05, 2.358), (1.20, 2.318), (1.40, 2.230), (1.60, 2.130), (1.80, 2.022), (1.96, 1.930)])
xb_ = _curve([(0.25, -2.225), (0.60, -2.260), (1.00, -2.272), (1.50, -2.250), (1.96, -2.200)])
rf_ = _curve([(0.25, 0.40), (1.00, 0.42), (1.96, 0.46)])

REF = 0.95
_h, _rf = hw_(REF), rf_(REF)
S1 = _h - RB                                    # the back, half of it
S2 = S1 + math.pi / 2 * RB
S3 = S2 + (xf_(REF) - _rf) - (xb_(REF) + RB)    # the side
S4 = S3 + math.pi / 2 * _rf                     # the corner of the nose
MID = S4 + (_h - _rf)                           # the middle of the nose
PER = 2 * MID


def plan(s, hw, xf, xb, rf, rb, bulge=BULGE):
    s %= PER
    sg = -1.0
    if s > MID:
        s, sg = PER - s, 1.0
    if s <= S1:
        return xb, sg * (hw - rb) * s / S1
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


def base(s, y):
    x, z = plan(s, hw_(y), xf_(y), xb_(y), rf_(y), RB)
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


def crown(x, z):
    return 0.036 * (1 - (z / 0.96) ** 2) * max(0.0, 1 - (x / 2.4) ** 4)


def roof_ring(s, f, off=0.0):
    """f 0..1 over the rounding; off along the way out."""
    a = f * math.pi / 2
    d = RR * (1 - math.cos(a)) - off * math.cos(a)
    y = YR + HR * math.sin(a) + off * math.sin(a)
    lean = HR * math.sin(a) * math.cos(a)        # it sets off the way the walls were going
    x, z = plan(s, hw_(YR) - d - 0.105 * lean, xf_(YR) - d * 1.05 - LEAN * lean, xb_(YR) + d + 0.11 * lean, max(rf_(YR) - 0.55 * d, 0.14), max(RB - 0.22 * d, 0.07))
    return np.array([x, y + crown(x, z) * smooth(0, 1, f), z])


def roof_y(x, z):
    """How high the roof is over a place well inside it."""
    d = hw_(YR) - abs(z)
    a = math.acos(max(0.0, 1 - max(d, 0.0) / RR)) if d < RR else math.pi / 2
    return YR + HR * math.sin(a) + crown(x, z)


# ------------------------------------------------------------------ its sides, to draw on

class Side:
    """The counter's side (sg -1) or the other (1), seen from outside: a = x, b = y."""

    def __init__(self, sg):
        self.sg = sg

    def dom(self, a, b):
        x0, x1 = xb_(b) + RB, xf_(b) - rf_(b)
        s = S2 + (a - x0) / (x1 - x0) * (S3 - S2)
        return (s if self.sg < 0 else PER - s), b

    def at(self, a, b, off=0.0):
        return P(*self.dom(a, b), off)

    def out(self, a, b):
        return normal(*self.dom(a, b))


class Back:
    """The back: a = z, b = y."""

    def dom(self, a, b):
        s = abs(a) / (hw_(b) - RB) * S1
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


SHOP, FAR, BACK, NOSE = Side(-1), Side(1), Back(), Nose()


def cut(wall, loop):
    return [wall.dom(a, b) for a, b in loop]


# ------------------------------------------------------------------ the openings: (wall, outline)

def hatch(grow=0.0):
    x0, x1, y0, y1 = HATCH
    return rrect((x0 + x1) / 2, (y0 + y1) / 2, x1 - x0 + 2 * grow, y1 - y0 + 2 * grow, 0.055 + max(grow, -0.03), 5)


def tilted(s0, s1, y0, y1, r, sg, n=6):
    """A cab window: its front edge follows the pillar. In s, y."""
    q = rrect((s0 + s1) / 2, (y0 + y1) / 2, s1 - s0, y1 - y0, r, n)
    return [(s if sg < 0 else PER - s, y) for s, y in q]


SCREEN = (0.27, 1.205, 1.795)                   # the windscreen: how far round the corner it starts, its foot and head
CAB = (-0.64, 0.115, 1.185, 1.775)              # the door's window, measured from where the corner starts
REAR = (0.355, 1.515, 0.46, 0.42)               # the windows in the back doors
PORT = (0.45, 1.50, 0.155)                      # the round one on the far side


def screen(sg, grow=0.0):
    s0, y0, y1 = SCREEN
    return tilted(S3 + s0 - grow, MID - 0.026 + grow, y0 - grow, y1 + grow, 0.085 + grow, sg)


def cab(sg, grow=0.0):
    a, b, y0, y1 = CAB
    return tilted(S3 + a - grow, S3 + b + grow, y0 - grow, y1 + grow, 0.075 + grow, sg)


def rear(sg, grow=0.0):
    a, b, w, h = REAR
    return cut(BACK, rrect(sg * a, b, w + 2 * grow, h + 2 * grow, 0.070 + grow, 6))


def port(grow=0.0):
    x, y, r = PORT
    return cut(FAR, [(x + math.cos(t) * (r + grow), y + math.sin(t) * (r + grow)) for t in np.linspace(0, math.tau, 30, endpoint=False)])


def arch(sg, x, r=ARCH, low=Y0 - 0.05, n=30):
    a0 = math.asin((low - WHEEL_Y) / r)
    return cut(SHOP if sg < 0 else FAR, [(x + math.cos(a) * r, WHEEL_Y + math.sin(a) * r) for a in np.linspace(a0, math.pi - a0, n)])


def windows(grow=0.0):
    return [screen(-1, grow), screen(1, grow), cab(-1, grow), cab(1, grow), rear(-1, grow), rear(1, grow), port(grow)]


def openings():
    return windows() + [cut(SHOP, hatch())]


# ------------------------------------------------------------------ the paint

def skin(p, y=None, rubbed=0.0, base_=None):
    """Honey below, cream above, and what the lanes and the rain of thirty years have done to it."""
    x, yy, z = float(p[0]), float(p[1]), float(p[2])
    y = yy if y is None else y
    c = base_ or (HONEY if y < BAND else CREAM)
    c = mul(c, 1 + 0.050 * fbm(p, 1.0, 2) + 0.030 * fbm(p, 5.0, 3))
    side = abs(z) > 0.80
    u = x if side else z + 7.0
    if y > BAND:
        st = fbm((u * 6.0, y * 0.42, 1.0 if z > 0 else 4.0), 1.0, 5, 4)
        c = mix(c, S(0.48, 0.42, 0.28), 0.34 * smooth(0.10, 0.62, st) * smooth(1.10, 1.95, y))
        c = mix(c, S(0.40, 0.42, 0.24), 0.40 * smooth(0.05, 0.55, fbm(p, 2.2, 9)) * smooth(1.98, 2.14, y))
    d = 0.62 * smooth(Y0 + 0.42, Y0, y + 0.10 * fbm(p, 3.5, 11))
    for ax in AXLES:
        if side:
            d += 0.62 * math.exp(-((x - ax + 0.52) / 0.30) ** 2) * smooth(0.92, 0.46, y + 0.16 * fbm(p, 6.0, 13))
    if x > 1.9:
        d += 0.20 * smooth(0.92, 0.40, y + 0.16 * fbm(p, 5.0, 15))
    if x < -2.1:
        d += 0.42 * smooth(1.05, 0.45, y + 0.20 * fbm(p, 4.0, 17))
    c = mix(c, MUDDY, min(0.80, d) * (0.60 + 0.40 * smooth(-0.35, 0.45, fbm(p, 17, 21))))
    w = 0.22 * smooth(0.28, 0.62, fbm(p, 1.7, 33)) + 0.42 * smooth(Y0 + 0.11, Y0, y) + rubbed
    return worn(c, w * (0.45 + 0.85 * smooth(-0.3, 0.5, fbm(p, 9, 31))))


def rusty(p, base_, k=0.5, seed=0.0):
    """Painted iron that has started to go."""
    c = mul(base_, 1 + 0.10 * fbm(p, 9, seed))
    c = mix(c, S(0.42, 0.215, 0.105), k * smooth(0.02, 0.55, fbm(p, 7, seed + 4)))
    return worn(c, 0.8 * k * smooth(0.0, 0.5, fbm(p, 13, seed + 6)))


alu = lambda p, k=1.0: mix(mul(ALU, k * (1 + 0.08 * fbm(p, 24, 3))), S(0.42, 0.38, 0.30), 0.26 * smooth(0.1, 0.6, fbm(p, 9, 8)))
