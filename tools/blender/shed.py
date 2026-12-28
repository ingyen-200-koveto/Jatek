"""Csigaszedő: the shed at the snail base and everything that always hangs or stands in it, modelled
in Blender and exported to one GLB. (What the team buys is hung up by scripts/world_base.gd.)

  blender -b --factory-startup --python tools/blender/shed.py -- assets/props/shed.glb [part ...]

  feszer_vaz      posts, plates, rafters, knee braces, the shelf and its brackets
  feszer_kint     weathered boards on the outside, feszer_fal the painted lining inside (back wall),
  feszer_oldal    the plain lining of the side walls with the window
  feszer_padlo    the floor, feszer_deszkazat the roof boards under the tin
  pad             the workbench with its vice and what lies on it
  szerszamfal     the panel with the hand tools over the bench
  kerti           spade, fork, broom, hose, watering can and straw hat along the left wall
  polcon          what stands on the shelf; uvegek the glass
  kampok          brackets, peg rail and boot rack for the gear
  cedula          a price tag on a string; fuggolampa the lamp over the middle of the floor,
                  falilampa the one over the bench; cegtabla and muhelytabla the painted boards
  ladak, farakas, tonk, talicska   crates, the wood pile, the chopping block and the wheelbarrow in the yard

The shed's own space: x right, y up, z towards the yard; the middle of its floor area is the origin
at ground level. Materials are named as in gear.py.
"""
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy  # noqa: E402
import numpy as np  # noqa: E402
from mathutils.geometry import tessellate_polygon  # noqa: E402
from mathutils import Vector  # noqa: E402
from shapes import TAU, Geo, S, bake_ao, board, box, build, export, fbm, lathe, mix, mul, rod, rot, screw, smooth, spline, tris, tube, turned, unit, worn  # noqa: E402

ARGS = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
OUT = ARGS[0] if ARGS else "shed.glb"
ONLY = ARGS[1:]

W, D = 6.2, 3.4                        # outside size
IN_X, IN_Z = 2.99, -1.59               # the faces of the side linings (+-) and of the back lining
FLOOR = 0.12
TOP = 2.50                             # top of the walls
RAIL_Y, TOOL_Y = 1.66, 1.86            # where the containers and the tools hang
PEG_Y = 1.66                           # the clothes' pegs on the right wall
SHELF = 2.10
WIN = (-0.46, 0.36, 1.12, 1.92)        # the window in the left wall: z from, to, y from, to
BENCH = (0.36, 2.86)                   # the bench, x from and to
BENCH_Y, BENCH_Z = 0.86, -1.20         # its top and its middle

WOOD = S(0.50, 0.425, 0.335)
GREY = S(0.47, 0.42, 0.36)
CREAM = S(0.77, 0.75, 0.63)
STEEL = S(0.60, 0.61, 0.63)
IRON = S(0.20, 0.19, 0.18)


def steel(p, seed=0.0, k=1.0):
    return mix(mul(STEEL, k * (1 + 0.10 * fbm(p, 40, seed))), S(0.40, 0.27, 0.17), 0.55 * smooth(0.18, 0.7, fbm(p, 26, seed + 5)))


def iron(p, seed=0.0):
    return mix(mul(IRON, 1 + 0.2 * fbm(p, 30, seed)), S(0.33, 0.19, 0.11), 0.5 * smooth(0.1, 0.6, fbm(p, 20, seed + 3)))


def wood_tone(base, seed, dirt_y=None):
    """A colour function for board(): each plank its own shade, streaked along the grain."""
    r = random.Random(int(seed * 977) & 0xffff)
    k = 0.76 + 0.40 * r.random()
    t = r.random()
    b = mix(mul(base, k), mul(S(0.58, 0.45, 0.32), k), 0.35 * t)

    def col(q, x, p):
        c = mul(b, 1 + 0.12 * fbm((x * 0.6, q * 2.0, seed), 2.0, seed))
        if dirt_y is not None:
            c = mix(c, S(0.17, 0.13, 0.095), 0.55 * smooth(dirt_y + 0.35, dirt_y, p[1] + 0.12 * fbm(p, 5, seed)))
        return c
    return col


def boards(g, o, u, n, x0, x1, y0, y1, th, base, rnd, wear=0.0, holes=(), wmin=0.115, wmax=0.175, dirt=None, jag=0.0, cuts=4, gap=0.004):
    """Upright boards side by side: o + u * x + y up, their faces towards n."""
    o, u, n = np.asarray(o, float), np.asarray(u, float), np.asarray(n, float)
    up = np.array([0, 1.0, 0])
    x = x0
    while x < x1 - 0.02:
        w = min(rnd.uniform(wmin, wmax), x1 - x)
        if x1 - x - w < 0.06:
            w = x1 - x
        c = x + w / 2
        spans = [(y0 - rnd.random() * jag, y1 + rnd.random() * jag)]
        for (ha, hb, hy0, hy1) in holes:
            if x + w > ha and x < hb:
                s2 = []
                for a, b in spans:
                    if hy0 > a and hy1 < b:
                        s2 += [(a, hy0), (hy1, b)]
                    else:
                        s2.append((a, b))
                spans = s2
        for a, b in spans:
            seed = rnd.random() * 100
            off = n * (rnd.uniform(-0.0015, 0.0025) - th / 2)
            board(g, o + u * c + up * a + off, o + u * c + up * b + off, w - gap - rnd.random() * 0.003, th, u, wood_tone(base, seed, dirt), 0.002, cuts, rnd.uniform(-0.004, 0.004), seed, wear=wear)
        x += w


def nails(g, o, u, n, xs, y, r=0.0042):
    o, u, n = np.asarray(o, float), np.asarray(u, float), np.asarray(n, float)
    for x in xs:
        screw(g, o + u * x + np.array([0, y, 0]) + n * 0.001, n, r, S(0.22, 0.17, 0.13))


def beam(g, a, b, w, t, side, seed, base=WOOD, n=2, warp=0.0):
    board(g, a, b, w, t, side, wood_tone(base, seed), 0.006, n, warp, seed)


# ------------------------------------------------------------------ the building

def feszer():
    out = []
    rnd = random.Random(11)
    fr = D / 2
    # --- frame
    g = Geo().mat("beam")
    dark = S(0.40, 0.33, 0.255)
    for sx in (-1, 1):
        for z in (-fr + 0.07, fr - 0.07):
            beam(g, (sx * (W / 2 - 0.07), 0.06, z), (sx * (W / 2 - 0.07), TOP + 0.02, z), 0.14, 0.14, (1, 0, 0), sx * 3.1 + z, dark, 4)
    for z, w in ((fr - 0.07, 0.20), (-fr + 0.07, 0.12)):
        beam(g, (-W / 2 - 0.12, TOP + w / 2 - 0.02, z), (W / 2 + 0.12, TOP + w / 2 - 0.02, z), 0.13, w, (0, 0, 1), z * 1.7, dark, 6, 0.004)
    for sx in (-1, 1):                    # side plates and the knee braces at the open front
        beam(g, (sx * (W / 2 - 0.07), TOP + 0.04, -fr + 0.1), (sx * (W / 2 - 0.07), TOP + 0.04, fr - 0.1), 0.11, 0.11, (1, 0, 0), sx * 5.0, dark, 4)
        beam(g, (sx * (W / 2 - 0.13), 1.93, fr - 0.07), (sx * (W / 2 - 0.66), TOP + 0.01, fr - 0.07), 0.09, 0.075, (0, 0, 1), sx * 7.0, dark, 1)
        for k in (0.0, 1.0):
            a = np.array([sx * (W / 2 - 0.16 - 0.44 * k), 1.96 + 0.49 * k, fr - 0.018])
            screw(g.mat("iron"), a, (0, 0, 1), 0.010, iron(a, 2))
        g.mat("beam")
    # rafters fall gently to the back, like the tin on them
    for i in range(8):
        x = -W / 2 + 0.10 + (W - 0.20) * i / 7
        beam(g, (x, 2.605 - 0.105, -fr - 0.32), (x, 2.605 + 0.125, fr + 0.30), 0.055, 0.115, (1, 0, 0), i * 1.31, dark, 4, 0.003)
    # fascia along the front edge of the roof and barge boards down its sides
    beam(g, (-W / 2 - 0.36, 2.742, fr + 0.345), (W / 2 + 0.36, 2.742, fr + 0.345), 0.155, 0.022, (0, 1, 0), 8.8, dark, 7, 0.003)
    for sx in (-1, 1):
        x = sx * (W / 2 + 0.345)
        beam(g, (x, 2.625 - 2.06 * 0.0572, -fr - 0.36), (x, 2.625 + 2.03 * 0.0572, fr + 0.335), 0.15, 0.022, (0, 1, 0), sx * 9.1, dark, 4, 0.002)
    # sills on the ground
    for sx in (-1, 1):
        beam(g, (sx * (W / 2 - 0.05), 0.055, -fr), (sx * (W / 2 - 0.05), 0.055, fr), 0.10, 0.11, (1, 0, 0), sx * 2.0, mul(dark, 0.7), 3)
    beam(g, (-W / 2, 0.055, fr - 0.03), (W / 2, 0.055, fr - 0.03), 0.09, 0.11, (0, 0, 1), 4.4, mul(dark, 0.75), 6)
    # the rails everything hangs from
    g.mat("wood")
    rail = S(0.35, 0.275, 0.205)
    beam(g, (-2.93, RAIL_Y + 0.02, IN_Z + 0.013), (0.29, RAIL_Y + 0.02, IN_Z + 0.013), 0.10, 0.026, (0, 1, 0), 1.2, rail, 6)
    for a, b in TOOL_RAILS:             # on both sides of the window
        beam(g, (-IN_X + 0.012, TOOL_Y, a), (-IN_X + 0.012, TOOL_Y, b), 0.085, 0.024, (0, 1, 0), 2.2 + a, rail, 2)
    beam(g, (IN_X - 0.013, PEG_Y, -0.93), (IN_X - 0.013, PEG_Y, 1.52), 0.105, 0.026, (0, 1, 0), 3.2, rail, 4)
    # the shelf over the containers, on wooden brackets
    beam(g, (-2.97, SHELF, IN_Z + 0.16), (0.26, SHELF, IN_Z + 0.16), 0.155, 0.032, (0, 0, 1), 9.2, WOOD, 6, 0.004)
    beam(g, (-2.97, SHELF, IN_Z + 0.32), (0.26, SHELF, IN_Z + 0.32), 0.150, 0.032, (0, 0, 1), 9.9, WOOD, 6, -0.004)
    for x in (-2.86, -1.75, -0.86, 0.14):
        beam(g, (x, SHELF - 0.33, IN_Z + 0.022), (x, SHELF - 0.017, IN_Z + 0.022), 0.05, 0.044, (1, 0, 0), x, WOOD, 1)
        beam(g, (x, SHELF - 0.039, IN_Z + 0.03), (x, SHELF - 0.039, IN_Z + 0.375), 0.05, 0.044, (1, 0, 0), x + 1, WOOD, 1)
        beam(g, (x, SHELF - 0.30, IN_Z + 0.05), (x, SHELF - 0.055, IN_Z + 0.30), 0.042, 0.036, (1, 0, 0), x + 2, WOOD, 1)
    # the window's frame, sill and glazing bars
    za, zb, ya, yb = WIN
    white = S(0.80, 0.80, 0.74)
    x0 = -W / 2 + 0.052
    g.mat("fal")
    for z in (za, zb):
        board(g, (x0, ya - 0.03, z), (x0, yb + 0.03, z), 0.115, 0.045, (1, 0, 0), white, 0.004, 3, wear=0.8, seed=z)
    for y in (ya, yb):
        board(g, (x0, y, za - 0.02), (x0, y, zb + 0.02), 0.115, 0.045, (1, 0, 0), white, 0.004, 3, wear=0.8, seed=y)
    board(g, (x0 + 0.055, ya - 0.028, za - 0.07), (x0 + 0.055, ya - 0.028, zb + 0.07), 0.15, 0.03, (1, 0, 0), white, 0.005, 3, wear=0.9, seed=3.3)
    zm, ym = (za + zb) / 2, (ya + yb) / 2 + 0.03
    board(g, (x0, ya, zm), (x0, yb, zm), 0.032, 0.026, (1, 0, 0), white, 0.004, 3, wear=0.7, seed=1.5)
    board(g, (x0, ym, za), (x0, ym, zb), 0.030, 0.024, (1, 0, 0), white, 0.004, 3, wear=0.7, seed=2.5)
    out.append(build("feszer_vaz", g))
    p = Geo().mat("jar")
    for a, b in ((za, zm), (zm, zb)):
        for c, d in ((ya, ym), (ym, yb)):
            q = [(x0, c, a), (x0, c, b), (x0, d, b), (x0, d, a)]
            i = [p.vert(v, (0.80, 0.84, 0.80, 0.20 + 0.14 * ((j * 7 + int(a * 10)) % 3) / 2)) for j, v in enumerate(q)]
            p.face(i, [(0, 0), (1, 0), (1, 1), (0, 1)])
    out.append(build("feszer_ablak", p))
    # --- boards outside
    g = Geo().mat("beam")
    boards(g, (0, 0, -fr), (1, 0, 0), (0, 0, -1), -W / 2, W / 2, 0.10, TOP + 0.03, 0.022, GREY, rnd, jag=0.03, dirt=0.12)
    for sx in (-1, 1):
        boards(g, (sx * W / 2, 0, 0), (0, 0, 1), (sx, 0, 0), -fr, fr, 0.10, TOP + 0.03, 0.022, GREY, rnd, jag=0.03, dirt=0.12, holes=[(za - 0.01, zb + 0.01, ya - 0.02, yb + 0.02)] if sx < 0 else ())
    out.append(build("feszer_kint", g))
    # --- the painted back wall
    g = Geo().mat("fal")
    boards(g, (0, 0, IN_Z), (1, 0, 0), (0, 0, 1), -IN_X, IN_X, FLOOR, TOP, 0.020, CREAM, rnd, wear=0.72, dirt=FLOOR, cuts=6)
    o = build("feszer_fal", g)
    me = o.data                          # the paint keeps closer to one colour than bare wood does
    c = np.empty(len(me.vertices) * 4, np.float32)
    me.color_attributes["Col"].data.foreach_get("color", c)
    c = c.reshape(-1, 4)
    lum = c[:, :3] / np.array(CREAM[:3])
    m = lum.mean(1, keepdims=True)
    c[:, :3] = np.array(CREAM[:3]) * (0.35 * m + 0.65 * np.minimum(1.0, 0.45 + 0.55 * m)) * (0.75 + 0.25 * lum / np.maximum(m, 1e-3))
    me.color_attributes["Col"].data.foreach_set("color", c.ravel())
    out.append(o)
    # --- the side walls, bare wood
    g = Geo().mat("beam")
    for sx in (-1, 1):
        boards(g, (sx * IN_X, 0, 0), (0, 0, 1), (-sx, 0, 0), IN_Z, fr - 0.14, FLOOR, TOP, 0.020, S(0.505, 0.44, 0.355), rnd, dirt=FLOOR, cuts=5, holes=[(za - 0.01, zb + 0.01, ya - 0.02, yb + 0.02)] if sx < 0 else ())
        for y in (0.55, 2.32):
            nails(g, (sx * IN_X, 0, 0), (0, 0, 1), (-sx, 0, 0), np.arange(IN_Z + 0.06, fr - 0.18, 0.145), y)
    nails(g, (0, 0, IN_Z), (1, 0, 0), (0, 0, 1), np.arange(-IN_X + 0.06, IN_X - 0.05, 0.142), 2.38)
    nails(g, (0, 0, IN_Z), (1, 0, 0), (0, 0, 1), np.arange(-IN_X + 0.08, IN_X - 0.05, 0.146), 0.62)
    out.append(build("feszer_oldal", g))
    # --- the floor
    g = Geo().mat("beam")
    z = -fr + 0.02
    row = 0
    while z < fr - 0.06:
        w = min(rnd.uniform(0.15, 0.19), fr - z)
        x = -W / 2 + 0.01
        ends = sorted([rnd.uniform(-1.7, -0.6), rnd.uniform(0.7, 2.0)]) if row % 2 else [rnd.uniform(-0.4, 0.6)]
        for e in ends + [W / 2 - 0.01]:
            seed = rnd.random() * 100
            wc = wood_tone(S(0.455, 0.40, 0.325), seed)

            def col(q, xx, p, wc=wc):
                # trodden pale where people walk in, damp by the edge
                c = wc(q, xx, p)
                k = math.exp(-((p[0] - 0.2) / 1.5) ** 2) * smooth(-1.2, 0.6, p[2])
                c = mix(c, S(0.62, 0.55, 0.45), 0.45 * k)
                return mix(c, S(0.20, 0.16, 0.12), 0.45 * smooth(1.25, 1.7, p[2] + 0.2 * fbm(p, 4, 2)))
            yy = FLOOR - 0.0125 + rnd.uniform(-0.0012, 0.0012)
            board(g, (x, yy, z + w / 2), (e - 0.004, yy, z + w / 2), w - 0.006, 0.025, (0, 0, 1), col, 0.0025, 4, rnd.uniform(-0.0015, 0.0015), seed)
            for xe in (x + 0.03, e - 0.034):
                for zz in (z + w * 0.25, z + w * 0.75):
                    screw(g, (xe, FLOOR, zz), (0, 1, 0), 0.0040, S(0.18, 0.15, 0.12))
            x = e
        z += w
        row += 1
    out.append(build("feszer_padlo", g))
    # --- boards under the tin
    g = Geo().mat("beam")
    z = -fr - 0.34
    while z < fr + 0.34:
        y = 2.615 + 0.0605 + (z / (fr + 0.31)) * 0.115
        seed = rnd.random() * 100
        board(g, (-W / 2 - 0.33, y, z + 0.10), (W / 2 + 0.33, y, z + 0.10), 0.192, 0.018, (0, 0.067, 1), wood_tone(S(0.40, 0.345, 0.28), seed), 0.002, 6, 0.002, seed)
        z += 0.2
    out.append(build("feszer_deszkazat", g))
    return out


