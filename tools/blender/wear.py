"""Csigaszedő: what the pickers put on for the night, modelled in Blender and exported to one GLB.

  blender -b --factory-startup --python tools/blender/wear.py -- assets/props/wear.glb [part ...]

  lampa0_*    the old headlamp: grey plastic, a chipped reflector, one side held with blue tape
  lampa1_*    the LED headlamp: a ribbed aluminium tube in a rubber cradle on an orange strap
  lampa2_*    the caver's lamp: a big yellow housing on a hinge, a cable and a battery box behind
  lampa3_*    the light bar: five lights in a curved black housing with orange ends, the battery pack behind

  csizma0..3_b/_j   the boots (boots.py), left and right, standing on the ground

  kabat1/2_log      the raincoats (coat.py), hanging by the hood from a peg at the origin
  kabat3_log        the duster on a wooden hanger

Each lamp has four parts: the lamp itself (origin where it sits on the strap, facing +z), _lencse its
glass (the game lights it up), _pant the strap as worn (in the head bone's space: y up, +z out of
the face) and _log the strap as it hangs from a peg (origin at the peg, down along -y; the lamp
goes to the bottom of the loop, LOG_Y below).
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy  # noqa: E402
import numpy as np  # noqa: E402
from boots import boot  # noqa: E402
from coat import coat, duster  # noqa: E402
from shapes import TAU, Geo, S, bake_ao, box, build, export, fbm, lathe, mix, mul, rod, rot, screw, smooth, spline, tris, tube, turned, unit, worn  # noqa: E402

ARGS = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
OUT = ARGS[0] if ARGS else "wear.glb"
ONLY = ARGS[1:]
LOG_Y = 0.315                          # from the peg down to the lamp on a hanging strap
HEAD0 = 0.805                          # where the head bone starts, above the ground
STRAP_Y = 1.205                        # the middle of the strap, above the ground


def body_r(z):
    """The bean's radius at height z (the same curve as in characters.py)."""
    t = (z - 0.30) / 1.04
    if t <= 0.0 or t >= 1.0:
        return 0.0
    base = (1.0 - abs(2.0 * t - 1.0) ** 2.4) ** (1.0 / 2.4)
    return (0.264 - 0.044 * t + 0.014 * math.exp(-((t - 0.22) / 0.16) ** 2)) * base


def on_head(a, h, off):
    """A point round the head: a from the front (radians, + towards x), h above the strap's middle."""
    r = body_r(STRAP_Y + h) + 0.03 + off
    return np.array([math.sin(a) * r, STRAP_Y - HEAD0 + h, math.cos(a) * r * 0.92])


def band(g, path, w, t, col, closed=False, rows=None, edges=()):
    """Webbing: path(s) -> (point, normal, across) for s in 0..1, w wide, t thick, col(s, q) with q
    -1..1 across. edges: where across the colour changes, so the stripes have sharp sides."""
    n = rows or 96
    top = [(-0.88, 1.0), (-0.62, 0.92), (-0.34, 1.0), (0.0, 0.93), (0.34, 1.0), (0.62, 0.92), (0.88, 1.0)]
    face = [(q, h, 0) for q, h in top if all(abs(q - e) > 0.03 for e in edges)]
    for e in edges:
        h = float(np.interp(e, [q for q, _ in top], [h for _, h in top]))
        face += [(e - 1e-4, h, -1), (e + 1e-4, h, 1)]
    face.sort(key=lambda k: k[0])
    sec = [(-1, 0.2, 0), (-0.97, 0.85, 0)] + face + [(0.97, 0.85, 0), (1, 0.2, 0), (0.95, 0.0, 0), (0.0, 0.0, 0), (-0.95, 0.0, 0)]
    R, L = [], [0.0]
    last = None
    for i in range(n if closed else n + 1):
        s = i / n
        p, nn, ac = path(s)
        row = [g.vert(p + ac * (q * w * 0.5) + nn * (h * t), col(s, q + side * 0.01)) for q, h, side in sec]
        R.append(row)
        if last is not None:
            L.append(L[-1] + float(np.linalg.norm(p - last)))
        last = p
    m = len(R)
    k = len(sec)
    for i in range(m if closed else m - 1):
        a, b = R[i], R[(i + 1) % m]
        u0 = L[i]
        u1 = L[i + 1] if i + 1 < m else L[i] + (L[1] - L[0])
        for j in range(k):
            jj = (j + 1) % k
            if sec[j][2] == -1 and sec[jj][2] == 1:
                continue
            v0, v1 = sec[j][0] * w * 0.5, sec[jj][0] * w * 0.5
            g.face((a[j], a[jj], b[jj], b[j]), [(u0, v0), (u0, v1), (u1, v1), (u1, v0)])
    if not closed:
        g.face(R[0][::-1], [(0, 0)] * k)
        g.face(R[-1], [(0, 0)] * k)


