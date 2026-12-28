"""Soft furnishings for the caravan and the bus: cushions, pillows, curtains, rugs, blankets, towels,
a coat on its hook. Everything in metres, x right, y up, z towards you; see shapes.py."""
import math
import random

import numpy as np

from shapes import S, TAU, box, edge_dist, fbm, lathe, lay, loft, mesh2d, mix, mul, rod, rot, rrect, smooth, spline, tube, unit


def _dots(cx, cy, r):
    return [(cx, cy)] + [(cx + math.cos(a) * q, cy + math.sin(a) * q) for q in (r * 0.4, r * 0.8, r * 1.3, r * 1.9) for a in np.linspace(0, TAU, 10, endpoint=False)]


def cushion(g, w, d, h, col, pipe, at=(0, 0, 0), M=None, puff=0.022, buttons=(), seed=0.0, mat="vaszon", r=0.05, step=0.035, sit=(), stripe=None):
    """A boxed cushion lying flat with its middle at the origin, then turned by M and moved to at. w
    along x, d along z. buttons: where it is tufted; sit: where it is sat hollow [(x, z, how deep)];
    stripe(x, z) may give another colour."""
    s0 = len(g.v)
    loop = rrect(0, 0, w, d, r, 5)
    X, Y = np.meshgrid(np.arange(-w / 2 + step / 2, w / 2, step), np.arange(-d / 2 + step / 2, d / 2, step))
    pts = [p for p in zip(X.ravel(), Y.ravel()) if all(math.hypot(p[0] - b[0], p[1] - b[1]) > 0.036 for b in buttons)]
    for b in buttons:
        pts += _dots(b[0], b[1], 0.017)
    m = mesh2d(loop, [], pts, (), 0.010)
    ed = {(float(a), float(b)): float(e) for (a, b), e in zip(m[0], edge_dist(m[0], loop))}

    def lift(x, z):
        e = puff * (1 - math.exp(-ed[(x, z)] / 0.040)) + 0.0035 * fbm((x, z, seed), 7, seed)
        for bx, bz in buttons:
            q = math.hypot(x - bx, z - bz)
            e -= 0.030 * math.exp(-(q / 0.030) ** 2) + 0.010 * math.exp(-(q / 0.090) ** 2)
        for sx, sz, dp in sit:
            e -= dp * math.exp(-((x - sx) ** 2 + (z - sz) ** 2) / 0.030)
        return e

    def tone(x, z, e=0.03):
        c = stripe(x, z) if stripe else col
        c = mul(c, 1 + 0.07 * fbm((x, z, seed), 6, seed + 3))
        for bx, bz in buttons:
            c = mul(c, 1 - 0.45 * math.exp(-(math.hypot(x - bx, z - bz) / 0.020) ** 2))
        return mul(c, 0.80 + 0.20 * smooth(0.0, 0.016, e))
    g.mat(mat)
    f0 = len(g.f)
    lay(g, m, lambda x, z: (x, h / 2 + lift(x, z), z), lambda p, x, z: tone(x, z, ed[(x, z)]))
    g.turn(f0, (0, 1, 0))
    f0 = len(g.f)
    lay(g, m, lambda x, z: (x, -h / 2 - 0.3 * lift(x, z), z), lambda p, x, z: mul(tone(x, z), 0.8))
    g.turn(f0, (0, -1, 0))
    loops = []
    for t in np.linspace(0, 1, 6):
        b = 0.007 * math.sin(t * math.pi)
        loops.append([(x + b * x / (w / 2), h / 2 - h * t, z + b * z / (d / 2)) for x, z in loop])
    f0 = len(g.f)
    loft(g, loops, lambda p, i, k: mul(stripe(p[0], p[2]) if stripe else col, (0.82, 0.96, 1.0, 1.0, 0.94, 0.78)[i]))
    g.turn(f0, lambda q: (q[0], 0, q[2]))
    fine = rrect(0, 0, w + 0.003, d + 0.003, r, 6)
    n = len(fine)
    long = []
    for i in range(n):
        a, b = np.asarray(fine[i]), np.asarray(fine[(i + 1) % n])
        k = max(1, int(np.linalg.norm(b - a) / 0.05))
        long += [a + (b - a) * j / k for j in range(k)]
    for y in (h / 2, -h / 2):
        tube(g, [(p[0], y + 0.0012 * math.sin(p[0] * 31 + p[1] * 23), p[1]) for p in long], 0.0056, 6, pipe, closed=True)
    for bx, bz in buttons:
        y = h / 2 + min((lift(x, z) for x, z in ed if math.hypot(x - bx, z - bz) < 0.01), default=0) + 0.001
        lathe(g, [(0.0, -0.002), (0.0115, -0.001), (0.0120, 0.002), (0.0070, 0.0052), (0.0, 0.0060)], 12, mul(col, 0.92), (bx, y, bz), close=False)
    g.move(np.eye(3) if M is None else M, at, s0)


