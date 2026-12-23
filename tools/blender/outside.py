"""What the caravan has on the outside: the door, the hatch's flap with its valance and bulbs, what it
stands on, the roof's things, the weathervane, the steps. Built by caravan.py; its space is described
in van_body.py.
"""
import math
import random

import numpy as np

import van_body as vb
from rooms import DADO, INNER, LINEN, PINE, WALNUT, boarded
from shapes import S, TAU, Geo, board, box, build, edge_dist, fbm, inside, lathe, lay, loft, mesh2d, mix, mul, rod, rot, rrect, screw, smooth, spline, tube, turned, unit, worn
from shed import beam, iron, slab, steel
from soft import curtain, rail, sheet
from things import BRASS, FACE_Z, placed
from van_body import ALU, AXLE, B, CREAM, DOOR, HATCH, HW, L, MUDDY, RUST, STRIPE, TEAL, TOP, VENT, WHEEL_Y, skin, strip

HINGE = np.array([DOOR[1] + 0.022, 0.0, HW + 0.031])       # the pins of the door's hinges
FLAP = np.array([(HATCH[0] + HATCH[1]) / 2, 2.170, 1.070])
FLAP_A, FLAP_H, FLAP_W = -1.22, 0.91, (HATCH[1] - HATCH[0]) + 0.05
RED = S(0.62, 0.17, 0.11)
SAIL = S(0.90, 0.86, 0.75)
GALV = S(0.56, 0.57, 0.57)
DARK = S(0.10, 0.10, 0.10)
alu = lambda p, k=1.0: mix(mul(ALU, k * (1 + 0.08 * fbm(p, 24, 3))), S(0.42, 0.40, 0.34), 0.30 * smooth(0.1, 0.6, fbm(p, 9, 8)))


def galv(p, k=1.0):
    c = mul(GALV, k * (1 + 0.14 * fbm(p, 14, 3)))
    c = mix(c, S(0.36, 0.20, 0.11), 0.75 * smooth(0.18, 0.62, fbm(p, 6.5, 7)))
    return mix(c, MUDDY, 0.55 * smooth(0.42, 0.05, p[1]))


# ------------------------------------------------------------------ the door

def ajto():
    g = Geo().mat("lemez")
    pane = Geo().mat("acryl")
    out = vb.door_loop(0.015)
    win = rrect(1.82, 1.725, 0.42, 0.52, 0.075, 7)
    zo, zi = HW + 0.027, HW - 0.034
    ys = [y for y in np.concatenate([np.arange(0.56, 0.60, 0.03), vb.RIB_ROWS, [0.955], np.arange(1.055, 2.16, 0.052)])]
    X, Y = np.meshgrid(np.arange(1.44, 2.21, 0.056), ys)
    lines = [[(x, STRIPE + d) for x in np.linspace(1.39, 2.25, 16)] for d in (-0.014, 0.014)]
    m = mesh2d(out, [win], np.stack([X.ravel(), Y.ravel()], 1), lines, 0.014)
    dd = np.minimum(edge_dist(m[0], out), edge_dist(m[0], win))
    de = {(float(a), float(b)): (float(d), float(e)) for (a, b), d, e in zip(m[0], dd, edge_dist(m[0], out))}
    hand = lambda x, y: 0.55 * math.exp(-(((x - 1.52) / 0.07) ** 2 + ((y - 1.24) / 0.12) ** 2)) + 0.35 * smooth(0.10, 0.0, de[(x, y)][1]) * smooth(1.0, 0.55, y)
    f0 = len(g.f)
    lay(g, m, lambda x, y: (x, y, zo - 0.005 * (1 - smooth(0.0, 0.012, de[(x, y)][1])) + vb.rib(y) * smooth(0.012, 0.055, de[(x, y)][0])), lambda p, x, y: skin((x, y, HW), hand(x, y)))
    g.turn(f0, (0, 0, 1))
    f0 = len(g.f)
    loft(g, [[(x, y, z) for x, y in out] for z in (zo - 0.005, HW + 0.010)], lambda p, i, k: skin((p[0], p[1], HW), 0.35))
    g.turn(f0, lambda q: (q[0] - 1.82, q[1] - 1.355, 0))
    g.mat("rubber")                       # the seal, and the edge of the door behind it
    core = vb.door_loop(-0.010)
    tube(g, [(x, y, HW + 0.008) for x, y in vb.door_loop(0.004)], 0.010, 6, S(0.09, 0.09, 0.085), closed=True, ry=0.006, up=(0, 0, 1))
    g.mat("alu")
    f0 = len(g.f)
    loft(g, [[(x, y, z) for x, y in core] for z in (HW + 0.008, zi - 0.002)], lambda p, i, k: alu(p, 0.9))
    g.turn(f0, lambda q: (q[0] - 1.82, q[1] - 1.355, 0))
    # the stripe runs on across it
    g.mat("lemez")
    for y, r, ry, c in ((STRIPE, 0.026, 0.0030, TEAL), (STRIPE - 0.062, 0.0070, 0.0016, RUST)):
        tube(g, [(x, y, zo + 0.0025) for x in np.linspace(DOOR[0] - 0.010, DOOR[1] + 0.010, 12)], r, 8, lambda i, j, p, c=c: worn(mul(c, 1 + 0.15 * fbm(p, 8, 2)), 0.40 * smooth(0.0, 0.6, fbm(p, 7, 5))), ry=ry, up=(0, 0, 1), square=1.0, caps="flat")
    g.mat("alu")
    for d in (-0.029, 0.029):
        tube(g, [(x, STRIPE + d, zo + 0.004) for x in np.linspace(DOOR[0] - 0.010, DOOR[1] + 0.010, 8)], 0.0046, 6, lambda i, j, p: alu(p, 1.05), ry=0.0040, up=(0, 0, 1), caps="flat")
    # a kick plate, hinges, the handle
    slab(g, [(1.47, 0.585), (2.17, 0.585), (2.17, 0.700), (1.47, 0.700)], zo + 0.0070, zo + 0.0090, lambda p: alu(p, 0.95), 0.0006)
    for x in np.linspace(1.485, 2.155, 7):
        for y in (0.597, 0.688):
            screw(g, (x, y, zo + 0.0090), (0, 0, 1), 0.0036, mul(ALU, 0.6))
    for y in (0.86, 1.36, 1.94):
        rod(g, (DOOR[1] + 0.022, y - 0.055, zo + 0.004), (DOOR[1] + 0.022, y + 0.055, zo + 0.004), 0.0095, None, 12, lambda t, i, p: alu(p, 0.9))
        box(g, (DOOR[1] - 0.030, y, zo + 0.0045), (0.085, 0.085, 0.004), 0.001, None, lambda l, p: alu(p, 0.95))
        for sx, sy in ((-1, -1), (-1, 1), (0.2, -1), (0.2, 1)):
            screw(g, (DOOR[1] - 0.030 + sx * 0.030, y + sy * 0.028, zo + 0.0065), (0, 0, 1), 0.0040, mul(ALU, 0.6))
    hx, hy = 1.500, 1.240
    g.mat("steel")
    slab(g, rrect(hx, hy, 0.050, 0.185, 0.022, 5), zo, zo + 0.006, S(0.68, 0.68, 0.67), 0.0015)
    rod(g, (hx, hy + 0.035, zo), (hx, hy + 0.035, zo + 0.040), 0.0105, None, 14, S(0.72, 0.72, 0.71))
    tube(g, spline([(hx, hy + 0.035, zo + 0.038), (hx + 0.045, hy + 0.036, zo + 0.043), (hx + 0.115, hy + 0.029, zo + 0.040)], 14), np.interp(np.linspace(0, 1, 14), [0, 0.3, 1], [0.0115, 0.0085, 0.0075]), 10, S(0.72, 0.72, 0.71), ry=np.interp(np.linspace(0, 1, 14), [0, 1], [0.0100, 0.0060]), up=(0, 0, 1))
    g.mat("black")
    rod(g, (hx, hy - 0.045, zo + 0.004), (hx, hy - 0.045, zo + 0.0075), 0.0075, None, 12, DARK)
    # its window: rubber, a pane that bulges
    g.mat("rubber")
    P = [(x, y, zo + 0.002) for x, y in rrect(1.82, 1.725, 0.444, 0.544, 0.085, 7)]
    tube(g, P, 0.020, 10, lambda i, j, p: mul(S(0.105, 0.105, 0.10), 1 + 0.25 * fbm(p, 12, 4)), closed=True, ry=0.0125, up=(0, 0, 1))
    rings = []
    for t, off in ((1.0, 0.004), (0.97, 0.012), (0.88, 0.019), (0.62, 0.025), (0.3, 0.027)):
        rings.append([(1.82 + (x - 1.82) * t, 1.725 + (y - 1.725) * t, zo + off) for x, y in rrect(1.82, 1.725, 0.416, 0.516, 0.073, 7)])
    f0 = len(pane.f)
    loft(pane, rings, lambda p, i, k: (0.30, 0.33, 0.33, (0.62, 0.50, 0.36, 0.30, 0.28)[i]), caps=(False, True))
    pane.turn(f0, (0, 0, 1))
    g.mat("painted")
    f0 = len(g.f)
    loft(g, [[(x, y, z) for x, y in win] for z in (zo, zi)], INNER)
    g.turn(f0, lambda q: (1.82 - q[0], 1.725 - q[1], 0))
    # --- the inside: boards like the walls', a frame, a net curtain, a bolt
    rnd = random.Random(5)
    k1 = [rnd.uniform(0.90, 1.08) for _ in range(12)]
    pine = lambda p, i, dp: mix(mul(PINE, k1[i] * (1 + 0.10 * fbm((p[0] * 3, p[1] * 0.7, p[2] * 3), 2, i))), S(0.20, 0.12, 0.07), 0.80 * dp)
    cream = lambda p, i, dp: worn(mix(mul(INNER, 0.97 + 0.03 * k1[i]), S(0.40, 0.36, 0.28), 0.75 * dp), 0.03)
    fn = lambda x, y, off: (x, y, zi + off)
    half = lambda y0, y1: [(x, min(max(y, y0), y1)) for x, y in vb.door_loop(-0.012, )]
    for y0, y1, mat, col, hol in ((0.0, DADO, "beam", pine, []), (DADO, 3.0, "deszka", cream, [win])):
        poly = _dedupe(half(y0, y1))
        g.mat(mat)
        boarded(g, poly, hol, 0, 1.42, 2.22, fn, col, (0, 0, -1), 0.100, seed=9)
    g.mat("wood")
    wal = lambda i, j, p: mul(WALNUT, 1 + 0.12 * fbm(p, 8, 5))
    walb = lambda q, x, p: mul(WALNUT, 1 + 0.12 * fbm(p, 8, 5))
    tube(g, [(x, y, zi - 0.006) for x, y in vb.door_loop(-0.036)], 0.027, 8, wal, closed=True, ry=0.0085, up=(0, 0, -1), square=0.6)
    tube(g, [(x, y, zi - 0.006) for x, y in rrect(1.82, 1.725, 0.452, 0.552, 0.090, 7)], 0.019, 8, wal, closed=True, ry=0.0085, up=(0, 0, -1), square=0.6)
    board(g, (1.47, DADO, zi - 0.008), (2.17, DADO, zi - 0.008), 0.046, 0.018, (0, 1, 0), walb, 0.004, 5, seed=3)
    curtain(g, 1.615, 2.025, 1.965, 1.488, zi - 0.036, LINEN, [(0.84, 0.90, RUST), (0.0, 0.035, LINEN)], None, 2.0, 9, 0.010)
    for y in (1.970, 1.505):
        rail(g, (1.585, y, zi - 0.036), (2.055, y, zi - 0.036), 0.0046)
        for x in (1.60, 2.04):
            rod(g, (x, y, zi), (x, y, zi - 0.036), 0.0040, None, 8, BRASS)
    g.mat("steel")
    box(g, (hx + 0.012, hy, zi - 0.003), (0.046, 0.180, 0.006), 0.0015, None, BRASS)
    rod(g, (hx + 0.012, hy + 0.035, zi), (hx + 0.012, hy + 0.035, zi - 0.036), 0.0095, None, 14, BRASS)
    tube(g, spline([(hx + 0.012, hy + 0.035, zi - 0.034), (hx + 0.055, hy + 0.036, zi - 0.039), (hx + 0.120, hy + 0.030, zi - 0.036)], 14), np.linspace(0.0100, 0.0072, 14), 10, BRASS, ry=np.linspace(0.0090, 0.0058, 14), up=(0, 0, 1))
    # the key in the lock, a snail's shell on its ring
    rod(g, (hx + 0.012, hy - 0.045, zi - 0.004), (hx + 0.012, hy - 0.045, zi - 0.032), 0.0036, None, 8, S(0.62, 0.60, 0.55))
    tube(g, [(hx + 0.012 + math.cos(t) * 0.0115, hy - 0.045 + math.sin(t) * 0.0085, zi - 0.041) for t in np.linspace(0, TAU, 16, endpoint=False)], 0.0021, 6, S(0.62, 0.60, 0.55), closed=True)
    tube(g, [(hx + 0.012 + math.cos(t) * 0.011, hy - 0.063 + math.sin(t) * 0.011, zi - 0.041 + math.cos(t) * 0.004) for t in np.linspace(0, TAU, 16, endpoint=False)], 0.0009, 5, S(0.70, 0.69, 0.66), closed=True)
    from things import shell
    shell(g, 0.013, (hx + 0.012, hy - 0.088, zi - 0.040), rot((1, 0, 0), 1.2))
    # hooks along the dado with a dog's lead nobody has a dog for: here it is the torch's strap
    for x in (1.60, 1.82, 2.04):
        g.mat("steel")
        P = [(x, DADO + 0.005, zi - 0.016), (x, DADO - 0.012, zi - 0.030), (x, DADO - 0.022, zi - 0.044), (x, DADO - 0.008, zi - 0.052)]
        tube(g, spline(P, 12), 0.0030, 7, BRASS)
    _torch(g, (1.82, DADO - 0.020, zi - 0.047))
    # the house rules under the window
    from pics import picture
    picture(g, "hazirend", (1.90, 1.265, zi - 0.004), rot((0, 1, 0), math.pi), 0.255, frame=None, plate=0.003)
    for q in (g, pane):
        q.move(np.eye(3), -HINGE, 0)
    return [build("ajto", g, 40.0), build("ajto_ablak", pane, 60.0)]


