"""The jute sack for tools/blender/gear.py. A sewn sack is hung from its rolled rim, a load is let
down into it and Blender's cloth solver works out the folds: once nearly empty, once full. The full
one becomes a blend shape ("tele"), so the sack swells as the snails go in.

It is held by the rim: the held stretch runs along x through the grip, the mouth opens towards -z.

The solver takes minutes, so its results are kept in tools/blender/sack_*.npy; to work them out again:
  blender -b --factory-startup --python tools/blender/sack.py -- empty
  blender -b --factory-startup --python tools/blender/sack.py -- full
"""
import math
import os
import sys
import time

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import bpy
import numpy as np

from shapes import TAU, Geo, S, build, fbm, mix, mul, smooth, spline, tube, unit

NU, NV = 80, 46
LEN = 0.50                      # from the rim to the seam at the bottom
A, B, TILT = 0.150, 0.140, math.radians(36)


def rim(t):
    """The rolled rim: a stiff loop held at t = 90 degrees, its far side sagging."""
    s = math.sin(t)
    p = 0.35 + 0.65 * smooth(0.55, -0.2, s)
    g = math.copysign(abs(s) ** p, s)
    d = B * (1 - g)
    sag = 0.012 * smooth(0.0, -1.0, s)
    return np.array([A * math.copysign(abs(math.cos(t)) ** 0.92, math.cos(t)), -d * math.sin(TILT) - sag, -d * math.cos(TILT)])


def start_shape():
    P = np.zeros((NV, NU, 3))
    for j in range(NU):
        t = TAU * j / NU
        r = rim(t)
        w = TAU * (A + B) / 2 / 4
        for i in range(NV):
            q = i / (NV - 1)            # 0 the rim .. 1 the seam
            k = smooth(0.0, 1.0, q) ** 1.2
            flat = np.array([w * math.cos(t) * (1 - 0.10 * abs(math.cos(t))), 0, -0.085 + 0.006 * math.sin(t)])
            x = r[0] + (flat[0] - r[0]) * k
            bul = math.sin(math.pi * q) * 0.012
            z = r[2] + (flat[2] - r[2]) * k ** 1.6 + math.sin(t) * bul
            y = r[1] + (-LEN - 0.03 - r[1]) * q
            P[i, j] = (x, y, z)
    return P


