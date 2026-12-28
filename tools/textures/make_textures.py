#!/usr/bin/env python3
"""Csigaszedő textures, drawn from scratch with numpy: no photos, no AI, no downloaded packs.

Every ground and bark texture tiles seamlessly (spectral noise, periodic cell noise and stamps that
wrap round the edges). Each material is written as two PNGs:
  <name>_col.png  albedo in RGB (sRGB), roughness in A
  <name>_nrm.png  tangent-space normal map (OpenGL / Godot convention: green points up the image)
The leaf atlas (leaves_col.png / leaves_nrm.png) holds 4x4 cells of twigs with leaves, alpha = leaf.

  python3 tools/textures/make_textures.py assets/textures [name ...]
"""
import math
import os
import sys

import numpy as np
from PIL import Image
from scipy import ndimage
from scipy.spatial import cKDTree

OUT = sys.argv[1] if len(sys.argv) > 1 else "assets/textures"
ONLY = set(sys.argv[2:])

# --- building blocks -----------------------------------------------------------------------------


def norm01(a):
    a = a - a.min()
    return a / max(a.max(), 1e-9)


def fbm(n, beta=2.0, seed=0, lo=1.0, hi=None, sx=1.0, sy=1.0):
    """Tileable fractal noise by spectral synthesis. sy > 1 stretches the features down the image
    (vertical streaks); sx > 1 stretches them across it (horizontal bands)."""
    r = np.random.default_rng(seed)
    w = r.standard_normal((n, n))
    f = np.fft.fftfreq(n) * n
    k = np.sqrt((f[None, :] * sx) ** 2 + (f[:, None] * sy) ** 2)
    k[0, 0] = 1.0
    amp = k ** (-beta / 2.0)
    amp[k < lo] = 0.0
    if hi is not None:
        amp *= np.exp(-((k / hi) ** 2))
    amp[0, 0] = 0.0
    return norm01(np.real(np.fft.ifft2(np.fft.fft2(w) * amp)))


def worley(n, count, seed=0, sy=1.0, jitter=None):
    """Periodic cell noise: F1 and F2 distances in pixels (the y axis squashed by sy, so the cells
    come out sy times taller than wide). Returns (f1, f2, cell id)."""
    r = np.random.default_rng(seed)
    pts = r.random((count, 2)) * np.array([n, n / sy])
    tree = cKDTree(pts, boxsize=[n, n / sy])
    yy, xx = np.mgrid[0:n, 0:n].astype(np.float64)
    q = np.stack([xx.ravel(), (yy / sy).ravel()], axis=1)
    if jitter is not None:
        q = q + jitter * np.array([1.0, 1.0 / sy])
        q[:, 0] %= n
        q[:, 1] %= n / sy
    d, i = tree.query(q, k=2)
    return d[:, 0].reshape(n, n), d[:, 1].reshape(n, n), i[:, 0].reshape(n, n)


def warp(n, amp, seed, beta=2.6):
    """Smooth periodic offsets (pixels) to bend cell edges into wavy lines."""
    jx = (fbm(n, beta, seed) - 0.5) * 2 * amp
    jy = (fbm(n, beta, seed + 991) - 0.5) * 2 * amp
    return np.stack([jx.ravel(), jy.ravel()], axis=1)


def smooth(a, b, x):
    t = np.clip((x - a) / (b - a), 0.0, 1.0)
    return t * t * (3.0 - 2.0 * t)


def blur(a, s):
    return ndimage.gaussian_filter(a, s, mode="wrap")


def normal_map(h, strength, steepest=None):
    """Height (0..1, rows go down the image) to an OpenGL tangent-space normal map. steepest: slopes
    flatten out towards this one, so a leaf lying over another has an edge and not a black cliff."""
    dx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * 0.5 * strength
    dr = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * 0.5 * strength
    if steepest:
        k = 1.0 / np.sqrt(1.0 + (dx * dx + dr * dr) / steepest ** 2)
        dx, dr = dx * k, dr * k
    nx, ny, nz = -dx, dr, np.ones_like(h)
    ln = np.sqrt(nx * nx + ny * ny + nz * nz)
    return np.stack([nx / ln, ny / ln, nz / ln], axis=-1) * 0.5 + 0.5


def lin2srgb(c):
    c = np.clip(c, 0.0, 1.0)
    return np.where(c <= 0.0031308, c * 12.92, 1.055 * np.power(c, 1 / 2.4) - 0.055)


def save(name, albedo_lin, rough, height=None, strength=6.0, nrm=None, steepest=None):
    os.makedirs(OUT, exist_ok=True)
    rgb = lin2srgb(albedo_lin)
    a = np.clip(rough, 0, 1)[..., None]
    img = np.concatenate([rgb, a], axis=-1)
    Image.fromarray((img * 255 + 0.5).astype(np.uint8), "RGBA").save(os.path.join(OUT, name + "_col.png"), optimize=True)
    if nrm is None:
        nrm = normal_map(height, strength, steepest)
    Image.fromarray((np.clip(nrm, 0, 1) * 255 + 0.5).astype(np.uint8), "RGB").save(os.path.join(OUT, name + "_nrm.png"), optimize=True)
    print("wrote", name)


def mixc(a, b, t):
    t = t[..., None] if np.ndim(t) == 2 else t
    return a * (1 - t) + b * t


def col(r, g, b):
    return np.array([r, g, b], dtype=np.float64)


def wrap_add(canvas, patch, x0, y0, mode="max", mask=None):
    """Paste a patch into a canvas that wraps round its edges."""
    n = canvas.shape[0]
    ph, pw = patch.shape[:2]
    rows = (np.arange(ph) + y0) % n
    cols = (np.arange(pw) + x0) % n
    ix = np.ix_(rows, cols)
    if mode == "max":
        canvas[ix] = np.maximum(canvas[ix], patch)
    elif mode == "over":
        m = mask if mask.ndim == patch.ndim else mask[..., None]
        canvas[ix] = canvas[ix] * (1 - m) + patch * m
    elif mode == "add":
        canvas[ix] = canvas[ix] + patch


# --- leaves: one shape language for the litter on the ground and the leaves on the trees ---------

LEAF = {
    # half width along the leaf (u = 0 at the stalk, 1 at the tip), margin detail, vein count
    "oak": dict(lobes=4.5, depth=0.42, width=0.33, veins=6, tip=0.85),
    "beech": dict(lobes=0, depth=0.0, width=0.30, veins=8, tip=0.8, wave=0.025),
    "hornbeam": dict(lobes=0, depth=0.0, width=0.27, veins=12, tip=0.75, serr=0.05),
    "willow": dict(lobes=0, depth=0.0, width=0.10, veins=14, tip=1.0, serr=0.02),
    "poplar": dict(lobes=0, depth=0.0, width=0.42, veins=6, tip=0.55, serr=0.03, delta=True),
    "hazel": dict(lobes=0, depth=0.0, width=0.42, veins=7, tip=0.62, serr=0.06),
    "hawthorn": dict(lobes=2.5, depth=0.55, width=0.38, veins=4, tip=0.9),
    "elder": dict(lobes=0, depth=0.0, width=0.17, veins=9, tip=0.9, serr=0.04),
}


def leaf_halfwidth(u, kind):
    p = LEAF[kind]
    base = np.sin(np.pi * np.clip(u, 0, 1) ** p["tip"])
    if p.get("delta"):
        base = np.clip(u, 0, 1) ** 0.35 * (1 - np.clip(u, 0, 1)) ** 0.8 * 2.2
    w = base * p["width"]
    if p["lobes"]:
        lob = np.abs(np.cos(np.pi * u * p["lobes"]))
        w = w * (1 - p["depth"] + p["depth"] * lob ** 0.6)
    if p.get("serr"):
        w = w * (1 + p["serr"] * (2 * ((u * 34) % 1.0) - 1) * np.clip(u * 3, 0, 1))
    if p.get("wave"):
        w = w * (1 + p["wave"] * np.sin(u * 2 * np.pi * 7))
    return w