def _dedupe(loop):
    out = []
    for p in loop:
        if not out or math.hypot(p[0] - out[-1][0], p[1] - out[-1][1]) > 1e-4:
            out.append(p)
    if math.hypot(out[0][0] - out[-1][0], out[0][1] - out[-1][1]) < 1e-4:
        out.pop()
    return out


def _torch(g, at):
    """A rubber torch on its strap, hung from a hook."""
    x, y, z = at
    g.mat("rubber")
    rod(g, (x, y - 0.090, z - 0.006), (x, y - 0.200, z - 0.006), 0.0165, None, 14, S(0.60, 0.30, 0.05))
    turned(g, (x, y - 0.200, z - 0.006), (x, y - 0.250, z - 0.006), [(0, 0.0165), (0.3, 0.022), (0.6, 0.029), (0.9, 0.030), (1.0, 0.027)], 18, S(0.60, 0.30, 0.05))
    for k in range(5):
        rod(g, (x, y - 0.112 - k * 0.016, z - 0.006), (x, y - 0.118 - k * 0.016, z - 0.006), 0.0182, None, 14, S(0.09, 0.09, 0.085))
    g.mat("canvas")
    tube(g, spline([(x - 0.006, y - 0.092, z - 0.004), (x - 0.020, y - 0.050, z), (x - 0.004, y + 0.002, z + 0.002), (x + 0.018, y - 0.050, z), (x + 0.006, y - 0.092, z - 0.004)], 24), 0.0022, 5, S(0.12, 0.12, 0.13))


# ------------------------------------------------------------------ the hatch's flap

