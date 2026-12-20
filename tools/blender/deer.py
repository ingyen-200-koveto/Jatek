# The roe deer: the body from deer_shape.py, plus cupped ears, eyes, split hooves and a buck's
# antlers, painted per vertex, rigged and exported as one GLB.
#
#   python3 tools/blender/deer_shape.py /tmp/deer_shape.npz
#   blender -b --factory-startup --python tools/blender/deer.py -- /tmp/deer_shape.npz assets/animals/deer.glb
#
# Everything is worked out in the game's coordinates (metres, x to the deer's right, y up, the
# nose towards -z) and turned into Blender's (x, -z, y) as it goes in; the glTF exporter turns
# it back. Bones: body, neck1, neck2, head, ear.L/R, tail, fl_up/fl_lo.L/R, hl_up/hl_lo.L/R.
#
# The coat mesh carries its rest position for the fur shader: UV = (x, y), UV2 = (z, hair flow:
# 0 lies back along the body, 1 runs down the legs, 2 is an ear). Colours are linear, alpha 0
# marks the wet nose and the shiny hooves. Ambient occlusion is baked into the colours.

import bpy
import bmesh
import math
import sys

import numpy as np

args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
SRC = args[0] if args else "/tmp/deer_shape.npz"
OUT = args[1] if len(args) > 1 else "assets/animals/deer.glb"

rng = np.random.default_rng(7)
D = np.load(SRC)
HEAD_J = np.array(D["head_j"], float)
PITCH = float(D["head_pitch"])
EYE = np.array(D["eye"], float)
HF = np.array([0.0, -math.sin(PITCH), -math.cos(PITCH)])
HU = np.array([0.0, math.cos(PITCH), -math.sin(PITCH)])
X = np.array([1.0, 0, 0])


def hp(x, v, u):
    return HEAD_J + x * X + v * HU + u * HF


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


# --- colours (picked by eye in sRGB) -----------------------------------------------------------
COAT = np.array([0.5, 0.34, 0.225])       # the red-brown summer coat coming through
GREY = np.array([0.43, 0.37, 0.31])        # patches of the grey winter coat still on (April)
BELLY = np.array([0.76, 0.68, 0.57])
RUMP = np.array([0.94, 0.91, 0.85])
FACE = np.array([0.43, 0.345, 0.275])
BROW = np.array([0.33, 0.25, 0.19])
LEG = np.array([0.46, 0.35, 0.26])
DARK = np.array([0.075, 0.062, 0.055])
WHITE = np.array([0.92, 0.9, 0.86])
TUFT = np.array([0.24, 0.18, 0.13])


def head_coords(p):
    q = p - HEAD_J
    return q[:, 0], q @ HU, q @ HF


