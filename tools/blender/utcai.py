"""What stands along the streets of Snail Hollow. Used by falu.py.

  oszlop   villanyoszlop the wooden pole with its lamp arm, villanykar its cross arm with the glass insulators (it is
           turned to where the wires go), trafo the transformer some of them carry, lampa_bura the lamp's shade,
           lampa_ego its bulb
  utca     pad the bench at a gate, kerites one picket of a garden fence and kerites_oszlop its post, kiskapu the
           garden gate, kut the well on the square, leveles a mailbox on its post (leveles_szin the box itself, for the
           game to paint), postasor four of them in a row where the roads part, tuzcsap the hydrant, tabla_oszlop the
           post of a road sign with tabla_stop, tabla_csiga and tabla_feher to go on it, tabla_vasut the crossed boards
           at the railroad, emlektabla the cast plate that tells what happened here, udvozlo the painted sign where one comes into town, tejeskanna, muskatli the
           window box, zaszlotarto the bracket and the little pole of a porch flag (screwed on at the origin, leaning out to +z)

Materials are named as in scripts/gear.gd."""
import math

import numpy as np

from epulet import LARCH, MOSS, TIN, Plane, Slope, rect
from hazak import cedar
from plants import blob, geranium
from shapes import S, TAU, Geo, board, box, build, fbm, lathe, loft, mix, mul, rod, rot, smooth, spline, tube, unit, worn
import shed
from usa import BARE, DARK, PAINT, bar, face, frustum, lath, paint, shakes, stick


def beam(g, *a, **k):
    shed.beam(g.mat("beam"), *a, **k)


IRON = S(0.21, 0.18, 0.16)


