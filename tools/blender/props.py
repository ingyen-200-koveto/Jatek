"""Csigaszedő small props, modelled in Blender and exported to one GLB.

  blender -b --factory-startup --python tools/blender/props.py -- assets/props/props.glb

Everything is turned on a lathe around Blender's Z (the game's Y) unless said otherwise.
The game paints them with the hand-made maps (shaders/surface.gdshader, projected in object
space), so there are no UVs; vertex colour darkens grooves, holes and hollows.

  tyre        caravan tyre, 0.6 m across, 0.17 m wide: two shoulder bands of staggered lugs,
              two grooves round it and a rib in the middle. Outer face towards +Z.
  rim         steel wheel for it: flanged barrel, dished disc with six holes, drum behind,
              hub cap and five nuts.
  gas_bottle  11 kg propane bottle with its foot ring and a collar with two hand holes
  gas_valve   the brass valve and its handwheel
  pot         terracotta flower pot with a rolled lip;  pot_soil  the soil in it
  van_body    the buyer's box van in one piece: bonnet, raked windscreen, low cab, the tall box
              behind, wheel arches, edges rounded; the sliding door on the -z side stands open
              onto the painted inside of the box. Front towards +x, 4.7 m long.
  bus_body    the Csigabusz, the old coach the caravan is traded up for: a long body with rounded roof
              edges, a raked windscreen, the folding-door opening, a long serving hatch on the +z side,
              six windows on the far side, a back window and wheel arches cut through a two-skin
              shell. Front towards -x, 8.1 m long; the game paints the livery by height.
  geranium    a potted geranium: scalloped leaves with a darker zone, four heads of flowers
              (one-sided leaves and petals: draw it with culling off)
"""
import math
import random
import sys

import bpy
from mathutils import Vector

OUT = sys.argv[sys.argv.index("--") + 1] if "--" in sys.argv else "props.glb"
TAU = math.tau


class Geo:
    def __init__(self):
        self.v = []
        self.c = []
        self.f = []

    def vert(self, p, col):
        self.v.append(tuple(p))
        c = col if len(col) == 4 else (col[0], col[1], col[2], 1.0)
        self.c.append(tuple(c))
        return len(self.v) - 1

    def face(self, idx):
        self.f.append(tuple(idx))


def grey(k):
    return (k, k, k, 1.0)


def lathe(g, prof, thetas, rmod=None, col=None, skip=None, closed=True):
    """Turns prof [(r, z)] round Z at the given angles. rmod(ti, pi) adds to the radius,
    col(ti, pi) gives the vertex colour, skip(ti, pi) leaves out the quad after (ti, pi)."""
    rows = []
    nt = len(thetas)
    for pi, (r, z) in enumerate(prof):
        if r < 1e-6:
            rows.append([g.vert((0, 0, z), col(0, pi) if col else grey(1.0))] * nt)
            continue
        row = []
        for ti, t in enumerate(thetas):
            rr = r + (rmod(ti, pi) if rmod else 0.0)
            row.append(g.vert((rr * math.cos(t), rr * math.sin(t), z), col(ti, pi) if col else grey(1.0)))
        rows.append(row)
    for pi in range(len(prof) - 1):
        for ti in range(nt if closed else nt - 1):
            if skip and skip(ti, pi):
                continue
            a, b = rows[pi][ti], rows[pi][(ti + 1) % nt]
            c, d = rows[pi + 1][(ti + 1) % nt], rows[pi + 1][ti]
            if a == b:
                g.face((a, c, d))
            elif c == d:
                g.face((a, b, c))
            else:
                g.face((a, b, c, d))
    return rows


def even(n, off=0.0):
    return [off + TAU * i / n for i in range(n)]


