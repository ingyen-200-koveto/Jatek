"""The raincoats hanging in the shed, for tools/blender/wear.py. tools/coat_pattern.py cuts them flat;
Blender's cloth solver hangs them from a peg by the top of the hood, against the wall behind.

The solver takes minutes, so its results are kept in tools/blender/coat*_hung.npy; to work them out again:
  blender -b --factory-startup --python tools/blender/coat.py -- 1
  blender -b --factory-startup --python tools/blender/coat.py -- 2

Game axes: x right, y up, the wall is the plane z = 0 and the coat hangs in front of it (+z).
"""
import math
import os
import sys
import time

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import bpy
import numpy as np

from shapes import TAU, Geo, S, box, build, fbm, mix, mul, smooth, spline, tube, turned, unit

HERE = os.path.dirname(os.path.abspath(__file__))
PEG = 0.075                            # how far the peg holds the hood off the wall


def cut(tier):
    return np.load(os.path.join(HERE, "coat%d_cut.npz" % tier))


def simulate(tier, frames=130):
    c = cut(tier)
    rest, side, faces = c["rest"], c["side"], c["faces"]
    d = c["dist"]
    P = np.zeros((len(rest), 3))
    P[:, 0] = rest[:, 0]
    P[:, 1] = rest[:, 1]
    P[:, 2] = PEG + side * 0.034 * (1 - np.exp(-d / 0.05)) * np.where(rest[:, 1] > -0.27, 1.5, 1.0)
    # the sleeves start a little in front of the body so they fall over it and not into it
    out = np.clip((np.abs(rest[:, 0]) - 0.25) / 0.15, 0, 1)
    P[:, 2] += 0.03 * out
    me = bpy.data.meshes.new("sim")
    me.from_pydata([(x, -z, y) for x, y, z in P], [], [tuple(int(i) for i in f) for f in faces])
    ob = bpy.data.objects.new("sim", me)
    sc = bpy.context.scene
    sc.collection.objects.link(ob)
    vg = ob.vertex_groups.new(name="pin")
    r = np.hypot(rest[:, 0], rest[:, 1])
    for i in np.where(r < 0.045)[0]:
        vg.add([int(i)], 1.0 if r[i] < 0.022 else 0.75, 'REPLACE')
    # the wall
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=(0, 0.05, -0.5))
    wall = bpy.context.active_object
    wall.scale = (3.0, 0.1, 3.0)
    bpy.ops.object.transform_apply(scale=True)
    wall.modifiers.new("col", 'COLLISION')
    wall.collision.thickness_outer = 0.006
    wall.collision.cloth_friction = 6.0
    # a puff of air fills it out while it settles, then lets go
    bpy.ops.object.effector_add(type='TURBULENCE', location=(0, -0.2, -0.5))
    tb = bpy.context.active_object
    tb.field.size = 0.35
    tb.field.noise = 1.0
    tb.field.seed = 3 + tier
    tb.field.strength = 3.2
    tb.field.keyframe_insert("strength", frame=1)
    tb.field.strength = 1.8
    tb.field.keyframe_insert("strength", frame=45)
    tb.field.strength = 0.0
    tb.field.keyframe_insert("strength", frame=80)
    m = ob.modifiers.new("cloth", 'CLOTH')
    s = m.settings
    s.quality = 7
    s.mass = 0.30
    s.tension_stiffness = s.compression_stiffness = 40
    s.shear_stiffness = 16
    s.bending_stiffness = 2.2 if tier == 1 else 2.8
    s.tension_damping = s.compression_damping = s.shear_damping = 10
    s.bending_damping = 0.8
    s.air_damping = 1.3
    s.vertex_group_mass = "pin"
    s.pin_stiffness = 6
    k = m.collision_settings
    k.collision_quality = 2
    k.distance_min = 0.004
    k.use_self_collision = True
    k.self_distance_min = 0.0042
    m.point_cache.frame_start, m.point_cache.frame_end = 1, frames
    sc.frame_start, sc.frame_end = 1, frames
    t0 = time.time()
    for fr in range(1, frames + 1):
        sc.frame_set(fr)
        if fr % 10 == 0:
            print("coat %d: frame %d, %.0f s" % (tier, fr, time.time() - t0), flush=True)
        if fr in (60, 100, frames):
            ev = ob.evaluated_get(bpy.context.evaluated_depsgraph_get())
            v = np.empty(len(me.vertices) * 3, np.float64)
            ev.data.vertices.foreach_get("co", v)
            v = v.reshape(-1, 3)
            np.save(os.path.join(HERE, "coat%d_hung.npy" % tier), np.stack([v[:, 0], v[:, 2], -v[:, 1]], 1).astype(np.float32))


