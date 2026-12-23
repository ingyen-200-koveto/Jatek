#!/usr/bin/env python3
"""Everything on paper that hangs on the walls: the school chart of the Roman snail, old photographs,
a calendar, postcards, the enamel house rules, number plates, a festival poster, a chalk board.

  python3 tools/drawings.py [name ...]    writes assets/textures/kepek.png and tools/blender/kepek.json

The figures come from pictures of the game's own snails and people (tools/kepforras/*.png), redrawn
here as line engravings and old prints."""
import json
import math
import os
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFont
from scipy import ndimage as nd

from lettering import noise, sign, spline

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
TEX = os.path.join(ROOT, "assets/textures")
SRC = os.path.join(ROOT, "tools/kepforras")
SIZE = 2048
WHERE = {
    "tabla": (0, 0, 800, 1120), "plakat": (808, 0, 480, 680), "foto": (1296, 0, 640, 480), "hazirend": (808, 688, 480, 340),
    "foto87": (1296, 488, 480, 640), "recept": (1784, 488, 256, 380), "kepeslap2": (1784, 876, 256, 170), "naptar": (0, 1136, 320, 480),
    "kreta": (328, 1136, 480, 640), "kepeslap": (816, 1136, 384, 256), "rendszam": (816, 1400, 464, 100), "rendszam2": (816, 1508, 464, 100),
    "festmeny": (1288, 1136, 640, 480), "cimke": (816, 1616, 464, 160),
    "szallok": (0, 1784, 1024, 128), "kerti": (1032, 1784, 768, 128),
}
F = "/usr/share/fonts/truetype/"
SERIF, SERIF_B, SERIF_I = F + "liberation/LiberationSerif-Regular.ttf", F + "liberation/LiberationSerif-Bold.ttf", F + "liberation/LiberationSerif-Italic.ttf"
HAND = F + "freefont/FreeSerifItalic.ttf"
ROUND = os.path.join(ROOT, "assets/fonts/Fredoka.ttf")


def font(path, size, wght=None):
    f = ImageFont.truetype(path, int(size))
    if wght:
        try:
            f.set_variation_by_axes([wght, 100] if "Fredoka" in path else [wght])
        except Exception:
            pass
    return f


def arr(im):
    return np.asarray(im, float) / 255


def img(a):
    return Image.fromarray((np.clip(a, 0, 1) * 255 + 0.5).astype(np.uint8))