def obj(name, g, smooth_angle=40.0):
    me = bpy.data.meshes.new(name)
    me.from_pydata(g.v, [], g.f)
    me.update()
    col = me.color_attributes.new(name="Col", type='FLOAT_COLOR', domain='POINT')
    for i, c in enumerate(g.c):
        col.data[i].color = c
    me.color_attributes.active_color = col
    for p in me.polygons:
        p.use_smooth = True
    if hasattr(me, "use_auto_smooth"):
        me.use_auto_smooth = True
        me.auto_smooth_angle = math.radians(smooth_angle)
    mat = bpy.data.materials.get("prop") or bpy.data.materials.new("prop")
    me.materials.append(mat)
    ob = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(ob)
    if not hasattr(me, "use_auto_smooth"):
        # Blender 4.1 and later: smooth by angle as a modifier, applied on export
        mod = ob.modifiers.new("smooth", 'NODES')
        try:
            bpy.ops.object.shade_smooth_by_angle({"object": ob}, angle=math.radians(smooth_angle))
        except Exception:
            ob.modifiers.remove(mod)
    print(name, len(g.f), "faces")
    return ob


# ---------------------------------------------------------------- the tyre

def tyre():
    g = Geo()
    R, W = 0.3, 0.17
    N = 24                          # lugs round each shoulder
    P = TAU / N
    gw = P * 0.22                   # lateral groove width
    th = []
    kind_a, kind_b = [], []         # 1 where that shoulder's groove floor is
    for i in range(N):
        a = i * P
        for off, ka, kb in [(0, 0, 0), (0.2 * gw, 1, 0), (0.8 * gw, 1, 0), (gw, 0, 0), ((gw + P / 2) / 2, 0, 0),
                            (P / 2, 0, 0), (P / 2 + 0.2 * gw, 0, 1), (P / 2 + 0.8 * gw, 0, 1), (P / 2 + gw, 0, 0),
                            ((P / 2 + gw + P) / 2, 0, 0)]:
            th.append(a + off)
            kind_a.append(ka)
            kind_b.append(kb)
    D = 0.009                       # tread depth
    side = [(0.2, -0.074), (0.212, -0.081), (0.235, -0.086), (0.262, -0.0865), (0.281, -0.082), (0.291, -0.077)]
    # tread columns: (z, which shoulder or 0 for the rib, in a ring groove)
    tread = [(-0.0725, -1, False), (-0.068, -1, False), (-0.037, -1, False), (-0.034, 0, True), (-0.027, 0, True),
             (-0.024, 0, False), (0.0, 0, False), (0.024, 0, False), (0.027, 0, True), (0.034, 0, True),
             (0.037, 1, False), (0.068, 1, False), (0.0725, 1, False)]
    prof = list(side)
    info = [None] * len(side)
    for z, sh, ring in tread:
        rr = R - (0.004 if abs(z) > 0.07 else (0.0015 if abs(z) > 0.06 else 0.0))
        prof.append((rr, z))
        info.append((sh, ring))
    for r, z in reversed(side):
        prof.append((r, -z))
        info.append(None)

    def low(ti, pi):
        inf = info[pi]
        if inf is None:
            return False
        sh, ring = inf
        if ring:
            return True
        return (sh < 0 and kind_a[ti]) or (sh > 0 and kind_b[ti])

    def rmod(ti, pi):
        return -D if low(ti, pi) else 0.0

    def col(ti, pi):
        if info[pi] is None:
            # sidewall: a touch lighter where the rubber has dried out, a little grey band
            return grey(0.85 if abs(prof[pi][1]) > 0.084 else 0.95)
        return grey(0.55) if low(ti, pi) else grey(1.0)

    lathe(g, prof, th, rmod, col)
    return obj("tyre", g, 50)


# ---------------------------------------------------------------- the steel wheel

