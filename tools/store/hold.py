"""The full moon for the store's pictures: its seas, a few rayed craters, a soft edge, and the halo a damp
night puts round it. Painted here, not photographed.  python3 tools/store/hold.py DIR  -> DIR/hold.png, udvar.png"""
import sys

import numpy as np
from PIL import Image
from scipy import ndimage as nd

N = 1024
r = np.random.default_rng(11)


def noise(s, seed):
    q = np.random.default_rng(seed)
    a = nd.gaussian_filter(q.standard_normal((N, N)), s)
    return a / a.std()


yy, xx = np.mgrid[0:N, 0:N]
x, y = (xx - N / 2) / (N * 0.47), (yy - N / 2) / (N * 0.47)
d = np.hypot(x, y)
# the seas: big rounded basins in the upper left half, running into each other
sea = np.zeros((N, N))
for cx, cy, s, a in ((-.32, -.42, .30, 1.0), (.08, -.30, .20, .9), (.28, -.10, .22, .95), (.46, .12, .15, .8), (.56, -.28, .13, .9), (-.60, -.05, .24, .75), (-.42, .22, .20, .7), (-.12, .28, .16, .55), (.30, .20, .12, .6)):
    sea = np.maximum(sea, a * np.exp(-(((x - cx) ** 2 + (y - cy) ** 2) / s ** 2) ** 1.6))
sea = np.clip(sea + 0.13 * noise(16, 1) * (sea > 0.08) + 0.05 * noise(5, 2) * (sea > 0.08), 0, 1)
sea = nd.gaussian_filter(sea, 2.5)
lum = 0.97 - 0.34 * sea + 0.018 * noise(3, 3) + 0.022 * noise(12, 4)
# craters: a bright rim, a darker floor; three with rays
for i in range(260):
    a, q = r.uniform(0, 2 * np.pi), np.sqrt(r.uniform(0, 1)) * 0.95
    cx, cy = np.cos(a) * q, np.sin(a) * q * 0.98 + 0.05
    s = 0.006 + 0.028 * r.random() ** 3
    e = np.hypot(x - cx, y - cy) / s
    lum += 0.07 * np.exp(-((e - 1) / 0.28) ** 2) - 0.05 * np.exp(-(e / 0.8) ** 4)
for cx, cy, s, n in ((-.10, .72, .030, 11), (-.24, -.02, .022, 9), (-.56, -.12, .016, 8)):
    dx, dy = x - cx, y - cy
    e = np.hypot(dx, dy)
    th = np.arctan2(dy, dx)
    ray = np.clip(np.cos(th * n + 1.7 * np.sin(th * 3)) - 0.55, 0, 1) * np.exp(-e / (s * 13)) * (e > s * 0.8)
    lum += 0.22 * ray + 0.16 * np.exp(-(e / s) ** 2)
lum *= 1.0 - 0.16 * np.clip(d, 0, 1) ** 5
col = np.dstack([lum * 1.00, lum * 0.955, lum * 0.845])
al = np.clip((1.0 - d) * N * 0.47 / 1.6, 0, 1)
Image.fromarray((np.dstack([np.clip(col, 0, 1), al]) * 255).astype(np.uint8)).save(sys.argv[1] + "/hold.png")
# the halo: tight and bright by the rim, then a wide faint ring
h = np.hypot((xx - N / 2) / (N / 2), (yy - N / 2) / (N / 2))
g = 0.85 * np.exp(-np.clip(h - 0.17, 0, 9) / 0.07) + 0.30 * np.exp(-np.clip(h - 0.17, 0, 9) / 0.26)
g *= np.clip((1 - h) / 0.25, 0, 1) ** 1.5
Image.fromarray((np.dstack([np.full((N, N), .80), np.full((N, N), .82), np.full((N, N), 1.0), np.clip(g, 0, 1)]) * 255).astype(np.uint8)).save(sys.argv[1] + "/udvar.png")
print("moon ok")
