"""Csigaszedő: the team's old caravan "Csigaház", inside and out, modelled in Blender and exported to
one GLB.

  blender -b --factory-startup --python tools/blender/caravan.py -- assets/props/caravan.glb kint
  blender -b --factory-startup --python tools/blender/caravan.py -- assets/props/caravan_in.glb bent
  (kint: the outside, bent: what is inside; or the names of the parts wanted)

  haz          the painted body with its trims, rails, window rubbers; haz_ablak its acrylic panes
  belso        the lining, the lino, window frames, sills and battens
  ajto         the door, its hinge at the origin; ajto_ablak its pane
  csapo        the hatch's flap, its hinge at the origin; csipke the valance; izzok the bulbs along it
  alvaz        what it stands on: rails, drawbar, coupling, legs; parkany the ledge under the hatch
  teto         the roof window and the flue; kakas_allo and kakas the weathervane, the part that turns
  lepcso, labtorlo   the steps and the doormat
  falilampa    the lamp over the front window, that lights the name; falilampa_izzo its bulb
  (what is in it: tools/blender/rooms.py)

Its space is described in van_body.py; materials are named as in scripts/gear.gd.
"""
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy  # noqa: E402
import numpy as np  # noqa: E402
from shapes import TAU, Geo, S, bake_ao, board, box, build, edge_dist, export, fbm, inside, lathe, lay, loft, mesh2d, mix, mul, rod, rot, rrect, screw, smooth, spline, tris, tube, turned, unit, worn  # noqa: E402
from shed import beam, iron, slab, steel, wood_tone  # noqa: E402
import outside  # noqa: E402
import van_body as vb  # noqa: E402
from van_body import ALU, AXLE, B, BACK, CREAM, DADO, DOOR, FAR, FLOOR, FRONT, HATCH, HW, IN_END, IN_Z, L, LEN, MINT, RS, RUST, STRIPE, TEAL, TOP, VENT, WINDOWS, YARD, skin, strip  # noqa: E402

ARGS = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
OUT = ARGS[0] if ARGS else "caravan.glb"
ONLY = ARGS[1:]

PINE = S(0.66, 0.47, 0.28)
OAK = S(0.58, 0.40, 0.23)
INNER = S(0.86, 0.83, 0.735)                   # the painted boards inside
alu = lambda p, k=1.0: mix(mul(ALU, k * (1 + 0.08 * fbm(p, 24, 3))), S(0.42, 0.40, 0.34), 0.30 * smooth(0.1, 0.6, fbm(p, 9, 8)))


def grid(xs, ys):
    X, Y = np.meshgrid(xs, ys)
    return np.stack([X.ravel(), Y.ravel()], 1)


# ------------------------------------------------------------------ the body

S_EDGE = np.linspace(0.0, LEN, int(LEN / 0.045) + 1)                # the same steps along every edge of the outline
ROWS = np.concatenate([np.arange(B + 0.03, vb.RIB0 - 0.02, 0.045), vb.RIB_ROWS, [0.955], np.arange(1.055, TOP - 0.01, 0.048)])
LINE = 0.014                                    # the colours meet inside this much of the stripe, under its trim


