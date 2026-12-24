#!/usr/bin/env python3
"""Cuts the told trailer: the game's own shots (film.gd), a narrator, real music (a public domain funk recording),
the words popping up as they are said, and "coming soon" at the end. Every cut stands on a beat of the music.

    python3 tools/store/trailer2.py FILM_DIR VOICE_DIR MUSIC_DIR OUT.mp4 hu|en [--quick] [--stills=S,S,...] [--sound] [--keep] [--only=SHOT,SHOT]

FILM_DIR/NAME/kep.mkv, hang.wav     the raw shots
VOICE_DIR/NN.wav, szavak.json       the narrator's lines, and when each word is said
MUSIC_DIR/{drums,bass,other}.wav    the recording taken apart (so that the band can step back, or only the bass go on)
"""
import json
import math
import os
import subprocess
import sys
from concurrent.futures import ProcessPoolExecutor

import cv2
import numpy as np
import soundfile as sf
from PIL import Image
from scipy.ndimage import gaussian_filter1d
from scipy.signal import butter, sosfilt, sosfiltfilt

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from trailer import CREAM, FPS, H, HONEY, ROOT, W, Reel, font, letters, opt, pop, premul, vignette  # noqa: E402

cv2.setNumThreads(1)
RATE = 48000
K = 60 / 95.0                          # a beat
LEAD = 14                              # beats before the band comes in
END = 74                               # the last beat
BAR0 = 0.650                           # where the recording's first bar begins
DROP = 12                              # its bar that the band comes in with


def at(beat):
    """Seconds in the trailer; beat 0 is where the band comes in."""
    return (beat + LEAD) * K


TOTAL = int(round(at(END) * FPS))

# name, from beat, first second of the raw shot, and how it is treated:
#   lift: brighter; zoom: (from, to); hit: beats on which the picture jumps; map: [(seconds in the shot, raw seconds)]
#   rain: streaks over a close-up; lvl: how loud its own sound is
SHOTS = [
    ("csiga", -14, 0.35, dict(lift=1.10, rain=0.9, lvl=1.2)),
    ("csigab", -9, 0.28, dict(lift=1.10, rain=0.8, lvl=1.2)),
    ("fejek", -5, 0.0, dict(lift=1.05, lvl=0.8, map=[(0, 0.0), (0.30, 0.30), (K - 0.03, 0.37), (K + 0.33, 0.73), (2 * K - 0.03, 0.87), (2 * K + 0.33, 1.23), (3 * K - 0.03, 1.37), (3 * K + 0.33, 1.73), (5 * K, 2.99)])),
    ("szedes", 0, 0.30, dict(lift=1.10, zoom=(1.0, 1.05), hit=[0], lvl=1.0)),
    ("vodor", 4, 0.0, dict(lift=1.12, pre=0.17, hit=[4], shake=[4], lvl=1.3)),
    ("lampa", 6, 0.084, dict(lift=1.0, glow=0.40, skin=1.0, lvl=1.3)),
    ("kapu", 8, 1.05, dict(lift=1.04, zoom=(1.0, 1.06), hit=[8], lvl=0.7)),
    ("csuszas", 12, 0.07, dict(lift=1.32, shake=[13], lvl=1.3, map=[(0, 0.07), (1.15, 1.22), (4 * K, 2.14)])),
    ("eladas", 16, 0.30, dict(lift=1.0, zoom=(1.02, 1.08), hit=[16], lvl=0.6)),
    ("gereblye", 21, 0.24, dict(lift=1.25, zoom=(1.0, 1.05), lvl=0.7)),
    ("feszer", 25, 1.45, dict(lift=1.0, lvl=0.8)),
    ("futas", 28, 0.0, dict(lift=1.08, hit=[28], lvl=0.8, map=[(0, 0.0), (1.80, 1.80), (2.15, 2.12), (4 * K, 2.40)])),
    ("szarvas", 32, 0.0, dict(lift=1.15, lvl=1.2, shake=[36])),
    ("hajsza", 37, 0.85, dict(lift=1.10, zoom=(1.0, 1.07), lvl=1.0)),
    ("sun", 40, 0.95, dict(lift=1.05, zoom=(1.0, 1.06), lvl=1.3)),
    ("ret", 42, 0.3, dict(lift=1.10, zoom=(1.0, 1.05), hit=[42], lvl=0.6)),
    ("erdo", 43.5, 0.3, dict(lift=1.30, zoom=(1.05, 1.0), hit=[43.5], lvl=0.6)),
    ("nadas", 45, 0.3, dict(lift=1.28, zoom=(1.0, 1.05), hit=[45], lvl=0.6)),
    ("pince", 46.5, 0.3, dict(lift=1.10, zoom=(1.05, 1.0), hit=[46.5], lvl=0.6)),
    ("ritka", 48, 0.03, dict(lift=1.06, hit=[48], lvl=0.5)),
    ("ritka", 48 + 4 / 3, 0.93, dict(lift=1.06, hit=[48 + 4 / 3], lvl=0.5)),
    ("ritkac", 48 + 8 / 3, 0.03, dict(lift=1.06, hit=[48 + 8 / 3], lvl=0.5)),
    ("falu", 52, 0.9, dict(lift=1.14, zoom=(1.0, 1.05), lvl=0.8, map=[(0, 0.55), (5 * K, 5.05)])),
    ("arany", 57, 0.10, dict(lift=1.08, lvl=0.6, glints=[(0.52, 800, 395, 210), (0.76, 690, 520, 130), (0.98, 880, 500, 160), (1.22, 760, 420, 190), (1.46, 700, 590, 120), (1.58, 890, 430, 170)])),
    ("dobogo", 60, 0.20, dict(lift=1.05, hit=[60], lvl=0.8)),
    ("raketa", 62, 0.80, dict(lift=1.30, zoom=(1.03, 1.10), hit=[62], lvl=1.1)),
    ("vege", 64, 0.0, dict(done=True, lvl=0.0, map=[(0, 0.0), (10 * K, 4.93)])),
]

