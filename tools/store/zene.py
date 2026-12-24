#!/usr/bin/env python3
"""The trailer's music: the buyer's csárdás, slow at first, then quick, then the festival's band.
Written note by note on the bars the picture is cut to (see SHOTS in trailer.py).

    python3 tools/store/zene.py out.wav
"""
import os
import sys
import tempfile
import wave

import numpy as np

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
import music as M                                                    # noqa: E402
from music import Song, n, chord, tones, low_note, bar_chords, chord_at, harmony_below  # noqa: E402

RATE = M.RATE
# section -> (starts at, beats a minute, bars)
PARTS = {"szem": (0.0, 100, 7 / 4), "lassu": (4.2, 120, 8), "friss": (20.2, 144, 14), "unnep": (20.2 + 14 * 4 * 60 / 144, 144, 8)}
LONG = 58.54


def band(s, drums=True):
    p = {}
    p["vln"] = s.part("vln", 0, 40, vol=108, pan=72, reverb=62)
    p["vl2"] = s.part("vl2", 1, 40, vol=84, pan=56, reverb=66)
    p["dul"] = s.part("dul", 2, 15, vol=100, pan=38, reverb=58)
    p["acc"] = s.part("acc", 3, 21, vol=80, pan=60, reverb=55)
    p["bass"] = s.part("bass", 4, 32, vol=112, pan=64, reverb=34)
    p["clar"] = s.part("clar", 5, 71, vol=92, pan=86, reverb=60)
    p["bsn"] = s.part("bsn", 6, 70, vol=104, pan=50, reverb=50)
    p["pizz"] = s.part("pizz", 7, 45, vol=108, pan=44, reverb=60)
    if drums:
        p["dr"] = s.part("dr", 9, 0, vol=96, pan=64, reverb=44)
    return p


def oompah(s, chords, p, a, b, strong=1.0, dul=True, kit=True):
    """Bass on one and three, the accordion between them, the dulcimer rolling over it, a drum under it."""
    for at, span, sym in chords:
        if not a <= at < b:
            continue
        root, pcs, bass_pc = chord(sym)
        lo = low_note(bass_pc, 33)
        v = tones(pcs, 57, 69)[:3]
        for k in range(int(span)):
            if k % 2 == 0:
                s.note(p["bass"], at + k, 0.8, lo if k % 4 == 0 else lo + (7 if lo < 40 else -5), 88 * strong)
            else:
                for q in v:
                    s.note(p["acc"], at + k, 0.42, q, 70 * strong)
            for q in v:
                s.note(p["acc"], at + k + 0.5, 0.26, q, 50 * strong)
        if dul:
            t = tones(pcs, 64, 84)
            for k in range(int(span * 2)):
                s.note(p["dul"], at + k * 0.5, 0.45, t[(k * 2) % len(t)], (64 if k % 2 == 0 else 50) * strong)
        if kit:
            for k in range(int(span)):
                s.note(p["dr"], at + k, 0.2, 36 if k % 2 == 0 else 38, (92 if k % 2 == 0 else 62) * strong)
                s.note(p["dr"], at + k + 0.5, 0.1, 42, 46 * strong)


