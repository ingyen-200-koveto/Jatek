"""The letters of the game's title, drawn by hand: every letter is a few strokes of a fat brush.
The logo is a snail's shell bent into letters: the bands and the growth lines follow the strokes,
the dot of the i is a coiled shell, and the two accents of the Hungarian "ő" are a snail's eyes.

  python3 tools/store/betuk.py "Csigaszedő" out.png        a flat drawing, to look at the shapes
Used by cim_mesh.py (Blender: the letters as things that stand in the grass) and logo.py."""
import math
import sys

import numpy as np

R = 0.158             # half the width of a stroke; the x-height is 1.1
X = 0.95              # the middle of the stroke at the top of the small letters
B = 0.158             # and at the baseline
UP = 1.46             # at the top of l, d and the capitals

# each stroke: points (x, y[, width as a share of R]), "o" = closed loop
G = {
    "C": (1.16, [[(1.045, 1.12, .96), (0.90, 1.33, 1.0), (0.63, 1.445, 1.04), (0.34, 1.30, 1.08), (0.185, 0.82, 1.14), (0.31, 0.34, 1.1), (0.63, 0.145, 1.02), (0.93, 0.25, .98), (1.09, 0.47, .94)]]),
    "S": (1.10, [[(0.95, 1.16, .96), (0.82, 1.38, 1.0), (0.54, 1.455, 1.03), (0.27, 1.33, 1.06), (0.235, 1.06, 1.08), (0.46, 0.86, 1.10), (0.76, 0.69, 1.10), (0.905, 0.43, 1.08), (0.75, 0.18, 1.04), (0.44, 0.135, 1.0), (0.165, 0.33, .95)]]),
    "P": (1.03, [[(0.21, 1.42, 1.02), (0.20, 0.80, 1.1), (0.19, 0.16, 1.06)], [(0.21, 1.42, 1.0), (0.56, 1.45, 1.0), (0.85, 1.27, 1.04), (0.84, 0.92, 1.06), (0.56, 0.70, 1.0), (0.22, 0.70, .94)]]),
    "s": (0.92, [[(0.755, 0.80, .90), (0.62, 0.945, .93), (0.40, 0.955, .95), (0.215, 0.85, .97), (0.215, 0.665, .98), (0.44, 0.555, .97), (0.68, 0.46, .98), (0.735, 0.27, .97), (0.56, 0.15, .95), (0.32, 0.145, .93), (0.145, 0.265, .90)]]),
    "i": (0.42, [[(0.205, 0.93, 1.02), (0.20, 0.55, 1.08), (0.205, 0.165, 1.05)]]),
    "g": (1.04, [[(0.795, 0.80, .95), (0.52, 0.945, 1.0), (0.24, 0.80, 1.04), (0.185, 0.53, 1.06), (0.28, 0.27, 1.02), (0.54, 0.185, .98), (0.79, 0.36, .95)],
                 [(0.815, 0.93, 1.0), (0.825, 0.45, 1.06), (0.80, -0.06, 1.06), (0.62, -0.365, 1.02), (0.35, -0.385, .98), (0.165, -0.215, .93)]]),
    "a": (1.05, [[(0.795, 0.80, .95), (0.52, 0.945, 1.0), (0.24, 0.80, 1.04), (0.185, 0.53, 1.06), (0.28, 0.27, 1.02), (0.54, 0.155, .98), (0.79, 0.34, .95)],
                 [(0.815, 0.93, 1.0), (0.82, 0.55, 1.06), (0.845, 0.165, 1.02)]]),
    "z": (0.95, [[(0.175, 0.93, .97), (0.46, 0.945, 1.0), (0.755, 0.915, .97)], [(0.755, 0.915, .97), (0.50, 0.57, .97), (0.20, 0.185, .98)],
                 [(0.20, 0.185, .98), (0.49, 0.155, 1.02), (0.80, 0.18, .98)]]),
    "e": (1.00, [[(0.24, 0.50, .66), (0.52, 0.515, .66), (0.80, 0.56, .70)], [(0.815, 0.575, .82), (0.76, 0.82, .92), (0.52, 0.955, .97), (0.27, 0.85, 1.02), (0.175, 0.56, 1.06), (0.265, 0.26, 1.02), (0.54, 0.145, .97), (0.81, 0.255, .92)]]),
    "d": (1.06, [[(0.795, 0.80, .95), (0.52, 0.945, 1.0), (0.24, 0.80, 1.04), (0.185, 0.53, 1.06), (0.28, 0.27, 1.02), (0.54, 0.155, .98), (0.79, 0.34, .95)],
                 [(0.80, 1.45, 1.0), (0.825, 0.90, 1.07), (0.825, 0.50, 1.08), (0.85, 0.165, 1.02)]]),
    "o": (1.00, [["o", (0.50, 0.95, 1.0), (0.24, 0.82, 1.05), (0.175, 0.54, 1.08), (0.265, 0.26, 1.05), (0.50, 0.15, 1.0), (0.745, 0.26, 1.05), (0.83, 0.54, 1.08), (0.76, 0.82, 1.05)]]),
    "n": (1.00, [[(0.205, 0.93, 1.0), (0.20, 0.55, 1.07), (0.20, 0.165, 1.04)], [(0.21, 0.70, .90), (0.42, 0.925, .97), (0.67, 0.89, 1.03), (0.79, 0.62, 1.07), (0.80, 0.165, 1.04)]]),
    "l": (0.44, [[(0.215, 1.45, 1.02), (0.20, 0.80, 1.09), (0.215, 0.165, 1.05)]]),
    "c": (0.88, [[(0.755, 0.755, .94), (0.52, 0.945, 1.0), (0.26, 0.82, 1.05), (0.175, 0.54, 1.08), (0.27, 0.26, 1.05), (0.53, 0.15, 1.0), (0.77, 0.32, .94)]]),
    "k": (0.95, [[(0.215, 1.45, 1.02), (0.20, 0.80, 1.08), (0.205, 0.165, 1.04)], [(0.745, 0.93, .97), (0.50, 0.695, 1.0), (0.26, 0.53, .95)], [(0.42, 0.62, .95), (0.59, 0.395, 1.02), (0.775, 0.165, 1.0)]]),
    "r": (0.70, [[(0.205, 0.93, 1.0), (0.20, 0.55, 1.07), (0.205, 0.165, 1.04)], [(0.21, 0.665, .88), (0.38, 0.895, .97), (0.60, 0.935, .97)]]),
    " ": (0.42, []),
}
DOT = (0.215, 1.375, 0.205)                          # the shell over the i: middle, radius
EYES = [((0.385, 1.06), (0.315, 1.44)), ((0.625, 1.06), (0.735, 1.50))]    # the two stalks of the ő
EYE_R = 0.135
# every letter a little out of line, as hands do: up, turn (degrees), size
WOBBLE = {
    "Csigaszedő": [(0, -3, 1.05), (.02, 2, 1.0), (.0, -2.5, 1.02), (.03, 1.5, 1.0), (-.01, -2, 1.02), (.03, 2.5, 1.02), (-.01, -2, 1.0), (.02, 2, 1.0), (.0, -1.5, 1.0), (.03, 3, 1.04)],
    "Snail Pickers": [(0, -4, 1.06), (.02, 2, 1.0), (-.01, -2, 1.02), (.03, 2.5, 1.0), (.0, -1.5, 1.0), (0, 0, 1), (.0, -3, 1.05), (.03, 2.5, 1.0), (-.01, -2, 1.02), (.02, 1.5, 1.0), (-.01, -2, 1.0), (.03, 2, 1.0), (.0, 3, 1.02)],
}
GAP = 0.035


