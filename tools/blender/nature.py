"""Csigaszedő trees and bushes, grown branch by branch in Blender and exported to one GLB.

  blender -b --factory-startup --python tools/blender/nature.py -- assets/nature/nature.glb

Every object comes in two parts, <name>_wood and <name>_leaves:
  wood    tubes with bark UVs (1 texture tile = BARK_TILE metres), root flares on the trunks
  leaves  folded cards that show one cell of assets/textures/leaves_col.png (4 x 4 twigs)
Vertex colour (both parts): r = how far out of the crown (shade), g and b = random per card / per
branch (tint and wind phase), a = how much it sways in the wind.

Names match VegLib in the game: tree0 oak, tree1 hornbeam, tree2 beech, tree3 young beech,
tree4 poplar, tree5 pollarded willow, snag (dead oak), bush0 hazel, bush1 hawthorn, bush2 elder.
"""
import math
import random
import sys

import bpy
from mathutils import Matrix, Quaternion, Vector

OUT = sys.argv[sys.argv.index("--") + 1] if "--" in sys.argv else "nature.glb"
ONLY = sys.argv[sys.argv.index("--") + 2:] if "--" in sys.argv else []

BARK_TILE = 1.0     # metres of trunk per bark texture tile
UP = Vector((0, 0, 1))

# leaf atlas cells (see CELLS in tools/textures/make_textures.py)
CELL = {"oak": (0, 1), "beech": (2, 3), "hornbeam": (4, 5), "willow": (6,), "poplar": (7, 15),
        "hazel": (8, 9), "hawthorn": (10, 11), "elder": (12, 13), "young": (14, 2)}


class Geo:
    def __init__(self):
        self.v = []      # positions
        self.c = []      # vertex colours
        self.f = []      # faces: tuples of vertex indices
        self.uv = []     # per face: list of (u, v), Blender orientation (v up)
        self.n = []      # per face: list of custom normals, or None for smooth

    def vert(self, p, col):
        self.v.append(Vector(p))
        self.c.append(tuple(col))
        return len(self.v) - 1

    def face(self, idx, uvs, normals=None):
        self.f.append(tuple(idx))
        self.uv.append(list(uvs))
        self.n.append(normals)


def frames(pts):
    """Parallel-transport frames along a polyline: [(tangent, normal, binormal)]."""
    n = len(pts)
    tans = []
    for i in range(n):
        d = pts[min(i + 1, n - 1)] - pts[max(i - 1, 0)]
        tans.append(d.normalized() if d.length > 1e-6 else UP.copy())
    t0 = tans[0]
    ref = Vector((1, 0, 0)) if abs(t0.dot(Vector((1, 0, 0)))) < 0.9 else Vector((0, 1, 0))
    nn = t0.cross(ref).normalized()
    out = []
    for t in tans:
        nn = (nn - t * nn.dot(t))
        nn = nn.normalized() if nn.length > 1e-6 else t.orthogonal().normalized()
        out.append((t, nn, t.cross(nn)))
    return out


def tube(g, pts, radii, sides, colfn, flare=None, v0=0.0):
    """A bark-covered tube. colfn(k) gives the colour at fraction k along it. Returns the end v."""
    fr = frames(pts)
    rings = []
    vcoord = [v0]
    for i in range(1, len(pts)):
        vcoord.append(vcoord[-1] + (pts[i] - pts[i - 1]).length / BARK_TILE)
    around = max(1, round(2 * math.pi * radii[0] / BARK_TILE))
    for i, p in enumerate(pts):
        t, nn, bb = fr[i]
        k = i / max(len(pts) - 1, 1)
        ring = []
        for j in range(sides):
            a = 2 * math.pi * j / sides
            d = nn * math.cos(a) + bb * math.sin(a)
            r = radii[i] * (flare(p, a, d) if flare else 1.0)
            ring.append(g.vert(p + d * r, colfn(k)))
        rings.append(ring)
    for i in range(len(pts) - 1):
        for j in range(sides):
            j2 = (j + 1) % sides
            u0 = around * j / sides
            u1 = around * (j + 1) / sides
            g.face((rings[i][j], rings[i][j2], rings[i + 1][j2], rings[i + 1][j]),
                   [(u0, vcoord[i]), (u1, vcoord[i]), (u1, vcoord[i + 1]), (u0, vcoord[i + 1])])
    # close the tip with a small cone
    tip = g.vert(pts[-1] + fr[-1][0] * radii[-1] * 1.5, colfn(1.0))
    for j in range(sides):
        j2 = (j + 1) % sides
        g.face((rings[-1][j], rings[-1][j2], tip), [(around * j / sides, vcoord[-1]), (around * (j + 1) / sides, vcoord[-1]),
                                                     (around * (j + 0.5) / sides, vcoord[-1] + 0.02)])
    return vcoord[-1]


