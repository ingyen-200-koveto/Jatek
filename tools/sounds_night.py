"""Sounds of what the garden, the shop and the snails at home are good for at night, synthesised like
the others (numpy only, no samples).
python3 tools/sounds_night.py assets/sounds"""
import os
import subprocess
import sys
import wave

import numpy as np

SR = 44100
out = sys.argv[1]
rng = np.random.default_rng(1988)


def save(name, x, peak=0.8):
    x = np.asarray(x, dtype=np.float64)
    x = x / (np.max(np.abs(x)) or 1) * peak
    f = int(SR * 0.002)
    x[:f] *= np.linspace(0, 1, f)
    x[-f * 6:] *= np.linspace(1, 0, f * 6)
    with wave.open(os.path.join(out, name), 'wb') as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes((x * 32767).astype('<i2').tobytes())


def band(n, lo, hi, tilt=0.0):
    """noise between lo and hi Hz"""
    f = np.fft.rfftfreq(n, 1 / SR)
    X = np.fft.rfft(rng.normal(0, 1, n))
    k = 1 / (1 + (lo / np.maximum(f, 1)) ** 4) / (1 + (f / hi) ** 4) * np.maximum(f, 20.0) ** tilt
    x = np.fft.irfft(X * k, n)
    return x / np.max(np.abs(x))


def ring(f, decay, n, ph=0.0):
    t = np.arange(n) / SR
    return np.sin(2 * np.pi * f * t + ph) * np.exp(-t / decay)


def put(x, y, at, g=1.0):
    i = int(at * SR)
    m = min(len(y), len(x) - i)
    if m > 0:
        x[i:i + m] += y[:m] * g


# --- a cowbell of bent iron: a dull clank, hardly any note; two or three knocks of the clapper
for k in range(3):
    n = int(SR * 0.75)
    x = np.zeros(n)
    f0 = [612, 588, 640][k]
    hits = [[(0.0, 1.0), (0.13, 0.55)], [(0.0, 0.8), (0.09, 1.0), (0.27, 0.4)], [(0.0, 1.0), (0.21, 0.7)]][k]
    for at, g in hits:
        m = int(SR * 0.45)
        y = np.zeros(m)
        for r, a, d in [(1.0, 1.0, 0.085), (1.47, 0.85, 0.070), (2.09, 0.5, 0.045), (2.61, 0.55, 0.038), (3.42, 0.35, 0.026), (4.6, 0.3, 0.018), (6.3, 0.2, 0.010)]:
            y += a * ring(f0 * r * rng.uniform(0.995, 1.005), d, m, rng.uniform(0, 6))
        y += band(m, 1500, 7000) * np.exp(-np.arange(m) / SR / 0.004) * 1.3
        put(x, y, at, g)
    save(f"kolomp{k + 1}.wav", x, 0.7)

# --- a head of lettuce put down in the wet grass: leaves creaking on each other, a soft thump
n = int(SR * 0.6)
t = np.arange(n) / SR
x = band(n, 1400, 7000) * np.interp(t, [0, 0.03, 0.12, 0.3, 0.55], [0.1, 0.5, 0.25, 0.1, 0.0])
for _ in range(26):
    m = int(SR * rng.uniform(0.004, 0.02))
    y = band(max(m, 64), 1800, 8000) * np.hanning(max(m, 64))
    put(x, y, rng.uniform(0.0, 0.34), rng.uniform(0.2, 0.9))
put(x, ring(92, 0.05, n) + 0.5 * ring(160, 0.03, n), 0.10, 0.9)
save("salata.wav", x, 0.6)

# --- snails at the lettuce: tiny wet rasping, quiet
n = int(SR * 1.1)
x = np.zeros(n)
for i in range(9):
    m = int(SR * rng.uniform(0.05, 0.09))
    y = band(m, 2200, 6500) * np.hanning(m) * (0.6 + 0.4 * np.sign(np.sin(np.arange(m) / SR * 2 * np.pi * 95)))
    put(x, y, 0.05 + i * 0.11 + rng.uniform(-0.02, 0.02), rng.uniform(0.4, 1.0))
save("ragcsal.wav", x, 0.5)

