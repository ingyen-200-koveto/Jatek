"""The pickers' rubber boots, used twice: characters.py puts them on the legs, wear.py stands them on
the boot rack in the shed.

boot(tier, side) gives a Geo in the game's axes (y up, toe towards +z), the ankle's middle over the
origin, the ground at y = 0. side +1 is the character's left foot (towards +x), -1 the right one.

  0  the plain old pair: a glued patch on the toe, heel worn down
  1  green wellingtons with a buckled strap and a ribbed toe cap
  2  tall yellow ones with studded soles, pull-on loops and a reflecting band
  3  hunting boots: a rubber foot, a tall laced leather shaft with a woollen cuff, a deep chain tread
"""
import math

import numpy as np

from shapes import TAU, Geo, S, box, fbm, mix, mul, smooth, spline, tube, turned, unit

NR = 28                                  # points round a section
CY, CZ = 0.165, 0.105                    # the sections of the ankle fan out from here (y, z)
HEEL, TOE = -0.083, 0.172                # the foot's ends
SOLE_H = 0.020
TOP = {0: 0.235, 1: 0.255, 2: 0.300, 3: 0.292}

SHAPE = {
    # colours: rubber, sole, accent
    0: (S(0.30, 0.235, 0.155), S(0.13, 0.115, 0.10), S(0.55, 0.17, 0.10)),
    1: (S(0.115, 0.27, 0.125), S(0.10, 0.105, 0.09), S(0.62, 0.47, 0.20)),
    2: (S(0.90, 0.63, 0.055), S(0.085, 0.085, 0.09), S(0.80, 0.82, 0.80)),
    3: (S(0.415, 0.250, 0.125), S(0.33, 0.205, 0.095), S(0.150, 0.082, 0.048)),
}
MUD = S(0.31, 0.23, 0.145)


def half_width(z):
    """Half the foot's width seen from above, z from the heel to the toe."""
    k = (z - HEEL) / (TOE - HEEL)
    w = float(np.interp(k, [0.0, 0.05, 0.12, 0.22, 0.40, 0.62, 0.74, 0.84, 0.92, 0.97, 1.0],
                        [0.0, 0.030, 0.047, 0.058, 0.060, 0.0715, 0.0735, 0.066, 0.049, 0.029, 0.0]))
    return w


def bend(z):
    """The foot turns out a little and its inner side is straighter."""
    k = (z - HEEL) / (TOE - HEEL)
    return -0.006 * math.sin(math.pi * k) + 0.010 * smooth(0.55, 1.0, k)


def outline(n=72, grow=0.0):
    """The sole's edge seen from above, as (x, z), for the left foot (x positive outside)."""
    pts = []
    for i in range(n):
        t = TAU * i / n
        zc, zl = (HEEL + TOE) / 2, (TOE - HEEL) / 2
        z = zc + zl * math.sin(t)
        w = half_width(z) if abs(math.sin(t)) < 0.9995 else 0.0
        pts.append((math.copysign(w, math.cos(t)) + bend(z), z))
    P = np.array(pts)
    for _ in range(3):                     # soften the corners at toe and heel
        P = 0.5 * P + 0.25 * (np.roll(P, 1, 0) + np.roll(P, -1, 0))
    if grow:
        d = np.roll(P, -1, 0) - np.roll(P, 1, 0)
        nrm = np.stack([d[:, 1], -d[:, 0]], 1)
        nrm /= np.linalg.norm(nrm, axis=1, keepdims=True)
        if np.sum(nrm * (P - P.mean(0))) < 0:
            nrm = -nrm
        P = P + nrm * grow
    return P


# the line down the front, from the shaft over the instep to the tip of the toe (z, y)
_FRONT = spline([(0.0735, 0.180, 0), (0.0735, 0.165, 0), (0.0775, 0.146, 0), (0.0890, 0.127, 0), (0.1070, 0.110, 0), (0.1290, 0.094, 0), (0.1480, 0.075, 0),
                 (0.1625, 0.053, 0), (0.1700, 0.034, 0), (0.1712, 0.022, 0)], 160)[:, :2]


def front_reach(f):
    """From the point the ankle's sections fan out of to the front line, in the direction f."""
    a = np.arctan2(CY - _FRONT[:, 1], CZ - _FRONT[:, 0])
    i = np.argsort(a)
    return float(np.interp(f, a[i], np.hypot(CY - _FRONT[:, 1], CZ - _FRONT[:, 0])[i]))