def spline(pts, closed=False, step=0.012):
    """A smooth line through the points; every row x, y, width share."""
    P = np.array([(p[0], p[1], p[2] if len(p) > 2 else 1.0) for p in pts], float)
    m = len(P)
    if closed:
        q = np.vstack([P[-1], P, P[0], P[1]])
        segs = m
    elif m == 2:
        return P[0] + (P[1] - P[0]) * np.linspace(0, 1, 40)[:, None]
    else:
        q = np.vstack([2 * P[0] - P[1], P, 2 * P[-1] - P[-2]])
        segs = m - 1
    out = []
    for i in range(segs):
        a, b, c, d = q[i:i + 4]
        n = max(4, int(np.hypot(*(c - b)[:2]) / step))
        # centripetal, so that nothing loops or bulges between uneven points
        t01, t12, t23 = [max(1e-4, np.hypot(*(v - u)[:2]) ** 0.5) for u, v in ((a, b), (b, c), (c, d))]
        t = np.linspace(0, 1, n, endpoint=False)[:, None] * t12
        m1 = (b - a) / t01 - (c - a) / (t01 + t12) + (c - b) / t12
        m2 = (c - b) / t12 - (d - b) / (t12 + t23) + (d - c) / t23
        u = t / t12
        out.append((2 * u ** 3 - 3 * u ** 2 + 1) * b + (u ** 3 - 2 * u ** 2 + u) * t12 * m1 + (-2 * u ** 3 + 3 * u ** 2) * c + (u ** 3 - u ** 2) * t12 * m2)
    if not closed:
        out.append(q[-2][None])
    return soften(np.vstack(out), closed)


