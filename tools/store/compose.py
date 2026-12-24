"""Finishes the store's pictures: takes the big renders of art.gd, grades them, lets it rain, and writes
every size Steamworks asks for.   python3 tools/store/compose.py <renders dir> <out dir> [only,these]

Renders (all of them larger than what comes out):
  hu_main hu_header hu_small hu_vertical hu_library  and the same with en_   - with the title in the grass
  hu_logo en_logo                                                            - cut out by kivag.py
  hero land                                                                  - no letters in them
  ikon                                                                       - the snail, cut out
Sizes: partner.steamgames.com/doc/store/assets/standard, .../libraryassets, .../community"""
import json
import os
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFilter
from scipy import ndimage as nd

SRC, OUT = sys.argv[1], sys.argv[2]
ONLY = sys.argv[3].split(",") if len(sys.argv) > 3 else None
SIZES = {"main": (1232, 706), "header": (920, 430), "small": (462, 174), "vertical": (748, 896), "library": (600, 900)}
NAMES = {"main": "main_capsule", "header": "header_capsule", "small": "small_capsule", "vertical": "vertical_capsule", "library": "library_capsule"}


def load(name):
    p = os.path.join(SRC, name + ".png")
    return np.asarray(Image.open(p).convert("RGB")).astype(np.float32) / 255 if os.path.exists(p) else None


def save(a, path, w=None, h=None):
    im = Image.fromarray((np.clip(a, 0, 1) * 255 + 0.5).astype(np.uint8))
    if w:
        im = im.resize((w, h), Image.LANCZOS)
    im.save(path)
    return im


def small(a, w, h):
    """Down to its final size in linear light, so that lamps and moonlit edges keep their brightness."""
    a = np.where(a <= 0.04045, a / 12.92, ((a + 0.055) / 1.055) ** 2.4)
    H, W = a.shape[:2]
    k = max(w / W, h / H)
    cw, ch = w / k, h / k
    x, y = max(0.0, (W - cw) / 2), max(0.0, (H - ch) / 2)
    cw, ch = min(cw, W - x), min(ch, H - y)
    q = np.dstack([np.asarray(Image.fromarray(a[..., c]).resize((w, h), Image.LANCZOS, box=(x, y, x + cw, y + ch))) for c in range(3)])
    q = np.clip(q, 0, 1)
    return np.where(q <= 0.0031308, q * 12.92, 1.055 * q ** (1 / 2.4) - 0.055)


def luma(a):
    return (a * (0.2126, 0.7152, 0.0722)).sum(2, keepdims=True)


def grade(a, sat=1.14, con=1.10, warm=1.0, lift=0.0, vig=0.22):
    """Stronger colours, honey in the lights and night blue in the shadows, the corners a little darker."""
    l = luma(a)
    a = l + (a - l) * sat
    a = np.clip(a, 0, 1)
    s = a * a * (3 - 2 * a)
    a = a + (s - a) * (con - 1.0) * 4.0
    l = luma(a)
    hi, lo = np.clip((l - 0.45) / 0.55, 0, 1), np.clip((0.40 - l) / 0.40, 0, 1)
    a = a * (1 + warm * hi * (np.array([0.035, 0.008, -0.055]))) + warm * lo * np.array([-0.006, 0.0, 0.020]) * 1.2
    a = a + lift * (1 - a) * a * 4 * 0.25
    H, W = a.shape[:2]
    y, x = np.mgrid[0:H, 0:W]
    d = np.hypot((x / W - 0.5) * 1.0, (y / H - 0.5) * 1.0) / 0.7071
    return np.clip(a * (1 - vig * np.clip(d - 0.35, 0, 1)[..., None] ** 1.6 * 1.9), 0, 1)


def glow(a, amount=0.16, r=0.012, at=0.72):
    """What is very bright shines over its edge."""
    w = a.shape[1]
    l = np.clip((luma(a) - at) / (1 - at), 0, 1)
    b = nd.gaussian_filter(a * l, (r * w, r * w, 0)) * 0.6 + nd.gaussian_filter(a * l, (r * 4 * w, r * 4 * w, 0)) * 0.8
    return 1 - (1 - a) * (1 - np.clip(b * amount * 4, 0, 1))


