"""Small modelling kit for the scripts in this folder: tubes, turned shapes, planks, wickerwork.

Everything is given in the game's axes (x right, y up, z towards you) in metres and turned to
Blender's when the object is made. Vertex colours are linear; S() turns the usual sRGB into them.
A fourth number, if given, is how whole the paint is there: shaders/gear.gdshader lets the bare
material through where it drops towards 0. Texture coordinates are in metres, u along the grain.
"""
import math

import bpy
import bmesh
import numpy as np
from mathutils import Vector, noise
from mathutils.geometry import delaunay_2d_cdt

TAU = math.tau


def S(r, g, b):
    """sRGB 0..1 -> linear."""
    return tuple(c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4 for c in (r, g, b))


def mul(c, k):
    return (c[0] * k, c[1] * k, c[2] * k) + tuple(c[3:])


def worn(c, w):
    """The colour with its paint worn by w (0..1)."""
    return (c[0], c[1], c[2], 1.0 - max(0.0, min(1.0, w)))


def mix(a, b, t):
    t = max(0.0, min(1.0, t))
    return tuple(x + (y - x) * t for x, y in zip(a, b))


def smooth(a, b, x):
    t = max(0.0, min(1.0, (x - a) / (b - a)))
    return t * t * (3 - 2 * t)


def fbm(p, scale=1.0, seed=0.0, octaves=3):
    """Soft noise, about -1..1."""
    v = Vector((p[0] * scale + seed * 7.13, p[1] * scale - seed * 3.7, p[2] * scale + seed * 1.9))
    return noise.fractal(v, 1.0, 2.0, octaves)


def unit(v):
    v = np.asarray(v, float)
    n = np.linalg.norm(v)
    return v / n if n > 1e-12 else v


class Geo:
    def __init__(self):
        self.v, self.c, self.f, self.m, self.uv = [], [], [], [], []
        self.mats, self.cur = [], 0
        self.set = {}                    # faces turned by hand: build() leaves them as they are

    def mat(self, name):
        if name not in self.mats:
            self.mats.append(name)
        self.cur = self.mats.index(name)
        return self

    def vert(self, p, col=(1.0, 1.0, 1.0)):
        self.v.append((float(p[0]), float(p[1]), float(p[2])))
        self.c.append((float(col[0]), float(col[1]), float(col[2]), float(col[3]) if len(col) > 3 else 1.0))
        return len(self.v) - 1

    def face(self, idx, uv=None):
        self.f.append(tuple(idx))
        self.m.append(self.cur)
        self.uv.append(uv)

    def paint(self, fn, start=0):
        """Runs every vertex colour from `start` on through fn(point, colour)."""
        for i in range(start, len(self.v)):
            c = fn(self.v[i], self.c[i])
            self.c[i] = (float(c[0]), float(c[1]), float(c[2]), float(c[3]) if len(c) > 3 else self.c[i][3])

    def move(self, M, t=(0, 0, 0), start=0):
        """Turns (3x3) and shifts the vertices from `start` on."""
        M = np.asarray(M, float)
        t = np.asarray(t, float)
        for i in range(start, len(self.v)):
            self.v[i] = tuple(M @ np.asarray(self.v[i]) + t)


    def turn(self, start, out, whole=False):
        """Makes the faces from `start` on look towards out (a direction, or fn(middle)) for good. whole: they
        already look the same way as their neighbours, so they are turned together, as most of them say."""
        look = []
        for i in range(start, len(self.f)):
            q = np.array([self.v[k] for k in self.f[i]])
            m = q.mean(0)
            n = np.zeros(3)
            for a, b in zip(q, np.roll(q, -1, 0)):
                n += np.cross(a - m, b - m)
            look.append(n @ np.asarray(out(m) if callable(out) else out, float))
        if whole:
            look = [sum(look)] * len(look)
        for i, k in zip(range(start, len(self.f)), look):
            if k < 0:
                self.f[i] = self.f[i][::-1]
                if self.uv[i] is not None:
                    self.uv[i] = self.uv[i][::-1]
            self.set[i] = True


def rot(axis, a):
    x, y, z = unit(axis)
    c, s = math.cos(a), math.sin(a)
    K = np.array([[0, -z, y], [z, 0, -x], [-y, x, 0]])
    return np.eye(3) + s * K + (1 - c) * (K @ K)


