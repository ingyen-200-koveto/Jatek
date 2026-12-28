"""W-SLOW, 88.8 FM, the slowest station in the valley, modelled in Blender and exported to one GLB.

  blender -b --factory-startup --python tools/blender/radio.py -- assets/props/radio.glb [part ...]

  radio           what always stands: the little house (its length along x, the studio window and the door towards
                  +z), the lower half of the mast at its -x end
  radio_szin      its siding, radio_disz its door: both pale, the game paints them;  radio_ablak  the panes of its
                  small windows (each lit or dark by itself);  radio_teto  the roof
  radio_uj        once it is on the air again: the board on the roof, the studio behind its big window, the upper
                  half of the mast with the aerials, the loudspeaker on the corner
  radio_uveg      the big pane;  radio_lampak  what glows: the bulbs round the board, ON AIR, the studio's lamp
  radio_jelzo     the red lamps on the mast;  radio_lemez  the record, turning about its own middle
  radio_regi      what it looked like before: boards over the window, the board fallen on the roof, half of the mast
                  in the grass

Materials are named as in scripts/gear.gd; the words come from tools/jelek.py. Metres, y up.
"""
import json
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy  # noqa: E402
import numpy as np  # noqa: E402
from epulet import Plane, Slope, rect  # noqa: E402
from hazak import FOOT, SKIRT, WH, WW, base, corners, cuts, doorway, opening, steps, window  # noqa: E402
from pics import sticker  # noqa: E402
from shapes import S, TAU, Geo, bake_ao, box, build, export, fbm, lathe, mix, mul, rod, rot, screw, smooth, spline, tris, tube, unit, worn  # noqa: E402
from usa import PAINT, bar, beadboard, caps, casing, clapboard, eaves, face, lath, louvers, paint, reveal, shingles, stick  # noqa: E402

ARGS = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
OUT = ARGS[0] if ARGS else "radio.glb"
ONLY = ARGS[1:]
SIGNS = json.load(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "jelek.json")))

HX, HZ = 2.75, 2.0                       # half its length and width
WALL, PITCH = 2.78, 0.62                 # where the roof lies on the long walls, how steep it is
RIDGE = WALL + HZ * PITCH
OVER, OUT_Z = 0.30, 0.32                 # the roof past the gables and past the walls
UNDER = 0.067
FLOOR = 0.20
DOOR = opening(-1.78, FLOOR, 0.80, 1.72)
SHOW = rect(-0.72, 0.80, 2.12, 1.98)     # the studio's window
P1, P2, P3, P4 = Plane((-HX, 0, 0), (0, 0, 1)), Plane((HX, 0, 0), (0, 0, -1)), Plane((0, 0, -HZ), (-1, 0, 0)), Plane((0, 0, HZ))
MAST = (-4.35, -0.55)                    # its middle on the ground
HALF, TOP = 7.30, 14.60                  # where it broke, how high it is
SPREAD, TIP = 0.62, 0.12                 # half its width at the foot and on top

RED = S(0.62, 0.12, 0.085)
WHITE = S(0.86, 0.85, 0.81)
GREEN = S(0.105, 0.185, 0.150)
RUST = S(0.40, 0.185, 0.095)
DEEP = S(0.215, 0.105, 0.065)
CEMENT = S(0.60, 0.585, 0.545)
IRON = S(0.18, 0.165, 0.15)
OLD = S(0.50, 0.44, 0.36)
BLACK = S(0.035, 0.035, 0.038)


def sign(name):
    x, y, w, h = SIGNS[name]
    W, H = SIGNS["_"]
    return (x / W, 1 - (y + h) / H, (x + w) / W, 1 - y / H), w / h


def painted(g, name, P, x, y, w, d=0.0, mat="jelek"):
    r, k = sign(name)
    h = w / k
    g.mat(mat)
    s0 = len(g.f)
    sticker(g, lambda u, v: P(x + (u - 0.5) * w, y + (v - 0.5) * h, d), 1, 1, r)
    g.turn(s0, P.n)


def slopes():
    W = 2 * (HX + OVER)
    ey = WALL - OUT_Z * PITCH
    d = np.array([0.0, RIDGE - ey, -(HZ + OUT_Z)])
    L = float(np.linalg.norm(d))
    return Slope((-HX - OVER, ey, HZ + OUT_Z), (1, 0, 0), d, W, L, 0.022), Slope((HX + OVER, ey, -HZ - OUT_Z), (-1, 0, 0), d * (1, 1, -1), W, L, 0.022)


# ------------------------------------------------------------------ the house

