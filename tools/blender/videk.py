"""The far end of the valley: the castle's ruins, the mill, the little railway, the rowing boat, and the
things people there send one for.

  blender -b --python videk.py -- OUT.glb [name …]

  var       pieces of the castle, each standing at the origin along x: two broken walls, a low one whose top is
            flat 1.50 m over the ground (from a friend's hands one gets up there), a round tower, a gate, a corner
            of the great house with its windows, fallen blocks
  malom     the mill: malom, malom_szin (white, for the game to paint), malom_uveg, malom_teto; its rooms are
            those of a house without a porch (falu.py: haz_bent_c). malom_kerek the wheel, turning round z;
            malom_zsilip the weir and the wheel's outer bearing, in the mill's own space; malomko the stones
  hajtany   the handcar: its body, hajtany_kar the beam (its pivot at the origin), hajtany_rud the rod, hajtany_fogas the
            crank wheel, hajtany_kerek a pair of wheels; talpfa, utkozo, atjaro, peron
  csonak    the rowing boat, its water line at y = 0, the bow towards -z; evezo an oar, the rowlock at the origin
  holmi     what is lost and carried: t_fustolo t_csomag t_posta t_liszt t_harang t_magnes t_varsa t_agancs
            t_antenna t_konyv t_ing
"""
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
ARGS = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else ["videk.glb"]
OUT, ONLY = ARGS[0], ARGS[1:]
import bpy  # noqa: E402
import mathutils  # noqa: E402
import numpy as np  # noqa: E402
from epulet import LARCH, MOSS, TIN, Plane, courses, panel_door, plank_door, rect, wall, window  # noqa: E402
import hazak  # noqa: E402
from hazak import DEEP, DH, DW, HX, HZ, LOW, OVER, PLATE, RIDGE, SILL, UNDER, WH, WHITE, WW, corners, frieze, opening, rakes, roof_y  # noqa: E402
import usa  # noqa: E402
from shapes import S, TAU, Geo, bake_ao, board, box, build, export, fbm, lathe, loft, mix, mul, rod, rot, rrect, screw, smooth, spline, tris, tube, turned, unit, worn  # noqa: E402
from shed import iron, log, slab, wood_tone  # noqa: E402
from things import BRASS, FACE_Z, book, ry  # noqa: E402

LIMESTONE = S(0.62, 0.585, 0.51)
MORTAR = S(0.52, 0.48, 0.41)
LICHEN = S(0.40, 0.42, 0.27)
OAK = S(0.38, 0.31, 0.235)
WET = S(0.20, 0.17, 0.125)
IRON = S(0.24, 0.20, 0.175)
PALE = S(0.66, 0.52, 0.36)


def beam(g, a, b, w, t, side, seed, base=OAK, n=2, warp=0.0, mat="beam"):
    board(g.mat(mat), a, b, w, t, side, wood_tone(base, seed), 0.006, n, warp, seed)


# ------------------------------------------------------------------ masonry

def mauer(g, L, tops, T, seed, holes=(), y0=-0.55, wrap=None, row=(0.20, 0.34), length=(0.34, 0.80), moss=0.75, caps=False, inner=True, a0=0.0):
    """A wall of coursed rubble along x round the origin, T thick (z), its height following tops. holes:
    [(middle, fn(y) -> half width or None)]. wrap: its radius, if it is bent round (0, 0, -wrap)."""
    rnd = np.random.default_rng(seed)
    ht = lambda s: float(np.interp(s, np.linspace(-L / 2, L / 2, len(tops)), tops))

    def frame(x):
        if wrap is None:
            return np.array([x, 0.0, 0.0]), np.array([1.0, 0, 0]), np.array([0, 0, 1.0])
        a = a0 + x / wrap
        N = np.array([math.sin(a), 0, math.cos(a)])
        return N * wrap, np.array([math.cos(a), 0, -math.sin(a)]), N

    def cut(x, y, w, h):
        """What is left of a stone where there are openings."""
        parts = [(x - w / 2, x + w / 2)]
        for c, fn in holes:
            hw = max((fn(q) or 0.0) for q in (y - h * 0.4, y, y + h * 0.4))
            if hw <= 0:
                continue
            new = []
            for a, b in parts:
                if b <= c - hw or a >= c + hw:
                    new.append((a, b))
                else:
                    if a < c - hw:
                        new.append((a, c - hw))
                    if b > c + hw:
                        new.append((c + hw, b))
            parts = new
        return [(a, b) for a, b in parts if b - a > 0.09]
    top = max(tops)
    leaf = min(0.30, T * 0.46)
    for side in ((1, -1) if inner else (1,)):
        k_ = 1.0 if wrap is None else (wrap + side * T / 2) / wrap       # a bent wall is longer outside
        for x, y, w, h in courses(-L / 2, L / 2, y0, top, seed * 10 + (side > 0), row, length):
            lim = ht(x) + 0.09 * math.sin(x * 5 + seed + side)
            if y - h / 2 > lim - (0.02 if caps else 0.07):
                continue
            if caps and y + h / 2 > ht(x) - 0.13:
                h2 = ht(x) - 0.13 - (y - h / 2)
                if h2 < 0.07:
                    continue
                y, h = y - h / 2 + h2 / 2, h2
            for a, b in cut(x, y, w, h):
                xm, wm = (a + b) / 2, (b - a) * k_
                o, X, N = frame(xm)
                loose = y + h > lim - 0.05 and not caps
                t = leaf * rnd.uniform(0.94, 1.10)
                tone = mul(mix(LIMESTONE, S(0.50, 0.49, 0.46), rnd.random()), rnd.uniform(0.78, 1.10))
                sd = rnd.uniform(0, 90)
                M = np.stack([X, np.array([0, 1.0, 0]), N], axis=1) @ rot((0, 1, 0), rnd.normal(0, 0.06 if loose else 0.010)) @ rot((0, 0, 1), rnd.normal(0, 0.06 if loose else 0.008))
                k = rnd.uniform(-1, 1, 8) * 0.06

                def shape(l, k=k):
                    i = (l[0] > 0) * 1 + (l[1] > 0) * 2 + (l[2] > 0) * 4
                    return l * (1 + k[i], 1 + k[(i + 3) % 8], 1 + 0.5 * k[(i + 5) % 8])

                def col(l, p, tone=tone, sd=sd, h=h, loose=loose):
                    m = smooth(-0.02, 0.46, fbm(p, 1.1, 4.0) + 0.30 * (l[1] > h * 0.3) + 0.45 * smooth(0.7, 0.0, p[1]) + (0.22 if loose else 0.0))
                    return mix(mul(tone, 0.88 + 0.2 * fbm(p, 4, sd)), mul(LICHEN, 0.75 + 0.4 * fbm(p, 7, 2)), moss * m)
                box(g.mat("ko"), o + N * side * (T / 2 - t / 2 + rnd.uniform(-0.012, 0.018)) + np.array([0, y, 0]), (wm - 0.014, h - 0.013, t), min(wm, h) * 0.13, M, col, shape)
    # mortar and rubble inside it, with the reveals of its openings
    n = max(4, int(L / 0.20))
    xs = np.linspace(-L / 2, L / 2, n + 1)
    g.mat("ko")
    dark = mul(MORTAR, 0.70)
    for i in range(n):
        xm = (xs[i] + xs[i + 1]) / 2
        t = max(0.0, ht(xm) - (0.13 if caps else 0.17))
        gaps = []
        for c, fn in holes:
            ys = [q for q in np.arange(y0, top + 0.1, 0.05) if (fn(q) or 0.0) > abs(xm - c) - 0.04]
            if ys:
                gaps.append((min(ys) - 0.02, max(ys) + 0.05))
        spans, lo = [], y0
        for a, b in sorted(gaps):
            if a > lo:
                spans.append((lo, min(a, t)))
            lo = b
        if t > lo:
            spans.append((lo, t))
        for a, b in spans:
            if b - a < 0.05:
                continue
            q = []
            for x, z, y in ((xs[i], 1, a), (xs[i + 1], 1, a), (xs[i + 1], 1, b), (xs[i], 1, b), (xs[i], -1, a), (xs[i + 1], -1, a), (xs[i + 1], -1, b), (xs[i], -1, b)):
                o, X, N = frame(x)
                q.append(g.vert(o + N * z * (T / 2 - 0.055) + np.array([0, y + (0.05 * math.sin(x * 9 + seed) if y == t and not caps else 0), 0]), mul(dark, 0.9 + 0.25 * fbm((x, y, z), 3, seed))))
            o, X, N = frame(xm)
            for f, d in (((0, 1, 2, 3), N), ((5, 4, 7, 6), -N), ((3, 2, 6, 7), np.array([0, 1.0, 0])), ((4, 5, 1, 0), np.array([0, -1.0, 0])), ((4, 0, 3, 7), -X), ((1, 5, 6, 2), X)):
                s0 = len(g.f)
                g.face([q[j] for j in f], [(g.v[q[j]][0] + g.v[q[j]][2], g.v[q[j]][1]) for j in f])
                g.turn(s0, d)
    # rubble lying on its broken top, or good flat stones
    x = -L / 2 + 0.05
    while x < L / 2 - 0.1:
        w = rnd.uniform(0.42, 0.75) if caps else rnd.uniform(0.18, 0.40)
        w = min(w, L / 2 - x)
        o, X, N = frame(x + w / 2)
        h = ht(x + w / 2)
        tone = mul(LIMESTONE, rnd.uniform(0.85, 1.10))
        M = np.stack([X, np.array([0, 1.0, 0]), N], axis=1)
        solid_ = not any((fn(h - 0.1) or 0) > abs(x + w / 2 - c) for c, fn in holes)
        if caps and w > 0.15:
            box(g.mat("ko"), o + np.array([0, h - 0.066, 0]), (w - 0.012, 0.132, T + 0.09), 0.020, M @ rot((0, 1, 0), rnd.normal(0, 0.008)), lambda l, p, tone=tone: mix(mul(tone, 0.9 + 0.2 * fbm(p, 4, 3)), mul(LICHEN, 0.9), 0.55 * smooth(-0.1, 0.45, fbm(p, 1.7, 6.0) + 0.2 * (l[1] > 0))))
        elif not caps and solid_ and h > 0.3:
            for _ in range(2):
                s = rnd.uniform(0.14, 0.26)
                box(g.mat("ko"), o + N * rnd.uniform(-T * 0.28, T * 0.28) + X * rnd.uniform(-0.1, 0.1) + np.array([0, h - 0.10 + s * 0.2, 0]), (s * 1.5, s, s * 1.2), s * 0.18, M @ rot((0, 1, 0), rnd.uniform(0, 3)) @ rot((1, 0, 0), rnd.normal(0, 0.25)),
                    lambda l, p, tone=tone: mix(mul(tone, 0.88 + 0.2 * fbm(p, 6)), MOSS, 0.8 * smooth(-0.05, 0.4, fbm(p, 2.0, 6.0) + 0.3 * (l[1] > 0))))
        x += w


def pointed(cx, half, foot, spring):
    """An opening with a pointed arch over it."""
    def fn(y):
        if y < foot:
            return None
        if y <= spring:
            return half
        r = half * 1.85                    # each side is an arc round a point beyond the other
        d = y - spring
        if d >= math.sqrt(max(0.0, r * r - (r - half) ** 2)):
            return None
        return math.sqrt(r * r - d * d) - (r - half)
    return cx, fn


