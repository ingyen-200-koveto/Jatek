"""Csigaszedő: what stands about in the yard of the snail base, modelled in Blender and exported to one GLB.

  blender -b --factory-startup --python tools/blender/yard.py -- assets/props/yard.glb [part ...]

  terkep2      terkep_szarny the wing on its left post, terkep_lap2 the second sheet, terkep_szeg2 its tacks, zsinor_to;
  terkep       terkep_allvany the stand under its shingle roof, terkep_lap the map (drawn by tools/terkep.py),
               terkep_cetlik the papers and pins on it, cetli_pince the page that turns up later;
               gombostu_piros and gombostu_kek, zsinor_szel, _erdo, _mocsar, _pince the thread to each place
  kapu         kapufelfa a gate post with a snail's shell on top, kapu one wing of the gate (its hinge at
               the origin, the wing towards +x), postalada the letter box, karo one picket of the fence
  pad_dio      the bench under the walnut tree
  lampaoszlop  the lamp by the gate; its bulb is lampa_izzo
  cserepek     cserep a clay pot on its saucer, muskatli_a and _b what grows in it (from the soil up)

Every part stands on the ground at y = 0. Materials are named as in scripts/gear.gd.
"""
import json
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy  # noqa: E402
import numpy as np  # noqa: E402
from pics import region, sticker  # noqa: E402
from plants import blob, geranium, moss  # noqa: E402
from shapes import S, TAU, Geo, bake_ao, board, box, build, export, fbm, lathe, loft, mix, mul, rod, rot, screw, smooth, spline, tris, tube, turned, unit, worn  # noqa: E402
from shed import beam, iron, slab, tin, wood_tone  # noqa: E402
from soft import drape, sheet  # noqa: E402
from things import BRASS, FACE_Z, magnifier, mug, painted_snail, pencil, placed, plate, ry, shell  # noqa: E402

ARGS = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
OUT = ARGS[0] if ARGS else "yard.glb"
ONLY = ARGS[1:]

HERE = os.path.dirname(os.path.abspath(__file__))
OLD = S(0.48, 0.40, 0.31)                       # weathered larch
OAK = S(0.40, 0.315, 0.225)
SHINGLE = S(0.47, 0.42, 0.355)
MOSS = S(0.30, 0.36, 0.14)
RED = S(0.70, 0.10, 0.06)

# ------------------------------------------------------------------ the map board

MAPS = json.load(open(os.path.join(HERE, "terkep.json")))
PW, PH, MID = 1.70, 0.95, 1.38                  # the map and the height of its middle
FRONT = 0.0135                                  # the face of the boards it is pinned to


def sheet_uv(name):
    x, y, w, h = MAPS[name][:4]
    n, m = MAPS["_"]
    return x / n, 1 - (y + h) / m, (x + w) / n, 1 - y / m


def relief(u, v):
    """How far the map stands off the boards: its old folds, its corners, one of them loose."""
    z = 0.0016 + 0.0013 * (fbm((u * 5, v * 3, 0), 1.0, 4) + 0.5)
    for q, k in ((0.25, 1), (0.5, -0.6), (0.75, 1)):
        z += k * 0.0024 * math.exp(-abs(u - q) / 0.03)
    z += 0.0024 * math.exp(-abs(v - 0.5) / 0.05)
    for cu, cv, k, r in ((1, 0, 0.034, 0.17), (0, 0, 0.007, 0.05), (1, 1, 0.006, 0.05), (0, 1, 0.005, 0.05)):
        z += k * max(0.0, 1 - math.hypot((u - cu) * PW, (v - cv) * PH) / r) ** 1.7
    return max(z, 0.0008)


def on_map(x, y, lift=0.0):
    """The place of a point of the drawing (its millimetres, y down) on the board."""
    u, v = x / 1000 / PW, 1 - y / 1000 / PH
    return np.array([(u - 0.5) * PW, MID + (v - 0.5) * PH, FRONT + relief(u, v) + lift])


PINS = {"bazis": (878, 772), "szel": (404, 694), "erdo": (563, 262), "mocsar": (1402, 541), "pince": (925, 398)}


def shingles(g, rnd, ridge, eave, x0, x1, rows=3, L=0.25, seed=0.0):
    """One side of a roof: rows of split shingles from the eave up. ridge, eave: (y, z)."""
    a, b = np.array([0, ridge[0], ridge[1]]), np.array([0, eave[0], eave[1]])
    d = unit(b - a)
    run = np.linalg.norm(b - a)
    n = np.cross((1.0, 0, 0), d)
    n = n if n[1] > 0 else -n
    M = np.stack([np.array([1.0, 0, 0]), -d, n], axis=1)
    if np.linalg.det(M) < 0:
        M[:, 0] *= -1
    step = (run + 0.035 - 0.05) / rows
    for k in range(rows):
        low = run + 0.035 - k * step
        x = x0 - rnd.uniform(0, 0.05)
        while x < x1 - 0.02:
            w = rnd.uniform(0.066, 0.118)
            q0, q1 = max(x, x0), min(x + w, x1)
            if q1 - q0 > 0.02:
                len_ = min(L * rnd.uniform(0.94, 1.03), low - 0.005)
                lo = low + rnd.uniform(-0.012, 0.010)
                tone = mul(mix(SHINGLE, S(0.55, 0.42, 0.29), 0.35 * rnd.random()), rnd.uniform(0.70, 1.15))
                s = rnd.uniform(0, 50)
                tilt = rnd.uniform(-0.012, 0.012)
                c = a + d * (lo - len_ / 2) + n * (0.013 + 0.0045 + rnd.uniform(0, 0.003)) + np.array([(q0 + q1) / 2, 0, 0])

                def col(l, p, tone=tone, s=s, len_=len_):
                    t = l[1] / len_ + 0.5                       # 0 at the lower end
                    c = mul(tone, 0.86 + 0.20 * fbm((p[0] * 5, t, s), 3, s) - 0.20 * smooth(0.10, 0.0, t))
                    return mix(c, mul(MOSS, 0.8 + 0.5 * fbm(p, 30, 2)), 0.75 * smooth(0.10, 0.55, fbm(p, 5.0, seed) + 0.25 * (0.3 - t)))
                box(g.mat("beam"), c, (q1 - q0 - rnd.uniform(0.002, 0.006), len_, 0.0125), 0.0022, rot(n, tilt) @ M @ rot((1, 0, 0), 0.030), col, taper=lambda l, len_=len_: (l[0], l[1], l[2] * (0.78 - 0.40 * l[1] / len_)))
            x += w


