"""Paints the maps for the pickers' gear (tools/blender/gear.py), all by hand-written strokes.

  python3 tools/textures/gear_textures.py assets/textures

  gear_wear      where paint rubs off first: blotches and scratches (grey, seamless)
  gear_enamel    the enamel bucket's skin: blue folk flowers and snails on white, chips and rust.
                 u runs once round, the lower half of the picture is the outside, the upper half
                 the inside; alpha is the roughness.
  gear_festes    the hand wagon's painted snail and flowers (upper three quarters) and its number
                 plate (lower quarter), with alpha
  gear_pecset    the stencilled stamp on the jute sack, with alpha
  burlap, leather   sackcloth and strap leather, seamless, roughness in alpha, with normal maps
"""
import math
import os
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont
from scipy import ndimage as ndi

OUT = sys.argv[1] if len(sys.argv) > 1 else "."
HERE = os.path.dirname(os.path.abspath(__file__))
FONTS = os.path.join(HERE, "..", "..", "assets", "fonts")
rng = np.random.default_rng(20)


def noise(h, w, cell, seed, octaves=4, fall=0.5):
    """Seamless soft noise 0..1; cell = size of the largest blotch in pixels."""
    r = np.random.default_rng(seed)
    out = np.zeros((h, w))
    amp, tot = 1.0, 0.0
    for o in range(octaves):
        c = max(2, cell / 2 ** o)
        gh, gw = max(2, round(h / c)), max(2, round(w / c))
        g = r.random((gh, gw))
        y = np.arange(h) / h * gh
        x = np.arange(w) / w * gw
        out += amp * ndi.map_coordinates(g, np.meshgrid(y, x, indexing="ij"), order=3, mode="grid-wrap")
        tot += amp
        amp *= fall
    out /= tot
    lo, hi = np.percentile(out, [1, 99])
    return np.clip((out - lo) / (hi - lo), 0, 1)


def ss(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def normal(height, strength, wrap=True):
    m = "wrap" if wrap else "nearest"
    gx = ndi.sobel(height, axis=1, mode=m) / 8 * strength
    gy = ndi.sobel(height, axis=0, mode=m) / 8 * strength
    n = np.stack([-gx, gy, np.ones_like(gx)], -1)
    n /= np.linalg.norm(n, axis=-1, keepdims=True)
    return Image.fromarray(np.uint8(np.clip(n * 0.5 + 0.5, 0, 1) * 255 + 0.5), "RGB")


def save(name, img):
    img.save(os.path.join(OUT, name), optimize=True)
    print(name, img.size, img.mode)


# ---------------------------------------------------------------- brush strokes

class Canvas:
    """Strokes in metres on a transparent sheet, drawn large and scaled down."""

    def __init__(self, w, h, mx, my, k=3):
        self.w, self.h, self.k = w, h, k
        self.sx, self.sy = w / mx * k, h / my * k
        self.img = Image.new("RGBA", (w * k, h * k), (0, 0, 0, 0))
        self.d = ImageDraw.Draw(self.img)
        self.wrap = False

    def P(self, x, y):
        return x * self.sx, self.h * self.k - y * self.sy

    def dot(self, x, y, r, col):
        a, b = self.P(x, y)
        self.d.ellipse([a - r * self.sx, b - r * self.sy, a + r * self.sx, b + r * self.sy], fill=col)

    def stroke(self, pts, widths, col):
        """One pull of the brush: a curve through pts, its width swelling and thinning."""
        p = curve(np.asarray(pts, float), 90)
        w = np.interp(np.linspace(0, 1, 90), np.linspace(0, 1, len(widths)), widths)
        t = np.gradient(p, axis=0)
        t /= np.maximum(np.linalg.norm(t, axis=1, keepdims=True), 1e-9)
        n = np.stack([-t[:, 1], t[:, 0]], 1)
        a, b = p + n * w[:, None] * 0.5, p - n * w[:, None] * 0.5
        self.d.polygon([self.P(*q) for q in np.concatenate([a, b[::-1]])], fill=col)
        self.dot(p[0][0], p[0][1], w[0] * 0.5, col)
        self.dot(p[-1][0], p[-1][1], w[-1] * 0.5, col)

    def blob(self, pts, col):
        p = curve(np.asarray(list(pts) + [pts[0]], float), 120)
        self.d.polygon([self.P(*q) for q in p], fill=col)

    def done(self):
        return np.asarray(self.img.resize((self.w, self.h), Image.LANCZOS), float) / 255


def curve(P, n):
    if len(P) == 2:
        return P[0] + (P[1] - P[0]) * np.linspace(0, 1, n)[:, None]
    Q = np.vstack([2 * P[0] - P[1], P, 2 * P[-1] - P[-2]])
    out = []
    for i in range(len(P) - 1):
        a, b, c, d = Q[i:i + 4]
        for t in np.linspace(0, 1, 30, endpoint=False):
            out.append(0.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t ** 3))
    out.append(P[-1])
    out = np.array(out)
    s = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(out, axis=0), axis=1))])
    q = np.linspace(0, s[-1], n)
    return np.stack([np.interp(q, s, out[:, 0]), np.interp(q, s, out[:, 1])], 1)


