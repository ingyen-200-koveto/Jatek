# The caves under the cellar: takes the rock and the dripstones from barlang_shape.py, thins the rock out,
# paints both (the beds, rust that ran down with the water, clay along the floor, cream-coloured dripstone;
# what is shut in is darker) and writes them out as one GLB.
#
#   blender -b --factory-startup --python tools/blender/barlang.py -- BARLANG.npz TAVAS.npz assets/props/barlang.glb
#
# Meshes: barlang_szikla, barlang_cseppko (the first cave), tavas_szikla, tavas_cseppko (the one with the lake). Colour alpha = how wet and smooth it is (shaders/barlang.gdshader).

import os
import sys

import bpy
import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import allat_kit as kit  # noqa: E402
from allat_kit import fbm, mix, ss, vnoise  # noqa: E402

args = sys.argv[sys.argv.index("--") + 1:]
D = None


def take(path):
    """The next cave."""
    global D, LO, VOX, FIELD
    D = {k: v for k, v in np.load(path).items()}
    LO, VOX, FIELD = D["lo"], float(D["vox"]), D["d"].astype(np.float32)


def plan(k, x, z):
    """On the plan: how far it is from the hall (cd, below zero inside), or the level of the floor (level)."""
    x0, z0, st = D["at"]
    g = D[k]
    u = np.clip((x - x0) / st, 0, g.shape[0] - 1.001)
    v = np.clip((z - z0) / st, 0, g.shape[1] - 1.001)
    i, j = u.astype(int), v.astype(int)
    fu, fv = u - i, v - j
    return (g[i, j] * (1 - fu) + g[i + 1, j] * fu) * (1 - fv) + (g[i, j + 1] * (1 - fu) + g[i + 1, j + 1] * fu) * fv

ROCK = np.array([0.505, 0.465, 0.405])
OCHRE = np.array([0.560, 0.455, 0.315])
GREY = np.array([0.400, 0.385, 0.365])
RUST = np.array([0.400, 0.245, 0.145])
CLAY = np.array([0.285, 0.205, 0.140])
MANGAN = np.array([0.185, 0.165, 0.155])
CREAM = np.array([0.760, 0.655, 0.490])
HONEY = np.array([0.610, 0.440, 0.265])


def field(P):
    q = np.clip((P - LO) / VOX, 0, np.array(FIELD.shape) - 1.001)
    i = q.astype(int)
    f = q - i
    r = 0.0
    for a in (0, 1):
        for b in (0, 1):
            for c in (0, 1):
                w = (f[:, 0] if a else 1 - f[:, 0]) * (f[:, 1] if b else 1 - f[:, 1]) * (f[:, 2] if c else 1 - f[:, 2])
                r = r + w * FIELD[i[:, 0] + a, i[:, 1] + b, i[:, 2] + c]
    return r


def open_air(p, n):
    k = np.ones(len(p))
    for h, w in ((0.12, 0.34), (0.30, 0.30), (0.75, 0.30)):
        k -= w * np.clip(1.0 - field(p + n * h) / h, 0, 1)
    return np.clip(k, 0.05, 1.0)


def finish(ob, col, wet):
    me = ob.data
    rgba = np.concatenate([kit.srgb(np.clip(col, 0, 1)), wet[:, None]], 1)
    ca = me.color_attributes.new("Col", "FLOAT_COLOR", "POINT")
    ca.data.foreach_set("color", rgba.astype(np.float32).ravel())
    me.color_attributes.active_color = ca
    me.color_attributes.render_color_index = me.color_attributes.active_color_index
    me.polygons.foreach_set("use_smooth", np.ones(len(me.polygons), bool))
    me.validate()


