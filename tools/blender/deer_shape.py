# The roe deer's body as one smooth surface: a signed distance field built from rounded
# primitives that melt into each other (ribcage, shoulder blades, haunches, a neck that is
# deeper than it is wide, a wedge of a head with eye sockets and nostrils, slim legs with
# knobbly knees, hocks and fetlocks), turned into triangles with marching cubes.
#
#   python3 tools/blender/deer_shape.py OUT.npz
#
# Coordinates are the game's: metres, x to the deer's right, y up, the nose towards -z.
# deer.py (Blender) reads the result, rigs it, paints it and exports the GLB.

import math
import sys
import time

import numpy as np
from skimage import measure

VOX = 0.0028
LO = np.array([-0.2, -0.004, -0.86], np.float32)
HI = np.array([0.2, 1.13, 0.62], np.float32)

# --- the head's own frame: from the joint behind the skull, pitched nose-down -------------------
HEAD_J = np.array([0.0, 0.925, -0.6])
HEAD_PITCH = 0.55
HF = np.array([0.0, -math.sin(HEAD_PITCH), -math.cos(HEAD_PITCH)])   # along the nose
HU = np.array([0.0, math.cos(HEAD_PITCH), -math.sin(HEAD_PITCH)])    # up out of the forehead


def hp(x, v, u):
    """A point given in the head frame (x across, v up, u forward along the nose)."""
    return HEAD_J + x * np.array([1.0, 0, 0]) + v * HU + u * HF


def head_basis():
    """Columns: the head frame's x, v, u axes in game space."""
    return np.stack([np.array([1.0, 0, 0]), HU, HF], axis=1)


# --- primitives --------------------------------------------------------------------------------

def rot_x(a):
    c, s = math.cos(a), math.sin(a)
    return np.array([[1, 0, 0], [0, c, -s], [0, s, c]])


def rot_z(a):
    c, s = math.cos(a), math.sin(a)
    return np.array([[c, -s, 0], [s, c, 0], [0, 0, 1]])


class Ell:
    def __init__(self, c, r, R=None):
        self.c = np.asarray(c, np.float64)
        self.r = np.asarray(r, np.float64)
        self.R = np.eye(3) if R is None else np.asarray(R)

    def bbox(self):
        e = np.abs(self.R) @ self.r
        return self.c - e, self.c + e

    def dist(self, P):
        q = (P - self.c) @ self.R       # into the ellipsoid's own axes
        k0 = np.linalg.norm(q / self.r, axis=-1)
        k1 = np.linalg.norm(q / (self.r * self.r), axis=-1)
        return k0 * (k0 - 1.0) / np.maximum(k1, 1e-9)


class Cone:
    """A capsule whose radius goes from r1 at a to r2 at b; sx < 1 squeezes it from the sides."""

    def __init__(self, a, b, r1, r2, sx=1.0):
        self.a = np.asarray(a, np.float64)
        self.b = np.asarray(b, np.float64)
        self.r1, self.r2, self.sx = r1, r2, sx

    def bbox(self):
        r = max(self.r1, self.r2)
        lo = np.minimum(self.a, self.b) - r
        hi = np.maximum(self.a, self.b) + r
        return lo, hi

    def dist(self, P):
        s = np.array([self.sx, 1.0, 1.0])
        p = P / s
        a = self.a / s
        b = self.b / s
        r1, r2 = self.r1, self.r2
        ba = b - a
        l2 = float(ba @ ba)
        rr = r1 - r2
        a2 = l2 - rr * rr
        il2 = 1.0 / l2
        pa = p - a
        y = pa @ ba
        z = y - l2
        w = pa * l2 - y[..., None] * ba
        x2 = np.sum(w * w, axis=-1)
        y2 = y * y * l2
        z2 = z * z * l2
        k = math.copysign(1.0, rr) * rr * rr * x2
        d3 = (np.sqrt(np.maximum(x2 * a2 * il2, 0)) + y * rr) * il2 - r1
        d1 = np.sqrt(x2 + z2) * il2 - r2
        d2 = np.sqrt(x2 + y2) * il2 - r1
        d = np.where(np.sign(z) * a2 * z2 > k, d1, np.where(np.sign(y) * a2 * y2 < k, d2, d3))
        return d * min(self.sx, 1.0)


