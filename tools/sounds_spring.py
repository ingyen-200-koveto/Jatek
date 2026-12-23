"""The spring in the old cellar: a thin fall of water into a full trough, four seconds that loop without a seam.
python3 tools/sounds_spring.py assets/sounds"""
import os
import sys
import wave

import numpy as np

SR, D = 32000, 5.0
n = int(SR * D)
rng = np.random.default_rng(19)
f = np.fft.rfftfreq(n, 1 / SR)


def noise(lo, hi, slope=0.0):
    """Noise between two frequencies; made of whole waves, so its end meets its beginning."""
    band = 1 / (1 + (lo / np.maximum(f, 1)) ** 4) / (1 + (f / hi) ** 4) * np.maximum(f, 40) ** slope
    return np.fft.irfft(band * np.exp(2j * np.pi * rng.random(len(f))), n)


def one(x):
    return x / np.sqrt(np.mean(x ** 2))


# the fall itself, never quite even
hush = one(noise(1400, 7000, -0.35)) * (1 + 0.22 * one(noise(0.3, 3.0)))
body = one(noise(260, 900, -0.5)) * (1 + 0.35 * one(noise(0.5, 6.0)))
x = 0.16 * hush + 0.12 * body
# the bubbles it drags under: each rings and rises a little as it comes up
for _ in range(460):
    p = rng.integers(n)
    f0 = rng.uniform(320, 1500) * (1 if rng.random() < 0.8 else 1.7)
    k = 260 / f0 + rng.uniform(0.01, 0.03)
    t = np.arange(int(SR * k * 4)) / SR
    b = np.sin(2 * np.pi * (f0 * t + f0 * rng.uniform(0.4, 2.2) * t * t)) * np.exp(-t / k * 1.8) * np.minimum(1, t / 0.0015)
    np.add.at(x, (p + np.arange(len(t))) % n, b * rng.uniform(0.05, 1.0) ** 2 * 0.75)
x = x / np.max(np.abs(x)) * 0.7
with wave.open(os.path.join(sys.argv[1], "csorgo_loop.wav"), "wb") as w:
    w.setnchannels(1)
    w.setsampwidth(2)
    w.setframerate(SR)
    w.writeframes((x * 32767).astype("<i2").tobytes())
