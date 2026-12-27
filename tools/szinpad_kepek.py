#!/usr/bin/env python3
"""The painted backdrop of the Snail Festival's stage, the way a village painter does it with house paint
and a wide brush: the moon over Csigaháza, and before it the Golden Snail.

  python3 tools/szinpad_kepek.py     writes assets/textures/szinpad_kep.png
"""
import math
import os

import numpy as np
from PIL import Image, ImageDraw, ImageFilter
from scipy import ndimage as nd

from kocsi_kepek import font, lerp, sstep
from lettering import ROOT, TAU, noise, spline

W, H = 1536, 640
K = 2                                    # drawn twice as large


def brush(shape, seed, long=46, thin=1.6):
    """The marks of a wide brush drawn sideways."""
    r = np.random.default_rng(seed)
    n = nd.gaussian_filter(r.standard_normal(shape), (thin, long), mode="wrap")
    return n / n.std()


def golden(h, seed=5):
    """The Golden Snail, looking up to the right."""
    w = int(h * 1.45)
    yy, xx = np.mgrid[0:h, 0:w].astype(float)
    x, y = xx / h, 1 - yy / h
    x = x + noise((h, w), 40, seed) * 0.0020
    y = y + noise((h, w), 40, seed + 1) * 0.0020
    col, al = np.zeros((h, w, 3)), np.zeros((h, w))

    def put(m, c):
        nonlocal col, al
        m = np.clip(m, 0, 1)
        col = col * (1 - m[..., None]) + np.asarray(c, float) * m[..., None]
        al = np.maximum(al, m)

    def stroke(pts, r0, n=140):
        P = spline(pts, n)
        r = np.interp(np.linspace(0, 1, len(P)), np.linspace(0, 1, len(r0)), r0)
        best, side = np.full((h, w), -9.0), np.zeros((h, w))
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
    edge = lambda d, o=0.0: sstep(-0.0016, 0.0016, d + o)
    line, skin, dark, light = (66, 34, 20), (232, 196, 130), (190, 140, 78), (252, 232, 184)
    foot = [(0.03, 0.075), (0.22, 0.092), (0.52, 0.110), (0.82, 0.125), (1.00, 0.215), (1.09, 0.390), (1.15, 0.540)]
    rad = [0.008, 0.045, 0.078, 0.090, 0.098, 0.090, 0.098]
    # the feelers behind the head, then the foot
    for tip, base, eye in (((1.355, 0.840), (1.20, 0.600), 0.036), ((1.190, 0.905), (1.13, 0.620), 0.036)):
        d, sd = stroke([base, ((base[0] + tip[0]) / 2 + 0.012, (base[1] + tip[1]) / 2 - 0.012), tip], [0.030, 0.020, 0.018])
        put(edge(d, 0.011), line)
        put(edge(d), skin)
        d, _ = stroke([tip, (tip[0] + 0.001, tip[1])], [eye, eye], 4)
        put(edge(d, 0.011), line)
        put(edge(d), (252, 248, 236))
        d, _ = stroke([(tip[0] + 0.008, tip[1] + 0.006), (tip[0] + 0.009, tip[1] + 0.006)], [0.019, 0.019], 4)
        put(edge(d), (40, 24, 20))
        d, _ = stroke([(tip[0] + 0.014, tip[1] + 0.014), (tip[0] + 0.015, tip[1] + 0.014)], [0.006, 0.006], 4)
        put(edge(d), (255, 255, 255))
    d, sd = stroke(foot, rad)
    put(edge(d, 0.012), line)
    put(edge(d), skin)
    put(edge(d) * edge(-0.22 - sd), dark)
    put(edge(d) * edge(sd - 0.52), light)
    r = np.random.default_rng(seed)
    for k in range(30):
        u = r.uniform(0.12, 0.90)
        px, py = 0.08 + u * 0.88, 0.070 + 0.05 * r.random() + 0.5 * max(0.0, u - 0.82)
        dd, _ = stroke([(px - 0.017, py + 0.010), (px, py), (px + 0.018, py + 0.009)], [0.0022, 0.0030, 0.0012], 20)
        put(edge(dd) * edge(d), dark if k % 3 else light)
    # its smile, a rosy cheek
    dd, _ = stroke([(1.165, 0.487), (1.200, 0.470), (1.232, 0.492)], [0.003, 0.0052, 0.003], 40)
    put(edge(dd), line)
    dd, _ = stroke([(1.128, 0.500), (1.129, 0.500)], [0.026, 0.026], 4)
    put(edge(dd) * 0.55, (222, 104, 74))
    # the shell
    cx, cy, R, kk, a0 = 0.500, 0.520, 0.440, 2.20, -0.60
    dx, dy = x - cx, (y - cy) * 1.03
    rr, th = np.hypot(dx, dy) + 1e-9, np.arctan2(dy, dx)
    u = ((th - a0) % TAU) / TAU
    n = np.log(rr / R) / math.log(kk) - (th - a0) / TAU
    f = n - np.floor(n)
    inside = R * kk ** (u - 1.0) - rr
    shell = edge(inside)
    put(edge(inside, 0.013), line)
    lum = 0.5 + 0.5 * np.cos((f - 0.60) * math.pi * 1.5)
    v = lum * 0.74 + 0.44 * np.clip(0.5 + 0.5 * np.cos(th - 2.0), 0, 1) + 0.07 * noise((h, w), 16, seed + 2)
    c = np.zeros((h, w, 3)) + (226, 158, 34)
    c = lerp(c, (250, 200, 74), edge(v - 0.64))
    c = lerp(c, (255, 234, 150), edge(v - 0.84))
    c = lerp(c, (255, 250, 220), edge(v - 0.99))
    c = lerp(c, (178, 104, 22), edge(0.40 - v))
    ribs = np.sin(th * 34 + 2.4 * np.sin(f * 4 + th * 2))
    c = lerp(c, (178, 104, 22), 0.34 * edge(ribs - 0.80) * edge(0.85 - f))
    seam = np.minimum(f, 1 - f) * rr * math.log(kk)
    c = lerp(c, line, sstep(0.0072, 0.0030, seam) * (rr > 0.018))
    c = lerp(c, (178, 104, 22), sstep(0.026, 0.017, rr))
    # a row of painted dots runs along the last whorl, and red hearts
    for i in range(22):
        q = i / 22
        a = a0 + TAU * q
        rad_ = R * kk ** (q - 1.0) * 0.86
        d_ = 0.0125 * kk ** (q - 1.0) * 1.3 - np.hypot(dx - rad_ * math.cos(a), dy - rad_ * math.sin(a))
        c = lerp(c, (168, 36, 26) if i % 2 else (255, 246, 214), edge(d_))
    col = col * (1 - shell[..., None]) + c * shell[..., None]
    al = np.maximum(al, shell)
    lx, ly = cx + math.cos(a0) * R, cy + math.sin(a0) * R / 1.03
    ix, iy = cx + math.cos(a0) * R / kk, cy + math.sin(a0) * R / kk / 1.03
    g, _ = stroke([(ix, iy), ((lx + ix) / 2 + 0.030, (ly + iy) / 2 + 0.022), (lx, ly)], [0.010, 0.018, 0.014])
    put(edge(g, 0.010), line)
    put(edge(g), (255, 236, 190))
    return np.dstack([col, al * 255])


