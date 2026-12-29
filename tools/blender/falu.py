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
from shapes import S, TAU, Geo, bake_ao, board, box, build, export, fbm, lathe, loft, mesh2d, mix, mul, rod, rot, screw, smooth, spline, tris, tube, turned, unit, worn  # noqa: E402
import shed  # noqa: E402
from usa import bar, beadboard, knob, reveal, six_panels  # noqa: E402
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

def smooth_wall(g, P, x0, y0, x1, y1, openings, col, mat, step=0.45):
    """Plaster or paper from corner to corner of a room, flat, with its openings cut out."""
    g.mat(mat)
    out = rect(x0, y0, x1, y1)

    def dense(poly, m=0.45):
        q = []
        for a, b in zip(poly, list(poly[1:]) + [poly[0]]):
            n = max(1, int(math.dist(a, b) / m))
            q += [(a[0] + (b[0] - a[0]) * k / n, a[1] + (b[1] - a[1]) * k / n) for k in range(n)]
        return q
    nx, ny = max(2, int((x1 - x0) / step)), max(2, int((y1 - y0) / step))
    pts = [(x0 + (i + 0.5) * (x1 - x0) / nx, y0 + (j + 0.5) * (y1 - y0) / ny) for i in range(nx) for j in range(ny)]
    q, T = mesh2d(dense(out), [dense(o) for o in openings], pts, gap=0.10)
    s0 = len(g.f)
    ids = [g.vert(P(x, y), col(P(x, y))) for x, y in q]
    for t in T:
        g.face([ids[i] for i in t], [q[i] for i in t])
    g.turn(s0, P.n)


