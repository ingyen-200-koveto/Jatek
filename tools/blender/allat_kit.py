# What the animals' builders (deer.py, sun.py) share inside Blender: colours and noise, meshes with
# painted points, tubes and beads, occlusion baked into the paint, the skeleton's weights, and the
# last touch on the exported GLB: which way the hair lies.
#
# Everything is worked out in the game's coordinates (metres, x to the animal's right, y up, the nose
# towards -z) and turned into Blender's (x, -z, y) as it goes in; the glTF exporter turns it back.

import json
import math
import struct

import bmesh
import bpy
import numpy as np

rng = np.random.default_rng(7)


def to_bl(p):
    p = np.asarray(p, float)
    return np.stack([p[..., 0], -p[..., 2], p[..., 1]], axis=-1)


def from_bl(p):
    p = np.asarray(p, float)
    return np.stack([p[..., 0], p[..., 2], -p[..., 1]], axis=-1)


def srgb(c):
    c = np.asarray(c, float)
    return np.where(c <= 0.04045, c / 12.92, ((c + 0.055) / 1.055) ** 2.4)


def ss(e0, e1, x):
    t = np.clip((x - e0) / (e1 - e0), 0.0, 1.0)
    return t * t * (3.0 - 2.0 * t)


def mix(a, b, t):
    t = np.asarray(t, float)[..., None]
    return a * (1.0 - t) + b * t


def vnoise(p):
    """Value noise for an (n, 3) array."""
    i = np.floor(p)
    f = p - i
    f = f * f * (3.0 - 2.0 * f)

    def h(o):
        q = i + o
        return np.modf(np.sin(q @ np.array([12.9898, 78.233, 37.719])) * 43758.5453)[0] % 1.0

    n000, n100, n010, n110 = h([0, 0, 0]), h([1, 0, 0]), h([0, 1, 0]), h([1, 1, 0])
    n001, n101, n011, n111 = h([0, 0, 1]), h([1, 0, 1]), h([0, 1, 1]), h([1, 1, 1])
    x0 = n000 + (n100 - n000) * f[:, 0]
    x1 = n010 + (n110 - n010) * f[:, 0]
    x2 = n001 + (n101 - n001) * f[:, 0]
    x3 = n011 + (n111 - n011) * f[:, 0]
    y0 = x0 + (x1 - x0) * f[:, 1]
    y1 = x2 + (x3 - x2) * f[:, 1]
    return y0 + (y1 - y0) * f[:, 2]


def fbm(p):
    return vnoise(p) * 0.55 + vnoise(p * 2.03 + 7.1) * 0.3 + vnoise(p * 4.1 + 3.3) * 0.15


def make_obj(name, verts_game, faces):
    me = bpy.data.meshes.new(name)
    me.from_pydata([tuple(v) for v in to_bl(verts_game)], [], [tuple(f) for f in faces])
    me.update()
    ob = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(ob)
    return ob


def clean(ob):
    """The poles of the spheres repeat a point: weld them, drop the empty faces, face out.
    (Colours, UVs and vertex groups are on the mesh already and come along.)"""
    bm = bmesh.new()
    bm.from_mesh(ob.data)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-6)
    bmesh.ops.dissolve_degenerate(bm, edges=bm.edges, dist=1e-7)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(ob.data)
    bm.free()
    ob.data.polygons.foreach_set("use_smooth", np.ones(len(ob.data.polygons), bool))


def set_attrs(ob, col_srgb, alpha, hair):
    """Per point: the colour (linear in the file; alpha 0 = wet or bare, 1 = fur), and in the UVs
    where it is at rest and how long the hair is there (0..1, an ear's below zero): UV = x, y;
    UV2 = z, hair."""
    me = ob.data
    pg = from_bl(np.array([v.co for v in me.vertices]))
    lin = srgb(np.clip(col_srgb, 0.0, 1.0))
    rgba = np.concatenate([lin, np.asarray(alpha, float)[:, None]], axis=1)
    ca = me.color_attributes.get("Col") or me.color_attributes.new("Col", "FLOAT_COLOR", "POINT")
    ca.data.foreach_set("color", rgba.astype(np.float32).ravel())
    me.color_attributes.active_color = ca
    me.color_attributes.render_color_index = me.color_attributes.active_color_index
    li = np.zeros(len(me.loops), np.int32)
    me.loops.foreach_get("vertex_index", li)
    for name, uv in (("UVMap", np.stack([pg[:, 0], 1.0 - pg[:, 1]], 1)), ("UV2", np.stack([pg[:, 2], 1.0 - np.asarray(hair, float)], 1))):
        layer = me.uv_layers.get(name) or me.uv_layers.new(name=name)
        layer.data.foreach_set("uv", uv[li].astype(np.float32).ravel())


