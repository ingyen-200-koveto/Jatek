"""Csigaszedő: the terrariums and the aquarium of the rare snails, modelled in Blender -> one GLB.

  blender -b --factory-startup --python tools/blender/tanks.py -- assets/props/tanks.glb [part ...]

  terr_keret   oak rails, brass corners, the gauze lid with its lamp; terr_uveg the panes
  terr_1 ..3   what is in them: a corner of the woods, of the garden, a rockery
  akv_keret, akv_uveg (glass and water in one), akv_belso
  *_feny       the light tubes

A tank stands on its bottom at the origin, x along the counter; people look in from both sides. The
snails crawl about on the level y = 0.060 (0.050 in the aquarium) within |x| < 0.31 and |z| < 0.14, so
that strip stays clear up to 0.22. Materials are named as in scripts/gear.gd.
"""
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy  # noqa: E402
import numpy as np  # noqa: E402
from pics import region, sticker  # noqa: E402
from plants import anubias, bark_piece, blade, blob, branch, fern, grass, ivy, lettuce, moss, ribbons, sedum, seedling, stem  # noqa: E402
from shapes import S, TAU, Geo, bake_ao, board, box, build, export, fbm, lathe, loft, mix, mul, rod, rot, rrect, screw, smooth, spline, tris, tube, turned, unit, worn  # noqa: E402
from things import BRASS, placed, ry, shell  # noqa: E402

ARGS = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
OUT = ARGS[0] if ARGS else "tanks.glb"
ONLY = ARGS[1:]

OAK = S(0.55, 0.37, 0.21)
W, H, D = 0.80, 0.46, 0.42                 # a terrarium
AW, AH, AD = 0.90, 0.50, 0.42              # the aquarium
WATER = 0.385
FEET = 0.060


def oak(p, k=1.0):
    return mul(OAK, k * (1 + 0.22 * fbm((p[0] * 0.4, p[1], p[2]), 26, 4)))


def brass(p, k=1.0):
    return mix(mul(BRASS, k * (1 + 0.16 * fbm(p, 30, 2))), S(0.30, 0.24, 0.13), 0.35 * smooth(0.1, 0.7, fbm(p, 16, 8)))


def rim(g, w, d, y, h, t, over=0.0):
    """A mitred frame of oak: w by d outside, from y up h high, t wide."""
    g.mat("wood")
    prof = [(0.0, 0.0), (0.0, h * 0.78), (0.0022, h - 0.0010), (0.0045, h), (t - 0.002, h), (t, h - 0.002), (t, 0.0)]
    cs = [(-1, -1), (1, -1), (1, 1), (-1, 1)]
    for e in range(4):
        a, b = cs[e], cs[(e + 1) % 4]
        f0 = len(g.f)
        loops = []
        for c in (a, b):
            loops.append([np.array([c[0] * (w / 2 + over - q), y + v, c[1] * (d / 2 + over - q)]) for q, v in prof])
        n = 9
        loft(g, [[p + (q - p) * i / n for p, q in zip(*loops)] for i in range(n + 1)], lambda p, i, k: oak(p, 0.80 if i in (0, n) else 1.0), closed=True)
        mid = np.array([(a[0] + b[0]) / 2 * (w / 2 - t / 2), y + h / 2, (a[1] + b[1]) / 2 * (d / 2 - t / 2)])
        along = unit(loops[1][0] - loops[0][0])
        g.turn(f0, lambda m, mid=mid, along=along: (m - mid) - along * ((m - mid) @ along))


def corners(g, w, d, y0, y1, leg=0.011, t=0.0014):
    g.mat("steel")
    for sx in (-1, 1):
        for sz in (-1, 1):
            box(g, (sx * (w / 2 - leg / 2 + t), (y0 + y1) / 2, sz * (d / 2 + t / 2)), (leg + t, y1 - y0, t), 0.0005, None, lambda l, p: brass(p))
            box(g, (sx * (w / 2 + t / 2), (y0 + y1) / 2, sz * (d / 2 - leg / 2)), (t, y1 - y0, leg), 0.0005, None, lambda l, p: brass(p))
            for y in (y0 + 0.012, y1 - 0.012):
                screw(g, (sx * (w / 2 - leg * 0.5), y, sz * (d / 2 + t)), (0, 0, sz), 0.0019, mul(BRASS, 0.7))


def panes(g, w, d, y0, y1, water=None, seed=0.0, mist=0.0):
    """Four sheets of glass with silicone in the corners; under `water` they carry its colour too."""
    ys = sorted(set([y0, y0 + 0.02, y0 + 0.05, y0 + 0.09] + ([water - 0.004, water] if water else []) + list(np.linspace(y0 + 0.14, y1, 6))))
    gl = S(0.80, 0.93, 0.90)
    for ax, sg in ((2, 1), (2, -1), (0, 1), (0, -1)):
        n = 12
        half, off = ((w / 2, d / 2) if ax == 2 else (d / 2, w / 2))
        rows = []
        for y in ys:
            row = []
            for i in range(n + 1):
                s = -half + 2 * half * i / n
                p = (s, y, sg * (off - 0.001)) if ax == 2 else (sg * (off - 0.001), y, s)
                e = min(half - abs(s), y - y0, y1 - y) / 0.05
                a = 0.018 + 0.040 * math.exp(-max(e, 0) * 1.6)
                a += mist * smooth(0.12, 0.0, y - y0 - 0.055) * (0.5 + 0.5 * fbm(p, 14, seed + 3))
                c = gl
                if water and y <= water - 0.002:
                    c, a = mix(gl, S(0.30, 0.55, 0.47), 0.85), a + 0.10
                row.append(g.vert(p, tuple(c[:3]) + (a,)))
            rows.append(row)
        g.mat("jar")
        for a, b in zip(rows, rows[1:]):
            for i in range(n):
                g.face((a[i], a[i + 1], b[i + 1], b[i]), [(0, 0), (1, 0), (1, 1), (0, 1)])


def silicone(g, w, d, y0, y1):
    g.mat("rubber")
    for sx in (-1, 1):
        for sz in (-1, 1):
            tube(g, [(sx * (w / 2 - 0.004), y, sz * (d / 2 - 0.004)) for y in np.linspace(y0, y1, 6)], 0.0035, 6, S(0.10, 0.10, 0.095), caps="flat")
    for y in (y0,):
        for sz in (-1, 1):
            tube(g, [(x, y + 0.002, sz * (d / 2 - 0.004)) for x in np.linspace(-w / 2 + 0.006, w / 2 - 0.006, 8)], 0.003, 6, S(0.10, 0.10, 0.095), caps="flat")
        for sx in (-1, 1):
            tube(g, [(sx * (w / 2 - 0.004), y + 0.002, z) for z in np.linspace(-d / 2 + 0.006, d / 2 - 0.006, 6)], 0.003, 6, S(0.10, 0.10, 0.095), caps="flat")


def dial(g, at, r, out=1):
    """A little round thermometer on the glass."""
    s0 = len(g.v)
    g.mat("steel")
    lathe(g, [(0.0, 0.0), (r, 0.0), (r, 0.006), (r * 0.94, 0.0085), (r * 0.86, 0.0075), (r * 0.86, 0.004)], 28, lambda t, k, p: brass(p), close=False)
    g.mat("card")
    lathe(g, [(0.0, 0.0045), (r * 0.87, 0.0045)], 28, S(0.90, 0.87, 0.78), close=False)
    g.mat("plastic")
    for i in range(11):
        t = -2.3 + 4.6 * i / 10
        box(g, (math.sin(t) * r * 0.70, 0.0048, -math.cos(t) * r * 0.70), (0.0009, 0.0005, r * (0.22 if i % 5 == 0 else 0.13)), 0.0001, ry(-t), S(0.16, 0.13, 0.10) if i < 8 else S(0.70, 0.12, 0.07))
    box(g, (math.sin(0.5) * r * 0.26, 0.0062, -math.cos(0.5) * r * 0.26), (0.0016, 0.0006, r * 0.78), 0.0002, ry(-0.5), S(0.72, 0.11, 0.06))
    g.mat("steel")
    lathe(g, [(0.0, 0.0082), (0.0022, 0.0078), (0.0026, 0.0055)], 10, BRASS, close=False)
    M = np.array([[1, 0, 0], [0, 0, 1], [0, -1, 0]], float).T            # y to z
    M = M if out > 0 else np.diag([-1.0, 1.0, -1.0]) @ M
    g.move(M, at, s0)


