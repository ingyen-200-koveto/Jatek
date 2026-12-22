"""The big fibreglass snail on the buyer's van: its shape, shared by the model (oriascsiga.py) and by
the painter of its skin (tools/oriascsiga_kep.py). Metres; it looks along +x, y up, its left is -z.

It rode on the first float of the village's snail festival in '87. A snail king: its shell winds to
the left, as one in many thousands does.
"""
import math

import numpy as np

TAU = math.tau
D = 0.88                                        # how wide its shell is
# the game's own Roman snail (scripts/mesh_lib.gd, SHAPES "lefty"), so that both carry it alike
TURNS, EXPAND, TUBE, DROP, ELL = 4.6, 2.25, 0.95, 1.45, 1.1
AXIS, DOWN, COME_ROUND = np.array([0.75, 0.45, 0.45]), np.array([0.0, -1.0, 0.0]), 20.0
SHELL_AT = np.array([0.0, 0.468, 0.16])
R0, R1 = 1.0, EXPAND ** TURNS

# where things are on its sheet, in pixels: x, y, w, h
SHEET = (2048, 2048)
AREAS = {"shell": (0, 0, 2048, 660), "skin": (0, 668, 2048, 640), "cap": (0, 1316, 700, 700), "eye": (708, 1316, 340, 340), "scarf": (708, 1664, 1100, 150), "hair": (1056, 1316, 560, 160),
         "peak": (1056, 1484, 420, 172), "flesh": (1484, 1484, 264, 172), "skirt": (708, 1822, 1300, 118), "white": (1624, 1316, 64, 64), "deck": (1696, 1316, 344, 160), "leather": (1756, 1484, 284, 80)}


def uv(name, u, v):
    """0..1 inside an area to texture coordinates, v upwards, a pixel and a half off its edge."""
    x, y, w, h = AREAS[name]
    e = 1.5
    return (x + e + np.clip(u, 0, 1) * (w - 2 * e)) / SHEET[0], 1 - (y + h - e - np.clip(v, 0, 1) * (h - 2 * e)) / SHEET[1]


def sstep(a, b, x):
    t = np.clip((np.asarray(x, float) - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


# ------------------------------------------------------------------ the shell

def _unit(v):
    return v / np.linalg.norm(v)


_te = TAU * TURNS
_f0 = np.array([-math.sin(_te), 0, math.cos(_te)])
_a1 = _unit(AXIS)
_f1 = _unit(DOWN - _a1 * (DOWN @ _a1))
_up = np.array([0.0, 1.0, 0.0])
_m0 = np.stack([_up, _f0, np.cross(_up, _f0)], 1)
_m1 = np.stack([_a1, _f1, np.cross(_a1, _f1)], 1)
_c, _s = math.cos(-math.radians(COME_ROUND)), math.sin(-math.radians(COME_ROUND))
BASIS = _m1 @ _m0.T @ np.array([[_c, 0, _s], [0, 1, 0], [-_s, 0, _c]])
_face = DOWN @ (BASIS @ _f0)
SLANT = (min(-(DOWN @ (BASIS @ _up)) / _face, 0.72), (DOWN @ (BASIS @ np.array([math.cos(_te), 0, math.sin(_te)]))) / _face)


def _raw(u, a, k=1.0, out=0.0):
    u, a = np.broadcast_arrays(np.asarray(u, float), np.asarray(a, float))
    th = _te * u + TUBE * (SLANT[0] * ELL * np.sin(a) - SLANT[1] * np.cos(a)) * sstep(0.0, 0.12, u)
    r = EXPAND ** (th / TAU)
    dip = sstep(0.88, 1.0, u) * 0.1 * r
    c, s = np.cos(th), np.sin(th)
    rad = np.stack([c, 0 * c, s], -1)
    fwd = np.stack([-s, 0 * c, c], -1)
    cen = rad * r[..., None] + np.stack([0 * r, -DROP * r - dip, 0 * r], -1)
    p = cen + (rad * np.cos(a)[..., None] + _up * (np.sin(a) * ELL)[..., None]) * (TUBE * r * k)[..., None] + fwd * (out * r)[..., None]
    return p @ BASIS.T


_q = _raw(np.linspace(0, 1, 260)[:, None], np.linspace(0, TAU, 40)[None])
_lo, _hi = _q.reshape(-1, 3).min(0), _q.reshape(-1, 3).max(0)
SC = 1.0 / max((_hi - _lo)[0], (_hi - _lo)[2])
MID = (_lo + _hi) / 2


def _carry(p):
    """From the game's snail space (forward -z), mirrored, to ours (forward +x)."""
    p = (p - MID) * SC
    p = p + 0.0
    x = -p[..., 0] + SHELL_AT[0]
    return np.stack([-(p[..., 2] + SHELL_AT[2]), p[..., 1] + SHELL_AT[1], x], -1) * D


def shell_point(u, a, k=1.0, out=0.0):
    """u 0 at the tip .. 1 at the mouth; a round the whorl (0 outside, a quarter turn up to the seam)."""
    u = np.asarray(u, float)
    return _carry(_raw(u, a, k * (1.0 + 0.05 * sstep(0.95, 1.0, u)), out))


def along(u):
    """The same place measured along the coil, 0..1: a painter's inch is an inch everywhere."""
    return (EXPAND ** (TURNS * np.asarray(u, float)) - R0) / (R1 - R0)


def coil(t):
    return np.log(R0 + np.asarray(t, float) * (R1 - R0)) / math.log(EXPAND) / TURNS


COIL_LENGTH = (R1 - R0) / math.log(EXPAND) * TAU * SC * D * math.hypot(1.0, 0.0)
LIFT = 0.030                                    # the shell rides this much higher than on a live one: the neck is raised


# ------------------------------------------------------------------ the body

def spline(pts, n):
    """A natural cubic spline through the points (numpy only: Blender's Python has no scipy)."""
    P = np.asarray(pts, float)
    t = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(P[:, :2], axis=0), axis=1) ** 0.5)])
    k = len(t)
    h = np.diff(t)
    A, B = np.eye(k), np.zeros_like(P)
    for i in range(1, k - 1):
        A[i, i - 1:i + 2] = h[i - 1], 2 * (h[i - 1] + h[i]), h[i]
        B[i] = 6 * ((P[i + 1] - P[i]) / h[i] - (P[i] - P[i - 1]) / h[i - 1])
    M = np.linalg.solve(A, B)
    q = np.linspace(0, t[-1], n)
    i = np.clip(np.searchsorted(t, q, side="right") - 1, 0, k - 2)
    a, b = (t[i + 1] - q)[:, None], (q - t[i])[:, None]
    H = h[i][:, None]
    return (M[i] * a ** 3 + M[i + 1] * b ** 3) / (6 * H) + (P[i] / H - M[i] * H / 6) * a + (P[i + 1] / H - M[i + 1] * H / 6) * b


