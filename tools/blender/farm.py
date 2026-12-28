"""The snail ranch and the pumpkin patch behind the snail base, modelled in Blender and exported to one GLB.

  blender -b --factory-startup --python tools/blender/farm.py -- assets/props/farm.glb [part ...]

  ranch         a pen 3.8 by 2.6 m: split rails over a board with a copper strip that no snail will cross, a gateway
                (towards +z) with the name over it, the snails' own red barn, boards to sleep under, trough and pan
  ranch_telek   its plot before that: pegs, string, the posts and rails laid ready, a marker
  tokagy        the pumpkin patch, 5.4 by 2.6 m, its board towards +z
  tok_telek     its plot before that

Every part stands on the ground at y = 0. Materials are named as in scripts/gear.gd; the painted words come from
tools/jelek.py.
"""
import json
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy  # noqa: E402
import numpy as np  # noqa: E402
from epulet import Plane, Slope, arch, rect  # noqa: E402
from garden import crumbs, earth  # noqa: E402
from hazak import corners, opening  # noqa: E402
from pajta import IRON, leaf, siding, vane  # noqa: E402
from pics import sticker  # noqa: E402
from plants import blade, blob, grass, lettuce, stem  # noqa: E402
from shapes import S, TAU, Geo, bake_ao, box, build, export, fbm, lathe, loft, mix, mul, rod, rot, screw, smooth, spline, tris, tube, turned, unit, worn  # noqa: E402
from shed import beam, spade  # noqa: E402
from things import placed, ry  # noqa: E402
from usa import PAINT, bar, caps, casing, eaves, face, fret, lath, paint, reveal, shingles, stick  # noqa: E402

ARGS = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
OUT = ARGS[0] if ARGS else "farm.glb"
ONLY = ARGS[1:]
SIGNS = json.load(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "jelek.json")))

GREY = S(0.52, 0.475, 0.41)              # split cedar after some winters
FRESH = S(0.70, 0.54, 0.36)
BARN = S(0.485, 0.130, 0.100)
SLATE = S(0.345, 0.335, 0.325)
STRAW = S(0.80, 0.68, 0.40)
STRING = S(0.86, 0.82, 0.70)
RX, RZ = 1.9, 1.3                        # half the pen's length and width
BARN_AT = (1.15, 0.0, -0.60)
TX, TZ = 2.7, 1.3                        # half the patch's


def sign(name):
    """(u0, v0, u1, v1) of a piece of assets/textures/jelek.png, and how many times as wide as high it is."""
    x, y, w, h = SIGNS[name]
    W, H = SIGNS["_"]
    return (x / W, 1 - (y + h) / H, (x + w) / W, 1 - y / H), w / h


def painted(g, name, P, x, y, w, d=0.0, mat="jelek"):
    """That piece on a plane, its middle at (x, y) and w wide."""
    r, k = sign(name)
    h = w / k
    g.mat(mat)
    s0 = len(g.f)
    sticker(g, lambda u, v: P(x + (u - 0.5) * w, y + (v - 0.5) * h, d), 1, 1, r)
    g.turn(s0, P.n)


def log(g, pts, r0, r1, col=GREY, seed=0.0, seg=9, mat="beam"):
    """A pole with the bark off, checked by the sun along its length."""
    P = spline(pts, max(5, 3 * len(pts)))
    n = len(P)
    tube(g.mat(mat), P, [(r0 + (r1 - r0) * i / (n - 1)) * (1 + 0.05 * fbm((i, seed, 0), 0.7, seed)) for i in range(n)], seg,
         lambda i, k, p: mul(col, 0.80 + 0.30 * fbm((k * 1.7, i * 0.22, seed), 1.0, seed) + 0.16 * fbm(p, 9, seed + 1)), caps="flat")
    return P


def split(g, a, b, r, seed, col=GREY):
    """A split rail: five rough faces, thinner at the ends where the posts hold it."""
    rnd = random.Random(seed)
    a, b = np.asarray(a, float), np.asarray(b, float)
    d = unit(b - a)
    s = unit(np.cross(d, (0, 1, 0)))
    u = np.cross(s, d)
    ang = sorted(TAU * (i + rnd.uniform(-0.22, 0.22)) / 5 for i in range(5))
    rad = [rnd.uniform(0.82, 1.18) for _ in ang]
    tone = mul(col, rnd.uniform(0.84, 1.12))
    rows = []
    sag = rnd.uniform(0.002, 0.010)
    n = 7
    for i in range(n):
        t = i / (n - 1)
        k = r * (0.72 + 0.28 * smooth(0.0, 0.14, t) * smooth(1.0, 0.86, t))
        c = a + (b - a) * t + s * 0.004 * math.sin(t * 5 + seed) - u * sag * math.sin(math.pi * t)
        rows.append([c + s * math.cos(q) * k * e * (1 + 0.07 * math.sin(i * 1.7 + q * 3)) + u * math.sin(q) * k * e * 0.86 for q, e in zip(ang, rad)])
    f0 = len(g.f)
    L = float(np.linalg.norm(b - a))
    loft(g.mat("beam"), rows, lambda p, i, k: mul(tone, 0.86 + 0.28 * fbm((k * 2.3, i * 0.4, seed), 1.0, seed) + 0.10 * (k == 1)), caps=(True, True), uv=lambda i, k: (seed * 0.37 + L * i / (n - 1), seed * 0.21 + k * r * 1.25))
    for i in range(f0, len(g.f)):
        g.set[i] = True


def copper(l, p):
    c = mul(S(0.74, 0.40, 0.24), 0.82 + 0.34 * fbm(p, 6, 3))
    return mix(c, S(0.32, 0.55, 0.47), 0.75 * smooth(0.12, 0.50, fbm(p, 5, 8) + 0.25 * fbm(p, 21, 2)))


def paling(g, a, b, seed, posts=(True, True), n=2, rails=(0.225, 0.395)):
    """One stretch of the pen's side: the board with its copper, two rails and the posts."""
    a, b = np.asarray(a, float), np.asarray(b, float)
    d = unit(b - a)
    out = np.cross(d, (0, 1, 0))
    L = float(np.linalg.norm(b - a))
    up = lambda y: np.array([0.0, y, 0.0])
    beam(g.mat("beam"), a + up(0.052), b + up(0.052), 0.135, 0.022, (0, 1, 0), seed * 2.3, mul(GREY, 0.88), max(2, int(L / 0.3)), 0.002)
    M = np.stack([d, (0, 1, 0), -out], axis=1)
    box(g.mat("rez"), (a + b) / 2 + up(0.103), (L, 0.030, 0.0268), 0.0012, M, copper)
    for i in range(max(2, int(L / 0.24))):
        q = a + d * L * (i + 0.5) / max(2, int(L / 0.24)) + up(0.103)
        for s in (-1, 1):
            screw(g.mat("iron"), q + out * s * 0.0134, out * s, 0.0040, S(0.30, 0.25, 0.20))
    for i in range(n):
        p, q = a + d * L * i / n, a + d * L * (i + 1) / n
        for j, y in enumerate(rails):
            e = 0.030 * (1 if (i + j) % 2 else -1)       # (two rails lie side by side in every post)
            split(g, p - d * 0.05 + up(y) + out * e * 0.5, q + d * 0.05 + up(y + 0.008 * math.sin(seed + i * 2 + j)) + out * e * 0.5, 0.0255, seed * 17 + i * 5 + j)
    for i in range(n + 1):
        if (i == 0 and not posts[0]) or (i == n and not posts[1]):
            continue
        q = a + d * L * i / n
        w = 0.005 * math.sin(seed * 3 + i)
        log(g, [q + up(-0.22), q + (w, 0.24, w), q + (w * 2, 0.50, -w)], 0.040, 0.036, mul(GREY, 0.92), seed + i * 1.3, 10)
        lathe(g, [(0.0, 0.507), (0.024, 0.505), (0.0365, 0.494)], 10, mul(GREY, 1.12), q + (w * 2, 0, -w), close=False)


# ------------------------------------------------------------------ the snails' own barn