# line, beat it begins on, seconds more, and what stands on the screen while it is said: groups of words, one after the
# other, each word with the number of the spoken word it comes with. * = honey yellow.
SAID = {
    "hu": [
        ("01", -14, 0.55, [["Éjfél", 0], ["van.", 1]], [["Szakad", 2], ["az", 3], ["*eső.*", 4]]),
        ("02", -8.75, 0.0, [["A", 0], ["*normális*", 1], ["*ember*", 2], ["ilyenkor", 3], ["alszik.", 4]]),
        ("03", 0, -2.02, [["Mi", 0], ["meg…", 1]], [["*csigát*", 1.14], ["szedünk.", 1.45]]),
        ("04a", 4, 0.02, [["*Vödör.*", 0]]),
        ("04b", 6.5, 0.0, [["*Fejlámpa.*", 0]]),
        ("04c", 8, 0.10, [["Pár", 0.0], ["jó", 0.30], ["*barát.*", 0.44]]),
        ("05", 11.4, 0.0, [["Csak", 0], ["*óvatosan!*", 1]]),
        ("06", 14.35, 0.0, [["Mindegy.", 0]]),
        ("07", 16, 0.12, [["Dezső", 0.0], ["*kilóra*", 0.40], ["veszi.", 0.82]], [["Nem", 1.50], ["kérdez", 1.72], ["semmit.", 2.18]]),
        ("08", 21, 0.02, [["A", 0], ["pénzből", 0.10], ["*jobb*", 0.76], ["*szerszám*", 1.26], ["lesz.", 1.78]], [["Meg", 2.54], ["*nagyobb*", 2.72], ["*vödör.*", 3.16]]),
        ("09", 32.3, 0.0, [["Csak", 0], ["a", 0.24], ["*vödrödre*", 0.34], ["vigyázz!", 0.84]]),
        ("10", 37, 0.08, [["Igen.", 0]], [["A", 0.78], ["szarvas", 0.90], ["*lop.*", 1.24]]),
        ("11", 40, -0.05, [["A", 0.0], ["sün", 0.10], ["pedig", 0.36], ["*megeszi.*", 0.60]]),
        ("12a", 42, 0.03, [["Rét.", 0]]),
        ("12b", 43.5, 0.03, [["Erdő.", 0]]),
        ("12c", 45, 0.03, [["Nádas.", 0]]),
        ("12d", 46.5, 0.03, [["*Borospince.*", 0]]),
        ("13", 48, 0.12, [["*Ritka*", 0], ["csigák.", 0.34]]),
        ("14", 52, 0.25, [["Egy", 0], ["falu,", 0.16], ["amit", 0.54], ["*te*", 0.74], ["*keltesz*", 0.84], ["*életre.*", 1.20]]),
        ("15", 57, 0.0, [["És", 0], ["valahol…", 0.16]], [["az", 1.02], ["*Aranycsiga.*", 1.14]]),
        ("16", 64, 0.30, None),
        ("17", 64, 1.42, [["Egyedül,", 0], ["vagy", 0.40], ["akár", 0.54], ["*négyen.*", 0.88]]),
        ("18", 64, 3.22, [["Hamarosan", 0], ["elérhető", 0.56], ["a", 1.10], ["*Steamen!*", 1.20]]),
    ],
    "en": [
        ("01", -14, 0.55, [["It’s", 0], ["midnight.", 1]], [["It’s", 2], ["*pouring.*", 3]]),
        ("02", -8.75, 0.0, [["*Normal*", 0], ["*people*", 1], ["are", 2], ["asleep", 3], ["by", 4], ["now.", 5]]),
        ("03", 0, -2.0, [["But", 0], ["we…", 1]], [["are", 2], ["picking", 3], ["*snails.*", 4]]),
        ("04a", 4, 0.02, [["*Bucket.*", 0]]),
        ("04b", 6.5, 0.0, [["*Headlamp.*", 0]]),
        ("04c", 8, 0.10, [["A", 0], ["few", 1], ["good", 2], ["*friends.*", 3]]),
        ("05", 11.4, 0.0, [["Watch", 0], ["your", 1], ["*step!*", 2]]),
        ("06", 14.35, 0.0, [["He’s", 0], ["fine.", 1]]),
        ("07", 16, 0.12, [["The", 0], ["buyer", 1], ["pays", 2], ["by", 3], ["the", 4], ["*kilo.*", 5]], [["No", 6], ["questions", 7], ["asked.", 8]]),
        ("08a", 21, 0.02, [["The", 0], ["money", 1], ["gets", 2], ["you", 3], ["*better*", 4], ["*tools.*", 5]]),
        ("08b", 25, 0.05, [["And", 0], ["a", 1], ["*bigger*", 2], ["*bucket.*", 3]]),
        ("09", 32.3, 0.0, [["Just", 0], ["watch", 1], ["your", 2], ["*bucket!*", 3]]),
        ("10", 37, 0.08, [["Yes.", 0]], [["The", 1], ["deer", 2], ["*steals.*", 3]]),
        ("11", 40, -0.05, [["And", 0], ["the", 1], ["hedgehog", 2], ["*eats.*", 3]]),
        ("12a", 42, 0.03, [["Meadow.", 0]]),
        ("12b", 43.5, 0.03, [["Forest.", 0]]),
        ("12c", 45, 0.03, [["Marsh.", 0]]),
        ("12d", 46.5, 0.03, [["*Wine*", 0], ["*cellar.*", 1]]),
        ("13", 48, 0.12, [["*Rare*", 0], ["snails.", 1]]),
        ("14", 52, 0.25, [["A", 0], ["village", 1], ["*you*", 2], ["*bring*", 3], ["back", 4], ["to", 5], ["*life.*", 6]]),
        ("15", 57, 0.0, [["And", 0], ["somewhere…", 1]], [["the", 2], ["*Golden*", 3], ["*Snail.*", 4]]),
        ("16", 64, 0.30, None),
        ("17", 64, 1.42, [["Alone,", 0], ["or", 1], ["up", 2], ["to", 3], ["*four*", 4], ["*players.*", 5]]),
        ("18", 64, 3.22, [["Coming", 0], ["soon", 1], ["to", 2], ["*Steam!*", 3]]),
    ],
}
NOTE = {"hu": "A mesélő hangja gépi hang.  ·  Zene: Bryan Teoh – Hold on a Sec", "en": "The narrator is a synthetic voice.  ·  Music: Bryan Teoh – Hold on a Sec"}
SIZE = {"04a": 150, "04b": 150, "04c": 128, "05": 116, "06": 104, "12a": 140, "12b": 140, "12c": 140, "12d": 140, "13": 124, "17": 90, "18": 103}
STAY = {"03": 2.0, "18": 99.0}          # (gone as the band comes in; till the end)
LOW = {"02": 975, "04a": 962, "04b": 985, "08": 982, "08a": 982, "08b": 982, "10": 970, "11": 985}                       # (there is something to see where the words would stand)