def oszlop():
    g = Geo()
    H = 5.6
    tar = S(0.285, 0.222, 0.168)
    n = 15
    pts = [(0.010 * math.sin(i * 0.9), -0.45 + (H + 0.45) * i / n, 0.008 * math.cos(i * 1.3)) for i in range(n + 1)]
    tube(g.mat("beam"), pts, [0.102 - 0.034 * i / n for i in range(n + 1)], 14, lambda i, k, p: mul(mix(tar, S(0.36, 0.33, 0.29), 0.5 * smooth(0.5, 4.5, p[1]) * smooth(-0.3, 0.4, fbm((p[0] * 9, p[1] * 0.7, p[2] * 9), 2))), 0.92 + 0.2 * fbm((p[0] * 14, p[1], p[2] * 14), 2, 3)), caps="flat")
    # its number, nailed on, and what is left of a notice about somebody's cat
    box(g.mat("alu"), (0.0, 1.62, 0.0935), (0.070, 0.036, 0.0015), 0.0005, None, S(0.62, 0.62, 0.60))
    for i, (x, h) in enumerate(((-0.018, 0.020), (0.0, 0.020), (0.018, 0.020))):
        box(g.mat("plastic"), (x, 1.62, 0.0945), (0.010, h, 0.001), 0.0, None, S(0.08, 0.08, 0.08))
    box(g.mat("card"), (0.004, 1.20, 0.0965), (0.105, 0.135, 0.0012), 0.0, rot((0, 0, 1), 0.05), lambda l, p: mul(S(0.80, 0.77, 0.68), 0.9 + 0.2 * fbm(p, 9)))
    for x, y in ((-0.040, 1.262), (0.046, 1.266)):
        lathe(g.mat("iron"), [(0.0, 0.0), (0.004, 0.0), (0.0035, 0.003), (0.0, 0.0035)], 7, IRON, (x, y, 0.097), rot((1, 0, 0), math.pi / 2), close=False)
    # the wire that goes down into the ground beside it, under a lath
    stick(g.mat("beam"), (0.085, 0.0, 0.030), (0.080, 2.3, 0.026), 0.036, 0.016, (0, 0, 1), mul(tar, 1.25))
    # the cross arm and its glass: a part of its own, turned to where the wires go
    k = Geo()
    top = pts[-2]
    lathe(k.mat("iron"), [(0.071, -0.016), (0.077, -0.016), (0.077, 0.016), (0.071, 0.016)], 16, IRON, (top[0], H - 0.42, top[2]))
    stick(k.mat("beam"), (-0.56, H - 0.42, 0.085), (0.56, H - 0.42, 0.085), 0.075, 0.095, (0, 0, 1), lambda p: mul(mix(tar, S(0.42, 0.38, 0.33), 0.55), 0.9 + 0.25 * fbm((p[0] * 2, p[1] * 9, p[2] * 9), 1.5)), 0.008, 0.3)
    for s in (-1, 1):
        stick(k.mat("iron"), (s * 0.40, H - 0.43, 0.132), (s * 0.02, H - 0.80, 0.084), 0.030, 0.005, (0, 1, 0), IRON)
    aqua = S(0.42, 0.66, 0.62)
    for x in (-0.46, -0.22, 0.22, 0.46):
        rod(k.mat("wood"), (x, H - 0.375, 0.085), (x, H - 0.29, 0.085), 0.012, 0.009, 8, S(0.45, 0.35, 0.24))
        lathe(k.mat("glaze"), [(0.022, -0.012), (0.036, -0.014), (0.039, 0.0), (0.036, 0.022), (0.028, 0.034), (0.031, 0.044), (0.031, 0.052), (0.021, 0.060), (0.023, 0.072), (0.017, 0.085), (0.0, 0.089)], 14, lambda t, q, p: mul(aqua, 0.85 + 0.12 * (q % 3)), (x, H - 0.31, 0.085), close=False)
    # the lamp's arm: a pipe bent like a crook
    green = S(0.15, 0.20, 0.175)
    arm = spline([(0.0, H - 1.55, 0.07), (0.0, H - 1.05, 0.30), (0.0, H - 0.92, 0.78), (0.0, H - 1.06, 1.12), (0.0, H - 1.16, 1.18)], 26)
    tube(g.mat("black"), arm, 0.018, 8, worn(S(0.34, 0.35, 0.34), 0.25), caps="flat")
    tube(g, [(0.0, H - 1.95, 0.075), (0.0, H - 0.950, 0.52)], 0.010, 8, worn(S(0.34, 0.35, 0.34), 0.25), caps="flat")
    tube(g.mat("rubber"), spline([(0.0, H - 0.40, 0.09), (0.05, H - 0.85, 0.14), (0.03, H - 1.0, 0.40), (0.0, H - 0.90, 0.75)], 18), 0.006, 6, S(0.06, 0.06, 0.06), caps="flat")
    for y in (H - 1.55, H - 1.95):
        lathe(g.mat("iron"), [(0.082, -0.014), (0.090, -0.014), (0.090, 0.014), (0.082, 0.014)], 16, IRON, (0, y, 0))
    # the shade: a plate of enamel with waves pressed into it
    b = Geo()
    c = np.array([0.0, H - 1.16, 1.18])
    lathe(b.mat("painted_steel"), [(0.074, -0.046), (0.054, -0.030), (0.046, 0.026), (0.020, 0.032)], 24, lambda t, k_, p: worn(green, 0.2), c, close=False)
    m = 60
    rs = (0.074, 0.105, 0.145, 0.190, 0.232, 0.243)
    ys = (-0.046, -0.062, -0.074, -0.086, -0.100, -0.108)
    for lift, tone, up in ((0.0, green, 1), (-0.004, S(0.88, 0.87, 0.80), -1)):
        b.mat("painted_steel")
        rows = []
        for r, y in zip(rs, ys):
            amp = 0.016 * smooth(0.09, 0.20, r)
            rows.append([b.vert(c + (math.cos(TAU * i / m) * r, y + lift + amp * math.cos(TAU * i / m * 15), math.sin(TAU * i / m) * r), worn(mul(tone, 0.94 + 0.10 * math.cos(TAU * i / m * 15)), 0.12)) for i in range(m)])
        s0 = len(b.f)
        for i in range(len(rows) - 1):
            for j in range(m):
                q = (j + 1) % m
                b.face((rows[i][j], rows[i][q], rows[i + 1][q], rows[i + 1][j]), [(j * 0.02, i * 0.04), (j * 0.02 + 0.02, i * 0.04), (j * 0.02 + 0.02, i * 0.04 + 0.04), (j * 0.02, i * 0.04 + 0.04)])
        b.turn(s0, (0, up, 0))
    e = Geo()
    blob(e.mat("izzo"), c - (0, 0.115, 0), (0.038, 0.050, 0.038), S(1.0, 0.86, 0.60), None, 14, 10, 0.0)
    lathe(e, [(0.0, -0.045), (0.018, -0.046), (0.018, -0.080), (0.0, -0.081)], 12, S(1.0, 0.86, 0.60), c, close=False)
    print("lamp at", (c - (0, 0.12, 0)).round(3), "wires at y", round(H - 0.24, 3), "z 0.085")
    # the transformer: a can as big as a barrel
    t = Geo()
    at = np.array([0.0, H - 1.42, -0.27])
    can = lambda t_, k_, p: worn(mul(S(0.50, 0.53, 0.53), 0.9 + 0.2 * fbm(p, 4, 2)), 0.12 + 0.2 * smooth(0.10, 0.0, p[1] - at[1]))
    lathe(t.mat("painted_steel"), [(0.0, 0.0), (0.150, 0.0), (0.158, 0.012), (0.158, 0.47), (0.168, 0.475), (0.168, 0.505), (0.150, 0.520), (0.06, 0.550), (0.0, 0.552)], 26, can, at, close=False)
    for i in range(12):                           # ribs that cool it
        a = math.pi + math.pi * (i + 0.5) / 12
        d = np.array([math.cos(a), 0, math.sin(a)])
        box(t, at + d * 0.170 + (0, 0.235, 0), (0.030, 0.34, 0.007), 0.001, np.stack([d, (0, 1, 0), np.cross(d, (0, 1, 0))], 1), worn(S(0.48, 0.51, 0.51), 0.15))
    for y in (0.10, 0.40):
        box(t.mat("iron"), at + (0, y, 0.165), (0.07, 0.045, 0.06), 0.004, None, IRON)
    for s in (-1, 1):
        q = at + np.array([s * 0.075, 0.515, -0.02])
        lathe(t.mat("glaze"), [(0.0, 0.0), (0.020, 0.0), (0.028, 0.012), (0.018, 0.022), (0.026, 0.034), (0.016, 0.044), (0.022, 0.056), (0.011, 0.070), (0.0, 0.074)], 12, S(0.42, 0.22, 0.14), q, close=False)
        tube(t.mat("rubber"), spline([q + (0, 0.07, 0), q + (s * 0.03, 0.22, 0.03), (s * 0.16, H - 0.62, -0.05), (s * 0.20, H - 0.40, 0.05)], 14), 0.005, 5, S(0.06, 0.06, 0.06), caps="flat")
    return [build("villanyoszlop", g, 45.0), build("villanykar", k, 45.0), build("lampa_bura", b, 40.0, recalc=False), build("lampa_ego", e, 60.0), build("trafo", t, 42.0)]


# ------------------------------------------------------------------ fences

def pale(wear=0.22, foot=0.0):
    return paint(PAINT, 2.0, wear, foot, 0.4)


def spike(g, x, y0, y1, w, t, col, z=0.0, tip=0.065):
    """One picket with its point."""
    stick(g.mat("fal"), (x, y0, z), (x, y1, z), w, t, (1, 0, 0), col, 0.0, 0.45, (True, False))
    a, b, h = (x - w / 2, y1), (x + w / 2, y1), (x, y1 + tip)
    for d, n in ((t / 2, 1), (-t / 2, -1)):
        s0 = len(g.f)
        g.face([g.vert((*p, z + d), col((*p, z + d))) for p in (a, b, h)], [(p[1], p[0]) for p in (a, b, h)])
        g.turn(s0, (0, 0, n))
    for p, q, n in ((b, h, (1, 1, 0)), (h, a, (-1, 1, 0))):
        s0 = len(g.f)
        v = [(*p, z - t / 2), (*p, z + t / 2), (*q, z + t / 2), (*q, z - t / 2)]
        g.face([g.vert(u, mul(col(u), 0.9)) for u in v], [(0, 0), (0, t), (0.07, t), (0.07, 0)])
        g.turn(s0, n)


