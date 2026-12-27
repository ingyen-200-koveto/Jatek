"""Csigaszedő: the pickers' gear, modelled in Blender and exported to one GLB.

  blender -b --factory-startup --python tools/blender/gear.py -- assets/props/gear.glb [part ...]

  vodor_*     the orange plastic bucket: moulded ribs, spout, wire handle with a plastic roller
  zomanc_*    the enamel bucket: rolled blue rim, riveted ears, turned wooden grip
              (its painted body has real texture coordinates, see tools/textures/gear_textures.py)
  kosar_*     the harvest basket, woven rod by rod round its stakes
  zsak_*      the jute sack, hung and filled by the cloth solver (sack.py)
  puttony_*   the tall back basket, the same way, flat against the back
  kocsi_*     the hand wagon: slatted flared sides, spoked wheels with iron tyres, a front axle that
              turns under the bed and a drawbar with a wooden cross grip
  csipesz_*   the sprung steel tongs (one arm, turned half round for the other)
  kanal, gereblye   the snail scoop and the rake

Containers stand on their bottom at the origin, handles have their origin at the pivot. Tools have
the middle of the grip at the origin and reach out along -z. Materials are named after what the
thing is made of; scripts/gear.gd turns the names into the game's own materials.
"""
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy  # noqa: E402
import numpy as np  # noqa: E402
from shapes import on_board, TAU, Geo, S, bake_ao, board, box, build, export, fbm, lathe, mix, mul, rod, rot, screw, smooth, spline, tris, tube, turned, unit, worn  # noqa: E402

from sack import zsak  # noqa: E402

ARGS = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
OUT = ARGS[0] if ARGS else "gear.glb"
ONLY = ARGS[1:]
MUD = S(0.30, 0.22, 0.14)


def muddy(c, p, top, amount=0.8, scale=24.0, seed=0.0):
    """Dried mud creeping up from the bottom."""
    m = smooth(top, -0.01, p[1] + top * 0.55 * fbm(p, scale, seed)) * amount
    k = c[3] if len(c) > 3 else 1.0
    q = mix(c[:3], MUD, m)
    return (q[0], q[1], q[2], k)


# ------------------------------------------------------------------ the plastic bucket

def vodor():
    g = Geo().mat("plastic")
    org = S(0.88, 0.36, 0.07)
    out = [(0.0, 0.006), (0.05, 0.006), (0.098, 0.006), (0.101, 0.0), (0.107, 0.0), (0.1105, 0.004)]
    y = 0.02
    while y < 0.19:
        out.append((0.1105 + (y - 0.004) * 0.136, y))
        y += 0.017
    out += [(0.1365, 0.1945), (0.1395, 0.198), (0.1402, 0.206), (0.1386, 0.2095), (0.1410, 0.213), (0.1418, 0.2205), (0.1400, 0.224),
            (0.1426, 0.2275), (0.1434, 0.240), (0.1510, 0.2425), (0.1526, 0.246), (0.1527, 0.2555), (0.1508, 0.2606), (0.1468, 0.2622),
            (0.1432, 0.2602), (0.1418, 0.254)]
    for y in (0.23, 0.2, 0.17, 0.14, 0.11, 0.08, 0.05, 0.028, 0.014):
        out.append((0.1085 + (y - 0.01) * 0.136, y))
    out += [(0.104, 0.0085), (0.06, 0.008), (0.0, 0.008)]
    ys = [q[1] for q in out]
    top = len(out) // 2

    def spout(t, k):
        if ys[k] < 0.2:
            return 0.0
        d = (t - TAU * 0.25 + math.pi) % TAU - math.pi
        return 0.0085 * smooth(0.2, 0.262, ys[k]) * math.exp(-(d / 0.17) ** 2)

    def col(t, k, p):
        c = mul(org, 1.0 + 0.05 * fbm(p, 12, 1.0))
        c = mix(c, S(0.96, 0.56, 0.24), 0.35 * smooth(0.17, 0.26, p[1]) * (0.6 + 0.4 * fbm(p, 9, 5.0)))
        inner = k > top
        return muddy(c, p, 0.12 if not inner else 0.09, 0.85 if not inner else 0.95, 20.0, 2.0)

    lathe(g, out, 64, col, rmod=spout, close=False)
    for i in range(28):                 # gussets under the flange
        a = TAU * (i + 0.5) / 28
        if abs(math.sin(a)) < 0.16:
            continue
        x = 0.1470 + spout(a, len(ys) - 14) * 0.7
        box(g, (math.cos(a) * x, 0.2375, math.sin(a) * x), (0.0085, 0.0095, 0.0018), 0.0005, rot((0, 1, 0), -a), mul(org, 0.95))
    for sx in (-1, 1):                  # the ears the wire hooks into
        box(g, (sx * 0.1500, 0.2285, 0), (0.014, 0.030, 0.034), 0.0035, None, mul(org, 0.97))
        rod(g, (sx * 0.154, 0.2285, 0), (sx * 0.1655, 0.2285, 0), 0.0098, 0.009, 16, org, 0.0015)
    for y in (0.07, 0.11, 0.15, 0.19):  # litre marks inside
        r = 0.1085 + (y - 0.01) * 0.136 - 0.0004
        w = 0.24 if y in (0.11, 0.19) else 0.14
        tube(g, [(math.cos(-TAU / 4 + a) * r, y, math.sin(-TAU / 4 + a) * r) for a in np.linspace(-w, w, 9)], 0.0011, 4, mul(org, 0.9))
    body = build("vodor_test", g)
    h = Geo().mat("wire")
    py = 0.2285
    half = [(0.0525, 0.415), (0.064, 0.4135), (0.092, 0.403), (0.122, 0.380), (0.146, 0.342), (0.160, 0.296), (0.1655, 0.256), (0.1665, 0.238)]
    arch = [(-x, y, 0) for x, y in reversed(half)] + [(x, y, 0) for x, y in half]
    pts = [tuple(q) for q in spline(arch, 48)]
    pts = [(-0.150, py, 0), (-0.158, py, 0), (-0.1648, py + 0.0015, 0)] + pts[1:-1] + [(0.1648, py + 0.0015, 0), (0.158, py, 0), (0.150, py, 0)]
    tube(h, pts, 0.0029, 8, lambda i, j, p: mix(S(0.62, 0.63, 0.65), S(0.42, 0.26, 0.15), 0.6 * smooth(0.1, 0.5, fbm(p, 30, 3))))
    h.mat("plastic")
    ivory = S(0.80, 0.77, 0.68)
    turned(h, (-0.055, 0.415, 0), (0.055, 0.415, 0), [(0, 0.0122), (0.016, 0.0128), (0.03, 0.0126), (0.034, 0.0104), (0.05, 0.0104),
                                                       (0.25, 0.0109), (0.5, 0.0112), (0.75, 0.0109), (0.95, 0.0104), (0.966, 0.0104),
                                                       (0.97, 0.0126), (0.984, 0.0128), (1, 0.0122)], 18,
           lambda t, k, p: mix(ivory, S(0.36, 0.29, 0.2), 0.45 * smooth(-0.3, 0.6, fbm((p[0] + t, p[1], p[2]), 40, 4))))
    return [body, build("vodor_ful", h, origin=(0, py, 0))]


# ------------------------------------------------------------------ the enamel bucket

