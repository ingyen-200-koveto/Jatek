#!/usr/bin/env python3
"""Paints the big fibreglass snail that rides on the buyer's van.

  python3 tools/oriascsiga_kep.py      writes assets/textures/oriascsiga_col.png and oriascsiga_nrm.png

Colour: the paint; its alpha: how much of the lamp inside comes through. Everything is worked out on
the snail's own surface (tools/blender/oriascsiga_alak.py): ridges and bands of the shell, the cells
of the skin, tweed, knitting, and what thirty years on a roof have done to them.
"""
import math
import os
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFont
from scipy import ndimage as nd
from scipy.spatial import cKDTree

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "blender"))
import oriascsiga_alak as oa
from oriascsiga_alak import AREAS, SHEET, TAU, sstep

TEX = os.path.join(HERE, "..", "assets", "textures")
FONTS = os.path.join(HERE, "..", "assets", "fonts")
rng = np.random.default_rng(1987)

COL = np.zeros((SHEET[1], SHEET[0], 3), np.float32) + 0.5
THRU = np.zeros((SHEET[1], SHEET[0]), np.float32)
NRM = np.zeros((SHEET[1], SHEET[0], 3), np.float32) + np.array([0, 0, 1], np.float32)


def S(r, g, b):
    """sRGB 0..1 to linear."""
    c = np.array([r, g, b], float)
    return np.where(c <= 0.04045, c / 12.92, ((c + 0.055) / 1.055) ** 2.4)


def mix(a, b, t):
    t = np.asarray(t)[..., None] if np.ndim(t) >= 2 else t
    return a + (b - a) * t


def noise(shape, sigma, seed):
    """Smooth noise, about -2..2. sigma one number or one for each axis, in pixels."""
    r = np.random.default_rng(seed)
    sg = np.array([sigma, sigma] if np.isscalar(sigma) else sigma, float)
    k = np.maximum(1, np.floor(sg / 2.5)).astype(int)
    small = [max(8, int(math.ceil(s / q)) + 6) for s, q in zip(shape, k)]
    n = nd.gaussian_filter(r.standard_normal(small).astype(np.float32), sg / k)
    n = nd.zoom(n, [(s + 4 * q) / (m - 1) for s, q, m in zip(shape, k, small)], order=1) if (k > 1).any() else n
    n = n[: shape[0], : shape[1]]
    return (n - n.mean()) / (n.std() + 1e-9)


def fract(x):
    return x - np.floor(x)


def hashn(i, k=1.0):
    return fract(np.sin(np.asarray(i, float) * 127.1 * k + 11.3) * 43758.5453)


def noise1(x, k=1.0):
    i = np.floor(x)
    f = x - i
    f = f * f * (3 - 2 * f)
    return hashn(i, k) * (1 - f) + hashn(i + 1, k) * f


def put(name, col, thru, h, mx, my):
    """Lays a painted piece into its place. h: relief in metres, mx, my: pixels a metre each way."""
    x, y, w, hh = AREAS[name]
    COL[y:y + hh, x:x + w] = np.clip(col, 0, 1)
    THRU[y:y + hh, x:x + w] = np.clip(thru, 0, 1)
    gy, gx = np.gradient(h)
    n = np.stack([-gx * mx, gy * my, np.ones_like(h)], -1)
    NRM[y:y + hh, x:x + w] = n / np.linalg.norm(n, axis=-1, keepdims=True)


def axes(name):
    """u to the right and v upwards, 0..1, of every pixel of an area."""
    _, _, w, h = AREAS[name]
    e = 1.5
    return np.meshgrid(np.clip((np.arange(w) + 0.5 - e) / (w - 2 * e), 0, 1), np.clip(1 - (np.arange(h) + 0.5 - e) / (h - 2 * e), 0, 1))


def cells(P, size, jitter, seed):
    """Distance to the nearest wall between the cells of a jittered grid (0 on it), and a number of the
    cell's own. P (..., 2) in cells."""
    lo, hi = np.floor(P.reshape(-1, 2).min(0)) - 2, np.ceil(P.reshape(-1, 2).max(0)) + 3
    X, Y = np.meshgrid(np.arange(lo[0], hi[0]), np.arange(lo[1], hi[1]), indexing="ij")
    r = np.random.default_rng(seed)
    pts = np.stack([X + 0.5 * (np.abs(Y) % 2), Y], -1).reshape(-1, 2) + (r.random((X.size, 2)) - 0.5) * jitter
    d, i = cKDTree(pts).query(P.reshape(-1, 2).astype(np.float32), k=2, workers=4)
    return (d[:, 1] - d[:, 0]).reshape(P.shape[:-1]), hashn(i[:, 0]).reshape(P.shape[:-1])


def chips(shape, seed, much, big=26, fine=3.0):
    """Where the paint has come off: 1 bare, with crisp ragged edges."""
    n = 0.70 * noise(shape, big, seed) + 0.52 * noise(shape, fine, seed + 1) + 0.25 * noise(shape, 1.2, seed + 2)
    return sstep(0.0, 0.10, n - much)


PRIMER, GLASS_ = S(0.80, 0.78, 0.71), S(0.55, 0.52, 0.42)            # what is under the paint: primer, then the mat itself
MOSS, DUST, RUST = S(0.36, 0.42, 0.16), S(0.44, 0.36, 0.25), S(0.46, 0.22, 0.09)


