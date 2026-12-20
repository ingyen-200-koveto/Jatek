"""The deer's sounds, synthesised like the others (numpy only).
python3 tools/sounds_deer.py assets/sounds"""
import numpy as np, wave, sys, os
SR = 44100
out = sys.argv[1]
rng = np.random.default_rng(41)

def save(name, x, peak=0.8):
    x = np.asarray(x, dtype=np.float64)
    x = x / (np.max(np.abs(x)) or 1) * peak
    f = int(SR * 0.003)
    x[:f] *= np.linspace(0, 1, f)
    x[-f * 3:] *= np.linspace(1, 0, f * 3)
    with wave.open(os.path.join(out, name), 'wb') as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR)
        w.writeframes((x * 32767).astype('<i2').tobytes())

def lp(x, a):
    y = np.empty_like(x); s = 0.0
    for i, v in enumerate(x):
        s += a * (v - s); y[i] = s
    return y

def hp(x, a): return x - lp(x, a)
def bp(x, lo, hi): return lp(hp(x, lo), hi)

def ring(f, decay, n, ph=0.0):
    tt = np.arange(n) / SR
    return np.sin(2 * np.pi * f * tt + ph) * np.exp(-tt / decay)

# --- a dry twig snapping under a hoof: a sharp crack, a woody knock, then the bits settling
n = int(SR * 0.45); x = np.zeros(n); tt = np.arange(n) / SR
crack = hp(rng.normal(0, 1, n), 0.55) * np.exp(-tt / 0.004)
knock = (ring(1450, 0.012, n) * 0.6 + ring(2300, 0.008, n, 1.0) * 0.4 + ring(860, 0.02, n, 2.0) * 0.5)
x += crack * 1.4 + knock * 0.9
# a second, smaller break a moment later, and a few leaves rustling
d = int(SR * 0.055)
x[d:] += (hp(rng.normal(0, 1, n - d), 0.5) * np.exp(-tt[:n - d] / 0.003) * 0.7 + ring(1800, 0.008, n - d) * 0.5)
x += bp(rng.normal(0, 1, n), 0.25, 0.7) * np.exp(-tt / 0.12) * 0.12
save('deer_twig.wav', x, 0.85)

# --- the alarm bark: a hoarse, short "bö" with a breathy tail, twice
n = int(SR * 1.1); x = np.zeros(n)
for k, (at, f0, L) in enumerate([(0.02, 185, 0.2), (0.48, 170, 0.24)]):
    i = int(at * SR); m = int(L * SR); tt = np.arange(m) / SR
    f = f0 * (1.0 + 0.25 * np.exp(-tt / 0.04)) * (1.0 - 0.15 * tt / L)
    ph = 2 * np.pi * np.cumsum(f) / SR
    env = np.minimum(1.0, tt / 0.012) * np.exp(-tt / (L * 0.45))
    # a rough, pulsed voice: buzz of odd and even harmonics, smeared with breath noise
    voice = sum(np.sin(ph * h) / h ** 0.8 for h in range(1, 14))
    voice = np.tanh(voice * 1.6)
    breath = bp(rng.normal(0, 1, m), 0.12, 0.5) * 0.7
    seg = (lp(voice, 0.25) * 0.9 + breath) * env
    x[i:i + m] += seg[: n - i]
save('deer_bark.wav', x, 0.8)

# --- hooves landing on soft ground: two dull thumps and a swish of grass
n = int(SR * 0.4); x = np.zeros(n); tt = np.arange(n) / SR
for at, g in [(0.0, 1.0), (0.07, 0.8)]:
    i = int(at * SR); m = n - i
    t2 = np.arange(m) / SR
    thump = lp(rng.normal(0, 1, m), 0.03) * np.exp(-t2 / 0.03) * 6.0 + ring(70, 0.05, m) * 0.8
    x[i:] += thump * g
x += bp(rng.normal(0, 1, n), 0.3, 0.75) * np.exp(-tt / 0.09) * 0.3
save('deer_thud.wav', x, 0.7)
print('ok')