def spline(pts, n):
    """n points evenly spaced along a Catmull-Rom curve through pts."""
    P = np.asarray(pts, float)
    Q = np.vstack([2 * P[0] - P[1], P, 2 * P[-1] - P[-2]])
    out = []
    for i in range(len(P) - 1):
        a, b, c, d = Q[i], Q[i + 1], Q[i + 2], Q[i + 3]
        for t in np.linspace(0, 1, 24, endpoint=False):
            out.append(0.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t ** 3))
    out.append(P[-1])
    out = np.array(out)
    s = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(out, axis=0), axis=1))])
    q = np.linspace(0, s[-1], n)
    return np.stack([np.interp(q, s, out[:, k]) for k in range(out.shape[1])], axis=1)


def frames(P, closed=False, up=None):
    """Tangent, normal and side vectors along a line of points, without needless twist."""
    n = len(P)
    if closed:
        T = np.array([unit(P[(i + 1) % n] - P[i - 1]) for i in range(n)])
    else:
        T = np.array([unit(P[min(i + 1, n - 1)] - P[max(i - 1, 0)]) for i in range(n)])
    N = np.zeros_like(P)
    if up is not None:
        for i in range(n):
            u = np.asarray(up(i) if callable(up) else up, float)
            w = u - T[i] * (u @ T[i])
            N[i] = unit(w) if np.linalg.norm(w) > 1e-6 else (N[i - 1] if i else unit(np.cross(T[i], (1, 0.3, 0.2))))
    else:
        ref = np.array([0.0, 1.0, 0.0]) if abs(T[0][1]) < 0.9 else np.array([1.0, 0.0, 0.0])
        N[0] = unit(ref - T[0] * (ref @ T[0]))
        for i in range(1, n):
            w = N[i - 1] - T[i] * (N[i - 1] @ T[i])
            N[i] = unit(w)
        if closed:
            w = unit(N[-1] - T[0] * (N[-1] @ T[0]))
            a = math.atan2(np.cross(w, N[0]) @ T[0], w @ N[0])
            for i in range(n):
                N[i] = rot(T[i], a * i / n) @ N[i]
    B = np.cross(T, N)
    return T, N, B


def tube(g, pts, r, seg=8, col=(1, 1, 1), closed=False, caps="round", ry=None, up=None, square=0.0):
    """A tube along pts. r (across `up`'s side) and ry (along up) may be numbers or lists; col a
    colour or fn(i, k, p); square 0..1 pushes the round section towards a rectangle."""
    P = np.asarray(pts, float)
    n = len(P)
    R = np.full(n, float(r)) if np.isscalar(r) else np.asarray(r, float)
    RY = R if ry is None else (np.full(n, float(ry)) if np.isscalar(ry) else np.asarray(ry, float))
    T, N, B = frames(P, closed, up)
    rows = []

    def ring(i, p, k):
        row = []
        for j in range(seg):
            a = TAU * (j + 0.5) / seg
            ca, sa = math.cos(a), math.sin(a)
            if square > 0:
                m = max(abs(ca), abs(sa))
                q = 1 + (1 / m - 1) * square
                ca, sa = ca * q, sa * q
            q = p + B[i] * ca * R[i] * k + N[i] * sa * RY[i] * k
            row.append(g.vert(q, col(i, j, q) if callable(col) else col))
        return row

    if not closed and caps == "round":
        e = min(R[0], RY[0])
        rows.append(ring(0, P[0] - T[0] * e * 0.75, 0.55))
        rows.append(ring(0, P[0] - T[0] * e * 0.35, 0.87))
    for i in range(n):
        rows.append(ring(i, P[i], 1.0))
    if not closed and caps == "round":
        e = min(R[-1], RY[-1])
        rows.append(ring(n - 1, P[-1] + T[-1] * e * 0.35, 0.87))
        rows.append(ring(n - 1, P[-1] + T[-1] * e * 0.75, 0.55))
    m = len(rows)
    mid = [np.mean([g.v[q] for q in row], axis=0) for row in rows]
    s = [0.0]
    for i in range(1, m + 1):
        s.append(s[-1] + float(np.linalg.norm(mid[i % m] - mid[i - 1])))
    girth = TAU * float(np.mean((R + RY) * 0.5)) / seg
    u0, v0 = _shift(P[0])
    for i in range(m if closed else m - 1):
        a, b = rows[i], rows[(i + 1) % m]
        for j in range(seg):
            k = (j + 1) % seg
            g.face((a[j], a[k], b[k], b[j]), [(u0 + s[i], v0 + j * girth), (u0 + s[i], v0 + (j + 1) * girth),
                                             (u0 + s[i + 1], v0 + (j + 1) * girth), (u0 + s[i + 1], v0 + j * girth)])
    if not closed and caps:
        flat = [(u0 + math.cos(TAU * j / seg) * R[0] * 0.3, v0 + math.sin(TAU * j / seg) * R[0] * 0.3) for j in range(seg)]
        g.face(tuple(reversed(rows[0])), flat[::-1])
        g.face(tuple(rows[-1]), flat)
    return rows


