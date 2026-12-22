"""The big fibreglass snail on the roof of the buyer's van, from the first float of the '87 festival:
flat cap, moustache, knitted scarf, a picker's headlamp, and a lamp inside that shines through him.
Shape: oriascsiga_alak.py; paint: tools/oriascsiga_kep.py. All of it wears one material, "vilagit";
vertex alpha says how much of the lamp comes through on top of what the picture says."""
import math

import numpy as np

import oriascsiga_alak as oa
from oriascsiga_alak import CAP_AT, CAP_TILT, EYE_R, EYES, body_point, shell_point, spine
from shapes import S, TAU, Geo, box, build, fbm, lathe, mesh2d, mix, mul, rod, rot, rrect, screw, spline, tube, unit


def sheet(g, P, area, U, V, mid=None, thru=1.0, tint=(1, 1, 1), out=None):
    """A grid of points P (n, m, 3) with its place U, V (0..1) in an area of the picture. mid: a point
    inside for every row, or out: a direction, to tell which way it faces."""
    P = np.asarray(P, float)
    n, m = P.shape[:2]
    U, V = np.broadcast_to(np.asarray(U, float), (n, m)), np.broadcast_to(np.asarray(V, float), (n, m))
    tu, tv = oa.uv(area, U, V)
    T = np.broadcast_to(np.asarray(thru, float), (n, m))
    g.mat("vilagit")
    ids = [[g.vert(P[i, j], (*(tint(P[i, j]) if callable(tint) else tint)[:3], float(T[i, j]))) for j in range(m)] for i in range(n)]
    a, b, c, d = P[:-1, :-1], P[1:, :-1], P[1:, 1:], P[:-1, 1:]
    N = np.cross(c - a, d - b)
    C = (a + b + c + d) / 4
    if mid is not None:
        M = np.asarray(mid, float)
        M = np.broadcast_to(M if M.ndim == 1 else ((M[:-1] + M[1:]) / 2)[:, None], C.shape)
        w = np.sum(N * (C - M), -1)
    else:
        w = np.sum(N * np.asarray(out, float), -1)
    flip = np.sum(w) < 0
    for i in range(n - 1):
        for j in range(m - 1):
            q = [(i, j), (i + 1, j), (i + 1, j + 1), (i, j + 1)]
            q = q[::-1] if flip else q
            g.face([ids[x][y] for x, y in q], [(float(tu[x, y]), float(tv[x, y])) for x, y in q])
            g.set[len(g.f) - 1] = True
    return ids


def plain(g, fn, col, thru=0.0, start=None):
    """What has only a colour of its own: fn(g) with every corner put on the picture's white patch."""
    f0, v0 = len(g.f), len(g.v)
    fn(g)
    w = oa.uv("white", 0.5, 0.5)
    for i in range(f0, len(g.f)):
        g.uv[i] = [(float(w[0]), float(w[1]))] * len(g.f[i])
    g.paint(lambda p, c: (*c[:3], thru), v0)


def ring(P, U=None):
    return np.concatenate([P, P[:, :1]], 1)


def around(path, R, RY, seg, up, turn=0.0):
    """Points of a tube along path (n, 3): R across, RY towards up."""
    P = np.asarray(path, float)
    T = np.gradient(P, axis=0)
    T /= np.linalg.norm(T, axis=1, keepdims=True)
    out = []
    for i in range(len(P)):
        u = np.asarray(up(i) if callable(up) else up, float)
        n = unit(u - T[i] * (u @ T[i]))
        b = np.cross(T[i], n)
        a = np.linspace(0, TAU, seg + 1) + turn
        out.append(P[i] + b * np.cos(a)[:, None] * (R[i] if np.ndim(R) else R) + n * np.sin(a)[:, None] * (RY[i] if np.ndim(RY) else RY))
    return np.array(out)


# ------------------------------------------------------------------ the shell and the body

LIFT = np.array([0.0, oa.LIFT, 0.0])


def shell(g):
    seg = 36
    u = np.concatenate([np.linspace(0, 0.45, 46)[:-1], np.linspace(0.45, 1.0, 116)])
    a = np.linspace(0, TAU, seg + 1)
    P = shell_point(u[:, None], a[None]) + LIFT
    mid = (shell_point(u, 0.0) + shell_point(u, math.pi)) / 2 + LIFT
    sheet(g, P, "shell", oa.along(u)[:, None], a[None] / TAU, mid)
    # the lip rolls over and back inside
    rows = [P[-1]] + [shell_point(np.ones(seg + 1), a, k, o) + LIFT for k, o in ((1.055, 0.010), (1.085, 0.004), (1.090, -0.010))][:0]
    q = [(1.0, 0.0), (1.045, 0.016), (1.030, 0.026), (0.985, 0.022), (0.950, -0.010), (0.915, -0.080), (0.88, -0.20)]
    R = np.array([shell_point(np.ones(seg + 1), a, k, o) + LIFT for k, o in q])
    c = np.mean(R[0][:-1], axis=0)
    lipu = np.array([0.9985, 0.9988, 0.9992, 0.9996, 1.0, 1.0, 1.0])
    n0 = len(g.f)
    sheet(g, R[:4], "shell", lipu[:4, None], a[None] / TAU, c + np.array([0, 0.05, 0]), 0.9)
    sheet(g, R[3:], "flesh", np.linspace(0.1, 0.9, 4)[:, None], a[None] / TAU, out=(0, 0, 0.0001), thru=0.6, tint=S(0.86, 0.70, 0.58))
    for i in range(n0 + 3 * seg, len(g.f)):           # its inside faces the middle
        q = np.array([g.v[k] for k in g.f[i]])
        nn = np.cross(q[2] - q[0], q[3] - q[1])
        if nn @ (c - q.mean(0)) < 0:
            g.f[i], g.uv[i] = g.f[i][::-1], g.uv[i][::-1]
    return R[0][:-1], c


