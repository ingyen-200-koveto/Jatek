"""Csigaszedő: surveys the valley of grandad's map (tools/terkep.py) and works out the land for the game.

  python3 tools/volgy.py [preview.png]

Writes assets/maps/volgy.bin (arrays, zlib) and assets/maps/volgy.json (what is where in it, the places,
roads and buildings). scripts/world_valley.gd reads both.

Places are given in the drawing's millimetres, x to the right (east) and y down (south); one of them is
0.2 m on the ground, and our own yard's middle, (890, 815) on the drawing, is the world's origin.
World: x east, z south, y up, metres.
"""
import json
import math
import os
import sys
import time
import zlib

import numpy as np
from PIL import Image, ImageDraw
from scipy.interpolate import PchipInterpolator, RBFInterpolator
from scipy.ndimage import distance_transform_edt, gaussian_filter, gaussian_filter1d, label, zoom
from scipy.spatial import cKDTree

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
K, MX, MY = 0.2, 890.0, 815.0
X0, Z0, NX, NZ, ST = -184.0, -164.0, 705, 769, 0.5          # 352 x 384 m, every half metre
PLAY = (-168.0, -152.0, 152.0, 187.0)                        # where one can walk: x0, z0, x1, z1
NORTH = (28.0, 17.4)                                         # the old half on grandad's first sheet: where its land and its paths ended
WATER = -1.60                                                # the marsh
LAKE = -1.25                                                 # and the lake
rng = np.random.default_rng(87)
T0 = time.time()


def P(x, y):
    return (x - MX) * K, (y - MY) * K


def W(pts):
    return np.array([P(*p) for p in pts], float)


def D(*pts):
    """The other way round, for what was surveyed on the ground: metres to the drawing's millimetres."""
    return [(x / K + MX, z / K + MY) for x, z in pts]


xs = X0 + np.arange(NX) * ST
zs = Z0 + np.arange(NZ) * ST
X, Z = np.meshgrid(xs, zs)
G = np.stack([X.ravel(), Z.ravel()], 1)


# ------------------------------------------------------------------ tools

def smooth(a, b, x):
    t = np.clip((np.asarray(x, float) - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


_GRAD = {}


def perlin(x, z, seed):
    """Gradient noise, about -0.7..0.7, features one unit apart."""
    if seed not in _GRAD:
        a = np.random.default_rng(seed).uniform(0, 2 * np.pi, (256, 256))
        _GRAD[seed] = np.cos(a), np.sin(a)
    gx, gz = _GRAD[seed]
    i, j = np.floor(x).astype(int), np.floor(z).astype(int)
    f, g = x - i, z - j
    u, v = f * f * f * (f * (f * 6 - 15) + 10), g * g * g * (g * (g * 6 - 15) + 10)

    def dot(di, dj):
        p, q = (i + di) & 255, (j + dj) & 255
        return gx[q, p] * (f - di) + gz[q, p] * (g - dj)
    n0 = dot(0, 0) * (1 - u) + dot(1, 0) * u
    n1 = dot(0, 1) * (1 - u) + dot(1, 1) * u
    return (n0 * (1 - v) + n1 * v) * 1.5


def fbm(freq, octaves, seed, x=None, z=None):
    x = X if x is None else x
    z = Z if z is None else z
    c, s = math.cos(0.6), math.sin(0.6)
    out, amp, tot = 0.0, 1.0, 0.0
    for o in range(octaves):
        out = out + amp * perlin((c * x - s * z) * freq + 37.1 * o, (s * x + c * z) * freq + 11.7 * o, seed + o)
        tot += amp
        amp *= 0.5
        freq *= 2.0
    return out / tot * 1.25


def spline(P_, step=0.25):
    """A smooth line through points, sampled evenly; also the distance along it."""
    P_ = np.asarray(P_, float)
    q = np.vstack([2 * P_[0] - P_[1], P_, 2 * P_[-1] - P_[-2]])
    out = []
    for i in range(len(P_) - 1):
        a, b, c, d = q[i:i + 4]
        t = np.linspace(0, 1, 80, endpoint=False)[:, None]
        out.append(0.5 * ((2 * b) + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t ** 2 + (3 * b - a - 3 * c + d) * t ** 3))
    out = np.vstack(out + [P_[-1:]])
    s = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(out, axis=0), axis=1))])
    n = max(2, int(round(s[-1] / step)) + 1)
    e = np.linspace(0, s[-1], n)
    return np.stack([np.interp(e, s, out[:, k]) for k in range(out.shape[1])], 1), e


class Line:
    """A road or a brook: its points, the way along it, and how far any place is from it."""

    def __init__(self, pts, step=0.25):
        self.p, self.s = spline(pts, step)
        d = np.gradient(self.p, axis=0)
        self.d = d / np.linalg.norm(d, axis=1, keepdims=True)
        self.tree = cKDTree(self.p)

    def near(self, q, far=60.0):
        """(distance, signed distance to its right, distance along it, index) for points q (n, 2)."""
        dist, i = self.tree.query(q, distance_upper_bound=far)
        i = np.minimum(i, len(self.p) - 1)
        v = q - self.p[i]
        d = self.d[i]
        lat = -v[:, 0] * d[:, 1] + v[:, 1] * d[:, 0]
        al = self.s[i] + v[:, 0] * d[:, 0] + v[:, 1] * d[:, 1]
        # past its ends it is only as near as its end
        return dist, lat, al, i

    def grid(self):
        d, lat, al, i = self.near(G)
        return d.reshape(X.shape), lat.reshape(X.shape), al.reshape(X.shape), i.reshape(X.shape)


def area(poly, grow=0.0):
    """Signed distance to a polygon's edge in metres on the grid: positive inside."""
    im = Image.new("L", (NX, NZ), 0)
    ImageDraw.Draw(im).polygon([((x - X0) / ST, (z - Z0) / ST) for x, z in poly], fill=1)
    a = np.asarray(im) > 0
    return (distance_transform_edt(a) - distance_transform_edt(~a)) * ST + grow


def at_grid(A, x, z):
    """Value of a grid at places, between its points."""
    u = np.clip((np.asarray(x, float) - X0) / ST, 0, NX - 1.001)
    v = np.clip((np.asarray(z, float) - Z0) / ST, 0, NZ - 1.001)
    i, j = u.astype(int), v.astype(int)
    f, g = u - i, v - j
    return (A[j, i] * (1 - f) + A[j, i + 1] * f) * (1 - g) + (A[j + 1, i] * (1 - f) + A[j + 1, i + 1] * f) * g


def ground(H, x, z):
    """The height on the terrain's own triangles (the same split as World.ground_y)."""
    u = np.clip((np.asarray(x, float) - X0) / ST, 0, NX - 1.001)
    v = np.clip((np.asarray(z, float) - Z0) / ST, 0, NZ - 1.001)
    i, j = u.astype(int), v.astype(int)
    f, g = u - i, v - j
    a, b, c, d = H[j, i], H[j, i + 1], H[j + 1, i], H[j + 1, i + 1]
    return np.where(f + g <= 1, a + (b - a) * f + (c - a) * g, d + (c - d) * (1 - f) + (b - d) * (1 - g))


# ------------------------------------------------------------------ what is where (drawing's millimetres)

GATE = (858.5, 765.0)                       # our yard's gate, on the north side
CROSSING = (858.0, 750.0)                   # where the three roads meet outside it
ROADS = {
    "ret": [CROSSING, (800, 752), (690, 758), (590, 742), (500, 716), (420, 700)],
    "falu": [CROSSING, (846, 722), (836, 680), (828, 610), (834, 540), (831, 494), (831, 466), (828, 438), (806, 418), (760, 402), (700, 394), (656, 384), (622, 352), (600, 322), (580, 290), (560, 260)],
    "rom": [(828, 438), (850, 428), (884, 420), (916, 414), (940, 404)],
    "lap": [CROSSING, (900, 750), (962, 740), (1050, 692), (1130, 642), (1192, 612)],
}
PATHS = {                                   # trodden ways grandad left off the map
    "csapas": [(560, 260), (505, 262), (452, 280), (415, 304), (352, 326), (290, 350), (252, 388), (238, 436), (232, 500), (226, 560), (236, 640), (296, 690), (360, 704), (420, 700)],
    "hegyi": [(940, 404), (1000, 384), (1080, 366), (1180, 360), (1290, 356), (1380, 348), (1462, 330), (1524, 304), (1566, 268), (1572, 226), (1548, 190)],
    "nadas": [(1600, 470), (1628, 440), (1636, 400), (1616, 356), (1574, 318), (1530, 302)],
    "kert": [(890, 862), (890, 884), (820, 890), (738, 876), (734, 800), (736, 757)],
}
BROOK = [(742, 20), (744, 60), (750, 130), (716, 200), (750, 282), (736, 352), (768, 414), (800, 450), (832, 466), (866, 473), (960, 486), (1060, 520), (1150, 516), (1230, 546), (1262, 562)]
BROOK_Y = [3.9, 3.4, 2.6, 1.9, 1.15, 0.45, -0.25, -0.62, -0.86, -0.98, -1.18, -1.36, -1.50, -1.58, -1.60]
WALK = [(1192, 612), (1240, 606), (1290, 578), (1340, 548), (1400, 540), (1452, 548), (1510, 536), (1560, 500), (1600, 470)]
DITCH = [(56, 524), (150, 500), (230, 506), (330, 480), (450, 486), (560, 512), (660, 506), (740, 488), (800, 462)]
WOOD = [(-60, -60), (1040, -60), (1046, 200), (1010, 300), (972, 352), (930, 372), (842, 372), (838, 404), (770, 420), (690, 428), (560, 424), (420, 420), (300, 426), (130, 416), (-60, 404)]
MARSH = [(1086, 440), (1180, 392), (1300, 372), (1480, 366), (1620, 384), (1720, 400), (1720, 700), (1600, 742), (1420, 748), (1250, 716), (1150, 668), (1090, 606), (1066, 540)]
POOLS = [(1262, 566, 66, 44), (1468, 470, 100, 46), (1572, 590, 70, 40), (1330, 470, 52, 34), (1420, 632, 58, 34), (1340, 646, 34, 22)]
GLADE = (415, 302, 132, 82)                 # the deer's clearing
RUIN = (902, 372)
FIELDS = {"buza": [(1014, 768), (1064, 738), (1120, 832), (1046, 868)], "napraforgo": [(1068, 734), (1114, 708), (1190, 794), (1124, 830)], "szantas": [(1120, 706), (1160, 684), (1252, 758), (1194, 790)],
          "ugar": [(604, 800), (668, 806), (650, 878), (572, 868)], "veteny": [(672, 806), (722, 812), (716, 868), (654, 872)]}
VINES = [(1376, 304), (1496, 272), (1540, 300), (1420, 336)]
# buildings: middle on the drawing, turn (radians, 0 = its front to the south), half width, half depth in metres
HOUSES = {
    "templom": (886, 672, 0.0, 9.0, 4.2),
    "bolt": (786, 676, math.pi / 2, 5.4, 3.4),
    "haz1": (772, 612, math.pi / 2 - 0.10, 5.2, 3.0),
    "haz2": (906, 604, -math.pi / 2 + 0.06, 5.2, 3.0),
    "haz3": (712, 640, math.pi / 2 + 0.25, 5.2, 3.0),
    "haz4": (976, 652, 0.18, 5.2, 3.0),
    "haz5": (986, 706, 0.42, 5.2, 3.0),
    "haz6": (724, 712, 0.02, 5.2, 3.0),
    "preshaz": (1560, 292, -0.35, 3.4, 2.4),
    "kilato": (1548, 172, 0.3, 1.9, 1.9),
}
PLACES = {"kut": (212, 636), "kazal1": (352, 566), "kazal2": (418, 590), "kazal3": (300, 598), "furgon": (470, 706), "les": (520, 330), "rom": RUIN, "suni": (118, 748),
          "hidfo_d": (831, 490), "hidfo_e": (831, 442), "ter": (832, 672), "kereszt": (668, 742), "kaptarak": (608, 640), "busz": (664, 726)}
PLACES = {k: P(*v) for k, v in PLACES.items()}
# where the buyer waits with his van when the pin is on that place: its middle on the drawing and its turn. In its
# own measures its front is towards +x, the table stands on its -z side and the team's car 7 m behind it. Last:
# how far the levelled ground reaches along it, from and to
VANS = {"szel": (470, 706, 0.0, -6.2, 7.8), "erdo": (858, 515, math.pi / 2, -10.0, 3.6), "mocsar": (1042.5, 668.5, -2.584, -10.0, 3.6)}

# the game fence along the wood and the herdsman's electric wire round the marsh; between them they
# part the valley into three: home with its meadow, the wood with the hill, the marsh
FENCES = {
    "vad": [[(44, 512), (100, 500), (150, 487), (200, 488), (226, 489)],
            [(242, 489), (290, 474), (330, 464), (390, 467), (450, 471), (505, 482), (560, 497), (610, 497), (660, 491), (700, 481), (740, 471), (765, 452), (792, 442), (821, 438)],
            [(837, 438), (850, 447), (866, 455), (910, 461), (960, 468), (1010, 485), (1060, 503), (1078, 508)]],
    "villany": [[(1078, 508), (1060, 528), (1054, 545), (1070, 592), (1092, 626), (1108.3, 647)],
                [(1115.7, 659), (1134, 667), (1157, 677), (1182, 691), (1215, 712), (1250, 732), (1340, 752), (1420, 765), (1510, 761), (1600, 757), (1662, 735)],
                [(1078, 508), (1068, 480), (1070, 440), (1104, 416), (1180, 378), (1240, 371), (1300, 364.5), (1380, 359.5), (1480, 354), (1560, 360), (1618, 373.3)],
                [(1628, 368.7), (1662, 360)]],
}
GATES = {"hid": [(821, 438), (837, 438)], "csapas": [(226, 489), (242, 489)], "lap": [(1108.3, 647), (1115.7, 659)], "nadas": [(1618, 373.3), (1628, 368.7)]}
PANEL = {"vad": 2.5, "villany": 4.0}        # from post to post
RAILS = [[(1006, 763), (1060, 731), (1112, 700), (1146, 681)], [(150, 585), (146, 630), (156, 676), (206, 704)]]      # old rail fences, 2.5 m a panel
# the picket fences round the front gardens, in the game's metres: the line, where along it the little gates
# are (metres from its start, None for none), and how much of it has fallen down
PICKETS = {
    "haz1": ([(-20.0, -45.9), (-16.9, -46.2), (-16.7, -36.1), (-20.9, -35.4)], 8.6, 0.0),
    "haz2": ([(0.0, -47.3), (-4.4, -47.1), (-4.0, -36.6), (0.4, -36.5)], None, 0.42),
    "haz3": ([(-37.5, -29.4), (-36.9, -26.5), (-26.6, -26.3), (-25.4, -32.6)], 9.2, 0.06),
    "haz4": ([(12.6, -28.7), (11.7, -26.9), (21.4, -25.2), (22.9, -29.6)], 5.2, 0.0),
    "haz5": ([(13.2, -22.7), (11.4, -21.6), (13.9, -16.1), (15.6, -16.8)], 3.4, 0.03),
    "haz6": ([(-38.6, -17.5), (-39.2, -15.6), (-30.9, -15.4), (-30.5, -17.4)], 6.0, 0.10),
}
# what else stands about: middle on the drawing, turn, how much room it needs (metres)
THINGS = {
    "lampa": [(944, 730, -0.35, 0.5), (872, 739, -0.6, 0.5), (816, 706, math.pi / 2, 0.5), (850, 640, -math.pi / 2, 0.5), (814, 590, math.pi / 2, 0.5), (819, 530, math.pi / 2, 0.5), (770, 765, math.pi, 0.5), (690, 744, 0.05, 0.5)],
    "kerekes": [(808, 644, 0.4, 1.2)],
    "pad": [(853, 704, -math.pi / 2, 0.8), (803, 654.5, math.pi / 2, 0.8)],
    "megallo": [(637, 737, 0.12, 2.0)],
    "utjelzo": [(874, 757, 0.0, 0.5), (846, 424, 0.0, 0.5), (398, 688, 0.0, 0.5), (1098, 640, 0.0, 0.5), (1600, 324, 0.0, 0.5)],
    "madarijeszto": [(690, 838, 0.5, 0.45), (1062, 792, -0.6, 0.45)],
    "kaptar": [(598, 647, 0.45, 0.6), (604, 644, 0.40, 0.6), (610, 641, 0.48, 0.6), (616, 638, 0.42, 0.6), (622, 635, 0.50, 0.6)],
    "nadkup": [(1046, 626, 0.3, 0.9), (1058, 618, 1.9, 0.9), (1035, 632, 4.0, 0.9), (1290, 700, 2.2, 0.9), (1522, 690, 1.0, 0.9)],
    "leshely": [(1588, 446, math.pi / 2, 2.0)],
    "rakas": [(772, 382, 1.35, 1.9), (648, 366, 0.7, 1.9)],
    "szolopres": [], "nevtabla": [(700, 770, -1.60, 0.8), (1010, 742, 2.02, 0.8)],
}

# ------------------------------------------------------------------ the lower valley, south of our yard (metres)