def soften(L, closed, sigma=0.05):
    """The line drawn again at even steps with its last corners rounded off; its ends stay where they are."""
    n = np.hypot(*np.diff(np.vstack([L, L[:1]]) if closed else L, axis=0)[:, :2].T)
    s = np.concatenate([[0], np.cumsum(n)])
    m = max(8, int(s[-1] / 0.012))
    at = np.linspace(0, s[-1], m, endpoint=not closed)
    src = np.vstack([L, L[:1]]) if closed else L
    E = np.column_stack([np.interp(at, s, src[:, k]) for k in range(3)])
    w = sigma / (s[-1] / m)
    k = min(int(4 * w) + 1, m - 2)
    P = np.vstack([E[-k:], E, E[:k]]) if closed else np.vstack([2 * E[0] - E[k:0:-1], E, 2 * E[-1] - E[-2:-k - 2:-1]])       # an open line: mirrored through its ends
    g = np.exp(-0.5 * (np.arange(-k, k + 1) / w) ** 2)
    return np.column_stack([np.convolve(P[:, j], g / g.sum(), "valid") for j in range(3)])


def layout(lines):
    """The strokes of the title in its own space (x-height 1.1, the last line's baseline at 0, centred on x = 0).
    lines: ["Csigaszedő"] or ["Snail", "Pickers"]. Returns dicts: kind stroke|dot|stalk|eye, path (N, 3: x, y, radius), letter"""
    out = []
    wob = WOBBLE.get(" ".join(lines), [])
    count = 0
    for li, text in enumerate(lines):
        y0 = (len(lines) - 1 - li) * 1.62
        x = 0.0
        row = []
        for ch in text:
            up, turn, size = wob[count] if count < len(wob) else (0.0, 0.0, 1.0)
            base = {"ő": "o"}.get(ch, ch)
            wide, strokes = G[base]
            mid = np.array([wide * 0.5, 0.55])
            a = math.radians(turn)
            rot = np.array([[math.cos(a), -math.sin(a)], [math.sin(a), math.cos(a)]])

            tall = 1.0 if ch.isupper() else 1.05

            def put(P, r_abs=None):
                P = P * np.array([1.0, tall if P[:, 1].max() < 1.2 else 1.0, 1.0])
                xy = (P[:, :2] - mid) @ rot.T * size + mid + np.array([x, up])
                r = (P[:, 2] * R if r_abs is None else np.full(len(P), r_abs)) * size
                return np.column_stack([xy, r])

            for st in strokes:
                closed = st[0] == "o"
                row.append({"kind": "stroke", "path": put(spline(st[1:] if closed else st, closed)), "closed": closed, "letter": count, "ch": ch})
            if ch == "i":
                row.append({"kind": "dot", "path": put(np.array([[DOT[0], DOT[1], 1.0]]), DOT[2]), "closed": False, "letter": count, "ch": ch, "turn": turn})
            if ch == "ő":
                for (p, q) in EYES:
                    k = np.linspace(0, 1, 24)[:, None]
                    bend = np.array([(q[0] - p[0]) * 0.25, 0.0])
                    P = np.array(p) * (1 - k) + np.array(q) * k + np.sin(k * math.pi) * bend * -0.4
                    row.append({"kind": "stalk", "path": put(np.column_stack([P, 1.0 - 0.25 * k]), 0.074), "closed": False, "letter": count, "ch": ch})
                    row.append({"kind": "eye", "path": put(np.array([[q[0], q[1], 1.0]]), EYE_R), "closed": False, "letter": count, "ch": ch})
            x += wide * size + GAP
            count += 1
        width = x - GAP
        for s in row:
            s["path"] = s["path"] + np.array([-width * 0.5, y0, 0.0])
            out.append(s)
        count += 1          # the space between two lines
    return out


