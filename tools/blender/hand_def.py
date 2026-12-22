# The picker's hand in a garden glove: where every joint sits, which bone moves which bit of skin,
# and finger poses. Shared by hand_shape.py (the surface), hand.py (Blender: rig and export) and
# hand_paint.py (the textures).
#
# Right hand, palm down: x to the little finger, y out of the back of the hand, -z to the
# fingertips. The origin is the wrist joint. Metres; the tables below are in millimetres.

import math

import numpy as np

MM = 0.001


def _n(v):
    v = np.asarray(v, float)
    return v / np.linalg.norm(v)


FINGERS = ["index", "middle", "ring", "little"]
# knuckle, spread (deg, + to the little finger), roll of the curl plane (deg), bone lengths,
# radii at knuckle / middle joint / end joint / tip, rest curl of the three joints (deg)
F = {
    "index": dict(mcp=(-27, 3, -88), spread=-9.0, roll=7.0, len=(43, 26, 22), r=(13.6, 12.3, 11.3, 9.9), rest=(16, 24, 14)),
    "middle": dict(mcp=(-6, 6, -92), spread=-1.5, roll=1.0, len=(47, 30, 23), r=(13.9, 12.7, 11.6, 10.1), rest=(17, 26, 15)),
    "ring": dict(mcp=(14, 4, -87), spread=6.0, roll=-6.0, len=(44, 28, 23), r=(13.2, 12.0, 11.0, 9.7), rest=(19, 27, 15)),
    "little": dict(mcp=(32, -2, -78), spread=14.0, roll=-13.0, len=(35, 21, 20), r=(12.0, 10.8, 9.9, 8.8), rest=(21, 28, 16)),
}
# the thumb: joint positions, radii, and the way it curls (across the palm)
THUMB = dict(p=((-17, -9, -16), (-45, -17, -54), (-61, -22.5, -83.5), (-70.5, -26, -108)),
             r=(17.5, 15.4, 14.2, 12.2), curl=(0.74, -0.62, -0.26))

CUFF_Z = 66.0          # the glove's cuff ends this far behind the wrist


def finger_axes(name):
    """The finger's own frame at the knuckle: forward (rest, before curling), back, side."""
    d = F[name]
    a = math.radians(d["spread"])
    fwd = np.array([math.sin(a), 0.0, -math.cos(a)])
    ro = math.radians(d["roll"])
    up = np.array([-math.sin(ro), math.cos(ro), 0.0])       # curling goes towards -up
    up = _n(up - fwd * (up @ fwd))
    side = np.cross(fwd, up)                                 # + to the little finger
    return fwd, up, side


def finger_points(name, curl=None):
    """The four joint positions (m) for the given curl angles (deg), and the bone directions."""
    d = F[name]
    fwd, up, _ = finger_axes(name)
    c = d["rest"] if curl is None else curl
    p = np.array(d["mcp"], float) * MM
    pts = [p]
    dirs = []
    ang = 0.0
    for i in range(3):
        ang += math.radians(c[i])
        v = math.cos(ang) * fwd - math.sin(ang) * up
        p = p + v * d["len"][i] * MM
        pts.append(p)
        dirs.append(v)
    return pts, dirs


def thumb_points():
    pts = [np.array(q, float) * MM for q in THUMB["p"]]
    dirs = [_n(pts[i + 1] - pts[i]) for i in range(3)]
    return pts, dirs


def thumb_back(v):
    """The back (nail side) of the thumb for a bone pointing along v."""
    c = _n(THUMB["curl"])
    return -_n(c - v * (c @ v))


# --- bones ---------------------------------------------------------------------------------------
# name -> (head, tail, parent, back direction). Every finger joint also has a helper ("_h") that
# turns half as far as the joint: skin on the joint follows it, so a bent finger keeps its girth.

def bones():
    b = {}
    b["forearm"] = (np.array([0, 0, 0.24]), np.array([0, 0, 0.0]), None, np.array([0, 1.0, 0]))
    b["hand"] = (np.array([0, 0, 0.0]), np.array([-0.004, 0.004, -0.06]), "forearm", np.array([0, 1.0, 0]))
    for f in FINGERS:
        pts, dirs = finger_points(f)
        _, up, side = finger_axes(f)
        parent = "hand"
        for i in range(3):
            back = np.cross(side, dirs[i])
            n = "%s_%d" % (f, i + 1)
            b[n + "h"] = (pts[i], pts[i] + dirs[i] * 0.012, parent, back)
            b[n] = (pts[i], pts[i + 1], parent, back)
            parent = n
    pts, dirs = thumb_points()
    parent = "hand"
    for i in range(3):
        n = "thumb_%d" % (i + 1)
        back = thumb_back(dirs[i])
        b[n + "h"] = (pts[i], pts[i] + dirs[i] * 0.012, parent, back)
        b[n] = (pts[i], pts[i + 1], parent, back)
        parent = n
    return b


# --- where a point of the glove sits ------------------------------------------------------------

def chain(f):
    """Joint positions, bone directions, sides (curl axes) and radii of a finger or the thumb."""
    if f == "thumb":
        pts, dirs = thumb_points()
        backs = [thumb_back(v) for v in dirs]
        sides = [np.cross(dirs[i], backs[i]) for i in range(3)]
        return pts, dirs, sides, [x * MM for x in THUMB["r"]]
    pts, dirs = finger_points(f)
    _, _, side = finger_axes(f)
    return pts, dirs, [side] * 3, [x * MM for x in F[f]["r"]]


