"""The hedgehog's sounds, synthesised like the others (numpy only).
python3 tools/sounds_hog.py assets/sounds"""
import numpy as np, wave, sys, os
SR = 44100
out = sys.argv[1]
rng = np.random.default_rng(23)

def save(name, x, peak=0.8):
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

def hp(x, a): return x - lp(x, a)

def bp(x, lo, hi): return lp(hp(x, lo), hi)

# --- sniffing: quick nasal intakes, uneven, with a wet click now and then
n = int(SR * 0.9); x = np.zeros(n)
p = 0.02
while p < 0.8:
    L = int(SR * rng.uniform(0.035, 0.06)); i = int(p * SR)
    if i + L >= n: break
    e = np.sin(np.linspace(0, np.pi, L)) ** 1.5
    x[i:i + L] += bp(rng.normal(0, 1, L), 0.25, 0.6) * e * rng.uniform(0.5, 1.0)
    if rng.random() < 0.4:
        c = int(SR * 0.004); x[i:i + c] += rng.normal(0, 1, c) * np.hanning(c) * 0.6
    p += rng.uniform(0.09, 0.15)
save('hog_sniff.wav', x, 0.55)

# --- huffing: the snort and pop a hedgehog makes as it pulls into a ball
n = int(SR * 0.5); tt = np.arange(n) / SR
huff = bp(rng.normal(0, 1, n), 0.08, 0.45) * np.exp(-tt / 0.07) * (tt < 0.25)
pop = lp(rng.normal(0, 1, n), 0.04) * np.exp(-np.maximum(tt - 0.02, 0) / 0.02) * (tt > 0.02) * 3.0
huff2 = bp(rng.normal(0, 1, n), 0.1, 0.4) * np.exp(-np.maximum(tt - 0.22, 0) / 0.05) * (tt > 0.22) * 0.7
rustle = bp(rng.normal(0, 1, n), 0.3, 0.8) * np.exp(-tt / 0.18) * 0.35
save('hog_huff.wav', huff + pop + huff2 + rustle, 0.7)

# --- munching: crunchy little bites on a shell, about four a second
n = int(SR * 1.3); x = np.zeros(n)
for k in range(5):
    i = int((0.05 + k * 0.24 + rng.uniform(-0.03, 0.03)) * SR)
    L = int(SR * 0.09)
    if i + L >= n: break
    grit = np.zeros(L)
    for g in range(14):
        q = int(rng.uniform(0, 0.05) * SR); gl = int(rng.integers(15, 70))
        if q + gl < L: grit[q:q + gl] += rng.normal(0, 1, gl) * np.hanning(gl) * rng.uniform(0.3, 1.0)
    chew = lp(rng.normal(0, 1, L), 0.06) * np.exp(-np.arange(L) / (SR * 0.03)) * 1.5
    x[i:i + L] += hp(grit, 0.3) + chew
save('hog_munch.wav', x, 0.6)
print('ok')
