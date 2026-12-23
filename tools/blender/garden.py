"""Csigaszedő: the garden behind the snail base, modelled in Blender and exported to one GLB.

  blender -b --factory-startup --python tools/blender/garden.py -- assets/props/garden.glb [part ...]

  agyas        the raised bed with its marker, trowel and watering can; salata_a, salata_b lettuces
  hordo        the rain barrel; hordo_cso the gutter behind the shed and the pipe along its wall
  komposzt     the slatted compost bin and what is in it
  uveghaz      the greenhouse: brick, white-painted timber; uveghaz_uveg its panes; uveghaz_belso the
               beds, the staging and the pots in it; uveghaz_ajto(+_uveg) the door, its hinge at the origin
  paradicsom_a, paradicsom_b    tomato plants tied up their sticks
  telek        the greenhouse's plot before it is built: pegs, string, the first bricks

Every part stands on the ground at y = 0. Materials are named as in scripts/gear.gd.
"""
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy  # noqa: E402
import numpy as np  # noqa: E402
from pics import region, sticker  # noqa: E402
from plants import blade, blob, grass, lettuce, seedling, stem, tomato_plant  # noqa: E402
from shapes import S, TAU, Geo, bake_ao, board, box, build, export, fbm, lathe, loft, mix, mul, rod, rot, screw, smooth, spline, tris, tube, turned, unit, worn  # noqa: E402
from shed import beam, fork, iron, slab, spade, watering_can, wood_tone  # noqa: E402
from things import BRASS, flowerpot, mug, placed, ry  # noqa: E402

ARGS = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
OUT = ARGS[0] if ARGS else "garden.glb"
ONLY = ARGS[1:]

OLD = S(0.48, 0.40, 0.31)                       # weathered larch
SOIL = S(0.33, 0.26, 0.20)
WHITE = S(0.84, 0.83, 0.78)
ZINC = S(0.60, 0.63, 0.64)
BRICK = [S(0.62, 0.30, 0.21), S(0.56, 0.26, 0.19), S(0.68, 0.37, 0.25), S(0.50, 0.25, 0.20), S(0.64, 0.33, 0.22)]


def earth(p, seed=1.0):
    c = mul(SOIL, 0.85 + 0.35 * fbm(p, 9, seed) + 0.25 * fbm(p, 34, seed + 2))
    return mix(c, S(0.52, 0.43, 0.33), 0.4 * smooth(0.45, 0.7, fbm(p, 26, seed + 5)))


def bed(g, x0, x1, z0, z1, h, nx, nz, seed=1.0, mat="fold"):
    """A piece of dug ground: h(x, z) its surface."""
    xs, zs = np.linspace(x0, x1, nx + 1), np.linspace(z0, z1, nz + 1)
    g.mat(mat)
    ids = [[g.vert((x, h(x, z), z), earth((x, h(x, z), z), seed)) for z in zs] for x in xs]
    f0 = len(g.f)
    for i in range(nx):
        for j in range(nz):
            q = [(i, j), (i, j + 1), (i + 1, j + 1), (i + 1, j)]
            g.face([ids[a][b] for a, b in q], [(xs[a], zs[b]) for a, b in q])
    g.turn(f0, (0, 1, 0))


def crumbs(g, rnd, n, spot, r=(0.006, 0.018)):
    for i in range(n):
        x, y, z = spot(rnd)
        q = rnd.uniform(*r)
        c = mul(SOIL, rnd.uniform(0.8, 1.25)) if rnd.random() < 0.72 else mul(S(0.58, 0.54, 0.47), rnd.uniform(0.7, 1.1))
        blob(g.mat("fold" if c[0] < 0.12 else "clay"), (x, y + q * 0.15, z), (q, q * 0.65, q * 0.85), c, ry(rnd.uniform(0, 3)), 8, 5, 0.25, seed=i)


def marker(g, i, at, M, w=0.17, post=0.30):
    """A painted board on a stake; i: which of the pictures."""
    s0 = len(g.v)
    h, t = w * 0.5, 0.012
    g.mat("beam")
    turned(g, (0, -post, -0.014), (0, h * 0.42, -0.014), [(0, 0.004), (0.10, 0.012), (0.98, 0.013), (1, 0.009)], 8, mul(OLD, 0.9))
    g.mat("wood")
    box(g, (0, 0, 0), (w, h, t), 0.0025, None, lambda l, p: mul(S(0.42, 0.31, 0.21), 1 + 0.2 * fbm(p, 14, i)))
    u0, v0, u1, v1 = region("kerti")
    q = (u1 - u0) / 3
    g.mat("kepek")
    sticker(g, lambda u, v: ((u - 0.5) * w * 0.985, (v - 0.5) * h * 0.97, t / 2 + 0.0006), 1, 1, (u0 + q * i + 0.0008, v0 + 0.0008, u0 + q * (i + 1) - 0.0008, v1 - 0.0008))
    for sx in (-1, 1):
        screw(g.mat("iron"), (sx * w * 0.44, h * 0.36, t / 2), (0, 0, 1), 0.0035, S(0.30, 0.25, 0.20))
    g.move(M, at, s0)


def trowel(g):
    """Stuck in the soil, its handle up: the origin is where the blade goes in."""
    g.mat("steel")
    f0 = len(g.f)
    rows = []
    for t in np.linspace(0, 1, 9):
        w = 0.030 * (0.55 + 0.45 * smooth(0, 0.3, t)) * (1 - smooth(0.62, 1.0, t) * 0.96)
        rows.append([(w * x, 0.055 - 0.115 * t, 0.010 * (x * x - 1) * (1 - 0.4 * t)) for x in np.linspace(-1, 1, 7)])
    loft(g, rows, lambda p, i, k: mul(S(0.58, 0.59, 0.60), 0.8 + 0.3 * fbm(p, 60, 2)), closed=False)
    g.turn(f0, (0, 0, 1))
    f0 = len(g.f)
    loft(g, [[(x, y, z - 0.0014) for x, y, z in r] for r in rows], lambda p, i, k: mul(S(0.50, 0.51, 0.52), 0.8 + 0.3 * fbm(p, 60, 4)), closed=False)
    g.turn(f0, (0, 0, -1))
    tube(g, spline([(0, 0.045, -0.009), (0, 0.075, -0.014), (0, 0.100, 0.004), (0, 0.125, 0.006)], 12), 0.0045, 8, S(0.56, 0.57, 0.58))
    g.mat("wood")
    turned(g, (0, 0.118, 0.006), (0, 0.235, 0.006), [(0, 0.008), (0.08, 0.0115), (0.35, 0.0095), (0.75, 0.0130), (0.95, 0.0120), (1, 0.006)], 14, lambda t, k, p: S(0.70, 0.16, 0.10) if k > 3 else S(0.62, 0.44, 0.26))


