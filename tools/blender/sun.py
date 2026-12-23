# The hedgehog in Blender: the skin from sun_shape.py thinned out, painted and hung on bones, with its
# eyes, the wet nose, claws and whiskers.
#
#   python3 tools/blender/sun_shape.py /tmp/sun_shape.npz
#   blender -b --factory-startup --python tools/blender/sun.py -- /tmp/sun_shape.npz assets/animals/sun.glb
#   godot --headless --path . -s tools/sun_tuskek.gd -- /tmp/sun_shape.bin        (the spines)
#
# Bones: body, head, ear.L/R, and for each leg fl_up/fl_lo/fl_ft (in front), hl_up/hl_lo/hl_ft (behind).
# Meshes: sun_bor (skin and fur), sun_szem (the eyes: colour = where on the eyeball, see szem.gdshader),
# sun_orr (the nose), sun_karom (claws and whiskers).

import math
import os
import sys

import bpy
import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import allat_kit as kit  # noqa: E402
from allat_kit import fbm, mix, select_only  # noqa: E402
from sun_def import (EAR, EYE_R, FEET, NECK, NOSE, above_edge, ear_basis, in_ear, lie, spiny, ss, toe, unit)  # noqa: E402

args = sys.argv[sys.argv.index("--") + 1:]
SRC, OUT = args[0], args[1]
D = np.load(SRC)
EYE = np.array(D["eye"], float)

# --- the paint (picked by eye, sRGB) ------------------------------------------------------------------
FUR = np.array([0.56, 0.43, 0.30])
PALE = np.array([0.74, 0.62, 0.46])
MASK = np.array([0.27, 0.18, 0.12])
SKIRT = np.array([0.46, 0.34, 0.235])
BELLY = np.array([0.66, 0.55, 0.42])
SKIN = np.array([0.17, 0.125, 0.092])       # what shows between the spines
FOOT = np.array([0.37, 0.285, 0.225])
BARE = np.array([0.50, 0.385, 0.325])
DARK = np.array([0.055, 0.043, 0.040])


