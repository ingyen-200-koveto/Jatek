"""The raincoats as the characters wear them, for tools/blender/characters.py (the ones hanging in the
shed are in coat.py). On the material "kabat" (shaders/coat.gdshader) a vertex colour holds two paints:
its alpha is how much of the wearer's own colour there is, its rgb what is added to that, so a clean
coloured cloth is DYE = (0, 0, 0, 1) and mud or a lining has alpha 0.

  coat(0)    the picker's own from the wardrobe: short and plain, big buttons, a turned-down collar
  coat(1)    the raincoat: a storm flap with press studs, two pockets, one reflecting band
  coat(2)    the long one: dark, with a coloured shoulder cape and hood, buckles, bands on it and the sleeves
  coat(3)    the duster: long waxed cloth, a cape over the shoulders with a shining edge, a corduroy collar
  neck(t, hood)   its collar, with the hood lying on the back or without (under a basket or a backpack)
  felolto()       the bailiff's overcoat, down to his shins: two rows of buttons, broad lapels, a shirt, a tie
  kopeny()        the master's blue work coat, with his tools in its pockets
  otthonka(sash)  a flowered house dress; the mayor's has the ribbon of her office

Game axes: x to the character's left, y up, z out of its face, the ground at y = 0. Angles round the
body start at the front and go towards its left arm.
"""
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np

from shapes import TAU, Geo, S, fbm, mix, mul, smooth, spline, tube, turned, unit

Z0, Z1, FLAT, P = 0.30, 1.34, 0.92, 2.4      # the character's body (characters.py)
OFF = 0.0225                                 # how far the cloth lies off the skin
NA = 132                                     # threads round the coat
STEP = 0.0118                                # and down it
TOP = 0.862                                  # the neckline
BELLY = 0.535                                # the widest place: below it the cloth hangs free
HEM = {0: 0.322, 1: 0.288, 2: 0.246, 3: 0.205, 4: 0.236, 5: 0.222, 6: 0.214}
FLAP = (-0.115, 0.135)                       # the storm flap's edges (angles)
DYE = (0.0, 0.0, 0.0, 1.0)
NAVY = S(0.135, 0.165, 0.215) + (0.0,)
WAX = S(0.300, 0.205, 0.115) + (0.0,)          # the duster's waxed cloth, and what is doubled on it
WAX2 = S(0.255, 0.168, 0.090) + (0.0,)
HIDE = S(0.235, 0.120, 0.060)
MUD = S(0.30, 0.22, 0.14) + (0.0,)
TAPE = S(0.86, 0.88, 0.86)
LINING = {0: S(0.40, 0.37, 0.30) + (0.0,), 1: S(0.42, 0.40, 0.34) + (0.0,), 2: S(0.30, 0.13, 0.09) + (0.0,), 3: S(0.34, 0.27, 0.24) + (0.0,), 4: S(0.16, 0.20, 0.30) + (0.0,), 5: S(0.34, 0.33, 0.38) + (0.0,), 6: S(0.36, 0.115, 0.075) + (0.0,)}


def dim(c, k):
    """A darker shade: of both paints on the coat's cloth, of the colour alone on anything else."""
    return tuple(x * k for x in c) if len(c) == 4 else mul(c, k)


def body_r(y):
    t = (y - Z0) / (Z1 - Z0)
    if t <= 0.0 or t >= 1.0:
        return 0.0
    base = (1.0 - abs(2.0 * t - 1.0) ** P) ** (1.0 / P)
    return (0.264 + (0.22 - 0.264) * t + 0.014 * math.exp(-((t - 0.22) / 0.16) ** 2)) * base


def skirt(p):
    """Skin weights of the coat (p in Blender's axes): like the body's, and the hem goes with the legs."""
    x, y = p[0], p[2]
    ramp = lambda v, c, w: max(0.0, min(1.0, (v - (c - w)) / (2 * w)))
    a, b = ramp(y, 0.52, 0.08), ramp(min(y, 0.875), 0.82, 0.07)
    leg = 0.40 * smooth(0.45, 0.27, y)
    left = smooth(-0.11, 0.11, x)
    w = {"hips": (1 - a) * (1 - leg), "thigh.L": (1 - a) * leg * left, "thigh.R": (1 - a) * leg * (1 - left), "spine": a * (1 - b), "head": a * b}
    return {k: v for k, v in w.items() if v > 0.001}


class Worn(Geo):
    """A Geo that remembers which bones each vertex goes with: mark(rule) names those of all the
    vertices added since the last mark."""

    def __init__(self):
        super().__init__()
        self.rules = []

    def mark(self, rule):
        self.rules += [rule] * (len(self.v) - len(self.rules))
        return self


class Cloth:
    """The coat's body as a grid, rows down it and threads round it, and what is laid on it."""

    def __init__(self, tier):
        self.tier = tier
        ys = np.concatenate([np.linspace(TOP, BELLY, 200), np.linspace(BELLY, HEM[tier], 120)[1:]])
        rs = np.array([body_r(max(y, BELLY)) + OFF for y in ys])
        s = np.concatenate([[0], np.cumsum(np.hypot(np.diff(ys), np.diff(rs)))])
        n = int(round(s[-1] / STEP))
        self.s = np.linspace(0, s[-1], n + 1)
        rnd = random.Random(11 + tier)
        # the skirt's folds: where, how wide, how deep, how far up, which way they lean
        self.folds = []
        for k in range(11):
            a = 0.38 + (TAU - 0.76) * k / 10 + rnd.uniform(-0.10, 0.10)
            self.folds.append((a, rnd.uniform(0.085, 0.135), rnd.uniform(0.0075, 0.0125), rnd.uniform(-0.10, 0.22), rnd.uniform(-0.10, 0.10)))
        self.P = np.zeros((n + 1, NA, 3))
        for j, q in enumerate(self.s):
            y = float(np.interp(q, s, ys))
            for i in range(NA):
                self.P[j, i] = self.place(TAU * i / NA, y)
        # which way the cloth faces
        da = np.roll(self.P, -1, 1) - np.roll(self.P, 1, 1)
        ds = np.gradient(self.P, axis=0)
        N = np.cross(ds, da)
        self.N = N / np.linalg.norm(N, axis=2, keepdims=True)
        if np.sum(self.N * self.P * np.array([1, 0, 1])) < 0:
            self.N = -self.N

    def place(self, a, y):
        u = (BELLY - y) / (BELLY - HEM[self.tier])
        r = body_r(max(y, BELLY)) + OFF
        si, co = math.sin(a), math.cos(a)
        lift = 0.0
        if u > -0.3:
            v = max(0.0, u)
            r += 0.012 * v ** 1.4 * (1 - abs(si) ** 3)
            # the arms press it in at the sides
            r -= 0.021 * smooth(0.0, 0.42, u) * smooth(0.72, 0.97, abs(si))
            f = 0.0
            for (c, w, d, up, lean) in self.folds:
                k = smooth(up - 0.25, 1.05, u)
                if k <= 0:
                    continue
                x = (a - c - lean * v + math.pi) % TAU - math.pi
                w2 = w * (0.72 + 0.35 * v)
                g = lambda q: math.exp(-abs(q) ** 1.8)
                f += d * k * (g(x / w2) - 0.55 * g((x - 1.75 * w2) / (0.8 * w2)) - 0.55 * g((x + 1.75 * w2) / (0.8 * w2)))
            r += f * (1.0 - 0.55 * smooth(0.80, 0.98, abs(si)))
            lift = 0.25 * f * v
        # cloth pulled out of the armpits: short folds that fan out from under each arm
        for sx in (-1, 1):
            dx = ((a - sx * math.pi / 2 + math.pi) % TAU - math.pi) * 0.27
            dy = y - 0.685
            q = math.hypot(dx, dy)
            if q < 0.19 and dy < 0.10:
                th = math.atan2(dx, -dy)
                r += 0.0030 * smooth(0.185, 0.085, q) * smooth(0.035, 0.075, q) * math.sin(th * 7.0 + sx * 0.8 + q * 9)
        # and a little slack everywhere
        p = (si, y * 3.0, co)
        r += 0.0011 * fbm(p, 2.6, 4 + self.tier) * smooth(0.87, 0.80, y)
        return np.array([si * r, y + lift, co * r * FLAT])

    def at(self, a, s, off=0.0):
        i = (a / TAU * NA) % NA
        j = min(max(s / (self.s[1] - self.s[0]), 0.0), len(self.s) - 1.0)
        i0, j0 = int(i), min(int(j), len(self.s) - 2)
        fi, fj = i - i0, j - j0
        i1 = (i0 + 1) % NA

        def mixed(G):
            return (G[j0, i0] * (1 - fi) + G[j0, i1] * fi) * (1 - fj) + (G[j0 + 1, i0] * (1 - fi) + G[j0 + 1, i1] * fi) * fj
        n = unit(mixed(self.N))
        return mixed(self.P) + n * off, n

    def down(self, y, a=0.0):
        """How far down the cloth the height y is at the angle a."""
        i = int(round(a / TAU * NA)) % NA
        return float(np.interp(-y, -self.P[:, i, 1], self.s))


