# Paints the gardening glove: an oatmeal knit on the back, crinkled moss-green latex on the palm
# and the fingertips, a ribbed cuff with a red overlocked hem, and mud where a snail picker gets
# muddy. Everything is worked out from where each texel sits on the hand, so nothing breaks at the
# seams of the texture.
#
#   python3 tools/blender/hand_paint.py THIN.npz OUT_PREFIX [SIZE]
#
# Writes OUT_PREFIX_col.png (colour), _nrm.png (relief, green up), _orm.png (r = shade in the
# creases, g = roughness, b = latex).

import os
import sys
import time

import numpy as np
from PIL import Image
from scipy.ndimage import distance_transform_edt, map_coordinates

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import hand_def as H  # noqa: E402

TAU = 2 * np.pi


def ss(a, b, x):
    t = np.clip((x - a) / (b - a), 0.0, 1.0)
    return t * t * (3 - 2 * t)


class Noise:
    """Smooth 3D value noise, 0..1, tiling every 32 cells."""

    def __init__(self, seed):
        g = np.random.default_rng(seed)
        self.g = g.random((32, 32, 32)).astype(np.float32)
        self.R, _ = np.linalg.qr(g.normal(size=(3, 3)))     # turned, so its cells never show as squares

    def at(self, p):
        p = p @ self.R
        i = np.floor(p).astype(int)
        f = p - i
        f = f * f * (3 - 2 * f)
        i0, i1 = i % 32, (i + 1) % 32
        g = self.g
        out = 0.0
        for a in (0, 1):
            wa = f[:, 0] if a else 1 - f[:, 0]
            ia = i1[:, 0] if a else i0[:, 0]
            for b in (0, 1):
                wb = f[:, 1] if b else 1 - f[:, 1]
                ib = i1[:, 1] if b else i0[:, 1]
                out = out + wa * wb * (g[ia, ib, i0[:, 2]] * (1 - f[:, 2]) + g[ia, ib, i1[:, 2]] * f[:, 2])
        return out


def noise(P, mm, seed, octaves=1):
    """Noise over the surface with features about `mm` millimetres across."""
    out = 0.0
    amp, tot = 1.0, 0.0
    for o in range(octaves):
        n = Noise(seed + o * 17)
        out = out + amp * n.at(P * 1000.0 / mm * (2 ** o) + 3.7 * o + 0.31 * seed)
        tot += amp
        amp *= 0.5
    return out / tot


def raster(uv, tris, size, attrs):
    """Interpolates per-vertex attributes over the texture; returns the mask and the arrays."""
    mask = np.zeros((size, size), bool)
    tid = np.zeros((size, size), np.int32)
    bc = np.zeros((size, size, 3), np.float32)
    px = np.stack([uv[:, :, 0] * size - 0.5, (1 - uv[:, :, 1]) * size - 0.5], axis=-1)
    for t in range(len(tris)):
        a, b, c = px[t]
        x0, y0 = np.floor(px[t].min(axis=0)).astype(int)
        x1, y1 = np.ceil(px[t].max(axis=0)).astype(int)
        x0, y0 = max(x0, 0), max(y0, 0)
        x1, y1 = min(x1, size - 1), min(y1, size - 1)
        det = (b[0] - a[0]) * (c[1] - a[1]) - (c[0] - a[0]) * (b[1] - a[1])
        if abs(det) < 1e-12 or x1 < x0 or y1 < y0:
            continue
        X, Y = np.meshgrid(np.arange(x0, x1 + 1), np.arange(y0, y1 + 1))
        w1 = ((X - a[0]) * (c[1] - a[1]) - (c[0] - a[0]) * (Y - a[1])) / det
        w2 = ((b[0] - a[0]) * (Y - a[1]) - (X - a[0]) * (b[1] - a[1])) / det
        w0 = 1 - w1 - w2
        m = (w0 >= -1e-4) & (w1 >= -1e-4) & (w2 >= -1e-4)
        yy, xx = Y[m], X[m]
        mask[yy, xx] = True
        tid[yy, xx] = t
        bc[yy, xx] = np.stack([w0[m], w1[m], w2[m]], axis=-1)
    ti = tid[mask]
    b = bc[mask]
    out = []
    for A in attrs:
        q = A[tris[ti]]
        out.append((q * b[..., None]).sum(axis=1))
    return mask, ti, out