def rain_gauge(g, glass, at, M):
    """A glass with a scale on a little white board: how much came last night?"""
    s0, s1 = len(g.v), len(glass.v)
    board(g.mat("fal"), (0, -0.15, 0.007), (0, 0.15, 0.007), 0.074, 0.013, (1, 0, 0), S(0.84, 0.82, 0.74), 0.002, 3, seed=3.0, wear=0.5)
    g.mat("painted")
    for i in range(21):
        y = -0.105 + i * 0.0105
        box(g, (0.021 if i % 5 else 0.019, y, 0.0140), (0.009 if i % 5 else 0.016, 0.0018, 0.0008), 0.0002, None, S(0.16, 0.15, 0.17))
    for y in (-0.085, 0.080):
        tube(g.mat("iron"), [(-0.0235, y, 0.013), (-0.0235, y, 0.024)] + [(-0.004 - 0.0195 * math.cos(t), y, 0.0245 + 0.0175 * math.sin(t)) for t in np.linspace(0, math.pi, 12)] + [(0.0155, y, 0.013)], 0.0017, 6, S(0.24, 0.22, 0.20), caps="flat")
    screw(g, (0, 0.136, 0.0135), (0, 0, 1), 0.0045, iron((0, 1, 0), 2))
    screw(g, (0, -0.136, 0.0135), (0, 0, 1), 0.0045, iron((0, 2, 0), 2))
    prof = [(0.0, -0.118), (0.0120, -0.117), (0.0145, -0.112), (0.0145, 0.108), (0.0190, 0.122), (0.0205, 0.126)]
    lathe(glass.mat("jar"), prof, 20, (0.80, 0.88, 0.88, 0.16), (-0.004, 0, 0.0245), close=False)
    lathe(glass, [(0.0, -0.112), (0.0118, -0.111), (0.0130, -0.106), (0.0130, -0.012), (0.0, -0.0135)], 20, (0.46, 0.60, 0.66, 0.42), (-0.004, 0, 0.0245), close=False)
    for q, s in ((g, s0), (glass, s1)):
        q.move(M, at, s)


def pin(g, col, lean=(0.16, 0.10)):
    """A glass-headed pin stuck into the board: its point is the origin."""
    d = unit((lean[0], lean[1], 1.0))
    s0 = len(g.v)
    turned(g.mat("steel"), (0, -0.006, 0), (0, 0.030, 0), [(0, 0.0004), (0.2, 0.0011), (1, 0.0011)], 7, S(0.72, 0.72, 0.72))
    lathe(g.mat("glaze"), [(0.0, 0.0245), (0.0035, 0.0250), (0.0072, 0.0285), (0.0088, 0.0335), (0.0076, 0.0385), (0.0042, 0.0415), (0.0, 0.0420)], 18, col, close=False)
    g.move(np.stack([unit(np.cross(d, (0, 1, 0))), d, np.cross(unit(np.cross(d, (0, 1, 0))), d)], axis=1), (0, 0, 0), s0)


def thread(g, a, b, sag, seed=0.0, col=RED, r=0.0017):
    """Wool from pin to pin, wound round each, an end hanging down."""
    a, b = np.asarray(a, float), np.asarray(b, float)
    rnd = random.Random(int(seed * 100))
    e = 0.0175                                                # how far out on the pins it is tied
    lean = np.array([0.16, 0.10, 1.0]) * e
    A, B = a + lean, b + lean
    P = []
    for t in np.linspace(0, 1, 40):
        p = A + (B - A) * t
        p[1] -= sag * 4 * t * (1 - t)
        p[2] = max(p[2] - 0.012 * math.sin(math.pi * t) ** 0.5, 0.0) + 0.0008 * math.sin(t * 23 + seed)
        P.append(p)
    c = lambda i, j, p: mul(col, 0.85 + 0.30 * ((i + j) % 2))
    tube(g.mat("gyapju"), P, r, 6, c, caps="flat")
    for k, q in enumerate((A, B)):
        for w in range(3):
            tube(g, [q + np.array([math.cos(t) * 0.0030, math.sin(t) * 0.0030, (w - 1) * 0.0026 + 0.0008 * math.sin(t)]) for t in np.linspace(0, TAU, 10, endpoint=False)], r * 0.95, 6, c, closed=True)
        s = 1 if k else -1
        L = rnd.uniform(0.030, 0.055)
        tube(g, spline([q + (s * 0.002, -0.002, 0.001), q + (s * 0.007, -0.010, 0.001), q + (s * 0.009, -L * 0.6, -0.003), q + (s * 0.006 + rnd.uniform(-0.004, 0.004), -L, -0.006)], 14), r * 0.9, 6, c, caps="flat")