def sheet(g, C, fn, nu, nv, off, col, seam=True, sides=(1, 1, 1, 1)):
    """A piece of cloth laid on the coat: fn(u, v) gives its (angle, distance down), off its height
    over the coat (a number or fn(a, s)). Its edges turn down to the coat (sides: u0, u1, v0, v1) and a
    line of stitches runs along them."""
    (a0, s0), (a1, s1), (a2, s2) = fn(0.0, 0.5), fn(1.0, 0.5), fn(0.5, 0.0)
    Lu = max(0.01, math.hypot((a1 - a0) * 0.28, s1 - s0))
    a3, s3 = fn(0.5, 1.0)
    Lv = max(0.01, math.hypot((a3 - a2) * 0.28, s3 - s2))

    def steps(n, L, lo, hi):
        """Places along one side, how high the cloth stands there and how dark it is."""
        e = [0.0, 0.0, 0.0011] + ([0.0038, 0.0046, 0.0054] if seam else [])
        h = [-1.0, 0.72, 1.0] + ([1.0, 0.86, 1.0] if seam else [])
        c = [0.55, 0.80, 0.97] + ([1.0, 0.66, 1.0] if seam else [])
        t0, h0, c0 = ([x / L for x in e], h, c) if lo else ([0.0], [1.0], [1.0])
        t1, h1, c1 = ([1 - x / L for x in e][::-1], h[::-1], c[::-1]) if hi else ([1.0], [1.0], [1.0])
        inner = [t for t in np.linspace(0, 1, n + 1) if t0[-1] + 0.3 / n < t < t1[0] - 0.3 / n]
        return t0 + inner + t1, h0 + [1.0] * len(inner) + h1, c0 + [1.0] * len(inner) + c1
    U, Hu, Cu = steps(nu, Lu, sides[0], sides[1])
    V, Hv, Cv = steps(nv, Lv, sides[2], sides[3])
    rows, uv = [], []
    for v, hv, cv in zip(V, Hv, Cv):
        row, ur = [], []
        for u, hu, cu in zip(U, Hu, Cu):
            a, s = fn(u, v)
            h = min(hu, hv)
            o = off(a, s) if callable(off) else off
            p, _ = C.at(a, s, -0.0012 if h < 0 else o * h)
            c = col(a, s, p) if callable(col) else col
            k = min(cu, cv)
            row.append(g.vert(p, dim(c, k)))
            ur.append((a * 0.28, s))
        rows.append(row)
        uv.append(ur)
    flip = (a1 - a0) * (s3 - s2) - (s1 - s0) * (a3 - a2) > 0
    for j in range(len(V) - 1):
        for i in range(len(U) - 1):
            f = (rows[j][i], rows[j][i + 1], rows[j + 1][i + 1], rows[j + 1][i])
            t = [uv[j][i], uv[j][i + 1], uv[j + 1][i + 1], uv[j + 1][i]]
            g.face(f[::-1] if flip else f, t[::-1] if flip else t)


def button(g, p, n, r=0.0125, col=S(0.13, 0.085, 0.06)):
    """A big horn button: a rim, a sunk middle, four holes with thread through them."""
    g.mat("black")
    turned(g, p - n * 0.0004, p + n * r * 0.36, [(0.0, r * 0.90), (0.45, r), (0.85, r * 0.96), (1.0, r * 0.84), (0.72, r * 0.70), (0.70, 0.0)], 18, col)
    e1 = unit(np.cross(n, np.array([0.0, 1.0, 0.0])))
    e2 = np.cross(n, e1)
    q = p + n * r * 0.30
    for s in (-1, 1):
        a, b = q + (e1 * s + e2) * r * 0.22, q + (e1 * s - e2) * r * 0.22
        tube(g, [a - n * 0.0006, a + n * 0.0006, (a + b) / 2 + n * 0.0011, b + n * 0.0006, b - n * 0.0006], r * 0.085, 5, S(0.62, 0.56, 0.44))


BRASS = S(0.66, 0.49, 0.22)


def stud(g, p, n, r=0.0078, col=S(0.62, 0.62, 0.60)):
    turned(g, p - n * 0.0004, p + n * r * 0.42, [(0.0, r), (0.45, r), (0.8, r * 0.80), (1.0, r * 0.35)], 12, col)


# --- the arms (characters.py: arm_line, key, creases, limb) ------------------------------------------

def arm_line(sx, s):
    sh, el, wr = np.array([sx * 0.200, 0.746, 0.0]), np.array([sx * 0.30, 0.55, 0.0]), np.array([sx * 0.325, 0.40, 0.02])
    q = sh + (el - sh) * s if s <= 1.0 else el + (wr - el) * (s - 1.0)
    d = abs(s - 1.0)
    if d < 0.35:
        a, b = sh + (el - sh) * 0.65, el + (wr - el) * 0.35
        u = (s - 0.65) / 0.7
        m, k = a + (el - a) * u, el + (b - el) * u
        c = m + (k - m) * u
        q = q + (c - q) * (1.0 - (d / 0.35) ** 2)
    return q


def key(s, pts):
    if s <= pts[0][0]:
        return pts[0][1]
    for (a, va), (b, vb) in zip(pts, pts[1:]):
        if s <= b:
            u = (s - a) / (b - a)
            return va + (vb - va) * u * u * (3 - 2 * u)
    return pts[-1][1]


def creases(s, a, k=1.0, seed=0.0):
    front = max(0.0, math.sin(a + 0.2 * math.sin(seed)))
    w = math.exp(-((s - 1.0) / 0.2) ** 2)
    pinch = -0.006 * front * math.exp(-((s - 1.0) / 0.045) ** 2)
    folds = 0.0046 * front ** 0.7 * w * math.cos((s - 1.0) * 40.0)
    slack = 0.0024 * math.sin(s * 9.0 + 2.0 * a + seed) + 0.0015 * math.sin(s * 17.0 - 3.0 * a + seed * 2.0)
    return k * (pinch + folds + slack * min(1.0, s / 0.4))


def ring(sx, s, a, r):
    """A point round the arm: a 0 its outer side, pi/2 its front."""
    c = arm_line(sx, s)
    t = unit(arm_line(sx, min(2.0, s + 0.03)) - arm_line(sx, max(0.0, s - 0.03)))
    out = np.array([sx, 0.0, 0.0])
    out = unit(out - t * (out @ t))
    fr = np.array([0.0, 0.0, 1.0])
    fr = unit(fr - t * (fr @ t) - out * (fr @ out))
    d = out * math.cos(a) + fr * math.sin(a)
    return c + d * r, d


def limb(g, sx, ss, shape, col, seg=22):
    """Cloth round the arm through the places ss: shape(s, a, j) its radius, col(s, a, p) its colour."""
    rows, us = [], []
    for j, s in enumerate(ss):
        rows.append([g.vert(p, col(s, TAU * i / seg, p)) for i in range(seg) for p in [ring(sx, s, TAU * i / seg, shape(s, TAU * i / seg, j))[0]]])
        us.append(s * 0.175)
    for j in range(len(ss) - 1):
        for i in range(seg):
            k = (i + 1) % seg
            f = (rows[j][i], rows[j][k], rows[j + 1][k], rows[j + 1][i])
            t = [(i * 0.0165, us[j]), ((i + 1) * 0.0165, us[j]), ((i + 1) * 0.0165, us[j + 1]), (i * 0.0165, us[j + 1])]
            g.face(f if sx > 0 else f[::-1], t if sx > 0 else t[::-1])
    return rows


SLEEVE = ((0.0, 0.0670), (0.5, 0.0640), (1.0, 0.0570), (1.45, 0.0535), (1.72, 0.0500), (1.82, 0.0510))