def coil(c, R, turn):
    """A snail's shell from the side: a tube that winds in and gets thinner. Rows x, y, radius."""
    t = np.linspace(0, 1, 220)
    a = math.radians(turn - 35) + t * 2.45 * math.tau
    rad = (1 - t) ** 1.12
    tr = R * (0.355 * rad + 0.075)
    rr = (R - tr) * rad
    return np.column_stack([c[0] + np.cos(a) * rr, c[1] + np.sin(a) * rr, tr])


def lines_of(title, stacked=False):
    return title.split(" ") if stacked else [title]


def bounds(strokes, grow=0.0):
    lo = np.min([(s["path"][:, :2] - s["path"][:, 2:3] - grow).min(axis=0) for s in strokes], axis=0)
    hi = np.max([(s["path"][:, :2] + s["path"][:, 2:3] + grow).max(axis=0) for s in strokes], axis=0)
    return lo, hi


if __name__ == "__main__":
    from PIL import Image, ImageDraw
    K = 170
    pics = []
    for a in sys.argv[2:] or ["Csigaszedő"]:
        st = layout(lines_of(a.replace("|", " "), "|" in a))
        lo, hi = bounds(st, 0.2)
        w, h = ((hi - lo) * K).astype(int)
        im = Image.new("RGB", (w, h), (70, 84, 96))
        d = ImageDraw.Draw(im)
        for grow, only, col in ((0.085, None, (42, 23, 11)), (0.0, None, (255, 236, 196))):
            for s in st:
                for x, y, r in s["path"]:
                    q = r + grow
                    c = col if grow or s["kind"] in ("stroke", "stalk") else ((214, 150, 84) if s["kind"] == "dot" else (255, 255, 255))
                    d.ellipse(((x - q - lo[0]) * K, (hi[1] - y - q) * K, (x + q - lo[0]) * K, (hi[1] - y + q) * K), fill=c)
        for s in st:
            if s["kind"] == "eye":
                x, y, r = s["path"][0]
                q = r * 0.5
                x, y = x - r * 0.25, y - r * 0.1
                d.ellipse(((x - q - lo[0]) * K, (hi[1] - y - q) * K, (x + q - lo[0]) * K, (hi[1] - y + q) * K), fill=(30, 18, 10))
        pics.append(im)
    W = max(p.width for p in pics)
    o = Image.new("RGB", (W, sum(p.height for p in pics)), (70, 84, 96))
    y = 0
    for p in pics:
        o.paste(p, ((W - p.width) // 2, y))
        y += p.height
    o.save(sys.argv[1])
    print(o.size)