def radio():
    g, c, a, glass, t = Geo(), Geo(), Geo(), Geo(), Geo()
    trim = paint(PAINT, 31.0, 0.12, -9)
    low = paint(PAINT, 31.0, 0.16, 0.0)
    body = paint(PAINT, 33.0, 0.16, SKIRT)
    e = 0.012
    gab = [(-HZ + e, SKIRT), (HZ - e, SKIRT), (HZ - e, WALL - UNDER), (0.0, RIDGE - UNDER), (-HZ + e, WALL - UNDER)]
    # --- its two gables
    west, vent = opening(0.05, 0.98, WW, WH), opening(0.0, 2.98, 0.52, 0.42)
    clapboard(c, P1, gab, [west, vent], body, 0.108, 51)
    window(g, glass, P1, west, "a", 61, trim)
    casing(g, P1, vent, trim, w=0.070, head=0.085)
    louvers(g, P1, vent, trim, -0.020, 0.028, 0.060, -0.030)
    east = [opening(-0.92, 0.98, WW, WH), opening(0.92, 0.98, WW, WH)]
    clapboard(c, P2, gab, east, body, 0.108, 52)
    for i, o in enumerate(east):
        window(g, glass, P2, o, "a", 64 + i, trim)
    k = UNDER + 0.0575 * math.hypot(1, PITCH)
    for P in (P1, P2):
        for s in (-1, 1):
            lath(g.mat("fal"), P, (s * HZ, WALL - k), (0.0, RIDGE - k), 0.115, 0.0, 0.030, trim, 0.004, 0.6, cut=(-s * PITCH, -s * PITCH))
    base(g, P1, -HZ - 0.02, HZ + 0.02, low, 71)
    base(g, P2, -HZ - 0.02, HZ + 0.02, low, 72)
    # --- its back: two small windows, the electric meter
    back = [opening(-1.45, 1.12, 0.48, 0.58), opening(1.35, 1.12, 0.48, 0.58)]
    clapboard(c, P3, rect(-HX + e, SKIRT, HX - e, WALL - 0.17), back, body, 0.108, 53)
    for i, o in enumerate(back):
        window(g, glass, P3, o, "a", 67 + i, trim, small=True)
    base(g, P3, -HX - 0.02, HX + 0.02, low, 73)
    Q = P3.at(0.0, 1.50)
    box(g.mat("painted_steel"), Q(0, 0, 0.055), (0.26, 0.36, 0.11), 0.010, Q.M, worn(S(0.44, 0.47, 0.47), 0.2))
    lathe(g, [(0.0, 0.07), (0.075, 0.066), (0.092, 0.045), (0.096, 0.0)], 18, S(0.62, 0.64, 0.62), Q(0, 0.06, 0.11), Q.M @ rot((1, 0, 0), math.pi / 2), close=False)
    tube(g, [Q(0, 0.18, 0.05), Q(0, WALL - 1.50 - 0.12, 0.05)], 0.020, 8, worn(S(0.44, 0.47, 0.47), 0.2), caps="flat")
    # --- the front: the door on the left, the studio's window beside it
    clapboard(c, P4, rect(-HX + e, SKIRT, HX - e, WALL - 0.17), [DOOR, SHOW], body, 0.108, 54)
    doorway(g, P4, DOOR, trim, leaf=a, lcol=paint(S(0.92, 0.92, 0.91), 35.0, 0.10, FLOOR))
    reveal(g, P4, SHOW, trim, d1=-0.13)
    casing(g, P4, SHOW, trim, w=0.105, head=0.120)
    base(g, P4, -HX - 0.02, HX + 0.02, low, 74, [(DOOR[0][0] - 0.10, DOOR[1][0] + 0.10)])
    for P in (P3, P4):
        bar(g.mat("fal"), P, -HX, WALL - 0.21, HX, WALL - 0.085, 0.0, 0.030, trim)
    corners(g, trim, [(x, z, WALL - 0.19) for x in (-HX, HX) for z in (-HZ, HZ)])
    for P in (P1, P2):
        for s in (-1, 1):
            bar(g.mat("fal"), P, min(s * HZ, s * (HZ - 0.105)), WALL - 0.21, max(s * HZ, s * (HZ - 0.105)), WALL - UNDER - 0.02, 0.0, 0.032, trim)
    steps(g, P4.at((DOOR[0][0] + DOOR[1][0]) / 2, 0.0), 1.10, paint(S(0.47, 0.44, 0.39), 37.0, 0.0, -9), FLOOR, 0.44)
    # the box of the lamp over the door: whether it is lit is another matter
    box(g.mat("painted_steel"), P4(-1.78, 2.215, 0.060), (0.60, 0.235, 0.105), 0.010, P4.M, worn(S(0.13, 0.14, 0.14), 0.15))
    # --- the roof
    F, B = slopes()
    for i, P in enumerate((F, B)):
        shingles(t, P, 41 + i, moss=0.12 + 0.16 * i, tone=S(0.33, 0.35, 0.34))
    caps(t, F, B, 7, tone=S(0.33, 0.35, 0.34))
    eaves(t, F, B, trim, reach=OUT_Z * math.hypot(1, PITCH) + 0.035)
    # --- the mast's foot
    x, z = MAST
    box(g.mat("ko"), (x, 0.0, z), (1.86, 0.50, 1.86), 0.040, None, lambda l, p: mix(mul(CEMENT, 0.84 + 0.26 * fbm(p, 2.6, 3)), S(0.30, 0.34, 0.20), 0.6 * smooth(0.10, 0.55, fbm(p, 2.4, 4) + 0.8 * (0.12 - p[1]))))
    mast(g, 0.25, HALF, np.array([x, 0.0, z]), np.eye(3), 0.55)
    return [build("radio", g, 45.0), build("radio_szin", c, 45.0), build("radio_disz", a, 45.0), build("radio_ablak", glass, 30.0, recalc=False), build("radio_teto", t, 40.0)]


# ------------------------------------------------------------------ the mast

def half(y):
    return SPREAD + (TIP - SPREAD) * y / TOP