LAKE_AT = (-98.0, 104.0, 48.0, 33.0)        # its middle and its reach
ISLE = (-106.0, 108.0, 7.6)
CASTLE = (92.0, 122.0, 15.0, 15.5, 43.0)    # the hill's middle, its flat top's radius and height, and where its foot is
RAIL = [(-126, 61), (-112, 53), (-90, 48), (-50, 43.5), (-10, 44.5), (30, 47), (72, 50), (106, 58), (130, 76), (140, 99), (137, 124)]
STREAM = [(44, 222), (38, 200), (30, 184), (20, 168), (5, 152), (-8, 141), (-17, 133.4), (-26, 126), (-37, 119.5), (-50, 114), (-60, 111)]
STREAM_Y = [7.2, 5.9, 4.4, 2.9, 1.5, 0.62, None, -1.02, -1.16, -1.25, -1.25]                  # (at the wheel it falls)
WHEEL = (-17.0, 133.4)                      # where the mill's wheel turns
ROADS.update({
    "also": D((-20.5, -12.5), (-21.5, -4), (-20.5, 8), (-15.5, 20), (-6, 32), (3.4, 41), (6.4, 47), (8.2, 58), (9.4, 72), (8.6, 86), (3, 99), (-4, 110), (-8.5, 119)),
    "varalja": D((9.4, 77), (24, 79.5), (38, 85), (49, 92.5)),
})


def spiral():
    """The castle's road: once round the hill and up to its gate."""
    x, z, top, _, foot = CASTLE
    out = []
    for t in np.linspace(0, 1, 20):
        a = math.radians(215 - 300 * t)
        r = foot - 1.0 + (top - 1.0 - foot) * t ** 1.05
        out.append((x + math.cos(a) * r, z + math.sin(a) * r))
    return [(49, 92.5)] + out


PATHS.update({
    "varut": D(*spiral()),
    "banya": D((136, 126), (128, 124.5), (118.5, 122.5)),
    "to_k": D((-9, 117), (-20, 112), (-33, 105), (-43, 96), (-50, 86), (-56, 81)),                                   # along the eastern shore
    "to_e": D((-19, 47.6), (-30, 53), (-42, 62), (-55, 69), (-74, 66), (-98, 62), (-118, 62.5), (-140, 74), (-152, 94)),      # the northern one
    "to_d": D((-9, 117), (-21, 114.5), (-30.5, 118), (-34.5, 126), (-44, 137), (-62, 143), (-92, 145.5), (-122, 142), (-146, 126), (-152, 94)),      # and right round
})
HOUSES.update({k: (*D((x, z))[0], a, hw, hd) for k, (x, z, a, hw, hd) in {
    "haz7": (-3.4, 60.5, math.pi / 2 + 0.06, 5.2, 3.0),
    "haz8": (20.6, 62.5, -math.pi / 2 + 0.08, 5.2, 3.0),
    "haz9": (-3.2, 81.0, math.pi / 2 - 0.10, 5.2, 3.0),
    "haz10": (21.0, 95.5, -math.pi / 2 - 0.16, 5.2, 3.0),
    "allomas": (-22.0, 37.6, -0.02, 5.2, 3.0),
    "halaszhaz": (-46.0, 76.0, -math.pi / 4 - 0.1, 5.2, 3.0),
    "malom": (-14.1, 129.8, math.pi - 0.694, 5.0, 3.4),
    "viztorony": (-24.5, -55.5, 0.36, 2.7, 2.7),              # the water tower at the end of Main Street
    "radio": (-47.0, -28.5, 0.10, 2.9, 2.2),                  # and the radio station where one comes in from the meadow
}.items()})
# what was put down after everything had been planted: nothing else in the valley moves for it, only what stood in its way
# goes. In its own measures x0, z0, x1, z1: where no tree nor bush stands, and where nothing grows at all
LATE = {"viztorony": [((-6.0, -5.0, 6.0, 9.0), (-3.0, -3.0, 3.0, 3.0))],
        "radio": [((-7.5, -5.5, 6.5, 16.0), (-3.2, -2.5, 3.2, 3.4)), ((-7.5, -2.5, -3.2, 2.0), (-5.5, -1.7, -3.2, 0.6))]}
FIELDS.update({"szantas2": D((44, 14), (92, 18), (90, 37), (42, 34)), "tarlo": D((100, 16), (142, 14), (146, 44), (112, 42))})
WOODS2 = [[(-190, 128), (-160, 132), (-146, 146), (-120, 158), (-84, 160), (-50, 158), (-22, 164), (0, 172), (16, 184), (24, 230), (-190, 230)],
          [(48, 230), (52, 186), (62, 170), (80, 168), (104, 166), (124, 152), (134, 138), (172, 128), (172, 230)],
          [(150, 40), (172, 40), (172, 128), (148, 118), (150, 84), (142, 66)]]
VANS["to"] = (*D((-17.0, 58.5))[0], 0.05, -6.2, 7.8)
PLACES.update({"to_part": (-60.5, 83.0), "malom": (-14.1, 129.8), "var": (CASTLE[0], CASTLE[1]), "allomas": (-22.0, 37.6), "sorompo": (5.9, 45.6), "gyumolcsos": (38.0, 64.0),
               "kazal4": (-70.0, 26.0), "kazal5": (-58.0, 20.5), "banya": (143.0, 134.0)})
LOW = [(-164, 24, 3.0), (-132, 26, 1.4), (-92, 24, 0.6), (-50, 24, 0.15), (-12, 24, 0.0), (30, 24, 0.05), (70, 24, 0.2), (112, 26, 0.6), (150, 26, 2.2),
       (-164, 48, 2.6), (-126, 56, 0.1), (-90, 48, 0.1), (-50, 44, 0.15), (-10, 45, 0.25), (30, 47, 0.4), (72, 50, 0.7), (106, 58, 1.3), (150, 60, 3.4),
       (-164, 78, 1.8), (-120, 68, -0.55), (-90, 62, -0.5), (-60, 70, -0.45), (-46, 76, 0.0), (-20, 64, 0.2), (8, 64, 0.5), (34, 66, 0.7), (66, 72, 1.2), (110, 72, 2.0), (138, 92, 2.6),
       (-160, 104, 0.4), (-44, 100, -0.35), (-18, 100, 0.35), (4, 96, 0.7), (34, 98, 1.5), (52, 92, 1.8), (-14, 118, 0.55), (-14, 129, 0.62), (12, 124, 1.5), (40, 122, 3.0), (137, 124, 3.0), (152, 130, 5.0),
       (-160, 140, 2.2), (-120, 150, 0.7), (-90, 152, 0.4), (-60, 150, 0.4), (-34, 142, 0.7), (-6, 156, 2.6), (30, 150, 3.4), (50, 170, 5.4), (92, 172, 6.0), (130, 170, 7.0),
       (-160, 180, 6.5), (-100, 184, 3.8), (-40, 184, 4.2), (10, 192, 5.6), (60, 200, 8.0), (140, 200, 11.0), (-160, 218, 12.0), (-60, 218, 9.0), (30, 222, 8.4), (140, 218, 14.0)]

# height of the open land, metres
LEVELS = [
    (822, 760, 0.02), (960, 760, 0), (822, 866, 0), (960, 866, 0), (890, 815, 0), (890, 768, 0), (890, 862, 0), (858, 750, 0.02),
    (846, 700, 0.30), (850, 660, 0.55), (886, 672, 0.80), (786, 676, 0.55), (712, 640, 0.75), (772, 612, 0.70), (906, 604, 0.75), (976, 652, 0.45), (986, 706, 0.30), (724, 712, 0.35),
    (834, 540, 0.60), (831, 500, 0.52), (828, 430, 0.62), (870, 440, 0.40),
    (1040, 790, -0.05), (1120, 770, -0.30), (1230, 760, -0.62), (1190, 680, -0.80), (1060, 868, 0.0), (1250, 860, -0.25), (1400, 860, -0.35), (1600, 860, 0.3), (1700, 860, 1.6),
    (1050, 692, -0.12), (1130, 642, -0.70), (1190, 612, -1.08),
    (640, 840, 0.2), (700, 800, 0.1), (590, 742, 0.12), (500, 716, 0.22), (420, 700, 0.32), (300, 700, 0.5), (212, 636, 0.75), (100, 700, 1.3), (50, 600, 2.4), (40, 860, 2.2), (300, 860, 0.9),
    (420, 590, 0.35), (560, 560, 0.2), (650, 620, 0.4), (350, 520, 0.45), (150, 500, 1.6), (30, 480, 3.2),
    (60, 430, 3.4), (200, 420, 1.9), (420, 425, 1.2), (600, 424, 0.9), (700, 420, 0.8), (415, 302, 2.3), (300, 300, 3.3), (150, 300, 5.2), (40, 250, 8.5), (250, 180, 5.8), (420, 180, 4.6), (560, 260, 2.6),
    (640, 200, 3.4), (600, 100, 5.8), (400, 60, 8.5), (100, 60, 12.5), (690, 330, 1.7), (790, 330, 1.5), (800, 200, 3.0), (900, 250, 3.3), (900, 100, 6.4), (1000, 60, 10),
    (902, 372, 1.9), (960, 395, 1.1), (1000, 440, 0.4), (930, 440, 0.2),
    (1070, 450, -0.35), (1100, 405, 0.4), (1200, 372, 0.9), (1300, 352, 1.0), (1400, 350, 1.2), (1500, 344, 1.3), (1620, 366, 0.4),
    (1120, 560, -0.9), (1250, 480, -1.1), (1400, 420, -1.05), (1500, 396, -0.8), (1620, 420, -0.8), (1690, 560, -0.6), (1600, 720, -0.8), (1450, 740, -0.8), (1300, 710, -1.0), (1180, 640, -1.05),
    (1160, 306, 4.4), (1160, 250, 8.6), (1230, 320, 2.7), (1290, 290, 5.6), (1290, 246, 9.6), (1390, 310, 3.6), (1480, 296, 5.0), (1480, 250, 9.8), (1560, 292, 5.6), (1560, 240, 10.8), (1650, 300, 5.5), (1690, 250, 9.5),
    (1080, 220, 9.5), (1250, 170, 14.5), (1400, 160, 17), (1548, 172, 17.5), (1660, 90, 23), (1300, 70, 21), (1100, 90, 13),
] + [(*D((x, z))[0], y) for x, z, y in LOW]


def polygon(name):
    return W(FIELDS[name])


# ------------------------------------------------------------------ the land

def land():
    L = {}
    pts = np.array([P(a, b) for a, b, _ in LEVELS])
    f = RBFInterpolator(pts, np.array([c for _, _, c in LEVELS]), kernel="thin_plate_spline", smoothing=0.4)
    cx, cz = np.meshgrid(np.linspace(xs[0], xs[-1], 118), np.linspace(zs[0], zs[-1], 129))
    H = zoom(f(np.stack([cx.ravel(), cz.ravel()], 1)).reshape(cx.shape), (NZ / 129, NX / 118), order=3)[:NZ, :NX]

    wood = np.maximum.reduce([area(W(WOOD))] + [area(np.array(w, float)) for w in WOODS2])
    L["wood_d"] = wood
    L["wood"] = smooth(-2.5, 3.0, wood + 2.2 * fbm(0.07, 2, 21))
    marsh = area(W(MARSH))
    L["marsh"] = smooth(-1.0, 7.0, marsh + 2.0 * fbm(0.09, 2, 31))
    yard = np.maximum(np.abs(X) - 12.6, np.maximum(-10.6 - Z, Z - 9.6))
    L["yard_d"] = yard                                                       # how far outside our fence
    vx, vz = P(850, 660)
    L["village"] = np.maximum(smooth(1.25, 0.80, np.hypot((X - vx) / 44, (Z - vz) / 26)), smooth(1.25, 0.80, np.hypot((X - 8) / 27, (Z - 76) / 30)))
    hills = smooth(2.0, 5.0, H) * smooth(P(1000, 0)[0], P(1090, 0)[0], X)
    L["hills"] = hills
    calm = np.maximum(smooth(9.0, 1.0, yard), np.maximum(L["village"] * 0.8, L["marsh"] * 0.6))
    n1, n2 = fbm(0.028, 3, 11), fbm(0.11, 2, 23)
    H = H + (1 - calm) * ((0.34 + 0.25 * L["wood"] + 0.5 * hills) * n1 + (0.08 + 0.09 * L["wood"]) * n2) + 0.03 * fbm(0.16, 2, 5) * (1 - smooth(9, 1, yard) * 0.5)
    H = H + L["wood"] * 0.17 * fbm(0.045, 1, 77)                             # old root plates and mounds
    H = lower(L, H, n1, n2)

    roads = {k: Line(W(v)) for k, v in ROADS.items()}
    paths = {k: Line(W(v)) for k, v in PATHS.items()}
    brook = Line(W(BROOK))
    ditch = Line(W(DITCH))
    L.update(roads=roads, paths=paths, brook=brook, ditch=ditch)

    # buildings stand on level ground
    houses = {}
    for name, (mx, my, a, hw, hd) in HOUSES.items():
        x, z = P(mx, my)
        c, s = math.cos(a), math.sin(a)
        dx, dz = X - x, Z - z
        lx, lz = dx * c - dz * s, dx * s + dz * c
        out = np.maximum(np.abs(lx) - hw, np.abs(lz) - hd)
        y = float(at_grid(H, x, z)) + 0.05
        k = smooth(4.0 if name not in ("preshaz", "kilato") else 5.5, 0.8, out)
        H = H * (1 - k) + y * k
        houses[name] = dict(x=x, z=z, a=a, hw=hw, hd=hd, y=y, out=out)
    L["houses"] = houses
    x, z = P(*RUIN)
    k = smooth(10.0, 5.0, np.hypot(X - x, Z - z))
    ruin_y = float(at_grid(H, x, z))
    H = H * (1 - k) + ruin_y * k
    # the buyer's pull-offs
    L["pad"] = np.zeros(X.shape)
    for mx, my, a, from_, to in VANS.values():
        x, z = P(mx, my)
        c, s = math.cos(a), math.sin(a)
        dx, dz = X - x, Z - z
        lx, lz = dx * c - dz * s, dx * s + dz * c
        pad = smooth(1.6, 0.0, np.maximum(np.abs(lx - (from_ + to) / 2) - (to - from_) / 2, np.abs(lz - 0.2) - 2.7))
        y = float(at_grid(H, x, z))
        H = H * (1 - pad) + (y + 0.02) * pad
        L["pad"] = np.maximum(L["pad"], pad)

    # the brook: its own little valley
    bd, blat, bal, bi = brook.grid()
    s_at = [brook.s[np.argmin(np.hypot(*(brook.p - q).T))] for q in W(BROOK)]
    wl = PchipInterpolator(np.maximum.accumulate(np.array(s_at) + np.arange(len(s_at)) * 1e-3), BROOK_Y)(brook.s)
    hw = np.interp(brook.s, [0, brook.s[-1] * 0.45, brook.s[-1]], [0.85, 1.20, 1.55]) * (1 + 0.12 * np.sin(brook.s * 0.35) + 0.08 * np.sin(brook.s * 0.83 + 1))
    L["brook_wl"], L["brook_hw"] = wl, hw
    W_, D_ = hw[bi], wl[bi]
    past = np.where((bi == 0) | (bi >= len(brook.p) - 1), bd > 3.0, False)
    chan = D_ - 0.34 + 0.56 * smooth(0.10, 1.0, bd / (W_ + 0.45)) + 0.09 * np.maximum(bd - W_ - 0.45, 0)
    sw = smooth(10.0, 2.2, bd) * (~past)
    H = H * (1 - sw) + np.minimum(chan, H + 0.25) * sw
    L["brook_d"] = np.where(past, 99.0, bd)
    # the ditch at the foot of the wood
    dd, _, dal, _ = ditch.grid()
    dk = np.exp(-(dd / 1.05) ** 2) * smooth(0, 6, dal) * (1 - 0.9 * smooth(2.2, 1.0, paths["csapas"].grid()[0]))
    L["ditch"] = dk
    H = H - 0.50 * dk

    H = stream(L, H)
    H = rail(L, H)

    # roads keep an even slope; two ruts where carts go
    trk = np.zeros(X.shape + (4,), np.float32)
    trk[..., 0], trk[..., 2] = 99.0, 1.0
    best = np.full(X.shape, 1e9)
    road_d = np.full(X.shape, 99.0)
    grav = np.zeros(X.shape)
    for name, r in roads.items():
        d, lat, al, i = r.grid()
        prof = at_grid(H, r.p[:, 0], r.p[:, 1])
        if name == "falu":                                   # over the bridge: from bank to bank as the road runs
            a, b = (np.argmin(np.hypot(*(r.p - np.array(PLACES[q])).T)) for q in ("hidfo_d", "hidfo_e"))
            prof[a:b] = np.linspace(prof[a], prof[b], b - a)
            L["bridge"] = (r, a, b)
        if name == "rom":
            prof[:30] = np.interp(np.arange(30), [0, 29], [L["top"], prof[29]])
        prof = gaussian_filter1d(prof, 14, mode="nearest")
        if name == "falu":
            q = int(np.argmin(np.hypot(*(r.p - np.array(P(828, 438))).T)))
            L["top"] = prof[q]
        k = smooth(4.2, 1.5, d)
        if name == "falu":                                   # nothing fills the water under the bridge
            k = k * smooth(2.5, 4.2, bd)
        H = H * (1 - k) + (prof[i] - 0.05) * k
        end = np.minimum(al, r.s[-1] - al)
        take = (np.abs(lat) < best) & (np.abs(lat) < 4.0) & (al > -0.5) & (al < r.s[-1] + 0.5) & (np.abs(d - np.abs(lat)) < 0.4)
        best[take] = np.abs(lat[take])
        trk[take] = np.stack([lat, al, r.d[i][..., 0], r.d[i][..., 1]], -1)[take]
        road_d = np.minimum(road_d, d)
        # metalled through the village, by the van and on the bridge
        for (gx, gz), gr in ((PLACES["sorompo"], 13.0), (PLACES["allomas"], 12.0), (P(838, 690), 17.0), (P(832, 620), 9.0), (PLACES["furgon"], 9.0), (P(834, 522), 8.0), (P(1046, 694), 8.0), (P(831, 466), 8.0), (P(*CROSSING), 9.0)):
            grav = np.maximum(grav, smooth(gr, gr * 0.72, np.hypot(X - gx, Z - gz)) * smooth(2.7, 1.7, d))
        L.setdefault("prof", {})[name] = prof
    L["road_d"] = road_d
    path_d = np.full(X.shape, 99.0)
    for name, r in paths.items():
        path_d = np.minimum(path_d, r.grid()[0])
    H = castle_road(L, H)
    H = H - 0.05 * smooth(1.1, 0.2, path_d)
    k = smooth(2.3, 1.45, L["rail_d"])                       # and the line lies as it lay
    H = H * (1 - k) + (L["rail_y"] - 0.02) * k
    # the square in front of the church
    sx, sz = PLACES["ter"]
    square = smooth(1.12, 0.86, np.hypot((X - sx) / 8.5, (Z - sz) / 10.0))
    y = float(at_grid(H, sx, sz))
    H = H * (1 - square * 0.8) + y * square * 0.8
    grav = np.maximum(grav, square)
    grav = np.maximum(grav, L["pad"])
    grav = np.maximum(grav, 0.97 * smooth(1.55, 1.05, L["rail_d"] + 0.18 * fbm(0.5, 1, 151)))
    grav = np.maximum(grav, platform(L))
    L["grav"] = grav
    td = np.where((np.abs(trk[..., 0]) < 50) & (grav < 0.55), np.abs(trk[..., 0]), 99.0)
    H = H - np.where(td < 2.0, 0.05 * (1 - td / 2) + 0.03 * np.exp(-((td - 0.65) / 0.18) ** 2), 0)

    # the marsh: the map's pools and many small ones between them, with wide shallow margins
    w = 0.40 + 0.62 * fbm(0.050, 2, 41) + 0.24 * fbm(0.055, 1, 43) + 0.14 * fbm(0.16, 2, 45)
    pools = np.zeros(X.shape)
    for mx, my, rx, ry in POOLS:
        x, z = P(mx, my)
        q = np.hypot((X - x) / (rx * K), (Z - z) / (ry * K)) + 0.42 * fbm(0.085, 3, 47)
        pools = np.maximum(pools, smooth(1.35, 0.55, q))
    w = np.maximum(w, pools * 1.05)
    wx, wz = P(*WALK[0])
    w = w - 0.9 * smooth(9.0, 4.0, np.hypot(X - wx, Z - wz)) - 0.7 * smooth(4.0, 1.0, road_d)
    wx, wz = P(*WALK[-1])
    w = w - 0.9 * smooth(6.0, 2.5, np.hypot(X - wx - 1.5, Z - wz - 0.5)) - 0.5 * smooth(2.5, 0.8, path_d)
    # wet under the planks from end to end
    wd = Line(W(WALK)).grid()
    mid = np.minimum(wd[2], wd[2].max() - wd[2])
    w = np.maximum(w, 0.74 * smooth(3.4, 1.4, wd[0]) * smooth(3.5, 8.5, mid))
    MH = WATER + 0.24 - 0.78 * smooth(0.32, 0.98, w) + 0.07 * fbm(0.24, 2, 49) * (1 - smooth(0.5, 0.8, w))
    mk = L["marsh"] * (1 - smooth(3.2, 1.8, road_d) * 0.8)
    mk = mk * (1 - smooth(3.0, 1.0, L["brook_d"]) * (1 - smooth(P(1190, 0)[0], P(1240, 0)[0], X)))
    H = H * (1 - mk) + MH * mk
    L["wetness"] = w * mk

    # deep mud where the deer drink and the carts turn
    mud = np.zeros(X.shape)
    spots = [(500, 706, 2.6, 1.6, 0.1), (640, 700, 2.4, 1.5, 0.5), (700, 740, 2.2, 1.3, 0.2), (770, 408, 2.0, 1.4, 0.4), (672, 408, 2.6, 1.4, 0.9), (604, 340, 2.2, 1.5, 1.2), (452, 300, 2.8, 1.8, 0.3), (238, 520, 2.4, 1.5, 0.8),
             (240, 652, 2.8, 2.0, 0.0), (1090, 650, 2.6, 1.5, 0.6), (1160, 596, 3.0, 1.9, 0.2), (1120, 520, 2.8, 1.8, 0.7), (1300, 420, 3.2, 2.0, 0.3), (1240, 660, 3.0, 1.8, 1.0), (1500, 420, 3.0, 1.9, 0.4), (1010, 388, 2.0, 1.3, 0.1)]
    wob = 0.20 * fbm(0.35, 2, 53)
    for mx, my, rx, ry, a in spots:
        x, z = P(mx, my)
        dx, dz = X - x, Z - z
        q = np.hypot((dx * math.cos(a) + dz * math.sin(a)) / rx, (-dx * math.sin(a) + dz * math.cos(a)) / ry) + wob
        mud = np.maximum(mud, smooth(1.0, 0.6, q))
    mud = mud * (1 - smooth(0.4, 0.7, grav))
    L["deep"] = mud
    H = H - 0.07 * mud
    L.update(H=H, trk=trk, path_d=path_d, square=square, n1=n1, n2=n2, ruin_y=ruin_y)
    return L


