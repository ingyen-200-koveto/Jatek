"""The further rooms of the old cellar (scripts/cellar_rooms.gd puts them in their places).
   blender -b --factory-startup --python tools/blender/pince_mely.py -- out.glb [part ...]

  oriashordo_a _b _c   the great casks on their beds, 1.66 m across: one with a snail carved into its head, one
                       with grapes, one with only its number; the axis along x, the head towards +x
  hordoletra           the ladder to their bungs: its feet at the origin, it leans towards -z
  palacktarto          a rack for wine: nine rows of nine, the necks towards +z (ROW0, ROW: see cellar_rooms.gd)
  palack_a palack_b    a bottle lying along z with its neck to +z, and the same for a distance (_tav)
  ust                  the still: a copper kettle on its brick hearth, the neck over to the barrel at x 1.85
  ust_parazs           what is left of its fire
  kad  korso_a korso_b a tub of mash; stoneware jugs
  oszlop               a column of the cistern, from the bottom of the basin (y -0.45) up to y 1.62
  perem_a _b _c        the kerb stones round the basin: a metre long (x), their top at y 0
  racsajto             the iron grate at the end of the overflow, its hinges at the origin, towards +x
  stegpallo            the landing stage by the lake, its boards at y 0, 4.1 m along x, the lamp post at its end

Materials are named as in scripts/gear.gd; metres, y up.
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy  # noqa: E402
import numpy as np  # noqa: E402
from pince import hewn  # noqa: E402
from pince_butor import _ko  # noqa: E402
from shapes import S, TAU, Geo, bake_ao, board, box, build, export, fbm, lathe, lay, loft, mesh2d, mix, mul, rod, rot, rrect, screw, smooth, spline, tris, tube, turned, unit  # noqa: E402
from shed import iron, wood_tone  # noqa: E402

ARGS = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
OUT = ARGS[0] if ARGS else "pince2.glb"
ONLY = ARGS[1:]
OAK = S(0.345, 0.245, 0.160)
DARK = S(0.265, 0.180, 0.112)
DEAL = S(0.44, 0.355, 0.25)
COPPER = S(0.74, 0.45, 0.31)
PATINA = S(0.24, 0.42, 0.36)


# ------------------------------------------------------------------ staves

def staves(g, H, R, n, seed, tone, thick=0.03, rows=11, wood=0.4):
    """The staves of a cask, a barrel or a tub standing on the origin, R(t) its outer radius at the height t H."""
    rnd = np.random.default_rng(seed)
    ts = np.linspace(0, 1, rows)
    g.mat("beam")
    for i in range(n):
        a0, a1 = TAU * i / n + 0.0025, TAU * (i + 1) / n - 0.0025
        tn = mul(tone, rnd.uniform(0.80, 1.16))
        sd = float(rnd.random() * 40)
        out = [[(math.cos(a0 + (a1 - a0) * q) * (R(t) + e), H * t, math.sin(a0 + (a1 - a0) * q) * (R(t) + e))
                for q, e in ((0, -0.005), (0.09, 0), (0.36, 0.002), (0.64, 0.002), (0.91, 0), (1, -0.005), (0.97, -thick), (0.03, -thick))] for t in ts]

        def col(p, j, k, tn=tn, sd=sd):
            w = wood_tone(tn, sd)(0.5, 0, (p[1] * wood, math.atan2(p[2], p[0]) * 0.36, sd))
            return mul(mix(w, mul(w, 0.6), 0.5 * smooth(0.1, 0.7, fbm(p, 5, sd))), 0.5 if k > 5 else 1.0)
        f0 = len(g.f)
        th = (a0 + a1) / 2
        loft(g, out, col, caps=(True, True), uv=lambda i_, k_, sd=sd: (sd + ts[i_] * H, sd * 1.7 + k_ * R(0.5) * TAU / n / 6))
        mid = np.array([math.cos(th), 0, math.sin(th)])
        g.turn(f0, lambda m, mid=mid: (m - mid * (R(m[1] / H) - thick / 2) - (0, m[1], 0)) if 0.004 < m[1] < H - 0.004 else (0, m[1] - H / 2, 0))


def hoops(g, H, R, at, seg=48, rust=0.45):
    """Iron bands round it: at [(t, width), ...], each riveted together somewhere."""
    for i, (t, w) in enumerate(at):
        g.mat("iron")
        e = w / 2 / H
        prof = [(R(t - e) + 0.0024, H * t - w / 2), (R(t - e) + 0.0060, H * t - w / 2 + 0.002), (R(t + e) + 0.0060, H * t + w / 2 - 0.002), (R(t + e) + 0.0024, H * t + w / 2)]
        lathe(g, prof, seg, lambda th, k, p: mix(iron(p, t), S(0.40, 0.21, 0.12), rust * smooth(0.0, 0.6, fbm(p, 12, t * 9))), close=True)
        a = 0.8 + i * 2.3
        n = (math.cos(a), 0, math.sin(a))
        for s in (-1, 1):
            for q in (-0.022, 0.022):
                m = (math.cos(a + q / R(t)), 0, math.sin(a + q / R(t)))
                screw(g, (m[0] * (R(t) + 0.006), H * t + s * w * 0.24, m[2] * (R(t) + 0.006)), n, 0.0055, iron((a, t, 0), 2))


# ------------------------------------------------------------------ what is carved into the heads

def dome(P, a, b, ra, rb):
    """How far a rounded bar from a to b stands out at the points P."""
    a, b = np.asarray(a, float), np.asarray(b, float)
    d = b - a
    t = np.clip(((P - a) @ d) / max(d @ d, 1e-12), 0, 1)
    r = ra + (rb - ra) * t
    q = np.linalg.norm(P - a - t[:, None] * d, axis=1)
    return np.sqrt(np.clip(r * r - q * q, 0, None))


def path(P, pts, radii):
    h = np.zeros(len(P))
    for i in range(len(pts) - 1):
        h = np.maximum(h, dome(P, pts[i], pts[i + 1], radii[i], radii[i + 1]))
    return h


def vine_leaf(P, c, R, a):
    """A vine leaf: five lobes, its veins cut in."""
    q = P - np.asarray(c)
    r = np.linalg.norm(q, axis=1)
    th = (np.arctan2(q[:, 1], q[:, 0]) - a + math.pi) % TAU - math.pi
    lobes = [(0.0, 1.0, 0.52), (1.12, 0.88, 0.48), (-1.12, 0.88, 0.48), (2.22, 0.66, 0.50), (-2.22, 0.66, 0.50)]
    edge = np.zeros(len(P))
    vein = np.ones(len(P))
    for a0, l, w in lobes:
        d = np.abs((th - a0 + math.pi) % TAU - math.pi)
        edge = np.maximum(edge, l * (0.46 + 0.54 * np.clip(1 - (d / w) ** 1.35, 0, 1)) * (d < 1.0))
        vein = np.minimum(vein, np.clip(d * r / R / 0.050, 0, 1))
    if R > 0.12:
        edge = edge * (1 + 0.030 * np.sin(th * 24))
    k = np.clip(1 - r / (R * edge), 0, 1)
    return (np.clip(k * 7, 0, 1) ** 0.6 * 0.016 + 0.010 * np.sin(np.clip(r / R, 0, 1) * math.pi)) * (0.55 + 0.45 * vein) * (k > 0)


LEAVES = [((-0.490, 0.115), 0.112, 2.2), ((0.485, 0.115), 0.112, 0.9), ((-0.300, -0.050), 0.092, -2.0), ((0.305, -0.045), 0.092, -1.15)]


def carved_snail(P):
    C, R, q = np.array([-0.035, 0.300]), 0.180, 0.50
    d = P - C
    r = np.linalg.norm(d, axis=1)
    a = np.arctan2(d[:, 1], d[:, 0])
    # the shell: one tube wound ever tighter, rising to its middle, with the lines it grew in
    t = np.log(np.clip(r / R, 1e-3, None)) / math.log(q)
    turn = (a + 0.55) / TAU
    ph = (t + turn) % 1.0
    whorl = np.sqrt(np.clip(1 - (2 * ph - 1) ** 2, 0, 1))
    shell = (0.016 + 0.030 * whorl) * (0.62 + 0.55 * np.clip(1 - r / R, 0, 1)) * (1 + 0.05 * np.sin((a - 3.0 * np.log(r + 0.01)) * 34)) * np.clip((R - r) / 0.006, 0, 1)
    body = path(P, [(-0.355, 0.092), (-0.20, 0.108), (0.0, 0.118), (0.15, 0.125), (0.240, 0.185), (0.272, 0.262)], [0.012, 0.034, 0.046, 0.050, 0.044, 0.040])
    horns = np.maximum.reduce([path(P, [(0.285, 0.29), (0.312, 0.345), (0.350, 0.392)], [0.012, 0.0095, 0.0085]), path(P, [(0.262, 0.295), (0.262, 0.352), (0.280, 0.412)], [0.012, 0.0095, 0.0085]),
                               dome(P, (0.352, 0.395), (0.353, 0.396), 0.016, 0.016), dome(P, (0.281, 0.416), (0.282, 0.417), 0.016, 0.016), path(P, [(0.30, 0.236), (0.335, 0.226)], [0.010, 0.007])])
    # what it crawls on: a vine with its leaves
    x = np.linspace(-0.46, 0.46, 25)
    stem = path(P, [(k, 0.030 + 0.018 * math.sin(k * 11)) for k in x], [0.013 - 0.006 * abs(k) / 0.46 for k in x])
    h = np.maximum.reduce([shell, body * 0.95, horns, stem])
    for c, s, b in LEAVES:
        h = np.maximum(h, vine_leaf(P, c, s, b))
    return h


def carved_grapes(P):
    h = np.zeros(len(P))
    rnd = np.random.default_rng(5)
    for row, n in enumerate((5, 6, 5, 4, 3, 2, 1)):
        for k in range(n):
            c = np.array([(k - (n - 1) / 2) * 0.058 + rnd.uniform(-0.004, 0.004) + 0.004, 0.395 - row * 0.050 + rnd.uniform(-0.004, 0.004)])
            r = rnd.uniform(0.030, 0.034)
            h = np.maximum(h, (dome(P, c, c + 1e-6, r, r) + 0.010 * rnd.random()) * (np.linalg.norm(P - c, axis=1) < r))
    h = np.maximum(h, path(P, [(0.0, 0.43), (0.004, 0.485), (0.03, 0.525), (0.075, 0.55)], [0.011, 0.011, 0.013, 0.016]))
    h = np.maximum(h, path(P, [(-0.34, 0.505), (-0.18, 0.530), (-0.05, 0.515), (0.075, 0.545), (0.21, 0.520), (0.35, 0.500)], [0.007, 0.011, 0.013, 0.015, 0.011, 0.007]))
    for c, s, b in (((-0.250, 0.375), 0.165, -2.2), ((0.258, 0.368), 0.165, -0.95)):
        h = np.maximum(h, vine_leaf(P, c, s, b))
    # tendrils
    for sx in (-1, 1):
        a = np.linspace(0, 2.1 * TAU, 34)
        c = [(sx * (0.225 + (0.060 - 0.0042 * k * 14 / TAU) * math.cos(k) * 0.8), 0.112 + (0.060 - 0.0042 * k * 14 / TAU) * math.sin(k) * 0.8) for k in a]
        h = np.maximum(h, path(P, [(sx * 0.10, 0.20), (sx * 0.20, 0.185)] + c[4:], [0.007] * 2 + [0.0075] * 26 + [0.006] * 4))
    return h


DIGIT = {
    "1": [[(0.25, 0.78), (0.52, 1.0), (0.52, 0.0)]],
    "2": [[(0.12, 0.76), (0.22, 0.94), (0.5, 1.0), (0.78, 0.92), (0.84, 0.70), (0.66, 0.42), (0.12, 0.0), (0.88, 0.0)]],
    "4": [[(0.70, 0.0), (0.70, 1.0), (0.06, 0.30), (0.96, 0.30)]],
    "7": [[(0.10, 1.0), (0.88, 1.0), (0.38, 0.0)]],
    "8": [[(0.5 + 0.30 * math.cos(a), 0.76 + 0.24 * math.sin(a)) for a in np.linspace(0, TAU, 15)], [(0.5 + 0.36 * math.cos(a), 0.26 + 0.27 * math.sin(a)) for a in np.linspace(0, TAU, 17)]],
    "9": [[(0.5 + 0.34 * math.cos(a), 0.70 + 0.30 * math.sin(a)) for a in np.linspace(0, TAU, 15)], [(0.84, 0.70), (0.78, 0.32), (0.56, 0.08), (0.24, 0.02)]],
}


def cut(P, text, at, high, wide):
    """Numbers cut into the wood with a gouge."""
    h = np.zeros(len(P))
    for i, c in enumerate(text):
        o = np.array([at[0] + i * wide * 1.28, at[1]])
        for line in DIGIT[c]:
            pts = [o + np.array(q) * (wide, high) for q in line]
            h = np.maximum(h, path(P, pts, [0.0105] * len(pts)))
    return -0.8 * h


def head(g, rr, x, yc, seed, tone, carve, fine):
    """The front head: broad boards, a little hollow, with whatever is carved into it. fine: where the points of
    the mesh must be close together ([x0, x1, y0, y1], step)."""
    rnd = np.random.default_rng(seed + 60)
    n = 8
    edges = np.concatenate([[-rr], np.sort(np.linspace(-rr, rr, n + 1)[1:-1] + rnd.uniform(-0.02, 0.02, n - 1)), [rr]])
    rim = [(rr * math.cos(a), rr * math.sin(a)) for a in np.linspace(0, TAU, 72, endpoint=False)]
    pts = []
    for (x0, x1, y0, y1), step in fine:
        pts += [(a + (0.5 * step if j % 2 else 0.0), b) for j, b in enumerate(np.arange(y0, y1, step * 0.866)) for a in np.arange(x0, x1, step)]
    inside_fine = lambda a, b: any(x0 - 0.02 < a < x1 + 0.02 and y0 - 0.02 < b < y1 + 0.02 for (x0, x1, y0, y1), _s in fine)
    pts += [(a, b) for a in np.arange(-rr, rr, 0.075) for b in np.arange(-rr, rr, 0.075) if not inside_fine(a, b)]
    pts = [(a, b) for a, b in pts if np.abs(edges - a).min() > 0.0065]
    lines = []
    for e in edges[1:-1]:
        l = math.sqrt(rr * rr - e * e) - 0.012
        for o in (-0.0045, 0.0, 0.0045):
            lines.append([(e + o, b) for b in np.linspace(-l, l, max(6, int(l / 0.03)))])
    mesh = mesh2d(rim, (), pts, lines, 0.006)
    P = mesh[0]
    h = carve(P)
    groove = np.clip(1 - np.abs(P[:, 0][:, None] - edges[1:-1][None, :]).min(1) / 0.0045, 0, 1)
    deep = -0.040 * (1 - (np.linalg.norm(P, axis=1) / rr) ** 2)
    tones = [(mul(tone, rnd.uniform(0.84, 1.12)), float(rnd.random() * 30)) for _ in range(n)]
    lift = {(round(a, 6), round(b, 6)): (deep[i] + h[i] - (0.007 if h[i] < 0.004 else 0.005) * groove[i], h[i] if groove[i] < 0.5 else -0.01) for i, (a, b) in enumerate(P)}

    def col(p, a, b):
        t, sd = tones[min(n - 1, max(0, int(np.searchsorted(edges, a)) - 1))]
        k = lift[(round(a, 6), round(b, 6))][1]
        c = mul(t, (1 + 0.16 * fbm((a * 14, b * 1.3, sd), 2.0, sd)) * (1 - 0.35 * smooth(0.55, 0.9, math.hypot(a, b) / rr)))
        c = mix(c, S(0.52, 0.375, 0.235), 0.50 * smooth(0.012, 0.045, k))           # polished where hands went over it
        return mul(c, 0.42 if k < -0.002 else 1.0)
    f0 = len(g.f)
    lay(g.mat("beam"), mesh, lambda a, b: (x + lift[(round(a, 6), round(b, 6))][0], yc + b, -a), col, uv=lambda a, b, cx, cy: (b + 0.37 * seed, a))
    g.turn(f0, (1, 0, 0))


def great(name, seed, tone, carve, fine, tap):
    H, r0, r1, yc = 1.60, 0.740, 0.830, 0.925
    R = lambda t: r0 + (r1 - r0) * math.sin(math.pi * (0.02 + 0.96 * min(1.0, max(0.0, t)))) ** 0.85
    g = Geo()
    staves(g, H, R, 30, seed, tone, 0.042)
    hoops(g, H, R, [(0.022, 0.050), (0.100, 0.050), (0.215, 0.050), (0.335, 0.046), (0.665, 0.046), (0.785, 0.050), (0.900, 0.050), (0.978, 0.050)], 64)
    # its back is only seen as a dark round
    f0 = len(g.f)
    c0 = g.mat("beam").vert((0, 0.05, 0), mul(DARK, 0.5))
    ring = [g.vert((math.cos(a) * (r0 - 0.03), 0.05, math.sin(a) * (r0 - 0.03)), mul(DARK, 0.5)) for a in np.linspace(0, TAU, 32, endpoint=False)]
    for i in range(32):
        g.face((c0, ring[i], ring[(i + 1) % 32]))
    g.turn(f0, (0, -1, 0))
    g.move(rot((0, 0, 1), -math.pi / 2), (-H / 2, yc, 0), 0)
    # dust and mould on top, dark where it drinks the damp
    g.paint(lambda p, c: mix(mix(c[:3], S(0.40, 0.385, 0.35), 0.42 * smooth(yc + 0.35, yc + 0.80, p[1]) * smooth(-0.35, 0.35, fbm(p, 4.0, seed))), mul(c[:3], 0.55), smooth(0.45, 0.12, p[1])))
    front = H / 2 - 0.070
    head(g, r0 - 0.040, front, yc, seed, tone, carve, fine)
    # the little door one scrubbed it through, held shut by a bar across it
    door = [(a, b - 0.355) for a, b in rrect(0, 0, 0.27, 0.36, 0.035, 5)]
    f0 = len(g.f)
    wood = wood_tone(mul(tone, 0.86), seed + 5)
    loft(g.mat("beam"), [[(front - 0.05, yc + b, -a) for a, b in door], [(front + 0.010, yc + b, -a) for a, b in door], [(front + 0.016, yc + b * 0.985 - 0.355 * 0.015, -a * 0.96) for a, b in door]],
         lambda p, i, k: mul(wood(0.5, 0.1, (p[0], p[1], p[2])), 0.6 if i == 0 else 1.0))
    lay(g, mesh2d([(a * 0.96, b * 0.985 - 0.355 * 0.015) for a, b in door], (), [(a, b - 0.355) for a in (-0.08, 0.0, 0.08) for b in (-0.12, -0.04, 0.04, 0.12)], (), 0.01),
        lambda a, b: (front + 0.016, yc + b, -a), lambda p, a, b: mul(wood(0.5, 0.1, (p[1], p[0], p[2])), 0.92 + 0.2 * fbm((a * 20, b, seed), 3, 1)), uv=lambda a, b, cx, cy: (b + seed * 0.21, a))
    g.turn(f0, lambda m: (1, 0, 0) if m[0] > front + 0.011 else (0, m[1] - yc + 0.355, m[2]))
    box(g, (front + 0.040, yc - 0.345, 0), (0.050, 0.070, 0.47), 0.008, rot((1, 0, 0), 0.02 * (seed % 3 - 1)), lambda l, p: wood_tone(mul(tone, 1.12), seed + 7)(0.5, 0, (p[2], p[1], p[0])))
    for s in (-1, 1):                         # the staples it sits in
        tube(g.mat("iron"), spline([(front - 0.02, yc - 0.30, s * 0.185), (front + 0.066, yc - 0.302, s * 0.185), (front + 0.072, yc - 0.345, s * 0.185), (front + 0.066, yc - 0.388, s * 0.185), (front - 0.02, yc - 0.39, s * 0.185)], 14), 0.0065, 7, lambda i, k, p: iron(p, 3))
    rod(g, (front + 0.02, yc - 0.345, 0), (front + 0.115, yc - 0.345, 0), 0.011, None, 10, lambda t, k, p: iron(p, 6))
    box(g, (front + 0.084, yc - 0.345, 0), (0.018, 0.034, 0.034), 0.004, rot((1, 0, 0), 0.4), lambda l, p: iron(p, 8))
    if tap:
        q = np.array([front + 0.005, yc - 0.602, 0.0])
        turned(g.mat("beam"), q, q + (0.20, 0, 0), [(0.0, 0.034), (0.12, 0.034), (0.2, 0.026), (0.62, 0.022), (0.68, 0.029), (0.9, 0.029), (1.0, 0.021)], 14, S(0.46, 0.34, 0.21))
        rod(g, q + (0.156, 0.02, 0), q + (0.156, -0.078, 0), 0.0165, 0.0135, 12, S(0.44, 0.32, 0.20))
        rod(g, q + (0.156, 0.02, 0), q + (0.156, 0.098, 0), 0.0120, 0.0100, 10, S(0.40, 0.29, 0.18))
        rod(g, q + (0.156, 0.098, -0.046), q + (0.156, 0.098, 0.046), 0.0115, None, 10, S(0.40, 0.29, 0.18))
        g.paint(lambda p, c: mix(c[:3], S(0.13, 0.035, 0.045), 0.75 * smooth(0.075, 0.02, abs(p[2] + 0.012 * math.sin(p[1] * 40))) * smooth(q[1], q[1] - 0.05, p[1])) if front - 0.06 < p[0] < front + 0.02 and p[1] < q[1] else c[:3])
    # the bung on top
    lathe(g.mat("canvas"), [(0.060, 0.0), (0.056, 0.014), (0.044, 0.018), (0.0, 0.018)], 14, S(0.50, 0.45, 0.36), (0, yc + r1 - 0.004, 0), rmod=lambda t, k: 0.007 * math.sin(t * 5 + seed), close=False)
    lathe(g.mat("beam"), [(0.036, 0.0), (0.034, 0.050), (0.026, 0.058), (0.0, 0.059)], 14, S(0.42, 0.31, 0.20), (0, yc + r1 + 0.008, 0), close=False)
    # and the bed it lies on: two beams hollowed to its belly, with a wedge on either side
    rnd = np.random.default_rng(seed)
    for x in (-0.47, 0.47):
        rr = R(x / H + 0.5) + 0.007
        half = 0.70
        top = [(z, min(0.36, yc - math.sqrt(max(1e-6, rr * rr - z * z)))) for z in np.linspace(-half, half, 25)]
        outl = [(-half, 0.0)] + top + [(half, 0.0)]
        t = wood_tone(mul(DARK, rnd.uniform(0.85, 1.1)), seed + x)
        f0 = len(g.f)
        paint = lambda p, *_k: mix(t(0.5, 0, (p[2], p[1], p[0])), S(0.17, 0.14, 0.10), 0.55 * smooth(0.18, 0.0, p[1]))
        side = mesh2d([(z, y - (0.008 if 0 < i < len(outl) - 1 else 0)) for i, (z, y) in enumerate(outl)], (), [(z, y) for z in np.linspace(-half, half, 13) for y in (0.05, 0.11, 0.19)], (), 0.02)
        for s in (-1, 1):
            lay(g.mat("beam"), side, lambda z, y, s=s, x=x: (x + s * 0.090, y, z), paint, uv=lambda z, y, cx, cy: (z + seed, y))
        g.turn(f0, lambda m, x=x: (m[0] - x, 0, 0))
        f0 = len(g.f)
        loft(g, [[(x + s * w, y - e, z) for z, y in top] for s, w, e in ((-1, 0.090, 0.008), (-1, 0.082, 0.0), (1, 0.082, 0.0), (1, 0.090, 0.008))], paint, closed=False, uv=lambda i, k: (top[min(k, len(top) - 1)][0] + seed, 0.5 + i * 0.06))
        g.turn(f0, (0, 1, 0))
        f0 = len(g.f)
        for s in (-1, 1):
            q = [(x - 0.090, 0.0, s * half), (x + 0.090, 0.0, s * half), (x + 0.090, 0.352, s * half), (x - 0.090, 0.352, s * half)]
            g.face([g.vert(p, mul(paint(p), 0.75)) for p in q], [(p[1] * 0.3, p[0]) for p in q])
        g.turn(f0, lambda m: (0, 0, m[2]))
        for s in (-1, 1):
            z = s * 0.585
            y = yc - math.sqrt(rr * rr - z * z)
            box(g, (x, y - 0.030, z + s * 0.03), (0.11, 0.05, 0.16), 0.006, rot((1, 0, 0), -s * 0.62), lambda l, p: wood_tone(OAK, seed + 3)(0.5, 0, (p[2], p[1], p[0])))
    return build(name, g, 42.0)


def hordoletra():
    g = Geo()
    lean = lambda y: -0.44 * y / 1.62
    for s in (-1, 1):
        x = s * 0.185
        tube(g.mat("beam"), spline([(x * 1.10, 0.0, 0.0), (x * 1.04 + 0.006, 0.55, lean(0.55)), (x * 0.98, 1.1, lean(1.1) - 0.006), (x * 0.93, 1.70, lean(1.70))], 12), 0.026, 9,
             lambda i, k, p, s=s: mix(wood_tone(DEAL, 4 + s)(0.5, 0, (p[1], p[2], p[0])), S(0.20, 0.15, 0.11), 0.6 * smooth(0.22, 0.0, p[1])), ry=0.021)
    for i in range(6):
        y = 0.20 + i * 0.265
        w = 0.185 * (1.10 - 0.17 * y / 1.7) + 0.030
        turned(g, (-w, y, lean(y)), (w, y + (0.008 if i == 3 else 0.0), lean(y)), [(0, 0.0125), (0.08, 0.0140), (0.5, 0.0185), (0.92, 0.0140), (1, 0.0125)], 9, lambda t, k, p, i=i: mul(DEAL, 0.95 + 0.25 * fbm((p[0], i, p[1]), 6, i) - 0.10 * (abs(p[1]) < 0.09)))
    return build("hordoletra", g, 50.0)


# ------------------------------------------------------------------ bottles

ROW0, ROW, FIRST, PITCH = 0.150, 0.165, -0.60, 0.150


def palacktarto():
    g = Geo()
    half, top = 0.665, 1.62
    rnd = np.random.default_rng(3)
    for sx in (-1, 1):                         # its two ladders
        for z in (-0.140, 0.140):
            box(g.mat("beam"), (sx * half, top / 2, z), (0.036, top, 0.050), 0.004, None, lambda l, p, s=sx * 2 + z: mix(wood_tone(DEAL, 6 + s, 0.0)(0.5, 0, (p[1], p[2], p[0])), S(0.17, 0.14, 0.10), 0.5 * smooth(0.25, 0.0, p[1])))
        for y in (0.055, 0.60, 1.15, 1.585):
            box(g, (sx * half, y, 0), (0.022, 0.050, 0.235), 0.003, None, lambda l, p, y=y: wood_tone(DEAL, 11 + y)(0.5, 0, (p[2], p[1], p[0])))
    for r in range(9):                         # each row: a rail for the necks, one for the bellies
        y0 = ROW0 + r * ROW
        for z, rad, up, down in ((0.132, 0.0195, -0.004, 0.044), (-0.105, 0.0410, -0.014, 0.066)):
            t = rnd.uniform(0.86, 1.10)
            line = [(-half + 0.016, y0 + up)]
            for k in range(9):
                c = FIRST + k * PITCH
                a0 = math.asin(max(-1.0, up / rad))
                for a in np.linspace(math.pi - a0, TAU + a0, 8):
                    line.append((c + rad * math.cos(a), y0 + rad * math.sin(a)))
            line.append((half - 0.016, y0 + up))
            foot = [(x, y0 - down) for x, _y in line]
            grain = lambda i, k, r=r, z=z, line=line: (line[min(k, len(line) - 1)][0] + r * 0.31 + z, i * 0.05)
            tone = lambda p, r=r, z=z, t=t: mul(wood_tone(mul(DEAL, t), 20 + r * 2 + z)(0.5, 0, (p[0], p[1], p[2])), 0.92)
            f0 = len(g.f)
            loops = [[(x, y, z + e) for x, y in l] for l, e in ((foot, 0.011), (line, 0.011), (line, -0.011), (foot, -0.011))]
            loft(g, loops, lambda p, i, k: tone(p), closed=False, uv=grain)
            loft(g, [loops[3], loops[0]], lambda p, i, k: mul(tone(p), 0.8), closed=False, uv=grain)
            g.turn(f0, lambda m, z=z, y0=y0, d=down: (0, 0, m[2] - z) if abs(m[2] - z) > 0.0105 else (0, 1 if m[1] > y0 - d + 0.004 else -1, 0))
    # one lath nailed across its back
    board(g, (-half, 0.10, -0.172), (half, 1.52, -0.172), 0.062, 0.014, (0, 1, 0), lambda q, x, p: wood_tone(DEAL, 41)(0.5, 0, (q, x, 0)), 0.002)
    return build("palacktarto", g, 40.0)


def bottle(name, glass, prof, seal, seg):
    """[radius, how far along] from the middle of its foot to the lip; z is its axis."""
    g = Geo()
    M = np.stack([(1, 0, 0), (0, 0, 1), (0, -1, 0)], axis=1)
    lip = prof[-1][1]

    def col(t, k, p):
        d = 0.08 + 0.50 * smooth(-0.15, 0.55, fbm((p[0], p[1], p[2]), 26, 3)) * (1.0 if p[1] < 0.03 else 0.5)
        return mix(mul(glass, 1.0 + 0.4 * smooth(0.03, 0.10, p[1])), S(0.36, 0.335, 0.285), d)
    lathe(g.mat("glaze"), [(0.0, prof[0][1])] + prof, seg, col, (0, 0, 0), M, close=False)
    cork = [(prof[-1][0] + 0.0012, lip - 0.034), (prof[-1][0] + 0.0014, lip - 0.002), (prof[-1][0] - 0.002, lip + 0.0035), (0.0, lip + 0.004)] if seal else [(prof[-1][0], lip), (prof[-1][0] - 0.0045, lip + 0.001), (0.0085, lip - 0.001), (0.0085, lip + 0.004), (0.0, lip + 0.0045)]
    lathe(g, cork, seg, lambda t, k, p: mul(seal, 0.85 + 0.3 * fbm(p, 60, 1)) if seal else (S(0.60, 0.46, 0.30) if k > 1 else mix(glass, S(0.41, 0.385, 0.33), 0.35)), (0, 0, 0), M, close=False)
    return build(name, g, 50.0)


GREEN, BROWN = S(0.105, 0.185, 0.085), S(0.150, 0.098, 0.050)
SLIM = [(0.030, -0.158), (0.0385, -0.150), (0.0385, 0.018), (0.034, 0.040), (0.0215, 0.066), (0.0155, 0.084), (0.0143, 0.128), (0.0168, 0.129), (0.0168, 0.140)]
WIDE = [(0.031, -0.155), (0.0395, -0.146), (0.0400, 0.030), (0.0375, 0.044), (0.0260, 0.055), (0.0165, 0.066), (0.0150, 0.128), (0.0178, 0.130), (0.0178, 0.142)]


def palackok():
    far = lambda p: [p[1], p[2], p[4], (p[-1][0] - 0.001, 0.090), (p[-1][0], p[-1][1])]
    return [bottle("palack_a", GREEN, SLIM, None, 14), bottle("palack_b", BROWN, WIDE, S(0.30, 0.060, 0.050), 14), bottle("palack_a_tav", GREEN, far(SLIM), None, 7), bottle("palack_b_tav", BROWN, far(WIDE), S(0.30, 0.060, 0.050), 7)]


# ------------------------------------------------------------------ the still

def copper(p, seed=0.0, green=0.0):
    c = mul(COPPER, 0.62 + 0.32 * fbm(p, 9, seed) + 0.10 * fbm(p, 40, seed + 1))
    c = mix(c, S(0.30, 0.17, 0.12), 0.55 * smooth(0.05, 0.5, fbm(p, 5, seed + 4)))
    return mix(c, PATINA, min(1.0, green * smooth(-0.35, 0.30, fbm(p, 18, seed + 7))))


def brick(g, c, size, M, r, sooty=0.0):
    t = r.uniform(0.72, 1.18)
    base = mix(S(0.50, 0.265, 0.185), S(0.60, 0.38, 0.27), r.uniform(0, 0.6))
    box(g, c, size, 0.007, rot((0, 1, 0), r.uniform(-0.012, 0.012)) @ np.asarray(M, float), lambda l, p: mix(mul(base, t * (0.9 + 0.3 * fbm(p, 22, 3))), S(0.055, 0.045, 0.040), min(0.92, sooty + 0.0)))


def ust():
    out = []
    g = Geo()
    r = np.random.default_rng(6)
    B, T = 0.61, 0.735                           # half its width, its height
    hole = (0.185, 0.085, 0.405)                 # half as wide as the fire's door, from, to
    # the mortar behind the bricks, open towards the fire
    lime = lambda l, p: mix(mul(S(0.52, 0.47, 0.39), 0.8 + 0.4 * fbm(p, 30, 2)), S(0.05, 0.042, 0.038), 0.9 * smooth(0.30, 0.12, math.hypot(p[0], p[2] + 0.42)) * smooth(0.60, 0.40, p[1]))
    b = B - 0.012
    g.mat("ko")
    for x0, x1, y0, y1, z0, z1 in ((-b, -hole[0], 0, T - 0.01, -b, b), (hole[0], b, 0, T - 0.01, -b, b), (-hole[0], hole[0], hole[2], T - 0.01, -b, b), (-hole[0], hole[0], 0, hole[1], -b, b), (-hole[0], hole[0], hole[1], hole[2], 0.16, b)):
        box(g, ((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2), (x1 - x0, y1 - y0, z1 - z0), 0.001, None, lime)
    # soot on everything inside, and the ash of the last fire
    soot = lambda p, *_k: mul(S(0.105, 0.090, 0.080), 0.55 + 0.7 * fbm(p, 16, 5) + 0.25 * smooth(0.2, 0.09, p[1]))
    x0, x1, y0, y1, z0, z1 = -hole[0] + 0.002, hole[0] - 0.002, hole[1] + 0.002, hole[2] - 0.002, -b - 0.004, 0.157
    f0 = len(g.f)
    zs = np.linspace(z0, z1, 9)
    ring = lambda z: [(x0, y0, z), (0, y0, z), (x1, y0, z), (x1, (y0 + y1) / 2, z), (x1, y1, z), (0, y1, z), (x0, y1, z), (x0, (y0 + y1) / 2, z)]
    loft(g, [ring(z) for z in zs], soot, caps=(False, True))
    g.turn(f0, lambda m: (-m[0] if abs(m[0]) > 0.17 else 0, (0.245 - m[1]) if abs(m[0]) < 0.17 else 0, -1 if m[2] > 0.15 else 0))
    f0 = len(g.f)
    ash = mesh2d([(x0, z0 + 0.10), (x1, z0 + 0.10), (x1, z1), (x0, z1)], (), [(x, z) for x in np.linspace(x0, x1, 8) for z in np.linspace(z0 + 0.10, z1, 14)], (), 0.01)
    lay(g.mat("clay"), ash, lambda x, z: (x, y0 + 0.004 + 0.048 * smooth(0.0, 0.16, z - z0 - 0.10) * (1 - 0.5 * (x / x1) ** 2) * (0.8 + 0.5 * fbm((x, 0, z), 12, 4)), z), lambda p, x, z: mul(S(0.36, 0.34, 0.32), 0.45 + 0.8 * fbm(p, 22, 7)))
    g.turn(f0, (0, 1, 0))
    g.mat("ko")
    h, l, d = 0.066, 0.235, 0.05
    for side in range(4):
        M = rot((0, 1, 0), side * math.pi / 2)
        for c in range(9):
            y = 0.008 + h / 2 + c * 0.0808
            x = -B - (0.0 if c % 2 else l * 0.5)
            while x < B - 0.03:
                x0, x1 = max(x, -B + 0.001), min(x + l, B - 0.001)
                x += l + 0.012
                if x1 - x0 < 0.05:
                    continue
                if side == 2 and y + h / 2 > hole[1] and y - h / 2 < hole[2] and x1 > -hole[0] and x0 < hole[0]:
                    if x0 < -hole[0] - 0.05:
                        x1 = -hole[0]
                    elif x1 > hole[0] + 0.05:
                        x0 = hole[0]
                    else:
                        continue
                m = M @ np.array([(x0 + x1) / 2, y, B - d / 2 + r.uniform(-0.003, 0.003)])
                near = math.hypot(m[0], (m[1] - 0.42) * 0.8) if side == 2 else 9
                brick(g, m, (x1 - x0, h, d), M, r, 0.85 * smooth(0.42, 0.16, near) * (1 if m[1] > 0.25 else 0.4))
    # its top: bricks on edge round the kettle, set in clay
    f0 = len(g.f)
    for i in range(22):
        a = TAU * (i + 0.5) / 22
        brick(g, (math.cos(a) * 0.525, T - 0.012, math.sin(a) * 0.525), (0.118, 0.060, 0.130), rot((0, 1, 0), math.pi / 2 - a), r)
    for sx in (-1, 1):
        for sz in (-1, 1):
            brick(g, (sx * 0.53, T - 0.034, sz * 0.53), (0.15, 0.06, 0.15), np.eye(3), r)
    # the door of the fire, hanging open on its frame
    front = -B
    for x in (-hole[0] - 0.012, hole[0] + 0.012):
        box(g.mat("iron"), (x, (hole[1] + hole[2]) / 2, front - 0.004), (0.026, hole[2] - hole[1] + 0.05, 0.016), 0.003, None, lambda l, p: iron(p, 1))
    for y in (hole[1] - 0.012, hole[2] + 0.012):
        box(g, (0, y, front - 0.004), (hole[0] * 2 + 0.05, 0.026, 0.016), 0.003, None, lambda l, p: iron(p, 2))
    Md = rot((0, 1, 0), -1.95)
    hinge = np.array([hole[0] + 0.018, (hole[1] + hole[2]) / 2, front - 0.020])
    s0 = len(g.v)
    box(g, (-0.180, 0, 0), (0.355, 0.312, 0.010), 0.003, None, lambda l, p: mix(iron(p, 5), S(0.06, 0.05, 0.045), 0.5))
    box(g, (-0.180, 0, -0.008), (0.300, 0.255, 0.008), 0.004, None, lambda l, p: iron(p, 7))
    for y in (-0.10, 0.10):
        box(g, (-0.080, y, -0.013), (0.170, 0.026, 0.006), 0.002, None, lambda l, p: iron(p, 9))
    tube(g, spline([(-0.325, -0.03, -0.012), (-0.330, -0.02, -0.045), (-0.330, 0.04, -0.045), (-0.325, 0.05, -0.012)], 9), 0.0065, 7, lambda i, k, p: iron(p, 4))
    g.move(Md, hinge, s0)
    # a poker leaning on it, a few sticks before the door
    tube(g, spline([(-0.44, 0.012, front - 0.17), (-0.47, 0.42, front - 0.075), (-0.485, 0.78, front - 0.012), (-0.470, 0.84, front - 0.020), (-0.455, 0.80, front - 0.028)], 18), 0.0075, 7, lambda i, k, p: iron(p, 12))
    # the kettle
    col = lambda t, k, p: copper(p, 2.0, 0.55 * smooth(0.80, 0.72, p[1]) + 0.35 * smooth(0.03, 0.0, abs(p[1] - 1.075)))
    dents = lambda t, k: 0.006 * fbm((math.cos(t), k * 0.4, math.sin(t)), 2.2, 5.0)
    lathe(g.mat("rez"), [(0.400, 0.66), (0.435, 0.74), (0.462, 0.82), (0.474, 0.90), (0.470, 0.98), (0.446, 1.05), (0.440, 1.066), (0.448, 1.070), (0.448, 1.084), (0.436, 1.088), (0.385, 1.140), (0.310, 1.180), (0.236, 1.202), (0.214, 1.215), (0.212, 1.262), (0.222, 1.268)], 44, col, rmod=dents, close=False)
    for i in range(30):
        a = TAU * i / 30
        screw(g, (math.cos(a) * 0.4475, 1.077, math.sin(a) * 0.4475), (math.cos(a), 0, math.sin(a)), 0.0085, copper((a, 1, 0), 3))
    # where the hat sits on it the gap is closed with dough
    lathe(g.mat("clay"), [(0.205, 1.240), (0.236, 1.246), (0.243, 1.262), (0.233, 1.282), (0.205, 1.288)], 40, lambda t, k, p: mul(S(0.66, 0.57, 0.42), 0.8 + 0.4 * fbm(p, 16, 4)), rmod=lambda t, k: 0.006 * math.sin(t * 7 + 1) + 0.004 * math.sin(t * 17) if 0 < k < 4 else 0.0, close=False)
    lathe(g.mat("rez"), [(0.208, 1.275), (0.222, 1.300), (0.258, 1.345), (0.272, 1.400), (0.262, 1.455), (0.225, 1.505), (0.165, 1.545), (0.112, 1.570), (0.092, 1.590)], 40, lambda t, k, p: copper(p, 6.0, 0.25 * smooth(1.33, 1.28, p[1])), rmod=lambda t, k: 0.004 * fbm((math.cos(t), k * 0.4, math.sin(t)), 2.4, 9.0), close=False)
    neck = spline([(0, 1.575, 0), (0.004, 1.65, 0), (0.05, 1.745, 0), (0.17, 1.800, 0), (0.34, 1.795, 0), (0.70, 1.685, 0), (1.15, 1.520, 0), (1.52, 1.375, 0), (1.70, 1.275, 0), (1.762, 1.150, 0), (1.762, 0.99, 0)], 46)
    tube(g, neck, list(np.interp(np.linspace(0, 1, 46), [0, 0.12, 0.3, 0.75, 1.0], [0.092, 0.080, 0.062, 0.040, 0.034])), 18, lambda i, k, p: copper(p, 8.0, 0.2 + 0.35 * smooth(1.5, 1.75, p[0])))
    for u, w in ((0.36, 0.010), (0.70, 0.010)):           # sleeves where its lengths are joined
        i = int(u * 45)
        rad = float(np.interp(i / 45, [0, 0.12, 0.3, 0.75, 1.0], [0.092, 0.080, 0.062, 0.040, 0.034]))
        rod(g, neck[i - 1], neck[i + 1], rad + w, None, 18, lambda t, k, p: copper(p, 11.0, 0.5))
    # two ears to lift it by
    for s in (-1, 1):
        c = np.array([0.0, 0.985, s * 0.470])
        box(g, c, (0.085, 0.050, 0.012), 0.004, None, lambda l, p: copper(p, 12.0, 0.3))
        tube(g, [c + (0.055 * math.sin(a), -0.052 * (1 - math.cos(a)) - 0.004, s * (0.014 + 0.010 * math.sin(a / 2))) for a in np.linspace(0, TAU, 18, endpoint=False)], 0.0075, 7, lambda i, k, p: copper(p, 13.0, 0.4), closed=True)
    # the barrel it cools in: cold water, the worm going round in it
    s0, f0 = len(g.v), len(g.f)
    H = 1.09
    Rb = lambda t: 0.375 + 0.045 * math.sin(math.pi * (0.06 + 0.88 * min(1.0, max(0.0, t)))) ** 0.9
    staves(g, H, Rb, 20, 17, mul(OAK, 1.05), 0.024, 8)
    hoops(g, H, Rb, [(0.035, 0.036), (0.20, 0.034), (0.42, 0.032), (0.72, 0.034), (0.955, 0.036)], 40, 0.7)
    lathe(g.mat("glaze"), [(Rb(0.92) - 0.022, 1.000), (0.0, 1.000)], 32, S(0.018, 0.026, 0.024), close=False)
    lathe(g.mat("beam"), [(Rb(0.03) - 0.02, 0.03), (0.0, 0.03)], 24, mul(DARK, 0.4), close=False)
    worm = [(0.255 * math.cos(a), 1.012 - 0.020 * a / TAU, 0.255 * math.sin(a)) for a in np.linspace(math.pi, math.pi + TAU * 1.0, 40)]
    tube(g.mat("rez"), worm, 0.022, 10, lambda i, k, p: copper(p, 15.0, 0.85 * smooth(1.022, 0.995, p[1])))
    g.move(np.eye(3), (1.85, 0, 0), s0)
    # and out at its foot, drop by drop into a jug
    tube(g, spline([(1.85, 0.40, -0.36), (1.85, 0.395, -0.47), (1.85, 0.385, -0.545), (1.85, 0.340, -0.572), (1.85, 0.318, -0.574)], 12), 0.0165, 10, lambda i, k, p: copper(p, 16.0, 0.5))
    jug(g, (1.85, 0.0, -0.574), "b", 21, None)
    lathe(g.mat("alu"), [(0.014, 0.286), (0.017, 0.300), (0.062, 0.352), (0.065, 0.352), (0.019, 0.297), (0.016, 0.284)], 20, S(0.52, 0.52, 0.50), (1.85, -0.005, -0.574))
    out.append(build("ust", g, 42.0))

    g = Geo()
    g.mat("parazs")
    for i in range(120):
        x, z = r.uniform(-0.150, 0.150), r.uniform(-0.44, 0.02)
        k = r.uniform(0.012, 0.030)
        near = math.hypot(x, (z + 0.22) * 0.75)
        hot = smooth(0.19, 0.02, near) * r.uniform(0.2, 1.0)
        box(g, (x, hole[1] + 0.048 + 0.045 * smooth(0.20, 0.0, near) * r.uniform(0.2, 1.0), z), (k * 1.3, k * 0.7, k), k * 0.2, rot(unit(r.normal(size=3)), r.uniform(0, 3)), mix(S(0.20, 0.025, 0.012), S(1.0, 0.42, 0.09), hot))
    out.append(build("ust_parazs", g, recalc=True))
    return out


def jug(g, at, kind, seed, cork=S(0.56, 0.42, 0.27)):
    """A stoneware jug standing at a place."""
    s0 = len(g.v)
    rnd = np.random.default_rng(seed)
    if kind == "a":
        prof = [(0.0, 0.004), (0.098, 0.0), (0.106, 0.008), (0.112, 0.05), (0.114, 0.17), (0.108, 0.225), (0.088, 0.268), (0.052, 0.296), (0.030, 0.310), (0.0265, 0.330), (0.0300, 0.338), (0.0325, 0.350), (0.0290, 0.358), (0.0185, 0.357), (0.0170, 0.330), (0.0, 0.325)]
        glaze = lambda p: mix(mul(S(0.50, 0.42, 0.30), 0.9 + 0.2 * fbm(p, 26, seed)), S(0.27, 0.175, 0.11), 0.75 * smooth(-0.2, 0.35, fbm(p, 8, seed)) * 0.6)
    else:
        prof = [(0.0, 0.004), (0.110, 0.0), (0.120, 0.008), (0.127, 0.035), (0.128, 0.140), (0.122, 0.168), (0.098, 0.208), (0.058, 0.238), (0.033, 0.250), (0.0275, 0.268), (0.0305, 0.276), (0.0335, 0.289), (0.0300, 0.297), (0.0190, 0.296), (0.0175, 0.270), (0.0, 0.265)]
        glaze = lambda p: mix(mul(S(0.66, 0.60, 0.48), 0.92 + 0.15 * fbm(p, 24, seed)), mul(S(0.27, 0.145, 0.085), 0.9 + 0.3 * fbm(p, 14, seed + 1)), smooth(0.150, 0.158, p[1] + 0.006 * fbm(p, 9, seed + 2)))
    dirt = lambda p, c: mix(c, S(0.36, 0.33, 0.27), 0.40 * smooth(0.0, 0.5, fbm(p, 6, seed + 5)) + 0.35 * smooth(0.05, 0.0, p[1]))
    lathe(g.mat("glaze"), prof, 32, lambda t, k, p: dirt(p, glaze(p)) if k < len(prof) - 2 else S(0.05, 0.04, 0.03), close=False)
    top, neck = (0.330, 0.0265) if kind == "a" else (0.268, 0.0275)
    sh = (0.095, 0.255) if kind == "a" else (0.106, 0.196)
    tube(g, spline([(neck - 0.004, top - 0.004, 0), (neck + 0.030, top + 0.006, 0), (0.090 if kind == "a" else 0.095, top - 0.012, 0), (0.113 if kind == "a" else 0.122, (top + sh[1]) / 2 - 0.006, 0), (sh[0], sh[1], 0)], 16), 0.0095, 9, lambda i, k, p: dirt(p, mul(glaze((p[0], max(p[1], 0.2), p[2])), 0.95)), ry=0.013)
    if cork is not None:
        h = prof[12][1]
        lathe(g.mat("card"), [(0.0165, h - 0.02), (0.0195, h + 0.014), (0.0180, h + 0.018), (0.0, h + 0.0185)], 14, lambda t, k, p: mul(cork, 0.85 + 0.35 * fbm(p, 70, 2)), close=False)
    g.move(rot((0, 1, 0), float(rnd.uniform(0, TAU))), at, s0)


def korsok():
    out = []
    for k, seed in (("a", 3), ("b", 8)):
        g = Geo()
        jug(g, (0, 0, 0), k, seed)
        out.append(build("korso_" + k, g, 50.0))
    return out


def kad():
    g = Geo()
    H = 0.80
    R = lambda t: 0.435 + 0.075 * min(1.0, max(0.0, t))
    staves(g, H, R, 24, 31, mul(OAK, 1.1), 0.026, 6)
    hoops(g, H, R, [(0.07, 0.038), (0.38, 0.034), (0.78, 0.036)], 44, 0.6)
    lathe(g.mat("beam"), [(R(0) - 0.02, 0.055), (0.0, 0.055)], 24, mul(DARK, 0.4), close=False)
    # the mash: a crust with cracks and bubbles on it
    w = R(0.80) - 0.026
    q = np.arange(-w, w, 0.030)
    crust = mesh2d([(w * math.cos(a), w * math.sin(a)) for a in np.linspace(0, TAU, 40, endpoint=False)], (), [(a + 0.012 * fbm((a, b, 0), 40, 1), b + 0.012 * fbm((a, b, 5), 40, 1)) for a in q for b in q], (), 0.012)
    f0 = len(g.f)
    lay(g.mat("clay"), crust, lambda a, b: (a, 0.625 + 0.010 * fbm((a, 0, b), 9, 1), b), lambda p, a, b: mix(mul(S(0.47, 0.36, 0.215), 0.85 + 0.35 * fbm(p, 11, 3)), S(0.62, 0.56, 0.43), 0.55 * smooth(0.10, 0.45, fbm(p, 19, 6))))
    g.turn(f0, (0, 1, 0))
    r = np.random.default_rng(2)
    for i in range(46):
        a, d = r.uniform(0, TAU), (R(0.78) - 0.05) * math.sqrt(r.uniform(0, 1))
        k = r.uniform(0.006, 0.020)
        lathe(g, [(k, 0.0), (k * 0.86, k * 0.42), (k * 0.45, k * 0.72), (0, k * 0.78)], 8, S(0.70, 0.62, 0.45), (math.cos(a) * d, 0.626, math.sin(a) * d), close=False)
    # the paddle left in it
    a, b = np.array([0.10, 0.52, -0.06]), np.array([-0.42, 1.18, 0.26])
    d = unit(b - a)
    rod(g.mat("beam"), a + d * 0.05, b, 0.0165, 0.0145, 10, lambda t, k, p: wood_tone(DEAL, 5)(0.5, 0, (p[1], p[0], p[2])))
    board(g, a - d * 0.16, a + d * 0.14, 0.115, 0.018, np.cross(d, (0, 1, 0)), lambda q, x, p: wood_tone(mul(DEAL, 0.8), 6)(0.5, 0, (q, x, 0)), 0.004)
    g.paint(lambda p, c: mix(c[:3], S(0.17, 0.13, 0.095), 0.5 * smooth(0.30, 0.0, p[1] + 0.10 * fbm(p, 5, 3))) if p[1] < 0.35 else c[:3])
    return build("kad", g, 45.0)


# ------------------------------------------------------------------ the cistern

def wet(p, c):
    """How stone looks that has stood in the water for two hundred years: black-green under its line, a pale rim
    of lime where it used to stand, dark above it as far as the damp climbs."""
    y = p[1] + 0.02 * fbm((p[0] * 3, 0, p[2] * 3), 3, 5)
    c = mix(c, mul(c, 0.55), smooth(0.55, 0.0, y + 0.18 * fbm(p, 3, 8)))
    c = mix(c, S(0.72, 0.70, 0.62), 0.55 * smooth(-0.105, -0.085, y) * smooth(-0.02, -0.06, y) * smooth(-0.5, 0.1, fbm(p, 9, 2)))
    c = mix(c, S(0.15, 0.20, 0.085), 0.65 * smooth(-0.13, -0.17, y) * smooth(-0.6, 0.2, fbm(p, 6, 4)))
    return mix(c, S(0.045, 0.055, 0.030), 0.85 * smooth(-0.175, -0.235, y))


def oszlop():
    g = Geo()
    tone = lambda p, seed: wet(p, _ko((p[0], p[1] + 0.6, p[2]), seed, 0.98))
    chip = lambda t, k, a=1.0: 0.0045 * a * fbm((math.cos(t) * 2, k * 0.37, math.sin(t) * 2), 3.0, 11.0)
    # plinth and base
    s0 = len(g.f)
    sq = lambda w, y, rad: [(a, y, b) for a, b in rrect(0, 0, w * 2, w * 2, rad, 4)]
    loft(g.mat("ko"), [sq(0.275, -0.50, 0.02), sq(0.275, -0.335, 0.02), sq(0.262, -0.320, 0.03), sq(0.14, -0.318, 0.05)], lambda p, i, k: tone(p, 40.0))
    g.turn(s0, lambda m: (m[0], 0.0, m[2]) if m[1] < -0.334 else (0, 1, 0))
    prof = [(0.235, -0.322), (0.258, -0.300), (0.262, -0.275), (0.248, -0.252), (0.222, -0.244), (0.218, -0.226), (0.224, -0.205), (0.212, -0.186)]
    # the shaft, a little fuller in its middle, then the ring round its neck
    prof += [(0.204 + 0.006 * math.sin(math.pi * k / 11) - 0.012 * k / 11, -0.170 + (1.250 + 0.170) * k / 11) for k in range(12)]
    prof += [(0.198, 1.262), (0.214, 1.274), (0.218, 1.292), (0.208, 1.308), (0.192, 1.316)]
    lathe(g, prof, 28, lambda t, k, p: tone(p, 41.0), rmod=lambda t, k: chip(t, prof[k][1] * 6), close=False)
    # the capital: from round to square, a plain leaf on each corner
    loops = []
    for k in range(9):
        u = k / 8
        y = 1.312 + 0.206 * u
        w = 0.190 + 0.052 * u ** 0.8
        e = 2.0 + 7.0 * u ** 1.6
        row = []
        for j in range(32):
            a = TAU * (j + 0.5) / 32
            c, s = math.cos(a), math.sin(a)
            r = w / (abs(c) ** e + abs(s) ** e) ** (1 / e)
            leaf = max(0.0, math.cos(2 * (a - math.pi / 4)) ** 2) if True else 0.0
            r += 0.016 * leaf ** 3 * math.sin(math.pi * min(1.0, u * 1.02)) ** 0.7
            row.append((c * r, y, s * r))
        loops.append(row)
    s0 = len(g.f)
    loft(g, loops, lambda p, i, k: tone(p, 42.0))
    g.turn(s0, lambda m: (m[0], -0.3, m[2]))
    s0 = len(g.f)
    loft(g, [sq(0.232, 1.512, 0.015), sq(0.262, 1.532, 0.018), sq(0.268, 1.540, 0.02), sq(0.268, 1.606, 0.02), sq(0.260, 1.618, 0.025), sq(0.10, 1.620, 0.02)], lambda p, i, k: tone(p, 43.0), caps=(False, True))
    g.turn(s0, lambda m: (m[0], -0.4, m[2]) if m[1] < 1.538 else (m[0], 0.0, m[2]) if m[1] < 1.607 else (0, 1, 0))
    g.v = [tuple(np.array(p) + 0.0035 * np.array([fbm(p, 9.0, 1), 0.0, fbm(p, 9.0, 2)]) * (p[1] > -0.33)) for p in g.v]
    return build("oszlop", g, 42.0)


def peremek():
    out = []
    for name, cuts, seed in (("a", (-0.5, 0.5), 3), ("b", (-0.5, 0.08, 0.5), 7), ("c", (-0.5, -0.20, 0.5), 11)):
        g = Geo()
        for i in range(len(cuts) - 1):
            hewn(g, [(-0.262, -0.12), (0.262, -0.12), (0.262, 0.0), (-0.262, 0.0)], cuts[i] + 0.0045, cuts[i + 1] - 0.0045, S(0.60, 0.555, 0.475), seed + i * 2.7, r=0.020, rough=0.0065, joint=0.0, foot=-0.42)
        # worn hollow where people knelt to draw water
        g.v = [(x, y - (0.007 * math.exp(-((x - 0.1) / 0.24) ** 2) if y > -0.06 else 0.0), z) for x, y, z in g.v]
        out.append(build("perem_" + name, g, 46.0))
    return out


def racsajto():
    g = Geo()
    g.mat("iron")
    W = 1.40
    top = lambda x: 1.12 + 0.36 * math.sqrt(max(0.0, 1 - ((x - W / 2) / (W / 2 + 0.05)) ** 2))
    rust = lambda p: mix(mul(iron(p, 3), 0.95), S(0.36, 0.17, 0.085), 0.80 * smooth(-0.35, 0.35, fbm(p, 7, 5)) + 0.0)
    flat = lambda l, p: rust(p)
    for x in (0.0, W):
        box(g, (x, (top(x) + 0.03) / 2, 0), (0.034, top(x) - 0.03, 0.016), 0.003, None, flat)
    for y in (0.13, 0.78):
        box(g, (W / 2, y, 0.004), (W, 0.034, 0.012), 0.002, None, flat)
    tube(g, [(x, top(x), 0) for x in np.linspace(0, W, 19)], 0.016, 7, lambda i, k, p: rust(p), ry=0.009, up=(0, 0, 1))
    for i in range(1, 11):
        x = W * i / 11
        if i == 7:                                      # one is broken off, another bent
            rod(g, (x, 0.05, 0), (x + 0.012, 0.52, 0.01), 0.0105, None, 8, lambda t, k, p: rust(p))
            continue
        b = 0.055 if i == 8 else 0.0
        tube(g, spline([(x, 0.03, 0), (x + b, 0.42, b * 0.6), (x + b * 0.3, 0.80, 0), (x, top(x), 0)], 9), 0.0105, 8, lambda j, k, p: rust(p))
        for y in (0.13, 0.78):
            screw(g, (x, y, 0.012), (0, 0, 1), 0.008, rust((x, y, 0)))
    for y in (0.24, 0.96):                              # hinges
        box(g, (0.10, y, -0.010), (0.24, 0.040, 0.007), 0.002, None, flat)
        rod(g, (-0.020, y - 0.035, 0), (-0.020, y + 0.035, 0), 0.014, None, 10, lambda t, k, p: rust(p))
    box(g, (W - 0.03, 0.70, 0.0), (0.10, 0.13, 0.032), 0.004, None, flat)      # the lock, and the hasp somebody sawed through
    tube(g, spline([(W + 0.012, 0.64, 0.02), (W + 0.05, 0.61, 0.028), (W + 0.055, 0.56, 0.030), (W + 0.035, 0.535, 0.030)], 9), 0.0055, 6, lambda i, k, p: rust(p))
    return build("racsajto", g, 45.0)


# ------------------------------------------------------------------ by the lake

def stegpallo():
    g = Geo()
    r = np.random.default_rng(12)
    L, W = 4.10, 0.96
    grey = S(0.36, 0.325, 0.27)
    damp = lambda p, c: mix(c, S(0.10, 0.115, 0.065), 0.55 * smooth(-0.10, -0.33, p[1] + 0.05 * fbm(p, 4, 2)))
    for s in (-1, 1):                                   # what the boards are nailed to
        z = s * (W / 2 - 0.13)
        tube(g.mat("beam"), spline([(-L / 2 + 0.04, -0.082, z), (-0.6, -0.088, z + 0.012), (0.7, -0.080, z - 0.008), (L / 2 - 0.05, -0.084, z)], 12), 0.050, 9, lambda i, k, p, s=s: damp(p, wood_tone(mul(grey, 0.8), 3 + s)(0.5, 0, (p[0], p[1], p[2]))), ry=0.046)
        for x in (-0.95, 0.40, L / 2 - 0.16):
            a = np.array([x, -1.20, z + s * 0.10])
            tube(g, spline([a, a + (0.012, 0.5, -s * 0.012), a + (0.0, 0.9, -s * 0.03), (x, -0.035 if not (s < 0 and x > 1) else 0.02, z + s * 0.055)], 10), 0.054, 10, lambda i, k, p, x=x, s=s: damp(p, mul(wood_tone(mul(grey, 0.72), x + s)(0.5, 0, (p[1], p[0], p[2])), 0.95)))
    x = -L / 2
    i = 0
    while x < L / 2 - 0.05:                             # the boards
        w = min(float(r.uniform(0.115, 0.165)), L / 2 - x)
        o = r.uniform(-0.022, 0.022)
        t = wood_tone(mul(grey, r.uniform(0.84, 1.14)), i * 1.7)
        dip = -0.012 if i == 13 else 0.0
        board(g, (x + w / 2, -0.016 + dip, -W / 2 + o), (x + w / 2 + r.uniform(-0.006, 0.006), -0.016, W / 2 + o), w - 0.010, 0.030, (1, 0, 0),
              lambda q, u, p, t=t: mix(t(0.5, 0, (q, u, 0)), S(0.17, 0.20, 0.105), 0.40 * smooth(0.0, 0.5, fbm(p, 3.0, 9))), 0.004, 3, 0.004, float(i))
        for s in (-1, 1):
            for q in (-0.028, 0.028):
                screw(g.mat("iron"), (x + w / 2 + q, -0.0005 + dip * (s < 0), s * (W / 2 - 0.13)), (0, 1, 0), 0.0055, S(0.24, 0.14, 0.09))
        g.mat("beam")
        x += w
        i += 1
    # the post with its arm for a lamp
    p0 = np.array([L / 2 - 0.16, -0.02, -(W / 2 - 0.13) - 0.055])
    tube(g, spline([p0, p0 + (0.010, 0.62, 0.006), p0 + (-0.004, 1.18, -0.004), p0 + (0.004, 1.50, 0.0)], 14), list(np.linspace(0.044, 0.036, 14)), 10, lambda i, k, p: wood_tone(mul(grey, 0.95), 31)(0.5, 0, (p[1], p[0], p[2])))
    tube(g, spline([p0 + (0.0, 1.38, 0.0), p0 + (-0.10, 1.44, 0.10), p0 + (-0.22, 1.47, 0.26)], 9), list(np.linspace(0.027, 0.020, 9)), 9, lambda i, k, p: wood_tone(mul(grey, 0.9), 33)(0.5, 0, (p[2], p[0], p[1])))
    tube(g, spline([p0 + (-0.012, 1.10, 0.020), p0 + (-0.060, 1.27, 0.075), p0 + (-0.115, 1.425, 0.125)], 7), 0.016, 8, lambda i, k, p: wood_tone(mul(grey, 0.85), 35)(0.5, 0, (p[1], p[0], p[2])))
    tube(g.mat("iron"), spline([p0 + (-0.20, 1.445, 0.235), p0 + (-0.20, 1.405, 0.237), p0 + (-0.185, 1.390, 0.232), p0 + (-0.175, 1.402, 0.228)], 9), 0.0045, 6, lambda i, k, p: iron(p, 2))
    return build("stegpallo", g, 45.0)


SNAIL = [((-0.385, 0.375, 0.050, 0.490), 0.0105)] + [((c[0] - s, c[0] + s, c[1] - s, c[1] + s), 0.0080) for c, s, _a in LEAVES] + [((-0.47, 0.47, 0.005, 0.050), 0.0105)]
ALL = {
    "oriashordo_a": lambda: great("oriashordo_a", 4, OAK, carved_snail, SNAIL, False),
    "oriashordo_b": lambda: great("oriashordo_b", 13, mul(OAK, 0.90), carved_grapes, [((-0.46, 0.46, 0.03, 0.585), 0.0105)], True),
    "oriashordo_c": lambda: great("oriashordo_c", 22, mul(OAK, 1.06), lambda P: cut(P, "1894", (-0.215, 0.20), 0.150, 0.088), [((-0.25, 0.25, 0.17, 0.38), 0.0095)], True),
    "hordoletra": hordoletra, "palacktarto": palacktarto, "palack": palackok, "ust": ust, "korso": korsok, "kad": kad,
    "oszlop": oszlop, "perem": peremek, "racsajto": racsajto, "stegpallo": stegpallo}


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    done = []
    for name, fn in ALL.items():
        if not ONLY or name in ONLY:
            r = fn()
            done += r if isinstance(r, list) else [r]
    for o in done:
        if o.name != "ust_parazs" and not o.name.endswith("_tav"):
            bake_ao([o], 0.85, 28, 0.05 if o.name.startswith("palack_") else 0.16, 0.22)
    for o in done:
        print("part %-18s %6d tris  %s" % (o.name, tris(o), [m.name for m in o.data.materials]))
    export(OUT, done)
    print("exported", OUT)


if __name__ == "__main__":
    main()
