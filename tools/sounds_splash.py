"""Sounds for the PAPRIKASSS splash, synthesised with numpy like the others.
python3 tools/sounds_splash.py assets/sounds"""
import numpy as np, wave, sys, os
SR = 44100
out = sys.argv[1]
rng = np.random.default_rng(7)

def save(name, x, peak=0.85):
    x = np.asarray(x, dtype=np.float64)
    x = x / (np.max(np.abs(x)) or 1) * peak
    f = int(SR * 0.004)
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

# --- pop: a cork-like bubble, pitch falling fast, with a tiny click on top
n = int(SR * 0.16); tt = np.arange(n) / SR
f = 900 * np.exp(-tt * 38) + 260
body = np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-tt * 34)
click = rng.normal(0, 1, n) * np.exp(-tt * 900) * 0.5
save('pop.wav', body + click, peak=0.7)

# --- sizzle: peppers dropped into hot fat: a bright hiss that swells and settles, with crackles
d = 1.6; n = int(SR * d); tt = np.arange(n) / SR
hiss = rng.normal(0, 1, n)
hiss = hiss - lp(hiss, 0.35)                 # keep the bright part
swell = np.minimum(1, tt / 0.08) * (0.55 + 0.45 * np.exp(-tt * 2.2)) * np.clip((d - tt) / 0.5, 0, 1)
wobble = 1 + 0.25 * lp(rng.normal(0, 1, n), 0.0008) * 8
crackle = np.zeros(n)
for _ in range(140):
    p = int(rng.uniform(0.02, d - 0.1) * SR); L = int(rng.integers(30, 160))
    crackle[p:p + L] += rng.normal(0, 1, L) * np.hanning(L) * rng.uniform(0.6, 2.2)
save('sizzle.wav', hiss * swell * wobble * 0.55 + crackle * swell, peak=0.55)