def _shift(p):
    """A different patch of the texture for every piece."""
    h = math.sin(p[0] * 127.1 + p[1] * 311.7 + p[2] * 74.7) * 43758.5453
    k = math.sin(p[0] * 269.5 + p[1] * 183.3 + p[2] * 246.1) * 23421.631
    return h - math.floor(h), k - math.floor(k)


def lathe(g, prof, seg=32, col=(1, 1, 1), at=(0, 0, 0), M=None, sx=1.0, sz=1.0, rmod=None, uv=None, close=True):
    """Turns prof [(r, y), ...] round the y axis. close joins the last point to the first (a wall
    with thickness); points at r = 0 become a pole. rmod(theta, k) adds to the radius; uv(theta, k)
    gives texture coordinates."""
    M = np.eye(3) if M is None else np.asarray(M, float)
    at = np.asarray(at, float)
    rows = []
    if uv is None:
        pr = np.asarray(list(prof) + [prof[0]], float)
        s = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(pr, axis=0), axis=1))])
        rm = float(np.max(pr[:, 0])) * 0.8
        u0, v0 = _shift(at + pr[0][0] * 3.1 + pr[-2][1])

        def uv(th, k):
            return (u0 + float(s[k]), v0 + th * rm)
    for k, (r, y) in enumerate(prof):
        if r < 1e-7:
            p = M @ np.array([0, y, 0.0]) + at
            rows.append([g.vert(p, col(0.0, k, p) if callable(col) else col)] * seg)
            continue
        row = []
        for j in range(seg):
            t = TAU * j / seg
            q = r + (rmod(t, k) if rmod else 0.0)
            l = np.array([math.cos(t) * q * sx, y, math.sin(t) * q * sz])
            p = M @ l + at
            row.append(g.vert(p, col(t, k, l) if callable(col) else col))
        rows.append(row)
    n = len(prof)
    for k in range(n - 1 if not close else n):
        a, b = rows[k], rows[(k + 1) % n]
        k2 = k + 1
        for j in range(seg):
            i = (j + 1) % seg
            if a[j] == a[i] and b[j] == b[i]:
                continue
            t0, t1 = TAU * j / seg, TAU * (j + 1) / seg
            if a[j] == a[i]:
                g.face((a[j], b[j], b[i]), [uv((t0 + t1) / 2, k), uv(t0, k2), uv(t1, k2)] if uv else None)
            elif b[j] == b[i]:
                g.face((a[j], b[j], a[i]), [uv(t0, k), uv((t0 + t1) / 2, k2), uv(t1, k)] if uv else None)
            else:
                g.face((a[j], b[j], b[i], a[i]), [uv(t0, k), uv(t0, k2), uv(t1, k2), uv(t1, k)] if uv else None)
    return rows


def turned(g, a, b, prof, seg=16, col=(1, 1, 1)):
    """A turned piece between points a and b: prof [(t 0..1 along, radius), ...]."""
    a, b = np.asarray(a, float), np.asarray(b, float)
    L = np.linalg.norm(b - a)
    y = unit(b - a)
    x = unit(np.cross(y, (0, 0, 1) if abs(y[2]) < 0.9 else (1, 0, 0)))
    M = np.stack([x, y, np.cross(x, y)], axis=1)
    p = [(0.0, prof[0][0] * L)] + [(r, t * L) for t, r in prof] + [(0.0, prof[-1][0] * L)]
    return lathe(g, p, seg, col, a, M, close=False)


def rod(g, a, b, ra, rb=None, seg=12, col=(1, 1, 1), bev=None):
    rb = ra if rb is None else rb
    L = float(np.linalg.norm(np.asarray(b, float) - np.asarray(a, float)))
    e = min(0.003 if bev is None else bev, ra * 0.4, L * 0.25) / L
    return turned(g, a, b, [(0, ra - e * L), (e, ra), (1 - e, rb), (1, rb - e * L)], seg, col)


