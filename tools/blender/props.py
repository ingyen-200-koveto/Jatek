"""The caravan's and the team car's wheel, modelled in Blender and exported to one GLB.

  blender -b --factory-startup --python tools/blender/props.py -- assets/props/props.glb

Everything is turned on a lathe around Blender's Z (the game's Y) unless said otherwise.
The game paints them with the hand-made maps (shaders/surface.gdshader, projected in object
space), so there are no UVs; vertex colour darkens grooves, holes and hollows.

  tyre        caravan tyre, 0.6 m across, 0.17 m wide: two shoulder bands of staggered lugs,
              two grooves round it and a rib in the middle. Outer face towards +Z.
  rim         steel wheel for it: flanged barrel, dished disc with six holes, drum behind,
              hub cap and five nuts.
"""
import math
import sys

import bpy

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

def main():
    for o in list(bpy.data.objects):
        bpy.data.objects.remove(o)
    tyre()
    rim()
    bpy.ops.export_scene.gltf(filepath=OUT, export_format='GLB', export_colors=True, export_normals=True,
                              export_texcoords=False, export_materials='PLACEHOLDER', export_animations=False,
                              export_yup=True)
    print("wrote", OUT)


main()