def grid_faces(nu, nv, offset=0, flip=False, wrap=False):
    f = []
    cols = nv if wrap else nv - 1
    for i in range(nu - 1):
        for j in range(cols):
            a = offset + i * nv + j
            b = offset + i * nv + (j + 1) % nv
            c = offset + (i + 1) * nv + (j + 1) % nv
            d = offset + (i + 1) * nv + j
            f.append((a, d, c, b) if flip else (a, b, c, d))
    return f


def smooth_path(P, R, steps=5):
    P = np.asarray(P, float)
    R = np.asarray(R, float)
    out_p, out_r = [], []
    n = len(P)
    for i in range(n - 1):
        p0 = P[max(i - 1, 0)]
        p1, p2 = P[i], P[i + 1]
        p3 = P[min(i + 2, n - 1)]
        for s in range(steps):
            t = s / steps
            t2, t3 = t * t, t * t * t
            p = 0.5 * ((2 * p1) + (-p0 + p2) * t + (2 * p0 - 5 * p1 + 4 * p2 - p3) * t2 + (-p0 + 3 * p1 - 3 * p2 + p3) * t3)
            out_p.append(p)
            out_r.append(R[i] + (R[i + 1] - R[i]) * t)
    out_p.append(P[-1])
    out_r.append(R[-1])
    return np.array(out_p), np.array(out_r)


def tube(P, R, seg, pts, faces, cols, colf, rough=0.0, ribs=0):
    P, R = smooth_path(P, R)
    n = len(P)
    off = len(pts)
    up = np.array([0.31, 0.2, 0.93])
    prev_side = None
    for i in range(n):
        t = P[min(i + 1, n - 1)] - P[max(i - 1, 0)]
        t /= np.linalg.norm(t)
        side = np.cross(t, up) if prev_side is None else prev_side - t * (prev_side @ t)
        side /= np.linalg.norm(side)
        prev_side = side
        bi = np.cross(t, side)
        for k in range(seg):
            a = 2 * math.pi * k / seg
            r = R[i] * (1.0 + rough * (rng.random() - 0.5))
            if ribs:                    # grooves along it, like an antler's
                r *= 1.0 - 0.13 * (0.5 + 0.5 * math.cos(ribs * a + 2.2 * math.sin(i * 0.35)))
            pts.append(P[i] + (side * math.cos(a) + bi * math.sin(a)) * r)
            cols.append(colf(i / (n - 1)))
    for i in range(n - 1):
        for k in range(seg):
            a = off + i * seg + k
            b = off + i * seg + (k + 1) % seg
            faces.append((a, b, b + seg, a + seg))
    # a point on the tip
    tip = len(pts)
    pts.append(P[-1] + (P[-1] - P[-2]) / max(1e-6, np.linalg.norm(P[-1] - P[-2])) * R[-1])
    cols.append(colf(1.0))
    last = off + (n - 1) * seg
    for k in range(seg):
        faces.append((last + k, last + (k + 1) % seg, tip))
    # close the base
    c0 = len(pts)
    pts.append(P[0])
    cols.append(colf(0.0))
    for k in range(seg):
        faces.append((off + (k + 1) % seg, off + k, c0))


def knob(c, r, pts, faces, cols, col):
    off = len(pts)
    nlat, nlon = 4, 6
    for i in range(nlat + 1):
        ph = math.pi * i / nlat
        for j in range(nlon):
            th = 2 * math.pi * j / nlon
            pts.append(c + np.array([math.sin(ph) * math.cos(th), math.cos(ph), math.sin(ph) * math.sin(th)]) * r)
            cols.append(col)
    for i in range(nlat):
        for j in range(nlon):
            p0 = off + i * nlon + j
            p1 = off + i * nlon + (j + 1) % nlon
            p2 = off + (i + 1) * nlon + (j + 1) % nlon
            p3 = off + (i + 1) * nlon + j
            faces.append((p0, p1, p2, p3))