def terkep():
    out, rnd = [], random.Random(41)
    g, glass = Geo(), Geo()
    # --- posts, ties and knee braces: two T-frames with a ridge on top
    ridge, front, back = (2.470, 0.0), (2.190, 0.470), (2.215, -0.430)
    for sx in (-1, 1):
        x = sx * 1.035
        beam(g.mat("beam"), (x, -0.06, 0), (x, 2.40, 0), 0.105, 0.105, (1, 0, 0), sx * 2.3, OAK, 9, 0.004)
        beam(g, (x, 2.120, -0.36), (x, 2.120, 0.40), 0.070, 0.085, (0, 1, 0), sx * 4.1, OAK, 3)
        for z, y0 in ((0.32, 1.800), (-0.29, 1.830)):
            beam(g, (x, y0, 0.045 * np.sign(z)), (x, 2.095, z), 0.058, 0.055, (1, 0, 0), sx + z * 7, OAK, 3)
        screw(g.mat("iron"), (x + sx * 0.053, 2.12, 0), (sx, 0, 0), 0.013, iron((x, 2, 0), 3))
        screw(g, (x - sx * 0.0, 2.12, 0.053 * 0 + 0.0445 + 0.36), (0, 0, 1), 0.0001, iron((x, 2, 1), 3))
        for i in range(5):                                       # stones wedged round the foot
            a = i * 1.3 + sx
            blob(g.mat("clay"), (x + math.cos(a) * 0.105, 0.010, math.sin(a) * 0.105), (rnd.uniform(0.045, 0.075), rnd.uniform(0.035, 0.055), rnd.uniform(0.045, 0.070)), lambda p, d, k=rnd.uniform(0.75, 1.1): mix(mul(S(0.52, 0.49, 0.43), k * (1 + 0.15 * fbm(p, 14, 3))), MOSS, 0.5 * smooth(0.0, 0.5, fbm(p, 11, 6))), ry(a), 12, 8, 0.24, seed=i + sx)
    beam(g.mat("beam"), (-1.235, 2.425, 0), (1.235, 2.425, 0), 0.070, 0.085, (0, 0, 1), 6.4, OAK, 7, 0.004)
    for x in (-1.035, 0.0, 1.035):                             # rafters
        for q in (front, back):
            beam(g, (x + 0.02, ridge[0] - 0.050, 0.0), (x + 0.02, q[0] - 0.043, q[1] * 0.97), 0.048, 0.055, (1, 0, 0), x * 3 + q[1], OAK, 3)
    for q in (front, back):                                      # laths
        for t in (0.22, 0.58, 0.94):
            y, z = ridge[0] + (q[0] - ridge[0]) * t, ridge[1] + (q[1] - ridge[1]) * t
            beam(g, (-1.215, y - 0.010, z), (1.215, y - 0.010, z), 0.038, 0.016, (0, q[0] - ridge[0], q[1] - ridge[1]), t * 9 + q[1], mul(OAK, 1.1), 7, 0.002)
        shingles(g, rnd, ridge, q, -1.235, 1.235, seed=3.0 + q[1])
    for q in (front, back):                                      # boards over the ridge
        d = unit((0, q[0] - ridge[0], q[1] - ridge[1]))
        beam(g.mat("beam"), np.array([-1.255, ridge[0] + 0.030, 0]) + d * 0.045, np.array([1.255, ridge[0] + 0.030, 0]) + d * 0.045, 0.100, 0.017, d, 3.7 + q[1], mul(SHINGLE, 0.95), 9, 0.003)
    # --- the boards and their frame, a ledge for this and that
    y = 0.655
    for i in range(8):
        w = (1.965 - 0.655) / 8
        beam(g, (-0.985, y + w / 2, 0), (0.985, y + w / 2, 0), w - 0.003, 0.0255, (0, 1, 0), i * 3.3 + 0.7, mul(S(0.56, 0.45, 0.32), rnd.uniform(0.92, 1.06)), 9, 0.0008)
        for sx in (-1, 1):
            screw(g.mat("iron"), (sx * 0.955, y + w * 0.3, -0.0135), (0, 0, -1), 0.0045, iron((sx, i, 0), 2))
        g.mat("beam")
        y += w
    for sx in (-1, 0, 1):                                        # battens behind
        beam(g, (sx * 0.72, 0.68, -0.025), (sx * 0.72, 1.94, -0.025), 0.075, 0.024, (1, 0, 0), sx * 5 + 2, OAK, 4)
    dark = S(0.33, 0.245, 0.165)
    for sy, a, b in ((1, (-0.985, 1.940, 0.0235), (0.985, 1.940, 0.0235)), (0, (-0.955, 0.690, 0.0235), (-0.955, 1.912, 0.0235)), (0, (0.955, 0.690, 0.0235), (0.955, 1.912, 0.0235)), (1, (-0.985, 0.664, 0.0235), (0.985, 0.664, 0.0235))):
        beam(g, a, b, 0.054, 0.022, (0, 1, 0) if sy else (1, 0, 0), a[1] * 3 + a[0], dark, 7, 0.0010)
    beam(g, (-0.985, 0.626, 0.052), (0.985, 0.626, 0.052), 0.100, 0.022, (0, 0, 1), 8.8, dark, 7, 0.0015)
    beam(g, (-0.985, 0.643, 0.108), (0.985, 0.643, 0.108), 0.034, 0.012, (0, 1, 0), 9.9, dark, 7, 0.001)
    for x in (-0.80, 0.0, 0.80):
        beam(g, (x, 0.55, 0.012), (x, 0.612, 0.085), 0.034, 0.026, (1, 0, 0), x + 4, dark, 1)
    top = 0.6375
    # what lies on the ledge: a tin of pins, pencils, chalk, two empty shells
    lathe(g.mat("painted_steel"), [(0.0, 0.002), (0.034, 0.0), (0.036, 0.003), (0.036, 0.024), (0.034, 0.024), (0.033, 0.006), (0.0, 0.005)], 26, lambda t, k, p: worn(S(0.62, 0.16, 0.10) if k < 4 else S(0.66, 0.60, 0.44), 0.35), (0.46, top, 0.055), close=False)
    for i in range(9):
        a, q = rnd.uniform(0, TAU), rnd.uniform(0, 0.022)
        c = np.array([0.46 + math.cos(a) * q, top + 0.012, 0.055 + math.sin(a) * q])
        placed(g, lambda k: pin(k, rnd.choice([S(0.72, 0.10, 0.07), S(0.12, 0.27, 0.52), S(0.88, 0.66, 0.14), S(0.90, 0.88, 0.82)]), (0, 0)), c, rot((0, 1, 0), a) @ rot((1, 0, 0), rnd.uniform(-1.2, 0.1)), 0.9)
    pencil(g, (0.18, top + 0.004, 0.072), (0.335, top + 0.004, 0.060), S(0.70, 0.12, 0.08))
    pencil(g, (0.16, top + 0.004, 0.046), (0.290, top + 0.004, 0.052), S(0.14, 0.26, 0.45))
    rod(g.mat("clay"), (0.60, top + 0.006, 0.050), (0.645, top + 0.006, 0.066), 0.0058, 0.0052, 9, S(0.92, 0.91, 0.87))
    shell(g, 0.021, (-0.52, top + 0.019, 0.060), rot((1, 0, 0), 1.05) @ ry(0.6), seed=2.0)
    shell(g, 0.017, (-0.60, top + 0.015, 0.058), rot((0, 0, 1), -1.0) @ ry(2.2), base=S(0.84, 0.72, 0.34), band=S(0.36, 0.20, 0.10), seed=5.0)
    # a magnifying glass on a leather loop, a pencil on a string
    screw(g.mat("iron"), (-0.905, 1.875, FRONT), (0, 0, 1), 0.0055, iron((0, 5, 0), 2))
    M = np.stack([np.array([0.06, 1.0, 0]) / 1.0018 * -1, np.array([0, 0, 1.0]), np.array([-1.0, 0.06, 0]) / 1.0018], axis=1)
    s0, s1 = len(g.v), len(glass.v)
    magnifier(g, (0, 0, 0), 0.0, glass)
    for q, s in ((g, s0), (glass, s1)):
        q.move(M @ rot((0, 1, 0), math.pi), np.array([-0.905, 1.610, FRONT + 0.004]), s)
    tube(g.mat("leather"), spline([(-0.905, 1.876, FRONT + 0.006), (-0.898, 1.840, FRONT + 0.008), (-0.900, 1.772, FRONT + 0.010), (-0.905, 1.758, FRONT + 0.011), (-0.911, 1.772, FRONT + 0.010), (-0.912, 1.840, FRONT + 0.008), (-0.905, 1.876, FRONT + 0.006)], 30), 0.0016, 5, S(0.36, 0.20, 0.11), caps="flat")
    screw(g.mat("iron"), (0.955, 1.930, 0.0345), (0, 0, 1), 0.0050, iron((0, 6, 0), 2))
    tube(g.mat("canvas"), spline([(0.955, 1.930, 0.0385), (0.957, 1.75, 0.0390), (0.951, 1.45, 0.0385), (0.956, 1.160, 0.0400)], 30), 0.0013, 5, S(0.82, 0.77, 0.64), caps="flat")
    for w in range(4):
        tube(g, [(0.956 + math.cos(t) * 0.0046, 1.152 - w * 0.0026, 0.0405 + math.sin(t) * 0.0046) for t in np.linspace(0, TAU, 9, endpoint=False)], 0.0013, 5, S(0.82, 0.77, 0.64), closed=True)
    pencil(g, (0.956, 1.166, 0.0405), (0.960, 1.020, 0.0405), S(0.80, 0.56, 0.08))
    rain_gauge(g, glass, (-1.0895, 1.36, 0.0), ry(-math.pi / 2))
    out.append(build("terkep_allvany", g, 45.0))
    out.append(build("terkep_uveg", glass, 60.0))
    # --- the map
    m = Geo().mat("terkep")
    sticker(m, lambda u, v: ((u - 0.5) * PW, MID + (v - 0.5) * PH, FRONT + relief(u, v)), 68, 40, sheet_uv("terkep"))
    out.append(build("terkep_lap", m, 80.0))
    # --- its pins, and the papers under it
    n = Geo()
    tacks = [S(0.72, 0.56, 0.24), S(0.70, 0.54, 0.22)]

    def tack(p, z, col=None):
        s = len(n.v)
        lathe(n.mat("steel"), [(0.0, 0.0), (0.0052, 0.0004), (0.0056, 0.0012), (0.0046, 0.0026), (0.0022, 0.0033), (0.0, 0.0035)], 14, col or tacks[0], close=False)
        n.move(FACE_Z, (p[0], p[1], z), s)
    for x, y in ((14, 14), (850, 12), (1686, 14), (14, 936), (850, 938), (1190, 938)):
        p = on_map(x, y)
        tack(p, p[2])

    def note(name, x, y, a, w, curl, uv=None, mat="terkep", h=None):
        """A paper hanging from one tack, its lower edge standing off."""
        uv = uv or sheet_uv(name)
        h = h or w * MAPS[name][3] / MAPS[name][2]
        s = len(n.v)
        n.mat(mat)

        def at(u, v):
            q = 1 - v
            return (u - 0.5) * w, -q * h, FRONT + 0.0012 + curl * q ** 2.2 * (1 + 0.5 * math.cos((u - 0.3) * 3)) + 0.0015 * (fbm((u * 3, v * 3, x), 1, 2) + 0.4)
        sticker(n, at, 10, 12, uv)
        n.move(rot((0, 0, 1), a), (x, y, 0), s)
        d = rot((0, 0, 1), a) @ np.array([0, -0.010, 0])
        tack((x + d[0], y + d[1], 0), FRONT + 0.0022, S(0.68, 0.14, 0.10))
    note("cetli_vodor", -0.590, 0.918, 0.035, 0.182, 0.022)
    note("cetli_mosas", -0.330, 0.916, -0.050, 0.158, 0.016)
    note(None, 0.600, 0.900, -0.060, 0.215, 0.012, region("kepeslap2"), "kepek", 0.143)
    out.append(build("terkep_cetlik", n, 60.0))
    # --- found later: the page about the cellar, tied to the ruin on the map
    n = Geo()
    c = on_map(1140, 232)
    w, h = 0.235, 0.235 * MAPS["cetli_pince"][3] / MAPS["cetli_pince"][2]
    R = rot((0, 0, 1), -0.055)

    def at(u, v):
        x, y = (u - 0.5) * w, (v - 0.5) * h
        q = R @ np.array([x, y, 0])
        z = 0.0052 + 0.018 * max(0.0, 1 - math.hypot(u - 1, (v - 0) * 0.7) / 0.40) ** 1.6 + 0.0022 * math.exp(-abs(u - 0.5) / 0.04) + 0.0010 * fbm((u * 3, v * 3, 2), 1, 7)
        return c[0] + q[0], c[1] + q[1], FRONT + relief(0.5 + (c[0] + q[0]) / PW, 0.5 + (c[1] + q[1] - MID) / PH) + z
    sticker(n.mat("terkep"), at, 14, 10, sheet_uv("cetli_pince"))
    for u in (0.035, 0.965):
        p = at(u, 0.955)
        tack(p, p[2], S(0.68, 0.14, 0.10))
    e = at(0.05, 0.07)
    tack(e, e[2], S(0.68, 0.14, 0.10))
    a = on_map(*PINS["pince"], 0.012)
    b = np.array(e) + (0, 0, 0.004)
    tube(n.mat("gyapju"), [a + (b - a) * t - (0, 0.016 * 4 * t * (1 - t), -0.002) for t in np.linspace(0, 1, 18)], 0.0016, 6, lambda i, j, p: mul(RED, 0.85 + 0.30 * ((i + j) % 2)), caps="flat")
    out.append(build("cetli_pince", n, 60.0))
    # --- the pins one can move, and the thread to each place
    for name, col in (("gombostu_piros", S(0.78, 0.08, 0.05)), ("gombostu_kek", S(0.10, 0.26, 0.52))):
        q = Geo()
        pin(q, col)
        out.append(build(name, q, 60.0))
    a = on_map(*PINS["bazis"])
    for k, (name, sag) in enumerate((("szel", 0.040), ("erdo", 0.050), ("mocsar", 0.045), ("pince", 0.022))):
        q = Geo()
        thread(q, a, on_map(*PINS[name]), sag, k + 1.0)
        out.append(build("zsinor_" + name, q, 70.0))
    for name in PINS:
        p = on_map(*PINS[name])
        print("pin %s Vector3(%.3f, %.3f, %.4f)" % (name, *p))
    for name, x, y in (("szel", 334, 806), ("erdo", 416, 420), ("mocsar", 1372, 706), ("bazis", 880, 872)):
        print("label %s Vector3(%.3f, %.3f, %.4f)" % (name, *on_map(x, y)))
    print("label pince Vector3(%.3f, %.3f, %.4f)" % tuple(np.array(at(0.5, 0.09))))
    return out