# ------------------------------------------------------------------ hooks and pegs for the gear

def bracket(g, at, reach, n=(0, 0, 1), seed=0.0):
    """A forged bracket: a flat bar standing out from the wall with a turned-up end and a brace."""
    at, n = np.asarray(at, float), unit(n)
    up = np.array([0, 1.0, 0])
    s = np.cross(up, n)
    g.mat("iron")
    plate = [at + up * y for y in (-0.090, -0.03, 0.03, 0.062)]
    tube(g, plate, 0.0125, 8, lambda i, j, p: iron(p, seed), ry=0.0026, up=n, square=0.9, caps="flat")
    arm = spline([at + n * 0.002, at + n * reach * 0.5 + up * 0.001, at + n * (reach - 0.018), at + n * (reach + 0.004) + up * 0.006, at + n * (reach + 0.012) + up * 0.030,
                  at + n * (reach + 0.011) + up * 0.045], 22)
    tube(g, arm, 0.0085, 8, lambda i, j, p: iron(p, seed + 1), ry=0.0034, up=lambda i: up if i < 13 else -n, square=0.8, caps="flat")
    br = spline([at - up * 0.080 + n * 0.003, at - up * 0.055 + n * reach * 0.28, at + n * reach * 0.62 - up * 0.004], 12)
    tube(g, br, 0.0065, 8, lambda i, j, p: iron(p, seed + 2), ry=0.0028, up=lambda i: unit(up - n), square=0.8, caps="flat")
    for y in (-0.062, 0.048):
        screw(g, at + up * y + n * 0.0026, n, 0.0052, iron(at, 4))
    return s


def peg(g, at, n, r=0.0135, L=0.092):
    """A turned wooden peg with a knob, leaning up a little."""
    at, n = np.asarray(at, float), unit(n)
    d = unit(n + np.array([0, 0.16, 0]))
    g.mat("wood")
    turned(g, at - d * 0.01, at + d * L, [(0, r * 0.9), (0.10, r * 0.95), (0.14, r * 1.25), (0.20, r * 0.92), (0.60, r * 0.80), (0.74, r * 0.90), (0.84, r * 1.30), (0.94, r * 1.15), (1.0, r * 0.6)], 12,
           lambda t, k, p: mul(S(0.60, 0.44, 0.27), 0.9 + 0.15 * fbm(p, 30, 2)))


# where the bought gear hangs: x along the back wall, how far the hook stands out
HOOKS = {"vodor": (-2.64, 0.170), "zomanc": (-2.165, 0.176), "kosar": (-1.58, 0.190), "zsak": (-0.995, 0.125), "taska": (-0.525, 0.112)}
PUTTONY_X = 0.01
# the tools on the left wall, z: from the front towards the back, the window in between
TOOLS = {"csipesz": 1.445, "fogo": 1.250, "kanal": 1.010, "gereblye": 0.665, "halo": -0.790, "gurito": -1.290}
TOOL_RAILS = ((0.455, 1.525), (-1.555, -0.555))
LAMPS = (-0.80, -0.625, -0.42, -0.13)
COATS = (0.28, 0.69, 1.22)
RACK = (-0.84, 0.69)                   # the boot rack, z from and to


def kampok():
    g = Geo()
    fz = IN_Z + 0.026
    for i, (x, r) in enumerate(HOOKS.values()):
        bracket(g, (x, RAIL_Y, fz), r - 0.026, seed=i * 3.0)
    for sx in (-1, 1):                    # the back basket hangs on two short hooks
        at = np.array([PUTTONY_X + sx * 0.085, RAIL_Y + 0.012, fz])
        g.mat("iron")
        tube(g, spline([at, at + (0, 0, 0.022), at + (0, 0.004, 0.034), at + (0, 0.022, 0.036)], 12), 0.0040, 8, lambda i, j, p: iron(p, 3))
        turned(g, at - (0, 0, 0.001), at + (0, 0, 0.004), [(0, 0.012), (0.7, 0.012), (1, 0.009)], 12, iron(at, 1))
    # nails for the tools: one for a ring, a cord or a thong, two under the rake's bow
    xt = -IN_X + 0.024
    for z in [TOOLS[k] for k in TOOLS if k != "gereblye"] + [TOOLS["gereblye"] - 0.040, TOOLS["gereblye"] + 0.040]:
        g.mat("iron")
        rod(g, (xt - 0.004, TOOL_Y, z), (xt + 0.052, TOOL_Y + 0.012, z), 0.0036, None, 8, iron((z, 0, 0), 2), 0.0008)
        turned(g, (xt + 0.0515, TOOL_Y + 0.0118, z), (xt + 0.055, TOOL_Y + 0.0125, z), [(0, 0.0075), (0.6, 0.0075), (1, 0.006)], 12, iron((z, 1, 0), 2))
    for z in LAMPS + COATS:
        peg(g, (IN_X - 0.026, PEG_Y + 0.004, z), (-1, 0, 0), 0.0135, 0.100)
    # the slatted boot rack
    g.mat("wood")
    z0, z1 = RACK
    for z in (z0 + 0.03, z0 + (z1 - z0) / 3, z1 - (z1 - z0) / 3, z1 - 0.03):
        beam(g, (IN_X - 0.42, FLOOR + 0.045, z), (IN_X - 0.03, FLOOR + 0.045, z), 0.034, 0.088, (0, 0, 1), z, WOOD, 1)
    for i in range(4):
        x = IN_X - 0.385 + i * 0.108
        beam(g, (x, FLOOR + 0.099, z0), (x, FLOOR + 0.099, z1), 0.078, 0.020, (1, 0, 0), i * 2.0, WOOD, 4, 0.002)
        for z in (z0 + 0.03, z1 - 0.03):
            screw(g, (x, FLOOR + 0.1085, z), (0, 1, 0), 0.0045, S(0.25, 0.20, 0.15))
    o = build("kampok", g)
    # the price tag: a strung piece of brown card, its hole at the origin
    t = Geo().mat("card")
    w, h = 0.062, 0.098
    ring = [(-w + 0.014, 0.018), (w - 0.014, 0.018), (w, 0.002), (w, -h), (-w, -h), (-w, 0.002)]
    for z, f in ((0.0008, 1), (-0.0008, -1)):
        ids = [t.vert((x, y, z + 0.004 * math.sin(y * 22)), S(0.72, 0.57, 0.38)) for x, y in ring]
        t.face(ids[::-1] if f > 0 else ids, [(x, y) for x, y in (ring[::-1] if f > 0 else ring)])
    t.mat("steel")
    tube(t, [(math.cos(a) * 0.0062, math.sin(a) * 0.0062, 0.0014) for a in np.linspace(0, TAU, 14, endpoint=False)], 0.0014, 5, S(0.66, 0.54, 0.30), closed=True)
    t.mat("canvas")
    tube(t, spline([(-0.001, 0.0, -0.002), (-0.007, 0.026, 0.004), (-0.008, 0.052, 0.001), (0.0, 0.068, 0.0), (0.008, 0.050, -0.001), (0.006, 0.024, -0.003), (0.001, 0.0, -0.003)], 26), 0.0011, 5, S(0.80, 0.76, 0.64))
    return [o, build("cedula", t, recalc=False)]


# ------------------------------------------------------------------ hand tools

def slab(g, poly, z0, z1, col, bev=0.0012, holes=()):
    """A flat shape cut from plate: poly [(x, y)...] anticlockwise, from z0 to z1, its edges eased."""
    P = np.asarray(poly, float)
    if 0.5 * np.sum(P[:, 0] * np.roll(P[:, 1], -1) - np.roll(P[:, 0], -1) * P[:, 1]) < 0:
        P = P[::-1]
    d = np.roll(P, -1, 0) - P
    d /= np.maximum(np.linalg.norm(d, axis=1, keepdims=True), 1e-9)
    nn = np.stack([d[:, 1], -d[:, 0]], 1)
    m = nn + np.roll(nn, 1, 0)
    m /= np.maximum(np.sum(m * nn, 1, keepdims=True), 0.35)
    I = P - m * bev
    n = len(P)
    c = (lambda p: col(p)) if callable(col) else (lambda p: col)
    rings = []
    for Q, z, k in ((I, z1, 1.0), (P, z1 - bev, 0.97), (P, z0 + bev, 0.93), (I, z0, 0.9)):
        rings.append([g.vert((x, y, z), mul(c((x, y, z)), k)) for x, y in Q])
    for a in range(3):
        for i in range(n):
            j = (i + 1) % n
            g.face((rings[a][i], rings[a + 1][i], rings[a + 1][j], rings[a][j]), [(P[i][0], a * 0.004), (P[i][0], a * 0.004 + 0.004), (P[j][0], a * 0.004 + 0.004), (P[j][0], a * 0.004)])
    for ring, Q, f in ((rings[0], I, 1), (rings[3], I, -1)):
        for t in tessellate_polygon([[Vector((x, y, 0)) for x, y in Q]]):
            a, b, e = t
            area = (Q[b][0] - Q[a][0]) * (Q[e][1] - Q[a][1]) - (Q[b][1] - Q[a][1]) * (Q[e][0] - Q[a][0])
            t = (a, b, e) if area * f > 0 else (a, e, b)
            g.face([ring[i] for i in t], [(float(Q[i][0]), float(Q[i][1])) for i in t])


BIG = 1.24                             # the hand tools are made a little large, for our people's big hands


def put(g, start, at, a=0.0, k=BIG):
    g.move(rot((0, 0, 1), a) * k, at, start)


def hammer(g):
    g.mat("wood")
    ash = S(0.66, 0.48, 0.29)
    pts = [(0.0, 0.012, 0), (0.0, -0.06, 0), (0.0008, -0.15, 0), (0.002, -0.24, 0), (0.001, -0.305, 0)]
    tube(g, spline(pts, 20), np.interp(np.linspace(0, 1, 20), [0, 0.25, 0.6, 0.85, 1], [0.0100, 0.0088, 0.0125, 0.0138, 0.0122]), 12,
         lambda i, j, p: mix(mul(ash, 1 + 0.1 * fbm(p, 30, 1)), S(0.25, 0.17, 0.10), 0.5 * smooth(-0.14, -0.26, p[1])), ry=np.interp(np.linspace(0, 1, 20), [0, 0.25, 0.6, 1], [0.0072, 0.0068, 0.0088, 0.0088]), up=(0, 0, 1))
    g.mat("steel")
    col = lambda *a: steel(a[-1], 3)
    box(g, (0, 0.004, 0), (0.030, 0.027, 0.025), 0.004, None, lambda l, p: steel(p, 3))
    turned(g, (0.012, 0.004, 0), (0.062, 0.004, 0), [(0, 0.0115), (0.30, 0.0100), (0.55, 0.0105), (0.70, 0.0145), (0.95, 0.0148), (1.0, 0.0132)], 16, col)
    for s in (-1, 1):
        tube(g, spline([(-0.010, 0.006, s * 0.0055), (-0.030, 0.0075, s * 0.0072), (-0.050, 0.001, s * 0.0085), (-0.066, -0.012, s * 0.0095)], 12), np.linspace(0.0062, 0.0050, 12), 8,
             lambda i, j, p: steel(p, 4), ry=np.linspace(0.0098, 0.0026, 12), up=(0.2, 1, 0), square=0.4)


def mallet(g):
    g.mat("wood")
    beech = S(0.72, 0.53, 0.35)
    tube(g, spline([(0, 0.0, 0), (0, -0.12, 0), (0, -0.27, 0)], 10), 0.0125, 12, lambda i, j, p: mul(beech, 0.92 + 0.1 * fbm(p, 20, 6)), ry=0.0095, up=(0, 0, 1))
    box(g, (0, 0.028, 0), (0.125, 0.078, 0.066), 0.007, None, lambda l, p: mix(mul(beech, 1 + 0.08 * fbm(p, 24, 7)), S(0.38, 0.27, 0.18), 0.6 * smooth(0.048, 0.060, abs(l[0]))),
        lambda l: (l[0] * (1 + 0.6 * (l[1] / 0.078) * 0.12), l[1], l[2]))