def body():
    g = Geo().mat("lemez")
    # --- the two long sides
    edge = [vb.outline(s, -RS) for s in S_EDGE]
    pts = grid(np.arange(-2.44, 2.45, 0.058), ROWS)
    lines = [[(-2.6, STRIPE + d), (2.6, STRIPE + d)] for d in (-LINE, LINE)]
    lines = [[(x, l[0][1]) for x in np.linspace(-2.445, 2.445, 60)] for l in lines]
    for wall, z in ((YARD, HW), (FAR, -HW)):
        holes = [vb.arch_loop()]
        if wall is YARD:
            holes += [vb.hatch_loop(), vb.door_loop()]
        holes += [wall.cut(vb.window_loop(w)) for w in WINDOWS if w[0] is wall]
        m = mesh2d(edge, holes, pts, lines, 0.016)
        calm = np.minimum.reduce([edge_dist(m[0], h) for h in holes] + [edge_dist(m[0], edge)])
        calm = {(float(p[0]), float(p[1])): smooth(0.012, 0.055, d) for p, d in zip(m[0], calm)}
        s0 = len(g.f)

        def at(x, y, z=z):
            off = vb.rib(y) * calm.get((x, y), 0.0)
            return (x, vb.crown(x, y), z + math.copysign(off, z))
        rub = np.minimum.reduce([edge_dist(m[0], h) for h in holes[:1]] + ([edge_dist(m[0], holes[2])] if wall is YARD else []))
        rub = {(float(p[0]), float(p[1])): 0.30 * smooth(0.10, 0.0, d) for p, d in zip(m[0], rub)}
        lay(g, m, at, lambda p, x, y: skin((p[0], y, p[2]), rub.get((x, y), 0.0)))
        g.turn(s0, (0, 0, z))
    # --- the ends and the roof in one piece, bent along the outline
    zz = HW - RS
    zs = np.linspace(-zz, zz, 34)
    out2 = [(s, -zz) for s in S_EDGE] + [(LEN, z) for z in zs[1:-1]] + [(s, zz) for s in S_EDGE[::-1]] + [(0.0, z) for z in zs[1:-1][::-1]]
    holes = [w[0].cut(vb.window_loop(w)) for w in WINDOWS if w[0] in (FRONT, BACK)]
    s_roof = float(vb.SS[np.argmin(np.abs(vb.PP[:, 0] - VENT[0]) + (vb.PP[:, 1] < TOP - 0.01) * 9)])
    holes.append(rrect(s_roof, 0, VENT[1], VENT[1], 0.05, 5))
    srows = sorted([vb.S_BACK + y for y in ROWS if y < 1.92] + [vb.S_FRONT - y for y in ROWS if y < 1.75] + list(np.arange(vb.S_BACK + 1.94, vb.S_FRONT - 1.76, 0.055)))
    lines = [[(s + d, z) for z in zs[1:-1]] for s in (vb.S_BACK + STRIPE, vb.S_FRONT - STRIPE) for d in (-LINE, LINE)]
    m = mesh2d(out2, holes, grid(srows, np.linspace(-zz, zz, 34)[1:-1]), lines, 0.016)
    calm = np.minimum.reduce([edge_dist(m[0], h) for h in holes] + [edge_dist(m[0], out2)])
    calm = {(float(p[0]), float(p[1])): smooth(0.012, 0.055, d) for p, d in zip(m[0], calm)}
    s0 = len(g.f)
    hgt = lambda s: s - vb.S_BACK if s < LEN / 2 else vb.S_FRONT - s
    lay(g, m, lambda s, z: strip(s, z, vb.rib(hgt(s)) * calm.get((s, z), 0.0)), lambda p, s, z: skin((p[0], p[1] if p[1] > 1.3 else hgt(s), p[2])))
    mid = np.array([0, 1.4, 0.0])
    g.turn(s0, lambda m: (m[0], (m[1] - 1.4) * 1.3, 0))
    # --- the rounded edge between them
    for sz in (-1, 1):
        s0 = len(g.f)
        loops = []
        for a in np.linspace(0, math.pi / 2, 6):
            loops.append([strip(s, sz * (zz + RS * math.sin(a)), -RS * (1 - math.cos(a))) for s in S_EDGE])
        loft(g, loops, lambda p, i, k: skin(p), closed=False)
        g.turn(s0, lambda m, sz=sz: (m[0], (m[1] - 1.4) * 1.3, sz * 0.8))
    return g


