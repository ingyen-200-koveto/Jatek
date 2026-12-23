# The sleeves of the first-person arms. A tube of cloth sits round a forearm and is pushed towards
# the wrist; a small position-based cloth solver finds the folds (they lean both ways: with one lean, or with
# much of a twist, they join up into a screw).
#
#   python3 tools/blender/sleeve.py coat|knit|arm OUT.npz
#
# Forearm space: the wrist is the origin, +z runs to the elbow, +y is the back of the arm. Metres.

import math
import sys
import time

import numpy as np


def arm_r(z):
    """Half axes of the forearm (x, y) at z metres from the wrist."""
    k = np.clip(np.asarray(z, float) / 0.27, 0, 1.0)
    b = np.sin(k * math.pi * 0.62) ** 1.3
    return 0.0265 + 0.0185 * b, 0.0205 + 0.0205 * b


def grid_arrays(P, rows, cols, v):
    """Triangles, UVs (u round, v from the list, one per ring) and normals for a tube."""
    j, i = np.meshgrid(np.arange(rows), np.arange(cols), indexing="ij")
    j, i = j.ravel(), i.ravel()
    i1 = (i + 1) % cols
    a, b, c, d = j * cols + i, j * cols + i1, (j + 1) * cols + i1, (j + 1) * cols + i
    T = np.concatenate([np.stack([a, b, c], 1), np.stack([a, c, d], 1)]).astype(np.int32)
    u0, u1 = i / cols, (i + 1) / cols
    v0, v1 = v[j], v[j + 1]
    UV = np.concatenate([np.stack([np.stack([u0, v0], 1), np.stack([u1, v0], 1), np.stack([u1, v1], 1)], 1),
                         np.stack([np.stack([u0, v0], 1), np.stack([u1, v1], 1), np.stack([u0, v1], 1)], 1)])
    fn = np.cross(P[T[:, 1]] - P[T[:, 0]], P[T[:, 2]] - P[T[:, 0]])
    mid = P[T].mean(axis=1)
    if (np.sum(fn[:, :2] * mid[:, :2], axis=1) > 0).mean() < 0.5:
        T, UV, fn = T[:, ::-1], UV[:, ::-1], -fn
    N = np.zeros_like(P)
    for k in range(3):
        np.add.at(N, T[:, k], fn)
    N /= np.maximum(np.linalg.norm(N, axis=1, keepdims=True), 1e-12)
    return T, UV, N


def smooth(G, n):
    for _ in range(n):
        H = G.copy()
        H[1:-1] = (G[1:-1] * 2 + G[:-2] + G[2:] + np.roll(G, 1, 1)[1:-1] + np.roll(G, -1, 1)[1:-1]) / 6
        G = H
    return G


