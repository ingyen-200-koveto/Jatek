# Builds the playable "csigász" characters in Blender and exports one GLB with every
# customisation part as its own skinned mesh, plus the animations.
#
#   blender -b --factory-startup --python tools/blender/characters.py -- assets/characters/csigasz.glb
#
# Units are metres, Blender is Z-up and the character faces -Y.
# Vertex colour alpha = 1 marks a surface the game tints (skin, hair, clothes),
# alpha = 0 keeps the painted colour (eye whites, soles, buttons).
# UV.x goes around the body, UV.y up: the game draws cloth patterns with it.

import bpy
import math
import random
import sys
from mathutils import Vector, Matrix, Euler

OUT = "assets/characters/csigasz.glb"
if "--" in sys.argv:
    args = sys.argv[sys.argv.index("--") + 1:]
    if args:
        OUT = args[0]

random.seed(7)
TAU = math.pi * 2.0

# --- body shape ---------------------------------------------------------------------------
Z0, Z1 = 0.30, 1.34       # bottom and top of the pill
FLAT = 0.92               # front-to-back squash of the cross-section
P = 2.4                   # super-ellipse exponent: higher = flatter ends


def body_r(z):
    t = (z - Z0) / (Z1 - Z0)
    if t <= 0.0 or t >= 1.0:
        return 0.0
    s = abs(2.0 * t - 1.0)
    base = (1.0 - s ** P) ** (1.0 / P)
    R = 0.264 + (0.22 - 0.264) * t + 0.014 * math.exp(-((t - 0.22) / 0.16) ** 2)
    return R * base


def surf(z, ang, off=0.0):
    """Point on the body surface (plus an outward offset). ang = 0 faces front (-Y)."""
    r = body_r(z) + off
    return Vector((math.sin(ang) * r, -math.cos(ang) * r * FLAT, z))


def front_y(z, x=0.0, off=0.0):
    r = body_r(z) + off
    k = max(0.0, 1.0 - (x / r) ** 2) if r > 0 else 0.0
    return -r * FLAT * math.sqrt(k)


# eyes: centres 2.2 cm inside the face. The eyelid is a shell just outside the eyeball and
# the "lid" bone turns it about the line through both eye centres, so it never cuts the eye.
EYE_X, EYE_Z = 0.088, 1.05
EYE_Y = front_y(EYE_Z, EYE_X) + 0.022
EYE_R = 0.058          # eyeball
LID_R = 0.0635         # eyelid shell: clears the pupil and the highlight on the eyeball
LID_CAP = 0.3          # the shell reaches this far (radians) below the equator, so it wraps the
                       # corners of a shut eye; the game turns the bone back by the same amount

# mouth: the lips frame an opening onto a dark mouth with teeth and a tongue. The "jaw" bone
# turns about a hinge well behind the mouth, so the lower lip drops when the player talks.
MOUTH_Z = 0.895
JAW_Y = front_y(MOUTH_Z) + 0.15
JAW_Z = MOUTH_Z + 0.03


# --- skeleton -----------------------------------------------------------------------------
BONES = {
    # name: (head, tail, parent)
    "hips": ((0, 0, 0.36), (0, 0, 0.52), None),
    "spine": ((0, 0, 0.52), (0, 0, 0.80), "hips"),
    "head": ((0, 0, 0.80), (0, 0, 1.30), "spine"),
    "lid": ((0, EYE_Y, EYE_Z), (0, EYE_Y, EYE_Z + 0.07), "head"),
    "jaw": ((0, JAW_Y, JAW_Z), (0, JAW_Y, JAW_Z + 0.07), "head"),
    "eye.L": ((EYE_X, EYE_Y, EYE_Z), (EYE_X, EYE_Y, EYE_Z + 0.05), "head"),
    "eye.R": ((-EYE_X, EYE_Y, EYE_Z), (-EYE_X, EYE_Y, EYE_Z + 0.05), "head"),
    "upper_arm.L": ((0.225, 0, 0.74), (0.30, 0.0, 0.55), "spine"),
    "forearm.L": ((0.30, 0.0, 0.55), (0.325, -0.02, 0.40), "upper_arm.L"),
    "hand.L": ((0.325, -0.02, 0.40), (0.33, -0.03, 0.32), "forearm.L"),
    "upper_arm.R": ((-0.225, 0, 0.74), (-0.30, 0.0, 0.55), "spine"),
    "forearm.R": ((-0.30, 0.0, 0.55), (-0.325, -0.02, 0.40), "upper_arm.R"),
    "hand.R": ((-0.325, -0.02, 0.40), (-0.33, -0.03, 0.32), "forearm.R"),
    "thigh.L": ((0.11, 0, 0.36), (0.115, 0, 0.20), "hips"),
    "shin.L": ((0.115, 0, 0.20), (0.115, 0, 0.065), "thigh.L"),
    "foot.L": ((0.115, 0, 0.065), (0.115, -0.11, 0.03), "shin.L"),
    "thigh.R": ((-0.11, 0, 0.36), (-0.115, 0, 0.20), "hips"),
    "shin.R": ((-0.115, 0, 0.20), (-0.115, 0, 0.065), "thigh.R"),
    "foot.R": ((-0.115, 0, 0.065), (-0.115, -0.11, 0.03), "shin.R"),
}
CHAINS = {
    "arm.L": ["upper_arm.L", "forearm.L"],
    "arm.R": ["upper_arm.R", "forearm.R"],
    "leg.L": ["thigh.L", "shin.L", "foot.L"],
    "leg.R": ["thigh.R", "shin.R", "foot.R"],
}


def seg_dist(p, a, b):
    a = Vector(a)
    b = Vector(b)
    ab = b - a
    t = max(0.0, min(1.0, (p - a).dot(ab) / ab.length_squared))
    return (p - (a + ab * t)).length


def weights(rule, p):
    if isinstance(rule, dict):
        return rule
    if callable(rule):
        return weights(rule(p), p)
    if rule in BONES:
        return {rule: 1.0}
    if rule == "body":
        z = p.z
        def ramp(z, c, w):
            return max(0.0, min(1.0, (z - (c - w)) / (2 * w)))
        a = ramp(z, 0.52, 0.08)   # hips -> spine
        b = ramp(z, 0.82, 0.07)   # spine -> head
        w = {"hips": 1.0 - a, "spine": a * (1.0 - b), "head": a * b}
        return {k: v for k, v in w.items() if v > 0.001}
    chain = CHAINS[rule]
    ws = []
    for bn in chain:
        h, t, _ = BONES[bn]
        d = seg_dist(p, h, t)
        ws.append((1.0 / (d + 0.012) ** 4, bn))
    ws.sort(reverse=True)
    ws = ws[:2]
    tot = sum(w for w, _ in ws)
    return {bn: w / tot for w, bn in ws}


# --- mesh building ------------------------------------------------------------------------
class Part:
    """Collects geometry for one exported mesh."""

    def __init__(self, name):
        self.name = name
        self.v = []
        self.f = []
        self.col = []
        self.uv = []
        self.w = []

    def add_grid(self, rows, col, rule, tint=True, closed_u=True, uvs=None, flip=False):
        """rows: list of rows of Vector, all rows the same length. Faces join neighbours."""
        base = len(self.v)
        nr = len(rows)
        nc = len(rows[0])
        for j, row in enumerate(rows):
            for i, p in enumerate(row):
                self.v.append(p)
                c = col(p) if callable(col) else col
                self.col.append((c[0], c[1], c[2], 1.0 if tint else 0.0))
                if uvs:
                    self.uv.append(uvs[j][i])
                else:
                    self.uv.append((i / max(1, nc - 1), p.z))
                self.w.append(weights(rule if not callable(rule) else rule(p), p))
        for j in range(nr - 1):
            for i in range(nc - 1):
                a = base + j * nc + i
                b = a + 1
                c = a + nc + 1
                d = a + nc
                self.f.append((a, d, c, b) if not flip else (a, b, c, d))

    def add_tri_fan(self, center, ring_idx, rule, col, tint=True, flip=False):
        ci = len(self.v)
        self.v.append(center)
        self.col.append((col[0], col[1], col[2], 1.0 if tint else 0.0))
        self.uv.append((0.5, center.z))
        self.w.append(weights(rule, center))
        n = len(ring_idx)
        for i in range(n - 1):
            a, b = ring_idx[i], ring_idx[i + 1]
            self.f.append((ci, b, a) if not flip else (ci, a, b))


def ellipsoid(part, c, r, col, rule, tint=True, seg=16, rings=10, rot=None, uv_scale=1.0):
    c = Vector(c)
    m = rot if rot is not None else Matrix.Identity(3)
    rows = []
    uvs = []
    for j in range(rings + 1):
        phi = math.pi * j / rings
        row = []
        urow = []
        for i in range(seg + 1):
            th = TAU * i / seg
            d = Vector((math.sin(phi) * math.cos(th) * r[0], math.sin(phi) * math.sin(th) * r[1], math.cos(phi) * r[2]))
            row.append(c + m @ d)
            urow.append((i / seg * uv_scale, (1.0 - j / rings) * uv_scale))
        rows.append(row)
        uvs.append(urow)
    part.add_grid(rows, col, rule, tint, uvs=uvs)


def superquad(part, c, r, col, rule, tint=True, e=0.35, seg=16, rings=10, rot=None):
    """Rounded box (super-ellipsoid). e small = boxy."""
    c = Vector(c)
    m = rot if rot is not None else Matrix.Identity(3)

    def sp(v, ex):
        return math.copysign(abs(v) ** ex, v)
    rows = []
    for j in range(rings + 1):
        phi = -math.pi / 2 + math.pi * j / rings
        row = []
        for i in range(seg + 1):
            th = -math.pi + TAU * i / seg
            x = sp(math.cos(phi), e) * sp(math.cos(th), e) * r[0]
            y = sp(math.cos(phi), e) * sp(math.sin(th), e) * r[1]
            z = sp(math.sin(phi), e) * r[2]
            row.append(c + m @ Vector((x, y, z)))
        rows.append(row)
    part.add_grid(rows, col, rule, tint, flip=True)


