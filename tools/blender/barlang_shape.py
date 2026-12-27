# The caves under the cellar, each as one surface of rock: limestone lying in beds, cracked along its joints
# and washed out into a hall, and what the water has left there since: flowstone down the walls, dripstones
# hanging and standing, two that have met, straws, fallen blocks along the foot of the walls, and a chimney
# that lets a little moonlight down; with the ways somebody hewed to them and from one to the other.
#
#   godot --headless --path . -s tools/barlang_alap.gd -- ALAP.bin
#   python3 tools/blender/barlang_shape.py ALAP.bin OUT.npz barlang|tavas
#
# barlang.py (Blender) thins them out and exports them; the round things one can bump into are printed as a
# table for scripts/cellar_stones.gd (tools/barlang.sh does all of it).

import math
import os
import sys
import time

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from sdf import Cone, Ell, Field  # noqa: E402

VOX = 0.047
# (the grids of both lie on the same raster, and so does their noise: where one ends the other goes on)
SPECS = {
    "barlang": dict(
        lo=(-14.9, -0.62, -36.9), hi=(10.6, 5.0, -13.85), hall=0, centre=(-1.0, -28.6),
        # ways: half as wide as they are, the line they follow; their doors: where the bricks begin (x, z), how wide that opening is
        ways=[(0.85, [(0.0, -13.0), (0.0, -26.0)]), (0.88, [(-13.0, -22.6), (-13.0, -23.6), (-12.95, -24.3), (-11.7, -25.35), (-9.7, -25.6), (-7.2, -25.4)]),
              (0.82, [(5.7, -27.0), (7.9, -26.7), (9.8, -27.3), (11.6, -28.9), (13.6, -30.2)])],
        doors=[(0.0, -14.02, 0.845), (-13.0, -23.42, 0.80)],
        cut=[(9.8, 1, -40.0, -20.0)],                # nothing beyond this x (the other cave's own mesh goes on there), between these z
        roof=(3.15, 0.60, 0.55), low=(-25.2, -23.4), pool=(3.2, -30.2), pool_r=(3.0, 2.6), clear=2.3, last=(-6.1, -31.2), chimney=((-5.55, 2.3, -31.75), (-5.05, 5.2, -32.45)),
        flow=((-0.6, -34.2, 1.7), (7.4, -31.6, 1.7), (-9.4, -28.2, 1.4), (-5.2, -24.6, 1.3), (-7.6, -33.0, 1.1), (4.0, -24.9, 1.2)),
        tracks=[[(0.0, -23.0), (-0.6, -25.6), (-1.5, -28.6), (-2.7, -28.3), (-3.8, -29.2), (-4.5, -30.1), (-5.3, -30.15), (-5.85, -30.65)],
                [(-7.6, -25.4), (-6.4, -26.2), (-4.0, -27.4), (-1.5, -28.0)], [(5.7, -27.0), (4.6, -27.4), (2.6, -28.0), (0.0, -28.2)]],
        fall=(0.92, -19.0), frozen=(-2.15, -34.45, 2.9),
        # standing dripstones: x, z, height, radius at the foot; the ones marked 1 have grown into the roof
        standing=[
            (6.35, -31.55, 0, 0.30, 1), (5.45, -32.35, 1.30, 0.25, 0), (4.75, -32.75, 0.85, 0.19, 0), (6.85, -30.75, 0.70, 0.17, 0),
            (5.95, -32.75, 0.55, 0.15, 0), (6.95, -29.75, 0.34, 0.13, 0),
            (-4.30, -24.55, 0, 0.27, 1), (-3.52, -24.40, 0.62, 0.17, 0), (-5.05, -24.05, 0.55, 0.18, 0),
            (3.05, -24.95, 1.05, 0.22, 0), (3.75, -25.25, 0.60, 0.17, 0), (2.45, -24.60, 0.42, 0.14, 0), (3.85, -24.65, 0.30, 0.12, 0),
            (-8.35, -27.95, 1.15, 0.23, 0), (-8.75, -28.75, 0.72, 0.18, 0), (-8.75, -29.75, 0.45, 0.15, 0),
            (-7.45, -32.05, 0.98, 0.21, 0), (-6.95, -32.65, 0.62, 0.17, 0), (-4.75, -32.70, 0.50, 0.16, 0),
            (2.05, -31.55, 0.62, 0.15, 0), (4.25, -29.05, 0.52, 0.13, 0), (3.75, -31.75, 0.74, 0.16, 0),
            (0.95, -33.15, 0.80, 0.20, 0), (0.25, -33.55, 0.48, 0.17, 0)],
        area=((-11, 9.5), (-35.5, -23.0)), seeds=((-9.5, 7.5), (-34, -24)), behind=-23.6, seed=87),
    "tavas": dict(
        lo=(6.9, -2.45, -41.2), hi=(32.6, 4.75, -15.9), hall=1, centre=(21.0, -31.5),
        ways=[(0.88, [(8.6, -15.0), (8.6, -17.6), (9.6, -19.6), (11.7, -21.3), (14.0, -23.2), (16.0, -25.8)]), (0.80, [(18.75, -20.6), (18.75, -22.2), (18.85, -25.0)]),
              (0.82, [(5.7, -27.0), (7.9, -26.7), (9.8, -27.3), (11.6, -28.9), (13.6, -30.2)])],
        doors=[(8.6, -16.42, 0.80), (18.75, -22.02, 0.75)],
        cut=[(9.8, -1, -40.0, -24.0)],
        roof=(2.95, 0.55, 1.05), low=(-25.6, -24.0), pool=(23.2, -33.2), pool_r=(4.2, 3.4), clear=0.0, last=(18.8, -32.5), chimney=((24.1, 2.2, -33.5), (24.5, 4.9, -34.0)),
        flow=((29.6, -33.6, 2.0), (22.4, -39.0, 1.9), (13.6, -35.4, 1.5), (27.4, -25.6, 1.4), (12.2, -28.2, 0.9), (30.0, -29.0, 1.2), (17.0, -38.2, 1.1)),
        tracks=[[(16.0, -25.8), (16.4, -28.0), (16.0, -30.6), (16.2, -32.4), (20.9, -32.5)], [(18.85, -25.0), (18.0, -27.0), (16.6, -29.4)], [(13.6, -30.2), (15.2, -31.2), (16.4, -32.0)],
                [(18.0, -27.0), (21.0, -27.0), (24.0, -28.0)]],
        fall=None, frozen=(21.0, -39.0, 3.2),
        standing=[
            (26.60, -35.00, 0, 0.36, 1), (25.75, -35.75, 1.65, 0.26, 0), (27.55, -35.55, 1.05, 0.21, 0), (25.05, -36.25, 0.85, 0.17, 0),
            (15.05, -35.55, 0, 0.30, 1), (14.30, -34.75, 1.10, 0.22, 0), (15.85, -36.35, 0.72, 0.18, 0), (14.60, -36.45, 0.50, 0.15, 0), (13.65, -35.45, 0.40, 0.14, 0),
            (24.60, -26.35, 0, 0.26, 1), (25.55, -26.00, 0.90, 0.20, 0), (23.75, -25.75, 0.52, 0.16, 0), (26.40, -26.70, 0.38, 0.13, 0),
            (28.65, -28.55, 1.25, 0.24, 0), (29.25, -29.45, 0.70, 0.18, 0), (28.05, -27.75, 0.45, 0.14, 0),
            (19.45, -37.65, 0.92, 0.20, 0), (18.70, -38.05, 0.50, 0.16, 0), (20.25, -38.10, 0.36, 0.13, 0), (12.65, -31.90, 0.80, 0.19, 0), (12.85, -32.75, 0.46, 0.15, 0)],
        area=((11.5, 30.8), (-39.6, -23.6)), seeds=((12.5, 29.5), (-38.5, -25)), behind=-24.2, seed=91),
}
NAME = sys.argv[3] if len(sys.argv) > 3 else "barlang"
SPEC = SPECS[NAME]
LO = tuple(round(q / VOX) * VOX for q in SPEC["lo"])
HI = SPEC["hi"]
LAST, POOL, CHIMNEY, STANDING = SPEC["last"], SPEC["pool"], SPEC["chimney"], SPEC["standing"]
rng = np.random.default_rng(SPEC["seed"])


