"""Csigaszedő: the village church, modelled in Blender and exported to one GLB.

  blender -b --factory-startup --python tools/blender/templom.py -- assets/props/templom.glb [part ...]

  templom          the walls, the mouldings, the doors
  templom_teto     the tiles of the nave, the copper of the tower
  templom_uveg     the panes (COLOR.b = 1: leaded glass)
  templom_ora      one dial, facing +z, its middle at the origin (it goes on three sides of the tower)
  templom_mutato_o, templom_mutato_p   the hands, pointing up
  templom_harang   the bell, hung at the origin

The nave runs along x, the tower stands at its -x end with the great door to -x. Metres, y up; materials
are named as in scripts/gear.gd.
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy  # noqa: E402
import numpy as np  # noqa: E402
import shed  # noqa: E402
from epulet import (GREEN_DAMP, LARCH, MOSS, TIN, Plane, Slope, arch, band, circle, corner, courses, downpipe, frame_band, grow, gutter,  # noqa: E402
                    lime, panel_door, plank_door, rect, ridge, run, stone, tiles, under, wall)
from plants import blob  # noqa: E402
from shapes import S, TAU, Geo, bake_ao, board, box, build, export, fbm, lathe, loft, mix, mul, rod, rot, smooth, spline, tris, tube, unit, worn  # noqa: E402

ARGS = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
OUT = ARGS[0] if ARGS else "templom.glb"
ONLY = ARGS[1:]

TX, TW, TH = -6.8, 2.2, 10.45               # the tower's middle, half its width, the foot of its cornice
CLOCK = 9.98                                # how high the clocks are
NX0, NX1, NZ, NP = -4.6, 5.9, 3.7, 5.0      # the nave: its ends, half its width, its walls' height
RIDGE = NP + NZ * 1.0
AR, AP = 2.75, 4.3                          # the apse: its radius and the height of its walls
WHITE = S(0.915, 0.900, 0.850)
OCHRE = S(0.86, 0.735, 0.515)
STONE = S(0.64, 0.60, 0.515)
COPPER = S(0.235, 0.480, 0.425)
GOLD = S(0.95, 0.72, 0.30)


def beam(g, *a, **k):
    shed.beam(g.mat("beam"), *a, **k)


def pane(g, glass, P, o, d, num, bars=(1, 4)):
    """A window of leaded glass in the opening o: a frame of iron and its bars."""
    Q = np.asarray(o, float)
    lo, hi = Q.min(0), Q.max(0)
    inner = grow(o, -0.05)
    c = lambda p, *a: worn(mul(S(0.42, 0.40, 0.36), 0.9 + 0.2 * fbm(p, 6, num)), 0.3)
    s0 = len(g.f)
    loft(g.mat("painted"), [[P(x, y, d - 0.03) for x, y in o], [P(x, y, d + 0.035) for x, y in o], [P(x, y, d + 0.030) for x, y in inner], [P(x, y, d - 0.03) for x, y in inner]],
         lambda p, i, k: c(p))
    mid = P(*(Q.mean(0)), d)
    g.turn(s0, P.n)
    s0 = len(glass.f)
    q = [glass.vert(P(x, y, d), (1.0, (num * 0.137) % 1.0, 1.0, 1.0)) for x, y in inner]
    glass.mat("ablak").face(q, [((x - lo[0]) / (hi[0] - lo[0]), (y - lo[1]) / (hi[1] - lo[1])) for x, y in inner])
    glass.turn(s0, P.n)
    w, h = hi - lo
    for i in range(bars[0]):
        x = lo[0] + w * (i + 1) / (bars[0] + 1)
        tube(g.mat("iron"), [P(x, lo[1], d + 0.012), P(x, hi[1] - (0.0 if i * 2 + 1 == bars[0] else 0.1), d + 0.012)], 0.013, 6, S(0.16, 0.15, 0.14), caps="flat")
    for i in range(1, bars[1] + 1):
        y = lo[1] + h * i / (bars[1] + 1)
        r = w / 2
        half = r if y < hi[1] - r else math.sqrt(max(0.0, r * r - (y - hi[1] + r) ** 2))
        cx = (lo[0] + hi[0]) / 2
        tube(g.mat("iron"), [P(cx - half, y, d + 0.014), P(cx + half, y, d + 0.014)], 0.010, 6, S(0.16, 0.15, 0.14), caps="flat")


def quoins(g, P, x, y0, y1, trim, seed, h=0.40, long=0.62, short=0.40):
    """Blocks up a corner, long and short by turns; x the corner, inwards is -sign(x)."""
    n = int(round((y1 - y0) / h))
    h = (y1 - y0) / n
    for i in range(n):
        w = long if i % 2 else short
        cx = x - math.copysign(w / 2 - 0.004, x)
        box(g.mat("vakolat"), P(cx, y0 + (i + 0.5) * h, 0.006), (w, h - 0.034, 0.064), 0.016, P.M, lambda l, p: trim(p))


def tower(g, glass):
    col = lime(WHITE, 41.0, 0.0, 0.10, 0.8, TH)
    trim = lime(OCHRE, 43.0, 0.0, 0.10, 0.4, TH)
    r = 0.06
    sides = {"w": Plane((TX - TW, 0, 0), (0, 0, 1)), "s": Plane((TX, 0, TW), (1, 0, 0)), "n": Plane((TX, 0, -TW), (-1, 0, 0)), "e": Plane((TX + TW, 0, 0), (0, 0, -1))}
    bell = arch(-0.56, 7.05, 0.56, 8.85, 13)
    slit = arch(-0.34, 4.65, 0.34, 6.05, 11)
    portal = arch(-0.80, 0.34, 0.80, 3.02, 17)
    side = arch(-0.56, 0.20, 0.56, 2.42, 13)
    for k, P in sides.items():
        ops = {"w": [portal, slit, bell], "s": [side, slit, bell], "n": [slit, bell], "e": []}[k]
        y0 = -0.45 if k != "e" else 4.8
        wall(g, P, rect(-TW + r, y0, TW - r, TH + 0.45), ops, col, step=0.42, depth=0.34, seed=41 + ord(k) % 7)
        if k == "e":
            continue
        for o in ops:
            deep = o is portal
            frame_band(g, P, o, 0.17 if deep else 0.105, 0.045 if deep else 0.026, trim, 41, open_foot=o in (portal, side))
        pane(g, glass, P, slit, -0.24, 11 + ord(k), (1, 3))
        # the belfry: its floor, the inner side of its walls
        I = Plane(P(0, 0, -0.34), -P.x)
        inn = lambda p: mul(S(0.44, 0.40, 0.34), 0.8 + 0.25 * fbm(p, 2.0, 5.0))
        wall(g, I, rect(-TW + 0.34, 6.6, TW - 0.34, TH - 0.2), [bell], inn, step=0.7, depth=0.01, r=0.004, seed=50)
        # mouldings: over the ground floor, under the belfry
        for y, big in ((3.98, 1.0), (6.38, 0.8)):
            prof = [(0.0, 0.0), (0.030, 0.015), (0.040, 0.075 * big), (0.085, 0.115 * big), (0.130, 0.140 * big), (0.130, 0.185 * big), (0.085, 0.205 * big), (-0.004, 0.245 * big)]
            band(g, P, -TW - 0.10, TW + 0.10, [(o, y + h) for o, h in prof], trim, 0.4, seed=y)
        for x in (-TW, TW):
            for a, b, sd in ((0.66, 3.96, 1), (4.24, 6.36, 2), (6.60, TH - 0.02, 3)):
                quoins(g, P, x, a, b, trim, sd)
        # the cornice, lifted over the clock
        R = 0.84
        cy = CLOCK - 0.05
        a0 = math.asin((TH - cy) / R)
        path = [(-TW - 0.0, TH), (-R * math.cos(a0) - 0.02, TH)] + [(R * math.cos(t), cy + R * math.sin(t)) for t in np.linspace(math.pi - a0, a0, 21)] + [(R * math.cos(a0) + 0.02, TH), (TW, TH)]
        prof = [(0.0, 0.0), (0.040, 0.01), (0.055, 0.09), (0.120, 0.135), (0.150, 0.150), (0.150, 0.215), (0.225, 0.270), (0.290, 0.300), (0.290, 0.365), (0.10, 0.42), (-0.05, 0.43)]
        run(g, P, path, prof, trim, ends=False)
        # what stands behind the raised part
        s0 = len(g.f)
        top = [(R * math.cos(t), cy + R * math.sin(t) + 0.10) for t in np.linspace(math.pi - a0, a0, 15)]
        fan = [g.mat("vakolat").vert(P(x, y, -0.01), col(P(x, y))) for x, y in [(R * math.cos(a0), TH - 0.1), *top[::-1], (-R * math.cos(a0), TH - 0.1)]]
        g.face(fan, [(x, y) for x, y in [(R * math.cos(a0), TH - 0.1), *top[::-1], (-R * math.cos(a0), TH - 0.1)]])
        g.turn(s0, P.n)
    for sx, sz in ((-1, -1), (-1, 1), (1, -1), (1, 1)):
        c = (TX + sx * TW, 0, sz * TW)
        corner(g, c, (sx, 0, 0), (0, 0, sz), TH + 0.9, r, col, -0.45, seed=sx + sz)
        # the cornice's corners
        prof = [(0.055, 0.09), (0.120, 0.135), (0.150, 0.150), (0.150, 0.215), (0.225, 0.270), (0.290, 0.300), (0.290, 0.365), (0.10, 0.42), (-0.05, 0.43)]
        for (o0, h0), (o1, h1) in zip(prof, prof[1:]):
            for A, B, n_ in (((1, 0), (1, 1), (sx, 0, 0)), ((1, 1), (0, 1), (0, 0, sz))):
                s0 = len(g.f)
                q = [np.array([c[0] + sx * u * o, TH + h, c[2] + sz * v * o]) for (u, v), o, h in ((A, o0, h0), (B, o0, h0), (B, o1, h1), (A, o1, h1))]
                g.mat("vakolat").face([g.vert(p, trim(p)) for p in q], [(0, h0), (o0, h0), (o1, h1), (0, h1)])
                g.turn(s0, np.array(n_, float) * 1.0 + (0, 0.6 if o1 < o0 else -0.6 if o1 > o0 else 0.0, 0))
    for y, n_ in ((6.62, 1), (TH - 0.22, -1)):
        s0 = len(g.f)
        g.mat("wood").face([g.vert((TX + a, y, b), S(0.30, 0.25, 0.20)) for a, b in rect(-TW + 0.33, -TW + 0.33, TW - 0.33, TW - 0.33)], rect(0, 0, 3.7, 3.7))
        g.turn(s0, (0, n_, 0))
    # the frame the bell hangs in
    for z in (-0.62, 0.62):
        beam(g, (TX - 1.8, 8.42, z), (TX + 1.8, 8.42, z), 0.18, 0.16, (0, 1, 0), z, S(0.30, 0.25, 0.20))
    # the great door: two leaves under a fan of glass, three steps up to it
    W = sides["w"]
    for k in (0, 1):
        panel_door(g, None, W.at(-0.80 + 0.80 * k, 0.34), 0.80, 1.90, -0.22, S(0.285, 0.340, 0.260), 61.0 + k, False, 0.10, hand=-k, posts=(k == 0, k == 1))
    box(g.mat("painted"), W(0, 2.27, -0.20), (1.62, 0.085, 0.10), 0.010, W.M, worn(mul(S(0.285, 0.340, 0.260), 0.9), 0.3))
    fan = [(0.76 * math.cos(t), 2.30 + 0.68 * math.sin(t)) for t in np.linspace(0, math.pi, 17)]
    s0 = len(glass.f)
    glass.mat("ablak").face([glass.vert(W(x, y, -0.21), (0.9, 0.41, 0.0, 1.0)) for x, y in fan], [((x + 0.76) / 1.52, (y - 2.3) / 0.68 * 0.45) for x, y in fan])
    glass.turn(s0, W.n)
    for i in range(1, 6):
        t = math.pi * i / 6
        tube(g.mat("painted"), [W(0.10 * math.cos(t), 2.30 + 0.10 * math.sin(t), -0.195), W(0.79 * math.cos(t), 2.30 + 0.71 * math.sin(t), -0.195)], 0.015, 6, mul(S(0.285, 0.340, 0.260), 0.9), caps="flat")
    hub = [W(0.115 * math.cos(t), 2.31 + 0.115 * math.sin(t), -0.188) for t in np.linspace(0, math.pi, 13)]
    tube(g, hub, 0.017, 6, mul(S(0.285, 0.340, 0.260), 0.9), caps="flat")
    for i in range(3):
        w, d, y = 3.0 - 0.52 * i, 1.02 - 0.32 * i, 0.10 + 0.105 * i
        for f in ((1, 1), (0, -1), (2, 1), (2, -1)):
            stone(g, (TX - TW - d / 2 + 0.03, y - 0.10, 0), (d, 0.20 if i else 0.3, w), None, STONE, 4.0 + i, 0.012, 0.10, face=f, moss=0.3)
    # a lantern over it
    a = W(0, 3.42, 0.0)
    tube(g.mat("black"), spline([a, a + (-0.20, 0.13, 0), a + (-0.42, 0.10, 0), a + (-0.46, 0.0, 0)], 14), 0.013, 6, S(0.08, 0.08, 0.08), caps="flat")
    # the side door, planks and long hinges
    P = sides["s"]
    plank_door(g, P.at(-0.56, 0.20), 1.12, 1.66, -0.16, S(0.36, 0.27, 0.19), 7.0, 7, False)
    s0 = len(g.f)
    lun = [(0.56 * math.cos(t), 1.86 + 0.56 * math.sin(t)) for t in np.linspace(0, math.pi, 15)]
    oak = S(0.36, 0.27, 0.19)             # boards fill the round over it, above a moulded crosspiece
    g.mat("beam").face([g.vert(P(x, y, -0.16), mul(oak, 0.55)) for x, y in lun], lun)
    g.turn(s0, P.n)
    for i in range(7):
        x = -0.48 + 0.16 * i
        top = 1.86 + math.sqrt(max(0.0, 0.555 ** 2 - max(abs(x) - 0.0, 0.0) ** 2)) - 0.012
        if top > 1.95:
            board(g.mat("beam"), P(x, 1.87, -0.152), P(x, top, -0.152), 0.150, 0.020, P.x, lambda q, a, p, i=i: mul(oak, 0.80 + 0.06 * (i % 3) + 0.16 * fbm(p, 3, i)), 0.003, 1, 0.001, i)
    beam(g, P(-0.57, 1.875, -0.135), P(0.57, 1.875, -0.135), 0.085, 0.070, P.y, 3, mul(oak, 0.9))
    for i in range(2):
        for q in ((1, 1), (2, 1), (0, 1), (0, -1)):
            stone(g, P(0, 0.02 + 0.09 * i, 0.30 - 0.12 * i), (1.7 - 0.3 * i, 0.20, 0.66 - 0.24 * i), P.M, STONE, 14.0 + i, 0.012, 0.10, face=q, moss=0.3)
    # the lightning's way down
    P = sides["n"]
    tube(g.mat("wire"), [P(1.5, TH + 0.6, 0.31), P(1.5, TH + 0.30, 0.31), P(1.5, TH, 0.09), P(1.5, 6.62, 0.09), P(1.5, 6.5, 0.15), P(1.5, 6.35, 0.09), P(1.5, 4.2, 0.09), P(1.5, 4.1, 0.15), P(1.5, 3.9, 0.09), P(1.5, -0.3, 0.09)], 0.007, 5, S(0.40, 0.42, 0.40), caps="flat")
    print("clocks at y", CLOCK, "x", TX, "on", [(k, P(0, CLOCK, 0.05).round(3).tolist()) for k, P in sides.items() if k != "e"], "bell", (TX, 8.36, 0), "lantern", (a + (-0.46, -0.02, 0)).round(3))


def foot(g, P, a, b, seed, cut=()):
    """Hewn stone round the foot of the walls."""
    for x, y, w, h in courses(a, b, -0.42, 0.60, seed, (0.24, 0.29), (0.40, 0.78)):
        if any(x + w / 2 > c0 and x - w / 2 < c1 for c0, c1 in cut):
            for c0, c1 in cut:
                if x - w / 2 < c0 < x + w / 2:
                    x, w = (x - w / 2 + c0) / 2, c0 - (x - w / 2)
                elif x - w / 2 < c1 < x + w / 2:
                    x, w = (x + w / 2 + c1) / 2, x + w / 2 - c1
                elif c0 <= x <= c1:
                    w = 0
            if w < 0.08:
                continue
        stone(g, P(x, y, 0.012), (w - 0.012, h - 0.012, 0.14), P.M, STONE, x * 3 + y * 7 + seed, 0.035, 0.12, n=1, moss=0.5)
    c = lambda p: mix(mul(STONE, 0.92 + 0.14 * fbm(p, 3, seed)), MOSS, 0.35 * smooth(0.0, 0.5, fbm(p, 2.0, 8.0)))
    cuts = [(a, b)]
    for c0, c1 in cut:
        cuts = [(p, min(q, c0)) for p, q in cuts if p < c0] + [(max(p, c1), q) for p, q in cuts if q > c1]
    for p, q in cuts:
        band(g, P, p, q, [(0.082, 0.585), (0.112, 0.600), (0.112, 0.640), (0.030, 0.690), (-0.004, 0.695)], c, 0.5, mat="ko", seed=seed)


def nave(g, glass, t):
    col = lime(WHITE, 45.0, 0.0, 0.10, 0.8, NP)
    trim = lime(OCHRE, 46.0, 0.0, 0.10, 0.4, NP)
    r = 0.06
    L = NX1 - NX0
    mids = [NX0 + L * (i + 0.5) / 3 for i in range(3)]
    corn = [(0.0, NP - 0.52), (0.028, NP - 0.50), (0.034, NP - 0.40), (0.075, NP - 0.34), (0.120, NP - 0.30), (0.120, NP - 0.24), (0.170, NP - 0.19), (0.170, NP - 0.14), (-0.004, NP - 0.10)]
    for sg in (1, -1):
        P = Plane((0, 0, sg * NZ), (sg, 0, 0))
        xs = [sg * m for m in mids]
        ops = [arch(x - 0.50, 1.78, x + 0.50, 4.10, 15) for x in xs]
        a, b = sorted((sg * NX0, sg * NX1))
        wall(g, P, rect(a, -0.45, b - (r if sg > 0 else 0), NP - 0.1) if sg > 0 else rect(a + r, -0.45, b, NP - 0.1), ops, col, step=0.5, depth=0.40, seed=45 + sg)
        for i, o in enumerate(ops):
            frame_band(g, P, o, 0.12, 0.030, trim, 45 + i)
            pane(g, glass, P, o, -0.27, 21 + i + (sg > 0) * 5, (1, 5))
            box(g.mat("ko"), P((o[0][0] + o[1][0]) / 2, 1.735, 0.02), (1.32, 0.085, 0.20), 0.016, P.M @ rot((1, 0, 0), 0.10), mul(STONE, 0.95))
        band(g, P, a, b, corn, trim, 0.5, seed=45)
        butt = [sg * (NX0 + L / 3), sg * (NX0 + 2 * L / 3), sg * (NX1 - 0.30)]
        foot(g, P, a, b, 71 + sg, [(x - 0.31, x + 0.31) for x in butt])
        for i, x in enumerate(butt):
            buttress(g, t, P, x, col, i + sg * 3)
        gutter(t, (NX0 + 0.10, 4.62, sg * (NZ + 0.435)), (NX1 + 0.18, 4.53, sg * (NZ + 0.435)), (0, 0, sg), 0.075, seed=sg)
        downpipe(t, (NX1 - 0.02, 4.50, sg * (NZ + 0.435)), (NX1 - 0.72, 0.0, sg * (NZ + 0.10)), (-0.0, 0, -sg * 0.33), 0.048, seed=sg)
    ap = RIDGE - 0.16
    for sg in (1, -1):
        P = Plane((NX1 if sg > 0 else NX0, 0, 0), (0, 0, -sg))
        y0 = -0.45
        wall(g, P, [(-NZ + r, y0), (NZ - r, y0), (NZ - r, NP - 0.12), (0, ap), (-NZ + r, NP - 0.12)], [circle(0, NP + 1.9, 0.30, 20)] if sg > 0 else (), col, step=0.6, depth=0.3, seed=47 + sg)
        if sg > 0:
            pane(g, glass, P, circle(0, NP + 1.9, 0.30, 20), -0.2, 33, (1, 1))
            frame_band(g, P, circle(0, NP + 1.9, 0.30, 20), 0.09, 0.028, trim, 47)
        for z in (-1, 1):
            # up the gable
            d = unit(np.array([-z * NZ, NZ]))
            path = [(z * NZ, NP - 0.24), (0.0, RIDGE - 0.24)]
            path = path if z < 0 else path[::-1]
            run(g, P, path, [(0.0, -0.22), (0.030, -0.20), (0.040, -0.06), (0.095, -0.01), (0.095, 0.05), (-0.004, 0.08)], trim, seed=47)
        foot(g, P, -NZ, NZ, 80 + sg)
    for x, sx in ((NX0, -1), (NX1, 1)):
        for sz in (-1, 1):
            corner(g, (x, 0, sz * NZ), (sx, 0, 0), (0, 0, sz), NP + 0.33, r, col, -0.45, seed=sx + sz)
    # its roof
    out = 0.36
    W = NX1 + 0.22 - NX0
    d = np.array([0.0, NZ + out, -(NZ + out)])
    LL = float(np.linalg.norm(d))
    A = Slope((NX0, NP - out, NZ + out), (1, 0, 0), d, W, LL, 0.05)
    B = Slope((NX1 + 0.22, NP - out, -NZ - out), (-1, 0, 0), d * (1, 1, -1), W, LL, 0.05)
    for i, P in enumerate((A, B)):
        far = 0.0 if i == 0 else W
        # where the tower stands in it
        cut = (lambda a, b: a < 0.10 and abs(P(a, b)[2]) < TW) if i == 0 else (lambda a, b: a > W - 0.10 and abs(P(a, b)[2]) < TW)
        tiles(t, P, 91 + i, 0.235, 0.205, moss=0.35 + 0.35 * i, old=0.8, cut=None)
        under(t, P, 0.02, W - 0.02, 0.004)
        under(t, P, 0.03, W - 0.03, -0.022, lambda p: mul(LARCH, 0.45 + 0.2 * fbm((p[0] * 7, p[1], p[2]), 1.5, 3)), "beam", down=True, n=20, m=2)
        for a in ((W + 0.012,) if i == 0 else (-0.012,)):
            pts = [P(a, b, -0.045) for b in np.linspace(-0.08, LL + 0.03, 9)]
            for q0, q1 in zip(pts, pts[1:]):
                board(t.mat("beam"), q0, q1 + unit(q1 - q0) * 0.003, 0.16, 0.026, P.n, lambda q, x, p: mul(S(0.34, 0.30, 0.24), 0.9 + 0.2 * fbm(p, 3, 4)), 0.003, 0, seed=a)
    ridge(t, [A(a, LL, 0.014) for a in np.linspace(0, W, 25)], 0.125, 0.38, seed=9)
    # lead where the roof meets the tower
    for sz in (-1, 1):
        pts = [(TX + TW + 0.01, NP - 0.0 + (NZ - abs(z)) + 0.05, sz * z) for z in (TW, 1.1, 0.0)]
        tube(t.mat("lemez"), pts, 0.05, 6, worn(mul(TIN, 0.7), 0.3), caps="flat")
    # snow guards, a little cross on the far gable
    for i, P in enumerate((A, B)):
        for a in np.arange(0.9, W - 0.4, 1.05):
            tube(t.mat("iron"), [P(a, 0.62, 0.02), P(a, 0.56, 0.17)], 0.008, 5, S(0.20, 0.18, 0.16), caps="flat")
        tube(t.mat("iron"), [P(0.7, 0.57, 0.15), P(W - 0.3, 0.57, 0.15)], 0.011, 6, S(0.20, 0.18, 0.16), caps="flat")
    c = np.array([NX1 + 0.16, RIDGE + 0.04, 0])
    box(g.mat("ko"), c + (0, 0.10, 0), (0.24, 0.26, 0.24), 0.02, None, STONE)
    tube(g.mat("iron"), [c + (0, 0.2, 0), c + (0, 0.95, 0)], 0.022, 8, S(0.12, 0.11, 0.11), caps="flat")
    tube(g.mat("iron"), [c + (0, 0.68, -0.22), c + (0, 0.68, 0.22)], 0.020, 8, S(0.12, 0.11, 0.11), caps="flat")


def buttress(g, t, P, x, col, seed):
    W, D, H = 0.60, 0.44, 3.45
    for q, a, b, w in ((P.at(x - W / 2, 0, D), 0, 0, W), (Plane(P(x + W / 2, 0, D), -P.n), 0, 0, D), (Plane(P(x - W / 2, 0, 0), P.n), 0, 0, D)):
        if w == W:
            wall(g, q, rect(0.03, -0.45, W - 0.03, H), (), col, 0.010, 0.4, seed=seed)
        else:
            wall(g, q, [(0.03, -0.45), (w, -0.45), (w, H + (0.30 if abs(q.n @ P.x) > 0 and q.x @ P.n < 0 else 0.0)), (0.03, H + (0.30 if q.x @ P.n > 0 else 0.0))] if q.x @ P.n < 0 else [(0.0, -0.45), (w - 0.03, -0.45), (w - 0.03, H), (0.0, H + 0.30)], (), col, 0.010, 0.4, seed=seed)
    for s in (-1, 1):
        corner(g, P(x + s * W / 2, 0, D), P.x * s, P.n, H + 0.45, 0.03, col, -0.45, 4, seed=seed)
    d = P.y * 0.36 - P.n * (D + 0.10)
    A = Slope(P(x - W / 2 - 0.06, H - 0.02, D + 0.08), P.x, d, W + 0.12, float(np.linalg.norm(d)), 0.0)
    tiles(t, A, abs(int(seed * 7)) + 5, 0.18, 0.15, moss=0.7, old=0.8)
    under(t, A, 0.0, W + 0.12, -0.004, mat="wood")
    under(t, A, 0.0, W + 0.12, -0.012, mat="wood", down=True)
    foot(g, P.at(x - W / 2, 0, D), -0.02, W + 0.02, 90 + seed)
    foot(g, Plane(P(x + W / 2, 0, D), -P.n), 0.0, D, 95 + seed)
    foot(g, Plane(P(x - W / 2, 0, 0), P.n), 0.0, D, 99 + seed)


def apse(g, glass, t):
    col = lime(WHITE, 48.0, 0.0, 0.10, 0.8, AP)
    trim = lime(OCHRE, 49.0, 0.0, 0.10, 0.4, AP)
    n = 5
    an = [-math.pi / 2 + math.pi * i / n for i in range(n + 1)]
    V = [np.array([NX1 + AR * math.cos(a), 0, AR * math.sin(a)]) for a in an]
    corn = [(0.0, AP - 0.46), (0.028, AP - 0.44), (0.034, AP - 0.34), (0.075, AP - 0.28), (0.115, AP - 0.24), (0.115, AP - 0.18), (0.160, AP - 0.13), (0.160, AP - 0.08), (-0.004, AP - 0.05)]
    top = np.array([NX1 - 0.05, AP + 2.35, 0.0])
    hips = []
    for i in range(n):
        a, b = V[i], V[i + 1]
        P = Plane(b, a - b)
        if P.n @ ((a + b) / 2 - (NX1, 0, 0)) < 0:
            P = Plane(a, b - a)
        w = float(np.linalg.norm(b - a))
        ops = [arch(w / 2 - 0.36, 1.78, w / 2 + 0.36, 3.42, 13)] if i in (1, 3) else [circle(w / 2, 2.75, 0.42, 22)] if i == 2 else []
        wall(g, P, rect(0, -0.45, w, AP - 0.05), ops, col, 0.010, 0.45, 0.36, seed=60 + i)
        for o in ops:
            frame_band(g, P, o, 0.11, 0.028, trim, 60 + i)
            pane(g, glass, P, o, -0.24, 40 + i, (1, 4) if i != 2 else (1, 1))
        run(g, P, [(-0.02, 0), (w + 0.02, 0)], corn, trim, seed=i)
        foot(g, P, 0.0, w, 100 + i)
        for x in (0.0, w):
            box(g.mat("vakolat"), P(x + (0.13 if x == 0 else -0.13), 2.28, 0.0), (0.26, 3.1, 0.05), 0.012, P.M, lambda l, p: trim(p))
        # its slope of the roof
        o = 0.30
        k = (AR + o / math.cos(math.pi / (2 * n))) / AR
        a2, b2 = [np.array([NX1 + (q[0] - NX1) * k, AP - 0.10, q[2] * k]) for q in ((P.o), (P.o + P.x * w))]
        mid = (a2 + b2) / 2
        up = top - mid
        L = float(np.linalg.norm(up))
        W = float(np.linalg.norm(b2 - a2))
        Q = Slope(a2, b2 - a2, up, W, L, 0.0)
        tiles(t, Q, 120 + i, 0.21, 0.185, moss=0.5, old=0.8, cut=lambda a_, b_, W=W, L=L: abs(a_ - W / 2) > W / 2 * (1 - b_ / L) + 0.05)
        s0 = len(t.f)
        t.mat("wood").face([t.vert(Q(*q, 0.0), S(0.12, 0.10, 0.08)) for q in ((0, 0), (W, 0), (W / 2, L))], [(0, 0), (W, 0), (W / 2, L)])
        t.turn(s0, Q.n)
        s0 = len(t.f)
        t.mat("beam").face([t.vert(Q(*q, -0.02), mul(LARCH, 0.5)) for q in ((0, 0), (W, 0), (W / 2, L))], [(0, 0), (W, 0), (W / 2, L)])
        t.turn(s0, -Q.n)
        hips.append((a2, top))
        gutter(t, a2 + (0, -0.03, 0), b2 + (0, -0.035, 0), P.n, 0.06, seed=i)
        last = b2
    for a, b in hips[1:]:
        ridge(t, [a + (b - a) * q + (0, 0.05, 0) for q in np.linspace(0.0, 0.985, 8)], 0.095, 0.32, seed=int(abs(a[2] * 10)))


def dome(t):
    """Copper gone green: a skirt over the cornice, the great onion, a lantern, a little onion, the cross."""
    y = TH + 0.40
    prof = [(2.56, y - 0.07), (2.58, y), (2.50, y + 0.05), (2.22, y + 0.26), (2.02, y + 0.50), (1.90, y + 0.74), (1.86, y + 0.92),
            (1.92, y + 1.10), (1.97, y + 1.32), (1.94, y + 1.55), (1.80, y + 1.82), (1.55, y + 2.10), (1.24, y + 2.34), (0.96, y + 2.55), (0.76, y + 2.76), (0.68, y + 2.92),
            (0.78, y + 2.97), (0.80, y + 3.02), (0.64, y + 3.07)]
    SQ, OC = [0, 5], [4, 7]

    def shape(th, k, q):
        sq = 1.0 / max(abs(math.cos(th)), abs(math.sin(th)))
        o = (th % (math.pi / 4)) - math.pi / 8
        oc = math.cos(math.pi / 8) / math.cos(o) * 1.03
        f = smooth(0.0, 0.62, q)
        return (sq * 0.985) * (1 - f) + oc * f

    def green(t_, k, p):
        s = fbm((math.cos(t_) * 3.2, p[1] * 0.35, math.sin(t_) * 3.2), 2.2, 4.0)
        c = mix(COPPER, S(0.36, 0.60, 0.53), 0.5 + 0.8 * s)
        c = mix(c, S(0.17, 0.25, 0.21), 0.55 * smooth(0.10, 0.55, fbm((math.cos(t_) * 5, p[1] * 0.22, math.sin(t_) * 5), 2.0, 9.0)))
        return mul(c, 0.94 + 0.10 * fbm(p, 2.0, 2.0))
    # rmod works on the radius: the wall's half width stands for the apothem
    fine = []
    for (r0, y0), (r1, y1) in zip(prof, prof[1:]):
        m = max(1, int(math.dist((r0, y0), (r1, y1)) / 0.16))
        fine += [(r0 + (r1 - r0) * i / m, y0 + (y1 - y0) * i / m) for i in range(m)]
    fine.append(prof[-1])
    seg = 64
    at = (TX, 0, 0)
    lathe(t.mat("lemez"), fine, seg, green, at, None, rmod=lambda th, k: fine[k][0] * (shape(th, k, (fine[k][1] - y) / 1.0) - 1.0), uv=lambda th, k: (fine[k][1], th * 1.6), close=False)
    # standing seams
    for i in range(24):
        th = TAU * (i + 0.0) / 24
        if i % 3 == 0:
            th = TAU * i / 24
        pts = []
        for k in range(1, len(fine), 2):
            r_, y_ = fine[k]
            q = r_ * shape(th, k, (y_ - y) / 1.0) + 0.010
            pts.append((TX + math.cos(th) * q, y_ + 0.004, math.sin(th) * q))
        tube(t.mat("lemez"), pts, 0.013, 5, lambda a, b, p: mul(COPPER, 0.86 + 0.2 * fbm(p, 3)), caps="flat")
    for j, yy in enumerate((y + 0.74, y + 1.55, y + 2.34)):
        k = min(range(len(fine)), key=lambda i: abs(fine[i][1] - yy))
        r_, y_ = fine[k]
        tube(t.mat("lemez"), [(TX + math.cos(th) * (r_ * shape(th, k, (y_ - y) / 1.0) + 0.004), y_, math.sin(th) * (r_ * shape(th, k, (y_ - y) / 1.0) + 0.004)) for th in np.linspace(0, TAU, 64, endpoint=False)], 0.008, 5, mul(COPPER, 0.85), closed=True)
    # the lantern: eight posts round a dark room
    y2 = y + 3.05
    lathe(t.mat("black"), [(0.40, y2), (0.40, y2 + 0.80)], 8, S(0.02, 0.022, 0.022), at, close=False)
    for i in range(8):
        a = TAU * (i + 0.5) / 8
        beam(t, (TX + math.cos(a) * 0.52, y2 - 0.02, math.sin(a) * 0.52), (TX + math.cos(a) * 0.52, y2 + 0.80, math.sin(a) * 0.52), 0.085, 0.085, (math.cos(a), 0, math.sin(a)), i, S(0.70, 0.66, 0.56), n=1, warp=0.0)
        a2 = TAU * i / 8
        for q in range(5):
            board(t.mat("beam"), (TX + math.cos(a2) * 0.485 - math.sin(a2) * 0.17, y2 + 0.10 + q * 0.145, math.sin(a2) * 0.485 + math.cos(a2) * 0.17), (TX + math.cos(a2) * 0.485 + math.sin(a2) * 0.17, y2 + 0.10 + q * 0.145, math.sin(a2) * 0.485 - math.cos(a2) * 0.17),
                  0.11, 0.012, unit((math.cos(a2) * 0.8, 0.9, math.sin(a2) * 0.8)), S(0.46, 0.42, 0.34), 0.003, 0)
    y3 = y2 + 0.80
    small = [(0.50, y3 - 0.03), (0.76, y3 - 0.02), (0.77, y3 + 0.03), (0.62, y3 + 0.12), (0.55, y3 + 0.24), (0.62, y3 + 0.40), (0.63, y3 + 0.52), (0.54, y3 + 0.70), (0.36, y3 + 0.90), (0.20, y3 + 1.07), (0.10, y3 + 1.26), (0.055, y3 + 1.55), (0.045, y3 + 1.95), (0.0, y3 + 1.96)]
    lathe(t.mat("lemez"), small, 32, green, at, None, rmod=lambda th, k: small[k][0] * ((math.cos(math.pi / 8) / math.cos((th % (math.pi / 4)) - math.pi / 8) * 1.03) - 1.0) if small[k][0] > 0.2 else 0.0, close=False)
    for i in range(8):
        a = TAU * (i + 0.0) / 8
        tube(t.mat("lemez"), [(TX + math.cos(a) * (r_ * 1.03 + 0.008), y_, math.sin(a) * (r_ * 1.03 + 0.008)) for r_, y_ in small[2:10]], 0.010, 5, mul(COPPER, 0.86), caps="flat")
    # the ball, the cross, all of it gilded once
    y4 = y3 + 1.95
    blob(t.mat("arany"), (TX, y4 + 0.10, 0), (0.17, 0.17, 0.17), GOLD, None, 20, 14, 0.0)
    for y_, r_ in ((y4 - 0.04, 0.085), (y4 + 0.27, 0.065)):
        lathe(t, [(0.0, y_ - 0.02), (r_, y_ - 0.02), (r_, y_ + 0.02), (0.0, y_ + 0.02)], 16, GOLD, at)
    for a, b, w in (((0, 0.25, 0), (0, 1.50, 0), 0.052), ((0, 1.02, -0.36), (0, 1.02, 0.36), 0.052), ((0, 1.30, -0.20), (0, 1.30, 0.20), 0.044)):
        a, b = np.array(a) + (TX, y4, 0), np.array(b) + (TX, y4, 0)
        box(t, (a + b) / 2, (0.030, abs(b[1] - a[1]) + w if a[1] != b[1] else w, abs(b[2] - a[2]) + w if a[2] != b[2] else w), 0.010, None, GOLD)
        for q in (a, b):
            blob(t, q, (0.030, 0.042, 0.042), GOLD, None, 10, 8, 0.0)
    print("top of the cross", round(y4 + 1.55, 2), "bulb of the lantern", round(y2 + 0.4, 2))


STROKES = {"I": [((0, 0), (0, 1))], "V": [((-0.36, 1), (0, 0)), ((0.36, 1), (0, 0))], "X": [((-0.36, 0), (0.36, 1)), ((0.36, 0), (-0.36, 1))]}
WIDE = {"I": 0.34, "V": 0.86, "X": 0.86}


def ora():
    g = Geo()
    R = 0.60
    ink = S(0.055, 0.050, 0.055)
    face = lambda t, k, p: mix(mul(S(0.90, 0.875, 0.79), 0.93 + 0.10 * fbm(p, 3, 2)), S(0.52, 0.40, 0.26), 0.35 * smooth(0.25, 0.55, fbm((p[0], p[2] * 0.5, 1), 4, 3)))
    M = rot((1, 0, 0), math.pi / 2)
    lathe(g.mat("painted_steel"), [(R, 0.0), (R, 0.018), (R * 0.97, 0.022), (R * 0.40, 0.026), (0.0, 0.027)], 48, face, (0, 0, 0), M, close=False)
    lathe(g.mat("arany"), [(R - 0.012, 0.018), (R - 0.004, 0.044), (R + 0.022, 0.052), (R + 0.046, 0.040), (R + 0.052, 0.0)], 48, GOLD, (0, 0, 0), M, close=False)
    for r_, w in ((R * 0.915, 0.006), (R * 0.645, 0.006)):
        lathe(g.mat("painted_steel"), [(r_ - w, 0.0245), (r_ - w, 0.0262), (r_ + w, 0.0262), (r_ + w, 0.0245)], 48, ink, (0, 0, 0), M, close=False)
    for i in range(60):
        a = TAU * i / 60
        d = np.array([math.sin(a), math.cos(a), 0])
        w = 0.020 if i % 5 == 0 else 0.008
        box(g.mat("painted_steel"), d * R * 0.885 + (0, 0, 0.0235), (w, 0.030, 0.006), 0.001, rot((0, 0, 1), -a), ink)
    for h, num in enumerate(("XII", "I", "II", "III", "IIII", "V", "VI", "VII", "VIII", "IX", "X", "XI")):
        a = TAU * h / 12
        d = np.array([math.sin(a), math.cos(a), 0])
        e = np.array([math.cos(a), -math.sin(a), 0])
        H, k = 0.115, 0.115
        W = sum(WIDE[c] for c in num) * k
        x = -W / 2
        for c in num:
            x += WIDE[c] * k / 2
            for j, (p, q) in enumerate(STROKES[c]):
                p0 = d * (R * 0.78 + (p[1] - 0.5) * H) + e * (x + p[0] * k) + (0, 0, 0.0250)
                p1 = d * (R * 0.78 + (q[1] - 0.5) * H) + e * (x + q[0] * k) + (0, 0, 0.0250)
                m = unit(p1 - p0)
                M_ = np.stack([np.cross(m, (0, 0, 1)), m, np.array([0, 0, 1.0])], axis=1)
                box(g, (p0 + p1) / 2, ((0.020 if (c == "I" or j == (0 if c == "V" else 1)) else 0.009), np.linalg.norm(p1 - p0) + 0.006, 0.006), 0.001, M_, ink)
            x += WIDE[c] * k / 2
    out = [build("templom_ora", g, 40.0)]
    for name, L, w, z in (("templom_mutato_o", 0.315, 0.036, 0.040), ("templom_mutato_p", 0.480, 0.024, 0.052)):
        g = Geo()
        P = [(-w * 0.55, -0.11), (w * 0.55, -0.11), (w * 0.45, 0.0), (w * 0.50, L * 0.55), (w * 1.55, L * 0.68), (w * 0.9, L * 0.80), (0.0, L), (-w * 0.9, L * 0.80), (-w * 1.55, L * 0.68), (-w * 0.50, L * 0.55), (-w * 0.45, 0.0)]
        for s in (1, -1):
            s0 = len(g.f)
            c = g.mat("black").vert((0, L * 0.4, z + s * 0.004), ink)
            ids = [g.vert((x, y, z + s * 0.004), ink) for x, y in P]
            for i in range(len(P)):
                g.face((c, ids[i], ids[(i + 1) % len(P)]))
            g.turn(s0, (0, 0, s))
        lathe(g.mat("arany"), [(0.0, z + 0.012), (0.022, z + 0.010), (0.030, z - 0.004)], 14, GOLD, (0, 0, 0), M, close=False)
        out.append(build(name, g, 30.0))
    return out


def harang():
    g = Geo()
    bronze = lambda t, k, p: mix(mul(S(0.46, 0.33, 0.17), 0.85 + 0.25 * fbm(p, 4)), S(0.24, 0.40, 0.33), 0.45 * smooth(-0.1, 0.5, fbm(p, 2.4, 3)))
    prof = [(0.0, -0.10), (0.16, -0.10), (0.22, -0.13), (0.25, -0.20), (0.27, -0.36), (0.32, -0.54), (0.40, -0.68), (0.475, -0.78), (0.485, -0.82), (0.455, -0.825), (0.38, -0.72), (0.29, -0.54), (0.23, -0.22), (0.0, -0.16)]
    lathe(g.mat("arany"), prof, 36, bronze, close=False)
    for y, r_ in ((-0.215, 0.262), (-0.62, 0.372), (-0.655, 0.392)):
        lathe(g, [(r_ - 0.012, y - 0.010), (r_ + 0.008, y - 0.006), (r_ + 0.008, y + 0.006), (r_ - 0.012, y + 0.010)], 36, bronze, close=False)
    for i in range(6):
        a = TAU * i / 6
        tube(g, spline([(0.10 * math.cos(a), -0.11, 0.10 * math.sin(a)), (0.13 * math.cos(a), -0.03, 0.13 * math.sin(a)), (0.03 * math.cos(a), 0.03, 0.03 * math.sin(a))], 8), 0.022, 7, bronze(0, 0, (a, 0, 0)), caps="flat")
    beam(g, (0, 0.10, -0.66), (0, 0.10, 0.66), 0.20, 0.17, (0, 1, 0), 3, S(0.30, 0.24, 0.18))
    for z in (-0.10, 0.10):
        tube(g.mat("iron"), [(-0.105, 0.0, z), (-0.105, 0.215, z), (0.105, 0.215, z), (0.105, 0.0, z)], 0.014, 6, S(0.18, 0.15, 0.13), caps="flat")
    rod(g.mat("iron"), (0, -0.12, 0), (0, -0.74, 0), 0.016, None, 8, S(0.18, 0.15, 0.13))
    blob(g, (0, -0.76, 0), (0.060, 0.080, 0.060), S(0.18, 0.15, 0.13), None, 12, 8, 0.0)
    return [build("templom_harang", g, 40.0)]


def templom():
    g, glass, t = Geo(), Geo(), Geo()
    tower(g, glass)
    for k, P, a, b, cut in (("w", Plane((TX - TW, 0, 0), (0, 0, 1)), -TW, TW, [(-1.02, 1.02)]), ("s", Plane((TX, 0, TW), (1, 0, 0)), -TW, TW, [(-0.78, 0.78)]), ("n", Plane((TX, 0, -TW), (-1, 0, 0)), -TW, TW, [])):
        foot(g, P, a - 0.05, b + 0.05, 60 + ord(k), cut)
    nave(g, glass, t)
    apse(g, glass, t)
    dome(t)
    return [build("templom", g, 46.0), build("templom_teto", t, 40.0), build("templom_uveg", glass, 30.0, recalc=False)]


ALL = [templom, ora, harang]


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    done = []
    for fn in ALL:
        if not ONLY or fn.__name__ in ONLY:
            done += fn()
    names = {o.name: o for o in done}
    if "templom" in names:
        bake_ao([names["templom"]], 0.8, 20, 0.8, 0.25, others=[names["templom_teto"]])
        bake_ao([names["templom_teto"]], 0.7, 12, 0.6, 0.3, others=[names["templom"]])
    if "templom_harang" in names:
        bake_ao([names["templom_harang"]], 0.7, 20, 0.3, 0.25)
    for o in done:
        print("part %-18s %6d tris  %s" % (o.name, tris(o), [m.name for m in o.data.materials]))
    export(OUT, done)
    print("exported", OUT)


if __name__ == "__main__":
    main()
