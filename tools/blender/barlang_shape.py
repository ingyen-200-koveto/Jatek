# The cave at the end of the cellar as one surface of rock: limestone lying in beds, cracked along its
# joints and washed out into a hall, and what the water has left there since: flowstone down the walls,
# dripstones hanging and standing, two that have met, straws, fallen blocks along the foot of the walls,
# and a chimney through which roots and a little moonlight come down.
#
#   godot --headless --path . -s tools/barlang_alap.gd -- ALAP.bin
#   python3 tools/blender/barlang_shape.py ALAP.bin OUT.npz
#
# barlang.py (Blender) thins it out and exports it; the round things one can bump into are printed as a
# table for scripts/world_cellar.gd.

import math
import os
import sys
import time

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from sdf import Cone, Ell, Field  # noqa: E402

VOX = 0.047
LO = (-12.4, -0.62, -36.9)
HI = (10.4, 5.0, -13.85)
MOUTH = -22.75                       # where the tunnel opens into the hall
DOOR = -14.02                        # and where it begins, behind the bricks of the wine gallery
LAST = (-6.1, -31.2)
POOL = (3.2, -30.2)
CHIMNEY = ((-5.55, 2.3, -31.75), (-5.05, 5.2, -32.45))
TRACK = [(0.0, -23.0), (-0.6, -25.6), (-1.5, -28.6), (-2.7, -28.3), (-3.8, -29.2), (-4.5, -30.1), (-5.3, -30.15), (-5.85, -30.65)]

# standing dripstones: x, z, height, radius at the foot; the ones marked 1 have grown into the roof
STANDING = [
    (6.35, -31.55, 0, 0.30, 1), (5.45, -32.35, 1.30, 0.25, 0), (4.75, -32.75, 0.85, 0.19, 0), (6.85, -30.75, 0.70, 0.17, 0),
    (5.95, -32.75, 0.55, 0.15, 0), (6.95, -29.75, 0.34, 0.13, 0),
    (-4.30, -25.75, 0, 0.27, 1), (-3.72, -25.10, 0.62, 0.17, 0), (-5.05, -25.45, 0.95, 0.20, 0), (-4.75, -26.45, 0.36, 0.14, 0),
    (3.35, -25.85, 1.05, 0.22, 0), (4.05, -26.35, 0.60, 0.17, 0), (2.75, -25.30, 0.42, 0.14, 0), (4.20, -25.45, 0.30, 0.12, 0),
    (-8.35, -27.65, 1.15, 0.23, 0), (-8.75, -28.55, 0.72, 0.18, 0), (-7.95, -26.95, 0.45, 0.15, 0),
    (-7.45, -32.05, 0.98, 0.21, 0), (-6.95, -32.65, 0.62, 0.17, 0), (-4.75, -32.70, 0.50, 0.16, 0),
    (2.05, -31.55, 0.62, 0.15, 0), (4.25, -29.05, 0.52, 0.13, 0), (3.75, -31.75, 0.74, 0.16, 0),
    (0.95, -33.15, 0.80, 0.20, 0), (0.25, -33.55, 0.48, 0.17, 0),
]
rng = np.random.default_rng(87)


def ss(a, b, x):
    t = np.clip((np.asarray(x, float) - a) / (b - a), 0.0, 1.0)
    return t * t * (3.0 - 2.0 * t)


def read_alap(path):
    a = np.fromfile(path, np.float32)
    x0, z0, st, nx, nz = a[:5]
    g = a[5:].reshape(int(nz), int(nx), 2)
    return float(x0), float(z0), float(st), g[:, :, 0].T, g[:, :, 1].T       # by x, z


ALAP = read_alap(sys.argv[1])


def alap(k, x, z):
    """How far from the cave's outline (k=0, below zero inside), or how high the floor is (k=1)."""
    x0, z0, st = ALAP[:3]
    g = ALAP[3 + k]
    u = np.clip((np.asarray(x, float) - x0) / st, 0, g.shape[0] - 1.001)
    v = np.clip((np.asarray(z, float) - z0) / st, 0, g.shape[1] - 1.001)
    i, j = u.astype(int), v.astype(int)
    fu, fv = u - i, v - j
    return (g[i, j] * (1 - fu) + g[i + 1, j] * fu) * (1 - fv) + (g[i, j + 1] * (1 - fu) + g[i + 1, j + 1] * fu) * fv