# ------------------------------------------------------------------ the shell

def shell():
    u_, v = axes("shell")
    _, _, W, H = AREAS["shell"]
    u = oa.coil(u_)
    a = v * TAU
    th = u * oa.TURNS                             # turns from the tip
    r = oa.EXPAND ** th * oa.SC * oa.D            # how far out, metres
    mx, my = W / oa.COIL_LENGTH, H / (TAU * oa.TUBE * r * 1.05)
    # where each spot is in the air: for the sun, the rain and the moss
    k = 5
    P = oa.shell_point(u[::k, ::k], a[::k, ::k])
    gu, gv = np.gradient(P, axis=1), np.gradient(P, axis=0)
    N = np.cross(gu, gv)
    N /= np.linalg.norm(N, axis=-1, keepdims=True) + 1e-12
    mid = oa.shell_point(u[::k, ::k][:1], np.array([[0.0]])) * 0
    cen = (oa.shell_point(u[::k, ::k], 0.0) + oa.shell_point(u[::k, ::k], math.pi)) / 2
    sg = np.sign(np.sum(N * (P - cen), -1, keepdims=True))
    big = lambda q: nd.zoom(q, (H / q.shape[0], W / q.shape[1]), order=1)[:H, :W]
    up, height = big((N * sg)[..., 1]), big(P[..., 1])
    side = big(P[..., 2])
    vv = fract(v + 0.25)                           # 0 the base, a quarter the outside, a half the seam
    # --- relief: the lines it grew by, each its own; strong ones where it stopped for a winter
    m = u_ * oa.COIL_LENGTH                        # metres along the coil
    wob = 0.004 * noise((H, W), (60, 14), 5) + 0.003 * noise((H, W), (22, 8), 6)
    mm = m + wob + 0.010 * np.sin(vv * TAU * 1.0 + 0.6)
    q = mm / 0.0135 + 2.0 * noise1(mm * 9.0)
    i = np.floor(q)
    f = q - i
    ridge = (np.sin(np.clip(f, 0, 1) * math.pi) ** 1.6) * (0.35 + 0.65 * hashn(i)) * (0.55 + 0.45 * noise1(mm * 21 + 3))
    q2 = mm / 0.049 + 0.8 * noise1(mm * 5.0, 1.7)
    i2 = np.floor(q2)
    swell = np.sin((q2 - i2) * math.pi) ** 1.2 * (0.3 + 0.7 * hashn(i2, 1.9))
    fine = np.sin(mm / 0.0046 * TAU + 3 * noise1(mm * 40)) * 0.5 + 0.5
    grown = sstep(0.05, 0.30, u_)
    h = (0.0030 * ridge * (0.45 + 0.55 * grown) + 0.0052 * swell * grown + 0.0006 * fine * grown)
    stops = np.zeros_like(h)
    for t in (2.35, 3.02, 3.55, 3.98, 4.36):
        s_ = oa.along(t / oa.TURNS) * oa.COIL_LENGTH
        d = mm - s_ - 0.006 * noise((H, W), (24, 9), int(t * 100))
        stops = np.maximum(stops, np.exp(-(d / 0.0065) ** 2))
        h += 0.0050 * sstep(-0.004, 0.006, d) * np.exp(-np.maximum(d, 0) / 0.060)
    h -= 0.0038 * stops
    # --- paint: honey over everything, paler below, redder up at the seam
    honey, amber, cream, dark = S(0.93, 0.68, 0.30), S(0.80, 0.44, 0.14), S(0.98, 0.88, 0.64), S(0.27, 0.130, 0.070)
    c = np.zeros((H, W, 3)) + honey
    c = mix(c, cream, 0.75 * sstep(0.12, 0.0, vv) + 0.75 * sstep(0.72, 0.98, vv))
    c = mix(c, amber, 0.55 * sstep(0.36, 0.52, vv) * sstep(0.62, 0.50, vv) + 0.35 * sstep(0.3, 1.0, noise1(mm * 7.7, 2.3)))
    c = mix(c, cream, 0.35 * sstep(0.55, 1.0, noise1(mm * 11.0 + 5, 3.1)))
    # five bands put on by hand: an even edge on one side, bristle marks on the other
    bristle = noise((H, W), (1.1, 26), 11)
    band = np.zeros((H, W))
    for j, (at, w) in enumerate(((0.105, 0.026), (0.188, 0.036), (0.292, 0.047), (0.372, 0.017), (0.432, 0.026))):
        wv = 0.0035 * np.sin(mm * 21 + j * 2) + 0.0030 * noise1(mm * 13 + j * 9, 1.3)
        d = np.abs(vv - at - wv) - w * (0.86 + 0.28 * noise1(mm * 4.1 + j * 5, 2.1))
        e = 0.0040 + 0.0025 * np.clip(bristle, -1, 2)
        band = np.maximum(band, sstep(np.maximum(e, 0.0012), -0.0012, d) * (0.86 + 0.14 * noise1(mm * 3 + j, 1.1)))
    thin = np.clip(0.5 + 0.30 * bristle + 0.25 * noise((H, W), (7, 40), 12), 0, 1)       # where the brush ran dry
    c = mix(c, mix(np.zeros((H, W, 3)) + dark, S(0.46, 0.23, 0.11), 0.75 * sstep(0.62, 1.0, thin)), band * (1 - 0.22 * sstep(0.7, 1.0, thin)))
    c = mix(c, dark * 0.9, 0.55 * stops)
    # crests rubbed light, troughs glazed dark
    c = c * (0.80 + 0.30 * ridge[..., None] + 0.10 * swell[..., None])
    c = c * (1 + 0.045 * bristle[..., None]) * (1 + 0.05 * noise((H, W), 60, 13)[..., None])
    glaze = sstep(0.30, 0.02, np.minimum(f, 1 - f)) * (0.4 + 0.6 * hashn(i, 2.7)) * grown
    c = mix(c, S(0.36, 0.17, 0.07), 0.38 * glaze)
    # the tip is dark and worn, the lip thick and white
    c = mix(c, S(0.40, 0.20, 0.10), 0.6 * sstep(0.055, 0.0, u_))
    # --- the years: bleached on top, chips to the primer and the glass mat, a mended crack, moss
    c = mix(c, c.mean(-1, keepdims=True) * np.array([1.08, 1.02, 0.86]) + 0.10, 0.30 * sstep(0.35, 0.95, up))
    off = chips((H, W), 21, 1.62 - 0.35 * sstep(0.4, 1.0, ridge) * grown) * sstep(0.02, 0.10, u_)
    deep = chips((H, W), 21, 1.90, 26, 3.0) * off
    halo = nd.gaussian_filter(off, 2.2)
    c = mix(c, c * 0.62, np.clip(halo * 1.4 - off, 0, 1))
    c = mix(c, PRIMER * (0.92 + 0.10 * noise((H, W), 2.0, 22)[..., None]), off)
    c = mix(c, GLASS_ * (0.85 + 0.18 * noise((H, W), 1.3, 23)[..., None]), deep)
    h -= 0.0011 * off + 0.0009 * deep
    # hair cracks in old gloss paint
    PX = np.stack([m / 0.030 + 0.12 * noise((H, W), 9, 31), v * TAU * oa.TUBE * r / 0.022 + 0.12 * noise((H, W), 9, 32)], -1)
    wall, _ = cells(PX, 1.0, 0.95, 33)
    where = sstep(0.2, 1.1, noise((H, W), 70, 34))
    line = sstep(0.055, 0.015, wall) * where * grown * (1 - off)
    c = mix(c, c * 0.50, 0.75 * line)
    h -= 0.0005 * line
    # somebody once drove him under a low branch: a crack, mended with a patch that never quite matched
    sm = oa.along(0.905) * oa.COIL_LENGTH
    crack = np.abs(vv - 0.335 - 0.020 * np.sin(m * 38) - 0.012 * np.sin(m * 91) - (m - sm) * 0.22)
    span = sstep(0.115, 0.085, np.abs(m - sm))
    patch = sstep(0.004, -0.004, np.hypot((m - sm) / 1.55, (vv - 0.335) * TAU * oa.TUBE * r) - 0.074 - 0.005 * noise((H, W), 14, 41))
    c = mix(c, honey * np.array([1.02, 0.98, 0.80]) * (0.95 + 0.07 * bristle[..., None]), 0.86 * patch * (1 - 0.65 * band))
    h += 0.0016 * patch
    ln = sstep(0.0035, 0.0010, crack) * span
    c = mix(c, S(0.22, 0.12, 0.07), 0.9 * ln)
    h -= 0.0022 * ln
    # dirt gathers in the seam between the whorls, moss below and on the shady side
    seam = np.exp(-((vv - 0.52) / 0.055) ** 2)
    c = mix(c, DUST * 0.75, 0.60 * seam * (0.6 + 0.4 * noise1(mm * 17, 1.4)) * grown)
    green = sstep(0.25, 1.3, noise((H, W), 22, 51) + 0.7 * noise((H, W), 4, 52) + 1.3 * seam - 1.1 * up - 1.15)
    c = mix(c, MOSS * (0.7 + 0.35 * noise((H, W), 1.6, 53)[..., None]), 0.62 * green * grown)
    c = mix(c, DUST, 0.34 * sstep(-0.1, -0.9, up) * (0.7 + 0.3 * noise((H, W), 14, 54)))
    # the lip
    lip = sstep(0.9925, 0.9975, u_)
    c = mix(c, S(0.96, 0.90, 0.78) * (0.93 + 0.05 * noise((H, W), 9, 61)[..., None]), lip * (1 - off))
    lum = c @ np.array([0.30, 0.55, 0.15])
    thru = (0.10 + 0.90 * sstep(0.03, 0.50, lum)) * (1 - 0.35 * ridge * grown) * (0.86 + 0.14 * noise((H, W), 50, 62))
    # the wooden ribs inside throw their shadows on the wall
    rib = np.zeros((H, W))
    for t in (3.62, 3.87, 4.12, 4.37):
        rib = np.maximum(rib, np.exp(-((th - t) / 0.020) ** 2))
    thru *= 1 - 0.45 * rib
    thru *= 1 - 0.8 * patch * 0.45
    put("shell", c, thru * (1 - 0.7 * deep), h, mx, my)


