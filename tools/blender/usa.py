"""American carpentry: lapped siding, painted trim, sash windows, shingle and tin roofs, brick, porches.
Used by falu.py, templom.py and videk.py. A wall is drawn flat on a Plane, in metres, as in epulet.py."""
import math

import numpy as np

from epulet import MOSS, Plane, courses, rect
from shapes import S, TAU, box, fbm, lathe, mesh2d, mix, mul, smooth, tube, unit, worn

PAINT = S(0.90, 0.89, 0.85)              # old white paint
BARE = S(0.50, 0.44, 0.37)               # wood the weather has had for years
BRICK = S(0.55, 0.235, 0.165)
MORTAR = S(0.60, 0.57, 0.51)
FIELD = S(0.56, 0.54, 0.49)              # fieldstone
DARK = S(0.020, 0.018, 0.016)


def paint(tone=PAINT, seed=0.0, wear=0.2, foot=0.0, splash=0.5):
    """Colour of painted wood at a point: flaking where the rain gets at it, muddy at the foot of the wall."""
    def col(p):
        a, b = fbm(p, 1.1, seed + 1), fbm(p, 4.0, seed + 2)
        k = smooth(0.55, 0.0, p[1] - foot)
        c = mul(tone, 0.96 + 0.07 * a + 0.04 * b)
        c = mix(c, S(0.40, 0.34, 0.25), splash * 0.55 * k * (0.7 + 0.5 * a))
        return worn(c, wear * (0.22 + 1.0 * max(0.0, fbm(p, 1.5, seed + 3)) + 0.35 * max(0.0, b) + 0.55 * k))
    return col


def _c(col, p):
    return col(p) if callable(col) else col


def face(g, P, pts, out, col, k=1.0, uv=(0, 1), off=(0.0, 0.0)):
    """One flat piece: pts [(a, b, d) ...] on the plane P, looking towards out in the same terms."""
    s0 = len(g.f)
    ids = [g.vert(P(*p), mul(_c(col, P(*p)), k[i] if isinstance(k, (tuple, list)) else k)) for i, p in enumerate(pts)]
    g.face(ids, [(p[uv[0]] + off[0], p[uv[1]] + off[1]) for p in pts])
    g.turn(s0, P.x * out[0] + P.y * out[1] + P.n * out[2])


def lath(g, P, a, b, w, d0, d1, col, bev=0.004, seg=0.6, ends=(True, True), cut=(0.0, 0.0), k=1.0):
    """A flat piece of wood lying on the wall from a to b (both (a, b) on the plane), w wide, its back at d0 and
    its face at d1. cut: how much its ends lean."""
    a, b = np.asarray(a, float), np.asarray(b, float)
    L = float(np.linalg.norm(b - a))
    e = (b - a) / L
    c = np.array([-e[1], e[0]])
    n = max(1, int(round(L / seg)))
    bev = min(bev, w * 0.3, abs(d1 - d0) * 0.8)
    prof = [(-w / 2, d0), (-w / 2, d1 - bev), (-w / 2 + bev, d1), (w / 2 - bev, d1), (w / 2, d1 - bev), (w / 2, d0)]
    s = [0.0]
    for q, r in zip(prof, prof[1:]):
        s.append(s[-1] + math.dist(q, r))
    u0, v0 = (a[0] * 0.73 + a[1] * 0.31) % 1.0, (a[1] * 0.57 + a[0] * 0.11) % 1.0
    rows, at = [], []
    for i in range(n + 1):
        row = []
        for x, d in prof:
            t = L * i / n + (cut[0] * x if i == 0 else cut[1] * x if i == n else 0.0)
            q = a + e * t + c * x
            p = P(q[0], q[1], d)
            row.append(g.vert(p, mul(_c(col, p), k)))
        rows.append(row)
        at.append(L * i / n)
    for i in range(n):
        for j in range(5):
            g.face((rows[i][j], rows[i + 1][j], rows[i + 1][j + 1], rows[i][j + 1]), [(u0 + at[i], v0 + s[j]), (u0 + at[i + 1], v0 + s[j]), (u0 + at[i + 1], v0 + s[j + 1]), (u0 + at[i], v0 + s[j + 1])])
            g.set[len(g.f) - 1] = True
    for on, row, back in ((ends[0], rows[0], False), (ends[1], rows[-1], True)):
        if on:
            q = [g.vert(g.v[i], mul(g.c[i], 0.85)) for i in row]
            uv = [(u0 + x * 0.2, v0 + d) for x, d in prof]
            g.face(q[::-1] if back else q, uv[::-1] if back else uv)
            g.set[len(g.f) - 1] = True


def bar(g, P, x0, y0, x1, y1, d0, d1, col, bev=0.004, seg=0.6, ends=(True, True), k=1.0):
    """The same, given by two corners."""
    if x1 - x0 >= y1 - y0:
        lath(g, P, (x0, (y0 + y1) / 2), (x1, (y0 + y1) / 2), y1 - y0, d0, d1, col, bev, seg, ends, k=k)
    else:
        lath(g, P, ((x0 + x1) / 2, y0), ((x0 + x1) / 2, y1), x1 - x0, d0, d1, col, bev, seg, ends, k=k)


def stick(g, p0, p1, w, t, side, col, bev=0.0, seg=0.6, caps=(True, True), taper=1.0):
    """A squared timber from p0 to p1, w wide along side and t thick. taper: how much of that is left at p1."""
    p0, p1, side = np.asarray(p0, float), np.asarray(p1, float), np.asarray(side, float)
    d = unit(p1 - p0)
    s = unit(side - d * (side @ d))
    u = np.cross(d, s)
    L = float(np.linalg.norm(p1 - p0))
    n = max(1, int(round(L / seg)))
    x, y = w / 2, t / 2
    ring = [(x, y - bev), (x - bev, y), (-x + bev, y), (-x, y - bev), (-x, -y + bev), (-x + bev, -y), (x - bev, -y), (x, -y + bev)] if bev > 0 else [(x, y), (-x, y), (-x, -y), (x, -y)]
    m = len(ring)
    per = [0.0]
    for i in range(m):
        per.append(per[-1] + math.dist(ring[i], ring[(i + 1) % m]))
    u0, v0 = float((p0[0] * 0.73 + p0[1] * 0.31 + p0[2] * 0.53) % 1.0), float((p0[2] * 0.57 + p0[0] * 0.11) % 1.0)
    rows = []
    for i in range(n + 1):
        k = 1 + (taper - 1) * i / n
        rows.append([g.vert(q, _c(col, q)) for q in (p0 + d * L * i / n + s * a * k + u * b * k for a, b in ring)])
    for i in range(n):
        for j in range(m):
            q = (j + 1) % m
            g.face((rows[i][j], rows[i][q], rows[i + 1][q], rows[i + 1][j]), [(u0 + L * i / n, v0 + per[j]), (u0 + L * i / n, v0 + per[j + 1]), (u0 + L * (i + 1) / n, v0 + per[j + 1]), (u0 + L * (i + 1) / n, v0 + per[j])])
            g.set[len(g.f) - 1] = True
    for on, row, flip in ((caps[0], rows[0], True), (caps[1], rows[-1], False)):
        if on:
            q = [g.vert(g.v[i], mul(g.c[i], 0.85)) for i in row]
            uv = [(u0 + a * 0.2, v0 + b) for a, b in ring]
            g.face(q[::-1] if flip else q, uv[::-1] if flip else uv)
            g.set[len(g.f) - 1] = True