def szem():
    """Rain, somebody tiptoes nearer, and a run up into the tune. Seven beats."""
    s = Song("szem", 100, 7 / 4, seed=3)
    low = s.part("low", 0, 48, vol=84, pan=64, reverb=100)
    trem = s.part("trem", 1, 44, vol=70, pan=70, reverb=95)
    cel = s.part("cel", 2, 8, vol=92, pan=92, reverb=110)
    pizz = s.part("pizz", 3, 45, vol=112, pan=46, reverb=70)
    bsn = s.part("bsn", 4, 70, vol=96, pan=56, reverb=60)
    clar = s.part("clar", 5, 71, vol=100, pan=78, reverb=80)
    vln = s.part("vln", 6, 40, vol=112, pan=70, reverb=66)
    dr = s.part("dr", 9, 0, vol=100, pan=64, reverb=60)
    for q in ("A2", "E3"):
        s.note(low, 0.0, 6.0, n(q), 54, human=False)
    for q in ("A3", "C4"):
        s.note(trem, 0.5, 5.4, n(q), 46, human=False)
    for b, v in ((0, 40), (2, 62), (4, 88), (5.6, 112), (6.0, 30)):
        s.cc(trem, b, 11, v)
    for b, q, v in ((0.25, "E6", 50), (0.75, "C6", 40), (1.5, "A6", 44), (2.25, "B5", 38), (2.9, "E6", 34), (4.6, "C7", 40), (5.1, "A6", 34)):
        s.note(cel, b, 0.7, n(q), v)
    # boots, one after the other
    for b, q in ((0.0, "A2"), (0.75, "E2"), (1.5, "A2"), (2.25, "E2")):
        s.note(bsn, b, 0.3, n(q), 74)
        s.note(pizz, b, 0.3, n(q) + 12, 78)
    # what is that? oh!
    s.line(clar, 3.25, [("E5", .25), ("G#5", .25), ("B5", 1.0)], 78)
    s.note(pizz, 4.0, 0.3, n("E3"), 84)
    s.line(clar, 5.0, [("C6", .25), ("B5", .25), ("A5", .5)], 70)
    for k, q in enumerate(("E4", "F#4", "G#4", "B4", "E5", "D5", "C5", "B4")):
        s.note(vln, 6.0 + k * 0.125, 0.12, n(q), 74 + k * 5, human=False)
    for k in range(4):
        s.note(dr, 6.0 + k * 0.25, 0.1, 38, 46 + k * 16, human=False)
    return s


def lassu():
    """Eight bars, the buyer's tune: picking (3), out of the gate (2), a fall in the mud (1), on the scale (2)."""
    s = Song("lassu", 120, 8, seed=11)
    p = band(s)
    chords = bar_chords(["Am", "E7", "Am", "E7", "Am", "Dm", "E7", "Am"])
    oompah(s, chords, p, 0, 20)
    oompah(s, chords, p, 24, 32, 1.05)
    s.note(p["dr"], 0, 1.0, 49, 84)
    mel = M.S_A
    b = 0.0
    for name, d in mel:
        if name and not 20 <= b < 24:
            s.note(p["vln"], b, d * 0.95, n(name), 92 + (6 if b % 1.0 == 0 else 0))
            if b >= 12:
                s.note(p["clar"], b, d * 0.9, n(name) - 12, 66)
            if b >= 24:
                s.note(p["vl2"], b, d * 0.9, harmony_below(n(name), chord_at(chords, b)), 66)
        b += d
    # the last bar runs up to the quick part instead of resting
    for k, q in enumerate(("E5", "F#5", "G#5", "B5")):
        s.note(p["vln"], 31.0 + k * 0.25, 0.22, n(q), 84 + k * 6, human=False)
        s.note(p["dr"], 31.0 + k * 0.25, 0.1, 38, 56 + k * 14, human=False)
    # bar 6: his feet fly out, down he goes, and he lies there on the third beat
    for k, q in enumerate(("D6", "C6", "B5", "A5")):
        s.note(p["vln"], 20 + k * 0.25, 0.22, n(q), 96)
        s.note(p["clar"], 20 + k * 0.25, 0.22, n(q) - 12, 74)
    oompah(s, bar_chords(["Am"] * 5 + ["Dm"])[5:], p, 20, 21, 1.0, dul=False, kit=False)
    for k in range(9):
        s.note(p["clar"], 21.0 + k * 0.11, 0.12, n("A5") - k * 2, 92 - k * 2, human=False)
        s.note(p["vln"], 21.0 + k * 0.11, 0.12, n("D6") - k * 2, 84 - k * 2, human=False)
    for q in ("D2", "A1"):
        s.note(p["bass"], 22.0, 0.7, n(q), 122, human=False)
        s.note(p["bsn"], 22.0, 0.6, n(q) + 12, 112, human=False)
    s.note(p["dr"], 22.0, 0.4, 36, 120, human=False)
    s.note(p["dr"], 22.0, 0.4, 41, 112, human=False)
    s.note(p["dr"], 22.0, 0.6, 55, 74, human=False)
    s.line(p["bsn"], 22.75, [("F3", .25), ("E3", .25), ("D3", .5)], 88)
    return s