def simulate(load_r, load_c, frames=84):
    P = start_shape()
    me = bpy.data.meshes.new("sim")
    f = []
    for i in range(NV - 1):
        for j in range(NU):
            k = (j + 1) % NU
            f.append((i * NU + j, i * NU + k, (i + 1) * NU + k, (i + 1) * NU + j))
    b = (NV - 1) * NU
    for j in range(NU // 2):            # close the seam
        a0, a1 = b + j, b + j + 1
        c0, c1 = b + (NU - j) % NU, b + (NU - j - 1) % NU
        q = [a0, a1, c1, c0]
        q = [v for n, v in enumerate(q) if v not in q[:n]]
        if len(q) >= 3:
            f.append(tuple(q))
    me.from_pydata([(x, -z, y) for x, y, z in P.reshape(-1, 3)], [], f)
    ob = bpy.data.objects.new("sim", me)
    sc = bpy.context.scene
    sc.collection.objects.link(ob)
    vg = ob.vertex_groups.new(name="pin")
    vg.add(list(range(NU)), 1.0, 'REPLACE')
    vg.add(list(range(NU, NU * 2)), 0.6, 'REPLACE')
    bpy.ops.mesh.primitive_uv_sphere_add(segments=24, ring_count=14, radius=1.0)
    ball = bpy.context.active_object
    ball.scale = (load_r[0], load_r[2], load_r[1])
    y0 = -0.24
    ball.location = (0, 0.105, y0)
    ball.keyframe_insert("location", frame=1)
    ball.location = (0, -(load_c[2] - 0.0) * 0.6 + 0.04, load_c[1] * 0.75)
    ball.keyframe_insert("location", frame=26)
    ball.location = (load_c[0], -load_c[2], load_c[1])
    ball.keyframe_insert("location", frame=44)
    small = tuple(v * 0.45 for v in ball.scale)
    full = tuple(ball.scale)
    ball.scale = small
    ball.keyframe_insert("scale", frame=1)
    ball.scale = full
    ball.keyframe_insert("scale", frame=34)
    col = ball.modifiers.new("col", 'COLLISION')
    ball.collision.thickness_outer = 0.006
    ball.collision.cloth_friction = 12.0
    m = ob.modifiers.new("cloth", 'CLOTH')
    s = m.settings
    s.quality = 6
    s.mass = 0.35
    s.tension_stiffness = s.compression_stiffness = 45
    s.shear_stiffness = 14
    s.bending_stiffness = 3.2
    s.tension_damping = s.compression_damping = s.shear_damping = 12
    s.bending_damping = 1.2
    s.air_damping = 1.6
    s.vertex_group_mass = "pin"
    s.pin_stiffness = 6
    c = m.collision_settings
    c.collision_quality = 2
    c.distance_min = 0.005
    c.use_self_collision = True
    c.self_distance_min = 0.0045
    m.point_cache.frame_start, m.point_cache.frame_end = 1, frames
    sc.frame_start, sc.frame_end = 1, frames
    t0 = time.time()
    for fr in range(1, frames + 1):
        sc.frame_set(fr)
        if fr % 12 == 0:
            print("sack: frame %d, %.0f s" % (fr, time.time() - t0), flush=True)
    ev = ob.evaluated_get(bpy.context.evaluated_depsgraph_get())
    v = np.empty(len(me.vertices) * 3, np.float64)
    ev.data.vertices.foreach_get("co", v)
    v = v.reshape(-1, 3)
    out = np.stack([v[:, 0], v[:, 2], -v[:, 1]], 1).reshape(NV, NU, 3)
    for o in (ob, ball):
        bpy.data.objects.remove(o, do_unlink=True)
    return out


def relax(P, n=2, k=0.35):
    """Takes the solver's jitter out without losing the folds."""
    for _ in range(n):
        Q = P.copy()
        Q[1:-1] += k * ((P[:-2] + P[2:]) / 2 - P[1:-1]) * 0.5
        Q[1:-1] += k * ((np.roll(P, 1, 1) + np.roll(P, -1, 1))[1:-1] / 2 - P[1:-1]) * 0.5
        P = Q
    return P


def geometry(P, y0):
    """The sack as a closed skin with thickness, its rolled rim, a cord and the printed stamps."""
    P = P + np.array([0, -y0, 0])
    du = np.roll(P, -1, 1) - np.roll(P, 1, 1)
    dv = np.zeros_like(P)
    dv[1:-1] = P[2:] - P[:-2]
    dv[0], dv[-1] = P[1] - P[0], P[-1] - P[-2]
    N = np.cross(dv, du)
    N /= np.maximum(np.linalg.norm(N, axis=2, keepdims=True), 1e-9)
    c = P.mean(axis=1, keepdims=True)
    if np.mean(np.sum(N * (P - c), axis=2)) < 0:
        N = -N
    g = Geo().mat("burlap")
    circ = TAU * (A + B) / 2

    def tone(p, i, inner):
        k = 0.92 + 0.16 * fbm(p, 9, 2.0)
        low = smooth(0.5, 1.0, i / (NV - 1))
        k *= 1.0 - 0.22 * low * (0.6 + 0.5 * fbm(p, 14, 6.0))
        if inner:
            k *= 0.62
        return (k, k * (1 - 0.04 * low), k * (1 - 0.10 * low))
    out = [[g.vert(P[i, j] + N[i, j] * 0.0012, tone(P[i, j], i, False)) for j in range(NU)] for i in range(NV)]
    inn = [[g.vert(P[i, j] - N[i, j] * 0.0012, tone(P[i, j], i, True)) for j in range(NU)] for i in range(NV)]

    def uv(i, j):
        return (circ * j / NU, LEN * i / (NV - 1))
    for i in range(NV - 1):
        for j in range(NU):
            k = (j + 1) % NU
            e = [uv(i, j), uv(i, j + 1), uv(i + 1, j + 1), uv(i + 1, j)]
            g.face((out[i][j], out[i][k], out[i + 1][k], out[i + 1][j]), e)
            g.face((inn[i][j], inn[i + 1][j], inn[i + 1][k], inn[i][k]), [e[0], e[3], e[2], e[1]])
    for j in range(NU // 2):
        for S_, fl in ((out, 1), (inn, 0)):
            q = [S_[-1][j], S_[-1][j + 1], S_[-1][(NU - j - 1) % NU], S_[-1][(NU - j) % NU]]
            u = [uv(NV - 1, j), uv(NV - 1, j + 1), uv(NV, j + 1), uv(NV, j)]
            z = [(a, b) for n, (a, b) in enumerate(zip(q, u)) if a not in q[:n]]
            if len(z) >= 3:
                z = z if fl else z[::-1]
                g.face([a for a, _ in z], [b for _, b in z])
    for j in range(NU):                 # the top edge, hidden in the roll
        k = (j + 1) % NU
        g.face((out[0][k], out[0][j], inn[0][j], inn[0][k]), [(0, 0)] * 4)
    # the rolled rim: thick, a little uneven, with the fold's edge showing as a step
    ring = [P[0, j] for j in range(NU)]
    seg = 12

    def rolled(i, j, p):
        k = (0.98 + 0.14 * fbm(p, 16, 4.0)) * (0.80 if j in (4, 5) else 1.0)
        return (k, k * 0.99, k * 0.96)
    r = [0.0148 * (1 + 0.07 * math.sin(TAU * j / NU * 5 + 1) + 0.05 * math.sin(TAU * j / NU * 9)) for j in range(NU)]
    tube(g, ring, r, seg, rolled, closed=True, ry=[v * 1.08 for v in r], up=(0, 1, 0))
    # stitches along the seam below the roll
    for j in range(0, NU, 2):
        a, b = P[2, j] + N[2, j] * 0.003, P[2, (j + 1) % NU] + N[2, (j + 1) % NU] * 0.003
        tube(g, [a, (a + b) / 2 + N[2, j] * 0.0012, b], 0.0011, 4, S(0.86, 0.80, 0.66), caps="flat")
    # a tie cord hanging from the rim by its knot
    g.mat("canvas")
    j0 = int(NU * 0.03)
    k0 = P[0, j0] + unit(N[2, j0]) * 0.014
    n0 = unit(N[2, j0] * np.array([1, 0, 1]))
    cordc = S(0.80, 0.72, 0.55)
    down = [k0, k0 + n0 * 0.010 + np.array([0, -0.030, 0.004]), k0 + n0 * 0.012 + np.array([0, -0.085, 0.014]), k0 + n0 * 0.013 + np.array([0, -0.140, 0.010])]
    down = [np.array([max(q[0], _wall(P, N, q)), q[1], q[2]]) for q in down]
    tube(g, spline(down, 16), 0.0030, 6, cordc)
    d2 = [k0, k0 + n0 * 0.012 + np.array([0, -0.022, -0.010]), k0 + n0 * 0.014 + np.array([0, -0.060, -0.022]), k0 + n0 * 0.014 + np.array([0, -0.098, -0.020])]
    d2 = [np.array([max(q[0], _wall(P, N, q)), q[1], q[2]]) for q in d2]
    tube(g, spline(d2, 14), 0.0030, 6, mul(cordc, 0.93))
    for e in (down[-1], d2[-1], k0):
        tube(g, [e + np.array([0, 0.005, 0]), e, e + np.array([0, -0.006, 0])], [0.0045, 0.0062, 0.0042], 7, mul(cordc, 0.9))
    # the stamp on both sides
    g.mat("pecset")
    for mid in (int(NU * 0.25), int(NU * 0.75)):
        J = range(mid - 11, mid + 12)
        I = range(11, 32)
        ids = [[g.vert(P[i, j % NU] + N[i, j % NU] * 0.0022, (1, 1, 1)) for j in J] for i in I]
        nj, ni = len(J) - 1, len(ids) - 1
        for a in range(ni):
            for b in range(nj):
                u0, u1 = b / nj, (b + 1) / nj
                v0, v1 = 1 - a / ni, 1 - (a + 1) / ni
                u0, u1 = 1 - u0, 1 - u1
                g.face((ids[a][b], ids[a][b + 1], ids[a + 1][b + 1], ids[a + 1][b]), [(u0, v0), (u1, v0), (u1, v1), (u0, v1)])
    return g


def _wall(P, N, q):
    """How far out the sack's side reaches at q, so the cord lies on it and not in it."""
    d = np.hypot(P[..., 1] - q[1], (P[..., 2] - q[2]) * 1.2)
    m = (d < 0.03) & (P[..., 0] > 0)
    return float(P[..., 0][m].max() + 0.004) if m.any() else q[0]


LOADS = {"empty": ((0.105, 0.040, 0.085), (0, -0.455, -0.045)), "full": ((0.172, 0.140, 0.150), (0, -0.300, -0.040))}


def _file(k):
    return os.path.join(os.path.dirname(os.path.abspath(__file__)), "sack_%s.npy" % k)


def zsak():
    empty, full = [relax(np.load(_file(k)).astype(float)) for k in ("empty", "full")]
    y0 = min(empty[..., 1].min(), full[..., 1].min())
    print("sack: grip height %.3f, empty bottom %.3f, full bottom %.3f, full width %.3f" % (-y0, empty[..., 1].min() - y0, full[..., 1].min() - y0, np.ptp(full[..., 0])))
    a, b = geometry(empty, y0), geometry(full, y0)
    ob = build("zsak_test", a, weighted=False, smooth_angle=80)
    ob.shape_key_add(name="Basis")
    k = ob.shape_key_add(name="tele")
    for i, (x, y, z) in enumerate(b.v):
        k.data[i].co = (x, -z, y)
    k.value = 0.0
    return [ob]


if __name__ == "__main__":
    bpy.ops.wm.read_factory_settings(use_empty=True)
    which = sys.argv[sys.argv.index("--") + 1]
    np.save(_file(which), simulate(*LOADS[which]).astype(np.float32))
    print("saved", _file(which))
