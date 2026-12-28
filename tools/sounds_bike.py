"""The bicycles' sounds, synthesised with numpy like tools/sounds.py: soft tyres on a country road with the chain purring
in its case (a loop; nothing in it is sharp, it must never be taken for crackling headphones), and the stand that is
kicked up or down.
python3 tools/sounds_bike.py assets/sounds, then tools/sounds_soft.py"""
import os
import sys
import wave

import numpy as np
from scipy.signal import butter, sosfiltfilt

SR = 44100
rng = np.random.default_rng(149)


def save(name, x):
    with wave.open(os.path.join(sys.argv[1], name + ".wav"), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes((np.clip(x, -1, 1) * 32767).astype("<i2").tobytes())
    print(name, round(len(x) / SR, 2), "s, peak", round(float(np.abs(x).max()), 2))


# ---- rolling: everything goes round a whole number of times, so it loops
LEN = 4.0
n = int(SR * LEN)
t = np.arange(n) / SR
f = np.fft.rfftfreq(n, 1 / SR)


def noise(mid, wide, seed):
    r = np.random.default_rng(seed)
    s = np.fft.rfft(r.normal(0, 1, n)) * np.exp(-((np.log2(np.maximum(f, 1) / mid)) / wide) ** 2)
    y = np.fft.irfft(s, n)
    return y / np.abs(y).max()


def slow(turns, depth, at):
    return 1 - depth + depth * (0.5 + 0.5 * np.sin(2 * np.pi * t * turns / LEN + at))


ground = noise(170, 0.9, 1) * slow(7, 0.35, 0.4) * slow(3, 0.25, 2.0) * 0.55          # the tyres, low and soft
hiss = noise(620, 0.8, 2) * slow(16, 0.45, 1.0) * slow(5, 0.3, 0.0) * 0.30            # and what they press down
air = noise(1500, 0.6, 3) * slow(4, 0.5, 3.0) * 0.07
# the chain: every link one small round knock, so quick after each other that it is a purr
links = 92                             # in the loop
chain = np.zeros(n)
L = int(SR * 0.05)
u = np.arange(L) / SR
for i in range(links):
    a = 0.7 + 0.3 * np.sin(2 * np.pi * i * 4 / links)
    k = np.sin(2 * np.pi * (410 + 26 * (i % 2)) * u) * np.sin(np.pi * np.arange(L) / L) ** 2
    np.add.at(chain, (int(i * n / links) + np.arange(L)) % n, k * a)
x = ground + hiss + air + chain * 0.085
save("bike_loop", x / np.abs(x).max() * 0.62)

# ---- the stand: a spring lets go, a steel leg against its stop, and the frame rings a little
L = int(SR * 0.42)
u = np.arange(L) / SR
y = np.zeros(L)
for at, loud in ((0.012, 0.35), (0.066, 1.0), (0.098, 0.25)):
    i = int(at * SR)
    v = np.arange(L - i) / SR
    rise = 1 - np.exp(-v * 2600)
    k = np.zeros(L - i)
    for fr, a, d in ((523, 1.0, 30), (1168, 0.55, 42), (1873, 0.30, 55), (2790, 0.14, 80), (212, 0.9, 38)):
        k += a * np.sin(2 * np.pi * fr * v + rng.uniform(0, 1)) * np.exp(-v * d)
    y[i:] += loud * k * rise
y += 0.05 * np.sin(2 * np.pi * (300 + 900 * u) * u) * np.exp(-((u - 0.035) / 0.018) ** 2)
y = sosfiltfilt(butter(2, 5200, fs=SR, output="sos"), y) * np.minimum(1, (u[-1] - u) / 0.06)
save("bike_stand", y / np.abs(y).max() * 0.55)