def zomanc():
    H = 0.27
    g = Geo().mat("enamel")
    white = (1.0, 1.0, 1.0)
    # the painted skin: u once round, v 0..0.5 up the outside, 0.5..1 down the inside
    ys = [0.016 + (0.258 - 0.016) * i / 14 for i in range(15)]
    outer = [(0.1185 + (y - 0.016) * 0.1185, y) for y in ys]

    def uvo(t, k):
        return (t / TAU, 0.5 * outer[min(k, 14)][1] / H)
    lathe(g, outer, 64, white, uv=uvo, close=False)
    inner = [(0.1165 + (y - 0.016) * 0.1185, y) for y in reversed(ys)] + [(0.114, 0.0095), (0.06, 0.009), (0.0, 0.009)]

    def uvi(t, k):
        r, y = inner[min(k, len(inner) - 1)]
        return (t / TAU, 0.5 + 0.44 * (H - y) / H + (0.06 * (0.114 - r) / 0.114 if k > 14 else 0.0))
    lathe(g, inner, 64, white, uv=uvi, close=False)
    body = build("zomanc_test", g, recalc=False)
    # blue: rolled rim, foot, ears
    b = Geo().mat("glaze")
    blue = S(0.09, 0.20, 0.47)

    def bl(i, k, p):
        c = mul(blue, 1.0 + 0.10 * fbm(p, 18, 2))
        return worn(c, 0.62 * smooth(0.25, 0.8, fbm(p, 26, 8)))
    n = 72
    tube(b, [(math.cos(TAU * i / n) * 0.1520, 0.2655, math.sin(TAU * i / n) * 0.1520) for i in range(n)], 0.0062, 10, bl, closed=True)
    foot = [(0.1140, 0.0), (0.1195, 0.0), (0.1212, 0.003), (0.1214, 0.0125), (0.1198, 0.0165), (0.1172, 0.0165), (0.1150, 0.010)]
    lathe(b, foot, 64, lambda t, k, p: worn(muddy(blue, p, 0.03, 0.6), 0.55 * smooth(0.1, 0.7, fbm(p, 24, 3))), close=True)
    b.mat("black")
    lathe(b, [(0.0, 0.006), (0.117, 0.006)], 32, S(0.12, 0.12, 0.13), close=False)      # seen from below
    b.mat("glaze")
    for sx in (-1, 1):
        # a riveted plate that follows the wall, with a lug the wire turns in
        rows = []
        for i in range(9):
            q = i / 8.0
            y = 0.196 + 0.056 * q
            w = 0.0245 * (1 - 0.55 * smooth(0.45, 1.0, q)) * (0.72 + 0.28 * smooth(0.0, 0.22, q))
            r = 0.1185 + (y - 0.016) * 0.1185
            row = []
            for off in (0.0002, 0.0024):
                for j in range(7):
                    a = (j / 6.0 - 0.5) * 2 * w / r
                    e = 0.0011 if j in (0, 6) and off > 0.001 else 0.0
                    row.append((sx * math.cos(a) * (r + off - e), y, math.sin(a) * (r + off - e)))
            rows.append(row)
        ids = [[b.vert(p, worn(blue, 0.4 * smooth(0.0, 0.7, fbm(p, 40, 5)))) for p in row] for row in rows]
        for i in range(8):
            for j in range(6):
                b.face((ids[i][7 + j], ids[i][8 + j], ids[i + 1][8 + j], ids[i + 1][7 + j]), [(0, 0), (0.01, 0), (0.01, 0.01), (0, 0.01)])
            b.face((ids[i][0], ids[i][7], ids[i + 1][7], ids[i + 1][0]), [(0, 0)] * 4)
            b.face((ids[i][6], ids[i + 1][6], ids[i + 1][13], ids[i][13]), [(0, 0)] * 4)
        for e in (0, 8):
            for j in range(6):
                b.face((ids[e][j], ids[e][j + 1], ids[e][8 + j], ids[e][7 + j]), [(0, 0)] * 4)
        for z in (-0.013, 0.013):
            r = 0.1185 + (0.208 - 0.016) * 0.1185
            screw(b, (sx * (r + 0.0016), 0.208, z), (sx, 0, 0), 0.0052, blue)
        ring = [(sx * (0.1525 + math.cos(a) * 0.0), 0.2425 + math.sin(a) * 0.0092, math.cos(a) * 0.0092) for a in np.linspace(0, TAU, 20, endpoint=False)]
        tube(b, ring, 0.0034, 8, blue, closed=True)
    rim = build("zomanc_kek", b)
    h = Geo().mat("wire")
    py = 0.2425
    half = [(0.0525, 0.44), (0.065, 0.438), (0.094, 0.4265), (0.125, 0.402), (0.149, 0.362), (0.1625, 0.312), (0.1665, 0.27), (0.1655, 0.248)]
    arch = [(-x, y, 0) for x, y in reversed(half)] + [(x, y, 0) for x, y in half]
    pts = [tuple(q) for q in spline(arch, 48)]
    pts = [(-0.143, py - 0.002, 0), (-0.156, py - 0.003, 0), (-0.1635, py + 0.0005, 0)] + pts[1:-1] + [(0.1635, py + 0.0005, 0), (0.156, py - 0.003, 0), (0.143, py - 0.002, 0)]
    tube(h, pts, 0.0031, 8, lambda i, j, p: mix(S(0.55, 0.55, 0.56), S(0.38, 0.22, 0.12), 0.75 * smooth(0.0, 0.5, fbm(p, 26, 6))))
    h.mat("wood")
    wd = S(0.62, 0.42, 0.24)
    turned(h, (-0.055, 0.44, 0), (0.055, 0.44, 0), [(0, 0.0095), (0.03, 0.0112), (0.10, 0.0118), (0.125, 0.0105), (0.15, 0.0119), (0.30, 0.0128),
                                                     (0.5, 0.0132), (0.70, 0.0128), (0.85, 0.0119), (0.875, 0.0105), (0.90, 0.0118), (0.97, 0.0112), (1, 0.0095)], 18,
           lambda t, k, p: mul(mix(wd, S(0.32, 0.2, 0.12), 0.5 * smooth(-0.2, 0.6, fbm(p, 34, 7))), 0.62 if k in (4, 10) else 1.0))
    return [body, rim, build("zomanc_ful", h, origin=(0, py, 0))]


# ------------------------------------------------------------------ wickerwork