def mast(g, y0, y1, at, M, rust, broken=False):
    """A lattice of angle iron from y0 to y1, red and white by turns. at, M: where its foot is and how it lies."""
    at, M = np.asarray(at, float), np.asarray(M, float)

    def col(i, j, p):
        q = M.T @ (np.asarray(p) - at)
        c = mul(RED if int(q[1] / 1.825) % 2 == 0 else WHITE, 0.94 + 0.12 * fbm(p, 3.0, 5))
        r = smooth(0.0, 0.5, fbm(p, 1.6, 8) + 0.30 * fbm(p, 9.0, 2)) * rust
        return worn(mix(c, mix(RUST, DEEP, 0.5 * smooth(0.0, 0.5, fbm(p, 12, 3))), min(0.95, 1.4 * r)), 0.05)
    to = lambda x, y, z: M @ np.array([x, y, z]) + at
    corner = [(-1, -1), (1, -1), (1, 1), (-1, 1)]
    g.mat("painted_steel")
    n = max(2, int(round((y1 - y0) / 1.8)))
    for sx, sz in corner:
        P = []
        for i in range(n + 1):
            y = y0 + (y1 - y0) * i / n
            P.append(to(sx * half(y), y, sz * half(y)))
        tube(g, P, 0.030, 4, col, caps="flat", square=1.0)
    y, k = y0, 0
    while y < y1 - 0.12:
        h = half(y)
        step = min(max(1.15 * h * 2, 0.36), 0.86)
        yy = min(y + step, y1)
        hh = half(yy)
        for i in range(4):
            a, b = corner[i], corner[(i + 1) % 4]
            tube(g, [to(a[0] * h, y, a[1] * h), to(b[0] * h, y, b[1] * h)], 0.016, 4, col, caps="none", square=1.0)
            if (i + k) % 2:
                a, b = b, a
            tube(g, [to(a[0] * h, y, a[1] * h), to(b[0] * hh, yy, b[1] * hh)], 0.013, 4, col, caps="none", square=1.0)
        y, k = yy, k + 1
    if broken:                                   # what tore: four ends, each bent its own way
        for i, (sx, sz) in enumerate(corner):
            h = half(y0)
            p = np.array([sx * h, y0, sz * h])
            q = [p, p + (0.03 * sx, -0.12, 0.02 * sz), p + (0.10 * math.sin(i * 2.0), -0.22, 0.09 * math.cos(i * 1.3))]
            tube(g, [to(*w) for w in q], [0.030, 0.027, 0.014], 4, col, caps="flat", square=1.0)


def aerials(g, at, M, new):
    """What hangs on its upper half: a whip on the top and four bent rings, one over another."""
    at, M = np.asarray(at, float), np.asarray(M, float)
    to = lambda x, y, z: M @ np.array([x, y, z]) + at
    steel = lambda i, j, p: worn(mul(S(0.56, 0.58, 0.58), 0.9 + 0.2 * fbm(p, 6, 3)), 0.2) if new else mix(S(0.44, 0.40, 0.36), RUST, 0.6 * smooth(0.0, 0.5, fbm(p, 5, 3)))
    g.mat("painted_steel")
    tube(g, [to(0, TOP - 0.05, 0), to(0, TOP + 0.6, 0), to(0.0, TOP + 1.9, 0)], [0.022, 0.016, 0.006], 6, steel, caps="flat")
    tube(g, [to(-TIP, TOP, -TIP), to(TIP, TOP, -TIP), to(TIP, TOP, TIP), to(-TIP, TOP, TIP)], 0.022, 4, steel, closed=True, square=1.0)
    for i, y in enumerate((10.3, 11.2, 12.1, 13.0)):
        if not new and i == 1:
            continue
        h = half(y)
        o = h + 0.36
        tube(g, [to(h, y, 0), to(o - 0.14, y, 0)], 0.018, 6, steel, caps="flat")
        ring = [(o + math.cos(t) * 0.16, y + 0.10 * (t / TAU - 0.5), math.sin(t) * 0.16) for t in np.linspace(0.5, TAU - 0.5, 15)]
        tube(g, [to(*p) for p in ring], 0.014, 6, steel, caps="round")
        for t in (0.5, TAU - 0.5):
            p = np.array([o + math.cos(t) * 0.16, y + 0.10 * (t / TAU - 0.5), math.sin(t) * 0.16])
            tube(g, [to(*(p + (0, -0.11 * (t < 1), 0))), to(*(p + (0, 0.11 * (t > 1), 0)))], 0.012, 6, steel, caps="flat")


# ------------------------------------------------------------------ on the air

BOARD = (3.90, 1.16)                     # the board on the roof


def board_on_roof(g, P, new):
    """W-SLOW on six planks in a red frame; P: the middle of its lower edge, looking the way it looks."""
    w, h = BOARD
    cream = paint(S(0.86, 0.80, 0.63) if new else S(0.60, 0.56, 0.46), 43.0, 0.06 if new else 0.45, -9)
    red = paint(RED if new else S(0.42, 0.20, 0.16), 44.0, 0.08 if new else 0.45, -9)
    old = lambda p: mul(OLD, 0.85 + 0.25 * fbm((p[0] * 5, p[1] * 5, p[2]), 1.5, 4))
    n = 6
    for i in range(n):
        if not new and i == 4:                   # (one of them is only half there)
            bar(g.mat("fal"), P, -w / 2, h * i / n + 0.003, 0.35, h * (i + 1) / n - 0.003, -0.020, 0.006, cream, 0.004)
            continue
        bar(g.mat("fal"), P, -w / 2, h * i / n + 0.003, w / 2, h * (i + 1) / n - 0.003, -0.020, 0.006, cream, 0.004)
    for x0, y0, x1, y1 in ((-w / 2 - 0.07, -0.07, w / 2 + 0.07, 0.0), (-w / 2 - 0.07, h, w / 2 + 0.07, h + 0.07), (-w / 2 - 0.07, 0.0, -w / 2, h), (w / 2, 0.0, w / 2 + 0.07, h)):
        bar(g, P, x0, y0, x1, y1, -0.030, 0.050, red, 0.008)
    back = Plane(P(0, 0, -0.020), -P.x, P.y)
    beadboard(g, back, -w / 2, 0.0, w / 2, h, old, 0.19, 0.006, "beam", 1.0)
    for x in (-1.45, 0.0, 1.45):
        stick(g.mat("beam"), P(x, -0.02, -0.065), P(x, h + 0.02, -0.065), 0.075, 0.055, P.x, old, 0.006)
    painted(g, "radio", P, 0.0, h / 2, 3.50, 0.0068)


def bulbs():
    """Where they sit round the board: (along, up) on it."""
    w, h = BOARD
    out = []
    n, m = 17, 5
    for i in range(n):
        x = -w / 2 - 0.035 + (w + 0.07) * i / (n - 1)
        out += [(x, -0.035), (x, h + 0.035)]
    for i in range(1, m):
        y = -0.035 + (h + 0.07) * i / m
        out += [(-w / 2 - 0.035, y), (w / 2 + 0.035, y)]
    return out


