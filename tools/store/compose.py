"""Builds every Steam store and library image from the in-game renders and the logo.
python3 tools/store/compose.py <renders dir> <out dir>
The renders dir holds wide.png (16:9), tall.png (portrait) and hero.png (3840x1240, no text).
Sizes follow Steamworks: partner.steamgames.com/doc/store/assets/standard and .../libraryassets"""
import os, sys
from PIL import Image, ImageEnhance, ImageFilter
sys.path.insert(0, os.path.dirname(__file__))
from logo import logo

src, out = sys.argv[1], sys.argv[2]
os.makedirs(out, exist_ok=True)
wide = Image.open(os.path.join(src, "wide.png")).convert("RGB")
tall = Image.open(os.path.join(src, "tall.png")).convert("RGB")
hero_p = os.path.join(src, "hero.png")
hero = Image.open(hero_p).convert("RGB") if os.path.exists(hero_p) else None
TITLES = {"hu": "Csigaszedő", "en": "Snail Pickers"}


def cover(img, w, h, fx=0.5, fy=0.5):
    """Scales to cover w x h and crops around the focus point (fx, fy as fractions)."""
    k = max(w / img.width, h / img.height)
    im = img.resize((max(w, round(img.width * k)), max(h, round(img.height * k))), Image.LANCZOS)
    x = int(min(max(im.width * fx - w / 2, 0), im.width - w))
    y = int(min(max(im.height * fy - h / 2, 0), im.height - h))
    return im.crop((x, y, x + w, y + h))


def lift(im, k=1.12):
    """A touch brighter and warmer for small capsules, which are seen tiny and on dark pages."""
    im = ImageEnhance.Brightness(im).enhance(k)
    return ImageEnhance.Color(im).enhance(1.08)


def put_logo(base, lg, width_frac, cx=0.5, cy=0.5):
    w = int(base.width * width_frac)
    h = int(lg.height * w / lg.width)
    l2 = lg.resize((w, h), Image.LANCZOS)
    x = int(base.width * cx - w / 2)
    y = int(base.height * cy - h / 2)
    out_im = base.convert("RGBA")
    # darken a soft pool behind the logo so it reads on any part of the picture
    shade = Image.new("RGBA", out_im.size, (0, 0, 0, 0))
    pool = Image.new("L", out_im.size, 0)
    from PIL import ImageDraw
    ImageDraw.Draw(pool).ellipse([x - w * 0.08, y - h * 0.15, x + w * 1.08, y + h * 1.15], fill=120)
    pool = pool.filter(ImageFilter.GaussianBlur(max(4, w // 10)))
    shade.putalpha(pool)
    out_im = Image.alpha_composite(out_im, shade)
    out_im.alpha_composite(l2, (x, y))
    return out_im.convert("RGB")


for lang, title in TITLES.items():
    lg = logo(title, 900)
    d = os.path.join(out, lang)
    os.makedirs(d, exist_ok=True)
    # store
    put_logo(lift(cover(wide, 920, 430, 0.5, 0.55)), lg, 0.62, 0.5, 0.2).save(os.path.join(d, "header_capsule_920x430.png"))
    put_logo(lift(cover(wide, 462, 174, 0.5, 0.5), 1.18), lg, 0.86, 0.5, 0.5).save(os.path.join(d, "small_capsule_462x174.png"))
    put_logo(lift(cover(wide, 1232, 706, 0.5, 0.55)), lg, 0.56, 0.5, 0.17).save(os.path.join(d, "main_capsule_1232x706.png"))
    put_logo(lift(cover(tall, 748, 896, 0.5, 0.5)), lg, 0.84, 0.5, 0.13).save(os.path.join(d, "vertical_capsule_748x896.png"))
    # library
    put_logo(lift(cover(tall, 600, 900, 0.5, 0.5)), lg, 0.86, 0.5, 0.12).save(os.path.join(d, "library_capsule_600x900.png"))
    put_logo(lift(cover(wide, 920, 430, 0.5, 0.55)), lg, 0.62, 0.5, 0.2).save(os.path.join(d, "library_header_920x430.png"))
    lw = lg.resize((1280, int(lg.height * 1280 / lg.width)), Image.LANCZOS)
    lw.save(os.path.join(d, "library_logo_1280w.png"))

# no text on these two
bg = cover(wide, 1438, 810, 0.5, 0.5).filter(ImageFilter.GaussianBlur(3))
bg = ImageEnhance.Brightness(bg).enhance(0.55)
bg.save(os.path.join(out, "page_background_1438x810.png"))
if hero:
    cover(hero, 3840, 1240).save(os.path.join(out, "library_hero_3840x1240.png"))
print("ok")