# ------------------------------------------------------------------ the skin

def skin():
    s, v = axes("skin")
    _, _, W, H = AREAS["skin"]
    a = v * TAU
    g = oa.girth(s)
    mx, my = W / oa.BODY_LENGTH, H / g
    m = s * oa.BODY_LENGTH
    back = np.abs(fract(v - 0.25 + 0.5) - 0.5)     # 0 along the back .. a half along the sole
    round_ = back * g                              # metres down from the back
    k = 4
    P = oa.body_point(s[::k, ::k], a[::k, ::k])
    big = lambda q: nd.zoom(q, (H / q.shape[0], W / q.shape[1]), order=1)[:H, :W]
    y, x = big(P[..., 1]), big(P[..., 0])
    foot = 1 - sstep(0.60, 0.74, s)
    head = sstep(0.80, 0.90, s)
    # --- long cells in rows that run back and down from the spine; smaller on the head, two rows of
    # big ones along the back of the neck
    size = 1.0 - 0.38 * head + 0.16 * foot
    wv = 0.004 * noise((H, W), 26, 3)
    A = (m * -1 + 0.62 * round_ + wv) / (0.044 * size)
    B = (round_ * np.sign(v - 0.25 + 1e-6) * np.where(v > 0.75, -1, 1) + wv) / (0.0262 * size)
    A, B = A, np.where((v > 0.25) & (v < 0.75), round_, -round_) / (0.0212 * size)
    wall, own = cells(np.stack([B, A], -1), 1.0, 0.72, 4)
    tub = sstep(0.0, 0.42, wall)
    A2, B2 = A * 3.1, B * 2.9
    w2, _ = cells(np.stack([B2, A2], -1), 1.0, 0.9, 5)
    small = sstep(0.0, 0.5, w2)
    sole = sstep(0.36, 0.43, back) * foot
    fringe = sstep(0.295, 0.335, back) * (1 - sole) * foot
    crease = 0.5 + 0.5 * np.sin(m / 0.0165 * TAU + 2.2 * noise((H, W), (30, 16), 6))
    soft = np.clip(sole + fringe, 0, 1)
    h = (0.0072 * tub * (0.65 + 0.35 * own) + 0.0012 * small + 0.0004 * noise((H, W), 2.0, 7)) * (1 - 0.92 * soft)
    h += 0.0042 * crease * fringe
    # folds where the neck bends up
    bend = np.exp(-((s - 0.665) / 0.055) ** 2) * sstep(0.12, 0.34, back)
    fold = np.sin(m / 0.030 * TAU + 1.6 * noise((H, W), (40, 12), 8))
    h += 0.0040 * bend * fold
    # --- paint: dark brown rubbed into the grooves, ochre, then the tops brushed over with cream
    groove, base, top = S(0.42, 0.275, 0.165), S(0.74, 0.55, 0.35), S(0.96, 0.83, 0.60)
    dry = noise((H, W), (1.2, 9), 9)
    c = mix(np.zeros((H, W, 3)) + groove, base * (0.80 + 0.34 * own[..., None]), sstep(0.04, 0.40, tub))
    c = mix(c, top, 0.72 * sstep(0.62, 1.0, tub + 0.10 * dry) * (0.55 + 0.45 * own))
    c = c * (0.90 + 0.12 * small[..., None])
    c = mix(c, S(0.60, 0.42, 0.30), 0.30 * sstep(0.030, 0.0, round_) * (1 - head))          # a darker line down the back
    c = mix(c, top * (0.80 + 0.22 * crease[..., None]), 0.85 * fringe)
    c = mix(c, S(0.62, 0.50, 0.36), sole)
    c = mix(c, S(0.86, 0.46, 0.34), 0.30 * np.exp(-((s - 0.930) / 0.022) ** 2 - ((back - 0.215) / 0.045) ** 2))      # rosy cheeks
    c = c * (1 + 0.05 * noise((H, W), 45, 10)[..., None])
    # --- the years
    off = chips((H, W), 121, 1.78 - 0.30 * sstep(0.6, 1.0, tub), 22)
    halo = nd.gaussian_filter(off, 2.0)
    c = mix(c, c * 0.62, np.clip(halo * 1.4 - off, 0, 1))
    c = mix(c, PRIMER * (0.90 + 0.10 * noise((H, W), 2.0, 122)[..., None]), off)
    h -= 0.0010 * off
    low = sstep(0.085, 0.0, y + 0.012 * noise((H, W), 9, 123)) * foot
    c = mix(c, DUST * 0.8, 0.55 * low)
    c = mix(c, MOSS * 0.8, 0.55 * sstep(0.5, 1.5, noise((H, W), 16, 124) + 0.6 * noise((H, W), 3.5, 125)) * sstep(0.16, 0.02, y) * foot)
    # rust has run from the bolts that hold him down
    for bx, bv in ((-0.55, 0.055), (0.02, 0.045), (-0.55, 0.445), (0.02, 0.455)):
        d = np.exp(-((x - bx) / 0.012) ** 2) * sstep(0.10, 0.0, np.abs(v - bv) - 0.0) * (y < 0.09)
        c = mix(c, RUST, 0.75 * d * (0.6 + 0.4 * dry * 0.5))
    lum = c @ np.array([0.30, 0.55, 0.15])
    thru = (0.20 + 0.80 * sstep(0.05, 0.62, lum)) * (0.36 + 0.22 * sstep(0.55, 0.85, s)) * (1 - 0.7 * low)
    put("skin", c, thru, h, mx, my)
    # a patch of smooth flesh for the collar in the shell's mouth, the lids and the feelers
    u, v = axes("flesh")
    _, _, W, H = AREAS["flesh"]
    wr = np.sin(u * 46 * TAU / 6 + 1.8 * noise((H, W), (26, 7), 14))
    w3, own3 = cells(np.stack([u * 40, v * 24], -1), 1.0, 0.75, 15)
    b = sstep(0, 0.5, w3)
    c = mix(np.zeros((H, W, 3)) + S(0.58, 0.40, 0.25), S(0.90, 0.73, 0.50), 0.34 + 0.46 * b + 0.10 * (0.5 + 0.5 * wr) + 0.14 * (own3 - 0.5))
    c = c * (1 + 0.05 * noise((H, W), 14, 16)[..., None])
    put("flesh", c, 0.40 + 0.20 * b, 0.0011 * b + 0.0008 * wr, W / 0.30, H / 0.20)


