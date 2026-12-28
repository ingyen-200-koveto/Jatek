#!/usr/bin/env python3
"""Composes and renders the music of Csigaszedő.

Every track is written note by note here, saved as MIDI, rendered with
FluidSynth and the FluidR3 GM soundfont (MIT license), then turned into a
seamless loop and encoded to Ogg Vorbis for Godot.

Needs: fluidsynth, fluid-soundfont-gm, vorbis-tools (oggenc), python3 with
numpy and mido.

    python3 tools/music.py            # writes assets/music/*.ogg
    python3 tools/music.py --mp3 DIR  # also writes MP3 previews into DIR
"""
import os
import random
import subprocess
import sys
import tempfile
import wave

import mido
import numpy as np

SF2 = "/usr/share/sounds/sf2/FluidR3_GM.sf2"
RATE = 44100
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "assets", "music")

NAMES = {"C": 0, "D": 2, "E": 4, "F": 5, "G": 7, "A": 9, "B": 11}


def n(name):
    """'F#5' -> MIDI note number (C4 = 60)."""
    pc = NAMES[name[0]]
    i = 1
    while i < len(name) and name[i] in "#b":
        pc += 1 if name[i] == "#" else -1
        i += 1
    return pc + 12 * (int(name[i:]) + 1)


CHORDS = {
    "": [0, 4, 7], "m": [0, 3, 7], "7": [0, 4, 7, 10], "m7": [0, 3, 7, 10],
    "maj7": [0, 4, 7, 11], "sus4": [0, 5, 7], "7sus": [0, 5, 7, 10], "6": [0, 4, 7, 9],
}


def chord(sym):
    """'Bm7' -> (root pitch class, pitch classes, bass pitch class). Slash chords: 'D/F#'."""
    bass = None
    if "/" in sym:
        sym, b = sym.split("/")
        bass = NAMES[b[0]] + (1 if "#" in b else -1 if "b" in b[1:] else 0)
    root = NAMES[sym[0]]
    rest = sym[1:]
    if rest[:1] in ("#", "b"):
        root += 1 if rest[0] == "#" else -1
        rest = rest[1:]
    root %= 12
    pcs = [(root + i) % 12 for i in CHORDS[rest]]
    return root, pcs, (root if bass is None else bass % 12)


def tones(pcs, lo, hi):
    return [p for p in range(lo, hi) if p % 12 in pcs]


def low_note(pc, lo):
    p = lo
    while p % 12 != pc:
        p += 1
    return p


