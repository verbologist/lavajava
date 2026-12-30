"""
LavaJava soundtrack. Each region's track arranges a beloved public-domain tune
(with its local instruments) around one shared, original LavaJava leitmotif.

  python tools/music/compose.py <out_dir>

Sources (melodies are public domain):
  Funiculì, Funiculà  - Luigi Denza (1880); melody/harmony per it.wikipedia score
  Sōran Bushi         - Japanese folk song; melody per ja.wikipedia score
  Á Sprengisandi      - Sigvaldi Kaldalóns (1881-1946); melody/chords per
                        Die Klingende Brücke lead sheet (1749)
  Aloha ʻOe           - Liliʻuokalani (1884 edition, public domain, via IMSLP)
  Rasa Sayang         - folk tune (Maluku); melody per IMSLP sheet by Stefan
                        Adams, licensed CC BY 4.0
"""
import io
import os
import re
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import lily  # noqa: E402
import render  # noqa: E402
from midi import DRUMS, Song  # noqa: E402
import midi as M  # noqa: E402

TUNES = os.path.join(HERE, "..", "third_party", "tunes")

# GeneralUser GS programs: (bank, program)
UKULELE = (8, 24)
HAWAIIAN_GTR = (8, 26)
STEEL_GTR = (0, 25)
MANDOLIN = (16, 25)
ACCORDION_IT = (8, 21)
ACCORDION = (0, 21)
TUBA = (0, 58)
PIZZ = (0, 45)
ACOUSTIC_BASS = (0, 32)
SLAP_BASS = (0, 36)
TRUMPET = (0, 56)
BRASS = (0, 61)
CLARINET = (0, 71)
GLOCK = (0, 9)
MARIMBA = (0, 12)
VIBES = (11, 11)
KALIMBA = (0, 108)
TIN_WHISTLE = (24, 75)
FIDDLE = (0, 110)
KOTO = (0, 107)
SHAMISEN = (0, 106)
SHAKUHACHI = (0, 77)
TAIKO = (0, 116)
STEEL_DRUMS = (0, 114)
HARP = (0, 46)
STRINGS = (0, 48)
WHISTLE = (0, 78)
HORSE = (2, 123)
BIRDS = (0, 123)

NOTE = {"C": 0, "Db": 1, "D": 2, "Eb": 3, "E": 4, "F": 5, "Gb": 6, "G": 7, "Ab": 8, "A": 9, "Bb": 10, "B": 11}


def chord_tones(name):
    m = re.match(r"([A-G]b?)(m7|m|7|maj7|dim|6)?$", name)
    root = NOTE[m.group(1)]
    q = m.group(2) or ""
    iv = {"": [0, 4, 7], "m": [0, 3, 7], "7": [0, 4, 7, 10], "m7": [0, 3, 7, 10],
          "maj7": [0, 4, 7, 11], "dim": [0, 3, 6], "6": [0, 4, 7, 9]}[q]
    return root, iv


def voicing(name, center=64, n=4):
    root, iv = chord_tones(name)
    pcs = [(root + i) % 12 for i in iv]
    out = []
    p = center - 7
    while len(out) < n:
        if p % 12 in pcs:
            out.append(p)
        p += 1
    return out


def bass_note(name, low=36):
    root, _ = chord_tones(name)
    return low + (root - low) % 12


def fifth(name, low=36):
    root, iv = chord_tones(name)
    return bass_note(name, low) + 7


def place(song, ch, events, at, transpose=0, vel=96, octave=0, tremolo=None, min_len=None):
    """Play parsed melody events at beat offset `at`."""
    for t, d, ps in events:
        for p in ps:
            pitch = p + transpose + 12 * octave
            if tremolo and d >= tremolo[0]:
                step = tremolo[1]
                k = 0
                while k * step < d - 1e-6:
                    song.note(ch, at + t + k * step, step, pitch, vel - (8 if k % 2 else 0))
                    k += 1
            else:
                song.note(ch, at + t, d if min_len is None else max(d, min_len), pitch, vel)