def coat_colour(p, nrm):
    """Colour (sRGB), alpha and hair flow for each point of the body."""
    n = len(p)
    x, y, z = p[:, 0], p[:, 1], p[:, 2]
    ax = np.abs(x)
    col = np.tile(COAT, (n, 1))
    # spring moult: blotches of the grey winter coat over the neck, shoulders and back
    moult = fbm(p * np.array([9.0, 11.0, 7.0]) + 3.0)
    on_body = ss(0.42, 0.55, y)
    col = mix(col, GREY, ss(0.52, 0.66, moult) * on_body * 0.5 * ss(0.3, -0.1, z))
    # fine mottling everywhere
    col = col * (0.93 + 0.14 * fbm(p * 38.0))[:, None]
    # the darker line along the back
    col = mix(col, col * 0.72, ss(0.7, 0.79, y) * ss(0.05, 0.0, ax) * ss(-0.45, -0.3, -z))
    # belly and the insides of the legs: buff
    down = ss(-0.25, -0.75, nrm[:, 1])
    col = mix(col, BELLY, ss(0.56, 0.47, y) * ss(-0.3, -0.18, z) * ss(0.42, 0.28, z) * down)
    # and up the inner thighs and the backs of the forearms, where the legs face each other
    inner = ss(0.35, 0.85, -np.sign(x) * nrm[:, 0])
    col = mix(col, BELLY * 0.92, inner * ss(0.5, 0.44, y) * ss(0.3, 0.38, y) * 0.5)
    # legs: greyer brown below the elbow and the stifle
    col = mix(col, LEG, ss(0.44, 0.36, y))
    # the scent tufts on the outside of the hind cannons
    tuft = np.exp(-(((ax - 0.1) / 0.012) ** 2 + ((y - 0.205) / 0.028) ** 2 + ((z - 0.44) / 0.02) ** 2))
    col = mix(col, TUFT, np.clip(tuft * 1.3, 0, 1))
    # the pale rump patch round the tail, wider at the bottom like a kidney
    rx = 0.06 + 0.025 * ss(0.72, 0.55, y)
    rump = ss(0.43, 0.5, z) * ss(rx + 0.012, rx - 0.012, ax) * ss(0.5, 0.56, y) * ss(0.79, 0.73, y)
    col = mix(col, RUMP, rump)
    # neck: a pale patch high on the throat and a faint one lower down
    hx, hv, hu = head_coords(p)
    neck = ss(-0.34, -0.4, z) * ss(0.6, 0.66, y)
    throat_hi = np.exp(-((hx / 0.04) ** 2 + ((hv + 0.075) / 0.03) ** 2 + ((hu + 0.01) / 0.05) ** 2))
    col = mix(col, BELLY * 1.05, np.clip(throat_hi * 1.2, 0, 1) * 0.85)
    col = mix(col, BELLY, ss(0.03, 0.0, ax) * ss(-0.43, -0.5, z) * ss(0.7, 0.62, y) * neck * 0.55)

    # the head (every marking below is kept to the head: the legs are in the same frame too)
    in_head = ss(-0.035, 0.0, hu) * ss(0.12, 0.08, np.linalg.norm(p - hp(0, 0, 0.08), axis=1))
    face = mix(FACE[None, :] * (0.94 + 0.12 * fbm(p * 55.0))[:, None], BROW, ss(0.02, 0.05, hv) * ss(0.13, 0.05, hu))
    col = mix(col, face, in_head)
    # the darker bridge of the nose
    col = mix(col, BROW * 1.1, ss(-0.012, 0.004, hv) * ss(0.075, 0.1, hu) * ss(0.172, 0.16, hu) * ss(0.026, 0.012, np.abs(hx)) * 0.6 * in_head)
    alpha = np.ones(n)
    # a thin dark rim round each eye
    ed = np.sqrt(((np.abs(hx) - EYE[0] - 0.009) / 0.016) ** 2 + ((hv - EYE[1]) / 0.0135) ** 2 + ((hu - EYE[2]) / 0.02) ** 2)
    col = mix(col, DARK * 1.6, ss(1.05, 0.88, ed) * in_head)
    # the black nose and the black band down to the lip; white spots on the upper lip behind
    # it; a white chin
    # (only where the muzzle faces forward: a pad on the front, not a ball)
    nose = ss(0.162, 0.169, hu) * ss(0.2, 0.5, nrm @ HF) * ss(-0.036, -0.03, hv) * ss(0.021, 0.016, np.abs(hx)) * in_head
    col = mix(col, DARK, nose)
    alpha = np.where(nose > 0.5, 0.0, alpha)
    # (a strip under the nostrils, round the upper lip: the muzzle above it stays brown)
    band = ss(0.146, 0.156, hu) * ss(-0.043, -0.037, hv) * ss(-0.024, -0.031, hv) * in_head
    col = mix(col, DARK * 1.4, band * (1 - nose))
    lip = np.exp(-(((np.abs(hx) - 0.016) / 0.006) ** 2 + ((hv + 0.022) / 0.006) ** 2 + ((hu - 0.145) / 0.008) ** 2))
    col = mix(col, WHITE * 0.94, np.clip(lip * 1.4, 0, 1) * 0.8 * in_head)
    chin = ss(-0.036, -0.044, hv) * ss(0.1, 0.125, hu) * in_head
    col = mix(col, WHITE, chin)
    # hair flow: back along the body, down the legs
    flow = ss(0.46, 0.4, y)
    return col, alpha, flow


