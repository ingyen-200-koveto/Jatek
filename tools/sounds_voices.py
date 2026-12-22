"""The village's voices: nobody speaks a real language, they mumble it. Every line somebody says is read
out from these little syllables, one for each vowel of the text (scripts/speech.gd), so a sentence has the
rhythm and the vowels of what stands over the speaker's head. Synthesised like a throat works: a buzzing
glottis, a mouth of five resonances that moves from the consonant to the vowel.

python3 tools/sounds_voices.py assets/sounds        -> hang_f_a1.wav (a man's), hang_n_a1.wav (a woman's) ...
"""
import os
import sys
import wave

import numpy as np

SR = 22050
rng = np.random.default_rng(1987)

#            F1    F2    F3
VOWELS = {
    "a": (640, 1020, 2480), "aa": (790, 1330, 2560), "e": (610, 1780, 2540), "ee": (390, 2080, 2700), "i": (300, 2230, 2880),
    "o": (460, 840, 2480), "oe": (430, 1480, 2240), "u": (330, 780, 2380), "ue": (300, 1720, 2230),
}
# where the consonants are made: the mouth's shape there, and how they sound
CONS = {
    "b": ("stop", (280, 850, 2250)), "d": ("stop", (280, 1650, 2650)), "g": ("stop", (280, 1950, 2350)),
    "m": ("nasal", (260, 950, 2200)), "n": ("nasal", (260, 1500, 2500)),
    "t": ("dry", (400, 1700, 2650)), "k": ("dry", (400, 1850, 2300)), "p": ("dry", (400, 900, 2300)),
    "v": ("fric", (300, 1150, 2350)), "z": ("fric", (300, 1650, 2550)), "l": ("glide", (340, 1200, 2700)), "j": ("glide", (290, 2150, 2800)),
}
PICK = {"a": "mdk", "aa": "bvl", "e": "ndg", "ee": "tkz", "i": "npj", "o": "gbd", "oe": "lkv", "u": "tmb", "ue": "zdg"}


def pulses(n, f0, breath):
    """The glottis: rounded pulses that open slowly and shut fast, never two alike, with some breath."""
    x = np.zeros(n)
    ph, amp = 0.0, 1.0
    for i in range(n):
        ph += f0[i] / SR
        if ph >= 1.0:
            ph -= 1.0
            amp = 1.0 + rng.normal(0, 0.05)
            ph += rng.normal(0, 0.006)
        if ph < 0.42:
            x[i] = amp * 0.5 * (1 - np.cos(np.pi * ph / 0.42))
        elif ph < 0.60:
            x[i] = amp * np.cos(np.pi * 0.5 * (ph - 0.42) / 0.18)
    x = np.diff(x, prepend=0.0) * 9.0
    return x + rng.normal(0, 1, n) * breath


def resonate(x, F, B):
    """One resonance with a moving pitch F[i] and a width B[i]."""
    y = np.zeros(len(x))
    a = b = 0.0
    r = np.exp(-np.pi * B / SR)
    c1 = 2 * r * np.cos(2 * np.pi * F / SR)
    c2 = -r * r
    g = 1 - c1 - c2
    for i in range(len(x)):
        v = g[i] * x[i] + c1[i] * a + c2[i] * b
        b, a = a, v
        y[i] = v
    return y


def syllable(con, vow, f0, k, long):
    kind, locus = CONS[con]
    lead = {"stop": 0.036, "nasal": 0.050, "dry": 0.030, "fric": 0.046, "glide": 0.034}[kind]
    n = int(SR * (lead + long + 0.045))
    t = np.arange(n) / SR
    glide = np.clip((t - lead * 0.85) / (0.045 if kind != "glide" else 0.075), 0, 1)
    glide = glide * glide * (3 - 2 * glide)
    pitch = f0 * (1.03 - 0.10 * t / t[-1]) * (1 + 0.012 * np.sin(2 * np.pi * 5.2 * t + rng.uniform(0, 6)))
    src = pulses(n, pitch, 0.018)
    voiced = np.interp(t, [0, 0.010, lead, lead + 0.012, lead + long * 0.7, lead + long + 0.04], {
        "stop": [0, 0.20, 0.16, 1.0, 0.85, 0.0], "nasal": [0, 0.55, 0.60, 1.0, 0.85, 0.0], "dry": [0, 0.0, 0.0, 0.85, 0.85, 0.0],
        "fric": [0, 0.35, 0.45, 1.0, 0.85, 0.0], "glide": [0, 0.55, 0.80, 1.0, 0.85, 0.0]}[kind])
    x = src * voiced
    if kind in ("stop", "dry"):
        m = int(SR * (0.007 if kind == "stop" else 0.016))
        at = int(SR * lead) - m
        x[at:at + m] += rng.normal(0, 1, m) * np.linspace(1, 0.1, m) * (0.30 if kind == "stop" else 0.42)
    if kind == "fric":
        x += rng.normal(0, 1, n) * np.interp(t, [0, 0.012, lead, lead + 0.02], [0, 0.10, 0.10, 0.0])
    out = x
    W = [70, 95, 140, 240, 300]
    for q in range(5):
        if q < 3:
            F = (locus[q] + (VOWELS[vow][q] - locus[q]) * glide) * k
        else:
            F = np.full(n, (3450.0, 4300.0)[q - 3] * k)
        B = np.full(n, float(W[q]))
        if kind == "nasal":
            B = B * (1 + 1.6 * (1 - glide))
        out = resonate(out, np.minimum(F, SR * 0.46), B)
    # they all talk into their moustache
    s, soft = 0.0, np.empty(n)
    for i in range(n):
        s += 0.62 * (out[i] - s)
        soft[i] = s
    env = np.interp(t, [0, 0.004, t[-1] - 0.045, t[-1]], [0, 1, 1, 0])
    return soft * env


def save(path, x, peak):
    x = x - np.mean(x)
    x = x / (np.max(np.abs(x)) or 1.0) * peak
    with wave.open(path, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes((x * 32767).astype("<i2").tobytes())


if __name__ == "__main__":
    out = sys.argv[1]
    for who, f0, k in (("f", 112.0, 1.0), ("n", 205.0, 1.15)):
        for v in VOWELS:
            for i, c in enumerate(PICK[v][:2]):
                long = 0.115 if len(v) == 1 or v in ("oe", "ue") else 0.150
                save(os.path.join(out, "hang_%s_%s%d.wav" % (who, v, i + 1)), syllable(c, v, f0, k, long), 0.62)
    print("ok")