def along(P, f):
    """For points P (n,3): distance to the finger's surface, s (m along the finger from its first
    joint, negative behind it) and phi (angle round it: 0 = middle of the back, + to the side)."""
    pts, dirs, sides, rad = chain(f)
    n = len(P)
    best = np.full(n, 1e9)
    s = np.zeros(n)
    phi = np.zeros(n)
    s0 = 0.0
    for i in range(3):
        L = np.linalg.norm(pts[i + 1] - pts[i])
        q = P - pts[i]
        t = q @ dirs[i]
        lo = -1e9 if i == 0 else 0.0
        hi = 1e9 if i == 2 else L
        tc = np.clip(t, lo, hi)
        tr = np.clip(t, 0.0, L)
        foot = tr[:, None] * dirs[i]
        v = q - foot
        d = np.linalg.norm(v, axis=1) - (rad[i] + (rad[i + 1] - rad[i]) * tr / L)
        back = np.cross(sides[i], dirs[i])
        ph = np.arctan2(q @ sides[i], q @ back)
        m = d < best
        best[m] = d[m]
        s[m] = (s0 + tc)[m]
        phi[m] = ph[m]
        s0 += L
    return best, s, phi


def joints_at(f):
    """Where the joints sit along s."""
    pts, _, _, _ = chain(f)
    L = [np.linalg.norm(pts[i + 1] - pts[i]) for i in range(3)]
    return [0.0, L[0], L[0] + L[1], L[0] + L[1] + L[2]]


def ss(a, b, x):
    t = np.clip((x - a) / (b - a), 0.0, 1.0)
    return t * t * (3 - 2 * t)


ALL = FINGERS + ["thumb"]


def weights(P):
    """Bone weights for points P: dict name -> (n,) array, summing to 1."""
    n = len(P)
    D = np.zeros((n, 5))
    S = np.zeros((n, 5))
    for k, f in enumerate(ALL):
        D[:, k], S[:, k], _ = along(P, f)
    # which finger a point belongs to, softly where two of them meet in the web
    m = np.exp(-(D - D.min(axis=1, keepdims=True)) / 0.0032)
    m /= m.sum(axis=1, keepdims=True)
    out = {}

    def put(name, w):
        out[name] = out.get(name, 0.0) + w

    hand = np.zeros(n)
    for k, f in enumerate(ALL):
        js = joints_at(f)
        s = S[:, k]
        # half-widths of the bend at each joint
        hw = [0.0125, 0.0092, 0.0078] if f != "thumb" else [0.018, 0.011, 0.0095]
        shift = [0.004, 0.0, 0.0] if f != "thumb" else [0.004, 0.0, 0.0]
        # the share of the skin that has left the palm for the finger. Far from the finger's own
        # surface (the middle of the palm or the back) nothing moves with it.
        near = ss(0.016, 0.004, D[:, k]) if f != "thumb" else ss(0.02, 0.004, D[:, k])
        prev = np.ones(n)
        for i in range(3):
            c = js[i] + shift[i]
            # parent -> helper -> child: two ramps, the helper has everything at the joint itself
            a = ss(c - hw[i], c, s)
            b = ss(c, c + hw[i], s)
            if i == 0:
                a = a * near
                b = b * near
            helper = prev * a * (1 - b)
            keep = prev * (1 - a)
            nxt = prev * a * b
            if i == 0:
                hand += m[:, k] * keep
            else:
                put("%s_%d" % (f, i), m[:, k] * keep)
            put("%s_%dh" % (f, i + 1), m[:, k] * helper)
            prev = nxt
        put("%s_3" % f, m[:, k] * prev)
    # the wrist: the cuff goes with the forearm
    fore = ss(-0.006, 0.022, P[:, 2])
    for key in list(out):
        out[key] = out[key] * (1 - fore)
    out["hand"] = hand * (1 - fore)
    out["forearm"] = hand * fore
    tot = sum(out.values())
    return {key: v / tot for key, v in out.items()}


# --- poses (for checking the rig in Blender; the game has its own table in scripts/fp_hand.gd) ----

POSES = {
    "rest": {},
    "open": dict(index=(4, 8, 4), middle=(3, 7, 4), ring=(5, 9, 5), little=(8, 12, 6), thumb=(-8, -6, -4)),
    "fist": dict(index=(72, 92, 52), middle=(76, 96, 54), ring=(78, 98, 54), little=(80, 96, 52), thumb=(26, 34, 48)),
}


def rot(axis, a):
    axis = _n(axis)
    K = np.array([[0, -axis[2], axis[1]], [axis[2], 0, -axis[0]], [-axis[1], axis[0], 0]])
    return np.eye(3) + math.sin(a) * K + (1 - math.cos(a)) * (K @ K)


def pose_mats(pose):
    """Bone transforms (4x4, rest space -> posed space) for a pose given as total curl angles."""
    B = bones()
    M = {}
    for name in B:
        head, tail, parent, back = B[name]
        Mp = M[parent] if parent else np.eye(4)
        ang = 0.0
        axis = np.array([1.0, 0, 0])
        base = name.rstrip("h") if name not in ("forearm", "hand") else name
        half = name.endswith("h") and name not in ("forearm", "hand")
        if "_" in base:
            f, i = base.split("_")
            i = int(i) - 1
            if f in pose:
                rest = (0, 0, 0) if f == "thumb" else F[f]["rest"]
                ang = math.radians(pose[f][i] - rest[i])
            _, dirs, sides, _ = chain(f)
            axis = sides[i]
            if half:
                ang *= 0.5
        R = rot(axis, -ang)
        T = np.eye(4)
        T[:3, :3] = R
        T[:3, 3] = head - R @ head
        M[name] = Mp @ T
    return M


def skin(P, W, M):
    out = np.zeros_like(P)
    H = np.concatenate([P, np.ones((len(P), 1))], axis=1)
    for name, w in W.items():
        out += w[:, None] * (H @ M[name].T)[:, :3]
    return out
