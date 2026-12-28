#!/usr/bin/env python3
"""What is painted, enamelled and pasted on the Snail Bus, drawn onto one sheet.

  python3 tools/busz_kepek.py      writes assets/textures/busz.png and tools/blender/busz.json

The name on its sides, the lit board over the windscreen, number plates, the STOP arm, the clock faces of the
dashboard, the enamel plates that tell passengers what they may not do, the map of route 108 with its
stops, the timetable, tickets and stickers. Clear where there is nothing: the material cuts it out
(scripts/gear.gd, "busz").
"""
import json
import math
import os

import numpy as np
from PIL import Image, ImageDraw, ImageFilter
from scipy import ndimage as nd

from kocsi_kepek import centred, fill_under, font, lerp, paper, plate, sstep
from lettering import ROOT, TAU, TEX, block, brushed, noise, snail, spline

W, H = 2048, 1536
CREAM, COCOA, RUST = (240, 226, 188), (66, 36, 22), (190, 78, 34)
TEAL, INK, RED = (30, 86, 84), (30, 28, 28), (166, 38, 26)
WHITE, BLUE = (238, 234, 220), (30, 62, 108)
PAINT, SHINE = (32, 29, 27), (255, 232, 172)     # the team's own black brush on the yellow


def enamel(w, h, face, edge, seed, chips=5, corner=16, wide=7):
    """An enamelled iron plate: glossy colour, a border, rust where it has been knocked."""
    ss = 2
    im = Image.new("RGBA", (w * ss, h * ss), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    d.rounded_rectangle((0, 0, w * ss - 1, h * ss - 1), corner * ss, fill=tuple(face) + (255,))
    d.rounded_rectangle((8 * ss, 8 * ss, (w - 8) * ss - 1, (h - 8) * ss - 1), (corner - 5) * ss, outline=tuple(edge) + (255,), width=wide * ss // 2)
    return im.resize((w, h), Image.BOX), chips, seed


def knocked(im, chips, seed):
    a = np.asarray(im).astype(float)
    h, w = a.shape[:2]
    a[..., :3] *= (1 + 0.020 * noise((h, w), 26, seed))[..., None]
    r = np.random.default_rng(seed)
    yy, xx = np.mgrid[0:h, 0:w]
    wob = noise((h, w), 3, seed + 1) * 2.0 + noise((h, w), 1.0, seed + 2) * 0.7
    for (x, y) in [(13, 13), (w - 14, 13), (13, h - 14), (w - 14, h - 14)]:      # the screws have started them
        rr = np.hypot(xx - x, yy - y) + wob
        a[..., :3] = lerp(a[..., :3], np.array((96, 52, 30)), sstep(6.5, 4.5, rr))
        a[..., :3] = lerp(a[..., :3], np.array((150, 146, 138)), sstep(3.6, 2.8, rr - wob))
    for _ in range(chips):
        side = r.integers(0, 4)
        x, y = ((r.uniform(0, w), 2), (r.uniform(0, w), h - 3), (2, r.uniform(0, h)), (w - 3, r.uniform(0, h)))[side]
        s = r.uniform(3.0, 8.5)
        rr = np.hypot(xx - x, yy - y) + wob * 1.4
        a[..., :3] = lerp(a[..., :3], np.array((44, 36, 34)), sstep(s + 2.5, s, rr))
        a[..., :3] = lerp(a[..., :3], np.array((128, 66, 34)), sstep(s, s - 1.6, rr))
    return Image.fromarray(np.clip(a, 0, 255).astype(np.uint8), "RGBA")


def tafli(lines, w, h, seed, face=WHITE, ink=BLUE, chips=5):
    im, c, s = enamel(w, h, face, ink, seed, chips)
    d = ImageDraw.Draw(im)
    for t, size, y, *more in lines:
        col = more[0] if more else ink
        centred(d, w, y, t, font("Fredoka.ttf", size, 600), tuple(col) + (255,))
    return knocked(im, c, s)


# ------------------------------------------------------------------ the driver's clocks

def clock_face(n, top, marks, unit, seed, numbers, red_from=None, a0=-130, a1=130, needle=None, small=None):
    """A round instrument face, cream on black; numbers [(0..1, text)]; needle 0..1."""
    ss = 3
    m = n * ss
    c = (m - 1) / 2
    im = Image.new("RGBA", (m, m), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    d.ellipse((0, 0, m - 1, m - 1), fill=(24, 23, 22, 255))
    d.ellipse((0.02 * m, 0.02 * m, 0.98 * m, 0.98 * m), outline=(96, 90, 74, 255), width=2 * ss)
    pale = (236, 224, 186, 255)
    way = lambda t: math.radians(a0 + (a1 - a0) * t)
    if red_from is not None:
        for k in range(120):
            t = red_from + (1 - red_from) * k / 119
            s_, c_ = math.sin(way(t)), math.cos(way(t))
            d.line((c + s_ * 0.84 * c, c - c_ * 0.84 * c, c + s_ * 0.92 * c, c - c_ * 0.92 * c), fill=(196, 52, 30, 255), width=3 * ss)
    for k in range(marks + 1):
        t = k / marks
        big = any(abs(t - q) < 1e-6 for q, _ in numbers)
        s_, c_ = math.sin(way(t)), math.cos(way(t))
        r0 = 0.74 if big else 0.83
        d.line((c + s_ * r0 * c, c - c_ * r0 * c, c + s_ * 0.92 * c, c - c_ * 0.92 * c), fill=pale, width=(5 if big else 2) * ss)
    for t, s in numbers:
        d.text((c + math.sin(way(t)) * 0.57 * c, c - math.cos(way(t)) * 0.57 * c), s, font=font("Nunito.ttf", 0.130 * m, 900), fill=pale, anchor="mm")
    centred(d, m, c + 0.44 * c, unit, font("Fredoka.ttf", 0.082 * m, 500), pale)
    if top:
        centred(d, m, c - 0.24 * c, top, font("Fredoka.ttf", 0.078 * m, 500), (210, 150, 70, 255))
    if small:
        snail(d, c, c + 0.70 * c, 0.095 * m, False, (190, 150, 92, 255), (206, 120, 48, 255), (90, 44, 22, 255))
    if needle is not None:
        a = way(needle)
        q = lambda r, o: (c + math.sin(a) * r * c + math.cos(a) * o * c, c - math.cos(a) * r * c + math.sin(a) * o * c)
        d.polygon([q(-0.16, -0.030), q(0.80, -0.008), q(0.80, 0.008), q(-0.16, 0.030)], fill=(226, 92, 32, 255))
        d.ellipse((c - 0.085 * c, c - 0.085 * c, c + 0.085 * c, c + 0.085 * c), fill=(44, 40, 36, 255))
    return im.resize((n, n), Image.LANCZOS)


# ------------------------------------------------------------------ route 108

def route(w, h):
    """The line's map over the windows: one stop to a joke."""
    im, c, s = enamel(w, h, (238, 230, 202), TEAL, 41, 7, 16, 7)
    d = ImageDraw.Draw(im)
    d.rounded_rectangle((24, 22, 150, h - 23), 12, fill=RUST + (255,))
    d.text((87, h / 2 + 1), "108", font=font("Fredoka.ttf", 64, 600), fill=CREAM + (255,), anchor="mm")
    stops = ["Main\nStreet", "General\nStore", "Old\nBridge", "Beech\nWoods", "Swamp,\nrain only", "Winery", "Cellar\n(down)", "Snail HQ,\nlast stop"]
    y = 52
    x0, x1 = 206, w - 92
    d.line((x0, y, x1, y), fill=TEAL + (255,), width=9)
    f = font("Nunito.ttf", 19, 800)
    for i, t in enumerate(stops):
        x = x0 + (x1 - x0) * i / (len(stops) - 1)
        last = i == len(stops) - 1
        r = 15 if last else 11
        d.ellipse((x - r, y - r, x + r, y + r), fill=(RUST if last else (246, 240, 220)) + (255,), outline=TEAL + (255,), width=5)
        for k, line in enumerate(t.split("\n")):
            d.text((x, y + 30 + k * 21), line, font=f, fill=INK + (255,), anchor="mm")
    x = x0 + (x1 - x0) * 0.355
    snail(d, x, y - 21, 26, False, (150, 104, 58, 255), RUST + (255,), COCOA + (255,))
    return knocked(im, c, s)


def timetable(w, h):
    im = paper(w, h, 61, (236, 226, 196), 0.8)
    d = ImageDraw.Draw(im)
    d.rectangle((12, 12, w - 13, h - 13), outline=TEAL + (255,), width=3)
    d.rectangle((12, 12, w - 13, 66), fill=TEAL + (255,))
    centred(d, w, 40, "SCHEDULE", font("Fredoka.ttf", 34, 600), CREAM + (255,), 1)
    centred(d, w, 88, "Snail Bus  ·  route 108", font("Nunito.ttf", 20, 800), INK + (255,))
    f, b = font("Nunito.ttf", 18, 700), font("Nunito.ttf", 18.5, 900)
    for i, (l, r) in enumerate((("weekdays", "evening"), ("Saturday", "evening"), ("Sunday", "evening"), ("if it rains", "right now"), ("if it's sunny", "not at all"))):
        y = 124 + i * 31
        d.text((30, y), l, font=f, fill=INK + (255,), anchor="lm")
        d.text((w - 30, y), r, font=b, fill=(RED if i > 2 else INK) + (255,), anchor="rm")
        d.line((28, y + 15, w - 29, y + 15), fill=(150, 130, 96, 255), width=1)
    centred(d, w, h - 58, "Never late:", f, INK + (255,))
    centred(d, w, h - 34, "this is us hurrying.", f, INK + (255,))
    return im


def ticket(w, h, no, seed):
    im = paper(w, h, seed, (226, 196, 150), 0.7)
    d = ImageDraw.Draw(im)
    d.rectangle((6, 6, w - 7, h - 7), outline=RED + (255,), width=2)
    centred(d, w, 23, "SNAIL BUS", font("Fredoka.ttf", 20, 600), RED + (255,))
    centred(d, w, 45, "one way, slowly", font("Nunito.ttf", 14, 800), INK + (255,))
    centred(d, w, 67, "No. " + no, font("Nunito.ttf", 17, 900), INK + (255,))
    a = np.asarray(im).copy()
    yy, xx = np.mgrid[0:h, 0:w]
    a[np.hypot(xx - w * 0.90, yy - h * 0.52) < 6] = 0            # the conductor's punch
    return Image.fromarray(a, "RGBA")


def stop_sign(n):
    """A round bus stop plate with a snail on it."""
    ss = 2
    m = n * ss
    im = Image.new("RGBA", (m, m), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    d.ellipse((0, 0, m - 1, m - 1), fill=RUST + (255,))
    d.ellipse((0.045 * m, 0.045 * m, 0.955 * m, 0.955 * m), fill=(242, 232, 200, 255))
    d.ellipse((0.075 * m, 0.075 * m, 0.925 * m, 0.925 * m), outline=RUST + (255,), width=int(0.018 * m))
    snail(d, 0.455 * m, 0.435 * m, 0.40 * m, False, (150, 108, 62, 255), RUST + (255,), COCOA + (255,))
    centred(d, m, 0.775 * m, "BUS STOP", font("Fredoka.ttf", 0.115 * m, 600), COCOA + (255,))
    im = im.resize((n, n), Image.LANCZOS)
    a = np.asarray(im).astype(float)
    a[..., :3] *= (1 + 0.025 * noise((n, n), 16, 5))[..., None]
    return Image.fromarray(np.clip(a, 0, 255).astype(np.uint8), "RGBA")


def board_lit(w, h):
    """The board over the windscreen: black letters on yellow glass, lit from behind."""
    im = Image.new("RGBA", (w, h), (246, 176, 34, 255))
    im.alpha_composite(official(["SNAIL BUS"], (w, h), h * 0.70, 5, 0.86, 0.35, spacing=6))
    a = np.asarray(im).astype(float)
    a[..., :3] *= (1 + 0.035 * noise((h, w), 18, 9) + 0.02 * nd.gaussian_filter1d(noise((h, w), 1, 3), 40, axis=1))[..., None]
    return Image.fromarray(np.clip(a, 0, 255).astype(np.uint8), "RGBA")


def official(lines, size, h_letter, seed, narrow=0.80, weather=1.0, ink=(30, 28, 27), spacing=2, step=1.30):
    """Block capitals as the county's painters put them on: narrow, straight, the weather at them."""
    w, h = size
    ss = 3
    mask = Image.new("L", (w * ss, h * ss), 0)
    for i, t in enumerate(lines):
        m = block(t, h_letter * ss, narrow, spacing * ss)
        y = h * ss / 2 + (i - (len(lines) - 1) / 2) * step * h_letter * ss
        assert m.width <= w * ss, (t, m.width / ss, w)
        mask.paste(m, (int((w * ss - m.width) / 2), int(y - m.height / 2)))
    al = np.asarray(mask.resize((w, h), Image.LANCZOS), float) / 255
    streak = nd.gaussian_filter1d(noise((h, w), 1.0, seed + 3), 9, axis=1)
    gone = 0.62 * noise((h, w), 1.6, seed) + 0.60 * noise((h, w), 22, seed + 1) + 0.35 * streak / streak.std()
    al *= 1 - weather * np.clip((gone - 1.50) * 2.6, 0, 1)
    out = np.empty((h, w, 4))
    out[..., :3] = np.array(ink) * (1 + 0.10 * noise((h, w), 14, seed + 2))[..., None]
    out[..., 3] = al * 255
    return Image.fromarray(np.clip(out, 0, 255).astype(np.uint8), "RGBA")


def stop_arm(n):
    """The face of the arm's octagon: white on red, room for a lamp over and under the word."""
    ss = 3
    m = n * ss
    im = Image.new("RGBA", (m, m), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    c = m / 2
    ring = lambda r: [(c + r / math.cos(math.pi / 8) * math.cos(math.pi / 8 + i * math.pi / 4), c + r / math.cos(math.pi / 8) * math.sin(math.pi / 8 + i * math.pi / 4)) for i in range(8)]
    d.polygon(ring(m / 2), fill=(176, 26, 24, 255))
    d.polygon(ring(m * 0.470), fill=(238, 234, 222, 255))
    d.polygon(ring(m * 0.440), fill=(178, 27, 25, 255))
    t = block("STOP", 0.250 * m, 0.80, 0.010 * m)
    im.paste((240, 236, 226, 255), (int(c - t.width / 2), int(c - t.height / 2)), t)
    im = im.resize((n, n), Image.LANCZOS)
    a = np.asarray(im).astype(float)
    grime = 0.5 * noise((n, n), 30, 5) + 0.5 * noise((n, n), 4, 6)
    a[..., :3] = lerp(a[..., :3], np.array((112, 84, 60)), 0.30 * sstep(0.4, 1.8, grime))
    a[..., :3] *= (1 + 0.03 * noise((n, n), 12, 7))[..., None]
    return Image.fromarray(np.clip(a, 0, 255).astype(np.uint8), "RGBA")


def bumper_sticker(w, h):
    im = paper(w, h, 83, (240, 236, 224), 0.35)
    d = ImageDraw.Draw(im)
    d.rectangle((0, 0, w * 0.30, h), fill=(38, 62, 112, 255))
    snail(d, w * 0.145, h * 0.47, h * 0.50, False, (226, 204, 160, 255), (206, 96, 44, 255), (70, 34, 20, 255))
    for t, y, k, col in (("HONK IF", 0.27, 0.25, (172, 34, 30)), ("YOU'RE SLOW", 0.65, 0.32, (172, 34, 30))):
        m = block(t, h * k * 3, 0.74, 3)
        m = m.resize((m.width // 3, m.height // 3), Image.LANCZOS)
        im.paste(col + (255,), (int(w * 0.655 - m.width / 2), int(h * y - m.height / 2)), m)
    return im


def flag(w):
    """The little flag stuck on every school bus, cut from the one that flies on the porches."""
    im = Image.open(os.path.join(TEX, "zaszlo.png")).convert("RGB")
    im = im.resize((w, round(w * im.height / im.width)), Image.LANCZOS).convert("RGBA")
    return im


def main():
    parts = {
        "nev": brushed("Snail Bus    ", (1440, 300), PAINT, SHINE, 170, 11, snails=[(0.905, 0.57, 0.34, False)], wght=600, tight=0.035),       # the snail goes the way the bus does
        "nev2": brushed("    Snail Bus", (1440, 300), PAINT, SHINE, 170, 12, snails=[(0.095, 0.57, 0.34, True)], wght=600, tight=0.035),
        "alcim": official(["SNAIL HOLLOW UNIFIED SNAIL DISTRICT"], (1500, 84), 54, 13, spacing=5),
        "cel": board_lit(900, 150),
        "szam": official(["108"], (250, 124), 104, 33, 0.92, spacing=6),
        "stop": stop_arm(330),
        "zaszlo": flag(230),
        "rendszam": plate("SNL-108"),
        "vonal": route(1080, 150),
        "sebesseg": clock_face(236, "", 24, "mph", 1, [(0, "0"), (0.25, "2"), (0.5, "4"), (0.75, "6"), (1, "8")], 0.80, needle=0.0, small=True),
        "nyalka": clock_face(168, "", 8, "slime", 2, [(0.0, "E"), (0.5, "½"), (1.0, "F")], None, -70, 70, needle=0.72),
        "eso": clock_face(168, "", 8, "rain", 3, [(0.0, "0"), (0.5, "5"), (1.0, "10")], None, -110, 110, needle=0.64),
        "ora": clock_face(168, "", 60, "", 4, [(k / 4, str(k * 3 or 12)) for k in range(4)], None, 0, 360, needle=0.868),
        "vezeto": tafli([("TALKING TO THE", 31, 40), ("DRIVER IS", 31, 74), ("MANDATORY", 38, 112, RED)], 330, 150, 21),
        "leszallas": tafli([("EXIT", 46, 44, CREAM), ("only in the rain", 31, 88, CREAM)], 320, 124, 23, TEAL, CREAM, 4),
        "kapaszkodj": tafli([("HOLD ON!", 42, 42, RED), ("we're doing 6 mph", 26, 84)], 330, 118, 25, WHITE, RED, 6),
        "ulohely": tafli([("RESERVED", 28, 32), ("FOR SNAILS", 34, 68)], 250, 96, 27, (232, 200, 116), COCOA, 3),
        "veszkijarat": tafli([("EMERGENCY EXIT", 27, 34, WHITE), ("(opens slowly)", 22, 68, WHITE)], 268, 96, 29, (44, 96, 58), WHITE, 4),
        "csengo": tafli([("BELL", 27, 30, RED), ("1×: we stop", 19, 60), ("2×: we roll on", 19, 84), ("3×: it's raining!", 19, 108)], 210, 132, 31, WHITE, INK, 4),
        "menetrend": timetable(270, 350),
        "jegy1": ticket(170, 92, "000 042", 71), "jegy2": ticket(170, 92, "000 043", 73),
        "megallo": stop_sign(250),
        "hatul": official(["THIS BUS STOPS", "AT ALL SNAILS"], (760, 180), 66, 17, spacing=4),
        "hatul1": official(["SNAIL"], (400, 130), 104, 35, 0.86, spacing=6), "hatul2": official(["BUS"], (290, 130), 104, 36, 0.86, spacing=6),
        "elozz": bumper_sticker(420, 110),
    }
    sheet = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    where = {"_": [W, H]}
    free = [(0, 0, W, H)]                          # each into the free corner that fits it best, the largest first
    for n, im in sorted(parts.items(), key=lambda q: -q[1].width * q[1].height):
        im = fill_under(im)
        w, h = im.size
        bw, bh = min(w + 8, W), min(h + 8, H)
        fit = [(min(fw - bw, fh - bh), fy, fx) for fx, fy, fw, fh in free if bw <= fw and bh <= fh]
        assert fit, "no room for " + n
        _, y, x = min(fit)
        sheet.paste(im, (x, y))
        where[n] = [x, y, w, h]
        cut = []
        for fx, fy, fw, fh in free:
            if x >= fx + fw or x + bw <= fx or y >= fy + fh or y + bh <= fy:
                cut.append((fx, fy, fw, fh))
                continue
            for r in ((fx, fy, x - fx, fh), (x + bw, fy, fx + fw - x - bw, fh), (fx, fy, fw, y - fy), (fx, y + bh, fw, fy + fh - y - bh)):
                if r[2] > 0 and r[3] > 0:
                    cut.append(r)
        free = [a for a in cut if not any(a != b and a[0] >= b[0] and a[1] >= b[1] and a[0] + a[2] <= b[0] + b[2] and a[1] + a[3] <= b[1] + b[3] for b in cut)]
    sheet.save(os.path.join(TEX, "busz.png"), optimize=True)
    json.dump(where, open(os.path.join(ROOT, "tools/blender/busz.json"), "w"), indent=0)
    print("busz.png", len(where) - 1, "pieces")


if __name__ == "__main__":
    main()