def tube(part, pts, r0, r1, col, rule, tint=True, seg=12, caps=True):
    pts = [Vector(p) for p in pts]
    n = len(pts)
    rows = []
    prev_side = None
    for k in range(n):
        p = pts[k]
        t = (pts[min(k + 1, n - 1)] - pts[max(k - 1, 0)]).normalized()
        ref = Vector((0, 0, 1)) if abs(t.z) < 0.9 else Vector((1, 0, 0))
        side = t.cross(ref).normalized()
        if prev_side is not None:
            side = (prev_side - t * prev_side.dot(t)).normalized()
        prev_side = side
        up = side.cross(t).normalized()
        rr = r0(k / (n - 1)) if callable(r0) else r0 + (r1 - r0) * (k / (n - 1))
        row = []
        for i in range(seg + 1):
            a = TAU * i / seg
            row.append(p + (side * math.cos(a) + up * math.sin(a)) * rr)
        rows.append(row)
    base = len(part.v)
    part.add_grid(rows, col, rule, tint, flip=True)
    if caps:
        nc = seg + 1
        part.add_tri_fan(pts[0] - (pts[1] - pts[0]).normalized() * 0.0, [base + i for i in range(nc)], rule, col, tint, flip=True)
        last = base + (n - 1) * nc
        part.add_tri_fan(pts[-1], [last + i for i in range(nc)], rule, col, tint, flip=False)


def ribbon(part, pts, w, th, wide, col, rule, tint=True, seg=12):
    """A flat strip along pts: w half-width along `wide`, th half-thickness. Closed at both ends."""
    pts = [Vector(p) for p in pts]
    n = len(pts)
    rows = []
    for k in range(n):
        p = pts[k]
        t = (pts[min(k + 1, n - 1)] - pts[max(k - 1, 0)]).normalized()
        wd = Vector(wide(k / (n - 1)) if callable(wide) else wide)
        side = (wd - t * wd.dot(t)).normalized()
        up = side.cross(t).normalized()
        ww = w(k / (n - 1)) if callable(w) else w
        row = []
        for i in range(seg + 1):
            a = TAU * i / seg
            # squarish cross-section: a knitted strip, not a cable
            cx = math.copysign(abs(math.cos(a)) ** 0.5, math.cos(a))
            sy = math.copysign(abs(math.sin(a)) ** 0.5, math.sin(a))
            row.append(p + side * cx * ww + up * sy * th)
        rows.append(row)
    base = len(part.v)
    part.add_grid(rows, col, rule, tint, flip=True)
    nc = seg + 1
    c0 = col(pts[0]) if callable(col) else col
    c1 = col(pts[-1]) if callable(col) else col
    part.add_tri_fan(pts[0], [base + i for i in range(nc)], rule, c0, tint, flip=True)
    last = base + (n - 1) * nc
    part.add_tri_fan(pts[-1], [last + i for i in range(nc)], rule, c1, tint, flip=False)


def torus(part, c, R, r, col, rule, tint=True, seg=24, sides=10, rot=None, arc=TAU, a0=0.0):
    c = Vector(c)
    m = rot if rot is not None else Matrix.Identity(3)
    rows = []
    for j in range(seg + 1):
        a = a0 + arc * j / seg
        ring_c = Vector((math.cos(a) * R, math.sin(a) * R, 0))
        out = Vector((math.cos(a), math.sin(a), 0))
        row = []
        for i in range(sides + 1):
            b = TAU * i / sides
            row.append(c + m @ (ring_c + out * math.cos(b) * r + Vector((0, 0, math.sin(b) * r))))
        rows.append(row)
    part.add_grid(rows, col, rule, tint)


def shell(part, z_lo, z_hi, off, col, rule, tint=True, seg=40, rings=14, a_lo=None, a_hi=None,
          z_lo_fn=None, z_hi_fn=None, flare=0.0, cap_top=False, cap_bottom=False, ang_range=(0.0, TAU)):
    """A layer that follows the body surface between two heights (per-angle limits allowed)."""
    rows = []
    uvs = []
    for j in range(rings + 1):
        k = j / rings
        row = []
        urow = []
        for i in range(seg + 1):
            ang = ang_range[0] + (ang_range[1] - ang_range[0]) * i / seg
            lo = z_lo_fn(ang) if z_lo_fn else z_lo
            hi = z_hi_fn(ang) if z_hi_fn else z_hi
            z = lo + (hi - lo) * k
            o = off + flare * (1.0 - k) ** 2
            p = surf(z, ang, o)
            row.append(p)
            urow.append((i / seg * 4.0, z * 4.0))
        rows.append(row)
        uvs.append(urow)
    base = len(part.v)
    part.add_grid(rows, col, rule, tint, uvs=uvs)
    nc = seg + 1
    if cap_top:
        top_c = Vector((0, 0, rows[-1][0].z + 0.0))
        zt = sum(p.z for p in rows[-1]) / nc
        part.add_tri_fan(Vector((0, 0, zt)), [base + rings * nc + i for i in range(nc)], rule, col, tint)
    if cap_bottom:
        zb = sum(p.z for p in rows[0]) / nc
        part.add_tri_fan(Vector((0, 0, zb)), [base + i for i in range(nc)], rule, col, tint, flip=True)


def lathe(part, profile, col, rule, tint=True, seg=32, center=(0, 0, 0), flat=1.0, rot=None):
    """profile: list of (radius, z) from bottom to top."""
    c = Vector(center)
    m = rot if rot is not None else Matrix.Identity(3)
    rows = []
    for (r, z) in profile:
        row = []
        for i in range(seg + 1):
            a = TAU * i / seg
            row.append(c + m @ Vector((math.sin(a) * r, -math.cos(a) * r * flat, z)))
        rows.append(row)
    part.add_grid(rows, col, rule, tint)


def arm_line(side, s):
    """The middle of the arm: s = 0 at the shoulder, 1 at the elbow, 2 at the wrist, rounded at the elbow."""
    sx = 1 if side == "L" else -1
    sh, el, wr = Vector(BONES["upper_arm." + side][0]), Vector(BONES["forearm." + side][0]), Vector(BONES["hand." + side][0])
    sh = sh + Vector((-sx * 0.025, 0, 0.006))
    q = sh.lerp(el, s) if s <= 1.0 else el.lerp(wr, s - 1.0)
    d = abs(s - 1.0)
    if d < 0.35:
        # cut the corner a little
        a, b = sh.lerp(el, 0.65), el.lerp(wr, 0.35)
        u = (s - 0.65) / 0.7
        c = a.lerp(el, u).lerp(el.lerp(b, u), u)
        q = q.lerp(c, 1.0 - (d / 0.35) ** 2)
    return q


def limb(p, side, s0, s1, shape, col, tint=True, rows=26, seg=18, rule=None, caps=(True, True)):
    """A sleeve or a bare arm. shape(s, a) = radius at s along the arm (see arm_line), a round it:
    0 = outer side, pi/2 = front (the inside of the elbow), pi = towards the body."""
    sx = 1 if side == "L" else -1
    grid = []
    for j in range(rows + 1):
        s = s0 + (s1 - s0) * j / rows
        c = arm_line(side, s)
        t = (arm_line(side, min(2.0, s + 0.03)) - arm_line(side, max(0.0, s - 0.03))).normalized()
        out = Vector((sx, 0, 0))
        out = (out - t * out.dot(t)).normalized()
        fr = Vector((0, -1, 0))
        fr = (fr - t * fr.dot(t) - out * fr.dot(out)).normalized()
        row = []
        for i in range(seg + 1):
            a = TAU * i / seg
            row.append(c + (out * math.cos(a) + fr * math.sin(a)) * shape(s, a))
        grid.append(row)
    base = len(p.v)
    uvs = [[(i / seg * 1.4, (s0 + (s1 - s0) * j / rows) * 0.18) for i in range(seg + 1)] for j in range(rows + 1)]
    # which way round the rows run depends on the side
    p.add_grid(grid, col, rule or "arm." + side, tint, uvs=uvs, flip=sx > 0)
    nc = seg + 1
    c0 = col(grid[0][0]) if callable(col) else col
    if caps[0]:
        p.add_tri_fan(arm_line(side, s0), [base + i for i in range(nc)], rule or "arm." + side, c0, tint, flip=sx > 0)
    if caps[1]:
        p.add_tri_fan(arm_line(side, s1), [base + rows * nc + i for i in range(nc)], rule or "arm." + side, c0, tint, flip=sx < 0)


def key(s, pts):
    """Smooth interpolation through (s, value) pairs."""
    if s <= pts[0][0]:
        return pts[0][1]
    for (a, va), (b, vb) in zip(pts, pts[1:]):
        if s <= b:
            u = (s - a) / (b - a)
            u = u * u * (3 - 2 * u)
            return va + (vb - va) * u
    return pts[-1][1]


def bare_arm(s, a):
    r = key(s, ((0.0, 0.046), (0.45, 0.044), (0.95, 0.0365), (1.28, 0.0375), (1.62, 0.028), (1.8, 0.0215), (2.0, 0.017)))
    # the elbow's bony point at the back
    r += 0.003 * max(0.0, -math.sin(a)) ** 3 * math.exp(-((s - 1.0) / 0.1) ** 2)
    return r


def creases(s, a, k=1.0, seed=0.0):
    """Cloth gathered on the inside of the elbow and pulled smooth over its point."""
    front = max(0.0, math.sin(a + 0.2 * math.sin(seed)))
    w = math.exp(-((s - 1.0) / 0.2) ** 2)
    pinch = -0.006 * front * math.exp(-((s - 1.0) / 0.045) ** 2)
    folds = 0.0042 * front ** 0.7 * w * math.cos((s - 1.0) * 40.0)
    # long slack folds winding round the sleeve
    slack = 0.0022 * math.sin(s * 9.0 + 2.0 * a + seed) + 0.0014 * math.sin(s * 17.0 - 3.0 * a + seed * 2.0)
    return k * (pinch + folds + slack * min(1.0, s / 0.4))


# --- colours (linear, the game multiplies tinted ones by the chosen colour) -------------
WHITE = (1, 1, 1)
EYE_WHITE = (0.92, 0.9, 0.86)
PUPIL = (0.015, 0.012, 0.012)
MOUTH = (0.2, 0.05, 0.05)
TEETH = (0.92, 0.9, 0.84)
IRIS = (0.2, 0.13, 0.08)
LIP = (0.9, 0.74, 0.72)        # times the skin colour: a touch rosier than the face
LIP_IN = (0.56, 0.32, 0.32)    # the wet inner edge
MOUTH_EDGE = (0.21, 0.06, 0.06)
MOUTH_DEEP = (0.035, 0.009, 0.011)
TONGUE = (0.62, 0.27, 0.29)
TOOTH = (0.87, 0.84, 0.77)
DARK = (0.03, 0.03, 0.035)
METAL = (0.55, 0.56, 0.58)
SOLE = (0.04, 0.035, 0.03)
SOCK = (0.88, 0.88, 0.85)