class Cloth:
    def __init__(self, G, w):
        self.x = G.copy()
        self.v = np.zeros_like(G)
        self.w = w[..., None]
        self.cons = []

    def link(self, dj, di, k):
        """Springs between each vertex and the one (dj, di) further on; two halves so that no two
        springs of a half share a vertex."""
        R, C, _ = self.x.shape
        j = np.arange(R - dj)
        i = np.arange(C)
        J, I = np.meshgrid(j, i, indexing="ij")
        col = (J // dj) % 2 if dj else (I // di) % 2
        J2, I2 = J + dj, (I + di) % C
        L = np.linalg.norm(self.x[J, I] - self.x[J2, I2], axis=-1)
        for c in (0, 1):
            m = col == c
            a, b = (J[m], I[m]), (J2[m], I2[m])
            self.cons.append((a, b, L[m], k))

    def step(self, dt, it, g, collide, damp):
        old = self.x.copy()
        self.v = (self.v + g * dt * (self.w > 0)) * damp
        self.x = self.x + self.v * dt * (self.w > 0)
        for _ in range(it):
            for a, b, L, k in self.cons:
                pa, pb = self.x[a], self.x[b]
                wa, wb = self.w[a], self.w[b]
                d = pb - pa
                n = np.linalg.norm(d, axis=-1, keepdims=True)
                s = wa + wb
                c = np.where(s > 0, k * (n - L[:, None]) / np.maximum(n, 1e-9) / np.maximum(s, 1e-9), 0.0) * d
                self.x[a] = pa + wa * c
                self.x[b] = pb - wb * c
            collide(self.x)
        self.v = (self.x - old) / dt


def cloth(kind):
    coat = kind == "coat"
    rows, cols = (112, 84) if coat else (100, 80)
    z0, z1 = (0.036, 0.50) if coat else (0.030, 0.50)
    push = 0.066 if coat else 0.056
    tw = math.radians(6 if coat else 9)
    k = np.linspace(0, 1, rows + 1)[:, None]
    a = (np.arange(cols) / cols * 2 * math.pi)[None, :]
    if coat:
        rx, ry = 0.0465 + 0.010 * k, 0.0400 + 0.014 * k
    else:
        q = np.minimum(1.0, k * 2.2)
        rx, ry = 0.0405 + 0.020 * q, 0.0335 + 0.024 * q
    rng = np.random.default_rng(4 if coat else 9)
    w0 = np.ones((rows + 1, cols))
    for _ in range(14):
        m, f = rng.integers(1, 5), rng.uniform(4, 26)
        w0 += rng.uniform(0.004, 0.011) * np.sin(a * m + k * f + rng.uniform(0, 6.3))
    G = np.stack([np.cos(a) * rx * w0, np.sin(a) * ry * w0 - 0.001, np.broadcast_to(z0 + (z1 - z0) * k, w0.shape)], axis=-1)
    hem = 4 if coat else 12
    inv = np.ones((rows + 1, cols))
    inv[: hem + 1] = 0.0 if coat else np.linspace(0.0, 0.25, hem + 1)[:, None]
    inv[-3:] = 0.0
    c = Cloth(G, inv)
    st = 0.95 if coat else 0.7
    c.link(1, 0, st)
    c.link(0, 1, st)
    c.link(1, 1, 0.6 if coat else 0.3)
    c.link(1, -1, 0.6 if coat else 0.3)
    # bending: springs that skip vertices keep the folds broad
    c.link(2, 0, 0.35 if coat else 0.4)
    c.link(4, 0, 0.10 if coat else 0.22)
    c.link(0, 2, 0.3)
    c.link(0, 4, 0.10 if coat else 0.2)

    # start already pushed up and twisted, every ring by its share: the cloth has too much length
    # everywhere and has to go into folds
    kk = np.broadcast_to(k, w0.shape)
    co, si = np.cos(tw * kk), np.sin(tw * kk)
    bump = np.ones_like(w0)
    for _ in range(26):
        m, f = rng.integers(-3, 4), rng.uniform(22, 60)
        bump += rng.uniform(0.012, 0.03) * np.sin(a * m + k * f + rng.uniform(0, 6.3)) * np.sin(math.pi * np.clip(k, 0, 1)) ** 0.5
    x, y, z = G[..., 0] * bump, G[..., 1] * bump, G[..., 2]
    c.x = np.stack([x * co - y * si, x * si + y * co, z - push * kk], axis=-1)

    def collide(x):
        ax, ay = arm_r(x[..., 2])
        ax, ay = ax + 0.004, ay + 0.004
        q = np.sqrt((x[..., 0] / ax) ** 2 + ((x[..., 1] + 0.001) / ay) ** 2)
        hit = q < 1.0
        f = np.where(hit, 1 / np.maximum(q, 1e-6), 1.0)
        x[..., 0] *= f
        x[..., 1] = (x[..., 1] + 0.001) * f - 0.001
        # cloth on the arm does not slide along it
        x[..., 2] = np.where(hit, x[..., 2] * 0.9 + c.z0 * 0.1, x[..., 2])

    for s in range(70):
        c.z0 = c.x[..., 2].copy()
        c.step(1 / 60, 10, np.array([0, -0.45, 0.0]), collide, 0.86)
    G = smooth(c.x, 2 if coat else 4)
    # shade in the folds
    r = np.linalg.norm(G[..., :2], axis=-1)
    sm = r.copy()
    for _ in range(40):
        sm[1:-1] = (sm[1:-1] + sm[:-2] + sm[2:] + np.roll(sm, 1, 1)[1:-1] + np.roll(sm, -1, 1)[1:-1]) / 5
    sh = np.clip(0.62 + (r - sm) / 0.010, 0.0, 1.0)
    # a folded edge: the cloth turns in at the opening, so it reads as a thick hem
    r0 = G[0]
    c0 = r0.mean(axis=0)
    inner = c0 + (r0 - c0) * (0.93 if coat else 0.9)
    lip = c0 + (r0 - c0) * 0.965 - np.array([0, 0, 0.0016])
    deep = inner + np.array([0, 0, 0.03])
    P = np.concatenate([deep, inner, lip, G.reshape(-1, 3)])
    v = np.concatenate([[-0.03, 0.0, 0.0], np.linspace(0.0, z1 - z0, rows + 1)])
    T, UV, N = grid_arrays(P, rows + 3, cols, v)
    C = np.concatenate([np.full(cols, 0.05), np.full(cols, 0.3), np.full(cols, 0.8), sh.ravel()])
    C = np.stack([C, np.zeros(len(C)), np.zeros(len(C)), np.ones(len(C))], axis=1)
    if coat:
        P, T, UV, N, C = strap(G, P, T, UV, N, C)
    return P, T, UV, N, C


def strap(G, P, T, UV, N, C):
    """The little strap that draws the cuff in, with a press stud: follows the sleeve near its edge."""
    rows, cols, _ = G.shape
    j = 6
    a0, a1 = 0.09, 0.36                 # round the sleeve, in turns: over the back, thumb side
    ring = G[j]
    n = 26
    u = np.linspace(a0, a1, n) * cols
    i0 = np.floor(u).astype(int) % cols
    f = (u % 1.0)[:, None]
    mid = ring[i0] * (1 - f) + ring[(i0 + 1) % cols] * f
    cen = ring.mean(axis=0)
    out = mid - cen
    out[:, 2] = 0
    out /= np.linalg.norm(out, axis=1, keepdims=True)
    # taut over the hollows: a running mean of the radius, never under the cloth
    rad = np.sum((mid - cen) * out, axis=1)
    near = np.max([np.sum((G[q][i0] - cen) * out, axis=1) for q in range(j - 4, j + 5)], axis=0)
    sm = np.convolve(np.pad(near, 6, mode="edge"), np.ones(13) / 13, mode="valid")
    rad = np.maximum(sm, near) + 0.0012
    base = cen + out * rad[:, None]
    # cross-section: a flat band with rounded edges
    prof = [(-0.0095, 0.0), (-0.0092, 0.0016), (-0.0075, 0.0024), (0.0, 0.0026), (0.0075, 0.0024), (0.0092, 0.0016), (0.0095, 0.0)]
    m = len(prof)
    V = []
    for q in range(n):
        end = min(1.0, min(q, n - 1 - q) / 2.5 + 0.35) if q >= n - 4 else 1.0
        for z, h in prof:
            V.append(base[q] + np.array([0, 0, z * end]) + out[q] * h)
    V = np.array(V)
    F = []
    for q in range(n - 1):
        for e in range(m - 1):
            a, b, c, d = q * m + e, q * m + e + 1, (q + 1) * m + e + 1, (q + 1) * m + e
            F += [(a, b, c), (a, c, d)]
    c0 = (n - 1) * m
    F += [(c0, c0 + e, c0 + e + 1) for e in range(1, m - 1)]
    col = np.tile([0.9, 0.5, 0.0, 1.0], (len(V), 1))
    # the stud: a domed cap with a rim
    s = n - 5
    o, z = out[s], np.array([0, 0, 1.0])
    t = np.cross(o, z)
    c1 = base[s] + o * 0.0026
    k0 = len(V)
    rings = [(0.0056, 0.0), (0.0058, 0.0009), (0.0050, 0.0016), (0.0038, 0.0014), (0.0030, 0.0021), (0.0, 0.0026)]
    sv, seg = [], 16
    for r, h in rings:
        for q in range(seg):
            an = 2 * math.pi * q / seg
            sv.append(c1 + t * math.cos(an) * r + z * math.sin(an) * r + o * h)
    for r in range(len(rings) - 1):
        for q in range(seg):
            a, b = k0 + r * seg + q, k0 + r * seg + (q + 1) % seg
            F += [(a, b, b + seg), (a, b + seg, a + seg)]
    V = np.concatenate([V, np.array(sv)])
    col = np.concatenate([col, np.tile([1.0, 1.0, 0.0, 1.0], (len(sv), 1))])
    F = np.array(F, np.int32)
    fn = np.cross(V[F[:, 1]] - V[F[:, 0]], V[F[:, 2]] - V[F[:, 0]])
    dirs = V[F].mean(axis=1) - cen
    dirs[:, 2] = 0
    flip = np.sum(fn * dirs, axis=1) < 0
    F[flip] = F[flip][:, ::-1]
    fn[flip] *= -1
    nn = np.zeros_like(V)
    for q in range(3):
        np.add.at(nn, F[:, q], fn)
    nn /= np.maximum(np.linalg.norm(nn, axis=1, keepdims=True), 1e-12)
    uv = np.tile([0.02, 0.44], (len(V), 1))          # a plain bit of the coat's texture
    uv[:, 0] += np.arange(len(V)) % m * 0.002
    uv[:, 1] += np.arange(len(V)) // m * 0.0004
    k = len(P)
    return (np.concatenate([P, V]), np.concatenate([T, F + k]), np.concatenate([UV, uv[F]]),
            np.concatenate([N, nn]), np.concatenate([C, col]))


def bare():
    """The bare forearm: thinner at the wrist, with the two big muscles and the wrist's knob."""
    rows, cols = 90, 44
    k = np.linspace(0, 1, rows + 1)[:, None]
    a = (np.arange(cols) / cols * 2 * math.pi)[None, :]
    z = -0.004 + 0.40 * k
    rx, ry = arm_r(z)
    # squeezed by the glove's cuff (it ends 66 mm up the arm), swelling out a little above it
    sq = 1.0 / (1.0 + np.exp((z - 0.0715) / 0.0022))
    rx = rx * (1 - sq) + np.minimum(rx, 0.0318) * sq + 0.0008 * np.exp(-((z - 0.080) / 0.007) ** 2)
    ry = ry * (1 - sq) + np.minimum(ry, 0.0235) * sq + 0.0008 * np.exp(-((z - 0.080) / 0.007) ** 2)
    m = np.exp(-((z - 0.17) / 0.09) ** 2)
    r = 1.0 + 0.09 * m * np.maximum(0, np.cos(a - 0.6)) ** 2 + 0.08 * m * np.maximum(0, np.cos(a - 3.6)) ** 2
    knob = 0.0032 * np.exp(-((z - 0.012) / 0.013) ** 2) * np.maximum(0, np.cos(a - 0.75)) ** 8
    P = np.stack([np.cos(a) * (rx * r + knob), np.sin(a) * (ry * r + knob) - 0.001, np.broadcast_to(z, r.shape)], axis=-1).reshape(-1, 3)
    T, UV, N = grid_arrays(P, rows, cols, np.linspace(0, 0.40, rows + 1))
    return P, T, UV, N, np.tile([1.0, 0.0, 0.0, 1.0], (len(P), 1))


def main():
    kind, out = sys.argv[1:3]
    t = time.time()
    P, T, UV, N, C = bare() if kind == "arm" else cloth(kind)
    np.savez_compressed(out, **{kind + ".v": P, kind + ".t": T, kind + ".uv": UV, kind + ".n": N, kind + ".c": C})
    r = np.hypot(P[:, 0], P[:, 1])
    print("%s: %d verts, %d tris, z %.3f..%.3f, r %.3f..%.3f, %.1f s" % (kind, len(P), len(T), P[:, 2].min(), P[:, 2].max(), r.min(), r.max(), time.time() - t))


if __name__ == "__main__":
    main()