ROOF_P = Plane((0.0, RIDGE + 0.17, 0.12))
DESK = 0.86                              # the desk's top
DEEP_D = -1.28                           # how far back the studio's wall is
TABLE = (1.34, -0.60)                    # the record player: along the front and back from it


def radio_uj():
    g = Geo()
    board_on_roof(g, ROOF_P, True)
    old = lambda p: mul(S(0.36, 0.33, 0.29), 0.85 + 0.25 * fbm((p[0] * 5, p[1] * 5, p[2]), 1.5, 4))
    for x in (-1.45, 0.0, 1.45):                 # its legs on the ridge and its props down the back of the roof
        stick(g.mat("beam"), (x, RIDGE - 0.02, 0.055), (x, RIDGE + 0.20, 0.055), 0.075, 0.055, (1, 0, 0), old, 0.004)
        z = -1.02
        stick(g, (x, RIDGE + 0.17 + 0.90, 0.03), (x, RIDGE + z * PITCH + 0.02, z), 0.060, 0.045, (1, 0, 0), old, 0.004)
    # --- the words under the eaves and on the gable that looks towards the town
    dark = paint(GREEN, 45.0, 0.06, -9)
    P = P4.at(0.70, 2.225)
    bar(g.mat("fal"), P, -1.45, -0.115, 1.45, 0.115, 0.0, 0.040, dark, 0.006)
    painted(g, "radio_al", P, 0.0, 0.0, 2.70, 0.0408)
    P = P2.at(0.0, 2.72)
    bar(g.mat("fal"), P, -0.86, -0.29, 0.86, 0.0, 0.034, 0.066, dark, 0.004)
    bar(g, P, -0.86, 0.0, 0.86, 0.29, 0.034, 0.066, dark, 0.004)
    cream = paint(S(0.84, 0.78, 0.60), 46.0, 0.10, -9)
    for x0, y0, x1, y1 in ((-0.90, -0.33, 0.90, -0.29), (-0.90, 0.29, 0.90, 0.33), (-0.90, -0.29, -0.86, 0.29), (0.86, -0.29, 0.90, 0.29)):
        bar(g, P, x0, y0, x1, y1, 0.0, 0.080, cream, 0.004)
    painted(g, "radio_szam", P, 0.0, 0.0, 1.52, 0.0668)
    # --- the frame of the studio's window, and what is behind it
    trim = paint(PAINT, 47.0, 0.08, -9)
    (x0, y0), (x1, y1) = SHOW[0], SHOW[2]
    for a, b, c_, d in ((x0, y0, x0 + 0.05, y1), (x1 - 0.05, y0, x1, y1), (x0 + 0.05, y1 - 0.05, x1 - 0.05, y1), (x0 + 0.05, y0, x1 - 0.05, y0 + 0.05)):
        bar(g.mat("painted"), P4, a, b, c_, d, -0.115, -0.060, trim, 0.004)
    for k in (1, 2):
        m = x0 + (x1 - x0) * k / 3
        bar(g, P4, m - 0.020, y0 + 0.05, m + 0.020, y1 - 0.05, -0.110, -0.065, trim, 0.004)
    studio(g)
    # --- the loudspeaker on the corner, for whoever walks along the road
    n = unit(np.array([0.50, -0.16, 0.85]))
    p = np.array([HX + 0.10, 2.42, HZ + 0.12])
    s = unit(np.cross(n, (0, 1, 0)))
    M = np.stack([s, n, np.cross(s, n)], axis=1)
    grey = lambda t, k, q: worn(mul(S(0.50, 0.54, 0.50) if k < 9 else S(0.30, 0.32, 0.30), 0.94 + 0.1 * fbm(q, 5, 2)), 0.12)
    lathe(g.mat("painted_steel"), [(0.0, -0.20), (0.060, -0.195), (0.068, -0.16), (0.068, -0.04), (0.040, -0.02), (0.046, 0.05), (0.075, 0.14), (0.130, 0.22), (0.205, 0.275), (0.212, 0.280), (0.202, 0.276), (0.126, 0.215), (0.070, 0.13), (0.036, 0.04), (0.0, 0.04)], 24, grey, p + n * 0.10, M, close=False)
    tube(g, [p + n * 0.02 - s * 0.09, p + n * 0.02 - s * 0.10 + (0, -0.12, -0.02), p + n * 0.02 + s * 0.10 + (0, -0.12, -0.02), p + n * 0.02 + s * 0.09], 0.010, 6, worn(IRON, 0.2), caps="flat")
    tube(g, [p + n * 0.02 + (0, -0.12, -0.02), (HX - 0.02, 2.28, HZ - 0.02)], 0.016, 7, worn(IRON, 0.2), caps="flat")
    # --- the mast is whole again, and a cable comes down it into the house
    x, z = MAST
    at = np.array([x, 0.0, z])
    mast(g, HALF, TOP, at, np.eye(3), 0.0)
    aerials(g, at, np.eye(3), True)
    for sx, sz in ((-1, -1), (1, -1), (1, 1), (-1, 1)):      # where the two halves are bolted together
        q = at + (sx * half(HALF), HALF, sz * half(HALF))
        box(g.mat("painted_steel"), q, (0.085, 0.30, 0.085), 0.004, None, worn(S(0.56, 0.58, 0.58), 0.15))
        for y in (-0.09, 0.09):
            screw(g.mat("iron"), q + (0, y, 0.0425 * sz), (0, 0, sz), 0.012, IRON)
    h = half(13.0)
    line = [at + (half(y) + 0.02, y, 0.05) for y in (13.0, 10.0, 7.0, 4.0, 3.05)]
    P = [at + (h + 0.02, 13.0, 0.05)] + line[1:]
    end = np.array([-HX - 0.03, 2.55, 0.62])
    sag = [P[-1] + (end - P[-1]) * t + (0, -0.16 * math.sin(math.pi * t), 0) for t in np.linspace(0.12, 1.0, 9)]
    tube(g.mat("rubber"), P + sag, 0.016, 6, S(0.05, 0.05, 0.055), caps="flat")
    pane = Geo()
    s0 = len(pane.f)
    pane.mat("jar").face([pane.vert(P4(a, b, -0.088), (0.74, 0.82, 0.80, 0.09)) for a, b in rect(x0 + 0.04, y0 + 0.04, x1 - 0.04, y1 - 0.04)], [(a, b) for a, b in rect(x0, y0, x1, y1)])
    pane.turn(s0, P4.n)
    return [build("radio_uj", g, 42.0), build("radio_uveg", pane, 30.0, recalc=False)]


