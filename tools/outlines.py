#!/usr/bin/env python3
"""The painted outlines in the shed: every piece of gear leaves its shape on the wall where it hangs,
so you see at once what the team has not got yet. Traces the real models the way they hang.

  python3 tools/outlines.py        writes assets/textures/hely_*.png and scripts/outlines.gd

White paint in the pictures (the game tints them), alpha = how thick it went on. The rectangles in
scripts/outlines.gd are metres from the point the thing hangs from: x right, y up.
"""
import json
import math
import os
import struct

import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage as nd

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
PPM = 640                               # pixels per metre
MARGIN = 0.035
LINE = 0.0066                           # half the brush's width


class Glb:
    def __init__(self, path):
        b = open(path, "rb").read()
        n = struct.unpack_from("<I", b, 12)[0]
        self.j = json.loads(b[20:20 + n])
        self.bin = b[20 + n + 8:]
        self.mesh = {}
        for nd_ in self.j["nodes"]:
            if "mesh" in nd_:
                self.mesh[nd_["name"]] = nd_["mesh"]

    TYPES = {5126: "<f4", 5125: "<u4", 5123: "<u2", 5121: "<u1"}

    def view(self, i, t, n, more=0):
        v = self.j["bufferViews"][i]
        return np.frombuffer(self.bin, t, n, v.get("byteOffset", 0) + more)

    def acc(self, i):
        a = self.j["accessors"][i]
        t = self.TYPES[a["componentType"]]
        c = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4}[a["type"]]
        out = self.view(a["bufferView"], t, a["count"] * c, a.get("byteOffset", 0)) if "bufferView" in a else np.zeros(a["count"] * c, t)
        out = out.reshape(-1, c)
        if "sparse" in a:                 # only the points that differ are written down
            s = a["sparse"]
            at = self.view(s["indices"]["bufferView"], self.TYPES[s["indices"]["componentType"]], s["count"], s["indices"].get("byteOffset", 0))
            out = out.copy()
            out[at] = self.view(s["values"]["bufferView"], t, s["count"] * c, s["values"].get("byteOffset", 0)).reshape(-1, c)
        return out

    def tris(self, name, shape=()):
        """shape: how far each of its blend shapes is on."""
        out = []
        for p in self.j["meshes"][self.mesh[name]]["primitives"]:
            v = self.acc(p["attributes"]["POSITION"]).astype(float)
            for k, w in enumerate(shape):
                v = v + w * self.acc(p["targets"][k]["POSITION"])
            out.append(v[self.acc(p["indices"]).ravel().astype(int)].reshape(-1, 3, 3))
        return np.concatenate(out)


def basis(x, y, z):
    """Where the model's own axes point on the wall (x right, y up, z out of it)."""
    return np.array([x, y, z], float).T


def rx(a):
    c, s = math.cos(a), math.sin(a)
    return np.array([[1, 0, 0], [0, c, -s], [0, s, c]])


def ry(a):
    c, s = math.cos(a), math.sin(a)
    return np.array([[c, 0, s], [0, 1, 0], [-s, 0, c]])