def box(g, c, size, bev=0.002, M=None, col=(1, 1, 1), taper=None):
    """A box with chamfered edges. taper(l) may move the local corner points."""
    M = np.eye(3) if M is None else np.asarray(M, float)
    c = np.asarray(c, float)
    h = np.asarray(size, float) * 0.5
    bev = min(bev, h.min() * 0.6)
    idx = {}
    for sx in (-1, 1):
        for sy in (-1, 1):
            for sz in (-1, 1):
                s = np.array([sx, sy, sz])
                for ax in range(3):
                    l = s * (h - bev)
                    l[ax] = s[ax] * h[ax]
                    if taper:
                        l = np.asarray(taper(l), float)
                    p = M @ l + c
                    idx[(sx, sy, sz, ax)] = g.vert(p, col(l, p) if callable(col) else col)
    for ax in range(3):
        u, v = (ax + 1) % 3, (ax + 2) % 3
        for s in (-1, 1):
            q = []
            for su, sv in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
                k = [0, 0, 0]
                k[ax], k[u], k[v] = s, su, sv
                q.append(idx[(k[0], k[1], k[2], ax)])
            g.face(q if s > 0 else q[::-1], _box_uv(g, q if s > 0 else q[::-1], c, M, h))
    for ax in range(3):                 # the edges running along ax
        u, v = (ax + 1) % 3, (ax + 2) % 3
        for su in (-1, 1):
            for sv in (-1, 1):
                def id_(sa, which):
                    k = [0, 0, 0]
                    k[ax], k[u], k[v] = sa, su, sv
                    return idx[(k[0], k[1], k[2], which)]
                q = [id_(-1, u), id_(1, u), id_(1, v), id_(-1, v)]
                q = q if su * sv < 0 else q[::-1]
                g.face(q, _box_uv(g, q, c, M, h))
    for sx in (-1, 1):
        for sy in (-1, 1):
            for sz in (-1, 1):
                q = [idx[(sx, sy, sz, a)] for a in range(3)]
                q = q if sx * sy * sz > 0 else q[::-1]
                g.face(q, _box_uv(g, q, c, M, h))


def _box_uv(g, q, c, M, h):
    """Flat texture coordinates for one face of a box, u along the box's longest side."""
    L = [M.T @ (np.asarray(g.v[i]) - c) for i in q]
    n = np.abs(np.cross(L[1] - L[0], L[2] - L[0]))
    ax = int(np.argmax(n))
    a, b = [i for i in np.argsort(-h) if i != ax]
    u0, v0 = _shift(c)
    return [(u0 + float(p[a]), v0 + float(p[b]) + 0.13 * ax) for p in L]


def board(g, a, b, w, t, side, col=(1, 1, 1), bev=0.0025, n=1, warp=0.0, seed=0.0, ends=0.72, wear=0.0):
    """A plank from a to b, w wide along `side`, t thick. n cross-cuts let it bend a little (warp);
    the sawn ends are darker. wear: how much of the paint is rubbed off along the edges."""
    a, b = np.asarray(a, float), np.asarray(b, float)
    d = unit(b - a)
    s = unit(np.asarray(side, float) - d * (np.asarray(side, float) @ d))
    u = np.cross(d, s)
    L = np.linalg.norm(b - a)
    m = min(0.012, L * 0.2)
    cuts = [0.0, bev / L, m / L] + [m / L + (1 - 2 * m / L) * i / (n + 1) for i in range(1, n + 1)] + [1 - m / L, 1 - bev / L, 1.0]
    hw, ht = w * 0.5, t * 0.5
    ins = min(0.008, hw * 0.35)
    inst = min(0.004, ht * 0.35)
    u0, v0 = _shift(a + b * 0.37)
    rows = []
    for ci, q in enumerate(cuts):
        end = ci in (0, len(cuts) - 1)
        edge = ci in (0, 1, len(cuts) - 2, len(cuts) - 1)
        e = bev * 0.8 if end else 0.0
        off = u * warp * math.sin(q * math.pi + seed) + s * warp * 0.6 * math.sin(q * 2.1 * math.pi + seed * 2)
        c = a + d * L * q + off
        X, Y = max(hw - e, hw * 0.55), max(ht - e, ht * 0.55)
        r = min(bev, X * 0.45, Y * 0.45)             # (of a slat 8 mm thick a bevel of 6 would turn the edge inside out)
        i, j = min(ins, (X - r) * 0.5), min(inst, (Y - r) * 0.5)
        ring = [(X, Y - r, 1), (X - r, Y, 1), (X - r - i, Y, 0), (-X + r + i, Y, 0), (-X + r, Y, 1), (-X, Y - r, 1),
                (-X, Y - r - j, 0), (-X, -Y + r + j, 0), (-X, -Y + r, 1), (-X + r, -Y, 1), (-X + r + i, -Y, 0),
                (X - r - i, -Y, 0), (X - r, -Y, 1), (X, -Y + r, 1), (X, -Y + r + j, 0), (X, Y - r - j, 0)]
        row = []
        for (x, y, ed) in ring:
            p = c + s * x + u * y
            k = col(q, x / hw, p) if callable(col) else col
            if wear > 0:
                nz = 0.5 + 0.5 * fbm(p, 16.0, seed)
                k = worn(k, wear * ((0.45 + 0.75 * nz) if (ed or edge) else 0.18 * nz))
            row.append(g.vert(p, mul(k, ends) if end else k))
        rows.append(row)
    N = len(rows[0])
    per = [0.0]
    for j in range(N):
        per.append(per[-1] + float(np.linalg.norm(np.asarray(g.v[rows[1][(j + 1) % N]]) - np.asarray(g.v[rows[1][j]]))))
    for i in range(len(rows) - 1):
        for j in range(N):
            k = (j + 1) % N
            g.face((rows[i][j], rows[i][k], rows[i + 1][k], rows[i + 1][j]),
                   [(u0 + cuts[i] * L, v0 + per[j]), (u0 + cuts[i] * L, v0 + per[j + 1]),
                    (u0 + cuts[i + 1] * L, v0 + per[j + 1]), (u0 + cuts[i + 1] * L, v0 + per[j])])
    # end faces get their own vertices so the end grain stays dark up to the edge
    for r, flip in ((rows[0], True), (rows[-1], False)):
        q = [g.vert(g.v[i], mul(g.c[i], 0.8)) for i in r]
        uv = [(u0 + float((np.asarray(g.v[i]) - a) @ s) * 0.15, v0 + float((np.asarray(g.v[i]) - a) @ u)) for i in q]
        g.face(q[::-1] if flip else q, uv[::-1] if flip else uv)