def ss(a, b, x):
    t = np.clip((np.asarray(x, float) - a) / (b - a), 0.0, 1.0)
    return t * t * (3.0 - 2.0 * t)


def read_alap(path):
    a = np.fromfile(path, np.float32)
    x0, z0, st, nx, nz = a[:5]
    g = a[5:].reshape(int(nz), int(nx), 4)
    return float(x0), float(z0), float(st), g[:, :, SPEC["hall"]].T, g[:, :, 2].T, g[:, :, 3].T       # by x, z


ALAP = read_alap(sys.argv[1])


def alap(k, x, z):
    """How far from the cave's outline (k=0, below zero inside), how high the floor is (k=1), and the level it lies about (k=2)."""
    x0, z0, st = ALAP[:3]
    g = ALAP[3 + k]
    u = np.clip((np.asarray(x, float) - x0) / st, 0, g.shape[0] - 1.001)
    v = np.clip((np.asarray(z, float) - z0) / st, 0, g.shape[1] - 1.001)
    i, j = u.astype(int), v.astype(int)
    fu, fv = u - i, v - j
    return (g[i, j] * (1 - fu) + g[i + 1, j] * fu) * (1 - fv) + (g[i, j + 1] * (1 - fu) + g[i + 1, j + 1] * fu) * fv