# ------------------------------------------------------------------ the lower valley: the lake, the castle hill, the mill stream, the line

def lake_q(x=None, z=None):
    """How far out of the lake's middle: 1 at its shore."""
    x, z = X if x is None else x, Z if z is None else z
    cx, cz, rx, rz = LAKE_AT
    u, v = (x - cx) / rx, (z - cz) / rz
    a = np.arctan2(v, u)
    return np.hypot(u, v) / (1 + 0.10 * np.sin(2 * a + 0.6) + 0.075 * np.sin(3 * a + 2.0) + 0.045 * np.sin(5 * a + 1.0) + 0.02 * np.sin(9 * a))


def lower(L, H, n1, n2):
    q = lake_q()
    L["lake_q"] = q
    k = smooth(1.75, 1.04, q)
    H = H * (1 - k) + np.minimum(H, LAKE + 0.10 + 1.25 * np.maximum(q - 1, 0)) * k
    bed = LAKE + 0.03 - 2.1 * smooth(1.03, 0.60, q + 0.03 * n2)
    H = np.where(q < 1.03, np.minimum(H, bed), H)
    x, z, r = ISLE
    k = smooth(1.30, 0.52, np.hypot(X - x, (Z - z) * 1.15) / r + 0.16 * fbm(0.16, 2, 141))
    L["isle"] = k
    H = np.maximum(H, H * (1 - k) + (LAKE + 0.80) * k)
    x, z, top, high, foot = CASTLE
    d = np.hypot(X - x, Z - z) + 1.6 * fbm(0.05, 2, 143)
    t = np.clip((foot + 4 - d) / (foot + 4 - top), 0, 1)
    k = t ** 1.35 * (1 - 0.35 * t ** 6) / 0.65
    L["hill_d"] = d
    up = np.where(d < top, 1.0, np.clip(k, 0, 1))
    rough = 0.5 * n1 * smooth(top + 1, top + 8, d)
    return H * (1 - up) + (high + rough) * up


def stream(L, H):
    """The mill stream: down from the southern hills, over the wheel and into the lake."""
    ln = Line(np.array(STREAM, float))
    d, lat, al, i = ln.grid()
    at = [ln.s[np.argmin(np.hypot(*(ln.p - q).T))] for q in np.array(STREAM, float)]
    s, y = [], []
    for a, b in zip(at, STREAM_Y):
        if b is None:                                        # kept back before the wheel, let go after it
            s += [a - 2.2, a - 0.35, a + 0.45, a + 3.0]
            y += [0.46, 0.45, -0.93, -0.96]
        else:
            s.append(a)
            y.append(b)
    wl = PchipInterpolator(s, y)(ln.s)
    hw = np.interp(ln.s, [0, ln.s[-1]], [0.75, 1.25]) * (1 + 0.12 * np.sin(ln.s * 0.41) + 0.07 * np.sin(ln.s * 0.9 + 2))
    w = np.hypot(ln.p[:, 0] - WHEEL[0], ln.p[:, 1] - WHEEL[1])
    hw = np.where(w < 9, hw * smooth(4.5, 9, w) + 0.92 * (1 - smooth(4.5, 9, w)), hw)         # walled in at the mill
    W_, D_ = hw[i], wl[i]
    chan = D_ - 0.36 + 0.58 * smooth(0.10, 1.0, d / (W_ + 0.45)) + 0.10 * np.maximum(d - W_ - 0.45, 0)
    past = (i >= len(ln.p) - 1) & (d > 2.0)
    sw = smooth(9.0, 2.0, d) * (~past)
    # by the mill the banks are walls: the ground beside them stays as it is
    wall = smooth(7.5, 5.0, np.hypot(X - WHEEL[0], Z - WHEEL[1]))
    sw = sw * (1 - wall) + wall * smooth(1.75, 1.05, d)
    H = H * (1 - sw) + np.minimum(chan, H + 0.20) * sw
    L.update(stream=ln, stream_d=np.where(past, 99.0, d), stream_hw=hw, stream_wl=wl)
    return H


def rail(L, H):
    ln = Line(np.array(RAIL, float))
    d, lat, al, i = ln.grid()
    prof = gaussian_filter1d(at_grid(H, ln.p[:, 0], ln.p[:, 1]), 44, mode="nearest") + 0.12
    k = smooth(4.6, 1.5, d)
    y = prof[i]
    L.update(rail=ln, rail_d=d, rail_y=y, rail_prof=prof)
    return H * (1 - k) + (y - 0.02) * k


def castle_road(L, H):
    """The way up is cut into the hill, as even as it can be."""
    r = L["paths"]["varut"]
    d, lat, al, i = r.grid()
    prof = at_grid(H, r.p[:, 0], r.p[:, 1])
    n = len(prof)
    t = np.linspace(0, 1, n)
    a, b = prof[:20].mean(), CASTLE[3]
    e = np.clip((t - 0.12) / 0.80, 0, 1)
    even = a + (b - a) * e
    even[:int(n * 0.12)] = prof[:int(n * 0.12)] * 0.5 + a * 0.5
    prof = gaussian_filter1d(even, 30, mode="nearest")
    k = smooth(3.4, 1.35, d)
    return H * (1 - k) + prof[i] * k


def platform(L):
    """The gravel between the station and the rails."""
    h = L["houses"]["allomas"]
    c, s = math.cos(h["a"]), math.sin(h["a"])
    dx, dz = X - h["x"], Z - h["z"]
    lx, lz = dx * c - dz * s, dx * s + dz * c
    return 0.9 * smooth(0.8, 0.0, np.maximum(np.abs(lx - 1.0) - 7.5, np.abs(lz - 4.4) - 1.9))


# ------------------------------------------------------------------ our yard (the same ground as scripts/world_base.gd)

BED, BARREL, COMPOST, GLASS, WALNUT = (6.4, -1.0), (3.75, -5.55), (10.0, -4.6), (9.2, 2.6), (-8.2, 2.2)
RANCH, PUMPKINS = (4.9, 2.1), (7.6, 7.3)


def fences(L):
    """Where the posts stand, how far everything is from them, and which part of the valley a place is in."""
    out, d = {}, np.full(X.shape, 99.0)
    for kind, lines in FENCES.items():
        out[kind] = []
        for ln in lines:
            l = Line(W(ln))
            n = max(1, int(round(l.s[-1] / PANEL[kind])))
            t = np.linspace(0, l.s[-1], n + 1)
            out[kind].append(np.stack([np.interp(t, l.s, l.p[:, 0]), np.interp(t, l.s, l.p[:, 1])], 1))
            d = np.minimum(d, l.grid()[0])
    L["fences"], L["fence_d"] = out, d
    # flood each part from a place in it, the fences and shut gates holding
    w, h = (NX - 1) // 2, (NZ - 1) // 2
    im = Image.new("L", (w * 4, h * 4), 0)
    dr = ImageDraw.Draw(im)
    q = lambda p: ((p[0] - X0) * 4, (p[1] - Z0) * 4)
    for lines in out.values():
        for l in lines:
            dr.line([q(p) for p in l], fill=1, width=3)
    for g in GATES.values():
        dr.line([q(P(*p)) for p in g], fill=1, width=3)
    wall = np.asarray(im) > 0
    play = np.zeros(wall.shape, bool)
    play[int((PLAY[1] - Z0) * 4):int((PLAY[3] - Z0) * 4), int((PLAY[0] - X0) * 4):int((PLAY[2] - X0) * 4)] = True
    lab, n = label(~wall & play)
    part = np.zeros(lab.shape, np.uint8)
    seeds = [(0, (890, 815)), (0, (300, 700)), (1, (902, 372)), (1, (415, 302)), (1, (1540, 230)), (2, (1468, 470)), (2, (1572, 590)), (2, (1420, 700))]
    seen = {}
    for k, m in seeds:
        x, z = P(*m)
        i = lab[int((z - Z0) * 4), int((x - X0) * 4)]
        assert i > 0 and seen.get(i, k) == k, "the fences leak at %s" % (m,)
        seen[i] = k
    known = np.zeros(lab.shape, bool)
    for i, k in seen.items():
        part[lab == i] = k
        known |= lab == i
    print("  parts of the valley, m2:", {k: int(sum((lab == i).sum() for i, kk in seen.items() if kk == k) / 16) for k in (0, 1, 2)}, "lost corners", int((~wall & play & ~known).sum() / 16))
    near = distance_transform_edt(~known, return_distances=False, return_indices=True)
    L["part"] = part[near[0], near[1]][2::4, 2::4]


def yard(L):
    """Paths, plots and dug ground inside our fence; levels the garden's places."""
    H = L["H"]
    dug = np.zeros(X.shape)
    for (x, z), hx, hz in ((BED, 1.4, 0.8), (BARREL, 0.45, 0.45), (COMPOST, 0.75, 0.75), (GLASS, 1.45, 1.9), (RANCH, 1.95, 1.35), (PUMPKINS, 2.75, 1.35)):
        dug = np.maximum(dug, smooth(0.7, 0.1, np.maximum(np.abs(X - x) - hx, np.abs(Z - z) - hz)))
    H *= 1 - dug
    c, s = math.cos(-0.15), math.sin(-0.15)
    dx, dz = X - GLASS[0], Z - GLASS[1]
    plot = smooth(0.42, 0.10, np.maximum(np.abs(dx * c - dz * s) - 1.2, np.abs(dx * s + dz * c) - 1.5))
    plot = np.maximum(plot, smooth(0.35, 0.05, np.maximum(np.abs(X - PUMPKINS[0]) - 2.6, np.abs(Z - PUMPKINS[1]) - 1.2)))
    # the pen is trodden bare, but for its corners and along the rails
    plot = np.maximum(plot, 0.9 * smooth(0.10, -0.35, np.maximum(np.abs(X - RANCH[0]) - 1.9, np.abs(Z - RANCH[1]) - 1.3) + 0.35 * fbm(0.9, 2, 67)))
    gx, gz = P(*GATE)
    way = Line([(0.0, 10.4), (-0.15, 6.0), (0.1, 2.0), (-0.6, -1.2), (-3.0, -0.6), (-6.3, -1.6), (-6.5, -5.0), (gx, gz), (gx, -13.0)])
    d = way.grid()[0]
    k = smooth(0.95, 0.45, d + 0.12 * fbm(0.5, 1, 61))
    shed = Line([(-0.6, -1.2), (0.0, -3.0), (0.0, -4.6)]).grid()[0]
    k = np.maximum(k, smooth(0.9, 0.45, shed))
    on = (X > 0) & (X < 8.4)
    k = np.maximum(k, np.where(on, smooth(0.75, 0.4, np.abs(Z + 3.1 - 0.2 * np.sin(X * 0.6))), 0))
    on = (X > 0) & (X < 9.4)
    k = np.maximum(k, np.where(on, 0.8 * smooth(0.55, 0.22, np.abs(Z - 5.0 - 0.3 * np.sin(X * 0.7))) * smooth(9.4, 8.6, X), 0))
    L.update(ypath=k, plot=plot, way=way)


# ------------------------------------------------------------------ what the ground is made of