def voussoirs(g, cx, half, foot, spring, T, seed, w=0.17, jambs=True):
    """The dressed stones round a pointed opening, a little proud of the wall."""
    rnd = np.random.default_rng(seed)
    r = half * 1.85
    high = math.acos((r - half) / r)
    n = max(3, int(high * r / 0.24))
    for s in (-1, 1):
        c = np.array([cx - s * (r - half), spring])
        for i in range(n):
            a = high * (i + 0.5) / n
            rr = r + w * 0.42
            p = c + np.array([s * math.cos(a), math.sin(a)]) * rr
            Y = np.array([s * math.cos(a), math.sin(a), 0])
            M = np.stack([np.cross(Y, (0, 0, 1.0)), Y, np.array([0, 0, 1.0])], 1)
            tone = mul(LIMESTONE, rnd.uniform(1.0, 1.16))
            box(g.mat("ko"), (p[0], p[1], 0), (high * rr / n - 0.008, w, T + 0.07), 0.018, M, lambda l, p, tone=tone: mix(mul(tone, 0.9 + 0.18 * fbm(p, 5, 3)), LICHEN, 0.45 * smooth(0.0, 0.5, fbm(p, 1.6, 4.0))))
        y = foot
        while jambs and y < spring - 0.05:
            h = min(rnd.uniform(0.26, 0.42), spring - y)
            tone = mul(LIMESTONE, rnd.uniform(1.0, 1.16))
            ww = w * rnd.uniform(1.0, 1.7)
            box(g.mat("ko"), (cx + s * (half + ww / 2 - 0.012), y + h / 2, 0), (ww, h - 0.010, T + 0.06), 0.018, None, lambda l, p, tone=tone: mix(mul(tone, 0.9 + 0.18 * fbm(p, 5, 3)), LICHEN, 0.5 * smooth(0.0, 0.5, fbm(p, 1.6, 4.0) + 0.3 * smooth(0.6, 0, p[1]))))
            y += h


def var():
    out = []
    g = Geo()
    mauer(g, 4.2, [2.1, 2.9, 3.5, 3.3, 3.6, 2.8, 2.6, 1.7], 0.85, 3)
    out.append(build("var_fal_a", g, 42.0))
    g = Geo()
    slit = pointed(0.3, 0.13, 1.25, 1.95)
    mauer(g, 4.2, [3.4, 3.9, 3.6, 4.1, 3.9, 3.0, 2.4], 0.85, 5, [slit])
    voussoirs(g, 0.3, 0.13, 1.25, 1.95, 0.85, 4, 0.14)
    out.append(build("var_fal_b", g, 42.0))
    g = Geo()
    mauer(g, 3.4, [1.50, 1.50], 0.80, 7, caps=True, row=(0.19, 0.30))
    out.append(build("var_fal_c", g, 42.0))
    # the tower: a ring with a doorway, slits, and one side fallen in
    g = Geo()
    R, T = 2.35, 0.75
    L = TAU * R
    door = pointed(0.0, 0.46, -0.6, 1.35)
    slits = [pointed(x, 0.10, y, y + 0.62) for x, y in ((3.4, 2.1), (-3.6, 3.4), (2.2, 5.2), (-6.2, 1.9), (6.0, 4.6))]
    crown = [3.9, 5.2, 6.4, 7.6, 8.4, 8.6, 8.1, 8.7, 8.2, 7.4, 7.7, 6.0, 4.8, 3.9]
    mauer(g, L, crown, T, 11, [door] + slits, wrap=R, row=(0.24, 0.40), length=(0.42, 0.95))
    s0 = len(g.v)
    voussoirs(g, 0.0, 0.46, -0.3, 1.35, T, 9, 0.20)
    g.move(np.eye(3), (0, 0, R), s0)
    # putlog holes and two beams that carried its floors
    for y, a, d in ((3.15, 0.5, 1), (3.15, -0.6, 1), (5.65, 0.35, 1)):
        x = R * math.sin(a)
        z = math.sqrt(R * R - x * x)
        beam(g, (x, y, -z), (x * 0.96, y - 0.02, z * 0.98), 0.20, 0.20, (1, 0, 0), y + a, mul(OAK, 0.85), 4, 0.02)
    for i in range(9):                    # some boards of them are still there
        z = -1.55 + i * 0.21
        if i in (3, 7):
            continue
        beam(g, (-1.05, 3.27, z), (0.95 - 0.3 * (i % 3), 3.27, z + 0.02), 0.19, 0.035, (0, 0, 1), 20 + i, mul(OAK, 1.05), 2, 0.01)
    out.append(build("var_torony", g, 42.0))
    # the gate: two piers, the arch between them, what is left of the wall over it
    g = Geo()
    gate = pointed(0.0, 1.10, -0.6, 1.85)
    mauer(g, 5.4, [3.2, 4.3, 4.6, 4.5, 4.75, 4.6, 4.3, 3.7, 2.6], 1.05, 13, [gate], row=(0.24, 0.38), length=(0.40, 0.90))
    voussoirs(g, 0.0, 1.10, -0.3, 1.85, 1.05, 6, 0.26)
    for x in (-1.55, 1.55):               # the stone shoes the doors turned in
        box(g.mat("ko"), (x * 0.86, 0.95, -0.62), (0.24, 0.20, 0.30), 0.03, None, mul(LIMESTONE, 1.05))
    # a shield over it, so worn that nobody knows whose it was: a snail, some say
    sh = [(0.0, -0.36), (0.20, -0.20), (0.27, 0.02), (0.27, 0.28), (-0.27, 0.28), (-0.27, 0.02), (-0.20, -0.20)]
    s0 = len(g.v)
    slab(g.mat("ko"), sh, 0.0, 0.10, lambda p: mix(mul(LIMESTONE, 1.12), LICHEN, 0.45 * smooth(0.0, 0.5, fbm(p, 4, 4))), 0.02)
    sp = [(0.030 * math.exp(0.155 * t) * math.cos(t) * 0.8 - 0.01, 0.06 + 0.030 * math.exp(0.155 * t) * math.sin(t) * 0.8, 0.100) for t in np.linspace(0.5, 11.6, 60)]
    tube(g, sp, 0.017, 6, mul(LIMESTONE, 1.05), ry=0.014, up=(0, 0, 1))
    tube(g, [(-0.17, -0.09, 0.10), (0.02, -0.10, 0.10), (0.17, -0.07, 0.10), (0.215, 0.02, 0.10)], [0.012, 0.020, 0.020, 0.015], 6, mul(LIMESTONE, 1.05), ry=0.013, up=(0, 0, 1))
    g.move(np.eye(3), (0.0, 3.98, 0.50), s0)
    out.append(build("var_kapu", g, 42.0))
    # a corner of the great house: one wall with two tall windows, a shorter one with a fireplace
    g = Geo()
    wins = [pointed(-1.25, 0.42, 1.10, 2.45), pointed(0.95, 0.42, 1.10, 2.45)]
    mauer(g, 5.2, [2.6, 4.4, 5.0, 4.7, 5.3, 5.1, 5.5, 5.3], 0.75, 17, wins)
    for c in (-1.25, 0.95):
        voussoirs(g, c, 0.42, 1.10, 2.45, 0.75, int(12 + c * 2), 0.17)
        box(g.mat("ko"), (c, 1.05, 0.0), (1.10, 0.13, 0.92), 0.02, None, lambda l, p: mix(mul(LIMESTONE, 1.08), LICHEN, 0.5 * smooth(0, 0.5, fbm(p, 2, 4))))
        rod(g, (c, 1.10, 0.0), (c, 2.62, 0.0), 0.055, 0.050, 8, mul(LIMESTONE, 1.06))       # the mullion, broken off in one
    s0 = len(g.v)
    mauer(g, 3.4, [5.2, 4.6, 3.4, 2.2, 1.2], 0.75, 19)
    g.move(rot((0, 1, 0), -math.pi / 2), (2.6 - 0.375, 0, 1.70 + 0.1), s0)
    out.append(build("var_palota", g, 42.0))
    # blocks that have come down
    for name, sd, n, R_ in (("var_ko_a", 3, 11, 1.0), ("var_ko_b", 8, 7, 0.75)):
        g = Geo()
        rnd = np.random.default_rng(sd)
        for i in range(n):
            a, r = i * 2.4, R_ * math.sqrt((i + 0.3) / n)
            s = rnd.uniform(0.20, 0.42) * (1.25 - 0.6 * r / R_)
            up = 0.22 if i < 3 else 0.0
            tone = mul(mix(LIMESTONE, S(0.50, 0.49, 0.46), rnd.random()), rnd.uniform(0.78, 1.05))
            kk = rnd.uniform(-1, 1, 8) * 0.12
            box(g.mat("ko"), (math.cos(a) * r, s * 0.26 + up, math.sin(a) * r), (s * rnd.uniform(1.1, 1.7), s * 0.85, s * 1.05), s * 0.13, rot((0, 1, 0), rnd.uniform(0, 3)) @ rot((1, 0, 0), rnd.normal(0, 0.30)),
                lambda l, p, tone=tone: mix(mul(tone, 0.88 + 0.2 * fbm(p, 6)), MOSS, 0.85 * smooth(-0.05, 0.4, fbm(p, 1.8, 6.0) + 0.3 * (l[1] > 0))),
                lambda l, kk=kk: l * (1 + kk[(l[0] > 0) * 1 + (l[2] > 0) * 2], 1, 1 + kk[4 + (l[0] > 0) * 1 + (l[2] > 0) * 2]))
        out.append(build(name, g, 42.0))
    return out


# ------------------------------------------------------------------ the mill

UP = 1.50                                 # its upper storey, of boards