class Drape:
    """Finds where a point of the flat pattern ended up on the hanging coat."""

    def __init__(self, tier):
        c = cut(tier)
        self.rest, self.side, self.faces = c["rest"], c["side"], c["faces"]
        self.nf = int(c["front_f"])
        self.dist = c["dist"]
        P = np.load(os.path.join(HERE, "coat%d_hung.npy" % tier)).astype(float)
        nb = [set() for _ in P]
        for a, b, d in self.faces:
            nb[a] |= {b, d}
            nb[b] |= {a, d}
            nb[d] |= {a, b}
        self.nb = [np.array(sorted(s)) for s in nb]
        # take the solver's jitter out
        for _ in range(2):
            Q = np.array([P[n].mean(0) for n in self.nb])
            P = P + 0.35 * (Q - P)
        P[:, 2] = np.maximum(P[:, 2], 0.004)
        self.P = P
        n = np.zeros_like(P)
        fn = np.cross(P[self.faces[:, 1]] - P[self.faces[:, 0]], P[self.faces[:, 2]] - P[self.faces[:, 0]])
        for k in range(3):
            np.add.at(n, self.faces[:, k], fn)
        self.N = n / np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-12)
        self.tri = {1: self.faces[:self.nf], -1: self.faces[self.nf:]}
        self.inv = {}
        for s, T in self.tri.items():
            a, b, d = self.rest[T[:, 0]], self.rest[T[:, 1]], self.rest[T[:, 2]]
            det = (b[:, 0] - a[:, 0]) * (d[:, 1] - a[:, 1]) - (d[:, 0] - a[:, 0]) * (b[:, 1] - a[:, 1])
            self.inv[s] = (a, b - a, d - a, np.where(np.abs(det) < 1e-14, 1e-14, det))

    def at(self, x, y, side=1, off=0.0):
        a, u, v, det = self.inv[side]
        px, py = x - a[:, 0], y - a[:, 1]
        l1 = (px * v[:, 1] - py * v[:, 0]) / det
        l2 = (py * u[:, 0] - px * u[:, 1]) / det
        k = np.minimum(np.minimum(l1, l2), 1 - l1 - l2)
        i = int(np.argmax(k))
        w = np.clip(np.array([1 - l1[i] - l2[i], l1[i], l2[i]]), 0, 1)
        w /= w.sum()
        T = self.tri[side][i]
        n = unit(w @ self.N[T])
        return w @ self.P[T] + n * off, n