def section(k, tier):
    """One ring of the boot's skin. k: 0 the top of the shaft, 1 where the ankle starts to bend,
    2 where the foot starts, 3 the tip of the toe. Returns the middle, the up/out vector towards the
    front or top, its two half lengths, the half width and the squareness underneath."""
    top = TOP[tier]
    if k <= 1.0:
        y = top + (CY - top) * k
        h = (y - CY) / max(1e-6, top - CY)
        r = 0.0735 + 0.0060 * smooth(0.0, 1.0, h) + (0.0012 * math.sin(h * 7.0) if tier == 0 else 0.0)
        z0 = -0.0012 - 0.002 * h
        return np.array([0, y, z0]), np.array([0, 0, 1.0]), r * 1.02, r * 1.02, r, 2.0
    if k <= 2.0:
        f = (k - 1.0) * math.pi / 2
        d = np.array([0, -math.sin(f), -math.cos(f)])
        # towards the instep, and out to the heel or the ground
        a_in = front_reach(max(0.0, min(f, math.pi / 2)))
        back = (CZ - HEEL + 0.004) / max(1e-6, math.cos(f))
        down = (CY - SOLE_H * 0.45) / max(1e-6, math.sin(f))
        q = 9.0
        a_out = (back ** -q + down ** -q) ** (-1 / q)
        shaft = CZ + 0.0012 + 0.0735 * 1.02
        a_out = a_out + (shaft - a_out) * smooth(0.30, 0.0, f)
        mid = (a_in + a_out) / 2
        w = float(np.interp(k, [1.0, 1.25, 1.5, 1.75, 2.0], [0.0735, 0.0700, 0.0660, 0.0660, 0.0705]))
        return np.array([0, CY, CZ]) + d * mid, -d, a_out - mid, a_out - mid, w, 2.0 + 0.9 * smooth(1.3, 2.0, k)
    s = k - 2.0
    z = CZ + (TOE - CZ - 0.001) * math.sin(s * math.pi / 2)
    ht = max(float(np.interp(z, _FRONT[40:, 0], _FRONT[40:, 1])), SOLE_H * 0.45 + 0.014)
    lo = SOLE_H * 0.45
    w = max(0.004, min(0.0735, half_width(z) * 0.99))
    return np.array([0, (ht + lo) / 2, z]), np.array([0, 1.0, 0]), (ht - lo) / 2, (ht - lo) / 2, w, 2.9 + 0.4 * s


def skin_point(k, j, tier, off=0.0):
    """A point on the skin: ring k, j 0..1 round it (0 the front or top, 0.25 the outside, 0.5 the
    back or underneath)."""
    c, up, a, b, w, sq = section(k, tier)
    t = TAU * j
    co, si = math.cos(t), math.sin(t)
    n = 2.0 if co > 0 else sq
    m = (abs(co) ** n + abs(si) ** n) ** (-1.0 / n)
    v = c + up * (co * m * (a if co > 0 else b)) + np.array([1.0, 0, 0]) * (si * m * w)
    v[0] += bend(v[2]) * smooth(1.2, 2.0, k)
    if off:
        e = 1e-3
        d1 = skin_point(min(3.0, k + e), j, tier) - skin_point(max(0.0, k - e), j, tier)
        d2 = skin_point(k, j + e, tier) - skin_point(k, j - e, tier)
        nn = unit(np.cross(d1, d2))
        if nn @ (v - c) < 0:
            nn = -nn
        v = v + nn * off
    return v


