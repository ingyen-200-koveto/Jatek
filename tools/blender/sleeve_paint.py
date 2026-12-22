# Textures for the first-person sleeves and the bare forearm (tools/blender/sleeve.py): u runs
# round the arm, v along it, one tile = one arm length.
#
#   python3 tools/blender/sleeve_paint.py OUT_DIR
#
# *_col.png: colour multiplier (mid grey = the look's own colour), alpha unused.
# *_nrm.png: relief, green up. *_orm.png: shade, roughness, how wet it gets.

import os
import sys

import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter

W, HH = 1024, 1536
LEN = 0.48                    # metres of arm in one texture height
ROUND = 0.30                  # metres round
TAU = 2 * np.pi


def ss(a, b, x):
    t = np.clip((x - a) / (b - a), 0.0, 1.0)
    return t * t * (3 - 2 * t)


def fbm(cx, cy, seed, octaves=4):
    """Tiling noise with cx by cy cells over the texture, 0..1."""
    out = np.zeros((HH, W))
    amp, tot = 1.0, 0.0
    g = np.random.default_rng(seed)
    for o in range(octaves):
        nx, ny = int(cx * 2 ** o), int(cy * 2 ** o)
        a = g.random((ny, nx))
        X = np.arange(W) / W * nx
        Y = np.arange(HH) / HH * ny
        xi, yi = np.floor(X).astype(int), np.floor(Y).astype(int)
        fx, fy = X - xi, Y - yi
        fx, fy = fx * fx * (3 - 2 * fx), fy * fy * (3 - 2 * fy)
        x1, y1 = (xi + 1) % nx, (yi + 1) % ny
        t = a[np.ix_(yi, xi)] * (1 - fx) + a[np.ix_(yi, x1)] * fx
        b = a[np.ix_(y1, xi)] * (1 - fx) + a[np.ix_(y1, x1)] * fx
        out += amp * (t * (1 - fy)[:, None] + b * fy[:, None])
        tot += amp
        amp *= 0.5
    return out / tot


def normals(h):
    """h in millimetres -> normal map. Rows run down the image, v runs up."""
    mx, my = ROUND * 1000 / W, LEN * 1000 / HH
    gx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) / 2 / mx
    gy = np.gradient(h, axis=0) / my
    nx, ny = -gx, gy
    ln = np.sqrt(nx * nx + ny * ny + 1)
    return np.stack([nx / ln, ny / ln, 1 / ln], axis=-1) * 0.5 + 0.5


def save(d, name, col, h, ao, rough, wet):
    if col.ndim == 2:
        col = np.repeat(col[..., None], 3, axis=2)
    for a, n in [(col, "col"), (normals(h), "nrm"), (np.stack([ao, rough, wet], axis=-1), "orm")]:
        Image.fromarray((np.clip(a, 0, 1) * 255 + 0.5).astype(np.uint8)).save(os.path.join(d, "sleeve_%s_%s.png" % (name, n)))


U = (np.arange(W) + 0.5) / W
VV = 1.0 - (np.arange(HH) + 0.5) / HH           # v up
u, v = np.meshgrid(U, VV * LEN)                 # v in metres from the edge of the sleeve
xm, ym = u * ROUND * 1000, v * 1000             # millimetres


def knit(a, b):
    x = a - np.floor(a)
    half = np.abs(x - 0.5) * 2.0
    leg = np.clip(1.0 - np.abs(half - 0.5) * 2.0, 0, 1) ** 0.55
    return leg * (0.45 + 0.55 * (0.5 + 0.5 * np.cos(TAU * (b + half * 0.62))) ** 0.8)