def on_board(a, b, w, t, side, x, z, lift=0.0, n=1, warp=0.0, seed=0.0, out=1):
    """A point on the broad face of the plank board() makes with the same numbers: x across it, z
    along it from its middle (both in metres), lift over the face on the side `out` (1 or -1)."""
    a, b = np.asarray(a, float), np.asarray(b, float)
    d = unit(b - a)
    s = unit(np.asarray(side, float) - d * (np.asarray(side, float) @ d))
    u = np.cross(d, s)
    L = np.linalg.norm(b - a)
    m = min(0.012, L * 0.2)
    cuts = [m / L] + [m / L + (1 - 2 * m / L) * i / (n + 1) for i in range(1, n + 1)] + [1 - m / L]
    q = 0.5 + z / L

    def bend(q):
        return u * warp * math.sin(q * math.pi + seed) + s * warp * 0.6 * math.sin(q * 2.1 * math.pi + seed * 2)
    i = min(max(sum(1 for c in cuts if c <= q) - 1, 0), len(cuts) - 2)
    k = (q - cuts[i]) / (cuts[i + 1] - cuts[i])
    return a + d * L * q + bend(cuts[i]) * (1 - k) + bend(cuts[i + 1]) * k + s * x + u * out * (t * 0.5 + lift)


# ------------------------------------------------------------------ sheets cut from a flat outline

def rrect(cx, cy, w, h, r, n=6):
    """A rectangle with rounded corners, anticlockwise."""
    r = min(r, w * 0.5, h * 0.5)
    out = []
    for k, (sx, sy) in enumerate(((1, 1), (-1, 1), (-1, -1), (1, -1))):
        for i in range(n + 1):
            a = math.pi / 2 * (k + i / n)
            out.append((cx + sx * (w * 0.5 - r) + math.cos(a) * r, cy + sy * (h * 0.5 - r) + math.sin(a) * r))
    return out


def inside(q, poly):
    """Which of the points q (n, 2) lie inside a closed outline."""
    q, P = np.asarray(q, float), np.asarray(poly, float)
    x, y = q[:, :1], q[:, 1:]
    x0, y0 = P[:, 0], P[:, 1]
    x1, y1 = np.roll(x0, -1), np.roll(y0, -1)
    with np.errstate(divide="ignore", invalid="ignore"):
        hit = ((y0 > y) != (y1 > y)) & (x < (x1 - x0) * (y - y0) / (y1 - y0) + x0)
    return hit.sum(1) % 2 == 1


def edge_dist(q, poly, closed=True):
    """How far the points q (n, 2) are from an outline."""
    q, A = np.asarray(q, float), np.asarray(poly, float)
    B = np.roll(A, -1, 0)
    if not closed:
        A, B = A[:-1], B[:-1]
    d = B - A
    L = np.maximum((d * d).sum(1), 1e-18)
    t = np.clip(((q[:, None] - A) * d).sum(2) / L, 0, 1)
    return np.linalg.norm(q[:, None] - A - d * t[..., None], axis=2).min(1)