def knit(a, b):
    """Stocking stitch. a counts columns, b rows; height 0..1."""
    x = a - np.floor(a)
    half = np.abs(x - 0.5) * 2.0                    # 0 in the middle of the V, 1 between columns
    u = 1.0 - np.abs(half - 0.5) * 2.0              # across one leg of the V
    leg = np.clip(u, 0, 1) ** 0.6
    row = 0.5 + 0.5 * np.cos(TAU * (b + half * 0.62))
    return leg * (0.5 + 0.5 * row ** 0.8)


def gauss(x, s):
    return np.exp(-(x / s) ** 2)


def polyline(P2, pts):
    """Distance (mm) from points to a polyline, and how far along it (0..1)."""
    pts = np.asarray(pts, float)
    best = np.full(len(P2), 1e9)
    at = np.zeros(len(P2))
    n = len(pts) - 1
    for i in range(n):
        a, b = pts[i], pts[i + 1]
        ab = b - a
        t = np.clip(((P2 - a) @ ab) / (ab @ ab), 0, 1)
        d = np.linalg.norm(P2 - a - t[:, None] * ab, axis=1)
        m = d < best
        best[m] = d[m]
        at[m] = (i + t[m]) / n
    return best, at


def srgb(c):
    return np.asarray(c, float)


def mix(a, b, k):
    k = np.asarray(k)[..., None] if np.ndim(k) else k
    return a * (1 - k) + b * k


