"""Drops snail shells into the pickers' containers and writes where they come to rest.

  python3 tools/heaps.py scripts/heaps.gd

Each heap is a list of shells (x, y, z, size) over the level the container is filled to, lowest
first, so showing the first few of them looks like a handful on the bottom. The walls follow the
models in tools/blender/gear.py: for every container there is its inner outline at a given height.
"""
import math
import os
import sys

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
T = np.linspace(0, 2 * math.pi, 72, endpoint=False)


def bucket(y):
    r = 0.1085 + (y - 0.01) * 0.136
    return np.stack([np.cos(T) * r, np.sin(T) * r], 1)


def basket(y):
    r = float(np.interp(y, [0.0, 0.03, 0.07, 0.12, 0.17, 0.21], [0.140, 0.156, 0.171, 0.184, 0.193, 0.197]))
    return np.stack([np.cos(T) * (r * 1.3 - 0.011), np.sin(T) * (r - 0.011)], 1)


def back(y):
    q = min(1.0, max(0.0, y / 0.56))
    a, b = 0.122 + 0.094 * (q ** 0.85), 0.098 + 0.066 * (q ** 0.85)
    c, s = np.cos(T), np.sin(T)
    x = np.sign(c) * np.abs(c) ** 0.86 * a
    z = np.where(s > 0, s * b, -(np.abs(s) ** 0.55) * b * 0.52)
    P = np.stack([x, z], 1)
    m = np.array([0, (P[:, 1].max() + P[:, 1].min()) / 2])
    d = P - m
    return m + d * (1 - 0.018 / np.linalg.norm(d, axis=1, keepdims=True))


def bag(y):
    """The orchard bag on the chest: taska_ring in tools/blender/gear2.py, and its lining."""
    q = min(1.0, max(0.0, y / 0.375))
    up = lambda e: (lambda k: k * k * (3 - 2 * k))(min(1.0, max(0.0, 1 - q / e)))
    a = 0.150 + 0.012 * math.sin(q * math.pi) - 0.030 * up(0.18)
    b = 0.082 + 0.040 * math.sin(q ** 0.75 * math.pi) - 0.028 * up(0.15)
    c, s = np.cos(T), np.sin(T)
    x = np.sign(c) * np.abs(c) ** 0.70 * a
    z = np.where(s > 0, np.abs(s) ** 0.82 * b, -np.abs(s) ** 0.62 * 0.074 * (1 - 0.25 * up(0.15)))
    P = np.stack([x, z], 1)
    return P + (np.array([0, 0.012]) - P) * 0.045


def can(y):
    """The milk can (kanna in the same file): only as much of it as can be seen through its neck."""
    return np.stack([np.cos(T) * 0.100, 0.075 + np.sin(T) * 0.100], 1)


_sack = None


def sack(y):
    """The full sack's own folds, from the cloth simulation."""
    global _sack
    if _sack is None:
        e, f = [np.load(os.path.join(HERE, "blender", "sack_%s.npy" % k)).astype(float) for k in ("empty", "full")]
        f[..., 1] -= min(e[..., 1].min(), f[..., 1].min())
        _sack = f
    y = min(y, 0.32)
    out = []
    for j in range(_sack.shape[1]):
        c = _sack[:, j]
        for i in range(len(c) - 1):
            a, b = c[i, 1], c[i + 1, 1]
            if (a - y) * (b - y) <= 0 and a != b:
                out.append((c[i] + (c[i + 1] - c[i]) * (y - a) / (b - a))[[0, 2]])
                break
    P = np.array(out)
    m = P.mean(0)
    d = P - m
    return m + d * (1 - 0.007 / np.linalg.norm(d, axis=1, keepdims=True))


class Walls:
    """How far the wall is at any point, looked up from outlines taken every 2 cm."""

    STEP, H = 0.02, 11

    def __init__(self, ring, level):
        P = ring(level + self.H * self.STEP)
        self.lo = P.min(0) - 0.01
        self.n = 96
        self.cell = (P.max(0) + 0.01 - self.lo) / (self.n - 1)
        gx, gz = np.meshgrid(self.lo[0] + np.arange(self.n) * self.cell[0], self.lo[1] + np.arange(self.n) * self.cell[1], indexing="ij")
        q = np.stack([gx.ravel(), gz.ravel()], 1)
        self.d = np.stack([self.dist(q, ring(level + i * self.STEP)).reshape(self.n, self.n) for i in range(self.H)])

    @staticmethod
    def dist(q, P):
        """Signed distance to a polygon, positive inside."""
        A, B = P, np.roll(P, -1, 0)
        e = B - A
        best = np.full(len(q), 1e9)
        ins = np.zeros(len(q), bool)
        for a, b, d in zip(A, B, e):
            t = np.clip(((q - a) @ d) / max(d @ d, 1e-12), 0, 1)
            best = np.minimum(best, np.linalg.norm(q - (a + t[:, None] * d), axis=1))
            c = (a[1] > q[:, 1]) != (b[1] > q[:, 1])
            with np.errstate(divide="ignore", invalid="ignore"):
                ins ^= c & (q[:, 0] < d[0] * (q[:, 1] - a[1]) / (d[1] if d[1] else 1e-12) + a[0])
        return np.where(ins, best, -best)

    def at(self, x, z, y):
        k = min(max(y / self.STEP, 0.0), self.H - 1.001)
        i = int(k)
        k -= i
        u = min(max((x - self.lo[0]) / self.cell[0], 0.0), self.n - 1.001)
        v = min(max((z - self.lo[1]) / self.cell[1], 0.0), self.n - 1.001)
        a, b = int(u), int(v)
        g = self.d[i, a:a + 2, b:b + 2] * (1 - k) + self.d[i + 1, a:a + 2, b:b + 2] * k
        fu, fv = u - a, v - b
        d = (g[0, 0] * (1 - fv) + g[0, 1] * fv) * (1 - fu) + (g[1, 0] * (1 - fv) + g[1, 1] * fv) * fu
        n = np.array([(g[1, 0] - g[0, 0]) * (1 - fv) + (g[1, 1] - g[0, 1]) * fv, (g[0, 1] - g[0, 0]) * (1 - fu) + (g[1, 1] - g[1, 0]) * fu]) / self.cell
        l = np.linalg.norm(n)
        return d, n / l if l > 1e-6 else np.array([1.0, 0.0])