parts = []


def new(name):
    p = Part(name)
    parts.append(p)
    return p


# --- base body ----------------------------------------------------------------------------
def build_body():
    p = new("body")
    rows = []
    n = 44
    for j in range(1, n):
        t = j / n
        z = Z0 + (Z1 - Z0) * (0.5 - 0.5 * math.cos(math.pi * t))
        row = [surf(z, TAU * i / 48) for i in range(49)]
        rows.append(row)
    base = len(p.v)
    p.add_grid(rows, WHITE, "body")
    nc = 49
    p.add_tri_fan(Vector((0, 0, Z0)), [base + i for i in range(nc)], "body", WHITE, flip=True)
    p.add_tri_fan(Vector((0, 0, Z1)), [base + (n - 2) * nc + i for i in range(nc)], "body", WHITE)
    # ears
    for sx in (1, -1):
        z = 1.0
        r = body_r(z)
        ellipsoid(p, (sx * (r - 0.005), 0.015, z), (0.03, 0.045, 0.055), WHITE, "head", seg=12, rings=8)
    # arms, down to the wrist: the game puts gloved hands on them (hand.py --light)
    for side, sx in (("L", 1), ("R", -1)):
        limb(p, side, 0.0, 2.0, bare_arm, WHITE, rows=22)
        # legs
        hip, knee, ank = Vector(BONES["thigh." + side][0]), Vector(BONES["shin." + side][0]), Vector(BONES["foot." + side][0])
        tube(p, [hip + Vector((0, 0, 0.04)), hip, hip.lerp(knee, 0.5), knee, knee.lerp(ank, 0.5), ank], 0.056, 0.046, WHITE, "leg." + side, seg=12)
    # eyelids (skin), rotated by the "lid" bone in game
    lid = new("eyelids")
    for sx in (1, -1):
        ec = eye_centre(sx)
        rows = []
        for j in range(10):
            el = -LID_CAP + (math.pi / 2 + LID_CAP) * j / 9      # from below the equator to the top
            row = []
            for i in range(25):
                az = TAU * i / 24
                d = Vector((math.cos(el) * math.sin(az), -math.cos(el) * math.cos(az), math.sin(el)))
                row.append(ec + d * LID_R)
            rows.append(row)
        lid.add_grid(rows, WHITE, "lid", flip=True)
        # a thin rim on the lower edge reads as a lash line
        torus(lid, ec + Vector((0, 0, -LID_R * math.sin(LID_CAP))), LID_R * math.cos(LID_CAP), 0.0045,
              (0.08, 0.05, 0.05), "lid", tint=False, seg=24, sides=6,
              rot=Matrix.Identity(3), arc=math.pi * 1.0, a0=math.pi)
    # eyes (fixed colours)
    eyes = new("eyes")
    for sx in (1, -1):
        ec = eye_centre(sx)
        ellipsoid(eyes, ec, (EYE_R, EYE_R, EYE_R), EYE_WHITE, "head", tint=False, seg=24, rings=16)
        # pupil and highlight are thin lenses on the eyeball (they stay under the eyelid shell)
        d = Vector((-sx * 0.1, -1.0, 0.0)).normalized()
        pc = ec + d * 0.0535
        rot = Matrix.Rotation(math.atan2(d.x, -d.y), 3, 'Z')
        eb = "eye.L" if sx > 0 else "eye.R"
        ellipsoid(eyes, pc, (0.021, 0.0065, 0.025), PUPIL, eb, tint=False, seg=14, rings=8, rot=rot)
        # a brown iris lens just under the pupil: shows as a thin ring around it
        ellipsoid(eyes, ec + d * 0.0515, (0.027, 0.0065, 0.030), IRIS, eb, tint=False, seg=18, rings=8, rot=rot)
        h = (d * 0.052 + Vector((0.007, -0.004, 0.012))).normalized()
        hrot = Matrix.Rotation(math.atan2(h.x, -h.y), 3, 'Z') @ Matrix.Rotation(-math.asin(h.z), 3, 'X')
        ellipsoid(eyes, ec + h * 0.0603, (0.0062, 0.0016, 0.0062), WHITE, "head", tint=False, seg=8, rings=6, rot=hrot)
    # headlamp: strap, housing and a separate lens the game lights up
    lamp = new("headlamp")
    zb = 1.205
    rows = []
    for j in range(3):
        z = zb - 0.012 + 0.012 * j
        rows.append([surf(z, TAU * i / 40, 0.03) for i in range(41)])
    lamp.add_grid(rows, (0.05, 0.05, 0.06), "head", tint=False)
    fy = front_y(zb, 0, 0.03)
    superquad(lamp, (0, fy - 0.018, zb), (0.042, 0.022, 0.028), (0.08, 0.085, 0.09), "head", tint=False, e=0.4)
    lens = new("lamp_lens")
    ellipsoid(lens, (0, fy - 0.04, zb), (0.026, 0.006, 0.019), (1.0, 0.95, 0.8), "head", tint=False, seg=14, rings=6)


def eye_centre(sx):
    return Vector((sx * EYE_X, EYE_Y, EYE_Z))


# --- faces --------------------------------------------------------------------------------
def build_noses():
    z = 0.975
    y = front_y(z)
    p = new("nose_krumpli")
    ellipsoid(p, (0, y - 0.022, z), (0.052, 0.05, 0.047), WHITE, "head", seg=16, rings=10)
    ellipsoid(p, (0.03, y - 0.03, z - 0.02), (0.022, 0.02, 0.02), WHITE, "head", seg=10, rings=6)
    ellipsoid(p, (-0.03, y - 0.03, z - 0.02), (0.022, 0.02, 0.02), WHITE, "head", seg=10, rings=6)
    p = new("nose_gomb")
    ellipsoid(p, (0, y - 0.012, z + 0.005), (0.032, 0.03, 0.03), WHITE, "head", seg=14, rings=8)
    p = new("nose_hosszu")
    ellipsoid(p, (0, y - 0.05, z - 0.005), (0.034, 0.075, 0.036), WHITE, "head", seg=14, rings=10,
              rot=Euler((-0.35, 0, 0)).to_matrix())


def face_pt(x, z, off):
    return Vector((x, front_y(z, x, off), z))


def jaw_w(k):
    k = max(0.0, min(1.0, k))
    w = {}
    if k < 0.999:
        w["head"] = 1.0 - k
    if k > 0.001:
        w["jaw"] = k
    return w


def grid_raw(part, rows, cols, ws, tint=True):
    base = len(part.v)
    nr, nc = len(rows), len(rows[0])
    for j in range(nr):
        for i in range(nc):
            part.v.append(rows[j][i])
            c = cols[j][i]
            part.col.append((c[0], c[1], c[2], 1.0 if tint else 0.0))
            part.uv.append((i / (nc - 1), j / (nr - 1)))
            part.w.append(ws[j][i])
    for j in range(nr - 1):
        for i in range(nc - 1):
            a = base + j * nc + i
            part.f.append((a, a + 1, a + nc + 1, a + nc))


def mix3(a, b, t):
    return tuple(a[i] + (b[i] - a[i]) * t for i in range(3))