def select_only(*obs, active=None):
    for o in bpy.context.view_layer.objects:
        o.select_set(False)
    for o in obs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = active or obs[0]


def bind(ob, rig):
    ob.parent = rig
    m = ob.modifiers.new("Armature", "ARMATURE")
    m.object = rig


def bake_ao(body, hide, floor=0.3):
    sc = bpy.context.scene
    sc.render.engine = "CYCLES"
    sc.cycles.samples = 96
    sc.cycles.use_denoising = False
    sc.render.bake.target = "VERTEX_COLORS"
    me = body.data
    mat = bpy.data.materials.new("bake")
    mat.use_nodes = True
    me.materials.append(mat)
    ao = me.color_attributes.new("ao", "FLOAT_COLOR", "POINT")
    me.color_attributes.active_color = ao
    for o in hide:
        o.hide_render = True
    select_only(body)
    bpy.ops.object.bake(type="AO")
    for o in hide:
        o.hide_render = False
    a = np.zeros(len(me.vertices) * 4, np.float32)
    ao.data.foreach_get("color", a)
    a = a.reshape(-1, 4)[:, 0]
    col = me.color_attributes["Col"]
    c = np.zeros(len(me.vertices) * 4, np.float32)
    col.data.foreach_get("color", c)
    c = c.reshape(-1, 4)
    k = floor + (1.0 - floor) * np.clip(a, 0, 1) ** 1.15
    c[:, :3] *= k[:, None]
    col.data.foreach_set("color", c.ravel())
    me.color_attributes.remove(ao)
    me.color_attributes.active_color = me.color_attributes["Col"]
    me.color_attributes.render_color_index = me.color_attributes.active_color_index
    me.materials.clear()
    print("ao: mean %.2f min %.2f" % (float(a.mean()), float(a.min())))


def heat_weights(body, rig, size=10.0):
    """Skin weights by bone heat. Blender's solver gives up on a model this small, so it runs on a
    copy `size` times as big, and the weights come back by vertex index."""
    bb = body.copy()
    bb.data = body.data.copy()
    br = rig.copy()
    br.data = rig.data.copy()
    for o in (bb, br):
        bpy.context.scene.collection.objects.link(o)
        o.scale = (size, size, size)
    select_only(bb, br, active=br)
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    select_only(bb, br, active=br)
    bpy.ops.object.parent_set(type="ARMATURE_AUTO")
    names = {g.index: g.name for g in bb.vertex_groups}
    for g in bb.vertex_groups:
        if body.vertex_groups.get(g.name) is None:
            body.vertex_groups.new(name=g.name)
    for v in bb.data.vertices:
        for g in v.groups:
            if g.weight > 0.0:
                body.vertex_groups[names[g.group]].add([v.index], g.weight, "REPLACE")
    for o in (bb, br):
        d = o.data
        bpy.data.objects.remove(o)
        if isinstance(d, bpy.types.Mesh):
            bpy.data.meshes.remove(d)
        else:
            bpy.data.armatures.remove(d)
    bind(body, rig)


def fill_weights(body, bones):
    """Heat weighting gives up on some points (it says so in the log): those would stay put while
    the bones move. Each one follows the nearest bone instead."""
    me = body.data
    n = len(me.vertices)
    co = np.zeros(n * 3)
    me.vertices.foreach_get("co", co)
    p = from_bl(co.reshape(-1, 3))
    segs = [(name, np.array(h, float), np.array(t, float)) for name, h, t, _ in bones if not name.startswith("ear")]
    total = np.zeros(n)
    for v in me.vertices:
        total[v.index] = sum(g.weight for g in v.groups)
    lost = np.nonzero(total < 0.05)[0]
    for i in lost:
        q = p[i]
        best, bd = None, 1e9
        for name, h, t in segs:
            d = t - h
            k = np.clip((q - h) @ d / (d @ d), 0.0, 1.0)
            dist = np.linalg.norm(q - (h + d * k))
            if dist < bd:
                best, bd = name, dist
        body.vertex_groups[best].add([int(i)], 1.0, "REPLACE")
    print("weights filled in for", len(lost), "of", n, "verts")