def malom():
    g, c, dg, glass = Geo(), Geo(), Geo(), Geo()
    rnd = np.random.default_rng(31)
    door = opening(-0.55, LOW, DW, DH)
    w4 = [opening(1.75, SILL, WW, WH), opening(-3.0, SILL, WW, WH)]
    b3 = [opening(-2.6, SILL + 0.12, 0.48, 0.58), opening(2.2, SILL + 0.12, 0.48, 0.58)]
    st = [opening(z, SILL, WW, WH) for z in (-0.80, 0.80)]
    sides = ((Plane((0, 0, HZ)), HX, [door] + w4, 0), (Plane((0, 0, -HZ), (-1, 0, 0)), HX, b3, 1), (Plane((-HX, 0, 0), (0, 0, 1)), HZ, st, 2), (Plane((HX, 0, 0), (0, 0, -1)), HZ, [], 3))
    mc = lambda p: mul(MORTAR, 0.85 + 0.2 * fbm(p, 4, 2))
    for P, W, holes, k in sides:
        P_in = Plane(P(0, 0, -0.03), P.x)
        wall(g, P_in, rect(-W + 0.02, -0.50, W - 0.02, PLATE), holes, mc, 0.02, 0.40, 0.03, 0.02, seed=k, mat="ko")
        for x, y, w, h in courses(-W - 0.02, W + 0.02, -0.60, PLATE, 40 + k, (0.19, 0.30), (0.30, 0.72)):
            parts = [(x - w / 2, x + w / 2)]
            for o in holes:
                (ax, ay), (bx, by) = o[0], o[2]
                if y + h / 2 < ay + 0.01 or y - h / 2 > by + 0.15:
                    continue
                e = 0.03 if y < by else 0.13
                parts = [q for a, b in parts for q in ((a, min(b, ax - e)), (max(a, bx + e), b)) if q[1] - q[0] > 0.07]
            for a, b in parts:
                tone = mul(mix(LIMESTONE, S(0.50, 0.47, 0.42), rnd.random()), rnd.uniform(0.80, 1.10))
                kk = rnd.uniform(-1, 1, 8) * 0.05
                M = np.stack([P.x, P.y, P.n], 1)

                def shape(l, k=kk):
                    i = (l[0] > 0) * 1 + (l[1] > 0) * 2 + (l[2] > 0) * 4
                    return l * (1 + k[i], 1 + k[(i + 3) % 8], 1)
                box(g.mat("ko"), P((a + b) / 2, y, -0.050 + rnd.uniform(-0.008, 0.012)), (b - a - 0.016, h - 0.015, 0.14), min(b - a, h) * 0.12, M, lambda l, p, tone=tone: mix(mul(tone, 0.88 + 0.2 * fbm(p, 4, 7)), LICHEN, 0.6 * smooth(-0.05, 0.5, fbm(p, 1.2, 4.0) + 0.5 * smooth(0.6, -0.1, p[1]))), shape)
        for o in holes:                    # an oak lintel over each
            (ax, ay), (bx, by) = o[0], o[2]
            beam(g, P(ax - 0.13, by + 0.075, -0.045), P(bx + 0.13, by + 0.075, -0.045), 0.15, 0.16, P.y, ax, mul(LARCH, 0.80), 3)
    P4, P3, P1, P2 = (q[0] for q in sides)
    trim = usa.paint(usa.PAINT, 8.0, 0.24, -9)
    red = usa.paint(usa.PAINT, 6.0, 0.42, PLATE + 0.1, 0.0)            # (pale: the game gives it its colour)
    # windows and door set into the stone, a narrow white board round them on top of it
    for P, os_, n in ((P4, w4, 2), (P3, b3, 1), (P1, st, 2)):
        for i, o in enumerate(os_):
            usa.reveal(g, P, o, trim, 0.0, -DEEP)
            usa.casing(g, P, o, trim, 0.060, 0.024, 0.024, 0.030, cap=False)
            usa.sash(g, glass, P, o, trim, over=(n, n), under=(n, n), seed=13 + i * 3, style=0.6)
    hazak.doorway(dg, P4, door, trim, slim=True)
    for y, w in ((0.055, 1.34), (0.150, 1.02)):       # its steps
        box(g.mat("ko"), (-0.55, y, HZ + 0.33 - y), (w, 0.13, 0.66 - y * 1.4), 0.03, None, lambda l, p: mix(mul(LIMESTONE, 0.95 + 0.2 * fbm(p, 4)), LICHEN, 0.3))
    # the beam the upper storey stands on, posts at the corners
    for z in (-HZ, HZ):
        beam(g, (-HX - 0.10, PLATE + 0.09, z * 1.01), (HX + 0.10, PLATE + 0.09, z * 1.01), 0.20, 0.20, (0, 1, 0), z, mul(LARCH, 0.78), 6, 0.01)
    for x in (-HX, HX):
        beam(g, (x * 1.005, PLATE + 0.09, -HZ - 0.08), (x * 1.005, PLATE + 0.09, HZ + 0.08), 0.20, 0.20, (0, 1, 0), x, mul(LARCH, 0.78), 4, 0.01)
    # boards up to the roof, a lath over every joint; a loft door in the street gable, small windows in front
    loft_door = opening(0.0, PLATE + 0.55, 0.86, 1.26)
    up4 = [opening(x, PLATE + 0.45, 0.50, 0.58) for x in (-2.4, 0.4, 2.9)]
    under = lambda z: roof_y(z) - UNDER + UP
    y0 = PLATE + 0.175
    for P, W, _, k in sides:
        holes = {0: up4, 2: [loft_door]}.get(k, [])
        top = under if k > 1 else lambda x: PLATE + UP - 0.10
        battens(c, P, W, y0, top, holes, red, 60 + k)
        for i, o in enumerate(holes):
            if k == 0:
                hazak.window(g, glass, P, o, "e", 40 + i, trim, small=True)
            else:
                usa.reveal(g, P, o, trim, 0.0, -0.10)
                usa.casing(g, P, o, trim, 0.085, head=0.100)
        if k > 1:
            rakes(g, P.at(0, UP), trim)
        else:
            frieze(g, P, -HX, HX, PLATE + UP - 0.215, PLATE + UP - 0.085, trim)
    corners(g, trim, [(x, z, PLATE + UP - 0.10) for x in (-HX, HX) for z in (-HZ, HZ)], y0)
    # the loft door's two leaves; the hoist over it with its rope and hook
    (ax, ay), (bx, by) = loft_door[0], loft_door[2]
    for i in range(2):
        plank_door(dg, P1.at(ax + 0.43 * i, ay), 0.43, by - ay, -0.045, S(0.90, 0.90, 0.88), 7 + i, 3, True, 0.35)
    yb = by + 0.62
    beam(g, (-HX + 0.4, yb, 0), (-HX - 1.15, yb, 0), 0.17, 0.15, (0, 1, 0), 5, mul(LARCH, 0.85), 3)
    beam(g, (-HX - 0.03, yb - 0.62, 0), (-HX - 0.70, yb - 0.07, 0), 0.10, 0.09, (0, 0, 1), 6, mul(LARCH, 0.80), 2)
    hx = -HX - 1.00
    lathe(g.mat("iron"), [(0.02, -0.03), (0.095, -0.03), (0.075, 0.0), (0.095, 0.03), (0.02, 0.03)], 24, lambda t, k, p: iron(p, 3), (hx, yb - 0.17, 0), FACE_Z, close=True)
    tube(g.mat("canvas"), [(hx - 0.078, yb - 0.17, 0), (hx - 0.080, yb - 1.4, 0.01), (hx - 0.078, 1.55, 0)], 0.014, 7, lambda i, j, p: mul(S(0.62, 0.52, 0.36), 0.85 + 0.2 * ((i + j) % 2)))
    tube(g.mat("iron"), spline([(hx - 0.078, 1.56, 0), (hx - 0.078, 1.48, 0), (hx - 0.030, 1.42, 0), (hx - 0.035, 1.36, 0), (hx - 0.095, 1.36, 0), (hx - 0.110, 1.41, 0)], 18), 0.0095, 7, lambda i, j, p: iron(p, 2))
    # an old millstone leaning beside the door
    s0 = len(g.v)
    millstone(g, 0.46, 0.15)
    g.move(rot((0, 1, 0), 0.05) @ rot((1, 0, 0), math.pi / 2 - 0.20), (0.62, 0.44, HZ + 0.24), s0)
    return [build("malom", g, 42.0), build("malom_szin", c, 45.0), build("malom_disz", dg, 45.0), build("malom_uveg", glass, recalc=False)] + malom_teto()


def battens(c, P, W, y0, top, holes, col, seed, w=0.215):
    """Upright boards with a lath over every joint, as high as top(a) says."""
    n = int(round(2 * W / w))
    f = 2 * W / n
    H = [(h[0][0], h[0][1], h[1][0], h[2][1]) for h in holes]
    rnd = np.random.default_rng(seed)
    c.mat("fal")

    def spans(x):
        s = [(y0, None)]
        for h in H:
            if h[0] - 0.005 < x < h[2] + 0.005:
                s = [(y0, h[1]), (h[3], None)]
        return s
    for i in range(n):
        a, b = -W + f * i, -W + f * (i + 1)
        k = rnd.uniform(0.93, 1.03)
        xs = sorted({a, b} | {x for h in H for x in (h[0], h[2]) if a < x < b} | ({0.0} if a < 0 < b else set()))
        for q0, q1 in zip(xs, xs[1:]):
            for lo, hi in spans((q0 + q1) / 2):
                h0, h1 = (hi, hi) if hi is not None else (top(q0), top(q1))
                m = 1 if max(h0, h1) - lo < 0.7 else 2 if max(h0, h1) - lo < 1.6 else 4
                for j in range(m):
                    e = lambda h, t: lo + (h - lo) * t / m
                    usa.face(c, P, [(q0, e(h0, j), 0.006), (q1, e(h1, j), 0.006), (q1, e(h1, j + 1), 0.006), (q0, e(h0, j + 1), 0.006)], (0, 0, 1), col, k, uv=(1, 0), off=(i * 0.37, 0))
        if i:
            for lo, hi in spans(a):
                usa.bar(c, P, a - 0.022, lo, a + 0.022, top(a) if hi is None else hi, 0.0, 0.026, col, 0.004, 0.45)


def malom_teto():
    """The roof of the houses in rusty tin, a storey higher."""
    g = Geo()
    F, B = hazak.slopes()
    usa.eaves(g, F, B, usa.paint(usa.PAINT, 3.0, 0.45, -9), over=OVER)
    usa.brick_chimney(g, (1.15, -0.42), 0.46, 0.46, RIDGE - 0.85, RIDGE + 0.40, 14)
    usa.flashing(g, (1.15, -0.42), 0.46, 0.46, roof_y)
    for i, P in enumerate((F, B)):
        usa.tin(g, P, 15 + i, rust=0.75, tone=S(0.53, 0.51, 0.48))
    usa.tin_ridge(g, F, B, tone=S(0.50, 0.48, 0.45), rust=0.7)
    g.move(np.eye(3), (0, UP, 0), 0)
    return [build("malom_teto", g, 40.0)]


def millstone(g, R, t, col=S(0.60, 0.57, 0.52)):
    """Lying round the origin, its furrows on top."""
    c = lambda p: mul(col, 0.88 + 0.2 * fbm(p, 7, 3))
    n = 72

    def rmod(tt, k):
        return 0.0
    prof = [(0.075, -t / 2), (R - 0.012, -t / 2), (R, -t / 2 + 0.015), (R, t / 2 - 0.015), (R - 0.012, t / 2), (0.075, t / 2)]
    lathe(g.mat("ko"), prof, n, lambda tt, k, p: c(p), close=True)
    for i in range(10):
        a = TAU * i / 10
        for j in range(3):
            r0, off = 0.12 + 0.10 * j, 0.03 + 0.060 * j
            p0 = np.array([math.cos(a) * r0 - math.sin(a) * off, t / 2 + 0.001, math.sin(a) * r0 + math.cos(a) * off])
            p1 = np.array([math.cos(a) * (R - 0.02) - math.sin(a) * off, t / 2 + 0.001, math.sin(a) * (R - 0.02) + math.cos(a) * off])
            r = math.hypot(p1[0], p1[2])
            p1[0], p1[2] = p1[0] * min(1, (R - 0.015) / r), p1[2] * min(1, (R - 0.015) / r)
            tube(g, [p0, p1], 0.0095, 4, mul(col, 0.42), ry=0.0012, up=(0, 1, 0), caps="flat")
    tube(g.mat("iron"), [(math.cos(q) * (R + 0.003), 0, math.sin(q) * (R + 0.003)) for q in np.linspace(0, TAU, 48, endpoint=False)], 0.006, 5, lambda i, j, p: iron(p, 3), closed=True, ry=0.026, up=(0, 1, 0), square=0.8)


def malom_kerek():
    """The wheel: two rims, sixteen spokes, twenty-four floats; it turns round z."""
    g = Geo()
    R, W = 1.60, 0.84
    tone = lambda p, s=0.0: mix(mul(S(0.36, 0.29, 0.21), 0.82 + 0.3 * fbm((p[0] * 3, p[1] * 3, p[2] * 9), 1.5, s)), mul(MOSS, 0.75), 0.55 * smooth(1.0, 1.55, math.hypot(p[0], p[1])) * smooth(-0.15, 0.35, fbm(p, 2.6, 3)))
    for z in (-W / 2, W / 2):
        for r0, r1, th in ((1.16, 1.36, 0.075),):
            lathe(g.mat("beam"), [(r0, z - th / 2), (r1, z - th / 2), (r1, z + th / 2), (r0, z + th / 2)], 64, lambda t, k, p: mul(tone(p), 0.90 + 0.14 * (int(t / TAU * 8) % 2)), M=FACE_Z, close=True)
        for i in range(8):
            a = TAU * (i + 0.5) / 8
            d = np.array([math.cos(a), math.sin(a), 0])
            q = np.array([0, 0, z])
            beam(g, q + d * 0.10, q + d * 1.24, 0.13, 0.085, np.cross(d, (0, 0, 1)), i, S(0.37, 0.30, 0.215), 2)
            for k in (-0.03, 0.03):       # bolts
                lathe(g.mat("iron"), [(0.0, 0.010), (0.014, 0.008), (0.017, 0.0)], 8, IRON, q + d * (1.26 + k) + (0, 0, math.copysign(0.040, z)), FACE_Z if z > 0 else rot((0, 1, 0), math.pi) @ FACE_Z, close=False)
    n = 24
    for i in range(n):
        a = TAU * i / n
        d, e = np.array([math.cos(a), math.sin(a), 0]), np.array([-math.sin(a), math.cos(a), 0])
        for j in range(2):
            m = d * (1.29 + 0.165 * j)
            beam(g, m - (0, 0, W / 2 + 0.035), m + (0, 0, W / 2 + 0.035), 0.158, 0.030, d, i + j * 40, mul(S(0.36, 0.29, 0.20), 0.9 + 0.2 * math.sin(i * 3.1 + j)), 2)
        for z in (-W / 2 + 0.10, W / 2 - 0.10):
            beam(g, d * 1.20 - e * 0.035 + (0, 0, z), d * R - e * 0.035 + (0, 0, z), 0.060, 0.045, e, i, OAK, 1)
        b = d * 1.17                       # the boards of its sole
        w = TAU * 1.17 / n
        beam(g, b - (0, 0, W / 2 - 0.03), b + (0, 0, W / 2 - 0.03), w - 0.010, 0.026, e, i + 90, mul(OAK, 0.9), 1)
    # the shaft: eight-sided, hooped with iron, its gudgeon in the outer bearing
    lathe(g.mat("beam"), [(0.0, -0.80), (0.115, -0.80), (0.125, -0.76), (0.125, 2.02), (0.0, 2.02)], 8, lambda t, k, p: tone(p, 2), M=FACE_Z, close=False)
    for z in (-0.74, -0.60, 0.62, 0.90, 1.70):
        lathe(g.mat("iron"), [(0.119, z - 0.025), (0.133, z - 0.025), (0.133, z + 0.025), (0.119, z + 0.025)], 24, lambda t, k, p: iron(p, 3), M=FACE_Z, close=True)
    lathe(g, [(0.0, -1.02), (0.034, -1.02), (0.036, -1.00), (0.036, -0.79), (0.0, -0.79)], 14, lambda t, k, p: iron(p, 5), M=FACE_Z, close=False)
    return [build("malom_kerek", g, 42.0)]


