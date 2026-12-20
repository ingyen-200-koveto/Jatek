"""Sound effects for Csigaszedő, synthesised with numpy (no samples, nothing licensed).
python3 tools/sounds.py assets/sounds"""
import numpy as np, wave, sys, os
SR = 44100
out = sys.argv[1]
rng = np.random.default_rng(11)

def save(name, x, loop=False, peak=0.85):
    x = np.asarray(x, dtype=np.float64)
    m = np.max(np.abs(x)) or 1
    x = x / m * peak
    if not loop:
        f = int(SR * 0.004)
        x[:f] *= np.linspace(0, 1, f)
        x[-f * 3:] *= np.linspace(1, 0, f * 3)
    with wave.open(os.path.join(out, name), 'wb') as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR)
        w.writeframes((x * 32767).astype('<i2').tobytes())

def t(d): return np.arange(int(SR * d)) / SR

def lp(x, a):
    # one-pole low-pass via cumulative filter (vectorised enough for short sounds)
    y = np.empty_like(x); s = 0.0
    for i, v in enumerate(x):
        s += a * (v - s); y[i] = s
    return y

def hp(x, a): return x - lp(x, a)

def env(n, att, dec):
    e = np.ones(n); a = int(att * SR)
    if a: e[:a] = np.linspace(0, 1, a)
    e[a:] = np.exp(-np.arange(n - a) / (dec * SR)); return e

def grains(n, count, centre, spread, lo, hi, amp=(0.3, 1.0)):
    x = np.zeros(n)
    for _ in range(count):
        p = int(abs(rng.normal(centre, spread)) * SR); L = int(rng.integers(lo, hi))
        if p + L < n: x[p:p + L] += rng.normal(0, 1, L) * np.hanning(L) * rng.uniform(*amp)
    return x

def loopify(x, fade=0.3):
    f = int(fade * SR); a = x[:f].copy(); b = x[-f:].copy(); w = np.linspace(0, 1, f)
    y = x[:-f].copy(); y[:f] = a * w + b * (1 - w); return y

# --- footsteps in wet grass: a soft swish and a squelch underneath
for k in range(4):
    n = int(SR * 0.3)
    swish = lp(hp(rng.normal(0, 1, n), 0.12), 0.5) * env(n, 0.02, 0.06)
    thud = lp(rng.normal(0, 1, n), 0.02) * env(n, 0.004, 0.05) * 3.0
    drops = grains(n, 25, 0.05, 0.04, 20, 120, (0.1, 0.4))
    save(f'step_grass{k + 1}.wav', swish + thud + lp(drops, 0.6), peak=0.6)
# --- footsteps in mud: a suck and a wet slap
for k in range(3):
    n = int(SR * 0.42); tt = t(0.42)
    slap = lp(rng.normal(0, 1, n), 0.05) * env(n, 0.002, 0.04) * 2.5
    f = np.linspace(260, 90, n) + rng.uniform(-20, 20)
    suck = np.sin(2 * np.pi * np.cumsum(f) / SR) * env(n, 0.05, 0.09) * (tt > 0.09)
    bub = grains(n, 12, 0.15, 0.05, 80, 300, (0.2, 0.6))
    save(f'step_mud{k + 1}.wav', slap + 0.6 * lp(suck, 0.3) + lp(bub, 0.2), peak=0.65)