def paint(p, n):
    """Colour, alpha (0 = bare and wet) and the length of the hair (0..1) for points of the skin."""
    x, y, z = p[:, 0], p[:, 1], p[:, 2]
    ax = np.abs(x)
    m = len(p)
    soft = fbm(p * 60.0)
    col = np.tile(FUR, (m, 1)) * (0.88 + 0.24 * soft)[:, None]
    e = above_edge(p)
    head = ss(-0.092, -0.116, z)
    # how far along the head: 0 at the neck, 1 at the tip of the snout
    u = np.clip((-z - 0.112) / 0.092, 0, 1)
    # the flanks darken towards the spines, the belly is paler
    col = mix(col, SKIRT * (0.9 + 0.2 * soft)[:, None], ss(-0.030, -0.002, e) * (1 - head))
    col = mix(col, BELLY * (0.92 + 0.16 * soft)[:, None], ss(0.058, 0.040, y) * ss(-0.35, -0.75, n[:, 1]) * (1 - head))
    # the face: pale cheeks, throat and forehead...
    face = np.tile(PALE, (m, 1)) * (0.90 + 0.20 * soft)[:, None]
    col = mix(col, face, head * 0.92)
    # ...and a dark brown mask round each eye, drawn out along the side of the snout to the nose
    ez, ey = EYE[2], EYE[1]
    t = np.clip((ez + 0.004 - z) / 0.050, 0, 1)
    line = ey - 0.0005 - 0.0165 * t
    wide = 0.0128 * (1 - 0.30 * t) * ss(0.026, -0.006, z - ez)
    mask = ss(1.15, 0.45, np.abs(y - line) / np.maximum(wide, 1e-5)) * ss(0.003, 0.010, ax)
    mask = np.maximum(mask, ss(0.55, 0.92, u) * 0.85)
    ring = np.sqrt(((y - ey) / 0.0125) ** 2 + ((z - ez) / 0.0145) ** 2 + ((ax - EYE[0]) / 0.014) ** 2)
    mask = np.maximum(mask, ss(1.25, 0.75, ring))
    col = mix(col, MASK * (0.9 + 0.2 * soft)[:, None], np.clip(mask, 0, 1) * head)
    # the lower lip and chin stay pale
    col = mix(col, PALE * 0.98, ss(0.0660, 0.0630, y) * ss(0.35, 0.5, u) * 0.75)
    # the line of the mouth
    lip = np.interp(-z, [0.150, 0.190], [0.0650, 0.0631])
    col = mix(col, DARK * 1.4, ss(0.0011, 0.0004, np.abs(y - lip)) * ss(0.150, 0.158, -z) * ss(0.1935, 0.188, -z))
    # the legs: darker, the feet nearly bare
    leg = ss(0.050, 0.038, y) * ss(0.030, 0.040, ax)
    col = mix(col, FOOT * 1.15, leg * 0.8)
    foot = ss(0.0225, 0.0150, y) * ss(0.030, 0.036, ax)
    col = mix(col, FOOT * (0.9 + 0.2 * soft)[:, None], foot)
    toes = np.zeros(m)
    for f in FEET:
        for k in range(5):
            for sx in (-1.0, 1.0):
                a, b, _ = toe(f, k, sx)
                d = b - a
                s = np.clip((p - a) @ d / (d @ d), 0, 1.1)
                toes = np.maximum(toes, ss(0.0062, 0.0040, np.linalg.norm(p - (a + d * s[:, None]), axis=1)) * ss(0.05, 0.45, s))
    col = mix(col, BARE * 0.88, toes * 0.75)
    # the hair
    hair = np.full(m, 0.62)
    hair = hair + 0.36 * ss(-0.030, -0.006, e) * (1 - head)
    hair = hair * (1 - head) + head * (0.66 * ss(0.62, 0.05, u) + 0.07)
    hair = hair * (1 - ss(1.30, 0.92, ring) * 0.86 * head)
    hair = hair * (1 - leg * 0.62)
    hair = hair * (1 - foot * 0.80) * (1 - toes)
    # the skin under the spines
    s = spiny(p)
    col = mix(col, SKIN * (0.85 + 0.3 * soft)[:, None], s)
    hair = hair * (1 - s)
    # the ears: brown behind, a warm hollow, a pale edge
    ear, cup = in_ear(p)
    back = np.array([0.36, 0.265, 0.190])
    col = mix(col, back * (0.9 + 0.2 * soft)[:, None], ear)
    col = mix(col, np.array([0.40, 0.305, 0.260]), cup)
    rim = ear * (1 - cup) * ss(0.115, 0.123, y) * ss(-0.2, 0.3, np.abs(n[:, 1]))
    col = mix(col, PALE * 0.95, rim * 0.55)
    hair = hair * (1 - ear) - ear * 0.16 * (1 - cup * 0.6)
    # inside the lids: dark and wet; the bare tip of the snout
    d = np.stack([np.abs(x), y, z], 1) - EYE
    inside = ss(EYE_R * 1.17, EYE_R * 1.02, np.linalg.norm(d, axis=1))
    lids = ss(EYE_R * 1.36, EYE_R * 1.18, np.linalg.norm(d, axis=1))
    col = mix(col, DARK * 1.5, lids)
    hair = hair * (1 - lids)
    tip = ss(-0.1985, -0.2015, z)
    col = mix(col, DARK * 1.15, tip)
    hair = hair * (1 - tip)
    alpha = 1.0 - np.maximum(inside * 0.8, tip)
    return col, alpha, hair


# --- the parts ------------------------------------------------------------------------------------------

def globe(c, r, nlat, nlon, bump=None):
    """A ball of points round c, r(d) out along each direction d; its poles on the x axis."""
    pts = []
    for i in range(nlat + 1):
        ph = math.pi * i / nlat
        for j in range(nlon):
            th = 2 * math.pi * j / nlon
            d = np.array([math.cos(ph), math.sin(ph) * math.cos(th), math.sin(ph) * math.sin(th)])
            pts.append(d)
    d = np.array(pts)
    f = kit.grid_faces(nlat + 1, nlon, 0, wrap=True)
    return d, np.asarray(c) + d * (r(d) if callable(r) else np.full(len(d), r))[:, None], f


def eyes():
    P, F, C = [], [], []
    for sx in (-1.0, 1.0):
        c = EYE * [sx, 1, 1]
        gaze = unit((sx * 0.86, 0.10, -0.50))
        up = unit(np.array([0, 1.0, 0]) - gaze * gaze[1])
        side = np.cross(gaze, up)
        d, p, f = globe(c, EYE_R, 14, 22)
        o = sum(len(q) for q in P)
        P.append(p)
        F += [tuple(int(i) + o for i in q) for q in f]
        C.append(np.stack([d @ gaze, d @ up, d @ side], 1) * 0.5 + 0.5)
    ob = kit.make_obj("sun_szem", np.concatenate(P), F)
    raw_colour(ob, np.concatenate(C), np.ones(len(ob.data.vertices)))
    kit.follow(ob, "head")
    kit.clean(ob)
    return ob


