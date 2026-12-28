"""Woven checks and the wallpaper of the village's rooms: small tiles that repeat.

  python3 tools/szovet_tex.py            writes assets/textures/{kockas_piros,kockas_kek,kockas_fekete,tapeta}_col.png

The cloth is woven thread by thread, so that where a dyed and a white thread cross one sees both. The
wallpaper is printed: thin stripes and a sprig between them, the ink a little off its outline. The alpha is
how rough it is (shaders/gear.gdshader).
"""
import math
import os
import random

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

HERE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(HERE, "assets", "textures")


def save(name, rgb, rough):
    a = np.dstack([np.clip(rgb, 0, 255), np.full(rgb.shape[:2], rough * 255.0)]).round().astype(np.uint8)
    Image.fromarray(a, "RGBA").save(os.path.join(OUT, name + "_col.png"), optimize=True)
    print(name, a.shape, a[..., :3].mean((0, 1)).round())


def woven(name, dye, ground, thread=4, n=256, twill=False, seed=1):
    """Two checks by two: the first half of the threads is dyed, across and along."""
    rnd = np.random.default_rng(seed)
    m = n // thread
    warp = rnd.uniform(0.92, 1.05, m)
    weft = rnd.uniform(0.92, 1.05, m)
    img = np.zeros((n, n, 3))
    dye, ground = np.array(dye, float), np.array(ground, float)
    yy, xx = np.mgrid[0:n, 0:n]
    i, j = xx // thread, yy // thread
    over = ((i + j) % 4 < 2) if twill else ((i + j) % 2 == 0)
    for k in range(3):
        a = np.where(i < m // 2, dye[k], ground[k]) * warp[i]
        b = np.where(j < m // 2, dye[k], ground[k]) * weft[j]
        img[..., k] = np.where(over, a, b)
    # a thread is round: darker where it dives under the next
    u, v = (xx % thread + 0.5) / thread - 0.5, (yy % thread + 0.5) / thread - 0.5
    img *= (1.0 - 0.34 * np.where(over, u * u, v * v) * 4 * 0.6 - 0.10 * np.where(over, v * v, u * u) * 4)[..., None]
    save(name, img, 0.95)


def sprig(d, x, y, s, a, rnd, c):
    """A rosebud on a bent stalk with four leaves, drawn with a brush."""
    ink, leaf, pale = c

    def at(p, q):
        return (x + s * (p * math.cos(a) - q * math.sin(a)), y + s * (p * math.sin(a) + q * math.cos(a)))
    stalk = [at(0.16 * math.sin(t * 2.2), 0.52 - t) for t in np.linspace(0, 0.86, 14)]
    d.line(stalk, fill=leaf, width=max(2, int(s * 0.030)), joint="curve")
    for t, side in ((0.18, -1), (0.32, 1), (0.50, -1), (0.62, 1)):
        o = (0.16 * math.sin(t * 2.2), 0.52 - t)
        L, W = 0.26 - 0.10 * t, 0.075
        pts = []
        for q in np.linspace(0, 1, 12):
            pts.append((q, W * math.sin(q * math.pi) ** 0.8))
        for q in np.linspace(1, 0, 12):
            pts.append((q, -W * 0.8 * math.sin(q * math.pi) ** 0.8))
        e = (side * 0.86, -0.50)
        n = (-e[1], e[0])
        d.polygon([at(o[0] + e[0] * p * L + n[0] * w, o[1] + e[1] * p * L + n[1] * w) for p, w in pts], fill=leaf)
        d.line([at(o[0] + e[0] * L * 0.15, o[1] + e[1] * L * 0.15), at(o[0] + e[0] * L * 0.8, o[1] + e[1] * L * 0.8)], fill=pale, width=max(1, int(s * 0.012)))
    cx, cy = 0.16 * math.sin(0.86 * 2.2), -0.36
    for k in range(5):                    # the petals, and a swirl for its heart
        t = k / 5 * math.tau + 0.3
        px, py = cx + 0.085 * math.cos(t), cy + 0.085 * math.sin(t)
        r = 0.098
        p, q = at(px - r, py - r), at(px + r, py + r)
        d.ellipse([min(p[0], q[0]), min(p[1], q[1]), max(p[0], q[0]), max(p[1], q[1])], fill=ink)
    sw = [at(cx + (0.012 + 0.0075 * k) * math.cos(k * 0.62), cy + (0.012 + 0.0075 * k) * math.sin(k * 0.62)) for k in range(17)]
    d.line(sw, fill=pale, width=max(2, int(s * 0.020)), joint="curve")


def wallpaper():
    """Half a metre square: three stripes, and sprigs between them that drop by half from row to row."""
    n, k = 1024, 2
    N = n * k
    rnd = random.Random(4)
    ground = (247, 244, 236)
    im = Image.new("RGB", (N * 3, N * 3), ground)
    d = ImageDraw.Draw(im)
    step = N / 3
    for r in range(3):
        for c in range(3):
            ox, oy = c * N, r * N
            for i in range(3):
                x = ox + step * i
                for w, off, col in ((10, 0, (214, 205, 186)), (3, -26, (222, 214, 196)), (3, 26, (222, 214, 196))):
                    d.rectangle([x + off - w, oy, x + off + w, oy + N], fill=col)
                for q in range(24):       # a row of dots in the band
                    y = oy + N * (q + 0.5) / 24
                    d.ellipse([x - 5, y - 5, x + 5, y + 5], fill=(238, 232, 218))
    for r in range(3):
        for c in range(3):
            rnd = random.Random(4)
            for i in range(3):
                for j in range(3):
                    x = c * N + step * (i + 0.5)
                    y = r * N + step * (j + (0.25 if i % 2 else 0.75))
                    ink = (176, 84, 74) if (i + j) % 2 else (96, 116, 148)
                    sprig(d, x, y, step * 0.40, rnd.uniform(-0.10, 0.10) + (0.35 if i % 2 else -0.35), rnd, (ink, (122, 138, 98), (232, 222, 204)))
    im = im.crop((N, N, 2 * N, 2 * N)).filter(ImageFilter.GaussianBlur(1.2)).resize((n, n), Image.LANCZOS)
    a = np.asarray(im, float)
    # the paper's own grain, and ink that took unevenly
    rng = np.random.default_rng(2)
    f = np.fft.fftfreq(n) * n
    fx, fy = np.meshgrid(f, f)
    q = np.hypot(fx, fy)

    def noise(lo, hi):
        z = np.fft.ifft2(np.fft.fft2(rng.standard_normal((n, n))) * np.exp(-(q / hi) ** 2) * (1 - np.exp(-(q / lo) ** 2))).real
        return z / z.std()
    dark = np.clip((244 - a.mean(2)) / 90, 0, 1)
    a = a + dark[..., None] * 9 * noise(20, 90)[..., None]
    a *= (1 + 0.010 * noise(1, 6) + 0.008 * noise(60, 300))[..., None]
    save("tapeta", a, 0.92)


if __name__ == "__main__":
    woven("kockas_piros", (176, 26, 22), (240, 236, 224), seed=1)
    woven("kockas_kek", (44, 76, 138), (240, 238, 230), seed=2)
    woven("kockas_fekete", (24, 21, 20), (168, 30, 22), twill=True, seed=3)
    wallpaper()
