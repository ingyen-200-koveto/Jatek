"""The woodcock's sounds, synthesised with numpy like tools/sounds.py: the whistling of its narrow outer feathers as it
flushes, the flutter when it lands, its buzzing "peent", and its bill on a shell. All of them soft at the edges.
python3 tools/sounds_bird.py assets/sounds, then tools/sounds_soft.py"""
import os
import sys
import wave

import numpy as np
from scipy.signal import butter, sosfiltfilt

SR = 44100
rng = np.random.default_rng(150)


def save(name, x, peak):
    x = x / np.abs(x).max() * peak
    n = int(SR * 0.004)
    x[:n] *= np.linspace(0, 1, n) ** 2
    m = int(SR * 0.02)
    x[-m:] *= np.linspace(1, 0, m) ** 2
    with wave.open(os.path.join(sys.argv[1], name + ".wav"), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes((np.clip(x, -1, 1) * 32767).astype("<i2").tobytes())
    print(name, round(len(x) / SR, 2), "s, peak", round(float(np.abs(x).max()), 2))


def band(x, lo, hi, order=2):
    return sosfiltfilt(butter(order, [lo, hi], "bandpass", fs=SR, output="sos"), x)


def flaps(length, first, hz0, hz1, k0, k1):
    """Air pushed down by wings: soft gusts, hz0 .. hz1 of them a second."""
    n = int(SR * length)
    out = np.zeros(n)
    t = first
    while t < length - 0.03:
        q = t / length
        d = 0.085
        m = int(SR * d)
        g = band(rng.normal(0, 1, m + 4000), 140, 760)[2000:2000 + m]
        e = np.sin(np.pi * np.linspace(0, 1, m) ** 0.7) ** 2
        i = int(t * SR)
        j = min(n, i + m)
        out[i:j] += (g * e)[: j - i] * (k0 + (k1 - k0) * q) * rng.uniform(0.85, 1.1)
        t += 1.0 / (hz0 + (hz1 - hz0) * q)
    return out


# ---- off it goes: every downstroke whistles, higher as it gets faster, and fades into the night
L = 1.7
n = int(SR * L)
wings = flaps(L, 0.02, 9.6, 7.6, 1.0, 0.35)
tone = np.zeros(n)
t, i = 0.05, 0
while t < L - 0.06:
    q = t / L
    d = 0.040 + 0.012 * q
    m = int(SR * d)
    u = np.linspace(0, 1, m)
    f0 = (3150 + 420 * np.sin(q * 9.0) + 260 * (i % 2)) * (1.0 - 0.16 * u)
    ph = 2 * np.pi * np.cumsum(f0) / SR
    e = np.sin(np.pi * u) ** 2
    k = min(1.0, 0.35 + q * 3.0) * (1 - q) ** 1.1
    a = int(t * SR)
    tone[a:a + m] += (np.sin(ph) + 0.22 * np.sin(2.01 * ph)) * e * k * rng.uniform(0.75, 1.0)
    t += 1.0 / (20.5 - 3.5 * q)
    i += 1
save("bird_up", wings / np.abs(wings).max() * 0.8 + tone * 0.30, 0.55)

# ---- down it comes
x = flaps(0.72, 0.0, 9.5, 11.0, 0.55, 1.0)
x *= np.interp(np.arange(len(x)) / len(x), [0, 0.7, 1.0], [0.6, 1.0, 0.15])
save("bird_down", x, 0.42)

# ---- "peent": a nasal buzz, a comb of close harmonics under one broad hump
L = 0.30
n = int(SR * L)
u = np.arange(n) / SR
f0 = 118 + 10 * np.sin(np.pi * u / L)
ph = 2 * np.pi * np.cumsum(f0) / SR
x = np.zeros(n)
mid = 2850 + 520 * np.sin(np.pi * np.minimum(u / L * 1.25, 1.0))
for h in range(12, 46):
    f = f0 * h
    x += np.sin(h * ph + rng.uniform(0, 6.28)) * np.exp(-((f - mid) / 620.0) ** 2)
x += 0.25 * sum(np.sin(h * ph) * np.exp(-((f0 * h - 1500) / 330.0) ** 2) for h in range(7, 20))
x *= np.interp(u / L, [0, 0.10, 0.62, 1.0], [0, 1, 0.85, 0]) ** 1.5
save("peent", x, 0.34)

# ---- the bill on a shell: a small hollow knock
L = 0.16
n = int(SR * L)
u = np.arange(n) / SR
x = np.sin(2 * np.pi * 940 * u) * np.exp(-u / 0.016) + 0.55 * np.sin(2 * np.pi * 1720 * u + 0.6) * np.exp(-u / 0.009) + 0.7 * np.sin(2 * np.pi * 330 * u) * np.exp(-u / 0.022)
x += 0.18 * band(rng.normal(0, 1, n), 700, 2600) * np.exp(-u / 0.006)
save("peck", x, 0.5)