X, Y, Z = np.eye(3)
gear = Glb(os.path.join(ROOT, "assets/props/gear.glb"))
gear2 = Glb(os.path.join(ROOT, "assets/props/gear2.glb"))
wear = Glb(os.path.join(ROOT, "assets/props/wear.glb"))
ID = np.eye(3)
# the picture's axes for each thing, the point it hangs from, and its parts (file, mesh, place, turn, blend shapes)
TOOLUP = basis(X, -Z, Y)                # tools hanging by the butt: their -z points down
LEFT = np.diag([-1.0, 1.0, 1.0])        # the other of a pair
JAW, SWUNG = np.array([0.0095, 0.0, -0.838]), 0.21      # the grabber's jaws (gear.gd: JAW), half open
CAGE = (0, -0.012, -0.965)              # the rolling cage's axle (gear.gd: CAGE_AT)
NET = (0.0, -0.20, -0.95)               # which way the net's bag hangs on the wall (shed.gd)
WOVEN = ("halo", "gurito")              # one sees through these: only round the outside
LYING = basis(Y, -X, Z)                 # a wheel on its side
ITEMS = {
    "vodor": (ID, (0, 0.415, 0), [(gear, "vodor_test", (0, 0, 0), ID), (gear, "vodor_ful", (0, 0.2285, 0), ID)]),
    "zomanc": (ID, (0, 0.44, 0), [(gear, "zomanc_test", (0, 0, 0), ID), (gear, "zomanc_kek", (0, 0, 0), ID), (gear, "zomanc_ful", (0, 0.2425, 0), ID)]),
    "kosar": (ID, (0, 0.4155, 0), [(gear, "kosar_test", (0, 0, 0), ID)]),
    "zsak": (basis(-X, Y, -Z), (0, 0.507, 0), [(gear, "zsak_test", (0, 0, 0), ID)]),
    "puttony": (ID, (0, 0.55, 0), [(gear, "puttony_test", (0, 0, 0), ID)]),
    "taska": (ID, (0, 0.580, 0), [(gear2, "taska_test", (0, 0, 0), ID), (gear2, "taska_szij", (0, 0, 0), ID)]),
    "csipesz": (basis(Z, X, Y), (0, 0, 0.1105), [(gear, "csipesz_kar", (0, 0, 0.078), ID), (gear, "csipesz_kar", (0, 0, 0.078), basis(-X, -Y, Z)), (gear, "csipesz_zsaner", (0, 0, 0.078), ID)]),
    "kanal": (TOOLUP, (0, 0, 0.143), [(gear, "kanal_test", (0, 0, 0), ID)]),
    "gereblye": (basis(-X, -Z, -Y), (0, 0, -0.864), [(gear, "gereblye_test", (0, 0, 0), ID)]),
    "fogo": (TOOLUP, (0.002, -0.044, 0.1838), [(gear2, "fogo_test", (0, 0, 0), ID), (gear2, "fogo_ravasz", (0, -0.020, -0.072), ID), (gear2, "fogo_pofa", JAW, ry(-SWUNG)), (gear2, "fogo_pofa", JAW * (-1, 1, 1), ry(SWUNG) @ LEFT)]),
    "halo": (TOOLUP, (0, 0, 0.150), [(gear2, "halo_test", (0, 0, 0), ID), (gear2, "halo_szak", (0, 0, 0), ID, NET)]),
    "gurito": (TOOLUP, (0, 0, 0.154), [(gear2, "gurito_nyel", (0, 0, 0), ID), (gear2, "gurito_kosar", CAGE, ID)]),
    "lampa1": (ID, (0, 0, 0), [(wear, "lampa1_log", (0, 0, 0), ID), (wear, "lampa1", (0, -0.315, 0.014), ID)]),
    "lampa2": (ID, (0, 0, 0), [(wear, "lampa2_log", (0, 0, 0), ID), (wear, "lampa2", (0, -0.315, 0.014), ID)]),
    "lampa3": (ID, (0, 0, 0), [(wear, "lampa3_log", (0, 0, 0), ID), (wear, "lampa3", (0, -0.315, 0.014), ID)]),
    "kabat1": (ID, (0, 0, 0), [(wear, "kabat1_log", (0, 0, 0), ID)]),
    "kabat2": (ID, (0, 0, 0), [(wear, "kabat2_log", (0, 0, 0), ID)]),
    "kabat3": (ID, (0, 0, 0), [(wear, "kabat3_log", (0, 0, 0), ID)]),
    # seen from above: x right, towards the picture's bottom = +z
    "csizma": (basis(X, Z, -Y), (0, 0, 0), [(wear, "csizma1_b", (0.093, 0, 0), ID), (wear, "csizma1_j", (-0.093, 0, 0), ID)]),
    "kocsi": (basis(X, Z, -Y), (0, 0, 0), [(gear, "kocsi_test", (0, 0, 0), ID), (gear, "kocsi_kerek_h", (-0.329, 0.155, 0.28), ID), (gear, "kocsi_kerek_h", (0.329, 0.155, 0.28), ID),
                                            (gear, "kocsi_kerek_e", (-0.319, 0.130, -0.28), ID), (gear, "kocsi_kerek_e", (0.319, 0.130, -0.28), ID)]),
    "kanna": (basis(X, Z, -Y), (0, 0, 0), [(gear2, "kanna_test", (0, 0, 0), ID)]),
    "kerek": (basis(X, Z, -Y), (0, 0, 0), [(gear2, "kocsi2_kerek_h", (0, 0, 0), LYING)]),
}