def barnlet(g, t):
    """Built twice as large as it will stand, so that its boards keep their grain; the gable with the door towards +x."""
    HX, HZ, PLATE, FOOT = 0.76, 0.98, 0.90, 0.11
    BREAK, STEEP, FLAT = 0.58, 1.70, 0.50
    BEND = PLATE + (HZ - BREAK) * STEEP
    RIDGE = BEND + BREAK * FLAT
    OX, OZ = 0.17, 0.10
    red, trim = paint(BARN, 151.0, 0.10, FOOT), paint(PAINT, 153.0, 0.16, FOOT)

    def over(z):
        z = abs(z)
        return PLATE + (HZ - z) * STEEP if z > BREAK else BEND + (BREAK - z) * FLAT
    under = lambda z: over(z) - 0.040 * math.hypot(1, STEEP if abs(z) > BREAK else FLAT)
    F, R, L, B = Plane((0, 0, HZ)), Plane((HX, 0, 0), (0, 0, -1)), Plane((-HX, 0, 0), (0, 0, 1)), Plane((0, 0, -HZ), (-1, 0, 0))
    dw, dh = 0.37, 0.98
    way = rect(-dw, 0.05, dw, dh)
    hay = rect(-0.20, 1.17, 0.20, 1.50)
    holes = [rect(s * 0.66 - 0.085, FOOT, s * 0.66 + 0.085, FOOT + 0.20) for s in (-1, 1)]
    side = under(HZ)
    siding(g, R, -HZ, HZ, FOOT, under, [way, hay] + holes, red, 154, 0.14)
    siding(g, L, -HZ, HZ, FOOT, under, [], red, 155, 0.14)
    win = opening(0.0, 0.36, 0.40, 0.32)
    for P, seed, h in ((F, 156, [win]), (B, 157, [win])):
        siding(g, P, -HX, HX, FOOT, lambda x: side, h, red, seed, 0.14)
        bar(g.mat("fal"), P, -HX, side - 0.105, HX, side, 0.0, 0.034, trim)
        casing(g, P, win, trim, w=0.060, head=0.070)
        reveal(g, P, win, trim, d1=-0.06)
        face(g.mat("filc"), P, [(a, b, -0.055) for a, b in win], (0, 0, 1), S(0.030, 0.022, 0.016))
        for x in (-0.07, 0.07):                 # chicken wire would let them out: bars
            rod(g.mat("iron"), P(x, 0.36, -0.02), P(x, 0.68, -0.02), 0.010, None, 7, IRON)
    for P in (R, L):
        for s in (-1, 1):
            for a, ya, b, yb, q in ((HZ, PLATE, BREAK, BEND, STEEP), (BREAK, BEND, 0.0, RIDGE, FLAT)):
                k = (0.040 + 0.050) * math.hypot(1, q)
                lath(g.mat("fal"), P, (s * a, ya - k), (s * b, yb - k), 0.100, 0.0, 0.032, trim, 0.004, 0.6)
    corners(g, trim, [(sx * HX, sz * HZ, side) for sx in (-1, 1) for sz in (-1, 1)], FOOT + 0.01, side, 0.095, 0.034)
    # it stands on squared timber laid on the ground
    dark = lambda p: mul(S(0.36, 0.30, 0.235), 0.82 + 0.30 * fbm((p[0] * 2, p[1] * 8, p[2] * 2), 1.5, 4))
    for s in (-1, 1):
        stick(g.mat("beam"), (-HX - 0.05, 0.050, s * (HZ + 0.005)), (HX + 0.05, 0.050, s * (HZ + 0.005)), 0.12, 0.10, (0, 1, 0), dark, 0.010, 0.4)
        stick(g, (s * (HX + 0.005), 0.050, -HZ + 0.06), (s * (HX + 0.005), 0.050, HZ - 0.06), 0.12, 0.10, (0, 1, 0), dark, 0.010, 0.4)
    # the big door: one leaf stands open
    reveal(g, R, way, trim, d0=0.03, d1=-0.16, foot=False)
    casing(g, R, way, trim, w=0.075, head=0.090, sill=False)
    leaf(g, R.at(-dw + 0.004, 0.075, -0.030), 0.0, dw - 0.007, dh - 0.085, red, trim, 158, (), -1)
    s0 = len(g.v)
    leaf(g, Plane((0, 0, 0)), -dw + 0.007, 0.0, dh - 0.085, red, trim, 159, (), 1)
    q = R(dw - 0.004, 0.075, -0.030)
    g.move(np.stack([R.x, R.y, R.n], axis=1) @ rot((0, 1, 0), 1.25), q, s0)
    casing(g, R, hay, trim, w=0.050, head=0.060)
    reveal(g, R, hay, trim, d1=-0.05)
    leaf(g, R.at(0, 1.172, -0.022), -0.198, 0.198, 0.326, red, trim, 160, (), 1)
    # the small doors for those who live there, each with its board to climb
    for h, s in zip(holes, (-1, 1)):
        x0, x1 = h[0][0], h[1][0]
        fret(g, R, rect(x0 - 0.045, FOOT - 0.005, x1 + 0.045, FOOT + 0.260), 0.006, 0.034, trim, [arch(x0 + 0.012, FOOT + 0.012, x1 - 0.012, FOOT + 0.195, 9)])
        stick(g.mat("fal"), R((x0 + x1) / 2, FOOT + 0.010, 0.030), R((x0 + x1) / 2, 0.012, 0.300), 0.125, 0.018, R.x, lambda p: mul(S(0.58, 0.47, 0.34), 0.88 + 0.24 * fbm(p, 9, 6)), 0.003)
        for k in (0.25, 0.5, 0.75):
            c = R((x0 + x1) / 2, FOOT + 0.022 - (FOOT - 0.002) * k, 0.030 + 0.270 * k)
            stick(g, c - R.x * 0.055, c + R.x * 0.055, 0.014, 0.010, (0, 1, 0), lambda p: S(0.46, 0.37, 0.27), 0.0)
    painted(g, "belyeg", R, 0.0, 1.095, 0.115, 0.040)
    # a beam for the hay, a hook under it
    y = RIDGE - 0.22
    stick(g.mat("beam"), (HX - 0.3, y, 0), (HX + 0.40, y, 0), 0.060, 0.075, (0, 0, 1), dark, 0.006, 0.4)
    tube(g.mat("iron"), spline([(HX + 0.33, y - 0.03, 0), (HX + 0.33, y - 0.09, 0), (HX + 0.36, y - 0.13, 0), (HX + 0.335, y - 0.165, 0), (HX + 0.300, y - 0.140, 0)], 14), 0.0085, 7, IRON)
    # dark inside, straw on the floor
    black = S(0.030, 0.022, 0.016)
    gable = [(-HZ, 0.0), (HZ, 0.0), (HZ, PLATE), (BREAK, BEND), (0.0, RIDGE), (-BREAK, BEND), (-HZ, PLATE)]
    g.mat("filc")
    face(g, B, [(a, b, -0.03) for a, b in rect(-HX, 0, HX, PLATE)], (0, 0, -1), black)
    face(g, F, [(a, b, -0.03) for a, b in rect(-HX, 0, HX, PLATE)], (0, 0, -1), black)
    face(g, L, [(a, b, -0.03) for a, b in gable], (0, 0, -1), black)
    e = HZ - max(0.0, dh - PLATE) / STEEP
    for q in (rect(-HZ, 0, -dw, PLATE), rect(dw, 0, HZ, PLATE), [(-e, dh), (e, dh), (BREAK, BEND), (0.0, RIDGE), (-BREAK, BEND)]):
        face(g, R, [(a, b, -0.03) for a, b in q], (0, 0, 1), black)
    f0 = len(g.f)
    g.mat("szalma").face([g.vert(p, mul(S(0.62, 0.50, 0.28), k)) for p, k in (((-HX, 0.052, HZ), 0.12), ((-HX, 0.052, -HZ), 0.12), ((HX - 0.02, 0.060, -HZ), 0.55), ((HX - 0.02, 0.060, HZ), 0.55))], [(0, 0), (1.9, 0), (1.9, 1.5), (0, 1.5)])
    g.turn(f0, (0, 1, 0))
    # --- the roof
    edge = paint(PAINT, 103.0, 0.18, -9)
    W = 2 * (HX + OX)
    ze, ye = HZ + OZ, PLATE - OZ * STEEP
    lo = np.array([0.0, BEND - ye, BREAK - ze])
    zu, yu = BREAK + 0.055, BEND - 0.055 * FLAT + 0.026
    hi = np.array([0.0, RIDGE + 0.026 - yu, -zu])
    A = Slope((-HX - OX, ye, ze), (1, 0, 0), lo, W, float(np.linalg.norm(lo)), 0.012)
    Z = Slope((HX + OX, ye, -ze), (-1, 0, 0), lo * (1, 1, -1), W, float(np.linalg.norm(lo)), 0.012)
    A2 = Slope((-HX - OX, yu, zu), (1, 0, 0), hi, W, float(np.linalg.norm(hi)), 0.012)
    Z2 = Slope((HX + OX, yu, -zu), (-1, 0, 0), hi * (1, 1, -1), W, float(np.linalg.norm(hi)), 0.012)
    for i, P in enumerate((A, Z, A2, Z2)):
        shingles(t, P, 141 + i, expo=0.105, tab=0.21, moss=0.10 + 0.16 * (i % 2), old=0.4, tone=SLATE)
    caps(t, A2, Z2, 16, expo=0.105, w=0.10, tone=SLATE)
    eaves(t, A, Z, edge, 0.095, OX, 0.24)
    eaves(t, A2, Z2, edge, 0.095, OX, 0.20, low=(False, False))
    placed(t, lambda q: vane(q, 0.0, 0.0, 0.9), (-0.30, RIDGE + 0.010, 0.0), None, 0.66)