# ------------------------------------------------------------------ his eyes

def eye():
    """Looking straight at you: round the middle of the picture a quarter turn of the ball reaches the edge."""
    _, _, W, H = AREAS["eye"]
    yy, xx = np.mgrid[0:H, 0:W]
    x, y = (xx - W / 2 + 0.5) / (W / 2 - 3), -(yy - H / 2 + 0.5) / (H / 2 - 3)
    r, a = np.hypot(x, y), np.arctan2(y, x)
    ang = r * math.pi / 2
    white = S(0.97, 0.94, 0.84)
    c = np.zeros((H, W, 3)) + white * (0.96 + 0.05 * noise((H, W), 30, 1)[..., None])
    c = mix(c, S(0.93, 0.80, 0.58), 0.45 * sstep(0.7, 1.5, ang))
    # a few veins from the rim, forking
    im = Image.new("L", (W, H), 0)
    d = ImageDraw.Draw(im)
    r_ = np.random.default_rng(5)
    for i in range(15):
        b = r_.uniform(0, TAU)
        q, w = 0.97, 2.2
        p = (W / 2 + math.cos(b) * q * W / 2, H / 2 - math.sin(b) * q * H / 2)
        for st in range(int(r_.integers(5, 10))):
            b += r_.uniform(-0.12, 0.12)
            q -= r_.uniform(0.020, 0.050)
            n = (W / 2 + math.cos(b) * q * W / 2, H / 2 - math.sin(b) * q * H / 2)
            d.line((*p, *n), fill=int(190 - st * 14), width=max(1, int(w)))
            if r_.random() < 0.35:
                e = b + r_.choice([-1, 1]) * 0.10
                d.line((*n, W / 2 + math.cos(e) * (q - 0.05) * W / 2, H / 2 - math.sin(e) * (q - 0.05) * H / 2), fill=110, width=1)
            p, w = n, w * 0.8
    vein = nd.gaussian_filter(np.asarray(im, float) / 255, 0.8)
    c = mix(c, S(0.80, 0.30, 0.20), 0.42 * vein)
    iris = 0.50
    fib = noise1((a / TAU + 0.5) * 150) * 0.6 + noise1((a / TAU + 0.5) * 61, 1.7) * 0.4
    t = ang / iris
    ic = mix(np.zeros((H, W, 3)) + S(0.98, 0.70, 0.22), S(0.62, 0.30, 0.08), np.clip(0.25 + 0.75 * sstep(0.45, 1.0, t) + 0.55 * (fib - 0.5), 0, 1))
    ic = mix(ic, S(0.42, 0.20, 0.06), 0.7 * sstep(0.62, 0.50, t))
    c = mix(c, ic, sstep(iris + 0.012, iris - 0.012, ang))
    c = mix(c, S(0.16, 0.07, 0.03), 0.92 * np.exp(-((ang - iris) / 0.030) ** 2))
    pup = sstep(0.262, 0.240, ang + 0.006 * np.sin(a * 3))
    c = mix(c, S(0.030, 0.022, 0.020), pup)
    # the painter's own gleam: a fat comma and a dot
    g = sstep(0.115, 0.098, np.hypot((x + 0.145) * 1.0, (y - 0.165) * 1.25) * math.pi / 2 * 1.0 + 0.02 * np.sin(a * 2))
    g = np.maximum(g, sstep(0.040, 0.030, np.hypot(x - 0.115, y + 0.130) * math.pi / 2) * 0.8)
    c = mix(c, S(1.0, 0.99, 0.94), g)
    crack = chips((H, W), 71, 1.95, 16)
    c = mix(c, PRIMER, crack * (1 - pup) * 0.8)
    thru = 0.95 - 0.93 * np.maximum(pup, 0.65 * np.exp(-((ang - iris) / 0.035) ** 2)) - 0.25 * sstep(iris, iris - 0.05, ang)
    thru = np.maximum(thru, g * 0.95)
    put("eye", c, thru, 0.0009 * pup + 0.0006 * sstep(iris + 0.02, iris - 0.02, ang) - 0.0005 * crack, W / 0.27, H / 0.27)


