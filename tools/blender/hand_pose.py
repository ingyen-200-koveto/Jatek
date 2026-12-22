# Works out how the fingers close round things: for a bar of a given thickness lying across the
# palm it curls each finger until it touches, without going into the bar, the palm or itself.
# Writes the poses the game uses to scripts/fp_poses.gd.
#
#   python3 tools/blender/hand_pose.py scripts/fp_poses.gd

import math
import os
import sys

import numpy as np
from scipy.optimize import minimize

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import hand_def as H  # noqa: E402

MM = 0.001
# the flesh a finger must stay out of: capsules through the palm (mm)
PALM = [((-13, 1, -6), (-26, 1.5, -84), 13.6), ((-4, 3, -6), (-6, 4.5, -88), 14.2), ((7, 2, -6), (14, 2.5, -83), 13.4),
        ((16, -1, -6), (30.5, -2.5, -74), 12.6), ((-27, -11, -20), (-30, -11, -58), 12.0), ((28, -10, -12), (28, -10, -58), 10.5)]


def seg_seg(p1, q1, p2, q2):
    """Shortest distance between two segments, and where along each."""
    d1, d2, r = q1 - p1, q2 - p2, p1 - p2
    a, e, f = d1 @ d1, d2 @ d2, d2 @ r
    c, b = d1 @ r, d1 @ d2
    den = a * e - b * b
    s = np.clip((b * f - c * e) / den, 0, 1) if den > 1e-14 else 0.0
    t = (b * s + f) / e
    if t < 0:
        t, s = 0.0, np.clip(-c / a, 0, 1)
    elif t > 1:
        t, s = 1.0, np.clip((b - c) / a, 0, 1)
    return np.linalg.norm(p1 + d1 * s - p2 - d2 * t), s, t


def finger(name, ang):
    return H.finger_points(name, ang)[0]


def thumb_pts(rv, c2, c3):
    """Thumb joints for a base rotation vector (rad, model space) and curls of the other two (deg)."""
    pts, dirs = H.thumb_points()
    L = [np.linalg.norm(pts[i + 1] - pts[i]) for i in range(3)]
    ang = np.linalg.norm(rv)
    R = H.rot(rv, ang) if ang > 1e-9 else np.eye(3)
    out = [pts[0]]
    M = R
    p = pts[0]
    for i in range(3):
        if i > 0:
            side = np.cross(dirs[i], H.thumb_back(dirs[i]))
            M = M @ H.rot(side, -math.radians((c2, c3)[i - 1]))
        p = p + M @ dirs[i] * L[i]
        out.append(p)
    return out


