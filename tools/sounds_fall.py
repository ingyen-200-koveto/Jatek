"""Going flat in the mud, heard: the boots skidding, the seat, the back, and the mud letting go again. Synthesised like the
others (nothing recorded, nothing licensed).
python3 tools/sounds_fall.py assets/sounds"""
import os
import sys
import wave

import numpy as np
from scipy.signal import butter, sosfilt

SR = 44100
out = sys.argv[1]
rng = np.random.default_rng(23)


def save(name, x, peak):
    x = np.asarray(x, np.float64)
    x = np.tanh(x / np.abs(x).max() * 1.5) / np.tanh(1.5) * peak
    f = int(SR * 0.002)
    x[:f] *= np.linspace(0, 1, f)
    x[-f * 8:] *= np.linspace(1, 0, f * 8)
    with wave.open(os.path.join(out, name), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes((x * 32767).astype("<i2").tobytes())


def noise(n):
    return rng.normal(0, 1, n)


def band(x, lo, hi, order=2):
    return sosfilt(butter(order, [lo, hi], "band", fs=SR, output="sos"), x)


def low(x, f, order=2):
    return sosfilt(butter(order, f, "low", fs=SR, output="sos"), x)


def put(x, at, y, k=1.0):
    i = int(at * SR)
    m = min(len(y), len(x) - i)
    if m > 0:
        x[i:i + m] += y[:m] * k


def thump(f0, f1, fall, dec, n):
    """A body on soft ground: a low tone that drops as the ground gives."""
    t = np.arange(n) / SR
    f = f1 + (f0 - f1) * np.exp(-t / fall)
    return np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-t / dec) * np.minimum(1, t / 0.0015)


def slap(n, lo, hi, dec):
    t = np.arange(n) / SR
    return band(noise(n), lo, hi) * np.exp(-t / dec)


def bubble(f, dec, up=1.6):
    """A blob of mud closing over air: a short tone that rises."""
    n = int(SR * dec * 6)
    t = np.arange(n) / SR
    return np.sin(2 * np.pi * np.cumsum(f * (1 + (up - 1) * np.minimum(1, t / (dec * 3)))) / SR) * np.exp(-t / dec) * np.minimum(1, t / 0.002)


def drops(x, start, spread, count, k):
    """What was thrown up comes down again: patter, thinning out."""
    for _ in range(count):
        at = start + rng.exponential(spread)
        n = int(SR * rng.uniform(0.010, 0.035))
        t = np.arange(n) / SR
        put(x, at, band(noise(n), rng.uniform(500, 1500), rng.uniform(2500, 6500)) * np.exp(-t / rng.uniform(0.002, 0.007)), k * rng.uniform(0.25, 1.0))
        if rng.random() < 0.35:
            put(x, at, bubble(rng.uniform(700, 1900), rng.uniform(0.004, 0.012)), k * rng.uniform(0.1, 0.5))


# --- the boot goes: rubber skidding over wet clay, in little jerks, and the arms through the air after it
n = int(SR * 0.62)
t = np.arange(n) / SR
jerk = 0.55 + 0.45 * np.sin(2 * np.pi * np.cumsum(38 + 60 * np.exp(-t / 0.12)) / SR) ** 2
skid = np.zeros(n)
for lo, hi, a, b in ((260, 620, 0.0, 0.16), (520, 1400, 0.04, 0.24), (1100, 3200, 0.09, 0.30)):
    e = np.clip((t - a) / 0.03, 0, 1) * np.exp(-np.clip(t - a - 0.03, 0, None) / (b * 0.45))
    skid += band(noise(n), lo, hi) * e
squeal = np.sin(2 * np.pi * np.cumsum(620 + 900 * np.clip(t / 0.2, 0, 1) ** 1.4 + 26 * np.sin(2 * np.pi * 31 * t)) / SR) * np.clip(t / 0.05, 0, 1) * np.exp(-np.clip(t - 0.10, 0, None) / 0.045)
air = band(noise(n), 250, 1100, 1) * np.exp(-((t - 0.30) / 0.085) ** 2)
save("fall_slip.wav", skid * jerk * 1.5 + squeal * 0.10 + air * 0.55, 0.62)

# --- the seat: a dull thump, a wet slap round it, mud thrown up
n = int(SR * 0.95)
x = thump(118, 52, 0.030, 0.085, n) * 1.35 + slap(n, 170, 900, 0.030) * 1.1 + slap(n, 1200, 4200, 0.011) * 0.55
put(x, 0.018, slap(int(SR * 0.3), 300, 1500, 0.05), 0.42)
for f in (230, 310, 420):
    put(x, rng.uniform(0.03, 0.10), bubble(f, 0.022), 0.30)
drops(x, 0.10, 0.13, 34, 0.30)
save("fall_seat.wav", x, 0.82)

# --- the back: broader and flatter, a big wet smack, the air knocked out from under a coat, more mud coming down
n = int(SR * 1.35)
x = thump(92, 44, 0.040, 0.12, n) * 1.25 + slap(n, 140, 700, 0.045) * 1.25 + slap(n, 900, 3600, 0.016) * 0.85
put(x, 0.012, slap(int(SR * 0.4), 260, 1300, 0.075), 0.55)
for f in (160, 205, 270, 350, 260):
    put(x, rng.uniform(0.03, 0.20), bubble(f, 0.030), 0.34)
drops(x, 0.12, 0.20, 58, 0.30)
save("fall_back.wav", x, 0.88)

# --- up again: the mud does not want to let go, then it does, with a smack
n = int(SR * 0.62)
t = np.arange(n) / SR
f = 105 + 190 * np.clip(t / 0.30, 0, 1) ** 2.2
suck = (np.sin(2 * np.pi * np.cumsum(f) / SR) + 0.45 * np.sin(2 * np.pi * np.cumsum(f * 2.02) / SR)) * np.clip(t / 0.26, 0, 1) ** 1.5 * np.exp(-np.clip(t - 0.27, 0, None) / 0.018)
wet = band(noise(n), 350, 1700) * np.clip(t / 0.24, 0, 1) ** 2 * np.exp(-np.clip(t - 0.26, 0, None) / 0.02) * (0.6 + 0.4 * np.sin(2 * np.pi * 27 * t))
x = suck * 0.55 + wet * 0.75
put(x, 0.285, bubble(330, 0.020, 2.2), 0.95)
put(x, 0.288, slap(int(SR * 0.12), 700, 3600, 0.010), 0.7)
drops(x, 0.33, 0.07, 10, 0.22)
save("fall_up.wav", x, 0.62)
print("ok")