def noise(shape, scale, seed):
    r = np.random.default_rng(seed)
    n = nd.gaussian_filter(r.standard_normal(shape), scale)
    return n / n.std()


def main():
    rects = {}
    for idx, (name, (view, hang, parts)) in enumerate(ITEMS.items()):
        T = np.concatenate([(f.tris(m, *shape) @ np.asarray(turn).T + np.array(at)) for f, m, at, turn, *shape in parts]) - np.array(hang)
        P = (T @ view.T)[..., :2]
        lo, hi = P.reshape(-1, 2).min(0) - MARGIN, P.reshape(-1, 2).max(0) + MARGIN
        w, h = [int(math.ceil((hi[k] - lo[k]) * PPM / 4) * 4) for k in (0, 1)]
        ss = 2
        im = Image.new("L", (w * ss, h * ss), 0)
        d = ImageDraw.Draw(im)
        Q = np.stack([(P[..., 0] - lo[0]) * PPM * ss, (hi[1] - P[..., 1]) * PPM * ss], -1)
        for t in Q:
            d.polygon([tuple(v) for v in t], fill=255, outline=255)
        m = np.asarray(im.resize((w, h), Image.BOX), float) / 255
        # an easy hand: small dents are drawn over, small holes left out (between strings and wires all of them)
        m = nd.gaussian_filter(m, 0.0035 * PPM) > 0.42
        m = np.pad(m, 12)
        m = nd.binary_closing(m, iterations=int(0.008 * PPM))[12:-12, 12:-12]
        lab, n = nd.label(~m)
        size = nd.sum(~m, lab, range(1, n + 1)) / PPM ** 2
        for i, s in enumerate(size):
            if s < 0.0030 or (name in WOVEN and not (lab[[0, -1]] == i + 1).any()):
                m[lab == i + 1] = True
        lab, n = nd.label(m)
        size = nd.sum(m, lab, range(1, n + 1)) / PPM ** 2
        for i, s in enumerate(size):
            if s < 0.0006:
                m[lab == i + 1] = False
        dist = np.where(m, -nd.distance_transform_edt(m), nd.distance_transform_edt(~m)) / PPM - 0.007
        dist = nd.gaussian_filter(dist, 0.004 * PPM)
        # the brush: it wavers, runs dry here and there, and leaves bristle marks
        wob = 0.0011 * noise(m.shape, 0.030 * PPM, 10 + idx)
        wide = LINE * (1 + 0.22 * noise(m.shape, 0.022 * PPM, 40 + idx) + 0.10 * noise(m.shape, 0.003 * PPM, 70 + idx))
        a = np.clip((wide - np.abs(dist + wob)) * PPM / 1.3 + 0.5, 0, 1)
        dry = np.clip(0.86 + 0.24 * noise(m.shape, 0.045 * PPM, 100 + idx) + 0.16 * noise(m.shape, 0.0018 * PPM, 130 + idx), 0.30, 1)
        a = a * np.clip(dry, 0, 1) * 0.97
        out = np.zeros(m.shape + (4,), np.uint8)
        out[..., :3] = 255
        out[..., 3] = (a * 255).astype(np.uint8)
        Image.fromarray(out).save(os.path.join(ROOT, "assets/textures/hely_%s.png" % name), optimize=True)
        x0, y1 = lo[0], hi[1]
        rects[name] = (x0 + w / PPM / 2, y1 - h / PPM / 2, w / PPM, h / PPM)
        print("%-9s %4d x %4d px  at %.3f %.3f  size %.3f x %.3f m" % (name, w, h, *rects[name]))
    with open(os.path.join(ROOT, "scripts/outlines.gd"), "w") as f:
        f.write("class_name Outlines\n## Written by tools/outlines.py: where each painted outline in the shed lies, in metres from the\n"
                "## point the thing hangs from (middle x, middle y, width, height).\nconst AT := {\n")
        for k, r in rects.items():
            f.write('\t"%s": Rect2(%.4f, %.4f, %.4f, %.4f),\n' % ((k,) + r))
        f.write("}\n")


main()
