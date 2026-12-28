# The American woodcock in Blender: a plump bird of the night with a long bill and big eyes set far back.
# Its skin is two smooth bodies (the trunk with the neck, and the head), and over them lie some thousand
# feathers, each one modelled, in rows like tiles; the folded wings are shells of coverts over it, the
# spread ones have their ten primaries, ten secondaries and the rows that cover their quills.
#
#   blender -b --factory-startup --python tools/blender/szalonka.py -- assets/animals/szalonka.glb
#
# Everything is a little over life size, as the snails are. Game axes: x to its right, y up, bill to -z.
# Bones: body, neck, head, jaw, tail, and .L/.R of wing (folded), arm, fore, hand (spread), thigh, shin, foot.
# Meshes: sz_bor (skin), sz_toll (the body's feathers), sz_csukva (folded wings), sz_szarny (spread wings),
# sz_szem (eyes, see szem.gdshader), sz_csor (bill and legs).
# A feather's UV: across -1..1 (as 0..1) and along 0..1; UV2: its pattern (whole part) and its own number.

import math
import os
import sys

import bpy
import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import allat_kit as kit  # noqa: E402
from allat_kit import fbm, mix, ss  # noqa: E402

OUT = sys.argv[sys.argv.index("--") + 1]
rng = np.random.default_rng(11)

# --- the paint (picked by eye, sRGB) ------------------------------------------------------------------
BUFF = np.array([0.80, 0.55, 0.34])         # breast
RUST = np.array([0.68, 0.36, 0.17])         # flanks, the lining of the wings
CREAM = np.array([0.86, 0.74, 0.56])        # chin, under the tail
BLACK = np.array([0.085, 0.066, 0.055])
BROWN = np.array([0.42, 0.265, 0.155])
SILVER = np.array([0.56, 0.51, 0.44])       # the stripes down its back
FACE = np.array([0.72, 0.56, 0.39])
HORN = np.array([0.62, 0.44, 0.34])
FLESH = np.array([0.74, 0.52, 0.42])

# kinds of feathers (toll.gdshader knows them by number)
PLAIN, MANTLE, SCAPULAR, COVERT, FLIGHT, TAIL, CROWN, DOWN = range(8)


def unit(v):
    v = np.asarray(v, float)
    return v / max(np.linalg.norm(v), 1e-9)


# --- the skin: rings round a line ---------------------------------------------------------------------
# z, y, half width, half height up, half height down, how far the ring leans (degrees from upright)
TRUNK = np.array([
    (0.130, 0.109, 0.012, 0.010, 0.010, 4.0),
    (0.113, 0.114, 0.034, 0.024, 0.025, 4.0),
    (0.086, 0.121, 0.055, 0.043, 0.049, 6.0),
    (0.050, 0.130, 0.073, 0.058, 0.071, 9.0),
    (0.012, 0.140, 0.084, 0.065, 0.083, 13.0),
    (-0.028, 0.150, 0.087, 0.066, 0.085, 18.0),
    (-0.062, 0.163, 0.080, 0.062, 0.077, 28.0),
    (-0.086, 0.181, 0.066, 0.054, 0.061, 42.0),
    (-0.100, 0.200, 0.053, 0.046, 0.047, 58.0),
    (-0.106, 0.218, 0.041, 0.038, 0.036, 72.0),
    (-0.108, 0.230, 0.025, 0.023, 0.022, 80.0),
])


def spline(tab, n):
    """The table's rows run through smoothly: n rows, evenly spaced along the line."""
    m = len(tab)
    fine = []
    for i in range(m - 1):
        p0, p1, p2, p3 = tab[max(i - 1, 0)], tab[i], tab[i + 1], tab[min(i + 2, m - 1)]
        for s in range(24):
            t = s / 24.0
            fine.append(0.5 * ((2 * p1) + (-p0 + p2) * t + (2 * p0 - 5 * p1 + 4 * p2 - p3) * t * t + (-p0 + 3 * p1 - 3 * p2 + p3) * t ** 3))
    fine.append(tab[-1])
    fine = np.array(fine)
    d = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(fine[:, :2], axis=0), axis=1))])
    at = np.linspace(0, d[-1], n)
    return np.stack([np.interp(at, d, fine[:, k]) for k in range(fine.shape[1])], 1), d[-1]


class Tube:
    """A closed body of rings: at(s 0..1 from the tail on, a round it: 0 = its back, + to the right)."""

    def __init__(self, tab):
        self.t, self.long = spline(tab, 220)

    def row(self, s):
        k = np.clip(s, 0, 1) * (len(self.t) - 1)
        i = int(min(k, len(self.t) - 2))
        return self.t[i] + (self.t[i + 1] - self.t[i]) * (k - i)

    def at(self, s, a):
        z, y, w, hu, hd, lean = self.row(s)
        c, q = math.cos(a), math.sin(a)
        h = (hu if c > 0 else hd) * c
        # a little fuller than an ellipse
        k = 1.0 + 0.035 * math.sin(2 * a) ** 2
        l = math.radians(lean)
        return np.array([w * q * k, y + h * k * math.cos(l), z + h * k * math.sin(l)])

    def frame(self, s, a):
        """(point, way back along the body, outwards)"""
        e, f = 0.006, 0.02
        p = self.at(s, a)
        t = unit(self.at(max(s - e, 0), a) - self.at(min(s + e, 1), a))
        r = self.at(s, a + f) - self.at(s, a - f)
        n = unit(np.cross(t, unit(r)))
        mid = np.array([0, self.row(s)[1], self.row(s)[0]])
        if n @ (p - mid) < 0:
            n = -n
        return p, t, n

    def round(self, s):
        _, _, w, hu, hd, _ = self.row(s)
        return math.pi * (3 * (w + (hu + hd) / 2) - math.sqrt((3 * w + (hu + hd) / 2) * (w + 3 * (hu + hd) / 2)))