def frustum(g, P, x0, y0, x1, y1, d0, d1, bev, col, k=(0.55, 1.0), uv=(0.0, 0.0)):
    """A raised field: a brick, a stone, the panel of a door."""
    bev = min(bev, (x1 - x0) * 0.4, (y1 - y0) * 0.4)
    o = rect(x0, y0, x1, y1)
    i_ = rect(x0 + bev, y0 + bev, x1 - bev, y1 - bev)
    A = [g.vert(P(a, b, d0), mul(_c(col, P(a, b, d0)), k[0])) for a, b in o]
    B = [g.vert(P(a, b, d1), mul(_c(col, P(a, b, d1)), k[1])) for a, b in i_]
    t = lambda q: (q[0] + uv[0], q[1] + uv[1])
    g.face(B, [t(q) for q in i_])
    g.set[len(g.f) - 1] = True
    for j in range(4):
        n = (j + 1) % 4
        g.face((A[j], A[n], B[n], B[j]), [t(o[j]), t(o[n]), t(i_[n]), t(i_[j])])
        g.set[len(g.f) - 1] = True


# ------------------------------------------------------------------ walls

def _span(O, y):
    xs = []
    for a, b in zip(O, np.roll(O, -1, 0)):
        if a[1] != b[1] and min(a[1], b[1]) <= y <= max(a[1], b[1]):
            xs.append(a[0] + (b[0] - a[0]) * (y - a[1]) / (b[1] - a[1]))
    return (min(xs), max(xs)) if xs else None


def _hole(h):
    """(x0, y0, x1, y1) of an opening given as an outline."""
    q = np.asarray(h, float)
    return (*q.min(0), *q.max(0))


def clapboard(g, P, outline, holes=(), col=None, expo=0.104, seed=0.0, mat="fal", lap=0.017, seg=0.6, tone=0.06, gone=0.0):
    """Lapped siding over a wall (convex outline), its openings left out: every board leans out at its foot and throws
    a line of shade on the one below. gone: how many boards have lost their paint altogether."""
    col = col or paint()
    O = np.asarray(outline, float)
    H = [_hole(h) for h in holes]
    lo, hi = O[:, 1].min(), O[:, 1].max()
    rnd = np.random.default_rng(abs(int(seed * 131)) + 17)
    n = max(1, int(round((hi - lo) / expo)))
    e = (hi - lo) / n
    g.mat(mat)
    for j in range(n):
        yb, yt = lo + j * e, lo + (j + 1) * e
        ys = sorted({yb, yt} | {y for h in H for y in (h[1], h[3]) if yb + 0.004 < y < yt - 0.004} | {float(q[1]) for q in O if yb + 0.004 < q[1] < yt - 0.004})
        mid = _span(O, (yb + yt) / 2)
        # where one board ends and the next begins
        joints, x = [], mid[0] - rnd.uniform(0.2, 2.6)
        while x < mid[1]:
            joints.append(x)
            x += rnd.uniform(2.1, 3.3)
        boards = [(rnd.uniform(1 - tone, 1 + tone * 0.7), rnd.random() * 3.0, rnd.random() * 0.8, rnd.random() < gone) for _ in joints]
        depth = lambda y: 0.003 + lap * (1 - (y - yb) / e)
        for y0, y1 in zip(ys, ys[1:]):
            a, b = _span(O, y0 + 1e-6), _span(O, y1 - 1e-6)
            if a is None or b is None or max(a[1] - a[0], b[1] - b[0]) < 0.004:
                continue
            L, R = max(a[0], b[0]) + 0.012, min(a[1], b[1]) - 0.012
            here = [h for h in H if h[1] < (y0 + y1) / 2 < h[3]]
            m = max(1, int((R - L) / seg)) if R > L else 1
            xs = {L + (R - L) * i / m for i in range(1, m)} | {q for q in joints if L < q < R} | {x for h in here for x in (h[0], h[2]) if L < x < R}
            posts = [(a[0], b[0])] + [(x, x) for x in sorted(xs)] + [(a[1], b[1])]
            last = None
            for q0, q1 in zip(posts, posts[1:]):
                xm = (max(q0) + min(q1)) / 2
                if any(h[0] < xm < h[2] for h in here):
                    last = None
                    continue
                i = max(0, int(np.searchsorted(joints, xm)) - 1)
                t, u0, v0, bare = boards[i]
                if last and last[0] == i:
                    l0, l1, l2, l3 = last[1:]
                else:
                    l0 = l1 = l2 = l3 = None

                def at(x, y, k):
                    p = P(x, y, depth(y))
                    c = _c(col, p)
                    if bare:                      # (what shows then is the wood under the paint)
                        c = tuple(c[:3]) + (0.04,)
                    return g.vert(p, mul(c, t * k))
                ft, hd = 1.0, 1.0 - 0.20 * ((y1 - yb) / e)
                if l0 is None:
                    l0, l1 = at(q0[0], y0, ft if y0 == yb else 0.94), at(q0[1], y1, hd)
                r0, r1 = at(q1[0], y0, ft if y0 == yb else 0.94), at(q1[1], y1, hd)
                g.face((l0, r0, r1, l1), [(u0 + q0[0], v0 + y0), (u0 + q1[0], v0 + y0), (u0 + q1[1], v0 + y1), (u0 + q0[1], v0 + y1)])
                g.set[len(g.f) - 1] = True
                if y0 == yb:                      # its lower edge
                    def low(x, d):
                        p = P(x, y0, d)
                        c = _c(col, p)
                        return g.vert(p, mul(c, t * 0.42))
                    if l2 is None:
                        l2, l3 = low(q0[0], 0.0), low(q0[0], depth(y0))
                    r2, r3 = low(q1[0], 0.0), low(q1[0], depth(y0))
                    g.face((l2, r2, r3, l3), [(u0 + q0[0], v0), (u0 + q1[0], v0), (u0 + q1[0], v0 + 0.015), (u0 + q0[0], v0 + 0.015)])
                    g.set[len(g.f) - 1] = True
                    last = (i, r0, r1, r2, r3)
                else:
                    last = (i, r0, r1, None, None)