def rain(a, n, seed, long=0.05, alpha=0.16, tilt=0.09, keep=None):
    """Thin streaks of drops, brighter where there is light behind them. keep: where it must stay clear (0..1)."""
    H, W = a.shape[:2]
    r = np.random.default_rng(seed)
    im = Image.new("F", (W, H), 0.0)
    d = ImageDraw.Draw(im)
    for _ in range(int(n)):
        z = r.random() ** 2.2                       # 0 far, 1 right before the lens
        x, y = r.uniform(-0.05, 1.05) * W, r.uniform(-0.1, 1.05) * H
        l = long * H * (0.35 + 1.4 * z) * r.uniform(0.7, 1.3)
        v = alpha * (0.35 + 0.65 * z) * r.uniform(0.5, 1.0)
        k = 9
        for i in range(k):                          # thicker towards its lower end
            t0, t1 = i / k, (i + 1) / k
            d.line([x - tilt * l * t0, y + l * t0, x - tilt * l * t1, y + l * t1], fill=v * (0.25 + 0.75 * t1), width=max(1, int(round((0.5 + 1.6 * z) * W / 1900))))
    m = nd.gaussian_filter(np.asarray(im), 0.7 * W / 1900)[..., None]
    light = np.clip(nd.gaussian_filter(luma(a)[..., 0], 0.02 * W) * 2.2 + 0.25, 0, 1)[..., None]
    m = m * light
    if keep is not None:
        m = m * (1 - keep[..., None])
    return a + (np.array([0.80, 0.88, 1.0]) - a) * np.clip(m, 0, 1)