def build_mouth(name, w, U, L, ru, rl, rc, du, dl, up_teeth, lo_teeth, tongue_show, corner_k, rnd=False):
    """One mouth style. U(x), L(x): the upper and lower edge of the opening at rest, for |x| <= w.
    Lips (skin-tinted) frame it; inside sit a dark mouth, upper and lower teeth and a tongue.
    The lower lip, lower teeth and the bottom of the mouth ride the jaw bone, less so at the corners."""
    p = new(name)
    zc = MOUTH_Z

    def fall(x):
        return 1.0 - corner_k * min(1.0, (x / w) ** 2)

    def shape(x):
        return 1.0 if rnd else math.sqrt(max(0.0, 1.0 - (x / w) ** 2))

    def rw_u(x):
        return rc + (ru - rc) * shape(x)

    def rw_l(x):
        return rc + (rl - rc) * shape(x)

    # --- lips: one loop around the opening ---
    N = 16
    xs = [-w * math.cos(math.pi * k / N) for k in range(N + 1)]
    edge = []
    for k, x in enumerate(xs):
        side = 0 if k in (0, N) else 1
        edge.append((x, U(x), side))
    for k in range(N - 1, 0, -1):
        edge.append((xs[k], L(xs[k]), -1))
    n = len(edge)
    SEG = 14
    rows, cols, ws = [], [], []
    for k in range(n + 1):
        x, z, side = edge[k % n]
        xp, zp, _ = edge[(k - 1) % n]
        xn, zn, _ = edge[(k + 1) % n]
        tx, tz = xn - xp, zn - zp
        tl = math.hypot(tx, tz)
        nx, nz = -tz / tl, tx / tl                       # outward, away from the opening
        if side > 0:
            rw, rd, wj = rw_u(x), du * (0.45 + 0.55 * shape(x)), 0.0
        elif side < 0:
            rw, rd, wj = rw_l(x), dl * (0.45 + 0.55 * shape(x)), fall(x)
        else:
            rw, rd, wj = rc, 0.45 * min(du, dl), 0.5 * fall(x)
        cx, cz = x + nx * rw, z + nz * rw
        row, crow, wrow = [], [], []
        for b in range(SEG + 1):
            a = TAU * b / SEG
            ox, oz = cx - nx * math.cos(a) * rw, cz - nz * math.cos(a) * rw
            off = 0.0008 + math.sin(a) * rd
            row.append(face_pt(ox, oz, off))
            t_in = max(0.0, math.cos(a)) ** 1.5
            t_out = max(0.0, -math.cos(a)) ** 1.2
            c = mix3(LIP, LIP_IN, t_in)
            c = mix3(c, WHITE, t_out)
            crow.append(c)
            wrow.append(jaw_w(wj))
        rows.append(row)
        cols.append(crow)
        ws.append(wrow)
    grid_raw(p, rows, cols, ws, tint=True)

    # --- the inside of the mouth: a dark pillow tucked under the lips, stretched by the jaw ---
    W = w + 0.6 * rc
    NA, NB = 18, 16
    rows, cols, ws = [], [], []
    for ia in range(NA + 1):
        a = math.pi * ia / NA
        x = -W * math.cos(a)
        xx = max(-w, min(w, x))
        top = U(xx) + 0.6 * rw_u(xx)
        bot = L(xx) - 0.6 * rw_l(xx)
        mid, hh = 0.5 * (top + bot), 0.5 * (top - bot)
        s = math.sin(a) ** 0.4
        row, crow, wrow = [], [], []
        for ib in range(NB + 1):
            b = TAU * ib / NB
            z = mid + math.sin(b) * hh * s
            off = (-0.0025 + 0.0045 * 0.5 * (1.0 - math.cos(b))) * s
            row.append(face_pt(x, z, off))
            t = (top - z) / max(top - bot, 0.004)
            wrow.append(jaw_w(max(0.0, min(1.0, t)) * fall(xx)))
            k = min(1.0, (x / W) ** 2 + ((z - mid) / max(hh, 1e-4)) ** 2)
            crow.append(mix3(MOUTH_DEEP, MOUTH_EDGE, k ** 1.4))
        rows.append(row)
        cols.append(crow)
        ws.append(wrow)
    grid_raw(p, rows, cols, ws, tint=False)

    # --- teeth: separate rounded teeth following the lip line, set back behind the lips ---
    def teeth(count, span, show, hide, upper):
        tw = 2.0 * span / count
        for i in range(count):
            x = -span + tw * (i + 0.5)
            q = abs(x) / span
            sh = show * (1.0 - 0.45 * q * q)
            h = sh + hide
            if upper:
                zt = U(x) - sh + 0.5 * h
                wt = {"head": 1.0}
            else:
                zt = L(x) + sh - 0.5 * h
                wt = jaw_w(fall(x))
            th = math.asin(max(-0.9, min(0.9, x / body_r(zt))))
            rot = Matrix.Rotation(th, 3, 'Z')
            superquad(p, face_pt(x, zt, 0.0012), (0.5 * tw - 0.0006, 0.0031, 0.5 * h), TOOTH, wt,
                      tint=False, e=0.5, seg=10, rings=8, rot=rot)

    teeth(up_teeth[0], up_teeth[1] * w, up_teeth[2], 0.0065, True)
    teeth(lo_teeth[0], lo_teeth[1] * w, lo_teeth[2], 0.0055, False)

    # --- tongue: rides the jaw only part of the way, so it shows more the wider the mouth opens ---
    rx = min(0.6 * w, 0.032)
    rz = 0.009
    ztop = L(0.0) + tongue_show
    tc = face_pt(0.0, ztop - rz, -0.0006)

    def tcol(q):
        u = max(0.0, min(1.0, (q.z - (ztop - 2 * rz)) / (2 * rz)))
        return mix3(mix3(TONGUE, MOUTH_DEEP, 0.55), TONGUE, u)

    ellipsoid(p, tc, (rx, 0.0045, rz), tcol, jaw_w(0.55), tint=False, seg=16, rings=8)


def build_mouths():
    zc = MOUTH_Z
    # mosoly: a closed, gentle smile
    w = 0.052
    build_mouth("mouth_mosoly", w,
                lambda x: zc + 0.0025 + 0.013 * (x / w) ** 2,
                lambda x: zc + 0.0025 + 0.013 * (x / w) ** 2 - 0.0018 * max(0.0, 1.0 - (x / w) ** 2) ** 0.8,
                ru=0.0042, rl=0.0058, rc=0.002, du=0.0042, dl=0.0052,
                up_teeth=(6, 0.55, 0.0004), lo_teeth=(6, 0.5, -0.0008), tongue_show=-0.003, corner_k=0.8)
    # vigyor: a wide grin, teeth showing
    w2 = 0.06
    build_mouth("mouth_vigyor", w2,
                lambda x: zc + 0.008 + 0.01 * (x / w2) ** 2,
                lambda x: zc + 0.008 + 0.01 * (x / w2) ** 2 - 0.022 * max(0.0, 1.0 - (x / w2) ** 2) ** 0.55,
                ru=0.004, rl=0.0058, rc=0.0024, du=0.004, dl=0.005,
                up_teeth=(8, 0.66, 0.0055), lo_teeth=(8, 0.55, 0.0025), tongue_show=0.006, corner_k=0.85)
    # o: a round "oh"
    w3 = 0.018
    zo = zc - 0.004
    build_mouth("mouth_o", w3,
                lambda x: zo + 0.021 * math.sqrt(max(0.0, 1.0 - (x / w3) ** 2)),
                lambda x: zo - 0.021 * math.sqrt(max(0.0, 1.0 - (x / w3) ** 2)),
                ru=0.0055, rl=0.0058, rc=0.0055, du=0.0055, dl=0.0058,
                up_teeth=(4, 0.62, 0.003), lo_teeth=(4, 0.55, 0.0015), tongue_show=0.007, corner_k=0.0, rnd=True)


def build_brows():
    for name, r in (("brows_vastag", 0.017), ("brows_vekony", 0.0095)):
        p = new(name)
        for sx in (1, -1):
            pts = []
            for k in range(6):
                t = k / 5
                x = sx * (0.04 + 0.1 * t)
                z = 1.135 + 0.018 * math.sin(math.pi * t) - 0.012 * t
                pts.append((x, front_y(z, x) - 0.004, z))
            tube(p, pts, r, r * 0.75, WHITE, "head", seg=8)


def build_facial_hair():
    p = new("fh_bajusz")
    # a slim handlebar moustache: full under the nose, thin tips curling up past the cheeks
    for sx in (1, -1):
        pts = []
        for k in range(11):
            t = k / 10
            x = sx * (0.004 + 0.13 * math.sin(t * math.pi * 0.5))
            z = 0.942 - 0.016 * math.sin(math.pi * min(t / 0.75, 1.0)) + 0.045 * max(0.0, t - 0.72) ** 1.3 * 3.2
            pts.append((x, front_y(z, x) - 0.008 + 0.01 * t, z))
        tube(p, pts, lambda t: 0.0135 * (1.0 - t) ** 0.8 + 0.0035, 0.0, WHITE, "head", seg=10)
    # full beard: a shell along the jaw from sideburn to sideburn, kept below the mouth,
    # plus a full moustache above it. The mouth always stays visible between the two.
    p = new("fh_szakall")
    A = 1.3
    nu, nv = 30, 10
    rows = []
    for iu in range(nu + 1):
        ang = -A + 2 * A * iu / nu
        s = abs(ang) / A
        top = 0.866 + 0.125 * s ** 2
        bot = 0.752 + 0.17 * s ** 1.6
        loop = []
        for iv in range(nv + 1):
            v = iv / nv
            z = top + (bot - top) * v
            bump = 0.004 * math.sin(ang * 21 + v * 5) * math.sin(math.pi * v)
            off = 0.004 + (0.036 * math.sin(math.pi * v) ** 0.7 + bump) * (1 - s ** 3) ** 0.6
            loop.append(surf(z, ang, off))
        for iv in range(nv - 1, 0, -1):
            v = iv / nv
            loop.append(surf(top + (bot - top) * v, ang, -0.006))
        loop.append(loop[0].copy())
        rows.append(loop)
    base = len(p.v)
    p.add_grid(rows, WHITE, "head")
    nc = len(rows[0])
    for iu, flip in ((0, True), (nu, False)):
        ring = [base + iu * nc + i for i in range(nc)]
        cen = sum((rows[iu][i] for i in range(nc - 1)), Vector((0, 0, 0))) / (nc - 1)
        p.add_tri_fan(cen, ring, "head", WHITE, True, flip=flip)
    for sx in (1, -1):
        pts = []
        for k in range(7):
            t = k / 6
            x = sx * (0.004 + 0.085 * t)
            z = 0.936 - 0.03 * t ** 1.3
            pts.append((x, front_y(z, x) - 0.006, z))
        tube(p, pts, lambda t: 0.017 * (1.0 - t) ** 0.6 + 0.005, 0.0, WHITE, "head", seg=10)
    p = new("fh_kecske")
    ellipsoid(p, (0, front_y(0.82) + 0.002, 0.82), (0.04, 0.03, 0.055), WHITE, "head", seg=12, rings=8)


# --- hair ---------------------------------------------------------------------------------
def hairline(ang):
    c = math.cos(ang)        # 1 at the front, -1 at the back
    return 1.17 + 0.035 * c if c > 0 else 1.17 + 0.13 * c


def hair_cap(p, off=0.018):
    shell(p, 0, Z1, off, WHITE, "head", seg=40, rings=12, z_lo_fn=hairline, z_hi_fn=lambda a: Z1 - 0.004, cap_top=True)


def build_hair():
    # curly: small balls over the cap, the ones on top go in a separate mesh (hidden under hats)
    p = new("hair_gondor")
    px = new("hairx_gondor")
    hair_cap(p, 0.012)
    rnd = random.Random(3)
    for k in range(150):
        ang = rnd.uniform(0, TAU)
        lo = hairline(ang)
        z = rnd.uniform(lo + 0.01, Z1 - 0.01)
        q = surf(z, ang, 0.03)
        if z > 1.30:
            q = Vector((q.x * 0.9, q.y * 0.9, z + 0.012))
        rr = rnd.uniform(0.024, 0.036)
        target = px if z > 1.235 else p
        ellipsoid(target, q, (rr, rr, rr * 0.9), WHITE, "head", seg=8, rings=6)
    # side part with a front quiff
    p = new("hair_oldalt")
    hair_cap(p, 0.022)
    px = new("hairx_oldalt")
    ellipsoid(px, (0.05, front_y(1.25) + 0.05, 1.27), (0.15, 0.1, 0.07), WHITE, "head", seg=16, rings=10,
              rot=Euler((0.3, 0, -0.2)).to_matrix())
    # ponytail
    p = new("hair_copf")
    hair_cap(p, 0.016)
    back = surf(1.2, math.pi, 0.02)
    pts = [back + Vector((0, 0.0, 0.03)), back + Vector((0, 0.06, -0.03)), back + Vector((0, 0.09, -0.12)), back + Vector((0, 0.08, -0.25))]
    tube(p, pts, 0.038, 0.016, WHITE, "head", seg=10)
    torus(p, back + Vector((0, 0.035, 0.0)), 0.035, 0.009, (0.7, 0.15, 0.2), "head", tint=False, seg=14, sides=6,
          rot=Matrix.Rotation(0.6, 3, 'X'))
    # bun
    p = new("hair_konty")
    hair_cap(p, 0.016)
    px = new("hairx_konty")
    ellipsoid(px, (0, 0.05, Z1 + 0.035), (0.075, 0.075, 0.065), WHITE, "head", seg=14, rings=10)
    # spiky
    p = new("hair_tuske")
    hair_cap(p, 0.014)
    px = new("hairx_tuske")
    rnd = random.Random(9)
    for k in range(34):
        ang = rnd.uniform(-1.4, 1.4) + (math.pi if k % 3 == 0 else 0.0)
        z = rnd.uniform(1.22, 1.32)
        base = surf(z, ang, 0.01)
        n = (base - Vector((0, 0, 1.05))).normalized()
        tip = base + n * rnd.uniform(0.05, 0.08)
        tube(px, [base, base.lerp(tip, 0.5), tip], 0.022, 0.003, WHITE, "head", seg=6)