def patch(g, D, side, fn, nu, nv, off, col, skirt=True):
    """A piece laid on the coat: fn(u, v) gives its place on the flat pattern, u and v 0..1."""
    top = [[D.at(*fn(i / nu, j / nv), side, off) for i in range(nu + 1)] for j in range(nv + 1)]
    uvs = [[fn(i / nu, j / nv) for i in range(nu + 1)] for j in range(nv + 1)]
    ids = [[g.vert(p, col(p, *uvs[j][i]) if callable(col) else col) for i, (p, n) in enumerate(r)] for j, r in enumerate(top)]
    flip = side < 0
    # which way round the grid runs on the pattern
    (x0, y0), (x1, y1), (x2, y2) = fn(0.4, 0.4), fn(0.6, 0.4), fn(0.4, 0.6)
    if (x1 - x0) * (y2 - y0) - (y1 - y0) * (x2 - x0) < 0:
        flip = not flip

    def q(a, b, c, d, ua, ub, uc, ud):
        f, u = (a, b, c, d), [ua, ub, uc, ud]
        g.face(f[::-1] if flip else f, u[::-1] if flip else u)
    for j in range(nv):
        for i in range(nu):
            q(ids[j][i], ids[j][i + 1], ids[j + 1][i + 1], ids[j + 1][i], uvs[j][i], uvs[j][i + 1], uvs[j + 1][i + 1], uvs[j + 1][i])
    if skirt:
        ring = [(0, i) for i in range(nu)] + [(j, nu) for j in range(nv)] + [(nv, i) for i in range(nu, 0, -1)] + [(j, 0) for j in range(nv, 0, -1)]
        low = []
        for j, i in ring:
            p, n = top[j][i]
            c = g.c[ids[j][i]]
            low.append((g.vert(p, mul(c[:3], 0.80)), g.vert(p - n * (off + 0.0006), mul(c[:3], 0.62))))
        for a in range(len(ring)):
            b = (a + 1) % len(ring)
            q(low[a][1], low[b][1], low[b][0], low[a][0], (0, 0), (0.01, 0), (0.01, 0.003), (0, 0.003))
    return top


def loops(faces):
    """The open edges of the coat, each as a closed ring of vertices."""
    e = {}
    for a, b, c in faces:
        for x, y in ((a, b), (b, c), (c, a)):
            if (y, x) in e:
                del e[(y, x)]
            else:
                e[(x, y)] = True
    nxt = {a: b for a, b in e}
    out = []
    while nxt:
        s = next(iter(nxt))
        r = [s]
        while nxt.get(r[-1]) is not None:
            n = nxt.pop(r[-1])
            if n == s:
                break
            r.append(n)
        out.append(r)
    return [r for r in out if len(r) > 5]


def snap(g, p, n, r, col, hollow=False):
    prof = [(0.0, r), (0.4, r), (0.8, r * 0.82), (1.0, r * 0.4)]
    turned(g, p - n * 0.0004, p + n * r * 0.42, prof, 12, col)