def terr_keret():
    g = Geo()
    rim(g, W + 0.012, D + 0.012, 0.0, 0.014, 0.030)
    g.mat("black")
    box(g, (0, 0.003, 0), (W - 0.04, 0.004, D - 0.04), 0.001, None, S(0.10, 0.09, 0.08))
    corners(g, W, D, 0.014, H - 0.024)
    silicone(g, W, D, 0.014, H - 0.026)
    rim(g, W + 0.012, D + 0.012, H - 0.024, 0.024, 0.024)
    # --- the lid: brass gauze in a flat frame, two hinges, a knob
    y = H + 0.0015
    lw, ld = W - 0.030, D - 0.030
    g.mat("steel")
    for sz in (-1, 1):
        board(g, (-lw / 2, y + 0.0015, sz * (ld / 2 - 0.006)), (lw / 2, y + 0.0015, sz * (ld / 2 - 0.006)), 0.012, 0.003, (0, 0, 1), lambda q, x, p: brass(p), 0.0006, 5, ends=0.9)
    for sx in (-1, 0, 1):
        board(g, (sx * (lw / 2 - 0.006), y + 0.0017, -ld / 2 + 0.012), (sx * (lw / 2 - 0.006), y + 0.0017, ld / 2 - 0.012), 0.012, 0.003, (1, 0, 0), lambda q, x, p: brass(p), 0.0006, 3, ends=0.9)
    g.mat("wire")
    f0 = len(g.f)
    pitch = 0.0095
    for i in range(int(lw / pitch) + 1):
        x = -lw / 2 + i * pitch
        q = [g.vert(p, mul(BRASS, 0.75)) for p in ((x, y, -ld / 2 + 0.004), (x + 0.0013, y, -ld / 2 + 0.004), (x + 0.0013, y, ld / 2 - 0.004), (x, y, ld / 2 - 0.004))]
        g.face(q, [(0, 0), (0.002, 0), (0.002, ld), (0, ld)])
        g.face([g.vert(np.asarray(g.v[k]) - (0, 0.0007, 0), mul(BRASS, 0.6)) for k in q], [(0, 0), (0.002, 0), (0.002, ld), (0, ld)])
    f1 = len(g.f)
    for i in range(int(ld / pitch) + 1):
        z = -ld / 2 + i * pitch
        q = [g.vert(p, mul(BRASS, 0.75)) for p in ((-lw / 2 + 0.004, y + 0.0006, z), (-lw / 2 + 0.004, y + 0.0006, z + 0.0013), (lw / 2 - 0.004, y + 0.0006, z + 0.0013), (lw / 2 - 0.004, y + 0.0006, z))]
        g.face(q, [(0, 0), (0.002, 0), (0.002, lw), (0, lw)])
        g.face([g.vert(np.asarray(g.v[k]) - (0, 0.0007, 0), mul(BRASS, 0.6)) for k in q], [(0, 0), (0.002, 0), (0.002, lw), (0, lw)])
    for i in range(f0, len(g.f)):
        k = (i - f0) % 2
        s0 = i
        n = np.cross(np.subtract(g.v[g.f[i][1]], g.v[g.f[i][0]]), np.subtract(g.v[g.f[i][2]], g.v[g.f[i][0]]))
        if (n[1] > 0) != (k == 0):
            g.f[s0], g.uv[s0] = g.f[s0][::-1], g.uv[s0][::-1]
        g.set[i] = True
    g.mat("steel")
    for x in (-0.26, 0.26):
        rod(g, (x - 0.018, y + 0.003, -ld / 2 - 0.004), (x + 0.018, y + 0.003, -ld / 2 - 0.004), 0.0035, None, 10, BRASS)
        box(g, (x, y + 0.0035, -ld / 2 + 0.008), (0.034, 0.0016, 0.020), 0.0005, None, lambda l, p: brass(p))
        box(g, (x, H + 0.0008, -ld / 2 - 0.012), (0.034, 0.0016, 0.012), 0.0005, None, lambda l, p: brass(p))
    turned(g, (0, y + 0.003, ld / 2 - 0.022), (0, y + 0.022, ld / 2 - 0.022), [(0, 0.004), (0.35, 0.0032), (0.5, 0.007), (0.8, 0.0085), (1, 0.005)], 16, BRASS)
    # --- the lamp: a white enamelled trough across the lid, its tube, its flex over the back
    g.mat("glaze")
    f0 = len(g.f)
    prof = [(-0.032, 0.006), (-0.034, 0.010), (-0.028, 0.030), (-0.016, 0.040), (0.016, 0.040), (0.028, 0.030), (0.034, 0.010), (0.032, 0.006), (0.024, 0.027), (0.014, 0.034), (-0.014, 0.034), (-0.024, 0.027)]
    xs = np.linspace(-0.29, 0.29, 7)
    zc = -0.035
    loft(g, [[(x, y + v, zc + q) for q, v in prof] for x in xs], lambda p, i, k: S(0.18, 0.36, 0.36) if k < 8 else S(0.90, 0.90, 0.84), closed=True)
    c = np.array([0, y + 0.036, zc])
    g.turn(f0, lambda m: _trough(m, y, zc))
    for sx in (-1, 1):
        s0 = len(g.f)
        loft(g, [[(sx * 0.29, y + v, zc + q) for q, v in prof[:8]], [(sx * 0.296, y + v * 0.98, zc + q * 0.96) for q, v in prof[:8]]], S(0.18, 0.36, 0.36), closed=True, caps=(False, True))
        g.turn(s0, (sx, 0, 0.001))
        g.mat("steel")
        box(g, (sx * 0.25, y + 0.004, zc), (0.016, 0.004, 0.080), 0.001, None, lambda l, p: brass(p))
        g.mat("glaze")
    g.mat("rubber")
    tube(g, spline([(0.296, y + 0.020, zc), (0.330, y + 0.018, zc - 0.02), (0.350, y + 0.006, -0.12), (0.352, y + 0.004, -0.196), (0.356, H - 0.03, -0.2215), (0.366, 0.25, -0.2195), (0.360, 0.03, -0.2205), (0.366, 0.004, -0.226), (0.400, 0.0035, -0.232)], 60), 0.0030, 6, S(0.12, 0.115, 0.105))
    g.mat("plastic")
    box(g, (0.366, 0.26, -0.2205), (0.018, 0.040, 0.013), 0.003, None, S(0.88, 0.86, 0.78))
    box(g, (0.366, 0.266, -0.2275), (0.008, 0.014, 0.006), 0.0015, None, S(0.70, 0.14, 0.08))
    # --- a thermometer on each side
    dial(g, (0.352, 0.392, D / 2 + 0.0005), 0.023, 1)
    dial(g, (-0.352, 0.392, -D / 2 - 0.0005), 0.023, -1)
    gl = Geo()
    panes(gl, W - 0.004, D - 0.004, 0.014, H - 0.024, None, 1.0, 0.07)
    f = Geo().mat("feny")
    rod(f, (-0.275, y + 0.0215, zc), (0.275, y + 0.0215, zc), 0.0065, None, 12, (1, 1, 1))
    return [build("terr_keret", g, 40.0), build("terr_uveg", gl, 60.0), build("terr_feny", f, 60.0)]


def _trough(m, y, zc):
    """Outwards for the lamp's bent sheet: up and out on its back, down and in under it."""
    z, v = m[2] - zc, m[1] - y
    r = math.hypot(z * 1.0, v - 0.006)
    outer = v > 0.0365 or (abs(z) > 0.0150 and (abs(z) - 0.0160) * 0.8 + (v - 0.040) * 1.0 > -0.0105 and abs(z) + 0.45 * v > 0.0355)
    q = np.array([0.0, v - 0.006 + 0.01, z])
    return q if outer else -q