# ------------------------------------------------------------------ gate, fence, bench, lamp

LIMED = S(0.80, 0.785, 0.735)                   # whitewash that has seen some rain
WING = 1.17                                     # one wing of the gate


def limed(seed, wear=0.30, foot=0.0):
    """Whitewashed wood: thin on the edges, green at the foot."""
    def col(q, x, p):
        c = mul(LIMED, 0.93 + 0.12 * fbm((p[0] * 5 + seed, p[1] * 0.9, p[2] * 5), 2.0, seed))
        c = mix(c, S(0.40, 0.44, 0.28), 0.42 * smooth(foot + 0.30, foot, p[1]) * smooth(-0.35, 0.4, fbm(p, 6, seed + 1)))
        return worn(c, wear * (0.25 + 0.95 * max(0.0, fbm((p[0] * 6, p[1] * 1.6, p[2] * 6), 2.2, seed + 2))) + 0.30 * smooth(foot + 0.22, foot, p[1]))
    return col


def picket(g, x, h, w=0.092, t=0.022, seed=0.0, y0=0.0, z=0.0, lean=0.0):
    """A sawn picket with a pointed head, its back at z."""
    c = limed(seed, 0.30, y0)
    out = [(-w / 2, y0), (w / 2, y0), (w / 2, h - w * 0.62), (w * 0.16, h - 0.004), (-w * 0.16, h - 0.004), (-w / 2, h - w * 0.62)]
    ys = (0.35, 0.7)
    side = lambda s: [(s * w / 2, y0 + (h - w * 0.62 - y0) * q) for q in ys]
    out = out[:2] + side(1) + out[2:5] + out[5:] + side(-1)[::-1]
    s0 = len(g.f)
    v0 = len(g.v)
    inner = [(a * (1 - 0.0032 / (w / 2)), min(b, h - 0.007)) for a, b in out]
    loft(g.mat("fal"), [[(a, b, z) for a, b in out], [(a, b, z + t - 0.0032) for a, b in out], [(a, b, z + t) for a, b in inner]], lambda p, i, k: c(0, 0, p), caps=(True, True))
    g.turn(s0, lambda q: (q[0], q[1] - (y0 + h) / 2 if abs(q[1] - h) < 0.06 else 0.0, 0.3 if q[2] > z + t * 0.9 else -0.3 if q[2] < z + 1e-5 else 0.0))
    g.move(rot((0, 0, 1), lean), (x, 0, 0), v0)


