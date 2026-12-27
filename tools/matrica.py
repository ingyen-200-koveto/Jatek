#!/usr/bin/env python3
"""The repo man's sticker, REPOSSESSED: a printed form filled in by hand, with his stamp and his name.

  python3 tools/matrica.py       writes assets/textures/matrica.png
"""
import math
import os

import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont
from scipy import ndimage as nd

from lettering import noise, spline

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
W, H, K = 1024, 384, 2                 # K: drawn twice as large, then made smaller
BOLD = "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf"
PLAIN = "/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf"
RED = (176, 26, 22)
INK = (40, 38, 44)


def text(d, im, xy, s, size, col, squeeze=1.0, font=BOLD, anchor="mm"):
    """Letters pressed narrower than the font has them."""
    f = ImageFont.truetype(font, int(size * K))
    b = f.getbbox(s)
    t = Image.new("L", (b[2] + 8, int(size * K * 1.5)), 0)
    ImageDraw.Draw(t).text((4, size * K * 0.75), s, font=f, fill=255, anchor="lm")
    t = t.resize((max(1, int(t.width * squeeze)), t.height), Image.LANCZOS)
    x, y = xy[0] * K, xy[1] * K
    x -= {"l": 0, "m": t.width / 2, "r": t.width}[anchor[0]]
    im.paste(Image.new("RGB", t.size, col), (int(x), int(y - t.height / 2)), t)
    return t.width / K


def stroke(d, pts, r, col):
    P = spline(pts, 90 * len(pts))
    for i, (x, y) in enumerate(P):
        t = i / (len(P) - 1)
        q = r * K * (0.75 + 0.45 * math.sin(t * math.pi * 3.1 + 0.6) ** 2)
        d.ellipse([x * K - q, y * K - q, x * K + q, y * K + q], fill=col)