def ground(g, w, d, h, soil, y0=0.003, nx=44, nz=24, mat="fold", sides=None, room=0.0):
    """A bed of soil: h(x, z) its surface, soil(p) its colour, seen in section through the glass."""
    xs, zs = np.linspace(-w / 2, w / 2, nx + 1), np.linspace(-d / 2, d / 2, nz + 1)
    g.mat(mat)
    ids = [[g.vert((x, h(x, z), z), soil((x, h(x, z), z), 1.0)) for z in zs] for x in xs]
    f0 = len(g.f)
    for i in range(nx):
        for j in range(nz):
            q = [(i, j), (i, j + 1), (i + 1, j + 1), (i + 1, j)]
            g.face([ids[a][b] for a, b in q], [(xs[a], zs[b]) for a, b in q])
    g.turn(f0, (0, 1, 0))
    per = [(x, -d / 2) for x in xs] + [(w / 2, z) for z in zs[1:]] + [(x, d / 2) for x in xs[::-1][1:]] + [(-w / 2, z) for z in zs[::-1][1:-1]]
    ts = (0.0, 0.18, 0.30, 0.34, 0.42, 0.60, 0.80, 1.0)
    ins = [room if t < 0.32 else 0.0 for t in ts]                       # the balls of the drainage fit in here
    f0 = len(g.f)
    loft(g, [[(x * (1 - 2 * q / w), y0 + (h(x, z) - y0) * t, z * (1 - 2 * q / d)) for x, z in per] for t, q in zip(ts, ins)], lambda p, i, k: (sides or soil)(p, ts[i]), uv=lambda i, k: (0.022 * k, 0.05 * ts[i]))
    g.turn(f0, lambda m: (m[0] / w, 0, m[2] / d) if True else None)


def beads(g, w, d, y, r, col, rnd, step=2.02, sides=(1, 1, 1, 1)):
    """A row of clay balls against the glass."""
    runs = [((-w / 2 + r, -d / 2 + r), (w / 2 - r, -d / 2 + r)), ((-w / 2 + r, d / 2 - r), (w / 2 - r, d / 2 - r)), ((-w / 2 + r, -d / 2 + 3 * r), (-w / 2 + r, d / 2 - 3 * r)), ((w / 2 - r, -d / 2 + 3 * r), (w / 2 - r, d / 2 - 3 * r))]
    for (a, b), on in zip(runs, sides):
        if not on:
            continue
        a, b = np.array(a), np.array(b)
        n = int(np.linalg.norm(b - a) / (step * r))
        for i in range(n + 1):
            p = a + (b - a) * i / n
            q = r * rnd.uniform(0.82, 1.08)
            blob(g, (p[0], y + rnd.uniform(-0.0015, 0.002), p[1]), (q, q * 0.92, q), mul(col, rnd.uniform(0.72, 1.18)), seg=7, rings=4, rough=0.05, seed=i)


def litter(g, at, L, a, col, seed=1, y=None):
    """A dead beech leaf on the ground."""
    blade(g, at, (math.cos(a), 0.10, math.sin(a)), L, L * 0.60, col, n=6, m=4, curl=0.25, cup=0.22, ruff=0.02, waves=2.5, seed=seed, tip=mul(col, 0.7))


def cucumber(g, at, r=0.022, tilt=(0, 0, 1), a=0.0, seed=1):
    M = rot(tilt, a)
    g.mat("plastic")
    lathe(g, [(0.0, 0.0), (r * 0.97, 0.0), (r, 0.0008), (r, 0.0036), (r * 0.97, 0.0044), (r * 0.90, 0.0046), (r * 0.62, 0.0044), (r * 0.56, 0.0040), (0.0, 0.0040)], 24,
          lambda t, k, p: S(0.17, 0.33, 0.11) if k in (2, 3) else S(0.44, 0.60, 0.24) if k in (1, 4) else S(0.74, 0.84, 0.54) if k in (5, 6) else S(0.66, 0.78, 0.46), at, M, close=False)
    for i in range(9):
        t = TAU * i / 9 + seed
        p = M @ np.array([math.cos(t) * r * 0.36, 0.0044, math.sin(t) * r * 0.36]) + at
        blob(g, p, (0.0030, 0.0007, 0.0015), S(0.88, 0.90, 0.72), M @ ry(-t), 6, 3, 0.0)


def cuttle(g, at, M, L=0.10):
    g.mat("clay")
    s0 = len(g.v)
    loops = []
    for t in np.linspace(0, 1, 13):
        w = 0.022 * math.sin(math.pi * (0.04 + 0.92 * t)) ** 0.6
        loops.append([(math.cos(a) * w, L * t, math.sin(a) * w * 0.28 * (1.0 if math.sin(a) > 0 else 0.7)) for a in np.linspace(0, TAU, 16, endpoint=False)])
    loft(g, loops, lambda p, i, k: mul(S(0.93, 0.91, 0.84), 0.93 + 0.10 * math.sin(p[1] * 700)), caps=(True, True))
    g.move(M, at, s0)


def dish(g, at, r=0.034, water=True):
    g.mat("clay")
    lathe(g, [(0.0, 0.004), (r * 0.62, 0.003), (r * 0.66, 0.0), (r * 0.76, 0.0005), (r, 0.013), (r * 0.99, 0.0155), (r * 0.93, 0.0150), (r * 0.72, 0.0045), (0.0, 0.0050)], 26, lambda t, k, p: mul(S(0.63, 0.35, 0.22), 1 + 0.14 * fbm(p, 40, 2) - (0.25 if k > 6 else 0)), at, close=False)
    if water:
        g.mat("glaze")
        f0 = len(g.f)
        lathe(g, [(0.0, 0.0125), (r * 0.900, 0.0125)], 26, S(0.17, 0.15, 0.11), at, close=False)
        for i in range(f0, len(g.f)):
            g.uv[i] = [(0.3, 0.3)] * len(g.f[i])


def signboard(g, i, at, w=0.112, M=None, hang=None, post=None):
    """One of the little boards, painted on both sides: hung from two points or nailed to a post."""
    M = np.eye(3) if M is None else M
    h, t = w * 0.5, 0.006
    s0 = len(g.v)
    g.mat("wood")
    box(g, (0, 0, 0), (w, h, t), 0.0012, None, lambda l, p: mul(S(0.42, 0.30, 0.19), 1 + 0.2 * fbm(p, 30, i)))
    u0, v0, u1, v1 = region("szallok")
    q = (u1 - u0) / 4
    r = (u0 + q * i + 0.0008, v0 + 0.0008, u0 + q * (i + 1) - 0.0008, v1 - 0.0008)
    g.mat("kepek")
    sticker(g, lambda u, v: ((u - 0.5) * w * 0.985, (v - 0.5) * h * 0.97, t / 2 + 0.0004), 1, 1, r)
    sticker(g, lambda u, v: (-(u - 0.5) * w * 0.985, (v - 0.5) * h * 0.97, -t / 2 - 0.0004), 1, 1, r)
    g.move(M, at, s0)
    at = np.asarray(at, float)
    if hang is not None:
        g.mat("canvas")
        for sx, top in zip((-1, 1), hang):
            a = at + M @ np.array([sx * w * 0.40, h * 0.5 - 0.001, 0])
            tube(g, [a, (a + np.asarray(top)) / 2, top], 0.0011, 5, S(0.74, 0.62, 0.40), caps="flat")
            tube(g, [np.asarray(top) + (0.0085 * math.cos(b) * 0.3, 0.0085 * math.sin(b), 0.0095 * math.cos(b)) for b in np.linspace(0, TAU, 12, endpoint=False)], 0.0011, 5, S(0.74, 0.62, 0.40), closed=True)
    if post is not None:
        g.mat("wood")
        for sx in (-1, 1):
            turned(g, at + M @ np.array([sx * w * 0.36, -h * 0.5 - post, 0.0]), at + M @ np.array([sx * w * 0.36, h * 0.5 + 0.004, 0.0]), [(0, 0.0032), (0.9, 0.0038), (1, 0.0022)], 7, S(0.46, 0.34, 0.22))


def soil(base, light, seed):
    def col(p, t):
        n = fbm(p, 55, seed)
        c = mul(base, 0.85 + 0.35 * fbm(p, 14, seed + 1) + 0.25 * n)
        c = mix(c, light, 0.55 * smooth(0.42, 0.62, fbm(p, 95, seed + 2)))
        return mul(c, 0.55) if 0.12 < t < 0.33 else c               # a seam of charcoal over the drainage
    return col


SOIL = S(0.36, 0.26, 0.18)
LEAF = [S(0.56, 0.33, 0.15), S(0.62, 0.42, 0.19), S(0.45, 0.26, 0.13), S(0.66, 0.48, 0.24)]