def rim():
    g = Geo()
    th = even(60)
    # the barrel, flange to flange (the tyre's beads sit on it)
    barrel = [(0.206, 0.081), (0.2, 0.076), (0.196, 0.068), (0.19, 0.062), (0.188, 0.03), (0.186, -0.03),
              (0.19, -0.062), (0.196, -0.068), (0.2, -0.076), (0.206, -0.081)]
    lathe(g, barrel, th, col=lambda ti, pi: grey(1.0 if pi < 3 else 0.5))
    # the dished disc, out to in, with six holes in the slope
    disc = [(0.188, 0.032), (0.17, 0.036), (0.15, 0.042), (0.135, 0.048), (0.12, 0.053), (0.1, 0.061),
            (0.085, 0.066), (0.07, 0.068), (0.05, 0.068)]
    nh = 6

    def hole(ti, pi):
        if pi not in (2, 3):
            return False
        f = (th[ti] / TAU * nh + 0.25) % 1.0
        return 0.12 < f < 0.38

    def dcol(ti, pi):
        # darker round the holes and in the bottom of the dish
        f = (th[ti] / TAU * nh + 0.25) % 1.0
        near = pi in (1, 2, 3, 4) and 0.05 < f < 0.45
        return grey(0.7 if near else (0.85 if pi in (0, 1) else 1.0))

    lathe(g, disc, th, col=dcol, skip=hole)
    # hub cap
    cap = [(0.05, 0.068), (0.046, 0.074), (0.04, 0.084), (0.03, 0.092), (0.016, 0.096), (0.0, 0.097)]
    lathe(g, cap, even(32), col=lambda ti, pi: grey(1.0))
    # brake drum behind, dark
    drum = [(0.0, 0.035), (0.15, 0.035), (0.155, 0.03), (0.155, -0.06), (0.0, -0.06)]
    lathe(g, drum, even(32), col=lambda ti, pi: grey(0.12))
    # five nuts on the hub
    for k in range(5):
        a = TAU * k / 5 + 0.3
        cx, cy = 0.06 * math.cos(a), 0.06 * math.sin(a)
        hexp = [(0.0, 0.068), (0.0095, 0.068), (0.0095, 0.079), (0.007, 0.082), (0.0, 0.082)]
        rows = []
        for r, z in hexp:
            row = []
            for i in range(6):
                t = TAU * i / 6 + a
                row.append(g.vert((cx + r * math.cos(t), cy + r * math.sin(t), z), grey(0.9)))
            rows.append(row)
        for pi in range(len(hexp) - 1):
            for i in range(6):
                q = (rows[pi][i], rows[pi][(i + 1) % 6], rows[pi + 1][(i + 1) % 6], rows[pi + 1][i])
                if q[0] == q[1] or len(set(q)) < 4:
                    continue
                g.face(q)
        top = g.vert((cx, cy, 0.082), grey(0.9))
        for i in range(6):
            g.face((rows[-2][i], rows[-2][(i + 1) % 6], top))
    return obj("rim", g, 35)


# ---------------------------------------------------------------- the gas bottle

def gas_bottle():
    g = Geo()
    th = even(40)
    body = [(0.0, 0.045), (0.06, 0.047), (0.1, 0.054), (0.125, 0.066), (0.137, 0.084), (0.141, 0.105),
            (0.142, 0.2), (0.142, 0.36), (0.141, 0.4), (0.136, 0.425), (0.124, 0.448), (0.1, 0.468),
            (0.065, 0.481), (0.03, 0.486), (0.022, 0.49), (0.022, 0.505), (0.0, 0.505)]
    # a weld seam round the middle and the paint worn at the bottom
    lathe(g, body, th, col=lambda ti, pi: grey(0.8 if pi <= 3 else 1.0))
    seam = [(0.142, 0.268), (0.1445, 0.272), (0.1445, 0.278), (0.142, 0.282)]
    lathe(g, seam, th, col=lambda ti, pi: grey(0.9))
    foot = [(0.118, 0.0), (0.126, 0.0), (0.127, 0.058), (0.12, 0.06), (0.118, 0.0)]
    lathe(g, foot, th, col=lambda ti, pi: grey(0.6 if pi < 2 else 0.85))
    # the collar: two skins, two hand holes through it, a rolled top
    collar = [(0.086, 0.47), (0.09, 0.472), (0.09, 0.535), (0.09, 0.565), (0.09, 0.585), (0.094, 0.59),
              (0.094, 0.6), (0.086, 0.6), (0.084, 0.59), (0.084, 0.565), (0.084, 0.535), (0.084, 0.472), (0.086, 0.47)]
    th2 = even(48)

    def holes(ti, pi):
        if pi not in (2, 9):
            return False
        t = th2[ti] % math.pi
        return 0.35 < t < 1.2

    lathe(g, collar, th2, col=lambda ti, pi: grey(0.95 if pi < 7 else 0.75), skip=holes)
    return obj("gas_bottle", g, 40)