def leaf_stamp(size, angle, kind, r, curl=0.6):
    """One leaf in a square patch: (coverage 0..1, height 0..1, vein mask, u, v).
    size is the leaf length in pixels; angle the direction from the stalk to the tip."""
    S = int(size * 1.35) + 4
    yy, xx = np.mgrid[0:S, 0:S].astype(np.float64)
    cx = cy = S / 2.0
    ca, sa = math.cos(angle), math.sin(angle)
    dx, dy = xx - cx, yy - cy
    along = (dx * ca + dy * sa) / size + 0.5
    across = (-dx * sa + dy * ca) / size
    # a slight bend in the midrib
    bend = r.uniform(-0.08, 0.08)
    across = across - bend * (along - 0.5) ** 2 * 4
    w = leaf_halfwidth(along, kind)
    inside = np.clip((w - np.abs(across)) * size * 0.9, 0, 1) * (along > 0) * (along < 1)
    # the stalk
    stalk = (along > -0.18) & (along <= 0.02)
    stalk_cov = np.clip((0.012 - np.abs(across)) * size * 1.5, 0, 1) * stalk
    cov = np.maximum(inside, stalk_cov)
    # 0 on the midrib, 1 on the margin; along the stalk, where the blade has no width, it stays 1
    rel = np.clip(np.abs(across) / np.maximum(w, 1e-3), 0.0, 1.0)
    midrib = np.exp(-((across / 0.012) ** 2)) * (along > 0)
    nv = LEAF[kind]["veins"]
    phase = along * nv - np.abs(across) * nv * 1.6
    veins = np.exp(-(((phase % 1.0) - 0.5) ** 2) / 0.006) * (rel < 0.92) * 0.6
    h = (1 - rel ** 2).clip(0, 1) * 0.35 + rel ** 2 * curl * 0.5 + midrib * 0.25 - veins * 0.08
    h = h * inside + stalk_cov * 0.3
    return cov, h, np.maximum(midrib, veins), along, rel


# --- ground ----------------------------------------------------------------------------------------


def soil(n, seed, dark=0.6):
    a = fbm(n, 2.2, seed)
    b = fbm(n, 1.4, seed + 1)
    c = col(0.105, 0.066, 0.038) * dark
    c2 = col(0.18, 0.115, 0.06) * dark
    alb = mixc(c, c2, a * 0.7 + b * 0.3)
    h = a * 0.5 + b * 0.5
    return alb, h


def pebbles(n, alb, h, rough, count, rmin, rmax, seed, tint=(0.33, 0.31, 0.28), flat=18.0):
    r = np.random.default_rng(seed)
    for _ in range(count):
        rad = r.uniform(rmin, rmax)
        S = int(rad * 2 + 4)
        yy, xx = np.mgrid[0:S, 0:S].astype(np.float64) - S / 2
        e = r.uniform(0.6, 1.0)
        a = r.uniform(0, np.pi)
        u = xx * math.cos(a) + yy * math.sin(a)
        v = (-xx * math.sin(a) + yy * math.cos(a)) / e
        d = np.sqrt(u * u + v * v) / rad
        m = np.clip((1 - d) * rad * 0.8, 0, 1)
        dome = np.sqrt(np.clip(1 - d * d, 0, 1)) * rad / flat
        x0, y0 = r.integers(0, n, 2)
        t = r.uniform(0.7, 1.3)
        c = np.broadcast_to(col(*tint) * t * (0.85 + 0.3 * r.random()), (S, S, 3))
        hh = h[np.ix_((np.arange(S) + y0) % n, (np.arange(S) + x0) % n)]
        top = np.maximum(hh, dome + hh.mean() * 0.95)
        wrap_add(alb, c * (0.8 + 0.25 * dome[..., None] / max(dome.max(), 1e-3)), x0, y0, "over", m)
        wrap_add(h, top * m + hh * (1 - m) - hh, x0, y0, "add")
        wrap_add(rough, np.full((S, S), 0.45) * m + rough[np.ix_((np.arange(S) + y0) % n, (np.arange(S) + x0) % n)] * (1 - m)
                 - rough[np.ix_((np.arange(S) + y0) % n, (np.arange(S) + x0) % n)], x0, y0, "add")


def twigs(n, alb, h, count, seed, lmin=40, lmax=160):
    r = np.random.default_rng(seed)
    for _ in range(count):
        L = r.uniform(lmin, lmax)
        wdt = r.uniform(1.2, 3.2)
        a = r.uniform(0, np.pi)
        S = int(L + 8)
        yy, xx = np.mgrid[0:S, 0:S].astype(np.float64) - S / 2
        u = xx * math.cos(a) + yy * math.sin(a)
        v = -xx * math.sin(a) + yy * math.cos(a)
        v = v - np.sin(u / L * 3 + r.uniform(0, 6)) * L * 0.04
        m = np.clip((wdt - np.abs(v)) * 0.9, 0, 1) * (np.abs(u) < L / 2)
        x0, y0 = r.integers(0, n, 2)
        c = col(0.2, 0.15, 0.1) * r.uniform(0.6, 1.3)
        shade = (1 - np.abs(v) / wdt).clip(0, 1)
        patch = np.broadcast_to(c, (S, S, 3)) * (0.6 + 0.6 * shade[..., None])
        wrap_add(alb, patch, x0, y0, "over", m)
        wrap_add(h, (0.75 + shade * 0.12) * m, x0, y0, "max")


def make_litter(n=1024):
    """Forest floor in spring: last autumn's wet beech and oak leaves, dark humus, twigs, beech husks."""
    alb, h = soil(n, 11, 0.8)
    h = h * 0.25
    rough = np.full((n, n), 0.82)
    r = np.random.default_rng(3)
    pal = [col(0.17, 0.085, 0.035), col(0.22, 0.125, 0.05), col(0.13, 0.065, 0.03), col(0.26, 0.17, 0.085),
           col(0.09, 0.05, 0.028), col(0.15, 0.125, 0.085), col(0.2, 0.105, 0.04)]
    level = 0.25
    for i in range(1150):
        kind = r.choice(["beech", "beech", "beech", "oak", "oak", "hornbeam"])
        size = r.uniform(42, 78) * (1.15 if kind == "oak" else 1.0)
        cov, lh, vein, along, rel = leaf_stamp(size, r.uniform(0, 2 * np.pi), kind, r, curl=r.uniform(0.3, 1.0))
        S = cov.shape[0]
        x0, y0 = r.integers(0, n, 2)
        c = pal[r.integers(len(pal))] * r.uniform(0.8, 1.15)
        # wet dark patches and pale skeleton veins
        blotch = fbm(64, 2.0, int(r.integers(1e6)))
        blotch = ndimage.zoom(blotch, S / 64.0, order=1)[:S, :S]
        cc = np.broadcast_to(c, (S, S, 3)) * (0.75 + 0.45 * blotch[..., None])
        cc = cc * (1 - 0.25 * rel[..., None] ** 3)
        cc = mixc(cc, c * 1.35 + 0.02, vein * 0.5)
        level = 0.25 + 0.6 * i / 1150.0
        top = level + lh * 0.18
        hh = h[np.ix_((np.arange(S) + y0) % n, (np.arange(S) + x0) % n)]
        m = cov * (top > hh - 0.02)
        wrap_add(alb, cc, x0, y0, "over", m)
        wrap_add(h, top * m, x0, y0, "max")
        rr = 0.55 + 0.2 * blotch
        wrap_add(rough, rr, x0, y0, "over", m)
    twigs(n, alb, h, 45, 5)
    # beech husks: little four-valved cups
    for _ in range(40):
        rad = r.uniform(7, 11)
        S = int(rad * 3)
        yy, xx = np.mgrid[0:S, 0:S].astype(np.float64) - S / 2
        ang = np.arctan2(yy, xx)
        d = np.sqrt(xx * xx + yy * yy) / rad
        lobes = 0.75 + 0.3 * np.abs(np.cos(ang * 2 + r.uniform(0, 3)))
        m = np.clip((lobes - d) * rad * 0.7, 0, 1)
        spiky = (fbm(64, 0.5, int(r.integers(1e6)))[:S, :S] > 0.55) * 0.4
        x0, y0 = r.integers(0, n, 2)
        c = col(0.16, 0.1, 0.05) * (0.8 + spiky[..., None])
        wrap_add(alb, np.broadcast_to(c, (S, S, 3)) * (0.7 + 0.4 * d[..., None].clip(0, 1)), x0, y0, "over", m)
        wrap_add(h, (1.0 - 0.15 * (d < 0.4)) * m, x0, y0, "max")
    ao = np.clip(1.0 - (blur(h, 6) - h) * 2.4, 0.45, 1.0)
    alb = alb * ao[..., None]
    save("litter", alb, rough, h, strength=14.0, steepest=0.75)


