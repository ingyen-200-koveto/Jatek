# Rounded primitives that melt into each other: what the animals' bodies are modelled from. Each one
# knows how far a point is from its surface; Field.add() joins them with a soft seam of width k,
# Field.cut() carves one out, and Field.mesh() turns the result into triangles (marching cubes).
#
# Coordinates are the game's: metres, x to the animal's right, y up, the nose towards -z.

import math

import numpy as np
from skimage import measure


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
    """Everything that has been put together so far, as distances on a grid of points `vox` apart."""

    def __init__(self, lo, hi, vox):
        self.lo, self.hi, self.vox = np.asarray(lo, np.float32), np.asarray(hi, np.float32), vox
        self.shape = tuple(np.ceil((self.hi - self.lo) / vox).astype(int) + 1)
        self.d = np.full(self.shape, 0.2, np.float32)
        print("grid", self.shape, "%.1f M points" % (np.prod(self.shape) / 1e6))

    def _slices(self, lo, hi):
        i0 = np.clip(np.floor((lo - self.lo) / self.vox).astype(int), 0, np.array(self.shape) - 1)
        i1 = np.clip(np.ceil((hi - self.lo) / self.vox).astype(int) + 1, 1, np.array(self.shape))
        return tuple(slice(int(a), int(b)) for a, b in zip(i0, i1))

    def _points(self, sl):
        ax = [self.lo[i] + self.vox * np.arange(sl[i].start, sl[i].stop, dtype=np.float64) for i in range(3)]
        X, Y, Z = np.meshgrid(*ax, indexing="ij")
        return np.stack([X, Y, Z], axis=-1)

    def add(self, prim, k=0.02, mirror=False):
        for p in ([prim, _mirror(prim)] if mirror else [prim]):
            lo, hi = p.bbox()
            m = 2.2 * k + 0.02         # (further than the seam: the next piece may reach out here)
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

    def side_at(self, y, z):
        """How far out (x) the surface is at this height and depth."""
        j = int(round((y - self.lo[1]) / self.vox))
        k = int(round((z - self.lo[2]) / self.vox))
        row = self.d[:, j, k]
        inside = np.nonzero(row < 0.0)[0]
        i = int(inside[-1])
        t = row[i] / (row[i] - row[i + 1])
        return float(self.lo[0] + (i + t) * self.vox)

    def mesh(self):
        """The surface as triangles, facing out: (points, faces)."""
        v, f, _, _ = measure.marching_cubes(self.d, 0.0, spacing=(self.vox,) * 3)
        v = (v + self.lo).astype(np.float32)
        a, b, c = v[f[:, 0]], v[f[:, 1]], v[f[:, 2]]
        if np.sum(np.einsum("ij,ij->i", a, np.cross(b, c))) < 0:
            f = f[:, ::-1]
        print("mesh", len(v), "points", len(f), "triangles")
        return v, f.astype(np.int32)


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