def wicker(g, ring, y0, y1, rows, stakes, rw, rs, tone, seed, amp=None, sides=5, base=True, y_base=0.006):
    """Weaves rods in and out round upright stakes. ring(theta, y) -> (x, z) on the wall."""
    rnd = random.Random(seed)
    amp = rs * 0.95 if amp is None else amp

    def wall(t, y, off):
        x, z = ring(t, y)
        x1, z1 = ring(t + 0.01, y)
        x0, z0 = ring(t - 0.01, y)
        n = unit((z1 - z0, 0, -(x1 - x0)))
        if n[0] * x + n[2] * z < 0:
            n = -n
        return np.array([x, y, z]) + n * off
    n = stakes * 3
    ph = [rnd.random() * TAU for _ in range(3)]
    for k in range(rows):
        y = y0 + (y1 - y0) * k / (rows - 1)
        r = rw * rnd.uniform(0.92, 1.1)
        pts = []
        for j in range(n):
            t = TAU * j / n
            off = amp * math.cos(stakes * t / 2 + k * math.pi)
            wob = 0.0012 * math.sin(t * 2 + ph[0] + k * 0.7) + 0.0008 * math.sin(t * 5 + ph[1] - k)
            pts.append(wall(t, y + wob, off))
        base_c = tone(k, rnd)
        s1 = rnd.random() * 9

        def col(i, j, p, base_c=base_c, s1=s1):
            c = mul(base_c, 1.0 + 0.16 * fbm(p, 10, s1))
            return muddy(c, p, 0.05, 0.6, 20.0, seed)
        tube(g, pts, r * 0.86, sides, col, closed=True, ry=r * 1.12, up=(0, 1, 0))
    dark = tone(-1, rnd)
    for s in range(stakes):
        t = TAU * s / stakes
        pts = [wall(t, y, 0.0) for y in np.linspace(y0 - rw * 0.8, y1 + rw * 1.4, 7)]
        c = mul(dark, rnd.uniform(0.85, 1.12))
        tube(g, pts, rs, 5, c, caps="flat")
    if base:
        half = stakes // 2
        for s in range(0, half, 2):
            t = TAU * s / stakes
            a, b = wall(t, y0, -rs), wall(t + math.pi, y0, -rs)
            a[1] = b[1] = y_base
            tube(g, [a, (a + b) / 2, b], rs * 1.1, 5, dark, caps="flat")
        m = max(3, int(abs(ring(0, y0)[0]) / (rw * 2.05)))
        for k in range(m):
            q = (k + 0.7) / m
            pts = []
            for j in range(stakes):
                t = TAU * j / stakes
                x, z = ring(t, y0)
                pts.append((x * q, y_base + rs * 0.8 * math.cos(stakes * t / 4 + k * math.pi), z * q))
            tube(g, pts, rw * 0.9, 4, mul(tone(k + 3, rnd), 0.8), closed=True, up=(0, 1, 0))


def braid(g, path, r, strands, turns, thick, col, closed=True, up=(0, 1, 0), n=None):
    """Strands twisted round each other along a path (fn t 0..1 -> point)."""
    from shapes import frames
    n = n or 140
    P = np.array([path(i / (n if closed else n - 1)) for i in range(n)])
    T, N, B = frames(P, closed, up)
    for s in range(strands):
        pts = []
        for i in range(n):
            a = TAU * (turns * i / n + s / strands)
            pts.append(P[i] + N[i] * math.cos(a) * r + B[i] * math.sin(a) * r)
        tube(g, pts, thick, 6, (lambda i, j, p, s=s: col(s, p)), closed=closed)


CANE = [S(0.72, 0.54, 0.31), S(0.66, 0.47, 0.25), S(0.76, 0.60, 0.38), S(0.60, 0.42, 0.22)]
BARK = S(0.34, 0.20, 0.12)


def kosar():
    prof = [(0.0, 0.140), (0.03, 0.156), (0.07, 0.171), (0.12, 0.184), (0.17, 0.193), (0.21, 0.197)]

    def rad(y):
        return float(np.interp(y, [q[0] for q in prof], [q[1] for q in prof]))

    def ring(t, y):
        r = rad(y)
        return math.cos(t) * r * 1.3, math.sin(t) * r

    def tone(k, rnd):
        if k == -1:
            return S(0.52, 0.36, 0.2)
        if k in (10, 11):
            return BARK
        return CANE[rnd.randrange(4)]
    g = Geo().mat("cane")
    wicker(g, ring, 0.010, 0.186, 16, 34, 0.0056, 0.0046, tone, 11)
    braid(g, lambda t: (math.cos(TAU * t) * 0.198 * 1.3, 0.203, math.sin(TAU * t) * 0.199), 0.0058, 3, 26, 0.0056,
          lambda s, p: mul(CANE[s], 1.0 + 0.12 * fbm(p, 16, s)), n=168)
    # the arched handle: a stout rod with two thinner ones wound round it, its ends run down the weave
    arch = [(0.236, 0.06, 0), (0.248, 0.13, 0), (0.2585, 0.2, 0), (0.262, 0.255, 0), (0.246, 0.312, 0), (0.205, 0.365, 0), (0.14, 0.400, 0), (0.065, 0.4135, 0), (0, 0.4155, 0)]
    line = spline(arch + [(-x, y, z) for x, y, z in reversed(arch[:-1])], 90)
    tube(g, line, 0.0088, 8, lambda i, j, p: mul(CANE[1], 0.8 + 0.12 * fbm(p, 14, 3)), caps="round")
    keep = [q for q in line if q[1] > 0.17]
    braid(g, lambda t: np.array(keep)[min(len(keep) - 1, int(round(t * (len(keep) - 1))))], 0.0084, 2, 13, 0.0043,
          lambda s, p: mul(CANE[2 if s == 0 else 0], 1.0 + 0.1 * fbm(p, 20, s + 4)), closed=False, up=(0, 0, 1), n=len(keep))
    for sx in (-1, 1):                  # the lashing where the handle meets the rim
        for k in range(4):
            y = 0.186 + 0.0095 * k
            tube(g, [(sx * (0.2585 + math.cos(a) * 0.0135), y + 0.002 * math.sin(a), math.sin(a) * 0.0145) for a in np.linspace(0, TAU, 14, endpoint=False)],
                 0.0034, 5, mul(BARK, 1.2), closed=True)
    return [build("kosar_test", g, weighted=False)]


def puttony_ring(t, y):
    """The back basket's outline: round behind, almost flat against the back."""
    q = min(1.0, max(0.0, y / 0.56))
    a = 0.122 + 0.094 * (q ** 0.85)
    b = 0.098 + 0.066 * (q ** 0.85)
    c, s = math.cos(t), math.sin(t)
    x = math.copysign(abs(c) ** 0.86, c) * a
    z = s * b if s > 0 else -(abs(s) ** 0.55) * b * 0.52
    return x, z


def puttony():
    def tone(k, rnd):
        if k == -1:
            return S(0.48, 0.32, 0.17)
        if k in (7, 8, 17, 18):
            return BARK
        return CANE[rnd.randrange(4)]
    g = Geo().mat("cane")
    wicker(g, puttony_ring, 0.022, 0.535, 27, 30, 0.0098, 0.0066, tone, 23, amp=0.0062, y_base=0.018)
    n = 150
    ring = [puttony_ring(TAU * i / n, 0.55) for i in range(n)]
    braid(g, lambda t: (ring[int(t * n) % n][0] * 1.01, 0.556, ring[int(t * n) % n][1] * 1.01), 0.0082, 3, 20, 0.0078,
          lambda s, p: mul(CANE[s], 0.95 + 0.12 * fbm(p, 14, s)), n=n)
    g.mat("wood")
    ash = S(0.55, 0.39, 0.23)
    for x in (-0.07, 0.07):             # two runners it stands on, bent up the back
        pts = spline([(x, 0.30, -0.080), (x, 0.12, -0.068), (x, 0.03, -0.060), (x, 0.006, -0.040), (x, 0.006, 0.03), (x, 0.010, 0.088)], 22)
        tube(g, pts, 0.0125, 8, lambda i, j, p: muddy(mul(ash, 1 + 0.15 * fbm(p, 14, 2)), p, 0.06, 0.8), ry=0.0065, up=lambda i: (0, 0, -1) if i < 9 else (0, -1, 0), square=0.6)
    return [build("puttony_test", g, weighted=False)]


# ------------------------------------------------------------------ the hand wagon

GREEN = S(0.17, 0.35, 0.22)
CREAM = S(0.86, 0.80, 0.62)
RED = S(0.60, 0.12, 0.07)
PLANK = S(0.52, 0.41, 0.29)
IRON = S(0.27, 0.26, 0.26)
RUST = S(0.40, 0.21, 0.11)