def handsaw(g):
    """Hanging by its handle, the blade straight down."""
    g.mat("steel")
    L, n = 0.44, 44
    teeth = []
    for i in range(n + 1):
        q = i / n
        x, y = -0.062 + 0.050 * q, -0.060 - L * q
        teeth += [(x, y + 0.0048), (x + 0.0046, y)]
    slab(g, [(0.030, -0.052), (-0.046, -0.052)] + teeth + [(0.028, -0.062 - L)], -0.0009, 0.0009, lambda p: steel(p, 8, 1.06), 0.0003)
    g.mat("wood")
    beech = S(0.60, 0.40, 0.24)
    # the handle as a frame: a thick ring round the hand hole
    ring = [(0.024, -0.070, 0), (0.028, -0.030, 0), (0.020, 0.010, 0), (0.000, 0.018, 0), (-0.028, 0.008, 0), (-0.044, -0.010, 0), (-0.046, -0.050, 0), (-0.034, -0.078, 0), (-0.006, -0.082, 0)]
    P = spline(ring + ring[:1], 45)[:-1]
    tube(g, P, 0.0118, 10, lambda i, j, p: mul(beech, 0.95 + 0.12 * fbm(p, 24, 3)), closed=True, ry=0.0105, up=(0, 0, 1), square=0.35)
    box(g, (-0.012, -0.092, 0), (0.078, 0.036, 0.019), 0.005, rot((0, 0, 1), 0.10), mul(beech, 0.95))
    g.mat("steel")
    for x, y in ((-0.030, -0.092), (0.006, -0.090), (-0.012, -0.104)):
        screw(g, (x, y, 0.0095), (0, 0, 1), 0.0052, S(0.70, 0.55, 0.28))


def hacksaw(g):
    g.mat("painted_steel")
    red = S(0.60, 0.13, 0.08)
    fr = spline([(-0.115, -0.090, 0), (-0.118, -0.030, 0), (-0.106, -0.004, 0), (-0.05, 0.0, 0), (0.08, 0.0, 0), (0.132, -0.004, 0), (0.142, -0.030, 0), (0.142, -0.088, 0)], 34)
    tube(g, fr, 0.0042, 8, lambda i, j, p: worn(red, 0.55 * (0.4 + fbm(p, 20, 3))), ry=0.0070, up=lambda i: (0, 0, 1) and unit(np.cross((0, 0, 1), fr[min(i + 1, 33)] - fr[max(i - 1, 0)])), square=0.7)
    g.mat("steel")
    slab(g, [(-0.122, -0.084), (0.148, -0.084), (0.148, -0.095), (-0.122, -0.095)], -0.0006, 0.0006, S(0.40, 0.42, 0.48), 0.0002)
    turned(g, (0.142, -0.089, 0), (0.172, -0.089, 0), [(0, 0.0045), (0.4, 0.0045), (0.45, 0.0075), (0.9, 0.0072), (1, 0.005)], 8, S(0.6, 0.6, 0.62))
    g.mat("plastic")
    tube(g, spline([(-0.112, -0.060, 0), (-0.140, -0.092, 0), (-0.148, -0.135, 0), (-0.140, -0.170, 0)], 14), 0.0130, 10, S(0.10, 0.10, 0.105), ry=0.0095, up=(0, 0, 1))


def spanner(g, L, k=1.0):
    """Double-ended, hanging by a hole: from y = 0 down to -L."""
    w = L * 0.050 + 0.0035
    r = L * 0.085 + 0.004

    def head(cy, s, ang):
        pts = []
        for i in range(15):
            a = math.radians(-135 + 270 * i / 14)
            pts.append((math.cos(a) * r, math.sin(a) * r))
        j = r * 0.42
        pts += [(-r * 0.72, j), (-r * 0.05, j), (r * 0.10, 0), (-r * 0.05, -j), (-r * 0.72, -j)]
        pts = [p for p in pts]
        ca, sa = math.cos(ang), math.sin(ang)
        return [(x * ca - y * sa, cy + x * sa + y * ca) for x, y in pts]
    c = lambda p: steel(p, L * 50, 1.05)
    slab(g, head(-r, 1, math.radians(90 + 180 + 15)), -0.0028, 0.0028, c, 0.0008)
    slab(g, head(-L + r, 1, math.radians(90 + 15)), -0.0028, 0.0028, c, 0.0008)
    slab(g, [(w / 2, -r * 1.55), (w / 2, -L + r * 1.55), (-w / 2, -L + r * 1.55), (-w / 2, -r * 1.55)], -0.0020, 0.0020, c, 0.0006)


def pliers(g, L=0.19, pincers=False, col=S(0.62, 0.12, 0.07)):
    """Hanging open over its nail, handles down; the joint is at the origin."""
    for s in (-1, 1):
        g.mat("steel")
        if pincers:
            jaw = [(s * 0.002, 0.0, 0), (s * 0.017, 0.016, 0), (s * 0.021, 0.034, 0), (s * 0.010, 0.050, 0), (s * 0.001, 0.054, 0)]
            rr, ry = np.interp(np.linspace(0, 1, 14), [0, 0.5, 1], [0.0062, 0.0055, 0.0030]), np.linspace(0.0060, 0.0100, 14)
        else:
            jaw = [(s * 0.002, 0.0, 0), (s * 0.0070, 0.012, 0), (s * 0.0060, 0.030, 0), (s * 0.0036, 0.050, 0)]
            rr, ry = np.linspace(0.0065, 0.0034, 14), np.linspace(0.0060, 0.0042, 14)
        tube(g, spline(jaw, 14), rr, 8, lambda i, j, p: steel(p, 2), ry=ry, up=(0, 0, 1), square=0.5)
        arm = spline([(0, 0.002, 0), (-s * 0.0100, -0.020, 0), (-s * 0.0235, -L * 0.32, 0), (-s * 0.0250, -L * 0.66, 0), (-s * 0.0205, -L, 0)], 22)
        tube(g, arm[:9], np.linspace(0.0062, 0.0045, 9), 8, lambda i, j, p: steel(p, 3), up=(0, 0, 1), square=0.4)
        g.mat("rubber")
        tube(g, arm[7:], np.concatenate([[0.0056], np.full(12, 0.0064), [0.0070, 0.0066]]), 9, lambda i, j, p: mul(col, 0.9 + 0.15 * fbm(p, 30, 2)), ry=0.0056, up=(0, 0, 1))
    g.mat("steel")
    turned(g, (0, 0, -0.008), (0, 0, 0.0085), [(0, 0.0105), (0.85, 0.0105), (1, 0.0085)], 16, lambda t, k, p: steel(p, 6))


def screwdriver(g, L, col, r=0.0115):
    """Standing in its hole at the origin, handle up."""
    g.mat("plastic")
    turned(g, (0, 0.004, 0), (0, 0.004 + r * 7.2, 0), [(0, r * 0.55), (0.06, r * 0.80), (0.14, r * 0.62), (0.28, r * 0.95), (0.60, r * 1.0), (0.88, r * 0.94), (0.97, r * 0.72), (1, r * 0.4)], 12,
           lambda t, k, p: mul(col, 0.80 if int(t / TAU * 12 + 0.5) % 2 else 1.0))
    g.mat("steel")
    turned(g, (0, 0.006, 0), (0, -L, 0), [(0, 0.0034), (0.90, 0.0032), (0.96, 0.0040), (1, 0.0022)], 8, STEEL)


def try_square(g):
    g.mat("wood")
    box(g, (0.0, -0.066, 0), (0.028, 0.132, 0.017), 0.002, None, lambda l, p: mul(S(0.36, 0.18, 0.10), 0.9 + 0.2 * fbm(p, 24, 1)))
    g.mat("steel")
    box(g, (0.0145, -0.066, 0), (0.0016, 0.132, 0.0168), 0.0004, None, S(0.72, 0.56, 0.28))
    box(g, (0.092, -0.020, 0), (0.170, 0.038, 0.0018), 0.0003, None, lambda l, p: steel(p, 7, 1.08))
    for i in range(15):                   # its scale
        box(g, (0.022 + i * 0.010, -0.0045, 0.0010), (0.0008, 0.0085 if i % 5 == 0 else 0.0050, 0.0003), 0.0001, None, S(0.12, 0.12, 0.13))


def level(g, L=0.44):
    g.mat("painted_steel")
    yel = S(0.90, 0.62, 0.07)
    for y in (0.0, -0.046):
        box(g, (0, y, 0), (L, 0.006, 0.022), 0.0014, None, lambda l, p: worn(yel, 0.5 * (0.5 + fbm(p, 18, 2))))
    xs = [-L / 2, -L * 0.30, -L * 0.23, -0.034, 0.034, L * 0.23, L * 0.30, L / 2]
    for a, b in ((xs[0], xs[1]), (xs[2], xs[3]), (xs[4], xs[5]), (xs[6], xs[7])):
        box(g, ((a + b) / 2, -0.023, 0), (b - a, 0.044, 0.010), 0.0012, None, lambda l, p: worn(mul(yel, 0.96), 0.35 * (0.5 + fbm(p, 18, 4))))
    g.mat("enamel")
    grn = S(0.62, 0.86, 0.25)
    rod(g, (-0.030, -0.018, 0.002), (0.030, -0.018, 0.002), 0.0068, None, 12, grn)
    rod(g, (-L * 0.265, -0.036, 0.002), (-L * 0.265, -0.010, 0.002), 0.0066, None, 12, grn)
    rod(g, (L * 0.265, -0.036, 0.002), (L * 0.265, -0.010, 0.002), 0.0066, None, 12, grn)
    g.mat("plastic")
    for x in (-0.009, 0.009):
        tube(g, [(x, -0.018 + math.cos(a) * 0.0070, 0.002 + math.sin(a) * 0.0070) for a in np.linspace(0, TAU, 14, endpoint=False)], 0.0006, 4, S(0.05, 0.05, 0.05), closed=True)


def wire_coil(g, r=0.066, col=S(0.62, 0.36, 0.20), turns=7, th=0.0022, seed=1):
    rnd = random.Random(seed)
    g.mat("steel")
    n = 34
    pts = []
    for t in range(turns):
        rr, ox, oy, z = r + rnd.uniform(-0.006, 0.006), rnd.uniform(-0.003, 0.003), rnd.uniform(-0.003, 0.003), 0.006 + rnd.uniform(-0.007, 0.007)
        for i in range(n):
            a = TAU * i / n + math.pi / 2
            pts.append((ox + math.cos(a) * rr, oy + math.sin(a) * rr - r, z + 0.002 * math.sin(a * 2 + t)))
    tube(g, spline(pts[::2], len(pts)), th, 5, col)
    for a in (0.4, 3.6):
        c = np.array([math.cos(a) * r, math.sin(a) * r - r, 0.006])
        d = np.array([math.cos(a), math.sin(a), 0])
        tube(g, [c + d * math.cos(b) * 0.011 + np.array([0, 0, 1]) * math.sin(b) * 0.013 for b in np.linspace(0, TAU, 12, endpoint=False)], 0.0014, 5, STEEL, closed=True)


def clamp(g):
    g.mat("painted_steel")
    blue = S(0.13, 0.27, 0.45)
    fr = spline([(0.036, -0.012, 0), (0.0, 0.0, 0), (-0.030, -0.012, 0), (-0.036, -0.055, 0), (-0.030, -0.108, 0), (0.0, -0.120, 0), (0.036, -0.112, 0)], 30)
    tube(g, fr, 0.0052, 8, lambda i, j, p: worn(blue, 0.6 * (0.45 + fbm(p, 22, 5))), ry=0.0088, up=lambda i: unit(np.cross((0, 0, 1), fr[min(i + 1, 29)] - fr[max(i - 1, 0)])), square=0.75)
    box(g, (0.038, -0.112, 0), (0.020, 0.022, 0.020), 0.003, None, worn(blue, 0.4))
    g.mat("steel")
    turned(g, (0.038, -0.150, 0), (0.038, -0.040, 0), [(0, 0.0052)] + [(0.05 + 0.9 * i / 34, 0.0056 if i % 2 else 0.0046) for i in range(35)] + [(1, 0.005)], 10, lambda t, k, p: steel(p, 1))
    turned(g, (0.038, -0.044, 0), (0.038, -0.034, 0), [(0, 0.0085), (0.7, 0.0100), (1, 0.0095)], 12, STEEL)
    rod(g, (0.012, -0.148, 0.006), (0.066, -0.142, -0.004), 0.0028, None, 8, STEEL)


def brush(g, w=0.050, col=S(0.62, 0.40, 0.20), bristle=S(0.30, 0.23, 0.15), paint=None):
    """Hanging by the hole in its handle, bristles down."""
    g.mat("painted")
    tube(g, spline([(0, 0.012, 0), (0, -0.020, 0), (0, -0.060, 0), (0, -0.095, 0), (0, -0.108, 0)], 18), np.interp(np.linspace(0, 1, 18), [0, 0.2, 0.55, 0.8, 1], [0.0085, 0.0095, 0.0066, 0.0125, w * 0.46]), 10,
         lambda i, j, p: worn(col, 0.3), ry=np.interp(np.linspace(0, 1, 18), [0, 0.5, 1], [0.0050, 0.0052, 0.0072]), up=(0, 0, 1))
    g.mat("steel")
    box(g, (0, -0.124, 0), (w, 0.036, 0.0165), 0.0028, None, lambda l, p: steel(p, 1))
    g.mat("cane")
    for i in range(13):
        x = -w / 2 + 0.004 + (w - 0.008) * i / 12
        for z in (-0.0042, 0.0004, 0.0048):
            q = (i * 7 + int(z * 1000)) % 5
            c = bristle if paint is None else mix(bristle, paint, 0.9)
            tube(g, [(x, -0.140, z), (x * 0.98, -0.170, z * 0.9), (x * 0.92, -0.194 - q * 0.0012, z * 0.5)], [0.0024, 0.0023, 0.0010], 4, lambda k, j, p, c=c: mix(bristle, c, smooth(-0.160, -0.178, p[1])), caps="flat")


def folding_rule(g):
    g.mat("painted")
    yel = S(0.86, 0.68, 0.22)
    for i in range(6):
        box(g, (0.0, -0.105, -0.008 + i * 0.0034), (0.0165, 0.232, 0.0030), 0.0008, rot((0, 0, 1), 0.012 * math.sin(i * 2.1)), worn(yel, 0.35))
    for i in range(20):
        box(g, (0.0050, -0.205 + i * 0.0105, 0.0107), (0.0055 if i % 5 else 0.0100, 0.0007, 0.0003), 0.0001, None, S(0.1, 0.1, 0.1))
    g.mat("steel")
    for y in (0.004, -0.214):
        screw(g, (0, y, 0.0105), (0, 0, 1), 0.0040, S(0.70, 0.56, 0.30))


PANEL = (0.38, 2.80, 1.235, 1.99)       # the board the hand tools hang on: x, y