def flat_mid(top, low=0.057):
    """Level where the snails crawl, rising towards the ends as top(x, z) says."""
    def h(x, z):
        k = max(smooth(0.30, 0.385, abs(x)), smooth(0.150, 0.198, abs(z)) * 0.55)
        return low + 0.0022 * fbm((x, 0, z), 26, 3) * (1 - k) + k * top(x, z)
    return h


def terr_1():
    """A corner of the beech wood."""
    g, rnd = Geo(), random.Random(11)
    w, d = W - 0.012, D - 0.012
    h = flat_mid(lambda x, z: 0.030 + 0.018 * fbm((x, 0, z), 9, 2) + (0.022 if x < 0 else 0.0))
    ground(g, w, d, h, soil(SOIL, S(0.62, 0.52, 0.38), 3), room=0.016)
    beads(g.mat("clay"), w - 0.002, d - 0.002, 0.0112, 0.0088, S(0.62, 0.37, 0.25), rnd)
    on = lambda x, z, up=0.0: (x, h(x, z) + up, z)
    # a carpet of moss and its cushions
    for x, z, R, H in ((-0.335, 0.115, 0.062, 0.030), (-0.350, -0.140, 0.055, 0.034), (0.330, -0.120, 0.058, 0.028), (0.352, 0.045, 0.040, 0.020), (-0.10, 0.176, 0.050, 0.012), (0.16, -0.178, 0.052, 0.013)):
        moss(g, on(x, z, -0.003), R, H, seed=int(x * 100 + z * 10), stalks=9, sz=min(1.0, 0.55 if abs(z) > 0.16 else 1.0))
    for x, z, R in ((-0.20, 0.060, 0.060), (0.05, -0.070, 0.066), (0.215, 0.085, 0.055), (-0.06, 0.115, 0.045), (-0.27, -0.055, 0.05)):
        moss(g, on(x, z, -0.0015), R, 0.0055, mul(S(0.33, 0.44, 0.12), rnd.uniform(0.85, 1.15)), seed=int(x * 90 + 50), seg=22, rings=4)
    fern(g, on(-0.352, -0.010, 0.012), 0.155, 4, 8, a0=-1.25, arc=2.9, rise=1.05)
    fern(g, on(0.350, -0.160, 0.012), 0.105, 9, 7, a0=1.4, arc=2.4, rise=1.25, col=S(0.32, 0.52, 0.16))
    # stones, bark, the bough over it all with its moss and ivy
    g.mat("clay")
    for x, z, r, s in ((0.352, 0.130, (0.040, 0.030, 0.034), 3), (0.318, 0.168, (0.020, 0.014, 0.017), 5), (-0.292, 0.172, (0.020, 0.013, 0.016), 8)):
        blob(g, on(x, z, 0.006), r, lambda p, dd: mul(mix(S(0.50, 0.49, 0.45), S(0.36, 0.42, 0.22), 0.7 * smooth(0.2, 0.9, dd[1] + 0.5 * fbm(p, 30, 2))), 0.85 + 0.3 * fbm(p, 60, 1)), seg=16, rings=9, rough=0.28, freq=1.7, seed=s)
        g.mat("clay")
    bark_piece(g, on(0.02, -0.176, 0.000), on(0.25, -0.168, 0.000), 0.030, 2.8, seed=3, t=0.006)
    P = branch(g, [(-0.355, 0.085, -0.150), (-0.24, 0.215, -0.115), (-0.08, 0.300, -0.040), (0.10, 0.322, 0.020), (0.25, 0.352, 0.075), (0.372, 0.400, 0.130)], 0.017, 0.009, 5, twigs=((0.42, (0.2, 0.55, 0.9), 0.10), (0.60, (0.5, 0.45, -1.0), 0.13), (0.80, (0.3, -0.25, 1.0), 0.075)), seg=11)
    for t, R in ((0.20, 0.016), (0.34, 0.021), (0.47, 0.015), (0.70, 0.015), (0.88, 0.013)):
        c = P[int(t * (len(P) - 1))]
        moss(g, c + (0, 0.006, 0), R * 1.5, R * 0.62, seed=int(t * 50), stalks=5, seg=18, rings=5, sz=0.62)
    ivy(g, [P[2] + (0, 0.014, 0.010), P[9] + (0.004, 0.012, 0.014), P[16] + (0, 0.006, -0.016), P[24] + (0, 0.014, 0.004), P[31] + (0, 0.010, 0.012), P[36] + (0.0, -0.030, 0.012), P[36] + (0.02, -0.095, 0.006)], 21, 0.026, 3)
    a, b = P[int(0.44 * (len(P) - 1))], P[int(0.64 * (len(P) - 1))]
    c = (a + b) / 2
    signboard(g, 0, (c[0], c[1] - 0.058, c[2]), 0.104, ry(-0.22), hang=(a - (0, 0.004, 0), b - (0, 0.004, 0)))
    # bonnets on the moss
    for x, z, s in ((-0.322, 0.128, 1.0), (-0.340, 0.098, 0.75), (-0.306, 0.108, 0.6), (0.336, -0.092, 0.7), (0.318, -0.132, 0.9)):
        p = np.array(on(x, z, 0.020))
        q = p + np.array([rnd.uniform(-0.006, 0.006), 0.034 * s, rnd.uniform(-0.006, 0.006)])
        g.mat("plastic")
        tube(g, spline([p, (p + q) / 2 + (0.002, 0, 0.001), q], 6), 0.0011 * (0.6 + 0.4 * s), 6, S(0.80, 0.70, 0.52))
        r = 0.0085 * s
        lathe(g, [(0.0, r * 0.80), (r * 0.40, r * 0.72), (r * 0.80, r * 0.36), (r, -r * 0.10), (r * 0.95, -r * 0.14), (r * 0.5, r * 0.10), (0.0, r * 0.2)], 16, lambda t, k, l: S(0.62, 0.36, 0.20) if k < 1 else mul(S(0.74, 0.50, 0.30), 0.95 + 0.1 * math.sin(t * 14)) if k < 4 else S(0.86, 0.78, 0.66), q - (0, r * 0.1, 0), close=False)
    for i, (x, z) in enumerate(((-0.215, -0.150), (0.265, 0.165), (0.07, 0.160), (-0.02, -0.135), (0.30, -0.055), (-0.255, 0.155), (0.12, 0.120))):
        litter(g, on(x, z, 0.0035), rnd.uniform(0.040, 0.056), rnd.uniform(0, 6), mul(LEAF[i % 4], rnd.uniform(0.8, 1.1)), i)
    # supper
    lettuce_leaf(g, on(-0.115, -0.030, 0.0025), 0.6, 0.095)
    for i, (x, z) in enumerate(((0.145, 0.018), (0.176, 0.044), (0.153, 0.062))):
        cucumber(g, on(x, z, 0.0015 + 0.0035 * (i % 2)), 0.0215, (1, 0, 0.4), 0.13 * (i % 2), i)
    cuttle(g, on(-0.362, 0.030, 0.006), ry(0.35) @ rot((1, 0, 0), 1.45), 0.080)
    return [build("terr_1", g, 50.0)]


def lettuce_leaf(g, at, a, L, y=0.0):
    c = S(0.38, 0.62, 0.17)
    blade(g, at, (math.cos(a), 0.05, math.sin(a)), L, L * 0.78, c, n=9, m=8, curl=0.05, cup=0.05, ruff=0.035, waves=3.6, shape=lambda t: (0.28 + 0.72 * smooth(0.0, 0.6, t)) * (1 - smooth(0.80, 1.0, t) * 0.6), foot=S(0.86, 0.92, 0.72), tip=mul(c, 0.85), seed=a)


def daisy(g, at, h, seed):
    rnd = random.Random(seed)
    at = np.asarray(at, float)
    q = at + (rnd.uniform(-0.012, 0.012), h, rnd.uniform(-0.012, 0.012))
    stem(g, [at, (at + q) / 2 + (0.003, 0, 0.002), q], 0.0011, S(0.44, 0.56, 0.26), 4, 5)
    n = 13
    for i in range(n):
        a = TAU * i / n
        blade(g, q, (math.cos(a), 0.22, math.sin(a)), 0.0115, 0.0042, S(0.93, 0.92, 0.88), n=2, m=2, curl=0.1, cup=0.2, shape=lambda t: 0.6 + 0.4 * math.sin(math.pi * min(1, t)))
    blob(g.mat("plastic"), q + (0, 0.0010, 0), (0.0042, 0.0026, 0.0042), S(0.92, 0.66, 0.08), seg=10, rings=5, rough=0.1)