# --- crunch: a shell breaking under a boot
n = int(SR * 0.35)
cr = grains(n, 160, 0.03, 0.03, 15, 160)
x = hp(cr, 0.08) * env(n, 0.001, 0.07) + 0.6 * lp(rng.normal(0, 1, n), 0.03) * env(n, 0.002, 0.03)
squish = lp(rng.normal(0, 1, n), 0.08) * env(n, 0.06, 0.08) * 0.5
save('crunch.wav', x + squish)
# --- pick: a little wet suck as the snail lets go of a leaf
tt = t(0.25); n = len(tt)
f = np.linspace(500, 1400, n)
x = np.sin(2 * np.pi * np.cumsum(f) / SR) * env(n, 0.01, 0.04) * 0.6 + lp(hp(rng.normal(0, 1, n), 0.2), 0.5) * env(n, 0.03, 0.05)
save('pick.wav', x, peak=0.6)
# --- plop: a shell landing on other shells in a plastic bucket
tt = t(0.4); n = len(tt)
knock = sum(np.sin(2 * np.pi * fr * tt) * env(n, 0.001, d) for fr, d in [(620, 0.05), (1240, 0.03), (330, 0.08)])
clack = hp(grains(n, 30, 0.02, 0.02, 10, 60), 0.2) * env(n, 0.0, 0.05)
save('plop.wav', knock + 0.8 * clack, peak=0.7)
# --- clink: the steel ring catching on a shell
tt = t(0.6); n = len(tt)
x = sum(a * np.sin(2 * np.pi * fr * tt) * env(n, 0.001, d) for fr, a, d in [(2350, 1.0, 0.22), (3720, 0.5, 0.12), (5100, 0.3, 0.06)])
save('clink.wav', x, peak=0.55)
# --- slide: the ring slipping past, a soft scrape
tt = t(0.4); n = len(tt)
x = lp(hp(rng.normal(0, 1, n), 0.3), 0.7) * env(n, 0.05, 0.1) * (0.6 + 0.4 * np.sin(2 * np.pi * 40 * tt))
save('slide.wav', x, peak=0.5)
# --- ui click
tt = t(0.05); save('click.wav', np.sin(2 * np.pi * 1100 * tt) * env(len(tt), 0.001, 0.008) + 0.2 * rng.normal(0, 1, len(tt)) * env(len(tt), 0, 0.002), peak=0.5)
# --- headlamp switch
tt = t(0.08); n = len(tt)
save('switch.wav', hp(rng.normal(0, 1, n), 0.4) * env(n, 0.0, 0.004) + 0.5 * np.sin(2 * np.pi * 2900 * tt) * env(n, 0.0, 0.006), peak=0.5)
# --- coin: two coins on the van's table
tt = t(0.5); n = len(tt)
x = sum(np.sin(2 * np.pi * fr * tt) * env(n, 0.001, d) for fr, d in [(2100, 0.15), (3150, 0.09)])
x2 = np.zeros(n); o = int(0.08 * SR); x2[o:] = (sum(np.sin(2 * np.pi * fr * tt) * env(n, 0.001, d) for fr, d in [(2480, 0.14), (3600, 0.08)]))[:n - o]
save('coin.wav', x + 0.8 * x2, peak=0.5)
# --- chime: a giant snail
tt = t(1.6); n = len(tt)
save('chime.wav', sum(np.sin(2 * np.pi * fr * tt) * env(n, 0.004, d) for fr, d in [(784, .5), (988, .45), (1175, .4), (1568, .3)]), peak=0.5)
# --- scale: the spring creaks, the dial settles
tt = t(0.9); n = len(tt)
creak = np.sin(2 * np.pi * np.cumsum(180 + 60 * np.sin(2 * np.pi * 7 * tt)) / SR) * env(n, 0.02, 0.18)
rattle = hp(grains(n, 50, 0.1, 0.08, 20, 90), 0.1) * env(n, 0.0, 0.25)
save('scale.wav', 0.5 * creak + rattle, peak=0.6)
# --- thunder: a crack then a long roll
n = int(SR * 4.5); tt = t(4.5)
roll = lp(lp(rng.normal(0, 1, n), 0.01), 0.02) * env(n, 0.05, 1.2) * (1 + 0.5 * np.sin(2 * np.pi * 0.7 * tt))
crack = hp(rng.normal(0, 1, n), 0.2) * env(n, 0.0, 0.08)
save('thunder.wav', roll * 4 + 0.4 * crack)
# --- owl: a tawny owl's hoo ... hoo-hoo-hoo
tt = t(2.4); n = len(tt); x = np.zeros(n)
for st, d, f0 in [(0.0, 0.55, 420), (1.0, 0.18, 410), (1.25, 0.18, 400), (1.5, 0.7, 380)]:
    a = int(st * SR); L = int(d * SR); tl = np.arange(L) / SR
    f = f0 + 25 * np.sin(np.pi * tl / d) - 15 * tl
    tone = np.sin(2 * np.pi * np.cumsum(f) / SR) + 0.15 * np.sin(4 * np.pi * np.cumsum(f) / SR)
    x[a:a + L] += tone * np.sin(np.pi * tl / d) ** 1.5
save('owl.wav', lp(x, 0.5) + 0.02 * lp(rng.normal(0, 1, n), 0.2), peak=0.45)
# --- loops: rain on leaves, frogs by the ditch, crickets in the meadow
n = int(SR * 12); tt = t(12)
hiss = lp(hp(rng.normal(0, 1, n), 0.25), 0.55)
drops = np.zeros(n)
for _ in range(9000):
    p = int(rng.integers(0, n - 200)); L = int(rng.integers(20, 120))
    drops[p:p + L] += rng.normal(0, 1, L) * np.hanning(L) * rng.uniform(0.05, 0.5)
x = hiss * (0.8 + 0.2 * np.sin(2 * np.pi * 0.09 * tt)) + lp(drops, 0.4) * 0.9 + 0.4 * lp(rng.normal(0, 1, n), 0.02)
save('rain_loop.wav', loopify(x, 0.5), True, peak=0.55)
n = int(SR * 10); x = np.zeros(n)
for _ in range(70):
    p = int(rng.integers(0, n - SR)); f0 = rng.uniform(380, 900); reps = int(rng.integers(3, 9)); gap = rng.uniform(0.05, 0.09)
    for r in range(reps):
        a = p + int(r * gap * SR); L = int(0.035 * SR); tl = np.arange(L) / SR
        if a + L < n:
            x[a:a + L] += np.sign(np.sin(2 * np.pi * f0 * tl)) * np.sin(np.pi * tl / 0.035) * rng.uniform(0.2, 0.7)
save('frogs_loop.wav', loopify(lp(x, 0.35), 0.4), True, peak=0.45)
n = int(SR * 8); tt = t(8); x = np.zeros(n)
for c in range(7):
    f0 = rng.uniform(4200, 5200); rate = rng.uniform(14, 22); ph = rng.uniform(0, 6)
    chirp = (np.sin(2 * np.pi * rate * tt + ph) > 0.3).astype(float) * (np.sin(2 * np.pi * 0.25 * tt + c) > -0.2)
    x += np.sin(2 * np.pi * f0 * tt) * lp(chirp, 0.05) * rng.uniform(0.2, 0.6)
save('crickets_loop.wav', loopify(x, 0.4), True, peak=0.35)
# --- drips in the cellar: a drop into a puddle, and the vault answering it
for k, (f0, f1) in enumerate([(900, 1700), (1150, 2100), (760, 1400)]):
    n = int(SR * 0.9); x = np.zeros(n)
    L = int(SR * 0.06); tl = np.arange(L) / SR
    f = f0 + (f1 - f0) * (tl / 0.06) ** 0.6
    drop = np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-tl / 0.018) * np.minimum(1, tl / 0.0015)
    x[:L] += drop
    for d, g in [(0.083, 0.38), (0.151, 0.26), (0.233, 0.17), (0.32, 0.1), (0.43, 0.06)]:
        a = int(d * SR); x[a:a + L] += g * lp(drop, 0.35)
    save(f'drip{k + 1}.wav', lp(x, 0.7), peak=0.5)
print('ok')