# --- hats ---------------------------------------------------------------------------------
BAND = (0.06, 0.04, 0.035)


def build_hats():
    zb = 1.232
    rb = body_r(zb)
    # felt hat with a band and a pinched top
    p = new("hat_kalap")
    prof = [(rb + 0.035, zb), (rb + 0.03, zb + 0.06), (rb + 0.01, zb + 0.13), (rb - 0.03, zb + 0.16), (0.04, zb + 0.145), (0.0, zb + 0.14)]
    lathe(p, prof, WHITE, "head", seg=36, flat=FLAT)
    lathe(p, [(rb + 0.036, zb + 0.004), (rb + 0.034, zb + 0.032)], BAND, "head", tint=False, seg=36, flat=FLAT)
    brim = [(rb + 0.03, zb - 0.002), (rb + 0.07, zb - 0.004), (rb + 0.11, zb + 0.0), (rb + 0.125, zb + 0.016),
            (rb + 0.115, zb + 0.022), (rb + 0.07, zb + 0.008), (rb + 0.03, zb + 0.01)]
    lathe(p, brim, WHITE, "head", seg=36, flat=FLAT)
    # knitted beanie with a folded cuff and a pompom
    p = new("hat_sapka")
    z0 = 1.165
    shell(p, z0 + 0.05, Z1, 0.04, WHITE, "head", seg=36, rings=10, cap_top=True)
    shell(p, z0, z0 + 0.06, 0.055, WHITE, "head", seg=36, rings=3)
    shell(p, z0 - 0.002, z0 + 0.06, 0.035, WHITE, "head", seg=36, rings=2)
    ellipsoid(p, (0, 0, Z1 + 0.07), (0.06, 0.06, 0.055), WHITE, "head", seg=12, rings=8)
    # baseball cap
    p = new("hat_baseball")
    shell(p, 1.205, Z1, 0.03, WHITE, "head", seg=36, rings=10, cap_top=True)
    ellipsoid(p, (0, 0, Z1 + 0.03), (0.018, 0.018, 0.012), WHITE, "head", seg=8, rings=5)
    fy = front_y(1.21, 0, 0.03)
    rows = []
    for j in range(6):
        k = j / 5
        row = []
        for i in range(17):
            a = -1.15 + 2.3 * i / 16
            r = 0.04 + 0.13 * k
            x = math.sin(a) * (0.2 if k > 0 else 0.2) * (0.6 + 0.4 * k) * 1.05
            y = fy + 0.02 - math.cos(a) * 0.0 - 0.13 * k * math.cos(a * 0.8)
            z = 1.215 - 0.035 * k * k
            row.append(Vector((x, y, z)))
        rows.append(row)
    p.add_grid(rows, WHITE, "head")
    rows2 = [[v + Vector((0, 0, -0.008)) for v in row] for row in rows]
    p.add_grid(rows2, WHITE, "head", flip=True)
    # sou'wester rain hat, the brim drops at the back
    p = new("hat_eso")
    shell(p, 1.205, Z1, 0.04, WHITE, "head", seg=36, rings=10, cap_top=True)
    rows = []
    for j in range(5):
        k = j / 4
        row = []
        for i in range(41):
            a = TAU * i / 40
            r = body_r(1.21) + 0.04 + 0.12 * k
            back = 0.5 - 0.5 * math.cos(a)
            z = 1.205 - k * (0.02 + 0.09 * back)
            rr = r + 0.04 * k * back
            row.append(Vector((math.sin(a) * rr, -math.cos(a) * rr * FLAT, z)))
        rows.append(row)
    p.add_grid(rows, WHITE, "head")
    p.add_grid([[v + Vector((0, 0, -0.007)) for v in row] for row in rows], WHITE, "head", flip=True)
    # beret
    p = new("hat_svajci")
    ellipsoid(p, (0.03, 0.01, Z1 - 0.02), (0.25, 0.24, 0.06), WHITE, "head", seg=28, rings=10,
              rot=Euler((0.12, -0.18, 0)).to_matrix())
    ellipsoid(p, (0.045, 0.018, Z1 + 0.045), (0.012, 0.012, 0.022), WHITE, "head", seg=8, rings=5)


# --- clothes ------------------------------------------------------------------------------
def coat_sleeve(p, side):
    """A raincoat's wide sleeve: soft folds, a strap with a press stud over the wrist, a turned hem."""
    sx = 1 if side == "L" else -1
    sd = 1.3 if side == "L" else 4.1

    def r(s, a):
        q = key(s, ((0.0, 0.066), (0.5, 0.0625), (1.0, 0.0555), (1.45, 0.052), (1.72, 0.0485), (1.82, 0.0495)))
        q += creases(s, a, 1.0, sd)
        # gathered under the strap, the hem flares a little and has a thick edge
        q -= 0.0035 * math.exp(-((s - 1.64) / 0.045) ** 2)
        return q + 0.0022 * math.exp(-((s - 1.8) / 0.03) ** 2)
    limb(p, side, 0.0, 1.82, r, WHITE, rows=40, seg=20)

    def strap(s, a):
        return key(1.64, ((0.0, 0.066), (0.5, 0.0625), (1.0, 0.0555), (1.45, 0.052), (1.72, 0.0485), (1.82, 0.0495))) - 0.0005 \
            + creases(s, a, 1.0, sd) * 0.4
    limb(p, side, 1.585, 1.695, strap, (0.82, 0.82, 0.82), rows=2, seg=20)
    q = arm_line(side, 1.64) + Vector((sx * 0.049, -0.012, 0.004))
    ellipsoid(p, q, (0.004, 0.007, 0.007), DARK, "forearm." + side, tint=False, seg=8, rings=5)


def knit_sleeve(p, side):
    """A hoodie's sleeve: baggy above a ribbed cuff that hugs the wrist."""
    sd = 0.4 if side == "L" else 2.9

    def r(s, a):
        q = key(s, ((0.0, 0.064), (0.5, 0.06), (1.0, 0.0555), (1.4, 0.0535), (1.6, 0.051), (1.68, 0.0385), (1.84, 0.037)))
        q += creases(s, a, 1.25 if s < 1.6 else 0.15, sd)
        # it sags in rolls over the cuff
        return q + 0.0032 * math.exp(-((s - 1.5) / 0.05) ** 2) - 0.0025 * math.exp(-((s - 1.42) / 0.03) ** 2)
    limb(p, side, 0.0, 1.84, r, WHITE, rows=42, seg=20)


def short_sleeve(p, side, s1, r0, r1, col=WHITE, tint=True, rolled=False):
    sd = 0.9 if side == "L" else 3.6

    def r(s, a):
        q = r0 + (r1 - r0) * s / s1 + creases(s, a, 0.7, sd)
        if rolled:
            # turned up twice: a thick band at the end
            q += 0.007 * min(1.0, max(0.0, (s - (s1 - 0.24)) / 0.03))
            q -= 0.0025 * math.exp(-((s - (s1 - 0.11)) / 0.015) ** 2)
        return q + 0.0012 * math.exp(-((s - s1) / 0.03) ** 2)
    limb(p, side, 0.0, s1, r, col, tint=tint, rows=26 if rolled else 14, seg=18)