def strawberry(g, at, seed):
    rnd = random.Random(seed)
    at = np.asarray(at, float)
    for i in range(7):
        a = TAU * i / 7 + rnd.uniform(-0.3, 0.3)
        o = np.array([math.cos(a), 0, math.sin(a)])
        L = rnd.uniform(0.045, 0.075)
        q = at + o * L * 0.55 + (0, L * 0.95, 0)
        stem(g, [at, at + o * L * 0.2 + (0, L * 0.6, 0), q], 0.0013, S(0.46, 0.50, 0.26), 4, 5)
        for b in (-1.15, 0.0, 1.15):
            d = (math.cos(a + b), -0.05, math.sin(a + b))
            blade(g, q, d, 0.032, 0.026, mul(S(0.26, 0.47, 0.15), rnd.uniform(0.85, 1.2)), n=6, m=4, curl=0.5, cup=0.2, teeth=0.20, teeth_n=5)
    for i, a in enumerate((0.4, 1.7, 3.0)):
        o = np.array([math.cos(a), 0, math.sin(a)])
        q = at + o * 0.045 + (0, 0.018, 0)
        stem(g, [at + (0, 0.01, 0), at + o * 0.026 + (0, 0.048, 0), q + (0, 0.010, 0)], 0.0010, S(0.50, 0.52, 0.30), 4, 6)
        r = 0.0100 if i < 2 else 0.007
        g.mat("glaze")
        lathe(g, [(0.0, -1.35 * r), (0.40 * r, -1.10 * r), (0.85 * r, -0.30 * r), (1.0 * r, 0.30 * r), (0.72 * r, 0.80 * r), (0.0, 0.90 * r)], 14, S(0.78, 0.07, 0.05) if i < 2 else S(0.86, 0.80, 0.52), q, close=False)
        for j in range(16):
            t, v = j * 2.4, -0.9 + 1.4 * j / 15
            rr = r * (1.02 if v > -0.2 else 1.0 + 0.62 * (v + 0.2))
            blob(g.mat("plastic"), q + (math.cos(t) * rr * 0.97, v * r, math.sin(t) * rr * 0.97), 0.0007, S(0.92, 0.78, 0.30), seg=4, rings=2, rough=0)
        for j in range(6):
            b = TAU * j / 6
            blade(g, q + (0, r * 0.85, 0), (math.cos(b), 0.05, math.sin(b)), r * 1.05, r * 0.5, S(0.32, 0.50, 0.18), n=2, m=2, curl=0.8)


def fence(g, a, b, n, h, seed=1):
    """A picket fence for snails."""
    a, b = np.asarray(a, float), np.asarray(b, float)
    d = unit(b - a)
    out = np.cross(d, (0, 1, 0))
    rnd = random.Random(seed)
    g.mat("painted")
    L = np.linalg.norm(b - a)
    w = L / n * 0.62
    for i in range(n):
        p = a + d * L * (i + 0.5) / n
        k = h * rnd.uniform(0.95, 1.03)
        lean = rnd.uniform(-0.03, 0.03)
        s0 = len(g.v)
        loop = [(-w / 2, -0.012), (w / 2, -0.012), (w / 2, k - w * 0.55), (0, k), (-w / 2, k - w * 0.55)]
        f0 = len(g.f)
        c = worn(mul(S(0.86, 0.84, 0.77), rnd.uniform(0.92, 1.04)), rnd.uniform(0.1, 0.45))
        loft(g, [[(x, y, -0.0016) for x, y in loop], [(x, y, 0.0016) for x, y in loop]], c, caps=(True, True))
        M = np.stack([d, (0, 1, 0), out], axis=1) @ rot((0, 0, 1), lean)
        g.move(M, p, s0)
    for y in (0.30, 0.68):
        board(g, a + (0, h * y, 0) + out * -0.0032, b + (0, h * y, 0) + out * -0.0032, h * 0.10, 0.0030, (0, 1, 0), S(0.80, 0.78, 0.71), 0.0006, 6, wear=0.4)


def terr_2():
    """A corner of the kitchen garden."""
    g, rnd = Geo(), random.Random(23)
    w, d = W - 0.012, D - 0.012
    h = flat_mid(lambda x, z: 0.020 + 0.014 * fbm((x, 0, z), 8, 5))
    ground(g, w, d, h, soil(S(0.37, 0.28, 0.205), S(0.64, 0.54, 0.40), 8), room=0.016)
    beads(g.mat("clay"), w - 0.002, d - 0.002, 0.0112, 0.0088, S(0.62, 0.37, 0.25), rnd)
    on = lambda x, z, up=0.0: (x, h(x, z) + up, z)
    # fences along both sides, a gap in each to look through
    for x0, x1, z in ((-0.385, -0.10, -0.194), (0.10, 0.385, 0.194)):
        fence(g, on(x0, z), on(x1, z), 15, 0.082, int(x0 * 10))
    # a pot lying on its side, its soil spilt; snails love it
    c = np.array(on(-0.318, -0.095, 0.050))
    M = ry(0.45) @ rot((0, 0, 1), math.pi / 2 - 0.10)
    g.mat("clay")
    r = 0.052
    lathe(g, [(0.0, -0.050), (r * 0.66, -0.050), (r * 0.92, 0.030), (r * 1.06, 0.030), (r * 1.10, 0.034), (r * 1.10, 0.054), (r * 1.06, 0.057), (r * 0.98, 0.055), (r * 0.94, 0.036), (r * 0.60, -0.040), (0.0, -0.041)], 34, lambda t, k, p: mul(mix(S(0.66, 0.36, 0.23), S(0.80, 0.74, 0.62), 0.45 * smooth(0.15, 0.7, fbm(p, 24, 3))), 0.55 if k > 8 else 1.0), c, rot((0, 1, 0), -0.35) @ rot((0, 0, 1), -math.pi / 2 + 0.06), close=False)
    g.mat("fold")
    blob(g, on(-0.262, -0.078, 0.000), (0.060, 0.013, 0.040), lambda p, dd: mul(SOIL, 0.9 + 0.5 * fbm(p, 50, 3)), seg=18, rings=7, rough=0.25, seed=4)
    for i in range(16):
        blob(g, on(-0.235 + rnd.uniform(-0.05, 0.06), -0.075 + rnd.uniform(-0.05, 0.05), 0.002), rnd.uniform(0.002, 0.005), mul(SOIL, rnd.uniform(0.7, 1.2)), seg=6, rings=4, rough=0.3, seed=i)
    lettuce(g, 0.088, 5, on(0.336, -0.128, 0.0))
    lettuce(g, 0.060, 8, on(-0.345, 0.140, 0.0), 1)
    strawberry(g, on(0.345, 0.075, 0.0), 4)
    for i, (x, z, k) in enumerate(((-0.352, 0.030, 1.0), (-0.200, 0.180, 0.8), (0.045, -0.182, 0.9), (0.372, -0.030, 0.8), (-0.030, 0.186, 0.7), (0.20, -0.186, 1.1), (0.300, 0.176, 0.7))):
        grass(g, on(x, z), 16, 0.085 * k, 0.018, seed=i)
    for i, (x, z, k) in enumerate(((-0.365, 0.060, 0.080), (-0.330, 0.045, 0.062), (-0.215, 0.186, 0.055), (0.075, -0.188, 0.070), (0.105, -0.180, 0.052), (0.378, 0.010, 0.062))):
        daisy(g, on(x, z), k, i)
    # clover over the open ground
    for i in range(54):
        x, z = rnd.uniform(-0.30, 0.34), rnd.uniform(-0.165, 0.165)
        if fbm((x, 0, z), 7, 9) < 0.02:
            continue
        p = np.array(on(x, z, 0.0025))
        a0 = rnd.uniform(0, 6)
        for q in range(3):
            a = a0 + TAU * q / 3
            blade(g, p, (math.cos(a), 0.10, math.sin(a)), 0.0085, 0.0080, mul(S(0.30, 0.50, 0.17), rnd.uniform(0.8, 1.2)), n=2, m=2, curl=0.2, shape=lambda t: 0.4 + 0.6 * math.sin(math.pi * min(1, 0.15 + t * 0.75)))
    # an arch of willow over the path, runner beans up it, the hotel's sign from the middle
    A = [(0.300, 0.050, -0.165), (0.285, 0.200, -0.150), (0.205, 0.315, -0.085), (0.06, 0.352, 0.000), (-0.09, 0.322, 0.075), (-0.185, 0.215, 0.138), (-0.215, 0.050, 0.160)]
    P = spline(A, 46)
    g.mat("cane")
    tube(g, P, 0.0045, 8, lambda i, j, p: mul(S(0.50, 0.36, 0.20), 0.85 + 0.4 * fbm(p, 40, 3)))
    tube(g, [p + (0.006 * math.cos(i * 0.8), 0.006 * math.sin(i * 0.8), 0.006 * math.cos(i * 0.8 + 1)) for i, p in enumerate(P)], 0.0028, 6, lambda i, j, p: mul(S(0.44, 0.31, 0.18), 0.85 + 0.4 * fbm(p, 40, 5)))
    ivy(g, [p + (0.008 * math.cos(i * 1.3), 0.009 * math.sin(i * 1.3), 0.004) for i, p in enumerate(P[2:20])], 14, 0.030, 9, S(0.29, 0.50, 0.17))
    ivy(g, [p + (0.008 * math.cos(i * 1.3), 0.009 * math.sin(i * 1.3), 0.004) for i, p in enumerate(P[::-1][1:14])], 9, 0.028, 12, S(0.29, 0.50, 0.17))
    a, b = P[20], P[27]
    signboard(g, 1, ((a[0] + b[0]) / 2, a[1] - 0.066, (a[2] + b[2]) / 2), 0.104, ry(0.42), hang=(a - (0, 0.003, 0), b - (0, 0.003, 0)))
    # a slice or two, a carrot top
    for i, (x, z) in enumerate(((0.12, 0.030), (0.145, 0.052))):
        cucumber(g, on(x, z, 0.0015 + 0.003 * i), 0.0215, (1, 0, 0.4), 0.13 * i, i)
    lettuce_leaf(g, on(-0.02, -0.055, 0.0025), 2.4, 0.090)
    cuttle(g, on(0.368, 0.100, 0.006), ry(-0.2) @ rot((1, 0, 0), 1.48), 0.080)
    return [build("terr_2", g, 50.0)]