def csapo():
    """The flap propped up as an awning; everything in the caravan's own space."""
    R = rot((1, 0, 0), FLAP_A)
    g = Geo().mat("lemez")
    w, h = FLAP_W, FLAP_H
    loop = rrect(0, -h / 2, w, h, 0.055, 5)
    X, Y = np.meshgrid(np.arange(-w / 2 + 0.05, w / 2, 0.075), np.arange(-h + 0.04, 0, 0.075))
    m = mesh2d(loop, [], np.stack([X.ravel(), Y.ravel()], 1), (), 0.02)
    f0 = len(g.f)
    lay(g, m, lambda x, y: (x, y, 0.030), lambda p, x, y: skin((x + FLAP[0], 2.17 + y * 0.92, HW), 0.25 * smooth(0.05, 0.0, min(abs(y), abs(y + h), w / 2 - abs(x)))))
    g.turn(f0, (0, 0, 1))
    # underneath: painted boards and battens
    rnd = random.Random(15)
    k1 = [rnd.uniform(0.95, 1.04) for _ in range(12)]
    g.mat("deszka")
    boarded(g, loop, [], 1, -h, 0.0, lambda x, y, off: (x, y, -0.004 + off), lambda p, i, dp: worn(mix(mul(INNER, k1[i] * (1 + 0.04 * fbm(p, 3, 4))), S(0.36, 0.32, 0.24), 0.75 * dp), 0.05 + 0.25 * smooth(-h + 0.08, -h, p[1])), (0, 0, -1), 0.100, across=0.20, seed=4)
    for x in np.linspace(-w / 2 + 0.10, w / 2 - 0.10, 5):
        beam(g, (x, -0.03, -0.014), (x, -h + 0.04, -0.014), 0.052, 0.020, (1, 0, 0), x + 5, S(0.80, 0.76, 0.64), 4)
        for y in np.linspace(-0.08, -h + 0.09, 6):
            screw(g, (x, y, -0.024), (0, 0, -1), 0.0040, S(0.50, 0.46, 0.38))
    g.mat("alu")
    f0 = len(g.f)
    loft(g, [[(x, y, z) for x, y in loop] for z in (0.031, -0.006)], lambda p, i, k: alu(p, 0.95))
    c = np.array([0, -h / 2, 0])
    g.turn(f0, lambda q: (q - c) * (1, 1, 0))
    tube(g, [(x, y, 0.031) for x, y in loop], 0.012, 6, lambda i, j, p: alu(p), closed=True, ry=0.0035, up=(0, 0, 1), square=0.6)
    rod(g, (-w / 2 + 0.02, 0.002, 0.004), (w / 2 - 0.02, 0.002, 0.004), 0.0095, None, 10, lambda t, i, p: alu(p, 0.9))
    g.move(R, FLAP, 0)
    # --- the props: a rod in a tube with a thumb screw, from the hatch's sides up to the flap
    for sx in (-1, 1):
        x = FLAP[0] + sx * (w / 2 - 0.075)
        a = np.array([x, 1.375, HW + 0.012])
        b = R @ np.array([0, -h * 0.72, -0.012]) + np.array([x, FLAP[1], FLAP[2]])
        d = unit(b - a)
        g.mat("steel")
        rod(g, a, a + (b - a) * 0.56, 0.0100, None, 12, S(0.56, 0.56, 0.55))
        rod(g, a + (b - a) * 0.54, b, 0.0068, None, 10, S(0.68, 0.68, 0.67))
        c = a + (b - a) * 0.56
        rod(g, c - d * 0.016, c + d * 0.010, 0.0142, None, 12, S(0.50, 0.50, 0.49))
        o = np.array([sx * 1.0, 0, 0])
        rod(g, c, c + o * 0.026, 0.0042, None, 8, S(0.60, 0.60, 0.59))
        box(g, c + o * 0.032, (0.006, 0.026, 0.012), 0.002, None, S(0.60, 0.60, 0.59))
        for p, n in ((a, (0, 0, 1)), (b, R @ np.array([0, 0, -1.0]))):
            n = np.asarray(n, float)
            rod(g, p - n * 0.014, p + n * 0.006, 0.0125, None, 12, S(0.52, 0.52, 0.51))
    # --- the valance: a scallop to each stripe, bound with tape
    v = Geo().mat("vaszon")
    e = R @ np.array([0, -h, 0.0]) + FLAP
    n = 19
    p = (w - 0.02) / n
    for i in range(n):
        x0 = FLAP[0] - (w - 0.02) / 2 + p * i
        c = SAIL if i % 2 else RED

        def fn(u, t, x0=x0, i=i):
            x = x0 + p * u
            drop = 0.098 + 0.062 * math.sin(math.pi * u) ** 0.8
            z = e[2] + 0.017 + 0.010 * math.sin(math.pi * u) * t + 0.012 * t * t + 0.006 * math.sin((x * 5.1)) * t
            return (x, e[1] + 0.012 - drop * t, z)
        sheet(v, fn, 10, 6, lambda q, u, t, side, c=c, i=i: mix(mul(c, (0.96 + 0.05 * fbm(q, 7, i)) * (0.90 + 0.10 * smooth(0, 0.3, t))), S(0.36, 0.40, 0.24), 0.22 * smooth(0.0, 0.6, fbm(q, 4, 9))), 0.0018, "vaszon", close=False)
        tube(v, [np.array(fn(u, 1.0)) for u in np.linspace(0.0, 1.0, 13)], 0.0036, 6, SAIL if i % 2 == 0 else RED, caps="flat")
    v.mat("alu")
    board(v, (e[0] - w / 2 + 0.01, e[1] + 0.006, e[2] + 0.0205), (e[0] + w / 2 - 0.01, e[1] + 0.006, e[2] + 0.0205), 0.016, 0.004, (0, 1, 0), lambda q, x, p: alu(p, 0.95), 0.001, 4)
    # --- bulbs on a wire along the front
    q = Geo().mat("izzo")
    g.mat("rubber")
    wire = []
    posts = np.linspace(-w / 2 + 0.03, w / 2 - 0.03, 6)
    for k in range(5):
        for t in np.linspace(0, 1, 13)[(1 if k else 0):]:
            x = posts[k] + (posts[k + 1] - posts[k]) * t
            wire.append((e[0] + x, e[1] - 0.004 - 0.085 * 4 * t * (1 - t), e[2] + 0.034 + 0.006 * math.sin(x * 9)))
    tube(g, wire, 0.0034, 5, S(0.05, 0.055, 0.05))
    for k in posts:
        rod(g, (e[0] + k, e[1] + 0.010, e[2] + 0.018), (e[0] + k, e[1] - 0.003, e[2] + 0.036), 0.0028, None, 6, S(0.60, 0.60, 0.58))
    W = np.array(wire)
    for k in range(17):
        x = e[0] - w / 2 + 0.115 + (w - 0.23) * k / 16
        j = int(np.argmin(np.abs(W[:, 0] - x)))
        c = W[j] - (0, 0.004, 0)
        rod(g, c, c - (0, 0.030, 0), 0.0098, 0.0110, 10, S(0.06, 0.06, 0.055))
        rr = 0.0195
        lathe(q, [(0.0, -0.030 - rr * 2.1), (rr * 0.62, -0.030 - rr * 1.86), (rr, -0.030 - rr * 1.10), (rr * 0.74, -0.030 - rr * 0.36), (rr * 0.50, -0.030)], 12, (1, 1, 1), c, close=False)
    # --- the porch lamp over the door: a bulkhead light in its cage
    cx, cy, z = (DOOR[0] + DOOR[1]) / 2, 2.285, HW + 0.012
    s0, s1 = len(g.v), len(q.v)
    g.mat("black")
    slab(g, rrect(0, 0, 0.200, 0.105, 0.045, 6), 0.0, 0.026, S(0.09, 0.10, 0.10), 0.004)
    f0 = len(q.f)
    loft(q, [[(x, y, d) for x, y in rrect(0, 0, 0.164 * k, 0.072 * k, 0.034 * k, 6)] for k, d in ((1.0, 0.024), (0.98, 0.040), (0.84, 0.052), (0.5, 0.058))], (1, 1, 1), caps=(False, True))
    q.turn(f0, lambda m: (m[0], m[1], 0.05))
    for x in (-0.045, 0.0, 0.045):
        tube(g, spline([(x, -0.044, 0.024), (x, -0.036, 0.056), (x, 0.0, 0.066), (x, 0.036, 0.056), (x, 0.044, 0.024)], 12), 0.0030, 6, S(0.09, 0.10, 0.10))
    tube(g, spline([(-0.094, 0, 0.024), (-0.080, 0, 0.056), (0, 0, 0.069), (0.080, 0, 0.056), (0.094, 0, 0.024)], 14), 0.0030, 6, S(0.09, 0.10, 0.10))
    tilt = rot((1, 0, 0), -0.05)
    g.move(tilt, (cx, cy, z), s0)
    q.move(tilt, (cx, cy, z), s1)
    g.mat("alu")                          # a drip rail over the door
    board(g, (DOOR[0] - 0.09, 2.222, HW + 0.012), (DOOR[1] + 0.09, 2.222, HW + 0.012), 0.032, 0.005, (0, 0.55, 1), lambda q, x, p: alu(p, 0.95), 0.001, 4)
    return [build("csapo", g, 40.0), build("csipke", v, 60.0), build("izzok", q, 60.0)]


def parkany():
    """The ledge under the hatch, on turned iron brackets."""
    g = Geo().mat("wood")
    x0, x1 = HATCH[0] - 0.02, HATCH[1] + 0.02
    oak = lambda q, x, p: mix(mul(S(0.52, 0.38, 0.24), 1 + 0.16 * fbm((p[0] * 1.5, q * 8, 1), 2, 6)), S(0.40, 0.38, 0.33), 0.45 * smooth(-0.1, 0.6, fbm(p, 4.0, 5)))
    board(g, (x0, 1.262, HW + 0.106), (x1, 1.262, HW + 0.106), 0.190, 0.030, (0, 0, 1), oak, 0.005, 20, 0.0006, 3.0, wear=0.2)
    g.mat("iron")
    for x in np.linspace(x0 + 0.22, x1 - 0.22, 5):
        tube(g, [(x, 1.244, HW + 0.012), (x, 1.244, HW + 0.180)], 0.011, 6, lambda i, j, p: iron(p, 3), ry=0.0030, up=(0, 1, 0), square=0.8, caps="flat")
        tube(g, [(x, 1.246, HW + 0.012), (x, 1.090, HW + 0.012)], 0.011, 6, lambda i, j, p: iron(p, 3), ry=0.0030, up=(0, 0, 1), square=0.8, caps="flat")
        P = [(x, 1.100, HW + 0.016), (x, 1.140, HW + 0.030), (x, 1.180, HW + 0.080), (x, 1.200, HW + 0.120), (x, 1.236, HW + 0.150), (x, 1.240, HW + 0.170)]
        tube(g, spline(P, 18), 0.0052, 7, lambda i, j, p: iron(p, 4))
        sp = [(x, 1.205 + math.cos(a) * r, HW + 0.052 + math.sin(a) * r) for a, r in ((i / 30 * TAU * 1.7 + 2.2, 0.026 * (1 - i / 36)) for i in range(31))]
        tube(g, sp, 0.0040, 6, lambda i, j, p: iron(p, 5))
        for y in (1.215, 1.115):
            screw(g, (x, y, HW + 0.0155), (0, 0, 1), 0.0055, iron((x, y, 0), 6))
    return [build("parkany", g)]


