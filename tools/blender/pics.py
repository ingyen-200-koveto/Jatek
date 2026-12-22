"""Pictures cut from assets/textures/kepek.png (drawn by tools/drawings.py): framed ones, enamel
plates, papers pinned to a wall."""
import json
import math
import os

import numpy as np

from shapes import S, TAU, board, box, fbm, lathe, loft, mul, rod, rrect, screw, tube

HERE = os.path.dirname(os.path.abspath(__file__))
WHERE = json.load(open(os.path.join(HERE, "kepek.json")))        # name -> [x, y, w, h] in pixels, size


def region(name):
    """(u0, v0, u1, v1) with v upwards, as the kit writes UVs."""
    x, y, w, h = WHERE[name]
    n = WHERE["_"]
    return x / n, 1 - (y + h) / n, (x + w) / n, 1 - y / n


def sticker(g, at, nu, nv, where=(0, 0, 1, 1)):
    """A sheet at(u, v) (0..1, u to the right and v up as you look at it), one-sided, the picture on it."""
    u0, v0, u1, v1 = where
    ids = [[g.vert(at(i / nu, j / nv), (1, 1, 1)) for j in range(nv + 1)] for i in range(nu + 1)]
    for i in range(nu):
        for j in range(nv):
            k = [(i, j), (i + 1, j), (i + 1, j + 1), (i, j + 1)]
            g.face([ids[a][b] for a, b in k], [(u0 + (u1 - u0) * a / nu, v0 + (v1 - v0) * b / nv) for a, b in k])
            g.set[len(g.f) - 1] = True


def picture(g, name, at, M, w, frame=S(0.34, 0.21, 0.13), plate=0.0, pins=None, curl=0.0, depth=0.016, wide=0.018, mat="wood"):
    """A picture w wide, its middle at `at`, hanging in the xy plane of M (facing +z). frame: a moulded
    frame of that colour; plate: an enamel plate this thick; pins: colour of the drawing pins of a
    paper, whose corners curl."""
    s0 = len(g.v)
    r = region(name)
    h = w * WHERE[name][3] / WHERE[name][2]
    g.mat("kepek")
    z = plate or (0.004 if frame else 0.0012)

    def p(u, v):
        x, y = (u - 0.5) * w, (v - 0.5) * h
        c = curl * (max(0.0, abs(u - 0.5) * 2 - 0.55) * max(0.0, abs(v - 0.5) * 2 - 0.70)) ** 1.0 * 6
        c += plate * 0.0 + (0.0022 * math.cos((u - 0.5) * math.pi) * math.cos((v - 0.5) * math.pi) if plate else 0.0)
        c += 0.0020 * fbm((x * 3, y * 3, 0), 3, 5) if pins else 0.0
        return x, y, z + c
    n = 8 if (curl or plate) else 1
    sticker(g, p, n, n, r)
    if plate:
        g.mat("glaze")
        loop = rrect(0, 0, w + 0.004, h + 0.004, 0.004, 2)
        f0 = len(g.f)
        loft(g, [[(x, y, 0.0) for x, y in loop], [(x, y, z * 0.8) for x, y in loop], [(x * 0.995, y * 0.995, z) for x, y in loop]], S(0.10, 0.17, 0.30))
        g.turn(f0, lambda q: (q[0], q[1], 0.02))
        for sx in (-1, 1):
            for sy in (-1, 1):
                screw(g, (sx * (w / 2 - 0.010), sy * (h / 2 - 0.010), z + 0.0012), (0, 0, 1), 0.0042, S(0.52, 0.50, 0.46))
    if frame:
        g.mat(mat)
        for sx, sy, a, b in ((0, 1, (-w / 2 - wide, h / 2), (w / 2 + wide, h / 2)), (0, -1, (-w / 2 - wide, -h / 2), (w / 2 + wide, -h / 2)), (1, 0, (w / 2, -h / 2), (w / 2, h / 2)), (-1, 0, (-w / 2, -h / 2), (-w / 2, h / 2))):
            o = np.array([sx, sy, 0.0]) * wide * 0.42
            A, B = np.array([a[0], a[1], 0.0]) + o, np.array([b[0], b[1], 0.0]) + o
            tube(g, [A + (0, 0, depth * 0.5), (A + B) / 2 + (0, 0, depth * 0.5), B + (0, 0, depth * 0.5)], wide * 0.58, 8, lambda i, j, q: mul(frame, 1 + 0.12 * fbm(q, 14, 3)), ry=depth * 0.5, up=(0, 0, 1), square=0.55, caps="flat")
    if pins:
        g.mat("plastic")
        for sx in (-1, 1):
            for sy in (-1, 1):
                x, y = sx * (w / 2 - 0.012), sy * (h / 2 - 0.012)
                s1 = len(g.v)
                lathe(g, [(0.0, 0.0), (0.0048, 0.0005), (0.0050, 0.0020), (0.0030, 0.0035), (0.0, 0.0040)], 10, pins[(sx + sy) // 2 % len(pins)], close=False)
                g.move(np.array([[1, 0, 0], [0, 0, 1], [0, 1, 0]], float), (x, y, p(0.5 + x / w, 0.5 + y / h)[2]), s1)
    g.move(M, at, s0)
    return h