def coat(tier):
    D = Drape(tier)
    P, N, rest, side, F = D.P, D.N, D.rest, D.side, D.faces
    g = Geo().mat("rubber" if tier == 1 else "leather")
    main = S(0.93, 0.70, 0.07) if tier == 1 else S(0.115, 0.150, 0.195)
    trim = S(0.80, 0.55, 0.04) if tier == 1 else S(0.085, 0.110, 0.145)
    lining = S(0.52, 0.50, 0.42) if tier == 1 else S(0.36, 0.13, 0.08)
    hem = float(rest[:, 1].min())

    def tone(p, x, y, base=None):
        c = mul(base or main, 1.0 + 0.07 * fbm((x, y, 0.2 * tier), 9, tier))
        # splashed along the hem, rubbed at the edges
        m = smooth(hem + 0.20, hem - 0.02, y + 0.06 * fbm((x, y, 1.0), 20, 5)) * 0.55
        c = mix(c, S(0.33, 0.25, 0.16), m)
        return mix(c, mul(base or main, 1.25), 0.25 * smooth(0.25, 0.7, fbm((x, y, 2.0), 26, 8)))
    # the cloth itself: outside, and the lining where an opening shows it
    ids = [g.vert(P[i] + N[i] * 0.0011, tone(P[i], *rest[i])) for i in range(len(P))]
    # a seam lies a little deeper
    for i in range(len(P)):
        k = 1.0 - 0.26 * math.exp(-(D.dist[i] / 0.006) ** 2)
        g.c[ids[i]] = tuple(v * k for v in g.c[ids[i]][:3]) + (1.0,)
    for t in F:
        g.face([ids[a] for a in t], [tuple(rest[a]) for a in t])
    rings = loops([tuple(int(v) for v in t) for t in F])
    pts = np.vstack([rest[r] for r in rings])
    g.mat("canvas")
    inn = {}
    for t in F:
        c = rest[t].mean(0)
        if np.min(np.hypot(pts[:, 0] - c[0], pts[:, 1] - c[1])) > 0.17 or (c[1] > -0.24 and tier == 0):
            continue
        q = []
        for a in t:
            if a not in inn:
                inn[a] = g.vert(P[a] - N[a] * 0.0012, mul(lining, 0.9 + 0.1 * fbm(P[a], 20, 4)))
            q.append(inn[a])
        g.face(q[::-1], [tuple(rest[a]) for a in t][::-1])
    g.mat("rubber" if tier == 1 else "leather")
    for r in rings:                       # turned-in edges
        x = [P[i] for i in r]
        tube(g, x, 0.0031, 6, lambda i, j, p, r=r: tone(p, *rest[r[i]], trim), closed=True)

    # --- the front closes with a flap and press studs
    y0, y1 = -0.262, hem + 0.004
    px = (-0.020, 0.036) if tier == 1 else (-0.030, 0.040)
    low = lambda x: y1 + 0.010 * abs(x) / 0.15
    patch(g, D, 1, lambda u, v: (px[0] + (px[1] - px[0]) * u, y0 + (low(px[0] + (px[1] - px[0]) * u) - y0) * v), 4, 52 if tier == 1 else 62, 0.0050,
          lambda p, x, y: tone(p, x, y))
    # stitching down both sides of the flap
    for sx in (px[0] + 0.006, px[1] - 0.006):
        line = [D.at(sx, y, 1, 0.0054)[0] for y in np.linspace(y0 - 0.004, y1 + 0.012, 70)]
        tube(g, line, 0.0008, 4, mul(trim, 0.72), caps="flat")
    mx = (px[0] + px[1]) / 2
    if tier == 1:
        g.mat("steel")
        for y in np.linspace(-0.295, hem + 0.085, 6):
            p, n = D.at(mx, y, 1, 0.0052)
            snap(g, p, n, 0.0082, S(0.30, 0.30, 0.31))
        g.mat("rubber")
    else:
        # four sprung clasps, like on a fireman's coat
        for y in np.linspace(-0.40, hem + 0.20, 4):
            g.mat("leather")
            for s0, s1 in ((px[0] - 0.045, mx - 0.012), (mx + 0.014, px[1] + 0.045)):
                patch(g, D, 1, lambda u, v, s0=s0, s1=s1, y=y: (s0 + (s1 - s0) * u, y - 0.011 + 0.022 * v), 6, 2, 0.0078, mul(trim, 0.8))
            g.mat("steel")
            a, n = D.at(mx - 0.013, y, 1, 0.0092)
            b, _ = D.at(mx + 0.016, y, 1, 0.0092)
            ax = unit(b - a)
            up = unit(np.cross(n, ax))
            fr = [(a + b) / 2 + ax * 0.0165 * math.copysign(abs(math.cos(w)) ** 0.5, math.cos(w)) + up * 0.0115 * math.copysign(abs(math.sin(w)) ** 0.5, math.sin(w))
                  for w in np.linspace(0, TAU, 22, endpoint=False)]
            tube(g, fr, 0.0019, 6, S(0.62, 0.62, 0.63), closed=True)
            tube(g, [(a + b) / 2 - ax * 0.0175, (a + b) / 2 + n * 0.0035, (a + b) / 2 + ax * 0.0185], 0.0030, 7, S(0.66, 0.66, 0.66), ry=0.0018, up=n)
    # --- pockets with a flap
    g.mat("rubber" if tier == 1 else "leather")
    py = -0.60 if tier == 1 else -0.70
    for sx in (-1, 1):
        cx = 0.150 if tier == 1 else 0.165
        w, h = (0.118, 0.115) if tier == 1 else (0.125, 0.135)
        lean = 0.10

        def spot(u, v, w=w, h=h, y=py):
            x = (u - 0.5) * w
            return (sx * (cx + x), y - v * h - lean * x * 0.5)
        patch(g, D, 1, spot, 9, 9, 0.0030, lambda p, x, y: tone(p, x, y))
        patch(g, D, 1, lambda u, v: spot((u - 0.5) * 1.07 + 0.5, v * (0.40 + 0.05 * math.sin(math.pi * u)) - 0.03), 10, 4, 0.0064, lambda p, x, y: tone(p, x, y))
        g.mat("steel")
        p, n = D.at(*spot(0.5, 0.31), 1, 0.0066)
        snap(g, p, n, 0.0078, S(0.30, 0.30, 0.31))
        g.mat("rubber" if tier == 1 else "leather")
    # --- the hood's cord, its ends hanging out through eyelets
    for sx in (-1, 1):
        p, n = D.at(sx * 0.072, -0.236, 1, 0.0030)
        g.mat("steel")
        snap(g, p, n, 0.0052, S(0.60, 0.60, 0.58))
        g.mat("canvas")
        L = 0.135 if sx < 0 else 0.112
        pts2 = [p + n * 0.002]
        q = p + n * 0.006
        for i in range(1, 13):
            y = p[1] - L * i / 12
            near = (np.abs(P[:, 0] - q[0] - sx * 0.004 * i / 12) < 0.016) & (np.abs(P[:, 1] - y) < 0.016)
            z = P[near][:, 2].max() + 0.0045 if near.any() else q[2]
            pts2.append(np.array([q[0] + sx * 0.004 * i / 12 + 0.002 * math.sin(i * 0.9), y, z]))
        for i in range(2, len(pts2) - 1):
            pts2[i][2] = max(pts2[i][2], 0.5 * (pts2[i - 1][2] + pts2[i + 1][2]))
        tube(g, spline(pts2, 30), 0.0022, 6, S(0.85, 0.83, 0.76) if tier == 1 else S(0.80, 0.30, 0.06))
        g.mat("plastic")
        e = pts2[-1]
        turned(g, e + np.array([0, 0.018, 0]), e + np.array([0, -0.006, 0]), [(0, 0.0036), (0.2, 0.0056), (0.8, 0.0056), (1, 0.0036)], 12, S(0.08, 0.08, 0.085))
    # --- what sets the good one apart: an orange shoulder cape and reflecting bands
    band = []
    if tier == 1:
        band = [(-1, lambda u, v: (-0.20 + 0.40 * u, -0.40 - 0.022 * v), 26)]
    else:
        ora = S(0.93, 0.32, 0.045)
        top = lambda x: float(np.interp(abs(x), [0.0, 0.112, 0.140, 0.200, 0.252, 0.33], [-0.256, -0.250, -0.266, -0.290, -0.322, -0.437]))
        bot = lambda x: -0.485 + 0.030 * math.cos(x / 0.33 * math.pi * 0.5) - 0.045 * (abs(x) / 0.33) ** 3
        for s in (1, -1):
            patch(g, D, s, lambda u, v: ((u - 0.5) * 0.62, top((u - 0.5) * 0.62) - 0.003 + (bot((u - 0.5) * 0.62) - top((u - 0.5) * 0.62)) * v), 46, 14, 0.0062,
                  lambda p, x, y: tone(p, x, y, ora))
            tube(g, [D.at(x, bot(x) - 0.003, s, 0.0062)[0] for x in np.linspace(-0.308, 0.308, 60)], 0.0022, 5, mul(ora, 0.8), caps="flat")
        wide = lambda y: float(np.interp(y, [-1.0, -0.62, -0.505], [0.330, 0.236, 0.224])) - 0.004
        for s in (1, -1):
            for y, h in ((-0.565, 0.030), (-0.905, 0.034)):
                band.append((s, lambda u, v, y=y, h=h: ((2 * u - 1) * wide(y - h * v), y - h * v), 44))
            d = np.array([math.cos(math.radians(-57)), math.sin(math.radians(-57))])
            nn = np.array([-d[1], d[0]])
            a = np.array([0.252, -0.316])
            for sx in (-1, 1):
                def sl(u, v, sx=sx):
                    q = a + d * (0.265 + 0.028 * v) + nn * (0.004 - 0.120 * u)
                    return (sx * q[0], q[1])
                band.append((s, sl, 9))
    g.mat("reflective")
    for s, fn, n in band:
        patch(g, D, s, fn, n, 2, 0.0072 if tier == 2 else 0.0034, S(0.86, 0.88, 0.86))
    return g