# --- the field ---------------------------------------------------------------------------------

class Field:
    def __init__(self):
        self.shape = tuple(np.ceil((HI - LO) / VOX).astype(int) + 1)
        self.d = np.full(self.shape, 0.2, np.float32)
        print("grid", self.shape, "%.1f M points" % (np.prod(self.shape) / 1e6))

    def _slices(self, lo, hi):
        i0 = np.clip(np.floor((lo - LO) / VOX).astype(int), 0, np.array(self.shape) - 1)
        i1 = np.clip(np.ceil((hi - LO) / VOX).astype(int) + 1, 1, np.array(self.shape))
        return tuple(slice(int(a), int(b)) for a, b in zip(i0, i1))

    def _points(self, sl):
        ax = [LO[i] + VOX * np.arange(sl[i].start, sl[i].stop, dtype=np.float64) for i in range(3)]
        X, Y, Z = np.meshgrid(*ax, indexing="ij")
        return np.stack([X, Y, Z], axis=-1)

    def add(self, prim, k=0.02, mirror=False):
        for p in ([prim, _mirror(prim)] if mirror else [prim]):
            lo, hi = p.bbox()
            m = max(k, 0.03) + 0.01
            sl = self._slices(lo - m, hi + m)
            P = self._points(sl)
            a = self.d[sl].astype(np.float64)
            b = p.dist(P)
            h = np.clip(0.5 + 0.5 * (b - a) / k, 0.0, 1.0)
            self.d[sl] = (b + (a - b) * h - k * h * (1.0 - h)).astype(np.float32)

    def cut(self, prim, k=0.006, mirror=False):
        for p in ([prim, _mirror(prim)] if mirror else [prim]):
            lo, hi = p.bbox()
            sl = self._slices(lo - k - 0.005, hi + k + 0.005)
            P = self._points(sl)
            a = self.d[sl].astype(np.float64)
            b = -p.dist(P)
            # smooth max(a, b)
            h = np.clip(0.5 - 0.5 * (b - a) / k, 0.0, 1.0)
            self.d[sl] = (b + (a - b) * h + k * h * (1.0 - h)).astype(np.float32)


def _mirror(p):
    M = np.diag([-1.0, 1.0, 1.0])
    if isinstance(p, Ell):
        return Ell(p.c * [-1, 1, 1], p.r, M @ p.R @ M)
    return Cone(p.a * [-1, 1, 1], p.b * [-1, 1, 1], p.r1, p.r2, p.sx)


def ell_along(a, b, r_side, r_up, extra=0.0):
    """An ellipsoid stretched between two points (its long axis along a->b)."""
    a = np.asarray(a, float)
    b = np.asarray(b, float)
    c = (a + b) * 0.5
    ax = b - a
    L = np.linalg.norm(ax)
    u = ax / L
    side = np.array([1.0, 0, 0])
    up = np.cross(u, side)
    up /= np.linalg.norm(up)
    side = np.cross(up, u)
    R = np.stack([side, up, u], axis=1)
    return Ell(c, [r_side, r_up, L * 0.5 + extra], R)


# --- the deer ----------------------------------------------------------------------------------