WHEEL_AT = (1.78, -0.12, -4.62)           # the middle of the wheel in the mill's own space


def malom_zsilip():
    """The weir under the water's edge, the trough that throws it on the wheel, the gate over it, the outer bearing."""
    g = Geo()
    wx, wy, wz = WHEEL_AT
    wet = lambda p, s=0.0: mix(mul(OAK, 0.78 + 0.3 * fbm((p[0] * 9, p[1] * 2, p[2] * 2), 1.5, s)), mul(MOSS, 0.8), 0.7 * smooth(0.2, -0.9, p[1]) * smooth(-0.2, 0.3, fbm(p, 3, 5)))
    x0 = 0.02
    half = 1.45
    trough = 0.40                          # half its width
    n = 16
    for i in range(n):                    # the planks of the weir, standing
        z = wz - half + 2 * half * (i + 0.5) / n
        top = -0.36 if abs(z - wz) < trough + 0.02 else 0.05 + 0.02 * math.sin(i * 2.1)
        board(g.mat("beam"), (x0, -2.10, z), (x0, top, z), 2 * half / n - 0.008, 0.055, (0, 0, 1), lambda q, x, p: wet(p, i), 0.006, 4, 0.004, i)
    for y in (-0.62, -1.35):
        beam(g, (x0 + 0.075, y, wz - half - 0.12), (x0 + 0.075, y, wz + half + 0.12), 0.16, 0.10, (0, 1, 0), y, mul(OAK, 0.8), 5, 0.01)
    for s in (-1, 1):
        for z, h in ((trough + 0.10, 1.02), (half - 0.02, 0.42)):
            beam(g, (x0 - 0.02, -2.10, wz + s * z), (x0 - 0.02, h, wz + s * z), 0.17, 0.17, (0, 0, 1), s * z, mul(OAK, 0.9), 5, 0.006)
    # the trough: a floor and two sides, dripping
    for i in range(4):
        z = wz - trough + 2 * trough * (i + 0.5) / 4
        beam(g, (x0 - 0.70, -0.335, z), (x0 + 0.20, -0.375, z), 2 * trough / 4 - 0.006, 0.040, (0, 0, 1), i, mul(OAK, 0.85), 3)
    for s in (-1, 1):
        beam(g, (x0 - 0.70, -0.235, wz + s * (trough + 0.02)), (x0 + 0.20, -0.275, wz + s * (trough + 0.02)), 0.24, 0.045, (0, 1, 0), s, mul(OAK, 0.9), 3)
    # the gate, half raised, in its frame; its rack and pin
    beam(g, (x0 - 0.02, 1.00, wz - trough - 0.32), (x0 - 0.02, 1.00, wz + trough + 0.32), 0.17, 0.17, (0, 1, 0), 3, mul(OAK, 0.95), 3)
    for i in range(3):
        beam(g, (x0 - 0.12, 0.02 + 0.17 * i, wz - trough - 0.01), (x0 - 0.12, 0.02 + 0.17 * i, wz + trough + 0.01), 0.165, 0.040, (0, 1, 0), 30 + i, mul(OAK, 0.8), 3)
    beam(g, (x0 - 0.155, 0.0, wz), (x0 - 0.155, 1.42, wz), 0.11, 0.045, (0, 0, 1), 9, mul(OAK, 1.05), 4)
    for i in range(7):
        rod(g.mat("black"), (x0 - 0.180, 0.62 + i * 0.11, wz), (x0 - 0.1775, 0.62 + i * 0.11, wz), 0.016, None, 8, S(0.03, 0.025, 0.02))
    rod(g.mat("iron"), (x0 - 0.26, 1.10, wz), (x0 + 0.06, 1.10, wz), 0.013, None, 8, IRON)
    # a stage of two planks to reach it from the mill's side
    for i in range(2):
        beam(g, (x0 - 0.36 - 0.22 * i, 0.18, wz + 2.05), (x0 - 0.36 - 0.22 * i, 0.16, wz - 0.55), 0.205, 0.045, (1, 0, 0), 50 + i, mul(OAK, 1.1), 4, 0.006)
    for z in (wz + 1.75, wz + 0.60, wz - 0.45):
        beam(g, (x0 - 0.47, -2.0, z), (x0 - 0.47, 0.14, z), 0.12, 0.12, (1, 0, 0), z, mul(OAK, 0.85), 3)
    # the outer bearing: two posts with a block between them
    zb = wz - 0.90
    for s in (-1, 1):
        beam(g, (wx + s * 0.20, -2.30, zb), (wx + s * 0.15, wy + 0.26, zb), 0.17, 0.17, (0, 0, 1), s, mul(OAK, 0.85), 5, 0.008)
    beam(g, (wx - 0.42, wy - 0.14, zb), (wx + 0.42, wy - 0.14, zb), 0.17, 0.20, (0, 1, 0), 4, mul(OAK, 0.95), 2)
    beam(g, (wx - 0.30, wy + 0.13, zb), (wx + 0.30, wy + 0.13, zb), 0.12, 0.20, (0, 1, 0), 5, mul(OAK, 0.95), 2)
    # the collar where the shaft goes through the wall
    s0 = len(g.v)
    lathe(g.mat("beam"), [(0.150, -0.05), (0.235, -0.05), (0.235, 0.05), (0.150, 0.05)], 8, lambda t, k, p: mul(OAK, 0.9), M=FACE_Z, close=True)
    g.move(np.eye(3), (wx, wy, -HZ - 0.02), s0)
    return [build("malom_zsilip", g, 45.0)]


def malomko():
    """Inside the mill: the stones in their tub on a stand, the hopper over them, the great wheel's shaft, a sack under the spout.
    Its back against the wall (z = 0)."""
    g = Geo()
    zc = 0.72
    pine = lambda s: wood_tone(PALE, s)
    H = 0.62
    for sx in (-1, 1):
        for z in (0.16, 1.28):
            beam(g, (sx * 0.62, 0, z), (sx * 0.62, H, z), 0.13, 0.13, (1, 0, 0), sx + z, S(0.50, 0.40, 0.28), 3, mat="wood")
        beam(g, (sx * 0.62, H - 0.07, 0.10), (sx * 0.62, H - 0.07, 1.34), 0.13, 0.10, (0, 1, 0), sx, S(0.50, 0.40, 0.28), 3, mat="wood")
    for i in range(8):
        z = 0.10 + 1.24 * (i + 0.5) / 8
        beam(g, (-0.70, H + 0.016, z), (0.70, H + 0.016, z), 0.150, 0.034, (0, 0, 1), i, S(0.56, 0.44, 0.30), 3, mat="wood")
    y = H + 0.034
    s0 = len(g.v)
    millstone(g, 0.45, 0.13)
    g.move(np.eye(3), (0, y + 0.066, zc), s0)
    s0 = len(g.v)
    millstone(g, 0.44, 0.13)
    g.move(np.eye(3), (0, y + 0.205, zc), s0)
    # the tub: staves and two hoops, its front left off to show the stones
    n = 26
    for i in range(n):
        a = math.pi * 0.5 + TAU * (i + 0.5) / n
        if abs((a - math.pi / 2 + math.pi) % TAU - math.pi) < 0.55:
            continue
        d = np.array([math.cos(a), 0, math.sin(a)])
        q = np.array([0, 0, zc]) + d * 0.545
        beam(g, q + (0, y, 0), q + (0, y + 0.33, 0), TAU * 0.545 / n - 0.005, 0.024, np.cross(d, (0, 1, 0)), i, S(0.58, 0.45, 0.30), 1, mat="wood")
    arc = lambda r, yy: [(math.cos(a) * r, yy, zc + math.sin(a) * r) for a in np.linspace(math.pi / 2 + 0.56, math.pi / 2 + TAU - 0.56, 40)]
    for yy in (y + 0.07, y + 0.25):
        tube(g.mat("iron"), arc(0.560, yy), 0.004, 5, lambda i, j, p: iron(p, 2), ry=0.016, up=(0, 1, 0), square=0.8)
    # the hopper on its horse
    for sx in (-1, 1):
        for sz in (-1, 1):
            beam(g, (sx * 0.40, y, zc + sz * 0.36), (sx * 0.26, y + 0.62, zc + sz * 0.24), 0.050, 0.045, (1, 0, 0), sx + sz * 2, S(0.54, 0.42, 0.28), 2, mat="wood")
    top, low = y + 0.92, y + 0.46
    for d, u in (((0, 0, 1), (1, 0, 0)), ((0, 0, -1), (1, 0, 0)), ((1, 0, 0), (0, 0, 1)), ((-1, 0, 0), (0, 0, 1))):
        d, u = np.array(d, float), np.array(u, float)
        c = np.array([0, 0, zc])
        q = [c + d * 0.34 - u * 0.34 + (0, top, 0), c + d * 0.34 + u * 0.34 + (0, top, 0), c + d * 0.09 + u * 0.09 + (0, low, 0), c + d * 0.09 - u * 0.09 + (0, low, 0)]
        for k, sg in ((1.0, 1), (0.95, -1)):
            f0 = len(g.f)
            v = [g.vert(c + (p - c) * (k, 1, k), mul(S(0.60, 0.47, 0.31), (0.9 if sg > 0 else 0.7) + 0.2 * fbm(p, 6, 2))) for p in q]
            g.mat("wood").face(v, [(0, 0), (0.7, 0), (0.45, 0.5), (0.25, 0.5)])
            g.turn(f0, d * sg)
    lathe(g.mat("clay"), [(0.0, 0.035), (0.20, 0.0), (0.295, -0.02)], 20, lambda t, k, p: mul(S(0.80, 0.62, 0.32), 0.9 + 0.25 * fbm(p, 50, 2)), (0, top - 0.07, zc), close=False)
    # the spout and the sack under it
    for s in (-1, 1):
        beam(g, (s * 0.085, y + 0.05, zc + 0.50), (s * 0.085, y - 0.22, zc + 0.80), 0.10, 0.018, (0, 1, 0), s, S(0.58, 0.45, 0.30), 1, mat="wood")
    beam(g, (0, y + 0.01, zc + 0.50), (0, y - 0.26, zc + 0.80), 0.165, 0.018, (1, 0, 0), 4, S(0.58, 0.45, 0.30), 1, mat="wood")
    fl = S(0.90, 0.86, 0.76)
    lathe(g.mat("canvas"), [(0.0, 0.0), (0.10, 0.0), (0.150, 0.010), (0.165, 0.07), (0.168, 0.20), (0.160, 0.29), (0.172, 0.33), (0.182, 0.315), (0.176, 0.335), (0.150, 0.33), (0.148, 0.27)], 32, lambda t, k, p: mul(fl, 0.84 + 0.2 * fbm(p, 6, 9)), (0, 0, zc + 0.84), rmod=lambda t, j: 0.008 * math.sin(t * 5 + j), close=False)
    lathe(g.mat("card"), [(0.152, 0.27), (0.08, 0.30), (0.0, 0.325)], 22, S(0.95, 0.93, 0.87), (0, 0, zc + 0.84), close=False)
    # the upright shaft and the lantern pinion that drives the runner
    rod(g.mat("iron"), (0, 0.02, zc), (0, H, zc), 0.028, None, 12, lambda *a: iron(a[-1], 3))
    for yy in (0.18, 0.40):
        lathe(g.mat("wood"), [(0.03, -0.018), (0.145, -0.018), (0.145, 0.018), (0.03, 0.018)], 24, S(0.50, 0.38, 0.25), (0, yy, zc), close=True)
    for i in range(10):
        a = TAU * i / 10
        rod(g, (math.cos(a) * 0.118, 0.19, zc + math.sin(a) * 0.118), (math.cos(a) * 0.118, 0.39, zc + math.sin(a) * 0.118), 0.013, None, 7, S(0.56, 0.43, 0.29))
    return [build("malomko", g, 45.0)]