def sleeve(g, sx, tier):
    sd = 1.3 if sx > 0 else 4.1
    main = DYE if tier < 2 else NAVY if tier == 2 else WAX

    def r(s, a, j=0):
        q = key(s, SLEEVE) + creases(s, a, 1.0, sd)
        q -= 0.0038 * math.exp(-((s - 1.64) / 0.045) ** 2)          # gathered under the strap
        return q + 0.0024 * math.exp(-((s - 1.8) / 0.03) ** 2)

    def tone(s, a, p):
        k = 1.0 - 0.10 * smooth(0.25, 0.0, s) + 0.05 * fbm(p, 14, 3)
        m = 0.42 * smooth(1.45, 1.85, s) * smooth(-0.1, 0.5, fbm(p, 30, 8 + sx))
        return mix(dim(main, k), MUD, m)
    ss = list(np.linspace(0.0, 1.82, 46))
    rows = limb(g, sx, ss, r, tone)
    # the cuff turns in over the glove
    last = rows[-1]
    seg = len(last)
    prev = last
    for off, s, k in ((-0.0022, 1.832, 0.8), (-0.0052, 1.826, 0.45), (-0.0080, 1.74, 0.16)):
        cur = [g.vert(ring(sx, s, TAU * i / seg, r(1.82, TAU * i / seg) + off)[0], dim(main, k)) for i in range(seg)]
        for i in range(seg):
            q = (i + 1) % seg
            f = (prev[i], prev[q], cur[q], cur[i])
            t = [(i * 0.0165, 0), ((i + 1) * 0.0165, 0), ((i + 1) * 0.0165, 0.004), (i * 0.0165, 0.004)]
            g.face(f if sx > 0 else f[::-1], t if sx > 0 else t[::-1])
        prev = cur
    # the strap over the wrist
    st = [1.578, 1.580, 1.590, 1.640, 1.690, 1.700, 1.702]
    sh = [-0.004, 0.0012, 0.0024, 0.0026, 0.0024, 0.0012, -0.004]
    limb(g, sx, st, lambda s, a, j: r(s, a) * 0.35 + (key(1.64, SLEEVE) - 0.0012) * 0.65 + sh[j], lambda s, a, p: dim(main, 0.80))
    side = "arm.L" if sx > 0 else "arm.R"
    if tier >= 2:
        # the cape's own short sleeve
        ce = [0.0, 0.12, 0.24, 0.36, 0.46, 0.50, 0.512, 0.512, 0.508]
        ch = [0.0050, 0.0055, 0.0062, 0.0072, 0.0086, 0.0092, 0.0090, 0.0060, -0.002]
        ck = [0.94, 1.0, 1.0, 1.0, 0.98, 0.72, 0.95, 0.7, 0.5]
        limb(g, sx, ce, lambda s, a, j: r(s, a) + ch[j] + 0.0016 * math.sin(a * 5 + sd) * smooth(0.2, 0.5, s),
             lambda s, a, p: dim(DYE if tier == 2 else WAX2, float(np.interp(s, ce[:7], ck[:7]))))
        if tier == 3:
            g.mark(side)
            g.mat("reflective")
            pts = [ring(sx, 0.505, TAU * i / 26, r(0.505, TAU * i / 26) + 0.0100 + 0.0016 * math.sin(TAU * i / 26 * 5 + sd))[0] for i in range(26)]
            tube(g, pts, 0.0019, 5, TAPE, closed=True)
    g.mark(side)
    p, n = ring(sx, 1.64, 0.25, key(1.64, SLEEVE) + 0.0014)
    if tier == 0:
        button(g, p, n, 0.0085)
    else:
        g.mat("steel")
        stud(g, p, n, 0.0068, S(0.62, 0.62, 0.60) if tier < 3 else BRASS)
    g.mark(side)
    if tier == 2:
        g.mat("reflective")
        ts = [1.300, 1.302, 1.40, 1.458, 1.460]
        th = [-0.002, 0.0016, 0.0018, 0.0016, -0.002]
        limb(g, sx, ts, lambda s, a, j: r(s, a) + th[j], lambda s, a, p: TAPE)
        g.mark(side)
    g.mat("kabat")


def coat(tier):
    cut = 6 if tier == 3 else tier          # (3, 4 and 5 are what the villagers wear)
    C = Cloth(cut)
    g = Worn()
    g.mat("kabat")
    main = DYE if tier < 2 else NAVY if tier == 2 else WAX
    S_ = C.s[-1]

    def tone(p, base=main):
        # darker in the folds' bottoms, splashed with mud low down
        a, y = math.atan2(p[0], p[2] / FLAT), p[1]
        k = 1.0 + 0.05 * fbm(p, 11, 2)
        if y < BELLY:
            r = math.hypot(p[0], p[2] / FLAT)
            k *= 1.0 - 0.30 * smooth(0.006, -0.010, r - (body_r(BELLY) + OFF) + 0.018 * smooth(0.72, 0.97, abs(math.sin(a)))) * smooth(BELLY, 0.40, y)
        m = (0.45 if tier == 0 else 0.85) * smooth(0.05, 0.55, fbm(p, 26, 5) + 0.6 * smooth(HEM[cut] + 0.11, HEM[cut], y) - 0.42) * smooth(HEM[cut] + 0.16, HEM[cut] + 0.02, y)
        return mix(dim(base, k), MUD, m)
    n = len(C.s)
    rows = [[g.vert(C.P[j, i], tone(C.P[j, i])) for i in range(NA)] for j in range(n)]
    uv = lambda i, j: (TAU * i / NA * 0.28, C.s[min(j, n - 1)])
    for j in range(n - 1):
        for i in range(NA):
            k = (i + 1) % NA
            g.face((rows[j][k], rows[j][i], rows[j + 1][i], rows[j + 1][k]), [uv(i + 1, j), uv(i, j), uv(i, j + 1), uv(i + 1, j + 1)])
    # the hem turned up inside, the lining, and the dark one sees looking up under it
    prev = rows[-1]
    lin = LINING[cut]
    for dn, dy, f, c in ((-0.0016, -0.0016, 0.72, main), (-0.0042, -0.0004, 0.45, main), (-0.0052, 0.030, 0.50, lin), (-0.0075, 0.085, 0.16, lin)):
        cur = []
        for i in range(NA):
            jj = n - 1 if dy < 0.01 else n - 1 - int(round(dy / STEP))
            p = C.P[jj, i] + C.N[jj, i] * dn
            if dy < 0.01:
                p = p + np.array([0, dy, 0])
            cur.append(g.vert(p, dim(c, f)))
        for i in range(NA):
            k = (i + 1) % NA
            g.face((prev[k], prev[i], cur[i], cur[k]), [(i * 0.012 + 0.012, 0), (i * 0.012, 0), (i * 0.012, 0.01), (i * 0.012 + 0.012, 0.01)])
        prev = cur
    mid = g.vert((0, HEM[cut] + 0.095, 0), dim(lin, 0.10))
    for i in range(NA):
        g.face((prev[(i + 1) % NA], prev[i], mid), [(0, 0), (0.01, 0), (0.005, 0.01)])
    g.mark(skirt)
    a0, a1 = FLAP
    fl = lambda a: smooth(a0 - 0.012, a0 + 0.004, a) * smooth(a1 + 0.012, a1 - 0.004, a)
    around = lambda a: (a + math.pi) % TAU - math.pi
    if tier >= 2:                           # the shoulder cape
        low = 0.628 if tier == 2 else 0.602

        def edge(a):
            return C.down(low + (0.654 - low) * abs(math.sin(a)) ** 2 + 0.004 * math.sin(a * 5.0 + 1.0), a)
        ca, cb = a1 - 0.03, TAU + a0 + 0.03
        sheet(g, C, lambda u, v: (ca + (cb - ca) * u, 0.002 + (edge(ca + (cb - ca) * u) - 0.002) * v), 104, 16,
              lambda a, s: 0.0052 + 0.0030 * smooth(0.12, 0.24, s), lambda a, s, p: tone(p, DYE if tier == 2 else WAX2), sides=(1, 1, 0, 1))
        if tier == 3:                       # its edge is piped, so that headlamps find it
            g.mark(skirt)
            g.mat("reflective")
            tube(g, [C.at(a, edge(a) - 0.0015, 0.0088)[0] for a in np.linspace(ca + 0.01, cb - 0.01, 96)], 0.0019, 5, TAPE)
            g.mark(skirt)
            g.mat("kabat")
    # the storm flap down the front
    flap_top = 0.004
    sheet(g, C, lambda u, v: (a0 + (a1 - a0) * u + 0.010 * (v - 0.5) * (v < 2), flap_top + (S_ - 0.0015 - flap_top) * v), 8, 46,
          0.0046 if tier < 2 else 0.0100, lambda a, s, p: tone(p), sides=(1, 1, 1, 1))
    # the pockets and their flaps; on the plain coat only a slanting welt
    top_y, bot_y = (0.468, 0.342) if tier == 1 else (0.482, 0.352)
    if tier == 0:
        for sx in (1, -1):
            s0 = C.down(0.462, sx * 0.62)
            sheet(g, C, lambda u, v: (sx * (0.50 + 0.30 * v + 0.085 * (u - 0.5)), s0 + 0.082 * v + 0.022 * (u - 0.5)), 4, 10, 0.0052, lambda a, s, p: tone(p))
        g.mark(skirt)
    for sx in (1, -1) if tier else ():
        mid_a = sx * 0.70
        y0, y1 = C.down(top_y, mid_a), C.down(bot_y, mid_a)

        def pocket(u, v, sx=sx):
            w = 0.255 - 0.040 * smooth(0.72, 1.0, v) ** 2
            return mid_a + sx * (u - 0.5) * 2 * w, y0 + 0.004 + (y1 - y0) * v

        def lid(u, v, sx=sx):
            w = 0.272 - 0.020 * smooth(0.6, 1.0, v) ** 2
            return mid_a + sx * (u - 0.5) * 2 * w, y0 - 0.010 + (0.043 + 0.008 * math.sin(math.pi * u)) * v
        sheet(g, C, pocket, 14, 10, 0.0050, lambda a, s, p: tone(p), sides=(1, 1, 0, 1))
        sheet(g, C, lid, 14, 4, 0.0092, lambda a, s, p: tone(p), sides=(1, 1, 1, 1))
        g.mark(skirt)
        g.mat("steel")
        p, nn = C.at(mid_a, y0 + 0.024, 0.0092)
        stud(g, p, nn, 0.0070, S(0.62, 0.62, 0.60) if tier < 3 else BRASS)
        g.mark(skirt)
        g.mat("kabat")
    g.mark(skirt)
    # how it does up
    mid_f = (a0 + a1) / 2 + 0.028
    if tier == 0:
        for y in (0.795, 0.690, 0.575, 0.460):
            p, nn = C.at(mid_f - 0.020, C.down(y), 0.0046)
            button(g, p, nn)
        g.mark(skirt)
    elif tier == 1:
        g.mat("steel")
        for y in (0.822, 0.735, 0.655, 0.530, 0.442, 0.355):
            p, nn = C.at(mid_f, C.down(y), 0.0046)
            stud(g, p, nn, 0.0085)
        g.mark(skirt)
    else:
        if tier == 3:                       # brass studs all the way down, and two leather straps
            g.mat("steel")
            for y in (0.812, 0.660, 0.592, 0.432, 0.362, 0.292):
                p, nn = C.at(mid_f, C.down(y), 0.0100)
                stud(g, p, nn, 0.0078, BRASS)
            g.mark(skirt)
        for y in (0.800, 0.700, 0.520, 0.415) if tier == 2 else (0.738, 0.512):
            s = C.down(y)
            g.mat("black" if tier == 2 else "leather")
            strap = [C.at(a0 - 0.045 + (a1 - a0 + 0.105) * q / 12, s, 0.0122 if 0.8 < q < 11.2 else 0.0096)[0] for q in range(13)]
            tube(g, strap, 0.0012, 8, S(0.10, 0.10, 0.105) if tier == 2 else HIDE, ry=0.0092, up=(0, 1, 0), square=0.8)
            g.mat("steel")
            c, nn = C.at(mid_f + 0.006, s, 0.0140)
            ax = unit(C.at(mid_f + 0.03, s, 0.0140)[0] - C.at(mid_f - 0.02, s, 0.0140)[0])
            up = np.array([0, 1.0, 0])
            fr = [c + ax * (0.0150 * math.copysign(abs(math.cos(t)) ** 0.4, math.cos(t))) + up * (0.0128 * math.copysign(abs(math.sin(t)) ** 0.4, math.sin(t)))
                  for t in np.linspace(0, TAU, 24, endpoint=False)]
            tube(g, fr, 0.0021, 6, S(0.66, 0.66, 0.65) if tier == 2 else BRASS, closed=True)
            tube(g, [c - ax * 0.013 + nn * 0.001, c + nn * 0.0032, c + ax * 0.0155 + nn * 0.001], 0.0026, 7, S(0.68, 0.68, 0.67) if tier == 2 else BRASS, ry=0.0017, up=nn)
            g.mark(skirt)
    # the reflecting bands, over the flap too
    high = 0.0046 if tier == 1 else 0.0100
    bands = [[], [(0.592, 0.030)], [(0.582, 0.030), (0.312, 0.032)], [(0.262, 0.020)]][tier]
    for y, h in bands:
        g.mat("reflective")
        sheet(g, C, lambda u, v: (TAU * u, C.down(y + h / 2, TAU * u) + h * v), 132, 2, lambda a, s: 0.0013 + high * fl(around(a)), TAPE, seam=False, sides=(0, 0, 1, 1))
        g.mark(skirt)
    g.mat("kabat")
    for sx in (1, -1):
        sleeve(g, sx, tier)
    if tier == 0:
        collar(g, C)
    if tier == 3:
        turned_collar(g, C, "kabat", 1.0, cut)
    return g


