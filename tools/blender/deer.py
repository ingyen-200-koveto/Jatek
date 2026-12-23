# The roe deer: the body from deer_shape.py thinned out and painted, plus cupped ears, eyes, split hooves,
# lashes and whiskers and a buck's antlers, rigged and exported as one GLB.
#
#   python3 tools/blender/deer_shape.py /tmp/deer_shape.npz
#   blender -b --factory-startup --python tools/blender/deer.py -- /tmp/deer_shape.npz assets/animals/deer.glb
#
# Bones: body, neck1, neck2, head, ear.L/R, tail, fl_up/fl_lo.L/R, hl_up/hl_lo.L/R. Meshes: deer_body (skin
# and fur, see shaders/szor.gdshaderinc for what its points carry), deer_eyes (shaders/szem.gdshader),
# deer_lashes, deer_antlers.

import math
import os
import sys

import bpy
import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import allat_kit as kit  # noqa: E402
from allat_kit import fbm, grid_faces, mix, rng, select_only  # noqa: E402
from deer_def import (EAR_LEN, EAR_W, EYE_R, FX, HEAD_J, HEAD_K, HF, HOOF_F, HOOF_H, HU, HX, X, ear_base, ear_basis,  # noqa: E402
                      head_basis, head_coords, hp, lie, ss, unit)

args = sys.argv[sys.argv.index("--") + 1:]
SRC, OUT = args[0], args[1]
D = np.load(SRC)
EYE = np.array(D["eye"], float)          # the eyeball in the head's frame: across, up, along the nose

# --- colours (picked by eye in sRGB) -------------------------------------------------------------------
COAT = np.array([0.462, 0.330, 0.232])    # the flanks in May: warm red-brown
BACK = np.array([0.352, 0.250, 0.182])
LOW = np.array([0.575, 0.440, 0.325])     # where the flank turns to the belly
BELLY = np.array([0.810, 0.735, 0.620])
RUMP = np.array([0.930, 0.905, 0.850])
FACE = np.array([0.450, 0.345, 0.260])
BROW = np.array([0.300, 0.205, 0.145])
LEG = np.array([0.470, 0.350, 0.255])
SHIN = np.array([0.325, 0.240, 0.180])
DARK = np.array([0.070, 0.056, 0.050])
WHITE = np.array([0.925, 0.905, 0.865])
TUFT = np.array([0.235, 0.170, 0.120])


def eye_at(sx):
    return hp(sx * EYE[0], EYE[1], EYE[2])