# --- noise on the whole grid --------------------------------------------------------------------------------

def _w(n, step, length):
    """Cubic B-spline weights from a lattice `length` apart to n points `step` apart."""
    t = np.arange(n) * step / length + 1.37
    m = int(t[-1]) + 4
    W = np.zeros((n, m), np.float32)
    i = t.astype(int)
    f = t - i
    for k, w in enumerate(((1 - f) ** 3 / 6, (3 * f ** 3 - 6 * f ** 2 + 4) / 6, (-3 * f ** 3 + 3 * f ** 2 + 3 * f + 1) / 6, f ** 3 / 6)):
        W[np.arange(n), i - 1 + k] = w
    return W


def noise(shape, step, length, seed):
    """Smooth noise of this wavelength, about -1..1."""
    l3 = length if isinstance(length, tuple) else (length,) * 3
    Ws = [_w(shape[a], step, l3[a]) for a in range(3)]
    c = np.random.default_rng(seed).uniform(-1, 1, [W.shape[1] for W in Ws]).astype(np.float32)
    c = np.tensordot(Ws[0], c, (1, 0))
    c = np.einsum("jb,ibc->ijc", Ws[1], c, optimize=True)
    return (c @ Ws[2].T) * 2.1


def build():
    f = Field(LO, HI, VOX)
    n = f.shape
    xs, ys, zs = (LO[a] + VOX * np.arange(n[a]) for a in range(3))
    X2, Z2 = np.meshgrid(xs, zs, indexing="ij")
    cd = alap(0, X2, Z2).astype(np.float32)
    s = (-cd + 0.16)[:, None, :]                                     # how far in from the wall
    Y = ys[None, :, None].astype(np.float32)
    n1 = noise(n, VOX, 2.6, 1)
    n2 = noise(n, VOX, 1.15, 2)
    n3 = noise(n, VOX, 0.52, 3)
    n4 = noise(n, VOX, 0.24, 4)
    # the hall: walls that lean over into the roof, a roof that goes up and down
    broad = noise((n[0], 1, n[2]), VOX, 3.4, 5)
    high = 3.15 + 0.60 * broad + 0.55 * np.exp(-(((X2 - POOL[0]) / 3.0) ** 2 + ((Z2 - POOL[1]) / 2.6) ** 2))[:, None, :]
    # (over the mouth of the tunnel it comes down low)
    high = high - 0.75 * ss(-25.2, -23.4, Z2)[:, None, :]
    R, p = 2.5, 2.5
    u = np.clip(1.0 - s / R, 0.0, None)
    v = np.clip(Y, 0.0, None) / high
    E = (u ** p + v ** p) ** (1.0 / p)
    air = (1.0 - E) * R
    wall = ss(0.10, 0.45, u)                                         # 1 on the walls, 0 under the roof
    # flowstone: where water has run down the walls it has laid a smooth, ribbed curtain over the rock
    flow = np.zeros((n[0], n[2]), np.float32)
    for x, z, r in ((-0.6, -34.2, 1.7), (7.4, -31.6, 1.7), (-9.4, -28.2, 1.4), (-5.2, -24.6, 1.3), (-7.6, -33.0, 1.1), (4.0, -24.9, 1.2)):
        flow = np.maximum(flow, ss(r, r * 0.45, np.hypot(X2 - x, Z2 - z)))
    F = flow[:, None, :] * wall
    # the beds: ledges and hollows, each a hand to a forearm thick, dipping a little to the east
    yb = Y + 0.055 * X2[:, None, :] + 0.03 * Z2[:, None, :] + 0.16 * n1
    t = yb / 0.43
    i = np.floor(t).astype(int)
    fr = (t - i).astype(np.float32)
    out = np.random.default_rng(6).uniform(-1, 1, 64).astype(np.float32)
    bed = out[i % 64] * (1 - ss(0.80, 1.0, fr)) + out[(i + 1) % 64] * ss(0.80, 1.0, fr)
    notch = np.exp(-((np.minimum(fr, 1 - fr) / 0.10) ** 2)).astype(np.float32)
    beds = 0.13 * bed + 0.10 * notch * (0.5 + 0.5 * n2)
    # upright cracks, two sets across each other
    cracks = np.zeros(n, np.float32)
    for ang, ln, dp in ((0.5, 1.9, 0.13), (2.0, 2.6, 0.16), (1.2, 4.3, 0.20)):
        q = (X2 * math.cos(ang) + Z2 * math.sin(ang))[:, None, :] / ln + 0.16 * n1 + 0.05 * n2
        e = np.abs(q - np.round(q)) * ln
        cracks = np.maximum(cracks, dp * np.exp(-((e / 0.055) ** 2)))
    rough = 0.24 * n1 + 0.15 * n2 + 0.075 * n3 + 0.030 * n4 + beds * (0.35 + 0.65 * wall) + cracks * (0.5 + 0.5 * n2)
    ribs = np.arctan2(Z2 - (-28.6), X2 + 1.0)[:, None, :] * 34.0 + 1.2 * n1
    silk = -0.10 + 0.035 * np.cos(ribs) + 0.05 * n2 - 0.14 * np.exp(-((Y - 0.25) / 0.5) ** 2)
    air = air + rough * (1 - F) + silk * F
    # nobody hits their head, or walks into rock that is not there to be touched
    room = np.minimum(s - 0.20, 1.62 + 0.10 * n2 - Y)
    k = 0.22
    h = np.clip(0.5 + 0.5 * (room - air) / k, 0, 1)
    air = air + (room - air) * h + k * h * (1 - h)
    # the way in: a tunnel somebody hewed with a pick, long after the water had gone; at its near end it is
    # a little narrower than the opening in the bricks, so that no gap shows round it
    ax = np.abs(X2)[:, None, :]
    zz = Z2[:, None, :]
    pick = 0.045 * n3 + 0.030 * n4 + 0.05 * n2
    door = ss(-14.9, -14.1, zz)
    half = 0.90 + pick * (1 - door) - 0.07 * door
    top = 1.60 + 0.24 * np.sqrt(np.clip(1 - (ax / 0.95) ** 2, 0, 1)) + pick * (1 - 0.7 * door) + 0.06 * n1 * (1 - door)
    way = np.minimum(np.minimum(half - ax, top - Y), zz + 26.0)
    k = 0.10
    h = np.clip(0.5 + 0.5 * (way - air) / k, 0, 1)
    air = air + (way - air) * h + k * h * (1 - h)
    # a fall of stone along one side, half way
    air = np.minimum(air, np.hypot(np.hypot((X2 - 0.92) / 0.62, (Z2 + 19.0) / 0.95)[:, None, :], (Y - 0.02 - 0.25 * n3) / 0.62) * 0.6 - 0.6 + 0.10 * n4 + 0.10 * n3)
    air = np.maximum(air, zz - DOOR)
    f.d = air.astype(np.float32)                                     # rock where it is below zero
    # the chimney, off to the side over the crate
    a, b = (np.array(c, float) for c in CHIMNEY)
    m = (a + b) * 0.5
    f.cut(Cone(a, m + [0.10, 0, -0.05], 0.50, 0.36), k=0.30)
    f.cut(Cone(m + [0.10, 0, -0.05], b, 0.36, 0.33), k=0.10)
    # blocks fallen from the roof long ago, most of them against the walls
    stones = []
    tries = 0
    while len(stones) < 34 and tries < 6000:
        tries += 1
        x, z = rng.uniform(-11, 9.5), rng.uniform(-35.5, -23.0)
        c = float(alap(0, x, z))
        big = len(stones) < 7
        if not (-0.75 < c < 0.15) if not big else not (-1.15 < c < -0.35):
            continue
        r = rng.uniform(0.30, 0.52) if big else rng.uniform(0.13, 0.30)
        if min(math.hypot(x - q[0], z - q[1]) for q in TRACK) < r + 0.95 or math.hypot(x - LAST[0], z - LAST[1]) < 1.5 or math.hypot(x - POOL[0], z - POOL[1]) < 2.3:
            continue
        if any(math.hypot(x - q[0], z - q[1]) < (r + q[2]) * 0.8 for q in stones) or any(math.hypot(x - q[0], z - q[1]) < r + 0.35 for q in STANDING):
            continue
        stones.append((x, z, r))
        y = float(alap(1, x, z))
        block(f, np.array([x, y + r * rng.uniform(0.18, 0.42), z]), r)
    # the feet and roots of the dripstones swell out of the rock (the stones themselves are made below)
    tops = {}
    for q in STANDING:
        x, z, hgt, r, grown = q
        y = float(alap(1, x, z))
        roof = roof_at(f, x, z)
        tops[(x, z)] = (y, roof)
        f.add(Cone([x, y - 0.35, z], [x, y + 0.06, z], r * 1.9, r * 0.55), k=0.20)
        f.add(Cone([x, roof + 0.3, z], [x, roof - 0.14, z], r * 1.5, r * 0.55), k=0.22)
    # and one great flowstone at the back, like a frozen waterfall: pipes of it down the wall, over steps
    g = np.random.default_rng(12)
    for i in range(19):
        u = i / 18.0
        x = -2.15 + 2.9 * u + g.uniform(-0.06, 0.06)
        z = -34.45 + 0.60 * math.sin(math.pi * u) + g.uniform(-0.10, 0.10)
        up = 1.0 + 2.9 * math.sin(math.pi * u) ** 1.3 + g.uniform(-0.35, 0.35)
        r = g.uniform(0.09, 0.21)
        m = 0.45 * up
        f.add(Cone([x, -0.4, z + 0.16], [x + g.uniform(-0.05, 0.05), m, z - 0.05], r * 1.7, r * 1.05), k=0.09)
        f.add(Cone([x, m, z - 0.05], [x + g.uniform(-0.10, 0.10), up, z - 0.45], r * 1.05, r * 0.55), k=0.10)
    for x, z, y, a, b in ((-1.35, -33.95, 0.05, 0.80, 0.42), (-0.35, -33.72, 0.02, 0.85, 0.40), (0.30, -34.00, 0.10, 0.55, 0.35), (-0.85, -34.02, 0.24, 0.75, 0.36), (-1.65, -34.25, 0.30, 0.45, 0.30)):
        f.add(Ell([x, y, z], [a, 0.20, b]), k=0.12)
    return f, stones, tops