def pillow(g, w, h, th, col, pipe, at=(0, 0, 0), M=None, seed=0.0, mat="vaszon", n=18, pattern=None, front=None, tassel=None):
    """A stuffed cushion standing in the xy plane, its front towards +z. pattern(u, v) -> colour or
    None (u, v -1..1); front(g, z) may sew something on: z(x, y) is the height of its front."""
    s0 = len(g.v)

    def place(u, v, side):
        x = u * w / 2 * (1 - 0.085 * (1 - v * v) * abs(u))
        y = v * h / 2 * (1 - 0.085 * (1 - u * u) * abs(v))
        t = max(0.0, (1 - u * u) * (1 - v * v)) ** 0.40
        cr = (abs(u) * abs(v)) ** 2                 # the corners pull creases
        z = th / 2 * t * (1 + 0.10 * fbm((u, v, side), 1.5, seed)) + 0.006 * cr * math.sin((u * v > 0 and u - v or u + v) * 14) * (1 - max(abs(u), abs(v)) ** 6)
        return np.array([x, y, side * max(z, 0.0)])
    q = np.sin(np.linspace(-math.pi / 2, math.pi / 2, n + 1))
    g.mat(mat)
    for side in (1, -1):
        f0 = len(g.f)
        ids = [[None] * (n + 1) for _ in range(n + 1)]
        for i, u in enumerate(q):
            for j, v in enumerate(q):
                c = pattern(u, v) if pattern else None
                c = mul(c or col, (1 + 0.06 * fbm((u, v, side), 2.5, seed)) * (0.80 + 0.20 * smooth(0, 0.10, 1 - max(abs(u), abs(v)))))
                ids[i][j] = g.vert(place(u, v, side), c)
        for i in range(n):
            for j in range(n):
                k = [(i, j), (i + 1, j), (i + 1, j + 1), (i, j + 1)]
                g.face([ids[a][b] for a, b in k], [(q[a] * w / 2 + side, q[b] * h / 2) for a, b in k])
        g.turn(f0, (0, 0, side))
    rim = [place(u, -1, 1) for u in q[:-1]] + [place(1, v, 1) for v in q[:-1]] + [place(u, 1, 1) for u in q[::-1][:-1]] + [place(-1, v, 1) for v in q[::-1][:-1]]
    tube(g, rim, 0.0052, 6, pipe, closed=True)
    if front:
        front(g, lambda x, y: place(max(-1, min(1, 2 * x / w)), max(-1, min(1, 2 * y / h)), 1)[2])
    if tassel:
        g.mat("gyapju")
        for u in (-1, 1):
            for v in (-1, 1):
                p = place(u, v, 1)
                o = unit((u, v, 0))
                rod(g, p, p + o * 0.012, 0.0062, None, 8, tassel, 0.002)
                for k in range(7):
                    a = k * TAU / 7
                    e = p + o * 0.012 + np.array([math.cos(a) * 0.009, -0.034 + v * 0.008, math.sin(a) * 0.007]) + o * 0.012
                    tube(g, [p + o * 0.010, (p + o * 0.018 + e) / 2 + np.array([math.cos(a), 0, math.sin(a)]) * 0.004, e], [0.0030, 0.0030, 0.0022], 4, mul(tassel, 0.9 + 0.03 * k), caps="flat")
    g.move(np.eye(3) if M is None else M, at, s0)


