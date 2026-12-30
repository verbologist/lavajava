"""
Minimal LilyPond melody reader (relative mode) — enough for simple single-voice
tunes and block chords, as published (public-domain melodies) on Wikipedia.

parse(src, start="c''", lang="nederlands") -> list of (start_beat, length_beats, [midi...]) ;
rests are returned with an empty pitch list. 1 beat = one quarter note.
"""
import re

STEPS = {"c": 0, "d": 1, "e": 2, "f": 3, "g": 4, "a": 5, "b": 6, "h": 6}
SEMI = [0, 2, 4, 5, 7, 9, 11]


def _name(word, lang):
    """Returns (step 0..6, accidental semitones) for a note name."""
    if lang == "deutsch":
        if word == "b":
            return 6, -1
        if word == "h":
            return 6, 0
        if word in ("as", "ases"):
            return 5, -1 if word == "as" else -2
        if word in ("es", "eses"):
            return 2, -1 if word == "es" else -2
    letter = word[0]
    rest = word[1:]
    acc = 0
    while rest:
        if rest.startswith("is"):
            acc += 1
            rest = rest[2:]
        elif rest.startswith("es"):
            acc -= 1
            rest = rest[2:]
        elif rest.startswith("s"):
            acc -= 1
            rest = rest[1:]
        else:
            break
    return STEPS[letter], acc


def _abs_pitch(spec):
    """Absolute pitch like c'' -> (step, octave) ; c' = middle C (octave 4)."""
    m = re.match(r"([a-h])([',]*)", spec)
    up = m.group(2).count("'") - m.group(2).count(",")
    return STEPS[m.group(1)], 3 + up


TOKEN = re.compile(r"""
    (?P<markup>[\^_-]?\\markup\s*\{[^{}]*\})       |
    (?P<cmd>\\[a-zA-Z]+(\s+"[^"]*")?)              |
    (?P<artic>[\^_-](\\[a-zA-Z<>!]+|>|\.|-|\^|!))  |
    (?P<chordopen><)                               |
    (?P<chordclose>>(?P<cdur>\d+\.*)?)             |
    (?P<note>(?P<n>(?:[a-h](?:isis|eses|is|es|s)?|r))(?![a-zA-Z])(?P<oct>[',]*)(?P<dur>\d+\.*)?(?P<tie>~)?) |
    (?P<word>[a-zA-Z]+)                            |
    (?P<tie2>~)                                    |
    (?P<skip>[|{}\s]+|\d+)
""", re.X)


def parse(src, start="c''", lang="nederlands", partial=0.0):
    src = re.sub(r"%[^\n]*", "", src)
    prev_step, prev_oct = _abs_pitch(start)
    t = -partial
    dur = 1.0
    out = []
    tie_pending = False
    in_chord = False
    chord = []
    chord_first = None
    pos = 0
    while pos < len(src):
        m = TOKEN.match(src, pos)
        if not m:
            pos += 1
            continue
        pos = m.end()
        if m.group("chordopen"):
            in_chord = True
            chord = []
            chord_first = None
            continue
        if m.group("chordclose") is not None and in_chord:
            in_chord = False
            if m.group("cdur"):
                dur = _dur(m.group("cdur"))
            out.append([t, dur, chord])
            t += dur
            if chord_first:
                prev_step, prev_oct = chord_first
            continue
        if m.group("tie2"):
            tie_pending = True
            continue
        if not m.group("note"):
            continue
        word = m.group("n")
        if m.group("dur"):
            dur = _dur(m.group("dur"))
        if word == "r" or word.startswith("r") and word not in ("re",):
            if word == "r":
                out.append([t, dur, []])
                t += dur
                tie_pending = False
                continue
        try:
            step, acc = _name(word, lang)
        except (KeyError, IndexError):
            continue
        # relative octave: closest position (within a fourth) to previous note
        best = None
        for o in (prev_oct - 1, prev_oct, prev_oct + 1):
            d = (o * 7 + step) - (prev_oct * 7 + prev_step)
            if abs(d) <= 3:
                best = o
                break
        o = best if best is not None else prev_oct
        o += m.group("oct").count("'") - m.group("oct").count(",")
        midi = 12 * (o + 1) + SEMI[step] + acc
        prev_step, prev_oct = step, o
        if in_chord:
            if chord_first is None:
                chord_first = (step, o)
            chord.append(midi)
            continue
        if tie_pending and out and out[-1][2] == [midi]:
            out[-1][1] += dur
        else:
            out.append([t, dur, [midi]])
        t += dur
        tie_pending = bool(m.group("tie"))
    return [tuple(e) for e in out]


def _dur(s):
    n = int(re.match(r"\d+", s).group(0))
    d = 4.0 / n
    add = d / 2
    for _ in range(s.count(".")):
        d += add
        add /= 2
    return d
