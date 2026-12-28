"""Csigaszedő: the press house on the vineyard hill and what stands about it, modelled in Blender and
exported to one GLB.

  blender -b --factory-startup --python tools/blender/hegy.py -- assets/props/hegy.glb [part ...]

  preshaz        the house: lime over stone, the arched cellar door towards +z
  preshaz_teto   its tiles
  preshaz_uveg   the panes
  lugas          the frame of the arbour beside the door (the vines on it grow in the game)
  aszok          a cask lying on its cradle, its tap towards +z
  demizson       a wicker demijohn
  szolopres      the old basket press

Materials are named as in scripts/gear.gd; metres, y up.
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy  # noqa: E402
import numpy as np  # noqa: E402
from epulet import (EARTH, LARCH, LIME, MOSS, TIN, Plane, Slope, arch, band, chimney, circle, corner, downpipe, frame_band, gutter,  # noqa: E402
                    lime, plank_door, rect, ridge, stone, tiles, under, wall, window)
from falu import beam, opening  # noqa: E402
from shapes import S, TAU, Geo, bake_ao, board, box, build, export, fbm, lathe, loft, mix, mul, rod, rot, screw, smooth, spline, tris, tube, unit, worn  # noqa: E402
from shed import iron, wood_tone  # noqa: E402

ARGS = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
OUT = ARGS[0] if ARGS else "hegy.glb"
ONLY = ARGS[1:]

PX, PZ, PP, PITCH = 3.1, 2.1, 2.26, 0.86       # half its length and width, its walls' height, the roof's slope
RIDGE = PP + PZ * PITCH
STONE = S(0.63, 0.585, 0.49)
BLUE = S(0.27, 0.41, 0.56)
OAK = S(0.45, 0.33, 0.215)
DOOR = (-0.35, 0.72, 1.70)                     # the cellar door: its middle, half its width, its top


def rafters(g, P, seed, col=LARCH, gap=0.82, lo=-0.02, hi=1.6):
    n = int(P.W / gap)
    for i in range(n + 1):
        a = 0.10 + (P.W - 0.20) * i / n
        beam(g, P(a, lo, -0.075), P(a, hi, -0.075), 0.075, 0.095, P.x, seed + i, col)


def blue(seed=0.0, wear=0.45):
    def col(p):
        k = smooth(0.40, 0.0, p[1])
        c = mix(mul(BLUE, 0.92 + 0.16 * fbm(p, 2.0, seed)), S(0.50, 0.46, 0.38), 0.55 * k)
        return worn(c, wear * (0.3 + 1.1 * max(0.0, fbm(p, 1.7, seed + 3)) + 0.6 * k))
    return col


def preshaz():
    g, glass, t = Geo(), Geo(), Geo()
    col = lime(LIME, 51.0, 0.0, 0.50, 0.9, PP)
    r = 0.060
    F = Plane((0, 0, PZ))
    dx, dw, dh = DOOR
    door = arch(dx - dw, 0.06, dx + dw, dh, 18)
    win = [opening(-2.20, 1.00, 0.52, 0.62), opening(1.95, 1.00, 0.52, 0.62)]
    wall(g, F, rect(-PX + r, -0.45, PX - r, PP - 0.08), [door] + win, col, depth=0.30, seed=51)
    # two leaves of thick boards, the right one a hand open: it is dark inside and smells of wine
    green = S(0.21, 0.315, 0.235)
    plank_door(g, F.at(dx - dw, 0.06), dw, dh, -0.17, green, 6.0, 4, True, 0.45, stop=False)
    s0 = len(g.v)
    Q = Plane((0, 0, 0), (-1, 0, 0))                    # hung on the right: it reaches to -x and still looks out
    Q.n, Q.M = np.array([0.0, 0.0, 1.0]), np.eye(3)
    plank_door(g, Q, dw, dh, 0.0, green, 9.0, 4, True, 0.45, stop=False)
    g.move(rot((0, 1, 0), -0.62), (dx + dw, 0.06, PZ - 0.18), s0)
    # what one sees through the gap
    s0 = len(g.f)
    q = [g.mat("filc").vert(F(x, y, -0.95), S(0.030, 0.022, 0.016)) for x, y in rect(dx - dw - 0.5, 0.0, dx + dw + 0.5, dh + 0.4)]
    g.face(q)
    g.turn(s0, F.n)
    s0 = len(g.f)
    g.face([g.mat("ko").vert((x, 0.058, z), S(0.16, 0.13, 0.10)) for x, z in ((dx - dw - 0.3, PZ - 0.10), (dx + dw + 0.3, PZ - 0.10), (dx + dw + 0.3, PZ - 0.95), (dx - dw - 0.3, PZ - 0.95))], [(0, 0), (2, 0), (2, 1), (0, 1)])
    g.turn(s0, (0, 1, 0))
    # the ring of cut stones round it: uprights, then the arch with its keystone
    spring = dh - dw
    rnd = np.random.default_rng(5)
    for sx in (-1, 1):
        y = 0.0
        i = 0
        while y < spring - 0.02:
            h = min(rnd.uniform(0.24, 0.34), spring - y)
            if spring - y - h < 0.12:
                h = spring - y
            w = 0.27 if i % 2 else 0.20
            stone(g, F(dx + sx * (dw + w / 2 + 0.012), y + h / 2, -0.055), (w, h - 0.012, 0.22), None, STONE, 7.0 + i * 1.7 + sx, 0.03, 0.12, n=1, moss=0.25)
            y += h
            i += 1
    n = 9
    for i in range(n):
        th = math.pi * (i + 0.5) / n
        key = i == n // 2
        ro = 0.255 if key else 0.215
        c = np.array([dx + math.cos(th) * (dw + 0.012 + ro / 2), spring + math.sin(th) * (dw + 0.012 + ro / 2)])
        w = math.pi * (dw + ro * 0.5) / n
        M = np.stack([F.x * math.sin(th) - F.y * math.cos(th), F.x * math.cos(th) + F.y * math.sin(th), F.n], axis=1)
        stone(g, F(c[0], c[1], -0.055 + (0.025 if key else 0.0)), (w - 0.012, ro, 0.22), M, mul(STONE, 1.05), 23.0 + i * 1.3, 0.03, 0.12, n=1, moss=0.15)
    # a bunch of grapes cut into the keystone
    k0 = F(dx, spring + dw + 0.135, 0.083)
    for a_, b_ in ((0, 0.045), (-0.022, 0.030), (0.022, 0.030), (-0.034, 0.008), (-0.011, 0.010), (0.012, 0.010), (0.034, 0.008), (-0.022, -0.013), (0.0, -0.011), (0.022, -0.013), (-0.011, -0.034), (0.011, -0.034), (0.0, -0.054)):
        lathe(g.mat("ko"), [(0, 0.011), (0.008, 0.0085), (0.0125, 0.0), (0.0125, -0.006)], 8, mul(STONE, 0.93), k0 + F.x * a_ + F.y * b_, np.stack([F.x, F.n, -F.y], axis=1), close=False)
    # the windows: small, barred on the right
    for i, o in enumerate(win):
        window(g, glass, F.at(*o[0]), 0.52, 0.62, -0.15, S(0.36, 0.47, 0.58), bars=2, seed=61 + i, wear=0.6, style=0.75)
        frame_band(g, F, o, 0.070, 0.015, blue(3.0 + i, 0.5), 5.0 + i)
        for x in np.linspace(o[0][0] + 0.10, o[1][0] - 0.10, 4):
            rod(g.mat("iron"), F(x, o[0][1] - 0.02, -0.055), F(x, o[2][1] + 0.02, -0.055), 0.0075, None, 7, lambda *q: S(0.20, 0.17, 0.15))
        rod(g, F(o[0][0] - 0.02, o[0][1] + 0.31, -0.055), F(o[1][0] + 0.02, o[0][1] + 0.31, -0.055), 0.0065, None, 7, lambda *q: S(0.20, 0.17, 0.15))
    PL = [(0.036, -0.45), (0.036, 0.0), (0.034, 0.44), (0.026, 0.468), (0.010, 0.485), (-0.004, 0.490)]
    for a0, a1 in ((-PX, dx - dw - 0.26), (dx + dw + 0.26, PX)):
        band(g, F, a0, a1, PL, blue(2.0), seed=2)
    # the other walls: a loading hatch in one gable, a round hole in the other, nothing at the back
    ap = RIDGE - 0.12
    E, W_, B = Plane((PX, 0, 0), (0, 0, -1)), Plane((-PX, 0, 0), (0, 0, 1)), Plane((0, 0, -PZ), (-1, 0, 0))
    for i, P in enumerate((E, W_)):
        hatch = [opening(0.0, 2.10, 0.66, 0.86)] if i == 0 else [circle(0, 2.72, 0.15, 18)]
        wall(g, P, [(-PZ + r, -0.45), (PZ - r, -0.45), (PZ - r, PP - 0.10), (0, ap), (-PZ + r, PP - 0.10)], hatch, col, seed=53 + i)
        band(g, P, -PZ, PZ, PL, blue(5.0 + i), seed=4 + i)
        if i == 0:
            plank_door(g, P.at(-0.33, 2.10), 0.66, 0.86, -0.08, LARCH, 12, 4)
        else:
            s0 = len(g.f)
            q = [g.mat("wood").vert(P(x, y, -0.2), S(0.02, 0.02, 0.02)) for x, y in rect(-0.3, 2.45, 0.3, 3.0)]
            g.face(q)
            g.turn(s0, P.n)
    wall(g, B, rect(-PX + r, -0.45, PX - r, PP - 0.08), [], col, seed=56)
    band(g, B, -PX, PX, PL, blue(8.0), seed=7)
    for x, z, a, b in ((-PX, -PZ, (-1, 0, 0), (0, 0, -1)), (PX, -PZ, (1, 0, 0), (0, 0, -1)), (-PX, PZ, (-1, 0, 0), (0, 0, 1)), (PX, PZ, (1, 0, 0), (0, 0, 1))):
        corner(g, (x, 0, z), a, b, PP + 0.33, r, col, -0.45, seed=x + z)
    # the threshold, hollowed by a hundred harvests
    stone(g, (dx, -0.02, PZ + 0.16), (1.75, 0.22, 0.44), None, mul(STONE, 0.96), 3.0, 0.03, 0.08, face=(1, 1), moss=0.4)
    stone(g, (dx, -0.02, PZ + 0.16), (1.75, 0.22, 0.44), None, mul(STONE, 0.90), 3.0, 0.03, 0.08, face=(2, 1), moss=0.4)
    # the roof
    ox, oz = 0.30, 0.38
    wd, ey = 2 * (PX + ox), PP - oz * PITCH
    d = np.array([0.0, RIDGE - ey, -(PZ + oz)])
    L = float(np.linalg.norm(d))
    A = Slope((-PX - ox, ey, PZ + oz), (1, 0, 0), d, wd, L, 0.06)
    Z = Slope((PX + ox, ey, -PZ - oz), (-1, 0, 0), d * (1, 1, -1), wd, L, 0.06)
    for i, P in enumerate((A, Z)):
        tiles(t, P, 71 + i, moss=0.45 + 0.35 * i, old=0.8)
        under(t, P, 0.02, wd - 0.02, 0.004)
        under(t, P, 0.03, wd - 0.03, -0.018, lambda p: mul(LARCH, 0.55 + 0.25 * fbm((p[0] * 7, p[1], p[2]), 1.5, 3)), "beam", down=True, n=20, m=2)
        rafters(t, P, 70 * i + 7, hi=1.2)
        for a in (-0.012, wd + 0.012):
            pts = [P(a, b, -0.045) for b in np.linspace(-0.10, L + 0.03, 8)]
            for q0, q1 in zip(pts, pts[1:]):
                board(t.mat("beam"), q0, q1 + unit(q1 - q0) * 0.003, 0.150, 0.024, P.n, lambda q, x, p: mul(S(0.36, 0.30, 0.235), 0.9 + 0.2 * fbm(p, 3, 4)), 0.003, 0, seed=a)
    ridge(t, [A(a, L, 0.012) for a in np.linspace(0, wd, 19)], seed=8)
    for x, s in ((-PX - ox + 0.05, 1), (PX + ox - 0.05, -1)):
        for z, y in ((0, RIDGE - 0.23), (PZ - 0.04, PP - 0.13), (-PZ + 0.04, PP - 0.13)):
            beam(t, (x, y, z), (x + s * 0.5, y, z), 0.12, 0.13, (0, 0, 1), x + z, LARCH)
    gutter(t, (-PX - ox + 0.02, ey - 0.045, PZ + oz + 0.055), (PX + ox - 0.02, ey - 0.10, PZ + oz + 0.055), (0, 0, 1), seed=3)
    downpipe(t, (PX + 0.10, ey - 0.15, PZ + oz + 0.055), (PX - 0.10, 0.0, PZ + 0.09), (0, 0, -(oz - 0.035)), seed=4)
    chimney(t, (1.75, -0.50), 0.42, 0.42, RIDGE - 0.75, RIDGE + 0.42, 9.0)
    return [build("preshaz", g, 48.0), build("preshaz_uveg", glass, 30.0, recalc=False), build("preshaz_teto", t, 38.0)]


# ------------------------------------------------------------------ about the house

AX0, AX1, AZ0, AZ1, AH = 0.92, 3.30, 0.10, 1.75, 2.06          # the arbour, from the house's wall


def lugas():
    """Its origin lies on the wall's foot (put it at z = 2.1 of the house)."""
    g = Geo()
    tone = S(0.43, 0.345, 0.25)
    for x in (AX0, (AX0 + AX1) / 2, AX1):
        P = spline([(x, -0.2, AZ1), (x + 0.02, 1.0, AZ1 + 0.012), (x - 0.01, AH + 0.02, AZ1)], 9)
        tube(g.mat("beam"), P, [0.047 - 0.0010 * i for i in range(9)], 9, lambda i, k, p, x=x: mix(mul(tone, 0.86 + 0.26 * fbm((p[0] * 9, p[1] * 1.5, p[2] * 9), 1.6, x)), MOSS, 0.4 * smooth(0.4, 0.0, p[1])), caps="flat")
    for z in (AZ0, AZ1):
        beam(g, (AX0 - 0.16, AH + 0.055, z), (AX1 + 0.16, AH + 0.055, z), 0.085, 0.075, (0, 0, 1), z * 3, tone, n=3, warp=0.012)
    n = 7
    for i in range(n):
        x = AX0 + (AX1 - AX0) * i / (n - 1)
        tube(g, [(x, AH + 0.115, AZ0 - 0.08), (x + 0.015, AH + 0.108, 0.9), (x - 0.01, AH + 0.112, AZ1 + 0.22)], [0.024, 0.026, 0.021], 7, lambda i_, k, p, i=i: mul(tone, 0.80 + 0.35 * fbm((p[0] * 9, p[1] * 9, p[2] * 1.5), 1.6, i)), caps="flat")
    for z in (0.62, 1.22):
        tube(g, [(AX0 - 0.10, AH + 0.146, z), ((AX0 + AX1) / 2, AH + 0.140, z + 0.02), (AX1 + 0.10, AH + 0.146, z)], 0.012, 6, lambda i_, k, p: mul(tone, 0.9 + 0.3 * fbm(p, 5, 2)), caps="flat")
    for x in (AX0, AX1):
        beam(g, (x, AH - 0.42, AZ1 - 0.02), (x + (0.34 if x == AX0 else -0.34), AH - 0.01, AZ1 - 0.02), 0.055, 0.045, (0, 0, 1), x * 7, tone)
    return build("lugas", g, 48.0)