class Song:
    def __init__(self, name, bpm, bars, swing=0.0, seed=1):
        self.name, self.bpm, self.bars, self.swing = name, bpm, bars, swing
        self.parts = {}
        self.rng = random.Random(seed)

    @property
    def seconds(self):
        return self.bars * 4 * 60.0 / self.bpm

    def part(self, key, ch, program, bank=0, vol=100, pan=64, reverb=60, chorus=0):
        self.parts[key] = {"ch": ch, "program": program, "bank": bank, "notes": [], "cc": [],
                           "init": [(7, vol), (10, pan), (91, reverb), (93, chorus), (11, 127)]}
        return key

    def note(self, key, beat, dur, pitch, vel, human=True):
        if human and beat > 0.01:
            beat += self.rng.uniform(-0.012, 0.012)
            vel += self.rng.randint(-5, 5)
        self.parts[key]["notes"].append((beat, dur, int(pitch), max(1, min(127, int(vel)))))

    def cc(self, key, beat, num, val):
        self.parts[key]["cc"].append((beat, num, int(max(0, min(127, val)))))

    def line(self, key, start_beat, seq, vel, transpose=0):
        """seq: list of (note name or None for rest, duration in beats)."""
        b = start_beat
        for name, d in seq:
            if name:
                off = 0.0
                if self.swing and abs((b % 1.0) - 0.5) < 1e-6:
                    off = self.swing
                self.note(key, b + off, d * 0.95, n(name) + transpose, vel + (6 if b % 1.0 == 0 else 0))
            b += d
        return b

    def write_midi(self, path):
        tpb = 480
        mid = mido.MidiFile(type=1, ticks_per_beat=tpb)
        meta = mido.MidiTrack()
        meta.append(mido.MetaMessage("set_tempo", tempo=mido.bpm2tempo(self.bpm), time=0))
        # an inaudible event a few seconds after the end, so FluidSynth renders the reverb tail
        tail_beats = int((self.bars * 4 + 7 * self.bpm / 60.0) * tpb)
        meta.append(mido.Message("control_change", channel=15, control=110, value=0, time=tail_beats))
        mid.tracks.append(meta)
        for key, p in self.parts.items():
            ev = []
            ch = p["ch"]
            if p["bank"] and ch != 9:  # channel 10 already plays from the drum bank
                ev.append((0, 0, mido.Message("control_change", channel=ch, control=0, value=p["bank"])))
            ev.append((0, 1, mido.Message("program_change", channel=ch, program=p["program"])))
            for num, val in p["init"]:
                ev.append((0, 2, mido.Message("control_change", channel=ch, control=num, value=val)))
            for beat, num, val in p["cc"]:
                ev.append((int(max(0, beat) * tpb), 3, mido.Message("control_change", channel=ch, control=num, value=val)))
            for beat, dur, pitch, vel in p["notes"]:
                t0 = int(max(0.0, beat) * tpb)
                t1 = max(t0 + 1, int((beat + dur) * tpb))
                ev.append((t0, 5, mido.Message("note_on", channel=ch, note=pitch, velocity=vel)))
                ev.append((t1, 4, mido.Message("note_off", channel=ch, note=pitch, velocity=0)))
            ev.sort(key=lambda e: (e[0], e[1]))
            tr = mido.MidiTrack()
            last = 0
            for t, _, msg in ev:
                tr.append(msg.copy(time=t - last))
                last = t
            mid.tracks.append(tr)
        mid.save(path)


# --- shared arrangement helpers ---------------------------------------------------------

def bar_chords(prog):
    """prog: list of bars; a bar is 'D' or 'Am7 D7' (two chords, two beats each)."""
    out = []
    for i, bar in enumerate(prog):
        syms = bar.split()
        span = 4.0 / len(syms)
        for j, s in enumerate(syms):
            out.append((i * 4 + j * span, span, s))
    return out


def harmony_below(pitch, sym, gap=3):
    _, pcs, _ = chord(sym)
    p = pitch - gap
    while p % 12 not in pcs:
        p -= 1
    return p


def chord_at(chords, beat):
    for b, span, s in chords:
        if b <= beat + 1e-6 < b + span:
            return s
    return chords[-1][2]



# --- 1. menu: "Esős éjszaka" (Rainy night) --------------------------------------------------
# A minor, a slow village tune on nylon guitar and clarinet, raindrops on the celesta.

MEL_A = [("E5", 1.5), ("D5", .5), ("C5", 1), ("B4", 1), ("A4", 2), ("C5", 1), ("E5", 1),
         ("F5", 1.5), ("E5", .5), ("D5", 1), ("F5", 1), ("E5", 3), ("C5", 1),
         ("E5", 1), ("G5", 1), ("E5", 1), ("C5", 1), ("D5", 1.5), ("B4", .5), ("G4", 2),
         ("A4", 1), ("C5", 1), ("B4", 1), ("A4", 1), ("G#4", 2), ("B4", 1), ("E5", 1)]
MEL_B = [("A5", 1.5), ("G5", .5), ("F5", 1), ("A5", 1), ("G5", 2), ("E5", 2),
         ("D5", 1), ("G5", 1), ("F5", 1), ("D5", 1), ("E5", 3), ("A4", 1),
         ("C5", 1), ("F5", 1), ("A5", 1), ("C6", 1), ("B5", 1.5), ("A5", .5), ("G5", 2),
         ("F5", 1), ("E5", 1), ("D5", 1), ("F5", 1), ("E5", 2), ("D5", 1), ("B4", 1)]