def kapu():
    out = []
    # --- a post: larch, its edges eased, a collar and on it a snail's shell cut from walnut and waxed
    g = Geo()
    s = 0.068
    loops = []
    for y, k in ((-0.35, 1.0), (0.0, 1.0), (0.35, 1.0), (0.75, 1.0), (1.10, 1.0), (1.185, 1.0), (1.195, 0.90)):
        b = 0.012
        q = s * k
        loops.append([(a, y, c) for a, c in ((-q + b, q), (q - b, q), (q, q - b), (q, -q + b), (q - b, -q), (-q + b, -q), (-q, -q + b), (-q, q - b))])
    cp = limed(3.0, 0.42)
    loft(g.mat("fal"), loops, lambda p, i, k: cp(0, 0, p), caps=(False, True))
    box(g.mat("fal"), (0, 1.208, 0), (0.178, 0.030, 0.178), 0.007, None, lambda l, p: cp(0, 0, p))
    box(g, (0, 1.231, 0), (0.138, 0.018, 0.138), 0.006, None, lambda l, p: cp(0, 0, p))
    placed(g, lambda q: shell(q, 0.092, base=S(0.50, 0.335, 0.20), band=S(0.27, 0.155, 0.085), turns=3.4, seg=12, step=18, mat="wood"), (-0.004, 1.292, 0.0), rot((0, 0, 1), 0.30) @ rot((0, 1, 0), 0.9))
    out.append(build("kapufelfa", g, 42.0))
    # --- one wing: seven pickets whose heads run down in a bow, two rails and a brace, strap hinges
    g = Geo()
    n = 8
    gap = (WING - 0.02) / n
    for i in range(n):
        t = (i + 0.5) / n
        picket(g, 0.02 + gap * (i + 0.5), 0.92 + 0.24 * (1 - math.sin(t * math.pi / 2)) + 0.02, 0.100, 0.021, 10.0 + i, 0.055, 0.017, 0.004 * math.sin(i * 2.7))
    for y in (0.27, 0.80):
        board(g.mat("fal"), (0.0, y, 0.0), (WING, y, 0.0), 0.078, 0.034, (0, 1, 0), limed(30 + y, 0.35, -1.0), 0.004, 5, 0.001, y)
    a, b = np.array([0.05, 0.305, -0.001]), np.array([WING - 0.07, 0.765, -0.001])
    board(g, a, b, 0.070, 0.030, (0, 1, 0), limed(35, 0.35, -1.0), 0.004, 5, 0.001, 5.0)
    for y in (0.27, 0.80):
        tube(g.mat("iron"), [(-0.030, y, -0.021), (0.22, y, -0.021), (0.42, y, -0.021), (0.50, y, -0.021)], [0.019, 0.016, 0.010, 0.003], 6, S(0.13, 0.125, 0.12), ry=0.0030, up=(0, 0, 1))
        rod(g, (-0.032, y - 0.030, -0.014), (-0.032, y + 0.030, -0.014), 0.0105, None, 12, S(0.13, 0.125, 0.12), 0.002)
        for x in (0.07, 0.20, 0.33):
            screw(g, (x, y, -0.0235), (0, 0, -1), 0.0065, S(0.16, 0.15, 0.14))
        for x in [0.02 + gap * (i + 0.5) for i in range(n)]:
            for d in (-0.017, 0.017):
                screw(g, (x + d, y + d * 0.6, 0.0385), (0, 0, 1), 0.0042, S(0.24, 0.20, 0.17))
    # the latch at its free edge: a ring on the outside, the drop bar inside
    x = WING - 0.075
    ring = [(x + 0.030 * math.cos(t), 0.690 + 0.030 * math.sin(t), 0.047) for t in np.linspace(0, TAU, 18, endpoint=False)]
    tube(g, ring, 0.0045, 6, S(0.15, 0.145, 0.14), closed=True)
    box(g, (x, 0.722, 0.041), (0.044, 0.060, 0.006), 0.002, None, S(0.15, 0.145, 0.14))
    box(g, (WING - 0.055, 0.800, -0.026), (0.20, 0.026, 0.008), 0.002, None, S(0.15, 0.145, 0.14))
    # the snail somebody sawed out of a thin board and nailed on, on the side of the road
    s0 = len(g.v)
    slab(g.mat("painted"), [(-0.150, -0.050), (0.075, -0.052), (0.118, -0.030), (0.128, 0.012), (0.146, 0.062), (0.134, 0.066), (0.116, 0.028), (0.108, 0.066), (0.096, 0.064), (0.092, 0.016), (0.070, -0.006), (-0.06, -0.030)], 0.0, 0.011, lambda p: worn(S(0.80, 0.62, 0.30), 0.22 + 0.3 * smooth(0.1, 0.6, fbm(p, 22, 3))), 0.0016)
    slab(g, [(-0.022 + 0.082 * math.cos(t) * (1.0 - 0.03 * math.cos(t)), 0.034 + 0.080 * math.sin(t)) for t in np.linspace(0, TAU, 30, endpoint=False)], 0.011, 0.021, lambda p: worn(S(0.60, 0.25, 0.13), 0.18 + 0.3 * smooth(0.1, 0.6, fbm(p, 22, 4))), 0.0022)
    sp = [(-0.022 + math.cos(u) * r, 0.034 + math.sin(u) * r) for u, r in ((0.4 + i / 44 * TAU * 2.3, 0.066 * (1 - i / 47)) for i in range(45))]
    tube(g, [(x_, y_, 0.0225) for x_, y_ in sp], 0.0046, 5, S(0.90, 0.78, 0.52), ry=0.0018, up=(0, 0, 1), caps="flat")
    g.move(np.eye(3) * 1.12, (WING * 0.52, 0.525, 0.0385), s0)
    out.append(build("kapu", g, 42.0))
    # --- one picket of the fence
    g = Geo()
    picket(g, 0.0, 1.0, 0.092, 0.022, 2.0)
    out.append(build("karo", g, 42.0))
    # --- the letter box: green tin with a round lid, on its own little post, a snail painted on its door
    g = Geo()
    beam(g.mat("beam"), (0, -0.3, 0), (0, 1.06, 0), 0.080, 0.080, (1, 0, 0), 4.0, OAK, 4)
    board(g.mat("beam"), (0, 1.066, -0.17), (0, 1.066, 0.17), 0.22, 0.022, (1, 0, 0), wood_tone(OLD, 5.0) if callable(wood_tone) else OLD, 0.003, 2)
    green = lambda p, w=0.22: worn(mul(S(0.17, 0.32, 0.235), 0.92 + 0.14 * fbm(p, 7, 5)), w * (0.3 + 1.0 * max(0.0, fbm(p, 9, 6))) + 0.25 * smooth(1.13, 1.08, p[1]))
    W, H, D = 0.108, 0.125, 0.178
    prof = [(-W, 0.0), (W, 0.0), (W, H * 0.5), (W, H)] + [(W * math.cos(t), H + W * math.sin(t)) for t in np.linspace(0, math.pi, 13)[1:-1]] + [(-W, H), (-W, H * 0.5)]
    y0 = 1.079
    s0 = len(g.f)
    rows = [[(x_ * k, y0 + 0.003 + (y_ - 0.003) * (k if y_ > 0.1 else 1), z_) for x_, y_ in prof] for z_, k in ((-D + 0.004, 0.97), (-D, 1.0), (-D * 0.3, 1.0), (D * 0.4, 1.0), (D - 0.012, 1.0), (D - 0.006, 0.985))]
    loft(g.mat("lemez"), rows, lambda p, i, k: green(p), caps=(True, True))
    g.turn(s0, lambda q: (q[0], q[1] - y0 - 0.11, q[2] * 3.0 if abs(q[2]) > D * 0.95 else 0.0))
    # a rolled rim round its mouth, the door in it with a brass knob, the slot under a flap
    rim = [(x_ * 1.02, y0 + y_ * 1.01, D - 0.008) for x_, y_ in prof]
    tube(g, rim, 0.0062, 6, lambda i, j, p: green(p, 0.5), closed=True)
    door = [(x_ * 0.88, y0 + 0.010 + y_ * 0.90, D - 0.004) for x_, y_ in prof]
    s0 = len(g.f)
    loft(g, [door, [(a_, b_, D + 0.003) for a_, b_, _ in door], [(a_ * 0.97, y0 + 0.11 + (b_ - y0 - 0.11) * 0.97, D + 0.0045) for a_, b_, _ in door]], lambda p, i, k: worn(mul(S(0.17, 0.32, 0.235), 1.10), 0.12 + 0.35 * max(0.0, fbm(p, 9, 8))), caps=(False, True))
    g.turn(s0, (0, 0, 1))
    box(g, (0, y0 + 0.205, D + 0.008), (0.120, 0.022, 0.006), 0.002, rot((1, 0, 0), -0.22), lambda l, p: worn(mul(S(0.17, 0.32, 0.235), 0.85), 0.25))
    lathe(g.mat("steel"), [(0.0, 0.0), (0.006, 0.0), (0.005, 0.008), (0.0105, 0.013), (0.0095, 0.019), (0.0, 0.021)], 12, BRASS, (0.066, y0 + 0.055, D + 0.004), FACE_Z, close=False)
    painted_snail(S(0.86, 0.72, 0.40), S(0.88, 0.80, 0.62))(g, np.array([-0.004, y0 + 0.118, D + 0.0050]), np.array([1.0, 0, 0]), np.array([0, 1.0, 0]), np.array([0, 0, 1.0]), 0.175)
    # the red flag that says there is post
    g.mat("painted_steel")
    rod(g, (W + 0.002, y0 + 0.10, 0.03), (W + 0.010, y0 + 0.10, 0.03), 0.010, None, 12, S(0.55, 0.12, 0.08), 0.002)
    box(g, (W + 0.007, y0 + 0.165, 0.03), (0.004, 0.130, 0.013), 0.0012, None, S(0.62, 0.12, 0.08))
    box(g, (W + 0.007, y0 + 0.215, 0.058), (0.004, 0.040, 0.060), 0.0012, None, S(0.62, 0.12, 0.08))
    out.append(build("postalada", g, 45.0))
    return out