BILL_DOWN = math.radians(27.0)
HEAD_AT = np.array([0.0, 0.238, -0.117])
FWD = np.array([0.0, -math.sin(BILL_DOWN), -math.cos(BILL_DOWN)])     # where the bill points
UPW = np.array([0.0, math.cos(BILL_DOWN), -math.sin(BILL_DOWN)])
SIDE = np.array([1.0, 0.0, 0.0])
# the head along the bill's line: how far ahead of its middle, half width, up, down
HEAD = np.array([
    (-0.0500, 0.004, 0.006, 0.004, 0.000),
    (-0.0440, 0.021, 0.022, 0.020, 0.000),
    (-0.0300, 0.0345, 0.0355, 0.031, 0.000),
    (-0.0100, 0.0410, 0.0415, 0.035, 0.000),
    (0.0100, 0.0395, 0.0395, 0.033, 0.000),
    (0.0280, 0.0310, 0.0320, 0.0265, -0.001),
    (0.0420, 0.0205, 0.0205, 0.0175, -0.002),
    (0.0520, 0.0110, 0.0115, 0.0105, -0.003),
    (0.0570, 0.0060, 0.0066, 0.0066, -0.003),
])


class Head(Tube):
    def __init__(self):
        m = len(HEAD)
        fine = []
        for i in range(m - 1):
            p0, p1, p2, p3 = HEAD[max(i - 1, 0)], HEAD[i], HEAD[i + 1], HEAD[min(i + 2, m - 1)]
            for s in range(24):
                t = s / 24.0
                fine.append(0.5 * ((2 * p1) + (-p0 + p2) * t + (2 * p0 - 5 * p1 + 4 * p2 - p3) * t * t + (-p0 + 3 * p1 - 3 * p2 + p3) * t ** 3))
        fine.append(HEAD[-1])
        self.t = np.array(fine)
        self.long = 0.13

    def at(self, s, a):
        f, w, hu, hd, y0 = self.row(s)
        c, q = math.cos(a), math.sin(a)
        h = (hu if c > 0 else hd) * c + y0
        return HEAD_AT + FWD * f + UPW * h + SIDE * w * q

    def frame(self, s, a):
        e, f = 0.008, 0.02
        p = self.at(s, a)
        t = unit(self.at(max(s - e, 0), a) - self.at(min(s + e, 1), a))
        r = self.at(s, a + f) - self.at(s, a - f)
        n = unit(np.cross(t, unit(r)))
        if n @ (p - (HEAD_AT + FWD * self.row(s)[0])) < 0:
            n = -n
        return p, t, n

    def round(self, s):
        _, w, hu, hd, _ = self.row(s)
        return 2 * math.pi * math.sqrt((w * w + ((hu + hd) / 2) ** 2) / 2)


trunk, head = Tube(TRUNK), Head()

EYE_R = 0.0122
_e = 1.03
EYE = HEAD_AT + FWD * -0.004 + UPW * 0.0125 + SIDE * 0.0330


def head_space(p):
    q = np.asarray(p) - HEAD_AT
    return q @ FWD, q @ UPW, q[..., 0]


# --- what colour it is where ----------------------------------------------------------------------------

def paint_head(p):
    """(colour, kind) of a point of the head."""
    f, u, x = head_space(np.asarray(p))
    ax = abs(x)
    soft = 0.5
    c = FACE.copy()
    kind = PLAIN
    # chin and throat pale
    c = c + (CREAM - c) * float(ss(-0.004, -0.022, u)) * 0.85
    # the forehead greyish, the crown black with pale bars across
    fore = float(ss(0.010, 0.030, f) * ss(0.004, 0.014, u))
    c = c + (np.array([0.60, 0.51, 0.41]) - c) * fore
    round_it = abs(math.atan2(x, u + 0.004))
    if round_it < 0.98 and -0.064 < f < 0.0265 - 0.006 * round_it:
        kind = CROWN
        bar = min(abs(f - q) for q in (0.0120, -0.0065, -0.0250, -0.0440))
        c = np.array([0.74, 0.56, 0.37]) if bar < 0.0031 else BLACK.copy()
    # a dark line from the eye to the bill, and one slanting over the cheek
    e = np.array(head_space(EYE)[:2])
    if ax > 0.010:
        k = (f - e[0]) / 0.050
        if k > 0.05:
            line = e[1] - 0.004 - 0.018 * k
            c = c + (BLACK * 1.5 - c) * float(ss(0.0050, 0.0022, abs(u - line)))
        d = abs((u - (e[1] - 0.0245)) + 0.42 * (f - e[0] + 0.004)) / 1.08
        c = c + (BLACK * 1.8 - c) * 0.85 * float(ss(0.0046, 0.0020, d) * ss(0.030, 0.022, abs(f - e[0] + 0.004)))
        # the pale ring round the eye
        r = math.hypot(f - e[0], u - e[1])
        c = c + (CREAM - c) * 0.85 * float(ss(0.0195, 0.0165, r) * ss(0.011, 0.012, r))
    return c * (0.94 + 0.12 * soft), kind


def paint_trunk(s, a, p):
    """(colour, kind) of a point of the trunk: s from the tail on, a round it (0 = its back)."""
    aa = abs(a)
    noise = float(fbm(np.array([p]) * 55.0)[0])
    kind = PLAIN
    # below: buff breast, rust flanks, cream under the tail
    c = BUFF + (RUST - BUFF) * float(ss(2.6, 1.6, aa)) * 0.75
    c = c + (CREAM - c) * float(ss(0.30, 0.12, s) * ss(2.3, 2.9, aa)) * 0.7
    c = c + (CREAM * 0.96 - c) * float(ss(0.86, 0.98, s) * ss(1.9, 2.8, aa)) * 0.5
    # above: the mantle
    up = float(ss(1.62, 1.38, aa + 0.10 * (noise - 0.5)))
    if s > 0.74:                                     # the neck: rust and grey, a dark nape
        up = float(ss(1.5, 1.2, aa))
        nape = np.array([0.55, 0.40, 0.27]) + (BLACK * 2.2 - np.array([0.55, 0.40, 0.27])) * float(ss(0.75, 0.35, aa)) * 0.8
        c = c + (nape - c) * up
        if up > 0.6 and aa < 0.8:
            kind = MANTLE
        return c * (0.9 + 0.2 * noise), kind
    if up > 0.5:
        kind = MANTLE
        c = BROWN * 0.82 + BLACK * 0.10
    return c * (0.9 + 0.2 * noise), kind


