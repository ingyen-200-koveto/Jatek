"""The valley's own sounds, synthesised like the others (numpy only, no samples).
python3 tools/sounds_valley.py assets/sounds"""
import numpy as np, wave, sys, os
SR = 44100
out = sys.argv[1]
rng = np.random.default_rng(87)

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
def noise(n): return rng.normal(0, 1, n)
def T(n): return np.arange(n) / SR

def ring(f, decay, n, ph=0.0):
    tt = T(n)
    return np.sin(2 * np.pi * f * tt + ph) * np.exp(-tt / decay)

def put(x, y, at, g=1.0):
    i = int(at * SR); m = min(len(y), len(x) - i)
    if m > 0: x[i:i + m] += y[:m] * g

def crumbs(n, count, a, b, lo, hi, g=(0.2, 1.0)):
    """little hard bits ticking against each other between a and b seconds"""
    x = np.zeros(n)
    for _ in range(count):
        L = int(rng.integers(lo, hi)); f = rng.uniform(1800, 6200)
        put(x, ring(f, L / SR / 3.0, L, rng.uniform(0, 6)) * rng.uniform(*g), rng.uniform(a, b))
    return x

# --- boots on the hard, stony cart road: heel, then the sole rolling over grit
for k in range(4):
    n = int(SR * 0.27); tt = T(n); x = np.zeros(n)
    put(x, lp(noise(n), 0.035) * np.exp(-tt / 0.018) * 3.4 + ring(rng.uniform(105, 135), 0.022, n) * 0.55, 0.0)
    roll = bp(noise(n), 0.10, 0.45) * np.interp(tt, [0, 0.03, 0.08, 0.15, 0.24], [0.15, 0.6, 1.0, 0.45, 0.0])
    x += roll * (0.5 + 0.5 * np.abs(lp(noise(n), 0.01)) * 9.0) * 0.55
    x += crumbs(n, 26, 0.012, 0.16, 40, 190, (0.05, 0.32))
    put(x, lp(noise(n), 0.05) * np.exp(-tt / 0.012) * 1.5, 0.085 + rng.uniform(-0.01, 0.01))
    save(f'step_road{k + 1}.wav', x, 0.55)

# --- boots on planks laid over beams: a hollow, woody knock with the board giving a little
for k in range(4):
    n = int(SR * 0.4); tt = T(n); x = np.zeros(n)
    f0 = [148, 171, 158, 186][k]
    body = ring(f0, 0.055, n) * 1.0 + ring(f0 * 1.93, 0.035, n, 1.1) * 0.6 + ring(f0 * 3.4, 0.018, n, 0.4) * 0.38 + ring(f0 * 5.3, 0.009, n, 2.0) * 0.2
    put(x, body + lp(noise(n), 0.09) * np.exp(-tt / 0.007) * 1.6, 0.0)
    put(x, body * 0.45 + lp(noise(n), 0.12) * np.exp(-tt / 0.006) * 0.8, 0.075 + 0.008 * k)
    if k % 2:                                       # one board in two complains
        m = int(SR * 0.16); tm = T(m)
        f = 420 + 160 * tm / 0.16 + 14 * np.sin(2 * np.pi * 31 * tm)
        sq = np.tanh(3.0 * np.sin(2 * np.pi * np.cumsum(f) / SR)) * np.sin(np.pi * tm / 0.16) ** 2
        put(x, lp(sq, 0.2) * 0.13, 0.09)
    x += bp(noise(n), 0.2, 0.5) * np.exp(-tt / 0.03) * 0.12
    save(f'step_wood{k + 1}.wav', x, 0.6)

# --- boots through wet leaf litter: a soft crackling rush, a twig now and then
for k in range(4):
    n = int(SR * 0.36); tt = T(n)
    sh = np.interp(tt, [0, 0.02, 0.07, 0.13, 0.19, 0.34], [0.1, 0.9, 0.5, 1.0, 0.5, 0.0])
    x = bp(noise(n), 0.16, 0.6) * sh * (0.35 + np.abs(lp(noise(n), 0.03)) * 4.0)
    x += crumbs(n, 34, 0.0, 0.24, 30, 120, (0.05, 0.28)) + lp(noise(n), 0.03) * np.exp(-tt / 0.03) * 1.6
    if k == 2:
        put(x, hp(noise(n), 0.5) * np.exp(-tt / 0.003) * 1.1 + ring(1500, 0.01, n) * 0.5, 0.05)
    save(f'step_leaf{k + 1}.wav', x, 0.55)