# ------------------------------------------------------------------ what it stands on

def alvaz():
    g = Geo().mat("iron")
    c_rail = lambda q, x, p: galv(p)
    # the long rails, the cross pieces, the axle
    for sz in (-1, 1):
        beam_c(g, (-2.36, 0.375, sz * 0.60), (2.32, 0.375, sz * 0.60), 0.085, 0.040, sz)
    for x in (-2.25, -1.15, 1.25, 2.25):
        board(g, (x, 0.372, -0.60), (x, 0.372, 0.60), 0.050, 0.050, (1, 0, 0), c_rail, 0.004, 4)
    rod(g, (AXLE, WHEEL_Y + 0.02, -0.86), (AXLE, WHEEL_Y + 0.02, 0.86), 0.036, None, 14, lambda t, i, p: galv(p, 0.9))
    for sz in (-1, 1):                    # trailing arms and shock absorbers
        board(g, (AXLE - 0.30, 0.350, sz * 0.66), (AXLE, WHEEL_Y + 0.02, sz * 0.66), 0.060, 0.030, (0, 1, 0), c_rail, 0.004, 3)
        g.mat("black")
        rod(g, (AXLE + 0.05, WHEEL_Y + 0.05, sz * 0.62), (AXLE + 0.26, 0.372, sz * 0.62), 0.022, None, 10, DARK)
        g.mat("iron")
    nose = np.array([-L - 1.02, 0.420, 0.0])
    for sz in (-1, 1):
        beam_c(g, (-2.30, 0.375, sz * 0.60), nose + (0.10, -0.018, sz * 0.030), 0.080, 0.040, sz)
    box(g, nose + (0.16, 0.022, 0), (0.42, 0.012, 0.16), 0.003, None, lambda l, p: galv(p))
    # the coupling head: a cast body, its grip, and the yellow lock over the ball
    g.mat("painted_steel")
    cast = lambda l, p: worn(mul(S(0.16, 0.17, 0.18), 1 + 0.1 * fbm(p, 20, 1)), 0.45)
    box(g, nose + (0.00, 0.050, 0), (0.30, 0.055, 0.075), 0.012, None, cast, lambda q: (1, 1 - 0.18 * smooth(0.1, -0.15, q[0]), 1 - 0.1 * smooth(0.05, -0.15, q[0])))
    g.mat("rubber")
    P = [nose + (0.13 + 0.16 * t, 0.052, 0) for t in np.linspace(0, 1, 15)]
    tube(g, P, [0.034 + 0.008 * (i % 2) for i in range(15)], 14, S(0.085, 0.085, 0.08))
    g.mat("painted_steel")
    ylw = S(0.86, 0.60, 0.05)
    box(g, nose + (-0.185, 0.038, 0), (0.135, 0.115, 0.135), 0.030, None, lambda l, p: worn(mul(ylw, 1 + 0.06 * fbm(p, 9, 2)), 0.30))
    g.mat("steel")
    rod(g, nose + (-0.185, 0.038, 0.066), nose + (-0.185, 0.038, 0.072), 0.018, None, 18, S(0.62, 0.62, 0.61))
    box(g, nose + (-0.185, 0.038, 0.0725), (0.003, 0.013, 0.002), 0.0004, None, S(0.05, 0.05, 0.05))
    tube(g, spline([nose + (-0.02, 0.075, 0), nose + (-0.05, 0.118, 0), nose + (0.02, 0.150, 0), nose + (0.11, 0.142, 0)], 16), 0.0098, 10, S(0.30, 0.30, 0.30), ry=0.0070)
    # the handbrake on its toothed quadrant, a breakaway cable
    q = nose + (0.42, 0.030, 0.045)
    g.mat("iron")
    slab_x(g, [(0.0, 0.0), (0.120, 0.0), (0.118, 0.040), (0.098, 0.080), (0.062, 0.105), (0.020, 0.112), (0.0, 0.105)], 0.007, q, lambda p: galv(p, 0.9))
    for a in np.linspace(0.15, 1.35, 11):
        rod(g, q + (0.012 + math.cos(a) * 0.104, math.sin(a) * 0.104, -0.006), q + (0.012 + math.cos(a) * 0.104, math.sin(a) * 0.104, 0.006), 0.0042, None, 6, iron((a, 0, 0), 3))
    tube(g, spline([q + (0.015, 0.020, 0.012), q + (0.060, 0.120, 0.012), q + (0.110, 0.235, 0.012)], 10), 0.0125, 8, lambda i, j, p: galv(p), ry=0.0050, up=(0, 0, 1))
    g.mat("rubber")
    rod(g, q + (0.100, 0.212, 0.012), q + (0.148, 0.318, 0.012), 0.0145, 0.0135, 12, S(0.09, 0.09, 0.085))
    g.mat("wire")
    tube(g, spline([nose + (0.10, 0.030, -0.05), nose + (0.02, -0.050, -0.09), nose + (-0.07, -0.030, -0.09), nose + (-0.05, 0.020, -0.05)], 20), 0.0030, 5, S(0.62, 0.20, 0.10))
    # the jockey wheel in its clamp, down on a block
    j = nose + (0.300, 0, -0.105)
    g.mat("iron")
    box(g, j + (0, 0.010, 0.030), (0.075, 0.070, 0.050), 0.005, None, lambda l, p: galv(p, 0.9))
    rod(g, (j[0], 0.255, j[2]), (j[0], 0.700, j[2]), 0.0245, None, 16, lambda t, i, p: galv(p, 1.1))
    rod(g, (j[0], 0.150, j[2]), (j[0], 0.300, j[2]), 0.0195, None, 14, lambda t, i, p: galv(p, 1.15))
    tube(g, [(j[0], 0.700, j[2]), (j[0], 0.722, j[2]), (j[0] + 0.095, 0.726, j[2])], 0.0070, 8, lambda i, p, q: galv(q, 1.1))
    g.mat("rubber")
    rod(g, (j[0] + 0.085, 0.724, j[2]), (j[0] + 0.085, 0.800, j[2]), 0.0125, None, 12, S(0.10, 0.10, 0.095))
    g.mat("iron")
    for sz in (-1, 1):
        board(g, (j[0] - 0.008, 0.215, j[2] + sz * 0.036), (j[0] + 0.022, 0.108, j[2] + sz * 0.036), 0.032, 0.005, (1, 0, 0), c_rail, 0.001, 2)
    box(g, (j[0], 0.218, j[2]), (0.045, 0.008, 0.080), 0.002, None, lambda l, p: galv(p))
    s0 = len(g.v)
    g.mat("rubber")
    lathe(g, [(0.052, -0.026), (0.080, -0.028), (0.090, -0.020), (0.092, 0.0), (0.090, 0.020), (0.080, 0.028), (0.052, 0.026)], 28, lambda t, k, p: mix(S(0.10, 0.10, 0.095), MUDDY, 0.4 if k in (2, 3, 4) else 0.1))
    g.mat("painted_steel")
    lathe(g, [(0.0, -0.030), (0.016, -0.030), (0.018, -0.014), (0.050, -0.020), (0.054, -0.024), (0.054, 0.024), (0.050, 0.020), (0.018, 0.014), (0.016, 0.030), (0.0, 0.030)], 24, worn(S(0.62, 0.14, 0.09), 0.5), close=False)
    g.move(rot((1, 0, 0), math.pi / 2), (j[0] + 0.022, 0.152, j[2]), s0)
    g.mat("wood")
    beam(g, (j[0] - 0.16, 0.030, j[2] - 0.005), (j[0] + 0.20, 0.030, j[2] + 0.012), 0.200, 0.058, (0, 0, 1), 4.4, S(0.42, 0.34, 0.25), 3, 0.001)
    # wind-down legs at the corners, on blocks laid crosswise
    for ex in (-2.12, 2.08):
        for sz in (-1, 1):
            g.mat("iron")
            a, b = np.array([ex, 0.375, sz * 0.66]), np.array([ex + 0.05, 0.128, sz * 0.82])
            board(g, a, b, 0.050, 0.030, (1, 0, 0), c_rail, 0.004, 3)
            rod(g, a + (0.24 * (-1 if ex > 0 else 1), 0.0, 0), b + (0, 0.05, 0), 0.0085, None, 8, lambda t, i, p: galv(p, 1.1))
            box(g, b + (0, -0.014, 0), (0.110, 0.010, 0.095), 0.002, None, lambda l, p: galv(p))
            g.mat("wood")
            for k, (yy, an) in enumerate(((0.030, 0.08 * sz), (0.086, 1.50))):
                d = np.array([math.cos(an), 0, math.sin(an)]) * 0.17
                beam(g, (b[0] - d[0], yy, b[2] - d[2]), (b[0] + d[0], yy, b[2] + d[2]), 0.120, 0.054, (-math.sin(an), 0, math.cos(an)), ex + sz + k, S(0.45, 0.37, 0.27), 2, 0.001)
    # the gas bottle on its tray, its regulator and hose
    _gas(g, nose + (0.735, 0.028, 0.0))
    # what stands by: the water roller, the hook-up cable and its reel, a chock at the wheel
    _roller(g, (-L - 0.35, 0.0, -HW + 0.25))
    _cable(g)
    g.mat("painted_steel")
    s0 = len(g.v)
    slab(g, [(-0.085, 0.0), (0.085, 0.0), (0.080, 0.020), (-0.045, 0.105), (-0.070, 0.105), (-0.085, 0.080)], -0.055, 0.055, lambda p: worn(mix(ylw, MUDDY, 0.5 * smooth(0.04, 0.0, p[1])), 0.35), 0.004)
    g.move(rot((0, 1, 0), math.pi + 0.05), (AXLE + 0.200, 0.004, HW - 0.10), s0)
    return [build("alvaz", g, 40.0)]