def build_tops():
    # tank top: armholes cut low at the sides, scooped neck
    p = new("top_triko")
    def hi(a):
        s = abs(math.sin(a))
        c = math.cos(a)
        return 0.8 - 0.15 * s ** 1.5 - (0.06 * c ** 6 if c > 0 else 0.0)
    shell(p, 0.42, 0, 0.013, WHITE, "body", seg=44, rings=12, z_hi_fn=hi)
    # raincoat
    p = new("top_esokabat")
    rows = []
    uvs = []
    hem = 0.305
    for j in range(23):
        k = j / 22
        z = 0.86 + (hem - 0.86) * k
        row = []
        urow = []
        for i in range(49):
            a = TAU * i / 48
            r = body_r(max(z, 0.405)) + 0.024
            if z < 0.45:
                # below the belly it hangs free, in soft folds round the thighs
                u = (0.45 - z) / (0.45 - hem)
                r += u * u * 0.007 + u * (0.0055 * math.sin(a * 7.0 + 0.6) + 0.003 * math.sin(a * 11.0 + 2.0))
            if j == 22:
                r -= 0.004            # the hem is turned in
            row.append(Vector((math.sin(a) * r, -math.cos(a) * r * FLAT, z)))
            urow.append((i / 48 * 4.0, z * 4.0))
        rows.append(row)
        uvs.append(urow)
    p.add_grid(rows, WHITE, "body", uvs=uvs, flip=True)
    # what you see looking up under it
    under = [[Vector((q.x * f, q.y * f, hem + h)) for q in rows[-1]] for f, h in ((1.0, 0.0), (0.985, 0.03), (0.5, 0.06), (0.02, 0.06))]
    p.add_grid(under, (0.32, 0.32, 0.32), "hips", flip=True)
    torus(p, (0, 0.04, 0.855), 0.17, 0.035, WHITE, "head", seg=20, sides=8, rot=Matrix.Rotation(-0.2, 3, 'X'),
          arc=math.pi * 1.3, a0=-0.15 * math.pi)
    for side in ("L", "R"):
        coat_sleeve(p, side)
    for k in range(4):
        z = 0.78 - k * 0.12
        ellipsoid(p, (0, front_y(z, 0, 0.03) - 0.004, z), (0.013, 0.006, 0.013), DARK, "body", tint=False, seg=8, rings=5)
    # hoodie
    p = new("top_pulcsi")
    shell(p, 0.37, 0.84, 0.02, WHITE, "body", seg=44, rings=14, flare=0.012)
    torus(p, (0, 0.06, 0.83), 0.15, 0.045, WHITE, "head", seg=20, sides=8, rot=Matrix.Rotation(-0.35, 3, 'X'),
          arc=math.pi * 1.2, a0=-0.1 * math.pi)
    for side in ("L", "R"):
        knit_sleeve(p, side)
    for sx in (1, -1):
        x = sx * 0.05
        top = Vector((x, front_y(0.8, x, 0.02) - 0.006, 0.8))
        tube(p, [top, top + Vector((0, -0.004, -0.07)), top + Vector((sx * 0.004, -0.006, -0.12))], 0.0045, 0.0045, (0.85, 0.85, 0.82), "body", tint=False, seg=6)
    # pocket band
    shell(p, 0.47, 0.56, 0.026, WHITE, "body", seg=20, rings=3, ang_range=(-0.75, 0.75))
    # flannel shirt with collar, rolled sleeves and buttons (the game draws the check)
    p = new("top_ing")
    shell(p, 0.37, 0.85, 0.018, WHITE, "body", seg=44, rings=14, flare=0.01)
    for sx in (1, -1):
        pts = []
        for k in range(5):
            t = k / 4
            a = sx * (0.15 + 0.9 * t)
            pts.append(surf(0.84 - 0.02 * t, a, 0.03))
        tube(p, pts, 0.022, 0.018, WHITE, "spine", seg=8)
    for side in ("L", "R"):
        short_sleeve(p, side, 0.92, 0.061, 0.0545, rolled=True)
    for k in range(5):
        z = 0.8 - k * 0.09
        ellipsoid(p, (0, front_y(z, 0, 0.02) - 0.003, z), (0.009, 0.004, 0.009), (0.9, 0.88, 0.8), "body", tint=False, seg=8, rings=5)
    # hi-vis vest over a white tee
    p = new("top_melleny")
    shell(p, 0.4, 0.82, 0.012, (0.85, 0.85, 0.83), "body", tint=False, seg=44, rings=12)
    for side in ("L", "R"):
        short_sleeve(p, side, 0.6, 0.059, 0.056, col=(0.85, 0.85, 0.83), tint=False)
    def vhi(a):
        return 0.8 - 0.14 * abs(math.sin(a)) ** 1.5
    shell(p, 0.42, 0, 0.026, WHITE, "body", seg=40, rings=10, z_hi_fn=vhi, ang_range=(0.25, TAU - 0.25))
    for z in (0.52, 0.62):
        shell(p, z, z + 0.028, 0.03, (0.75, 0.76, 0.78), "body", tint=False, seg=40, rings=1, ang_range=(0.25, TAU - 0.25))


def build_bottoms():
    def hip_cap(p, top):
        shell(p, Z0 + 0.012, top, 0.016, WHITE, "body", seg=40, rings=8, cap_bottom=True)
    p = new("bot_rovid")
    hip_cap(p, 0.46)
    for side in ("L", "R"):
        hip, knee = Vector(BONES["thigh." + side][0]), Vector(BONES["shin." + side][0])
        tube(p, [hip + Vector((0, 0, 0.03)), hip, hip.lerp(knee, 0.55)], 0.078, 0.074, WHITE, "leg." + side, seg=12)
    p = new("bot_farmer")
    hip_cap(p, 0.46)
    for side in ("L", "R"):
        hip, knee, ank = Vector(BONES["thigh." + side][0]), Vector(BONES["shin." + side][0]), Vector(BONES["foot." + side][0])
        tube(p, [hip + Vector((0, 0, 0.03)), hip, hip.lerp(knee, 0.5), knee, knee.lerp(ank, 0.5), ank + Vector((0, 0, 0.012))],
             0.072, 0.066, WHITE, "leg." + side, seg=12)
    p = new("bot_kertesz")
    hip_cap(p, 0.47)
    for side in ("L", "R"):
        hip, knee, ank = Vector(BONES["thigh." + side][0]), Vector(BONES["shin." + side][0]), Vector(BONES["foot." + side][0])
        tube(p, [hip + Vector((0, 0, 0.03)), hip, hip.lerp(knee, 0.5), knee, knee.lerp(ank, 0.5), ank + Vector((0, 0, 0.012))],
             0.074, 0.068, WHITE, "leg." + side, seg=12)
    shell(p, 0.44, 0.74, 0.03, WHITE, "body", seg=16, rings=6, ang_range=(-0.62, 0.62))
    shell(p, 0.44, 0.7, 0.03, WHITE, "body", seg=16, rings=6, ang_range=(math.pi - 0.5, math.pi + 0.5))
    for sx in (1, -1):
        a0 = sx * 0.5
        pts = [surf(0.735, a0, 0.03)]
        for k in range(1, 7):
            t = k / 6
            ang = a0 + sx * (math.pi - 1.0) * t
            z = 0.735 + 0.12 * math.sin(math.pi * t) ** 0.6 - 0.04 * t
            pts.append(surf(min(z, 0.86), ang, 0.03 + 0.012 * math.sin(math.pi * t)))
        tube(p, pts, 0.016, 0.016, WHITE, "spine", seg=6, caps=False)
        q = surf(0.72, sx * 0.5, 0.034)
        ellipsoid(p, q, (0.014, 0.006, 0.014), METAL, "body", tint=False, seg=8, rings=5)


def build_feet():
    for name in ("feet_gumicsizma", "feet_szandal", "feet_cipo"):
        p = new(name)
        for side in ("L", "R"):
            sx = 1 if side == "L" else -1
            ank = Vector(BONES["foot." + side][0])
            foot_c = Vector((ank.x, -0.04, 0.04))
            if name == "feet_gumicsizma":
                tube(p, [Vector((ank.x, 0.0, 0.035)), Vector((ank.x, 0, 0.12)), Vector((ank.x, 0, 0.24))], 0.074, 0.08, WHITE, "leg." + side, seg=14)
                torus(p, (ank.x, 0, 0.24), 0.08, 0.008, WHITE, "leg." + side, seg=16, sides=6)
                ellipsoid(p, foot_c, (0.074, 0.12, 0.048), WHITE, "foot." + side, seg=16, rings=10)
                superquad(p, foot_c + Vector((0, 0, -0.028)), (0.076, 0.122, 0.016), SOLE, "foot." + side, tint=False, e=0.5)
            elif name == "feet_szandal":
                tube(p, [Vector((ank.x, 0.0, 0.03)), Vector((ank.x, 0, 0.1)), Vector((ank.x, 0, 0.16))], 0.058, 0.06, SOCK, "leg." + side, tint=False, seg=12)
                torus(p, (ank.x, 0, 0.16), 0.06, 0.007, (0.7, 0.2, 0.2), "shin." + side, tint=False, seg=14, sides=6)
                ellipsoid(p, foot_c + Vector((0, -0.005, 0.0)), (0.062, 0.105, 0.04), SOCK, "foot." + side, tint=False, seg=14, rings=8)
                superquad(p, foot_c + Vector((0, -0.005, -0.03)), (0.07, 0.122, 0.013), WHITE, "foot." + side, e=0.5)
                for k, yy in enumerate((-0.07, -0.015)):
                    torus(p, foot_c + Vector((0, yy, -0.012)), 0.06, 0.01, WHITE, "foot." + side, seg=14, sides=6,
                          rot=Matrix.Rotation(math.pi / 2, 3, 'Y') @ Matrix.Scale(1.0, 3), arc=math.pi, a0=0.0)
            else:
                ellipsoid(p, foot_c, (0.07, 0.115, 0.05), WHITE, "foot." + side, seg=16, rings=10)
                superquad(p, foot_c + Vector((0, 0, -0.03)), (0.073, 0.118, 0.016), (0.9, 0.9, 0.88), "foot." + side, tint=False, e=0.5)
                for k in range(3):
                    yy = -0.05 + 0.025 * k
                    tube(p, [foot_c + Vector((-0.025, yy, 0.044 - 0.004 * k)), foot_c + Vector((0.025, yy, 0.044 - 0.004 * k))],
                         0.005, 0.005, (0.9, 0.9, 0.88), "foot." + side, tint=False, seg=6)


