"""The pickers' hats, for tools/blender/characters.py. Same axes and colours as worn.py: on the cloths
(kabat rubber, filc felt, kotott knitted wool, vaszon cotton) DYE takes the wearer's own colour.

  felt()       a hunter's felt hat: creased crown, ribbon with a bow, a pheasant's feather
  beanie()     knitted, with a ribbed cuff and a pompom
  cap()        a baseball cap: six panels, stitched seams, a curved peak
  souwester()  the fisherman's rain hat, its brim long at the back
  beret()      a felt beret pulled to one side
  cowboy()     a western hat: tall crown with three dents, wide brim rolled up at the sides, leather band
  trucker()    a cap with a tall front, a patch with a snail on it and a mesh back
  kalauz()     the station agent's: a stiff round crown, a short black peak, brass cord, buttons and badge
"""
import math
import random

import numpy as np

from shapes import TAU, S, fbm, mix, smooth, spline, tube, turned, unit
from worn import DYE, FLAT, Worn, body_r, dim

Z1 = 1.34


def surface(g, fn, na, nq, col, uv, inside=False, close=None, a0=0.0, a1=TAU):
    """A grid fn(a, q) -> point, a round the head (0 front), q 0..1 (or a list). close: a colour for
    the fan that shuts the last ring."""
    qs = list(np.linspace(0, 1, nq)) if isinstance(nq, int) else list(nq)
    whole = abs(a1 - a0 - TAU) < 1e-6
    n = na if whole else na + 1
    rows = []
    for q in qs:
        row = []
        for i in range(n):
            a = a0 + (a1 - a0) * i / na
            p = np.asarray(fn(a, q), float)
            row.append(g.vert(p, col(a, q, p) if callable(col) else col))
        rows.append(row)
    for j in range(len(qs) - 1):
        for i in range(na):
            k = (i + 1) % n
            f = (rows[j][i], rows[j][k], rows[j + 1][k], rows[j + 1][i])
            t = [uv(a0 + (a1 - a0) * x / na, qs[y]) for x, y in ((i, j), (i + 1, j), (i + 1, j + 1), (i, j + 1))]
            g.face(f[::-1] if inside else f, t[::-1] if inside else t)
    if close is not None:
        c = np.mean([g.v[i] for i in rows[-1]], axis=0)
        m = g.vert(c, close)
        for i in range(na):
            k = (i + 1) % n
            f = (rows[-1][i], rows[-1][k], m)
            t = [uv(TAU * i / na, 1.0), uv(TAU * (i + 1) / na, 1.0), uv(TAU * (i + 0.5) / na, 1.0)]
            g.face(f[::-1] if inside else f, t[::-1] if inside else t)
    return rows


def polar(a, r, y):
    return np.array([math.sin(a) * r, y, math.cos(a) * r * FLAT])


def stitches(g, pts, r=0.0009, col=None, on=0.6):
    """A row of thread along pts: a fine ridge a little paler than the cloth."""
    tube(g, pts, r, 4, col or (0.035, 0.035, 0.03, 1.0))