def rails(g):
    """What is screwed onto the body: awning rails along the edges, the stripe's trims, joint covers."""
    g.mat("alu")
    a45 = math.pi / 4
    s_from, s_to = 0.10, LEN - 0.10
    n = 150
    for sz in (-1, 1):
        path, ups = [], []
        for s in np.linspace(s_from, s_to, n):
            d = RS * (1 - math.cos(a45))
            p = strip(s, sz * (HW - RS + RS * math.sin(a45)), -d)
            o = unit(strip(s, 0, 0.01) - strip(s, 0, 0)) + np.array([0, 0, sz])
            path.append(p + unit(o) * 0.004)
            ups.append(unit(o))
        tube(g, path, 0.0125, 8, lambda i, j, p: alu(p), ry=0.0085, up=lambda i, U=ups: U[i], square=0.35)
        for i in range(4, n - 4, 6):
            screw(g, path[i] + ups[i] * 0.0085, ups[i], 0.0042, mul(ALU, 0.6))

    # --- the stripe: a dark band between two bright beads, a thin red line under it; open at the door
    def girdle(y, off):
        path, ups = [], []

        def side(x0, x1, z):
            k = max(2, int(abs(x1 - x0) / 0.12))
            for x in np.linspace(x0, x1, k):
                path.append((x, y, math.copysign(HW + off, z)))
                ups.append((0, 0, math.copysign(1.0, z)))

        def corner(sx, sz, to_end):
            for a in np.linspace(0, math.pi / 2, 7)[1:-1]:
                a = a if to_end else math.pi / 2 - a
                o = np.array([sx * math.sin(a), 0, sz * math.cos(a)])
                path.append(np.array([sx * (L - RS), y, sz * (HW - RS)]) + o * (RS + off))
                ups.append(o)

        def end(sx, z0, z1):
            for z in np.linspace(z0, z1, 18):
                path.append((sx * (L + off), y, z))
                ups.append((sx, 0, 0))
        side(DOOR[1] + 0.028, L - RS, 1)
        corner(1, 1, True)
        end(1, HW - RS, -(HW - RS))
        corner(1, -1, False)
        side(L - RS, -(L - RS), -1)
        corner(-1, -1, True)
        end(-1, -(HW - RS), HW - RS)
        corner(-1, 1, False)
        side(-(L - RS), DOOR[0] - 0.028, 1)
        return np.array(path), np.array(ups)
    P, U = girdle(STRIPE, 0.0025)
    g.mat("lemez")
    tube(g, P, 0.026, 8, lambda i, j, p: worn(mul(TEAL, 1 + 0.15 * fbm(p, 8, 2)), 0.34 * smooth(0.0, 0.6, fbm(p, 7, 5))), ry=0.0030, up=lambda i: U[i], square=1.0, caps="flat")
    P, U = girdle(STRIPE - 0.062, 0.0008)
    tube(g, P, 0.0070, 6, lambda i, j, p: worn(RUST, 0.45 * smooth(-0.1, 0.6, fbm(p, 9, 6))), ry=0.0016, up=lambda i: U[i], square=1.0, caps="flat")
    g.mat("alu")
    for d in (-0.029, 0.029):
        P, U = girdle(STRIPE + d, 0.004)
        tube(g, P, 0.0046, 6, lambda i, j, p: alu(p, 1.05), ry=0.0040, up=lambda i: U[i], caps="flat")
    # joint covers across the roof and down the far side, riveted
    for x in (-1.32, 0.98):
        i = int(np.argmin(np.abs(vb.PP[:, 0] - x) + (vb.PP[:, 1] < TOP - 0.01) * 9))
        board(g, strip(vb.SS[i], -(HW - 0.075), 0.0015), strip(vb.SS[i], HW - 0.075, 0.0015), 0.026, 0.003, (1, 0, 0), lambda q, x, p: alu(p, 0.95), 0.001, 3)
        for z in np.linspace(-0.93, 0.93, 13):
            screw(g, strip(vb.SS[i], z, 0.0030), (0, 1, 0), 0.0034, mul(ALU, 0.72))
    for x in (0.12, 1.95):
        for y0, y1 in ((0.92, 0.96), (1.04, 2.26)):
            board(g, (x, y0, -HW - 0.0015), (x, y1, -HW - 0.0015), 0.022, 0.003, (1, 0, 0), lambda q, x, p: alu(p, 0.95), 0.001, 3)
        for y in np.linspace(1.08, 2.22, 9):
            screw(g, (x, y, -HW - 0.003), (0, 0, -1), 0.0034, mul(ALU, 0.72))
    # the bottom edge
    for z in (-HW, HW):
        for x0, x1 in ((-L + 0.17, AXLE - 0.40), (AXLE + 0.40, L - 0.17)):
            board(g, (x0, B + 0.012, z), (x1, B + 0.012, z), 0.030, 0.007, (0, 1, 0), lambda q, x, p: mix(alu(p, 0.85), vb.MUDDY, 0.35), 0.0015, 6)
    # lips round the wheel arches
    for sz in (-1, 1):
        loop = [(x, y, sz * (HW + 0.004)) for x, y in vb.arch_loop(vb.ARCH + 0.004, B + 0.004)]
        tube(g, loop, 0.011, 8, lambda i, j, p: mix(alu(p, 0.9), vb.MUDDY, 0.25), ry=0.010, up=(0, 0, sz), caps="flat")