# --- mesh helpers -------------------------------------------------------------------------------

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


def set_attrs(ob, col_srgb, alpha, flow):
    """Linear vertex colours, rest-position UVs and the hair-flow flag (per vertex)."""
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
    for name, uv in (("UVMap", np.stack([pg[:, 0], 1.0 - pg[:, 1]], 1)), ("UV2", np.stack([pg[:, 2], 1.0 - np.asarray(flow, float)], 1))):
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


# --- the body -----------------------------------------------------------------------------------

DEC_RATIO = float(args[2]) if len(args) > 2 else 0.23
DEC_FACTOR = float(args[3]) if len(args) > 3 else 0.2


def build_body():
    v = D["verts"].astype(np.float64)
    fc = D["faces"].astype(np.int64)
    # wind the triangles so the normals face out (a positive signed volume)
    a, b, c = v[fc[:, 0]], v[fc[:, 1]], v[fc[:, 2]]
    if np.sum(np.einsum("ij,ij->i", a, np.cross(b, c))) < 0:
        fc = fc[:, ::-1]
    ob = make_obj("deer_body", v, fc)
    print("body mesh fixed:", ob.data.validate(verbose=False))
    bpy.context.view_layer.objects.active = ob
    for o in bpy.context.selected_objects:
        o.select_set(False)
    ob.select_set(True)
    # thin the mesh out: everywhere first, then the body much more than the head
    m = ob.modifiers.new("dec0", "DECIMATE")
    m.ratio = 0.33
    m.use_symmetry = True
    m.symmetry_axis = "X"
    bpy.ops.object.modifier_apply(modifier="dec0")
    hv = ob.vertex_groups.new(name="keep")
    pg = from_bl(np.array([x.co for x in ob.data.vertices]))
    near = np.linalg.norm(pg - hp(0, 0, 0.08), axis=1) < 0.14
    hv.add([int(i) for i in np.nonzero(~near)[0]], 1.0, "REPLACE")
    m = ob.modifiers.new("dec", "DECIMATE")
    m.ratio = DEC_RATIO
    m.vertex_group = "keep"
    m.vertex_group_factor = DEC_FACTOR
    m.use_symmetry = True
    m.symmetry_axis = "X"
    bpy.ops.object.modifier_apply(modifier="dec")
    if ob.vertex_groups.get("keep"):
        ob.vertex_groups.remove(ob.vertex_groups["keep"])
    me = ob.data
    pg = from_bl(np.array([x.co for x in me.vertices]))
    print("body tris", sum(len(p.vertices) - 2 for p in me.polygons), "verts", len(me.vertices),
          "head verts", int(np.sum(np.linalg.norm(pg - hp(0, 0, 0.08), axis=1) < 0.14)))
    nrm = from_bl(np.array([x.normal for x in me.vertices]))
    col, alpha, flow = coat_colour(pg, nrm)
    set_attrs(ob, col, alpha, flow)
    me.polygons.foreach_set("use_smooth", np.ones(len(me.polygons), bool))
    return ob


# --- ears ---------------------------------------------------------------------------------------

EAR_LEN = 0.118
EAR_W = 0.032


def ear_basis(sx):
    axis = np.array([sx * 0.7, 0.72, 0.24])
    axis /= np.linalg.norm(axis)
    opening = np.array([sx * 0.5, 0.08, -0.86])
    opening -= axis * (opening @ axis)
    opening /= np.linalg.norm(opening)
    zz = -opening
    xx = np.cross(axis, zz)
    return np.stack([xx, axis, zz], axis=1), axis