def fences():
    out = []
    g = Geo()
    spike(g, 0.0, 0.055, 0.86, 0.078, 0.020, pale())
    out.append(build("kerites", g, 45.0))
    g = Geo()
    col = pale(0.28)
    stick(g.mat("fal"), (0, -0.4, 0), (0, 0.98, 0), 0.100, 0.100, (1, 0, 0), col, 0.006, 0.35, (False, True))
    stick(g, (0, 0.98, 0), (0, 1.002, 0), 0.134, 0.134, (1, 0, 0), col, 0.004)
    q = rect(-0.055, -0.055, 0.055, 0.055)
    for i in range(4):                            # its cap: a low pyramid
        a, b = q[i], q[(i + 1) % 4]
        s0 = len(g.f)
        g.face([g.vert(p, col(p)) for p in ((a[0], 1.002, a[1]), (b[0], 1.002, b[1]), (0, 1.052, 0))], [(0, 0), (0.1, 0), (0.05, 0.07)])
        g.turn(s0, ((a[0] + b[0]) / 2, 0.05, (a[1] + b[1]) / 2))
    out.append(build("kerites_oszlop", g, 45.0))
    g = Geo()
    col = pale(0.24)
    for i in range(8):
        x = 0.055 + i * 0.121
        spike(g, x, 0.08, 0.80 + 0.13 * math.sin(math.pi * (i + 0.5) / 8), 0.072, 0.020, col, tip=0.060)
    for y in (0.25, 0.70):
        stick(g.mat("fal"), (0.0, y, -0.027), (0.95, y, -0.027), 0.070, 0.032, (0, 1, 0), col, 0.003)
    stick(g, (0.05, 0.28, -0.028), (0.90, 0.67, -0.028), 0.060, 0.028, (0, 1, 0), col, 0.003)
    for y in (0.25, 0.70):
        tube(g.mat("iron"), [(-0.03, y, 0.013), (0.36, y, 0.013)], [0.013, 0.005], 6, S(0.13, 0.12, 0.115), ry=0.003, up=(0, 0, 1))
    out.append(build("kiskapu", g, 45.0))
    return out


# ------------------------------------------------------------------ mail

def mailbox(g, c, at, yaw=0.0, col=PAINT, up=False, k=1.0):
    """A box of tin with a round back, its door towards +z, a red flag on its side (up: there is something to fetch).
    c: where the box goes, g: what is never painted another colour."""
    s0, s1 = len(g.v), len(c.v)
    L, w, h = 0.40, 0.165, 0.110
    n = 10
    prof = [(-w / 2, 0.0), (w / 2, 0.0), (w / 2, h)] + [(w / 2 * math.cos(t), h + w / 2 * math.sin(t)) for t in np.linspace(0, math.pi, n)[1:-1]] + [(-w / 2, h)]
    tone = lambda p: worn(mul(col, 0.93 + 0.12 * fbm(p, 5, 3)), 0.12)
    c.mat("painted_steel")
    for z0, z1, grow in ((-L / 2, L / 2 - 0.012, 0.0), (L / 2 - 0.030, L / 2, 0.006)):
        ring = [(x * (1 + 2 * grow / w), y + grow * (1 if y > 0.01 else -1)) for x, y in prof]
        loft(c, [[(x, y, z) for x, y in ring] for z in (z0, (z0 + z1) / 2, z1)], lambda p, i, k_: tone(p), caps=(True, True))
    # ridges pressed into its back and round the door
    for z in (-0.10, 0.02):
        tube(c, [(x * 1.012, y * 1.006, z) for x, y in prof[2:]], 0.0045, 5, lambda i, k_, p: tone(p), caps="flat")
    face(c, Plane((0, 0, L / 2 + 0.001)), [(x * 0.80, 0.012 + y * 0.84, 0.0) for x, y in prof], (0, 0, 1), lambda p: mul(tone(p), 0.94))
    box(g.mat("iron"), (0, h + w / 2 - 0.006, L / 2 + 0.010), (0.034, 0.012, 0.020), 0.002, None, IRON)
    # the flag
    red = S(0.72, 0.09, 0.07)
    p = np.array([w / 2 + 0.006, 0.105, 0.045])
    d = np.array([0, 1.0, 0]) if up else np.array([0, 0.05, -1.0])
    e = np.array([0, 0, -1.0]) if up else np.array([0, 1.0, 0])
    stick(g.mat("painted_steel"), p - d * 0.012, p + d * 0.165, 0.014, 0.0035, e, worn(red, 0.1))
    stick(g, p + d * 0.120 + e * 0.022, p + d * 0.180 + e * 0.022, 0.058, 0.0035, e, worn(red, 0.1))
    lathe(g.mat("iron"), [(0.0, 0.0), (0.008, 0.0), (0.006, 0.005), (0.0, 0.006)], 8, IRON, p, rot((0, 0, 1), -math.pi / 2), close=False)
    M = rot((0, 1, 0), yaw) * k
    g.move(M, at, s0)
    if c is not g:
        c.move(M, at, s1)


