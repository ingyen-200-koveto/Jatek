# The hedgehog's measures, shared by its shape (sun_shape.py), its paint and bones (sun.py): where the
# eyes, ears, feet and nose are, where the spines grow and which way everything lies. Only numpy.
#
# Coordinates are the game's: metres, x to its right, y up, the nose towards -z, soles on y = 0.

import math

import numpy as np

EYE = (0.0885, -0.1530)              # height, depth (how far out: from the head itself)
EYE_R = 0.0078
EYE_IN = 0.0030
EAR = (0.0315, 0.1080, -0.1130)      # its root; up the ear; out of the cup
EAR_UP = (0.52, 0.84, 0.02)
EAR_OPEN = (0.50, -0.10, -0.86)
NOSE = (0.0, 0.0676, -0.2068)
NECK = (0.0, 0.0930, -0.0900)        # the joint the head turns on

# the feet: x, y, z of the ball of the foot, which way it points (yaw), how far the toes reach
FEET = {"fl": (0.0470, 0.0082, -0.0810, 0.10, 0.0190), "hl": (0.0570, 0.0082, 0.0620, 0.16, 0.0215)}
TOES = ((-0.62, 0.70), (-0.30, 0.95), (0.0, 1.0), (0.30, 0.93), (0.62, 0.66))     # fanned out, how long

# the lower edge of the spines, from the rump to the forehead: depth -> height
EDGE_Z = (-0.1590, -0.1520, -0.1440, -0.1340, -0.1230, -0.1100, -0.0980, -0.0800, -0.0400, 0.0, 0.0500, 0.1000, 0.1300)
EDGE_Y = (0.1500, 0.1215, 0.1200, 0.1175, 0.1145, 0.1080, 0.0960, 0.0840, 0.0740, 0.0670, 0.0610, 0.0580, 0.0600)

# rolled up: a ball with its middle here, the skin this far from it
BALL = (0.0, 0.0880, 0.0060)
BALL_R = 0.0740
BALL_TILT = 0.62                     # the slit it closes on is turned this far to the front


def ss(a, b, x):
    t = np.clip((np.asarray(x, float) - a) / (b - a), 0.0, 1.0)
    return t * t * (3.0 - 2.0 * t)


def unit(v):
    v = np.asarray(v, float)
    return v / np.maximum(np.linalg.norm(v, axis=-1, keepdims=True), 1e-12)


def ear_basis(sx=1.0):
    """Columns: across the ear, up it, and out of the cup."""
    up = unit((EAR_UP[0] * sx, EAR_UP[1], EAR_UP[2]))
    o = np.array([EAR_OPEN[0] * sx, EAR_OPEN[1], EAR_OPEN[2]])
    o = unit(o - up * (o @ up))
    return np.stack([np.cross(up, o), up, o], axis=1)


def in_ear(p):
    """0..1: part of an ear (and, second, how deep inside its cup)."""
    a = np.zeros(len(p))
    b = np.zeros(len(p))
    for sx in (-1.0, 1.0):
        B = ear_basis(sx)
        c = np.array([EAR[0] * sx, EAR[1], EAR[2]]) + B[:, 1] * 0.0085
        q = (p - c) @ B
        k = ss(1.30, 1.06, np.sqrt((q[:, 0] / 0.0148) ** 2 + (q[:, 1] / 0.0166) ** 2 + (q[:, 2] / 0.0075) ** 2)) * ss(-0.0125, -0.0065, q[:, 1])
        a = np.maximum(a, k)
        b = np.maximum(b, k * ss(1.0, 0.80, np.sqrt((q[:, 0] / 0.0125) ** 2 + ((q[:, 1] - 0.0008) / 0.0142) ** 2)) * ss(-0.0030, 0.0, q[:, 2]))
    return a, b


def toe(foot, k, sx=1.0):
    """Root and tip of a toe, and which way it points."""
    x, y, z, yaw, reach = FEET[foot]
    fan, ln = TOES[k]
    a = yaw + fan * 0.72
    d = np.array([math.sin(a), 0.0, -math.cos(a)])
    side = np.array([math.cos(yaw), 0.0, math.sin(yaw)])
    root = np.array([x, y - 0.0012, z]) + side * fan * 0.0125 + d * 0.0045
    tip = root + d * reach * ln * 0.72 + np.array([0, -0.0030, 0])
    m = np.array([sx, 1.0, 1.0])
    return root * m, tip * m, d * m


def above_edge(p):
    """How far above the lower edge of the spines (m); it waves a little."""
    z = p[:, 2]
    wave = 0.0022 * np.sin(z * 310.0 + np.abs(p[:, 0]) * 160.0) + 0.0016 * np.sin(z * 707.0 + 1.7)
    return p[:, 1] - np.interp(z, EDGE_Z, EDGE_Y) + wave


def spiny(p):
    """0..1: spines grow here."""
    e, _ = in_ear(p)
    return ss(-0.0025, 0.0025, above_edge(p)) * (1.0 - ss(0.1, 0.4, e))


def lie(p):
    """Which way the fur lies (not yet laid along the skin)."""
    x, y, z = p[:, 0], p[:, 1], p[:, 2]
    n = len(p)
    # on the body down and back, away from the middle under the belly
    d = np.stack([np.sign(x) * 0.25 * ss(0.0, 0.02, np.abs(x)), np.full(n, -0.9), np.full(n, 0.75)], 1)
    # on the face back from the nose, spreading over the cheeks
    face = np.stack([x * 9.0, (y - 0.080) * 7.0 - 0.10, np.full(n, 1.0)], 1)
    k = ss(-0.080, -0.112, z)[:, None]
    d = d * (1 - k) + face * k
    # down the legs
    leg = (ss(0.052, 0.040, y) * ss(0.028, 0.040, np.abs(x)))[:, None]
    d = d * (1 - leg) + np.array([0.0, -1.0, -0.15]) * leg
    return unit(d)