def agyas():
    g, rnd = Geo(), random.Random(3)
    hx, hz = 1.30, 0.65
    # two boards a side, posts in the corners and half way, a rail to sit on
    for k, (y, w) in enumerate(((0.040, 0.220), (0.232, 0.150))):
        for sz in (-1, 1):
            beam(g.mat("beam"), (-hx, y, sz * (hz - 0.02)), (hx, y, sz * (hz - 0.02)), w, 0.040, (0, 1, 0), k * 3.1 + sz, mul(OLD, 0.94 + 0.10 * k), 6, 0.003)
        for sx in (-1, 1):
            beam(g, (sx * (hx - 0.02), y, -hz + 0.042), (sx * (hx - 0.02), y, hz - 0.042), w, 0.040, (0, 1, 0), k * 2.3 + sx * 1.7, mul(OLD, 0.94 + 0.10 * k), 4, 0.002)
    for sx in (-1, 0, 1):
        for sz in (-1, 1):
            z = sz * (hz - 0.075) if sx else sz * (hz + 0.022)
            x = sx * (hx - 0.075)
            beam(g, (x, -0.10, z), (x, 0.305, z), 0.070, 0.070 if sx else 0.045, (1, 0, 0), sx * 3 + sz, mul(OLD, 0.8), 1)
            if not sx:
                for y in (0.075, 0.232):
                    screw(g.mat("iron"), (x, y, z + sz * 0.0225), (0, 0, sz), 0.008, iron((x, y, z), 1))
                g.mat("beam")
    for sz in (-1, 1):
        beam(g, (-hx - 0.045, 0.322, sz * (hz - 0.005)), (hx + 0.045, 0.322, sz * (hz - 0.005)), 0.110, 0.030, (0, 0, 1), sz * 6.1, mul(OLD, 1.1), 6, 0.002)
    for sx in (-1, 1):
        beam(g, (sx * (hx - 0.005), 0.322, -hz + 0.052), (sx * (hx - 0.005), 0.322, hz - 0.052), 0.110, 0.030, (1, 0, 0), sx * 4.7, mul(OLD, 1.06), 4, 0.002)
    g.mat("iron")
    for sz in (-1, 1):
        for x in np.linspace(-1.25, 1.25, 8):
            for d in (-0.030, 0.030):
                screw(g, (x + d * 0.3, 0.337, sz * (hz - 0.005) + d), (0, 1, 0), 0.0042, S(0.24, 0.20, 0.16))
        for sx in (-1, 1):
            for y in (0.040, 0.110, 0.200, 0.268):
                screw(g, (sx * (hx - 0.075), y, sz * hz), (0, 0, sz), 0.0050, S(0.26, 0.22, 0.18))
                screw(g, (sx * hx, y, sz * (hz - 0.075)), (sx, 0, 0), 0.0050, S(0.26, 0.22, 0.18))
    # the soil: two ridges with a trodden furrow, sunk a little towards the boards
    top = lambda x, z: 0.255 + 0.042 * math.exp(-((abs(z) - 0.30) / 0.155) ** 2) + 0.012 * fbm((x, 0, z), 5, 2) + 0.007 * fbm((x, 0, z), 17, 6) - 0.022 * smooth(hz - 0.12, hz - 0.03, abs(z)) - 0.022 * smooth(hx - 0.12, hx - 0.03, abs(x))
    bed(g, -hx + 0.03, hx - 0.03, -hz + 0.03, hz - 0.03, top, 74, 38, 2.0)
    crumbs(g, rnd, 90, lambda r: (lambda x, z: (x, top(x, z), z))(r.uniform(-1.2, 1.2), r.uniform(-0.57, 0.57)))
    # straw under the lettuces
    g.mat("cane")
    for i in range(190):
        x, z = -1.0 + 0.5 * rnd.randrange(5) + rnd.gauss(0, 0.085), rnd.choice((-0.30, 0.30)) + rnd.gauss(0, 0.070)
        a, L = rnd.uniform(0, 3.2), rnd.uniform(0.04, 0.10)
        d = np.array([math.cos(a), 0, math.sin(a)]) * L / 2
        y = top(x, z) + rnd.uniform(0.002, 0.010)
        tube(g, [(x - d[0], y, z - d[2]), (x, y + 0.004, z), (x + d[0], y + rnd.uniform(-0.003, 0.006), z + d[2])], 0.0014, 4, mul(S(0.80, 0.68, 0.40), rnd.uniform(0.75, 1.1)), caps="flat")
    marker(g, 0, (-1.13, 0.475, 0.500), ry(0.20) @ rot((1, 0, 0), -0.10), 0.20, 0.26)
    placed(g, trowel, (0.78, top(0.78, 0.03) + 0.004, 0.03), ry(0.8) @ rot((0, 0, 1), 0.22), 1.15)
    placed(g, watering_can, (1.62, 0.0, 0.52), ry(0.75), 1.12)
    # the snails' own way in: a little ladder and an arrow, chalked on the board
    g.mat("wood")
    a, b = np.array([-0.52, 0.350, hz + 0.045]), np.array([-0.52, 0.004, hz + 0.150])
    for s in (-1, 1):
        rod(g, a + (s * 0.032, 0, 0), b + (s * 0.032, 0, 0), 0.0050, None, 8, S(0.62, 0.47, 0.30))
    for i in range(9):
        p = a + (b - a) * (i + 0.5) / 9
        rod(g, p - (0.038, 0, 0), p + (0.038, 0, 0), 0.0038, None, 7, S(0.66, 0.51, 0.33))
    for i, (x, z) in enumerate(((-1.42, 0.35), (-1.36, -0.45), (0.15, -0.76), (1.40, -0.20), (-0.20, 0.735), (0.70, 0.745))):
        grass(g, (x, -0.01, z), 26, 0.17, 0.05, S(0.30, 0.42, 0.14), i, sway=0.5, lean=0.7)
    # an iron crook behind it for the lantern (the wagon's own is hung on it: kocsi_lampas)
    P = spline([(-0.30, -0.25, -0.76), (-0.30, 0.55, -0.76), (-0.30, 1.05, -0.755), (-0.30, 1.235, -0.66), (-0.30, 1.225, -0.50), (-0.30, 1.140, -0.425), (-0.30, 1.112, -0.395), (-0.30, 1.130, -0.370)], 44)
    tube(g.mat("iron"), P, 0.0068, 8, lambda i, j, p: iron(p, 3))
    turned(g, (-0.30, 0.0, -0.76), (-0.30, 0.040, -0.76), [(0, 0.022), (0.5, 0.020), (1, 0.008)], 10, iron((0, 0, 0), 3))
    out = [build("agyas", g, 45.0)]
    for n, k, s in (("salata_a", 0, 3), ("salata_b", 1, 8), ("salata_c", 0, 12)):
        q = Geo()
        lettuce(q, 0.175, s, (0, 0, 0), k, sway=0.25)
        out.append(build(n, q, 60.0))
    return out