def mesh2d(outline, holes=(), pts=(), lines=(), gap=0.012):
    """Triangles filling a flat outline round its holes, through the extra points that keep gap clear
    of the edges, with edges along the extra lines. Returns points (n, 2) and triangles (m, 3)."""
    V, E = [], []

    def chain(q, closed):
        s, m = len(V), len(q)
        V.extend(Vector((float(a), float(b))) for a, b in q)
        E.extend((s + i, s + (i + 1) % m) for i in range(m if closed else m - 1))
    chain(outline, True)
    for h in holes:
        chain(h, True)
    for l in lines:
        chain(l, False)
    if len(pts):
        q = np.asarray(pts, float)
        ok = inside(q, outline) & (edge_dist(q, outline) > gap)
        for h in holes:
            ok &= ~inside(q, h) & (edge_dist(q, h) > gap)
        V.extend(Vector((float(a), float(b))) for a, b in q[ok])
    v, _, f = delaunay_2d_cdt(V, E, [], 0, 1e-6)[:3]
    P = np.array([(q[0], q[1]) for q in v])
    T = np.array([t for t in f if len(t) == 3])
    c = P[T].mean(1)
    keep = inside(c, outline)
    for h in holes:
        keep &= ~inside(c, h)
    a, b = P[T[:, 1]] - P[T[:, 0]], P[T[:, 2]] - P[T[:, 0]]
    area = a[:, 0] * b[:, 1] - a[:, 1] * b[:, 0]
    keep &= np.abs(area) > 1e-9
    T, area = T[keep], area[keep]
    T[area < 0] = T[area < 0][:, ::-1]
    used, inv = np.unique(T, return_inverse=True)
    return P[used], inv.reshape(-1, 3)


def lay(g, mesh, fn, col=(1, 1, 1), uv=None, flip=False):
    """Puts a mesh2d into space: fn(x, y) the place of a point, col a colour or fn(p, x, y), uv(x, y,
    cx, cy) texture coordinates of a corner (c = the triangle's middle). Returns the vertex numbers."""
    P, T = mesh
    ids = []
    for x, y in P:
        p = fn(float(x), float(y))
        ids.append(g.vert(p, col(p, float(x), float(y)) if callable(col) else col))
    for t in T:
        t = t[::-1] if flip else t
        cx, cy = P[t].mean(0)
        g.face([ids[i] for i in t], [uv(float(P[i][0]), float(P[i][1]), float(cx), float(cy)) if uv else (float(P[i][0]), float(P[i][1])) for i in t])
    return ids


def loft(g, loops, col=(1, 1, 1), closed=True, caps=(False, False), uv=None, flip=False):
    """Skins a row of outlines with the same number of points. col a colour or fn(p, loop, k)."""
    rows = [[g.vert(p, col(p, i, k) if callable(col) else col) for k, p in enumerate(l)] for i, l in enumerate(loops)]
    m = len(rows[0])
    s = [0.0]
    for a, b in zip(loops, loops[1:]):
        s.append(s[-1] + float(np.mean(np.linalg.norm(np.asarray(b, float) - np.asarray(a, float), axis=1))))
    big = np.asarray(max(loops, key=lambda l: np.linalg.norm(np.ptp(np.asarray(l, float), axis=0))), float)
    t = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(np.vstack([big, big[:1]]), axis=0), axis=1))])
    u0, v0 = _shift(loops[0][0])
    for i in range(len(rows) - 1):
        for k in range(m if closed else m - 1):
            j = (k + 1) % m
            q = (rows[i][k], rows[i][j], rows[i + 1][j], rows[i + 1][k])
            w = [(u0 + s[i], v0 + t[k]), (u0 + s[i], v0 + t[k + 1]), (u0 + s[i + 1], v0 + t[k + 1]), (u0 + s[i + 1], v0 + t[k])]
            if uv:
                w = [uv(i, k), uv(i, k + 1), uv(i + 1, k + 1), uv(i + 1, k)]
            g.face(q[::-1] if flip else q, w[::-1] if flip else w)
    for e, on in ((0, caps[0]), (-1, caps[1])):
        if on:
            c = np.mean(np.asarray(loops[e], float), axis=0)
            i = g.vert(c, col(c, e % len(loops), 0) if callable(col) else col)
            for k in range(m):
                q = (rows[e][(k + 1) % m], rows[e][k], i) if e == 0 else (rows[e][k], rows[e][(k + 1) % m], i)
                w = [(u0 + float(np.asarray(g.v[a])[0]), v0 + float(np.asarray(g.v[a])[2])) for a in q]
                g.face(q[::-1] if flip else q, w[::-1] if flip else w)
    return rows