def collar(g, C):
    """The plain coat's collar: it stands up round the neck and turns down, with two points in front."""
    g.mat("kabat")
    N = 84
    lo, hi = 0.055, TAU - 0.050
    rows, uv = [], []
    for i in range(N + 1):
        t = i / N
        a = lo + (hi - lo) * t
        b = abs((a + math.pi) % TAU - math.pi)
        p0, _ = C.at(a, C.down(0.846, a))
        d = np.array([math.sin(a), 0.0, math.cos(a) * FLAT])
        low = -0.012 * (1 - smooth(0.15, 1.2, b))
        fall = 0.052 + 0.024 * smooth(0.75, 0.10, b)                      # the points hang lower
        e = 0.45 + 0.55 * smooth(0.0, 0.02, min(t, 1 - t))
        #        out     up
        sec = [(-0.022, -0.004), (-0.010, 0.000), (-0.0065, 0.012), (-0.0045, 0.026), (0.0010, 0.0345), (0.0072, 0.0330), (0.0112, 0.0240),
               (0.0136, 0.034 - fall * 0.55), (0.0152, 0.034 - fall * 0.90), (0.0150, 0.034 - fall), (0.0112, 0.034 - fall * 0.98), (0.0080, 0.034 - fall * 0.80)]
        sh = [0.25, 0.35, 0.5, 0.72, 0.95, 1.0, 1.0, 1.0, 0.86, 0.95, 0.5, 0.3]
        row, ur = [], []
        for q, (o, h) in enumerate(sec):
            y = p0[1] + h + low
            # lie on the coat, which widens below
            base = body_r(max(y, BELLY)) + OFF - math.hypot(p0[0], p0[2] / FLAT)
            p = np.array([p0[0], 0, p0[2]]) + d * (o * e + max(0.0, base) + 0.0010 * math.sin(a * 9 + q)) + np.array([0, y, 0])
            c = LINING[0] if q < 3 else DYE
            row.append(g.vert(p, dim(c, sh[q] * (1 + 0.04 * fbm(p, 14, 6)))))
            ur.append((a * 0.28, q * 0.010))
        rows.append(row)
        uv.append(ur)
    m = len(rows[0])
    for i in range(N):
        for q in range(m - 1):
            g.face((rows[i][q], rows[i][q + 1], rows[i + 1][q + 1], rows[i + 1][q]), [uv[i][q], uv[i][q + 1], uv[i + 1][q + 1], uv[i + 1][q]])
    for r, fl in ((rows[0], True), (rows[-1], False)):
        f = r if fl else r[::-1]
        g.face(list(f), [(g.v[x][0], g.v[x][1]) for x in f])
    g.mark(skirt)


def neck(tier, hood):
    """The collar round the neckline; with hood, its back half opens into the hood lying down."""
    C = Cloth(tier)
    g = Worn()
    g.mat("kabat")
    off = 0.0 if tier == 1 else 0.0052
    y0 = 0.838
    # sections (out, up) from the coat's outside over the rim and down inside to the neck
    slim = [(-0.003, -0.026), (0.0035, -0.021), (0.0085, -0.008), (0.0105, 0.008), (0.0105, 0.024), (0.0090, 0.036), (0.0055, 0.0425), (0.0010, 0.0420), (-0.0030, 0.036),
            (-0.0050, 0.026), (-0.0060, 0.012), (-0.0080, 0.000), (-0.0160, -0.004), (-0.0260, -0.004)]
    bag = [(-0.004, -0.080), (0.0260, -0.086), (0.0580, -0.070), (0.0800, -0.036), (0.0880, 0.004), (0.0850, 0.040), (0.0770, 0.060), (0.0680, 0.0615), (0.0620, 0.050),
           (0.0600, 0.026), (0.0560, 0.004), (0.0440, -0.012), (0.0160, -0.010), (-0.0260, 0.010)]
    N = 76
    lo, hi = FLAP[1] - 0.045, TAU + FLAP[0] + 0.045
    rows, cols, uv = [], [], []
    lin = LINING[tier]
    shade = [0.60, 0.80, 0.95, 1.0, 1.0, 1.0, 0.97, 0.78, 0.62, 0.52, 0.42, 0.34, 0.26, 0.20]
    for i in range(N + 1):
        t = i / N
        a = lo + (hi - lo) * t
        b = abs((a + math.pi) % TAU - math.pi)             # 0 the front .. pi the back
        k = smooth(1.30, 2.45, b) if hood else 0.0
        rise = 0.0 if b > 1.3 else -0.016 * (1 - smooth(0.25, 1.3, b))     # lower under the mouth
        end = 0.62 + 0.38 * smooth(0.0, 0.03, min(t, 1 - t))
        p0, _ = C.at(a, C.down(y0, a), off)
        d = unit(np.array([math.sin(a), 0.0, math.cos(a)]))
        row, ur = [], []
        for q, ((ox, oy), (hx, hy)) in enumerate(zip(slim, bag)):
            o, h = ox + (hx - ox) * k, oy + (hy - oy) * k
            if k > 0:
                # the hood's own folds, and the point at its middle
                w = math.sin(q / 13 * math.pi)
                pt = math.exp(-((b - math.pi) / 0.30) ** 2) * k
                o += k * w * (0.0060 * math.sin(a * 9.0 + 1.0) + 0.0040 * math.sin(a * 15.0 + q * 0.5)) + 0.013 * pt * (1 if q < 7 else 0.6)
                h += k * w * 0.0060 * math.sin(a * 7.0 + 2.0) - 0.016 * pt * smooth(6, 2, q) + 0.010 * pt * (4 < q < 9)
            else:
                o += 0.0010 * math.sin(a * 11.0 + q * 0.4)
            h = h * (1.0 if h < 0 else end) + rise * smooth(-0.02, 0.03, oy)
            o *= 1.0 if o < 0 else end
            p = p0 + d * np.array([1, 0, FLAT]) * o + np.array([0, h, 0])
            inner = q >= 8
            c = lin if inner else DYE
            f = shade[q] * (1.0 - 0.25 * k * (q in (10, 11, 12, 13)) + 0.04 * fbm(p, 14, 6))
            if q == 5:
                f *= 0.80 if not hood else 0.86           # the stitching under the rim
            row.append(g.vert(p, dim(c, f)))
            ur.append((a * 0.28, q * 0.012 * (1 + 1.5 * k)))
        rows.append(row)
        uv.append(ur)
    m = len(slim)
    for i in range(N):
        for q in range(m - 1):
            g.face((rows[i][q], rows[i + 1][q], rows[i + 1][q + 1], rows[i][q + 1]), [uv[i][q], uv[i + 1][q], uv[i + 1][q + 1], uv[i][q + 1]])
    # its two front ends
    for r, fl in ((rows[0], False), (rows[-1], True)):
        f = r if fl else r[::-1]
        g.face(list(f), [(g.v[x][0], g.v[x][1]) for x in f])
    g.mark(skirt)
    if hood:                              # the draw cord's ends on the chest
        g.mat("canvas")
        for sx in (1, -1):
            a = sx * 0.30 + 0.01
            s = C.down(0.826, a)
            pts = [C.at(a + 0.012 * sx * math.sin(q * 0.9), s + 0.0095 * q, off + 0.0042)[0] for q in range(9 if sx > 0 else 8)]
            tube(g, spline(pts, 22), 0.0024, 6, S(0.84, 0.82, 0.74) if tier == 1 else S(0.62, 0.62, 0.60))
            e = pts[-1]
            g.mark(skirt)
            g.mat("black")
            turned(g, e + np.array([0, 0.010, 0]), e - np.array([0, 0.008, 0]), [(0, 0.0032), (0.2, 0.0054), (0.8, 0.0054), (1, 0.0034)], 10, S(0.08, 0.08, 0.085))
            g.mark(skirt)
            g.mat("canvas")
        g.mat("kabat")
    g.mark(skirt)
    return g