def hordo():
    g, rnd = Geo(), random.Random(7)
    # on four bricks and two planks
    for sx in (-1, 1):
        for sz in (-1, 1):
            c = rnd.choice(BRICK)
            box(g.mat("clay"), (sx * 0.17, 0.034, sz * 0.15), (0.118, 0.068, 0.245), 0.006, ry(rnd.uniform(-0.06, 0.06)), lambda l, p, c=c: mul(c, 0.85 + 0.3 * fbm(p, 20, 2)))
    for x in (-0.20, 0.0, 0.20):
        beam(g.mat("beam"), (x, 0.084, -0.36), (x, 0.084, 0.36), 0.165, 0.032, (1, 0, 0), x * 9, mul(OLD, 0.75), 3)
    y0, H = 0.100, 0.92
    R = lambda t: 0.292 + 0.072 * math.sin(math.pi * (0.03 + 0.94 * t)) ** 0.9          # its belly
    n = 17
    ts = np.linspace(0, 1, 13)
    g.mat("beam")
    for i in range(n):
        a0, a1 = TAU * i / n + 0.006, TAU * (i + 1) / n - 0.006
        tone = mul(S(0.42, 0.31, 0.21), rnd.uniform(0.80, 1.15))
        seed = rnd.random() * 40
        rows = []
        for t in ts:
            y, r = y0 + H * t, R(t)
            ring = []
            for q, rr in ((0.0, r - 0.004), (0.10, r), (0.36, r + 0.0025), (0.64, r + 0.0025), (0.90, r), (1.0, r - 0.004), (0.92, r - 0.026), (0.5, r - 0.027), (0.08, r - 0.026)):
                a = a0 + (a1 - a0) * q
                ring.append((math.cos(a) * rr, y, math.sin(a) * rr))
            rows.append(ring)

        def col(p, j, k, tone=tone, seed=seed):
            wt = wood_tone(tone, seed)(0.5, 0, (p[1] * 0.4, math.atan2(p[2], p[0]) * 0.36, seed))
            wt = mix(wt, mul(wt, 0.45), smooth(0.55, 0.0, ts[j]) * 0.7 * (0.6 + 0.4 * fbm(p, 8, seed)))       # damp from below
            wt = mix(wt, S(0.27, 0.33, 0.15), 0.5 * smooth(0.25, 0.7, fbm(p, 11, 3) + 0.5 * smooth(0.35, 0.0, ts[j])))
            return mul(wt, 0.55 if k > 5 else 1.0)
        f0 = len(g.f)
        th = (a0 + a1) / 2
        loft(g, rows, col, caps=(True, True), uv=lambda i_, k_, seed=seed: (seed + ts[i_] * H, seed * 1.7 + k_ * 0.024))
        mid = np.array([math.cos(th), 0, math.sin(th)])
        g.turn(f0, lambda m, mid=mid: (m - mid * (R((m[1] - y0) / H) - 0.013) - (0, m[1], 0)) if y0 + 0.004 < m[1] < y0 + H - 0.004 else (0, m[1] - 0.5, 0))
    g.mat("iron")
    for t, w in ((0.06, 0.045), (0.27, 0.038), (0.73, 0.038), (0.94, 0.045)):
        prof = [(R(t - w / 2 / H) + 0.0022, y0 + H * t - w / 2), (R(t - w / 2 / H) + 0.0055, y0 + H * t - w / 2 + 0.002), (R(t + w / 2 / H) + 0.0055, y0 + H * t + w / 2 - 0.002), (R(t + w / 2 / H) + 0.0022, y0 + H * t + w / 2)]
        lathe(g, prof, 44, lambda th, k, p: mix(iron(p, t), S(0.42, 0.21, 0.11), 0.55 * smooth(0.0, 0.6, fbm(p, 14, t * 9))), close=True)
        a = 0.6 + t * 4
        for d in (-0.02, 0.02):
            r = R(t) + 0.0050
            screw(g, (math.cos(a + d) * r, y0 + H * t, math.sin(a + d) * r), (math.cos(a), 0, math.sin(a)), 0.0065, iron((t, 0, d), 4))
    # the head it stands on and the water with a leaf or two
    g.mat("beam")
    lathe(g, [(0.0, y0 + 0.05), (R(0.05) - 0.02, y0 + 0.05)], 24, mul(OLD, 0.5), close=False)
    g.mat("viz")
    lathe(g, [(0.0, y0 + H - 0.075), (R(0.92) - 0.024, y0 + H - 0.075)], 40, S(0.10, 0.13, 0.12), close=False)
    for i, (x, z) in enumerate(((0.10, 0.12), (-0.05, 0.20), (0.17, -0.02))):
        blade(g, (x, y0 + H - 0.0735, z), (math.cos(i * 2.2), 0.0, math.sin(i * 2.2)), 0.060, 0.032, (S(0.62, 0.48, 0.16), S(0.40, 0.46, 0.16), S(0.55, 0.30, 0.14))[i], n=5, m=4, curl=-0.1, cup=0.12)
    # the lid pushed half aside
    s0 = len(g.v)
    for k in range(4):
        x0, x1 = -0.335 + k * 0.1675 + 0.002, -0.335 + (k + 1) * 0.1675 - 0.002
        q = np.linspace(x0, x1, 9)
        edge = lambda x: math.sqrt(max(0.0009, 0.336 ** 2 - x * x))
        wt = wood_tone(mul(OLD, rnd.uniform(0.92, 1.15)), k * 3.3)
        f0, v0 = len(g.f), len(g.v)
        slab(g.mat("beam"), [(x, -edge(x)) for x in q] + [(x, edge(x)) for x in q[::-1]], -0.012, 0.012, lambda p, wt=wt: wt(0.5, 0, (p[0], p[2], p[1] * 0.4)), 0.004)
        for i in range(f0, len(g.f)):                                    # the grain runs along the plank
            g.uv[i] = [(v, u + k * 0.37) for u, v in g.uv[i]]
        g.move(rot((1, 0, 0), -math.pi / 2), (0, 0, 0), v0)
    for z in (-0.17, 0.17):
        beam(g.mat("beam"), (-0.275, 0.024, z), (0.275, 0.024, z), 0.060, 0.024, (0, 0, 1), z * 9, OLD, 3)
        for x in (-0.25, -0.085, 0.085, 0.25):
            screw(g.mat("iron"), (x, 0.036, z), (0, 1, 0), 0.006, iron((x, 0, z), 2))
    g.move(rot((0, 0, 1), -0.045) @ ry(0.35), (-0.175, y0 + H + 0.022, -0.10), s0)
    # a brass tap, a drop hanging from it, and an enamel mug on a nail
    a = 1.25
    o = np.array([math.cos(a), 0, math.sin(a)])
    c = o * (R(0.13)) + (0, y0 + H * 0.13, 0)
    g.mat("steel")
    turned(g, c - o * 0.01, c + o * 0.105, [(0, 0.018), (0.12, 0.018), (0.16, 0.024), (0.24, 0.024), (0.28, 0.0135), (0.62, 0.0135), (0.66, 0.018), (0.95, 0.018), (1, 0.010)], 14, BRASS)
    tube(g, spline([c + o * 0.085, c + o * 0.108 - (0, 0.004, 0), c + o * 0.118 - (0, 0.030, 0), c + o * 0.118 - (0, 0.052, 0)], 10), 0.0105, 10, BRASS)
    turned(g, c + o * 0.072, c + o * 0.072 + (0, 0.040, 0), [(0, 0.012), (0.5, 0.0085), (1, 0.0085)], 10, BRASS)
    tube(g, [c + o * 0.072 + (0, 0.042, 0) + np.cross(o, (0, 1, 0)) * q for q in (-0.026, 0.0, 0.026)], 0.0062, 8, BRASS)
    g.mat("glaze")
    blob(g, c + o * 0.118 - (0, 0.058, 0), (0.0045, 0.0062, 0.0045), S(0.70, 0.80, 0.82), seg=10, rings=7, rough=0)
    a = 2.15
    o = np.array([math.cos(a), 0, math.sin(a)])
    c = o * (R(0.80) + 0.006) + (0, y0 + H * 0.80, 0)
    rod(g.mat("iron"), c - o * 0.02, c + o * 0.045 + (0, 0.008, 0), 0.0028, None, 7, S(0.25, 0.22, 0.20))
    M = np.stack([(0, 1.0, 0), -o, np.cross((0, 1.0, 0), -o)], axis=1)
    placed(g, lambda q: mug(q, (0, 0, 0), 0.040, 0.082, S(0.88, 0.87, 0.81), S(0.16, 0.26, 0.46), tea=None), c + o * 0.046 + (0, -0.066, 0), M)
    a = 0.70
    o = np.array([math.cos(a), 0, math.sin(a)])
    t = np.cross((0, 1, 0), o)
    s0 = len(g.v)
    plaque(g, 2, 0.21)
    g.move(np.stack([t, (0, 1, 0), o], axis=1), o * (R(0.56) + 0.012) + (0, y0 + H * 0.56, 0), s0)
    out = [build("hordo", g, 45.0)]
    # --- the gutter behind the shed and the pipe along its side
    p = Geo().mat("steel")
    zc = lambda q, k=1.0: mix(mul(ZINC, k * (0.84 + 0.30 * smooth(-0.4, 0.5, fbm(q, 16, 3)))), S(0.36, 0.30, 0.22), 0.30 * smooth(0.2, 0.7, fbm(q, 6, 5)))
    r = 0.060
    xs = np.linspace(-7.15, -0.36, 24)
    gy = lambda x: 2.505 - 0.010 * (x + 7.15)
    prof = [(math.cos(b) * r, math.sin(b) * r) for b in np.linspace(math.pi, TAU, 13)]
    f0 = len(p.f)
    loft(p, [[(x, gy(x) + v, -3.565 + u) for u, v in prof] for x in xs], lambda q, i, k: zc(q), closed=False)
    p.turn(f0, lambda m: (0, m[1] - gy(m[0]), m[2] + 3.565))
    f0 = len(p.f)
    loft(p, [[(x, gy(x) + v * 0.97, -3.565 + u * 0.97) for u, v in prof] for x in xs], lambda q, i, k: zc(q, 0.8), closed=False)
    p.turn(f0, lambda m: (0, gy(m[0]) - m[1], -m[2] - 3.565))
    for s in (-1, 1):
        tube(p, [(x, gy(x), -3.565 + s * r) for x in xs], 0.0055, 6, lambda i, j, q: zc(q, 1.05))
    for x, sg in ((xs[0], -1), (xs[-1], 1)):
        f0 = len(p.f)
        loft(p, [[(x, gy(x) + v, -3.565 + u) for u, v in prof], [(x + sg * 0.002, gy(x) + v * 0.99, -3.565 + u * 0.99) for u, v in prof]], ZINC, closed=True, caps=(False, True))
        p.turn(f0, (sg, 0, 0))
    for x in np.linspace(-6.9, -0.6, 9):
        P = [(x, gy(x) + math.sin(b) * (r + 0.004), -3.565 + math.cos(b) * (r + 0.004)) for b in np.linspace(math.pi, TAU, 9)] + [(x, gy(x) + 0.055, -3.565 + r + 0.010), (x, gy(x) + 0.060, -3.565 + r + 0.07)]
        tube(p, P, 0.0045, 6, lambda i, j, q: zc(q, 0.7))
    a = np.array([-0.45, gy(-0.45) - r, -3.565])
    turned(p, a + (0, 0.014, 0), a - (0, 0.085, 0), [(0, 0.050), (0.3, 0.050), (0.9, 0.042), (1, 0.042)], 18, lambda t, k, q: zc(q))
    x = -0.565
    P = spline([a - (0, 0.075, 0), a - (0, 0.16, -0.02), (x + 0.02, 2.10, -3.40), (x, 1.93, -3.12), (x, 1.62, -1.90), (x, 1.36, -0.88), (x + 0.03, 1.27, -0.55), (-0.38, 1.21, -0.26), (-0.21, 1.13, -0.10), (-0.17, 1.04, -0.075)], 60)
    tube(p, P, 0.040, 16, lambda i, j, q: zc(q), caps="flat")
    for t in (0.10, 0.26, 0.50, 0.74, 0.90):                                      # its joints, and straps to the wall
        i = int(t * 59)
        d = unit(P[i + 1] - P[i - 1])
        turned(p, P[i] - d * 0.035, P[i] + d * 0.035, [(0, 0.0435), (0.12, 0.0455), (0.88, 0.0455), (1, 0.0435)], 18, lambda t, k, q: zc(q, 0.92))
    p.mat("iron")
    for t in (0.36, 0.62):
        i = int(t * 59)
        d = unit(P[i + 1] - P[i - 1])
        u = unit(np.cross(d, (1, 0, 0)))
        s = np.cross(u, d)
        tube(p, [P[i] + (u * math.sin(b) + s * math.cos(b)) * 0.043 for b in np.linspace(0, TAU, 20, endpoint=False)], 0.0032, 6, iron((0, 0, 0), 2), closed=True)
        rod(p, P[i] - (0.040, 0, 0), P[i] - (0.085, 0, 0), 0.006, None, 8, iron((0, 1, 0), 2))
    out.append(build("hordo_cso", p, 50.0))
    return out


def plaque(g, i, w):
    """The painted board alone, facing +z."""
    h, t = w * 0.5, 0.012
    g.mat("wood")
    box(g, (0, 0, 0), (w, h, t), 0.0025, None, lambda l, p: mul(S(0.42, 0.31, 0.21), 1 + 0.2 * fbm(p, 14, i)))
    u0, v0, u1, v1 = region("kerti")
    q = (u1 - u0) / 3
    g.mat("kepek")
    sticker(g, lambda u, v: ((u - 0.5) * w * 0.985, (v - 0.5) * h * 0.97, t / 2 + 0.0006), 1, 1, (u0 + q * i + 0.0008, v0 + 0.0008, u0 + q * (i + 1) - 0.0008, v1 - 0.0008))
    for sx in (-1, 1):
        for sy in (-1, 1):
            screw(g.mat("iron"), (sx * w * 0.46, sy * h * 0.40, t / 2), (0, 0, 1), 0.0040, S(0.30, 0.25, 0.20))