def beam_c(g, a, b, h, w, sz):
    """A channel rail, open to the inside."""
    a, b = np.asarray(a, float), np.asarray(b, float)
    d = unit(b - a)
    u = np.array([0, 1.0, 0])
    o = unit(np.cross(d, u)) * (1 if np.cross(d, u)[2] * sz > 0 else -1)
    t = 0.006
    col = lambda q, x, p: galv(p, 0.95)
    board(g, a + o * (w / 2), b + o * (w / 2), h, t, u, col, 0.0015, 8)
    for s in (-1, 1):
        board(g, a + u * s * (h / 2 - t / 2), b + u * s * (h / 2 - t / 2), w, t, o, col, 0.0015, 8)


def slab_x(g, loop, t, at, col):
    """A flat piece in the xy plane, t thick along z."""
    s0 = len(g.v)
    slab(g, loop, -t / 2, t / 2, col, 0.0008)
    g.move(np.eye(3), at, s0)


def _gas(g, at):
    s0 = len(g.v)
    g.mat("iron")
    lathe(g, [(0.0, 0.0), (0.155, 0.0), (0.158, 0.030), (0.154, 0.030), (0.151, 0.004), (0.0, 0.004)], 28, lambda t, k, p: galv(p + (0, 1, 0)), close=False)
    g.mat("painted_steel")
    red = S(0.60, 0.115, 0.075)
    c = lambda t, k, p: worn(mix(mul(red, 1 + 0.10 * fbm(p, 9, 5)), S(0.30, 0.12, 0.07), 0.5 * smooth(0.1, 0.6, fbm(p, 6, 8))), 0.20 + 0.35 * (1 if k in (2, 9) else 0))
    lathe(g, [(0.0, 0.028), (0.100, 0.028), (0.128, 0.040), (0.140, 0.066), (0.141, 0.20), (0.1425, 0.232), (0.141, 0.264), (0.141, 0.400), (0.134, 0.440), (0.112, 0.476), (0.075, 0.498), (0.030, 0.506), (0.0, 0.507)], 40, c, close=False)
    lathe(g, [(0.108, 0.004), (0.110, 0.045), (0.105, 0.045), (0.104, 0.004)], 32, c)
    # the collar that guards the valve, cut open at the front
    pts = [(math.cos(a) * 0.092, 0.0, math.sin(a) * 0.092) for a in np.linspace(0.55, TAU - 0.55, 34)]
    for y, h in ((0.560, 0.030), (0.505, 0.012)):
        tube(g, [(x, y, z) for x, _, z in pts], h, 6, lambda i, j, p: worn(red, 0.40), ry=0.0030, up=lambda i: np.array([pts[i][0], 0, pts[i][2]]) / 0.092, square=1.0, caps="flat")
    for a in np.linspace(0.7, TAU - 0.7, 5):
        box(g, (math.cos(a) * 0.092, 0.520, math.sin(a) * 0.092), (0.006, 0.075, 0.030), 0.001, rot((0, 1, 0), -a), worn(red, 0.4))
    g.mat("steel")
    rod(g, (0, 0.50, 0), (0, 0.552, 0), 0.016, 0.013, 14, BRASS)
    rod(g, (0, 0.538, 0), (0.044, 0.538, 0), 0.0105, None, 12, BRASS)
    lathe(g, [(0.0, 0.556), (0.030, 0.556), (0.034, 0.561), (0.034, 0.570), (0.029, 0.574), (0.0, 0.574)], 18, S(0.12, 0.12, 0.12), rmod=lambda t, k: 0.0022 * math.sin(t * 9), close=False)
    g.mat("alu")
    s1 = len(g.v)
    lathe(g, [(0.0, -0.014), (0.030, -0.013), (0.040, -0.006), (0.040, 0.004), (0.026, 0.013), (0.0, 0.015)], 22, S(0.60, 0.61, 0.60), close=False)
    g.move(np.eye(3), (0.078, 0.538, 0), s1)
    g.mat("rubber")
    tube(g, spline([(0.112, 0.536, 0), (0.150, 0.528, 0.01), (0.190, 0.470, 0.03), (0.212, 0.360, 0.05), (0.250, 0.330, 0.06), (0.300, 0.330, 0.06)], 26), 0.0070, 8, S(0.55, 0.22, 0.06))
    g.mat("canvas")
    tube(g, [(math.cos(a) * 0.1445, 0.330, math.sin(a) * 0.1445) for a in np.linspace(0, TAU, 36, endpoint=False)], 0.014, 6, S(0.12, 0.14, 0.18), closed=True, ry=0.0016, up=lambda i: (math.cos(i / 36 * TAU), 0, math.sin(i / 36 * TAU)), square=1.0)
    g.mat("steel")
    box(g, (0.02, 0.330, 0.1475), (0.040, 0.036, 0.006), 0.002, None, S(0.60, 0.60, 0.58))
    g.move(rot((0, 1, 0), 0.35), at, s0)


def _roller(g, at):
    """The water roller: a barrel that is pulled along by its handle like a lawn roller."""
    s0 = len(g.v)
    g.mat("plastic")
    blue = lambda t, k, p: mix(mul(S(0.085, 0.26, 0.50), 1 + 0.06 * fbm(p, 9, 2)), MUDDY, 0.45 * smooth(-0.1, 0.5, fbm(p, 8, 7)) * (1 if k in (4, 5, 8, 9, 12, 13) else 0.5))
    prof = [(0.0, -0.205), (0.055, -0.205), (0.060, -0.190), (0.165, -0.190), (0.185, -0.205), (0.215, -0.205), (0.230, -0.190), (0.230, -0.125), (0.222, -0.115), (0.222, -0.060), (0.230, -0.050), (0.230, 0.050), (0.222, 0.060), (0.222, 0.115), (0.230, 0.125), (0.230, 0.190), (0.215, 0.205), (0.185, 0.205), (0.165, 0.190), (0.060, 0.190), (0.055, 0.205), (0.0, 0.205)]
    lathe(g, prof, 40, blue, close=False)
    lathe(g, [(0.0, 0.0), (0.040, 0.0), (0.042, 0.004), (0.042, 0.024), (0.038, 0.028), (0.0, 0.028)], 18, S(0.86, 0.85, 0.80), (0.118, 0.190, 0.0), rmod=lambda t, k: 0.0016 * math.sin(t * 12) if 1 < k < 4 else 0.0, close=False)
    g.move(rot((1, 0, 0), math.pi / 2) @ rot((0, 1, 0), 0.7), (0, 0.232, 0), s0)
    g.mat("steel")
    P = [(0.0, 0.232, -0.222), (0.10, 0.215, -0.228), (0.46, 0.060, -0.190), (0.60, 0.022, -0.120), (0.62, 0.018, 0.0), (0.60, 0.022, 0.120), (0.46, 0.060, 0.190), (0.10, 0.215, 0.228), (0.0, 0.232, 0.222)]
    tube(g, spline(P, 48), 0.0080, 8, lambda i, j, p: galv((p[0], p[1] + 0.4, p[2]), 1.25))
    for sz in (-1, 1):
        rod(g, (0, 0.232, sz * 0.200), (0, 0.232, sz * 0.234), 0.014, None, 12, S(0.55, 0.55, 0.54))
    g.mat("rubber")
    tube(g, [(0.618, 0.0185, z) for z in (-0.055, 0, 0.055)], 0.0135, 10, S(0.09, 0.09, 0.085))
    g.move(np.eye(3), at, s0)


def _cable(g):
    """The orange hook-up cable from its socket across the grass to the reel."""
    org = S(0.82, 0.24, 0.025)
    g.mat("plastic")
    box(g, (L + 0.030, 0.870, -0.55), (0.055, 0.050, 0.050), 0.012, rot((0, 0, 1), 0.5), S(0.10, 0.22, 0.46))
    g.mat("rubber")
    reel = np.array([L + 0.95, 0.0, -0.95])
    P = spline([(L + 0.045, 0.850, -0.55), (L + 0.085, 0.760, -0.552), (L + 0.110, 0.50, -0.556), (L + 0.150, 0.16, -0.566), (L + 0.210, 0.024, -0.585), (L + 0.34, 0.013, -0.60), (L + 0.52, 0.013, -0.52),
                (L + 0.66, 0.013, -0.58), (L + 0.68, 0.013, -0.74), (L + 0.74, 0.020, -0.88), (L + 0.80, 0.100, -0.96)], 90)
    tube(g, P, 0.0078, 7, lambda i, j, p: mix(org, MUDDY, 0.4 * smooth(0.06, 0.0, p[1])))
    cable_reel(g, reel, 0.5)