def yarn_snail(col, line, k=1.0):
    """A snail stitched in thick yarn, for pillow(front=...)."""
    def sew(g, z):
        g.mat("gyapju")

        def thread(pts, r, c):
            P = spline(pts, 40)
            tube(g, [(x, y, z(x, y) + r * 0.6) for x, y in P], r, 5, lambda i, j, p: mul(c, 0.86 if i % 2 else 1.08))
        thread([(-0.100 * k, -0.062 * k), (-0.02 * k, -0.066 * k), (0.060 * k, -0.058 * k), (0.092 * k, -0.022 * k), (0.100 * k, 0.010 * k)], 0.0072 * k, line)
        thread([(0.098 * k, 0.010 * k), (0.104 * k, 0.032 * k), (0.112 * k, 0.050 * k)], 0.0034 * k, line)
        thread([(0.086 * k, 0.004 * k), (0.086 * k, 0.028 * k), (0.084 * k, 0.046 * k)], 0.0034 * k, line)
        sp = []
        for i in range(60):
            a = i / 59 * TAU * 2.6
            r = 0.066 * k * (1 - i / 62) ** 0.9
            sp.append((-0.018 * k + math.cos(a - 1.2) * r, 0.006 * k + math.sin(a - 1.2) * r))
        tube(g, [(x, y, z(x, y) + 0.0045 * k) for x, y in sp], 0.0064 * k, 6, lambda i, j, p: mul(col, 0.84 if i % 2 else 1.08))
    return sew


def sheet(g, fn, nu, nv, col, thick=0.0016, mat=None, uv=None, close=True):
    """A cloth fn(u, v) (0..1 each) with two sides; col(p, u, v, side) or a colour."""
    if mat:
        g.mat(mat)
    P = np.array([[np.asarray(fn(i / nu, j / nv), float) for j in range(nv + 1)] for i in range(nu + 1)])
    du = np.gradient(P, axis=0)
    dv = np.gradient(P, axis=1)
    N = np.cross(du, dv)
    N /= np.maximum(np.linalg.norm(N, axis=2, keepdims=True), 1e-12)
    su = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(P, axis=0), axis=2).mean(1))])
    sv = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(P, axis=1), axis=2).mean(0))])
    ids = []
    for side in (1, -1):
        ids.append([[g.vert(P[i, j] + N[i, j] * side * thick / 2, col(P[i, j], i / nu, j / nv, side) if callable(col) else col) for j in range(nv + 1)] for i in range(nu + 1)])
        for i in range(nu):
            for j in range(nv):
                k = [(i, j), (i + 1, j), (i + 1, j + 1), (i, j + 1)]
                if side < 0:
                    k = k[::-1]
                g.face([ids[-1][a][b] for a, b in k], [uv(a / nu, b / nv) if uv else (sv[b] + 0.37 * (side < 0), su[a]) for a, b in k])
                g.set[len(g.f) - 1] = True
    if close:
        a, b = ids
        rim = [(i, 0) for i in range(nu)] + [(nu, j) for j in range(nv)] + [(i, nv) for i in range(nu, 0, -1)] + [(0, j) for j in range(nv, 0, -1)]
        for q in range(len(rim)):
            (i, j), (k, l) = rim[q], rim[(q + 1) % len(rim)]
            f = (a[i][j], b[i][j], b[k][l], a[k][l])
            g.face(f, [(sv[j], su[i]), (sv[j] + thick, su[i]), (sv[l] + thick, su[k]), (sv[l], su[k])])
            g.set[len(g.f) - 1] = True
    return P, N


def curtain(g, x0, x1, top, low, z, col, trim, tie=None, seed=0.0, folds=None, depth=0.013, toward=0, scallop=0.010, mat="vaszon"):
    """A gathered curtain in the xy plane between x0 and x1, hanging from top to low at depth z. tie:
    how far down (0..1) it is caught back towards x0 (toward = -1) or x1 (1)."""
    w, h = x1 - x0, top - low
    n = folds or max(3, int(w / 0.050))
    rnd = random.Random(int(seed * 91) + 5)
    ph = [rnd.uniform(-0.5, 0.5) for _ in range(n + 2)]
    nu, nv = n * 7, 26

    def fn(u, v):
        a = u * n
        i = int(a)
        p = ph[i] * (1 - (a - i)) + ph[i + 1] * (a - i)
        q = 1.0
        if tie is not None:
            q = 1 - 0.66 * math.exp(-((v - tie) / 0.13) ** 2) - (0.30 * smooth(tie, tie + 0.12, v) if v > tie else 0.0)
        c = x0 if toward < 0 else (x1 if toward > 0 else (x0 + x1) / 2)
        x = c + (x0 + w * (u + 0.010 * p * v) - c) * q
        d = depth * (0.55 + 0.75 * smooth(0.0, 0.45, v)) * (0.75 + 0.5 * abs(p))
        s = math.sin(a * TAU + p * 0.9 * v)
        zz = z + d * (abs(s) ** 0.75 * (1 if s > 0 else -1)) * (0.55 + 0.45 * q)
        y = top - h * v
        if v > 0.98:
            y += scallop * abs(math.sin(a * math.pi * 1.0)) - scallop
        return (x, y, zz)

    def tone(p, u, v, side):
        c = col
        for v0, v1, t in trim:
            if v0 <= v <= v1:
                c = t
        s = math.sin(u * n * TAU)
        return mul(c, (0.88 + 0.12 * s) * (1 + 0.05 * fbm((u * 3, v * 2, seed), 2, seed)))
    sheet(g, fn, nu, nv, tone, 0.0014, mat, None if mat == "vaszon" else (lambda u, v: (u * w * 1.7, v * h)))
    if tie is not None:                   # its band
        g.mat("vaszon")
        a, b = fn(0, tie), fn(1, tie)
        cx, rx, y = (a[0] + b[0]) / 2, abs(b[0] - a[0]) / 2 + 0.006, a[1]
        tube(g, [(cx + math.cos(t) * rx, y + 0.012 * math.cos(t) * (toward or 1), z + math.sin(t) * depth * 1.35) for t in np.linspace(0, TAU, 20, endpoint=False)], 0.0024, 6, trim[0][2] if trim else col, closed=True, ry=0.011, up=(0, 1, 0), square=0.6)


