"""The trailer's last shot: takes the frames of art.gd (--film=DIR), finishes them like the store's main picture,
lets it rain through them, and writes them as one film.   python3 tools/store/vege.py FRAMES_DIR OUT.mkv"""
import glob
import os
import subprocess
import sys
from multiprocessing import Pool

import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage as nd

SRC, OUT = sys.argv[1], sys.argv[2]
sys.argv = [sys.argv[0], SRC, os.path.dirname(OUT) or "."] + ["none"]
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import compose as C  # noqa: E402

W, H, FPS = 1920, 1080, 30
R = np.random.default_rng(11)
N = 460
Z = R.random(N) ** 2.0                                   # 0 far away, 1 right before the lens
X, Y = R.uniform(-0.1, 1.1, N), R.uniform(0, 1, N)
L = 0.060 * (0.35 + 1.4 * Z) * R.uniform(0.7, 1.3, N)
A = 0.26 * (0.35 + 0.65 * Z) * R.uniform(0.5, 1.0, N)
V = 1.9 + 3.4 * Z                                        # picture heights a second
TILT = 0.09


def drops(t, light):
    im = Image.new("F", (W, H), 0.0)
    d = ImageDraw.Draw(im)
    for i in range(N):
        y = (Y[i] * 1.3 + V[i] * t) % 1.3 - 0.15
        x = X[i] - TILT * (y - 0.5) * H / W
        px, py, l = x * W, y * H, L[i] * H
        for q in range(6):
            a, b = q / 6, (q + 1) / 6
            d.line([px - TILT * l * a, py + l * a, px - TILT * l * b, py + l * b], fill=float(A[i] * (0.25 + 0.75 * b)), width=max(1, int(round(0.5 + 1.6 * Z[i]))))
    return nd.gaussian_filter(np.asarray(im), 0.7)[..., None] * light


def shine(a, amount=0.16, r=0.012, at=0.72, q=6):
    """compose.glow, worked out on a smaller copy: it is only a blur."""
    l = np.clip((C.luma(a) - at) / (1 - at), 0, 1)
    b = a * l
    s = np.dstack([np.asarray(Image.fromarray(b[..., c]).resize((W // q, H // q), Image.BOX)) for c in range(3)])
    w = W // q
    s = nd.gaussian_filter(s, (r * w, r * w, 0)) * 0.6 + nd.gaussian_filter(s, (r * 4 * w, r * 4 * w, 0)) * 0.8
    s = np.dstack([np.asarray(Image.fromarray(s[..., c]).resize((W, H), Image.BICUBIC)) for c in range(3)])
    return 1 - (1 - a) * (1 - np.clip(s * amount * 4, 0, 1))


def one(q):
    i, p = q
    a = np.asarray(Image.open(p).convert("RGB")).astype(np.float32) / 255
    m = max(1, round(a.shape[1] * 0.006))
    a = C.small(a[m:-m, m:-m], W, H)
    a = shine(a)
    k = 12
    l = np.asarray(Image.fromarray(C.luma(a)[..., 0].astype(np.float32)).resize((W // k, H // k), Image.BOX))
    l = np.clip(nd.gaussian_filter(l, 0.02 * W / k) * 2.2 + 0.25, 0, 1)
    l = np.asarray(Image.fromarray(l).resize((W, H), Image.BICUBIC))[..., None]
    a = a + (np.array([0.80, 0.88, 1.0]) - a) * np.clip(drops(i / FPS, l), 0, 1)
    a = C.crisp(C.grade(a, 1.18, 1.11, 1.0, 0.03, 0.20), 0.6, 0.35)
    return (np.clip(a, 0, 1) * 255 + 0.5).astype(np.uint8).tobytes()


def sound(out, rate=48000, long=5.2):
    """What is heard under it, from the game's own sounds: rain, hurrah, clapping, and the deer getting away."""
    here = os.path.join(os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))), "assets", "sounds")
    n = int(long * rate)
    mix = np.zeros((n, 2), np.float32)

    def add(name, at, level=1.0, pitch=1.0, pan=0.0, till=None, soft=0.0):
        for e in ("wav", "ogg"):
            p = os.path.join(here, "%s.%s" % (name, e))
            if os.path.exists(p):
                break
        r = subprocess.run(["ffmpeg", "-v", "error", "-i", p, "-f", "f32le", "-ac", "2", "-ar", str(int(rate / pitch)), "-"], capture_output=True)
        a = np.frombuffer(r.stdout, np.float32).reshape(-1, 2).copy()
        i = int(at * rate)
        if till is not None:
            a = a[:int((till - at) * rate)]
        if soft:
            k = min(int(soft * rate), len(a) // 2)
            a[:k] *= np.linspace(0, 1, k)[:, None]
            a[-k:] *= np.linspace(1, 0, k)[:, None]
        a = a[:n - i] * level * np.array([1 - max(0, pan), 1 + min(0, pan)], np.float32)
        mix[i:i + len(a)] += a

    add("rain_loop", 0.0, 0.35, soft=0.3)
    for who, pitch, pan, late in (("n", 0.86, -0.5, 0.00), ("f", 1.05, -0.2, 0.03), ("n", 0.74, 0.2, 0.05), ("f", 1.20, 0.5, 0.02)):
        add("hang_%s_u1" % who, 2.40 + late, 0.5, pitch, pan)
        add("hang_%s_aa1" % who, 2.55 + late, 0.8, pitch * 1.12, pan)
        add("hang_%s_aa2" % who, 2.70 + late, 0.7, pitch * 1.08, pan)
    add("taps_loop", 2.75, 0.45, till=4.6, soft=0.25)
    add("deer_bark", 3.45, 0.8, pan=0.5)
    for i in range(6):
        add("step_grass%d" % (1 + i % 4), 3.60 + 0.13 * i, 0.55 - 0.06 * i, 1.0, 0.6)
    subprocess.run(["ffmpeg", "-y", "-v", "error", "-f", "f32le", "-ar", str(rate), "-ac", "2", "-i", "-", "-c:a", "pcm_s16le", out], input=np.clip(mix, -1, 1).astype(np.float32).tobytes(), check=True)


if __name__ == "__main__":
    f = sorted(glob.glob(os.path.join(SRC, "*.png")))
    enc = subprocess.Popen(["ffmpeg", "-y", "-v", "error", "-f", "rawvideo", "-pix_fmt", "rgb24", "-s", "%dx%d" % (W, H), "-r", str(FPS), "-i", "-",
                            "-c:v", "libx264rgb", "-preset", "veryfast", "-qp", "6", OUT], stdin=subprocess.PIPE)
    with Pool(int(os.environ.get("N", "3"))) as pool:
        for b in pool.imap(one, enumerate(f), chunksize=2):
            enc.stdin.write(b)
    enc.stdin.close()
    enc.wait()
    d = os.path.join(os.path.dirname(os.path.dirname(OUT)), "vege")
    os.makedirs(d, exist_ok=True)
    sound(os.path.join(d, "hang.wav"))
    print(len(f), "frames ->", OUT)