def clods(n, count, seed, rmin, rmax, keep=1.0):
    """Rounded lumps of earth, each an uneven dome with its own size: (height 0..1, one number per lump)."""
    r = np.random.default_rng(seed)
    out = np.zeros((n, n))
    ids = np.zeros((n, n))
    rough = fbm(n, 1.2, seed + 7, lo=6)
    for _ in range(int(count * keep)):
        rad = r.uniform(rmin, rmax)
        S = int(rad * 2.8 + 4)
        yy, xx = np.mgrid[0:S, 0:S].astype(np.float64) - S / 2
        x0, y0 = r.integers(0, n, 2)
        ix = np.ix_((np.arange(S) + y0) % n, (np.arange(S) + x0) % n)
        a, e = r.uniform(0, np.pi), r.uniform(0.62, 1.0)
        u = xx * math.cos(a) + yy * math.sin(a)
        v = (-xx * math.sin(a) + yy * math.cos(a)) / e
        ang = np.arctan2(v, u)
        wob = 1 + 0.12 * np.sin(ang * 3 + r.uniform(0, 6)) + 0.08 * np.sin(ang * 5 + r.uniform(0, 6)) + 0.35 * (rough[ix] - 0.5)
        d = np.sqrt(u * u + v * v) / (rad * wob)
        dome = np.clip(1 - d ** 2.6, 0, 1) ** 0.75 * (0.6 + 0.4 * rad / rmax)
        m = dome > out[ix]
        out[ix] = np.where(m, dome, out[ix])
        ids[ix] = np.where(m, r.random(), ids[ix])
    return out, ids


def boot(n, h, r, length=150.0):
    """One boot print: a sole with a narrow waist and lugs, the mud squeezed up around it."""
    S = int(length * 1.7)
    yy, xx = np.mgrid[0:S, 0:S].astype(np.float64) - S / 2
    ang = r.uniform(0, 2 * np.pi)
    u = (xx * math.cos(ang) + yy * math.sin(ang)) / length  # -0.5 heel .. 0.5 toe
    v = (-xx * math.sin(ang) + yy * math.cos(ang)) / length
    side = 1.0 if r.random() < 0.5 else -1.0
    v = v * side + 0.035 * np.cos(u * 5.0)
    half = np.where(u < -0.12, 0.128, 0.128 + 0.05 * smooth(-0.12, 0.22, u)) - 0.03 * np.exp(-((u + 0.09) / 0.09) ** 2)
    ends = np.sqrt(np.clip(1 - np.clip((np.abs(u) - 0.36) / 0.14, 0, 1) ** 2, 0, 1))
    d = (half * ends - np.abs(v)) * length  # pixels inside the outline
    d = np.where(np.abs(u) < 0.5, d, -99.0)
    sole = smooth(-1.0, 5.0, d) * (1 - np.exp(-((u + 0.13) / 0.025) ** 2) * 0.6)
    lug = ((np.sin(u * 62 + np.abs(v) * 26) > 0.1) * (np.abs(v) > 0.018)).astype(float)
    rim = np.exp(-((d + 7) / 5.0) ** 2)
    x0, y0 = r.integers(0, n, 2)
    ix = np.ix_((np.arange(S) + y0) % n, (np.arange(S) + x0) % n)
    old = h[ix]
    floor = blur(old, 14) - 0.24 - 0.09 * blur(lug, 1.0)
    fade = 0.55 + 0.45 * smooth(0.2, 0.7, fbm(256, 2.0, int(r.integers(1e6)))[:S, :S] if S <= 256 else 1.0)
    h[ix] = old * (1 - sole * fade) + floor * sole * fade + rim * 0.1 * fade
    return ix, sole * fade


def make_mud(n=1024):
    """Trodden wet earth: clods and crumbs over smeared hollows, stones, straw and boot prints.
    The alpha channel holds the height here, not the roughness: water finds the hollows in the game."""
    broad = fbm(n, 2.8, 21)
    mid = fbm(n, 1.9, 22)
    fine = fbm(n, 1.0, 23, lo=40)
    churn = smooth(0.35, 0.65, fbm(n, 2.4, 27))  # where the ground is broken up; the rest is smeared flat
    big, idb = clods(n, 260, 31, 16, 40)
    small, ids = clods(n, 1500, 32, 6, 15)
    crumbs, idc = clods(n, 5200, 33, 2.2, 5.5)
    h = broad * 0.6 + blur(mid, 1.2) * 0.2 + fine * 0.012
    h = h + churn * (big * 0.26 + small * 0.15 + crumbs * 0.055) + (1 - churn) * crumbs * 0.012
    h = blur(h, 0.7)
    alb_t = smooth(0.25, 0.85, broad * 0.6 + mid * 0.4)
    alb = mixc(col(0.066, 0.041, 0.025), col(0.152, 0.098, 0.056), alb_t)
    alb = alb * (0.86 + 0.28 * fine[..., None])
    top = churn * np.maximum(small * (0.6 + 0.5 * ids), big * (0.5 + 0.5 * idb))
    alb = mixc(alb, col(0.2, 0.146, 0.094), np.clip(top * 0.62, 0, 1))
    alb = mixc(alb, col(0.105, 0.062, 0.034), churn * (crumbs > 0.3) * (idc > 0.55) * 0.5)
    r = np.random.default_rng(26)
    for _ in range(7):
        ix, m = boot(n, h, r)
        alb[ix] = mixc(alb[ix], alb[ix] * 0.62, m)
    # stones, half sunk
    rough = np.full((n, n), 0.7)
    h = norm01(h)
    h = h * 0.8
    pebbles(n, alb, h, rough, 60, 3, 7, 25, (0.17, 0.15, 0.125), 32.0)
    pebbles(n, alb, h, rough, 12, 9, 16, 28, (0.2, 0.18, 0.155), 42.0)
    # straw and bits of grass, bent and partly trodden under
    bury = fbm(n, 1.6, 29, lo=6)
    for _ in range(85):
        L = r.uniform(26, 84)
        a2 = r.uniform(0, 2 * np.pi)
        S = int(L * 1.2 + 8)
        yy, xx = np.mgrid[0:S, 0:S].astype(np.float64) - S / 2
        u = xx * math.cos(a2) + yy * math.sin(a2)
        v = -xx * math.sin(a2) + yy * math.cos(a2)
        v = v - (u / L) ** 2 * L * r.uniform(-0.5, 0.5) - (u / L) ** 3 * L * r.uniform(-0.6, 0.6)
        wd = r.uniform(0.9, 1.9) * np.clip(1.2 - np.abs(u) / L * 1.6, 0.2, 1)
        x0, y0 = r.integers(0, n, 2)
        ix = np.ix_((np.arange(S) + y0) % n, (np.arange(S) + x0) % n)
        m = np.clip((wd - np.abs(v)) * 0.9, 0, 1) * (np.abs(u) < L / 2) * smooth(0.36, 0.5, bury[ix]) * r.uniform(0.6, 1.0)
        c = col(0.36, 0.28, 0.14) * r.uniform(0.45, 1.0) if r.random() < 0.72 else col(0.13, 0.19, 0.055)
        alb[ix] = alb[ix] * (1 - m[..., None]) + c * m[..., None]
        h[ix] = h[ix] + m * 0.02
    ao = np.clip(1.0 - (blur(h, 5) - h) * 3.2, 0.42, 1.08)
    alb = alb * ao[..., None]
    h = np.clip((h - 0.4) * 1.35 + 0.45, 0, 1)
    save("mud", alb, h, h, strength=14.0, steepest=1.0)