# --- the church bell: an old cast bell a little out of true (hum, prime, tierce, quint, nominal ...)
n = int(SR * 7.0); tt = T(n); x = np.zeros(n)
f0 = 392.0
for r, g, d in [(0.5, .75, 4.2), (0.503, .32, 3.9), (1.0, .8, 2.5), (1.006, .5, 2.4), (1.19, .72, 2.0), (1.195, .4, 1.9), (1.5, .28, 1.4), (2.0, .85, 1.5),
                (2.01, .35, 1.3), (2.52, .25, .8), (2.66, .3, .75), (3.01, .28, .6), (4.03, .22, .42), (5.4, .16, .25), (6.8, .12, .16), (8.2, .1, .1)]:
    x += g * ring(f0 * r, d, n, rng.uniform(0, 6))
x *= 1.0 - np.exp(-tt / 0.0015)
x += hp(noise(n), 0.3) * np.exp(-tt / 0.004) * 0.9
save('bell.wav', lp(x, 0.5), 0.75)

# --- a heron put up from its fishing: two hoarse croaks and the big wings
n = int(SR * 1.7); x = np.zeros(n)
for at, L, f0, g in [(0.0, 0.26, 235, 1.0), (0.52, 0.2, 215, 0.75)]:
    m = int(L * SR); tm = T(m)
    f = f0 * (1.0 + 0.28 * np.exp(-tm / 0.03) - 0.3 * (tm / L) ** 2) * (1.0 + 0.02 * lp(noise(m), 0.02) * 6)
    ph = 2 * np.pi * np.cumsum(f) / SR
    v = np.tanh(2.2 * sum(np.sin(ph * h + h) / h ** 0.55 for h in range(1, 16)))
    v = v * (0.7 + 0.3 * np.sign(np.sin(ph * 0.5))) + bp(noise(m), 0.1, 0.5) * 1.5
    put(x, bp(v, 0.06, 0.4) * np.minimum(1, tm / 0.015) * np.interp(tm, [0, L * .7, L], [1, .8, 0]), at, g)
for i in range(5):
    m = int(SR * 0.2); tm = T(m)
    put(x, lp(noise(m), 0.03) * np.sin(np.pi * tm / 0.2) ** 2 * 1.6, 0.12 + i * 0.3)
save('heron.wav', x, 0.75)

# --- the electric fence: a snap with a spit after it
n = int(SR * 0.32); tt = T(n)
x = hp(noise(n), 0.6) * np.exp(-tt / 0.0022) * 2.0 + ring(3100, 0.006, n) + ring(900, 0.004, n)
for at in [0.018, 0.041, 0.055, 0.09, 0.13]:
    m = n - int(at * SR); put(x, hp(noise(m), 0.7) * np.exp(-T(m) / 0.0013), at, rng.uniform(0.2, 0.6))
x += np.tanh(4 * np.sin(2 * np.pi * 100 * tt)) * hp(noise(n), 0.4) * np.exp(-tt / 0.05) * 0.16
save('zap.wav', x, 0.7)

# --- the padlock and chain on a shut gate being tried
n = int(SR * 0.62); x = np.zeros(n)
for at, g in [(0.0, 1.0), (0.12, 0.7), (0.21, 0.85), (0.36, 0.4)]:
    m = int(SR * 0.25)
    put(x, ring(rng.uniform(1900, 2300), 0.03, m) * .6 + ring(rng.uniform(3300, 3900), 0.02, m) * .5 + ring(rng.uniform(5200, 6100), 0.012, m) * .35
        + hp(noise(m), 0.4) * np.exp(-T(m) / 0.004) * .7 + ring(240, 0.02, m) * .5, at, g)
x += crumbs(n, 40, 0.02, 0.5, 100, 500, (0.03, 0.2))
save('locked.wav', x, 0.6)

# --- a wooden gate on strap hinges swinging open
n = int(SR * 1.5); tt = T(n)
f = 300 + 190 * np.sin(2 * np.pi * 0.42 * tt + 0.4) + 26 * lp(noise(n), 0.002) * 20
stick = np.clip(np.sin(2 * np.pi * np.cumsum(23 + 14 * tt) / SR) * 3, 0, 1)
x = lp(np.tanh(3.5 * np.sin(2 * np.pi * np.cumsum(f) / SR)), 0.25) * stick * np.interp(tt, [0, .1, .5, 1.1, 1.3], [0, .7, 1, .6, 0])
x = bp(x, 0.04, 0.35) * 1.4
m = n - int(1.25 * SR); put(x, ring(130, 0.05, m) + lp(noise(m), 0.08) * np.exp(-T(m) / 0.01) * 2, 1.25, 0.6)
save('gate.wav', x, 0.55)

