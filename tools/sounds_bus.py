"""The bus being fitted out under its tarp, synthesised like the others (numpy only).
python3 tools/sounds_bus.py assets/sounds

  hammer  a claw hammer on a nail through sheet metal into wood: a bright ping over a dull knock
  drill   a cordless drill spinning up, biting, and spinning down
  tarp    a big canvas tarp pulled off and flapping away
  horn    the old bus's two-note horn, a bit wheezy
"""
import numpy as np, wave, sys, os
SR = 44100
out = sys.argv[1]
rng = np.random.default_rng(77)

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

# --- hammer: the steel face ringing, the sheet buzzing, the wood thud under it
n = int(SR * 0.5); tt = np.arange(n) / SR
x = hp(rng.normal(0, 1, n), 0.6) * np.exp(-tt / 0.003) * 1.2
x += ring(2870, 0.05, n) * 0.5 + ring(4130, 0.03, n, 1.1) * 0.3 + ring(6020, 0.018, n, 2.0) * 0.2
x += ring(190, 0.035, n) * 0.9 + ring(320, 0.02, n, 0.5) * 0.5
x += bp(rng.normal(0, 1, n), 0.05, 0.3) * np.exp(-tt / 0.04) * 0.4
save('hammer.wav', x, 0.8)

# --- drill: a motor whine rising, a grinding bite with the load dragging it down, then winding down
n = int(SR * 1.3); tt = np.arange(n) / SR
spin = np.clip(tt / 0.18, 0, 1) * np.clip((1.3 - tt) / 0.3, 0, 1)
bite = np.exp(-((tt - 0.65) / 0.25) ** 2)
f = 520 + 260 * spin - 140 * bite
ph = 2 * np.pi * np.cumsum(f) / SR
x = (np.sin(ph) + 0.45 * np.sin(2 * ph + 0.3) + 0.25 * np.sign(np.sin(3 * ph))) * spin * 0.5
x += bp(rng.normal(0, 1, n), 0.08, 0.5) * bite * 0.9
x += np.sin(ph * 0.25) * spin * 0.2
save('drill.wav', x, 0.6)

# --- tarp: a heavy whoosh with the canvas cracking as it flaps
n = int(SR * 1.1); tt = np.arange(n) / SR
env = np.exp(-((tt - 0.3) / 0.22) ** 2) + 0.5 * np.exp(-((tt - 0.7) / 0.18) ** 2)
x = bp(rng.normal(0, 1, n), 0.02, 0.25) * env
for t0 in (0.18, 0.31, 0.46, 0.62, 0.8):
    i = int(t0 * SR)
    k = np.arange(n - i) / SR
    x[i:] += hp(rng.normal(0, 1, n - i), 0.4) * np.exp(-k / 0.012) * 0.7
save('tarp.wav', x, 0.75)

# --- horn: two reedy notes a third apart, sounded together, then a short second blast
def honk(n, freqs, wob):
    tt = np.arange(n) / SR
    y = np.zeros(n)
    for f0 in freqs:
        ph = 2 * np.pi * np.cumsum(f0 * (1 + wob * np.sin(2 * np.pi * 5.5 * tt))) / SR
        saw = 2 * ((ph / (2 * np.pi)) % 1.0) - 1
        y += saw
    y = bp(y, 0.06, 0.35)
    att = np.clip(tt / 0.03, 0, 1) * np.clip((n / SR - tt) / 0.06, 0, 1)
    return y * att

a = honk(int(SR * 0.32), [349.0, 440.0], 0.004)
b = honk(int(SR * 0.6), [349.0, 440.0], 0.006)
gap = np.zeros(int(SR * 0.1))
x = np.concatenate([a, gap, b])
x += bp(rng.normal(0, 1, len(x)), 0.2, 0.6) * 0.04
save('horn.wav', x, 0.7)
print("ok")