def cable_reel(g, at, a):
    """Two flanges with fingers, wound full, on a tube stand with a grip; at: the ground under it."""
    org = S(0.82, 0.24, 0.025)
    s0 = len(g.v)
    for i in range(11):                   # turns of cable in two layers
        x = -0.070 + i * 0.0140
        for r, dx in ((0.112, 0.0), (0.125, 0.007)):
            tube(g, [(x + dx + 0.0016 * math.sin(t * 2 + i), math.cos(t) * r, math.sin(t) * r) for t in np.linspace(0, TAU, 26, endpoint=False)], 0.0076, 6, mul(org, 0.92 + 0.05 * (i % 3)), closed=True)
    g.mat("plastic")
    rod(g, (-0.094, 0, 0), (0.094, 0, 0), 0.072, None, 24, S(0.12, 0.12, 0.12))
    for sx in (-1, 1):
        lathe(g, [(0.030, 0.0), (0.090, 0.0), (0.094, 0.006), (0.165, 0.006), (0.172, 0.002), (0.172, -0.006), (0.165, -0.008), (0.030, -0.008)], 36, lambda t, k, p: S(0.13, 0.13, 0.13), M=rot((0, 0, 1), -sx * math.pi / 2), at=(sx * 0.096, 0, 0))
        for a in np.linspace(0, TAU, 6, endpoint=False):
            box(g, (sx * 0.104, math.cos(a) * 0.125, math.sin(a) * 0.125), (0.007, 0.060, 0.016), 0.002, rot((1, 0, 0), a), S(0.13, 0.13, 0.13))
    g.mat("steel")
    for sx in (-1, 1):
        P = [(sx * 0.128, -0.196, -0.115), (sx * 0.128, -0.196, 0.110), (sx * 0.128, -0.180, 0.128), (sx * 0.128, 0.0, 0.030), (sx * 0.128, 0.170, -0.018), (sx * 0.122, 0.196, -0.020), (sx * 0.050, 0.200, -0.020), (0.0, 0.200, -0.020)]
        tube(g, spline(P, 40), 0.0085, 8, lambda i, j, p: S(0.52, 0.52, 0.51))
        rod(g, (sx * 0.098, 0, 0), (sx * 0.134, 0, 0), 0.012, None, 10, S(0.50, 0.50, 0.49))
        tube(g, [(sx * 0.128, 0.02, 0.022), (sx * 0.128, -0.196, -0.100)], 0.0085, 8, S(0.52, 0.52, 0.51))
    g.mat("rubber")
    rod(g, (-0.046, 0.200, -0.020), (0.046, 0.200, -0.020), 0.0145, None, 12, S(0.09, 0.09, 0.085))
    g.move(rot((0, 1, 0), a), np.asarray(at, float) + (0, 0.206, 0), s0)


# ------------------------------------------------------------------ the roof

def teto():
    g = Geo().mat("alu")
    dome = Geo().mat("acryl")
    s_at = lambda x: float(vb.SS[np.argmin(np.abs(vb.PP[:, 0] - x) + (vb.PP[:, 1] < TOP - 0.01) * 9)])
    s = s_at(VENT[0])
    w = VENT[1]
    big, sm = rrect(s, 0, w + 0.13, w + 0.13, 0.07, 6), rrect(s, 0, w - 0.01, w - 0.01, 0.045, 6)
    f0 = len(g.f)
    loft(g, [[strip(a, b, o) for a, b in l] for l, o in ((big, 0.001), (big, 0.007), (rrect(s, 0, w + 0.05, w + 0.05, 0.06, 6), 0.009), (rrect(s, 0, w + 0.045, w + 0.045, 0.06, 6), 0.045), (sm, 0.048), (sm, 0.0))], lambda p, i, k: alu(p, 0.95))
    mid = strip(s, 0, 0.0)
    g.turn(f0, lambda q: (q[0] - mid[0], 0.12, q[2]) if q[1] < mid[1] + 0.046 and math.hypot(q[0] - mid[0], q[2]) > w * 0.51 else (mid[0] - q[0], 0.4, -q[2]))
    for a in np.linspace(-1, 1, 5):
        for sx in (-1, 1):
            screw(g, strip(s + a * (w + 0.09) / 2, sx * (w + 0.095) / 2, 0.008), (0, 1, 0), 0.0045, mul(ALU, 0.65))
            screw(g, strip(s + sx * (w + 0.095) / 2, a * (w + 0.09) / 2, 0.008), (0, 1, 0), 0.0045, mul(ALU, 0.65))
    # the milky dome, tilted open a hand's breadth on its stay
    s0, s1 = len(dome.v), len(g.v)
    rings = []
    for t, y in ((1.02, -0.012), (1.03, 0.006), (1.0, 0.022), (0.90, 0.046), (0.70, 0.068), (0.42, 0.080), (0.15, 0.083)):
        rings.append([(x * t, y, z * t) for x, z in rrect(0, 0, w + 0.075, w + 0.075, 0.09, 7)])
    f0 = len(dome.f)
    loft(dome, rings, lambda p, i, k: mix(S(0.82, 0.80, 0.70), S(0.45, 0.47, 0.32), 0.35 * smooth(0.0, 0.6, fbm(p, 9, 3))) + (0.86,), caps=(False, True))
    dome.turn(f0, lambda q: (q[0], q[1] + 0.05, q[2]))
    g.mat("alu")
    tube(g, [(x, -0.010, z) for x, z in rrect(0, 0, w + 0.085, w + 0.085, 0.09, 7)], 0.0070, 6, lambda i, j, p: alu(p), closed=True)
    T = rot((0, 0, 1), 0.13)
    at = mid + np.array([0.0, 0.082, 0.0])
    dome.move(T, at, s0)
    g.move(T, at, s1)
    for z in (-0.10, 0.10):
        rod(g, mid + (0.20, 0.046, z), mid + (0.215, 0.098, z), 0.0050, None, 8, mul(ALU, 0.8))
    # the stove's flue: a flashing, a collar, the pipe, a cowl on three straps
    x, z = 0.20, -0.765 - 0.085
    top = strip(s_at(x), z, 0.0)[1]
    pc = lambda t, k, p: mix(S(0.20, 0.195, 0.19), S(0.34, 0.19, 0.11), 0.7 * smooth(0.0, 0.6, fbm(p, 9, 4)))
    g.mat("alu")
    lathe(g, [(0.0, 0.012), (0.105, 0.003), (0.110, 0.000), (0.108, -0.006)], 28, lambda t, k, p: alu(p, 0.8), (x, top, z), close=False)
    lathe(g, [(0.082, 0.004), (0.060, 0.052), (0.056, 0.060), (0.050, 0.060)], 28, lambda t, k, p: alu(p, 0.7), (x, top, z), close=False)
    g.mat("black")
    lathe(g, [(0.044, 0.02), (0.044, 0.225), (0.047, 0.227), (0.047, 0.250), (0.044, 0.252), (0.044, 0.330), (0.040, 0.330), (0.040, 0.20), (0.0, 0.20)], 24, pc, (x, top, z), close=False)
    lathe(g, [(0.0, 0.425), (0.020, 0.420), (0.092, 0.372), (0.096, 0.366), (0.092, 0.364), (0.018, 0.408), (0.0, 0.410)], 28, pc, (x, top, z), close=False)
    for a in (0.4, 0.4 + TAU / 3, 0.4 + 2 * TAU / 3):
        d = np.array([math.cos(a), 0, math.sin(a)])
        c = np.array([x, top, z])
        tube(g, [c + d * 0.046 + (0, 0.290, 0), c + d * 0.050 + (0, 0.335, 0), c + d * 0.074 + (0, 0.374, 0)], 0.0075, 6, S(0.18, 0.17, 0.16), ry=0.0018, up=d, square=0.8, caps="flat")
    # the aerial: a mast on the back corner with its elements, the lead clipped down the edge
    return [build("teto", g, 40.0), build("teto_ablak", dome, 60.0)]