# --- noise on the whole grid --------------------------------------------------------------------------------

WORLD = (-16.0, -4.0, -43.0), (34.0, 7.0, -12.0)      # the lattices of the noise reach over both caves


def _w(n, step, length, lo, w0, w1):
    """Cubic B-spline weights from a lattice `length` apart to n points `step` apart, the first of them at lo."""
    t = (lo + np.arange(n) * step - w0) / length + 1.37
    m = int((w1 - w0) / length + 1.37) + 4
    W = np.zeros((n, m), np.float32)
    i = t.astype(int)
    f = t - i
    for k, w in enumerate(((1 - f) ** 3 / 6, (3 * f ** 3 - 6 * f ** 2 + 4) / 6, (-3 * f ** 3 + 3 * f ** 2 + 3 * f + 1) / 6, f ** 3 / 6)):
        W[np.arange(n), i - 1 + k] = w
    return W


def noise(shape, step, length, seed):
    """Smooth noise of this wavelength, about -1..1."""
    l3 = length if isinstance(length, tuple) else (length,) * 3
    Ws = [_w(shape[a], step, l3[a], LO[a], WORLD[0][a], WORLD[1][a]) for a in range(3)]
    c = np.random.default_rng(seed).uniform(-1, 1, [W.shape[1] for W in Ws]).astype(np.float32)
    c = np.tensordot(Ws[0], c, (1, 0))
    c = np.einsum("jb,ibc->ijc", Ws[1], c, optimize=True)
    return (c @ Ws[2].T) * 2.1