def iron(p, seed=0.0):
    return mix(mul(IRON, 1 + 0.2 * fbm(p, 20, seed)), RUST, 0.7 * smooth(0.05, 0.6, fbm(p, 15, seed + 4)))


STAKES = (-0.35, -0.16, 0.16, 0.35)
FLOOR, TOP, LEAN = 0.318, 0.548, 0.31     # bed floor, top of the sides, how far the sides lean out (tan)
W0, L0 = 0.235, 0.425                     # half width and half length at the floor: five buckets stand in it, like the five on a dice
AXLE = 0.28                               # the axles, this far before and behind the middle


def wall_at(h):
    """Half width and half length of the inside at height h over the floor."""
    return W0 + h * LEAN, L0 + h * LEAN * 0.6


def kocsi():
    g = Geo().mat("wood")
    for i in range(6):                  # floor boards with gaps between them
        x = (i - 2.5) * W0 / 3
        board(g, (x, FLOOR - 0.008, -L0 - 0.004), (x, FLOOR - 0.008, L0 + 0.004), W0 / 3 - 0.0045, 0.016, (1, 0, 0),
              lambda q, x_, p, i=i: muddy(mul(PLANK, 0.8 + 0.1 * ((i * 7) % 4) + 0.12 * fbm(p, 9, i)), (p[0], 0.05 + 0.02 * fbm(p, 8, 3), p[2]), 0.07, 0.55),
              warp=0.0015, seed=i)
    g.mat("painted")

    def green(q, x_, p):
        return mul(GREEN, 1.0 + 0.10 * fbm(p, 11, 3))
    for sx in (-1, 1):                  # beams under the bed
        board(g, (sx * 0.135, FLOOR - 0.038, -L0 + 0.01), (sx * 0.135, FLOOR - 0.038, L0 - 0.01), 0.034, 0.044, (1, 0, 0), green, wear=0.6)
    for z in (-0.38, 0.02, 0.38):
        board(g, (-W0 - 0.012, FLOOR - 0.028, z), (W0 + 0.012, FLOOR - 0.028, z), 0.036, 0.024, (0, 0, 1), green, wear=0.55)
    n = unit((1, -LEAN, 0))
    hs = [0.040, 0.116, 0.194]
    slat_w = [0.066, 0.066, 0.070]
    for sx in (-1, 1):
        for k, (h, w) in enumerate(zip(hs, slat_w)):
            hw, hl = wall_at(h)
            a = np.array([sx * hw, FLOOR + h, -hl - 0.004])
            b = np.array([sx * hw, FLOOR + h, hl + 0.004])
            board(g, a, b, w, 0.0125, (sx * LEAN, 1, 0), green, wear=0.85, warp=0.0015, seed=k + sx, bev=0.0022)
        for z in STAKES:
            lo, hi = wall_at(-0.036)[0] + 0.0175, wall_at(0.232)[0] + 0.0175
            f = 1 + 0.06 * (z / 0.35)
            board(g, (sx * lo, FLOOR - 0.036, z), (sx * hi, FLOOR + 0.232, z * 1.05), 0.034, 0.020, (0, 0, 1), green, wear=0.8, seed=z)
    for sz in (-1, 1):
        for k, (h, w) in enumerate(zip(hs, slat_w)):
            hw, hl = wall_at(h)
            hw -= 0.008
            board(g, (-hw, FLOOR + h, sz * hl), (hw, FLOOR + h, sz * hl), w, 0.0125, (0, 1, sz * LEAN * 0.6), green, wear=0.85, seed=k * 2 + sz, bev=0.0022)
        for x in (-0.14, 0.14):
            lo, hi = wall_at(-0.02)[1] + 0.0165, wall_at(0.232)[1] + 0.0165
            board(g, (x, FLOOR - 0.02, sz * lo), (x * 1.12, FLOOR + 0.232, sz * hi), 0.034, 0.019, (1, 0, 0), green, wear=0.8, seed=x)
    # the capping rail all round
    hw, hl = wall_at(0.236)
    hw, hl = hw + 0.004, hl + 0.004
    y = FLOOR + 0.238
    for sx in (-1, 1):
        board(g, (sx * hw, y, -hl - 0.018), (sx * hw, y, hl + 0.018), 0.040, 0.018, (1, 0, 0), green, wear=1.0, warp=0.001, seed=sx)
    for sz in (-1, 1):
        board(g, (-hw + 0.021, y, sz * hl), (hw - 0.021, y, sz * hl), 0.036, 0.0175, (0, 0, 1), green, wear=1.0, seed=sz)
    # rear axle under the back
    AX, AZ = 0.155, AXLE
    board(g, (-W0 - 0.037, AX, AZ), (W0 + 0.037, AX, AZ), 0.046, 0.046, (0, 0, 1), green, wear=0.6)
    for sx in (-1, 1):
        board(g, (sx * 0.135, AX + 0.02, AZ), (sx * 0.135, FLOOR - 0.058, AZ), 0.052, 0.036, (0, 0, 1), green, wear=0.5)
    # bolster over the front axle, and the pole that ties the two together
    board(g, (-0.18, FLOOR - 0.062, -AXLE), (0.18, FLOOR - 0.062, -AXLE), 0.056, 0.026, (0, 0, 1), green, wear=0.6)
    tube(g, [(0, 0.20, AXLE + 0.02), (0, 0.205, 0.0), (0, 0.232, 0.02 - AXLE)], 0.0135, 8, lambda i, j, p: mul(GREEN, 0.9 + 0.1 * fbm(p, 12, 2)))
    # ironwork
    g.mat("iron")
    for sx in (-1, 1):
        rod(g, (sx * (W0 + 0.022), AX, AZ), (sx * (W0 + 0.140), AX, AZ), 0.0085, None, 10, iron((sx, 0, 0)))
        tube(g, [(sx * 0.135, FLOOR - 0.062, AZ + 0.018), (sx * 0.15, AX + 0.05, AZ + 0.026), (sx * 0.20, AX + 0.015, AZ + 0.026)], 0.0042, 6, lambda i, j, p: iron(p, 1))
        for sz in (-1, 1):
            for h in (hs[0], hs[2]):   # angle irons round the corners
                hw, hl = wall_at(h)
                up = unit((sx * LEAN, 1, 0))
                box(g, (sx * (hw + 0.0072), FLOOR + h, sz * (hl - 0.03)), (0.0016, 0.028, 0.062), 0.0005, rot((0, 0, 1), -sx * math.atan(LEAN)), lambda l, p: iron(p, 2))
                box(g, (sx * (hw - 0.034), FLOOR + h, sz * (hl + 0.0072)), (0.062, 0.028, 0.0016), 0.0005, rot((1, 0, 0), sz * math.atan(LEAN * 0.6)), lambda l, p: iron(p, 2))
                for d in (0.018, 0.046):
                    screw(g, (sx * (hw + 0.0076), FLOOR + h, sz * (hl - d)), (sx, -LEAN, 0), 0.0042, iron((h, d, sx), 3))
                    screw(g, (sx * (hw - d - 0.004), FLOOR + h, sz * (hl + 0.0076)), (0, -LEAN * 0.6, sz), 0.0042, iron((h, d, sz), 3))
        for z in STAKES:
            for k, h in enumerate(hs):  # a coach bolt through every stake and slat
                x = wall_at(h)[0] + 0.0275
                f = 1 + 0.05 * (h + 0.036) / 0.268
                screw(g, (sx * x, FLOOR + h, z * f), (sx, -LEAN, 0), 0.0055, iron((z, h, sx), 5))
    for sz in (-1, 1):
        for x in (-0.14, 0.14):
            for h in hs:
                f = 1 + 0.12 * (h + 0.02) / 0.252
                screw(g, (x * f, FLOOR + h, sz * (wall_at(h)[1] + 0.026)), (0, -LEAN * 0.6, sz), 0.0055, iron((x, h, sz), 5))
    ring = [(math.cos(a) * 0.088, FLOOR - 0.0795, -AXLE + math.sin(a) * 0.088) for a in np.linspace(0, TAU, 32, endpoint=False)]
    tube(g, ring, 0.0065, 6, lambda i, j, p: iron(p, 6), closed=True, ry=0.0035, up=(0, 1, 0))
    # a hook for the lantern at the back, on the right
    hx, hz = 0.265, wall_at(0.236)[1]
    tube(g, spline([(hx, y - 0.02, hz + 0.012), (hx, y + 0.05, hz + 0.022), (hx, y + 0.115, hz + 0.045), (hx, y + 0.125, hz + 0.078), (hx, y + 0.105, hz + 0.098), (hx, y + 0.094, hz + 0.088)], 22),
         0.0036, 7, lambda i, j, p: iron(p, 9))
    # and a stout one in front, for the bucket of whoever pulls
    tube(g, spline([(0, FLOOR + 0.150, -hz - 0.012), (0, y + 0.01, -hz - 0.024), (0, y + 0.085, -hz - 0.045), (0, y + 0.118, -hz - 0.085), (0, y + 0.098, -hz - 0.128), (0, y + 0.082, -hz - 0.148), (0, y + 0.096, -hz - 0.168)], 30),
         0.0062, 8, lambda i, j, p: iron(p, 10))
    box(g, (0, FLOOR + 0.165, -hz - 0.004), (0.036, 0.062, 0.004), 0.001, rot((1, 0, 0), -math.atan(LEAN * 0.6)), lambda l, p: iron(p, 11))
    for dy in (-0.018, 0.022):
        for dx in (-0.011, 0.011):
            screw(g, (dx, FLOOR + 0.165 + dy, -hz - 0.0062), (0, -LEAN * 0.6, -1), 0.0036, iron((dx, dy, 3), 3))
    # reflectors on the tail board
    g.mat("reflector")
    for sx in (-1, 1):
        p = np.array([sx * 0.215, FLOOR + hs[0], wall_at(hs[0])[1] + 0.0068])
        turned(g, p, p + unit((0, -LEAN * 0.6, 1)) * 0.007, [(0, 0.0195), (0.6, 0.0195), (0.8, 0.0165), (1, 0.0155)], 20, S(0.75, 0.06, 0.04))
    parts = [build("kocsi_test", g)]

    # painted decoration: three strips a side that lie on the slats, and the plate on the tail board
    d = Geo().mat("festes")
    for sx in (-1, 1):
        for k, (h, w) in enumerate(zip(hs, slat_w)):
            hw, hl = wall_at(h)
            a = np.array([sx * hw, FLOOR + h, -hl - 0.004])
            b = np.array([sx * hw, FLOOR + h, hl + 0.004])
            half = 0.32
            y0 = h - w / 2 + 0.003
            y1 = h + w / 2 - 0.003
            ids = []
            for i in range(9):
                for yy in (-w / 2 + 0.003, w / 2 - 0.003):
                    ids.append(d.vert(on_board(a, b, w, 0.0125, (sx * LEAN, 1, 0), yy, -half + 2 * half * i / 8, 0.0005, 1, 0.0015, k + sx, -sx)))
            for i in range(8):
                a0, a1, b0, b1 = ids[i * 2], ids[i * 2 + 1], ids[i * 2 + 2], ids[i * 2 + 3]
                u0, u1 = i / 8, (i + 1) / 8
                if sx > 0:
                    u0, u1 = 1 - u0, 1 - u1
                v0, v1 = 0.25 + 0.75 * y0 / 0.232, 0.25 + 0.75 * y1 / 0.232
                q = (a0, b0, b1, a1)
                uv = [(u0, v0), (u1, v0), (u1, v1), (u0, v1)]
                d.face(q if sx < 0 else q[::-1], uv if sx < 0 else uv[::-1])
    p = np.array([0, FLOOR + hs[1] - 0.001, wall_at(hs[1])[1]])
    tilt = rot((1, 0, 0), math.atan(LEAN * 0.6))
    q = [p + tilt @ np.array([x, y_, 0.0105]) for x, y_ in ((-0.082, -0.019), (0.082, -0.019), (0.082, 0.019), (-0.082, 0.019))]
    ids = [d.vert(v) for v in q]
    d.face(ids, [(0.0, 0.0), (1.0, 0.0), (1.0, 0.232), (0.0, 0.232)])
    parts.append(build("kocsi_festes", d, weighted=False, recalc=False))
    e = Geo().mat("steel")
    box(e, p + tilt @ np.array([0, 0, 0.0085]), (0.168, 0.042, 0.003), 0.0008, tilt, S(0.6, 0.6, 0.62))
    for x in (-0.075, 0.075):
        screw(e, p + tilt @ np.array([x, 0, 0.0108]), tilt @ np.array([0, 0, 1]), 0.003, IRON)
    parts.append(build("kocsi_tabla", e))

    # the front axle, turning on the bolster
    f = Geo().mat("painted")
    FX = 0.130

    def fg(q, x_, p):
        return mul(GREEN, 1.0 + 0.1 * fbm(p, 11, 8))
    board(f, (-W0 - 0.027, FX, 0), (W0 + 0.027, FX, 0), 0.046, 0.044, (0, 0, 1), fg, wear=0.65)
    board(f, (-0.085, FX + 0.05, 0), (0.085, FX + 0.05, 0), 0.050, 0.056, (0, 0, 1), fg, wear=0.4)
    for sx in (-1, 1):                  # the fork the drawbar hangs in
        board(f, (sx * 0.075, FX + 0.002, 0.03), (sx * 0.030, FX + 0.002, -0.118), 0.034, 0.020, (0, 1, 0), fg, wear=0.8)
    f.mat("iron")
    ring = [(math.cos(a) * 0.088, FLOOR - 0.0875, math.sin(a) * 0.088) for a in np.linspace(0, TAU, 32, endpoint=False)]
    tube(f, ring, 0.0065, 6, lambda i, j, p: iron(p, 6), closed=True, ry=0.0035, up=(0, 1, 0))
    rod(f, (0, FX - 0.03, 0), (0, FLOOR - 0.07, 0), 0.008, None, 10, IRON)
    for sx in (-1, 1):
        rod(f, (sx * (W0 + 0.012), FX, 0), (sx * (W0 + 0.130), FX, 0), 0.0085, None, 10, iron((sx, 1, 0)))
        screw(f, (sx * 0.048, FX + 0.002, -0.105), (sx, 0, -0.3), 0.0085, iron((sx, 2, 0)))
    rod(f, (-0.047, FX + 0.002, -0.105), (0.047, FX + 0.002, -0.105), 0.0055, None, 8, IRON)
    parts.append(build("kocsi_elso", f))

    # the drawbar, from its bolt out to the cross grip
    r = Geo().mat("painted")
    L = 0.86
    tube(r, [(0, 0, 0.015), (0, 0, -0.06), (0, 0.004, -0.3), (0, 0.004, -0.6), (0, 0, -L + 0.03)], [0.0175, 0.018, 0.0165, 0.0145, 0.0135], 10,
         lambda i, j, p: worn(mul(GREEN, 1 + 0.1 * fbm(p, 10, 5)), 0.35 + 0.3 * smooth(-0.5, -0.8, p[2]) + 0.25 * fbm(p, 12, 6)),
         ry=[0.0150, 0.0155, 0.0150, 0.0140, 0.0135], up=(0, 1, 0), square=0.35)
    r.mat("iron")
    for z in (-0.018, -0.075):
        tube(r, [(math.cos(a) * 0.0192, math.sin(a) * 0.0168, z) for a in np.linspace(0, TAU, 16, endpoint=False)], 0.0028, 5, lambda i, j, p: iron(p, 7), closed=True)
    turned(r, (0, 0, -L + 0.055), (0, 0, -L + 0.008), [(0, 0.0155), (0.7, 0.0155), (0.85, 0.0135), (1, 0.011)], 14, lambda t, k, p: iron((p[0], p[1], t), 8))
    ring = [(0, math.sin(a) * 0.0165, -L + math.cos(a) * 0.0165) for a in np.linspace(0, TAU, 16, endpoint=False)]
    tube(r, ring, 0.0042, 7, lambda i, j, p: iron(p, 9), closed=True)
    r.mat("wood")
    wd = S(0.60, 0.42, 0.25)
    turned(r, (-0.082, 0, -L), (0.082, 0, -L), [(0, 0.0095), (0.03, 0.0122), (0.09, 0.0132), (0.12, 0.0116), (0.15, 0.0126), (0.32, 0.0136), (0.44, 0.0126), (0.5, 0.0122),
                                                 (0.56, 0.0126), (0.68, 0.0136), (0.85, 0.0126), (0.88, 0.0116), (0.91, 0.0132), (0.97, 0.0122), (1, 0.0095)], 16,
           lambda t, k, p: mul(mix(wd, S(0.3, 0.19, 0.11), 0.55 * smooth(-0.2, 0.5, fbm(p, 30, 2))), 0.65 if k in (4, 12) else 1.0))
    parts.append(build("kocsi_rud", r))
    parts.append(wheel("kocsi_kerek_h", 0.155, 8))
    parts.append(wheel("kocsi_kerek_e", 0.130, 7))
    parts.append(lantern())
    return parts