def worn_strap(g, w, t, col, edges=()):
    """The strap round the head."""
    def path(s):
        a = TAU * (s - 0.5)
        lean = 0.004 * math.cos(a)                 # a little higher at the back of the head
        p = on_head(a, -lean, 0.0)
        up = unit(on_head(a, 0.011, 0.0) - on_head(a, -0.011, 0.0))
        out = unit(np.array([math.sin(a), 0.0, math.cos(a) / 0.92]))
        return p, unit(out - up * (out @ up)), up
    band(g, path, w, t, col, closed=True, rows=112, edges=edges)


def dish(g, prof, seg, col, back=0.0007, **kw):
    """A thin bowl or lens turned from prof (rim .. middle), closed at the back so it shows from
    the front whichever way its faces are turned."""
    lathe(g, [(0.0, prof[-1][1] - back)] + [(r, y - back) for r, y in reversed(prof[:-1])] + list(prof), seg,
          (lambda t, k, l: col(t, max(0, k - len(prof)), l)) if callable(col) else col, close=False, **kw)


def loop_xy(s, twist=1.0):
    """The strap as it hangs from the peg: over it, down both sides, round the lamp at the bottom."""
    pts = [(-0.004, 0.0075), (0.006, 0.0068), (0.017, -0.010), (0.031, -0.060), (0.047, -0.135), (0.053, -0.205), (0.046, -0.262), (0.028, -0.299),
           (0.0, -LOG_Y - 0.004), (-0.030, -0.298), (-0.049, -0.258), (-0.055, -0.200), (-0.047, -0.130), (-0.031, -0.058), (-0.018, -0.010), (-0.004, 0.0075)]
    if loop_xy.c is None:
        loop_xy.c = spline(pts, 241)
    x = s * 240
    i = min(int(x), 239)
    return loop_xy.c[i] * (1 - (x - i)) + loop_xy.c[i + 1] * (x - i)


loop_xy.c = None


def hung_strap(g, w, t, col, z=0.0, edges=()):
    """The loop lies in a plane along the wall, its width sticking out from it; at the bottom it
    turns flat behind the lamp."""
    def path(s):
        p = loop_xy(s)
        d = unit(loop_xy(min(1.0, s + 0.004)) - loop_xy(max(0.0, s - 0.004)))
        n2 = np.array([d[1], -d[0]])                # outwards from the loop
        sag = 0.006 * math.sin(s * TAU * 2.0 + 0.6)
        turn = 0.35 * math.sin(s * TAU + 0.5)
        n = np.array([n2[0] * math.cos(turn), n2[1] * math.cos(turn), math.sin(turn)])
        dd = np.array([d[0], d[1], 0.0])
        return np.array([p[0], p[1], z + sag]), n, unit(np.cross(n, dd))
    band(g, path, w, t, col, closed=False, rows=120, edges=edges)


# ------------------------------------------------------------------ the old one

GREY = S(0.40, 0.41, 0.42)