def body(g, lip, lipc):
    n, seg = 118, 44
    s = np.concatenate([np.linspace(0, 0.62, 58)[:-1], np.linspace(0.62, 1.0, n - 57)])
    a = np.linspace(0, TAU, seg + 1)
    P = body_point(s[:, None], a[None])
    x, y, *_ = spine(s)
    mid = np.stack([x, y, 0 * x], -1)
    sheet(g, P, "skin", s[:, None], a[None] / TAU, mid)
    # the collar that fills the shell's mouth, and what joins it to the foot
    out = np.array([0.0, -1.0, 0.0])
    m = len(lip)
    q = np.concatenate([lip, lip[:1]])
    rows = np.array([lipc + (q - lipc) * k + out * o * oa.D for k, o in ((0.84, -0.040), (0.935, -0.006), (0.90, 0.020), (0.72, 0.040), (0.40, 0.055), (0.05, 0.060))])
    fold = np.linspace(0, TAU, m + 1)
    rows[1:4] += (np.sin(fold * 11) * 0.0045)[None, :, None] * out
    sheet(g, rows, "flesh", (fold / TAU * 3 % 1.0)[None] * 0 + (np.abs((fold / TAU * 4) % 2 - 1))[None], np.linspace(0.05, 0.95, 6)[:, None], out=out, thru=0.95)
    root = np.array([lipc[0] - 0.02, 0.0, lipc[2] * 0.55])
    hh = (lipc[1] + 0.02) / 2
    th, ph = np.linspace(0, math.pi, 13), np.linspace(0, TAU, 27)
    E = root + np.array([0, hh, 0]) + np.stack([np.sin(th)[:, None] * np.cos(ph)[None] * 0.235, np.cos(th)[:, None] * np.ones_like(ph)[None] * hh, np.sin(th)[:, None] * np.sin(ph)[None] * 0.150], -1)
    sheet(g, E, "flesh", np.abs((ph / TAU * 4) % 2 - 1)[None], th[:, None] / math.pi, root + np.array([0, hh, 0]), 0.9)


# ------------------------------------------------------------------ the head

LOWER = 0.66                                    # how far below its middle the lower lid crosses the eye


def cap_local(a, q):
    """The cap's cloth: a round it (0 the front), q from the button (0) to the band (1)."""
    a, q = np.broadcast_arrays(np.asarray(a, float), np.asarray(q, float))
    c, s = np.cos(a), np.sin(a)
    rr = np.interp(q, [0, 0.25, 0.50, 0.66, 0.78, 0.88, 0.95, 1.0], [0, 0.36, 0.73, 0.94, 1.0, 0.95, 0.80, 0.0])
    k = np.interp(q, [0, 0.78, 0.88, 0.95, 1.0], [0, 0, 0.12, 0.45, 1.0])
    y = np.interp(q, [0, 0.25, 0.50, 0.66, 0.78, 0.88, 0.95, 1.0], [0.134, 0.133, 0.120, 0.094, 0.060, 0.026, 0.008, -0.004])
    wide = 1 / np.sqrt((c / 0.232) ** 2 + (s / 0.206) ** 2)
    band = 1 / np.sqrt((c / 0.168) ** 2 + (s / 0.144) ** 2)
    r = np.where(q < 1.0, wide * rr * (1 - k) + band * k, band)
    seam = np.abs(((a / TAU + 2.0) * 8) % 1 - 0.5) / 8 * TAU * np.maximum(r, 0.02)          # the gores' seams pull in
    bulge = np.sin(np.clip(q, 0, 1) * math.pi) ** 0.7
    r = r * (1 - 0.020 * np.exp(-(seam / 0.016) ** 2) * bulge)
    folds = (np.sin(a * 9 + 1.3 * np.sin(a * 2)) * 0.6 + np.sin(a * 5 + 2.0) * 0.5) * np.exp(-((q - 0.86) / 0.10) ** 2)
    r = r + 0.0060 * folds
    front = np.clip(c, 0, 1) ** 1.5
    x, z = r * c, r * s
    lean = np.interp(q, [0, 0.5, 0.8, 1.0], [1.0, 1.0, 0.8, 0.0])
    x = x + 0.036 * lean + 0.030 * front * np.exp(-((q - 0.80) / 0.14) ** 2)
    y = y - 0.066 * front * np.interp(q, [0, 0.3, 0.6, 0.8, 0.95, 1.0], [0.0, 0.25, 0.75, 0.94, 0.45, 0.0]) + 0.010 * np.clip(-c, 0, 1) * lean + 0.004 * folds
    return np.stack([x, y, z], -1)


CAP_M = rot((1, 0, 0), CAP_TILT[0]) @ rot((0, 0, 1), CAP_TILT[1])


def cap_point(a, q):
    return cap_local(a, q) @ CAP_M.T + CAP_AT


