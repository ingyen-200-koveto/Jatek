# The gloved hand as one smooth surface: a signed distance field of tapered capsules (finger
# bones), ellipsoids (knuckles, the ball of the thumb, the heel of the hand) that melt into each
# other, turned into triangles with marching cubes. hand.py (Blender) thins it out and rigs it.
#
#   python3 tools/blender/hand_shape.py OUT.npz

import os
import sys
import time

import numpy as np
from skimage import measure

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import hand_def as H  # noqa: E402

VOX = 0.0009
LO = np.array([-0.1, -0.085, -0.225])
HI = np.array([0.075, 0.045, 0.076])
MM = 0.001


class Ell:
    def __init__(self, c, r, R=None):
        self.c = np.asarray(c, float) * MM
        self.r = np.asarray(r, float) * MM
        self.R = np.eye(3) if R is None else np.asarray(R)

    def bbox(self):
        e = np.abs(self.R) @ self.r
        return self.c - e, self.c + e

    def dist(self, P):
        q = (P - self.c) @ self.R
        k0 = np.linalg.norm(q / self.r, axis=-1)
        k1 = np.linalg.norm(q / (self.r * self.r), axis=-1)
        return k0 * (k0 - 1.0) / np.maximum(k1, 1e-9)


class Cone:
    """A capsule whose radius goes from r1 at a to r2 at b (mm, or metres with m=True)."""

    def __init__(self, a, b, r1, r2, squash=None, m=False):
        s = 1.0 if m else MM
        self.a = np.asarray(a, float) * s
        self.b = np.asarray(b, float) * s
        self.r1, self.r2 = r1 * s, r2 * s
        self.q = np.ones(3) if squash is None else np.asarray(squash, float)

    def bbox(self):
        r = max(self.r1, self.r2) * self.q.max()
        return np.minimum(self.a, self.b) - r, np.maximum(self.a, self.b) + r

    def dist(self, P):
        p = P / self.q
        a = self.a / self.q
        b = self.b / self.q
        ba = b - a
        L2 = ba @ ba
        t = np.clip(((p - a) @ ba) / L2, 0.0, 1.0)
        d = np.linalg.norm(p - a - t[..., None] * ba, axis=-1) - (self.r1 + (self.r2 - self.r1) * t)
        return d * self.q.min()


class Field:
    def __init__(self, fill=0.05):
        self.shape = tuple(np.ceil((HI - LO) / VOX).astype(int) + 1)
        self.d = np.full(self.shape, fill, np.float32)

    def _sl(self, lo, hi):
        i0 = np.clip(np.floor((lo - LO) / VOX).astype(int), 0, np.array(self.shape) - 1)
        i1 = np.clip(np.ceil((hi - LO) / VOX).astype(int) + 1, 1, np.array(self.shape))
        return tuple(slice(int(a), int(b)) for a, b in zip(i0, i1))

    def pts(self, sl):
        ax = [LO[i] + VOX * np.arange(sl[i].start, sl[i].stop, dtype=np.float64) for i in range(3)]
        return np.stack(np.meshgrid(*ax, indexing="ij"), axis=-1)

    def add(self, prim, k=4.0):
        k *= MM
        lo, hi = prim.bbox()
        m = max(k, 0.012) + 0.004
        sl = self._sl(lo - m, hi + m)
        a = self.d[sl].astype(np.float64)
        b = prim.dist(self.pts(sl))
        h = np.clip(0.5 + 0.5 * (b - a) / k, 0.0, 1.0)
        self.d[sl] = (b + (a - b) * h - k * h * (1 - h)).astype(np.float32)

    def cut(self, prim, k=4.0):
        k *= MM
        lo, hi = prim.bbox()
        sl = self._sl(lo - k - 0.004, hi + k + 0.004)
        a = self.d[sl].astype(np.float64)
        b = -prim.dist(self.pts(sl))
        h = np.clip(0.5 - 0.5 * (b - a) / k, 0.0, 1.0)
        self.d[sl] = (b + (a - b) * h + k * h * (1 - h)).astype(np.float32)

    def merge(self, other, k):
        k *= MM
        a, b = self.d, other.d
        h = np.clip(0.5 + 0.5 * (b - a) / k, 0.0, 1.0)
        self.d = b + (a - b) * h - k * h * (1 - h)


def frame(u, back):
    """Columns: side, back, forward for an ellipsoid lying along u."""
    u = H._n(u)
    b = H._n(back - u * (back @ u))
    return np.stack([np.cross(u, b), b, u], axis=1)