def mail():
    g, c = Geo(), Geo()
    old = lambda p: mix(mul(S(0.46, 0.40, 0.33), 0.86 + 0.25 * fbm((p[0] * 9, p[1] * 1.5, p[2] * 9), 1.8, 2)), MOSS, 0.25 * smooth(0.35, 0.0, p[1]))
    stick(g.mat("beam"), (0, -0.35, 0), (0, 0.82, 0), 0.090, 0.090, (1, 0, 0), old, 0.008, 0.3)
    stick(g, (0, 0.80, -0.19), (0, 0.80, 0.19), 0.110, 0.030, (1, 0, 0), old, 0.004)
    stick(g, (0, 0.56, 0.035), (0, 0.79, 0.165), 0.055, 0.045, (1, 0, 0), old, 0.004)
    mailbox(g, c, (0, 0.816, 0), 0.0, PAINT, False)
    out = [build("leveles", g, 45.0), build("leveles_szin", c, 42.0)]
    # four in a row, for the farms out on the ridge
    g = Geo()
    for x in (-0.62, 0.62):
        stick(g.mat("beam"), (x, -0.35, 0), (x * 1.01, 0.80, 0.01), 0.095, 0.095, (1, 0, 0), old, 0.008, 0.3)
    stick(g, (-0.92, 0.815, 0.01), (0.92, 0.805, 0.01), 0.150, 0.036, (0, 0, 1), old, 0.005, 0.3)
    for i, (x, tone, yaw, up, k) in enumerate(((-0.68, S(0.58, 0.60, 0.60), 0.04, False, 1.0), (-0.23, S(0.62, 0.18, 0.13), -0.05, True, 0.96), (0.22, S(0.86, 0.84, 0.77), 0.03, False, 1.04), (0.67, S(0.26, 0.38, 0.33), 0.10, False, 0.98))):
        mailbox(g, g, (x, 0.828, 0.01), yaw, tone, up, k)
    out.append(build("postasor", g, 42.0))
    return out


# ------------------------------------------------------------------ road signs, the hydrant

def signs():
    out = []
    # a post of rolled steel with holes all the way up
    g = Geo()
    zinc = lambda p: worn(mul(S(0.46, 0.50, 0.48), 0.9 + 0.2 * fbm(p, 4, 3)), 0.25)
    sect = [(-0.034, 0.010), (-0.030, 0.010), (-0.018, -0.012), (0.018, -0.012), (0.030, 0.010), (0.034, 0.010), (0.034, 0.013), (0.028, 0.013), (0.016, -0.009), (-0.016, -0.009), (-0.028, 0.013), (-0.034, 0.013)]
    loft(g.mat("lemez"), [[(x, y, z) for x, z in sect[::-1]] for y in (-0.4, 0.2, 0.9, 1.6, 2.06)], lambda p, i, k: zinc(p), caps=(False, True))
    for i in range(20):
        lathe(g.mat("black"), [(0.0, 0.0), (0.0055, 0.0)], 8, DARK, (0, 0.10 + i * 0.10, -0.0085), rot((1, 0, 0), math.pi / 2), close=False)
    for y in (1.48, 1.90):
        lathe(g.mat("iron"), [(0.0, 0.0), (0.010, 0.0), (0.010, 0.006), (0.0, 0.007)], 6, IRON, (0, y, 0.0285), rot((1, 0, 0), math.pi / 2), close=False)
    out.append(build("tabla_oszlop", g, 40.0))
    back = lambda p: worn(mul(S(0.60, 0.61, 0.60), 0.9 + 0.2 * fbm(p, 3)), 0.2)

    def plate(outline, layers, name, extra=None):
        """A sheet with its paint in layers: [(how far in from the edge, colour) ...]. Its middle is the origin."""
        g = Geo()
        P = Plane((0, 0, 0))
        q = np.asarray(outline, float)
        inner = lambda d: [tuple(v) for v in q * (1 - d / np.abs(q).max())]
        n = len(q)
        for i, (d, col) in enumerate(layers):
            r = inner(d)
            z = 0.0020 + 0.0007 * i
            face(g.mat("painted_steel"), P, [(*v, z) for v in r], (0, 0, 1), lambda p, col=col: worn(mul(col, 0.94 + 0.12 * fbm(p, 2.5, 4)), 0.03 + 0.22 * max(0.0, fbm(p, 4, 8))))
        face(g.mat("lemez"), P, [(*v, 0.0) for v in q], (0, 0, -1), back)
        for i in range(n):
            a, b = q[i], q[(i + 1) % n]
            m = (a + b) / 2
            face(g, P, [(*a, 0.0), (*b, 0.0), (*b, 0.002), (*a, 0.002)], (m[0], m[1], 0), back)
        if extra:
            extra(g, P)
        out.append(build(name, g, 30.0, recalc=False))
    r = 0.235 / math.cos(math.pi / 8)
    octagon = [(r * math.cos(TAU * (i + 0.5) / 8), r * math.sin(TAU * (i + 0.5) / 8)) for i in range(8)]
    white, red, yellow, black = S(0.90, 0.90, 0.87), S(0.66, 0.06, 0.05), S(0.92, 0.66, 0.06), S(0.055, 0.05, 0.05)
    plate(octagon, [(0.0, white), (0.016, red)], "tabla_stop")
    rr = 0.33
    diamond = []
    for i in range(4):                            # its corners are rounded
        a = math.pi / 2 * i
        c = np.array([math.cos(a), math.sin(a)]) * (rr - 0.045)
        for t in (-0.6, -0.2, 0.2, 0.6):
            diamond.append(tuple(c + np.array([math.cos(a + t), math.sin(a + t)]) * 0.032))
    plate(diamond, [(0.0, yellow), (0.016, black), (0.026, yellow)], "tabla_csiga", crossing)
    plate(rect(-0.20, -0.25, 0.20, 0.25), [(0.0, white), (0.014, black), (0.022, white)], "tabla_feher")
    # two crossed boards where the road goes over the rails, on a wooden post of its own
    g = Geo()
    col = paint(PAINT, 5.0, 0.14, 0.0)
    stick(g.mat("fal"), (0, -0.4, 0), (0, 2.36, 0), 0.090, 0.090, (1, 0, 0), col, 0.008, 0.35)
    P = Plane((0, 1.92, 0.046))
    e = 0.48 / math.sqrt(2)
    for s, d in ((1, 0.0), (-1, 0.021)):
        for f in (1, -1):                         # both faces alike
            Q = P if f > 0 else Plane((0, 1.92, -0.046), (-1, 0, 0))
            lath(g, Q, (-e * s, -e), (e * s, e), 0.135, d, d + 0.020, col, 0.004, 0.4)
    out.append(build("tabla_vasut", g, 40.0))
    return out