def cask(g, H, r0, r1, seed, n=20, tone=OAK):
    """A cask standing on the origin: staves, hoops and its two heads."""
    rnd = np.random.default_rng(seed)
    R = lambda t: r0 + (r1 - r0) * math.sin(math.pi * (0.02 + 0.96 * t)) ** 0.85
    ts = np.linspace(0, 1, 11)
    g.mat("beam")
    for i in range(n):
        a0, a1 = TAU * i / n + 0.004, TAU * (i + 1) / n - 0.004
        tn = mul(tone, rnd.uniform(0.80, 1.16))
        sd = float(rnd.random() * 40)
        rows = []
        for t in ts:
            rows.append([(math.cos(a0 + (a1 - a0) * q) * (R(t) + e), H * t, math.sin(a0 + (a1 - a0) * q) * (R(t) + e)) for q, e in ((0, -0.004), (0.12, 0), (0.38, 0.002), (0.62, 0.002), (0.88, 0), (1, -0.004), (0.92, -0.028), (0.08, -0.028))])

        def col(p, j, k, tn=tn, sd=sd):
            w = wood_tone(tn, sd)(0.5, 0, (p[1] * 0.4, math.atan2(p[2], p[0]) * 0.36, sd))
            return mul(mix(w, mul(w, 0.6), 0.5 * smooth(0.1, 0.7, fbm(p, 5, sd))), 0.55 if k > 5 else 1.0)
        f0 = len(g.f)
        th = (a0 + a1) / 2
        loft(g, rows, col, caps=(True, True), uv=lambda i_, k_, sd=sd: (sd + ts[i_] * H, sd * 1.7 + k_ * 0.026))
        mid = np.array([math.cos(th), 0, math.sin(th)])
        g.turn(f0, lambda m, mid=mid: (m - mid * (R(m[1] / H) - 0.014) - (0, m[1], 0)) if 0.004 < m[1] < H - 0.004 else (0, m[1] - H / 2, 0))
    g.mat("iron")
    for t, w in ((0.035, 0.040), (0.14, 0.034), (0.30, 0.034), (0.70, 0.034), (0.86, 0.034), (0.965, 0.040)):
        e = w / 2 / H
        prof = [(R(t - e) + 0.0024, H * t - w / 2), (R(t - e) + 0.0055, H * t - w / 2 + 0.002), (R(t + e) + 0.0055, H * t + w / 2 - 0.002), (R(t + e) + 0.0024, H * t + w / 2)]
        lathe(g, prof, 40, lambda th, k, p: mix(iron(p, t), S(0.40, 0.21, 0.12), 0.45 * smooth(0.0, 0.6, fbm(p, 12, t * 9))), close=True)
    # the heads, each of six boards, set in a little
    for y, s in ((0.035, -1), (H - 0.035, 1)):
        rr = R(y / H) - 0.022
        m = 6
        s0 = len(g.f)                                   # what is behind the joints of the boards: the dark of the cask
        c0 = g.mat("filc").vert((0, y - s * 0.006, 0), S(0.035, 0.024, 0.016))
        rim = [g.vert((math.cos(a) * (rr + 0.012), y - s * 0.006, math.sin(a) * (rr + 0.012)), S(0.035, 0.024, 0.016)) for a in np.linspace(0, TAU, 24, endpoint=False)]
        for i in range(24):
            g.face((c0, rim[i], rim[(i + 1) % 24]))
        g.turn(s0, (0, s, 0))
        for i in range(m):
            x0, x1 = -rr + 2 * rr * i / m + 0.0015, -rr + 2 * rr * (i + 1) / m - 0.0015
            pts = []
            for x in np.linspace(x0, x1, 4):
                pts.append((x, -math.sqrt(max(0.0, rr * rr - x * x))))
            for x in np.linspace(x1, x0, 4):
                pts.append((x, math.sqrt(max(0.0, rr * rr - x * x))))
            c = mul(tone, rnd.uniform(0.82, 1.10))
            s0 = len(g.f)
            q = [g.mat("beam").vert((a, y, b), mul(c, 0.9 + 0.2 * fbm((a * 9, 1, b), 3, i))) for a, b in pts]
            g.face(q, [(b + i, a) for a, b in pts])
            g.turn(s0, (0, s, 0))