def theme(key_root, minor=False, meter=(4, 1.0), octave=72):
    """The LavaJava leitmotif (original): 4 bars, returned as melody events."""
    m3, m6, m7 = (3, 8, -4) if minor else (4, 9, -3)
    bars = [[-5, 0, m3, 7], [m6, 7, m3, 0], [2, m3, 0, m7], [-5, None, None, None]]
    bars2 = [[-5, 0, m3, 7], [m6, 12, 11 if not minor else 10, m6], [7, m3, 2, m3], [0, None, None, None]]
    beats_per_bar, unit = meter
    if beats_per_bar == 4:
        pos = [0, 1, 2, 3]
    elif beats_per_bar == 3:   # 6/8 bar = 3 quarter beats, long-short
        pos = [0, 1, 1.5, 2.5]
    else:                      # 2/4
        pos = [0, 0.5, 1, 1.5]
    out = []
    for phrase_i, phrase in enumerate((bars, bars2)):
        for b, notes in enumerate(phrase):
            for k, deg in enumerate(notes):
                if deg is None:
                    continue
                nxt = pos[k + 1] if k + 1 < len(pos) else beats_per_bar
                length = (beats_per_bar - pos[k]) if all(n is None for n in notes[k + 1:]) else nxt - pos[k]
                out.append(((phrase_i * 4 + b) * beats_per_bar + pos[k], length, [octave + key_root + deg]))
    return out, 8 * beats_per_bar


def auto_chords(events, bar_len, n_bars, candidates, offset=0.0):
    """Pick a chord per bar that best fits the melody (strong beats weigh more)."""
    chosen = []
    for b in range(n_bars):
        lo, hi = offset + b * bar_len, offset + (b + 1) * bar_len
        best, best_s = candidates[0], -1e9
        for ci, c in enumerate(candidates):
            root, iv = chord_tones(c)
            pcs = {(root + i) % 12 for i in iv}
            s = 0.0
            for t, d, ps in events:
                if not ps or t + d <= lo or t >= hi:
                    continue
                overlap = min(t + d, hi) - max(t, lo)
                w = 2.0 if abs((t - lo) % (bar_len / 2)) < 1e-6 else 1.0
                s += (overlap * w) * (1.0 if ps[0] % 12 in pcs else -0.6)
            s -= ci * 0.05  # prefer earlier (simpler) candidates on ties
            if chosen and c == chosen[-1]:
                s += 0.15
            if s > best_s:
                best, best_s = c, s
        chosen.append(best)
    return chosen


def setup(song, ch, inst, vol=100, pan=64, reverb=40, chorus=0):
    song.program(ch, inst[1], inst[0], volume=vol, pan=pan, reverb=reverb, chorus=chorus)


def drums_setup(song, vol=100, reverb=30):
    song.program(DRUMS, 0, 128, volume=vol, reverb=reverb)


def load_scores():
    return io.open(os.path.join(TUNES, "scores.txt"), encoding="utf-8").read()


# ======================================================================= MENU — LavaJava main theme

def menu():
    s = Song(144, seed=11, swing=0.12)
    setup(s, 0, MARIMBA, 110, 52, 35)
    setup(s, 1, SLAP_BASS, 105, 64, 15)
    setup(s, 2, BRASS, 92, 74, 40)
    setup(s, 3, VIBES, 80, 40, 60)
    setup(s, 4, WHISTLE, 90, 80, 45)
    setup(s, 5, GLOCK, 70, 90, 50)
    drums_setup(s, 105)
    key = 10  # Bb
    prog = ["Bb", "Gm", "Eb", "F7"] * 2 + ["Eb", "F", "Dm", "Gm", "Cm7", "F7", "Bb", "F7"]
    th, th_len = theme(key, octave=60)
    bar = 4
    form = ["A", "A", "B", "A"]
    t = 0.0
    for sec in form:
        chords = prog[:8] if sec == "A" else prog[8:]
        for i, c in enumerate(chords):
            b0 = t + i * bar
            r = bass_note(c, 34)
            for k, off in enumerate((0, 12, 7, 12, 0, 10, 12, 7)):
                s.note(1, b0 + k * 0.5, 0.45, r + off, 104 if k % 2 == 0 else 84)
            for k in (0.5, 1.5, 2.5, 3.5):
                s.chord(3, b0 + k, 0.4, voicing(c, 66, 3), 62)
            if i % 2 == 1:
                s.chord(2, b0 + 3.5, 0.35, voicing(c, 70, 3), 98)
            s.hit(M.KICK, b0, 110)
            s.hit(M.KICK, b0 + 2.5, 92)
            s.hit(M.SNARE, b0 + 1, 96)
            s.hit(M.SNARE, b0 + 3, 100)
            s.hit(M.CLAP, b0 + 3, 80)
            for k in range(8):
                s.hit(M.HAT, b0 + k * 0.5, 70 if k % 2 else 85)
        if sec == "A":
            place(s, 0, th, t, vel=104)
            place(s, 5, th, t, vel=70, octave=1)
        else:
            # B section: whistle answers, brass shout
            place(s, 4, th, t, vel=96, transpose=5)
            for i in range(0, 8, 2):
                s.chord(2, t + i * bar, 0.5, voicing(chords[i], 72, 4), 108)
        t += len(chords) * bar
    s.hit(M.CRASH, 0, 100)
    return s, t


