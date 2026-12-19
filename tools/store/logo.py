"""The game's logo: the title in Fredoka with a thick chocolate outline, and a snail crawling over
the first letter. Drawn at twice the size and scaled down for clean edges.
python3 tools/store/logo.py out.png "Csigaszedő" [height]"""
import math, sys
from PIL import Image, ImageDraw, ImageFilter, ImageFont

FONT = "assets/fonts/Fredoka.ttf"
INK = (42, 23, 11, 255)
CREAM_TOP = (255, 246, 222)
CREAM_BOT = (246, 196, 104)


def font(size, weight=650):
    f = ImageFont.truetype(FONT, size)
    f.set_variation_by_axes([weight, 100])
    return f


def snail(scale):
    """A snail facing right, about 300x220 units, drawn at `scale`."""
    W, H = int(330 * scale), int(250 * scale)
    im = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    s = scale
    o = int(10 * s)  # outline
    # body: a long soft foot with the head raised at the right, two eye stalks
    foot = [(20, 205), (60, 190), (150, 188), (230, 185), (262, 160), (282, 120), (300, 110), (312, 128),
            (306, 170), (290, 200), (250, 220), (150, 226), (60, 226), (24, 222)]
    foot = [(x * s, y * s) for x, y in foot]
    d.polygon(foot, fill=INK)
    d.line(foot + [foot[0]], fill=INK, width=o * 2, joint="curve")
    inner = [(20, 205), (60, 190), (150, 188), (230, 185), (262, 160), (282, 120), (300, 110), (312, 128),
             (306, 170), (290, 200), (250, 220), (150, 226), (60, 226), (24, 222)]
    d.polygon([(x * s, y * s) for x, y in inner], fill=(232, 204, 160))
    # eye stalks
    for (bx, by, tx, ty) in [(288, 120, 300, 40), (300, 118, 330, 52)]:
        d.line([(bx * s, by * s), (tx * s, ty * s)], fill=INK, width=int(22 * s))
        d.line([(bx * s, by * s), (tx * s, ty * s)], fill=(232, 204, 160), width=int(10 * s))
        r = 13 * s
        d.ellipse([tx * s - r, ty * s - r, tx * s + r, ty * s + r], fill=INK)
        r2 = 4 * s
        d.ellipse([tx * s - r2 + 3 * s, ty * s - r2 - 3 * s, tx * s + r2 + 3 * s, ty * s + r2 - 3 * s], fill=(255, 255, 255))
    # a smile
    d.arc([272 * s, 140 * s, 300 * s, 168 * s], 20, 120, fill=INK, width=int(5 * s))
    # the shell: a round coil with growth bands, sitting on the back
    cx, cy, R = 150 * s, 118 * s, 92 * s
    d.ellipse([cx - R - o, cy - R - o, cx + R + o, cy + R + o], fill=INK)
    d.ellipse([cx - R, cy - R, cx + R, cy + R], fill=(201, 124, 62))
    # darker lower half for volume
    shade = Image.new("RGBA", im.size, (0, 0, 0, 0))
    ds = ImageDraw.Draw(shade)
    ds.ellipse([cx - R * 0.95, cy - R * 0.2, cx + R * 1.05, cy + R * 1.05], fill=(120, 60, 24, 90))
    shade = shade.filter(ImageFilter.GaussianBlur(14 * s))
    mask = Image.new("L", im.size, 0)
    ImageDraw.Draw(mask).ellipse([cx - R, cy - R, cx + R, cy + R], fill=255)
    im.paste(Image.alpha_composite(im, shade), (0, 0), mask)
    d = ImageDraw.Draw(im)
    # the spiral line
    pts = []
    turns = 2.6
    for i in range(400):
        t = i / 399
        a = -math.pi * 0.35 + t * turns * 2 * math.pi
        r = R * 0.9 * (1 - t) ** 1.25 + R * 0.04
        pts.append((cx + 8 * s + math.cos(a) * r * 0.98, cy + 4 * s + math.sin(a) * r))
    d.line(pts, fill=(78, 36, 14), width=int(11 * s), joint="curve")
    # a band of colour along the coil
    pts2 = [(x, y) for x, y in pts[30:330]]
    d.line(pts2, fill=(236, 170, 92), width=int(5 * s), joint="curve")
    # gloss: wet after the rain
    d.ellipse([cx - R * 0.62, cy - R * 0.78, cx - R * 0.18, cy - R * 0.48], fill=(255, 226, 170, 170))
    d.ellipse([cx - R * 0.15, cy - R * 0.86, cx - R * 0.02, cy - R * 0.73], fill=(255, 246, 225, 220))
    return im