def sunflower(d, x, y, s, a, turn=0.0):
    """A sunflower as a sign painter does it: (x, y) its foot, a its lean, turn the way its face looks."""
    ca, sa = math.cos(a), math.sin(a)
    P = lambda u, v: ((x + (u * ca + v * sa) * s) * K, (y - (v * ca - u * sa) * s) * K)
    curve = lambda pts, n=30: [P(*p) for p in spline(pts, n)]
    green, pale = (38, 92, 46), (112, 156, 82)
    d.line(curve([(0, 0), (0.04, 0.5), (0, 1.12)]), fill=green, width=int(0.062 * s * K))
    for m, v0 in ((1, 0.26), (-1, 0.44), (1, 0.66)):          # heart-shaped leaves, one above the other
        d.polygon(curve([(0.02, v0), (0.18 * m, v0 + 0.17), (0.40 * m, v0 + 0.16), (0.53 * m, v0 - 0.03), (0.32 * m, v0 - 0.06), (0.12 * m, v0 - 0.05), (0.02, v0)], 50), fill=green)
        d.line(curve([(0.02, v0), (0.22 * m, v0 + 0.05), (0.46 * m, v0 + 0.00)]), fill=pale, width=max(1, int(0.016 * s * K)))
    cx, cy = 0.03 * turn, 1.30
    for ring, n, r0, r1, col in ((0, 17, 0.16, 0.46, (198, 116, 22)), (1, 17, 0.15, 0.42, (244, 182, 40)), (2, 15, 0.14, 0.31, (255, 214, 92))):
        for i in range(n):
            t = TAU * (i + ring * 0.5) / n
            ux, uy = math.cos(t), math.sin(t)
            q = r1 * (0.93 + 0.07 * math.sin(i * 2.9 + ring))
            wd = 0.066 - 0.010 * ring
            m_ = (r0 + q) * 0.52
            d.polygon(curve([(cx + ux * r0, cy + uy * r0), (cx + ux * m_ - uy * wd, cy + uy * m_ + ux * wd), (cx + ux * q, cy + uy * q), (cx + ux * m_ + uy * wd, cy + uy * m_ - ux * wd), (cx + ux * r0, cy + uy * r0)], 26), fill=col)
    for r, col in ((0.205, (70, 38, 20)), (0.150, (104, 58, 26)), (0.085, (62, 34, 18))):
        c = P(cx, cy)
        d.ellipse([c[0] - r * s * K, c[1] - r * s * K, c[0] + r * s * K, c[1] + r * s * K], fill=col)
    for i in range(70):                                       # its seeds, in the spiral they grow in
        t, r = i * 2.39996, 0.022 * math.sqrt(i) * 1.02
        c = P(cx + math.cos(t) * r, cy + math.sin(t) * r)
        q = 0.0085 * s * K
        d.ellipse([c[0] - q, c[1] - q, c[0] + q, c[1] + q], fill=(206, 140, 58) if i > 24 else (150, 92, 40))