def menu_song():
    s = Song("menu", 76, 36, seed=21)
    gtr = s.part("gtr", 0, 24, vol=112, pan=54, reverb=70)
    clar = s.part("clar", 1, 71, vol=96, pan=72, reverb=85)
    vln = s.part("vln", 2, 40, vol=82, pan=40, reverb=95)
    acc = s.part("acc", 3, 21, vol=60, pan=64, reverb=80)
    bass = s.part("bass", 4, 32, vol=92, pan=60, reverb=50)
    strings = s.part("str", 5, 49, vol=62, pan=64, reverb=100, chorus=30)
    cel = s.part("cel", 6, 8, vol=80, pan=90, reverb=110)
    A = ["Am", "Am", "Dm", "Am", "C", "G", "Am", "E7"]
    B = ["F", "C", "G", "Am", "F", "C", "Dm", "E7"]
    prog = ["Am", "Am", "Dm", "E7"] + A + A + B + A
    chords = bar_chords(prog)
    for b, span, sym in chords:
        root, pcs, bass_pc = chord(sym)
        lo = low_note(bass_pc, 40)
        t = tones(pcs, low_note(root, 52), 72)
        # travis-style picking: bass on 1 and 3, the chord tones rolling above
        pat = [0, 2, 1, 2, 0, 2, 1, 3]
        for k in range(8):
            if k in (0, 4):
                s.note(gtr, b + k * 0.5, 0.9, lo if k == 0 else lo + 7, 62)
            p = t[min(pat[k], len(t) - 1)]
            s.note(gtr, b + k * 0.5 + 0.02, 0.8, p, 48 - (4 if k % 2 else 0))
        if b >= 16:
            s.note(bass, b, 1.8, low_note(bass_pc, 28), 70)
            s.note(bass, b + 2, 1.8, low_note(bass_pc, 28) + 7, 60)
        if 80 <= b < 112:
            for p in tones(pcs, 57, 69):
                s.note(acc, b, span, p, 46, human=False)
        if b >= 48:
            for p in tones(pcs, 55, 67):
                s.note(strings, b, span, p, 40 if b < 112 else 46, human=False)
    s.line(clar, 16, MEL_A, 74)
    s.line(clar, 48, MEL_A, 70)
    # the violin answers an octave up the second time round
    s.line(vln, 48, [(None, 2)] + [(p, d) for p, d in MEL_A[:-1]] , 46, transpose=0)
    s.line(vln, 80, MEL_B, 72)
    s.line(clar, 80, MEL_B, 50, transpose=-12)
    s.line(clar, 112, MEL_A, 76)
    # raindrops: a few high celesta notes from the chord, here and there
    for b, span, sym in chords:
        _, pcs, _ = chord(sym)
        hi = tones(pcs, 84, 97)
        for k in range(2):
            if s.rng.random() < 0.55:
                s.note(cel, b + s.rng.choice([0.5, 1.25, 2.5, 3.25, 3.75]), 0.6, s.rng.choice(hi), s.rng.randint(26, 42))
    return s


# --- 2. on the field: "Csigalassú" (Snail-slow) ----------------------------------------------
# D dorian, a sneaky, careful-steps tune: pizzicato, bassoon, clarinet and brushes.

N_A = [("D5", .5), ("F5", .5), ("A5", 1), ("G5", .5), ("F5", .5), ("D5", 1),
       ("B4", .5), ("D5", .5), ("G5", 1), ("F5", .5), ("E5", .5), ("D5", 1),
       ("D5", .5), ("F5", .5), ("A5", .5), ("C6", .5), ("B5", 1), ("A5", 1),
       ("G5", 2), (None, 1), ("D5", 1),
       ("C5", .5), ("F5", .5), ("A5", 1), ("G5", .5), ("F5", .5), ("E5", 1),
       ("E5", 1), ("G5", 1), ("C6", 1), ("B5", .5), ("A5", .5),
       ("Bb5", 1), ("A5", .5), ("G5", .5), ("F5", 1), ("D5", 1),
       ("C#5", 1), ("E5", 1), ("A5", 1), ("G5", 1)]