def felt():
    g = Worn().mat("filc")
    y0 = 1.224
    rc = body_r(1.232) + 0.027
    H = 0.150

    def crown(a, q):
        # up the side, over the edge and across the creased top
        if q < 0.60:
            h = q / 0.60
            r = rc - 0.020 * h ** 1.6 - 0.004 * math.sin(math.pi * h)
            y = y0 + (H - 0.020) * h
            top = 0.0
        elif q < 0.74:
            u = (q - 0.60) / 0.14 * math.pi / 2
            r = rc - 0.020 - 0.022 * (1 - math.cos(u))
            y = y0 + H - 0.020 + 0.020 * math.sin(u)
            top = 0.0
        else:
            top = (q - 0.74) / 0.26
            r = (rc - 0.042) * (1 - top) + 0.004
            y = y0 + H + 0.006 * math.sin(math.pi * 0.5 * top)
        x, z = math.sin(a) * r, math.cos(a) * r
        # the long dent along the top, deeper to the front, and the two pinches where fingers take it
        up = smooth(0.42, 0.78, q)
        dent = 0.043 * math.exp(-(x / 0.040) ** 2) * smooth(-0.135, -0.05, z) * (0.75 + 0.25 * smooth(-0.05, 0.10, z))
        y -= dent * smooth(0.60, 0.80, q)
        for s in (-1, 1):
            d = (a - s * 0.62 + math.pi) % TAU - math.pi
            k = math.exp(-(d / 0.30) ** 2) * up * (1 - 0.8 * smooth(0.80, 1.0, q))
            r -= 0.024 * k
            y -= 0.008 * k
        y -= 0.012 * smooth(0.3, 0.75, q) * (0.5 - 0.5 * math.cos(a)) * (1 - smooth(0.8, 1.0, q))     # lower behind
        r += 0.0016 * math.sin(a * 3 + 1.0) * (1 - top)
        return polar(a, max(0.002, r), y)

    def tone(a, q, p):
        k = 0.96 + 0.06 * fbm(p, 9, 3) - 0.22 * smooth(0.035, 0.0, abs(p[0])) * smooth(0.72, 0.85, q) + 0.05 * smooth(0.5, 0.68, q) * (1 - smooth(0.70, 0.80, q))
        return dim(DYE, k)
    surface(g, crown, 72, 34, tone, lambda a, q: (a * 0.17, q * 0.26), close=dim(DYE, 0.75))
    # the brim: both faces and a bound edge; up at the sides, down over the eyes and the neck
    W = 0.106

    def lift(a, v):
        s = abs(math.sin(a))
        return 0.026 * s ** 2 * v ** 1.8 - 0.012 * max(0.0, math.cos(a)) ** 2 * v ** 1.3 + 0.006 * max(0.0, -math.cos(a)) * v ** 2

    def brim(a, q):
        # q 0..0.45 the top going out, 0.45..0.55 round the edge, ..1 the underside coming back
        th = 0.0045
        if q <= 0.45:
            v, o = q / 0.45, th / 2
        elif q >= 0.55:
            v, o = 1 - (q - 0.55) / 0.45, -th / 2
        else:
            u = (q - 0.45) / 0.10 * math.pi
            v, o = 1 + 0.028 * math.sin(u), th / 2 * math.cos(u)
        w = W * (1 - 0.10 * abs(math.cos(a)) ** 3)
        r = rc - 0.004 + w * v
        return polar(a, r, y0 + 0.002 + lift(a, min(v, 1.0)) + o + 0.0012 * math.sin(a * 5 + 2) * v)
    qs = [0, 0.05, 0.12, 0.2, 0.28, 0.36, 0.41, 0.45, 0.475, 0.5, 0.525, 0.55, 0.59, 0.66, 0.75, 0.85, 1.0]
    surface(g, brim, 84, qs, lambda a, q, p: dim(DYE, (0.62 if q < 0.02 else 0.98) if q < 0.45 else (0.84 if q < 0.55 else 0.66 - 0.2 * (q > 0.95))),
            lambda a, q: (a * 0.24, q * 0.24), inside=True)
    for v in (0.90, 0.955):
        stitches(g, [polar(a, rc - 0.004 + W * (1 - 0.10 * abs(math.cos(a)) ** 3) * v, y0 + 0.0046 + lift(a, v) + 0.0012 * math.sin(a * 5 + 2) * v) for a in np.linspace(0, TAU, 84, endpoint=False)] , 0.0008)
    # the ribbon round the crown and its flat bow on the left
    g.mat("vaszon")
    RIB = S(0.115, 0.085, 0.065) + (0.0,)

    def ribbon(a, q):
        h = [0.0, 0.0, 0.05, 0.5, 0.95, 1.0, 1.0][int(round(q * 6))]
        o = [-0.002, 0.0016, 0.0024, 0.0026, 0.0024, 0.0016, -0.002][int(round(q * 6))]
        p = crown(a, 0.60 * (0.012 + 0.205 * h) )
        d = unit(np.array([p[0], 0, p[2]]))
        return p + d * o + np.array([0, 0.0006 * math.sin(a * 60), 0])
    surface(g, ribbon, 96, 7, lambda a, q, p: dim(RIB, 0.7 if q in (0.0, 1.0) else 1.0 + 0.25 * math.sin(a * 48) * 0.3), lambda a, q: (a * 0.17, q * 0.03))
    at = 1.45
    p0 = crown(at, 0.60 * 0.115)
    out = unit(np.array([p0[0], 0.0, p0[2] / FLAT]))
    along = unit(np.cross(np.array([0, 1.0, 0]), out))
    up = np.array([0, 1.0, 0])

    def plate(cx, w, h, off, bulge, col, notch=0.0):
        """A flat fold of ribbon on the hat's side, w long (along the band) and h high."""
        nu, nv = 10, 5
        for face, s in ((0, 1), (1, -1)):
            rows = []
            for j in range(nv + 1):
                row = []
                for i in range(nu + 1):
                    u, v = i / nu - 0.5, j / nv - 0.5
                    uu = u * w + (notch * (0.5 - abs(v)) * 2 * (i == nu) if notch else 0.0)
                    b = bulge * math.sin(math.pi * (u + 0.5)) * (1 - (2 * v) ** 4 * 0.5)
                    q = p0 + along * (cx + uu) + up * (v * h) + out * (off + b * (1 if s > 0 else 0.55) - (0 if s > 0 else 0.0012))
                    q = q - out * (cx + uu) ** 2 * 2.6                 # round the crown
                    row.append(g.vert(q, dim(col, 0.8 + 0.3 * math.cos(math.pi * u))))
                rows.append(row)
            for j in range(nv):
                for i in range(nu):
                    f = (rows[j][i], rows[j][i + 1], rows[j + 1][i + 1], rows[j + 1][i])
                    t = [(x * 0.004, y * 0.005) for x, y in ((i, j), (i + 1, j), (i + 1, j + 1), (i, j + 1))]
                    g.face(f if s < 0 else f[::-1], t if s < 0 else t[::-1])
    plate(0.020, 0.046, 0.025, 0.0050, 0.0060, RIB)
    plate(-0.020, 0.046, 0.025, 0.0050, 0.0060, RIB)
    plate(0.0, 0.011, 0.028, 0.0115, 0.0016, dim(RIB, 1.35))
    # a cock pheasant's feather stuck behind the ribbon
    base = p0 + along * 0.004 + out * 0.0046 - up * 0.006
    tip = p0 - along * (-0.060) * -1 + up * 0.165 + out * 0.004 - along * 0.052
    ctl = [base, base + up * 0.050 - along * 0.006, base + up * 0.105 - along * 0.024, tip]
    sp = spline(ctl, 26)
    tube(g, sp, [0.0015 * (1 - 0.8 * i / (len(sp) - 1)) for i in range(len(sp))], 6, S(0.80, 0.72, 0.56) + (0.0,))
    for s in (-1, 1):
        for face in (0, 1):
            rows = []
            for i, c in enumerate(sp):
                t = i / (len(sp) - 1)
                d = unit(sp[min(i + 1, len(sp) - 1)] - sp[max(i - 1, 0)])
                w = unit(np.cross(out, d)) * s
                L = 0.0155 * smooth(0.10, 0.28, t) * (1 - smooth(0.62, 1.0, t) * 0.92) * (1.0 if s > 0 else 0.82)
                bar = 0.5 + 0.5 * math.sin(t * 46.0)
                row = []
                for k in range(5):
                    e = k / 4
                    q = c + w * L * e + d * (0.010 * e * (1 if L > 0.001 else 0)) + out * (0.0022 * math.sin(math.pi * e) + (0.0005 if face == 0 else -0.0005))
                    q = q + d * 0.0016 * math.sin(t * 90) * (k == 4)
                    c1 = mix(S(0.55, 0.33, 0.13), S(0.10, 0.06, 0.04), smooth(0.62, 0.80, bar) * smooth(1.05, 0.55, abs(e - 0.35) * 1.4))
                    c1 = mix(c1, S(0.70, 0.52, 0.30), 0.55 * smooth(0.75, 1.0, e))
                    row.append(g.vert(q, tuple(c1[:3]) + (0.0,)))
                rows.append(row)
            for i in range(len(rows) - 1):
                for k in range(4):
                    f = (rows[i][k], rows[i][k + 1], rows[i + 1][k + 1], rows[i + 1][k])
                    t = [(0, 0), (0.004, 0), (0.004, 0.004), (0, 0.004)]
                    g.face(f if (face == 0) == (s < 0) else f[::-1], t)
    return g.mark("head")


