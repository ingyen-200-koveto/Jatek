# Blender: thins the hand out, cuts it into a palm and a back like a real glove, unwraps it and
# rigs it to the bones of hand_def.py.
#
#   blender -b --factory-startup --python tools/blender/hand.py -- SHAPE.npz THIN.npz
#   blender -b --factory-startup --python tools/blender/hand.py -- THIN.npz OUT.glb SLEEVE.npz...
#   blender -b --factory-startup --python tools/blender/hand.py -- --light THIN.npz OUT.glb
#
# The first call writes the thin mesh with its UVs, for hand_paint.py. The second puts the hand,
# its bones and the sleeves (tools/blender/sleeve.py) into one GLB. The third makes the light copy
# of the glove that the characters wear.

import math
import os
import sys

import bmesh
import bpy
import numpy as np
from mathutils import Matrix, Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import hand_def as H  # noqa: E402

ARGS = sys.argv[sys.argv.index("--") + 1:]
TRIS = 11000
LIGHT_TRIS = 2600
SLEEVE_TRIS = 7500
SLEEVE_LEN = 0.48          # metres of arm in one texture height (sleeve_paint.py)


def gb(p):
    """Godot axes to Blender axes."""
    return (p[0], -p[2], p[1])


def clear():
    for o in list(bpy.data.objects):
        bpy.data.objects.remove(o)


def mesh_from(name, v, f):
    me = bpy.data.meshes.new(name)
    me.vertices.add(len(v))
    me.vertices.foreach_set("co", np.asarray(v, float).ravel())
    me.loops.add(len(f) * 3)
    me.loops.foreach_set("vertex_index", np.asarray(f, np.int32).ravel())
    me.polygons.add(len(f))
    me.polygons.foreach_set("loop_start", np.arange(0, len(f) * 3, 3, dtype=np.int32))
    me.polygons.foreach_set("use_smooth", np.ones(len(f), bool))
    me.update()
    me.validate()
    o = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(o)
    return o


def active(o):
    bpy.ops.object.select_all(action="DESELECT")
    o.select_set(True)
    bpy.context.view_layer.objects.active = o


def co(me):
    a = np.empty(len(me.vertices) * 3)
    me.vertices.foreach_get("co", a)
    return a.reshape(-1, 3)


def back_field(P):
    """The local 'back of the hand' direction at each point, blended over the bones."""
    W = H.weights(P)
    B = H.bones()
    out = np.zeros_like(P)
    for name, w in W.items():
        out += w[:, None] * B[name][3]
    return out / np.maximum(np.linalg.norm(out, axis=1, keepdims=True), 1e-9)


def first(src, out):
    d = np.load(src)
    clear()
    o = mesh_from("hand", d["verts"].astype(float), d["faces"])
    active(o)
    m = o.modifiers.new("d", "DECIMATE")
    m.ratio = TRIS / len(d["faces"])
    m.use_collapse_triangulate = True
    bpy.ops.object.modifier_apply(modifier="d")
    me = o.data
    P = co(me)
    # palm or back, face by face; the edges between the two are the seams
    bm = bmesh.new()
    bm.from_mesh(me)
    bm.faces.ensure_lookup_table()
    C = np.array([f.calc_center_median()[:] for f in bm.faces])
    N = np.array([f.normal[:] for f in bm.faces])
    side = (np.sum(back_field(C) * N, axis=1) > 0.0)
    cap = (C[:, 2] > H.CUFF_Z * 0.001 - 0.0009) & (N[:, 2] > 0.7)
    lab = np.where(cap, 2, side.astype(int))
    for _ in range(3):
        # flip little patches that ended up on the wrong side
        seen = np.zeros(len(lab), bool)
        for s in range(len(lab)):
            if seen[s]:
                continue
            comp, stack = [], [s]
            seen[s] = True
            while stack:
                i = stack.pop()
                comp.append(i)
                for e in bm.faces[i].edges:
                    for g in e.link_faces:
                        if not seen[g.index] and lab[g.index] == lab[s]:
                            seen[g.index] = True
                            stack.append(g.index)
            if len(comp) < 250 and lab[s] != 2:
                lab[comp] = 1 - lab[s]
    for e in bm.edges:
        fs = e.link_faces
        e.seam = len(fs) == 2 and lab[fs[0].index] != lab[fs[1].index]
    bm.to_mesh(me)
    bm.free()
    me.uv_layers.new(name="UVMap")
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.unwrap(method="ANGLE_BASED", margin=0.0)
    bpy.ops.uv.select_all(action="SELECT")
    bpy.ops.uv.average_islands_scale()
    bpy.ops.uv.pack_islands(rotate=True, margin=0.012)
    bpy.ops.object.mode_set(mode="OBJECT")
    me.calc_loop_triangles()
    T = np.array([t.vertices[:] for t in me.loop_triangles], np.int32)
    L = np.array([t.loops[:] for t in me.loop_triangles], np.int32)
    uv = np.empty(len(me.loops) * 2)
    me.uv_layers[0].data.foreach_get("uv", uv)
    uv = uv.reshape(-1, 2)
    # normals from the full-size surface: the thinned mesh keeps its soft shading
    from mathutils.kdtree import KDTree
    kd = KDTree(len(d["verts"]))
    for i, q in enumerate(d["verts"]):
        kd.insert(Vector(q.tolist()), i)
    kd.balance()
    P = co(me)
    near = np.array([kd.find(Vector(p))[1] for p in P])
    np.savez_compressed(out, verts=P, tris=T, uv=uv[L], normals=d["normals"][near], lab=lab[np.array([t.polygon_index for t in me.loop_triangles])],
                        field=d["field"], lo=d["lo"], vox=d["vox"])
    print("hand thinned: %d verts, %d tris; uv area %.2f" % (len(P), len(T), sum(
        abs(np.cross(u[1] - u[0], u[2] - u[0])) / 2 for u in uv[L])))