def rail(g, a, b, r=0.0062, col=S(0.74, 0.57, 0.28), rings=(), mat="steel", drop=0.012):
    """A brass curtain rail with knobs and rings."""
    g.mat(mat)
    a, b = np.asarray(a, float), np.asarray(b, float)
    d = unit(b - a)
    rod(g, a, b, r, None, 10, col, 0.001)
    for p, o in ((a, -d), (b, d)):
        s0 = len(g.v)
        lathe(g, [(0.0, -0.010), (0.0060, -0.0085), (0.0105, 0.0), (0.0080, 0.0075), (0.0, 0.0115)], 12, mul(col, 1.08), close=False)
        x = unit(np.cross(o, (0.0, 1.0, 0.1)))
        g.move(np.stack([x, o, np.cross(x, o)], 1), p + o * 0.006, s0)
    for t in rings:
        c = a + (b - a) * t - np.array([0, drop * 0.45, 0])
        side = unit(np.cross(d, (0, 1, 0)))
        tube(g, [c + np.array([0, 1.0, 0]) * math.cos(q) * (r + 0.0050) + side * math.sin(q) * (r + 0.0050) for q in np.linspace(0, TAU, 12, endpoint=False)], 0.0016, 5, mul(col, 0.9), closed=True)


def fringe(g, a, b, n, L, col, seed=0, floor=None, out=(0, 0, 1)):
    """Knotted fringe along the edge a..b, lying out or hanging."""
    rnd = random.Random(seed)
    a, b, o = np.asarray(a, float), np.asarray(b, float), unit(out)
    d = unit(b - a)
    for i in range(n):
        p = a + (b - a) * (i + 0.5) / n
        c = mul(col, rnd.uniform(0.80, 1.08))
        for k in (-1, 0, 1):
            e = p + o * (L * rnd.uniform(0.82, 1.08)) + d * (k * 0.0050 + rnd.uniform(-0.004, 0.004))
            m = (p + e) / 2 + d * k * 0.0030
            if floor is not None:
                e[1], m[1] = floor + 0.0016, floor + 0.0035
            tube(g, [p, m, e], [0.0022, 0.0019, 0.0010], 4, c, caps="flat")
        q = p + o * L * 0.22
        if floor is not None:
            q[1] = max(q[1], floor + 0.003)
        lathe(g, [(0.0, -0.0036), (0.0040, 0.0), (0.0, 0.0036)], 6, mul(c, 0.9), q, close=False)