def gas_valve():
    g = Geo()
    body = [(0.0, 0.505), (0.02, 0.505), (0.02, 0.53), (0.016, 0.535), (0.016, 0.56), (0.0, 0.56)]
    lathe(g, body, even(16), col=lambda ti, pi: grey(0.9))
    # the outlet sticking out sideways
    out = [(0.0, 0.0), (0.008, 0.0), (0.008, 0.035), (0.0, 0.035)]
    base = len(g.v)
    lathe(g, out, even(10), col=lambda ti, pi: grey(0.8))
    for i in range(base, len(g.v)):
        x, y, z = g.v[i]
        g.v[i] = (z, y, x + 0.52)
    # the handwheel: a ring with three spokes on a spindle
    spindle = [(0.0, 0.56), (0.005, 0.56), (0.005, 0.585), (0.0, 0.585)]
    lathe(g, spindle, even(8), col=lambda ti, pi: grey(0.8))
    ring_r, tube_r = 0.032, 0.005
    nu, nv = 24, 8
    rows = []
    for i in range(nu):
        u = TAU * i / nu
        row = []
        for j in range(nv):
            v = TAU * j / nv
            r = ring_r + tube_r * math.cos(v)
            row.append(g.vert((r * math.cos(u), r * math.sin(u), 0.585 + tube_r * math.sin(v)), grey(1.0)))
        rows.append(row)
    for i in range(nu):
        for j in range(nv):
            g.face((rows[i][j], rows[(i + 1) % nu][j], rows[(i + 1) % nu][(j + 1) % nv], rows[i][(j + 1) % nv]))
    for k in range(3):
        a = TAU * k / 3
        d = Vector((math.cos(a), math.sin(a), 0))
        s = Vector((-d.y, d.x, 0)) * 0.003
        p0, p1 = d * 0.004, d * (ring_r - 0.002)
        q = [g.vert(tuple(p + s + Vector((0, 0, 0.583))), grey(0.95)) for p in (p0, p1)]
        q += [g.vert(tuple(p - s + Vector((0, 0, 0.583))), grey(0.95)) for p in (p1, p0)]
        q2 = [g.vert(tuple(Vector(g.v[i]) + Vector((0, 0, 0.004))), grey(0.95)) for i in q]
        g.face((q[0], q[1], q[2], q[3]))
        g.face((q2[3], q2[2], q2[1], q2[0]))
        g.face((q[0], q[3], q2[3], q2[0]))
        g.face((q[1], q2[1], q2[2], q[2]))
    return obj("gas_valve", g, 40)


# ---------------------------------------------------------------- the flower pot

def pot():
    g = Geo()
    th = even(28)
    prof = [(0.0, 0.0), (0.088, 0.0), (0.095, 0.006), (0.098, 0.014), (0.121, 0.168), (0.123, 0.172),
            (0.136, 0.175), (0.141, 0.182), (0.142, 0.212), (0.138, 0.22), (0.126, 0.221), (0.12, 0.214),
            (0.117, 0.19), (0.114, 0.16)]
    # rough wear on the rim, darker inside
    random.seed(4)
    wob = [random.uniform(-0.0012, 0.0012) for _ in th]
    lathe(g, prof, th, rmod=lambda ti, pi: wob[ti] if pi > 5 else 0.0,
          col=lambda ti, pi: grey(0.85 if pi < 3 else (0.6 if pi >= 11 else 1.0)))
    ob = obj("pot", g, 50)
    s = Geo()
    soil = [(0.115, 0.172), (0.08, 0.178), (0.04, 0.181), (0.0, 0.182)]
    random.seed(5)
    bumps = [random.uniform(-0.004, 0.004) for _ in range(28 * 4)]
    rows = lathe(s, soil, th, col=lambda ti, pi: grey(1.0))
    for pi, row in enumerate(rows[1:3], 1):
        for ti, vi in enumerate(row):
            x, y, z = s.v[vi]
            s.v[vi] = (x, y, z + bumps[pi * 28 + ti])
    obj("pot_soil", s, 60)
    return ob


# ---------------------------------------------------------------- the geranium