def beam(a, p, q, da, db, wide=0.20, amount=0.34, seed=3):
    """A headlamp's light in the damp air, from p towards q (parts of the picture); da, db: how far they are."""
    H, W = a.shape[:2]
    y, x = np.mgrid[0:H, 0:W].astype(np.float32)
    p, q = np.array([p[0] * W, p[1] * H]), np.array([q[0] * W, q[1] * H])
    v = q - p
    n = np.hypot(*v)
    u = v / n
    s = ((x - p[0]) * u[0] + (y - p[1]) * u[1]) / n
    c = (-(x - p[0]) * u[1] + (y - p[1]) * u[0]) / n
    half = 0.012 + wide * np.clip(s, 0, 9)
    k = np.exp(-np.clip(np.abs(c) / half, 0, 5) ** 2.6 * 1.6) * np.clip(s / 0.015, 0, 1) * np.exp(-np.clip(s, 0, 9) * 1.35) * (0.10 / (0.10 + np.clip(s, 0, 9))) ** 0.35
    nz = np.random.default_rng(seed).standard_normal((H // 8 + 2, W // 8 + 2))
    nz = nd.zoom(nd.gaussian_filter(nz, 9), 8, order=1)[:H, :W]
    k = k * np.clip(1 + 0.35 * nz / nz.std(), 0.3, 1.8)
    return 1 - (1 - a) * (1 - np.clip(k * amount, 0, 1)[..., None] * np.array([1.0, 0.93, 0.76]))


def crisp(a, r=0.7, k=0.55):
    im = Image.fromarray((np.clip(a, 0, 1) * 255 + 0.5).astype(np.uint8)).filter(ImageFilter.UnsharpMask(r, int(k * 100), 1))
    return np.asarray(im).astype(np.float32) / 255


def title_place(name):
    """Where the letters are: there it rains less."""
    return None


def capsule(lang, kind):
    a = load("%s_%s" % (lang, kind))
    if a is None:
        return
    m = round(a.shape[1] * 0.006)                   # (the lens blur leaves a few dark rows along the edge)
    a = a[m:-m, m:-m]
    w, h = SIZES[kind]
    k = 2 if kind != "small" else 3
    a = small(a, w * k, h * k) if a.shape[1] > w * k * 1.05 else a
    a = glow(a)
    a = rain(a, {"main": 420, "header": 300, "small": 0, "vertical": 330, "library": 300}[kind], 5, 0.07, 0.26)
    a = grade(a, *{"small": (1.24, 1.13, 1.0, 0.10, 0.10)}.get(kind, (1.18, 1.11, 1.0, 0.03, 0.20)))
    a = crisp(small(a, w, h), 0.6, 0.5 if kind != "small" else 0.75)
    d = os.path.join(OUT, lang)
    os.makedirs(d, exist_ok=True)
    save(a, os.path.join(d, "%s_%dx%d.png" % (NAMES[kind], w, h)))
    if kind == "header":
        save(a, os.path.join(d, "library_header_%dx%d.png" % (w, h)))
    if kind == "small":                             # what Steam makes of it by itself, to see that it can be read
        for s in ((184, 69), (120, 45)):
            save(small(a, *s), os.path.join(SRC, "%s_kicsi_%d.png" % (lang, s[0])))


def logo(lang):
    p = os.path.join(SRC, lang + "_logo.png")
    if not os.path.exists(p):
        return
    im = Image.open(p).convert("RGBA")
    a = np.asarray(im).astype(np.float32) / 255
    rgb = grade(a[..., :3], 1.28, 1.13, 1.0, 0.0, 0.0)
    im = Image.fromarray((np.dstack([rgb, a[..., 3:]]) * 255 + 0.5).astype(np.uint8), "RGBA")
    im = im.crop(im.getchannel("A").point(lambda v: 255 if v > 5 else 0).getbbox())
    pre = np.asarray(im).astype(np.float32) / 255
    w, h = 1280, round(im.height * 1280 / im.width)
    q = np.dstack([np.asarray(Image.fromarray(c).resize((w - 24, round((h - 24 * h / w))), Image.LANCZOS)) for c in (pre[..., 0] * pre[..., 3], pre[..., 1] * pre[..., 3], pre[..., 2] * pre[..., 3], pre[..., 3])])
    al = np.clip(q[..., 3:], 0, 1)
    q = np.dstack([np.clip(q[..., :3] / np.maximum(al, 1e-3), 0, 1), al])
    card = Image.new("RGBA", (w, q.shape[0] + 24), (0, 0, 0, 0))
    card.paste(Image.fromarray((q * 255 + 0.5).astype(np.uint8), "RGBA"), (12, 12))
    d = os.path.join(OUT, lang)
    os.makedirs(d, exist_ok=True)
    card.save(os.path.join(d, "library_logo_%dx%d.png" % card.size))


def hero():
    a = load("hero")
    if a is None:
        return
    # the one who runs after the bucket has it in his lamp
    a = beam(a, (0.7000, 0.381), (0.905, 0.585), 1, 1, wide=0.17, amount=0.30)
    a = glow(a, 0.16, 0.006)
    a = rain(a, 700, 9, 0.075, 0.18)
    a = grade(a, 1.18, 1.11, 1.0, 0.04, 0.14)
    a = small(a, 3840, 1240) if a.shape[1] != 3840 else a
    save(crisp(a, 0.8, 0.4), os.path.join(OUT, "library_hero_3840x1240.png"))


def land():
    a = load("land")
    if a is None:
        return
    a = small(a, 1438, 810)
    a = nd.gaussian_filter(a, (1.6, 1.6, 0))
    l = luma(a)
    a = l + (a - l) * 0.86
    a = a * np.array([0.80, 0.86, 1.06]) * 0.62
    y, x = np.mgrid[0:810, 0:1438]
    mid = np.exp(-((x / 1438 - 0.5) / 0.30) ** 4)[..., None]          # the page's own column lies here
    save(a * (1 - 0.38 * mid), os.path.join(OUT, "page_background_1438x810.png"))


def icon():
    p = os.path.join(SRC, "ikon.png")
    if not os.path.exists(p):
        return
    N = 1024
    y, x = np.mgrid[0:N, 0:N] / N
    top, low = np.array([0.075, 0.085, 0.235]), np.array([0.235, 0.185, 0.395])
    a = top + (low - top) * np.clip(y / 0.72, 0, 1)[..., None] ** 1.3
    # the moon and its light in the damp air
    mx, my, R = 0.545, 0.415, 0.335
    d = np.hypot(x - mx, y - my)
    a = a + np.array([0.62, 0.66, 0.95]) * (0.50 * np.exp(-np.clip(d - R, 0, 9) / 0.055) + 0.34 * np.exp(-np.clip(d - R, 0, 9) / 0.20))[..., None]
    n = int(2 * R * N / 0.94)
    moon = Image.open(os.path.join(SRC, "hold.png")).convert("RGBA").resize((n, n), Image.LANCZOS)
    im = Image.fromarray((np.clip(a, 0, 1) * 255).astype(np.uint8)).convert("RGBA")
    im.alpha_composite(moon, (int(mx * N - n / 2), int(my * N - n / 2)))
    # the meadow it crawls over: a dark hill with blades of grass
    r = np.random.default_rng(4)
    hill = Image.new("L", (N, N), 0)
    dr = ImageDraw.Draw(hill)
    top_y = lambda q: 0.815 - 0.035 * np.sin(q * 3.0 + 0.3)
    dr.polygon([(0, N)] + [(i, top_y(i / N) * N) for i in range(0, N + 8, 8)] + [(N, N)], fill=255)
    blades = Image.new("RGBA", (N, N), (0, 0, 0, 0))
    db = ImageDraw.Draw(blades)
    soil = Image.new("RGBA", (N, N), (12, 30, 30, 255))
    im.paste(soil, (0, 0), hill)
    s = Image.open(p).convert("RGBA")
    s = s.crop(s.getchannel("A").point(lambda v: 255 if v > 8 else 0).getbbox())
    q = np.asarray(s).astype(np.float32) / 255
    rgb = grade(q[..., :3], 1.45, 1.16, 1.0, 0.10, 0.0)
    s = Image.fromarray((np.dstack([np.clip(rgb * 1.06, 0, 1), q[..., 3:]]) * 255 + 0.5).astype(np.uint8), "RGBA")
    w = int(N * 0.90)
    s = s.resize((w, round(s.height * w / s.width)), Image.LANCZOS)
    at = (int(N * 0.045), int(N * 0.862) - s.height)
    sh = Image.new("RGBA", (N, N), (0, 0, 0, 0))
    ImageDraw.Draw(sh).ellipse([at[0] + w * 0.06, N * 0.800, at[0] + w * 0.97, N * 0.905], fill=(4, 10, 14, 210))
    im.alpha_composite(sh.filter(ImageFilter.GaussianBlur(16)))
    im.alpha_composite(s, at)
    for i in range(330):
        q0 = r.uniform(-0.02, 1.02)
        z = r.random()
        y0 = (0.865 + 0.16 * z) * N
        l = (0.06 + 0.07 * r.random()) * N * (0.7 + 0.7 * z)
        b = r.uniform(-0.35, 0.35)
        c = np.array([20, 58, 44]) * (0.70 + 0.5 * r.random()) + np.array([44, 46, 2]) * r.random() * (1 if 0.1 < q0 < 0.8 else 0.35)
        wd = N * (0.007 + 0.008 * z)
        px = q0 * N
        tip, mid = (px + b * l, y0 - l), px + b * l * 0.4
        # folded along its middle: one half catches the moon
        db.polygon([(px - wd, y0), (mid - wd * 0.7, y0 - l * 0.55), tip, (mid, y0 - l * 0.5), (px, y0)], fill=tuple(int(v) for v in c * 0.72) + (255,))
        db.polygon([(px, y0), (mid, y0 - l * 0.5), tip, (mid + wd * 0.7, y0 - l * 0.55), (px + wd, y0)], fill=tuple(int(v) for v in np.minimum(c * 1.22, 255)) + (255,))
    # it is dark down between them
    q = np.asarray(blades).astype(np.float32)
    q[..., :3] *= np.clip(1.25 - 1.15 * np.clip((y - 0.80) / 0.20, 0, 1), 0.1, 2)[..., None]
    blades = Image.fromarray(np.clip(q, 0, 255).astype(np.uint8), "RGBA")
    im.alpha_composite(blades)
    a = np.asarray(im.convert("RGB")).astype(np.float32) / 255
    a = grade(glow(a, 0.10, 0.012, 0.8), 1.10, 1.06, 1.0, 0.0, 0.30)
    sq = Image.fromarray((np.clip(a, 0, 1) * 255 + 0.5).astype(np.uint8))
    sq.resize((184, 184), Image.LANCZOS).filter(ImageFilter.UnsharpMask(0.6, 60, 1)).save(os.path.join(OUT, "app_icon_184x184.jpg"), quality=95, subsampling=0)
    mask = Image.new("L", (N, N), 0)
    ImageDraw.Draw(mask).rounded_rectangle([12, 12, N - 13, N - 13], int(N * 0.21), fill=255)
    ic = sq.convert("RGBA")
    ic.putalpha(mask)
    ic = ic.resize((512, 512), Image.LANCZOS)
    ic.save(os.path.join(OUT, "shortcut_icon_512x512.png"))
    ic.resize((256, 256), Image.LANCZOS).save(os.path.join(OUT, "shortcut_icon_256x256.ico"), sizes=[(256, 256), (128, 128), (64, 64), (48, 48), (32, 32), (16, 16)])
    strip = Image.new("RGB", (512 + 256 + 64 + 32 + 60, 512), (27, 40, 56))
    xx = 0
    for z in (512, 256, 64, 32):
        q = ic.resize((z, z), Image.LANCZOS)
        strip.paste(q, (xx, 0), q)
        xx += z + 15
    strip.save(os.path.join(SRC, "ikon_proba.png"))


os.makedirs(OUT, exist_ok=True)
jobs = {}
for lang in ("hu", "en"):
    for kind in SIZES:
        jobs["%s_%s" % (lang, kind)] = lambda l=lang, k=kind: capsule(l, k)
    jobs[lang + "_logo"] = lambda l=lang: logo(l)
jobs.update(hero=hero, land=land, ikon=icon)
for n, f in jobs.items():
    if ONLY is None or n in ONLY:
        f()
        print("ok", n)