def szerszamfal():
    g = Geo()
    x0, x1, y0, y1 = PANEL
    z = IN_Z + 0.020
    # a painted panel in a frame of laths
    g.mat("fal")
    grn = S(0.215, 0.315, 0.275)
    for i in range(3):
        a, b = x0 + (x1 - x0) * i / 3, x0 + (x1 - x0) * (i + 1) / 3
        board(g, ((a + b) / 2, y0, z), ((a + b) / 2, y1, z), b - a - 0.003, 0.014, (1, 0, 0), lambda q, x, p: mul(grn, 1 + 0.10 * fbm(p, 6, 3)), 0.0015, 4, seed=i * 3.3, wear=0.42)
    g.mat("wood")
    lath = S(0.60, 0.46, 0.31)
    for y in (y0 - 0.012, y1 + 0.012):
        beam(g, (x0 - 0.03, y, z + 0.006), (x1 + 0.03, y, z + 0.006), 0.036, 0.026, (0, 1, 0), y, lath, 3)
    for x in (x0 - 0.012, x1 + 0.012):
        beam(g, (x, y0, z + 0.004), (x, y1, z + 0.004), 0.034, 0.022, (1, 0, 0), x, lath, 2)
    f = z + 0.007                          # the panel's face
    nail = []

    def hang(fn, x, y, off=0.016, a=0.0, nails_at=((0, 0),), **kw):
        s = len(g.v)
        fn(g, **kw)
        put(g, s, (x, y, f + off * BIG), a)
        for nx, ny in nails_at:
            nx, ny = nx * BIG, ny * BIG
            nail.append((x + nx * math.cos(a) - ny * math.sin(a), y + nx * math.sin(a) + ny * math.cos(a)))
    hang(handsaw, 0.51, 1.895, 0.016, 0.03, ((0.002, 0.006),))
    hang(hammer, 0.72, 1.90, 0.018, 0.02, ((-0.020, -0.012), (0.022, -0.012)))
    hang(mallet, 0.90, 1.87, 0.036, -0.02, ((-0.022, -0.014), (0.022, -0.014)))
    hang(hacksaw, 1.175, 1.93, 0.014, -0.03, ((-0.05, -0.012), (0.06, -0.012)))
    for i in range(6):
        hang(spanner, 1.045 + i * 0.056, 1.655, 0.008, 0.02 * math.sin(i * 2.3), ((0, -0.014 - 0.001 * i),), L=0.135 + i * 0.024)
    hang(level, 1.70, 1.93, 0.014, -0.012, ((-0.15, -0.009), (0.15, -0.009)))
    hang(pliers, 1.465, 1.725, 0.013, 0.05, ((0, -0.016),))
    hang(pliers, 1.585, 1.725, 0.013, -0.04, ((0, -0.016),), L=0.215, pincers=True, col=S(0.15, 0.15, 0.16))
    hang(try_square, 1.73, 1.795, 0.013, 0.0, ((0.05, -0.043),))
    hang(clamp, 1.745, 1.545, 0.014, 0.04, ((0.0, -0.010),))
    hang(wire_coil, 1.945, 1.70, 0.010, 0.0, ((0, -0.010),))
    hang(wire_coil, 1.955, 1.495, 0.010, 0.0, ((0, -0.010),), r=0.055, col=S(0.34, 0.36, 0.38), seed=5, th=0.0019)
    hang(folding_rule, 2.13, 1.90, 0.014, 0.03, ((0, 0.0),))
    hang(brush, 2.245, 1.90, 0.012, 0.03, ((0, 0.004),), w=0.060, paint=S(0.62, 0.60, 0.50))
    hang(brush, 2.355, 1.90, 0.012, -0.05, ((0, 0.004),), w=0.040, col=S(0.30, 0.12, 0.08), paint=S(0.10, 0.26, 0.20))
    # the rack of screwdrivers
    g.mat("wood")
    ry = 1.515
    beam(g, (2.10, ry, f + 0.028), (2.76, ry, f + 0.028), 0.052, 0.022, (0, 0, 1), 6.6, lath, 1)
    cols = [S(0.72, 0.10, 0.06), S(0.90, 0.62, 0.05), S(0.12, 0.36, 0.62), S(0.72, 0.10, 0.06), S(0.10, 0.10, 0.11), S(0.20, 0.45, 0.18)]
    for i in range(6):
        s = len(g.v)
        screwdriver(g, [0.16, 0.13, 0.19, 0.10, 0.15, 0.12][i], cols[i], [0.0125, 0.011, 0.0135, 0.010, 0.012, 0.0105][i])
        put(g, s, (2.155 + i * 0.110, ry + 0.011, f + 0.032), 0.03 * math.sin(i * 1.7))
    # two chisels and a file beside them
    for i, (L, w) in enumerate(((0.135, 0.022), (0.125, 0.014))):
        s = len(g.v)
        g.mat("wood")
        turned(g, (0, 0.0, 0), (0, 0.115, 0), [(0, 0.0105), (0.12, 0.0125), (0.45, 0.0118), (0.80, 0.0150), (0.95, 0.0135), (1, 0.008)], 12, S(0.66, 0.42, 0.18))
        g.mat("steel")
        box(g, (0, -L / 2, 0), (w, L, 0.0042), 0.0010, None, lambda l, p: steel(p, 4, 1.05))
        put(g, s, (2.475 + i * 0.085, 1.80, f + 0.018), 0.0)
        nail += [(2.456 + i * 0.085, 1.792), (2.494 + i * 0.085, 1.792)]
    s = len(g.v)
    g.mat("wood")
    turned(g, (0, 0, 0), (0, 0.10, 0), [(0, 0.009), (0.15, 0.012), (0.6, 0.0135), (0.95, 0.010), (1, 0.006)], 12, S(0.52, 0.34, 0.18))
    g.mat("steel")
    box(g, (0, -0.105, 0), (0.021, 0.21, 0.0050), 0.0008, None, S(0.33, 0.33, 0.34))
    put(g, s, (2.70, 1.83, f + 0.018), 0.0)
    nail += [(2.684, 1.820), (2.716, 1.820)]
    g.mat("iron")
    for x, y in nail:
        rod(g, (x, y, f - 0.002), (x, y + 0.004, f + 0.040), 0.0024, None, 6, iron((x, y, 0), 1), 0.0004)
        turned(g, (x, y + 0.0038, f + 0.0395), (x, y + 0.0042, f + 0.042), [(0, 0.0050), (1, 0.0044)], 8, iron((x, y, 1), 1))
    return [build("szerszamfal", g)]


# ------------------------------------------------------------------ the bench

def vice(g):
    """An old bench vice, its jaws along x, screw towards +z, standing on the origin."""
    paint = S(0.13, 0.24, 0.28)

    def pc(l, p):
        return worn(mul(paint, 1 + 0.1 * fbm(p, 20, 2)), 0.75 * (0.35 + 0.8 * fbm(p, 24, 5)))
    g.mat("painted_steel")
    lathe(g, [(0.0, 0.0), (0.078, 0.0), (0.080, 0.004), (0.080, 0.012), (0.062, 0.018), (0.052, 0.040), (0.0, 0.042)], 28, lambda t, k, p: pc(None, p), close=False)
    box(g, (0, 0.066, -0.030), (0.070, 0.062, 0.120), 0.012, None, pc)
    box(g, (0, 0.094, -0.012), (0.150, 0.062, 0.036), 0.007, None, pc, lambda l: (l[0] * (1 - 0.10 * (0.031 - l[1]) / 0.062), l[1], l[2]))
    box(g, (0, 0.094, 0.050), (0.150, 0.062, 0.034), 0.007, None, pc, lambda l: (l[0] * (1 - 0.10 * (0.031 - l[1]) / 0.062), l[1], l[2]))
    box(g, (0, 0.056, 0.072), (0.050, 0.040, 0.120), 0.006, None, pc)
    g.mat("steel")
    for z in (0.0075, 0.0315):
        box(g, (0, 0.113, z), (0.146, 0.022, 0.007), 0.0012, None, lambda l, p: steel(p, 3, 1.1))
    for sx in (-1, 1):
        rod(g, (sx * 0.020, 0.056, 0.060), (sx * 0.020, 0.056, 0.133), 0.0058, None, 10, steel((sx, 0, 0), 2))
    turned(g, (0, 0.056, 0.128), (0, 0.056, 0.178), [(0, 0.011), (0.3, 0.011), (0.36, 0.017), (0.9, 0.017), (1, 0.013)], 14, lambda t, k, p: steel(p, 4))
    rod(g, (-0.105, 0.052, 0.163), (0.082, 0.062, 0.163), 0.0052, None, 10, steel((0, 1, 0), 2))
    for x, y in ((-0.105, 0.052), (0.082, 0.062)):
        lathe(g, [(0.0, -0.0092), (0.006, -0.0072), (0.0092, 0.0), (0.006, 0.0072), (0.0, 0.0092)], 10, STEEL, (x, y, 0.163), close=False)


def toolbox(g):
    red = S(0.60, 0.085, 0.05)

    def pc(l, p):
        return worn(mul(red, 1 + 0.08 * fbm(p, 14, 1)), 0.55 * (0.35 + 0.8 * fbm(p, 20, 3)))
    g.mat("painted_steel")
    box(g, (0, 0.062, 0), (0.44, 0.124, 0.20), 0.006, None, pc)
    for s in (-1, 1):
        box(g, (0, 0.152, s * 0.051), (0.442, 0.052, 0.101), 0.005, rot((1, 0, 0), s * 0.10), pc)
    for x in (-0.16, 0.16):
        box(g, (x, 0.125, 0.104), (0.030, 0.046, 0.005), 0.002, None, S(0.62, 0.62, 0.62) + (0.6,))
    g.mat("steel")
    tube(g, spline([(-0.115, 0.176, 0), (-0.112, 0.205, 0.004), (-0.070, 0.222, 0.006), (0.0, 0.224, 0.006), (0.070, 0.222, 0.006), (0.112, 0.205, 0.004), (0.115, 0.176, 0)], 24), 0.0042, 8, STEEL)
    g.mat("rubber")
    rod(g, (-0.062, 0.224, 0.006), (0.062, 0.224, 0.006), 0.0105, None, 12, S(0.08, 0.08, 0.085))


def radio(g):
    """A pocket-size transistor radio with a leather case and its aerial out."""
    g.mat("leather")
    box(g, (0, 0.062, 0), (0.205, 0.124, 0.050), 0.008, None, S(0.36, 0.20, 0.11))
    g.mat("steel")
    box(g, (-0.036, 0.058, 0.0255), (0.104, 0.092, 0.004), 0.0015, None, S(0.62, 0.58, 0.46))
    for i in range(9):
        box(g, (-0.036, 0.022 + i * 0.009, 0.0280), (0.092, 0.0030, 0.0016), 0.0006, None, S(0.20, 0.18, 0.15))
    g.mat("plastic")
    box(g, (0.056, 0.088, 0.0255), (0.066, 0.030, 0.004), 0.0015, None, S(0.88, 0.84, 0.70))
    box(g, (0.064, 0.088, 0.0280), (0.0016, 0.026, 0.0010), 0.0003, None, S(0.75, 0.10, 0.06))
    turned(g, (0.056, 0.042, 0.024), (0.056, 0.042, 0.036), [(0, 0.0195), (0.75, 0.0190), (1, 0.0165)], 24, lambda t, k, p: S(0.86, 0.82, 0.70) if k > 3 else S(0.16, 0.14, 0.12))
    g.mat("steel")
    a, b = np.array([-0.092, 0.120, -0.014]), np.array([-0.215, 0.345, -0.030])
    for i, r in enumerate((0.0030, 0.0024, 0.0018)):
        rod(g, a + (b - a) * i / 3, a + (b - a) * (i + 1) / 3, r, None, 8, S(0.74, 0.74, 0.74))
    lathe(g, [(0.0, -0.0038), (0.0038, 0.0), (0.0, 0.0038)], 8, STEEL, b, close=False)
    g.mat("leather")
    tube(g, spline([(-0.085, 0.124, 0.012), (-0.055, 0.150, 0.020), (0.0, 0.158, 0.024), (0.055, 0.150, 0.020), (0.085, 0.124, 0.012)], 18), 0.0075, 8, S(0.32, 0.17, 0.09), ry=0.0016, up=(0, 1, 0.3), square=0.7)


def oil_can(g):
    g.mat("painted_steel")
    grn = S(0.14, 0.30, 0.18)
    pc = lambda t, k, p: worn(grn, 0.7 * (0.35 + 0.8 * fbm(p, 22, 3)))
    lathe(g, [(0.0, 0.0), (0.046, 0.0), (0.048, 0.004), (0.048, 0.012), (0.044, 0.040), (0.030, 0.062), (0.014, 0.074), (0.0135, 0.086), (0.0, 0.087)], 24, pc, close=False)
    g.mat("steel")
    tube(g, spline([(0, 0.084, 0), (0.004, 0.120, 0), (0.024, 0.160, 0), (0.058, 0.190, 0)], 16), np.linspace(0.0068, 0.0020, 16), 8, S(0.70, 0.54, 0.26))
    tube(g, spline([(-0.044, 0.030, 0), (-0.072, 0.044, 0), (-0.074, 0.074, 0), (-0.050, 0.090, 0), (-0.013, 0.082, 0)], 16), 0.0060, 8, STEEL, ry=0.0016, up=(0, 0, 1) and (0.3, 1, 0), square=0.6)


def plane(g):
    """A jack plane left on its side of the bench."""
    beech = S(0.70, 0.50, 0.31)
    g.mat("wood")
    box(g, (0, 0.030, 0), (0.25, 0.058, 0.062), 0.004, None, lambda l, p: mul(beech, 0.95 + 0.12 * fbm(p, 14, 2)))
    tube(g, spline([(-0.095, 0.052, 0), (-0.092, 0.085, 0), (-0.078, 0.112, 0), (-0.055, 0.118, 0)], 14), np.linspace(0.013, 0.010, 14), 10, mul(beech, 0.8), ry=0.010, up=(0, 0, 1))
    turned(g, (0.090, 0.055, 0), (0.090, 0.092, 0), [(0, 0.010), (0.3, 0.008), (0.7, 0.016), (1, 0.010)], 14, mul(beech, 0.8))
    g.mat("steel")
    box(g, (-0.012, 0.082, 0), (0.005, 0.110, 0.046), 0.001, rot((0, 0, 1), 0.75), lambda l, p: steel(p, 3))
    g.mat("wood")
    box(g, (0.002, 0.082, 0), (0.014, 0.080, 0.044), 0.003, rot((0, 0, 1), 0.75), mul(beech, 0.85))


