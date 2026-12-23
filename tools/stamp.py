#!/usr/bin/env python3
"""assets/textures/belyeg.png: the rubber stamp on the tag of whatever is ours: a snail in a ring.
Drawn four times as big and brought down; the ink is uneven, as from a dry pad."""
import math
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

N, K = 256, 4
M = N * K
im = Image.new("L", (M, M), 0)
d = ImageDraw.Draw(im)
c = M / 2


def ring(r, w):
    d.ellipse([c - r, c - r, c + r, c + r], fill=255)
    d.ellipse([c - r + w, c - r + w, c + r - w, c + r - w], fill=0)


ring(118 * K, 9 * K)
inner = Image.new("L", (M, M), 0)
e = ImageDraw.Draw(inner)
r = 101 * K
e.ellipse([c - r, c - r, c + r, c + r], fill=255)
e.ellipse([c - r + 3 * K, c - r + 3 * K, c + r - 3 * K, c + r - 3 * K], fill=0)
im = Image.fromarray(np.maximum(np.asarray(im), np.asarray(inner)))
d = ImageDraw.Draw(im)


def dot(x, y, r):
    d.ellipse([(x - r) * K, (y - r) * K, (x + r) * K, (y + r) * K], fill=255)


# the foot: one long stroke that swells in the middle and turns up into the head
pts = [(48, 178), (70, 176), (100, 175), (132, 174), (158, 170), (176, 158), (184, 140), (190, 124)]
wid = [3, 8, 11, 12, 12, 12, 12, 11]
for i in range(len(pts) - 1):
    for k in range(40):
        t = k / 40
        dot(pts[i][0] + (pts[i + 1][0] - pts[i][0]) * t, pts[i][1] + (pts[i + 1][1] - pts[i][1]) * t, wid[i] + (wid[i + 1] - wid[i]) * t)
# the feelers
for (x0, y0), (x1, y1) in [((186, 120), (180, 92)), ((194, 120), (206, 96))]:
    for k in range(40):
        t = k / 40
        dot(x0 + (x1 - x0) * t, y0 + (y1 - y0) * t, 3.4)
    dot(x1, y1, 6.2)
# the shell: a filled disc with the coil left open in it
cx, cy = 114, 120
d.ellipse([(cx - 53) * K, (cy - 53) * K, (cx + 53) * K, (cy + 53) * K], fill=255)
a = 0.0
while a < 2.42 * math.tau:
    rr = 3.0 + 45.0 * (a / (2.42 * math.tau)) ** 1.08
    x = cx + 2 + rr * math.cos(-a + 0.9)
    y = cy + 1 + rr * math.sin(-a + 0.9)
    w = 1.6 + 2.4 * a / (2.42 * math.tau)
    d.ellipse([(x - w) * K, (y - w) * K, (x + w) * K, (y + w) * K], fill=0)
    a += 0.01
im = im.filter(ImageFilter.GaussianBlur(1.1 * K)).resize((N, N), Image.LANCZOS)
ink = np.asarray(im).astype(float) / 255.0
rng = np.random.default_rng(11)


def noise(cells):
    g = Image.fromarray((rng.random((cells, cells)) * 255).astype("uint8")).resize((N, N), Image.BICUBIC)
    return np.asarray(g).astype(float) / 255.0


pad = 0.55 * noise(9) + 0.25 * noise(34) + 0.2 * noise(110)
yy, xx = np.mgrid[0:N, 0:N] / N
press = 1.0 - 0.45 * np.clip((xx - yy) * 0.9 - 0.15, 0, 1)      # one side took less ink
alpha = np.clip((ink - 0.30) / 0.45, 0, 1) * np.clip(0.62 + 0.85 * pad, 0, 1) * press
alpha *= (noise(200) > 0.12) * 0.25 + 0.75
out = np.zeros((N, N, 4), "uint8")
out[..., 0], out[..., 1], out[..., 2] = 14, 78, 48
out[..., 3] = (np.clip(alpha, 0, 1) * 255).astype("uint8")
Image.fromarray(out, "RGBA").save("assets/textures/belyeg.png")
back = Image.new("RGBA", (N, N), (214, 180, 130, 255))
back.alpha_composite(Image.fromarray(out, "RGBA"))
import sys
if len(sys.argv) > 1:
    back.convert("RGB").save(sys.argv[1])