def scrap(g, kind, at, a, rnd, k=1.0):
    """Kitchen scraps."""
    s0 = len(g.v)
    if kind == "peel":                    # a banana's skin
        for i in range(4):
            b = TAU * i / 4 + 0.3
            o = np.array([math.cos(b), 0, math.sin(b)])
            P = spline([(0, 0.045, 0), o * 0.030 + (0, 0.040, 0), o * 0.080 + (0, 0.012, 0), o * 0.120 + (0, 0.004, 0)], 9)
            tube(g.mat("plastic"), P, [0.010, 0.014, 0.017, 0.017, 0.016, 0.014, 0.012, 0.008, 0.004], 8, lambda i, j, p: mix(S(0.86, 0.68, 0.16), S(0.34, 0.22, 0.10), 0.8 * smooth(0.0, 0.5, fbm(p, 40, 3))), ry=0.0035, up=(0, 1, 0))
        turned(g, (0, 0.040, 0), (0.006, 0.066, 0), [(0, 0.012), (0.5, 0.007), (1, 0.005)], 8, S(0.40, 0.30, 0.14))
    elif kind == "egg":
        prof = [(0.0, -0.020)] + [(0.0215 * math.sin(t), -0.020 * math.cos(t)) for t in np.linspace(0.25, 1.62, 7)] + [(0.0205 * math.sin(t), -0.0185 * math.cos(t)) for t in np.linspace(1.55, 0.3, 6)] + [(0.0, -0.018)]
        lathe(g.mat("clay"), prof, 18, lambda t, j, p: S(0.84, 0.66, 0.50) if j < 8 else S(0.93, 0.91, 0.86), rmod=lambda t, j: 0.0015 * math.sin(t * 5) if 5 < j < 10 else 0.0, close=False)
        for i in range(len(g.v) - 1, s0 - 1, -1):
            x, y, z = g.v[i]
            if y > -0.004:
                g.v[i] = (x, y + 0.004 * math.sin(math.atan2(z, x) * 7), z)
    elif kind == "carrot":
        turned(g.mat("plastic"), (0, 0.012, 0), (0.10, 0.004, 0), [(0, 0.009), (0.05, 0.0135), (0.4, 0.0105), (0.9, 0.004), (1, 0.001)], 12, lambda t, j, p: mul(S(0.88, 0.42, 0.09), 0.9 + 0.15 * math.sin(p[1] * 900)))
        for i in range(6):
            d = unit((-1.0, rnd.uniform(0.1, 0.8), rnd.uniform(-0.6, 0.6)))
            blade(g, (0, 0.012, 0), d, 0.07, 0.018, mul(S(0.33, 0.52, 0.17), rnd.uniform(0.8, 1.2)), n=5, m=2, curl=0.8, teeth=0.6, teeth_n=4)
    elif kind == "cabbage":
        blade(g, (0, 0.006, 0), (1, 0.35, 0), 0.16, 0.15, S(0.50, 0.64, 0.34), n=8, m=8, curl=0.9, cup=0.35, ruff=0.03, waves=3, foot=S(0.82, 0.86, 0.68), shape=lambda t: (0.3 + 0.7 * smooth(0, 0.5, t)) * (1 - smooth(0.8, 1, t) * 0.5))
    elif kind == "apple":
        lathe(g.mat("glaze"), [(0.0, -0.028), (0.010, -0.031), (0.021, -0.025), (0.010, -0.010), (0.0085, 0.004), (0.012, 0.016), (0.023, 0.026), (0.011, 0.031), (0.0, 0.026)], 14, lambda t, j, p: S(0.72, 0.14, 0.09) if j in (1, 2, 6, 7) else S(0.86, 0.76, 0.52), rmod=lambda t, j: 0.002 * math.sin(t * 4 + j), close=False)
        rod(g.mat("wood"), (0, 0.026, 0), (0.003, 0.046, 0), 0.0012, None, 5, S(0.30, 0.20, 0.12))
    elif kind == "onion":
        blob(g.mat("glaze"), (0, 0.020, 0), (0.026, 0.021, 0.026), lambda p, d: mul(S(0.74, 0.46, 0.22), 0.85 + 0.2 * math.sin(math.atan2(d[2], d[0]) * 12)), seg=20, rings=10, rough=0.03)
    M = rot((0, 0, 1), rnd.uniform(-0.3, 0.3)) @ rot((1, 0, 0), rnd.uniform(-0.3, 0.3)) @ ry(a)
    if kind == "apple":
        M = ry(a) @ rot((0, 0, 1), 1.4)
    if kind == "egg":
        M = ry(a) @ rot((0, 0, 1), rnd.uniform(-0.6, 0.6))
    g.move(M * k, at, s0)


def komposzt():
    g, rnd = Geo(), random.Random(19)
    hx, hz = 0.66, 0.60
    # larch slats round four posts; the front ones lift out of their grooves, two are missing
    for sx in (-1, 1):
        for sz in (-1, 1):
            beam(g.mat("beam"), (sx * (hx - 0.02), -0.05, sz * (hz - 0.02)), (sx * (hx - 0.02), 1.03, sz * (hz - 0.02)), 0.075, 0.075, (1, 0, 0), sx * 2 + sz, mul(OLD, 0.78), 3)
    for k in range(6):
        y = 0.085 + k * 0.163
        for sx in (-1, 1):
            beam(g, (sx * (hx + 0.030), y, -hz - 0.03), (sx * (hx + 0.030), y, hz + 0.03), 0.118, 0.025, (0, 1, 0), k * 1.9 + sx, mul(OLD, rnd.uniform(0.86, 1.1)), 4, rnd.uniform(-0.004, 0.004))
            for sz in (-1, 1):
                for d in (-0.03, 0.03):
                    screw(g.mat("iron"), (sx * (hx + 0.043), y + d, sz * (hz - 0.02)), (sx, 0, 0), 0.0050, S(0.28, 0.23, 0.18))
                g.mat("beam")
        beam(g, (-hx - 0.012, y, -hz - 0.030), (hx + 0.012, y, -hz - 0.030), 0.118, 0.025, (0, 1, 0), k * 2.7, mul(OLD, rnd.uniform(0.86, 1.1)), 4, rnd.uniform(-0.004, 0.004))
        if k < 4:
            beam(g, (-hx + 0.024, y, hz - 0.004), (hx - 0.024, y + rnd.uniform(-0.004, 0.004), hz - 0.004), 0.122, 0.025, (0, 1, 0), k * 3.7, mul(OLD, rnd.uniform(0.9, 1.15)), 4, rnd.uniform(-0.005, 0.005))
    for sx in (-1, 1):                                                    # the grooves they stand in
        for d in (-0.024, 0.024):
            beam(g, (sx * (hx - 0.068), 0.0, hz - 0.004 + d), (sx * (hx - 0.068), 1.02, hz - 0.004 + d), 0.030, 0.020, (1, 0, 0), sx + d * 30, mul(OLD, 0.9), 2)
    # the two front slats that are out lean on the side
    for k, x in enumerate((0.0, 0.06)):
        beam(g, (hx + 0.12 + x, 0.03, 0.40 - x), (hx + 0.085 + x * 0.6, 1.20, 0.10 - x), 0.122, 0.025, (0, 0.2, 1), 5.5 + k, mul(OLD, 1.1), 4)
    # the heap: old earth low down, straw and leaves, then this week's kitchen
    def h(x, z):
        k = 1 - smooth(0.25, 0.62, math.hypot(x * 0.95, (z + 0.06) * 1.0))
        return 0.50 + 0.36 * k + 0.13 * smooth(0.45, -0.5, z) + 0.035 * fbm((x, 0, z), 5, 3) + 0.018 * fbm((x, 0, z), 14, 8) - 0.10 * smooth(0.30, 0.56, z)
    bed(g, -hx + 0.02, hx - 0.02, -hz + 0.02, hz - 0.02, h, 40, 36, 7.0)
    f0 = len(g.f)
    per = [(x, hz - 0.03) for x in np.linspace(-hx + 0.03, hx - 0.03, 30)] + [(hx - 0.03, z) for z in np.linspace(hz - 0.03, -hz + 0.03, 28)[1:]] + [(x, -hz + 0.03) for x in np.linspace(hx - 0.03, -hx + 0.03, 30)[1:]] + [(-hx + 0.03, z) for z in np.linspace(-hz + 0.03, hz - 0.03, 28)[1:-1]]
    tt = (0, 0.25, 0.5, 0.75, 1.0)
    loft(g, [[(x * (1 + 0.012 * fbm((x * 3, t * 3, z * 3), 1.0, 2)), h(x, z) * t, z * (1 + 0.012 * fbm((x * 3, t * 3, z * 3), 1.0, 5))) for x, z in per] for t in tt], lambda p, i, k: earth(p, 7.0), uv=lambda i, k: (0.044 * k, 0.6 * tt[i]))
    g.turn(f0, lambda m: (m[0] / hx, 0, m[2] / hz))
    spot = lambda s=0.42: (lambda x, z: (x, h(x, z), z))(rnd.gauss(0, s * 0.6), rnd.gauss(-0.04, s * 0.55))

    def on():
        while True:
            x, y, z = spot()
            if abs(x) < hx - 0.08 and abs(z) < hz - 0.08:
                return x, y, z
    g.mat("cane")
    for i in range(330):
        x, y, z = on()
        a, L = rnd.uniform(0, 3.2), rnd.uniform(0.05, 0.15)
        d = np.array([math.cos(a), rnd.uniform(-0.25, 0.25), math.sin(a)]) * L / 2
        tube(g, [(x - d[0], y + 0.010 - d[1], z - d[2]), (x, y + 0.016, z), (x + d[0], y + 0.010 + d[1], z + d[2])], 0.0017, 4, mul(S(0.78, 0.64, 0.36), rnd.uniform(0.6, 1.1)), caps="flat")
    for i in range(150):
        x, y, z = on()
        a = rnd.uniform(0, TAU)
        L = rnd.uniform(0.045, 0.085)
        blade(g, (x, y + rnd.uniform(0.004, 0.020), z), (math.cos(a), rnd.uniform(-0.1, 0.35), math.sin(a)), L, L * rnd.uniform(0.45, 0.65), mul(rnd.choice([S(0.52, 0.31, 0.14), S(0.62, 0.44, 0.17), S(0.42, 0.25, 0.13), S(0.44, 0.48, 0.18), S(0.34, 0.45, 0.15)]), rnd.uniform(0.75, 1.15)), n=4, m=2, curl=rnd.uniform(-0.6, 0.8), cup=0.25)
    for kind, x, z in (("peel", 0.12, 0.10), ("egg", -0.16, 0.13), ("egg", -0.115, 0.165), ("egg", 0.29, -0.06), ("carrot", -0.02, 0.22), ("carrot", 0.05, 0.255), ("cabbage", -0.27, 0.02), ("cabbage", 0.02, -0.08), ("cabbage", 0.24, 0.18), ("apple", 0.17, 0.02), ("apple", -0.05, 0.06), ("onion", -0.20, -0.14), ("peel", -0.33, 0.17), ("carrot", 0.32, 0.08)):
        scrap(g, kind, (x, h(x, z) + (0.024 if kind == "egg" else 0.022 if kind == "apple" else 0.010), z), rnd.uniform(0, 6), rnd, 1.15)
    # the fork, left standing in it
    placed(g, fork, (0.30, h(0.30, -0.20) + 0.13, -0.20), rot((0, 0, 1), -0.20) @ rot((1, 0, 0), -0.10) @ rot((0, 0, 1), math.pi) @ ry(0.4), 1.0)
    for i, (x, z) in enumerate(((-0.74, 0.30), (0.10, 0.70), (-0.40, 0.70), (-0.76, -0.35), (0.76, -0.45), (0.55, 0.68))):
        grass(g, (x, -0.01, z), 26, 0.20, 0.05, S(0.30, 0.42, 0.14), i + 11, sway=0.5, lean=0.7)
    return [build("komposzt", g, 45.0)]