# ======================================================================= ITALY — Funiculì, Funiculà

def italy():
    src = load_scores().split("===== ja:")[0]
    def block(name):
        i = src.find(name + " = ")
        return src[src.find("{", i) + 1:src.find("\n}", i)]
    verse = lily.parse(block("strofa"), "c''", "deutsch", partial=0.5)
    chorus = lily.parse(block("ripresaA"), "c''", "deutsch")
    chorus_h = lily.parse(block("ripresaB"), "c''", "deutsch")
    chorus_b = lily.parse(block("ripresaC"), "c'", "deutsch")
    s = Song(198, seed=21)        # quarter = 198 -> dotted quarter = 132 (6/8)
    setup(s, 0, MANDOLIN, 112, 54, 40)
    setup(s, 1, ACCORDION_IT, 88, 76, 35)
    setup(s, 2, TUBA, 100, 64, 20)
    setup(s, 3, TRUMPET, 96, 58, 45)
    setup(s, 4, CLARINET, 84, 80, 45)
    setup(s, 5, GLOCK, 66, 96, 50)
    setup(s, 6, PIZZ, 80, 36, 30)
    drums_setup(s, 100)
    tr = 2  # Eb -> F major: brighter for mandolin
    bar = 3.0
    v_bars = 36
    # Harmony written by hand from the melody (the verse modulates Eb -> Bb major).
    v_chords = ["Eb", "Eb", "Ab", "Eb", "Bb7", "Eb", "Bb7", "Eb", "Eb", "Eb",
                "Eb", "Ab", "Eb", "Bb7", "Eb", "Bb7", "Eb", "Eb",
                "Eb", "F7", "F7", "Bb", "Gm", "Bb", "Bb", "Bb", "Bb", "Bb",
                "Bb", "F7", "Bb", "Bb7", "Bb7", "Bb7", "Bb7", "Bb7"]
    c_bars = 16
    # From the score's own bass line: Bb pedal, then Eb  G7/B  Cm  G7/B  Cm  Ab  Eb/Bb  Bb7  Eb.
    c_chords = ["Bb7"] * 7 + ["Eb", "G7", "Cm", "G7", "Cm", "Ab", "Eb", "Bb7", "Eb"]

    def comp(t0, chords, big=False):
        for i, c in enumerate(chords):
            b0 = t0 + i * bar
            cc = c
            r = bass_note(cc, 33) + tr
            s.note(2, b0, 1.2, r, 108)
            s.note(2, b0 + 1.5, 1.2, r + 7 if i % 2 == 0 else r + 12, 96)
            for k in (0.5, 1.0, 2.0, 2.5):
                s.chord(1, b0 + k, 0.4, [p + tr for p in voicing(cc, 64, 3)], 72 if k in (0.5, 2.0) else 60)
            s.hit(M.TAMB, b0, 100)
            s.hit(M.TAMB, b0 + 1.5, 92)
            for k in (0.5, 1.0, 2.0, 2.5):
                s.hit(M.TAMB, b0 + k, 62)
            s.hit(M.KICK, b0, 96 if big else 80)
            if big:
                s.hit(M.KICK, b0 + 1.5, 80)
                s.hit(M.CLAP, b0 + 1.5, 90)
            if i % 4 == 3:
                for k in range(4):
                    s.hit(85, b0 + 2.0 + k * 0.25, 70)  # castanet roll

    t = 0.0
    th, th_len = theme(5, meter=(3, 0.5), octave=72)
    place(s, 1, th, t, vel=92)          # intro: accordion states the LavaJava theme
    comp(t, ["Eb", "Cm", "Ab", "Bb7", "Eb", "Cm", "Fm", "Bb7"])  # names in Eb; comp transposes
    t += th_len
    for rnd in range(2):
        big = rnd == 1
        start = t + 0.5  # pickup
        place(s, 0, verse, start, tr, 104, tremolo=(1.0, 0.25))
        if big:
            place(s, 4, verse, start, tr - 12, 70)
        comp(t, v_chords, big)
        t += v_bars * bar
        place(s, 3, chorus, t, tr, 108)
        place(s, 0, chorus, t, tr, 96, tremolo=(1.0, 0.25))
        place(s, 4, chorus_h, t, tr, 86)
        place(s, 5, chorus, t, tr, 64, octave=1)
        place(s, 6, [e for e in chorus_b], t, tr - 12, 84)
        comp(t, c_chords, True)
        t += c_bars * bar
    return s, t