def ground_mix(L):
    H, wood, marsh = L["H"], L["wood"], L["marsh"]
    n, n2, n3 = fbm(0.25, 1, 23), fbm(0.026, 2, 71), fbm(0.085, 2, 11)
    mud = 0.02 + smooth(0.35, 0.7, n) * 0.55 * (1 - wood) * (1 - 0.6 * marsh) + wood * (0.12 + smooth(0.35, 0.7, n) * 0.35)
    grass = 1 - 0.90 * wood + wood * 0.42 * smooth(0.18, 0.6, n2)
    leaves = wood.copy()
    road = np.zeros(X.shape)
    puddle = np.zeros(X.shape)
    # the deer's clearing and the ruin's
    gx, gz, rx, ry = GLADE
    x, z = P(gx, gz)
    glade = smooth(1.12, 0.78, np.hypot((X - x) / (rx * K), (Z - z) / (ry * K)) + 0.12 * fbm(0.12, 2, 83))
    x, z = P(*RUIN)
    glade = np.maximum(glade, 0.8 * smooth(9.5, 6.0, np.hypot(X - x, Z - z)))
    L["glade"] = glade
    grass = grass * (1 - glade) + 0.96 * glade
    leaves *= 1 - 0.8 * glade
    # wet black ground between the sedges
    e = H - WATER
    wet = smooth(0.16, 0.0, e) * smooth(0.1, 0.5, marsh)
    mud += wet * 1.1 + marsh * 0.13
    grass *= 1 - 0.55 * wet
    puddle = np.maximum(puddle, wet * smooth(-0.1, 0.4, fbm(0.28, 1, 87)) * 0.7)
    under = (e < 0) & (marsh > 0.3)
    puddle[under], grass[under] = 1.0, 0.0
    # the lake's shore, trodden sand and mud, and the island
    e = H - LAKE
    q = L["lake_q"]
    lake = q < 1.35
    wet = np.where(lake, smooth(0.20, 0.0, e), 0)
    mud += wet * 0.9
    grass *= 1 - 0.75 * wet
    leaves *= 1 - wet
    puddle = np.maximum(puddle, np.where(lake, smooth(0.07, 0.0, e), 0))
    under = lake & (e < 0)
    puddle[under], grass[under] = 1.0, 0.0
    # the mill stream's banks
    d, hw = L["stream_d"], L["stream_hw"][L["stream"].grid()[3]]
    q = d - hw
    bank = smooth(-0.1, 0.5, q) * smooth(2.4, 0.9, q)
    mud += smooth(0.7, -0.1, q) * 1.3
    grass += bank * 0.8
    leaves *= 0.35 + 0.65 * smooth(0.1, 1.8, q)
    puddle = np.maximum(puddle, smooth(0.2, -0.1, q) * 0.65)
    # the castle's court: worn grass between stones
    d = L["hill_d"]
    k = smooth(CASTLE[2] + 1.5, CASTLE[2] - 2.5, d)
    mud += k * (0.25 + 0.5 * smooth(0.2, 0.6, n))
    road += k * 0.35 * smooth(0.0, 0.5, n3)
    grass = grass * (1 - k) + k * (0.55 + 0.3 * n)
    leaves *= 1 - 0.7 * k
    # banks of the brook
    d, hw = L["brook_d"], L["brook_hw"][L["brook"].grid()[3]]
    q = d - hw
    bank = smooth(-0.1, 0.5, q) * smooth(2.4, 0.9, q) * (d < 30)
    mud += smooth(0.7, -0.1, q) * 1.3
    grass += bank * 0.8
    leaves *= 0.35 + 0.65 * smooth(0.1, 1.8, q)
    puddle = np.maximum(puddle, smooth(0.2, -0.1, q) * 0.65)
    dk = L["ditch"]
    mud += dk * 0.7
    puddle = np.maximum(puddle, dk * smooth(0.0, 0.5, fbm(0.09, 2, 91)))
    # ruts, trodden paths, metalled places
    td = np.where((np.abs(L["trk"][..., 0]) < 50) & (L["grav"] < 0.55), np.abs(L["trk"][..., 0]), 99.0)
    k = td < 2.2
    rut = np.exp(-((td - 0.65) / 0.3) ** 2)
    mud = np.where(k, mud + (1 - td / 2.2) * 0.8 + rut, mud)
    grass = np.where(k, grass * np.maximum(0.2 + td / 2.2 * 0.6, 0.75 * smooth(0.55, 0.1, td)) * (1 - 0.7 * rut), grass)
    leaves = np.where(k, leaves * (0.35 + 0.65 * smooth(0.8, 2.2, td)), leaves)
    puddle = np.maximum(puddle, np.where(k, rut * smooth(-0.2, 0.4, fbm(0.085, 2, 93)), 0))
    pk = smooth(1.15, 0.25, L["path_d"] + 0.25 * fbm(0.3, 1, 95))
    mud += pk * 0.95
    grass *= 1 - 0.85 * pk
    leaves *= 1 - 0.7 * pk
    puddle = np.maximum(puddle, pk * smooth(0.2, 0.55, fbm(0.09, 2, 97)) * 0.7)
    gv = L["grav"]
    mud = mud * (1 - gv) + gv * 0.80
    road = np.maximum(road, gv * 0.62)
    grass *= 1 - gv
    leaves *= 1 - gv
    puddle = puddle * (1 - gv * 0.7) + gv * smooth(0.30, 0.65, fbm(0.075, 2, 99)) * 0.8
    # trodden rings: the well, round the houses
    x, z = PLACES["kut"]
    q = np.hypot(X - x, Z - z)
    mud += np.clip(1 - q / 3.5, 0, 1) * 0.9
    puddle = np.maximum(puddle, smooth(2.0, 0.8, q) * 0.7)
    for h in L["houses"].values():
        k = smooth(1.6, 0.3, h["out"])
        mud += k * 0.5
        grass *= 1 - 0.75 * k
        leaves *= 1 - 0.5 * k
    x, z = P(*RUIN)
    k = smooth(4.6, 3.4, np.hypot(X - x, Z - z))
    mud += k * 0.5
    road += k * 0.2
    grass *= 1 - 0.6 * k
    # the fields
    crop = {}
    for name in FIELDS:
        a = area(polygon(name))
        k = smooth(-0.4, 0.5, a + 0.3 * fbm(0.4, 1, 101))
        crop[name] = a
        bare = {"buza": 0.75, "napraforgo": 0.95, "szantas": 1.0, "szantas2": 1.0, "tarlo": 0.45, "ugar": 0.8, "veteny": 0.95}[name]
        mud = mud * (1 - k) + k * bare
        grass = grass * (1 - k) + k * {"buza": 0.18, "ugar": 0.55, "tarlo": 0.75}.get(name, 0.02)
        leaves *= 1 - k
    L["plough"] = smooth(0.1, 1.2, np.maximum(crop["szantas"], crop["szantas2"]))          # the furrows are drawn by the ground's shader
    crop["szolo"] = area(W(VINES))
    k = smooth(-0.4, 0.8, crop["szolo"]) * 0.6
    mud += k * 0.4
    grass *= 1 - 0.35 * k
    L["crop"] = crop
    # our yard
    k = L["ypath"]
    inside = smooth(1.5, 0.0, L["yard_d"])
    mud = mud * (1 - inside) + inside * (0.08 + smooth(0.4, 0.75, n) * 0.35 + k * 0.9)
    grass = grass * (1 - inside) + inside * (1 - k)
    leaves *= 1 - inside
    road = np.maximum(road * (1 - inside), k * 0.45 * inside)
    puddle = puddle * (1 - inside) + inside * k * smooth(0.25, 0.6, fbm(0.08, 2, 103)) * 0.8
    sk = smooth(2.2, 0.6, np.abs(Z + 4.6)) * smooth(3.6, 2.4, np.abs(X))
    wk = smooth(3.0, 1.0, np.hypot(X - WALNUT[0], Z - WALNUT[1]))
    mud += sk * 0.6 + wk * 0.3
    grass *= 1 - sk * 0.6
    leaves = np.maximum(leaves, wk * 0.6)
    mud = np.maximum(mud, L["plot"] * 0.7)
    grass *= 1 - L["plot"]
    # deep mud over everything
    dp = L["deep"]
    mud += dp * 1.6
    grass *= 1 - dp
    leaves *= 1 - dp * 0.85
    puddle = np.maximum(puddle, dp * smooth(-0.25, 0.45, fbm(0.075, 2, 105)) * 0.9)
    L["mix"] = np.clip(np.stack([mud, grass, leaves, road], -1), 0, 1)
    L["puddle"] = np.clip(puddle, 0, 1)
    # water in the ruts, only for the eye
    lat = td
    show = np.where(lat < 2, smooth(1.5, 1.0, lat) * smooth(-0.3, 0.35, fbm(0.085, 2, 93)) * 0.85, 0)
    L["puddle_eye"] = np.clip(np.maximum(puddle, show), 0, 1)


# ------------------------------------------------------------------ trees, bushes and everything that stands in numbers

class Room:
    """What is taken already: circles in 4 m cells."""

    def __init__(self):
        self.c = {}
        self.all = []

    def add(self, x, z, r, plant=False):
        self.all.append((x, z, r, plant))
        for j in range(int(math.floor((z - r) / 4)), int(math.floor((z + r) / 4)) + 1):
            for i in range(int(math.floor((x - r) / 4)), int(math.floor((x + r) / 4)) + 1):
                self.c.setdefault((i, j), []).append((x, z, r))

    def free(self, x, z, r):
        for j in range(int(math.floor((z - r) / 4)), int(math.floor((z + r) / 4)) + 1):
            for i in range(int(math.floor((x - r) / 4)), int(math.floor((x + r) / 4)) + 1):
                for a, b, q in self.c.get((i, j), ()):
                    if (a - x) ** 2 + (b - z) ** 2 < (r + q) ** 2:
                        return False
        return True


class Spread:
    """Points no nearer to each other than their spacing."""

    def __init__(self, cell=8.0):
        self.c, self.k = {}, cell

    def ok(self, x, z, d):
        i, j = int(math.floor(x / self.k)), int(math.floor(z / self.k))
        n = int(math.ceil(d / self.k))
        for b in range(j - n, j + n + 1):
            for a in range(i - n, i + n + 1):
                for p, q in self.c.get((a, b), ()):
                    if (p - x) ** 2 + (q - z) ** 2 < d * d:
                        return False
        return True

    def add(self, x, z):
        self.c.setdefault((int(math.floor(x / self.k)), int(math.floor(z / self.k))), []).append((x, z))


def inside(x, z, grow=0.0, north=False):
    return PLAY[0] - grow < x < PLAY[2] + grow and PLAY[1] - grow < z < (NORTH[1] if north else PLAY[3]) + grow