def beanie():
    g = Worn().mat("kotott")
    y0, y1 = 1.160, 1.226
    rnd = random.Random(4)

    def body(a, q):
        y = 1.205 + (Z1 + 0.030 - 1.205) * math.sin(q * math.pi / 2) ** 0.95
        k = math.cos(q * math.pi / 2)
        r = (body_r(1.205) + 0.037) * max(k, 0.0) ** 0.80
        # it gathers into the crown and slouches a little
        r += 0.0034 * math.cos(a * 11 + 0.6 * math.sin(a * 2)) * smooth(0.35, 0.8, q) * smooth(1.0, 0.9, q)
        r += 0.0030 * math.sin(a * 3 + q * 7) * smooth(0.05, 0.3, q) * smooth(1.0, 0.8, q)
        return polar(a, max(r, 0.006), y)
    surface(g, body, 110, 26, lambda a, q, p: dim(DYE, (1.0 - 0.45 * smooth(0.16, 0.0, q)) * (0.96 - 0.16 * smooth(0.35, 0.8, q) * (0.5 - 0.5 * math.cos(a * 11 + 0.6 * math.sin(a * 2))))),
            lambda a, q: (a * 0.205 * (1 - 0.35 * q), q * 0.20), close=dim(DYE, 0.6))
    RIBS = 44

    def cuff(a, q):
        # outside from the bottom up, over the top edge and down inside; ribbed two and two
        prof = [(-0.004, 0.012), (0.004, 0.000), (0.013, 0.003), (0.0185, 0.016), (0.0200, 0.033), (0.0185, 0.050), (0.0135, 0.0625), (0.0060, 0.066), (-0.002, 0.060), (-0.006, 0.040)]
        i = q * (len(prof) - 1)
        j = min(int(i), len(prof) - 2)
        f = i - j
        ox, oy = prof[j][0] * (1 - f) + prof[j + 1][0] * f, prof[j][1] * (1 - f) + prof[j + 1][1] * f
        y = y0 + oy
        rib = max(-0.6, min(0.6, math.cos(a * RIBS))) / 0.6
        r = body_r(1.18) + 0.036 + ox + 0.0021 * rib * math.sin(math.pi * min(1.0, q * 1.12)) + 0.0016 * math.sin(a * 3 + 0.5)
        return polar(a, r, y + 0.0022 * math.sin(a * 2 + 1))
    surface(g, cuff, RIBS * 6, 19, lambda a, q, p: dim(DYE, (0.80 + 0.22 * max(-0.6, min(0.6, math.cos(a * RIBS))) / 0.6) * (0.5 if q < 0.06 or q > 0.86 else 1.0)),
            lambda a, q: (a * 0.215, q * 0.115))
    # the pompom: a ball of cut yarn, tuft beside tuft
    g.mat("filc")
    c = np.array([0.0, Z1 + 0.074, 0.0])
    R = 0.054

    def pom(a, q):
        th = math.pi * (1 - q)
        d = np.array([math.sin(th) * math.sin(a), math.cos(th), math.sin(th) * math.cos(a)])
        k = fbm(d, 9.0, 3, 1) * 0.55 + fbm(d, 19.0, 5, 1) * 1.0
        return c + d * R * (1 + 0.17 * k)

    def yarn(a, q, p):
        e = np.linalg.norm(p - c) / R
        return dim(DYE, 0.42 + 0.62 * smooth(0.86, 1.10, e))
    surface(g, pom, 54, 34, yarn, lambda a, q: (a * 0.05, q * 0.16))
    return g.mark("head")