def rgba(r, g, b, a=1.0):
    return tuple(int(round(v * 255)) for v in (r, g, b, a))


def snail(c, x, y, s, f, shell, line, body, eye):
    """A round, friendly snail walking towards +x (f = -1: the other way); s = shell radius."""
    def q(u, v):
        return x + f * u * s, y + v * s
    # the foot and neck in one pull, tail to head
    c.stroke([q(-1.75, -1.02), q(-1.0, -0.98), q(0.2, -0.98), q(1.15, -0.86), q(1.62, -0.25), q(1.72, 0.20)],
             [0.06 * s, 0.30 * s, 0.42 * s, 0.46 * s, 0.42 * s, 0.38 * s], body)
    c.stroke([q(1.66, 0.28), q(1.72, 0.62), q(1.58, 0.92)], [0.12 * s, 0.08 * s, 0.07 * s], body)
    c.stroke([q(1.80, 0.26), q(2.02, 0.56), q(2.08, 0.86)], [0.12 * s, 0.08 * s, 0.07 * s], body)
    c.dot(*q(1.57, 0.95), 0.10 * s, body)
    c.dot(*q(2.09, 0.89), 0.10 * s, body)
    c.stroke([q(1.88, 0.02), q(1.80, -0.12), q(1.66, -0.12)], [0.03 * s, 0.06 * s, 0.03 * s], eye)
    # the shell: a filled round, then the spiral in one stroke
    c.dot(*q(-0.05, 0.02), 1.0 * s, shell)
    sp = []
    for i in range(46):
        a = 0.35 + i / 45 * 5.1 * math.pi
        r = 0.90 * (1 - i / 45) ** 0.85 + 0.05
        sp.append(q(-0.05 + math.cos(a) * r, 0.02 + math.sin(a) * r))
    p = np.array(sp)
    c.stroke(p, [0.17 * s, 0.20 * s, 0.17 * s, 0.13 * s, 0.10 * s, 0.05 * s], line)


def tulip(c, x, y, s, a, main, light, red):
    """A folk tulip opening in direction a."""
    ca, sa = math.cos(a), math.sin(a)

    def q(u, v):
        return x + (u * ca - v * sa) * s, y + (u * sa + v * ca) * s
    for f in (-1, 1):
        c.blob([q(0.0, 0.0), q(0.30, 0.42 * f), q(0.85, 0.52 * f), q(1.25, 0.62 * f), q(0.95, 0.18 * f), q(0.55, 0.06 * f)], main)
    c.blob([q(0.15, 0.0), q(0.62, 0.22), q(1.12, 0.0), q(0.62, -0.22)], light)
    c.stroke([q(0.35, 0.0), q(0.9, 0.0)], [0.03 * s, 0.09 * s, 0.03 * s], main)
    for v in (-0.26, 0.0, 0.26):
        c.dot(*q(1.36 - abs(v) * 0.5, v), 0.075 * s, red)