def coat_paint(p, nrm):
    """Colour (sRGB), alpha (0 = bare and wet) and the length of the hair for each point of the body."""
    n = len(p)
    x, y, z = p[:, 0], p[:, 1], p[:, 2]
    ax = np.abs(x)
    soft = fbm(p * 34.0)
    up = nrm[:, 1]
    col = np.tile(COAT, (n, 1))
    # darker along the back, paler down the side
    col = mix(col, BACK, ss(0.05, 0.75, up) * ss(0.60, 0.74, y) * 0.85)
    col = mix(col, BACK * 0.86, ss(0.055, 0.0, ax) * ss(0.72, 0.77, y) * ss(-0.40, -0.25, z) * 0.7)
    col = mix(col, LOW, ss(0.62, 0.52, y) * ss(-0.28, -0.18, z) * ss(0.24, 0.12, z) * 0.8)
    down = ss(-0.20, -0.70, up)
    col = mix(col, BELLY, down * ss(0.60, 0.52, y) * ss(-0.30, -0.18, z) * ss(0.36, 0.24, z))
    # the inside of the thighs and forearms, where the legs face each other
    inner = ss(0.35, 0.85, -np.sign(x) * nrm[:, 0])
    col = mix(col, LOW * 1.08, inner * ss(0.54, 0.46, y) * ss(0.30, 0.40, y) * 0.7)
    # the legs: a darker edge down the front, dark pasterns
    leg = ss(0.50, 0.40, y)
    col = mix(col, LEG, leg * (1 - inner * 0.6))
    ahead = ss(0.2, 0.8, -nrm[:, 2])
    col = mix(col, SHIN, leg * ahead * ss(0.40, 0.30, y) * 0.55)
    col = mix(col, SHIN * 0.8, ss(0.085, 0.045, y))
    tuft = np.exp(-(((ax - 0.103) / 0.012) ** 2 + ((y - 0.236) / 0.026) ** 2 + ((z - 0.392) / 0.018) ** 2))
    col = mix(col, TUFT, np.clip(tuft * 1.3, 0, 1))
    # the white mirror on the rump, like a kidney round the tail
    rx = 0.062 + 0.022 * ss(0.72, 0.58, y)
    mirror = ss(0.375, 0.425, z) * ss(rx + 0.012, rx - 0.012, ax) * ss(0.535, 0.585, y) * ss(0.785, 0.735, y)
    col = mix(col, RUMP, mirror)
    # the neck: a pale bib under the jaw, a faint one lower down
    hx, hv, hu = head_coords(p)
    neck = ss(-0.34, -0.40, z) * ss(0.62, 0.68, y)
    bib = np.exp(-((hx / 0.034) ** 2 + ((hv + 0.075) / 0.030) ** 2 + ((hu + 0.004) / 0.050) ** 2))
    col = mix(col, BELLY * 1.03, np.clip(bib * 1.3, 0, 1) * 0.9 * neck)
    col = mix(col, BELLY * 0.95, ss(0.032, 0.0, ax) * ss(-0.45, -0.51, z) * ss(0.80, 0.72, y) * neck * 0.45)

    # the head (what follows is kept to it: the legs lie in the same frame, further off)
    near = np.linalg.norm(p - hp(0, 0, 0.07), axis=1)
    head = ss(-0.040, 0.004, hu) * ss(0.155, 0.125, near)
    ahx = np.abs(hx)
    face = np.tile(FACE, (n, 1))
    face = mix(face, BROW, ss(0.018, 0.045, hv) * ss(0.105, 0.045, hu) * ss(0.036, 0.022, ahx))              # the dark crown
    face = mix(face, BROW * 1.15, ss(-0.006, 0.006, hv) * ss(0.070, 0.095, hu) * ss(0.024, 0.010, ahx) * 0.75)  # down the nose
    face = mix(face, LOW * 1.12, ss(-0.010, -0.026, hv) * ss(0.115, 0.085, hu) * 0.8)                       # pale cheeks and jaw
    col = mix(col, face, head)
    # round the eye: pale fur above and below, a dark rim
    ed = np.sqrt(((ahx - EYE[0] - 0.003) / 0.022) ** 2 + ((hv - EYE[1]) / 0.0205) ** 2 + ((hu - EYE[2]) / 0.0262) ** 2)
    col = mix(col, np.array([0.665, 0.520, 0.385]), ss(1.45, 1.12, ed) * head * 0.75)
    lids = ss(0.97, 0.82, ed) * head
    col = mix(col, DARK * 1.5, lids)
    gland = np.exp(-(((ahx - EYE[0] - 0.001) / 0.008) ** 2 + ((hv + 0.003) / 0.0045) ** 2 + ((hu - EYE[2] - 0.030) / 0.010) ** 2))
    col = mix(col, DARK * 2.2, np.clip(gland * 1.2, 0, 1) * head * 0.8)
    # the black nose and the band from it down to the lip, a white spot on each side behind it, a white chin
    nose = ss(0.1570, 0.1615, hu) * ss(-0.0290, -0.0245, hv) * ss(0.0200, 0.0160, ahx) * head
    band = ss(0.1420, 0.1500, hu) * ss(-0.0370, -0.0330, hv) * ss(-0.0060, -0.0130, hv + (0.158 - hu) * 0.5) * head * 0.9
    col = mix(col, DARK * 1.5, band)
    spot = np.exp(-(((ahx - 0.018) / 0.0085) ** 2 + ((hv + 0.0215) / 0.0095) ** 2 + ((hu - 0.1350) / 0.0095) ** 2))
    col = mix(col, WHITE * 0.96, np.clip(spot * 1.7, 0, 1) * 0.92 * head)
    chin = ss(-0.0345, -0.0400, hv) * ss(0.095, 0.118, hu) * head
    col = mix(col, WHITE, chin)
    col = mix(col, DARK, nose)
    lipz = np.interp(hu, [0.112, 0.168], [-0.0330, -0.0322])
    col = mix(col, DARK * 1.4, ss(0.0022, 0.0008, np.abs(hv - lipz)) * ss(0.108, 0.116, hu) * ss(0.172, 0.160, hu) * head)
    col = col * (0.90 + 0.20 * soft)[:, None]

    # the hair: thick on the neck and round the mirror, short on the face, shorter still down the legs
    hair = np.full(n, 0.74)
    hair = hair + 0.20 * neck + 0.24 * mirror + 0.20 * np.clip(bib, 0, 1)
    hair = hair * (1 - leg * 0.52)
    hair = hair * (1 - ss(0.32, 0.24, y) * 0.45) * (1 - ss(0.060, 0.030, y) * 0.5)
    fh = 0.34 - 0.20 * ss(0.03, 0.14, hu) + 0.26 * ss(-0.010, -0.030, hv) * ss(0.09, 0.03, hu)
    hair = hair * (1 - head) + fh * head
    hair = hair * (1 - lids) * (1 - nose) * (1 - band * 0.6)
    d = np.stack([ax, y, z], 1) - eye_at(1.0)
    inside = ss(EYE_R * HEAD_K * 1.10, EYE_R * HEAD_K * 0.99, np.linalg.norm(d, axis=1))
    alpha = 1.0 - np.maximum(inside * 0.7, nose)
    return col, alpha, hair