def rock(g, c, r, seed, M=None, base=S(0.62, 0.59, 0.51), mossy=0.5):
    """Bedded limestone."""
    g.mat("clay")

    def col(p, d):
        k = mul(base, 0.84 + 0.24 * math.sin(p[1] * 420 + 3 * fbm(p, 18, seed)) * 0.4 + 0.30 * fbm(p, 40, seed))
        k = mix(k, S(0.36, 0.43, 0.20), mossy * smooth(0.35, 1.0, d[1] + 0.8 * fbm(p, 26, seed + 4)))
        return mix(k, S(0.80, 0.62, 0.22), 0.65 * smooth(0.55, 0.75, fbm(p, 48, seed + 9)))         # lichen
    s0 = len(g.v)
    r = np.asarray(r, float)
    blob(g, (0, 0, 0), r, (1, 1, 1), None, 20, 12, 0.20, 1.5, seed)
    for i in range(s0, len(g.v)):                                        # squared off and stepped like bedded stone
        p = np.asarray(g.v[i])
        q = p / r
        n = max(np.abs(q).max(), 1e-6)
        q = q * (1 + (1 / n - 1) * 0.0) / (np.abs(q) ** 4).sum() ** 0.25 * np.linalg.norm(q)
        st = 1.0 + 0.055 * math.copysign(1, math.sin(q[1] * 9 + seed))
        p = q * r * (st, 1.0, st)
        g.v[i] = tuple(p)
        g.c[i] = tuple(col(p + np.asarray(c), unit(q))[:3]) + (1.0,)
    g.move(np.eye(3) if M is None else M, c, s0)


def terr_3():
    """A sunny rockery."""
    g, rnd = Geo(), random.Random(37)
    w, d = W - 0.012, D - 0.012
    h = flat_mid(lambda x, z: 0.026 + 0.020 * fbm((x, 0, z), 7, 9))
    ground(g, w, d, h, soil(S(0.50, 0.42, 0.325), S(0.76, 0.70, 0.58), 12), room=0.016)
    beads(g.mat("clay"), w - 0.002, d - 0.002, 0.0112, 0.0088, S(0.62, 0.37, 0.25), rnd)
    on = lambda x, z, up=0.0: (x, h(x, z) + up, z)
    for x, y, z, r, s, a in ((-0.340, 0.022, -0.105, (0.050, 0.034, 0.075), 2, 0.2), (-0.348, 0.074, -0.120, (0.038, 0.022, 0.052), 5, -0.3), (-0.345, 0.106, -0.112, (0.026, 0.014, 0.034), 9, 0.5), (-0.350, 0.014, 0.050, (0.036, 0.024, 0.050), 4, 0.1),
                             (0.338, 0.020, 0.095, (0.052, 0.032, 0.070), 7, -0.2), (0.346, 0.068, 0.108, (0.040, 0.020, 0.050), 11, 0.35), (0.352, 0.012, -0.075, (0.032, 0.022, 0.045), 13, 0.4)):
        rock(g, on(x, z, y), r, s, ry(a), mossy=0.25)
    # a slab bridges the way; the motel sign stands on it
    P = branch(g, [(-0.335, 0.190, -0.105), (-0.20, 0.262, -0.075), (-0.04, 0.262, -0.010), (0.13, 0.300, 0.045), (0.335, 0.170, 0.115)], 0.019, 0.013, 17, S(0.60, 0.52, 0.42), twigs=((0.30, (-0.2, 1.0, 0.5), 0.090), (0.55, (0.4, 0.8, -0.7), 0.110), (0.74, (0.3, 0.7, 0.8), 0.07)), seg=12, knots=5)
    m = len(P) - 1
    a, b = P[int(0.36 * m)], P[int(0.54 * m)]
    signboard(g, 2, ((a[0] + b[0]) / 2, (a[1] + b[1]) / 2 + 0.056, (a[2] + b[2]) / 2 + 0.002), 0.104, ry(-0.30), post=0.022)
    # houseleeks and stonecrop in the cracks
    for i, (x, y, z, R) in enumerate(((-0.312, 0.118, -0.062, 0.028), (-0.345, 0.120, -0.075, 0.018), (-0.318, 0.052, 0.018, 0.022), (0.312, 0.098, 0.058, 0.026), (0.345, 0.098, 0.082, 0.016), (0.300, 0.050, 0.030, 0.020), (0.335, 0.048, -0.045, 0.022), (-0.328, 0.142, -0.125, 0.016), (-0.300, 0.012, 0.130, 0.020), (0.290, 0.008, -0.140, 0.022))):
        sedum(g, on(x, z, y - 0.026), R, i, tip=S(0.62, 0.28, 0.24) if i % 3 else S(0.40, 0.22, 0.30))
    for i in range(130):                                                 # gravel, thicker towards the ends
        x = math.copysign(rnd.uniform(0.02, 0.375) ** 0.9, rnd.uniform(-1, 1))
        z = rnd.uniform(-0.185, 0.185)
        r = rnd.uniform(0.0025, 0.0055) if abs(x) < 0.31 and abs(z) < 0.15 else rnd.uniform(0.004, 0.011)
        blob(g.mat("clay"), on(x, z, 0.0008), (r, r * 0.6, r * 0.85), mul(mix(S(0.64, 0.60, 0.52), S(0.50, 0.40, 0.32), rnd.random()), rnd.uniform(0.75, 1.15)), ry(rnd.uniform(0, 3)), 8, 5, 0.18, seed=i)
    for i, (x, z, k) in enumerate(((-0.372, -0.010, 1.0), (0.374, 0.020, 0.8), (0.16, -0.184, 0.9), (-0.14, 0.186, 0.8))):
        grass(g, on(x, z), 18, 0.095 * k, 0.012, S(0.62, 0.58, 0.30), i + 5, lean=0.7)
    # a fir cone, an empty shell, a saucer of water, slices
    cone(g, np.array(on(-0.235, 0.172, 0.014)), 0.062, 0.5)
    placed(g, lambda q: shell(q, 0.022, seed=3.0, seg=14, step=20), on(0.225, 0.168, 0.014), ry(1.0) @ rot((0, 0, 1), 1.2))
    dish(g, on(0.265, -0.160, -0.003), 0.030)
    for i, (x, z) in enumerate(((-0.10, 0.045), (-0.075, 0.066))):
        cucumber(g, on(x, z, 0.0025 + 0.003 * i), 0.0215, (1, 0, 0.4), 0.13 * i, i)
    lettuce_leaf(g, on(0.10, -0.045, 0.004), 0.3, 0.090)
    cuttle(g, on(-0.338, 0.040, 0.003), ry(-0.15) @ rot((1, 0, 0), 1.50), 0.078)
    return [build("terr_3", g, 50.0)]