def close(bar_p, bar_d, r, thumb="wrap", squash=2.2):
    """Finger curls round a bar through bar_p along bar_d (mm, hand space), radius r (mm)."""
    bar_d = H._n(bar_d)
    A = (np.asarray(bar_p, float) - bar_d * 90) * MM
    B = (np.asarray(bar_p, float) + bar_d * 90) * MM
    pose = {}
    pts_all = {}
    for name in H.FINGERS:
        rad = np.array(H.F[name]["r"]) * MM

        def cost(q):
            p = finger(name, q)
            c = 0.0
            for i in range(3):
                d, s, _ = seg_seg(p[i], p[i + 1], A, B)
                rr = rad[i] + (rad[i + 1] - rad[i]) * s
                gap = (d - rr - (r - squash) * MM) / MM
                w = (0.6, 1.0, 1.0)[i]
                c += w * (gap * gap if gap > 0 else 9.0 * gap * gap)
                for a, b, pr in PALM:
                    if i == 0:
                        continue
                    d2, s2, _ = seg_seg(p[i], p[i + 1], np.array(a) * MM, np.array(b) * MM)
                    g2 = (d2 - (rad[i] + (rad[i + 1] - rad[i]) * s2) - (pr - 1.5) * MM) / MM
                    if g2 < 0:
                        c += 5.0 * g2 * g2
            # joints move together: the last one bends about half as far as the middle one
            c += 0.012 * (q[2] - 0.55 * q[1]) ** 2 + 0.0015 * (q[0] - 55) ** 2
            lo, hi = (0, 5, 2), (92, 108, 72)
            for i in range(3):
                c += 0.5 * max(0, lo[i] - q[i]) ** 2 + 0.5 * max(0, q[i] - hi[i]) ** 2
            return c

        best = None
        for q0 in [(40, 60, 35), (70, 85, 45), (25, 95, 55), (60, 40, 20)]:
            s = minimize(cost, q0, method="Nelder-Mead", options=dict(maxiter=700, xatol=0.05, fatol=1e-3))
            if best is None or s.fun < best.fun:
                best = s
        pose[name] = [float(v) for v in best.x]
        pts_all[name] = finger(name, best.x)
    # the thumb: over the first two fingers (wrap), or lying along the bar (along)
    rad = np.array(H.THUMB["r"]) * MM
    if thumb == "wrap":
        i1, m1 = pts_all["index"], pts_all["middle"]
        # rests on the outside of the forefinger's and middle finger's middle bones
        aim = (i1[1] * 0.35 + i1[2] * 0.65) * 0.55 + (m1[1] * 0.3 + m1[2] * 0.7) * 0.45
    else:
        aim = (np.asarray(bar_p, float) + H._n(bar_d) * thumb) * MM

    def tcost(q):
        p = thumb_pts(q[:3], q[3], q[4])
        c = 0.0
        for i in range(3):
            for name in H.FINGERS[:3]:
                fr = np.array(H.F[name]["r"]) * MM
                for j in range(3):
                    d, s, t = seg_seg(p[i], p[i + 1], pts_all[name][j], pts_all[name][j + 1])
                    g = (d - (rad[i] + (rad[i + 1] - rad[i]) * s) - (fr[j] + (fr[j + 1] - fr[j]) * t) + 1.2 * MM) / MM
                    if g < 0:
                        c += 2.0 * g * g * (0.15 if i == 0 else 1.0)
            d, s, _ = seg_seg(p[i], p[i + 1], A, B)
            g = (d - (rad[i] + (rad[i + 1] - rad[i]) * s) - (r - 1.0) * MM) / MM
            if g < 0:
                c += 3.0 * g * g
        tip = (p[3] - aim) / MM
        want = rad[3] / MM + (12.0 if thumb == "wrap" else r)
        gap = np.linalg.norm(tip) - want
        c += (0.5 if thumb == "wrap" else 1.2) * gap * gap * (1.0 if gap > 0 else 0.3)
        c += 14.0 * (q[0] ** 2 + q[1] ** 2 + 2.0 * q[2] ** 2)
        c += 0.004 * (q[3] - 25) ** 2 + 0.004 * (q[4] - 30) ** 2
        for v, lo, hi in [(q[3], -5, 70), (q[4], -10, 80)]:
            c += 0.5 * max(0, lo - v) ** 2 + 0.5 * max(0, v - hi) ** 2
        for v in q[:3]:
            c += 400 * max(0, abs(v) - 0.95) ** 2
        return c

    best = None
    for q0 in [(0, 0, 0, 20, 30), (0.4, 0.3, 0, 30, 40), (-0.4, 0.3, 0, 30, 40), (0.3, -0.5, 0.2, 20, 30), (-0.3, -0.4, 0.3, 30, 30)]:
        s = minimize(tcost, q0, method="Nelder-Mead", options=dict(maxiter=2500, maxfev=2500, xatol=1e-3, fatol=1e-3))
        if best is None or s.fun < best.fun:
            best = s
    pose["thumb"] = [float(v) for v in best.x]
    return pose


def rotvecs(pose):
    """Pose -> rotation vectors (model space, radians) for every finger bone, helpers at half."""
    out = {}
    for name in H.FINGERS:
        if name not in pose:
            continue
        _, _, side = H.finger_axes(name)
        for i in range(3):
            a = -math.radians(pose[name][i] - H.F[name]["rest"][i])
            out["%s_%d" % (name, i + 1)] = side * a
    if "thumb" in pose:
        q = pose["thumb"]
        _, dirs = H.thumb_points()
        out["thumb_1"] = np.array(q[:3])
        for i in (1, 2):
            side = np.cross(dirs[i], H.thumb_back(dirs[i]))
            out["thumb_%d" % (i + 1)] = side * -math.radians(q[2 + i])
    return out