def plant(L):
    """Lists of [x, z, turn, size] by kind, what the snails like, and leaves lying under trees."""
    r = np.random.default_rng(1987)
    u = lambda a, b: float(r.uniform(a, b))
    room, S = Room(), {}
    spots, litter = [], []                    # [x, z, r, how much they like it], [x, z, r, how thick]
    H = L["H"]

    def put(kind, x, z, s, a=None):
        S.setdefault(kind, []).append((x, z, u(0, 2 * math.pi) if a is None else a, s))

    def val(name, x, z):
        A = L[name] if isinstance(name, str) else name
        return float(A[min(NZ - 1, max(0, int(round((z - Z0) / ST)))), min(NX - 1, max(0, int(round((x - X0) / ST))))])
    # taken: buildings, our yard, places things will stand
    for n, h in L["houses"].items():
        if n in LATE:
            continue
        for t in np.linspace(-1, 1, 5):
            c, s = math.cos(h["a"]), math.sin(h["a"])
            m = min(h["hw"], h["hd"])
            q = t * (h["hw"] - m)
            room.add(h["x"] + q * c, h["z"] - q * s, m * 1.25 + 0.8)
    for x, z, q in ((0, -7, 4.0), (-4.7, -2.6, 1.2), (-9.3, -4.4, 3.0), (-9.4, -7.7, 1.5), (-9.4, -1.2, 0.9), (4.55, -4.0, 1.0), (*BED, 1.6), (*BARREL, 0.7), (*COMPOST, 1.1), (*GLASS, 2.2), (-4.2, -7.4, 1.0), (-3.72, -6.42, 0.5), (-3.7, -4.75, 0.7), (-6.3, -9.6, 1.5), (0, 9, 1.4)):
        room.add(x, z, q)
    for name, q in (("kut", 3.2), ("kazal1", 2.6), ("kazal2", 2.8), ("kazal3", 2.4), ("furgon", 5.5), ("les", 2.0), ("rom", 5.2), ("kereszt", 1.6), ("kaptarak", 2.6), ("busz", 6.0)):
        room.add(*PLACES[name], q)
    room.add(PLACES["furgon"][0] - 7.2, PLACES["furgon"][1], 3.4)
    for mx, my, a, from_, to in VANS.values():
        x, z = P(mx, my)
        for lx, lz, q in [(t, 0.2, 3.3) for t in np.arange(from_ + 1.2, to, 3.0)] + [(-2.3, -2.2, 2.3)]:
            room.add(x + math.cos(a) * lx + math.sin(a) * lz, z - math.sin(a) * lx + math.cos(a) * lz, q)
    walk = Line(W(WALK))
    L["walk"] = walk
    for p in walk.p[::4]:
        room.add(p[0], p[1], 1.0)
    for lines in L["fences"].values():
        for l in lines:
            for a, b in zip(l, l[1:]):
                for t in np.linspace(0, 1, 4)[:-1]:
                    room.add(*(a + (b - a) * t), 0.45)
    for l in THINGS.values():
        for mx, my, _, q in l:
            room.add(*P(mx, my), q)
    for line, _gate, _gone in PICKETS.values():
        for a, b in zip(line, line[1:]):
            n = max(2, int(math.dist(a, b) / 0.7))
            for t in range(n + 1):
                room.add(a[0] + (b[0] - a[0]) * t / n, a[1] + (b[1] - a[1]) * t / n, 0.5)
    L["rails"] = []
    for ln in RAILS:
        l = Line(W(ln))
        n = int(round(l.s[-1] / 2.5))
        for t in (np.arange(n) + 0.5) * l.s[-1] / n:
            i = int(np.argmin(np.abs(l.s - t)))
            L["rails"].append((l.p[i][0], l.p[i][1], -math.atan2(l.d[i][1], l.d[i][0])))
            for o in (-1.2, 0, 1.2):
                room.add(l.p[i][0] + l.d[i][0] * o, l.p[i][1] + l.d[i][1] * o, 0.4)
    for g in GATES.values():
        a, b = (np.array(P(*q)) for q in g)
        room.add(*((a + b) / 2), 2.6)
    glade = L["glade"]
    crops = np.max(np.stack(list(L["crop"].values())), 0)
    way = np.minimum(L["road_d"], L["path_d"])
    dry = L["brook_d"]

    # --- the wood: old beeches, hornbeam, oak; young ones where an old tree fell
    grid = Spread()
    cand = r.uniform((X0 - 150, Z0 - 140), (P(1060, 0)[0], P(0, 440)[1]), (26000, 2))
    n_in = 0
    for x, z in cand:
        ing = X0 < x < X0 + (NX - 1) * ST and Z0 < z < Z0 + (NZ - 1) * ST
        if ing:
            if val("wood", x, z) < 0.55 or val(glade, x, z) > 0.12 or val(way, x, z) < 2.0 or val(dry, x, z) < 2.7:
                continue
            gap = 5.6 + 2.2 * max(0.0, float(perlin(np.array([x * 0.05]), np.array([z * 0.05]), 7)[0]))
        else:
            gap = 6.0 + 0.05 * max(0, X0 - x, Z0 - z)
        if not grid.ok(x, z, gap) or (ing and not room.free(x, z, 1.3)):
            continue
        grid.add(x, z)
        q = u(0, 1)
        kind = 2 if q < 0.60 else 1 if q < 0.80 else 0 if q < 0.92 else 3
        put("tree%d" % kind, x, z, (u(1.05, 1.4), u(1.0, 1.3), u(1.3, 1.75), u(0.9, 1.3))[kind])
        if ing:
            room.add(x, z, 1.3, True)
            litter.append((x, z, 3.2, 1.0))
            spots.append((x, z, 2.4, 0.5))
            n_in += 1
    for x, z in r.uniform((X0, Z0), (P(1060, 0)[0], P(0, 440)[1]), (2600, 2)):
        if val("wood", x, z) < 0.4 or val(glade, x, z) > 0.35 or val(way, x, z) < 1.7 or val(dry, x, z) < 2.4 or not grid.ok(x, z, 2.7) or not room.free(x, z, 1.0):
            continue
        grid.add(x, z)
        put("tree3", x, z, u(0.55, 1.0))
        room.add(x, z, 0.8, True)
        litter.append((x, z, 1.8, 0.7))
    for x, z in r.uniform((X0, Z0), (P(1040, 0)[0], P(0, 420)[1]), (900, 2)):      # dead standing trees
        if len(S.get("snag", [])) >= 13:
            break
        if val("wood", x, z) < 0.8 or val(glade, x, z) > 0.1 or val(way, x, z) < 2.6 or val(dry, x, z) < 2.8 or not grid.ok(x, z, 4.0) or not room.free(x, z, 1.4):
            continue
        grid.add(x, z)
        put("snag", x, z, u(0.85, 1.15))
        room.add(x, z, 0.9, True)

    # --- single trees people planted or left standing
    single = [(752, 744, 0, 0.8), (1046, 654, 1, 1.15), (676, 672, 0, 1.05), (940, 640, 1, 0.95), (862, 706, 1, 1.05), (800, 640, 1, 0.9), (738, 594, 3, 1.2), (944, 598, 3, 1.3), (1016, 676, 3, 1.2), (690, 700, 3, 1.15),
              (560, 640, 0, 1.45), (330, 640, 0, 1.35), (1052, 306, 2, 1.2), (1078, 322, 1, 1.2), (1236, 316, 0, 1.25), (1262, 330, 1, 1.1), (1624, 306, 0, 1.2), (1344, 306, 1, 1.1), (1272, 800, 0, 1.3), (520, 850, 0, 1.3), (120, 800, 1, 1.3)]
    for mx, my, kind, s in single:
        x, z = P(mx, my)
        if not room.free(x, z, 0.6):
            print("  no room for a tree at", mx, my)
            continue
        put("tree%d" % kind, x, z, s)
        room.add(x, z, 1.6 if kind != 3 else 0.9, True)
        litter.append((x, z, 5.5 if kind != 3 else 2.0, 0.8))
        spots.append((x, z, 4.0, 0.9))
    put("tree0", *WALNUT, 1.05, 0.7)
    room.add(*WALNUT, 1.8, True)
    litter.append((*WALNUT, 4.5, 0.6))
    # poplars along the way to the meadow, willows at the water
    ret = L["roads"]["ret"]
    for side in (-1, 1):
        for q in range(int(14 / 0.25), int(84 / 0.25), int(8.0 / 0.25)):
            p, d = ret.p[q], ret.d[q]
            x, z = p[0] - side * d[1] * 4.4 + u(-0.3, 0.3), p[1] + side * d[0] * 4.4 + u(-0.3, 0.3)
            if room.free(x, z, 0.7) and val(way, x, z) > 3.0:
                put("tree4", x, z, u(0.82, 1.08))
                room.add(x, z, 0.9, True)
                spots.append((x, z, 1.8, 0.9))
    br = L["brook"]
    for q in range(0, len(br.p), int(6.5 / 0.25)):
        for s in (-1, 1):
            p, d = br.p[q], br.d[q]
            x, z = p[0] - s * d[1] * u(3.0, 4.6), p[1] + s * d[0] * u(3.0, 4.6)
            if val("wood", x, z) > 0.3 or val(way, x, z) < 4.5 or u(0, 1) < 0.35 or not room.free(x, z, 1.6):
                continue
            put("tree5", x, z, u(0.9, 1.3))
            room.add(x, z, 1.4, True)
            litter.append((x, z, 3.0, 0.5))
            spots.append((x, z, 2.4, 1.1))
    di = L["ditch"]
    dl = L["paths"]  # noqa: F841
    dline = Line(W(DITCH))
    for q in range(int(5 / 0.25), len(dline.p) - 20, int(9 / 0.25)):
        p, d = dline.p[q], dline.d[q]
        x, z = p[0] - d[1] * 2.6, p[1] + d[0] * 2.6
        if u(0, 1) < 0.45 or val(way, x, z) < 3.5 or not room.free(x, z, 1.4):
            continue
        put("tree5", x, z, u(0.85, 1.15))
        room.add(x, z, 1.4, True)
        spots.append((x, z, 2.5, 1.1))
    # the marsh: pollards on the dry hummocks, drowned trunks in the water
    grid2 = Spread()
    for x, z in r.uniform(P(1060, 380), P(1700, 750), (9000, 2)):
        if x > X0 + (NX - 2) * ST:
            continue
        e = val(H, x, z) - WATER
        if val("marsh", x, z) > 0.7 and e > 0.14 and len(S.get("tree5", [])) < 110 and grid2.ok(x, z, 7.5) and room.free(x, z, 2.2) and val(way, x, z) > 3:
            grid2.add(x, z)
            put("tree5", x, z, u(0.95, 1.35))
            room.add(x, z, 1.4, True)
            spots.append((x, z, 2.4, 1.0))
        elif val("marsh", x, z) > 0.8 and e < -0.14 and u(0, 1) < 0.03 and grid2.ok(x, z, 6) and room.free(x, z, 2.4):
            grid2.add(x, z)
            put("snag", x, z, u(0.5, 0.8))
            room.add(x, z, 1.2, True)
    # the wooded hills in the north-east and all the land round about
    for x, z in np.vstack([r.uniform((P(1040, 0)[0], Z0), (X0 + (NX - 1) * ST, P(0, 330)[1]), (5200, 2)), r.uniform((X0 - 170, Z0 - 170), (X0 + (NX - 1) * ST + 170, NORTH[0] + 170), (30000, 2))]):
        ing = X0 < x < X0 + (NX - 1) * ST and Z0 < z < NORTH[0]
        if ing:
            my = z / K + MY
            top = smooth(262, 190, my) * smooth(1000, 1060, x / K + MX)
            edge = inside(x, z, -1.5, True)
            if edge and u(0, 1) > top * 0.85:
                continue
            if not edge and my > 470 and x < 0 and u(0, 1) < 0.35:
                continue
            if val("wood", x, z) > 0.4 or val(way, x, z) < 3.2 or val(crops, x, z) > -2.0 or val("marsh", x, z) > 0.3 or not room.free(x, z, 1.4) or val(H, x, z) < WATER + 0.2:
                continue
            kx, kz = P(1548, 172)
            if math.hypot(x - kx, z - kz) < 8.5 or math.hypot(x - P(1560, 292)[0], z - P(1560, 292)[1]) < 8:
                continue
            gap = 5.4
        else:
            out = max(X0 - x, x - X0 - (NX - 1) * ST, Z0 - z, z - NORTH[0])
            south = z > NORTH[0]
            if x < P(1060, 0)[0] and z < P(0, 440)[1] and out < 150:
                continue                                    # the big wood has its own
            if perlin(np.array([x * 0.012]), np.array([z * 0.012]), 9)[0] < (0.10 if south else -0.16):
                continue                                    # meadows and fields between the woods
            gap = 6.0 + 0.045 * out
        if not grid.ok(x, z, gap):
            continue
        grid.add(x, z)
        q = u(0, 1)
        kind = 1 if q < 0.35 else 0 if q < 0.65 else 2 if q < 0.85 else 3
        put("tree%d" % kind, x, z, u(0.95, 1.35))
        if ing:
            room.add(x, z, 1.3, True)
            litter.append((x, z, 3.2, 0.9))
            spots.append((x, z, 2.4, 0.5))

    # --- bushes: the edge of the wood, hedges at the border, by the water, in the village gardens
    n_b = 0
    for x, z in r.uniform((X0 + 2, Z0 + 2), (X0 + (NX - 5) * ST, NORTH[0] - 2.0), (15000, 2)):
        wd, w_ = val("wood", x, z), val("wood_d", x, z)
        e = val(H, x, z) - WATER
        m = val("marsh", x, z)
        edge = max(0, 1 - abs(w_ - 0.5) / 3.2)
        g = val(glade, x, z)
        rim = 1.0 if (0.05 < g < 0.6 and wd > 0.3) else 0.0
        border = not inside(x, z, -1.2, True)
        c = max(0.55 * edge, 0.6 * rim, 0.80 * border, 0.10 * (wd > 0.7), 0.09 * (m > 0.6 and e > 0.14), 0.030 * (wd < 0.1 and m < 0.1), 0.28 * float(val(di, x, z) > 0.03), 0.16 * val("hills", x, z))
        if u(0, 1) > c or val(way, x, z) < 2.0 or val(dry, x, z) < 2.4 or val("grav", x, z) > 0.05 or val(crops, x, z) > -1.2 or e < 0.12 or val("yard_d", x, z) < 2.2:
            continue
        if not room.free(x, z, 1.4 if not border else 0.9):
            continue
        room.add(x, z, 1.05, True)
        kind = 0 if (m > 0.5 or wd > 0.7) and u(0, 1) < 0.8 else int(r.integers(0, 3))
        put("bush%d" % kind, x, z, u(0.8, 1.35) * (1.12 if border else 1))
        spots.append((x, z, 2.1, 1.0))
        n_b += 1
    for x, z in ((-11.45, -9.3), (-11.4, 1.6), (-10.8, 5.5), (11.4, -8.4), (11.6, 6.8), (5.6, -9.4), (2.4, -11.15)):
        # (the first stood before the bus's face: it is planted behind the bus, its old place stays clear)
        px, pz = (-11.75, 0.1) if z == -9.3 else (x, z)
        put("bush%d" % int(r.integers(0, 3)), px, pz, u(0.85, 1.15))
        room.add(x, z, 1.1, True)

    # --- nettles, burdock, ferns, wild garlic
    def patch(cx, cz, rad, n):
        for _ in range(n):
            a, d = u(0, 2 * math.pi), math.sqrt(u(0, 1)) * rad
            x, z = cx + math.cos(a) * d, cz + math.sin(a) * d
            if val(way, x, z) > 1.0 and val("grav", x, z) < 0.1 and val(crops, x, z) < -0.3:
                put("nettle", x, z, u(0.6, 1.2) * (1 - 0.3 * d / rad))
        spots.append((cx, cz, rad + 1, 1.6))
    k = 0
    for x, z in r.uniform((PLAY[0], PLAY[1]), (PLAY[2], NORTH[1]), (2500, 2)):
        if k >= 62:
            break
        near = min(abs(h["out"][int((z - Z0) / ST), int((x - X0) / ST)] - 1.2) for h in L["houses"].values())
        c = max(0.9 * (near < 0.8), 0.45 * (abs(val("wood_d", x, z) + 1.5) < 2), 0.4 * float(val(di, x, z) > 0.1), 0.04)
        if u(0, 1) > c or val(way, x, z) < 2.2 or val("grav", x, z) > 0.02 or val(crops, x, z) > -1.5 or val("yard_d", x, z) < 1.5 or val(H, x, z) < WATER + 0.25 or not room.free(x, z, 0.8):
            continue
        q = u(0.9, 2.0)
        room.add(x, z, q * 0.5, True)
        patch(x, z, q, int(q * q * 9))
        k += 1
    x0, z0 = P(*RUIN)
    for _ in range(420):
        a, d = u(0, 2 * math.pi), u(4.3, 8.0)
        x, z = x0 + math.cos(a) * d, z0 + math.sin(a) * d
        if val(way, x, z) > 1.2:
            put("nettle", x, z, u(0.6, 1.2))
    k = 0
    for x, z in r.uniform((PLAY[0], PLAY[1]), (PLAY[2], NORTH[1]), (12000, 2)):
        if k >= 560:
            break
        w_ = val("wood_d", x, z)
        c = max(0.6 * (-5 < w_ < 0), 0.5 * (1.4 < val(way, x, z) < 3.4), 0.7 * float(0.02 < val(di, x, z) < 0.4), 0.5 * (1.9 < val(dry, x, z) < 4.0 and w_ < 0), 0.02)
        if u(0, 1) > c or val(way, x, z) < 1.4 or val("wood", x, z) > 0.8 or val("grav", x, z) > 0.02 or val(crops, x, z) > -0.6 or val("yard_d", x, z) < 0.8 or val(H, x, z) < WATER + 0.12 or not room.free(x, z, 0.55):
            continue
        room.add(x, z, 0.45, True)
        put("burdock", x, z, u(0.8, 1.3))
        spots.append((x, z, 1.0, 1.4))
        k += 1
    for x, z in r.uniform((X0 + 2, Z0 + 2), (P(1050, 0)[0], P(0, 440)[1]), (24000, 2)):
        wd = val("wood", x, z)
        if wd < 0.5 or val(way, x, z) < 1.0 or val(dry, x, z) < 1.7 or val(glade, x, z) > 0.55 or not room.free(x, z, 0.3):
            continue
        n = val("fern_n", x, z)
        g = n + 0.35 * float(smooth(7, 2.5, val(dry, x, z)))
        if g > 0.10:
            put("garlic", x, z, u(0.8, 1.35))
            if u(0, 1) < 0.12:
                spots.append((x, z, 0.9, 1.0))
        elif n < -0.12 and u(0, 1) < 0.55:
            put("fern", x, z, u(0.8, 1.45))
    # weeds the mower doesn't reach in our yard
    for _ in range(90):
        x, z = u(-12.5, 12.5), u(-9.9, -8.9)
        if u(0, 1) < 0.5:
            z = u(-9.8, 8.8)
            x = (12.0 + u(-0.6, 0.3)) * (1 if u(0, 1) < 0.5 else -1)
        if room.free(x, z, 0.5) and L["ypath"][int((z - Z0) / ST), int((x - X0) / ST)] < 0.05:
            put("nettle" if u(0, 1) < 0.5 else "burdock", x, z, u(0.7, 1.1))

    # --- the marsh's plants
    for x in np.arange(P(1060, 0)[0], X0 + (NX - 2) * ST, 1.05):
        for z in np.arange(P(0, 372)[1], P(0, 756)[1], 1.05):
            a, b = x + u(-0.45, 0.45), z + u(-0.45, 0.45)
            if val("marsh", a, b) < 0.35:
                continue
            e = val(H, a, b) - WATER
            if -0.30 < e < 0.06 and val("reed_n", a, b) > -0.10 and u(0, 1) < 0.85 and val(way, a, b) > 1.2 and room.free(a, b, 0.0) and val("walk_d", a, b) > 0.85:
                put("reed%d" % int(r.integers(0, 2)), a, b, u(0.85, 1.15))
                if e > -0.03 and u(0, 1) < 0.15:
                    spots.append((a, b, 0.9, 0.9))
    for x, z in r.uniform(P(1060, 372), P(1720, 756), (52000, 2)):
        if x > X0 + (NX - 2) * ST or val("marsh", x, z) < 0.4 or val("walk_d", x, z) < 0.9 or val(way, x, z) < 1.2:
            continue
        e = val(H, x, z) - WATER
        n = val("cat_n", x, z)
        if -0.36 < e < -0.06 and n > 0.10 and len(S.get("cattail", [])) < 1300:
            put("cattail", x, z, u(0.8, 1.15))
        elif -0.02 < e < 0.12 and n < -0.05 and len(S.get("tussock", [])) < 900 and room.free(x, z, 0.5):
            put("tussock", x, z, u(0.8, 1.25))
            room.add(x, z, 0.35, True)
            spots.append((x, z, 0.9, 1.7))
        elif e < -0.25 and n > -0.05 and len(S.get("lily0", [])) + len(S.get("lily1", [])) < 460:
            put("lily%d" % (1 if u(0, 1) < 0.3 else 0), x, z, u(0.8, 1.3))
    # reeds and tussocks at the slow end of the brook
    for q in range(int(len(br.p) * 0.52), len(br.p), 5):
        for s in (-1, 1):
            p, d = br.p[q], br.d[q]
            w_ = L["brook_hw"][q] + u(-0.15, 0.5)
            x, z = p[0] - s * d[1] * w_, p[1] + s * d[0] * w_
            if val(way, x, z) < 3.0 or u(0, 1) < 0.62:
                continue
            put("reed%d" % int(r.integers(0, 2)) if u(0, 1) < 0.55 else "tussock", x, z, u(0.65, 0.95))

    # --- crops
    def rows(name, gap, step, jit):
        a = area(polygon(name) if name in FIELDS else W(VINES))
        poly = polygon(name) if name in FIELDS else W(VINES)
        d = poly[1] - poly[0] if name != "buza" else poly[2] - poly[1]
        if name in ("napraforgo", "veteny"):
            d = poly[2] - poly[1]
        d = d / np.hypot(*d)
        n = np.array([-d[1], d[0]])
        c = poly.mean(0)
        for i in np.arange(-30, 30, gap):
            for j in np.arange(-32, 32, step):
                q = c + n * i + d * (j + u(-jit, jit) * step) + n * u(-jit, jit) * gap * 0.3
                if a[int(np.clip((q[1] - Z0) / ST, 0, NZ - 1)), int(np.clip((q[0] - X0) / ST, 0, NX - 1))] > 0.35:
                    yield q[0], q[1], math.atan2(d[0], d[1])
    for x, z, a in rows("buza", 0.42, 0.42, 0.45):
        if room.free(x, z, 0.0):
            u(0.86, 1.10), u(0, 1)                # (wheat stood here once: its dice are still thrown, so that all the rest stays where it is)
    corn = np.random.default_rng(1871)
    poly = polygon("buza")
    a, d = area(poly), poly[2] - poly[1]
    d = d / np.hypot(*d)
    n = np.array([-d[1], d[0]])
    for i in np.arange(-30, 30, 0.86):
        for j in np.arange(-32, 32, 0.36):
            x, z = poly.mean(0) + n * i + d * (j + corn.uniform(-0.05, 0.05)) + n * corn.uniform(-0.05, 0.05)
            turn, size, lost = corn.uniform(0, 2 * math.pi), corn.uniform(0.86, 1.10), corn.random() < 0.05
            if not lost and a[int(np.clip((z - Z0) / ST, 0, NZ - 1)), int(np.clip((x - X0) / ST, 0, NX - 1))] > 0.45 and room.free(x, z, 0.12):
                put("kukorica", x, z, size, turn)
    for x, z, a in rows("napraforgo", 0.95, 0.62, 0.15):
        if not room.free(x, z, 0.25):
            continue
        put("napraforgo", x, z, u(0.85, 1.15), math.pi / 2 + u(-0.35, 0.35))       # they look east in the evening already
        if u(0, 1) < 0.12:
            spots.append((x, z, 0.8, 0.8))
    for x, z, a in rows("veteny", 0.9, 0.55, 0.12):
        if not room.free(x, z, 0.25):
            continue
        put("kaposzta", x, z, u(0.8, 1.2))
        if u(0, 1) < 0.3:
            spots.append((x, z, 0.7, 1.8))
    for x, z, a in rows("szolo", 2.1, 1.6, 0.0):
        put("szolo", x, z, u(0.92, 1.06), a)
    for x, z in r.uniform(P(570, 798), P(670, 880), (500, 2)):
        if L["crop"]["ugar"][int((z - Z0) / ST), int((x - X0) / ST)] > 0.4 and u(0, 1) < 0.5:
            put("burdock" if u(0, 1) < 0.25 else "nettle", x, z, u(0.45, 0.8))
    # snails sit along the brook, the ditch, the boardwalk, round the walls
    for q in range(0, len(br.p), 10):
        for s in (-1, 1):
            p, d = br.p[q], br.d[q]
            spots.append((p[0] - s * d[1] * 2.3, p[1] + s * d[0] * 2.3, 1.2, 1.3))
    for q in range(16, len(dline.p), 8):
        for s in (-1, 1):
            p, d = dline.p[q], dline.d[q]
            spots.append((p[0] - s * d[1] * 1.5, p[1] + s * d[0] * 1.5, 1.1, 1.3))
    for q in range(16, len(walk.p), 16):
        spots.append((*walk.p[q], 1.4, 0.9))
    for h in L["houses"].values():
        c, s = math.cos(h["a"]), math.sin(h["a"])
        for t in np.linspace(0, 2 * math.pi, 18, endpoint=False):
            a, b = np.clip(1.5 * math.cos(t), -1, 1) * (h["hw"] + 0.7), np.clip(1.5 * math.sin(t), -1, 1) * (h["hd"] + 0.7)
            spots.append((h["x"] + a * c + b * s, h["z"] - a * s + b * c, 1.0, 1.1))
    for name in ("kut", "kazal1", "kazal2", "kazal3", "rom", "kaptarak", "kereszt"):
        spots.append((*PLACES[name], 3.2, 1.5))
    L.update(S=S, room=room, spots=spots, litter=litter, n_in=n_in)