# ------------------------------------------------------------------ the greenhouse

GW, GD = 1.20, 1.50                        # half its width and depth
SILL, EAVES, RIDGE = 0.455, 1.72, 2.36
DOORW = 0.41                               # half the door's width
BAYS = 5
PATH = 0.44                                # half the path's width


def bricks(g, a, b, out, courses, rnd, h=0.066, L=0.235, t=0.10, joint=0.011, first=0.0):
    """A wall one brick thick from a to b, its face `out`."""
    a, b, out = np.asarray(a, float), np.asarray(b, float), unit(out)
    d = unit(b - a)
    W = float(np.linalg.norm(b - a))
    n = max(1, round(W / (L + joint)))
    step = W / n
    M = np.stack([d, (0, 1, 0), np.cross(d, (0, 1, 0))], axis=1)
    g.mat("clay")
    box(g, a + d * W / 2 + (0, first + courses * (h + joint) / 2, 0) - out * 0.006, (W - 0.024, courses * (h + joint) - 0.004, t - 0.020), 0.002, M, S(0.52, 0.48, 0.42))
    for c in range(courses):
        y = first + (h + joint) * (c + 0.5)
        x = 0.0
        cuts = [0.0] + ([step * 0.5 + step * i for i in range(n)] if c % 2 else [step * i for i in range(1, n)]) + [W]
        for q0, q1 in zip(cuts, cuts[1:]):
            if q1 - q0 < 0.03:
                continue
            base = mul(rnd.choice(BRICK), rnd.uniform(0.82, 1.12))
            soot = rnd.random() < 0.10
            sd = rnd.random() * 50

            def col(l, p, base=base, soot=soot, sd=sd):
                k = mul(base, 0.86 + 0.28 * fbm(p, 22, sd))
                k = mix(k, S(0.24, 0.16, 0.15), 0.6) if soot else k
                k = mix(k, S(0.80, 0.75, 0.68), 0.35 * smooth(0.35, 0.75, fbm(p, 9, 4)))              # lime
                return mix(k, S(0.28, 0.34, 0.16), 0.65 * smooth(0.25, 0.0, p[1] + 0.10 * fbm(p, 7, 2)))
            q0, q1 = q0 + (joint / 2 if q0 > 0 else 0.0), q1 - (joint / 2 if q1 < W - 1e-6 else 0.0)
            m = a + d * (q0 + q1) / 2 + (0, y, 0) + out * rnd.uniform(-0.0015, 0.0025)
            box(g, m, (q1 - q0, h, t), 0.005, M @ rot((0, 0, 1), rnd.uniform(-0.006, 0.006)), col)


def pane(g, q, seed, mist=0.05, cells=(4, 6), crack=False):
    """A sheet of old glass between four corners (seen from outside, anticlockwise)."""
    q = [np.asarray(p, float) for p in q]
    nx, ny = cells
    g.mat("jar")
    ids = []
    for j in range(ny + 1):
        row = []
        for i in range(nx + 1):
            u, v = i / nx, j / ny
            p = (q[0] * (1 - u) + q[1] * u) * (1 - v) + (q[3] * (1 - u) + q[2] * u) * v
            e = min(u, 1 - u) * nx * 0.5, min(v, 1 - v) * ny * 0.5
            a = 0.022 + 0.060 * math.exp(-min(e) * 2.2) + 0.55 * mist * max(0.0, 0.35 + 1.1 * fbm(p, 3.1, seed)) + 0.045 * smooth(0.30, 0.0, v)
            row.append(g.vert(p, tuple(mix(S(0.80, 0.91, 0.89), S(0.62, 0.70, 0.48), smooth(0.4, 0.0, v) * 0.7)[:3]) + (min(0.40, a),)))
        ids.append(row)
    for j in range(ny):
        for i in range(nx):
            g.face((ids[j][i], ids[j][i + 1], ids[j + 1][i + 1], ids[j + 1][i]), [(0, 0), (1, 0), (1, 1), (0, 1)])
            g.set[len(g.f) - 1] = True


def bar(g, a, b, w=0.034, t=0.040, side=(1, 0, 0), wear=0.55, seed=None, n=3):
    a, b = np.asarray(a, float), np.asarray(b, float)
    seed = float(a[0] * 3.1 + a[1] * 1.7 + b[2] * 2.3) if seed is None else seed
    c = lambda q, x, p: mix(mul(WHITE, 0.93 + 0.08 * fbm(p, 8, seed)), S(0.34, 0.40, 0.24), 0.45 * smooth(0.75, 0.35, p[1]) * smooth(0.0, 0.5, fbm(p, 9, 6)))
    board(g.mat("fal"), a, b, w, t, side, c, 0.004, n, 0.0, seed, wear=wear)