# ======================================================================= JAPAN — Sōran Bushi

def japan():
    src = load_scores().split("===== ja:")[1]
    mm = re.search(r"\\new\s+Voice\s*\{", src)
    tune = lily.parse(src[mm.end():src.find("\\bar", mm.end())], "c''", "nederlands")
    s = Song(132, seed=31)
    setup(s, 0, SHAKUHACHI, 104, 60, 55)
    setup(s, 1, SHAMISEN, 104, 44, 35)
    setup(s, 2, KOTO, 92, 84, 45)
    setup(s, 3, SLAP_BASS, 100, 64, 15)
    setup(s, 4, BRASS, 88, 72, 40)
    setup(s, 5, MARIMBA, 76, 30, 40)
    setup(s, 6, TAIKO, 110, 64, 45)
    drums_setup(s, 100)
    bar = 2.0
    n = int(round(tune[-1][0] + tune[-1][1])) // 2
    chords = auto_chords(tune, bar, n, ["Am", "G", "C", "Dm", "Em", "F"])

    def comp(t0, chs, big):
        for i, c in enumerate(chs):
            b0 = t0 + i * bar
            r = bass_note(c, 33)
            for k, off in enumerate((0, 12, 7, 12)):
                s.note(3, b0 + k * 0.5, 0.4, r + off, 100 if k % 2 == 0 else 80)
            vo = voicing(c, 69, 3)
            for k in range(4):
                s.note(2, b0 + k * 0.5, 0.6, vo[k % 3] + (12 if k == 3 else 0), 74)
            s.note(6, b0, 1.0, 50, 112 if i % 2 == 0 else 96)  # taiko
            s.hit(M.KICK, b0, 100)
            s.hit(M.SNARE if big else M.RIM, b0 + 1, 92)
            s.hit(M.CLAP, b0 + 1, 74 if big else 0 + 1)
            for k in range(4):
                s.hit(M.WOOD_HI if k % 2 else M.HAT, b0 + k * 0.5, 72)
            if i % 4 == 3 and big:
                s.chord(4, b0 + 1.5, 0.3, voicing(c, 72, 3), 104)  # "hai!" brass accent

    t = 0.0
    th, th_len = theme(9, minor=True, meter=(2, 0.5), octave=69)
    place(s, 2, th, t, vel=96)
    place(s, 5, th, t, vel=70, octave=1)
    comp(t, ["Am", "Am", "F", "G"] * 2, False)
    t += th_len
    for rnd in range(3):
        big = rnd > 0
        lead = 0 if rnd != 1 else 1
        place(s, lead, tune, t, 0, 106, octave=0 if lead == 0 else -1)
        if rnd == 2:
            place(s, 1, tune, t, 0, 90, octave=-1)
            place(s, 5, tune, t, 0, 66, octave=1)
        comp(t, chords, big)
        t += n * bar
        # interlude: the LavaJava theme on koto + marimba between verses
        if rnd < 2:
            place(s, 2 if rnd == 0 else 5, th, t, vel=92)
            comp(t, ["Am", "Am", "F", "G"] * 2, True)
            t += th_len
    return s, t