def build_accessories():
    p = new("acc_szemuveg")
    for sx in (1, -1):
        ec = eye_centre(sx)
        c = ec + Vector((0, -0.062, 0.0))
        torus(p, c, 0.066, 0.0065, DARK, "head", tint=False, seg=24, sides=6, rot=Matrix.Rotation(math.pi / 2, 3, 'X'))
        ear = Vector((sx * (body_r(1.03) + 0.005), 0.0, 1.035))
        tube(p, [c + Vector((sx * 0.066, 0, 0)), Vector((sx * (body_r(1.05) + 0.01), front_y(1.05, sx * 0.17) + 0.04, 1.05)), ear],
             0.005, 0.005, DARK, "head", tint=False, seg=6)
    a, b = eye_centre(1) + Vector((-0.066, -0.062, 0.01)), eye_centre(-1) + Vector((0.066, -0.062, 0.01))
    tube(p, [a, (a + b) / 2 + Vector((0, -0.004, 0.01)), b], 0.005, 0.005, DARK, "head", tint=False, seg=6)
    p = new("acc_hatizsak")
    z = 0.66
    yb = -front_y(z) + 0.06
    superquad(p, (0, yb, z), (0.17, 0.075, 0.2), (0.22, 0.3, 0.16), "spine", tint=False, e=0.45)
    superquad(p, (0, yb + 0.07, z - 0.06), (0.12, 0.03, 0.09), (0.18, 0.25, 0.13), "spine", tint=False, e=0.45)
    tube(p, [(0, yb - 0.02, z + 0.2), (0, yb, z + 0.24), (0, yb + 0.02, z + 0.2)], 0.012, 0.012, (0.1, 0.1, 0.1), "spine", tint=False, seg=6)
    for sx in (1, -1):
        pts = [surf(z + 0.18, math.pi - sx * 0.5, 0.03)]
        for k in range(1, 6):
            t = k / 5
            ang = math.pi - sx * (0.5 + 2.1 * t)
            pts.append(surf(z + 0.18 - 0.36 * t + 0.08 * math.sin(math.pi * t), ang, 0.03))
        tube(p, pts, 0.014, 0.014, (0.1, 0.1, 0.1), "spine", tint=False, seg=6, caps=False)
    p = new("acc_sal")
    rows = []
    for j in range(5):
        z = 0.8 + 0.018 * j
        row = []
        for i in range(41):
            ang = TAU * i / 40
            off = 0.035 + 0.012 * math.sin(math.pi * j / 4)
            row.append(surf(z, ang, off))
        rows.append(row)
    cols = lambda q: (0.7, 0.08, 0.08) if int((q.z - 0.79) / 0.016) % 2 == 0 else (0.9, 0.88, 0.82)
    p.add_grid(rows, cols, "spine", tint=False)
    # knot at the front, two knitted tails hanging over the chest, cream fringe at the ends
    red, cream = (0.7, 0.08, 0.08), (0.9, 0.88, 0.82)
    stripe = lambda q: red if int((0.84 - q.z) / 0.035) % 3 != 2 else cream
    knot_c = surf(0.805, 0.42, 0.05)
    superquad(p, tuple(knot_c), (0.034, 0.026, 0.03), red, "spine", tint=False, e=0.6, seg=12, rings=8)
    for ang0, z_end, lean in ((0.36, 0.6, -0.06), (0.52, 0.645, 0.08)):
        pts = []
        n = 8
        for k in range(n + 1):
            t = k / n
            z = 0.8 - (0.8 - z_end) * t
            ang = ang0 + lean * t
            pts.append(surf(z, ang, 0.032 + 0.006 * math.sin(math.pi * t)))
        wide = lambda t, a0=ang0, l=lean: (math.cos(a0 + l * t), math.sin(a0 + l * t) * FLAT, 0.0)
        ribbon(p, pts, lambda t: 0.03 + 0.004 * t, 0.007, wide, stripe, "spine", tint=False)
        end = pts[-1]
        wv = Vector(wide(1.0)).normalized()
        for f in range(5):
            o = end + wv * (-0.026 + 0.013 * f)
            tube(p, [o, o + Vector((0.0, -0.004, -0.022))], 0.0035, 0.0025, cream, "spine", tint=False, seg=5)


def loop_path(pts, n):
    """n points along a smooth curve through (angle, height) pairs."""
    out = []
    m = len(pts) - 1
    for i in range(n + 1):
        q = m * i / n
        k = min(int(q), m - 1)
        t = q - k
        P = [pts[min(max(k + d, 0), m)] for d in (-1, 0, 1, 2)]
        out.append(tuple(0.5 * (2 * P[1][c] + (P[2][c] - P[0][c]) * t + (2 * P[0][c] - 5 * P[1][c] + 4 * P[2][c] - P[3][c]) * t * t
                                + (3 * P[1][c] - P[0][c] - 3 * P[2][c] + P[3][c]) * t ** 3) for c in (0, 1)))
    return out


def build_straps():
    """The back basket's two leather straps, one pair cut to lie on each top: from the basket's rim
    over the shoulder, down the chest and back under the arm to the basket's foot, with a buckle on
    the chest. The game gives them the gear's leather (UVs in metres, colour alpha = not worn)."""
    LEA, EDGE, THREAD = (0.23, 0.105, 0.045), (0.105, 0.048, 0.022), (0.66, 0.52, 0.32)
    # angle from the front (radians, pi = the middle of the back) and height
    way = [(math.pi - 0.40, 0.830), (2.25, 0.852), (1.75, 0.862), (1.30, 0.842), (0.95, 0.790), (0.74, 0.715), (0.66, 0.635),
           (0.70, 0.565), (0.88, 0.510), (1.20, 0.474), (1.65, 0.456), (2.20, 0.446), (math.pi - 0.42, 0.440)]
    for top, off in (("triko", 0.013), ("pulcsi", 0.0215), ("ing", 0.0195), ("melleny", 0.0265), ("esokabat", 0.0245)):
        p, b = new("hev_" + top), new("csat_" + top)
        for sx in (1, -1):
            n = 64
            A = loop_path(way, n)

            def coat(a, z):
                o = off
                if top == "esokabat" and z < 0.45:
                    u = (0.45 - z) / 0.145
                    o += u * u * 0.007 + u * 0.0085
                elif top in ("pulcsi", "ing"):
                    lo, hi = 0.37, 0.845
                    o += (0.012 if top == "pulcsi" else 0.010) * (1 - min(1.0, (z - lo) / (hi - lo))) ** 2
                return o
            C = [surf(z, a * sx, coat(a, z)) for a, z in A]
            dist = [0.0]
            for i in range(n):
                dist.append(dist[-1] + (C[i + 1] - C[i]).length)
            rows, uvs, cols = [], [], []
            # across: outer edge .. inner edge, 3.4 cm wide; padded where it bears on the shoulder
            sec = [(-1.0, 0.0), (-1.0, 0.55), (-0.93, 0.95), (-0.80, 1.0), (-0.72, 1.0), (0.0, 1.06), (0.72, 1.0), (0.80, 1.0), (0.93, 0.95), (1.0, 0.55), (1.0, 0.0)]
            tone = [EDGE, EDGE, LEA, LEA, THREAD, LEA, THREAD, LEA, LEA, EDGE, EDGE]
            for i in range(n + 1):
                a, z = A[i]
                t = (C[min(i + 1, n)] - C[max(i - 1, 0)]).normalized()
                nn = Vector((math.sin(a * sx), -math.cos(a * sx) / FLAT, 0)).normalized()
                w = nn.cross(t).normalized()
                pad = math.exp(-((dist[i] / dist[-1] - 0.24) / 0.13) ** 2)
                hw, th = 0.0165 + 0.005 * pad, 0.0042 + 0.0035 * pad
                row, urow, crow = [], [], []
                for (x, y), c in zip(sec, tone):
                    # the strap follows the body's curve across its width too
                    q = C[i] + w * (x * hw)
                    ang = math.atan2(q.x, -q.y / FLAT)
                    base = surf(min(max(q.z, 0.31), 1.3), ang, coat(abs(ang), q.z))
                    row.append(base + nn * (th * y + 0.0004))
                    urow.append((dist[i], x * hw))
                    k = 1.0 if c is not THREAD else (1.0 if i % 2 == 0 else 0.0)
                    c2 = tuple(LEA[j] + (c[j] - LEA[j]) * k for j in range(3))
                    crow.append(c2)
                rows.append(row)
                uvs.append(urow)
                cols.append(crow)
            base = len(p.v)
            p.add_grid(rows, LEA, "body", tint=False, uvs=uvs, flip=sx > 0)
            for i, crow in enumerate(cols):
                for j, c in enumerate(crow):
                    p.col[base + i * len(sec) + j] = (c[0], c[1], c[2], 1.0)
            # the buckle on the chest: a brass frame with its tongue, and a leather keeper under it
            i = 31
            a, z = A[i]
            t = (C[i + 1] - C[i - 1]).normalized()
            nn = Vector((math.sin(a * sx), -math.cos(a * sx) / FLAT, 0)).normalized()
            w = nn.cross(t).normalized()
            c = C[i] + nn * 0.0075
            BR = (0.62, 0.45, 0.17)
            hw, hl = 0.0225, 0.0165
            fr = [c + w * (hw * math.copysign(abs(math.cos(u)) ** 0.45, math.cos(u))) + t * (hl * math.copysign(abs(math.sin(u)) ** 0.45, math.sin(u)))
                  for u in [TAU * k / 24 for k in range(25)]]
            tube(b, fr, 0.0030, 0.0030, BR, "body", seg=7, caps=False)
            tube(b, [c - t * hl + nn * 0.001, c + nn * 0.0025, c + t * (hl + 0.002) + nn * 0.001], 0.0018, 0.0014, BR, "body", seg=6)
            for dk, (hw2, th2) in ((4, (0.0195, 0.0068)),):
                q = C[i + dk] + nn * 0.002
                t2 = (C[i + dk + 1] - C[i + dk - 1]).normalized()
                w2 = nn.cross(t2).normalized()
                ring = [q + w2 * (hw2 * math.copysign(abs(math.cos(u)) ** 0.35, math.cos(u))) + nn * (th2 * math.copysign(abs(math.sin(u)) ** 0.35, math.sin(u)))
                        for u in [TAU * k / 20 for k in range(21)]]
                ribbon(p, ring, 0.0055, 0.0012, tuple(t2), EDGE, "body", seg=8)
            # the holes
            for dk in (-3, -5, -7):
                q = C[i + dk] + nn * 0.0047
                ellipsoid(p, q, (0.0022, 0.0022, 0.0022), (0.03, 0.015, 0.01), "body", seg=6, rings=4)


# --- make Blender objects -----------------------------------------------------------------
def make_armature():
    arm_data = bpy.data.armatures.new("Rig")
    arm = bpy.data.objects.new("Rig", arm_data)
    bpy.context.scene.collection.objects.link(arm)
    bpy.context.view_layer.objects.active = arm
    bpy.ops.object.mode_set(mode='EDIT')
    eb = arm_data.edit_bones
    for name, (h, t, parent) in BONES.items():
        b = eb.new(name)
        b.head = Vector(h)
        b.tail = Vector(t)
        d = (b.tail - b.head).normalized()
        # keep local X = world X so animation rotations stay readable
        if d.z > 0.7:
            b.align_roll(Vector((0, -1, 0)))
        elif d.z < -0.3:
            b.align_roll(Vector((0, 1, 0)))
        else:
            b.align_roll(Vector((0, 0, 1)))
        b.use_deform = True
    for name, (h, t, parent) in BONES.items():
        if parent:
            eb[name].parent = eb[parent]
            eb[name].use_connect = False
    bpy.ops.object.mode_set(mode='OBJECT')
    return arm