def loose(g, rnd, n, place, L=(0.05, 0.13), tone=STRAW):
    """Straw scattered on the ground: place(rnd) gives (x, y, z)."""
    g.mat("cane")
    for _ in range(n):
        x, y, z = place(rnd)
        a, l = rnd.uniform(0, math.pi), rnd.uniform(*L) / 2
        d = np.array([math.cos(a), rnd.uniform(-0.05, 0.10), math.sin(a)]) * l
        c = np.array([x, y + 0.004 + abs(d[1]), z])
        tube(g, [c - d, c + (0, 0.003, 0), c + d], 0.0016, 4, mul(tone, rnd.uniform(0.70, 1.15)), caps="flat")


def bale(g, at, turn, k=1.0, seed=1):
    """A small square bale, two strings round it."""
    s0 = len(g.v)
    w, h, l = 0.21, 0.19, 0.42
    rnd = random.Random(seed)
    g.mat("szalma")
    n, m = 10, 5
    puff = lambda p: 0.010 * fbm(np.asarray(p) * 1.0, 16, seed)
    for ax, u, v, U, V in (((0, 1, 0), (1, 0, 0), (0, 0, -1), l, w), ((0, 0, 1), (1, 0, 0), (0, 1, 0), l, h), ((0, 0, -1), (-1, 0, 0), (0, 1, 0), l, h), ((1, 0, 0), (0, 0, -1), (0, 1, 0), w, h), ((-1, 0, 0), (0, 0, 1), (0, 1, 0), w, h), ((0, -1, 0), (1, 0, 0), (0, 0, 1), l, w)):
        ax, u, v = (np.asarray(q, float) for q in (ax, u, v))
        D = {0: l / 2, 1: h / 2, 2: w / 2}[int(np.argmax(np.abs(ax)))]
        a_, b_ = (n if U == l else m), m
        ids = []
        for i in range(a_ + 1):
            row = []
            for j in range(b_ + 1):
                x, y = (i / a_ - 0.5) * U, (j / b_ - 0.5) * V
                p = ax * D + u * x + v * y
                q = p.copy()
                r = 0.016                                      # rounded edges
                e = [abs(p[0]) - l / 2 + r, abs(p[1]) - h / 2 + r, abs(p[2]) - w / 2 + r]
                over = np.array([max(0.0, c) for c in e])
                if (over > 0).sum() > 1:
                    q -= np.sign(p) * over * 0.35
                pinch = 0.010 * (math.exp(-((p[0] - 0.115) / 0.014) ** 2) + math.exp(-((p[0] + 0.115) / 0.014) ** 2))
                q += unit(q) * (puff(q) - pinch)
                row.append(g.vert(q, mul(S(0.88, 0.74, 0.44), 0.84 + 0.26 * fbm(q, 22, seed + 2))))
            ids.append(row)
        s1 = len(g.f)
        for i in range(a_):
            for j in range(b_):
                g.face((ids[i][j], ids[i + 1][j], ids[i + 1][j + 1], ids[i][j + 1]), [((x / a_) * U + seed, (y / b_) * V) for x, y in ((i, j), (i + 1, j), (i + 1, j + 1), (i, j + 1))])
        g.turn(s1, ax)
    for x in (-0.115, 0.115):
        P = [(x, y, z) for y, z in ((-h / 2, -w / 2 + 0.01), (0, -w / 2 - 0.002), (h / 2 - 0.002, -w / 2 + 0.012), (h / 2 + 0.003, 0), (h / 2 - 0.002, w / 2 - 0.012), (0, w / 2 + 0.002), (-h / 2, w / 2 - 0.01))]
        tube(g.mat("canvas"), P, 0.0026, 5, S(0.74, 0.32, 0.16), caps="flat")
    for _ in range(46):                                      # ends that stick out
        a = rnd.choice(((0, 1, 0), (0, 0, 1), (0, 0, -1), (1, 0, 0), (-1, 0, 0)))
        a = np.asarray(a, float)
        p = np.array([rnd.uniform(-l / 2, l / 2), rnd.uniform(-h / 2, h / 2), rnd.uniform(-w / 2, w / 2)])
        i = int(np.argmax(np.abs(a)))
        p[i] = a[i] * (l, h, w)[i] / 2
        d = unit(a * rnd.uniform(0.25, 1.0) + (rnd.uniform(-1, 1), rnd.uniform(-1, 0.6), rnd.uniform(-1, 1)))
        tube(g.mat("cane"), [p - d * 0.012, p + d * rnd.uniform(0.015, 0.045)], 0.0014, 4, mul(STRAW, rnd.uniform(0.75, 1.15)), caps="flat")
    g.move(ry(turn) * k, np.asarray(at, float) + (0, h / 2 * k, 0), s0)


def leaning(g, at, turn, seed):
    """Boards leant together over a rail: snails sleep under them by day."""
    s0 = len(g.v)
    h = 0.235
    for x in (-0.36, 0.36):
        for s in (-1, 1):
            log(g, [(x, -0.10, s * 0.085), (x + 0.004, 0.13, s * 0.020), (x, h + 0.055, -s * 0.032)], 0.0155, 0.0135, mul(GREY, 0.85), seed + x + s, 8)
    log(g, [(-0.44, h, 0.0), (0.0, h - 0.004, 0.0), (0.44, h, 0.0)], 0.0165, 0.0150, GREY, seed, 8)
    rnd = random.Random(seed)
    x = -0.40
    for s, n in ((1, 5), (-1, 5)):
        x = -0.40
        for i in range(n):
            w = rnd.uniform(0.130, 0.170)
            if s < 0 and i in (1,):                      # one is missing: the way in for whoever looks
                x += w
                continue
            foot = 0.285 + rnd.uniform(-0.02, 0.03)
            a, b = np.array([x + w / 2, 0.006, s * foot]), np.array([x + w / 2 + rnd.uniform(-0.008, 0.008), h + 0.030, s * 0.006 - s * 0.018])
            d = unit(b - a)
            beam(g.mat("beam"), a, b + d * rnd.uniform(0.015, 0.05), w - 0.008, 0.015, (1, 0, 0), seed * 3 + i + s * 7, mul(GREY, rnd.uniform(0.82, 1.10)), 3, 0.004)
            x += w
    g.move(ry(turn), at, s0)


def trough(g, at, turn, rnd):
    """Two boards in a V on crossed legs, the day's greens in it."""
    s0 = len(g.v)
    L, y = 0.46, 0.085
    for s in (-1, 1):
        a = np.array([0, y, 0.0])
        out = np.array([0, 0.104, s * 0.082])
        beam(g.mat("beam"), (-L, y + 0.052, s * 0.043), (L, y + 0.052, s * 0.043), 0.135, 0.016, out, 31 + s, mul(GREY, 1.02), 5, 0.002)
        x = s * (L - 0.06)
        n = [(-0.115, 0.125), (0.115, 0.125), (0.0, -0.006)]
        fret(g, Plane((s * L, y, 0), (0, 0, -s)), [(-0.105, 0.118), (-0.012, -0.012), (0.012, -0.012), (0.105, 0.118)][::1], -0.010, 0.010, lambda p: mul(GREY, 0.86 + 0.24 * fbm(p, 8, 5)), mat="beam")
        for q in (-1, 1):
            beam(g.mat("beam"), (x, -0.03, q * 0.115), (x, y + 0.045, -q * 0.050), 0.040, 0.020, (1, 0, 0), 41 + s + q * 3, mul(GREY, 0.80), 1)
    for i in range(60):                                      # torn leaves
        x = rnd.uniform(-L + 0.05, L - 0.05)
        z = rnd.gauss(0, 0.028)
        p = np.array([x, y + 0.075 + rnd.uniform(-0.01, 0.022) + abs(z) * 0.35, z])
        a = rnd.uniform(0, TAU)
        blade(g, p, unit((math.cos(a), rnd.uniform(0.0, 0.7), math.sin(a))), rnd.uniform(0.05, 0.095), rnd.uniform(0.035, 0.065), mul(rnd.choice((S(0.36, 0.60, 0.16), S(0.50, 0.71, 0.24), S(0.30, 0.52, 0.12))), rnd.uniform(0.85, 1.12)), n=4, m=3, curl=rnd.uniform(0.2, 1.1), cup=0.2, ruff=0.06, waves=2, seed=i)
    for i in range(15):                                      # and pumpkin, cut small
        x = rnd.uniform(-L + 0.05, L - 0.05)
        q = rnd.uniform(0.012, 0.022)
        box(g.mat("clay"), (x, y + 0.092 + rnd.uniform(0, 0.02), rnd.gauss(0, 0.026)), (q * 1.8, q, q * 1.2), 0.002, ry(rnd.uniform(0, 3)) @ rot((1, 0, 0), rnd.uniform(-0.5, 0.5)), lambda l, p: mul(S(0.96, 0.58, 0.16), 0.9 + 0.2 * fbm(p, 30, 2)))
    g.move(ry(turn), at, s0)