def tin(g, at, r, h, col, label, drip=None, lid=True, seed=1):
    at = np.asarray(at, float)
    g.mat("painted_steel")
    prof = [(0.0, 0.002), (r - 0.003, 0.002), (r, 0.0), (r + 0.0012, 0.003), (r, 0.006), (r, h * 0.16), (r, h * 0.84), (r, h - 0.006), (r + 0.0016, h - 0.003), (r, h), (r - 0.005, h), (r - 0.007, h - 0.004), (0.0, h - 0.004)]

    def pc(t, k, p):
        c = label if 4 < k < 8 or (k in (5, 6)) else col
        c = worn(c, 0.4 * (0.3 + 0.8 * fbm((math.cos(t) * r * 8, p[1] * 8, math.sin(t) * r * 8), 2.0, seed)))
        if drip is not None and k >= 5:
            q = fbm((math.cos(t) * 2, seed, math.sin(t) * 2), 1.8, seed)
            if p[1] > h * (0.86 - 0.9 * max(0.0, q)):
                c = drip
        return c
    lathe(g, prof, 26, pc, at, close=False)
    g.mat("steel")
    tube(g, [at + np.array([math.cos(a) * (r + 0.002), h * 0.80 - math.sin(a) * (r * 0.9 if math.sin(a) > 0 else 0) * 0.75, math.sin(a) * (r + 0.004)]) for a in np.linspace(0, math.pi, 18)], 0.0014, 5, STEEL)


def crate(g, at, size, seed=1, a=0.0, base=S(0.66, 0.52, 0.35), fill=None):
    """A slatted fruit crate."""
    s = len(g.v)
    g.mat("wood")
    w, h, d = size
    for sx in (-1, 1):
        for sz in (-1, 1):
            beam(g, (sx * (w / 2 - 0.014), 0, sz * (d / 2 - 0.014)), (sx * (w / 2 - 0.014), h + 0.012, sz * (d / 2 - 0.014)), 0.024, 0.024, (1, 0, 0), seed + sx + sz * 2, base, 1)
    n = max(2, int(h / 0.075))
    sl = h / n
    for i in range(n):
        y = sl * (i + 0.5)
        for sz in (-1, 1):
            beam(g, (-w / 2, y, sz * (d / 2 + 0.003)), (w / 2, y, sz * (d / 2 + 0.003)), sl - 0.014, 0.008, (0, 1, 0), seed + i * 1.3 + sz, base, 2, 0.002)
        for sx in (-1, 1):
            beam(g, (sx * (w / 2 + 0.003), y, -d / 2 + 0.004), (sx * (w / 2 + 0.003), y, d / 2 - 0.004), sl - 0.014, 0.008, (0, 1, 0), seed + i * 2.3 + sx, base, 1, 0.002)
    m = max(3, int(d / 0.08))
    for i in range(m):
        z = -d / 2 + d * (i + 0.5) / m
        beam(g, (-w / 2 + 0.004, 0.010, z), (w / 2 - 0.004, 0.010, z), d / m - 0.010, 0.008, (0, 0, 1), seed + i, mul(base, 0.85), 1)
    if fill:
        fill(g)
    g.move(rot((0, 1, 0), a), at, s)


def pad():
    x0, x1 = BENCH
    xm = (x0 + x1) / 2
    zf, zb = BENCH_Z + 0.36, BENCH_Z - 0.36
    y = BENCH_Y
    g = Geo().mat("wood")
    oak = S(0.55, 0.39, 0.23)

    def top(q, x, p, seed=0.0):
        c = mul(oak, 1 + 0.12 * fbm(p, 7, seed))
        c = mix(c, S(0.12, 0.09, 0.07), 0.75 * smooth(0.28, 0.62, fbm((p[0], 0, p[2]), 3.2, 4)))      # oil
        c = mix(c, S(0.66, 0.62, 0.50), 0.85 * smooth(0.52, 0.60, fbm((p[0], 0, p[2]), 9.0, 11)))        # paint
        return mix(c, mul(oak, 1.35), 0.4 * smooth(zf - 0.10, zf, p[2]))
    n = 4
    dz = (zf - zb) / n
    for i in range(n):
        board(g, (x0, y - 0.029, zb + dz * (i + 0.5)), (x1, y - 0.029, zb + dz * (i + 0.5)), dz - 0.003, 0.058, (0, 0, 1), top, 0.005, 24, 0.0008, i * 2.2)
    leg = S(0.50, 0.37, 0.24)
    for x in (x0 + 0.10, xm, x1 - 0.10):
        for z in (zf - 0.07, zb + 0.07):
            beam(g, (x, FLOOR, z), (x, y - 0.058, z), 0.088, 0.088, (1, 0, 0), x + z, leg, 2)
        beam(g, (x, 0.32, zb + 0.09), (x, 0.32, zf - 0.09), 0.036, 0.075, (1, 0, 0), x * 2, leg, 1)
        beam(g, (x, y - 0.10, zb + 0.09), (x, y - 0.10, zf - 0.09), 0.036, 0.080, (1, 0, 0), x * 3, leg, 1)
    beam(g, (x0 + 0.06, y - 0.115, zf - 0.020), (xm - 0.45, y - 0.115, zf - 0.020), 0.110, 0.028, (0, 1, 0), 5.1, leg, 2)
    beam(g, (xm + 0.45, y - 0.115, zf - 0.020), (x1 - 0.06, y - 0.115, zf - 0.020), 0.110, 0.028, (0, 1, 0), 5.3, leg, 2)
    # the drawer, not quite shut
    beam(g, (xm - 0.42, y - 0.118, zf + 0.012), (xm + 0.42, y - 0.118, zf + 0.012), 0.112, 0.024, (0, 1, 0), 6.1, mul(leg, 1.15), 2)
    for s in (-1, 1):
        beam(g, (xm + s * 0.40, y - 0.118, zf - 0.30), (xm + s * 0.40, y - 0.118, zf), 0.080, 0.014, (0, 1, 0), 6.5 + s, leg, 1)
    g.mat("iron")
    for x in (xm - 0.16, xm + 0.16):
        tube(g, spline([(x - 0.038, y - 0.108, zf + 0.024), (x - 0.034, y - 0.124, zf + 0.038), (x, y - 0.130, zf + 0.044), (x + 0.034, y - 0.124, zf + 0.038), (x + 0.038, y - 0.108, zf + 0.024)], 14), 0.0040, 7, iron((x, 0, 0), 2))
        for s in (-1, 1):
            screw(g, (x + s * 0.038, y - 0.106, zf + 0.024), (0, 0, 1), 0.0085, iron((x, s, 0), 3))
    # the shelf underneath
    g.mat("wood")
    for i in range(4):
        z = zb + 0.13 + i * 0.155
        beam(g, (x0 + 0.04, 0.372, z), (x1 - 0.04, 0.372, z), 0.145, 0.022, (0, 0, 1), 7 + i, WOOD, 4)
    out = [build("pad", g)]
    # --- what lies on it and under it
    g = Geo()
    s = len(g.v)
    vice(g)
    g.move(rot((0, 1, 0), 0.0) * 1.35, (x0 + 0.27, y, zf - 0.135), s)
    s = len(g.v)
    toolbox(g)
    g.move(rot((0, 1, 0), 0.10), (x1 - 0.42, y, zb + 0.20), s)
    s = len(g.v)
    radio(g)
    g.move(rot((0, 1, 0), 0.22) * 1.15, (x1 - 0.95, y, zb + 0.15), s)
    s = len(g.v)
    oil_can(g)
    g.move(rot((0, 1, 0), -0.5) * 1.2, (x0 + 0.60, y, zb + 0.18), s)
    s = len(g.v)
    plane(g)
    g.move(rot((0, 1, 0), 0.35) * 1.25, (x0 + 0.92, y, zf - 0.24), s)
    # shavings by the plane
    g.mat("wood")
    rnd = random.Random(5)
    for i in range(13):
        c = np.array([x0 + 1.12 + rnd.uniform(-0.17, 0.22), y, zf - 0.17 + rnd.uniform(-0.13, 0.13)])
        r, tw, a0 = rnd.uniform(0.010, 0.017), rnd.uniform(1.3, 2.6), rnd.uniform(0, TAU)
        ax = np.array([math.cos(a0), 0, math.sin(a0)])
        sd = np.array([-ax[2], 0, ax[0]])
        n = 34
        pts, ups = [], []
        for u in np.linspace(-1.2, TAU * tw, n):
            q = r * (1 - 0.45 * max(u, 0) / (TAU * tw))
            o = sd * math.sin(u) * q - np.array([0, 1.0, 0]) * math.cos(u) * q
            pts.append(c + np.array([0, r + 0.001, 0]) + o + ax * 0.0016 * u)
            ups.append(unit(o))
        if rnd.random() < 0.6:            # its tail runs out along the bench
            pts[0] = pts[2] - sd * 0.030 - np.array([0, pts[2][1] - y - 0.001, 0])
            pts[1] = pts[2] - sd * 0.014 - np.array([0, pts[2][1] - y - 0.0014, 0]) * 0.8
            ups[0] = ups[1] = np.array([0, -1.0, 0])
        tone = rnd.uniform(0.85, 1.12)
        tube(g, np.array(pts), rnd.uniform(0.008, 0.013), 4, lambda k, j, p, tone=tone: mul(S(0.86, 0.70, 0.48), tone * (0.92 + 0.08 * (k % 2))), ry=0.0005, up=lambda k, U=ups: U[k], square=1.0, caps="flat")
    # a mug with a pencil and a brush in it, a jar lid of screws
    g.mat("enamel")
    mx, mz = x1 - 0.16, zf - 0.14
    lathe(g, [(0.0, 0.004), (0.034, 0.003), (0.037, 0.0), (0.039, 0.004), (0.040, 0.080), (0.041, 0.083), (0.0385, 0.083), (0.037, 0.079), (0.036, 0.010), (0.0, 0.009)], 26,
          lambda t, k, p: S(0.86, 0.85, 0.79) if k not in (5, 6) else S(0.12, 0.22, 0.45), (mx, y, mz), close=False)
    tube(g, spline([(mx + 0.039, y + 0.066, mz), (mx + 0.062, y + 0.064, mz + 0.003), (mx + 0.066, y + 0.040, mz + 0.004), (mx + 0.040, y + 0.020, mz)], 14), 0.0052, 8, S(0.86, 0.85, 0.79), ry=0.0040, up=(0, 0, 1))
    g.mat("painted")
    rod(g, (mx - 0.018, y + 0.012, mz + 0.01), (mx + 0.030, y + 0.160, mz - 0.02), 0.0038, None, 6, S(0.82, 0.56, 0.06))
    rod(g, (mx + 0.014, y + 0.012, mz), (mx - 0.034, y + 0.150, mz + 0.014), 0.0036, None, 6, S(0.60, 0.09, 0.05))
    # a snail shell somebody could not throw away is put on the window sill by the game
    # under the bench: a crate, tins, a sack of plaster and the cable drum
    crate(g, (x0 + 0.44, 0.384, BENCH_Z - 0.02), (0.46, 0.20, 0.32), 3, 0.06)
    tin(g, (x0 + 0.86, 0.384, BENCH_Z + 0.06), 0.082, 0.185, S(0.60, 0.61, 0.62), S(0.16, 0.34, 0.52), S(0.68, 0.66, 0.55), seed=2)
    tin(g, (x0 + 1.05, 0.384, BENCH_Z - 0.08), 0.082, 0.185, S(0.60, 0.61, 0.62), S(0.48, 0.12, 0.08), S(0.15, 0.28, 0.22), seed=5)
    tin(g, (x0 + 0.99, 0.384 + 0.0, BENCH_Z + 0.14), 0.052, 0.110, S(0.58, 0.59, 0.60), S(0.75, 0.58, 0.14), None, seed=8)
    cx, cz = xm + 0.62, BENCH_Z + 0.02
    g.mat("plastic")
    for s in (-1, 1):                     # an orange cable drum on its stand
        rod(g, (cx, 0.384 + 0.142, cz + s * 0.052), (cx, 0.384 + 0.142, cz + s * 0.060), 0.128, None, 36, S(0.85, 0.32, 0.05), 0.002)
        g.mat("steel")
        tube(g, spline([(cx - 0.115, 0.388, cz + s * 0.074), (cx - 0.02, 0.388 + 0.150, cz + s * 0.074), (cx, 0.388 + 0.165, cz + s * 0.074), (cx + 0.02, 0.388 + 0.150, cz + s * 0.074), (cx + 0.115, 0.388, cz + s * 0.074)], 24), 0.0050, 8, S(0.16, 0.16, 0.17))
        g.mat("plastic")
    g.mat("rubber")
    pts = []
    for lay in range(3):
        for t in range(9):
            for a in range(12):
                pts.append((cx + math.cos(TAU * a / 12) * (0.075 + lay * 0.0115), 0.384 + 0.142 + math.sin(TAU * a / 12) * (0.075 + lay * 0.0115), cz + (-0.044 + 0.0104 * (t + a / 12)) * (1 if lay % 2 == 0 else -1)))
    tube(g, pts, 0.0056, 5, S(0.09, 0.09, 0.095), caps="flat")
    tube(g, spline([pts[-1], (cx + 0.12, 0.45, cz + 0.02), (cx + 0.20, 0.392, cz + 0.06), (cx + 0.32, 0.391, cz + 0.02), (cx + 0.40, 0.391, cz + 0.09)], 26), 0.0052, 6, S(0.09, 0.09, 0.095))
    out.append(build("pad_dolgok", g))
    return out


# ------------------------------------------------------------------ the left wall

def spade(g):
    """Hanging by its D handle from the origin, the blade at the bottom."""
    ash = S(0.62, 0.46, 0.28)
    wood = lambda i, j, p: mix(mul(ash, 1 + 0.10 * fbm((p[0], p[1] * 0.3, p[2]), 20, 2)), S(0.30, 0.22, 0.14), 0.45 * smooth(0.0, 0.6, fbm(p, 9, 4)))
    g.mat("wood")
    rod(g, (-0.052, 0, 0), (0.052, 0, 0), 0.0150, None, 14, S(0.56, 0.40, 0.23), 0.004)
    for s in (-1, 1):
        tube(g, spline([(s * 0.046, 0.002, 0), (s * 0.046, -0.034, 0), (s * 0.026, -0.080, 0), (s * 0.004, -0.115, 0)], 14), 0.0092, 8, wood, ry=0.0110, up=(0, 0, 1))
    tube(g, spline([(0, -0.100, 0), (0, -0.40, 0.002), (0, -0.78, 0)], 14), np.linspace(0.0160, 0.0178, 14), 12, wood)
    g.mat("steel")
    turned(g, (0, -0.70, 0), (0, -0.86, 0.001), [(0, 0.0195), (0.05, 0.0202), (0.7, 0.0200), (1.0, 0.0140)], 14, lambda t, k, p: steel(p, 2))
    nu, nv = 12, 12
    top, low = [], []
    for ids, off, dk in ((top, 0.0014, 1.0), (low, -0.0014, 0.9)):
        for j in range(nv + 1):
            v = j / nv
            r = []
            for i in range(nu + 1):
                u = 2 * i / nu - 1
                w = 0.090 * (1 - 0.10 * v ** 2)
                y = -0.820 - 0.265 * v - 0.030 * v * (1 - u * u) + (0.012 * (1 - v) ** 3) * (1 - abs(u))
                z = -0.012 * (1 - u * u) * (1 - 0.6 * v) + 0.010 * v * v + 0.014 * math.exp(-(u / 0.16) ** 2) * math.exp(-(v / 0.33) ** 2)
                c = steel((u, v, 0), 6, 1.05)
                c = mix(c, S(0.27, 0.20, 0.13), 0.85 * smooth(0.35, 0.75, v + 0.35 * fbm((u, v, 3), 2.2, 4)))
                r.append(g.vert((u * w, y, z + off), mul(c, dk)))
            ids.append(r)
    xy = lambda q: [(g.v[k][0], g.v[k][1]) for k in q]
    for j in range(nv):
        for i in range(nu):
            q = (top[j][i], top[j + 1][i], top[j + 1][i + 1], top[j][i + 1])
            g.face(q, xy(q))
            q = (low[j][i], low[j][i + 1], low[j + 1][i + 1], low[j + 1][i])
            g.face(q, xy(q))
    rim = [(0, i) for i in range(nu)] + [(j, nu) for j in range(nv)] + [(nv, i) for i in range(nu, 0, -1)] + [(j, 0) for j in range(nv, 0, -1)]
    for (j0, i0), (j1, i1) in zip(rim, rim[1:] + rim[:1]):
        q = (top[j0][i0], top[j1][i1], low[j1][i1], low[j0][i0])
        g.face(q, xy(q))
    for s in (-1, 1):                     # the treads
        box(g, (s * 0.056, -0.8195, 0.002), (0.066, 0.004, 0.018), 0.001, None, STEEL)