def friss():
    """Fourteen quick bars: the shed (2), the rake (2), somebody creeps up (2), after it! (2), a hedgehog's
    supper (1), four places (4), the collection (1)."""
    s = Song("friss", 144, 14, seed=17)
    p = band(s)
    tr = s.part("tr", 8, 48, vol=84, pan=64, reverb=84)
    chords = bar_chords(["Am", "E7", "Am", "E7", "Am", "E7", "Am", "Dm", "E7", "C", "G7", "C", "G7", "E7"])
    oompah(s, chords, p, 0, 16)
    oompah(s, chords, p, 24, 32, 1.12)
    oompah(s, chords, p, 36, 52, 1.05)
    s.note(p["dr"], 0, 1.0, 49, 92)

    def tune(at, seq, vel, low=True, second=True):
        b = at
        for name, d in seq:
            if name:
                s.note(p["vln"], b, d * 0.92, n(name), vel + (6 if b % 1.0 == 0 else 0))
                if low:
                    s.note(p["clar"], b, d * 0.9, n(name) - 12, vel - 24)
                if second:
                    s.note(p["vl2"], b, d * 0.9, harmony_below(n(name), chord_at(chords, b)), vel - 22)
            b += d

    tune(0, M.S_A[:22], 96)                                 # four bars of it
    # five and six: on tiptoe; it stands right behind him, and has it on the third beat of the sixth
    for k, q in enumerate(("A2", "C3", "B2", "G#2", "A2", "B2")):
        s.note(p["bsn"], 16 + k, 0.35, n(q), 78 + k * 2)
        s.note(p["pizz"], 16 + k + 0.5, 0.3, n(q) + 24, 70 + k * 3)
        s.note(p["dr"], 16 + k + 0.5, 0.1, 76 if k % 2 else 77, 56)
    for q in ("A3", "E4"):
        s.note(tr, 16, 6.0, n(q), 50, human=False)
    for b, v in ((16, 36), (19, 66), (21.6, 116), (22.0, 60)):
        s.cc(tr, b, 11, v)
    for q in ("E3", "G#3", "D4", "E4"):
        s.note(p["acc"], 22, 0.5, n(q), 104, human=False)
        s.note(p["vl2"], 22, 0.5, n(q) + 12, 104, human=False)
    s.note(p["bass"], 22, 0.8, n("E2"), 116, human=False)
    s.note(p["dr"], 22, 1.0, 49, 108, human=False)
    s.note(p["dr"], 22, 0.3, 36, 116, human=False)
    for k in range(4):
        s.note(p["vln"], 23 + k * 0.25, 0.22, n(("E5", "F#5", "G#5", "B5")[k]), 86 + k * 7, human=False)
        s.note(p["dr"], 23 + k * 0.25, 0.1, 38, 60 + k * 16, human=False)
    # seven and eight: after it, in sixteenths
    run = ["A5", "B5", "C6", "B5", "A5", "G#5", "A5", "E5", "C6", "D6", "E6", "D6", "C6", "B5", "C6", "A5",
           "D6", "E6", "F6", "E6", "D6", "C6", "D6", "A5", "F6", "E6", "D6", "C6", "B5", "A5", "G#5", "F5"]
    for k, q in enumerate(run):
        s.note(p["vln"], 24 + k * 0.25, 0.23, n(q), 96 if k % 4 == 0 else 82)
        if k % 2 == 0:
            s.note(p["clar"], 24 + k * 0.25, 0.4, n(q) - 12, 74)
            s.note(p["vl2"], 24 + k * 0.25, 0.4, harmony_below(n(q), chord_at(chords, 24 + k * 0.25)), 74)
        s.note(p["dr"], 24 + k * 0.25, 0.08, 38, 58 if k % 4 == 0 else 34)
    # nine: munch, munch
    for k, q in enumerate(("E3", "B2", "G#2", "E2")):
        s.note(p["bsn"], 32 + k, 0.35, n(q), 96)
        s.note(p["pizz"], 32 + k + 0.5, 0.25, n("D5") - (k % 2) * 3, 80)
        s.note(p["dr"], 32 + k, 0.1, 77 if k % 2 else 76, 74)
    s.line(p["clar"], 34.5, [("G#5", .25), ("B5", .25), ("D6", .5), ("B5", .5)], 80)
    # ten to thirteen: the wide country
    tune(36, M.S_B[:14], 100)
    for at, span, sym in chords:
        if 36 <= at < 52:
            for q in tones(chord(sym)[1], 55, 70):
                s.note(tr, at, span * 0.98, q, 62, human=False)
    s.cc(tr, 35.9, 11, 104)
    s.note(p["dr"], 36, 1.0, 49, 96)
    # fourteen: up, up
    up = ["E5", "F#5", "G#5", "A5", "B5", "A5", "G#5", "F#5", "G#5", "A5", "B5", "C#6", "D6", "E6", "F#6", "G#6"]
    for k, q in enumerate(up):
        s.note(p["vln"], 52 + k * 0.25, 0.23, n(q), 78 + k * 2)
        s.note(p["clar"], 52 + k * 0.25, 0.22, n(q) - 12, 60 + k * 2)
        s.note(p["dr"], 52 + k * 0.25, 0.08, 38, 34 + k * 5)
    for q in ("E2",):
        for k in range(4):
            s.note(p["bass"], 52 + k, 0.8, n(q), 90 + k * 6)
    for q in ("E3", "G#3", "B3", "D4"):
        s.note(tr, 52, 3.9, n(q), 78, human=False)
        s.note(p["acc"], 52, 3.9, n(q), 58, human=False)
    return s