def uv_mesh(name, v, tris, uv, normals=None):
    """A mesh in Blender's axes from Godot-space arrays, UVs per corner (v up)."""
    o = mesh_from(name, np.array([gb(p) for p in v]), tris)
    me = o.data
    lay = me.uv_layers.new(name="UVMap")
    lay.data.foreach_set("uv", np.asarray(uv, float).reshape(-1, 2).ravel())
    if normals is not None:
        me.use_auto_smooth = True
        nb = [gb(n) for n in normals]
        me.normals_split_custom_set_from_vertices(nb)
    return o


def rig(o, v):
    """The bones of hand_def.py on mesh o, whose vertices (Godot axes) are v."""
    B = H.bones()
    arm = bpy.data.armatures.new("rig")
    ao = bpy.data.objects.new("rig", arm)
    bpy.context.scene.collection.objects.link(ao)
    active(ao)
    bpy.ops.object.mode_set(mode="EDIT")
    for name, (head, tail, parent, back) in B.items():
        eb = arm.edit_bones.new(name)
        eb.head = gb(head)
        eb.tail = gb(tail)
        eb.align_roll(Vector(gb(back)))
        if parent:
            eb.parent = arm.edit_bones[parent]
    bpy.ops.object.mode_set(mode="OBJECT")
    W = H.weights(v)
    names = list(W)
    M = np.stack([W[n] for n in names], axis=1)
    # at most four bones per vertex
    order = np.argsort(-M, axis=1)
    for i in range(M.shape[0]):
        M[i, order[i, 4:]] = 0.0
    M /= M.sum(axis=1, keepdims=True)
    for k, n in enumerate(names):
        g = o.vertex_groups.new(name=n)
        for i in np.nonzero(M[:, k] > 0.002)[0]:
            g.add([int(i)], float(M[i, k]), "REPLACE")
    o.parent = ao
    mod = o.modifiers.new("rig", "ARMATURE")
    mod.object = ao


def export(out):
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.export_scene.gltf(filepath=out, export_format="GLB", use_selection=True, export_yup=True, export_materials="PLACEHOLDER",
                              export_animations=False, export_tangents=True, export_skins=True, export_def_bones=False, export_colors=True)
    print("wrote", out, os.path.getsize(out) // 1024, "KB")


def light(thin, out):
    """The same glove with far fewer triangles, same UVs and bones."""
    clear()
    d = np.load(thin)
    o = uv_mesh("glove", d["verts"], d["tris"], d["uv"])
    active(o)
    # one surface: the corners along the UV seams share their vertices
    m = o.modifiers.new("d", "DECIMATE")
    m.ratio = LIGHT_TRIS / len(d["tris"])
    m.use_collapse_triangulate = True
    bpy.ops.object.modifier_apply(modifier="d")
    for p in o.data.polygons:
        p.use_smooth = True
    b = co(o.data)
    rig(o, np.stack([b[:, 0], b[:, 2], -b[:, 1]], axis=1))
    o.data.materials.append(bpy.data.materials.new("glove"))
    print("light glove: %d tris" % len(o.data.polygons))
    export(out)


def second(thin, out, sleeves):
    clear()
    d = np.load(thin)
    v = d["verts"]
    o = uv_mesh("glove", v, d["tris"], d["uv"], d["normals"])
    rig(o, v)
    mat = bpy.data.materials.new("glove")
    o.data.materials.append(mat)
    for path in sleeves:
        s = np.load(path)
        n = s.files[0].split(".")[0]
        uv = s[n + ".uv"].copy()
        uv[..., 1] /= SLEEVE_LEN
        q = uv_mesh(n, s[n + ".v"], s[n + ".t"], uv)
        ca = q.data.color_attributes.new("Color", "FLOAT_COLOR", "POINT")
        ca.data.foreach_set("color", s[n + ".c"].astype(float).ravel())
        if len(s[n + ".t"]) > SLEEVE_TRIS:
            active(q)
            m = q.modifiers.new("d", "DECIMATE")
            m.ratio = SLEEVE_TRIS / len(s[n + ".t"])
            bpy.ops.object.modifier_apply(modifier="d")
        q.data.materials.append(bpy.data.materials.new(n))
    export(out)


if ARGS[0] == "--light":
    light(*ARGS[1:])
elif len(ARGS) == 2:
    first(*ARGS)
else:
    second(ARGS[0], ARGS[1], ARGS[2:])