def cap(truck=False):
    g = Worn().mat("vaszon")
    NET = S(0.84, 0.81, 0.73) + (0.0,)
    y0 = 1.203
    off = 0.026
    r0 = body_r(y0) + off
    A = 1.08                              # the peak is sewn on this far round to either side
    depth = 0.128

    def edge(a):
        """How high the cap's rim is: it follows the peak's curve in front."""
        b = abs((a + math.pi) % TAU - math.pi)
        front = 0.012 - 0.028 * (math.sin(min(b, A)) / math.sin(A)) ** 2
        return y0 + front + (-0.003 - front) * smooth(A, A + 0.7, b)

    def crown(a, q):
        e = edge(a)
        t = q * math.pi / 2
        top = Z1 + 0.022
        y = e + (top - e) * math.sin(t) ** 1.02
        r = r0 * max(0.0, math.cos(t)) ** 0.70
        b = abs((a + math.pi) % TAU - math.pi)
        # the two front panels are stiffened and stand up; every seam draws the cloth in
        r += (0.016 if truck else 0.010) * smooth(1.15, 0.7, b) * math.sin(min(1.0, q * 1.25) * math.pi) ** 0.8
        if truck:
            y += 0.016 * smooth(1.10, 0.55, b) * smooth(0.25, 0.70, q) * smooth(1.0, 0.86, q)
        d = (a + math.pi / 6) % (math.pi / 3) - math.pi / 6
        r -= 0.0020 * math.exp(-(d * r / 0.0042) ** 2) * smooth(1.0, 0.85, q)
        r += 0.0022 * math.cos(d * 3) * math.sin(math.pi * q)
        return polar(a, max(r, 0.005), y)

    def tone(a, q, p):
        d = (a + math.pi / 6) % (math.pi / 3) - math.pi / 6
        r = math.hypot(p[0], p[2])
        k = (1.0 - 0.38 * math.exp(-(d * r / 0.0022) ** 2)) * (0.97 + 0.05 * fbm(p, 12, 4))
        if truck and abs((a + math.pi) % TAU - math.pi) > math.pi / 3 + 0.001:
            # the net behind: one sees the dark through its holes
            hole = (0.5 + 0.5 * math.cos(a * 66.0)) * (0.5 + 0.5 * math.cos(q * 78.0 + (math.pi if int(a * 66.0 / TAU + 0.5) % 2 else 0.0)))
            return dim(NET, k * (1.0 - 0.55 * hole * smooth(1.0, 0.9, q)))
        return dim(DYE, k)
    if truck:
        surface(g, crown, 48, 22, tone, lambda a, q: (a * 0.20, q * 0.21), a0=-math.pi / 3, a1=math.pi / 3)
        g.mat("kotott")
        surface(g, crown, 200, 40, tone, lambda a, q: (a * 0.20, q * 0.21), a0=math.pi / 3 + 1e-4, a1=TAU - math.pi / 3 - 1e-4)
        g.mat("vaszon")
        # the patch in front, sewn on: a snail under a moon
        mid = 0.47

        def badge(u, v, off):
            a = u * 0.215
            q = mid + v * 0.150
            c = crown(a, q)
            n = unit(np.array([c[0], 0.05, c[2] * 1.1]))
            return c + n * off
        OV = 30
        CREAM, EDGE_ = S(0.90, 0.85, 0.70) + (0.0,), S(0.16, 0.11, 0.075) + (0.0,)
        rings = []
        for k, off in ((0.02, 0.0030), (0.55, 0.0030), (0.93, 0.0030), (1.0, 0.0026), (1.02, -0.0010)):
            rings.append([g.vert(badge(math.cos(t) * k, math.sin(t) * k, off), CREAM if k < 0.95 else dim(CREAM, 0.7)) for t in np.linspace(0, TAU, OV, endpoint=False)])
        for i in range(len(rings) - 1):
            for j in range(OV):
                jj = (j + 1) % OV
                g.face((rings[i][j], rings[i + 1][j], rings[i + 1][jj], rings[i][jj]), [(0, 0), (0.004, 0), (0.004, 0.004), (0, 0.004)])
        g.face(rings[0], [(0, 0)] * OV)
        tube(g, [badge(math.cos(t) * 0.97, math.sin(t) * 0.97, 0.0032) for t in np.linspace(0, TAU, 40, endpoint=False)], 0.0021, 5, EDGE_, closed=True)
        shell = [badge(-0.10 + 0.44 * r * math.cos(w) * 0.78, 0.10 + 0.60 * r * math.sin(w) * 0.92, 0.0042) for w, r in zip(np.linspace(-0.4, 3.9 * math.pi, 46), np.linspace(1.0, 0.10, 46))]
        tube(g, shell, 0.0019, 5, S(0.62, 0.27, 0.07) + (0.0,))
        body = [badge(x, y, 0.0040) for x, y in ((-0.72, -0.56), (-0.40, -0.55), (0.0, -0.54), (0.38, -0.50), (0.58, -0.28), (0.66, 0.02))]
        tube(g, spline(body, 18), [0.0012 + 0.0012 * min(1.0, i / 6) for i in range(18)], 5, S(0.30, 0.20, 0.10) + (0.0,))
        for ex, ey in ((0.56, 0.42), (0.80, 0.36)):
            tube(g, [badge(0.66, 0.02, 0.0040), badge(ex, ey, 0.0040)], 0.0010, 4, S(0.30, 0.20, 0.10) + (0.0,))
        surface(g, lambda a, q: crown(a, 0.985) * np.array([1 - q, 1, 1 - q]) + np.array([0, 0.001 * q, 0]), 60, 2, dim(DYE, 0.8), lambda a, q: (a * 0.02, q * 0.02))
    else:
        surface(g, crown, 144, 22, tone, lambda a, q: (a * 0.20, q * 0.21), close=dim(DYE, 0.8))
    # its thickness and the sweatband inside the rim
    surface(g, lambda a, q: polar(a, [r0, r0 - 0.002, r0 - 0.006, r0 - 0.010][int(round(q * 3))], edge(a) + [0.0, -0.0022, -0.0018, 0.020][int(round(q * 3))]), 96, 4,
            lambda a, q, p: dim(DYE, 0.75 - 0.5 * q), lambda a, q: (a * 0.2, q * 0.02), inside=True)
    for k in range(6):
        a = k * math.pi / 3
        for s in (-1, 1):
            pts = []
            for q in np.linspace(0.015, 0.93, 20):
                p = crown(a, q)
                r = max(0.02, math.hypot(p[0], p[2] / FLAT))
                b = a + s * 0.0052 / r
                w = crown(b, q)
                pts.append(w + unit(np.array([w[0], (q * 1.4) * r, w[2]])) * 0.0004)
            stitches(g, pts)
        # an eyelet in the middle of each panel
        am = a + math.pi / 6
        if truck:
            continue
        p = crown(am, 0.56)
        n = unit(np.cross(crown(am + 0.02, 0.56) - crown(am - 0.02, 0.56), crown(am, 0.60) - crown(am, 0.52)))
        n = n if n @ np.array([p[0], 0.2, p[2]]) > 0 else -n
        e1 = unit(np.cross(n, np.array([0, 1.0, 0])))
        e2 = np.cross(n, e1)
        tube(g, [p + n * 0.0006 + (e1 * math.cos(t) + e2 * math.sin(t)) * 0.0046 for t in np.linspace(0, TAU, 12, endpoint=False)], 0.0015, 5, dim(DYE, 0.82), closed=True)
        turned(g, p - n * 0.001, p + n * 0.0008, [(0, 0.0036), (1, 0.0036)], 8, S(0.03, 0.03, 0.03) + (0.0,))
    stitches(g, [polar(a, r0 + 0.0008 + (0.0007 if abs((a + math.pi) % TAU - math.pi) > 1.1 else 0.0014), edge(a) + 0.011) for a in np.linspace(0, TAU, 72, endpoint=False)])
    # the covered button on top
    turned(g, (0, Z1 + 0.019, 0), (0, Z1 + 0.031, 0), [(0.0, 0.0135), (0.35, 0.0145), (0.75, 0.0115), (1.0, 0.004)], 16, dim(DYE, 0.95))
    # the peak: bent down at the sides, both faces, a thick edge and five rows of stitching
    def peak(u, v):
        a = u * A
        i = polar(a, r0 - 0.001, 0)
        w = math.sqrt(max(0.0, 1 - u * u))
        ox = math.sin(u * 1.42) / math.sin(1.42) * r0 * math.sin(A)
        oz = r0 * FLAT * math.cos(A) + (r0 * FLAT * (1 - math.cos(A)) + depth) * w ** 0.80
        x, z = i[0] + (ox - i[0]) * v, i[2] + (oz - i[2]) * v
        bend = -0.028 * (x / (r0 * math.sin(A))) ** 2
        return np.array([x, y0 + 0.012 + bend - 0.020 * w * v ** 1.2, z])

    def leaf(q, u):
        th = 0.0040
        if q <= 0.45:
            return peak(u, q / 0.45) + np.array([0, th / 2, 0])
        if q >= 0.55:
            return peak(u, 1 - (q - 0.55) / 0.45) - np.array([0, th / 2, 0])
        t = (q - 0.45) / 0.10 * math.pi
        p, b = peak(u, 1.0), peak(u, 0.96)
        d = p - b
        d = d / max(1e-6, np.linalg.norm(d))
        return p + d * 0.0026 * math.sin(t) + np.array([0, th / 2 * math.cos(t), 0])
    qs = [0, 0.08, 0.16, 0.25, 0.34, 0.41, 0.45, 0.48, 0.5, 0.52, 0.55, 0.60, 0.70, 0.82, 1.0]
    rows = []
    nu = 44
    for q in qs:
        k = (0.72 if q == 0 else 1.0) if q <= 0.45 else (0.86 if q < 0.55 else 0.50)
        rows.append([g.vert(leaf(q, 0.9995 * math.sin(math.pi / 2 * (2 * i / nu - 1))), dim(DYE, k)) for i in range(nu + 1)])
    for j in range(len(qs) - 1):
        for i in range(nu):
            f = (rows[j][i], rows[j + 1][i], rows[j + 1][i + 1], rows[j][i + 1])
            g.face(f, [(x * 0.009, qs[y] * 0.27) for x, y in ((i, j), (i, j + 1), (i + 1, j + 1), (i + 1, j))])
    for i in (0, nu):
        f = [r[i] for r in rows]
        g.face(f if i == 0 else f[::-1], [(0.001 * j, 0) for j in range(len(f))])
    for v in (0.24, 0.42, 0.60, 0.77, 0.92):
        stitches(g, [peak(math.sin(u), v) + np.array([0, 0.0023, 0]) for u in np.linspace(-1.36, 1.36, 44)])
    return g.mark("head")