def block(f, c, r):
    """A block with flat sides: a ball with some planes taken off it."""
    lo, hi = c - r * 1.25, c + r * 1.25
    sl = f._slices(lo, hi)
    P = f._points(sl) - c
    d = np.linalg.norm(P * [1.0, 1.15, 1.0], axis=-1) - r * 1.12
    for _ in range(9):
        a = rng.normal(size=3)
        a[1] *= 0.8
        a /= np.linalg.norm(a)
        d = np.maximum(d, P @ a - r * rng.uniform(0.55, 0.82))
    a = f.d[sl]
    k = 0.05
    h = np.clip(0.5 + 0.5 * (d - a) / k, 0, 1)
    f.d[sl] = (d + (a - d) * h - k * h * (1 - h)).astype(np.float32)


def roof_at(f, x, z, below=0.9):
    i = int(round((x - LO[0]) / VOX))
    k = int(round((z - LO[2]) / VOX))
    j0 = int(round((below - LO[1]) / VOX))
    col = f.d[i, j0:, k]
    hit = np.nonzero(col < 0)[0]
    return LO[1] + VOX * (j0 + int(hit[0])) if len(hit) else HI[1]


# --- dripstones ----------------------------------------------------------------------------------------------

def drip(P0, P1, r0, r1, foot, seg, lumps, seed, parts, sharp=1.0):
    """A dripstone from its root P0 to its end P1: thick rings where it grew faster, a flared root."""
    g = np.random.default_rng(seed)
    P0, P1 = np.asarray(P0, float), np.asarray(P1, float)
    ln = np.linalg.norm(P1 - P0)
    nr = max(4, int(ln / 0.055) + 3) if seg > 5 else 3
    t = np.linspace(0, 1, nr)
    rad = r1 + (r0 - r1) * (1 - t) ** sharp
    rad = rad + foot * np.exp(-t * ln / 0.07)
    ring = g.uniform(-1, 1, nr)
    rad = rad * (1 + lumps * ring * np.minimum(1, t * 6))
    bend = g.normal(0, 0.012, (nr, 3)) * ln ** 0.5
    bend[0] = 0
    bend[:, 1] = 0
    ph = g.uniform(0, 6.28)
    a = np.arange(seg) * 2 * math.pi / seg
    out = np.cos(a)[None] * 0.05 * lumps * 4
    v, nn, f = [], [], []
    side = np.sign((P1 - P0)[1]) or 1.0
    for i in range(nr):
        c = P0 + (P1 - P0) * t[i] + bend[i]
        w = rad[i] * (1 + 0.07 * np.sin(a * 3 + ph + i * 0.5) * (seg > 5) + out[0])
        v.append(np.stack([c[0] + np.cos(a) * w, np.full(seg, c[1]), c[2] + np.sin(a) * w], 1))
        slope = np.gradient(rad, t * ln + 1e-6)[i]
        nn.append(np.stack([np.cos(a), np.full(seg, -slope * side), np.sin(a)], 1))
    v.append((P1 + bend[-1] + [0, side * rad[-1] * 0.8, 0])[None])
    nn.append(np.array([[0, side, 0.0]]))
    for i in range(nr - 1):
        for j in range(seg):
            j2 = (j + 1) % seg
            q = [i * seg + j, i * seg + j2, (i + 1) * seg + j2, (i + 1) * seg + j]
            f += [(q[0], q[1], q[2]), (q[0], q[2], q[3])]
    e = nr * seg
    f += [((nr - 1) * seg + j, (nr - 1) * seg + (j + 1) % seg, e) for j in range(seg)]
    v, nn, f = np.concatenate(v), np.concatenate(nn), np.array(f)
    nn /= np.linalg.norm(nn, axis=1, keepdims=True)
    # facing out
    a_, b_, c_ = v[f[:, 0]], v[f[:, 1]], v[f[:, 2]]
    flip = np.einsum("ij,ij->i", np.cross(b_ - a_, c_ - a_), nn[f[:, 0]]) < 0
    f[flip] = f[flip][:, ::-1]
    tt = np.concatenate([np.repeat(t, seg), [1.0]])
    parts.append((v, nn, f, np.stack([np.repeat(np.append(ring, ring[-1]), [seg] * nr + [1]), tt], 1)))