# --- the body ---------------------------------------------------------------------------------------------

def build_body():
    ob = kit.make_obj("deer_body", D["verts"].astype(np.float64), D["faces"].astype(np.int64))
    ob.data.validate()

    def coarse(p):
        q = np.stack([np.abs(p[:, 0]), p[:, 1], p[:, 2]], 1)
        near = np.linalg.norm(p - hp(0, 0, 0.075), axis=1)
        k = np.where(near < 0.150, 0.22, 1.0)
        k = np.where((np.linalg.norm(q - eye_at(1.0), axis=1) < 0.031) | (np.linalg.norm(p - hp(0, -0.020, 0.155), axis=1) < 0.036), 0.06, k)
        return np.where(p[:, 1] < 0.45, np.minimum(k, 0.50), k)
    kit.thin(ob, 0.26, coarse, 0.9, first=0.12)
    kit.mend(ob)
    p, n = kit.points(ob)
    kit.set_attrs(ob, *coat_paint(p, n))
    return ob


# --- ears -------------------------------------------------------------------------------------------------

def build_ear(sx):
    nu, nv = 20, 15
    R, axis = ear_basis(sx)
    base = ear_base(sx) - axis * 0.012
    pts, cols, hair = [], [], []
    for side in (0, 1):                 # 0: the hollow, 1: the back
        for i in range(nu):
            u = i / (nu - 1)
            w = EAR_W * math.sin(math.pi * min(1.0, u * 0.83 + 0.115)) ** 0.66
            w *= 1.0 - 0.30 * u ** 5
            for j in range(nv):
                vv = j / (nv - 1) * 2.0 - 1.0
                cup = (1.0 - vv * vv) * w * 0.64 * (0.35 + 0.65 * math.sin(math.pi * min(1.0, u * 1.12)))
                th = (0.0034 + 0.0030 * (1.0 - u)) * (1.0 - 0.5 * vv * vv)
                # the edges roll in a little low down, the tip leans back
                lp = np.array([vv * w * (1 - 0.12 * (1 - u) * vv * vv), u * EAR_LEN, cup + (th if side else 0.0) + 0.010 * u * u])
                pts.append(base + R @ lp)
                rim = float(ss(0.74, 0.97, abs(vv)) * ss(0.35, 0.7, u) + ss(0.86, 0.985, u))
                if side == 0:
                    c = np.array([0.46, 0.385, 0.335])
                    c = mix(c[None], np.array([[0.56, 0.44, 0.40]]), ss(0.45, 0.1, u) * ss(0.6, 0.1, abs(vv)) * 0.6)[0]
                    pale = float(ss(0.40, 0.80, abs(vv)) * ss(0.02, 0.18, u))
                    c = mix(c[None], np.array([[0.83, 0.79, 0.72]]), pale * 0.9)[0]
                    c = mix(c[None], DARK[None] * 1.3, min(1.0, rim) * 0.8)[0]
                    hair.append(-(0.16 + 0.62 * pale * (1 - 0.5 * u)) * (1 - 0.7 * min(1.0, rim)))
                else:
                    c = FACE * (0.95 + 0.1 * math.sin(u * 23 + vv * 5))
                    c = mix(c[None], DARK[None] * 1.4, min(1.0, rim) * 0.9)[0]
                    hair.append(-0.24)
                cols.append(c)
    pts = np.array(pts)
    n = nu * nv
    faces = grid_faces(nu, nv, 0, flip=False) + grid_faces(nu, nv, n, flip=True)
    for i in range(nu - 1):
        for j in (0, nv - 1):
            a, b = i * nv + j, (i + 1) * nv + j
            faces.append((a, b, b + n, a + n) if j == 0 else (a, a + n, b + n, b))
    for j in range(nv - 1):
        a, b = (nu - 1) * nv + j, (nu - 1) * nv + j + 1
        faces.append((a, b, b + n, a + n))
    ob = kit.make_obj("ear", pts, faces)
    kit.set_attrs(ob, np.array(cols), np.ones(len(pts)), np.array(hair))
    kit.follow(ob, "ear." + ("R" if sx > 0 else "L"))
    kit.clean(ob)
    return ob