# --- feathers -------------------------------------------------------------------------------------------

class Plumage:
    def __init__(self, name):
        self.name = name
        self.v, self.f, self.n, self.uv, self.uv2, self.c, self.w = [], [], [], [], [], [], []

    def feather(self, root, along, out, long, wide, col, kind, weights, lift=0.16, curve=0.10, cup=0.16, tip=0.62,
                rows=3, cols=2, body_n=None, blend=0.55, bend=0.0, vane=1):
        """One feather from `root` along `along`, its upper side to `out`. lift: how far the tip stands off
        (radians), curve: how much it bends back down, cup: how round it is across, tip: where it is widest,
        bend: sideways (like a sabre), vane: 1 or -1, which of its edges counts as the outer one."""
        along, out = unit(along), unit(out)
        side = unit(np.cross(along, out))
        out = unit(np.cross(side, along))
        a = unit(along * math.cos(lift) + out * math.sin(lift))
        o = unit(np.cross(side, a))
        base = len(self.v)
        own = rng.random()
        nn = body_n if body_n is not None else out
        for i in range(rows + 1):
            t = i / rows
            q = np.asarray(root) + a * long * t - o * long * curve * t * t + side * long * bend * t * t
            for j in range(cols + 1):
                x = j / cols * 2 - 1
                p = q + side * x * wide * 0.5 - o * wide * cup * x * x
                self.v.append(p)
                fn = unit(o + side * x * cup * 1.6 + a * curve * 1.6 * t)
                self.n.append(unit(fn * (1 - blend) + np.asarray(nn) * blend))
                self.uv.append((x * 0.5 * vane + 0.5, 1.0 - t))
                self.uv2.append((kind + 0.5, 1.0 - own))
                self.c.append(col)
                self.w.append(weights)
        for i in range(rows):
            for j in range(cols):
                k = base + i * (cols + 1) + j
                self.f.append((k, k + 1, k + cols + 2, k + cols + 1))

    def drape(self, body, s, a, long, wide, col, kind, weights, lift=0.0040, sink=0.0016, cup=0.0010, turn=0.0, rows=3, cols=2, blend=0.60, short=1.0):
        """A feather lying on the skin from the place (s, a) on, back along it: its root `sink` under it, its
        tip `lift` above it. turn: how far it points off to the side (radians)."""
        base = len(self.v)
        own = rng.random()
        p0, t0, n0 = body.frame(s, a)
        ds = 0.02
        run = np.linalg.norm(body.at(max(s - ds, 0.0), a) - p0) / (s - max(s - ds, 0.0) + 1e-9)
        for i in range(rows + 1):
            t = i / rows
            si = s - long * t * math.cos(turn) / max(run, 1e-4)
            r = max(np.linalg.norm(body.at(max(si, 0.004), a + 0.02) - body.at(max(si, 0.004), a - 0.02)) / 0.04, 0.012)
            am = a + long * t * math.sin(turn) / r
            for j in range(cols + 1):
                x = j / cols * 2 - 1
                if si > 0.004:
                    p, _, n = body.frame(si, am + x * wide * 0.5 / r)
                else:                                     # past the end of the body it goes straight on
                    p, d, n = body.frame(0.004, am + x * wide * 0.5 / r)
                    p = p + d * (0.004 - si) * run
                off = -sink + (lift + sink) * t ** 0.8 - cup * x * x
                self.v.append(p + n * off)
                sd = unit(np.cross(n, t0))
                fn = unit(n - t0 * -0.10 - sd * x * 0.30)
                self.n.append(unit(fn * (1 - blend) + n * blend))
                self.uv.append((x * 0.5 + 0.5, 1.0 - t))
                self.uv2.append((kind + 0.5, 1.0 - own))
                self.c.append(col)
                self.w.append(weights)
        for i in range(rows):
            for j in range(cols):
                k = base + i * (cols + 1) + j
                self.f.append((k, k + 1, k + cols + 2, k + cols + 1))

    def build(self):
        ob = kit.make_obj(self.name, np.array(self.v), self.f)
        me = ob.data
        lin = kit.srgb(np.clip(np.array(self.c), 0, 1))
        ca = me.color_attributes.new("Col", "FLOAT_COLOR", "POINT")
        ca.data.foreach_set("color", np.concatenate([lin, np.ones((len(lin), 1))], 1).astype(np.float32).ravel())
        me.color_attributes.active_color = ca
        me.color_attributes.render_color_index = me.color_attributes.active_color_index
        li = np.zeros(len(me.loops), np.int32)
        me.loops.foreach_get("vertex_index", li)
        for nm, u in (("UVMap", self.uv), ("UV2", self.uv2)):
            layer = me.uv_layers.new(name=nm)
            layer.data.foreach_set("uv", np.array(u)[li].astype(np.float32).ravel())
        me.polygons.foreach_set("use_smooth", np.ones(len(me.polygons), bool))
        me.normals_split_custom_set_from_vertices([tuple(q) for q in kit.to_bl(np.array(self.n))])
        groups = {}
        for i, w in enumerate(self.w):
            for b, k in w.items():
                if k > 0.004:
                    groups.setdefault((b, round(k, 3)), []).append(i)
        for (b, k), idx in groups.items():
            g = ob.vertex_groups.get(b) or ob.vertex_groups.new(name=b)
            g.add(idx, k, "REPLACE")
        print("part %-12s %6d tris" % (self.name, 2 * len(self.f)))
        return ob


