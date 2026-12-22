"""The old caravan's shape: its outline, its four walls with their openings, and what is cut from them.

Its own space: x along it (the drawbar is at -x), y up from the ground, z towards the yard (hatch and
door). The numbers are those of scripts/world_base.gd (CV_L, CV_W, CV_H, CV_BOTTOM, HATCH_X ...).
"""
import math

import numpy as np

from shapes import S, TAU, box, fbm, lay, loft, mesh2d, mix, mul, rrect, screw, smooth, tube, unit, worn

L, HW, B, H = 2.5, 1.05, 0.42, 2.05
TOP = B + H
RF, RK, RB, RS = 0.66, 0.50, 0.15, 0.055       # how round: roof to front, roof to back, underneath, along the sides
FLOOR = 0.52
IN_Z, IN_END = 1.0, 0.10                       # the inner faces: of the sides, and how far in from the ends and the roof
HATCH = (-2.35, 1.20, 1.30, 2.15)
DOOR = (1.42, 2.22, 0.54, 2.17)
AXLE, ARCH = 0.20, 0.36                        # the wheel's middle and the radius of its arch
WHEEL_Y = 0.285
STRIPE = 1.0
DADO = 1.10
VENT = (-0.60, 0.42)                           # the roof window: where, how wide

CREAM = S(0.88, 0.845, 0.72)
MINT = S(0.36, 0.585, 0.535)
TEAL = S(0.13, 0.225, 0.225)
RUST = S(0.70, 0.28, 0.13)
ALU = S(0.76, 0.77, 0.77)
MUDDY = S(0.31, 0.265, 0.20)


def _profile():
    q = []

    def arc(cx, cy, r, a0, a1):
        n = max(5, int(abs(a1 - a0) * r / 0.01))
        for i in range(n + 1):
            a = a0 + (a1 - a0) * i / n
            q.append((cx + math.cos(a) * r, cy + math.sin(a) * r))
    arc(L - RB, B + RB, RB, -math.pi / 2, 0)
    arc(L - RK, TOP - RK, RK, 0, math.pi / 2)
    arc(-(L - RF), TOP - RF, RF, math.pi / 2, math.pi)
    arc(-(L - RB), B + RB, RB, math.pi, 1.5 * math.pi)
    P = np.array(q)
    s = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(P, axis=0), axis=1))])
    u = np.linspace(0, s[-1], int(s[-1] / 0.005))
    P = np.stack([np.interp(u, s, P[:, 0]), np.interp(u, s, P[:, 1])], 1)
    T = np.gradient(P, axis=0)
    T /= np.linalg.norm(T, axis=1, keepdims=True)
    return u, P, np.stack([T[:, 1], -T[:, 0]], 1)


SS, PP, NN = _profile()
LEN = float(SS[-1])                             # the outline's length: from under the back, over the roof, to under the front
_mid = int(np.argmax(PP[:, 1] > TOP - 1e-4))
S_BACK = float(np.interp(1.2, PP[:_mid, 1], SS[:_mid]) - 1.2)          # s = S_BACK + height up the back
S_FRONT = float(np.interp(1.2, PP[:_mid - 1:-1, 1][:len(PP) - _mid], SS[:_mid - 1:-1][:len(PP) - _mid]) + 1.2)   # s = S_FRONT - height up the front


def crown(x, y):
    """The roof is a little higher in the middle."""
    return y + 0.040 * smooth(TOP - 0.45, TOP, y) * (1 - (x / L) ** 2)


def outline(s, off=0.0):
    """A point of the side's outline s along it, off outwards; without the roof's crown."""
    x = np.interp(s, SS, PP[:, 0]) + np.interp(s, SS, NN[:, 0]) * off
    y = np.interp(s, SS, PP[:, 1]) + np.interp(s, SS, NN[:, 1]) * off
    return float(x), float(y)


def strip(s, z, off=0.0):
    x, y = outline(s, off)
    return np.array([x, crown(x, y), z])


class Wall:
    """One of the four walls seen from outside: at(a, b, off) = a to the right, b up (from the ground),
    off outwards from the painted face."""

    def __init__(self, which):
        self.which = which

    def at(self, a, b, off=0.0):
        w = self.which
        if w == "yard":
            return np.array([a, crown(a, b), HW + off])
        if w == "far":
            return np.array([-a, crown(-a, b), -HW - off])
        if w == "back":
            return strip(S_BACK + b, -a, off)
        return strip(S_FRONT - b, a, off)

    def out(self, a, b):
        return unit(self.at(a, b, 0.01) - self.at(a, b, 0.0))

    def cut(self, loop):
        """An outline on this wall in the coordinates its sheet is cut in."""
        w = self.which
        return [{"yard": (a, b), "far": (-a, b), "back": (S_BACK + b, -a), "front": (S_FRONT - b, a)}[w] for a, b in loop]