# ------------------------------------------------------------------ cloth and hair

def tweed(X, Y, seed, shape):
    """Herringbone in two greens with a thin rusty check, metres in; colour and relief."""
    col_w, p = 0.021, 0.0072
    k = np.floor(X / col_w)
    d = np.where(k % 2 == 0, 1.0, -1.0)
    q = (Y + d * (X - k * col_w)) / p
    st = np.sin(q * TAU)
    yarn = np.sin(X / 0.0030 * TAU) * np.sin(Y / 0.0030 * TAU)
    a, b = S(0.235, 0.315, 0.175), S(0.44, 0.47, 0.29)
    c = mix(np.zeros((*shape, 3)) + a, b, sstep(-0.35, 0.45, st))
    c = c * (1 + 0.10 * yarn[..., None] + 0.09 * noise(shape, 1.0, seed)[..., None])
    for q_, w in ((X, 0.0030), (Y, 0.0030)):
        f = np.abs(fract(q_ / 0.084) - 0.5) * 0.084
        c = mix(c, S(0.66, 0.30, 0.12), 0.80 * sstep(w, w * 0.4, f) * (0.65 + 0.35 * (st > 0)))
        f = np.abs(fract(q_ / 0.084 + 0.5) - 0.5) * 0.084
        c = mix(c, S(0.60, 0.56, 0.38), 0.45 * sstep(w, w * 0.4, f))
    nep = np.random.default_rng(seed).random(shape) > 0.9985                       # flecks of coloured wool
    nep = nd.maximum_filter(nep.astype(float), 2)
    c = mix(c, S(0.80, 0.52, 0.22), 0.7 * nep)
    return c, 0.0009 * st + 0.0005 * yarn + 0.0005 * nep