def cap(g):
    seg = 64
    a = np.linspace(0, TAU, seg + 1)
    q = np.array([0.0, 0.08, 0.18, 0.30, 0.42, 0.53, 0.62, 0.70, 0.77, 0.83, 0.88, 0.92, 0.96, 1.0])
    P = cap_point(a[None], q[:, None])
    sheet(g, P, "cap", 0.5 + 0.5 * q[:, None] * np.cos(a)[None], 0.5 + 0.5 * q[:, None] * np.sin(a)[None], CAP_AT + (0, 0.03, 0), 0.0)
    # the band under it, and the button on top in the same cloth
    B = cap_point(a[None], np.array([[1.0]]))[0]
    dn = CAP_M @ np.array([0, -1.0, 0])
    R = np.array([B + dn * 0.0, B * 1.0 + (B - CAP_AT) * 0.045 + dn * 0.006, B + (B - CAP_AT) * 0.045 + dn * 0.022, B + dn * 0.028])
    sheet(g, R, "leather", (a / TAU * 3 % 1.0)[None] * 0 + np.abs((a / TAU * 6) % 2 - 1)[None], np.array([0.95, 0.8, 0.2, 0.05])[:, None], CAP_AT, 0.0)
    t = cap_point(0.0, 0.0)
    pr = [(0.0, 0.017), (0.012, 0.016), (0.0205, 0.010), (0.022, 0.003), (0.016, -0.004)]
    D = np.array([[t + CAP_M @ np.array([math.cos(b) * r, y, math.sin(b) * r]) for b in np.linspace(0, TAU, 17)] for r, y in pr])
    sheet(g, D, "cap", 0.5 + np.linspace(0, 0.06, 5)[:, None] * np.cos(np.linspace(0, TAU, 17))[None] + 0.16, 0.5 + np.linspace(0, 0.06, 5)[:, None] * np.sin(np.linspace(0, TAU, 17))[None], t - CAP_M @ np.array([0, 0.01, 0]), 0.0, (0.8, 0.8, 0.8))
    # the peak, stiff, sewn along its edge, bent down at the sides
    n, m = 27, 8
    b = np.linspace(-1.10, 1.10, n)
    v = np.linspace(0, 1, m)

    def peak(lift):
        L = []
        for vv in v:
            base = cap_local(b, 0.985)
            r = np.hypot(base[:, 0], base[:, 2])
            far = r + (0.165 * np.cos(b * 1.40).clip(0) ** 0.55) * vv
            y = 0.008 - 0.066 * vv ** 1.4 * np.cos(b * 1.40).clip(0) ** 0.4 - 0.020 * np.abs(b) ** 2 * 0.8 + lift
            L.append(np.stack([np.cos(b) * far, y, np.sin(b) * far * (1 - 0.05 * vv)], -1))
        return np.array(L) @ CAP_M.T + CAP_AT
    top, low = peak(0.0065), peak(-0.0065)
    up = CAP_M @ np.array([0.0, 1.0, 0.0])
    sheet(g, top, "peak", np.linspace(0, 1, n)[None], v[:, None], out=up, thru=0.0)
    sheet(g, low, "leather", np.abs((np.linspace(0, 4, n)) % 2 - 1)[None], 0.25 + 0.5 * v[:, None], out=-up, thru=0.0)
    e = [(top[-1] + low[-1]) / 2]
    T = around(e[0], 0.0085, 0.0085, 8, up)
    sheet(g, T, "leather", np.abs((np.linspace(0, 6, n)) % 2 - 1)[:, None], np.linspace(0.3, 0.7, 9)[None], e[0], 0.0)