def plant_south(L):
    """The same for the lower valley; whatever stood along the old border goes."""
    r = np.random.default_rng(2026)
    u = lambda a, b: float(r.uniform(a, b))
    S, H = L["S"], L["H"]
    x1, z1, end = X0 + (NX - 1) * ST, Z0 + (NZ - 1) * ST, 13.5
    for kind in S:
        S[kind] = [q for q in S[kind] if q[1] <= end or not X0 < q[0] < x1 and q[1] <= 150]
    spots = L["spots"] = [q for q in L["spots"] if q[1] <= end or min(math.hypot(q[0] - h["x"], q[1] - h["z"]) for h in L["houses"].values()) < 9]
    litter = L["litter"] = [q for q in L["litter"] if q[1] <= end]
    room = Room()
    for q in L["room"].all:
        if q[1] <= end or not q[3]:
            room.add(*q)
    L["room"] = room

    def put(kind, x, z, s, a=None):
        S.setdefault(kind, []).append((x, z, u(0, 2 * math.pi) if a is None else a, s))

    def val(A, x, z):
        A = L[A] if isinstance(A, str) else A
        return float(A[min(NZ - 1, max(0, int(round((z - Z0) / ST)))), min(NX - 1, max(0, int(round((x - X0) / ST))))])
    ing = lambda x, z: X0 < x < x1 and end < z < z1
    way = np.minimum(L["road_d"], L["path_d"])
    crops = np.max(np.stack(list(L["crop"].values())), 0)
    sd, rd, hill, lq = L["stream_d"], L["rail_d"], L["hill_d"], L["lake_q"]
    cx, cz, top, _, foot = CASTLE
    wet = lambda x, z: val(lq, x, z) < 1.6 and val(H, x, z) < LAKE + 0.22
    # taken
    for p in L["rail"].p[::4]:
        room.add(p[0], p[1], 1.7)
    for x, z, q in ((*WHEEL, 4.2), (PLACES["to_part"][0] - 2.0, PLACES["to_part"][1] + 2.0, 4.5), (*PLACES["kazal4"], 2.6), (*PLACES["kazal5"], 2.6), (*PLACES["sorompo"], 5.0), (L["rail"].p[0][0] - 1.5, L["rail"].p[0][1] + 0.5, 3.0), (L["rail"].p[-1][0], L["rail"].p[-1][1] + 4, 9.0)):
        room.add(x, z, q)
    h = L["houses"]["allomas"]
    for o in np.arange(-7.5, 10, 2.5):
        room.add(h["x"] + o, h["z"] + 4.6, 1.8)
    # --- woods
    grid = Spread()
    for kind in ("tree0", "tree1", "tree2", "tree3", "tree4", "tree5"):
        for x, z, _, _ in S.get(kind, ()):
            grid.add(x, z)
    for x, z in np.vstack([r.uniform((X0, 30), (x1, z1), (15000, 2)), r.uniform((X0 - 170, 60), (x1 + 170, z1 + 170), (26000, 2))]):
        if ing(x, z):
            d = val(hill, x, z)
            slope = top + 4 < d < foot + 3 and (z > cz + 4 or x > cx + 16)         # the castle is seen from the village
            strip = not inside(x, z, -1.5)
            w_ = val("wood", x, z)
            if w_ < 0.55 and not slope and not strip:
                continue
            if val(way, x, z) < 2.6 or val(sd, x, z) < 2.9 or val(rd, x, z) < 3.4 or val(crops, x, z) > -2.0 or wet(x, z) or d < top + 3 or not room.free(x, z, 1.4):
                continue
            gap = 5.6 + 2.2 * max(0.0, float(perlin(np.array([x * 0.05]), np.array([z * 0.05]), 7)[0])) + (2.5 if slope else 0)
        elif X0 < x < x1 and z <= end:
            continue
        else:
            out = max(X0 - x, x - x1, z - z1)
            if z < 150 and not X0 < x < x1:
                continue                                    # (these are there already)
            if perlin(np.array([x * 0.012]), np.array([z * 0.012]), 9)[0] < 0.0:
                continue
            gap = 6.0 + 0.045 * out
        if not grid.ok(x, z, gap):
            continue
        grid.add(x, z)
        q = u(0, 1)
        kind = 2 if q < 0.35 else 1 if q < 0.65 else 0 if q < 0.86 else 3
        put("tree%d" % kind, x, z, (u(0.95, 1.3), u(0.95, 1.25), u(1.0, 1.4), u(0.9, 1.3))[kind])
        if ing(x, z):
            room.add(x, z, 1.3, True)
            litter.append((x, z, 3.2, 0.95))
            spots.append((x, z, 2.4, 0.55))
    for x, z in r.uniform((X0, 100), (x1, PLAY[3]), (2600, 2)):
        if val("wood", x, z) < 0.4 or val(way, x, z) < 1.8 or val(sd, x, z) < 2.5 or val(rd, x, z) < 3 or wet(x, z) or val(hill, x, z) < foot or not grid.ok(x, z, 2.7) or not room.free(x, z, 1.0):
            continue
        grid.add(x, z)
        put("tree3", x, z, u(0.55, 1.0))
        room.add(x, z, 0.8, True)
        litter.append((x, z, 1.8, 0.7))
    # --- the orchard, trees between the fields, willows by the water, poplars at the line
    ox, oz = PLACES["gyumolcsos"]
    for i in range(5):
        for j in range(4):
            x, z = ox + (i - 2) * 4.9 + u(-0.3, 0.3), oz + (j - 1.5) * 5.1 + u(-0.3, 0.3)
            if val(way, x, z) > 2.2 and room.free(x, z, 1.0) and u(0, 1) > 0.08:
                put("tree1", x, z, u(0.36, 0.46))
                room.add(x, z, 1.1, True)
                litter.append((x, z, 1.9, 0.45))
                spots.append((x, z, 1.9, 1.0))
    for x, z, kind, s_ in ((-141, 33, 0, 1.3), (-101, 33, 1, 1.15), (-33, 25, 0, 1.25), (-28, 27.5, 3, 1.0), (62, 62, 0, 1.3), (57, 74, 1, 1.0), (96.3, 20, 1, 1.0), (96.8, 29, 1, 1.1), (97.5, 38, 1, 0.95), (28, 27, 0, 1.2), (35, 112, 0, 1.3), (30, 131, 1, 1.15), (-24, 88, 0, 1.3), (-30, 80, 1, 0.9),
                           (13.5, 45 - 7, 3, 1.2), (-6.5, 118 - 30, 3, 0.9), (118, 88, 1, 1.1), (112, 80, 3, 1.2), (-160, 60, 1, 1.2), (-6.5, 103.5, 0, 1.1), (18, 113, 3, 1.2)):
        if room.free(x, z, 0.6) and val(way, x, z) > 1.8 and val(rd, x, z) > 3:
            put("tree%d" % kind, x, z, s_)
            room.add(x, z, 1.6 if kind != 3 else 0.9, True)
            litter.append((x, z, 5.0 if kind != 3 else 2.0, 0.8))
            spots.append((x, z, 3.6, 0.9))
        else:
            print("  no room for a tree at", x, z, "(south)")
    for i in range(0, 200):
        a = i / 200 * 2 * math.pi
        R = LAKE_AT[2] * 1.25
        t = np.linspace(0.5, 1.6, 80)
        px, pz = LAKE_AT[0] + np.cos(a) * R * t, LAKE_AT[1] + np.sin(a) * R * t
        q = lake_q(px, pz)
        k = int(np.argmin(np.abs(q - u(1.05, 1.16))))
        x, z = px[k], pz[k]
        if i % 3 == 0 and val(way, x, z) > 2.2 and val(rd, x, z) > 4 and room.free(x, z, 1.7) and grid.ok(x, z, 9.0) and math.hypot(x - PLACES["to_part"][0], z - PLACES["to_part"][1]) > 10:
            grid.add(x, z)
            put("tree5", x, z, u(0.95, 1.4))
            room.add(x, z, 1.4, True)
            litter.append((x, z, 3.0, 0.5))
            spots.append((x, z, 2.6, 1.2))
        if i % 2 == 0:
            spots.append((x, z, 1.4, 1.25))
    ln = L["stream"]
    for q in range(40, len(ln.p) - 60, int(6.0 / 0.25)):
        for s_ in (-1, 1):
            p, d = ln.p[q], ln.d[q]
            o = u(3.0, 4.4)
            x, z = p[0] - s_ * d[1] * o, p[1] + s_ * d[0] * o
            spots.append((p[0] - s_ * d[1] * 2.3, p[1] + s_ * d[0] * 2.3, 1.3, 1.3))
            if val("wood", x, z) > 0.3 or val(way, x, z) < 3.4 or u(0, 1) < 0.45 or not room.free(x, z, 1.6) or not grid.ok(x, z, 5):
                continue
            grid.add(x, z)
            put("tree5", x, z, u(0.9, 1.3))
            room.add(x, z, 1.4, True)
            spots.append((x, z, 2.4, 1.1))
    rl = L["rail"]
    for q in range(int(18 / 0.25), int(88 / 0.25), int(9 / 0.25)):
        p, d = rl.p[q], rl.d[q]
        x, z = p[0] + d[1] * 5.2, p[1] - d[0] * 5.2
        if room.free(x, z, 0.7) and val(way, x, z) > 2.4:
            put("tree4", x, z, u(0.80, 1.05))
            room.add(x, z, 0.9, True)
            spots.append((x, z, 1.8, 0.9))
    x, z, _ = ISLE
    put("tree5", x + 1.4, z - 0.8, 1.35)
    room.add(x + 1.4, z - 0.8, 1.4, True)
    put("tree3", x - 3.0, z + 1.6, 0.8)
    room.add(x - 3.0, z + 1.6, 0.8, True)
    spots.append((x, z, 6.0, 1.6))
    # --- bushes
    for x, z in r.uniform((X0 + 2, end), (X0 + (NX - 5) * ST, z1 - 2.0), (15000, 2)):
        wd, w_ = val("wood", x, z), val("wood_d", x, z)
        d = val(hill, x, z)
        border = not inside(x, z, -1.2)
        shore = 1.02 < val(lq, x, z) < 1.22
        on_hill = top + 1.5 < d < foot
        c = max(0.5 * max(0, 1 - abs(w_ - 0.5) / 3.2), 0.80 * border, 0.09 * (wd > 0.7), 0.030 * (wd < 0.1), 0.10 * shore, 0.10 * on_hill, 0.16 * (2.4 < val(rd, x, z) < 5.5), 0.10 * (2.2 < val(sd, x, z) < 4.5))
        if u(0, 1) > c or val(way, x, z) < 2.0 or val(sd, x, z) < 2.3 or val(rd, x, z) < 2.4 or val("grav", x, z) > 0.05 or val(crops, x, z) > -1.2 or wet(x, z) or val("yard_d", x, z) < 2.2 or d < top + 1:
            continue
        if not room.free(x, z, 1.4 if not border else 0.9):
            continue
        room.add(x, z, 1.05, True)
        kind = 0 if (shore or wd > 0.7) and u(0, 1) < 0.8 else int(r.integers(0, 3))
        put("bush%d" % kind, x, z, u(0.8, 1.35) * (1.12 if border else 1))
        spots.append((x, z, 2.1, 1.0))
    for a, d in ((0.4, 3.0), (2.2, 4.6), (3.6, 4.2), (5.2, 4.8)):
        x, z = ISLE[0] + math.cos(a) * d, ISLE[1] + math.sin(a) * d
        put("bush%d" % int(r.integers(0, 3)), x, z, u(0.75, 1.05))
        room.add(x, z, 1.0, True)

    # --- nettles, burdock, ferns, wild garlic
    def patch(cx_, cz_, rad, n):
        for _ in range(n):
            a, d = u(0, 2 * math.pi), math.sqrt(u(0, 1)) * rad
            x, z = cx_ + math.cos(a) * d, cz_ + math.sin(a) * d
            if val(way, x, z) > 1.0 and val("grav", x, z) < 0.1 and val(crops, x, z) < -0.3 and val(rd, x, z) > 1.7 and not wet(x, z):
                put("nettle", x, z, u(0.6, 1.2) * (1 - 0.3 * d / rad))
        spots.append((cx_, cz_, rad + 1, 1.6))
    k = 0
    south = [h for h in L["houses"].values() if h["z"] > 20]
    for x, z in r.uniform((PLAY[0], end), (PLAY[2], PLAY[3]), (3000, 2)):
        if k >= 60:
            break
        near = min(abs(h["out"][int((z - Z0) / ST), int((x - X0) / ST)] - 1.2) for h in south)
        d = val(hill, x, z)
        c = max(0.9 * (near < 0.8), 0.45 * (abs(val("wood_d", x, z) + 1.5) < 2), 0.25 * (2.2 < val(rd, x, z) < 4), 0.30 * (top + 1 < d < top + 8), 0.05)
        if u(0, 1) > c or val(way, x, z) < 2.2 or val("grav", x, z) > 0.02 or val(crops, x, z) > -1.5 or wet(x, z) or val(sd, x, z) < 2.2 or not room.free(x, z, 0.8):
            continue
        q = u(0.9, 2.0)
        room.add(x, z, q * 0.5, True)
        patch(x, z, q, int(q * q * 9))
        k += 1
    for _ in range(9):                                          # in the castle's corners
        a, d = u(0, 2 * math.pi), u(8.5, 11.5)
        patch(cx + math.cos(a) * d, cz + math.sin(a) * d, u(0.7, 1.2), 9)
    k = 0
    for x, z in r.uniform((PLAY[0], end), (PLAY[2], PLAY[3]), (12000, 2)):
        if k >= 480:
            break
        w_ = val("wood_d", x, z)
        c = max(0.6 * (-5 < w_ < 0), 0.5 * (1.4 < val(way, x, z) < 3.4), 0.6 * (1.9 < val(sd, x, z) < 4.0), 0.5 * (1.02 < val(lq, x, z) < 1.2), 0.45 * (1.8 < val(rd, x, z) < 3.4), 0.02)
        if u(0, 1) > c or val(way, x, z) < 1.4 or val("wood", x, z) > 0.8 or val("grav", x, z) > 0.02 or val(crops, x, z) > -0.6 or wet(x, z) or val(sd, x, z) < 1.8 or not room.free(x, z, 0.55):
            continue
        room.add(x, z, 0.45, True)
        put("burdock", x, z, u(0.8, 1.3))
        spots.append((x, z, 1.0, 1.4))
        k += 1
    for x, z in r.uniform((X0 + 2, 100), (x1 - 2, z1 - 20), (22000, 2)):
        if val("wood", x, z) < 0.5 or val(way, x, z) < 1.0 or val(sd, x, z) < 1.7 or not room.free(x, z, 0.3) or val(hill, x, z) < foot - 6:
            continue
        n = val("fern_n", x, z)
        if n > 0.16:
            put("garlic", x, z, u(0.8, 1.35))
            if u(0, 1) < 0.12:
                spots.append((x, z, 0.9, 1.0))
        elif n < -0.10 and u(0, 1) < 0.55:
            put("fern", x, z, u(0.8, 1.45))
    # --- the lake's plants: reeds round the western and southern shore and the island, open water at the pier
    px, pz = PLACES["to_part"]
    for x in np.arange(LAKE_AT[0] - 62, LAKE_AT[0] + 60, 1.05):
        for z in np.arange(LAKE_AT[1] - 46, LAKE_AT[1] + 46, 1.05):
            a, b = x + u(-0.45, 0.45), z + u(-0.45, 0.45)
            if val(lq, a, b) > 1.25:
                continue
            e = val(H, a, b) - LAKE
            west = smooth(-0.1, 0.5, val("reed_n", a, b) + 0.35 * smooth(-90, -130, a) + 0.25 * smooth(112, 132, b) - 0.9 * smooth(26, 12, math.hypot(a - px, b - pz)))
            if -0.42 < e < 0.05 and u(0, 1) < 0.85 * west and val(way, a, b) > 1.2 and val(sd, a, b) > 2.0:
                put("reed%d" % int(r.integers(0, 2)), a, b, u(0.85, 1.2))
                if e > -0.05 and u(0, 1) < 0.2:
                    spots.append((a, b, 0.9, 1.0))
            n = val("cat_n", a, b)
            if -0.55 < e < -0.08 and n > 0.12 and u(0, 1) < 0.5 and math.hypot(a - px, b - pz) > 12:
                put("cattail", a, b, u(0.8, 1.15))
            elif -1.5 < e < -0.40 and n < -0.10 and u(0, 1) < 0.22 and math.hypot(a - px, b - pz) > 14 and len([1 for _ in ()]) == 0:
                put("lily%d" % (1 if u(0, 1) < 0.3 else 0), a, b, u(0.8, 1.3))
            elif 0.02 < e < 0.16 and u(0, 1) < 0.06 and room.free(a, b, 0.5):
                put("tussock", a, b, u(0.8, 1.2))
                room.add(a, b, 0.35, True)
                spots.append((a, b, 0.9, 1.6))
    # snails along the line, the castle's walls and the way up to it
    for q in range(20, len(rl.p) - 10, 14):
        for s_ in (-1, 1):
            p, d = rl.p[q], rl.d[q]
            spots.append((p[0] - s_ * d[1] * 2.4, p[1] + s_ * d[0] * 2.4, 1.2, 1.0))
    for a in np.linspace(0, 2 * math.pi, 26, endpoint=False):
        spots.append((cx + math.cos(a) * (top - 0.6), cz + math.sin(a) * (top - 0.6), 1.6, 1.6))
    for name in ("kazal4", "kazal5", "sorompo", "banya"):
        spots.append((*PLACES[name], 3.2, 1.4))
    vp = L["paths"]["varut"]
    for q in range(30, len(vp.p), 20):
        spots.append((vp.p[q][0] + vp.d[q][1] * 1.9, vp.p[q][1] - vp.d[q][0] * 1.9, 1.1, 1.1))