def fork(g):
    """Hung by its tines' shoulders, handle down: the origin is where the nail holds it."""
    ash = S(0.58, 0.43, 0.27)
    g.mat("wood")
    tube(g, spline([(0, -0.10, 0), (0.002, -0.6, 0.003), (0, -1.22, 0)], 16), np.linspace(0.0150, 0.0170, 16), 12, lambda i, j, p: mul(ash, 1 + 0.12 * fbm((p[0], p[1] * 0.3, p[2]), 18, 6)))
    g.mat("iron")
    turned(g, (0, -0.030, 0), (0, -0.170, 0), [(0, 0.011), (0.3, 0.0165), (1, 0.0180)], 12, lambda t, k, p: iron(p, 1))
    bow = spline([(-0.093, 0.040, 0.0), (-0.086, 0.012, 0), (-0.045, 0.000, 0), (0.045, 0.000, 0), (0.086, 0.012, 0), (0.093, 0.040, 0)], 26)
    tube(g, bow, 0.0072, 8, lambda i, j, p: iron(p, 2), square=0.4)
    for i in range(4):
        x = -0.093 + 0.062 * i
        a = 0.040 if i in (0, 3) else -0.002
        tube(g, spline([(x, a, 0), (x, 0.12, 0.006), (x, 0.22, 0.014), (x, 0.312, 0.008)], 14), np.linspace(0.0066, 0.0018, 14), 7, lambda k, j, p: mix(iron(p, 3), S(0.52, 0.52, 0.52), 0.7 * smooth(0.20, 0.30, p[1])), square=0.3)


def broom(g):
    """A sorghum broom: a stick and a tied fan of straw, hanging upside down by the straw's binding."""
    rnd = random.Random(9)
    g.mat("wood")
    tube(g, spline([(0, 0.06, 0), (0.003, -0.5, 0), (0, -1.12, 0)], 14), 0.0132, 10, lambda i, j, p: mul(S(0.70, 0.56, 0.36), 1 + 0.1 * fbm((p[0], p[1] * 0.3, p[2]), 18, 6)))
    g.mat("cane")
    straw = S(0.80, 0.62, 0.30)
    for i in range(120):
        u, v = rnd.uniform(-1, 1), rnd.uniform(-1, 1)
        x0_, z0_ = u * 0.024, v * 0.015
        L = 0.34 + 0.05 * (1 - u * u) + rnd.uniform(-0.02, 0.012)
        x1_, z1_ = u * 0.150 + rnd.uniform(-0.006, 0.006), v * 0.026 + rnd.uniform(-0.004, 0.004)
        c = mul(straw, rnd.uniform(0.72, 1.12))
        tube(g, [(x0_, -0.02, z0_), (x0_ * 1.3 + (x1_ - x0_) * 0.10, 0.09, z0_ * 1.1), (x0_ + (x1_ - x0_) * 0.52, L * 0.60, (z0_ + z1_) / 2), (x1_, L, z1_)], [0.0036, 0.0034, 0.0026, 0.0011], 4,
             lambda k, j, p, c=c, L=L: mix(c, S(0.42, 0.30, 0.17), 0.6 * smooth(L * 0.75, L, p[1])), caps="flat")
    g.mat("canvas")
    for y, w, cc in ((0.005, 0.029, S(0.60, 0.10, 0.08)), (0.045, 0.037, S(0.60, 0.10, 0.08)), (0.120, 0.060, S(0.14, 0.25, 0.42))):
        for d in (0, 0.0042, 0.0084):
            tube(g, [(math.cos(a) * w * (1 + d), y + d, math.sin(a) * 0.0195) for a in np.linspace(0, TAU, 26, endpoint=False)], 0.0021, 5, cc, closed=True)


def hose(g):
    """A garden hose looped over a sheet-iron hanger; the wall is behind (-z)."""
    rnd = random.Random(4)
    g.mat("iron")
    arc = [(math.cos(a) * 0.112, math.sin(a) * 0.075, 0.060) for a in np.linspace(math.pi * 0.06, math.pi * 0.94, 18)]
    tube(g, arc, 0.058, 8, lambda i, j, p: iron(p, 1), ry=0.0016, up=lambda i: unit((arc[i][0], arc[i][1] * 1.4, 0)), square=0.9, caps="flat")
    box(g, (0, 0.030, 0.003), (0.090, 0.140, 0.004), 0.001, None, lambda l, p: iron(p, 2))
    for y in (-0.02, 0.085):
        screw(g, (0, y, 0.005), (0, 0, 1), 0.007, iron((0, y, 0), 3))
    g.mat("rubber")
    pts = []
    n = 26
    for t in range(8):
        drop, wd, z = rnd.uniform(-0.035, 0.055), rnd.uniform(-0.016, 0.026), 0.016 + 0.0125 * t + rnd.uniform(-0.002, 0.002)
        lay = 0.013 * (t % 2)
        for i in range(n):
            a = math.pi / 2 - TAU * i / n
            c, s = math.cos(a), math.sin(a)
            x = c * (0.150 + wd + lay) if s < 0.35 else c * (0.138 + lay)
            y = 0.093 + lay + 0.0 if s > 0.97 else (0.012 + s * (0.082 + lay) if s > 0 else 0.012 + s * (0.300 + drop))
            pts.append((x, y, z + 0.012 * i / n))
    grn = S(0.13, 0.34, 0.16)
    P = spline(pts, len(pts) * 2)
    tube(g, P, 0.0088, 7, lambda i, j, p: mul(grn if j not in (1,) else S(0.62, 0.62, 0.20), 0.92 + 0.12 * fbm(p, 14, 3)))
    # the end with its brass nozzle hangs down
    e = P[-1]
    end = spline([e, e + (0.030, -0.06, 0.010), e + (0.060, -0.22, 0.006), e + (0.052, -0.42, 0.000)], 18)
    tube(g, end, 0.0088, 7, grn)
    g.mat("steel")
    br = S(0.72, 0.54, 0.22)
    turned(g, end[-1] + (0, 0.018, 0), end[-1] + (-0.001, -0.085, 0), [(0, 0.0115), (0.18, 0.0125), (0.22, 0.0108), (0.45, 0.0118), (0.60, 0.0080), (0.90, 0.0066), (1, 0.0080)], 14, br)


def watering_can(g):
    """Galvanised, standing on the origin, the spout towards +x."""
    zinc = S(0.60, 0.63, 0.64)

    def zc(t, k, p):
        q = fbm((math.cos(t) * 0.1, p[1], math.sin(t) * 0.1), 38, 3)
        c = mul(zinc, 0.86 + 0.34 * smooth(-0.4, 0.5, q))
        return mix(c, S(0.36, 0.27, 0.18), 0.5 * smooth(0.05, 0.0, p[1]))
    g.mat("steel")
    lathe(g, [(0.0, 0.006), (0.108, 0.006), (0.112, 0.0), (0.114, 0.004), (0.112, 0.014), (0.110, 0.060), (0.112, 0.064), (0.110, 0.068), (0.108, 0.200), (0.110, 0.205), (0.107, 0.209), (0.098, 0.206),
              (0.099, 0.060), (0.098, 0.012), (0.0, 0.011)], 36, zc, sx=1.12, sz=0.92, close=False)
    lid = [(math.cos(a) * 0.108 * 1.12, 0.206, math.sin(a) * 0.108 * 0.92) for a in np.linspace(-math.pi / 2, math.pi / 2, 15)]
    for f in (1, -1):                     # the half lid over the front, seen from above and below
        dy = 0.0006 * f
        c = [g.vert((p[0], p[1] + dy, p[2]), zc(0, 0, p)) for p in lid]
        m = [g.vert((p[0] * 0.55, 0.224 + dy, p[2] * 0.90), zc(0, 0, p)) for p in lid]
        b = [g.vert((0.0, 0.226 - 0.010 * abs(p[2]) / 0.1 + dy, p[2] * 0.96), zc(0, 0, p)) for p in lid]
        for r0, r1 in ((c, m), (m, b)):
            for i in range(14):
                q = (r0[i], r1[i], r1[i + 1], r0[i + 1])
                g.face(q if f > 0 else q[::-1], [(0, 0), (0, 0.05), (0.02, 0.05), (0.02, 0)])
    tube(g, spline([(0.105, 0.040, 0), (0.180, 0.085, 0), (0.270, 0.185, 0), (0.345, 0.285, 0)], 18), np.linspace(0.026, 0.0125, 18), 12, lambda i, j, p: zc(j, 0, p))
    tip = np.array([0.345, 0.285, 0])
    d = unit((0.075, 0.10, 0))
    turned(g, tip - d * 0.010, tip + d * 0.052, [(0, 0.0125), (0.30, 0.0140), (0.80, 0.0400), (0.86, 0.0425), (0.94, 0.0410), (1, 0.0300)], 20, lambda t, k, p: zc(t, k, p))
    tube(g, [(0.118, 0.196, 0), (0.200, 0.200, 0), (0.262, 0.196, 0)], 0.0042, 6, zinc)
    for z in (0,):                        # carrying handle over the top and the one behind
        tube(g, spline([(0.088, 0.204, 0), (0.080, 0.275, 0), (0.0, 0.318, 0), (-0.090, 0.292, 0), (-0.158, 0.215, 0), (-0.168, 0.130, 0), (-0.122, 0.060, 0)], 34), 0.0080, 10, lambda i, j, p: zc(j, 0, p), ry=0.0056, up=(0, 0, 1))


def straw_hat(g):
    """Hanging on a nail by its crown, the opening to the wall (-z)."""
    g.mat("cane")
    prof = [(0.0, 0.112), (0.050, 0.110), (0.074, 0.100), (0.083, 0.080), (0.088, 0.030), (0.092, 0.012), (0.105, 0.006), (0.140, 0.004), (0.176, 0.010), (0.178, 0.007), (0.140, 0.0005), (0.100, 0.002), (0.088, 0.010),
            (0.084, 0.030), (0.079, 0.078), (0.070, 0.096), (0.0, 0.106)]
    M = np.array([[1, 0, 0], [0, 0, 1], [0, 1, 0]], float) @ np.eye(3)
    straw = S(0.86, 0.70, 0.40)
    lathe(g, prof, 48, lambda t, k, p: mul(straw, (0.86 if int(t / TAU * 48) % 2 else 1.0) * (0.95 + 0.1 * fbm(p, 20, 2)) * (0.6 if k > 10 else 1.0)), M=M, rmod=lambda t, k: 0.006 * math.sin(t * 2 + 0.6) * (1 if 6 < k < 10 else 0), close=False)
    g.mat("canvas")
    tube(g, [(math.cos(a) * 0.0905, math.sin(a) * 0.0905, 0.026) for a in np.linspace(0, TAU, 40, endpoint=False)], 0.0012, 6, S(0.50, 0.10, 0.08), closed=True, ry=0.0125, up=(0, 0, 1), square=0.8)


def kerti():
    g = Geo()
    R = np.array([[0, 0, 1], [0, 1, 0], [-1, 0, 0]], float)      # the wall plane (x, y, z out) turned to face +x
    # what the garden needs hangs outside on the wall that looks at it, all of it under the pipe that
    # comes down across the boards to the rain barrel
    x = W / 2 + 0.022

    def on(fn, z, y, off, a=0.0):
        s = len(g.v)
        fn(g)
        g.move(R @ rot((0, 0, 1), a), (x + off, y, z), s)

    def nail(z, y, L=0.05):
        g.mat("iron")
        rod(g, (x - 0.002, y, z), (x + L, y + L * 0.22, z), 0.0034, None, 7, iron((z, y, 0), 1), 0.0006)
    on(broom, -1.30, 1.31, 0.042, 0.02)
    nail(-1.340, 1.296)
    nail(-1.262, 1.296)
    on(fork, -0.95, 1.43, 0.034, -0.015)
    nail(-0.985, 1.418)
    nail(-0.915, 1.418)
    on(spade, -0.60, 1.55, 0.040, 0.02)
    nail(-0.620, 1.530)
    nail(-0.575, 1.530)
    on(hose, -0.12, 1.22, 0.0)
    # inside: grandpa's straw hat over the window
    x = -IN_X
    on(straw_hat, -0.05, 2.20, 0.012, 0.25)
    # under the window: the watering can, a crate of flower pots
    s = len(g.v)
    watering_can(g)
    g.move(rot((0, 1, 0), 0.5) * 1.05, (x + 0.27, FLOOR, 0.10), s)

    def pots(g):
        g.mat("clay")
        clay = S(0.66, 0.36, 0.23)
        for i, (px, pz, k, n) in enumerate(((-0.12, -0.05, 1.0, 3), (0.055, -0.045, 1.1, 2), (0.05, 0.085, 0.8, 1), (-0.10, 0.09, 0.85, 1))):
            for j in range(n):
                r, h = 0.058 * k, 0.105 * k
                prof = [(0.0, 0.004), (r * 0.62, 0.002), (r * 0.64, 0.0), (r * 0.66, 0.003), (r * 0.90, h * 0.74), (r * 0.98, h * 0.75), (r * 1.0, h * 0.98), (r * 0.98, h), (r * 0.90, h), (r * 0.86, h * 0.74), (r * 0.58, 0.012), (0.0, 0.010)]
                lathe(g, prof, 22, lambda t, q, p: mix(mul(clay, 0.92 + 0.14 * fbm(p, 24, i)), S(0.80, 0.74, 0.64), 0.4 * smooth(0.1, 0.6, fbm(p, 18, 7 + i))), (px, 0.018 + j * 0.030, pz), close=False)
    crate(g, (x + 0.23, FLOOR, -0.62), (0.42, 0.17, 0.32), 21, math.pi / 2 + 0.05, fill=pots)
    return [build("kerti", g)]