def drips(f, tops):
    parts = []
    k = 0
    for x, z, hgt, r, grown in STANDING:
        k += 1
        y, roof = tops[(x, z)]
        if grown:
            mid = y + (roof - y) * 0.52
            drip([x, y - 0.06, z], [x, mid, z], r, r * 0.42, r * 0.7, 14, 0.09, k, parts, 0.8)
            drip([x, roof + 0.08, z], [x, mid - 0.03, z], r * 0.95, r * 0.40, r * 0.6, 14, 0.09, k + 500, parts, 0.8)
        else:
            drip([x, y - 0.06, z], [x, y + hgt, z], r * 0.80, r * 0.40, r * 0.55, 12, 0.10, k, parts, 0.7)
            ln = min(roof - 1.75, rng.uniform(0.35, 0.95)) if y + hgt > 0.2 else 0.5
            drip([x, roof + 0.06, z], [x, roof - max(0.25, ln), z], r * 0.55, 0.012, r * 0.6, 10, 0.08, k + 700, parts, 1.0)
    # the rest hang where the water found its cracks: in lines and clusters
    seeds = [(rng.uniform(-9.5, 7.5), rng.uniform(-34, -24)) for _ in range(26)]
    n = 0
    for q in range(5000):
        if n >= 190:
            break
        cx, cz = seeds[rng.integers(len(seeds))]
        x, z = cx + rng.normal(0, 0.75), cz + rng.normal(0, 0.45)
        c = float(alap(0, x, z))
        if c > -0.25 or math.hypot(x - CHIMNEY[0][0], z - CHIMNEY[0][2]) < 0.75 or z > -23.6:
            continue
        roof = roof_at(f, x, z)
        if roof > 4.6 or roof < 1.7:
            continue
        ln = min(float(rng.lognormal(-1.25, 0.62)), roof - 1.78)
        if ln < 0.09:
            continue
        r = 0.020 + 0.060 * ln ** 0.8 * rng.uniform(0.7, 1.4)
        drip([x, roof + 0.05, z], [x, roof - ln, z], r, 0.006, r * 1.2, 8 if ln > 0.25 else 6, 0.07, 1000 + q, parts, 1.05)
        n += 1
        if rng.random() < 0.55:                      # straws beside it, thin as a finger
            for _ in range(rng.integers(1, 5)):
                sx, sz = x + rng.normal(0, 0.16), z + rng.normal(0, 0.16)
                if alap(0, sx, sz) > -0.3:
                    continue
                ro = roof_at(f, sx, sz)
                if 1.8 < ro < 4.6:
                    drip([sx, ro + 0.04, sz], [sx, ro - min(rng.uniform(0.06, 0.34), ro - 1.74), sz], 0.0055, 0.0045, 0.006, 5, 0.0, 9000 + q, parts)
    print("dripstones", len(parts), "triangles", sum(len(p[2]) for p in parts))
    return parts