# the middle of the body from the tail's tip to the mouth: x, y, half its width, half its height
SPINE = [(-1.000, 0.006, 0.004, 0.004), (-0.900, 0.020, 0.036, 0.020), (-0.720, 0.038, 0.082, 0.038), (-0.450, 0.058, 0.132, 0.058), (-0.150, 0.078, 0.160, 0.078), (0.120, 0.098, 0.164, 0.098),
         (0.300, 0.138, 0.146, 0.116), (0.425, 0.225, 0.127, 0.120), (0.500, 0.345, 0.119, 0.119), (0.545, 0.470, 0.125, 0.124), (0.605, 0.575, 0.142, 0.138), (0.700, 0.628, 0.146, 0.138), (0.795, 0.628, 0.122, 0.112),
         (0.858, 0.612, 0.076, 0.070), (0.884, 0.604, 0.010, 0.010)]
_S = spline(SPINE, 900)
_L = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(_S[:, :2], axis=0), axis=1))])
BODY_LENGTH = float(_L[-1])


def spine(s):
    """x, y, half width, half height at s 0..1 along the body, and the way it runs there."""
    l = np.asarray(s, float) * BODY_LENGTH
    q = [np.interp(l, _L, _S[:, i]) for i in range(4)]
    e = 0.012
    tx = np.interp(l + e, _L, _S[:, 0]) - np.interp(l - e, _L, _S[:, 0])
    ty = np.interp(l + e, _L, _S[:, 1]) - np.interp(l - e, _L, _S[:, 1])
    n = np.hypot(tx, ty) + 1e-9
    return q[0], q[1], np.maximum(q[2], 0.002), np.maximum(q[3], 0.002), tx / n, ty / n


def body_point(s, a, lift=0.0):
    """a round the body: 0 its right side, a quarter turn the back, three quarters the sole."""
    s, a = np.broadcast_arrays(np.asarray(s, float), np.asarray(a, float))
    x, y, w, h, tx, ty = spine(s)
    foot = 1 - sstep(0.60, 0.74, s)             # flat below while it is a foot, round where it is a neck
    c, n = np.cos(a), np.sin(a)
    pw = 1 - 0.22 * foot
    side = np.sign(c) * np.abs(c) ** pw * w
    up = np.where(n >= 0, np.abs(n) ** (1 - 0.30 * foot) * h, n * h)
    # a keel along the tail, the fringe of the foot standing out in little waves
    up = up + 0.016 * np.exp(-(side / np.maximum(w, 1e-3)) ** 2 * 12) * (1 - sstep(0.15, 0.42, s)) * (n > 0) * sstep(0.0, 0.08, s)
    low = sstep(-0.10, -0.55, n) * foot
    side = side * (1 + 0.15 * sstep(0.05, -0.45, n) * foot * (1 + 0.20 * np.sin(s * 170 + 1.5 * np.sin(s * 31))))
    r = 1 + lift / np.maximum(np.hypot(side, up), 0.02)
    side, up = side * r, up * r
    px, py = x - ty * up, y + tx * up
    flat = np.maximum(py, 0.0)
    py = np.where(foot > 0, py * (1 - low) + np.minimum(flat, 0.004) * low, py)
    return np.stack([px, np.maximum(py, 0.0) * (foot > 0) + py * (foot <= 0), side], -1)


def girth(s):
    x, y, w, h, *_ = spine(s)
    return math.pi * (3 * (w + h) - np.sqrt((3 * w + h) * (w + 3 * h)))


# ------------------------------------------------------------------ the head: where its things are

EYES = [np.array([0.745, 1.075, -0.165]), np.array([0.760, 1.030, 0.160])]       # the middles of its eyeballs
EYE_R = 0.088
JAW, JAW_R = np.array([0.782, 0.532, 0.0]), np.array([0.086, 0.074, 0.104])      # a full chin to carry his smile
CAP_AT, CAP_TILT = np.array([0.652, 0.694, 0.0]), (-0.07, -0.10)                  # how the cap sits
CAP_REACH = 0.355                               # from its button to its band along the cloth