def geranium():
    g = Geo()
    random.seed(11)
    leaf_c = (0.16, 0.34, 0.09)
    zone_c = (0.1, 0.2, 0.06)
    stem_c = (0.3, 0.45, 0.16)

    def stem(a, b, r, c):
        d = (b - a).normalized()
        s = d.orthogonal().normalized() * r
        t = d.cross(s).normalized() * r
        ring0, ring1 = [], []
        for i in range(4):
            ang = TAU * i / 4
            o = s * math.cos(ang) + t * math.sin(ang)
            ring0.append(g.vert(tuple(a + o), c))
            ring1.append(g.vert(tuple(b + o * 0.7), c))
        for i in range(4):
            g.face((ring0[i], ring0[(i + 1) % 4], ring1[(i + 1) % 4], ring1[i]))

    def leaf(base, out, size):
        # a round, cupped leaf with a scalloped edge and the horseshoe zone geraniums have
        out = out.normalized()
        flat = Vector((out.x, out.y, 0)).normalized() if abs(out.z) < 0.99 else Vector((1, 0, 0))
        side = Vector((-flat.y, flat.x, 0))
        centre = base + out * size * 0.9
        stem(base, centre, 0.003, stem_c)
        tilt = Vector((0, 0, 1)) * 0.7 + flat * 0.3
        up = tilt.normalized()
        fwd = side.cross(up).normalized()
        n = 14
        mid = g.vert(tuple(centre + up * size * 0.12), (leaf_c[0] * 1.1, leaf_c[1] * 1.1, leaf_c[2], 1))
        zone = []
        rim_v = []
        for i in range(n):
            a = TAU * i / n
            sc = 1.0 + 0.12 * math.cos(a * 7)       # scallops
            dirv = side * math.cos(a) + fwd * math.sin(a)
            p1 = centre + dirv * size * 0.55 * sc + up * size * 0.05
            p2 = centre + dirv * size * sc + up * size * (0.12 + 0.06 * math.sin(a * 2))
            zone.append(g.vert(tuple(p1), (*zone_c, 1)))
            rim_v.append(g.vert(tuple(p2), (leaf_c[0] * 0.9, leaf_c[1] * 0.95, leaf_c[2], 1)))
        for i in range(n):
            j = (i + 1) % n
            g.face((mid, zone[i], zone[j]))
            g.face((zone[i], rim_v[i], rim_v[j], zone[j]))

    def floret(c, d, s, col):
        d = d.normalized()
        a1 = d.orthogonal().normalized()
        a2 = d.cross(a1)
        ctr = g.vert(tuple(c), (0.95, 0.85, 0.4, 1))
        for k in range(5):
            ang = TAU * k / 5
            p = a1 * math.cos(ang) + a2 * math.sin(ang)
            q = a1 * math.cos(ang + 0.55) + a2 * math.sin(ang + 0.55)
            r = a1 * math.cos(ang - 0.55) + a2 * math.sin(ang - 0.55)
            tip = g.vert(tuple(c + p * s + d * s * 0.2), col)
            l = g.vert(tuple(c + r * s * 0.55 + d * s * 0.1), col)
            rr = g.vert(tuple(c + q * s * 0.55 + d * s * 0.1), col)
            g.face((ctr, l, tip, rr))

    for i in range(13):
        a = TAU * i / 13 + random.uniform(-0.2, 0.2)
        out = Vector((math.cos(a), math.sin(a), random.uniform(0.3, 1.1)))
        leaf(Vector((0, 0, 0.02 + random.uniform(0, 0.04))), out, random.uniform(0.045, 0.06))
    reds = [(0.78, 0.06, 0.05, 1), (0.85, 0.1, 0.07, 1), (0.7, 0.04, 0.05, 1)]
    for h in range(4):
        a = TAU * h / 4 + 0.4
        top = Vector((0.055 * math.cos(a), 0.055 * math.sin(a), 0.19 + 0.025 * (h % 3)))
        stem(Vector((0, 0, 0.03)), top, 0.0035, stem_c)
        for k in range(16):
            phi = random.uniform(0, TAU)
            el = random.uniform(0.1, 1.3)
            d = Vector((math.cos(phi) * math.cos(el), math.sin(phi) * math.cos(el), math.sin(el)))
            floret(top + d * 0.036, d, 0.017, reds[(h + k) % 3])
    return obj("geranium", g, 80)


# ---------------------------------------------------------------- the van