def _hunting(g, gum, rub, dirt):
    """The hunting boot's own parts: the rubber foot drawn over the leather, laces, tongue, cuff, seams."""
    THREAD = S(0.80, 0.68, 0.45)

    def line(z):
        """How high the rubber comes up: over the instep in front, above the heel behind."""
        return 0.072 + 0.030 * smooth(0.010, 0.100, z) + 0.008 * smooth(-0.045, -0.080, z)
    ks = np.linspace(1.0, 2.4, 141)
    start = []
    for j in range(NR + 1):
        q = (j % NR) / NR
        k0 = 2.4
        for k in ks:
            v = skin_point(k, q, 3)
            if v[1] <= line(v[2]):
                k0 = k
                break
        start.append(k0)

    def edge(q):
        x = (q % 1.0) * NR
        i = int(x)
        return start[i] + (start[i + 1] - start[i]) * (x - i)

    def foot(t, q, off=0.0030):
        k0 = edge(q)
        return skin_point(k0 + (2.985 - k0) * t, q, 3, off)

    def shade(p, k=1.0):
        c = mul(rub, k * (1.0 + 0.10 * fbm(p, 20, 5)))
        m = smooth(0.060, 0.0, p[1] + 0.05 * fbm(p, 22, 9)) * 0.62 * dirt
        return mix(mix(c, S(0.30, 0.24, 0.18), 0.20 * smooth(0.2, 0.7, fbm(p, 26, 3))), MUD, m)
    g.mat("rubber")
    T = [0.0, 0.02, 0.07, 0.15, 0.25, 0.36, 0.48, 0.60, 0.72, 0.83, 0.91, 0.965, 1.0]
    rows = []
    n = 40
    for t in T:
        row = []
        for j in range(n):
            q = j / n
            p = foot(t, q, -0.0006 if t == 0.0 else 0.0030)
            row.append(g.vert(p, shade(p, 0.7 if t == 0.0 else 1.0)))
        rows.append(row)
    for i in range(len(rows) - 1):
        for j in range(n):
            jj = (j + 1) % n
            u = [(T[i] * 0.2, j / n * 0.45), (T[i] * 0.2, (j + 1) / n * 0.45), (T[i + 1] * 0.2, (j + 1) / n * 0.45), (T[i + 1] * 0.2, j / n * 0.45)]
            g.face((rows[i][j], rows[i][jj], rows[i + 1][jj], rows[i + 1][j]), u)
    tip = g.vert(np.mean([g.v[i] for i in rows[-1]], axis=0) + np.array([0, 0, 0.0002]), shade((0, 0.03, TOE)))
    for j in range(n):
        g.face((rows[-1][j], rows[-1][(j + 1) % n], tip), [(0, 0), (0.01, 0), (0.005, 0.01)])
    # its rolled edge, two rows of stitches under it, ribs over the toe and round the heel
    tube(g, [foot(0.012, j / 40, 0.0030) for j in range(40)], 0.0022, 6, lambda i, j, p: shade(p, 0.85), closed=True)
    g.mat("canvas")
    for d in (0.0055, 0.0098):
        ring = [foot(d / 0.13, j / 88, 0.0036) for j in range(88)]
        for j in range(0, 88, 2):
            tube(g, [ring[j], ring[j + 1]], 0.0009, 3, THREAD, caps="flat")
    g.mat("rubber")
    for m in range(3):
        tube(g, [foot(0.60 + 0.070 * m + 0.05 * abs(math.sin(TAU * q)) ** 2, q, 0.0030) for q in np.linspace(-0.17, 0.17, 9)], 0.0014, 4, lambda i, j, p: shade(p, 0.9), caps="flat")
    for m in range(3):
        tube(g, [skin_point(1.36 + 0.055 * m, q, 3, 0.0030) for q in np.linspace(0.36, 0.64, 9)], 0.0015, 4, lambda i, j, p: shade(p, 0.9), caps="flat")
    # the tongue, the two facings with their eyelets, the laces crossing over
    g.mat("leather")
    K = [0.10, 0.27, 0.44, 0.61, 0.78, 0.95, 1.14, 1.34, 1.54]
    TON = S(0.36, 0.20, 0.09)
    rib = [skin_point(k, 0.0, 3, 0.0010) for k in np.linspace(-0.0, 1.66, 16)]
    rib = [rib[0] + np.array([0, 0.016, 0.006]), rib[0] + np.array([0, 0.008, 0.003])] + rib
    tube(g, rib, 0.0165, 10, lambda i, j, p: mul(TON, 1.0 + 0.10 * fbm(p, 24, 2)), ry=0.0022, up=lambda i, r=rib: np.array([0, 0.25, 1.0]), square=0.55, caps="round")
    wide = lambda k: 0.050 + 0.018 * smooth(1.6, 0.6, k)

    def facing(k, sx, d, off):
        return skin_point(k, sx * (wide(k) + d), 3, off)
    for sx in (-1, 1):
        strip = [facing(k, sx, 0.030, 0.0017) for k in np.linspace(0.02, 1.62, 16)]
        tube(g, strip, 0.0115, 8, lambda i, j, p: mul(S(0.36, 0.21, 0.10), 1.0 + 0.10 * fbm(p, 24, 6)), ry=0.0016,
             up=lambda i, sx=sx, P=strip: unit(P[i] - np.array([0, P[i][1], P[i][2] - 0.062])), square=0.75, caps="round")
        g.mat("canvas")
        for d in (0.0, 0.060):                    # its seams
            sm = [facing(k, sx, d + 0.002 if d == 0.0 else d - 0.003, 0.0037) for k in np.linspace(0.05, 1.58, 40)]
            for j in range(0, 39, 2):
                tube(g, [sm[j], sm[j + 1]], 0.0008, 3, THREAD, caps="flat")
        g.mat("steel")
        for k in K:
            p, o = facing(k, sx, 0.026, 0.0026), facing(k, sx, 0.026, 0.0050)
            turned(g, p, o, [(0, 0.0040), (0.7, 0.0038), (1.0, 0.0026), (0.6, 0.0)], 8, S(0.62, 0.48, 0.24))
        g.mat("leather")
    g.mat("canvas")
    LACE = S(0.74, 0.60, 0.36)
    for i in range(len(K) - 1):
        for sx in (-1, 1):
            a, b = facing(K[i], sx, 0.024, 0.0050), facing(K[i + 1], -sx, 0.024, 0.0050)
            m = skin_point((K[i] + K[i + 1]) / 2, 0.0, 3, 0.0080 + 0.0012 * sx)
            tube(g, spline([a, (a + m) / 2 + np.array([0, 0, 0.0012]), m, (m + b) / 2 + np.array([0, 0, 0.0012]), b], 8), 0.0016, 4, LACE, caps="flat")
    tube(g, spline([facing(K[-1], -1, 0.024, 0.0050), skin_point(K[-1], 0.0, 3, 0.0085), facing(K[-1], 1, 0.024, 0.0050)], 6), 0.0016, 4, LACE, caps="flat")
    knot = skin_point(0.085, 0.0, 3, 0.0105)
    for sx in (-1, 1):
        tube(g, spline([facing(K[0], sx, 0.024, 0.0050), (facing(K[0], sx, 0.024, 0.0070) + knot) / 2, knot], 5), 0.0016, 4, LACE, caps="flat")
        loop = [knot, knot + np.array([sx * 0.014, 0.004, 0.004]), knot + np.array([sx * 0.031, -0.004, 0.005]), knot + np.array([sx * 0.035, -0.017, 0.004]),
                knot + np.array([sx * 0.021, -0.015, 0.005]), knot + np.array([sx * 0.004, -0.002, 0.003])]
        tube(g, spline(loop, 14), 0.0015, 4, LACE, caps="flat")
        tube(g, spline([knot, knot + np.array([sx * 0.008, -0.010, 0.006]), knot + np.array([sx * 0.013, -0.032, 0.005]), knot + np.array([sx * 0.011, -0.052, 0.002])], 7), 0.0015, 4, LACE, caps="flat")
    turned(g, knot + np.array([-0.0050, 0, 0.001]), knot + np.array([0.0050, 0, 0.001]), [(0, 0.0022), (0.3, 0.0040), (0.7, 0.0040), (1, 0.0022)], 8, LACE)
    # the woollen cuff that looks out at the top, tuft by tuft
    WOOL = S(0.86, 0.80, 0.68)
    for r, (up, off, thick) in enumerate(((0.0035, 0.0000, 0.0068), (-0.0045, 0.0034, 0.0058))):
        ring = []
        for j in range(36):
            q = j / 36
            if min(q, 1 - q) < 0.052:              # (open in front, where the tongue is)
                q = 0.052 if q < 0.5 else 1 - 0.052
            ring.append(skin_point(0.0, q, 3, off) + np.array([0, up + 0.0016 * math.sin(j * 2.4 + r), 0]))
        g.mat("canvas")
        tube(g, ring[3:-2], [thick * (1.0 + 0.16 * math.sin(j * 2.9 + r * 1.7) + 0.10 * math.sin(j * 5.3)) for j in range(3, 34)], 7,
             lambda i, j, p: mul(WOOL, 0.86 + 0.30 * fbm(p, 60, 4)), caps="round")
    # a loop at the back to pull them on by, and the strip that covers the seam there
    g.mat("leather")
    back = [skin_point(k, 0.5, 3, 0.0016) for k in np.linspace(0.05, 1.30, 12)]
    tube(g, back, 0.0085, 8, lambda i, j, p: mul(S(0.36, 0.21, 0.10), 1.0 + 0.08 * fbm(p, 24, 6)), ry=0.0015, up=(0, 0, 1), square=0.75, caps="round")
    b0 = skin_point(0.14, 0.5, 3, 0.0040)
    pull = spline([b0, b0 + np.array([0, 0.022, -0.004]), b0 + np.array([0, 0.042, -0.006]), b0 + np.array([0, 0.050, 0.001]), b0 + np.array([0, 0.040, 0.007]), b0 + np.array([0, 0.018, 0.008])], 22)
    tube(g, pull, 0.0070, 8, S(0.36, 0.20, 0.09), ry=0.0013, up=lambda i, L=pull: unit(np.cross(L[min(i + 1, 21)] - L[max(i - 1, 0)], (1, 0, 0))), square=0.75, caps="flat")
    g.mat("rubber")