def smooth(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def paper(w, h, seed, tone=(0.90, 0.84, 0.70), old=1.0, folds=()):
    """Old paper: fibres, foxing, darker edges, the folds it was kept in."""
    a = np.ones((h, w, 3)) * np.array(tone)
    a *= (1 + 0.012 * noise((h, w), 0.8, seed) + 0.020 * noise((h, w), 26, seed + 1))[..., None]
    yy, xx = np.mgrid[0:h, 0:w]
    e = np.minimum(np.minimum(xx, w - 1 - xx), np.minimum(yy, h - 1 - yy)) / min(w, h)
    d = np.exp(-e / 0.035) * (0.30 + 0.12 * noise((h, w), 18, seed + 2)) + 0.10 * np.exp(-e / 0.16)
    a *= 1 - old * d[..., None] * np.array([0.45, 0.62, 0.95])
    fox = smooth(2.2, 3.4, noise((h, w), min(w, h) / 160, seed + 3)) * 0.30 + smooth(1.6, 2.8, noise((h, w), min(w, h) / 40, seed + 4)) * 0.16
    a *= 1 - old * fox[..., None] * np.array([0.35, 0.60, 0.90])
    for kind, at in folds:
        q = (xx / w if kind == "v" else yy / h) - at + 0.0012 * noise((h, w), 30, seed + 7)
        k = np.exp(-(q * (w if kind == "v" else h) / 1.6) ** 2)
        s = np.exp(-np.abs(q) * 28) * np.sign(q)
        a *= (1 - 0.13 * k * (1 + 0.5 * noise((h, w), 3, seed + 8)) + 0.020 * s)[..., None]
    return a


def ink(a, mask, col, k=1.0):
    """Prints a colour through a mask: thin inks darken the paper like a glaze."""
    m = np.clip(mask * k, 0, 1)[..., None]
    return a * (1 - m) + a * np.array(col) * m * 0.55 + np.array(col) * m * 0.45


def text_mask(w, h, items):
    """items: (x, y, text, font, anchor[, spacing])"""
    m = Image.new("L", (w, h), 0)
    d = ImageDraw.Draw(m)
    for it in items:
        x, y, t, f, an = it[:5]
        sp = it[5] if len(it) > 5 else 0
        if sp:
            ws = [f.getlength(c) + sp for c in t]
            x0 = x - (sum(ws) - sp) / 2 if an[0] == "m" else x
            for c, q in zip(t, ws):
                d.text((x0, y), c, font=f, fill=255, anchor="l" + an[1])
                x0 += q
        else:
            d.text((x, y), t, font=f, fill=255, anchor=an)
    return arr(m)


def figure(name, width, pad=20, trim=0):
    """A cut-out of a picture taken against plain grey: colours, how much is there, scaled to `width`."""
    im = Image.open(os.path.join(SRC, name)).convert("RGB")
    a = arr(im)
    bg = a[4, 4]
    d = np.abs(a - bg).max(axis=2)
    m = nd.binary_fill_holes(nd.binary_closing(d > 0.035, iterations=2))
    lab, n = nd.label(m)
    if n > 1:
        big = np.argmax(nd.sum(m, lab, range(1, n + 1))) + 1
        m = lab == big
    if trim:                                 # a coloured background shows in the outermost pixels
        m = nd.binary_erosion(m, iterations=trim)
        near = nd.distance_transform_edt(~m, return_distances=False, return_indices=True)
        a = a[near[0], near[1]]
        im = img(a)
    ys, xs = np.where(m)
    box = (xs.min() - 6, ys.min() - 6, xs.max() + 7, ys.max() + 7)
    k = (width - 2 * pad) / (box[2] - box[0])
    size = (int((box[2] - box[0]) * k), int((box[3] - box[1]) * k))
    c = arr(im.crop(box).resize(size, Image.LANCZOS))
    q = arr(Image.fromarray((m * 255).astype(np.uint8)).crop(box).resize(size, Image.LANCZOS))
    c = np.pad(c, ((pad, pad), (pad, pad), (0, 0)), mode="edge")
    return c, np.pad(q, pad)


def engrave(c, m, pitch=7.0, seed=1, angle=0.5, dark=1.0, lift=0.0):
    """The figure as an engraver would cut it: lines that swell where it is dark and bend with the
    form, a second set across them in the deep shadows, and an outline."""
    h, w = m.shape
    L = c @ np.array([0.30, 0.59, 0.11])
    inside = m > 0.5
    lo, hi = np.percentile(L[inside], [2, 98])
    q = np.clip((L - lo) / (hi - lo), 0, 1)
    q = np.where(inside, q, 1.0)
    # the light falls from the upper left; the far side is given more shade than the picture has
    dist = nd.distance_transform_edt(inside)
    round_ = np.exp(-dist / (0.045 * w))
    yy, xx = np.mgrid[0:h, 0:w]
    side = np.clip((xx / w - 0.25) * 0.7 + (yy / h - 0.25) * 1.1, 0, 1)
    D = np.clip((1 - q) ** 1.15 * 0.95 + 0.50 * round_ * side - lift, 0, 1) * dark
    soft = nd.gaussian_filter(np.where(inside, q, 0.6), 0.010 * w)
    wob = noise((h, w), 30, seed) * 0.35
    out = np.zeros((h, w))
    for i, (an, thr, bend) in enumerate(((angle, 0.06, 5.0), (angle + 1.05, 0.46, 3.5), (angle + 2.1, 0.72, 2.0))):
        ph = (xx * math.cos(an) + yy * math.sin(an)) / pitch + soft * bend + wob
        t = np.abs((ph % 1) - 0.5) * 2                              # 0 in the middle of a line
        width = np.clip((D - thr) / (1 - thr), 0, 1) ** 0.85 * 0.92
        aa = 1.6 / pitch
        out = np.maximum(out, smooth(width + aa, width - aa * 0.2, t) * (width > 0.03))
    # contours: the outline and wherever the form turns sharply
    edge = nd.gaussian_filter(m, 1.0)
    line = smooth(3.2, 1.4, np.abs(nd.distance_transform_edt(inside) - 1.6)) * inside
    g = nd.gaussian_gradient_magnitude(np.where(inside, q, 0.7), 2.2)
    inner = smooth(0.030, 0.075, g) * smooth(3, 9, dist)
    out = np.maximum(out, np.maximum(line * (0.75 + 0.25 * side), inner * 0.8))
    return np.clip(out * edge, 0, 1)


def paste(a, layer_fn, c, m, x, y):
    """Works on the part of picture `a` under a figure at x, y."""
    h, w = m.shape
    a[y:y + h, x:x + w] = layer_fn(a[y:y + h, x:x + w])


def tinted(a, c, m, k=0.55, warm=(1.04, 1.0, 0.92), off=(3, -2)):
    """Hand colouring: thin washes that don't quite meet the lines."""
    cc = nd.gaussian_filter(c, (3, 3, 0)) * np.array(warm)
    mm = nd.shift(nd.gaussian_filter(m, 1.5), off, order=1)
    cc = nd.shift(cc, (off[0], off[1], 0), order=1, mode="nearest")
    lum = cc @ np.array([0.30, 0.59, 0.11])
    cc = np.clip(cc / np.maximum(lum[..., None], 0.05) * (0.45 + 0.55 * lum[..., None]) * 1.08, 0, 1)
    blot = np.clip(1 + 0.10 * noise(m.shape, 14, 77), 0.7, 1.3)
    q = (mm * k * blot)[..., None]
    return a * (1 - q) + a * cc * q


def pen_line(d, pts, w, fill=255):
    P = spline(pts, 60) if len(pts) > 2 else np.asarray(pts, float)
    d.line([tuple(p) for p in P], fill=fill, width=int(w), joint="curve")


# ------------------------------------------------------------------ the school chart

def tabla():
    W, H = 1600, 2240
    a = paper(W, H, 11, (0.905, 0.850, 0.715), 1.0, [("h", 1 / 3), ("h", 2 / 3), ("v", 0.5)])
    black = (0.13, 0.10, 0.08)
    m = Image.new("L", (W, H), 0)
    d = ImageDraw.Draw(m)
    d.rectangle((46, 46, W - 47, H - 47), outline=255, width=7)
    d.rectangle((62, 62, W - 63, H - 63), outline=255, width=2)
    d.line((250, 372, W - 250, 372), fill=255, width=2)
    lines = arr(m)
    t = [(W / 2, 172, "AZ ÉTI CSIGA", font(SERIF_B, 128), "mm", 16), (W / 2, 300, "Helix pomatia L.", font(SERIF_I, 74), "mm")]
    # the big figure
    c, q = figure("fig1.png", 1330)
    x0, y0 = 130, 520
    e = engrave(c, q, 8.0, 3, 0.62)
    h, w = q.shape
    paste(a, lambda z: tinted(z, c, q, 0.62), c, q, x0, y0)
    # the ground it creeps on
    g = np.zeros((H, W))
    gy = y0 + h - 34
    r = np.random.default_rng(4)
    gm = Image.new("L", (W, H), 0)
    gd = ImageDraw.Draw(gm)
    for i in range(330):
        x = r.uniform(120, W - 120)
        y = gy + abs(r.normal(0, 24)) + 4
        L = r.uniform(18, 100) * (1 - abs(x - W / 2) / W)
        gd.line((x - L, y + r.normal(0, 1.5), x + L, y), fill=int(r.uniform(120, 230)), width=int(r.choice([2, 3])))
    for i in range(44):                    # a few blades of grass and a dead leaf
        x = r.uniform(110, W - 110)
        y = gy + r.uniform(0, 34)
        k = r.uniform(30, 105)
        b = r.normal(0, 26)
        pen_line(gd, [(x, y), (x + b * 0.35, y - k * 0.6), (x + b, y - k)], 3, 210)
    g = arr(gm)
    keep = np.ones((H, W))
    keep[y0:y0 + h, x0:x0 + w] = 1 - q
    a = ink(a, g * keep, black, 0.75)
    full = np.zeros((H, W))
    full[y0:y0 + h, x0:x0 + w] = e
    a = ink(a, full, black, 0.92)
    # its parts, on thin lines
    f = font(SERIF_I, 50)
    P = lambda u, v: (x0 + u * w, y0 + v * h)
    lm = Image.new("L", (W, H), 0)
    ld = ImageDraw.Draw(lm)
    for word, (tx, ty), (u, v), an in (
            ("szem", (1440, 470), (0.966, 0.185), "mm"), ("tapogató", (1130, 470), (0.928, 0.36), "mm"), ("száj", (1452, 1076), (0.905, 0.93), "mm"),
            ("a ház csúcsa", (258, 500), (0.268, 0.36), "mm"), ("csigaház", (730, 460), (0.440, 0.24), "mm"), ("köpeny", (905, 1092), (0.470, 0.765), "mm"),
            ("talp", (640, 1118), (0.420, 0.965), "mm"), ("farok", (190, 1062), (0.055, 0.945), "mm"), ("fej", (1268, 1092), (0.862, 0.72), "mm")):
        t.append((tx, ty, word, f, an))
        px, py = P(u, v)
        up = 34 if ty < py else -34
        ld.line((tx, ty + up, px, py), fill=235, width=3)
        ld.ellipse((px - 5, py - 5, px + 5, py + 5), fill=255)
    a = ink(a, arr(lm), black, 0.85)
    # the three small ones: how the shell grows, its mouth, the eggs
    y1 = 1255
    lm = Image.new("L", (W, H), 0)
    ld = ImageDraw.Draw(lm)
    ld.line((250, 1190, W - 250, 1190), fill=255, width=2)
    for name, x, wd, seed in (("fig3.png", 120, 430, 5), ("fig4.png", 600, 410, 6)):
        c, q = figure(name, wd)
        h, w = q.shape
        paste(a, lambda z: tinted(z, c, q, 0.60), c, q, x, y1)
        full = np.zeros((H, W))
        full[y1:y1 + h, x:x + w] = engrave(c, q, 6.5, seed, 0.9 if seed == 5 else 0.3, 0.92)
        a = ink(a, full, black, 0.92)
    # the nest: a hole in the ground with forty white eggs in it
    ex, ey = 1285, 1440
    soil = np.zeros((H, W))
    yy, xx = np.mgrid[0:H, 0:W]
    R = np.hypot((xx - ex) / 182, (yy - ey) / 160) + 0.05 * noise((H, W), 26, 8)
    hatch = np.abs((((xx * 0.55 + yy) / 9.0 + 0.4 * noise((H, W), 20, 9)) % 1) - 0.5) * 2
    soil = smooth(0.62, 0.30, hatch) * smooth(1.32, 1.18, R) * (R > 1.0) + smooth(0.030, 0.012, np.abs(R - 1.0))
    top = (yy > 1296 + 5 * noise((H, W), 24, 10)[600, :][None, :])
    a = ink(a, soil * top, black, 0.80)
    inside = (R < 1.0) & top
    a = ink(a, inside * 0.55, (0.40, 0.29, 0.20))
    r = np.random.default_rng(12)
    eggs = []
    for k in range(400):
        p = (ex + r.normal(0, 85), ey + 40 + r.normal(0, 55))
        if ((p[0] - ex) / 140) ** 2 + ((p[1] - ey) / 125) ** 2 < 1 and all((p[0] - o[0]) ** 2 + (p[1] - o[1]) ** 2 > 40 ** 2 for o in eggs):
            eggs.append(p)
    for (px, py) in sorted(eggs, key=lambda o: o[1]):
        z = np.hypot(xx - px, yy - py)
        b = z < 27
        l = np.clip(1.0 - np.hypot(xx - px + 9, yy - py + 10) / 44, 0, 1)
        a[b] = np.array([0.95, 0.92, 0.84]) * (0.62 + 0.42 * l[b][:, None])
        a = ink(a, smooth(3.4, 1.4, np.abs(z - 26)), black, 0.9)
    t += [(330, 1680, "így nő a háza", f, "mm"), (800, 1680, "a ház szája", f, "mm"), (1285, 1680, "peték a földben", f, "mm")]
    # its year, drawn as a ring of months would be too much: four lines tell it
    ld.line((250, 1752, W - 250, 1752), fill=255, width=2)
    a = ink(a, arr(lm), black, 0.9)
    s = font(SERIF, 47)
    for i, row in enumerate(("Esős tavaszi éjszakákon jár. Nappal az avar alatt pihen.", "A talpa nyálkán siklik, naponta néhány métert halad.", "Télre bemászik a földbe, és mészfedővel zárja be a házát.", "Szabadon ritkán él tovább nyolc-tíz évnél.")):
        t.append((W / 2, 1822 + i * 66, row, s, "mm"))
    t.append((W / 2, 2128, "ISKOLAI FALITÁBLA  ·  12. SZÁM", font(SERIF, 34), "mm", 5))
    a = ink(a, lines, black, 0.92)
    a = ink(a, text_mask(W, H, t), black, 0.95)
    # the print is worn where it was folded and handled
    gone = 0.75 * smooth(2.1, 3.0, 0.7 * noise((H, W), 2.2, 21) + 0.8 * noise((H, W), 40, 22))
    p = paper(W, H, 11, (0.905, 0.850, 0.715), 1.0, [("h", 1 / 3), ("h", 2 / 3), ("v", 0.5)])
    a = a * (1 - 0.7 * gone[..., None]) + p * 0.7 * gone[..., None]
    return a


# ------------------------------------------------------------------ photographs

def photo(name, box, size, seed, ragged=True, tone=1.0):
    """A silver print gone brown: soft, grainy, faded at the edges, in a white border."""
    w, h = size
    ss = 2
    W, H = w * ss, h * ss
    b = int(0.042 * min(W, H))
    im = Image.open(os.path.join(SRC, name)).convert("RGB")
    im = im.crop(tuple(int(v * s) for v, s in zip(box, (im.width, im.height, im.width, im.height)))).resize((W - 2 * b, H - 2 * b), Image.LANCZOS)
    a = arr(im)
    L = a @ np.array([0.18, 0.50, 0.32])            # old film saw little red
    L = nd.gaussian_filter(L, 1.6)
    L = L + 0.35 * (L - nd.gaussian_filter(L, 22))
    lo, hi = np.percentile(L, [1, 99])
    L = np.clip((L - lo) / (hi - lo), 0, 1) ** 0.86
    h2, w2 = L.shape
    yy, xx = np.mgrid[0:h2, 0:w2]
    r = np.hypot((xx / w2 - 0.5) * 1.05, (yy / h2 - 0.5) * 1.05)
    L = L * (1 - 0.50 * smooth(0.36, 0.78, r)) + 0.10 * smooth(0.55, 0.8, r)
    L += 0.030 * noise(L.shape, 1.1, seed) * (0.4 + L)
    L = 0.10 + 0.80 * L
    dark, mid, light = np.array([0.17, 0.10, 0.06]), np.array([0.56, 0.41, 0.27]), np.array([0.93, 0.86, 0.71])
    t = L[..., None]
    pic = np.where(t < 0.5, dark + (mid - dark) * t * 2, mid + (light - mid) * (t - 0.5) * 2)
    scr = Image.new("L", (w2, h2), 0)
    d = ImageDraw.Draw(scr)
    q = np.random.default_rng(seed)
    for k in range(7):
        x, y = q.uniform(0, w2), q.uniform(0, h2)
        pen_line(d, [(x, y), (x + q.normal(0, 30), y + q.normal(0, 70)), (x + q.normal(0, 60), y + q.normal(0, 150))], 2, int(q.uniform(60, 170)))
    pic = pic * (1 - 0.6 * arr(scr)[..., None]) + light * 0.6 * arr(scr)[..., None]
    out = paper(W, H, seed + 5, (0.90, 0.855, 0.75), 0.7)
    out[b:-b, b:-b] = pic
    # a crease across a corner
    yy, xx = np.mgrid[0:H, 0:W]
    z = (xx - W * 0.86) * 0.62 + (yy - H * 0.10) * 0.78 + 3 * noise((H, W), 30, seed + 9)
    k = np.exp(-(z / 2.4) ** 2) * (xx > W * 0.72) * (yy < H * 0.30)
    out = out * (1 - 0.65 * k[..., None]) + light * 0.65 * k[..., None]
    return out


def foto():
    return photo("couple.png", (0.03, 0.06, 0.97, 0.96), (640, 480), 31)


def foto87():
    # grandad on the stage with the golden snail (900 x 1200)
    return photo("foto87.png", (0.02, 0.01, 0.98, 0.97), (480, 640), 47)


# ------------------------------------------------------------------ the calendar

def naptar():
    W, H = 640, 960
    a = paper(W, H, 61, (0.925, 0.900, 0.835), 0.55)
    red, blue, black = (0.68, 0.12, 0.09), (0.12, 0.22, 0.42), (0.14, 0.12, 0.11)
    a[:150] = a[:150] * np.array([0.98, 0.97, 0.96])
    bar = np.zeros((H, W))
    bar[34:190, 34:W - 34] = 1
    a = ink(a, bar, red, 0.88)
    p = text_mask(W, H, [(W / 2, 112, "ÁPRILIS", font(SERIF_B, 104), "mm", 8)])
    a = a * (1 - p[..., None]) + np.array([0.95, 0.91, 0.82]) * p[..., None]
    f, fb = font(SERIF_B, 56), font(SERIF_B, 30)
    t, sun = [], []
    x0, y0, dx, dy = 78, 300, 80.5, 98
    for i, n in enumerate("HKSCPSV"):
        (sun if i == 6 else t).append((x0 + i * dx, 236, {"C": "Cs"}.get(n, "Sz" if n == "S" and i in (2, 5) else n), fb, "mm"))
    cell = {}
    for n in range(1, 31):
        k = n + 1
        c, r = k % 7, k // 7
        cell[n] = (x0 + c * dx, y0 + r * dy)
        (sun if c == 6 else t).append((*cell[n], str(n), f, "mm"))
    grid = Image.new("L", (W, H), 0)
    d = ImageDraw.Draw(grid)
    for r in range(6):
        d.line((40, y0 - dy / 2 + r * dy, W - 40, y0 - dy / 2 + r * dy), fill=110, width=2)
    a = ink(a, arr(grid), black, 0.5)
    a = ink(a, text_mask(W, H, t), black, 0.92)
    a = ink(a, text_mask(W, H, sun), red, 0.92)
    # grandad's pencil and blue ink: which nights it rained and what came of it
    pen = Image.new("L", (W, H), 0)
    d = ImageDraw.Draw(pen)
    q = np.random.default_rng(3)
    for n in (4, 5, 11, 12, 19, 26):
        x, y = cell[n]
        o = [(x + math.cos(s) * (37 + q.normal(0, 1.6)) + 1, y + math.sin(s) * (35 + q.normal(0, 1.6))) for s in np.linspace(-1.9, 4.9, 15)]
        pen_line(d, o, 4)
        for k in range(3):
            px, py = x - 22 + k * 20, y + 40 + (k % 2) * 6
            pen_line(d, [(px + 4, py), (px, py + 9), (px - 2, py + 14)], 3)
    x, y = cell[27]
    pen_line(d, [(x - 26, y - 24), (x, y), (x + 28, y + 26)], 4)
    pen_line(d, [(x + 24, y - 26), (x, y + 2), (x - 24, y + 24)], 4)
    a = ink(a, nd.gaussian_filter(arr(pen), 0.6), blue, 0.9)
    note = text_mask(W, H, [(W / 2 + 8, 848, "eső! egész héten", font(HAND, 62), "mm")])
    note = nd.rotate(note, 2.4, reshape=False, order=1)
    a = ink(a, note, blue, 0.88)
    a[:12] *= 0.0 + 1.0
    # the stub it is torn from
    yy, xx = np.mgrid[0:H, 0:W]
    stub = yy < 14 + 5 * noise((H, W), 9, 5)[40, :][None, :]
    a[stub] = np.array([0.55, 0.47, 0.36])
    return a


# ------------------------------------------------------------------ postcards

def halftone(a, pitch, k=0.22):
    h, w = a.shape[:2]
    yy, xx = np.mgrid[0:h, 0:w]
    d = np.cos((xx + yy) * math.pi / pitch) * np.cos((xx - yy) * math.pi / pitch)
    return np.clip(a * (1 + k * d[..., None] * (1 - a)), 0, 1)


def kepeslap():
    W, H = 1152, 768
    yy, xx = np.mgrid[0:H, 0:W] / np.array([H, W])[:, None, None]
    n = lambda s, k: noise((H, W), s, k)
    sky = np.array([0.36, 0.62, 0.78]) * (1 - yy[..., None]) + np.array([0.98, 0.86, 0.62]) * yy[..., None] * 1.35
    a = np.clip(sky, 0, 1)
    cl = smooth(0.35, 1.2, n(46, 1) + 0.5 * n(16, 2)) * smooth(0.42, 0.12, yy)
    a = a * (1 - 0.75 * cl[..., None]) + np.array([1.0, 0.97, 0.90]) * 0.75 * cl[..., None]
    hill = 0.52 - 0.115 * np.exp(-((xx - 0.30) / 0.10) ** 4) - 0.050 * np.exp(-((xx - 0.60) / 0.13) ** 2) - 0.032 * np.exp(-((xx - 0.86) / 0.12) ** 2) + 0.003 * n(5, 3)
    k = yy > hill
    c = np.array([0.24, 0.42, 0.36]) * (1 - 0.5 * smooth(0.4, 0.56, yy)[..., None]) + np.array([0.52, 0.60, 0.50]) * 0.5 * smooth(0.4, 0.56, yy)[..., None]
    a[k] = c[k]
    k = yy > 0.555
    wat = np.array([0.20, 0.50, 0.60]) * (1 + 0.12 * nd.gaussian_filter1d(n(1.6, 4), 22, axis=1)[..., None] * 2.2)
    wat = wat * (1 - 0.35 * smooth(0.55, 0.62, 1.17 - yy)[..., None]) + np.array([0.92, 0.84, 0.62]) * 0.35 * smooth(0.55, 0.62, 1.17 - yy)[..., None]
    a[k] = np.clip(wat, 0, 1)[k]
    im = Image.fromarray((np.clip(a, 0, 1) * 255).astype(np.uint8)).resize((W * 2, H * 2), Image.BICUBIC)
    d = ImageDraw.Draw(im)
    for x, y, s in ((1500, 905, 1.0), (1010, 868, 0.55), (1990, 872, 0.62)):
        d.polygon([(x - 90 * s, y), (x + 100 * s, y), (x + 72 * s, y + 28 * s), (x - 70 * s, y + 28 * s)], fill=(128, 44, 30))
        d.polygon([(x, y - 8 * s), (x, y - 270 * s), (x + 118 * s, y - 14 * s)], fill=(246, 240, 224))
        d.polygon([(x - 10 * s, y - 10 * s), (x - 10 * s, y - 230 * s), (x - 82 * s, y - 12 * s)], fill=(214, 92, 52))
        d.line((x - 4 * s, y - 285 * s, x - 4 * s, y), fill=(70, 46, 30), width=max(3, int(7 * s)))
    q = np.random.default_rng(6)
    for i in range(150):                   # reeds in front
        x = q.uniform(0, 620) if i % 3 else q.uniform(1950, W * 2)
        L = q.uniform(190, 420)
        b = q.normal(18, 26)
        pen_line(d, [(x, H * 2), (x + b * 0.4, H * 2 - L * 0.6), (x + b, H * 2 - L)], q.choice([5, 7, 9]), tuple(int(v) for v in np.array([58, 92, 44]) * q.uniform(0.7, 1.3)))
        if i % 5 == 0:
            d.line((x + b, H * 2 - L - 10, x + b + 3, H * 2 - L + 74), fill=(104, 66, 36), width=17)
    f = font(ROUND, 190, 600)
    d.text((W + 8, 282 + 9), "Balaton", font=f, fill=(90, 30, 22), anchor="mm")
    d.text((W, 282), "Balaton", font=f, fill=(250, 238, 206), anchor="mm")
    d.text((W, 142), "Üdvözlet a tópartról!", font=font(ROUND, 66, 500), fill=(250, 240, 214), anchor="mm")
    a = arr(im.resize((W, H), Image.LANCZOS))
    a = halftone(a, 5.0)
    p = paper(W, H, 81, (0.945, 0.925, 0.865), 0.45)
    b = 34
    p[b:-b, b:-b] = (a * np.array([1.0, 0.97, 0.90]) * 0.94 + 0.04)[b:-b, b:-b]
    return p


def kepeslap2():
    W, H = 1024, 680
    a = np.ones((H, W, 3)) * np.array([0.80, 0.40, 0.24])
    yy, xx = np.mgrid[0:H, 0:W]
    ang = np.arctan2(yy - H * 1.05, xx - W * 0.5)
    ray = smooth(-0.15, 0.15, np.sin(ang * 26))
    a = a * (1 - ray[..., None]) + np.array([0.93, 0.74, 0.38]) * ray[..., None]
    k = yy > H * 0.74 + 26 * np.cos(xx / W * 5 + 0.6)
    a[k] = np.array([0.26, 0.42, 0.30])
    k = yy > H * 0.84 + 20 * np.sin(xx / W * 6)
    a[k] = np.array([0.18, 0.31, 0.24])
    c, q = figure("fig2.png", 560)
    h, w = q.shape
    x, y = 230, 210
    e = engrave(c, q, 7, 5, 0.6, 0.9)
    z = a[y:y + h, x:x + w]
    col = np.clip(np.where(c @ np.array([0.3, 0.59, 0.11]) > 0.60, 1.0, 0.82)[..., None] * np.array([0.98, 0.90, 0.70]), 0, 1)
    z = z * (1 - q[..., None]) + col * q[..., None]
    a[y:y + h, x:x + w] = ink(z, e, (0.25, 0.12, 0.08), 0.9)
    p = text_mask(W, H, [(W / 2, 92, "Lassan, de biztosan!", font(ROUND, 88, 600), "mm")])
    a = a * (1 - p[..., None]) + np.array([0.98, 0.93, 0.80]) * p[..., None]
    pp = paper(W, H, 85, (0.945, 0.925, 0.865), 0.45)
    pp[26:-26, 26:-26] = halftone(a, 5.0)[26:-26, 26:-26]
    return pp


# ------------------------------------------------------------------ enamel plates

def enamel(W, H, base, rim, seed, holes, chips=1.0):
    yy, xx = np.mgrid[0:H, 0:W]
    a = np.ones((H, W, 3)) * np.array(base) * (1 + 0.010 * noise((H, W), 60, seed))[..., None]
    e = np.minimum(np.minimum(xx, W - 1 - xx), np.minimum(yy, H - 1 - yy))
    a = np.where((e < rim[1])[..., None], np.array(rim[0]), a)
    if len(rim) > 2:
        a = np.where(((e > rim[2]) & (e < rim[3]))[..., None], np.array(rim[0]), a)
    return a, e, xx, yy


def chipped(a, e, xx, yy, holes, seed, amount=1.0):
    """Enamel chips off round the screws and at the edges: black iron, a rusty halo."""
    H, W = e.shape
    n = noise((H, W), 7, seed) + 0.6 * noise((H, W), 2.5, seed + 1)
    d = np.full((H, W), 1e9)
    for (x, y) in holes:
        d = np.minimum(d, np.hypot(xx - x, yy - y))
    z = amount * (np.exp(-d / 13) * 2.6 + np.exp(-e / 5.0) * 1.0) + 0.42 * n + 0.45 * noise((H, W), 60, seed + 2) * np.exp(-e / 30)
    halo, chip = smooth(1.05, 1.5, z), smooth(1.42, 1.50, z)
    a = a * (1 - 0.55 * halo[..., None]) + np.array([0.46, 0.22, 0.10]) * 0.55 * halo[..., None]
    rust = np.array([0.19, 0.12, 0.09]) * (1 + 0.4 * noise((H, W), 3, seed + 4))[..., None]
    a = a * (1 - chip[..., None]) + np.clip(rust, 0, 1) * chip[..., None]
    run = np.zeros((H, W))                 # rust that ran down from the screws
    for (x, y) in holes:
        run += np.exp(-((xx - x - 2 * np.sin(yy / 40)) / 5.0) ** 2) * (yy > y) * np.exp(-(yy - y) / 60)
    return a * (1 - 0.30 * np.clip(run, 0, 1)[..., None] * np.array([0.35, 0.75, 1.0]))


def hazirend():
    W, H = 960, 680
    blue = (0.10, 0.17, 0.34)
    a, e, xx, yy = enamel(W, H, (0.925, 0.915, 0.875), (blue, 12, 26, 32), 91, None)
    t = [(W / 2, 112, "HÁZIREND", font(ROUND, 108, 600), "mm", 6)]
    for i, row in enumerate(("Csizmát le!", "A csigákat nem ijesztgetjük.", "Eső ellen nincs panasz.", "Aki utoljára jön, az főzi a teát.")):
        t.append((104, 246 + i * 98, "%d." % (i + 1), font(SERIF_B, 56), "lm"))
        t.append((172, 246 + i * 98, row, font(SERIF, 56), "lm"))
    a = a * (1 - (m := text_mask(W, H, t)[..., None])) + np.array(blue) * m
    holes = [(x, y) for x in (38, W - 38) for y in (38, H - 38)]
    return chipped(a, e, xx, yy, holes, 92)


def plate(text, seed):
    W, H = 928, 200
    a, e, xx, yy = enamel(W, H, (0.90, 0.895, 0.86), ((0.08, 0.08, 0.08), 3, 9, 14), seed, None)
    m = text_mask(W, H, [(W / 2, H / 2 + 6, text, font(F + "dejavu/DejaVuSansCondensed-Bold.ttf", 150), "mm", 22)])[..., None]
    a = a * (1 - m) + np.array([0.09, 0.09, 0.10]) * m
    k = smooth(0.6, 2.0, noise((H, W), 26, seed + 7) + 1.6 * (yy / H - 0.4))
    a = a * (1 - 0.55 * k[..., None]) + np.array([0.36, 0.29, 0.21]) * 0.55 * k[..., None]        # road dirt
    return chipped(a, e, xx, yy, [(250, 26), (W - 250, 26)], seed + 1, 0.55)


def cimke():
    """Labels for jars and boxes, four on a strip."""
    W, H = 928, 320
    a = paper(W, H, 95, (0.93, 0.89, 0.78), 0.4)
    black, red = (0.16, 0.12, 0.10), (0.60, 0.13, 0.10)
    m = Image.new("L", (W, H), 0)
    d = ImageDraw.Draw(m)
    t = []
    for i, (n, y) in enumerate((("MÉZ", "akác"), ("SÓ", ""), ("LISZT", "finom"), ("TEA", "csipkebogyó"))):
        x = i * 232
        d.rounded_rectangle((x + 10, 10, x + 222, H - 11), 18, outline=255, width=6)
        d.rounded_rectangle((x + 22, 22, x + 210, H - 23), 12, outline=255, width=2)
        t.append((x + 116, 130 if y else 160, n, font(SERIF_B, 54), "mm", 3))
        if y:
            t.append((x + 116, 214, y, font(HAND, 38), "mm"))
    a = ink(a, arr(m), red, 0.9)
    return ink(a, text_mask(W, H, t), black, 0.92)


def little_sign(W, H, base, words, seed, art=None, post=(0.40, 0.30, 0.20)):
    """A small board painted by hand: words are (x, y, text, size, colour, tilt)."""
    a = np.ones((H, W, 3)) * np.array(base)
    grain = nd.gaussian_filter1d(noise((H, W), 2.2, seed), 26, axis=1)
    a *= (1 + 0.10 * grain + 0.030 * noise((H, W), 20, seed + 1))[..., None]
    yy, xx = np.mgrid[0:H, 0:W]
    e = np.minimum(np.minimum(xx, W - 1 - xx), np.minimum(yy, H - 1 - yy))
    bare = smooth(0.9, 1.7, 0.75 * noise((H, W), 9, seed + 2) + 0.7 * grain + 1.5 * np.exp(-e / 7.0))
    for x, y, t, size, col, tilt in words:
        m = text_mask(W, H, [(x, y, t, font(ROUND, size, 600), "mm", 1)])
        if tilt:
            m = nd.rotate(m, tilt, reshape=False, order=1)
        m = nd.map_coordinates(m, [yy + 1.1 * noise((H, W), 22, seed + 5), xx + 1.1 * noise((H, W), 22, seed + 6)], order=1)
        k = (m * (0.90 + 0.10 * noise((H, W), 5, seed + 7)))[..., None]
        a = a * (1 - k) + np.array(col) * k
    if art:
        for col, mask in art(W, H):
            k = mask[..., None]
            a = a * (1 - k) + np.array(col) * k
    return a * (1 - bare[..., None] * 0.85) + np.array(post) * (1 + 0.25 * grain)[..., None] * bare[..., None] * 0.85


def brush_snail(cx, cy, k, flip=1, w=5):
    """A snail in a few strokes of a brush."""
    def art(W, H):
        m = Image.new("L", (W, H), 0)
        d = ImageDraw.Draw(m)
        pen_line(d, [(cx - flip * 34 * k, cy + 22 * k), (cx + flip * 8 * k, cy + 21 * k), (cx + flip * 34 * k, cy + 18 * k), (cx + flip * 40 * k, cy - 2 * k)], int(w * 1.5))
        pen_line(d, [(cx - flip * 6 * k + math.cos(s) * (24 - s * 1.75) * k, cy + math.sin(s) * (22 - s * 1.6) * k) for s in np.linspace(0.5, 12.0, 40)], w)
        for q in (0, 1):
            pen_line(d, [(cx + flip * (39 + q * 3) * k, cy - 2 * k), (cx + flip * (43 + q * 9) * k, cy - 18 * k)], max(2, w - 2))
        return arr(m)
    return art


def szallok():
    """The names of the snails' lodgings, for the little boards in the tanks: four on a strip."""
    out = []
    cream, green, teal, red, sand, navy = (0.92, 0.88, 0.76), (0.20, 0.34, 0.16), (0.16, 0.42, 0.42), (0.68, 0.17, 0.11), (0.88, 0.68, 0.28), (0.15, 0.27, 0.45)
    star = lambda n: "\u2605" * n
    for i, (base, top, low, n, c) in enumerate(((cream, "Erdei", "Panzió", 3, green), (teal, "Kert", "Szálló", 4, cream), (sand, "Szikla", "Motel", 2, (0.24, 0.16, 0.10)), (navy, "Csiga", "Strand", 5, cream))):
        W, H = 512, 256
        words = [(190, 78, top, 84, c, 1.0), (222, 166, low, 88, c, 1.0)]
        a = little_sign(W, H, base, words, 300 + i * 11, lambda W, H, c=c, i=i: [((0.80, 0.25, 0.15) if i in (0, 2) else (0.95, 0.75, 0.30), brush_snail(428, 96, 1.35, 1, 8)(W, H))])
        m = Image.new("L", (W, H), 0)
        d = ImageDraw.Draw(m)
        for q in range(n):
            x, y = 428 + (q - (n - 1) / 2) * 27, 186
            d.polygon([(x + math.cos(-math.pi / 2 + k * math.pi / 5) * (13 if k % 2 == 0 else 5.5), y + math.sin(-math.pi / 2 + k * math.pi / 5) * (13 if k % 2 == 0 else 5.5)) for k in range(10)], fill=255)
        k = arr(m)[..., None] * 0.92
        out.append(a * (1 - k) + np.array((0.92, 0.70, 0.20) if i != 2 else red) * k)
    return np.concatenate(out, axis=1)


def kerti():
    """Markers for the beds: lettuce, tomatoes, rainwater."""
    cream, c = (0.93, 0.89, 0.78), (0.22, 0.17, 0.12)

    def blobs(items):
        def art(W, H):
            out = []
            for col, shapes in items:
                m = Image.new("L", (W, H), 0)
                d = ImageDraw.Draw(m)
                for s in shapes:
                    if s[0] == "o":
                        d.ellipse((s[1] - s[3], s[2] - s[4], s[1] + s[3], s[2] + s[4]), fill=255)
                    elif s[0] == "p":
                        d.polygon(s[1], fill=255)
                    else:
                        pen_line(d, s[1], s[2])
                q = arr(m)
                yy, xx = np.mgrid[0:H, 0:W]
                out.append((col, 0.94 * nd.map_coordinates(q, [yy + 1.5 * noise((H, W), 14, 41), xx + 1.5 * noise((H, W), 14, 42)], order=1)))
            return out
        return art
    leaf = lambda a, r, w: [(256 + math.cos(a + t) * r * (1 + 0.10 * math.sin(t * 40)), 96 - math.sin(a + t) * r * 0.80 * (1 + 0.10 * math.sin(t * 40))) for t in np.linspace(-w, w, 14)] + [(256, 128)]
    salata = blobs([((0.27, 0.47, 0.15), [("p", leaf(a, 84, 0.34)) for a in (0.25, 0.95, 1.6, 2.25, 2.9)]), ((0.45, 0.65, 0.24), [("p", leaf(a, 62, 0.33)) for a in (0.6, 1.25, 1.9, 2.55)]), ((0.70, 0.82, 0.42), [("p", leaf(a, 38, 0.5)) for a in (1.0, 1.6, 2.2)])])
    paradi = blobs([((0.80, 0.16, 0.09), [("o", 208, 88, 44, 40), ("o", 306, 96, 38, 34)]), ((0.95, 0.52, 0.42), [("o", 192, 72, 11, 7), ("o", 292, 82, 9, 6)]), ((0.24, 0.42, 0.14), [("l", [(180, 52), (208, 56), (238, 50)], 9), ("l", [(208, 56), (212, 30), (256, 22), (300, 40), (306, 66)], 7), ("l", [(284, 66), (306, 68), (330, 62)], 8)])])
    eso = blobs([((0.22, 0.45, 0.66), [("p", [(256 + dx + 26 * k * math.sin(t) * math.sin(t / 2) ** 1.4, dy - 36 * k * math.cos(t)) for t in np.linspace(0, math.tau, 40)]) for dx, dy, k in ((-70, 84, 1.0), (0, 66, 1.35), (72, 90, 0.95))]), ((0.80, 0.90, 0.95), [("l", [(244, 72), (248, 92), (258, 100)], 6)])])
    out = []
    for i, (t, art) in enumerate((("saláta", salata), ("paradicsom", paradi), ("esővíz", eso))):
        out.append(little_sign(512, 256, cream, [(256, 196, t, 72 if len(t) < 8 else 64, c, 0.8)], 360 + i * 9, art))
    return np.concatenate(out, axis=1)


# ------------------------------------------------------------------ the festival poster

def plakat():
    W, H = 960, 1360
    red, cream, teal, dark = np.array([0.70, 0.19, 0.12]), np.array([0.93, 0.86, 0.68]), np.array([0.13, 0.36, 0.36]), (0.14, 0.10, 0.10)
    yy, xx = np.mgrid[0:H, 0:W]
    a = np.ones((H, W, 3)) * cream
    ang = np.arctan2(yy - 640, xx - W / 2)
    ray = smooth(-0.10, 0.10, np.sin(ang * 18)) * (yy < 905)
    a = a * (1 - ray[..., None] * 0.85) + np.array([0.89, 0.66, 0.28]) * ray[..., None] * 0.85
    c, q = figure("fig1.png", 830)
    h, w = q.shape
    x, y = 60, 430
    L = nd.gaussian_filter(c, (4, 4, 0)) @ np.array([0.3, 0.59, 0.11])
    shell = (c[..., 0] - c[..., 2]) > 0.13
    shell = nd.binary_opening(nd.binary_closing(shell, iterations=6), iterations=5)
    lvl = np.digitize(L, [0.44, 0.60])
    sh_c, bo_c = np.array([[0.45, 0.10, 0.08], red, [0.90, 0.42, 0.20]]), np.array([[0.09, 0.25, 0.26], teal, [0.42, 0.62, 0.54]])
    lb = np.digitize(L, [0.50, 0.66])
    col = np.where(shell[..., None], sh_c[lvl], bo_c[lb])
    z = a[y:y + h, x:x + w]
    a[y:y + h, x:x + w] = z * (1 - q[..., None]) + col * q[..., None]
    # the meadow: a rounded hill with blades of grass along its top
    top = y + h - 30 + 0.00011 * (xx - 420) ** 2
    blade = np.zeros(W)
    r = np.random.default_rng(46)
    for i in range(150):
        cx, k = r.uniform(0, W), r.uniform(10, 46)
        blade = np.maximum(blade, k * np.clip(1 - np.abs(np.arange(W) - cx) / r.uniform(3, 6), 0, 1))
    under = (np.arange(W) > x + 30) & (np.arange(W) < x + w - 30)
    blade *= np.where(under, 0.35, 1.0)
    k = yy > top - blade[None, :]
    a[k & (yy < 960)] = np.array([0.25, 0.33, 0.13])
    k = yy > top + 46 + 0.00006 * (xx - 700) ** 2
    a[k & (yy < 960)] = np.array([0.17, 0.25, 0.11])
    a[yy >= 905] = red
    m = Image.new("L", (W, H), 0)
    d = ImageDraw.Draw(m)
    d.rectangle((26, 26, W - 27, H - 27), outline=255, width=9)
    def put(items, colr):
        nonlocal a
        p = text_mask(W, H, items)[..., None]
        a = a * (1 - p) + np.array(colr) * p
    put([(W / 2, 128, "XII. FALUSI", font(ROUND, 88, 600), "mm", 8), (W / 2, 262, "CSIGAFESZTIVÁL", font(ROUND, 92, 700), "mm", 7)], (0.40, 0.09, 0.07))
    put([(W / 2, 1010, "1987. MÁJUS 23.", font(ROUND, 96, 600), "mm", 4)], cream)
    put([(W / 2, 1122, "csigaszedő verseny · csigafutam", font(ROUND, 48, 500), "mm"), (W / 2, 1188, "tombola · lángos · este bál", font(ROUND, 48, 500), "mm")], (0.97, 0.80, 0.45))
    put([(W / 2, 1284, "Fődíj: az ARANYCSIGA", font(ROUND, 60, 600), "mm")], cream)
    p = arr(m)[..., None]
    a = a * (1 - p) + np.array([0.40, 0.09, 0.07]) * p
    # a silk-screen print on thin paper: inks a touch uneven, sun-bleached, folded in four
    a *= (1 + 0.018 * noise((H, W), 1.0, 41) + 0.030 * noise((H, W), 40, 42))[..., None]
    pp = paper(W, H, 43, (0.95, 0.90, 0.77), 1.0, [("h", 0.5), ("v", 0.5)])
    gone = smooth(1.9, 2.7, 0.8 * noise((H, W), 2.0, 44) + 0.7 * noise((H, W), 30, 45))[..., None]
    a = a * 0.86 + 0.07
    return (a * (1 - 0.8 * gone) + pp * 0.8 * gone) * (pp / np.array([0.95, 0.90, 0.77]))


# ------------------------------------------------------------------ grandad's tea, the chalk board

def recept():
    W, H = 768, 1140
    a = paper(W, H, 101, (0.915, 0.865, 0.735), 0.9, [("h", 0.5)])
    yy, xx = np.mgrid[0:H, 0:W]
    blue = (0.13, 0.17, 0.36)
    ln = np.zeros((H, W))
    for i in range(12):
        ln += np.exp(-((yy - 236 - i * 72) / 1.6) ** 2)
    a = ink(a, ln, (0.45, 0.55, 0.68), 0.35)
    f = font(HAND, 62)
    t = [(W / 2, 128, "Esőűző tea", font(HAND, 92), "mm")]
    for i, r in enumerate(("1 marék csipkebogyó", "1 szál kakukkfű", "2 kanál hársméz", "fél citrom leve", "", "Forró vízzel leönteni,", "tíz percig hagyni.", "Csizma után azonnal", "meginni!", "", "Csigának nem jár.")):
        t.append((74, 218 + i * 72, r, f, "lm"))
    m = text_mask(W, H, t)
    m = nd.map_coordinates(m, [yy + 2.2 * noise((H, W), 34, 3), xx + 2.2 * noise((H, W), 34, 4)], order=1)
    a = ink(a, m, blue, 0.88)
    ring = np.abs(np.hypot(xx - 560, yy - 980) - 118 - 3 * noise((H, W), 24, 9))      # a mug stood on it
    a = ink(a, np.exp(-(ring / 5.0) ** 2) * (0.6 + 0.4 * noise((H, W), 30, 10)), (0.42, 0.26, 0.12), 0.45)
    return a


def chalk(mask, seed):
    h, w = mask.shape
    g = noise((h, w), 0.9, seed) * 0.5 + noise((h, w), 2.2, seed + 1) * 0.4
    return np.clip(mask * (0.92 + 0.34 * g) - 0.10 * (g < -0.7), 0, 1)


def kreta():
    W, H = 960, 1280
    a = np.ones((H, W, 3)) * np.array([0.105, 0.135, 0.120])
    sm = 0.5 * noise((H, W), 60, 111) + 0.5 * nd.gaussian_filter1d(noise((H, W), 6, 112), 40, axis=1) * 2.0
    a += (0.040 * np.clip(sm, -0.6, 2))[..., None] * np.array([0.9, 1.0, 0.95])          # wiped a hundred times
    white, yellow, red, blue = (0.93, 0.92, 0.86), (0.96, 0.80, 0.36), (0.90, 0.45, 0.34), (0.55, 0.75, 0.90)

    def put(m, c, s, k=1.0):
        nonlocal a
        q = chalk(m, s)[..., None] * k
        a = a * (1 - q) + np.array(c) * q
    def words(items, c, s, rot=0.0):
        m = text_mask(W, H, items)
        if rot:
            m = nd.rotate(m, rot, reshape=False, order=1)
        yy, xx = np.mgrid[0:H, 0:W]
        put(nd.map_coordinates(m, [yy + 1.8 * noise((H, W), 26, s + 5), xx + 1.8 * noise((H, W), 26, s + 6)], order=1), c, s)
    words([(W / 2, 170, "Ma éjjel", font(ROUND, 150, 500), "mm")], white, 1, 1.5)
    words([(W / 2, 360, "eső: 90%", font(ROUND, 128, 500), "mm")], blue, 2, -1.0)
    words([(W / 2, 1130, "hajrá, csigák!", font(ROUND, 104, 500), "mm")], yellow, 3, 1.2)
    m = Image.new("L", (W, H), 0)
    d = ImageDraw.Draw(m)
    # a snail in one go, drops falling round it
    cx, cy = 460, 740
    pen_line(d, [(cx + math.cos(s) * (178 - s * 8.6) * 0.98, cy + math.sin(s) * (178 - s * 8.6) * 0.92) for s in np.linspace(0.45, 18.6, 60)], 13)
    pen_line(d, [(cx - 330, cy + 196), (cx - 160, cy + 172), (cx + 60, cy + 180), (cx + 240, cy + 172), (cx + 330, cy + 90), (cx + 372, cy + 10), (cx + 420, cy + 30), (cx + 416, cy + 120), (cx + 350, cy + 200), (cx + 100, cy + 222), (cx - 200, cy + 214), (cx - 330, cy + 196)], 12)
    for k in (0, 1):
        pen_line(d, [(cx + 380 + k * 26, cy + 14), (cx + 388 + k * 44, cy - 60), (cx + 384 + k * 66, cy - 120)], 10)
        d.ellipse((cx + 372 + k * 66, cy - 146, cx + 398 + k * 66, cy - 120), fill=255)
    pen_line(d, [(cx + 372, cy + 118), (cx + 388, cy + 130), (cx + 408, cy + 120)], 8)
    put(arr(m), white, 7)
    m = Image.new("L", (W, H), 0)
    d = ImageDraw.Draw(m)
    q = np.random.default_rng(8)
    for x, y in ((130, 520), (250, 470), (690, 500), (830, 560), (90, 700), (860, 440), (560, 480), (400, 470)):
        pen_line(d, [(x + 16, y), (x + 2, y + 34), (x - 8, y + 62)], 10)
    put(arr(m), blue, 9)
    # a wooden rim
    yy, xx = np.mgrid[0:H, 0:W]
    e = np.minimum(np.minimum(xx, W - 1 - xx), np.minimum(yy, H - 1 - yy))
    a *= (1 - 0.35 * np.exp(-e / 26))[..., None]
    return a


def festmeny():
    """A small oil sketch of the yard at dusk, laid on in strokes from a picture of it."""
    src = os.path.join(SRC, "udvar.png")
    W, H = 960, 720
    im = Image.open(src).convert("RGB")
    k = max(W / im.width, H / im.height)
    im = im.resize((int(im.width * k), int(im.height * k)), Image.LANCZOS)
    x, y = (im.width - W) // 2, (im.height - H) // 2
    a = arr(im.crop((x, y, x + W, y + H)))
    a = np.clip((a - 0.02) * 1.35, 0, 1) ** 0.80
    q = np.random.default_rng(121)
    can = Image.new("RGB", (W, H), (92, 74, 54))
    L = a.mean(axis=2)
    gx, gy = nd.gaussian_filter(L, 5, order=(0, 1)), nd.gaussian_filter(L, 5, order=(1, 0))
    for size, n in ((26, 2600), (13, 7000), (6, 15000)):
        b = nd.gaussian_filter(a, (size * 0.35, size * 0.35, 0))
        cur = arr(can)
        err = np.abs(nd.gaussian_filter(cur - b, (size * 0.5, size * 0.5, 0))).sum(axis=2)
        d = ImageDraw.Draw(can)
        for i in range(n):
            px, py = int(q.uniform(0, W)), int(q.uniform(0, H))
            if size < 26 and err[py, px] < (0.10 if size == 13 else 0.13):
                continue
            g = np.array([-gy[py, px], gx[py, px]])
            m = np.linalg.norm(g)
            t = g / m if m > 0.0015 else np.array([math.cos(0.3 + q.normal(0, 0.5)), math.sin(0.3 + q.normal(0, 0.5))])
            s = size * q.uniform(1.2, 2.6)
            c = np.clip(b[py, px] * q.uniform(0.90, 1.12) + q.normal(0, 0.018, 3), 0, 1)
            d.line((px - t[0] * s, py - t[1] * s, px + t[0] * s, py + t[1] * s), fill=tuple(int(v * 255) for v in c), width=int(size * q.uniform(0.7, 1.2)))
    out = arr(can)
    yy, xx = np.mgrid[0:H, 0:W]
    canvas = 0.5 + 0.25 * np.cos(xx * 2.1) + 0.25 * np.cos(yy * 2.1)
    lum = out.mean(axis=2)
    relief = nd.gaussian_filter(lum, 0.8) - nd.shift(nd.gaussian_filter(lum, 0.8), (1.6, 1.6), order=1, mode="nearest")
    out = out * (0.96 + 0.05 * canvas)[..., None] + relief[..., None] * 0.55
    return out * np.array([1.03, 0.98, 0.88])                      # old varnish


def rendszam():
    return plate("CSG·007", 71)


def rendszam2():
    return plate("CSG·108", 75)


def one(n):
    try:
        return n, np.asarray(img(globals()[n]()).resize(WHERE[n][2:], Image.LANCZOS))
    except FileNotFoundError as e:
        return n, str(e)


def main(names):
    at = os.path.join(TEX, "kepek.png")
    sheet = np.ones((SIZE, SIZE, 3)) * np.array([0.6, 0.54, 0.44])
    if os.path.exists(at) and names:
        sheet = arr(Image.open(at).convert("RGB"))
    from concurrent.futures import ProcessPoolExecutor
    todo = [n for n in WHERE if (not names or n in names) and n in globals()]
    with ProcessPoolExecutor(4) as pool:
        done = dict(pool.map(one, todo))
    for n in todo:
        x, y, w, h = WHERE[n]
        if isinstance(done[n], str):
            print("missing picture for", n, done[n])
            continue
        im = done[n].astype(float) / 255
        big = np.pad(im, ((4, 4), (4, 4), (0, 0)), mode="edge")        # its colours run on a little past the edge
        x0, y0 = max(0, x - 4), max(0, y - 4)
        x1, y1 = min(SIZE, x + w + 4), min(SIZE, y + h + 4)
        sheet[y0:y1, x0:x1] = big[y0 - y + 4:y1 - y + 4, x0 - x + 4:x1 - x + 4]
        print(n, w, h)
    img(sheet).save(at, optimize=True)
    with open(os.path.join(ROOT, "tools/blender/kepek.json"), "w") as f:
        json.dump(dict({"_": SIZE}, **{k: list(v) for k, v in WHERE.items()}), f, indent=1)
    if not names or "csigahaz" in names:
        sign("tabla_csigahaz.png", "Csigaház", (1024, 256), (150, 40, 26), (238, 226, 196), 132, 23, snails=[(0.075, 0.60, 0.30, False)], down=0.02)


if __name__ == "__main__":
    main(sys.argv[1:])