N_B = [("D5", 1.5), ("F5", .5), ("Bb5", 2), ("A5", 1.5), ("G5", .5), ("F5", 2),
       ("G5", 1), ("Bb5", 1), ("A5", 1), ("G5", 1), ("F5", 3), ("D5", 1),
       ("D5", 1), ("F5", 1), ("Bb5", 1), ("D6", 1), ("C6", 1.5), ("Bb5", .5), ("G5", 2),
       ("A5", 1), ("F5", 1), ("E5", 1), ("D5", 1), ("E5", 2), ("C#5", 2)]


def night_song():
    s = Song("night", 92, 40, swing=0.08, seed=33)
    pizz = s.part("pizz", 0, 45, vol=104, pan=44, reverb=60)
    bsn = s.part("bsn", 1, 70, vol=96, pan=60, reverb=55)
    clar = s.part("clar", 2, 71, vol=96, pan=74, reverb=75)
    mar = s.part("mar", 3, 12, vol=90, pan=84, reverb=70)
    gtr = s.part("gtr", 4, 24, vol=84, pan=30, reverb=60)
    drums = s.part("drums", 9, 40, bank=128, vol=88, pan=64, reverb=50)
    A = ["Dm7", "G", "Dm7", "G", "F", "C", "Gm7", "A7"]
    B = ["Bb", "F", "Gm7", "Dm", "Bb", "C", "Dm", "A7"]
    prog = ["Dm7", "G", "Dm7", "G"] + A + A + B + A + ["Dm7", "G", "Dm7", "A7"]
    chords = bar_chords(prog)
    for b, span, sym in chords:
        root, pcs, bass_pc = chord(sym)
        lo = low_note(bass_pc, 36)
        # the bassoon tiptoes: root, fifth, a step up, back
        steps = [lo, lo + 7, lo + 12 if (b // 4) % 2 else lo + 10, lo + 7]
        for k in range(4):
            s.note(bsn, b + k, 0.45, steps[k], 66 if k % 2 == 0 else 56)
        # pizzicato stabs on the off-beats
        v = tones(pcs, 60, 72)[:3]
        for k in (0.5, 1.5, 2.5, 3.5):
            for p in v:
                s.note(pizz, b + k, 0.25, p, 50)
        if 16 <= b < 144:
            for k in range(4):
                s.note(gtr, b + k + 0.02, 0.4, tones(pcs, 55, 67)[k % 3], 40)
    s.line(clar, 16, N_A, 74)
    s.line(mar, 48, N_A, 66)
    s.line(clar, 80, N_B, 72)
    s.line(mar, 80, [(None, 1)] + N_B[:-1], 46, transpose=12)
    s.line(clar, 112, N_A, 76)
    s.line(mar, 112, N_A, 50, transpose=-12)
    # brushes: soft kick, swished snare, now and then a guiro croak like a frog
    for bar in range(40):
        b = bar * 4
        s.note(drums, b, 0.3, 36, 54)
        s.note(drums, b + 2, 0.3, 36, 46)
        for k in (1, 3):
            s.note(drums, b + k, 0.3, 38, 40)
        for k in range(8):
            s.note(drums, b + k * 0.5, 0.2, 42, 22 + (8 if k % 2 == 0 else 0))
        if bar % 4 == 3:
            s.note(drums, b + 3.5, 0.3, 73, 50)
            s.note(drums, b + 3.75, 0.5, 74, 44)
    return s


# --- 3. at the buyer's: "Felvásárló" (The buyer) ---------------------------------------------
# A minor, a quick csárdás-style tune: violin, dulcimer, accordion oom-pah.

S_A = [("A4", .5), ("B4", .5), ("C5", .5), ("D5", .5), ("E5", 1), ("E5", 1),
       ("F5", .5), ("E5", .5), ("D#5", .5), ("E5", .5), ("B4", 2),
       ("C5", .5), ("B4", .5), ("A4", .5), ("C5", .5), ("E5", 1), ("A5", 1),
       ("G#5", 1), ("B5", .5), ("A5", .5), ("G#5", 1), ("E5", 1),
       ("A5", .5), ("G#5", .5), ("A5", .5), ("B5", .5), ("C6", 1), ("A5", 1),
       ("D6", .5), ("C6", .5), ("B5", .5), ("A5", .5), ("F5", 1), ("D5", 1),
       ("E5", .5), ("F5", .5), ("G#5", .5), ("B5", .5), ("D6", 1), ("B5", 1),
       ("A5", 2), (None, 1), ("E5", 1)]
S_B = [("E5", 1), ("G5", 1), ("C6", 1.5), ("B5", .5), ("D6", 1), ("B5", 1), ("G5", 2),
       ("C6", .5), ("B5", .5), ("A5", .5), ("G5", .5), ("E5", 1), ("G5", 1),
       ("F5", 1), ("D5", 1), ("B4", 2),
       ("A5", 1), ("C6", 1), ("F6", 1.5), ("E6", .5), ("E6", 1), ("D6", .5), ("C6", .5), ("G5", 2),
       ("G#5", .5), ("A5", .5), ("B5", .5), ("D6", .5), ("C6", 1), ("B5", 1), ("A5", 3), (None, 1)]


def shop_song(name="shop"):
    s = Song(name, 128, 32, seed=44)
    vln = s.part("vln", 0, 40, vol=104, pan=70, reverb=60)
    dul = s.part("dul", 1, 15, vol=96, pan=40, reverb=60)
    acc = s.part("acc", 2, 21, vol=82, pan=58, reverb=55)
    bass = s.part("bass", 3, 32, vol=100, pan=64, reverb=40)
    clar = s.part("clar", 4, 71, vol=84, pan=84, reverb=60)
    A = ["Am", "E7", "Am", "E7", "Am", "Dm", "E7", "Am"]
    B = ["C", "G7", "C", "G7", "F", "C", "E7", "Am"]
    prog = A + A + B + A
    chords = bar_chords(prog)
    for b, span, sym in chords:
        root, pcs, bass_pc = chord(sym)
        lo = low_note(bass_pc, 33)
        s.note(bass, b, 0.8, lo, 78)
        s.note(bass, b + 2, 0.8, lo + 7, 70)
        v = tones(pcs, 57, 69)[:3]
        for k in (1, 3):
            for p in v:
                s.note(acc, b + k, 0.5, p, 58)
        for k in (0.5, 1.5, 2.5, 3.5):
            for p in v:
                s.note(acc, b + k, 0.3, p, 44)
        # the dulcimer rolls the chord in eighths
        t = tones(pcs, 64, 84)
        for k in range(8):
            s.note(dul, b + k * 0.5, 0.45, t[(k * 2) % len(t)], 46 if k % 2 else 56)
    s.line(vln, 0, S_A, 80)
    s.line(vln, 32, S_A, 84)
    s.line(clar, 32, S_A, 56, transpose=-12)
    s.line(vln, 64, S_B, 82)
    s.line(dul, 64, S_B, 50, transpose=12)
    s.line(vln, 96, S_A, 88)
    s.line(clar, 96, S_A, 60, transpose=-12)
    return s


def levelup_song():
    s = Song("levelup", 126, 2, seed=3)
    vln = s.part("vln", 0, 40, vol=110, pan=70, reverb=80)
    dul = s.part("dul", 1, 15, vol=104, pan=44, reverb=80)
    acc = s.part("acc", 2, 21, vol=90, pan=60, reverb=80)
    for k, p in enumerate(["A4", "C5", "E5", "A5"]):
        s.note(dul, k * 0.25, 1.0, n(p), 84, human=False)
    for k, p in enumerate(["E5", "G#5", "B5"]):
        s.note(vln, 1.0 + k * 0.25, 0.3, n(p), 84, human=False)
    s.note(vln, 1.75, 2.2, n("A5"), 96, human=False)
    for p in ["A3", "C#4", "E4", "A4"]:
        s.note(acc, 1.75, 2.2, n(p), 70, human=False)
    return s


def goal_song():
    s = Song("goal", 120, 2, seed=4)
    dul = s.part("dul", 0, 15, vol=104, pan=50, reverb=80)
    vln = s.part("vln", 1, 40, vol=104, pan=70, reverb=80)
    acc = s.part("acc", 2, 21, vol=90, pan=60, reverb=80)
    for k, p in enumerate(["C5", "E5", "G5", "C6", "E6"]):
        s.note(dul, k * 0.18, 0.8, n(p), 80, human=False)
    s.note(vln, 1.0, 0.45, n("G5"), 88, human=False)
    s.note(vln, 1.5, 2.2, n("C6"), 96, human=False)
    for p in ["C4", "E4", "G4", "C5"]:
        s.note(acc, 1.5, 2.2, n(p), 72, human=False)
    return s


def sold_song():
    s = Song("sold", 132, 1, seed=5)
    dul = s.part("dul", 0, 15, vol=100, pan=50, reverb=70)
    acc = s.part("acc", 1, 21, vol=84, pan=60, reverb=70)
    s.note(dul, 0, 0.4, n("E5"), 80, human=False)
    s.note(dul, 0.5, 1.2, n("A5"), 86, human=False)
    for p in ["A3", "C4", "E4"]:
        s.note(acc, 0.5, 1.0, n(p), 62, human=False)
    return s


# --- the festival: "Csigapolka" --------------------------------------------------------------
# The rainy night's tune once more, but in A major and played by the village band: two trumpets, a
# clarinet, an accordion, a tuba and a drum. Goes round and round, on the stage and in the end.

F_A = [("E5", 1), ("E5", .5), ("D5", .5), ("C#5", 1), ("B4", 1), ("A4", 1), ("A4", .5), ("B4", .5), ("C#5", 1), ("E5", 1),
       ("F#5", 1), ("F#5", .5), ("E5", .5), ("D5", 1), ("F#5", 1), ("E5", 2), (None, 1), ("C#5", 1),
       ("E5", 1), ("A5", 1), ("E5", .5), ("D5", .5), ("C#5", 1), ("D5", 1), ("D5", .5), ("B4", .5), ("G#4", 1), ("E4", 1),
       ("A4", .5), ("B4", .5), ("C#5", 1), ("B4", .5), ("C#5", .5), ("A4", 1), ("B4", 1), ("G#4", 1), ("A4", 1), (None, 1)]
F_B = [("F#5", 1), ("F#5", .5), ("E5", .5), ("D5", 1), ("F#5", 1), ("E5", 2), ("C#5", 1), (None, 1),
       ("B4", 1), ("E5", 1), ("D5", .5), ("C#5", .5), ("B4", 1), ("C#5", 2.5), ("B4", .5), ("A4", .5), ("G#4", .5),
       ("A4", 1), ("D5", 1), ("F#5", 1), ("A5", 1), ("G#5", 1), ("G#5", .5), ("F#5", .5), ("E5", 2),
       ("D5", 1), ("C#5", .5), ("D5", .5), ("B4", 1), ("D5", 1), ("E5", 1), ("D5", .5), ("C#5", .5), ("B4", 1), ("G#4", 1)]


def fest_song():
    s = Song("fesztival", 124, 16, seed=8)
    tr1 = s.part("tr1", 0, 56, vol=100, pan=54, reverb=70)
    tr2 = s.part("tr2", 1, 56, vol=80, pan=44, reverb=70)
    clar = s.part("clar", 2, 71, vol=92, pan=82, reverb=70)
    acc = s.part("acc", 3, 21, vol=78, pan=72, reverb=60)
    tuba = s.part("tuba", 4, 58, vol=112, pan=60, reverb=50)
    dr = s.part("dr", 9, 0, vol=96, pan=64, reverb=50)
    prog = ["A", "A", "D", "A", "A", "E7", "A", "E7 A", "D", "A", "E7", "F#m", "D", "A", "Bm", "E7"]
    chords = bar_chords(prog)
    for b, span, sym in chords:
        root, pcs, bass_pc = chord(sym)
        lo = low_note(bass_pc, 33)
        for k in range(int(span / 2)):
            s.note(tuba, b + k * 2, 0.8, lo if k == 0 else lo + (7 if lo < 38 else -5), 92)
        for k in range(int(span)):
            if k % 2 == 1:
                for p in tones(pcs, 57, 70):
                    s.note(acc, b + k, 0.42, p, 66)
                s.note(acc, b + k + 0.5, 0.3, tones(pcs, 64, 76)[0], 46)
    b = s.line(tr1, 0, F_A, 88)
    s.line(tr1, b, F_B, 84)
    for start, mel in ((0, F_A), (32, F_B)):
        at = start
        for name, d in mel:
            if name:
                s.note(tr2, at, d * 0.9, harmony_below(n(name), chord_at(chords, at)), 70)
            at += d
    # the clarinet runs about over the top: in the first half it answers, in the second it never stops
    for b, span, sym in chords:
        _, pcs, _ = chord(sym)
        t = tones(pcs, 73, 90)
        if b < 32:
            if int(b / 4) % 4 == 3:
                for k in range(int(span * 2)):
                    s.note(clar, b + k * 0.5, 0.4, t[[0, 1, 2, 3, 2, 1, 2, 1][k % 8] % len(t)], 74)
        else:
            for k in range(int(span * 2)):
                s.note(clar, b + k * 0.5, 0.36, t[[0, 2, 1, 2, 3, 2, 1, 2][k % 8] % len(t)], 62 + (8 if k % 2 == 0 else 0))
    for bar in range(16):
        for k in range(4):
            s.note(dr, bar * 4 + k, 0.2, 36 if k % 2 == 0 else 38, 88 if k % 2 == 0 else 70)
            s.note(dr, bar * 4 + k + 0.5, 0.1, 42, 48)
        if bar % 8 == 0:
            s.note(dr, bar * 4, 1.0, 49, 84)
        if bar % 8 == 7:
            for k in range(8):
                s.note(dr, bar * 4 + 2 + k * 0.25, 0.1, 38, 52 + k * 6)
    return s


# --- rendering ------------------------------------------------------------------------------

def render(song, loop, tmp):
    mid = os.path.join(tmp, song.name + ".mid")
    wav = os.path.join(tmp, song.name + ".wav")
    song.write_midi(mid)
    subprocess.run(["fluidsynth", "-ni", "-q", "-g", "0.6", "-r", str(RATE),
                    "-o", "synth.reverb.room-size=0.82", "-o", "synth.reverb.damp=0.35",
                    "-o", "synth.reverb.width=1.0", "-o", "synth.reverb.level=0.8",
                    "-o", "synth.chorus.level=1.2",
                    "-F", wav, SF2, mid], check=True, stdout=subprocess.DEVNULL)
    with wave.open(wav) as w:
        ch = w.getnchannels()
        data = np.frombuffer(w.readframes(w.getnframes()), dtype=np.int16).astype(np.float32) / 32768.0
    data = data.reshape(-1, ch)
    length = int(round(song.seconds * RATE))
    if loop:
        # fold everything that rings past the loop point back onto the start
        if data.shape[0] < length:
            data = np.vstack([data, np.zeros((length - data.shape[0], ch), np.float32)])
        tail = data[length:]
        out = data[:length].copy()
        k = min(len(tail), length)
        out[:k] += tail[:k]
    else:
        # one-shot: keep the ring-out, trim silence, short fade
        out = data
        level = np.abs(out).max(axis=1)
        last = np.nonzero(level > 1e-4)[0]
        out = out[: (last[-1] + 1 if len(last) else len(out))]
        f = min(len(out), int(0.3 * RATE))
        out[-f:] *= np.linspace(1, 0, f)[:, None]
    # loudness: aim for an even level across tracks, never clip
    rms = float(np.sqrt(np.mean(out ** 2)))
    target = 0.11 if loop else 0.16
    out *= target / max(rms, 1e-6)
    peak = float(np.abs(out).max())
    if peak > 0.9:
        out *= 0.9 / peak
    return out


def save_ogg(audio, path, tmp):
    wav = os.path.join(tmp, "out.wav")
    pcm = (np.clip(audio, -1, 1) * 32767).astype(np.int16)
    with wave.open(wav, "wb") as w:
        w.setnchannels(audio.shape[1])
        w.setsampwidth(2)
        w.setframerate(RATE)
        w.writeframes(pcm.tobytes())
    subprocess.run(["oggenc", "-Q", "-q", "5", "-o", path, wav], check=True)
    return wav


def main():
    mp3_dir = None
    if "--mp3" in sys.argv:
        mp3_dir = sys.argv[sys.argv.index("--mp3") + 1]
        os.makedirs(mp3_dir, exist_ok=True)
    os.makedirs(OUT, exist_ok=True)
    songs = [(menu_song(), True), (night_song(), True), (shop_song(), True), (fest_song(), True),
             (levelup_song(), False), (goal_song(), False), (sold_song(), False)]
    with tempfile.TemporaryDirectory() as tmp:
        for song, loop in songs:
            audio = render(song, loop, tmp)
            dest = os.path.join(OUT if loop else os.path.join(ROOT, "assets", "sounds"), song.name + ".ogg")
            wav = save_ogg(audio, dest, tmp)
            print(f"{song.name}: {len(audio) / RATE:.1f}s peak={np.abs(audio).max():.2f} -> {os.path.relpath(dest, ROOT)}")
            if mp3_dir:
                reps = 2 if loop else 1
                full = np.vstack([audio] * reps)
                if loop:
                    f = int(3 * RATE)
                    full[-f:] *= np.linspace(1, 0, f)[:, None]
                pcm = (np.clip(full, -1, 1) * 32767).astype(np.int16)
                with wave.open(wav, "wb") as w:
                    w.setnchannels(full.shape[1])
                    w.setsampwidth(2)
                    w.setframerate(RATE)
                    w.writeframes(pcm.tobytes())
                subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", wav, "-b:a", "192k",
                                os.path.join(mp3_dir, song.name + ".mp3")], check=True)


