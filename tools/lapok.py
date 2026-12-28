#!/usr/bin/env python3
"""The five pages grandad tore out of his notebook: a drawing in pen and watercolour on each, the lines
under it left free for the words (they are written on in the game, in the player's own language).

  python3 tools/lapok.py [quality 1..3] [name ...]

writes assets/textures/lapok.png       the pages as they are read, 4 x 512 x 704 and one below, torn edges
                                       and all, and beside that the same small and scribbled over, for the
                                       paper itself out in the valley
       tools/blender/lapok.json        where each one is on the sheet"""
import json
import math
import os
import sys

import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage as nd

import drawings as dr
import terkep as tk
from lettering import noise, spline
from terkep import INK, OUT, TAU, Sheet, church, ruin, spiral, tuft, wind_pump

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
TEX = os.path.join(ROOT, "assets/textures")
W, H = 150, 206                         # a page, in millimetres
PW, PH = 512, 704                       # and in the texture
K = PW / (W * OUT)
RULE, RULE0 = 9.0, 117.0                # the lines to write on: how far apart, and where the first one is
GOLD = (0.98, 0.80, 0.30)


class Page(Sheet):
    """A sheet drawn on with a finer pen than the big map."""

    def pen(self, P, w=2.0, *a, **kw):
        super().pen(P, w * 0.66, *a, **kw)


# ------------------------------------------------------------------ things to draw

def glitter(s, x, y, r, n=9, w=1.1, inner=0.55):
    for a in np.linspace(0, TAU, n + 1)[:-1] + 0.2:
        k = s.r.uniform(0.85, 1.25)
        s.pen([(x + math.cos(a) * r * inner, y + math.sin(a) * r * inner), (x + math.cos(a) * r * k, y + math.sin(a) * r * k)], w, (0.8, 0.2), 0.12)


def star(s, x, y, r):
    for a in (0, math.pi / 2):
        s.pen([(x - math.cos(a) * r, y - math.sin(a) * r), (x + math.cos(a) * r, y + math.sin(a) * r)], 1.0, (0.15, 0.15), 0.05)
    for a in (math.pi / 4, 3 * math.pi / 4):
        s.pen([(x - math.cos(a) * r * 0.45, y - math.sin(a) * r * 0.45), (x + math.cos(a) * r * 0.45, y + math.sin(a) * r * 0.45)], 0.8, (0.2, 0.2), 0.05)