def studio(g):
    """The room one sees through the window: foam on its walls, the desk, the microphone somebody has left on."""
    (x0, y0), (x1, y1) = SHOW[0], SHOW[2]
    a0, a1, b0, b1, d0, d1 = x0 - 0.10, x1 + 0.10, 0.62, 2.16, -0.13, DEEP_D
    wood = lambda p: worn(mul(S(0.50, 0.33, 0.19), 0.86 + 0.22 * fbm((p[0] * 2, p[1] * 9, p[2] * 2), 1.6, 3)), 0.0)
    walls = ([(a0, b0, d0), (a0, b0, d1), (a0, b1, d1), (a0, b1, d0)], (1, 0, 0), (2, 1)), ([(a1, b0, d0), (a1, b0, d1), (a1, b1, d1), (a1, b1, d0)], (-1, 0, 0), (2, 1)), \
            ([(a0, b1, d0), (a1, b1, d0), (a1, b1, d1), (a0, b1, d1)], (0, -1, 0), (0, 2)), ([(a0, b0, d0), (a1, b0, d0), (a1, b0, d1), (a0, b0, d1)], (0, 1, 0), (0, 2)), \
            ([(a0, b0, d1), (a1, b0, d1), (a1, b1, d1), (a0, b1, d1)], (0, 0, 1), (0, 1))
    for i, (q, out, uv) in enumerate(walls):
        face(g.mat("painted"), P4, q, out, S(0.52, 0.44, 0.32) if i < 2 else S(0.62, 0.58, 0.50) if i == 2 else S(0.20, 0.13, 0.10), uv=uv)
    # the foam: wedges, each row lying across the one before it
    foam = lambda p: mul(S(0.36, 0.085, 0.085), 0.92 + 0.12 * fbm(p, 9, 2))
    nx, ny = 20, 6
    fx, fy = (a1 - a0) / nx, (1.50 - 0.86) / ny
    g.mat("canvas")
    for i in range(nx):
        for j in range(ny):
            x, y = a0 + i * fx, 0.88 + j * fy
            up = (i + j) % 2
            A = [(x, y), (x + fx, y), (x + fx, y + fy), (x, y + fy)]
            m = [(x + fx / 2, y), (x + fx / 2, y + fy)] if up else [(x, y + fy / 2), (x + fx, y + fy / 2)]
            T = [g.vert(P4(*q, d1 + 0.075), mul(foam(P4(*q, 0)), 1.25)) for q in m]
            V = [g.vert(P4(*q, d1 + 0.004), mul(foam(P4(*q, 0)), 0.45)) for q in A]
            s0 = len(g.f)
            quads = ((V[0], T[0], T[1], V[3]), (T[0], V[1], V[2], T[1])) if up else ((V[0], V[1], T[1], T[0]), (T[0], T[1], V[2], V[3]))
            ends = ((V[0], V[1], T[0]), (V[2], V[3], T[1])) if up else ((V[1], V[2], T[1]), (V[3], V[0], T[0]))
            for q in quads + ends:
                g.face(q, [(0, 0), (fx, 0), (fx, fy), (0, fy)][:len(q)])
            g.turn(s0, P4.n)
            for k in range(s0, len(g.f)):
                g.set[k] = True
    # a shelf over it, full of records, and the clock that is five minutes slow
    box(g.mat("wood"), P4((a0 + a1) / 2, 1.555, d1 + 0.165), (a1 - a0, 0.026, 0.33), 0.003, P4.M, lambda l, p: wood(p))
    rnd = np.random.default_rng(88)
    x = a0 + 0.05
    while x < a1 - 0.08:
        if 0.30 < x < 0.62:                      # the clock stands there
            x = 0.64
            continue
        w = rnd.uniform(0.006, 0.013)
        tone = [S(0.62, 0.16, 0.10), S(0.82, 0.62, 0.20), S(0.16, 0.34, 0.42), S(0.84, 0.80, 0.70), S(0.20, 0.34, 0.20), S(0.10, 0.10, 0.12), S(0.70, 0.36, 0.16), S(0.42, 0.24, 0.40)][rnd.integers(0, 8)]
        lean = rnd.normal(0, 0.012)
        h = rnd.uniform(0.300, 0.312)
        box(g.mat("card"), P4(x + w / 2, 1.569 + h / 2, d1 + 0.175 + rnd.uniform(-0.012, 0.012)), (w, h, 0.305), 0.0008, P4.M @ rot((0, 0, 1), lean), mul(tone, rnd.uniform(0.8, 1.1)))
        x += w + rnd.uniform(0.0008, 0.003) + (0.05 if rnd.random() < 0.05 else 0.0)
    c = P4(0.46, 1.72, d1 + 0.16)
    M = rot((1, 0, 0), math.pi / 2)
    lathe(g.mat("painted_steel"), [(0.0, -0.03), (0.135, -0.03), (0.145, -0.01), (0.145, 0.018), (0.132, 0.024), (0.128, 0.012), (0.0, 0.012)], 28, lambda t, k, p: S(0.90, 0.88, 0.80) if k >= 5 else worn(S(0.55, 0.14, 0.10), 0.1), c, M, close=False)
    for k in range(12):
        t = TAU * k / 12
        box(g.mat("painted"), c + (math.sin(t) * 0.108, math.cos(t) * 0.108, 0.0135), (0.006, 0.020 if k % 3 == 0 else 0.011, 0.002), 0.0, rot((0, 0, 1), -t), BLACK)
    for t, L, w in ((TAU * (9.0 + 55 / 60) / 12, 0.062, 0.009), (TAU * 55 / 60, 0.096, 0.006)):
        box(g, c + (math.sin(t) * L / 2, math.cos(t) * L / 2, 0.016), (w, L, 0.002), 0.0, rot((0, 0, 1), -t), BLACK)
    # --- the desk
    box(g.mat("wood"), P4((a0 + a1) / 2, DESK - 0.022, -0.56), (a1 - a0, 0.044, 0.66), 0.005, P4.M, lambda l, p: wood(p))
    # the mixing desk: a sloping face with its knobs and sliders, two dials
    P = Plane(P4(-0.74, DESK, -0.36), (1, 0, 0), unit(np.array([0, 0.34, -1.0])))
    steel = lambda l, p: worn(S(0.23, 0.24, 0.25), 0.08)
    w, h = 0.74, 0.40
    s0 = len(g.f)
    g.mat("painted_steel")
    A = [P(0, 0, 0.045), P(w, 0, 0.045), P(w, h, 0.045), P(0, h, 0.045)]
    D = [np.array([p[0], DESK, p[2]]) for p in A]
    ids = [g.vert(p, S(0.23, 0.24, 0.25)) for p in A]
    g.face(ids, [(0, 0), (w, 0), (w, h), (0, h)])
    g.turn(s0, P.n)
    for i in range(4):
        j = (i + 1) % 4
        s0 = len(g.f)
        g.face([g.vert(p, S(0.42, 0.27, 0.15)) for p in (D[i], D[j], A[j], A[i])], [(0, 0), (0.4, 0), (0.4, 0.1), (0, 0.1)])
        g.turn(s0, (A[i] + A[j]) / 2 - sum(A) / 4)
    tones = (S(0.72, 0.16, 0.10), S(0.86, 0.82, 0.70), S(0.86, 0.82, 0.70), S(0.22, 0.42, 0.52))
    for i in range(11):
        for j in range(3):
            u = P.at(0.045 + i * 0.048, 0.225 + j * 0.055, 0.045)
            lathe(g.mat("painted"), [(0.0125, 0.0), (0.0110, 0.016), (0.0, 0.017)], 7, tones[(j + (i > 7)) % 4], u.o, np.stack([u.x, u.n, np.cross(u.x, u.n)], axis=1), close=False)
        box(g.mat("painted"), P(0.045 + i * 0.048, 0.110, 0.0456), (0.007, 0.150, 0.001), 0.0, P.M, BLACK)
        box(g, P(0.045 + i * 0.048, 0.060 + 0.10 * (0.5 + 0.5 * math.sin(i * 1.9 + 0.6)), 0.054), (0.024, 0.014, 0.016), 0.002, P.M, S(0.88, 0.86, 0.80))
    for k in range(2):
        box(g.mat("painted_steel"), P(0.655, 0.12 + k * 0.17, 0.052), (0.140, 0.120, 0.016), 0.004, P.M, steel)
    # the record player; the record itself turns
    x, d = TABLE
    box(g.mat("wood"), P4(x, DESK + 0.036, d), (0.46, 0.072, 0.38), 0.006, P4.M, lambda l, p: wood(p))
    lathe(g.mat("painted_steel"), [(0.0, 0.072), (0.152, 0.072), (0.156, 0.078), (0.152, 0.086), (0.0, 0.086)], 32, worn(S(0.60, 0.61, 0.60), 0.1), P4(x - 0.045, DESK, d), close=False)
    lathe(g, [(0.0, 0.072), (0.030, 0.072), (0.030, 0.105), (0.018, 0.115), (0.0, 0.115)], 14, S(0.58, 0.59, 0.58), P4(x + 0.175, DESK, d - 0.125), close=False)
    tube(g, spline([P4(x + 0.175, DESK + 0.112, d - 0.125), P4(x + 0.170, DESK + 0.118, d - 0.02), P4(x + 0.120, DESK + 0.112, d + 0.075), P4(x + 0.065, DESK + 0.102, d + 0.095)], 14), 0.0055, 7, S(0.66, 0.67, 0.66), caps="flat")
    box(g.mat("painted"), P4(x + 0.058, DESK + 0.098, d + 0.097), (0.034, 0.014, 0.016), 0.002, P4.M @ rot((0, 1, 0), 0.25), BLACK)
    # a big old microphone on a heavy foot, in the middle; whoever talks into it sits to the right of it
    m = P4(0.46, DESK, -0.40)
    chrome = lambda t, k, p: worn(mul(S(0.66, 0.67, 0.67), 0.92 + 0.1 * fbm(p, 20, 1)), 0.05)
    lathe(g.mat("painted_steel"), [(0.0, 0.0), (0.068, 0.0), (0.070, 0.008), (0.060, 0.016), (0.020, 0.026), (0.010, 0.034), (0.009, 0.100), (0.0, 0.100)], 22, chrome, m, close=False)
    tube(g, [m + (-0.050, 0.150, 0), m + (-0.050, 0.110, 0), m + (0.050, 0.110, 0), m + (0.050, 0.150, 0)], 0.006, 7, S(0.62, 0.63, 0.63), caps="flat")
    T = rot((1, 0, 0), 0.22)
    lathe(g, [(0.0, -0.066), (0.026, -0.062), (0.040, -0.045), (0.044, -0.020), (0.044, 0.028), (0.038, 0.056), (0.022, 0.072), (0.0, 0.076)], 20, lambda t, k, p: chrome(t, k, p), m + (0, 0.160, 0), T, close=False, sz=0.78)
    for k in range(9):
        t = -1.05 + 2.1 * k / 8
        for back in (0, math.pi):
            rib = [T @ np.array([math.sin(t + back) * 0.0455 * q, y, math.cos(t + back) * 0.0455 * 0.79 * q]) + m + (0, 0.160, 0) for y, q in ((-0.044, 0.92), (0.0, 1.0), (0.044, 0.93), (0.064, 0.70))]
            tube(g, rib, 0.0026, 4, S(0.30, 0.31, 0.32), caps="none")
    tube(g, [T @ np.array([math.cos(t) * 0.0470, 0.004, math.sin(t) * 0.0470 * 0.80]) + m + (0, 0.160, 0) for t in np.linspace(0, TAU, 24, endpoint=False)], 0.0050, 5, S(0.60, 0.15, 0.10), closed=True)
    # headphones on the corner of the desk, a mug, the papers with the news on them
    q = P4(0.04, DESK, -0.46)
    band = [q + (math.cos(t) * 0.085, 0.035 + math.sin(t) * 0.095 * 0.30, math.sin(t) * 0.090) for t in np.linspace(0.0, math.pi, 15)]
    tube(g.mat("rubber"), band, 0.007, 7, BLACK, ry=0.012, caps="round")
    for s in (-1, 1):
        lathe(g, [(0.0, 0.0), (0.036, 0.0), (0.042, 0.010), (0.042, 0.026), (0.030, 0.034), (0.0, 0.034)], 16, BLACK, q + (s * 0.085, 0.002, 0.012), rot((0, 0, 1), s * 0.3), close=False)
    lathe(g.mat("glaze"), [(0.0, 0.0), (0.034, 0.0), (0.038, 0.004), (0.038, 0.088), (0.036, 0.090), (0.034, 0.086), (0.034, 0.010), (0.0, 0.010)], 18, lambda t, k, p: S(0.86, 0.84, 0.76) if k > 2 else S(0.62, 0.14, 0.10), P4(0.27, DESK, -0.30), close=False)
    tube(g, [P4(0.27 + 0.036, DESK + 0.020, -0.30), P4(0.27 + 0.064, DESK + 0.030, -0.30), P4(0.27 + 0.066, DESK + 0.058, -0.30), P4(0.27 + 0.037, DESK + 0.070, -0.30)], 0.0055, 6, S(0.62, 0.14, 0.10), caps="flat")
    for k in range(4):
        box(g.mat("card"), P4(0.31 + 0.012 * k, DESK + 0.002 + 0.0022 * k, -0.62 + 0.01 * k), (0.21, 0.002, 0.28), 0.0004, P4.M @ rot((0, 1, 0), 0.20 - 0.16 * k), mul(S(0.90, 0.88, 0.80), 1.0 - 0.03 * k))
    # the lamp's shade over all of it
    c = P4(0.46, 1.98, -0.52)
    tube(g.mat("black"), [c, c + (0, 0.20, 0)], 0.004, 5, BLACK, caps="flat")
    lathe(g.mat("painted_steel"), [(0.018, 0.045), (0.030, 0.035), (0.050, 0.0), (0.150, -0.060), (0.155, -0.068), (0.148, -0.066), (0.045, -0.008)], 22, lambda t, k, p: worn(S(0.14, 0.24, 0.19), 0.1) if k < 4 else S(0.88, 0.86, 0.80), c, close=False)