def wheel(name, R, spokes):
    """A wooden wheel with an iron tyre; the axle runs along x."""
    g = Geo().mat("painted")
    X = np.array([[0, 1, 0], [1, 0, 0], [0, 0, -1]], float)      # lathe's y -> x
    w = 0.0135

    def red(t, k, p):
        joint = min(abs((t / TAU * 4) % 1.0), 1 - abs((t / TAU * 4) % 1.0))
        c = mul(RED, (1.0 + 0.1 * fbm((p[0] * 3, t * 2, 0), 5, 1)) * (0.35 if joint < 0.012 else 1.0))
        edge = 0.75 if k in (1, 2, 4, 5) else 0.12
        return worn(muddy(c, (p[0], 0.02 + 0.03 * fbm((t, p[1], 1), 3, 2), 0), 0.06, 0.6), edge * (0.55 + 0.6 * fbm((math.cos(t), math.sin(t), k), 4.0, 7)))
    r0, r1 = R - 0.034, R - 0.005
    lathe(g, [(r1, -w), (r0 + 0.004, -w), (r0, -w + 0.004), (r0, w - 0.004), (r0 + 0.004, w), (r1, w)], 48, red, (0, 0, 0), X, close=True)
    for i in range(spokes):
        a = TAU * (i + 0.5) / spokes
        d = np.array([0, math.cos(a), math.sin(a)])
        side = np.array([0, -math.sin(a), math.cos(a)])
        prof = [(0.0, 0.0098), (0.22, 0.0098), (0.38, 0.0072), (0.75, 0.0066), (1.0, 0.0078)]
        turned(g, d * 0.022, d * (r0 + 0.003), prof, 8,
               lambda t, k, p, i=i: worn(muddy(mul(RED, 0.95 + 0.12 * fbm((p[1], i, t), 14, i)), (p[0], 0.03, 0), 0.05, 0.4), 0.5 * smooth(-0.1, 0.7, fbm((p[1] * 2, i * 3, t), 9, i))))
    hub = [(0, 0.0205), (0.06, 0.0225), (0.28, 0.0240), (0.36, 0.0295), (0.5, 0.0315), (0.64, 0.0295), (0.72, 0.0240), (0.94, 0.0225), (1, 0.0205)]
    turned(g, (-0.036, 0, 0), (0.036, 0, 0), hub, 20, lambda t, k, p: worn(mul(RED, 0.92 + 0.1 * fbm(p, 20, 3)), 0.3 * smooth(0, 0.6, fbm(p, 28, 4))))
    g.mat("iron")
    tyre = [(R - 0.0055, -w - 0.0012), (R - 0.0014, -w - 0.0012), (R, -w + 0.002), (R, w - 0.002), (R - 0.0014, w + 0.0012), (R - 0.0055, w + 0.0012)]
    lathe(g, tyre, 48, lambda t, k, p: mix(iron((math.cos(t), math.sin(t), k * 0.1), 3), S(0.55, 0.54, 0.53), 0.5 if k in (2, 3) else 0.0), (0, 0, 0), X, close=True)
    for s in (-1, 1):
        for x in (0.030, 0.0135):
            r = 0.0236 if x > 0.02 else 0.0286
            tube(g, [(s * x, math.cos(a) * r, math.sin(a) * r) for a in np.linspace(0, TAU, 20, endpoint=False)], 0.0022, 5, lambda i, j, p: iron(p, 4), closed=True, ry=0.0040, up=(1, 0, 0))
        turned(g, (s * 0.036, 0, 0), (s * 0.052, 0, 0), [(0, 0.0125), (0.5, 0.0125), (0.6, 0.0105), (0.9, 0.0095), (1, 0.006)], 12, iron((s, 0, 1), 5))
        rod(g, (s * 0.0415, -0.017, 0), (s * 0.0415, 0.017, 0), 0.0024, None, 6, IRON)
    return build(name, g)