def crossing(g, P):
    """What the yellow sign warns of: a snail, on its way."""
    black, yellow = S(0.055, 0.05, 0.05), S(0.92, 0.66, 0.06)
    z = 0.0046
    body = [(-0.165, -0.082), (0.080, -0.082), (0.112, -0.070), (0.124, -0.040), (0.128, 0.0), (0.150, 0.030), (0.140, 0.044), (0.112, 0.044), (0.090, 0.022), (0.078, -0.022), (0.056, -0.042), (-0.060, -0.044), (-0.120, -0.062)]
    from shapes import mesh2d
    q, T = mesh2d(body, [], (), gap=0.01)
    g.mat("painted_steel")
    ids = [g.vert(P(x, y, z), black) for x, y in q]
    s0 = len(g.f)
    for t in T:
        g.face([ids[i] for i in t], [q[i] for i in t])
    g.turn(s0, P.n)
    for (x0, y0), (x1, y1) in (((0.134, 0.038), (0.150, 0.086)), ((0.118, 0.040), (0.120, 0.090))):
        tube(g, [P(x0, y0, z), P(x1, y1, z)], 0.0055, 5, black, ry=0.0006, up=P.n, caps="flat")
        blob(g, P(x1, y1 + 0.004, z), (0.0105, 0.0105, 0.0012), black, None, 10, 5, 0.0)
    c = (-0.032, 0.020)
    face(g, P, [(c[0] + 0.090 * math.cos(t), c[1] + 0.085 * math.sin(t), z + 0.0004) for t in np.linspace(0, TAU, 30, endpoint=False)], (0, 0, 1), black)
    sp = [P(c[0] + 0.012 + math.cos(a) * r, c[1] - 0.004 + math.sin(a) * r * 0.96, z + 0.0010) for a, r in ((TAU * 2.1 * k / 46 + 0.6, 0.066 * (1 - k / 46) ** 0.8 + 0.006) for k in range(46))]
    tube(g, sp, [0.0050 - 0.0018 * k / 45 for k in range(46)], 5, yellow, ry=0.0006, up=P.n, caps="flat")


def markers():
    """A plate of cast iron on a post, and the sign that greets whoever comes into town. The game writes on both."""
    from shapes import mesh2d
    out = []
    g = Geo()
    blue, gold = S(0.055, 0.105, 0.135), S(0.78, 0.60, 0.25)
    cast = lambda p: worn(mul(blue, 0.90 + 0.25 * fbm(p, 6, 3)), 0.05 + 0.25 * max(0.0, fbm(p, 3, 7)))
    rod(g.mat("painted_steel"), (0, -0.4, 0), (0, 1.30, 0), 0.038, None, 14, lambda t, k, p: cast(p))
    lathe(g, [(0.062, 0.0), (0.066, 0.05), (0.046, 0.075), (0.040, 0.12)], 16, lambda t, k, p: cast(p), close=False)
    lathe(g, [(0.040, 1.20), (0.056, 1.215), (0.056, 1.245), (0.046, 1.26), (0.052, 1.285)], 16, lambda t, k, p: cast(p), close=False)
    # its outline: square shoulders and a round head
    w, y0, y1, r = 0.52, 1.28, 1.92, 0.155
    head = [(r * math.cos(t), y1 + 0.07 + r * 0.92 * math.sin(t)) for t in np.linspace(-0.10, math.pi + 0.10, 15)]
    line = [(-w, y0 + 0.03), (-w + 0.03, y0), (w - 0.03, y0), (w, y0 + 0.03), (w, y1 - 0.05), (w - 0.05, y1 - 0.045), (w - 0.06, y1), (0.21, y1), (0.185, y1 + 0.035)] + head + [(-0.185, y1 + 0.035), (-0.21, y1), (-w + 0.06, y1), (-w + 0.05, y1 - 0.045), (-w, y1 - 0.05)]
    P = Plane((0, 0, 0))
    d = 0.016
    q, T = mesh2d(line, [], (), gap=0.05)
    for s in (1, -1):
        ids = [g.vert((x, y, s * d), cast((x, y, s * d))) for x, y in q]
        s0 = len(g.f)
        for t in T:
            g.face([ids[i] for i in t], [q[i] for i in t])
        g.turn(s0, (0, 0, s))
        ring = lambda k, z: [(x * k, (y - 1.62) * (k + (1 - k) * 0.2) + 1.62, z) for x, y in line]
        tube(g, ring(0.965, s * (d + 0.003)), 0.0085, 6, lambda i, k, p: worn(gold, 0.15), closed=True)
        # a snail on its head
        c = (0.004, y1 + 0.068)
        sp = [(c[0] + math.cos(a) * r_, c[1] + math.sin(a) * r_, s * (d + 0.004)) for a, r_ in ((TAU * 2.2 * k / 44 + 0.4, 0.062 * (1 - k / 44) ** 0.8 + 0.006) for k in range(44))]
        tube(g, sp, [0.0085 - 0.003 * k / 43 for k in range(44)], 6, lambda i, k, p: worn(gold, 0.12), caps="flat")
        tube(g, spline([(-0.105, c[1] - 0.068, s * (d + 0.003)), (0.0, c[1] - 0.074, s * (d + 0.003)), (0.075, c[1] - 0.062, s * (d + 0.003)), (0.100, c[1] - 0.018, s * (d + 0.003)), (0.116, c[1] + 0.020, s * (d + 0.003))], 12), [0.004, 0.006, 0.009, 0.010, 0.010, 0.010, 0.010, 0.010, 0.010, 0.010, 0.009, 0.008], 6, lambda i, k, p: worn(gold, 0.12), caps="flat")
        for dx in (0.014, -0.010):
            tube(g, [(0.112, c[1] + 0.024, s * (d + 0.003)), (0.112 + dx, c[1] + 0.058, s * (d + 0.003))], 0.0032, 5, gold, caps="flat")
    n = len(line)
    for i in range(n):
        a, b = line[i], line[(i + 1) % n]
        s0 = len(g.f)
        g.face([g.vert(v, cast(v)) for v in ((*a, d), (*b, d), (*b, -d), (*a, -d))], [(0, 0), (0.1, 0), (0.1, 0.03), (0, 0.03)])
        g.turn(s0, lambda m: m - np.array([0, 1.62, 0]))
    out.append(build("emlektabla", g, 42.0))
    # the greeting: boards between two posts, their top cut to a curve, painted dark green with a cream line
    g = Geo()
    white = paint(PAINT, 12.0, 0.22, 0.0)
    for s in (-1, 1):
        x = s * 1.12
        stick(g.mat("fal"), (x, -0.45, 0), (x, 1.62, 0), 0.115, 0.115, (1, 0, 0), white, 0.008, 0.35, (False, True))
        stick(g, (x, 1.62, 0), (x, 1.645, 0), 0.155, 0.155, (1, 0, 0), white, 0.004)
        blob(g, (x, 1.705, 0), (0.062, 0.062, 0.062), lambda p, d_: white(p), None, 14, 9, 0.0)
    green = paint(S(0.075, 0.150, 0.110), 14.0, 0.16, 0.45, 0.0)
    W, lo = 1.06, 0.50
    arch = lambda x: 1.34 + 0.24 * (1 - (abs(x) / W) ** 2.2)
    rows = 6
    h = (1.60 - lo) / rows
    for j in range(rows):
        a, b = lo + j * h + 0.003, lo + (j + 1) * h - 0.003
        m = 16
        xs = [-W + 2 * W * i / m for i in range(m + 1)]
        for s in (1, -1):
            for x0, x1 in zip(xs, xs[1:]):
                t0, t1 = min(b, arch(x0)), min(b, arch(x1))
                if max(t0, t1) <= a + 0.004:
                    continue
                face(g, P, [(x0, a, s * 0.021), (x1, a, s * 0.021), (x1, max(t1, a), s * 0.021), (x0, max(t0, a), s * 0.021)], (0, 0, s), green, 0.96 + 0.05 * (j % 2), uv=(0, 1), off=(0, j * 0.21))
        face(g, P, [(-W, b, 0.020), (W, b, 0.020), (W, b, -0.020), (-W, b, -0.020)], (0, 1, 0), DARK) if b < 1.34 else None
    top = [(-W + 2 * W * i / 24, arch(-W + 2 * W * i / 24)) for i in range(25)]
    for (x0, t0), (x1, t1) in zip(top, top[1:]):
        lath(g.mat("fal"), P, (x0, t0 + 0.006), (x1, t1 + 0.006), 0.030, -0.032, 0.032, white, 0.0, 9.0, (False, False))
    bar(g, P, -W, lo - 0.028, W, lo, -0.032, 0.032, white)
    cream = S(0.84, 0.76, 0.54)
    for s in (1, -1):                             # the line painted along its edge
        edge = [(-W + 0.06, lo + 0.055), (W - 0.06, lo + 0.055)] + [(x * 0.943, y - 0.060) for x, y in top[::-1]]
        k = len(edge)
        for i in range(k):
            a, b = edge[i], edge[(i + 1) % k]
            lath(g.mat("fal"), P if s > 0 else Plane((0, 0, 0), (-1, 0, 0)), (a[0] * s, a[1]), (b[0] * s, b[1]), 0.011, 0.0, 0.0225, paint(cream, 3, 0.1, -9), 0.0, 9.0, (False, False))
    out.append(build("udvozlo", g, 40.0))
    return out


