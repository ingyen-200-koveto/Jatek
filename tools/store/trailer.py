#!/usr/bin/env python3
"""Cuts the trailer: the game's own shots (film.gd), its display in Hungarian or English laid over them, captions,
the music and the sounds of the game under it. Every cut falls on a beat, and so does the seat of the one who slips.

    python3 tools/store/trailer.py FILM_DIR ZENE.wav OUT.mp4 hu|en [--from=S --to=S] [--quick]
    ... --stills=S,S,...    only these moments (seconds), as OUT_0123.png (the frame's number)
    ... --parts=4           the picture in so many parts at the same time

FILM_DIR/NAME/kep.mkv    the picture without the display        (nyers.sh makes these from the PNG frames)
FILM_DIR/NAME/hud_hu_0.mkv, _1.mkv    the display alone, on black and on white
FILM_DIR/NAME/hang.wav   what could be heard
All of them begin at the shot's first frame. ZENE.wav is made by trailer_music.py: BEAT frames to a beat, beat 0 at 0 s.
"""
import math
import os
import subprocess
import sys
import wave

import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont
from scipy.ndimage import uniform_filter1d
from scipy.signal import fftconvolve

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
FPS, W, H = 30, 1920, 1080
RATE = 48000
CREAM, HONEY, INK = (255, 243, 219), (255, 190, 74), (43, 24, 12)

BEAT = 14                                                           # frames to a beat of the music

# name, beats, has the display on it, sound level, [hu, en], caption from-till (s in the shot; a word between * is honey yellow)
SHOTS = [
    ("szem", 8, 0, 1.0, ("Igen, ezt *tényleg* csinálják.", "Yes, people *really* do this."), (0.35, 9.0)),
    ("szedes", 12, 1, 0.9, ("Esős éjszaka. Fejlámpa. *Vödör.*", "Rainy night. Headlamp. *Bucket.*"), (0.25, 3.7)),
    ("kapu", 8, 0, 0.8, ("*1–5 játékos*, közelségi hangchattel", "*1–5 players*, proximity voice chat"), (0.2, 9.0)),
    ("csuszas", 8, 0, 1.25, None, None),                            # (down on beat 32: that is where the tune gets going)
    ("eladas", 8, 1, 1.0, ("Add el *Earlnek*…", "Sell them to *Earl*…"), (0.2, 9.0)),
    ("feszer", 7, 1, 1.0, ("…és vegyél *jobb szerszámot!*", "…and buy *better gear!*"), (0.1, 9.0)),
    ("gereblye", 7, 1, 1.0, None, None),
    ("szarvas", 7, 0, 1.0, ("Vigyázz a *vödrödre!*", "Watch your *bucket!*"), (0.2, 9.0)),
    ("hajsza", 7, 1, 1.1, None, None),
    ("sun", 5, 0, 1.2, ("Mindenki *imádja a csigát…*", "Everybody *loves snails…*"), (0.15, 9.0)),
    ("madar", 6, 0, 1.1, ("…*még a madarak is!*", "…*even the birds!*"), (0.10, 9.0)),
    ("ret", 4, 0, 0.6, 1, (0.03, 9.0)),                             # (so many words of LIST)
    ("erdo", 4, 0, 0.6, 2, (0.03, 9.0)),
    ("nadas", 4, 0, 0.6, 3, (0.03, 9.0)),
    ("pince", 4, 0, 0.6, 4, (0.03, 9.0)),
    ("lako", 5, 0, 1.0, ("Minden házban *vár valaki*", "*Someone's home* in every house"), (0.05, 9.0)),
    ("bak", 9, 0, 1.0, ("Tarts *bakot* a társadnak!", "Give your friend *a leg up!*"), (0.2, 9.0)),
    ("elvesz", 4, 0, 1.1, ("…vagy vidd el *a vödrét!*", "…or walk off with *their bucket!*"), (0.03, 9.0)),
    ("vihar", 4, 0, 1.1, ("Viharban *világító csiga*…", "*Glowing snails* in a storm…"), (0.03, 9.0)),
    ("kod", 3, 0, 1.0, ("…ködben *szellemcsiga!*", "…*ghost snails* in the fog!"), (0.03, 9.0)),
    ("gyujtemeny", 4, 0, 0.8, ("Gyűjtsd össze *mindet!*", "Collect *every one!*"), (0.03, 9.0)),
    ("bicikli", 7, 0, 1.0, ("Pattanjatok *biciklire!*", "Hop on *your bikes!*"), (0.10, 9.0)),       # (beat 128: the tune's last part)
    ("csonak", 4, 0, 1.0, ("Evezzetek ki *a tóra!*", "Row out *on the lake!*"), (0.03, 9.0)),
    ("hajtany", 5, 0, 1.0, ("A hajtányhoz *ketten kelletek!*", "The handcar *takes two!*"), (0.05, 9.0)),
    ("falu", 10, 0, 0.8, ("Keltsd *új életre* a várost!", "Bring the town *back to life!*"), (0.3, 9.0)),
    ("arany", 4, 0, 0.9, ("…és találd meg az *Aranycsigát!*", "…and find the *Golden Snail!*"), (0.05, 9.0)),
    ("dobogo", 4, 0, 0.8, ("…és találd meg az *Aranycsigát!*", "…and find the *Golden Snail!*"), (-9.0, 9.0)),   # (it is still there)
    ("raketa", 6, 0, 1.0, None, None),
    ("vege", 0, 0, 0.6, ("Hamarosan *elérhető* a Steamen!", "Coming soon to *Steam!*"), (1.80, 99.0)),
]
VEGE = 150                                                          # frames of the end card: the tune stops on its eighth beat
SHOTS = [(q[0], q[1] * BEAT if q[1] else VEGE) + q[2:] for q in SHOTS]
FIRST_TAKE = ("szedes", "gereblye", "hajsza")                       # filmed again later for the told trailer: here it is the first one
BEGINS = {"csuszas": 0, "szem": 12}                                             # so many of its frames are left out, to have the thud on the beat
PLOP = 9 * BEAT / FPS                                               # one more snail lands in a bucket, when the tune is over (s of the end card)
# a list that grows by a word with every cut, each word staying where it is
LIFT = {"szedes": 1.18, "gereblye": 1.24, "hajsza": 1.26, "csuszas": 1.14, "szarvas": 1.10, "sun": 1.12, "raketa": 1.14, "arany": 1.06}
LIST = (("Rét,", "erdő,", "mocsár,", "*szeszcsempészpince*"), ("Meadow,", "woods,", "swamp,", "*bootleggers' cellar*"))