def lantern():
    """A little storm lantern that hangs from the hook at the back; its origin is the top of the ring."""
    g = Geo().mat("painted_steel")
    c = S(0.66, 0.15, 0.09)

    def red(t, k, p):
        return worn(mul(c, 1 + 0.1 * fbm(p, 30, 3)), 0.55 * smooth(0.1, 0.7, fbm((p[0], p[1], t), 24, 4)))
    lathe(g, [(0, -0.150), (0.030, -0.150), (0.033, -0.147), (0.033, -0.127), (0.029, -0.120), (0.014, -0.116), (0.0, -0.116)], 24, red, close=False)
    lathe(g, [(0.0, -0.030), (0.008, -0.030), (0.010, -0.036), (0.012, -0.044), (0.026, -0.050), (0.027, -0.053), (0.014, -0.056), (0.0, -0.056)], 24, red, close=False)
    for sx in (-1, 1):
        tube(g, spline([(sx * 0.027, -0.128, 0), (sx * 0.0365, -0.108, 0), (sx * 0.0365, -0.075, 0), (sx * 0.024, -0.050, 0), (sx * 0.008, -0.040, 0)], 14), 0.0033, 7, c)
    g.mat("wire")
    tube(g, spline([(-0.024, -0.052, 0), (-0.034, -0.03, 0), (-0.018, -0.006, 0), (0, 0, 0), (0.018, -0.006, 0), (0.034, -0.03, 0), (0.024, -0.052, 0)], 22), 0.0014, 5, S(0.5, 0.5, 0.52))
    for k in range(4):
        a = TAU * (k + 0.5) / 4
        tube(g, spline([(math.cos(a) * 0.014, -0.117, math.sin(a) * 0.014), (math.cos(a) * 0.0265, -0.100, math.sin(a) * 0.0265),
                        (math.cos(a) * 0.0265, -0.080, math.sin(a) * 0.0265), (math.cos(a) * 0.014, -0.057, math.sin(a) * 0.014)], 10), 0.0010, 4, S(0.5, 0.5, 0.52))
    g.mat("glass")
    lathe(g, [(0.013, -0.117), (0.0235, -0.100), (0.0245, -0.090), (0.0225, -0.076), (0.0125, -0.057)], 20, (1, 1, 1), close=False)
    g.mat("flame")
    lathe(g, [(0.0, -0.114), (0.0045, -0.107), (0.0052, -0.101), (0.0032, -0.092), (0.0, -0.082)], 10, (1, 1, 1), close=False)
    return build("kocsi_lampas", g)


