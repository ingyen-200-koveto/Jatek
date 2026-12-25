"""The jute sack in the hand, for tools/blender/gear.py: a person carries it by its neck, gathered in the fist. Above
the fist the mouth stands out as a frill, below it the folds run down into the belly with the snails in it.

One net of points in four shapes, worked out by Blender's cloth solver one after the other:
  zart     a handful of snails at the bottom, the neck shut in the fist
  tele     the same, crammed full
  nyitva   the fist keeps one side of the neck, the rest of the mouth falls open towards +x: a snail can go in
  nyitva_tele   the same with the full sack
The solver takes minutes, so its results are kept in tools/blender/zsak_kez_*.npy. The model from them (zsak_kez, and
zsak_kez_b with a quarter of the triangles, for the others):
  blender -b --factory-startup --python tools/blender/zsak_kez.py -- glb assets/props/zsak_kez.glb
To work the shapes out again:
  blender -b --factory-startup --python tools/blender/zsak_kez.py -- zart        (writes zart and tele)
  blender -b --factory-startup --python tools/blender/zsak_kez.py -- nyitva      (needs zart)
  blender -b --factory-startup --python tools/blender/zsak_kez.py -- nyitva_tele (needs tele)
The origin of the net is the middle of the fist, y is up.
"""
import math
import os
import sys
import time

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import bpy
import numpy as np

from shapes import TAU, Geo, S as srgb, bake_ao, build, export, fbm, mul, smooth, spline, tris, tube

NU, NV = 96, 64
LEN, ROUND = 0.70, 0.94          # from the rim to the seam; all the way round
FRILL = 0.165                    # from the rim down to the middle of the fist
FIST = 0.056                     # half of what the fist covers
PLEATS = 16
LOAD_LOW = ((0.088, 0.046, 0.074), (0.0, -0.462, 0.0))
LOAD_FULL = ((0.134, 0.138, 0.126), (0.006, -0.262, 0.004))

S = LEN * np.arange(NV) / (NV - 1)            # along the cloth from the rim
TH = TAU * np.arange(NU) / NU


def resample(P):
    """A closed curve's points moved along it to equal distances, and the whole scaled to the length ROUND."""
    Q = np.vstack([P, P[:1]])
    d = np.r_[0, np.cumsum(np.linalg.norm(np.diff(Q, axis=0), axis=1))]
    t = np.linspace(0, d[-1], NU, endpoint=False)
    R = np.stack([np.interp(t, d, Q[:, k]) for k in range(P.shape[1])], 1)
    return R * ROUND / d[-1]


def tube_shape():
    """As it was sewn: round at the mouth, flat at the seam."""
    P = np.zeros((NV, NU, 3))
    t = TAU * np.arange(720) / 720
    for i in range(NV):
        q = smooth(0.35, 1.0, S[i] / LEN) ** 1.3
        b = 1.0 - 0.985 * q
        a = 1.0 + 0.57 * q
        c = np.stack([a * np.sign(np.cos(t)) * np.abs(np.cos(t)) ** (1 - 0.1 * q), b * np.sin(t)], 1)
        c = resample(c)
        P[i] = np.stack([c[:, 0], np.full(NU, FRILL - S[i]), c[:, 1]], 1)
    return P


def star(scale=1.0):
    """The neck in the fist: the cloth lies in pleats, one against the other."""
    rng = np.random.default_rng(5)
    out = np.interp(TH, TAU * np.arange(PLEATS + 1) / PLEATS, np.r_[(v := rng.uniform(0.0255, 0.0315, PLEATS)), v[0]])
    inn = 0.0045
    r = (out + inn) / 2 + (out - inn) / 2 * np.cos(PLEATS * TH)
    a = TH + 0.045 * np.sin(3 * TH + 1.0)
    return np.stack([r * np.cos(a), r * np.sin(a)], 1) * scale


def load_mesh():
    """The snails in it, all together: a lumpy lump."""
    rng = np.random.default_rng(3)
    pts = rng.normal(size=(150, 3))
    pts /= np.linalg.norm(pts, axis=1, keepdims=True)
    bpy.ops.mesh.primitive_uv_sphere_add(segments=64, ring_count=40, radius=1.0)
    ob = bpy.context.active_object
    for v in ob.data.vertices:
        d = np.array(v.co)
        d /= np.linalg.norm(d)
        c = np.sort(np.arccos(np.clip(pts @ d, -1, 1)))[0]
        v.co = [x * (0.955 + 0.085 * math.sqrt(max(0.0, 1.0 - (c / 0.26) ** 2))) for x in d]
    return ob