def build(f):
    # trunk: ribcage, the brisket between the forelegs, a belly that rises gently to the flank,
    # the croup a little higher than the withers over the haunches
    f.add(Ell([0, 0.612, -0.2], [0.128, 0.148, 0.228]), k=0.05)
    f.add(Ell([0, 0.67, -0.31], [0.094, 0.112, 0.118]), k=0.05)           # withers
    f.add(Ell([0, 0.575, -0.395], [0.082, 0.088, 0.072]), k=0.05)         # brisket
    f.add(Ell([0, 0.618, 0.055], [0.12, 0.136, 0.21]), k=0.07)            # belly and loin
    f.add(Ell([0, 0.682, 0.33], [0.114, 0.128, 0.168]), k=0.06)           # pelvis and croup
    f.add(Ell([0, 0.648, 0.468], [0.094, 0.112, 0.07]), k=0.045)          # the round rump
    f.add(Cone([0, 0.75, -0.3], [0, 0.77, 0.35], 0.035, 0.04), k=0.06)     # the line of the back
    # shoulder blades sloping back from the withers, a little proud of the ribs
    f.add(Ell([0.082, 0.645, -0.275], [0.042, 0.125, 0.082], rot_x(-0.35)), k=0.035, mirror=True)
    # hams: the big muscles down the back of each thigh, the stifle in front of them
    f.add(Ell([0.068, 0.565, 0.385], [0.06, 0.18, 0.11], rot_x(0.3)), k=0.045, mirror=True)
    f.add(Ell([0.078, 0.515, 0.3], [0.048, 0.085, 0.065]), k=0.04, mirror=True)
    # tail: a short stub in the middle of the rump patch
    f.add(Ell([0, 0.718, 0.532], [0.022, 0.036, 0.02], rot_x(-0.5)), k=0.015)

    # neck: deeper than wide, broad where it runs into the shoulders, slimming to the throat
    f.add(Cone([0, 0.63, -0.37], [0, 0.78, -0.495], 0.096, 0.068, sx=0.74), k=0.06)
    f.add(Cone([0, 0.78, -0.495], [0, 0.9, -0.585], 0.068, 0.05, sx=0.8), k=0.035)
    f.add(Ell([0, 0.67, -0.45], [0.06, 0.092, 0.075], rot_x(0.75)), k=0.045)   # base of the throat
    f.add(Cone([0, 0.74, -0.36], [0, 0.89, -0.54], 0.032, 0.028), k=0.045)     # crest of the neck

    # head, in its own frame: a short wedge, broad across the eyes, a narrow muzzle
    B = head_basis()

    def hell(x, v, u, r, tilt=0.0):
        return Ell(hp(x, v, u), r, B @ rot_x(tilt))

    f.add(hell(0, 0.012, 0.035, [0.046, 0.048, 0.056]), k=0.03)          # braincase
    f.add(hell(0, -0.014, 0.02, [0.04, 0.046, 0.05]), k=0.03)            # jaw angle and cheeks
    f.add(Cone(hp(0, 0.008, 0.07), hp(0, -0.014, 0.155), 0.038, 0.0215, sx=0.98), k=0.028)  # face
    f.add(Cone(hp(0, -0.028, 0.035), hp(0, -0.035, 0.138), 0.029, 0.014, sx=0.9), k=0.02)  # lower jaw
    f.add(hell(0, -0.021, 0.161, [0.0185, 0.02, 0.019]), k=0.02)          # muzzle
    f.add(hell(0, -0.017, 0.175, [0.0135, 0.012, 0.0065]), k=0.007)      # the bare nose pad: a flat front
    f.add(hell(0, -0.039, 0.151, [0.0135, 0.0095, 0.019]), k=0.01)       # chin
    # brow ridges over the eyes and the cheekbone under them
    f.add(hell(0.031, 0.03, EYE[2] - 0.004, [0.011, 0.007, 0.02]), k=0.012, mirror=True)
    f.add(hell(0.034, -0.009, EYE[2] + 0.004, [0.01, 0.008, 0.02]), k=0.012, mirror=True)
    # where the ears grow from
    f.add(hell(0.03, 0.042, 0.002, [0.014, 0.011, 0.013]), k=0.014, mirror=True)
    # eye sockets (the eyeball goes in later), the scent gland's dimple in front of each eye,
    # nostrils and the line of the mouth
    f.cut(hell(EYE[0] + 0.01, EYE[1], EYE[2], [0.011, 0.0098, 0.0158]), k=0.004, mirror=True)
    f.cut(hell(0.038, 0.004, EYE[2] + 0.027, [0.0035, 0.0045, 0.007]), k=0.004, mirror=True)
    f.cut(hell(0.008, -0.017, 0.185, [0.003, 0.0045, 0.0038], tilt=0.5), k=0.0025, mirror=True)
    f.cut(Cone(hp(0.014, -0.033, 0.122), hp(0.007, -0.03, 0.17), 0.0013, 0.001), k=0.0015, mirror=True)

    # legs. Front: the upper arm in under the shoulder, the muscled forearm, the knee, a slim
    # cannon, the fetlock and the pastern angled forward to the hoof.
    FX = 0.078
    f.add(Cone([0.085, 0.62, -0.31], [FX, 0.47, -0.262], 0.05, 0.04), k=0.04, mirror=True)
    f.add(Ell([FX, 0.465, -0.232], [0.025, 0.03, 0.027]), k=0.02, mirror=True)        # elbow
    f.add(Cone([FX, 0.47, -0.268], [FX, 0.285, -0.26], 0.035, 0.017, sx=0.85), k=0.025, mirror=True)
    f.add(Ell([FX, 0.272, -0.259], [0.0175, 0.024, 0.019]), k=0.012, mirror=True)      # knee
    f.add(Cone([FX, 0.262, -0.259], [FX, 0.075, -0.26], 0.0135, 0.0112, sx=0.82), k=0.01, mirror=True)
    f.add(Ell([FX, 0.066, -0.257], [0.0128, 0.017, 0.0165]), k=0.008, mirror=True)     # fetlock
    f.add(Cone([FX, 0.062, -0.26], [FX, 0.03, -0.272], 0.011, 0.0105), k=0.008, mirror=True)
    for dx in (-0.007, 0.007):                                                          # dew claws
        f.add(Ell([FX + dx, 0.046, -0.242], [0.004, 0.007, 0.005]), k=0.003, mirror=True)
    # hind: the gaskin down to the point of the hock, a longer cannon, the same small feet
    HX = 0.086
    f.add(Cone([HX, 0.5, 0.36], [HX + 0.002, 0.33, 0.452], 0.046, 0.022, sx=0.8), k=0.035, mirror=True)
    f.add(Ell([HX + 0.002, 0.33, 0.474], [0.0135, 0.026, 0.017], rot_x(0.25)), k=0.01, mirror=True)  # hock
    f.add(Cone([HX + 0.002, 0.315, 0.452], [HX + 0.002, 0.075, 0.418], 0.0155, 0.0115, sx=0.82), k=0.012, mirror=True)
    f.add(Ell([HX + 0.014, 0.205, 0.44], [0.006, 0.018, 0.009]), k=0.006, mirror=True)  # scent tuft
    f.add(Ell([HX + 0.002, 0.066, 0.42], [0.0128, 0.017, 0.0165]), k=0.008, mirror=True)
    f.add(Cone([HX + 0.002, 0.062, 0.418], [HX + 0.002, 0.03, 0.406], 0.011, 0.0105), k=0.008, mirror=True)
    for dx in (-0.007, 0.007):
        f.add(Ell([HX + 0.002 + dx, 0.046, 0.433], [0.004, 0.007, 0.005]), k=0.003, mirror=True)


# where the eye sits in the head frame (x, v, u): deer.py puts the eyeball there
EYE = (0.033, 0.016, 0.085)


def main():
    out = sys.argv[1] if len(sys.argv) > 1 else "deer_shape.npz"
    t0 = time.time()
    f = Field()
    build(f)
    print("field %.1f s" % (time.time() - t0))
    v, fc, n, _ = measure.marching_cubes(f.d, 0.0, spacing=(VOX, VOX, VOX))
    v = v + LO
    print("mesh", len(v), "verts", len(fc), "tris, %.1f s" % (time.time() - t0))
    np.savez_compressed(out, verts=v.astype(np.float32), faces=fc.astype(np.int32),
                        head_j=HEAD_J, head_pitch=HEAD_PITCH, eye=np.array(EYE))
    print("wrote", out)


if __name__ == "__main__":
    main()