def rag_rug(g, L, W, cols, at=(0, 0, 0), a=0.0, seed=1, row=0.017, warp=S(0.84, 0.80, 0.70), tail=0.050):
    """A rag rug woven of torn strips, L long along x, lying on y = 0, fringed at both ends."""
    s0 = len(g.v)
    rnd = random.Random(seed)
    n = int(L / row)
    nz = max(14, int(W / 0.034))
    g.mat("vaszon")
    band, left = 0, 0
    tones = []
    while len(tones) < n:                 # stripes of uneven width, two rags twisted here and there
        if left <= 0:
            band = (band + 1) % len(cols)
            left = rnd.choice((3, 4, 5, 6, 8, 9))
        c = cols[band]
        if left == 1 and rnd.random() < 0.6:
            c = mix(c, cols[(band + 1) % len(cols)], 0.5)
        tones.append(mul(c, rnd.uniform(0.80, 1.12)))
        left -= 1
    shift = [rnd.uniform(-0.007, 0.007) for _ in range(n)]
    drift = [rnd.uniform(-1, 1) for _ in range(6)]
    rows = []

    def put(x, z, y, c):
        x += 0.010 * math.sin(z * 5 + drift[0] * 3) + 0.006 * math.sin(z * 11 + drift[1] * 3)
        return g.vert((x, max(0.001, y), z + 0.006 * math.sin(x * 3.1 + drift[2] * 4)), c)
    for i in range(n):
        for q, y, k in ((0.06, 0.0052, 0.52), (0.30, 0.0100, 0.95), (0.52, 0.0114, 1.05), (0.76, 0.0098, 0.92)):
            r = []
            for j in range(nz + 1):
                z = -W / 2 + W * j / nz
                e = shift[i] if j in (0, nz) else 0.0
                over = 0.0014 * (1 if (i + j) % 2 else -1)              # over one warp thread, under the next
                r.append(put(-L / 2 + (i + q) * row, z + (math.copysign(abs(e), z) if e else 0), y + over + 0.0016 * fbm((i * 0.21, z * 3, 0), 1.5, seed), mul(tones[i], k * (1.05 if (i + j) % 2 else 0.88))))
            rows.append(r)
    f0 = len(g.f)
    for a_, b_ in zip(rows, rows[1:]):
        for j in range(nz):
            q = (a_[j], a_[j + 1], b_[j + 1], b_[j])
            g.face(q, [(g.v[i][2], g.v[i][0]) for i in q])
    # its edge down to the floor
    rim = [r[0] for r in rows] + rows[-1][1:] + [r[-1] for r in rows[::-1]][1:] + rows[0][::-1][1:-1]
    low = [g.vert((g.v[i][0], 0.0005, g.v[i][2]), mul(g.c[i][:3], 0.6)) for i in rim]
    for i in range(len(rim)):
        j = (i + 1) % len(rim)
        q = (rim[i], rim[j], low[j], low[i])
        g.face(q, [(g.v[k][2] + g.v[k][1], g.v[k][0]) for k in q])
    g.turn(f0, (0, 1, 0))
    for sx in (-1, 1):
        fringe(g, (sx * L / 2, 0.005, -W / 2 + 0.01), (sx * L / 2, 0.005, W / 2 - 0.01), int(W / 0.026), tail, warp, seed + sx, 0.0, (sx, 0, 0))
    g.move(rot((0, 1, 0), a), at, s0)


def drape(g, path, w, col, at=(0, 0, 0), M=None, thick=0.011, stripes=(), seed=0.0, mat="gyapju", ends=(True, True), L=0.055, wave=0.006):
    """A blanket or towel laid along a path [(x, y), ...], w wide along z, with fringed ends. stripes:
    [(from, to along it 0..1, colour)]."""
    s0 = len(g.v)
    P = spline([(a, b) for a, b in path], 44)

    def fn(u, v):
        i = min(int(u * 43), 42)
        t = u * 43 - i
        x, y = P[i] * (1 - t) + P[i + 1] * t
        z = (v - 0.5) * w * (1 + 0.02 * math.sin(u * 9 + seed))
        k = wave * math.sin(v * 9 + u * 4 + seed) + wave * 0.6 * math.sin(v * 17 - u * 5 + seed * 2)
        d = P[i + 1] - P[i]
        n = unit((-d[1], d[0]))
        if n[1] < -0.2:
            n = -n
        return (x + n[0] * k, y + n[1] * k, z)

    def tone(p, u, v, side):
        c = col
        for a, b, t in stripes:
            if a <= u <= b:
                c = t
        return mul(c, 1 + 0.08 * fbm((u * 4, v * 3, seed), 2, seed))
    sheet(g, fn, 86, 16, tone, thick, mat)
    for e, on in enumerate(ends):
        if on:
            a, b = np.array(fn(e, 0.01)), np.array(fn(e, 0.99))
            d = np.array(fn(e, 0.5)) - np.array(fn(0.98 if e else 0.02, 0.5))
            fringe(g, a, b, int(w / 0.030), L, stripes[0][2] if stripes else col, int(seed * 10) + e, None, d if abs(d[1]) < 0.7 * np.linalg.norm(d) else (0, -1, 0))
    g.move(np.eye(3) if M is None else M, at, s0)