# ------------------------------------------------------------------ the tools

STEEL = S(0.66, 0.67, 0.69)


def steel(p, seed=0.0):
    c = mul(STEEL, 1 + 0.08 * fbm(p, 24, seed))
    return mix(c, S(0.36, 0.22, 0.13), 0.45 * smooth(0.25, 0.8, fbm(p, 19, seed + 3)))


def csipesz():
    """One arm of the tongs, hinged at the origin and reaching along -z; it opens towards +x."""
    LEN = 0.545
    g = Geo().mat("steel")
    ns, nq = 46, 11

    def shape(s, q):
        """Outer face of the pressed channel at s (0..1 along) and q (-1..1 across)."""
        w = np.interp(s, [0, 0.05, 0.2, 0.45, 0.72, 0.84, 0.93, 1.0], [0.0165, 0.019, 0.023, 0.021, 0.0165, 0.0225, 0.032, 0.030])
        d = np.interp(s, [0, 0.05, 0.2, 0.72, 0.85, 0.93, 1.0], [0.0035, 0.0058, 0.0066, 0.0052, 0.0075, 0.0098, 0.0060])
        bow = 0.0055 * math.sin(math.pi * min(1.0, s / 0.92))
        rib = 0.0016 * smooth(0.36, 0.44, s) * smooth(0.80, 0.74, s) * math.exp(-(q / 0.26) ** 2)
        x = bow + d * (1 - abs(q) ** 2.6) + rib
        end = 1.0
        if s > 0.9:
            k = (s - 0.9) / 0.1
            end = 1 + k * (0.018 * (1 - q * q) + 0.0055 * math.cos(3 * math.pi * q) - 0.018)
        return np.array([x, q * w / 2, -(0.004 + s * LEN) * end])
    outer, inner = [], []
    for i in range(ns):
        s = i / (ns - 1)
        ro, ri = [], []
        for j in range(nq):
            q = -1 + 2 * j / (nq - 1)
            p = shape(s, q)
            e = 1e-3
            du = shape(min(1, s + e), q) - shape(max(0, s - e), q)
            dv = shape(s, min(1, q + e)) - shape(s, max(-1, q - e))
            n = unit(np.cross(du, dv))
            if n[0] < 0:
                n = -n
            ro.append(g.vert(p, steel(p, 1)))
            pi = p - n * 0.0013
            ri.append(g.vert(pi, mul(steel(p, 2), 0.85)))
        outer.append(ro)
        inner.append(ri)

    def quad(a, b, c, d):
        g.face((a, b, c, d), [(-g.v[k][2], g.v[k][1]) for k in (a, b, c, d)])
    for i in range(ns - 1):
        for j in range(nq - 1):
            quad(outer[i][j], outer[i][j + 1], outer[i + 1][j + 1], outer[i + 1][j])
            quad(inner[i][j], inner[i + 1][j], inner[i + 1][j + 1], inner[i][j + 1])
        quad(outer[i][0], outer[i + 1][0], inner[i + 1][0], inner[i][0])
        quad(outer[i][-1], inner[i][-1], inner[i + 1][-1], outer[i + 1][-1])
    for j in range(nq - 1):
        quad(outer[0][j], inner[0][j], inner[0][j + 1], outer[0][j + 1])
        quad(outer[-1][j], outer[-1][j + 1], inner[-1][j + 1], inner[-1][j])
    # the dipped red grip, ridged where the fingers go
    g.mat("rubber")
    pts, rx, ry = [], [], []
    for i in range(34):
        q = i / 33.0
        s = 0.035 + 0.235 * q
        p = shape(s, 0.0)
        w = np.interp(s, [0, 0.05, 0.2, 0.45], [0.0165, 0.019, 0.023, 0.021])
        ridge = 0.0006 * math.cos(q * 33 * TAU / 3) * smooth(0.16, 0.24, q) * smooth(0.92, 0.84, q)
        lip = 0.0012 * math.exp(-((q - 0.965) / 0.03) ** 2)
        pts.append((p[0] - 0.0030, 0, p[2]))
        rx.append(0.0062 + ridge + lip)
        ry.append(w / 2 + 0.0022 + ridge + lip)
    red = S(0.62, 0.10, 0.07)
    tube(g, pts, rx, 14, lambda i, j, p: mix(red, S(0.2, 0.13, 0.09), 0.5 * smooth(0.0, 0.7, fbm(p, 32, 5))), ry=ry, up=(0, 1, 0), square=0.25)
    arm = build("csipesz_kar", g)
    # the hinge: a rolled spring round a pin, with a ring to hang it by
    h = Geo().mat("steel")
    rod(h, (0, -0.0115, 0.0), (0, 0.0115, 0.0), 0.0032, None, 10, steel((0, 0, 0)))
    for y in (-0.0115, 0.0115):
        screw(h, (0, y, 0), (0, math.copysign(1, y), 0), 0.0052, STEEL)
    band = [(-0.0052, 0, -0.020), (-0.0056, 0, -0.004), (-0.0044, 0, 0.0052), (0, 0, 0.0076), (0.0044, 0, 0.0052), (0.0056, 0, -0.004), (0.0052, 0, -0.020)]
    tube(h, spline(band, 18), 0.0008, 6, lambda i, j, p: steel(p, 6), ry=0.0088, up=(0, 1, 0), square=0.8, caps="flat")
    ring = [(0, math.sin(a) * 0.0135, 0.0205 + math.cos(a) * 0.0135) for a in np.linspace(0, TAU, 22, endpoint=False)]
    tube(h, ring, 0.0016, 6, S(0.55, 0.55, 0.56), closed=True)
    return [arm, build("csipesz_zsaner", h)]