def coat(d):
    n = fbm(6, 9, 1)
    grain = fbm(200, 300, 2, 2)
    weave = 0.5 + 0.25 * np.cos(TAU * xm / 0.95) + 0.25 * np.cos(TAU * ym / 0.95)
    h = 0.035 * weave + 0.06 * grain + 0.35 * fbm(26, 40, 3, 3)
    col = 0.5 * (0.93 + 0.14 * n)
    ao = np.ones_like(h)
    rough = 0.42 + 0.12 * grain

    def stitch(dist, along, pitch):
        """A row of machine stitches: threads lying in a pulled-in groove."""
        run = np.abs((along / pitch) % 1.0 - 0.5) * 2
        thread = ss(0.95, 0.75, run) * np.clip(1 - (dist / 0.42) ** 2, 0, 1) ** 0.5
        return thread, np.exp(-(dist / 1.1) ** 2)

    # the hem, turned over and sewn twice
    for y0 in (17.5, 21.0):
        th, gr = stitch(ym - y0, xm, 3.0)
        h += th * 0.32 - gr * 0.45
        col = col * (1 - 0.35 * gr) + th * 0.22
        ao *= 1 - 0.35 * gr
    h += 0.7 * ss(22.6, 21.6, ym)                                   # the doubled cloth is thicker
    pucker = np.sin(TAU * xm / 9.0 + 3 * fbm(20, 4, 5, 2)) * np.exp(-((ym - 19) / 7) ** 2)
    h += 0.22 * pucker
    # the long seam under the arm, felled: one step, two rows of stitches
    s0 = 0.79 * ROUND * 1000
    for dx in (0.0, 5.0):
        th, gr = stitch(xm - s0 - dx, ym, 3.0)
        h += th * 0.32 - gr * 0.4
        col = col * (1 - 0.3 * gr) + th * 0.2
        ao *= 1 - 0.3 * gr
    h += 0.55 * ss(s0 - 1.2, s0 - 0.4, xm) * ss(s0 + 6.4, s0 + 5.6, xm)
    # creases worn into the coating, and mud near the edge
    c = 1 - np.abs(fbm(16, 18, 6, 3) * 2 - 1)
    cr = np.clip(c, 0, 1) ** 14
    h -= cr * 0.18
    col = col * (1 - 0.18 * cr) + 0.06 * cr * n
    mud = ss(0.56, 0.68, fbm(16, 26, 7, 4) + 0.16 * np.exp(-ym / 28.0) - 0.05) * (0.25 + 0.75 * np.exp(-ym / 90.0))
    rgb = np.repeat(col[..., None], 3, axis=2)
    rgb = rgb * (1 - mud[..., None]) + np.array([0.2, 0.15, 0.1]) * mud[..., None]
    h += mud * 0.25 * grain
    save(d, "coat", rgb, h, ao, rough * (1 - mud) + 0.8 * mud, 1 - 0.7 * mud)


def jumper(d):
    cols = 72
    a = u * cols + 0.10 * np.sin(ym / 23.0) + 0.06 * np.sin(ym / 7.3 + 1)
    b = ym / 3.3 + 0.08 * np.sin(xm / 17.0)
    k = knit(a, b)
    rib_k = ss(40.0, 34.0, ym)
    rib = ss(0.1, 0.7, 0.5 + 0.5 * np.cos(TAU * u * 36))
    h = (1.5 * k) * (1 - rib_k) + rib_k * (1.7 * rib + 0.7 * knit(u * cols, ym / 3.0))
    fuzz = fbm(330, 480, 11, 2)
    h += 0.25 * fuzz
    deep = k * (1 - rib_k) + rib_k * (0.3 + 0.7 * rib) * (0.6 + 0.4 * knit(u * cols, ym / 3.0))
    n = fbm(5, 8, 12)
    fleck = fbm(120, 190, 13, 1)
    col = (0.30 + 0.27 * deep) * (0.9 + 0.2 * n) * (0.88 + 0.24 * fleck)
    lint = ss(0.80, 0.9, fbm(150, 230, 14, 1)) * 0.10
    ao = np.clip(0.35 + 0.65 * deep, 0, 1)
    save(d, "knit", col + lint, h, ao, np.full_like(h, 0.93), np.full_like(h, 0.25))