# ======================================================================= ICELAND — Á Sprengisandi

def iceland():
    # Transcribed from the public-domain melody (Kaldalóns); D minor, 4/4.
    A = [  # (beat, len, midi)
        (0, 1, 62), (1, 1, 65), (2, 1, 62), (3, 1, 65),
        (4, .5, 62), (4.5, .5, 64), (5, .5, 65), (5.5, .5, 64), (6, 1, 62), (7, 1, 65),
        (8, 1, 64), (9, 1, 69), (10, 1, 64), (11, 1, 69),
        (12, .5, 64), (12.5, .5, 65), (13, .5, 67), (13.5, .5, 65), (14, 1, 64)]
    B = [
        (0, 1, 69), (1, 1, 69), (2, 1, 70), (3, 1, 70),
        (4, 1, 70), (5, .5, 70), (5.5, .5, 70), (6, 1, 70), (7, 1, 69),
        (8, .5, 67), (8.5, .5, 67), (9, .5, 67), (9.5, .5, 67), (10, 1, 67), (11, .5, 65), (11.5, .5, 65)]
    END1 = [(12, 1, 65), (13, 1, 65), (14, 1, 64)]
    END2 = [(12, 1, 65), (13, 1, 64), (14, 1, 62)]
    A_ch = ["Dm", "Dm", "A", "A"]
    B_ch1 = [("Dm", "Gm"), ("C", "F"), ("A", "Dm"), ("Gm", "A")]
    B_ch2 = [("Dm", "Gm"), ("C", "F"), ("A", "Dm"), ("Gm", "Dm")]
    ev = lambda lst, off=0: [(b + off, l, [p]) for b, l, p in lst]
    s = Song(152, seed=41)
    setup(s, 0, TIN_WHISTLE, 104, 56, 45)
    setup(s, 1, FIDDLE, 90, 78, 45)
    setup(s, 2, TUBA, 100, 64, 20)
    setup(s, 3, ACCORDION, 70, 44, 40)
    setup(s, 4, GLOCK, 70, 92, 55)
    setup(s, 5, PIZZ, 84, 36, 30)
    setup(s, 6, HORSE, 76, 64, 30)
    setup(s, 7, HARP, 70, 30, 50)
    drums_setup(s, 96)

    def comp(t0, pairs, big):
        for i, pr in enumerate(pairs):
            b0 = t0 + i * 4
            halves = pr if isinstance(pr, tuple) else (pr, pr)
            for hlf, c in enumerate(halves):
                h0 = b0 + hlf * 2
                r = bass_note(c, 38)
                s.note(2, h0, 0.9, r, 104)            # oom
                s.note(2, h0 + 1, 0.9, r + 7, 90)     # (oom) fifth
                for k in (0.5, 1.5):                  # pah
                    s.chord(3, h0 + k, 0.35, voicing(c, 62, 3), 70)
                    s.chord(5, h0 + k, 0.3, voicing(c, 69, 3), 62)
            s.hit(M.KICK, b0, 96)
            s.hit(M.KICK, b0 + 2, 86)
            for k in (1, 3):
                s.hit(M.SNARE if big else M.RIM, b0 + k, 88)
                s.hit(M.CLAP, b0 + k, 70 if big else 0 + 1)
            for k in range(8):
                s.hit(M.TAMB, b0 + k * 0.5, 74 if k % 2 == 0 else 54)

    t = 0.0
    # intro: hoofbeats + the LavaJava theme on glockenspiel/harp
    for k in range(4):
        s.note(6, k * 4, 3.5, 60, 90)
    th, th_len = theme(2, minor=True, octave=74)
    place(s, 4, th, t, vel=92)
    place(s, 7, th, t, vel=70, octave=-1)
    comp(t, ["Dm", "Dm", "Bb", "A"] * 2, False)
    t += th_len
    for rnd in range(2):
        big = rnd == 1
        lead = 0
        for rep in range(2):
            place(s, lead, ev(A), t, vel=104)
            if big:
                place(s, 1, ev(A), t, -12, 80)
            comp(t, A_ch, big)
            t += 16
        for rep in range(2):
            place(s, lead, ev(B), t, vel=106)
            place(s, lead, ev(END1 if rep == 0 else END2), t, vel=104)
            place(s, 1, ev(B), t, -5 if big else -12, 78)   # fiddle harmony
            if big:
                place(s, 4, ev(B), t, 12, 60)
            comp(t, B_ch1 if rep == 0 else B_ch2, True)
            t += 16
    return s, t