def uveghaz():
    g, gl, rnd = Geo(), Geo(), random.Random(41)
    for a, b, out in (((GW - 0.05, 0, GD - 0.10), (GW - 0.05, 0, -GD + 0.10), (1, 0, 0)), ((-GW + 0.05, 0, -GD + 0.10), (-GW + 0.05, 0, GD - 0.10), (-1, 0, 0)),
                      ((GW, 0, -GD + 0.05), (-GW, 0, -GD + 0.05), (0, 0, -1)),
                      ((-GW, 0, GD - 0.05), (-DOORW - 0.035, 0, GD - 0.05), (0, 0, 1)), ((DOORW + 0.035, 0, GD - 0.05), (GW, 0, GD - 0.05), (0, 0, 1))):
        bricks(g, a, b, out, 7, rnd, first=-0.077)                          # one course goes into the ground
    y = 0.462 + 0.016
    # the sill all round
    for sx in (-1, 1):
        bar(g, (sx * (GW - 0.045), y, -GD), (sx * (GW - 0.045), y, GD), 0.135, 0.034, (1, 0, 0), 0.7, n=8)
    bar(g, (-GW + 0.024, y + 0.0004, -GD + 0.045), (GW - 0.024, y + 0.0004, -GD + 0.045), 0.135, 0.034, (0, 0, 1), 0.7, n=6)
    for s in (-1, 1):
        bar(g, (s * (DOORW + 0.035), y + 0.0004, GD - 0.045), (s * (GW - 0.024), y + 0.0004, GD - 0.045), 0.135, 0.034, (0, 0, 1), 0.7, n=3)
    y0 = y + 0.017
    zs = np.linspace(-GD + 0.05, GD - 0.05, BAYS + 1)
    slope = lambda x: RIDGE - (RIDGE - EAVES) * abs(x) / GW
    ux = unit((GW, -(RIDGE - EAVES), 0))
    for sx in (-1, 1):
        x = sx * (GW - 0.05)
        for i, z in enumerate(zs):
            e = i in (0, BAYS)
            bar(g, (x, y0, z), (x, EAVES, z), 0.062 if e else 0.036, 0.062 if e else 0.046, (0, 0, 1), 0.6)
        bar(g, (x, EAVES + 0.020, -GD - 0.02), (x, EAVES + 0.020, GD + 0.02), 0.080, 0.052, (0, 1, 0), 0.6, n=8)
        bar(g, (x, 1.10, zs[0] + 0.03), (x, 1.10, zs[-1] - 0.03), 0.030, 0.030, (0, 1, 0), 0.6, n=8)
        for a, b in zip(zs, zs[1:]):
            for lo, hi in ((y0, 1.10), (1.10, EAVES)):
                q = [(x, lo, a), (x, lo, b), (x, hi, b), (x, hi, a)]
                pane(gl, q if sx < 0 else [q[1], q[0], q[3], q[2]], rnd.random() * 30, 0.07)
        # rafters; the panes lap like tiles, one of them propped open
        for i, z in enumerate(zs):
            e = i in (0, BAYS)
            bar(g, (sx * 0.018, RIDGE - 0.02, z), (sx * (GW + 0.035), slope(GW + 0.035) - 0.004, z), 0.050 if e else 0.034, 0.050, (0, 0, 1), 0.6, n=4)
        for i, (a, b) in enumerate(zip(zs, zs[1:])):
            for k, (s0, s1) in enumerate(((0.02, 0.36), (0.34, 0.68), (0.66, 1.035))):
                if sx < 0 and i == 3 and k == 0:
                    continue
                lift = 0.034 - 0.006 * k
                p = lambda s, z, l: np.array([sx * GW * s, slope(GW * s), z]) + np.array([sx * (RIDGE - EAVES), GW, 0]) / math.hypot(GW, RIDGE - EAVES) * l
                q = [p(s1, a, lift + 0.006), p(s1, b, lift + 0.006), p(s0, b, lift), p(s0, a, lift)]
                pane(gl, q if sx < 0 else [q[1], q[0], q[3], q[2]], rnd.random() * 30, 0.09, (3, 4))
    # the vent: a frame with its pane, hinged at the ridge, held by a notched stay
    a, b = zs[3], zs[4]
    M = rot((0, 0, 1), -0.52)
    s = np.array([-GW, -(RIDGE - EAVES), 0]) / math.hypot(GW, RIDGE - EAVES)
    s = M @ s
    o = np.array([-0.030, RIDGE + 0.022, 0])
    L = 0.47
    for z in (a + 0.02, b - 0.02):
        bar(g, o + (0, 0, z), o + s * L + (0, 0, z), 0.034, 0.024, (0, 0, 1), 0.5)
    for q in (0.0, L):
        bar(g, o + s * q + (0, 0, a + 0.004), o + s * q + (0, 0, b - 0.004), 0.034, 0.024, s, 0.5)
    pane(gl, [o + s * L + (0, 0, a + 0.02), o + s * L + (0, 0, b - 0.02), o + (0, 0, b - 0.02), o + (0, 0, a + 0.02)], 3.3, 0.06, (3, 4))
    zm = (a + b) / 2
    rod(g.mat("iron"), o + s * (L - 0.02) + (0, -0.010, zm), (-0.40, slope(0.40) + 0.028, zm), 0.0045, None, 7, S(0.22, 0.21, 0.20))
    # ridge board with its cap, a turned finial at each end
    bar(g, (0, RIDGE + 0.022, -GD - 0.04), (0, RIDGE + 0.022, GD + 0.04), 0.085, 0.030, (1, 0, 0), 0.7, n=8)
    bar(g, (0, RIDGE - 0.022, -GD - 0.02), (0, RIDGE - 0.022, GD + 0.02), 0.100, 0.030, (0, 1, 0), 0.6, n=8)
    for sz in (-1, 1):
        turned(g.mat("fal"), (0, RIDGE + 0.030, sz * (GD - 0.04)), (0, RIDGE + 0.250, sz * (GD - 0.04)), [(0, 0.030), (0.10, 0.030), (0.14, 0.018), (0.24, 0.014), (0.30, 0.026), (0.42, 0.034), (0.54, 0.026), (0.60, 0.012), (0.66, 0.015), (0.95, 0.006), (1, 0.002)], 18, lambda t, k, p: worn(WHITE, 0.4 * smooth(0, 0.6, fbm(p, 14, 3))))
    # the gables
    for sz in (-1, 1):
        z = sz * (GD - 0.05)
        xs = [-0.80, DOORW * -1 - 0.018, DOORW + 0.018, 0.80] if sz > 0 else [-0.60, 0.0, 0.60]
        for x in xs:
            e = sz > 0 and abs(x) < 0.5
            bar(g, (x, 0.0 if e else y0, z), (x, slope(x) - 0.02, z), 0.050 if e else 0.034, 0.060 if e else 0.044, (1, 0, 0), 0.6)
        bar(g, (-GW + 0.05, EAVES + 0.006, z), (GW - 0.05, EAVES + 0.006, z), 0.050, 0.046, (0, 1, 0), 0.6, n=5)
        if sz > 0:
            for s_ in (-1, 1):
                bar(g, (s_ * (DOORW + 0.035), 1.10, z), (s_ * (GW - 0.06), 1.10, z), 0.028, 0.030, (0, 1, 0), 0.6, n=2)
        else:
            bar(g, (-GW + 0.06, 1.10, z), (GW - 0.06, 1.10, z), 0.028, 0.030, (0, 1, 0), 0.6, n=5)
        edges = sorted([-GW + 0.05] + xs + [GW - 0.05])
        for a, b in zip(edges, edges[1:]):
            door = sz > 0 and -0.5 < a < b < 0.5
            rows = [] if door else [((y0, y0), (1.10, 1.10)), ((1.10, 1.10), (EAVES, EAVES))]
            for lo, hi in rows + [((EAVES, EAVES), (slope(a) - 0.01, slope(b) - 0.01))]:
                if a < 0 < b:
                    qs = [[(a, lo[0], z), (0, lo[0], z), (0, slope(0) - 0.01, z), (a, hi[0], z)], [(0, lo[1], z), (b, lo[1], z), (b, hi[1], z), (0, slope(0) - 0.01, z)]] if lo[0] == EAVES else [[(a, lo[0], z), (b, lo[1], z), (b, hi[1], z), (a, hi[0], z)]]
                else:
                    qs = [[(a, lo[0], z), (b, lo[1], z), (b, hi[1], z), (a, hi[0], z)]]
                for q in qs:
                    pane(gl, q if sz > 0 else [q[1], q[0], q[3], q[2]], rnd.random() * 30, 0.06)
    # a cracked pane, taped up
    x = -GW + 0.046
    c = np.array([x, 1.43, (zs[2] + zs[3]) / 2])
    P = [c + (0, 0.24, 0.26), c + (0, 0.10, 0.10), c + (0, 0.02, 0.03), c + (0, -0.12, -0.03), c + (0, -0.27, -0.09)]
    for q in (P, [P[2], c + (0, 0.05, -0.12), c + (0, 0.12, -0.26)]):
        tube(g.mat("plastic"), q, 0.0010, 4, S(0.86, 0.92, 0.92), caps="flat")
    for q, a in ((c + (-0.002, 0.03, 0.03), 0.6), (c + (-0.002, -0.10, -0.03), 1.3)):
        box(g.mat("card"), q, (0.0008, 0.022, 0.100), 0.0003, rot((1, 0, 0), a), S(0.62, 0.56, 0.44))
    # gutters with a pipe down the back corners
    zc = lambda q: mix(mul(ZINC, 0.84 + 0.30 * smooth(-0.4, 0.5, fbm(q, 16, 3))), S(0.36, 0.30, 0.22), 0.3 * smooth(0.2, 0.7, fbm(q, 6, 5)))
    for sx in (-1, 1):
        r, x = 0.036, sx * (GW + 0.060)
        y = slope(GW + 0.035) - 0.012
        prof = [(math.cos(b) * r, math.sin(b) * r) for b in np.linspace(math.pi, TAU, 9)]
        g.mat("steel")
        for k, sgn in ((1.0, 1), (0.95, -1)):
            f0 = len(g.f)
            loft(g, [[(x + u * k, y + v * k, z) for u, v in prof] for z in np.linspace(-GD - 0.05, GD + 0.05, 10)], lambda q, i, j: zc(q), closed=False)
            g.turn(f0, lambda m, sgn=sgn: ((m[0] - x) * sgn, (m[1] - y - 0.001) * sgn, 0))
        for s_ in (-1, 1):
            tube(g, [(x + s_ * r, y, z) for z in np.linspace(-GD - 0.05, GD + 0.05, 10)], 0.0036, 6, lambda i, j, q: zc(q))
        P = spline([(x, y - r + 0.004, -GD + 0.12), (x, y - 0.12, -GD + 0.12), (sx * (GW + 0.030), y - 0.22, -GD + 0.12), (sx * (GW + 0.030), 0.9, -GD + 0.12), (sx * (GW + 0.030), 0.16, -GD + 0.12), (sx * (GW + 0.10), 0.07, -GD + 0.12)], 30)
        tube(g, P, 0.024, 12, lambda i, j, q: zc(q), caps="flat")
        for y_ in (0.35, 1.25):
            tube(g, [(sx * (GW + 0.030) + 0.027 * math.cos(b), y_, -GD + 0.12 + 0.027 * math.sin(b)) for b in np.linspace(0, TAU, 16, endpoint=False)], 0.0035, 6, zc((0, y_, 0)), closed=True)
    # a step of stone before the door
    box(g.mat("clay"), (0, -0.018, GD + 0.17), (1.02, 0.075, 0.34), 0.014, ry(0.02), lambda l, p: mul(S(0.52, 0.50, 0.46), 0.85 + 0.3 * fbm(p, 9, 3)))
    out = [build("uveghaz", g, 45.0), build("uveghaz_uveg", gl, 60.0)]

    # --- the door, the pin of its hinges at the origin, in front of the post, so that it swings clear of it;
    # x to the right along it
    d, dg = Geo(), Geo()
    w, H = 2 * DOORW - 0.012, EAVES - 0.040
    for x in (0.030, w - 0.030):
        bar(d, (x, 0.03, 0), (x, H, 0), 0.060, 0.036, (1, 0, 0), 0.65)
    for y, h_ in ((0.085, 0.110), (0.70, 0.080), (1.20, 0.030), (H - 0.030, 0.060)):
        bar(d, (0.058, y, 0), (w - 0.058, y, 0), h_, 0.034, (0, 1, 0), 0.65, n=2)
    for i in range(6):
        x = 0.062 + (w - 0.124) * (i + 0.5) / 6
        board(d.mat("fal"), (x, 0.125, 0), (x, 0.665, 0), (w - 0.124) / 6 - 0.003, 0.014, (1, 0, 0), S(0.30, 0.50, 0.46), 0.003, 2, seed=i, wear=0.5)
    for lo, hi in ((0.74, 1.185), (1.215, H - 0.060)):
        pane(dg, [(0.058, lo, 0), (w - 0.058, lo, 0), (w - 0.058, hi, 0), (0.058, hi, 0)], lo * 9, 0.05)
    d.mat("iron")
    for y in (0.30, 1.42):
        board(d, (-0.004, y, 0.021), (0.17, y, 0.021), 0.030, 0.004, (0, 1, 0), S(0.20, 0.19, 0.18), 0.001)
        rod(d, (-0.006, y - 0.024, 0.020), (-0.006, y + 0.024, 0.020), 0.0075, None, 10, S(0.22, 0.21, 0.20))
        for x in (0.05, 0.10, 0.15):
            screw(d, (x, y, 0.023), (0, 0, 1), 0.0045, S(0.30, 0.28, 0.26))
    for sz in (-1, 1):
        tube(d, spline([(w - 0.030, 0.86, sz * 0.018), (w - 0.030, 0.87, sz * 0.050), (w - 0.030, 0.93, sz * 0.056), (w - 0.030, 0.99, sz * 0.050), (w - 0.030, 1.00, sz * 0.018)], 14), 0.0062, 8, S(0.22, 0.21, 0.20))
    for q in (d, dg):
        q.move(np.eye(3), (0.006, 0, -0.0215))
    out += [build("uveghaz_ajto", d, 45.0), build("uveghaz_ajto_uveg", dg, 60.0)]
    return out + uveghaz_belso()