def ear_base(sx):
    return hp(sx * 0.03, 0.04, 0.0)


def build_ear(sx):
    nu, nv = 16, 13
    R, axis = ear_basis(sx)
    base = ear_base(sx) - axis * 0.008
    pts = []
    cols = []
    flows = []
    for side in (0, 1):                 # 0: the hollow (inside), 1: the back
        for i in range(nu):
            u = i / (nu - 1)
            w = EAR_W * math.sin(math.pi * min(1.0, u * 0.86 + 0.1)) ** 0.62
            w *= 1.0 - 0.25 * u ** 5
            for j in range(nv):
                vv = j / (nv - 1) * 2.0 - 1.0
                cup = (1.0 - vv * vv) * w * 0.62 * (0.35 + 0.65 * math.sin(math.pi * min(1.0, u * 1.15)))
                th = (0.0032 + 0.0025 * (1.0 - u)) * (1.0 - 0.5 * vv * vv)
                lp = np.array([vv * w, u * EAR_LEN, cup + (th if side else 0.0)])
                pts.append(base + R @ lp)
                rim = ss(0.72, 0.96, abs(vv)) * ss(0.4, 0.75, u) + ss(0.86, 0.98, u)
                if side == 0:
                    # a dusky hollow, pinker low down, with pale hair along the edges
                    c = np.array([0.42, 0.36, 0.32])
                    c = mix(c[None], np.array([[0.52, 0.4, 0.37]]), ss(0.45, 0.1, u) * ss(0.6, 0.1, abs(vv)) * 0.6)[0]
                    c = mix(c[None], np.array([[0.74, 0.7, 0.64]]), ss(0.62, 0.92, abs(vv)) * ss(0.05, 0.25, u) * 0.8)[0]
                    c = mix(c[None], DARK[None], min(1.0, rim) * 0.85)[0]
                else:
                    c = np.array([0.47, 0.37, 0.285]) * (0.95 + 0.1 * math.sin(u * 23 + vv * 5))
                    c = mix(c[None], DARK[None], min(1.0, rim))[0]
                cols.append(c)
                flows.append(2.0)
    pts = np.array(pts)
    n = nu * nv
    faces = grid_faces(nu, nv, 0, flip=False) + grid_faces(nu, nv, n, flip=True)
    # close the edges: the two long sides and the tip
    for i in range(nu - 1):
        for j in (0, nv - 1):
            a, b = i * nv + j, (i + 1) * nv + j
            faces.append((a, b, b + n, a + n) if j == 0 else (a, a + n, b + n, b))
    for j in range(nv - 1):
        a, b = (nu - 1) * nv + j, (nu - 1) * nv + j + 1
        faces.append((a, b, b + n, a + n))
    ob = make_obj("ear", pts, faces)
    set_attrs(ob, np.array(cols), np.ones(len(pts)), np.array(flows))
    vg = ob.vertex_groups.new(name="ear." + ("R" if sx > 0 else "L"))
    vg.add(list(range(len(pts))), 1.0, "REPLACE")
    clean(ob)
    return ob


# --- hooves -------------------------------------------------------------------------------------