def souwester():
    g = Worn().mat("kabat")
    y0 = 1.206
    r0 = body_r(y0) + 0.036

    def crown(a, q):
        t = q * math.pi / 2
        y = y0 + (Z1 + 0.032 - y0) * math.sin(t) ** 1.05
        r = r0 * max(0.0, math.cos(t)) ** 0.74
        d = (a + math.pi / 4) % (math.pi / 2) - math.pi / 4
        # four gores with a taped ridge over each seam
        r += 0.0030 * math.cos(d * 2) * math.sin(math.pi * q) + 0.0022 * smooth(0.0068, 0.0040, abs(d) * max(r, 0.01)) * smooth(1.0, 0.94, q)
        return polar(a, max(r, 0.005), y)

    def tone(a, q, p):
        d = (a + math.pi / 4) % (math.pi / 2) - math.pi / 4
        w = abs(d) * math.hypot(p[0], p[2])
        return dim(DYE, 1.0 - 0.30 * math.exp(-((w - 0.0066) / 0.0014) ** 2))
    surface(g, crown, 160, 24, tone, lambda a, q: (a * 0.21, q * 0.22), close=dim(DYE, 0.9))
    back = lambda a: 0.5 - 0.5 * math.cos(a)

    def brim(a, q):
        th = 0.0036
        if q <= 0.45:
            v, o = q / 0.45, th / 2
        elif q >= 0.55:
            v, o = 1 - (q - 0.55) / 0.45, -th / 2
        else:
            u = (q - 0.45) / 0.10 * math.pi
            v, o = 1 + 0.030 * math.sin(u), th / 2 * math.cos(u)
        b = back(a) ** 1.35
        w = 0.052 + 0.098 * b
        r = r0 - 0.003 + w * v * (1 - 0.10 * b * v)
        y = y0 + 0.001 + (0.017 * v ** 1.7) * (1 - b) ** 2 - 0.082 * b * v ** 1.15 - 0.016 * v * abs(math.sin(a)) ** 2
        return polar(a, r, y + o + 0.0022 * math.sin(a * 6 + 1.0) * v * v * b)
    qs = [0, 0.05, 0.12, 0.2, 0.28, 0.36, 0.41, 0.45, 0.475, 0.5, 0.525, 0.55, 0.59, 0.66, 0.75, 0.85, 1.0]
    surface(g, brim, 96, qs, lambda a, q, p: dim(DYE, (0.60 if q < 0.02 else 1.0) if q < 0.45 else (0.86 if q < 0.55 else 0.55 - 0.2 * (q > 0.95))),
            lambda a, q: (a * 0.24, q * 0.26), inside=True)
    for v in (0.22, 0.42, 0.62, 0.81, 0.93):
        stitches(g, [brim(a, 0.45 * v) + np.array([0, 0.0003, 0]) for a in np.linspace(0, TAU, 90, endpoint=False)])
    return g.mark("head")