def uveghaz_belso():
    g, rnd = Geo(), random.Random(52)
    inner = GW - 0.105
    zb, zf = -GD + 0.105, GD - 0.105
    # a path of old bricks laid flat, two borders edged with boards
    g.mat("clay")
    box(g, (0, -0.012, 0.0), (2 * PATH, 0.030, 2 * GD - 0.10), 0.004, None, S(0.34, 0.29, 0.23))
    row, z = 0, zb + 0.02
    while z < GD - 0.03:
        x = -PATH + 0.01 - (0.115 if row % 2 else 0.0)
        while x < PATH - 0.02:
            a, b = max(x, -PATH + 0.008), min(x + 0.222, PATH - 0.008)
            if b - a > 0.05:
                c = mul(rnd.choice(BRICK), rnd.uniform(0.72, 1.0))
                box(g, ((a + b) / 2, 0.006 + rnd.uniform(-0.003, 0.003), z + 0.050), (b - a - 0.008, 0.034, 0.098), 0.005, rot((0, 0, 1), rnd.uniform(-0.012, 0.012)), lambda l, p, c=c: mix(mul(c, 0.85 + 0.3 * fbm(p, 20, 3)), S(0.27, 0.32, 0.16), 0.5 * smooth(0.1, 0.6, fbm(p, 6, 7))))
            x += 0.230
        z += 0.108
        row += 1
    for s in (-1, 1):
        beam(g.mat("beam"), (s * (PATH + 0.012), 0.075, zb), (s * (PATH + 0.012), 0.075, zf), 0.150, 0.026, (0, 1, 0), s * 3, OLD, 6, 0.003)
    left = lambda x, z: 0.110 + 0.030 * math.exp(-((x + 0.78) / 0.16) ** 2) + 0.012 * fbm((x, 0, z), 5, 4) + 0.007 * fbm((x, 0, z), 17, 6)
    right = lambda x, z: 0.095 + 0.012 * fbm((x, 0, z), 5, 9) + 0.007 * fbm((x, 0, z), 17, 3)
    bed(g, -inner, -PATH - 0.02, zb, zf, left, 26, 74, 3.0)
    bed(g, PATH + 0.02, inner, zb, zf, right, 26, 74, 5.0)
    crumbs(g, rnd, 70, lambda r: (lambda x, z: (x, left(x, z), z))(r.uniform(-inner + 0.04, -PATH - 0.06), r.uniform(zb + 0.05, zf - 0.05)))
    # wires for the tomatoes along the left, a string to each stick
    for y in (0.95, 1.45):
        tube(g.mat("wire"), [(-0.80, y - 0.010 * math.sin(math.pi * (z - zb) / (zf - zb)), z) for z in np.linspace(zb, zf, 14)], 0.0016, 5, S(0.62, 0.62, 0.60))
    marker(g, 1, (-0.535, 0.335, zf - 0.16), ry(0.55) @ rot((1, 0, 0), -0.10), 0.19, 0.27)
    # --- the staging on the right: slats on trestles, two tiers at the back wall
    top = 0.74
    for k in range(5):
        x = 0.585 + k * 0.112
        beam(g.mat("beam"), (x, top - 0.011, zb + 0.02), (x, top - 0.011, 0.95), 0.092, 0.022, (1, 0, 0), k * 2.1, mul(OLD, rnd.uniform(0.92, 1.12)), 6, 0.002)
    for z in (zb + 0.14, -0.23, 0.82):
        for x in (0.60, 1.02):
            beam(g, (x, 0.02, z), (x, top - 0.060, z), 0.050, 0.050, (1, 0, 0), x + z, mul(OLD, 0.9), 2)
        beam(g, (0.55, top - 0.042, z), (1.075, top - 0.042, z), 0.045, 0.040, (0, 1, 0), z * 3, mul(OLD, 0.9), 2)
    beam(g, (0.60, 0.24, zb + 0.10), (0.60, 0.24, 0.86), 0.050, 0.030, (0, 1, 0), 2.2, mul(OLD, 0.9), 5)
    # pots of seedlings in rows, a seed tray, the odd empty pot, a stack of them underneath
    k = 0
    for i, z in enumerate(np.arange(zb + 0.16, 0.90, 0.158)):
        for j, x in enumerate((0.625, 0.775, 0.940)):
            if (i, j) in ((3, 0), (4, 0), (3, 1), (4, 1), (11, 2)):
                continue
            k += 1
            r = rnd.uniform(0.047, 0.058) * (1.12 if j == 2 else 1.0)
            h = r * 1.85
            x_, z_ = x + rnd.uniform(-0.012, 0.012), z + rnd.uniform(-0.012, 0.012)
            flowerpot(g, (x_, top, z_), r, h, mul(S(0.66, 0.36, 0.23), rnd.uniform(0.85, 1.12)), True, float(k))
            seedling(g, (x_, top + h * 0.86, z_), (0, 1, 2, 1, 3)[k % 5] if j == 2 else (0, 1, 2)[k % 3], rnd.uniform(1.0, 1.5), k)
    z0, z1 = zb + 0.16 + 0.158 * 3 - 0.02, zb + 0.16 + 0.158 * 4 + 0.10
    for a, b, w in (((0.575, z0), (0.840, z0), 0), ((0.575, z1), (0.840, z1), 0), ((0.575, z0), (0.575, z1), 1), ((0.840, z0), (0.840, z1), 1)):
        beam(g.mat("beam"), (a[0], top + 0.030, a[1]), (b[0], top + 0.030, b[1]), 0.058, 0.010, (0, 1, 0), a[0] + b[1], mul(OLD, 1.15), 2)
    bed(g, 0.578, 0.837, z0 + 0.003, z1 - 0.003, lambda x, z: top + 0.044 + 0.004 * fbm((x, 0, z), 30, 2), 12, 14, 9.0)
    for i in range(5):
        for j in range(6):
            seedling(g, (0.605 + i * 0.051, top + 0.044, z0 + 0.028 + j * (z1 - z0 - 0.05) / 5), 0, rnd.uniform(0.55, 0.85), i * 7 + j)
    for n, (x, z, a) in enumerate(((0.70, 0.52, 0.0), (0.86, 0.66, 1.0), (0.72, 0.74, 2.0))):          # stacks of pots under the bench
        for q in range(4 - n):
            flowerpot(g, (x + rnd.uniform(-0.004, 0.004), 0.100 + q * 0.030, z), 0.062, 0.105, mul(S(0.62, 0.34, 0.22), rnd.uniform(0.8, 1.05)), False, q + n * 5.0)
    # a sack of compost slumped under it, a hand sprayer, a ball of string
    blob(g.mat("burlap"), (0.80, 0.24, -0.62), (0.20, 0.17, 0.26), lambda p, d: mul(S(0.60, 0.50, 0.34), 0.75 + 0.35 * fbm(p, 9, 2) + 0.12 * math.sin(p[1] * 60)), ry(0.3), 28, 16, 0.14, 1.6, 5)
    tube(g.mat("canvas"), [(0.80 + 0.075 * math.cos(t), 0.405 + 0.010 * math.sin(2 * t), -0.66 + 0.075 * math.sin(t)) for t in np.linspace(0, TAU, 22, endpoint=False)], 0.008, 7, S(0.70, 0.56, 0.36), closed=True)
    blob(g.mat("canvas"), (0.625, top + 0.030, 0.66), (0.032, 0.030, 0.032), lambda p, d: mul(S(0.68, 0.52, 0.30), 0.85 + 0.25 * math.sin(d[1] * 40 + d[0] * 17)), seg=18, rings=12, rough=0.02)
    c = np.array([0.93, top, 0.86])
    g.mat("steel")
    lathe(g, [(0.0, 0.002), (0.040, 0.0), (0.042, 0.004), (0.042, 0.105), (0.034, 0.128), (0.014, 0.142), (0.014, 0.156), (0.0, 0.158)], 24, BRASS, c, close=False)
    tube(g, [c + (0, 0.156, 0), c + (0, 0.180, 0), c + (-0.022, 0.186, 0), c + (-0.060, 0.186, 0)], 0.0055, 8, BRASS)
    rod(g.mat("wood"), c + (0.0, 0.180, 0), c + (0.052, 0.198, 0), 0.0075, 0.0095, 10, S(0.42, 0.13, 0.09))
    # --- a sunflower and basil at the back wall, strings of drying onions from the ridge
    flowerpot(g, (-0.10, 0.022, zb + 0.13), 0.090, 0.160, S(0.64, 0.35, 0.23), True, 3.0)
    sunflower(g, np.array([-0.10, 0.160, zb + 0.13]), 1.15)
    flowerpot(g, (0.20, 0.022, zb + 0.12), 0.070, 0.125, S(0.70, 0.66, 0.56), True, 8.0)
    for i in range(26):
        a, q = rnd.uniform(0, TAU), rnd.uniform(0.0, 0.05)
        p = np.array([0.20 + math.cos(a) * q, 0.130, zb + 0.12 + math.sin(a) * q])
        h = rnd.uniform(0.05, 0.13)
        e = p + (math.cos(a) * 0.03, h, math.sin(a) * 0.03)
        stem(g, [p, e], 0.0014, S(0.40, 0.52, 0.22), 4, 3)
        for s_ in (0, 1, 2):
            b = a + s_ * 2.1
            blade(g, e, (math.cos(b), 0.3, math.sin(b)), 0.036, 0.024, mul(S(0.28, 0.50, 0.14), rnd.uniform(0.85, 1.2)), n=4, m=2, curl=0.6, cup=0.3)
    # the bulb on its flex
    tube(g.mat("rubber"), [(0, RIDGE - 0.06, 0.15), (0.004, RIDGE - 0.16, 0.152), (0, RIDGE - 0.27, 0.15)], 0.0035, 6, S(0.12, 0.11, 0.10))
    turned(g.mat("black"), (0, RIDGE - 0.26, 0.15), (0, RIDGE - 0.325, 0.15), [(0, 0.010), (0.2, 0.019), (0.9, 0.021), (1, 0.017)], 14, S(0.10, 0.10, 0.10))
    f = Geo().mat("izzo")
    lathe(f, [(0.0, -0.040), (0.018, -0.034), (0.030, -0.010), (0.022, 0.018), (0.013, 0.036), (0.0, 0.040)], 16, (1, 1, 1), (0, RIDGE - 0.360, 0.15), close=False)
    out = [build("uveghaz_belso", g, 45.0), build("uveghaz_izzo", f, 60.0)]
    for n, s, h in (("paradicsom_a", 2, 1.42), ("paradicsom_b", 5, 1.55)):
        q = Geo()
        tomato_plant(q, h, s, sway=0.12)
        out.append(build(n, q, 55.0))
    return out