# ------------------------------------------------------------------ the shelf

def fuggolampa():
    """An enamelled shade on its flex; the bulb's middle is the origin."""
    g = Geo().mat("glaze")
    prof = [(0.032, 0.088), (0.040, 0.080), (0.060, 0.060), (0.110, 0.030), (0.160, 0.010), (0.168, 0.004), (0.170, -0.002), (0.166, -0.004), (0.158, 0.002), (0.108, 0.022), (0.058, 0.050), (0.036, 0.074), (0.030, 0.080)]
    grn, wht = S(0.10, 0.23, 0.17), S(0.90, 0.88, 0.80)
    lathe(g, prof, 44, lambda t, k, p: worn(grn if k < 7 else wht, 0.5 * smooth(0.1, 0.7, fbm((math.cos(t) * 2, k * 0.4, math.sin(t) * 2), 2.0, 3))))
    g.mat("black")
    turned(g, (0, 0.030, 0), (0, 0.140, 0), [(0, 0.018), (0.2, 0.020), (0.55, 0.030), (0.72, 0.030), (0.80, 0.016), (1, 0.007)], 18, S(0.10, 0.09, 0.085))
    g.mat("rubber")
    tube(g, [(0, 0.135, 0), (0.002, 0.30, 0.001), (0, 0.47, 0)], 0.0036, 6, S(0.08, 0.075, 0.07))
    return [build("fuggolampa", g)]


def falilampa():
    """The swan-neck lamp over the tool panel: its plate on the wall at the origin, the bulb at LAMP_AT."""
    g = Geo().mat("iron")
    lathe(g, [(0.0, 0.0), (0.052, 0.0), (0.052, 0.006), (0.046, 0.012), (0.024, 0.016), (0.018, 0.030), (0.0, 0.030)], 28, lambda t, k, p: iron(p, 2), M=np.array([[1, 0, 0], [0, 0, 1], [0, 1, 0]], float), close=False)
    for a in (0.6, 2.7, 4.8):
        screw(g, (math.cos(a) * 0.037, math.sin(a) * 0.037, 0.0125), (0, 0, 1), 0.0055, iron((a, 0, 0), 4))
    g.mat("painted_steel")
    grn, wht = S(0.10, 0.23, 0.17), S(0.90, 0.88, 0.80)
    neck = spline([(0, 0, 0.024), (0, 0.004, 0.090), (0, 0.060, 0.170), (0, 0.128, 0.270), (0, 0.142, 0.375), (0, 0.092, 0.462), (0, 0.030, 0.492), (0, 0.0, 0.500)], 44)
    tube(g, neck, 0.0095, 12, lambda i, j, p: worn(grn, 0.5 * (0.4 + fbm(p, 14, 2))))
    s = len(g.v)
    g.mat("glaze")
    prof = [(0.024, 0.000), (0.030, -0.006), (0.042, -0.024), (0.080, -0.052), (0.124, -0.076), (0.131, -0.081), (0.133, -0.087), (0.129, -0.089), (0.122, -0.083), (0.078, -0.060), (0.040, -0.032), (0.026, -0.014)]
    lathe(g, prof, 40, lambda t, k, p: worn(grn if k < 6 else wht, 0.5 * smooth(0.1, 0.7, fbm((math.cos(t) * 2, k * 0.4, math.sin(t) * 2), 2.0, 7))), close=False)
    g.mat("black")
    turned(g, (0, 0.010, 0), (0, -0.044, 0), [(0, 0.012), (0.15, 0.022), (0.6, 0.022), (0.75, 0.017), (1, 0.017)], 16, S(0.10, 0.09, 0.085))
    g.move(rot((1, 0, 0), 0.42), (0, 0.004, 0.498), s)
    return [build("falilampa", g)]


def tablak():
    """The name board over the front (its middle is the origin) and the smaller one in the workshop."""
    g = Geo().mat("fal")
    cream = S(0.80, 0.75, 0.60)
    for i, (y, x0, x1) in enumerate(((0.107, -1.16, 1.145), (-0.107, -1.145, 1.165))):
        board(g, (x0, y, 0), (x1, y, 0), 0.208, 0.026, (0, 1, 0), wood_tone(cream, 3.1 + i * 2.2), 0.003, 14, 0.0008, i * 4.4, wear=0.62)
    g.mat("wood")
    for x in (-0.86, 0.0, 0.86):
        beam(g, (x, -0.20, -0.024), (x, 0.20, -0.024), 0.055, 0.022, (1, 0, 0), x + 2, WOOD, 1)
    g.mat("iron")
    for x in (-0.86, 0.86):
        for y in (-0.155, -0.055, 0.055, 0.155):
            screw(g, (x, y, 0.0135), (0, 0, 1), 0.0062, iron((x, y, 0), 3))
    a = build("cegtabla", g)
    g = Geo().mat("fal")
    grn = S(0.16, 0.27, 0.21)
    board(g, (-0.45, 0, 0.012), (0.45, 0, 0.012), 0.20, 0.022, (0, 1, 0), wood_tone(grn, 7.7), 0.003, 8, 0.002, 2.2, wear=0.55)
    g.mat("iron")
    for x in (-0.41, 0.41):
        screw(g, (x, 0.0, 0.0232), (0, 0, 1), 0.0070, iron((x, 0, 0), 3))
    return [a, build("muhelytabla", g)]


def ladak():
    """Fruit crates left by the shed: two on top of each other and one full of kindling. For the yard."""
    out = []
    g = Geo()
    crate(g, (0, 0, 0), (0.56, 0.27, 0.38), 61, 0.04, S(0.50, 0.44, 0.36))
    crate(g, (0.03, 0.288, 0.01), (0.56, 0.27, 0.38), 67, -0.13, S(0.56, 0.47, 0.36))

    def kindling(g):
        rnd = random.Random(3)
        for i in range(26):
            y = 0.045 + 0.030 * (i // 5) + rnd.uniform(0, 0.012)
            z = -0.14 + 0.066 * (i % 5) + rnd.uniform(-0.012, 0.012)
            a = np.array([-0.235 + rnd.uniform(0, 0.05), y, z])
            b = np.array([0.235 - rnd.uniform(0, 0.05), y + rnd.uniform(-0.01, 0.016), z + rnd.uniform(-0.02, 0.02)])
            board(g, a, b, rnd.uniform(0.026, 0.044), rnd.uniform(0.020, 0.034), (0, rnd.uniform(-1, 1), 1), wood_tone(S(0.66, 0.52, 0.36), i * 1.7), 0.003, 1, 0.003, i * 0.9)
    crate(g, (0.62, 0, -0.10), (0.52, 0.24, 0.36), 71, 0.32, S(0.50, 0.44, 0.36), fill=kindling)
    out.append(build("ladak", g))
    return out


def log(g, c, r, L, seed, split=0):
    """A sawn log lying along z: bark outside, pale rings on the ends; split = 1 a half log, 2 a quarter."""
    rnd = random.Random(int(seed * 31) + 7)
    c = np.asarray(c, float)
    a0 = rnd.uniform(0, TAU)
    n = 16 if split == 0 else (11 if split == 1 else 7)
    arc = TAU if split == 0 else (math.pi if split == 1 else math.pi / 2)
    ring = []
    for i in range(n + (0 if split == 0 else 1)):
        a = a0 + arc * i / n
        q = r * (1 + 0.07 * fbm((math.cos(a), math.sin(a), seed), 1.6, seed) + 0.03 * math.sin(a * 7 + seed))
        ring.append((math.cos(a) * q, math.sin(a) * q, 1.0))
    if split == 2:
        ring.append((0.0, 0.0, 0.0))
    # a split piece rests on its bark or on a flat side: turned about its own middle
    P = np.array([(x, y) for x, y, _ in ring])
    m = P.mean(0) if split else np.zeros(2)
    bark, pale = S(0.27, 0.215, 0.165), S(0.74, 0.60, 0.42)
    g.mat("bark")
    m0 = len(g.v)
    zs = [-L / 2, -L / 2 + 0.006, -L * 0.17, L * 0.17, L / 2 - 0.006, L / 2]
    rows = []
    for zi, z in enumerate(zs):
        row = []
        for i, (x, y, o) in enumerate(ring):
            w = 1 + (0.03 * fbm((x * 9, y * 9, z * 4), 1.0, seed) if o else 0)
            k = 0.965 if zi in (0, 5) else 1.0
            col = mul(bark, 0.75 + 0.55 * (0.5 + 0.5 * fbm((x * 14, y * 14, z * 3 + seed), 1.6, seed)))
            if o and fbm((x * 5, y * 5, z * 5 + seed), 1.0, seed + 3) > 0.30:
                col = mix(col, S(0.36, 0.42, 0.22), 0.45)            # a little moss
            row.append(g.vert((c[0] + (x - m[0]) * w * k, c[1] + (y - m[1]) * w * k, c[2] + z), col))
        rows.append(row)
    N = len(ring)
    per = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(np.vstack([P, P[:1]]), axis=0), axis=1))])
    closed = split == 0
    for j in range(len(zs) - 1):
        for i in range(N if closed or split == 2 else N - 1):
            k = (i + 1) % N
            flat = split and (not ring[i][2] or not ring[k][2])
            g.mat("wood" if flat else "bark")
            g.face((rows[j][i], rows[j][k], rows[j + 1][k], rows[j + 1][i]), [(zs[j] + seed, per[i]), (zs[j] + seed, per[i + 1]), (zs[j + 1] + seed, per[i + 1]), (zs[j + 1] + seed, per[i])])
    if split == 1:                        # the split face
        g.mat("wood")
        a, b = [], []
        for j in range(len(zs)):
            a.append(g.vert(g.v[rows[j][0]], mul(pale, 0.95 + 0.1 * fbm((j, seed, 0), 1, 1))))
            b.append(g.vert(g.v[rows[j][-1]], mul(pale, 0.95 + 0.1 * fbm((j, seed, 2), 1, 1))))
        for j in range(len(zs) - 1):
            g.face((b[j], a[j], a[j + 1], b[j + 1]), [(zs[j] + seed, 0), (zs[j] + seed, 2 * r), (zs[j + 1] + seed, 2 * r), (zs[j + 1] + seed, 0)])
    # the ends: rings of colour round the heart, cracks running in from the bark
    for row, s in ((rows[0], -1), (rows[-1], 1)):
        g.mat("wood")
        heart = np.array([c[0] - m[0], c[1] - m[1], c[2] + s * L / 2])
        prev = None
        for q in (1.0, 0.92, 0.70, 0.42, 0.06):
            cur = []
            for i, k in enumerate(row):
                p = heart + (np.array(g.v[k]) - heart) * q
                f = 0.88 + 0.14 * math.sin(q * 34 + seed) - 0.22 * (q > 0.95)
                cr = max(0.0, math.cos(3 * (i / max(1, N)) * TAU + seed * 5)) ** 24 * smooth(0.2, 0.9, q)
                cur.append(g.vert(p, mix(mul(pale, f), S(0.22, 0.15, 0.10), 0.8 * cr)))
            if prev is not None:
                for i in range(N if closed or split == 2 else N - 1):
                    k = (i + 1) % N
                    quad = (prev[i], prev[k], cur[k], cur[i])
                    if len({tuple(np.round(g.v[x], 7)) for x in quad}) < 3:
                        continue
                    uv = [((g.v[x][0] - heart[0]) * 0.3, (g.v[x][1] - heart[1]) * 0.3 + seed) for x in quad]
                    g.face(quad if s > 0 else quad[::-1], uv if s > 0 else uv[::-1])
            prev = cur
    return m0


def farakas():
    """The wood pile between two stakes, 1.5 m long and three quarters of a metre high, with the
    chopping block and the axe in it. x along the pile, the sawn ends towards z."""
    rnd = random.Random(17)
    g = Geo()
    for i in range(2):                    # two poles keep it off the wet ground
        g.mat("wood")
        beam(g, (-0.86, 0.035, -0.14 + 0.28 * i), (0.86, 0.035, -0.14 + 0.28 * i), 0.07, 0.06, (0, 0, 1), i, S(0.40, 0.34, 0.27), 3)
    for sx in (-1, 1):
        for z in (-0.13, 0.13):
            tube(g, spline([(sx * 0.80, -0.05, z), (sx * 0.812, 0.45, z), (sx * 0.83, 0.98, z)], 10), 0.026, 9, lambda i, j, p: mul(S(0.42, 0.34, 0.25), 0.85 + 0.3 * fbm(p, 12, 3)))
    # rows of logs, each lying in the hollows of the one below
    y = 0.065
    row = 0
    L = 0.42
    prev = []
    while row < 7:
        x = -0.765
        cur = []
        while x < 0.72:
            r = rnd.uniform(0.050, 0.078)
            if x + 2 * r > 0.79:
                r = (0.79 - x) / 2
                if r < 0.035:
                    break
            cx = x + r
            # drop it until it touches the row underneath
            cy = y + r
            if prev:
                cy = max([py + math.sqrt(max(0.0, (pr + r) ** 2 - (px - cx) ** 2)) for px, py, pr in prev if abs(px - cx) < pr + r] or [y + r])
            sp = rnd.choice((0, 0, 0, 1)) if row < 6 else 0
            log(g, (cx, cy, rnd.uniform(-0.018, 0.018)), r * 0.985, L * rnd.uniform(0.96, 1.04), row * 13 + len(cur) * 1.37 + 0.3, 0)
            cur.append((cx, cy, r))
            x += 2 * r + 0.001
        prev = cur
        y += 0.10
        row += 1
    out = [build("farakas", g)]
    g = Geo()
    # the block, its top scarred, and the axe left in it
    s = len(g.v)
    log(g, (0, 0, 0), 0.165, 0.40, 77.7, 0)
    M = rot((1, 0, 0), -math.pi / 2)
    g.move(M, (0, 0.20, 0), s)
    s = len(g.v)
    ash = S(0.62, 0.46, 0.28)
    g.mat("wood")
    P = spline([(0, 0.02, 0), (0.004, -0.16, 0), (0.014, -0.34, 0), (0.0, -0.52, 0), (-0.022, -0.60, 0)], 24)
    tube(g, P, np.interp(np.linspace(0, 1, 24), [0, 0.7, 0.92, 1], [0.0165, 0.0150, 0.0185, 0.0170]), 12, lambda i, j, p: mix(mul(ash, 1 + 0.1 * fbm(p, 20, 2)), S(0.26, 0.18, 0.12), 0.4 * smooth(-0.35, -0.5, p[1])), ry=0.0115, up=(0, 0, 1))
    g.mat("steel")
    head = [(-0.052, 0.022), (-0.050, -0.026), (0.020, -0.024), (0.070, -0.040), (0.112, -0.062), (0.122, -0.010), (0.116, 0.046), (0.070, 0.030), (0.020, 0.022)]
    slab(g, head, -0.0150, 0.0150, lambda p: mix(steel(p, 4), S(0.42, 0.10, 0.07), 0.75 * smooth(0.075, 0.045, p[0]) * smooth(0.55, 0.2, fbm(p, 24, 6))), 0.003)
    for i in range(s, len(g.v)):          # ground to an edge
        x, y_, z = g.v[i]
        if x > 0.03 and abs(z) < 0.02:
            g.v[i] = (x, y_, z * max(0.03, 1 - (x - 0.03) / 0.088))
    g.move(rot((0, 1, 0), 0.7) @ rot((0, 0, 1), -1.12) @ rot((0, 0, 1), 0.0), (0.02, 0.485, 0.01), s)
    out.append(build("tonk", g))
    return out