# ------------------------------------------------------------------ the railway

GAUGE = 0.76
DECK = 0.46                                # the handcar's floor over the rails
PIVOT = 1.12
RUST = S(0.50, 0.19, 0.10)
OCHRE = S(0.78, 0.55, 0.16)


def hajtany():
    out = []
    g = Geo()
    W, L = 1.16, 2.40
    red = lambda q, x, p: worn(mul(S(0.56, 0.16, 0.10), 0.9 + 0.2 * fbm(p, 6, 2)), 0.40)
    rnd = np.random.default_rng(4)
    # the frame
    for x in (-0.30, 0.30):
        board(g.mat("deszka"), (x, DECK - 0.085, -L / 2 + 0.04), (x, DECK - 0.085, L / 2 - 0.04), 0.115, 0.085, (0, 1, 0), red, 0.006, 6, 0.003, x)
    for z in (-L / 2 + 0.05, -0.36, 0.36, L / 2 - 0.05):
        board(g.mat("deszka"), (-W / 2 + 0.03, DECK - 0.085, z), (W / 2 - 0.03, DECK - 0.085, z), 0.105, 0.075, (0, 1, 0), red, 0.006, 3, 0.003, z)
    n = 15
    for i in range(n):                    # the floor
        z = -L / 2 + L * (i + 0.5) / n
        tone = mul(mix(S(0.55, 0.44, 0.32), S(0.44, 0.39, 0.33), rnd.random()), rnd.uniform(0.85, 1.1))
        board(g.mat("beam"), (-W / 2, DECK - 0.014, z), (W / 2, DECK - 0.014, z), L / n - 0.007, 0.030, (0, 0, 1), lambda q, x, p, t=tone: mul(t, (0.85 + 0.25 * fbm((p[0], p[1], p[2] * 12), 1.6, 3)) * (1 + 0.15 * smooth(0.35, 0.0, abs(p[0])))), 0.004, 3, 0.002, i)
        for x in (-0.30, 0.30):
            lathe(g.mat("iron"), [(0.0, 0.004), (0.007, 0.003), (0.009, 0.0)], 7, IRON, (x, DECK + 0.001, z), close=False)
    # axle boxes and their springs
    for x in (-1, 1):
        for z in (-0.62, 0.62):
            box(g.mat("iron"), (x * 0.300, 0.215, z), (0.075, 0.150, 0.120), 0.010, None, lambda l, p: iron(p, 4))
            for k in range(3):
                tube(g.mat("black"), [(x * 0.300, 0.330 - 0.012 * k, z - 0.17 + 0.03 * k), (x * 0.300, 0.300 - 0.012 * k, z), (x * 0.300, 0.330 - 0.012 * k, z + 0.17 - 0.03 * k)], 0.018, 6, S(0.07, 0.065, 0.06), ry=0.005, up=(0, 1, 0), square=0.7, caps="flat")
    # the trestle the beam rocks on
    for x in (-1, 1):
        for s in (-1, 1):
            board(g.mat("deszka"), (x * 0.135, DECK, s * 0.33), (x * 0.095, PIVOT + 0.035, s * 0.045), 0.085, 0.045, (0, 0, 1), red, 0.006, 3, 0.002, x + s)
        board(g.mat("deszka"), (x * 0.121, DECK + 0.23, -0.20), (x * 0.121, DECK + 0.23, 0.20), 0.080, 0.030, (0, 1, 0), red, 0.005, 2, 0.0, x)
        box(g.mat("iron"), (x * 0.098, PIVOT, 0), (0.050, 0.110, 0.110), 0.012, None, lambda l, p: iron(p, 6))
    rod(g.mat("steel"), (-0.155, PIVOT, 0), (0.155, PIVOT, 0), 0.0185, None, 14, S(0.60, 0.59, 0.56), 0.003)
    # the case over the gears is only a guard: a strip of sheet iron on two stays
    box(g.mat("iron"), (0.0, DECK + 0.004, 0.26), (0.24, 0.008, 0.40), 0.003, None, lambda l, p: iron(p, 8))
    # the brake's pedal, a lantern on its iron, a crowbar and a coil of rope strapped on
    rod(g.mat("iron"), (0.36, DECK, -0.30), (0.36, DECK + 0.16, -0.38), 0.011, None, 8, IRON)
    box(g, (0.36, DECK + 0.165, -0.385), (0.090, 0.014, 0.110), 0.004, rot((1, 0, 0), 0.4), lambda l, p: iron(p, 2))
    for z, s in ((-L / 2 + 0.02, -1), (L / 2 - 0.02, 1)):
        rod(g.mat("iron"), (-0.46, DECK, z), (-0.46, DECK + 0.33, z), 0.0095, None, 8, IRON)
        lathe(g.mat("painted_steel"), [(0.0, 0.0), (0.045, 0.0), (0.047, 0.006), (0.047, 0.10), (0.040, 0.112), (0.022, 0.135), (0.022, 0.15), (0.0, 0.156)], 20, S(0.09, 0.10, 0.10), (-0.46, DECK + 0.33, z), close=False)
        M = FACE_Z if s > 0 else rot((0, 1, 0), math.pi) @ FACE_Z
        lathe(g.mat("steel"), [(0.027, 0.0), (0.033, 0.006), (0.025, 0.010)], 20, BRASS, (-0.46, DECK + 0.385, z + s * 0.044), M, close=False)
        lathe(g.mat("lens"), [(0.026, 0.004), (0.014, 0.011), (0.0, 0.013)], 18, (0.95, 0.90, 0.72, 0.5), (-0.46, DECK + 0.385, z + s * 0.044), M, close=False)
    tube(g.mat("canvas"), [(0.43 + 0.085 * math.cos(t), DECK + 0.018 + 0.011 * (t / TAU), 0.05 + 0.085 * math.sin(t)) for t in np.linspace(0, TAU * 3.4, 80)], 0.012, 7, lambda i, j, p: mul(S(0.66, 0.54, 0.36), 0.82 + 0.25 * ((i + j) % 2)))
    out.append(build("hajtany", g, 45.0))
    # the beam: iron-shod ash with a cross handle at either end
    g = Geo()
    A = 0.60
    board(g.mat("wood"), (0, 0, -A), (0, 0, A), 0.105, 0.070, (0, 1, 0), wood_tone(S(0.60, 0.46, 0.30), 2), 0.010, 6, 0.0, 1.0)
    for z in (-A + 0.04, -0.075, 0.075, A - 0.04, 0.26):
        box(g.mat("iron"), (0, 0, z), (0.078, 0.112, 0.045), 0.005, None, lambda l, p: iron(p, 3))
    for s in (-1, 1):
        turned(g.mat("wood"), (-0.44, 0.0, s * A), (0.44, 0.0, s * A), [(0, 0.012), (0.02, 0.0205), (0.30, 0.0215), (0.42, 0.0190), (0.50, 0.026), (0.58, 0.0190), (0.70, 0.0215), (0.98, 0.0205), (1, 0.012)], 14, lambda t, k, p: mul(S(0.66, 0.52, 0.35), 0.92 + 0.15 * fbm(p, 14, 2)))
    lathe(g.mat("iron"), [(0.020, -0.062), (0.055, -0.060), (0.058, 0.0), (0.055, 0.060), (0.020, 0.062)], 20, lambda t, k, p: iron(p, 5), M=rot((0, 0, 1), math.pi / 2), close=False)
    out.append(build("hajtany_kar", g, 45.0))
    g = Geo()                              # hangs from the beam down to the crank, 0.82 long
    tube(g.mat("iron"), [(0, 0, 0), (0, -0.41, 0), (0, -0.82, 0)], [0.013, 0.017, 0.013], 10, lambda i, j, p: iron(p, 2))
    for y in (0.0, -0.82):
        lathe(g.mat("steel"), [(0.012, -0.022), (0.032, -0.022), (0.032, 0.022), (0.012, 0.022)], 18, S(0.50, 0.48, 0.45), (0, y, 0), rot((0, 0, 1), math.pi / 2), close=True)
    out.append(build("hajtany_rud", g, 45.0))
    g = Geo()                              # turns round x; its pin is 0.093 from the middle, at -y
    prof = [(0.018, -0.016), (0.150, -0.016), (0.150, 0.016), (0.018, 0.016)]
    lathe(g.mat("iron"), prof, 48, lambda t, k, p: iron(p, 3), M=rot((0, 0, 1), math.pi / 2), rmod=lambda t, k: (0.012 if math.sin(t * 24) > 0 else 0.0) if k in (1, 2) else 0.0, close=True)
    for i in range(5):
        a = TAU * i / 5 + 0.3
        lathe(g.mat("black"), [(0.0, 0.0), (0.024, 0.0)], 12, S(0.03, 0.03, 0.03), (0.0168, math.cos(a) * 0.088, math.sin(a) * 0.088), rot((0, 0, 1), -math.pi / 2), close=False)
    rod(g.mat("steel"), (-0.05, -0.093, 0), (0.03, -0.093, 0), 0.0115, None, 12, S(0.60, 0.59, 0.56))
    out.append(build("hajtany_fogas", g, 45.0))
    # a pair of wheels on their axle: cast, six spokes, flanges inside
    g = Geo()
    for s in (-1, 1):
        x = s * GAUGE / 2
        M = rot((0, 0, 1), math.pi / 2)
        lathe(g.mat("iron"), [(0.155, -0.035), (0.186, -0.035), (0.190, 0.0), (0.190, 0.028), (0.205, 0.034), (0.207, 0.044), (0.165, 0.044), (0.155, 0.020)], 44, lambda t, k, p: S(0.52, 0.50, 0.47) if k in (1, 2, 3) else iron(p, 3), (x, 0, 0), M if s > 0 else rot((0, 0, 1), -math.pi / 2), close=True)
        lathe(g, [(0.018, -0.045), (0.042, -0.045), (0.046, 0.0), (0.042, 0.045), (0.018, 0.045)], 20, lambda t, k, p: iron(p, 4), (x, 0, 0), M, close=False)
        for i in range(6):
            a = TAU * i / 6
            d = np.array([0, math.cos(a), math.sin(a)])
            tube(g, [np.array([x, 0, 0]) + d * 0.036, np.array([x + s * 0.008, 0, 0]) + d * 0.10, np.array([x, 0, 0]) + d * 0.160], [0.019, 0.014, 0.018], 8, lambda i_, j, p: iron(p, 5), ry=[0.011, 0.009, 0.011], up=(1, 0, 0))
    rod(g.mat("steel"), (-GAUGE / 2 - 0.05, 0, 0), (GAUGE / 2 + 0.05, 0, 0), 0.0195, None, 14, S(0.46, 0.43, 0.40), 0.003)
    out.append(build("hajtany_kerek", g, 45.0))
    return out


