"""Csigaszedő: what stands about in the fields, the marsh and the wood, modelled in Blender and
exported to one GLB.

  blender -b --factory-startup --python tools/blender/mezo.py -- assets/props/mezo.glb [part ...]

  gemeskut          the sweep well with its trough (the well at the origin, the forked post at -x)
  boglya            a haystack round its pole
  kaptar_a/b/c      beehives
  magasles          the hunter's high seat, its ladder towards +z
  pallo_a/b/c       two metres of the boardwalk along z, its planks' top at y = 0; pallo_cov its posts
  pallo_vege        a broken end
  ladik             the reed cutter's boat, floating at y = 0;  nadkup  cut reed stacked to dry
  gem, gem_repul, gem_szarny   the grey heron standing, in flight, and one wing (its root at the origin,
                    reaching towards +x);  beka  a frog
  madarijeszto      the scarecrow;  karam  a split-rail fence, 2.5 m along x
  vadkerites        2.5 m of game fence along x, post at the start; vadoszlop  the post alone (the game
                    draws the netting itself); vadkapu  one leaf of its gate
  villanykaro       a stake of the electric fence, its insulators towards +z; villanydoboz  the battery
                    and the ticking box; tabla_villany  the little sign on the wire
  nevtabla          the white name board at the end of a village, blank
  rakas             felled logs;  utjelzo  the signpost, utjelzo_nyil  one arm pointing to +x
  megallo           the bus stop;  leshely  the bird hide at the end of the boardwalk
  kilato            the lookout tower on the vineyard hill, the ladder at +z

Materials are named as in scripts/gear.gd; metres, y up.
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy  # noqa: E402
import numpy as np  # noqa: E402
import shed  # noqa: E402
from epulet import LARCH, MOSS, TIN, Plane, rect  # noqa: E402
from plants import blob  # noqa: E402
from shapes import S, TAU, Geo, bake_ao, board, box, build, export, fbm, lathe, loft, mix, mul, rod, rot, smooth, spline, tris, tube, unit, worn  # noqa: E402

ARGS = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
OUT = ARGS[0] if ARGS else "mezo.glb"
ONLY = ARGS[1:]

GREY = S(0.40, 0.365, 0.315)            # wood that has stood in the rain for years
DARK = S(0.27, 0.235, 0.195)
PEEL = S(0.55, 0.455, 0.335)            # a debarked pole
HAY = S(0.66, 0.56, 0.31)
IRON = S(0.22, 0.17, 0.14)


def beam(g, a, b, w, t, side, seed, base=GREY, n=2, warp=0.0):
    shed.beam(g.mat("beam"), a, b, w, t, side, seed, base, n, warp)


def pole(g, pts, r0, r1, col=PEEL, seed=0.0, seg=9, mat="beam", caps="flat"):
    P = spline(pts, max(4, 3 * len(pts)))
    n = len(P)
    tube(g.mat(mat), P, [r0 + (r1 - r0) * i / (n - 1) for i in range(n)], seg,
         lambda i, k, p: mix(mul(col, 0.88 + 0.24 * fbm((p[0] * 9, p[1] * 1.5, p[2] * 9), 1.6, seed)), MOSS, 0.35 * smooth(0.35, 0.0, p[1]) * smooth(-0.1, 0.4, fbm(p, 4, seed + 2))), caps=caps)
    return P


def straws(g, rnd, n, place, L=(0.16, 0.34), w=0.0045, col=HAY, mat="szalma"):
    """Loose stalks: place(rnd) -> (point, direction, the way it looks)."""
    g.mat(mat)
    for i in range(n):
        p, d, out = place(rnd)
        p, d, out = np.asarray(p, float), unit(np.asarray(d, float)), unit(np.asarray(out, float))
        l = rnd.uniform(*L)
        s = unit(np.cross(d, out)) * w * rnd.uniform(0.7, 1.4)
        c = mul(col, rnd.uniform(0.70, 1.30))
        bend = out * l * rnd.uniform(-0.05, 0.22)
        m = p + d * l * 0.55 + bend * 0.4
        e = p + d * l + bend
        u = rnd.uniform(0, 1)
        for k in (1, -1):
            s0 = len(g.f)
            q = [g.vert(x + out * 0.0004 * k, c) for x in (p - s, p + s, m + s * 0.8, e, m - s * 0.8)]
            g.face(q, [(u, 0), (u + 0.01, 0), (u + 0.01, l * 0.55), (u + 0.005, l), (u, l * 0.55)])
            g.turn(s0, out * k)


# ------------------------------------------------------------------ the meadow

def gemeskut():
    g = Geo()
    rnd = np.random.default_rng(3)
    # the curb: logs laid crosswise
    for i in range(5):
        y = 0.02 + i * 0.145
        for s in (-1, 1):
            if i % 2:
                pole(g, [(-0.66, y, s * 0.50), (0.0, y + 0.004, s * 0.50), (0.66, y, s * 0.50)], 0.075, 0.068, GREY, i + s, 10)
            else:
                pole(g, [(s * 0.50, y, -0.66), (s * 0.50, y + 0.004, 0.0), (s * 0.50, y, 0.66)], 0.075, 0.068, GREY, i + s + 0.5, 10)
    s0 = len(g.f)
    g.mat("black").face([g.vert((x, 0.05, z), S(0.008, 0.010, 0.010)) for x, z in rect(-0.45, -0.45, 0.45, 0.45)])
    g.turn(s0, (0, 1, 0))
    # flat stones trodden in round it
    for i in range(16):
        a = i * 0.41 + rnd.uniform(-0.1, 0.1)
        r = 0.98 + 0.22 * rnd.random()
        blob(g.mat("ko"), (math.cos(a) * r, -0.01, math.sin(a) * r), (0.17 * rnd.uniform(0.7, 1.2), 0.045, 0.14 * rnd.uniform(0.7, 1.2)), mul(S(0.58, 0.55, 0.49), rnd.uniform(0.8, 1.1)), rot((0, 1, 0), rnd.uniform(0, 3)), 9, 5, 0.2, seed=i)
    # the forked post
    F = np.array([-2.75, 0, 0])
    trunk = [F + (0.03, -0.3, 0), F + (0.0, 0.8, 0.02), F + (-0.03, 1.75, 0.0), F + (0.0, 2.35, 0.0)]
    pole(g, trunk, 0.135, 0.105, GREY, 5, 12)
    for s in (-1, 1):
        pole(g, [F + (0, 2.20, s * 0.02), F + (0.01, 2.62, s * 0.13), F + (0, 3.18, s * 0.19)], 0.088, 0.052, GREY, 6 + s, 10)
    axle = F + (0, 2.92, 0)
    rod(g.mat("iron"), axle + (0, 0, -0.24), axle + (0, 0, 0.24), 0.018, None, 10, IRON)
    # the sweep, lifted at the well's end, weighed down by a stump and stones at the other
    tip = np.array([0.02, 4.72, 0])
    d = unit(tip - axle)
    tail = axle - d * 3.05
    pole(g, [tail, axle - d * 1.2 + (0, -0.02, 0), axle, axle + d * 1.6 + (0, 0.02, 0), tip], 0.098, 0.036, GREY, 8, 11)
    M = np.stack([d, np.cross((0, 0, 1), d), np.array([0, 0, 1.0])], axis=1)
    for k, (o, r) in enumerate((((0.18, -0.02), 0.20), ((0.60, 0.0), 0.17))):
        blob(g.mat("ko"), tail + d * o[0] + (0, -0.20, 0), (0.22, 0.16, 0.19), S(0.55, 0.53, 0.48), M, 12, 8, 0.25, seed=k + 4)
        for q in (-0.07, 0.07):
            tube(g.mat("wire"), [tail + d * (o[0] + q) + (0, 0.10 * math.cos(a) - 0.09 - 0.17 * (1 - math.cos(a)) * 0.5, 0.17 * math.sin(a)) for a in np.linspace(0, TAU, 18, endpoint=False)], 0.006, 5, S(0.30, 0.22, 0.17), closed=True)
    # the rod down to the bucket, on a chain link
    hook = np.array([0.02, 1.30, 0.0])
    tube(g.mat("iron"), [tip + (0, 0.03, 0), tip + (0.02, -0.06, 0), tip + (0, -0.14, 0)], 0.009, 6, IRON, caps="flat")
    pole(g, [tip + (0, -0.12, 0), (tip + hook) / 2 + (0.02, 0, 0.01), hook], 0.019, 0.022, PEEL, 9, 7)
    c = lambda t, k, p: worn(mul(S(0.40, 0.33, 0.25), 0.8 + 0.25 * (0.5 + 0.5 * math.sin(t * 13))), 0.2)
    lathe(g.mat("wood"), [(0.0, 0.76), (0.118, 0.76), (0.122, 0.765), (0.148, 1.02), (0.145, 1.025), (0.130, 1.02), (0.108, 0.78), (0.0, 0.775)], 26, c, (hook[0], 0, 0), close=False)
    for y, r in ((0.80, 0.127), (0.97, 0.147)):
        lathe(g.mat("iron"), [(r, y - 0.012), (r + 0.004, y - 0.012), (r + 0.004, y + 0.012), (r, y + 0.012)], 26, IRON, (hook[0], 0, 0))
    tube(g, [(hook[0] + math.cos(a) * 0.146, 1.0 + math.sin(a) * 0.29, 0) for a in np.linspace(0, math.pi, 16)], 0.007, 6, IRON, caps="flat")
    # the trough: a log hollowed out, full of rain
    X0, X1, Z, Y = -1.05, 1.25, 1.35, 0.50
    n = 14
    rows = []
    sec = [(-0.215, 0.10), (-0.20, -0.10), (-0.10, -0.205), (0.10, -0.205), (0.20, -0.10), (0.215, 0.10), (0.165, 0.10), (0.145, -0.05), (0.07, -0.115), (-0.07, -0.115), (-0.145, -0.05), (-0.165, 0.10)]
    loops = []
    for i in range(n + 1):
        x = X0 + (X1 - X0) * i / n
        w = 1 + 0.05 * math.sin(i * 1.3)
        loops.append([(x, Y + b * w, Z + a * w) for a, b in sec])
    s0 = len(g.f)
    loft(g.mat("beam"), loops, lambda p, i, k: mix(mul(GREY, 0.85 + 0.25 * fbm((p[0], p[1] * 9, p[2] * 9), 1.4, 2)), MOSS, 0.45 * smooth(0.0, 0.5, fbm(p, 3, 4)) + 0.35 * (k in (7, 8, 9, 10))), caps=(True, True))
    for x in (X0 + 0.05, X1 - 0.05):
        box(g.mat("beam"), (x, Y - 0.01, Z), (0.07, 0.21, 0.30), 0.01, None, GREY)
    for x in (X0 + 0.35, X1 - 0.35):
        for s in (-1, 1):
            pole(g, [(x, -0.12, Z + s * 0.24), (x, Y - 0.05, Z + s * 0.10)], 0.045, 0.042, GREY, x + s, 8)
    s0 = len(g.f)
    g.mat("jar").face([g.vert((x, Y + 0.045, z), (0.05, 0.075, 0.06, 0.80)) for x, z in rect(X0 + 0.09, Z - 0.155, X1 - 0.09, Z + 0.155)], rect(0, 0, 2, 0.3))
    g.turn(s0, (0, 1, 0))
    return [build("gemeskut", g, 50.0)]


def boglya():
    g = Geo()
    rnd = np.random.default_rng(8)
    prof = [(1.02, -0.06), (1.20, 0.10), (1.30, 0.38), (1.30, 0.70), (1.20, 1.05), (1.02, 1.38), (0.76, 1.72), (0.46, 2.02), (0.20, 2.24), (0.05, 2.36)]
    P = np.array(spline([(r, y, 0) for r, y in prof], 26))
    seg = 44

    def at(t, k, out=0.0):
        r, y = np.interp(k, range(26), P[:, 0]), np.interp(k, range(26), P[:, 1])
        q = r * (1 + 0.05 * fbm((math.cos(t) * 1.4, y * 1.1, math.sin(t) * 1.4), 1.0, 3) + 0.035 * fbm((math.cos(t) * 4, y * 1.6, math.sin(t) * 4), 1.0, 5)) + out
        return np.array([math.cos(t) * q * 1.05, y + 0.02 * fbm((t, y, 0), 2, 1), math.sin(t) * q])
    rows = []
    tone = lambda p: mix(mul(HAY, 0.80 + 0.34 * fbm(p, 1.5, 6)), S(0.38, 0.33, 0.24), 0.65 * smooth(0.30, 0.0, p[1]) + 0.25 * smooth(0.1, 0.5, fbm(p, 1.1, 9)))
    g.mat("szalma")
    for k in range(26):
        rows.append([g.vert(at(TAU * j / seg, k), tone(at(TAU * j / seg, k))) for j in range(seg)])
    s = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(P, axis=0), axis=1))])
    s0 = len(g.f)
    for k in range(25):
        for j in range(seg):
            q = (j + 1) % seg
            g.face((rows[k][j], rows[k][q], rows[k + 1][q], rows[k + 1][j]), [(TAU * (j + a) / seg * 1.1, s[k + b]) for a, b in ((0, 0), (1, 0), (1, 1), (0, 1))])
    g.turn(s0, lambda m: m - np.array([0, m[1] * 0.7, 0]))

    def lie(r):
        t, k = r.uniform(0, TAU), r.uniform(0.5, 24.5)
        p, up = at(t, k, 0.004), at(t, max(0, k - 1.0), 0.004)
        side = np.array([-math.sin(t), 0, math.cos(t)])
        down = unit(up - p) if k > 1 else np.array([0, -1.0, 0])
        out = unit(np.cross(side, down))
        out = out if out @ np.array([math.cos(t), 0.2, math.sin(t)]) > 0 else -out
        return p, down + side * r.normal(0, 0.45) + out * r.uniform(-0.02, 0.30), out
    # wisps combed down over one another: these make its shaggy outline, also from a long way off
    s0 = len(g.f)
    for i in range(430):
        t, k = rnd.uniform(0, TAU), 24.3 * (1 - rnd.random() ** 1.25)
        p = at(t, k, 0.006)
        side = np.array([-math.sin(t), 0, math.cos(t)])
        down = unit(at(t, max(0, k - 1.0), 0.006) - p) if k > 1 else np.array([0, -1.0, 0])
        out = unit(np.cross(side, down))
        out = out if out @ np.array([math.cos(t), 0.2, math.sin(t)]) > 0 else -out
        way = unit(down + side * rnd.normal(0, 0.28))
        L, w = rnd.uniform(0.20, 0.44), rnd.uniform(0.035, 0.075)
        c = mul(tone(p), rnd.uniform(0.74, 1.22))
        lift = rnd.uniform(0.020, 0.075)
        v = [g.vert(p - side * w * 0.5 - out * 0.012, mul(c, 0.7)), g.vert(p + out * 0.020 - way * 0.03, c), g.vert(p + side * w * 0.5 - out * 0.012, mul(c, 0.7)),
             g.vert(p + way * L * 0.6 - side * w * 0.42 + out * lift * 0.35, mul(c, 0.85)), g.vert(p + way * L * 0.6 + out * (0.022 + lift * 0.6), mul(c, 1.08)), g.vert(p + way * L * 0.6 + side * w * 0.42 + out * lift * 0.35, mul(c, 0.85)),
             g.vert(p + way * L + out * lift, mul(c, 1.15))]
        q = rnd.random()
        for f, uv in (((0, 1, 4, 3), ((q, 0), (q + 0.05, 0), (q + 0.05, 0.6), (q, 0.6))), ((1, 2, 5, 4), ((q + 0.05, 0), (q + 0.1, 0), (q + 0.1, 0.6), (q + 0.05, 0.6))),
                      ((3, 4, 6), ((q, 0.6), (q + 0.05, 0.6), (q + 0.05, 1))), ((4, 5, 6), ((q + 0.05, 0.6), (q + 0.1, 0.6), (q + 0.05, 1)))):
            g.face([v[j] for j in f], uv)
    g.turn(s0, lambda m: m - np.array([0, m[1] * 0.7, 0]))
    straws(g, rnd, 1500, lie, (0.14, 0.34), 0.0050)
    # what has slid to its foot
    straws(g, rnd, 260, lambda r: ((lambda t, q: ((math.cos(t) * q, 0.012 + 0.03 * r.random(), math.sin(t) * q), (r.normal(), 0.02, r.normal()), (0, 1, 0)))(r.uniform(0, TAU), 1.12 + 0.45 * r.random() ** 2)), (0.12, 0.30), 0.0050, mul(HAY, 0.85))
    pole(g, [(0.02, 2.1, 0), (0.03, 2.6, 0.01), (0.02, 2.95, 0.0)], 0.032, 0.022, GREY, 2, 8)
    # two branches tied over it so that the wind leaves it be
    for a in (0.5, 2.2):
        for sgn in (-1, 1):
            t = a + (math.pi if sgn > 0 else 0)
            pole(g, [at(t, 21.5, 0.05), at(t, 17, 0.035), at(t, 12, 0.03), at(t + 0.05, 8.5, 0.035)], 0.018, 0.013, S(0.30, 0.24, 0.17), a + sgn, 6)
    return [build("boglya", g, 60.0)]


def kaptar():
    out = []
    for name, tone, k in (("a", S(0.80, 0.66, 0.26), 0), ("b", S(0.30, 0.46, 0.56), 1), ("c", S(0.46, 0.55, 0.34), 2)):
        g = Geo()
        c = lambda l, p, tone=tone, k=k: worn(mul(tone, 0.92 + 0.14 * fbm(p, 5, k)), 0.30 + 0.25 * smooth(0.25, 0.6, fbm(p, 5, k + 5)))
        n = (2, 3, 2)[k]
        for x in (-0.17, 0.17):
            for z in (-0.15, 0.15):
                beam(g, (x, -0.1, z), (x, 0.23, z), 0.05, 0.05, (1, 0, 0), k + x)
        box(g.mat("fal"), (0, 0.25, 0.03), (0.46, 0.035, 0.50), 0.005, None, c)
        y = 0.27
        for i in range(n):
            h = 0.235 if i == 0 else 0.20
            d = 0.004 * math.sin(i * 5 + k)
            box(g.mat("fal"), (d, y + h / 2, d), (0.43, h - 0.004, 0.41), 0.006, None, c)
            for s in (-1, 1):
                box(g.mat("fal"), (s * 0.222, y + h * 0.66, 0), (0.022, 0.024, 0.16), 0.004, None, lambda l, p: mul(c(l, p), 0.9))
            y += h
        # the bees' door, the board they land on
        box(g.mat("black"), (0, 0.285, 0.207), (0.20, 0.018, 0.004), 0.001, None, S(0.02, 0.016, 0.012))
        board(g.mat("wood"), (-0.13, 0.268, 0.25), (0.13, 0.268, 0.25), 0.10, 0.012, unit((0, -0.25, 1)), mul(LARCH, 0.9), 0.002)
        box(g.mat("lemez"), (0, y + 0.012, 0.0), (0.50, 0.026, 0.48), 0.004, None, lambda l, p: worn(mul(TIN, 0.95 + 0.1 * fbm(p, 5)), 0.35))
        blob(g.mat("ko"), (0.05, y + 0.06, -0.03), (0.11, 0.045, 0.075), S(0.55, 0.53, 0.47), rot((0, 1, 0), k * 1.1), 11, 7, 0.22, seed=k)
        out.append(build("kaptar_" + name, g, 45.0))
    return out


def madarijeszto():
    """It wears what the pickers wear: a raincoat, a bucket for a hat."""
    g = Geo()
    pole(g, [(0, -0.3, 0), (0.01, 0.8, 0.0), (0, 1.62, 0.01)], 0.030, 0.026, GREY, 1, 9)
    pole(g, [(-0.66, 1.17, 0.03), (0, 1.20, 0.035), (0.66, 1.15, 0.03)], 0.021, 0.019, GREY, 2, 8)
    rnd = np.random.default_rng(4)
    yellow = S(0.76, 0.57, 0.12)
    # the coat, open at the front, its hem torn
    seg, m = 30, 14
    for side in (1, -1):
        rows = []
        for j in range(m + 1):
            k = j / m
            y = 1.30 - 0.86 * k
            rx, rz = (0.155 + 0.20 * k ** 0.8) * (0.80 if j == 0 else 1), 0.105 + 0.155 * k ** 0.8
            row = []
            for i in range(seg + 1):
                t = -math.pi / 2 + 0.16 + 0.12 * k + (TAU - 0.32 - 0.24 * k) * i / seg
                fold = 1 + (0.02 + 0.10 * k) * math.sin(t * 7 + 1.0) * (0.4 + 0.6 * k)
                tear = -0.07 * k * max(0, fbm((t * 2.2, 0, 1), 1.6, 2)) if j == m else 0
                p = np.array([math.cos(t) * rx * fold, y + tear, -math.sin(t) * rz * fold - 0.01])
                p = p * (1 - 0.012 * (side < 0), 1, 1 - 0.012 * (side < 0))
                c = mix(mul(yellow, 0.86 + 0.22 * fbm(p, 4, 1)), S(0.40, 0.34, 0.24), 0.55 * smooth(0.75, 0.40, y) * smooth(-0.2, 0.4, fbm(p, 5, 3)))
                row.append(g.mat("canvas").vert(p, mul(c, 0.5 if side < 0 else 1)))
            rows.append(row)
        s0 = len(g.f)
        for j in range(m):
            for i in range(seg):
                g.face((rows[j][i], rows[j][i + 1], rows[j + 1][i + 1], rows[j + 1][i]), [((i + a) * 0.06, (j + b) * 0.07) for a, b in ((0, 0), (1, 0), (1, 1), (0, 1))])
        g.turn(s0, lambda q, side=side: (q - np.array([0, q[1], 0])) * side)
    for s in (-1, 1):                      # the sleeves, straw sticking out of them
        L = [np.array([s * x, y, 0.03]) for x, y in ((0.10, 1.215), (0.24, 1.19), (0.40, 1.165), (0.54, 1.13))]
        tube(g.mat("canvas"), L, [0.085, 0.078, 0.080, 0.088], 14, lambda i, k, p: mul(yellow, 0.82 + 0.25 * fbm(p, 6, 4)), caps="flat")
        tube(g.mat("wire"), [L[3] * 0.94 + L[2] * 0.06 + np.array([0, math.cos(a) * 0.086, math.sin(a) * 0.086]) for a in np.linspace(0, TAU, 14, endpoint=False)], 0.005, 5, S(0.5, 0.42, 0.30), closed=True)
        straws(g, rnd, 60, lambda r, s=s, L=L: (L[3] + r.normal(0, 0.03, 3), (s * 1.0, r.normal(-0.2, 0.3), r.normal(0, 0.35)), r.normal(0, 1, 3)), (0.10, 0.22), 0.0042)
    straws(g, rnd, 70, lambda r: ((r.normal(0, 0.05), 1.30, r.normal(0, 0.04)), (r.normal(0, 0.8), r.normal(0.1, 0.5), r.normal(0, 0.8)), r.normal(0, 1, 3)), (0.08, 0.16), 0.0042)
    # a sack for a head, stuffed; a stitched smile
    blob(g.mat("canvas"), (0, 1.52, 0.01), (0.125, 0.150, 0.120), lambda p, d: mul(S(0.88, 0.82, 0.67), 0.86 + 0.2 * fbm(p, 6, 2) - 0.10 * smooth(0.4, 1.0, abs(math.sin(p[0] * 60 + 1))) * smooth(1.46, 1.40, p[1])), None, 22, 14, 0.07, seed=3)
    tube(g.mat("wire"), [(math.cos(a) * 0.066, 1.385 + 0.006 * math.sin(a * 3), math.sin(a) * 0.066) for a in np.linspace(0, TAU, 20, endpoint=False)], 0.008, 6, S(0.52, 0.42, 0.28), closed=True)
    for s in (-1, 1):
        lathe(g.mat("plastic"), [(0.0, 0.006), (0.017, 0.005), (0.019, 0.0), (0.0, 0.0)], 14, S(0.12, 0.10, 0.12) if s < 0 else S(0.20, 0.30, 0.42), (s * 0.045, 1.545, 0.119), rot((1, 0, 0), math.pi / 2), close=False)
    smile = [(0.066 * math.sin(a), 1.500 - 0.050 * math.cos(a), 0.126 - 0.010 * abs(math.sin(a))) for a in np.linspace(-1.1, 1.1, 14)]
    tube(g.mat("wire"), smile, 0.0030, 5, S(0.20, 0.10, 0.08), caps="flat")
    for q in smile[1:-1:2]:
        tube(g, [(q[0], q[1] - 0.012, q[2] + 0.001), (q[0], q[1] + 0.012, q[2] + 0.001)], 0.0024, 4, S(0.20, 0.10, 0.08), caps="flat")
    # an enamel bucket, handle under the chin
    M = rot((0, 0, 1), math.pi) @ rot((1, 0, 0), 0.12)
    prof = [(0.0, 0.0), (0.108, 0.0), (0.114, 0.006), (0.146, 0.205), (0.153, 0.210), (0.150, 0.216), (0.140, 0.205), (0.106, 0.012), (0.0, 0.010)]
    lathe(g.mat("painted_steel"), prof, 28, lambda t, k, p: worn(mul(S(0.52, 0.16, 0.11), 0.9 + 0.15 * fbm(p, 9)), 0.22), (0.0, 1.795, 0.0), M, close=False)
    tube(g.mat("iron"), [(math.cos(a) * 0.150, 1.60 - math.sin(a) * 0.215, 0.045 + 0.02 * math.sin(a)) for a in np.linspace(0.0, math.pi, 20)], 0.0038, 5, IRON, caps="flat")
    return [build("madarijeszto", g, 55.0)]


def karam():
    g = Geo()
    pole(g, [(0, -0.35, 0), (0.01, 0.5, 0), (0, 1.12, 0)], 0.072, 0.062, GREY, 3, 10)
    for y, z, s in ((0.42, 0.075, 1.0), (0.88, 0.070, 2.0)):
        for a, b, d in ((-0.05, 1.30, 0.0), (1.20, 2.55, 0.02)):
            pole(g, [(a, y + 0.01 * s, z + d), ((a + b) / 2, y - 0.012, z + d + 0.006), (b, y + 0.006 * s, z + d)], 0.046, 0.040, GREY, y * 9 + a, 7)
    pole(g, [(1.25, -0.35, 0.0), (1.25, 1.02, 0.0)], 0.055, 0.050, GREY, 9, 9)
    for x in (0.0, 1.25):
        for y in (0.42, 0.88):
            rod(g.mat("iron"), (x, y, 0.10), (x, y, 0.128), 0.008, None, 6, IRON)
    return [build("karam", g, 50.0)]


# ------------------------------------------------------------------ the marsh

def pallo():
    out = []
    for v, name in enumerate("abc"):
        g = Geo()
        rnd = np.random.default_rng(20 + v)
        for x in (-0.40, 0.40):
            beam(g, (x, -0.085, -1.02), (x, -0.085, 1.02), 0.10, 0.085, (0, 1, 0), v + x, mul(DARK, 0.9), 2)
        n = 14
        for i in range(n):
            z = -1.0 + (i + 0.5) * 2.0 / n
            w = 2.0 / n - 0.012
            a = rnd.normal(0, 0.018)
            j = rnd.uniform(-0.03, 0.03)
            y = -0.018 + rnd.normal(0, 0.003)
            tone = mul(mix(GREY, PEEL, 0.55 * (rnd.random() < 0.12)), rnd.uniform(0.78, 1.12))
            green = 0.6 * rnd.random() ** 2

            def c(q, x, p, tone=tone, green=green, i=i):
                k = smooth(0.25, 0.60, abs(p[0])) * green + 0.25 * smooth(0.2, 0.5, fbm(p, 3.0, 7))
                q_ = mul(tone, 0.86 + 0.26 * fbm((p[0] * 1.2, p[1], p[2] * 14), 1.5, i))
                q_ = mix(q_, mul(tone, 1.16), 0.5 * smooth(0.28, 0.0, abs(p[0])))
                return mix(q_, mul(MOSS, 0.9), min(0.8, k))
            d = np.array([math.cos(a), 0.0, math.sin(a)])
            m = np.array([j, y, z])
            board(g.mat("beam"), m - d * 0.62, m + d * 0.62, w, 0.036, np.cross(d, (0, 1, 0)), c, 0.005, 3, 0.004, i + v * 20)
            for x in (-0.40, 0.40):
                for q in (-0.028, 0.028):
                    lathe(g.mat("iron"), [(0.0, 0.0035), (0.0055, 0.003), (0.007, 0.0)], 6, IRON, (x + j * 0.2, y + 0.018, z + q), close=False)
        out.append(build("pallo_" + name, g, 45.0))
    g = Geo()
    for s in (-1, 1):
        P = [(s * 0.50, -1.9, 0), (s * 0.505, -0.6, 0.01), (s * 0.50, -0.02 if s < 0 else 0.10, 0)]
        tube(g.mat("beam"), P, [0.062, 0.058, 0.055], 10, lambda i, k, p: mix(mul(DARK, 0.8 + 0.3 * fbm((p[0] * 9, p[1], p[2] * 9), 2, s)), MOSS, 0.6 * smooth(-0.75, -0.30, p[1]) * smooth(-0.1, 0.3, fbm(p, 4, 3))), caps="flat")
    beam(g, (-0.60, -0.175, 0.0), (0.60, -0.175, 0.0), 0.10, 0.07, (0, 1, 0), 3, mul(DARK, 0.9))
    out.append(build("pallo_cov", g, 45.0))
    g = Geo()
    rnd = np.random.default_rng(60)
    for x, L in ((-0.40, 1.2), (0.40, 0.75)):
        beam(g, (x, -0.085, -1.02), (x + 0.03, -0.085 - 0.10 * L, -1.02 + L), 0.10, 0.085, (0, 1, 0), x, mul(DARK, 0.9), 2)
    for i, (z, a, y, r) in enumerate(((-0.93, 0.0, -0.018, 0.0), (-0.79, 0.03, -0.018, 0.0), (-0.64, -0.05, -0.024, 0.03), (-0.45, 0.16, -0.040, -0.10), (-0.10, -0.42, -0.14, 0.32))):
        d = unit((math.cos(a), r, math.sin(a)))
        m = np.array([0.02 * i, y, z])
        board(g.mat("beam"), m - d * (0.62 if i < 4 else 0.48), m + d * 0.62, 0.128, 0.036, np.cross(d, (0, 1, 0)), lambda q, x, p: mix(mul(GREY, 0.8 + 0.3 * fbm((p[0], p[1], p[2] * 14), 1.5, 3)), MOSS, 0.4), 0.005, 3, 0.004, i)
    out.append(build("pallo_vege", g, 45.0))
    return out


def ladik():
    g = Geo()
    # stations along the boat: z, half width at the bottom and at the gunwale, their heights
    St = [(-1.78, 0.10, 0.20, 0.17, 0.36), (-1.45, 0.24, 0.36, 0.04, 0.31), (-0.8, 0.33, 0.47, -0.05, 0.27), (0.0, 0.35, 0.50, -0.07, 0.25), (0.8, 0.33, 0.47, -0.05, 0.27), (1.45, 0.22, 0.34, 0.05, 0.32), (1.85, 0.06, 0.14, 0.22, 0.40)]
    Z = np.linspace(-1.78, 1.85, 22)
    f = [np.interp(Z, [s[0] for s in St], [s[k] for s in St]) for k in range(1, 5)]
    tar = S(0.20, 0.165, 0.125)
    loops = []
    for i, z in enumerate(Z):
        b, w, y0, y1 = (f[k][i] for k in range(4))
        o = [(-w, y1), (-(b * 0.55 + w * 0.45), y0 * 0.55 + y1 * 0.45), (-b, y0), (0, y0 - 0.008), (b, y0), (b * 0.55 + w * 0.45, y0 * 0.55 + y1 * 0.45), (w, y1)]
        n = [(w - 0.026, y1), ((b * 0.55 + w * 0.45) - 0.026, y0 * 0.55 + y1 * 0.45), (b - 0.022, y0 + 0.026), (0, y0 + 0.020), (-b + 0.022, y0 + 0.026), (-(b * 0.55 + w * 0.45) + 0.026, y0 * 0.55 + y1 * 0.45), (-w + 0.026, y1)]
        loops.append([(x, y, z) for x, y in o + n])
    loft(g.mat("beam"), loops, lambda p, i, k: mix(mul(tar if k < 7 else S(0.36, 0.30, 0.225), 0.82 + 0.3 * fbm((p[0] * 9, p[1] * 9, p[2]), 1.6, 2)), MOSS, 0.45 * smooth(0.10, 0.0, abs(p[1] - 0.05)) * (k < 7)), caps=(True, True), uv=lambda i, k: (Z[i], k * 0.17))
    for s in (-1, 1):
        L = [(s * (np.interp(z, Z, f[1]) + 0.004), np.interp(z, Z, f[3]) + 0.006, z) for z in Z]
        tube(g.mat("beam"), L, 0.020, 7, lambda i, k, p: mul(S(0.46, 0.38, 0.28), 0.85 + 0.25 * fbm(p, 5)), caps="flat")
    for z in (-0.95, 0.75):
        w = np.interp(z, Z, f[1]) - 0.02
        board(g.mat("beam"), (-w, 0.17, z), (w, 0.17, z), 0.23, 0.026, (0, 0, 1), lambda q, x, p: mul(S(0.45, 0.37, 0.27), 0.85 + 0.25 * fbm((p[0], p[1], p[2] * 9), 1.8)), 0.005, 2)
    for z in (-0.3, 0.25, 1.25):
        w, b, y0 = np.interp(z, Z, f[1]), np.interp(z, Z, f[0]), np.interp(z, Z, f[2])
        for s in (-1, 1):
            beam(g, (s * (b - 0.03), y0 + 0.03, z), (s * (w - 0.035), np.interp(z, Z, f[3]) - 0.02, z), 0.045, 0.032, (0, 0, 1), z + s, S(0.42, 0.34, 0.25), 1)
        beam(g, (-b + 0.03, y0 + 0.042, z), (b - 0.03, y0 + 0.042, z), 0.045, 0.032, (0, 0, 1), z + 5, S(0.42, 0.34, 0.25), 1)
    # rain water in the bottom, the pole it is pushed with, a sheaf of reed, the chain
    s0 = len(g.f)
    q = [(np.interp(z, Z, f[0]) * s * 0.92, 0.0, z) for s, zs in ((1, np.linspace(-1.2, 1.2, 7)), (-1, np.linspace(1.2, -1.2, 7))) for z in zs]
    g.mat("jar").face([g.vert(p, (0.05, 0.06, 0.045, 0.78)) for p in q], [(p[0], p[2]) for p in q])
    g.turn(s0, (0, 1, 0))
    pole(g, [(0.30, 0.20, -2.5), (0.27, 0.215, 0.0), (0.22, 0.30, 1.95)], 0.018, 0.020, PEEL, 4, 7)
    rnd = np.random.default_rng(2)
    for i in range(26):
        x, y = rnd.normal(-0.14, 0.055), 0.06 + 0.13 * rnd.random()
        pole(g, [(x, y, -0.65), (x * 1.05, y + 0.01, 0.2), (x * 1.2 + rnd.normal(0, 0.03), y + rnd.normal(0.05, 0.03), 1.05)], 0.0065, 0.004, S(0.66, 0.55, 0.34), i, 4, "cane")
    tube(g.mat("wire"), spline([(0, 0.40, 1.83), (0.02, 0.34, 1.98), (0.03, 0.05, 2.12), (0.05, -0.5, 2.2)], 16), 0.008, 5, IRON, caps="flat")
    return [build("ladik", g, 50.0)]


def nadkup():
    """Sheaves of cut reed leaning together, tied near the top."""
    g = Geo()
    rnd = np.random.default_rng(31)
    straw = S(0.62, 0.52, 0.34)
    for i in range(15):
        a = TAU * i / 15 + rnd.uniform(-0.1, 0.1)
        R = 0.70 + 0.12 * rnd.random()
        foot = np.array([math.cos(a) * R, -0.05, math.sin(a) * R])
        neck = np.array([math.cos(a) * 0.17, 1.72, math.sin(a) * 0.17])
        top = np.array([math.cos(a) * 0.36, 2.35 + rnd.uniform(-0.1, 0.15), math.sin(a) * 0.36])
        P = spline([foot, foot * 0.45 + neck * 0.55 + (0, 0.0, 0), neck, top], 10)
        tone = mul(straw, rnd.uniform(0.82, 1.12))
        f0 = len(g.f)
        tube(g.mat("szalma"), P, [0.155, 0.150, 0.142, 0.130, 0.118, 0.105, 0.092, 0.098, 0.115, 0.105], 10, lambda j, k, p, tone=tone: mix(mul(tone, 0.85 + 0.3 * fbm(p, 3, 1)), DARK, 0.6 * smooth(0.3, 0.0, p[1])), caps="flat")
        g.uv[f0:] = [[(v, u) for u, v in q] if q else None for q in g.uv[f0:]]
        d = unit(top - neck)
        for k in range(9):                 # the plumes
            q = top + rnd.normal(0, 0.05, 3)
            e = unit(d + rnd.normal(0, 0.28, 3))
            tube(g.mat("cane"), [q - e * 0.1, q + e * 0.16], 0.003, 4, tone, caps="flat")
            blob(g.mat("filc"), q + e * 0.24, (0.022, 0.095, 0.022), mul(S(0.44, 0.37, 0.31), rnd.uniform(0.8, 1.2)), np.stack([unit(np.cross(e, (0.3, 0, 1))), e, np.cross(unit(np.cross(e, (0.3, 0, 1))), e)], axis=1), 6, 5, 0.3, seed=k + i * 9)
    for y in (1.66, 1.72, 1.77):
        tube(g.mat("cane"), [(math.cos(t) * 0.285, y + 0.012 * math.sin(t * 2 + y), math.sin(t) * 0.285) for t in np.linspace(0, TAU, 28, endpoint=False)], 0.013, 6, S(0.46, 0.40, 0.24), closed=True)
    straws(g, rnd, 420, lambda r: ((lambda a, k: (np.array([math.cos(a) * (0.86 - 0.60 * k), 0.05 + 1.6 * k, math.sin(a) * (0.86 - 0.60 * k)]), (-math.cos(a) * 0.35 + r.normal(0, 0.12), 1.0, -math.sin(a) * 0.35 + r.normal(0, 0.12)), (math.cos(a), 0.3, math.sin(a))))(r.uniform(0, TAU), r.random() ** 1.2)), (0.25, 0.6), 0.0045, straw)
    return [build("nadkup", g, 55.0)]


def leshely():
    """A little hide of reed on posts at the end of the boardwalk: a bench, and a slit to look through (-z)."""
    g = Geo()
    rnd = np.random.default_rng(13)
    W, D, H = 1.15, 0.95, 1.95
    for x in (-W, W):
        for z in (-D, D):
            pole(g, [(x, -1.8, z), (x, 0.6, z), (x, H - (0.18 if z < 0 else 0.0), z)], 0.060, 0.052, GREY, x + z, 9)
    for i in range(14):
        z = -D - 0.05 + (i + 0.5) * (2 * D + 0.1) / 14
        board(g.mat("beam"), (-W - 0.06, -0.018, z), (W + 0.06, -0.018, z), (2 * D + 0.1) / 14 - 0.01, 0.036, (0, 0, 1), lambda q, x, p, k=rnd.uniform(0.8, 1.1): mul(GREY, k * (0.86 + 0.26 * fbm((p[0] * 1.2, p[1], p[2] * 14), 1.5, 3))), 0.005, 3, 0.004, i)
    straw = S(0.60, 0.50, 0.32)
    # walls of reed: a solid mat inside, stalks standing on both faces of it
    def mat_wall(P, w, y0, y1):
        for s in (1, -1):
            s0 = len(g.f)
            n = max(2, int(w / 0.25))
            for i in range(n):
                q = [(w * i / n, y0), (w * (i + 1) / n, y0), (w * (i + 1) / n, y1), (w * i / n, y1)]
                g.mat("szalma").face([g.vert(P(a, b, s * 0.028), mul(straw, 0.80 + 0.25 * fbm(P(a, b), 3))) for a, b in q], q)
            g.turn(s0, P.n * s)
        s0 = len(g.f)
        g.face([g.vert(P(a, b, d), mul(straw, 0.8)) for a, b, d in ((0, y1, -0.028), (w, y1, -0.028), (w, y1, 0.028), (0, y1, 0.028))], [(0, 0), (w, 0), (w, 0.05), (0, 0.05)])
        g.turn(s0, P.y)
        straws(g, rnd, int(110 * w * (y1 - y0) + 40 * w), lambda r: (P(r.uniform(0, w), r.uniform(y0, y1 - 0.15), 0.030 * (1 if r.random() < 0.6 else -1)), P.y + P.x * r.normal(0, 0.05), P.n * (1 if r.random() < 0.6 else -1)), (0.25, 0.6), 0.005, straw)
        for y in (y0 + 0.12, y1 - 0.1):
            for d in (0.05, -0.05):
                pole(g, [P(-0.03, y, d), P(w + 0.03, y, d)], 0.014, 0.012, GREY, y + d, 6)
    F = Plane((-W, 0, -D), (1, 0, 0))
    mat_wall(F, 2 * W, 0.0, 0.92)
    mat_wall(F, 2 * W, 1.22, 1.72)
    for s in (-1, 1):
        mat_wall(Plane((s * W, 0, -D), (0, 0, 1)), 2 * D, 0.0, 1.70)
    # the roof, thatch laid in three courses
    for i in range(3):
        a = 1.10 - i * 0.02
        z0, z1 = D + 0.26 - i * 0.80, D + 0.26 - i * 0.80 - 1.0
        y0, y1 = H + 0.02 - (D + 0.26 - z0) * 0.095 + 0.05 * 0, H + 0.02 - (D + 0.26 - z1) * 0.095
        box(g.mat("szalma"), (0, (y0 + y1) / 2 + 0.03 + 0.012 * i, (z0 + z1) / 2), (2 * W + 0.36, 0.09, 1.04), 0.03, rot((1, 0, 0), -math.atan(0.095)) @ rot((0, 1, 0), 0.0), lambda l, p: mix(mul(straw, 0.80 + 0.3 * fbm(p, 3)), MOSS, 0.35 * smooth(0.0, 0.5, fbm(p, 2, 5))))
    straws(g, rnd, 260, lambda r: ((r.uniform(-W - 0.17, W + 0.17), H + 0.05 - (D + 0.26 - (zz := r.uniform(-D - 0.2, D + 0.22))) * 0.095 + 0.055, zz), (r.normal(0, 0.12), -0.05, 1.0), (0, 1, 0.1)), (0.25, 0.5), 0.005, straw)
    beam(g, (-W, H - 0.05, D), (W, H - 0.05, D), 0.08, 0.06, (0, 1, 0), 2)
    beam(g, (-W, H - 0.23, -D), (W, H - 0.23, -D), 0.08, 0.06, (0, 1, 0), 3)
    board(g.mat("beam"), (-W + 0.06, 0.40, -0.10), (W - 0.06, 0.40, -0.10), 0.30, 0.036, (0, 0, 1), lambda q, x, p: mul(GREY, 0.95 + 0.2 * fbm((p[0], p[1], p[2] * 9), 1.5)), 0.006, 3)
    for x in (-0.75, 0.75):
        beam(g, (x, 0.0, -0.10), (x, 0.385, -0.10), 0.20, 0.045, (0, 0, 1), x)
    return [build("leshely", g, 50.0)]


def feather(p, seed=0):
    return 0.88 + 0.22 * fbm(p, 14, seed)


GH_GREY = S(0.50, 0.535, 0.575)
GH_PALE = S(0.80, 0.80, 0.78)
GH_BLACK = S(0.085, 0.09, 0.11)


def heron_head(g, c, look, up=(0, 1, 0)):
    """The head and the dagger of a bill, c the back of the skull."""
    f = unit(look)
    s = unit(np.cross(up, f))
    u = np.cross(f, s)
    M = np.stack([s, u, f], axis=1)
    at = lambda x, y, z: np.asarray(c, float) + M @ np.array([x, y, z])
    blob(g.mat("filc"), at(0, 0.0, 0.035), (0.021, 0.023, 0.048), lambda p, d: mul(GH_PALE, feather(p)), M, 14, 9, 0.03)
    tube(g.mat("filc"), [at(sx * 0.013, 0.013, 0.055) if q == 0 else at(sx * 0.016, 0.018, 0.01) if q == 1 else at(sx * 0.010, 0.006, -0.045) if q == 2 else at(sx * 0.004, -0.016, -0.12) for q in range(4) for sx in (1,)], [0.006, 0.010, 0.007, 0.002], 6, GH_BLACK)
    tube(g.mat("filc"), [at(-0.013, 0.013, 0.055), at(-0.016, 0.018, 0.01), at(-0.010, 0.006, -0.045), at(-0.004, -0.018, -0.13)], [0.006, 0.010, 0.007, 0.002], 6, GH_BLACK)
    tube(g.mat("plastic"), [at(0, 0.004, 0.070), at(0, 0.000, 0.120), at(0, -0.006, 0.195)], [0.0125, 0.0085, 0.0015], 8, lambda i, k, p: mix(S(0.80, 0.58, 0.20), S(0.40, 0.33, 0.20), 0.5 * (k in (1, 2, 3))))
    for sx in (-1, 1):
        blob(g.mat("plastic"), at(sx * 0.0175, 0.006, 0.057), (0.0050, 0.0062, 0.0062), S(0.86, 0.68, 0.10), M, 8, 6, 0.0)
        blob(g.mat("plastic"), at(sx * 0.0215, 0.006, 0.0575), (0.0022, 0.0034, 0.0034), S(0.01, 0.01, 0.01), M, 6, 5, 0.0)


def gem():
    out = []
    g = Geo()
    # standing, its neck drawn into an S; it looks towards +z
    body = [((0, 0.44, -0.23), 0.012, 0.010), ((0, 0.455, -0.17), 0.035, 0.030), ((0, 0.485, -0.09), 0.062, 0.062), ((0, 0.52, 0.00), 0.074, 0.080), ((0, 0.555, 0.075), 0.062, 0.074), ((0, 0.595, 0.125), 0.036, 0.046), ((0, 0.64, 0.150), 0.023, 0.026)]
    P = spline([b[0] for b in body], 22)
    q = np.linspace(0, 1, 22) * (len(body) - 1)
    rx = np.interp(q, range(len(body)), [b[1] for b in body])
    ry = np.interp(q, range(len(body)), [b[2] for b in body])

    def bc(i, k, p):
        c = GH_GREY if p[1] > 0.47 + 0.35 * p[2] else GH_PALE
        return mul(c, feather(p, 1))
    loops = []
    for i in range(22):
        d = unit(P[min(i + 1, 21)] - P[max(i - 1, 0)])
        u = np.cross(d, (1.0, 0, 0))
        u = u if u[1] > 0 else -u
        loops.append([P[i] + np.array([1.0, 0, 0]) * math.cos(t) * rx[i] + u * math.sin(t) * ry[i] for t in np.linspace(0, TAU, 18, endpoint=False)])
    loft(g.mat("filc"), loops, lambda p, i, k: bc(i, k, p), caps=(True, True))
    N = spline([(0, 0.63, 0.145), (0, 0.70, 0.165), (0, 0.755, 0.125), (0, 0.815, 0.090), (0, 0.885, 0.105), (0, 0.925, 0.135)], 24)
    tube(g.mat("filc"), N, np.interp(np.linspace(0, 1, 24), [0, 0.3, 0.7, 1], [0.024, 0.019, 0.0155, 0.018]), 12, lambda i, k, p: mul(mix(GH_PALE, GH_BLACK, 0.75 * (k in (2, 3, 4) and (i // 2) % 2 == 0)), feather(p, 2)))
    heron_head(g, (0, 0.932, 0.120), (0, -0.10, 1))
    # folded wings, their tips black, plumes at the shoulder and the breast
    for s in (-1, 1):
        L = [((s * 0.050, 0.575, 0.085), 0.010, 0.030), ((s * 0.078, 0.545, 0.02), 0.013, 0.066), ((s * 0.076, 0.500, -0.08), 0.012, 0.062), ((s * 0.050, 0.455, -0.17), 0.009, 0.038), ((s * 0.018, 0.420, -0.26), 0.004, 0.010)]
        Q = spline([l[0] for l in L], 16)
        t = np.linspace(0, len(L) - 1, 16)
        a, b = np.interp(t, range(len(L)), [l[1] for l in L]), np.interp(t, range(len(L)), [l[2] for l in L])
        lo = []
        for i in range(16):
            d = unit(Q[min(i + 1, 15)] - Q[max(i - 1, 0)])
            u = unit(np.cross(d, (1.0, 0, 0)))
            u = u if u[1] > 0 else -u
            lo.append([Q[i] + np.array([1.0, 0, 0]) * math.cos(w) * a[i] + u * math.sin(w) * b[i] for w in np.linspace(0, TAU, 14, endpoint=False)])
        loft(g.mat("filc"), lo, lambda p, i, k: mul(mix(GH_GREY, GH_BLACK, smooth(-0.08, -0.19, p[2]) + 0.8 * smooth(0.55, 0.60, p[1]) * smooth(0.03, 0.08, p[2])), feather(p, 3)), caps=(True, True))
        for i in range(5):
            tube(g.mat("filc"), [(s * (0.055 + 0.006 * i), 0.555 - 0.012 * i, 0.05 - 0.02 * i), (s * (0.062 + 0.006 * i), 0.49 - 0.012 * i, -0.06 - 0.02 * i), (s * (0.050 + 0.004 * i), 0.44 - 0.012 * i, -0.15 - 0.015 * i)], [0.004, 0.0045, 0.001], 5, mul(GH_PALE, 0.9))
    for i in range(7):
        x = (i - 3) * 0.008
        tube(g.mat("filc"), [(x * 0.8, 0.60, 0.150), (x, 0.545, 0.150), (x * 1.2, 0.48 + 0.01 * (i % 3), 0.125)], [0.004, 0.0045, 0.001], 5, GH_PALE)
    leg = S(0.42, 0.36, 0.22)
    for s, z0 in ((-1, 0.01), (1, -0.02)):
        x = s * 0.032
        tube(g.mat("filc"), [(x, 0.47, z0), (x, 0.39, z0 + 0.005)], [0.022, 0.009], 8, GH_GREY)
        tube(g.mat("leather"), [(x, 0.40, z0 + 0.004), (x, 0.235, z0 - 0.018), (x, 0.225, z0 - 0.018), (x, 0.0, z0 + 0.012)], [0.0070, 0.0062, 0.0085, 0.0060], 7, leg)
        for a, l in ((0.0, 0.085), (0.6, 0.075), (-0.6, 0.075), (math.pi, 0.050)):
            tube(g.mat("leather"), [(x, 0.006, z0 + 0.012), (x + math.sin(a) * l, 0.003, z0 + 0.012 + math.cos(a) * l)], [0.0055, 0.0025], 5, leg)
    out.append(build("gem", g, 60.0))
    # --- on the wing: the neck folded, the legs trailing; +z is the way it flies
    g = Geo()
    B = [((0, 0.0, -0.26), 0.012, 0.010), ((0, 0.0, -0.18), 0.038, 0.028), ((0, 0.0, -0.06), 0.066, 0.056), ((0, 0.0, 0.06), 0.070, 0.066), ((0, 0.010, 0.17), 0.046, 0.058), ((0, 0.03, 0.235), 0.024, 0.034)]
    P = spline([b[0] for b in B], 18)
    q = np.linspace(0, len(B) - 1, 18)
    rx, ry = np.interp(q, range(len(B)), [b[1] for b in B]), np.interp(q, range(len(B)), [b[2] for b in B])
    loft(g.mat("filc"), [[P[i] + np.array([math.cos(t) * rx[i], math.sin(t) * ry[i], 0]) for t in np.linspace(0, TAU, 16, endpoint=False)] for i in range(18)], lambda p, i, k: mul(GH_GREY if p[1] > -0.005 else GH_PALE, feather(p, 1)), caps=(True, True))
    N = spline([(0, 0.02, 0.20), (0, -0.035, 0.255), (0, 0.0, 0.300), (0, 0.065, 0.250), (0, 0.090, 0.270), (0, 0.092, 0.310)], 20)
    tube(g.mat("filc"), N, np.interp(np.linspace(0, 1, 20), [0, 0.4, 1], [0.028, 0.022, 0.018]), 10, lambda i, k, p: mul(GH_PALE, feather(p, 2)))
    heron_head(g, (0, 0.092, 0.295), (0, -0.02, 1))
    for s in (-1, 1):
        tube(g.mat("leather"), [(s * 0.018, -0.02, -0.16), (s * 0.016, -0.03, -0.36), (s * 0.014, -0.035, -0.54)], [0.0085, 0.0062, 0.0055], 6, leg)
        for a in (-0.25, 0.0, 0.25):
            tube(g.mat("leather"), [(s * 0.014, -0.035, -0.54), (s * 0.014 + a * 0.10, -0.040, -0.62)], [0.0045, 0.002], 4, leg)
    for i in range(5):
        a = (i - 2) * 0.16
        feather_blade(g, (0, 0.0, -0.20), (math.sin(a), 0.0, -math.cos(a)), 0.13, 0.026, GH_GREY)
    out.append(build("gem_repul", g, 60.0))
    # --- one wing, spread
    g = Geo()
    arm = spline([(0.0, 0, 0.04), (0.20, 0.035, 0.075), (0.42, 0.03, 0.05), (0.60, 0.012, -0.03)], 14)
    tube(g.mat("filc"), arm, np.interp(np.linspace(0, 1, 14), [0, 0.5, 1], [0.034, 0.020, 0.008]), 8, lambda i, k, p: mul(mix(GH_GREY, GH_PALE, 0.3), feather(p, 4)), ry=[0.016, 0.0155, 0.015, 0.0145, 0.014, 0.0135, 0.013, 0.012, 0.011, 0.010, 0.009, 0.008, 0.007, 0.006])
    for i in range(12):                    # the arm's feathers, then the hand's fingers
        t = i / 11
        p = arm[int(t * 9)]
        feather_blade(g, p + (0, -0.004, -0.01), (0.02 + 0.10 * t, 0, -1), 0.235 - 0.02 * t, 0.030, mul(GH_GREY, 0.82) if i % 2 else mul(GH_GREY, 0.72))
        feather_blade(g, p + (0, 0.006, -0.004), (0.02 + 0.10 * t, 0, -1), 0.125, 0.027, mul(GH_GREY, 1.05), 0.004)
    for i in range(9):
        t = i / 8
        a = 0.35 + 1.05 * t
        p = arm[9 + int(t * 4)]
        feather_blade(g, p, (math.sin(a), 0.02 * t, -math.cos(a)), 0.27 + 0.05 * math.sin(t * 2.6), 0.022, GH_BLACK, 0.0)
    out.append(build("gem_szarny", g, 60.0))
    return out


def feather_blade(g, p, d, L, w, col, lift=0.0):
    p, d = np.asarray(p, float), unit(np.asarray(d, float))
    s = unit(np.cross((0, 1.0, 0), d))
    prof = [(0.0, 0.35), (0.25, 0.9), (0.55, 1.0), (0.82, 0.75), (1.0, 0.0)]
    for k in (1, -1):
        s0 = len(g.f)
        L_, R_ = [], []
        for t, q in prof:
            c = p + d * L * t + np.array([0, lift - 0.02 * t * t * L * 4 + 0.0008 * k, 0])
            L_.append(g.mat("filc").vert(c - s * w * q, mul(col, 0.90 + 0.1 * t)))
            R_.append(g.vert(c + s * w * q + np.array([0, 0.002, 0]), mul(col, 1.0)))
        for i in range(4):
            if i < 3:
                g.face((L_[i], R_[i], R_[i + 1], L_[i + 1]), [(0, prof[i][0] * L), (0.05, prof[i][0] * L), (0.05, prof[i + 1][0] * L), (0, prof[i + 1][0] * L)])
            else:
                g.face((L_[i], R_[i], R_[i + 1]), [(0, prof[i][0] * L), (0.05, prof[i][0] * L), (0.025, L)])
        g.turn(s0, (0, k, 0))


def beka():
    g = Geo()
    green, belly, spot = S(0.27, 0.44, 0.13), S(0.72, 0.72, 0.48), S(0.13, 0.20, 0.07)

    def c(p, d=None):
        k = smooth(-0.004, 0.010, p[1] - 0.020 - 0.25 * max(0.0, p[2]))
        q = mix(belly, green, k)
        q = mix(q, spot, 0.8 * k * smooth(0.18, 0.30, fbm(p, 55, 3)))
        return mix(q, S(0.62, 0.70, 0.30), 0.8 * k * smooth(0.0035, 0.001, abs(p[0])))
    body = [((0, 0.016, -0.040), 0.010, 0.008), ((0, 0.026, -0.030), 0.021, 0.018), ((0, 0.033, -0.008), 0.027, 0.023), ((0, 0.039, 0.014), 0.025, 0.021), ((0, 0.043, 0.030), 0.021, 0.015), ((0, 0.042, 0.043), 0.012, 0.008), ((0, 0.041, 0.047), 0.004, 0.003)]
    P = spline([b[0] for b in body], 20)
    q = np.linspace(0, len(body) - 1, 20)
    rx, ry = np.interp(q, range(len(body)), [b[1] for b in body]), np.interp(q, range(len(body)), [b[2] for b in body])
    loft(g.mat("glaze"), [[P[i] + np.array([math.cos(t) * rx[i], math.sin(t) * ry[i] * (1.0 if math.sin(t) > 0 else 0.8), 0]) for t in np.linspace(0, TAU, 18, endpoint=False)] for i in range(20)], lambda p, i, k: c(p), caps=(True, True))
    for s in (-1, 1):
        blob(g.mat("glaze"), (s * 0.0125, 0.0555, 0.024), (0.0072, 0.0078, 0.0078), mul(green, 0.9), None, 12, 8, 0.0)
        blob(g.mat("glaze"), (s * 0.0168, 0.0572, 0.0262), (0.0046, 0.0056, 0.0056), S(0.78, 0.58, 0.14), None, 10, 7, 0.0)
        blob(g.mat("glaze"), (s * 0.0200, 0.0575, 0.0272), (0.0020, 0.0024, 0.0038), S(0.01, 0.01, 0.01), None, 8, 6, 0.0)
        # the hind leg folded beside it, the front one propping it up
        tube(g.mat("glaze"), spline([(s * 0.018, 0.022, -0.030), (s * 0.038, 0.030, -0.012), (s * 0.044, 0.024, 0.006)], 8), [0.0105, 0.0125, 0.0125, 0.0115, 0.0105, 0.009, 0.0075, 0.006], 8, lambda i, k, p: c(p + (0, 0.02, 0)))
        tube(g, spline([(s * 0.044, 0.022, 0.006), (s * 0.044, 0.012, -0.020), (s * 0.036, 0.006, -0.036)], 7), [0.0065, 0.007, 0.0065, 0.006, 0.005, 0.0045, 0.004], 7, lambda i, k, p: mul(green, 0.9))
        for a in (-0.5, -0.05, 0.35):
            tube(g, [(s * 0.036, 0.005, -0.036), (s * (0.044 + 0.018 * math.sin(a) + 0.004), 0.0018, -0.036 + 0.030 * math.cos(a))], [0.0030, 0.0018], 5, mul(green, 0.95))
        tube(g, spline([(s * 0.020, 0.030, 0.022), (s * 0.030, 0.018, 0.024), (s * 0.026, 0.004, 0.034)], 6), [0.0065, 0.0060, 0.0052, 0.0045, 0.0040, 0.0036], 7, lambda i, k, p: mul(green, 0.95))
        for a in (-0.6, 0.0, 0.6):
            tube(g, [(s * 0.026, 0.0035, 0.034), (s * 0.026 + 0.013 * math.sin(a), 0.0016, 0.034 + 0.013 * math.cos(a))], [0.0026, 0.0018], 5, green)
    return [build("beka", g, 60.0)]


# ------------------------------------------------------------------ the wood

def magasles():
    g = Geo()
    H = 2.75
    A = 0.62
    legs = [(sx, sz) for sx in (-1, 1) for sz in (-1, 1)]
    top = {}
    for sx, sz in legs:
        a, b = np.array([sx * (A + 0.38), -0.2, sz * (A + 0.34)]), np.array([sx * A, H + (1.75 if sz > 0 else 1.55), sz * A])
        pole(g, [a, (a + b) / 2 + (0.01 * sx, 0, 0.012 * sz), b], 0.070, 0.052, PEEL if sx * sz > 0 else mul(PEEL, 0.85), sx + 3 * sz, 10)
        top[(sx, sz)] = (a, b)
    P = lambda sx, sz, y: top[(sx, sz)][0] + (top[(sx, sz)][1] - top[(sx, sz)][0]) * ((y + 0.2) / (top[(sx, sz)][1][1] + 0.2))
    for (a, b) in (((-1, -1), (1, -1)), ((-1, -1), (-1, 1)), ((1, -1), (1, 1))):
        pole(g, [P(*a, 0.25), P(*b, 1.55)], 0.036, 0.030, PEEL, a[0] + 9 * b[1], 7)
        pole(g, [P(*b, 0.25), P(*a, 1.55)], 0.036, 0.030, mul(PEEL, 0.9), a[1] + 5 * b[0], 7)
    for sx in (-1, 1):
        pole(g, [P(sx, -1, H - 0.09) + (0, 0, -0.14), P(sx, 1, H - 0.09) + (0, 0, 0.30)], 0.048, 0.046, PEEL, sx, 8)
    # the floor, the walls to the elbow, the roof
    rnd = np.random.default_rng(5)
    n = 11
    for i in range(n):
        z = -A - 0.10 + (i + 0.5) * (2 * A + 0.36) / n
        board(g.mat("beam"), (-A - 0.15, H - 0.02, z), (A + 0.15, H - 0.02, z), (2 * A + 0.36) / n - 0.008, 0.032, (0, 0, 1), lambda q, x, p, k=rnd.uniform(0.8, 1.15): mul(GREY, k * (0.85 + 0.3 * fbm((p[0], p[1], p[2] * 12), 1.5, 2))), 0.004, 2, 0.003, i)
    walls = [(Plane((-A - 0.03, H, -A - 0.05), (1, 0, 0)), 2 * A + 0.06), (Plane((-A - 0.05, H, -A), (0, 0, 1)), 2 * A), (Plane((A + 0.05, H, A), (0, 0, -1)), 2 * A)]
    for wi, (Q, w) in enumerate(walls):
        m = int(w / 0.155)
        for i in range(m):
            h = 0.72 + rnd.uniform(-0.03, 0.03)
            board(g.mat("beam"), Q((i + 0.5) * w / m, 0.0, -0.05), Q((i + 0.5) * w / m, h, -0.05), w / m - 0.006, 0.020, Q.x, lambda q, x, p, k=rnd.uniform(0.75, 1.15): mul(GREY, k * (0.85 + 0.3 * fbm((p[0] * 12, p[1], p[2] * 12), 1.5, 2))), 0.004, 2, 0.004, i + wi * 9)
        pole(g, [Q(-0.05, 0.75, -0.02), Q(w + 0.05, 0.75, -0.02)], 0.034, 0.032, PEEL, wi, 8)
    for sz in (-1, 1):
        y = H + (1.70 if sz > 0 else 1.50)
        pole(g, [(-A - 0.32, y, sz * (A + 0.01)), (A + 0.32, y, sz * (A + 0.01))], 0.040, 0.038, PEEL, sz, 8)
    m = 7
    for i in range(m):
        x = -A - 0.30 + (i + 0.5) * (2 * A + 0.60) / m
        a, b = np.array([x, H + 1.785, A + 0.40]), np.array([x, H + 1.500, -A - 0.38])
        board(g.mat("beam"), a, b, (2 * A + 0.6) / m + 0.01, 0.022, (1, 0, 0), lambda q, x_, p, k=rnd.uniform(0.7, 1.05): mix(mul(DARK, k), MOSS, 0.5 * smooth(-0.1, 0.4, fbm(p, 3, 5))), 0.004, 2, 0.003, i)
    # felt over the boards, its edges gone
    s0 = len(g.f)
    N = 9
    G = [[(-A - 0.27 + (2 * A + 0.54) * i / N + 0.02 * math.sin(j * 2.3 + i), H + 1.800 - 0.285 * j / N + 0.006 * math.sin(i * 3 + j), A + 0.37 - (2 * A + 0.72) * j / N) for i in range(N + 1)] for j in range(N + 1)]
    ids = [[g.mat("rubber").vert(p, mix(S(0.17, 0.17, 0.17), MOSS, 0.6 * smooth(0.0, 0.5, fbm(p, 3, 9)))) for p in r] for r in G]
    for j in range(N):
        for i in range(N):
            g.face((ids[j][i], ids[j][i + 1], ids[j + 1][i + 1], ids[j + 1][i]), [((i + a) * 0.2, (j + b) * 0.2) for a, b in ((0, 0), (1, 0), (1, 1), (0, 1))])
    g.turn(s0, (0, 1, 0))
    # the bench inside, the ladder up to it
    board(g.mat("beam"), (-A, H + 0.40, -0.12), (A, H + 0.40, -0.12), 0.26, 0.034, (0, 0, 1), mul(GREY, 1.05), 0.005, 2)
    foot, head = np.array([0, -0.1, A + 1.10]), np.array([0, H + 0.75, A + 0.16])
    for s in (-1, 1):
        pole(g, [foot + (s * 0.235, 0, 0), (foot + head) / 2 + (s * 0.225, 0, 0.01), head + (s * 0.215, 0, 0)], 0.040, 0.034, PEEL, s, 9)
    m = 10
    for i in range(m):
        c = foot + (head - foot) * ((i + 0.9) / (m + 0.8))
        pole(g, [c + (-0.29, 0.004 * (-1) ** i, 0.035), c + (0.29, 0, 0.035)], 0.022, 0.020, mul(PEEL, 0.95), i, 7)
    return [build("magasles", g, 50.0)]


def post_only():
    g = Geo()
    pole(g, [(0, -0.4, 0), (0.012, 0.9, 0.0), (0, 1.97, 0)], 0.058, 0.046, PEEL, 3, 9)
    for y in (0.30, 0.91, 1.57):
        lathe(g.mat("iron"), [(0.0, 0.010), (0.006, 0.008), (0.007, 0.0)], 6, IRON, (0, y, 0.047), rot((1, 0, 0), math.pi / 2), close=False)
    return g


def villany():
    out = []
    g = Geo()
    pole(g, [(0, -0.3, 0), (0.006, 0.5, 0.0), (0, 1.06, 0)], 0.024, 0.019, mul(PEEL, 0.92), 9, 7)
    for y in (0.42, 0.82):
        rod(g.mat("plastic"), (0, y, 0.012), (0, y, 0.052), 0.010, 0.008, 7, lambda *q: S(0.80, 0.66, 0.10))
        tube(g, [(math.sin(t) * 0.015, y + math.cos(t) * 0.015, 0.060) for t in np.linspace(0.6, TAU - 0.2, 8)], 0.0042, 5, S(0.80, 0.66, 0.10), caps="flat")
    out.append(build("villanykaro", g, 50.0))
    # the box that ticks, on its stake; a car battery under it, a hand-sized solar panel on top
    g = Geo()
    pole(g, [(0, -0.3, 0), (0.0, 0.5, 0.0), (0, 1.22, 0)], 0.036, 0.031, PEEL, 5, 9)
    red = lambda l, p: worn(mul(S(0.66, 0.13, 0.09), 0.92 + 0.16 * fbm(p, 6)), 0.35)
    box(g.mat("painted_steel"), (0, 0.86, 0.085), (0.23, 0.29, 0.11), 0.012, None, red)
    box(g.mat("painted_steel"), (0, 0.90, 0.1415), (0.17, 0.12, 0.003), 0.001, None, S(0.86, 0.84, 0.76))
    for x, c in ((-0.05, S(0.10, 0.09, 0.09)), (0.05, S(0.62, 0.10, 0.08))):
        lathe(g.mat("plastic"), [(0.0, 0.024), (0.011, 0.022), (0.014, 0.0)], 10, c, (x, 0.765, 0.140), rot((1, 0, 0), math.pi / 2), close=False)
    M = rot((1, 0, 0), 0.60)
    box(g.mat("black"), (0, 1.25, 0.03), (0.30, 0.016, 0.22), 0.004, M, S(0.13, 0.13, 0.15))
    box(g.mat("glaze"), np.array([0, 1.25, 0.03]) + M @ np.array([0, 0.0088, 0]), (0.276, 0.002, 0.196), 0.0, M, S(0.055, 0.07, 0.16))
    for i in range(1, 4):
        box(g.mat("alu"), np.array([0, 1.25, 0.03]) + M @ np.array([-0.138 + i * 0.069, 0.0101, 0]), (0.002, 0.0006, 0.196), 0.0, M, S(0.6, 0.6, 0.62))
    box(g.mat("plastic"), (0.02, 0.135, 0.14), (0.24, 0.19, 0.17), 0.010, None, lambda l, p: mul(S(0.10, 0.10, 0.11), 0.9 + 0.3 * fbm(p, 9)))
    box(g.mat("card"), (0.02, 0.14, 0.2255), (0.17, 0.08, 0.001), 0.0, None, S(0.75, 0.68, 0.30))
    for x, c in ((-0.055, S(0.08, 0.08, 0.08)), (0.095, S(0.60, 0.08, 0.07))):
        lathe(g.mat("steel"), [(0.0, 0.030), (0.008, 0.029), (0.009, 0.0)], 10, S(0.55, 0.54, 0.50), (x, 0.23, 0.14), close=False)
        tube(g.mat("rubber"), spline([(x, 0.255, 0.14), (x * 1.6, 0.40, 0.19), (x, 0.60, 0.19), (x * 0.6, 0.72, 0.145)], 14), 0.0045, 6, c)
    out.append(build("villanydoboz", g, 45.0))
    g = Geo()
    yellow = lambda l, p: worn(S(0.90, 0.74, 0.12), 0.10)
    box(g.mat("painted_steel"), (0, -0.055, 0), (0.20, 0.10, 0.003), 0.001, None, yellow)
    zig = [(0.016, 0.040), (-0.022, 0.002), (0.004, 0.004), (-0.012, -0.040), (0.028, 0.012), (0.004, 0.010), (0.034, 0.040)]
    for sz in (1, -1):
        s0 = len(g.f)
        g.mat("plastic").face([g.vert((x * sz, -0.055 + y, 0.0022 * sz), S(0.08, 0.07, 0.07)) for x, y in zig])
        g.turn(s0, (0, 0, sz))
    for x in (-0.085, 0.085):
        tube(g.mat("wire"), [(x, -0.012, 0.0), (x, 0.004, 0.0)], 0.0016, 5, S(0.5, 0.5, 0.48), caps="flat")
    out.append(build("tabla_villany", g, 45.0))
    # the name board: enamelled, dented by hail and by somebody's air rifle
    g = Geo()
    grey = lambda *q: worn(S(0.55, 0.56, 0.55), 0.30)
    for x in (-0.52, 0.52):
        rod(g.mat("painted_steel"), (x, -0.4, -0.030), (x, 1.62, -0.030), 0.024, None, 12, lambda t, k, p: worn(S(0.55, 0.56, 0.55), 0.30 + 0.3 * smooth(0.3, 0.0, p[1])))
        lathe(g.mat("plastic"), [(0.0, 1.632), (0.026, 1.624), (0.026, 1.600)], 12, S(0.10, 0.10, 0.10), (x, 0, -0.030), close=False)
        for y in (1.12, 1.46):
            lathe(g.mat("iron"), [(0.0, 0.007), (0.008, 0.006), (0.010, 0.0)], 8, IRON, (x, y, 0.0035), rot((1, 0, 0), math.pi / 2), close=False)
    g.mat("painted_steel")
    W, H, y0 = 1.30, 0.52, 1.03
    nx, ny = 26, 11
    rnd = np.random.default_rng(8)
    dents = [(rnd.uniform(-0.6, 0.6), rnd.uniform(0.05, 0.47), rnd.uniform(0.010, 0.022)) for _ in range(7)]
    def sheet(z, sgn, col):
        s0 = len(g.f)
        ids = []
        for j in range(ny + 1):
            for i in range(nx + 1):
                x, y = -W / 2 + W * i / nx, H * j / ny
                d = sum(-0.006 * math.exp(-((x - a) ** 2 + (y - b) ** 2) / (2 * r * r)) for a, b, r in dents)
                ids.append(g.vert((x, y0 + y, z + d + 0.004 * math.sin(x * 2.1)), col(x, y)))
        for j in range(ny):
            for i in range(nx):
                a = j * (nx + 1) + i
                q = (ids[a], ids[a + 1], ids[a + nx + 2], ids[a + nx + 1])
                g.face(q, [(k * 0.05, l * 0.05) for k, l in ((i, j), (i + 1, j), (i + 1, j + 1), (i, j + 1))])
        g.turn(s0, (0, 0, sgn))
    sheet(0.0, 1, lambda x, y: worn(S(0.90, 0.90, 0.88), 0.18 + 0.35 * smooth(0.45, 0.62, abs(x))))
    sheet(-0.003, -1, lambda x, y: worn(S(0.50, 0.50, 0.49), 0.4))
    out.append(build("nevtabla", g, 50.0))
    return out


def vadkerites():
    out = []
    g = Geo()
    H = 1.85
    pole(g, [(0, -0.4, 0), (0.012, 0.9, 0.0), (0, H + 0.12, 0)], 0.058, 0.046, PEEL, 3, 9)
    out.append(build("vadoszlop", post_only(), 50.0))
    wire = S(0.50, 0.50, 0.47)

    def w(a, b, r=0.0016, sag=0.0):
        a, b = np.asarray(a, float), np.asarray(b, float)
        n = 4 if sag else 1
        tube(g.mat("wire"), [a + (b - a) * i / n - np.array([0, sag * 4 * (i / n) * (1 - i / n), 0]) for i in range(n + 1)], r, 3, wire, caps=None)
    ys = [0.06, 0.18, 0.30, 0.43, 0.57, 0.73, 0.91, 1.11, 1.33, 1.57, H - 0.02]
    for i, y in enumerate(ys):
        w((0, y, 0.048), (2.5, y, 0.048), 0.0022 if i in (0, 10) else 0.0016)
    for i in range(16):
        x = 0.10 + i * 0.155
        w((x, ys[0], 0.0495), (x, ys[-1], 0.0495))
    w((0, H + 0.08, 0.05), (2.5, H + 0.08, 0.05), 0.0022, 0.0)
    out.append(build("vadkerites", g, 50.0))
    g = Geo()
    W = 1.58
    for a, b in (((0.04, 0.12, 0), (0.04, H, 0)), ((W - 0.04, 0.12, 0), (W - 0.04, H, 0)), ((0.04, 0.16, 0), (W - 0.04, 0.16, 0)), ((0.04, H - 0.05, 0), (W - 0.04, H - 0.05, 0)), ((0.04, 1.0, 0), (W - 0.04, 1.0, 0))):
        beam(g, a, b, 0.09, 0.045, (0, 0, 1) if a[0] == b[0] else (0, 1, 0), a[1] + b[0], PEEL)
    beam(g, (0.07, 0.20, -0.036), (W - 0.07, 0.96, -0.036), 0.075, 0.028, unit((-0.76, W, 0)), 5, PEEL)
    for y in ys[1:-1]:
        w((0.04, y, 0.026), (W - 0.04, y, 0.026))
    for i in range(9):
        w((0.15 + i * 0.16, 0.16, 0.0275), (0.15 + i * 0.16, H - 0.05, 0.0275))
    for y in (0.40, 1.50):
        tube(g.mat("iron"), [(-0.05, y, 0.030), (0.62, y, 0.030)], [0.017, 0.008], 6, IRON, ry=0.0035, up=(0, 0, 1))
    out.append(build("vadkapu", g, 50.0))
    # a tin sign, blank; its words are set in the game
    g = Geo()
    box(g.mat("painted_steel"), (0, 0, 0), (0.60, 0.32, 0.004), 0.001, None, lambda l, p: worn(S(0.11, 0.10, 0.10), 0.12))
    box(g.mat("painted_steel"), (0, 0, 0.0012), (0.572, 0.292, 0.004), 0.0005, None, lambda l, p: worn(S(0.87, 0.78, 0.30), 0.12))
    for x in (-0.27, 0.27):
        for y in (-0.13, 0.13):
            lathe(g.mat("iron"), [(0.0, 0.006), (0.007, 0.005), (0.009, 0.0)], 8, IRON, (x, y, 0.002), rot((1, 0, 0), math.pi / 2), close=False)
    out.append(build("tabla_bádog".replace("á", "a"), g, 45.0))
    # the padlock and its chain
    g = Geo()
    box(g.mat("arany"), (0, -0.065, 0), (0.062, 0.058, 0.024), 0.006, None, S(0.60, 0.45, 0.20))
    tube(g.mat("steel"), [(-0.020, -0.045, 0), (-0.020, -0.008, 0), (-0.014, 0.012, 0), (0.0, 0.019, 0), (0.014, 0.012, 0), (0.020, -0.008, 0), (0.020, -0.045, 0)], 0.0055, 8, S(0.62, 0.62, 0.60), caps="flat")
    box(g.mat("black"), (0, -0.070, 0.0125), (0.006, 0.018, 0.001), 0.0, None, S(0.02, 0.02, 0.02))
    for i in range(13):
        a = TAU * i / 13
        c = np.array([math.sin(a) * 0.085, 0.005 + 0.012 * math.cos(a), -0.045 + math.cos(a) * 0.052])
        d = unit(np.array([math.cos(a) * 0.085, -0.012 * math.sin(a), -math.sin(a) * 0.052]))
        u = unit(np.cross(d, (0, 1, 0))) if i % 2 else np.array([0, 1.0, 0])
        tube(g.mat("steel"), [c + d * math.cos(t) * 0.022 + u * math.sin(t) * 0.012 for t in np.linspace(0, TAU, 12, endpoint=False)], 0.0036, 5, S(0.55, 0.54, 0.52), closed=True)
    out.append(build("lakat", g, 50.0))
    return out


def rakas():
    g = Geo()
    rnd = np.random.default_rng(9)
    L = 2.6
    for i, z in enumerate((-0.8, 0.8)):
        pole(g, [(-1.15, 0.05, z), (1.15, 0.05, z)], 0.060, 0.055, GREY, i, 8)
    y = 0.10
    prev = []
    for row in range(4):
        n = 6 - row
        cur = []
        x = -0.92 + row * 0.165
        for i in range(n):
            r = rnd.uniform(0.145, 0.185)
            cx = x + 0.17
            cy = y + r if not prev else max([py + math.sqrt(max(0.0, (pr + r) ** 2 - (px - cx) ** 2)) for px, py, pr in prev if abs(px - cx) < pr + r] or [y + r])
            shed.log(g, (cx, cy, rnd.uniform(-0.10, 0.10)), r, L * rnd.uniform(0.96, 1.03), row * 17 + i * 3.3 + 1, 0)
            cur.append((cx, cy, r))
            x += 0.335
        prev = cur
    for s in (-1, 1):
        for z in (-0.75, 0.75):
            pole(g, [(s * 1.12, -0.25, z), (s * 1.16, 1.05, z)], 0.045, 0.038, PEEL, s + z, 8)
    return [build("rakas", g, 45.0)]


def utjelzo():
    out = []
    g = Geo()
    pole(g, [(0, -0.4, 0), (0.01, 0.9, 0.005), (0, 2.02, 0)], 0.062, 0.050, PEEL, 4, 11)
    lathe(g.mat("lemez"), [(0.0, 2.10), (0.075, 2.04), (0.078, 2.03), (0.0, 2.035)], 14, worn(mul(TIN, 0.9), 0.4), close=False)
    for i in range(11):
        a = i * 0.57
        blob(g.mat("ko"), (math.cos(a) * 0.16, 0.0, math.sin(a) * 0.16), (0.075, 0.055, 0.065), mul(S(0.58, 0.55, 0.49), 0.8 + 0.3 * (i % 3) / 2), rot((0, 1, 0), i), 8, 5, 0.2, seed=i)
    out.append(build("utjelzo", g, 50.0))
    g = Geo()
    L, h, t = 0.92, 0.088, 0.013
    poly = [(-0.12, -h), (L - 0.11, -h), (L, 0.0), (L - 0.11, h), (-0.12, h), (-0.085, 0.02), (-0.105, -0.03)]
    wood = lambda p: mul(S(0.60, 0.50, 0.36), 0.86 + 0.26 * fbm((p[0] * 1.2, p[1] * 16, 0), 1.4, 3))
    for s in (1, -1):
        s0 = len(g.f)
        n = 8
        # strips along the board, so that the grain has something to hold on to
        for i in range(n):
            x0, x1 = -0.09 + (L - 0.02) * i / n, -0.09 + (L - 0.02) * (i + 1) / n
            f = lambda x: h
            q = [(x0, -f(x0)), (x1, -f(x1)), (x1, f(x1)), (x0, f(x0))]
            g.mat("beam").face([g.vert((a, b, s * t), wood((a, b))) for a, b in q], q)
        q = [(L - 0.11, -h), (L - 0.0225, -h * 0.2), (L - 0.0225, h * 0.2), (L - 0.11, h)]
        g.face([g.vert((a, b, s * t), wood((a, b))) for a, b in q], q)
        g.turn(s0, (0, 0, s))
    s0 = len(g.f)
    edge = [(-0.09, -h), (L - 0.11, -h), (L - 0.0225, -h * 0.2), (L - 0.0225, h * 0.2), (L - 0.11, h), (-0.09, h)]
    for i in range(6):
        a, b = edge[i], edge[(i + 1) % 6]
        g.face([g.vert((a[0], a[1], t), mul(PEEL, 0.75)), g.vert((b[0], b[1], t), mul(PEEL, 0.75)), g.vert((b[0], b[1], -t), mul(PEEL, 0.75)), g.vert((a[0], a[1], -t), mul(PEEL, 0.75))], [(a[0], 0), (b[0], 0), (b[0], 0.03), (a[0], 0.03)])
    g.turn(s0, lambda m: m - np.array([L / 2, 0, 0]))
    out.append(build("utjelzo_nyil", g, 40.0))
    return out


def megallo():
    """The bus stop: three walls of boards, a tin roof, a bench, the timetable of a bus that comes no more."""
    g = Geo()
    W, D, H = 1.45, 0.72, 2.05
    rnd = np.random.default_rng(6)
    paint = S(0.36, 0.47, 0.42)
    for x in (-W, W):
        beam(g, (x, -0.2, -D), (x, H - 0.16, -D), 0.09, 0.09, (1, 0, 0), x, GREY)
        beam(g, (x, -0.2, D), (x, H + 0.06, D), 0.09, 0.09, (1, 0, 0), x + 1, GREY)
    for z, y in ((-D, H - 0.14), (D, H + 0.08)):
        beam(g, (-W - 0.16, y, z), (W + 0.16, y, z), 0.10, 0.07, (0, 1, 0), z, GREY)
    for Q, w in ((Plane((-W + 0.03, 0.06, -D), (1, 0, 0)), 2 * W - 0.06), (Plane((-W, 0.06, D - 0.03), (0, 0, -1)), 2 * D - 0.06), (Plane((W, 0.06, -D + 0.03), (0, 0, 1)), 2 * D - 0.06)):
        m = int(w / 0.15)
        for i in range(m):
            board(g.mat("fal"), Q((i + 0.5) * w / m, 0, 0), Q((i + 0.5) * w / m, 1.78, 0), w / m - 0.006, 0.020, Q.x, lambda q, x, p, k=rnd.uniform(0.85, 1.1): worn(mul(paint, k * (0.9 + 0.15 * fbm(p, 4))), 0.35 + 0.4 * smooth(0.5, 0.0, p[1])), 0.003, 2, 0.003, i)
        for y in (0.20, 1.55):
            beam(g, Q(0, y, -0.034), Q(w, y, -0.034), 0.07, 0.045, (0, 1, 0), y, GREY)
    # corrugated tin
    n = 60
    for s in (1, -1):
        s0 = len(g.f)
        rows = []
        for j, (y, z) in enumerate(((H + 0.150, D + 0.30), (H + 0.035, 0.0), (H - 0.085, -D - 0.22))):
            rows.append([g.mat("lemez").vert((-W - 0.25 + (2 * W + 0.5) * i / n, y + 0.011 * math.cos(i * math.pi) - 0.003 * (s < 0), z), worn(mul(S(0.46, 0.33, 0.27) if fbm((i * 0.09, z, 0), 1.5, 4) > 0.15 else mul(TIN, 0.9), 0.85 + 0.25 * fbm((i * 0.05, z, 1), 3)), 0.30)) for i in range(n + 1)])
        for j in range(2):
            for i in range(n):
                g.face((rows[j][i], rows[j][i + 1], rows[j + 1][i + 1], rows[j + 1][i]), [((i + a) * 0.056, (j + b) * 0.9) for a, b in ((0, 0), (1, 0), (1, 1), (0, 1))])
        g.turn(s0, (0, s, 0))
    for i in range(3):
        beam(g, (-W + 0.08, 0.42, -D + 0.13 + i * 0.115), (W - 0.08, 0.42, -D + 0.13 + i * 0.115), 0.10, 0.032, (0, 0, 1), i, LARCH)
    for x in (-1.0, 0.0, 1.0):
        beam(g, (x, 0.0, -D + 0.24), (x, 0.40, -D + 0.24), 0.30, 0.05, (0, 0, 1), x, GREY)
    # the timetable behind glass, the round sign on its pole
    box(g.mat("painted"), (0.55, 1.22, -D + 0.022), (0.44, 0.58, 0.020), 0.004, None, S(0.62, 0.58, 0.48))
    box(g.mat("card"), (0.55, 1.22, -D + 0.034), (0.37, 0.51, 0.003), 0.0, None, S(0.84, 0.80, 0.68))
    for i in range(9):
        for c, w in ((-0.10, 0.12), (0.07, 0.09)):
            box(g.mat("card"), (0.55 + c, 1.40 - i * 0.045, -D + 0.036), (w * rnd.uniform(0.6, 1.0), 0.008, 0.001), 0.0, None, S(0.24, 0.22, 0.24))
    tube(g.mat("painted_steel"), [(W + 0.75, -0.3, D + 0.2), (W + 0.75, 2.35, D + 0.2)], 0.024, 10, lambda i, k, p: worn(S(0.80, 0.78, 0.72) if int(p[1] / 0.33) % 2 else S(0.62, 0.14, 0.10), 0.3), caps="flat")
    M = rot((1, 0, 0), math.pi / 2)
    c = np.array([W + 0.75, 2.10, D + 0.226])
    lathe(g.mat("painted_steel"), [(0.0, 0.005), (0.150, 0.005), (0.152, 0.004), (0.200, 0.004), (0.205, 0.0), (0.200, -0.004), (0.0, -0.004)], 36, lambda t, k, p: worn(S(0.86, 0.76, 0.22) if k < 2 else S(0.10, 0.10, 0.10), 0.25), c, M, close=False)
    # a bus on it, of four strokes of paint
    for a, b, w, h in ((0, 0.012, 0.19, 0.085), (0, 0.030, 0.155, 0.030)):
        box(g.mat("painted_steel"), c + (a, b, 0.006 + 0.001 * (h < 0.05)), (w, h, 0.0015), 0.0, None, S(0.10, 0.10, 0.10) if h > 0.05 else S(0.86, 0.76, 0.22))
    for x in (-0.055, 0.055):
        lathe(g.mat("painted_steel"), [(0.0, 0.008), (0.019, 0.008), (0.019, 0.004)], 14, S(0.10, 0.10, 0.10), c + (x, -0.034, 0), M, close=False)
    return [build("megallo", g, 45.0)]


def kilato():
    """Four larch trunks, two landings, a shingled cap; from up there you see the whole valley."""
    g = Geo()
    H = 5.2
    A0, A1 = 1.45, 0.98
    rnd = np.random.default_rng(12)
    P = lambda sx, sz, y: np.array([sx * (A0 + (A1 - A0) * y / (H + 2.1)), y, sz * (A0 + (A1 - A0) * y / (H + 2.1))])
    C = [(-1, -1), (1, -1), (1, 1), (-1, 1)]
    for i, (sx, sz) in enumerate(C):
        pole(g, [P(sx, sz, -0.4), P(sx, sz, 3.0) + (0.012, 0, 0.01), P(sx, sz, H + 2.05)], 0.115, 0.080, PEEL, i, 12)
        box(g.mat("ko"), P(sx, sz, 0) + (0, 0.02, 0), (0.46, 0.34, 0.46), 0.03, None, lambda l, p: mix(mul(S(0.60, 0.57, 0.51), 0.9 + 0.2 * fbm(p, 4)), MOSS, 0.4 * smooth(0.0, 0.5, fbm(p, 3))))
    for i in range(4):
        a, b = C[i], C[(i + 1) % 4]
        for y0, y1 in ((0.35, 2.45), (2.75, 4.75)):
            if i == 2 and y0 < 1:
                continue
            pole(g, [P(*a, y0), P(*b, y1)], 0.050, 0.044, PEEL, i + y0, 8)
            pole(g, [P(*b, y0), P(*a, y1)], 0.050, 0.044, mul(PEEL, 0.92), i + y0 + 4, 8)
        for y in (2.55, H - 0.13):
            pole(g, [P(*a, y) + (P(*a, y) - P(*b, y)) * 0.08, P(*b, y) + (P(*b, y) - P(*a, y)) * 0.08], 0.062, 0.058, PEEL, i + y, 9)
        # the rail on top
        for y, r in ((H + 0.42, 0.032), (H + 0.84, 0.042)):
            pole(g, [P(*a, y), P(*b, y)], r, r * 0.94, PEEL, i + y, 8)
        m = 6
        for k in range(1, m):
            q = P(*a, H) + (P(*b, H) - P(*a, H)) * k / m
            if i == 2 and k in (2, 3, 4):
                continue
            pole(g, [q, q + (0, 0.84, 0)], 0.022, 0.020, mul(PEEL, 0.95), i * 7 + k, 6)
    W = A1 + 0.36
    n = 17
    for i in range(n):
        z = -W + (i + 0.5) * 2 * W / n
        x1 = W
        board(g.mat("beam"), (-W, H - 0.02, z), (x1, H - 0.02, z), 2 * W / n - 0.010, 0.040, (0, 0, 1), lambda q, x, p, k=rnd.uniform(0.8, 1.12): mul(GREY, k * (0.86 + 0.28 * fbm((p[0], p[1], p[2] * 12), 1.5, 2))), 0.005, 3, 0.004, i)
    # the cap: shingles in rows up four slopes
    top = np.array([0, H + 3.05, 0])
    R = 1.62
    y0 = H + 1.95
    for i in range(4):
        a = np.array([C[i][0] * R, y0, C[i][1] * R])
        b = np.array([C[(i + 1) % 4][0] * R, y0, C[(i + 1) % 4][1] * R])
        rows = 8
        n_ = unit(np.cross(b - a, top - a))
        n_ = n_ if n_[1] > 0 else -n_
        s0 = len(g.f)
        g.mat("beam").face([g.vert(q - n_ * 0.035, mul(DARK, 0.7)) for q in (a, b, top)], [(0, 0), (3, 0), (1.5, 2)])
        g.turn(s0, -n_)
        for r in range(rows):
            t0, t1 = r / rows, (r + 1.35) / rows
            p0, p1 = a + (top - a) * t0, b + (top - b) * t0
            q0, q1 = a + (top - a) * min(t1, 1), b + (top - b) * min(t1, 1)
            m = max(1, int(np.linalg.norm(p1 - p0) / 0.135))
            for k in range(m):
                u0, u1 = k / m, (k + 1) / m
                A_, B_ = p0 + (p1 - p0) * (u0 + 0.03 / m), p0 + (p1 - p0) * (u1 - 0.03 / m)
                D_, C_ = q0 + (q1 - q0) * (u0 + 0.03 / m), q0 + (q1 - q0) * (u1 - 0.03 / m)
                c = mix(mul(mix(GREY, DARK, rnd.random() * 0.7), rnd.uniform(0.8, 1.15)), MOSS, 0.55 * rnd.random() ** 2)
                j = unit(p0 - q0) * rnd.uniform(-0.018, 0.018)
                f = [A_ + n_ * 0.030 + j, B_ + n_ * 0.030 + j, C_ + n_ * 0.002, D_ + n_ * 0.002]
                s0 = len(g.f)
                ids = [g.vert(x, c) for x in f]
                g.face(ids, [(0, 0), (0, 0.13), (0.3, 0.13), (0.3, 0)])
                g.turn(s0, n_)
                s0 = len(g.f)
                lo = [g.vert(f[0] - n_ * 0.022, mul(c, 0.55)), g.vert(f[1] - n_ * 0.022, mul(c, 0.55))]
                g.face((lo[0], lo[1], g.vert(f[1], mul(c, 0.7)), g.vert(f[0], mul(c, 0.7))), [(0, 0), (0.13, 0), (0.13, 0.02), (0, 0.02)])
                g.turn(s0, unit(p0 - q0))
        pole(g, [a, a + (top - a) * 0.5, top], 0.040, 0.034, mul(DARK, 1.1), i, 7)
        pole(g, [a, b], 0.040, 0.038, PEEL, i + 5, 8)
    rod(g.mat("iron"), top, top + (0, 0.62, 0), 0.010, None, 8, IRON)
    # a snail for a weathercock
    v = top + (0, 0.50, 0)
    sp = [v + (math.cos(t) * (0.012 + 0.011 * t) - 0.03, math.sin(t) * (0.012 + 0.011 * t) + 0.12, 0) for t in np.linspace(0, 13.2, 70)]
    tube(g.mat("lemez"), sp, 0.012, 6, S(0.50, 0.28, 0.17), caps="round")
    tube(g, spline([sp[-1] + (0.0, -0.10, 0), v + (-0.05, -0.02, 0), v + (0.10, -0.02, 0), v + (0.20, 0.05, 0), v + (0.25, 0.13, 0)], 18), 0.014, 7, S(0.50, 0.28, 0.17), caps="round")
    for dx in (0.0, 0.04):
        tube(g, [v + (0.245, 0.12, 0), v + (0.27 + dx, 0.21, 0)], 0.006, 5, S(0.50, 0.28, 0.17), caps="round")
    # the ladder
    foot, head = np.array([0, -0.1, A0 + 1.05]), np.array([0, H + 0.90, A1 + 0.20])
    for s in (-1, 1):
        pole(g, [foot + (s * 0.26, 0, 0), (foot + head) / 2 + (s * 0.25, 0, 0.01), head + (s * 0.24, 0, 0)], 0.045, 0.038, PEEL, s, 9)
    m = 19
    for i in range(m):
        c = foot + (head - foot) * ((i + 0.9) / (m + 1.2))
        pole(g, [c + (-0.31, 0.003 * (-1) ** i, 0.040), c + (0.31, 0, 0.040)], 0.024, 0.022, mul(PEEL, 0.95), i, 7)
    return [build("kilato", g, 50.0)]


ALL = [gemeskut, boglya, kaptar, madarijeszto, karam, pallo, ladik, nadkup, leshely, gem, beka, magasles, vadkerites, villany, rakas, utjelzo, megallo, kilato]


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    done = []
    for fn in ALL:
        if not ONLY or fn.__name__ in ONLY:
            done += fn()
    for o in done:
        if o.name not in ("gem_szarny", "vadkerites", "lakat"):
            bake_ao([o], 0.8, 16, 0.05 if o.name == "beka" else 0.12 if o.name.startswith("gem") and o.name != "gemeskut" else 0.4, 0.25)
    for o in done:
        print("part %-14s %6d tris  %s" % (o.name, tris(o), [m.name for m in o.data.materials]))
    export(OUT, done)
    print("exported", OUT)


if __name__ == "__main__":
    main()