def trail(s, P, n=26):
    """The way it came: a silver line with sparks in it."""
    P = spline(P, 80)
    s.pen(P, 1.1, (0.2, 0.7), 0.35, 150, curve=False, skip=0.30)
    for i in range(4, 78, max(1, 78 // n)):
        x, y = P[i] + s.r.normal(0, 1.1, 2)
        star(s, x, y, s.r.uniform(0.8, 1.9))


def lettuce(s, x, y, k=1.0):
    """A head of lettuce: crinkled leaves round a tight heart."""
    for ring_, n, r, c in ((0, 9, 13, (0.55, 0.74, 0.32)), (1, 7, 9.5, (0.64, 0.82, 0.38)), (2, 5, 6, (0.76, 0.90, 0.50))):
        for i in range(n):
            a = math.pi + (i + 0.5) / n * math.pi + s.r.normal(0, 0.05) if ring_ < 2 else math.pi + (i + 0.5) / n * math.pi
            tip = np.array([x + math.cos(a) * r * k, y - 3 * k + math.sin(a) * r * 0.86 * k])
            d = np.array([math.cos(a), math.sin(a)])
            q = np.array([-d[1], d[0]])
            root = np.array([x, y - 1 * k])
            w = r * 0.36 * k
            P = [root, root + (tip - root) * 0.45 + q * w * 0.8, root + (tip - root) * 0.8 + q * w * 1.15, tip + q * w * 0.45 + d * 0.8 * k, tip - q * w * 0.1 - d * 0.7 * k, tip - q * w * 0.6 + d * 0.6 * k,
                 root + (tip - root) * 0.78 - q * w * 1.15, root + (tip - root) * 0.42 - q * w * 0.8]
            P = spline(np.vstack([P, P[:1]]), 40)
            s.body(P, c)
            s.pen(P, 1.15, (0.8, 0.8), 0.25, curve=False)
            s.pen([root + (tip - root) * 0.25, root + (tip - root) * 0.8], 0.8, (0.8, 0.2), 0.15, 200)
    s.pen([(x - 15 * k, y + 0.5), (x, y + 1.2), (x + 15 * k, y)], 1.0, (0.2, 0.2), 0.3, 200)


def moon(s, x, y, r, halo=True):
    a = np.linspace(0, TAU, 40)[:-1]
    P = np.stack([x + np.cos(a) * r, y + np.sin(a) * r], 1)
    s.body(P, (1.0, 0.96, 0.78))
    s.ring(P, 1.3)
    s.pen([(x - r * 0.35, y - r * 0.2), (x - r * 0.1, y - r * 0.35), (x + r * 0.1, y - r * 0.15)], 0.8, (0.3, 0.3), 0.1, 150)
    s.pen([(x + r * 0.1, y + r * 0.3), (x + r * 0.4, y + r * 0.2)], 0.8, (0.3, 0.3), 0.1, 150)
    if halo:
        for q in (1.5, 1.9):
            s.pen(np.stack([x + np.cos(a) * r * q, y + np.sin(a) * r * q], 1), 0.7, (0.8, 0.8), 0.2, 120, curve=False, skip=0.45)


def night(s, x0, y0, x1, y1, col=(0.60, 0.66, 0.80)):
    """A night sky, brushed in with a ragged lower edge."""
    s.wash(np.vstack([brushed(s, x0, x1, y0), brushed(s, x0, x1, y1)[::-1]]), col)


def brushed(s, x0, x1, y, amp=0.8, n=9):
    """The edge of a wash, as a wide brush leaves it."""
    return spline(np.stack([np.linspace(x0, x1, n), y + s.r.normal(0, amp, n)], 1), 60)


def sitter(s, x, y, k=1.0, hat=0, coat=(0.55, 0.60, 0.68), lean=0.0, coat2=(0.76, 0.30, 0.24)):
    """Somebody sitting in the grass, seen from behind."""
    P = spline([(x - 9 * k, y), (x - 8.5 * k, y - 9 * k), (x - 5 * k + lean, y - 16 * k), (x + lean, y - 18 * k), (x + 5 * k + lean, y - 16 * k), (x + 8.5 * k, y - 9 * k), (x + 9 * k, y)], 40)
    s.body(P, coat)
    s.pen(P, 1.6, curve=False)
    hx, hy, r = x + lean * 1.4, y - 21.5 * k, 5.4 * k
    a = np.linspace(0, TAU, 26)[:-1]
    head = np.stack([hx + np.cos(a) * r * 0.92, hy + np.sin(a) * r], 1)
    s.body(head, (0.93, 0.78, 0.64))
    s.ring(head, 1.4)
    if hat in (0, 1):                                         # a brimmed one, of felt or of straw with a ribbon
        cloth = (0.62, 0.50, 0.36) if hat == 0 else (0.93, 0.80, 0.50)
        b = np.stack([hx + np.cos(a) * r * 1.9, hy - r * 0.15 + np.sin(a) * r * 0.42], 1)
        s.body(b, cloth)
        s.ring(b, 1.3)
        c = spline([(hx - r * 1.0, hy - r * 0.2), (hx - r * 0.85, hy - r * 1.35), (hx, hy - r * 1.5), (hx + r * 0.85, hy - r * 1.35), (hx + r * 1.0, hy - r * 0.2)], 24)
        s.body(c, cloth)
        s.pen(c, 1.4, curve=False)
        if hat == 1:
            s.body([(hx - r * 1.0, hy - r * 0.62), (hx, hy - r * 0.46), (hx + r * 1.0, hy - r * 0.62), (hx + r * 1.0, hy - r * 0.24), (hx, hy - r * 0.06), (hx - r * 1.0, hy - r * 0.24)], (0.84, 0.30, 0.24))
        s.pen([(hx - r * 0.95, hy - r * 0.42), (hx, hy - r * 0.24), (hx + r * 0.95, hy - r * 0.42)], 1.0)
    elif hat == 2:                                            # a ball cap: its seams, the button, the gap above the strap
        c = spline([(hx - r * 1.04, hy - r * 0.10), (hx - r * 0.98, hy - r * 0.86), (hx, hy - r * 1.26), (hx + r * 0.98, hy - r * 0.86), (hx + r * 1.04, hy - r * 0.10)], 24)
        s.body(np.vstack([c, c[:1]]), coat2)
        s.pen(c, 1.4, curve=False)
        s.pen([(hx - r * 1.04, hy - r * 0.10), (hx, hy + r * 0.04), (hx + r * 1.04, hy - r * 0.10)], 1.3)
        g = spline([(hx - r * 0.42, hy - r * 0.10), (hx - r * 0.34, hy - r * 0.44), (hx, hy - r * 0.56), (hx + r * 0.34, hy - r * 0.44), (hx + r * 0.42, hy - r * 0.10)], 16)
        s.body(g, (0.93, 0.78, 0.64))
        s.pen(g, 1.0, curve=False)
        s.pen([(hx, hy - r * 1.24), (hx, hy - r * 0.60)], 0.9)
        s.pen([(hx - 0.4, hy - r * 1.27), (hx + 0.4, hy - r * 1.27)], 2.2, (1, 1), 0.0)
    elif hat == 3:                                            # a bun
        c = np.stack([hx + np.cos(a) * r * 1.0, hy - r * 0.12 + np.sin(a) * r * 1.0], 1)
        s.body(c, (0.52, 0.38, 0.26))
        s.ring(c, 1.2)
        c = np.stack([hx + np.cos(a) * r * 0.5, hy - r * 1.2 + np.sin(a) * r * 0.45], 1)
        s.body(c, (0.52, 0.38, 0.26))
        s.ring(c, 1.2)


def jar(s, x, y, k=1.0, lying=False):
    """A preserving jar, its lid beside it."""
    P = [(-9, 0), (-9.6, -4), (-9.6, -22), (-7.5, -27), (-7.5, -32), (7.5, -32), (7.5, -27), (9.6, -22), (9.6, -4), (9, 0)]
    P = np.array(P, float) * k
    if lying:
        P = np.stack([P[:, 1] + 16 * k, P[:, 0] - 9.6 * k], 1)
    P = P + [x, y]
    s.body(P, (0.80, 0.90, 0.90))
    s.ring(P, 1.6)
    if lying:
        a = np.linspace(0, TAU, 24)[:-1]
        m = np.stack([x - 16 * k + np.cos(a) * 2.2 * k, y - 9.6 * k + np.sin(a) * 7.5 * k], 1)
        s.body(m, (0.62, 0.72, 0.74))
        s.ring(m, 1.4)
        s.pen([(x - 6 * k, y - 15 * k), (x + 8 * k, y - 15.5 * k)], 1.0, v=150)
    else:
        s.pen([(x - 6.4 * k, y - 21 * k), (x - 6.4 * k, y - 6 * k)], 1.0, v=150)


def cup(s, x, y, k=1.0):
    """The cup there never was."""
    P = spline([(x - 10 * k, y - 30 * k), (x - 9.5 * k, y - 20 * k), (x - 4 * k, y - 12 * k), (x - 1.6 * k, y - 9 * k), (x - 1.6 * k, y - 5 * k), (x - 6 * k, y - 3 * k)], 30)
    Q = P * [-1, 1] + [2 * x, 0]
    a = np.linspace(0, TAU, 24)[:-1]
    for t in (-1, 1):
        s.pen([(x + t * 9.6 * k, y - 27 * k), (x + t * 16 * k, y - 27 * k), (x + t * 15 * k, y - 18 * k), (x + t * 7.5 * k, y - 16 * k)], 1.8, (0.8, 0.8), 0.1)
    s.body(np.vstack([P, Q[::-1]]), (0.90, 0.86, 0.74))
    s.pen(P, 1.6, curve=False)
    s.pen(Q, 1.9, curve=False)
    s.ring(np.stack([x + np.cos(a) * 10 * k, y - 30 * k + np.sin(a) * 2.2 * k], 1), 1.4)
    b = [(x - 8 * k, y - 3 * k), (x + 8 * k, y - 3 * k), (x + 9 * k, y + 2 * k), (x - 9 * k, y + 2 * k)]
    s.body(b, (0.70, 0.58, 0.44))
    s.ring(np.array(b), 1.6)
    for q in ((-17, -36, 17, 6), (17, -37, -16, 6)):
        s.pen([(x + q[0] * k, y + q[1] * k), (x, y - 15 * k), (x + q[2] * k, y + q[3] * k)], 3.4, (0.5, 0.35), 0.6)


def snail(s, x, y, width, flip=False, tint=1.0):
    """The golden one itself."""
    return s.figure("aranycsiga.png", x, y, width, 0.98, 3, 0.7, tint, flip=flip, dark=0.82, lift=0.10)


# ------------------------------------------------------------------ the pages

def kut(s):
    """Dawn at the well: a gold ring on its way to the lettuce."""
    a = np.linspace(math.pi, TAU, 24)
    sun = np.stack([112 + np.cos(a) * 15, 60 + np.sin(a) * 15], 1)
    s.wash(np.vstack([brushed(s, 8, 142, 19), [(142, 60), (8, 60)]]), (1.0, 0.86, 0.68))
    s.body(sun, (1.0, 0.72, 0.36))
    s.pen(sun, 1.7, curve=False)
    for q in np.linspace(math.pi + 0.12, TAU - 0.12, 9):
        s.pen([(112 + math.cos(q) * 19, 60 + math.sin(q) * 19), (112 + math.cos(q) * s.r.uniform(25, 31), 60 + math.sin(q) * s.r.uniform(25, 31))], 1.3, (0.8, 0.2), 0.2)
    s.pen([(8, 61), (40, 59.5), (75, 61), (110, 60), (143, 61)], 1.4)
    s.wash([(8, 61), (143, 61), (143, 106), (75, 109), (8, 106)], (0.80, 0.88, 0.62))
    wind_pump(s, 56, 84, 0.50)
    for x, y in ((14, 72), (30, 90), (86, 69), (132, 73), (104, 76)):
        tuft(s, x, y, 0.8)
    trail(s, [(62, 86), (50, 93), (60, 100), (70, 101)], 14)
    snail(s, 90, 105, 50)
    glitter(s, 87, 86, 22, 11, 1.2, 0.86)
    lettuce(s, 131, 106, 0.88)


def rom(s):
    """The whole village sits in the grass and waits."""
    night(s, 8, 10, 142, 70)
    moon(s, 122, 26, 8.5)
    for x, y in ((20, 18), (44, 14), (70, 22), (96, 15), (136, 48), (102, 40), (12, 40)):
        star(s, x, y, s.r.uniform(1.4, 2.4))
    s.wash([(8, 72), (142, 72), (142, 107), (75, 110), (8, 107)], (0.62, 0.72, 0.58))
    ruin(s, 26, 76, 0.66)
    # it comes out along the top of the wall
    s.figure("aranycsiga.png", 47, 26.5, 23, 0.9, 3, 0.7, 1.0, dark=0.6, lift=0.18)
    glitter(s, 45.5, 19, 15, 11, 1.1, 0.80)
    for x, y, k, hat, c, lean in ((30, 98, 0.86, 1, (0.72, 0.62, 0.74), 0.6), (101, 95, 0.78, 2, (0.60, 0.64, 0.56), -0.6), (57, 103, 1.0, 0, (0.55, 0.62, 0.72), 0.2),
                                  (81, 101, 0.95, 3, (0.82, 0.70, 0.52), -0.4), (119, 104, 1.05, 0, (0.66, 0.54, 0.46), -1.0), (13, 106, 0.95, 2, (0.56, 0.58, 0.50), 1.0)):
        sitter(s, x, y, k, hat, c, lean, (0.76, 0.30, 0.24) if x > 50 else (0.36, 0.50, 0.70))
    for x in (42, 70, 92, 107, 136):
        tuft(s, x, 107 + s.r.uniform(-1, 2), 0.8)


def les(s):
    """What Dezső brought, and what became of it."""
    s.wash([(8, 92), (142, 92), (142, 107), (75, 110), (8, 107)], (0.88, 0.80, 0.62))
    s.figure("szinpad.png", 98, 90, 88, 0.92, 5, 0.6, 0.62, dark=0.50, lift=0.24)
    for a, b in (((56, 30), (50, 22)), ((68, 21), (65, 12)), ((99, 11), (99, 3)), ((130, 21), (134, 12)), ((142, 32), (147, 27))):
        s.pen([a, b], 1.3, (0.8, 0.2), 0.15)
    s.figure("dezso.png", 29, 106, 50, 0.98, 4, 0.7, 0.85, dark=0.66, lift=0.18)
    # the advance: bundles of notes and what is left of them
    for i in range(3):
        x, y = 63 + i * 1.2, 104 - i * 5.2
        q = [(x - 11, y), (x + 11, y - 1.5), (x + 11, y - 6.4), (x - 11, y - 5)]
        s.body(q, (0.72, 0.84, 0.66))
        s.ring(np.array(q), 1.4)
        for t in (1.6, 3.2):
            s.pen([(x - 10.6, y - t), (x + 10.6, y - 1.5 - t)], 0.7, v=170)
        q = [(x - 3, y - 0.4), (x + 3, y - 0.8), (x + 3, y - 6.0), (x - 3, y - 5.6)]
        s.body(q, (0.93, 0.88, 0.76))
        s.ring(np.array(q), 1.1)
    for x, y in ((79, 105.5), (86, 103), (92, 106.5)):
        a = np.linspace(0, TAU, 20)[:-1]
        P = np.stack([x + np.cos(a) * 3.8, y + np.sin(a) * 1.9], 1)
        s.body(P + [0, 1.4], (0.80, 0.68, 0.36))
        s.ring(P + [0, 1.4], 1.1)
        s.body(P, (0.93, 0.80, 0.45))
        s.ring(P, 1.1)


def kilato(s):
    """Up on the lookout, the village far below, and an empty jar."""
    night(s, 8, 8, 142, 66, (0.52, 0.58, 0.76))
    moon(s, 104, 22, 9.5)
    for x, y in ((14, 14), (30, 24), (66, 13), (80, 30), (128, 14), (138, 36), (122, 44), (74, 48)):
        star(s, x, y, s.r.uniform(1.4, 2.4))
    # the hills and the village between them
    for P, c in (([(8, 66), (30, 58), (62, 62), (96, 55), (124, 60), (142, 56), (142, 90), (75, 92), (8, 90)], (0.62, 0.68, 0.70)), ([(8, 80), (40, 74), (80, 72), (110, 76), (142, 72), (142, 107), (75, 110), (8, 107)], (0.66, 0.76, 0.56))):
        s.body(P, c)
        s.pen(P[:-3], 1.5)
    church(s, 105, 73, 0.27)
    for x, y in ((84, 72), (93, 75.5), (136, 74.5), (76, 76)):
        q = [(x - 4.2, y), (x - 4.2, y - 4), (x, y - 8), (x + 4.2, y - 4), (x + 4.2, y)]
        s.body(q, (0.95, 0.90, 0.80))
        s.wash([(x - 5, y - 4), (x, y - 8.6), (x + 5, y - 4)], (0.46, 0.49, 0.56))
        s.ring(np.array(q), 1.0)
        s.pen([(x - 5, y - 3.6), (x, y - 8.6), (x + 5, y - 3.6)], 1.2, curve=False)
        s.body([(x - 1.2, y - 1), (x + 1.2, y - 1), (x + 1.2, y - 3.2), (x - 1.2, y - 3.2)], (1.0, 0.82, 0.36))
    s.figure("kilato.png", 34, 98, 44, 0.86, 5, 0.7, 0.8, dark=0.66, lift=0.14)
    jar(s, 66, 105, 0.62, True)
    trail(s, [(58, 101), (72, 107), (84, 104), (92, 103)], 12)
    snail(s, 112, 105, 44)
    glitter(s, 109, 88, 19, 11, 1.1, 0.88)


def pince(s):
    """Not a cup."""
    for i, (r0, c) in enumerate(((50, (1.0, 0.95, 0.78)), (36, (1.0, 0.90, 0.62)))):
        a = np.linspace(0, TAU, 50)[:-1]
        s.wash(np.stack([86 + np.cos(a) * r0 * (1 + s.r.normal(0, 0.03, 49)), 62 + np.sin(a) * r0 * 0.86 * (1 + s.r.normal(0, 0.03, 49))], 1), c)
    for a in np.linspace(0, TAU, 27)[:-1]:
        r0, r1 = 40 + s.r.uniform(-1, 1), s.r.uniform(48, 56)
        p, q = (86 + math.cos(a) * r0, 60 + math.sin(a) * r0 * 0.80), (86 + math.cos(a) * r1, 60 + math.sin(a) * r1 * 0.80)
        if 8 < q[0] < 143 and 8 < q[1] < 106 and not (p[0] < 52 and p[1] > 40):
            s.pen([p, q], 1.5, (0.8, 0.2), 0.2)
    s.figure("aranycsiga.png", 88, 86, 82, 1.12, 3, 0.7, 1.0, dark=0.86, lift=0.06)
    s.pen([(52, 88), (80, 90), (110, 88.5), (134, 90)], 1.4, (0.2, 0.2), 0.4)
    trail(s, [(14, 101), (34, 97), (50, 92), (56, 89)], 13)
    cup(s, 24, 70, 1.0)


PAGES = {"kut": (kut, 211), "rom": (rom, 223), "les": (les, 239), "kilato": (kilato, 251), "pince": (pince, 263)}


# ------------------------------------------------------------------ the paper

def edge(w, h, seed):
    """How much paper there is: torn out on the left, soft and a little ragged round the rest."""
    yy, xx = np.mgrid[0:h, 0:w].astype(float)
    k = w / PW
    def rag(scale, amp, i, n):
        q = noise((n, 8), 1.0, seed + i)[:, 0]
        t = np.interp(np.arange(0, n), np.arange(0, n, scale), nd.gaussian_filter1d(q, 1.0)[: len(np.arange(0, n, scale))])
        return t / (t.std() + 1e-6) * amp
    left = 13 * k + rag(max(2, int(26 * k)), 3.6 * k, 1, h) + rag(max(1, int(5 * k)), 1.7 * k, 2, h)
    right = w - 6 * k - np.abs(rag(max(2, int(60 * k)), 1.1 * k, 3, h))
    top = 5 * k + np.abs(rag(max(2, int(70 * k)), 1.0 * k, 4, w))
    low = h - 7 * k - np.abs(rag(max(2, int(40 * k)), 1.5 * k, 5, w))
    # a corner gone, and one worn round
    d = np.minimum(np.minimum(xx - left[:, None], right[:, None] - xx), np.minimum(yy - top[None, :], low[None, :] - yy))
    cx, cy = w - 30 * k, h - 30 * k
    d = np.minimum(d, 34 * k - np.hypot(np.maximum(xx - cx, 0), np.maximum(yy - cy, 0)) - 6 * k + 0 * d) if seed % 2 else d
    c = (w - xx) * 0.75 + yy
    d = np.minimum(d, (c - 40 * k + 3 * k * noise((h, w), 6 * k, seed + 6)) * 0.8) if seed % 3 == 0 else d
    return d


def page(job):
    name, quality = job
    fn, seed = PAGES[name]
    s = Page(W, H, OUT * quality * K, seed)
    fn(s)
    s.w, s.h = W * K, H * K
    a, _ = tk.finish(s, tone=(0.945, 0.905, 0.800), folds=[("h", 0.48), ("v", 0.52)], seed=seed, old=0.72, quality=quality)
    a = np.array(Image.fromarray((a * 255).astype(np.uint8)).resize((PW, PH), Image.LANCZOS), float) / 255
    yy, xx = np.mgrid[0:PH, 0:PW].astype(float)
    mm = PW / W
    # the lines it was printed with, only where nothing is drawn
    q = ((yy / mm - RULE0) / RULE)
    on = (q > -0.3) & (yy / mm < H - 9)
    line = tk.smooth(0.55, 0.12, np.abs((q + 0.5) % 1 - 0.5) * RULE) * on
    a = dr.ink(a, line * (0.9 + 0.1 * noise((PH, PW), 5, seed + 30)), (0.45, 0.56, 0.72), 0.42)
    # the small one, written full
    n = Sheet(W, H, 2.4, seed + 40)
    for i in range(1, 9):
        y = RULE0 + i * RULE - 1.6
        x, end = 17 + n.r.uniform(0, 3), W - 16 - (n.r.uniform(40, 70) if i == 8 else n.r.uniform(0, 14))
        while x < end:
            L = n.r.uniform(6, 19)
            t = np.linspace(0, 1, int(L * 1.6) + 4)
            P = np.stack([x + t * L, y - 1.6 + 1.7 * np.sin(t * L * 2.2 + n.r.uniform(0, 6)) + n.r.normal(0, 0.35, len(t)) - 2.6 * (n.r.uniform(0, 1, len(t)) > 0.90)], 1)
            n.pen(P, 1.0, (0.8, 0.6), 0.1, curve=False)
            x += L + 3.4
    m = dr.arr(n.ink.resize((PW, PH), Image.LANCZOS))
    b = dr.ink(a, np.clip(m * 1.2, 0, 1), tk.BLUE, 0.85)
    # what the damp did, and the light on the crumpled sheet
    crease = nd.gaussian_filter(np.abs(noise((PH, PW), 46, seed + 50)), 1.2)
    light = 1 - 0.05 * tk.smooth(0.10, 0.0, crease) + 0.012 * noise((PH, PW), 30, seed + 51)
    d = edge(PW, PH, seed)
    alpha = tk.smooth(-0.6, 0.9, d)
    rim = tk.smooth(5.5, 0.5, d) * (0.55 + 0.45 * tk.smooth(40, 14, xx))
    for z in (a, b):
        z *= light[..., None]
        z += (np.array([0.985, 0.965, 0.90]) - z) * (rim * 0.55)[..., None]           # the torn fibres are white
    return name, np.dstack([a, alpha]), np.dstack([b, alpha])


def bleed(a):
    """Colour under the transparent edge, so that no dark rim comes in when it is shrunk."""
    near = nd.distance_transform_edt(a[..., 3] < 0.5, return_distances=False, return_indices=True)
    out = a.copy()
    m = a[..., 3] < 0.5
    out[..., :3][m] = a[near[0], near[1]][..., :3][m]
    return out


def main(quality=2.0, only=()):
    from concurrent.futures import ProcessPoolExecutor
    names = [n for n in PAGES if not only or n in only]
    with ProcessPoolExecutor(4) as pool:
        done = list(pool.map(page, [(n, quality) for n in names]))
    size = (2048, 1408)
    full = np.zeros((size[1], size[0], 4))
    full[..., :3] = (0.93, 0.89, 0.79)
    where = {"_": list(size), "rule": [RULE0 / H, RULE / H]}
    for i, (n, a, b) in enumerate(done):
        x, y = i % 4 * PW, i // 4 * PH
        full[y:y + PH, x:x + PW] = bleed(a)
        where[n] = [x, y, PW, PH]
        sx, sy = PW + i * (PW // 2 + 16) + 8, PH + 8
        sm = Image.fromarray((np.clip(bleed(b), 0, 1) * 255 + 0.5).astype(np.uint8), "RGBA").resize((PW // 2, PH // 2), Image.LANCZOS)
        full[sy:sy + PH // 2, sx:sx + PW // 2] = np.asarray(sm, float) / 255
        where[n + "_ott"] = [sx, sy, PW // 2, PH // 2]
    out = Image.fromarray((np.clip(full, 0, 1) * 255 + 0.5).astype(np.uint8), "RGBA")
    out.save(os.path.join(TEX, "lapok.png"), optimize=True)
    with open(os.path.join(ROOT, "tools/blender/lapok.json"), "w") as f:
        json.dump(where, f, indent=1)
    print("lapok", size, where)


if __name__ == "__main__":
    q = [x for x in sys.argv[1:] if x[0].isdigit()]
    main(float(q[0]) if q else 2.0, [x for x in sys.argv[1:] if not x[0].isdigit()])