def palya():
    """Sleepers, the buffer at the end of the line, planks where the road crosses, the platform."""
    out = []
    g = Geo()
    W, D = 1.30, 0.175
    beam(g, (-W / 2, -0.062, 0), (W / 2, -0.062, 0), D, 0.115, (0, 0, 1), 3, S(0.27, 0.215, 0.165), 6, 0.004)
    for s in (-1, 1):
        x = s * (GAUGE / 2 + 0.022)
        box(g.mat("iron"), (x, 0.002, 0), (0.160, 0.012, 0.120), 0.003, None, lambda l, p: mix(iron(p, 3), RUST, 0.6))
        for k in (-1, 1):
            box(g, (x + k * 0.042, 0.018, 0.032 * k), (0.022, 0.024, 0.026), 0.005, rot((0, 0, 1), -0.25 * k), lambda l, p: mix(iron(p, 5), RUST, 0.5))
    out.append(build("talpfa", g, 45.0))
    # the buffer: two bent rails and a beam painted red and white
    g = Geo()
    for s in (-1, 1):
        x = s * GAUGE / 2
        P = spline([(x, 0.03, -1.25), (x, 0.06, -0.70), (x, 0.34, -0.22), (x, 0.80, 0.0)], 18)
        tube(g.mat("iron"), P, 0.030, 8, lambda i, j, p: mix(iron(p, 3), RUST, 0.6), ry=0.045, up=(1, 0, 0), square=0.5)
        beam(g, (x, 0.0, 0.85), (x, 0.66, 0.05), 0.14, 0.14, (1, 0, 0), s, OAK, 3)
    board(g.mat("deszka"), (-0.72, 0.78, -0.03), (0.72, 0.78, -0.03), 0.24, 0.11, (0, 1, 0), lambda q, x, p: worn(S(0.72, 0.14, 0.09) if int((p[0] + 5) / 0.24) % 2 else S(0.88, 0.86, 0.80), 0.45), 0.008, 12, 0.0, 2)
    for s in (-1, 1):
        lathe(g.mat("iron"), [(0.0, -0.03), (0.040, -0.03), (0.036, 0.04), (0.095, 0.055), (0.095, 0.070), (0.0, 0.080)], 24, lambda t, k, p: iron(p, 3), (s * 0.40, 0.78, -0.085), rot((0, 1, 0), math.pi) @ FACE_Z, close=False)
    out.append(build("utkozo", g, 45.0))
    # the crossing: three planks between the rails, two on either side; 3 m of it
    g = Geo()
    rnd = np.random.default_rng(6)
    for x, w in ((-0.86, 0.30), (-0.555, 0.28), (-0.21, 0.195), (0.0, 0.205), (0.21, 0.195), (0.555, 0.28), (0.86, 0.30)):
        z = -1.60
        while z < 1.55:
            e = min(z + rnd.uniform(1.2, 1.9), 1.60)
            if 1.60 - e < 0.5:
                e = 1.60
            tone = mul(S(0.34, 0.285, 0.225), rnd.uniform(0.85, 1.15))
            board(g.mat("beam"), (x, 0.082, z + 0.004), (x, 0.082, e - 0.004), w - 0.012, 0.075, (1, 0, 0), lambda q, a, p, t=tone: mul(t, 0.85 + 0.3 * fbm((p[0] * 9, p[1], p[2]), 1.6, 3)), 0.007, 3, 0.004, x + z)
            z = e
    out.append(build("atjaro", g, 45.0))
    # the platform: 10.4 m long, 2.75 deep, stone edge, bricks laid flat; its top is y = 0
    g = Geo()
    L, D = 10.4, 2.75
    x = -L / 2
    while x < L / 2 - 0.01:
        w = min(rnd.uniform(0.75, 1.15), L / 2 - x)
        w = L / 2 - x if L / 2 - x - w < 0.4 else w
        tone = mul(LIMESTONE, rnd.uniform(0.92, 1.1))
        box(g.mat("ko"), (x + w / 2, -0.16, D - 0.17), (w - 0.010, 0.32, 0.34), 0.020, None, lambda l, p, tone=tone: mix(mul(tone, 0.9 + 0.18 * fbm(p, 4, 3)), LICHEN, 0.4 * smooth(0.0, 0.5, fbm(p, 1.6, 4.0))))
        x += w
    for s in (-1, 1):
        for i in range(3):
            tone = mul(LIMESTONE, rnd.uniform(0.92, 1.1))
            z = 0.40 + i * 0.80
            box(g.mat("ko"), (s * (L / 2 - 0.14), -0.16, z), (0.28, 0.32, 0.79), 0.020, None, lambda l, p, tone=tone: mix(mul(tone, 0.9 + 0.18 * fbm(p, 4, 3)), LICHEN, 0.4 * smooth(0.0, 0.5, fbm(p, 1.6, 4.0))))
    bw, bd = 0.232, 0.116
    nz, nx = int((D - 0.36) / bd), int((L - 0.56) / bw)
    cell = [[None] * (nx + 1) for _ in range(nz)]
    for j in range(nz):
        z = 0.01 + bd * (j + 0.5)
        for i in range(nx + 1):
            xm = -L / 2 + 0.28 + bw * (i + (0.5 if j % 2 else 0.0))
            a, b = max(xm - bw / 2, -L / 2 + 0.28), min(xm + bw / 2, L / 2 - 0.28)
            if b - a < 0.04:
                continue
            h = -0.004 + rnd.normal(0, 0.0025) - 0.012 * smooth(0.5, 0.0, abs(z - 1.2)) * 0
            c = mul(mix(S(0.50, 0.27, 0.19), S(0.40, 0.24, 0.19), rnd.random()), rnd.uniform(0.75, 1.10))
            q = [(a + 0.004, h, z - bd / 2 + 0.004), (b - 0.004, h, z - bd / 2 + 0.004), (b - 0.004, h, z + bd / 2 - 0.004), (a + 0.004, h, z + bd / 2 - 0.004)]
            f0 = len(g.f)
            g.mat("cserep").face([g.vert(p, mix(mul(c, 0.9 + 0.2 * fbm(p, 6, 2)), MOSS, 0.35 * smooth(0.1, 0.5, fbm(p, 1.0, 8)))) for p in q], [(p[0], p[2]) for p in q])
            g.turn(f0, (0, 1, 0))
    f0 = len(g.f)
    q = [(-L / 2 + 0.1, -0.012, 0.0), (L / 2 - 0.1, -0.012, 0.0), (L / 2 - 0.1, -0.012, D - 0.1), (-L / 2 + 0.1, -0.012, D - 0.1)]
    g.mat("fold").face([g.vert(p, S(0.42, 0.36, 0.28)) for p in q], [(p[0], p[2]) for p in q])
    g.turn(f0, (0, 1, 0))
    out.append(build("peron", g, 45.0))
    return out


# ------------------------------------------------------------------ the boat