def talicska():
    """The old garden wheelbarrow, wheel towards -x, the handles towards +x."""
    g = Geo()
    paint = S(0.16, 0.30, 0.20)

    def pc(l, p):
        c = worn(mul(paint, 1 + 0.1 * fbm(p, 8, 2)), 0.85 * (0.25 + 0.9 * fbm(p, 12, 5)))
        return mix(c, S(0.36, 0.20, 0.12), 0.5 * smooth(0.1, 0.6, fbm(p, 7, 8)))
    # the pressed tray: a rounded rectangle flaring up, double walled with a rolled rim
    def ring(y, x0, x1, w, rr, n=9):
        pts = []
        for (cx, cz, a0) in ((x1 - rr, w - rr, 0), (x0 + rr, w - rr, 1), (x0 + rr, -w + rr, 2), (x1 - rr, -w + rr, 3)):
            for i in range(n):
                a = a0 * math.pi / 2 + math.pi / 2 * i / (n - 1)
                pts.append((cx + math.cos(a) * rr, y, cz + math.sin(a) * rr))
        return pts
    g.mat("painted_steel")
    prof = [(0.300, -0.20, 0.24, 0.17, 0.05), (0.303, -0.24, 0.27, 0.19, 0.06), (0.32, -0.27, 0.29, 0.205, 0.07), (0.42, -0.36, 0.335, 0.255, 0.08), (0.52, -0.45, 0.38, 0.305, 0.09), (0.535, -0.462, 0.388, 0.312, 0.09)]
    rows = []
    for off, order in ((0.0, prof), (0.004, prof[::-1])):
        for (y, x0, x1, w, rr) in order:
            R = ring(y + off * 0.8, x0 + off, x1 - off, w - off, rr)
            rows.append([g.vert(p, pc(None, p)) for p in R])
    N = len(rows[0])
    for j in range(len(rows) - 1):
        for i in range(N):
            k = (i + 1) % N
            g.face((rows[j][i], rows[j + 1][i], rows[j + 1][k], rows[j][k]), [(i * 0.05, j * 0.09), (i * 0.05, j * 0.09 + 0.09), (i * 0.05 + 0.05, j * 0.09 + 0.09), (i * 0.05 + 0.05, j * 0.09)])
    g.face(list(rows[0]), [(g.v[k][0], g.v[k][2]) for k in rows[0]])
    g.face(list(rows[-1])[::-1], [(g.v[k][0], g.v[k][2]) for k in rows[-1][::-1]])
    rim = [np.array(p) for p in ring(0.537, -0.464, 0.390, 0.314, 0.09, 8)]
    tube(g, rim, 0.0085, 8, lambda i, j, p: pc(None, p), closed=True)
    # one bent pipe for the frame and handles, legs and the fork
    g.mat("iron")
    for s in (-1, 1):
        tube(g, spline([(-0.50, 0.165, s * 0.055), (-0.36, 0.235, s * 0.10), (-0.10, 0.287, s * 0.16), (0.30, 0.300, s * 0.215), (0.62, 0.390, s * 0.250), (0.86, 0.470, s * 0.262)], 34), 0.0140, 10, lambda i, j, p: iron(p, 2))
        tube(g, spline([(0.20, 0.292, s * 0.205), (0.225, 0.15, s * 0.215), (0.245, 0.016, s * 0.222), (0.31, 0.010, s * 0.222), (0.345, 0.030, s * 0.222), (0.385, 0.18, s * 0.222), (0.41, 0.322, s * 0.226)], 34), 0.0115, 9, lambda i, j, p: iron(p, 3))
        g.mat("rubber")
        tube(g, spline([(0.76, 0.437, s * 0.258), (0.80, 0.450, s * 0.260), (0.885, 0.478, s * 0.263)], 10), 0.0185, 12, S(0.52, 0.10, 0.07))
        g.mat("iron")
    tube(g, [(0.245, 0.016, -0.222), (0.245, 0.016, 0.0), (0.245, 0.016, 0.222)], 0.0095, 8, lambda i, j, p: iron(p, 4))
    rod(g, (-0.50, 0.165, -0.070), (-0.50, 0.165, 0.070), 0.0095, None, 10, iron((0, 0, 0), 5))
    # the wheel: pressed disc, rubber tyre with a tread
    g.mat("painted_steel")
    M = np.array([[1, 0, 0], [0, 0, 1], [0, -1, 0]], float).T
    red = S(0.55, 0.12, 0.08)
    lathe(g, [(0.0, -0.034), (0.022, -0.034), (0.024, -0.020), (0.040, -0.012), (0.075, -0.008), (0.098, -0.020), (0.106, -0.024), (0.108, 0.0), (0.106, 0.024), (0.098, 0.020), (0.075, 0.008), (0.040, 0.012), (0.024, 0.020), (0.022, 0.034), (0.0, 0.034)],
          32, lambda t, k, p: worn(red, 0.6 * (0.4 + fbm(p, 14, 4))), (-0.50, 0.165, 0), M, close=False)
    g.mat("rubber")
    n = 64
    lathe(g, [(0.104, -0.026), (0.118, -0.034), (0.140, -0.034), (0.156, -0.024), (0.162, -0.008), (0.163, 0.0), (0.162, 0.008), (0.156, 0.024), (0.140, 0.034), (0.118, 0.034), (0.104, 0.026)], n,
          lambda t, k, p: mix(S(0.075, 0.072, 0.07), S(0.30, 0.24, 0.17), 0.7 * smooth(0.0, 0.5, fbm(p, 16, 9)) * (1 if 2 < k < 8 else 0.3)), (-0.50, 0.165, 0), M, rmod=lambda t, k: (-0.0045 if (int(t / TAU * n) + k) % 4 < 2 and 2 < k < 8 else 0.0), close=False)
    # two full sacks in it
    g.mat("burlap")
    for (cx, cz, a, k) in ((-0.13, -0.02, 0.25, 1.0), (0.14, 0.03, -0.5, 0.92)):
        s = len(g.v)
        rnd = random.Random(int(cx * 100) + 50)
        prof = [(0.0, 0.0), (0.10, 0.004), (0.150, 0.030), (0.172, 0.085), (0.168, 0.150), (0.140, 0.205), (0.085, 0.240), (0.034, 0.262), (0.026, 0.276), (0.040, 0.296), (0.062, 0.318), (0.050, 0.322), (0.022, 0.300), (0.0, 0.296)]
        lathe(g, prof, 34, lambda t, q, p: mul((1, 1, 1), 0.80 + 0.2 * fbm(p, 9, 3)), sx=0.98 * k, sz=0.82 * k,
              rmod=lambda t, q, cx=cx: 0.010 * math.sin(t * 5 + cx * 9 + q * 0.8) * (1 if 1 < q < 7 else 0.2) + (0.006 * math.sin(t * 15) if q in (7, 8, 9, 10) else 0.0), close=False)
        g.move(rot((0, 1, 0), a) @ rot((0, 0, 1), 0.10 * (1 if cx > 0 else -1)), (cx, 0.305, cz), s)
        g.mat("canvas")
        for q in range(3):
            pts = [np.array([math.cos(u) * 0.029 * k, 0.268 + q * 0.0045, math.sin(u) * 0.025 * k]) for u in np.linspace(0, TAU, 18, endpoint=False)]
            s2 = len(g.v)
            tube(g, pts, 0.0026, 5, S(0.76, 0.66, 0.46), closed=True)
            g.move(rot((0, 1, 0), a) @ rot((0, 0, 1), 0.10 * (1 if cx > 0 else -1)), (cx, 0.305, cz), s2)
        g.mat("burlap")
    return [build("talicska", g)]


def polcon():
    g = Geo()
    y = SHELF + 0.016
    z = IN_Z + 0.20
    rnd = random.Random(2)
    glass = Geo().mat("jar")

    def jar(x, zz, r, h, what, lid):
        prof = [(0.0, 0.001), (r - 0.004, 0.0), (r, 0.004), (r, h * 0.80), (r * 0.90, h * 0.89), (r * 0.86, h * 0.93), (r * 0.86, h)]
        lathe(glass, prof, 22, (0.80, 0.88, 0.84, 0.20), (x, y, zz), close=False)
        g.mat("painted_steel")
        lathe(g, [(0.0, h + 0.004), (r * 0.86, h + 0.004), (r * 0.91, h + 0.001), (r * 0.92, h - 0.014), (r * 0.88, h - 0.015), (r * 0.86, h - 0.002), (0.0, h - 0.002)], 22, worn(lid, 0.35), (x, y, zz), close=False)
        if what == "nails":
            g.mat("steel")
            for i in range(46):
                a, q = rnd.uniform(0, TAU), rnd.uniform(0, 1) ** 0.5 * (r - 0.016)
                c = np.array([x + math.cos(a) * q, y + 0.006 + rnd.uniform(0, h * 0.42), zz + math.sin(a) * q])
                d = unit((rnd.uniform(-1, 1), rnd.uniform(-0.25, 0.25), rnd.uniform(-1, 1))) * 0.013
                rod(g, c - d, c + d, 0.0014, None, 5, steel(c, 3), 0.0003)
        else:
            g.mat("cane")
            col = {"seed": S(0.42, 0.28, 0.15), "corn": S(0.88, 0.62, 0.14), "salt": S(0.86, 0.85, 0.80)}[what]
            hh = h * rnd.uniform(0.45, 0.72)
            lathe(g, [(0.0, 0.003), (r - 0.006, 0.003), (r - 0.0045, 0.006), (r - 0.0045, hh), (r * 0.5, hh + 0.004), (0.0, hh + 0.002)], 20, lambda t, k, p: mul(col, 0.8 + 0.4 * ((int(t * 31) + k * 7) % 5) / 4), (x, y, zz), close=False)
    lids = [S(0.62, 0.12, 0.08), S(0.80, 0.62, 0.16), S(0.18, 0.36, 0.22), S(0.72, 0.72, 0.70)]
    for i, (what, r, h) in enumerate((("nails", 0.046, 0.135), ("corn", 0.050, 0.150), ("seed", 0.044, 0.120), ("salt", 0.050, 0.150), ("nails", 0.042, 0.115))):
        jar(-2.84 + i * 0.125, z + rnd.uniform(-0.03, 0.05), r, h, what, lids[i % 4])
    crate(g, (-1.98, y, z + 0.005), (0.40, 0.19, 0.27), 41, -0.04)
    # a coil of hemp rope lying in the crate's shade, a lantern, tins, a cardboard box
    g.mat("canvas")
    hemp = S(0.74, 0.60, 0.38)
    pts = []
    for t in range(9):
        for a in range(18):
            q = TAU * a / 18
            r = 0.092 + 0.012 * (t % 3) + 0.003 * math.sin(q * 3 + t)
            pts.append((-1.50 + math.cos(q) * r, y + 0.010 + 0.0165 * (t // 3) + 0.006 * (a / 18), z + 0.01 + math.sin(q) * r))
    P = spline(pts, len(pts) * 3)
    tube(g, P, 0.0086, 7, lambda i, j, p: mul(hemp, 0.82 if (j + i) % 3 == 0 else 1.05))
    tin(g, (-1.23, y, z + 0.02), 0.055, 0.120, S(0.60, 0.61, 0.62), S(0.74, 0.55, 0.12), S(0.74, 0.55, 0.12), seed=12)
    tin(g, (-1.10, y, z - 0.04), 0.062, 0.140, S(0.60, 0.61, 0.62), S(0.14, 0.30, 0.24), None, seed=14)
    # the cardboard box with its flaps up
    g.mat("card")
    kr = S(0.60, 0.44, 0.27)
    bx, bw, bh, bd = -0.76, 0.34, 0.21, 0.26
    s = len(g.v)
    for sx in (-1, 1):
        box(g, (sx * bw / 2, bh / 2, 0), (0.005, bh, bd), 0.0008, None, lambda l, p: mul(kr, 0.95 + 0.1 * fbm(p, 9, 2)))
        box(g, (sx * (bw / 2 + 0.030), bh + 0.034, 0), (0.004, 0.088, bd - 0.01), 0.0008, rot((0, 0, 1), -sx * 0.72), mul(kr, 1.06))
    for sz in (-1, 1):
        box(g, (0, bh / 2, sz * bd / 2), (bw, bh, 0.005), 0.0008, None, lambda l, p: mul(kr, 0.95 + 0.1 * fbm(p, 9, 3)))
    box(g, (0, bh + 0.030, bd / 2 + 0.026), (bw - 0.01, 0.076, 0.004), 0.0008, rot((1, 0, 0), 0.68), mul(kr, 1.06))
    box(g, (0, 0.012, 0), (bw, 0.004, bd), 0.0008, None, mul(kr, 0.7))
    g.move(rot((0, 1, 0), 0.10), (bx, y, z), s)
    # folded jute sacks
    g.mat("burlap")
    for i in range(3):
        box(g, (-0.32 + 0.006 * i, y + 0.017 + i * 0.032, z + 0.005 * i), (0.30, 0.030, 0.23), 0.012, rot((0, 1, 0), 0.05 * i - 0.04), mul((1, 1, 1), 0.86 + 0.08 * i))
    tin(g, (0.06, y, z), 0.075, 0.165, S(0.60, 0.61, 0.62), S(0.66, 0.65, 0.58), S(0.66, 0.66, 0.55), seed=17)
    return [build("polcon", g), build("uvegek", glass)]


ALL = [feszer, kampok, szerszamfal, pad, kerti, polcon, fuggolampa, falilampa, tablak, ladak, farakas, talicska]


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    done = []
    for fn in ALL:
        if ONLY and fn.__name__ not in ONLY:
            continue
        done += fn()
    shade = [o for o in done if o.name not in ("cedula", "uvegek", "fuggolampa", "falilampa", "cegtabla", "muhelytabla", "ladak", "farakas", "tonk", "talicska", "feszer_ablak", "feszer_kint", "feszer_deszkazat")]
    if shade:
        bake_ao(shade, 0.85, 24, 0.45, 0.16)
    for o in done:                        # these stand apart from the shed
        if o.name in ("feszer_kint",):
            bake_ao([o], 0.6, 12, 0.2)
        elif o.name in ("ladak", "farakas", "tonk", "talicska"):
            bake_ao([o], 0.9, 20, 0.35, 0.0)
    for o in done:
        print("part %-18s %6d tris  %s" % (o.name, tris(o), [m.name for m in o.data.materials]))
    export(OUT, done)
    print("exported", OUT)


if __name__ == "__main__":
    main()
