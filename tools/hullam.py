"""The waves of all open water: assets/textures/hullam.png, 64 pictures of 256 x 256 in 8 rows of 8, which make four
seconds of a wind-blown pond that begin again without a seam, in time as well as at the edges.

A field of ripples is put together from thousands of small waves, each running as fast as a wave of its length runs
on real water (gravity and surface tension): short ones race along the backs of the long ones. Red and green are the
slopes along x and y (0.5 = level, SLOPE at the ends), blue is the light such a surface gathers on the bottom
below it (0.25 = as much as falls on it).

    python3 tools/hullam.py            (about 15 s)
"""
import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter

N, FRAMES, L, T = 256, 64, 4.0, 4.0            # picture, pictures, metres across, seconds until it begins again
SLOPE = 0.55
G, SIGMA = 9.81, 7.3e-5
rng = np.random.default_rng(1987)

k1 = np.fft.fftfreq(N, L / N) * 2 * np.pi
KX, KY = np.meshgrid(k1, k1)
K = np.hypot(KX, KY)
K[0, 0] = 1.0
om = np.sqrt(G * K + SIGMA * K ** 3)
turns = np.maximum(1, np.round(om * T / (2 * np.pi)))      # whole turns until it begins again
lam = 2 * np.pi / K
# how steep the waves of each length are: most of it between 12 cm and 1 m
steep = np.exp(-0.5 * (np.log(lam / 0.34) / 0.72) ** 2)
steep[(lam < 0.085) | (lam > 2.1)] = 0.0
steep[turns > FRAMES * 0.30] = 0.0
# the wind blows along +x: most waves run with it, some across, hardly any against it
c = KX / K
way = np.where(c > 0, 0.30 + 0.70 * c ** 2, 0.16)
amp = steep * way / K / K                                    # height from slope, and thinner the more of them there are
amp[0, 0] = 0.0
h0 = amp * (rng.normal(size=K.shape) + 1j * rng.normal(size=K.shape))

pics = []
q = (np.arange(N) + 0.5) * L / N
PX, PY = np.meshgrid(q, q)
sx, sy, hs = [], [], []
for f in range(FRAMES):
    h = h0 * np.exp(-2j * np.pi * turns * f / FRAMES)
    # (the real part: waves that really run, not standing ones)
    hs.append(np.real(np.fft.ifft2(h)))
    sx.append(np.real(np.fft.ifft2(1j * KX * h)))
    sy.append(np.real(np.fft.ifft2(1j * KY * h)))
sx, sy, hs = np.array(sx), np.array(sy), np.array(hs)
k = 0.150 / np.sqrt((sx ** 2 + sy ** 2).mean())             # the mean slope of it all
sx, sy, hs = sx * k, sy * k, hs * k
print("slopes: rms %.3f, largest %.3f; heights: %.1f mm rms, %.1f mm largest" % (np.sqrt((sx ** 2 + sy ** 2).mean()), max(abs(sx).max(), abs(sy).max()), hs.std() * 1000, abs(hs).max() * 1000))


def light(a, b):
    """What light that falls straight down on it gathers on the bottom 0.55 m below: nine rays a point."""
    out = np.zeros((N, N))
    s = L / N
    for u in (-1 / 3, 0, 1 / 3):
        for v in (-1 / 3, 0, 1 / 3):
            x = (PX - a * 0.25 * 0.55 * 2.2) / s + u
            y = (PY - b * 0.25 * 0.55 * 2.2) / s + v
            i, j = np.floor(x - 0.5).astype(int), np.floor(y - 0.5).astype(int)
            fx, fy = x - 0.5 - i, y - 0.5 - j
            for di, dj, w in ((0, 0, (1 - fx) * (1 - fy)), (1, 0, fx * (1 - fy)), (0, 1, (1 - fx) * fy), (1, 1, fx * fy)):
                np.add.at(out, ((j + dj) % N, (i + di) % N), w)
    return gaussian_filter(out / 9.0, 0.85, mode="wrap")


sheet = np.zeros((N * 8, N * 8, 3), np.uint8)
for f in range(FRAMES):
    r, c_ = divmod(f, 8)
    pic = np.stack([sx[f] / SLOPE * 0.5 + 0.5, sy[f] / SLOPE * 0.5 + 0.5, light(sx[f], sy[f]) * 0.25], -1)
    sheet[r * N:r * N + N, c_ * N:c_ * N + N] = np.clip(np.round(pic * 255), 0, 255).astype(np.uint8)
Image.fromarray(sheet).save("assets/textures/hullam.png", optimize=True)
print("light on the bottom: %.2f to %.2f" % (sheet[..., 2].min() / 63.75, sheet[..., 2].max() / 63.75))