def leaf(c, x, y, s, a, bend, col, vein=None):
    ca, sa = math.cos(a), math.sin(a)

    def q(u, v):
        return x + (u * ca - v * sa) * s, y + (u * sa + v * ca) * s
    c.stroke([q(0, 0), q(0.5, bend * 0.5), q(1.0, bend * 1.4)], [0.05 * s, 0.34 * s, 0.30 * s, 0.03 * s], col)
    if vein:
        c.stroke([q(0.12, bend * 0.08), q(0.5, bend * 0.5), q(0.85, bend * 1.1)], [0.02 * s, 0.035 * s, 0.015 * s], vein)


def daisy(c, x, y, s, n, petal, heart, turn=0.0):
    for i in range(n):
        a = turn + math.tau * i / n
        c.stroke([(x + math.cos(a) * s * 0.25, y + math.sin(a) * s * 0.25), (x + math.cos(a) * s * 0.7, y + math.sin(a) * s * 0.7), (x + math.cos(a) * s, y + math.sin(a) * s)],
                 [0.12 * s, 0.34 * s, 0.30 * s, 0.14 * s], petal)
    c.dot(x, y, 0.24 * s, heart)


def garland(c, x, y, f, s, main, light, red, vein=None, reach=1.0):
    """A flowering branch that starts at (x, y) and runs sideways (f = +-1)."""
    def q(u, v):
        return x + f * u * s, y + v * s
    stem = [q(0, 0), q(0.9, 0.45), q(1.9, 0.30), q(2.9 * reach, -0.25), q(3.6 * reach, 0.10)]
    c.stroke(stem, [0.10 * s, 0.09 * s, 0.07 * s, 0.05 * s], main)
    pts = curve(np.array(stem), 60)
    for i, side, k in ((8, 1, 0.75), (14, -1, 0.85), (24, 1, 0.8), (31, -1, 0.75), (42, 1, 0.6), (48, -1, 0.55)):
        d = pts[i + 1] - pts[i]
        leaf(c, pts[i][0], pts[i][1], k * s, math.atan2(d[1], d[0]) + side * f * 0.95, -side * f * 0.22, main if i % 2 else light, vein)
    tulip(c, *q(3.55 * reach, 0.10), 0.95 * s, 0.35 if f > 0 else math.pi - 0.35, main, light, red)
    # a curl with a bud above, a daisy below
    c.stroke([q(1.25, 0.45), q(1.75, 1.05), q(2.35, 1.10), q(2.45, 0.78), q(2.15, 0.72)], [0.04 * s, 0.07 * s, 0.05 * s, 0.03 * s], main)
    c.dot(*q(2.13, 0.76), 0.10 * s, red)
    c.stroke([q(1.7, 0.30), q(1.95, -0.45), q(2.05, -0.75)], [0.05 * s, 0.04 * s], main)
    daisy(c, *q(2.08, -0.98), 0.42 * s, 7, light, red, 0.3)
    for u, v in ((0.55, 0.85), (0.80, -0.40), (2.95, 0.72), (3.2, -0.78), (1.35, -0.85)):
        c.dot(*q(u * (reach if u > 2.9 else 1), v), 0.065 * s, red if u in (0.55, 2.95) else main)


# ---------------------------------------------------------------- the maps

def wear():
    n = 512
    a = noise(n, n, 90, 1, 6, 0.62)
    b = noise(n, n, 18, 2, 4, 0.6)
    h = 0.66 * a + 0.34 * b
    # long scratches, wrapped round the edges
    im = Image.new("L", (n * 3, n * 3), 0)
    d = ImageDraw.Draw(im)
    r = np.random.default_rng(3)
    for _ in range(70):
        x, y, t, L = r.random() * n, r.random() * n, r.normal(0.1, 0.5), r.uniform(12, 130)
        for ox in range(3):
            for oy in range(3):
                x0, y0 = x + ox * n, y + oy * n
                d.line([x0, y0, x0 + math.cos(t) * L, y0 + math.sin(t) * L], fill=int(r.uniform(90, 230)), width=1)
    s = np.asarray(im.filter(ImageFilter.GaussianBlur(0.6)), float)[n:2 * n, n:2 * n] / 255
    h = np.clip(h + 0.55 * s, 0, 1)
    lo, hi = np.percentile(h, [0.5, 99.5])
    save("gear_wear.png", Image.fromarray(np.uint8(np.clip((h - lo) / (hi - lo), 0, 1) * 255), "L"))