def pan(g, at, R=0.155):
    """An enamel dish of water let into the ground, a flat stone in it to climb out by."""
    s0 = len(g.v)
    white, blue = S(0.86, 0.87, 0.84), S(0.10, 0.16, 0.30)
    prof = [(R * 0.70, 0.004), (R * 0.93, 0.045), (R * 1.03, 0.050), (R * 1.04, 0.046), (R * 0.96, 0.038), (R * 0.74, -0.004)]
    lathe(g.mat("glaze"), prof, 34, lambda t, k, p: worn(blue if k in (2, 3) else white, 0.30 * smooth(0.2, 0.6, fbm(p, 9, 4))))
    lathe(g, [(0.0, 0.004), (R * 0.70, 0.004)], 24, white, close=False)
    lathe(g.mat("viz"), [(0.0, 0.034), (R * 0.87, 0.034)], 32, S(0.12, 0.16, 0.14), close=False)
    blob(g.mat("ko"), (R * 0.35, 0.020, -R * 0.2), (0.050, 0.026, 0.038), lambda p, d: mul(S(0.60, 0.57, 0.52), 0.85 + 0.3 * fbm(p, 14, 2)), ry(0.6), 12, 7, 0.2, seed=3)
    g.move(np.eye(3), at, s0)


def wooden_snail(g, P, k=1.0):
    """Sawn out of a plank and painted, over the gateway: k metres long."""
    ink = S(0.20, 0.10, 0.07)
    body = lambda p: worn(mul(S(0.84, 0.72, 0.48), 0.92 + 0.14 * fbm(p, 8, 1)), 0.18 + 0.35 * max(0.0, fbm(p, 5, 3)))
    shell = lambda p: worn(mul(S(0.70, 0.27, 0.12), 0.90 + 0.18 * fbm(p, 9, 2)), 0.16 + 0.40 * max(0.0, fbm(p, 6, 5)))
    back = spline([(-0.50, 0.010), (-0.36, 0.060), (-0.08, 0.085), (0.18, 0.088), (0.31, 0.136), (0.38, 0.264), (0.436, 0.372)], 22)
    head = [(0.484 + 0.062 * math.cos(t), 0.352 + 0.050 * math.sin(t)) for t in np.linspace(math.pi * 0.95, -0.25, 8)]
    belly = spline([(0.532, 0.340), (0.544, 0.264), (0.488, 0.120), (0.352, 0.014), (0.08, 0.0), (-0.50, 0.0)], 16)
    line = [(x * k, y * k) for x, y in [tuple(q) for q in back[:, :2]] + head + [tuple(q) for q in belly[:, :2]]]
    fret(g, P, line[::-1], -0.011, 0.011, body, mat="painted")
    for pts in (((0.472, 0.376), (0.480, 0.496), (0.456, 0.592)), ((0.520, 0.368), (0.560, 0.472), (0.596, 0.552))):
        Q = [P(x * k, y * k, 0.0) for x, y in pts]
        tube(g.mat("iron"), spline(Q, 9), 0.0060 * (k / 0.5) ** 0.5, 7, ink)
        blob(g.mat("painted"), Q[-1], 0.0135, body(Q[-1]), None, 10, 7, 0.0)
    c = P(-0.060 * k, 0.324 * k, 0.0)
    M = np.stack([P.x, P.n, -P.y], axis=1)
    R = 0.268 * k
    lathe(g.mat("painted"), [(0.0, 0.019), (R - 0.004, 0.019), (R, 0.015), (R, -0.015), (R - 0.004, -0.019), (0.0, -0.019)], 36, lambda t, i, l: shell(c + M @ l), c, M, close=False)
    th = np.linspace(0, 2.4 * TAU, 78)
    for s in (-1, 1):
        coil = [P(-0.060 * k + math.cos(t - 0.75) * R * (0.04 + 0.88 * t / th[-1]), 0.324 * k + math.sin(t - 0.75) * R * (0.04 + 0.88 * t / th[-1]), s * 0.0190) for t in th]
        tube(g, coil, [(0.0055 + 0.0060 * t / th[-1]) * (k / 0.5) for t in th], 6, ink, up=P.n, ry=0.0030)


def lashing(g, at, a, b, r, n=4):
    """Rope wound round where two logs cross."""
    at, a, b = np.asarray(at, float), unit(a), unit(b)
    c = np.cross(a, b)
    for k, (p, q) in enumerate(((a + b, c), (a - b, c))):
        p = unit(p)
        s = np.cross(p, q)
        P = [at + (s * math.cos(t) + q * math.sin(t)) * (r + 0.010 + 0.002 * k) * (1.25 if abs(math.cos(t)) > 0.7 else 1.12) + p * 0.0135 * (t / TAU - n / 2) for t in np.linspace(0, n * TAU, n * 12)]
        tube(g.mat("burlap"), P, 0.0062, 6, lambda i, k_, p_: mul(S(0.70, 0.60, 0.42), 0.82 + 0.28 * ((i + k_) % 2)), caps="flat")


def chain(g, a, b, n):
    a, b = np.asarray(a, float), np.asarray(b, float)
    L = (b - a) / n
    d = unit(L)
    for i in range(n):
        c = a + L * (i + 0.5)
        s = np.array([1.0, 0, 0]) if i % 2 else np.array([0, 0, 1.0])
        r = np.linalg.norm(L) * 0.68
        tube(g.mat("iron"), [c + d * math.sin(t) * r + s * math.cos(t) * r * 0.52 for t in np.linspace(0, TAU, 12, endpoint=False)], 0.0030, 5, IRON, closed=True)