# --- the ramshorn's warning: two soft toots of a little horn, breathy, the second one higher
n = int(SR * 1.25)
x = np.zeros(n)
for at, f0, L, g in [(0.0, 233.1, 0.34, 0.8), (0.42, 311.1, 0.62, 1.0)]:
    m = int(SR * L)
    tm = np.arange(m) / SR
    f = f0 * (1 - 0.06 * np.exp(-tm / 0.03)) * (1 + 0.006 * np.sin(2 * np.pi * 5.2 * tm) * np.minimum(1, tm / 0.25))
    ph = 2 * np.pi * np.cumsum(f) / SR
    env = np.interp(tm, [0, 0.035, L * 0.6, L], [0, 1, 0.85, 0])
    y = sum(np.sin(h * ph + 0.3 * h) * a for h, a in [(1, 1.0), (2, 0.62), (3, 0.40), (4, 0.22), (5, 0.13), (6, 0.08), (8, 0.04)])
    y = np.tanh(y * 0.9) * env + band(m, 300, 2500) * 0.10 * env
    put(x, y, at, g)
save("kurt.wav", x, 0.65)

# --- the hedgehog has found something: three quick, pleased snuffles
n = int(SR * 0.95)
x = np.zeros(n)
for i, (at, L) in enumerate([(0.0, 0.10), (0.16, 0.09), (0.31, 0.22), (0.62, 0.12)]):
    m = int(SR * L)
    tm = np.arange(m) / SR
    y = band(m, 500, 3800) * np.sin(np.pi * tm / L) ** 0.7 * (0.55 + 0.45 * np.sin(2 * np.pi * (38 + 9 * i) * tm))
    put(x, y, at, [0.7, 0.8, 1.0, 0.6][i])
save("szuszog.wav", x, 0.6)

# --- the golden snail: a small music box playing the game's own theme, a little unsure of its time.
# Goes round and round, so what rings on at the end is laid over the beginning.
NOTE = {"C": 0, "D": 2, "E": 4, "F": 5, "G": 7, "A": 9, "B": 11}


def hz(name, up=0):
    pc = NOTE[name[0]] + name.count("#") - name[1:].count("b")
    return 440.0 * 2 ** ((pc + 12 * (int(name[-1]) + 1) + up - 69) / 12)


TUNE = [("E5", 1.5), ("D5", .5), ("C5", 1), ("B4", 1), ("A4", 2), ("C5", 1), ("E5", 1),
        ("F5", 1.5), ("E5", .5), ("D5", 1), ("F5", 1), ("E5", 3), ("C5", 1),
        ("E5", 1), ("G5", 1), ("E5", 1), ("C5", 1), ("D5", 1.5), ("B4", .5), ("G4", 2),
        ("A4", 1), ("C5", 1), ("B4", 1), ("A4", 1), ("G#4", 2), ("B4", 1), ("E5", 1)]
UNDER = [["A4", "E5"], ["A4", "C5"], ["D5", "A4"], ["A4", "E5"], ["C5", "G4"], ["G4", "D5"], ["A4", "E4"], ["E4", "B4"]]
BEAT = 60 / 88
n = int(SR * 32 * BEAT)
x = np.zeros(n)


def tine(f, g):
    """one tooth of the comb: a clear note, two glassy overtones that die at once, the pin's tick"""
    m = int(SR * 2.4)
    y = ring(f, 0.62 * (880 / f) ** 0.5, m) + 0.30 * ring(f * 2.003, 0.30, m, 0.4) + 0.16 * ring(f * 5.42, 0.075, m, 1.0) + 0.07 * ring(f * 8.9, 0.03, m, 2.0)
    y += band(m, 3000, 9000) * np.exp(-np.arange(m) / SR / 0.0022) * 0.16
    return y * g * (1 - np.exp(-np.arange(m) / SR / 0.0009))


def on(y, at):
    i = np.arange(int(at * SR), int(at * SR) + len(y)) % n
    np.add.at(x, i, y)


b = 0.0
for name, d in TUNE:
    late = rng.normal(0.012, 0.009)
    on(tine(hz(name, 12), rng.uniform(0.85, 1.0)), b * BEAT + late)
    b += d
for bar, two in enumerate(UNDER):
    for k, name in enumerate(two):
        on(tine(hz(name), 0.40), (bar * 4 + k * 2) * BEAT + rng.normal(0.01, 0.006))
# the box's own small, wooden room
f = np.fft.rfftfreq(n, 1 / SR)
x = np.fft.irfft(np.fft.rfft(x) * (1 / (1 + (250 / np.maximum(f, 1)) ** 4)) / (1 + (f / 9000) ** 4), n)
x = x / np.max(np.abs(x)) * 0.8
tmp = os.path.join(out, "arany_loop.wav")
with wave.open(tmp, "wb") as w:
    w.setnchannels(1)
    w.setsampwidth(2)
    w.setframerate(SR)
    w.writeframes((x * 32767).astype("<i2").tobytes())
subprocess.run(["oggenc", "-Q", "-q", "4", "-o", os.path.join(out, "arany_loop.ogg"), tmp], check=True)
os.remove(tmp)