def screw(g, p, n, r=0.005, col=(1, 1, 1)):
    """A round-headed bolt or rivet on a surface."""
    n = unit(n)
    p = np.asarray(p, float)
    turned(g, p - n * r * 0.3, p + n * r * 0.55, [(0.0, r), (0.45, r), (0.8, r * 0.72), (1.0, r * 0.3)], 10, col)


def outward(bm, leave=()):
    """Blender turns each connected piece by its outermost face, which goes wrong for thin planks and for ends that
    have points of their own (a board's sawn ends). Here faces also hang together where their points are at the
    same place; a closed piece is turned by its volume, an open one only if it plainly looks inwards."""
    faces = [f for i, f in enumerate(bm.faces) if i not in leave]
    if not faces:
        return
    at = {}
    ids = [[at.setdefault((round(v.co.x * 2e4), round(v.co.y * 2e4), round(v.co.z * 2e4)), len(at)) for v in f.verts] for f in faces]
    edges = {}
    for i, l in enumerate(ids):
        for a, b in zip(l, l[1:] + l[:1]):
            if a != b:
                edges.setdefault((min(a, b), max(a, b)), []).append((i, a < b))
    near = [[] for _ in faces]
    rim = [0] * len(faces)
    for l in edges.values():
        if len(l) == 2 and l[0][0] != l[1][0]:
            same = l[0][1] == l[1][1]                 # both run the same way along it: one looks the wrong way
            near[l[0][0]].append((l[1][0], same))
            near[l[1][0]].append((l[0][0], same))
        elif len(l) == 1:
            rim[l[0][0]] += 1
    turn = [None] * len(faces)
    for i0 in range(len(faces)):
        if turn[i0] is not None:
            continue
        turn[i0] = False
        piece, todo = [i0], [i0]
        while todo:
            i = todo.pop()
            for j, same in near[i]:
                if turn[j] is None:
                    turn[j] = turn[i] != same
                    piece.append(j)
                    todo.append(j)
        mids = np.array([f.calc_center_median() for f in (faces[i] for i in piece)])
        size = np.array([faces[i].calc_area() for i in piece])
        nrm = np.array([faces[i].normal for i in piece]) * np.where([turn[i] for i in piece], -1.0, 1.0)[:, None]
        c = (mids * size[:, None]).sum(0) / max(size.sum(), 1e-12)
        out = float((((mids - c) * nrm).sum(1) * size).sum())
        far = float((np.linalg.norm(mids - c, axis=1) * size).sum())
        closed = not any(rim[i] for i in piece)
        if (closed and out < 0) or (not closed and out < -0.12 * far):
            for i in piece:
                turn[i] = not turn[i]
        elif not closed and sum(size[k] for k, i in enumerate(piece) if turn[i]) > size.sum() * 0.5:
            # a sheet: which side is the right one cannot be told from here, most of it stays as it is
            for i in piece:
                turn[i] = not turn[i]
    for f, t in zip(faces, turn):
        if t:
            f.normal_flip()


def right_way(g):
    """Turns every closed piece (a tube, a rod, a button) that looks inwards; sheets stay as they are, and so do
    faces turned by hand. Returns how many pieces were turned."""
    top = np.arange(len(g.v))

    def root(i):
        while top[i] != i:
            top[i] = top[top[i]]
            i = top[i]
        return i
    for f in g.f:
        a = root(f[0])
        for i in f[1:]:
            b = root(i)
            if a != b:
                top[b] = a
    pieces = {}
    for i, f in enumerate(g.f):
        pieces.setdefault(root(f[0]), []).append(i)
    V = np.asarray(g.v, float)
    n = 0
    for fs in pieces.values():
        if any(i in g.set for i in fs):
            continue
        runs = {}
        for i in fs:
            f = g.f[i]
            for a, b in zip(f, f[1:] + f[:1]):
                runs[(a, b)] = runs.get((a, b), 0) + 1
        if any(k != 1 or runs.get((b, a), 0) != 1 for (a, b), k in runs.items() if a != b):
            continue                          # open, or its faces do not agree with each other
        c = V[g.f[fs[0]][0]]
        vol = 0.0
        for i in fs:
            q = V[list(g.f[i])] - c
            for k in range(1, len(q) - 1):
                vol += q[0] @ np.cross(q[k], q[k + 1])
        if vol < 0:
            n += 1
            for i in fs:
                g.f[i] = g.f[i][::-1]
                if g.uv[i] is not None:
                    g.uv[i] = g.uv[i][::-1]
    return n