def csonak():
    """Clinker built: five planks a side, thwarts, rowlocks. The rower sits on the middle thwart facing the bow (-z) and pushes the oars, as fishermen do who want to see where they go."""
    g = Geo()
    # stations: z, half beam at the gunwale, half width of the floor, keel, sheer
    St = [(-1.72, 0.030, 0.012, 0.10, 0.500), (-1.45, 0.215, 0.090, -0.015, 0.445), (-1.0, 0.420, 0.225, -0.085, 0.385), (-0.4, 0.560, 0.320, -0.110, 0.345), (0.2, 0.600, 0.350, -0.112, 0.335), (0.8, 0.575, 0.330, -0.105, 0.350), (1.25, 0.500, 0.270, -0.080, 0.375), (1.55, 0.430, 0.215, -0.050, 0.400)]
    Z = np.linspace(St[0][0], St[-1][0], 30)
    f = [np.interp(Z, [s[0] for s in St], [s[k] for s in St]) for k in range(1, 5)]
    white, green, inside = S(0.86, 0.85, 0.79), S(0.13, 0.30, 0.24), S(0.60, 0.46, 0.30)

    def side(i, t):
        """A point of the hull at station i, t of the way from the keel to the gunwale."""
        w, b, k, h = (f[q][i] for q in range(4))
        P = [np.array([0.0, k]), np.array([b * 0.75, k + 0.030]), np.array([(b + w) / 2 * 1.04, k + (h - k) * 0.36]), np.array([w * 0.985, k + (h - k) * 0.72]), np.array([w, h])]
        n = len(P) - 1
        u = min(t * n, n - 1e-6)
        j = int(u)
        a, b_, c, d = P[max(j - 1, 0)], P[j], P[j + 1], P[min(j + 2, n)]
        s = u - j
        return 0.5 * ((2 * b_) + (-a + c) * s + (2 * a - 5 * b_ + 4 * c - d) * s * s + (-a + 3 * b_ - 3 * c + d) * s ** 3)
    n = 6
    for sx in (-1, 1):
        for k in range(n):                # every plank laps over the one below it
            t0, t1 = k / n, min(1.0, (k + 1) / n + 0.022)
            rows_o, rows_i = [], []
            for i, z in enumerate(Z):
                o, q = [], []
                for j in range(4):
                    t = t0 + (t1 - t0) * j / 3
                    p = side(i, t)
                    e = side(i, min(1, t + 0.02)) - side(i, max(0, t - 0.02))
                    nn = np.array([e[1], -e[0]]) / max(1e-6, np.linalg.norm(e))
                    lap = 0.012 * (1 - j / 3)          # its foot stands out
                    p1, p2 = p + nn * (0.004 + lap), p - nn * 0.008
                    o.append((sx * max(p1[0], 0.0), p1[1], z))
                    q.append((sx * max(p2[0], 0.0), p2[1], z))
                rows_o.append(o)
                rows_i.append(q)
            out_col = green if k == n - 1 else white

            def c_out(p, i, j, out_col=out_col):
                c = worn(mul(out_col, 0.95 + 0.08 * fbm(p, 4, 2)), 0.30 + 0.25 * smooth(0.05, -0.05, p[1]))
                return mix(c, mul(MOSS, 0.6), 0.55 * smooth(0.02, -0.06, p[1])) if len(c) < 4 else (*mix(c[:3], mul(MOSS, 0.6), 0.55 * smooth(0.02, -0.06, p[1])), c[3])
            for rows, sg, cc, m in ((rows_o, 1, c_out, "deszka"), (rows_i, -1, lambda p, i, j: mul(inside, 0.80 + 0.28 * fbm((p[0] * 9, p[1] * 9, p[2]), 1.6, 3)), "wood")):
                f0 = len(g.f)
                loft(g.mat(m), rows, cc, closed=False, uv=lambda i, j: (Z[i], j * 0.04 + k * 0.11))
                g.turn(f0, lambda q, sg=sg, sx=sx: np.array([sx * 1.0, -0.35, 0.0]) * sg)
            f0 = len(g.f)                 # and its lower edge
            loft(g.mat("deszka"), [[a[0], b[0]] for a, b in zip(rows_o, rows_i)], mul(out_col, 0.6), closed=False)
            g.turn(f0, (0, -1, 0))
    # the transom, stem, keel
    i = len(Z) - 1
    tr = [side(i, t) for t in np.linspace(0, 1, 14)]
    poly = [(float(x), float(y)) for x, y in tr] + [(0.0, float(tr[-1][1]) + 0.045)] + [(-float(x), float(y)) for x, y in tr[::-1][:-1]]
    s0 = len(g.v)
    slab(g.mat("wood"), poly, -0.012, 0.018, lambda p: mul(S(0.52, 0.33, 0.19), 0.9 + 0.2 * fbm((p[0] * 2, p[1] * 12, 0), 1.6, 3)), 0.005)
    g.move(np.eye(3), (0, 0, Z[-1]), s0)
    tube(g.mat("wood"), spline([(0, 0.560, -1.80), (0, 0.33, -1.785), (0, 0.10, -1.70), (0, -0.06, -1.46), (0, -0.115, -1.0)], 20), 0.026, 8, mul(OAK, 1.2), ry=0.035, up=(1, 0, 0), square=0.6, caps="flat")
    beam(g, (0, -0.130, -1.02), (0, -0.130, 1.30), 0.045, 0.050, (1, 0, 0), 4, OAK, 8, mat="wood")
    # gunwales, ribs
    for sx in (-1, 1):
        G = [(sx * (f[0][q] + 0.008), f[3][q] + 0.008, Z[q]) for q in range(len(Z))]
        tube(g.mat("wood"), G, 0.021, 8, lambda i, j, p: mul(S(0.56, 0.37, 0.21), 0.9 + 0.2 * fbm(p, 6, 2)), ry=0.016, up=(0, 1, 0), square=0.4, caps="flat")
        for z in np.arange(-1.30, 1.45, 0.28):
            q = int(np.argmin(np.abs(Z - z)))
            P = [np.array([sx * max(0, side(q, t)[0] - 0.018), side(q, t)[1] + 0.016, Z[q]]) for t in np.linspace(0.10, 0.96, 9)]
            tube(g, P, 0.012, 6, mul(inside, 0.82), ry=0.011, square=0.6, caps="flat")
    # bottom boards, thwarts with their knees
    for x in (-0.20, -0.068, 0.068, 0.20):
        L0 = 1.05 if abs(x) < 0.1 else 0.85
        beam(g, (x, 0.012, -L0), (x, 0.012, 1.25), 0.122, 0.016, (1, 0, 0), x, S(0.58, 0.46, 0.32), 6, mat="wood")
    for z, d, y in ((-0.98, 0.22, 0.215), (0.06, 0.25, 0.215)):
        w = float(np.interp(z, Z, f[0])) - 0.022
        beam(g, (-w, y, z), (w, y, z), d, 0.028, (0, 0, 1), z, S(0.62, 0.45, 0.28), 4, mat="wood")
        for s in (-1, 1):
            tube(g.mat("wood"), spline([(s * (w - 0.17), y + 0.024, z), (s * (w - 0.04), y + 0.030, z), (s * (w - 0.004), y + 0.095, z)], 8), 0.013, 7, mul(OAK, 1.3), ry=0.020, up=(0, 0, 1))
    w = float(np.interp(1.28, Z, f[0])) - 0.02
    for zz in (1.13, 1.27, 1.41):          # the stern bench
        ww = float(np.interp(zz, Z, f[0])) - 0.022
        beam(g, (-ww, 0.225, zz), (ww, 0.225, zz), 0.132, 0.026, (0, 0, 1), zz, S(0.62, 0.45, 0.28), 4, mat="wood")
    # rowlocks, a ring at the bow with the painter
    for s in (-1, 1):
        x, y, zr = s * 0.578, 0.352, -0.30
        box(g.mat("wood"), (x, y + 0.012, zr), (0.048, 0.030, 0.17), 0.006, None, mul(OAK, 1.3))
        rod(g.mat("iron"), (x, y + 0.02, zr), (x, y + 0.055, zr), 0.0085, None, 8, S(0.34, 0.32, 0.30))
        tube(g, spline([(x, y + 0.115, zr - 0.038), (x, y + 0.075, zr - 0.034), (x, y + 0.055, zr), (x, y + 0.075, zr + 0.034), (x, y + 0.115, zr + 0.038)], 14), 0.0070, 7, S(0.36, 0.34, 0.31))
    tube(g.mat("iron"), [(math.cos(t) * 0.030, 0.36 + math.sin(t) * 0.030, -1.815) for t in np.linspace(0, TAU, 16, endpoint=False)], 0.0055, 6, IRON, closed=True)
    tube(g.mat("canvas"), [(0.10 * math.cos(t) * (1 - t / 40), 0.036 + 0.004 * t / TAU, -1.15 + 0.10 * math.sin(t) * (1 - t / 40)) for t in np.linspace(0, TAU * 3, 60)], 0.0095, 6, lambda i, j, p: mul(S(0.70, 0.60, 0.42), 0.82 + 0.25 * ((i + j) % 2)))
    # a tin for bailing, a cushion on the stern bench
    lathe(g.mat("painted_steel"), [(0.0, 0.0), (0.050, 0.0), (0.054, 0.004), (0.056, 0.095), (0.053, 0.095), (0.050, 0.006), (0.0, 0.006)], 22, worn(S(0.24, 0.38, 0.52), 0.5), (0.24, 0.024, 0.86), close=False)
    from soft import cushion
    for sx, cl in ((-0.21, S(0.62, 0.20, 0.15)), (0.21, S(0.22, 0.32, 0.46))):
        cushion(g, 0.33, 0.30, 0.045, cl, S(0.90, 0.87, 0.78), (sx, 0.262, 1.27), None, 0.014, [(0, 0)], 3 + sx, step=0.05)
    out = [build("csonak", g, 48.0)]
    # an oar: along x from the rowlock, its handle at -x (inboard), the blade at +x
    g = Geo()
    c = lambda t, k, p: mul(S(0.72, 0.57, 0.39), 0.92 + 0.15 * fbm(p, 8, 3))
    turned(g.mat("wood"), (-0.60, 0, 0), (1.10, 0, 0), [(0, 0.012), (0.01, 0.0165), (0.08, 0.0165), (0.09, 0.022), (0.32, 0.023), (0.45, 0.021), (1.0, 0.016)], 12, c)
    lathe(g.mat("leather"), [(0.0245, -0.07), (0.0265, -0.066), (0.0265, 0.066), (0.0245, 0.07)], 16, S(0.34, 0.20, 0.11), M=rot((0, 0, 1), -math.pi / 2), close=False)
    lathe(g, [(0.023, -0.082), (0.040, -0.080), (0.040, -0.066), (0.023, -0.064)], 16, S(0.28, 0.16, 0.09), M=rot((0, 0, 1), -math.pi / 2), close=True)
    s0 = len(g.v)
    slab(g.mat("deszka"), [(1.05, -0.016), (1.16, -0.042), (1.30, -0.060), (1.52, -0.062), (1.555, -0.045), (1.555, 0.045), (1.52, 0.062), (1.30, 0.060), (1.16, 0.042), (1.05, 0.016)], -0.0075, 0.0075, lambda p: worn(S(0.62, 0.17, 0.12) if 1.38 < p[0] < 1.45 else S(0.88, 0.86, 0.79), 0.4), 0.004)
    out.append(build("evezo", g, 48.0))
    return out


# ------------------------------------------------------------------ what is lost, and what is carried

