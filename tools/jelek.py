#!/usr/bin/env python3
"""The painted signs of what the team has built later: the snail ranch, the pumpkin patch, the water tower and the
radio station, all on one sheet.

  python3 tools/jelek.py      writes assets/textures/jelek.png and tools/blender/jelek.json

Clear where there is nothing: the material cuts it out (scripts/gear.gd, "jelek").
"""
import json
import math
import os

import numpy as np
from PIL import Image, ImageDraw, ImageFont
from scipy import ndimage as nd

from kocsi_kepek import fill_under
from lettering import ROOT, TAU, TEX, brushed, noise, snail, spline

W, H = 2048, 1024
SERIF = "/usr/share/fonts/truetype/dejavu/DejaVuSerif-Bold.ttf"
SANS = "/usr/share/fonts/truetype/liberation/LiberationSans-Bold.ttf"
CREAM, BARN, INK = (236, 222, 184), (122, 34, 24), (38, 32, 30)
NAVY, ORANGE = (32, 50, 84), (226, 116, 30)


def letters(text, h, face, narrow, spacing):
    """Capitals h pixels high, pressed narrower: a mask cut close round them."""
    f = ImageFont.truetype(face, int(round(h / (0.729 if "DejaVu" in face else 0.716))))
    x, places = 0.0, []
    for c in text:
        places.append(x)
        x += f.getlength(c) + spacing / narrow
    m = Image.new("L", (int(x + 2 * h), int(h * 2)), 0)
    d = ImageDraw.Draw(m)
    for c, a in zip(text, places):
        d.text((h + a, h * 1.5), c, font=f, fill=255, anchor="ls")
    m = m.crop(m.getbbox())
    return m.resize((max(1, int(m.width * narrow)), m.height), Image.LANCZOS)


def wood_type(lines, size, h_letter, seed, ink, shade=None, face=SERIF, narrow=0.72, spacing=3, step=1.45, weather=1.0, bow=0.0, snails=None, snail_ink=None):
    """Lines of broad-footed letters as a sign painter lays them out: a drop shade, the brush, the weather at them.
    bow: how far the line rises in its middle, in letter heights."""
    w, h = size
    ss = 3
    M = Image.new("L", (w * ss, h * ss), 0)
    for i, t in enumerate(lines):
        t, hh = t if isinstance(t, tuple) else (t, h_letter)
        m = letters(t, hh * ss, face, narrow, spacing * ss)
        assert m.width <= w * ss, (t, m.width / ss, w)
        y = h * ss / 2 + (i - (len(lines) - 1) / 2) * step * h_letter * ss
        M.paste(m, (int((w * ss - m.width) / 2), int(y - m.height / 2)))
    L = np.asarray(M, float) / 255
    yy, xx = np.mgrid[0:h * ss, 0:w * ss]
    lift = bow * h_letter * ss * (1 - ((xx / (w * ss) - 0.5) * 2) ** 2)
    wav = lambda s: noise((h * ss, w * ss), 0.20 * h_letter * ss, seed + s) * 0.0085 * h_letter * ss
    L = nd.map_coordinates(L, [yy + lift - bow * h_letter * ss * 0.5 + wav(1), xx + wav(2)], order=1, mode="constant")
    col = np.zeros((h * ss, w * ss, 3))
    al = np.zeros_like(L)
    if shade is not None:
        sh = np.zeros_like(L)
        for k in range(1, int(0.075 * h_letter * ss) + 1):
            sh = np.maximum(sh, nd.shift(L, (k, k * 0.85), order=0))
        col[:] = np.array(shade) / 255
        al = np.maximum(al, sh * 0.95)
    f = np.array(ink) / 255
    col = col * (1 - L[..., None]) + f * L[..., None]
    al = np.maximum(al, L)
    if snails:
        pic = Image.new("RGBA", (w * ss, h * ss), (0, 0, 0, 0))
        d = ImageDraw.Draw(pic)
        a, b, c = snail_ink or ((128, 88, 50, 255), (178, 108, 48, 255), (84, 42, 24, 255))
        for cx, cy, s, flip in snails:
            snail(d, cx * w * ss, cy * h * ss, s * h * ss, flip, a, b, c)
        P = np.asarray(pic, float) / 255
        col = col * (1 - P[..., 3:]) + P[..., :3] * P[..., 3:]
        al = np.maximum(al, P[..., 3])
    streak = nd.gaussian_filter1d(noise((h * ss, w * ss), 1.1, seed + 3), 22 * ss, axis=1)
    streak /= streak.std()
    col *= np.clip(1 + 0.055 * streak + 0.05 * noise((h * ss, w * ss), 40, seed + 4), 0.75, 1.25)[..., None]
    gone = 0.55 * noise((h * ss, w * ss), 2.2 * ss, seed + 5) + 0.62 * noise((h * ss, w * ss), 30, seed + 6) + 0.45 * streak
    al = al * (1 - weather * np.clip((gone - 1.55) * 3.0, 0, 1))
    out = np.dstack([np.clip(col, 0, 1), np.clip(al, 0, 1)])
    return Image.fromarray((out * 255).astype(np.uint8), "RGBA").resize((w, h), Image.BOX)