def palm(f):
    for a, b, r1, r2 in [((-13, 1, -6), (-26, 1.5, -84), 15.5, 13.6), ((-4, 3, -6), (-6, 4.5, -88), 16.5, 14.2),
                         ((7, 2, -6), (14, 2.5, -83), 15.5, 13.4), ((16, -1, -6), (30.5, -2.5, -74), 14.0, 12.6)]:
        f.add(Cone(a, b, r1, r2), k=11.0)
    # the ball of the thumb and the heel of the hand
    d = np.array([-28.0, -8.0, -38.0])
    f.add(Ell((-27, -11, -40), (14.5, 14.0, 30), frame(d, np.array([-0.5, 0.6, 0.4]))), k=10.0)
    f.add(Ell((28, -10.5, -36), (13.5, 12.5, 33)), k=11.0)
    # pads under the knuckles
    for x, y, z in [(-25, -7, -84), (-5, -6.5, -89), (14, -7, -85), (30, -9.5, -75)]:
        f.add(Ell((x, y, z), (11, 8.5, 11)), k=7.0)
    f.cut(Ell((1, -26, -56), (15, 8.5, 24)), k=10.0)
    # wrist and cuff: an oval sleeve of knit that ends in a rolled hem
    f.add(Cone((0, -1, -8), (0, -1, 74), 21.5, 26.5, squash=(1.32, 1.0, 1.0)), k=16.0)
    f.add(Cone((0, -1, H.CUFF_Z - 2.6), (0, -1, H.CUFF_Z - 2.4), 27.2, 27.2, squash=(1.32, 1.0, 0.12)), k=1.6)


def finger(f, name):
    pts, dirs, sides, r = H.chain(name)
    k = 5.0
    for i in range(3):
        f.add(Cone(pts[i], pts[i + 1], r[i], r[i + 1], m=True), k=k)
    for i in range(1, 3):
        back = np.cross(sides[i], (dirs[i - 1] + dirs[i]) * 0.5)
        ax = (dirs[i - 1] + dirs[i]) * 0.5
        # knobbly on the back of the joint, a little pad of glove bunching on the inside
        rr = r[i] / MM
        f.add(Ell(pts[i] / MM + back * rr * 0.2, (rr * 0.88, rr * 0.86, rr * 1.0), frame(ax, back)), k=6.0)
    # the pads on the inside of the finger between the joints
    for i in range(3):
        back = np.cross(sides[i], dirs[i])
        rr = (r[i] + r[i + 1]) * 0.5 / MM
        L = np.linalg.norm(pts[i + 1] - pts[i]) / MM
        c = (pts[i] * 0.45 + pts[i + 1] * 0.55) / MM - back * rr * (0.2 if i < 2 else 0.16)
        f.add(Ell(c, (rr * 0.94, rr * 0.88, L * 0.5), frame(dirs[i], back)), k=5.0)


def build():
    base = Field()
    palm(base)
    # the thumb first (it melts into its ball), then the fingers; neighbours hardly melt together
    th = Field()
    finger(th, "thumb")
    base.merge(th, 8.0)
    fs = Field()
    for name in H.FINGERS:
        one = Field()
        finger(one, name)
        fs.merge(one, 1.6)
    base.merge(fs, 7.0)
    # little webs between the fingers
    for a, b in [("index", "middle"), ("middle", "ring"), ("ring", "little")]:
        pa, da = H.finger_points(a)
        pb, db = H.finger_points(b)
        c = (pa[0] + da[0] * 0.016 + pb[0] + db[0] * 0.016) * 0.5 / MM
        base.add(Ell(c + np.array([0, -3.0, 0]), (7.5, 7.0, 11.0)), k=5.0)
    # and between the thumb and the hand
    base.add(Cone((-36, -9, -50), (-31, -5, -74), 6.0, 8.5), k=10.0)
    # cut the cuff square
    g = base.pts((slice(0, base.shape[0]), slice(0, base.shape[1]), slice(0, base.shape[2])))
    end = g[..., 2] - H.CUFF_Z * MM
    k = 0.0022
    h = np.clip(0.5 - 0.5 * (end - base.d) / k, 0, 1)
    base.d = (end + (base.d - end) * h + k * h * (1 - h)).astype(np.float32)
    return base


def main():
    out = sys.argv[1]
    t = time.time()
    f = build()
    v, fc, _, _ = measure.marching_cubes(f.d, 0.0, spacing=(VOX,) * 3)
    v = v + LO
    # smooth normals straight from the field
    from scipy.ndimage import gaussian_filter, map_coordinates
    d = gaussian_filter(f.d, 1.0)
    ix = ((v - LO) / VOX).T
    n = np.stack([map_coordinates(np.gradient(d, axis=i), ix, order=1) for i in range(3)], axis=1)
    n /= np.linalg.norm(n, axis=1, keepdims=True)
    # marching cubes gives faces that look inwards for a field that grows outwards: turn them round
    a, b, c = v[fc[:, 0]], v[fc[:, 1]], v[fc[:, 2]]
    fn = np.cross(b - a, c - a)
    if (np.sum(fn * n[fc[:, 0]], axis=1) > 0).mean() < 0.5:
        fc = fc[:, ::-1]
    np.savez_compressed(out, verts=v.astype(np.float32), faces=fc.astype(np.int32), normals=n.astype(np.float32),
                        field=f.d[::3, ::3, ::3], lo=LO, vox=VOX * 3)
    print("hand: %d verts, %d tris, %.1f s" % (len(v), len(fc), time.time() - t))


if __name__ == "__main__":
    main()