def enamel():
    W, H = 2048, 1024
    BL, BD, RD = rgba(0.10, 0.22, 0.53), rgba(0.33, 0.50, 0.77), rgba(0.74, 0.16, 0.12)
    circ = math.tau * 0.1345
    c = Canvas(W, H // 2, circ, 0.27, 2)
    for k, f in ((0.25, 1), (0.75, -1)):
        x = circ * k
        snail(c, x - 0.004 * f, 0.138, 0.030, f, BD, BL, BL, rgba(0.95, 0.94, 0.90))
        # tufts of grass on the ground it crosses
        for i in range(-4, 5):
            u = x + i * 0.0150
            for j in (-1, 0, 1):
                c.stroke([(u + j * 0.0012, 0.0700), (u + j * 0.0024, 0.0760), (u + j * 0.0052, 0.0815 + 0.0035 * (j == 0) + 0.002 * math.sin(i * 3.0 + j))],
                         [0.0022, 0.0018, 0.0006], BL if i % 2 else BD)
        for s in (-1, 1):
            garland(c, x + s * 0.066, 0.122, s, 0.0265, BL, BD, RD, rgba(0.93, 0.93, 0.90), 0.93)
        daisy(c, x - 0.030 * f, 0.203, 0.013, 8, BL, RD)
        for i in range(-3, 4):
            if abs(i) > 0:
                c.dot(x - 0.030 * f + i * 0.020, 0.203 + 0.003 * abs(i) - 0.003, 0.0026 if abs(i) % 2 else 0.0036, RD if abs(i) % 2 else BL)
    # two blue lines, one under the rim and one over the foot, pulled by hand on a turntable
    for y0, w in ((0.2405, 0.0052), (0.2315, 0.0016), (0.034, 0.0030)):
        xs = np.linspace(-0.01, circ + 0.01, 200)
        ph = rng.random(3) * 6
        ys = y0 + 0.0004 * np.sin(xs * math.tau / circ * 3 + ph[0])
        ws = w * (1 + 0.16 * np.sin(xs * math.tau / circ * 5 + ph[1]) + 0.08 * np.sin(xs * math.tau / circ * 13 + ph[2]))
        top = [c.P(a, b + e / 2) for a, b, e in zip(xs, ys, ws)]
        bot = [c.P(a, b - e / 2) for a, b, e in zip(xs, ys, ws)]
        c.d.polygon(top + bot[::-1], fill=BL)
    art = c.done()
    white = np.array([0.925, 0.915, 0.870])
    img = np.empty((H, W, 3))
    img[:] = white
    m = noise(H, W, 260, 5, 4)
    img *= (0.965 + 0.05 * m)[..., None]
    # brush paint is thinner in places
    thin = 0.80 + 0.20 * noise(H // 2, W, 40, 6, 3)
    a = art[..., 3] * thin
    low = slice(H // 2, H)
    img[low] = img[low] * (1 - a[..., None]) + art[..., :3] * a[..., None]
    rough = np.full((H, W), 0.17) + 0.05 * noise(H, W, 60, 7, 4)
    height = np.zeros((H, W))
    # speckles in the enamel
    r = np.random.default_rng(8)
    sp = np.zeros((H, W))
    for _ in range(900):
        y, x = r.integers(0, H), r.integers(0, W)
        sp[y, x] = r.uniform(0.3, 1.0)
    img *= 1 - 0.75 * np.clip(ndi.gaussian_filter(sp, 0.8, mode="wrap") * 5, 0, 1)[..., None] * 0.8
    # dirt gathers over the foot and inside at the bottom
    yy = (np.arange(H)[:, None] + 0.5) / H
    v = 1 - yy                                # 0 bottom of the picture = the foot outside
    n1 = noise(H, W, 120, 9, 5)
    dirt = np.where(v < 0.5, ss(0.17, 0.0, v + 0.10 * (n1 - 0.5)), 0) + np.where(v >= 0.5, ss(0.80, 1.0, v + 0.10 * (n1 - 0.5)), 0)
    mud = np.array([0.36, 0.28, 0.19])
    d = (np.clip(dirt, 0, 1) * (0.35 + 0.5 * noise(H, W, 30, 10, 4)))[..., None]
    img = img * (1 - d) + mud * d
    rough = np.maximum(rough, 0.17 + 0.55 * d[..., 0])
    # faint runs of old rain
    run = ndi.gaussian_filter1d(noise(H, W, 14, 11, 2) ** 3, 70, axis=0, mode="wrap")
    img *= (1 - 0.10 * np.clip(run * 2.2, 0, 1))[..., None]
    # chips: bare black iron, a rusty edge, a stain running down
    Y, X = np.mgrid[0:H, 0:W]
    wob = noise(H, W, 26, 12, 4)
    chips = [(0.05, 0.035, 15), (0.17, 0.025, 11), (0.315, 0.455, 12), (0.355, 0.040, 17), (0.46, 0.110, 9), (0.55, 0.030, 13), (0.622, 0.470, 14), (0.64, 0.445, 6),
             (0.70, 0.028, 10), (0.86, 0.060, 16), (0.885, 0.045, 7), (0.94, 0.462, 10), (0.115, 0.27, 6), (0.52, 0.32, 7),
             (0.30, 0.62, 9), (0.66, 0.56, 12), (0.83, 0.71, 7), (0.08, 0.83, 10)]
    for u, vv, rad in chips:
        cx, cy = u * W, (1 - vv) * H
        dx = np.abs(X - cx)
        dx = np.minimum(dx, W - dx)
        q = np.sqrt((dx / 1.0) ** 2 + ((Y - cy) * 1.25) ** 2) / rad + (wob - 0.5) * 1.1
        core = ss(1.0, 0.90, q)
        halo = ss(1.75, 0.95, q)
        stain = ss(rad * 0.75, 0, dx + (wob - 0.5) * rad) * np.where(Y > cy, ss(rad * 9, 0, Y - cy), 0) * (0.5 if vv < 0.5 else 0.35)
        rust = np.array([0.47, 0.25, 0.12])
        k = np.clip(0.75 * halo + 0.45 * stain, 0, 1)[..., None]
        img = img * (1 - k * 0.8) + rust * k * 0.8
        iron = np.array([0.085, 0.075, 0.075]) * (0.8 + 0.7 * wob[..., None])
        img = img * (1 - core[..., None]) + iron * core[..., None]
        rough = np.where(core > 0.3, 0.72, np.maximum(rough, 0.17 + 0.4 * k[..., 0]))
        height -= core * 1.0
    out = np.concatenate([np.clip(img, 0, 1), np.clip(rough, 0, 1)[..., None]], -1)
    save("gear_enamel_col.png", Image.fromarray(np.uint8(out * 255 + 0.5), "RGBA"))
    height = ndi.gaussian_filter(height, 0.9, mode="wrap") * 6 + noise(H, W, 34, 13, 3) * 0.6
    save("gear_enamel_nrm.png", normal(height, 1.0).resize((W // 2, H // 2), Image.LANCZOS))


def festes():
    W, H = 1024, 512
    top = 384
    CR, YE, RD, WH, LG = rgba(0.90, 0.84, 0.66), rgba(0.90, 0.66, 0.20), rgba(0.74, 0.16, 0.10), rgba(0.96, 0.94, 0.88), rgba(0.55, 0.66, 0.36)
    c = Canvas(W, top, 0.57, 0.232, 3)       # as wide as the four stakes let it show
    snail(c, 0.287, 0.124, 0.050, 1, CR, RD, YE, rgba(0.25, 0.14, 0.10))
    for i in range(3):                       # it is in a hurry
        y = 0.158 - i * 0.031
        c.stroke([(0.212 - i * 0.004, y), (0.190 - i * 0.003, y + 0.001), (0.166 + (i % 2) * 0.008, y - 0.001)], [0.0040, 0.0034, 0.0008], WH)
    garland(c, 0.122, 0.080, -1, 0.0255, CR, LG, RD, None, 1.0)
    garland(c, 0.448, 0.080, 1, 0.0255, CR, LG, RD, None, 1.0)
    daisy(c, 0.066, 0.172, 0.019, 9, WH, YE)
    daisy(c, 0.504, 0.172, 0.019, 9, WH, YE)
    for x, y in ((0.175, 0.200), (0.231, 0.206), (0.343, 0.208), (0.397, 0.196), (0.02, 0.045), (0.55, 0.045), (0.287, 0.042), (0.257, 0.040), (0.317, 0.040)):
        c.dot(x, y, 0.0038, YE)
    a = c.done()
    n = noise(top, W, 46, 31, 5, 0.6)
    gone = ss(0.80, 0.86, n + 0.10 * noise(top, W, 9, 32, 2))      # flaked off in places
    al = a[..., 3] * (1 - gone) * (0.90 + 0.10 * noise(top, W, 20, 33, 3))
    rgb = a[..., :3] / np.maximum(a[..., 3:], 1e-3) * (a[..., 3:] > 0) if False else a[..., :3]
    # spread the paint's colour under the transparent parts so the edges stay clean
    solid = a[..., 3] > 0.6
    idx = ndi.distance_transform_edt(~solid, return_distances=False, return_indices=True)
    rgb = rgb[idx[0], idx[1]]
    out = np.zeros((H, W, 4))
    out[:top] = np.concatenate([rgb * (0.90 + 0.12 * noise(top, W, 30, 34, 4))[..., None], al[..., None]], -1)
    # the number plate
    k = 3
    h = H - top - 9                           # v 0..0.232
    im = Image.new("RGB", (W * k, h * k), (236, 236, 230))
    d = ImageDraw.Draw(im)
    d.rounded_rectangle([6 * k, 5 * k, (W - 6) * k, (h - 5) * k], 14 * k, outline=(20, 20, 24), width=4 * k)
    d.rounded_rectangle([12 * k, 10 * k, 98 * k, (h - 10) * k], 8 * k, fill=(24, 58, 140))
    f = ImageFont.truetype(os.path.join(FONTS, "Nunito.ttf"), 100 * k)
    try:
        f.set_variation_by_axes([900])
    except Exception:
        pass
    fs = f.font_variant(size=44 * k)
    try:
        fs.set_variation_by_axes([800])
    except Exception:
        pass
    d.text((55 * k, (h - 20) * k), "H", font=fs, fill=(240, 240, 235), anchor="ms")
    im2 = Image.new("RGBA", im.size, (0, 0, 0, 0))
    q = Canvas(W * k, h * k, 0.168, 0.042, 1)
    snail(q, 0.0084, 0.0300, 0.0036, 1, rgba(0.95, 0.78, 0.2), rgba(0.10, 0.22, 0.55), rgba(0.95, 0.78, 0.2), rgba(0.1, 0.2, 0.5))
    im2 = q.img
    im.paste(im2, (0, 0), im2)
    t = Image.new("L", (W * k, h * k), 0)
    ImageDraw.Draw(t).text(((98 + (W - 98 - 8) / 2) * k, h * k * 0.53), "CSI·GA 1", font=f, fill=255, anchor="mm")
    box = t.getbbox()
    g = t.crop(box).resize((int(640 * k), int((h - 36) * k)), Image.LANCZOS)
    im.paste((22, 22, 26), (int((98 + (W - 98 - 8) / 2) * k - g.width / 2), int(h * k * 0.5 - g.height / 2)), g)
    p = np.asarray(im.resize((W, h), Image.LANCZOS), float) / 255
    dirt = noise(h, W, 60, 41, 5) ** 2 * 0.45 + ss(h * 0.55, h, np.arange(h)[:, None] + 12 * (noise(h, W, 30, 42, 3) - 0.5)) * 0.35
    p = p * (1 - dirt[..., None]) + np.array([0.36, 0.28, 0.19]) * dirt[..., None]
    out[H - h:, :, :3] = p
    out[H - h:, :, 3] = 1.0
    save("gear_festes.png", Image.fromarray(np.uint8(np.clip(out, 0, 1) * 255 + 0.5), "RGBA"))


def pecset():
    """The stencil on the sack: worn blue-black ink, broken up by the weave."""
    W, H = 512, 512
    k = 3
    im = Image.new("L", (W * k, H * k), 0)
    d = ImageDraw.Draw(im)
    f = ImageFont.truetype(os.path.join(FONTS, "Nunito.ttf"), 96 * k)
    try:
        f.set_variation_by_axes([900])
    except Exception:
        pass
    small = f.font_variant(size=50 * k)
    try:
        small.set_variation_by_axes([900])
    except Exception:
        pass
    d.text((W * k / 2, 92 * k), "CSIGA", font=f, fill=255, anchor="mm")
    d.text((W * k / 2, 424 * k), "ELSŐ OSZTÁLY", font=small, fill=255, anchor="mm")
    for y in (158, 372):
        d.rectangle([60 * k, y * k, (W - 60) * k, (y + 7) * k], fill=255)
    c = Canvas(W, H, 0.5, 0.5, k)
    ink, no = rgba(1, 1, 1), rgba(0, 0, 0)
    snail(c, 0.238, 0.236, 0.056, 1, ink, no, ink, no)
    a = np.asarray(c.img.convert("RGBA"), float)
    art = a[..., 0] / 255 * a[..., 3] / 255
    m = np.maximum(np.asarray(im, float) / 255, art)
    # stencil bridges
    for x in (0.205, 0.262):
        q = int(x / 0.5 * W * k)
        m[int(H * k * 0.38):int(H * k * 0.66), q - 5:q + 6] *= 0.0
    m = np.asarray(Image.fromarray(np.uint8(m * 255)).resize((W, H), Image.LANCZOS), float) / 255
    y, x = np.mgrid[0:H, 0:W]
    weave = 0.5 + 0.25 * np.sin(x * math.tau / 7.5) + 0.25 * np.sin(y * math.tau / 7.5)
    n = noise(H, W, 70, 71, 5, 0.62)
    al = m * np.clip(0.30 + 0.75 * n + 0.55 * (weave - 0.5), 0, 1) * ss(0.12, 0.34, n)
    rgb = np.empty((H, W, 3))
    rgb[:] = (0.13, 0.13, 0.17)
    save("gear_pecset.png", Image.fromarray(np.uint8(np.clip(np.concatenate([rgb, al[..., None] * 0.9], -1), 0, 1) * 255 + 0.5), "RGBA"))


def burlap():
    n, T = 512, 36                           # threads across the sheet
    r = np.random.default_rng(50)
    y, x = np.mgrid[0:n, 0:n] / n
    # threads wander a little and are not all as thick
    wx = (noise(n, n, 120, 51, 3) - 0.5) * 0.010 + (noise(n, n, 30, 52, 2) - 0.5) * 0.004
    wy = (noise(n, n, 120, 53, 3) - 0.5) * 0.010 + (noise(n, n, 30, 54, 2) - 0.5) * 0.004
    u, v = (x + wx) * T, (y + wy) * T
    iu, iv = np.floor(u).astype(int), np.floor(v).astype(int)
    fu, fv = u - iu - 0.5, v - iv - 0.5
    tw, tf = r.uniform(0.36, 0.50, T), r.uniform(0.36, 0.50, T)
    cw, cf = r.uniform(0.80, 1.10, T), r.uniform(0.80, 1.10, T)
    along_u = 0.85 + 0.3 * noise(n, n, 26, 55, 2)
    warp_w, weft_w = tw[iu % T] * along_u, tf[iv % T] * along_u
    warp = np.sqrt(np.clip(1 - (fu / warp_w) ** 2, 0, 1))
    weft = np.sqrt(np.clip(1 - (fv / weft_w) ** 2, 0, 1))
    over = np.where((iu + iv) % 2 == 0, 1.0, -1.0)
    lift_w = 0.5 + 0.5 * over * np.cos(fv * math.pi)
    lift_f = 0.5 - 0.5 * over * np.cos(fu * math.pi)
    hw = np.where(warp > 0, 0.25 + 0.45 * lift_w + 0.30 * warp, 0)
    hf = np.where(weft > 0, 0.25 + 0.45 * lift_f + 0.30 * weft, 0)
    top_w = hw >= hf
    h = np.maximum(hw, hf)
    # the twist of the yarn
    tws = np.where(top_w, np.sin((fv * 3.2 + fu * 2.2) * math.tau), np.sin((fu * 3.2 - fv * 2.2) * math.tau))
    h = h + 0.05 * tws * (h > 0)
    fibre = ndi.gaussian_filter(r.random((n, n)), 0.7, mode="wrap")
    fibre = (fibre - fibre.mean()) / fibre.std()
    base = np.array([0.66, 0.53, 0.35])
    tone = np.where(top_w, cw[iu % T], cf[iv % T]) * (0.78 + 0.30 * np.clip(h, 0, 1)) + 0.035 * fibre
    tone *= 0.90 + 0.18 * noise(n, n, 160, 56, 4)
    col = base * tone[..., None]
    gap = (h <= 0.02)
    col[gap] = np.array([0.16, 0.115, 0.07])
    # darker slubs here and there
    sl = ss(0.80, 0.95, noise(n, n, 22, 57, 2))
    col *= (1 - 0.22 * sl)[..., None]
    a = np.full((n, n), 0.93)
    save("burlap_col.png", Image.fromarray(np.uint8(np.clip(np.concatenate([col, a[..., None]], -1), 0, 1) * 255 + 0.5), "RGBA"))
    save("burlap_nrm.png", normal(ndi.gaussian_filter(h + 0.03 * fibre, 0.6, mode="wrap") * 5.5, 1.0))


def leather():
    """Harness leather: fine grain, soft clouds where hands and rain have been, a few faint creases."""
    n = 512
    r = np.random.default_rng(60)
    P = r.random((5200, 2))
    P3 = np.concatenate([P + np.array([i, j]) for i in (-1, 0, 1) for j in (-1, 0, 1)])
    P3 = P3[((P3 > -0.1) & (P3 < 1.1)).all(1)]
    from scipy.spatial import cKDTree
    y, x = np.mgrid[0:n, 0:n] / n
    x = x + (noise(n, n, 40, 61, 3) - 0.5) * 0.02
    d, _ = cKDTree(P3).query(np.stack([x.ravel(), y.ravel()], 1), k=2)
    cell = np.clip((d[:, 1] - d[:, 0]).reshape(n, n) * 150, 0, 1)
    crease = ss(0.95, 0.995, 1 - np.abs(noise(n, n, 170, 62, 3) - 0.5) * 2)
    scuff = ss(0.55, 0.8, noise(n, n, 120, 66, 4))
    h = cell ** 0.5 * 0.35 - crease * 0.5 + noise(n, n, 60, 63, 3) * 0.6
    tone = 0.80 + 0.06 * cell + 0.16 * (noise(n, n, 170, 64, 3) - 0.5) - 0.10 * crease + 0.06 * scuff
    col = np.array([1.0, 0.97, 0.93]) * tone[..., None]
    a = 0.60 + 0.10 * (1 - cell) + 0.14 * noise(n, n, 90, 65, 3) + 0.08 * scuff
    save("leather_col.png", Image.fromarray(np.uint8(np.clip(np.concatenate([col, a[..., None]], -1), 0, 1) * 255 + 0.5), "RGBA"))
    save("leather_nrm.png", normal(ndi.gaussian_filter(h, 0.7, mode="wrap") * 2.4, 1.0))


if __name__ == "__main__":
    want = sys.argv[2:] or ["wear", "enamel", "festes", "pecset", "burlap", "leather"]
    for w in want:
        globals()[w]()