def prism(g, prof, z0, z1, col, flip=False):
    """prof [(x, y)] anticlockwise, extruded from z0 to z1 (Blender: x, -z, y so the game sees x, y, z)."""
    n = len(prof)
    a = [g.vert((x, -z0, y), col) for x, y in prof]
    b = [g.vert((x, -z1, y), col) for x, y in prof]
    if not flip:
        g.face(tuple(reversed(a)))
        g.face(tuple(b))
    else:
        g.face(tuple(a))
        g.face(tuple(reversed(b)))
    for i in range(n):
        j = (i + 1) % n
        q = (a[i], a[j], b[j], b[i])
        g.face(tuple(reversed(q)) if flip else q)


def arch(xc, yc, r, y_cut, steps=14):
    dx = math.sqrt(r * r - (y_cut - yc) ** 2)
    a0 = math.atan2(y_cut - yc, -dx)      # left foot (angle near pi)
    a1 = math.atan2(y_cut - yc, dx)       # right foot (angle near 0)
    pts = []
    for i in range(steps + 1):
        t = a0 + (a1 - a0 - TAU if a1 - a0 > 0 else a1 - a0) * i / steps
        pts.append((xc + r * math.cos(t), yc + r * math.sin(t)))
    return pts


def mesh_of(name, g):
    me = bpy.data.meshes.new(name + "_tmp")
    me.from_pydata(g.v, [], g.f)
    me.update()
    ob = bpy.data.objects.new(name + "_tmp", me)
    bpy.context.scene.collection.objects.link(ob)
    return ob


def van_body():
    y0 = 0.48
    hw = 0.96
    bottom = [(-2.15, y0)]
    for xc in (-1.35, 1.55):
        bottom += arch(xc, 0.40, 0.45, y0)
    bottom += [(2.52, y0)]
    top = [(2.52, 0.98), (2.5, 1.06), (2.44, 1.13), (2.24, 1.72), (2.12, 1.79), (1.2, 1.81), (1.05, 1.81),
           (1.05, 2.22), (-2.15, 2.22)]
    prof = bottom + top
    g = Geo()
    prism(g, prof, -hw, hw, grey(1.0))
    # the box's painted inside, a second skin facing in, so the open door shows a room
    inner = [(-2.1, 0.55), (0.98, 0.55), (0.98, 2.16), (-2.1, 2.16)]
    prism(g, inner, -hw + 0.035, hw - 0.035, grey(1.0), flip=True)
    # and the cab's inside, seen through the windscreen and the door windows
    # its floor steps up over the front wheel's tunnel (the arch runs right across the body), so the skin
    # stays inside the outer one; a skin poking out through the arch fools the boolean into a solid cab
    cab = [(1.1, 0.99), (2.04, 0.99), (2.04, 0.55), (2.44, 0.55), (2.44, 1.02), (2.37, 1.12), (2.18, 1.68), (2.08, 1.74), (1.1, 1.74)]
    prism(g, cab, -hw + 0.035, hw - 0.035, grey(1.0), flip=True)
    body = mesh_of("van_body", g)
    bev = body.modifiers.new("bevel", 'BEVEL')
    bev.width = 0.075
    bev.segments = 3
    bev.limit_method = 'ANGLE'
    bev.angle_limit = math.radians(35)
    cut_g = Geo()
    prism(cut_g, [(-0.85, 0.6), (0.42, 0.6), (0.42, 2.02), (-0.85, 2.02)], -1.3, -0.9, grey(1.0))
    cutter = mesh_of("van_cut", cut_g)
    cutter.hide_render = True
    bo = body.modifiers.new("door", 'BOOLEAN')
    bo.operation = 'DIFFERENCE'
    bo.solver = 'EXACT'
    bo.object = cutter
    # the windscreen and the two cab door windows, cut right through
    win_g = Geo()
    prism(win_g, [(2.27, 1.19), (2.62, 1.19), (2.45, 1.67), (2.1, 1.67)], -0.78, 0.78, grey(1.0))
    for zs in ((0.8, 1.2), (-1.2, -0.8)):
        prism(win_g, [(1.31, 1.21), (2.08, 1.21), (2.08, 1.69), (1.31, 1.69)], zs[0], zs[1], grey(1.0))
    wins = mesh_of("van_wins", win_g)
    wins.hide_render = True
    bw = body.modifiers.new("windows", 'BOOLEAN')
    bw.operation = 'DIFFERENCE'
    bw.solver = 'EXACT'
    bw.object = wins
    dg = bpy.context.evaluated_depsgraph_get()
    ev = body.evaluated_get(dg)
    me = bpy.data.meshes.new_from_object(ev)
    bpy.data.objects.remove(body)
    bpy.data.objects.remove(cutter)
    bpy.data.objects.remove(wins)
    out = Geo()
    for v in me.vertices:
        x, y, z = v.co        # Blender y is the game's -z, Blender z is up
        inside = (-2.1 + 0.01 < x < 0.98 - 0.01) and (0.55 + 0.01 < z < 2.16 - 0.01) and abs(y) < hw - 0.03
        in_cab = (1.1 - 0.01 < x < 2.44 + 0.01) and (0.55 - 0.01 < z < 1.74 + 0.01) and abs(y) < hw - 0.03
        if inside:
            c = 0.42 + 0.25 * min(1.0, (z - 0.55) / 1.6)
        elif in_cab:
            c = 0.22 + 0.1 * min(1.0, (z - 0.55) / 1.2)
        else:
            # road dirt up from the sills and round the arches, a little rain streaking down the back
            k = max(0.0, min(1.0, (0.95 - z) / 0.45))
            c = 1.0 - 0.28 * k * k - (0.08 if x < -2.1 and z < 1.2 else 0.0)
        out.vert((x, y, z), grey(c))
    for p in me.polygons:
        out.face(tuple(p.vertices))
    bpy.data.meshes.remove(me)
    return obj("van_body", out, 35)