def raw_colour(ob, rgb, a):
    me = ob.data
    ca = me.color_attributes.get("Col") or me.color_attributes.new("Col", "FLOAT_COLOR", "POINT")
    ca.data.foreach_set("color", np.concatenate([rgb, np.asarray(a)[:, None]], 1).astype(np.float32).ravel())
    me.color_attributes.active_color = ca
    me.color_attributes.render_color_index = me.color_attributes.active_color_index


def nose():
    """The wet nose: broad on top, a groove down the front, a nostril curling away on each side."""
    size = np.array([0.0080, 0.0067, 0.0062])

    def r(d):
        k = np.linalg.norm(d * size, axis=1)
        for sx in (-1.0, 1.0):
            h = unit((sx * 0.66, -0.10, -0.74))
            k = k * (1 - 0.34 * np.exp(-(np.arccos(np.clip(d @ h, -1, 1)) / 0.26) ** 2))
            w = unit((sx * 0.93, -0.30, -0.22))
            k = k * (1 - 0.16 * np.exp(-(np.arccos(np.clip(d @ w, -1, 1)) / 0.24) ** 2))
            wing = unit((sx * 0.80, 0.34, -0.50))
            k = k * (1 + 0.10 * np.exp(-(np.arccos(np.clip(d @ wing, -1, 1)) / 0.32) ** 2))
        k = k * (1 - 0.13 * np.exp(-(d[:, 0] / 0.10) ** 2) * ss(-0.1, -0.7, d[:, 2]) * ss(0.7, 0.2, d[:, 1]))
        return k

    d, p, f = globe(NOSE, r, 26, 34)
    ob = kit.make_obj("sun_orr", p, f)
    tone = 0.75 + 0.5 * fbm(p * 900.0)
    kit.set_attrs(ob, DARK[None, :] * tone[:, None], np.zeros(len(p)), np.zeros(len(p)))
    kit.follow(ob, "head")
    kit.clean(ob)
    return ob


def claws_and_whiskers():
    obs = []
    horn, tip = np.array([0.20, 0.145, 0.11]), np.array([0.56, 0.47, 0.36])
    for f in FEET:
        for sx, s in ((1.0, "R"), (-1.0, "L")):
            pts, faces, cols = [], [], []
            for k in range(5):
                _, b, d = toe(f, k, sx)
                ln = 0.0100 if f == "fl" else 0.0088
                a = b + np.array([0, 0.0011, 0]) + d * 0.0012
                kit.tube([a, a + d * ln * 0.55 + [0, 0.0008, 0], a + d * ln + [0, -0.0024, 0]], [0.00175, 0.00125, 0.00030], 7,
                         pts, faces, cols, lambda t: horn * (1 - t) + tip * t)
            ob = kit.make_obj("claw", np.array(pts), faces)
            kit.set_attrs(ob, np.array(cols), np.full(len(pts), 0.35), np.zeros(len(pts)))
            kit.follow(ob, f + "_ft." + s)
            kit.clean(ob)
            obs.append(ob)
    rng = np.random.default_rng(3)
    pts, faces, cols = [], [], []
    for sx in (-1.0, 1.0):
        for k in range(11):
            row, i = k % 3, k // 3
            a = np.array([sx * (0.0112 + 0.0018 * i), 0.0735 - 0.0030 * row, -0.1865 + 0.0062 * i])
            out = unit((sx * 1.0, 0.16 - 0.20 * row + rng.uniform(-0.08, 0.08), 0.10 + 0.22 * i + rng.uniform(-0.1, 0.1)))
            ln = rng.uniform(0.020, 0.034)
            kit.tube([a, a + out * ln * 0.5 + [0, 0.0004, 0], a + out * ln + [0, -0.0050, 0.0026]], [0.00036, 0.00026, 0.00008], 3,
                     pts, faces, cols, lambda t: np.array([0.12, 0.09, 0.075]) * (1 + t))
    ob = kit.make_obj("whiskers", np.array(pts), faces)
    kit.set_attrs(ob, np.array(cols), np.full(len(pts), 0.8), np.zeros(len(pts)))
    kit.follow(ob, "head")
    kit.clean(ob)
    obs.append(ob)
    select_only(*obs, active=obs[0])
    bpy.ops.object.join()
    obs[0].name = obs[0].data.name = "sun_karom"
    return obs[0]


# --- the bones --------------------------------------------------------------------------------------------