STAGE = (2.6, -21.5, 3.5, 2.2, 5.4)          # the festival's stage by the church: middle, half its width and depth, how deep the lawn before it is


def clear_stage(L):
    """No bushes and weeds where the stage stands, nor among the benches in front of it."""
    x, z, hw, hd, lawn = STAGE

    def there(q, m):
        return abs(q[0] - x) < hw + m and z - hd - m < q[1] < z + hd + lawn + m * 0.5
    for kind, l in L["S"].items():
        m = 1.5 if kind.startswith(("tree", "bush", "snag")) else 0.15
        L["S"][kind] = [q for q in l if not there(q, m)]
    L["spots"] = [q for q in L["spots"] if not (abs(q[0] - x) < hw + 0.2 and abs(q[1] - z) < hd + 0.2)]


def clear_late(L):
    """The same for the water tower and the radio station."""
    gone = 0
    for name, boxes in LATE.items():
        h = L["houses"][name]
        c, s = math.cos(h["a"]), math.sin(h["a"])

        def at(q):
            dx, dz = q[0] - h["x"], q[1] - h["z"]
            return dx * c - dz * s, dx * s + dz * c
        for tall, low in boxes:
            within = lambda q, b: b[0] < at(q)[0] < b[2] and b[1] < at(q)[1] < b[3]
            for kind, l in L["S"].items():
                b = tall if kind.startswith(("tree", "bush", "snag")) else low
                L["S"][kind] = [q for q in l if not within(q, b)]
                gone += len(l) - len(L["S"][kind])
            L["spots"] = [q for q in L["spots"] if not within(q, low)]
    print("cut down for the tower and the station:", gone)


def sprinklers(L):
    """Where a sprinkler stands on the open land once the water tower holds water again: away from the ways, the woods
    and the brooks, and where snails like it."""
    r = np.random.default_rng(31)
    val = lambda A, x, z: float(A[min(NZ - 1, max(0, int(round((z - Z0) / ST)))), min(NX - 1, max(0, int(round((x - X0) / ST))))])
    crop = np.max(np.stack([L["crop"][k] for k in ("buza", "napraforgo")]), 0)
    way = np.minimum(L["road_d"], L["path_d"])
    tall = np.array([q[:2] for k, l in L["S"].items() if k.startswith(("tree", "bush", "snag")) for q in l])
    trees, eat = cKDTree(tall), cKDTree(np.array([q[:2] for q in L["spots"]]))
    good = []
    for x, z in r.uniform((PLAY[0] + 10, PLAY[1] + 10), (PLAY[2] - 10, PLAY[3] - 10), (9000, 2)):
        if val(L["wood"], x, z) > 0.05 or val(L["marsh"], x, z) > 0.05 or val(crop, x, z) > 0.1 or val(way, x, z) < 5.0:
            continue
        if min(val(L[k], x, z) for k in ("brook_d", "stream_d", "rail_d")) < 7.0 or val(L["lake_q"], x, z) < 1.25 or val(L["yard_d"], x, z) < 6.0:
            continue
        if any(math.hypot(x - h["x"], z - h["z"]) < 11.0 for h in L["houses"].values()) or any(math.hypot(x - P(v[0], v[1])[0], z - P(v[0], v[1])[1]) < 11.0 for v in VANS.values()):
            continue
        y = [float(at_grid(L["H"], x + a, z + b)) for a, b in ((-4, 0), (4, 0), (0, -4), (0, 4))]
        if max(y) - min(y) > 1.1 or trees.query((x, z))[0] < 4.5:
            continue
        good.append((len(eat.query_ball_point((x, z), 7.0)), x, z))
    out = []
    for _, x, z in sorted(good, reverse=True):
        if all(math.hypot(x - a, z - b) > 23.0 for a, b in out):
            out.append((x, z))
    print("sprinklers", len(out), "of", len(good), [(round(x), round(z)) for x, z in out])
    return out


# how high the plants of nature.glb grow at their own size
TALL = {"tree0": 10.7, "tree1": 11.6, "tree2": 16.3, "tree3": 6.4, "tree4": 21.9, "tree5": 6.4, "snag": 8.6, "bush0": 3.8, "bush1": 3.2, "bush2": 3.5}


def clear_view(L):
    """The lookout looks out: on the side of the village nothing grows up into its view."""
    h = L["houses"]["kilato"]
    eye = float(h["y"]) + 5.2 + 1.1
    look = math.atan2(-35 - h["z"], -h["x"])          # to the middle of the village; 1.5 m up there one still has to be seen
    gone = 0

    def there(kind, q):
        x, z, _, s = q
        d = math.hypot(x - h["x"], z - h["z"])
        off = (math.atan2(z - h["z"], x - h["x"]) - look + math.pi) % (2 * math.pi) - math.pi        # to the west more than 0
        if d > 118.0 or not -0.98 < off < 0.95 or (off > 0.32 and d > 30.0):
            return False
        return float(at_grid(L["H"], x, z)) + TALL[kind] * s > eye - (eye - 1.5) * d / 175.0
    for kind in TALL:
        l = L["S"].get(kind, [])
        L["S"][kind] = [q for q in l if not there(kind, q)]
        gone += len(l) - len(L["S"][kind])
    print("cut down for the lookout:", gone)


# ------------------------------------------------------------------ maps for the plants' shaders and the snails