def feelers(g):
    """The long pair comes up through two bound holes in the cap; the short pair feels the way."""
    for k, e in enumerate(EYES):
        sz = np.sign(e[2])
        a = np.array([0.690, 0.700, sz * 0.074])
        foot = e + np.array([-0.018, -EYE_R * 0.86, -sz * 0.012])
        P = spline([a, a + (0.000, 0.085, sz * 0.012), (a + foot) / 2 + np.array([-0.006, 0.040, sz * 0.010]), foot + (-0.004, -0.045, 0), foot + (0.006, 0.020, 0)], 30)
        t = np.linspace(0, 1, 30)
        R = np.interp(t, [0, 0.35, 0.75, 0.92, 1.0], [0.047, 0.041, 0.0315, 0.036, 0.046]) * (1 + 0.030 * np.sin(t * 95) * np.interp(t, [0, 0.2, 0.9, 1], [0, 1, 1, 0]))
        T = around(P, R, R, 18, (1, 0, 0))
        sheet(g, T, "flesh", np.linspace(0, 1, 19)[None], np.abs((t * 2.2) % 2 - 1)[:, None], P, 0.85)
        # where it leaves the cloth: a leather ring
        grid = cap_point(np.linspace(-1.9, 1.9, 90)[None], np.linspace(0.05, 0.80, 60)[:, None]).reshape(-1, 3)
        d = np.array([np.min(np.linalg.norm(grid - p, axis=1)) for p in P])
        i = 4 + int(np.argmin(d[4:24]))
        c = grid[int(np.argmin(np.linalg.norm(grid - P[i], axis=1)))]
        near = grid[np.linalg.norm(grid - c, axis=1) < 0.035]
        w = np.linalg.svd(near - near.mean(0))[2][2]
        w = w if w[1] > 0 else -w
        u = unit(np.cross((0, 0, 1.0), w))
        q = np.cross(w, u)
        L = np.array([P[i] + (u * math.cos(b) + q * math.sin(b)) * 0.0475 + w * ((c - P[i]) @ w + 0.004) for b in np.linspace(0, TAU, 27)])
        K = around(L, 0.0105, 0.0065, 8, w)
        K[-1] = K[0]
        sheet(g, K, "leather", np.abs((np.linspace(0, 4, 27)) % 2 - 1)[:, None], np.linspace(0, 1, 9)[None], L, 0.0)
        # the socket: skin round the back of the ball, a fold under the eye
        th, ph = np.linspace(math.pi, 1.36, 11), np.linspace(0, TAU, 29)
        r = EYE_R + 0.0045
        d = np.stack([np.cos(th)[:, None] * np.ones_like(ph)[None], np.sin(th)[:, None] * np.sin(ph)[None], np.sin(th)[:, None] * np.cos(ph)[None]], -1)
        sheet(g, e + d * r, "flesh", np.abs((ph / TAU * 4) % 2 - 1)[None], np.linspace(0, 1, 11)[:, None], e, 0.75)
        # the lower lid, and the bags under it
        al, be = -np.linspace(LOWER, math.pi * 0.90, 15), np.linspace(-math.pi / 2, math.pi / 2, 23)
        d = np.stack([np.cos(be)[None] * np.cos(al)[:, None], np.cos(be)[None] * np.sin(al)[:, None], np.sin(be)[None] * np.ones_like(al)[:, None]], -1)
        swell = 1 + (0.045 * np.exp(-((-al - LOWER - 0.20) / 0.10) ** 2) + 0.034 * np.exp(-((-al - LOWER - 0.46) / 0.10) ** 2))[:, None, None] * np.cos(be)[None, :, None] ** 0.7
        sheet(g, e + d * (EYE_R + 0.0060) * swell, "flesh", (be / math.pi + 0.5)[None], (-al / math.pi)[:, None], e, 0.62)
        b = np.linspace(-1.50, 1.50, 23)
        L = np.array([e + (EYE_R + 0.0062) * np.array([math.cos(q) * math.cos(LOWER), -math.cos(q) * math.sin(LOWER), math.sin(q)]) for q in b])
        w = 0.0062 * np.sin(np.linspace(0.10, math.pi - 0.10, 23)) ** 0.4
        sheet(g, around(L, w, w, 9, (0, 1, 0)), "flesh", np.linspace(0, 1, 23)[:, None], np.linspace(0.3, 0.7, 10)[None], L, 0.35, (0.84, 0.72, 0.64))
        brow(g, e, sz, k)