def seq(notes, start=0.0):
    """[(length, midi or None), ...] -> melody events from `start`; returns (events, end)."""
    out, t = [], start
    for ln, p in notes:
        if p is not None:
            out.append((t, ln, [p]))
        t += ln
    return out, t


# ======================================================================= HAWAII — Aloha ʻOe

# Transcribed from the public-domain 1884 edition (H.R.H. Liliʻuokalani), G major.
ALOHA_PICKUP = [(0.5, 62), (0.5, 67)]
ALOHA_VERSE = [
    (1.5, 71), (0.5, 69), (0.5, 67), (0.5, 66), (0.5, 67), (0.5, 64),
    (2, 62), (1, None), (1, 71),
    (1.5, 69), (0.5, 68), (0.5, 69), (0.5, 69), (0.5, 72), (0.5, 71),
    (3, 69), (0.5, 62), (0.5, 67),
    (1.5, 71), (0.5, 69), (0.5, 67), (0.5, 66), (0.5, 67), (0.5, 64),
    (2, 62), (1, None), (0.5, 62), (0.5, 62),
    (1, 64), (0.5, 69), (0.5, 67), (0.5, 66), (0.5, 71), (0.5, 69), (0.5, 66),
    (2.5, 67), (0.5, 67), (0.5, 67), (0.5, 66)]          # last three = chorus pickup "A-lo-ha"
ALOHA_CHORUS = [
    (1, 64), (1, 67), (0.5, 72), (0.5, 64), (0.5, 64), (0.5, 64),
    (1, 62), (1, 67), (0.5, 74), (0.5, 67), (1, 67),
    (0.5, 66), (0.5, 66), (0.5, 66), (0.5, 67), (0.5, 69), (0.5, 68), (0.5, 69), (0.5, 72),
    (2, 71), (1, 67), (0.5, None), (0.5, 66),
    (1, 64), (1, 67), (1.5, 72), (0.5, 64),
    (0.5, 62), (0.5, 62), (0.5, 67), (0.5, 67), (1.5, 71), (0.5, 67),
    (1.5, 66), (0.5, 67), (0.5, 71), (0.5, 69), (1, 66),
    (4, 67)]
ALOHA_VERSE_CH = ["G", "G", "D7", "D7", "G", "G", ("C", "D7"), "G"]
ALOHA_CHORUS_CH = ["C", "G", "D7", "G", "C", "G", "D7", "G"]