def boot(tier, side=1, rings=1.0, plain=False, dirt=1.0):
    """plain: one white rubber the game tints (the boots everyone can pick in the wardrobe)."""
    g = Geo().mat("leather" if tier == 3 else "rubber")
    rub, sole, acc = SHAPE[tier]
    if plain:
        rub = (1.0, 1.0, 1.0)
    top = TOP[tier]

    def shade(p, k):
        c = mul(rub, 1.0 + 0.09 * fbm(p, 17, 1 + tier))
        if not plain:
            # rubbed pale at the ankle's folds and the toe, muddy low down
            c = mix(c, mix(rub, S(0.62, 0.60, 0.50), 0.5), 0.40 * smooth(0.15, 0.7, fbm(p, 24, 4 + tier)) * smooth(0.0, 0.05, abs(p[1] - 0.05)))
            m = smooth(0.085, 0.0, p[1] + 0.05 * fbm(p, 22, 7 + tier)) * (0.9 if tier == 0 else 0.62) * dirt
            c = mix(c, MUD, m)
        else:
            c = mul(c, 1.0 - 0.14 * smooth(0.05, 0.0, p[1]))
        return c
    # --- the skin, from the rim down to the tip of the toe
    ks = [0.0, 0.03, 0.10]
    ks += list(np.linspace(0.16, 1.0, max(3, int((3 + tier * 2) * rings)))) + list(np.linspace(1.0, 2.0, int(12 * rings) + 1))[1:]
    ks += list(2.0 + np.array([0.12, 0.26, 0.40, 0.54, 0.67, 0.78, 0.87, 0.94, 0.985]))
    rows, L = [], [0.0]
    last = None
    for k in ks:
        off = 0.0
        # folds where the ankle bends, the rolled rim, the edge of the toe cap
        row = []
        for j in range(NR):
            q = j / NR
            fr = math.cos(TAU * q)
            o = 0.0
            if 1.0 < k < 2.0:
                o += (0.0022 if tier < 2 else 0.0016 if tier == 2 else 0.0026) * math.sin((k - 1.0) * 15.0 + 0.8 * math.sin(TAU * q)) * smooth(-0.3, 0.7, fr) * math.sin(math.pi * (k - 1))
            if k < 0.05:
                o += 0.0030
            row.append(g.vert(skin_point(k, q, tier, o), (1, 1, 1)))
        rows.append(row)
        m = np.mean([g.v[i] for i in row], axis=0)
        if last is not None:
            L.append(L[-1] + float(np.linalg.norm(m - last)))
        last = m
    for i, row in enumerate(rows):
        for j in row:
            g.c[j] = tuple(shade(g.v[j], ks[i]))[:3] + (1.0,)
    for i in range(len(rows) - 1):
        for j in range(NR):
            jj = (j + 1) % NR
            u = [(L[i], j / NR * 0.45), (L[i], (j + 1) / NR * 0.45), (L[i + 1], (j + 1) / NR * 0.45), (L[i + 1], j / NR * 0.45)]
            g.face((rows[i][j], rows[i][jj], rows[i + 1][jj], rows[i + 1][j]), u)
    tip = g.vert(np.mean([g.v[i] for i in rows[-1]], axis=0) + np.array([0, 0, 0.0008]), shade((0, 0.03, TOE), 3))
    for j in range(NR):
        g.face((rows[-1][j], rows[-1][(j + 1) % NR], tip), [(0, 0), (0.01, 0), (0.005, 0.01)])
    # --- the rim turns in; the lining goes dark down the shaft
    lin = S(0.42, 0.38, 0.30) if not plain else (0.34, 0.33, 0.31)
    prev = rows[0]
    for kk, off, f in ((0.0, -0.0045, 1.0), (0.30, -0.0075, 0.45), (0.95, -0.0090, 0.14)):
        ring = []
        for j in range(NR):
            c = mul(rub if kk == 0.0 else lin, f)
            ring.append(g.vert(skin_point(kk, j / NR, tier, off), c))
        for j in range(NR):
            jj = (j + 1) % NR
            g.face((prev[jj], prev[j], ring[j], ring[jj]), [((j + 1) / NR * 0.45, 0), (j / NR * 0.45, 0), (j / NR * 0.45, 0.01), ((j + 1) / NR * 0.45, 0.01)])
        prev = ring
    g.face(prev[::-1], [(0, 0)] * NR)

    def along(k0, k1, j0, j1, n, off):
        return [skin_point(k0 + (k1 - k0) * i / n, j0 + (j1 - j0) * i / n, tier, off) for i in range(n + 1)]
    # --- the rolled rim, the seam at the back, the edges of toe cap and heel cap
    tube(g, [skin_point(0.045, j / NR, tier, 0.0012) for j in range(NR)], 0.0034, 6, lambda i, j, p: shade(p, 0), closed=True)
    tube(g, along(0.06, 1.62, 0.5, 0.5, 14, 0.0004), 0.0021, 5, lambda i, j, p: mul(shade(p, 0), 0.93), caps="flat")
    cap = [skin_point(2.13 + 0.10 * abs(math.sin(TAU * q)) ** 2, q, tier, 0.0002) for q in np.linspace(-0.36, 0.36, 19)]
    tube(g, cap, 0.0024, 5, lambda i, j, p: mul(shade(p, 0), 0.94), caps="flat")
    if tier == 1:                         # ribs across the toe cap
        for n in range(3):
            tube(g, [skin_point(2.27 + 0.12 * n + 0.09 * abs(math.sin(TAU * q)) ** 2, q, tier, 0.0) for q in np.linspace(-0.17, 0.17, 11)], 0.0017, 5,
                 lambda i, j, p: mul(shade(p, 0), 0.95), caps="flat")
    # --- the sole: a welt round the edge, lugs under it, a heel block
    g.mat("rubber")
    W0 = outline(76, 0.0062 if tier == 3 else 0.0045)
    W1 = outline(76, 0.0012)
    n = len(W0)
    lug = 1 if tier < 2 else 1

    def srow(P, y, c, notch=0.0):
        out = []
        for i in range(n):
            x, z = P[i]
            q = 1.0
            if notch:
                q = 1.0 - notch * (0.5 + 0.5 * math.copysign(1, math.sin(TAU * i / n * 19))) / max(0.03, math.hypot(x - bend(z), z - 0.045))
            cx = bend(z)
            p = (cx + (x - cx) * q, y, 0.045 + (z - 0.045) * q)
            cc = mix(c, MUD, (0.0 if plain else 0.55 * dirt) * smooth(0.3, -0.5, fbm(p, 30, 5)))
            out.append(g.vert(p, cc))
        return out
    lift = lambda z: 0.0
    sr = [srow(W1, SOLE_H + 0.006, sole), srow(W0, SOLE_H + 0.0035, sole), srow(W0, SOLE_H - 0.004, sole), srow(W1, SOLE_H - 0.006, mul(sole, 0.8)),
          srow(W1, SOLE_H - 0.007, mul(sole, 0.75), 0.0035), srow(W1, 0.002, mul(sole, 0.75), 0.0035), srow(outline(76, -0.002), 0.0, mul(sole, 0.6), 0.003)]
    top_ = [g.vert((x, SOLE_H + 0.0075, z), mul(sole, 0.45)) for x, z in outline(76, -0.016)]
    for i in range(n):
        ii = (i + 1) % n
        g.face((top_[i], top_[ii], sr[0][ii], sr[0][i]), [(i * 0.006, 0), (i * 0.006 + 0.006, 0), (i * 0.006 + 0.006, 0.01), (i * 0.006, 0.01)])
    # the arch: in front of the heel block the sole is hollow
    for r in sr[4:]:
        for i in r:
            x, y, z = g.v[i]
            a = smooth(-0.022, -0.012, z) * smooth(0.050, 0.030, z)
            g.v[i] = (x, y + a * 0.0075, z)
    acc_len = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(np.vstack([W0, W0[:1]]), axis=0), axis=1))])
    for a in range(len(sr) - 1):
        for i in range(n):
            ii = (i + 1) % n
            g.face((sr[a][i], sr[a][ii], sr[a + 1][ii], sr[a + 1][i]), [(acc_len[i], a * 0.006), (acc_len[i + 1], a * 0.006), (acc_len[i + 1], a * 0.006 + 0.006), (acc_len[i], a * 0.006 + 0.006)])
    g.face(sr[-1][::-1], [(x, z) for x, z in W1][::-1])
    # --- what sets the pairs apart
    if tier == 0 and not plain:           # a bicycle patch glued on the outside of the toe
        g.mat("rubber")
        c0, r0 = (2.02, 0.17), 0.021
        ring = []
        cen = g.vert(skin_point(c0[0], c0[1], tier, 0.0026), S(0.40, 0.115, 0.07))
        for q in range(18):
            a = TAU * q / 18
            ring.append((g.vert(skin_point(c0[0] + math.cos(a) * r0 * 6.5, c0[1] + math.sin(a) * r0 * 2.6, tier, 0.0024), S(0.36, 0.105, 0.065)),
                         g.vert(skin_point(c0[0] + math.cos(a) * r0 * 8.0, c0[1] + math.sin(a) * r0 * 3.2, tier, 0.0004), S(0.24, 0.10, 0.07))))
        for q in range(18):
            a, b = ring[q], ring[(q + 1) % 18]
            g.face((cen, a[0], b[0]), [(0, 0), (0.02, 0), (0.02, 0.01)])
            g.face((a[0], a[1], b[1], b[0]), [(0.02, 0), (0.03, 0), (0.03, 0.01), (0.02, 0.01)])
    if tier == 1:                         # the strap under the rim with its buckle on the outside
        kk = 0.20
        g.mat("leather")
        ring = [skin_point(kk, q, tier, 0.0016) for q in np.linspace(0, 1, 40, endpoint=False)]
        tube(g, ring, 0.0016, 8, S(0.27, 0.16, 0.08), closed=True, ry=0.0075, up=(0, 1, 0), square=0.75)
        tail = [skin_point(kk + 0.02 * i, 0.27 + 0.022 * i, tier, 0.0050 - 0.0004 * i) for i in range(5)]
        tube(g, tail, 0.0013, 8, S(0.30, 0.18, 0.09), ry=0.0066, up=(0, 1, 0), square=0.75)
        g.mat("steel")
        c = skin_point(kk, 0.25, tier, 0.0058)
        ax = unit(skin_point(kk, 0.27, tier, 0.0058) - skin_point(kk, 0.23, tier, 0.0058))
        fr = [c + ax * (0.0105 * math.copysign(abs(math.cos(a)) ** 0.4, math.cos(a))) + np.array([0, 1, 0]) * (0.0115 * math.copysign(abs(math.sin(a)) ** 0.4, math.sin(a)))
              for a in np.linspace(0, TAU, 20, endpoint=False)]
        tube(g, fr, 0.0015, 6, S(0.70, 0.62, 0.42), closed=True)
        tube(g, [c + np.array([0, 0.011, 0]) * 0, c + ax * 0.0115], 0.0011, 5, S(0.70, 0.62, 0.42))
        g.mat("rubber")
    if tier == 2:
        # the reflecting band
        g.mat("reflective")
        kb = (0.34, 0.50)
        a = [[g.vert(skin_point(kk, q / 40, tier, 0.0010), acc) for q in range(40)] for kk in kb]
        for q in range(40):
            qq = (q + 1) % 40
            g.face((a[0][q], a[0][qq], a[1][qq], a[1][q]), [(q * 0.0115, 0), (q * 0.0115 + 0.0115, 0), (q * 0.0115 + 0.0115, 0.02), (q * 0.0115, 0.02)])
        g.mat("rubber")
        for q in (0.25, 0.75):            # webbing loops to pull them on by: up the outside, over, down the inside
            o0, i0 = skin_point(0.16, q, tier, 0.0014), skin_point(0.16, q, tier, -0.0060)
            o1, i1 = skin_point(0.0, q, tier, 0.0052), skin_point(0.0, q, tier, -0.0080)
            up = np.array([0, 1.0, 0])
            loop = spline([o0, (o0 + o1) / 2, o1 + up * 0.004, o1 + up * 0.024, (o1 + i1) / 2 + up * 0.034, i1 + up * 0.024, i1 + up * 0.002, i0], 30)
            tube(g, loop, 0.0092, 8, mul(sole, 1.5), ry=0.0011, up=lambda i, L=loop: unit(np.cross(L[min(i + 1, 29)] - L[max(i - 1, 0)], (0, 0, 1))), square=0.8, caps="flat")
        # steel studs all round the edge of the sole and under the heel
        g.mat("steel")
        P = outline(26, -0.007)
        for x, z in P:
            turned(g, (x, 0.004, z), (x, -0.0075, z), [(0, 0.0046), (0.35, 0.0044), (0.45, 0.0024), (1, 0.0009)], 7, S(0.66, 0.66, 0.68))
        g.mat("rubber")
    if tier == 3:
        _hunting(g, sole, acc, dirt)
    if side < 0:
        g.v = [(-x, y, z) for x, y, z in g.v]
        g.f = [f[::-1] for f in g.f]
        g.uv = [u[::-1] if u is not None else None for u in g.uv]
    if tier == 2:                          # the studs stand on the ground, not in it
        g.v = [(x, y + 0.0075, z) for x, y, z in g.v]
    return g