def on_trunk(s):
    """Which bones a place on the trunk goes with."""
    n = float(ss(0.66, 0.86, s))
    h = float(ss(0.90, 1.0, s)) * 0.55
    return {"body": 1 - n, "neck": n * (1 - h), "head": n * h}


def on_head(f):
    n = float(ss(-0.018, -0.046, f)) * 0.55
    return {"head": 1 - n, "neck": n}


def plumage():
    g = Plumage("sz_toll")
    # the trunk, from the tail on forwards: every row lies over the one behind it
    s, k = 0.055, 0
    while s < 0.985:
        neck = float(ss(0.70, 0.92, s))
        step = 0.0135 - 0.0050 * neck
        width = 0.0245 - 0.0105 * neck
        n = max(8, int(trunk.round(s) / (width * 0.66)))
        for i in range(n):
            a = ((i + 0.5 * (k % 2)) / n * 2 - 1) * math.pi + rng.uniform(-0.05, 0.05)
            q = s + rng.uniform(-0.006, 0.006)
            p, t, m = trunk.frame(q, a)
            c, kind = paint_trunk(q, a, p)
            back = float(ss(1.7, 1.2, abs(a)))
            long = (0.0360 + 0.0080 * back) * (1 - 0.42 * neck) * rng.uniform(0.94, 1.08)
            wide = width * (1.0 + 0.12 * back) * rng.uniform(0.95, 1.08)
            if kind == PLAIN:
                c = c * rng.uniform(0.93, 1.06)
            g.drape(trunk, q, a, long, wide, c, kind, on_trunk(q), lift=0.0046 - 0.0012 * neck, turn=rng.uniform(-0.12, 0.12))
        s += step / trunk.long
        k += 1
    # the head: from the nape forward to the bill, small ones
    s, k = 0.10, 0
    while s < 0.965:
        f = head.row(s)[0]
        front = float(ss(0.0, 0.045, f))
        width = 0.0125 - 0.0048 * front
        n = max(7, int(head.round(s) / (width * 0.64)))
        for i in range(n):
            a = ((i + 0.5 * (k % 2)) / n * 2 - 1) * math.pi + rng.uniform(-0.06, 0.06)
            p, t, m = head.frame(s, a)
            e = EYE * [1 if p[0] > 0 else -1, 1, 1]
            d = np.linalg.norm(p - e)
            long = (0.0200 - 0.0080 * front) * rng.uniform(0.92, 1.08)
            if d < EYE_R * 1.02:
                continue
            tip = p + t * long * 0.8
            if np.linalg.norm(tip - e) < EYE_R * 1.10:            # (none hangs over the eye)
                away = p - e
                away -= m * (away @ m)
                long *= 0.55
                t = unit(t * 0.4 + unit(away) * 0.9)
            c, kind = paint_head(p + t * long * 0.55)
            c = c * rng.uniform(0.94, 1.05)
            if d > EYE_R * 2.1:
                g.drape(head, s, a, long, width, c, kind, on_head(f), lift=0.0026, sink=0.0010, cup=0.0006, turn=rng.uniform(-0.12, 0.12), rows=2, blend=0.7)
            else:
                g.feather(p - m * 0.0012, t, m, long, width, c, kind, on_head(f), lift=0.13, curve=0.14, cup=0.20, rows=2, body_n=m, blend=0.70)
        s += (0.0078 - 0.0026 * front) / head.long
        k += 1
    # round the eyes: a wreath of tiny ones
    for sx in (-1.0, 1.0):
        e = EYE * [sx, 1, 1]
        gaze = unit((sx * 1.0, 0.10, -0.10))
        up = unit(FWD - gaze * (FWD @ gaze))
        sd = np.cross(gaze, up)
        for row in range(2):
            m = 17
            for i in range(m):
                a = 2 * math.pi * (i + 0.5 * row) / m
                d = up * math.cos(a) + sd * math.sin(a)
                r = EYE_R * (0.98 + 0.20 * (1 - row))
                p = e + d * r * (0.97 if row == 0 else 0.90) + gaze * (EYE_R * (0.16 if row == 0 else 0.36))
                c = (CREAM if row == 0 else np.array([0.46, 0.33, 0.22])) * rng.uniform(0.92, 1.05)
                dark = max(0.0, float(d @ FWD) - 0.82) / 0.18
                c = c + (BLACK * 1.6 - c) * min(1.0, dark * 1.2) * 0.8
                g.feather(p, d, unit(gaze + d * 0.25), 0.0090 if row == 0 else 0.0062, 0.0058, c, PLAIN, {"head": 1.0}, lift=-0.10, curve=0.18,
                          cup=0.14, rows=2, cols=1, blend=0.2)
    # the tail: twelve feathers in a fan, and what covers their quills above and below
    for i in range(12):
        x = (i - 5.5) / 5.5
        a = x * 0.52
        root = np.array([0.021 * x, 0.1165 - 0.006 * abs(x) + 0.0016 * (i % 2), 0.118])
        d = np.array([math.sin(a), -0.10, math.cos(a)])
        g.feather(root, d, (0.25 * x, 1, 0.05), 0.092 - 0.008 * abs(x), 0.030, BLACK * 1.15, TAIL, {"tail": 1.0}, lift=0.0, curve=0.05, cup=0.07, rows=4,
                  blend=0.25, body_n=(0.3 * x, 1, 0.1))
    for i in range(9):
        x = (i - 4) / 4.0
        g.feather([0.024 * x, 0.1225 - 0.007 * abs(x), 0.090], [0.36 * x, -0.13, 1], (0.45 * x, 1, 0.1), 0.066, 0.027, BROWN * 0.92, MANTLE,
                  {"tail": 0.6, "body": 0.4}, lift=0.02, curve=0.05, cup=0.10, blend=0.4)
        g.feather([0.017 * x, 0.1035 + 0.005 * abs(x), 0.080], [0.17 * x, 0.03, 1], (0.35 * x, -1, 0.1), 0.066, 0.024, CREAM * [0.95, 0.80, 0.66], PLAIN,
                  {"tail": 0.6, "body": 0.4}, lift=0.0, curve=0.02, cup=0.10, blend=0.4)
    # the thighs
    for sx, sd in ((1.0, "R"), (-1.0, "L")):
        a, b = KNEE * [sx, 1, 1], ANKLE * [sx, 1, 1]
        d = unit(b - a)
        ref = unit(np.cross(d, [1, 0, 0]))
        ot = np.cross(d, ref)
        for r in range(6):
            t = 0.10 + r * 0.142
            rad = 0.0210 * (1 - 0.70 * t)
            m = 10 - r // 2
            for i in range(m):
                q = 2 * math.pi * (i + 0.5 * (r % 2)) / m
                o = ref * math.cos(q) + ot * math.sin(q)
                p = a + (b - a) * t + o * rad
                g.feather(p - o * 0.001, unit(d - o * 0.16), o, 0.0200 - 0.006 * t, 0.0130, (BUFF * (1 - 0.3 * t) + CREAM * 0.3 * t) * rng.uniform(0.92, 1.05), DOWN,
                          {"thigh." + sd: 1.0}, lift=0.10, curve=0.10, cup=0.18, rows=2, blend=0.6, body_n=o)
    return g.build()