def hawaii():
    s = Song(108, seed=51, swing=0.16)
    setup(s, 0, HAWAIIAN_GTR, 108, 56, 50)
    setup(s, 1, UKULELE, 96, 74, 35)
    setup(s, 2, ACOUSTIC_BASS, 102, 64, 20)
    setup(s, 3, STEEL_DRUMS, 80, 36, 45)
    setup(s, 4, VIBES, 66, 90, 55)
    setup(s, 5, MARIMBA, 74, 28, 40)
    drums_setup(s, 92)

    def comp(t0, chs, big):
        for i, c in enumerate(chs):
            b0 = t0 + i * 4
            halves = c if isinstance(c, tuple) else (c, c)
            for h, cc in enumerate(halves):
                vo = voicing(cc, 67, 4)
                h0 = b0 + h * 2
                s.chord(1, h0, 0.4, vo, 92, strum=0.02)
                for k in (0.5, 1.5):                     # island off-beat "chunks"
                    s.chord(1, h0 + k, 0.25, vo, 78, strum=0.012)
                r = bass_note(cc, 36)
                s.note(2, h0, 0.9, r, 102)
                s.note(2, h0 + 1, 0.9, r + 7, 86)
            s.hit(M.CONGA_LO, b0, 90)
            s.hit(M.CONGA_HI, b0 + 1.5, 74)
            s.hit(M.CONGA_MUTE, b0 + 2.5, 70)
            s.hit(M.CONGA_HI, b0 + 3, 76)
            for k in range(8):
                s.hit(M.SHAKER, b0 + k * 0.5, 70 if k % 2 else 52)
            if big:
                s.hit(M.KICK, b0, 90)
                s.hit(M.CLAP, b0 + 1, 72)
                s.hit(M.CLAP, b0 + 3, 76)

    def slide(events, at, vel=106):
        for t, d, ps in events:
            for p in ps:
                s.bend(0, -1.0 if d >= 1 else -0.5, at + t - 0.03)
                s.note(0, at + t, d, p, vel, legato=1.0)
                s.bend(0, 0.0, at + t + (0.14 if d >= 1 else 0.06))

    t = 0.0
    th, th_len = theme(7, octave=67)                     # LavaJava theme in G
    place(s, 5, th, t, vel=90)
    place(s, 4, th, t, vel=58, octave=1)
    comp(t, ["G", "Em", "C", "D7"] * 2, False)
    t += th_len
    for rnd in range(2):
        big = rnd == 1
        pick, _ = seq(ALOHA_PICKUP, t - 1.0)
        verse, _ = seq(ALOHA_VERSE, t)
        chorus, _ = seq(ALOHA_CHORUS, t + 32)
        slide(pick + verse, 0.0)
        if big:
            place(s, 3, verse, 0.0, 12, 66)
        comp(t, ALOHA_VERSE_CH, big)
        slide(chorus, 0.0, 110)
        place(s, 4, chorus, 0.0, -4 if False else 0, 54, octave=1)
        place(s, 3, chorus, 0.0, 0, 70 if big else 1, octave=1)
        comp(t + 32, ALOHA_CHORUS_CH, True)
        t += 64
        if rnd == 0:                                     # interlude: LavaJava theme on steel drums
            place(s, 3, th, t, vel=92)
            comp(t, ["G", "Em", "C", "D7"] * 2, True)
            t += th_len
    return s, t


# ======================================================================= INDONESIA — Rasa Sayang

# Transcribed from the IMSLP melody sheet (folk tune, Maluku; sheet CC BY 4.0), F major.
RASA_PICKUP = [(0.5, 69), (0.5, 70)]
_R1 = [(1, 72), (1, 72), (1, 77), (0.5, 76), (0.5, 74)]
_R2 = [(0.5, 72), (0.5, 72), (0.5, 69), (0.5, 70), (1, 72), (1, 76)]
_R3 = [(0.5, 74), (0.5, 74), (0.5, 72), (0.5, 70), (1, 69), (0.5, 65), (0.5, 69)]
RASA_REFRAIN = _R1 + _R2 + _R3 + [(0.75, 67), (0.25, 67), (0.5, 65), (0.5, 64), (1, 65), (0.5, 69), (0.5, 70)] + \
    _R1 + _R2 + _R3 + [(0.75, 67), (0.25, 67), (0.5, 65), (0.5, 64), (0.5, 65), (0.5, None), (0.25, 69), (0.25, 69), (0.5, 70)]
_V9 = [(0.5, 72), (0.25, 72), (0.25, 72), (0.5, 72), (0.5, 74), (0.75, 72), (0.25, 74), (0.5, 72), (0.5, 70)]
_V10 = [(0.5, 69), (0.25, 69), (0.25, 67), (0.5, 65), (0.5, 67), (0.75, 69), (0.25, 69), (0.5, 69), (0.5, 69)]
_V11 = [(0.5, 70), (0.25, 70), (0.25, 70), (0.5, 70), (0.5, 72), (0.75, 69), (0.25, 67), (0.5, 65), (0.5, 69)]
RASA_VERSE = _V9 + _V10 + _V11 + [(0.5, 67), (0.25, 67), (0.25, 65), (0.5, 64), (0.5, 67), (0.75, 65), (0.25, 69), (0.5, 69), (0.5, 70)] + \
    _V9 + _V10 + _V11 + [(0.5, 67), (0.25, 67), (0.25, 65), (0.5, 64), (0.5, 67), (1, 65), (0.5, 69), (0.5, 70)]
RASA_REFRAIN_CH = ["F", "C7", ("Bb", "F"), ("C7", "F")] * 2
RASA_VERSE_CH = ["F", "F", ("Bb", "C7"), ("C7", "F")] * 2


