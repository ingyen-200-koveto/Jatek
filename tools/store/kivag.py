"""Cuts a thing out of its background: the same picture rendered on black and on white (art.gd --clear=0 / 1).
Whatever is the same in both is solid.  python3 tools/store/kivag.py black.png white.png out.png [width]"""
import sys

import numpy as np
from PIL import Image
from scipy import ndimage as nd

b, w = [np.asarray(Image.open(p).convert("RGB")).astype(np.float32) / 255 for p in sys.argv[1:3]]
b0, w0 = b[:4, :4].mean((0, 1)), w[:4, :4].mean((0, 1))        # what the two backgrounds came out as
a = np.clip(1.0 - ((w - b) / (w0 - b0)).mean(2), 0, 1)
a = np.where(a > 0.97, 1.0, np.where(a < 0.02, 0.0, a))
col = np.where(a[..., None] > 0.02, (b - (1 - a[..., None]) * b0) / np.maximum(a[..., None], 0.02), 0)
# colour runs on a little under the edge, so that making it smaller leaves no dark fringe
solid = a > 0.9
i = nd.distance_transform_edt(~solid, return_distances=False, return_indices=True)
col = np.where(solid[..., None], col, col[i[0], i[1]])
pre = np.dstack([np.clip(col, 0, 1) * a[..., None], a])
im = [Image.fromarray(pre[..., k]) for k in range(4)]
W = int(sys.argv[4]) if len(sys.argv) > 4 else b.shape[1]
H = round(b.shape[0] * W / b.shape[1])
pre = np.dstack([np.asarray(q.resize((W, H), Image.LANCZOS)) for q in im])
al = np.clip(pre[..., 3:], 0, 1)
out = np.dstack([np.clip(pre[..., :3] / np.maximum(al, 1e-3), 0, 1), al])
r = Image.fromarray((out * 255 + 0.5).astype(np.uint8), "RGBA")
r.save(sys.argv[3])
print(sys.argv[3], r.size, "solid part", r.getchannel("A").point(lambda v: 255 if v > 8 else 0).getbbox())