def tuft(g, P, w, h, up, seed=0.0, strands=7):
    """A lock of hair along P with loose ends."""
    n = len(P)
    t = np.linspace(0, 1, n)
    K = around(P, w, h, 14, up)
    sheet(g, K, "hair", np.linspace(0.02, 0.98, n)[:, None], np.linspace(0, 1, 15)[None], P, 0.0)
    for k in range(strands):
        a = TAU * k / strands + seed
        i0 = int(n * (0.42 + 0.30 * ((k * 0.37 + seed) % 1)))
        up_ = np.asarray(up(i0) if callable(up) else up, float)
        T = unit(P[min(i0 + 1, n - 1)] - P[i0 - 1])
        N = unit(up_ - T * (up_ @ T))
        B = np.cross(T, N)
        o = B * math.cos(a) * w[i0] * 0.85 + N * math.sin(a) * h[i0] * 0.85
        L = float(np.sum(np.linalg.norm(np.diff(P[i0:], axis=0), axis=1)))
        end = P[-1] + T * L * 0.10 + o * 0.75 + N * L * 0.06 * math.sin(k * 2.1 + seed)
        Q = spline([P[i0] + o * 0.6, (P[i0] + o * 1.10 + P[(i0 + n - 1) // 2] + o * 0.8) / 2, P[(i0 + n - 1) // 2] + o * 0.95, end], 9)
        r = np.interp(np.linspace(0, 1, 9), [0, 0.4, 1.0], [0.0060, 0.0068, 0.0012])
        sheet(g, around(Q, r, r, 6, N), "hair", np.linspace(0.3, 1.0, 9)[:, None], np.linspace(0.1 * k, 0.1 * k + 0.12, 7)[None], Q, 0.0)


def brow(g, e, sz, k):
    """Bushy, one of them raised."""
    lift = (1.02, 0.80)[k]
    b = np.linspace(-0.80 * sz, 1.02 * sz, 17)
    t = np.linspace(0, 1, 17)
    r = EYE_R + 0.026
    a = lift + 0.20 * np.sin(t * math.pi) - 0.30 * t
    P = np.array([e + r * np.array([math.cos(q) * math.cos(v), math.cos(q) * math.sin(v), math.sin(q)]) for q, v in zip(b, a)])
    w = np.interp(t, [0, 0.15, 0.55, 0.85, 1.0], [0.014, 0.027, 0.026, 0.014, 0.004])
    tuft(g, P, w, w * 0.62, lambda i: P[i] - e, 1.7 + k, 9)


def jaw(g):
    th, ph = np.linspace(0, math.pi, 21), np.linspace(0, TAU, 33)
    # its poles at the sides, so that the cells of the skin run round it
    d = np.stack([np.sin(th)[:, None] * np.cos(ph)[None], np.sin(th)[:, None] * np.sin(ph)[None], np.cos(th)[:, None] * np.ones_like(ph)[None]], -1)
    P = oa.JAW + d * oa.JAW_R
    P[..., 0] -= 0.020 * np.clip(-d[..., 1], 0, 1) ** 2
    sheet(g, P, "skin", 0.83 + 0.13 * (0.5 - 0.5 * np.cos(ph))[None], 0.32 + 0.36 * (th / math.pi)[:, None], oa.JAW, 1.0)


def front(y, z):
    """The foremost point of his face at a height and a place across."""
    s, a = np.linspace(0.86, 1.0, 160)[:, None], np.linspace(0, TAU, 200)[None]
    P = body_point(s, a).reshape(-1, 3)
    q = P[np.hypot(P[:, 1] - y, P[:, 2] - z) < 0.007]
    x = [float(q[:, 0].max())] if len(q) else []
    k = 1 - ((y - oa.JAW[1]) / oa.JAW_R[1]) ** 2 - ((z - oa.JAW[2]) / oa.JAW_R[2]) ** 2
    if k > 0:
        x.append(oa.JAW[0] + oa.JAW_R[0] * math.sqrt(k) - 0.020 * max(0.0, (oa.JAW[1] - y) / oa.JAW_R[1]) ** 2)
    return np.array([max(x), y, z])


def mouth(g):
    """A closed, crooked smile: its corners go up behind the moustache."""
    z = np.linspace(-0.080, 0.080, 25)
    y = 0.502 + 0.034 * (np.abs(z) / 0.080) ** 2.2 - 0.06 * z
    P = np.array([front(a, b) for a, b in zip(y, z)])
    e = np.sin(np.linspace(0.12, math.pi - 0.12, 25)) ** 0.5
    sheet(g, around(P + (0.001, 0.006, 0), 0.0075 * e, 0.0055 * e, 8, (1, 0, 0)), "leather", np.linspace(0, 1, 25)[:, None], np.full((1, 9), 0.5), P, 0.0, (0.55, 0.30, 0.26))
    w = 0.0150 * np.sin(np.linspace(0.20, math.pi - 0.20, 25)) ** 0.8
    sheet(g, around(P + (0.000, -0.010, 0), w, w * 0.78, 12, (1, 0, 0)), "flesh", np.linspace(0, 1, 25)[:, None], np.linspace(0.2, 0.8, 13)[None], P, 0.7, (0.98, 0.72, 0.62))
    for k in (0, -1):                          # a dimple at each corner
        q = P[k]
        D = np.array([q + (-0.004, 0.012, 0), q + (0.004, 0.002, 0.004 * (1 if k else -1)), q + (0.000, -0.014, 0.003 * (1 if k else -1))])
        sheet(g, around(spline(D, 7), 0.0042, 0.0036, 7, (1, 0, 0)), "flesh", np.linspace(0, 0.2, 7)[:, None], np.linspace(0.2, 0.6, 8)[None], spline(D, 7), 0.6, (0.90, 0.70, 0.60))


def moustache(g):
    m = np.array([0.868, 0.566, 0.0])
    for sz in (-1, 1):
        P = spline([m + (-0.004, 0.008, sz * 0.002), m + (0.020, -0.012, sz * 0.045), m + (0.010, -0.034, sz * 0.105), m + (-0.036, -0.020, sz * 0.165), m + (-0.070, 0.026, sz * 0.196), m + (-0.066, 0.066, sz * 0.190)], 26)
        t = np.linspace(0, 1, 26)
        w = np.interp(t, [0, 0.12, 0.36, 0.62, 0.86, 1.0], [0.026, 0.040, 0.046, 0.032, 0.014, 0.004])
        tuft(g, P, w, w * 0.74, (1.0, 0.25, 0), 0.4 * sz, 9)


def scarf(g):
    """Round the neck once and a bit, its two ends hanging on the counter's side."""
    s0 = 0.742
    x, y, w, h, tx, ty = (float(q) for q in spine(s0))
    c, T, U = np.array([x, y, 0.0]), np.array([tx, ty, 0.0]), np.array([-ty, tx, 0.0])
    n, m = 49, 9
    a = np.linspace(0, TAU, n)
    rows = []
    for i, b in enumerate(a):
        row = []
        for v in np.linspace(-1, 1, m):
            k = 1 - abs(v) ** 2.4
            out = 0.004 + 0.028 * k + 0.0055 * math.sin(b * 7 + v * 3.1) * k + 0.004 * math.sin(b * 13 + 1) * k
            along_ = v * (0.062 + 0.007 * math.sin(b * 3 + 0.6)) + 0.012 * math.sin(b + 0.6)
            row.append(c + T * along_ + U * math.sin(b) * (h + out) + np.array([0, 0, 1.0]) * math.cos(b) * (w + out))
        rows.append(row)
    rows = np.array(rows)
    rows[-1] = rows[0]
    girth = 2 * math.pi * 0.145
    sheet(g, rows, "scarf", (np.linspace(0.02, 0.02 + girth / 1.60, n))[:, None], np.linspace(0, 1, m)[None], c, 0.0)
    # the knot and the ends
    kn = c + np.array([0.030, -0.010, -(w + 0.030)])
    th, ph = np.linspace(0, math.pi, 9), np.linspace(0, TAU, 17)
    E = kn + np.stack([np.sin(th)[:, None] * np.cos(ph)[None] * 0.050 * (1 + 0.10 * np.sin(ph * 3)[None]), np.cos(th)[:, None] * np.ones_like(ph)[None] * 0.047, np.sin(th)[:, None] * np.sin(ph)[None] * 0.036], -1)
    sheet(g, E, "scarf", 0.045 + 0.045 * ph[None] / TAU, th[:, None] / math.pi, kn, 0.0)
    for L, dx, sw, ph0, u0 in ((0.335, -0.030, 0.050, 0.0, 0.60), (0.260, 0.052, 0.046, 1.9, 0.30)):
        k = 15
        t = np.linspace(0, 1, k)
        P = np.array([kn + np.array([dx * q ** 0.7 - 0.030 * q * q + 0.012 * math.sin(q * 5 + ph0), -L * q, -0.020 - 0.030 * q + 0.018 * math.sin(q * 6 + ph0) * q]) for q in t])
        W = np.interp(t, [0, 0.15, 0.5, 1.0], [0.020, 0.036, sw, sw * 1.05])
        rows = []
        for i in range(k):
            tw = 0.35 * math.sin(t[i] * 3 + ph0)
            side = np.array([math.cos(tw), 0, math.sin(tw)])
            f = np.cross(side, (0, 1.0, 0))
            q = []
            for b in np.linspace(0, TAU, 13):
                cc, ss = math.cos(b), math.sin(b)
                q.append(P[i] + side * cc * W[i] + f * ss * (0.0085 + 0.004 * math.cos(cc * 4 + i * 0.4)))
            rows.append(q)
        b = np.linspace(0, TAU, 13)
        sheet(g, np.array(rows), "scarf", (u0 + t * L / 1.60)[:, None], (0.5 + 0.48 * np.cos(b))[None], P, 0.0)
        for i in range(9):                    # tassels
            q = P[-1] + np.array([(i - 4) / 4 * W[-1] * 0.92, 0.004, 0])
            r = np.array([0.0058, 0.0046, 0.0064, 0.0050, 0.0012])
            Q = np.array([q, q + (0.002 * math.sin(i), -0.014, 0), q + (0.003 * math.sin(i * 2), -0.030, 0.002), q + (0.006 * math.sin(i * 3), -0.050, 0.003), q + (0.008 * math.sin(i * 3), -0.064, 0.002)])
            sheet(g, around(Q, r, r, 6, (0, 0, 1)), "scarf", np.linspace(0.006, 0.030, 5)[:, None] + (0.045 if i % 2 else 0.0), np.linspace(0.1, 0.3, 7)[None], Q, 0.0)


LAMP_Q = 0.80


def lamp_place():
    """Where the headlamp sits on the front of the cap: its middle and the way it looks."""
    p = cap_point(0.0, LAMP_Q)
    n = unit(np.array([1.0, -0.05, -0.06]))
    return p + n * 0.012 + np.array([0, 0.012, 0]), n


def headlamp(g):
    a = np.linspace(0, TAU, 53)
    C = cap_point(a, 0.865)
    C = C + (C - CAP_AT) * np.array([1, 0.2, 1]) * 0.022
    up = CAP_M @ np.array([0, 1.0, 0])
    B = around(C, 0.0032, 0.017, 8, up)
    B[-1] = B[0]
    sheet(g, B, "leather", np.abs((np.linspace(0, 10, 53)) % 2 - 1)[:, None], np.array([0.5, 0.85, 1.0, 0.85, 0.5, 0.15, 0.0, 0.15, 0.5])[None], C, 0.0)
    p, n = lamp_place()
    u = unit(np.cross((0, 1.0, 0), n))
    M = np.stack([u, n, np.cross(u, n)], 1)
    blk, steel = S(0.10, 0.10, 0.10), S(0.70, 0.70, 0.68)

    def parts(q):
        q.mat("vilagit")
        lathe(q, [(0.0, -0.024), (0.038, -0.024), (0.040, -0.021), (0.040, -0.018), (0.047, -0.017), (0.047, -0.013), (0.042, -0.012), (0.042, -0.009), (0.049, -0.008), (0.049, -0.004), (0.044, -0.003), (0.044, 0.000), (0.050, 0.002), (0.050, 0.026)], 30,
              lambda t, k, r: mul(S(0.80, 0.36, 0.06), 0.9 + 0.2 * fbm(r, 30, 2)), p, M, close=False)
        lathe(q, [(0.050, 0.022), (0.056, 0.026), (0.057, 0.038), (0.053, 0.044), (0.046, 0.042), (0.044, 0.034)], 30, steel, p, M, close=False)
        lathe(q, [(0.046, 0.036), (0.034, 0.018), (0.014, 0.006), (0.0, 0.005)], 26, S(0.85, 0.85, 0.82), p, M, close=False)
        box(q, p - n * 0.034, (0.070, 0.026, 0.048), 0.006, M, blk)
        for sz in (-1, 1):                    # the bracket it tilts on
            box(q, p - n * 0.006 + u * sz * 0.0545, (0.005, 0.050, 0.020), 0.0015, M, blk)
            rod(q, p + n * 0.006 + u * sz * 0.056, p + n * 0.006 + u * sz * 0.063, 0.009, None, 10, steel, 0.0015)
        back = cap_point(math.pi, 0.865) + (-0.014, 0, 0)
        box(q, back, (0.028, 0.052, 0.088), 0.008, CAP_M, blk)
    plain(g, parts, None)


def lens(izz, at, k=1.0):
    """The glass of his headlamp, with the other bulbs."""
    p, n = lamp_place()
    u = unit(np.cross((0, 1.0, 0), n))
    M = np.stack([u, n, np.cross(u, n)], 1)
    lathe(izz.mat("izzosor"), [(0.0455, 0.034), (0.034, 0.041), (0.018, 0.045), (0.0, 0.046)], 24, (1.0, 0.95, 0.82, 1.0), np.asarray(at) + p, M, close=False)


# ------------------------------------------------------------------ what he stands on, what holds him

X0, X1, ZW, DECK, SKIRT = -1.085, 0.560, 0.275, 0.0, 0.118


def stand(g):
    r = 0.225
    loop = np.array(rrect((X0 + X1) / 2, 0, X1 - X0, 2 * ZW, r, 9))
    L = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(np.vstack([loop, loop[:1]]), axis=0), axis=1))])
    q = np.vstack([loop, loop[:1]])
    # the skirt: words along both long sides, plain red round the ends
    fine = np.linspace(0, L[-1], 121)
    x, z = np.interp(fine, L, q[:, 0]), np.interp(fine, L, q[:, 1])
    N = np.gradient(np.stack([x, z], -1), axis=0)
    N = np.stack([N[:, 1], -N[:, 0]], -1)
    N /= np.linalg.norm(N, axis=1, keepdims=True)
    mid = (X0 + X1) / 2
    half = (X1 - X0) / 2 - r
    U = np.where(np.abs(x - mid) <= half + 0.12, 0.5 + np.sign(z) * (x - mid) / 1.50, 0.0)
    ends = np.abs(x - mid) > half + 0.001
    U = np.where(ends, 0.5 + np.sign(z) * (np.clip(x - mid, -half, half)) / 1.50, U)
    P = np.array([np.stack([x + N[:, 0] * o, np.full_like(x, y), z + N[:, 1] * o], -1) for y, o in ((0.012, -0.002), (0.012, 0.006), (-0.050, 0.010), (-SKIRT, 0.014))])
    V = np.array([1.0, 0.97, 0.52, 0.0])
    # each quad gets its own bit of the picture so the two halves can run opposite ways
    c = np.array([mid, -0.05, 0.0])
    plainU = lambda f: 0.012 + 0.080 * abs((f * 8.0) % 2 - 1)
    for i in range(len(fine) - 1):
        side = abs(x[i] - mid) <= half + 0.004 and abs(x[i + 1] - mid) <= half + 0.004
        sgn = 1.0 if (z[i] + z[i + 1]) > 0 else -1.0
        uu = [0.5 + sgn * (x[k] - mid) / 1.50 for k in (i, i + 1)] if side else [plainU(fine[i]), plainU(fine[i + 1])]
        sheet(g, P[:, i:i + 2], "skirt", np.array(uu)[None], V[:, None], c, 0.0)
    g.mat("vilagit")
    m = mesh2d([tuple(p) for p in loop], [], [(a, b) for a in np.arange(X0 + 0.1, X1, 0.15) for b in np.arange(-0.2, 0.21, 0.1)], (), 0.03)
    ids = [g.vert((p[0], 0.010, p[1]), (1, 1, 1, 0)) for p in m[0]]
    s0 = len(g.f)
    for t in m[1]:
        g.face([ids[i] for i in t], [tuple(float(k) for k in oa.uv("deck", (m[0][i][0] - X0) / (X1 - X0), (m[0][i][1] + ZW) / (2 * ZW))) for i in t])
    g.turn(s0, (0, 1, 0))
    # its lower side, seen from the counter
    ids = [g.vert((p[0], -0.085, p[1]), (0.55, 0.50, 0.45, 0)) for p in m[0]]
    s0 = len(g.f)
    for t in m[1]:
        g.face([ids[i] for i in t], [tuple(float(k) for k in oa.uv("deck", (m[0][i][0] - X0) / (X1 - X0), (m[0][i][1] + ZW) / (2 * ZW))) for i in t])
    g.turn(s0, (0, -1, 0))

    def irons(q):
        q.mat("vilagit")
        for bx in (-0.55, 0.02):
            for sz in (-1, 1):
                w = float(np.max(np.abs(body_point(np.linspace(0.15, 0.6, 80)[:, None], np.linspace(0, TAU, 60)[None])[..., 2])))
                k = 0.150 if bx < -0.3 else 0.195
                box(q, (bx, 0.016, sz * (k + 0.010)), (0.050, 0.008, 0.070), 0.002, None, lambda l, p: mix(S(0.36, 0.34, 0.31), S(0.42, 0.21, 0.10), 0.5 + 0.5 * fbm(p, 30, 2)))
                lathe(q, [(0.0, 0.016), (0.011, 0.015), (0.013, 0.010), (0.013, 0.0)], 6, S(0.40, 0.36, 0.31), (bx, 0.020, sz * (k + 0.022)), close=False)
                tube(q, [(bx, 0.021, sz * (k + 0.004)), (bx, 0.030, sz * (k - 0.018)), (bx, 0.052, sz * (k - 0.036))], 0.018, 6, S(0.36, 0.33, 0.29), ry=0.004, square=0.7)
    plain(g, irons, None)