def shakes(g, P, outline, holes=(), col=None, expo=0.125, wide=(0.075, 0.165), seed=0.0, mat="fal", lap=0.018, tone=0.12, scale=False, edge=True):
    """A wall hung with wooden shingles, no two of a width. scale: all alike and round below, like the scales of a fish."""
    col = col or paint()
    O = np.asarray(outline, float)
    H = [_hole(h) for h in holes]
    lo, hi = O[:, 1].min(), O[:, 1].max()
    rnd = np.random.default_rng(abs(int(seed * 91)) + 5)
    n = max(1, int(round((hi - lo) / expo)))
    e = (hi - lo) / n
    g.mat(mat)
    if not H:                                     # what they are nailed to: dark between two of them
        s0 = len(g.f)
        g.face([g.vert(P(x, y, -0.012), mul(_c(col, P(x, y, 0)), 0.14)) for x, y in outline], [(x, y) for x, y in outline])
        g.turn(s0, P.n)
    for j in range(n):
        yb, yt = lo + j * e, lo + (j + 1) * e
        a, b = _span(O, yb + 1e-6), _span(O, yt - 1e-6)
        if a is None or b is None:
            continue
        w0 = sum(wide) / 2
        x = a[0] - (rnd.uniform(0, w0) if not scale else w0 * 0.5 * (j % 2))
        while x < a[1]:
            w = w0 if scale else rnd.uniform(*wide)
            x0, x1 = max(x, a[0]), min(x + w, a[1])
            x += w
            if x1 - x0 < 0.012:
                continue
            t0, t1 = max(x0, b[0]), min(x1, b[1])     # (under the slope of the roof its top is cut)
            if t1 <= t0:
                t0 = t1 = min(max((x0 + x1) / 2, b[0]), b[1])
            xm, ym = (x0 + x1) / 2, (yb + yt) / 2
            if any(h[0] < xm < h[2] and h[1] < ym < h[3] for h in H):
                continue
            t = rnd.uniform(1 - tone, 1 + tone * 0.6)
            d = lap + rnd.uniform(0, 0.004)
            g_ = 0.0016 if not scale else 0.001
            u0, v0 = rnd.random() * 2, rnd.random() * 2
            slip = 0.0 if scale else rnd.uniform(-0.006, 0.004)
            if scale:
                foot = [(xm + (x1 - x0) / 2 * math.cos(q), yb + 0.030 + 0.030 * math.sin(q) - 0.004) for q in np.linspace(math.pi, TAU, 6)]
            else:
                foot = [(x0 + g_, yb + slip), (x1 - g_, yb + slip)]
            pts = foot + [(t1, yt), (t0, yt)] if t1 - t0 > 0.004 else foot + [(t0, yt)]
            m = len(foot)
            ids = []
            for i, (px, py) in enumerate(pts):
                p = P(px, py, d if i < m else 0.003)
                ids.append(g.vert(p, mul(_c(col, p), t * (1.0 if i < m else 0.70))))
            g.face(ids, [(v0 + q[1], u0 + q[0]) for q in pts])
            g.set[len(g.f) - 1] = True
            if edge:
                low = [g.vert(P(px, py, 0.0), mul(_c(col, P(px, py, 0.0)), t * 0.40)) for px, py in foot]
                top = [g.vert(g.v[ids[i]], mul(g.c[ids[i]], 0.55)) for i in range(m)]
                for i in range(m - 1):
                    g.face((low[i], low[i + 1], top[i + 1], top[i]), [(v0, u0 + foot[i][0]), (v0, u0 + foot[i + 1][0]), (v0 + d, u0 + foot[i + 1][0]), (v0 + d, u0 + foot[i][0])])
                    g.set[len(g.f) - 1] = True


def beadboard(g, P, x0, y0, x1, y1, col, w=0.085, d=0.012, mat="fal", seg=0.6, up=True):
    """Narrow boards side by side, standing (up) or lying, with a groove between them."""
    g.mat(mat)
    L = (x1 - x0) if up else (y1 - y0)
    n = max(1, int(round(L / w)))
    e = L / n
    H = (y1 - y0) if up else (x1 - x0)
    m = max(1, int(round(H / seg)))
    put = (lambda s, t, q: P(x0 + s, y0 + t, q)) if up else (lambda s, t, q: P(x0 + t, y0 + s, q))
    rnd = np.random.default_rng(n + m)
    for i in range(n):
        k = rnd.uniform(0.95, 1.04)
        prof = [(i * e, 0.0, 0.45), (i * e + 0.005, d, 1.0), ((i + 1) * e - 0.005, d, 1.0), ((i + 1) * e, 0.0, 0.45)]
        rows = [[g.vert(put(s, H * j / m, q), mul(_c(col, put(s, H * j / m, q)), k * c)) for s, q, c in prof] for j in range(m + 1)]
        s0 = len(g.f)
        for j in range(m):
            for q in range(3):
                g.face((rows[j][q], rows[j][q + 1], rows[j + 1][q + 1], rows[j + 1][q]), [(H * (j + a) / m + i * 0.37, prof[q + b][0]) for a, b in ((0, 0), (0, 1), (1, 1), (1, 0))])
        g.turn(s0, P.n)


def fieldstone(g, P, x0, x1, y0, y1, seed=0, d=0.0, row=(0.12, 0.19), length=(0.17, 0.40), col=FIELD, moss=0.4, out=0.035):
    """A foot of gathered stones, laid in rough rows with a good deal of mortar."""
    g.mat("ko")
    face(g, P, [(x0, y0, d), (x1, y0, d), (x1, y1, d), (x0, y1, d)], (0, 0, 1), lambda p: mul(MORTAR, 0.86 + 0.2 * fbm(p, 3, 2)))
    rnd = np.random.default_rng(abs(int(seed * 7)) + 3)
    for x, y, w, h in courses(x0, x1, y0, y1, abs(int(seed * 13)) + 1, row, length):
        tone = mul(mix(col, mix(S(0.62, 0.52, 0.40), S(0.44, 0.45, 0.47), rnd.random()), 0.75 * rnd.random()), rnd.uniform(0.75, 1.1))
        c = lambda p, t=tone: mix(mul(t, 0.9 + 0.2 * fbm(p, 6, 3)), MOSS, moss * smooth(-0.1, 0.5, fbm(p, 2.4, 5)) * smooth(0.5, 0.0, p[1]))
        frustum(g, P, x - w / 2 + 0.008, y - h / 2 + 0.008, x + w / 2 - 0.008, y + h / 2 - 0.008, d - 0.004, d + out * rnd.uniform(0.6, 1.0), 0.024, c, (0.6, 1.0), (rnd.random(), rnd.random()))