def pad_dio():
    """A bench of old planks: two sawn trunks carry the seat, two posts the back; the seat worn pale."""
    g = Geo()
    L = 1.72
    tone = lambda base, seed: (lambda q, x, p: mul(mix(base, S(0.66, 0.60, 0.50), 0.55 * smooth(0.75, 0.15, abs(p[0])) * smooth(-0.30, 0.25, fbm((p[0] * 2, p[1] * 5, p[2] * 5), 2, seed))), 0.86 + 0.22 * fbm((p[0] * 0.8, p[1] * 9, p[2] * 9), 2.0, seed)))
    for i, z in enumerate((-0.155, 0.0, 0.155)):
        d = 0.012 * math.sin(i * 5.1)
        board(g.mat("beam"), (-L / 2 + d, 0.452, z), (L / 2 + d * 0.5, 0.452, z), 0.148, 0.038, (0, 0, 1), tone(OLD, 3.0 + i), 0.007, 8, 0.0035, 2.0 + i)
    Rb = rot((1, 0, 0), -0.20)
    for i, y in enumerate((0.665, 0.825)):
        board(g, (-L / 2 + 0.03, y, -0.232 - 0.030 * i), (L / 2 - 0.02, y + 0.004, -0.232 - 0.030 * i), 0.132, 0.030, Rb @ np.array([0, 1.0, 0]), tone(OLD, 8.0 + i), 0.006, 8, 0.003, 7.0 + i)
    for s in (-1, 1):
        x = s * 0.62
        # a short log lying across under the seat, bark on it, its ends sawn
        ring = lambda t, k, p: mul(S(0.33, 0.255, 0.18), 0.78 + 0.45 * fbm((p[0] * 9, p[1] * 9, p[2] * 2.5), 2.2, s + 4))
        r_ = lambda t: 0.150 + 0.008 * math.sin(3 * t + s) + 0.005 * math.sin(7 * t)
        s0 = len(g.f)
        loops = [[(x + (r_(t) - e) * math.cos(t), 0.142 + (r_(t) - e) * math.sin(t) * 0.94, z) for t in np.linspace(0, TAU, 20, endpoint=False)] for z, e in ((-0.225, 0.012), (-0.216, 0.0), (-0.07, 0.0), (0.07, 0.0), (0.216, 0.0), (0.225, 0.012))]
        loft(g.mat("bark"), loops, lambda p, i, k: ring(0, 0, p))
        g.turn(s0, lambda q: (q[0] - x, q[1] - 0.142, 0))
        for z, d in ((-0.225, -1), (0.225, 1)):
            s0 = len(g.f)
            rows = [[(x + (r_(t) - 0.012) * k * math.cos(t), 0.142 + (r_(t) - 0.012) * k * math.sin(t) * 0.94, z + 0.0005 * d) for t in np.linspace(0, TAU, 20, endpoint=False)] for k in (1.0, 0.62, 0.30)]
            loft(g.mat("beam"), rows, lambda p, i, k: mul(S(0.62, 0.50, 0.36), (0.74, 1.0, 0.92)[i]), caps=(False, True))
            g.turn(s0, (0, 0, d))
        # saddle block between log and seat, the post for the back, bolts
        board(g.mat("beam"), (x, 0.355, -0.21), (x, 0.355, 0.21), 0.120, 0.150, (1, 0, 0), wood_col(OAK, 11.0 + s), 0.006, 3)
        board(g, (x, 0.300, -0.212), (x, 0.905, -0.288), 0.070, 0.042, (1, 0, 0), wood_col(OAK, 14.0 + s), 0.005, 4)
        for i, y in enumerate((0.665, 0.825)):
            screw(g.mat("iron"), (x, y + 0.002, -0.214 - 0.030 * i), (0, 0.2, 1), 0.0085, S(0.16, 0.15, 0.14))
        for z in (-0.155, 0.0, 0.155):
            screw(g.mat("iron"), (x, 0.4715, z), (0, 1, 0), 0.0085, S(0.16, 0.15, 0.14))
    return [build("pad_dio", g, 42.0)]


def wood_col(base, seed):
    return lambda q, x, p: mul(base, 0.84 + 0.26 * fbm((p[0] * 7, p[1] * 2.2, p[2] * 7), 2.0, seed))