def kakas():
    """The weathervane: its stand, and the part that turns (its pivot at the origin)."""
    g = Geo().mat("iron")
    blk = lambda *a: mix(S(0.055, 0.055, 0.055), S(0.28, 0.15, 0.08), 0.55 * smooth(0.15, 0.6, fbm(a[-1], 11, 3)))
    x = 1.55
    y = strip(float(vb.SS[np.argmin(np.abs(vb.PP[:, 0] - x) + (vb.PP[:, 1] < TOP - 0.01) * 9)]), 0, 0)[1]
    lathe(g, [(0.0, 0.014), (0.030, 0.013), (0.072, 0.008), (0.075, 0.0), (0.0, 0.0)], 28, lambda t, k, p: blk(p), (x, y, 0), close=False)
    for a in np.linspace(0.4, TAU + 0.4, 4, endpoint=False):
        screw(g, (x + math.cos(a) * 0.055, y + 0.010, math.sin(a) * 0.055), (0, 1, 0), 0.0055, S(0.35, 0.34, 0.33))
    turned(g, (x, y + 0.010, 0), (x, y + 0.800, 0), [(0, 0.026), (0.02, 0.020), (0.05, 0.0125), (0.30, 0.0110), (0.33, 0.0180), (0.36, 0.0180), (0.39, 0.0110), (0.62, 0.0105), (0.66, 0.0200), (0.70, 0.0200), (0.74, 0.0100), (0.96, 0.0085), (1.0, 0.0060)], 14, lambda t, k, p: blk(p))
    cy = y + 0.550
    letters = {"É": [[(0, 0), (0, 1)], [(0, 1), (0.62, 1)], [(0, 0.52), (0.48, 0.52)], [(0, 0), (0.62, 0)], [(0.26, 1.16), (0.46, 1.38)]],
               "K": [[(0, 0), (0, 1)], [(0.62, 1), (0.02, 0.42)], [(0.20, 0.60), (0.66, 0)]],
               "D": [[(0, 0), (0, 1), (0.34, 0.98), (0.64, 0.72), (0.66, 0.30), (0.36, 0.02), (0, 0)]],
               "NY": [[(0, 0), (0, 1), (0.56, 0), (0.56, 1)], [(0.80, 1), (1.08, 0.48), (1.36, 1)], [(1.08, 0.48), (1.08, 0)]]}
    for name, a in (("É", -math.pi / 2), ("K", 0.0), ("D", math.pi / 2), ("NY", math.pi)):
        d = np.array([math.cos(a), 0, math.sin(a)])
        c = np.array([x, cy, 0])
        tube(g, spline([c + d * 0.012, c + d * 0.090 + (0, 0.012, 0), c + d * 0.190, c + d * 0.250], 12), 0.0062, 8, lambda i, j, p: blk(p))
        tube(g, [c + d * (0.060 + math.cos(t) * r) + (0, 0.034 + math.sin(t) * r, 0) for t, r in ((i / 26 * TAU * 1.4 - 1.6, 0.026 * (1 - i / 34)) for i in range(27))], 0.0036, 6, lambda i, j, p: blk(p))
        k = 0.082
        wide = 1.36 if name == "NY" else 0.64
        # each letter stands across its arm, so it reads from below and from the side
        for st in letters[name]:
            P = [c + d * 0.250 + d * (px * k) + (0, (py - 0.30) * k, 0) for px, py in st]
            tube(g, P if len(P) < 4 or name == "NY" else spline(P, 18), 0.0062, 6, lambda i, j, p: blk(p), square=0.5)
    # --- the part that turns: an arrow with a copper snail riding on it
    h = Geo().mat("iron")
    turned(h, (0, -0.030, 0), (0, 0.022, 0), [(0, 0.0110), (0.6, 0.0125), (0.8, 0.0090), (1.0, 0.004)], 12, lambda t, k, p: blk(p))
    tube(h, [(-0.40, 0.006, 0), (0.42, 0.006, 0)], 0.0072, 8, lambda i, j, p: blk(p))
    slab(h, [(0.40, -0.052), (0.52, 0.006), (0.40, 0.064), (0.432, 0.006)], -0.005, 0.005, lambda p: blk(p), 0.001)
    for s in (-1, 1):                     # the tail: two curled feathers and bars
        tube(h, spline([(-0.25, 0.006, 0), (-0.31, 0.006 + s * 0.030, 0), (-0.40, 0.006 + s * 0.052, 0), (-0.455, 0.006 + s * 0.070, 0), (-0.462, 0.006 + s * 0.042, 0), (-0.435, 0.006 + s * 0.036, 0)], 24), 0.0060, 7, lambda i, j, p: blk(p))
    for i in range(3):
        rod(h, (-0.33 - 0.035 * i, -0.030 - 0.008 * i, 0), (-0.33 - 0.035 * i, 0.042 + 0.008 * i, 0), 0.0045, None, 7, blk((i, 0, 0)))
    h.mat("steel")
    cop = lambda p: mix(mix(mul(S(0.72, 0.36, 0.19), 1 + 0.12 * fbm(p, 12, 2)), S(0.24, 0.12, 0.07), 0.35 * smooth(0.0, 0.6, fbm(p, 9, 5))), S(0.27, 0.50, 0.42), 0.85 * smooth(-0.02, 0.45, fbm(p, 6, 9) + 0.25 * smooth(0.12, 0.02, p[1])))
    body = spline([(-0.205, 0.016), (-0.10, 0.012), (0.05, 0.012), (0.175, 0.014), (0.232, 0.026), (0.262, 0.070), (0.272, 0.118), (0.252, 0.142), (0.222, 0.132), (0.196, 0.096), (0.150, 0.078), (0.02, 0.080), (-0.10, 0.062), (-0.205, 0.016)], 60)[:-1]
    slab(h, [tuple(p) for p in body], -0.0045, 0.0045, cop, 0.0015)
    disc = [(0.020 + math.cos(t) * 0.108, 0.158 + math.sin(t) * 0.102) for t in np.linspace(0, TAU, 44, endpoint=False)]
    slab(h, disc, -0.0085, 0.0085, cop, 0.0025)
    for sz in (-1, 1):
        sp = []
        for i in range(70):
            a = i / 69 * TAU * 2.7
            r = 0.094 * (1 - i / 73) ** 0.92
            sp.append((0.020 + math.cos(a - 0.6) * r, 0.158 + math.sin(a - 0.6) * r * 0.95, sz * 0.0095))
        tube(h, sp, 0.0048, 6, lambda i, j, p: mul(cop(p), 1.15))
    for dx, lean in ((0.0, 0.055), (-0.018, 0.018)):
        P = spline([(0.250 + dx, 0.130, 0), (0.262 + dx + lean * 0.5, 0.176, 0), (0.262 + dx + lean, 0.212, 0)], 10)
        tube(h, P, 0.0042, 6, lambda i, j, p: cop(p))
        lathe(h, [(0.0, -0.009), (0.0085, 0.0), (0.0, 0.009)], 10, S(0.72, 0.36, 0.19), P[-1], close=False)
    k = 0.72                              # not to outgrow the roof
    g.move(np.eye(3) * k, (x * (1 - k), y * (1 - k), 0), 0)
    h.move(np.eye(3) * k, (0, 0, 0), 0)
    print("the vane turns at", (x, round(y + 0.800 * k, 4), 0))
    return [build("kakas_allo", g, 40.0), build("kakas", h, 40.0)]


# ------------------------------------------------------------------ the steps