def trimmed(g, loop, wall, off, r, ry, col, mat, seg=8, square=0.0):
    """A moulding round an opening."""
    g.mat(mat)
    P = np.array([wall.at(a, b, off) for a, b in loop])
    U = [wall.out(a, b) for a, b in loop]
    tube(g, P, r, seg, col, closed=True, ry=ry, up=lambda i: U[i], square=square)


def reveal(g, loop, wall, o0, o1, col, mat):
    """The sides of an opening, from o0 to o1 off the painted face."""
    g.mat(mat)
    mid = np.mean([wall.at(a, b, (o0 + o1) / 2) for a, b in loop], axis=0)
    s0 = len(g.f)
    loft(g, [[wall.at(a, b, o0 + (o1 - o0) * t) for a, b in loop] for t in (0, 0.5, 1.0)], col)
    g.turn(s0, lambda m: mid - m)


def haz():
    g = body()
    rails(g)
    rub = lambda i, j, p: mul(S(0.105, 0.105, 0.10), 1 + 0.25 * fbm(p, 12, 4))
    pane = Geo().mat("acryl")
    for w in WINDOWS:
        wall = w[0]
        trimmed(g, vb.window_loop(w, 0.012), wall, 0.004, 0.021, 0.0135, rub, "rubber", 10)
        reveal(g, vb.window_loop(w), wall, 0.002, -0.050 if wall in (FAR, YARD) else -IN_END, INNER, "painted")
        # the rail the pane hangs from
        a, b, ww, hh = w[1:]
        g.mat("alu")
        board(g, wall.at(a - ww / 2 - 0.03, b + hh / 2 + 0.050, 0.012), wall.at(a + ww / 2 + 0.03, b + hh / 2 + 0.050, 0.012), 0.024, 0.020, wall.at(a, b + 0.01) - wall.at(a, b), lambda q, x, p: alu(p), 0.003, 6)
        for q in np.linspace(-ww / 2, ww / 2, 5):
            screw(g, wall.at(a + q, b + hh / 2 + 0.052, 0.022), wall.out(a, b), 0.0038, mul(ALU, 0.65))
        # the pane, bulging a little
        rings = []
        for t, off in ((1.0, 0.004), (0.985, 0.012), (0.95, 0.020), (0.86, 0.026), (0.66, 0.032), (0.34, 0.036)):
            rings.append([wall.at(a + (x - a) * t, b + (y - b) * t, off) for x, y in vb.window_loop(w, -0.002)])
        s0 = len(pane.f)
        loft(pane, rings, lambda p, i, k: (0.30, 0.33, 0.33, (0.62, 0.55, 0.42, 0.34, 0.30, 0.28)[i]), caps=(False, True))
        o = wall.out(a, b)
        pane.turn(s0, o)
        # its stays and the little knob they turn on
        g.mat("black")
        for sx in (-1, 1):
            screw(g, wall.at(a + sx * (ww / 2 - 0.075), b - hh / 2 + 0.045, 0.020), o, 0.0085, S(0.09, 0.09, 0.09))
    # the hatch's and the door's frames
    for loop, r in ((vb.hatch_loop(0.010), 0.019), (vb.door_loop(0.010), 0.021)):
        trimmed(g, loop, YARD, 0.003, r, 0.0055, lambda i, j, p: alu(p), "alu", 8, 0.7)
        reveal(g, [(a, b) for a, b in (vb.hatch_loop() if r < 0.02 else vb.door_loop())], YARD, 0.002, -0.050, lambda p, i, k: mix(INNER, S(0.40, 0.36, 0.28), 0.25 * smooth(0.0, 0.5, fbm(p, 6, 3))), "painted")
    trimmed(g, vb.door_loop(-0.004), YARD, -0.006, 0.0070, 0.0080, rub, "rubber", 6)
    # the body's half of the door's three hinges: a plate on the wall, a knuckle above and one below the door's
    g.mat("alu")
    pin = DOOR[1] + 0.022
    for y in (0.86, 1.36, 1.94):
        box(g, (pin + 0.038, y, HW + 0.0245), (0.078, 0.158, 0.0055), 0.0012, None, lambda l, p: alu(p, 0.95))
        box(g, (pin + 0.006, y, HW + 0.026), (0.018, 0.158, 0.010), 0.002, None, lambda l, p: alu(p, 0.90))
        for s in (-1, 1):
            rod(g, (pin, y + s * 0.0565, HW + 0.031), (pin, y + s * 0.080, HW + 0.031), 0.0100, None, 12, lambda t, i, p: alu(p, 0.85), 0.0015)
            for x in (0.030, 0.060):
                screw(g, (pin + x, y + s * 0.052, HW + 0.0270), (0, 0, 1), 0.0040, mul(ALU, 0.6))
    # the wheel wells
    g.mat("black")
    for sz in (-1, 1):
        loop = vb.arch_loop(vb.ARCH - 0.004, B - 0.12)
        s0 = len(g.f)
        loft(g, [[(x, y, sz * z) for x, y in loop] for z in (HW - 0.002, HW - 0.15, HW - 0.30)], lambda p, i, k: mul(S(0.17, 0.155, 0.135), 1 + 0.3 * fbm(p, 9, 2)), closed=False)
        g.turn(s0, lambda m, sz=sz: (AXLE - m[0], vb.WHEEL_Y - m[1], 0))
        s0 = len(g.f)
        m = mesh2d(loop, [], grid(np.arange(-0.2, 0.7, 0.1), np.arange(0.3, 0.7, 0.1)))
        lay(g, m, lambda x, y: (x, y, sz * (HW - 0.30)), S(0.14, 0.13, 0.115))
        g.turn(s0, (0, 0, sz))
        # the tyre has left its mud flap behind it
        g.mat("rubber")
        box(g, (AXLE + 0.40, 0.33, sz * (HW - 0.12)), (0.012, 0.22, 0.20), 0.003, rot((0, 0, 1), 0.06), S(0.09, 0.088, 0.08))
        g.mat("black")
    # under the floor
    box(g, (0, B + 0.012, 0), (2 * (L - 0.16), 0.02, 2 * HW - 0.02), 0.004, None, S(0.13, 0.12, 0.105))
    # --- lights: a cluster on either side of the back, reflectors along the sides, white ones in front
    for sz in (-1, 1):
        a = -sz * (HW - 0.17)
        g.mat("plastic")
        slab_on(g, BACK, rrect(a, 0.765, 0.17, 0.30, 0.03, 5), 0.0, 0.020, S(0.10, 0.10, 0.10))
        for b, h, col, mat in ((0.835, 0.115, None, "reflector"), (0.735, 0.060, S(0.95, 0.42, 0.03), "plastic"), (0.665, 0.050, S(0.90, 0.88, 0.84), "plastic")):
            g.mat(mat)
            slab_on(g, BACK, rrect(a, b, 0.138, h, 0.016, 5), 0.018, 0.036, col or (1, 1, 1), 0.006)
        g.mat("plastic")
        slab_on(g, FRONT, rrect(sz * (HW - 0.14), 0.80, 0.075, 0.045, 0.02, 5), 0.0, 0.020, S(0.90, 0.88, 0.82), 0.005)
        g.mat("reflector")
        rod(g, FRONT.at(sz * (HW - 0.14), 0.72, 0.0), FRONT.at(sz * (HW - 0.14), 0.72, 0.012), 0.027, None, 20, (1, 1, 1), 0.003)
        g.mat("plastic")
        for x in (-1.75, 1.10):
            if not (sz > 0 and DOOR[0] - 0.1 < x < DOOR[1] + 0.1):
                w = YARD if sz > 0 else FAR
                slab_on(g, w, rrect(x * sz, 0.545, 0.075, 0.034, 0.012, 4), 0.0, 0.014, S(0.95, 0.42, 0.03), 0.004)
    # the number plate's holder with its lamp, a grab handle either side of the back, the hook-up box
    g.mat("painted_steel")
    slab_on(g, BACK, rrect(0, 0.575, 0.55, 0.125, 0.012, 4), 0.004, 0.012, S(0.92, 0.92, 0.88), 0.002)
    g.mat("black")
    slab_on(g, BACK, rrect(0, 0.660, 0.16, 0.030, 0.010, 4), 0.0, 0.035, S(0.09, 0.09, 0.09), 0.004)
    g.mat("alu")
    for wall, sides in ((BACK, (-0.62, 0.62)), (FRONT, (-0.86, 0.86))):
        for a in sides:
            P = spline([wall.at(a, 1.12, 0.0), wall.at(a, 1.13, 0.042), wall.at(a, 1.20, 0.052), wall.at(a, 1.27, 0.042), wall.at(a, 1.28, 0.0)], 18)
            tube(g, P, 0.0085, 8, lambda i, j, p: alu(p, 1.05))
            for b in (1.12, 1.28):
                rod(g, wall.at(a, b, 0), wall.at(a, b, 0.006), 0.021, None, 16, ALU, 0.002)
    g.mat("plastic")
    slab_on(g, BACK, rrect(-0.55 * -1, 0.90 - 0.03, 0.11, 0.13, 0.015, 4), 0.0, 0.022, S(0.86, 0.85, 0.80), 0.004)
    # a wall vent for the fridge that is no longer there, a filler cap for the water
    slab_on(g, FAR, rrect(-1.95, 0.86 + 0.30, 0.34, 0.15, 0.015, 4), 0.0, 0.010, S(0.85, 0.82, 0.72), 0.003)
    for k in range(5):
        b = 1.11 + k * 0.025
        board(g, FAR.at(-2.10, b, 0.013), FAR.at(-1.80, b, 0.013), 0.018, 0.004, (0, 1, -0.9), mul(S(0.85, 0.82, 0.72), 0.86), 0.001)
    rod(g, FAR.at(-0.35, 1.20, 0), FAR.at(-0.35, 1.20, 0.020), 0.050, 0.046, 26, S(0.16, 0.30, 0.55), 0.004)
    box(g, FAR.at(-0.35, 1.20, 0.024), (0.060, 0.016, 0.012), 0.003, None, S(0.13, 0.25, 0.47))
    # where the gutter ends the rain drips from little spouts
    out = [build("haz", g, 40.0, merge=1e-5)]
    out.append(build("haz_ablak", pane, 60.0, merge=1e-5))
    return out