def duster():
    """The long waxed coat on a wooden hanger: what is worn (worn.coat(3)), empty and flat, its shoulders
    sloping up to the neck and its sleeves hanging down close to it."""
    import worn
    w = worn.coat(3)
    g = Geo()
    CORD = S(0.30, 0.17, 0.085)
    top = 0.862
    for p, c in zip(w.v, w.c):
        x, y, z = p
        side = abs(x)
        # empty shoulders: the neck draws in and the cloth slopes down from it
        up = smooth(0.70, 0.87, y)
        neck = 0.80 - 0.34 * up
        arm = smooth(0.20, 0.27, side) * smooth(0.80, 0.70, y)
        nx = math.copysign(side * (1 - 0.20 * arm) * neck, x)
        ny = (y - top) * 1.06 - 0.052 - 0.060 * smooth(0.03, 0.24, side * neck) * smooth(0.60, 0.86, y)
        # it lies flat against the wall behind and hangs loose in front (every layer keeps its place)
        deep = 0.46 + 0.10 * smooth(0.55, 0.25, y) - 0.12 * up
        nz = 0.088 + (z * deep if z > 0 else z * 0.25) + 0.020 * arm
        f = smooth(0.80, 0.45, y) * smooth(-0.05, 0.10, z)
        nz += (0.010 * math.sin(nx * 38.0 + 1.0) + 0.006 * math.sin(nx * 71.0 + y * 6.0)) * f
        if len(c) > 3 and c[3] > 0.0:                 # what the game dyes on people is brown corduroy here
            k = c[3]
            c = (CORD[0] * k + c[0], CORD[1] * k + c[1], CORD[2] * k + c[2])
        g.vert((nx, ny, nz), c[:3])
    names = ["leather" if m == "kabat" else m for m in w.mats]
    g.mats = sorted(set(names), key=names.index)
    g.f, g.uv, g.m = list(w.f), list(w.uv), [g.mats.index(names[m]) for m in w.m]
    # the hanger and its hook
    g.mat("wood_fine")
    arc = [(math.sin(a) * 0.36, -0.040 - 0.36 * (1 - math.cos(a)) * 1.9, 0.088) for a in np.linspace(-0.34, 0.34, 21)]
    tube(g, arc, 0.0085, 8, lambda i, j, p: mul(S(0.62, 0.42, 0.23), 1.0 + 0.10 * fbm(p, 16, 4)), ry=0.0125, up=(0, 1, 0), square=0.4)
    g.mat("steel")
    hook = [(0.0, -0.038, 0.088), (0.0, -0.026, 0.086), (0.007, -0.018, 0.080), (0.0125, -0.007, 0.075), (0.0085, 0.0055, 0.075), (-0.002, 0.0085, 0.075), (-0.0105, 0.002, 0.075), (-0.0120, -0.006, 0.075)]
    tube(g, spline(hook, 30), 0.0021, 6, S(0.66, 0.66, 0.66))
    return g


if __name__ == "__main__":
    bpy.ops.wm.read_factory_settings(use_empty=True)
    simulate(int(sys.argv[sys.argv.index("--") + 1]))