def build():
    f = Field(LO, HI, VOX)
    n = f.shape
    xs, ys, zs = (LO[a] + VOX * np.arange(n[a]) for a in range(3))
    X2, Z2 = (q.astype(np.float32) for q in np.meshgrid(xs, zs, indexing="ij"))      # (everything single: it is a lot)
    cd = alap(0, X2, Z2).astype(np.float32)
    s = (-cd + 0.16)[:, None, :]                                     # how far in from the wall
    Y = ys[None, :, None].astype(np.float32)
    H = Y - alap(2, X2, Z2).astype(np.float32)[:, None, :]           # how high over the level of the floor
    n1 = noise(n, VOX, 2.6, 1)
    n2 = noise(n, VOX, 1.15, 2)
    n3 = noise(n, VOX, 0.52, 3)
    n4 = noise(n, VOX, 0.24, 4)
    # the hall: walls that lean over into the roof, a roof that goes up and down
    broad = noise((n[0], 1, n[2]), VOX, 3.4, 5)
    h0, h1, h2 = SPEC["roof"]
    high = h0 + h1 * broad + h2 * np.exp(-(((X2 - POOL[0]) / SPEC["pool_r"][0]) ** 2 + ((Z2 - POOL[1]) / SPEC["pool_r"][1]) ** 2))[:, None, :]
    # (over the mouths of the ways in it comes down low)
    high = high - 0.75 * ss(SPEC["low"][0], SPEC["low"][1], Z2)[:, None, :]
    R, p = 2.5, 2.5
    u = np.clip(1.0 - s / R, 0.0, None)
    v = np.clip(H, 0.0, None) / high
    air = (1.0 - (u ** p + v ** p) ** (1.0 / p)) * R
    del v
    wall = ss(0.10, 0.45, u)                                         # 1 on the walls, 0 under the roof
    # flowstone: where water has run down the walls it has laid a smooth, ribbed curtain over the rock
    flow = np.zeros((n[0], n[2]), np.float32)
    for x, z, r in SPEC["flow"]:
        flow = np.maximum(flow, ss(r, r * 0.45, np.hypot(X2 - x, Z2 - z)))
    F = flow[:, None, :] * wall
    f32 = np.float32
    # the beds: ledges and hollows, each a hand to a forearm thick, dipping a little to the east
    t = (Y + 0.055 * X2[:, None, :] + 0.03 * Z2[:, None, :] + 0.16 * n1) / 0.43
    i = np.floor(t).astype(np.int16)
    fr = (t - i).astype(np.float32)
    out = np.random.default_rng(6).uniform(-1, 1, 64).astype(np.float32)
    bed = out[i % 64] * (1 - ss(0.80, 1.0, fr)) + out[(i + 1) % 64] * ss(0.80, 1.0, fr)
    notch = np.exp(-((np.minimum(fr, 1 - fr) / 0.10) ** 2)).astype(np.float32)
    beds = 0.13 * bed + 0.10 * notch * (0.5 + 0.5 * n2)
    del t, i, fr, bed, notch
    # upright cracks, two sets across each other
    cracks = np.zeros(n, np.float32)
    for ang, ln, dp in ((0.5, 1.9, 0.13), (2.0, 2.6, 0.16), (1.2, 4.3, 0.20)):
        q = (X2 * math.cos(ang) + Z2 * math.sin(ang))[:, None, :] / ln + 0.16 * n1 + 0.05 * n2
        e = np.abs(q - np.round(q)) * ln
        cracks = np.maximum(cracks, dp * np.exp(-((e / 0.055) ** 2)))
    del q, e
    rough = 0.24 * n1 + 0.15 * n2 + 0.075 * n3 + 0.030 * n4 + beds * (0.35 + 0.65 * wall) + cracks * (0.5 + 0.5 * n2)
    del beds, cracks, wall
    ribs = np.arctan2(Z2 - SPEC["centre"][1], X2 - SPEC["centre"][0])[:, None, :] * 34.0 + 1.2 * n1
    silk = -0.10 + 0.035 * np.cos(ribs) + 0.05 * n2 - 0.14 * np.exp(-((H - 0.25) / 0.5) ** 2)
    air = (air + rough * (1 - F) + silk * F).astype(f32)
    del ribs, silk, rough, F
    # nobody hits their head, or walks into rock that is not there to be touched
    room = np.minimum(s - 0.20, 1.62 + 0.10 * n2 - H)
    k = 0.22
    h = np.clip(0.5 + 0.5 * (room - air) / k, 0, 1)
    air = (air + (room - air) * h + k * h * (1 - h)).astype(f32)
    del room, h
    # the ways in: hewn with a pick, long after the water had gone; at the bricks they are a little narrower
    # than the opening there, so that no gap shows round them
    pick = 0.045 * n3 + 0.030 * n4 + 0.05 * n2
    zz = Z2[:, None, :]
    for hw, line in SPEC["ways"]:
        ax = far(line, X2, Z2)[:, None, :].astype(f32)
        door = np.zeros((n[0], 1, n[2]), np.float32)
        wide = hw
        for x, z, clear in SPEC["doors"]:
            if abs(line[0][0] - x) < 0.5:
                door, wide = ss(z - 0.88, z - 0.08, zz), clear - 0.015
        half = (hw + 0.05 + pick) * (1 - door) + wide * door
        top = 1.60 + 0.24 * np.sqrt(np.clip(1 - (ax / (hw + 0.10)) ** 2, 0, 1)) + pick * (1 - 0.7 * door) + 0.06 * n1 * (1 - door) - 0.03 * door
        way = np.minimum(half - ax, top - H)
        k = 0.10
        h = np.clip(0.5 + 0.5 * (way - air) / k, 0, 1)
        air = (air + (way - air) * h + k * h * (1 - h)).astype(f32)
        del half, top, way, h
    # a fall of stone along one side, half way
    if SPEC["fall"]:
        x, z = SPEC["fall"]
        air = np.minimum(air, np.hypot(np.hypot((X2 - x) / 0.62, (Z2 - z) / 0.95)[:, None, :], (H - 0.02 - 0.25 * n3) / 0.62) * 0.6 - 0.6 + 0.10 * n4 + 0.10 * n3)
    for x, z, _c in SPEC["doors"]:
        air = np.maximum(air, np.minimum(np.minimum(zz - z, 1.30 - np.abs(X2 - x)[:, None, :]), z + 0.45 - zz))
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
        x, z = rng.uniform(*SPEC["area"][0]), rng.uniform(*SPEC["area"][1])
        c = float(alap(0, x, z))
        big = len(stones) < 7
        if not (-0.75 < c < 0.15) if not big else not (-1.15 < c < -0.35):
            continue
        r = rng.uniform(0.30, 0.52) if big else rng.uniform(0.13, 0.30)
        if min(float(far(t, x, z)) for t in SPEC["tracks"]) < r + 0.95 or math.hypot(x - LAST[0], z - LAST[1]) < 1.5 or math.hypot(x - POOL[0], z - POOL[1]) < SPEC["clear"]:
            continue
        if min(float(far(t, x, z)) - hw for hw, t in SPEC["ways"]) < r + 0.12:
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
        fx, fz, fw = SPEC["frozen"]
        x = fx + fw * u + g.uniform(-0.06, 0.06)
        z = fz + 0.60 * math.sin(math.pi * u) + g.uniform(-0.10, 0.10)
        low = float(alap(2, x, z))
        up = 1.0 + 2.9 * math.sin(math.pi * u) ** 1.3 + g.uniform(-0.35, 0.35)
        r = g.uniform(0.09, 0.21)
        m = 0.45 * up
        f.add(Cone([x, low - 0.4, z + 0.16], [x + g.uniform(-0.05, 0.05), low + m, z - 0.05], r * 1.7, r * 1.05), k=0.09)
        f.add(Cone([x, low + m, z - 0.05], [x + g.uniform(-0.10, 0.10), low + up, z - 0.45], r * 1.05, r * 0.55), k=0.10)
    for x, z, y, a, b in ((-1.35, -33.95, 0.05, 0.80, 0.42), (-0.35, -33.72, 0.02, 0.85, 0.40), (0.30, -34.00, 0.10, 0.55, 0.35), (-0.85, -34.02, 0.24, 0.75, 0.36), (-1.65, -34.25, 0.30, 0.45, 0.30)):
        f.add(Ell([x + SPEC["frozen"][0] + 2.15, y + low, z + SPEC["frozen"][1] + 34.45], [a, 0.20, b]), k=0.12)
    return f, stones, tops