def lampa0():
    g = Geo().mat("plastic")

    def grey(p, k=1.0):
        return mix(mul(GREY, k * (1 + 0.10 * fbm(p, 60, 3))), S(0.30, 0.24, 0.17), 0.45 * smooth(0.05, 0.6, fbm(p, 45, 9)))
    # the clip on the strap
    box(g, (0, 0, 0.0035), (0.050, 0.034, 0.007), 0.0025, None, lambda l, p: grey(p, 0.7))
    # a moulded housing: a flat box that swells into a round nose
    prof = [(0.0, 0.006), (0.020, 0.006), (0.0265, 0.008), (0.0285, 0.012), (0.0285, 0.020), (0.0262, 0.0265), (0.0262, 0.030), (0.0275, 0.0315), (0.0275, 0.0355),
            (0.0262, 0.037), (0.0215, 0.037), (0.0208, 0.0345)]
    M = np.array([[1, 0, 0], [0, 0, 1], [0, 1, 0]], float)

    def sq(th, k):
        # square shoulders at the back, a true circle at the nose
        q = max(0.0, 1.0 - (k - 1) / 5.0) if k >= 1 else 1.0
        m = max(abs(math.cos(th)), abs(math.sin(th)))
        return prof[k][0] * (1 / m - 1) * 0.30 * q
    lathe(g, prof, 40, lambda t, k, l: grey((l[0], l[1] + 0.3, l[2])), M=M, rmod=sq, close=False)
    for a in np.linspace(0, TAU, 30, endpoint=False):          # the ribbed ring you turn it on with
        box(g, (math.cos(a) * 0.0277, math.sin(a) * 0.0277, 0.0335), (0.0014, 0.0022, 0.0042), 0.0004, rot((0, 0, 1), a), grey((a, 0, 0), 0.8))
    # the reflector
    g.mat("steel")
    ref = [(0.0211, 0.0350), (0.0195, 0.0318), (0.0165, 0.0280), (0.0120, 0.0250), (0.0060, 0.0235), (0.0, 0.0232)]
    dish(g, ref, 32, lambda t, k, l: mix(S(0.78, 0.77, 0.72), S(0.42, 0.33, 0.2), 0.5 * smooth(0.0, 0.5, fbm(l, 70, 5))), M=M)
    # blue tape holding one side together, its end lifting
    g.mat("rubber")
    blue = S(0.10, 0.24, 0.52)
    for q, (x, ang) in enumerate(((0.0150, 0.10), (0.0185, -0.05))):
        pts = [(x + ang * y * 0.6, y, z) for y, z in ((-0.0190, 0.0000), (-0.0312, 0.0045), (-0.0318, 0.0150), (-0.0296, 0.0250), (-0.0150, 0.0268))]
        pts = [(x - 0.0005, 0.0, -0.0006 - 0.0004 * q)] + pts
        pts += [(x + 0.002, 0.0310 if q else 0.0305, 0.0215), (x, 0.0318, 0.0120), (x, 0.0300, 0.0035), (x - 0.0005, 0.0100, -0.0006 - 0.0004 * q)]
        pts = [p for i, p in enumerate(pts) if i != 5]
        tube(g, spline(pts, 40), 0.0070, 4, lambda i, j, p: mul(blue, 0.9 + 0.2 * fbm(p, 60, q)), ry=0.0006, up=lambda i: (0, 0.3, 1), square=1.0, caps="flat")
    # the little bulb
    g.mat("enamel")
    lathe(g, [(0.0022, 0.0235), (0.0024, 0.0262), (0.0034, 0.0285), (0.0032, 0.0308), (0.0018, 0.0322), (0.0, 0.0326)], 12, S(0.95, 0.88, 0.62), M=M, close=False)
    lens = Geo().mat("lens")
    dish(lens, [(0.0208, 0.0350), (0.0150, 0.0362), (0.0080, 0.0367), (0.0, 0.0368)], 32, lambda t, k, l: (0.86, 0.86, 0.78, 0.20 + 0.16 * smooth(0.1, 0.5, fbm(l, 90, 2))), M=M)

    def web(s, q):
        c = S(0.27, 0.27, 0.28) if abs(q) > 0.45 else S(0.44, 0.13, 0.11)       # a faded red stripe
        return mix(c, S(0.42, 0.37, 0.30), 0.35 * smooth(-0.1, 0.6, fbm((s * 30, q, 1.0), 1.0, 2)))
    p = Geo().mat("canvas")
    worn_strap(p, 0.024, 0.0022, web, (-0.45, 0.45))
    p.mat("plastic")
    for a in (2.2, 2.32):                                                        # the buckle that takes it in
        q = on_head(a, 0, 0.003)
        box(p, q, (0.005, 0.033, 0.004), 0.0012, rot((0, 1, 0), a), S(0.10, 0.10, 0.11))
    h = Geo().mat("canvas")
    hung_strap(h, 0.021, 0.0022, web, edges=(-0.45, 0.45))
    return [build("lampa0", g), build("lampa0_lencse", lens), build("lampa0_pant", p), build("lampa0_log", h)]


# ------------------------------------------------------------------ the LED one

