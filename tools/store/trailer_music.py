#!/usr/bin/env python3
"""The trailer's music: "Take the Ride" by Bryan Teoh (FreePD.com, 2020), given to the public domain (CC0).
Played a little faster, like a record, so that a beat is exactly BEAT frames of the film; bars 25-32 and 41-116 are left
out at bar lines (the tune comes back to the same phrase there), so that it still ends where it ends. The drums come in on beat 32,
the second tune on beat 128.

    python3 tools/store/trailer_music.py "Take the Ride.mp3" ZENE.wav
"""
import subprocess
import sys
import wave

import numpy as np

RATE = 48000
FPS, BEAT = 30, 14
STEP, FIRST = 0.49587, 0.038                    # of the recording: one beat, and where the first one is (s)
PARTS = ((0, 24), (32, 40), (116, 128))         # bars, from and up to
TAIL = 3.6                                      # what rings on after the last one


def main():
    k = STEP / (BEAT / FPS)
    raw = subprocess.run(["ffmpeg", "-v", "error", "-i", sys.argv[1], "-af", "aresample=%d:resampler=soxr:precision=28,asetrate=%d,aresample=%d:resampler=soxr:precision=28"
                          % (RATE, round(RATE * k), RATE), "-ac", "2", "-f", "f32le", "-"], capture_output=True, check=True).stdout
    y = np.frombuffer(raw, np.float32).reshape(-1, 2)
    beat = BEAT / FPS * RATE

    def at(bar):
        return int(round(FIRST / k * RATE + bar * 4 * beat - 0.006 * RATE))          # a hair before the beat

    fade = int(0.012 * RATE)
    out = np.zeros((int((sum(b - a for a, b in PARTS) * 4 * beat) + TAIL * RATE), 2), np.float32)
    pos = -0.006 * RATE
    for i, (a, b) in enumerate(PARTS):
        last = i == len(PARTS) - 1
        seg = y[max(0, at(a)):at(b) + (int(TAIL * RATE) if last else fade)].copy()
        d = int(round(pos)) + max(0, -at(a))
        if i:
            seg[:fade] *= np.sin(np.linspace(0, np.pi / 2, fade))[:, None]
        if not last:
            seg[-fade:] *= np.cos(np.linspace(0, np.pi / 2, fade))[:, None]
        if d < 0:
            seg, d = seg[-d:], 0
        seg = seg[:len(out) - d]
        out[d:d + len(seg)] += seg
        pos += (b - a) * 4 * beat
    # it begins very quietly: a little less so, until the drums come in
    at8 = int(8 * 4 * beat)
    out[:at8] *= np.interp(np.arange(at8), [0, 0.5 * at8, at8 - 1], [1.55, 1.40, 1.0])[:, None].astype(np.float32)
    out /= max(1.0, float(np.abs(out).max()) / 0.98)
    with wave.open(sys.argv[2], "wb") as w:
        w.setnchannels(2)
        w.setsampwidth(2)
        w.setframerate(RATE)
        w.writeframes((out * 32767).astype("<i2").tobytes())
    print("%.4f times as fast, %.2f s" % (k, len(out) / RATE))


if __name__ == "__main__":
    main()