def strap_point(C, a, y, off):
    """Where a basket's strap lies on the coat: angle a, height y, off over the cloth."""
    cape = 0.0082 if C.tier in (2, 6) and y > 0.600 else 0.0
    return C.at(a, C.down(y, a), off + cape)


# --- the people of the village ---------------------------------------------------------------------------

LINEN = S(0.93, 0.92, 0.88) + (0.0,)
TIE = S(0.40, 0.05, 0.065) + (0.0,)
OIL = S(0.10, 0.085, 0.07) + (0.0,)


def shaded(g, C, tier, base=DYE, stain=0.0):
    """The cloth's colour: darker in the folds, and on a work coat the marks of the work."""
    def tone(p, b=base, k0=1.0):
        y = p[1]
        k = k0 * (1.0 + 0.05 * fbm(p, 11, 2))
        a = math.atan2(p[0], p[2] / FLAT)
        if y < BELLY:
            r = math.hypot(p[0], p[2] / FLAT)
            k *= 1.0 - 0.34 * smooth(0.006, -0.010, r - (body_r(BELLY) + OFF) + 0.018 * smooth(0.72, 0.97, abs(math.sin(a)))) * smooth(BELLY, 0.38, y)
        c = dim(b, k)
        if stain:
            m = stain * smooth(0.10, 0.50, fbm(p, 19, 9) + 0.4 * smooth(0.10, 0.0, abs(y - 0.50)) - 0.30) * smooth(1.6, 0.7, abs(a))
            c = mix(c, OIL, m)
        return c
    return tone


def wrapped(g, C, tier, tone):
    """The garment itself: it goes round the body whole, with its hem turned up and its lining."""
    n = len(C.s)
    rows = [[g.vert(C.P[j, i], tone(C.P[j, i])) for i in range(NA)] for j in range(n)]
    uv = lambda i, j: (TAU * i / NA * 0.28, C.s[min(j, n - 1)])
    for j in range(n - 1):
        for i in range(NA):
            k = (i + 1) % NA
            g.face((rows[j][k], rows[j][i], rows[j + 1][i], rows[j + 1][k]), [uv(i + 1, j), uv(i, j), uv(i, j + 1), uv(i + 1, j + 1)])
    prev = rows[-1]
    lin = LINING[tier]
    for dn, dy, f, c in ((-0.0016, -0.0016, 0.72, DYE), (-0.0042, -0.0004, 0.45, DYE), (-0.0052, 0.030, 0.50, lin), (-0.0075, 0.085, 0.16, lin)):
        cur = []
        for i in range(NA):
            jj = n - 1 if dy < 0.01 else n - 1 - int(round(dy / STEP))
            p = C.P[jj, i] + C.N[jj, i] * dn
            cur.append(g.vert(p + np.array([0, dy if dy < 0.01 else 0, 0]), dim(c, f)))
        for i in range(NA):
            k = (i + 1) % NA
            g.face((prev[k], prev[i], cur[i], cur[k]), [(i * 0.012 + 0.012, 0), (i * 0.012, 0), (i * 0.012, 0.01), (i * 0.012 + 0.012, 0.01)])
        prev = cur
    mid = g.vert((0, HEM[tier] + 0.095, 0), dim(lin, 0.10))
    for i in range(NA):
        g.face((prev[(i + 1) % NA], prev[i], mid), [(0, 0), (0.01, 0), (0.005, 0.01)])
    g.mark(skirt)


def opening(g, C, half, y1, col, mat, nu=26, nv=22, off=0.0024):
    """What is worn underneath, in the wedge between the collar and where the garment closes."""
    g.mat(mat)

    def wedge(u, v):
        y = 0.858 + (y1 - 0.858) * v
        return (2 * u - 1) * half(y), C.down(y, 0.0) if v > 0 else 0.0
    sheet(g, C, wedge, nu, nv, off, col, seam=False, sides=(0, 0, 0, 0))
    g.mark(skirt)


def points(g, C, col, wide=0.52, long=0.050, mat="vaszon", high=0.0078):
    """A shirt's collar: two points."""
    g.mat(mat)
    for sx in (1, -1):
        def point(u, v, sx=sx):
            a0 = 0.055 + wide * u
            fall = long * (1 - u) ** 1.2 + 0.014
            y = 0.866 - 0.016 * (1 - smooth(0.1, 1.0, u)) - fall * v
            return sx * (a0 + 0.055 * v * (1 - u)), C.down(y, 0.0) if y < TOP else 0.0
        sheet(g, C, point, 10, 6, lambda a, s: high + 0.0022 * smooth(0.020, 0.0, s), col, sides=(1, 1, 0, 1))
    g.mark(skirt)


def lapels(g, C, half, y1, cx, tone, wide=0.300, mat="filc"):
    """From the back of the neck along the opening, then a broad point."""
    g.mat(mat)
    for sx in (1, -1):
        def lapel(u, v, sx=sx):
            y = 0.846 + (y1 - 0.846) * v
            w = wide * smooth(0.0, 0.20, v) * smooth(1.04, 0.22, v) + 0.030
            up = 0.026 * smooth(0.55, 1.0, u) * smooth(0.55, 0.10, v)        # its point turns upwards
            return sx * (half(y) - 0.022 + w * u) + cx * 0.20 * smooth(0.6, 1.0, v), C.down(y + up, 0.0)
        hi = 0.0118 if sx > 0 else 0.0104
        sheet(g, C, lapel, 12, 26, lambda a, s, hi=hi: hi, lambda a, s, p: tone(p), sides=(1, 1, 1, 1))
    g.mark(skirt)


