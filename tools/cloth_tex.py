#!/usr/bin/env python3
"""Tiling cloth for shaders/coat.gdshader: knitted wool, felt and cotton twill. Grey, since the wearer
picks the colour; the alpha of *_col is how rough it is.

    python3 tools/cloth_tex.py assets/textures
"""
import os
import sys

import numpy as np
from PIL import Image

TAU = 2 * np.pi
N = 512


def fbm(cells, seed, octaves=3, ry=None):
    """Tiling noise, 0..1, cells across (ry down)."""
    out, amp, tot = np.zeros((N, N)), 1.0, 0.0
    g = np.random.default_rng(seed)
    for o in range(octaves):
        nx, ny = cells * 2 ** o, (ry or cells) * 2 ** o
        a = g.random((ny, nx))
        X, Y = np.arange(N) / N * nx, np.arange(N) / N * ny
        xi, yi = X.astype(int), Y.astype(int)
        fx, fy = X - xi, Y - yi
        fx, fy = fx * fx * (3 - 2 * fx), fy * fy * (3 - 2 * fy)
        x1, y1 = (xi + 1) % nx, (yi + 1) % ny
        t = a[np.ix_(yi, xi)] * (1 - fx) + a[np.ix_(yi, x1)] * fx
        b = a[np.ix_(y1, xi)] * (1 - fx) + a[np.ix_(y1, x1)] * fx
        out += amp * (t * (1 - fy)[:, None] + b * fy[:, None])
        tot += amp
        amp *= 0.5
    return out / tot


def fibres(n, length, seed, width=1.0):
    """Short hairs lying every way, wrapped round the edges."""
    g = np.random.default_rng(seed)
    out = np.zeros((N, N))
    th = g.uniform(0, TAU, n)
    x, y = g.uniform(0, N, n), g.uniform(0, N, n)
    bend = g.uniform(-0.03, 0.03, n)
    k = g.uniform(0.3, 1.0, n)
    for i in range(length):
        xi, yi = x.astype(int) % N, y.astype(int) % N
        f = np.sin(np.pi * (i + 0.5) / length)
        np.maximum.at(out, (yi, xi), k * f)
        x, y, th = x + np.cos(th), y + np.sin(th), th + bend
    if width > 0:
        for ax in (0, 1):
            out = (np.roll(out, 1, ax) + 2 * out + np.roll(out, -1, ax)) / 4
    return out


def save(d, name, col, h, rough, mm):
    """col 0..1, h in millimetres, the tile mm wide."""
    s = mm / N
    gx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) / 2 / s
    gy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) / 2 / s
    ln = np.sqrt(gx * gx + gy * gy + 1)
    nrm = np.stack([-gx / ln, gy / ln, 1 / ln], -1) * 0.5 + 0.5
    rgba = np.stack([col, col, col, rough], -1)
    for a, n in ((rgba, "col"), (nrm, "nrm")):
        Image.fromarray((np.clip(a, 0, 1) * 255 + 0.5).astype(np.uint8)).save(os.path.join(d, "%s_%s.png" % (name, n)))
    print("%-6s mean %.3f linear %.3f" % (name, col.mean(), (col ** 2.2).mean()))


def main():
    d = sys.argv[1]
    y, x = np.meshgrid((np.arange(N) + 0.5) / N, (np.arange(N) + 0.5) / N, indexing="ij")
    # stocking stitch: 14 columns of nested Vs, 18 rows, 90 mm
    a = x * 14 + 0.05 * np.sin(TAU * y * 2) + 0.03 * np.sin(TAU * (y * 5 + 0.2))
    b = (1 - y) * 18 + 0.05 * np.sin(TAU * x * 2)
    f = a - np.floor(a)
    side = np.abs(f - 0.5) * 2                                # 0 in the V's point .. 1 between columns
    leg = np.clip(1 - ((side - 0.50) / 0.50) ** 2, 0, 1) ** 0.5
    ph = b - side * 0.80
    loop = np.clip(0.5 + 0.5 * np.cos(TAU * ph), 0, 1) ** 0.55
    k = leg * (0.30 + 0.70 * loop)
    ply = 0.5 + 0.5 * np.sin(TAU * (ph * 1.0 + side * 2.4 * np.sign(f - 0.5)))
    fuzz = fibres(9000, 26, 5)
    h = 2.3 * k + 0.22 * ply * k + 0.20 * fuzz
    c = (0.42 + 0.46 * k) * (0.93 + 0.10 * ply) * (0.92 + 0.16 * fbm(5, 3)) + 0.10 * fuzz
    save(d, "knit", c, h, np.full_like(h, 0.96), 90.0)
    # felt: matted hair, 100 mm
    m = fibres(26000, 34, 7) * 0.6 + fibres(9000, 60, 8) * 0.6
    lump = fbm(14, 9, 4)
    save(d, "felt", 0.60 + 0.20 * (m - 0.25) + 0.16 * (lump - 0.5) + 0.10 * (fbm(60, 10, 2) - 0.5), 0.10 * m + 0.35 * lump, np.full_like(h, 0.97), 100.0)
    # cotton twill: fine slanting ribs, 60 mm
    tw = 0.5 + 0.5 * np.sin(TAU * (x * 64 + y * 48))
    th = 0.5 + 0.5 * np.sin(TAU * y * 96)
    slub = fbm(6, 12, 3, 90)
    save(d, "twill", 0.60 + 0.13 * (tw - 0.5) + 0.05 * (th - 0.5) + 0.14 * (slub - 0.5) + 0.08 * (fbm(5, 13) - 0.5), 0.16 * tw + 0.05 * th + 0.08 * slub, np.full_like(h, 0.9), 60.0)


if __name__ == "__main__":
    main()