def smooth_weights(body, f, repeat):
    """Each point's weights drift towards its neighbours' a few times, then add up to one."""
    me = body.data
    n = len(me.vertices)
    ng = len(body.vertex_groups)
    W = np.zeros((n, ng))
    for v in me.vertices:
        for g in v.groups:
            W[v.index, g.group] = g.weight
    e = np.zeros(len(me.edges) * 2, np.int64)
    me.edges.foreach_get("vertices", e)
    e = e.reshape(-1, 2)
    deg = np.bincount(e.ravel(), minlength=n).astype(float)
    deg[deg == 0] = 1.0
    for _ in range(repeat):
        acc = np.zeros_like(W)
        np.add.at(acc, e[:, 0], W[e[:, 1]])
        np.add.at(acc, e[:, 1], W[e[:, 0]])
        W = (1.0 - f) * W + f * acc / deg[:, None]
    W[W < 0.002] = 0.0
    W /= np.maximum(W.sum(axis=1, keepdims=True), 1e-9)
    for gi, g in enumerate(body.vertex_groups):
        nz = np.nonzero(W[:, gi])[0]
        g.remove([int(i) for i in range(n)])
        for i in nz:
            g.add([int(i)], float(W[i, gi]), "REPLACE")


def build_rig(name, bones):
    """bones: [name, head, tail, parent's name or None], in the game's coordinates."""
    arm = bpy.data.armatures.new(name)
    ob = bpy.data.objects.new(name, arm)
    bpy.context.scene.collection.objects.link(ob)
    bpy.context.view_layer.objects.active = ob
    bpy.ops.object.mode_set(mode="EDIT")
    made = {}
    for nm, h, t, parent in bones:
        eb = arm.edit_bones.new(nm)
        eb.head = tuple(to_bl(np.array(h, float)))
        eb.tail = tuple(to_bl(np.array(t, float)))
        if parent:
            eb.parent = made[parent]
        made[nm] = eb
    bpy.ops.object.mode_set(mode="OBJECT")
    return ob


def follow(ob, bone):
    """The whole of it goes with one bone."""
    vg = ob.vertex_groups.new(name=bone)
    vg.add(list(range(len(ob.data.vertices))), 1.0, "REPLACE")


def points(ob):
    """(places, normals) of a mesh's points, in the game's coordinates."""
    n = len(ob.data.vertices)
    a = np.zeros(n * 3)
    b = np.zeros(n * 3)
    ob.data.vertices.foreach_get("co", a)
    ob.data.vertices.foreach_get("normal", b)
    return from_bl(a.reshape(-1, 3)), from_bl(b.reshape(-1, 3))


def thin(ob, ratio, coarse=None, factor=1.0, first=0.33):
    """Fewer triangles: evenly at first, then most where `coarse(points)` is near 1."""
    bpy.context.view_layer.objects.active = ob
    for o in bpy.context.selected_objects:
        o.select_set(False)
    ob.select_set(True)
    for step in range(2):
        m = ob.modifiers.new("dec", "DECIMATE")
        m.ratio = first if step == 0 else ratio
        if step == 1 and coarse is not None:
            p, _ = points(ob)
            g = ob.vertex_groups.new(name="keep")
            for i, w in enumerate(coarse(p)):
                g.add([i], float(w), "REPLACE")
            m.vertex_group = "keep"
            m.vertex_group_factor = factor
        m.use_symmetry = True
        m.symmetry_axis = "X"
        bpy.ops.object.modifier_apply(modifier="dec")
    if ob.vertex_groups.get("keep"):
        ob.vertex_groups.remove(ob.vertex_groups["keep"])
    me = ob.data
    me.polygons.foreach_set("use_smooth", np.ones(len(me.polygons), bool))
    print(ob.name, sum(len(p.vertices) - 2 for p in me.polygons), "triangles", len(me.vertices), "points")