def hills(rows, seed, base, amp, freq):
    """A line of hills: the height of its top at every column."""
    x = np.arange(W * K) / (W * K)
    r = np.random.default_rng(seed)
    y = np.zeros_like(x)
    for i in range(4):
        y += amp * 0.6 ** i * np.sin(TAU * (freq * 1.9 ** i * x + r.random()))
    return base + y


def main():
    w, h = W * K, H * K
    yy, xx = np.mgrid[0:h, 0:w].astype(float)
    v = yy / h
    streak = brush((h, w), 1, 90, 3.2)
    t = v + 0.030 * streak
    a = np.zeros((h, w, 3)) + (24, 32, 78)
    for lo, hi, c in ((0.10, 0.38, (52, 48, 112)), (0.34, 0.60, (150, 72, 104)), (0.52, 0.74, (238, 140, 70)), (0.70, 0.86, (252, 196, 112))):
        a = lerp(a, c, sstep(lo, hi, t))
    # the moon, with a ring of rays
    mx, my, mr = w * 0.5, h * 0.520, h * 0.330
    ang = np.arctan2(yy - my, xx - mx)
    rr = np.hypot(xx - mx, yy - my) / mr + 0.006 * noise((h, w), 30, 3)
    rays = 0.5 + 0.5 * np.cos(ang * 28)
    a = lerp(a, (255, 214, 120), 0.72 * sstep(0.42, 0.62, rays) * sstep(1.05, 1.08, rr) * sstep(1.62, 1.16, rr))
    a = lerp(a, (255, 236, 170), 0.55 * sstep(1.075, 1.055, rr))
    a = lerp(a, (252, 226, 146), sstep(1.0, 0.985, rr))
    a = lerp(a, (236, 196, 112), 0.6 * sstep(0.35, 0.9, noise((h, w), 40, 8)) * sstep(1.0, 0.985, rr))
    im = Image.fromarray(np.clip(a, 0, 255).astype(np.uint8))
    d = ImageDraw.Draw(im)
    rnd = np.random.default_rng(4)
    for i in range(54):
        x, y = rnd.uniform(0.03, 0.97) * w, rnd.uniform(0.20, 0.52) * h
        if math.hypot(x - mx, y - my) < mr * 1.45:
            continue
        s = rnd.uniform(5, 13) * K
        a0 = rnd.uniform(0, 1)
        d.polygon([(x + math.cos(a0 + TAU * q / 8) * s * (1 if q % 2 else 0.36), y + math.sin(a0 + TAU * q / 8) * s * (1 if q % 2 else 0.36)) for q in range(8)], fill=(255, 238, 186))
    # hills behind hills, and Snail Hollow on the second
    tops = [hills(0, 2, h * 0.735, h * 0.030, 1.3), hills(0, 7, h * 0.800, h * 0.022, 0.9), hills(0, 12, h * 0.885, h * 0.016, 1.6)]
    tone = [(92, 78, 104), (52, 74, 66), (36, 66, 40)]
    for k, (top, c) in enumerate(zip(tops, tone)):
        d.polygon([(0, h)] + [(x, top[x]) for x in range(0, w, 4)] + [(w, top[-1]), (w, h)], fill=c)
        if k == 1:
            lit = (255, 214, 96)

            def house(x, s, wall=(240, 228, 200), roof=(88, 60, 58)):
                x *= w
                y = top[int(x)] + 8 * K
                q = s * K
                d.rectangle([x, y - 0.55 * q, x + 1.5 * q, y], fill=wall)
                d.polygon([(x - 0.12 * q, y - 0.52 * q), (x + 0.12 * q, y - 1.05 * q), (x + 1.38 * q, y - 1.05 * q), (x + 1.62 * q, y - 0.52 * q)], fill=roof)
                for i in (0.2, 0.68, 1.12):
                    d.rectangle([x + i * q, y - 0.40 * q, x + (i + 0.20) * q, y - 0.16 * q], fill=lit)
                d.rectangle([x + 1.0 * q, y - 1.28 * q, x + 1.14 * q, y - 0.98 * q], fill=(140, 58, 42))
                d.line([(x - 0.12 * q, y - 0.535 * q), (x + 1.62 * q, y - 0.535 * q)], fill=(250, 244, 226), width=int(1.4 * K))
            for x, s, *c in ((0.115, 34, (222, 226, 214)), (0.150, 40, (232, 206, 150)), (0.262, 38), (0.300, 32, (176, 196, 196)), (0.700, 36), (0.800, 34, (226, 178, 150)), (0.850, 38, (222, 226, 214))):
                house(x, s, *c)
            # a red barn and its silo
            x, y, q = 0.738 * w, top[int(0.738 * w)] + 8 * K, 50 * K
            d.rectangle([x + 1.62 * q, y - 1.42 * q, x + 2.02 * q, y], fill=(196, 190, 176))
            d.pieslice([x + 1.62 * q, y - 1.64 * q, x + 2.02 * q, y - 1.20 * q], 180, 360, fill=(120, 122, 124))
            d.polygon([(x, y), (x, y - 0.70 * q), (x + 0.20 * q, y - 1.08 * q), (x + 0.72 * q, y - 1.34 * q), (x + 1.24 * q, y - 1.08 * q), (x + 1.44 * q, y - 0.70 * q), (x + 1.44 * q, y)], fill=(150, 36, 28))
            d.line([(x - 0.08 * q, y - 0.62 * q), (x + 0.18 * q, y - 1.10 * q), (x + 0.72 * q, y - 1.38 * q), (x + 1.26 * q, y - 1.10 * q), (x + 1.52 * q, y - 0.62 * q)], fill=(84, 58, 56), width=5 * K)
            cream = (250, 240, 220)
            d.rectangle([x + 0.42 * q, y - 0.58 * q, x + 1.02 * q, y], outline=cream, width=2 * K)
            d.line([(x + 0.42 * q, y - 0.58 * q), (x + 1.02 * q, y)], fill=cream, width=2 * K)
            d.line([(x + 1.02 * q, y - 0.58 * q), (x + 0.42 * q, y)], fill=cream, width=2 * K)
            d.rectangle([x + 0.60 * q, y - 1.00 * q, x + 0.84 * q, y - 0.78 * q], fill=lit)
            # the church
            x, y, q = 0.205 * w, top[int(0.205 * w)] + 8 * K, 44 * K
            wall, roof = (250, 244, 228), (92, 84, 92)
            d.rectangle([x, y - 0.9 * q, x + 1.5 * q, y], fill=wall)
            d.polygon([(x - 0.05 * q, y - 0.88 * q), (x + 0.1 * q, y - 1.45 * q), (x + 1.4 * q, y - 1.45 * q), (x + 1.58 * q, y - 0.88 * q)], fill=roof)
            d.rectangle([x - 0.56 * q, y - 1.75 * q, x + 0.02 * q, y], fill=wall)                       # the tower, the belfry on it, the white spire
            d.rectangle([x - 0.62 * q, y - 1.80 * q, x + 0.08 * q, y - 1.70 * q], fill=(214, 206, 190))
            d.rectangle([x - 0.47 * q, y - 2.24 * q, x - 0.07 * q, y - 1.78 * q], fill=wall)
            d.polygon([(x - 0.53 * q, y - 2.22 * q), (x - 0.27 * q, y - 3.75 * q), (x - 0.01 * q, y - 2.22 * q)], fill=(236, 230, 214))
            d.rectangle([x - 0.35 * q, y - 2.12 * q, x - 0.19 * q, y - 1.88 * q], fill=(70, 52, 60))
            d.ellipse([x - 0.43 * q, y - 1.60 * q, x - 0.11 * q, y - 1.28 * q], fill=(252, 248, 236), outline=(60, 40, 30), width=2 * K)
            for i in (0.3, 0.75, 1.15):
                d.pieslice([x + (i - 0.1) * q, y - 0.66 * q, x + (i + 0.1) * q, y - 0.46 * q], 180, 360, fill=lit)
                d.rectangle([x + (i - 0.1) * q, y - 0.56 * q, x + (i + 0.1) * q, y - 0.24 * q], fill=lit)
    # the snail itself
    g = golden(int(h * 0.69))
    gi = Image.fromarray(np.clip(g, 0, 255).astype(np.uint8), "RGBA")
    im.paste(gi, (int(w * 0.5 - gi.width * 0.490), int(h * 0.962 - gi.height)), gi)
    d = ImageDraw.Draw(im)
    # grass in front, and sunflowers in both corners
    for i in range(520):
        x = rnd.uniform(0, w)
        y = tops[2][int(x) % w] + rnd.uniform(0.02, 0.12) * h
        s = rnd.uniform(9, 22) * K
        d.line([(x, y), (x + rnd.uniform(-6, 6) * K, y - s)], fill=[(58, 104, 52), (80, 132, 62), (28, 54, 34)][i % 3], width=int(rnd.uniform(2, 4) * K))
    for x, y, s, a0 in ((232, 640, 100, -0.14), (150, 634, 128, 0.14), (72, 626, 168, -0.08), (W - 232, 640, 100, 0.14), (W - 150, 634, 128, -0.14), (W - 72, 626, 168, 0.08)):
        sunflower(d, x, y, s, a0, 1.0 if x < W / 2 else -1.0)
    # the ribbon over it all, with the name of the thing
    f = font("Fredoka.ttf", 100 * K, 700)
    word = "SNAIL FESTIVAL"
    cx, R = w * 0.5, h * 2.6
    cy = h * 0.128 + R
    span = 0.318
    hb = 66 * K
    red, deep = (170, 32, 26), (110, 18, 18)
    P = lambda a_, r: (cx + math.sin(a_) * r, cy - math.cos(a_) * r)
    for m in (1, -1):
        e = m * span
        d.polygon([P(e * 0.93, R - hb * 1.55), P(e * 1.19, R - hb * 1.62), P(e * 1.12, R - hb * 0.72), P(e * 1.20, R + hb * 0.10), P(e * 0.93, R + hb * 0.24)], fill=deep)
        d.polygon([P(e * 0.93, R - hb * 1.0), P(e, R - hb), P(e * 0.93, R - hb * 1.55)], fill=(66, 10, 12))
    arc = np.linspace(-span, span, 80)
    d.polygon([P(q, R + hb) for q in arc] + [P(q, R - hb) for q in arc[::-1]], fill=red)
    for r_ in (R + hb * 0.84, R - hb * 0.84):
        d.line([P(q, r_) for q in arc], fill=(246, 206, 110), width=5 * K)
    lens = [f.getlength(c) * 1.02 for c in word]
    tot = sum(lens)
    at = -tot / 2
    for c, l in zip(word, lens):
        q = (at + l / 2) / R
        t_ = Image.new("L", (int(190 * K), int(190 * K)), 0)
        td = ImageDraw.Draw(t_)
        td.text((95 * K, 95 * K), c, font=f, fill=255, anchor="ls" if False else "mm")
        t_ = t_.rotate(-math.degrees(q), Image.BICUBIC)
        px, py = P(q, R - (6 * K if c != "Á" else -4 * K))
        for off, colr in ((5 * K, (70, 10, 12)), (0, (252, 236, 196))):
            im.paste(Image.new("RGB", t_.size, colr), (int(px - 95 * K + off), int(py - 95 * K + off)), t_)
        at += l
    # a dotted frame
    d = ImageDraw.Draw(im)
    for r_, c, wd in ((8, (246, 206, 110), 7), (22, (170, 32, 26), 5)):
        d.rectangle([r_ * K, r_ * K, w - r_ * K, h - r_ * K], outline=c, width=wd * K)
    # house paint on boards that have been out in the weather: brush marks, seams between the boards, chips
    a = np.asarray(im.filter(ImageFilter.GaussianBlur(0.8)), float)
    a = a * (1 + 0.035 * streak[..., None] + 0.03 * noise((h, w), 2.2, 9)[..., None])
    a = np.asarray(Image.fromarray(np.clip(a, 0, 255).astype(np.uint8)).resize((W, H), Image.LANCZOS), float)
    yy, xx = np.mgrid[0:H, 0:W].astype(float)
    seams = np.abs(((yy + 1.2 * noise((H, W), 60, 2)) % 91.5) - 45.7)
    a = a * (1 - 0.55 * sstep(1.9, 0.6, seams))[..., None] + 0
    a = a * (1 + 0.10 * sstep(4.5, 2.2, np.abs(((yy - 3.5) % 91.5) - 45.7)))[..., None]
    wood = np.array([150, 126, 100]) * (0.9 + 0.10 * brush((H, W), 12, 30, 1.0))[..., None]
    n = noise((H, W), 2.4, 21) + 0.8 * noise((H, W), 14, 22) + 1.1 * sstep(6, 1, seams) + 0.9 * sstep(26, 4, np.minimum(np.minimum(xx, W - xx), np.minimum(yy, H - yy)))
    chip = sstep(3.05, 3.35, n)
    a = lerp(a, wood, chip)
    Image.fromarray(np.clip(a, 0, 255).astype(np.uint8)).save(os.path.join(ROOT, "assets/textures/szinpad_kep.png"), optimize=True)


if __name__ == "__main__":
    main()
