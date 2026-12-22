"""Csigaszedő: what stands about in the yard of the snail base, modelled in Blender and exported to one GLB.

  blender -b --factory-startup --python tools/blender/yard.py -- assets/props/yard.glb [part ...]

  terkep       terkep_allvany the stand under its shingle roof, terkep_lap the map (drawn by tools/terkep.py),
               terkep_cetlik the papers and pins on it, cetli_pince the page that turns up later;
               gombostu_piros and gombostu_kek, zsinor_szel, _erdo, _mocsar, _pince the thread to each place
  bogracs      the fire: its stones and logs, the tripod and the kettle; bogracs_parazs the embers
  tabor        szek_a and szek_b two folding chairs, dob the cable drum that is the table with what is on
               it, kreta_tabla the chalk board on its easel, tuskok sawn-off stumps to sit on
  kapu         kapufelfa the gate posts, kapu the gate (its hinge at the origin), postalada the letter box,
               karo one picket of the fence (one metre high, standing on y = 0)
  pad_dio      the bench under the walnut tree
  lampaoszlop  the lamp by the gate; its bulb is lampa_izzo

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
from plants import blob, moss  # noqa: E402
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


ALL = [terkep]


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    done = []
    for fn in ALL:
        if not ONLY or fn.__name__ in ONLY:
            done += fn()
    plain = ("terkep_lap", "terkep_uveg", "terkep_cetlik", "cetli_pince", "gombostu_piros", "gombostu_kek")
    for o in done:
        if o.name in plain or o.name.startswith("zsinor") or o.name.endswith(("_izzo", "_parazs")):
            continue
        bake_ao([o], 0.85, 20, {"terkep_allvany": 0.30}.get(o.name, 0.2), 0.14)
    for o in done:
        print("part %-18s %6d tris  %s" % (o.name, tris(o), [m.name for m in o.data.materials]))
    export(OUT, done)
    print("exported", OUT)


if __name__ == "__main__":
    main()
