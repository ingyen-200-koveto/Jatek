"""The bicycle: a low, comfortable one with a frame one steps through, wide bars, a sprung saddle and a wicker basket
in front, made to the measure of these short-legged people.

  blender -b --python bicikli.py -- OUT.glb [name …]

It faces -z; the origin is on the ground under the saddle. Whatever turns has its origin where it turns:

  bicikli          saddle, rack, chain case, the strings that keep a skirt out of the wheel
  bicikli_szin     what is painted of the frame (white: the game gives each its colour)
  bicikli_festes   the little snail on the chain case
  bicikli_kormany, bicikli_kormany_szin    all that turns with the bars (origin: HEAD, about the line AXIS)
  bicikli_lampa    the glass of its lamp, with the bars
  bicikli_kerek    a wheel, turning round x
  bicikli_hajto    the cranks, turning round x: the right one up, the left one down
  bicikli_pedal    the right pedal (the left one is the same, turned round)
  bicikli_tamasz   the stand, let down; it folds up backwards round x

scripts/bike.gd has the same measures.
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
ARGS = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else ["bicikli.glb"]
OUT, ONLY = ARGS[0], ARGS[1:]
import bpy  # noqa: E402
import numpy as np  # noqa: E402
sys.argv = sys.argv[:1]
from gear import BARK, CANE, braid, muddy, wicker  # noqa: E402
from shapes import S, TAU, Geo, bake_ao, box, build, export, fbm, lathe, loft, mix, mul, rod, rot, screw, smooth, spline, tris, tube, turned, unit, worn  # noqa: E402

R = 0.175                                 # a wheel
REAR, FRONT = 0.245, -0.585               # where they stand
BB = np.array([0.0, 0.150, -0.105])       # the cranks' axle
CRANK = 0.056
HEAD = np.array([0.0, 0.425, -0.468])     # the lower end of the head tube
TOP = np.array([0.0, 0.545, -0.420])
AXIS = unit(TOP - HEAD)
SADDLE = 0.367
PEDAL_X = 0.125
FEND = 0.198

WHITE = S(0.93, 0.92, 0.89)
CHROME = S(0.74, 0.74, 0.73)
CREAM = S(0.90, 0.84, 0.70)
BLACK = S(0.075, 0.072, 0.07)
HIDE = S(0.46, 0.255, 0.125)


def where(q):
    """The point among what a colour function is called with (loft names it first, all others last)."""
    return q[0] if hasattr(q[0], "__len__") else q[-1]


def lacquer(seed, base=WHITE, amount=0.45):
    """Paint that has seen a few summers: rubbed where hands and boots go, muddy lower down."""
    def f(*q):
        p = where(q)
        w = amount * smooth(0.25, 0.75, fbm(p, 26, seed)) + 0.10 * fbm(p, 70, seed + 3)
        return worn(mul(base, 1.0 + 0.05 * fbm(p, 9, seed)), max(0.0, w))
    return f


def chrome(seed):
    def f(*q):
        p = where(q)
        return mix(CHROME, S(0.40, 0.27, 0.17), 0.55 * smooth(0.35, 0.8, fbm(p, 42, seed)))
    return f


def arc(c, r, a0, a1, n):
    """Points of an arc round (y, z) c: 0 is towards the back, a quarter turn up."""
    return [(0.0, c[0] + math.sin(a) * r, c[1] + math.cos(a) * r) for a in np.linspace(a0, a1, n)]


def fender(g, c, a0, a1, n, col, w=0.0275):
    """A mudguard: a bent strip, rounded across, its edges turned in, its end a tongue."""
    loops = []
    for i, a in enumerate(np.linspace(a0, a1, n)):
        out = np.array([0.0, math.sin(a), math.cos(a)])
        k = min(1.0, 0.35 + 0.65 * math.sin(math.pi * min(0.5, (i + 0.4) / 5.0)), 0.35 + 0.65 * math.sin(math.pi * min(0.5, (n - 1 - i + 0.4) / 5.0)))
        ww = w * k
        sec = []
        for t in np.linspace(-1, 1, 9):
            sec.append((t * ww, FEND - 0.0105 * abs(t) ** 2.4 * (0.4 + 0.6 * k)))
        for t in np.linspace(1, -1, 9):
            sec.append((t * (ww - 0.0016), FEND - 0.0022 - 0.0105 * abs(t) ** 2.4 * (0.4 + 0.6 * k)))
        loops.append([np.array([x, 0, 0]) + np.array([0.0, c[0], c[1]]) + out * r for x, r in sec])
    loft(g, loops, col, True, (True, True))


def vaz():
    out = []
    # ---- the painted frame
    g = Geo().mat("painted_steel")
    paint = lacquer(1.0)
    turned(g, HEAD - AXIS * 0.004, TOP + AXIS * 0.004, [(0, 0.0165), (0.04, 0.0192), (0.10, 0.0192), (0.14, 0.0172), (0.86, 0.0172), (0.90, 0.0192), (0.96, 0.0192), (1, 0.0165)], 18, paint)
    main = spline([(0, 0.440, -0.460), (0, 0.392, -0.420), (0, 0.305, -0.338), (0, 0.222, -0.240), (0, 0.170, -0.160), (0, 0.151, -0.105)], 26)
    tube(g, main, 0.0148, 14, paint)
    upper = spline([(0, 0.520, -0.429), (0, 0.458, -0.394), (0, 0.350, -0.316), (0, 0.262, -0.222), (0, 0.214, -0.140), (0, 0.204, -0.076)], 24)
    tube(g, upper, 0.0100, 12, paint)
    lathe(g, [(0.0, -0.026), (0.0185, -0.026), (0.0205, -0.022), (0.0205, 0.022), (0.0185, 0.026), (0.0, 0.026)], 18, paint, BB, rot((0, 0, 1), math.pi / 2), close=False)
    rod(g, BB, (0, 0.318, -0.021), 0.0125, 0.0128, 14, paint)
    lathe(g, [(0.0128, -0.012), (0.0155, -0.012), (0.0158, 0.0), (0.0145, 0.004), (0.0128, 0.004)], 16, paint, (0, 0.316, -0.022), rot((1, 0, 0), math.atan2(0.084, 0.168)), close=False)
    for s in (-1, 1):
        tube(g, spline([(s * 0.012, 0.150, -0.092), (s * 0.034, 0.153, -0.040), (s * 0.041, 0.163, 0.080), (s * 0.046, 0.175, 0.243)], 14), np.linspace(0.0082, 0.0060, 14), 9, paint)
        tube(g, spline([(s * 0.010, 0.302, -0.030), (s * 0.032, 0.286, 0.014), (s * 0.040, 0.245, 0.100), (s * 0.046, 0.177, 0.243)], 14), np.linspace(0.0066, 0.0056, 14), 9, paint)
        box(g, (s * 0.0465, 0.176, 0.246), (0.0050, 0.030, 0.040), 0.002, None, paint)
    fender(g, (R, REAR), math.radians(-20), math.radians(192), 40, paint)
    out.append(build("bicikli_szin", g, 50.0))

    # ---- all the rest that stands still
    g = Geo()
    for a in (22.0, 75.0):                # the stays of the mudguard
        q = np.array([0.0, R + math.sin(math.radians(a)) * (FEND - 0.012), REAR + math.cos(math.radians(a)) * (FEND - 0.012)])
        for s in (-1, 1):
            tube(g.mat("steel"), [(s * 0.0485, 0.176, 0.247), q + np.array([s * 0.0285, 0, 0]), q + np.array([s * 0.024, 0.006, 0.004])], 0.0021, 5, chrome(2))
    rod(g.mat("steel"), (0, 0.300, -0.030), (0, 0.345, -0.0075), 0.0098, None, 14, chrome(4))
    # the saddle: a broad, soft one on springs
    zs = [-0.118, -0.110, -0.092, -0.066, -0.036, -0.004, 0.026, 0.052, 0.074, 0.088, 0.094]
    ws = [0.006, 0.0150, 0.0205, 0.0245, 0.034, 0.053, 0.0715, 0.0830, 0.0835, 0.0700, 0.0480]
    ys = [-0.010, -0.0035, 0.000, 0.001, 0.000, 0.000, 0.002, 0.005, 0.0065, 0.002, -0.006]
    loops = []
    for z, w, y in zip(zs, ws, ys):
        dip = 0.0040 * smooth(-0.02, 0.05, z)
        drop = 0.030 if z > -0.09 else 0.018
        top = [(w * u, SADDLE + y - dip * (1 - abs(u)) ** 2 - drop * abs(u) ** 3.4) for u in np.linspace(-1, 1, 15)]
        low = [(w * 0.90 * u, SADDLE + y - 0.012 - (drop - 0.006) * abs(u) ** 3.4) for u in np.linspace(1, -1, 15)]
        loops.append([(x, q, z) for x, q in top + low])

    def leather(p, i, k):
        c = mul(HIDE, 1.0 + 0.16 * fbm(p, 14, 3))
        edge = smooth(0.018, 0.028, SADDLE - p[1])
        shine = smooth(0.35, 0.95, fbm(p, 20, 8))
        return worn(mix(c, S(0.23, 0.12, 0.06), 0.55 * edge), 0.35 * shine)
    loft(g.mat("leather"), loops, leather, True, (True, True))
    for x, z in ((-0.045, 0.074), (0.045, 0.074), (-0.066, 0.052), (0.066, 0.052), (0.0, 0.083), (0.0, -0.104)):      # its copper rivets
        i = int(np.argmin([abs(q - z) for q in zs]))
        u = abs(x) / ws[i]
        dip = 0.0040 * smooth(-0.02, 0.05, zs[i])
        screw(g.mat("steel"), (x, SADDLE + ys[i] - dip * (1 - u) ** 2 - 0.030 * u ** 3.4 + 0.0002, z), (x * 2.2, 1, 0), 0.0042, S(0.70, 0.45, 0.28))
    for s in (-1, 1):                     # coils under it, and the wire it hangs on
        n = 46
        tube(g.mat("steel"), [(s * 0.050 + 0.0135 * math.cos(TAU * 4.2 * i / n), 0.313 + 0.034 * i / n, 0.050 + 0.0135 * math.sin(TAU * 4.2 * i / n)) for i in range(n + 1)], 0.0030, 5, chrome(6))
        tube(g, spline([(s * 0.006, 0.350, -0.098), (s * 0.010, 0.343, -0.070), (s * 0.016, 0.332, -0.012), (s * 0.034, 0.318, 0.028), (s * 0.050, 0.312, 0.050)], 14), 0.0034, 6, chrome(7))
    tube(g, spline([(-0.066, 0.312, 0.050), (-0.030, 0.309, 0.060), (0.030, 0.309, 0.060), (0.066, 0.312, 0.050)], 12), 0.0042, 6, chrome(8))
    box(g.mat("painted_steel"), (0, 0.334, -0.012), (0.046, 0.017, 0.024), 0.004, None, BLACK)
    screw(g, (0.023, 0.334, -0.012), (1, 0, 0), 0.0060, CHROME)
    # the rack over the back wheel, with its sprung clip
    y = R + FEND + 0.012
    for s in (-1, 1):
        tube(g.mat("painted_steel"), spline([(s * 0.018, 0.300, 0.004), (s * 0.034, 0.345, 0.050), (s * 0.050, y - 0.004, 0.100), (s * 0.054, y, 0.150), (s * 0.054, y, 0.300), (s * 0.052, y, 0.405), (s * 0.030, y, 0.436), (0, y, 0.440)], 30), 0.0046, 8, BLACK)
        for z in (0.30,):
            tube(g, [(s * 0.054, y - 0.002, z), (s * 0.053, 0.27, 0.275), (s * 0.050, 0.180, 0.2475)], 0.0040, 6, BLACK)
        screw(g.mat("steel"), (s * 0.0505, 0.176, 0.246), (s, 0, 0), 0.0092, CHROME)
    for z in (0.125, 0.190, 0.255, 0.320, 0.385):
        tube(g.mat("painted_steel"), [(-0.053, y, z), (0.053, y, z)], 0.0036, 6, BLACK)
    for x in (-0.018, 0.018):
        tube(g, [(x, y, 0.125), (x, y, 0.438)], 0.0034, 6, BLACK)
    tube(g.mat("steel"), spline([(-0.016, y + 0.005, 0.135), (-0.022, y + 0.013, 0.200), (-0.026, y + 0.008, 0.330), (-0.018, y + 0.012, 0.372), (0.018, y + 0.012, 0.372), (0.026, y + 0.008, 0.330), (0.022, y + 0.013, 0.200), (0.016, y + 0.005, 0.135)], 44), 0.0030, 6, chrome(9))
    for x in (-0.016, 0.016):
        tube(g, [(x + 0.0050 * math.cos(a), y + 0.006 + 0.0065 * math.sin(a), 0.132 + 0.0060 * math.cos(a)) for a in np.linspace(0, TAU * 2, 17)], 0.0017, 4, CHROME)
    # the lamp's red brother at the back
    q = np.array([0.0, R + math.sin(math.radians(26)) * FEND, REAR + math.cos(math.radians(26)) * FEND])
    n = np.array([0.0, 0.10, 1.0])
    turned(g.mat("painted_steel"), q - unit(n) * 0.004, q + unit(n) * 0.012, [(0, 0.013), (0.5, 0.018), (1, 0.0195)], 18, BLACK)
    turned(g.mat("reflector"), q + unit(n) * 0.0105, q + unit(n) * 0.0165, [(0, 0.0175), (0.6, 0.0165), (1, 0.011)], 18, S(0.75, 0.06, 0.04))
    # the chain runs in a case
    za, zb = BB[2], REAR
    ya, yb = BB[1], R
    ra, rb = 0.0520, 0.0300
    base = math.atan2(yb - ya, zb - za)
    off = math.acos((ra - rb) / math.hypot(zb - za, yb - ya))

    def hull(d):
        o = []
        for a in np.linspace(base + off, base + TAU - off, 26):
            o.append((za + math.cos(a) * (ra - d), ya + math.sin(a) * (ra - d)))
        for a in np.linspace(base - off, base + off, 14):
            o.append((zb + math.cos(a) * (rb - d), yb + math.sin(a) * (rb - d)))
        return o
    case = lacquer(12.0, CREAM, 0.55)
    rows = [[(x, q[1], q[0]) for q in hull(d)] for x, d in ((0.0230, 0.004), (0.0245, 0.0), (0.0350, 0.0), (0.0385, 0.0018), (0.0398, 0.0050), (0.0398, 0.0100), (0.0388, 0.0112), (0.0388, 0.0140), (0.0398, 0.0152))]
    loft(g.mat("painted_steel"), rows, lambda p, i, k: case(p) if i not in (6, 7) else worn(S(0.60, 0.13, 0.10), 0.2), True, (True, True))
    # strings from the mudguard down to the hub: no skirt has ever got into these spokes
    for s in (-1, 1):
        for i in range(17):
            a = math.radians(46 + 118 * i / 16)
            b = math.radians(20 + 170 * i / 16)
            p0 = np.array([s * 0.0268, R + math.sin(a) * (FEND - 0.0105), REAR + math.cos(a) * (FEND - 0.0105)])
            p1 = np.array([s * 0.0415, R + math.sin(b) * 0.021, REAR + math.cos(b) * 0.021])
            tube(g.mat("painted_steel"), [p0, (p0 + p1) / 2 + np.array([s * 0.004, 0, 0]), p1], 0.0012, 3, mul(S(0.88, 0.84, 0.74), 0.9 + 0.15 * (i % 2)), caps=None)
        lathe(g.mat("leather"), [(0.013, 0.0), (0.0235, 0.0), (0.0235, 0.003), (0.013, 0.003)], 18, S(0.33, 0.18, 0.09), (s * 0.0405, R, REAR), rot((0, 0, 1), -s * math.pi / 2), close=True)
    out.append(build("bicikli", g, 45.0))

    # ---- the snail on the chain case, in a hurry
    d = Geo().mat("festes")
    u0, u1, v0, v1 = 258 / 900, 628 / 900, 1 - 246 / 450, 1 - 78 / 450
    w = 0.140
    h = w * ((v1 - v0) * 450) / ((u1 - u0) * 900)
    c = np.array([0.0402, 0.1615, 0.060])
    n = 6
    ids = [[d.vert(c + np.array([0, -math.sin(base) * (i / n - 0.5) * -w * 0 + (j - 0.5) * h, -(i / n - 0.5) * w])) for j in (0, 1)] for i in range(n + 1)]
    for i in range(n):
        d.face((ids[i][0], ids[i + 1][0], ids[i + 1][1], ids[i][1]), [(u0 + (u1 - u0) * i / n, v0), (u0 + (u1 - u0) * (i + 1) / n, v0), (u0 + (u1 - u0) * (i + 1) / n, v1), (u0 + (u1 - u0) * i / n, v1)])
    out.append(build("bicikli_festes", d, weighted=False, recalc=False))
    return out


CZ = -0.580                               # the basket's middle
Y0, Y1 = 0.394, 0.584                     # its floor and its rim


def kosar_ring(t, y):
    k = min(1.0, max(0.0, (y - Y0) / (Y1 - Y0)))
    a, b = 0.148 + 0.046 * k ** 0.8, 0.106 + 0.034 * k ** 0.8
    c, s = math.cos(t), math.sin(t)
    return math.copysign(abs(c) ** 0.66, c) * a, math.copysign(abs(s) ** 0.66, s) * b


def kormany():
    out = []
    # ---- painted: the fork and the front mudguard
    g = Geo().mat("painted_steel")
    paint = lacquer(5.0)
    turned(g, HEAD - AXIS * 0.030, HEAD - AXIS * 0.005, [(0, 0.014), (0.3, 0.0185), (1, 0.0180)], 16, paint)
    crown = HEAD - AXIS * 0.026
    for s in (-1, 1):
        tube(g, spline([crown + np.array([s * 0.004, 0.002, 0]), crown + np.array([s * 0.030, 0.000, 0.0]), crown + np.array([s * 0.0375, -0.022, -0.009]), (s * 0.039, 0.290, -0.520), (s * 0.040, 0.215, -0.553), (s * 0.041, 0.176, FRONT)], 24),
             np.concatenate([np.full(6, 0.0108), np.linspace(0.0108, 0.0062, 18)]), 10, paint)
        box(g, (s * 0.0415, R, FRONT), (0.0050, 0.026, 0.022), 0.002, None, paint)
    fender(g, (R, FRONT), math.radians(-14), math.radians(152), 34, paint)
    out.append(build("bicikli_kormany_szin", g, 50.0, origin=HEAD))

    # ---- the rest: the bars …
    g = Geo()
    a = math.radians(8)
    q = np.array([0.0, R + math.sin(a) * (FEND - 0.012), FRONT + math.cos(a) * (FEND - 0.012)])
    for s in (-1, 1):
        tube(g.mat("steel"), [(s * 0.0435, 0.176, FRONT + 0.002), q + np.array([s * 0.0285, 0, 0]), q + np.array([s * 0.024, 0.004, 0.004])], 0.0021, 5, chrome(2))
    rod(g.mat("steel"), TOP - AXIS * 0.004, TOP + AXIS * 0.010, 0.0195, 0.0165, 16, chrome(1))
    neck = TOP + AXIS * 0.052
    tube(g, spline([TOP, TOP + AXIS * 0.030, neck, neck + np.array([0, 0.016, -0.014])], 14), 0.0104, 12, chrome(3))
    clamp = np.array([0.0, 0.6165, -0.4090])
    rod(g, clamp - np.array([0.021, 0, 0]), clamp + np.array([0.021, 0, 0]), 0.0145, None, 16, chrome(5))
    screw(g, clamp + np.array([0, -0.004, 0.0145]), (0, -0.2, 1), 0.0050, S(0.35, 0.34, 0.33))
    half = [(0.0, 0.6165, -0.4090), (0.048, 0.6200, -0.4150), (0.104, 0.6400, -0.4085), (0.160, 0.6520, -0.3690), (0.196, 0.6505, -0.3080), (0.2125, 0.6455, -0.2390), (0.2215, 0.6410, -0.1790)]
    line = spline([(-x, y, z) for x, y, z in reversed(half[1:])] + half, 66)
    tube(g, line, 0.0078, 10, chrome(8))
    for s in (-1, 1):
        a, b = np.array([s * 0.2072, 0.6478, -0.2660]), np.array([s * 0.2224, 0.6405, -0.1720])
        prof = [(0.0, 0.0102), (0.03, 0.0136)]
        for i in range(9):
            t = 0.09 + 0.84 * i / 9
            prof += [(t, 0.0122), (t + 0.045, 0.0132)]
        prof += [(0.95, 0.0140), (0.985, 0.0140), (1.0, 0.0115)]
        turned(g.mat("leather"), a, b, prof, 16, lambda t, k, p: worn(mul(S(0.40, 0.22, 0.11), 1.0 + 0.2 * fbm((p[0], p[1], t), 9, 2)), 0.25 * smooth(0.3, 0.9, fbm((p[0], p[1] * 3, t * 2), 14, 5))))
        # the brake lever, and the cable from it
        p0 = np.array([s * 0.1700, 0.6440, -0.3560])
        rod(g.mat("steel"), p0 + np.array([-s * 0.010, 0.008, 0.012]), p0 + np.array([s * 0.004, -0.010, -0.010]), 0.0082, None, 10, chrome(4))
        tube(g, spline([p0, (s * 0.2010, 0.6320, -0.3180), (s * 0.2230, 0.6230, -0.2560), (s * 0.2330, 0.6170, -0.1960)], 14), 0.0040, 6, chrome(6), ry=0.0026, up=(0, 1, 0))
        tube(g.mat("painted_steel"), spline([p0 + np.array([-s * 0.006, 0.000, -0.012]), (s * 0.118, 0.6280, -0.4180), (s * 0.052, 0.5900, -0.4330), (s * 0.019, 0.5300, -0.4430), (s * 0.017, 0.4700, -0.4680)], 20), 0.0022, 5, BLACK)
    # the bell
    p = np.array([-0.128, 0.6560, -0.3980])
    lathe(g.mat("steel"), [(0.0, 0.0165), (0.006, 0.0160), (0.0125, 0.0125), (0.0175, 0.0055), (0.0190, 0.0), (0.0178, -0.0010), (0.0155, 0.0030), (0.0, 0.0085)], 20, mul(CHROME, 1.05), p + np.array([0, 0.005, 0]), rot((0, 0, 1), 0.25), close=False)
    rod(g, p - np.array([0.002, 0.010, 0]), p + np.array([0, 0.010, 0]), 0.0062, None, 10, chrome(2))
    tube(g, [p + np.array([0.010, 0.002, 0.012]), p + np.array([0.004, 0.001, 0.024]), p + np.array([-0.004, 0.004, 0.028])], 0.0026, 5, CHROME)
    # … a little shelf over the wheel for the basket
    for s in (-1, 1):
        tube(g.mat("painted_steel"), spline([(s * 0.030, 0.404, -0.476), (s * 0.052, 0.386, -0.505), (s * 0.058, 0.3835, -0.580), (s * 0.052, 0.3835, -0.668), (0.0, 0.3835, -0.678)], 20), 0.0046, 7, BLACK)
        tube(g, [(s * 0.057, 0.383, -0.600), (s * 0.053, 0.290, -0.596), (s * 0.0445, 0.176, FRONT)], 0.0040, 6, BLACK)
        screw(g.mat("steel"), (s * 0.0455, R, FRONT), (s, 0, 0), 0.0085, CHROME)
    for z in (-0.530, -0.580, -0.630):
        tube(g.mat("painted_steel"), [(-0.056, 0.3835, z), (0.056, 0.3835, z)], 0.0034, 5, BLACK)
    # the lamp on the nose of the mudguard
    a = math.radians(136)
    q = np.array([0.0, R + math.sin(a) * FEND, FRONT + math.cos(a) * FEND])
    c = q + np.array([0, 0.034, 0.000])
    rod(g.mat("steel"), q - np.array([0, 0.004, 0]), c, 0.0060, None, 8, chrome(1))
    M = rot((1, 0, 0), -math.pi / 2)      # turned about its own long line: y of the profile looks ahead
    lathe(g, [(0.0, -0.036), (0.009, -0.034), (0.019, -0.022), (0.0255, -0.004), (0.0275, 0.012), (0.0300, 0.014), (0.0300, 0.020), (0.0265, 0.021), (0.0240, 0.013), (0.0120, 0.003), (0.0, 0.001)], 22, mul(CHROME, 1.06), c, M, close=False)
    out.append(build("bicikli_kormany", g, 45.0, origin=HEAD))
    l = Geo().mat("lens")
    lathe(l, [(0.0260, 0.0185), (0.0180, 0.0225), (0.0090, 0.0240), (0.0, 0.0245)], 20, (0.95, 0.91, 0.78, 0.45), c, M, close=False)
    out.append(build("bicikli_lampa", l, 60.0, origin=HEAD))

    # … and the basket itself
    b = Geo().mat("cane")

    def tone(k, rnd):
        if k == -1:
            return S(0.50, 0.34, 0.19)
        if k in (3, 7):
            return mul(BARK, 1.25)
        return CANE[rnd.randrange(4)]
    wicker(b, kosar_ring, Y0 + 0.006, Y1 - 0.004, 11, 24, 0.0100, 0.0050, tone, 7, amp=0.0046, sides=4, y_base=Y0 + 0.004)
    n = 78
    ring = [kosar_ring(TAU * i / n, Y1) for i in range(n)]
    braid(b, lambda t: (ring[int(t * n) % n][0] * 1.012, Y1 + 0.006, ring[int(t * n) % n][1] * 1.012), 0.0060, 3, 20, 0.0058, lambda s, p: mul(CANE[s], 0.98 + 0.12 * fbm(p, 14, s)), n=n)
    b.move(np.eye(3), (0, 0, CZ))
    for s in (-1, 1):                     # two straps hold it to the bars
        x = s * 0.080
        z1 = CZ + kosar_ring(math.pi / 2, Y1)[1]
        loop = [(x, 0.560, z1 + 0.0065), (x, 0.590, z1 + 0.0130), (x, 0.624, -0.4180), (x, 0.6420, -0.4140), (x, 0.6440, -0.4060), (x, 0.6340, -0.4000), (x, 0.612, -0.4140), (x, 0.588, z1 + 0.020), (x, 0.556, z1 + 0.0125)]
        tube(b.mat("leather"), spline(loop, 26), 0.0016, 6, lambda i, j, p: mul(S(0.36, 0.19, 0.09), 1.0 + 0.2 * fbm(p, 30, 4)), ry=0.0080, up=(1, 0, 0), square=0.8)
        box(b, (x, 0.572, z1 + 0.0165), (0.021, 0.014, 0.003), 0.001, None, S(0.72, 0.60, 0.36))
    out.append(build("bicikli_kosar", b, 60.0, weighted=False, origin=HEAD))
    return out


def kerek():
    g = Geo()
    M = rot((0, 0, 1), -math.pi / 2)      # y of a profile goes to +x
    r0, w = 0.1555, 0.0195
    prof = []
    for i in range(12):
        a = TAU * i / 12
        prof.append((r0 + math.cos(a) * w, math.sin(a) * w * 1.02))
    wall = S(0.87, 0.81, 0.67)

    def tyre(t, k, p):
        d = abs(((k * 30 + 180) % 360) - 180)          # degrees from the tread's middle
        c = S(0.085, 0.080, 0.075) if d < 50 else wall
        return muddy(mul(c, 1.0 + 0.08 * fbm(p, 20, 2)), (p[0], 0.05 * abs(p[1]) + (0.0 if d < 50 else 0.03), p[2]), 0.05, 0.55, 26.0, 4)
    lathe(g.mat("rubber"), prof, 60, tyre, (0, 0, 0), M, close=True, rmod=lambda t, k: (0.0013 if math.sin(t * 60) > 0 else 0.0) if k in (0, 1, 11) else 0.0)
    lathe(g.mat("steel"), [(0.1400, -0.0135), (0.1360, -0.0140), (0.1300, -0.0085), (0.1285, 0.0), (0.1300, 0.0085), (0.1360, 0.0140), (0.1400, 0.0135)], 60, chrome(3), (0, 0, 0), M, close=False)
    lathe(g, [(0.0, -0.040), (0.0060, -0.040), (0.0060, -0.026), (0.0165, -0.0245), (0.0165, -0.0205), (0.0098, -0.0185), (0.0090, 0.0), (0.0098, 0.0185), (0.0165, 0.0205), (0.0165, 0.0245), (0.0060, 0.026), (0.0060, 0.040), (0.0, 0.040)], 16, chrome(5), (0, 0, 0), M, close=False)
    n = 24
    for i in range(n):
        s = 1 if i % 2 else -1
        a = TAU * i / n
        b = a + (0.62 if i % 4 < 2 else -0.62)
        tube(g, [(s * 0.0225, math.cos(b) * 0.0140, math.sin(b) * 0.0140), (s * 0.003, math.cos(a) * 0.1300, math.sin(a) * 0.1300)], 0.00125, 3, CHROME, caps=None)
    rod(g, (0, 0.1310, 0.012), (0, 0.112, 0.010), 0.0022, None, 5, BLACK)      # the valve
    return [build("bicikli_kerek", g, 45.0)]


def hajto():
    g = Geo().mat("steel")
    rod(g, (-0.050, 0, 0), (0.052, 0, 0), 0.0072, None, 12, chrome(2))
    M = rot((0, 0, 1), -math.pi / 2)
    lathe(g, [(0.0, 0.0405), (0.0330, 0.0405), (0.0345, 0.0420), (0.0330, 0.0432), (0.0, 0.0432)], 26, chrome(4), (0, 0, 0), M, close=False)
    for i in range(5):                    # five windows in the disc
        a = TAU * i / 5
        lathe(g, [(0.0, 0.0434), (0.0072, 0.0434)], 12, S(0.05, 0.05, 0.05), (0, math.cos(a) * 0.0205, math.sin(a) * 0.0205), M, close=False)
    for s in (-1, 1):
        x = s * 0.0500
        tube(g.mat("steel"), [(x, -s * 0.010, 0), (x, 0, 0), (x + s * 0.002, s * CRANK * 0.5, 0), (x + s * 0.003, s * CRANK, 0), (x + s * 0.003, s * (CRANK + 0.007), 0)], [0.0090, 0.0100, 0.0074, 0.0084, 0.0070], 10, chrome(7 + s), ry=0.0046, up=(1, 0, 0), square=0.35)
        screw(g, (x + s * 0.0046, 0, 0), (s, 0, 0), 0.0070, CHROME)
    return [build("bicikli_hajto", g, 45.0)]


def pedal():
    g = Geo()
    rod(g.mat("rubber"), (-0.070, 0, 0), (0.046, 0, 0), 0.0045, None, 8, CHROME)
    for z in (-0.0195, 0.0195):
        box(g.mat("rubber"), (0, 0, z), (0.084, 0.0165, 0.0170), 0.0035, None, lambda l, p: mul(S(0.10, 0.095, 0.09), 1.0 + 0.3 * fbm(p, 50, 2)))
        for i in range(7):
            for y in (-1, 1):
                box(g, (-0.036 + 0.012 * i, y * 0.0085, z), (0.0055, 0.0022, 0.0155), 0.0006, None, S(0.13, 0.125, 0.12))
    for x in (-0.043, 0.043):
        box(g, (x, 0, 0), (0.0032, 0.0150, 0.060), 0.001, None, chrome(3))
    return [build("bicikli_pedal", g, 45.0)]


def tamasz():
    o = np.array([-0.026, 0.146, -0.070])
    foot = np.array([-0.137, 0.0142, -0.038])
    g = Geo()
    box(g.mat("painted_steel"), o + np.array([0.006, 0.000, 0]), (0.020, 0.022, 0.030), 0.003, None, BLACK)
    tube(g.mat("steel"), spline([o, o + (foot - o) * 0.35 + np.array([-0.010, 0.0, 0]), o + (foot - o) * 0.8, foot + np.array([0.004, 0.004, 0])], 12), 0.0052, 8, chrome(5))
    rod(g.mat("painted_steel"), foot + (o - foot) * 0.13, foot + np.array([-0.001, 0.0005, 0]), 0.0072, 0.0078, 10, BLACK)
    return [build("bicikli_tamasz", g, 45.0, origin=o)]


ALL = [vaz, kormany, kerek, hajto, pedal, tamasz]


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    done = []
    for fn in ALL:
        if not ONLY or fn.__name__ in ONLY:
            print("making", fn.__name__, flush=True)
            done += fn()
    by = {o.name: o for o in done}
    still = [by[n] for n in ("bicikli", "bicikli_szin") if n in by]
    turns = [by[n] for n in ("bicikli_kormany", "bicikli_kormany_szin", "bicikli_kosar") if n in by]
    if still:
        bake_ao(still, 0.75, 24, 0.07, 0.3, turns)
    if turns:
        bake_ao(turns, 0.75, 24, 0.07, 0.3, still)
    for o in done:
        if o not in still + turns and o.name not in ("bicikli_festes", "bicikli_lampa"):
            bake_ao([o], 0.7, 24, 0.05)
    for o in done:
        print("part %-22s %6d tris  %s" % (o.name, tris(o), [m.name for m in o.data.materials]))
    export(OUT, done)
    print("exported", OUT)


if __name__ == "__main__":
    main()