def main():
    src, prefix = sys.argv[1], sys.argv[2]
    size = int(sys.argv[3]) if len(sys.argv) > 3 else 2048
    t0 = time.time()
    d = np.load(src)
    V, T, UV, N = d["verts"], d["tris"], d["uv"], d["normals"].astype(float)
    Bk = np.zeros_like(V)
    W = H.weights(V)
    bones = H.bones()
    for name, w in W.items():
        Bk += w[:, None] * bones[name][3]
    mask, ti, (P, Nn, B) = raster(UV, T, size, [V, N, Bk])
    Nn /= np.linalg.norm(Nn, axis=1, keepdims=True)
    B /= np.linalg.norm(B, axis=1, keepdims=True)
    n = len(P)
    print("raster: %d texels, %.1f s" % (n, time.time() - t0))
    a3 = np.linalg.norm(np.cross(V[T[:, 1]] - V[T[:, 0]], V[T[:, 2]] - V[T[:, 0]]), axis=1) / 2
    e1, e2 = UV[:, 1] - UV[:, 0], UV[:, 2] - UV[:, 0]
    a2 = np.abs(e1[:, 0] * e2[:, 1] - e1[:, 1] * e2[:, 0]) / 2
    mm_texel = (np.sqrt(a3 / np.maximum(a2, 1e-12)) * 1000.0 / size)[ti]

    # --- where things are -------------------------------------------------------------------
    D = np.zeros((n, 5))
    S = np.zeros((n, 5))
    PH = np.zeros((n, 5))
    for k, f in enumerate(H.ALL):
        D[:, k], S[:, k], PH[:, k] = H.along(P, f)
    own = np.argmin(D, axis=1)
    r = np.arange(n)
    s = S[r, own] * 1000.0
    phi = PH[r, own]
    J = np.array([H.joints_at(f) for f in H.ALL])[own] * 1000.0
    base = np.array([17.0, 18.5, 17.0, 14.0, 43.0])[own]
    is_f = s > base
    beta = np.sum(Nn * B, axis=1)
    x, y, z = P[:, 0] * 1000, P[:, 1] * 1000, P[:, 2] * 1000

    # --- knit -------------------------------------------------------------------------------
    cols = np.array([34, 34, 32, 30, 38])[own]
    wob = noise(P, 14, 3) - 0.5
    a_f = phi / TAU * cols
    b_f = s / 1.95
    th = np.arctan2((y + 1.0) * 1.45, x)
    a_p = th / TAU * 96 + wob * 0.5
    b_p = z / 1.95 + wob * 0.7
    kn = np.where(is_f, knit(a_f, b_f), knit(a_p, b_p))
    # the join where a finger is knitted on
    join = gauss(s - base, 0.8) * (s > base - 4)
    # ribbed cuff: two knit, two purl
    cuff = ss(4.0, 10.0, z)
    rib = 0.5 + 0.5 * np.cos(th * 30)
    rib = ss(0.12, 0.75, rib)
    hem = ss(H.CUFF_Z - 6.4, H.CUFF_Z - 5.6, z)
    ribh = rib * (1.0 - 0.55 * gauss(z - 6, 5))
    kn_cuff = knit(th / TAU * 120, z / 1.8)
    # overlock thread round the hem: slanted loops
    lo = 0.5 + 0.5 * np.cos(TAU * (th / TAU * 74 + (z - H.CUFF_Z) * 0.16))
    lo = lo ** 0.7

    # --- latex ------------------------------------------------------------------------------
    edge = noise(P, 16, 11, 2) - 0.5
    fine = noise(P, 3.2, 12, 2) - 0.5
    f_palm = -beta + 0.14 + edge * 0.55 + fine * 0.16
    # the fingertips are dipped all round, up to the last joint; the thumb a bit further
    over = np.where(own == 4, 6.0, 7.5)
    f_tip = (s - (J[:, 2] - over) + edge * 9.0 + fine * 3.0) * 0.12
    f_tip = np.where(is_f, f_tip, -9.0)
    # the forefinger's side towards the thumb works hardest and is dipped higher
    f_side = np.where((own == 0) & (s > base - 6), (-np.sin(phi) - 0.62) * 0.9 + edge * 0.4, -9.0)
    f = np.maximum(np.maximum(f_palm, f_tip), f_side)
    f = np.minimum(f, (-z - 1.0 + edge * 9.0 + fine * 3.0) * 0.12)      # not on the wrist
    latex = ss(0.0, 0.07, f)
    rim = gauss(f - 0.10, 0.07)                                        # the dip runs thick at its edge

    # crinkles: meandering ridges about two millimetres apart
    q = P + (np.stack([noise(P, 5.0, 21), noise(P, 5.0, 22), noise(P, 5.0, 23)], axis=1) - 0.5) * 0.0042
    c1 = 1 - np.abs(noise(q, 2.7, 31) * 2 - 1)
    c2 = 1 - np.abs(noise(q, 1.7, 32) * 2 - 1)
    crk = np.clip(c1, 0, 1) ** 3 * 0.65 + np.clip(c2, 0, 1) ** 3 * 0.35
    lumps = noise(P, 7.0, 33, 2)

    # --- folds --------------------------------------------------------------------------------
    inside = ss(0.25, -0.35, np.cos(phi))                              # the inner side of a finger
    outer = ss(-0.1, 0.5, np.cos(phi))
    fold = np.zeros(n)
    bulge = np.zeros(n)
    w1 = (noise(P, 9, 41) - 0.5) * 2.4
    for j, spread in [(1, 3.1), (2, 2.7)]:
        q0 = s - J[:, j] + w1
        on = is_f * inside
        fold += on * (1.0 * gauss(q0, 0.75) + 0.75 * gauss(q0 - spread, 0.65) + 0.7 * gauss(q0 + spread, 0.65))
        bulge += on * (gauss(q0 - spread * 0.5, 1.2) + gauss(q0 + spread * 0.5, 1.2)) * 0.6
        # the back of the joint: slack little pleats
        ob = is_f * outer
        fold += ob * 0.34 * (0.5 + 0.5 * np.cos(q0 * TAU / 2.5)) * gauss(q0, 5.0)
    # where the finger bends out of the palm
    q0 = s - base + 2.0 + w1
    fold += (np.abs(s - base) < 8) * inside * (own != 4) * (0.95 * gauss(q0, 0.8) + 0.6 * gauss(q0 - 3.2, 0.7))
    palm2 = np.stack([x, z], axis=1) + (np.stack([noise(P, 12, 42), noise(P, 12, 43)], axis=1) - 0.5) * 4.0
    pal = ss(-0.2, -0.6, beta) * (~is_f)
    for pts, dep, wd in [([(-33, -58), (-24, -66), (-8, -62), (4, -48), (8, -26), (3, -8)], 1.15, 0.95),      # life line
                         ([(-32, -62), (-14, -66), (8, -60), (30, -46)], 1.0, 0.85),                              # head line
                         ([(36, -58), (20, -70), (2, -77), (-14, -84)], 1.05, 0.9),                               # heart line
                         ([(-12, -52), (-20, -34), (-24, -16)], 0.5, 0.7), ([(16, -52), (22, -34), (20, -16)], 0.45, 0.7),
                         ([(-4, -40), (6, -34), (16, -36)], 0.4, 0.6)]:
        dd, at = polyline(palm2, pts)
        ends = np.sin(np.pi * np.clip(at, 0.0, 1.0)) ** 0.35
        fold += pal * dep * gauss(dd, wd) * ends
        bulge += pal * dep * 0.55 * gauss(np.abs(dd) - 2.2, 1.3) * ends
    # slack folds round the wrist, more of them on the inside
    wr = ss(-26, -6, z) * ss(16, 4, z)
    wv = z + 3.2 * np.sin(th * 2.0 + 0.7) + (noise(P, 13, 44) - 0.5) * 9.0
    pl = 0.5 + 0.5 * np.cos(TAU * wv / 7.5)
    fold += wr * 0.62 * (1 - pl) ** 1.6 * (0.6 + 0.4 * ss(0.3, -0.5, beta))
    bulge += wr * 0.8 * pl ** 1.5
    # soft creases running across the back of the hand from thumb to knuckles
    bk = ss(0.3, 0.7, beta) * (~is_f) * ss(-4, -16, z)
    cr = 1 - np.abs(noise(np.stack([P[:, 0] * 0.55, P[:, 1], P[:, 2] * 1.5], axis=1), 15, 45, 2) * 2 - 1)
    fold += bk * 0.2 * np.clip(cr, 0, 1) ** 7 * ss(0.4, 0.65, noise(P, 30, 46))

    # --- height in millimetres ----------------------------------------------------------------
    h_knit = 0.62 * kn - 0.35 * join
    h_cuff = 1.15 * ribh + 0.34 * kn_cuff
    h_k = h_knit * (1 - cuff) + h_cuff * cuff
    h_k = h_k * (1 - hem) + hem * (0.7 + 0.75 * lo)
    h_l = 0.75 + 0.3 * rim + 0.55 * crk * (1 - 0.35 * rim) + 0.4 * lumps + 0.05 * kn
    h = h_k * (1 - latex) + h_l * latex
    h = h - fold * (0.95 + 0.35 * latex) + bulge * 0.5
    # torn threads and pilling on the knit
    pil = ss(0.8, 0.9, noise(P, 2.2, 51)) * (1 - latex) * (1 - cuff * 0.5)
    h = h + pil * 0.3

    # --- shade --------------------------------------------------------------------------------
    fld, lo3, vox = d["field"], d["lo"], float(d["vox"])
    ao = np.ones(n)
    for hh, w0 in [(0.004, 0.25), (0.009, 0.3), (0.018, 0.3)]:
        q = (P + Nn * hh - lo3) / vox
        dv = map_coordinates(fld, q.T, order=1, mode="nearest")
        ao -= w0 * np.clip((hh - dv) / hh, 0, 1)
    ao = np.clip(ao, 0.2, 1.0)
    cav = np.ones(n)
    cav *= 1 - 0.6 * np.clip(fold, 0, 1.2)
    cav *= 1 - (1 - latex) * 0.42 * (1 - np.where(cuff > 0.5, 0.55 + 0.45 * rib, kn))
    cav *= 1 - latex * 0.3 * (1 - crk)
    cav = np.clip(cav, 0.12, 1.0)

    # --- colour -------------------------------------------------------------------------------
    fleck = noise(P, 1.1, 61)
    wash = noise(P, 24, 62, 2)
    yarn = mix(srgb([0.66, 0.62, 0.52]) * np.ones((n, 3)), srgb([0.80, 0.76, 0.66]), wash)
    yarn = yarn * (0.9 + 0.2 * fleck)[:, None]
    yarn = mix(yarn, srgb([0.42, 0.40, 0.36]) * np.ones((n, 3)), 0.45 * ss(0.72, 0.85, noise(P, 1.6, 63)))
    yarn = yarn * (0.62 + 0.38 * np.where(cuff > 0.5, 0.35 + 0.65 * rib, kn))[:, None]
    yarn = mix(yarn, srgb([0.86, 0.83, 0.74]) * np.ones((n, 3)), 0.25 * pil)
    red = srgb([0.64, 0.16, 0.10]) * (0.6 + 0.5 * lo)[:, None]
    yarn = mix(yarn, red, hem)
    lat = mix(srgb([0.16, 0.30, 0.11]) * np.ones((n, 3)), srgb([0.31, 0.47, 0.17]), 0.4 * wash + 0.42 * crk + 0.12)
    lat = lat * (0.92 + 0.16 * noise(P, 5, 64))[:, None]
    # worn paler where it rubs: finger pads, the pads under the knuckles, the ball of the thumb
    pad = is_f * inside * gauss(np.minimum(np.abs(s - (J[:, 2] + J[:, 3]) / 2), np.abs(s - (J[:, 1] + J[:, 2]) / 2)), 8.0)
    worn = np.clip(pad * 0.8 + pal * gauss(np.linalg.norm(np.stack([x - 2, z + 80], axis=1) * [0.5, 1.4], axis=1), 14), 0, 1)
    lat = mix(lat, srgb([0.46, 0.55, 0.30]) * np.ones((n, 3)), 0.34 * worn * crk)
    col = mix(yarn, lat, latex)
    # latex soaked into the yarn next to the dip
    soak = ss(-0.16, 0.0, f) * (1 - latex)
    col = mix(col, col * srgb([0.62, 0.78, 0.5]), 0.65 * soak)
    # mud: deep in the creases, on the fingertips, a smear over the palm, spots on the back
    m_n = noise(P, 10, 71, 3)
    tips = is_f * ss(J[:, 2] - 6, J[:, 3] - 2, s)
    m_grime = np.clip(fold * 0.8 + latex * (1 - crk) * 0.45, 0, 1) * (0.35 + 0.65 * ss(0.35, 0.65, m_n))
    m_tip = tips * ss(0.36, 0.6, m_n + 0.12 * inside) * 0.95
    m_palm = latex * ss(0.52, 0.66, m_n) * (0.55 + 0.45 * noise(P, 2.4, 72))
    # splashes: a few drops of mud with smaller ones round them
    g = np.random.default_rng(8)
    spots = np.zeros(n)
    ragged = (noise(P, 1.7, 73, 2) - 0.5)
    pick = g.choice(n, 26, replace=False)
    for i in pick:
        rr = g.uniform(0.7, 2.6) if g.random() < 0.8 else g.uniform(2.6, 4.2)
        for j in range(1 + int(g.integers(0, 5))):
            c = P[i] if j == 0 else P[i] + g.normal(size=3) * 0.0045
            r1 = rr if j == 0 else rr * g.uniform(0.15, 0.4)
            dd = np.linalg.norm(P - c, axis=1) * 1000.0
            spots = np.maximum(spots, ss(r1, r1 * 0.72, dd + ragged * r1 * 0.9))
    spots *= 1 - 0.6 * latex
    m_edge = gauss(f + 0.05, 0.12) * 0.45 * ss(0.4, 0.6, noise(P, 7, 75))
    dirt = np.clip(np.maximum.reduce([m_grime, m_tip, m_palm * 0.85, spots * 0.85, m_edge]), 0, 0.96)
    mudc = mix(srgb([0.20, 0.135, 0.075]) * np.ones((n, 3)), srgb([0.34, 0.25, 0.15]), noise(P, 1.8, 76, 2))
    col = mix(col, mudc * (0.8 + 0.2 * kn)[:, None], dirt)
    h = h + 0.22 * dirt * noise(P, 1.5, 77)
    col = col * (0.55 + 0.45 * cav)[:, None]
    rough = (1 - latex) * 0.94 + latex * (0.56 - 0.1 * worn + 0.12 * (1 - crk))
    rough = rough * (1 - dirt) + dirt * 0.8

    # --- to images ------------------------------------------------------------------------------
    idx = distance_transform_edt(~mask, return_distances=False, return_indices=True)

    def full(a):
        im = np.zeros((size, size) + a.shape[1:], np.float32)
        im[mask] = a
        return im[idx[0], idx[1]]

    hi = full(h)
    ml = full(mm_texel)
    gy, gx = np.gradient(hi)
    nx, ny = -gx / ml, gy / ml
    k = np.minimum(1.0, 1.6 / np.maximum(np.hypot(nx, ny), 1e-6))      # nothing steeper than 58 degrees
    nx, ny = nx * k, ny * k
    ln = np.sqrt(nx * nx + ny * ny + 1)
    nrm = np.stack([nx / ln, ny / ln, 1 / ln], axis=-1)

    def save(a, name):
        Image.fromarray((np.clip(a, 0, 1) * 255 + 0.5).astype(np.uint8)).save(prefix + name)

    save(full(col), "_col.png")
    save(nrm * 0.5 + 0.5, "_nrm.png")
    save(np.stack([full(ao * cav), full(rough), full(latex * (1 - dirt * 0.8))], axis=-1), "_orm.png")
    print("glove painted: %.1f s, %.2f mm per texel" % (time.time() - t0, np.median(mm_texel)))


if __name__ == "__main__":
    main()
