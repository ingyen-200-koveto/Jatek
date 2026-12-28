#!/usr/bin/env python3
"""What is painted and pasted on the snail buyer's van, drawn onto one sheet.

  python3 tools/kocsi_kepek.py      writes assets/textures/kocsi.png and tools/blender/kocsi.json

The board on the roof, the big advert with the buyer's own snail, the lines under the counter and on
the back doors, the number plate, the scale's dial, labels, a licence and stickers. Clear where
there is no paint: the material cuts it out (scripts/gear.gd, "kocsi").
"""
import json
import math
import os

import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont
from scipy import ndimage as nd

from lettering import ROOT, TAU, TEX, brushed, noise, snail, spline

W, H = 2048, 1024
RED, DARK = (152, 40, 24), (46, 27, 18)
CREAM, HONEY = (238, 222, 180), (196, 132, 44)


def font(name, size, wght=None):
    f = ImageFont.truetype(os.path.join(ROOT, "assets/fonts", name), int(size))
    if wght:
        try:
            f.set_variation_by_axes([wght, 100] if name == "Fredoka.ttf" else [wght])
        except Exception:
            pass
    return f


def lerp(a, b, t):
    t = np.clip(t, 0, 1)[..., None] if np.ndim(t) else t
    return np.asarray(a, float) * (1 - t) + np.asarray(b, float) * t


