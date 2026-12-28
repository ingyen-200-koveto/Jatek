"""Takes the hard edges off finished sounds. A knock or a rattle that starts from one sample to the next is heard in
headphones as a crackle of the headphones, not as wood or tin. Wherever the wave jumps like that it is bent over a
thousandth of a second; everything else in the file stays as it was. Loops are treated as loops, and what comes out
is as loud as what went in.
python3 tools/sounds_soft.py assets/sounds            (all of them; harmless if run again)
Run it after any of the other sounds*.py."""
import glob
import os
import sys
import wave

import numpy as np
from scipy.signal import butter, sosfiltfilt

RUSTLE = {"hog_munch": 5200, "sizzle": 6000, "paper_open": 6000, "paper_shut": 6000, "scale": 5200, "horn": 6500, "frogs_loop": 5200}
STEP = 0.075                   # a jump this big between two samples,
OUT = 5.0                      # and so many times what is usual round about


def jumps(x):
    j = np.abs(np.diff(x))
    n = len(j)
    k = 130
    c = np.concatenate([[0], np.cumsum(j)])
    i = np.arange(n)
    a, b = np.clip(i - k, 0, n), np.clip(i - 2, 0, n)
    before = (c[b] - c[a]) / np.maximum(1, b - a)
    a, b = np.clip(i + 3, 0, n), np.clip(i + 3 + k, 0, n)
    after = (c[b] - c[a]) / np.maximum(1, b - a)
    return np.nonzero((j > STEP) & (j / (np.maximum(before, after) + 0.004) > OUT))[0]


def soft(x, sr, name):
    loop = "_loop" in name
    pad = sr // 4
    y = np.concatenate([x[-pad:], x, x[:pad]]) if loop else np.concatenate([np.zeros(pad), x, np.zeros(pad)])
    if name in RUSTLE and len(jumps(x)):
        y = sosfiltfilt(butter(2, RUSTLE[name], fs=sr, output="sos"), y)
    for cut in (3200, 2000, 1400):
        hits = jumps(y)
        if not len(hits):
            break
        low = sosfiltfilt(butter(2, cut, fs=sr, output="sos"), y)
        w = np.zeros(len(y))
        r = int(sr * 0.0016)
        hump = np.hanning(2 * r + 1) ** 0.5
        for h in hits:
            a, b = max(0, h - r), min(len(y), h + r + 1)
            w[a:b] = np.maximum(w[a:b], hump[a - h + r:b - h + r])
        y = y * (1 - w) + low * w
    y = y[pad:-pad]
    if not loop:
        # begins and ends in silence
        f = min(len(y) // 4, int(sr * 0.0012))
        y[:f] *= np.linspace(0, 1, f)
        f = min(len(y) // 4, int(sr * 0.004))
        y[-f:] *= np.linspace(1, 0, f)
    return y


def loud(x, sr):
    """Loudness of the parts one hears (not of the pauses), each 30 ms for itself."""
    n = max(1, int(sr * 0.03))
    e = np.array([np.mean(x[i:i + n] ** 2) for i in range(0, len(x), n)])
    return np.sqrt(np.mean(e[e >= e.max() * 0.05]))


def main():
    only = sys.argv[2:]
    for path in sorted(glob.glob(os.path.join(sys.argv[1], "*.wav"))):
        name = os.path.splitext(os.path.basename(path))[0]
        if only and name not in only:
            continue
        with wave.open(path) as w:
            p = w.getparams()
            raw = w.readframes(w.getnframes())
        if p.sampwidth != 2:
            print("left alone (not 16 bit):", name)
            continue
        x = np.frombuffer(raw, "<i2").reshape(-1, p.nchannels) / 32768.0
        had = sum(len(jumps(x[:, c])) for c in range(p.nchannels))
        if not had and ("_loop" in name or max(np.abs(x[:3]).max(), np.abs(x[-3:]).max()) < 0.003):
            continue
        y = x
        for again in range(3):
            y = np.stack([soft(y[:, c].astype(float), p.framerate, name) for c in range(p.nchannels)], axis=1)
            up = min(loud(x, p.framerate) / max(1e-6, loud(y, p.framerate)), max(np.abs(x).max(), 0.5) / max(1e-6, np.abs(y).max()))
            if up < 1.05:
                break
            y = y * up
        with wave.open(path, "wb") as w:
            w.setparams(p)
            w.writeframes((np.clip(y, -1, 1) * 32767).astype("<i2").tobytes())
        left = sum(len(jumps(y[:, c])) for c in range(p.nchannels))
        print("%-16s hard edges %4d -> %3d, peak %.2f -> %.2f" % (name, had, left, np.abs(x).max(), np.abs(y).max()))


main()
