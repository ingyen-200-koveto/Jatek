"""The hand wagon's sound, synthesised with numpy like tools/sounds.py: iron tyres rumbling over
soft ground, loose boards knocking and a dry wooden hub that creaks once a turn.
python3 tools/sounds_cart.py assets/sounds"""
import os
import sys
import wave

import numpy as np
from scipy.signal import butter, lfilter, sosfilt

SR = 44100
rng = np.random.default_rng(77)
LEN = 4.0
n = int(SR * LEN)
t = np.arange(n) / SR


def band(x, lo, hi, order=2):
    return sosfilt(butter(order, [lo, hi], "band", fs=SR, output="sos"), x)


def wrap_add(x, at, y):
    """Adds y at sample `at`, running on into the start of the loop."""
    i = (at + np.arange(len(y))) % n
    np.add.at(x, i, y)


# the rumble: low noise that swells and fades with the bumps (made of whole turns, so it loops)
spec = np.fft.rfft(rng.normal(0, 1, n))
f = np.fft.rfftfreq(n, 1 / SR)
spec *= np.exp(-((np.log2(np.maximum(f, 1) / 95.0)) / 1.1) ** 2) + 0.05 * np.exp(-((np.log2(np.maximum(f, 1) / 520.0)) / 0.9) ** 2)
rumble = np.fft.irfft(spec, n)
rumble /= np.abs(rumble).max()
swell = 0.62 + 0.2 * np.sin(2 * np.pi * t * 2 / LEN * 3 + 1.0) + 0.18 * np.sin(2 * np.pi * t * 11 / LEN + 0.3)
x = rumble * swell * 0.75
# grit under the tyres
grit = np.zeros(n)
for _ in range(260):
    L = int(rng.integers(60, 420))
    g = rng.normal(0, 1, L) * np.hanning(L) * rng.uniform(0.05, 0.4) ** 1.5
    wrap_add(grit, int(rng.integers(0, n)), g)
spec = np.fft.rfft(grit) * ((f > 700) & (f < 5200))
x += np.fft.irfft(spec, n) * 0.55
# boards and bolts knocking: short wooden modes
for _ in range(13):
    L = int(SR * 0.09)
    u = np.arange(L) / SR
    k = np.zeros(L)
    base = rng.uniform(190, 340)
    for m, a in ((1.0, 1.0), (2.31, 0.5), (3.9, 0.3), (6.1, 0.14)):
        k += a * np.sin(2 * np.pi * base * m * u + rng.uniform(0, 6)) * np.exp(-u * (55 + 30 * m))
    wrap_add(x, int(rng.integers(0, n)), k * rng.uniform(0.10, 0.34))
# the hub: a stick-slip creak, three turns in the loop, a little different every time
for turn in range(3):
    start = int((turn + 0.32 + rng.uniform(-0.03, 0.03)) * n / 3)
    d = rng.uniform(0.30, 0.42)
    L = int(SR * d)
    u = np.arange(L) / L
    rate = 88 + 70 * np.sin(np.pi * u) ** 1.4 + rng.uniform(-8, 8)      # slips a second
    ph = np.cumsum(rate) / SR
    slips = np.diff(np.floor(ph), prepend=0) > 0
    imp = slips * (0.7 + 0.5 * rng.random(L))
    y = np.zeros(L)
    for fr, q, a in ((610, 18, 1.0), (1130, 22, 0.8), (1890, 24, 0.45), (2750, 20, 0.2)):
        r = np.exp(-np.pi * fr / q / SR)
        y += a * lfilter([1 - r], [1, -2 * r * np.cos(2 * np.pi * fr / SR), r * r], imp)
    y *= np.sin(np.pi * u) ** 0.7
    wrap_add(x, start, y / np.abs(y).max() * rng.uniform(0.26, 0.36))
x = x / np.abs(x).max() * 0.8
with wave.open(os.path.join(sys.argv[1], "cart_loop.wav"), "wb") as w:
    w.setnchannels(1)
    w.setsampwidth(2)
    w.setframerate(SR)
    w.writeframes((x * 32767).astype("<i2").tobytes())
print("cart_loop.wav", round(len(x) / SR, 2), "s, step at the loop", round(abs(float(x[0] - x[-1])), 4))