def hydrant():
    g = Geo()
    red, cap = S(0.70, 0.12, 0.07), S(0.86, 0.68, 0.16)
    c = lambda t, k, p: worn(mul(red, 0.9 + 0.2 * fbm(p, 5, 3)), 0.10 + 0.35 * smooth(0.10, 0.0, p[1]))
    y = lambda t, k, p: worn(mul(cap, 0.9 + 0.2 * fbm(p, 5, 3)), 0.15)
    lathe(g.mat("painted_steel"), [(0.0, -0.05), (0.110, -0.05), (0.110, 0.030), (0.098, 0.036), (0.072, 0.045), (0.070, 0.070), (0.070, 0.360), (0.092, 0.366), (0.092, 0.392), (0.074, 0.398)], 24, c, close=False)
    lathe(g, [(0.074, 0.398), (0.076, 0.42), (0.066, 0.462), (0.040, 0.490), (0.018, 0.500), (0.018, 0.528), (0.0, 0.530)], 24, y, close=False)
    for i in range(8):                            # bolts round its foot and its neck
        a = TAU * (i + 0.5) / 8
        for r, h in ((0.095, 0.036), (0.083, 0.392)):
            lathe(g.mat("iron"), [(0.0, 0.012), (0.009, 0.010), (0.010, 0.0)], 6, IRON, (math.cos(a) * r, h, math.sin(a) * r), close=False)
    for s, r in ((-1, 0.036), (1, 0.036)):        # an outlet on each side, the large one in front
        M = rot((0, 0, 1), -s * math.pi / 2)
        lathe(g.mat("painted_steel"), [(r, 0.050), (r, 0.100), (r * 1.25, 0.102), (r * 1.25, 0.118), (r * 0.6, 0.124), (0.011, 0.126), (0.011, 0.142), (0.0, 0.143)], 16, lambda t, k, p: (c if k < 2 else y)(t, k, p), (0, 0.285, 0), M, close=False)
        tube(g.mat("iron"), spline([(s * 0.108, 0.262, 0.030), (s * 0.090, 0.215, 0.050), (s * 0.070, 0.235, 0.040)], 7), 0.0035, 5, IRON, caps="flat")
    lathe(g.mat("painted_steel"), [(0.048, 0.050), (0.048, 0.098), (0.060, 0.100), (0.060, 0.120), (0.028, 0.128), (0.013, 0.130), (0.013, 0.148), (0.0, 0.149)], 18, lambda t, k, p: (c if k < 2 else y)(t, k, p), (0, 0.250, 0), rot((1, 0, 0), math.pi / 2), close=False)
    return build("tuzcsap", g, 42.0)


