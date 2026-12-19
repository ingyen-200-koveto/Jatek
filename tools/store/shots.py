"""Picks the 1920x1080 store screenshots out of the trailer renders and the UI captures.
python3 tools/store/shots.py <trailer renders dir> <ui captures dir> <out dir>
       python3 tools/store/shots.py --sheet <trailer renders dir> <shot> <out png>   (contact sheet to choose from)
Shots with the HUD on screen have an English take (<shot>_en); the UI captures are <name>_<lang>.png."""
import os, sys
from PIL import Image, ImageDraw
sys.path.insert(0, os.path.dirname(__file__))
from trailer import start_frame, FPS

# trailer shot, seconds after the shot's first frame
PICKS = [
    ("lamps", 3.0),
    ("fp", 5.0),
    ("hog", 3.4),
    ("team", 2.6),
    ("cart", 2.8),
    ("hog", 7.8),
    ("gear", 2.2),
    ("dusk", 4.0),
]
UI = ["custom", "shop"]


def frame(src, shot, secs):
    first = start_frame(os.path.join(src, shot + ".log"))
    p = os.path.join(src, shot, "f%08d.png" % (first + round(secs * FPS)))
    return Image.open(p).convert("RGB")


def sheet(src, shot, out):
    d = os.path.join(src, shot)
    first = start_frame(os.path.join(src, shot + ".log"))
    n = len([f for f in os.listdir(d) if f.endswith(".png")])
    secs = [i * 0.6 for i in range(int((n - first) / FPS / 0.6))][:24]
    cols = 4
    tw, th = 480, 270
    im = Image.new("RGB", (cols * tw, ((len(secs) + cols - 1) // cols) * th), (20, 20, 20))
    for i, s in enumerate(secs):
        f = frame(src, shot, s).resize((tw, th))
        ImageDraw.Draw(f).text((8, 6), "%.1f" % s, fill=(255, 255, 0))
        im.paste(f, ((i % cols) * tw, (i // cols) * th))
    im.save(out)


def main():
    src, ui, out = sys.argv[1], sys.argv[2], sys.argv[3]
    for lang in ("hu", "en"):
        d = os.path.join(out, lang)
        os.makedirs(d, exist_ok=True)
        n = 0
        for shot, secs in PICKS:
            s = shot + "_en" if lang == "en" and os.path.isdir(os.path.join(src, shot + "_en")) else shot
            n += 1
            frame(src, s, secs).save(os.path.join(d, "screenshot_%02d.png" % n))
        for name in UI:
            p = os.path.join(ui, "%s_%s.png" % (name, lang))
            if os.path.exists(p):
                n += 1
                Image.open(p).convert("RGB").save(os.path.join(d, "screenshot_%02d.png" % n))
    print("ok")


if __name__ == "__main__":
    if sys.argv[1] == "--sheet":
        sheet(sys.argv[2], sys.argv[3], sys.argv[4])
    else:
        main()
