#!/usr/bin/env python3
"""The flag on the porches and over the old fort: assets/textures/zaszlo.png, sewn stripes and stars with the
weave of the cloth, a little sun-bleached. (shaders/zaszlo.gdshader lets it fly.)"""
import math
import os

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
W, H = 1024, 540
K = 3
RED, WHITE, BLUE = (164, 34, 48), (236, 231, 219), (38, 50, 98)


def star(d, x, y, r, col):
    d.polygon([(x + (r if i % 2 == 0 else r * 0.382) * math.sin(math.pi * i / 5), y - (r if i % 2 == 0 else r * 0.382) * math.cos(math.pi * i / 5)) for i in range(10)], fill=col)


def main():
    im = Image.new("RGB", (W * K, H * K), WHITE)
    d = ImageDraw.Draw(im)
    s = H * K / 13
    for i in range(0, 13, 2):
        d.rectangle([0, round(i * s), W * K, round((i + 1) * s) - 1], fill=RED)
    cw, ch = W * K * 0.40, 7 * s
    d.rectangle([0, 0, cw, ch - 1], fill=BLUE)
    for r in range(9):
        n = 6 if r % 2 == 0 else 5
        for c in range(n):
            star(d, cw * (2 * c + (1 if r % 2 == 0 else 2)) / 12, ch * (r + 1) / 10, ch * 0.0308 * 1.12, WHITE)
    im = im.resize((W, H), Image.LANCZOS)
    a = np.asarray(im, float) / 255
    y, x = np.mgrid[0:H, 0:W].astype(float)
    # each stripe is a strip of its own: a seam, and a hair's difference in the dye
    rnd = np.random.default_rng(76)
    stripe = np.minimum((y / (H / 13)).astype(int), 12)
    a *= (1 + rnd.normal(0, 0.018, 13))[stripe][..., None]
    seam = np.abs((y / (H / 13) + 0.5) % 1.0 - 0.5) * (H / 13)
    a *= (1 - 0.16 * np.exp(-(seam / 1.3) ** 2))[..., None]
    fly = np.exp(-((x - W * 0.40) / 1.6) ** 2) * (y < H * 7 / 13)
    a *= (1 - 0.18 * fly)[..., None]
    # the weave, and where years of sun and rain have taken some of the colour
    a *= (1 + 0.035 * np.sin(x * math.pi * 0.98) * np.sin(y * math.pi * 0.98))[..., None]
    n = Image.fromarray((rnd.random((18, 34)) * 255).astype(np.uint8)).resize((W, H), Image.BICUBIC).filter(ImageFilter.GaussianBlur(12))
    n = np.asarray(n, float)[..., None] / 255
    grey = a.mean(-1, keepdims=True)
    a = a + (grey * 0.55 + 0.30 - a) * np.clip((n - 0.45) * 0.45, 0, 0.16)
    # the band of canvas along the pole with its two brass eyes
    band = x < 15
    a[band] = np.array([0.80, 0.77, 0.69]) * (1 + 0.04 * rnd.normal(0, 1, (int(band.sum()), 1)))
    for cy in (16, H - 16):
        q = np.hypot(x - 7.5, y - cy)
        a[q < 5.5] = (0.55, 0.42, 0.18)
        a[q < 2.6] = (0.10, 0.09, 0.08)
    # its free edge has begun to fray
    a *= (1 - 0.25 * np.exp(-((W - x) / 5.0) ** 2))[..., None]
    Image.fromarray((np.clip(a, 0, 1) * 255).astype(np.uint8)).save(os.path.join(ROOT, "assets/textures/zaszlo.png"))
    print("flag", W, H)


if __name__ == "__main__":
    main()