def logo(text, height=720, with_snail=True):
    k = 2
    size = int(height * 0.62 * k)
    f = font(size)
    bbox = f.getbbox(text)
    tw, th = bbox[2] - bbox[0], bbox[3] - bbox[1]
    pad = int(size * 0.36)
    top = int(size * 0.55) if with_snail else pad
    W, H = tw + pad * 2, th + top + pad
    stroke = int(size * 0.075)
    tx, ty = pad - bbox[0], top - bbox[1]
    # gradient fill through a text mask
    mask = Image.new("L", (W, H), 0)
    ImageDraw.Draw(mask).text((tx, ty), text, font=f, fill=255)
    grad = Image.new("RGBA", (W, H))
    gd = ImageDraw.Draw(grad)
    for y in range(H):
        t = min(1.0, max(0.0, (y - ty) / max(1, th * 1.1)))
        c = tuple(int(CREAM_TOP[i] + (CREAM_BOT[i] - CREAM_TOP[i]) * t) for i in range(3)) + (255,)
        gd.line([(0, y), (W, y)], fill=c)
    outline = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    ImageDraw.Draw(outline).text((tx, ty), text, font=f, fill=INK, stroke_width=stroke, stroke_fill=INK)
    # a soft drop shadow under everything
    shadow = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    ImageDraw.Draw(shadow).text((tx, ty + int(size * 0.07)), text, font=f, fill=(10, 5, 2, 170), stroke_width=stroke, stroke_fill=(10, 5, 2, 170))
    shadow = shadow.filter(ImageFilter.GaussianBlur(size * 0.03))
    out = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    out = Image.alpha_composite(out, shadow)
    out = Image.alpha_composite(out, outline)
    fill = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    fill.paste(grad, (0, 0), mask)
    out = Image.alpha_composite(out, fill)
    # a thin light line inside the top of the letters, like a glaze
    hl = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    ImageDraw.Draw(hl).text((tx, ty - int(size * 0.025)), text, font=f, fill=(255, 255, 255, 70))
    hl_mask = mask.copy()
    out = Image.alpha_composite(out, Image.composite(hl, Image.new("RGBA", (W, H), (0, 0, 0, 0)), hl_mask))
    if with_snail:
        sn = snail(size / 330 * 0.9)
        # crawling over the top of the first letter
        first_w = f.getbbox(text[0])[2]
        sx = int(tx + first_w * 0.05)
        sy = int(ty + bbox[1] - sn.height * 0.86 + size * 0.05)
        sh = Image.new("RGBA", (W, H), (0, 0, 0, 0))
        sh.paste(Image.new("RGBA", sn.size, (10, 5, 2, 150)), (sx, sy + int(size * 0.05)), sn)
        sh = sh.filter(ImageFilter.GaussianBlur(size * 0.025))
        out = Image.alpha_composite(out, sh)
        layer = Image.new("RGBA", (W, H), (0, 0, 0, 0))
        layer.paste(sn, (sx, sy), sn)
        out = Image.alpha_composite(out, layer)
    out = out.crop(out.getbbox())
    return out.resize((out.width // k, out.height // k), Image.LANCZOS)


if __name__ == "__main__":
    out = sys.argv[1]
    text = sys.argv[2] if len(sys.argv) > 2 else "Csigaszedő"
    h = int(sys.argv[3]) if len(sys.argv) > 3 else 720
    im = logo(text, h)
    im.save(out)
    print(out, im.size)
