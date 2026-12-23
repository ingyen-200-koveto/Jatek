# The hedgehog's body as one smooth surface (see sdf.py): a pear of a body, a head that runs out into a
# snout, eyes set between lids, cupped ears, and four proper legs with toes.
#
#   python3 tools/blender/sun_shape.py OUT.npz
#
# sun.py (Blender) reads the result, paints it, rigs it and exports it. The places of the spines and of
# the long hair along their edge are worked out here too, each with where it is and which way it points
# when the hedgehog walks and when it has rolled up (tools/sun_tuskek.gd puts them into the game).

import os
import sys
import time

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from scipy.spatial import cKDTree  # noqa: E402

from sdf import Cone, Ell, Field  # noqa: E402
from sun_def import (BALL, BALL_R, BALL_TILT, EAR, EYE, EYE_IN, EYE_R, FEET, above_edge, ear_basis, spiny, ss,  # noqa: E402
                     toe, unit)

VOX = 0.00105
LO = (-0.105, -0.002, -0.235)
HI = (0.105, 0.185, 0.17)

def build(f):
    # the body: broad behind, a little hunched
    f.add(Ell([0, 0.0960, 0.048], [0.0770, 0.0660, 0.0900]), k=0.03)
    f.add(Ell([0, 0.0930, -0.030], [0.0690, 0.0615, 0.0760]), k=0.05)
    f.add(Ell([0, 0.1230, 0.012], [0.0540, 0.0400, 0.0840]), k=0.05)
    f.add(Ell([0, 0.0700, 0.010], [0.0620, 0.0440, 0.0960]), k=0.03)           # the belly
    # the neck and the head
    f.add(Cone([0, 0.0960, -0.075], [0, 0.0890, -0.122], 0.0510, 0.0390), k=0.03)
    f.add(Ell([0, 0.0920, -0.1270], [0.0375, 0.0335, 0.0360]), k=0.02)
    f.add(Cone([0, 0.0860, -0.1430], [0, 0.0700, -0.1965], 0.0268, 0.0088), k=0.018)      # the snout
    f.add(Cone([0, 0.0890, -0.1500], [0, 0.0745, -0.1930], 0.0130, 0.0062), k=0.010)       # its bridge
    f.add(Ell([0.0205, 0.0735, -0.1340], [0.0185, 0.0185, 0.0265]), k=0.014, mirror=True)  # cheeks
    f.add(Ell([0.0100, 0.0700, -0.1780], [0.0075, 0.0070, 0.0130]), k=0.008, mirror=True)  # the lip, with the whiskers
    f.add(Cone([0, 0.0650, -0.1420], [0, 0.0590, -0.1830], 0.0165, 0.0056), k=0.007)       # lower jaw
    # the bare end of the snout: a short stalk, and two rounded wings round the nostrils
    f.add(Cone([0, 0.0705, -0.1960], [0, 0.0675, -0.2050], 0.0074, 0.0062), k=0.005)
    # the line of the mouth
    f.cut(Cone([0.0118, 0.0648, -0.1560], [0.0052, 0.0633, -0.1890], 0.0009, 0.0007), k=0.0016, mirror=True)
    # the eyes: a rim of lids, and the hollow the eyeball sits in
    ey, ez = EYE
    ex = f.side_at(ey, ez) - EYE_IN
    f.add(Ell([ex, ey + 0.0003, ez], [EYE_R * 1.16, EYE_R * 1.22, EYE_R * 1.28]), k=0.006, mirror=True)
    f.cut(Ell([ex + 0.0040, ey - 0.0004, ez - 0.0010], [EYE_R * 0.98, EYE_R * 0.84, EYE_R * 1.02]), k=0.0014, mirror=True)
    f.eye = (ex, ey, ez)
    # the ears: a thick little cup
    B = ear_basis()
    c = np.array(EAR) + B[:, 1] * 0.0085
    f.add(Ell(c, [0.0148, 0.0166, 0.0058], B), k=0.006, mirror=True)
    f.cut(Ell(c + B[:, 2] * 0.0046 + B[:, 1] * 0.0008, [0.0118, 0.0136, 0.0052], B), k=0.0018, mirror=True)
    # the legs. In front: the shoulder, the elbow turned out a little, a short forearm
    x, y, z = FEET["fl"][:3]
    f.add(Cone([0.044, 0.0780, -0.056], [0.0530, 0.0440, -0.050], 0.0260, 0.0155), k=0.018, mirror=True)
    f.add(Cone([0.0530, 0.0440, -0.050], [0.0485, 0.0180, -0.072], 0.0145, 0.0092), k=0.007, mirror=True)
    f.add(Cone([0.0485, 0.0170, -0.071], [x, y + 0.0006, z], 0.0092, 0.0086), k=0.005, mirror=True)
    # behind: a round thigh, the hock, and a long flat foot
    x, y, z = FEET["hl"][:3]
    f.add(Cone([0.048, 0.0760, 0.078], [0.0610, 0.0480, 0.060], 0.0370, 0.0210), k=0.020, mirror=True)
    f.add(Cone([0.0610, 0.0470, 0.060], [0.0560, 0.0220, 0.090], 0.0185, 0.0102), k=0.008, mirror=True)
    f.add(Cone([0.0560, 0.0120, 0.095], [x, y, z], 0.0082, 0.0090), k=0.006, mirror=True)
    for foot in ("fl", "hl"):
        for k in range(5):
            a, b, _ = toe(foot, k)
            f.add(Cone(a, b, 0.0039, 0.0029), k=0.0014, mirror=True)
            f.add(Ell(b, [0.0034, 0.0032, 0.0037]), k=0.0014, mirror=True)
    # a stub of a tail
    f.add(Cone([0, 0.0620, 0.1270], [0, 0.0520, 0.1385], 0.0075, 0.0036), k=0.010)