# --- hooves -----------------------------------------------------------------------------------------------

def build_hoof(cx, cz, bone):
    """Two pointed toes side by side: steep in front, low at the heel, flat underneath."""
    pts, faces, cols = [], [], []
    seg = 20
    levels = [(0.0, 0.96), (0.003, 1.0), (0.014, 0.93), (0.026, 0.84), (0.036, 0.76), (0.042, 0.60), (0.044, 0.20)]
    for sx in (-1.0, 1.0):
        off = len(pts)
        for h, k in levels:
            for j in range(seg):
                a = 2 * math.pi * j / seg
                fwd, side = math.cos(a), math.sin(a)
                # the outline from below: a drop, pointed in front, flat towards the other toe
                z = -fwd * (0.0275 if fwd > 0 else 0.0215) * k
                w = 0.0098 * k * (1 - 0.62 * max(0.0, fwd) ** 2.2)
                x = side * w
                if x * sx < 0:
                    x *= 0.42
                # the front wall leans back as it goes up, the top slopes down to the heel
                y = h * (1.0 - 0.22 * max(0.0, -fwd))
                pts.append([cx + sx * 0.0092 + x + sx * 0.0016 * max(0.0, fwd), y, cz + z + h * 0.42])
                ring = 0.85 + 0.25 * math.sin(h * 900.0)
                cols.append(np.array([0.110, 0.092, 0.080]) * ring * (0.8 + 0.5 * h / 0.044))
        n = len(levels)
        for i in range(n - 1):
            for j in range(seg):
                a, b = off + i * seg + j, off + i * seg + (j + 1) % seg
                faces.append((a, b, b + seg, a + seg))
        faces.append(tuple(off + j for j in range(seg))[::-1])
        faces.append(tuple(off + (n - 1) * seg + j for j in range(seg)))
    pts = np.array(pts)
    ob = kit.make_obj("hoof", pts, faces)
    kit.set_attrs(ob, np.array(cols), np.full(len(pts), 0.55), np.zeros(len(pts)))
    kit.follow(ob, bone)
    kit.clean(ob)
    return ob


