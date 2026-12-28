"""The sounds of what the town mends last, synthesised like the others (numpy only, no samples).
python3 tools/sounds_works.py assets/sounds"""
import os
import sys
import wave

import numpy as np
from scipy.signal import butter, sosfilt

SR = 44100
out = sys.argv[1]
rng = np.random.default_rng(888)


def band(x, lo, hi, order=2):
    return sosfilt(butter(order, [lo, hi], "bandpass", fs=SR, output="sos"), x)


def save(name, x, peak, loop=False):
    x = np.asarray(x, float)
    x = x / (np.max(np.abs(x)) or 1) * peak
    if not loop:
        f = int(SR * 0.004)
        x[:f] *= np.linspace(0, 1, f)
        x[-f * 4:] *= np.linspace(1, 0, f * 4)
    with wave.open(os.path.join(out, name), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes((x * 32767).astype("<i2").tobytes())


def round_(x, over):
    """Its end runs into its beginning."""
    f = int(over * SR)
    k = np.linspace(0, 1, f)
    y = x[:-f].copy()
    y[:f] = x[:f] * k + x[-f:] * (1 - k)
    return y


# --- a sprinkler on its spike: the arm knocks 3.2 times a second, the jet is cut each time and hisses on, and the drops
# come down in the grass
RATE, KNOCKS, OVER = 3.2, 16, 0.20
n = int(SR * (KNOCKS / RATE + OVER))
t = np.arange(n) / SR
hiss = band(rng.normal(0, 1, n), 2600, 9500) * 0.5 + band(rng.normal(0, 1, n), 900, 2600) * 0.22
beat = (t * RATE) % 1.0
x = hiss * (0.16 + 0.95 * np.clip(beat / 0.10, 0, 1) * np.exp(-np.maximum(beat - 0.10, 0) * 3.4))
for k in range(KNOCKS + 1):
    i = int(k / RATE * SR)
    m = min(int(0.05 * SR), n - i)
    if m <= 0:
        break
    q = np.arange(m) / SR
    tick = sum(g * np.sin(2 * np.pi * f * q + rng.uniform(0, 6)) * np.exp(-q / d) for f, g, d in ((2350, 0.8, 0.006), (3610, 0.6, 0.004), (5200, 0.35, 0.003), (780, 0.5, 0.008)))
    x[i:i + m] += tick * rng.uniform(0.75, 1.0) + rng.normal(0, 1, m) * np.exp(-q / 0.0022) * 0.5
for _ in range(420):                             # drops on leaves
    i, m = int(rng.uniform(0, n - 900)), int(rng.integers(160, 700))
    q = np.arange(m) / SR
    x[i:i + m] += np.sin(2 * np.pi * rng.uniform(1100, 3600) * q) * np.exp(-q / (m / SR / 4)) * rng.uniform(0.01, 0.07)
save("locsolo_loop.wav", round_(x, OVER), 0.55, True)

# --- W-SLOW's own four notes: somebody finds the station, plays them on a vibraphone, and the tape runs down on the last
n = int(SR * 3.1)
t = np.arange(n) / SR
x = np.zeros(n)


def vibes(f, at, length, g, slow=0.0):
    i = int(at * SR)
    m = min(int(length * SR), n - i)
    q = np.arange(m) / SR
    bend = 1.0 - slow * np.clip((q - 0.35) / (length - 0.35), 0, 1) ** 1.6
    ph = 2 * np.pi * np.cumsum(f * bend) / SR
    v = np.sin(ph) + 0.42 * np.sin(3.98 * ph) * np.exp(-q / 0.10) + 0.10 * np.sin(9.9 * ph) * np.exp(-q / 0.03)
    x[i:i + m] += g * v * np.exp(-q / (length * 0.42)) * (1.0 + 0.22 * np.sin(2 * np.pi * 5.2 * q)) * np.minimum(1, q / 0.003)


for f, at, length, g, slow in ((392.0, 0.62, 0.9, 0.8, 0.0), (329.6, 0.90, 0.9, 0.8, 0.0), (440.0, 1.18, 0.9, 0.8, 0.0), (293.7, 1.46, 1.55, 1.0, 0.62)):
    vibes(f, at, length, g, slow)
tune = band(rng.normal(0, 1, n), 500, 3800) * np.interp(t, [0, 0.05, 0.5, 0.75, 3.1], [0, 0.55, 0.32, 0.02, 0.014])
f = np.interp(t, [0, 0.25, 0.6], [2900, 1500, 420])
tune += np.sin(2 * np.pi * np.cumsum(f) / SR) * np.interp(t, [0, 0.06, 0.45, 0.62], [0, 0.16, 0.12, 0.0])
x = band(x * 0.55 + tune, 260, 4600)             # through a small loudspeaker
save("radio_szignal.wav", np.tanh(1.5 * x), 0.5)
print("done")