# ---------------------------------------------------------------- the bus

# shared with scripts/world_base.gd (BUS_*): keep the two in step
BUS_HW = 1.22
BUS_AXLES = (-2.35, 2.35)
BUS_WHEEL_Y = 0.525
BUS_DOOR = (-3.88, -3.06, 0.55, 2.62)
BUS_HATCH = (-1.65, 2.8, 1.5, 2.58)


def offset_poly(prof, d):
    """Move every corner of a convex anticlockwise outline d inwards."""
    n = len(prof)
    out = []
    for i in range(n):
        a = Vector((prof[i - 1][0], prof[i - 1][1]))
        b = Vector((prof[i][0], prof[i][1]))
        c = Vector((prof[(i + 1) % n][0], prof[(i + 1) % n][1]))
        e0 = (b - a).normalized()
        e1 = (c - b).normalized()
        n0 = Vector((-e0.y, e0.x))       # inward for an anticlockwise outline
        n1 = Vector((-e1.y, e1.x))
        m = (n0 + n1).normalized()
        k = d / max(0.3, m.dot(n0))
        p = b + m * k
        out.append((p.x, p.y))
    return out


def circle(xc, yc, r, n=28):
    return [(xc + r * math.cos(TAU * i / n), yc + r * math.sin(TAU * i / n)) for i in range(n)]


def box_cut(g, x0, x1, y0, y1, z0, z1):
    prism(g, [(x0, y0), (x1, y0), (x1, y1), (x0, y1)], z0, z1, grey(1.0))