def lampa1():
    g = Geo().mat("rubber")
    blk = S(0.085, 0.085, 0.09)
    # a rubber cradle with two loops round the tube
    box(g, (0, 0, 0.0045), (0.062, 0.034, 0.009), 0.0035, None, blk)
    for sx in (-1, 1):
        ring = [(sx * 0.0265, math.sin(a) * 0.0158, 0.0215 + math.cos(a) * 0.0158) for a in np.linspace(0, TAU, 26, endpoint=False)]
        tube(g, ring, 0.0062, 8, blk, closed=True, ry=0.0024, up=lambda i, r=ring: np.array(r[i]) - np.array([ring[i][0], 0, 0.0215]), square=0.8)
        for q in (-1, 1):
            box(g, (sx * 0.0265, q * 0.0105, 0.0095), (0.0125, 0.006, 0.008), 0.0015, None, blk)
    # the aluminium tube, lying across, with cooling fins and a knurled cap
    g.mat("steel")
    alu = S(0.60, 0.61, 0.63)

    def met(t, k, p):
        return mix(mul(alu, 1 + 0.08 * fbm(p, 50, 1)), S(0.30, 0.30, 0.31), 0.35 * smooth(0.2, 0.7, fbm(p, 40, 6)))
    X = 0.049
    prof = [(0.0, 0.0105)]
    n = 0
    for a, b, r in ((-1.0, -0.90, 0.0128), (-0.90, -0.40, 0.0132), (-0.40, 0.42, 0.0137), (0.42, 0.50, 0.0118), (0.50, 0.98, 0.0134), (0.98, 1.0, 0.0118)):
        m = {(-0.90, -0.40): 5, (0.50, 0.98): 0}.get((a, b), 0)
        if m:                                       # fins
            for i in range(m):
                q0 = a + (b - a) * i / m
                q1 = a + (b - a) * (i + 0.55) / m
                q2 = a + (b - a) * (i + 1) / m
                prof += [((q0 + 1) / 2, r + 0.0010), ((q1 + 1) / 2, r + 0.0010), ((q1 + 1) / 2 + 0.002, r - 0.0022), ((q2 + 1) / 2 - 0.002, r - 0.0022)]
        else:
            prof += [((a + 1) / 2 + 0.001, r - 0.0006), ((a + 1) / 2 + 0.010, r), ((b + 1) / 2 - 0.010, r), ((b + 1) / 2 - 0.001, r - 0.0006)]
        n += 1
    prof = sorted(prof, key=lambda q: q[0])
    turned(g, (-X, 0, 0.0215), (X, 0, 0.0215), prof, 26, met)
    for i in range(20):                             # knurling on the cap
        a = TAU * i / 20
        tube(g, [(X * 0.54, math.sin(a) * 0.0136, 0.0215 + math.cos(a) * 0.0136), (X * 0.94, math.sin(a) * 0.0136, 0.0215 + math.cos(a) * 0.0136)], 0.0008, 4, alu, caps="flat")
    # the head: a round bezel pointing forward
    M = np.array([[1, 0, 0], [0, 0, 1], [0, 1, 0]], float)
    lathe(g, [(0.0, 0.0300), (0.0145, 0.0300), (0.0158, 0.0318), (0.0160, 0.0350), (0.0152, 0.0364), (0.0128, 0.0366), (0.0120, 0.0350), (0.0085, 0.0322), (0.0040, 0.0312), (0.0, 0.0311)],
          30, met, M=M, close=False)
    for a in np.linspace(0, TAU, 8, endpoint=False):
        box(g, (math.cos(a) * 0.0154, math.sin(a) * 0.0154, 0.0362), (0.0030, 0.0040, 0.0018), 0.0005, rot((0, 0, 1), a), mul(alu, 0.9))
    g.mat("rubber")                                 # the switch, a green rubber dot
    turned(g, (-0.002, 0.0125, 0.0215), (-0.002, 0.0150, 0.0215), [(0, 0.0052), (0.5, 0.0052), (1, 0.0036)], 14, S(0.16, 0.45, 0.25))
    # the LED: a yellow square on its white star
    g.mat("enamel")
    lathe(g, [(0.0052, 0.0313), (0.0050, 0.0318), (0.0, 0.0318)], 16, S(0.90, 0.90, 0.88), M=M, close=False)
    box(g, (0, 0, 0.0322), (0.0036, 0.0036, 0.0010), 0.0003, None, S(0.93, 0.80, 0.14))
    lens = Geo().mat("lens")
    dish(lens, [(0.0126, 0.0352), (0.0090, 0.0358), (0.0045, 0.0361), (0.0, 0.0362)], 28, (0.88, 0.92, 0.95, 0.12), M=M)

    def web(s, q):
        # orange webbing, black selvedges and a pair of black lines
        return S(0.09, 0.09, 0.095) if abs(q) > 0.80 or 0.14 < abs(q) < 0.30 else S(0.92, 0.36, 0.05)
    EDG = (-0.80, -0.30, -0.14, 0.14, 0.30, 0.80)
    p = Geo().mat("canvas")
    worn_strap(p, 0.026, 0.0022, web, EDG)
    p.mat("rubber")
    q = on_head(math.pi * 0.72, 0, 0.003)
    box(p, q, (0.030, 0.034, 0.004), 0.0012, rot((0, 1, 0), math.pi * 0.72), blk)
    h = Geo().mat("canvas")
    hung_strap(h, 0.023, 0.0022, web, edges=EDG)
    return [build("lampa1", g), build("lampa1_lencse", lens), build("lampa1_pant", p), build("lampa1_log", h)]


# ------------------------------------------------------------------ the caver's lamp

YEL = S(0.93, 0.66, 0.06)