def mend(ob):
    """Slivers left over from the thinning have no direction of their own and light up as specks."""
    bm = bmesh.new()
    bm.from_mesh(ob.data)
    bmesh.ops.dissolve_degenerate(bm, edges=bm.edges, dist=2e-4)
    bmesh.ops.triangulate(bm, faces=bm.faces)
    bad = [f for f in bm.faces if f.calc_area() < 1e-9]
    if bad:
        bmesh.ops.delete(bm, geom=bad, context="FACES_ONLY")
    # (a triangle folded over against everything round it)
    bm.normal_update()
    for f in bm.faces:
        near = [g for e in f.edges for g in e.link_faces if g is not f]
        if near and sum(f.normal.dot(g.normal) for g in near) / len(near) < 0.0:
            v = max(f.verts, key=lambda q: sum(1 for g in q.link_faces if g.normal.dot(f.normal) < 0.0))
            v.co = sum((e.other_vert(v).co for e in v.link_edges), v.co * 0) / len(v.link_edges)
    bm.normal_update()
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(ob.data)
    bm.free()
    ob.data.polygons.foreach_set("use_smooth", np.ones(len(ob.data.polygons), bool))


def export(path, *obs):
    select_only(*obs, active=obs[0])
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", use_selection=True, export_colors=True,
                              export_normals=True, export_texcoords=True, export_materials="PLACEHOLDER",
                              export_animations=False, export_skins=True, export_yup=True, export_apply=False,
                              export_def_bones=False)
    print("exported", path)


def lay_hair(path, name, comb):
    """Writes which way the hair lies into the GLB as the mesh's tangents, so that it turns with the
    skin: comb(points, normals) -> directions; only the part along the skin is kept."""
    raw = open(path, "rb").read()
    jl = struct.unpack("<I", raw[12:16])[0]
    g = json.loads(raw[20:20 + jl])
    bl = struct.unpack("<I", raw[20 + jl:24 + jl])[0]
    blob = bytearray(raw[28 + jl:28 + jl + bl])

    def read(i):
        a = g["accessors"][i]
        v = g["bufferViews"][a["bufferView"]]
        o = v.get("byteOffset", 0) + a.get("byteOffset", 0)
        assert a["componentType"] == 5126 and a["type"] == "VEC3" and v.get("byteStride", 12) == 12
        return np.frombuffer(bytes(blob[o:o + 12 * a["count"]]), np.float32).reshape(-1, 3).astype(float)

    for me in g["meshes"]:
        if me["name"] != name:
            continue
        for pr in me["primitives"]:
            p, n = read(pr["attributes"]["POSITION"]), read(pr["attributes"]["NORMAL"])
            n = n / np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-9)
            t = comb(p, n)
            t = t - n * np.sum(t * n, axis=1, keepdims=True)
            ln = np.linalg.norm(t, axis=1)
            # (hair standing straight up has no direction of its own: any will do)
            other = np.cross(n, np.where(np.abs(n[:, :1]) < 0.7, [[1.0, 0, 0]], [[0, 0, 1.0]]))
            t = np.where(ln[:, None] < 1e-4, other, t)
            t /= np.linalg.norm(t, axis=1, keepdims=True)
            data = np.concatenate([t, np.ones((len(t), 1))], axis=1).astype("<f4").tobytes()
            while len(blob) % 4:
                blob.append(0)
            g["bufferViews"].append({"buffer": 0, "byteOffset": len(blob), "byteLength": len(data), "target": 34962})
            blob += data
            g["accessors"].append({"bufferView": len(g["bufferViews"]) - 1, "componentType": 5126, "count": len(t), "type": "VEC4"})
            pr["attributes"]["TANGENT"] = len(g["accessors"]) - 1
            print("hair laid on", name, len(t), "points")
    g["buffers"][0]["byteLength"] = len(blob)
    js = json.dumps(g, separators=(",", ":")).encode()
    js += b" " * (-len(js) % 4)
    blob += b"\0" * (-len(blob) % 4)
    with open(path, "wb") as f:
        f.write(struct.pack("<4sII", b"glTF", 2, 12 + 8 + len(js) + 8 + len(blob)))
        f.write(struct.pack("<I4s", len(js), b"JSON") + js)
        f.write(struct.pack("<I4s", len(blob), b"BIN\0") + bytes(blob))