def felolto():
    """An overcoat done up on the left with two rows of three buttons. The shirt, the tie and the lapels
    are laid on it, each a little higher than the last."""
    C = Cloth(3)
    g = Worn()
    g.mat("filc")
    tone = shaded(g, C, 3)
    wrapped(g, C, 3, tone)
    S_ = C.s[-1]
    Y0 = 0.632                                       # where the coat closes
    CX = -0.215                                      # the edge of the upper front
    s0 = C.down(Y0, 0.0)
    sheet(g, C, lambda u, v: (CX + 0.64 * u, s0 - 0.010 + (S_ - 0.0015 - s0 + 0.010) * v), 14, 40,
          lambda a, s: 0.0056 * smooth(0.425, 0.300, a), lambda a, s, p: tone(p), sides=(1, 0, 0, 1))
    g.mark(skirt)
    half = lambda y: 0.020 + 0.60 * smooth(Y0 - 0.02, 0.852, y) ** 0.92       # how wide it is at a height (angle)
    pleat = lambda a: 1.0 - 0.16 * smooth(0.012, 0.0, abs(abs(a) - 0.115))
    opening(g, C, half, Y0 - 0.012, lambda a, s, p: dim(LINEN, (0.90 + 0.10 * smooth(0.05, 0.30, abs(a))) * pleat(a)), "vaszon")
    # the tie, a little askew, its knot, and a pin across it
    lean = lambda v: 0.012 * math.sin(v * 2.2)
    g.mat("vaszon")
    sheet(g, C, lambda u, v: ((u - 0.5) * (0.115 + 0.150 * v) + lean(v), C.down(0.822, 0.0) + (C.down(Y0 - 0.02, 0.0) - C.down(0.822, 0.0)) * v), 10, 26,
          lambda a, s: 0.0054 + 0.0030 * math.cos(min(1.0, abs(a) / 0.12) * 1.4), lambda a, s, p: dim(TIE, 1.0 + 0.10 * fbm(p, 40, 3)), seam=False, sides=(1, 1, 1, 0))
    kp, kn = C.at(0.0, C.down(0.826), 0.0105)
    knot = []
    for (h, w, o) in ((0.0150, 0.0165, -0.006), (0.0120, 0.0190, 0.0010), (0.0, 0.0165, 0.0050), (-0.0125, 0.0120, 0.0024), (-0.0150, 0.0105, -0.006)):
        knot.append([g.vert(kp + np.array([w * math.sin(q), h, 0]) + kn * (o + 0.0055 * math.cos(q)), dim(TIE, 0.9 + 6.0 * h)) for q in np.linspace(-1.5, 1.5, 9)])
    for j in range(len(knot) - 1):
        for i in range(8):
            g.face((knot[j][i], knot[j + 1][i], knot[j + 1][i + 1], knot[j][i + 1]), [(i * 0.004, j * 0.01), (i * 0.004, j * 0.01 + 0.01), (i * 0.004 + 0.004, j * 0.01 + 0.01), (i * 0.004 + 0.004, j * 0.01)])
    g.mark(skirt)
    g.mat("steel")
    pin = [C.at(lean(0.62) + (q / 6 - 0.5) * 0.17, C.down(0.704, 0.0), 0.0100)[0] for q in range(7)]
    tube(g, pin, 0.0011, 6, S(0.80, 0.66, 0.34), ry=0.0022, up=(0, 1, 0))
    g.mark(skirt)
    points(g, C, lambda a, s, p: LINEN)
    lapels(g, C, half, Y0 - 0.018, CX, tone)
    for y in (0.590, 0.500, 0.410):                  # two rows of three
        for a in (CX + 0.075, CX + 0.40):
            p, nn = C.at(a, C.down(y, a), 0.0058 if a < 0.1 else 0.0050)
            button(g, p, nn, 0.0120, S(0.10, 0.075, 0.060))
    g.mark(skirt)
    g.mat("filc")
    for sx in (1, -1):                               # pockets with straight flaps
        m = sx * 0.86
        y0 = C.down(0.452, m)
        sheet(g, C, lambda u, v: (m + sx * (u - 0.5) * 0.46, y0 + 0.040 * v + 0.006 * math.sin(math.pi * u) * v), 14, 5, 0.0062, lambda a, s, p: tone(p), sides=(1, 1, 1, 1))
    g.mark(skirt)
    for sx in (1, -1):
        long_sleeve(g, sx, "filc", cuff=True)
    turned_collar(g, C, "filc", 0.62, 3)
    return g


def kopeny():
    """The master's blue work coat: one row of buttons, patch pockets with what one needs in them, a check
    shirt and a knitted waistcoat showing at the neck. It has been washed more often than the oil liked."""
    C = Cloth(4)
    g = Worn()
    g.mat("vaszon")
    tone = shaded(g, C, 4, stain=0.42)
    wrapped(g, C, 4, tone)
    S_ = C.s[-1]
    Y0, CX = 0.690, -0.085
    s0 = C.down(Y0, 0.0)
    sheet(g, C, lambda u, v: (CX + 0.40 * u, s0 - 0.010 + (S_ - 0.0015 - s0 + 0.010) * v), 10, 40,
          lambda a, s: 0.0040 * smooth(0.315, 0.200, a), lambda a, s, p: tone(p), sides=(1, 0, 0, 1))
    g.mark(skirt)
    half = lambda y: 0.020 + 0.58 * smooth(Y0 - 0.02, 0.852, y) ** 0.9
    wool = S(0.40, 0.26, 0.13) + (0.0,)
    ribs = lambda a, s, p: dim(wool, 0.82 + 0.18 * math.sin(a * 150.0) if abs(a) > 0.045 else 0.7)
    opening(g, C, half, Y0 - 0.012, ribs, "kotott", nu=44)
    # the shirt above the waistcoat: a check drawn thread by thread is too fine for paint, so a plain one
    shirt = S(0.80, 0.74, 0.60) + (0.0,)
    g.mat("vaszon")
    sheet(g, C, lambda u, v: ((2 * u - 1) * (0.42 * (1 - v) + 0.03), C.down(0.858 - 0.085 * v, 0.0) if v > 0 else 0.0), 18, 10, 0.0046, lambda a, s, p: dim(shirt, 0.95), seam=False, sides=(1, 1, 0, 1))
    g.mark(skirt)
    points(g, C, lambda a, s, p: shirt, long=0.044, high=0.0088)
    for y in (0.822, 0.796):
        p, nn = C.at(0.0, C.down(y), 0.0056)
        button(g, p, nn, 0.0052, S(0.85, 0.82, 0.72))
    g.mark(skirt)
    lapels(g, C, half, Y0 - 0.010, CX, tone, wide=0.235, mat="vaszon")
    for y in (0.655, 0.570, 0.485, 0.400, 0.315):
        p, nn = C.at(CX + 0.080, C.down(y, 0.0), 0.0042)
        button(g, p, nn, 0.0098, S(0.055, 0.075, 0.13))
    g.mark(skirt)
    g.mat("vaszon")
    for sx in (1, -1):                               # big patch pockets, pulled out of shape
        m = sx * 0.80
        y0 = C.down(0.478, m)

        def pocket(u, v, m=m, y0=y0, sx=sx):
            w = 0.33 - 0.030 * smooth(0.80, 1.0, v) ** 2
            return m + sx * (u - 0.5) * 2 * w, y0 + 0.010 * math.sin(math.pi * u) * (1 - v) + 0.128 * v
        sheet(g, C, pocket, 16, 12, lambda a, s: 0.0052 + 0.0040 * math.sin(math.pi * min(1.0, max(0.0, (s - y0) / 0.128))), lambda a, s, p: tone(p), sides=(1, 1, 1, 1))
        sheet(g, C, lambda u, v, m=m, y0=y0, sx=sx: (m + sx * (u - 0.5) * 0.66, y0 + 0.010 * math.sin(math.pi * u) + 0.017 * v), 16, 2, 0.0078, lambda a, s, p: tone(p, k0=0.92), sides=(1, 1, 1, 1))
        g.mark(skirt)
    m, y0 = 0.52, C.down(0.690, 0.52)                # the breast pocket on his heart's side
    g.mat("vaszon")
    sheet(g, C, lambda u, v: (m + (u - 0.5) * 0.30, y0 + 0.078 * v), 9, 8, 0.0056, lambda a, s, p: tone(p), sides=(1, 1, 1, 1))
    g.mark(skirt)
    # a flat red pencil, a screwdriver and a folding rule stick out of it
    def stick(a, y1, off):
        return C.at(a, C.down(0.660, a), off)[0], C.at(a + 0.006, C.down(y1, a), off + 0.001)[0]
    a, b = stick(0.445, 0.735, 0.0042)
    g.mat("painted")
    tube(g, [a, b], 0.0030, 8, S(0.62, 0.07, 0.05), ry=0.0019, up=(0, 0, 1))
    c = b + (b - a) / np.linalg.norm(b - a) * 0.0105
    turned(g, b, c, [(0, 0.0026), (0.7, 0.0010), (1, 0.0004)], 8, S(0.78, 0.60, 0.38))
    a, b = stick(0.520, 0.716, 0.0050)
    turned(g, a, b, [(0, 0.0040), (0.80, 0.0056), (0.95, 0.0058), (1.0, 0.0040)], 12, S(0.86, 0.50, 0.05))
    a, b = stick(0.600, 0.730, 0.0044)
    tube(g, [a, b], 0.0060, 8, S(0.86, 0.72, 0.30), ry=0.0030, up=(0, 0, 1), square=0.6, caps="flat")
    g.mark(skirt)
    for sx in (1, -1):
        long_sleeve(g, sx, "vaszon", cuff=False)
    turned_collar(g, C, "vaszon", 1.0, 4)
    return g