def lampaoszlop():
    """An old station lamp by the gate: a cast iron post on a stone foot, a swan's neck, an enamel shade."""
    g = Geo()
    dark = lambda p: mul(S(0.085, 0.115, 0.095), 0.85 + 0.4 * fbm(p, 6, 3))
    s0 = len(g.f)
    q8 = [(0.155 * math.cos(t), 0.155 * math.sin(t)) for t in np.linspace(math.pi / 8, TAU + math.pi / 8, 8, endpoint=False)]
    loft(g.mat("ko"), [[(a, y, b) for a, b in [(u * k, v * k) for u, v in q8]] for y, k in ((-0.30, 1.0), (0.085, 1.0), (0.115, 0.86))], lambda p, i, k: mul(S(0.58, 0.555, 0.50), 0.85 + 0.24 * fbm(p, 7, 2)), caps=(False, True))
    g.turn(s0, lambda q: (q[0], (q[1] - 0.05) * 6 if q[1] > 0.11 else 0, q[2]))
    prof = [(0.0, 0.110), (0.095, 0.112), (0.098, 0.135), (0.086, 0.150), (0.072, 0.165), (0.066, 0.24), (0.060, 0.42), (0.068, 0.435), (0.070, 0.452), (0.060, 0.468), (0.043, 0.50), (0.039, 1.10), (0.036, 1.60), (0.045, 1.615), (0.047, 1.635), (0.038, 1.655), (0.031, 1.70), (0.027, 2.36), (0.040, 2.375), (0.042, 2.40), (0.030, 2.42), (0.022, 2.46), (0.0, 2.47)]
    lathe(g.mat("black"), prof, 18, lambda t, k, p: dark(p), close=False)
    # the neck, with a curl of iron in its bend
    neck = spline([(0, 2.44, 0), (0.0, 2.60, 0), (-0.06, 2.735, 0), (-0.20, 2.79, 0), (-0.34, 2.745, 0), (-0.42, 2.64, 0), (-0.42, 2.555, 0)], 26)
    tube(g, neck, np.interp(np.linspace(0, 1, 26), [0, 1], [0.0175, 0.0125]), 9, lambda i, j, p: dark(p), caps="flat")
    curl = [(-0.115 + math.cos(u) * r, 2.625 + math.sin(u) * r, 0) for u, r in ((2.45 - i / 30 * TAU * 1.35, 0.092 * (1 - i / 38)) for i in range(31))]
    tube(g, curl, 0.0062, 6, lambda i, j, p: dark(p), caps="flat")
    # the shade: green outside, white inside
    lathe(g.mat("glaze"), [(0.022, 2.575), (0.045, 2.565), (0.052, 2.540), (0.060, 2.515), (0.110, 2.485), (0.185, 2.440), (0.205, 2.418), (0.207, 2.408)], 28, lambda t, k, p: worn(mul(S(0.10, 0.225, 0.165), 0.95 + 0.12 * fbm(p, 5, 6)), 0.55 if k == 7 else 0.10 + 0.25 * max(0.0, fbm(p, 11, 7))), (-0.42, 0, 0), close=False)
    s0 = len(g.f)
    lathe(g, [(0.206, 2.409), (0.182, 2.434), (0.107, 2.478), (0.050, 2.505), (0.0, 2.506)], 28, S(0.86, 0.85, 0.79), (-0.42, 0, 0), close=False)
    g.turn(s0, lambda q: (-(q[0] + 0.42), -0.10, -q[2]))
    lathe(g.mat("black"), [(0.0, 2.508), (0.024, 2.506), (0.024, 2.462), (0.0, 2.460)], 12, S(0.07, 0.07, 0.07), (-0.42, 0, 0), close=False)
    b = Geo().mat("izzo")
    blob(b, (-0.42, 2.415, 0), (0.036, 0.046, 0.036), S(1.0, 0.86, 0.60), None, 14, 10, 0.0)
    # the switch box with its cable down the post
    box(g.mat("black"), (0.0, 1.36, 0.058), (0.075, 0.105, 0.045), 0.008, None, lambda l, p: mul(dark(p), 1.3))
    rod(g.mat("plastic"), (0.0, 1.365, 0.080), (0.0, 1.365, 0.094), 0.015, 0.012, 14, S(0.66, 0.62, 0.52), 0.003)
    tube(g.mat("rubber"), [(0.020, 1.41, 0.045), (0.026, 1.50, 0.040), (0.030, 1.62, 0.052), (0.028, 1.80, 0.030), (0.026, 2.34, 0.026)], 0.0048, 6, S(0.06, 0.06, 0.06), caps="flat")
    return [build("lampaoszlop", g, 40.0), build("lampa_izzo", b, 60.0)]


def cserepek():
    """A clay pot that has stood out for years: lime has come through its wall, moss grows on its shady side."""
    g = Geo()
    clay = lambda p: mix(mix(mul(S(0.62, 0.30, 0.17), 0.90 + 0.22 * fbm(p, 7, 3)), S(0.80, 0.68, 0.56), 0.62 * smooth(0.02, 0.34, fbm((p[0], p[1] * 2.2, p[2]), 9, 5)) * smooth(0.215, 0.10, p[1])),
                         S(0.27, 0.31, 0.13), 0.75 * smooth(0.02, 0.30, fbm(p, 13, 8) + 0.25 * -p[2] / 0.12) * smooth(0.12, 0.02, p[1]))
    lathe(g.mat("clay"), [(0.0, 0.020), (0.082, 0.020), (0.086, 0.024), (0.113, 0.160), (0.114, 0.163), (0.1255, 0.164), (0.128, 0.168), (0.1335, 0.212), (0.1310, 0.217), (0.1235, 0.217), (0.1200, 0.213), (0.1130, 0.165), (0.110, 0.160)], 32,
          lambda t, k, p: clay(p) if k < 8 else mul(clay(p), 0.72), close=False, rmod=lambda t, k: 0.0009 * math.sin(3 * t + k * 0.4))
    lathe(g, [(0.0, 0.004), (0.118, 0.004), (0.122, 0.006), (0.136, 0.028), (0.1355, 0.031), (0.1315, 0.031), (0.1175, 0.011), (0.0, 0.011)], 32, lambda t, k, p: mul(clay(p), 0.92), close=False)
    # earth, a little lower on one side, with crumbs and pebbles on it
    rnd = np.random.default_rng(6)
    s0 = len(g.f)
    lathe(g.mat("fold"), [(0.0, 0.196), (0.050, 0.197), (0.090, 0.194), (0.1175, 0.189), (0.1175, 0.176)], 24, lambda t, k, p: mul(S(0.20, 0.145, 0.10), 0.8 + 0.4 * fbm(p, 24, 2)), close=False, rmod=lambda t, k: 0.0)
    g.turn(s0, (0, 1, 0))
    for i in range(16):
        a, d = rnd.uniform(0, TAU), rnd.uniform(0.02, 0.105)
        q = rnd.uniform(0.003, 0.0075)
        blob(g.mat("fold" if i % 4 else "ko"), (math.cos(a) * d, 0.195 + q * 0.2, math.sin(a) * d), (q, q * 0.65, q * 0.85), S(0.20, 0.145, 0.10) if i % 4 else S(0.55, 0.53, 0.49), None, 7, 4, 0.25, seed=i)
    out = [build("cserep", g, 40.0)]
    for name, seed, red, heads in (("muskatli_a", 4, S(0.78, 0.055, 0.045), 7), ("muskatli_b", 9, S(0.86, 0.28, 0.36), 6)):
        g = Geo()
        geranium(g, (0, 0, 0), 0.165, 0.175, 40, heads, seed, red, 0.25)
        out.append(build(name, g, 60.0))
    return out


# --- the wing beside the map: the second sheet, the lower valley (assets/textures/terkep2.png)
WING_K = 0.68                                                 # smaller than the first
WING_W, WING_X = 1.30, -0.665                                 # the panel, and where its middle is from the hinge


def on_low(x, y, lift=0.0):
    """The place of a point of the second drawing on the wing, before it is turned towards us."""
    u, v = x / 1000 / PW, 1 - y / 1000 / PH
    return np.array([WING_X + (u - 0.5) * PW * WING_K, MID + (v - 0.5) * PH * WING_K, FRONT + relief(u, v) * 0.7 + lift])