def build_hoof(cx, cz, bone):
    """Two pointed black toes side by side, the sole flat on the ground."""
    pts = []
    faces = []
    nlat, nlon = 10, 16
    for dx in (-0.0088, 0.0088):
        off = len(pts)
        a, b, c = 0.0084, 0.021, 0.0255
        for i in range(nlat + 1):
            ph = math.pi * i / nlat
            for j in range(nlon):
                th = 2 * math.pi * j / nlon
                x = math.sin(ph) * math.cos(th) * a
                y = math.cos(ph) * b
                z = math.sin(ph) * math.sin(th) * c
                fwd = max(0.0, -z / c)
                x *= 1.0 - 0.55 * fwd ** 1.6
                # the inner face of each toe is flat against the other one
                if x * dx < 0:
                    x *= 0.55
                y = max(y, -b * 0.15)
                y *= 1.0 - 0.45 * fwd
                y += b * 0.15
                pts.append([cx + dx + x, y, cz + z - 0.004 * fwd])
        for i in range(nlat):
            for j in range(nlon):
                p0 = off + i * nlon + j
                p1 = off + i * nlon + (j + 1) % nlon
                p2 = off + (i + 1) * nlon + (j + 1) % nlon
                p3 = off + (i + 1) * nlon + j
                faces.append((p0, p1, p2, p3))
    pts = np.array(pts)
    ob = make_obj("hoof", pts, faces)
    col = np.tile(np.array([0.085, 0.072, 0.064]), (len(pts), 1))
    col *= (0.85 + 0.3 * ss(0.0, 0.03, pts[:, 1]))[:, None]
    set_attrs(ob, col, np.full(len(pts), 0.45), np.ones(len(pts)))
    vg = ob.vertex_groups.new(name=bone)
    vg.add(list(range(len(pts))), 1.0, "REPLACE")
    clean(ob)
    return ob


# --- eyes ---------------------------------------------------------------------------------------

EYE_R = 0.015


def build_eyes():
    pts = []
    faces = []
    nlat, nlon = 12, 20
    for sx in (-1.0, 1.0):
        c = hp(sx * EYE[0], EYE[1], EYE[2])
        off = len(pts)
        for i in range(nlat + 1):
            ph = math.pi * i / nlat
            for j in range(nlon):
                th = 2 * math.pi * j / nlon
                d = np.array([math.sin(ph) * math.cos(th) * 0.86, math.cos(ph) * 0.92, math.sin(ph) * math.sin(th)])
                pts.append(c + d * EYE_R)
        for i in range(nlat):
            for j in range(nlon):
                p0 = off + i * nlon + j
                p1 = off + i * nlon + (j + 1) % nlon
                p2 = off + (i + 1) * nlon + (j + 1) % nlon
                p3 = off + (i + 1) * nlon + j
                faces.append((p0, p1, p2, p3))
    ob = make_obj("deer_eyes", np.array(pts), faces)
    vg = ob.vertex_groups.new(name="head")
    vg.add(list(range(len(pts))), 1.0, "REPLACE")
    clean(ob)
    return ob


# --- antlers ------------------------------------------------------------------------------------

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


def tube(P, R, seg, pts, faces, cols, colf, rough=0.0):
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


