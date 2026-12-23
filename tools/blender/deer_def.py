# The roe deer's measures, shared by its shape (deer_shape.py) and its paint and bones (deer.py). Only
# numpy. Coordinates are the game's: metres, x to its right, y up, the nose towards -z.

import math

import numpy as np

# the head has a frame of its own: from the joint behind the skull, pitched nose-down
HEAD_J = np.array([0.0, 0.972, -0.556])
HEAD_PITCH = 0.55
HEAD_K = 1.15                                          # how much bigger than measured (it reads better)
HF = np.array([0.0, -math.sin(HEAD_PITCH), -math.cos(HEAD_PITCH)])   # along the nose
HU = np.array([0.0, math.cos(HEAD_PITCH), -math.sin(HEAD_PITCH)])    # up out of the forehead
X = np.array([1.0, 0.0, 0.0])

EYE = (0.0165, 0.0840)                                 # height and depth in the head's frame
EYE_R = 0.0168
EYE_IN = 0.0068                                        # how deep its middle is under the skin
FX, HX = 0.076, 0.085                                  # how far apart the feet are: in front, behind
HOOF_F, HOOF_H = -0.284, 0.352                         # where the hooves stand
EAR_LEN, EAR_W = 0.150, 0.042


def hp(x, v, u):
    """A point given in the head's frame: across, up, along the nose."""
    return HEAD_J + HEAD_K * (x * X + v * HU + u * HF)


def head_basis():
    return np.stack([X, HU, HF], axis=1)


def head_coords(p):
    q = (p - HEAD_J) / HEAD_K
    return q[:, 0], q @ HU, q @ HF


def ss(a, b, x):
    t = np.clip((np.asarray(x, float) - a) / (b - a), 0.0, 1.0)
    return t * t * (3.0 - 2.0 * t)


def unit(v):
    v = np.asarray(v, float)
    return v / np.maximum(np.linalg.norm(v, axis=-1, keepdims=True), 1e-12)


def ear_basis(sx):
    axis = unit((sx * 0.74, 0.72, 0.20))
    opening = np.array([sx * 0.50, 0.08, -0.86])
    opening = unit(opening - axis * (opening @ axis))
    return np.stack([np.cross(axis, -opening), axis, -opening], axis=1), axis


def ear_base(sx):
    return hp(sx * 0.030, 0.039, -0.001)


def lie(p):
    """Which way the hair lies (not yet laid along the skin)."""
    x, y, z = p[:, 0], p[:, 1], p[:, 2]
    n = len(p)
    d = np.stack([np.zeros(n), np.full(n, -0.42), np.full(n, 1.0)], 1)
    # down the legs
    k = ss(0.52, 0.42, y)[:, None]
    d = d * (1 - k) + np.array([0.0, -1.0, 0.12]) * k
    # down the neck, back over the shoulder
    _, hv, hu = head_coords(p)
    k = (ss(-0.33, -0.42, z) * ss(0.62, 0.72, y))[:, None]
    d = d * (1 - k) + np.array([0.0, -0.95, 0.55]) * k
    # on the head back from the nose, and out over the cheeks
    k = (ss(-0.050, 0.010, hu) * ss(0.40, 0.30, np.linalg.norm(p - hp(0, 0, 0.08), axis=1)))[:, None]
    d = d * (1 - k) + (-HF + X * np.sign(x)[:, None] * 0.35 - HU * 0.10) * k
    return unit(d)