def board(w, h, tone, seed):
    """A little painted board, its paint dry and worn at the edges."""
    a = np.ones((h, w, 3)) * np.array(tone) / 255
    a *= (1 + 0.035 * nd.gaussian_filter1d(noise((h, w), 1.0, seed), 14, axis=1) * 6 + 0.035 * noise((h, w), 22, seed + 1))[..., None]
    yy, xx = np.mgrid[0:h, 0:w]
    e = np.minimum(np.minimum(xx, w - 1 - xx), np.minimum(yy, h - 1 - yy))
    k = np.clip((4.5 + 3.0 * noise((h, w), 5, seed + 2) - e) / 3.0, 0, 1)
    a = a * (1 - k[..., None]) + np.array((0.42, 0.33, 0.24)) * k[..., None]
    return a


def laid(a, mask, col, soft=0.0):
    m = np.asarray(mask, float)[..., None] / 255 * (1 - soft)
    return a * (1 - m) + np.array(col) / 255 * m


def marker_ranch(w, h, seed=61):
    """A snail in front of its little red barn: what will stand here one day."""
    ss = 3
    a = board(w, h, (236, 224, 192), seed)

    def lay(fn, col):
        nonlocal a
        m = Image.new("L", (w * ss, h * ss), 0)
        fn(ImageDraw.Draw(m), lambda pts: [(x * w * ss, y * h * ss) for x, y in pts])
        a = laid(a, m.resize((w, h), Image.LANCZOS), col, 0.05)
    lay(lambda d, q: d.polygon(q([(0.08, 0.80), (0.08, 0.44), (0.13, 0.27), (0.27, 0.15), (0.41, 0.27), (0.46, 0.44), (0.46, 0.80)]), fill=255), (150, 40, 28))
    lay(lambda d, q: d.line(q([(0.05, 0.47), (0.115, 0.255), (0.27, 0.115), (0.425, 0.255), (0.49, 0.47)]), fill=255, width=int(0.022 * w * ss), joint="curve"), (60, 48, 42))
    lay(lambda d, q: [d.rectangle(q([(0.17, 0.47), (0.37, 0.80)]), outline=255, width=int(0.016 * w * ss)), d.line(q([(0.17, 0.47), (0.37, 0.80)]), fill=255, width=int(0.014 * w * ss)), d.line(q([(0.37, 0.47), (0.17, 0.80)]), fill=255, width=int(0.014 * w * ss))], (240, 232, 210))
    pic = Image.new("RGBA", (w * ss, h * ss), (0, 0, 0, 0))
    snail(ImageDraw.Draw(pic), 0.66 * w * ss, 0.63 * h * ss, 0.34 * h * ss, False, (150, 112, 66, 255), (196, 126, 58, 255), (84, 42, 24, 255))
    P = np.asarray(pic.resize((w, h), Image.LANCZOS), float) / 255
    a = a * (1 - P[..., 3:]) + P[..., :3] * P[..., 3:]
    lay(lambda d, q: d.line(q([(0.04, 0.845), (0.30, 0.830), (0.62, 0.850), (0.96, 0.835)]), fill=255, width=int(0.016 * w * ss)), (92, 110, 52))
    return solid(a)