def bent(kind):
    """The rooms: "p" behind a porch, "c" in a house without one. The street room on the left, papered, the
    kitchen in the middle where one comes in, and on the right a store room whose door stays shut. White boards
    as high as the window sills, white trim, and a boarded ceiling."""
    g, c = Geo(), Geo()
    porch = kind == "p"
    y0 = FLOOR if porch else LOW
    x0, x1, z0, z1 = -HX + THICK, HX - THICK, -HZ + THICK, (ROOM if porch else HZ) - THICK
    # (without a porch the partition is a thin one: it stands between the street room's window and the kitchen's small one)
    p1, p2 = ((-2.70, -2.54), (1.62, 1.78)) if porch else ((-2.60, -2.51), (2.95, 3.11))
    trim = S(0.90, 0.885, 0.835)

    def white_(p):
        # white paint many times over; kicked at the foot, handled at the rail
        a, b = fbm(p, 1.3, 2), fbm(p, 5.0, 3)
        h = p[1] - y0
        q = mul(trim, 0.96 + 0.05 * a + 0.03 * b)
        q = mix(q, S(0.52, 0.45, 0.36), 0.26 * smooth(0.16, 0.0, h) * (0.8 + 0.5 * a))
        return worn(q, 0.025 + 0.16 * max(0.0, b) * smooth(0.30, 0.0, h))

    def col(p):
        # the wall over the boards, a breath of soot under the ceiling
        a = fbm(p, 0.9, 4)
        q = mul(WHITE, 0.965 + 0.05 * a)
        return mix(q, S(0.50, 0.44, 0.36), 0.10 * smooth(0.35, 0.0, CEIL - p[1]) * (0.6 + 0.8 * a))
    mirror = lambda o: [(-o[i][0], o[i][1]) for i in (1, 0, 3, 2)]     # seen from the other side, its corners still in the same order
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
    top = CEIL + 0.01
    rail = SILL                            # the top of the boards, level with the lowest window sills
    # a wall is cut where a partition meets it, so that each room has its own
    cuts = lambda o, a, b: [q for q in o if a < (q[0][0] + q[1][0]) / 2 < b]
    way = rect(-0.98 if porch else -0.42, y0, -0.18 if porch else 0.38, y0 + 1.66)
    A, B = Plane((p1[0], 0, 0), (0, 0, 1)), Plane((p1[1], 0, 0), (0, 0, -1))
    C = Plane((p2[0], 0, 0), (0, 0, 1))
    store = rect(-2.12, y0, -1.46, y0 + 1.50) if porch else rect(1.30, y0, 1.96, y0 + 1.50)
    parlour = [(front, -p1[0], -x0, [mirror(q) for q in cuts(fo, x0, p1[0])]), (back, x0, p1[0], cuts(bo, x0, p1[0])),
               (street, -z1, -z0, [mirror(q) for q in so]), (A, z0, z1, [way])]
    kitchen = [(front, -p2[0], -p1[1], [mirror(q) for q in cuts(fo, p1[1], p2[0])]), (back, p1[1], p2[0], cuts(bo, p1[1], p2[0])),
               (B, -z1, -z0, [mirror(way)]), (C, z0, z1, [store])]
    side = 0.068                           # how wide the boards beside an opening are
    for room, mat in ((parlour, "tapeta"), (kitchen, "falfestek")):
        for P, a, b, holes in room:
            tall = [h for h in holes if h[0][1] < y0 + 0.1]                 # doorways: they cut the boards too
            wins = [h for h in holes if h not in tall]
            upper = [[(q[0], max(q[1], rail - 0.02)) for q in h] for h in tall] + wins
            # over the boards: a doorway opens downwards out of the wall
            edges = sorted([(h[0][0], h[1][0], h[2][1]) for h in tall])
            s = a
            for l, r, t in edges + [(b, b, None)]:
                if l - s > 0.03:
                    smooth_wall(c, P, s, rail - 0.02, l, top, [h for h in wins if s < h[0][0] and h[1][0] < l], col, mat)
                if t is not None:
                    smooth_wall(c, P, l, t, r, top, [], col, mat)
                s = r
            # the boards, their rail and the skirting, between the doorways
            s = a
            for l, r, _ in edges + [(b, b, None)]:
                l2 = l - (side if r > l else 0.0)
                if l2 - s > 0.05:
                    beadboard(g, P, s, y0 + 0.09, l2, rail - 0.045, white_, 0.074, 0.011, seg=0.5)
                    bar(g.mat("fal"), P, s, y0, l2, y0 + 0.098, 0.0, 0.020, white_, 0.006, ends=(r > l, r > l))
                    bar(g, P, s, y0, l2, y0 + 0.022, 0.018, 0.032, white_, 0.008, ends=(False, False))
                    gaps = sorted((h[0][0], h[1][0]) for h in wins if s < h[0][0] and h[1][0] < l and h[0][1] < rail + 0.02)
                    e = s
                    for wl, wr in gaps + [(l2, l2)]:
                        if wl - e > 0.05:
                            bar(g, P, e, rail - 0.060, wl, rail - 0.014, 0.0, 0.017, white_, 0.004, ends=(False, False))
                            bar(g, P, e, rail - 0.018, wl, rail, 0.0, 0.027, white_, 0.006, ends=(False, False))
                        e = wr
                s = r + side
            # the crown under the ceiling
            bar(g, P, a, CEIL - 0.060, b, CEIL, 0.0, 0.016, white_, 0.004, ends=(False, False))
            bar(g, P, a, CEIL - 0.026, b, CEIL, 0.014, 0.046, white_, 0.012, ends=(False, False))
            for h in wins:
                l, r, lo, hi = h[0][0], h[1][0], h[0][1], h[2][1]
                reveal(g, P, h, white_, 0.0, -0.045)
                for u, v in ((l - side, l), (r, r + side)):
                    bar(g, P, u, lo, v, hi, 0.0, 0.020, white_, 0.005, ends=(False, False))
                bar(g, P, l - side - 0.010, hi, r + side + 0.010, hi + 0.080, 0.0, 0.024, white_, 0.006)
                bar(g, P, l - side - 0.018, lo - 0.024, r + side + 0.018, lo, -0.03, 0.029, white_, 0.008)
                bar(g, P, l - side * 0.9, lo - 0.082, r + side * 0.9, lo - 0.024, 0.0, 0.018, white_, 0.005)
            for h in tall:
                l, r, hi = h[0][0], h[1][0], h[2][1]
                for u, v in ((l - side, l), (r, r + side)):
                    bar(g, P, u, y0, v, hi, 0.0, 0.022, white_, 0.005, ends=(False, False))
                    bar(g, P, u - 0.003, y0, v + 0.003, y0 + 0.120, 0.0, 0.028, white_, 0.005, ends=(False, True))
                bar(g, P, l - side - 0.010, hi, r + side + 0.010, hi + 0.086, 0.0, 0.026, white_, 0.006)
                bar(g, P, l - side - 0.024, hi + 0.086, r + side + 0.024, hi + 0.102, 0.0, 0.044, white_, 0.006)
    # what the doorways are lined with, and the door of the store room
    reveal(g, A, way, white_, 0.0, -(p1[1] - p1[0]), foot=False)
    reveal(g, C, store, white_, 0.0, -0.10, foot=False)
    six_panels(g, C.at(store[0][0], store[0][1] + 0.008), store[1][0] - store[0][0], store[2][1] - store[0][1] - 0.010, -0.040, white_)
    knob(g, C.at(store[0][0], store[0][1]), 0.055, 0.72, -0.040)
    d = fo[0]
    reveal(g, front, mirror(d), white_, 0.0, -0.045, foot=False)
    wd = S(0.47, 0.35, 0.24)
    box(g.mat("beam"), ((p1[0] + p1[1]) / 2, y0 + 0.005, (way[0][0] + way[1][0]) / 2), (p1[1] - p1[0] + 0.03, 0.014, way[1][0] - way[0][0]), 0.004, None, mul(wd, 0.9))
    box(g, ((d[0][0] + d[1][0]) / 2, y0 + 0.004, z1 + THICK / 2), (DW, 0.016, THICK), 0.004, None, mul(wd, 0.8))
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
    # the ceiling: narrow white boards from the street to the store room, one lot in each room
    for a, b in ((x0, p1[0]), (p1[1], p2[0])):
        beadboard(g, Plane((a, CEIL, z0), (1, 0, 0), (0, 0, 1)), 0.0, 0.0, b - a, z1 - z0, lambda p: mul(white_((p[0], y0 + 1.0, p[2])), 0.985), 0.092, 0.010, seg=0.6, up=False)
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