def curl(a, b, n, r, sag=0.0, k=9):
    """A curly cable from a to b."""
    a, b = np.asarray(a, float), np.asarray(b, float)
    out = []
    m = n * k
    d = unit(b - a)
    x = unit(np.cross(d, (0, 1, 0.2)))
    y = np.cross(d, x)
    for i in range(m + 1):
        t = i / m
        e = smooth(0, 0.08, t) * smooth(1, 0.92, t)
        an = TAU * n * t
        out.append(a + (b - a) * t + (x * math.cos(an) + y * math.sin(an)) * r * e + np.array([0, -sag * 4 * t * (1 - t), 0]))
    return out


def battery(g, at, M, w=0.074):
    """The box with the batteries, its lid held by a clip, three little lights."""
    at = np.asarray(at, float)

    def P(l):
        return M @ np.asarray(l, float) + at
    g.mat("plastic")
    box(g, P((0, 0, 0.013)), (w, 0.044, 0.026), 0.006, M, lambda l, p: mul(YEL, 1 + 0.08 * fbm(p, 40, 2)))
    box(g, P((0, 0, 0.013)), (w + 0.0016, 0.0455, 0.0035), 0.0012, M, S(0.08, 0.08, 0.085))
    box(g, P((0, 0.0225, 0.014)), (0.020, 0.004, 0.015), 0.0012, M, S(0.08, 0.08, 0.085))
    for i in range(3):
        c = [S(0.15, 0.75, 0.2), S(0.15, 0.75, 0.2), S(0.75, 0.1, 0.06)][i]
        turned(g, P((w * 0.28 + i * 0.006, -0.008, 0.0255)), P((w * 0.28 + i * 0.006, -0.008, 0.0275)), [(0, 0.0018), (0.6, 0.0017), (1, 0.0008)], 8, c)
    for i in range(5):
        box(g, P((-w * 0.22 + i * 0.006, 0.0, 0.0262)), (0.0024, 0.026, 0.0012), 0.0005, M, mul(YEL, 0.85))