def make_objects(arm):
    for part in parts:
        me = bpy.data.meshes.new(part.name)
        me.from_pydata([tuple(v) for v in part.v], [], part.f)
        me.update()
        col = me.color_attributes.new(name="Col", type='FLOAT_COLOR', domain='POINT')
        for i, c in enumerate(part.col):
            col.data[i].color = c
        me.color_attributes.active_color = col
        uv = me.uv_layers.new(name="UVMap")
        for loop in me.loops:
            uv.data[loop.index].uv = part.uv[loop.vertex_index]
        for poly in me.polygons:
            poly.use_smooth = True
        ob = bpy.data.objects.new(part.name, me)
        bpy.context.scene.collection.objects.link(ob)
        groups = {}
        for i, w in enumerate(part.w):
            for bn, val in w.items():
                if bn not in groups:
                    groups[bn] = ob.vertex_groups.new(name=bn)
                groups[bn].add([i], val, 'REPLACE')
        ob.parent = arm
        mod = ob.modifiers.new("Armature", 'ARMATURE')
        mod.object = arm
        # merge duplicate seam vertices so normals are smooth across them
        bpy.context.view_layer.objects.active = ob
        ob.select_set(True)
        bpy.ops.object.mode_set(mode='EDIT')
        bpy.ops.mesh.select_all(action='SELECT')
        bpy.ops.mesh.remove_doubles(threshold=0.0004)
        bpy.ops.mesh.normals_make_consistent(inside=False)
        bpy.ops.object.mode_set(mode='OBJECT')
        ob.select_set(False)


# --- animation ----------------------------------------------------------------------------
FPS = 30
GAME_BONES = ("lid", "jaw", "eye.L", "eye.R")


def pose_key(arm, frame, pose):
    """pose: {bone: (rx, ry, rz)} or {bone: {'rot': (...), 'loc': (...)}}"""
    for pb in arm.pose.bones:
        if pb.name in GAME_BONES:
            continue      # the game blinks, talks and looks around with these
        spec = pose.get(pb.name, None)
        rot = (0.0, 0.0, 0.0)
        loc = (0.0, 0.0, 0.0)
        if isinstance(spec, dict):
            rot = spec.get("rot", rot)
            loc = spec.get("loc", loc)
        elif spec is not None:
            rot = spec
        pb.rotation_mode = 'XYZ'
        pb.rotation_euler = Euler(rot, 'XYZ')
        pb.location = Vector(loc)
        pb.keyframe_insert("rotation_euler", frame=frame)
        pb.keyframe_insert("location", frame=frame)


def make_action(arm, name, frames, fn, loop=True):
    act = bpy.data.actions.new(name)
    act.use_fake_user = True
    arm.animation_data.action = act
    for f in range(0, frames + 1, 2 if frames > 24 else 1):
        k = f / frames
        pose_key(arm, f, fn(k))
    if (frames % 2) and frames > 24:
        pose_key(arm, frames, fn(1.0))
    for fc in act.fcurves:
        for kp in fc.keyframe_points:
            kp.interpolation = 'LINEAR' if loop else 'BEZIER'
    return act


S = math.sin
C = math.cos


def walk_pose(k, amp=1.0, lean=0.06, bob=0.022, crouch=0.0):
    a = TAU * k
    sw = 0.5 * amp
    p = {
        "hips": {"rot": (0.0, 0.07 * amp * S(a), 0.05 * amp * S(a)), "loc": (0.0, -crouch + bob * abs(S(a)) - bob * 0.5, 0.0)},
        "spine": (lean + 0.03 * S(2 * a), -0.06 * amp * S(a), -0.04 * amp * S(a)),
        "head": (-lean * 0.5 + 0.02 * S(2 * a + 0.6), 0.0, 0.0),
        "thigh.L": (-sw * S(a) - crouch * 4.5, 0, 0),
        "thigh.R": (sw * S(a) - crouch * 4.5, 0, 0),
        "shin.L": (max(0.0, 0.85 * amp * S(a + 1.4)) + crouch * 8.5, 0, 0),
        "shin.R": (max(0.0, 0.85 * amp * S(a + 1.4 + math.pi)) + crouch * 8.5, 0, 0),
        "foot.L": (0.25 * amp * S(a + 0.4) - crouch * 4.0, 0, 0),
        "foot.R": (-0.25 * amp * S(a + 0.4) - crouch * 4.0, 0, 0),
        "upper_arm.L": (0.38 * amp * S(a), 0, -0.12),
        "upper_arm.R": (-0.38 * amp * S(a), 0, 0.12),
        "forearm.L": (-0.35 - 0.2 * amp * max(0.0, -S(a)), 0, 0),
        "forearm.R": (-0.35 - 0.2 * amp * max(0.0, S(a)), 0, 0),
    }
    return p


def idle_pose(k):
    a = TAU * k
    return {
        "hips": {"rot": (0, 0, 0.012 * S(a)), "loc": (0, 0.004 * S(2 * a), 0)},
        "spine": (0.025 * S(a) + 0.02, 0.0, 0.0),
        "head": (-0.02 * S(a + 0.8), 0.03 * S(a * 1.0), 0.0),
        "upper_arm.L": (0.04 * S(a + 0.3), 0, -0.1),
        "upper_arm.R": (0.04 * S(a + 0.5), 0, 0.1),
        "forearm.L": (-0.25 - 0.05 * S(a), 0, 0),
        "forearm.R": (-0.25 - 0.05 * S(a + 0.4), 0, 0),
    }


def crouch_idle(k):
    a = TAU * k
    c = 0.11
    return {
        "hips": {"rot": (0, 0, 0.01 * S(a)), "loc": (0, -c, 0)},
        "spine": (0.42 + 0.02 * S(a), 0, 0),
        "head": (-0.25, 0.04 * S(a), 0),
        "thigh.L": (-1.05, 0, -0.12),
        "thigh.R": (-1.05, 0, 0.12),
        "shin.L": (1.85, 0, 0),
        "shin.R": (1.85, 0, 0),
        "foot.L": (-0.8, 0, 0),
        "foot.R": (-0.8, 0, 0),
        "upper_arm.L": (-0.35, 0, -0.15),
        "upper_arm.R": (-0.35, 0, 0.15),
        "forearm.L": (-0.6, 0, 0),
        "forearm.R": (-0.6, 0, 0),
    }


def crouch_walk(k):
    p = crouch_idle(k)
    a = TAU * k
    p["thigh.L"] = (-1.05 - 0.28 * S(a), 0, -0.12)
    p["thigh.R"] = (-1.05 + 0.28 * S(a), 0, 0.12)
    p["shin.L"] = (1.85 + 0.25 * max(0.0, S(a + 1.2)), 0, 0)
    p["shin.R"] = (1.85 + 0.25 * max(0.0, -S(a + 1.2)), 0, 0)
    p["hips"] = {"rot": (0, 0.05 * S(a), 0.05 * S(a)), "loc": (0, -0.11 + 0.01 * abs(S(a)), 0)}
    return p


def pick_pose(k):
    # bend down, reach with the right hand, come back up
    e = S(math.pi * min(1.0, k * 1.15)) ** 0.8
    return {
        "hips": {"rot": (0, 0, 0), "loc": (0, -0.05 * e, 0)},
        "spine": (0.75 * e, 0, 0),
        "head": (0.25 * e, 0, 0),
        "thigh.L": (-0.45 * e, 0, 0),
        "thigh.R": (-0.45 * e, 0, 0),
        "shin.L": (0.8 * e, 0, 0),
        "shin.R": (0.8 * e, 0, 0),
        "foot.L": (-0.35 * e, 0, 0),
        "foot.R": (-0.35 * e, 0, 0),
        "upper_arm.R": (-1.1 * e, 0, 0.15),
        "forearm.R": (-0.25 * e, 0, 0),
        "upper_arm.L": (-0.2 * e, 0, -0.15),
        "forearm.L": (-0.4, 0, 0),
    }


def inspect_pose(k):
    a = TAU * k
    return {
        "spine": (0.08, 0, 0),
        "head": (0.32 + 0.02 * S(a), 0.04 * S(a), 0),
        "upper_arm.R": (-0.95, 0, 0.35),
        "forearm.R": (-1.35 + 0.05 * S(a), 0, 0.0),
        "hand.R": (0.3, 0, 0),
        "upper_arm.L": (-0.85, 0, -0.35),
        "forearm.L": (-1.3 + 0.05 * S(a + 1), 0, 0.0),
        "hand.L": (0.3, 0, 0),
    }


def wave_pose(k):
    a = TAU * k * 3
    up = min(1.0, k * 6.0) * min(1.0, (1.0 - k) * 6.0)
    return {
        "spine": (0.0, 0.0, -0.05 * up),
        "head": (-0.08 * up, 0.0, 0.08 * up),
        "upper_arm.R": (-0.2 * up, 0, (2.6) * up),
        "forearm.R": (-0.6 * up + 0.0, 0.0, 0.45 * S(a) * up),
        "upper_arm.L": (0.04, 0, -0.1),
        "forearm.L": (-0.25, 0, 0),
    }


def build_actions(arm):
    arm.animation_data_create()
    make_action(arm, "idle", 72, idle_pose)
    make_action(arm, "walk", 26, lambda k: walk_pose(k))
    make_action(arm, "run", 18, lambda k: walk_pose(k, amp=1.45, lean=0.2, bob=0.035))
    make_action(arm, "crouch", 72, crouch_idle)
    make_action(arm, "crouch_walk", 34, crouch_walk)
    make_action(arm, "pick", 30, pick_pose, loop=False)
    make_action(arm, "inspect", 60, inspect_pose)
    make_action(arm, "wave", 48, wave_pose, loop=False)
    arm.animation_data.action = bpy.data.actions["idle"]


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.context.scene.render.fps = FPS
    build_body()
    build_noses()
    build_mouths()
    build_brows()
    build_facial_hair()
    build_hair()
    build_hats()
    build_tops()
    build_bottoms()
    build_feet()
    build_accessories()
    build_straps()
    arm = make_armature()
    make_objects(arm)
    build_actions(arm)
    total = sum(len(p.v) for p in parts)
    print("parts:", len(parts), "verts:", total)
    bpy.ops.export_scene.gltf(filepath=OUT, export_format='GLB', export_colors=True, export_animations=True,
                              export_animation_mode='ACTIONS', export_force_sampling=True, export_skins=True,
                              export_morph=False, export_apply=False, export_yup=True, export_def_bones=False,
                              export_optimize_animation_size=False)
    print("exported", OUT)


main()