def marker_pumpkin(w, h, seed=67):
    ss = 3
    a = board(w, h, (236, 224, 192), seed)

    def lay(fn, col):
        nonlocal a
        m = Image.new("L", (w * ss, h * ss), 0)
        fn(ImageDraw.Draw(m), w * ss, h * ss)
        a = laid(a, m.resize((w, h), Image.LANCZOS), col, 0.05)

    def rib(k, tone):
        lay(lambda d, w_, h_: d.ellipse((w_ * 0.5 + k * 0.105 * w_ - 0.115 * w_, 0.335 * h_ + abs(k) * 0.018 * h_, w_ * 0.5 + k * 0.105 * w_ + 0.115 * w_, 0.845 * h_ - abs(k) * 0.012 * h_), fill=255), tone)
    for k, t in ((-2, (196, 92, 24)), (2, (196, 92, 24)), (-1, (214, 106, 28)), (1, (214, 106, 28)), (0, (230, 122, 36))):
        rib(k, t)
    lay(lambda d, w_, h_: [d.arc((w_ * (0.5 + k * 0.095 - 0.06), 0.36 * h_, w_ * (0.5 + k * 0.095 + 0.06), 0.83 * h_), 110 if k < 0 else -70, 250 if k < 0 else 70, fill=255, width=int(0.008 * w_)) for k in (-1.4, -0.6, 0.6, 1.4)], (150, 66, 18))
    lay(lambda d, w_, h_: d.line([(w_ * x, h_ * y) for x, y in ((0.50, 0.36), (0.505, 0.27), (0.54, 0.20))], fill=255, width=int(0.030 * w_), joint="curve"), (84, 104, 44))
    lay(lambda d, w_, h_: d.line([(w_ * x, h_ * y) for x, y in spline([(0.52, 0.31), (0.62, 0.25), (0.72, 0.33), (0.79, 0.25), (0.75, 0.18), (0.71, 0.24)], 40)], fill=255, width=int(0.011 * w_), joint="curve"), (84, 104, 44))
    lay(lambda d, w_, h_: d.polygon([(w_ * x, h_ * y) for x, y in ((0.47, 0.34), (0.38, 0.24), (0.36, 0.15), (0.27, 0.17), (0.19, 0.12), (0.20, 0.24), (0.14, 0.31), (0.24, 0.35), (0.30, 0.42), (0.37, 0.35))], fill=255), (104, 128, 52))
    return solid(a)


def solid(a):
    h, w = a.shape[:2]
    return Image.fromarray((np.dstack([np.clip(a, 0, 1), np.ones((h, w))]) * 255).astype(np.uint8), "RGBA")


def brand(n, seed=71):
    """The ranch's brand, burnt into the wood: a shell in a ring."""
    ss = 4
    m = Image.new("L", (n * ss, n * ss), 0)
    d = ImageDraw.Draw(m)
    c, w = n * ss / 2, 0.062 * n * ss
    d.ellipse((c - 0.46 * n * ss, c - 0.46 * n * ss, c + 0.46 * n * ss, c + 0.46 * n * ss), outline=255, width=int(w))
    P = [(c + math.cos(t) * r * n * ss - 0.01 * n * ss, c + math.sin(t) * r * n * ss) for t, r in ((t, 0.018 + 0.285 * (t / (2.6 * TAU)) ** 1.15) for t in np.linspace(0, 2.6 * TAU, 160))]
    d.line(P, fill=255, width=int(w), joint="curve")
    for q in (P[-1], P[0]):
        d.ellipse((q[0] - w / 2, q[1] - w / 2, q[0] + w / 2, q[1] + w / 2), fill=255)
    L = np.asarray(m.resize((n, n), Image.LANCZOS), float) / 255
    edge = nd.gaussian_filter(L, 2.4)
    col = np.array((44, 26, 16)) / 255 * (1 + 0.20 * noise((n, n), 5, seed))[..., None]
    out = np.dstack([np.clip(col, 0, 1), np.clip(L * (0.95 + 0.10 * noise((n, n), 9, seed + 1)) + 0.30 * edge, 0, 1)])
    return Image.fromarray((out * 255).astype(np.uint8), "RGBA")