def bus_body():
    hw = BUS_HW
    # the side view, anticlockwise: along the bottom to the back, up it, over the roof, down the raked front
    prof = [(-4.18, 0.42), (3.76, 0.42), (3.82, 0.55), (3.82, 2.72), (3.77, 2.87), (3.66, 2.97), (3.47, 3.04),
            (3.2, 3.06), (-3.3, 3.06), (-3.6, 3.035), (-3.83, 2.96), (-3.99, 2.83), (-4.07, 2.66),
            (-4.23, 1.34), (-4.25, 0.6)]
    g = Geo()
    prism(g, prof, -hw, hw, grey(1.0))
    # the inside skin, 5 cm in: a hollow shell the windows and the door can be cut through
    inner = offset_poly(prof, 0.05)
    prism(g, inner, -hw + 0.05, hw - 0.05, (0.62, 0.52, 0.42, 1.0), flip=True)
    body = mesh_of("bus_body", g)
    bev = body.modifiers.new("bevel", 'BEVEL')
    bev.width = 0.13
    bev.segments = 4
    bev.limit_method = 'ANGLE'
    bev.angle_limit = math.radians(35)
    cut = Geo()
    # the windscreen, the back window
    box_cut(cut, -4.7, -3.7, 1.4, 2.56, -1.05, 1.05)
    box_cut(cut, 3.4, 4.2, 1.96, 2.6, -0.84, 0.84)
    # the far side: six windows
    for x0 in (-3.55, -2.4, -1.25, -0.1, 1.05, 2.2):
        box_cut(cut, x0, x0 + 0.95, 1.62, 2.5, -hw - 0.4, -hw + 0.3)
    # the yard side: the door, a window, the long hatch, a little window at the back
    d = BUS_DOOR
    box_cut(cut, d[0], d[1], d[2], d[3], hw - 0.3, hw + 0.4)
    box_cut(cut, -2.85, -1.88, 1.62, 2.5, hw - 0.3, hw + 0.4)
    h = BUS_HATCH
    box_cut(cut, h[0], h[1], h[2], h[3], hw - 0.3, hw + 0.4)
    box_cut(cut, 3.0, 3.55, 1.62, 2.5, hw - 0.3, hw + 0.4)
    # wheel arches, both sides (the back ones wider for the twin tyres)
    for x in BUS_AXLES:
        for zs in ((hw - 0.42, hw + 0.4), (-hw - 0.4, -hw + 0.42)):
            prism(cut, circle(x, BUS_WHEEL_Y, 0.63), zs[0], zs[1], grey(1.0))
    cutter = mesh_of("bus_cut", cut)
    cutter.hide_render = True
    bo = body.modifiers.new("holes", 'BOOLEAN')
    bo.operation = 'DIFFERENCE'
    bo.solver = 'EXACT'
    bo.object = cutter
    dg = bpy.context.evaluated_depsgraph_get()
    ev = body.evaluated_get(dg)
    me = bpy.data.meshes.new_from_object(ev, depsgraph=dg)
    bpy.data.objects.remove(body)
    bpy.data.objects.remove(cutter)
    out = Geo()
    # which skin each vertex belongs to: the inner one is everything 3 cm inside the outline
    def inside2d(px, py, poly):
        c = False
        n = len(poly)
        for i in range(n):
            x1, y1 = poly[i]
            x2, y2 = poly[(i + 1) % n]
            if (y1 > py) != (y2 > py) and px < (x2 - x1) * (py - y1) / (y2 - y1) + x1:
                c = not c
        return c
    probe = offset_poly(prof, 0.03)
    for v in me.vertices:
        x, y, z = v.co        # Blender y is the game's -z, Blender z is up
        is_in = inside2d(x, z, probe) and abs(y) < hw - 0.03
        if is_in:
            c = (0.62, 0.52, 0.42, 1.0)
        else:
            # road dirt up from the sills and round the arches, rain streaks down the back
            k = max(0.0, min(1.0, (1.05 - z) / 0.6))
            near = min(abs(x - BUS_AXLES[0]), abs(x - BUS_AXLES[1]))
            k = max(k, max(0.0, 1.0 - near / 0.9) * max(0.0, min(1.0, (1.4 - z) / 0.6)))
            g2 = 1.0 - 0.3 * k * k - (0.07 if x > 3.7 and z < 1.6 else 0.0)
            c = grey(g2)
        # modelled nose at -x; the game drives it nose to +x, so mirror on the way out
        out.vert((-x, y, z), c)
    for p in me.polygons:
        out.face(tuple(reversed(p.vertices)))
    bpy.data.meshes.remove(me)
    return obj("bus_body", out, 35)


def main():
    for o in list(bpy.data.objects):
        bpy.data.objects.remove(o)
    tyre()
    rim()
    gas_bottle()
    gas_valve()
    pot()
    geranium()
    van_body()
    bus_body()
    bpy.ops.export_scene.gltf(filepath=OUT, export_format='GLB', export_colors=True, export_normals=True,
                              export_texcoords=False, export_materials='PLACEHOLDER', export_animations=False,
                              export_yup=True)
    print("wrote", OUT)


main()