def handle(g, z0, z1, r0, r1, tone, seed, dip=S(0.42, 0.09, 0.06)):
    """A turned ash handle from its butt at z0 to z1, the butt end dipped in paint and drilled."""
    g.mat("wood")
    L = z0 - z1

    def wood(t, k, p):
        q = p[1]
        c = mul(tone, 1.0 + 0.10 * fbm((math.cos(t) * 0.02, q * 0.5, math.sin(t) * 0.02), 20, seed))
        # darker and shinier where hands have held it for years
        return mix(c, mul(tone, 0.55), 0.5 * smooth(0.18, 0.02, abs(q - z0)) + 0.25 * smooth(0.55, 0.8, q / L))
    prof = [(0.035 / L, r0 * 0.995), (0.12 / L, r0 * 1.0), (0.2, r0 * 0.985), (0.4, r0 * 0.95 + r1 * 0.05), (0.7, (r0 + r1) / 2), (1.0, r1)]
    turned(g, (0, 0, z0), (0, 0, z1), prof, 16, wood)
    g.mat("painted")
    turned(g, (0, 0, z0 + 0.0), (0, 0, z0 - 0.042), [(0, r0 * 0.80), (0.05, r0 * 0.95), (0.13, r0 * 1.03), (0.95, r0 * 1.035), (1, r0 * 1.0)], 16,
           lambda t, k, p: worn(dip, 0.85 * smooth(-0.1, 0.6, fbm((math.cos(t), p[1] * 40, math.sin(t)), 1.6, seed)) if k > 1 else 0.6))
    # the leather thong it hangs by
    g.mat("leather")
    th = S(0.30, 0.18, 0.10)
    pts = spline([(0, r0 * 0.7, z0 - 0.018), (0.001, r0 * 1.35, z0 - 0.014), (0.004, r0 * 0.7, z0 + 0.018), (0.007, -0.004, z0 + 0.045), (0.002, -0.013, z0 + 0.060),
                  (-0.005, -0.006, z0 + 0.046), (-0.003, -r0 * 0.7, z0 + 0.018), (0, -r0 * 1.35, z0 - 0.014), (0, -r0 * 0.7, z0 - 0.018)], 40)
    tube(g, pts, 0.0021, 6, th)


def kanal():
    g = Geo()
    handle(g, 0.085, -0.625, 0.0138, 0.0112, S(0.63, 0.45, 0.27), 3)
    g.mat("steel")
    turned(g, (0, 0, -0.585), (0, 0, -0.668), [(0, 0.0134), (0.04, 0.0140), (0.1, 0.0134), (0.55, 0.0128), (0.75, 0.0100), (1, 0.0062)], 16, lambda t, k, p: steel((p[0], p[1], t), 2))
    screw(g, (0, 0.0128, -0.608), (0, 1, 0), 0.0036, STEEL)
    c = np.array([0, -0.012, -0.752])
    R, D = 0.062, 0.050
    # the neck splits and runs round into the rim
    for sx in (-1, 1):
        a = np.linspace(math.radians(90 - 16), math.radians(-20), 10)
        rim = [(sx * math.cos(t) * R, c[1], c[2] + math.sin(t) * R) for t in a]
        tube(g, spline([(sx * 0.002, 0.0, -0.655), (sx * 0.004, -0.003, -0.672)] + rim[:3], 14), 0.0031, 7, lambda i, j, p: steel(p, 4))
    tube(g, [(math.cos(t) * R, c[1], c[2] + math.sin(t) * R) for t in np.linspace(0, TAU, 44, endpoint=False)], 0.0034, 8, lambda i, j, p: steel(p, 4), closed=True)
    # a wire bowl: a woven mesh pressed into shape
    def bowl(x, z):
        q = min(1.0, (x * x + z * z) / (R * R))
        return c[1] - D * math.sqrt(1 - q) ** 0.9
    m = 7
    for i in range(-m, m + 1):
        o = i * R / (m + 0.6)
        half = math.sqrt(R * R - o * o)
        for ax in (0, 1):
            pts = []
            n = 15
            for k in range(n):
                t = math.sin((k / (n - 1) - 0.5) * math.pi) * half
                x, z = (t, o) if ax else (o, t)
                pts.append((x, bowl(x, z) + (0.0007 if (k + i) % 2 else -0.0007), c[2] + z))
            tube(g, pts, 0.00095, 4, lambda q, j, p: mul(steel(p, 7), 0.92), caps="flat")
    return [build("kanal_test", g)]


def gereblye():
    g = Geo()
    handle(g, 0.095, -0.795, 0.0150, 0.0124, S(0.58, 0.41, 0.25), 9, S(0.16, 0.30, 0.20))
    g.mat("painted_steel")
    grn = S(0.15, 0.32, 0.21)

    def paint(p, w=0.4, seed=1.0):
        return worn(mul(grn, 1 + 0.08 * fbm(p, 18, seed)), w * (0.5 + 0.8 * fbm(p, 22, seed + 2)))
    turned(g, (0, 0, -0.745), (0, 0, -0.822), [(0, 0.0150), (0.05, 0.0157), (0.12, 0.0150), (0.6, 0.0142), (1, 0.0112)], 16, lambda t, k, p: paint((p[0], p[1], t), 0.7))
    screw(g, (0, 0.0142, -0.772), (0, 1, 0), 0.004, STEEL)
    hc = np.array([0, -0.020, -0.868])
    W = 0.172
    for sx in (-1, 1):                  # the bow
        pts = spline([(sx * 0.003, 0, -0.812), (sx * 0.020, 0.001, -0.828), (sx * 0.060, -0.004, -0.838), (sx * 0.112, -0.012, -0.850), (sx * 0.140, -0.019, hc[2] + 0.004)], 18)
        tube(g, pts, np.linspace(0.0056, 0.0044, 18), 8, lambda i, j, p: paint(p, 0.5))
    tube(g, [(x, hc[1], hc[2]) for x in np.linspace(-W, W, 15)], 0.0042, 8, lambda i, j, p: paint(p, 0.75 if j in (1, 2, 5, 6) else 0.3, 4.0), ry=0.0088, up=(0, 1, 0), square=0.75, caps="flat")
    for k in range(12):
        x = -W + 0.012 + (2 * W - 0.024) * k / 11
        pts = spline([(x, hc[1] - 0.002, hc[2]), (x, hc[1] - 0.030, hc[2] - 0.013), (x, hc[1] - 0.066, hc[2] - 0.014), (x, hc[1] - 0.096, hc[2] + 0.004), (x, hc[1] - 0.112, hc[2] + 0.024)], 12)
        tube(g, pts, np.concatenate([np.full(3, 0.0046), np.linspace(0.0044, 0.0016, 9)]), 6,
             lambda i, j, p: worn(paint(p, 0.4, 7.0), 0.15 + 1.1 * smooth(hc[1] - 0.05, hc[1] - 0.1, p[1])), ry=np.linspace(0.0034, 0.0018, 12), up=(0, 0, 1), square=0.5)
    return [build("gereblye_test", g)]


ALL = [zsak, vodor, zomanc, kosar, puttony, kocsi, csipesz, kanal, gereblye]


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    done = []
    for fn in ALL:
        if ONLY and fn.__name__ not in ONLY:
            continue
        parts = fn()
        bake = [o for o in parts if not o.name.endswith(("festes", "lampas")) and not o.data.shape_keys]
        # wheels stand at the origin while modelled: shade them on their own
        alone = [o for o in bake if "kerek" in o.name or o.name in ("kocsi_elso", "kocsi_rud", "csipesz_zsaner")]
        for o in alone:
            bake_ao([o], 0.75, 32, 0.08)
        rest = [o for o in bake if o not in alone]
        if rest:
            bake_ao(rest, 0.8, 32, 0.14)
        for o in parts:
            print("part %-16s %6d tris  %s" % (o.name, tris(o), [m.name for m in o.data.materials]))
        done += parts
    export(OUT, done)
    print("exported", OUT)


if __name__ == "__main__":
    main()