def spread(p, w, gap, rng):
    """Points picked so that no two are closer than `gap` (m), where w is over a random threshold."""
    ok = np.nonzero(w > rng.random(len(p)))[0]
    ok = ok[rng.permutation(len(ok))]
    q = p[ok]
    tree = cKDTree(q)
    free = np.ones(len(q), bool)
    out = []
    for i in range(len(q)):
        if free[i]:
            out.append(ok[i])
            free[tree.query_ball_point(q[i], gap)] = False
    return np.array(out)


def quills(v, n, rng, hair=False):
    """One row for each: root, direction, length, root and direction in the ball, two seeds."""
    if hair:
        # long coarse hair in a fringe under the edge of the spines
        e = above_edge(v)
        w = ss(-0.026, -0.008, e) * ss(0.004, 0.0, e) * ss(-0.118, -0.100, v[:, 2])
        pick = spread(v, w, 0.0016, rng)
    else:
        pick = spread(v, spiny(v), 0.00238, rng)
    p, nn = v[pick], n[pick]
    m = len(p)
    r = rng.normal(size=(m, 3))
    x, y, z = p[:, 0], p[:, 1], p[:, 2]
    fore = ss(-0.094, -0.130, z)                         # on the forehead they stand up like a brush
    if hair:
        t = np.stack([x * 3.0, np.full(m, -1.0), np.full(m, 0.55)], 1)
        lift = rng.uniform(0.18, 0.55, m)
        long = rng.uniform(0.017, 0.029, m)
        stray = 0.13
    else:
        t = np.stack([x * 5.5, np.full(m, -0.35), np.full(m, 1.0)], 1)
        lift = np.radians(39.0 + 15.0 * fore) + rng.normal(size=m) * 0.17
        long = rng.uniform(0.0215, 0.0265, m) * (1.0 - 0.36 * fore) * (1.0 - 0.22 * ss(0.012, 0.0, above_edge(p)))
        stray = 0.24
    t = unit(t - nn * np.sum(t * nn, 1, keepdims=True))
    d = unit(t * np.cos(lift)[:, None] + nn * np.sin(lift)[:, None] + r * stray)
    # rolled up: the coat is drawn over the ball like a hood over a head. How far a root is from the top
    # of the back, against how far the edge is that way, says how far round the ball it goes.
    c = np.array([0.0, 0.080, 0.000])
    q = (p - c) / np.array([0.077, 0.080, 0.125])
    th = np.arccos(np.clip(unit(q)[:, 1], -1, 1))
    az = np.arctan2(q[:, 2], q[:, 0])
    bins = np.linspace(-np.pi, np.pi, 49)
    k = np.clip(np.digitize(az, bins) - 1, 0, 47)
    rim = np.array([th[k == i].max() if np.any(k == i) else 1.6 for i in range(48)])
    rim = np.convolve(np.concatenate([rim[-3:], rim, rim[:3]]), np.ones(7) / 7, "valid")
    f = np.clip(th / np.interp(az, (bins[:-1] + bins[1:]) / 2, rim, period=2 * np.pi), 0, 1.03) * 2.86
    b = np.stack([np.sin(f) * np.cos(az), np.cos(f), np.sin(f) * np.sin(az)], 1)
    ct, st = np.cos(BALL_TILT), np.sin(BALL_TILT)
    b = np.stack([b[:, 0], b[:, 1] * ct - b[:, 2] * st, b[:, 1] * st + b[:, 2] * ct], 1)
    bp = np.array(BALL) + b * BALL_R
    bd = unit(b + rng.normal(size=(m, 3)) * 0.34)
    p = p - nn * 0.0012
    order = rng.permutation(m)          # (any part of the list is spread all over the back)
    return np.concatenate([p, d, long[:, None], bp, bd, rng.random((m, 2)), nn], 1)[order].astype(np.float32)


def main():
    out = sys.argv[1] if len(sys.argv) > 1 else "sun_shape.npz"
    t0 = time.time()
    f = Field(LO, HI, VOX)
    build(f)
    v, fc = f.mesh()
    n = np.zeros_like(v, dtype=np.float64)
    a, b, c = v[fc[:, 0]], v[fc[:, 1]], v[fc[:, 2]]
    fn = np.cross(b - a, c - a)
    for k in range(3):
        np.add.at(n, fc[:, k], fn)
    n = unit(n)
    rng = np.random.default_rng(11)
    spines = quills(v.astype(float), n, rng)
    fringe = quills(v.astype(float), n, rng, True)
    print("spines", len(spines), "long hairs", len(fringe))
    np.savez_compressed(out, verts=v, faces=fc, eye=np.array(f.eye), spines=spines, fringe=fringe)
    # for Godot: two counts, then the rows
    with open(os.path.splitext(out)[0] + ".bin", "wb") as g:
        g.write(np.array([len(spines), len(fringe), spines.shape[1]], np.int32).tobytes() + spines.tobytes() + fringe.tobytes())
    print("wrote %s, %.1f s" % (out, time.time() - t0))


if __name__ == "__main__":
    main()