def arm(d):
    g = np.random.default_rng(21)
    n = fbm(5, 8, 22)
    fine = fbm(90, 140, 23, 3)
    pores = fbm(260, 390, 24, 1)
    # skin lines: a fine diamond net that stretches along the arm
    q = np.sin(TAU * (xm / 2.1 + ym / 5.2) + 5 * fine) * np.sin(TAU * (xm / 2.1 - ym / 5.2) + 5 * fine)
    h = 0.05 * fine + 0.022 * q - 0.05 * ss(0.62, 0.8, pores)
    rgb = np.ones((HH, W, 3)) * 0.5
    rgb *= (0.93 + 0.14 * n)[..., None]
    rgb[..., 0] *= 1.0 + 0.10 * (fbm(8, 12, 25) - 0.5)
    rgb[..., 1] *= 0.985 + 0.05 * (fine - 0.5)
    # veins on the back of the wrist and up the inside
    vein = np.zeros((HH, W))
    for x0, amp, per, ph in [(0.24, 0.016, 0.19, 0.3), (0.31, 0.02, 0.15, 1.9), (0.19, 0.014, 0.23, 4.0), (0.70, 0.013, 0.2, 0.8), (0.77, 0.017, 0.17, 2.4)]:
        c = x0 + amp * np.sin(v / per * TAU + ph) + 0.05 * v * np.sin(ph)
        w = 1.9 + 0.7 * np.sin(v * 31 + ph)
        vein = np.maximum(vein, np.exp(-(((u - c) * ROUND * 1000) / w) ** 2) * ss(0.30, 0.12, v))
    vein = gaussian_filter(vein, 1.2)
    h += 0.75 * vein
    rgb *= 1 - vein[..., None] * np.array([0.085, 0.03, 0.0])
    # freckles
    fr = np.zeros((HH, W))
    for _ in range(170):
        cx, cy, r = g.random(), g.random() * LEN, g.uniform(0.35, 1.0)
        i0, j0 = int(cx * W), int((1 - cy / LEN) * HH)
        s = 9
        ii = (np.arange(i0 - s, i0 + s + 1)) % W
        jj = np.clip(np.arange(j0 - s, j0 + s + 1), 0, HH - 1)
        dx = (np.arange(-s, s + 1) * ROUND * 1000 / W)[None, :]
        dy = (np.arange(-s, s + 1) * LEN * 1000 / HH)[:, None]
        k = np.exp(-(dx * dx + dy * dy) / (r * r))
        fr[np.ix_(jj, ii)] = np.maximum(fr[np.ix_(jj, ii)], k * g.uniform(0.25, 0.8))
    rgb *= 1 - fr[..., None] * np.array([0.16, 0.24, 0.28])
    # hairs: short, fine, lying towards the little finger's side, thinner on the inner arm
    from PIL import ImageDraw
    im = Image.new("L", (W * 2, HH * 2), 0)
    dr = ImageDraw.Draw(im)
    for _ in range(2600):
        cx, cy = g.random(), g.uniform(0.03, LEN)
        back = 0.5 + 0.5 * np.cos(TAU * (cx - 0.25))
        if g.random() > back ** 1.6 * ss(0.02, 0.10, cy):
            continue
        L = g.uniform(5, 11)
        an = g.normal(-1.95, 0.3)
        bend = g.normal(0, 0.35)
        pts = []
        for k in range(6):
            t = k / 5.0
            pts.append((cx * W * 2 + np.cos(an + bend * t) * L * t / (ROUND * 1000 / (W * 2)),
                        (1 - cy / LEN) * HH * 2 - np.sin(an + bend * t) * L * t / (LEN * 1000 / (HH * 2))))
        dr.line(pts, fill=int(g.uniform(110, 230)), width=1)
    hair = np.asarray(im.resize((W, HH), Image.LANCZOS)).astype(float) / 255
    rgb *= 1 - hair[..., None] * np.array([0.45, 0.5, 0.55])
    h += hair * 0.10
    save(d, "arm", rgb, h, np.ones((HH, W)), 0.60 + 0.14 * fine - 0.05 * vein, np.full((HH, W), 0.42))


if __name__ == "__main__":
    out = sys.argv[1]
    kinds = sys.argv[2:] or ["coat", "jumper", "arm"]
    for k in kinds:
        globals()[k](out)
    print("sleeve textures:", ", ".join(kinds))