def ranch():
    g, rnd = Geo(), random.Random(41)
    GX = 0.66                                                # half the gateway
    paling(g, (-RX, 0, -RZ), (RX, 0, -RZ), 1.0, n=4)
    paling(g, (RX, 0, -RZ), (RX, 0, RZ), 2.0, (False, True), 3)
    paling(g, (-RX, 0, RZ), (-RX, 0, -RZ), 3.0, (True, False), 3)
    paling(g, (GX, 0, RZ), (RX, 0, RZ), 4.0, (False, False), 1)
    paling(g, (-RX, 0, RZ), (-GX, 0, RZ), 5.0, (False, False), 1)
    # --- the gateway
    H = 1.56
    for s in (-1, 1):
        log(g, [(s * GX, -0.30, RZ), (s * (GX + 0.006), 0.80, RZ + 0.004), (s * GX, H + 0.13, RZ)], 0.054, 0.046, mul(GREY, 0.96), 7 + s, 12)
        lathe(g, [(0.0, H + 0.139), (0.030, H + 0.137), (0.047, H + 0.124)], 12, mul(GREY, 1.15), (s * GX, 0, RZ), close=False)
        lashing(g, (s * GX, H, RZ + 0.045), (1, 0, 0), (0, 1, 0), 0.058)
    log(g, [(-GX - 0.27, H - 0.012, RZ + 0.088), (0.0, H + 0.014, RZ + 0.086), (GX + 0.27, H - 0.006, RZ + 0.088)], 0.045, 0.041, GREY, 9, 11)
    Z = Plane((0, H + 0.052, RZ + 0.088))
    wooden_snail(g, Z, 0.50)
    # the board on two short chains, the name on both of its faces
    by, bw, bh = H - 0.235, 1.10, 0.205
    P, Q = Plane((0, by, RZ + 0.088)), Plane((0, by, RZ + 0.088), (-1, 0, 0))
    plank = lambda s: (lambda p: mul(S(0.30, 0.215, 0.145), 0.84 + 0.30 * fbm((p[0] * 1.6, p[1] * 16, s), 1.4, s)))
    for i, s in enumerate((-1, 1)):
        stick(g.mat("beam"), (-bw / 2 - 0.012 * i, by + s * bh / 4, RZ + 0.088), (bw / 2 + 0.010 * (1 - i), by + s * bh / 4, RZ + 0.088), bh / 2 - 0.003, 0.022, (0, 1, 0), plank(3.0 + s), 0.003, 0.20)
    for x in (-0.527, 0.527):                                # what holds its two planks together, clear of the letters
        for s in (-1, 1):
            stick(g, (x, by - bh / 2 - 0.008, RZ + 0.088 + s * 0.0155), (x, by + bh / 2 + 0.020, RZ + 0.088 + s * 0.0155), 0.042, 0.009, (1, 0, 0), plank(9.0 + x), 0.002)
    painted(g, "ranch", P, 0.0, 0.0, 1.03, 0.0118)
    painted(g, "ranch", Q, 0.0, 0.0, 1.03, 0.0118)
    for x in (-0.527, 0.527):
        ring = [(x + 0.012 * math.cos(t), by + bh / 2 + 0.010 + 0.012 * math.sin(t), RZ + 0.088) for t in np.linspace(0, TAU, 12, endpoint=False)]
        tube(g.mat("iron"), ring, 0.0028, 6, IRON, closed=True)
        chain(g, (x, by + bh / 2 + 0.018, RZ + 0.088), (x, H - 0.030, RZ + 0.088), 4)
    # the two leaves of the gate, white once; a wooden latch
    white = paint(PAINT, 21.0, 0.30, 0.0, 0.9)
    for s in (-1, 1):
        x0, x1 = (-GX + 0.056, -0.006) if s < 0 else (0.006, GX - 0.056)
        G = Plane((0, 0.055, RZ))
        for a in (x0, x1 - 0.045):
            bar(g.mat("fal"), G, a, 0.0, a + 0.045, 0.40, -0.011, 0.011, white, 0.003, 0.3)
        for y in (0.012, 0.186, 0.346):
            bar(g, G, x0 + 0.045, y, x1 - 0.045, y + 0.042, -0.009, 0.009, white, 0.003, 0.3, (False, False))
        for a, b in (((x0 + 0.045, 0.054), (x1 - 0.045, 0.346)), ((x0 + 0.045, 0.346), (x1 - 0.045, 0.054))):
            v = unit(np.array([b[0] - a[0], b[1] - a[1]]))
            lath(g, G, a, b, 0.034, 0.008, 0.017, white, 0.002, 0.3, (False, False), cut=(v[1] / v[0] * 0.5,) * 2)
            lath(g, Plane((0, 0.055, RZ), (-1, 0, 0)), (-b[0], b[1]), (-a[0], a[1]), 0.034, 0.008, 0.017, white, 0.002, 0.3, (False, False), cut=(-v[1] / v[0] * 0.5,) * 2)
        for y in (0.030, 0.366):                             # strap hinges
            e = x0 if s < 0 else x1
            lath(g.mat("iron"), G, *(((e - 0.020, y), (e + 0.16, y)) if s < 0 else ((e - 0.16, y), (e + 0.020, y))), 0.020, 0.0105, 0.0145, IRON, 0.001, 9.0)
    box(g.mat("beam"), (0.0, 0.330, RZ + 0.026), (0.150, 0.026, 0.014), 0.003, rot((0, 0, 1), 0.05), lambda l, p: mul(GREY, 0.9 + 0.2 * fbm(p, 12, 3)))
    # --- inside
    b, r = Geo(), Geo()                                      # (its walls, its roof)
    barnlet(b, r)
    for q in (b, r):
        s0 = len(g.v)
        add(g, q)
        g.move(rot((0, 1, 0), -math.pi / 2 - 0.24) * 0.5, BARN_AT, s0)
    bale(g, (0.30, 0.0, -0.98), 0.12, 1.0, 1)
    bale(g, (0.38, 0.19, -0.99), -0.20, 0.96, 2)
    bale(g, (0.24, 0.0, -0.70), 1.25, 0.98, 3)
    leaning(g, (-0.72, 0.0, -0.80), 0.06, 5)
    leaning(g, (-1.36, 0.0, 0.10), 1.48, 6)
    trough(g, (-0.30, 0.0, 0.22), -0.14, rnd)
    pan(g, (0.58, 0.0, 0.66))
    loose(g, rnd, 170, lambda r_: (0.98 + r_.gauss(0, 0.26), 0.0, 0.06 + abs(r_.gauss(0, 0.20))))
    loose(g, rnd, 70, lambda r_: (r_.uniform(-1.7, 1.7), 0.0, r_.uniform(-1.1, 1.1)))
    crumbs(g, rnd, 60, lambda r_: (r_.uniform(-1.75, 1.75), 0.0, r_.uniform(-1.15, 1.15)))
    for i, (x, z, R, k) in enumerate(((-1.62, -1.02, 0.135, 0), (-1.63, -0.70, 0.115, 1), (-1.30, -1.08, 0.125, 0), (-0.12, -1.08, 0.12, 0))):
        lettuce(g, R, 50 + i, (x, 0.004, z), k, sway=0.2)
    for i in range(26):                                      # clover and grass that came up by itself
        x, z = rnd.uniform(-1.8, 1.8), rnd.uniform(-1.2, 1.2)
        if (x > 0.05 and z < 0.0) or abs(x + 0.30) < 0.55 and abs(z - 0.22) < 0.2 or math.hypot(x - 0.58, z - 0.66) < 0.2 or (abs(x) < 0.7 and z > 0.85):
            continue
        grass(g, (x, -0.004, z), 9, rnd.uniform(0.05, 0.10), 0.03, S(0.32, 0.47, 0.15), i, sway=0.4, lean=0.8)
    for i in range(30):
        t = i / 30 * TAU
        x, z = (RX + 0.06) * max(-1, min(1, 1.45 * math.cos(t))), (RZ + 0.06) * max(-1, min(1, 1.45 * math.sin(t)))
        if abs(x) < 0.75 and z > 0:
            continue
        grass(g, (x + rnd.uniform(-0.03, 0.03), -0.01, z + rnd.uniform(-0.03, 0.03)), 11, rnd.uniform(0.11, 0.19), 0.045, S(0.30, 0.43, 0.14), 60 + i, sway=0.5, lean=0.7)
    return [build("ranch", g, 42.0)]


def add(g, q):
    """The faces of one Geo put into another."""
    n, base = len(g.v), len(g.f)
    g.v += q.v
    g.c += q.c
    for f, m, uv in zip(q.f, q.m, q.uv):
        g.mat(q.mats[m]).face([a + n for a in f], uv)
    for i in q.set:
        g.set[base + i] = True


# ------------------------------------------------------------------ plots before they are built on

def pegs(g, rnd, hx, hz):
    """Four pegs and the string between them."""
    P = [(-hx, hz), (hx, hz), (hx, -hz), (-hx, -hz)]
    top = 0.235
    for x, z in P:
        d = np.array([rnd.uniform(-0.03, 0.03), 1.0, rnd.uniform(-0.03, 0.03)])
        turned(g.mat("beam"), np.array([x, 0, z]) - d * 0.12, np.array([x, 0, z]) + d * 0.29, [(0, 0.003), (0.22, 0.017), (0.96, 0.018), (1, 0.013)], 9, lambda t, k, p: mul(S(0.60, 0.48, 0.33), 1 + 0.2 * fbm(p, 20, 4)))
        tube(g.mat("canvas"), [(x + 0.0195 * math.cos(b), top + 0.0022 * b, z + 0.0195 * math.sin(b)) for b in np.linspace(0, 3 * TAU, 34)], 0.0024, 5, STRING, caps="flat")
    for i in range(4):
        a, b = np.array([P[i][0], top + 0.02, P[i][1]]), np.array([P[(i + 1) % 4][0], top + 0.02, P[(i + 1) % 4][1]])
        k = 0.012 * np.linalg.norm(b - a)
        tube(g, [a + (b - a) * t - (0, k * math.sin(math.pi * t), 0) for t in np.linspace(0, 1, 15)], 0.0024, 5, STRING, caps="flat")


def marker(g, name, at, M, w=0.30, post=0.44):
    """A painted board on a stake, what is to come drawn on it."""
    s0 = len(g.v)
    h, t = w / sign(name)[1], 0.016
    turned(g.mat("beam"), (0, -post, -0.020), (0, h * 0.44, -0.020), [(0, 0.004), (0.10, 0.015), (0.98, 0.016), (1, 0.011)], 8, mul(GREY, 0.95))
    box(g.mat("wood"), (0, 0, 0), (w, h, t), 0.003, None, lambda l, p: mul(S(0.42, 0.31, 0.21), 1 + 0.2 * fbm(p, 14, 3)))
    painted(g, name, Plane((0, 0, 0)), 0.0, 0.0, w * 0.985, t / 2 + 0.0008)
    for sx in (-1, 1):
        screw(g.mat("iron"), (sx * w * 0.45, h * 0.38, t / 2), (0, 0, 1), 0.0045, S(0.30, 0.25, 0.20))
    g.move(M, at, s0)