def beret():
    g = Worn().mat("filc")
    y0 = 1.196
    lean = lambda p, k: np.array([p[0] - 0.034 * k, p[1] + (0.110 * p[0] - 0.006) * k + 0.030 * p[2] * k, p[2] - 0.010 * k])

    def cloth(a, q):
        # from the band out to the soft edge and back over the top
        pr = [(0.0, body_r(1.21) + 0.016, 1.212), (0.12, body_r(1.21) + 0.040, 1.222), (0.26, 0.228, 1.246), (0.36, 0.246, 1.268), (0.45, 0.246, 1.288),
              (0.54, 0.228, 1.308), (0.66, 0.180, 1.332), (0.80, 0.112, 1.352), (0.92, 0.046, 1.361), (1.0, 0.006, 1.363)]
        x = [p[0] for p in pr]
        r, y = float(np.interp(q, x, [p[1] for p in pr])), float(np.interp(q, x, [p[2] for p in pr]))
        k = smooth(0.0, 0.42, q)
        # soft folds fall from the band to the edge; the low side hangs in a deeper one
        r += 0.0042 * math.cos(a * 13 + math.sin(a * 2)) * smooth(0.30, 0.06, q) * smooth(0.0, 0.05, q)
        r += 0.0075 * math.sin(a * 3 + 0.8) * smooth(0.1, 0.4, q) * smooth(0.95, 0.5, q)
        y += 0.0060 * math.sin(a * 4 + 2.0) * smooth(0.12, 0.4, q) * smooth(0.9, 0.5, q)
        return lean(polar(a, r, y), k)
    surface(g, cloth, 96, 40, lambda a, q, p: dim(DYE, (0.55 + 0.45 * smooth(0.02, 0.36, q)) * (0.97 + 0.05 * fbm(p, 9, 6))), lambda a, q: (a * 0.2, q * 0.34), close=DYE)
    p = lean(np.array([0.0, 1.361, 0.0]), 1.0)
    tube(g, spline([p, p + np.array([0.001, 0.010, 0.0]), p + np.array([0.005, 0.021, 0.002])], 7), [0.0036 - 0.00016 * i for i in range(7)], 8, dim(DYE, 0.95))
    # the leather band, sewn on
    g.mat("leather")
    prof = [(0.004, 0.006), (0.0105, 0.004), (0.0125, 0.010), (0.0130, 0.018), (0.0110, 0.022), (0.002, 0.021)]
    surface(g, lambda a, q: polar(a, body_r(1.205) + prof[int(round(q * 5))][0], y0 + prof[int(round(q * 5))][1]), 80, 6,
            lambda a, q, p: S(0.13, 0.075, 0.045), lambda a, q: (q * 0.03, a * 0.2))
    return g.mark("head")


def cowboy():
    g = Worn().mat("filc")
    y0 = 1.224
    rc = body_r(1.232) + 0.027
    H = 0.176

    def crown(a, q):
        if q < 0.60:
            h = q / 0.60
            r = rc - 0.026 * h ** 1.5 - 0.004 * math.sin(math.pi * h)
            y = y0 + (H - 0.024) * h
            top = 0.0
        elif q < 0.74:
            u = (q - 0.60) / 0.14 * math.pi / 2
            r = rc - 0.026 - 0.026 * (1 - math.cos(u))
            y = y0 + H - 0.024 + 0.024 * math.sin(u)
            top = 0.0
        else:
            top = (q - 0.74) / 0.26
            r = (rc - 0.052) * (1 - top) + 0.004
            y = y0 + H + 0.004 * math.sin(math.pi * 0.5 * top)
        x, z = math.sin(a) * r, math.cos(a) * r
        # the long dent on top, one beside it on each side, all of them running from front to back
        along = smooth(-0.165, -0.06, z)
        y -= 0.046 * math.exp(-(x / 0.034) ** 2) * along * smooth(0.60, 0.82, q)
        for s in (-1, 1):
            d = (a - s * 1.18 + math.pi) % TAU - math.pi
            k = math.exp(-(d / 0.52) ** 2) * math.exp(-((q - 0.60) / 0.15) ** 2)
            r -= 0.030 * k
            y -= 0.004 * k
        y -= 0.020 * smooth(0.3, 0.75, q) * (0.5 - 0.5 * math.cos(a)) * (1 - smooth(0.8, 1.0, q))
        y += 0.008 * smooth(0.45, 0.75, q) * max(0.0, math.cos(a)) ** 2 * (1 - smooth(0.8, 1.0, q))
        r += 0.0014 * math.sin(a * 3 + 1.0) * (1 - top)
        return polar(a, max(0.002, r), y)

    def tone(a, q, p):
        k = 0.96 + 0.06 * fbm(p, 9, 3) - 0.22 * smooth(0.030, 0.0, abs(p[0])) * smooth(0.72, 0.85, q) + 0.05 * smooth(0.5, 0.68, q) * (1 - smooth(0.70, 0.80, q))
        return dim(DYE, k)
    surface(g, crown, 80, 36, tone, lambda a, q: (a * 0.17, q * 0.29), close=dim(DYE, 0.72))
    W = 0.132

    def lift(a, v):
        s = abs(math.sin(a))
        return 0.074 * smooth(0.45, 1.0, s) * v ** 2.1 - 0.020 * max(0.0, math.cos(a)) ** 2 * v ** 1.5 - 0.012 * max(0.0, -math.cos(a)) ** 2 * v ** 1.5

    def wide(a):
        # rolled up at the sides it does not stand out so far
        return W * (1 - 0.20 * smooth(0.45, 1.0, abs(math.sin(a))) - 0.06 * max(0.0, -math.cos(a)))

    def brim(a, q):
        th = 0.0050
        if q <= 0.45:
            v, o = q / 0.45, th / 2
        elif q >= 0.55:
            v, o = 1 - (q - 0.55) / 0.45, -th / 2
        else:
            u = (q - 0.45) / 0.10 * math.pi
            v, o = 1 + 0.026 * math.sin(u), th / 2 * math.cos(u)
        r = rc - 0.004 + wide(a) * v
        return polar(a, r, y0 + 0.002 + lift(a, min(v, 1.0)) + o + 0.0010 * math.sin(a * 5 + 2) * v)
    qs = [0, 0.05, 0.12, 0.2, 0.28, 0.36, 0.41, 0.45, 0.475, 0.5, 0.525, 0.55, 0.59, 0.66, 0.75, 0.85, 1.0]
    surface(g, brim, 96, qs, lambda a, q, p: dim(DYE, (0.62 if q < 0.02 else 0.98) if q < 0.45 else (0.80 if q < 0.55 else 0.66 - 0.2 * (q > 0.95))),
            lambda a, q: (a * 0.24, q * 0.28), inside=True)
    for v in (0.92, 0.965):
        stitches(g, [polar(a, rc - 0.004 + wide(a) * v, y0 + 0.0050 + lift(a, v) + 0.0010 * math.sin(a * 5 + 2) * v) for a in np.linspace(0, TAU, 88, endpoint=False)], 0.0008)
    # a plaited leather band, and its small buckle on the left
    g.mat("leather")
    HIDE = S(0.20, 0.105, 0.055) + (0.0,)
    for k in range(2):
        pts = [crown(a, 0.60 * (0.062 + 0.030 * math.sin(a * 22.0 + math.pi * k))) for a in np.linspace(0, TAU, 220, endpoint=False)]
        pts = [p + unit(np.array([p[0], 0, p[2]])) * (0.0022 + 0.0016 * math.cos(a * 22.0 + math.pi * k)) for p, a in zip(pts, np.linspace(0, TAU, 220, endpoint=False))]
        tube(g, pts, 0.0032, 5, dim(HIDE, 1.0 if k else 1.25), closed=True)
    g.mat("steel")
    at = 1.35
    p0 = crown(at, 0.60 * 0.062)
    out = unit(np.array([p0[0], 0.0, p0[2] / FLAT]))
    along = unit(np.cross(np.array([0, 1.0, 0]), out))
    c = p0 + out * 0.0068
    fr = [c + along * (0.0125 * math.copysign(abs(math.cos(t)) ** 0.5, math.cos(t))) + np.array([0, 0.0105 * math.copysign(abs(math.sin(t)) ** 0.5, math.sin(t)), 0]) for t in np.linspace(0, TAU, 20, endpoint=False)]
    SIL = S(0.72, 0.71, 0.68) + (0.0,)
    tube(g, fr, 0.0019, 6, SIL, closed=True)
    turned(g, c - out * 0.0010, c + out * 0.0022, [(0, 0.0072), (0.6, 0.0070), (1.0, 0.0030)], 14, SIL)
    return g.mark("head")