# --- a pair of good shoes ---------------------------------------------------------------------------------

def shoe(side=1, col=S(0.055, 0.045, 0.042), sole=S(0.16, 0.10, 0.065)):
    """A polished lace-up on the same last as the boots: cut low under the ankle, a toe cap with a row of
    punched holes, a thin leather sole and a heel."""
    g = Geo().mat("leather")
    SLIM = -0.0042

    def opening(q):
        """Where the shoe's edge runs round the ankle: high at the back, low at the sides, open in front."""
        c = math.cos(TAU * q)
        return 1.16 + 0.16 * smooth(-0.95, 0.35, c) + 0.10 * smooth(0.55, 1.0, c)

    def skin(t, q, off=0.0):
        k0 = opening(q)
        return skin_point(k0 + (2.94 - k0) * t, q, 0, SLIM + off)

    def shade(p, k=1.0):
        # rubbed to a shine on the toe and the heel, a little dust in the creases
        c = mul(col, k * (1.0 + 0.10 * fbm(p, 19, 3)))
        return mix(c, S(0.30, 0.25, 0.20), 0.16 * smooth(0.028, 0.012, p[1]))
    T = [0.0, 0.012, 0.05] + list(np.linspace(0.11, 0.62, 13)) + list(np.linspace(0.67, 0.97, 9)) + [1.0]
    rows = []
    for t in T:
        row = []
        for j in range(NR):
            q = j / NR
            c = math.cos(TAU * q)
            o = 0.0014 if t < 0.02 else 0.0
            o += 0.0012 * math.sin(t * 62.0 + math.sin(TAU * q)) * smooth(0.18, 0.30, t) * smooth(0.52, 0.42, t) * smooth(0.1, 0.8, c)
            p = skin(t, q, o)
            row.append(g.vert(p, shade(p, 0.80 if t < 0.02 else 1.0)))
        rows.append(row)
    for i in range(len(rows) - 1):
        for j in range(NR):
            jj = (j + 1) % NR
            u = [(T[i] * 0.22, j / NR * 0.42), (T[i] * 0.22, (j + 1) / NR * 0.42), (T[i + 1] * 0.22, (j + 1) / NR * 0.42), (T[i + 1] * 0.22, j / NR * 0.42)]
            g.face((rows[i][j], rows[i][jj], rows[i + 1][jj], rows[i + 1][j]), u)
    tip = g.vert(np.mean([g.v[i] for i in rows[-1]], axis=0) + np.array([0, 0, 0.0030]), shade((0, 0.03, TOE)))
    for j in range(NR):
        g.face((rows[-1][j], rows[-1][(j + 1) % NR], tip), [(0, 0), (0.01, 0), (0.005, 0.01)])
    prev = rows[0]                              # the lining
    for t, off, f in ((0.0, -0.0040, 0.9), (0.10, -0.0060, 0.5), (0.22, -0.0070, 0.2)):
        ring = [g.vert(skin(t, j / NR, off), mul(S(0.42, 0.30, 0.19), f)) for j in range(NR)]
        for j in range(NR):
            jj = (j + 1) % NR
            g.face((prev[jj], prev[j], ring[j], ring[jj]), [((j + 1) / NR * 0.4, 0), (j / NR * 0.4, 0), (j / NR * 0.4, 0.01), ((j + 1) / NR * 0.4, 0.01)])
        prev = ring
    g.face(prev[::-1], [(0, 0)] * NR)
    # the toe cap's edge and its punched holes, the facings' edges, the counter at the heel
    arc = lambda t0, dip, q0, q1, n, off: [skin(t0 + dip * abs(math.sin(TAU * q)) ** 2, q, off) for q in np.linspace(q0, q1, n)]
    tube(g, arc(0.745, 0.06, -0.33, 0.33, 25, 0.0002), 0.0013, 5, lambda i, j, p: shade(p, 0.75), caps="flat")
    tube(g, arc(0.725, 0.06, -0.33, 0.33, 25, 0.0001), 0.0007, 4, lambda i, j, p: shade(p, 0.55), caps="flat")
    for q in np.linspace(-0.28, 0.28, 17):
        p, d = skin(0.768 + 0.06 * abs(math.sin(TAU * q)) ** 2, q, -0.0006), skin(0.768 + 0.06 * abs(math.sin(TAU * q)) ** 2, q, 0.0008)
        turned(g, p, d, [(0, 0.0015), (0.9, 0.0015), (1.0, 0.0011)], 6, S(0.012, 0.010, 0.010))
    for sx in (-1, 1):
        edge = [skin(t, sx * (0.030 + 0.030 * smooth(0.36, 0.05, t)), 0.0008) for t in np.linspace(0.03, 0.40, 12)]
        tube(g, edge, 0.0015, 5, lambda i, j, p: shade(p, 0.8), caps="round")
    # laces: four crossings and a bow
    g.mat("canvas")
    LACE = S(0.05, 0.045, 0.045)
    for t in (0.10, 0.185, 0.27, 0.355):
        w = 0.036 + 0.030 * smooth(0.36, 0.05, t)
        tube(g, [skin(t, q, 0.0016 + 0.0022 * math.cos(q / w * 1.4)) for q in np.linspace(-w, w, 7)], 0.0013, 5, LACE, caps="round")
    knot = skin(0.075, 0.0, 0.0050)
    for sx in (-1, 1):
        loop = [knot, knot + np.array([sx * 0.010, 0.005, 0.004]), knot + np.array([sx * 0.021, 0.002, 0.007]), knot + np.array([sx * 0.024, -0.005, 0.009]),
                knot + np.array([sx * 0.015, -0.006, 0.007]), knot + np.array([sx * 0.003, -0.001, 0.002])]
        tube(g, spline(loop, 16), 0.0011, 5, LACE)
        tube(g, spline([knot, knot + np.array([sx * 0.006, -0.005, 0.008]), knot + np.array([sx * 0.012, -0.017, 0.014])], 8), 0.0011, 5, LACE)
    turned(g, knot + np.array([-0.0035, 0, 0]), knot + np.array([0.0035, 0, 0]), [(0, 0.0018), (0.3, 0.0030), (0.7, 0.0030), (1, 0.0018)], 7, LACE)
    # the sole: a stitched welt, then thin leather; the heel is a block of its own
    g.mat("leather")
    P0, P1 = outline(64, 0.0012), outline(64, -0.0030)
    n = len(P0)

    def ringat(P, y, c):
        return [g.vert((x, y, z), c) for x, z in P]
    sr = [ringat(P1, 0.0195, mul(col, 0.7)), ringat(P0, 0.0170, mul(col, 0.85)), ringat(P0, 0.0120, sole), ringat(P1, 0.0105, mul(sole, 0.7))]
    for r in range(len(sr) - 1):
        for i in range(n):
            ii = (i + 1) % n
            g.face((sr[r][i], sr[r][ii], sr[r + 1][ii], sr[r + 1][i]), [(i * 0.006, r * 0.005), (i * 0.006 + 0.006, r * 0.005), (i * 0.006 + 0.006, r * 0.005 + 0.005), (i * 0.006, r * 0.005 + 0.005)])
    g.face(sr[-1][::-1], [(x, z) for x, z in P1][::-1])
    # under the ball of the foot it is thick, between that and the heel it stands on nothing
    for r in sr[2:]:
        for i in r:
            x, y, z = g.v[i]
            g.v[i] = (x, y - 0.0105 * smooth(0.028, 0.062, z) + 0.003 * smooth(0.130, 0.172, z), z)
    H = [(x, z) for x, z in outline(64, 0.0002) if z < -0.012]
    H.sort(key=lambda q: math.atan2(q[0] - bend(q[1]), -(q[1] + 0.012)))
    a = [g.vert((x, 0.0125, z), mul(sole, 0.75)) for x, z in H]
    b = [g.vert((x * 0.96, 0.0, -0.012 + (z + 0.012) * 0.97), mul(sole, 0.45)) for x, z in H]
    m = len(H)
    for i in range(m):
        ii = (i + 1) % m
        g.face((a[i], a[ii], b[ii], b[i]), [(i * 0.006, 0), (i * 0.006 + 0.006, 0), (i * 0.006 + 0.006, 0.012), (i * 0.006, 0.012)])
    g.face(b[::-1], [(x, z) for x, z in H][::-1])
    if side < 0:
        g.v = [(-x, y, z) for x, y, z in g.v]
        g.f = [f[::-1] for f in g.f]
        g.uv = [u[::-1] if u is not None else None for u in g.uv]
    return g
