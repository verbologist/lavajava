"""
Tiny Standard MIDI File writer with humanization, GS bank select, and helpers
for arranging (programs, controllers, pitch bend, drums).
Beats are quarter notes.
"""
import random
import struct

PPQ = 480
DRUMS = 9  # MIDI channel 10


def _vlq(n):
    out = [n & 0x7F]
    n >>= 7
    while n:
        out.append((n & 0x7F) | 0x80)
        n >>= 7
    return bytes(reversed(out))


class Song:
    def __init__(self, bpm, seed=1, swing=0.0):
        self.bpm = bpm
        self.events = []  # (tick, order, bytes)
        self.rng = random.Random(seed)
        self.swing = swing  # 0..0.33 delays off-beat 8ths
        self.length_beats = 0.0
        self.tempo(bpm)

    def _t(self, beats):
        return max(0, int(round(beats * PPQ)))

    def tempo(self, bpm, at=0.0):
        us = int(60_000_000 / bpm)
        self.events.append((self._t(at), 0, b"\xFF\x51\x03" + us.to_bytes(3, "big")))

    def program(self, ch, prog, bank=0, at=0.0, volume=100, pan=64, reverb=40, chorus=0):
        t = self._t(at)
        self.events += [
            (t, 1, bytes([0xB0 | ch, 0, bank])),
            (t, 1, bytes([0xB0 | ch, 32, 0])),
            (t, 2, bytes([0xC0 | ch, prog])),
            (t, 3, bytes([0xB0 | ch, 7, volume])),
            (t, 3, bytes([0xB0 | ch, 10, pan])),
            (t, 3, bytes([0xB0 | ch, 91, reverb])),
            (t, 3, bytes([0xB0 | ch, 93, chorus])),
        ]

    def cc(self, ch, num, val, at):
        self.events.append((self._t(at), 3, bytes([0xB0 | ch, num, max(0, min(127, int(val)))])))

    def bend(self, ch, semis, at, rng=2.0):
        v = int(8192 + max(-1, min(1, semis / rng)) * 8191)
        self.events.append((self._t(at), 3, bytes([0xE0 | ch, v & 0x7F, v >> 7])))

    def note(self, ch, at, dur, pitch, vel=90, human=True, legato=0.92):
        if human and ch != DRUMS:
            if self.swing and abs((at * 2) % 2 - 1) < 1e-6:  # off-beat 8th
                at += self.swing * 0.5
            at += self.rng.uniform(-0.012, 0.012)
            vel += self.rng.randint(-7, 7)
        elif human:
            at += self.rng.uniform(-0.004, 0.004)
            vel += self.rng.randint(-5, 5)
        vel = max(1, min(127, int(vel)))
        pitch = int(pitch)
        if not 0 <= pitch <= 127:
            return
        on = self._t(at)
        off = max(on + 10, self._t(at + dur * legato))
        self.events.append((on, 5, bytes([0x90 | ch, pitch, vel])))
        self.events.append((off, 4, bytes([0x80 | ch, pitch, 0])))
        self.length_beats = max(self.length_beats, at + dur)

    def chord(self, ch, at, dur, pitches, vel=80, strum=0.0):
        for i, p in enumerate(pitches):
            self.note(ch, at + i * strum, dur - i * strum, p, vel)

    def hit(self, note, at, vel=90):
        self.note(DRUMS, at, 0.25, note, vel)

    def write(self, path):
        evs = sorted(self.events, key=lambda e: (e[0], e[1]))
        data = bytearray()
        last = 0
        for tick, _, msg in evs:
            data += _vlq(tick - last) + msg
            last = tick
        data += _vlq(PPQ * 4) + b"\xFF\x2F\x00"
        with open(path, "wb") as f:
            f.write(b"MThd" + struct.pack(">IHHH", 6, 0, 1, PPQ))
            f.write(b"MTrk" + struct.pack(">I", len(data)) + bytes(data))


# GM drum notes
KICK, SNARE, CLAP, RIM, HAT, HAT_OPEN, RIDE, CRASH = 36, 38, 39, 37, 42, 46, 51, 49
TAMB, COWBELL, BONGO_HI, BONGO_LO, CONGA_HI, CONGA_LO, CONGA_MUTE = 54, 56, 60, 61, 63, 64, 62
SHAKER, CABASA, CLAVES, WOOD_HI, WOOD_LO, TRIANGLE, TOM_LO, TOM_HI = 70, 69, 75, 76, 77, 81, 45, 50