def spans():
    """[(shot, first frame, one past the last frame)] in frames of the trailer."""
    begin = [int(round((at(b) - o.get("pre", 0.0)) * FPS)) for _n, b, _s, o in SHOTS]
    return [(s, begin[i], begin[i + 1] if i + 1 < len(SHOTS) else TOTAL) for i, s in enumerate(SHOTS)]


# --- the picture --------------------------------------------------------------------------------------

def said_when(voice, lang, first, last):
    """[(from, till, line, [(sheet, middle x, when it pops)])]: the words on the screen between two moments (seconds)."""
    out = []
    heard_all = json.load(open(os.path.join(voice, "szavak.json")))
    for i, (n, b, more, *groups) in enumerate(SAID[lang]):
        if groups[0] is None:
            continue
        t0 = at(b) + more
        heard = heard_all.get(n, [])
        for g, words in enumerate(groups):
            size = SIZE.get(n, 96)
            when = [t0 + (heard[int(w)][1] if isinstance(w, int) and int(w) < len(heard) else float(w)) for _x, w in words]
            f = font(size)
            gap = f.getlength(" ") * 1.05
            wide = [f.getlength(x.replace("*", "")) for x, _w in words]
            total = sum(wide) + gap * (len(words) - 1)
            if total > W - 240:
                size = int(size * (W - 240) / total)
                f = font(size)
                gap = f.getlength(" ") * 1.05
                wide = [f.getlength(x.replace("*", "")) for x, _w in words]
                total = sum(wide) + gap * (len(words) - 1)
            x = (W - total) / 2
            row, k = [], 0
            for (word, _w), q in zip(words, wide):
                row.append((word, size, k, x + q / 2))
                x += q + gap
                k += len(word)
            if g + 1 < len(groups):
                till = t0 + min(float(groups[g + 1][0][1]) if not isinstance(groups[g + 1][0][1], int) else heard[groups[g + 1][0][1]][1], 99) - 0.05
            else:
                till = t0 + STAY.get(n, sf.info(os.path.join(voice, n + ".wav")).duration - 0.33 + 0.45)
            out.append([when[0], till, n, row, when])
    out.sort(key=lambda q: q[0])
    for a, b in zip(out, out[1:]):
        a[1] = min(a[1], b[0] - 0.02)
    shown = []
    for from_, till, n, row, when in out:
        if till <= first or from_ >= last:
            continue
        sheets = [letters(word, size, k) for word, size, k, _x in row]                  # (cutting them out takes a while)
        box = [im.getbbox() for im in sheets]
        top, low = min(q[1] for q in box), max(q[3] for q in box)
        shown.append((from_, till, n, [(premul(im.crop((q[0], top, q[2], low))), r[3], w) for im, q, r, w in zip(sheets, box, row, when)]))
    return shown


