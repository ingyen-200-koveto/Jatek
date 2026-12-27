"""The game's icon: the big snail off the buyer's roof looks out of a night-coloured tile, his headlamp on.
    python3 tools/ikon/ikon.py SNAIL.png OUT_DIR [lens x,y]
SNAIL.png: the snail alone with a clear background (tools/ikon/ikon.gd renders it, and prints where the lens is).
Writes icon.png (256), icon.ico (16..256; up to 48 px a closer cut of his head), icon_1024.png, icon_square.jpg (184)."""
import os
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

N = 1024
HI, LO, MOON = (np.array(c, float) / 255 for c in ((0x2f, 0x8f, 0x86), (0x0c, 0x2b, 0x33), (0xff, 0xdc, 0x92)))
Y, X = np.mgrid[0:N, 0:N] / N


def tile(top, m=0.030, r=0.17):
    im = Image.new("L", (N * 2, N * 2), 0)
    ImageDraw.Draw(im).rounded_rectangle((m * 2 * N, top * 2 * N, (1 - m) * 2 * N, (1 - m) * 2 * N), r * 2 * N, fill=255)
    return np.asarray(im.resize((N, N), Image.LANCZOS), float) / 255


def back(moon):
    d = np.hypot(X - 0.46, (Y - 0.52) * 1.05)
    c = LO + (HI - LO) * (np.clip(1 - d / 0.72, 0, 1) ** 1.25)[..., None]
    mx, my, mr = moon
    md = np.hypot(X - mx, Y - my)
    disc = np.clip((mr - md) / 0.005, 0, 1)
    halo = np.exp(-np.clip(md - mr, 0, 9) / 0.10) * 0.42
    # a few faint seas, and the disc darker towards its edge
    face = np.ones_like(X)
    for ax, ay, ar, k in ((-0.35, -0.30, 0.30, 0.10), (0.25, 0.05, 0.36, 0.09), (-0.10, 0.45, 0.26, 0.08), (0.45, -0.45, 0.16, 0.07), (-0.62, 0.20, 0.15, 0.06)):
        face -= k * np.clip(1.25 - np.hypot(X - mx - ax * mr, Y - my - ay * mr) / (ar * mr), 0, 1) ** 0.6
    face *= 1 - 0.10 * np.clip(md / mr, 0, 1) ** 4
    return np.clip(c + (MOON * face[..., None] - c) * np.maximum(disc * 0.95, halo * (1 - disc))[..., None], 0, 1)


def compose(snail, lens, top=0.17, scale=1.0, shift=(0.0, 0.0), square=False, moon=(0.70, 0.40, 0.235)):
    lx, ly = lens[0] * scale + shift[0], lens[1] * scale + shift[1]
    m = np.ones((N, N)) if square else tile(top)
    c = back(moon)
    a, r = np.arctan2(Y - ly, X - lx), np.hypot(X - lx, Y - ly)
    beam = np.clip(1 - np.abs(a - 0.42) / 0.44, 0, 1) ** 0.8 * np.clip(1 - r / 0.62, 0, 1)
    c = c + (np.array([1.0, 0.93, 0.70]) - c) * beam[..., None] * 0.75
    pad = Image.new("RGBA", (N, N), (0, 0, 0, 0))
    pad.paste(snail.resize((round(N * scale),) * 2, Image.LANCZOS), (round(shift[0] * N), round(shift[1] * N)))
    s = np.asarray(pad, float) / 255
    rgb, al = s[..., :3], s[..., 3]
    # his eyes stand out over the tile's upper edge; everywhere else the tile cuts him off
    free = np.zeros_like(Y) if square else np.clip((top + 0.17 - Y) / 0.004, 0, 1)
    seen = al * np.maximum(m, free)
    sh = np.asarray(Image.fromarray((al * 255).astype("uint8")).filter(ImageFilter.GaussianBlur(N * 0.018)), float) / 255
    sh = np.roll(np.roll(sh, round(N * 0.012), 0), round(-N * 0.012), 1)
    c = c * (1 - 0.42 * sh[..., None])
    out = np.where((seen > m)[..., None], rgb, c * (1 - seen[..., None]) + rgb * seen[..., None])
    # the lens: a clean bright glass and its glow over everything
    k = scale
    glass = np.clip((0.0455 * k - r) / 0.004, 0, 1)
    out = out + (np.array([1.0, 0.985, 0.93]) - out) * glass[..., None]
    g = np.exp(-(r / (0.055 * k)) ** 2) * 0.70 + np.exp(-r / (0.075 * k)) * 0.50
    out = 1 - (1 - np.clip(out, 0, 1)) * (1 - np.clip(g, 0, 1)[..., None] * np.array([1.0, 0.88, 0.60]) * 0.85)
    return Image.fromarray((np.dstack([np.clip(out, 0, 1), np.clip(np.maximum(m, seen), 0, 1)]) * 255 + 0.5).astype("uint8"), "RGBA")


def small(im, px):
    t = im.resize((px, px), Image.LANCZOS)
    r, g, b, a = t.split()
    rgb = Image.merge("RGB", (r, g, b)).filter(ImageFilter.UnsharpMask(0.7, 70, 0))
    return Image.merge("RGBA", (*rgb.split(), a))


if __name__ == "__main__":
    snail, out = Image.open(sys.argv[1]).convert("RGBA"), sys.argv[2]
    lens = tuple(float(v) for v in (sys.argv[3] if len(sys.argv) > 3 else "0.666,0.668").split(","))
    os.makedirs(out, exist_ok=True)
    big = compose(snail, lens)
    near = compose(snail, lens, top=0.13, scale=1.34, shift=(-0.265, -0.100), moon=(0.78, 0.44, 0.24))
    big.save(os.path.join(out, "icon_1024.png"), optimize=True)
    big.resize((256, 256), Image.LANCZOS).save(os.path.join(out, "icon.png"), optimize=True)
    sizes = (256, 128, 96, 64, 48, 40, 32, 24, 20, 16)
    ims = [small(big if s > 48 else near, s) for s in sizes]
    ims[0].save(os.path.join(out, "icon.ico"), sizes=[(s, s) for s in sizes], append_images=ims[1:])
    compose(snail, lens, scale=1.10, shift=(-0.06, -0.075), square=True).convert("RGB").resize((184, 184), Image.LANCZOS).save(os.path.join(out, "icon_square.jpg"), quality=95, subsampling=0)
    sheet = Image.new("RGB", (1024 + 580, 1024), (32, 34, 38))
    ImageDraw.Draw(sheet).rectangle((1314, 0, 1604, 1024), fill=(236, 238, 240))
    sheet.paste(big, (0, 0), big)
    for col in (1034, 1324):
        y = 10
        for t in ims:
            sheet.paste(t, (col, y), t)
            y += t.size[1] + 10
    sheet.paste(Image.open(os.path.join(out, "icon_square.jpg")), (1034 + 95, 480))
    sheet.save(os.path.join(out, "lap.png"))