def lit(text, w, h, h_letter, seed):
    """A box with a red glass front, white letters in it."""
    ss = 3
    im = Image.new("RGBA", (w * ss, h * ss), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    d.rounded_rectangle((0, 0, w * ss - 1, h * ss - 1), 12 * ss, fill=(150, 22, 14, 255))
    d.rounded_rectangle((7 * ss, 7 * ss, (w - 7) * ss, (h - 7) * ss), 8 * ss, outline=(250, 226, 196, 255), width=3 * ss)
    m = letters(text, h_letter * ss, SANS, 0.86, 4 * ss)
    im.paste((255, 240, 214, 255), (int((w * ss - m.width) / 2), int((h * ss - m.height) / 2)), m)
    return im.resize((w, h), Image.LANCZOS)


def on_tank(w, h, seed=83):
    """The town's own snail, painted twice as high as a man, looking the way of the road."""
    ss = 3
    pic = Image.new("RGBA", (w * ss, h * ss), (0, 0, 0, 0))
    d = ImageDraw.Draw(pic)
    s = h * ss
    body, shell, line = (206, 164, 104, 255), (184, 92, 40, 255), (74, 36, 22, 255)
    at = lambda x, y: (w * ss * 0.445 + x * s, s * (0.955 - y))
    # the foot along the ground, the neck up, the head and its two horns; an outline round everything
    back = spline([(-0.62, 0.012), (-0.44, 0.080), (-0.10, 0.105), (0.22, 0.110), (0.38, 0.170), (0.47, 0.330), (0.545, 0.455)], 60)
    belly = spline([(0.665, 0.425), (0.680, 0.330), (0.610, 0.150), (0.440, 0.018), (0.10, 0.000), (-0.62, 0.000)], 60)
    head = [(0.605 + 0.078 * math.cos(t), 0.440 + 0.062 * math.sin(t)) for t in np.linspace(math.pi * 0.95, -0.25, 24)]
    foot = [tuple(p) for p in back] + head + [tuple(p) for p in belly]

    def horn(pts, r, col):
        P = [at(x, y) for x, y in spline(pts, 60)]
        for i, (x, y) in enumerate(P):
            q = r * s * (1 - 0.35 * i / 59)
            d.ellipse((x - q, y - q, x + q, y + q), fill=col)
        x, y = P[-1]
        q = r * s * 1.55
        d.ellipse((x - q, y - q, x + q, y + q), fill=col)
    horns = (((0.590, 0.470), (0.600, 0.620), (0.570, 0.740)), ((0.650, 0.460), (0.700, 0.590), (0.745, 0.690)))
    e = 0.014
    for g_, col in ((e, line), (0.0, body)):
        for h_ in horns:
            horn(h_, 0.0185 + g_, col)
        P = [at(x, y) for x, y in foot]
        d.polygon(P, fill=col)
        if g_:
            d.line(P + P[:1], fill=col, width=int(2 * g_ * s), joint="curve")
    c, R = (-0.075, 0.405), 0.335
    for r, col in ((R + e, line), (R, shell)):
        x, y = at(*c)
        d.ellipse((x - r * s, y - r * s, x + r * s, y + r * s), fill=col)
    n = 900
    P = []
    for i in range(n):
        t = 2.45 * TAU * (i / (n - 1))
        r = R * (0.03 + 0.90 * (i / (n - 1)) ** 1.05)
        P.append((at(c[0] + math.cos(t - 0.75) * r, c[1] + math.sin(t - 0.75) * r), s * (0.013 + 0.017 * i / (n - 1))))
    for (x, y), q in P:
        d.ellipse((x - q, y - q, x + q, y + q), fill=line)
    a = np.asarray(pic.resize((w, h), Image.LANCZOS), float) / 255
    gone = 0.6 * noise((h, w), 3, seed) + 0.6 * noise((h, w), 34, seed + 1)
    a[..., :3] *= (1 + 0.05 * noise((h, w), 30, seed + 2))[..., None]
    a[..., 3] *= 1 - np.clip((gone - 1.6) * 3, 0, 1)
    return Image.fromarray((np.clip(a, 0, 1) * 255).astype(np.uint8), "RGBA")


def main():
    parts = {
        "ranch": wood_type(["SNAIL RANCH"], (1200, 190), 116, 5, CREAM, BARN, narrow=0.70, spacing=7),
        "belyeg": brand(168),
        "tok": brushed("PUMPKINS", (640, 132), ORANGE, (24, 30, 18), 84, 7, tight=0.05),
        "karo_ranch": marker_ranch(300, 200), "karo_tok": marker_pumpkin(300, 200),
        "torony_a": wood_type(["SNAIL"], (600, 200), 150, 9, NAVY, None, SANS, 0.80, 9, weather=0.6),
        "torony_b": wood_type(["HOLLOW"], (820, 200), 150, 10, NAVY, None, SANS, 0.80, 9, weather=0.6),
        # and what the rust had left of them
        "regi_a": wood_type(["SNAIL"], (450, 150), 112, 23, (74, 66, 66), None, SANS, 0.80, 7, weather=2.6),
        "regi_b": wood_type(["HOLLOW"], (615, 150), 112, 24, (74, 66, 66), None, SANS, 0.80, 7, weather=2.6),
        "torony_al": wood_type(["HOME OF THE SNAIL FESTIVAL"], (1160, 74), 46, 11, BARN, None, SANS, 0.86, 6, weather=0.6),
        "torony_csiga": on_tank(660, 420),
        "radio": wood_type(["W-SLOW"], (820, 210), 158, 13, (184, 40, 26), (40, 26, 22), SANS, 0.78, 8, weather=0.5),
        "radio_szam": wood_type(["88.8 FM"], (430, 120), 84, 15, CREAM, None, SANS, 0.86, 5, weather=0.5),
        "radio_al": wood_type(["THE SLOWEST STATION IN THE VALLEY"], (1180, 66), 38, 17, CREAM, None, SANS, 0.86, 5, weather=0.5),
        "adas": lit("ON AIR", 260, 96, 48, 19),
        "ne_mass": wood_type(["NO CLIMBING", ("(SNAILS EXEMPT)", 24)], (300, 110), 34, 21, INK, None, SANS, 0.80, 2, 1.40, 0.4),
    }
    sheet = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    where = {"_": [W, H]}
    free = [(0, 0, W, H)]                          # each into the free corner that fits it best, the largest first
    for n, im in sorted(parts.items(), key=lambda q: -q[1].width * q[1].height):
        im = fill_under(im)
        w, h = im.size
        bw, bh = min(w + 8, W), min(h + 8, H)
        fit = [(min(fw - bw, fh - bh), fy, fx) for fx, fy, fw, fh in free if bw <= fw and bh <= fh]
        assert fit, "no room for " + n
        _, y, x = min(fit)
        sheet.paste(im, (x, y))
        where[n] = [x, y, w, h]
        cut = []
        for fx, fy, fw, fh in free:
            if x >= fx + fw or x + bw <= fx or y >= fy + fh or y + bh <= fy:
                cut.append((fx, fy, fw, fh))
                continue
            for r in ((fx, fy, x - fx, fh), (x + bw, fy, fx + fw - x - bw, fh), (fx, fy, fw, y - fy), (fx, y + bh, fw, fy + fh - y - bh)):
                if r[2] > 0 and r[3] > 0:
                    cut.append(r)
        free = [a for a in cut if not any(a != b and a[0] >= b[0] and a[1] >= b[1] and a[0] + a[2] <= b[0] + b[2] and a[1] + a[3] <= b[1] + b[3] for b in cut)]
    sheet.save(os.path.join(TEX, "jelek.png"), optimize=True)
    json.dump(where, open(os.path.join(ROOT, "tools/blender/jelek.json"), "w"), indent=0)
    print("jelek.png", len(where) - 1, "pieces")


if __name__ == "__main__":
    main()