def slab_on(g, wall, loop, o0, o1, col, bev=0.0015):
    """A flat piece on a wall, from o0 to o1 off it, its outer edge eased."""
    c = np.mean(loop, axis=0)
    ins = [(a + (c[0] - a) * bev / max(abs(a - c[0]), 1e-3) if abs(a - c[0]) > bev else a, b + (c[1] - b) * bev / max(abs(b - c[1]), 1e-3) if abs(b - c[1]) > bev else b) for a, b in loop]
    o = wall.out(*c)
    s0 = len(g.f)
    mid = wall.at(c[0], c[1], (o0 + o1) / 2)
    loft(g, [[wall.at(a, b, o0) for a, b in loop], [wall.at(a, b, o1 - bev) for a, b in loop], [wall.at(a, b, o1) for a, b in ins]], col, caps=(False, True))
    g.turn(s0, lambda m: (m - mid) + o * 0.0001)


ALL = [haz] + outside.ALL


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    import rooms
    done = []
    for group, parts in (("kint", ALL), ("bent", rooms.ALL)):
        for fn in parts:
            if not ONLY or group in ONLY or fn.__name__ in ONLY:
                done += fn()
    clear = ("haz_ablak", "ajto_ablak", "teto_ablak", "izzok", "parazs", "belso_uveg", "felirat", "foto87", "korte", "falilampa_izzo")
    inner = [o for o in done if o.name in rooms.INSIDE and o.name not in clear]
    if inner:
        bake_ao(inner, 0.85, 24, 0.40, 0.18)
    outer = [o for o in done if o.name in ("haz", "alvaz", "parkany", "teto")]
    if outer:
        bake_ao(outer, 0.75, 20, 0.30, 0.12)
    for o in done:
        if o not in inner and o not in outer and o.name not in clear:
            bake_ao([o], 0.85, 20, 0.22, 0.12)
    for o in done:
        print("part %-14s %6d tris  %s" % (o.name, tris(o), [m.name for m in o.data.materials]))
    export(OUT, done)
    print("exported", OUT)


if __name__ == "__main__":
    main()
