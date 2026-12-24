"""Paints the title's letters like a snail's shell: cream and caramel bands that run along every stroke,
growth lines across them, mud where they stand in the wet grass. Writes NAME_col.png and NAME_nrm.png
(the title from the front, as cim_mesh.py lays out its UV).

  python3 tools/store/cim_szin.py "Csigaszedő" out/cim_hu [pixels in a unit]"""
import os
import sys

import numpy as np
from PIL import Image
from scipy import ndimage as nd
from scipy.spatial import cKDTree

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import betuk  # noqa: E402

CREAM, HONEY, CARAMEL, BROWN, MUD = [np.array(c, float) / 255 for c in ((255, 229, 160), (255, 187, 74), (232, 130, 34), (124, 49, 12), (70, 46, 26))]


def noise(shape, sx, sy, seed):
    r = np.random.default_rng(seed)
    n = nd.gaussian_filter(r.standard_normal(shape), (sy, sx), mode="wrap")
    return n / n.std()


def line_noise(n, scale, seed):
    r = np.random.default_rng(seed)
    v = nd.gaussian_filter1d(r.standard_normal(n), scale, mode="wrap")
    return v / v.std()


def smooth(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def paint(title, K=300):
    strokes = betuk.layout(title.split("|"))
    lo, hi = betuk.bounds(strokes, 0.14)
    W, H = [int(round(v * K)) for v in (hi - lo)]
    yy, xx = np.mgrid[0:H, 0:W]
    px = lo[0] + (xx + 0.5) / K
    py = hi[1] - (yy + 0.5) / K
    fine = noise((H, W), 30, 30, 1)
    mix = np.zeros((H, W, 3))
    ridge = np.zeros((H, W))
    total = np.zeros((H, W)) + 1e-12
    near = np.full((H, W), 9.0)
    bodies = [s for s in strokes if s["kind"] in ("stroke", "dot")]
    for n, s in enumerate(bodies):
        P = betuk.coil(s["path"][0], s["path"][0][2], s.get("turn", 0)) if s["kind"] == "dot" else s["path"]
        dot = s["kind"] == "dot"
        if s["closed"]:
            P = np.vstack([P, P[:1]])
        run = np.concatenate([[0], np.cumsum(np.hypot(*np.diff(P[:, :2], axis=0).T))])
        t = np.gradient(P[:, :2], axis=0)
        t /= np.linalg.norm(t, axis=1)[:, None] + 1e-9
        # an end that runs into another stroke of the same letter is no end at all
        ends = [9.0, 9.0]
        if not s["closed"] and not dot:
            for q, e in enumerate((P[0], P[-1])):
                free = all(np.hypot(*(o["path"][:, :2] - e[:2]).T).min() > 0.9 * e[2] for o in bodies if o is not s and o["letter"] == s["letter"])
                ends[q] = 0.0 if free else 9.0
        end = np.minimum(run + ends[0], run[-1] - run + ends[1]) if not s["closed"] else np.full(len(P), 9.0)
        # the part of the picture round this stroke
        m = 0.34
        x0, x1 = [int(np.clip((v - lo[0]) * K, 0, W)) for v in (P[:, 0].min() - m, P[:, 0].max() + m)]
        y0, y1 = [int(np.clip((hi[1] - v) * K, 0, H)) for v in (P[:, 1].max() + m, P[:, 1].min() - m)]
        box = (slice(y0, y1), slice(x0, x1))
        Z = np.column_stack([px[box].ravel(), py[box].ravel()])
        d, i = cKDTree(P[:, :2]).query(Z, workers=-1)
        v = Z - P[i, :2]
        sh = px[box].shape
        c = np.clip((t[i, 0] * v[:, 1] - t[i, 1] * v[:, 0]) / P[i, 2], -1.4, 1.4).reshape(sh)
        a = (run[i] + (t[i] * v).sum(1)).reshape(sh)
        e = end[i].reshape(sh)
        d = (d / P[i, 2]).reshape(sh)
        k = 260.0
        size = int((run[-1] + 2) * k)
        line = line_noise(size, 1.6, 30 + n) * 0.6 + line_noise(size, 6, 60 + n) * 0.8
        winter = np.clip(line_noise(size, 9, 90 + n) - 1.9, 0, 1)
        at = np.clip(((a + 0.5 + 0.10 * c * c + 0.012 * fine[box]) * k).astype(int), 0, size - 1)
        grow, cold, slow = line[at], winter[at], line_noise(size, 60, 120 + n)[at]
        col = np.ones(sh + (3,)) * (HONEY if dot else CREAM)

        def lay(col, paint_, amount):
            return col * (1 - amount[..., None]) + paint_ * amount[..., None]

        if dot:
            col = lay(col, CARAMEL, 0.75 * smooth(0.0, 0.9, np.abs(c)))
            col = lay(col, BROWN, 0.85 * smooth(1.5, 0.6, np.abs(c - 0.05) / 0.22))
        else:
            tip = smooth(0.0, 0.24, e)
            col = lay(col, HONEY, 0.85 * smooth(0.30, 1.0, np.abs(c)))
            col = lay(col, CARAMEL, np.clip(smooth(0.52 + 0.05 * slow, 0.36 + 0.05 * slow, np.abs(c + 0.02)) * (0.42 + 0.10 * slow) * tip, 0, 1))
            for (mid, half, k2) in ((-0.50, 0.050, 0.66), (0.47, 0.062, 0.74)):
                q = np.abs(c - mid - 0.03 * slow) / half
                col = lay(col, BROWN, np.clip(k2 * smooth(1.35, 0.55, q) * (0.85 + 0.2 * np.clip(grow, -1, 1)) * smooth(0.02, 0.20, e), 0, 1))
        col = lay(col, BROWN, 0.35 * cold * (1.0 if dot else 0.6))
        col = col * (1 + 0.035 * grow)[..., None]
        rel = 0.9 * grow + 1.6 * cold - 0.6 * smooth(1.3, 0.6, np.abs(c - 0.47) / 0.06)
        # where two strokes meet, one runs into the other
        w = np.exp(-np.clip(d, 0, 6) / 0.055)
        mix[box] += col * w[..., None]
        ridge[box] += rel * w
        total[box] += w
        near[box] = np.minimum(near[box], d)
    col = mix / total[..., None]
    col[total < 1e-9] = HONEY
    h = ridge / total + 0.25 * noise((H, W), 2, 2, 15)
    # lighter where the sky falls on them, deeper towards the ground
    deep = smooth(1.05, 0.0, py)
    col = col * (1 - 0.26 * deep[..., None] * (1 - np.array([1.0, 0.72, 0.38])))
    # they have stood in the wet: earth has splashed up on their feet
    splash = noise((H, W), 9, 11, 11) * 0.6 + noise((H, W), 3, 3, 12) * 0.5 + noise((H, W), 40, 26, 13) * 0.5
    mud = np.clip(smooth(0.13, -0.16, py + 0.07 * splash) * 0.6 + smooth(0.0, 0.25, splash - 2.3 - 1.1 * np.clip(py, 0, 2)) * 0.7, 0, 0.8)
    col = col * (1 - mud[..., None]) + MUD * mud[..., None]
    col *= (1 + 0.02 * noise((H, W), 60, 60, 8))[..., None]
    h = nd.gaussian_filter(h, 0.8)
    gy, gx = np.gradient(h)
    nx, ny = -gx * 0.16, gy * 0.16
    ln = np.sqrt(nx * nx + ny * ny + 1)
    nrm = np.dstack([nx / ln, ny / ln, 1 / ln]) * 0.5 + 0.5
    return (np.clip(col, 0, 1) * 255).astype(np.uint8), (np.clip(nrm, 0, 1) * 255).astype(np.uint8)


def skyline(title):
    """How high the title reaches at every 0.02 unit across, so that snails and hands can sit on it."""
    import json
    strokes = betuk.layout(title.split("|"))
    lo, hi = betuk.bounds(strokes, 0.0)
    x = np.arange(lo[0], hi[0], 0.02)
    top = np.full(len(x), -9.0)
    who = np.zeros(len(x), int)
    for s in strokes:
        for px, py, r in s["path"]:
            q = r * r - (x - px) ** 2
            y = np.where(q > 0, py + np.sqrt(np.maximum(q, 0)), -9.0)
            who = np.where(y > top, s["letter"], who)
            top = np.maximum(top, y)
    return json.dumps({"x0": round(float(lo[0]), 4), "step": 0.02, "lo": [round(float(v), 4) for v in lo], "hi": [round(float(v), 4) for v in hi],
                       "top": [round(float(v), 4) for v in top], "letter": who.tolist()})


if __name__ == "__main__":
    open(sys.argv[2] + ".json", "w").write(skyline(sys.argv[1]))
    col, nrm = paint(sys.argv[1], float(sys.argv[3]) if len(sys.argv) > 3 else 300)
    Image.fromarray(col).save(sys.argv[2] + "_col.png")
    Image.fromarray(nrm).save(sys.argv[2] + "_nrm.png")
    print(sys.argv[2], col.shape)