def bones():
    b = [("body", [0, 0.095, 0.080], [0, 0.095, -0.060], None),
         ("head", list(NECK), list(NOSE), "body")]
    for sx, s in ((1.0, "R"), (-1.0, "L")):
        e = np.array(EAR) * [sx, 1, 1]
        b.append(("ear." + s, list(e), list(e + ear_basis(sx)[:, 1] * 0.024), "head"))
        for f, hip, knee in (("fl", (0.0460, 0.0720, -0.0550), (0.0530, 0.0440, -0.0500)), ("hl", (0.0480, 0.0760, 0.0780), (0.0610, 0.0470, 0.0600))):
            x, y, z = FEET[f][:3]
            heel = (0.0485, 0.0175, -0.0715) if f == "fl" else (0.0560, 0.0170, 0.0920)
            m = np.array([sx, 1, 1])
            b.append((f + "_up." + s, list(m * hip), list(m * knee), "body"))
            b.append((f + "_lo." + s, list(m * knee), list(m * heel), f + "_up." + s))
            b.append((f + "_ft." + s, list(m * heel), list(m * [x, 0.004, z - 0.020]), f + "_lo." + s))
    return b


def rule_weights(ob):
    """The head from the neck forward turns as one; what is under the spines stays with the body."""
    me = ob.data
    p, _ = kit.points(ob)
    W = np.zeros((len(p), len(ob.vertex_groups)))
    for v in me.vertices:
        for g in v.groups:
            W[v.index, g.group] = g.weight
    gi = {g.name: g.index for g in ob.vertex_groups}
    ear, _ = in_ear(p)
    head = ss(-0.080, -0.112, p[:, 2])
    legs = [i for n, i in gi.items() if n[2] == "_"]
    # the legs only move themselves, not the flank over them
    keep = ss(0.074, 0.050, p[:, 1])
    for i in legs:
        W[:, i] *= keep
    for s, sx in (("L", -1.0), ("R", 1.0)):
        W[:, gi["ear." + s]] = np.where(p[:, 0] * sx > 0, ear, 0.0) * 1.0
    rest = [i for n, i in gi.items() if not n.startswith("ear.")]
    W[:, gi["head"]] = 0.0
    W[:, gi["body"]] = np.maximum(0.0, 1.0 - W[:, legs].sum(1))
    for i in rest:
        W[:, i] *= 1.0 - head
    W[:, gi["head"]] = head
    e = np.clip(ear, 0, 1)
    for i in rest:
        W[:, i] *= 1.0 - e
    W /= np.maximum(W.sum(1, keepdims=True), 1e-9)
    every = list(range(len(p)))
    for g in ob.vertex_groups:
        g.remove(every)
        for i in np.nonzero(W[:, g.index] > 0.002)[0]:
            g.add([int(i)], float(W[i, g.index]), "REPLACE")


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    v, f = D["verts"].astype(np.float64), D["faces"].astype(np.int64)
    skin = kit.make_obj("sun_bor", v, f)
    skin.data.validate()

    def coarse(p):
        """1: only the outline matters (it is under the spines), 0: every lid and toe does."""
        q = np.stack([np.abs(p[:, 0]), p[:, 1], p[:, 2]], 1)
        ear, _ = in_ear(p)
        k = 0.42 + 0.16 * ss(0.0, 0.010, above_edge(p)) + 0.22 * ss(0.004, 0.012, above_edge(p)) * ss(-0.13, -0.09, p[:, 2])
        k = np.where(p[:, 2] < -0.106, np.minimum(k, 0.20), k)
        k = np.where((np.linalg.norm(q - EYE, axis=1) < 0.013) | (ear > 0.05) | (p[:, 2] < -0.190), 0.04, k)
        return np.where((p[:, 1] < 0.016) & (q[:, 0] > 0.03), 0.06, k)
    kit.thin(skin, 0.24, coarse, 0.9, first=0.12)
    p, n = kit.points(skin)
    kit.set_attrs(skin, *paint(p, n))
    b = bones()
    rig = kit.build_rig("sun_csont", b)
    kit.heat_weights(skin, rig, 25.0)
    kit.fill_weights(skin, b)
    kit.smooth_weights(skin, 0.5, 5)
    rule_weights(skin)
    parts = [eyes(), nose(), claws_and_whiskers()]
    kit.bake_ao(skin, parts[:1], 0.42)
    for o in parts:
        kit.bind(o, rig)
    kit.export(OUT, rig, skin, *parts)
    kit.lay_hair(OUT, "sun_bor", lambda q, m: lie(q))


main()