# --- eyes, lashes, whiskers ----------------------------------------------------------------------------------

def build_eyes():
    B = head_basis()
    P, F, C = [], [], []
    nlat, nlon = 16, 26
    r = EYE_R * HEAD_K
    for sx in (-1.0, 1.0):
        gaze = B @ unit((sx * 0.90, 0.06, 0.42))
        up = unit(np.array([0, 1.0, 0]) - gaze * gaze[1])
        side = np.cross(gaze, up)
        d = []
        for i in range(nlat + 1):
            ph = math.pi * i / nlat
            for j in range(nlon):
                th = 2 * math.pi * j / nlon
                d.append([sx * math.cos(ph), math.sin(ph) * math.cos(th), math.sin(ph) * math.sin(th)])
        d = np.array(d) @ B.T
        off = sum(len(q) for q in P)
        P.append(eye_at(sx) + d * r)
        F += [tuple(int(i) + off for i in q) for q in grid_faces(nlat + 1, nlon, 0, wrap=True)]
        C.append(np.stack([d @ gaze, d @ up, d @ side], 1) * 0.5 + 0.5)
    ob = kit.make_obj("deer_eyes", np.concatenate(P), F)
    me = ob.data
    ca = me.color_attributes.new("Col", "FLOAT_COLOR", "POINT")
    ca.data.foreach_set("color", np.concatenate([np.concatenate(C), np.ones((len(me.vertices), 1))], 1).astype(np.float32).ravel())
    me.color_attributes.active_color = ca
    me.color_attributes.render_color_index = me.color_attributes.active_color_index
    kit.follow(ob, "head")
    kit.clean(ob)
    return ob