def cover(L):
    m = L["mix"].astype(float)
    s = np.maximum(m.sum(-1), 0.01)
    g = m[..., 1] / s
    free = (1 - L["puddle"]) * (1 - L["deep"])
    crop = np.max(np.stack([L["crop"][k] for k in ("buza", "napraforgo", "szantas", "szantas2", "veteny")]), 0)
    carpet = (1 - np.maximum(L["pad"], np.maximum(L["ypath"] * smooth(1.0, 0.0, L["yard_d"]), L["plot"]))) * smooth(0.55, -0.1, crop) * smooth(0.55, 0.95, L["walk_d"])
    grass = np.where((g > 0.12) & (free > 0.02), smooth(0.12, 0.72, g) * free * np.clip(carpet, 0, 1), 0)
    # long grass: along the edge of the wood, the ditch, banks, fences, the marsh, and where nobody mows
    n = fbm(0.05, 2, 111)
    yd = L["yard_d"]
    fence = np.minimum(np.minimum(np.abs(np.abs(X) - 12.0), np.abs(Z + 10.0)), np.abs(Z - 9.0))
    tall = 0.8 * smooth(1.2, 0.2, fence) * (yd < 1.4)
    out = smooth(0.5, 2.5, yd)
    q = L["brook_d"]
    tall = np.maximum(tall, out * np.max(np.stack([
        0.70 * smooth(3.2, 0.0, np.abs(L["wood_d"] + 1.2)), 0.95 * smooth(0.02, 0.35, L["ditch"]), 0.9 * smooth(1.6, 2.1, q) * smooth(4.2, 2.8, q),
        smooth(0.24, 0.04, L["H"] - WATER) * smooth(0.1, 0.5, L["marsh"]), 0.55 * smooth(0.12, 0.45, n) * (1 - L["wood"]) * (1 - L["village"]), 0.8 * smooth(-1.4, -0.4, crop) * smooth(0.6, 0.0, crop),
        0.6 * smooth(0.6, 0.2, np.abs(L["glade"] - 0.5)) * L["wood"], 0.75 * smooth(1.0, 0.2, L["fence_d"]) * smooth(1.4, 2.2, np.minimum(L["road_d"], L["path_d"])), 0.8 * smooth(1.8, 0.8, np.minimum.reduce([h["out"] for h in L["houses"].values()])), 0.7 * smooth(0.9, 1.7, np.minimum(L["road_d"], 9)) * smooth(3.4, 2.2, L["road_d"])]), 0))
    # the hay round the stacks is mown
    q = L["lake_q"]
    tall = np.maximum(tall, np.where(q < 1.4, smooth(0.34, 0.08, L["H"] - LAKE) * smooth(1.35, 1.15, q) * 0.85, 0))
    q = L["stream_d"]
    tall = np.maximum(tall, 0.9 * smooth(1.5, 2.0, q) * smooth(4.0, 2.7, q))
    tall = np.maximum(tall, 0.8 * smooth(1.7, 2.3, L["rail_d"]) * smooth(5.0, 3.4, L["rail_d"]))
    for name in ("kazal1", "kazal2", "kazal3", "kazal4", "kazal5"):
        x, z = PLACES[name]
        tall *= smooth(5.0, 11.0, np.hypot(X - x, Z - z))
    tall = np.where(grass > 0.02, np.clip(tall, 0, 1), 0)
    flowers = np.where((grass > 0.02) & (L["wood"] < 0.25) & (L["marsh"] < 0.45) & (crop < -0.8), 1.0, 0) * np.where(yd < 0.5, ((np.abs(X) < 11.5) & (Z > -4) & (Z < 8) & (L["ypath"] < 0.05)).astype(float), 1.0)
    flowers = np.maximum(flowers, (L["glade"] > 0.55) * (grass > 0.02))
    leaf = np.clip(m[..., 2] / s * 1.3, 0, 1) * free * (1 - np.clip(m[..., 3], 0, 1))
    for x, z, r, k in L["litter"]:
        i0, i1 = max(0, int((x - r - X0) / ST)), min(NX - 1, int((x + r - X0) / ST) + 1)
        j0, j1 = max(0, int((z - r - Z0) / ST)), min(NZ - 1, int((z + r - Z0) / ST) + 1)
        if i1 <= i0 or j1 <= j0:
            continue
        d = np.hypot(X[j0:j1 + 1, i0:i1 + 1] - x, Z[j0:j1 + 1, i0:i1 + 1] - z) / r
        b = np.where(d < 1, 0.5 * (1 - d * d) * k * (free * (1 - np.clip(m[..., 3], 0, 1)))[j0:j1 + 1, i0:i1 + 1], 0)
        leaf[j0:j1 + 1, i0:i1 + 1] = np.maximum(leaf[j0:j1 + 1, i0:i1 + 1], b)
    L["field"] = np.stack([grass, tall, leaf, flowers], -1)
    # what snails like, on a 1 m grid, with how much of wood, marsh and village a place is
    ls = np.zeros(((NZ - 1) // 2, (NX - 1) // 2))
    cx, cz = X0 + np.arange(ls.shape[1]) + 0.5, Z0 + np.arange(ls.shape[0]) + 0.5
    CX, CZ = np.meshgrid(cx, cz)
    green = zoomed(np.clip(m[..., 1] + 0.8 * m[..., 2], 0, 1))
    ls = 0.10 * green
    for x, z, r, k in L["spots"]:
        i0, i1 = max(0, int(x - r - X0)), min(ls.shape[1], int(x + r - X0) + 1)
        j0, j1 = max(0, int(z - r - Z0)), min(ls.shape[0], int(z + r - Z0) + 1)
        if i1 <= i0 or j1 <= j0:
            continue
        d = np.hypot(CX[j0:j1, i0:i1] - x, CZ[j0:j1, i0:i1] - z)
        ls[j0:j1, i0:i1] = np.maximum(ls[j0:j1, i0:i1], np.where(d < r + 0.6, k / 1.8, 0))
    bad = np.maximum(zoomed(L["mix"][..., 3]) > 0.3, zoomed(L["puddle"]) > 0.6)
    ls = np.where(bad, 0, ls)
    ls = np.where(zoomed(((L["lake_q"] < 1.02) & (L["H"] < LAKE - 0.04)).astype(float)) > 0.5, 0, ls)
    L["zones"] = np.stack([zoomed(L["wood"] * (1 - 0.7 * L["glade"])), zoomed(np.maximum(L["marsh"], 0.55 * smooth(1.45, 1.0, L["lake_q"]))), zoomed(np.maximum(L["village"], smooth(3, 0, L["yard_d"]))), np.clip(ls, 0, 1)], -1)


def zoomed(A):
    """From the half-metre points to the middles of 1 m cells."""
    return (A[0:-1:2, 0:-1:2] + A[2::2, 0:-1:2] + A[0:-1:2, 2::2] + A[2::2, 2::2] + 4 * A[1::2, 1::2]) / 8.0


def water(L):
    """How high the water stands at every point (-99: none)."""
    wl = np.full(X.shape, -99.0)
    i = L["brook"].grid()[3]
    on = L["brook_d"] < L["brook_hw"][i] + 0.35
    wl[on] = L["brook_wl"][i][on]
    m = (L["marsh"] > 0.15) & ((L["H"] < WATER + 0.02) | (gaussian_filter((L["H"] < WATER).astype(float), 2) > 0.02))
    wl[m] = np.maximum(wl[m], WATER)
    i = L["stream"].grid()[3]
    on = L["stream_d"] < L["stream_hw"][i] + 0.35
    wl[on] = L["stream_wl"][i][on]
    m = (L["lake_q"] < 1.12) & (L["H"] < LAKE + 0.02)
    wl[m] = LAKE
    L["wl"] = wl


def far_land(L):
    """The land round about on an 8 m grid, up to where the mist takes it; ours runs into it at the border."""
    n = 157                                                 # its lines run along our borders
    fx = X0 + (np.arange(n) - 56) * 8.0
    fz = Z0 + (np.arange(n) - 56) * 8.0
    A, B = np.meshgrid(fx, fz)
    ix, iz = np.clip(A, xs[0], xs[-1]), np.clip(B, zs[0], zs[-1])
    h = at_grid(gaussian_filter(L["H"], 5), ix, iz)
    out = np.hypot(A - ix, B - iz)
    a = np.arctan2(B + 70, A + 30)
    lift = 0.35 + 0.65 * smooth(0.55, -0.35, np.sin(a))              # hills behind, open country to the south
    rise = lift * (0.055 * out + 15.0 * smooth(30, 260, out) * (0.5 + fbm(0.0055, 3, 121, A, B)))     # long soft hills
    h = h * smooth(260, 20, out) + 6.0 * lift * smooth(20, 260, out) + rise + 1.2 * smooth(0, 30, out) * fbm(0.03, 2, 123, A, B)
    wood = np.where(perlin(A * 0.012, B * 0.012, 9) > np.where(B > zs[-1], 0.10, -0.16), 1.0, 0.0)
    field = 0.5 + 0.5 * np.sin(A * 0.09 + np.floor(B / 30) * 2)
    mix = np.stack([0.28 * field * (1 - wood) * (B > zs[-1]), 1 - 0.55 * wood, 0.75 * wood, 0 * A], -1)
    L["far"] = (fx[0], fz[0], n, 8.0, h, mix)
    edge = np.minimum(np.minimum(X - xs[0], xs[-1] - X), np.minimum(Z - zs[0], zs[-1] - Z))
    k = smooth(11.0, 0.5, edge) * smooth(1.5, 6.0, np.minimum(L["brook_d"], L["stream_d"]))
    L["H"] = L["H"] * (1 - k) + far_y(L, X, Z) * k


# ------------------------------------------------------------------ out

def write(L, preview):
    out, blobs, off = {}, [], 0

    def add(name, a):
        nonlocal off
        b = np.ascontiguousarray(a).tobytes()
        out[name] = [off, len(b)]
        blobs.append(b)
        off += len(b)
    u8 = lambda a: np.clip(np.round(np.asarray(a) * 255), 0, 255).astype(np.uint8)
    H = L["H"].astype(np.float32)
    add("h", H)
    add("h1", H[::2, ::2])
    add("mix", u8(L["mix"]))
    add("wet", u8(np.stack([L["puddle"], L["deep"], L["puddle_eye"], L["plough"]], -1)))
    add("trk", L["trk"].astype(np.float16))
    add("field", u8(L["field"]))
    add("zones", u8(L["zones"]))
    add("part", L["part"])
    # by 4 m cells: the lowest and highest ground, and which layers of the grass have anything there
    n = 8
    F = u8(L["field"]).astype(int)
    lo, hi = np.zeros((NZ // n, NX // n)), np.zeros((NZ // n, NX // n))
    bits = np.zeros((NZ // n, NX // n), np.uint8)
    for j in range(NZ // n):
        for i in range(NX // n):
            sl = np.s_[j * n:j * n + n + 1, i * n:i * n + n + 1]
            lo[j, i], hi[j, i] = H[sl].min(), H[sl].max()
            m = F[sl].reshape(-1, 4).max(0)
            b = (m[0] >= 6) * 1 + (m[0] >= 40) * 2 + (m[1] >= 12) * 4 + (m[3] >= 20) * 8 + (m[2] >= 40) * 16 + (m[2] >= 5) * 32
            bits[j, i] = b
    add("cell_y", np.stack([lo, hi], -1).astype(np.float32))
    add("cell_bits", bits)
    add("wl", L["wl"].astype(np.float32))
    # how far under water the ground lies, or how little above it at the shore: 0 = 25 cm above, 255 = 60 cm under;
    # and where it is the stony bed of a brook
    far_, (nj, ni) = distance_transform_edt(L["wl"] < -50, return_indices=True)
    sunk = L["wl"][nj, ni] - L["H"] - 0.3 * smooth(3.0, 6.0, far_)
    bed = np.maximum(smooth(0.45, -0.15, L["brook_d"] - L["brook_hw"][L["brook"].grid()[3]]), smooth(0.45, -0.15, L["stream_d"] - L["stream_hw"][L["stream"].grid()[3]]))
    add("under", u8(np.stack([(sunk + 0.25) / 0.85, bed], -1)))
    fx, fz, fn, fs, fh, fm = L["far"]
    add("far_h", fh.astype(np.float32))
    add("far_mix", u8(fm))
    # instances: 3x4 transform by rows and a tint, sorted by 24 m chunks
    kinds = {}
    n_slope = {"bush0", "bush1", "bush2", "nettle", "burdock", "garlic", "fern", "tussock", "kaposzta"}
    sink = {"bush0": -0.04, "bush1": -0.04, "bush2": -0.04, "tussock": 0.04, "snag": 0.2}
    Hy, Hx = np.gradient(L["H"], ST)
    for kind, l in sorted(L["S"].items()):
        a = np.array(l, float)
        x, z, yaw, s = a.T
        ing = (x > X0) & (x < X0 + (NX - 1) * ST) & (z > Z0) & (z < Z0 + (NZ - 1) * ST)
        y = np.where(ing, ground(L["H"], x, z), far_y(L, x, z))
        if kind.startswith("lily"):
            y[:] = WATER
        y = y - (0.15 if kind.startswith("tree") else sink.get(kind, 0.0))
        c, q = np.cos(yaw), np.sin(yaw)
        B = np.zeros((len(a), 3, 3))
        B[:, 0, 0], B[:, 0, 2], B[:, 1, 1], B[:, 2, 0], B[:, 2, 2] = c, q, 1, -q, c
        if kind in n_slope:                                  # leans with the ground, seven tenths of the way
            gx, gz = at_grid(Hx, x, z), at_grid(Hy, x, z)
            nn = np.stack([-gx, np.ones(len(a)), -gz], 1)
            nn /= np.linalg.norm(nn, axis=1, keepdims=True)
            ang = np.arccos(np.clip(nn[:, 1], -1, 1)) * 0.7
            ax = np.stack([nn[:, 2], np.zeros(len(a)), -nn[:, 0]], 1)
            ax /= np.maximum(np.linalg.norm(ax, axis=1, keepdims=True), 1e-6)
            Kx = np.zeros((len(a), 3, 3))
            Kx[:, 0, 1], Kx[:, 0, 2], Kx[:, 1, 0], Kx[:, 1, 2], Kx[:, 2, 0], Kx[:, 2, 1] = -ax[:, 2], ax[:, 1], ax[:, 2], -ax[:, 0], -ax[:, 1], ax[:, 0]
            R = np.eye(3) + np.sin(ang)[:, None, None] * Kx + (1 - np.cos(ang))[:, None, None] * (Kx @ Kx)
            B = R @ B
        B = B * s[:, None, None]
        h1 = np.mod(np.sin(x * 12.9898 + z * 78.233) * 43758.5453, 1.0)
        h2 = np.mod(np.sin(x * 39.346 + z * 11.135) * 24634.6345, 1.0)
        t = np.concatenate([B[:, 0], x[:, None], B[:, 1], y[:, None], B[:, 2], z[:, None], (0.9 + 0.22 * h1)[:, None], (0.92 + 0.14 * h2)[:, None], (0.85 + 0.2 * (1 - h1))[:, None], np.ones((len(a), 1))], 1)
        chunk = {"kukorica": 5.0, "napraforgo": 6.0, "kaposzta": 8.0, "szolo": 8.0, "nettle": 8.0, "garlic": 9.0, "fern": 10.0, "reed0": 10.0, "reed1": 10.0,
                 "cattail": 10.0, "tussock": 12.0}.get(kind, 32.0 if kind.startswith("tree") or kind == "snag" else 16.0)
        key = np.floor(x / chunk).astype(int) * 1000 + np.floor(z / chunk).astype(int)
        o = np.argsort(key, kind="stable")
        t, key = t[o], key[o]
        starts = np.concatenate([[0], np.nonzero(np.diff(key))[0] + 1, [len(key)]])
        add("i_" + kind, t.astype(np.float32))
        kinds[kind] = {"n": len(a), "chunk": chunk, "chunks": [int(v) for v in starts]}
    # room to grow, 0.25 m cells, before the props the game builds itself are put in
    nx, nz = (NX - 1) * 2, (NZ - 1) * 2
    tread = np.full((nz, nx), 255, np.uint8)
    solid = np.zeros((nz, nx), np.uint8)
    im, im2 = Image.fromarray(tread), Image.fromarray(solid)
    d1, d2 = ImageDraw.Draw(im), ImageDraw.Draw(im2)
    trunk = {"tree0": 0.45, "tree1": 0.3, "tree2": 0.34, "tree3": 0.14, "tree4": 0.26, "tree5": 0.42, "snag": 0.45}
    for x, z, r, pl in L["room"].all:
        q = min(r * 1.1 / 4, 0.42) if pl else 0.0
        if q > 0:
            a, b = (x - X0) * 4, (z - Z0) * 4
            d1.ellipse([a - q * 4, b - q * 4, a + q * 4, b + q * 4], fill=115)
    cols = []
    for kind, tr in trunk.items():
        for x, z, a, s in L["S"].get(kind, ()):
            if inside(x, z, 3.0):
                cols.append((x, z, tr * s))
                p, q, w = (x - X0) * 4, (z - Z0) * 4, tr * s * 4.2
                d2.ellipse([p - w, q - w, p + w, q + w], fill=1)
    for x, z, a, s in L["S"].get("tussock", ()):
        if inside(x, z, 1.0):
            cols.append((x, z, -0.22))                       # knee high
    tr = np.full((nz, nx, 4), 128, np.uint8)
    tr[..., 0], tr[..., 1] = np.asarray(im), 0
    add("tread", tr)
    solid = np.asarray(im2).copy()
    big = np.repeat(np.repeat((L["wl"] > L["H"] + 0.035)[:-1, :-1], 2, 0), 2, 1)
    solid[big] = 1
    add("solid", solid)
    add("trunks", np.array(cols, np.float32))
    raw = b"".join(blobs)
    os.makedirs(os.path.join(ROOT, "assets/maps"), exist_ok=True)
    z = zlib.compress(raw, 9)
    open(os.path.join(ROOT, "assets/maps/volgy.bin"), "wb").write(z)
    pl = lambda ln, e: [[round(float(a), 3), round(float(b), 3)] for a, b in ln.p[::e]]
    r, a, b = L["bridge"]
    br = L["brook"]
    e = 2
    J = {"x0": X0, "z0": Z0, "nx": NX, "nz": NZ, "step": ST, "size": len(raw), "play": [PLAY[0], PLAY[1], PLAY[2] - PLAY[0], PLAY[3] - PLAY[1]], "water": WATER, "arrays": out, "kinds": kinds,
         "far": {"x0": fx, "z0": fz, "n": fn, "step": fs}, "map": {"mm": 1 / K, "x": MX, "y": MY},
         "places": {k: [round(v[0], 3), round(v[1], 3)] for k, v in PLACES.items()},
         "vans": {k: [round(P(v[0], v[1])[0], 3), round(P(v[0], v[1])[1], 3), round(v[2], 4)] for k, v in VANS.items()},
         "houses": {k: [round(h["x"], 3), round(h["y"], 3), round(h["z"], 3), round(h["a"], 4), h["hw"], h["hd"]] for k, h in L["houses"].items()},
         "roads": {k: pl(v, 4) for k, v in L["roads"].items()}, "paths": {k: pl(v, 4) for k, v in L["paths"].items()},
         "fences": {k: [[[round(float(a), 3), round(float(b), 3)] for a, b in l] for l in v] for k, v in L["fences"].items()},
         "things": {**{k: [[round(float(c), 3) for c in (*P(mx, my), a)] for mx, my, a, _ in v] for k, v in THINGS.items()}, "karam": [[round(float(c), 3) for c in q] for q in L["rails"]]},
         "pickets": {k: {"line": [list(q) for q in v[0]], "gate": v[1], "gone": v[2]} for k, v in PICKETS.items()},
         "gates": {k: [round(float(c), 3) for q in v for c in P(*q)] for k, v in GATES.items()},
         "walk": pl(L["walk"], 2), "ruin_y": round(L["ruin_y"], 3),
         "stream": [[round(float(v), 3) for v in (*L["stream"].p[i], L["stream_wl"][i], L["stream_hw"][i])] for i in range(0, len(L["stream"].p), e)],
         "rail": [[round(float(v), 3) for v in (L["rail"].p[i][0], L["rail_prof"][i], L["rail"].p[i][1])] for i in range(0, len(L["rail"].p), e)],
         "lake": shores(L), "castle": [CASTLE[0], CASTLE[1], CASTLE[2], round(float(at_grid(L["H"], CASTLE[0], CASTLE[1])), 3)], "wheel": [*WHEEL, *[round(float(v), 4) for v in L["stream"].d[int(np.argmin(np.hypot(*(L["stream"].p - np.array(WHEEL)).T)))]]],
         "bridge": {"a": [round(float(v), 3) for v in (*r.p[a], L["prof"]["falu"][a])], "b": [round(float(v), 3) for v in (*r.p[b], L["prof"]["falu"][b])]},
         "brook": [[round(float(br.p[i][0]), 3), round(float(br.p[i][1]), 3), round(float(L["brook_wl"][i]), 3), round(float(L["brook_hw"][i]), 3)] for i in range(0, len(br.p), e)],
         "gate": list(P(*GATE)), "fields": {k: [[round(float(q), 2) for q in p] for p in polygon(k)] for k in FIELDS}, "vines": [[round(float(q), 2) for q in p] for p in W(VINES)],
         "walls": [v for v in (PLAY[0], PLAY[1], PLAY[2], PLAY[3])], "jets": [[round(x, 2), round(z, 2)] for x, z in L["jets"]]}
    json.dump(J, open(os.path.join(ROOT, "assets/maps/volgy.json"), "w"), separators=(",", ":"))
    print("volgy.bin %.1f MB (raw %.1f), json %d KB" % (len(z) / 1e6, len(raw) / 1e6, os.path.getsize(os.path.join(ROOT, "assets/maps/volgy.json")) // 1024))
    print("  ".join("%s %d" % (k, v["n"]) for k, v in kinds.items()))
    print("trees inside", L["n_in"], "colliders", len(cols), "snail spots", len(L["spots"]))
    if preview:
        picture(L, preview)


def shores(L):
    """Where the lake gets too deep to wade in, going round it, and the same round the island."""
    H, out = L["H"], {"y": LAKE, "at": list(LAKE_AT), "isle_at": list(ISLE)}
    for name, (x, z), a, b in (("shore", LAKE_AT[:2], 75.0, 12.0), ("isle", ISLE[:2], 0.5, 22.0)):
        pts = []
        for t in np.linspace(0, 2 * math.pi, 90 if name == "shore" else 26, endpoint=False):
            r = np.arange(a, b, -0.1 if a > b else 0.1)
            px, pz = x + np.cos(t) * r, z + np.sin(t) * r
            deep = np.nonzero((LAKE - at_grid(H, px, pz) > 0.42) & (lake_q(px, pz) < 1.05))[0]
            k = int(deep[0]) if len(deep) else 0
            pts.append([round(float(px[k]), 2), round(float(pz[k]), 2)])
        out[name] = pts
    return out


def far_y(L, x, z):
    fx, fz, n, st, h, _ = L["far"]
    u, v = np.clip((x - fx) / st, 0, n - 1.001), np.clip((z - fz) / st, 0, n - 1.001)
    i, j = u.astype(int), v.astype(int)
    f, g = u - i, v - j
    return (h[j, i] * (1 - f) + h[j, i + 1] * f) * (1 - g) + (h[j + 1, i] * (1 - f) + h[j + 1, i + 1] * f) * g


def picture(L, path):
    """The valley from above, to lay beside the drawing."""
    H = L["H"]
    m = L["mix"] / np.maximum(L["mix"].sum(-1, keepdims=True), 0.01)
    c = m @ np.array([[0.42, 0.31, 0.20], [0.50, 0.63, 0.27], [0.55, 0.40, 0.22], [0.62, 0.60, 0.56]])
    gy, gx = np.gradient(H, ST)
    sh = np.clip(0.95 - 0.9 * gx - 0.9 * gy, 0.45, 1.45)
    c = np.clip(c * sh[..., None], 0, 1)
    w = L["wl"] > H
    c[w] = np.array([0.25, 0.50, 0.62])
    q = 4
    im = Image.fromarray((c * 255).astype(np.uint8)).resize((NX * q, NZ * q), Image.LANCZOS)
    d = ImageDraw.Draw(im, "RGBA")
    pos = lambda x, z: ((x - X0) / ST * q, (z - Z0) / ST * q)
    px = q / ST
    for kind, col, r in (("kukorica", (120, 150, 40, 255), 0.35), ("napraforgo", (240, 200, 30, 255), 0.35), ("kaposzta", (120, 190, 90, 255), 0.3), ("szolo", (60, 130, 40, 255), 0.5), ("reed0", (190, 160, 80, 200), 0.5), ("reed1", (170, 150, 70, 200), 0.5),
                         ("bush0", (70, 120, 40, 210), 1.4), ("bush1", (110, 150, 80, 210), 1.4), ("bush2", (90, 130, 60, 210), 1.4), ("tree5", (120, 150, 70, 220), 1.9), ("tree3", (90, 150, 50, 210), 1.8), ("tree1", (60, 120, 40, 200), 3.6), ("tree0", (70, 110, 35, 200), 4.4), ("tree2", (45, 105, 35, 200), 4.6), ("tree4", (60, 110, 40, 230), 1.7), ("snag", (150, 140, 130, 230), 1.0)):
        for x, z, a, s in L["S"].get(kind, ()):
            if X0 < x < X0 + (NX - 1) * ST and Z0 < z < Z0 + (NZ - 1) * ST:
                a, b = pos(x, z)
                k = r * s * px
                d.ellipse([a - k, b - k, a + k, b + k], fill=col, outline=(20, 40, 10, 120) if r > 1 else None)
    for h in L["houses"].values():
        cs, sn = math.cos(h["a"]), math.sin(h["a"])
        d.polygon([pos(h["x"] + a * cs + b * sn, h["z"] - a * sn + b * cs) for a, b in ((-h["hw"], -h["hd"]), (h["hw"], -h["hd"]), (h["hw"], h["hd"]), (-h["hw"], h["hd"]))], fill=(200, 70, 40, 255), outline=(60, 20, 10, 255))
    d.line([pos(*p) for p in L["walk"].p], fill=(130, 90, 50, 255), width=6)
    d.rectangle([*pos(-12, -10), *pos(12, 9)], outline=(255, 255, 255, 255), width=3)
    for k, col in (("vad", (60, 40, 20, 255)), ("villany", (250, 230, 60, 255))):
        for l in L["fences"][k]:
            d.line([pos(*p) for p in l], fill=col, width=4)
            for p in l:
                a, b = pos(*p)
                d.rectangle([a - 3, b - 3, a + 3, b + 3], fill=col)
    for g in GATES.values():
        d.line([pos(*P(*q)) for q in g], fill=(255, 60, 200, 255), width=7)
    for x, z, a in L["rails"]:
        d.line([pos(x - 1.2 * math.cos(a), z + 1.2 * math.sin(a)), pos(x + 1.2 * math.cos(a), z - 1.2 * math.sin(a))], fill=(120, 90, 60, 255), width=4)
    for line, _gate, _gone in PICKETS.values():
        d.line([pos(*q) for q in line], fill=(250, 250, 240, 255), width=4)
    for k, l in THINGS.items():
        for mx, my, _, _q in l:
            a, b = pos(*P(mx, my))
            d.ellipse([a - 5, b - 5, a + 5, b + 5], fill=(40, 90, 255, 255), outline=(255, 255, 255, 255))
            d.text((a + 7, b - 6), k, fill=(0, 0, 60, 255))
    d.rectangle([*pos(-3.1, -8.7), *pos(3.1, -5.3)], fill=(150, 100, 60, 255))
    d.rectangle([*pos(-10.35, -6.9), *pos(-8.25, -1.9)], fill=(230, 230, 210, 255))
    d.rectangle([*pos(PLAY[0], PLAY[1]), *pos(PLAY[2], PLAY[3])], outline=(200, 30, 20, 255), width=4)
    for k, (x, z) in PLACES.items():
        a, b = pos(x, z)
        d.ellipse([a - 7, b - 7, a + 7, b + 7], fill=(255, 40, 30, 255), outline=(255, 255, 255, 255))
        d.text((a + 9, b - 6), k, fill=(0, 0, 0, 255))
    im.save(path)


def main():
    L = land()
    far_land(L)
    print("land %.1f s" % (time.time() - T0), "y %.2f..%.2f" % (L["H"].min(), L["H"].max()))
    yard(L)
    ground_mix(L)
    L["fern_n"] = fbm(0.043, 2, 131)
    L["reed_n"] = fbm(0.06, 2, 133)
    L["cat_n"] = fbm(0.075, 2, 135)
    L["walk_d"] = Line(W(WALK)).grid()[0]
    fences(L)
    print("ground %.1f s" % (time.time() - T0))
    plant(L)
    plant_south(L)
    clear_stage(L)
    clear_late(L)
    clear_view(L)
    L["jets"] = sprinklers(L)
    print("plants %.1f s" % (time.time() - T0))
    cover(L)
    water(L)
    write(L, sys.argv[1] if len(sys.argv) > 1 else "")
    print("done %.1f s" % (time.time() - T0))


if __name__ == "__main__":
    main()