# --- the legs' joints -------------------------------------------------------------------------------------
KNEE = np.array([0.0350, 0.0960, -0.0140])
ANKLE = np.array([0.0370, 0.0500, 0.0170])
BALL = np.array([0.0370, 0.0075, -0.0060])

SHOULDER = np.array([0.0540, 0.1830, -0.0560])


# --- the folded wing --------------------------------------------------------------------------------------
# It lies on the trunk like a shell: from the shoulder back to the root of the tail. u goes along it (0 the
# shoulder, 1 the wing's tip), v from its upper edge on the back (0) down to its lower edge (1).

def fold_at(u, v):
    """(point, way back, outwards) on the folded wing."""
    s = 0.735 - 0.70 * u
    top = 0.62 - 0.26 * u + 0.10 * u * u
    low = 1.95 - 0.10 * math.sin(math.pi * min(1.0, u * 1.2)) - 0.92 * u ** 2.2
    a = top + (low - top) * v
    p, t, m = trunk.frame(max(s, 0.02), a)
    # it stands off the body, most in the middle of it, and runs out flat towards the tail
    near = float(ss(0.0, 0.22, u))
    off = 0.0075 * math.sin(math.pi * min(1.0, 0.12 + u * 0.95)) ** 0.7 * (1 - 0.55 * min(1.0, (2 * v - 1) ** 4)) * near + 0.0005 + 0.0030 * near
    if u > 0.7:
        off += 0.010 * (u - 0.7) / 0.3
    return p + m * off, t, m


def folded():
    g = Plumage("sz_csukva")

    def lay(u, v, long, wide, col, kind, down=0.0, lift=0.10, curve=0.10, off=0.0, cup=0.12, rows=3):
        for sx, sd in ((1.0, "R"), (-1.0, "L")):
            p, t, m = fold_at(u, v)
            sdw = np.cross(t, m)
            if sdw[1] > 0:
                sdw = -sdw
            d = unit(t + sdw * down)
            fl = np.array([sx, 1, 1])
            g.feather((p + m * off) * fl, d * fl, m * fl, long, wide, col, kind, {"wing." + sd: 1.0}, lift=lift, curve=curve, cup=cup, rows=rows,
                      body_n=m * fl, blend=0.45, vane=int(sx))

    # the primaries' ends, right at the back under everything else
    for i in range(5):
        lay(0.60 + 0.055 * i, 0.66 - 0.05 * i, 0.076, 0.022, BROWN * 0.62, FLIGHT, down=-0.05 - 0.03 * i, lift=0.0, curve=0.03, off=-0.004 + 0.0008 * i, cup=0.06)
    # the secondaries: a fan along the lower edge
    for i in range(9):
        q = i / 8.0
        lay(0.24 + 0.42 * q, 0.96 - 0.24 * q, 0.070 + 0.010 * q, 0.026, BROWN * 0.95, FLIGHT, down=0.02 - 0.10 * q, lift=0.02, curve=0.05, off=-0.002 + 0.0006 * i, cup=0.08)
    # the tertials, long and broad, over them
    for i in range(5):
        q = i / 4.0
        lay(0.34 + 0.16 * q, 0.62 - 0.40 * q, 0.092 - 0.006 * q, 0.036, BROWN, COVERT, down=0.05 - 0.12 * q, lift=0.03, curve=0.06, off=0.002 + 0.001 * i, cup=0.10, rows=4)
    # the coverts: great, middle, small
    for r, (u0, n, long, wide) in enumerate(((0.27, 10, 0.050, 0.026), (0.185, 10, 0.042, 0.024), (0.115, 9, 0.034, 0.021), (0.06, 8, 0.028, 0.019), (0.015, 7, 0.024, 0.017))):
        for i in range(n):
            q = (i + 0.5 * (r % 2)) / n
            lay(u0 + 0.05 * math.sin(math.pi * q) + rng.uniform(-0.008, 0.008), 1.0 - 0.96 * q, long * rng.uniform(0.95, 1.06), wide, BROWN * rng.uniform(0.94, 1.10), COVERT,
                down=0.06 - 0.10 * q, lift=0.09, curve=0.12, off=0.003 + 0.0012 * r)
    # the scapulars: down the back from the shoulder, with the silver stripe
    for r in range(8):
        for i in range(3):
            u = 0.02 + r * 0.078 + 0.02 * i
            v = -0.10 + 0.15 * i
            lay(u, v, 0.050 + 0.008 * math.sin(math.pi * r / 7.0), 0.031, (SILVER if i == 1 else BROWN * 0.9), SCAPULAR if i == 1 else MANTLE, down=-0.03, lift=0.08, curve=0.10,
                off=0.0060 - 0.0005 * r + 0.0010 * i)
    return g.build()


