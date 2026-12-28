"""Csigaszedő: the village, modelled in Blender and exported to one GLB.

  blender -b --factory-startup --python tools/blender/falu.py -- assets/props/falu.glb [part ...]

  hazak    the houses from outside and their roofs, see hazak.py
  bent     the inside of them: haz_bent_p with a porch before it, haz_bent_c without; _szin the walls,
           which the game paints; haz_ajto the leaf of the door that opens, its hinge at the origin
  bolt     the general store, see uzlet.py
  oszlop, utca  what stands along the streets, see utcai.py

Houses stand on y = 0 with their length along x, the street gable at -x and the porch towards +z.
Materials are named as in scripts/gear.gd.
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy  # noqa: E402
import numpy as np  # noqa: E402
from epulet import (CLAY, EARTH, GREEN_DAMP, LARCH, LIME, MOSS, TIN, Plane, Slope, arch, band, chimney, circle, corner, downpipe, frame_band, grow, gutter,  # noqa: E402
                    lime, mortar, paint_on, panel_door, plank_door, rect, ridge, shutter, stone, tiles, under, wall, window)
from plants import blade, blob, geranium, stem  # noqa: E402
from shapes import S, TAU, Geo, bake_ao, board, box, build, export, fbm, lathe, loft, mix, mul, rod, rot, screw, smooth, spline, tris, tube, turned, unit, worn  # noqa: E402
import shed  # noqa: E402
from shed import wood_tone  # noqa: E402
import hazak as hazak_  # noqa: E402
import utcai  # noqa: E402
import uzlet  # noqa: E402
from hazak import CEIL, DH, DW, EAVE, FLOOR, HX, HZ, LOW, OVER, PLATE, RIDGE, ROOM, SILL, THICK, WH, WHITE, WW, opening, roof_y  # noqa: E402

ARGS = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
OUT = ARGS[0] if ARGS else "falu.glb"
ONLY = ARGS[1:]


def beam(g, *a, **k):
    shed.beam(g.mat("beam"), *a, **k)


def white(seed=0.0, wear=0.25, foot=0.0, splash=0.6):
    """Painted places: near white, for the game to tint, with the dirt and the flaking left in."""
    def col(p):
        a = fbm(p, 2.0, seed)
        k = smooth(0.38, 0.0, p[1] - foot)
        c = mul(WHITE, 0.95 + 0.08 * a)
        c = mix(c, S(0.62, 0.56, 0.46), splash * k * (0.7 + 0.5 * a))
        return worn(c, wear * (0.3 + 1.1 * max(0.0, fbm(p, 1.7, seed + 3)) + 0.6 * k))
    return col


# ------------------------------------------------------------------ inside

def bent(kind):
    """The rooms: "p" behind a porch, "c" in a house without one. The street room on the left, the kitchen
    in the middle where one comes in, and on the right a store room whose door stays shut."""
    g, c = Geo(), Geo()
    porch = kind == "p"
    y0 = FLOOR if porch else LOW
    x0, x1, z0, z1 = -HX + THICK, HX - THICK, -HZ + THICK, (ROOM if porch else HZ) - THICK
    p1, p2 = ((-2.70, -2.54), (1.62, 1.78)) if porch else ((-2.60, -2.44), (2.95, 3.11))
    r = 0.030

    def col(p):
        # limewash, a darker foot as high as a table with a line drawn over it, soot under the ceiling
        a = fbm(p, 0.9, 4)
        h = p[1] - y0
        k = 0.96 + 0.06 * a
        q = mul(WHITE, k * (0.80 if h < 0.60 else 1.0))
        q = mix(q, S(0.50, 0.44, 0.36), 0.30 * smooth(0.10, 0.0, h) + 0.22 * smooth(0.5, 0.0, CEIL - p[1]) * (0.6 + 0.8 * a))
        return worn(q, 0.02 + 0.15 * max(0.0, fbm(p, 1.6, 9)) * smooth(0.9, 0.0, h))
    mirror = lambda o: [(-a, b) for a, b in o[::-1]]
    front = Plane((0, 0, z1), (-1, 0, 0))
    back = Plane((0, 0, z0))
    street = Plane((x0, 0, 0), (0, 0, -1))
    if porch:
        fo = [opening(-1.75, FLOOR, DW, DH), opening(-3.55, SILL + 0.05, WW, WH), opening(0.35, SILL + 0.05, WW, WH)]
        so = [opening(z, SILL, WW, WH) for z in (-1.42, 0.06)]
    else:
        fo = [opening(-0.55, LOW, DW, DH), opening(1.75, SILL, WW, WH), opening(-3.0, SILL, WW, WH)]
        so = [opening(z, SILL, WW, WH) for z in (-0.80, 0.80)]
    bo = [opening(-2.2, SILL + 0.12, 0.48, 0.58)] + ([] if porch else [opening(2.6, SILL + 0.12, 0.48, 0.58)])
    top = CEIL + 0.02
    # a wall is cut where a partition meets it, so that each room has its own
    cuts = lambda o, a, b: [q for q in o if a < (q[0][0] + q[1][0]) / 2 < b]
    for a, b in ((x0, p1[0]), (p1[1], p2[0])):
        wall(c, front, rect(-b, y0, -a, top), [mirror(q) for q in cuts(fo, a, b)], col, 0.010, 0.40, r, r, seed=2 + a)
        wall(c, back, rect(a, y0, b, top), cuts(bo, a, b), col, 0.010, 0.40, r, r, seed=5 + a)
    wall(c, street, rect(-z1, y0, -z0, top), [mirror(q) for q in so], col, 0.010, 0.40, r, r, seed=8)
    # the doorway between the two rooms, without a leaf
    way = rect(-0.98 if porch else -0.42, y0, -0.18 if porch else 0.38, y0 + 1.66)
    A, B = Plane((p1[0], 0, 0), (0, 0, 1)), Plane((p1[1], 0, 0), (0, 0, -1))
    wall(c, A, rect(z0, y0, z1, top), [way], col, 0.010, 0.40, r, p1[1] - p1[0] - r, seed=11)
    wall(c, B, rect(-z1, y0, -z0, top), [mirror(way)], col, 0.010, 0.40, r, r, seed=12)
    C = Plane((p2[0], 0, 0), (0, 0, 1))
    store = rect(-2.12, y0, -1.46, y0 + 1.50) if porch else rect(1.30, y0, 1.96, y0 + 1.50)
    wall(c, C, rect(z0, y0, z1, top), [store], col, 0.010, 0.40, r, 0.10, seed=13)
    plank_door(g, C.at(store[0][0], store[0][1]), 0.66, 1.50, -0.05, seed=4, n=5)
    # architraves of the doorways, thresholds
    wd = S(0.52, 0.40, 0.28)
    for P, o in ((A, way), (B, mirror(way)), (C, store)):
        a0, a1, h1 = o[0][0], o[1][0], o[2][1]
        for a in (a0 - 0.045, a1 + 0.045):
            beam(g, P(a, y0, 0.010), P(a, h1 + 0.09, 0.010), 0.085, 0.026, P.x, a, wd)
        beam(g, P(a0 - 0.10, h1 + 0.045, 0.012), P(a1 + 0.10, h1 + 0.045, 0.012), 0.090, 0.030, P.y, h1, wd)
    for z, w in ((0, 0),):
        box(g.mat("beam"), ((p1[0] + p1[1]) / 2, y0 + 0.006, (way[0][0] + way[1][0]) / 2), (p1[1] - p1[0] + 0.03, 0.016, way[1][0] - way[0][0]), 0.004, None, mul(wd, 0.9))
    d = fo[0]
    box(g, ((d[0][0] + d[1][0]) / 2, y0 + 0.004, z1 + THICK / 2), (DW, 0.016, THICK), 0.004, None, mul(wd, 0.8))
    # skirting, the drawn line over the dark foot
    def rail_(P, a, b, holes):
        s = a
        for h in sorted(holes) + [(b, b)]:
            if h[0] - s > 0.04:
                board(g.mat("beam"), P(s, y0 + 0.045, 0.012), P(h[0], y0 + 0.045, 0.012), 0.090, 0.018, P.y, lambda q, x, p: mul(wd, 0.85 + 0.2 * fbm(p, 5, 2)), 0.003, 3, 0.0, s)
            s = h[1]
    gap = lambda q: (q[0][0] - 0.09, q[1][0] + 0.09)
    rail_(front, -p1[0], -x0, [])
    rail_(front, -p2[0], -p1[1], [gap(mirror(fo[0]))])
    rail_(back, x0, p1[0], [])
    rail_(back, p1[1], p2[0], [])
    rail_(street, -z1, -z0, [])
    rail_(A, z0, z1, [gap(way)])
    rail_(B, -z1, -z0, [gap(mirror(way))])
    rail_(C, z0, z1, [gap(store)])
    # the floor: wide boards, trodden pale where one walks
    n = int(round((z1 - z0) / 0.165))
    rnd = np.random.default_rng(6)
    dw = (z1 - z0) / n
    for i in range(n):
        z = z0 + dw * (i + 0.5)
        tone = mul(S(0.50, 0.37, 0.25), rnd.uniform(0.82, 1.08))
        s = x0 + rnd.uniform(-1.2, 0.0)
        while s < p2[0]:
            e = min(s + rnd.uniform(2.4, 3.6), p2[0])
            if e - max(s, x0) > 0.1:
                worn_ = lambda q, x, p, t=tone: mul(mix(t, S(0.66, 0.55, 0.42), 0.35 * math.exp(-((p[0] - (d[0][0] + d[1][0]) / 2) / 0.9) ** 2)), 0.88 + 0.2 * fbm((p[0] * 1.5, p[2] * 12, 0), 1.5, 3))
                board(g.mat("wood"), (max(s, x0) + 0.001, y0 - 0.014, z), (e - 0.002, y0 - 0.014, z), dw - 0.004, 0.028, (0, 0, 1), worn_, 0.0025, 2, 0.0, i)
            s = e
    # the ceiling: boards on beams, and the big one the others lie on
    n = 46
    for i in range(n):
        x = x0 + (p2[0] - x0) * (i + 0.5) / n
        tone = mul(S(0.46, 0.34, 0.22), rnd.uniform(0.80, 1.05))
        s0 = len(g.f)
        w = (p2[0] - x0) / n / 2 - 0.002
        q = [(x - w, CEIL, z0), (x + w, CEIL, z0), (x + w, CEIL, z1), (x - w, CEIL, z1)]
        g.mat("beam").face([g.vert(p, mul(tone, 0.9 + 0.2 * fbm(p, 3, 2))) for p in q], [(p[2], p[0]) for p in q])
        g.turn(s0, (0, -1, 0))
    s0 = len(g.f)
    q = [(x0, CEIL + 0.012, z0), (p2[0], CEIL + 0.012, z0), (p2[0], CEIL + 0.012, z1), (x0, CEIL + 0.012, z1)]
    g.face([g.vert(p, S(0.05, 0.04, 0.03)) for p in q], [(p[2], p[0]) for p in q])
    g.turn(s0, (0, -1, 0))
    for i, x in enumerate(np.arange(x0 + 0.45, p2[0] - 0.1, 0.92)):
        if min(abs(x - p1[0]), abs(x - p1[1])) > 0.10:
            beam(g, (x, CEIL - 0.05, z0), (x, CEIL - 0.05, z1), 0.085, 0.10, (1, 0, 0), i, S(0.40, 0.29, 0.19), n=3, warp=0.004)
    zm = -0.62 if porch else -0.30
    for a, b in ((x0, p1[0]), (p1[1], p2[0])):
        beam(g, (a, CEIL - 0.165, zm), (b, CEIL - 0.165, zm), 0.15, 0.13, (0, 0, 1), a, S(0.40, 0.29, 0.19), n=6, warp=0.006)
    return [build("haz_bent_" + kind, g, 45.0), build("haz_bent_%s_szin" % kind, c, 48.0)]


def belul():
    return bent("p") + bent("c") + hazak_.haz_ajto()


def hazak():
    return hazak_.hazak()


def bolt():
    return uzlet.bolt()


# ------------------------------------------------------------------ the street

def oszlop():
    return utcai.oszlop()


def utca():
    return utcai.utca()


ALL = [hazak, belul, bolt, oszlop, utca]


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    done = []
    for fn in ALL:
        if not ONLY or fn.__name__ in ONLY:
            done += fn()
    by = {o.name: o for o in done}
    roof = lambda n: n.startswith(("haz_teto", "haz_nad", "haz_csatorna")) or n == "bolt_teto"
    follows = ("_uveg", "_szin", "_disz", "_felirat", "lampa_ego", "lampa_bura")
    for o in done:
        if roof(o.name) or o.name.endswith(follows):
            continue
        if o.name == "haz_ajto" or not o.name.startswith(("haz_", "bolt")):
            bake_ao([o], 0.8, 24, 0.25, 0.2)
            continue
        group = [o] + [by[n] for n in (o.name + "_szin", o.name + "_disz") if n in by]
        if o.name.startswith("haz_bent"):
            bake_ao(group, 0.85, 24, 0.55, 0.25)
            continue
        # under the eaves it is dark: the roof stands in while the walls are baked
        over = ["haz_teto", "haz_nad" if o.name == "haz_e" else "haz_teto_bado" if o.name == "haz_c" else "haz_teto_szin"] if o.name.startswith("haz_") else ["bolt_teto"]
        bake_ao(group, 0.8, 24, 0.7, 0.25, [by[n] for n in over if n in by])
    for o in done:
        if roof(o.name):
            bake_ao([o], 0.75, 10, 0.16, 0.25)
    for o in done:
        print("part %-18s %6d tris  %s" % (o.name, tris(o), [m.name for m in o.data.materials]))
    export(OUT, done)
    print("exported", OUT)


if __name__ == "__main__":
    main()