def indonesia():
    s = Song(124, seed=61)
    setup(s, 0, (0, 75), 104, 56, 50)    # pan flute = suling
    setup(s, 1, VIBES, 84, 76, 50)
    setup(s, 2, SLAP_BASS, 98, 64, 15)
    setup(s, 3, (9, 14), 70, 64, 60)     # carillon = bonang colour
    setup(s, 4, MARIMBA, 90, 32, 40)     # saron-like
    setup(s, 5, (0, 14), 72, 64, 70)     # tubular bells = gong accents
    setup(s, 6, KALIMBA, 82, 88, 45)
    drums_setup(s, 92)

    def comp(t0, chs, big):
        for i, c in enumerate(chs):
            b0 = t0 + i * 4
            halves = c if isinstance(c, tuple) else (c, c)
            for h, cc in enumerate(halves):
                h0 = b0 + h * 2
                tones = voicing(cc, 76, 3)
                for q in range(8):                               # gamelan-style interlocking (kotekan)
                    s.note(6, h0 + q * 0.25, 0.25, tones[(q * 2 + (q // 2)) % 3], 82 if q % 2 else 94)
                r = bass_note(cc, 33)
                for k, off in enumerate((0, 12, 7, 12)):
                    s.note(2, h0 + k * 0.5, 0.45, r + off, 100 if k % 2 == 0 else 80)
                s.note(4, h0, 0.9, voicing(cc, 64, 3)[0], 86)
            s.hit(M.CONGA_LO, b0, 86)
            s.hit(M.CONGA_HI, b0 + 1.5, 76)
            s.hit(M.CONGA_LO, b0 + 2, 80)
            s.hit(M.CONGA_HI, b0 + 3.5, 76)
            for k in range(8):
                s.hit(M.SHAKER, b0 + k * 0.5, 62 if k % 2 else 48)
            if big:
                s.hit(M.KICK, b0, 92)
                s.hit(M.CLAP, b0 + 1, 74)
                s.hit(M.CLAP, b0 + 3, 78)
            if i % 4 == 0:
                s.note(5, b0, 6.0, 41, 96)                       # gong at each phrase

    t = 0.0
    th, th_len = theme(5, octave=72)                             # LavaJava theme in F
    place(s, 1, th, t, vel=90)
    place(s, 3, th, t, vel=62, octave=1)
    comp(t, ["F", "Dm", "Bb", "C7"] * 2, False)
    t += th_len
    for rnd in range(2):
        big = rnd == 1
        pick, _ = seq(RASA_PICKUP, t - 1.0)
        refrain, _ = seq(RASA_REFRAIN, t)
        verse, _ = seq(RASA_VERSE, t + 32)
        refrain2, _ = seq(RASA_REFRAIN, t + 64)
        lead = 0 if rnd == 0 else 4
        place(s, lead, pick + refrain, 0.0, 0, 106)
        place(s, 1, refrain, 0.0, 0, 60, octave=1)
        comp(t, RASA_REFRAIN_CH, big)
        place(s, 4 if rnd == 0 else 0, verse, 0.0, 0, 100)
        comp(t + 32, RASA_VERSE_CH, True)
        place(s, 0, refrain2, 0.0, 0, 108)
        place(s, 3, refrain2, 0.0, 0, 66, octave=1)
        comp(t + 64, RASA_REFRAIN_CH, True)
        t += 96
        if rnd == 0:
            place(s, 6, th, t, vel=96)
            place(s, 5, th, t, vel=60, octave=-1)
            comp(t, ["F", "Dm", "Bb", "C7"] * 2, True)
            t += th_len
    return s, t


SONGS = {"music_menu": menu, "music_italy": italy, "music_japan": japan, "music_iceland": iceland,
         "music_hawaii": hawaii, "music_indonesia": indonesia}


def main():
    out = sys.argv[1] if len(sys.argv) > 1 else "audio"
    only = sys.argv[2:] or list(SONGS)
    os.makedirs(out, exist_ok=True)
    for name in only:
        song, length = SONGS[name]()
        path = render.render_song(song, name, out, loop_beats=length)
        print(f"wrote {path}  ({length * 60 / song.bpm:.1f}s loop)")


if __name__ == "__main__":
    main()