def brickwork(g, P, x0, y0, x1, y1, seed=0, d=0.0, tone=BRICK, w=0.175, h=0.058, joint=0.009, soot=None, moss=0.0):
    """A face of bricks in running bond. soot(p): 0..1, how black it is there."""
    g.mat("ko")
    face(g, P, [(x0, y0, d), (x1, y0, d), (x1, y1, d), (x0, y1, d)], (0, 0, 1), mul(MORTAR, 0.7))
    rnd = np.random.default_rng(abs(int(seed * 17)) + 9)
    n = max(1, int(round((y1 - y0) / (h + joint))))
    e = (y1 - y0) / n
    m = max(1, int(round((x1 - x0) / (w + joint))))
    f = (x1 - x0) / m
    g.mat("cserep")
    for j in range(n):
        cuts = [x0] + [x0 + f * (i + 0.5 * (j % 2)) for i in range(0 if j % 2 else 1, m + (j % 2))] + [x1]
        for a, b in zip(cuts, cuts[1:]):
            if b - a < 0.03:
                continue
            t = mul(mix(tone, mix(S(0.36, 0.17, 0.14), S(0.66, 0.36, 0.24), rnd.random()), 0.6 * rnd.random()), rnd.uniform(0.80, 1.08))

            def c(p, t=t):
                q = mul(t, 0.92 + 0.16 * fbm(p, 6, 2))
                if soot:
                    q = mix(q, S(0.13, 0.115, 0.105), soot(p))
                return mix(q, MOSS, moss * smooth(0.0, 0.5, fbm(p, 2.4, 5)) * smooth(0.5, 0.0, p[1])) if moss else q
            y = y0 + e * j
            frustum(g, P, a + joint / 2, y + joint / 2, b - joint / 2, y + e - joint / 2, d - 0.002, d + 0.006, 0.0045, c, (0.62, 1.0), (rnd.random(), rnd.random()))


# ------------------------------------------------------------------ openings

def reveal(g, P, o, col, d0=0.0, d1=-0.21, foot=True, seg=0.5):
    """The boards an opening is lined with, from the face of the wall inwards."""
    x0, y0, x1, y1 = _hole(o)
    g.mat("fal")
    for a, b, out in (((x0, y0), (x0, y1), (1, 0, 0)), ((x1, y0), (x1, y1), (-1, 0, 0)), ((x0, y1), (x1, y1), (0, -1, 0))) + ((((x0, y0), (x1, y0), (0, 1, 0)),) if foot else ()):
        n = max(1, int(round(math.dist(a, b) / seg)))
        for i in range(n):
            p, q = [(a[0] + (b[0] - a[0]) * (i + t) / n, a[1] + (b[1] - a[1]) * (i + t) / n) for t in (0, 1)]
            face(g, P, [(*p, d0), (*q, d0), (*q, d1), (*p, d1)], out, col, (1.0, 1.0, 0.75, 0.75), uv=(1 if a[0] == b[0] else 0, 2))


def casing(g, P, o, col, w=0.085, t=0.024, d=0.016, head=0.105, sill=True, cap=True, foot=None, crown=0.0):
    """The flat boards round an opening, with a cap that sheds the rain over it and a sill below. crown: a low
    gable over the head, so high."""
    x0, y0, x1, y1 = _hole(o)
    g.mat("fal")
    yf = y0 if foot is None else foot
    for a, b in ((x0 - w, x0), (x1, x1 + w)):
        bar(g, P, a, yf, b, y1, 0.0, d + t, col, ends=(not sill, False))
    bar(g, P, x0 - w - 0.012, y1, x1 + w + 0.012, y1 + head, 0.0, d + t + 0.004, col)
    if crown:
        a, b, top = x0 - w - 0.035, x1 + w + 0.035, y1 + head
        xm = (a + b) / 2
        face(g, P, [(a + 0.02, top, d + t), (b - 0.02, top, d + t), (xm, top + crown, d + t)], (0, 0, 1), col)
        for s in (-1, 1):
            e = a if s < 0 else b
            q = (xm - e) / crown
            lath(g, P, (e - s * 0.004, top + 0.012), (xm, top + crown + 0.012), 0.030, 0.0, d + t + 0.038, col, 0.004, 0.5, (True, False))
    elif cap:
        bar(g, P, x0 - w - 0.035, y1 + head, x1 + w + 0.035, y1 + head + 0.022, 0.0, d + t + 0.034, col, 0.006)
    if sill:
        bar(g, P, x0 - w - 0.028, y0 - 0.036, x1 + w + 0.028, y0, -0.03, d + t + 0.036, col, 0.007)
        bar(g, P, x0 - w * 0.9, y0 - 0.036 - 0.068, x1 + w * 0.9, y0 - 0.036, 0.0, d + t * 0.8, col)


def sash(g, glass, P, o, col, d=-0.075, over=(2, 1), under=(2, 1), seed=0.0, style=0.0, pane=True):
    """A window that slides up: the upper sash outside, the lower one behind it. over, under: how many panes each has,
    across and up. The panes are one sheet of glass, as in epulet.window()."""
    x0, y0, x1, y1 = _hole(o)
    ym = (y0 + y1) / 2 + 0.01
    g.mat("painted")
    f = 0.022
    for a, b, c, e in ((x0, y0, x0 + f, y1), (x1 - f, y0, x1, y1), (x0 + f, y1 - f, x1 - f, y1), (x0 + f, y0, x1 - f, y0 + f * 0.7)):
        bar(g, P, a, b, c, e, d - 0.05, d + 0.034, col, 0.003, ends=(False, False))
    s = 0.034
    X0, X1 = x0 + f, x1 - f
    for lo, hi, z, n, foot in ((ym - 0.014, y1 - f, d + 0.010, over, 0.028), (y0 + f * 0.7, ym + 0.014, d - 0.020, under, 0.052)):
        for a, b, c, e in ((X0, lo, X0 + s, hi), (X1 - s, lo, X1, hi), (X0 + s, hi - 0.030, X1 - s, hi), (X0 + s, lo, X1 - s, lo + foot)):
            bar(g, P, a, b, c, e, z - 0.018, z + 0.012, col, 0.003, ends=(False, False))
        ax, bx, ay, by = X0 + s, X1 - s, lo + foot, hi - 0.030
        for i in range(1, n[0]):
            m = ax + (bx - ax) * i / n[0]
            bar(g, P, m - 0.007, ay, m + 0.007, by, z - 0.010, z + 0.008, col, 0.002, ends=(False, False))
        for i in range(1, n[1]):
            m = ay + (by - ay) * i / n[1]
            bar(g, P, ax, m - 0.007, bx, m + 0.007, z - 0.010, z + 0.008, col, 0.002, ends=(False, False))
    if pane and glass is not None:
        q = [glass.vert(P(a, b, d - 0.006), (style, (seed * 0.137) % 1.0, 0.0, 1.0)) for a, b in rect(x0 + 0.01, y0 + 0.01, x1 - 0.01, y1 - 0.01)]
        glass.mat("ablak").face(q, [(0, 0), (1, 0), (1, 1), (0, 1)])
        glass.set[len(glass.f) - 1] = True