def drop(ring, level, n, size, seed):
    """n balls dropped one by one inside the walls; of a few falls each keeps the lowest rest."""
    r = np.random.default_rng(seed)
    W = Walls(ring, level)
    P = np.zeros((0, 3))
    R = np.zeros(0)
    lo, hi = W.lo + 0.02, W.lo + W.cell * (W.n - 1) - 0.02
    for i in range(n):
        best = None
        rad = size * 0.5 * r.uniform(0.86, 1.1)
        for _ in range(16):
            p = np.array([r.uniform(lo[0], hi[0]), 0.25, r.uniform(lo[1], hi[1])])
            if W.at(p[0], p[2], 0.2)[0] < rad:
                continue
            step = rad * 0.3
            for it in range(260):
                q = p.copy()
                q[1] = max(q[1] - step, rad)
                for _k in range(3):
                    if len(P):
                        v = q - P
                        l = np.sqrt((v * v).sum(1))
                        o = (R + rad) - l
                        for j in np.nonzero(o > 0)[0]:
                            q += v[j] / max(l[j], 1e-9) * o[j]
                    d, nn = W.at(q[0], q[2], q[1])
                    if d < rad:
                        q[[0, 2]] += nn * (rad - d)
                    q[1] = max(q[1], rad)
                if np.abs(q - p).max() < 2e-5:
                    step *= 0.5
                    if step < 1e-4:
                        break
                p = q
            if len(P):
                l = np.linalg.norm(p - P, axis=1)
                if ((R + rad) - l).max() > rad * 0.12:
                    continue
            if W.at(p[0], p[2], p[1])[0] < rad * 0.9:
                continue
            if best is None or p[1] < best[1]:
                best = p
        if best is None:
            continue
        P = np.vstack([P, best])
        R = np.append(R, rad)
    c = P[:, [0, 2]] - P[:, [0, 2]].mean(0)
    o = np.argsort(P[:, 1] + 0.10 * np.hypot(c[:, 0], c[:, 1]))
    return P[o], R[o]


HEAPS = {
    # name: inner outline by height, the level when full, how many, shell size, seed
    "round": (bucket, 0.105, 16, 0.071, 4),
    "oval": (basket, 0.080, 31, 0.073, 5),
    "back": (back, 0.430, 17, 0.073, 6),
    "sack": (sack, 0.205, 17, 0.071, 7),
    "bag": (bag, 0.215, 15, 0.073, 8),
    "can": (can, 0.330, 8, 0.072, 9),
}


def one(k):
    return drop(*HEAPS[k])


def main():
    from multiprocessing import Pool
    with Pool(4) as pool:
        res = dict(zip(HEAPS, pool.map(one, HEAPS, chunksize=1)))
    L = ["class_name Heaps", "extends RefCounted",
         "## Where the shells in a full container lie, worked out by tools/heaps.py: x, y, z over the level", "## the container is filled to, and the shell's size (all in metres), lowest first.", "",
         "const AT := {"]
    for k, (P, R) in res.items():
        print(k, len(P), "shells, top at %.3f" % (P[:, 1] + R).max())
        L.append('\t"%s": [' % k)
        row = ["Vector4(%.4f, %.4f, %.4f, %.4f)" % (p[0], p[1], p[2], r * 2) for p, r in zip(P, R)]
        for i in range(0, len(row), 5):
            L.append("\t\t" + ", ".join(row[i:i + 5]) + ",")
        L.append("\t],")
    L.append("}")
    L += ["", "## The container's inside at the level it is filled to: the dark ground under those shells.", "const LEVEL := {"]
    for k, (ring, level, *_r) in HEAPS.items():
        P = ring(level)
        P = P[:: max(1, len(P) // 36)]
        m = P.mean(0)
        P = m + (P - m) * (1 + 0.002 / np.linalg.norm(P - m, axis=1, keepdims=True))
        L.append('\t"%s": [' % k + ", ".join("Vector2(%.4f, %.4f)" % tuple(p) for p in P) + "],")
    L.append("}")
    open(sys.argv[1], "w").write("\n".join(L) + "\n")


if __name__ == "__main__":
    main()