def build(name, g, smooth_angle=50.0, weighted=True, origin=(0, 0, 0), recalc=True, merge=0.0):
    me = bpy.data.meshes.new(name)
    o = origin
    me.from_pydata([(x - o[0], -(z - o[2]), y - o[1]) for x, y, z in g.v], [], g.f)
    col = me.color_attributes.new(name="Col", type='FLOAT_COLOR', domain='POINT')
    col.data.foreach_set("color", np.asarray(g.c, np.float32).ravel())
    me.color_attributes.active_color = col
    for i, m in enumerate(g.mats or ["prop"]):
        me.materials.append(bpy.data.materials.get(m) or bpy.data.materials.new(m))
    me.polygons.foreach_set("material_index", np.asarray(g.m, np.int32))
    me.polygons.foreach_set("use_smooth", np.ones(len(me.polygons), bool))
    if any(u is not None for u in g.uv):
        uvl = me.uv_layers.new(name="UVMap")
        k = 0
        for u, f in zip(g.uv, g.f):
            for j in range(len(f)):
                uvl.data[k].uv = u[j] if u is not None else (0.0, 0.0)
                k += 1
    if recalc or merge > 0:
        bm = bmesh.new()
        bm.from_mesh(me)
        if recalc:
            bmesh.ops.recalc_face_normals(bm, faces=[f for i, f in enumerate(bm.faces) if i not in g.set] if g.set else bm.faces)
            outward(bm, g.set)
        if merge > 0:
            bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=merge)
        bm.to_mesh(me)
        bm.free()
    me.use_auto_smooth = True
    me.auto_smooth_angle = math.radians(smooth_angle)
    me.update()
    ob = bpy.data.objects.new(name, me)
    ob.location = (o[0], -o[2], o[1])
    bpy.context.scene.collection.objects.link(ob)
    if weighted:
        mod = ob.modifiers.new("wn", 'WEIGHTED_NORMAL')
        mod.keep_sharp = True
    return ob


def tris(ob):
    return sum(len(p.vertices) - 2 for p in ob.data.polygons)


def bake_ao(group, strength=0.8, samples=48, dist=0.12, floor=0.3, others=()):
    """Darkens the vertex colours in the hollows of a group of objects that belong together; others
    only cast their shade on them."""
    sc = bpy.context.scene
    sc.render.engine = 'CYCLES'
    sc.cycles.device = 'CPU'
    sc.cycles.samples = samples
    sc.render.bake.target = 'VERTEX_COLORS'
    if sc.world is None:
        sc.world = bpy.data.worlds.new("w")
    sc.world.light_settings.distance = dist
    hidden = [(o, o.hide_render) for o in bpy.data.objects]
    for o in bpy.data.objects:
        o.hide_render = o not in group and o not in others
    for ob in group:
        me = ob.data
        ao = me.color_attributes.new(name="AO", type='FLOAT_COLOR', domain='POINT')
        me.color_attributes.active_color = ao
        bpy.ops.object.select_all(action='DESELECT')
        ob.select_set(True)
        bpy.context.view_layer.objects.active = ob
        bpy.ops.object.bake(type='AO')
        n = len(me.vertices)
        a = np.empty(n * 4, np.float32)
        ao.data.foreach_get("color", a)
        c = np.empty(n * 4, np.float32)
        col = me.color_attributes["Col"]
        col.data.foreach_get("color", c)
        k = np.clip(a.reshape(-1, 4)[:, :1], 0, 1)
        k = floor + (1 - floor) * k
        c = c.reshape(-1, 4)
        c[:, :3] *= 1 - strength * (1 - k)
        col.data.foreach_set("color", c.ravel())
        me.color_attributes.remove(ao)
        me.color_attributes.active_color = me.color_attributes["Col"]
    for o, h in hidden:
        o.hide_render = h


def export(path, objects=None):
    # the exporter cannot apply modifiers and keep blend shapes too, so the modifiers go in first
    for o in objects or bpy.context.scene.objects:
        if o.type == 'MESH' and o.modifiers and not o.data.shape_keys:
            bpy.context.view_layer.objects.active = o
            for m in list(o.modifiers):
                bpy.ops.object.modifier_apply(modifier=m.name)
    bpy.ops.object.select_all(action='DESELECT')
    for o in objects or bpy.context.scene.objects:
        if o.type in ('MESH', 'EMPTY'):
            o.select_set(True)
    bpy.ops.export_scene.gltf(filepath=path, export_format='GLB', use_selection=True, export_apply=False,
                              export_yup=True, export_materials='EXPORT', export_colors=True, export_animations=False,
                              export_morph=True, export_morph_normal=True)