def build_antlers():
    pts, faces, cols = [], [], []
    base_c = np.array([0.2, 0.14, 0.095])
    mid_c = np.array([0.34, 0.26, 0.18])
    tip_c = np.array([0.86, 0.81, 0.69])
    for sx in (-1.0, 1.0):
        b0 = hp(sx * 0.021, 0.048, 0.034)
        upv = np.array([0.0, 1.0, 0.12])
        upv /= np.linalg.norm(upv)
        fwd = np.array([0.0, -0.12, -1.0])
        fwd -= upv * (fwd @ upv)
        fwd /= np.linalg.norm(fwd)

        def at(s, h, f):
            return b0 + X * (sx * s) + upv * h + fwd * f

        def grad(h_end):
            def cf(t):
                c = mix(base_c[None], mid_c[None], ss(0.0, 0.6, t))[0]
                return mix(c[None], tip_c[None], ss(0.72, 1.0, t))[0]
            return cf

        beam = [at(0, 0, 0), at(0.008, 0.06, -0.004), at(0.014, 0.12, -0.01), at(0.012, 0.17, -0.006), at(0.006, 0.205, 0.006), at(0.002, 0.224, 0.014)]
        tube(beam, [0.0125, 0.0102, 0.0084, 0.0062, 0.004, 0.0018], 10, pts, faces, cols, grad(1), rough=0.18)
        front = [at(0.013, 0.106, -0.009), at(0.017, 0.126, 0.022), at(0.015, 0.142, 0.046)]
        tube(front, [0.0058, 0.004, 0.0016], 8, pts, faces, cols, lambda t: mix(mid_c[None], tip_c[None], ss(0.35, 1.0, t))[0], rough=0.12)
        rear = [at(0.012, 0.163, -0.006), at(0.015, 0.178, -0.03), at(0.013, 0.188, -0.047)]
        tube(rear, [0.0052, 0.0036, 0.0015], 8, pts, faces, cols, lambda t: mix(mid_c[None], tip_c[None], ss(0.35, 1.0, t))[0], rough=0.12)
        # the coronet: a ring of knobs round the base; pearling up the lower beam
        for k in range(11):
            a = 2 * math.pi * k / 11
            c = at(0.0, 0.008, 0.0) + (X * math.cos(a) + fwd * math.sin(a)) * 0.0125
            knob(c, 0.0032 + 0.0008 * rng.random(), pts, faces, cols, base_c * 0.8)
        for k in range(22):
            h = rng.uniform(0.02, 0.11)
            a = rng.uniform(0, 2 * math.pi)
            s = 0.008 * h / 0.06
            r = 0.0125 - (0.0125 - 0.0084) * h / 0.12
            c = at(s, h, -0.004 * h / 0.06) + (X * math.cos(a) + fwd * math.sin(a)) * r * 0.92
            knob(c, rng.uniform(0.0018, 0.003), pts, faces, cols, base_c * 0.85)
    pts = np.array(pts)
    ob = make_obj("deer_antlers", pts, faces)
    set_attrs(ob, np.array(cols), np.ones(len(pts)), np.zeros(len(pts)))
    vg = ob.vertex_groups.new(name="head")
    vg.add(list(range(len(pts))), 1.0, "REPLACE")
    clean(ob)
    return ob


# --- the rig ------------------------------------------------------------------------------------

FX, HX = 0.078, 0.088


def bones():
    b = [
        ("body", [0, 0.64, 0.3], [0, 0.64, -0.2], None),
        ("neck1", [0, 0.63, -0.37], [0, 0.78, -0.495], "body"),
        ("neck2", [0, 0.78, -0.495], list(HEAD_J), "neck1"),
        ("head", list(HEAD_J), list(hp(0, -0.012, 0.19)), "neck2"),
        ("tail", [0, 0.732, 0.52], [0, 0.69, 0.565], "body"),
    ]
    for sx, s in ((1.0, "R"), (-1.0, "L")):
        _, axis = ear_basis(sx)
        b.append(("ear." + s, list(ear_base(sx)), list(ear_base(sx) + axis * EAR_LEN), "head"))
        b.append(("fl_up." + s, [sx * FX, 0.54, -0.27], [sx * FX, 0.272, -0.259], "body"))
        b.append(("fl_lo." + s, [sx * FX, 0.272, -0.259], [sx * FX, 0.012, -0.28], "fl_up." + s))
        b.append(("hl_up." + s, [sx * HX, 0.6, 0.37], [sx * HX, 0.33, 0.455], "body"))
        b.append(("hl_lo." + s, [sx * HX, 0.33, 0.455], [sx * HX, 0.012, 0.4], "hl_up." + s))
    return b


def build_rig():
    arm = bpy.data.armatures.new("deer_rig")
    ob = bpy.data.objects.new("deer_rig", arm)
    bpy.context.scene.collection.objects.link(ob)
    bpy.context.view_layer.objects.active = ob
    bpy.ops.object.mode_set(mode="EDIT")
    made = {}
    for name, h, t, parent in bones():
        eb = arm.edit_bones.new(name)
        eb.head = tuple(to_bl(np.array(h, float)))
        eb.tail = tuple(to_bl(np.array(t, float)))
        if parent:
            eb.parent = made[parent]
        made[name] = eb
    bpy.ops.object.mode_set(mode="OBJECT")
    return ob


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