def ranch_telek():
    g, rnd = Geo(), random.Random(43)
    pegs(g, rnd, RX, RZ)
    # the posts and the rails lie ready, two bearers under them
    for x in (-1.45, -0.55):
        beam(g.mat("beam"), (x, 0.022, -0.98), (x, 0.022, -0.40), 0.055, 0.045, (0, 0, 1), x, mul(GREY, 0.75), 2)
    for i, (y, z) in enumerate(((0.072, -0.86), (0.074, -0.79), (0.071, -0.72), (0.073, -0.65), (0.072, -0.58), (0.071, -0.51), (0.118, -0.82), (0.120, -0.75), (0.119, -0.68), (0.117, -0.61), (0.163, -0.78), (0.165, -0.70))):
        split(g, (-1.66 + rnd.uniform(-0.05, 0.05), y, z), (-0.32 + rnd.uniform(-0.08, 0.08), y + rnd.uniform(-0.003, 0.003), z + rnd.uniform(-0.01, 0.01)), 0.0270, 300 + i, FRESH)
    for i in range(5):
        x = 0.62 + (i % 3) * 0.092 + 0.046 * (i // 3)
        y = 0.040 + 0.068 * (i // 3)
        log(g, [(x, y, -1.02), (x + 0.004, y, -0.66), (x + rnd.uniform(-0.01, 0.01), y, -0.28)], 0.040, 0.037, FRESH, 320 + i, 10)
        for z, k in ((-1.0205, -1), (-0.2795, 1)):
            lathe(g, [(0.0, 0.0), (0.036, 0.0)], 10, mul(FRESH, 1.10), (x, y, z), rot((1, 0, 0), k * math.pi / 2), close=False)
    # copper off its roll
    P = [(1.28 + math.cos(t) * (0.050 + 0.0036 * t), 0.018, 0.30 + math.sin(t) * (0.050 + 0.0036 * t)) for t in np.linspace(0, 4.6 * TAU, 96)] + [(1.44, 0.017, 0.42), (1.53, 0.016, 0.62), (1.50, 0.015, 0.84)]
    tube(g.mat("rez"), P, 0.0014, 4, lambda i, k, p: mul(S(0.80, 0.44, 0.26), 0.85 + 0.3 * fbm(p, 12, 3)), ry=0.015, up=(0, 1, 0), caps="flat")
    placed(g, spade, (-0.10, 0.95, 0.52), rot((0, 0, 1), -0.09) @ rot((1, 0, 0), 0.10) @ ry(2.2), 1.0)
    for i, (x, z) in enumerate(((-0.02, 0.60), (-0.20, 0.66), (0.10, 0.46), (-0.16, 0.40))):
        blob(g.mat("fold"), (x, 0.015, z), (0.10, 0.045, 0.080), lambda p, d: earth(p, 4.0), ry(i), 14, 8, 0.28, seed=i)
    crumbs(g, rnd, 60, lambda r: (r.uniform(-1.75, 1.75), 0.002, r.uniform(-1.15, 1.15)))
    marker(g, "karo_ranch", (0.72, 0.42, RZ - 0.04), rot((1, 0, 0), -0.10) @ rot((0, 0, 1), 0.03))
    return [build("ranch_telek", g, 45.0)]


# ------------------------------------------------------------------ pumpkins

HILLS = ((-2.05, -0.62), (-0.85, -0.70), (0.40, -0.62), (1.95, -0.72), (-1.55, 0.42), (-0.20, 0.46))
ORANGES = (S(0.93, 0.44, 0.075), S(0.89, 0.37, 0.055), S(0.96, 0.52, 0.10), S(0.85, 0.32, 0.05))
VINE, LEAF = S(0.40, 0.50, 0.20), S(0.225, 0.390, 0.120)


def relief(x, z):
    """The ground of the patch: a low hill for every plant, level with the lawn at its edges."""
    h = 0.0
    for i, (a, b) in enumerate(HILLS):
        d = math.hypot(x - a, z - b) * (1 + 0.10 * math.sin(3 * math.atan2(z - b, x - a) + i))
        h = max(h, 0.095 * smooth(0.46, 0.10, d))
    edge = min(TX - abs(x), TZ - abs(z))
    h += 0.016 * fbm((x, 0, z), 3.0, 4) + 0.009 * fbm((x, 0, z), 12, 6) + 0.032
    return h * smooth(-0.02, 0.22, edge) - 0.030 * smooth(0.10, -0.02, edge)


def pumpkin(g, at, R, H=0.76, ribs=10, col=ORANGES[0], seed=0, turn=0.0, lean=0.0, pale=0.0, stalk=1.0):
    """R in radius, H times as high as wide. pale: how much of it never saw the sun."""
    rnd = random.Random(seed)
    s0 = len(g.v)
    n = 14 if R > 0.1 else 10
    prof = []
    for i in range(n):
        u = math.pi * i / (n - 1)
        r = math.sin(u) ** 0.78 if 0 < i < n - 1 else 0.0
        y = math.cos(u) * H * (1.0 - 0.36 * math.exp(-(r / 0.34) ** 2) * (1 if u < 1.5 else 0.55))
        prof.append((r * R, (y + H * 0.80) * R))
    rib = lambda t: abs(math.sin(ribs * t / 2 + 0.25 * math.sin(t + seed))) ** 0.62
    size = [rnd.uniform(-0.05, 0.05) for _ in range(ribs)]
    dark = mul(col, 0.52)

    def tone(t, k, l):
        q = rib(t)
        c = mix(dark, col, smooth(0.05, 0.62, q))
        c = mul(c, 0.92 + 0.18 * fbm((l[0] * 6 / R * 0.2, l[1] * 6 / R * 0.2, l[2] * 6 / R * 0.2), 1.0, seed) + 0.07 * fbm(l, 40, seed + 2))
        v = l[1] / (2 * H * R)
        c = mix(c, S(0.93, 0.68, 0.28), pale * smooth(0.42, 0.10, v + 0.12 * math.sin(t - 1.0)))
        c = mix(c, S(0.42, 0.45, 0.16), 0.55 * smooth(0.26, 0.05, math.hypot(l[0], l[2]) / R) * smooth(0.5, 0.8, v))
        return worn(c, 0.0)
    lathe(g.mat("glaze"), prof, ribs * (5 if R > 0.1 else 4), tone, rmod=lambda t, k: R * math.sin(math.pi * k / (n - 1)) ** 0.8 * (-0.125 * (1 - rib(t)) + size[int((t / TAU * ribs + 0.25 * math.sin(t + seed) * ribs / TAU) % ribs)] * rib(t)), close=False)
    if stalk:
        top = prof[0][1]
        k = R * stalk
        P = spline([(0, top - 0.02 * k, 0), (0.02 * k, top + 0.16 * k, 0.0), (0.10 * k, top + 0.34 * k, 0.05 * k), (0.26 * k, top + 0.44 * k, 0.10 * k)], 9 if R > 0.1 else 6)
        rows = []
        for i, p in enumerate(P):
            t = i / (len(P) - 1)
            r = k * (0.085 + 0.115 * math.exp(-t / 0.13) + 0.020 * smooth(0.85, 1.0, t))
            d = unit(P[min(i + 1, len(P) - 1)] - P[max(i - 1, 0)])
            s = unit(np.cross(d, (0.2, 0.1, 1.0)))
            u = np.cross(s, d)
            rows.append([p + (s * math.cos(a + t * 1.6) + u * math.sin(a + t * 1.6)) * r * (1 + 0.20 * math.cos(5 * a)) for a in np.linspace(0, TAU, 20 if R > 0.1 else 10, endpoint=False)])
        loft(g.mat("wood"), rows, lambda p, i, j: mul(mix(S(0.46, 0.50, 0.23), S(0.60, 0.50, 0.30), smooth(0.25, 0.95, i / (len(P) - 1))), (0.72 if (j % 4 == 2 if R > 0.1 else j % 2) else 1.0) * (0.88 + 0.22 * fbm(p, 30, seed))), caps=(False, True))
    g.move(rot((0, 1, 0), turn) @ rot((0, 0, 1), lean), at, s0)


def vine_leaf(g, foot, out, h, L, rnd, seed):
    """On a hollow stalk, broad and lobed, held flat to the light."""
    foot, out = np.asarray(foot, float), unit(out)
    top = foot + out * h * rnd.uniform(0.25, 0.55) + (0, h, 0)
    stem(g, [foot, foot + out * h * 0.10 + (0, h * 0.55, 0), top], [0.0052, 0.0042, 0.0034], mul(VINE, rnd.uniform(0.9, 1.15)), 5, 5)
    d = unit(out + (rnd.uniform(-0.3, 0.3), rnd.uniform(-0.10, 0.22), rnd.uniform(-0.3, 0.3)))
    col = mul(LEAF, rnd.uniform(0.82, 1.22))
    if rnd.random() < 0.10:                                  # one here and there has had enough of the summer
        col = mix(col, S(0.66, 0.58, 0.20), 0.6)
    lobes = lambda t: (0.52 + 0.48 * smooth(0.0, 0.26, t)) * (1.0 - smooth(0.52, 1.02, t) * 0.99) * (1.0 + 0.10 * math.cos(t * 3 * TAU - 0.6))
    blade(g, top - d * L * 0.16, d, L * 1.12, L * 1.18, col, n=6, m=6, curl=rnd.uniform(0.35, 0.85), cup=rnd.uniform(-0.05, 0.25), ruff=0.045, waves=2.5, shape=lobes, foot=mul(S(0.44, 0.56, 0.26), 1.0), seed=seed * 0.7, sway=0.35, teeth=0.10, teeth_n=5, flop=rnd.uniform(0.0, 0.25))


def tendril(g, at, out, rnd):
    at, out = np.asarray(at, float), unit(out)
    s = unit(np.cross(out, (0, 1, 0)))
    n = 26
    P = []
    for i in range(n):
        t = i / (n - 1)
        r = 0.020 * smooth(0.25, 0.60, t) * (1 - 0.45 * t)
        a = t * 3.6 * TAU
        P.append(at + out * (0.05 + 0.13 * t) + (0, 0.03 + 0.09 * math.sin(t * 2.2), 0) + (s * math.cos(a) + np.array([0, 1, 0]) * math.sin(a)) * r)
    stem(g, [at] + P, [0.0018, 0.0010], mul(VINE, 1.15), 3, 28)


def flower(g, at, rnd, k=1.0):
    """A yellow trumpet of five petals, open to the morning."""
    at = np.asarray(at, float)
    up = unit((rnd.uniform(-0.5, 0.5), 1.0, rnd.uniform(-0.5, 0.5)))
    stem(g, [at, at + up * 0.045 * k, at + up * 0.085 * k], [0.0030, 0.0045], VINE, 5, 4)
    c = at + up * 0.080 * k
    s = unit(np.cross(up, (0.3, 0.2, 1.0)))
    u = np.cross(up, s)
    for i in range(5):
        a = TAU * i / 5 + 0.3
        o = s * math.cos(a) + u * math.sin(a)
        blade(g, c + o * 0.006, unit(up * 1.1 + o * 0.8), 0.095 * k, 0.062 * k, S(0.97, 0.66, 0.06), up=up, n=4, m=4, curl=0.9, cup=0.25, ruff=0.05, waves=2, foot=S(0.90, 0.50, 0.04), seed=i, shape=lambda t: math.sin(math.pi * min(1, 0.12 + t * 0.84)) ** 0.7)
    blob(g.mat("wood"), c + up * 0.030 * k, (0.007, 0.014, 0.007), S(0.96, 0.62, 0.08), None, 8, 6, 0.0)


def runner(g, pts, rnd, seed, gap=0.17, keep=()):
    """A shoot along the ground with its leaves, tendrils and flowers. keep: (x, z, r) places that stay clear."""
    Q = spline([(x, 0.0, z) for x, z in pts], 40)
    P = [np.array([p[0], relief(p[0], p[2]) + 0.010 + 0.006 * math.sin(i * 0.9 + seed), p[2]]) for i, p in enumerate(Q)]
    stem(g, P[::2] + [P[-1]], [0.0095, 0.0070, 0.0042], mul(VINE, 0.95), 5, 30)
    L = 0.0
    side = 1
    for i in range(1, len(P)):
        L += np.linalg.norm(P[i] - P[i - 1])
        if L < gap * rnd.uniform(0.75, 1.25):
            continue
        L = 0.0
        d = unit(P[i] - P[i - 1])
        o = unit(np.cross(d, (0, 1, 0))) * side + d * rnd.uniform(-0.1, 0.6)
        side = -side
        t = i / len(P)
        big = rnd.uniform(0.155, 0.235) * (1.0 - 0.45 * t)
        q = P[i] + unit(o) * big * 0.55
        if not any(math.hypot(q[0] - x, q[2] - z) < r + big * 0.42 for x, z, r in keep):
            vine_leaf(g, P[i], o, rnd.uniform(0.10, 0.23) * (1.0 - 0.4 * t), big, rnd, seed + i)
        if rnd.random() < 0.30:
            tendril(g, P[i], -o + d, rnd)
        if rnd.random() < 0.22:
            flower(g, P[i] - unit(o) * 0.02, rnd, rnd.uniform(0.85, 1.1))
    return P


def crate(g, at, turn):
    """A slatted box of small ones, picked already."""
    s0 = len(g.v)
    w, d, h = 0.46, 0.32, 0.20
    tone = S(0.66, 0.52, 0.35)
    for sz in (-1, 1):
        for i, y in enumerate((0.035, 0.100, 0.165)):
            beam(g.mat("beam"), (-w / 2, y, sz * (d / 2 - 0.006)), (w / 2, y, sz * (d / 2 - 0.006)), 0.052, 0.010, (0, 1, 0), 3.1 * i + sz, tone, 3, 0.002)
    for sx in (-1, 1):
        for i, y in enumerate((0.035, 0.100, 0.165)):
            beam(g, (sx * (w / 2 - 0.018), y, -d / 2 + 0.012), (sx * (w / 2 - 0.018), y, d / 2 - 0.012), 0.052, 0.010, (0, 1, 0), 5.1 * i + sx, mul(tone, 0.95), 2)
        for sz in (-1, 1):
            beam(g, (sx * (w / 2 - 0.030), 0.004, sz * (d / 2 - 0.022)), (sx * (w / 2 - 0.030), h, sz * (d / 2 - 0.022)), 0.024, 0.024, (1, 0, 0), sx + 2 * sz, mul(tone, 0.85), 1)
    for i in range(4):
        beam(g, (-w / 2 + 0.03, 0.012, -d / 2 + 0.05 + i * 0.073), (w / 2 - 0.03, 0.012, -d / 2 + 0.05 + i * 0.073), 0.062, 0.010, (0, 0, 1), 7.7 + i, mul(tone, 0.8), 2)
    for i, (x, y, z, r) in enumerate(((-0.135, 0.018, -0.060, 0.080), (0.020, 0.018, -0.065, 0.074), (0.145, 0.018, 0.010, 0.078), (-0.060, 0.018, 0.075, 0.072), (0.060, 0.115, 0.030, 0.076), (-0.110, 0.122, 0.010, 0.066))):
        pumpkin(g, (x, y, z), r, (0.72, 0.86, 0.68, 0.80, 0.74, 0.9)[i], 9, (ORANGES + (S(0.90, 0.84, 0.66), S(0.30, 0.42, 0.32)))[i], 70 + i, i * 1.3, 0.12 * math.sin(i * 2), 0.0, 0.9)
    g.move(ry(turn), at, s0)


def tokagy():
    g, rnd = Geo(), random.Random(47)
    f0 = len(g.f)
    xs, zs = np.linspace(-TX, TX, 91), np.linspace(-TZ, TZ, 45)
    g.mat("fold")
    ids = [[g.vert((x, relief(x, z), z), earth((x, 0, z), 7.0)) for z in zs] for x in xs]
    for i in range(90):
        for j in range(44):
            q = [(i, j), (i, j + 1), (i + 1, j + 1), (i + 1, j)]
            g.face([ids[a][b] for a, b in q], [(xs[a], zs[b]) for a, b in q])
    g.turn(f0, (0, 1, 0))
    crumbs(g, rnd, 85, lambda r: (lambda x, z: (x, relief(x, z), z))(r.uniform(-2.5, 2.5), r.uniform(-1.1, 1.1)))
    # where they lie: (x, z, radius, height, ribs, colour)
    lie = [(1.48, 0.12, 0.340, 0.74, 14, ORANGES[1]), (-0.62, 0.02, 0.200, 0.78, 10, ORANGES[0]), (0.22, 0.90, 0.165, 0.72, 10, ORANGES[2]), (-1.12, 0.92, 0.185, 0.80, 11, ORANGES[1]),
           (0.52, -0.10, 0.150, 0.86, 9, ORANGES[2]), (-2.28, 0.10, 0.170, 0.74, 10, ORANGES[3]), (-1.42, -0.42, 0.155, 0.90, 9, ORANGES[2]), (1.20, -0.82, 0.180, 0.76, 11, ORANGES[0]),
           (2.30, -0.12, 0.145, 0.80, 9, S(0.88, 0.83, 0.66)), (-0.32, -1.02, 0.140, 0.72, 9, ORANGES[0]), (2.42, -0.98, 0.150, 0.84, 10, ORANGES[2]), (-2.30, 0.92, 0.130, 0.70, 9, S(0.27, 0.40, 0.30)),
           (-0.52, 0.98, 0.095, 0.82, 8, S(0.62, 0.62, 0.16)), (0.86, 0.94, 0.120, 0.78, 9, ORANGES[3])]
    keep = [(x, z, r) for x, z, r, *_ in lie]
    for i, (x, z, R, H, ribs, col) in enumerate(lie):
        y = relief(x, z) - R * 0.045 + (0.090 if i == 0 else 0.0)
        pumpkin(g, (x, y, z), R, H, ribs, col, 90 + i, i * 2.1 + 0.6, 0.0 if i == 0 else rnd.uniform(-0.16, 0.16), 0.55 if col in ORANGES else 0.2)
        loose(g, rnd, 14 if i else 40, lambda r_, x=x, z=z, R=R: (lambda a, q: (x + math.cos(a) * q, relief(x + math.cos(a) * q, z + math.sin(a) * q), z + math.sin(a) * q))(r_.uniform(0, TAU), R * r_.uniform(0.75, 1.45)))
    # the big one rests on a pallet, for the fair
    px, pz = lie[0][0], lie[0][1]
    for k in (-0.26, 0.0, 0.26):
        beam(g.mat("beam"), (px - 0.36, 0.030, pz + k), (px + 0.36, 0.030, pz + k), 0.075, 0.055, (0, 0, 1), 4.0 + k, mul(GREY, 0.85), 2)
    for k in range(6):
        x = px - 0.32 + 0.128 * k
        beam(g, (x, 0.066, pz - 0.34), (x, 0.066, pz + 0.34), 0.098, 0.018, (1, 0, 0), 8.0 + k, mul(GREY, 1.05), 3, 0.002)
    runs = [((-2.05, -0.62), (-1.75, -0.20), (-1.95, 0.12), (-2.45, 0.42)), ((-2.05, -0.62), (-2.35, -0.95), (-1.70, -1.12), (-1.20, -0.92)),
            ((-0.85, -0.70), (-1.15, -0.25), (-0.92, 0.10), (-0.60, 0.36)), ((-0.85, -0.70), (-0.40, -0.42), (0.02, -0.30), (0.22, 0.02)),
            ((0.40, -0.62), (0.72, -0.36), (0.84, 0.10), (0.72, 0.52)), ((0.40, -0.62), (0.75, -1.05), (1.45, -1.10), (1.92, -1.08)), ((0.40, -0.62), (0.05, -0.92), (-0.55, -1.12), (-1.0, -1.14)),
            ((1.95, -0.72), (1.72, -0.36), (1.95, -0.04), (2.30, 0.30)), ((1.95, -0.72), (2.35, -0.55), (2.52, -0.35), (2.56, 0.02)),
            ((-1.55, 0.42), (-1.85, 0.80), (-1.60, 1.10), (-1.05, 1.15)), ((-1.55, 0.42), (-1.25, 0.55), (-0.88, 0.62), (-0.70, 0.88)), ((-1.55, 0.42), (-2.05, 0.55), (-2.45, 0.70), (-2.52, 1.08)),
            ((-0.20, 0.46), (0.10, 0.62), (0.42, 0.66), (0.72, 0.80), (1.05, 1.02)), ((-0.20, 0.46), (-0.30, 0.78), (-0.10, 1.05), (0.32, 1.16)), ((-0.20, 0.46), (0.12, 0.28), (0.45, 0.24), (0.80, 0.02))]
    for i, r in enumerate(runs):
        runner(g, r, rnd, i, 0.150, keep)
    for i, (x, z) in enumerate(HILLS):                       # the plant itself, dense over its hill
        for k in range(6):
            a = TAU * k / 6 + i
            o = np.array([math.cos(a), 0, math.sin(a)])
            q = np.array([x, 0, z]) + o * 0.05
            if any(math.hypot(x + o[0] * 0.22 - a_, z + o[2] * 0.22 - b_) < r_ + 0.06 for a_, b_, r_ in keep):
                continue
            vine_leaf(g, (q[0], relief(q[0], q[2]), q[2]), o, rnd.uniform(0.18, 0.30), rnd.uniform(0.20, 0.26), rnd, 200 + i * 7 + k)
    crate(g, (2.34, 0.020, 0.72), -0.30)
    # its board: a plank with a point, on a stake driven in beside the path
    bx, by, bz = 0.40, 0.60, TZ - 0.06
    M = rot((0, 0, 1), -0.035)
    s0 = len(g.v)
    log(g, [(0.0, -0.80, -0.030), (0.004, -0.2, -0.031), (0.0, 0.135, -0.030)], 0.026, 0.023, GREY, 77, 10)
    P = Plane((0, 0, 0))
    green = lambda p: worn(mul(S(0.17, 0.245, 0.160), 0.90 + 0.20 * fbm((p[0] * 2, p[1] * 12, 0), 1.4, 3)), 0.12 + 0.35 * max(0.0, fbm(p, 4, 5)))
    fret(g, P, [(-0.37, -0.085), (0.27, -0.085), (0.37, 0.0), (0.27, 0.085), (-0.37, 0.085), (-0.345, 0.0)], -0.010, 0.010, green)
    painted(g, "tok", P, -0.020, 0.0, 0.62, 0.0112)
    for x in (-0.02, 0.02):
        for y in (-0.055, 0.055):
            screw(g.mat("iron"), (x * 0.5, y, 0.010), (0, 0, 1), 0.0050, S(0.30, 0.25, 0.20))
    g.move(M, (bx, by, bz), s0)
    for i in range(26):
        x, z = rnd.uniform(-TX, TX), rnd.choice((-1, 1)) * (TZ + rnd.uniform(-0.04, 0.05))
        if rnd.random() < 0.35:
            x, z = rnd.choice((-1, 1)) * (TX + rnd.uniform(-0.04, 0.05)), rnd.uniform(-TZ, TZ)
        grass(g, (x, -0.01, z), 13, rnd.uniform(0.08, 0.16), 0.045, S(0.31, 0.44, 0.14), 90 + i, sway=0.5, lean=0.8)
    return [build("tokagy", g, 48.0)]


def tok_telek():
    g, rnd = Geo(), random.Random(53)
    pegs(g, rnd, TX - 0.06, TZ - 0.06)
    # one hill is made, the next is begun; the spade was left where the work stopped
    for x, z, k in ((1.50, 0.10, 1.0), (0.35, -0.15, 0.75)):
        blob(g.mat("fold"), (x, 0.004, z), (0.40 * k, 0.115 * k, 0.37 * k), lambda p, d: earth(p, 4.0), ry(x), 26, 10, 0.12, 2.0, seed=x)
    for i in range(5):
        a = i * 1.26
        blob(g.mat("fold"), (0.35 + 0.42 * math.cos(a), 0.012, -0.15 + 0.40 * math.sin(a)), (0.07, 0.035, 0.06), lambda p, d: earth(p, 6.0), ry(a), 12, 7, 0.28, seed=i)
    placed(g, spade, (0.42, 0.98, -0.12), rot((0, 0, 1), -0.13) @ rot((1, 0, 0), 0.07) @ ry(1.3), 1.0)
    for i, (x, z) in enumerate(((1.44, 0.16), (1.55, 0.03), (1.60, 0.17))):      # the first of them is up
        y = 0.112
        for s in (-1, 1):
            blade(g, (x, y + 0.030, z), (s * math.cos(i), 0.55, s * math.sin(i)), 0.040, 0.026, S(0.40, 0.60, 0.18), n=4, m=3, curl=0.6, cup=0.2, sway=0.2)
        stem(g, [(x, y - 0.03, z), (x, y + 0.032, z)], 0.0026, VINE, 5, 3)
    crumbs(g, rnd, 80, lambda r: (r.uniform(-2.5, 2.5), 0.002, r.uniform(-1.1, 1.1)))
    marker(g, "karo_tok", (2.10, 0.42, TZ - 0.10), rot((1, 0, 0), -0.10) @ rot((0, 0, 1), -0.03))
    return [build("tok_telek", g, 45.0)]


ALL = [ranch, ranch_telek, tokagy, tok_telek]


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    done = []
    for fn in ALL:
        if not ONLY or fn.__name__ in ONLY:
            done += fn()
    for o in done:
        bake_ao([o], 0.85, 20, {"ranch": 0.22, "tokagy": 0.20}.get(o.name, 0.14), 0.14)
    for o in done:
        print("part %-14s %6d tris  %s" % (o.name, tris(o), [m.name for m in o.data.materials]))
    export(OUT, done)
    print("exported", OUT)


if __name__ == "__main__":
    main()