def cone(g, at, L, a, r=0.016):
    s0 = len(g.v)
    g.mat("wood")
    turned(g, (-L / 2, 0, 0), (L / 2, 0, 0), [(0, r * 0.4), (0.3, r * 0.62), (0.7, r * 0.5), (1, r * 0.1)], 10, S(0.30, 0.19, 0.11))
    n = 74
    for i in range(n):
        t = (i + 0.5) / n
        q = r * math.sin(math.pi * (0.10 + 0.84 * t)) ** 0.7
        b = i * 2.39996
        o = np.array([0, math.cos(b), math.sin(b)])
        s = np.array([0, -math.sin(b), math.cos(b)])
        c = np.array([-L / 2 + L * t, 0, 0]) + o * q * 0.45
        e = c + o * q * 0.62 + (L * 0.045, 0, 0)
        w = q * 0.42
        f0 = len(g.f)
        loft(g, [[c - s * w * 0.6, c + s * w * 0.6], [e - s * w, e + s * w], [e - s * w * 0.5 + (0.0016, 0, 0) + o * 0.001, e + s * w * 0.5 + (0.0016, 0, 0) + o * 0.001]], lambda p, i, k: (S(0.32, 0.20, 0.11), S(0.55, 0.37, 0.21), S(0.66, 0.50, 0.32))[i], closed=False)
        g.turn(f0, lambda m, o=o: (1.0, 0, 0) + o * 0.3)
        f1 = len(g.f)
        for f in range(f0, f1):                                         # and its back
            g.face([g.vert(np.asarray(g.v[k]) - np.array([0.0006, 0, 0]) - o * 0.0004, mul(g.c[k], 0.7)) for k in g.f[f][::-1]], g.uv[f][::-1])
            g.set[len(g.f) - 1] = True
    g.move(ry(a), at, s0)


# ------------------------------------------------------------------ the aquarium

def akv_keret():
    g = Geo()
    rim(g, AW + 0.012, AD + 0.012, 0.0, 0.014, 0.030)
    corners(g, AW, AD, 0.014, AH - 0.062)
    silicone(g, AW, AD, 0.014, AH - 0.064)
    # --- a hood of oak: four sides, two flaps on top, brass hinges
    y0, y1 = AH - 0.062, AH - 0.012
    w, d = AW + 0.016, AD + 0.016
    g.mat("wood")
    for sz in (-1, 1):
        board(g, (-w / 2, (y0 + y1) / 2, sz * (d / 2 - 0.006)), (w / 2, (y0 + y1) / 2, sz * (d / 2 - 0.006)), y1 - y0, 0.012, (0, 1, 0), lambda q, x, p: oak(p), 0.002, 6)
    for sx in (-1, 1):
        board(g, (sx * (w / 2 - 0.006), (y0 + y1) / 2, -d / 2 + 0.0125), (sx * (w / 2 - 0.006), (y0 + y1) / 2, d / 2 - 0.0125), y1 - y0 - 0.0006, 0.012, (0, 1, 0), lambda q, x, p: oak(p, 0.95), 0.002, 3)
    board(g, (-w / 2 - 0.004, y1 + 0.006, -d / 4 + 0.006), (w / 2 + 0.004, y1 + 0.006, -d / 4 + 0.006), d / 2 - 0.016, 0.012, (0, 0, 1), lambda q, x, p: oak(p, 1.06), 0.0025, 8)
    s0 = len(g.v)
    board(g, (-w / 2 - 0.004, 0.006, 0), (w / 2 + 0.004, 0.006, 0), d / 2 + 0.010, 0.012, (0, 0, 1), lambda q, x, p: oak(p, 1.02), 0.0025, 8)
    g.mat("steel")
    turned(g, (0, 0.012, d / 4 - 0.020), (0, 0.032, d / 4 - 0.020), [(0, 0.005), (0.35, 0.004), (0.5, 0.008), (0.8, 0.0095), (1, 0.006)], 16, BRASS)
    g.move(np.eye(3), (0, y1, d / 4 + 0.002), s0)
    for x in (-0.28, 0.28):
        rod(g, (x - 0.02, y1 + 0.0135, 0.0035), (x + 0.02, y1 + 0.0135, 0.0035), 0.0035, None, 10, BRASS)
        for sz in (-1, 1):
            box(g, (x, y1 + 0.0128, 0.0035 + sz * 0.012), (0.038, 0.0016, 0.020), 0.0005, None, lambda l, p: brass(p))
    # --- a brass plate for its name, a thermometer, the air line with its pump on the back
    dial(g, (0.402, 0.395, AD / 2 + 0.0005), 0.023, 1)
    dial(g, (-0.402, 0.395, -AD / 2 - 0.0005), 0.023, -1)
    g.mat("rubber")
    tube(g, spline([(-0.330, y1 - 0.004, -0.196), (-0.330, y0 - 0.03, -0.195), (-0.328, 0.22, -0.194), (-0.326, 0.075, -0.190), (-0.318, 0.060, -0.180)], 26), 0.0024, 6, S(0.62, 0.70, 0.66))
    g.mat("clay")
    rod(g, (-0.322, 0.052, -0.176), (-0.300, 0.052, -0.168), 0.0075, None, 12, S(0.42, 0.50, 0.55), 0.002)
    gl = Geo()
    panes(gl, AW - 0.004, AD - 0.004, 0.014, AH - 0.062, WATER, 4.0, 0.0)
    # --- the water's skin
    nx, nz = 26, 14
    xs, zs = np.linspace(-AW / 2 + 0.006, AW / 2 - 0.006, nx + 1), np.linspace(-AD / 2 + 0.006, AD / 2 - 0.006, nz + 1)
    up = lambda x, z: WATER + 0.0011 * fbm((x, 0, z), 11, 4) + 0.0016 * math.exp(-min(AW / 2 - abs(x), AD / 2 - abs(z)) / 0.006) + 0.0016 * math.sin(math.hypot(x + 0.31, z + 0.17) * 190) * math.exp(-math.hypot(x + 0.31, z + 0.17) / 0.07)
    ids = [[gl.vert((x, up(x, z), z), tuple(S(0.42, 0.66, 0.58)) + (0.30,)) for z in zs] for x in xs]
    f0 = len(gl.f)
    for i in range(nx):
        for j in range(nz):
            gl.face((ids[i][j], ids[i][j + 1], ids[i + 1][j + 1], ids[i + 1][j]), [(0, 0), (0, 1), (1, 1), (1, 0)])
    gl.turn(f0, (0, 1, 0))
    f = Geo().mat("feny")
    rod(f, (-0.36, y0 + 0.012, -0.06), (0.36, y0 + 0.012, -0.06), 0.0075, None, 12, (1, 1, 1))
    return [build("akv_keret", g, 40.0), build("akv_uveg", gl, 60.0), build("akv_feny", f, 60.0)]