# --- the spread wing --------------------------------------------------------------------------------------
ELBOW = np.array([0.1100, 0.1890, -0.0180])
WRIST = np.array([0.1960, 0.1920, -0.0700])
HAND = np.array([0.2560, 0.1905, -0.0560])


def spread():
    g = Plumage("sz_szarny")
    up = np.array([0.0, 1.0, 0.0])

    def put(root, ang, long, wide, col, kind, bones, off=0.0, under=False, lift=0.0, curve=0.05, rows=3, bend=0.0, cup=0.05):
        """ang: degrees from straight out (0) to straight back (90)."""
        a = math.radians(ang)
        for sx, sd in ((1.0, "R"), (-1.0, "L")):
            fl = np.array([sx, 1, 1])
            d = np.array([math.cos(a), 0.0, math.sin(a)])
            m = -up if under else up
            p = np.array(root, float) + up * off
            g.feather(p * fl, d * fl, m, long, wide, col, kind, {b + "." + sd: w for b, w in bones.items()}, lift=lift, curve=curve, cup=cup, rows=rows,
                      blend=0.35, body_n=unit(m + d * fl * 0.15), bend=bend * sx * (-1 if under else 1), vane=int(sx) * (-1 if under else 1))

    # ten primaries from the hand: the outer three are narrow (they whistle)
    for i in range(10):
        q = i / 9.0                                       # 0 the innermost
        root = WRIST + (HAND - WRIST) * q
        long = (0.112 + 0.030 * math.sin(q * math.pi * 0.62)) * (0.80 if i == 9 else 0.93 if i == 8 else 1.0)
        put(root, 80 - 66 * q ** 1.1, long, 0.030 - (0.013 if i > 6 else 0.0), BROWN * 0.72, FLIGHT, {"hand": 1.0 if i > 1 else 0.7, "fore": 0.0 if i > 1 else 0.3},
            off=-0.0008 * i, rows=5, curve=0.07, bend=-0.06)
    # ten secondaries from the forearm
    for i in range(10):
        q = i / 9.0
        root = ELBOW + (WRIST - ELBOW) * (0.04 + 0.92 * q)
        put(root, 96 - 12 * q, 0.104 + 0.004 * q, 0.032, BROWN * 0.86, FLIGHT, {"fore": 1.0}, off=0.0012 + 0.0004 * (9 - i), rows=4, curve=0.07)
    # the tertials, from the elbow in to the body
    for i in range(5):
        q = i / 4.0
        root = SHOULDER + (ELBOW - SHOULDER) * (0.10 + 0.86 * q)
        put(root, 98 + 6 * (1 - q), 0.098, 0.036, BROWN, COVERT, {"arm": 1.0}, off=0.0062 - 0.0006 * i, rows=4, curve=0.08)
    # what covers the quills, above and below
    line = [SHOULDER, ELBOW, WRIST, HAND]
    seg = [np.linalg.norm(line[i + 1] - line[i]) for i in range(3)]
    tot = sum(seg)

    def along(t):
        d = t * tot
        for i in range(3):
            if d <= seg[i] or i == 2:
                k = min(1.0, d / seg[i])
                return line[i] + (line[i + 1] - line[i]) * k, ("arm", "fore", "hand")[i], i + k
            d -= seg[i]

    for r, (back, long, wide, n, off) in enumerate(((0.012, 0.052, 0.027, 17, 0.0075), (0.001, 0.040, 0.024, 18, 0.0100), (-0.008, 0.030, 0.021, 18, 0.0115), (-0.014, 0.022, 0.018, 17, 0.0105))):
        for i in range(n):
            t = (i + 0.5 * (r % 2) + 0.2) / n
            p, bone, k = along(min(t, 1.0))
            ang = 97 - 14 * min(1.0, max(0.0, k - 1.0)) - 52 * max(0.0, k - 2.0)
            taper = 1.0 - 0.45 * max(0.0, k - 2.0)
            col = BROWN * rng.uniform(0.94, 1.12)
            put(p + np.array([0, 0, back]), ang, long * taper, wide * (0.75 + 0.25 * taper), col, COVERT, {bone: 1.0}, off=off * (1 - 0.45 * max(0.0, k - 2.0)), lift=0.02, curve=0.10, cup=0.10)
    for r, (back, long, wide, n, off) in enumerate(((0.010, 0.060, 0.029, 16, -0.0085), (-0.004, 0.042, 0.025, 17, -0.0110), (-0.012, 0.028, 0.021, 17, -0.0090))):
        for i in range(n):
            t = (i + 0.5 * (r % 2) + 0.2) / n
            p, bone, k = along(min(t, 1.0))
            ang = 97 - 14 * min(1.0, max(0.0, k - 1.0)) - 52 * max(0.0, k - 2.0)
            taper = 1.0 - 0.45 * max(0.0, k - 2.0)
            put(p + np.array([0, 0, back]), ang, long * taper, wide * (0.75 + 0.25 * taper), RUST * [1.08, 1.12, 1.15] * rng.uniform(0.95, 1.06), PLAIN, {bone: 1.0},
                off=off * (1 - 0.45 * max(0.0, k - 2.0)), under=True, lift=0.0, curve=0.06, cup=0.10)
    # the front edge
    for i in range(20):
        p, bone, k = along(min(1.0, (i + 0.5) / 20))
        ang = 97 - 14 * min(1.0, max(0.0, k - 1.0)) - 52 * max(0.0, k - 2.0)
        put(p + np.array([0, 0, -0.018 + 0.006 * max(0.0, k - 2.0)]), ang, 0.020, 0.018, BUFF * rng.uniform(0.92, 1.04), PLAIN, {bone: 1.0}, off=0.003, lift=0.35, curve=0.40, cup=0.16, rows=2)
        put(p + np.array([0, 0, -0.018 + 0.006 * max(0.0, k - 2.0)]), ang, 0.020, 0.018, RUST * rng.uniform(0.98, 1.10), PLAIN, {bone: 1.0}, off=-0.002, under=True, lift=0.35, curve=0.40, cup=0.16, rows=2)
    return g.build()