def footlights(g, izz, at):
    """Bulbs all round the edge of his float; vertex alpha is each one's turn when they run round."""
    loop = np.array(rrect((X0 + X1) / 2, 0, X1 - X0 - 0.030, 2 * ZW - 0.030, 0.21, 9))
    q = np.vstack([loop, loop[:1]])
    L = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(q, axis=0), axis=1))])
    n = 33
    for i in range(n):
        d = L[-1] * i / n
        p = np.asarray(at) + (np.interp(d, L, q[:, 0]), 0.010, np.interp(d, L, q[:, 1]))
        lathe(g.mat("black"), [(0.0135, 0.0), (0.0130, 0.012), (0.010, 0.014)], 8, S(0.09, 0.085, 0.08), p, close=False)
        lathe(izz.mat("izzosor"), [(0.009, 0.010), (0.0160, 0.021), (0.0170, 0.030), (0.0115, 0.041), (0.0, 0.045)], 9, (1.0, 0.86, 0.60, (i % 3) / 3.0 * 0.9), p, close=False)


def anchors():
    """Four eye bolts in the shell for the wires: place and the way they point."""
    u, a = np.linspace(0.72, 0.985, 70)[:, None], np.linspace(0, TAU, 60, endpoint=False)[None]
    P = shell_point(u, a) + LIFT
    C = ((shell_point(u[:, 0], 0.0) + shell_point(u[:, 0], math.pi)) / 2 + LIFT)[:, None]
    out = []
    for target in ((-0.42, 0.62, -0.50), (-0.42, 0.62, 0.50), (0.02, 0.62, -0.50), (0.02, 0.62, 0.50)):
        d = np.linalg.norm(P - np.array(target), axis=-1)
        i = np.unravel_index(np.argmin(d), d.shape)
        out.append((P[i], unit(P[i] - C[i[0], 0])))
    return out