def far(line, X, Z):
    """How far it is to a line on the plan."""
    out = None
    for (x0, z0), (x1, z1) in zip(line, line[1:]):
        dx, dz = x1 - x0, z1 - z0
        t = np.clip(((X - x0) * dx + (Z - z0) * dz) / (dx * dx + dz * dz), 0, 1)
        d = np.hypot(X - x0 - t * dx, Z - z0 - t * dz)
        out = d if out is None else np.minimum(out, d)
    return out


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
    below += float(alap(2, x, z))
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
            ln = min(roof - 1.75 - float(alap(2, x, z)), rng.uniform(0.35, 0.95)) if y + hgt > 0.2 + float(alap(2, x, z)) else 0.5
            drip([x, roof + 0.06, z], [x, roof - max(0.25, ln), z], r * 0.55, 0.012, r * 0.6, 10, 0.08, k + 700, parts, 1.0)
    # the rest hang where the water found its cracks: in lines and clusters
    seeds = [(rng.uniform(*SPEC["seeds"][0]), rng.uniform(*SPEC["seeds"][1])) for _ in range(26)]
    n = 0
    for q in range(5000):
        if n >= 190:
            break
        cx, cz = seeds[rng.integers(len(seeds))]
        x, z = cx + rng.normal(0, 0.75), cz + rng.normal(0, 0.45)
        c = float(alap(0, x, z))
        if c > -0.25 or math.hypot(x - CHIMNEY[0][0], z - CHIMNEY[0][2]) < 0.75 or z > SPEC["behind"]:
            continue
        roof = roof_at(f, x, z)
        low = float(alap(2, x, z))
        if roof - low > 4.6 or roof - low < 1.7:
            continue
        ln = min(float(rng.lognormal(-1.25, 0.62)), roof - low - 1.78)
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
                if 1.8 < ro - low < 4.6:
                    drip([sx, ro + 0.04, sz], [sx, ro - min(rng.uniform(0.06, 0.34), ro - low - 1.74), sz], 0.0055, 0.0045, 0.006, 5, 0.0, 9000 + q, parts)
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
    V = v[fc]
    keep = np.ones(len(fc), bool)
    for x, z, _c in SPEC["doors"]:
        near = (np.abs(V[:, :, 0] - x) < 1.6).all(1)
        keep &= ~(near & (V[:, :, 2] > z + 0.02).all(1))
        keep &= ~((V[:, :, 2] > z - 0.55).all(1) & near & ((np.abs(V[:, :, 0] - x) > 1.24).all(1) | (V[:, :, 1] > alap(2, x, z - 0.3) + 2.6).all(1)))
    # and where the other cave's mesh goes on
    for x, side, z0, z1 in SPEC["cut"]:
        keep &= ~(((V[:, :, 0] - x) * side > VOX * 1.01).all(1) & (V[:, 0, 2] > z0) & (V[:, 0, 2] < z1))
    fc = fc[keep]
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
                        df=df, dao=dao.astype(np.float32), dt=dt.astype(np.float32), standing=np.array(STANDING, float), flow=np.array(SPEC["flow"], float), d=f.d[::2, ::2, ::2].astype(np.float16), lo=np.array(LO), vox=VOX * 2,
                        at=np.array(ALAP[:3]), cd=ALAP[3].astype(np.float32), level=ALAP[5].astype(np.float32), name=NAME)
    # what stands in the way
    rows = ["[%.2f, %.2f, %.2f, %.1f]" % (x, z, r * 1.05, 4.0 if g_ else h) for x, z, h, r, g_ in STANDING if g_ or h > 0.28]
    rows += ["[%.2f, %.2f, %.2f, %.1f]" % (x, z, r * 0.85, r * 1.2) for x, z, r in stones if r > 0.2 and alap(0, x, z) < -0.2]
    print("%s := [" % {"barlang": "CAVE", "tavas": "LAKE"}[NAME] + ", ".join(rows) + "]")
    print("%.1f s" % (time.time() - t0))


main()