def unnep():
    """Eight bars of the festival's tune: the village lights up (3), the festival (3), the name of the game (2)."""
    s = Song("unnep", 144, 8, seed=23)
    p = band(s)
    t1 = s.part("t1", 8, 56, vol=106, pan=56, reverb=70)
    t2 = s.part("t2", 10, 56, vol=86, pan=44, reverb=70)
    tuba = s.part("tuba", 11, 58, vol=118, pan=60, reverb=46)
    bell = s.part("bell", 12, 14, vol=96, pan=70, reverb=110)
    gl = s.part("gl", 13, 9, vol=84, pan=88, reverb=100)
    chords = bar_chords(["A", "A", "D", "A", "A", "E7", "A", "E7 A"])
    # one after the other they join in: every lamp brings somebody
    b = 0.0
    for name, d in M.F_A:
        if name:
            q = n(name)
            low = harmony_below(q, chord_at(chords, b))
            if b < 12:
                s.note(p["clar"], b, d * 0.9, q, 84)
                if b >= 4:
                    s.note(p["vln"], b, d * 0.9, q + 12, 70)
                if b >= 8:
                    s.note(p["vl2"], b, d * 0.9, low + 12, 66)
            else:
                s.note(t1, b, d * 0.92, q, 98)
                s.note(t2, b, d * 0.9, low, 80)
                s.note(p["vln"], b, d * 0.9, q + 12, 84)
        b += d
    for at, span, sym in chords:
        root, pcs, bass_pc = chord(sym)
        lo = low_note(bass_pc, 33)
        v = tones(pcs, 57, 70)
        for k in range(int(span)):
            loud = 0.62 if at < 4 else 0.78 if at < 8 else 0.9 if at < 12 else 1.08
            if at + k >= 30:
                break
            if k % 2 == 0:
                s.note(tuba if at >= 8 else p["bass"], at + k, 0.8, lo if k == 0 else lo + (7 if lo < 38 else -5), 92 * loud)
            else:
                for q in v:
                    s.note(p["acc"], at + k, 0.42, q, 72 * loud)
            s.note(p["acc"], at + k + 0.5, 0.3, tones(pcs, 64, 76)[0], 50 * loud)
            if at >= 4:
                s.note(p["dr"], at + k, 0.2, 36 if k % 2 == 0 else 38, (92 if k % 2 == 0 else 72) * loud)
                s.note(p["dr"], at + k + 0.5, 0.1, 42, 50 * loud)
        if at >= 12 and at < 28:
            t = tones(pcs, 73, 90)
            for k in range(int(span * 2)):
                s.note(p["clar"], at + k * 0.5, 0.36, t[[0, 2, 1, 2, 3, 2, 1, 2][k % 8] % len(t)], 70)
            u = tones(pcs, 64, 84)
            for k in range(int(span * 4)):
                s.note(p["dul"], at + k * 0.25, 0.3, u[(k * 2) % len(u)], 62 if k % 4 == 0 else 46)
    # a light for every half bar: lamps, shop, the clock (it strikes), the stage
    for b, q in ((2, "E6"), (4, "A6"), (6, "C#7"), (8, "E7")):
        for k in range(3):
            s.note(gl, b + k * 0.11, 0.8, n(q) - (2 - k) * 4 + (0 if k < 2 else 0), 72 + k * 6, human=False)
    s.note(bell, 6, 3.0, n("A4"), 92, human=False)
    s.note(bell, 8, 3.0, n("A4"), 80, human=False)
    for k in range(8):
        s.note(p["dr"], 10 + k * 0.25, 0.08, 38, 44 + k * 9)
    s.note(p["dr"], 12, 1.0, 49, 108)
    s.note(p["dr"], 24, 1.0, 49, 100)
    # and the last word: a full stop on the third beat of the last bar
    for q in ("A1", "A2"):
        s.note(tuba, 30, 1.6, n(q), 116, human=False)
    for part, qs, v in ((t1, ("A4", "E5"), 112), (t2, ("C#5",), 100), (p["acc"], ("A3", "C#4", "E4", "A4"), 96), (p["vln"], ("A5",), 104), (p["vl2"], ("C#5", "E5"), 96), (p["dul"], ("A4", "C#5", "E5", "A5"), 98)):
        for q in qs:
            s.note(part, 30, 1.5, n(q), v, human=False)
    s.note(p["dr"], 30, 1.0, 49, 118, human=False)
    s.note(p["dr"], 30, 0.4, 36, 122, human=False)
    s.note(gl, 31.5, 1.6, n("A6"), 84, human=False)         # one drop falls off the title
    return s