# --- what the light finds ---------------------------------------------------------------------------------------

def sample(d, P):
    q = (P - np.array(LO)) / VOX
    q = np.clip(q, 0, np.array(d.shape) - 1.001)
    i = q.astype(int)
    f = q - i
    r = 0.0
    for a in (0, 1):
        for b in (0, 1):
            for c in (0, 1):
                w = (f[:, 0] if a else 1 - f[:, 0]) * (f[:, 1] if b else 1 - f[:, 1]) * (f[:, 2] if c else 1 - f[:, 2])
                r = r + w * d[i[:, 0] + a, i[:, 1] + b, i[:, 2] + c]
    return r


def shade(d, v, n):
    """How open it is in front of a point, near and further off."""
    k = np.ones(len(v))
    for h, w in ((0.10, 0.30), (0.28, 0.30), (0.70, 0.35)):
        k -= w * np.clip(1.0 - sample(d, v + n * h) / h, 0, 1)
    return np.clip(k, 0.06, 1.0)


def main():
    t0 = time.time()
    f, stones, tops = build()
    print("rock %.1f s" % (time.time() - t0))
    parts = drips(f, tops)
    v, fc = f.mesh()
    # (the end of the rock behind the bricks: only what shows round the opening)
    fc = fc[~((v[fc, 2] > -14.6).all(1) & (np.abs(v[fc, 0]) > 1.25).all(1))]
    used = np.zeros(len(v), int)
    used[fc] = 1
    v, fc = v[used == 1], (np.cumsum(used) - 1)[fc]
    # only what can be seen from inside: the outer side of the box is not there, but rock may hold holes
    v = v.astype(np.float64)
    a, b, c = v[fc[:, 0]], v[fc[:, 1]], v[fc[:, 2]]
    fn = np.cross(b - a, c - a)
    n = np.zeros_like(v)
    for q in range(3):
        np.add.at(n, fc[:, q], fn)
    n /= np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-12)
    # out of the rock is where the field grows
    g = sample(f.d, v + n * 0.05) - sample(f.d, v - n * 0.05)
    if np.mean(g > 0) < 0.5:
        n, fc = -n, fc[:, ::-1]
    ao = shade(f.d, v, n)
    dv = np.concatenate([p[0] for p in parts])
    dn = np.concatenate([p[1] for p in parts])
    dt = np.concatenate([p[3] for p in parts])
    off = np.cumsum([0] + [len(p[0]) for p in parts])
    df = np.concatenate([p[2] + o for p, o in zip(parts, off)])
    dao = np.clip(0.35 + 0.65 * shade(f.d, dv, dn), 0, 1)
    np.savez_compressed(sys.argv[2], v=v.astype(np.float32), f=fc, ao=ao.astype(np.float32), dv=dv.astype(np.float32), dn=dn.astype(np.float32),
                        df=df, dao=dao.astype(np.float32), dt=dt.astype(np.float32), pool=np.array(POOL), standing=np.array(STANDING, float), d=f.d[::2, ::2, ::2].astype(np.float16), lo=np.array(LO), vox=VOX * 2)
    # what stands in the way
    rows = ["[%.2f, %.2f, %.2f, %.1f]" % (x, z, r * 1.05, 4.0 if g_ else h) for x, z, h, r, g_ in STANDING if g_ or h > 0.28]
    rows += ["[%.2f, %.2f, %.2f, %.1f]" % (x, z, r * 0.85, r * 1.2) for x, z, r in stones if r > 0.2 and alap(0, x, z) < -0.2]
    print("STANDING := [" + ", ".join(rows) + "]")
    print("%.1f s" % (time.time() - t0))


main()