def rings(g):
    def parts(q):
        q.mat("vilagit")
        for p, n in anchors():
            rod(q, p - n * 0.004, p + n * 0.006, 0.020, None, 12, S(0.45, 0.42, 0.37), 0.002)
            u = unit(np.cross(n, (0, 1.0, 0.1)))
            w = np.cross(n, u)
            c = p + n * 0.024
            tube(q, [c + (n * math.cos(b) + w * math.sin(b)) * 0.017 for b in np.linspace(0, TAU, 14, endpoint=False)], 0.0045, 7, S(0.50, 0.46, 0.40), closed=True)
    plain(g, parts, None)


def eye():
    """An eyeball about its own middle, looking along +x."""
    g = Geo()
    th, ph = np.linspace(0, 2.2, 17), np.linspace(0, TAU, 33)
    d = np.stack([np.cos(th)[:, None] * np.ones_like(ph)[None], np.sin(th)[:, None] * np.sin(ph)[None], -np.sin(th)[:, None] * np.cos(ph)[None]], -1)
    k = np.minimum(th / (math.pi / 2), 0.97)
    # the front bulges a little, as a cornea does
    R = EYE_R * (1 + 0.035 * np.exp(-(th / 0.42) ** 2))[:, None, None]
    sheet(g, d * R, "eye", 0.5 + 0.5 * k[:, None] * np.cos(ph)[None], 0.5 + 0.5 * k[:, None] * np.sin(ph)[None], np.zeros(3), 1.0)
    return build("csiga_szem", g, 80.0, merge=1e-5, recalc=False)