def lepcso():
    g = Geo().mat("wood")
    cx = (DOOR[0] + DOOR[1]) / 2
    base = S(0.46, 0.36, 0.25)
    dirt = lambda c, p: mix(c, S(0.22, 0.17, 0.12), 0.5 * smooth(0.10, 0.0, p[1]))
    for sx in (-1, 1):                    # the strings, cut to the steps
        x = cx + sx * 0.350
        loop = [(HW + 0.620, 0.0), (HW + 0.620, 0.142), (HW + 0.320, 0.142), (HW + 0.320, 0.312), (HW + 0.020, 0.312), (HW + 0.020, 0.0)]
        s0 = len(g.v)
        slab(g, [(-z, y) for z, y in loop][::-1], -0.016, 0.016, lambda p: dirt(mul(base, 0.80 * (1 + 0.16 * fbm((p[0], p[1] * 4, sx), 4, 3))), p), 0.003)
        g.move(np.array([[0, 0, 1], [0, 1, 0], [-1, 0, 0]], float), (x, 0, 0), s0)
    for y, z0, z1, k in ((0.170, HW + 0.310, HW + 0.640, 0), (0.340, HW + 0.012, HW + 0.340, 1)):
        n = 3
        d = (z1 - z0) / n
        for i in range(n):
            z = z0 + d * (i + 0.5)
            tread = lambda q, x, p, i=i, k=k: mix(mul(base, (0.92 + 0.10 * ((i * 7 + k * 3) % 3)) * (1 + 0.18 * fbm((p[0] * 1.2, q * 7, i + k), 2.5, 6))), S(0.62, 0.52, 0.39), 0.40 * math.exp(-((p[0] - cx) / 0.17) ** 2))
            board(g, (cx - 0.375, y - 0.013, z), (cx + 0.375, y - 0.013, z), d - 0.006, 0.026, (0, 0, 1), tread, 0.004, 8, 0.0008, i + k * 3.0)
            g.mat("steel")
            for sx in (-1, 1):
                screw(g, (cx + sx * 0.350, y, z), (0, 1, 0), 0.0050, S(0.30, 0.27, 0.24))
            g.mat("wood")
        board(g, (cx - 0.336, y - 0.070, z0 + 0.012), (cx + 0.336, y - 0.070, z0 + 0.012), 0.085, 0.018, (0, 1, 0), lambda q, x, p: mul(base, 0.70), 0.002, 4)
    g.mat("rubber")                       # grip strips let into the edges
    for y, z in ((0.1705, HW + 0.612), (0.3405, HW + 0.312)):
        for dz in (0.0, -0.022):
            board(g, (cx - 0.30, y, z + dz), (cx + 0.30, y, z + dz), 0.012, 0.004, (0, 0, 1), S(0.10, 0.10, 0.095), 0.001, 3)
    # --- the coir mat; the frame and the snail are let into it in dark fibre
    m = Geo().mat("filc")
    nx, nz = 44, 30
    W, D = 0.62, 0.42
    rnd = random.Random(3)
    ids = [[m.vert((-W / 2 + W * i / nx, 0.011 + rnd.uniform(-0.0012, 0.0004), -D / 2 + D * j / nz), mul(S(0.50, 0.34, 0.18), rnd.uniform(0.84, 1.14))) for j in range(nz + 1)] for i in range(nx + 1)]
    f0 = len(m.f)
    for i in range(nx):
        for j in range(nz):
            q = (ids[i][j], ids[i + 1][j], ids[i + 1][j + 1], ids[i][j + 1])
            m.face(q, [(m.v[k][0], m.v[k][2]) for k in q])
    dark = lambda: mul(S(0.105, 0.062, 0.040), rnd.uniform(0.75, 1.3))

    def ribbon(line, wide, closed=False, y=0.0128):
        """A band of dark fibre along a line of (x, up) points; its edges are as ragged as fibre is."""
        n = len(line)
        rows = []
        for i, (a, b) in enumerate(line):
            p, q = line[(i - 1) % n if closed else max(0, i - 1)], line[(i + 1) % n if closed else min(n - 1, i + 1)]
            d = unit((q[0] - p[0], q[1] - p[1], 0.0))
            w = (wide(i / (n - 1)) if callable(wide) else wide) / 2
            rows.append([m.vert((a - d[1] * w * k + rnd.uniform(-0.0009, 0.0009), y, -(b + d[0] * w * k) + rnd.uniform(-0.0009, 0.0009)), dark()) for k in (-1, 0, 1)])
        for i in range(n if closed else n - 1):
            for k in (0, 1):
                q = (rows[i][k], rows[(i + 1) % n][k], rows[(i + 1) % n][k + 1], rows[i][k + 1])
                m.face(q, [(m.v[t][0], m.v[t][2]) for t in q])
    along = lambda pts, step=0.006: [(p[0] + (q[0] - p[0]) * t / k, p[1] + (q[1] - p[1]) * t / k) for p, q in zip(pts, pts[1:]) for k in [max(1, round(math.dist(p, q) / step))] for t in range(k)] + [pts[-1]]
    bx, bz = W / 2 - 0.030, D / 2 - 0.030
    for a, b in (((-bx - 0.006, -bz), (bx + 0.006, -bz)), ((-bx - 0.006, bz), (bx + 0.006, bz)), ((-bx, -bz + 0.006), (-bx, bz - 0.006)), ((bx, -bz + 0.006), (bx, bz - 0.006))):
        ribbon(along([a, b]), 0.013)
    foot = spline([(-0.198, -0.104), (-0.12, -0.107), (0.02, -0.107), (0.13, -0.106), (0.176, -0.092), (0.194, -0.060), (0.186, -0.026), (0.160, -0.014), (0.137, -0.028), (0.122, -0.056), (0.096, -0.072), (0.0, -0.079), (-0.10, -0.084), (-0.165, -0.094)], 90)
    foot = [(p[0] + rnd.uniform(-0.0008, 0.0008), p[1] + rnd.uniform(-0.0008, 0.0008)) for p in np.asarray(foot)[:-1]]
    lay(m, mesh2d(foot, [], [(x, y) for x in np.arange(-0.19, 0.19, 0.012) for y in np.arange(-0.10, 0.0, 0.012)], gap=0.004), lambda x, y: (x, 0.0129, -y), lambda p, x, y: dark())
    ribbon([(-0.034 + math.cos(t) * r, 0.013 + math.sin(t) * r) for t, r in ((-0.75 - 0.105 * i, 0.094 * (1.0 - i / 150) ** 1.15) for i in range(138))], lambda t: 0.0135 * (1 - 0.45 * t))
    for a, b in (((0.162, -0.018), (0.152, 0.040)), ((0.180, -0.026), (0.204, 0.030))):
        ribbon(along([a, b]), 0.0075)
        ribbon([(b[0] - 0.006, b[1] + 0.002), (b[0], b[1] + 0.003), (b[0] + 0.006, b[1] + 0.002)], 0.013)
    m.turn(f0, (0, 1, 0))
    rim = [ids[i][0] for i in range(nx + 1)] + [ids[nx][j] for j in range(1, nz + 1)] + [ids[i][nz] for i in range(nx - 1, -1, -1)] + [ids[0][j] for j in range(nz - 1, 0, -1)]
    low = [m.vert((m.v[i][0] * 1.006, 0.0, m.v[i][2] * 1.006), S(0.20, 0.13, 0.08)) for i in rim]
    f0 = len(m.f)
    for i in range(len(rim)):
        j = (i + 1) % len(rim)
        q = (rim[i], rim[j], low[j], low[i])
        m.face(q, [(m.v[k][0] + m.v[k][2], m.v[k][1]) for k in q])
    m.turn(f0, lambda q: (q[0], 0, q[2]))
    m.move(rot((0, 1, 0), 0.04), (cx, 0.002, HW + 0.905), 0)
    return [build("lepcso", g), build("labtorlo", m, 30.0)]


def felirat():
    """What is lettered on: the name under the front window, the plate at the back, the painted snail."""
    from pics import sticker
    g = Geo().mat("csigahaz")
    w = 1.18
    sticker(g, lambda u, v: vb.FRONT.at((u - 0.5) * w, 1.195 + (v - 0.5) * w * 0.25, 0.0022), 24, 6)
    g.mat("kepek")
    from pics import region
    sticker(g, lambda u, v: vb.BACK.at((u - 0.5) * 0.52, 0.575 + (v - 0.5) * 0.112, 0.0135), 2, 2, region("rendszam"))
    return [build("felirat", g, 60.0, recalc=False)]


def falilampa():
    """The lamp over the front window, so that the name can be read at night: a rose, a swan's neck with a
    snail's curl in it, a red enamel shade. Its bulb hangs at (-2.815, 1.988, 0)."""
    g = Geo().mat("black")
    blk = lambda p: mul(S(0.085, 0.085, 0.080), 0.85 + 0.4 * fbm(p, 9, 3))
    foot, out = vb.FRONT.at(0, 2.045, 0.0), vb.FRONT.out(0, 2.045)
    turned(g, foot - out * 0.002, foot + out * 0.022, [(0, 0.046), (0.35, 0.046), (0.55, 0.038), (0.8, 0.018), (1.0, 0.013)], 20, lambda t, k, p: blk(p))
    up = unit(np.cross(out, (0, 0, 1)))
    for a in (0.6, 2.7, 4.8):
        screw(g, foot + out * 0.0068 + (math.cos(a) * up + math.sin(a) * np.array([0, 0, 1])) * 0.034, out, 0.0050, S(0.42, 0.40, 0.35))
    c = foot + out * 0.020
    neck = spline([c, c + out * 0.050, (-2.590, 2.128, 0), (-2.690, 2.166, 0), (-2.780, 2.142, 0), (-2.815, 2.090, 0), (-2.815, 2.052, 0)], 26)
    tube(g, neck, 0.0088, 9, lambda i, j, p: blk(p), caps="flat")
    curl = [(-2.640 - math.cos(u) * r, 2.093 + math.sin(u) * r, 0) for u, r in ((2.0 - i / 30 * TAU * 1.35, 0.052 * (1 - i / 38)) for i in range(31))]
    tube(g, curl, 0.0045, 6, lambda i, j, p: blk(p), caps="flat")
    x, red = -2.815, S(0.56, 0.105, 0.060)
    prof = [(0.012, 2.062), (0.026, 2.058), (0.030, 2.040), (0.036, 2.026), (0.066, 2.010), (0.104, 1.984), (0.116, 1.966), (0.1175, 1.960)]
    lathe(g.mat("glaze"), prof, 28, lambda t, k, p: worn(mul(red, 0.94 + 0.14 * fbm(p, 6, 6)), 0.60 if k == 7 else 0.08 + 0.30 * max(0.0, fbm(p, 14, 7))), (x, 0, 0), close=False)
    s0 = len(g.f)
    lathe(g, [(0.1168, 1.961), (0.1020, 1.980), (0.0640, 2.004), (0.0300, 2.018), (0.0, 2.019)], 28, S(0.88, 0.87, 0.81), (x, 0, 0), close=False)
    g.turn(s0, lambda q: (-(q[0] - x), -0.10, -q[2]))
    lathe(g.mat("black"), [(0.0, 2.020), (0.016, 2.018), (0.016, 2.002), (0.0, 2.000)], 12, S(0.07, 0.07, 0.07), (x, 0, 0), close=False)
    b = Geo().mat("izzo")
    lathe(b, [(0.0, 1.953), (0.014, 1.957), (0.022, 1.969), (0.023, 1.981), (0.016, 1.994), (0.010, 2.003)], 14, (1, 1, 1), (x, 0, 0), close=False)
    return [build("falilampa", g, 40.0), build("falilampa_izzo", b, 60.0)]


ALL = [ajto, csapo, parkany, alvaz, teto, kakas, lepcso, felirat, falilampa]