def cap():
    """The crown opened out flat round its button, eight gores sewn together; then the peak."""
    _, _, W, H = AREAS["cap"]
    yy, xx = np.mgrid[0:H, 0:W]
    R = oa.CAP_REACH
    X, Y = (xx - W / 2 + 0.5) / (W / 2 - 3) * R, -(yy - H / 2 + 0.5) / (H / 2 - 3) * R
    r, a = np.hypot(X, Y), np.arctan2(Y, X)
    # the stripes of every gore run towards the button
    k = np.floor((a / TAU + 1.0) * 8 + 0.5) % 8
    b = a - k / 8 * TAU
    x, y = r * np.sin(b), r * np.cos(b)
    c, h = tweed(x + 0.013 * 0, y + 0.017 * k, 7, (H, W))
    away = np.abs(np.abs(fract((a / TAU + 1.0) * 8) - 0.5)) / 8 * TAU * r          # metres from the nearest seam
    away = np.abs(fract((a / TAU + 1.0) * 8 + 0.0) - 0.5) / 8 * TAU * r
    h -= 0.0050 * np.exp(-(away / 0.0030) ** 2)
    h += 0.0018 * np.exp(-((away - 0.0075) / 0.0040) ** 2)
    c = mix(c, c * 0.35, 0.85 * np.exp(-(away / 0.0024) ** 2))
    stitch = np.exp(-((away - 0.0090) / 0.0011) ** 2) * (fract(r / 0.0125) < 0.62)
    c = mix(c, S(0.74, 0.66, 0.44), 0.8 * stitch)
    h += 0.0008 * stitch
    # soft wrinkles towards the band, faded on top, grimy at the edge, a snagged thread, a patch
    wr = noise((H, W), 34, 3)
    h += 0.0045 * wr * sstep(0.12, 0.30, r)
    c = c * (1 + 0.07 * noise((H, W), 40, 4)[..., None]) * (1 + 0.16 * sstep(0.22, 0.05, r)[..., None])
    c = mix(c, c * 0.55, 0.6 * sstep(0.285, 0.340, r))
    px, py = X - 0.115, Y + 0.095
    q = np.maximum(np.abs(px * 0.95 + py * 0.30), np.abs(py * 0.95 - px * 0.30))
    pc, ph = tweed(px * 0.7 + py * 0.7, py * 0.7 - px * 0.7, 19, (H, W))
    pc = pc * np.array([1.55, 0.86, 0.55])
    pm = sstep(0.0345, 0.0330, q)
    c = mix(c, pc, pm)
    h = h * (1 - pm) + (ph + 0.0022) * pm
    big = np.exp(-((q - 0.0300) / 0.0013) ** 2) * (fract((np.arctan2(py, px) / TAU) * 26) < 0.5)
    c = mix(c, S(0.90, 0.84, 0.66), 0.9 * big)
    h += 0.0012 * big
    put("cap", c, np.zeros((H, W)), h, (W / 2) / R, (H / 2) / R)
    # the peak: a crescent, stitched along its edge
    u, v = axes("peak")
    _, _, W, H = AREAS["peak"]
    X, Y = u * 0.46, v * 0.19
    c, h = tweed(X, Y, 8, (H, W))
    for e in (0.060, 0.120):
        st = np.exp(-((v - 1 + e) / 0.008) ** 2) * (fract(u * 40) < 0.62)
        c = mix(c, S(0.74, 0.66, 0.44), 0.75 * st)
        h += 0.0007 * st - 0.0008 * np.exp(-((v - 1 + e) / 0.020) ** 2)
    c = mix(c, c * 0.5, 0.7 * sstep(0.95, 1.0, v))
    put("peak", c, np.zeros((H, W)), h, W / 0.46, H / 0.19)
    # leather for the rims of the holes, the strap
    u, v = axes("leather")
    _, _, W, H = AREAS["leather"]
    w, own = cells(np.stack([u * 60, v * 17], -1), 1.0, 0.95, 9)
    g = sstep(0, 0.4, w)
    c = S(0.36, 0.20, 0.11) * (0.72 + 0.34 * g[..., None]) * (1 + 0.12 * noise((H, W), 12, 10)[..., None])
    st = np.maximum(np.exp(-((v - 0.16) / 0.035) ** 2), np.exp(-((v - 0.84) / 0.035) ** 2)) * (fract(u * 34) < 0.6)
    c = mix(c, S(0.86, 0.76, 0.54), 0.9 * st)
    put("leather", c, np.zeros((H, W)), 0.0006 * g + 0.0010 * st, W / 0.40, H / 0.05)