def sstep(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


# ------------------------------------------------------------------ the buyer's snail

def mascot(h, seed=3):
    """The snail on the side of the van: a flat cap, a moustache and one eye half shut, brushed in a
    few flat tones the way sign painters do. h = height of the picture in pixels."""
    ss = 2
    h *= ss
    w = int(h * 1.42)
    yy, xx = np.mgrid[0:h, 0:w].astype(float)
    x, y = xx / h, 1 - yy / h                       # the picture's own space: 0..1.42 across, 0..1 up
    wob = noise((h, w), 22 * ss, seed) * 0.0022
    wob2 = noise((h, w), 22 * ss, seed + 1) * 0.0022
    x, y = x + wob, y + wob2
    col = np.zeros((h, w, 3))
    al = np.zeros((h, w))

    def put(mask, c):
        nonlocal col, al
        m = np.clip(mask, 0, 1)
        col = col * (1 - m[..., None]) + np.asarray(c, float) * m[..., None]
        al = np.maximum(al, m)

    def blob(pts, r0, r1=None, n=160, bump=None):
        """Distance inside a tapering stroke along pts: >0 within."""
        P = spline(pts, n)
        t = np.linspace(0, 1, len(P))
        r = np.interp(t, np.linspace(0, 1, len(r0)), r0) if np.ndim(r0) else r0 + ((r1 if r1 is not None else r0) - r0) * t
        if bump is not None:
            r = r * bump(t)
        best = np.full((h, w), -9.0)
        side = np.zeros((h, w))
        # a coarse search is enough: strokes are smooth
        for (px, py), q in zip(P, r):
            x0, x1 = int(max(0, (px - q - 0.02) * h)), int(min(w, (px + q + 0.02) * h))
            y0, y1 = int(max(0, (1 - py - q - 0.02) * h)), int(min(h, (1 - py + q + 0.02) * h))
            if x1 <= x0 or y1 <= y0:
                continue
            sl = (slice(y0, y1), slice(x0, x1))
            d = q - np.hypot(x[sl] - px, y[sl] - py)
            k = d > best[sl]
            best[sl] = np.where(k, d, best[sl])
            side[sl] = np.where(k, (y[sl] - py) / max(q, 1e-6), side[sl])
        return best, side
    e = 0.0016
    edge = lambda d, o=0.0: sstep(-e, e, d + o)
    line = (58, 32, 18)
    skin, skin_d, skin_l = (206, 160, 98), (158, 108, 60), (236, 204, 146)
    # --- the foot and the neck in one stroke, dark outline first
    foot = [(0.05, 0.085), (0.22, 0.095), (0.50, 0.115), (0.78, 0.120), (0.95, 0.180), (1.04, 0.330), (1.09, 0.470)]
    rf = [0.012, 0.045, 0.078, 0.088, 0.100, 0.098, 0.105]
    d, sd = blob(foot, rf)
    put(edge(d, 0.013), line)
    put(edge(d), skin)
    put(edge(d) * edge(-0.18 - sd), skin_d)
    put(edge(d) * edge(sd - 0.55), skin_l)
    # wrinkles along the foot
    r = np.random.default_rng(seed)
    for k in range(26):
        u = r.uniform(0.16, 0.92)
        px, py = 0.10 + u * 0.86, 0.075 + 0.05 * r.random() + 0.11 * max(0, u - 0.8) * 5
        dd, _ = blob([(px - 0.018, py + 0.012), (px, py), (px + 0.020, py + 0.010)], 0.0024, 0.0012, 20)
        put(edge(dd) * edge(d), skin_d if k % 3 else skin_l)
    # --- the shell: a spiral of whorls round (cx, cy)
    cx, cy, R = 0.500, 0.465, 0.470
    dx, dy = x - cx, (y - cy) * 1.04
    rr = np.hypot(dx, dy) + 1e-9
    th = np.arctan2(dy, dx)
    kk = 2.25                                        # how much wider each turn gets
    a0 = -0.55                                       # where the mouth is
    n = np.log(rr / R) / math.log(kk) - ((th - a0) / TAU)
    turn = np.ceil(n)                                # 0 = the last whorl
    f = n - np.floor(n)                              # 0 at its inner seam .. 1 at the outer
    ang = ((th - a0) % TAU) + 0.0
    outer = R * kk ** (((th - a0) % TAU) / TAU - 1.0) * 1.0
    # the outline: the last whorl grows from the seam to the mouth
    rim = R * kk ** ((((th - a0) % TAU) / TAU) - 1.0)
    inside = rim - rr
    shell = edge(inside)
    put(edge(inside, 0.013), line)
    honey, pale, dk, band = (214, 148, 56), (246, 214, 140), (164, 96, 34), (92, 44, 20)
    c = np.zeros((h, w, 3)) + honey
    lum = 0.5 + 0.5 * np.cos((f - 0.60) * math.pi * 1.55)          # rounded across each whorl
    light = np.clip(0.52 + 0.48 * np.cos(th - 2.1), 0, 1)
    v = lum * 0.72 + light * 0.45 + 0.06 * noise((h, w), 7 * ss, seed + 2)
    c = lerp(c, pale, edge(v - 0.86))
    c = lerp(c, (232, 176, 86), edge(v - 0.68) * (1 - edge(v - 0.86)))
    c = lerp(c, dk, edge(0.36 - v))
    grow = np.sin((np.log(rr) * 0 + (th - TAU * n) * 0 + th + TAU * np.floor(-n)) * 26 + 2.2 * np.sin(f * 5 + th * 3))
    c = lerp(c, dk, 0.30 * edge(grow - 0.86) * edge(0.8 - f))
    for at, wd in ((0.36, 0.060), (0.66, 0.075), (0.86, 0.030)):
        c = lerp(c, band, 0.92 * sstep(wd + 0.02, wd - 0.012, np.abs(f - at + 0.012 * np.sin(th * 5))))
    seam = np.minimum(f, 1 - f) * rr * math.log(kk)
    c = lerp(c, line, sstep(0.0065, 0.0025, seam) * (rr > 0.02))
    c = lerp(c, band, sstep(0.026, 0.018, rr))
    col = np.where(shell[..., None] > 0, col * (1 - shell[..., None]) + c * shell[..., None], col)
    al = np.maximum(al, shell)
    # a gleam on the shell
    g, _ = blob([(cx - 0.235, cy + 0.050), (cx - 0.200, cy + 0.125), (cx - 0.125, cy + 0.185)], [0.003, 0.010, 0.003])
    put(edge(g) * 0.9, (255, 246, 214))
    # the lip of the mouth, thick and pale
    lx, ly = cx + math.cos(a0) * R, cy + math.sin(a0) * R / 1.04
    ix, iy = cx + math.cos(a0) * R / kk, cy + math.sin(a0) * R / kk / 1.04
    g, _ = blob([(ix + 0.004, iy - 0.004), ((lx + ix) / 2 + 0.030, (ly + iy) / 2 + 0.020), (lx + 0.006, ly + 0.002)], [0.009, 0.016, 0.013])
    put(edge(g, 0.010), line)
    put(edge(g), (244, 220, 168))
    # --- the head: feelers, eyes, cap, moustache
    hx, hy = 1.105, 0.505
    for (ex, ey, bx) in ((1.075, 0.835, 1.055), (1.235, 0.800, 1.150)):
        g, s2 = blob([(bx, hy + 0.060), ((bx + ex) / 2 - 0.004, hy + 0.20), (ex, ey)], [0.028, 0.020, 0.018])
        put(edge(g, 0.011), line)
        put(edge(g), skin)
        g2, _ = blob([(bx + 0.010, hy + 0.060), ((bx + ex) / 2 + 0.008, hy + 0.20), (ex + 0.008, ey)], [0.008, 0.005, 0.004])
        put(edge(g2) * edge(g), skin_d)
    g, s2 = blob([(hx - 0.010, hy - 0.02), (hx + 0.035, hy + 0.012), (hx + 0.085, hy - 0.012)], [0.108, 0.106, 0.088])
    put(edge(g, 0.013), line)
    put(edge(g), skin)
    put(edge(g) * edge(-0.36 - s2), skin_d)
    put(edge(g) * edge(s2 - 0.62), skin_l)
    put(edge(d) * edge(0.44 - y) * edge(x - 0.99) * 0.0, skin)
    for i, (ex, ey, lid) in enumerate(((1.075, 0.845, 0.30), (1.235, 0.810, 0.62))):
        q = 0.056 - np.hypot(x - ex, y - ey)
        put(edge(q, 0.011), line)
        put(edge(q), (250, 246, 230))
        put(edge(0.021 - np.hypot(x - ex - 0.018, y - ey + 0.010)), (40, 26, 20))
        put(edge(0.0065 - np.hypot(x - ex - 0.010, y - ey - 0.002)), (255, 255, 250))
        top = edge(q) * edge(y - (ey + 0.056 - 0.112 * lid) - 0.02 * (x - ex))
        put(top, skin)
        ln = edge(q) * sstep(0.0060, 0.0030, np.abs(y - (ey + 0.056 - 0.112 * lid) - 0.02 * (x - ex)))
        put(ln, line)
    # the cap sits on the head behind the feelers' feet
    cap = [(hx - 0.115, hy + 0.066), (hx - 0.060, hy + 0.132), (hx + 0.040, hy + 0.150), (hx + 0.120, hy + 0.100)]
    g, s2 = blob(cap, [0.030, 0.056, 0.058, 0.034])
    put(edge(g, 0.012), line)
    green, green_d, green_l = (74, 98, 62), (46, 64, 40), (112, 138, 88)
    put(edge(g), green)
    put(edge(g) * edge(-0.10 - s2), green_d)
    put(edge(g) * edge(s2 - 0.62), green_l)
    for k in range(7):                               # checks in the cloth
        u = hx - 0.11 + k * 0.040
        put(edge(g) * sstep(0.0030, 0.0012, np.abs(x - u - 0.25 * (y - hy - 0.1))) * 0.7, green_d)
        put(edge(g) * sstep(0.0026, 0.0010, np.abs(y - hy - 0.045 - k * 0.026 + 0.10 * (x - hx))) * 0.6, green_d)
    g, _ = blob([(hx + 0.080, hy + 0.078), (hx + 0.160, hy + 0.070), (hx + 0.225, hy + 0.040)], [0.020, 0.026, 0.012])
    put(edge(g, 0.011), line)
    put(edge(g), green_d)
    put(edge(0.012 - np.hypot(x - hx - 0.02, y - hy - 0.205)), green_d)
    # a mouth and the moustache, two fat strokes that turn up at the ends
    mx, my = hx + 0.118, hy - 0.030
    for s in (-1, 1):
        g, s2 = blob([(mx + s * 0.004, my + 0.006), (mx + s * 0.044, my - 0.020), (mx + s * 0.090, my - 0.006), (mx + s * 0.110, my + 0.034)], [0.020, 0.028, 0.015, 0.004])
        put(edge(g, 0.008), line)
        put(edge(g), (150, 146, 136))
        put(edge(g) * edge(s2 - 0.42), (206, 202, 190))
        put(edge(g) * edge(-0.50 - s2), (104, 98, 92))
    g, _ = blob([(mx - 0.030, my - 0.058), (mx + 0.004, my - 0.070), (mx + 0.040, my - 0.056)], [0.004, 0.006, 0.003])
    put(edge(g), line)
    # bristles, and what the weather has taken
    streak = nd.gaussian_filter1d(noise((h, w), 1.1, seed + 5), 16 * ss, axis=1)
    streak /= streak.std()
    col = col * np.clip(1 + 0.045 * streak + 0.04 * noise((h, w), 40, seed + 6), 0.8, 1.2)[..., None]
    gone = 0.55 * noise((h, w), 2.2 * ss, seed + 7) + 0.62 * noise((h, w), 34, seed + 8) + 0.4 * streak
    al = al * (1 - np.clip((gone - 1.85) * 3.0, 0, 1))
    im = Image.fromarray(np.dstack([np.clip(col, 0, 255), np.clip(al, 0, 1) * 255]).astype(np.uint8), "RGBA")
    return im.resize((w // ss, h // ss), Image.BOX)


# ------------------------------------------------------------------ paper, enamel, glass

def paper(w, h, seed, tone=(232, 216, 178), old=1.0):
    yy, xx = np.mgrid[0:h, 0:w]
    a = np.zeros((h, w, 3)) + np.array(tone)
    a *= (1 + 0.035 * noise((h, w), 1.0, seed) + 0.05 * old * noise((h, w), 24, seed + 1))[..., None]
    m = np.minimum(np.minimum(xx, w - 1 - xx), np.minimum(yy, h - 1 - yy))
    a = lerp(a, np.array((176, 132, 78)), 0.45 * old * np.exp(-m / 9.0) * (0.6 + 0.4 * np.clip(noise((h, w), 12, seed + 2), -1, 1)))
    return Image.fromarray(np.clip(a, 0, 255).astype(np.uint8)).convert("RGBA")


def centred(d, w, y, text, f, fill, spacing=0):
    if spacing:
        tot = sum(f.getlength(c) + spacing for c in text) - spacing
        x = (w - tot) / 2
        for c in text:
            d.text((x, y), c, font=f, fill=fill, anchor="lm")
            x += f.getlength(c) + spacing
    else:
        d.text((w / 2, y), text, font=f, fill=fill, anchor="mm")


def dial(n=500):
    """The scale's face: sixteen pounds round, a mark every tenth of one."""
    ss = 2
    m = n * ss
    yy, xx = np.mgrid[0:m, 0:m]
    c = (m - 1) / 2
    r = np.hypot(xx - c, yy - c) / c
    a = np.zeros((m, m, 3)) + np.array((240, 234, 214))
    a *= (1 + 0.03 * noise((m, m), 40, 4))[..., None]
    a = lerp(a, np.array((205, 180, 130)), 0.5 * sstep(0.72, 1.02, r) * (0.7 + 0.3 * np.clip(noise((m, m), 30, 6), -1, 1)))
    im = Image.fromarray(np.clip(a, 0, 255).astype(np.uint8)).convert("RGBA")
    d = ImageDraw.Draw(im)
    ink = (34, 30, 30, 255)
    red = (168, 30, 20, 255)
    full = math.radians(330)
    for k in range(161):
        ang = k / 160 * full
        big, mid = k % 20 == 0, k % 10 == 0
        r0 = 0.760 if big else (0.805 if mid else (0.835 if k % 2 == 0 else 0.850))
        wd = (7 if big else 4 if mid else 2) * ss
        s_, c_ = math.sin(ang), math.cos(ang)
        d.line((c + s_ * r0 * c, c - c_ * r0 * c, c + s_ * 0.895 * c, c - c_ * 0.895 * c), fill=red if k == 0 else ink, width=wd)
        if big:
            f = font("Nunito.ttf", 40 * ss, 900)
            d.text((c + s_ * 0.655 * c, c - c_ * 0.655 * c), str(k // 10), font=f, fill=red if k == 0 else ink, anchor="mm")
    d.ellipse((c - 0.915 * c, c - 0.915 * c, c + 0.915 * c, c + 0.915 * c), outline=ink, width=3 * ss)
    centred(d, m, c - 0.36 * c, "HONEST", font("Fredoka.ttf", 30 * ss, 600), red, 3 * ss)
    centred(d, m, c + 0.33 * c, "snail scale", font("Fredoka.ttf", 26 * ss, 500), ink)
    centred(d, m, c + 0.46 * c, "lb", font("Nunito.ttf", 32 * ss, 800), ink)
    im = im.resize((n, n), Image.BOX)
    return im


def plate(text):
    """A licence plate, twice as wide as it is high: pressed letters, a snail between them, the state's motto."""
    w, h = 300, 150
    green, dark = (30, 84, 62, 255), (22, 58, 46, 255)
    im = Image.new("RGBA", (w, h), (236, 234, 220, 255))
    d = ImageDraw.Draw(im)
    d.rounded_rectangle((3, 3, w - 4, h - 4), 13, outline=green, width=5)
    centred(d, w, 24, "SNAIL HOLLOW", font("Nunito.ttf", 21, 900), green, 1.5)
    centred(d, w, h - 21, "THE SLOW STATE", font("Nunito.ttf", 17, 900), green, 1.5)
    a, b = text.split("-")
    size = 62
    while True:                                            # as tall as fits between the edges
        f = font("Nunito.ttf", size, 900)
        la, lb = f.getlength(a), f.getlength(b)
        if la + lb + 40 <= w - 34:
            break
        size -= 1
    x = (w - la - lb - 40) / 2
    for q, col in ((2, (188, 186, 172, 255)), (0, dark)):
        d.text((x + q, h / 2 + 2 + q), a, font=f, fill=col, anchor="lm")
        d.text((x + la + 40 + q, h / 2 + 2 + q), b, font=f, fill=col, anchor="lm")
    snail(d, x + la + 19, h / 2 + 7, 18, False, (150, 108, 62, 255), (190, 78, 34, 255), (84, 42, 24, 255))
    for x in (44, w - 45):                                 # its bolts, and the tag of the year
        d.ellipse((x - 6, 17, x + 6, 29), fill=(150, 146, 136, 255), outline=(92, 88, 80, 255), width=2)
    d.rounded_rectangle((w - 50, h - 36, w - 16, h - 12), 3, fill=(206, 132, 34, 255))
    d.text((w - 33, h - 24), "87", font=font("Nunito.ttf", 18, 900), fill=(40, 26, 12, 255), anchor="mm")
    a = np.asarray(im).astype(float)
    mud = noise((h, w), 9, 8) * 0.6 + noise((h, w), 2, 9) * 0.5 + np.linspace(-0.6, 1.0, h)[:, None]
    a[..., :3] = lerp(a[..., :3], np.array((120, 98, 66)), 0.75 * sstep(0.6, 1.9, mud))
    return Image.fromarray(a.astype(np.uint8), "RGBA")


def licence():
    w, h = 300, 410
    im = paper(w, h, 21)
    d = ImageDraw.Draw(im)
    ink, red = (52, 40, 34, 255), (150, 34, 26, 255)
    d.rectangle((14, 14, w - 15, h - 15), outline=ink, width=3)
    d.rectangle((20, 20, w - 21, h - 21), outline=ink, width=1)
    centred(d, w, 52, "TOWN OF SNAIL HOLLOW", font("Nunito.ttf", 18, 800), ink)
    centred(d, w, 92, "LICENSE", font("Fredoka.ttf", 46, 600), ink, 1)
    f = font("Nunito.ttf", 17, 600)
    for i, t in enumerate(("The holder of this,", "", "may buy snails", "within town limits", "at a fair price.", "", "No hurrying.")):
        centred(d, w, 140 + i * 25, t, f if t != "No hurrying." else font("Nunito.ttf", 19, 900), ink)
    centred(d, w, 165, "Earl", font("Fredoka.ttf", 27, 500), (38, 52, 110, 255))
    st = Image.new("RGBA", (130, 130), (0, 0, 0, 0))
    e = ImageDraw.Draw(st)
    e.ellipse((6, 6, 123, 123), outline=red, width=4)
    e.ellipse((16, 16, 113, 113), outline=red, width=2)
    e.text((65, 48), "1987", font=font("Nunito.ttf", 27, 900), fill=red, anchor="mm")
    pts = [(65 + math.cos(a) * (17 - a * 1.05), 82 + math.sin(a) * (17 - a * 1.05)) for a in np.linspace(0, 14, 90)]
    e.line(pts, fill=red, width=3)
    st = st.rotate(14, Image.BICUBIC)
    sa = np.asarray(st).astype(float)
    sa[..., 3] *= np.clip(0.75 + 0.3 * noise((130, 130), 2, 3), 0, 1)
    st = Image.fromarray(sa.astype(np.uint8), "RGBA")
    im.alpha_composite(st, (w - 146, h - 128))
    d.line((40, h - 52, 140, h - 58), fill=(38, 52, 110, 255), width=2)
    d.line([(46 + k * 6, h - 66 - 9 * math.sin(k * 1.7) - k * 0.4) for k in range(15)], fill=(38, 52, 110, 255), width=3)
    return im


def label(lines, w, h, seed, edge=RED, tone=(240, 230, 200)):
    im = paper(w, h, seed, tone, 0.7)
    d = ImageDraw.Draw(im)
    d.rounded_rectangle((6, 6, w - 7, h - 7), 10, outline=tuple(edge) + (255,), width=4)
    for (t, size, y, col, fnt, wg) in lines:
        centred(d, w, y, t, font(fnt, size, wg), tuple(col) + (255,))
    return im


def sticker_oval():
    ss = 3
    im = Image.new("RGBA", (150 * ss, 100 * ss), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    d.ellipse((2 * ss, 2 * ss, 147 * ss, 97 * ss), fill=(236, 234, 224, 255), outline=(28, 28, 28, 255), width=5 * ss)
    snail(d, 71 * ss, 52 * ss, 48 * ss, False, (60, 54, 46, 255), (190, 78, 34, 255), (84, 42, 24, 255))
    return im.resize((150, 100), Image.LANCZOS)


def sticker_5():
    """The van's own speed limit."""
    im = Image.new("RGBA", (112, 140), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    d.rounded_rectangle((1, 1, 110, 138), 11, fill=(240, 238, 230, 255))
    d.rounded_rectangle((6, 6, 105, 133), 8, outline=(26, 26, 26, 255), width=3)
    for t, y in (("SPEED", 25), ("LIMIT", 47)):
        d.text((56, y), t, font=font("Nunito.ttf", 24, 900), fill=(26, 26, 26, 255), anchor="mm")
    d.text((56, 93), "5", font=font("Nunito.ttf", 76, 900), fill=(26, 26, 26, 255), anchor="mm")
    return im


def two_lines(a, b, w, h, face, shade, ha, hb, seed, ya, yb, fa="Fredoka.ttf", fb="Fredoka.ttf"):
    im = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    im.alpha_composite(brushed(a, (w, h), face, shade, ha, seed, down=ya, fnt=fa))
    im.alpha_composite(brushed(b, (w, h), face, None, hb, seed + 9, down=yb, fnt=fb, wght=500))
    return im


def advert():
    w, h = 1400, 520
    im = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    m = mascot(500, 3)
    im.alpha_composite(m, (0, 12))
    for text, hl, y, sd, face, shade in (("EARL'S", 118, 0.205, 31, RED, DARK), ("ESCARGOT", 88, 0.545, 37, RED, DARK), ("snails bought for cash", 40, 0.825, 43, DARK, None)):
        q = brushed(text, (720, 200), face, shade, hl, sd, wght=600 if hl > 60 else 500, tight=0.05 if hl > 60 else 0.03, weather=1.0 if hl > 60 else 0.35)
        im.alpha_composite(q, (678, int(y * h) - 100))
    return im


def fill_under(im):
    """The colour carried on under the clear parts, so the edges stay clean when it is made smaller."""
    a = np.asarray(im).copy()
    k = a[..., 3] > 40
    if k.all() or not k.any():
        return im
    idx = nd.distance_transform_edt(~k, return_distances=False, return_indices=True)
    a[..., :3] = a[idx[0], idx[1], :3]
    return Image.fromarray(a, "RGBA")


def main():
    parts = {
        "oldal": advert(),
        "tabla": brushed("WE BUY SNAILS", (1536, 216), RED, DARK, 118, 51, wght=620),
        "szamlap": dial(460),
        "pult": brushed("FAIR PRICES · CASH", (1000, 108), CREAM, DARK, 61, 61),
        "lassan": brushed("SLOW & STEADY", (420, 84), RED, None, 34, 71, wght=560),
        "tovabb": brushed("GETS THE SNAIL", (420, 84), RED, None, 34, 73, wght=560),
        "ajto": two_lines("EARL", "snail buyer", 330, 150, RED, None, 58, 27, 81, -0.17, 0.27),
        "jelveny": brushed("Meander", (300, 92), CREAM, None, 42, 91, wght=520),
        "rendszam": plate("SNL-042").resize((240, 120), Image.LANCZOS),
        "engedely": licence().resize((246, 336), Image.LANCZOS),
        "gizi": label([("MABEL", 54, 48, RED, "Fredoka.ttf", 600), ("not for sale!", 27, 98, DARK, "Nunito.ttf", 800)], 220, 130, 33),
        "nyitva": label([("OPEN", 66, 60, (36, 84, 48), "Fredoka.ttf", 600)], 280, 116, 35, (36, 84, 48)),
        "h": sticker_oval(), "otos": sticker_5(),
    }
    sheet = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    where = {"_": [W, H]}
    # each into the free corner that fits it best, the largest first
    free = [(0, 0, W, H)]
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
    sheet.save(os.path.join(TEX, "kocsi.png"), optimize=True)
    json.dump(where, open(os.path.join(ROOT, "tools/blender/kocsi.json"), "w"), indent=0)
    print("kocsi.png", where)
    return sheet


if __name__ == "__main__":
    main()