def radio_lampak():
    g = Geo()
    for x, y in bulbs():
        p = ROOF_P(x, y, 0.050)
        lathe(g.mat("izzo"), [(0.012, 0.0), (0.024, 0.016), (0.026, 0.028), (0.017, 0.044), (0.0, 0.050)], 8, S(1.0, 0.88, 0.66), p, rot((1, 0, 0), math.pi / 2), close=False)
    painted(g, "adas", P4, -1.78, 2.215, 0.545, 0.1140, "jelek_fel")
    c = P4(0.46, 1.98, -0.52)
    lathe(g.mat("izzo"), [(0.0, -0.075), (0.022, -0.066), (0.030, -0.045), (0.022, -0.020), (0.0, -0.012)], 12, S(1.0, 0.90, 0.72), c, close=False)
    P = Plane(P4(-0.74, DESK, -0.36), (1, 0, 0), unit(np.array([0, 0.34, -1.0])))
    for k in range(2):                           # the dials of the mixing desk
        s0 = len(g.f)
        g.mat("feny").face([g.vert(P(0.655 + a, 0.12 + k * 0.17 + b, 0.0605), S(1.0, 0.86, 0.60)) for a, b in rect(-0.055, -0.038, 0.055, 0.044)], [(0, 0), (1, 0), (1, 1), (0, 1)])
        g.turn(s0, P.n)
        t = 0.5 - 0.9 * k
        box(g.mat("black"), P(0.655 + math.sin(t) * 0.030, 0.12 + k * 0.17 - 0.030 + math.cos(t) * 0.032, 0.0615), (0.003, 0.064, 0.001), 0.0, P.M @ rot((0, 0, 1), -t), BLACK)
    return [build("radio_lampak", g, 60.0)]