# --- the skin, the eyes, bill and legs --------------------------------------------------------------------

def set_col(ob, cols, alpha):
    me = ob.data
    lin = kit.srgb(np.clip(np.asarray(cols), 0, 1))
    ca = me.color_attributes.get("Col") or me.color_attributes.new("Col", "FLOAT_COLOR", "POINT")
    ca.data.foreach_set("color", np.concatenate([lin, np.asarray(alpha, float)[:, None]], 1).astype(np.float32).ravel())
    me.color_attributes.active_color = ca
    me.color_attributes.render_color_index = me.color_attributes.active_color_index


def weigh(ob, ws):
    groups = {}
    for i, w in enumerate(ws):
        for b, k in w.items():
            if k > 0.004:
                groups.setdefault((b, round(k, 3)), []).append(i)
    for (b, k), idx in groups.items():
        g = ob.vertex_groups.get(b) or ob.vertex_groups.new(name=b)
        g.add(idx, k, "REPLACE")


def skin():
    P, F, C, W = [], [], [], []
    for body, n, m in ((trunk, 46, 34), (head, 24, 28)):
        o = len(P)
        for i in range(n):
            s = i / (n - 1)
            for j in range(m):
                a = (j / m * 2 - 1) * math.pi
                p, t, q = body.frame(s, a)
                P.append(p - q * 0.0012)
                if body is trunk:
                    c, kind = paint_trunk(s, a, p)
                    if kind == MANTLE:
                        c = c * (0.55 + 0.75 * float(fbm(np.array([p]) * 170.0)[0]))
                    # the folded wing's colour, seen from far away
                    W.append(on_trunk(s))
                else:
                    c, kind = paint_head(p)
                    W.append(on_head(head.row(s)[0]))
                C.append(c)
        F += kit.grid_faces(n, m, o, wrap=True)
        F.append(tuple(o + j for j in range(m)))
        F.append(tuple(o + (n - 1) * m + j for j in reversed(range(m))))
    ob = kit.make_obj("sz_bor", np.array(P), F)
    set_col(ob, C, np.ones(len(P)))
    weigh(ob, W)
    kit.clean(ob)
    print("part %-12s %6d tris" % ("sz_bor", sum(len(p.vertices) - 2 for p in ob.data.polygons)))
    return ob


def eyes():
    P, F, C = [], [], []
    for sx in (-1.0, 1.0):
        c = EYE * [sx, 1, 1]
        gaze = unit((sx * 1.0, 0.10, -0.16))
        up = unit(np.array([0, 1.0, 0]) - gaze * gaze[1])
        side = np.cross(gaze, up)
        nlat, nlon = 14, 22
        d = []
        for i in range(nlat + 1):
            ph = math.pi * i / nlat
            for j in range(nlon):
                th = 2 * math.pi * j / nlon
                d.append([math.cos(ph), math.sin(ph) * math.cos(th), math.sin(ph) * math.sin(th)])
        d = np.array(d)
        o = len(P) * 0 + sum(len(q) for q in P)
        P.append(c + d * EYE_R)
        F += kit.grid_faces(nlat + 1, nlon, o, wrap=True)
        C.append(np.stack([d @ gaze, d @ up, d @ side], 1) * 0.5 + 0.5)
    ob = kit.make_obj("sz_szem", np.concatenate(P), F)
    rgb = np.concatenate(C)
    me = ob.data
    ca = me.color_attributes.new("Col", "FLOAT_COLOR", "POINT")
    ca.data.foreach_set("color", np.concatenate([rgb, np.ones((len(rgb), 1))], 1).astype(np.float32).ravel())
    me.color_attributes.active_color = ca
    me.color_attributes.render_color_index = me.color_attributes.active_color_index
    kit.follow(ob, "head")
    kit.clean(ob)
    return ob


BILL = HEAD_AT + FWD * 0.050 + UPW * -0.0035
LONG = 0.112