def otthonka(sash=False):
    """What the women of the village have worn at home for sixty years: a sleeveless flowered house dress of
    a stuff that never wears out, buttoned down the front, over a white blouse with short sleeves. The mayor
    wears hers with the ribbon of her office."""
    C = Cloth(5)
    g = Worn()
    g.mat("viragos")
    tone = shaded(g, C, 5)
    wrapped(g, C, 5, tone)
    S_ = C.s[-1]
    Y0 = 0.700
    s0 = C.down(Y0, 0.0)
    trim = S(0.92, 0.88, 0.78) + (0.0,)
    half = lambda y: 0.030 + 0.52 * smooth(Y0 - 0.02, 0.852, y) ** 0.85
    opening(g, C, half, Y0 - 0.012, lambda a, s, p: dim(LINEN, 1.0 - 0.20 * smooth(0.010, 0.0, abs(a))), "vaszon")
    points(g, C, lambda a, s, p: LINEN, wide=0.62, long=0.030)
    # the front, its white piping and big buttons
    g.mat("viragos")
    sheet(g, C, lambda u, v: (-0.115 + 0.23 * u, s0 + (S_ - 0.0015 - s0) * v), 6, 44, 0.0032, lambda a, s, p: tone(p), seam=False, sides=(1, 1, 1, 1))
    g.mark(skirt)
    g.mat("vaszon")
    for sx in (1, -1):
        line = [C.at(sx * 0.120, s0 + (S_ - 0.004 - s0) * t, 0.0030)[0] for t in np.linspace(0, 1, 40)]
        tube(g, line, 0.0026, 6, trim, caps="round")
        edge = [C.at(sx * (half(y) + 0.004), C.down(y, 0.0), 0.0030)[0] for y in np.linspace(0.852, Y0 - 0.004, 22)]
        tube(g, edge, 0.0032, 6, trim, caps="round")
    g.mark(skirt)
    for y in (0.672, 0.600, 0.528, 0.456, 0.384, 0.312):
        p, nn = C.at(0.0, C.down(y), 0.0034)
        button(g, p, nn, 0.0120, S(0.90, 0.86, 0.74))
    g.mark(skirt)
    for sx in (1, -1):                               # round pockets with piping along the top
        m, y0 = sx * 0.62, C.down(0.480, sx * 0.62)

        def pocket(u, v, m=m, y0=y0, sx=sx):
            w = 0.250 * math.sqrt(max(0.0, 1.0 - (0.86 * smooth(0.35, 1.0, v)) ** 2))
            return m + sx * (u - 0.5) * 2 * w, y0 + 0.118 * v
        g.mat("viragos")
        sheet(g, C, pocket, 16, 14, lambda a, s: 0.0046 + 0.0030 * math.sin(math.pi * min(1.0, max(0.0, (s - y0) / 0.118))), lambda a, s, p: tone(p), sides=(1, 1, 1, 1))
        g.mark(skirt)
        g.mat("vaszon")
        tube(g, [C.at(m + (q / 10 - 0.5) * 0.50, y0, 0.0050)[0] for q in range(11)], 0.0030, 6, trim)
        g.mark(skirt)
    # a handkerchief in one of them
    p0, n0 = C.at(-0.62, C.down(0.487, -0.62), 0.0040)
    for k, (dx, dy) in enumerate(((-0.016, 0.018), (0.002, 0.027), (0.017, 0.015))):
        tip = p0 + np.array([dx, dy, 0]) + n0 * 0.002
        a, b = p0 + np.array([dx - 0.013, -0.006, 0]), p0 + np.array([dx + 0.013, -0.006, 0])
        q = [g.vert(x + n0 * (0.0012 * k + d), dim(LINEN, c)) for x, d, c in ((a, 0, 0.8), (b, 0, 0.8), (tip, 0.0015, 1.0), (a, -0.002, 0.7), (b, -0.002, 0.7), (tip, -0.0005, 0.8))]
        g.face((q[0], q[1], q[2]), [(0, 0), (0.02, 0), (0.01, 0.02)])
        g.face((q[4], q[3], q[5]), [(0, 0), (0.02, 0), (0.01, 0.02)])
        g.face((q[1], q[4], q[5], q[2]), [(0, 0), (0.002, 0), (0.002, 0.02), (0, 0.02)])
        g.face((q[3], q[0], q[2], q[5]), [(0, 0), (0.002, 0), (0.002, 0.02), (0, 0.02)])
    g.mark(skirt)
    if sash:
        # the white satin sash of the parade, MAYOR sewn on it, a gold fringe where it is pinned together
        g.mat("vaszon")
        RED, WHI, BLU = S(0.70, 0.06, 0.06) + (0.0,), S(0.94, 0.93, 0.90) + (0.0,), S(0.08, 0.16, 0.42) + (0.0,)
        top, low = 0.828, 0.470

        def where(t):
            """Once round her: from the right shoulder across the chest to the left hip and up the back."""
            a = -1.02 + 2.28 * t if t <= 1.0 else 1.26 + (TAU - 2.28) * (t - 1.0)
            y = top + (low - top) * (0.5 - 0.5 * math.cos(math.pi * t)) if t <= 1.0 else low + (top - low) * (0.5 - 0.5 * math.cos(math.pi * (t - 1.0)))
            return a, y
        NT, W = 120, 0.076
        rows, uvr = [], []
        cross = [(-0.5, -0.004), (-0.498, 0.7), (-0.40, 1.0), (-0.395, 1.0), (-0.33, 1.0), (-0.325, 1.0), (0.0, 1.05), (0.325, 1.0), (0.33, 1.0), (0.395, 1.0), (0.40, 1.0), (0.498, 0.7), (0.5, -0.004)]
        cc = [BLU, BLU, BLU, RED, RED, WHI, WHI, WHI, RED, RED, BLU, BLU, BLU]

        def on_sash(t, w, h):
            """A place on it: t along, w across (-0.5..0.5), h out of the cloth."""
            a, y = where(t)
            a2, y2 = where((t + 0.01) % 2.0)
            d = np.array([((a2 - a + math.pi) % TAU - math.pi) * 0.27, y2 - y])
            d /= np.linalg.norm(d)
            aa, yy = a - d[1] * w * W / 0.27, min(0.853, y + d[0] * w * W)
            return C.at(aa, C.down(yy, aa), h)[0]
        for i in range(NT):
            rows.append([g.vert(on_sash(2.0 * i / NT, w, 0.0072 * h if h > 0 else 0.0), dim(c, 0.92 + 0.08 * math.sin(i * 1.7))) for (w, h), c in zip(cross, cc)])
        for i in range(NT):
            k = (i + 1) % NT
            for q in range(len(cross) - 1):
                g.face((rows[i][q], rows[k][q], rows[k][q + 1], rows[i][q + 1]), [(i * 0.012, q * 0.006), (i * 0.012 + 0.012, q * 0.006), (i * 0.012 + 0.012, q * 0.006 + 0.006), (i * 0.012, q * 0.006 + 0.006)])
        g.mark(skirt)
        # her office, in blue cord
        oval = [(0.36 + 0.36 * math.cos(q), 0.5 + 0.5 * math.sin(q)) for q in np.linspace(0, TAU, 15)]
        word = ((0.78, [[(0, 0), (0, 1), (0.39, 0.32), (0.78, 1), (0.78, 0)]]), (0.72, [[(0, 0), (0.36, 1), (0.72, 0)], [(0.13, 0.34), (0.59, 0.34)]]), (0.70, [[(0, 1), (0.35, 0.48), (0.70, 1)], [(0.35, 0.48), (0.35, 0)]]),
                (0.72, [oval]), (0.66, [[(0, 0), (0, 1), (0.38, 1), (0.58, 0.92), (0.64, 0.75), (0.58, 0.58), (0.38, 0.50), (0, 0.50)], [(0.33, 0.50), (0.66, 0)]]))
        high = 0.043                                 # how tall the letters are
        long = sum(w for w, _ in word) + 0.30 * (len(word) - 1)
        step = high / 0.72 * 0.98                    # a letter's height, as a share of the way from shoulder to hip
        x0 = 0.50 - long * step / 2
        for w, strokes in word:
            for line in strokes:
                pts = []
                for a, b in zip(line, line[1:]):
                    n = max(1, int(math.dist(a, b) / 0.25))
                    pts += [(a[0] + (b[0] - a[0]) * i / n, a[1] + (b[1] - a[1]) * i / n) for i in range(n)]
                pts.append(line[-1])
                tube(g, [on_sash(x0 + x * step, (y - 0.5) * high / W, 0.0080) for x, y in pts], 0.0029, 6, BLU, ry=0.0016, up=(0, 0, 1))
            x0 += (w + 0.30) * step
        g.mark(skirt)
        # the rosette on the hip, with a little gilded snail in its middle
        rc, rn = C.at(1.10, C.down(0.492, 1.10), 0.0090)
        e1 = unit(np.cross(rn, np.array([0, 1.0, 0])))
        e2 = np.cross(rn, e1)
        for ring_, (r0, r1, c) in enumerate(((0.026, 0.036, RED), (0.015, 0.027, WHI), (0.004, 0.016, BLU))):
            m = 40
            inner = [g.vert(rc + (e1 * math.cos(TAU * i / m) + e2 * math.sin(TAU * i / m)) * r0 + rn * (0.0040 + 0.0018 * ring_), dim(c, 0.75)) for i in range(m)]
            outer = [g.vert(rc + (e1 * math.cos(TAU * i / m) + e2 * math.sin(TAU * i / m)) * r1 * (1 + 0.03 * (i % 2)) + rn * (0.0012 + 0.0024 * (i % 2) + 0.0016 * ring_), dim(c, 1.0 - 0.25 * (i % 2))) for i in range(m)]
            for i in range(m):
                k = (i + 1) % m
                g.face((inner[i], outer[i], outer[k], inner[k]), [(i * 0.004, 0), (i * 0.004, 0.01), (i * 0.004 + 0.004, 0.01), (i * 0.004 + 0.004, 0)])
        g.mark(skirt)
        g.mat("arany")
        gold = S(0.90, 0.68, 0.26)
        spiral = [rc + rn * (0.0090 + 0.0012 * (1 - t)) + (e1 * math.cos(t * 13.0) + e2 * math.sin(t * 13.0)) * (0.0012 + 0.0078 * t) for t in np.linspace(0, 1, 34)]
        tube(g, spiral, 0.0016, 6, gold)
        for i in range(13):                         # the fringe under it
            q = rc + e1 * (i - 6) * 0.0042 - np.array([0, 0.030, 0]) + rn * 0.0010
            tube(g, [q, q - np.array([0, 0.017 + 0.003 * (i % 2), 0]) + rn * 0.0014], 0.0014, 5, gold)
        g.mark(skirt)
    for sx in (1, -1):                               # the blouse's puffed sleeve
        side = "arm.L" if sx > 0 else "arm.R"
        sd = 1.3 if sx > 0 else 4.1
        g.mat("vaszon")
        r = lambda s, a, j=0: key(s, ((0.0, 0.0640), (0.22, 0.0760), (0.42, 0.0740), (0.56, 0.0580), (0.62, 0.0520), (0.66, 0.0530))) + 0.0030 * math.sin(a * 11.0 + sd) * smooth(0.10, 0.50, s) * smooth(0.70, 0.52, s)
        rows = limb(g, sx, list(np.linspace(0.0, 0.66, 20)), r, lambda s, a, p: dim(LINEN, 1.0 - 0.16 * smooth(0.50, 0.58, s) * smooth(0.64, 0.58, s)), seg=30)
        prev = rows[-1]
        seg = len(prev)
        for off, s, k in ((-0.0030, 0.664, 0.75), (-0.0080, 0.62, 0.35)):
            cur = [g.vert(ring(sx, s, TAU * i / seg, r(0.66, TAU * i / seg) + off)[0], dim(LINEN, k)) for i in range(seg)]
            for i in range(seg):
                q = (i + 1) % seg
                f = (prev[i], prev[q], cur[q], cur[i])
                t = [(i * 0.012, 0), (i * 0.012 + 0.012, 0), (i * 0.012 + 0.012, 0.004), (i * 0.012, 0.004)]
                g.face(f if sx > 0 else f[::-1], t if sx > 0 else t[::-1])
            prev = cur
        g.mark(side)
        # the armhole of the dress lies over it, with its piping
        g.mat("viragos")
        limb(g, sx, [0.0, 0.05, 0.10, 0.135, 0.140], lambda s, a, j: (0.0690, 0.0735, 0.0765, 0.0775, 0.0700)[j], lambda s, a, p: tone(p), seg=30)
        g.mark(side)
        g.mat("vaszon")
        hole = [ring(sx, 0.137, TAU * i / 30, 0.0778)[0] for i in range(30)]
        tube(g, hole, 0.0026, 6, trim, closed=True)
        g.mark(side)
    return g