def scarf():
    """Plain knitting, brick and cream: rows of little Vs along the length."""
    u, v = axes("scarf")
    _, _, W, H = AREAS["scarf"]
    LEN, WID = 1.60, 0.125
    X, Y = u * LEN, v * WID
    sw, sh = 0.0096, 0.0080
    k = np.floor(Y / sw)
    f = (Y / sw - k) - 0.5
    row = X / sh + 1.05 * np.abs(f) * 1.6
    i = np.floor(row)
    g = row - i
    loop = np.sin(np.clip(g, 0, 1) * math.pi) ** 0.7 * np.sqrt(np.clip(1 - (np.abs(np.abs(f) - 0.25) / 0.27) ** 2, 0, 1))
    stripe = np.floor(i * sh / 0.072)
    red, cre = S(0.66, 0.155, 0.095), S(0.93, 0.86, 0.70)
    c = np.where((stripe % 2 == 0)[..., None], red, cre) * (0.50 + 0.56 * loop[..., None]) * (0.92 + 0.12 * hashn(i * 7 + k * 13)[..., None])
    c = c * (1 + 0.07 * noise((H, W), 1.1, 3)[..., None])
    c = mix(c, DUST * 0.8, 0.25 * sstep(0.4, 1.6, noise((H, W), 22, 4)))
    put("scarf", c, np.zeros((H, W)), 0.0034 * loop, W / LEN, H / WID)


def hair():
    u, v = axes("hair")
    _, _, W, H = AREAS["hair"]
    lay = v * 58 + 1.1 * np.sin(u * 5 + v * 7) + 0.55 * noise((H, W), (6, 110), 2)
    i = np.floor(lay)
    f = lay - i
    own = hashn(i)
    ridge = np.sin(f * math.pi) ** 0.7                                            # each strand round, a thin dark gap between
    lock = 0.5 + 0.5 * np.sin(lay * TAU / 9.5 + 1.2 * noise((H, W), (8, 120), 3))
    c = mix(np.zeros((H, W, 3)) + S(0.55, 0.52, 0.48), S(0.92, 0.90, 0.85), np.clip(0.15 + 0.45 * own + 0.35 * lock, 0, 1))
    c = c * (0.55 + 0.45 * ridge[..., None]) * (1 + 0.05 * noise((H, W), (1.0, 14), 4)[..., None])
    c = mix(c, S(0.62, 0.46, 0.26), 0.45 * sstep(0.22, 0.0, u))                    # yellowed where his soup goes
    put("hair", c, np.zeros((H, W)), 0.0011 * ridge + 0.0026 * lock, W / 0.26, H / 0.16)


def font(name, size, wght):
    f = ImageFont.truetype(os.path.join(FONTS, name), int(size))
    try:
        f.set_variation_by_axes([wght, 100] if name == "Fredoka.ttf" else [wght])
    except Exception:
        pass
    return f


