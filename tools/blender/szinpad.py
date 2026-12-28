"""Csigaszedő: the stage of the Snail Festival, modelled in Blender and exported to one GLB.

  blender -b --factory-startup --python tools/blender/szinpad.py -- assets/props/szinpad.glb [part ...]

  szinpad        the stage once the village has mended it: its middle on the ground at the origin, the
                 audience at +z; the boards' top is at y 0.62, the steps are at the left front
  szinpad_egok   the bulbs along its gable and round the medallion
  szinpad_regi   what was left of it by now: nobody has touched it since 1987
  emelveny       the podium for the Golden Snail; its cushion's top is at y 0.80
  mikrofon       the old microphone on its stand;  hangfal  a loudspeaker
  loca           a bench for the audience, 1.9 m along x
  zaszlo_a/b/c/d pennants hanging from the origin, facing +z

Materials are named as in scripts/gear.gd; metres, y up.
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy  # noqa: E402
import numpy as np  # noqa: E402
import shed  # noqa: E402
from epulet import MOSS  # noqa: E402
from felvasarlo_bent import lath  # noqa: E402
from pics import picture, sticker  # noqa: E402
from shapes import S, TAU, Geo, bake_ao, box, build, export, fbm, lathe, loft, mix, mul, rod, rot, smooth, spline, tris, tube, unit, worn  # noqa: E402
from soft import curtain, cushion, fringe, sheet  # noqa: E402

ARGS = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
OUT = ARGS[0] if ARGS else "szinpad.glb"
ONLY = ARGS[1:]

RED = S(0.63, 0.13, 0.10)
CREAM = S(0.90, 0.84, 0.70)
NAVY = S(0.105, 0.165, 0.335)
WHITE = S(0.91, 0.895, 0.85)
GOLD = S(0.86, 0.60, 0.16)
NIGHT = S(0.13, 0.17, 0.35)
NEW = S(0.70, 0.54, 0.35)               # a fresh board among the old ones
OLD = S(0.50, 0.44, 0.36)
GREY = S(0.40, 0.365, 0.315)
DARK = S(0.27, 0.235, 0.195)
IRON = S(0.22, 0.17, 0.14)

W, ZF, ZB = 2.86, 1.42, -1.62           # the posts
DX, D0, D1 = 3.05, -1.80, 1.62          # the boards' edges
DECK = 0.62
BEAM = 2.86                             # the middle of the beams on the posts
EAVE, TOP = 3.36, 4.04                  # half the roof's width, its ridge
RAKE = (TOP - 2.80) / EAVE              # how fast the roof falls
KEP = (-2.30, 0.80, 2.30, 2.7167)       # the painted boards


def rng(seed):
    return np.random.default_rng(seed)


def painted(c, seed=0.0, wear=0.25):
    """Paint on boards that stand outdoors, rubbed off towards the ground."""
    def col(*a):
        p = a[-1]
        return worn(mul(c, 0.92 + 0.13 * fbm((p[0] * 5, p[1] * 2, p[2] * 5), 1.4, seed)), wear * (0.55 + 0.9 * smooth(0.6, 0.0, p[1])) * (0.6 + 0.7 * fbm(p, 6, seed + 3)))
    return col


def old(c=GREY, seed=0.0, moss=0.35):
    def col(*a):
        p = a[-1]
        return mix(mul(c, 0.84 + 0.30 * fbm((p[0] * 7, p[1] * 7, p[2] * 7), 1.3, seed)), MOSS, moss * smooth(0.0, 0.45, fbm(p, 3.5, seed + 2)))
    return col


def beam(g, a, b, w, t, side, seed, base=OLD, n=2, warp=0.0):
    shed.beam(g.mat("beam"), a, b, w, t, side, seed, base, n, warp)


def stamp(g, q, M=None, t=(0, 0, 0), k=1.0, tint=None):
    """Sets a finished piece q (a Geo) into g: turned by M, moved by t, its colours times k or through tint."""
    M = np.eye(3) if M is None else np.asarray(M, float)
    t = np.asarray(t, float)
    o, f0 = len(g.v), len(g.f)
    for p, c in zip(q.v, q.c):
        p = M @ np.asarray(p) + t
        c = tint(p, c) if tint else (c[0] * k, c[1] * k, c[2] * k, c[3])
        g.vert(p, c)
    for i, (f, m, uv) in enumerate(zip(q.f, q.m, q.uv)):
        g.mat(q.mats[m]).face([o + a for a in f], uv)
        if i in q.set:
            g.set[f0 + i] = True


def bare(c, seed=0.0, left=0.35, moss=0.35):
    """Wood gone grey with rags of its old paint c."""
    grey = old(GREY, seed, moss)

    def col(*a):
        p = a[-1]
        return mix(grey(p), mul(c, 0.85), left * 1.9 * smooth(0.05, 0.35, fbm((p[0] * 6, p[1] * 4, p[2] * 6), 1.4, seed + 5)))
    return col


def plank(h, y0, y1, c, seed=0.0, t=0.020, wear=0.25, ruined=False):
    """One board of a row, 2h wide from y0 to y1, its front face at z = 0."""
    g = Geo()
    ys = np.linspace(y0, y1, 3)
    poly = [(h, y) for y in ys] + [(-h, y) for y in ys[::-1]]
    shed.slab(g.mat("beam" if ruined else "fal"), poly, -t, 0.0, bare(c, seed) if ruined else painted(c, seed, wear), 0.0018)
    return g


# ------------------------------------------------------------------ what both states share

def stones(g, seed, moss=0.4):
    r = rng(seed)
    for z in (ZB, 0.0, ZF):
        for x in (-2.78, -0.95, 0.95, 2.78):
            box(g.mat("ko"), (x + r.uniform(-0.03, 0.03), -0.11, z), (0.36 * r.uniform(0.9, 1.1), 0.52, 0.32 * r.uniform(0.9, 1.1)), 0.035, rot((0, 1, 0), r.uniform(-0.12, 0.12)),
                lambda l, p, k=r.uniform(0.85, 1.08): mix(mul(S(0.60, 0.57, 0.51), k * (0.88 + 0.22 * fbm(p, 4))), MOSS, moss * smooth(0.0, 0.5, fbm(p, 3))))


# how thick a post is where, its colour, and whether it is square there or came off the lathe
POST = [(0.62, 0.094, 0, 1), (1.02, 0.094, 0, 1), (1.05, 0.066, 0, 0), (1.09, 0.078, 1, 0), (1.13, 0.078, 1, 0), (1.17, 0.056, 0, 0), (1.24, 0.069, 0, 0), (1.38, 0.074, 0, 0), (1.70, 0.066, 0, 0), (1.95, 0.057, 0, 0), (2.06, 0.052, 0, 0),
        (2.10, 0.068, 2, 0), (2.14, 0.068, 2, 0), (2.18, 0.052, 0, 0), (2.22, 0.062, 0, 0), (2.27, 0.094, 0, 1), (2.80, 0.094, 0, 1)]


def carved(g, x, z, top=2.79, seed=0.0, wear=0.22, lean=(0, 0), only=None, ruined=False):
    """A white porch post, square where the rail and the beam meet it and turned between. only: broken off at that height."""
    tone = {0: WHITE, 1: RED, 2: NAVY}
    pts = [(-0.45, 0.094, 0, 1), (0.62, 0.094, 0, 1)] + [p for p in POST if p[0] > 0.62 and p[0] < (only or 9)]
    loops, cols = [], []
    away = lambda t: math.copysign(abs(t) ** 0.16, t)       # (a circle, blown up into a square with soft corners)
    ang = [TAU * (i + 0.5) / 16 for i in range(16)]
    for i, (y, r, c, sq) in enumerate(pts):
        ring = [(r * away(math.cos(t)) * 0.985, r * away(math.sin(t)) * 0.985) if sq else (r * math.cos(t), r * math.sin(t)) for t in ang]
        q = [(x + a + lean[0] * y, min(y, top), z - b + lean[1] * y) for a, b in ring]
        loops += [q, q]                                     # twice: a new colour begins with a sharp line
        cols += [tone[pts[max(0, i - 1)][2]], tone[c]]
    col = lambda p, i, k: worn(mul(cols[i], 0.90 + 0.16 * fbm((p[0] * 6, p[1] * 3, p[2] * 6), 1.5, seed)), min(1.0, wear * (0.7 + 0.9 * fbm(p, 9, seed + 1) + (0.5 if k % 2 else 0.0)))) if pts[i // 2][0] > 0.6 else mul(S(0.36, 0.29, 0.22), 0.9 + 0.2 * fbm(p, 5, seed))
    if ruined:
        rag = [bare(c, seed + 0.1, 0.42, 0.25) for c in cols]
        col = lambda p, i, k: rag[i](p)
    if only:                                                # splintered
        r = rng(int(seed * 10) + 3)
        last = loops[-1]
        loops.append([(p[0] + r.uniform(-0.012, 0.012), p[1] + r.uniform(0.02, 0.20), p[2] + r.uniform(-0.012, 0.012)) for p in last])
        cols.append(NEW)
        pts.append((only, 0, 0, 0))
        base = col
        col = lambda p, i, k: mul(S(0.62, 0.50, 0.35), 0.8 + 0.3 * fbm(p, 14, seed)) if i == len(loops) - 1 else base(p, i, k)
    loft(g.mat("beam" if ruined else "painted"), loops, col, True, (False, True))


def backwall(g, keep=None, fade=1.0, seed=1.0):
    """The painted boards: seven planks one over the other. keep: {row: (from, to, turn about its nailed end, drop)}."""
    x0, y0, x1, y1 = KEP
    rows = 7
    r = rng(int(seed))
    for i in range(rows):
        a, b, ang, drop = 0.0, 1.0, 0.0, 0.0
        if keep is not None:
            if i not in keep:
                continue
            a, b, ang, drop = keep[i]
        t1, t0 = y1 - (y1 - y0) * i / rows - 0.0006, y1 - (y1 - y0) * (i + 1) / rows + 0.0006
        dz = r.uniform(-0.003, 0.003)
        n0, f0 = len(g.v), len(g.f)
        n = 8
        lo = lambda u: (x0 + (x1 - x0) * u)
        tone = lambda u, v: tuple(np.array([1.0, 0.97, 0.92]) * fade * (0.94 + 0.10 * fbm((u * 9, i * 1.7, v), 1.6, seed)) ** (1.0 if fade > 0.9 else 2.2)) if fade > 0.9 else tuple(np.array([0.60, 0.56, 0.50]) * (0.62 + 0.55 * fbm((u * 7, i * 1.3 + v, 0), 1.7, seed)))
        ids = [[g.mat("szinpad_kep").vert((lo(a + (b - a) * k / n), t0 if v == 0 else t1, dz + 0.0022 * math.sin(k * 1.9 + i)), tone(a + (b - a) * k / n, v)) for v in (0, 1)] for k in range(n + 1)]
        for k in range(n):
            u = [a + (b - a) * q / n for q in (k, k + 1)]
            va, vb = 1 - (i + 1) / rows, 1 - i / rows
            g.face((ids[k][0], ids[k + 1][0], ids[k + 1][1], ids[k][1]), [(u[0], va), (u[1], va), (u[1], vb), (u[0], vb)])
        g.turn(f0, (0, 0, 1))
        # the plank behind the paint
        c = GREY if keep is not None else OLD
        lath(g.mat("deszka"), (lo(a), (t0 + t1) / 2, -0.0185), (lo(b), (t0 + t1) / 2, -0.0185), t1 - t0, 0.021, (0, 1, 0), old(c, i + seed, 0.15))
        if ang or drop:
            p = np.array([lo(a) + 0.05 if ang < 0 else lo(b) - 0.05, (t0 + t1) / 2, 0.0])
            M = rot((0, 0, 1), ang)
            g.move(M, p - M @ p + (0, -drop, 0.012), n0)
        elif keep is None:
            for q in (0.04, 0.5, 0.96):
                for yy in (t0 + 0.05, t1 - 0.05):
                    lathe(g.mat("iron"), [(0.0, 0.003), (0.006, 0.002), (0.007, 0.0)], 7, IRON, (lo(q), yy, dz + 0.002), rot((1, 0, 0), math.pi / 2), close=False)
    # what they are nailed to
    for x in (x0 + 0.05, 0.0, x1 - 0.05):
        beam(g, (x, 0.60, -0.055), (x, BEAM - 0.07, -0.055), 0.085, 0.060, (1, 0, 0), x + seed, GREY if keep is not None else OLD)


def snail(g, at, k=1.0, z=0.0, col=GOLD):
    """The Golden Snail in relief, facing right: a coil on a creeping foot."""
    at = np.asarray(at, float)
    P = lambda x, y, d=0.0: at + np.array([x * k, y * k, z + d * k])
    n = 74
    th = np.linspace(0.0, 2.55 * TAU, n)
    r = 0.020 + 0.170 * (th / th[-1]) ** 1.35
    wide = 0.012 + 0.052 * (th / th[-1]) ** 1.15
    lit = lambda i, j, p: mul(mix(col, S(0.98, 0.84, 0.46), 0.5 + 0.5 * math.sin(i * 1.05)), 0.94 + 0.12 * fbm(p, 9))
    coil = [P(-0.045 - math.cos(t - 0.5) * q, 0.165 + math.sin(t - 0.5) * q, 0.030 + 0.030 * (1 - t / th[-1])) for t, q in zip(th, r)]
    tube(g.mat("arany"), coil, list(wide * k), 9, lit, ry=list(wide * 0.75 * k), up=(0, 0, 1))
    foot = spline([P(-0.33, -0.045, 0.012), P(-0.16, -0.040, 0.020), P(0.06, -0.030, 0.026), P(0.20, 0.010, 0.030), P(0.265, 0.110, 0.034), P(0.285, 0.215, 0.036)], 26)
    f = np.linspace(0, 1, 26)
    rr = (0.008 + 0.046 * np.sin(np.clip(f * 1.12, 0, 1) * math.pi * 0.62) ** 0.8) * k
    body = lambda i, j, p: mul(S(0.93, 0.76, 0.42), 0.92 + 0.14 * fbm(p, 12))
    tube(g, foot, list(rr), 9, body, ry=list(rr * 0.75), up=(0, 0, 1))
    for dx, dy in ((0.060, 0.135), (-0.010, 0.150)):
        tube(g, spline([P(0.285 + dx * 0.15, 0.225, 0.036), P(0.285 + dx * 0.7, 0.225 + dy * 0.55, 0.036), P(0.285 + dx, 0.225 + dy, 0.036)], 7), 0.0095 * k, 7, body)
        lathe(g, [(0.0, -0.019 * k), (0.014 * k, -0.012 * k), (0.019 * k, 0.0), (0.014 * k, 0.012 * k), (0.0, 0.019 * k)], 10, body, P(0.285 + dx, 0.232 + dy, 0.036), close=False)


def fan(g, at, R, seed=0, n=13):
    """A half round of bunting hung by its straight edge: navy with stars, white, red, gathered in the middle."""
    at = np.asarray(at, float)
    vs = [0.0, 0.10, 0.24, 0.375, 0.380, 0.52, 0.675, 0.680, 0.84, 0.985, 1.0]
    r = rng(int(seed * 17) + 3)
    ph = r.uniform(0, TAU)

    def cloth(u, v):
        k = vs[int(round(v * (len(vs) - 1)))]
        a = math.pi * (1 - u)
        fold = 1 - abs((u * n) % 1.0 * 2 - 1)                # a pleat: up and down again
        q = R * (0.05 + 0.95 * k) * (1 - 0.018 * (1 - fold) * k)
        return at + (math.cos(a) * q, -math.sin(a) * q * (1 + 0.03 * math.sin(u * math.pi)), 0.012 + (0.010 + 0.040 * k) * fold * (0.75 + 0.25 * math.sin(u * 9 + ph)))

    def tone(p, u, v, sd):
        k = vs[int(round(v * (len(vs) - 1)))]
        c = NAVY if k < 0.378 else WHITE if k < 0.678 else RED
        fold = 1 - abs((u * n) % 1.0 * 2 - 1)
        return mul(c, (0.66 + 0.40 * fold) * (0.95 + 0.08 * math.sin(u * 31 + ph)) * (0.8 if sd < 0 else 1.0))
    sheet(g, cloth, n * 4, len(vs) - 1, tone, 0.0022, "vaszon", close=False)
    for i in range(5):                                      # stars sewn on the blue, each on the back of a fold
        u = (int((i + 0.5) / 5 * n) + 0.5) / n
        a, q = math.pi * (1 - u), R * 0.275
        c = at + (math.cos(a) * q, -math.sin(a) * q, 0.012 + 0.0205 * 1.0 + 0.004)
        star(g, c, R * 0.052, WHITE, "vaszon", a - math.pi / 2)
    lath(g.mat("vaszon"), at + (-R - 0.012, 0.004, 0.010), at + (R + 0.012, 0.004, 0.010), 0.026, 0.012, (0, 1, 0), lambda q, x, p: WHITE, 0.003)


def star(g, c, R, col, mat="painted", turn=0.0, out=0.0):
    """A five-pointed star facing +z; out: how far its middle stands out."""
    c = np.asarray(c, float)
    g.mat(mat)
    pts = [c + (math.cos(math.pi / 2 + turn + TAU * i / 10) * (R if i % 2 == 0 else R * 0.40), math.sin(math.pi / 2 + turn + TAU * i / 10) * (R if i % 2 == 0 else R * 0.40), 0) for i in range(10)]
    f0 = len(g.f)
    for i in range(10):
        a, b = pts[i], pts[(i + 1) % 10]
        k = (1.0 if i % 2 else 0.84) if out else 1.0
        tri = (a, b, c + (0, 0, out))
        g.face([g.vert(p, mul(col, k)) for p in tri], [(p[0], p[1]) for p in tri])
    g.turn(f0, (0, 0, 1))
    if out:                                                 # and its edge
        f0 = len(g.f)
        for i in range(10):
            a, b = pts[i], pts[(i + 1) % 10]
            q = (a, b, b - (0, 0, 0.014), a - (0, 0, 0.014))
            g.face([g.vert(p, mul(col, 0.7)) for p in q], [(p[0], p[1]) for p in q])
            g.turn(len(g.f) - 1, (a + b) / 2 - c)


def rosette(g, at, R=0.155):
    """The ribbon the best in show wins at the fair: blue, white and blue again, and what it was won with."""
    at = np.asarray(at, float)
    for s in (-1, 1):                                       # its two tails, notched
        def tail(u, v, s=s):
            w = 0.074
            x = s * (0.012 + 0.085 * v) + (u - 0.5) * w
            y = -0.05 - 0.40 * v + (0.045 * (1 - abs(u - 0.5) * 2) if v > 0.999 else 0.0)
            return at + (x, y, 0.010 + 0.004 * s + 0.010 * math.sin(v * 5 + s) + 0.006 * math.sin(u * 3))
        sheet(g, tail, 6, 10, lambda p, u, v, sd, s=s: mul(NAVY if s < 0 else S(0.14, 0.24, 0.50), 0.9 + 0.12 * math.sin(v * 7 + s)), 0.002, "vaszon", close=False)
    for r0, r1, n, z, c in ((0.60, 1.0, 26, 0.020, NAVY), (0.44, 0.76, 22, 0.030, WHITE), (0.30, 0.54, 18, 0.038, S(0.14, 0.24, 0.50))):
        m = n * 4
        def ring(u, v, r0=r0, r1=r1, n=n, z=z):
            a = -TAU * u
            f = 1 - abs((u * n) % 1.0 * 2 - 1)
            q = R * (r0 + (r1 - r0) * v) * (1 - 0.03 * (1 - f) * v)
            return at + (math.cos(a) * q, math.sin(a) * q, z + 0.014 * f * v - 0.010 * v)
        f0 = len(g.f)
        sheet(g, ring, m, 3, lambda p, u, v, sd, n=n, c=c: mul(c, 0.68 + 0.38 * (1 - abs((u * n) % 1.0 * 2 - 1))), 0.0016, "vaszon", close=False)
    lathe(g.mat("arany"), [(0.0, 0.012), (0.044, 0.011), (0.052, 0.006), (0.055, 0.0)], 26, GOLD, at + (0, 0, 0.034), rot((1, 0, 0), math.pi / 2), close=False)
    snail(g, at + (0.004, -0.014, 0.046), 0.115)


# ------------------------------------------------------------------ the stage as it is once it's mended

def szinpad():
    g = Geo()
    r = rng(5)
    stones(g, 2)
    # sills and the floor beams' ends, seen from the side
    for z in (ZB, 0.0, ZF):
        beam(g, (-2.98, 0.235, z), (2.98, 0.235, z), 0.15, 0.15, (0, 1, 0), z + 2)
    # the boards of the floor, some of them new
    n = 25
    d = (D1 - D0) / n
    for i in range(n):
        z = D0 + d * (i + 0.5)
        cut = 0.95 * (1 if i % 2 else -1) + r.uniform(-0.1, 0.1)
        for a, b in ((-DX, cut - 0.002), (cut + 0.002, DX)):
            new = r.random() < 0.42
            c = mul(NEW if new else OLD, r.uniform(0.86, 1.10))
            lath(g.mat("deszka"), (a, DECK - 0.0185 + r.uniform(-0.0015, 0.0015), z), (b, DECK - 0.0185, z), d - 0.004, 0.037, (0, 0, 1), lambda q, x, p, c=c, s=i: mul(c, 0.93 + 0.12 * fbm((p[0] * 0.8, 0, p[2] * 9), 1.3, s)), 0.004)
    # white boards all round it, and bunting over those in front
    w = 0.1445
    for i in range(42):
        x = -DX + 0.018 + w * (i + 0.5)
        stamp(g, plank(w / 2 - 0.0015, -0.16 + r.uniform(0, 0.012), 0.520, WHITE, i, wear=0.24), None, (x, 0, D1 - 0.010), r.uniform(0.90, 1.05))
    for i, (x, q) in enumerate(((-2.70, 0.330), (-0.68, 0.405), (0.135, 0.405), (0.95, 0.405), (1.765, 0.405), (2.58, 0.405))):
        fan(g, (x, 0.500, D1 + 0.022), q, i + 1)
    for s in (-1, 1):
        for i in range(23):
            z = D0 + 0.03 + 0.1455 * (i + 0.5)
            lath(g.mat("fal"), (s * (DX - 0.012), -0.16 + r.uniform(0, 0.012), z), (s * (DX - 0.012), 0.585, z), 0.142, 0.020, (0, 0, 1), painted(mul(WHITE, r.uniform(0.9, 1.05)), i, 0.28))
        beam(g, (s * (DX + 0.012), 0.555, D0), (s * (DX + 0.012), 0.555, D1 + 0.012), 0.120, 0.028, (0, 1, 0), s + 4, S(0.74, 0.68, 0.56))
    s0 = len(g.f)
    g.mat("black").face([g.vert(p, S(0.02, 0.022, 0.02)) for p in ((-DX, -0.16, D1 - 0.075), (DX, -0.16, D1 - 0.075), (DX, 0.58, D1 - 0.075), (-DX, 0.58, D1 - 0.075))])
    g.turn(s0, (0, 0, 1))
    # its white edge with a row of studs
    lath(g.mat("fal"), (-DX - 0.02, 0.555, D1 + 0.012), (DX + 0.02, 0.555, D1 + 0.012), 0.128, 0.030, (0, 1, 0), painted(CREAM, 3, 0.16), 0.005)
    for i in range(27):
        x = -2.86 + i * 0.22
        if -2.40 < x < -1.10:
            continue
        lathe(g.mat("painted"), [(0.0, 0.013), (0.014, 0.011), (0.026, 0.005), (0.030, 0.0)], 12, painted((RED, GOLD, NAVY)[i % 3], i, 0.12), (x, 0.555, D1 + 0.027), rot((1, 0, 0), math.pi / 2), close=False)
    # the posts and the beams they carry
    for s in (-1, 1):
        carved(g, s * W, ZF, 2.79, s + 2)
        beam(g, (s * W, -0.35, ZB), (s * W, 2.79, ZB), 0.15, 0.15, (1, 0, 0), s + 5)
        beam(g, (s * W, BEAM, ZB - 0.32), (s * W, BEAM, ZF + 0.40), 0.15, 0.14, (0, 1, 0), s + 6)
    for z, q in ((ZF, 7), (ZB, 8)):
        beam(g, (-EAVE + 0.08, BEAM + 0.005, z), (EAVE - 0.08, BEAM + 0.005, z), 0.15, 0.15, (0, 1, 0), q, OLD, 4)
    # a carved snail coil in each corner under the front beam
    for s in (-1, 1):
        a = np.array([s * (W - 0.085), 2.30, ZF])
        th = np.linspace(0, 1.9 * TAU, 46)
        rr = 0.012 + 0.118 * (th / th[-1]) ** 1.2
        c = a + (-s * 0.215, 0.235, 0)
        coil = [c + (s * math.cos(t + 2.4) * q, math.sin(t + 2.4) * q, 0) for t, q in zip(th, rr)]
        tail = spline([coil[-1], a + (-s * 0.045, 0.18, 0), a + (-s * 0.018, 0.06, 0), a + (0, -0.12, 0)], 12)
        tube(g.mat("painted"), coil + list(tail[1:]), list(0.012 + 0.014 * np.concatenate([th / th[-1], np.linspace(1, 0.7, 11)])), 8, lambda i, k, p: worn(mul(CREAM, 0.95 + 0.1 * fbm(p, 6)), 0.15), ry=0.022, up=(0, 0, 1), square=0.4)
        tube(g, spline([a + (-s * 0.09, 0.475, 0), a + (-s * 0.32, 0.445, 0), a + (-s * 0.60, 0.478, 0)], 12), [0.022 + 0.010 * math.sin(math.pi * i / 11) for i in range(12)], 8, lambda i, k, p: worn(mul(RED, 0.95 + 0.1 * fbm(p, 6)), 0.15), ry=0.020, up=(0, 0, 1), square=0.4)
    # bunting under the beam as well
    m = 7
    w = (2 * W - 0.22) / m
    for i in range(m):
        fan(g, (-W + 0.11 + w * (i + 0.5), 2.815, ZF + 0.082), w / 2 - 0.006, i + 11, 11)
    # the gable: boards, and the Golden Snail in the middle of it
    m = 45
    w = 2 * (EAVE - 0.22) / m
    for i in range(m):
        x = -EAVE + 0.22 + w * (i + 0.5)
        y1 = TOP - abs(x) * RAKE - 0.075
        if y1 < BEAM + 0.12:
            continue
        lath(g.mat("fal"), (x, BEAM + 0.075, ZF + 0.035), (x, y1, ZF + 0.035), w - 0.0002, 0.020, (1, 0, 0), painted(mul(NIGHT, r.uniform(0.92, 1.08)), i, 0.16))
    c = np.array([0, 3.375, ZF + 0.050])
    X = rot((1, 0, 0), math.pi / 2)
    lathe(g.mat("painted"), [(0.0, 0.014), (0.340, 0.014), (0.342, 0.028), (0.352, 0.036), (0.395, 0.036), (0.405, 0.028), (0.408, 0.0)], 44,
          lambda t, k, p: worn(mul((S(0.96, 0.88, 0.66), S(0.93, 0.83, 0.58), RED, RED, RED, GOLD, GOLD)[k], 0.95 + 0.1 * fbm(p, 5)), 0.10), c, X, close=False)
    snail(g, c + (0.035, -0.105, 0.020), 0.92)
    for s in (-1, 1):                                       # and white tin stars either side of it
        for x, y, q in ((0.78, 3.42, 0.115), (1.24, 3.17, 0.150), (1.78, 3.06, 0.085)):
            star(g, (s * x, y, ZF + 0.062), q, WHITE, "painted_steel", 0.14 * s, q * 0.24)
    # the roof: shingles over boards, sawn boards along its edge
    ZR0, ZR1 = -2.06, 1.98
    n_ = {s: unit(np.array([s * RAKE, 1.0, 0.0])) for s in (-1, 1)}
    L = math.hypot(EAVE, TOP - 2.80)
    for s in (-1, 1):
        n1 = n_[s]
        dn = unit(np.array([s * EAVE, 2.80 - TOP, 0.0]))
        ridge = np.array([0, TOP, 0.0])
        s0 = len(g.f)
        for side_, k in ((-1, 0.045), (1, 0.012)):          # the boards seen from below, and what shows between shingles
            g.mat("deszka")
            for i in range(12):
                a, b = L * i / 12, L * (i + 1) / 12
                q = [ridge + dn * a - n1 * k + (0, 0, ZR0), ridge + dn * a - n1 * k + (0, 0, ZR1), ridge + dn * b - n1 * k + (0, 0, ZR1), ridge + dn * b - n1 * k + (0, 0, ZR0)]
                tone = mul(OLD if side_ < 0 else DARK, r.uniform(0.75, 1.0))
                g.face([g.vert(p, tone) for p in q], [(ZR0, a), (ZR1, a), (ZR1, b), (ZR0, b)])
                g.turn(len(g.f) - 1, n1 * side_)
        rows = 17
        for j in range(rows):
            a = L - j * (L - 0.06) / rows + 0.055
            m = 30
            for i in range(m):
                z0 = ZR0 + (ZR1 - ZR0) * (i + (0.5 if j % 2 else 0.0)) / m
                z1 = min(ZR1, z0 + (ZR1 - ZR0) / m * r.uniform(0.90, 0.97))
                if z1 - z0 < 0.03:
                    continue
                e = a + r.uniform(-0.016, 0.016)
                c = mix(mul(mix(S(0.44, 0.36, 0.27), GREY, r.random() * 0.8), r.uniform(0.78, 1.12)), MOSS, 0.45 * r.random() ** 3)
                lo, hi = ridge + dn * e + n1 * 0.020, ridge + dn * max(0.0, e - 0.30) + n1 * 0.002
                f0 = len(g.f)
                g.mat("beam").face([g.vert(lo + (0, 0, z0), c), g.vert(lo + (0, 0, z1), c), g.vert(hi + (0, 0, z1), c), g.vert(hi + (0, 0, z0), c)], [(0, z0), (0, z1), (0.3, z1), (0.3, z0)])
                g.turn(f0, n1)
                f0 = len(g.f)
                g.face([g.vert(lo + (0, 0, z0), mul(c, 0.7)), g.vert(lo + (0, 0, z1), mul(c, 0.7)), g.vert(lo - n1 * 0.020 + (0, 0, z1), mul(c, 0.5)), g.vert(lo - n1 * 0.020 + (0, 0, z0), mul(c, 0.5))], [(0, z0), (0, z1), (0.02, z1), (0.02, z0)])
                g.turn(f0, dn)
        lath(g.mat("beam"), ridge + n1 * 0.026 + dn * 0.085 + (0, 0, ZR0 - 0.02), ridge + n1 * 0.026 + dn * 0.085 + (0, 0, ZR1 + 0.03), 0.17, 0.024, dn, old(GREY, s, 0.25), 0.003)
        for z in np.linspace(ZR0 + 0.25, ZR1 - 0.35, 5):    # rafters
            beam(g, ridge + dn * 0.02 - n1 * 0.105 + (0, 0, z), ridge + dn * (L - 0.05) - n1 * 0.105 + (0, 0, z), 0.11, 0.07, n1, z + s)
        # the edge of the roof: a scalloped board, cream over red
        m = 26
        pts = [(0.0, 0.075), (L + 0.06, 0.075)]
        low = []
        for i in range(m):
            for q in range(5):
                t = (i + q / 5) / m
                low.append(((L + 0.06) * t, -0.075 - 0.030 * abs(math.sin(q / 5 * math.pi))))
        poly = pts[::-1] + low + [(L + 0.06, -0.075)]
        q = Geo()
        shed.slab(q.mat("fal"), poly if s > 0 else poly, 0.0, 0.024, painted(CREAM, s + 3, 0.16), 0.002)
        lath(q.mat("fal"), (0.0, 0.060, 0.036), (L + 0.06, 0.060, 0.036), 0.052, 0.024, (0, 1, 0), painted(RED, s, 0.16), 0.004)
        M = np.stack([dn, n1, np.array([0, 0, 1.0])], 1)
        for z in (ZR1 - 0.012, ZR0 - 0.012):
            stamp(g, q, M, ridge + (0, 0, z) + n1 * 0.010, 1.0 if z > 0 else 0.92)
    # over the ridge's front end a turned spike
    lathe(g.mat("painted"), [(0.0, -0.10), (0.045, -0.10), (0.050, 0.02), (0.030, 0.05), (0.034, 0.09), (0.060, 0.13), (0.062, 0.17), (0.030, 0.22), (0.018, 0.30), (0.010, 0.42), (0.0, 0.45)], 16, lambda t, k, p: worn(RED if k in (4, 5, 6) else CREAM, 0.15), (0, TOP + 0.03, ZR1 - 0.01), close=False)
    # the painted boards in their frame
    q = Geo()
    backwall(q)
    x0, y0, x1, y1 = KEP
    for a, b, sd in (((x0 - 0.10, y1 + 0.045), (x1 + 0.10, y1 + 0.045), (0, 1, 0)), ((x0 - 0.10, y0 - 0.045), (x1 + 0.10, y0 - 0.045), (0, 1, 0)), ((x0 - 0.045, y0), (x0 - 0.045, y1), (1, 0, 0)), ((x1 + 0.045, y0), (x1 + 0.045, y1), (1, 0, 0))):
        lath(q.mat("fal"), (*a, 0.012), (*b, 0.012), 0.092, 0.050, sd, painted(GOLD, a[0], 0.14), 0.010)
    for sx in (x0 - 0.045, x1 + 0.045):
        for sy in (y0 - 0.045, y1 + 0.045):
            lathe(q.mat("painted"), [(0.0, 0.030), (0.030, 0.026), (0.040, 0.012), (0.066, 0.010), (0.068, 0.0)], 18, lambda t, k, p: worn(RED if k < 3 else CREAM, 0.12), (sx, sy, 0.036), X, close=False)
    stamp(g, q, None, (0, 0, ZB + 0.12))
    # boards either side of it, and the two short walls that hide the wings
    for s in (-1, 1):
        for i in range(3):
            lath(g.mat("fal"), (s * (2.47 + 0.135 * i), DECK, ZB + 0.085), (s * (2.47 + 0.135 * i), BEAM - 0.07, ZB + 0.085), 0.133, 0.020, (1, 0, 0), painted(mul(NAVY, r.uniform(0.92, 1.06)), i, 0.2))
        for i in range(7):
            z = ZB + 0.16 + 0.135 * i
            lath(g.mat("fal"), (s * (W - 0.02), DECK, z), (s * (W - 0.02), BEAM - 0.07, z), 0.133, 0.020, (0, 0, 1), painted(mul(NAVY, r.uniform(0.92, 1.06)), i + 9, 0.2))
        # the railing in front of them: two rails and crossed laths
        a, b = -0.60, ZF - 0.09
        x = s * (W - 0.01)
        for y, t in ((1.28, 0.060), (0.80, 0.045)):
            beam(g, (x, y, a), (x, y, b), t, 0.045, (0, 1, 0), y + s, S(0.74, 0.68, 0.56))
        for i in range(6):
            z0, z1 = a + (b - a) * i / 6 + 0.02, a + (b - a) * (i + 1) / 6 - 0.02
            for p, q_ in ((z0, z1), (z1, z0)):
                lath(g.mat("fal"), (x + 0.008 * (1 if p < q_ else -1), 0.82, p), (x + 0.008 * (1 if p < q_ else -1), 1.255, q_), 0.034, 0.014, (0, 0, 1), painted(RED if p < q_ else CREAM, i, 0.2), 0.002)
        lath(g.mat("beam"), (x, DECK, a), (x, 1.31, a), 0.075, 0.075, (0, 0, 1), old(OLD, s, 0.1), 0.004)
    # the curtain, tied back at both sides, and the short one that runs along the top
    trim = [(0.955, 1.0, GOLD), (0.930, 0.942, GOLD)]
    for s in (-1, 1):
        a, b = sorted((s * 2.755, s * 1.86))
        curtain(g, a, b, 2.66, DECK + 0.022, ZF - 0.17, S(0.55, 0.075, 0.065), trim, 0.60, 3.0 + s, 8, 0.052, s, 0.0)
        # a tassel on its cord
        p = np.array([s * 2.60, 1.47, ZF - 0.075])
        tube(g.mat("vaszon"), spline([p + (s * 0.10, 0.03, -0.02), p, p + (-s * 0.02, -0.10, 0.012)], 8), 0.008, 6, GOLD)
        lathe(g, [(0.0, 0.0), (0.020, -0.006), (0.024, -0.025), (0.015, -0.040), (0.030, -0.060), (0.036, -0.170), (0.0, -0.165)], 12, lambda t, k, q: mul(GOLD, 0.8 + 0.3 * ((k + int(t * 3)) % 2)), p + (-s * 0.02, -0.10, 0.012), close=False)

    def pelmet(u, v):
        x = -2.76 + 5.52 * u
        a = u * 7
        dip = 0.14 * abs(math.sin(a * math.pi)) ** 0.8
        return (x, 2.775 - (0.20 + dip) * v, ZF - 0.105 + 0.020 * v * math.sin(a * TAU * 4) + 0.018 * v)
    sheet(g, pelmet, 112, 6, lambda p, u, v, sd: mul(GOLD if v > 0.9 else S(0.55, 0.075, 0.065), 0.90 + 0.14 * math.sin(u * 7 * TAU * 4)), 0.002, "vaszon")
    # three steps up
    a, b = -2.32, -1.16
    for i in range(3):
        y, z = 0.155 * (i + 1), D1 + 0.03 + 0.27 * (2 - i) + 0.135
        for q in (-1, 1):
            c = mul(NEW if (i + q) % 3 else OLD, r.uniform(0.9, 1.08))
            lath(g.mat("deszka"), (a + 0.02, y - 0.018, z + q * 0.066), (b - 0.02, y - 0.018, z + q * 0.066), 0.130, 0.036, (0, 0, 1), lambda t, x, p, c=c: mul(c, 0.94 + 0.1 * fbm((p[0], 0, p[2] * 9), 1.3, i)), 0.005)
        lath(g.mat("fal"), (a + 0.03, y - 0.095, z + 0.112), (b - 0.03, y - 0.095, z + 0.112), 0.118, 0.016, (0, 1, 0), painted(NAVY, i, 0.3))
    side = [(D1, -0.16), (D1 + 0.86, -0.16), (D1 + 0.86, 0.185), (D1 + 0.60, 0.185), (D1 + 0.60, 0.34), (D1 + 0.33, 0.34), (D1 + 0.33, 0.495), (D1, 0.495)]
    for x in (a, b):
        q = Geo()
        shed.slab(q.mat("fal"), side, -0.019, 0.019, painted(CREAM, x, 0.3), 0.004)
        stamp(g, q, np.array([[0, 0, 1], [0, 1, 0], [-1, 0, 0]], float) @ rot((0, 1, 0), math.pi) if False else np.array([[0, 0, -1], [0, 1, 0], [1, 0, 0]], float), (x, 0, 0))
    # two rails to hold on to
    for x in (a, b):
        rod(g.mat("beam"), (x, 0.10, D1 + 0.82), (x, 0.90, D1 + 0.82), 0.028, 0.024, 9, old(OLD, x, 0.1))
        lathe(g.mat("painted"), [(0.0, 0.050), (0.022, 0.042), (0.032, 0.020), (0.020, 0.0)], 12, painted(RED, x, 0.1), (x, 0.90, D1 + 0.82), close=False)
        tube(g.mat("beam"), [(x, 0.86, D1 + 0.82), (x, 1.34, D1 + 0.02)], 0.021, 8, old(NEW, x, 0.0), caps="flat")
        rod(g.mat("beam"), (x, 0.55, D1 + 0.02), (x, 1.38, D1 + 0.02), 0.026, 0.024, 9, old(OLD, x + 1, 0.1))
    # and a rosette on each post
    for s in (-1, 1):
        rosette(g, (s * W, 1.88, ZF + 0.062))
    return [build("szinpad", g, 45.0)]


def szinpad_egok():
    """Round bulbs on the gable: along both edges of the roof and round the medallion."""
    g = Geo()
    z = 1.98 + 0.052
    at = []
    n1 = 17
    L = math.hypot(EAVE, TOP - 2.80)
    for s in (-1, 1):
        dn = unit(np.array([s * EAVE, 2.80 - TOP, 0.0]))
        nn = unit(np.array([s * RAKE, 1.0, 0.0]))
        for i in range(n1):
            at.append(np.array([0, TOP, z]) + dn * (0.10 + (L - 0.12) * (i + 0.5) / n1) + nn * 0.005)
    for i in range(16):
        t = TAU * (i + 0.5) / 16
        at.append(np.array([math.cos(t) * 0.374, 3.375 + math.sin(t) * 0.374, ZF + 0.092]))
    X = rot((1, 0, 0), math.pi / 2)
    for i, p in enumerate(at):
        lathe(g.mat("black"), [(0.017, -0.012), (0.019, 0.006), (0.0, 0.006)], 8, S(0.05, 0.05, 0.05), p, X, close=False)
        k = i / len(at)
        lathe(g.mat("izzosor"), [(0.010, 0.006), (0.021, 0.018), (0.025, 0.032), (0.020, 0.046), (0.0, 0.054)], 10, (1.0, 0.97, 0.90, 0.90 * k), p, X, close=False)
    return [build("szinpad_egok", g, 60.0)]


# ------------------------------------------------------------------ what is left of the one of 1987

def szinpad_regi():
    g = Geo()
    r = rng(9)
    stones(g, 2, 0.75)
    for z, dip in ((ZB, 0.0), (0.0, 0.05), (ZF, 0.0)):
        beam(g, (-2.98, 0.235, z), (2.98, 0.235 - dip, z), 0.15, 0.15, (0, 1, 0), z + 2, GREY, 4, 0.012)
    # the floor's beams, two of them broken
    for i in range(11):
        x = -2.85 + i * 0.57 + r.uniform(-0.03, 0.03)
        a, b = np.array([x, 0.385, D0 + 0.05]), np.array([x + r.uniform(-0.05, 0.05), 0.385, D1 - 0.03])
        if i in (4, 7):
            m = a + (b - a) * 0.52
            beam(g, a, m, 0.145, 0.080, (0, 1, 0), i, GREY)
            beam(g, m + (0.02, -0.02, 0.05), b + (0.10, -0.30, 0.02), 0.145, 0.080, (0, 1, 0), i + 3, DARK)
        else:
            beam(g, a, b, 0.145, 0.080, (0, 1, 0), i, GREY, 2, 0.008)
    # a handful of the old boards still lie on them
    n = 25
    d = (D1 - D0) / n
    left = {0: (-3.02, 3.0), 1: (-3.02, 1.2), 2: (-1.2, 3.02), 3: (-3.0, -0.7), 6: (0.6, 3.0), 7: (-3.0, -1.5), 9: (0.9, 2.95), 13: (-3.0, 0.2), 14: (-2.9, -1.4), 18: (1.1, 3.0), 21: (-3.0, -0.4), 22: (0.2, 3.02), 23: (-3.02, 2.3), 24: (-3.0, 3.0)}
    for i, (a, b) in left.items():
        z = D0 + d * (i + 0.5)
        for u, v in ((a, min(b, a + 3.1)), (a + 3.1, b)):
            if v - u < 0.3:
                continue
            t = r.uniform(-0.02, 0.02)
            lath(g.mat("deszka"), (u, 0.477 + r.uniform(0, 0.012), z + t), (v, 0.477 + r.uniform(0, 0.012), z - t), d - r.uniform(0.006, 0.020), 0.034, (0, 0, 1), old(mul(GREY, r.uniform(0.75, 1.1)), i, 0.5), 0.004)
    # some have fallen through, some stick up
    for a, b in (((-0.65, 0.10, 0.9), (0.35, 0.62, 0.2)), ((1.6, 0.05, -0.4), (2.1, 0.50, 0.9)), ((-2.2, 0.50, 0.75), (-1.0, 0.92, 0.35)), ((3.25, 0.02, 0.4), (3.05, 1.25, 0.15)), ((-3.4, 0.03, 1.9), (-1.9, 0.05, 2.25)), ((-2.9, 0.06, 2.35), (-1.6, 0.08, 2.0))):
        lath(g.mat("deszka"), a, b, 0.128, 0.034, (0.1, 0.2, 1), old(mul(GREY, r.uniform(0.8, 1.1)), a[0], 0.5), 0.004)
    # what's left of the front: a few boards, their paint long gone
    w = 0.1445
    for i in range(42):
        if i in (3, 4, 5, 6, 9, 14, 15, 16, 21, 22, 23, 24, 25, 29, 33, 34, 38):
            continue
        x = -DX + 0.018 + w * (i + 0.5)
        lean = r.uniform(-0.03, 0.03) + (0.24 if i in (8, 28) else 0.0)
        stamp(g, plank(w / 2 - 0.0015, 0.0, 0.500, WHITE, i, ruined=True), rot((0, 0, 1), lean), (x + lean * 0.4, 0, D1 - 0.010), r.uniform(0.75, 1.1))
    # posts: one stands, one has snapped and lies on the grass
    carved(g, W, ZF, 2.79, 7.0, 1.05, (0.010, 0.006), ruined=True)
    carved(g, -W, ZF, 2.79, 8.0, 1.05, (-0.02, 0.01), 1.27, True)
    q = Geo()
    carved(q, 0, 0, 2.79, 9.0, 1.10, ruined=True)
    keep = [i for i, f in enumerate(q.f) if min(q.v[k][1] for k in f) > 1.40]
    h = Geo()
    for i in keep:
        f = q.f[i]
        h.mat(q.mats[q.m[i]]).face([h.vert(q.v[k], q.c[k]) for k in f], q.uv[i])
    M = rot((0, 1, 0), 0.55) @ rot((0, 0, 1), math.pi / 2 - 0.02)
    stamp(g, h, M, np.array([-2.55, 0.115, 2.75]) - M @ np.array([0, 2.1, 0]))
    for s in (-1, 1):
        beam(g, (s * W, -0.35, ZB), (s * W + 0.03 * s, 2.79, ZB - 0.02), 0.15, 0.15, (1, 0, 0), s + 5, GREY)
    beam(g, (-EAVE + 0.30, BEAM - 0.02, ZB), (EAVE - 0.12, BEAM + 0.005, ZB), 0.15, 0.15, (0, 1, 0), 3, GREY, 4, 0.015)
    # the front beam came down with it: one end is still on the post
    beam(g, (W + 0.36, BEAM + 0.02, ZF + 0.02), (-1.75, 0.60, 0.62), 0.15, 0.15, (0, 1, 0), 5, GREY, 3, 0.012)
    beam(g, (W, BEAM + 0.01, ZB - 0.30), (W, BEAM + 0.10, ZF + 0.35), 0.15, 0.14, (0, 1, 0), 6, GREY)
    # rafters
    beam(g, (W + 0.30, 2.80, -0.9), (0.55, 3.62, -0.9), 0.11, 0.07, (0, 1, 0), 7, GREY, 3, 0.012)
    beam(g, (W + 0.32, 2.80, ZB + 0.1), (0.10, 3.80, ZB + 0.05), 0.11, 0.07, (0, 1, 0), 8, GREY, 3, 0.012)
    beam(g, (-2.35, 0.55, -1.15), (0.60, 0.72, 0.65), 0.11, 0.07, (0, 1, 0), 9, GREY, 3, 0.012)
    beam(g, (0.2, 0.10, 2.1), (2.6, 0.50, 1.40), 0.11, 0.07, (0, 1, 0), 10, DARK, 3, 0.012)
    # the painted boards: the village, the moon and half of the snail are still there
    q = Geo()
    backwall(q, {0: (0.0, 1.0, 0.0, 0.0), 1: (0.30, 1.0, 0.0, 0.0), 2: (0.0, 0.86, 0.0, 0.0), 3: (0.22, 1.0, -0.20, 0.02), 4: (0.0, 0.62, 0.0, 0.004), 6: (0.36, 1.0, 0.0, 0.0)}, 0.6, 4.0)
    stamp(g, q, None, (0, 0, ZB + 0.12))
    lath(g.mat("beam"), (KEP[0] - 0.10, KEP[3] + 0.045, ZB + 0.132), (KEP[2] + 0.10, KEP[3] + 0.045, ZB + 0.132), 0.092, 0.050, (0, 1, 0), bare(GOLD, 2, 0.6, 0.1), 0.010)
    lath(g.mat("beam"), (KEP[2] + 0.045, KEP[1], ZB + 0.132), (KEP[2] + 0.045, KEP[3], ZB + 0.132), 0.092, 0.050, (1, 0, 0), bare(GOLD, 3, 0.6, 0.1), 0.010)
    # on the post that stands: the poster of the last festival
    lath(g.mat("deszka"), (W - 0.36, 1.16, ZF + 0.105), (W - 0.36, 1.86, ZF + 0.105), 0.24, 0.022, (1, 0, 0), old(GREY, 4, 0.2))
    lath(g.mat("deszka"), (W - 0.115, 1.15, ZF + 0.105), (W - 0.115, 1.85, ZF + 0.105), 0.24, 0.022, (1, 0, 0), old(GREY, 5, 0.2))
    picture(g, "plakat", (W - 0.235, 1.51, ZF + 0.118), rot((0, 0, 1), -0.035), 0.42, None, pins=[S(0.42, 0.20, 0.12), S(0.40, 0.26, 0.18)], curl=0.035)
    # shingles in the grass
    for i in range(34):
        x, z = r.uniform(-3.6, 3.6), r.uniform(1.75, 2.75) if i % 3 else r.uniform(-1.6, 1.4)
        c = mix(mul(GREY, r.uniform(0.6, 1.1)), MOSS, 0.4 * r.random())
        box(g.mat("beam"), (x, 0.030 + r.uniform(0, 0.02), z), (0.30, 0.012, 0.13), 0.002, rot((0, 1, 0), r.uniform(0, 3)) @ rot((1, 0, 0), r.uniform(-0.2, 0.2)) @ rot((0, 0, 1), r.uniform(-0.12, 0.12)), c)
    # a bulb's cord with three sockets still dangles from the beam
    tube(g.mat("rubber"), spline([(W - 0.1, 2.74, ZF + 0.09), (1.9, 2.10, ZF + 0.10), (1.35, 2.05, ZF + 0.06), (0.95, 1.85, ZF - 0.05), (0.90, 1.30, ZF - 0.03)], 26), 0.006, 5, S(0.05, 0.05, 0.05), caps="flat")
    for p in ((2.2, 2.20, ZF + 0.10), (1.35, 1.99, ZF + 0.06), (0.90, 1.27, ZF - 0.03)):
        lathe(g.mat("black"), [(0.0, 0.0), (0.016, -0.004), (0.018, -0.045), (0.012, -0.047), (0.0, -0.030)], 9, S(0.05, 0.05, 0.05), p, close=False)
    return [build("szinpad_regi", g, 45.0)]


# ------------------------------------------------------------------ what stands on it

def emelveny():
    g = Geo()
    prof = [(0.0, 0.0), (0.262, 0.0), (0.270, 0.012), (0.268, 0.040), (0.240, 0.058), (0.226, 0.075), (0.170, 0.092), (0.150, 0.120), (0.118, 0.175), (0.104, 0.240), (0.112, 0.300), (0.150, 0.345), (0.158, 0.375), (0.148, 0.405),
            (0.106, 0.440), (0.100, 0.500), (0.128, 0.560), (0.190, 0.600), (0.236, 0.618), (0.246, 0.640), (0.240, 0.662), (0.0, 0.664)]
    tone = lambda t, k, p: worn(mul({3: GOLD, 4: GOLD, 11: RED, 12: RED, 13: RED, 17: GOLD, 18: GOLD}.get(k, CREAM if k not in (1, 2, 19, 20) else S(0.50, 0.30, 0.17)), 0.92 + 0.12 * fbm(p, 6)), 0.14)
    lathe(g.mat("painted"), prof, 40, tone, close=False)
    # eight carved ribs down its belly
    for i in range(8):
        a = TAU * i / 8
        o = np.array([math.cos(a), 0, math.sin(a)])
        tube(g, spline([o * 0.118 + (0, 0.180, 0), o * 0.128 + (0, 0.255, 0), o * 0.160 + (0, 0.330, 0)], 8), [0.005, 0.009, 0.011, 0.012, 0.012, 0.011, 0.009, 0.005], 6, GOLD)
    # red cloth over the top with a gold fringe

    def cloth(u, v):
        t = u * TAU
        wave = math.sin(t * 9) * 0.5 + 0.5
        rr = 0.254 * min(1.0, v / 0.55) + (0.012 + 0.020 * wave) * smooth(0.55, 1.0, v)
        y = 0.672 if v <= 0.55 else 0.672 - 0.150 * (v - 0.55) / 0.45 - 0.010 * (1 - wave) * smooth(0.55, 1.0, v)
        y -= 0.010 * smooth(0.45, 0.55, v)
        return (math.cos(t) * rr, y, -math.sin(t) * rr)
    sheet(g, cloth, 90, 14, lambda p, u, v, sd: mul(GOLD if 0.93 < v else S(0.55, 0.075, 0.065), 0.84 + 0.20 * math.sin(u * TAU * 9)), 0.003, "vaszon", close=False)
    for i in range(72):
        a, b = cloth(i / 72, 1.0), cloth((i + 1) / 72, 1.0)
        fringe(g, a, b, 1, 0.032, GOLD, i, None, (0, -1, 0))
    cushion(g, 0.300, 0.300, 0.058, S(0.60, 0.09, 0.08), GOLD, (0, 0.715, 0), rot((0, 1, 0), 0.35), 0.030, (), 3.0, "vaszon", 0.05, 0.03, [(0, 0, 0.012)])
    for sx in (-1, 1):
        for sz in (-1, 1):
            p = rot((0, 1, 0), 0.35) @ np.array([sx * 0.150, 0, sz * 0.150]) + (0, 0.712, 0)
            o = unit(p * (1, 0, 1))
            tube(g.mat("vaszon"), [p, p + o * 0.020 + (0, -0.012, 0), p + o * 0.030 + (0, -0.055, 0)], [0.006, 0.013, 0.009], 7, GOLD)
    return [build("emelveny", g, 50.0)]


def mikrofon():
    g = Geo()
    ch = S(0.70, 0.70, 0.69)
    lathe(g.mat("iron"), [(0.0, 0.0), (0.150, 0.0), (0.155, 0.008), (0.140, 0.020), (0.050, 0.030), (0.022, 0.045), (0.0, 0.045)], 30, S(0.10, 0.10, 0.10), close=False)
    rod(g.mat("steel"), (0, 0.03, 0), (0, 0.62, 0), 0.0135, None, 12, ch)
    rod(g.mat("black"), (0, 0.60, 0), (0, 0.66, 0), 0.0195, 0.0170, 12, S(0.06, 0.06, 0.06))
    rod(g.mat("steel"), (0, 0.65, 0), (0, 1.10, 0), 0.0092, None, 10, ch)
    M = rot((1, 0, 0), 0.32)
    o = np.array([0, 1.115, 0.0])
    lathe(g.mat("black"), [(0.0, -0.02), (0.014, -0.018), (0.016, 0.012), (0.0, 0.014)], 12, S(0.07, 0.07, 0.07), o, close=False)
    # the head: a rounded cage with ribs, like the singers had in the fifties
    s0 = len(g.v)
    prof = [(0.0, 0.0), (0.030, 0.004), (0.040, 0.022), (0.042, 0.060), (0.036, 0.092), (0.022, 0.110), (0.0, 0.116)]
    lathe(g.mat("black"), [(q * 0.93, y) for q, y in prof], 22, S(0.05, 0.05, 0.055), close=False, sz=0.82)
    for i in range(9):
        a = math.pi * (i + 0.5) / 9 - math.pi / 2
        for s in (1, -1):
            pts = [(math.sin(a) * q * 1.02, y, s * math.cos(a) * q * 0.86) for q, y in prof[1:-1]]
            tube(g.mat("steel"), spline(pts, 12), 0.0024, 5, ch, caps="flat")
    for y, q in ((0.022, 0.0405), (0.058, 0.0428), (0.092, 0.0365)):
        tube(g, [(math.cos(t) * q * 1.03, y, math.sin(t) * q * 0.86) for t in np.linspace(0, TAU, 28, endpoint=False)], 0.0046 if y == 0.058 else 0.003, 6, ch, closed=True)
    g.move(M, o + (0, 0.004, 0.0), s0)
    # its cable
    tube(g.mat("rubber"), spline([(0, 1.12, -0.012), (0.03, 0.95, -0.05), (0.022, 0.5, -0.03), (0.02, 0.06, -0.05), (0.10, 0.008, -0.20), (0.34, 0.007, -0.30), (0.62, 0.007, -0.18), (0.95, 0.007, -0.32)], 60), 0.0050, 6, S(0.05, 0.05, 0.05))
    return [build("mikrofon", g, 50.0)]


def hangfal():
    g = Geo()
    w, h, d = 0.46, 0.78, 0.36
    wood = lambda l, p: worn(mul(S(0.36, 0.20, 0.11), 0.9 + 0.2 * fbm((p[0] * 2, p[1] * 14, p[2] * 2), 1.2, 3)), 0.16)
    for s in (-1, 1):
        box(g.mat("wood"), (s * (w / 2 - 0.011), h / 2 + 0.03, 0), (0.022, h, d), 0.004, None, wood)
        box(g.mat("wood"), (0, 0.03 + h / 2 + s * (h / 2 - 0.011), 0), (w, 0.022, d), 0.004, None, wood)
    box(g.mat("wood"), (0, h / 2 + 0.03, -d / 2 + 0.02), (w - 0.03, h - 0.03, 0.016), 0.002, None, S(0.20, 0.12, 0.07))
    # woven cloth in front, two round shapes pressing through it
    n = 20
    z = lambda x, y: d / 2 - 0.022 + 0.004 * smooth(0.17, 0.13, math.hypot(x, y + 0.13)) + 0.003 * smooth(0.10, 0.07, math.hypot(x, y - 0.22))
    s0 = len(g.f)
    sticker(g.mat("burlap"), lambda u, v: ((u - 0.5) * (w - 0.04), 0.03 + h / 2 + (v - 0.5) * (h - 0.04), z((u - 0.5) * (w - 0.04), (v - 0.5) * (h - 0.04))), n, int(n * 1.6), (0, 0, w * 1.0, h * 1.0))
    for i in range(s0, len(g.f)):
        for k in g.f[i]:
            p = g.v[k]
            a, b = math.hypot(p[0], p[1] - 0.03 - h / 2 + 0.13), math.hypot(p[0], p[1] - 0.03 - h / 2 - 0.22)
            dark = 0.62 + 0.38 * smooth(0.128, 0.150, a) * smooth(0.064, 0.085, b)
            g.c[k] = (*mul(S(0.66, 0.55, 0.36), dark), 1.0)
    for x in (-1, 1):
        for y in (-1, 1):
            lathe(g.mat("steel"), [(0.0, 0.0), (0.030, 0.0), (0.026, 0.012), (0.0, 0.016)], 12, S(0.72, 0.62, 0.36), (x * (w / 2 - 0.028), 0.03 + h / 2 + y * (h / 2 - 0.028), d / 2 - 0.002), rot((1, 0, 0), math.pi / 2), close=False)
    for x in (-0.17, 0.17):
        for zz in (-0.12, 0.12):
            lathe(g.mat("rubber"), [(0.0, 0.0), (0.022, 0.0), (0.026, 0.032), (0.0, 0.032)], 10, S(0.05, 0.05, 0.05), (x, 0, zz), close=False)
    # a small badge, a handle on the top
    snail(g, (0.0, 0.085, d / 2 - 0.016), 0.16)
    tube(g.mat("leather"), spline([(-0.10, h + 0.032, 0), (-0.08, h + 0.052, 0), (0, h + 0.060, 0), (0.08, h + 0.052, 0), (0.10, h + 0.032, 0)], 14), 0.013, 8, S(0.16, 0.09, 0.05), ry=0.006, up=(0, 1, 0))
    return [build("hangfal", g, 45.0)]


def loca():
    g = Geo()
    L = 0.95
    for i, z in enumerate((-0.075, 0.075)):
        lath(g.mat("deszka"), (-L, 0.372, z), (L, 0.372, z), 0.145, 0.040, (0, 0, 1), old(mul(NEW if i else OLD, 1.0), i, 0.0), 0.006)
    for x in (-0.66, 0.66):
        q = Geo()
        shed.slab(q.mat("deszka"), [(-0.150, 0.0), (-0.060, 0.0), (-0.035, 0.050), (0.035, 0.050), (0.060, 0.0), (0.150, 0.0), (0.118, 0.350), (-0.118, 0.350)], -0.019, 0.019, old(OLD, x, 0.1), 0.004)
        stamp(g, q, np.array([[0, 0, -1], [0, 1, 0], [1, 0, 0]], float), (x, 0, 0))
        lath(g, (x, 0.332, -0.135), (x, 0.332, 0.135), 0.060, 0.036, (1, 0, 0), old(OLD, x + 2, 0.0), 0.003)
    lath(g.mat("deszka"), (-0.66, 0.175, 0), (0.66, 0.175, 0), 0.075, 0.030, (0, 1, 0), old(OLD, 3, 0.0), 0.004)
    return [build("loca", g, 45.0)]


def zaszlo():
    """Pennants over a cord: the cord runs through the origin along x."""
    out = []
    for name, c, dot in (("a", S(0.70, 0.12, 0.09), CREAM), ("b", CREAM, RED), ("c", NAVY, CREAM), ("d", S(0.92, 0.66, 0.18), RED)):
        g = Geo()
        w, h = 0.215, 0.270

        def cloth(u, v):
            q = 1 - v * 0.96
            return ((u - 0.5) * w * q, 0.004 - h * v, 0.016 * math.sin(v * 2.6) * math.cos((u - 0.5) * 2.2) + 0.004 * math.sin(u * 9 + v * 3))
        sheet(g, cloth, 6, 6, lambda p, u, v, sd: mul(c if v > 0.13 else mul(c, 0.72), 0.95 + 0.10 * math.sin(u * 5 + v * 4)), 0.0016, "vaszon", close=False)
        out.append(build("zaszlo_" + name, g, 60.0))
    return out


ALL = [szinpad, szinpad_egok, szinpad_regi, emelveny, mikrofon, hangfal, loca, zaszlo]


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    done = []
    for fn in ALL:
        if not ONLY or fn.__name__ in ONLY:
            done += fn()
    for o in done:
        if o.name.startswith("zaszlo") or o.name == "szinpad_egok":
            continue
        big = o.name.startswith("szinpad")
        bake_ao([o], 0.8, 12 if big else 16, 0.5 if big else 0.15, 0.25)
    for o in done:
        print("part %-14s %6d tris  %s" % (o.name, tris(o), [m.name for m in o.data.materials]))
    export(OUT, done)
    print("exported", OUT)


if __name__ == "__main__":
    main()