def lay(frame, cap, cx, cy, k, alpha):
    if k != 1.0:
        cap = cv2.resize(cap, (max(1, int(cap.shape[1] * k)), max(1, int(cap.shape[0] * k))), interpolation=cv2.INTER_LINEAR)
    h, w = cap.shape[:2]
    x, y = int(round(cx - w / 2)), int(round(cy - h / 2))
    x0, y0, x1, y1 = max(0, x), max(0, y), min(W, x + w), min(H, y + h)
    if x1 <= x0 or y1 <= y0:
        return
    q = cap[y0 - y:y1 - y, x0 - x:x1 - x] * np.float32(alpha)
    p = frame[y0:y1, x0:x1]
    p *= 1 - q[..., 3:] / 255
    p += q[..., :3]


def grade(f, vig, lift):
    """0..1 in, 0..1 out: brighter in the middle tones, a little more colour and depth. A trailer is looked at small, and by day."""
    if lift != 1.0:
        f = cv2.pow(f, 1 / lift)
    g = cv2.transform(f, np.float32([[0.2126, 0.7152, 0.0722]]))[..., None]
    f = g + (f - g) * np.float32(1.14)
    np.clip(f, 0, 1, out=f)
    f += np.float32(0.14) * (f * f * (np.float32(3) - np.float32(2) * f) - f)
    f *= vig
    return f


RND = np.random.default_rng(11)
N = 420
RZ = RND.random(N) ** 2.0
RX, RY = RND.uniform(-0.1, 1.1, N), RND.uniform(0, 1, N)
RL = 0.075 * (0.35 + 1.4 * RZ) * RND.uniform(0.7, 1.3, N)
RA = 0.30 * (0.35 + 0.65 * RZ) * RND.uniform(0.5, 1.0, N)
RV = 1.9 + 3.4 * RZ