def telek():
    """Where the greenhouse will stand: the ground raked, pegs and string, the first bricks."""
    g, rnd = Geo(), random.Random(23)
    P = [(-1.24, 1.54), (1.24, 1.54), (1.24, -1.54), (-1.24, -1.54)]
    top = 0.235
    for i, (x, z) in enumerate(P):
        d = np.array([rnd.uniform(-0.03, 0.03), 1.0, rnd.uniform(-0.03, 0.03)])
        turned(g.mat("beam"), np.array([x, 0, z]) - d * 0.12, np.array([x, 0, z]) + d * 0.29, [(0, 0.003), (0.22, 0.017), (0.96, 0.018), (1, 0.013)], 9, lambda t, k, p: mul(S(0.60, 0.48, 0.33), 1 + 0.2 * fbm(p, 20, 4)))
        tube(g.mat("canvas"), [(x + 0.0195 * math.cos(b), top + 0.0022 * b, z + 0.0195 * math.sin(b)) for b in np.linspace(0, 3 * TAU, 34)], 0.0024, 5, S(0.86, 0.82, 0.70), caps="flat")
    for i in range(4):
        a, b = np.array([P[i][0], top + 0.02, P[i][1]]), np.array([P[(i + 1) % 4][0], top + 0.02, P[(i + 1) % 4][1]])
        tube(g, [a + (b - a) * t - (0, 0.030 * math.sin(math.pi * t), 0) for t in np.linspace(0, 1, 13)], 0.0024, 5, S(0.86, 0.82, 0.70), caps="flat")
    # bricks that came already, a spade left standing
    n = 0
    for lay, row in enumerate(((0, 1, 2, 3), (0, 1, 2), (0.6,))):
        for q in row:
            for s in (0, 1):
                if (lay, s) == (2, 1):
                    continue
                c = mul(rnd.choice(BRICK), rnd.uniform(0.85, 1.1))
                turn = 0.35 + (math.pi / 2 if lay % 2 else 0) + rnd.uniform(-0.05, 0.05)
                o = ry(0.35) @ np.array([(q - 1.5) * 0.125, 0, (s - 0.5) * 0.245] if lay % 2 == 0 else [(s - 0.5) * 0.245, 0, (q - 1.0) * 0.130])
                box(g.mat("clay"), np.array([0.62, 0.033 + lay * 0.067, -0.98]) + o, (0.115, 0.064, 0.235), 0.005, ry(turn), lambda l, p, c=c: mul(c, 0.85 + 0.3 * fbm(p, 20, 3)))
                n += 1
    placed(g, spade, (-0.62, 0.95, 0.55), rot((0, 0, 1), 0.10) @ rot((1, 0, 0), -0.12) @ ry(0.5), 1.0)
    for i, (x, z) in enumerate(((-0.52, 0.58), (-0.66, 0.44), (-0.72, 0.66))):
        blob(g.mat("fold"), (x, 0.015, z), (0.085, 0.045, 0.070), lambda p, d: earth(p, 4.0), ry(i), 14, 8, 0.28, seed=i)
    crumbs(g, rnd, 40, lambda r: (r.uniform(-1.1, 1.1), 0.002, r.uniform(-1.4, 1.4)))
    marker(g, 1, (0.0, 0.36, 1.50), rot((1, 0, 0), -0.10), 0.24, 0.40)
    return [build("telek", g, 45.0)]


def sunflower(g, at, h):
    rnd = random.Random(4)
    P = stem(g, [at, at + (0.02, h * 0.5, 0.01), at + (0.0, h * 0.94, 0.03), at + (0.0, h, 0.10)], [0.0095, 0.0070, 0.0055], S(0.40, 0.52, 0.22), 8, 30)
    for i in range(8):
        t = 0.14 + 0.72 * i / 7
        c = P[int(t * 29)]
        a = i * 2.3
        d = np.array([math.cos(a), 0.45, math.sin(a)])
        q = c + unit(d) * 0.075
        stem(g, [c, (c + q) / 2 + (0, 0.008, 0), q], 0.0028, S(0.42, 0.54, 0.24), 5, 5)
        L = 0.20 * (1 - 0.35 * t)
        blade(g, q, unit((math.cos(a), 0.10, math.sin(a))), L, L * 0.80, mul(S(0.27, 0.45, 0.15), rnd.uniform(0.85, 1.15)), n=8, m=6, curl=1.0, cup=0.12, teeth=0.06, teeth_n=7, shape=lambda t: math.sin(math.pi * min(1, 0.10 + t * 0.90)) ** 0.6 * (1.15 - 0.75 * t), sway=0.1)
    d = unit(np.array([0.05, 0.10, 1.0]))
    c = P[-1] + d * 0.012
    s = unit(np.cross((0, 1, 0), d))
    u = np.cross(d, s)
    M = np.stack([s, d, -u], axis=1)
    for i in range(110):                                                 # the seeds in their spirals
        r, a = 0.052 * math.sqrt((i + 0.5) / 110), i * 2.39996
        p = c + s * math.cos(a) * r + u * math.sin(a) * r + d * (0.012 - 2.4 * r * r)
        blob(g.mat("wood"), p, (0.0040, 0.0050, 0.0034), mix(S(0.56, 0.36, 0.10), S(0.24, 0.14, 0.07), smooth(0.050, 0.022, r) if r > 0.022 else 0.75), M, 6, 4, 0.0)
    lathe(g.mat("wood"), [(0.0, 0.010), (0.030, 0.008), (0.052, 0.001), (0.054, -0.008), (0.030, -0.018), (0.0, -0.020)], 22, S(0.26, 0.30, 0.12), c, M, close=False)
    for w, (n, L, e) in enumerate(((21, 0.075, 0.06), (19, 0.066, 0.22))):
        for i in range(n):
            a = TAU * (i + 0.5 * w) / n + rnd.uniform(-0.05, 0.05)
            o = s * math.cos(a) + u * math.sin(a)
            blade(g, c + o * 0.047 + d * 0.001 * w, unit(o + d * e), L * rnd.uniform(0.88, 1.1), 0.021, mul(S(0.95, 0.72, 0.07), rnd.uniform(0.88, 1.08)), up=d, n=5, m=2, curl=rnd.uniform(-0.2, 0.4), cup=0.25, foot=S(0.86, 0.50, 0.05), shape=lambda t: 0.45 + 0.55 * math.sin(math.pi * min(1, 0.1 + t * 0.8)) - 0.45 * smooth(0.75, 1, t))


ALL = [agyas, hordo, komposzt, uveghaz, telek]


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    done = []
    for fn in ALL:
        if not ONLY or fn.__name__ in ONLY:
            done += fn()
    for o in done:
        if o.name.endswith(("_uveg", "_izzo")):
            continue
        d = {"uveghaz": 0.30, "agyas": 0.16, "komposzt": 0.20, "hordo": 0.20, "hordo_cso": 0.2, "uveghaz_ajto": 0.12}.get(o.name, 0.12)
        bake_ao([o], 0.85, 20, d, 0.14)
    for o in done:
        print("part %-18s %6d tris  %s" % (o.name, tris(o), [m.name for m in o.data.materials]))
    export(OUT, done)
    print("exported", OUT)


if __name__ == "__main__":
    main()