def lampa2():
    g = Geo().mat("plastic")
    blk = S(0.075, 0.075, 0.08)

    def yel(t, k, p):
        return mix(mul(YEL, 1 + 0.06 * fbm(p, 40, 3)), S(0.35, 0.25, 0.13), 0.5 * smooth(0.12, 0.65, fbm(p, 34, 7)))
    # the hinge on the strap
    box(g, (0, 0, 0.004), (0.060, 0.044, 0.008), 0.003, None, blk)
    for sx in (-1, 1):
        box(g, (sx * 0.0405, -0.004, 0.019), (0.006, 0.026, 0.034), 0.0022, rot((1, 0, 0), 0.12), blk)
        turned(g, (sx * 0.0435, 0.0, 0.028), (sx * 0.0500, 0.0, 0.028), [(0, 0.0105), (0.7, 0.0102), (1, 0.0080)], 16, blk)
        for i in range(8):
            a = TAU * i / 8
            box(g, (sx * 0.0475, math.sin(a) * 0.0100, 0.028 + math.cos(a) * 0.0100), (0.0050, 0.0022, 0.0030), 0.0006, rot((1, 0, 0), -a), blk)
    M = np.array([[1, 0, 0], [0, 0, 1], [0, 1, 0]], float) @ rot((1, 0, 0), 0.0)
    T = rot((1, 0, 0), 0.10)                        # nodding down a little

    def fwd(M0):
        return T @ M0
    at = (0, 0.0005, 0.010)
    # the housing: a drum with a flat top, a black bumper round the glass
    prof = [(0.0, 0.004), (0.026, 0.004), (0.0325, 0.007), (0.0350, 0.013), (0.0352, 0.031), (0.0340, 0.034)]

    def flat(th, k):
        s = math.sin(th)
        return -prof[k][0] * 0.13 * smooth(0.62, 0.98, abs(s))
    lathe(g, prof, 48, yel, at, fwd(M), rmod=flat, close=False)
    for i in range(6):                              # cooling ribs on the top
        x = -0.0175 + 0.007 * i
        q = T @ np.array([x, 0.0315, 0.020]) + np.array(at)
        box(g, q, (0.0026, 0.0045, 0.021), 0.0008, T, mul(YEL, 0.92))
    g.mat("rubber")
    lathe(g, [(0.0330, 0.0310), (0.0385, 0.0318), (0.0398, 0.0350), (0.0396, 0.0405), (0.0372, 0.0432), (0.0310, 0.0432), (0.0300, 0.0400)], 48, blk, at, fwd(M), close=False)
    for a in np.linspace(0, TAU, 6, endpoint=False) + 0.5:
        q = T @ np.array([math.cos(a) * 0.0390, math.sin(a) * 0.0390, 0.0375]) + np.array(at)
        box(g, q, (0.0050, 0.0110, 0.0120), 0.0018, T @ rot((0, 0, 1), a), blk)
    g.mat("steel")
    dish(g, [(0.0304, 0.0408), (0.0290, 0.0370), (0.0245, 0.0310), (0.0180, 0.0270), (0.0100, 0.0250), (0.0, 0.0246)], 40, S(0.80, 0.80, 0.79), at=at, M=fwd(M))
    g.mat("plastic")                                # the turning switch
    turned(g, (0.012, -0.0335, 0.024), (0.012, -0.0400, 0.023), [(0, 0.0088), (0.7, 0.0085), (1, 0.0070)], 14, S(0.62, 0.10, 0.06))
    # three LEDs in the bottom of the reflector
    g.mat("enamel")
    for i in range(3):
        an = TAU * i / 3 + math.pi / 2
        q = T @ np.array([math.cos(an) * 0.0085, math.sin(an) * 0.0085, 0.0262]) + np.array(at)
        box(g, q, (0.0062, 0.0062, 0.0014), 0.0005, T @ rot((0, 0, 1), an), S(0.93, 0.82, 0.20))
    lens = Geo().mat("lens")
    dish(lens, [(0.0304, 0.0412), (0.0230, 0.0434), (0.0120, 0.0446), (0.0, 0.0450)], 40, (0.86, 0.92, 0.96, 0.12), at=at, M=fwd(M))

    def web(s, q):
        if abs(q) > 0.90:
            return S(0.12, 0.12, 0.12)
        return S(0.88, 0.88, 0.80) if abs(q) < 0.17 else S(0.15, 0.17, 0.19)      # a reflecting thread down the middle
    p = Geo().mat("canvas")
    worn_strap(p, 0.030, 0.0026, web, (-0.90, -0.17, 0.17, 0.90))
    # the battery box at the back of the head, and the curly cable along the side to it
    a = math.pi
    q = on_head(a, 0, 0.002)
    battery(p, q, rot((0, 1, 0), a))
    p.mat("rubber")
    side = []
    m = 220
    for i in range(m + 1):
        t = i / m
        an = 0.26 + (math.pi - 0.26 - 0.20) * t
        c = on_head(an, 0.017, 0.0070)
        out = unit(np.array([math.sin(an), 0, math.cos(an)]))
        e = smooth(0.0, 0.10, t) * smooth(1.0, 0.90, t)
        w = TAU * 26 * t
        side.append(c + (np.array([0, 1, 0]) * math.cos(w) + out * math.sin(w)) * 0.0042 * e)
    side = [np.array([0.030, 0.400 + 0.014, on_head(0, 0, 0)[2] + 0.020])] + side
    tube(p, side, 0.0016, 5, S(0.07, 0.07, 0.075))
    h = Geo().mat("canvas")
    hung_strap(h, 0.027, 0.0026, web, edges=(-0.90, -0.17, 0.17, 0.90))
    battery(h, (0.0, -0.055, -0.006), rot((0, 0, 1), 0.10), 0.066)
    h.mat("rubber")
    tube(h, curl((0.028, -0.080, 0.004), (0.036, -LOG_Y + 0.030, 0.010), 17, 0.0042), 0.0016, 5, S(0.07, 0.07, 0.075))
    return [build("lampa2", g), build("lampa2_lencse", lens), build("lampa2_pant", p), build("lampa2_log", h)]


# ------------------------------------------------------------------ the light bar

