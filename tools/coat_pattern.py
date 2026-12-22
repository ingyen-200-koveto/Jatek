#!/usr/bin/env python3
"""Cuts the raincoats for the shed: a front and a back of the same outline, sewn along the seams and
open at the face, the cuffs and the hem. Writes the flat mesh for tools/blender/coat.py, which hangs
it from a peg with Blender's cloth solver.

  python3 tools/coat_pattern.py tools/blender/coat1_cut.npz 1
  python3 tools/coat_pattern.py tools/blender/coat2_cut.npz 2

Metres, y up, the peg at the origin (the top of the hood), x to the right seen from the front.
"""
import math
import sys

import numpy as np
from scipy.spatial import Delaunay, cKDTree

STEP = 0.0145


def arc(c, r, a0, a1, n):
    return [(c[0] + math.cos(a) * r[0], c[1] + math.sin(a) * r[1]) for a in np.linspace(a0, a1, n)]


def outline(tier):
    """Half the coat, from the top of the hood down the right side to the middle of the hem, as
    (points, kind): kind "s" sewn, "o" open."""
    long = tier == 2
    hem_y = -1.00 if long else -0.86
    hem_x = 0.335 if long else 0.300
    P = []
    # hood
    P += [(p, "s") for p in arc((0, -0.135), (0.132, 0.135), math.pi / 2, -0.15, 14)]
    P += [((0.122, -0.205), "s"), ((0.110, -0.243), "s")]
    # shoulder
    P += [((0.140, -0.262), "s"), ((0.200, -0.286), "s"), ((0.252, -0.316), "s")]
    # sleeve: down its outer seam, across the cuff, back up underneath
    d = np.array([math.cos(math.radians(-57)), math.sin(math.radians(-57))])
    n = np.array([-d[1], d[0]])
    a = np.array([0.252, -0.316])
    L = 0.355
    P += [(tuple(a + d * L * 0.33 + n * 0.012), "s"), (tuple(a + d * L * 0.7 + n * 0.008), "s"), (tuple(a + d * L), "s")]
    w = 0.118
    c2 = a + d * L - n * w
    P += [(tuple(a + d * L), "o"), (tuple(c2), "o"), (tuple(c2), "s")]
    P += [(tuple(c2 - d * L * 0.45 - n * 0.008), "s"), ((0.226, -0.505), "s")]
    # side and hem
    P += [((0.238, -0.62), "s"), ((hem_x, hem_y), "s"), ((hem_x, hem_y), "o"), ((hem_x * 0.5, hem_y - 0.012), "o"), ((0.0, hem_y - 0.014), "o")]
    return P


def resample(P):
    """Even steps along each run of one kind; returns points and whether each is sewn."""
    pts, sewn = [], []
    runs, cur = [], [P[0]]
    for q in P[1:]:
        if q[1] != cur[-1][1]:
            runs.append(cur)
            cur = [q]
        else:
            cur.append(q)
    runs.append(cur)
    for r in runs:
        A = np.array([q[0] for q in r])
        s = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(A, axis=0), axis=1))])
        m = max(1, int(round(s[-1] / STEP)))
        for i in range(m + 1):
            q = s[-1] * i / m
            p = (float(np.interp(q, s, A[:, 0])), float(np.interp(q, s, A[:, 1])))
            if pts and math.dist(pts[-1], p) < 1e-6:
                sewn[-1] = sewn[-1] or r[0][1] == "s"
                continue
            pts.append(p)
            sewn.append(r[0][1] == "s")
    return np.array(pts), np.array(sewn)


def inside(poly, q):
    x, y = q[:, 0], q[:, 1]
    r = np.zeros(len(q), bool)
    n = len(poly)
    for i in range(n):
        (x0, y0), (x1, y1) = poly[i], poly[(i + 1) % n]
        c = (y0 > y) != (y1 > y)
        r ^= c & (x < (x1 - x0) * (y - y0) / (y1 - y0 + 1e-15) + x0)
    return r


def panel(poly, hole=None):
    """Even triangles filling poly (minus hole)."""
    lo, hi = poly.min(0), poly.max(0)
    g = []
    h = STEP * math.sqrt(3) / 2
    j = 0
    y = lo[1]
    while y < hi[1]:
        x = -math.ceil(-lo[0] / STEP) * STEP + (STEP / 2 if j % 2 else 0.0)
        while x < hi[0]:
            g.append((x, y))
            x += STEP
        y += h
        j += 1
    g = np.array(g)
    g = g[inside(poly, g)]
    edge = poly if hole is None else np.vstack([poly, hole])
    d, _ = cKDTree(edge).query(g)
    g = g[d > STEP * 0.62]
    if hole is not None:
        g = g[~inside(hole, g)]
    V = np.vstack([edge, g])
    T = Delaunay(V).simplices
    c = V[T].mean(1)
    ok = inside(poly, c)
    if hole is not None:
        ok &= ~inside(hole, c)
    T = T[ok]
    a = V[T]
    u, w = a[:, 1] - a[:, 0], a[:, 2] - a[:, 0]
    area = 0.5 * (u[:, 0] * w[:, 1] - u[:, 1] * w[:, 0])
    T = T[np.abs(area) > 1e-8]
    area = area[np.abs(area) > 1e-8]
    T[area < 0] = T[area < 0][:, ::-1]
    return V, T


def main():
    out, tier = sys.argv[1], int(sys.argv[2])
    half, sewn = resample(outline(tier))
    left = half[1:-1][::-1] * np.array([-1, 1])
    poly = np.vstack([half, left])
    sew = np.concatenate([sewn, sewn[1:-1][::-1]])
    ne = len(poly)
    m = 40                                 # the face opening in the front of the hood
    hole = np.array([(math.sin(t) * 0.082 * (1 - 0.10 * math.cos(t)), -0.142 + 0.094 * math.cos(t)) for t in np.linspace(0, 2 * math.pi, m, endpoint=False)])
    F, TF = panel(poly, hole)
    B, TB = panel(poly)
    # vertices: the whole front, then the back without the sewn edge
    remap = np.zeros(len(B), int)
    rest, side = [tuple(p) for p in F], [1] * len(F)
    for i in range(len(B)):
        if i < ne and sew[i]:
            remap[i] = i
        else:
            remap[i] = len(rest)
            rest.append(tuple(B[i]))
            side.append(-1)
    faces = np.vstack([TF, remap[TB][:, ::-1]])
    rest = np.array(rest)
    side = np.array(side)
    seam = np.zeros(len(rest), bool)
    seam[:ne] = sew
    edge = np.zeros(len(rest), bool)
    edge[:ne] = ~sew
    # both the cuffs' and the hem's rows, and the face opening, are open edges
    d, _ = cKDTree(poly[sew]).query(rest)
    np.savez_compressed(out, rest=rest, side=side, faces=faces, seam=seam, dist=d, front_n=len(F), front_f=len(TF), outline_n=ne, hole_n=m, sew=sew)
    print(out, "vertices", len(rest), "triangles", len(faces), "size", rest.min(0), rest.max(0))


main()