def main():
    out = np.zeros((int(LONG * RATE) + RATE, 2), np.float32)
    with tempfile.TemporaryDirectory() as tmp:
        for name, make in (("szem", szem), ("lassu", lassu), ("friss", friss), ("unnep", unnep)):
            at, bpm, bars = PARTS[name]
            s = make()
            s.bars = int(np.ceil(bars))                     # (write_midi wants whole bars; the notes know where they end)
            level = {"szem": 0.085, "lassu": 0.135, "friss": 0.145, "unnep": 0.155}[name]
            mid = os.path.join(tmp, name + ".mid")
            wav = os.path.join(tmp, name + ".wav")
            s.write_midi(mid)
            M.subprocess.run(["fluidsynth", "-ni", "-q", "-g", "0.5", "-r", str(RATE), "-o", "synth.reverb.room-size=0.7", "-o", "synth.reverb.damp=0.4",
                              "-o", "synth.reverb.width=1.0", "-o", "synth.reverb.level=0.65", "-F", wav, M.SF2, mid], check=True, stdout=M.subprocess.DEVNULL)
            with wave.open(wav) as w:
                d = np.frombuffer(w.readframes(w.getnframes()), np.int16).astype(np.float32).reshape(-1, w.getnchannels()) / 32768
            k = int(bars * 4 * 60 / bpm * RATE)
            d = d * level / max(1e-6, float(np.sqrt(np.mean(d[:k] ** 2))))
            i = int(round(at * RATE))
            m = min(len(d), len(out) - i)
            tail = np.ones(m, np.float32)
            if name != "unnep":                             # what still rings when the next part begins makes room for it
                e = min(m, k + int(0.9 * RATE))
                tail[e:] = 0
                tail[k:e] = np.linspace(1, 0, e - k)
            out[i:i + m] += d[:m] * tail[:, None]
            print("%-6s from %6.2f s, %5.2f s long, peak %.2f" % (name, at, bars * 4 * 60 / bpm, np.abs(d[:k]).max()))
    peak = np.abs(out).max(1)
    # a soft limiter: nothing over 0.89
    win = int(0.004 * RATE)
    from numpy.lib.stride_tricks import sliding_window_view as sw
    env = sw(np.pad(peak, (win, win)), 2 * win + 1).max(1)
    g = np.minimum(1.0, 0.89 / np.maximum(env, 1e-6))
    ker = np.hanning(2 * win + 1)
    g = np.convolve(np.pad(g, win, mode="edge"), ker / ker.sum(), "valid")
    out *= g[:, None]
    f = int(0.5 * RATE)
    end = int((LONG + 0.4) * RATE)
    out[end - f:end] *= np.linspace(1, 0, f)[:, None]
    out = out[:end]
    with wave.open(sys.argv[1], "wb") as w:
        w.setnchannels(2)
        w.setsampwidth(2)
        w.setframerate(RATE)
        w.writeframes((np.clip(out, -1, 1) * 32767).astype(np.int16).tobytes())
    print("%s: %.2f s, peak %.2f, rms %.3f" % (sys.argv[1], len(out) / RATE, np.abs(out).max(), np.sqrt((out ** 2).mean())))


if __name__ == "__main__":
    main()