def main():
    im = Image.new("RGB", (W * K, H * K), (240, 236, 222))
    d = ImageDraw.Draw(im)
    rect = lambda a, b, c, e, w, col: d.rectangle([a * K, b * K, c * K, e * K], outline=col, width=int(w * K))
    # the slanting red bars at both ends
    for x0, x1 in ((0, 74), (W - 74, W)):
        for i in range(-10, 14):
            y = i * 52
            d.polygon([(x0 * K, y * K), (x1 * K, (y - 74) * K), (x1 * K, (y - 48) * K), (x0 * K, (y + 26) * K)], fill=RED)
    d.rectangle([74 * K, 0, 80 * K, H * K], fill=(240, 236, 222))
    d.rectangle([(W - 80) * K, 0, (W - 74) * K, H * K], fill=(240, 236, 222))
    rect(94, 18, W - 94, H - 18, 6, RED)
    rect(106, 30, W - 106, H - 30, 2, RED)
    text(d, im, (W / 2, 58), "SNAIL HOLLOW SAVINGS & LOAN", 23, INK, 0.92)
    text(d, im, (W / 2, 148), "REPOSSESSED", 132, RED, 0.72)
    # what is filled in by hand
    y = 252
    for x, w, s in ((130, 200, "Case no.:"), (378, 178, "Item:")):
        ww = text(d, im, (x, y), s, 19, INK, 0.92, PLAIN, "lm")
        d.line([((x + ww + 6) * K, (y + 11) * K), ((x + w + 20) * K, (y + 11) * K)], fill=(120, 116, 116), width=K)
    text(d, im, (130, 306), "Do not remove this sticker. Do not chew on it. (This goes for snails too!)", 17, INK, 0.86, PLAIN, "lm")
    text(d, im, (130, 334), "To buy it back, see Mr. E. Pruitt, any night after seven.", 17, INK, 0.86, PLAIN, "lm")
    pen = (34, 52, 138)
    # "87/36" and a scrawl for what it is
    for s in ([(238, 238), (232, 246), (242, 252), (233, 262), (226, 254), (240, 246), (238, 238)], [(252, 240), (268, 239), (258, 264)], [(284, 234), (274, 268)],
              [(292, 241), (304, 238), (298, 250), (308, 256), (292, 263)], [(326, 236), (314, 254), (322, 264), (330, 256), (316, 253)]):
        stroke(d, s, 1.7, pen)
    stroke(d, [(448, 258), (456, 240), (462, 260), (472, 246), (480, 260), (488, 248), (500, 258), (512, 236), (510, 262), (524, 250), (536, 260), (548, 250), (566, 256)], 1.7, pen)
    # his stamp: a snail behind bars, his name round it
    layer = Image.new("L", im.size, 0)
    s = ImageDraw.Draw(layer)
    cx, cy, R = 716 * K, 268 * K, 84 * K
    for r, w in ((R, 5), (R - 10 * K, 2), (R - 32 * K, 3)):
        s.ellipse([cx - r, cy - r, cx + r, cy + r], outline=255, width=w * K)
    f = ImageFont.truetype(BOLD, 17 * K)
    words = "ELMER PRUITT · REPO MAN · "
    for i, ch in enumerate(words):
        a = -math.pi / 2 + math.tau * i / len(words)
        t = Image.new("L", (30 * K, 30 * K), 0)
        ImageDraw.Draw(t).text((15 * K, 15 * K), ch, font=f, fill=255, anchor="mm")
        t = t.rotate(-math.degrees(a) - 90, Image.BICUBIC)
        q = R - 21 * K
        layer.paste(255, (int(cx + q * math.cos(a) - 15 * K), int(cy + q * math.sin(a) - 15 * K)), t)
    sp = [(cx - 4 * K + (3 + 2.55 * u) * K * math.cos(u), cy - 6 * K + (3 + 2.55 * u) * K * math.sin(u)) for u in np.linspace(0, 9.6, 120)]
    s.line(sp, fill=255, width=4 * K, joint="curve")
    s.line([(cx - 36 * K, cy + 24 * K), (cx + 28 * K, cy + 24 * K), (cx + 38 * K, cy + 8 * K), (cx + 40 * K, cy - 8 * K)], fill=255, width=6 * K, joint="curve")
    for i in range(-2, 3):
        s.line([(cx + i * 17 * K, cy - 44 * K), (cx + i * 17 * K, cy + 44 * K)], fill=255, width=2 * K)
    layer = layer.rotate(11, Image.BICUBIC, center=(cx, cy))
    m = np.asarray(layer, float) / 255
    n = noise((H * K // 2, W * K // 2), 5, 4)
    n = np.asarray(Image.fromarray(n.astype(np.float32)).resize((W * K, H * K)))
    m *= np.clip(0.80 + 0.32 * n, 0.12, 0.92)      # the ink did not take everywhere
    a = np.asarray(im, float) / 255
    a = a * (1 - m[..., None]) + a * np.array([0.42, 0.24, 0.62]) * m[..., None]
    im = Image.fromarray((np.clip(a, 0, 1) * 255).astype(np.uint8))
    d = ImageDraw.Draw(im)
    # and he has signed it across the stamp
    stroke(d, [(792, 300), (806, 250), (818, 318), (842, 232), (838, 316), (850, 284), (858, 300), (868, 284), (872, 300), (880, 262), (882, 322), (874, 342), (892, 300), (906, 268), (900, 306), (914, 292)], 2.2, pen)
    stroke(d, [(784, 334), (840, 326), (918, 316)], 1.6, pen)
    # paper: fibres, two creases, dirty corners
    a = np.asarray(im.resize((W, H), Image.LANCZOS), float) / 255
    g = 1.0 + 0.012 * noise((H, W), 1.0, 1) + 0.016 * noise((H, W), 18, 2)
    yy, xx = np.mgrid[0:H, 0:W].astype(float)
    for x0, sl, s0 in ((340, 0.35, 1), (668, -0.22, -1)):
        u = xx - x0 - (yy - H / 2) * sl + 3 * noise((H, W), 12, 7)
        g += s0 * (0.10 * np.exp(-(u / 2.0) ** 2) - 0.07 * np.exp(-((u - 4) / 3.5) ** 2))
    edge = np.minimum(np.minimum(xx, W - xx), np.minimum(yy, H - yy))
    dirt = np.clip(1 - edge / 26, 0, 1) * np.clip(0.5 + 0.6 * noise((H, W), 9, 5), 0, 1)
    a = a * g[..., None] * (1 - 0.30 * dirt[..., None] * np.array([0.8, 1.0, 1.25]))
    Image.fromarray((np.clip(a, 0, 1) * 255).astype(np.uint8)).save(os.path.join(ROOT, "assets/textures/matrica.png"), optimize=True)


if __name__ == "__main__":
    main()