def holmi():
    out = []
    add = lambda n, g, a=45.0: out.append(build(n, g, a))
    # the beekeeper's smoker
    g = Geo()
    tin = lambda t, k, p: mul(S(0.62, 0.62, 0.60), 0.85 + 0.25 * fbm(p, 20, 2))
    lathe(g.mat("steel"), [(0.0, 0.0), (0.050, 0.0), (0.052, 0.004), (0.052, 0.135), (0.056, 0.138), (0.056, 0.150), (0.044, 0.172), (0.024, 0.205), (0.017, 0.232), (0.014, 0.232), (0.020, 0.204), (0.0, 0.190)], 28, tin, close=False)
    for y in (0.03, 0.06, 0.09, 0.12):
        tube(g, [(math.cos(t) * 0.0535, y, math.sin(t) * 0.0535) for t in np.linspace(0, TAU, 28, endpoint=False)], 0.0028, 5, S(0.52, 0.52, 0.50), closed=True)
    for z in (-0.066, -0.120):
        box(g.mat("wood"), (0, 0.085, z), (0.092, 0.130, 0.010), 0.004, None, mul(PALE, 0.95))
    for i in range(4):
        box(g.mat("leather"), (0, 0.085, -0.078 - i * 0.0105), (0.086 - 0.010 * (i % 2), 0.122 - 0.010 * (i % 2), 0.0095), 0.003, None, mul(S(0.42, 0.22, 0.12), 1.0 - 0.15 * (i % 2)))
    tube(g.mat("steel"), spline([(0.0, 0.142, 0.050), (0, 0.165, 0.080), (0, 0.10, 0.095), (0, 0.035, 0.080), (0, 0.030, 0.052)], 16), 0.0038, 6, S(0.60, 0.60, 0.58))
    add("t_fustolo", g)
    # a parcel in brown paper
    g = Geo()
    box(g.mat("card"), (0, 0.075, 0), (0.30, 0.150, 0.215), 0.008, None, lambda l, p: mul(S(0.66, 0.50, 0.32), 0.92 + 0.12 * fbm(p, 9, 2)))
    for a, b in (((0.302, 0.152, 0.008), 0), ((0.008, 0.152, 0.217), 1)):
        box(g.mat("canvas"), (0, 0.075, 0), a, 0.0015, None, S(0.84, 0.76, 0.58))
    for s in (-1, 1):
        tube(g, spline([(0, 0.153, 0), (s * 0.030, 0.170, 0.012), (s * 0.052, 0.156, 0.006), (s * 0.026, 0.152, -0.010), (0, 0.153, 0)], 16), 0.0026, 5, S(0.84, 0.76, 0.58))
    box(g.mat("card"), (0.075, 0.1512, 0.055), (0.095, 0.0012, 0.060), 0.0004, None, S(0.92, 0.89, 0.80))
    for i in range(3):
        box(g.mat("plastic"), (0.072, 0.1521, 0.040 + i * 0.013), (0.066 - 0.012 * i, 0.0003, 0.0022), 0.0001, None, S(0.13, 0.17, 0.32))
    add("t_csomag", g)
    # the mail bag
    g = Geo()
    canvas = lambda t, k, p: mix(mul(S(0.60, 0.55, 0.42), 0.86 + 0.2 * fbm(p, 9, 2)), S(0.18, 0.28, 0.46), 0.85 if 0.150 < p[1] < 0.185 else 0.0)
    prof = [(0.0, 0.0), (0.095, 0.0), (0.135, 0.012), (0.158, 0.07), (0.162, 0.17), (0.148, 0.26), (0.110, 0.32), (0.062, 0.352), (0.044, 0.372), (0.052, 0.400), (0.078, 0.432), (0.050, 0.405), (0.0, 0.392)]
    lathe(g.mat("canvas"), prof, 34, canvas, sz=0.72, rmod=lambda t, k: 0.008 * math.sin(t * 5 + k) if 1 < k < 8 else (0.007 * math.sin(t * 9) if k > 9 else 0), close=False)
    tube(g.mat("leather"), [(math.cos(t) * 0.050, 0.371, math.sin(t) * 0.037) for t in np.linspace(0, TAU, 18, endpoint=False)], 0.0075, 6, S(0.32, 0.18, 0.10), closed=True)
    lathe(g.mat("steel"), [(0.0, 0.0), (0.020, 0.0), (0.022, 0.004), (0.0, 0.006)], 18, BRASS, (0.0, 0.352, 0.046), FACE_Z, close=False)
    add("t_posta", g)
    # a small sack of flour
    g = Geo()
    fl = S(0.92, 0.88, 0.79)
    prof = [(0.0, 0.0), (0.080, 0.0), (0.118, 0.008), (0.138, 0.05), (0.142, 0.13), (0.132, 0.21), (0.098, 0.262), (0.050, 0.290), (0.032, 0.304), (0.040, 0.335), (0.062, 0.360), (0.036, 0.322), (0.0, 0.312)]
    lathe(g.mat("canvas"), prof, 34, lambda t, k, p: mix(mul(fl, 0.86 + 0.18 * fbm(p, 7, 2)), S(0.62, 0.16, 0.12), 0.8 if abs(p[1] - 0.135) < 0.008 or abs(p[1] - 0.160) < 0.004 else 0), sz=0.86, rmod=lambda t, k: 0.007 * math.sin(t * 4 + k) if 1 < k < 7 else (0.006 * math.sin(t * 9) if k > 8 else 0), close=False)
    tube(g, [(math.cos(t) * 0.036, 0.304, math.sin(t) * 0.031) for t in np.linspace(0, TAU, 16, endpoint=False)], 0.0040, 6, S(0.62, 0.50, 0.32), closed=True)
    add("t_liszt", g)
    # the chapel's little bell
    g = Geo()
    bronze = S(0.52, 0.40, 0.20)
    R = 0.105
    prof = [(0.0, 1.62), (0.18, 1.60), (0.42, 1.52), (0.54, 1.38), (0.60, 1.05), (0.66, 0.65), (0.78, 0.30), (0.95, 0.08), (1.0, 0.0), (0.93, 0.0), (0.74, 0.28), (0.60, 0.65), (0.0, 1.30)]
    lathe(g.mat("arany"), [(r * R, h * R) for r, h in prof], 40, lambda t, k, p: mul(mix(bronze, S(0.24, 0.36, 0.28), 0.55 * smooth(0.05, 0.5, fbm(p, 26, 3))), 0.95), close=False)
    for h, q in ((0.42, 0.73), (0.34, 0.765), (1.12, 0.595)):
        tube(g, [(math.cos(t) * R * q, h * R, math.sin(t) * R * q) for t in np.linspace(0, TAU, 34, endpoint=False)], R * 0.020, 6, bronze, closed=True)
    for a in (0, math.pi / 2):
        d = np.array([math.cos(a), 0, math.sin(a)])
        tube(g, spline([d * -R * 0.24 + (0, R * 1.57, 0), d * -R * 0.20 + (0, R * 1.86, 0), d * R * 0.20 + (0, R * 1.86, 0), d * R * 0.24 + (0, R * 1.57, 0)], 14), R * 0.070, 7, bronze)
    lathe(g.mat("iron"), [(0.0, -0.022), (0.016, -0.016), (0.019, 0.0), (0.010, 0.016), (0.005, 0.10), (0.0, 0.10)], 14, lambda t, k, p: iron(p, 3), close=False)
    add("t_harang", g)
    # the tractor's magneto
    g = Geo()
    al = lambda *a: mul(S(0.56, 0.56, 0.55), 0.8 + 0.3 * fbm(a[-1], 20, 2))
    box(g.mat("alu"), (0, 0.030, 0), (0.150, 0.060, 0.090), 0.010, None, lambda l, p: al(p))
    lathe(g, [(0.0, -0.095), (0.034, -0.095), (0.038, -0.088), (0.038, 0.070), (0.050, 0.074), (0.050, 0.086), (0.0, 0.088)], 26, al, (0, 0.085, 0), rot((0, 0, 1), -math.pi / 2), close=False)
    rod(g.mat("steel"), (0.085, 0.085, 0), (0.125, 0.085, 0), 0.010, None, 12, S(0.66, 0.65, 0.62))
    A = [(0.055 * math.cos(t), 0.070 + 0.095 * math.sin(t), 0) for t in np.linspace(0.0, math.pi, 18)]
    for z in (-0.024, 0.024):             # its horseshoe magnets
        tube(g.mat("deszka"), [np.array(p) + (0, 0, z) for p in A], 0.013, 8, worn(S(0.62, 0.12, 0.08), 0.35), ry=0.018, up=(0, 0, 1), square=0.7, caps="flat")
    for i in range(4):
        a = TAU * i / 4 + 0.4
        rod(g.mat("black"), (-0.092, 0.085 + 0.022 * math.cos(a), 0.022 * math.sin(a)), (-0.116, 0.085 + 0.024 * math.cos(a), 0.024 * math.sin(a)), 0.0075, 0.006, 9, S(0.06, 0.05, 0.045))
        tube(g.mat("rubber"), spline([(-0.114, 0.085 + 0.024 * math.cos(a), 0.024 * math.sin(a)), (-0.150, 0.090 + 0.04 * math.cos(a), 0.05 * math.sin(a)), (-0.165, 0.045, 0.07 * math.sin(a) + 0.02), (-0.13, 0.006, 0.085 * math.sin(a) + 0.04)], 14), 0.0040, 6, S(0.62, 0.13, 0.08) if i % 2 else S(0.07, 0.07, 0.07))
    add("t_magnes", g)
    # the fisherman's basket trap
    g = Geo()
    wi = lambda k: mul(S(0.58, 0.44, 0.27), 0.75 + 0.35 * ((k * 7) % 5) / 5)
    rib = lambda u: 0.055 + 0.115 * math.sin(min(1.0, u * 1.25 + 0.10) * math.pi * 0.62)
    L_ = 0.62
    for i in range(18):
        a = TAU * i / 18
        tube(g.mat("cane"), [((u - 0.5) * L_, 0.165 + math.cos(a) * rib(u), math.sin(a) * rib(u)) for u in np.linspace(0, 1, 12)], 0.0048, 5, wi(i))
    for k, u in enumerate((0.02, 0.14, 0.27, 0.40, 0.53, 0.66, 0.79, 0.90, 0.985)):
        r = rib(u) + 0.004
        for d in (0.0, 0.010):
            tube(g, [((u - 0.5) * L_ + d, 0.165 + math.cos(t) * (r + 0.003 * math.sin(t * 9)), math.sin(t) * (r + 0.003 * math.sin(t * 9))) for t in np.linspace(0, TAU, 36, endpoint=False)], 0.0052, 5, wi(k + 3), closed=True)
    for i in range(14):                   # the funnel they swim in by
        a = TAU * i / 14
        r = rib(1.0)
        tube(g, [(0.5 * L_, 0.165 + math.cos(a) * r, math.sin(a) * r), (0.24 * L_, 0.165 + math.cos(a) * r * 0.42, math.sin(a) * r * 0.42), (0.05 * L_, 0.165 + math.cos(a) * r * 0.26, math.sin(a) * r * 0.26)], 0.0036, 4, wi(i + 5))
    tube(g.mat("canvas"), spline([(-0.30, 0.21, 0), (-0.40, 0.16, 0.05), (-0.44, 0.03, 0.02), (-0.36, 0.012, -0.10), (-0.22, 0.010, -0.18)], 20), 0.0065, 6, lambda i, j, p: mul(S(0.66, 0.55, 0.38), 0.85 + 0.2 * ((i + j) % 2)))
    add("t_varsa", g)
    # an antler that was shed
    g = Geo()
    bone = lambda i, j, p: mix(S(0.42, 0.31, 0.20), S(0.86, 0.80, 0.66), smooth(0.02, 0.42, math.hypot(p[0], p[2])) * 0.85)
    B = spline([(-0.02, 0.030, 0), (0.09, 0.075, 0.02), (0.25, 0.105, 0.07), (0.42, 0.075, 0.12), (0.52, 0.045, 0.09)], 28)
    tube(g.mat("cane"), B, np.linspace(0.021, 0.006, 28), 10, bone)
    lathe(g, [(0.0, -0.010), (0.026, -0.008), (0.033, 0.0), (0.026, 0.008), (0.0, 0.012)], 18, S(0.52, 0.40, 0.27), (-0.022, 0.030, 0), rot((0, 0, 1), 1.2), rmod=lambda t, k: 0.004 * math.sin(t * 9), close=False)
    for t, v in ((4, (0.05, 0.10, -0.10)), (9, (0.03, 0.11, -0.12)), (17, (0.04, 0.12, -0.11)), (22, (0.10, 0.07, 0.10))):
        v = np.array(v)
        tube(g, spline([B[t], B[t] + v * 0.55 + (0, -0.012, 0), B[t] + v * 1.15], 10), np.linspace(0.0125, 0.0028, 10), 8, bone)
    add("t_agancs", g)
    # the television's aerial the wind took away
    g = Geo()
    alu = S(0.70, 0.71, 0.71)
    M = rot((1, 0, 0), 0.10) @ rot((0, 0, 1), 0.16)
    P = lambda *q: M @ np.array(q, float) + (0, 0.115, 0)
    rod(g.mat("steel"), P(-0.42, 0, 0), P(0.42, 0, 0), 0.0085, None, 9, alu)
    for i, (x, w) in enumerate(((-0.40, 0.31), (-0.24, 0.27), (-0.06, 0.235), (0.10, 0.21), (0.25, 0.19), (0.39, 0.17))):
        k = 0.10 if i == 4 else 0.0
        rod(g, P(x, 0.012, -w), P(x, 0.012, 0), 0.0048, None, 7, alu)
        rod(g, P(x, 0.012, 0), P(x + k, 0.012 - k * 0.5, w), 0.0048, None, 7, alu)
        box(g.mat("plastic"), P(x, 0.006, 0), (0.030, 0.026, 0.034), 0.004, M, S(0.12, 0.12, 0.12))
    tube(g.mat("steel"), [P(-0.24 + 0.022 * s, 0.030, z) for s, z in ((-1, -0.13), (1, -0.13), (1, 0.13), (-1, 0.13))], 0.0045, 6, alu, closed=True)
    tube(g.mat("rubber"), spline([P(-0.24, 0.0, 0.02), P(-0.20, -0.06, 0.06), (-0.16, 0.012, 0.16), (0.02, 0.008, 0.24), (0.14, 0.008, 0.15), (0.04, 0.008, 0.10)], 30), 0.0048, 6, S(0.08, 0.08, 0.08))
    rod(g.mat("iron"), P(-0.10, 0.0, 0), P(-0.10, -0.12, 0), 0.0125, None, 9, IRON)
    add("t_antenna", g)
    # the school's lost book: open at the snail
    g = Geo()
    book(g, (0, 0.024, 0.09), 0.045, 0.24, 0.175, S(0.16, 0.28, 0.42), rot((0, 0, 1), -math.pi / 2) @ rot((0, 1, 0), 0.0))
    box(g.mat("vaszon"), (0.03, 0.026, 0.094), (0.012, 0.002, 0.050), 0.0005, None, S(0.70, 0.14, 0.10))
    add("t_konyv", g)
    # a shirt, ironed and folded, tied up with a ribbon
    g = Geo()
    lin = lambda l, p: mul(S(0.70, 0.18, 0.14) if int((p[0] + 5) / 0.030) % 3 == 0 else S(0.90, 0.87, 0.78), 0.95 + 0.06 * fbm(p, 9, 2))
    for i, (w, d) in enumerate(((0.255, 0.205), (0.250, 0.200), (0.244, 0.196))):
        box(g.mat("vaszon"), (0.002 * i, 0.012 + i * 0.019, 0), (w, 0.021, d), 0.009, None, lin)
    for s in (-1, 1):                     # its collar
        tube(g, spline([(0.0, 0.066, 0.050), (s * 0.040, 0.068, 0.030), (s * 0.052, 0.068, -0.020), (s * 0.030, 0.070, -0.062)], 12), 0.013, 7, S(0.92, 0.89, 0.80), ry=0.006, up=(0, 1, 0))
    for i in range(3):
        lathe(g.mat("plastic"), [(0.0, 0.0022), (0.0052, 0.0020), (0.0056, 0.0)], 10, S(0.86, 0.82, 0.72), (0, 0.0620, 0.030 + i * 0.026), close=False)
    box(g.mat("vaszon"), (0, 0.033, 0.018), (0.262, 0.071, 0.012), 0.002, None, S(0.18, 0.30, 0.48))
    add("t_ing", g)
    return out


ALL = [var, malom, malom_kerek, malom_zsilip, malomko, hajtany, palya, csonak, holmi]


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    done = []
    for fn in ALL:
        if not ONLY or fn.__name__ in ONLY:
            print("making", fn.__name__, flush=True)
            done += fn()
    by = {o.name: o for o in done}
    for o in done:
        if o.name.endswith(("_uveg", "_szin", "_disz")):
            continue
        if o.name == "malom":
            bake_ao([o] + [by[n] for n in ("malom_szin", "malom_disz") if n in by], 0.8, 16, 0.6, 0.25, [by["malom_teto"]] if "malom_teto" in by else [])
        else:
            big = o.name.startswith(("var_", "malom"))
            bake_ao([o], 0.8, 16, 0.45 if big else 0.14, 0.25)
    for o in done:
        print("part %-18s %6d tris  %s" % (o.name, tris(o), [m.name for m in o.data.materials]))
    export(OUT, done)
    print("exported", OUT)


if __name__ == "__main__":
    main()