# --- a big sheet of paper unfolded, and folded away
def paper(L, folds, bright):
    n = int(SR * L); tt = T(n); x = np.zeros(n)
    for at, d, g in folds:
        m = int(SR * d); tm = T(m)
        e = np.sin(np.pi * np.clip(tm / d, 0, 1)) ** 1.5
        rough = np.abs(lp(noise(m), 0.012)) * 11
        put(x, bp(noise(m), bright, 0.75) * e * (0.25 + rough), at, g)
        for _ in range(int(40 * d)):
            q = int(rng.integers(20, 90)); put(x, hp(noise(q), 0.3) * np.hanning(q), at + rng.uniform(0, d), g * rng.uniform(0.5, 1.8))
    return x
save('paper_open.wav', paper(0.62, [(0.0, 0.2, 0.8), (0.16, 0.22, 1.0), (0.36, 0.2, 0.7)], 0.3), 0.5)
save('paper_shut.wav', paper(0.46, [(0.0, 0.18, 0.9), (0.15, 0.2, 0.8)], 0.26), 0.42)

# --- a dog somewhere in the village: not many, not near
for k, (barks, f0) in enumerate([([0.0, 0.34, 0.95], 330), ([0.0, 0.27], 290)]):
    n = int(SR * (barks[-1] + 0.9)); x = np.zeros(n)
    for j, at in enumerate(barks):
        L = 0.17; m = int(SR * L); tm = T(m)
        f = f0 * (1 + 0.55 * np.sin(np.pi * np.clip(tm / 0.12, 0, 1)) - 0.25 * tm / L) * (1 + 0.02 * j)
        ph = 2 * np.pi * np.cumsum(f) / SR
        v = np.tanh(1.8 * sum(np.sin(ph * h) / h ** 0.9 for h in range(1, 10))) + bp(noise(m), 0.1, 0.4) * 0.8
        put(x, bp(v, 0.05, 0.3) * np.minimum(1, tm / 0.008) * np.exp(-tm / 0.07), at, [1.0, .85, .95][j])
    echo = np.zeros(n)                                # off the houses, then off the wood
    for d, g in [(0.11, .32), (0.19, .2), (0.33, .14), (0.47, .08)]:
        put(echo, lp(x, 0.12), d, g)
    save(f'dog{k + 1}.wav', lp(x, 0.3) + echo, 0.5)

# --- pouring from a watering can: the rose's many small streams on leaves
n = int(SR * 2.2); tt = T(n)
x = bp(noise(n), 0.14, 0.55) * np.interp(tt, [0, .15, 1.6, 2.1], [0, 1, .8, 0]) * (0.7 + 0.3 * np.abs(lp(noise(n), 0.004)) * 14)
x += crumbs(n, 260, 0.1, 1.9, 60, 260, (0.02, 0.16))
for _ in range(26):
    m = int(SR * 0.05); tm = T(m); f = rng.uniform(500, 1100) * (1 + 2.0 * tm / 0.05)
    put(x, np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-tm / 0.012), rng.uniform(0.1, 1.9), rng.uniform(0.05, 0.22))
save('watering.wav', x, 0.45)

# --- steam from the kettle's lid and a stew blipping (loops while somebody cooks)
n = int(SR * 4.4); x = np.zeros(n)
for _ in range(60):
    m = int(SR * rng.uniform(0.05, 0.11)); tm = T(m); f0 = rng.uniform(110, 260)
    f = f0 * (1 + 1.4 * (tm / tm[-1]) ** 2)
    put(x, np.sin(2 * np.pi * np.cumsum(f) / SR) * np.clip(np.sin(np.pi * tm / tm[-1]), 0, 1) ** 1.2, rng.uniform(0, 4.2), rng.uniform(0.2, 0.9))
x = lp(x, 0.3) + lp(bp(noise(n), 0.1, 0.5), 0.5) * 0.12
f = int(0.4 * SR); w = np.linspace(0, 1, f); y = x[:-f].copy(); y[:f] = x[:f] * w + x[-f:] * (1 - w)
y = y / np.max(np.abs(y)) * 0.4
with wave.open(os.path.join(out, 'stew_loop.wav'), 'wb') as wv:
    wv.setnchannels(1); wv.setsampwidth(2); wv.setframerate(SR); wv.writeframes((y * 32767).astype('<i2').tobytes())
print("done")