def long_sleeve(g, sx, mat, cuff):
    """A coat's sleeve. With cuff: a town coat's, three small buttons at the back and a finger's breadth of
    white shirt; else a work coat's, one button."""
    sd = 1.3 if sx > 0 else 4.1
    shape = ((0.0, 0.0660), (0.5, 0.0630), (1.0, 0.0565), (1.45, 0.0525), (1.80, 0.0490))
    r = lambda s, a, j=0: key(s, shape) + creases(s, a, 0.85 if cuff else 1.05, sd)
    side = "arm.L" if sx > 0 else "arm.R"
    g.mat(mat)

    def tone(s, a, p):
        c = dim(DYE, 1.0 - 0.10 * smooth(0.25, 0.0, s) + 0.05 * fbm(p, 14, 3))
        return c if cuff else mix(c, OIL, 0.34 * smooth(1.2, 1.75, s) * smooth(0.0, 0.5, fbm(p, 26, 5 + sx)))
    rows = limb(g, sx, list(np.linspace(0.0, 1.80, 44)), r, tone)
    seg = len(rows[-1])
    prev = rows[-1]
    for off, s, k in ((-0.0022, 1.812, 0.8), (-0.0052, 1.806, 0.45), (-0.0080, 1.72, 0.16)):
        cur = [g.vert(ring(sx, s, TAU * i / seg, r(1.80, TAU * i / seg) + off)[0], dim(DYE, k)) for i in range(seg)]
        for i in range(seg):
            q = (i + 1) % seg
            f = (prev[i], prev[q], cur[q], cur[i])
            t = [(i * 0.0165, 0), ((i + 1) * 0.0165, 0), ((i + 1) * 0.0165, 0.004), (i * 0.0165, 0.004)]
            g.face(f if sx > 0 else f[::-1], t if sx > 0 else t[::-1])
        prev = cur
    # a seam round the turned-back cuff
    limb(g, sx, [1.560, 1.562, 1.572, 1.578, 1.580], lambda s, a, j: r(s, a) + (-0.003, 0.0012, 0.0016, 0.0010, -0.003)[j], lambda s, a, p: dim(DYE, 0.80))
    g.mark(side)
    if cuff:
        g.mat("vaszon")
        limb(g, sx, [1.74, 1.80, 1.845, 1.858, 1.855, 1.80], lambda s, a, j: (0.0408, 0.0412, 0.0414, 0.0402, 0.0380, 0.0370)[j], lambda s, a, p: LINEN)
        g.mark(side)
    for s in (1.62, 1.68, 1.74) if cuff else (1.69,):
        p, nn = ring(sx, s, -0.75, r(s, -0.75) + 0.0004)
        button(g, p, nn, 0.0062, S(0.10, 0.075, 0.060) if cuff else S(0.055, 0.075, 0.13))
    g.mark(side)


def turned_collar(g, C, mat, dark, tier):
    """A coat's collar: up round the back of the neck and down over the lapels."""
    g.mat(mat)
    N = 84
    lo, hi = 0.47, TAU - 0.47
    rows, uv = [], []
    sec = [(-0.020, -0.004), (-0.008, 0.000), (-0.0050, 0.013), (-0.0030, 0.030), (0.0025, 0.0405), (0.0090, 0.0390), (0.0135, 0.0270),
           (0.0165, 0.004), (0.0185, -0.024), (0.0180, -0.030), (0.0140, -0.029), (0.0100, -0.018)]
    sh = [0.25, 0.35, 0.45, 0.60, 0.80, 0.86, 0.86, 0.86, 0.78, 0.84, 0.45, 0.3]
    for i in range(N + 1):
        t = i / N
        a = lo + (hi - lo) * t
        b = abs((a + math.pi) % TAU - math.pi)
        p0, _ = C.at(a, C.down(0.848, a))
        d = np.array([math.sin(a), 0.0, math.cos(a) * FLAT])
        low = -0.030 * (1 - smooth(0.45, 1.5, b))
        lie = smooth(0.42, 1.15, b)                      # in front it lies flat on the lapels
        row, ur = [], []
        for q, (o, h) in enumerate(sec):
            h = h * (0.42 + 0.58 * lie) if h > 0 else h * (1.0 + 0.35 * (1 - lie))
            y = p0[1] + h + low
            base = body_r(max(y, BELLY)) + OFF - math.hypot(p0[0], p0[2] / FLAT)
            p = np.array([p0[0], 0, p0[2]]) + d * (o * (0.75 + 0.25 * lie) + 0.0035 * (1 - lie) * (q > 3) + max(0.0, base) + 0.0008 * math.sin(a * 9 + q)) + np.array([0, y, 0])
            row.append(g.vert(p, dim(DYE if q > 2 else LINING[tier], sh[q] * dark * (1 + 0.04 * fbm(p, 14, 6)))))
            ur.append((a * 0.28, q * 0.010))
        rows.append(row)
        uv.append(ur)
    m = len(rows[0])
    for i in range(N):
        for q in range(m - 1):
            g.face((rows[i][q], rows[i][q + 1], rows[i + 1][q + 1], rows[i + 1][q]), [uv[i][q], uv[i][q + 1], uv[i + 1][q + 1], uv[i + 1][q]])
    for r, fl in ((rows[0], True), (rows[-1], False)):
        f = r if fl else r[::-1]
        g.face(list(f), [(g.v[x][0], g.v[x][1]) for x in f])
    g.mark(skirt)