def ogg(name, x, peak=0.8, q="4"):
    x = x / np.max(np.abs(x)) * peak
    tmp = os.path.join(out, name + ".wav")
    with wave.open(tmp, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes((x * 32767).astype("<i2").tobytes())
    subprocess.run(["oggenc", "-Q", "-q", q, "-o", os.path.join(out, name + ".ogg"), tmp], check=True)
    os.remove(tmp)


# --- the same box when nobody winds it any more: slower and slower, and the last note never comes
n = int(SR * 15.5)
x = np.zeros(n)
at = 0.2
for i, (name, d) in enumerate(TUNE[:17]):
    k = i / 16
    beat = 60 / (84 * (1 - 0.62 * k ** 1.5))
    if i == 16 or at > 12.6:
        break
    put(x, tine(hz(name, 12) * (1 - 0.006 * k), 1.0 - 0.45 * k), at)
    if d >= 1.5:
        put(x, tine(hz(name), 0.35), at + 0.01)
    at += d * beat
ogg("arany_vege", x, 0.7)

# --- applause: about twenty people, each clapping in a time of their own; goes round
n = int(SR * 5.0)
x = np.zeros(n)
for who in range(22):
    rate = rng.uniform(3.1, 4.6)
    tone = rng.uniform(700, 1700)
    far = rng.uniform(0.25, 1.0)
    m = int(SR * 0.06)
    clap = band(m, tone * 0.7, tone * 2.6) * np.exp(-np.arange(m) / SR / rng.uniform(0.006, 0.014))
    beats = int(round(5.0 * rate))
    ph = rng.uniform(0, 1)
    for i in range(beats):
        t0 = ((i + ph) / beats * 5.0 + rng.normal(0, 0.012)) % 5.0
        idx = np.arange(int(t0 * SR), int(t0 * SR) + m) % n
        np.add.at(x, idx, clap * far * rng.uniform(0.7, 1.0))
room = band(int(SR * 0.35), 300, 3500) * np.exp(-np.arange(int(SR * 0.35)) / SR / 0.07)
x = np.fft.irfft(np.fft.rfft(x) * (1 + 0.10 * np.fft.rfft(room, n)), n)
ogg("taps_loop", x, 0.75)

# --- fireworks: a rocket going up, and three ways of bursting
n = int(SR * 1.25)
t = np.arange(n) / SR
f = 900 + 1500 * (t / 1.25) ** 0.7 + 30 * np.sin(2 * np.pi * 17 * t)
x = np.sin(2 * np.pi * np.cumsum(f) / SR) * 0.35 + band(n, 1200, 7000) * 0.6
save("petarda_fel.wav", x * np.interp(t, [0, 0.04, 0.8, 1.25], [0, 1.0, 0.5, 0.0]), 0.4)
for k in range(3):
    n = int(SR * 2.6)
    t = np.arange(n) / SR
    f = 34 + 70 * np.exp(-t / 0.045)
    x = np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-t / 0.22) * 1.2
    x += band(n, 60, 900, -0.3) * np.exp(-t / 0.16) * 1.3 + band(n, 400, 5000) * np.exp(-t / 0.03) * 0.7
    # the hills throw it back
    for d, g in [(0.31, 0.22), (0.52, 0.15), (0.86, 0.10)]:
        j = int(d * SR)
        x[j:] += band(n - j, 60, 500) * np.exp(-t[: n - j] / 0.2) * g
    if k > 0:
        for _ in range([0, 90, 190][k]):
            m = int(SR * rng.uniform(0.002, 0.008))
            y = band(max(m, 64), 2200, 9000) * np.hanning(max(m, 64))
            put(x, y, 0.32 + rng.gamma(2.2, 0.26), rng.uniform(0.08, 0.32))
    save(f"petarda{k + 1}.wav", x, 0.85)

# --- a photograph being taken: the shutter, and the film wound on
n = int(SR * 0.75)
t = np.arange(n) / SR
x = np.zeros(n)
for at, g in [(0.0, 1.0), (0.055, 0.7)]:
    m = int(SR * 0.03)
    put(x, band(m, 1500, 8000) * np.exp(-np.arange(m) / SR / 0.004) + 0.5 * ring(430, 0.008, m), at, g)
w0 = int(0.18 * SR)
x[w0:] += (band(n - w0, 900, 5000) * (0.5 + 0.5 * np.sign(np.sin(2 * np.pi * 62 * t[: n - w0])))) * np.interp(t[: n - w0], [0, 0.05, 0.4, 0.5], [0, 0.35, 0.28, 0])
save("fenykep.wav", x, 0.6)
print("ok")