def louvers(g, P, o, col, d0=-0.012, d1=0.030, gap=0.052, back=None):
    """Slanting slats in an opening, from d0 behind to d1 in front: an attic's vent, a belfry's window, a shutter.
    back: how deep the dark behind them lies."""
    x0, y0, x1, y1 = _hole(o)
    g.mat("fal")
    if back is not None:
        face(g, P, [(x0, y0, back), (x1, y0, back), (x1, y1, back), (x0, y1, back)], (0, 0, 1), DARK)
    n = max(2, int(round((y1 - y0) / gap)))
    e = (y1 - y0) / n
    for i in range(n):
        y = y0 + e * i
        face(g, P, [(x0, y + 0.006, d1), (x1, y + 0.006, d1), (x1, y + e * 1.05, d0), (x0, y + e * 1.05, d0)], (0, 0.5, 1), col, (1.0, 1.0, 0.45, 0.45))
        face(g, P, [(x0, y - 0.002, d1), (x1, y - 0.002, d1), (x1, y + 0.006, d1), (x0, y + 0.006, d1)], (0, 0, 1), col, 0.92)


def six_panels(g, P, w, h, d, col, back=False, t=0.036):
    """A door of six panels, two small ones over two tall ones over two more; its face at d. back: seen from behind too."""
    st, mid = w * 0.135, w * 0.115
    pw = (w - 2 * st - mid) / 2
    rows = [(0.115, 0.115 + 0.300), (0.415 + 0.085, 0.415 + 0.085 + 0.36), (0.945, 0.985)]     # shares of the height
    ys = [(0.125 * h, 0.415 * h), (0.500 * h, 0.800 * h), (0.850 * h, 0.945 * h)]
    g.mat("painted")
    for sgn in (1, -1) if back else (1,):
        Q = P if sgn > 0 else Plane(P(w, 0, d - t - d), -P.x, P.y)
        z = d if sgn > 0 else -d
        # (behind it the same door the other way round: its face lies t further in)
        if sgn < 0:
            Q = Plane(P(w, 0, d - t), -P.x, P.y)
            z = 0.0
        for a, b in ((0.0, st), (st + pw, st + pw + mid), (w - st, w)):
            bar(g, Q, a, 0.0, b, h, z - t * 0.5, z, col, 0.0025, 0.4, ends=(False, False))
        edges = [0.0] + [y for r in ys for y in r] + [h]
        for y0, y1 in zip(edges[::2], edges[1::2]):
            for a in (st, st + pw + mid):
                bar(g, Q, a, y0, a + pw, y1, z - t * 0.5, z, col, 0.0025, ends=(False, False))
        for y0, y1 in ys:
            for a in (st, st + pw + mid):
                o = rect(a, y0, a + pw, y1)
                face(g, Q, [(*q, z - 0.009) for q in o], (0, 0, 1), col, 0.70)
                frustum(g, Q, a + 0.010, y0 + 0.010, a + pw - 0.010, y1 - 0.010, z - 0.009, z - 0.0015, 0.016, col, (0.75, 1.0))
    if back:                                  # its edges
        for a, b, out in (((0, 0), (0, h), (-1, 0, 0)), ((w, 0), (w, h), (1, 0, 0)), ((0, h), (w, h), (0, 1, 0)), ((0, 0), (w, 0), (0, -1, 0))):
            face(g, P, [(*a, d), (*b, d), (*b, d - t), (*a, d - t)], out, col, 0.85, uv=(1 if a[0] == b[0] else 0, 2))


def knob(g, P, x, y, d, sgn=1.0, col=S(0.62, 0.46, 0.20)):
    """A brass knob on its plate."""
    M = np.stack([P.x, P.n * sgn, -P.y * sgn], axis=1)
    lathe(g.mat("rez"), [(0.0, 0.0), (0.026, 0.0), (0.026, 0.003), (0.010, 0.006), (0.009, 0.022), (0.018, 0.027), (0.024, 0.037), (0.021, 0.048), (0.010, 0.054), (0.0, 0.055)], 12, worn(col, 0.1), P(x, y, d), M, close=False)


# ------------------------------------------------------------------ roofs

def shingles(g, P, seed=0, expo=0.128, tab=0.300, x0=0.0, x1=None, old=0.3, moss=0.15, b0=0.0, tone=S(0.86, 0.86, 0.86), mat="zsindely"):
    """Asphalt shingles up a slope, in rows of tabs. Pale: the game gives every roof its own colour."""
    x1 = P.W if x1 is None else x1
    rnd = np.random.default_rng(seed + 200)
    n = int(math.ceil((P.L - b0) / expo))
    e = (P.L - b0) / n
    m = max(1, int(round((x1 - x0) / tab)))
    f = (x1 - x0) / m
    g.mat(mat)
    s0 = len(g.f)                                 # the dark felt under them: no light comes through where two meet
    g.face([g.vert(P(a, b, -0.008), mul(tone, 0.12)) for a, b in rect(x0 + 0.01, b0, x1 - 0.01, P.L)], rect(x0, b0, x1, P.L))
    g.turn(s0, P.n)
    for j in range(n):
        off = f * (0.5 * (j % 2) + 0.17 * (j % 3))
        v = b0 + j * e
        for i in range(-1, m + 1):
            a0, a1 = max(x0, x0 + i * f + off), min(x1, x0 + (i + 1) * f + off)
            if a1 - a0 < 0.02:
                continue
            k = rnd.uniform(0.80, 1.10) * (0.86 if rnd.random() < 0.16 else 1.0)
            up = 0.013 + rnd.uniform(0, 0.004)
            curl = 0.010 * rnd.random() ** 6 * (1 + 2 * old)
            y0 = v - 0.012 + rnd.normal(0, 0.0018)
            g_ = 0.0035
            pts = [(a0 + g_, y0, up + curl * rnd.random()), (a1 - g_, y0, up + curl * rnd.random()), (a1 - g_, v + e + 0.012, 0.004), (a0 + g_, v + e + 0.012, 0.004)]
            am = (a0 + a1) / 2
            rain = smooth(0.0, 0.45, fbm((am * 2.1, v * 0.22, seed), 1.0, 11.0))           # dark streaks, from the ridge down
            green = moss * smooth(0.05, 0.5, fbm((am, v, seed), 1.1, 9.0) + 0.25 * (1 - 2 * v / P.L))
            c = mix(mul(tone, k * (1 - 0.30 * old * rain)), mul(MOSS, 1.5), green)
            u0, v0 = rnd.random(), rnd.random()
            top = [g.vert(P(*q), mul(c, 1.0 if t < 2 else 0.66)) for t, q in enumerate(pts)]
            g.face(top, [(u0 + q[0], v0 + q[1]) for q in pts])
            g.set[len(g.f) - 1] = True
            low = [g.vert(P(q[0], q[1], q[2] - 0.011), mul(c, 0.34)) for q in pts[:2]]
            rim = [g.vert(P(*q), mul(c, 0.55)) for q in pts[:2]]
            g.face((low[0], low[1], rim[1], rim[0]), [(u0 + a0, v0), (u0 + a1, v0), (u0 + a1, v0 + 0.011), (u0 + a0, v0 + 0.011)])
            g.set[len(g.f) - 1] = True