def build_lashes():
    """Long lashes on the upper lid, and whiskers on the lip and chin."""
    B = head_basis()
    r = EYE_R * HEAD_K
    pts, faces, cols = [], [], []
    dark = lambda t: np.array([0.085, 0.065, 0.055]) * (1 + 0.5 * t)  # noqa: E731
    for sx in (-1.0, 1.0):
        c = eye_at(sx)
        m = 30
        for i in range(m):
            t = (i + 0.5) / m * 2 - 1
            a = 1.10 * t
            # along the edge of the upper lid: the eyeball's own surface, some way above its middle
            v, u = math.cos(a) * 0.70, math.sin(a) * 0.98
            s = math.sqrt(max(0.05, 1.0 - v * v - u * u * 0.8))
            root = c + B @ np.array([sx * s * 1.01, v, u]) * r
            out = B @ unit((sx * 1.0, 0.10 + 0.12 * rng.random(), 0.22 + 0.55 * t + 0.16 * (rng.random() - 0.5)))
            ln = 0.0118 * (1 - 0.40 * t * t) * (0.85 + 0.3 * rng.random())
            kit.tube([root, root + out * ln * 0.55 - HU * 0.0004, root + out * ln + HU * 0.0030], [0.00075, 0.00056, 0.00016], 3, pts, faces, cols, dark)
        for i in range(9):
            root = hp(sx * (0.0155 + 0.002 * (i % 2)), -0.0245 - 0.0060 * (i % 3), 0.146 - 0.0062 * (i // 3))
            out = B @ unit((sx * 0.8, -0.30 - 0.2 * rng.random(), 0.15 - 0.25 * (i // 3) + 0.2 * rng.random()))
            ln = 0.020 + 0.014 * rng.random()
            kit.tube([root, root + out * ln * 0.5, root + out * ln - [0, 0.003, 0]], [0.00040, 0.00030, 0.00008], 3, pts, faces, cols, dark)
    ob = kit.make_obj("deer_lashes", np.array(pts), faces)
    kit.set_attrs(ob, np.array(cols), np.full(len(pts), 0.9), np.zeros(len(pts)))
    kit.follow(ob, "head")
    kit.clean(ob)
    return ob


# --- antlers ------------------------------------------------------------------------------------------------

def build_antlers():
    pts, faces, cols = [], [], []
    base_c = np.array([0.2, 0.14, 0.095])
    mid_c = np.array([0.34, 0.26, 0.18])
    tip_c = np.array([0.86, 0.81, 0.69])
    for sx in (-1.0, 1.0):
        b0 = hp(sx * 0.021, 0.048, 0.034)
        upv = np.array([0.0, 1.0, 0.12])
        upv /= np.linalg.norm(upv)
        fwd = np.array([0.0, -0.12, -1.0])
        fwd -= upv * (fwd @ upv)
        fwd /= np.linalg.norm(fwd)

        def at(s, h, f):
            return b0 + X * (sx * s) + upv * h + fwd * f

        def grad(h_end):
            def cf(t):
                c = mix(base_c[None], mid_c[None], ss(0.0, 0.6, t))[0]
                return mix(c[None], tip_c[None], ss(0.72, 1.0, t))[0]
            return cf

        beam = [at(0, 0, 0), at(0.008, 0.06, -0.004), at(0.014, 0.12, -0.01), at(0.012, 0.17, -0.006), at(0.006, 0.205, 0.006), at(0.002, 0.224, 0.014)]
        kit.tube(beam, [0.0125, 0.0102, 0.0084, 0.0062, 0.004, 0.0018], 20, pts, faces, cols, grad(1), rough=0.07, ribs=7)
        front = [at(0.013, 0.106, -0.009), at(0.017, 0.126, 0.022), at(0.015, 0.142, 0.046)]
        kit.tube(front, [0.0058, 0.004, 0.0016], 8, pts, faces, cols, lambda t: mix(mid_c[None], tip_c[None], ss(0.35, 1.0, t))[0], rough=0.12)
        rear = [at(0.012, 0.163, -0.006), at(0.015, 0.178, -0.03), at(0.013, 0.188, -0.047)]
        kit.tube(rear, [0.0052, 0.0036, 0.0015], 8, pts, faces, cols, lambda t: mix(mid_c[None], tip_c[None], ss(0.35, 1.0, t))[0], rough=0.12)
        # the coronet: a ring of knobs round the base; small pearls up the lower beam
        for k in range(17):
            a = 2 * math.pi * k / 17
            c = at(0.0, 0.007 + 0.003 * rng.random(), 0.0) + (X * math.cos(a) + fwd * math.sin(a)) * 0.0128
            kit.knob(c, 0.0026 + 0.0018 * rng.random(), pts, faces, cols, base_c * (0.8 + 0.3 * rng.random()))
        for k in range(75):
            h = 0.012 + 0.125 * rng.random() ** 1.3
            a = rng.uniform(0, 2 * math.pi)
            s = 0.008 * h / 0.06
            r = 0.0125 - (0.0125 - 0.0084) * h / 0.12
            c = at(s, h, -0.004 * h / 0.06) + (X * math.cos(a) + fwd * math.sin(a)) * r * 0.97
            t = h / 0.24
            kit.knob(c, rng.uniform(0.0010, 0.0024), pts, faces, cols, (base_c * (1 - t) + mid_c * t) * (0.95 + 0.35 * rng.random()))
    pts = np.array(pts)
    ob = kit.make_obj("deer_antlers", pts, faces)
    kit.set_attrs(ob, np.array(cols), np.ones(len(pts)), np.zeros(len(pts)))
    kit.follow(ob, "head")
    kit.clean(ob)
    return ob


# --- the rig ------------------------------------------------------------------------------------------------

def bones():
    b = [
        ("body", [0, 0.66, 0.26], [0, 0.66, -0.18], None),
        ("neck1", [0, 0.655, -0.330], [0, 0.805, -0.450], "body"),
        ("neck2", [0, 0.805, -0.450], list(HEAD_J), "neck1"),
        ("head", list(HEAD_J), list(hp(0, -0.012, 0.18)), "neck2"),
        ("tail", [0, 0.730, 0.436], [0, 0.690, 0.478], "body"),
    ]
    for sx, s in ((1.0, "R"), (-1.0, "L")):
        _, axis = ear_basis(sx)
        b.append(("ear." + s, list(ear_base(sx)), list(ear_base(sx) + axis * EAR_LEN), "head"))
        b.append(("fl_up." + s, [sx * FX, 0.555, -0.268], [sx * FX, 0.286, -0.262], "body"))
        b.append(("fl_lo." + s, [sx * FX, 0.286, -0.262], [sx * FX, 0.012, -0.280], "fl_up." + s))
        b.append(("hl_up." + s, [sx * HX, 0.610, 0.290], [sx * HX, 0.348, 0.402], "body"))
        b.append(("hl_lo." + s, [sx * HX, 0.348, 0.402], [sx * HX, 0.012, 0.358], "hl_up." + s))
    return b


def stiffen_head(body):
    """The skull does not bend: from just behind the ears every point follows the head bone
    alone, as the eyes, the antlers and the bucket do; the neck blends into it."""
    me = body.data
    p, _ = kit.points(body)
    _, _, hu = head_coords(p)
    near = ss(0.195, 0.155, np.linalg.norm(p - hp(0, 0, 0.06), axis=1))
    t = ss(-0.08, -0.008, hu) * near
    head = body.vertex_groups["head"]
    hi = head.index
    moved = 0
    for v in me.vertices:
        k = float(t[v.index])
        if k <= 0.0:
            continue
        total = 0.0
        hw = 0.0
        for g in v.groups:
            total += g.weight
            if g.group == hi:
                hw = g.weight
            else:
                g.weight *= 1.0 - k
        head.add([v.index], hw * (1.0 - k) + k * max(total, 1.0), "REPLACE")
        moved += 1
    print("head made rigid over", moved, "verts")


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    body = build_body()
    b = bones()
    rig = kit.build_rig("deer_rig", b)
    # the skin follows the bones by heat (bone distance through the body); the seams between bones are
    # softened, so that the neck folds instead of creasing
    kit.heat_weights(body, rig)
    kit.fill_weights(body, b)
    stiffen_head(body)
    kit.smooth_weights(body, 0.5, 4)
    stiffen_head(body)
    parts = [build_ear(1.0), build_ear(-1.0)]
    for sx, s in ((1.0, "R"), (-1.0, "L")):
        parts.append(build_hoof(sx * FX, HOOF_F, "fl_lo." + s))
        parts.append(build_hoof(sx * HX, HOOF_H, "hl_lo." + s))
    select_only(body, *parts, active=body)
    bpy.ops.object.join()
    body.data.validate()
    eyes, lashes, antlers = build_eyes(), build_lashes(), build_antlers()
    kit.bake_ao(body, [antlers, lashes], 0.38)
    for o in (eyes, lashes, antlers):
        kit.bind(o, rig)
    kit.export(OUT, rig, body, eyes, lashes, antlers)
    ears = [(ear_base(s), ear_basis(s)[1]) for s in (1.0, -1.0)]

    def comb(p, n):
        d = lie(p)
        for c, a in ears:            # along the ears, from the root to the tip
            q = p - c
            t = q @ a
            k = (t > 0.006) & (np.linalg.norm(q - np.outer(t, a), axis=1) < 0.052) & (p[:, 1] > c[1])
            d[k] = a
        return d
    kit.lay_hair(OUT, "deer_body", comb)


main()