YARD, FAR, BACK, FRONT = Wall("yard"), Wall("far"), Wall("back"), Wall("front")
# the windows: wall, middle (a, b), width, height
WINDOWS = [(FAR, 1.20, 1.72, 1.08, 0.50), (FAR, -1.00, 1.72, 0.80, 0.50), (FRONT, 0.0, 1.62, 1.28, 0.46), (BACK, 0.0, 1.68, 0.90, 0.42)]
R_WIN = 0.075


def window_loop(w, grow=0.0, n=7):
    return rrect(w[1], w[2], w[3] + 2 * grow, w[4] + 2 * grow, R_WIN + grow, n)


def hatch_loop(grow=0.0):
    x0, x1, y0, y1 = HATCH
    return rrect((x0 + x1) / 2, (y0 + y1) / 2, x1 - x0 + 2 * grow, y1 - y0 + 2 * grow, 0.06 + grow, 6)


def door_loop(grow=0.0):
    x0, x1, y0, y1 = DOOR
    return rrect((x0 + x1) / 2, (y0 + y1) / 2, x1 - x0 + 2 * grow, y1 - y0 + 2 * grow, 0.09 + grow, 7)


def arch_loop(r=ARCH, low=B - 0.06):
    a0 = math.asin((low - WHEEL_Y) / r)
    return [(AXLE + math.cos(a) * r, WHEEL_Y + math.sin(a) * r) for a in np.linspace(a0, math.pi - a0, 30)]


RIB0, RIB, RIBS = 0.605, 0.075, 4


def rib(y):
    """The pressed flutes in the lower panels."""
    t = (y - RIB0) / RIB
    if t < 0 or t > RIBS:
        return 0.0
    f = t - math.floor(t)
    return 0.0075 * smooth(0.0, 0.24, f) * (1 - smooth(0.66, 0.90, f))


RIB_ROWS = [RIB0 + RIB * (i + f) for i in range(RIBS) for f in (0.0, 0.12, 0.24, 0.45, 0.66, 0.78, 0.90)] + [RIB0 + RIB * RIBS]


def skin(p, rubbed=0.0):
    """The paint: mint below the stripe, cream above it, with what thirty years of roads and rain left on it."""
    x, y, z = float(p[0]), float(p[1]), float(p[2])
    side = abs(z) > HW - RS - 0.002
    c = MINT if y < STRIPE else CREAM
    c = mul(c, 1 + 0.045 * fbm(p, 1.1, 2) + 0.030 * fbm(p, 5.0, 3))
    u = x if side else z + 7.0
    if y > STRIPE:                        # rain has run down from the roof
        st = fbm((u * 6.5, y * 0.45, 1.0 if z > 0 else 4.0), 1.0, 5, 4)
        c = mix(c, S(0.46, 0.44, 0.33), 0.30 * smooth(0.12, 0.62, st) * smooth(1.05, 1.9, y))
        c = mix(c, S(0.36, 0.42, 0.20), 0.34 * smooth(0.10, 0.60, fbm(p, 2.4, 9)) * smooth(2.12, 2.44, y))
    d = 0.66 * smooth(B + 0.46, B + 0.0, y + 0.10 * fbm(p, 3.5, 11))
    if side:                              # thrown up behind the wheel
        d += 0.70 * math.exp(-((x - 0.98) / 0.46) ** 2) * smooth(0.98, 0.50, y + 0.16 * fbm(p, 6.0, 13))
        d += 0.30 * smooth(0.10, 0.0, abs(math.hypot(x - AXLE, y - WHEEL_Y) - ARCH - 0.02)) * (1 if y < 0.75 else 0)
    elif x < 0:                           # and onto the front by whoever towed it
        d += 0.38 * smooth(1.05, 0.46, y + 0.18 * fbm(p, 5.0, 15))
    c = mix(c, MUDDY, min(0.80, d) * (0.62 + 0.38 * smooth(-0.35, 0.45, fbm(p, 17, 21))))
    # chips only where something knocks against it, and a few patches of their own
    w = 0.20 * smooth(0.30, 0.62, fbm(p, 1.9, 33)) + 0.36 * smooth(B + 0.10, B, y) + rubbed
    return worn(c, w * (0.45 + 0.85 * smooth(-0.3, 0.5, fbm(p, 9, 31))))