def akv_belso():
    g, rnd = Geo(), random.Random(5)
    w, d = AW - 0.012, AD - 0.012

    def h(x, z):
        k = max(smooth(0.33, 0.43, abs(x)), smooth(0.150, 0.198, abs(z)) * 0.5)
        return 0.0455 + 0.0020 * fbm((x, 0, z), 20, 6) * (1 - k) + k * (0.034 + 0.018 * fbm((x, 0, z), 7, 1) + (0.020 if x < 0 else 0.0))
    sand = lambda p, t: mul(mix(S(0.66, 0.56, 0.40), S(0.44, 0.34, 0.23), 0.7 * smooth(0.6, 0.1, t)), 0.85 + 0.3 * fbm(p, 70, 2) + 0.25 * fbm(p, 16, 4))
    ground(g, w, d, h, sand, mat="clay")
    on = lambda x, z, up=0.0: (x, h(x, z) + up, z)
    g.mat("clay")
    tones = [S(0.60, 0.52, 0.40), S(0.44, 0.40, 0.35), S(0.72, 0.66, 0.55), S(0.52, 0.36, 0.25), S(0.36, 0.36, 0.34)]
    for i in range(560):
        x, z = rnd.uniform(-w / 2 + 0.006, w / 2 - 0.006), rnd.uniform(-d / 2 + 0.006, d / 2 - 0.006)
        mid = abs(x) < 0.36 and abs(z) < 0.15
        r = rnd.uniform(0.0025, 0.0050) if mid else rnd.uniform(0.004, 0.0095)
        blob(g, on(x, z, 0.0004), (r, r * 0.55, r * 0.85), mul(rnd.choice(tones), rnd.uniform(0.75, 1.2)), ry(rnd.uniform(0, 3)), 7, 4, 0.10, seed=i)
    for sz in (-1, 1):                                                   # pebbles pressed against the glass
        for i in range(230):
            x = rnd.uniform(-w / 2 + 0.008, w / 2 - 0.008)
            y = 0.007 + (h(x, sz * d / 2) - 0.010) * rnd.random() ** 0.8
            r = rnd.uniform(0.0030, 0.0085)
            blob(g, (x, y, sz * (d / 2 - 0.0012)), (r, r * rnd.uniform(0.6, 0.9), 0.0030), mul(rnd.choice(tones), rnd.uniform(0.70, 1.15)), rot((0, 0, 1), rnd.uniform(-0.5, 0.5)), 7, 4, 0.12, seed=i)
    for x, z, r, s in ((0.392, 0.120, (0.036, 0.034, 0.046), 3), (0.345, 0.178, (0.022, 0.016, 0.016), 6), (-0.400, 0.110, (0.030, 0.024, 0.040), 8), (0.405, -0.150, (0.026, 0.020, 0.030), 12)):
        blob(g, on(x, z, r[1] * 0.45), r, lambda p, dd: mul(mix(S(0.48, 0.47, 0.44), S(0.25, 0.34, 0.16), 0.65 * smooth(0.3, 0.9, dd[1] + 0.6 * fbm(p, 24, 1))), 0.85 + 0.3 * fbm(p, 50, 1)), seg=18, rings=10, rough=0.18, seed=s)
    # --- a root that reaches over the snails' way
    g.mat("wood")
    root = lambda pts, r0, r1, sd: branch(g, pts, r0, r1, sd, S(0.40, 0.27, 0.17), seg=11, knots=4)
    P = root([(0.405, 0.075, 0.060), (0.330, 0.205, 0.035), (0.20, 0.262, -0.010), (0.04, 0.250, -0.060), (-0.12, 0.300, -0.110), (-0.20, 0.350, -0.140)], 0.024, 0.006, 4)
    root([P[12], P[12] + (-0.05, 0.050, 0.060), P[12] + (-0.12, 0.065, 0.110), P[12] + (-0.17, 0.045, 0.150)], 0.012, 0.004, 9)
    root([(0.420, 0.070, 0.010), (0.350, 0.150, -0.060), (0.300, 0.210, -0.130)], 0.014, 0.005, 13)
    anubias(g, P[7] + (0, 0.012, 0), 7, 0.070, 2)
    anubias(g, P[20] + (0, 0.010, 0), 5, 0.055, 5)
    anubias(g, on(0.375, 0.030, 0.005), 6, 0.060, 7)
    # --- tape grass at the ends and along the sides, a red-leaved clump
    for i, (x, z, n) in enumerate(((-0.400, -0.120, 12), (-0.375, -0.165, 9), (-0.415, -0.030, 9), (-0.250, -0.182, 6), (-0.120, 0.186, 5), (0.140, -0.186, 6), (0.415, -0.080, 8), (-0.330, 0.184, 6))):
        ribbons(g, on(x, z), n, 0.33, i + 3, top=WATER - 0.002, R=0.020)
    for i in range(16):
        a = rnd.uniform(0, TAU)
        p = np.array(on(-0.392 + 0.022 * math.cos(a), 0.050 + 0.030 * math.sin(a)))
        L = rnd.uniform(0.10, 0.20)
        o = np.array([rnd.uniform(-0.25, 0.35), 0, rnd.uniform(-0.3, 0.3)])
        Q = stem(g, [p, p + o * L * 0.4 + (0, L * 0.6, 0), p + o * L + (0, L, 0)], 0.0010, S(0.50, 0.26, 0.18), 4, 7)
        for j in range(2, 7):
            for s in (0, 1):
                b = j * 1.57 + s * math.pi + i
                blade(g, Q[j], (math.cos(b), 0.35, math.sin(b)), 0.022, 0.009, mul(mix(S(0.58, 0.20, 0.16), S(0.46, 0.50, 0.20), 1 - j / 7), rnd.uniform(0.85, 1.15)), n=3, m=2, curl=0.5)
    # --- the lido's sign, a sunken amphora and a snail-sized ladder down into the water
    signboard(g, 3, (0.255, 0.140, -0.178), 0.110, ry(0.10), post=0.070)
    amphora(g, np.array(on(-0.300, 0.165, 0.022)), 0.5)
    ladder(g)
    # duckweed on top
    for i in range(70):
        a, q = rnd.uniform(0, TAU), abs(rnd.gauss(0, 0.09))
        x, z = 0.30 + math.cos(a) * q * 1.2, -0.10 + math.sin(a) * q
        if abs(x) > w / 2 - 0.006 or abs(z) > d / 2 - 0.006:
            continue
        for s in range(rnd.choice((2, 3))):
            b = s * 2.1 + i
            blade(g, (x, WATER + 0.0018, z), (math.cos(b), 0.0, math.sin(b)), 0.0062, 0.0050, mul(S(0.42, 0.62, 0.20), rnd.uniform(0.8, 1.2)), n=2, m=2, curl=0.0, cup=0.1)
    return [build("akv_belso", g, 50.0)]


def amphora(g, at, a, k=0.62):
    s0 = len(g.v)
    g.mat("clay")
    prof = [(0.0, -0.075), (0.012, -0.074), (0.016, -0.066), (0.040, -0.030), (0.047, 0.005), (0.040, 0.036), (0.020, 0.052), (0.016, 0.066), (0.024, 0.076), (0.021, 0.079), (0.013, 0.068), (0.014, 0.050), (0.0, 0.040)]
    lathe(g, prof, 26, lambda t, i, p: mul(mix(S(0.68, 0.40, 0.26), S(0.30, 0.38, 0.20), 0.6 * smooth(0.1, 0.8, fbm(p, 22, 3))), 0.4 if i > 9 else (0.62 if 0.0 < p[1] < 0.012 else 1.0)), close=False)
    for s in (-1, 1):
        tube(g, spline([(s * 0.016, 0.062, 0), (s * 0.040, 0.062, 0), (s * 0.045, 0.040, 0), (s * 0.038, 0.030, 0)], 10), 0.0045, 7, S(0.64, 0.37, 0.24))
    g.move((ry(a) @ rot((0, 0, 1), -1.32)) * k, at, s0)


def ladder(g):
    """Leaning from the rim of the tank down to the gravel, for the bathers."""
    a, b = np.array([-0.085, WATER + 0.030, 0.185]), np.array([-0.050, 0.055, 0.165])
    g.mat("wood")
    s = np.array([0.026, 0, 0.0])
    for q in (-1, 1):
        rod(g, a + s * q, b + s * q, 0.0026, None, 7, S(0.62, 0.46, 0.28))
    n = 13
    for i in range(n):
        p = a + (b - a) * (i + 0.5) / n
        rod(g, p - s * 1.12, p + s * 1.12, 0.0020, None, 6, S(0.66, 0.50, 0.32))


ALL = [terr_keret, terr_1, terr_2, terr_3, akv_keret, akv_belso]


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    done = []
    for fn in ALL:
        if not ONLY or fn.__name__ in ONLY:
            done += fn()
    for o in done:
        if not o.name.endswith(("_uveg", "_feny")):
            bake_ao([o], 0.80, 20, 0.07, 0.16)
    for o in done:
        print("part %-14s %6d tris  %s" % (o.name, tris(o), [m.name for m in o.data.materials]))
    export(OUT, done)
    print("exported", OUT)


if __name__ == "__main__":
    main()
