"""Csigaszedő: what is built of stone in the valley, modelled in Blender and exported to one GLB.

  blender -b --factory-startup --python tools/blender/hid.py -- assets/props/hid.glb [part ...]

  hid      the bridge over the brook: one arch, its ring and its parapets of rubble, the way over it paved.
           It runs along z, the village at +z; the way's ends lie on y = 0. Its line is that of
           WorldValley.bridge_rise().
  rom      the forester's house in ruins: rom the walls, rom_gerenda what is left of its roof,
           rom_csapo the lid of the cellar (its hinge at the origin), rom_akna the shaft under it

Materials are named as in scripts/gear.gd.
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy  # noqa: E402
import numpy as np  # noqa: E402
import shed  # noqa: E402
from epulet import MOSS, Plane, courses, rect, stone  # noqa: E402
from plants import blob  # noqa: E402
from shapes import S, TAU, Geo, bake_ao, board, box, build, edge_dist, export, fbm, inside, lathe, loft, mesh2d, mix, mul, rod, rot, smooth, spline, tris, tube, unit  # noqa: E402

ARGS = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
OUT = ARGS[0] if ARGS else "hid.glb"
ONLY = ARGS[1:]

LIMESTONE = S(0.66, 0.615, 0.52)
MORTAR = S(0.60, 0.57, 0.50)
OAK = S(0.300, 0.272, 0.235)       # grey with rain
LICHEN = mix(MOSS, S(0.36, 0.36, 0.25), 0.45)

HL = 4.741                       # half the bridge's length
INNER, THICK = 1.60, 0.36        # the parapets' inner faces and how thick they are
OUTER = INNER + THICK
PARAPET = 0.56
RISE = 0.72
SPAN, SPRING, CROWN = 1.72, -0.92, 0.20   # the arch: half its width, where it starts, how high it is


def beam(g, *a, **k):
    shed.beam(g.mat("beam"), *a, **k)


def deck(z):
    k = max(-1.0, min(1.0, z / HL))
    return RISE * max(0.0, math.cos(k * math.pi / 2)) ** 1.5 - 0.02


def along(z, e=0.05):
    """Which way the deck goes at z, towards -z."""
    return unit((0.0, deck(z - e) - deck(z + e), -2 * e))


R = (SPAN ** 2 + (CROWN - SPRING) ** 2) / (2 * (CROWN - SPRING))     # the circle the arch is part of
CY = CROWN - R
A0 = math.asin(SPAN / R)


def hid():
    g = Geo()
    rnd = np.random.default_rng(5)
    ring = 0.36
    for sx in (-1, 1):
        # the outer face: x runs so that it looks outwards
        P = Plane((sx * OUTER, 0, 0), (0, 0, -sx))
        zs = np.linspace(-HL - 0.10, HL + 0.10, 40)
        top = [(z, deck(z * 1.0) + PARAPET) for z in zs]
        foot = [(HL + 0.10, -0.9), (SPAN + 1.1, -1.75), (SPAN, -1.75)]
        arc = [(R * math.sin(a), CY + R * math.cos(a)) for a in np.linspace(A0, -A0, 25)]
        out = [(-HL - 0.10, -0.9)] + [(-SPAN - 1.1, -1.75), (-SPAN, -1.75)] + arc[::-1] + foot[::-1] + top[::-1]
        out = np.array(out)
        # mortar behind the stones
        area = 0.5 * np.sum(out[:, 0] * np.roll(out[:, 1], -1) - np.roll(out[:, 0], -1) * out[:, 1])
        q, T = mesh2d(out if area > 0 else out[::-1])
        s0 = len(g.f)
        ids = [g.vert(P(a, b, -0.035), mul(MORTAR, 0.72 + 0.2 * fbm((a, b, sx), 2.0))) for a, b in q]
        g.mat("ko")
        for t in T:
            g.face([ids[i] for i in t], [(q[i][0], q[i][1]) for i in t])
        g.turn(s0, P.n)
        # the ring of the arch, its keystone a hand higher
        n = 15
        for i in range(n):
            a = -A0 + 2 * A0 * (i + 0.5) / n
            key = i == n // 2
            h = ring + (0.11 if key else rnd.uniform(-0.02, 0.03))
            w = 2 * A0 / n * (R + h / 2) - 0.012
            d = np.array([math.sin(a), math.cos(a)])
            c = d * (R + h / 2) + (0, CY)
            X = P.x * d[1] - P.y * d[0]
            Y = P.x * d[0] + P.y * d[1]
            M = np.stack([X, Y, P.n], axis=1)
            stone(g, P(c[0], c[1], -0.115 + (0.03 if key else 0.0)), (w, h - 0.01, 0.30), M, mul(LIMESTONE, 1.06), i + 3 * sx + 0.5, 0.04, 0.16, moss=0.25)
            # their undersides, the first stones of the vault
        # a snail cut into the keystone
        k0 = P(0.0, CROWN + ring * 0.56 + 0.03, 0.072)
        pts = [k0 + P.x * (math.cos(t) * r_) + P.y * (math.sin(t) * r_ + 0.02) for t, r_ in ((t, 0.010 + 0.0062 * t) for t in np.linspace(0, 11.8, 60))]
        tube(g.mat("ko"), pts + [k0 + P.x * 0.13 + P.y * -0.052, k0 - P.x * 0.02 + P.y * -0.070, k0 - P.x * 0.115 + P.y * -0.045, k0 - P.x * 0.135 + P.y * 0.015],
             0.0105, 6, mul(LIMESTONE, 0.72), caps="round")
        # rubble between the ring, the parapet's coping and the ground
        for x, y, w, h in courses(-HL - 0.06, HL + 0.06, -1.7, RISE + PARAPET, 11 + sx, (0.13, 0.23), (0.20, 0.46)):
            hi = max(y + h / 2, 0)
            if math.hypot(x, y - CY) < R + ring + 0.45 * min(w, h) and y > SPRING - 0.2:
                continue
            if abs(x) < SPAN + 0.02 and y <= SPRING:
                continue
            tp = min(deck(x - w / 2), deck(x + w / 2)) + PARAPET - 0.03
            if y - h / 2 > tp - 0.05:
                continue
            if y + h / 2 > tp:
                y, h = (y - h / 2 + tp) / 2, tp - (y - h / 2)
            if y + h / 2 < -0.95 - 0.25 * max(0, 3.2 - abs(x)):
                continue
            stone(g, P(x, y, -0.125 + rnd.uniform(-0.012, 0.012)), (w - 0.016, h - 0.016, 0.30), P.M, LIMESTONE, x * 3.1 + y * 7.7 + sx, 0.13, 0.24, n=1, moss=0.35 + 0.6 * smooth(0.0, -1.0, y))
        # the parapet's inner face
        Q = Plane((sx * INNER, 0, 0), (0, 0, sx))
        s0 = len(g.f)
        g.mat("ko")
        prev = None
        for z in zs:
            row = [g.vert((sx * (INNER + 0.03), deck(z) + b, z), mul(MORTAR, 0.7)) for b in (-0.1, PARAPET)]
            if prev:
                g.face((prev[0], row[0], row[1], prev[1]), [(z, 0), (z + 0.24, 0), (z + 0.24, 0.6), (z, 0.6)])
            prev = row
        g.turn(s0, Q.n)
        for x, y, w, h in courses(-HL - 0.06, HL + 0.06, 0.0, PARAPET - 0.02, 31 + sx, (0.14, 0.22), (0.20, 0.46)):
            z = x
            t = along(z)
            M = np.stack([-t * sx if False else t * (-sx), np.cross(Q.n, t * (-sx)), Q.n], axis=1)
            if M[1, 1] < 0:
                M[:, 0] *= -1
                M[:, 1] *= -1
            c = np.array([sx * INNER, deck(z), z]) + M[:, 1] * y - Q.n * (0.115 + rnd.uniform(-0.012, 0.012))
            stone(g, c, (w - 0.016, h - 0.016, 0.28), M, LIMESTONE, z * 2.3 + y * 9.1 + sx * 5, 0.13, 0.24, n=1, moss=0.30)
        # flat stones along its top
        z = -HL - 0.10
        i = 0
        while z < HL + 0.08:
            w = min(rnd.uniform(0.46, 0.72), HL + 0.10 - z)
            if HL + 0.10 - z - w < 0.3:
                w = HL + 0.10 - z
            zc = z + w / 2
            t = along(zc)
            up = np.cross(t, (-1.0, 0, 0))
            up = up if up[1] > 0 else -up
            c = np.array([sx * (INNER + THICK / 2), deck(zc) + PARAPET + 0.035, zc])
            M = np.stack([np.array([1.0, 0, 0]), up, np.cross((1.0, 0, 0), up)], axis=1)
            cc = mul(mix(LIMESTONE, S(0.60, 0.59, 0.55), 0.5), rnd.uniform(0.88, 1.10))
            sd = i * 1.7 + sx
            box(g.mat("ko"), c, (THICK + 0.11, 0.10, w - 0.010), 0.018, M @ rot((0, 1, 0), rnd.normal(0, 0.008)),
                lambda l, p, cc=cc, sd=sd: mix(mul(cc, 0.90 + 0.16 * fbm(p, 4, sd)), MOSS, 0.60 * smooth(0.0, 0.5, fbm(p, 2.1, 8.0) + 0.12 * (l[1] > 0))),
                taper=lambda l, sd=sd: l * (1.0, 1.0 + 0.10 * math.sin(sd * 3 + l[2] * 9), 1.0))
            z += w
            i += 1
        # square posts where it ends
        for sz in (-1, 1):
            c = np.array([sx * (INNER + THICK / 2), deck(HL), sz * (HL + 0.12)])
            for k in range(4):
                for f in ((0, 1), (0, -1), (2, 1), (2, -1)):
                    stone(g, c + (0, -0.30 + 0.265 * k + 0.13, 0), (0.50, 0.255, 0.50), rot((0, 1, 0), 0.02 * math.sin(k * 5 + sx)), mul(LIMESTONE, 1.03), k + sx * 3 + sz * 7.0, 0.035, 0.13, n=1, moss=0.4 if k else 0.8, face=f)
            y = -0.30 + 0.265 * 4
            box(g.mat("ko"), c + (0, y + 0.045, 0), (0.60, 0.09, 0.60), 0.016, None, lambda l, p: mix(mul(LIMESTONE, 0.95 + 0.12 * fbm(p, 4, 3)), MOSS, 0.4 * smooth(0.0, 0.5, fbm(p, 2.1, 8.0))))
            lathe(g, [(0.40, y + 0.088), (0.02, y + 0.25), (0.0, y + 0.252)], 4, lambda t, k, p: mix(mul(LIMESTONE, 0.95 + 0.12 * fbm(p, 4, 3)), MOSS, 0.5 * smooth(0.0, 0.5, fbm(p, 2.1, 8.0))), c, rot((0, 1, 0), math.pi / 4), close=False)
    # the vault, stones along the barrel
    n = 15
    for i in range(n):
        a = -A0 + 2 * A0 * (i + 0.5) / n
        d = np.array([0, math.cos(a), math.sin(a)])
        t = np.array([0, -math.sin(a), math.cos(a)])
        x = -OUTER + 0.10
        while x < OUTER - 0.12:
            w = rnd.uniform(0.42, 0.80)
            w = min(w, OUTER - 0.10 - x)
            if OUTER - 0.10 - x - w < 0.25:
                w = OUTER - 0.10 - x
            M = np.stack([np.array([1.0, 0, 0]), t, -d], axis=1)
            if np.linalg.det(M) < 0:
                M[:, 0] *= -1
            stone(g, np.array([x + w / 2, CY, 0]) + d * (R + 0.12), (w - 0.012, 2 * A0 / n * R - 0.012, 0.25), M, mul(LIMESTONE, 0.78), i * 3.3 + x, 0.05, 0.14, n=1, moss=0.35)
            x += w
    # its two feet, standing in the water
    for sz in (-1, 1):
        P = Plane((0, 0, sz * SPAN), (-sz, 0, 0))
        P = Plane((0, 0, sz * SPAN), (1, 0, 0) if sz < 0 else (-1, 0, 0))
        for x, y, w, h in courses(-OUTER + 0.08, OUTER - 0.08, -1.75, SPRING + 0.02, 50 + sz, (0.18, 0.30), (0.34, 0.66)):
            stone(g, P(x, y, -0.11), (w - 0.014, h - 0.014, 0.26), P.M, mul(LIMESTONE, 0.70), x + y * 5 + sz, 0.05, 0.16, n=1, moss=0.8)
    # the way over it: flat stones, the cart's two wheels have worn them lower
    z = -HL - 0.05
    row = 0
    while z < HL + 0.03:
        dz = min(rnd.uniform(0.26, 0.38), HL + 0.05 - z)
        if HL + 0.05 - z - dz < 0.16:
            dz = HL + 0.05 - z
        x = -INNER + 0.02 - rnd.uniform(0, 0.18)
        while x < INNER - 0.02:
            w = rnd.uniform(0.24, 0.50)
            a, b = max(x, -INNER + 0.02), min(x + w, INNER - 0.02)
            if INNER - 0.02 - b < 0.13:
                b = INNER - 0.02
            if b - a > 0.08:
                zc = z + dz / 2
                xc = (a + b) / 2
                t = along(zc)
                M = np.stack([np.array([1.0, 0, 0]), t, np.cross((1.0, 0, 0), t)], axis=1)
                rut = 0.020 * math.exp(-((abs(xc) - 0.66) / 0.20) ** 2)
                c = np.array([xc, deck(zc) - 0.085 - rut + rnd.uniform(-0.006, 0.004), zc])
                stone(g, c, (b - a - 0.018, dz - 0.018, 0.18), M @ rot((0, 0, 1), rnd.normal(0, 0.012)), mul(mix(LIMESTONE, S(0.50, 0.47, 0.42), 0.55), 0.88), xc * 5 + zc * 3, 0.09, 0.17, n=1, moss=0.10 + 0.45 * smooth(0.9, 1.5, abs(xc)))
            x = b if b >= INNER - 0.02 else x + w
            if b >= INNER - 0.02:
                break
        z += dz
        row += 1
    s0 = len(g.f)
    g.mat("fold")
    prev = None
    for z in np.linspace(-HL - 0.05, HL + 0.05, 24):
        r_ = [g.vert((x, deck(z) - 0.030 - 0.020 * math.exp(-((abs(x) - 0.66) / 0.20) ** 2), z), S(0.33, 0.30, 0.22)) for x in np.linspace(-INNER, INNER, 9)]
        if prev:
            for j in range(8):
                g.face((prev[j], prev[j + 1], r_[j + 1], r_[j]), [(0.4 * (j + a), z + b * 0.4) for a, b in ((0, 0), (1, 0), (1, 1), (0, 1))])
        prev = r_
    g.turn(s0, (0, 1, 0))
    return [build("hid", g, 55.0)]


# ------------------------------------------------------------------ the ruin

RX, RZ, RT = 3.5, 2.6, 0.5
HATCH = (-1.45, -1.2)
WALLS = [
    ((-RX - 0.25, -RZ), (RX + 0.25, -RZ), [2.7, 2.8, 2.5, 2.0, 1.3, 0.85, 1.15, 1.7, 1.4]),
    ((-RX, RZ + 0.25), (-RX, -RZ - 0.25), [0.5, 0.75, 0.42, 0.95, 1.6, 2.3, 2.7]),
    ((RX, -RZ - 0.25), (RX, RZ + 0.25), [1.4, 1.7, 1.5, 0.85, 0.8, 1.55, 1.1, 0.6]),
    ((RX + 0.25, RZ), (-RX - 0.25, RZ), [0.95, 1.4, 1.85, 2.25, 2.35, 2.2, 1.7, 0.85, 0.82, 1.4, 0.9, 0.5]),
]
DOOR = (1.0, 0.52, 1.35)             # its middle, half its width, where its arch begins


def rom():
    g = Geo()
    rnd = np.random.default_rng(17)
    for wi, (a, b, tops) in enumerate(WALLS):
        a, b = np.array(a), np.array(b)
        L = float(np.linalg.norm(b - a))
        d = (b - a) / L
        X = np.array([d[0], 0, d[1]])
        N = np.cross(X, (0, 1, 0))
        o = np.array([a[0], 0, a[1]])
        ht = lambda s: float(np.interp(s, np.linspace(0, L, len(tops)), tops))
        front = wi == 3
        dx = (RX + 0.25 - DOOR[0]) if front else None       # where the doorway is along this wall
        wx = (RX + 0.25 - (-1.7)) if front else None
        for x, y, w, h in courses(0.0, L, -0.45, 2.9, 60 + wi, (0.15, 0.26), (0.26, 0.60)):
            top = ht(x) + 0.10 * math.sin(x * 5 + wi)
            if y - h / 2 > top - 0.06:
                continue
            if front:
                # the doorway under its round arch
                q = math.hypot(x - dx, max(0.0, y - DOOR[2]))
                if q < DOOR[1] + 0.26 and y + h / 2 > 0.02:
                    if abs(x - dx) < DOOR[1] + 0.02 or y > DOOR[2]:
                        continue
                    s_ = np.sign(x - dx)
                    e = dx + s_ * (DOOR[1])
                    f = x + s_ * w / 2
                    x, w = (e + f) / 2, abs(f - e)
                    if w < 0.08:
                        continue
            t = RT * rnd.uniform(0.94, 1.08)
            tone = mul(mix(LIMESTONE, S(0.56, 0.55, 0.51), rnd.random()), rnd.uniform(0.80, 1.08))
            sd = rnd.uniform(0, 90)
            loose = y + h > top - 0.05
            M = np.stack([X, np.array([0, 1.0, 0]), N], axis=1) @ rot((0, 1, 0), rnd.normal(0, 0.05 if loose else 0.012)) @ rot((0, 0, 1), rnd.normal(0, 0.05 if loose else 0.01))
            k = rnd.uniform(-1, 1, (8,)) * 0.07

            def shape(l, k=k, w=w, h=h):
                i = (l[0] > 0) * 1 + (l[1] > 0) * 2 + (l[2] > 0) * 4
                return l * (1 + k[i], 1 + k[(i + 3) % 8], 1 + 0.6 * k[(i + 5) % 8])

            def col(l, p, tone=tone, sd=sd, h=h):
                m = smooth(-0.05, 0.45, fbm(p, 1.6, 4.0) + 0.35 * (l[1] > h * 0.3) + 0.45 * smooth(0.6, 0.0, p[1]) + (0.2 if loose else 0.0))
                return mix(mul(tone, 0.88 + 0.2 * fbm(p, 5, sd)), mul(LICHEN, 0.75 + 0.4 * fbm(p, 9, 2)), 0.75 * m)
            box(g.mat("ko"), o + X * x + np.array([0, y, 0]), (w - 0.012, h - 0.012, t), min(w, h) * 0.15, M, col, shape)
        # mortar and rubble inside the wall
        n = int(L / 0.25)
        s0 = len(g.f)
        g.mat("ko")
        for s in (1, -1):
            prev = None
            for i in range(n + 1):
                x = L * i / n
                hole = front and abs(x - dx) < DOOR[1] + 0.02
                t = max(0.0, ht(x) - 0.16)
                lo = -0.4 if not hole else min(t, DOOR[2] + math.sqrt(max(0.0, (DOOR[1] + 0.22) ** 2 - (x - dx) ** 2)))
                row = [g.vert(o + X * x + N * s * (RT / 2 - 0.045) + np.array([0, y, 0]), mul(MORTAR, 0.62)) for y in (lo, t)] + [g.vert(o + X * x + np.array([0, t + 0.05, 0]), mul(MORTAR, 0.6))]
                if prev:
                    s1 = len(g.f)
                    g.face((prev[0], row[0], row[1], prev[1]), [(x, 0), (x + 0.25, 0), (x + 0.25, 1), (x, 1)])
                    g.turn(s1, N * s)
                    s1 = len(g.f)
                    g.face((prev[1], row[1], row[2], prev[2]), [(x, 0), (x + 0.25, 0), (x + 0.25, 0.25), (x, 0.25)])
                    g.turn(s1, (0, 1, 0))
                prev = row
        if front:
            for i in range(9):
                a_ = math.pi * (i + 0.5) / 9
                r_ = DOOR[1] + 0.15
                c = o + X * (dx + math.cos(a_) * r_) + np.array([0, DOOR[2] + math.sin(a_) * r_, 0])
                Y = X * math.cos(a_) + np.array([0, math.sin(a_), 0])
                M = np.stack([np.cross(Y, N), Y, N], axis=1)
                tone = mul(LIMESTONE, rnd.uniform(0.92, 1.1))
                box(g.mat("ko"), c, (math.pi / 9 * r_ - 0.010, 0.29, RT + 0.05), 0.026, M, lambda l, p, tone=tone: mix(mul(tone, 0.9 + 0.2 * fbm(p, 5, 3)), MOSS, 0.6 * smooth(0.0, 0.5, fbm(p, 1.6, 4.0))))
    # the chimney stack still stands in the back corner, of brick
    k = 0
    y = -0.2
    while y < 3.55:
        lean = np.array([y * 0.025, 0, y * -0.012])
        for ax, sgn in ((0, 1), (0, -1), (1, 1), (1, -1)):
            for i in range(3):
                q = -0.36 + 0.24 * (i + 0.5) + (0.0 if k % 2 else 0.0)
                if y > 3.2 and rnd.random() < 0.45:
                    continue
                c = np.array([q, y + 0.036, sgn * 0.30]) if ax == 0 else np.array([sgn * 0.30, y + 0.036, q])
                size = (0.232, 0.064, 0.115) if ax == 0 else (0.115, 0.064, 0.232)
                tone = mul(mix(S(0.47, 0.285, 0.225), S(0.33, 0.245, 0.215), rnd.random()), rnd.uniform(0.78, 1.08))
                if (k % 2 == 0) == (ax == 0) or i == 1:
                    box(g.mat("cserep"), np.array([-RX + 0.62, 0, -RZ + 0.62]) + lean + c, size, 0.008, rot((0, 1, 0), rnd.normal(0, 0.02)), lambda l, p, tone=tone: mix(mul(tone, 0.9 + 0.2 * fbm(p, 9)), MOSS, 0.5 * smooth(0.1, 0.5, fbm(p, 2.0, 4.0))))
        y += 0.075
        k += 1
    box(g.mat("ko"), (-RX + 0.62 + 0.04, 1.55, -RZ + 0.62 - 0.02), (0.58, 3.5, 0.58), 0.01, rot((0, 0, 1), -0.025), mul(MORTAR, 0.6))
    # stones that have come down, along the walls and in the grass
    for i in range(60):
        x, z = rnd.uniform(-RX - 1.4, RX + 1.4), rnd.uniform(-RZ - 1.4, RZ + 1.4)
        near = min(abs(abs(x) - RX), abs(abs(z) - RZ))
        if near > 1.0 or near < 0.33 or math.hypot(x - HATCH[0], z - HATCH[1]) < 1.0 or (abs(x - DOOR[0]) < 0.8 and z > 1.2):
            continue
        s = rnd.uniform(0.12, 0.30)
        tone = mul(mix(LIMESTONE, S(0.56, 0.55, 0.51), rnd.random()), rnd.uniform(0.75, 1.0))
        kk = rnd.uniform(-1, 1, 8) * 0.12
        box(g.mat("ko"), (x, s * 0.16, z), (s * rnd.uniform(1.1, 1.8), s * 0.72, s), s * 0.13, rot((0, 1, 0), rnd.uniform(0, 3)) @ rot((1, 0, 0), rnd.normal(0, 0.25)),
            lambda l, p, tone=tone: mix(mul(tone, 0.88 + 0.2 * fbm(p, 6)), MOSS, 0.85 * smooth(-0.05, 0.4, fbm(p, 2.4, 6.0) + 0.3 * (l[1] > 0))),
            lambda l, kk=kk: l * (1 + kk[(l[0] > 0) * 1 + (l[2] > 0) * 2], 1, 1 + kk[4 + (l[0] > 0) * 1 + (l[2] > 0) * 2]))
    out = [build("rom", g, 42.0)]
    # --- the roof: two rafters still lean on each other, the rest lies about
    g = Geo()
    y0 = 2.55
    for z in (-1.9, -0.55):
        t = 0.10 * (z > -1)
        beam(g, (-RX + 0.10, y0 - 0.05, z), (-0.35 + t, y0 + 1.75, z - 0.05), 0.15, 0.13, (0, 0, 1), z, OAK, n=3, warp=0.02)
        if z < -1:
            beam(g, (2.35, 1.30, z), (-0.30, y0 + 1.72, z - 0.10), 0.15, 0.13, (0, 0, 1), z + 3, OAK, n=3, warp=0.02)
            beam(g, (-2.0, y0 + 0.62, z + 0.02), (0.85, y0 + 0.55, z - 0.03), 0.12, 0.11, (0, 0, 1), z + 5, OAK)
    beam(g, (-RX + 0.05, y0 - 0.12, -RZ + 0.1), (-RX + 0.05, y0 - 0.45, 0.4), 0.15, 0.14, (1, 0, 0), 4, OAK, n=3, warp=0.02)
    beam(g, (0.2, 0.10, 0.95), (3.1, 1.55, -0.6), 0.16, 0.15, (0, 0, 1), 9, mul(OAK, 0.8), n=3, warp=0.03)
    beam(g, (-2.9, 0.12, 1.65), (-0.6, 0.30, 0.55), 0.14, 0.13, (0, 1, 0), 11, mul(OAK, 0.8), n=2, warp=0.02)
    out.append(build("rom_gerenda", g, 45.0))
    # --- the cellar's mouth: a stone curb, the shaft with its steps, and the lid
    g = Geo()
    hx, hz = HATCH
    for (cx, cz, w, d) in ((0, -0.50, 1.32, 0.20), (0, 0.50, 1.32, 0.20), (-0.57, 0, 0.19, 0.80), (0.57, 0, 0.19, 0.80)):
        box(g.mat("ko"), (hx + cx, 0.06, hz + cz), (w, 0.24, d), 0.02, None, lambda l, p: mix(mul(LIMESTONE, 0.85 + 0.2 * fbm(p, 5)), MOSS, 0.4 * smooth(0.0, 0.4, fbm(p, 3, 3))))
    for n_, u in (((0, 0, 1), (1, 0, 0)), ((0, 0, -1), (-1, 0, 0)), ((1, 0, 0), (0, 0, -1)), ((-1, 0, 0), (0, 0, 1))):
        n_ = np.array(n_, float)
        half = 0.40 if n_[2] else 0.475
        span = 0.95 if n_[2] else 0.80
        c = np.array([hx, 0, hz]) - n_ * half
        P = Plane(c - np.array(u) * span / 2 - (0, 1.6, 0), u)
        s0 = len(g.f)
        g.mat("ko")
        q = [g.vert(P(a, b), mul(LIMESTONE, 0.02 + 0.55 * (b > 1))) for a, b in rect(0, 0, span, 1.75)]
        g.face(q, [(0, 0), (span, 0), (span, 1.75), (0, 1.75)])
        g.turn(s0, n_)
    for i in range(5):
        box(g.mat("ko"), (hx, -0.12 - 0.26 * i, hz + 0.28 - 0.17 * i), (0.93, 0.10, 0.24), 0.015, None, mul(LIMESTONE, 0.55 * 0.62 ** i))
    s0 = len(g.f)
    g.mat("black").face([g.vert((hx + a, -1.55, hz + b), S(0.004, 0.004, 0.004)) for a, b in rect(-0.48, -0.41, 0.48, 0.41)])
    g.turn(s0, (0, 1, 0))
    out.append(build("rom_akna", g, 45.0))
    g = Geo()
    for k in range(5):
        x = -0.42 + 0.21 * k
        tone = mul(OAK, 0.85 + 0.3 * abs(math.sin(k * 5.1)))
        board(g.mat("beam"), (x, 0.0, 0.0), (x, 0.0, 0.90), 0.200, 0.045, (1, 0, 0), lambda q, x_, p, tone=tone: mix(mul(tone, 0.9 + 0.2 * fbm((p[0] * 9, p[1], p[2]), 2)), MOSS, 0.4 * smooth(0.1, 0.5, fbm(p, 4, 2))), 0.005, 2, 0.003, k)
    for z in (0.16, 0.72):
        beam(g, (-0.50, 0.040, z), (0.50, 0.040, z), 0.10, 0.035, (0, 0, 1), z, OAK)
        for x in (-0.42, -0.21, 0.0, 0.21, 0.42):
            lathe(g.mat("iron"), [(0.0, 0.066), (0.008, 0.064), (0.012, 0.058)], 8, S(0.20, 0.16, 0.13), (x, 0, z), close=False)
    for x in (-0.34, 0.34):
        tube(g.mat("iron"), [(x, 0.030, -0.03), (x, 0.030, 0.42), (x, 0.028, 0.52)], [0.024, 0.016, 0.004], 6, S(0.20, 0.16, 0.13), ry=0.004, up=(0, 1, 0))
    tube(g, [(0.065 * math.cos(t), 0.045 + 0.004 * math.sin(t * 2), 0.80 + 0.065 * math.sin(t)) for t in np.linspace(0, TAU, 28, endpoint=False)], 0.009, 8, S(0.24, 0.18, 0.14), closed=True)
    out.append(build("rom_csapo", g, 45.0))
    return out


ALL = [hid, rom]


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    done = []
    for fn in ALL:
        if not ONLY or fn.__name__ in ONLY:
            done += fn()
    for o in done:
        if o.name != "rom_akna":
            bake_ao([o], 0.85, 20, 0.5 if o.name in ("hid", "rom") else 0.15, 0.2)
    for o in done:
        print("part %-14s %6d tris  %s" % (o.name, tris(o), [m.name for m in o.data.materials]))
    export(OUT, done)
    print("exported", OUT)


if __name__ == "__main__":
    main()