def on_hook(g, L, w, d, col, seed=0.0, mat="filc", sleeves=True, folds=5, collar=None, buttons=None, shoulder=0.085, flare=1.0):
    """A coat hanging by its loop: the hook at the origin, the wall behind it at z = 0, L long."""
    def ring(v):
        """Half width and depth of the garment v of the way down."""
        a = w * (0.16 + 0.84 * smooth(0.0, shoulder / L * 2.4, v)) * (0.74 + 0.26 * smooth(0.1, 1.0, v) * flare)
        return a, d * (0.55 + 0.45 * smooth(0.0, 0.25, v)) * (0.85 + 0.35 * v)
    n = 60

    def fn(u, v):
        t = u * TAU
        a, b = ring(v)
        x, z = math.cos(t) * a, math.sin(t) * b
        f = smooth(0.06, 0.55, v)
        k = 0.020 * f * math.sin(t * folds * 2 + 1.7 * math.sin(v * 2.2 + seed) + seed * 3) * (1 if z > 0 else 0.25)
        k += 0.008 * f * math.sin(t * folds * 3.7 - v * 3 + seed)
        z = z + k + b * 0.90
        if z < 0.004:
            z = 0.004 + 0.1 * abs(z)
        return (x * (1 + 0.02 * math.sin(v * 7 + t)), 0.012 - L * v + 0.012 * math.cos(t) * v, z)

    def tone(p, u, v, side):
        t = u * TAU
        c = mul(col, 1 + 0.09 * fbm(p, 9, seed) + 0.10 * math.sin(t * folds * 2 + 1.7 * math.sin(v * 2.2 + seed) + seed * 3) * smooth(0.06, 0.5, v))
        return mul(c, 0.55) if side < 0 else c
    g.mat(mat)
    rows = []
    vs = np.concatenate([[0.0, 0.012, 0.03, 0.06, 0.10], np.linspace(0.15, 1.0, 22)])
    loops = [[fn(k / n, v) for k in range(n)] for v in vs]
    f0 = len(g.f)
    loft(g, loops, lambda p, i, k: tone(p, k / n, vs[i], 1))
    g.turn(f0, lambda q: (q[0], 0, q[2] - ring(max(0.0, min(1.0, (0.012 - q[1]) / L)))[1] * 0.9), True)
    # the hem turned in, dark behind it
    hem = loops[-1]
    f0 = len(g.f)
    loft(g, [hem, [(x * 0.96, y + 0.010, z * 0.94 + 0.004) for x, y, z in hem], [(x * 0.93, y + 0.10, z * 0.90 + 0.006) for x, y, z in hem]], lambda p, i, k: mul(col, 0.42))
    g.turn(f0, lambda q: (-q[0], -0.2, 0.08 - q[2]), True)
    if sleeves:
        for sx in (-1, 1):
            a, b = ring(shoulder / L * 1.5)
            P = spline([(sx * a * 0.62, -shoulder * 0.55, b * 0.95), (sx * a * 0.98, -shoulder * 1.35, b * 1.0), (sx * a * 1.16, -shoulder * 1.2 - 0.14, b * 1.05), (sx * a * 1.12, -shoulder - 0.30, b * 1.35), (sx * a * 1.02, -shoulder - 0.45, b * 1.60)], 26)
            R = np.interp(np.linspace(0, 1, 26), [0, 0.2, 0.6, 1.0], [0.040, 0.056, 0.050, 0.047])
            R = R * (1 + 0.05 * np.sin(np.linspace(0, 20, 26) + sx + seed))
            tube(g, P, R, 14, lambda i, j, p: mul(col, (0.86 + 0.16 * math.sin(i * 1.3 + j * 0.9 + seed)) * (0.7 if i > 23 else 1.0)), ry=R * 0.62, up=(0, 0, 1), caps="flat")
    c2 = collar or mul(col, 0.7)
    tube(g, [(math.cos(t) * w * 0.27, -0.030 - 0.020 * math.sin(t) + 0.006 * math.cos(2 * t), d * 0.62 + math.sin(t) * d * 0.62) for t in np.linspace(0, TAU, 28, endpoint=False)], 0.0075, 8, c2, closed=True, ry=0.026, up=(0, 1, 0.35))
    if buttons:
        g.mat("cane")
        for i in range(5):
            v = 0.16 + 0.15 * i
            x, y, z = fn(0.24, v)
            s0 = len(g.v)
            lathe(g, [(0.0, 0.0), (0.0125, 0.0), (0.0130, 0.003), (0.0100, 0.005), (0.0, 0.0044)], 14, buttons, close=False)
            g.move(np.array([[1, 0, 0], [0, 0, 1], [0, 1, 0]], float), (x, y, z + 0.004), s0)
