# The roe deer's body as one smooth surface (see sdf.py): a deep chest and a tucked-up belly, shoulder
# blades and haunches under the skin, a slender neck, a short wedge of a head with lids round the eyes,
# and legs with their joints, tendons and dew claws where they belong.
#
#   python3 tools/blender/deer_shape.py OUT.npz
#
# deer.py (Blender) reads the result, paints it, rigs it and exports the GLB.

import os
import sys
import time

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from deer_def import EYE, EYE_IN, EYE_R, FX, HEAD_K, HX, head_basis, hp  # noqa: E402
from sdf import Cone, Ell, Field, rot_x  # noqa: E402

VOX = 0.0028
LO = (-0.18, -0.004, -0.82)
HI = (0.18, 1.12, 0.52)


def build(f):
    # the trunk: a deep ribcage, the brisket between the forelegs, the belly drawn up to the flank, the
    # croup a little higher than the withers
    f.add(Ell([0, 0.612, -0.175], [0.122, 0.158, 0.215]), k=0.05)
    f.add(Ell([0, 0.690, -0.262], [0.078, 0.096, 0.130]), k=0.06)            # withers
    f.add(Ell([0, 0.600, -0.325], [0.078, 0.104, 0.084]), k=0.08)            # brisket
    f.add(Ell([0, 0.634, 0.010], [0.121, 0.140, 0.200]), k=0.09)             # the barrel
    f.add(Ell([0, 0.672, 0.150], [0.104, 0.108, 0.160]), k=0.08)             # loin and flank
    f.add(Ell([0, 0.692, 0.280], [0.112, 0.124, 0.145]), k=0.07)             # pelvis and croup
    f.add(Ell([0, 0.655, 0.375], [0.096, 0.116, 0.080]), k=0.05)             # the round rump
    f.add(Cone([0, 0.742, -0.270], [0, 0.768, 0.290], 0.038, 0.044), k=0.07)  # the line of the back
    # shoulder blade, upper arm and the muscle behind it, a little proud of the ribs
    f.add(Ell([0.076, 0.655, -0.250], [0.038, 0.128, 0.080], rot_x(-0.35)), k=0.055, mirror=True)
    f.add(Cone([0.070, 0.606, -0.300], [0.078, 0.498, -0.256], 0.050, 0.037), k=0.050, mirror=True)
    f.add(Ell([0.080, 0.548, -0.222], [0.033, 0.078, 0.050]), k=0.040, mirror=True)
    # the thigh: the big muscle, the one in front of it over the knee, the two at the back
    f.add(Ell([0.066, 0.585, 0.318], [0.062, 0.178, 0.108], rot_x(0.28)), k=0.050, mirror=True)
    f.add(Ell([0.076, 0.560, 0.236], [0.044, 0.108, 0.066], rot_x(-0.2)), k=0.045, mirror=True)
    f.add(Ell([0.062, 0.560, 0.380], [0.044, 0.126, 0.056], rot_x(0.2)), k=0.035, mirror=True)
    f.add(Ell([0, 0.716, 0.448], [0.020, 0.034, 0.018], rot_x(-0.5)), k=0.015)  # a stub of a tail

    # the neck: deeper than wide, broad where it leaves the shoulders, slim under the jaw
    f.add(Cone([0, 0.655, -0.318], [0, 0.805, -0.450], 0.090, 0.058, sx=0.76), k=0.08)
    f.add(Cone([0, 0.805, -0.450], [0, 0.945, -0.540], 0.058, 0.048, sx=0.86), k=0.04)
    f.add(Ell([0, 0.682, -0.392], [0.056, 0.112, 0.060], rot_x(0.6)), k=0.070)
    f.add(Cone([0, 0.765, -0.320], [0, 0.945, -0.505], 0.032, 0.028), k=0.055)

    # the head, in its own frame: a short wedge, broad across the eyes, a small soft muzzle
    B = head_basis()
    K = HEAD_K

    def hell(x, v, u, r, tilt=0.0):
        return Ell(hp(x, v, u), np.array(r) * K, B @ rot_x(tilt))

    f.add(hell(0, 0.012, 0.034, [0.0465, 0.0480, 0.0560]), k=0.030)
    f.add(hell(0, -0.014, 0.022, [0.0400, 0.0455, 0.0500]), k=0.030)                   # jaw and cheeks
    f.add(Cone(hp(0, 0.009, 0.070), hp(0, -0.012, 0.150), 0.0385 * K, 0.0225 * K, sx=0.98), k=0.030)
    f.add(Cone(hp(0, -0.028, 0.035), hp(0, -0.035, 0.134), 0.0290 * K, 0.0145 * K, sx=0.9), k=0.020)
    f.add(hell(0, -0.0200, 0.1530, [0.0182, 0.0180, 0.0185]), k=0.020)                 # muzzle
    f.add(hell(0.0085, -0.0268, 0.1510, [0.0102, 0.0100, 0.0160]), k=0.010, mirror=True)  # the full upper lip
    f.add(hell(0, -0.0150, 0.1665, [0.0140, 0.0102, 0.0066]), k=0.007)                  # the nose
    f.add(hell(0, -0.0395, 0.1450, [0.0135, 0.0098, 0.0185]), k=0.010)                  # chin
    f.add(hell(0.0325, 0.0350, -0.0095, [0.0110, 0.0080, 0.0105]), k=0.018, mirror=True)  # the root of the ear
    f.add(hell(0.0210, 0.0440, 0.0340, [0.0130, 0.0120, 0.0130]), k=0.014, mirror=True)  # where antlers grow
    # the eyes: brow and cheekbone, a rim of lids, and the almond the eyeball looks out of
    ev, eu = EYE
    at = hp(0, ev, eu)
    ex = f.side_at(at[1], at[2]) - EYE_IN * K
    f.eye = np.array([ex / K, ev, eu])
    c = np.array([ex, at[1], at[2]])
    R = EYE_R * K
    f.add(Ell(c + B @ np.array([0.0006, 0.0009, 0.0]), np.array([1.12, 1.16, 1.30]) * R, B @ rot_x(0.10)), k=0.010, mirror=True)
    f.cut(Ell(c + B @ np.array([0.0078, -0.0006, 0.0010]), np.array([1.00, 0.80, 1.13]) * R, B @ rot_x(0.14)), k=0.0035, mirror=True)
    f.cut(hell(ex / K + 0.0015, -0.0030, eu + 0.0300, [0.0030, 0.0042, 0.0080], tilt=0.4), k=0.005, mirror=True)   # the scent gland
    f.cut(hell(0.0094, -0.0150, 0.1730, [0.0034, 0.0038, 0.0052], tilt=0.5), k=0.0028, mirror=True)      # nostrils
    f.cut(Cone(hp(0.0175, -0.0330, 0.112), hp(0.0060, -0.0322, 0.1680), 0.0014, 0.0012), k=0.0020, mirror=True)  # mouth

    # the forelegs: forearm, knee, cannon with the tendon behind it, fetlock, pastern
    f.add(Ell([FX + 0.002, 0.480, -0.226], [0.0250, 0.0310, 0.0270]), k=0.020, mirror=True)           # elbow
    f.add(Cone([FX + 0.002, 0.488, -0.262], [FX, 0.302, -0.262], 0.0375, 0.0176, sx=0.88), k=0.035, mirror=True)
    f.add(Ell([FX + 0.004, 0.424, -0.276], [0.0200, 0.0640, 0.0195]), k=0.024, mirror=True)
    f.add(Ell([FX, 0.286, -0.263], [0.0178, 0.0290, 0.0202]), k=0.014, mirror=True)                   # knee
    f.add(Cone([FX, 0.270, -0.264], [FX, 0.086, -0.262], 0.0128, 0.0116, sx=0.88), k=0.014, mirror=True)
    f.add(Cone([FX, 0.276, -0.2515], [FX, 0.086, -0.2505], 0.0076, 0.0072), k=0.006, mirror=True)       # tendon
    f.add(Ell([FX, 0.075, -0.257], [0.0146, 0.0200, 0.0184]), k=0.010, mirror=True)                   # fetlock
    f.add(Cone([FX, 0.070, -0.259], [FX, 0.036, -0.275], 0.0126, 0.0134), k=0.008, mirror=True)
    # the hind legs: down to the hock with the heel tendon standing off behind, a longer cannon
    f.add(Cone([HX - 0.002, 0.512, 0.278], [HX, 0.356, 0.392], 0.0500, 0.0204, sx=0.84), k=0.040, mirror=True)
    f.add(Cone([HX - 0.002, 0.468, 0.372], [HX, 0.372, 0.4175], 0.0150, 0.0096), k=0.018, mirror=True)
    f.add(Ell([HX, 0.346, 0.399], [0.0168, 0.0300, 0.0225]), k=0.014, mirror=True)                    # hock
    f.add(Ell([HX, 0.366, 0.4185], [0.0110, 0.0190, 0.0130], rot_x(0.2)), k=0.009, mirror=True)
    f.add(Cone([HX, 0.332, 0.400], [HX, 0.088, 0.374], 0.0146, 0.0121, sx=0.88), k=0.014, mirror=True)
    f.add(Cone([HX, 0.336, 0.4145], [HX, 0.088, 0.3860], 0.0082, 0.0074), k=0.007, mirror=True)
    f.add(Ell([HX + 0.0120, 0.236, 0.390], [0.0070, 0.0220, 0.0110]), k=0.007, mirror=True)           # scent tuft
    f.add(Ell([HX, 0.077, 0.377], [0.0146, 0.0200, 0.0184]), k=0.010, mirror=True)
    f.add(Cone([HX, 0.072, 0.376], [HX, 0.036, 0.361], 0.0126, 0.0134), k=0.008, mirror=True)
    for dx in (-0.0098, 0.0098):                                                                       # dew claws
        f.add(Ell([FX + dx, 0.057, -0.2375], [0.0056, 0.0092, 0.0068], rot_x(0.4)), k=0.004, mirror=True)
        f.add(Ell([HX + dx, 0.059, 0.3965], [0.0056, 0.0092, 0.0068], rot_x(0.4)), k=0.004, mirror=True)


def main():
    out = sys.argv[1] if len(sys.argv) > 1 else "deer_shape.npz"
    t0 = time.time()
    f = Field(LO, HI, VOX)
    build(f)
    v, fc = f.mesh()
    np.savez_compressed(out, verts=v, faces=fc, eye=f.eye)
    print("wrote %s, %.1f s" % (out, time.time() - t0))


if __name__ == "__main__":
    main()