# ------------------------------------------------------------------ the rest

def flag_holder():
    """A cast bracket with a white pole in it that leans out thirty degrees from the level; a gilded ball on its end."""
    g = Geo()
    d = np.array([0.0, 0.5, 0.866])
    P = Plane((0, 0, 0))
    frustum(g.mat("iron"), P, -0.030, -0.055, 0.030, 0.065, 0.0, 0.010, 0.004, worn(IRON, 0.2))
    for y in (-0.040, 0.050):
        lathe(g, [(0.0, 0.005), (0.006, 0.004), (0.008, 0.0)], 6, worn(IRON, 0.4), (0, y, 0.010), P.M @ np.array([[1, 0, 0], [0, 0, 1], [0, 1, 0]], float).T, close=False)
    o = np.array([0, 0.0, 0.012])
    rod(g, o - d * 0.004, o + d * 0.105, 0.021, 0.019, 12, worn(IRON, 0.2))
    white = lambda t, k, p: mul(S(0.84, 0.83, 0.79), 0.93 + 0.12 * fbm((p[0] * 9, p[1] * 2, p[2] * 2), 1.5, 2))
    rod(g.mat("fal"), o + d * 0.05, o + d * 1.165, 0.0125, 0.0105, 10, white)
    blob(g.mat("arany"), o + d * 1.185, (0.024, 0.024, 0.024), S(0.80, 0.56, 0.18), None, 12, 8, 0.0)
    return build("zaszlotarto", g, 45.0)


def bench():
    g = Geo()
    L = 1.45
    for z in (-0.075, 0.075):
        beam(g, (-L / 2, 0.375, z), (L / 2, 0.375, z), 0.14, 0.038, (0, 0, 1), 3.0 + z, LARCH, n=3, warp=0.004)
    for x in (-L / 2 + 0.22, L / 2 - 0.22):
        beam(g, (x, -0.05, 0.0), (x, 0.355, 0.0), 0.24, 0.05, (0, 0, 1), x, LARCH)
    beam(g, (-L / 2 + 0.20, 0.16, 0), (L / 2 - 0.20, 0.16, 0), 0.07, 0.032, (0, 1, 0), 8.0, LARCH)
    return build("pad", g, 45.0)


def well():
    """The well on the square: a ring of fieldstone, a crank and a bucket under a roof of cedar."""
    g = Geo()
    rnd = np.random.default_rng(17)
    R, top = 0.50, 0.62
    lathe(g.mat("ko"), [(R - 0.018, -0.30), (R - 0.018, top), (R - 0.10, top), (R - 0.12, -0.05)], 32, lambda t, k, p: mul(S(0.55, 0.53, 0.47), 0.55 + 0.2 * fbm(p, 4)), close=False)
    lathe(g.mat("black"), [(0.0, 0.04), (R - 0.10, 0.04)], 24, S(0.01, 0.012, 0.012), close=False)
    rows = 5
    for j in range(rows):
        n = 14
        h = (top + 0.18) / rows
        for i in range(n):
            a = TAU * (i + 0.5 * (j % 2) + rnd.uniform(-0.08, 0.08)) / n
            w = TAU * R / n
            d = np.array([math.cos(a), 0, math.sin(a)])
            P = Plane(d * (R - 0.02), np.cross((0, 1, 0), d))
            tone = mul(mix(S(0.60, 0.56, 0.48), S(0.46, 0.46, 0.46), rnd.random()), rnd.uniform(0.74, 1.10))
            y0 = -0.18 + j * h
            frustum(g.mat("ko"), P, -w / 2 + 0.007, y0 + 0.006, w / 2 - 0.007, y0 + h - 0.006, -0.02, rnd.uniform(0.030, 0.055), 0.030, lambda p, t=tone: mix(mul(t, 0.9 + 0.2 * fbm(p, 6, 3)), MOSS, 0.5 * smooth(0.0, 0.5, fbm(p, 2.4, 5)) * smooth(0.6, 0.0, p[1])), (0.55, 1.0))
    n = 12                                        # flat stones on its rim
    for i in range(n):
        a = TAU * (i + 0.2) / n
        d = np.array([math.cos(a), 0, math.sin(a)])
        M = np.stack([np.cross((0, 1, 0), d), (0, 1, 0), d], 1)
        tone = mul(mix(S(0.64, 0.60, 0.52), S(0.50, 0.50, 0.49), rnd.random()), rnd.uniform(0.85, 1.1))
        box(g.mat("ko"), d * (R - 0.035) + (0, top + 0.022, 0), (TAU * R / n - 0.012, rnd.uniform(0.050, 0.062), 0.185), 0.014, M, lambda l, p, t=tone: mul(t, 0.9 + 0.2 * fbm(p, 5, 3)))
    old = lambda p: mul(LARCH, 0.80 + 0.25 * fbm((p[0] * 9, p[1] * 1.5, p[2] * 9), 1.8, 3))
    for s in (-1, 1):
        stick(g.mat("beam"), (s * 0.575, -0.3, 0), (s * 0.575, 1.76, 0), 0.10, 0.10, (1, 0, 0), old, 0.008, 0.35)
        for z in (-1, 1):
            stick(g, (s * 0.575, 1.38, z * 0.05), (s * 0.575, 1.62, z * 0.32), 0.055, 0.05, (1, 0, 0), old, 0.004)
        stick(g, (s * 0.575, 1.68, -0.44), (s * 0.575, 1.68, 0.44), 0.06, 0.075, (1, 0, 0), old, 0.004)
        for z in (-1, 1):
            stick(g, (s * 0.575, 1.70, z * 0.44), (s * 0.575, 2.07, 0.0), 0.05, 0.07, (1, 0, 0), old, 0.004)
    W = 1.52
    for z in (1, -1):
        d = np.array([0, 0.46, -0.56 * z])
        P = Slope((-W / 2 * z, 1.655, 0.56 * z), (z, 0, 0), d, W, float(np.linalg.norm(d)), 0.012)
        shakes(g, P, rect(0, -0.02, W, P.L), (), cedar(4 + z, 0.5, -9), 0.120, (0.07, 0.15), 3 + z, "beam", 0.022)
        face(g.mat("beam"), P, [(0, 0, -0.012), (W, 0, -0.012), (W, P.L, -0.012), (0, P.L, -0.012)], (0, 0, -1), mul(LARCH, 0.55))
        stick(g, P(0, P.L - 0.055, 0.032), P(W, P.L - 0.055, 0.032), 0.12, 0.022, P.y, cedar(9, 0.4, -9), 0.003, 0.4)
    # the crank
    rod(g.mat("beam"), (-0.66, 1.16, 0), (0.66, 1.16, 0), 0.062, None, 14, lambda t, k, p: mul(LARCH, 0.8))
    tube(g.mat("canvas"), [(-0.14 + i * 0.0024, 1.16 + 0.070 * math.cos(i * 0.6), 0.070 * math.sin(i * 0.6)) for i in range(110)], 0.0075, 5, S(0.62, 0.53, 0.38), caps="flat")
    tube(g, [(0.05, 1.15, 0.070), (0.05, 0.955, 0.075)], 0.0075, 5, S(0.62, 0.53, 0.38), caps="flat")
    rod(g.mat("iron"), (0.64, 1.16, 0), (0.77, 1.16, 0), 0.014, None, 10, IRON)
    tube(g, [(0.765, 1.16, 0), (0.765, 0.93, 0.10)], 0.013, 8, IRON, caps="flat")
    rod(g.mat("wood"), (0.77, 0.93, 0.10), (0.90, 0.93, 0.10), 0.017, None, 10, S(0.52, 0.40, 0.27))
    # a wooden bucket on the rim
    c = (0.05, 0.672, 0.055)
    lathe(g.mat("beam"), [(0.0, 0.0), (0.085, 0.0), (0.090, 0.006), (0.108, 0.205), (0.100, 0.205), (0.086, 0.02), (0.0, 0.02)], 22, lambda t, k, p: mul(S(0.50, 0.38, 0.25), 0.82 + 0.20 * (int(t / TAU * 11 + 0.01) % 2)), c, close=False)
    for y, r in ((0.045, 0.0945), (0.165, 0.1055)):
        lathe(g.mat("iron"), [(r, y - 0.010), (r + 0.003, y - 0.010), (r + 0.004, y + 0.010), (r + 0.001, y + 0.010)], 22, IRON, c, close=False)
    tube(g.mat("iron"), [(c[0] + math.cos(t) * 0.107, c[1] + 0.195 + math.sin(t) * 0.090, c[2]) for t in np.linspace(0, math.pi, 14)], 0.0042, 6, IRON, caps="flat")
    return build("kut", g, 42.0)