def caps(g, F, B, seed=0, expo=0.128, w=0.125, tone=S(0.86, 0.86, 0.86), mat="zsindely"):
    """The ridge, bent over with single tabs that lie one on the other."""
    rnd = np.random.default_rng(seed + 90)
    n = int(round(F.W / expo))
    e = F.W / n
    g.mat(mat)
    for i in range(n):
        a0, a1 = i * e, (i + 1) * e + 0.02
        k = rnd.uniform(0.80, 1.06)
        ys = (0.026, 0.018)                     # (its near end lies on the one before)
        pt = lambda a, s, d: (F(a, F.L - w, d) if s < 0 else B(B.W - a, B.L - w, d) if s > 0 else (F(a, F.L, d) + B(B.W - a, B.L, d)) / 2 + np.array([0, 0.008, 0]))
        rows = [[g.vert(pt(a, s, y), mul(tone, k * c)) for s in (-1, 0, 1)] for a, y, c in ((a0, ys[0], 1.0), (a1, ys[1], 0.85))]
        s0 = len(g.f)
        for q in range(2):
            g.face((rows[0][q], rows[1][q], rows[1][q + 1], rows[0][q + 1]), [(a0, q * w), (a1, q * w), (a1, (q + 1) * w), (a0, (q + 1) * w)])
        for q, P in ((0, F), (1, B)):
            r = [g.vert(pt(a0, s, y), mul(tone, 0.4)) for s, y in ((q - 1, 0.012), (q, 0.012), (q, ys[0]), (q - 1, ys[0]))]
            g.face(r, [(0, 0), (w, 0), (w, 0.01), (0, 0.01)])
            g.set[len(g.f) - 1] = True
        for t, P in ((s0, F), (s0 + 1, B)):
            q = np.array([g.v[z] for z in g.f[t]])
            nn = np.cross(q[1] - q[0], q[2] - q[1])
            if nn @ P.n < 0:
                g.f[t] = g.f[t][::-1]
                g.uv[t] = g.uv[t][::-1]
            g.set[t] = True
        for t in (s0 + 2, s0 + 3):
            q = np.array([g.v[z] for z in g.f[t]])
            if np.cross(q[1] - q[0], q[2] - q[1]) @ F.x > 0:
                g.f[t] = g.f[t][::-1]
                g.uv[t] = g.uv[t][::-1]


def tin(g, P, seed=0, wide=0.46, rust=0.4, tone=S(0.86, 0.86, 0.84), seam=0.024, rows=5):
    """Sheets of tin from the ridge to the eave, folded together into standing seams. Pale, for the game to paint;
    where the paint is off there is rust."""
    rnd = np.random.default_rng(seed + 30)
    n = int(round(P.W / wide))
    f = P.W / n
    g.mat("lemez")

    def c(p, k, b):
        r = rust * (smooth(0.05, 0.55, fbm(p, 1.0, seed + 4.0) + 0.35 * (1 - 1.6 * b / P.L)) + 0.35 * max(0.0, fbm((p[0] * 6, b * 0.5, seed), 1.0, 6.0)))
        q = mix(mul(tone, k * (0.93 + 0.10 * fbm(p, 2.0, seed))), S(0.42, 0.20, 0.10), min(0.92, 1.25 * r))
        return worn(q, 0.10 + 0.25 * r)
    for i in range(n):
        k = rnd.uniform(0.90, 1.05)
        a0, a1 = i * f, (i + 1) * f
        bs = [P.L * j / rows for j in range(rows + 1)]
        bs[0] = -0.045
        V = [[g.vert(P(a, b, 0.012 + 0.005 * math.sin(i * 2.3 + j * 1.9) * (q == 1)), mul(c(P(a, b), k, b), (0.72, 1.0, 0.72)[q])) for q, a in enumerate((a0 + 0.006, (a0 + a1) / 2, a1 - 0.006))] for j, b in enumerate(bs)]
        s0 = len(g.f)
        for j in range(rows):
            for q in range(2):
                g.face((V[j][q], V[j][q + 1], V[j + 1][q + 1], V[j + 1][q]), [(bs[j + y] + i * 0.31, a0 + (q + x) * f / 2) for x, y in ((0, 0), (1, 0), (1, 1), (0, 1))])
        e = [g.vert(P(a, -0.045, z), mul(c(P(a, 0), k, 0.0), 0.5)) for a, z in ((a0 + 0.006, -0.012), (a1 - 0.006, -0.012), (a1 - 0.006, 0.012), (a0 + 0.006, 0.012))]
        g.turn(s0, P.n)
        g.face(e, [(0, 0), (f, 0), (f, 0.02), (0, 0.02)])
        g.set[len(g.f) - 1] = True
    for i in range(n + 1):
        a = min(max(i * f, 0.008), P.W - 0.008)
        k = rnd.uniform(0.92, 1.06)
        prof = [(-0.009, 0.010), (-0.007, 0.010 + seam), (0.007, 0.010 + seam), (0.009, 0.010)]
        V = [[g.vert(P(a + x, b, z), mul(c(P(a, b), k, b), 0.80 if z < 0.02 else 1.06)) for x, z in prof] for b in [-0.045] + [P.L * j / 4 for j in range(1, 5)]]
        for j in range(4):
            for q in range(3):
                g.face((V[j][q], V[j + 1][q], V[j + 1][q + 1], V[j][q + 1])[::-1], [(0, 0), (0, 0.01), (1, 0.01), (1, 0)])
                g.set[len(g.f) - 1] = True
                nn = np.cross(np.array(g.v[g.f[-1][1]]) - g.v[g.f[-1][0]], np.array(g.v[g.f[-1][2]]) - g.v[g.f[-1][1]])
                want = P.n if q == 1 else P.x * (q - 1)
                if nn @ want < 0:
                    g.f[-1] = g.f[-1][::-1]


def tin_ridge(g, F, B, w=0.14, tone=S(0.80, 0.80, 0.78), rust=0.4, up=0.042):
    g.mat("lemez")
    n = 12
    c = lambda p: worn(mix(tone, S(0.42, 0.20, 0.10), rust * smooth(0.1, 0.6, fbm(p, 1.2, 3))), 0.15)
    for P, s in ((F, 1), (B, -1)):
        for i in range(n):
            a0, a1 = P.W * i / n - 0.01, P.W * (i + 1) / n + (0.01 if i == n - 1 else -0.01)
            face(g, P, [(a0, P.L - w, up - 0.012), (a1, P.L - w, up - 0.012), (a1, P.L, up), (a0, P.L, up)], (0, 0, 1), c)
            face(g, P, [(a0, P.L - w, 0.005), (a1, P.L - w, 0.005), (a1, P.L - w, up - 0.012), (a0, P.L - w, up - 0.012)], (0, -1, 0), c, 0.6)