def aszok():
    g = Geo()
    H, r0, r1 = 0.86, 0.245, 0.315
    cask(g, H, r0, r1, 4)
    # its bung on top, once it lies
    lathe(g.mat("beam"), [(0.026, 0.0), (0.024, 0.030), (0.020, 0.036), (0, 0.037)], 12, S(0.42, 0.30, 0.19), (0, H / 2, -r1 + 0.004), np.stack([(1, 0, 0), (0, 0, -1), (0, 1, 0)], axis=1), close=False)
    M = rot((1, 0, 0), math.pi / 2)                     # its axis turned from y to z, its bung up
    y = 0.205 + r1
    g.move(M, (0, y, -H / 2), 0)
    # the tap at the foot of its front
    s0 = len(g.v)
    P0 = np.array([0.0, y - r0 + 0.075, H / 2 - 0.036])
    brass = S(0.70, 0.52, 0.24)
    rod(g.mat("beam"), P0, P0 + (0, 0, 0.12), 0.017, 0.013, 10, lambda *q: S(0.46, 0.33, 0.21))
    rod(g, P0 + (0, 0.022, 0.085), P0 + (0, -0.045, 0.085), 0.010, 0.0085, 9, lambda *q: S(0.44, 0.31, 0.20))
    rod(g, P0 + (0, 0.020, 0.085), P0 + (0, 0.062, 0.085), 0.0075, 0.0065, 8, lambda *q: S(0.40, 0.28, 0.18))
    rod(g, P0 + (-0.030, 0.062, 0.085), P0 + (0.030, 0.062, 0.085), 0.0075, None, 8, lambda *q: S(0.40, 0.28, 0.18))
    # two hollowed beams and their cross pieces
    for z in (-0.24, 0.24):
        n = 11
        top = []
        for i in range(n):
            x = -0.34 + 0.68 * i / (n - 1)
            rr = r1 - 0.010 + 0.004
            h = y - math.sqrt(max(1e-6, rr * rr - x * x)) if abs(x) < 0.23 else 0.27
            top.append((x, min(h, 0.27)))
        out = [(-0.34, 0.075)] + top + [(0.34, 0.075)]
        s0 = len(g.f)
        a = [g.mat("beam").vert((x, h, z + 0.05), mul(OAK, 0.62 + 0.2 * fbm((x, h, z), 7, 2))) for x, h in out]
        b = [g.vert((x, h, z - 0.05), mul(OAK, 0.62 + 0.2 * fbm((x, h, z), 7, 3))) for x, h in out]
        k = len(out)
        g.face(a[::-1], [(x, h) for x, h in out[::-1]])
        g.turn(s0, (0, 0, 1))
        s0 = len(g.f)
        g.face(b, [(x, h) for x, h in out])
        g.turn(s0, (0, 0, -1))
        s0 = len(g.f)
        for i in range(k):
            j = (i + 1) % k
            g.face((a[i], a[j], b[j], b[i]), [(out[i][0], 0), (out[j][0], 0), (out[j][0], 0.1), (out[i][0], 0.1)])
        g.turn(s0, lambda m: (m[0] * 2.0 if abs(m[0]) > 0.335 else 0.0, 1.0 if m[1] > 0.09 else -1.0, 0))
    for x in (-0.26, 0.26):
        beam(g, (x, 0.040, -0.36), (x, 0.040, 0.36), 0.10, 0.080, (1, 0, 0), x * 9, mul(OAK, 0.6))
    return build("aszok", g, 45.0)