def bill_and_legs():
    P, F, C, W = [], [], [], []

    def rings(rows, bones):
        """rows: [(middle, across, up, half width, half up, half down, colour)]"""
        m = 12
        o = len(P)
        for c, sd, u, w, hu, hd, col in rows:
            for j in range(m):
                a = 2 * math.pi * j / m
                k = math.cos(a)
                P.append(np.asarray(c) + sd * w * math.sin(a) + u * (hu if k > 0 else hd) * k)
                C.append(col)
                W.append(bones)
        F.extend(kit.grid_faces(len(rows), m, o, wrap=True))
        F.append(tuple(o + j for j in range(m)))
        F.append(tuple(o + (len(rows) - 1) * m + j for j in reversed(range(m))))

    # the bill: the upper half a little longer, with a soft tip; a groove along its side
    tip = np.array([0.20, 0.135, 0.105])
    for jaw in (0, 1):
        rows = []
        for i in range(15):
            t = i / 14.0
            c = BILL + FWD * (LONG * t * (1.0 if jaw == 0 else 0.975))
            w = 0.0068 * (1 - 0.62 * t ** 0.7) + (0.0009 * math.exp(-((t - 0.95) / 0.06) ** 2))
            if t > 0.985:
                w *= 0.45
            col = HORN * (1 - ss(0.35, 0.95, t)) + tip * ss(0.35, 0.95, t)
            col = col * (0.92 + 0.16 * float(fbm(np.array([c]) * 260.0)[0]))
            if jaw == 0:
                h = 0.0064 * (1 - 0.62 * t ** 0.8) + 0.0006 * math.exp(-((t - 0.95) / 0.05) ** 2)
                rows.append((c, SIDE, UPW, w, h * (0.45 if t > 0.985 else 1), 0.0004, col))
            else:
                h = 0.0050 * (1 - 0.60 * t ** 0.8)
                rows.append((c - UPW * 0.0005, SIDE, UPW, w * 0.94, 0.0002, h * (0.4 if t > 0.985 else 1), col * 1.05))
        rings(rows, {"head": 1.0} if jaw == 0 else {"jaw": 1.0})
    # the legs: scaly shanks, three toes ahead and a short one behind, with claws
    for sx, sd in ((1.0, "R"), (-1.0, "L")):
        m = np.array([sx, 1, 1])
        a, b, c = KNEE * m, ANKLE * m, BALL * m

        def bar(pts, rad, bones, tone):
            pp, rr = kit.smooth_path(pts, rad, 4)
            o = len(P)
            n = 8
            side = np.array([1.0, 0, 0])
            for i in range(len(pp)):
                t = unit(pp[min(i + 1, len(pp) - 1)] - pp[max(i - 1, 0)])
                s1 = unit(side - t * (side @ t))
                s2 = np.cross(t, s1)
                for j in range(n):
                    q = 2 * math.pi * j / n
                    ring = 1.0 + 0.05 * math.sin(i * 2.4)
                    P.append(pp[i] + (s1 * math.cos(q) + s2 * math.sin(q)) * rr[i] * ring)
                    C.append(np.asarray(tone(i / (len(pp) - 1))) * (0.94 + 0.10 * (i % 2)))
                    W.append(bones)
            F.extend(kit.grid_faces(len(pp), n, o, wrap=True))
            F.append(tuple(o + j for j in range(n)))
            F.append(tuple(o + (len(pp) - 1) * n + j for j in reversed(range(n))))

        def leg(t):
            return FLESH * (0.96 - 0.14 * t)

        bar([a + (b - a) * 0.55, a + (b - a) * 0.8, b], [0.0085, 0.0062, 0.0056], {"thigh." + sd: 1.0}, leg)
        bar([b + [0, 0.003, 0.0008], b + (c - b) * 0.12, b + (c - b) * 0.55, c + (b - c) * 0.10, c], [0.0052, 0.0060, 0.0046, 0.0050, 0.0052], {"shin." + sd: 1.0}, leg)

        def toe(t):
            claw = float(ss(0.86, 0.92, t))
            return FLESH * (0.86 - 0.10 * t) * (1 - claw) + np.array([0.23, 0.17, 0.13]) * claw

        for ang, ln in ((-27.0, 0.050), (0.0, 0.060), (29.0, 0.052)):
            q = math.radians(ang) * sx
            d = np.array([math.sin(q), 0, -math.cos(q)])
            g0 = c + [0, -0.0010, 0]
            bar([g0, g0 + d * ln * 0.25 + [0, -0.0008, 0], g0 + d * ln * 0.55 + [0, -0.0022, 0], g0 + d * ln * 0.84 + [0, -0.0026, 0], g0 + d * ln * 0.92 + [0, -0.0030, 0], g0 + d * ln + [0, -0.0052, 0]],
                [0.0046, 0.0038, 0.0034, 0.0030, 0.0020, 0.0005], {"foot." + sd: 1.0}, toe)
        g0 = c + [0, 0.0040, 0.0020]
        bar([g0, g0 + [-0.002 * sx, -0.003, 0.008], g0 + [-0.004 * sx, -0.0085, 0.015]], [0.0034, 0.0025, 0.0007], {"foot." + sd: 1.0}, toe)
    ob = kit.make_obj("sz_csor", np.array(P), F)
    set_col(ob, C, np.full(len(P), 0.5))
    weigh(ob, W)
    kit.clean(ob)
    print("part %-12s %6d tris" % ("sz_csor", sum(len(p.vertices) - 2 for p in ob.data.polygons)))
    return ob


# --- the bones --------------------------------------------------------------------------------------------

def bones():
    b = [("body", [0, 0.120, 0.020], [0, 0.160, -0.060], None),
         ("neck", [0, 0.176, -0.070], [0, 0.216, -0.104], "body"),
         ("head", [0, 0.222, -0.106], list(BILL), "neck"),
         ("jaw", list(BILL - FWD * 0.012), list(BILL + FWD * 0.10), "head"),
         ("tail", [0, 0.114, 0.108], [0, 0.106, 0.200], "body")]
    for sx, s in ((1.0, "R"), (-1.0, "L")):
        m = np.array([sx, 1, 1])
        b.append(("wing." + s, list(SHOULDER * m), list(SHOULDER * m + [0, -0.03, 0.10]), "body"))
        b.append(("arm." + s, list(SHOULDER * m), list(ELBOW * m), "body"))
        b.append(("fore." + s, list(ELBOW * m), list(WRIST * m), "arm." + s))
        b.append(("hand." + s, list(WRIST * m), list(HAND * m), "fore." + s))
        b.append(("thigh." + s, list(KNEE * m), list(ANKLE * m), "body"))
        b.append(("shin." + s, list(ANKLE * m), list(BALL * m), "thigh." + s))
        b.append(("foot." + s, list(BALL * m), list(BALL * m + [0, -0.002, -0.05]), "shin." + s))
    return b


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    rig = kit.build_rig("sz_csont", bones())
    parts = [skin(), plumage(), folded(), spread(), eyes(), bill_and_legs()]
    for o in parts:
        kit.bind(o, rig)
    kit.export(OUT, rig, *parts)


main()