class Below:
    """The underside of a slope, for whoever looks up at it: a runs the other way, d is measured down. d0: how far
    under the slope it lies."""
    def __init__(self, P, d0=0.0):
        self.P, self.d0 = P, d0
        self.x, self.y, self.n, self.W, self.L = -P.x, P.y, -P.n, P.W, P.L

    def __call__(self, a, b=0.0, d=0.0):
        return self.P(self.W - a, b, -self.d0 - d)


def eaves(g, F, B, col, drop=0.145, over=0.30, reach=0.54, t=0.022, lift=0.016, low=(True, True)):
    """The wood of a roof as one sees it from below: the boards along its lower edges and up its gables, the tails of
    its rafters, and the matchboarding between them. F, B its two slopes, reach how far up the walls stand, low: which of
    them have a free lower edge."""
    pale = lambda p: mul(col(p), 0.94)
    for P, s, free in ((F, 1, low[0]), (B, -1, low[1])):
        z1 = P(0, 0)[2]
        Q = Plane((0, 0, z1), (s, 0, 0))
        n = 16
        g.mat("fal")
        for i in range(n if free else 0):        # (the roof sags, and so do they)
            p, q = P(P.W * i / n, 0), P(P.W * (i + 1) / n, 0)
            lath(g, Q, (p[0] * s, p[1] - drop / 2 + lift), (q[0] * s, q[1] - drop / 2 + lift), drop, -0.002, t, col, 0.004, 9.0, (i == 0, i == n - 1))
        U = Below(P, 0.045)
        if free:
            beadboard(g, U, over - 0.01, 0.0, P.W - over + 0.01, reach, pale, 0.108, 0.008, seg=0.65, up=False)
        m = 17
        for i in range(m if free else 0):
            a = over + 0.05 + (P.W - 2 * over - 0.10) * i / (m - 1)
            lath(g.mat("fal"), U, (a, 0.004), (a, reach), 0.050, 0.0, 0.080, col, 0.0, 9.0, (False, False))
        for lo, hi in ((0.004, over), (P.W - over, P.W - 0.004)):
            beadboard(g, U, lo, 0.0, hi, P.L, pale, 0.100, 0.008, seg=0.7)
        g.mat("fal")
        for a, u in ((0.0, -1), (P.W, 1)):
            R = Plane(P(a, 0), P.y * u, P.n)      # standing on the edge of the roof, looking out over the gable
            lath(g, R, (-0.030 * u, lift - drop / 2), (P.L * u, lift - drop / 2), drop, -0.002, t, col, 0.004, 0.6, cut=(0.0, 0.0))