def bl(P):
    """This net's axes -> Blender's."""
    P = P.reshape(-1, 3)
    return np.stack([P[:, 0], -P[:, 2], P[:, 1]], 1)


def back(v):
    return np.stack([v[:, 0], v[:, 2], -v[:, 1]], 1).reshape(NV, NU, 3)


def cloth_object(first, rest, goals, pinned, no_self):
    """first: where it starts; rest: its shape without any tension; goals: [(frame, where the pinned points are)]."""
    me = bpy.data.meshes.new("sim")
    f = []
    for i in range(NV - 1):
        for j in range(NU):
            k = (j + 1) % NU
            f.append((i * NU + j, i * NU + k, (i + 1) * NU + k, (i + 1) * NU + j))
    b = (NV - 1) * NU
    for j in range(NU // 2):                       # the seam at the bottom
        q = [b + j, b + j + 1, b + (NU - j - 1) % NU, b + (NU - j) % NU]
        q = [v for n, v in enumerate(q) if v not in q[:n]]
        if len(q) >= 3:
            f.append(tuple(q))
    me.from_pydata([tuple(v) for v in bl(first)], [], f)
    ob = bpy.data.objects.new("sim", me)
    bpy.context.scene.collection.objects.link(ob)
    ob.shape_key_add(name="Basis")
    r = ob.shape_key_add(name="rest")
    r.data.foreach_set("co", bl(rest).ravel())
    r.value = 0.0
    last = None
    for n, (fr, P) in enumerate(goals):
        k = ob.shape_key_add(name="goal%d" % n)
        k.data.foreach_set("co", bl(P).ravel())
        k.value = 0.0
        k.keyframe_insert("value", frame=last or 1)
        k.value = 1.0
        k.keyframe_insert("value", frame=fr)
        if n:
            p = me.shape_keys.key_blocks["goal%d" % (n - 1)]
            p.value = 1.0
            p.keyframe_insert("value", frame=last)
            p.value = 0.0
            p.keyframe_insert("value", frame=fr)
        last = fr
    vg = ob.vertex_groups.new(name="pin")
    for i, w in pinned.items():
        vg.add([int(i)], float(w), 'REPLACE')
    ns = ob.vertex_groups.new(name="noself")
    ns.add([int(i) for i in no_self], 1.0, 'REPLACE')
    m = ob.modifiers.new("cloth", 'CLOTH')
    s = m.settings
    s.quality = 8
    s.mass = 0.32
    s.tension_stiffness = s.compression_stiffness = 40
    s.shear_stiffness = 12
    s.bending_model = 'ANGULAR'
    s.bending_stiffness = 2.2
    s.tension_damping = s.compression_damping = s.shear_damping = 14
    s.bending_damping = 1.2
    s.air_damping = 2.0
    s.vertex_group_mass = "pin"
    s.pin_stiffness = 12
    s.rest_shape_key = r
    c = m.collision_settings
    c.collision_quality = 3
    c.distance_min = 0.0045
    c.use_self_collision = True
    c.self_distance_min = 0.0036
    c.vertex_group_self_collisions = "noself"
    return ob, m


def run(ob, m, last, keep, note):
    sc = bpy.context.scene
    m.point_cache.frame_start, m.point_cache.frame_end = 1, last
    sc.frame_start, sc.frame_end = 1, last
    t0 = time.time()
    out = {}
    for fr in range(1, last + 1):
        sc.frame_set(fr)
        if fr % 10 == 0:
            print("%s: frame %d, %.0f s" % (note, fr, time.time() - t0), flush=True)
        if fr in keep:
            ev = ob.evaluated_get(bpy.context.evaluated_depsgraph_get())
            v = np.empty(len(ob.data.vertices) * 3, np.float64)
            ev.data.vertices.foreach_get("co", v)
            out[keep[fr]] = back(v.reshape(-1, 3))
    return out


def put_load(ball, spec, fr, k=1.0):
    r, c = spec
    ball.scale = (r[0] * k, r[2] * k, r[1] * k)
    ball.location = (c[0], -c[2], c[1])
    ball.keyframe_insert("scale", frame=fr)
    ball.keyframe_insert("location", frame=fr)


def collide(ball):
    ball.modifiers.new("col", 'COLLISION')
    ball.collision.thickness_outer = 0.005
    ball.collision.cloth_friction = 10.0


def in_fist():
    return [i for i in range(NV) if abs(S[i] - FRILL) <= FIST]


def zart():
    P0 = tube_shape()
    G = P0.copy()
    st = star()
    pins, ns = {}, []
    for i in range(NV):
        far = abs(S[i] - FRILL) - FIST
        if far <= 0:
            G[i, :, 0], G[i, :, 2] = st[:, 0], st[:, 1]
            pins.update({i * NU + j: 1.0 for j in range(NU)})
        if far <= 0.012:
            ns += [i * NU + j for j in range(NU)]
    ob, m = cloth_object(P0, P0, [(44, G)], pins, ns)
    ball = load_mesh()
    put_load(ball, LOAD_LOW, 1, 0.8)
    put_load(ball, LOAD_LOW, 44)
    put_load(ball, LOAD_LOW, 92)
    put_load(ball, LOAD_FULL, 150)
    collide(ball)
    out = run(ob, m, 196, {92: "zart", 196: "tele"}, "zart")
    for k, v in out.items():
        np.save(_file(k), v.astype(np.float32))
        print("saved", _file(k), "bottom %.3f top %.3f width %.3f" % (v[..., 1].min(), v[..., 1].max(), np.ptp(v[..., 0])))


HELD = 0.86                      # radians to each side of -x: what stays in the fist


def mouth(P):
    """Where the pinned points go: the held side of the neck stays, the rim of the rest lies in a soft loop."""
    G = P.copy()
    a = np.abs(np.angle(np.exp(1j * (TH - math.pi))))
    held = a <= HELD
    free = np.where(~held)[0]
    # the free part of the rim, in order from one side of the fist round to the other
    order = np.argsort((TH[free] - math.pi) % TAU)
    free = free[order]
    n = len(free)
    u = (np.arange(n) + 0.5) / n
    ends = [P[0, (free[0] - 1) % NU], P[0, (free[-1] + 1) % NU]]
    ang = TAU * u + math.pi
    side = -1.0 if P[0, free[2], 2] < P[0, free[-3], 2] else 1.0
    loop = np.stack([0.150 + 0.140 * np.cos(ang) * (1 + 0.05 * np.cos(2 * ang)), 0.075 - 0.060 * smooth_v(0.0, 0.27, 0.150 + 0.140 * np.cos(ang)) + 0.008 * np.sin(3 * ang + 0.6), side * -0.098 * np.sin(ang) * (1 - 0.10 * np.cos(ang))], 1)
    w = np.clip(np.minimum(u, 1 - u) / 0.12, 0, 1) ** 1.0
    w = (w * w * (3 - 2 * w))[:, None]
    near = np.where(u[:, None] < 0.5, ends[0], ends[1])
    goal = near * (1 - w) + loop * w
    for k in range(3):
        G[k, free] = goal + np.array([0, -S[k], 0])
    return G, held, free


def smooth_v(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def nyit(of):
    P1 = np.load(_file(of)).astype(float)
    G, held, free = mouth(P1)
    pins, ns = {}, []
    for i in in_fist():
        for j in np.where(held)[0]:
            pins[i * NU + j] = 1.0
    for j in free:
        for i in range(2):
            pins[i * NU + j] = 1.0
    for i in range(NV):
        if abs(S[i] - FRILL) - FIST <= 0.012:
            ns += [i * NU + j for j in np.where(held)[0]]
    ob, m = cloth_object(P1, tube_shape(), [(34, G)], pins, ns)
    ball = load_mesh()
    put_load(ball, LOAD_LOW if of == "zart" else LOAD_FULL, 1, 0.97)
    collide(ball)
    out = run(ob, m, 74, {74: "nyitva" if of == "zart" else "nyitva_tele"}, "nyit " + of)
    for k, v in out.items():
        np.save(_file(k), v.astype(np.float32))
        print("saved", _file(k))


# ------------------------------------------------------------------------------------------ the model

def relax(P, n=2, k=0.35):
    """Takes the solver's jitter out without losing the folds; the seam at the bottom has the most of it."""
    low = np.array([smooth(0.80, 0.97, s / LEN) for s in S])[:, None, None]
    for it in range(n + 5):
        w = k if it < n else k * low
        Q = P.copy()
        Q[1:-1] += (w if np.isscalar(w) else w[1:-1]) * ((P[:-2] + P[2:]) / 2 - P[1:-1]) * 0.5
        Q += w * ((np.roll(P, 1, 1) + np.roll(P, -1, 1)) / 2 - P) * 0.5
        P = Q
    return P


def normals(P):
    du = np.roll(P, -1, 1) - np.roll(P, 1, 1)
    dv = np.zeros_like(P)
    dv[1:-1] = P[2:] - P[:-2]
    dv[0], dv[-1] = P[1] - P[0], P[-1] - P[-2]
    N = np.cross(du, dv)
    N /= np.maximum(np.linalg.norm(N, axis=2, keepdims=True), 1e-9)
    return N


HEM = 3                                        # rows of the net under the sewn hem


def geometry(P, light):
    """The cloth with its two sides, the hem round the mouth and the printed stamps. The net stays the same for every
    shape, so the points of one are the points of all."""
    N = normals(P)
    step = 2 if light else 1
    I, J = list(range(0, NV - 1, step)) + [NV - 1], list(range(0, NU, step))
    if light and HEM not in I:
        I = sorted(I + [HEM])
    m = len(J)
    g = Geo().mat("burlap")

    def tone(i, j, inner):
        p = np.array([math.cos(TH[j]) * 0.15, S[i], math.sin(TH[j]) * 0.15])       # on the cloth, not in the air
        k = 0.92 + 0.16 * fbm(p, 9, 2.0)
        low = smooth(0.55, 1.0, S[i] / LEN)
        k *= 1.0 - 0.24 * low * (0.6 + 0.5 * fbm(p, 14, 6.0))
        if i <= HEM:
            k *= 1.05
        return (k, k * (1 - 0.04 * low), k * (1 - 0.10 * low))

    def thick(i):
        return 0.0030 if i < HEM else (0.0024 if i == HEM else 0.0012)
    out = [[g.vert(P[i, j] + N[i, j] * thick(i), tone(i, j, False)) for j in J] for i in I]
    deep = [i for i in I if S[i] <= FRILL + (0.30 if not light else 0.16)]            # nobody sees the inside further down
    inn = [[g.vert(P[i, j] - N[i, j] * 0.0012, tone(i, j, True)) for j in J] for i in deep]

    def uv(i, j):
        return (ROUND * j / NU, S[i])

    def skin(A, ids, turn):
        for a in range(len(ids) - 1):
            for b in range(m):
                c = (b + 1) % m
                e = [uv(ids[a], J[b]), uv(ids[a], J[b] + step), uv(ids[a + 1], J[b] + step), uv(ids[a + 1], J[b])]
                q = [A[a][b], A[a][c], A[a + 1][c], A[a + 1][b]]
                g.face(q[::-1] if turn else q, e[::-1] if turn else e)
    skin(out, I, False)
    skin(inn, deep, True)
    for b in range(m // 2):                         # the seam
        q = [out[-1][b], out[-1][b + 1], out[-1][(m - b - 1) % m], out[-1][(m - b) % m]]
        u = [uv(NV - 1, J[b]), uv(NV - 1, J[b] + step), (uv(NV - 1, J[b] + step)[0], LEN + 0.01), (uv(NV - 1, J[b])[0], LEN + 0.01)]
        z = [(x, y) for n, (x, y) in enumerate(zip(q, u)) if x not in q[:n]]
        if len(z) >= 3:
            g.face([x for x, _ in z], [y for _, y in z])
    # the edge of the mouth, folded over
    top = [g.vert(P[0, j] + N[0, j] * 0.0008 - (P[1, j] - P[0, j]) / max(1e-6, np.linalg.norm(P[1, j] - P[0, j])) * 0.0022, tone(0, j, False)) for j in J]
    for b in range(m):
        c = (b + 1) % m
        g.face((top[b], top[c], out[0][c], out[0][b]), [uv(0, J[b]), uv(0, J[b] + step), uv(1, J[b] + step), uv(1, J[b])])
        g.face((inn[0][b], inn[0][c], top[c], top[b]), [uv(1, J[b]), uv(1, J[b] + step), uv(0, J[b] + step), uv(0, J[b])])
    if not light:
        # the stitches that hold the hem down
        for j in range(0, NU, 2):
            a, b = P[HEM - 1, j] + N[HEM - 1, j] * 0.0034, P[HEM - 1, (j + 1) % NU] + N[HEM - 1, (j + 1) % NU] * 0.0034
            tube(g, [a, (a + b) / 2 + N[HEM - 1, j] * 0.0010, b], 0.0010, 3, srgb(0.86, 0.80, 0.66), caps="flat")
    # the stamp on both sides
    g.mat("pecset")
    st = 2 if light else 1
    for mid in (NU // 4, NU * 3 // 4):
        JJ, II = range(mid - 14, mid + 15, st), range(32, 57, st)
        ids = [[g.vert(P[i, j % NU] + N[i, j % NU] * 0.0022, (1, 1, 1)) for j in JJ] for i in II]
        nj, ni = len(JJ) - 1, len(ids) - 1
        for a in range(ni):
            for b in range(nj):
                u0, u1, v0, v1 = 1 - b / nj, 1 - (b + 1) / nj, 1 - a / ni, 1 - (a + 1) / ni
                g.face((ids[a][b], ids[a][b + 1], ids[a + 1][b + 1], ids[a + 1][b]), [(u0, v0), (u1, v0), (u1, v1), (u0, v1)])
    return g


SHAPES = ["zart", "tele", "nyitva", "nyitva_tele"]


def colours(ob):
    c = ob.data.color_attributes["Col"].data
    v = np.empty(len(c) * 4, np.float32)
    c.foreach_get("color", v)
    return v.reshape(-1, 4)


def model(name, light):
    """zart with three blend shapes: tele, and what the open mouth adds to each of the two."""
    nets = {k: relax(np.load(_file(k)).astype(float)) for k in SHAPES}
    if np.mean(np.sum(normals(nets["zart"]) * (nets["zart"] - nets["zart"].mean(axis=1, keepdims=True)), axis=2)[40:56]) < 0:
        raise SystemExit("the net is inside out")
    y0 = nets["zart"][..., 1].min() - 0.002                 # the bottom of the shut one, nearly empty
    geos = {k: geometry(n - np.array([0, y0, 0]), light) for k, n in nets.items()}
    # how light gets into the folds: from the shut one and the open one
    dark = {}
    for k in ("zart", "nyitva"):
        o = build("_" + k, geos[k], weighted=False, smooth_angle=80)
        plain = colours(o).copy()
        bake_ao([o], 0.85, 48, 0.07)
        dark[k] = colours(o)[:, :3] / np.maximum(plain[:, :3], 1e-6)
        bpy.data.objects.remove(o, do_unlink=True)
    ob = build(name, geos["zart"], weighted=False, smooth_angle=80)
    c = colours(ob).copy()
    c[:, :3] *= np.maximum(np.maximum(0.45 * dark["zart"] + 0.55 * dark["nyitva"], dark["nyitva"] * 0.85), 0.58)
    ob.data.color_attributes["Col"].data.foreach_set("color", c.ravel())
    ob.shape_key_add(name="Basis")
    base = np.array(geos["zart"].v)
    for k in SHAPES[1:]:
        to = np.array(geos[k].v)
        if k == "nyitva_tele":
            to = base + to - np.array(geos["tele"].v)
        q = ob.shape_key_add(name=k)
        for i, (x, y, z) in enumerate(to):
            q.data[i].co = (x, -z, y)
        q.value = 0.0
    print("%s: %d tris, the fist %.4f over the bottom" % (name, tris(ob), -y0))
    return ob


def cord():
    """What ties the neck when no hand holds it: a cord twice round it, a knot and its two ends."""
    g = Geo().mat("canvas")
    col = srgb(0.80, 0.72, 0.55)
    n = 60
    pts = []
    for i in range(n + 1):
        a = TAU * 2.3 * i / n + 0.9
        r = 0.0318 + 0.0012 * math.sin(3 * a)
        pts.append([r * math.sin(a), 0.004 - 0.0085 * i / n + 0.0015 * math.sin(2 * a), r * math.cos(a)])
    tube(g, pts, 0.0036, 6, col)
    k = np.array([0.0, 0.0, 0.0375])
    tube(g, [k + [-0.006, 0.002, 0], k, k + [0.006, -0.001, 0]], [0.0058, 0.0075, 0.0056], 8, mul(col, 0.92))
    for s, l in ((-1, 0.085), (1, 0.112)):
        end = [k, k + [s * 0.012, -0.012, 0.006], k + [s * 0.020, -0.045, 0.012], k + [s * 0.024, -l, 0.022]]
        tube(g, spline(end, 14), 0.0032, 6, mul(col, 0.96))
        e = np.array(end[-1])
        tube(g, [e + [0, 0.004, 0], e, e + [0, -0.006, 0]], [0.0042, 0.0058, 0.0040], 7, mul(col, 0.88))
    ob = build("zsak_kotes", g, weighted=False, smooth_angle=80)
    print("zsak_kotes: %d tris" % tris(ob))
    return ob


def glb(out):
    export(out, [model("zsak_kez", False), model("zsak_kez_b", True), cord()])
    print("exported", out)


def _file(k):
    return os.path.join(os.path.dirname(os.path.abspath(__file__)), "zsak_kez_%s.npy" % k)


if __name__ == "__main__":
    bpy.ops.wm.read_factory_settings(use_empty=True)
    which = sys.argv[sys.argv.index("--") + 1]
    if which == "glb":
        glb(sys.argv[-1])
        sys.exit()
    {"zart": zart, "nyitva": lambda: nyit("zart"), "nyitva_tele": lambda: nyit("tele")}[which]()
