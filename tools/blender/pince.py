"""Csigaszedő: the old cellar's doorways and steps and what stands in it (pince_butor.py), modelled in
Blender and exported to one GLB.

  blender -b --factory-startup --python tools/blender/pince.py -- assets/props/pince.glb [part ...]

  pince_kapu      a doorway through a wall 60 cm thick: jambs and arch of dressed stone, a worn sill;
                  the way through runs along x
  pince_szarny_b  its two leaves of open laths, shut, each about its own pin; they hang on the -x face:
  pince_szarny_j  the first at HINGE (z below 0), the second at the same place with z above 0
  pince_gyam      the stone a rib of the vault springs from: its back at x = 0, looking towards +x
  pince_fok1..3   a step of the stairs, its nose at z = 0, its tread at y = 0; one climbs towards +z

Materials are named as in scripts/gear.gd; metres, y up.
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy  # noqa: E402
import numpy as np  # noqa: E402
from epulet import grow  # noqa: E402
import pince_butor  # noqa: E402
from shapes import S, TAU, Geo, bake_ao, board, box, build, export, fbm, loft, mix, mul, rod, screw, smooth, tris, tube  # noqa: E402
from shed import iron, wood_tone  # noqa: E402

ARGS = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
OUT = ARGS[0] if ARGS else "pince.glb"
ONLY = ARGS[1:]

HALF, SPRING, CROWN = 0.77, 1.50, 1.90           # half the clear width, where the arch begins, its top
DEEP = 0.335                                     # from the middle of the wall to the face of the stones
RISE = CROWN - SPRING
RAD = (HALF ** 2 + RISE ** 2) / (2 * RISE)
CY = CROWN - RAD
OPEN = math.asin(HALF / RAD)                     # the arch goes this far either side of straight up
PIN = 0.805                                      # the pins of the leaves: |z|, and how far they stand off the stone
OFF = 0.026
KO = S(0.60, 0.555, 0.475)
LATH = S(0.40, 0.31, 0.215)


def hewn(g, quad, x0, x1, col, seed, r=0.013, rough=0.0045, joint=0.0045, foot=0.0):
    """A dressed stone: the outline quad (z, y; four corners, anticlockwise) from x0 to x1, its arrises worn
    round, its faces as the chisel left them. foot: how high the floor is, where the damp comes from."""
    Q = np.array(grow(quad, -joint))
    x0, x1 = x0 + (joint if x0 > -DEEP + 0.01 else 0), x1 - (joint if x1 < DEEP - 0.01 else 0)
    Ls = 0.5 * (np.linalg.norm(Q[1] - Q[0]) + np.linalg.norm(Q[2] - Q[3]))
    Lt = 0.5 * (np.linalg.norm(Q[3] - Q[0]) + np.linalg.norm(Q[2] - Q[1]))
    L = np.array([Ls, Lt, x1 - x0])
    rnd = np.random.default_rng(int(abs(seed) * 1009) % 100000)
    tone = mul(col, rnd.uniform(0.80, 1.16))
    tone = mix(tone, mul(S(0.66, 0.54, 0.38), 0.9), 0.35 * rnd.random())
    P = []
    for l in L:
        a = min(r, l * 0.3) / l
        n = max(1, int(round((l - 2 * a * l) / 0.085)))
        P.append([0.0] + [a + (1 - 2 * a) * k / n for k in range(n + 1)] + [1.0])
    ids = {}

    def vert(i, j, k):
        if (i, j, k) in ids:
            return ids[(i, j, k)]
        q = np.array([P[0][i], P[1][j], P[2][k]])
        d = np.minimum(q, 1 - q) * L
        e = np.maximum(0.0, r - d)
        m = np.linalg.norm(e)
        out = np.where(q < 0.5, -1.0, 1.0) * e / max(m, 1e-9)
        if m > r:
            d2 = np.where(e > 0, r - e * r / m, d)
            q = np.where(q < 0.5, d2 / L, 1 - d2 / L)
        s, t, w = q
        zy = (Q[0] * (1 - s) + Q[1] * s) * (1 - t) + (Q[3] * (1 - s) + Q[2] * s) * t
        p = np.array([x0 + (x1 - x0) * w, zy[1], zy[0]])
        ax = (Q[1] - Q[0]) / np.linalg.norm(Q[1] - Q[0])
        ay = (Q[3] - Q[0]) / np.linalg.norm(Q[3] - Q[0])
        n3 = np.array([out[2], ax[1] * out[0] + ay[1] * out[1], ax[0] * out[0] + ay[0] * out[1]])
        lump = rough * (fbm(p, 7.0, seed) + 0.55 * fbm(p, 24.0, seed + 2))
        p = p + n3 * (lump - rough * 0.4)
        c = mul(tone, 0.92 + 0.16 * fbm(p, 6.0, seed + 4))
        # the foot of a cellar wall drinks: dark, then green, then the white of the salt above it
        a = fbm(p, 1.6, 3.0)
        h = p[1] - foot
        c = mix(c, mul(c, 0.52), smooth(0.36 + 0.22 * a, 0.03, h))
        c = mix(c, S(0.23, 0.29, 0.13), 0.55 * smooth(0.40, 0.04, h) * smooth(-0.10, 0.45, fbm(p, 3.4, 8.0)))
        c = mix(c, S(0.74, 0.72, 0.66), 0.42 * smooth(0.18, 0.52, fbm(p, 2.1, 12.0)) * smooth(0.30, 0.62, h) * smooth(1.35, 0.85, h))
        ids[(i, j, k)] = g.vert(p, mul(c, 0.80 if m > 1e-9 and m >= r * 0.999 and (e > 0).sum() > 1 else 1.0))
        return ids[(i, j, k)]
    n = [len(p) for p in P]
    u0, v0 = rnd.uniform(0, 1, 2)
    g.mat("ko")
    for ax in range(3):
        u, v = (ax + 1) % 3, (ax + 2) % 3
        for side in (0, n[ax] - 1):
            for a in range(n[u] - 1):
                for b in range(n[v] - 1):
                    q = []
                    for da, db in ((0, 0), (1, 0), (1, 1), (0, 1)):
                        k = [0, 0, 0]
                        k[ax], k[u], k[v] = side, a + da, b + db
                        q.append(k)
                    w = [(u0 + P[u][k[u]] * L[u], v0 + P[v][k[v]] * L[v]) for k in q]
                    f = [vert(*k) for k in q]
                    # s runs along z, t up, w along x: that frame is left-handed as (z, y, x), so turn them
                    g.face(f if side == 0 else f[::-1], w if side == 0 else w[::-1])


def ring(t, r):
    """A point of the arch: t 0 straight up, positive towards +z."""
    return (r * math.sin(t), CY + r * math.cos(t))


def outline(z):
    """How high the opening is at z."""
    return CY + math.sqrt(max(0.0, RAD ** 2 - min(abs(z), HALF) ** 2))


def pince_kapu():
    g = Geo()
    rnd = np.random.default_rng(41)
    # the mortar behind the stones
    m = 0.011
    inner = [(HALF + m, -0.10), (HALF + m, SPRING)] + [ring(OPEN * (1 - k / 14), RAD + m) for k in range(1, 28)] + [(-HALF - m, SPRING), (-HALF - m, -0.10)]
    outer = [(HALF + 0.235, -0.10), (HALF + 0.235, SPRING + 0.10)] + [ring(OPEN * (1 - k / 14), RAD + 0.235) for k in range(1, 28)] + [(-HALF - 0.235, SPRING + 0.10), (-HALF - 0.235, -0.10)]
    d = DEEP - m
    loops = [[(d, a[1], a[0]), (d, b[1], b[0]), (-d, b[1], b[0]), (-d, a[1], a[0])] for a, b in zip(inner, outer)]
    loft(g.mat("vakolat"), loops, lambda p, i, k: mul(mix(S(0.50, 0.46, 0.39), S(0.25, 0.26, 0.16), smooth(0.45, 0.05, p[1])), 0.62 + 0.1 * fbm(p, 9.0, 5.0)))
    # jambs: long and short stones by turns, on a bigger one; the last takes the push of the arch
    ys = [0.27, 0.53, 0.76, 1.03, 1.265]
    seed = 1.0
    for sz in (-1, 1):
        y = -0.12
        for i, top in enumerate(ys + [None]):
            wide = (0.36, 0.245)[(i + (sz > 0)) % 2] + rnd.uniform(-0.012, 0.012)
            face = 0.0
            if i == 0:
                wide, face = 0.40, 0.012
            a, b = HALF - face, HALF + wide
            if top is None:
                # its top slants with the first stone of the arch
                p, q = ring(OPEN, RAD), ring(OPEN, RAD + 0.270)
                quad = [(a, y), (q[0], y), q, (a, p[1])]
            else:
                quad = [(a, y), (b, y), (b, top), (a, top)]
            if sz < 0:
                quad = [(-z, h) for z, h in quad[::-1]]
            x = DEEP + face
            cuts = [-x, x] if i % 3 == 1 else [-x, rnd.uniform(-0.09, 0.09), x]
            for c0, c1 in zip(cuts, cuts[1:]):
                seed += 1.37
                hewn(g, quad, c0, c1, KO, seed)
            y = top
    # the arch: eleven stones, the one in the middle longer and standing out a little
    n = 11
    for i in range(n):
        t0, t1 = (-OPEN + 2 * OPEN * k / n for k in (i, i + 1))
        key = i == n // 2
        r1 = RAD + (0.345 if key else 0.265 + rnd.uniform(-0.012, 0.012))
        r0 = RAD - (0.016 if key else 0.0)
        quad = [ring(t0, r0), ring(t1, r0), ring(t1, r1), ring(t0, r1)]
        x = DEEP + (0.014 if key else 0.0)
        cuts = [-x, x] if i % 2 == 1 else [-x, rnd.uniform(-0.09, 0.09), x]
        for c0, c1 in zip(cuts, cuts[1:]):
            seed += 1.37
            hewn(g, quad, c0, c1, KO, seed)
    # the sill, hollowed by two hundred years of boots
    n0 = len(g.v)
    hewn(g, [(-HALF - 0.02, -0.12), (HALF + 0.02, -0.12), (HALF + 0.02, 0.022), (-HALF - 0.02, 0.022)], -DEEP - 0.045, DEEP + 0.045, mul(KO, 0.80), 77.0, 0.018, 0.003, foot=-0.30)
    for i in range(n0, len(g.v)):
        x, y, z = g.v[i]
        if y > -0.02:
            g.v[i] = (x, y - 0.016 * math.exp(-(z / 0.42) ** 2), z)
            k = 0.35 * math.exp(-(z / 0.40) ** 2)
            c = g.c[i]
            g.c[i] = tuple(mix(c[:3], S(0.50, 0.46, 0.38), k)) + (1.0,)
    # the pins the leaves turn on, leaded into the stone
    for sz in (-1, 1):
        for h in (0.33, 1.27):
            x = -DEEP - OFF
            rod(g.mat("iron"), (-DEEP + 0.03, h - 0.022, sz * PIN), (x, h - 0.022, sz * PIN), 0.0085, None, 8, lambda i, k, p: iron(p, 4))
            rod(g, (x, h - 0.036, sz * PIN), (x, h + 0.050, sz * PIN), 0.0080, 0.0070, 8, lambda i, k, p: iron(p, 5))
            box(g, (-DEEP - 0.001, h - 0.022, sz * PIN), (0.006, 0.050, 0.044), 0.002, None, lambda l, p: iron(p, 6))
    return build("pince_kapu", g, 44.0)


def leaf(name, sz):
    """A leaf of upright laths on two ledges and a brace, shut: from its pin towards the middle."""
    g = Geo()
    n, w, gap = 6, 0.086, 0.041
    first = 0.012                                 # past the pin, towards the middle
    x = -0.016                                    # the laths' middle, off the pin (away from the wall)
    at = lambda k: -sz * (first + k)
    place = lambda z: sz * PIN + z                # where that is in the doorway
    rnd = np.random.default_rng(7 if sz < 0 else 8)
    for i in range(n):
        c = at(w / 2 + i * (w + gap))
        top = outline(place(c)) + 0.030 - 0.004 * rnd.random()
        short = 0.045 + 0.012 * rnd.random()
        board(g.mat("beam"), (x, short, c), (x, top, c), w, 0.022, (0, 0, 1), wood_tone(mul(LATH, rnd.uniform(0.82, 1.12)), 60 + i + 10 * sz, short), 0.0030, 5, 0.0025, 60.0 + i + 10 * sz, ends=0.6)
    wide = first + n * w + (n - 1) * gap
    back = x - 0.0245
    for h, tilt in ((0.33, 0.004), (1.27, -0.003)):
        board(g.mat("beam"), (back, h, at(0.004)), (back, h + tilt, at(wide + 0.004)), 0.100, 0.026, (0, 1, 0), wood_tone(mul(LATH, 0.92), 80 + h, 0.0), 0.0035, 4, 0.002, 80.0 + h, ends=0.6)
    board(g, (back, 0.40, at(0.085)), (back, 1.205, at(wide - 0.075)), 0.090, 0.0225, (0, 1, 0), wood_tone(mul(LATH, 0.88), 91, 0.0), 0.0035, 4, 0.002, 91.0 + sz, ends=0.6)
    # clenched nails: a lath crosses a ledge
    for h in (0.33, 1.27):
        for i in range(n):
            c = at(w / 2 + i * (w + gap))
            for dy, dz in ((0.024, -0.018), (-0.024, 0.019)):
                screw(g.mat("iron"), (back - 0.0130, h + dy, c + dz), (-1, 0, 0), 0.0048, S(0.17, 0.14, 0.12))
    # strap hinges on the laths' side, their eyes on the pins
    for h in (0.33, 1.27):
        X = x + 0.0115
        pts = [(X + 0.0045, h, at(0.0)), (X + 0.0010, h, at(0.022)), (X, h, at(0.12)), (X, h, at(0.30)), (X, h, at(0.40))]
        tube(g, pts, [0.021, 0.020, 0.018, 0.013, 0.004], 6, lambda i, k, p: iron(p, 9), ry=[0.0030, 0.0028, 0.0026, 0.0024, 0.0016], up=(1, 0, 0))
        rod(g, (0, h - 0.012, 0), (0, h + 0.030, 0), 0.0150, None, 12, lambda i, k, p: iron(p, 10))
        for k in (0.06, 0.18, 0.31):
            screw(g, (X + 0.0022, h, at(k)), (1, 0, 0), 0.0062, S(0.15, 0.13, 0.12))
    if sz > 0:
        # a hasp with its ring, on the leaf that shuts last
        z = at(wide - 0.045)
        box(g, (back - 0.016, 0.86, z), (0.005, 0.105, 0.046), 0.0015, None, lambda l, p: iron(p, 12))
        loop = [(back - 0.026 - 0.010 * abs(math.cos(t)), 0.845 - 0.030 + 0.030 * math.sin(t), z + 0.030 * math.cos(t)) for t in np.linspace(0, TAU, 18, endpoint=False)]
        tube(g, loop, 0.0046, 6, S(0.19, 0.17, 0.16), closed=True)
        rod(g, (back - 0.014, 0.848, z), (back - 0.036, 0.848, z), 0.0055, None, 8, S(0.18, 0.16, 0.15))
    return build(name, g, 42.0)


def pince_szarny_b():
    return leaf("pince_szarny_b", -1)


def pince_szarny_j():
    return leaf("pince_szarny_j", 1)


def pince_gyam():
    """Two stones, the lower one cut back underneath."""
    g = Geo()
    # hewn() builds along x, so here the outline is what one sees from the gallery and x stands out of the wall
    global DEEP
    keep, DEEP = DEEP, 9.0
    hewn(g, [(-0.165, -0.095), (0.165, -0.095), (0.165, 0.0), (-0.165, 0.0)], -0.05, 0.185, KO, 5.0, joint=0.001, foot=-1.6)
    n0 = len(g.v)
    hewn(g, [(-0.140, -0.270), (0.140, -0.270), (0.140, -0.097), (-0.140, -0.097)], -0.05, 0.150, mul(KO, 0.92), 6.4, joint=0.001, foot=-1.6)
    for i in range(n0, len(g.v)):
        x, y, z = g.v[i]
        if x > 0.0:
            g.v[i] = (x * (1 - 0.80 * smooth(-0.105, -0.262, y) ** 1.3), y, z)
    DEEP = keep
    return build("pince_gyam", g, 44.0)


def step(name, cuts, seed):
    """A step of one stone or two, hollowed where everybody treads."""
    global DEEP
    g = Geo()
    keep, DEEP = DEEP, 9.0
    for i, (a, b) in enumerate(zip(cuts, cuts[1:])):
        hewn(g, [(0.0, -0.215), (0.42, -0.215), (0.42, 0.0), (0.0, 0.0)], a, b, mul(KO, 0.88), seed + 1.7 * i, 0.019, 0.0035, 0.002, foot=-0.55)
    DEEP = keep
    for i, (x, y, z) in enumerate(g.v):
        if y > -0.05:
            k = math.exp(-((x + 0.04) / 0.36) ** 2) * smooth(0.40, 0.03, z)
            g.v[i] = (x, y - 0.017 * k, z)
            g.c[i] = tuple(mix(g.c[i][:3], S(0.53, 0.485, 0.40), 0.4 * k)) + (1.0,)
        elif z < 0.05:
            # soles scuff the riser too
            k = math.exp(-((x + 0.04) / 0.45) ** 2) * smooth(-0.20, -0.04, y)
            g.c[i] = tuple(mix(g.c[i][:3], S(0.36, 0.32, 0.26), 0.3 * k)) + (1.0,)
    return build(name, g, 50.0)


def pince_fok1():
    return step("pince_fok1", (-0.97, 0.97), 21.0)


def pince_fok2():
    return step("pince_fok2", (-0.97, -0.33, 0.97), 24.0)


def pince_fok3():
    return step("pince_fok3", (-0.97, 0.41, 0.97), 28.0)


ALL = {fn.__name__: fn for fn in (pince_kapu, pince_szarny_b, pince_szarny_j, pince_gyam, pince_fok1, pince_fok2, pince_fok3)}
ALL.update(pince_butor.ALL)


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    done = []
    for name, fn in ALL.items():
        if not ONLY or name in ONLY:
            r = fn()
            done += r if isinstance(r, list) else [r]
    for o in done:
        if not o.name.endswith("_uveg"):
            bake_ao([o], 0.85, 28, 0.16, 0.22)
    for o in done:
        print("part %-18s %6d tris  %s" % (o.name, tris(o), [m.name for m in o.data.materials]))
    export(OUT, done)
    print("exported", OUT)


if __name__ == "__main__":
    main()
