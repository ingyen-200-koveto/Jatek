#!/usr/bin/env python3
"""Grandad's map of the snail country, pen and watercolours on two big sheets, for the board in the yard.

  python3 tools/terkep.py [quality 1..3]

writes assets/textures/terkep.png         the finished map, and under it the scraps of paper pinned by it
       assets/textures/terkep_vazlat.png  the same only in pencil: what the places not yet opened look like
       assets/textures/terkep_maszk.png   red: the beech wood, green: the marsh; brightest in the middle,
                                          so that the paint can spread outwards when a place is opened
       assets/textures/terkep2.png        the second sheet: the lower valley, south of our yard
       tools/blender/terkep.json          where each scrap is on the sheet

Everything is in millimetres on the 1700 x 950 paper, y downwards."""
import json
import math
import os
import sys
import zlib

import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage as nd

import drawings as dr
from lettering import noise, spline

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
TEX = os.path.join(ROOT, "assets/textures")
W, H = 1700, 950
OUT = 2048 / W                           # pixels a millimetre in the texture
STRIP = 328                              # rows under the map for the scraps
TAU = math.tau
INK = (0.15, 0.105, 0.075)
BLUE = (0.12, 0.16, 0.36)
smooth = dr.smooth


def soft_noise(shape, scale, seed):
    """noise(), made small and enlarged when it is coarse anyway."""
    k = max(1, int(scale / 4))
    if k == 1:
        return noise(shape, scale, seed)
    s = (shape[0] // k + 3, shape[1] // k + 3)
    n = nd.zoom(noise(s, scale / k, seed), k, order=1)[:shape[0], :shape[1]]
    return n / n.std()


class Sheet:
    """Layers to draw on: the pen, flat colours for the brush, the shade, and the handwriting."""

    def __init__(self, w, h, k, seed=1):
        self.w, self.h, self.k = w, h, k
        size = (round(w * k), round(h * k))
        self.ink, self.dark, self.note = (Image.new("L", size, 0) for _ in range(3))
        self.col = Image.new("RGB", size, (255, 255, 255))
        self.di, self.dc, self.ds = (ImageDraw.Draw(i) for i in (self.ink, self.col, self.dark))
        self.r = np.random.default_rng(seed)

    def xy(self, P):
        return [(float(x) * self.k, float(y) * self.k) for x, y in P]

    def pen(self, P, w=2.0, taper=(0.35, 0.35), wob=0.45, v=255, curve=True, press=None, skip=0.0):
        """A stroke with a dip pen: it swells and thins, trembles a little, starts and ends fine."""
        P = np.asarray(P, float)
        if curve and len(P) > 2:
            P = spline(P, max(24, 8 * len(P)))
        s = np.r_[0, np.cumsum(np.hypot(*np.diff(P, axis=0).T))]
        L = s[-1]
        if L < 0.4:
            return
        n = max(3, int(L / 1.5) + 1)
        t = np.linspace(0, L, n)
        r = self.r
        Q = np.stack([np.interp(t, s, P[:, 0]), np.interp(t, s, P[:, 1])], 1)
        m = max(2, int(L / 11) + 2)
        x = np.linspace(0, m - 1, n)
        for j in (0, 1):
            Q[:, j] += np.interp(x, range(m), r.normal(0, wob, m))
        u = t / L
        ww = w * (1 - (1 - taper[0]) * np.clip(1 - u / 0.22, 0, 1) ** 1.5 - (1 - taper[1]) * np.clip(1 - (1 - u) / 0.32, 0, 1) ** 1.5)
        ww = ww * (1 + np.clip(np.interp(x, range(m), r.normal(0, 0.16, m)), -0.4, 0.4))
        if press is not None:
            ww = ww * press(Q)
        gone = np.interp(x, range(m), r.uniform(0, 1, m)) < skip if skip else np.zeros(n, bool)
        Q = Q * self.k
        ww = np.maximum(ww * self.k, 1.0)
        d = self.di
        for i in range(n - 1):
            if gone[i]:
                continue
            q = (ww[i] + ww[i + 1]) / 2
            d.line((Q[i, 0], Q[i, 1], Q[i + 1, 0], Q[i + 1, 1]), fill=v, width=max(1, round(q)))
            if q > 2.5:
                d.ellipse((Q[i + 1, 0] - q / 2, Q[i + 1, 1] - q / 2, Q[i + 1, 0] + q / 2, Q[i + 1, 1] + q / 2), fill=v)

    def ring(self, P, w=2.0, **kw):
        self.pen(np.vstack([P, P[:1]]), w, taper=(0.8, 0.8), curve=False, **kw)

    def body(self, P, col=None, erase=True):
        """What stands in front hides what is behind it."""
        q = self.xy(P)
        if erase:
            self.di.polygon(q, fill=0)
            self.ds.polygon(q, fill=0)
        if col is not None:
            self.dc.polygon(q, fill=tuple(int(255 * min(1, max(0, c))) for c in col))

    def wash(self, P, col):
        self.dc.polygon(self.xy(P), fill=tuple(int(255 * min(1, max(0, c))) for c in col))

    def shade(self, P, v=130):
        self.ds.polygon(self.xy(P), fill=int(v))

    def hatch(self, a, b, n, length, angle, w=1.3, v=220, fade=0.0):
        """n parallel strokes with their feet along a-b."""
        a, b = np.array(a, float), np.array(b, float)
        for i in range(n):
            t = (i + 0.5) / n
            p = a + (b - a) * t + self.r.normal(0, 0.35, 2)
            L = length * (1 - fade * t) * self.r.uniform(0.82, 1.12)
            q = p + np.array([math.cos(angle), -math.sin(angle)]) * L
            self.pen([p, q], w, (0.9, 0.35), 0.2, v)

    def words(self, x, y, text, size, tilt=0.0, font=None, spacing=0, ink=False, anchor="mm"):
        k = self.k
        f = dr.font(font or dr.HAND, size * k)
        w = int(f.getlength(text) + spacing * k * len(text) + size * k * 1.2)
        h = int(size * k * 1.9)
        m = dr.text_mask(w, h, [(w / 2, h / 2, text, f, "mm", spacing * k)])
        yy, xx = np.mgrid[0:h, 0:w]
        q = 0.024 * size * k
        m = nd.map_coordinates(m, [yy + q * soft_noise((h, w), 0.35 * size * k, int(x)), xx + q * soft_noise((h, w), 0.35 * size * k, int(y) + 7)], order=1)
        im = Image.fromarray((np.clip(m, 0, 1) * 255).astype(np.uint8)).rotate(tilt, expand=True, resample=Image.BICUBIC)
        x0 = x * k - (im.width / 2 if anchor == "mm" else size * k * 0.5)
        at = (int(x0), int(y * k - im.height / 2))
        layer = self.ink if ink else self.note
        layer.paste(255, at, im)

    def figure(self, name, x, y, width, pitch=2.3, seed=3, angle=0.6, tint=0.75, flip=False, dark=1.0, lift=0.0, trim=0):
        """An engraving of a picture from tools/kepforras, its feet at y, its middle at x."""
        k = self.k
        c, m = dr.figure(name, int(width * k), 8, trim)
        if flip:
            c, m = c[:, ::-1], m[:, ::-1]
        e = dr.engrave(c, m, pitch * k, seed, angle, dark, lift)
        h, w = m.shape
        x0, y0 = int(x * k - w / 2), int(y * k - h)
        box = (x0, y0, x0 + w, y0 + h)
        ink = dr.arr(self.ink.crop(box))
        self.ink.paste(dr.img(ink * (1 - m) + e * m), box[:2])
        cc = nd.gaussian_filter(c, (1.2 * k, 1.2 * k, 0)) * np.array([1.05, 1.0, 0.92])
        lum = cc @ np.array([0.30, 0.59, 0.11])
        cc = np.clip(cc / np.maximum(lum[..., None], 0.05) * (0.45 + 0.55 * lum[..., None]) * 1.12, 0, 1)
        cc = 1 - (1 - cc) * tint
        self.col.paste(dr.img(cc), box[:2], dr.img(m))
        self.dark.paste(0, box[:2], dr.img(m))
        self.di, self.dc, self.ds = (ImageDraw.Draw(i) for i in (self.ink, self.col, self.dark))
        return x0 / k, y0 / k, w / k, h / k


# ------------------------------------------------------------------ what grows

def cloud(cx, cy, rx, ry, n, bump, r, a0=0.0, a1=TAU):
    """An outline of scallops round an ellipse, as one draws foliage."""
    whole = abs(a1 - a0 - TAU) < 1e-6
    A = np.linspace(a0, a1, n + 1)
    A[1:-1] += r.normal(0, 0.20 * (a1 - a0) / n, n - 1)
    k = 1 + r.normal(0, 0.055, n + 1)
    if whole:
        k[-1] = k[0]
    c = np.array([cx, cy])
    P = c + np.stack([np.cos(A) * rx * k, np.sin(A) * ry * k], 1)
    out = []
    for i in range(n):
        p, q = P[i], P[i + 1]
        d = (p + q) / 2 - c
        d = d / max(1e-6, np.linalg.norm(d))
        b = bump * np.linalg.norm(q - p) * r.uniform(0.8, 1.2)
        for t in np.linspace(0, 1, 8)[:-1]:
            out.append(p + (q - p) * t + d * b * math.sin(math.pi * t) ** 0.75)
    if not whole:
        out.append(P[-1])
    return np.array(out)


def lee(cx, cy, rx, ry, lo=0.5, hi=1.15):
    """Pen pressure: light where the light falls (upper left), heavy on the far side."""
    def f(P):
        d = ((P[:, 0] - cx) / rx * 0.55 + (P[:, 1] - cy) / ry * 0.83)
        return lo + (hi - lo) * smooth(-0.8, 0.9, d)
    return f


GREENS = [(0.52, 0.66, 0.33), (0.44, 0.60, 0.29), (0.60, 0.69, 0.35), (0.38, 0.55, 0.29), (0.55, 0.62, 0.28), (0.47, 0.63, 0.38)]


def beech(s, x, y, R, tone=None):
    r = s.r
    cx, cy = x + r.normal(0, 0.05) * R, y - 1.42 * R
    rx, ry = R * r.uniform(0.92, 1.12), R * r.uniform(0.84, 0.98)
    tone = tone or GREENS[r.integers(len(GREENS))]
    tw = 0.13 * R
    s.body([(x - tw * 2.3, y), (x - tw * 1.1, y - 0.14 * R), (x - tw * 0.8, y - 0.9 * R), (x + tw * 0.8, y - 0.9 * R), (x + tw * 1.1, y - 0.14 * R), (x + tw * 2.4, y + 0.02 * R)], (0.80, 0.77, 0.71))
    s.shade([(x + tw * 0.1, y - 0.02 * R), (x + tw * 0.2, y - 0.8 * R), (x + tw * 0.8, y - 0.8 * R), (x + tw * 1.1, y - 0.14 * R), (x + tw * 2.2, y)], 120)
    s.pen([(x - tw * 2.3, y), (x - tw * 1.1, y - 0.14 * R), (x - tw * 0.8, y - 0.75 * R)], 1.4)
    s.pen([(x + tw * 2.4, y + 0.02 * R), (x + tw * 1.1, y - 0.14 * R), (x + tw * 0.8, y - 0.75 * R)], 2.2)
    s.pen([(x - tw * 0.2, y + 0.02 * R), (x, y - 0.10 * R)], 1.2)
    for i in range(3):
        q = y - (0.18 + 0.15 * i) * R
        s.pen([(x + tw * 0.95, q), (x + tw * 0.1, q + 0.03 * R)], 1.2, (0.9, 0.2), 0.1)
    # its shadow on the ground
    for i in range(4):
        s.pen([(x + tw * (1.4 + i * 0.7), y + (0.05 + 0.05 * i) * R), (x + tw * (4.2 + i * 1.1) + r.normal(0, 2), y + (0.03 + 0.05 * i) * R)], 1.2, (0.9, 0.2), 0.2, 190)
    P = cloud(cx, cy, rx, ry, int(r.integers(10, 14)), 0.52, r)
    s.body(P, tone)
    A = np.linspace(-0.35, 2.35, 18)
    out = [(cx + math.cos(a) * rx * 1.02, cy + math.sin(a) * ry * 1.02) for a in A]
    inn = [(cx + rx * 0.10 + math.cos(a) * rx * (0.50 + 0.10 * math.sin(a * 7)), cy + ry * 0.14 + math.sin(a) * ry * (0.46 + 0.10 * math.sin(a * 7 + 1))) for a in A[::-1]]
    s.shade(out + inn, 118)
    f = lee(cx, cy, rx, ry)
    s.ring(P, 2.1, press=f)
    # clumps of leaves inside
    for qx, qy, k in ((-0.38, -0.20, 0.40), (0.18, -0.42, 0.36), (0.36, 0.10, 0.42), (-0.10, 0.30, 0.44), (-0.52, 0.34, 0.28), (0.46, 0.52, 0.26)):
        if r.uniform() < 0.12:
            continue
        px, py = cx + (qx + r.normal(0, 0.05)) * rx, cy + (qy + r.normal(0, 0.05)) * ry
        a = r.uniform(-0.25, 0.25)
        s.pen(cloud(px, py, rx * k, ry * k * 0.8, int(r.integers(3, 5)), 0.50, r, a - 0.1, a + math.pi * r.uniform(0.75, 1.05)), 1.4, (0.3, 0.3), 0.2, 235, curve=False, press=f)
    for i in range(int(8 * R / 30)):                          # leaves in the shade
        a, q = r.uniform(-0.1, 2.1), r.uniform(0.55, 0.92)
        px, py = cx + math.cos(a) * rx * q, cy + math.sin(a) * ry * q
        s.pen([(px - 2.0, py - 1.0), (px, py + 1.4), (px + 2.2, py - 0.8)], 1.1, (0.4, 0.4), 0.1, 215)


def bush(s, x, y, R, tone=None):
    r = s.r
    P = cloud(x, y, R, R * 0.8, int(r.integers(5, 8)), 0.5, r, math.pi, TAU)
    tone = tone or GREENS[r.integers(len(GREENS))]
    s.body(np.vstack([P, [(x + R, y), (x - R, y)]]), tone)
    s.shade([(x + R * 0.1, y - R * 0.2), (x + R * 0.8, y - R * 0.55), (x + R, y), (x - R * 0.1, y)], 110)
    s.pen(P, 1.7, curve=False, press=lee(x, y - R * 0.4, R, R * 0.6))
    s.pen([(x - R * 1.05, y + 0.6), (x + R * 1.25, y + 1.0)], 1.3, (0.3, 0.2))
    s.pen(cloud(x + R * 0.2, y - R * 0.15, R * 0.42, R * 0.34, 3, 0.5, r, 0.0, 2.6), 1.1, curve=False)


def tuft(s, x, y, k=1.0, n=4):
    for i in range(n):
        b = (i - (n - 1) / 2) * 2.3 * k + s.r.normal(0, 0.6)
        s.pen([(x + b * 0.25, y), (x + b * 0.6, y - 5.0 * k), (x + b * 1.5, y - (8 + s.r.uniform(0, 4)) * k)], 1.1, (0.9, 0.15), 0.1, 225)


def reeds(s, x, y, k, n=9, tone=(0.80, 0.77, 0.47)):
    r = s.r
    hs = []
    for i in range(n):
        b = r.uniform(-1, 1)
        hs.append((x + b * 13 * k, (46 + r.uniform(-12, 16)) * k, b * 13 * k + r.normal(0, 4) * k))
    top = [(x + q * 25 * k, y - (50 - 22 * q * q + r.normal(0, 3)) * k) for q in np.linspace(-1, 1, 9)]
    s.body([(x - 15 * k, y)] + top + [(x + 15 * k, y)], None)
    s.wash([(x - 14 * k, y)] + top + [(x + 14 * k, y)], tone)
    s.shade([(x - 9 * k, y + 1), (x - 4 * k, y - 20 * k), (x + 9 * k, y - 22 * k), (x + 14 * k, y + 1)], 95)
    for px, h, lean in sorted(hs, key=lambda q: -q[1]):
        s.pen([(px, y + r.uniform(-1, 1)), (px + lean * 0.25, y - h * 0.6), (px + lean * 0.9, y - h)], 1.5 * min(1.2, k), (1.0, 0.2), 0.15)
        if r.uniform() < 0.6:                                 # a leaf with a break in it
            q = r.uniform(0.35, 0.6)
            d = r.choice([-1, 1])
            s.pen([(px + lean * 0.2, y - h * q), (px + lean * 0.2 + d * 7 * k, y - h * q - 9 * k), (px + lean * 0.2 + d * 15 * k, y - h * q - 3 * k)], 1.3 * min(1.2, k), (0.6, 0.1), 0.1, 235)
    for i in range(max(2, n // 3)):                           # cattails
        px = x + r.uniform(-0.9, 0.9) * 15 * k
        h = (56 + r.uniform(-8, 10)) * k
        lean = r.normal(0, 3) * k
        s.pen([(px, y), (px + lean, y - h)], 1.3, (1, 0.7), 0.1)
        q = (px + lean, y - h)
        e = [(q[0] + math.cos(a) * 2.7 * k, q[1] - 6 * k + math.sin(a) * 8.5 * k) for a in np.linspace(0, TAU, 14)]
        s.body(e, (0.50, 0.31, 0.17))
        s.ring(np.array(e), 1.5)
        s.pen([(q[0] + 1.0 * k, q[1] + 0.5 * k), (q[0] + 1.0 * k, q[1] - 12 * k)], 1.5, (0.6, 0.6), 0.1)
        s.pen([(q[0], q[1] - 14 * k), (q[0], q[1] - 21 * k)], 1.1, (0.9, 0.2), 0.1)
    s.pen([(x - 19 * k, y + 1), (x, y + 2.2), (x + 20 * k, y + 0.8)], 1.3, (0.2, 0.2), 0.3, 220)


def lily(s, x, y, k, flower=False):
    a0 = s.r.uniform(-0.6, 0.9)
    P = [(x + math.cos(a) * 9 * k, y + math.sin(a) * 4.2 * k) for a in np.linspace(a0 + 0.28, a0 + TAU - 0.28, 22)] + [(x, y)]
    s.body(P, (0.50, 0.66, 0.36))
    s.ring(np.array(P), 1.2)
    if flower:
        for a in (2.6, 1.57, 0.55, 2.1, 1.05):
            s.pen([(x, y - 1), (x + math.cos(a) * 4.5 * k, y - 2 - math.sin(a) * 5.5 * k)], 2.2, (0.5, 0.3), 0.1)


# ------------------------------------------------------------------ what people built

def side(p, d):
    return (p[0] + d[0], p[1] + d[1])


def house(s, x, y, w=34, d=40, h=20, rh=17, roof=(0.80, 0.42, 0.28), wall=(0.97, 0.94, 0.86), smoke=False, long_=False):
    """A village house: its gable towards you, its long side going away to the right."""
    r = s.r
    e = (d * 0.92, -d * 0.30)
    A, B, C, D, T = (x, y), (x + w, y), (x + w, y - h), (x, y - h), (x + w / 2, y - h - rh)
    B2, C2, T2 = side(B, e), side(C, e), side(T, e)
    ov = 3.0
    roof_p = [(T[0] - 1, T[1] - 1), (T2[0] + ov, T2[1] - 2), (C2[0] + ov + 2, C2[1] + 3), (C[0] + 2.5, C[1] + 3.5)]
    if smoke:
        cx, cy = T[0] + e[0] * 0.55, T[1] + e[1] * 0.55
        s.body([(cx - 3, cy + 5), (cx - 3, cy - 9), (cx + 3.5, cy - 9.5), (cx + 3.5, cy + 4)], (0.78, 0.48, 0.36))
        s.pen([(cx - 3, cy + 5), (cx - 3, cy - 9), (cx + 3.5, cy - 9.5), (cx + 3.5, cy + 4)], 1.5, curve=False)
        px, py = cx, cy - 12
        for i in range(3):
            s.pen([(px + i * 1.5, py), (px + 6 + i * 2, py - 9 - i * 2), (px - 1 + i * 3, py - 19), (px + 9 + i * 3, py - 31 - i * 3)], 1.2, (0.7, 0.1), 0.4, 190)
    s.body([A, B, B2, C2, C, T, D], wall)
    s.shade([B, B2, C2, C], 95)
    s.body(roof_p, roof)
    for a, b, q in ((A, D, 1.8), (B, C, 1.8), (A, B, 1.8), (B, B2, 1.8), (B2, C2, 1.7)):
        s.pen([a, b], q, (0.8, 0.8), 0.25)
    s.pen([(D[0] - 3.5, D[1] + 3.5), T, (C[0] + 2.5, C[1] + 3.5)], 2.3, (0.8, 0.8), 0.2, curve=False)
    s.ring(np.array(roof_p), 1.9)
    for i in range(1, 5):                                     # courses of tiles
        t = i / 5
        a = np.array(roof_p[0]) * (1 - t) + np.array(roof_p[3]) * t
        b = np.array(roof_p[1]) * (1 - t) + np.array(roof_p[2]) * t
        s.pen([a + (b - a) * 0.03, a + (b - a) * 0.97], 1.0, (0.5, 0.4), 0.25, 205, skip=0.18)
    # the gable: a window or two, and a little one in the loft
    def window(cx, cy, q, col=(0.42, 0.44, 0.44)):
        W_ = [(cx - q, cy - q * 1.2), (cx + q, cy - q * 1.2), (cx + q, cy + q * 1.2), (cx - q, cy + q * 1.2)]
        s.body(W_, col)
        s.ring(np.array(W_), 1.4)
        s.pen([(cx, cy - q), (cx, cy + q)], 1.0, (0.9, 0.9), 0.05)
        s.pen([(cx - q, cy - q * 0.2), (cx + q, cy - q * 0.2)], 1.0, (0.9, 0.9), 0.05)
    window(x + w * 0.29, y - h * 0.48, 3.9)
    window(x + w * 0.71, y - h * 0.48, 3.9)
    s.pen([(x + w * 0.5, y - h - rh * 0.42), (x + w * 0.5, y - h - rh * 0.25)], 3.2, (0.9, 0.9), 0.05)
    # the long side: a door and a window under the eaves
    for t in (0.34, 0.74):
        p = np.array(B) + np.array(e) * t
        if t < 0.5:
            Q = [(p[0] - 3, p[1] + 1), (p[0] - 3, p[1] - h * 0.66), (p[0] + 3.4, p[1] - h * 0.66 - 2), (p[0] + 3.4, p[1] - 1)]
            s.body(Q, (0.50, 0.36, 0.24))
            s.ring(np.array(Q), 1.3)
        else:
            window(p[0], p[1] - h * 0.44, 3.3)
    s.hatch((B2[0] - 2, B2[1] - 1), (B[0] + e[0] * 0.80, B[1] + e[1] * 0.80 - 1), 4, h * 0.5, 1.35, 1.0, 190)
    for i in range(3):
        s.pen([(B2[0] + 1 + i * 2, B2[1] + 1.5 + i * 2), (B2[0] + 13 + i * 3, B2[1] + 1 + i * 2)], 1.1, (0.8, 0.2), 0.2, 180)


def church(s, x, y, k=1.0):
    roof, wall = (0.76, 0.40, 0.27), (0.985, 0.95, 0.85)
    house(s, x + 9 * k, y - 6 * k, 38 * k, 70 * k, 31 * k, 25 * k, roof, wall)
    w, h, e = 27 * k, 78 * k, (13 * k, -4.5 * k)
    A, B, C, D = (x, y), (x + w, y), (x + w, y - h), (x, y - h)
    B2, C2 = side(B, e), side(C, e)
    s.body([A, B, B2, C2, C, D], wall)
    s.shade([B, B2, C2, C], 115)
    for a, b in ((A, D), (B, C), (A, B), (B, B2), (B2, C2)):
        s.pen([a, b], 2.0, (0.8, 0.8), 0.25)
    for q in (0.0, 0.40):
        s.pen([(x - 2, y - h * (1 - q)), (x + w, y - h * (1 - q)), (B2[0] + 2, y - h * (1 - q) + e[1])], 1.9, (0.8, 0.8), 0.2, curve=False)
    # an onion on top, a lantern on the onion and the cross
    cx, cy = x + (w + e[0]) / 2, y - h + e[1] / 2
    prof = [(17.5, 1), (19.0, -4), (17.2, -10), (11.5, -17), (6.2, -23), (4.6, -27), (4.6, -34), (6.4, -36), (4.2, -42), (1.0, -52)]
    P = [(cx - a * k, cy + b * k) for a, b in prof] + [(cx + a * k, cy + b * k) for a, b in prof[::-1]]
    P = np.vstack([spline(P[:10], 40), spline(P[10:], 40)])
    s.body(P, (0.55, 0.66, 0.60))
    s.shade([(cx + 3 * k, cy), (cx + 6 * k, cy - 14 * k), (cx + 2 * k, cy - 50 * k), (cx + 4 * k, cy - 34 * k), (cx + 12 * k, cy - 17 * k), (cx + 18 * k, cy - 4 * k), (cx + 17 * k, cy)], 135)
    s.ring(P, 2.0, press=lee(cx, cy - 20 * k, 18 * k, 26 * k, 0.6, 1.15))
    for q in (0.45, 0.78):
        s.pen([(cx + a * k * q, cy + b * k) for a, b in prof[:7]], 1.0, (0.5, 0.3), 0.1, 200)
    s.pen([(cx, cy - 52 * k), (cx, cy - 66 * k)], 1.8, (0.9, 0.9), 0.1)
    s.pen([(cx - 4.5 * k, cy - 61.5 * k), (cx + 4.5 * k, cy - 61.5 * k)], 1.8, (0.9, 0.9), 0.1)
    # the clock, the bell window, the door
    q = [(x + w / 2 + math.cos(a) * 6.5 * k, y - h * 0.82 + math.sin(a) * 6.5 * k) for a in np.linspace(0, TAU, 22)]
    s.body(q, (0.99, 0.95, 0.80))
    s.ring(np.array(q), 1.6)
    s.pen([(x + w / 2, y - h * 0.82), (x + w / 2, y - h * 0.82 - 5 * k)], 1.3, (0.9, 0.9), 0.0)
    s.pen([(x + w / 2, y - h * 0.82), (x + w / 2 + 3.2 * k, y - h * 0.82 + 1 * k)], 1.4, (0.9, 0.9), 0.0)
    for cy_, hh, col in ((y - h * 0.44, 9 * k, (0.35, 0.33, 0.32)), (y, 17 * k, (0.48, 0.33, 0.22))):
        q = [(x + w / 2 - 5 * k, cy_), (x + w / 2 - 5 * k, cy_ - hh)] + [(x + w / 2 - math.cos(a) * 5 * k, cy_ - hh - math.sin(a) * 5 * k) for a in np.linspace(0.3, math.pi - 0.3, 7)] + [(x + w / 2 + 5 * k, cy_ - hh), (x + w / 2 + 5 * k, cy_)]
        s.body(q, col)
        s.ring(np.array(q), 1.4)


def sweep_well(s, x, y, k=1.0):
    """A well with its long sweep, as on the plain."""
    wood = (0.66, 0.50, 0.33)
    def pole(a, b, w0, w1):
        a, b = np.array(a, float), np.array(b, float)
        n = np.array([-(b - a)[1], (b - a)[0]])
        n = n / np.linalg.norm(n)
        q = [a - n * w0, b - n * w1, b + n * w1, a + n * w0]
        s.body(q, wood)
        s.pen([q[0], q[1]], 1.5, (0.9, 0.8), 0.25)
        s.pen([q[3], q[2]], 1.9, (0.9, 0.8), 0.25)
    piv = (x - 34 * k, y - 78 * k)
    pole((x - 36 * k, y + 2 * k), (piv[0] + 1 * k, piv[1] + 6 * k), 3.6 * k, 2.8 * k)
    pole((piv[0], piv[1] + 9 * k), (piv[0] - 7 * k, piv[1] - 9 * k), 2.0 * k, 1.5 * k)
    pole((piv[0], piv[1] + 9 * k), (piv[0] + 8 * k, piv[1] - 9 * k), 2.0 * k, 1.5 * k)
    tip = (x + 2 * k, piv[1] - 34 * k)
    tail = (piv[0] - 62 * k, piv[1] + 50 * k)
    pole(tail, tip, 3.0 * k, 1.5 * k)
    q = [(tail[0] - 10 * k, tail[1] - 5 * k), (tail[0] + 9 * k, tail[1] - 11 * k), (tail[0] + 13 * k, tail[1] + 5 * k), (tail[0] - 6 * k, tail[1] + 11 * k)]
    s.body(q, (0.72, 0.68, 0.61))
    s.ring(np.array(q), 1.9)
    s.pen([tip, (x + 0.5 * k, y - 34 * k)], 1.7, (0.9, 0.9), 0.2)
    b = [(x - 7 * k, y - 34 * k), (x + 7 * k, y - 34 * k), (x + 5 * k, y - 20 * k), (x - 5 * k, y - 20 * k)]
    s.body(b, (0.63, 0.55, 0.44))
    s.ring(np.array(b), 1.7)
    s.pen([(x - 7 * k, y - 34 * k), (x, y - 43 * k), (x + 7 * k, y - 34 * k)], 1.3)
    # the curb: logs laid round
    for i in range(3):
        yy = y - i * 6 * k
        q = [(x - 19 * k, yy - 6 * k), (x + 19 * k, yy - 6 * k), (x + 19 * k, yy), (x - 19 * k, yy)]
        s.body(q, (0.74, 0.60, 0.42))
        s.ring(np.array(q), 1.7)
        for t in (-1, 1):
            e = [(x + t * 19 * k + math.cos(a) * 2.6 * k, yy - 3 * k + math.sin(a) * 3.2 * k) for a in np.linspace(0, TAU, 12)]
            s.body(e, (0.86, 0.76, 0.58))
            s.ring(np.array(e), 1.3)
    s.pen([(x - 48 * k, y + 3 * k), (x - 20 * k, y + 4 * k), (x + 34 * k, y + 2 * k)], 1.4, (0.2, 0.2), 0.4, 210)


def stack(s, x, y, k=1.0):
    """A stook of hay round its pole."""
    P = [(x - 21 * k, y), (x - 22 * k, y - 14 * k), (x - 16 * k, y - 32 * k), (x - 5 * k, y - 46 * k), (x, y - 49 * k), (x + 6 * k, y - 45 * k), (x + 17 * k, y - 30 * k), (x + 22 * k, y - 13 * k), (x + 21 * k, y)]
    P = spline(P, 48)
    s.pen([(x, y - 45 * k), (x + 0.5, y - 62 * k)], 2.0, (0.9, 0.8), 0.2)
    s.body(P, (0.90, 0.75, 0.40))
    s.shade([(x + 4 * k, y), (x + 9 * k, y - 26 * k), (x + 6 * k, y - 44 * k), (x + 17 * k, y - 30 * k), (x + 22 * k, y - 13 * k), (x + 21 * k, y)], 120)
    s.pen(P, 2.0, curve=False, press=lee(x, y - 24 * k, 22 * k, 25 * k, 0.6, 1.2))
    for i in range(24):
        a = s.r.uniform(-0.95, 0.95)
        t = s.r.uniform(0.12, 0.85)
        px, py = x + a * 21 * k * (1 - 0.62 * t ** 1.6), y - 47 * k * t
        L = s.r.uniform(6, 12) * k
        s.pen([(px, py), (px + a * L * 0.55, py + L)], 1.1, (0.8, 0.2), 0.2, 225 if a > 0 else 180)
    for i in range(7):
        s.pen([(x + s.r.uniform(-26, 24) * k, y + s.r.uniform(-1, 3)), (x + s.r.uniform(-26, 26) * k, y + s.r.uniform(0, 3.5))], 1.0, (0.4, 0.2), 0.3, 190)


def ruin(s, x, y, k=1.0):
    """What is left of the forester's house."""
    stone = (0.86, 0.82, 0.74)
    back = [(x + 18 * k, y - 18 * k), (x + 18 * k, y - 52 * k), (x + 30 * k, y - 58 * k), (x + 44 * k, y - 50 * k), (x + 60 * k, y - 61 * k), (x + 78 * k, y - 54 * k), (x + 96 * k, y - 62 * k), (x + 112 * k, y - 40 * k), (x + 112 * k, y - 18 * k)]
    s.body(back, (0.76, 0.72, 0.65))
    s.shade(back, 90)
    s.ring(np.array(back), 1.7)
    # rafters still standing
    for a, b in (((36, -56), (62, -92)), ((90, -58), (62, -92)), ((62, -92), (104, -86)), ((78, -56), (104, -86))):
        p, q = np.array([x + a[0] * k, y + a[1] * k]), np.array([x + b[0] * k, y + b[1] * k])
        n = np.array([-(q - p)[1], (q - p)[0]])
        n = n / np.linalg.norm(n) * 1.9 * k
        s.body([p - n, q - n, q + n, p + n], (0.58, 0.44, 0.31))
        s.pen([p - n, q - n], 1.4, (0.9, 0.7))
        s.pen([p + n, q + n], 1.8, (0.9, 0.7))
    front = [(x, y), (x, y - 58 * k), (x + 9 * k, y - 71 * k), (x + 15 * k, y - 65 * k), (x + 24 * k, y - 82 * k), (x + 33 * k, y - 70 * k), (x + 39 * k, y - 48 * k), (x + 52 * k, y - 40 * k), (x + 66 * k, y - 44 * k), (x + 74 * k, y - 30 * k), (x + 92 * k, y - 25 * k), (x + 99 * k, y - 11 * k), (x + 114 * k, y - 8 * k), (x + 116 * k, y)]
    s.body(front, stone)
    s.shade([(x + 60 * k, y), (x + 58 * k, y - 30 * k), (x + 74 * k, y - 30 * k), (x + 92 * k, y - 25 * k), (x + 116 * k, y)], 70)
    s.ring(np.array(front), 2.2)
    top = np.array(front[1:-1])
    for row in range(9):                                       # rubble stones, laid in rows
        yy = y - (4 + row * 8.2) * k
        px = x + s.r.uniform(1, 5) * k
        while px < x + 112 * k:
            L = s.r.uniform(8, 14) * k
            if np.interp(px + L / 2, top[:, 0], top[:, 1]) < yy - 6 * k and s.r.uniform() < 0.72:
                q = [(px, yy + 2.6 * k), (px + 1 * k, yy - 3 * k), (px + L * 0.6, yy - 3.8 * k), (px + L - 1.5 * k, yy - 2.6 * k), (px + L - 1 * k, yy + 2.6 * k)]
                s.pen(np.vstack([q, q[:1]]), 1.05, (0.7, 0.5), 0.35, 200, curve=False)
            px += L + 1.6 * k
    def hole(cx, cy, w, h):
        q = [(cx - w, cy), (cx - w, cy - h)] + [(cx - math.cos(a) * w, cy - h - math.sin(a) * w * 0.8) for a in np.linspace(0.25, math.pi - 0.25, 7)] + [(cx + w, cy - h), (cx + w, cy)]
        s.body(q, (0.34, 0.31, 0.29))
        for i in range(int(w * 2 / 1.9)):
            px = cx - w + 1 + i * 1.9
            s.pen([(px, cy), (px + 0.4, cy - h - 1)], 1.0, (0.9, 0.9), 0.1)
        s.ring(np.array(q), 1.9)
    hole(x + 20 * k, y - 30 * k, 6.5 * k, 12 * k)
    hole(x + 48 * k, y - 0.5, 8.5 * k, 20 * k)
    for i in range(9):                                         # fallen stones
        px, py, q = x + s.r.uniform(60, 136) * k, y + s.r.uniform(-1, 9) * k, s.r.uniform(2.2, 4.8) * k
        e = [(px + math.cos(a) * q * s.r.uniform(0.85, 1.2), py + math.sin(a) * q * 0.7) for a in np.linspace(0, TAU, 8)[:-1]]
        s.body(e, stone)
        s.ring(np.array(e), 1.3)
    # ivy up the corner
    for i in range(34):
        t = s.r.uniform(0, 1) ** 0.8
        px, py = x + (2 + s.r.normal(0, 4.0) * (1.2 - 0.6 * t)) * k, y - t * 62 * k
        e = [(px + math.cos(a) * 3.0 * k, py + math.sin(a) * 2.4 * k) for a in np.linspace(0, TAU, 7)[:-1]]
        s.body(e, (0.42, 0.56, 0.30))
        s.ring(np.array(e), 0.9)
    bush(s, x + 124 * k, y + 4 * k, 13 * k)
    tuft(s, x + 30 * k, y + 6 * k)
    tuft(s, x + 68 * k, y + 8 * k)


# ------------------------------------------------------------------ the land

def way(P, n=120):
    Q = spline(np.asarray(P, float), n)
    s = np.r_[0, np.cumsum(np.hypot(*np.diff(Q, axis=0).T))]
    t = np.linspace(0, s[-1], n)
    return np.stack([np.interp(t, s, Q[:, 0]), np.interp(t, s, Q[:, 1])], 1), s[-1]


def flanks(Q, w):
    d = np.gradient(Q, axis=0)
    n = np.stack([-d[:, 1], d[:, 0] * 0.8], 1)
    n = n / np.maximum(1e-6, np.linalg.norm(n, axis=1))[:, None]
    w = np.broadcast_to(np.asarray(w, float), (len(Q),))[:, None]
    return Q - n * w, Q + n * w


def road(s, P, w=6.0, col=(0.955, 0.90, 0.76)):
    Q, L = way(P, 160)
    a, b = flanks(Q, w)
    s.body(np.vstack([a, b[::-1]]), col)
    s.pen(a, 1.3, (0.6, 0.6), 0.5, 215, curve=False, skip=0.16)
    s.pen(b, 1.6, (0.6, 0.6), 0.5, 230, curve=False, skip=0.10)


def stream(s, P, w0, w1):
    Q, L = way(P, 200)
    w = np.linspace(w0, w1, len(Q)) * (1 + 0.12 * np.sin(np.linspace(0, 40, len(Q))))
    a, b = flanks(Q, w)
    s.body(np.vstack([a, b[::-1]]), (0.55, 0.74, 0.83))
    s.pen(a, 1.8, (0.7, 0.7), 0.5, curve=False)
    s.pen(b, 1.4, (0.7, 0.7), 0.5, curve=False)
    for i in range(6, len(Q) - 8, 5):
        q = s.r.uniform(-0.45, 0.45)
        j = min(len(Q) - 1, i + int(s.r.integers(3, 6)))
        n = (b[i] - a[i]) / 2
        s.pen([Q[i] + n * q, Q[(i + j) // 2] + n * (q + 0.12), Q[j] + n * q], 1.0, (0.2, 0.2), 0.2, 205)


def hill(s, x, y, w, h, col, seed=0, hatch=True):
    r = np.random.default_rng(seed)
    t = np.linspace(-1, 1, 26)
    top = np.stack([x + t * w, y - h * np.cos(t * math.pi / 2) ** 1.25 * (1 + 0.05 * np.sin(t * 5 + seed)) + r.normal(0, 0.3, 26)], 1)
    s.body(np.vstack([top, [(x + w, y + 16), (x - w, y + 16)]]), col)
    s.shade(np.vstack([top[14:], [(x + w * 0.9, y + 4), (x + w * 0.35, y - h * 0.25)]]), 60)
    s.pen(top, 1.9, (0.25, 0.25), 0.4, curve=False, press=lee(x, y - h / 2, w, h, 0.7, 1.1))
    if hatch:
        for i in range(int(w / 7)):
            u = r.uniform(0.08, 0.92)
            px = x + u * w
            py = y - h * math.cos(u * math.pi / 2) ** 1.25
            L = h * r.uniform(0.18, 0.42)
            s.pen([(px, py + 2), (px + L * 0.35, py + L * 0.55), (px + L * 0.55, py + L)], 1.1, (0.8, 0.15), 0.2, 190)


def pool(s, x, y, rx, ry, seed):
    r = np.random.default_rng(seed)
    A = np.linspace(0, TAU, 15)[:-1]
    P = np.stack([x + np.cos(A) * rx * (1 + r.normal(0, 0.09, 14)), y + np.sin(A) * ry * (1 + r.normal(0, 0.10, 14))], 1)
    P = spline(np.vstack([P, P[:1]]), 90)
    s.body(P, (0.58, 0.75, 0.80))
    s.shade([p for p in P if p[1] < y] + [(x + rx * 0.7, y - ry * 0.35), (x, y - ry * 0.55), (x - rx * 0.7, y - ry * 0.35)], 70)
    s.pen(P, 1.8, curve=False, press=lambda Q: 0.55 + 0.75 * smooth(0.4, -0.7, (Q[:, 1] - y) / ry))
    for i in range(int(rx * ry / 95)):
        a, q = r.uniform(0, TAU), math.sqrt(r.uniform(0, 0.72))
        px, py, L = x + math.cos(a) * rx * q, y + math.sin(a) * ry * q, r.uniform(8, 20)
        s.pen([(px - L / 2, py), (px - L / 6, py - 1.3), (px + L / 6, py + 0.6), (px + L / 2, py - 0.6)], 1.1, (0.15, 0.15), 0.1, 205)


def boardwalk(s, P, w=9.0):
    Q, L = way(P, int(260))
    n = int(L / 6.2)
    at = np.linspace(4, len(Q) - 6, n).astype(int)
    a, b = flanks(Q, w)
    for i, j in enumerate(at):                                 # the posts first
        if i % 4 == 0:
            for q in (a[j], b[j]):
                s.body([(q[0] - 1.8, q[1]), (q[0] + 1.8, q[1]), (q[0] + 1.6, q[1] + 11), (q[0] - 1.6, q[1] + 11)], (0.55, 0.42, 0.30))
                s.pen([(q[0] - 1.8, q[1]), (q[0] - 1.7, q[1] + 11)], 1.2)
                s.pen([(q[0] + 1.8, q[1]), (q[0] + 1.7, q[1] + 11)], 1.4)
    for i, j in enumerate(at):
        d = Q[j + 3] - Q[j - 3]
        d = d / np.linalg.norm(d) * 2.7
        k = s.r.normal(1.0, 0.07)
        ca, cb = Q[j] + (a[j] - Q[j]) * k, Q[j] + (b[j] - Q[j]) * s.r.normal(1.0, 0.07)
        tw = s.r.normal(0, 0.5)
        q = [ca - d + tw, cb - d - tw, cb + d - tw, ca + d + tw]
        s.body(q, (0.80 + s.r.normal(0, 0.04), 0.66 + s.r.normal(0, 0.03), 0.46))
        s.ring(np.array(q), 1.25)


def field(s, P, rows, col, col2=None, kind="furrow"):
    """A strip of land: corners in order round it, the rows running from the first side to the third."""
    P = np.asarray(P, float)
    s.body(P, col)
    s.ring(P, 1.3, v=205)
    for i in range(1, rows):
        t = i / rows
        a, b = P[0] * (1 - t) + P[1] * t, P[3] * (1 - t) + P[2] * t
        if kind == "furrow":
            s.pen([a, (a + b) / 2 + s.r.normal(0, 0.6, 2), b], 1.0, (0.4, 0.4), 0.3, 190, skip=0.12)
        else:
            n = int(np.linalg.norm(b - a) / 9)
            for j in range(n):
                p = a + (b - a) * (j + 0.5) / n
                if kind == "vine":
                    s.pen([(p[0], p[1] + 2), (p[0], p[1] - 6)], 1.1, (0.9, 0.9), 0.1, 220)
                    s.pen([(p[0] - 3, p[1] - 3.5), (p[0], p[1] - 5.5), (p[0] + 3.2, p[1] - 3)], 1.5, (0.3, 0.3), 0.2, 220)
                else:                                          # sunflowers
                    s.pen([(p[0], p[1] + 2), (p[0], p[1] - 5)], 1.0, (0.9, 0.9), 0.1, 200)
                    e = [(p[0] + math.cos(q) * 3.0, p[1] - 6.5 + math.sin(q) * 2.8) for q in np.linspace(0, TAU, 9)[:-1]]
                    s.body(e, (0.97, 0.76, 0.20))
                    s.ring(np.array(e), 1.0)


def steps(s, P, gap=11.0):
    """The way there: little dashes, like a snail's trail drying."""
    Q, L = way(P, 400)
    n = int(L / gap)
    for i in range(n):
        j = int((i + 0.2) / n * 399)
        k = min(399, int((i + 0.68) / n * 399))
        pts = Q[j:k + 1]
        if len(pts) > 1:
            q = s.xy(pts)
            s.dr.line(q, fill=255, width=max(2, round(2.7 * s.k)), joint="curve")
            for p in (q[0], q[-1]):
                e = 1.3 * s.k
                s.dr.ellipse((p[0] - e, p[1] - e, p[0] + e, p[1] + e), fill=255)


def ribbon(s, cx, cy, w, h=46):
    """A scroll for a name: the name itself is written on in the game, in the player's language."""
    cream = (0.985, 0.94, 0.80)
    f = 25
    for q in (-1, 1):
        x = cx + q * w / 2
        tail = [(x - q * 13, cy - h / 2 + 11), (x + q * f, cy - h / 2 + 15), (x + q * (f - 12), cy + 9), (x + q * (f + 2), cy + h / 2 + 11), (x - q * 13, cy + h / 2 + 10)]
        s.body(tail, (0.93, 0.85, 0.66))
        s.shade([tail[0], (x + q * 6, cy - h / 2 + 11), (x + q * 6, cy + h / 2 + 10), tail[4]], 120)
        s.ring(np.array(tail), 1.9)
        s.hatch((x + q * 1.5, cy + h / 2 + 8), (x + q * 1.5, cy - h / 2 + 14), 9, 9, 0.0 if q > 0 else math.pi, 1.0, 200)
        fold = [(x - q * 13, cy + h / 2 - 1), (x, cy + h / 2 - 1), (x - q * 13, cy + h / 2 + 10)]
        s.body(fold, (0.66, 0.55, 0.38))
        s.ring(np.array(fold), 1.6)
    t = np.linspace(0, 1, 30)
    top = np.stack([cx - w / 2 + t * w, cy - h / 2 - 1.6 * np.sin(t * math.pi * 2)], 1)
    low = np.stack([cx - w / 2 + t * w, cy + h / 2 - 1.6 * np.sin(t * math.pi * 2)], 1)
    P = np.vstack([top, low[::-1]])
    s.body(P, cream)
    s.ring(P, 2.3)
    s.pen(top[2:-2] + np.array([0, 4.6]), 0.9, (0.3, 0.3), 0.3, 170, curve=False)
    s.pen(low[2:-2] - np.array([0, 4.6]), 0.9, (0.3, 0.3), 0.3, 170, curve=False)


def spiral(cx, cy, r, turns=2.6, a0=0.0, sq=0.92, flip=1):
    t = np.linspace(0, 1, 90)
    a = a0 + flip * t * turns * TAU
    q = r * (1 - t) ** 0.85
    return np.stack([cx + np.cos(a) * q, cy + np.sin(a) * q * sq], 1)


def compass(s, cx, cy, R):
    """The wind rose, a shell in the middle of it."""
    for q, w in ((1.0, 2.0), (0.93, 1.1), (0.60, 1.2)):
        s.ring(np.array([(cx + math.cos(a) * R * q, cy + math.sin(a) * R * q) for a in np.linspace(0, TAU, 73)[:-1]]), w)
    for i in range(72):
        a = i * TAU / 72
        s.pen([(cx + math.cos(a) * R * 0.93, cy + math.sin(a) * R * 0.93), (cx + math.cos(a) * R * (1.0 if i % 2 else 0.97), cy + math.sin(a) * R * (1.0 if i % 2 else 0.97))], 1.0, (1, 1), 0.0)
    red, blue = (0.80, 0.36, 0.25), (0.45, 0.62, 0.70)
    for i in (1, 3, 5, 7, 0, 2, 4, 6):
        a = -math.pi / 2 + i * TAU / 8
        L = R * (1.22 if i == 0 else 1.06 if i % 2 == 0 else 0.76)
        b = R * (0.20 if i % 2 == 0 else 0.17)
        tip = (cx + math.cos(a) * L, cy + math.sin(a) * L)
        for q in (-1, 1):
            e = (cx + math.cos(a + q * TAU / 16) * b * 1.3, cy + math.sin(a + q * TAU / 16) * b * 1.3)
            s.body([(cx, cy), e, tip], (red if i == 0 else blue if i % 2 == 0 else (0.90, 0.80, 0.58)) if q > 0 else (0.985, 0.95, 0.84))
            s.ring(np.array([(cx, cy), e, tip]), 1.3)
            if q > 0:
                for j in range(4 if i % 2 == 0 else 0):
                    t = 0.30 + j * 0.15
                    p = np.array(e) * (1 - t) + np.array(tip) * t
                    c = np.array([cx, cy]) * (1 - t) + np.array(tip) * t
                    s.pen([p, c], 0.8, (0.8, 0.8), 0.0, 150)
    disc = [(cx + math.cos(a) * R * 0.30, cy + math.sin(a) * R * 0.30) for a in np.linspace(0, TAU, 40)[:-1]]
    s.body(disc, (0.93, 0.76, 0.50))
    s.ring(np.array(disc), 1.9)
    s.pen(spiral(cx, cy, R * 0.29, 2.7, 0.6), 1.9, (0.9, 0.4), 0.2, curve=False)
    for t, a, k in (("É", -math.pi / 2, 1.42), ("K", 0, 1.26), ("D", math.pi / 2, 1.28), ("Ny", math.pi, 1.32)):
        s.words(cx + math.cos(a) * R * k, cy + math.sin(a) * R * k + 1, t, 25, font=dr.SERIF_B, ink=True)


def frame(s):
    a, b, c = 26, 40, 47
    for q in (((0, 0), (W, 0), (W, c), (0, c)), ((0, H - c), (W, H - c), (W, H), (0, H)), ((0, 0), (c, 0), (c, H), (0, H)), ((W - c, 0), (W, 0), (W, H), (W - c, H))):
        s.body(q, (1, 1, 1))
    def box(q, w):
        for p in (((q, q), (W - q, q)), ((W - q, q), (W - q, H - q)), ((W - q, H - q), (q, H - q)), ((q, H - q), (q, q))):
            s.pen([p[0], p[1]], w, (1, 1), 0.3)
    n, m = 34, 19
    for i in range(n):
        x0, x1 = b + (W - 2 * b) * i / n, b + (W - 2 * b) * (i + 1) / n
        for y0, y1 in ((a, b), (H - b, H - a)):
            if (i + (y0 > 100)) % 2:
                s.wash([(x0, y0), (x1, y0), (x1, y1), (x0, y1)], (0.72, 0.42, 0.30))
            s.pen([(x0, y0), (x0, y1)], 1.2, (1, 1), 0.1)
    for i in range(m):
        y0, y1 = b + (H - 2 * b) * i / m, b + (H - 2 * b) * (i + 1) / m
        for x0, x1 in ((a, b), (W - b, W - a)):
            if (i + (x0 > 100)) % 2:
                s.wash([(x0, y0), (x1, y0), (x1, y1), (x0, y1)], (0.72, 0.42, 0.30))
            s.pen([(x0, y0), (x1, y0)], 1.2, (1, 1), 0.1)
    box(a, 2.6)
    box(b, 1.8)
    box(c, 1.1)
    for x, y in ((33, 33), (W - 33, 33), (33, H - 33), (W - 33, H - 33)):
        q = [(x - 15, y - 15), (x + 15, y - 15), (x + 15, y + 15), (x - 15, y + 15)]
        s.body(q, (0.95, 0.84, 0.60))
        s.ring(np.array(q), 2.2)
        s.pen(spiral(x, y, 11.5, 2.2, 0.8 if x < 100 else math.pi - 0.8, 1.0, 1 if x < 100 else -1), 2.0, (0.9, 0.5), 0.1, curve=False)


def heron(s, x, y, k=1.0):
    """A grey heron standing on one idea."""
    P = [(0, -62), (3, -72), (13, -76), (17, -84), (12, -94), (3, -100), (0, -108), (5, -114), (13, -114), (20, -110), (38, -106), (20, -106), (12, -104), (10, -101), (19, -95), (24, -86), (22, -76), (17, -66), (14, -54), (4, -45), (-14, -42), (-40, -44), (-30, -52), (-14, -60)]
    P = np.array([(x + a * k, y + b * k) for a, b in P])
    s.body(P, (0.78, 0.82, 0.86))
    s.shade([(x - 34 * k, y - 46 * k), (x - 10 * k, y - 54 * k), (x + 10 * k, y - 52 * k), (x + 2 * k, y - 45 * k), (x - 14 * k, y - 42 * k)], 150)
    s.ring(P, 1.6)
    s.pen([(x + 5 * k, y - 113 * k), (x - 6 * k, y - 111 * k), (x - 15 * k, y - 104 * k)], 1.8, (0.9, 0.2))
    s.pen([(x + 12.5 * k, y - 110 * k), (x + 13.6 * k, y - 110 * k)], 2.2, (1, 1), 0)
    s.pen([(x + 20 * k, y - 108.4 * k), (x + 37 * k, y - 106 * k)], 1.0, (0.6, 0.2), 0.1)
    for a, b in (((-26, -46), (0, -56)), ((-20, -44), (4, -51)), ((-6, -62), (8, -66)), ((-2, -57), (10, -60))):
        s.pen([(x + a[0] * k, y + a[1] * k), (x + b[0] * k, y + b[1] * k)], 1.0, (0.2, 0.6), 0.2, 210)
    s.pen([(x - 2 * k, y - 44 * k), (x - 1 * k, y - 22 * k), (x - 2.5 * k, y + 2 * k)], 1.7, (0.9, 0.9), 0.1)
    s.pen([(x + 3 * k, y - 45 * k), (x + 13 * k, y - 30 * k), (x + 5 * k, y - 20 * k)], 1.7, (0.9, 0.7), 0.1, curve=False)


def frog(s, x, y, k=1.0):
    g = (0.50, 0.68, 0.30)
    P = spline([(-20, 0), (-24, -8), (-18, -16), (-6, -20), (6, -27), (16, -28), (24, -21), (24, -13), (14, -7), (12, 0)], 46)
    P = np.array([(x + a * k, y + b * k) for a, b in P])
    s.body(P, g)
    s.shade([(x - 18 * k, y), (x - 10 * k, y - 7 * k), (x + 10 * k, y - 9 * k), (x + 12 * k, y)], 100)
    s.ring(P, 1.7)
    e = [(x + 15 * k + math.cos(a) * 4 * k, y - 27.5 * k + math.sin(a) * 4 * k) for a in np.linspace(0, TAU, 14)]
    s.body(e, (0.98, 0.90, 0.55))
    s.ring(np.array(e), 1.4)
    s.pen([(x + 15.0 * k, y - 28 * k), (x + 16.6 * k, y - 28 * k)], 2.4, (1, 1), 0)
    s.pen([(x + 24 * k, y - 16 * k), (x + 17 * k, y - 15.5 * k), (x + 11 * k, y - 18 * k)], 1.3)
    s.pen([(x - 17 * k, y - 2 * k), (x - 12 * k, y - 11 * k), (x - 2 * k, y - 8 * k), (x - 8 * k, y - 1 * k), (x + 2 * k, y + 1 * k)], 1.6)
    s.pen([(x + 12 * k, y - 6 * k), (x + 11 * k, y + 1 * k), (x + 18 * k, y + 1.5 * k)], 1.7)


def rain(s, x, y, k=1.0):
    """A rain cloud, for the days worth going out on."""
    heads = ((-44, -4, 15), (-24, -13, 21), (4, -19, 25), (30, -11, 19), (48, -4, 13))
    u = np.linspace(-58, 60, 150)
    top = np.max([np.where(np.abs(u - c) < r, b - np.sqrt(np.maximum(0, r * r - (u - c) ** 2)), 9) * -1 for c, b, r in heads], axis=0) * -1
    P = np.stack([x + u * k, y + np.minimum(top, 3) * k], 1)
    P = np.vstack([P, [(x + 50 * k, y + 7 * k), (x + 16 * k, y + 8 * k), (x - 22 * k, y + 7.5 * k), (x - 52 * k, y + 6 * k)]])
    s.body(P, (0.80, 0.84, 0.90))
    s.shade([(x - 56 * k, y - 2 * k), (x - 20 * k, y - 5 * k), (x + 20 * k, y - 4 * k), (x + 58 * k, y - 5 * k), (x + 50 * k, y + 7 * k), (x - 52 * k, y + 6 * k)], 120)
    s.ring(P, 2.0, press=lee(x, y - 12 * k, 58 * k, 24 * k, 0.6, 1.1))
    for c, b, r, a0, a1 in ((-24, -13, 15, 3.4, 5.2), (4, -19, 18, 3.3, 5.0), (30, -11, 13, 3.6, 5.4)):
        s.pen([(x + (c + math.cos(a) * r) * k, y + (b + math.sin(a) * r) * k) for a in np.linspace(a0, a1, 9)], 1.1, (0.3, 0.3), 0.2, 200)
    for i in range(30):
        px, py, L = x + s.r.uniform(-46, 52) * k, y + s.r.uniform(13, 42) * k, s.r.uniform(8, 15) * k
        s.pen([(px, py), (px - L * 0.42, py + L)], 1.2, (0.4, 0.9), 0.1, 225)


def scale_bar(s, x, y, w):
    n = 4
    for i in range(n):
        q = [(x + w * i / n, y), (x + w * (i + 1) / n, y), (x + w * (i + 1) / n, y + 9), (x + w * i / n, y + 9)]
        s.body(q, (0.72, 0.42, 0.30) if i % 2 == 0 else (0.98, 0.94, 0.82))
        s.ring(np.array(q), 1.5)
    s.words(x + w / 2, y - 14, "gyalog 1 óra", 23)
    s.words(x + w / 2, y + 27, "csigaháton 2 hónap", 23)


def title(s, cx, cy, w, h):
    cream = (0.985, 0.93, 0.77)
    for q in (-1, 1):                                          # the paper rolls up at both ends
        x = cx + q * w / 2
        roll = [(x - 11, cy - h / 2 - 9), (x + 11, cy - h / 2 - 9), (x + 11, cy + h / 2 + 9), (x - 11, cy + h / 2 + 9)]
        s.body(roll, (0.93, 0.83, 0.62))
        s.shade([(x + 2, cy - h / 2 - 8), (x + 11, cy - h / 2 - 9), (x + 11, cy + h / 2 + 9), (x + 2, cy + h / 2 + 9)], 130)
        s.ring(np.array(roll), 2.2)
        for t in (-1, 1):
            s.pen(spiral(x, cy + t * (h / 2 + 9), 10.5, 1.4, 0, 0.42), 1.5, curve=False)
    P = [(cx - w / 2 + 11, cy - h / 2), (cx + w / 2 - 11, cy - h / 2), (cx + w / 2 - 11, cy + h / 2), (cx - w / 2 + 11, cy + h / 2)]
    s.body(P, cream)
    s.ring(np.array(P), 2.4)


def draw_map(quality):
    s = Sheet(W, H, OUT * quality, 5)
    s.red = Image.new("L", s.ink.size, 0)                      # the route in red
    s.dr = ImageDraw.Draw(s.red)
    r = s.r
    # ground colours, laid on first in broad washes
    s.wash([(48, 48), (W - 48, 48), (W - 48, H - 48), (48, H - 48)], (0.955, 0.925, 0.80))
    s.wash(spline([(48, 60), (300, 48), (700, 50), (1010, 70), (1030, 200), (1010, 330), (930, 430), (700, 440), (420, 450), (48, 420)], 90), (0.80, 0.86, 0.60))
    s.wash(spline([(48, 430), (300, 455), (560, 470), (680, 560), (640, 700), (560, 800), (300, 850), (48, 880)], 90), (0.90, 0.90, 0.62))
    s.wash(spline([(1090, 420), (1260, 350), (1480, 330), (1650, 350), (1650, 690), (1500, 740), (1250, 720), (1096, 650), (1062, 540), (1090, 420)], 90), (0.80, 0.86, 0.68))
    s.wash(spline([(700, 620), (900, 560), (1060, 640), (1080, 800), (900, 890), (720, 870), (640, 760)], 80), (0.93, 0.90, 0.68))
    # far hills along the top on the right, a vineyard with its press house on one of them
    for x, y, w, h, c, q in ((1090, 262, 120, 62, (0.80, 0.85, 0.64), 1), (1600, 262, 130, 70, (0.79, 0.84, 0.66), 2), (1290, 268, 190, 58, (0.86, 0.87, 0.62), 3), (1480, 300, 170, 74, (0.82, 0.86, 0.60), 4), (1160, 318, 170, 78, (0.84, 0.87, 0.60), 5)):
        hill(s, x, y, w, h, c, q)
    field(s, [(1395, 262), (1500, 252), (1545, 290), (1420, 304)], 5, (0.77, 0.82, 0.52), kind="vine")
    house(s, 1548, 282, 20, 22, 11, 10, (0.72, 0.44, 0.30))
    for x, y, q in ((1052, 306, 15), (1078, 322, 18), (1236, 312, 16), (1262, 326, 19), (1630, 300, 17), (1328, 300, 14)):
        beech(s, x, y, q)
    # the stream, from the wood past the village into the marsh
    stream(s, [(742, 60), (748, 130), (716, 200), (752, 282), (736, 352), (772, 420), (858, 470), (960, 486), (1060, 520), (1150, 516), (1230, 546)], 4.5, 11)
    # roads
    road(s, [(862, 800), (800, 772), (690, 762), (590, 742), (500, 716), (420, 700)], 7)
    road(s, [(862, 800), (842, 720), (826, 600), (836, 520), (828, 464), (760, 400), (660, 392), (600, 330), (560, 260)], 7)
    road(s, [(828, 464), (880, 420), (948, 392)], 5)
    road(s, [(862, 800), (960, 742), (1050, 690), (1130, 640), (1190, 612)], 7)
    # a stone bridge on the way to the wood
    q = spline([(806, 470), (812, 452), (830, 442), (850, 448), (858, 466)], 24)
    s.body(np.vstack([q, [(858, 482), (806, 486)]]), (0.88, 0.83, 0.74))
    s.pen(q, 2.0, curve=False)
    s.pen(np.vstack([q + np.array([0, 9])]), 1.3, curve=False)
    s.pen([(806, 486), (807, 468)], 1.8)
    s.pen([(858, 482), (857, 464)], 1.8)
    arch = [(820, 486), (821, 474), (832, 467), (843, 473), (845, 484)]
    s.body(spline(arch, 20), (0.36, 0.44, 0.48))
    s.pen(arch, 1.7)
    # fields round the village
    field(s, [(1010, 760), (1062, 730), (1120, 832), (1046, 868)], 6, (0.93, 0.80, 0.44))
    field(s, [(1062, 730), (1112, 702), (1190, 794), (1120, 832)], 5, (0.80, 0.84, 0.50), kind="sun")
    field(s, [(1112, 702), (1160, 676), (1256, 758), (1190, 794)], 7, (0.80, 0.68, 0.50))
    field(s, [(604, 800), (668, 806), (650, 878), (572, 868)], 6, (0.82, 0.70, 0.50))
    field(s, [(668, 806), (724, 812), (720, 884), (650, 878)], 5, (0.78, 0.84, 0.52), kind="vine")
    # the wood: rows of old beeches from the back to the front, a clearing left for the deer
    spots = []
    for row in range(9):
        y = 128 + row * 33
        x = 92 + (row % 2) * 25 + r.uniform(-6, 6)
        while x < 1000:
            spots.append((x + r.normal(0, 5), y + r.normal(0, 6)))
            x += r.uniform(44, 58)
    keep = []
    path, _ = way([(836, 520), (828, 464), (760, 400), (660, 392), (600, 330), (560, 260)], 60)
    brook, _ = way([(742, 60), (748, 130), (716, 200), (752, 282), (736, 352), (772, 420), (858, 470)], 60)
    for x, y in spots:
        edge = 408 + 14 * math.sin(x * 0.021) - 0.10 * abs(x - 500) + (0 if x < 690 else -0.62 * (x - 690))
        if y > edge or x > 985 or (x < 120 and y > 380):
            continue
        if ((x - 415) / 140) ** 2 + ((y - 302) / 88) ** 2 < 1 or (abs(x - 418) < 128 and y > 290):   # the deer's clearing
            continue
        if np.min(np.hypot(path[:, 0] - x, (path[:, 1] - y) * 1.3)) < 24:
            continue
        if np.min(np.hypot(brook[:, 0] - x, (brook[:, 1] - y) * 1.1)) < 20:
            continue
        if ((x - 905) / 115) ** 2 + ((y - 335) / 80) ** 2 < 1:   # the ruin's
            continue
        keep.append((x, y))
    done = False
    for x, y in sorted(keep, key=lambda q: q[1]):
        if y > 262 and not done:
            done = True
            for q in range(9):
                tuft(s, 415 + r.uniform(-120, 120), 290 + r.uniform(-30, 14))
        beech(s, x, y, 27 + 0.022 * y + r.normal(0, 1.6))
    s.figure("szarvas.png", 414, 368, 172, 1.9, 3, 0.7, 1.0, dark=0.86, lift=0.30)
    for x, y in ((330, 372), (352, 376), (398, 373), (440, 376), (476, 372), (505, 366), (300, 350), (534, 340)):
        tuft(s, x, y, 1.1)
    # mossy logs and mushrooms on the edge of the clearing
    for x, y, a in ((546, 374, -0.12), (166, 398, 0.10)):
        u = np.array([math.cos(a), math.sin(a)])
        n = np.array([-u[1], u[0]])
        p, q = np.array([x, y]) - u * 26, np.array([x, y]) + u * 26
        s.body([p - n * 7, q - n * 6, q + n * 6, p + n * 7], (0.66, 0.52, 0.36))
        s.wash([p - n * 7, q - n * 6, q - n * 1, p - n * 2], (0.55, 0.66, 0.34))
        s.pen([p - n * 7, q - n * 6], 1.6)
        s.pen([p + n * 7, q + n * 6], 2.1)
        e = [(p[0] + math.cos(t) * 3.6, p[1] + math.sin(t) * 7) for t in np.linspace(0, TAU, 18)]
        s.body(e, (0.90, 0.80, 0.62))
        s.ring(np.array(e), 1.6)
        s.pen(spiral(p[0], p[1], 5.5, 2.0, 0, 1.0) * np.array([0.5, 1]) + np.array([p[0] * 0.5, 0]), 0.9, curve=False)
        for i in range(4):
            t = r.uniform(0.2, 0.9)
            s.pen([p + (q - p) * t + n * 3, p + (q - p) * (t + 0.12) + n * 3], 1.0, (0.4, 0.4), 0.2, 200)
    for x, y, k in ((586, 386, 1.0), (597, 390, 0.7), (206, 412, 0.9)):
        s.body([(x - 1.8 * k, y), (x - 1.5 * k, y - 8 * k), (x + 1.5 * k, y - 8 * k), (x + 2 * k, y)], (0.98, 0.95, 0.86))
        s.ring(np.array([(x - 1.8 * k, y), (x - 1.5 * k, y - 8 * k), (x + 1.5 * k, y - 8 * k), (x + 2 * k, y)]), 1.1)
        cap = [(x - 8 * k, y - 7 * k), (x - 6 * k, y - 12.5 * k), (x, y - 15 * k), (x + 6 * k, y - 12.5 * k), (x + 8 * k, y - 7 * k)]
        s.body(spline(cap, 18), (0.82, 0.36, 0.22))
        s.ring(spline(cap, 18), 1.4)
    ruin(s, 868, 384, 0.92)
    for x, y, q in ((838, 372, 25), (1006, 372, 26), (984, 398, 22)):
        beech(s, x, y, q)
    # the meadow: hay, the well with its sweep, a ditch, poppies
    ditch = [(70, 520), (150, 500), (230, 506), (330, 480), (450, 486), (560, 520)]
    s.pen(ditch, 2.0, wob=0.8)
    s.pen(np.array(ditch) + np.array([2, 9]), 1.5, wob=0.8)
    for i in range(34):
        q, _ = way(ditch, 100)
        p = q[int(r.integers(3, 97))]
        s.pen([p, p + np.array([r.normal(0, 1), 7])], 1.0, (0.8, 0.3), 0.1, 200)
    sweep_well(s, 212, 636, 1.0)
    for x, y, k in ((352, 566, 0.92), (418, 590, 1.05), (300, 598, 0.8)):
        stack(s, x, y, k)
    for i in range(46):
        x, y = r.uniform(76, 600), r.uniform(540, 850)
        if ((x - 330) / 190) ** 2 + ((y - 795) / 52) ** 2 < 1 or (abs(x - 205) < 95 and abs(y - 595) < 60) or (abs(x - 360) < 95 and abs(y - 560) < 60) or np.min(np.hypot(*(way([(690, 762), (590, 742), (500, 716), (420, 700)], 40)[0] - np.array([x, y])).T)) < 18:
            continue
        if i % 4 == 0:                                         # a poppy
            s.pen([(x, y), (x + 1, y - 9)], 1.0, (0.9, 0.8), 0.2, 210)
            e = [(x + 1 + math.cos(a) * 3.6, y - 11 + math.sin(a) * 2.9) for a in np.linspace(0, TAU, 9)[:-1]]
            s.body(e, (0.90, 0.28, 0.18))
            s.ring(np.array(e), 1.1)
        else:
            tuft(s, x, y, r.uniform(0.8, 1.2))
    s.figure("furgon.png", 470, 712, 150, 2.0, 7, 0.55, 0.95, dark=0.92, lift=0.10, trim=3)
    s.pen([(396, 713), (470, 716), (552, 712)], 1.5, (0.3, 0.3), 0.4)
    s.figure("suni.png", 118, 748, 92, 1.9, 11, 0.9, 0.9)
    for x in (84, 104, 142, 160):
        tuft(s, x, 750 + r.uniform(-1, 3), 0.9)
    bush(s, 86, 560, 20)
    bush(s, 590, 566, 17)
    bush(s, 612, 574, 13)
    # the village, its church, and our place at the bottom
    for q in ((905, 612, 30, 34, 17, 15), (1002, 634, 30, 32, 17, 15), (712, 634, 30, 34, 17, 15), (768, 604, 27, 30, 16, 14)):
        house(s, *q, smoke=q[0] in (905, 712))
    church(s, 868, 672, 0.92)
    house(s, 770, 688, 34, 40, 19, 17, (0.72, 0.44, 0.30), smoke=True)
    house(s, 966, 700, 34, 40, 19, 17, (0.82, 0.46, 0.30))
    for x, y, q in ((748, 690, 15), (1050, 660, 16), (694, 660, 15), (946, 662, 13)):
        beech(s, x, y, q)
    # our yard: the fence, a lamp, the caravan
    yard = [(700, 770), (742, 742), (1000, 748), (1040, 782)]
    for i in range(3):
        a, b = np.array(yard[i], float), np.array(yard[i + 1], float)
        n = int(np.linalg.norm(b - a) / 6.5)
        for y0 in (-4.5, -9.5):
            for t0, t1 in ((0.0, 0.372), (0.452, 1.0)) if i == 1 else ((0.0, 1.0),):
                s.pen([a + (b - a) * t0 + np.array([0, y0]), a + (b - a) * t1 + np.array([0, y0])], 1.1, (0.9, 0.9), 0.2, 215)
        for j in range(n + 1):
            p = a + (b - a) * j / n
            if not 838 < p[0] < 858:
                s.pen([p, p + np.array([0, -13.5])], 1.5, (0.9, 0.6), 0.2)
    s.figure("lakokocsi.png", 878, 832, 176, 1.9, 5, 0.5, 1.0, dark=0.88, lift=0.14, trim=3)
    for x, y in ((776, 836), (800, 842), (960, 838), (986, 832), (742, 826), (1010, 822)):
        tuft(s, x, y)
    # the marsh: pools, the boardwalk, reeds
    for q in ((1262, 566, 74, 24, 1), (1468, 470, 104, 30, 2), (1560, 590, 84, 27, 3), (1330, 478, 46, 15, 4), (1410, 620, 60, 17, 5)):
        pool(s, *q)
    marks = [(r.uniform(1120, 1640), r.uniform(395, 680)) for _ in range(40)]
    for x, y in marks:
        s.pen([(x - 9, y), (x + 9, y - 0.5)], 1.1, (0.2, 0.2), 0.2, 190)
        for j in (-4, 0, 4):
            s.pen([(x + j, y - 1), (x + j * 1.5, y - 7)], 1.0, (0.9, 0.2), 0.1, 190)
    walk = [(1192, 612), (1240, 606), (1290, 578), (1340, 548), (1400, 540), (1452, 548), (1510, 536), (1560, 500), (1600, 470)]
    boardwalk(s, walk)
    for x, y, k in ((1128, 566, 0.9), (1156, 548, 0.8), (1214, 520, 0.95), (1246, 506, 0.85), (1370, 440, 1.0), (1404, 432, 0.85), (1560, 428, 1.0), (1596, 440, 0.9), (1628, 460, 0.95)):
        reeds(s, x, y, k)
    heron(s, 1476, 474, 0.80)
    for x, y, q in ((1430, 478, 0), (1522, 482, 1), (1500, 494, 0), (1246, 574, 0), (1296, 566, 1), (1540, 602, 0), (1590, 596, 1), (1392, 624, 0)):
        lily(s, x, y, 1.0, bool(q))
    frog(s, 1426, 612, 0.92)
    for x, y, k in ((1320, 634, 0.85), (1346, 646, 0.95), (1500, 640, 0.9), (1528, 652, 1.0), (1632, 640, 1.05), (1604, 654, 0.85), (1190, 668, 0.85)):
        reeds(s, x, y, k)
    # rain comes from the west
    rain(s, 1096, 106, 0.95)
    # the way to each place
    steps(s, [(780, 769), (690, 761), (590, 741), (520, 722)])
    steps(s, [(849, 740), (842, 712), (827, 600), (836, 520), (829, 468), (762, 402), (662, 393), (602, 332), (566, 272)])
    steps(s, [(972, 736), (1052, 689), (1132, 639), (1188, 613)])
    # names, compass, scale, title
    ribbon(s, 416, 420, 300)
    ribbon(s, 334, 806, 300)
    ribbon(s, 1372, 706, 300)
    ribbon(s, 880, 872, 270, 42)
    compass(s, 1566, 808, 56)
    scale_bar(s, 1262, 846, 176)
    title(s, 1396, 128, 440, 116)
    s.words(1396, 115, "CSIGATÉRKÉP", 52, font=dr.SERIF_B, spacing=2.5, ink=True)
    s.words(1396, 163, "esőben, sötétben, gumicsizmában", 23, font=dr.SERIF_I, ink=True)
    frame(s)
    # what grandad wrote on it
    s.words(454, 227, "vigyázz a vödörre!", 25, 3)
    s.words(1050, 428, "kong a föld?", 26, 4)
    s.words(150, 672, "jó víz", 25, 5)
    s.words(1206, 408, "itt csúszik!", 27, 6)
    s.words(486, 612, "eső után tele van", 25, 3)
    s.words(1056, 806, "itthon", 28, -6)
    # arrows from the notes
    s.mark = Image.new("L", s.ink.size, 0)
    keep_ink, s.ink = s.ink, s.mark
    s.di = ImageDraw.Draw(s.ink)
    def arrow(P, h=8):
        s.pen(P, 1.7, (0.8, 0.8))
        a, b = np.array(P[-2], float), np.array(P[-1], float)
        d = (b - a) / np.linalg.norm(b - a)
        for q in (-1, 1):
            c, sn = math.cos(q * 0.55), math.sin(q * 0.55)
            s.pen([b, b - h * np.array([d[0] * c - d[1] * sn, d[0] * sn + d[1] * c])], 1.7, (0.9, 0.4))
    arrow([(1006, 420), (984, 414), (966, 402)])
    arrow([(1236, 424), (1290, 470), (1306, 552)])
    arrow([(1026, 812), (1000, 816), (978, 806)])
    s.note = Image.fromarray(np.maximum(np.asarray(s.note), np.asarray(s.mark)))
    s.ink = keep_ink
    s.di = ImageDraw.Draw(s.ink)
    return s


# ------------------------------------------------------------------ the second sheet: the lower valley
# The first sheet was drawn first and the land made after it; here the land was there first (tools/volgy.py),
# and grandad walked round it with his pencil.

LOW = (890.0, -40.0)                                          # our yard's middle on it: 17.4 m south of that it begins


def survey():
    A = os.path.join(ROOT, "assets/maps/")
    J = json.load(open(A + "volgy.json"))
    B = zlib.decompress(open(A + "volgy.bin", "rb").read())
    o, n = J["arrays"]["trunks"]
    return J, np.frombuffer(B[o:o + n], np.float32).reshape(-1, 3)


def low(x, z):
    return x / 0.2 + LOW[0], z / 0.2 + LOW[1]


def lows(P, every=8):
    P = [p for p in P]
    Q = P[::every] + ([P[-1]] if (len(P) - 1) % every else [])
    return np.array([low(p[0], p[-1] if len(p) == 3 else p[1]) for p in Q])


def rails(s, Q):
    """Sleepers first, then the two rails over them, the way one draws a railway."""
    Q, L = way(Q, 420)
    a, b = flanks(Q, 4.2)
    n = int(L / 8.5)
    for i in range(n):
        j = int((i + 0.5) / n * 419)
        d = (b[j] - a[j]) * 0.42
        s.pen([a[j] - d, b[j] + d], 1.7, (0.9, 0.9), 0.2, 225)
    s.pen(a, 1.7, (0.8, 0.8), 0.25, curve=False)
    s.pen(b, 1.7, (0.8, 0.8), 0.25, curve=False)


def rowing_boat(s, x, y, k=1.0):
    P = np.array([(-34, -7), (-20, -2), (0, 0), (20, -2), (36, -9), (30, 5), (18, 10), (-18, 10), (-28, 5)], float) * k + (x, y)
    hull = np.vstack([spline(P[:5], 24), spline(P[4:], 24), spline(np.vstack([P[-1:], P[:1]]), 4)])
    s.body(hull, (0.72, 0.50, 0.32))
    s.shade(np.array([(-26, 3), (0, 6), (28, 2), (18, 10), (-18, 10)], float) * k + (x, y), 90)
    s.ring(hull, 1.9)
    s.pen(np.array([(-30, -2), (-16, 3), (0, 4.5), (18, 3), (32, -3)], float) * k + (x, y), 1.1)
    for a in (-10, 8):
        s.pen(np.array([(a - 5, -2), (a + 6, -2.2)], float) * k + (x, y), 1.8, (0.9, 0.9), 0.1)
    for q in (-1, 1):                                          # the oars, dipping
        s.pen(np.array([(2, -4), (q * 24 + 4, 14)], float) * k + (x, y), 1.8, (0.9, 0.9), 0.2)
        e = np.array([(q * 23 + 4, 12), (q * 30 + 4, 16), (q * 32 + 4, 21), (q * 26 + 4, 18)], float) * k + (x, y)
        s.body(e, (0.88, 0.70, 0.46))
        s.ring(e, 1.3)
    s.pen(np.array([(-44, 13), (-30, 15), (-12, 14)], float) * k + (x, y), 1.1, (0.2, 0.2), 0.2, 205)
    s.pen(np.array([(40, 10), (52, 11), (62, 9.5)], float) * k + (x, y), 1.1, (0.2, 0.2), 0.2, 205)


def mill_wheel(s, x, y, R):
    P = np.array([(x + math.cos(a) * R * 0.86, y + math.sin(a) * R) for a in np.linspace(0, TAU, 40)[:-1]])
    s.body(P, (0.62, 0.46, 0.32))
    s.ring(P, 2.1)
    s.ring((P - (x, y)) * 0.80 + (x, y), 1.4)
    for i in range(12):
        a = i * TAU / 12 + 0.1
        d = np.array([math.cos(a) * 0.86, math.sin(a)])
        s.pen([np.array([x, y]) + d * R * 0.16, np.array([x, y]) + d * R * 1.10], 1.5 if i % 2 else 2.0, (0.9, 0.9), 0.1)
    e = [(x + math.cos(a) * R * 0.16, y + math.sin(a) * R * 0.17) for a in np.linspace(0, TAU, 14)[:-1]]
    s.body(e, (0.45, 0.34, 0.24))
    s.ring(np.array(e), 1.5)


def castle(s, x, y, k=1.0):
    """What is left of the castle: one tower with a tooth missing, and the wall round it in three pieces."""
    stone = (0.86, 0.82, 0.73)

    def wall(P, courses=5):
        P = np.array(P, float) * k + (x, y)
        s.body(P, stone)
        s.ring(P, 2.1)
        lo, hi = P[:, 1].min(), P[:, 1].max()
        l, r = P[:, 0].min(), P[:, 0].max()
        for i in range(1, courses):
            yy = lo + (hi - lo) * (0.28 + 0.72 * i / courses)
            q = l + s.r.uniform(2, 6)
            while q < r - 6:
                w = s.r.uniform(6, 13)
                s.pen([(q, yy), (min(r - 2, q + w), yy + s.r.normal(0, 0.4))], 1.0, (0.4, 0.4), 0.1, 190)
                if s.r.uniform() < 0.6:
                    s.pen([(q + w * 0.5, yy), (q + w * 0.5, yy - (hi - lo) * 0.72 / courses)], 0.9, (0.6, 0.6), 0.1, 170)
                q += w + s.r.uniform(2, 7)
    # the far side of the ring
    wall([(-96, 6), (-94, -26), (-82, -28), (-80, -20), (-70, -22), (-66, -31), (-54, -30), (-50, -12), (-44, 4)], 4)
    wall([(52, 4), (55, -20), (66, -30), (78, -28), (82, -16), (92, -18), (98, 6)], 4)
    # the tower
    T = [(-34, 12), (-32, -74), (-37, -78), (-37, -93), (-27, -94), (-26, -84), (-16, -84), (-15, -95), (-4, -95), (-3, -84), (6, -80), (10, -70), (18, -66), (24, -56), (29, -54), (31, 12)]
    wall(T, 13)
    P = np.array([(8, 12), (9, -78), (12, -70), (18, -66), (24, -56), (29, -54), (31, 12)], float) * k + (x, y)
    s.shade(P, 95)
    s.hatch(np.array([12, 10]) * k + (x, y), np.array([12, -62]) * k + (x, y), 13, 15 * k, -0.35, 1.1, 190)
    for a, b in ((-14, -50), (-4, -22)):                        # its windows
        e = spline([(a - 4, b + 9), (a - 4, b - 2), (a, b - 7), (a + 4, b - 2), (a + 4, b + 9)], 14) * k + (x, y)
        s.body(e, (0.30, 0.27, 0.27))
        s.ring(e, 1.5)
    d = spline([(-18, 12), (-18, -4), (-10, -13), (-2, -4), (-2, 12)], 18) * k + (x, y + 1)
    s.body(d, (0.26, 0.22, 0.21))
    s.ring(d, 1.8)
    # and the near side, with its gateway
    wall([(-108, 34), (-106, 6), (-98, 2), (-92, 9), (-80, 6), (-72, 15), (-62, 14), (-58, 36)], 4)
    wall([(26, 40), (27, 16), (38, 12), (42, 18), (54, 15), (64, 7), (74, 8), (77, 36)], 4)
    for a, b in ((-44, 38), (-34, 42), (8, 44), (86, 34), (100, 26)):
        e = np.array([(a - 6, b + 2), (a - 4, b - 4), (a + 3, b - 5), (a + 7, b), (a + 5, b + 3)], float) * k + (x, y)
        s.body(e, stone)
        s.ring(e, 1.4)
    # a flag of ivy, and the crow that lives there
    s.pen(np.array([(30, 10), (27, -4), (31, -18), (26, -32)], float) * k + (x, y), 1.6)
    for i in range(16):
        a, b = 28 + s.r.normal(0, 3.4), 10 - i * 2.8
        e = np.array([(a - 3, b), (a, b - 3), (a + 3, b), (a, b + 2.4)], float) * k + (x, y)
        s.body(e, (0.42, 0.56, 0.28))
        s.ring(e, 0.9, v=200)
    c = np.array([(-34, -100), (-30, -104), (-24, -103), (-17, -98), (-24, -97), (-29, -97)], float) * k + (x, y)
    s.body(c, (0.22, 0.22, 0.26))
    s.ring(c, 1.2)


def station(s, x, y, k=1.0):
    """The station: a long house with a canopy on posts, its bell, and a clock that stopped."""
    house(s, x, y, 58 * k, 44 * k, 23 * k, 19 * k, (0.70, 0.36, 0.28), (0.98, 0.90, 0.68))
    s.pen([(x - 66 * k, y + 22 * k), (x + 40 * k, y + 27 * k)], 1.6, (0.4, 0.4), 0.4)
    # the signal beside the track
    a, b = x - 92 * k, y + 27 * k
    s.pen([(a, b), (a, b - 58 * k)], 2.6, (0.9, 0.9), 0.1)
    e = np.array([(a, b - 57 * k), (a + 27 * k, b - 66 * k), (a + 28.5 * k, b - 59 * k), (a + 1, b - 50 * k)])
    s.body(e, (0.86, 0.28, 0.20))
    s.ring(e, 1.6)
    e = [(a + math.cos(t) * 3.6 * k, b - 45 * k + math.sin(t) * 3.6 * k) for t in np.linspace(0, TAU, 12)[:-1]]
    s.body(e, (0.98, 0.80, 0.30))
    s.ring(np.array(e), 1.3)


def handcar(s, x, y, tilt=0.0, k=1.0):
    """Two snails would not get it going, two pickers do."""
    c, sn = math.cos(tilt), math.sin(tilt)
    M = lambda P: np.array([(x + (a * c - b * sn) * k, y + (a * sn + b * c) * k) for a, b in P])
    deck = M([(-25, -11), (25, -11), (25, -6), (-25, -6)])
    s.body(deck, (0.74, 0.52, 0.32))
    s.ring(deck, 1.8)
    for a in (-15, 15):
        e = M([(a + math.cos(t) * 6.4, -2 + math.sin(t) * 6.4) for t in np.linspace(0, TAU, 18)[:-1]])
        s.body(e, (0.50, 0.45, 0.42))
        s.ring(e, 1.9)
        e = M([(a + math.cos(t) * 2, -2 + math.sin(t) * 2) for t in np.linspace(0, TAU, 9)[:-1]])
        s.ring(e, 1.2)
    s.pen(M([(-5, -11), (0, -30), (5, -11)]), 2.0, (0.9, 0.9), 0.1, curve=False)
    s.pen(M([(-23, -36), (23, -25)]), 2.8, (0.9, 0.9), 0.1)
    for a, b in ((-23, -36), (23, -25)):
        s.pen(M([(a, b - 1), (a, b + 7)]), 2.0, (0.9, 0.9), 0.1)


def quarry(s, x, y, k=1.0):
    """The old quarry: a bite out of the hill, its steps and what fell off them."""
    top = np.array([(-70, -34), (-52, -52), (-28, -60), (2, -62), (32, -56), (54, -42), (64, -20)], float) * k + (x, y)
    low_ = np.array([(66, 18), (40, 30), (0, 33), (-44, 26), (-74, 6)], float) * k + (x, y)
    s.body(np.vstack([spline(top, 40), spline(low_, 30)]), (0.90, 0.84, 0.70))
    s.pen(top, 2.3, wob=0.9)
    s.pen(np.array([(-60, -14), (-34, -30), (0, -34), (32, -28), (50, -10)], float) * k + (x, y), 1.6, wob=0.9)
    s.pen(np.array([(-54, 6), (-26, -7), (4, -10), (34, -4), (46, 8)], float) * k + (x, y), 1.4, wob=0.9)
    Q, _ = way(top, 34)
    for i, p in enumerate(Q[1:-1]):
        s.pen([p, p + np.array([s.r.normal(0, 1), s.r.uniform(12, 21) * k])], 1.1, (0.9, 0.2), 0.3, 205)
    Q, _ = way(np.array([(-60, -14), (-34, -30), (0, -34), (32, -28), (50, -10)], float) * k + (x, y), 26)
    for p in Q[1:-1]:
        s.pen([p, p + np.array([s.r.normal(0, 1), s.r.uniform(9, 16) * k])], 1.0, (0.9, 0.2), 0.3, 195)
    for a, b, r in ((-24, 15, 7), (-10, 21, 5), (22, 14, 8), (36, 19, 5), (4, 13, 4.5), (-40, 18, 5)):
        e = np.array([(a - r, b + r * 0.4), (a - r * 0.7, b - r * 0.5), (a + r * 0.2, b - r * 0.8), (a + r, b - r * 0.1), (a + r * 0.8, b + r * 0.5)]) * k + (x, y)
        s.body(e, (0.84, 0.79, 0.69))
        s.ring(e, 1.5)


def fruit_tree(s, x, y, R, tone, fruit):
    s.pen([(x, y + 1), (x + 0.4, y - R * 0.9)], 2.4, (1, 0.8), 0.2)
    P = cloud(x, y - R * 1.35, R, R * 0.86, 9, 0.22, s.r)
    s.body(P, tone)
    s.shade([p for p in P if p[0] > x + R * 0.15 or p[1] > y - R * 1.0], 60)
    s.ring(P, 1.5, press=lee(x, y - R * 1.35, R, R))
    for i in range(5):
        a, q = s.r.uniform(0, TAU), s.r.uniform(0.15, 0.62)
        p = (x + math.cos(a) * R * q, y - R * 1.35 + math.sin(a) * R * 0.8 * q)
        e = [(p[0] + math.cos(t) * 1.9, p[1] + math.sin(t) * 1.9) for t in np.linspace(0, TAU, 9)[:-1]]
        s.body(e, fruit)
        s.ring(np.array(e), 0.9)


def draw_lower(quality):
    J, trunks = survey()
    s = Sheet(W, H, OUT * quality, 17)
    s.red = Image.new("L", s.ink.size, 0)
    s.dr = ImageDraw.Draw(s.red)
    r = s.r
    at = lambda name: low(*J["places"][name]) if name in J["places"] else low(J["houses"][name][0], J["houses"][name][2])
    # ground colours: meadows by the water, the fields, the woods round the edges, the castle's hill
    s.wash([(48, 48), (W - 48, 48), (W - 48, H - 48), (48, H - 48)], (0.94, 0.925, 0.78))
    s.wash(spline([(48, 210), (260, 250), (520, 250), (720, 330), (760, 500), (700, 640), (560, 720), (300, 730), (48, 690)], 90), (0.86, 0.90, 0.66))
    s.wash(spline([(48, 640), (300, 700), (620, 690), (820, 700), (1000, 780), (1020, 902), (48, 902)], 90), (0.78, 0.84, 0.58))
    s.wash(spline([(1010, 48), (1652, 48), (1652, 260), (1400, 250), (1180, 220), (1010, 180)], 90), (0.95, 0.90, 0.66))
    s.wash(spline([(1080, 420), (1240, 380), (1480, 380), (1652, 420), (1652, 902), (1300, 902), (1120, 820), (1050, 600)], 90), (0.85, 0.88, 0.64))
    s.wash(spline([(1180, 760), (1400, 700), (1652, 690), (1652, 902), (1010, 902), (1080, 820)], 90), (0.77, 0.83, 0.58))
    # ploughland and stubble in the north-east
    f = [low(*p) for p in J["fields"]["szantas2"]]
    field(s, f, 9, (0.80, 0.68, 0.50))
    f = [low(*p) for p in J["fields"]["tarlo"]]
    field(s, f, 7, (0.95, 0.83, 0.50))
    for q in ("kazal4", "kazal5"):
        x, y = at(q)
        stack(s, x, max(y, 118), 0.95)
    stack(s, 1500, 132, 0.8)
    # the castle's hill: the shape of it in hatching, terrace by terrace
    cx, cy = at("var")
    for w, h, dy, c in ((268, 128, 128, (0.79, 0.85, 0.59)), (206, 96, 88, (0.83, 0.87, 0.62)), (158, 66, 56, (0.88, 0.89, 0.69))):
        t = np.linspace(0, TAU, 90)
        P = np.stack([cx + 6 + np.cos(t) * w * (1 + 0.03 * np.sin(3 * t + w)), cy + dy * 0.55 + np.sin(t) * h * (1 + 0.04 * np.cos(2 * t + w))], 1)
        s.wash(P, c)
        for a in np.arange(0.05, TAU, 0.052):                   # strokes down the slope, thick on the shaded side
            d = np.array([math.cos(a), math.sin(a)])
            if r.uniform() < 0.16 or d[1] < -0.2 and r.uniform() < 0.5:
                continue
            p = np.array([cx + 6, cy + dy * 0.55]) + d * (w, h) * r.uniform(0.985, 1.015)
            s.pen([p, p + d * (1.0, 0.72) * r.uniform(9, 19)], 1.15 if d[0] < 0 else 1.6, (0.9, 0.15), 0.3, 195)
    # the lake and its island
    L = np.array([low(*p) for p in J["lake"]["shore"]])
    s.body(L, (0.55, 0.74, 0.83))
    lx, ly = low(*J["lake"]["at"][:2])
    top = [p for p in L if p[1] < ly]
    s.shade(np.vstack([top, [(p[0] + (lx - p[0]) * 0.10, p[1] + 22) for p in top[::-1]]]), 80)
    s.pen(np.vstack([L, L[:1]]), 2.3, (0.9, 0.9), 0.5, curve=False, press=lambda Q: 0.6 + 0.6 * smooth(40, -120, Q[:, 1] - ly))
    for i in range(110):
        a, q = r.uniform(0, TAU), math.sqrt(r.uniform(0, 0.80))
        x, y, w = lx + math.cos(a) * 236 * q, ly + math.sin(a) * 160 * q, r.uniform(10, 26)
        s.pen([(x - w / 2, y), (x - w / 6, y - 1.5), (x + w / 6, y + 0.8), (x + w / 2, y - 0.6)], 1.1, (0.15, 0.15), 0.1, 200)
    ix, iy = low(*J["lake"]["isle_at"][:2])
    P = np.array([(ix + math.cos(a) * 44 * (1 + 0.06 * math.sin(a * 3)), iy + 4 + math.sin(a) * 22) for a in np.linspace(0, TAU, 40)[:-1]])
    s.body(P, (0.82, 0.86, 0.60))
    s.ring(P, 2.0)
    s.pen([(ix - 52, iy + 16), (ix - 20, iy + 32), (ix + 26, iy + 32), (ix + 54, iy + 14)], 1.1, (0.2, 0.2), 0.3, 200)
    beech(s, ix - 14, iy + 8, 30)
    bush(s, ix + 22, iy + 12, 13)
    for x, y in ((ix - 34, iy + 12), (ix + 6, iy + 18), (ix + 36, iy + 8)):
        tuft(s, x, y)
    # the mill stream comes down from the south-east, and its old wheel race
    P = lows([p for p in J["stream"] if low(p[0], p[1])[1] < 930], 7)
    stream(s, P, 9, 11)
    # the railway: from the loading place in the west to the quarry
    rails(s, lows(J["rail"], 14))
    # roads and footpaths
    road(s, lows([p for p in J["roads"]["also"] if p[1] > 14], 12), 7)
    road(s, lows(J["roads"]["varalja"], 9), 6)
    road(s, lows(J["paths"]["varut"], 9), 4.5)
    for q in ("to_e", "to_k", "to_d", "banya"):
        P, n = way(lows(J["paths"][q], 9), 200)
        a, b = flanks(P, 2.4)
        s.pen(a, 1.1, (0.5, 0.5), 0.5, 190, curve=False, skip=0.30)
        s.pen(b, 1.2, (0.5, 0.5), 0.5, 200, curve=False, skip=0.24)
    # the level crossing
    x, y = at("sorompo")
    for q in (-1, 1):
        a, b = x + q * 17, y + q * 13 + 3
        s.pen([(a, b), (a, b - 24)], 2.4, (0.9, 0.9), 0.1)
        for i in range(5):
            e = np.array([(a - q * (2 + i * 8), b - 20 - i * 3.2), (a - q * (10 + i * 8), b - 23.2 - i * 3.2), (a - q * (10 + i * 8), b - 19.6 - i * 3.2), (a - q * (2 + i * 8), b - 16.4 - i * 3.2)])
            s.body(e, (0.86, 0.26, 0.18) if i % 2 == 0 else (0.99, 0.97, 0.90))
            s.ring(e, 1.1)
    # the trees really stand there: the thick of them drawn
    taken = [at("var"), at("malom"), at("banya"), at("halaszhaz"), at("allomas"), at("to_part")] + [low(J["houses"][h][0], J["houses"][h][2]) for h in ("haz7", "haz8", "haz9", "haz10")]
    lines = np.vstack([way(lows(q, 9), 160)[0] for q in (J["rail"], J["roads"]["also"], J["roads"]["varalja"], J["paths"]["varut"], [p[:2] for p in J["stream"] if p[1] < 190])])
    big = []
    for x, z, q in sorted(trunks.tolist(), key=lambda q: -q[2]):
        x, y = low(x, z)
        if not (70 < x < W - 70 and 96 < y < H - 58):
            continue
        if min((math.hypot(x - a, (y - b) * 1.2) for a, b, _ in big), default=99) < 40 or min(math.hypot(x - a, y + 18 - b) for a, b in taken) < 62:
            continue
        if np.min(np.hypot(lines[:, 0] - x, (lines[:, 1] - y) * 1.15)) < 25 or math.hypot((x - cx) / 215, (y - cy - 46) / 122) < 1 or math.hypot((x - lx) / 262, (y - ly) / 176) < 1:
            continue
        if any(abs(x - a) < 62 and -20 < y - b < 92 for a, b in taken):
            continue                                           # (nothing in front of a house)
        if any(a < x < c and b < y < d for a, b, c, d in ((1108, 206, 1380, 372), (60, 772, 640, 950), (1040, 752, 1700, 950), (235, 655, 565, 740), (370, 60, 660, 190), (1210, 330, 1450, 470), (150, 560, 250, 640))):
            continue                                           # (left free for the orchard, the title, the compass, the names)
        big.append((x, y, 26 + 0.012 * y + r.normal(0, 2)))
    # the lower village and what stands round it, drawn from the back to the front with the trees
    draw = [(y, lambda x=x, y=y, q=q: beech(s, x, y, q)) for x, y, q in big]
    for h, roof, smoke in (("haz7", (0.80, 0.42, 0.28), False), ("haz8", (0.72, 0.44, 0.30), True), ("haz9", (0.82, 0.46, 0.30), True), ("haz10", (0.66, 0.42, 0.30), False)):
        x, y = at(h)
        draw.append((y + 20, lambda x=x, y=y, roof=roof, smoke=smoke: house(s, x, y + 14, 34, 40, 19, 17, roof, smoke=smoke)))
    x, y = at("allomas")
    draw.append((y + 10, lambda x=x, y=y: station(s, x - 12, y - 4, 0.9)))
    x, y = at("halaszhaz")
    draw.append((y + 20, lambda x=x, y=y: house(s, x + 6, y + 6, 32, 34, 16, 17, (0.80, 0.72, 0.48), (0.90, 0.80, 0.62), smoke=True)))
    mx, my = at("malom")
    def mill():
        house(s, mx + 14, my + 10, 42, 44, 30, 20, (0.70, 0.42, 0.30), (0.92, 0.88, 0.78))
        mill_wheel(s, mx - 26, my + 4, 25)
    draw.append((my + 24, mill))
    draw.append((cy + 40, lambda: castle(s, cx, cy + 34, 1.36)))
    x, y = at("banya")
    draw.append((y + 30, lambda x=x, y=y: quarry(s, x - 26, y + 10, 0.84)))
    # the orchard in its rows
    gx, gy = at("gyumolcsos")
    for j in range(3):
        for i in range(6):
            x, y = gx + 62 + i * 37 + j * 9, gy - 26 + j * 40
            draw.append((y, lambda x=x + r.normal(0, 2.5), y=y + r.normal(0, 2), k=(i + j) % 3: fruit_tree(s, x, y, 13.5, GREENS[(k * 2) % 6], ((0.88, 0.26, 0.18), (0.95, 0.72, 0.22), (0.52, 0.26, 0.42))[k])))
    for _, fn in sorted(draw, key=lambda q: q[0]):
        fn()
    # the water's edge: reeds, lilies, the landing stage with the boat, somebody long-legged
    px, py = at("to_part")
    way_out = np.array([lx - px, ly - py]) / math.hypot(lx - px, ly - py)
    boardwalk(s, [np.array([px, py]) - way_out * 12, np.array([px, py]) + way_out * 16, np.array([px, py]) + way_out * 44], 7.5)
    rowing_boat(s, px - 78, py + 62, 1.0)
    for i in range(0, len(L), 3):
        x, y = L[i]
        if math.hypot(x - px, y - py) < 70 or math.hypot(x - 640, y - 528) < 44 or r.uniform() < 0.30:
            continue
        reeds(s, x + (lx - x) * 0.03, y + (3 if y > ly else 8), r.uniform(0.62, 0.92))
    for x, y, q in ((lx - 150, ly - 52, 1), (lx - 128, ly - 40, 0), (lx + 128, ly + 62, 1), (lx + 154, ly + 50, 0), (lx - 60, ly + 104, 0), (lx - 34, ly + 116, 1)):
        lily(s, x, y, 1.0, bool(q))
    heron(s, lx + 176, ly + 18, 0.72)
    frog(s, lx - 176, ly + 66, 0.80)
    f = np.array([(-30, 0), (-18, -9), (2, -11), (18, -4), (30, -11), (27, 0), (31, 10), (18, 4), (0, 9), (-18, 8)], float) + (lx + 92, ly - 84)
    s.body(spline(np.vstack([f, f[:1]]), 60), (0.78, 0.72, 0.48))   # a carp that has got away once more
    s.ring(spline(np.vstack([f, f[:1]]), 60), 1.6)
    s.pen([(lx + 68, ly - 87), (lx + 69.5, ly - 87)], 2.6, (1, 1), 0)
    s.pen([(lx + 75, ly - 92), (lx + 78, ly - 84), (lx + 75, ly - 77)], 1.2)
    for i in range(7):
        x = lx + 84 + (i % 4) * 6
        s.pen([(x, ly - 88 + (i // 4) * 6), (x + 2.6, ly - 85 + (i // 4) * 6), (x, ly - 82 + (i // 4) * 6)], 0.9, (0.6, 0.6), 0.1, 190)
    # the handcar on its way
    R_ = lows(J["rail"], 1)
    j = int(np.argmin(np.abs(R_[:, 0] - 560)))
    d = R_[j + 6] - R_[j - 6]
    handcar(s, R_[j][0], R_[j][1] - 3, math.atan2(d[1], d[0]), 0.92)
    # meadow grass and flowers where nothing else is
    for i in range(90):
        x, y = r.uniform(76, W - 76), r.uniform(80, 690)
        if min(math.hypot(x - a, y - b) for a, b in taken) < 78 or np.min(np.hypot(lines[:, 0] - x, lines[:, 1] - y)) < 20 or math.hypot((x - lx) / 268, (y - ly) / 186) < 1 or math.hypot((x - cx) / 240, (y - cy - 40) / 130) < 1 or min((math.hypot(x - a, y - 20 - b) for a, b, _ in big), default=99) < 42 or (1108 < x < 1400 and 200 < y < 380) or (x > 1090 and y < 200):
            continue
        tuft(s, x, y, r.uniform(0.8, 1.1))
    s.figure("suni.png", 1236, 832, 84, 1.9, 11, 0.9, 0.9)
    for x, y in ((1190, 834), (1210, 838), (1268, 836), (1290, 832), (1120, 800), (1160, 860), (1330, 850), (1060, 862), (1390, 800)):
        tuft(s, x, y, r.uniform(0.9, 1.1))
    for x, y, k in ((1330, 806, 1.0), (1342, 810, 0.7), (1104, 846, 0.85)):
        s.body([(x - 1.8 * k, y), (x - 1.5 * k, y - 8 * k), (x + 1.5 * k, y - 8 * k), (x + 2 * k, y)], (0.98, 0.95, 0.86))
        s.ring(np.array([(x - 1.8 * k, y), (x - 1.5 * k, y - 8 * k), (x + 1.5 * k, y - 8 * k), (x + 2 * k, y)]), 1.1)
        cap = spline([(x - 8 * k, y - 7 * k), (x - 6 * k, y - 12.5 * k), (x, y - 15 * k), (x + 6 * k, y - 12.5 * k), (x + 8 * k, y - 7 * k)], 18)
        s.body(cap, (0.82, 0.36, 0.22))
        s.ring(cap, 1.4)
    # the way there
    steps(s, lows([p for p in J["roads"]["also"] if 15 < p[1] < 113], 10))
    steps(s, lows(J["paths"]["to_k"], 9))
    steps(s, np.vstack([lows(J["roads"]["varalja"], 9), lows(J["paths"]["varut"][:128], 9)]))
    # the name of it all, the rose, the title
    ribbon(s, 400, 706, 300)
    compass(s, 1566, 812, 52)
    title(s, 344, 838, 470, 92)
    s.words(344, 827, "MÁSODIK LAP", 46, font=dr.SERIF_B, spacing=2.5, ink=True)
    s.words(344, 866, "az alsó völgy, a tótól a várig", 22, font=dr.SERIF_I, ink=True)
    frame(s)
    s.words(520, 136, "ketten hajtsátok!", 27, -4)
    s.words(958, 640, "őröl még", 27, 4)
    s.words(1322, 398, "bakot kell tartani", 27, -3)
    s.words(330, 404, "ide csak csónakkal", 26, 4)
    s.words(746, 78, "föl, haza", 27, -4)
    s.mark = Image.new("L", s.ink.size, 0)
    keep_ink, s.ink = s.ink, s.mark
    s.di = ImageDraw.Draw(s.ink)

    def arrow(P, h=8):
        s.pen(P, 1.7, (0.8, 0.8))
        a, b = np.array(P[-2], float), np.array(P[-1], float)
        d = (b - a) / np.linalg.norm(b - a)
        for q in (-1, 1):
            c, sn = math.cos(q * 0.55), math.sin(q * 0.55)
            s.pen([b, b - h * np.array([d[0] * c - d[1] * sn, d[0] * sn + d[1] * c])], 1.7, (0.9, 0.4))
    arrow([(1330, 414), (1326, 434), (1310, 470)])
    arrow([(300, 424), (306, 444), (322, 462)])
    arrow([(530, 150), (544, 160), (552, 170)])
    arrow([(780, 72), (792, 66), (802, 58)])
    arrow([(908, 636), (888, 630), (872, 622)])
    s.note = Image.fromarray(np.maximum(np.asarray(s.note), np.asarray(s.mark)))
    s.ink = keep_ink
    s.di = ImageDraw.Draw(s.ink)
    return s


# ------------------------------------------------------------------ from the layers to paper

def small(im, size):
    return dr.arr(im.resize(size, Image.LANCZOS))


def watercolour(paper, col, dark, seed, q=1.0):
    """Transparent paint: it gathers at the edge of a wash, lies uneven, leaves specks of paper."""
    h, w = dark.shape
    yy, xx = np.mgrid[0:h, 0:w].astype(float)
    dy, dx = 1.5 * q * soft_noise((h, w), 14 * q, seed) + 1.2, 1.5 * q * soft_noise((h, w), 14 * q, seed + 1) + 1.6
    c = np.stack([nd.map_coordinates(nd.gaussian_filter(col[..., i], 0.7 * q), [yy - dy, xx - dx], order=1, mode="nearest") for i in range(3)], 2)
    sh = nd.map_coordinates(nd.gaussian_filter(dark, 1.4 * q), [yy - dy, xx - dx], order=1, mode="nearest")
    dens = -np.log(np.clip(c, 0.05, 1.0))
    amount = dens.mean(axis=2)
    edge = np.clip((amount - nd.gaussian_filter(amount, 3.2 * q)) / (amount + 0.06), 0, 0.45)
    lay = 0.92 + 0.13 * soft_noise((h, w), 38 * q, seed + 2) + 0.09 * soft_noise((h, w), 8 * q, seed + 3) + 0.06 * noise((h, w), 0.9 * q, seed + 4) + 1.5 * edge
    lay *= 1 - 0.55 * smooth(1.7, 2.5, 0.8 * soft_noise((h, w), 6 * q, seed + 5) + 0.4 * noise((h, w), 1.6 * q, seed + 6))
    dens = dens * np.clip(lay, 0.15, 2.0)[..., None] * 1.12
    dens += (sh * (0.85 + 0.22 * soft_noise((h, w), 10 * q, seed + 7)))[..., None] * np.array([0.52, 0.42, 0.30])
    return paper * np.exp(-dens)


def finish(s, tone=(0.925, 0.872, 0.735), folds=(), seed=61, old=0.9, quality=1.5, squared=False):
    """The painted and the pencilled sheet, at the texture's size."""
    size = (round(s.w * OUT), round(s.h * OUT))
    big = (round(size[0] * quality), round(size[1] * quality))
    q = quality
    paper = dr.paper(big[0], big[1], seed, tone, old, folds)
    if squared:                                                # out of a school exercise book
        yy, xx = np.mgrid[0:big[1], 0:big[0]]
        g = np.maximum(smooth(0.9 * q, 0.2 * q, np.abs((xx / (5.0 * OUT * q) % 1) - 0.5) * 5.0 * OUT * q), smooth(0.9 * q, 0.2 * q, np.abs((yy / (5.0 * OUT * q) % 1) - 0.5) * 5.0 * OUT * q))
        paper = dr.ink(paper, g, (0.42, 0.55, 0.72), 0.30)
    ink, dark, note = small(s.ink, big), small(s.dark, big), small(s.note, big)
    col = small(s.col, big)
    h, w = ink.shape
    a = watercolour(paper, col, dark, seed + 20, q)
    flow = np.clip(0.93 + 0.09 * soft_noise((h, w), 7 * q, seed + 9), 0.6, 1.05)          # the ink runs thin at times
    red = small(s.red, big) if hasattr(s, "red") else np.zeros((h, w))
    a = dr.ink(a, red * flow, (0.70, 0.13, 0.08), 0.92)
    a = dr.ink(a, ink * flow, INK, 0.95)
    a = dr.ink(a, note * flow, BLUE, 0.90)
    tooth = 0.7 * noise((h, w), 0.8 * q, seed + 10) + 0.5 * noise((h, w), 1.7 * q, seed + 11)
    def lead(m, k):
        m = nd.gaussian_filter(m, 0.6 * q)
        return np.clip(m * 1.25 * smooth(-1.5, 0.6, tooth + 2.0 * m - 0.75), 0, 1) * k
    b = dr.ink(paper, lead(np.maximum(ink * 0.85, note), 0.66), (0.30, 0.29, 0.31), 1.0)
    out = []
    for z in (a, b):
        out.append(dr.arr(dr.img(z).resize(size, Image.LANCZOS)))
    return out


def spread(name):
    """0 outside a place, up to 1 in its middle: how soon the paint gets there."""
    w, h = 512, 286
    yy, xx = np.mgrid[0:h, 0:w]
    x, y = xx * W / w, yy * H / h
    if name == "erdo":
        P = [(50, 175), (52, 52), (1030, 52), (1050, 250), (1040, 416), (886, 436), (790, 452), (640, 470), (420, 470), (200, 462), (50, 446)]
    else:
        P = [(1092, 470), (1180, 380), (1300, 350), (1656, 352), (1656, 760), (1210, 760), (1170, 660), (1096, 600)]
    m = Image.new("L", (w, h), 0)
    ImageDraw.Draw(m).polygon([(a * w / W, b * h / H) for a, b in P], fill=255)
    m = np.asarray(m) > 127
    d = nd.distance_transform_edt(m)
    d = d / d.max() + 0.16 * soft_noise((h, w), 14, 5 if name == "erdo" else 8) + 0.05 * noise((h, w), 3, 9)
    return np.clip(0.10 + 0.9 * d, 0.06, 1) * smooth(0, 5, nd.distance_transform_edt(m))


# ------------------------------------------------------------------ the scraps

def cellar(quality):
    """Found under the ruin: a page from an exercise book, a cut through the vaults."""
    w, h = 210, 170
    s = Sheet(w, h, OUT * quality * 1.5, 31)
    s.k = OUT * quality * 1.5
    r = s.r
    soil = [(6, 34), (60, 30), (130, 33), (204, 29), (204, 144), (6, 144)]
    s.wash(soil, (0.80, 0.68, 0.52))
    s.pen([(6, 34), (40, 31), (90, 33), (140, 31), (204, 29)], 1.8)
    for i in range(70):
        x, y = r.uniform(8, 200), r.uniform(38, 142)
        s.pen([(x, y), (x + r.uniform(4, 9), y + r.uniform(-1, 1))], 0.8, (0.3, 0.3), 0.2, 170)
    # the stairs down
    st = [(20, 32), (32, 32), (32, 43), (43, 43), (43, 54), (54, 54), (54, 65), (65, 65), (65, 76), (76, 76), (76, 118)]
    hole = st + [(98, 118), (98, 66), (74, 34)]
    s.body(hole, (0.56, 0.50, 0.45))
    s.pen(st[1:], 1.8, curve=False)
    s.pen([(74, 34), (98, 66)], 1.8)
    # two bays of a barrel vault
    for i, x in enumerate((90, 143)):
        q = [(x, 122), (x, 86)] + [(x + 24 - math.cos(a) * 24, 86 - math.sin(a) * 25) for a in np.linspace(0, math.pi, 16)] + [(x + 48, 122)]
        s.body(q, (0.70, 0.62, 0.50) if i == 0 else (0.56, 0.50, 0.47))
        s.pen(q, 2.0, curve=False)
        o = [(x + 24 - math.cos(a) * 29, 86 - math.sin(a) * 30) for a in np.linspace(0.08, math.pi - 0.08, 16)]
        s.pen(o, 1.2, curve=False)
        for a in np.linspace(0.15, math.pi - 0.15, 11):
            s.pen([(x + 24 - math.cos(a) * 24, 86 - math.sin(a) * 25), (x + 24 - math.cos(a) * 29, 86 - math.sin(a) * 30)], 1.0, (0.9, 0.9), 0.1)
    s.pen([(76, 122), (191, 122)], 2.0)
    # the lantern, and what shines in the dark
    s.body([(111, 74), (117, 74), (118, 84), (110, 84)], (1.0, 0.86, 0.40))
    s.ring(np.array([(111, 74), (117, 74), (118, 84), (110, 84)]), 1.2)
    s.pen([(114, 62), (114, 74)], 1.0)
    for a in np.linspace(0, TAU, 9)[:-1]:
        s.pen([(114 + math.cos(a) * 9, 79 + math.sin(a) * 9), (114 + math.cos(a) * 14, 79 + math.sin(a) * 14)], 1.0, (0.8, 0.3), 0.1)
    for x, y, k, c in ((104, 120, 0.42, (0.62, 0.95, 0.85)), (160, 120, 0.60, (0.70, 0.95, 0.62)), (180, 104, 0.34, (0.75, 0.85, 1.0))):
        e = [(x + math.cos(a) * 15 * k, y - 15 * k + math.sin(a) * 14 * k) for a in np.linspace(0, TAU, 20)[:-1]]
        s.body(e, c)
        s.pen(spiral(x, y - 15 * k, 15 * k, 2.2, 0.5, 0.93), 1.3, (0.9, 0.5), 0.1, curve=False)
        s.pen([(x - 20 * k, y), (x + 8 * k, y), (x + 26 * k, y - 3 * k), (x + 30 * k, y - 14 * k)], 1.8)
        s.pen([(x + 29 * k, y - 14 * k), (x + 31 * k, y - 23 * k)], 1.1)
        s.pen([(x + 30 * k, y - 14 * k), (x + 37 * k, y - 21 * k)], 1.1)
    for x in (84, 150, 188):
        s.pen([(x, 121), (x + 1, 117), (x + 2, 121)], 1.0)
    s.words(142, 17, "ez kongott!", 21, 2)
    return s, w, h


def lost(quality):
    """LOST: one red bucket."""
    w, h = 176, 214
    s = Sheet(w, h, OUT * quality * 1.2, 41)
    s.words(w / 2, 24, "ELVESZETT", 26, font=dr.SERIF_B, ink=True, spacing=1)
    s.words(w / 2, 49, "1 db piros vödör", 20, font=dr.SERIF_I, ink=True)
    s.figure("szarvas.png", 102, 158, 104, 1.8, 3, 0.7, 1.0, dark=0.86, lift=0.30)
    # the bucket hangs from its mouth
    x, y = 52, 112
    b = [(x - 11, y + 8), (x + 11, y + 8), (x + 8, y + 27), (x - 8, y + 27)]
    s.body(b, (0.86, 0.22, 0.14))
    s.ring(np.array(b), 1.7)
    s.pen([(x - 11, y + 8), (x - 8, y - 4), (x, y - 9), (x + 8, y - 4), (x + 11, y + 8)], 1.5)
    s.pen([(x - 11, y + 8), (x, y + 11), (x + 11, y + 8)], 1.2)
    s.pen([(20, 160), (90, 162), (160, 159)], 1.2, (0.2, 0.2), 0.5)
    s.words(w / 2, 175, "Utoljára egy őz szájában látták.", 13.5, font=dr.SERIF, ink=True)
    s.words(w / 2, 194, "A megtaláló jutalma: 3 csiga", 14.5, font=dr.SERIF_I, ink=True)
    return s, w, h


def duty(quality):
    """Who washes the buckets this week?"""
    w, h = 150, 190
    s = Sheet(w, h, OUT * quality * 1.2, 51)
    s.words(w / 2, 24, "Vödörmosás", 27)
    s.pen([(24, 40), (w / 2, 41), (w - 24, 39)], 1.4)
    for i, (d, n) in enumerate((("H", "Pista"), ("K", "Pista"), ("Sze", "Pista"), ("Cs", "Pista (megint)"), ("P", "nem Pista!"))):
        y = 62 + i * 23
        s.words(16, y, d, 19, 0, anchor="lm")
        s.words(46, y, n, 18 if len(n) < 10 else 16.5, s.r.uniform(-1, 1), anchor="lm")
        if i < 4:
            s.pen([(w - 14, y - 1), (w - 10.5, y + 4), (w - 4, y - 9)], 1.7)
    s.pen([(20, 178), (52, 175), (84, 179), (120, 176)], 1.3)
    return s, w, h


SCRAPS = {"cetli_pince": (cellar, dict(tone=(0.955, 0.945, 0.90), seed=71, old=0.45, folds=[("v", 0.5)], squared=True), 1.5),
          "cetli_vodor": (lost, dict(tone=(0.965, 0.945, 0.885), seed=81, old=0.6), 1.2),
          "cetli_mosas": (duty, dict(tone=(0.960, 0.930, 0.830), seed=91, old=0.7), 1.2)}


def scrap(name, quality):
    fn, kw, k = SCRAPS[name]
    s, w, h = fn(quality)
    s.w, s.h = w * k, h * k
    a, _ = finish(s, quality=1.6, **kw)
    return name, a, (w, h)


def work(job):
    what, quality = job
    if what == "low":
        s = draw_lower(quality)
        a, _ = finish(s, folds=[("v", 0.25), ("v", 0.5), ("v", 0.75), ("h", 0.5)], seed=161)
        return what, a
    if what == "map":
        s = draw_map(quality)
        a, b = finish(s, folds=[("v", 0.25), ("v", 0.5), ("v", 0.75), ("h", 0.5)], seed=61)
        return what, a, b
    return scrap(what, quality)


def main(quality=3.0, only=""):
    from concurrent.futures import ProcessPoolExecutor
    if only == "low":                                          # just the second sheet
        dr.img(work(("low", quality))[1]).save(os.path.join(TEX, "terkep2.png"), optimize=True)
        return
    with ProcessPoolExecutor(4) as pool:
        done = {q[0]: q[1:] for q in pool.map(work, [(n, quality) for n in ["map", "low"] + list(SCRAPS)])}
    dr.img(done["low"][0]).save(os.path.join(TEX, "terkep2.png"), optimize=True)
    a, b = done["map"]
    h, w = a.shape[:2]
    full = np.ones((h + STRIP, w, 3)) * np.array([0.86, 0.80, 0.66])
    full[:h] = a
    full[h:h + 6] = a[-1:]
    size = [w, h + STRIP]
    where = {"_": size, "terkep": [0, 0, w, h]}
    x = 8
    for n in SCRAPS:
        im, mm = done[n]
        ih, iw = im.shape[:2]
        assert ih + 12 <= STRIP and x + iw + 8 <= w, (n, iw, ih)
        y = h + 8
        full[y - 4:y + ih + 4, x - 4:x + iw + 4] = np.pad(im, ((4, 4), (4, 4), (0, 0)), mode="edge")
        where[n] = [x, y, iw, ih, mm[0], mm[1]]
        x += iw + 12
    dr.img(full).save(os.path.join(TEX, "terkep.png"), optimize=True)
    dr.img(b).save(os.path.join(TEX, "terkep_vazlat.png"), optimize=True)
    m = np.zeros((286, 512, 3))
    m[..., 0], m[..., 1] = spread("erdo"), spread("mocsar")
    dr.img(m).save(os.path.join(TEX, "terkep_maszk.png"), optimize=True)
    with open(os.path.join(ROOT, "tools/blender/terkep.json"), "w") as f:
        json.dump(where, f, indent=1)
    print("terkep", size, where)


if __name__ == "__main__":
    main(float(sys.argv[1]) if len(sys.argv) > 1 else 3.0, sys.argv[2] if len(sys.argv) > 2 else "")