def terkep2():
    """A smaller board hinged to the map's left post, with a post of its own and two boards over it for a roof.
    The hinge is the origin; it reaches to the left."""
    out, rnd = [], random.Random(77)
    g = Geo()
    x1 = WING_X - WING_W / 2 - 0.045                          # its own post
    beam(g.mat("beam"), (x1, -0.06, 0), (x1, 2.02, 0), 0.090, 0.090, (1, 0, 0), 5.3, OAK, 9, 0.004)
    for i in range(5):
        a = i * 1.27 + 0.6
        blob(g.mat("clay"), (x1 + math.cos(a) * 0.095, 0.010, math.sin(a) * 0.095), (rnd.uniform(0.042, 0.068), rnd.uniform(0.032, 0.050), rnd.uniform(0.042, 0.064)), lambda p, d, k=rnd.uniform(0.75, 1.1): mix(mul(S(0.52, 0.49, 0.43), k * (1 + 0.15 * fbm(p, 14, 3))), MOSS, 0.5 * smooth(0.0, 0.5, fbm(p, 11, 6))), ry(a), 12, 8, 0.24, seed=i + 0.4)
    # the boards, their frame
    y0, y1 = 0.925, 1.835
    a, b = WING_X - WING_W / 2, WING_X + WING_W / 2
    for i in range(6):
        w = (y1 - y0) / 6
        y = y0 + w * i
        beam(g.mat("beam"), (a, y + w / 2, 0), (b, y + w / 2, 0), w - 0.003, 0.0255, (0, 1, 0), i * 2.7 + 21.3, mul(S(0.56, 0.45, 0.32), rnd.uniform(0.92, 1.06)), 9, 0.0008)
        for x in (a + 0.03, b - 0.03):
            screw(g.mat("iron"), (x, y + w * 0.3, -0.0135), (0, 0, -1), 0.0045, iron((x, i, 0), 2))
    g.mat("beam")
    for x in (a + 0.20, b - 0.20):
        beam(g, (x, y0 + 0.02, -0.025), (x, y1 - 0.02, -0.025), 0.070, 0.024, (1, 0, 0), x * 5 + 2, OAK, 4)
    dark = S(0.33, 0.245, 0.165)
    for up, p, q in ((1, (a, y1 - 0.022, 0.0235), (b, y1 - 0.022, 0.0235)), (1, (a, y0 + 0.022, 0.0235), (b, y0 + 0.022, 0.0235)), (0, (a + 0.024, y0 + 0.045, 0.0235), (a + 0.024, y1 - 0.045, 0.0235)), (0, (b - 0.024, y0 + 0.045, 0.0235), (b - 0.024, y1 - 0.045, 0.0235))):
        beam(g, p, q, 0.047, 0.022, (0, 1, 0) if up else (1, 0, 0), p[1] * 3 + p[0], dark, 7, 0.0010)
    for x in (a + 0.024, b - 0.024):
        for y in (y0 + 0.022, y1 - 0.022):
            screw(g.mat("iron"), (x, y, 0.0345), (0, 0, 1), 0.0050, iron((x, y, 0), 3))
    # the brackets that hold it to its post, the strap hinges on the other side
    for y in (y0 + 0.17, y1 - 0.17):
        beam(g.mat("beam"), (x1, y, 0.0), (a + 0.10, y, -0.030), 0.045, 0.034, (0, 1, 0), y * 7, OAK, 2)
        p = np.array([b - 0.15, y, 0.0365])
        for k in range(2):
            screw(g.mat("iron"), (p[0] + 0.03 + k * 0.055, y, 0.0385), (0, 0, 1), 0.0048, iron((k, y, 0), 2))
        beam(g.mat("iron"), p, (0.012, y, 0.0365), 0.030, 0.0035, (0, 1, 0), y, S(0.17, 0.16, 0.155), 5, 0.0004)
        turned(g, (0.012, y - 0.024, 0.030), (0.012, y + 0.024, 0.030), [(0, 0.0075), (1, 0.0075)], 12, S(0.16, 0.15, 0.145))
    # two boards over it, leaning on a rail
    beam(g.mat("beam"), (x1 - 0.04, 2.010, 0), (-0.03, 2.010, 0), 0.052, 0.060, (0, 0, 1), 2.2, OAK, 6, 0.003)
    for q in (-1, 1):
        d = unit((0, -0.52, q * 0.86))
        for k in range(2):
            c = np.array([0, 2.060, 0]) + d * (0.075 + k * 0.118) + np.array([0, 0.007 - k * 0.013, 0])
            beam(g, c + (x1 - 0.075, 0, 0), c + (0.015, 0, 0), 0.135, 0.017, d, 4.7 * q + k * 2.9, mul(SHINGLE, 0.92 + 0.1 * k), 9, 0.003)
    out.append(build("terkep_szarny", g, 45.0))
    # the sheet, its tacks, and the thread's own little nail where the road comes down from home
    m = Geo().mat("terkep2")
    sticker(m, lambda u, v: tuple(on_low(u * 1700, (1 - v) * 950)), 60, 34, (0.0, 0.0, 1.0, 1.0))
    out.append(build("terkep_lap2", m, 80.0))
    n = Geo()
    for x, y in ((14, 14), (850, 12), (1686, 14), (14, 936), (850, 938), (1686, 936), LOW_PINS["ut"]):
        p = on_low(x, y)
        s = len(n.v)
        lathe(n.mat("steel"), [(0.0, 0.0), (0.0052, 0.0004), (0.0056, 0.0012), (0.0046, 0.0026), (0.0022, 0.0033), (0.0, 0.0035)], 14, S(0.72, 0.56, 0.24), close=False)
        n.move(FACE_Z, p, s)
    out.append(build("terkep_szeg2", n, 60.0))
    q = Geo()
    thread(q, on_low(*LOW_PINS["ut"], -0.006), on_low(*LOW_PINS["to"]), 0.012, 9.0)
    out.append(build("zsinor_to", q, 70.0))
    for name in LOW_PINS:
        p = on_low(*LOW_PINS[name])
        print("low pin", name, [round(float(c), 4) for c in p])
    p = on_low(400, 706)
    print("low ribbon", [round(float(c), 4) for c in p])
    return out


LOW_PINS = {"ut": (812, 50), "to": (800, 246)}
ALL = [terkep, terkep2, kapu, pad_dio, lampaoszlop, cserepek]


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    done = []
    for fn in ALL:
        if not ONLY or fn.__name__ in ONLY:
            done += fn()
    plain = ("terkep_lap", "terkep_uveg", "terkep_cetlik", "cetli_pince", "gombostu_piros", "gombostu_kek", "terkep_lap2", "terkep_szeg2")
    for o in done:
        if o.name in plain or o.name.startswith("zsinor") or o.name.endswith(("_izzo", "_parazs")):
            continue
        bake_ao([o], 0.85, 20, {"terkep_allvany": 0.30, "terkep_szarny": 0.30}.get(o.name, 0.2), 0.14)
    for o in done:
        print("part %-18s %6d tris  %s" % (o.name, tris(o), [m.name for m in o.data.materials]))
    export(OUT, done)
    print("exported", OUT)


if __name__ == "__main__":
    main()
