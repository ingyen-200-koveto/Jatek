"""Blender: the title as a thing that can stand in the grass. The letters of betuk.py as soft,
rounded bodies on a dark board that follows their outline; the i's dot is a coiled shell, the
accents of the "ő" are eyes on stalks.

  blender -b --python tools/store/cim_mesh.py -- out.glb "Csigaszedő"          (or "Snail|Pickers")
UV: the whole title seen from the front, so the shell's bands can be painted along the strokes (cim_szin.py)."""
import math
import os
import sys

import bpy
import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import betuk  # noqa: E402

args = sys.argv[sys.argv.index("--") + 1:]
OUT, TITLE = args[0], args[1]
VOX = float(args[2]) if len(args) > 2 else 0.016
FLAT = 0.66            # how deep the letters are, as a share of their width
BOARD = 0.088          # the board's rim round the letters

bpy.ops.wm.read_factory_settings(use_empty=True)
strokes = betuk.layout(TITLE.split("|"))
lo, hi = betuk.bounds(strokes, 0.14)


def tube(path, closed, grow=0.0, seg=20):
    """A round tube along the path with ball ends, as vertices and faces; x to the right, z up, y towards the back."""
    P = path[:, :2]
    r = path[:, 2] + grow
    step = max(1, int(0.03 / max(1e-4, np.hypot(*np.diff(P[:2], axis=0)[0])))) if len(P) > 1 else 1
    if len(P) > 1:
        idx = np.arange(0, len(P), step)
        if not closed and idx[-1] != len(P) - 1:
            idx = np.append(idx, len(P) - 1)
        P, r = P[idx], r[idx]
    rings = []
    n = len(P)
    if n > 1:
        T = (np.roll(P, -1, 0) - np.roll(P, 1, 0)) if closed else np.gradient(P, axis=0)
        T /= np.linalg.norm(T, axis=1)[:, None]
        ends = [] if closed else [(0, -1), (n - 1, 1)]
        order = [(P[i], T[i], r[i]) for i in range(n)]
    else:
        T = np.array([[1.0, 0.0]])
        ends = [(0, -1), (0, 1)]
        order = [(P[0], T[0], r[0])]
    caps = {}
    for (i, way) in ends:
        caps[way] = [(P[i] + T[i] * way * r[i] * math.sin(a), T[i], r[i] * math.cos(a)) for a in np.linspace(0, math.pi / 2, 9)[1:]]
    if caps:
        order = caps[-1][::-1] + order + caps[1]
    V, F = [], []
    for (p, t, rr) in order:
        nx = np.array([-t[1], t[0]])
        for k in range(seg):
            a = math.tau * k / seg
            q = p + nx * math.cos(a) * rr
            V.append((q[0], math.sin(a) * rr, q[1]))
    m = len(order)
    for i in range(m if closed and n > 1 else m - 1):
        for k in range(seg):
            a, b = i * seg + k, i * seg + (k + 1) % seg
            c, d = ((i + 1) % m) * seg + (k + 1) % seg, ((i + 1) % m) * seg + k
            F.append((a, b, c, d))
    return V, F


def body(name, parts, depth, back, vox, smooth=4, ratio=0.25):
    V, F = [], []
    for (v, f) in parts:
        o = len(V)
        V += v
        F += [tuple(i + o for i in q) for q in f]
    me = bpy.data.meshes.new(name)
    me.from_pydata([(x, y * depth + back, z) for x, y, z in V], [], F)
    ob = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(ob)
    bpy.context.view_layer.objects.active = ob
    ob.select_set(True)
    if vox:
        mo = ob.modifiers.new("r", "REMESH")
        mo.mode = "VOXEL"
        mo.voxel_size = vox
        ms = ob.modifiers.new("s", "SMOOTH")
        ms.factor = 0.5
        ms.iterations = smooth
        md = ob.modifiers.new("d", "DECIMATE")
        md.ratio = ratio
        for q in ("r", "s", "d"):
            bpy.ops.object.modifier_apply(modifier=q)
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.mesh.normals_make_consistent(inside=False)
    bpy.ops.object.mode_set(mode="OBJECT")
    for p in ob.data.polygons:
        p.use_smooth = True
    ob.select_set(False)
    return ob


def material(name, col, rough):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (*col, 1)
    b.inputs["Roughness"].default_value = rough
    return m


MAT = {"betu": material("betu", (1, .85, .6), .3), "hatlap": material("hatlap", (.03, .014, .006), .5), "haz": material("haz", (.65, .3, .1), .3),
       "szem": material("szem", (1, 1, 1), .15), "pupilla": material("pupilla", (.02, .01, .005), .1), "szar": material("szar", (.9, .72, .5), .35)}


obs = []
letters = sorted({s["letter"] for s in strokes})
for l in letters:
    parts = [tube(s["path"], s["closed"]) for s in strokes if s["letter"] == l and s["kind"] == "stroke"]
    if parts:
        ob = body("betu_%d" % l, parts, FLAT, 0.0, VOX)
        ob.data.materials.append(MAT["betu"])
        obs.append(ob)
for i, s in enumerate(strokes):
    c = s["path"][0]
    if s["kind"] == "dot":
        path = betuk.coil(c, c[2], s.get("turn", 0))
        V, F = tube(path, False, 0.0, 18)
        # the inner turns stand out towards the viewer, as the spire of a shell does
        V = [(x, y * 0.95 - 0.05 * max(0.0, 1 - math.hypot(x - c[0], z - c[1]) / c[2]) * 1.6 * c[2] / 0.2, z) for x, y, z in V]
        ob = body("haz_%d" % i, [(V, F)], 1.0, -0.02, 0)
        ob.data.materials.append(MAT["haz"])
        obs.append(ob)
    elif s["kind"] == "stalk":
        ob = body("szar_%d" % i, [tube(s["path"], False)], 0.95, -0.015, 0)
        ob.data.materials.append(MAT["szar"])
        obs.append(ob)
    elif s["kind"] == "eye":
        ob = body("szem_%d" % i, [tube(s["path"], False, 0.0, 28)], 1.0, -0.05, 0)
        ob.data.materials.append(MAT["szem"])
        obs.append(ob)
        # the pupil: a cap on the eyeball, looking down to the left where the pickers' hands are
        r = c[2]
        look = np.array([-0.42, -0.80, -0.30])
        look /= np.linalg.norm(look)
        q = np.array([[c[0] + look[0] * r * 0.52, c[1] + look[2] * r * 0.52, r * 0.60]])
        ob = body("pupilla_%d" % i, [tube(q, False, 0.0, 24)], 1.0, -0.05 + look[1] * r * 0.52, 0)
        ob.data.materials.append(MAT["pupilla"])
        obs.append(ob)
board = [tube(s["path"], s["closed"], BOARD if s["kind"] != "stalk" else BOARD * 0.8) for s in strokes]
ob = body("hatlap", board, 0.30, 0.085, VOX * 1.3, 6, 0.3)
ob.data.materials.append(MAT["hatlap"])
obs.append(ob)

for ob in obs:
    uv = ob.data.uv_layers.new(name="UVMap")
    for lp in ob.data.loops:
        v = ob.data.vertices[lp.vertex_index].co
        uv.data[lp.index].uv = ((v.x - lo[0]) / (hi[0] - lo[0]), (v.z - lo[1]) / (hi[1] - lo[1]))
print("tris", sum(sum(len(p.vertices) - 2 for p in o.data.polygons) for o in obs), "bounds", lo, hi)
bpy.ops.export_scene.gltf(filepath=OUT, export_format="GLB", export_yup=True, export_apply=True)