def rock():
    ob = kit.make_obj(str(D["name"]) + "_szikla", D["v"].astype(float), D["f"])
    bpy.context.view_layer.objects.active = ob
    ob.select_set(True)
    for ratio in (0.30, 0.30):
        m = ob.modifiers.new("dec", "DECIMATE")
        m.ratio = ratio
        bpy.ops.object.modifier_apply(modifier="dec")
    p, n = kit.points(ob)
    x, y, z = p.T
    h = y - plan("level", x, z)                  # over the floor
    ao = open_air(p, n)
    lim = np.array([1.0, 1.0, 1.0])
    # the beds, some greyer, some yellower
    t = (y + 0.055 * x + 0.03 * z) / 0.43 + 0.35 * fbm(p * 0.6)
    i = np.floor(t).astype(int) % 23
    tint = np.random.default_rng(4).uniform(0, 1, (23, 2))
    f = t - np.floor(t)
    k = ss(0.82, 1.0, f)
    b = tint[i] * (1 - k)[:, None] + tint[(i + 1) % 23] * k[:, None]
    col = mix(np.tile(ROCK, (len(p), 1)), GREY, ss(0.55, 0.95, b[:, 0]) * 0.8)
    col = mix(col, OCHRE, ss(0.55, 0.95, b[:, 1]) * 0.7)
    col = col * (0.86 + 0.28 * fbm(p * 2.3))[:, None]
    # rust and black that came down with the water, in long streaks
    q = np.stack([x * 2.6, y * 0.35, z * 2.6], 1)
    side = 1.0 - np.abs(n[:, 1])
    col = mix(col, RUST, ss(0.60, 0.78, fbm(q + 11.0)) * side * 0.55)
    col = mix(col, MANGAN, ss(0.62, 0.80, fbm(q * 1.4 + 31.0)) * side * 0.45)
    col = mix(col, MANGAN, ss(0.60, 0.80, fbm(p * 1.1 + 5.0)) * ss(0.2, 0.8, -n[:, 1]) * 0.5)
    # the smooth curtains
    flow = np.zeros(len(p))
    for cx, cz, r in D["flow"]:
        flow = np.maximum(flow, ss(r, r * 0.5, np.hypot(x - cx, z - cz)))
    flow = flow * ss(0.0, 0.6, side) + 0.6 * flow * (1 - ss(0.0, 0.6, side)) * (n[:, 1] > 0)
    for sx, sz, _, r, _ in D["standing"]:
        flow = np.maximum(flow, ss(r * 2.3, r * 1.3, np.hypot(x - sx, z - sz)) * (np.abs(h - 1.0) > 0.7))
    silk = mix(np.tile(CREAM, (len(p), 1)), HONEY, ss(0.42, 0.72, fbm(np.stack([x * 4.0, y * 0.7, z * 4.0], 1))))
    col = mix(col, silk, flow * 0.88)
    # clay along the foot of the walls
    foot = ss(0.34, 0.02, h + 0.22 * fbm(p * 3.0)) * (1.0 - 0.8 * flow)
    col = mix(col, CLAY, foot * 0.85)
    # where the tunnel was hewn the rock is fresh: paler, and sooty from their lamps overhead
    way = ss(0.15, 1.1, plan("cd", x, z))
    col = mix(col, col * 1.12, way)
    col = mix(col, MANGAN * 0.8, way * ss(1.35, 1.75, h + 0.3 * fbm(p * 1.7)) * 0.55)
    wet = np.clip(0.10 + 0.55 * ss(0.52, 0.75, fbm(q * 0.8 + 3.0)) * side + 0.85 * flow + 0.25 * foot, 0, 1)
    finish(ob, col * lim * (0.18 + 0.82 * ao)[:, None], wet)
    print("rock", len(ob.data.polygons), "triangles")
    return ob


def dripstone():
    ob = kit.make_obj(str(D["name"]) + "_cseppko", D["dv"].astype(float), D["df"])
    p, n = kit.points(ob)
    ring, t = D["dt"].T
    k = 0.5 + 0.5 * ring
    col = mix(np.tile(HONEY, (len(p), 1)), CREAM, np.clip(0.35 + 0.55 * k + 0.25 * t, 0, 1))
    col = col * (0.88 + 0.24 * vnoise(p * 9.0))[:, None]
    col = mix(col, CLAY, ss(0.05, -0.05, p[:, 1] - plan("level", p[:, 0], p[:, 2])) * 0.5)
    finish(ob, col * (0.25 + 0.75 * D["dao"])[:, None], np.clip(0.55 + 0.4 * t, 0, 1))
    print("dripstone", len(ob.data.polygons), "triangles")
    return ob


bpy.ops.wm.read_factory_settings(use_empty=True)
parts = []
for path in args[:-1]:
    take(path)
    parts += [rock(), dripstone()]
kit.export(args[-1], *parts)
print("exported", args[-1])