def opt(name, default=None):
    for a in sys.argv:
        if a.startswith("--" + name + "="):
            return a.split("=", 1)[1]
    return default


def font(size, weight=700):
    f = ImageFont.truetype(os.path.join(ROOT, "assets", "fonts", "Fredoka.ttf"), size)
    f.set_variation_by_axes([weight, 100] if len(f.get_variation_axes()) > 1 else [weight])
    return f


def letters(text, size=92, i=0):
    """The words cut out of one sheet: cream letters, a thick ink edge, each a little off the line."""
    ss = 2
    f = font(size * ss)
    words = []
    gold = False
    for w in text.split(" "):
        if w.startswith("*"):
            gold = True
            w = w[1:]
        end = "*" in w
        words.append((w.replace("*", ""), gold))
        if end:
            gold = False
    gap = f.getlength(" ") * 1.02
    total = sum(f.getlength(w) for w, _ in words) + gap * (len(words) - 1)
    pad = 60 * ss
    im = Image.new("RGBA", (int(total) + pad * 2, int(size * ss * 1.5) + pad), (0, 0, 0, 0))
    edge = Image.new("L", im.size, 0)
    fill = Image.new("RGBA", im.size, (0, 0, 0, 0))
    x = float(pad)
    for w, g in words:
        for ch in w:
            dy = math.sin(i * 1.9 + 0.6) * 2.6 * ss                 # a hand set these, not a ruler
            a = math.sin(i * 2.7) * 1.6
            lw = f.getlength(ch)
            box = Image.new("L", (int(lw) + 80 * ss, int(size * ss * 1.7)), 0)
            ImageDraw.Draw(box).text((40 * ss, 10 * ss), ch, font=f, fill=255)
            fat = Image.new("L", box.size, 0)
            ImageDraw.Draw(fat).text((40 * ss, 10 * ss), ch, font=f, fill=255, stroke_width=9 * ss, stroke_fill=255)
            box, fat = (q.rotate(a, Image.BICUBIC) for q in (box, fat))
            at = (int(x - 40 * ss), int(8 * ss + dy))
            edge.paste(255, at, fat)
            fill.paste((HONEY if g else CREAM) + (255,), at, box)
            x += lw
            i += 1
        x += gap
    sheet = Image.new("RGBA", im.size, (0, 0, 0, 0))
    shade = Image.new("RGBA", im.size, (0, 0, 0, 0))
    shade.paste((8, 5, 14, 150), (0, 9 * ss), edge)
    sheet = Image.alpha_composite(sheet, shade.filter(ImageFilter.GaussianBlur(7 * ss)))
    ink = Image.new("RGBA", im.size, INK + (0,))
    ink.putalpha(edge)
    sheet = Image.alpha_composite(sheet, ink)
    low = Image.new("RGBA", im.size, INK + (0,))                    # the sheet is as thick as a beer mat
    low.putalpha(edge)
    thick = Image.new("RGBA", im.size, (0, 0, 0, 0))
    thick.alpha_composite(low, (0, 5 * ss)) if sheet.height > 5 * ss else None
    sheet = Image.alpha_composite(Image.alpha_composite(sheet, thick), ink)
    sheet = Image.alpha_composite(sheet, fill)
    return sheet.resize((sheet.width // ss, sheet.height // ss), Image.LANCZOS)


def premul(im):
    a = np.asarray(im).astype(np.float32)
    a[..., :3] *= a[..., 3:] / 255
    return a


def caption(text, size=92):
    sheet = letters(text, size)
    sheet = sheet.crop(sheet.getbbox())
    if sheet.width > W - 160:
        k = (W - 160) / sheet.width
        sheet = sheet.resize((int(sheet.width * k), int(sheet.height * k)), Image.LANCZOS)
    return premul(sheet)


def in_line(words, size=92):
    """Each word's own picture, and where its middle is when they stand in one line in the middle of the screen."""
    size = int(min(size, size * (W - 220) / font(size).getlength(" ".join(words).replace("*", ""))))
    f = font(size)
    gap = f.getlength(" ") * 1.02
    wide = [sum(f.getlength(c) if c != " " else gap for c in w.replace("*", "")) for w in words]
    x = (W - sum(wide) - gap * (len(words) - 1)) / 2
    row, i = [], 0
    for w, q in zip(words, wide):
        row.append((letters(w, size, i), x + q / 2))
        x += q + gap
        i += len(w)
    box = [im.getbbox() for im, _x in row]
    top, low = min(b[1] for b in box), max(b[3] for b in box)       # (one line for all of them)
    return [(premul(im.crop((b[0], top, b[2], low))), x) for (im, x), b in zip(row, box)]


def pop(t):
    """How big it is t seconds after it came: it jumps up, a little too far, and settles."""
    if t >= 0.36:
        return 1.0
    x = t / 0.36
    return max(0.05, 1.0 + 2.4 * (x - 1) ** 3 + 1.4 * (x - 1) ** 2)


def lay(frame, cap, cx, cy, k, alpha=1.0):
    if k != 1.0:
        w, h = max(1, int(cap.shape[1] * k)), max(1, int(cap.shape[0] * k))
        cap = np.dstack([np.asarray(Image.fromarray(cap[..., c]).resize((w, h), Image.BILINEAR)) for c in range(4)])
    h, w = cap.shape[:2]
    x, y = int(round(cx - w / 2)), int(round(cy - h / 2))
    x0, y0, x1, y1 = max(0, x), max(0, y), min(W, x + w), min(H, y + h)
    if x1 <= x0 or y1 <= y0:
        return
    q = cap[y0 - y:y1 - y, x0 - x:x1 - x] * alpha
    p = frame[y0:y1, x0:x1]
    p *= 1 - q[..., 3:] / 255
    p += q[..., :3]


def folder(film, name, lang):
    if name == "vege":
        return os.path.join(film, name + "_" + lang)
    return os.path.join(film, name + "_regi" if name in FIRST_TAKE and os.path.isdir(os.path.join(film, name + "_regi")) else name)


def filmed(path):
    """How many frames of it there are: the last few of a shot are blank (the camera is off already)."""
    b = subprocess.run(["ffmpeg", "-v", "error", "-i", path, "-vf", "scale=64:36,format=gray", "-f", "rawvideo", "-"], capture_output=True).stdout
    f = np.frombuffer(b, np.uint8).reshape(-1, 64 * 36).astype(np.float32)
    return int(np.nonzero(f.std(1) > 3.0)[0][-1]) + 1


class Reel:
    """Frames of a video, one after the other, as W x H x 3 floats. With `have` and `want` it is played a little slower:
    so many frames there are, so many are needed; the ones between are two of them laid over each other."""

    def __init__(self, path, flags="lanczos", have=0, want=0):
        self.have, self.want, self.i, self.got, self.two = have, want, 0, 0, [None, None]
        self.p = subprocess.Popen(["ffmpeg", "-v", "error", "-i", path, "-vf", "scale=%d:%d:flags=%s" % (W, H, flags), "-f", "rawvideo", "-pix_fmt", "rgb24", "-"],
                                  stdout=subprocess.PIPE, bufsize=W * H * 3 * 2)
        self.last = None

    def next(self):
        if self.want <= self.have:
            return self.read()
        at = self.i * (self.have - 1) / (self.want - 1)
        self.i += 1
        k = int(at + 1e-6)
        while self.got < min(self.have, k + 2):
            self.two = [self.two[1], self.read()]
            self.got += 1
        x = at - k
        if self.got == k + 1:                                       # (the very last one)
            return self.two[1]
        return self.two[0] if x < 0.02 else self.two[0] * np.float32(1 - x) + self.two[1] * np.float32(x)

    def read(self):
        b = self.p.stdout.read(W * H * 3)
        if len(b) == W * H * 3:
            self.last = np.frombuffer(b, np.uint8).reshape(H, W, 3).astype(np.float32)
        return self.last

    def close(self):
        self.p.stdout.close()
        self.p.kill()
        self.p.wait()


def vignette():
    y, x = np.mgrid[0:H, 0:W].astype(np.float32)
    d = ((x / W - 0.5) ** 2 * 1.35 + (y / H - 0.5) ** 2) * 2.0
    return (1.0 - 0.34 * np.clip(d - 0.12, 0, 1))[..., None].astype(np.float32)


def tone(f, vig, lift=1.0):
    """What the store pictures get too, only less of it: a little more colour and depth. The darkest nights are lifted:
    a trailer is looked at small, and by day."""
    one = np.float32
    f = f * one(1 / 255)
    if lift != 1.0:
        f = f ** one(1 / lift)
    g = (f @ np.array((0.2126, 0.7152, 0.0722), one))[..., None]
    f = g + (f - g) * one(1.12)
    np.clip(f, 0, 1, out=f)
    f += one(0.16) * (f * f * (one(3) - one(2) * f) - f)
    f *= vig
    np.clip(f, 0, 1, out=f)
    f *= one(255)
    return f


def picture(film, out, lang):
    quick = "--quick" in sys.argv
    lo, hi = float(opt("from", 0)), float(opt("to", 1e9))
    stills = [int(round(float(x) * FPS)) for x in opt("stills", "").split(",") if x]
    enc = None if stills else subprocess.Popen(["ffmpeg", "-y", "-v", "error", "-f", "rawvideo", "-pix_fmt", "rgb24", "-s", "%dx%d" % (W, H), "-r", str(FPS), "-i", "-",
                            "-c:v", "libx264", "-preset", "veryfast" if quick else "slow", "-crf", "20" if quick else "16", "-maxrate", "19M", "-bufsize", "30M",
                            "-pix_fmt", "yuv420p", "-colorspace", "bt709", "-color_primaries", "bt709", "-color_trc", "bt709",
                            "-vf", "scale=out_color_matrix=bt709:out_range=tv", "-g", "60", "-movflags", "+faststart", out], stdin=subprocess.PIPE)
    vig = vignette()
    at = 0
    grain = np.random.default_rng(4)
    part, parts = (int(x) for x in opt("part", "0/1").split("/"))
    total = sum(q[1] for q in SHOTS)
    for name, n, hud, _lvl, text, when in SHOTS:
        t0 = at / FPS
        at += n
        if parts > 1 and min(parts - 1, (at - n // 2) * parts // total) != part:
            continue
        if t0 >= hi or at / FPS <= lo or (stills and not any(at - n <= q < at for q in stills)):
            continue
        d = folder(film, name, lang)
        own = os.path.join(d, "kep_%s.mkv" % lang)                    # (where something written can be read in the picture)
        own = own if os.path.exists(own) else os.path.join(d, "kep.mkv")
        src = None
        if os.path.exists(own):
            skip = BEGINS.get(name, 0)
            have = VEGE if name == "vege" else filmed(own) - skip
            assert have >= n * 0.92, "%s: only %d frames for %d" % (name, have, n)
            src = Reel(own, have=have, want=n)
            for _ in range(skip):
                src.read()
        over = None
        if hud and os.path.exists(os.path.join(d, "hud_%s_0.mkv" % lang)):
            over = [Reel(os.path.join(d, "hud_%s_%d.mkv" % (lang, k))) for k in (0, 1)]
        which = 0 if lang == "hu" else 1
        lift = LIFT.get(name, 1.0) if opt("lift", "1") == "1" else 1.0
        if text is None:
            caps = []
        elif isinstance(text, int):
            caps = in_line(LIST[which])[:text]
        else:
            caps = [(caption(text[which]), W / 2)]
        cy = 806 if hud else 884
        if name == "vege":
            cy = 930
        if name == "falu":                                          # the four of them stand behind it
            cy = 1000
        for i in range(n):
            t = i / FPS
            f = src.next() if src else None
            b, w = (over[0].next(), over[1].next()) if over else (None, None)
            if stills and at - n + i not in stills:
                continue
            f = np.full((H, W, 3), 40, np.float32) if f is None else f.copy() if name == "vege" else tone(f, vig, lift)      # (vege.py has done it)
            if b is not None and w is not None:
                f = b + f * np.clip((w - b) / 255, 0, 1)
            if name == "szem" and t < 0.5:
                f = f * (t / 0.5)
            if name == "vege" and t < 0.25:
                f = f + (255 - f) * (1 - t / 0.25) * 0.7                 # the last rocket's flash
            for j, (cap, cx) in enumerate(caps):
                new = j == len(caps) - 1                            # (the others have been there since the shot before)
                if t >= when[1] or (new and t < when[0]):
                    continue
                s = max(0.0, t - when[0])
                a = min(1.0, (when[1] - t) / 0.10 + (0.0 if when[1] < n / FPS - 0.02 else 1.0))
                if new:
                    a *= min(1.0, s / 0.07 + 0.2)
                if when[0] < 0:
                    s = t
                    a = 1.0
                k = (pop(s) if new and when[0] >= 0 else 1.0) * (1.0 if isinstance(text, int) else 1.0 + 0.004 * s)
                if name == "vege" and t >= PLOP:
                    k *= 1.0 + 0.07 * math.exp(-(t - PLOP) / 0.10)
                lay(f, cap, cx, cy + (0.0 if isinstance(text, int) else math.sin(t * 1.3) * 1.5), k, a)
            if name == "vege" and t > n / FPS - 0.5:
                f = f * max(0.0, (n / FPS - t) / 0.5)
            if not quick:
                f = f + grain.normal(0, 1.3, (H // 2, W // 2, 1)).astype(np.float32).repeat(2, 0).repeat(2, 1)
            f = np.clip(f + 0.5, 0, 255).astype(np.uint8)
            if stills:
                Image.fromarray(f).save("%s_%04d.png" % (out[:-4], at - n + i))
            else:
                enc.stdin.write(f.tobytes())
        for r in ([src] if src else []) + (over or []):
            r.close()
        print("%6.2f  %s" % (t0, name), flush=True)
    if enc:
        enc.stdin.close()
        enc.wait()


def read(path):
    r = subprocess.run(["ffmpeg", "-v", "error", "-i", path, "-f", "f32le", "-ac", "2", "-ar", str(RATE), "-"], capture_output=True)
    return np.frombuffer(r.stdout, np.float32).reshape(-1, 2).copy()


def sound(film, zene, out):
    total = sum(s[1] for s in SHOTS) / FPS
    n = int(total * RATE)
    game = np.zeros((n + RATE, 2), np.float32)
    at = 0
    for name, frames, _hud, lvl, _t, _w in SHOTS:
        p = os.path.join(folder(film, name, "hu"), "hang.wav")
        i = int(at / FPS * RATE)
        k = int(frames / FPS * RATE)
        at += frames
        if not os.path.exists(p):
            continue
        b = int(BEGINS.get(name, 0) / FPS * RATE)
        s = read(p)[b:b + k + int(0.12 * RATE)]                     # it runs a little under the next picture
        env = np.ones(len(s), np.float32)
        a, b = int(0.03 * RATE), int(0.15 * RATE)
        env[:a] = np.linspace(0, 1, a)
        env[-b:] *= np.linspace(1, 0, b)
        s = s * env[:, None] * lvl
        game[i:i + len(s)] += s[:max(0, len(game) - i)]
    for file, late, lvl in (("pick", 0.0, 0.35), ("plop", 0.02, 0.75), ("clink", 0.05, 0.10)):       # the last word is a snail's
        s = read(os.path.join(ROOT, "assets", "sounds", file + ".wav")) * lvl
        i = int((total - VEGE / FPS + PLOP + late) * RATE)
        s = s[:len(game) - i]
        game[i:i + len(s)] += s
    m = read(zene)
    music = np.zeros_like(game)
    music[:min(len(m), len(game))] = m[:len(game)]
    # the tune steps back a little whenever the game has something to say
    win = int(0.05 * RATE)
    loud = np.sqrt(np.maximum(uniform_filter1d((game ** 2).mean(1).astype(np.float64), win, mode="constant"), 0))
    duck = 1 - 0.30 * np.clip((loud - 0.05) / 0.12, 0, 1)
    ker = np.hanning(int(0.25 * RATE))
    duck = fftconvolve(np.pad(duck, len(ker) // 2, mode="edge"), ker / ker.sum(), "same")[len(ker) // 2:len(ker) // 2 + len(game)]
    mix = game * float(opt("game", 1.0)) + music * duck[:, None] * float(opt("music", 0.80))
    mix = mix[:n]
    mix[-int(0.4 * RATE):] *= np.linspace(1, 0, int(0.4 * RATE))[:, None]
    peak = float(np.abs(mix).max())
    print("sound: game rms %.3f, music rms %.3f, peak %.2f" % (np.sqrt((game ** 2).mean()), np.sqrt((music ** 2).mean()), peak), flush=True)
    with wave.open(out, "wb") as w:
        w.setnchannels(2)
        w.setsampwidth(2)
        w.setframerate(RATE)
        w.writeframes((np.tanh(np.clip(mix, -2, 2) * 1.0) * 32000).astype(np.int16).tobytes())


def main():
    film, zene, out, lang = sys.argv[1:5]
    if opt("stills") or opt("part"):
        return picture(film, out, lang)
    tmp = out[:-4]
    sound(film, zene, tmp + "_hang.wav")
    parts = int(opt("parts", 1))
    if parts > 1:
        each = [tmp + "_kep%d.mp4" % i for i in range(parts)]
        jobs = [subprocess.Popen([sys.executable, __file__, film, zene, f, lang, "--part=%d/%d" % (i, parts)] + (["--quick"] if "--quick" in sys.argv else [])) for i, f in enumerate(each)]
        assert not any([j.wait() for j in jobs])
        with open(tmp + "_kep.txt", "w") as f:
            f.write("".join("file '%s'\n" % os.path.abspath(e) for e in each))
        subprocess.run(["ffmpeg", "-y", "-v", "error", "-f", "concat", "-safe", "0", "-i", tmp + "_kep.txt", "-c", "copy", tmp + "_kep.mp4"], check=True)
        for f in each + [tmp + "_kep.txt"]:
            os.remove(f)
    else:
        picture(film, tmp + "_kep.mp4", lang)
    cut = ["-ss", opt("from"), "-to", opt("to", "999")] if opt("from") else []
    subprocess.run(["ffmpeg", "-y", "-v", "error", "-i", tmp + "_kep.mp4"] + cut + ["-i", tmp + "_hang.wav", "-map", "0:v", "-map", "1:a", "-c:v", "copy",
                    "-af", "loudnorm=I=-15:TP=-1.2:LRA=9,aresample=48000", "-c:a", "aac", "-b:a", "192k", "-shortest", "-movflags", "+faststart", out], check=True)
    os.remove(tmp + "_kep.mp4")
    os.remove(tmp + "_hang.wav")
    print(subprocess.run(["ffprobe", "-v", "error", "-show_entries", "format=duration,bit_rate:stream=codec_name,width,height,r_frame_rate", "-of", "compact", out], capture_output=True, text=True).stdout)


if __name__ == "__main__":
    main()