def trucker():
    return cap(True)


def kalauz():
    g = Worn().mat("filc")
    BRASS, BLACK = S(0.80, 0.60, 0.24), S(0.030, 0.028, 0.030)
    y0 = 1.200
    r0 = body_r(y0) + 0.024
    H = 0.150
    lift = lambda a: 0.018 * math.cos(a)             # the top slopes back
    rim = lambda a: y0 + 0.004 * math.cos(a)

    def wall(a, q):
        y = rim(a) + (H + lift(a)) * q
        r = r0 + 0.004 + 0.012 * q ** 1.4 + 0.0022 * math.sin(a * 5 + 0.7) * smooth(0.25, 0.8, q)
        # it holds its shape at the band and at the hoop on top, and gives a little between
        r -= 0.0050 * math.sin(math.pi * min(1.0, max(0.0, (q - 0.30) / 0.70)))
        return polar(a, r, y)

    def shade(a, q, p):
        d = abs((a + math.pi) % TAU - math.pi)
        seam = math.exp(-((math.pi - d) * r0 / 0.0022) ** 2)
        return dim(DYE, (0.97 + 0.05 * fbm(p, 9, 6)) * (1.0 - 0.35 * seam) * (0.62 + 0.38 * smooth(0.27, 0.36, q)))
    surface(g, wall, 96, [0.0, 0.10, 0.22, 0.30, 0.38, 0.5, 0.62, 0.74, 0.86, 0.95, 1.0], shade, lambda a, q: (a * 0.2, q * 0.16))
    # the flat top, sunk a little inside its hoop
    surface(g, lambda a, q: wall(a, 1.0) * np.array([1 - q, 0, 1 - q]) + np.array([0, wall(a, 1.0)[1] * (1 - q) + (y0 + H + 0.006) * q - 0.0045 * math.sin(math.pi * min(1.0, q * 2.2)) * (q < 0.46), 0]),
            96, [0.0, 0.03, 0.08, 0.16, 0.30, 0.50, 0.72, 0.94], lambda a, q, p: dim(DYE, 0.97 + 0.05 * fbm(p, 9, 6)), lambda a, q: (math.cos(a) * 0.2 * (1 - q), math.sin(a) * 0.2 * (1 - q)), close=DYE)
    tube(g, [wall(a, 0.995) + np.array([0, 0.0012, 0]) for a in np.linspace(0, TAU, 96, endpoint=False)], 0.0042, 7, dim(DYE, 0.80), closed=True)
    # inside: a leather sweatband
    g.mat("leather")
    surface(g, lambda a, q: polar(a, [r0 + 0.004, r0 + 0.001, r0 - 0.004, r0 - 0.008][int(round(q * 3))], rim(a) + [0.0, -0.0028, -0.0020, 0.022][int(round(q * 3))]), 80, 4,
            lambda a, q, p: S(0.10, 0.060, 0.038), lambda a, q: (a * 0.2, q * 0.03), inside=True)
    # the ribbed black band with two lines of braid
    out = lambda a, y, d: polar(a, r0 + 0.0052 + d + 0.0008 * math.sin(a * 5), rim(a) + y)
    prof = [(0.003, -0.001), (0.006, 0.0030), (0.0225, 0.0036), (0.039, 0.0030), (0.042, -0.001)]
    g.mat("filc")
    surface(g, lambda a, q: out(a, *prof[int(round(q * 4))]), 96, 5, lambda a, q, p: BLACK + (0.0,), lambda a, q: (a * 0.2, q * 0.04))
    g.mat("steel")
    for y in (0.0075, 0.0375):
        tube(g, [out(a, y, 0.0040) for a in np.linspace(0, TAU, 96, endpoint=False)], 0.0015, 5, BRASS, closed=True)
    # the peak: short, black and shining
    A, depth = 0.98, 0.062

    def peak(u, v):
        a = u * A
        i = polar(a, r0 + 0.004, 0)
        w = math.sqrt(max(0.0, 1 - u * u))
        ox = math.sin(u * 1.38) / math.sin(1.38) * r0 * math.sin(A)
        oz = r0 * FLAT * math.cos(A) + (r0 * FLAT * (1 - math.cos(A)) + depth) * w ** 0.78
        x, z = i[0] + (ox - i[0]) * v, i[2] + (oz - i[2]) * v
        return np.array([x, rim(a) + 0.005 - 0.034 * w * v ** 1.25 - 0.014 * (x / (r0 * math.sin(A))) ** 2, z])
    g.mat("leather")
    qs = [0, 0.12, 0.26, 0.38, 0.45, 0.48, 0.5, 0.52, 0.55, 0.66, 0.82, 1.0]

    def leaf(q, u):
        th = 0.0042
        if q <= 0.45:
            return peak(u, q / 0.45) + np.array([0, th / 2, 0])
        if q >= 0.55:
            return peak(u, 1 - (q - 0.55) / 0.45) - np.array([0, th / 2, 0])
        t = (q - 0.45) / 0.10 * math.pi
        p = peak(u, 1.0)
        d = unit(p - peak(u, 0.94))
        return p + d * 0.0030 * math.sin(t) + np.array([0, th / 2 * math.cos(t), 0])
    nu = 36
    rows = [[g.vert(leaf(q, 0.9995 * math.sin(math.pi / 2 * (2 * i / nu - 1))), mul4(BLACK, 1.5 if 0.45 <= q <= 0.55 else 1.0)) for i in range(nu + 1)] for q in qs]
    for j in range(len(qs) - 1):
        for i in range(nu):
            g.face((rows[j][i], rows[j + 1][i], rows[j + 1][i + 1], rows[j][i + 1]), [(x * 0.009, qs[y] * 0.15) for x, y in ((i, j), (i, j + 1), (i + 1, j + 1), (i + 1, j))])
    # the brass cord across it, twisted, from button to button
    g.mat("steel")
    ends = 0.92
    line = [out(a, 0.0125 - 0.0035 * math.cos(a / ends * math.pi / 2), 0.0085) for a in np.linspace(-ends, ends, 90)]
    for s in (0.0, math.pi):
        tube(g, [p + np.array([0, math.cos(i * 0.55 + s) * 0.0022, 0]) + unit(np.array([p[0], 0, p[2]])) * math.sin(i * 0.55 + s) * 0.0022 for i, p in enumerate(line)], 0.0025, 5, BRASS)
    for s in (-1, 1):
        a = s * (ends + 0.035)
        n = unit(np.array([math.sin(a), 0, math.cos(a) * FLAT]))
        p = out(a, 0.0125, 0.003)
        turned(g, p, p + n * 0.0110, [(0, 0.0086), (0.35, 0.0094), (0.75, 0.0074), (1.0, 0.002)], 14, BRASS)
    # the badge in front: a brass plate with a snail's shell on it
    def plate(u, v, d):
        p = wall(u * 0.165, 0.62 + v * 0.215)
        return p + unit(np.array([p[0] * 0.6, 0.0, p[2]])) * d
    form = [(math.copysign(abs(math.cos(t)) ** 0.55, math.cos(t)), math.copysign(abs(math.sin(t)) ** 0.62, math.sin(t)) * (1.0 + 0.16 * smooth(0.5, 0.0, abs(math.cos(t))) * (math.sin(t) > 0))) for t in np.linspace(0, TAU, 40, endpoint=False)]
    rings = [[g.vert(plate(x * k, y * k, d), mul4(BRASS, 1.0)) for x, y in form] for k, d in ((1.0, 0.0002), (1.0, 0.0042), (0.94, 0.0054), (0.5, 0.0054))]
    for i in range(3):
        for j in range(40):
            jj = (j + 1) % 40
            g.face((rings[i][j], rings[i + 1][j], rings[i + 1][jj], rings[i][jj]), [(0, 0), (0.004, 0), (0.004, 0.004), (0, 0.004)])
    g.face(rings[-1], [(0, 0)] * 40)
    DARK = mul4(BRASS, 0.35)
    tube(g, [plate(0.62 * r * math.cos(w) + 0.02, 0.62 * r * math.sin(w), 0.0058) for w, r in zip(np.linspace(-0.6, 4.2 * math.pi, 60), np.linspace(1.0, 0.08, 60))], 0.0016, 5, DARK)
    tube(g, [plate(x * 0.86, y * 0.86, 0.0056) for x, y in form], 0.0010, 4, DARK, closed=True)
    return g.mark("head")


def mul4(c, k):
    return tuple(min(1.0, x * k) for x in c)


ALL = {"kalauz": kalauz, "kalap": felt, "sapka": beanie, "baseball": cap, "eso": souwester, "svajci": beret, "cowboy": cowboy, "trucker": trucker}


def girth(g, y, strap, half=0.014):
    """How much wider than on a bare head (at its height) a strap has to be to go round the hat at the
    height y: sideways and front to back."""
    q = [(p[0], p[2] / FLAT, strap + body_r(p[1] - y + 1.205) - body_r(1.205)) for p in g.v if abs(p[1] - y) < half]
    if not q:
        return 1.0, 1.0
    sx = max(abs(x) / r for x, z, r in q if abs(x) > abs(z) * 1.6) if any(abs(x) > abs(z) * 1.6 for x, z, r in q) else 1.0
    sz = max(abs(z) / r for x, z, r in q if abs(z) > abs(x) * 1.6) if any(abs(z) > abs(x) * 1.6 for x, z, r in q) else 1.0
    k = max(math.hypot(x / sx, z / sz) / r for x, z, r in q)
    return sx * k, sz * k