def lampa3():
    """Five lights in a curved bar that runs round the forehead."""
    blk = S(0.070, 0.072, 0.080)
    orange = S(0.90, 0.33, 0.04)
    z0 = on_head(0, 0, 0)[2]
    R = body_r(STRAP_Y) + 0.03
    WIDE = 0.64                                     # how far round it goes, to either side

    def arc(a, off):
        """A point on the arc round the head and the ways out of it and along it."""
        p = np.array([math.sin(a) * (R + off), 0.0, math.cos(a) * (R * 0.92 + off) - z0])
        out = unit(np.array([math.sin(a), 0.0, math.cos(a) / 0.95]))
        return p, out, np.array([out[2], 0.0, -out[0]])

    def bar(g, prof, a0, a1, n, col, ends=True):
        """prof (out, up) swept along the arc."""
        rows = []
        for i in range(n + 1):
            a = a0 + (a1 - a0) * i / n
            p, out, _ = arc(a, 0.0)
            rows.append([g.vert(p + out * o + np.array([0, u, 0]), col(a, o, u)) for o, u in prof])
        k = len(prof)
        for i in range(n):
            for j in range(k):
                jj = (j + 1) % k
                g.face((rows[i][j], rows[i][jj], rows[i + 1][jj], rows[i + 1][j]), [(i * 0.01, j * 0.01), (i * 0.01, j * 0.01 + 0.01), (i * 0.01 + 0.01, j * 0.01 + 0.01), (i * 0.01 + 0.01, j * 0.01)])
        if ends:
            g.face(rows[0][::-1], [(0, 0)] * k)
            g.face(rows[-1], [(0, 0)] * k)

    g = Geo().mat("rubber")
    # the soft pad between it and the forehead
    bar(g, [(0.002, -0.0145), (0.0045, -0.0165), (0.0080, -0.0165), (0.0080, 0.0165), (0.0045, 0.0165), (0.002, 0.0145)], -WIDE * 0.94, WIDE * 0.94, 34, lambda a, o, u: blk)
    g.mat("steel")

    def body(a, o, u):
        return mix(blk, S(0.24, 0.24, 0.26), 0.55 * smooth(0.45, 0.75, fbm((a * 0.3, o, u), 60, 5)) * (1.0 if o > 0.024 else 0.3))
    # the housing, open in front: a channel with the lights in it
    prof = [(0.0080, -0.0170), (0.0205, -0.0170), (0.0270, -0.0150), (0.0298, -0.0125), (0.0298, -0.0108), (0.0215, -0.0088),
            (0.0215, 0.0088), (0.0298, 0.0108), (0.0298, 0.0125), (0.0270, 0.0150), (0.0205, 0.0170), (0.0080, 0.0170)]
    bar(g, prof, -WIDE, WIDE, 44, body)
    # cooling fins above and below
    n = 30
    for i in range(n):
        a = -WIDE * 0.90 + 2 * WIDE * 0.90 * i / (n - 1)
        p, out, along = arc(a, 0.0165)
        M = np.stack([along, (0, 1, 0), out], axis=1)
        for s in (-1, 1) if abs(a) > 0.075 else (-1,):         # (the switch sits on top in the middle)
            box(g, p + np.array([0, s * 0.0186, 0]), (0.0030, 0.0042, 0.0165), 0.0006, M, mul(blk, 1.15))
    # five deep round reflectors
    for i in range(5):
        a = (i - 2) * 0.232
        p, out, along = arc(a, 0.0216)
        M = np.stack([along, out, np.cross(along, out)], axis=1)
        g.mat("steel")
        dish(g, [(0.0086, 0.0062), (0.0074, 0.0034), (0.0052, 0.0016), (0.0, 0.0009)], 22, S(0.82, 0.82, 0.82), at=p, M=M)
        g.mat("enamel")
        box(g, p + out * 0.0018, (0.0044, 0.0044, 0.0014), 0.0004, np.stack([along, (0, 1, 0), out], axis=1), S(0.93, 0.82, 0.20))
    # orange ends with a screw each, the bracket's bolts, the switch on top
    g.mat("plastic")
    for s in (-1, 1):
        cap = [(0.0072, -0.0184), (0.0215, -0.0184), (0.0290, -0.0158), (0.0316, -0.0125), (0.0316, 0.0125), (0.0290, 0.0158), (0.0215, 0.0184), (0.0072, 0.0184)]
        bar(g, cap, s * (WIDE - 0.045), s * (WIDE + 0.012), 4, lambda a, o, u: mix(orange, S(0.45, 0.2, 0.08), 0.4 * smooth(0.3, 0.8, fbm((a, o, u), 50, 9))))
        small = [(0.0090, -0.0130), (0.0205, -0.0130), (0.0250, -0.0090), (0.0250, 0.0090), (0.0205, 0.0130), (0.0090, 0.0130)]
        bar(g, small, s * (WIDE + 0.012), s * (WIDE + 0.034), 2, lambda a, o, u: mul(orange, 0.9))
        p, out, along = arc(s * (WIDE - 0.018), 0.0316)
        g.mat("steel")
        screw(g, p, out, 0.0036)
        g.mat("plastic")
    p, out, along = arc(0.0, 0.0165)
    box(g, p + np.array([0, 0.0185, 0]), (0.034, 0.0050, 0.0170), 0.0018, None, S(0.10, 0.10, 0.11))
    g.mat("rubber")
    turned(g, p + np.array([-0.006, 0.0200, 0]), p + np.array([-0.006, 0.0236, 0]), [(0, 0.0056), (0.6, 0.0055), (1, 0.0040)], 16, orange)
    turned(g, p + np.array([0.0085, 0.0200, 0]), p + np.array([0.0085, 0.0222, 0]), [(0, 0.0022), (0.6, 0.0021), (1, 0.0012)], 10, S(0.15, 0.75, 0.2))
    # one long pane over the lights
    lens = Geo().mat("lens")
    bar(lens, [(0.0284, -0.0102), (0.0296, -0.0100), (0.0302, 0.0), (0.0296, 0.0100), (0.0284, 0.0102)], -WIDE + 0.047, WIDE - 0.047, 40, lambda a, o, u: (0.90, 0.92, 0.94, 0.12))

    def web(s, q):
        if abs(q) > 0.86:
            return S(0.09, 0.09, 0.095)
        return S(0.92, 0.36, 0.05) if 0.40 < abs(q) < 0.62 else S(0.13, 0.135, 0.145)
    EDG = (-0.86, -0.62, -0.40, 0.40, 0.62, 0.86)
    p = Geo().mat("canvas")
    worn_strap(p, 0.032, 0.0026, web, EDG)
    # a flat battery pack at the back, a cable to it along either side
    q = on_head(math.pi, 0, 0.002)
    M = rot((0, 1, 0), math.pi)
    p.mat("plastic")

    def pack(g_, at, M_):
        at = np.asarray(at, float)
        g_.mat("plastic")
        for i in (-1, 0, 1):                        # three cells side by side under one shell
            a = at + M_ @ np.array([i * 0.0235, 0, 0.0125])
            box(g_, a, (0.0245, 0.050, 0.0235), 0.0085, M_, blk)
        box(g_, at + M_ @ np.array([0, 0, 0.0040]), (0.082, 0.054, 0.0080), 0.0030, M_, mul(blk, 1.2))
        box(g_, at + M_ @ np.array([0, 0.0, 0.0125]), (0.0745, 0.0070, 0.0252), 0.0030, M_, orange)
        for i in range(4):
            c = S(0.15, 0.75, 0.2) if i < 3 else S(0.12, 0.2, 0.12)
            a = at + M_ @ np.array([-0.0090 + i * 0.006, -0.0150, 0.0240])
            box(g_, a, (0.0036, 0.0016, 0.0012), 0.0004, M_, c)
    pack(p, q, M)
    p.mat("rubber")
    for s in (-1, 1):
        side = []
        for i in range(41):
            t = i / 40
            an = s * (WIDE + 0.03 + (math.pi - 0.16 - WIDE - 0.03) * t)
            lift = 0.012 * smooth(0.0, 0.12, t) * smooth(1.0, 0.86, t)
            side.append(on_head(an, lift, 0.0065 + 0.006 * (1 - smooth(0.0, 0.10, t))))
        tube(p, side, 0.0021, 6, S(0.07, 0.07, 0.075))
        for t in (0.30, 0.68):                      # held by loops of the webbing
            an = s * (WIDE + 0.03 + (math.pi - 0.16 - WIDE - 0.03) * t)
            box(p, on_head(an, 0.010, 0.0066), (0.0100, 0.0125, 0.0062), 0.0020, rot((0, 1, 0), an), S(0.13, 0.135, 0.145))
    h = Geo().mat("canvas")
    hung_strap(h, 0.028, 0.0026, web, edges=EDG)
    pack(h, (0.0, -0.058, -0.004), rot((0, 0, 1), -0.07))
    h.mat("rubber")
    tube(h, spline([(0.034, -0.082, 0.008), (0.052, -0.140, 0.014), (0.060, -0.215, 0.012), (0.066, -0.285, 0.004)], 24), 0.0021, 6, S(0.07, 0.07, 0.075))
    return [build("lampa3", g), build("lampa3_lencse", lens), build("lampa3_pant", p), build("lampa3_log", h)]


def csizmak():
    out = []
    for tier in range(4):
        for side, nm in ((1, "b"), (-1, "j")):
            out.append(build("csizma%d_%s" % (tier, nm), boot(tier, side), smooth_angle=62))
    return out


def kabatok():
    return [build("kabat%d_log" % tier, coat(tier), smooth_angle=70, weighted=False, recalc=False) for tier in (1, 2)] + \
        [build("kabat3_log", duster(), smooth_angle=70, weighted=False, recalc=False)]


ALL = [lampa0, lampa1, lampa2, lampa3, csizmak, kabatok]


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    done = []
    for fn in ALL:
        if ONLY and fn.__name__ not in ONLY:
            continue
        parts = fn()
        if fn in (csizmak, kabatok):
            for o in parts:
                bake_ao([o], 0.75, 24, 0.05)
        else:                                   # a lamp darkens itself; the straps lie in other spaces
            bake_ao(parts[:1], 0.8, 32, 0.03)
            for o in parts[2:]:
                bake_ao([o], 0.7, 24, 0.03)
        for o in parts:
            print("part %-16s %6d tris  %s" % (o.name, tris(o), [m.name for m in o.data.materials]))
        done += parts
    export(OUT, done)
    print("exported", OUT)


main()