def main():
    # bar position and direction in the hand (mm). Across: the bucket's handle sits in the crook of
    # the fingers. Slanting: a tool's shaft runs from the heel of the hand to the forefinger.
    cross = (np.array([2.0, -25.5, -98.0]), np.array([1.0, -0.03, 0.12]))
    slant = (np.array([0.0, -27.0, -84.0]), np.array([-0.80, 0.02, -0.60]))
    P = {
        # thin wire, wooden sleeve, cane
        "wire": dict(close(*cross, 4.5), bar=cross),
        "wood": dict(close(cross[0] + [0, -5.5, 0], cross[1], 12.0), bar=(cross[0] + [0, -5.5, 0], cross[1])),
        "neck": dict(close(cross[0] + [0, -12.0, 5.0], cross[1], 22.0), bar=(cross[0] + [0, -12.0, 5.0], cross[1])),
        "tool": dict(close(slant[0], slant[1], 13.0, thumb=62.0), bar=slant),
    }
    # the way you hold a long spoon or barbecue tongs out in front of you: the shaft runs from the
    # heel of the hand out past the forefinger, which lies along it with the thumb
    a = math.radians(44)
    rod = (np.array([1.0, -27.0, -78.0]), np.array([-math.sin(a), 0.02, -math.cos(a)]))
    P["rod"] = dict(close(rod[0], rod[1], 13.0, thumb=57.0), bar=rod)
    P["tongs"] = dict(close(rod[0] + [0, -4.0, 0], rod[1], 18.0, thumb=55.0), bar=(rod[0] + [0, -4.0, 0], rod[1]))
    # an open palm that cups a snail a little; fingers ready to take one; a relaxed hand
    P["palm"] = dict(index=[13, 16, 9], middle=[16, 19, 10], ring=[21, 23, 12], little=[27, 27, 14], thumb=[0.10, -0.25, 0.10, 4, 6])
    P["reach"] = dict(index=[34, 30, 16], middle=[38, 36, 20], ring=[46, 48, 26], little=[52, 54, 30], thumb=[0.30, 0.20, 0.10, 16, 18])
    P["pinch"] = dict(index=[52, 44, 24], middle=[54, 50, 28], ring=[58, 66, 38], little=[62, 72, 40], thumb=[0.45, 0.35, 0.10, 24, 26])
    P["rest"] = dict(index=[20, 28, 16], middle=[24, 32, 18], ring=[28, 35, 19], little=[32, 37, 20], thumb=[0.06, 0.02, 0.0, 8, 10])
    lines = ["class_name FpPoses", "extends RefCounted",
             "## Finger poses for the gloved hands, worked out by tools/blender/hand_pose.py.",
             "## Rotation vectors (radians) about each joint, in the hand's own rest space.", ""]
    lines.append("const POSES := {")
    for k, p in P.items():
        rv = rotvecs(p)
        row = ", ".join('"%s": Vector3(%.4f, %.4f, %.4f)' % ((b,) + tuple(v)) for b, v in rv.items())
        lines.append('\t"%s": {%s},' % (k, row))
        print(k, {n: [round(x, 2) for x in p[n]] for n in p if n != "bar"})
    lines.append("}")
    lines.append("")
    lines.append("## Where the bar runs through the closed hand: [point, direction], metres, right hand.")
    lines.append("const BARS := {")
    for k, p in P.items():
        if "bar" in p:
            c, dr = p["bar"]
            dr = H._n(dr)
            lines.append('\t"%s": [Vector3(%.4f, %.4f, %.4f), Vector3(%.4f, %.4f, %.4f)],' % ((k,) + tuple(np.asarray(c) * MM) + tuple(dr)))
    lines.append("}")
    open(sys.argv[1], "w").write("\n".join(lines) + "\n")


if __name__ == "__main__":
    main()