def bake_ao(body, hide):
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
    k = 0.3 + 0.7 * np.clip(a, 0, 1) ** 1.15
    c[:, :3] *= k[:, None]
    col.data.foreach_set("color", c.ravel())
    me.color_attributes.remove(ao)
    me.color_attributes.active_color = me.color_attributes["Col"]
    me.color_attributes.render_color_index = me.color_attributes.active_color_index
    me.materials.clear()
    print("ao: mean %.2f min %.2f" % (float(a.mean()), float(a.min())))


def heat_weights(body, rig):
    """Skin weights by bone heat. Blender's solver gives up on a model this small, so it runs on a
    copy ten times the size, and the weights come back by vertex index."""
    bb = body.copy()
    bb.data = body.data.copy()
    br = rig.copy()
    br.data = rig.data.copy()
    for o in (bb, br):
        bpy.context.scene.collection.objects.link(o)
        o.scale = (10.0, 10.0, 10.0)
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


def fill_weights(body):
    """Heat weighting gives up on some points (it says so in the log): those would stay put while
    the bones move. Each one follows the nearest bone instead."""
    me = body.data
    n = len(me.vertices)
    co = np.zeros(n * 3)
    me.vertices.foreach_get("co", co)
    p = from_bl(co.reshape(-1, 3))
    segs = [(name, np.array(h, float), np.array(t, float)) for name, h, t, _ in bones() if not name.startswith("ear")]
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


def stiffen_head(body):
    """The skull does not bend: from just behind the ears every point follows the head bone
    alone, as the eyes, the antlers and the bucket do; the neck blends into it."""
    me = body.data
    n = len(me.vertices)
    co = np.zeros(n * 3)
    me.vertices.foreach_get("co", co)
    p = from_bl(co.reshape(-1, 3))
    _, _, hu = head_coords(p)
    near = ss(0.17, 0.13, np.linalg.norm(p - hp(0, 0, 0.06), axis=1))
    t = ss(-0.08, -0.008, hu) * near
    head = body.vertex_groups["head"]
    hi = head.index
    moved = 0
    for v in me.vertices:
        k = float(t[v.index])
        if k <= 0.0:
            continue
        total = 0.0
        hw = 0.0
        for g in v.groups:
            total += g.weight
            if g.group == hi:
                hw = g.weight
            else:
                g.weight *= 1.0 - k
        head.add([v.index], hw * (1.0 - k) + k * max(total, 1.0), "REPLACE")
        moved += 1
    print("head made rigid over", moved, "verts")


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    body = build_body()
    rig = build_rig()
    # the skin follows the bones by heat (bone distance through the body)
    heat_weights(body, rig)
    fill_weights(body)
    stiffen_head(body)
    # soften the seams between bones, so the neck folds instead of creasing
    smooth_weights(body, 0.5, 4)
    stiffen_head(body)
    parts = [build_ear(1.0), build_ear(-1.0)]
    for sx, s in ((1.0, "R"), (-1.0, "L")):
        parts.append(build_hoof(sx * FX, -0.288, "fl_lo." + s))
        parts.append(build_hoof(sx * (HX + 0.0), 0.392, "hl_lo." + s))
    select_only(body, *parts, active=body)
    bpy.ops.object.join()
    print("joined mesh fixed:", body.data.validate(verbose=True))
    eyes = build_eyes()
    antlers = build_antlers()
    bake_ao(body, [antlers])
    for o in (eyes, antlers):
        bind(o, rig)
    select_only(rig, body, eyes, antlers, active=rig)
    bpy.ops.export_scene.gltf(filepath=OUT, export_format="GLB", use_selection=True, export_colors=True,
                              export_normals=True, export_texcoords=True, export_materials="PLACEHOLDER",
                              export_animations=False, export_skins=True, export_yup=True, export_apply=False,
                              export_def_bones=False)
    print("exported", OUT, "body verts", len(body.data.vertices))


main()