def float_():
    """The boards of the float he stands on: its painted skirt and its deck."""
    u, v = axes("skirt")
    _, _, W, H = AREAS["skirt"]
    ss = 3
    im = Image.new("RGB", (W * ss, H * ss), (150, 34, 22))
    d = ImageDraw.Draw(im)
    gold, cream = (222, 170, 62), (244, 230, 190)
    for y in (5, H - 8):
        d.rectangle((0, y * ss, W * ss, (y + 3) * ss), fill=gold)
    # a row of little scallops along the foot
    for i in range(66):
        x = (i + 0.5) * W / 66 * ss
        d.ellipse((x - 7.5 * ss, (H - 19) * ss, x + 7.5 * ss, (H - 4) * ss), fill=gold)
        d.ellipse((x - 4.5 * ss, (H - 16) * ss, x + 4.5 * ss, (H - 7) * ss), fill=(150, 34, 22))
    f, f2 = font("Fredoka.ttf", 57 * ss, 600), font("Fredoka.ttf", 47 * ss, 600)
    txt = "CSIGAFESZTIVÁL"
    tw = sum(f.getlength(c) + 5 * ss for c in txt)
    x = W * ss / 2 - (tw + 22 * ss + f2.getlength("'87")) / 2
    for c_ in txt:
        d.text((x + 2.6 * ss, 50 * ss + 2.6 * ss), c_, font=f, fill=(62, 14, 10), anchor="lm")
        d.text((x, 50 * ss), c_, font=f, fill=cream, anchor="lm")
        x += f.getlength(c_) + 5 * ss
    d.text((x + 22 * ss + 2.4 * ss, 50 * ss + 2.4 * ss), "'87", font=f2, fill=(62, 14, 10), anchor="lm")
    d.text((x + 22 * ss, 50 * ss), "'87", font=f2, fill=gold, anchor="lm")

    def snail(cx, cy, s, flip):
        L = [(cx + (a if not flip else -a) * s, cy - b * s) for a, b in ((-0.62, 0.0), (-0.2, 0.02), (0.30, 0.05), (0.50, 0.28), (0.56, 0.46))]
        d.line(L, fill=cream, width=int(0.15 * s), joint="curve")
        for a, b in ((0.50, 0.78), (0.68, 0.72)):
            d.line([(cx + (0.55 if not flip else -0.55) * s, cy - 0.44 * s), (cx + (a if not flip else -a) * s, cy - b * s)], fill=cream, width=int(0.055 * s))
        q = [(cx - (0.08 if not flip else -0.08) * s + math.cos(t * TAU * 2.4) * 0.36 * s * (1 - 0.92 * t), cy - 0.40 * s - math.sin(t * TAU * 2.4) * 0.36 * s * (1 - 0.92 * t)) for t in np.linspace(0, 1, 80)]
        d.line(q, fill=gold, width=int(0.085 * s), joint="curve")
    snail(196 * ss, 78 * ss, 70 * ss, False)
    snail((W - 196) * ss, 78 * ss, 70 * ss, True)
    c = np.asarray(im.resize((W, H), Image.BOX), float) / 255
    c = np.where(c <= 0.04045, c / 12.92, ((c + 0.055) / 1.055) ** 2.4)
    br = noise((H, W), (1.1, 30), 3)
    c = c * (1 + 0.06 * br[..., None]) * (1 + 0.08 * noise((H, W), 40, 4)[..., None])
    off = chips((H, W), 88, 1.45 - 0.5 * sstep(0.12, 0.0, v), 18)
    wood = S(0.56, 0.44, 0.30) * (0.8 + 0.25 * noise((H, W), (1.4, 40), 6)[..., None])
    c = mix(c, c * 0.6, np.clip(nd.gaussian_filter(off, 2) * 1.4 - off, 0, 1))
    c = mix(c, wood, off)
    c = mix(c, DUST * 0.7, 0.45 * sstep(0.35, 0.0, v + 0.08 * noise((H, W), 14, 7)))
    h = 0.0004 * br - 0.0009 * off
    gap = np.exp(-((v - 0.545) / 0.012) ** 2)
    c = mix(c, c * 0.35, 0.8 * gap)
    put("skirt", c, np.zeros((H, W)), h - 0.0016 * gap, W / 1.50, H / 0.136)
    u, v = axes("deck")
    _, _, W, H = AREAS["deck"]
    gr = noise((H, W), (1.6, 46), 11) + 0.6 * noise((H, W), (0.9, 20), 12)
    c = S(0.42, 0.34, 0.24) * (0.85 + 0.16 * gr[..., None])
    n = 6
    e = np.abs(fract(v * n) - 0.0)
    e = np.minimum(e, 1 - e) / n
    c = mix(c, c * 0.25, sstep(0.012, 0.004, e))
    c = mix(c, S(0.52, 0.14, 0.09), 0.6 * chips((H, W), 13, 0.2, 14) * 0.9)
    c = mix(c, MOSS * 0.8, 0.5 * sstep(0.7, 1.6, noise((H, W), 12, 14)))
    put("deck", c, np.zeros((H, W)), 0.0006 * gr - 0.0030 * sstep(0.014, 0.004, e), W / 1.5, H / 0.55)
    x, y, w, hh = AREAS["white"]
    COL[y - 4:y + hh + 4, x - 4:x + w + 4] = 1.0
    THRU[y - 4:y + hh + 4, x - 4:x + w + 4] = 1.0


def bleed():
    """Carries every area's edge out over the gaps, so nothing foreign seeps in when it is made smaller."""
    full = np.zeros((SHEET[1], SHEET[0]), bool)
    for x, y, w, h in AREAS.values():
        full[y:y + h, x:x + w] = True
    i = nd.distance_transform_edt(~full, return_distances=False, return_indices=True)
    for A in (COL, THRU, NRM):
        A[:] = A[i[0], i[1]]


def main():
    from concurrent.futures import ThreadPoolExecutor
    with ThreadPoolExecutor(4) as ex:
        for f in [ex.submit(fn) for fn in (shell, skin, eye, cap, scarf, hair, float_)]:
            f.result()
    bleed()
    c = np.where(COL <= 0.0031308, COL * 12.92, 1.055 * np.maximum(COL, 1e-6) ** (1 / 2.4) - 0.055)
    dith = np.random.default_rng(1).random(c.shape, np.float32) - 0.5
    Image.fromarray(np.clip(np.dstack([c, THRU]) * 255 + 0.5 + 0.35 * np.dstack([dith, dith[..., :1] * 0]), 0, 255).astype(np.uint8), "RGBA").save(os.path.join(TEX, "oriascsiga_col.png"))
    Image.fromarray(np.clip((NRM * 0.5 + 0.5) * 255 + 0.5, 0, 255).astype(np.uint8), "RGB").save(os.path.join(TEX, "oriascsiga_nrm.png"))
    print("oriascsiga", SHEET)


if __name__ == "__main__":
    main()