def brick_chimney(g, at, w, d, y0, y1, seed=0, pot=True):
    """Red brick with a stepped head, black round its mouth."""
    x, z = at
    soot = lambda p: 0.62 * smooth(y1 - 0.42, y1 + 0.10, p[1]) + 0.12 * max(0.0, fbm(p, 2, 4))

    def ring(W, D, lo, hi, s):
        for i, (o, u, L) in enumerate((((x - W / 2, 0, z + D / 2), (1, 0, 0), W), ((x + W / 2, 0, z + D / 2), (0, 0, -1), D), ((x + W / 2, 0, z - D / 2), (-1, 0, 0), W), ((x - W / 2, 0, z - D / 2), (0, 0, 1), D))):
            brickwork(g, Plane(o, u), 0.0, lo, L, hi, s + i, soot=soot)
    e = 0.067
    ring(w, d, y0, y1 - 4 * e, seed)
    for k, (o, lo, hi) in enumerate(((0.030, 4, 3), (0.058, 3, 1), (0.030, 1, 0))):
        ring(w + 2 * o, d + 2 * o, y1 - lo * e, y1 - hi * e, seed + 5 * k + 5)
    for o, y, up in ((0.030, y1 - 4 * e, -1), (0.058, y1 - 3 * e, -1), (0.058, y1 - e, 1), (0.030, y1, 1)):
        s0 = len(g.f)
        W, D = w / 2 + o + 0.004, d / 2 + o + 0.004
        q = [(x + a * W, y, z + b * D) for a, b in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
        g.mat("ko").face([g.vert(p, mul(MORTAR, 0.35 if up > 0 else 0.25)) for p in q], [(p[0], p[2]) for p in q])
        g.turn(s0, (0, up, 0))
    if pot:
        prof = [(0.098, 0.0), (0.098, 0.03), (0.085, 0.045), (0.080, 0.20), (0.094, 0.215), (0.094, 0.245), (0.074, 0.245), (0.068, 0.05)]
        lathe(g.mat("cserep"), prof, 16, lambda t, k, p: mul(mix(S(0.60, 0.33, 0.22), S(0.16, 0.13, 0.12), 0.25 + 0.5 * (k > 4)), 0.95), (x, y1, z), close=False)
        lathe(g.mat("black"), [(0.0, 0.06), (0.070, 0.06)], 16, DARK, (x, y1, z), close=False)


def flashing(g, at, w, d, slope, col=S(0.46, 0.47, 0.47)):
    """Tin where a chimney goes through the roof. slope(z): how high the roof is there."""
    x, z = at
    g.mat("lemez")
    W, D = w / 2 + 0.012, d / 2 + 0.012
    for sx in (-1, 1):
        s0 = len(g.f)
        q = [(x + sx * W, slope(z - D) - 0.03, z - D), (x + sx * W, slope(z + D) - 0.03, z + D), (x + sx * W, slope(z + D) + 0.10, z + D), (x + sx * W, slope(z - D) + 0.10, z - D)]
        g.face([g.vert(p, worn(col, 0.2)) for p in q], [(p[2], p[1]) for p in q])
        g.turn(s0, (sx, 0, 0))
    for sz in (-1, 1):
        s0 = len(g.f)
        y = slope(z + sz * D)
        q = [(x - W, y - 0.04, z + sz * D), (x + W, y - 0.04, z + sz * D), (x + W, y + 0.10, z + sz * D), (x - W, y + 0.10, z + sz * D)]
        g.face([g.vert(p, worn(col, 0.2)) for p in q], [(p[0], p[1]) for p in q])
        g.turn(s0, (0, 0, sz))


# ------------------------------------------------------------------ porches

def decking(g, x0, x1, z0, z1, y, col, w=0.088, mat="fal", nose=0.028, front=True):
    """A floor of narrow boards running out from the wall."""
    n = int(round((x1 - x0) / w))
    e = (x1 - x0) / n
    m = max(1, int(round((z1 - z0) / 0.5)))
    rnd = np.random.default_rng(n)
    g.mat(mat)
    for i in range(n):
        k, u0 = rnd.uniform(0.86, 1.06), rnd.random() * 2
        a, b = x0 + e * i + 0.0014, x0 + e * (i + 1) - 0.0014
        dy = rnd.normal(0, 0.0008)
        s0 = len(g.f)
        rows = [[g.vert((x, y + dy, z0 + (z1 - z0) * j / m), mul(_c(col, (x, y, z0 + (z1 - z0) * j / m)), k)) for x in (a, b)] for j in range(m + 1)]
        for j in range(m):
            g.face((rows[j][0], rows[j][1], rows[j + 1][1], rows[j + 1][0]), [(u0 + (z1 - z0) * (j + q) / m, x) for q, x in ((0, a), (0, b), (1, b), (1, a))])
        g.turn(s0, (0, 1, 0))
        if front:
            s0 = len(g.f)
            q = [(a, y + dy - nose, z1), (b, y + dy - nose, z1), (b, y + dy, z1), (a, y + dy, z1)]
            g.face([g.vert(p, mul(_c(col, p), k * 0.8)) for p in q], [(p[0], p[1]) for p in q])
            g.turn(s0, (0, 0, 1))
    s0 = len(g.f)                              # dark under the joints
    q = [(x0, y - 0.012, z0), (x1, y - 0.012, z0), (x1, y - 0.012, z1), (x0, y - 0.012, z1)]
    g.face([g.vert(p, DARK) for p in q], [(p[0], p[2]) for p in q])
    g.turn(s0, (0, 1, 0))


def railing(g, a, b, col, low=0.085, high=0.60, gap=0.098, w=0.026, flat=False, grip=0.075):
    """Two rails and square balusters from a to b (on the floor). flat: wide sawn slats in place of the balusters."""
    a, b = np.asarray(a, float), np.asarray(b, float)
    d = unit(b - a)
    side = np.cross(d, (0, 1, 0))
    L = float(np.linalg.norm(b - a))
    up = lambda y: np.array([0, y, 0])
    g.mat("fal")
    stick(g, a + up(low), b + up(low), 0.055, 0.040, side, col, 0.004, 0.6)
    stick(g, a + up(high), b + up(high), grip, 0.036, side, col, 0.008, 0.6)
    stick(g, a + up(high - 0.030), b + up(high - 0.030), 0.040, 0.026, side, col, 0.0, 0.8)
    n = max(1, int(round(L / gap)))
    for i in range(n):
        p = a + d * L * (i + 0.5) / n
        stick(g, p + up(low + 0.015), p + up(high - 0.035), (0.062 if flat else w), (0.018 if flat else w), d, col, 0.0, 9.0, (False, False))


def turned_post(g, x, z, y0, y1, col, w=0.105, rail=0.62):
    """A porch post off the lathe: square where the rail and the beam meet it, round and ringed between."""
    H = y1 - y0
    g.mat("fal")
    up = (1, 0, 0)
    stick(g, (x, y0, z), (x, y0 + rail + 0.06, z), w, w, up, col, 0.006, 0.4, (False, True))
    stick(g, (x, y1 - 0.30, z), (x, y1, z), w, w, up, col, 0.006, 0.4, (True, False))
    lo, hi = rail + 0.06, H - 0.30
    r = w / 2
    prof = [(r * 0.92, lo), (r * 1.0, lo + 0.016), (r * 0.62, lo + 0.034), (r * 0.92, lo + 0.060), (r * 0.92, lo + 0.075), (r * 0.58, lo + 0.098), (r * 0.80, lo + 0.17), (r * 0.86, lo + 0.26), (r * 0.66, hi - 0.13),
            (r * 0.58, hi - 0.080), (r * 0.88, hi - 0.062), (r * 0.88, hi - 0.046), (r * 0.58, hi - 0.026), (r * 0.98, hi - 0.010), (r * 0.92, hi)]
    lathe(g.mat("painted"), prof, 12, lambda t, k, p: _c(col, np.asarray(p) + (0, 0, 0)), (x, y0, z), close=False)


def fret(g, P, outline, d0, d1, col, holes=(), mat="fal"):
    """A piece sawn out of a board."""
    g.mat(mat)
    q, T = mesh2d(outline, list(holes), (), gap=0.01)
    for d, flip in ((d1, False), (d0, True)):
        ids = [g.vert(P(x, y, d), _c(col, P(x, y, d))) for x, y in q]
        s0 = len(g.f)
        for t in T:
            g.face([ids[i] for i in t], [(q[i][0], q[i][1]) for i in t])
        g.turn(s0, P.n * (-1 if flip else 1))
    for l, inside in [(outline, False)] + [(h, True) for h in holes]:
        c = np.mean(np.asarray(l, float), axis=0)
        n = len(l)
        s0 = len(g.f)
        for i in range(n):
            a, b = l[i], l[(i + 1) % n]
            g.face([g.vert(P(x, y, d), mul(_c(col, P(x, y, d)), 0.7)) for (x, y), d in ((a, d0), (b, d0), (b, d1), (a, d1))], [(0, 0), (0.05, 0), (0.05, 0.02), (0, 0.02)])
            e = np.array(b, float) - a
            nn = np.array([e[1], -e[0]])       # to the right of the way round: outwards when that goes anticlockwise
            if inside:
                nn = -nn if _area(l) > 0 else nn
            elif _area(l) < 0:
                nn = -nn
            g.turn(len(g.f) - 1, P.x * nn[0] + P.y * nn[1])


def _area(l):
    q = np.asarray(l, float)
    r = np.roll(q, -1, 0)
    return float((q[:, 0] * r[:, 1] - r[:, 0] * q[:, 1]).sum()) / 2


def fan_bracket(g, P, x, y, sgn, R, col, t=0.018):
    """The sawn quarter of a fan in the corner between a post and the beam: its rim and three spokes. (x, y) the
    corner, sgn the side it reaches to."""
    m = 9
    ang = np.linspace(0, math.pi / 2, m)
    c = lambda r, a: (x + sgn * r * math.cos(a), y - r * math.sin(a))
    ring = [c(R, a) for a in ang] + [c(R * 0.84, a) for a in ang[::-1]]
    if _area(ring) < 0:
        ring = ring[::-1]
    fret(g, P, ring, -t / 2, t / 2, col)
    for a in (0.42, math.pi / 4, math.pi / 2 - 0.42):
        for s in (-1, 1):
            Q = P if s > 0 else Plane(P(0, 0, 0), -P.x)
            k = 1 if s > 0 else -1
            p0, p1 = c(R * 0.10, a), c(R * 0.86, a)
            lath(g, Q, (p0[0] * k, p0[1]), (p1[0] * k, p1[1]), 0.020, 0.0, t / 2, col, 0.0, 9.0, (False, False))


def star(g, P, x, y, R, col, d=0.012, mat="painted_steel"):
    """A barn star: ten tin faces that meet in a point over its middle."""
    g.mat(mat)
    pts = [(x + (R if i % 2 == 0 else R * 0.42) * math.cos(TAU * i / 10 + math.pi / 2), y + (R if i % 2 == 0 else R * 0.42) * math.sin(TAU * i / 10 + math.pi / 2)) for i in range(10)]
    for i in range(10):
        a, b = pts[i], pts[(i + 1) % 10]
        face(g, P, [(*a, d), (*b, d), (x, y, d + R * 0.20)], (0, 0, 1), col, 1.0 if i % 2 else 0.80)