def make_grass(n=1024):
    """Short meadow grass seen from above: a thatch of blades over damp soil, clover and moss."""
    alb, h = soil(n, 31, 0.9)
    h = h * 0.2
    rough = np.full((n, n), 0.85)
    r = np.random.default_rng(32)
    patch = fbm(n, 2.2, 33)
    # clover leaves (three hearts) under the grass
    for _ in range(260):
        x0, y0 = r.integers(0, n, 2)
        base = col(0.07, 0.17, 0.035) * r.uniform(0.8, 1.2)
        for j in range(3):
            ang = j * 2 * np.pi / 3 + r.uniform(-0.2, 0.2)
            cov, lh, vein, al, rel = leaf_stamp(r.uniform(12, 18), ang, "hazel", r, curl=0.2)
            S = cov.shape[0]
            ox, oy = int(math.cos(ang) * S * 0.25), int(math.sin(ang) * S * 0.25)
            cc = np.broadcast_to(base, (S, S, 3)) * (1 - 0.2 * rel[..., None])
            cc = mixc(cc, col(0.3, 0.38, 0.2), (np.abs(rel - 0.5) < 0.06) * 0.4 * (al > 0.3))
            wrap_add(alb, cc, x0 + ox - S // 2, y0 + oy - S // 2, "over", cov)
            wrap_add(h, (0.3 + lh * 0.1) * cov, x0 + ox - S // 2, y0 + oy - S // 2, "max")
    # blades: tapered strokes, the newest on top
    N = 20000
    for i in range(N):
        L = r.uniform(24, 64)
        a2 = r.uniform(0, 2 * np.pi)
        S = int(L + 8)
        yy, xx = np.mgrid[0:S, 0:S].astype(np.float64) - S / 2
        u = (xx * math.cos(a2) + yy * math.sin(a2)) / L + 0.5
        v = -xx * math.sin(a2) + yy * math.cos(a2)
        v = v - (u ** 2) * r.uniform(-6, 6)
        wdt = r.uniform(1.6, 3.2) * (1 - u * 0.8)
        m = np.clip((wdt - np.abs(v)) * 1.2, 0, 1) * (u > 0) * (u < 1)
        x0, y0 = r.integers(0, n, 2)
        g = patch[y0, x0]
        dry = r.random() < 0.06 + 0.2 * g
        if dry:
            c = col(0.3, 0.25, 0.11) * r.uniform(0.6, 1.1)
        else:
            c = mixc(col(0.05, 0.13, 0.02), col(0.2, 0.36, 0.06), np.array(r.random() * 0.8 + 0.2 * (1 - g)))
        shade = (0.5 + 0.65 * u.clip(0, 1)) * (1 - 0.25 * (np.abs(v) / np.maximum(wdt, 0.5)).clip(0, 1))
        cc = np.broadcast_to(c, (S, S, 3)) * shade[..., None]
        top = 0.35 + 0.55 * i / N + u * 0.08
        wrap_add(alb, cc, x0 - S // 2, y0 - S // 2, "over", m)
        wrap_add(h, top * m, x0 - S // 2, y0 - S // 2, "max")
        wrap_add(rough, np.full((S, S), 0.7), x0 - S // 2, y0 - S // 2, "over", m)
    ao = np.clip(1.0 - (blur(h, 4) - h) * 2.2, 0.45, 1.0)
    alb = alb * ao[..., None]
    save("grass", alb, rough, h, strength=10.0, steepest=0.7)


def make_road(n=1024):
    """Worn country asphalt: grey binder, light and dark chippings, a hairline crack, oil stains."""
    a = fbm(n, 2.0, 41)
    b = fbm(n, 0.6, 42, lo=60)
    alb = mixc(col(0.045, 0.045, 0.047), col(0.09, 0.088, 0.085), a * 0.6 + b * 0.4)
    h = b * 0.4 + a * 0.1
    rough = 0.75 + 0.15 * b
    pebbles(n, alb, h, rough, 2200, 1.5, 4.5, 43, (0.11, 0.11, 0.11))
    pebbles(n, alb, h, rough, 500, 1.5, 3.5, 44, (0.2, 0.19, 0.18))
    f1, f2, _ = worley(n, 9, 45, jitter=warp(n, 30, 451))
    crack = smooth(2.5, 0.0, f2 - f1) * smooth(0.3, 0.6, fbm(n, 2.0, 46))
    alb = alb * (1 - crack[..., None] * 0.7)
    h = h - crack * 0.4
    stain = smooth(0.62, 0.8, fbm(n, 2.4, 47))
    alb = alb * (1 - stain[..., None] * 0.35)
    rough = rough - stain * 0.3
    save("road", alb, rough, norm01(h), strength=5.0)


def make_moss(n=512):
    a = fbm(n, 1.2, 51, lo=8)
    b = fbm(n, 2.4, 52)
    f1, f2, _ = worley(n, 900, 53)
    cushions = smooth(0.0, 8.0, f1) * 0.0 + (1 - smooth(0.0, 7.0, f1)) * 0.3
    h = b * 0.5 + a * 0.35 + cushions
    alb = mixc(col(0.04, 0.085, 0.015), col(0.16, 0.25, 0.04), smooth(0.25, 0.8, h))
    alb = mixc(alb, col(0.26, 0.29, 0.07), smooth(0.75, 0.95, a) * 0.6)
    save("moss", alb, 0.75 + 0.1 * a, h, strength=8.0)


# --- bark ------------------------------------------------------------------------------------------


def make_bark_furrowed(n=1024):
    """Oak / willow: thick rounded ridges split by deep wavy vertical furrows, broken by cross cracks."""
    f1, f2, _ = worley(n, 38, 61, sy=6.0, jitter=warp(n, 40, 601))
    plates = np.sqrt(smooth(0.0, 22.0, f2 - f1))
    g1, g2, _ = worley(n, 160, 62, sy=1.3, jitter=warp(n, 14, 602))
    cross = smooth(0.0, 5.0, g2 - g1)
    fib = fbm(n, 1.5, 63, sy=8.0)
    fine = fbm(n, 1.0, 64, lo=50)
    big = fbm(n, 2.4, 67)
    top = plates * (0.7 + 0.3 * cross)
    h = top * 0.72 + fib * 0.16 + fine * 0.05 + big * 0.07
    ridge = col(0.2, 0.17, 0.135)
    deep = col(0.028, 0.021, 0.016)
    alb = mixc(deep, ridge, smooth(0.12, 0.85, h))
    alb = alb * (0.78 + 0.4 * fib[..., None]) * (0.85 + 0.3 * big[..., None])
    lichen = smooth(0.64, 0.8, fbm(n, 2.1, 65)) * smooth(0.55, 0.85, h)
    alb = mixc(alb, col(0.36, 0.38, 0.28), lichen * 0.65)
    green = smooth(0.55, 0.8, fbm(n, 2.0, 66)) * smooth(0.25, 0.6, h)
    alb = mixc(alb, col(0.1, 0.14, 0.05), green * 0.4)
    rough = 0.92 - 0.15 * (1 - h)
    save("bark_furrowed", alb, rough, h, strength=18.0)


def make_bark_smooth(n=1024):
    """Beech / hornbeam: smooth silver-grey skin, faint rings, thin lenticel dashes, lichen crusts."""
    a = fbm(n, 2.4, 71)
    rings = fbm(n, 1.4, 72, sx=7.0)  # stretched across: horizontal wrinkles
    flutes = fbm(n, 2.2, 70, sy=5.0)  # hornbeam's sinewy vertical muscles
    h = a * 0.3 + rings * 0.2 + flutes * 0.5
    alb = mixc(col(0.14, 0.138, 0.13), col(0.26, 0.252, 0.235), a * 0.6 + flutes * 0.4)
    alb = alb * (0.9 + 0.18 * rings[..., None])
    r = np.random.default_rng(73)
    rough = np.full((n, n), 0.62)
    for _ in range(320):
        S = 20
        yy, xx = np.mgrid[0:S, 0:S].astype(np.float64) - S / 2
        L = r.uniform(3, 8)
        m = np.clip(0.9 - np.abs(yy) * 0.8, 0, 1) * np.clip((L - np.abs(xx)) * 0.5, 0, 1) * r.uniform(0.3, 0.7)
        x0, y0 = r.integers(0, n, 2)
        wrap_add(alb, np.broadcast_to(col(0.12, 0.11, 0.1), (S, S, 3)), x0, y0, "over", m)
        wrap_add(h, -m * 0.05, x0, y0, "add")
    # lichen: irregular crusts, pale grey-green and whitish
    l1 = smooth(0.68, 0.74, fbm(n, 1.9, 74)) * smooth(0.4, 0.7, fbm(n, 1.0, 75, lo=30))
    l2 = smooth(0.7, 0.76, fbm(n, 1.9, 76))
    alb = mixc(alb, col(0.46, 0.48, 0.4), l1 * 0.75)
    alb = mixc(alb, col(0.55, 0.55, 0.51), l2 * 0.6)
    h = h + (l1 + l2) * 0.04
    green = smooth(0.6, 0.85, fbm(n, 2.2, 79))
    alb = mixc(alb, col(0.1, 0.14, 0.05), green * 0.4)
    save("bark_smooth", alb, rough, norm01(h), strength=7.0)


def make_bark_fissured(n=1024):
    """Old poplar: pale grey ridges with long dark diamond fissures between them."""
    f1, f2, _ = worley(n, 30, 81, sy=7.0, jitter=warp(n, 30, 801))
    ridges = np.sqrt(smooth(0.0, 26.0, f2 - f1))
    fib = fbm(n, 1.8, 82, sy=6.0)
    h = ridges * 0.8 + fib * 0.2
    alb = mixc(col(0.03, 0.026, 0.022), col(0.27, 0.26, 0.235), smooth(0.08, 0.7, h))
    alb = alb * (0.85 + 0.3 * fbm(n, 2.0, 83)[..., None])
    lichen = smooth(0.66, 0.8, fbm(n, 2.4, 84)) * smooth(0.6, 0.9, h)
    alb = mixc(alb, col(0.42, 0.44, 0.35), lichen * 0.6)
    save("bark_fissured", alb, 0.88 - 0.1 * h, h, strength=16.0)


# --- leaf atlas for tree and bush cards ------------------------------------------------------------

# 4 x 4 cells of 512 px; the order is the cell index the Blender script uses
CELLS = ["oak", "oak", "beech", "beech", "hornbeam", "hornbeam", "willow", "poplar",
         "hazel", "hazel", "hawthorn", "hawthorn_bloom", "elder", "elder_bloom", "beech_young", "poplar"]


def leaf_colour(kind, r):
    base = {
        "oak": (0.07, 0.15, 0.025), "beech": (0.12, 0.24, 0.03), "beech_young": (0.2, 0.34, 0.04),
        "hornbeam": (0.09, 0.19, 0.03), "willow": (0.16, 0.22, 0.09), "poplar": (0.08, 0.17, 0.03),
        "hazel": (0.1, 0.2, 0.035), "hawthorn": (0.07, 0.16, 0.03), "elder": (0.09, 0.18, 0.03),
    }[kind]
    return col(*base) * r.uniform(0.8, 1.25) * np.array([r.uniform(0.9, 1.15), 1.0, r.uniform(0.8, 1.1)])


def _stem_points(start, ang, length, r, steps=8, wander=0.12):
    pts = [np.array(start, dtype=np.float64)]
    for _ in range(steps):
        ang += r.uniform(-wander, wander)
        pts.append(pts[-1] + np.array([math.cos(ang), math.sin(ang)]) * length / steps)
    return pts


def _draw_stem(ca, cm, chh, pts, w0, w1, xx, yy):
    for s in range(len(pts) - 1):
        a, b = pts[s], pts[s + 1]
        d = b - a
        t = np.clip(((xx - a[0]) * d[0] + (yy - a[1]) * d[1]) / max(d @ d, 1e-6), 0, 1)
        dist = np.hypot(xx - (a[0] + t * d[0]), yy - (a[1] + t * d[1]))
        k = (s + t) / (len(pts) - 1)
        m = np.clip(w0 + (w1 - w0) * k - dist, 0, 1)
        ca[:] = mixc(ca, col(0.1, 0.07, 0.045), m)
        cm[:] = np.maximum(cm, m)
        chh[:] = np.maximum(chh, m * 0.4)


def _along(pts, t):
    f = t * (len(pts) - 1)
    i = min(int(f), len(pts) - 2)
    k = f - i
    p = pts[i] * (1 - k) + pts[i + 1] * k
    d = pts[i + 1] - pts[i]
    return p, math.atan2(d[1], d[0])


LEAF_PX = {"oak": 100, "beech": 82, "hornbeam": 78, "willow": 110, "poplar": 92, "hazel": 100, "hawthorn": 58, "elder": 70}


def make_leaves(n=2048, cell=512):
    alb = np.zeros((n, n, 3))
    alpha = np.zeros((n, n))
    h = np.zeros((n, n))
    yy, xx = np.mgrid[0:cell, 0:cell].astype(np.float64)
    for ci, name in enumerate(CELLS):
        r = np.random.default_rng(100 + ci)
        kind = name.replace("_bloom", "").replace("_young", "")
        bloom = name.endswith("_bloom")
        cx0, cy0 = (ci % 4) * cell, (ci // 4) * cell
        ca = np.zeros((cell, cell, 3))
        cm = np.zeros((cell, cell))
        chh = np.zeros((cell, cell))
        L0 = LEAF_PX[kind] * (0.9 if name == "beech_young" else 1.0)
        # a main shoot up the card and side shoots off it
        main = _stem_points((cell * 0.5, cell * 0.985), -np.pi / 2 + r.uniform(-0.12, 0.12), cell * 0.7, r)
        stems = [(main, 4.5, 1.2)]
        nside = {"willow": 6, "poplar": 3}.get(kind, 4)
        for k in range(nside):
            t = 0.22 + 0.55 * k / max(nside - 1, 1) + r.uniform(-0.04, 0.04)
            p, a = _along(main, t)
            side = 1 if k % 2 == 0 else -1
            sa = a + side * r.uniform(0.55, 0.85)
            stems.append((_stem_points(p, sa, cell * r.uniform(0.22, 0.33) * (1.1 - t * 0.5), r, 6), 2.6, 0.9))
        for pts, w0, w1 in stems:
            _draw_stem(ca, cm, chh, pts, w0, w1, xx, yy)
        leaves = []
        for si, (pts, w0, w1) in enumerate(stems):
            length = sum(np.linalg.norm(pts[i + 1] - pts[i]) for i in range(len(pts) - 1))
            count = max(2, int(length / (L0 * (0.22 if kind == "willow" else 0.42))))
            t0 = 0.12 if si == 0 else 0.15
            for k in range(count):
                t = t0 + (1 - t0) * (k + 0.5) / count
                p, a = _along(pts, t)
                side = 1 if (k + si) % 2 == 0 else -1
                la = a + side * r.uniform(0.75, 1.2)
                leaves.append((p, la, L0 * r.uniform(0.75, 1.1) * (0.8 + 0.25 * t)))
            p, a = _along(pts, 1.0)
            leaves.append((p, a + r.uniform(-0.15, 0.15), L0 * r.uniform(0.85, 1.05)))
        order = r.permutation(len(leaves))
        for i in order:
            p, la, L = leaves[i]
            if kind == "elder":
                for j in range(5):
                    off = np.array([math.cos(la), math.sin(la)]) * (L * 0.35 + j * L * 0.3)
                    sub = la + ((0.95 if j % 2 else -0.95) if j < 4 else 0.0)
                    q = p + off + np.array([math.cos(sub), math.sin(sub)]) * L * 0.4
                    _paste_leaf(ca, cm, chh, q, sub, L * r.uniform(0.8, 1.0), kind, r, leaf_colour(kind, r))
                continue
            c = leaf_colour("beech_young" if name == "beech_young" else kind, r)
            _paste_leaf(ca, cm, chh, p + np.array([math.cos(la), math.sin(la)]) * L * 0.58, la, L, kind, r, c)
        if bloom:
            heads = 3 if kind == "elder" else 7
            for _ in range(heads):
                c = np.array([r.uniform(0.2, 0.8) * cell, r.uniform(0.12, 0.6) * cell])
                rad = r.uniform(45, 70) if kind == "elder" else r.uniform(22, 34)
                for _ in range(int(rad * (2.2 if kind == "elder" else 0.5))):
                    q = c + r.standard_normal(2) * rad * 0.42
                    fr = r.uniform(4, 6.5) if kind == "elder" else r.uniform(7, 10)
                    sl = (slice(max(int(q[1] - 14), 0), min(int(q[1] + 14), cell)), slice(max(int(q[0] - 14), 0), min(int(q[0] + 14), cell)))
                    d = np.hypot(xx[sl] - q[0], yy[sl] - q[1])
                    angp = np.arctan2(yy[sl] - q[1], xx[sl] - q[0])
                    petals = fr * (0.72 + 0.28 * np.abs(np.cos(angp * 2.5)))
                    m = np.clip(petals - d, 0, 1)
                    fc = (col(0.8, 0.77, 0.62) if kind == "elder" else col(0.88, 0.86, 0.82)) * r.uniform(0.85, 1.0)
                    centre = np.clip(fr * 0.3 - d, 0, 1)
                    ca[sl] = mixc(mixc(ca[sl], fc * (0.8 + 0.2 * (d / fr).clip(0, 1))[..., None], m), col(0.55, 0.5, 0.18), centre * 0.8)
                    cm[sl] = np.maximum(cm[sl], m)
                    chh[sl] = np.maximum(chh[sl], m * 0.8)
        alb[cy0:cy0 + cell, cx0:cx0 + cell] = ca
        alpha[cy0:cy0 + cell, cx0:cx0 + cell] = cm
        h[cy0:cy0 + cell, cx0:cx0 + cell] = chh
    # bleed colour into the transparent pixels so the mip levels do not go dark at the edges
    filled = alb.copy()
    mask = alpha > 0.5
    for _ in range(24):
        grown = ndimage.binary_dilation(mask)
        new = grown & ~mask
        if not new.any():
            break
        acc = np.zeros_like(filled)
        cnt = np.zeros(mask.shape)
        for dy, dx in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            sm = np.roll(mask, (dy, dx), (0, 1))
            acc += np.roll(filled, (dy, dx), (0, 1)) * sm[..., None]
            cnt += sm
        filled[new] = acc[new] / np.maximum(cnt[new], 1)[..., None]
        mask = grown
    # whatever is still empty takes the nearest leaf's colour, so even the smallest mips stay leafy
    if not mask.all():
        _, (iy, ix) = ndimage.distance_transform_edt(~mask, return_indices=True)
        filled = filled[iy, ix]
    rgb = lin2srgb(filled)
    img = np.concatenate([rgb, alpha[..., None]], axis=-1)
    os.makedirs(OUT, exist_ok=True)
    Image.fromarray((img * 255 + 0.5).astype(np.uint8), "RGBA").save(os.path.join(OUT, "leaves_col.png"), optimize=True)
    nrm = normal_map(blur(h, 0.8), 8.0)
    Image.fromarray((nrm * 255 + 0.5).astype(np.uint8), "RGB").save(os.path.join(OUT, "leaves_nrm.png"), optimize=True)
    print("wrote leaves")


def _paste_leaf(ca, cm, chh, centre, ang, L, kind, r, c):
    cov, lh, vein, along, rel = leaf_stamp(L, ang, kind, r, curl=r.uniform(0.2, 0.6))
    S = cov.shape[0]
    x0 = int(centre[0] - S / 2)
    y0 = int(centre[1] - S / 2)
    cell = ca.shape[0]
    ys = slice(max(y0, 0), min(y0 + S, cell))
    xs = slice(max(x0, 0), min(x0 + S, cell))
    if ys.stop <= ys.start or xs.stop <= xs.start:
        return
    py = slice(ys.start - y0, ys.stop - y0)
    px = slice(xs.start - x0, xs.stop - x0)
    m = cov[py, px]
    rl = np.clip(rel[py, px], 0, 1)
    al = along[py, px].clip(0, 1)
    # which half of the leaf: one side of the midrib catches a little more light
    yy, xx = np.mgrid[0:S, 0:S].astype(np.float64)
    side = np.sign(-(xx - S / 2) * math.sin(ang) + (yy - S / 2) * math.cos(ang))[py, px]
    mott = ndimage.zoom(fbm(32, 2.0, int(r.integers(1e6))), S / 32.0, order=1)[:S, :S][py, px]
    shade = (0.82 + 0.3 * al) * (1 + 0.07 * side) * (0.88 + 0.24 * mott) * (1 - 0.15 * rl ** 2)
    lc = np.broadcast_to(c, m.shape + (3,)) * shade[..., None]
    lc = mixc(lc, c * 1.5 + 0.012, vein[py, px] * 0.45 * (al > 0.02))
    stalk = (along[py, px] <= 0.02)
    lc[stalk] = c * 0.8
    ca[ys, xs] = mixc(ca[ys, xs], lc, m)
    cm[ys, xs] = np.maximum(cm[ys, xs], m)
    chh[ys, xs] = np.maximum(chh[ys, xs] * (1 - m), (0.5 + lh[py, px] * 0.5) * m)


# --- materials for the things people made: neutral detail maps, tinted in the game ------------------
# These come out near grey (about 0.5 linear on average) so one map serves many colours: the game
# multiplies them by the colour each prop already had.


def neutral(alb, target=0.5):
    lum = alb.mean(axis=-1, keepdims=True)
    return np.clip(alb / max(float(lum.mean()), 1e-4) * target, 0, 1)


def make_wood_planks(n=1024):
    """Weathered boards across the tile: grain, knots, end joints, gaps, nail heads, grey sun-bleach."""
    r = np.random.default_rng(201)
    boards = 8
    bh = n // boards
    yy, xx = np.mgrid[0:n, 0:n].astype(np.float64)
    board = (yy // bh).astype(int)
    vb = (yy % bh) / bh
    # each board shifted so the grain does not line up, and cut once somewhere along its length
    shift = r.integers(0, n, boards)[board]
    cut = r.integers(0, n, boards)[board]
    xs = (xx + shift) % n
    grain = fbm(n, 3.2, 202, sx=10.0)
    grain = np.take_along_axis(grain, xs.astype(int), axis=1)
    rings = np.sin((grain * 26.0 + vb * 1.5) * np.pi) * 0.5 + 0.5
    rings = rings ** 1.6
    fine = fbm(n, 1.3, 203, sx=25.0, lo=4)
    fine = np.take_along_axis(fine, xs.astype(int), axis=1)
    tone = (r.uniform(0.75, 1.2, boards))[board]
    v = (0.5 + 0.32 * (1 - rings) + 0.18 * fine) * tone
    # knots: dark ellipses the grain flows round
    for _ in range(10):
        cx, cy = r.integers(0, n), r.integers(0, n)
        rad = r.uniform(6, 14)
        d = np.hypot(((xx - cx + n / 2) % n - n / 2) / 2.2, (yy - cy + n / 2) % n - n / 2)
        k = np.exp(-(d / rad) ** 2)
        v = v * (1 - 0.55 * k) + 0.15 * np.exp(-(d / (rad * 0.45)) ** 2)
    gap = (np.minimum(vb, 1 - vb) * bh < 2.2)
    joint = (np.abs(((xx - cut) + n / 2) % n - n / 2) < 1.5)
    edge = smooth(0, 6, np.minimum(vb, 1 - vb) * bh)
    v = v * (0.75 + 0.25 * edge)
    v[gap | joint] *= 0.18
    h = 0.5 + 0.25 * rings * 0.3 + 0.2 * fine - 0.6 * (gap | joint) + 0.1 * edge
    # nail heads near the ends of each board
    for b in range(boards):
        for nx in (cut[b * bh] + 18, cut[b * bh] - 18):
            for ny in (b * bh + bh * 0.3, b * bh + bh * 0.7):
                d = np.hypot(((xx - nx + n / 2) % n - n / 2), (yy - ny + n / 2) % n - n / 2)
                k = smooth(4.0, 2.5, d)
                v = v * (1 - k) + 0.22 * k
                h = h + k * 0.15
    weather = smooth(0.4, 0.8, fbm(n, 2.0, 204))
    alb = np.stack([v * 1.06, v * 0.98, v * 0.9], axis=-1)
    alb = mixc(alb, np.stack([v, v, v], axis=-1) * 1.05, weather * 0.5)
    rough = 0.72 + 0.2 * weather - 0.1 * rings * 0.3
    save("wood_planks", neutral(alb), rough, norm01(h), strength=6.0)


def make_wood_fine(n=512):
    """Planed timber for furniture and panelling: fine straight grain, a faint figure, no gaps."""
    grain = fbm(n, 3.2, 211, sx=10.0)
    fine = fbm(n, 1.3, 212, sx=25.0, lo=4)
    rings = (np.sin(grain * 30.0 * np.pi) * 0.5 + 0.5) ** 1.6
    v = 0.55 + 0.25 * (1 - rings) + 0.2 * fine
    alb = np.stack([v * 1.05, v * 0.98, v * 0.9], axis=-1)
    save("wood_fine", neutral(alb), 0.5 + 0.15 * fine, rings * 0.3 + fine * 0.7, strength=2.0)


def make_paint(n=512):
    """Old enamel paint on sheet metal: orange peel, fine scratches, small chips, specks of dirt."""
    peel = fbm(n, 1.0, 221, lo=40)
    r = np.random.default_rng(222)
    v = np.full((n, n), 0.82) + (fbm(n, 2.2, 223) - 0.5) * 0.08
    h = peel * 0.3
    rough = 0.35 + 0.15 * fbm(n, 2.0, 224)
    yy, xx = np.mgrid[0:n, 0:n].astype(np.float64)
    for _ in range(60):
        L = r.uniform(20, 90)
        a = r.uniform(0, np.pi)
        S = int(L + 6)
        py, px = np.mgrid[0:S, 0:S].astype(np.float64) - S / 2
        u = px * math.cos(a) + py * math.sin(a)
        w = -px * math.sin(a) + py * math.cos(a)
        m = np.clip(0.8 - np.abs(w), 0, 1) * (np.abs(u) < L / 2) * r.uniform(0.2, 0.5)
        x0, y0 = r.integers(0, n, 2)
        wrap_add(v, -m * 0.25, x0, y0, "add")
        wrap_add(h, -m * 0.2, x0, y0, "add")
        wrap_add(rough, m * 0.3, x0, y0, "add")
    chips = smooth(0.86, 0.89, fbm(n, 1.7, 225))
    v = v * (1 - 0.65 * chips)
    h = h - chips * 0.3
    rough = rough + chips * 0.35
    dirt = smooth(0.6, 0.9, fbm(n, 1.4, 226))
    v = v * (1 - 0.25 * dirt)
    alb = np.stack([v, v * 0.995, v * 0.98], axis=-1)
    save("paint", np.clip(alb, 0, 1), np.clip(rough, 0, 1), norm01(h), strength=2.5)


def make_metal(n=512):
    """Galvanised steel: zinc spangle, a dull sheen, grey-white bloom."""
    f1, f2, cid = worley(n, 180, 231, jitter=warp(n, 8, 232))
    tone = np.random.default_rng(233).uniform(0.75, 1.1, 180)[cid]
    v = 0.6 * tone + 0.1 * fbm(n, 2.0, 234)
    v = v * (0.92 + 0.08 * smooth(0, 3, f2 - f1))
    bloom = smooth(0.6, 0.85, fbm(n, 2.2, 235))
    v = v + bloom * 0.15
    alb = np.stack([v, v * 1.0, v * 1.02], axis=-1)
    rough = 0.35 + 0.25 * (1 - tone) + 0.3 * bloom
    save("metal", np.clip(alb, 0, 1), np.clip(rough, 0, 1), smooth(0, 3, f2 - f1) * 0.3 + tone * 0.2, strength=1.5)


def make_rust(n=512):
    """Rusty steel, in its own colours: orange-brown scale over dark iron, flaking."""
    a = fbm(n, 2.0, 241)
    b = fbm(n, 1.0, 242, lo=30)
    scale = smooth(0.35, 0.65, a)
    alb = mixc(col(0.05, 0.035, 0.03), col(0.3, 0.12, 0.04), scale)
    alb = mixc(alb, col(0.45, 0.2, 0.06), smooth(0.6, 0.8, b) * scale)
    h = a * 0.6 + b * 0.4
    save("rust", alb, 0.8 + 0.15 * b, h, strength=6.0)


def make_fabric(n=512):
    """Plain woven cloth: warp and weft over and under, with slubs and a little fuzz."""
    yy, xx = np.mgrid[0:n, 0:n].astype(np.float64)
    p = 8.0
    wx = np.sin(xx / p * np.pi) ** 2
    wy = np.sin(yy / p * np.pi) ** 2
    over = ((xx // p + yy // p) % 2).astype(bool)
    h = np.where(over, wx * 0.6 + wy * 0.2, wy * 0.6 + wx * 0.2)
    slub = fbm(n, 1.2, 251, sx=6.0) * 0.5 + fbm(n, 1.2, 252, sy=6.0) * 0.5
    v = 0.55 + 0.3 * h + 0.15 * slub
    alb = np.stack([v, v, v], axis=-1)
    save("fabric", neutral(alb, 0.55), 0.9 + 0.05 * slub, h, strength=3.0)


def make_terracotta(n=512):
    a = fbm(n, 2.2, 261)
    b = fbm(n, 0.8, 262, lo=40)
    alb = mixc(col(0.38, 0.13, 0.06), col(0.52, 0.22, 0.1), a)
    salt = smooth(0.65, 0.85, fbm(n, 1.8, 263))
    alb = mixc(alb, col(0.55, 0.5, 0.42), salt * 0.5)
    save("terracotta", alb, 0.85 + 0.1 * b, a * 0.5 + b * 0.5, strength=3.0)


def make_vinyl(n=512):
    """Caravan floor: worn 1970s vinyl, cream and moss squares set on the diagonal, scuffed."""
    yy, xx = np.mgrid[0:n, 0:n].astype(np.float64)
    u = (xx + yy) / n * 4
    v = (xx - yy) / n * 4
    chk = ((np.floor(u) + np.floor(v)) % 2).astype(bool)
    alb = np.where(chk[..., None], col(0.62, 0.56, 0.42), col(0.17, 0.22, 0.12))
    line = (np.minimum(u % 1, 1 - u % 1) < 0.006) | (np.minimum(v % 1, 1 - v % 1) < 0.006)
    alb[line] *= 0.5
    wear = fbm(n, 1.8, 271)
    scuff = smooth(0.55, 0.85, fbm(n, 1.0, 272, lo=20))
    alb = alb * (0.85 + 0.25 * wear[..., None]) * (1 - 0.25 * scuff[..., None])
    save("vinyl", alb, 0.4 + 0.3 * scuff, wear * 0.3 - line * 0.5, strength=2.0)


def make_rubber(n=256):
    a = fbm(n, 1.0, 281, lo=20)
    v = 0.5 + 0.2 * a
    alb = np.stack([v, v, v], axis=-1)
    save("rubber", alb, 0.85 + 0.1 * a, a, strength=1.5)


def cracks(n, count, seed, width=1.1, share=0.45):
    """Hairline cracks: cell edges bent out of true, only some of them really open."""
    f1, f2, _ = worley(n, count, seed, jitter=warp(n, n * 0.035, seed + 5, 2.2))
    gone = smooth(share, share + 0.10, fbm(n, 2.4, seed + 9))
    return np.clip(1 - (f2 - f1) / width, 0, 1) * (1 - gone)


def bend(a, amp, seed, beta=2.4):
    """The same picture with its straight lines gone wavy."""
    n = a.shape[0]
    yy, xx = np.mgrid[0:n, 0:n].astype(np.float64)
    j = warp(n, amp, seed, beta).reshape(n, n, 2)
    return ndimage.map_coordinates(a, [yy + j[..., 1], xx + j[..., 0]], order=1, mode="grid-wrap")


def make_vakolat(n=1024):
    """Limewashed mud plaster, 2 m wide: trowelled by hand, gone over with the lime brush every spring."""
    wave = fbm(n, 3.0, 301, hi=9)
    a = bend(fbm(n, 1.9, 302, lo=2, sx=0.7, sy=3.6), 95, 402)    # sweeps of the brush, two ways
    b = bend(fbm(n, 1.9, 303, lo=2, sx=3.6, sy=0.7), 95, 403)
    k = smooth(0.30, 0.70, fbm(n, 2.6, 304, hi=16))
    brush = a * (1 - k) + b * k
    grain = fbm(n, 0.7, 305, lo=60)
    pits = smooth(0.80, 0.90, fbm(n, 0.9, 306, lo=40, hi=190)) * smooth(0.45, 0.7, fbm(n, 2.2, 307))
    cr = np.maximum(cracks(n, 34, 308), 0.7 * cracks(n, 190, 318, 0.9, 0.30))
    h = 0.60 * wave + 0.20 * brush + 0.10 * grain - 0.22 * pits - 0.24 * cr
    # older coats show through a little yellower and greyer
    old = smooth(0.35, 0.75, fbm(n, 2.2, 309))
    damp = smooth(0.55, 0.9, fbm(n, 2.6, 310))
    alb = mixc(col(0.80, 0.79, 0.76), col(0.72, 0.68, 0.59), 0.55 * old)
    alb = mixc(alb, col(0.60, 0.59, 0.55), 0.30 * damp)
    alb = alb * (0.90 + 0.10 * brush + 0.06 * (grain - 0.5))[..., None]
    alb = alb * (1 - 0.45 * pits - 0.60 * cr)[..., None]
    print("vakolat linear mean", alb.mean((0, 1)))
    save("vakolat", alb, 0.93 - 0.05 * brush, h, strength=26.0, steepest=0.8)


def make_ko(n=1024):
    """The face of a hewn stone, 1 m wide: grey, the stone's own colour comes from the model."""
    lumps = fbm(n, 2.4, 321, lo=2, hi=60)
    grit = fbm(n, 1.0, 322, lo=30)
    beds = fbm(n, 1.8, 323, lo=2, sx=0.4, sy=3.2)               # the layers it was laid down in
    pits = smooth(0.70, 0.86, fbm(n, 1.1, 324, lo=18, hi=110))
    # strokes of the pick, in patches that lean one way or the other
    yy, xx = np.mgrid[0:n, 0:n].astype(np.float64)
    strokes = np.zeros((n, n))
    for i, (u, v) in enumerate(((11, 27), (-13, 25), (29, 8))):
        ph = 2 * np.pi * (u * xx + v * yy) / n + 5.0 * (fbm(n, 2.2, 330 + i) - 0.5) * 2
        m = smooth(0.52, 0.66, fbm(n, 2.4, 340 + i, hi=22)) * smooth(0.35, 0.6, fbm(n, 1.2, 350 + i, lo=9, hi=60))
        strokes = np.maximum(strokes, m * np.clip(np.sin(ph), 0, 1) ** 2)
    cr = cracks(n, 26, 326, 1.3, 0.55)
    h = 0.55 * lumps + 0.16 * beds + 0.12 * grit - 0.28 * pits - 0.13 * strokes - 0.25 * cr
    v = 0.50 + 0.22 * (lumps - 0.5) + 0.16 * (beds - 0.5) + 0.16 * (grit - 0.5) - 0.16 * pits - 0.07 * strokes - 0.22 * cr
    warm = fbm(n, 2.4, 327)[..., None]
    alb = v[..., None] * mixc(col(1.04, 1.0, 0.93), col(0.95, 1.0, 1.05), warm[..., 0])
    print("ko linear mean", alb.mean((0, 1)))
    save("ko", np.clip(alb, 0.02, 1), 0.90 - 0.08 * lumps, h, strength=34.0, steepest=1.0)


def make_cserep(n=1024):
    """Old roof clay, 1.2 m wide: sandy, streaked by the rain, with rosettes of lichen. Grey-white,
    the clay's red comes from the model; the lichen keeps its own colour by being paler than it."""
    r = np.random.default_rng(361)
    sand = fbm(n, 0.8, 362, lo=50)
    lumps = fbm(n, 2.0, 363, lo=3)
    streak = fbm(n, 1.9, 364, lo=2, sx=4.0, sy=0.5)
    v = 0.52 + 0.20 * (lumps - 0.5) + 0.14 * (sand - 0.5) - 0.20 * smooth(0.55, 0.85, streak)
    alb = np.repeat(v[..., None], 3, 2)
    h = 0.4 * lumps + 0.3 * sand
    yy, xx = np.mgrid[0:n, 0:n].astype(np.float64)
    wob = fbm(n, 1.6, 366, lo=6)
    rag = fbm(n, 1.0, 367, lo=30)
    lich = np.zeros((n, n))
    tone = np.zeros((n, n))
    for i in range(150):
        cx, cy = r.uniform(0, n, 2)
        rad = 5 + 34 * r.random() ** 3.2
        dx = (xx - cx + n / 2) % n - n / 2
        dy = (yy - cy + n / 2) % n - n / 2
        q = np.hypot(dx, dy) / rad + (wob - 0.5) * 0.9 + (rag - 0.5) * 0.7
        k = smooth(1.0, 0.82, q) * (0.55 + 0.45 * smooth(0.25, 0.9, q))
        new = k > lich
        lich[new] = k[new]
        tone[new] = r.random()
    lich *= smooth(0.42, 0.62, fbm(n, 2.4, 368))
    pale = mixc(col(0.95, 1.12, 0.98), col(1.10, 0.98, 0.42), smooth(0.62, 0.7, tone))
    alb = mixc(alb, pale * (0.62 + 0.25 * rag)[..., None], 0.85 * lich)
    h = h + 0.35 * lich * (0.6 + 0.4 * rag)
    print("cserep linear mean", alb.mean((0, 1)))
    save("cserep", np.clip(alb, 0.02, 1), 0.90 + 0.06 * lich - 0.05 * lumps, h, strength=16.0, steepest=0.8)


def make_szalma(n=1024):
    """Hay and thatch, 0.8 m wide: thousands of stalks lying over each other, most of them downhill (v)."""
    from PIL import Image as Im, ImageDraw
    r = np.random.default_rng(371)
    big = 2 * n
    H = Im.new("F", (big, big), 0.0)
    T = Im.new("F", (big, big), 0.5)
    dh, dt = ImageDraw.Draw(H), ImageDraw.Draw(T)
    m = 15000
    for i in range(m):
        lay = i / m
        x, y = r.uniform(0, big, 2)
        L = r.uniform(130, 520)
        a = r.normal(0, 0.20) + (r.uniform(-1.2, 1.2) if r.random() < 0.16 else 0)
        b = r.normal(0, 0.12)
        w = int(r.integers(5, 13))
        t = r.random()
        pts = []
        for k in range(6):
            q = k / 5
            pts.append((x + math.sin(a + b * q) * L * q, y + math.cos(a + b * q) * L * q))
        for ox in (0, -big, big):
            for oy in (0, -big):
                if max(p[0] for p in pts) + ox < -20 or min(p[0] for p in pts) + ox > big + 20 or max(p[1] for p in pts) + oy < -20:
                    continue
                Q = [(p[0] + ox, p[1] + oy) for p in pts]
                dh.line(Q, fill=lay * 0.75, width=w)
                dt.line(Q, fill=t, width=w)
                if w > 6:                  # the round back of the stalk
                    dh.line([(p[0] - 1, p[1]) for p in Q], fill=lay * 0.75 + 0.10, width=w // 2)
    h = np.asarray(H.resize((n, n), Im.BOX), np.float64)
    t = np.asarray(T.resize((n, n), Im.BOX), np.float64)
    low = ndimage.gaussian_filter(h, 7, mode="wrap")
    deep = np.clip((low - h) * 3.2, 0, 1)
    v = (0.42 + 0.22 * (t - 0.5) * 2 * 0.8 + 0.20 * h) * (1 - 0.75 * deep)
    warm = (t * 7.3) % 1.0
    alb = v[..., None] * mixc(col(1.06, 1.0, 0.86), col(0.96, 1.02, 0.90), warm)
    alb = alb * (0.92 + 0.16 * fbm(n, 2.4, 372))[..., None]
    print("szalma linear mean", alb.mean((0, 1)))
    save("szalma", np.clip(alb, 0.01, 1), 0.92 - 0.10 * h, h, strength=20.0, steepest=1.1)


def make_zsindely(n=1024):
    """Asphalt shingles, 0.6 m wide: crushed stone pressed into tar, thinner where the rain has washed it off.
    Grey, the roof's colour comes from the model."""
    r = np.random.default_rng(371)
    big, _ = clods(n, 26000, 372, 2.2, 5.2)
    grit = fbm(n, 0.35, 373, lo=60)
    tone = ndimage.zoom(r.random((n // 4, n // 4)), 4, order=0)
    tone = 0.6 * tone + 0.4 * ndimage.zoom(r.random((n // 8, n // 8)), 8, order=0)
    bare = smooth(0.60, 0.84, fbm(n, 1.6, 374, lo=5, hi=120))
    cloud = fbm(n, 2.2, 375, lo=2)
    v = 0.46 + 0.17 * (big - 0.5) + 0.22 * (tone - 0.5) + 0.10 * (grit - 0.5) + 0.12 * (cloud - 0.5) - 0.17 * bare
    alb = v[..., None] * mixc(col(1.03, 1.0, 0.95), col(0.97, 1.0, 1.04), tone)
    h = 0.55 * big + 0.25 * grit - 0.22 * bare
    print("zsindely linear mean", alb.mean((0, 1)))
    save("zsindely", np.clip(alb, 0.02, 1), 0.93 - 0.05 * bare, h, strength=7.0, steepest=0.9)


JOBS = {
    "zsindely": make_zsindely,
    "szalma": make_szalma,
    "vakolat": make_vakolat, "ko": make_ko, "cserep": make_cserep,
    "litter": make_litter, "mud": make_mud, "grass": make_grass, "road": make_road, "moss": make_moss,
    "bark_furrowed": make_bark_furrowed, "bark_smooth": make_bark_smooth, "bark_fissured": make_bark_fissured,
    "leaves": make_leaves,
    "wood_planks": make_wood_planks, "wood_fine": make_wood_fine, "paint": make_paint, "metal": make_metal,
    "rust": make_rust, "fabric": make_fabric, "terracotta": make_terracotta, "vinyl": make_vinyl, "rubber": make_rubber,
}

if __name__ == "__main__":
    for name, fn in JOBS.items():
        if not ONLY or name in ONLY:
            fn()