def milk_can():
    g = Geo()
    lathe(g.mat("alu"), [(0.0, 0.002), (0.108, 0.0), (0.115, 0.006), (0.115, 0.30), (0.108, 0.33), (0.066, 0.385), (0.062, 0.42), (0.070, 0.455), (0.074, 0.462), (0.070, 0.468), (0.0, 0.47)], 28, lambda t, k, p: mul(S(0.66, 0.67, 0.66), 0.85 + 0.2 * fbm(p, 9)), close=False)
    lathe(g, [(0.0, 0.50), (0.052, 0.498), (0.078, 0.486), (0.082, 0.470), (0.078, 0.462), (0.0, 0.462)], 28, mul(S(0.66, 0.67, 0.66), 0.95), close=False)
    for s in (-1, 1):
        tube(g, spline([(s * 0.070, 0.44, 0), (s * 0.128, 0.445, 0), (s * 0.140, 0.38, 0), (s * 0.112, 0.31, 0)], 14), 0.007, 8, S(0.56, 0.57, 0.56), caps="flat")
    return build("tejeskanna", g, 50.0)


def utca():
    return [bench()] + fences() + [well(), milk_can(), muskatli()] + mail() + signs() + markers() + [hydrant(), flag_holder()]


def muskatli():
    g = Geo()
    L = 0.60
    c = lambda q, x, p: worn(mul(S(0.36, 0.46, 0.33), 0.9 + 0.2 * fbm(p, 9)), 0.35)
    for z in (-0.070, 0.070):
        board(g.mat("fal"), (-L / 2, 0.065, z), (L / 2, 0.065, z), 0.125, 0.014, (0, 1, 0), c, 0.002)
    for x in (-L / 2 + 0.007, L / 2 - 0.007):
        board(g.mat("fal"), (x, 0.065, -0.065), (x, 0.065, 0.065), 0.125, 0.014, (0, 1, 0), c, 0.002)
    s0 = len(g.f)
    g.mat("fold").face([g.vert((x, 0.112, z), S(0.26, 0.20, 0.15)) for x, z in rect(-L / 2, -0.065, L / 2, 0.065)], [(x, z) for x, z in rect(-L / 2, -0.065, L / 2, 0.065)])
    g.turn(s0, (0, 1, 0))
    s0 = len(g.f)
    g.mat("fal").face([g.vert((x, 0.004, z), mul(S(0.36, 0.46, 0.33), 0.7)) for x, z in rect(-L / 2, -0.070, L / 2, 0.070)], [(x, z) for x, z in rect(-L / 2, -0.070, L / 2, 0.070)])
    g.turn(s0, (0, -1, 0))
    for i, (x, red) in enumerate(((-0.195, S(0.78, 0.06, 0.05)), (0.0, S(0.86, 0.30, 0.38)), (0.195, S(0.80, 0.08, 0.06)))):
        geranium(g, (x, 0.112, 0.004), 0.118, 0.150, 20, 4, 21 + i, red, 0.15, 1.05, 0.075)
    return build("muskatli", g, 60.0)