def radio_jelzo():
    g = Geo()
    x, z = MAST
    lathe(g.mat("jelzo"), [(0.030, TOP + 0.02), (0.046, TOP + 0.04), (0.046, TOP + 0.10), (0.030, TOP + 0.14), (0.0, TOP + 0.15)], 12, S(1.0, 0.1, 0.06), (x + TIP, 0, z + TIP), close=False)
    for s in (-1, 1):
        h = half(HALF + 0.35)
        lathe(g, [(0.026, 0.0), (0.040, 0.02), (0.040, 0.07), (0.026, 0.10), (0.0, 0.11)], 12, S(1.0, 0.1, 0.06), (x + s * (h + 0.05), HALF + 0.35, z + s * (h + 0.05)), close=False)
    return [build("radio_jelzo", g, 60.0)]


def radio_lemez():
    g = Geo()
    lathe(g.mat("glaze"), [(0.052, 0.0032), (0.148, 0.0032), (0.150, 0.0016), (0.148, 0.0)], 40, lambda t, k, p: mul(BLACK, 1.0 + 0.6 * max(0.0, math.cos(2 * t)) ** 8), close=False)
    lathe(g.mat("painted"), [(0.0, 0.0036), (0.052, 0.0036), (0.052, 0.0)], 24, lambda t, k, p: S(0.70, 0.15, 0.10) if math.sin(t) > -0.2 else S(0.86, 0.80, 0.62), close=False)
    rod(g.mat("painted_steel"), (0, 0.0, 0), (0, 0.012, 0), 0.0035, None, 7, S(0.66, 0.67, 0.66))
    return [build("radio_lemez", g, 45.0)]