def rain(f, t, k):
    im = np.zeros((H, W), np.float32)
    for i in range(N):
        y = (RY[i] * 1.3 + RV[i] * t) % 1.3 - 0.15
        x = RX[i] - 0.09 * (y - 0.5) * H / W
        px, py, ln = x * W, y * H, RL[i] * H
        cv2.line(im, (int(px * 8), int(py * 8)), (int((px - 0.09 * ln) * 8), int((py + ln) * 8)), float(RA[i]), max(1, int(round(0.6 + 1.7 * RZ[i]))), cv2.LINE_AA, 3)
    im = cv2.GaussianBlur(im, (0, 0), 0.8)
    l = cv2.resize(cv2.GaussianBlur(cv2.resize(cv2.transform(f, np.float32([[0.3, 0.6, 0.1]])), (W // 12, H // 12), interpolation=cv2.INTER_AREA), (0, 0), 9), (W, H))
    a = np.clip(im * (0.35 + 1.5 * l) * k, 0, 1)[..., None]
    return f + (np.float32([0.80, 0.88, 1.0]) - f) * a


def glint(f, x, y, size, k):
    """A four-pointed twinkle of light on the picture (0..1)."""
    R = int(size)
    x0, y0, x1, y1 = max(0, int(x) - R), max(0, int(y) - R), min(W, int(x) + R), min(H, int(y) + R)
    if k <= 0 or x1 <= x0 or y1 <= y0:
        return
    v, u = np.mgrid[y0:y1, x0:x1].astype(np.float32)
    u, v = np.abs(u - x) / R, np.abs(v - y) / R
    far = np.clip(1 - np.sqrt(u * u + v * v), 0, 1)
    a = np.exp(-(u / 0.022) ** 2) * np.exp(-v * 4.2) + np.exp(-(v / 0.022) ** 2) * np.exp(-u * 4.2) + 0.9 * np.exp(-(u * u + v * v) / 0.0045) + 0.10 * far ** 3
    f[y0:y1, x0:x1] += (a * far * np.float32(k))[..., None] * np.float32([1.0, 0.94, 0.72])


def crop(f, zoom, dx, dy):
    """A little nearer, and pushed about."""
    if zoom == 1.0 and dx == 0 and dy == 0:
        return f
    zoom = max(zoom, 1.0 + 2 * max(abs(dx) / W, abs(dy) / H))
    m = np.float32([[zoom, 0, W / 2 * (1 - zoom) + dx], [0, zoom, H / 2 * (1 - zoom) + dy]])
    return cv2.warpAffine(f, m, (W, H), flags=cv2.INTER_CUBIC, borderMode=cv2.BORDER_REPLICATE)


def note(lang):
    from PIL import ImageDraw
    f = font(27, 500)
    im = Image.new("RGBA", (int(f.getlength(NOTE[lang])) + 60, 60), (0, 0, 0, 0))
    ImageDraw.Draw(im).text((30, 12), NOTE[lang], font=f, fill=CREAM + (215,), stroke_width=3, stroke_fill=(20, 14, 18, 190))
    return premul(im)


def one_shot(job):
    """Renders one shot of the timeline into its own nearly lossless file."""
    film, voice, lang, i, part, stills, out = job
    (name, b, src0, o), a, e = spans()[i]
    only = opt("only", "")
    if only and name not in only.split(",") or not stills and "--keep" in sys.argv and os.path.exists(part):
        return i, e - a
    d = os.path.join(film, name + "_" + lang if name == "vege" else name)
    own = os.path.join(d, "kep_%s.mkv" % lang)
    own = own if os.path.exists(own) else os.path.join(d, "kep.mkv")
    if not os.path.exists(own) and name == "vodor":
        own = os.path.join(film, "szedes", "kep.mkv")
    words = said_when(voice, lang, a / FPS, e / FPS)
    vig = vignette()
    rnd = np.random.default_rng(100 + i)
    enc = None
    if not stills:
        enc = subprocess.Popen(["ffmpeg", "-y", "-v", "error", "-f", "rawvideo", "-pix_fmt", "rgb24", "-s", "%dx%d" % (W, H), "-r", str(FPS), "-i", "-", "-c:v", "libx264", "-preset", "ultrafast", "-qp", "8",
                                "-pix_fmt", "yuv444p", part + ".fel.mkv"], stdin=subprocess.PIPE)
    wanted = [q for q in range(a, e) if not stills or q in stills]
    if not wanted:
        return i, 0
    src = Reel(own) if os.path.exists(own) else None
    keep, have = {}, -1
    small = note(lang) if name == "vege" else None
    lift = o.get("lift", 1.0)
    for q in range(a, e):
        s = (q - a) / FPS
        raw = np.interp(s, *zip(*o["map"])) if "map" in o else src0 + s
        r = raw * FPS
        lo, mixk = int(round(r)), 0.0
        if "map" in o and abs((np.interp(s + 1 / FPS, *zip(*o["map"])) - raw) * FPS - 1) > 0.02:       # slower than it was shot
            lo = int(math.floor(r + 1e-3))
            mixk = r - lo if 0.10 < r - lo < 0.90 else 0.0
            lo += 1 if r - lo >= 0.90 else 0
        while src and have < lo + (1 if mixk else 0):
            f = src.next()
            have += 1
            keep = {k: v for k, v in keep.items() if k >= lo - 1}
            keep[have] = f
        if stills and q not in stills:
            continue
        f = keep.get(lo)
        if f is None:
            f = keep[max(keep)] if keep else np.full((H, W, 3), 40, np.float32)
        f = f * np.float32(1 / 255)
        if mixk and keep.get(lo + 1) is not None:
            g = keep[lo + 1]
            if np.abs(g[::8, ::8] - keep[lo][::8, ::8]).mean() < 5.0:                                  # (what jumps in does not fade in)
                f = f * np.float32(1 - mixk) + g * np.float32(mixk / 255)
            elif mixk > 0.5:
                f = g * np.float32(1 / 255)
        t = q / FPS                                                   # seconds in the trailer
        if not o.get("done"):
            f = grade(f, vig, lift)
            if o.get("rain"):
                f = rain(f, t, o["rain"])
        if "skin" in o:                                              # a face too close to its own lamp is warm, not white
            u = np.clip((f.max(2, keepdims=True) - np.float32(0.62)) / np.float32(0.38), 0, 1)
            f = f * (1 - u * u * (3 - 2 * u) * np.float32(o["skin"]) * (1 - np.float32([0.96, 0.79, 0.64])))
        if "glow" in o:                                              # the headlamp shines into the lens as it comes on
            g = s + src0 - o["glow"]
            if g >= 0:
                f = f + np.float32(0.55 * math.exp(-g * 9.0)) * np.float32([1.0, 0.94, 0.82])
        for t0, x, y, size in o.get("glints", []):
            u = (s - t0) / 0.42
            if 0 < u < 1:
                glint(f, x + 45 * (s - 0.6), y - 14 * (s - 0.6), size * (0.7 + 0.5 * u), 1.25 * math.sin(math.pi * u) ** 1.5)
        z0, z1 = o.get("zoom", (1.0, 1.0))
        z = z0 + (z1 - z0) * (q - a) / max(1, e - a - 1)
        dx = dy = 0.0
        for h in o.get("hit", []):
            u = t - at(h)
            if -0.02 <= u < 0.6:
                z += 0.055 * math.exp(-max(u, 0) * 9.0)
        for h in o.get("shake", []):
            u = t - at(h)
            if 0 <= u < 0.7:
                j = 20 * math.exp(-u * 8.0)
                dx += j * math.sin(u * 71.0)
                dy += j * math.cos(u * 83.0)
                z += 0.03 * math.exp(-u * 8.0)
        f = crop(f, z, dx, dy)
        if name == "szedes":                                         # the band comes in
            f = f + np.float32(0.55 * math.exp(-(q - a) / 2.2))
        if name == "vege" and s < 0.35:
            f = f + (1 - f) * np.float32((1 - s / 0.35) * 0.75)
        f = f * np.float32(255)
        for from_, till, n, row in words:
            if not from_ <= t < till:
                continue
            cy = LOW.get(n, 964 if name == "vege" else 860)
            for cap, cx, when in row:
                if t < when:
                    continue
                u = t - when
                k = pop(u) * (1.0 + 0.012 * (t - from_))
                gone = min(1.0, (till - t) / 0.08) if till < TOTAL / FPS else 1.0
                lay(f, cap, W / 2 + (cx - W / 2) * (1.0 + 0.012 * (t - from_)), cy + math.sin(t * 1.3) * 1.5, k, min(1.0, u / 0.05 + 0.3) * gone)
        if small is not None and s > 1.4:
            lay(f, small, W / 2, 1049, 1.0, min(1.0, (s - 1.4) / 0.4))
        if t < 0.45:
            f = f * np.float32(max(0.0, t / 0.45))
        if q > TOTAL - 13:
            f = f * np.float32(max(0.0, (TOTAL - 1 - q) / 12))
        f = f + cv2.resize(rnd.normal(0, 1.2, (H // 2, W // 2)).astype(np.float32), (W, H), interpolation=cv2.INTER_NEAREST)[..., None]
        f = np.clip(f + 0.5, 0, 255).astype(np.uint8)
        if stills:
            Image.fromarray(f).save("%s_%04d.png" % (out[:-4], q))
        else:
            enc.stdin.write(f.tobytes())
    if src:
        src.close()
    if enc:
        enc.stdin.close()
        enc.wait()
        os.replace(part + ".fel.mkv", part)
    return i, e - a


def picture(film, voice, out, lang):
    stills = [int(round(float(x) * FPS)) for x in opt("stills", "").split(",") if x]
    n = int(opt("lanes", 3))
    jobs = [(film, voice, lang, i, "%s_%02d.mkv" % (out[:-4], i), stills, out) for i in range(len(SHOTS))]
    done = 0
    with ProcessPoolExecutor(n) as ex:
        for i, k in ex.map(one_shot, jobs):
            done += k
            if k and not stills:
                print("%6.2f  %-9s %d frames" % (spans()[i][1] / FPS, SHOTS[i][0], k), flush=True)
    if stills or opt("only"):
        return
    assert done == TOTAL, (done, TOTAL)
    ls = out[:-4] + "_lista.txt"
    open(ls, "w").write("".join("file '%s'\n" % j[4] for j in jobs))
    quick = "--quick" in sys.argv
    subprocess.run(["ffmpeg", "-y", "-v", "error", "-f", "concat", "-safe", "0", "-i", ls, "-c:v", "libx264", "-preset", "veryfast" if quick else "slow", "-crf", "21" if quick else "16", "-maxrate", "19M", "-bufsize", "30M",
                    "-pix_fmt", "yuv420p", "-colorspace", "bt709", "-color_primaries", "bt709", "-color_trc", "bt709", "-vf", "scale=out_color_matrix=bt709:out_range=tv", "-g", "60", "-movflags", "+faststart", out[:-4] + "_kep.mp4"], check=True)
    for j in jobs:
        if "--keep" not in sys.argv:
            os.remove(j[4])
    os.remove(ls)


# --- the sound ----------------------------------------------------------------------------------------

def read(path, rate=RATE):
    r = subprocess.run(["ffmpeg", "-v", "error", "-i", path, "-f", "f32le", "-ac", "2", "-ar", str(rate), "-"], capture_output=True)
    return np.frombuffer(r.stdout, np.float32).reshape(-1, 2).copy()


def band(x, lo, hi, order=2):
    if lo and hi:
        s = butter(order, [lo / (RATE / 2), hi / (RATE / 2)], "band", output="sos")
    else:
        s = butter(order, (lo or hi) / (RATE / 2), "high" if lo else "low", output="sos")
    return sosfilt(s, x, axis=0).astype(np.float32)


def put(into, x, t, gain=1.0):
    i = int(round(t * RATE))
    if i < 0:
        x, i = x[-i:], 0
    n = min(len(x), len(into) - i)
    if n > 0:
        into[i:i + n] += x[:n] * np.float32(gain)


def faded(x, a=0.01, b=0.05):
    x = x.copy()
    a, b = min(len(x), int(a * RATE)), min(len(x), int(b * RATE))
    if a:
        x[:a] *= np.linspace(0, 1, a, dtype=np.float32)[:, None]
    if b:
        x[-b:] *= np.linspace(1, 0, b, dtype=np.float32)[:, None]
    return x


def pitched(x, k):
    n = int(len(x) / k)
    q = np.arange(n) * k
    return np.stack([np.interp(q, np.arange(len(x)), x[:, c]) for c in (0, 1)], 1).astype(np.float32)


def curve(points, n):
    """Decibels at beats -> gain for every sample; -99 is silence."""
    t = np.arange(n) / RATE
    d = np.interp(t, [at(b) for b, _d in points], [d for _b, d in points])
    return np.where(d < -60, 0.0, 10 ** (d / 20)).astype(np.float32)


# when which part of the band plays, and how loud (beat, dB)
S = 0.02                                                            # (a switch takes this many beats)
PLAYS = {
    "drums": [(-14, -99), (0 - S, -99), (0, 0), (13, 0), (13 + S, -99), (15.5, -99), (15.5 + S, -1), (16, 0), (32 - S, 0), (32, -99), (36 - S, -99), (36, 0), (57 - S, 0), (57, -99), (60 - S, -99), (60, 0), (74, 0)],
    "hats": [(-14, -99), (-5, -99), (-5 + S, -9), (-1.6, -5), (-1.6 + S, -99), (32 - S, -99), (32, -3), (36 - S, -1), (36, -99), (57 - S, -99), (57, -8), (60 - S, -4), (60, -99), (74, -99)],
    "bass": [(-14, -99), (-9 - S, -99), (-9, -5), (-5, -3), (-1.6, -1), (-1.6 + S, -99), (0 - S, -99), (0, 0), (13, 0), (13 + S, -99), (16 - S, -99), (16, 0), (32, 0.5), (36, 0), (57, 0), (57 + S, -4), (60 - S, -3), (60, 0), (74, 0)],
    "other": [(-14, -99), (0 - S, -99), (0, 0), (13, 0), (13 + S, -99), (16 - S, -99), (16, 0), (32 - S, 0), (32, -99), (36 - S, -99), (36, 0), (57 - S, 0), (57, -9), (60 - S, -7), (60, 0), (74, 0)],
}
UNDER = {"drums": 5.5, "hats": 2.5, "bass": 5.0, "other": 9.5, "game": 9.0}         # how many dB each steps back while he talks


def band_plays(music, n):
    """The recording laid on the trailer's beats: from its bar 8 1/2 on without a cut, then its own ending."""
    out = {}
    raw = {k: read(os.path.join(music, k + ".wav")) for k in ("drums", "bass", "other")}
    raw["hats"] = band(raw["drums"], 4200, None, 4)
    for k, x in raw.items():
        y = np.zeros((n, 2), np.float32)
        a, b = int(at(64) * RATE), int(round((BAR0 + DROP * 4 * K - at(0)) * RATE))
        y[:a] = x[b:b + a]
        c = int(round((BAR0 + 46 * 4 * K) * RATE))
        f = int(0.012 * RATE)
        tail = x[c - f:c + n - a]
        y[a - f:a] *= np.linspace(1, 0, f, dtype=np.float32)[:, None]
        tail[:f] = tail[:f] * np.linspace(0, 1, f, dtype=np.float32)[:, None]
        put(y, tail, (a - f) / RATE)
        out[k] = y
    return out


def loud(x, target):
    """As loud as players expect, by one and the same gain for all of it: the quiet beginning stays quiet. Only what
    would stick out is held back (looking 4 ms ahead, on four times as many samples)."""
    import pyloudnorm
    from scipy.signal import resample_poly
    from scipy.ndimage import maximum_filter1d, minimum_filter1d
    meter = pyloudnorm.Meter(RATE)
    y = x
    for _i in range(3):
        y = y * np.float32(10 ** ((target - meter.integrated_loudness(y)) / 20))
        up = np.abs(resample_poly(y, 4, 1, axis=0)).max(1)
        top = maximum_filter1d(up[:len(up) // 4 * 4].reshape(-1, 4).max(1), int(0.004 * RATE))
        g = np.minimum(1.0, 0.88 / np.maximum(top, 1e-6))
        g = minimum_filter1d(g, int(0.008 * RATE))
        g = gaussian_filter1d(g, 0.002 * RATE)
        y = y[:len(g)] * g[:, None].astype(np.float32)
    print("loudness %.1f LUFS, held back at most %.1f dB, true peak %.2f" % (meter.integrated_loudness(y), -20 * np.log10(g.min()), np.abs(resample_poly(y, 4, 1, axis=0)).max()), flush=True)
    return y


def sound(film, voice, music, out, lang):
    n = TOTAL * RATE // FPS
    snd = os.path.join(ROOT, "assets", "sounds")
    # the narrator
    talk = np.zeros((n, 2), np.float32)
    for name, b, more, *_g in SAID[lang]:
        put(talk, read(os.path.join(voice, name + ".wav")), at(b) + more)
    # what the shots themselves sound like
    game = np.zeros((n, 2), np.float32)
    for (name, b, src, o), a, e in spans():
        p = os.path.join(film, name, "hang.wav")
        if not os.path.exists(p) or o.get("lvl", 1.0) == 0:
            continue
        first = o["map"][0][1] if "map" in o else src
        x = read(p)[int(first * RATE):int((first + (e - a) / FPS + 0.12) * RATE)]
        put(game, faded(x, 0.02, 0.14), a / FPS, o.get("lvl", 1.0))
    # small things on top
    fx = np.zeros((n, 2), np.float32)
    rnd = np.random.default_rng(3)

    def own(name, t, gain=1.0, pitch=1.0, long=None):
        p = os.path.join(snd, name)
        x = read(p)
        x = pitched(x, pitch) if pitch != 1.0 else x
        put(fx, faded(x[:int(long * RATE)], 0.002, 0.2) if long else x, t, gain)

    def under(name, b0, b1, gain, a=0.3, z=0.3, start=0.0):
        """One of the game's loops under a stretch of the trailer."""
        x, i, m = read(os.path.join(snd, name)), int(start * RATE), int((at(b1) - at(b0)) * RATE)
        put(fx, faded(np.concatenate([x] * (1 + (m + i) // len(x)))[i:i + m], a, z), at(b0), gain)

    def whoosh(t, long=0.34, gain=0.20, lo=500, hi=7000):
        m = int(long * RATE)
        x = rnd.normal(0, 1, (m, 2)).astype(np.float32)
        u = np.linspace(0, 1, m)
        a = band(x, lo, None) * (u ** 2.2)[:, None].astype(np.float32)
        b = band(x, None, hi, 1)
        y = (0.5 * a + 0.5 * b * (u ** 3)[:, None].astype(np.float32)) * np.minimum(1, (1 - u) / 0.05)[:, None].astype(np.float32)
        put(fx, y, t - long, gain)

    def boom(t, gain=0.5, f0=95.0, f1=38.0, long=0.7):
        u = np.arange(int(long * RATE)) / RATE
        f = f1 + (f0 - f1) * np.exp(-u * 16)
        x = np.sin(2 * np.pi * np.cumsum(f) / RATE) * np.exp(-u * 5.5) * np.minimum(1, u / 0.003)
        put(fx, np.stack([x, x], 1).astype(np.float32), t, gain)

    # midnight, and it pours
    under("rain_loop.wav", -14, 0.3, 0.34, 0.4, 0.25)
    own("bell.wav", 0.12, 0.40, 0.94)
    own("thunder.wav", at(-14) + 2.30, 0.42, 0.9)
    under("crickets_loop.wav", 13.75, 16, 0.42, 0.10, 0.03, 4.9)      # (nobody says a word)
    for i, b in enumerate((-5, -4, -3, -2)):
        own("pop.wav", at(b) + 0.03, 0.75, (0.80, 0.92, 1.06, 1.26)[i])
    own("switch.wav", at(-9) + 1.10 - 0.28, 0.9)
    whoosh(at(0), 0.75, 0.30, 350)
    boom(at(0), 0.55)
    boom(at(4), 0.55, 120, 55, 0.35)
    boom(at(13) + 0.10, 0.50, 110, 45, 0.45)
    for b in (8, 16, 28, 42, 43.5, 45, 46.5, 48, 52, 62):
        whoosh(at(b), 0.26, 0.10)
    boom(at(36), 0.30, 120, 50, 0.4)
    own("chime.wav", at(57) + 0.75, 0.55)
    whoosh(at(60), 0.5, 0.16, 900)
    whoosh(at(64), 0.7, 0.24, 400)
    boom(at(64), 0.60)
    boom(at(72), 0.35)
    # the band
    parts = band_plays(music, n)
    talking = np.sqrt(np.maximum(gaussian_filter1d((talk.mean(1).astype(np.float64)) ** 2, 0.02 * RATE), 0))
    on = np.clip((20 * np.log10(talking + 1e-6) + 46) / 14, 0, 1)
    # steps back quickly, comes again slowly
    step = 240
    q = on[:len(on) // step * step].reshape(-1, step).max(1)
    e, v = np.zeros_like(q), 0.0
    for i in range(len(q)):
        ahead = q[i:i + 14].max()                                   # (70 ms ahead: it is out of the way when he begins)
        v += (ahead - v) * (0.16 if ahead > v else 0.022)
        e[i] = v
    duck = np.interp(np.arange(n), np.arange(len(e)) * step, e).astype(np.float32)
    gone = np.zeros((n, 2), np.float32)
    for k, x in parts.items():
        gone += x * curve(PLAYS[k], n)[:, None] * (10 ** (-UNDER[k] * duck / 20))[:, None]
    # at the slip the record runs down
    a = int(at(13) * RATE)
    m = int(0.42 * RATE)
    b = int(round((BAR0 + DROP * 4 * K + 13 * K) * RATE))
    whole = sum(read(os.path.join(music, k + ".wav"))[b:b + m + RATE] for k in ("drums", "bass", "other"))
    u = np.linspace(0, 1, m)
    where = np.cumsum((1 - u) ** 1.3)
    down = np.stack([np.interp(where, np.arange(len(whole)), whole[:, c]) for c in (0, 1)], 1).astype(np.float32)
    put(gone, faded(down * np.linspace(1, 0.55, m, dtype=np.float32)[:, None], 0.004, 0.12), a / RATE, 0.9)
    gone[-int(0.35 * RATE):] *= np.linspace(1, 0, int(0.35 * RATE), dtype=np.float32)[:, None]
    game *= (10 ** (-UNDER["game"] * duck / 20))[:, None]
    gm, gg, gf, gt = float(opt("music", 0.98)), float(opt("game", 1.30)), float(opt("fx", 0.95)), float(opt("talk", 1.15))
    mix = gone * gm + game * gg + fx * gf + talk * gt
    fade = int(0.5 * RATE)
    mix[:fade] *= np.linspace(0, 1, fade, dtype=np.float32)[:, None]
    for k, x in (("music", gone * gm), ("game", game * gg), ("fx", fx * gf), ("talk", talk * gt)):
        print("%-6s rms %.3f peak %.2f" % (k, np.sqrt((x ** 2).mean()), np.abs(x).max()), flush=True)
    if "--parts" in sys.argv:
        for k, x in (("music", gone * gm), ("game", game * gg), ("fx", fx * gf), ("talk", talk * gt)):
            sf.write(out[:-4] + "_" + k + ".wav", x, RATE)
    sf.write(out, loud(mix, float(opt("lufs", -14.0))), RATE, subtype="PCM_24")


def main():
    film, voice, music, out, lang = sys.argv[1:6]
    if opt("stills") or opt("only"):
        return picture(film, voice, out, lang)
    wav = out[:-4] + "_hang.wav"
    sound(film, voice, music, wav, lang)
    if "--sound" in sys.argv:
        return
    picture(film, voice, out, lang)
    subprocess.run(["ffmpeg", "-y", "-v", "error", "-i", out[:-4] + "_kep.mp4", "-i", wav, "-map", "0:v", "-map", "1:a", "-c:v", "copy",
                    "-c:a", "aac", "-b:a", "256k", "-shortest", "-movflags", "+faststart", out], check=True)
    os.remove(out[:-4] + "_kep.mp4")
    print(subprocess.run(["ffprobe", "-v", "error", "-show_entries", "format=duration,bit_rate:stream=codec_name,width,height,r_frame_rate", "-of", "compact", out], capture_output=True, text=True).stdout)


if __name__ == "__main__":
    main()
