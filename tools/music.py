#!/usr/bin/env python3
"""Composes and renders the game's music.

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


# --- 1. menu: "Csendes udvar" (Quiet courtyard) --------------------------------------------

def menu_song():
    s = Song("menu", 72, 36, seed=7)
    piano = s.part("piano", 0, 0, vol=110, pan=58, reverb=85)
    pad = s.part("pad", 1, 89, vol=70, pan=64, reverb=90, chorus=40)
    cel = s.part("cel", 2, 8, vol=108, pan=76, reverb=95)
    strings = s.part("str", 3, 49, vol=70, pan=64, reverb=95, chorus=30)
    bass = s.part("bass", 4, 43, vol=64, pan=60, reverb=70)
    flute = s.part("flute", 5, 73, vol=92, pan=78, reverb=90)
    choir = s.part("choir", 6, 52, vol=80, pan=64, reverb=110, chorus=30)
    glock = s.part("glock", 7, 9, vol=84, pan=44, reverb=100)
    harp = s.part("harp", 8, 46, vol=86, pan=40, reverb=95)

    A = ["D", "Bm7", "Gmaj7", "A", "D/F#", "G", "Em7", "A7"]
    B = ["Bm", "G", "D", "A", "Bm", "G", "Em7", "Asus4 A"]
    prog = ["D", "Gmaj7", "Bm7", "Asus4 A"] + A + A + B + A
    chords = bar_chords(prog)

    mel_a = [("A4", 1), ("D5", 1), ("F#5", 1.5), ("E5", .5), ("D5", 1), ("B4", 1), ("A4", 2),
             ("B4", 1), ("D5", 1), ("F#5", 1), ("A5", 1), ("G5", 1.5), ("F#5", .5), ("E5", 2),
             ("A4", 1), ("D5", 1), ("F#5", 1.5), ("A5", .5), ("B5", 1.5), ("A5", .5), ("G5", 1), ("D5", 1),
             ("E5", 1), ("F#5", 1), ("G5", 1), ("B5", 1)]
    end_a1 = [("A5", 2), ("G5", 1), ("E5", 1)]
    end_a2 = [("E5", 1), ("F#5", 1), ("G5", 1), ("D6", 1), ("C#6", 1.5), ("B5", .5), ("A5", 1), ("E5", 1)]
    end_a3 = [("A5", 2), ("E5", 1), ("C#5", 1)]
    mel_b = [("F#5", 1.5), ("E5", .5), ("D5", 1), ("C#5", 1), ("B4", 2), ("D5", 1), ("G5", 1),
             ("F#5", 1.5), ("E5", .5), ("F#5", 1), ("A5", 1), ("E5", 3), ("C#5", 1),
             ("D5", 1), ("F#5", 1), ("B5", 1.5), ("A5", .5), ("G5", 1), ("F#5", 1), ("D5", 1), ("B4", 1),
             ("E5", 1), ("G5", 1), ("B5", 1), ("A5", 1), ("A5", 2), ("G5", 1), ("E5", 1)]

    # piano: pedalled arpeggios all the way through
    for i, (b, span, sym) in enumerate(chords):
        root, pcs, bass_pc = chord(sym)
        lh = low_note(bass_pc, 38)
        section_vel = 44 if b < 16 else 40 if b < 80 else 36 if b < 112 else 42
        s.cc(piano, b + 0.02, 64, 127)
        s.cc(piano, b + span - 0.06, 64, 0)
        s.note(piano, b, span, lh, section_vel + 10)
        t = tones(pcs, low_note(root, 50), 72)
        idx = [0, 1, 2, 3, 4, 3, 2, 1]
        steps = int(span / 0.5)
        for k in range(steps):
            pitch = t[min(idx[k % 8], len(t) - 1)]
            s.note(piano, b + k * 0.5, 0.9, pitch, section_vel - (4 if k % 2 else 0))
    # soft warm pad from the start, strings from section A
    for b, span, sym in chords:
        _, pcs, bass_pc = chord(sym)
        voicing = tones(pcs, 55, 67)
        if b < 16:
            for p in voicing:
                s.note(pad, b, span, p, 34, human=False)
        else:
            vel = 42 if b < 48 else 54 if b < 80 else 64 if b < 112 else 50
            for p in tones(pcs, 57, 70):
                s.note(strings, b, span, p, vel, human=False)
            s.note(bass, b, span, low_note(bass_pc, 31), vel + 6, human=False)
    # string swells every bar
    for bar in range(4, 36):
        b = bar * 4
        s.cc(strings, b, 11, 92)
        s.cc(strings, b + 1.5, 11, 118)
        s.cc(strings, b + 3.6, 11, 100)
    # melodies
    s.line(cel, 16, mel_a + end_a1, 72)
    s.line(cel, 48, mel_a[:-4] + end_a2, 70)
    s.line(flute, 48, mel_a[:-4] + end_a2, 52, transpose=-12)
    s.line(flute, 80, mel_b, 70)
    s.line(cel, 112, mel_a + end_a3, 74)
    s.line(glock, 112, mel_a + end_a3, 56)
    for b, span, sym in chords:
        if 80 <= b < 112:
            _, pcs, _ = chord(sym)
            for p in tones(pcs, 60, 72)[:3]:
                s.note(choir, b, span, p, 50, human=False)
    # harp sweeps into each section
    for start, sym in ((14, "A"), (46, "A7"), (78, "A7"), (110, "Asus4")):
        _, pcs, _ = chord(sym)
        for k, p in enumerate(tones(pcs, 57, 88)):
            s.note(harp, start + 1.0 + k * 0.125, 1.5, p, 50 + k * 3)
    # a music-box like sparkle in the intro
    for b, p in ((2.0, "F#6"), (6.0, "D6"), (10.0, "B5"), (13.0, "C#6")):
        s.note(cel, b, 1.5, n(p), 40)
    return s


# --- 2. gameplay: "Fenyőfa-futam" (Pine run) --------------------------------------------

def play_song():
    s = Song("play", 100, 40, seed=11)
    pizz = s.part("pizz", 0, 45, vol=84, pan=50, reverb=55)
    bass = s.part("bass", 1, 32, vol=76, pan=64, reverb=30)
    glock = s.part("glock", 2, 9, vol=127, pan=78, reverb=70)
    flute = s.part("flute", 3, 73, vol=88, pan=88, reverb=70)
    clar = s.part("clar", 4, 71, vol=80, pan=44, reverb=65)
    strings = s.part("str", 5, 48, vol=70, pan=64, reverb=80, chorus=20)
    cel = s.part("cel", 6, 8, vol=92, pan=70, reverb=75)
    drums = s.part("drums", 9, 40, bank=128, vol=110, pan=64, reverb=40)

    A = ["G", "Em", "C", "D", "G", "Em", "Am7 D7", "G"]
    B = ["C", "D", "Bm", "Em", "C", "D", "Am7", "D7"]
    prog = ["G", "Em", "C", "D"] + A + A + B + A + ["C", "D", "C", "D7"]
    chords = bar_chords(prog)

    mel_a = [("B4", .5), ("D5", .5), ("G5", 1), ("F#5", .5), ("G5", .5), ("A5", 1),
             ("B5", 1.5), ("G5", .5), ("E5", 2),
             ("E5", .5), ("G5", .5), ("C6", 1), ("B5", .5), ("A5", .5), ("G5", 1),
             ("A5", 1.5), ("F#5", .5), ("D5", 2),
             ("B4", .5), ("D5", .5), ("G5", 1), ("F#5", .5), ("G5", .5), ("B5", 1),
             ("D6", 1.5), ("B5", .5), ("G5", 1), ("E5", 1),
             ("C6", 1), ("A5", 1), ("F#5", 1), ("A5", .5), ("F#5", .5)]
    end1 = [("G5", 3), (None, 1)]
    end3 = [("G5", 2), ("D5", 1), ("B4", 1)]
    mel_b = [("G4", 1), ("C5", 1), ("E5", 1.5), ("D5", .5),
             ("F#4", 1), ("A4", 1), ("D5", 2),
             ("D5", 1.5), ("C#5", .5), ("B4", 1), ("F#4", 1),
             ("G4", 1), ("B4", 1), ("E5", 2),
             ("E5", 1), ("G5", 1), ("E5", 1), ("C5", 1),
             ("D5", 1), ("F#5", 1), ("A5", 2),
             ("G5", 1), ("E5", 1), ("C5", 1), ("A4", 1),
             ("C5", 1), ("B4", .5), ("A4", .5), ("F#4", 2)]

    # pizzicato ostinato and walking-ish bass under everything
    for i, (b, span, sym) in enumerate(chords):
        root, pcs, bass_pc = chord(sym)
        t = tones(pcs, low_note(root, 50), 72)
        idx = [0, 2, 1, 3, 0, 2, 1, 3]
        quiet = 80 <= b < 112
        for k in range(int(span / 0.5)):
            pitch = t[min(idx[k % 8], len(t) - 1)]
            s.note(pizz, b + k * 0.5, 0.4, pitch, (58 if k % 2 == 0 else 46) - (8 if quiet else 0))
        r = low_note(bass_pc, 36)
        fifth = r + 7 if r + 7 < 52 else r - 5
        if span >= 4:
            s.note(bass, b, 1.6, r, 84)
            s.note(bass, b + 2, 1.2, fifth, 72)
            nxt = chords[(i + 1) % len(chords)]
            nr = low_note(chord(nxt[2])[2], 36)
            if (i + 1) % 2 == 0:
                s.note(bass, b + 3.5, 0.45, nr - 1 if nr - 1 >= 33 else nr + 1, 64)
        else:
            s.note(bass, b, 1.6, r, 84)
    # brush kit: kick, brush taps, hats, jingle bells, fills
    for bar in range(40):
        b = bar * 4
        jingle = 48 <= b < 80 or 112 <= b < 160
        s.note(drums, b, 0.5, 36, 70)
        s.note(drums, b + 2, 0.5, 36, 60)
        if bar % 2 == 1:
            s.note(drums, b + 2.5, 0.4, 36, 46)
        s.note(drums, b + 1, 0.5, 38, 62)
        s.note(drums, b + 3, 0.5, 38, 66)
        for k in range(8):
            s.note(drums, b + k * 0.5, 0.25, 42, 34 if k % 2 == 0 else 26)
            if jingle and k % 2 == 1:
                s.note(drums, b + k * 0.5, 0.3, 83, 52)
        if jingle and bar % 2 == 0:
            s.note(drums, b, 0.6, 83, 60)
        if bar in (11, 19, 27, 35, 39):
            for k in range(4):
                s.note(drums, b + 3 + k * 0.25, 0.2, 38, 46 + k * 9)
    # melodies
    s.line(glock, 16, mel_a + end1, 96)
    s.line(cel, 16, mel_a + end1, 64)
    s.line(glock, 48, mel_a + end1, 84)
    s.line(flute, 48, mel_a + end1, 70)
    s.line(clar, 80, mel_b, 76)
    s.line(flute, 112, mel_a + end3, 76)
    s.line(glock, 112, mel_a + end3, 80)
    # clarinet answers the flute a chord tone lower in the last A
    b = 112
    for name, d in mel_a + end3:
        if name:
            sym = chord_at(chords, b)
            s.note(clar, b, d * 0.95, harmony_below(n(name), sym), 56)
        b += d
    # a soft string bed in the second half
    for b, span, sym in chords:
        if 80 <= b < 144:
            _, pcs, _ = chord(sym)
            for p in tones(pcs, 55, 67):
                s.note(strings, b, span, p, 46 if b < 112 else 56, human=False)
    # celesta riff in the outro
    riff = [("G5", .5), ("C6", .5), ("E6", .5), ("C6", .5), ("A5", .5), ("D6", .5), ("F#6", .5), ("D6", .5)]
    s.line(cel, 144, riff, 58)
    s.line(cel, 152, riff[:4] + [("A5", .5), ("C6", .5), ("D6", 1)], 58)
    return s


# --- 3. shop: "Nap vége" (End of the day) ---------------------------------------------------

def shop_song():
    s = Song("shop", 84, 16, swing=0.16, seed=5)
    rhodes = s.part("rhodes", 0, 4, vol=66, pan=56, reverb=70, chorus=50)
    mbox = s.part("mbox", 1, 10, vol=120, pan=76, reverb=85)
    vib = s.part("vib", 2, 11, vol=127, pan=70, reverb=80)
    bass = s.part("bass", 3, 32, vol=80, pan=64, reverb=35)
    drums = s.part("drums", 9, 40, bank=128, vol=110, pan=64, reverb=45)

    prog = ["Fmaj7", "Em7 A7", "Dm7", "Gm7 C7", "Fmaj7", "Bbmaj7", "Gm7", "C7sus C7",
            "Fmaj7", "Em7 A7", "Dm7", "Gm7 C7", "Bbmaj7", "Am7 D7", "Bbmaj7", "Gm7 C7"]
    chords = bar_chords(prog)
    mel1 = [("C5", 1), ("F5", 1), ("A5", 1.5), ("G5", .5),
            ("E5", 2), ("C#5", 1), ("E5", 1),
            ("F5", 1), ("A5", 1), ("C6", 1.5), ("A5", .5),
            ("G5", 2), ("E5", 1), ("G5", 1),
            ("A5", 1.5), ("G5", .5), ("F5", 1), ("C5", 1),
            ("D5", 1), ("F5", 1), ("A5", 2),
            ("Bb5", 1), ("A5", 1), ("G5", 1), ("D5", 1),
            ("F5", 2), ("E5", 2)]
    mel2 = [("C5", 1), ("F5", 1), ("A5", 1.5), ("C6", .5),
            ("B5", 1), ("G5", 1), ("A5", 1), ("E5", 1),
            ("D6", 1.5), ("C6", .5), ("A5", 1), ("F5", 1),
            ("Bb5", 1), ("G5", 1), ("E5", 1), ("C5", 1),
            ("D5", 1), ("F5", 1), ("A5", 1.5), ("G5", .5),
            ("E5", 1), ("C5", 1), ("F#5", 1), ("A5", 1),
            ("G5", 1), ("F5", 1), ("D5", 2),
            ("Bb4", 1), ("D5", 1), ("E5", 1), ("G5", 1)]
    s.line(mbox, 0, mel1, 92)
    s.line(vib, 32, mel2, 92)
    s.line(mbox, 32, mel2, 40, transpose=12)
    for i, (b, span, sym) in enumerate(chords):
        root, pcs, bass_pc = chord(sym)
        v = tones(pcs, 53, 67)
        hits = [(0, 1.3), (1.5, 1.2), (3.0, 0.8)] if span >= 4 else [(0, 1.2), (1.5, 0.45)]
        for off, d in hits:
            bb = b + off + (s.swing if abs(off % 1 - 0.5) < 1e-6 else 0)
            for p in v:
                s.note(rhodes, bb, d, p, 50 if off == 0 else 42)
        r = low_note(bass_pc, 36)
        nxt = low_note(chord(chords[(i + 1) % len(chords)][2])[2], 36)
        approach = nxt - 1 if nxt - 1 >= 34 else nxt + 1
        if span >= 4:
            third = tones(pcs, r + 1, r + 12)[0]
            fifth = tones(pcs, r + 5, r + 12)
            walk = [r, third, fifth[0] if fifth else r + 7, approach]
        else:
            walk = [r, approach]
        for k, p in enumerate(walk):
            s.note(bass, b + k, 0.9, p, 80 if k == 0 else 70)
    for bar in range(16):
        b = bar * 4
        s.note(drums, b, 0.5, 36, 48)
        s.note(drums, b + 1, 0.5, 38, 44)
        s.note(drums, b + 3, 0.5, 38, 48)
        for k in range(8):
            off = k * 0.5 + (s.swing if k % 2 else 0)
            s.note(drums, b + off, 0.25, 42, 30 if k % 2 == 0 else 22)
    return s


# --- stingers ---------------------------------------------------------------------------------

def levelup_song():
    s = Song("levelup", 120, 2, seed=3)
    cel = s.part("cel", 0, 8, vol=110, pan=70, reverb=90)
    glock = s.part("glock", 1, 9, vol=96, pan=50, reverb=90)
    harp = s.part("harp", 2, 46, vol=100, pan=60, reverb=90)
    strings = s.part("str", 3, 48, vol=90, pan=64, reverb=100)
    for k, p in enumerate(["G5", "B5", "D6", "G6"]):
        s.note(cel, k * 0.25, 1.2, n(p), 84, human=False)
        s.note(glock, k * 0.25, 1.0, n(p), 66, human=False)
    for k, p in enumerate(tones([7, 11, 2], 55, 84)):
        s.note(harp, k * 0.08, 1.6, p, 60 + k * 2, human=False)
    for p in ["G4", "B4", "D5", "G5"]:
        s.note(strings, 1.0, 2.6, n(p), 66, human=False)
    s.note(glock, 1.25, 2.0, n("D7"), 60, human=False)
    return s


def goal_song():
    s = Song("goal", 112, 2, seed=4)
    glock = s.part("glock", 0, 9, vol=100, pan=60, reverb=90)
    pizz = s.part("pizz", 1, 45, vol=110, pan=50, reverb=70)
    strings = s.part("str", 2, 48, vol=92, pan=64, reverb=100)
    drums = s.part("drums", 9, 40, bank=128, vol=100, pan=64, reverb=60)
    for p in ["C4", "E4", "G4", "C5"]:
        s.note(pizz, 0, 0.5, n(p), 80, human=False)
        s.note(pizz, 0.5, 0.5, n(p), 72, human=False)
    for p in ["C5", "E5", "G5"]:
        s.note(glock, 0, 0.5, n(p), 70, human=False)
    for p in ["D4", "G4", "B4", "D5"]:
        s.note(pizz, 1.0, 0.5, n(p), 84, human=False)
    for p in ["G4", "B4", "D5", "G5"]:
        s.note(strings, 1.5, 2.5, n(p), 72, human=False)
        s.note(glock, 1.5, 2.0, n(p) + 12, 74, human=False)
    for k in range(4):
        s.note(drums, k * 0.25, 0.3, 83, 50 + k * 8, human=False)
    s.note(drums, 1.5, 1.5, 83, 90, human=False)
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
    songs = [(menu_song(), True), (play_song(), True), (shop_song(), True),
             (levelup_song(), False), (goal_song(), False)]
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


if __name__ == "__main__":
    main()