# ------------------------------------------------------------------ before that

def radio_regi():
    g = Geo()
    F, _ = slopes()
    # the board lies on the roof as it fell, its letters towards the sky
    t = 0.16
    x = F.x * math.cos(t) + F.y * math.sin(t)
    y = -F.x * math.sin(t) + F.y * math.cos(t)
    board_on_roof(g, Plane(F(F.W / 2 + 0.42, 0.46, 0.115), x, y), False)
    old = lambda p: mul(S(0.36, 0.33, 0.29), 0.85 + 0.25 * fbm((p[0] * 5, p[1] * 5, p[2]), 1.5, 4))
    for i, x in enumerate((-1.45, 0.0, 1.45)):
        stick(g.mat("beam"), (x, RIDGE - 0.02, 0.055), (x + 0.02 * i, RIDGE + (0.34, 0.16, 0.52)[i], 0.055 + 0.05 * i), 0.075, 0.055, (1, 0, 0), old, 0.004)
    # what the window is shut with
    (x0, y0), (x1, y1) = SHOW[0], SHOW[2]
    face(g.mat("painted"), P4, [(x0, y0, -0.12), (x1, y0, -0.12), (x1, y1, -0.12), (x0, y1, -0.12)], (0, 0, 1), S(0.030, 0.027, 0.024))
    for i, (yy, k, a, b) in enumerate(((0.92, 0.012, x0 - 0.13, x1 + 0.10), (1.17, -0.020, x0 - 0.08, x1 + 0.15), (1.41, 0.030, x0 - 0.16, x1 + 0.06), (1.65, -0.008, x0 - 0.10, x1 + 0.12), (1.88, 0.045, x0 - 0.05, x1 - 0.55))):
        p, q = P4(a, yy - k, 0.058), P4(b, yy + k, 0.058)
        tone = (S(0.52, 0.45, 0.36), S(0.46, 0.40, 0.33), S(0.56, 0.47, 0.35), S(0.49, 0.42, 0.34), S(0.44, 0.38, 0.31))[i]
        stick(g.mat("beam"), p, q, 0.175, 0.024, (0, 1, 0), lambda p_, c=tone: mul(c, 0.84 + 0.26 * fbm((p_[0] * 1.5, p_[1] * 12, i), 1.4, i)), 0.003)
        for u in (0.035, 0.965):
            w = p + (q - p) * u
            for dy in (-0.045, 0.045):
                screw(g.mat("iron"), w + (0, dy, 0.012), P4.n, 0.008, S(0.25, 0.18, 0.13))
    stick(g.mat("beam"), P4(x0 + 0.10, y0 + 0.02, 0.084), P4(x1 - 0.30, y1 - 0.06, 0.084), 0.165, 0.024, (0, 1, 0), lambda p_: mul(S(0.55, 0.46, 0.35), 0.84 + 0.26 * fbm((p_[0] * 1.5, p_[1] * 12, 2), 1.4, 9)), 0.003)
    # and the door: one board across it
    stick(g, P4(-2.30, 0.98, 0.058), P4(-1.26, 1.24, 0.058), 0.165, 0.024, (0, 1, 0), lambda p_: mul(S(0.50, 0.43, 0.34), 0.84 + 0.26 * fbm((p_[0] * 1.5, p_[1] * 12, 3), 1.4, 5)), 0.003)
    painted(g, "adas", P4, -1.78, 2.215, 0.545, 0.1140, "jelek")
    # the upper half of the mast in the grass beside the house
    x, z = MAST
    fall = unit(np.array([-0.20, (half(TOP) - half(HALF)) / (TOP - HALF), 1.0]))
    side = unit(np.cross(fall, (0, 1, 0)))
    M = np.stack([side, fall, np.cross(side, fall)], axis=1)
    foot = np.array([x - 0.15, half(HALF) + 0.02, z + 1.55])
    at = foot - fall * HALF
    mast(g, HALF, TOP, at, M, 1.0, True)
    aerials(g, at, M, False)
    # what is left of its legs up there
    for i, (sx, sz) in enumerate(((-1, -1), (1, -1), (1, 1), (-1, 1))):
        p = np.array([x + sx * half(HALF), HALF, z + sz * half(HALF)])
        tube(g.mat("painted_steel"), [p, p + (0.02, 0.10, 0.05), p + (0.03 * sx, 0.18, 0.16 + 0.04 * i)], [0.030, 0.026, 0.012], 4, lambda a, b, q: mix(RUST, DEEP, 0.4), caps="flat", square=1.0)
    return [build("radio_regi", g, 42.0)]


ALL = [radio, radio_uj, radio_lampak, radio_jelzo, radio_lemez, radio_regi]
AO = {"radio": 0.35, "radio_szin": 0.25, "radio_teto": 0.25, "radio_uj": 0.30, "radio_regi": 0.30, "radio_disz": 0.10}


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    done = []
    for fn in ALL:
        if not ONLY or fn.__name__ in ONLY:
            done += fn()
    for o in done:
        if o.name in AO:
            bake_ao([o], 0.85, 16, AO[o.name], 0.16)
    for o in done:
        print("part %-14s %6d tris  %s" % (o.name, tris(o), [m.name for m in o.data.materials]))
    export(OUT, done)
    print("exported", OUT)


if __name__ == "__main__":
    main()