def radio(audio):
    """Mono and band-limited: the buyer's pocket radio. (No crackle on it: through headphones that sounds as if
    the headphones were broken.)"""
    x = audio.mean(axis=1)
    whole = len(x)
    x = np.concatenate([x[-RATE:], x])           # (the filters have settled by the time the loop begins)
    # crude band-pass: subtract a heavy low-pass, then soften the top
    def onepole(sig, a):
        y = np.empty_like(sig); s = 0.0
        for i, v in enumerate(sig):
            s += a * (v - s); y[i] = s
        return y
    x = x - onepole(x, 0.04)
    x = onepole(x, 0.35)
    x = np.tanh(x * 3.0) / 3.0
    x = x[-whole:]
    x *= 0.11 / max(float(np.sqrt(np.mean(x ** 2))), 1e-6)
    return np.stack([x, x], axis=1).astype(np.float32)


def make_fest():
    with tempfile.TemporaryDirectory() as tmp:
        audio = render(fest_song(), True, tmp)
        save_ogg(audio, os.path.join(OUT, "fesztival.ogg"), tmp)
        print(f"fesztival: {len(audio) / RATE:.1f}s")


def make_radio():
    with tempfile.TemporaryDirectory() as tmp:
        audio = render(shop_song("radio"), True, tmp)
        save_ogg(radio(audio), os.path.join(OUT, "radio.ogg"), tmp)
        print("radio: done")


if __name__ == "__main__":
    if "--radio" in sys.argv:
        make_radio()
        sys.exit(0)
    if "--fest" in sys.argv:
        make_fest()
        sys.exit(0)
    main()