def card(g, base, up, normal, size, width, cell, col, fold=0.18, droop=0.12, centre=None, R=None, flat=False):
    """A leaf card anchored at its twig base: 3 x 3 vertices, folded along the twig and drooping
    (flat: just the four corners, for the far version of the tree)."""
    side = up.cross(normal).normalized()
    normal = side.cross(up).normalized()
    cx, cy = cell % 4, cell // 4
    idx = []
    pos = []
    steps = (0.0, 1.0) if flat else (0.0, 0.5, 1.0)
    ns = len(steps)
    for row in range(ns):
        vv = steps[row]
        for colm in range(ns):
            uu = steps[colm]
            off = side * (uu - 0.5) * size * width + up * vv * size
            off += normal * (abs(uu - 0.5) * 2 * fold * size * 0.5) - UP * (vv * vv * droop * size)
            p = base + off
            pos.append(p)
            idx.append(g.vert(p, col))
    # atlas uv: the twig base sits at the bottom middle of its cell (image rows go down)
    def uv(ci):
        uu = steps[ci % ns]
        vv = steps[ci // ns]
        img_u = (cx + 0.5 + (uu - 0.5) * 0.98) / 4.0
        img_v = (cy + 0.985 - vv * 0.97) / 4.0
        return (img_u, 1.0 - img_v)
    # normals: bent towards the outside of the crown so it shades as one soft mass
    def nrm(p):
        if centre is None:
            return normal
        o = (p - centre)
        o = o.normalized() if o.length > 1e-4 else normal
        n = (normal * 0.45 + o * 0.55 + UP * 0.15)
        return n.normalized()
    for row in range(ns - 1):
        for colm in range(ns - 1):
            a = row * ns + colm
            quad = [a, a + 1, a + ns + 1, a + ns]
            g.face([idx[q] for q in quad], [uv(q) for q in quad], [nrm(pos[q]) for q in quad])


# --- growing ---------------------------------------------------------------------------------------


class Tree:
    """Recursive branching. Each level: how many children per metre, where they start along the
    parent, at what angle, how long relative to the parent, how much they bend up or droop."""

    def __init__(self, seed, **kw):
        self.R = random.Random(seed)
        self.p = kw
        self.wood = Geo()
        self.leaves = Geo()
        self.wood_lod = Geo()
        self.leaves_lod = Geo()
        self.spots = []   # (position, branch direction, level)
        self.cards = 0

    def curve(self, start, d, length, segs, trop, wobble):
        R = self.R
        pts = [start.copy()]
        d = d.normalized()
        for i in range(segs):
            d = (d + UP * trop + Vector((R.uniform(-1, 1), R.uniform(-1, 1), R.uniform(-1, 1))) * wobble).normalized()
            pts.append(pts[-1] + d * (length / segs))
        return pts

    def branch(self, level, start, d, length, radius, phase):
        p = self.p
        R = self.R
        segs = max(3, int(length / p["seg"][level]))
        pts = self.curve(start, d, length, segs, p["trop"][level], p["wobble"][level])
        radii = [radius * (1.0 - 0.82 * (i / segs) ** p.get("taper", 0.9)) for i in range(segs + 1)]
        sides = p["sides"][level]
        sway = p.get("sway0", 0.0) if level == 0 else min(1.0, 0.1 + 0.15 * level)
        colfn = lambda k: (1.0, phase, R.random(), sway * (0.3 + 0.7 * k) if level > 0 else 0.0)
        flare = p.get("flare") if level == 0 else None
        if level < len(p["count"]) - 1 or radius > 0.012:
            tube(self.wood, pts, radii, sides, colfn, flare)
        # far version: only trunk and main limbs, half the sides and rings
        if level <= p.get("lod_level", 1):
            k = list(range(0, len(pts), 2))
            if k[-1] != len(pts) - 1:
                k.append(len(pts) - 1)
            tube(self.wood_lod, [pts[i] for i in k], [radii[i] for i in k], max(4, sides // 2), colfn, flare)
        if level + 1 < len(p["count"]):
            n = int(length * p["count"][level] + R.random())
            for c in range(n):
                t = p["t0"][level] + (1 - p["t0"][level]) * (c + R.uniform(0.2, 0.8)) / max(n, 1)
                f = t * segs
                i = min(int(f), segs - 1)
                q = pts[i].lerp(pts[i + 1], f - i)
                dpar = (pts[i + 1] - pts[i]).normalized()
                az = c * 2.39996 + R.uniform(-0.4, 0.4)
                ang = p["angle"][level] * R.uniform(0.8, 1.2)
                if level == 0 and p.get("steeper_top"):
                    ang *= 1.0 - 0.45 * t
                perp = dpar.orthogonal().normalized()
                perp = Quaternion(dpar, az) @ perp
                cd = (dpar * math.cos(ang) + perp * math.sin(ang)).normalized()
                cl = length * p["clen"][level] * p["profile"](t) if level == 0 else length * p["clen"][level] * (1.05 - 0.55 * t)
                cl *= R.uniform(0.8, 1.15)
                cr = radii[i] * p["crad"][level] * R.uniform(0.85, 1.1)
                if cl < 0.15 or cr < 0.004:
                    continue
                self.branch(level + 1, q - cd * radii[i] * 0.5, cd, cl, cr, R.random())
        # leaves along the outer part of the finest branches, and the far end of the ones above them
        outer = level == p["leaf_level"] - 1 and level > 0
        if level >= p["leaf_level"] or outer:
            every = p["leaf_every"] * (1.6 if outer else 1.0)
            ts = 0.6 if outer else 0.25
            m = int(length * (1 - ts) / every) + 1
            for c in range(m):
                t = ts + (1 - ts) * (c + R.random() * 0.5) / m
                f = t * segs
                i = min(int(f), segs - 1)
                q = pts[i].lerp(pts[i + 1], f - i)
                self.spots.append((q, (pts[i + 1] - pts[i]).normalized(), level))
            self.spots.append((pts[-1], (pts[-1] - pts[-2]).normalized(), level))

    def foliage(self, cells, size, width=0.95, fold=0.2, droop=0.14, centre=None, crown=1.0, keep=1.0, extra=0):
        R = self.R
        if centre is None:
            cs = [s[0] for s in self.spots]
            centre = sum(cs, Vector()) / max(len(cs), 1)
        for (q, d, level) in self.spots:
            for k in range(1 + extra):
                if R.random() > keep:
                    continue
                out = q - centre
                out_h = Vector((out.x, out.y, 0))
                # the card grows out of the twig, tilted up and out of the crown
                upd = (d * 0.55 + out_h.normalized() * 0.35 + UP * R.uniform(0.0, 0.5)).normalized() if out_h.length > 1e-3 else d
                upd = (upd + Vector((R.uniform(-1, 1), R.uniform(-1, 1), R.uniform(-0.5, 0.5))) * 0.35).normalized()
                nrm = (UP * R.uniform(0.2, 1.0) + out.normalized() * 0.6 + Vector((R.uniform(-1, 1), R.uniform(-1, 1), 0)) * 0.4)
                nrm = (nrm - upd * nrm.dot(upd)).normalized()
                shade = max(0.0, min(1.0, out.length / max(crown, 0.1)))
                sway = min(1.0, 0.35 + 0.65 * Vector((q.x, q.y)).length / max(crown, 0.5))
                col = (0.35 + 0.65 * shade, R.random(), R.random(), sway)
                s = size * R.uniform(0.8, 1.2)
                cell = R.choice(cells)
                card(self.leaves, q - upd * s * 0.06, upd, nrm, s, width, cell, col, fold, droop, centre, R)
                # far version: every third card, bigger and flat
                if self.cards % 3 == 0:
                    card(self.leaves_lod, q - upd * s * 0.06, upd, nrm, s * 1.65, width, cell, col, fold, droop, centre, R, True)
                self.cards += 1


def root_flare(r0, lobes, strength, seed):
    R = random.Random(seed)
    phase = R.uniform(0, 6.28)
    amp = [R.uniform(0.6, 1.0) for _ in range(lobes)]

    def f(p, a, d):
        z = max(p.z, 0.0)
        k = math.exp(-z / 0.45) * strength + math.exp(-z / 2.2) * 0.12
        x = (a + phase) * lobes / (2 * math.pi)
        i = int(math.floor(x)) % lobes
        lobe = max(0.0, math.cos((x - math.floor(x) - 0.5) * math.pi)) ** 3 * amp[i]
        return 1.0 + k * (0.25 + 1.2 * lobe) - (0.04 if p.z < 0 else 0)
    return f


def grow_tree(kind):
    """kind 0 oak, 1 hornbeam, 2 beech, 3 young beech. Returns Tree."""
    spec = {
        0: dict(h=7.2, r=0.45, seed=11, lean=0.35, sides=[18, 8, 5, 3], seg=[0.5, 0.5, 0.45, 0.4],
                trop=[0.0, 0.05, 0.08, 0.1], wobble=[0.05, 0.16, 0.2, 0.2], count=[1.2, 1.5, 2.0, 0],
                t0=[0.38, 0.25, 0.25], angle=[1.0, 0.85, 0.8], clen=[0.62, 0.6, 0.42], crad=[0.55, 0.5, 0.45],
                profile=lambda t: 0.75 + 0.55 * math.sin(math.pi * min(1.0, 0.2 + t)), leaf_level=3, leaf_every=0.55,
                cells="oak", card=1.3, flare=(5, 0.5), extra=0),
        1: dict(h=9.0, r=0.3, seed=21, lean=0.25, sides=[14, 7, 4, 3], seg=[0.6, 0.5, 0.45, 0.4],
                trop=[0.0, 0.1, 0.1, 0.1], wobble=[0.03, 0.1, 0.15, 0.2], count=[1.5, 1.4, 1.8, 0],
                t0=[0.3, 0.25, 0.25], angle=[0.8, 0.8, 0.75], clen=[0.45, 0.55, 0.42], crad=[0.5, 0.5, 0.45],
                profile=lambda t: 0.55 + 0.75 * math.sin(math.pi * min(1.0, 0.15 + t * 0.95)), leaf_level=3,
                leaf_every=0.5, cells="hornbeam", card=1.2, flare=(6, 0.3), steeper_top=True, extra=0),
        2: dict(h=13.0, r=0.34, seed=31, lean=0.2, sides=[16, 7, 4, 3], seg=[0.7, 0.6, 0.5, 0.4],
                trop=[0.0, 0.12, 0.08, 0.06], wobble=[0.02, 0.08, 0.14, 0.18], count=[1.35, 1.3, 1.8, 0],
                t0=[0.4, 0.25, 0.25], angle=[0.9, 0.85, 0.8], clen=[0.42, 0.6, 0.45], crad=[0.5, 0.5, 0.45],
                profile=lambda t: 0.45 + 0.8 * math.sin(math.pi * min(1.0, 0.18 + t * 0.9)), leaf_level=3,
                leaf_every=0.55, cells="beech", card=1.4, flare=(5, 0.35), steeper_top=True, extra=0),
        3: dict(h=5.4, r=0.14, seed=41, lean=0.25, sides=[9, 5, 3], seg=[0.5, 0.45, 0.4],
                trop=[0.0, 0.1, 0.1], wobble=[0.03, 0.12, 0.18], count=[2.0, 1.6, 0],
                t0=[0.3, 0.25], angle=[0.95, 0.8], clen=[0.38, 0.5], crad=[0.55, 0.5],
                profile=lambda t: 0.5 + 0.7 * math.sin(math.pi * min(1.0, 0.1 + t)), leaf_level=2,
                leaf_every=0.4, cells="young", card=0.75, flare=(4, 0.25), steeper_top=True, extra=0),
    }[kind]
    s = spec
    T = Tree(s["seed"], seg=s["seg"], trop=s["trop"], wobble=s["wobble"], count=s["count"], t0=s["t0"],
             angle=s["angle"], clen=s["clen"], crad=s["crad"], profile=s["profile"], sides=s["sides"],
             leaf_level=s["leaf_level"], leaf_every=s["leaf_every"], steeper_top=s.get("steeper_top", False),
             flare=root_flare(s["r"], s["flare"][0], s["flare"][1], s["seed"]))
    R = T.R
    lean = Vector((R.uniform(-1, 1), R.uniform(-1, 1), 0)).normalized() * s["lean"] * 0.1
    T.branch(0, Vector((0, 0, -0.35)), (UP + lean).normalized(), s["h"], s["r"], 0.5)
    crown = s["h"] * 0.4
    centre = Vector((0, 0, s["h"] * 0.72))
    T.foliage(CELL[s["cells"]], s["card"], centre=centre, crown=crown, extra=s["extra"])
    return T


def grow_poplar():
    """Lombardy poplar: a tall straight trunk with steep short branches making a narrow column."""
    T = Tree(51, seg=[0.9, 0.6, 0.4], trop=[0.0, 0.25, 0.2], wobble=[0.015, 0.08, 0.15], count=[2.2, 1.0, 0],
             t0=[0.08, 0.3], angle=[0.42, 0.5], clen=[0.13, 0.45], crad=[0.38, 0.5],
             profile=lambda t: 0.6 + 0.6 * math.sin(math.pi * min(1.0, t * 1.1)), sides=[14, 4, 3], leaf_level=1,
             leaf_every=0.5, flare=root_flare(0.26, 6, 0.3, 51))
    T.branch(0, Vector((0, 0, -0.35)), UP, 19.5, 0.26, 0.5)
    T.foliage(CELL["poplar"], 0.95, centre=Vector((0, 0, 11)), crown=1.8, width=0.9, extra=0)
    return T


def grow_willow():
    """Pollarded willow: a stout trunk, split open on one side, under a head of fists that have grown
    where the rods are cut back every few years; a fan of straight rods with narrow leaves on it."""
    T = Tree(61, seg=[0.4, 0.35, 0.3], trop=[0.0, 0.22, 0.2], wobble=[0.05, 0.05, 0.1], count=[0, 0, 0],
             t0=[0.5, 0.3], angle=[0.5, 0.5], clen=[0.5, 0.5], crad=[0.5, 0.5], profile=lambda t: 1.0,
             sides=[16, 4, 3], leaf_level=1, leaf_every=0.30, flare=None)
    R = T.R
    tau = 2 * math.pi
    fists = []
    for i in range(11):                              # angle, height, how far it stands out, how wide it is
        a = i * tau / 11 + R.uniform(-0.2, 0.2)
        fists.append((a, 1.98 + 0.26 * (i % 2) + R.uniform(-0.06, 0.06), R.uniform(0.17, 0.29), R.uniform(0.11, 0.155)))
    for i in range(5):
        fists.append((i * tau / 5 + R.uniform(-0.3, 0.3), 2.40 + R.uniform(-0.03, 0.05), R.uniform(0.08, 0.15), R.uniform(0.12, 0.15)))
    foot = root_flare(0.40, 6, 0.42, 61)
    split = 2.1                                      # where the trunk has opened
    ph = [R.uniform(0, tau) for _ in range(6)]

    def wrap(d):
        return (d + math.pi) % tau - math.pi

    def surface(a, z):
        """Radius and shade of the trunk at an angle and a height."""
        r = 0.385 * foot(Vector((0, 0, z)), a, None)
        r *= 1.0 - 0.10 * math.exp(-((z - 1.15) / 0.5) ** 2)
        k = max(0.0, min(1.0, (z - 1.50) / 0.55))
        r *= 1.0 + 0.30 * k * k * (3 - 2 * k)
        r *= 1.0 + 0.035 * math.sin(5 * a + ph[0] + z * 0.9) + 0.022 * math.sin(9 * a + ph[1] - z * 1.6) + 0.018 * math.sin(3 * a + ph[2] + z * 3.1)
        k = max(0.0, min(1.0, (z - 2.10) / 0.36))    # the head rounds off towards the top
        r *= 1.0 - 0.36 * k * k * (3 - 2 * k)
        shade = 1.0
        bump = 0.0
        for (fa, fz, fh, fw) in fists:
            dx = wrap(a - fa) * 0.46
            dz = z - fz
            bump = max(bump, fh * math.exp(-(dx * dx + dz * dz * 0.8) / (fw * fw)) * (1 + 0.10 * math.sin(dx * 40 + ph[3]) * math.sin(dz * 34 + ph[4])))
        r += bump
        if z > 1.75:
            shade = 0.50 + 0.50 * min(1.0, bump / 0.12)
        # the split: lips standing out, dark inside
        d = wrap(a - split - 0.10 * math.sin(z * 2.3))
        w = max(0.0, 1.0 - abs(z - 0.95) / 0.75) ** 0.5 if abs(z - 0.95) < 0.75 else 0.0
        inside = math.exp(-(d / 0.20) ** 2) * w
        lip = math.exp(-((abs(d) - 0.36) / 0.14) ** 2) * w
        r = r * (1.0 - 0.62 * inside) + 0.035 * lip
        shade *= 1.0 - 0.93 * min(1.0, inside * 1.25)
        return r, max(0.05, shade)

    def trunk(g, zs, sides, cap):
        lean = lambda z: Vector((0.045 * z + 0.03 * math.sin(z * 1.7), 0.02 * z - 0.03 * math.sin(z * 1.3 + 1.0), 0))
        rings = []
        for z in zs:
            row = []
            for j in range(sides):
                a = tau * j / sides
                r, sh = surface(a, z)
                row.append(g.vert(lean(z) + Vector((math.cos(a) * r, math.sin(a) * r, z)), (sh, 0.5, 0.5, 0.0)))
            rings.append((row, z))
        z1 = zs[-1]                                  # over the top: hollowed between the fists
        for i, (q, dz) in enumerate(cap):
            row = []
            for j in range(sides):
                a = tau * j / sides
                r, sh = surface(a, z1)
                rr = r * q
                h = dz + 0.05 * math.sin(3 * a + ph[5]) * q
                row.append(g.vert(lean(z1) + Vector((math.cos(a) * rr, math.sin(a) * rr, z1 + h)), (0.55 * sh + 0.10, 0.5, 0.5, 0.0)))
            rings.append((row, z1 + (1 - q) * 0.4))
        around = 3
        for i in range(len(rings) - 1):
            (r0, v0), (r1, v1) = rings[i], rings[i + 1]
            for j in range(sides):
                j2 = (j + 1) % sides
                g.face((r0[j], r0[j2], r1[j2], r1[j]), [(around * j / sides, v0), (around * (j + 1) / sides, v0), (around * (j + 1) / sides, v1), (around * j / sides, v1)])
        mid = g.vert(lean(z1) + Vector((0, 0, z1 + cap[-1][1] - 0.01)), (0.3, 0.5, 0.5, 0.0))
        row, v0 = rings[-1]
        for j in range(sides):
            g.face((row[j], row[(j + 1) % sides], mid), [(around * j / sides, v0), (around * (j + 1) / sides, v0), (around * (j + 0.5) / sides, v0 + 0.1)])
        return lean

    zs = [-0.35, -0.1, 0.0, 0.08, 0.18, 0.30, 0.45, 0.62, 0.80, 0.98, 1.16, 1.34, 1.50, 1.62, 1.72, 1.80, 1.87, 1.94, 2.01, 2.08, 2.15, 2.22, 2.29, 2.36, 2.43]
    lean = trunk(T.wood, zs, 44, [(0.84, 0.075), (0.60, 0.120), (0.32, 0.130)])
    trunk(T.wood_lod, [-0.35, 0.05, 0.35, 0.95, 1.55, 1.85, 2.05, 2.25, 2.43], 14, [(0.6, 0.11)])
    # rods out of every fist, some thick and four years old, some of this spring; stubs of the last cut
    for (fa, fz, fh, fw) in fists:
        out = Vector((math.cos(fa), math.sin(fa), 0))
        r, _ = surface(fa, fz)
        tip = lean(fz) + out * (r - 0.03) + UP * fz
        for k in range(3 + (R.random() < 0.6)):
            side = Vector((-out.y, out.x, 0)) * R.uniform(-0.5, 0.5)
            at = tip + side * fw * 0.9 + UP * R.uniform(0.01, 0.10) - out * R.uniform(0.0, 0.05)
            d = (out * R.uniform(0.18, 0.62) + side * 0.5 + UP).normalized()
            T.p["lod_level"] = 1 if k == 0 else 0    # one rod a fist is enough from afar
            T.branch(1, at, d, R.uniform(1.7, 3.3), R.uniform(0.016, 0.031), R.random())
        for k in range(2):
            side = Vector((-out.y, out.x, 0)) * R.uniform(-1, 1)
            at = tip + side * fw * 0.6 + UP * R.uniform(-0.05, 0.05) - out * 0.03
            d = (out * 0.9 + side * 0.4 + UP * R.uniform(0.1, 0.8)).normalized()
            q = R.uniform(0.014, 0.026)
            tube(T.wood, [at, at + d * R.uniform(0.05, 0.10)], [q, q * 0.92], 7, lambda k: (1.0, 0.5, 0.5, 0.0))
    T.p["lod_level"] = 0
    for i in range(9):                               # a few more out of the crown of the head
        a = R.uniform(0, tau)
        at = lean(2.4) + Vector((math.cos(a) * 0.22, math.sin(a) * 0.22, 2.42))
        T.branch(1, at, Vector((math.cos(a) * R.uniform(0.05, 0.3), math.sin(a) * R.uniform(0.05, 0.3), 1)).normalized(), R.uniform(2.2, 3.5), R.uniform(0.018, 0.030), R.random())
    T.foliage(CELL["willow"], 0.85, centre=Vector((0, 0, 3.9)), crown=1.8, width=0.85, droop=0.25, extra=0)
    return T


def grow_snag():
    """A dead oak: grey bare limbs, snapped ends, no twigs."""
    T = Tree(71, seg=[0.5, 0.45, 0.35], trop=[0.0, 0.03, 0.05], wobble=[0.05, 0.2, 0.25], count=[0.7, 1.0, 0],
             t0=[0.45, 0.3], angle=[1.0, 0.9], clen=[0.75, 0.45], crad=[0.5, 0.45],
             profile=lambda t: 0.9 - 0.5 * t, sides=[16, 8, 5], leaf_level=9, leaf_every=1.0,
             flare=root_flare(0.45, 5, 0.45, 71))
    T.branch(0, Vector((0, 0, -0.35)), Vector((0.05, -0.03, 1)).normalized(), 7.5, 0.45, 0.5)
    return T


def grow_bush(kind):
    """0 hazel (many straight stems), 1 hawthorn (twiggy, white blossom), 2 elder (arching, cream heads)."""
    spec = {
        0: dict(seed=81, stems=8, h=(2.0, 3.0), spread=0.45, r=0.035, cells="hazel", card=0.75, trop=0.06),
        1: dict(seed=82, stems=6, h=(1.5, 2.3), spread=0.6, r=0.04, cells="hawthorn", card=0.7, trop=0.02),
        2: dict(seed=83, stems=6, h=(1.8, 2.6), spread=0.8, r=0.045, cells="elder", card=0.8, trop=-0.04),
    }[kind]
    s = spec
    T = Tree(s["seed"], seg=[0.3, 0.3, 0.25], trop=[s["trop"], 0.08, 0.1], wobble=[0.08, 0.15, 0.2],
             count=[2.2, 1.5, 0], t0=[0.3, 0.2], angle=[0.75, 0.8], clen=[0.4, 0.45], crad=[0.6, 0.6],
             profile=lambda t: 1.0, sides=[5, 3, 3], leaf_level=1, leaf_every=0.3, lod_level=0)
    R = T.R
    for i in range(s["stems"]):
        a = i * 2.39996 + R.uniform(-0.3, 0.3)
        d = Vector((math.cos(a) * s["spread"] * R.uniform(0.5, 1.2), math.sin(a) * s["spread"] * R.uniform(0.5, 1.2), 1)).normalized()
        T.branch(0, Vector((math.cos(a) * 0.08, math.sin(a) * 0.08, -0.1)), d, R.uniform(*s["h"]), s["r"] * R.uniform(0.7, 1.2), R.random())
    cells = CELL[s["cells"]]
    T.foliage(cells, s["card"], centre=Vector((0, 0, 1.2)), crown=1.1, extra=0)
    return T


# --- writing the GLB -------------------------------------------------------------------------------


def to_object(name, g, mat_name):
    me = bpy.data.meshes.new(name)
    me.from_pydata([tuple(v) for v in g.v], [], g.f)
    me.update()
    uvl = me.uv_layers.new(name="UVMap")
    li = 0
    for fi, poly in enumerate(me.polygons):
        for k, l in enumerate(poly.loop_indices):
            uvl.data[l].uv = g.uv[fi][k]
    col = me.color_attributes.new(name="Col", type='FLOAT_COLOR', domain='POINT')
    for i, c in enumerate(g.c):
        col.data[i].color = c
    me.color_attributes.active_color = col
    for p in me.polygons:
        p.use_smooth = True
    if any(n is not None for n in g.n):
        # leaves carry their own (crown-rounded) normals; wood keeps Blender's smooth normals
        if hasattr(me, "use_auto_smooth"):
            me.use_auto_smooth = True
        loops = [None] * len(me.loops)
        for fi, poly in enumerate(me.polygons):
            for k, l in enumerate(poly.loop_indices):
                nn = g.n[fi][k] if g.n[fi] is not None else poly.normal
                loops[l] = tuple(nn)
        me.normals_split_custom_set(loops)
    mat = bpy.data.materials.get(mat_name) or bpy.data.materials.new(mat_name)
    me.materials.append(mat)
    ob = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(ob)
    return ob


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    made = {}
    jobs = {
        "tree0": lambda: grow_tree(0), "tree1": lambda: grow_tree(1), "tree2": lambda: grow_tree(2),
        "tree3": lambda: grow_tree(3), "tree4": grow_poplar, "tree5": grow_willow, "snag": grow_snag,
        "bush0": lambda: grow_bush(0), "bush1": lambda: grow_bush(1), "bush2": lambda: grow_bush(2),
    }
    x = 0.0
    for name, fn in jobs.items():
        if ONLY and name not in ONLY:
            continue
        T = fn()
        tris = lambda g: sum(len(f) - 2 for f in g.f)
        to_object(name + "_wood", T.wood, "bark")
        to_object(name + "_wood_lod", T.wood_lod, "bark")
        line = "%s: wood %d / %d tris" % (name, tris(T.wood), tris(T.wood_lod))
        if T.leaves.f:
            to_object(name + "_leaves", T.leaves, "leaves")
            to_object(name + "_leaves_lod", T.leaves_lod, "leaves")
            line += ", leaves %d / %d tris (%d cards)" % (tris(T.leaves), tris(T.leaves_lod), T.cards)
        print(line)
        made[name] = T
    bpy.ops.export_scene.gltf(filepath=OUT, export_format='GLB', export_colors=True, export_normals=True,
                              export_texcoords=True, export_materials='PLACEHOLDER', export_animations=False,
                              export_yup=True)
    print("wrote", OUT)


main()