def lid():
    """The upper lid: turns about z. As modelled its edge runs level through the middle of the eye."""
    g = Geo()
    al, be = np.linspace(0, math.pi * 0.96, 19), np.linspace(-math.pi / 2, math.pi / 2, 23)
    r = EYE_R + 0.0095
    d = np.stack([np.cos(be)[None] * np.cos(al)[:, None], np.cos(be)[None] * np.sin(al)[:, None], np.sin(be)[None] * np.ones_like(al)[:, None]], -1)
    ridge = 1 + 0.020 * np.exp(-((al - 0.55) / 0.07) ** 2)[:, None, None] - 0.012 * np.exp(-((al - 0.72) / 0.06) ** 2)[:, None, None]
    sheet(g, d * r * ridge, "flesh", (be / math.pi + 0.5)[None], (al / math.pi)[:, None], np.zeros(3), 0.62)
    b = np.linspace(-1.50, 1.50, 23)
    P = np.array([[math.cos(q) * r, 0.0, math.sin(q) * r] for q in b])
    w = 0.0072 * np.sin(np.linspace(0.10, math.pi - 0.10, 23)) ** 0.4
    sheet(g, around(P, w, w, 9, (0, 1, 0)), "flesh", np.linspace(0, 1, 23)[:, None], np.linspace(0.3, 0.7, 10)[None], P, 0.35, (0.80, 0.72, 0.66))
    return build("csiga_szemhej", g, 80.0, merge=1e-5, recalc=False)


def snail(at):
    """at: where the middle of his stand's deck goes."""
    g = Geo()
    lip, c = shell(g)
    body(g, lip, c)
    feelers(g)
    cap(g)
    headlamp(g)
    jaw(g)
    mouth(g)
    moustache(g)
    scarf(g)
    stand(g)
    rings(g)
    g.move(np.eye(3), at)
    return [build("kocsi_csiga", g, 66.0, merge=1e-5, recalc=False), eye(), lid()]