def demizson():
    g = Geo()
    n = 34
    prof = [(0.0, 0.004), (0.110, 0.0), (0.138, 0.012), (0.150, 0.045), (0.158, 0.105), (0.156, 0.165), (0.143, 0.220), (0.118, 0.262), (0.085, 0.290), (0.060, 0.302), (0.050, 0.306)]
    # woven: each round over and under the ribs by turns
    rows = []
    for (ra, ya), (rb, yb) in zip(prof[1:], prof[2:]):
        m = max(1, int(math.hypot(rb - ra, yb - ya) / 0.0115))
        rows += [(ra + (rb - ra) * i / m, ya + (yb - ya) * i / m) for i in range(m)]
    rows.append(prof[-1])
    lathe(g.mat("cane"), [(0.0, 0.004)] + rows, n * 2, lambda th, k, p: mul(S(0.60, 0.42, 0.24), (0.72 + 0.34 * ((round(th / TAU * n * 2) + k) % 2)) * (0.9 + 0.2 * fbm(p, 6, 2))), rmod=lambda th, k: 0.0 if k == 0 else 0.0042 * (1 if (round(th / TAU * n * 2) // 1 + k) % 2 else -0.3), close=False)
    for sx in (-1, 1):
        q = [(sx * (0.140 + 0.030 * math.sin(math.pi * t)), 0.205 + 0.055 * math.sin(math.pi * t), -0.055 + 0.110 * t) for t in np.linspace(0, 1, 9)]
        tube(g, q, 0.0085, 7, lambda i, k, p: mul(S(0.52, 0.36, 0.20), 0.7 + 0.4 * ((i + k) % 2)))
    glas = S(0.075, 0.150, 0.075)
    lathe(g.mat("glaze"), [(0.056, 0.296), (0.040, 0.318), (0.029, 0.340), (0.0265, 0.372), (0.0335, 0.376), (0.0335, 0.390), (0.0270, 0.394), (0.0200, 0.392), (0.0195, 0.36)], 24, glas, close=False)
    lathe(g.mat("beam"), [(0.0195, 0.380), (0.0205, 0.408), (0.018, 0.414), (0.0, 0.414)], 14, S(0.60, 0.44, 0.29), close=False)
    return build("demizson", g, 50.0)


def szolopres():
    g = Geo()
    old = S(0.44, 0.355, 0.265)
    rnd = np.random.default_rng(12)
    # three splayed feet and the round bed with its lip
    for i in range(3):
        a = TAU * i / 3 + 0.5
        d = np.array([math.cos(a), 0, math.sin(a)])
        beam(g, d * 0.46 + (0, 0.0, 0), d * 0.34 + (0, 0.36, 0), 0.085, 0.085, np.cross(d, (0, 1, 0)), i * 3.0, mul(old, 0.85))
    lathe(g.mat("beam"), [(0.0, 0.335), (0.44, 0.335), (0.455, 0.345), (0.455, 0.445), (0.445, 0.455), (0.415, 0.455), (0.405, 0.445), (0.405, 0.405), (0.0, 0.400)], 40,
          lambda th, k, p: mul(old, (0.75 + 0.35 * fbm((p[0] * 2, p[1] * 5, p[2] * 9), 3, 1)) * (0.8 if k in (6, 7, 8) else 1.0)), close=False)
    # the spout, a stain of must under it
    tube(g.mat("lemez"), [(0, 0.415, 0.40), (0, 0.405, 0.52), (0, 0.375, 0.58)], [0.032, 0.030, 0.028], 10, lambda i, k, p: mul(TIN, 0.8 + 0.3 * fbm(p, 9)), ry=[0.018, 0.016, 0.014], up=(0, 1, 0))
    # the basket: slats a finger apart, held by three hoops
    n = 26
    R, y0, y1 = 0.300, 0.415, 0.985
    for i in range(n):
        a = TAU * i / n
        d, s = np.array([math.cos(a), 0, math.sin(a)]), np.array([-math.sin(a), 0, math.cos(a)])
        c = mul(mix(old, S(0.33, 0.17, 0.17), 0.45 * rnd.random()), rnd.uniform(0.82, 1.12))
        board(g.mat("beam"), d * R + (0, y0, 0), d * R + (0, y1 + rnd.uniform(-0.006, 0.006), 0), 0.052, 0.018, s, lambda q, x, p, c=c, i=i: mix(mul(c, 0.86 + 0.26 * fbm((p[0] * 9, p[1] * 1.4, p[2] * 9), 1.7, i)), S(0.17, 0.05, 0.08), 0.35 * smooth(0.62, 0.42, p[1])), 0.004, 2, 0.0, i)
    for y in (0.50, 0.70, 0.90):
        prof = [(R + 0.0095, y - 0.018), (R + 0.0140, y - 0.016), (R + 0.0140, y + 0.016), (R + 0.0095, y + 0.018)]
        lathe(g.mat("iron"), prof, 44, lambda th, k, p: iron(p, y), close=True)
    # the lid of two half rounds, the blocks on it, the iron spindle and its nut with the long bar
    lathe(g.mat("beam"), [(0.0, 0.905), (0.276, 0.905), (0.280, 0.912), (0.280, 0.950), (0.274, 0.957), (0.0, 0.957)], 36, lambda th, k, p: mul(old, 0.72 + 0.35 * fbm((p[0] * 2, p[1] * 5, p[2] * 9), 3, 5)), close=False)
    for x in (-0.10, 0.10):
        beam(g, (x, 0.995, -0.21), (x, 0.995, 0.21), 0.075, 0.070, (1, 0, 0), x * 20, mul(old, 0.8))
    beam(g, (-0.20, 1.066, 0), (0.20, 1.066, 0), 0.085, 0.070, (0, 0, 1), 5, mul(old, 0.86))
    turns = 26
    th = lambda k: k
    prof = [(0.0, 1.62), (0.017, 1.618)]
    for k in range(turns * 2):
        prof.append((0.0215 if k % 2 == 0 else 0.0170, 1.605 - 0.0105 * k))
    prof.append((0.0215, 0.95))
    lathe(g.mat("iron"), prof, 14, lambda th_, k, p: mul(S(0.27, 0.24, 0.22), 0.85 if k % 2 else 1.1), close=False)
    lathe(g, [(0.022, 1.105), (0.075, 1.105), (0.078, 1.112), (0.070, 1.150), (0.050, 1.162), (0.048, 1.205), (0.042, 1.212), (0.022, 1.212)], 24, lambda th_, k, p: iron(p, 3), close=False)
    a = 0.45
    d = np.array([math.cos(a), 0, math.sin(a)])
    P = d * 0.04 + (0, 1.182, 0)
    rod(g.mat("beam"), P, P + d * 0.95 + (0, 0.05, 0), 0.023, 0.019, 10, lambda *q: mul(PEEL, 1.0))
    return build("szolopres", g, 45.0)


PEEL = S(0.52, 0.42, 0.30)
ALL = [preshaz, lugas, aszok, demizson, szolopres]


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    done = []
    for fn in ALL:
        if not ONLY or fn.__name__ in ONLY:
            r = fn()
            done += r if isinstance(r, list) else [r]
    by = {o.name: o for o in done}
    for o in done:
        if o.name == "preshaz":
            bake_ao([o], 0.8, 24, 0.7, 0.25, [by["preshaz_teto"]])
        elif o.name == "preshaz_teto":
            bake_ao([o], 0.75, 10, 0.16, 0.25)
        elif not o.name.endswith("_uveg"):
            bake_ao([o], 0.8, 24, 0.25, 0.2)
    for o in done:
        print("part %-18s %6d tris  %s" % (o.name, tris(o), [m.name for m in o.data.materials]))
    export(OUT, done)
    print("exported", OUT)


if __name__ == "__main__":
    main()
