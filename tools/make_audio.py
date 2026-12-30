"""
LEGACY (superseded by tools/music/): LavaJava audio generator — synthesizes ALL music, ambience and sound effects from code.
Every melody here is original, written in the style of each region's traditional music.

Usage:  python tools/make_audio.py audio
Writes 32 kHz mono 16-bit WAV files into the given folder.
"""
import os
import sys
import wave

import numpy as np

SR = 32000
rng = np.random.default_rng(20261230)
TAU = 2 * np.pi


# ------------------------------------------------------------------ basics

def t_of(dur):
    return np.arange(int(dur * SR)) / SR


def mtof(m):
    return 440.0 * 2.0 ** ((m - 69) / 12.0)


def buf(seconds):
    return np.zeros(int(seconds * SR) + SR * 4)


def add(dst, sig, at, gain=1.0):
    i = int(at * SR)
    if i >= len(dst):
        return
    n = min(len(sig), len(dst) - i)
    dst[i:i + n] += sig[:n] * gain


def fft_filter(sig, lo=None, hi=None, soft=1.5):
    """Smooth band-pass via FFT (lo/hi in Hz, None = open)."""
    n = len(sig)
    size = 1 << (n - 1).bit_length()
    S = np.fft.rfft(sig, size)
    f = np.fft.rfftfreq(size, 1 / SR)
    m = np.ones_like(f)
    if lo:
        m *= 1 / (1 + (lo / np.maximum(f, 1)) ** (2 * soft))
    if hi:
        m *= 1 / (1 + (f / hi) ** (2 * soft))
    return np.fft.irfft(S * m, size)[:n]


def formants(sig, peaks):
    """Vowel-like resonances: peaks = [(freq, bandwidth, gain), ...]."""
    n = len(sig)
    size = 1 << (n - 1).bit_length()
    S = np.fft.rfft(sig, size)
    f = np.fft.rfftfreq(size, 1 / SR)
    m = np.zeros_like(f) + 0.02
    for fc, bw, g in peaks:
        m += g * np.exp(-0.5 * ((f - fc) / bw) ** 2)
    return np.fft.irfft(S * m, size)[:n]


def reverb(sig, seconds=1.8, wet=0.25, bright=6000):
    n = int(seconds * SR)
    t = np.arange(n) / SR
    ir = rng.standard_normal(n) * np.exp(-t * 6.9 / seconds)
    ir = fft_filter(ir, 200, bright)
    ir[0] = 0
    ir /= np.sqrt(np.sum(ir ** 2)) + 1e-9
    size = 1 << (len(sig) + n - 1).bit_length()
    w = np.fft.irfft(np.fft.rfft(sig, size) * np.fft.rfft(ir, size), size)[:len(sig)]
    return sig * (1 - wet) + w * wet * 2.5


def env(n, a=0.005, r=0.05, sustain_to=None):
    e = np.ones(n)
    na = max(1, int(a * SR))
    nr = max(1, int(r * SR))
    e[:na] = np.linspace(0, 1, na)
    if nr < n:
        e[-nr:] *= np.linspace(1, 0, nr)
    return e


def finish_loop(x, length_s, peak=0.89):
    """Fold the tail (reverb ring-out) back onto the start for a seamless loop."""
    L = int(length_s * SR)
    out = x[:L].copy()
    tail = x[L:L * 2]
    out[:len(tail)] += tail
    return normalize(out, peak)


def mix(*parts):
    """Sum signals of different lengths (zero-padded)."""
    n = max(len(p) for p in parts)
    out = np.zeros(n)
    for p in parts:
        out[:len(p)] += p
    return out


def normalize(x, peak=0.89):
    x = np.tanh(x / (np.max(np.abs(x)) + 1e-9) * 1.2) / np.tanh(1.2)
    return x * peak


def write(path, x):
    x = np.clip(x, -1, 1)
    data = (x * 32767).astype(np.int16)
    with wave.open(path, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(data.tobytes())


# ------------------------------------------------------------------ instruments

def pluck(f, dur, bright=0.6, decay=3.0, harm=12, body=0.0):
    t = t_of(dur)
    out = np.zeros_like(t)
    for k in range(1, harm + 1):
        if f * k > SR / 2.3:
            break
        amp = bright ** (k - 1) / k ** 0.6
        out += amp * np.sin(TAU * f * k * t + rng.uniform(0, TAU)) * np.exp(-t * decay * (1 + 0.4 * (k - 1)))
    if body:
        out += body * np.sin(TAU * 110 * t) * np.exp(-t * 18)
    out *= np.minimum(1, t / 0.002)
    out[-200:] *= np.linspace(1, 0, 200)
    return out


def glide_phase(freqs):
    return TAU * np.cumsum(freqs) / SR


def steel(f, dur, slide_from=-2):
    """Hawaiian steel guitar: slides into the note, sings with vibrato."""
    t = t_of(dur)
    contour = f * 2 ** ((slide_from * np.exp(-t / 0.05)) / 12)
    vib = 1 + 0.004 * np.sin(TAU * 5.5 * t) * np.minimum(1, t / 0.3)
    ph = glide_phase(contour * vib)
    sig = np.sin(ph) + 0.45 * np.sin(2 * ph) + 0.2 * np.sin(3 * ph) + 0.08 * np.sin(4 * ph)
    return sig * np.exp(-t * 1.1) * np.minimum(1, t / 0.01) * env(len(t), 0.005, 0.08)


def reed(f, dur, vib=0.0):
    """Accordion-like reed: two detuned bright voices."""
    t = t_of(dur)
    out = np.zeros_like(t)
    v = 1 + vib * np.sin(TAU * 5.0 * t)
    for det in (1.0, 1.0045):
        ph = glide_phase(np.full_like(t, f * det) * v)
        for k in range(1, 12):
            if f * k > SR / 2.3:
                break
            out += np.sin(k * ph) / k ** 1.1
    return out * env(len(t), 0.03, 0.06) * 0.25


def flute(f, dur, scoop=True, breath=0.25):
    t = t_of(dur)
    c = f * (2 ** ((-1.0 * np.exp(-t / 0.12)) / 12) if scoop else np.ones_like(t))
    vib = 1 + 0.006 * np.sin(TAU * 5.2 * t) * np.clip((t - 0.25) / 0.4, 0, 1)
    ph = glide_phase(c * vib)
    tone = np.sin(ph) + 0.25 * np.sin(2 * ph) + 0.06 * np.sin(3 * ph)
    noise = fft_filter(rng.standard_normal(len(t)), f * 0.8, f * 3.0) * breath
    e = env(len(t), 0.12, 0.2) * (0.85 + 0.15 * np.sin(TAU * 0.7 * t))
    return (tone + noise * (1.2 - np.minimum(1, t / 0.3))) * e * 0.5


def bell(f, dur, ratios=(1.0, 2.76, 5.40, 8.93), decays=(1.6, 3.0, 5.0, 8.0), amps=(1.0, 0.5, 0.25, 0.12)):
    t = t_of(dur)
    out = np.zeros_like(t)
    for r, d, a in zip(ratios, decays, amps):
        if f * r < SR / 2.3:
            out += a * np.sin(TAU * f * r * t) * np.exp(-t * d)
    return out * np.minimum(1, t / 0.002)


def saron(f, dur=1.6):
    return bell(f, dur, (1.0, 2.0, 2.92, 4.2), (1.2, 2.4, 4.0, 7.0), (1.0, 0.18, 0.3, 0.1))


def bonang(f, dur=1.2):
    return bell(f, dur, (1.0, 1.52, 3.0, 4.6), (2.2, 3.5, 5.0, 8.0), (1.0, 0.35, 0.2, 0.08))


def gong(f=62, dur=5.0):
    t = t_of(dur)
    out = (np.sin(TAU * f * t) + 0.8 * np.sin(TAU * f * 1.012 * t) + 0.3 * np.sin(TAU * f * 2.01 * t)
           + 0.15 * np.sin(TAU * f * 2.98 * t))
    strike = fft_filter(rng.standard_normal(len(t)), 80, 1500) * np.exp(-t * 30) * 0.4
    return (out * np.exp(-t * 0.7) + strike) * np.minimum(1, t / 0.01) * 0.6


def drum(f0=110, f1=50, dur=0.6, noise=0.4, decay=6.0):
    t = t_of(dur)
    f = f1 + (f0 - f1) * np.exp(-t * 18)
    body = np.sin(glide_phase(f)) * np.exp(-t * decay)
    hit = fft_filter(rng.standard_normal(len(t)), 100, 3000) * np.exp(-t * 40) * noise
    return body + hit


def noise_hit(dur, lo, hi, decay):
    t = t_of(dur)
    return fft_filter(rng.standard_normal(len(t)), lo, hi) * np.exp(-t * decay)


def tambourine(dur=0.25):
    t = t_of(dur)
    jingles = sum(np.sin(TAU * f * t + rng.uniform(0, TAU)) for f in (5100, 6300, 7400, 8800)) * 0.15
    return (noise_hit(dur, 5000, 12000, 18) + jingles * np.exp(-t * 14)) * 0.6


def pad(freqs, dur, attack=2.0, release=2.0):
    t = t_of(dur)
    out = np.zeros_like(t)
    for f in freqs:
        for det in (0.997, 1.0, 1.004):
            ph = TAU * f * det * t + rng.uniform(0, TAU)
            out += np.sin(ph) + np.sin(3 * ph) / 9 + np.sin(5 * ph) / 25
    out = fft_filter(out, None, 2500)
    e = np.minimum(1, t / attack) * np.minimum(1, (dur - t) / release)
    return out * np.clip(e, 0, 1) * 0.08


def bass(f, dur, decay=2.5):
    return pluck(f, dur, bright=0.35, decay=decay, harm=6)


def strum(chord, at, down=True, gain=1.0, dst=None, spread=0.018, dur=1.2, bright=0.55):
    notes = chord if down else list(reversed(chord))
    for i, m in enumerate(notes):
        add(dst, pluck(mtof(m), dur, bright=bright, decay=3.5), at + i * spread, gain * (1.0 if down else 0.7))


# ------------------------------------------------------------------ music
# Bouncy, happy, toy-box fun: oom-pah bass, hand claps, big melodic leaps, toy piano
# sparkle and slide-whistle accents -- each track keeps its region's instruments.

def kick():
    return drum(150, 45, 0.35, 0.12, 10)


def clap():
    out = np.zeros(int(0.25 * SR))
    for k, g in enumerate((0.7, 0.9, 1.0)):
        add(out, noise_hit(0.2, 900, 3500, 22), k * 0.009, g)
    return out[:int(0.25 * SR)]


def shaker():
    return noise_hit(0.06, 5500, 13000, 55)


def woodblock(f=900):
    return bell(f, 0.15, (1.0, 2.4), (30, 45), (1.0, 0.3))


def toy(f, dur=0.8):
    return bell(f, dur, (1.0, 3.0, 6.1, 9.8), (5, 9, 14, 20), (1.0, 0.45, 0.2, 0.1))


def glock(f, dur=1.0):
    return bell(f, dur, (1.0, 2.76, 5.4), (3.0, 6.0, 10.0), (1.0, 0.25, 0.08))


def brass(f, dur):
    t = t_of(dur)
    ph = glide_phase(f * (1 + 0.03 * np.exp(-t / 0.03)) * (1 + 0.004 * np.sin(TAU * 6 * t)))
    out = sum(np.sin(k * ph) / k for k in range(1, 10) if f * k < SR / 2.3)
    return fft_filter(out, None, 3500) * env(len(t), 0.015, 0.06) * 0.4


def slide_whistle(f0, f1, dur):
    t = t_of(dur)
    f = f0 * (f1 / f0) ** (t / dur)
    ph = glide_phase(f * (1 + 0.01 * np.sin(TAU * 7 * t)))
    return (np.sin(ph) + 0.1 * np.sin(2 * ph)) * env(len(t), 0.02, 0.05) * 0.5


def bouncy_bass(x, root, at, beat, gain=0.5, pattern=(0, 12, 7, 12)):
    """Oom-pah octave-jumping bass: one note per beat."""
    for k, off in enumerate(pattern):
        add(x, bass(mtof(root + off), beat * 0.9, 7.0), at + k * beat, gain * (1.0 if k % 2 == 0 else 0.75))


def groove(x, at, beat, beats=4, claps=(1, 3), kicks=(0, 2), shake=True, clap_gain=0.35):
    for k in kicks:
        add(x, kick(), at + k * beat, 0.55)
    for k in claps:
        add(x, clap(), at + k * beat, clap_gain)
    if shake:
        for k in range(beats * 2):
            add(x, shaker(), at + k * beat / 2, 0.12 if k % 2 else 0.07)


def lead_line(x, notes, beat, inst, gain, sparkle=0.0, octave=12):
    for b0, ln, m in notes:
        add(x, inst(mtof(m), ln * beat), b0 * beat, gain)
        if sparkle:
            add(x, toy(mtof(m + octave), min(0.6, ln * beat + 0.2)), b0 * beat, sparkle)


def arp_melody(chords, bars, beats, motifs, top=72, step=0.5):
    """Bouncy chord-tone melody: per-bar motif of chord-tone indices (None = rest)."""
    out = []
    for bar in range(bars):
        tones = sorted(chords[bar % len(chords)])
        # chord tones stacked into the melody register
        pool = []
        for o in (-12, 0, 12, 24):
            pool += [t + o for t in tones]
        pool = sorted(set(p for p in pool if top - 7 <= p <= top + 14))
        mot = motifs[bar % len(motifs)]
        for k, idx in enumerate(mot):
            if idx is None:
                continue
            n = pool[min(max(idx, 0), len(pool) - 1)]
            ln = step * (2 if k == len(mot) - 1 and bar % 4 == 3 else 1)
            out.append((bar * beats + k * step, ln, n))
    return out


def music_hawaii():
    bpm = 128
    b = 60 / bpm
    prog = ["F", "Dm", "Bb", "C7", "F", "D7", "Gm", "C7", "Bb", "Bbm", "F", "D7", "G7", "C7", "F", "C7"]
    uke = {"F": [60, 65, 69, 72], "Dm": [62, 65, 69, 74], "Bb": [62, 65, 70, 74], "C7": [60, 64, 67, 70],
           "D7": [62, 66, 69, 72], "Gm": [62, 67, 70, 74], "Bbm": [61, 65, 70, 73], "G7": [62, 65, 67, 71]}
    roots = {"F": 41, "Dm": 38, "Bb": 46, "C7": 36, "D7": 38, "Gm": 43, "Bbm": 46, "G7": 43}
    L = len(prog) * 4 * b
    x = buf(L)
    for bar, ch in enumerate(prog):
        t0 = bar * 4 * b
        strum(uke[ch], t0, True, 0.2, x, 0.012, 0.5)
        for pos in (0.5, 1.5, 2.5, 3.5):  # bouncy off-beat "chunks"
            strum(uke[ch], t0 + pos * b, pos % 1 == 0.5 and pos != 1.5, 0.17, x, 0.008, 0.18, 0.7)
        bouncy_bass(x, roots[ch], t0, b, 0.5, (0, 12, 7, 12))
        groove(x, t0, b)
        add(x, drum(90, 60, 0.3, 0.2, 10), t0 + 1.5 * b, 0.2)  # ipu
    mel = [(0, .5, 72), (.5, .5, 74), (1, 1, 77), (2.5, .5, 76), (3, 1, 72),
           (4, .5, 74), (4.5, .5, 72), (5, 1, 69), (6, .5, 74), (6.5, 1.5, 77),
           (8, .5, 79), (8.5, .5, 77), (9, .5, 74), (9.5, .5, 70), (10, 1, 74), (11, 1, 77),
           (12, 1.5, 76), (13.5, .5, 74), (14, .5, 72), (14.5, .5, 70), (15, 1, 67),
           (16, .5, 72), (16.5, .5, 77), (17, .5, 81), (17.5, 1.5, 79), (19, 1, 77),
           (20, .5, 78), (20.5, .5, 79), (21, 1, 81), (22, 1, 78), (23, 1, 74),
           (24, .5, 79), (24.5, .5, 77), (25, .5, 74), (25.5, .5, 70), (26, 1, 74), (27, 1, 79),
           (28, 2, 76), (30, .5, 72), (30.5, .5, 74), (31, 1, 76),
           (32, 1, 77), (33, .5, 74), (33.5, 1.5, 77), (35, 1, 81),
           (36, 1, 80), (37, .5, 77), (37.5, 1.5, 73), (39, 1, 77),
           (40, .5, 76), (40.5, .5, 77), (41, 1, 81), (42, .5, 79), (42.5, .5, 77), (43, 1, 72),
           (44, .5, 74), (44.5, .5, 78), (45, 1, 81), (46, 2, 84),
           (48, .5, 83), (48.5, .5, 81), (49, .5, 79), (49.5, .5, 77), (50, 1, 74), (51, 1, 71),
           (52, .5, 72), (52.5, .5, 76), (53, .5, 79), (53.5, .5, 82), (54, 2, 84),
           (56, 1, 81), (57, .5, 77), (57.5, .5, 72), (58, 2, 77),
           (60, .5, 79), (60.5, .5, 76), (61, .5, 72), (61.5, .5, 70), (62, .5, 67), (62.5, 1.5, 72)]
    lead_line(x, mel, b, lambda f, d: steel(f, d + 0.15, -1.5 if d > b else -0.6), 0.34, 0.09)
    add(x, slide_whistle(600, 1400, 0.45), 31.4 * b, 0.25)
    add(x, slide_whistle(1400, 500, 0.5), 63.3 * b, 0.25)
    return finish_loop(reverb(x, 1.3, 0.18), L)


def music_iceland():
    bpm = 132
    b = 60 / bpm
    bars = 32  # 2/4 polka bars
    prog = ["G", "G", "D7", "D7", "G", "G", "C", "D7", "G", "G", "D7", "D7", "C", "D7", "G", "G"] * 2
    tones = {"G": [67, 71, 74], "D7": [66, 69, 72, 74], "C": [64, 67, 72]}
    roots = {"G": 43, "D7": 38, "C": 48}
    L = bars * 2 * b
    x = buf(L)
    for bar, ch in enumerate(prog):
        t0 = bar * 2 * b
        add(x, bass(mtof(roots[ch]), b * 0.8, 7), t0, 0.55)
        add(x, bass(mtof(roots[ch] + 7), b * 0.8, 7), t0 + b, 0.45)
        for k in (0.5, 1.5):  # "pah" stabs
            for m in tones[ch]:
                add(x, pluck(mtof(m - 12), 0.25, 0.6, 9.0), t0 + k * b, 0.12)
        add(x, kick(), t0, 0.45)
        add(x, kick(), t0 + b, 0.35)
        add(x, clap(), t0 + 0.5 * b, 0.22)
        add(x, clap(), t0 + 1.5 * b, 0.3)
        for k in range(8):  # sleigh-bell shimmer
            add(x, tambourine(0.1), t0 + k * b / 4, 0.08)
    motifs = [[0, 2, 4, 2], [4, 3, 2, 1], [1, 3, 5, 3], [5, None, 2, None]]
    mel = arp_melody([tones[c] for c in prog], bars, 2, motifs, 76, 0.5)
    lead_line(x, mel, b, lambda f, d: glock(f, d + 0.5), 0.3)
    lead_line(x, [(bb, ln, m - 12) for bb, ln, m in mel], b, lambda f, d: pluck(f, d + 0.2, 0.7, 4.0), 0.18)
    add(x, pad([mtof(m) for m in (55, 62, 67)], L + 2, 3, 3), 0, 0.35)
    add(x, slide_whistle(700, 1500, 0.4), (bars * 2 - 0.6) * b, 0.2)
    return finish_loop(reverb(x, 2.2, 0.25, 6000), L)


def music_italy():
    bar = 0.72         # fast 6/8 tarantella
    e8 = bar / 6
    form = (["D"] * 2 + ["A7"] * 4 + ["D"] * 2 + ["G"] * 2 + ["D"] * 2 + ["A7"] * 2 + ["D"] * 2) * 2
    chords = {"D": [62, 66, 69], "A7": [61, 64, 67, 69], "G": [62, 67, 71]}
    roots = {"D": (38, 45), "A7": (45, 40), "G": (43, 38)}
    L = len(form) * bar
    x = buf(L)
    motifs = [[0, 2, 4, 5, 4, 2], [5, 4, 3, 4, 2, 0], [1, 3, 5, 6, 5, 3], [2, 4, 6, None, 4, None]]
    mel = arp_melody([chords[c] for c in form], len(form), 6, motifs, 76, 1.0)
    for i, ch in enumerate(form):
        t0 = i * bar
        r1, r2 = roots[ch]
        add(x, reed(mtof(r1), e8 * 1.4), t0, 0.5)
        add(x, reed(mtof(r2), e8 * 1.4), t0 + 3 * e8, 0.45)
        for k in (1, 2, 4, 5):
            for m in chords[ch]:
                add(x, reed(mtof(m), e8 * 0.6), t0 + k * e8, 0.13)
        add(x, tambourine(), t0, 0.5)
        add(x, tambourine(), t0 + 3 * e8, 0.4)
        for k in (1, 2, 4, 5):
            add(x, tambourine(0.1), t0 + k * e8, 0.14)
        add(x, kick(), t0, 0.4)
        add(x, clap(), t0 + 3 * e8, 0.3)
    for b0, ln, m in mel:
        t = b0 * e8
        if ln > 1.0:  # mandolin tremolo on long notes
            for k in range(6):
                add(x, pluck(mtof(m), 0.2, 0.75, 7.0), t + k * e8 / 2, 0.22)
        else:
            add(x, pluck(mtof(m), 0.3, 0.78, 5.5), t, 0.38)
            add(x, toy(mtof(m + 12), 0.3), t, 0.05)
    add(x, slide_whistle(500, 1300, 0.35), L - 0.45, 0.22)
    return finish_loop(reverb(x, 1.0, 0.14), L)


def music_japan():
    bpm = 136
    b = 60 / bpm
    prog = ["C", "Am", "F", "G", "C", "Am", "Dm", "G", "F", "G", "Em", "Am", "F", "G", "C", "C"]
    tones = {"C": [60, 64, 67], "Am": [57, 60, 64], "F": [57, 60, 65], "G": [55, 59, 62], "Dm": [57, 62, 65], "Em": [55, 59, 64]}
    roots = {"C": 36, "Am": 45, "F": 41, "G": 43, "Dm": 38, "Em": 40}
    penta = [60, 62, 64, 67, 69, 72, 74, 76, 79, 81, 84]
    L = len(prog) * 4 * b
    x = buf(L)
    riff = [0, 2, 4, 2, 5, 4, 2, 3]  # koto 8th-note riff (pentatonic steps)
    for bar, ch in enumerate(prog):
        t0 = bar * 4 * b
        base = penta.index(min(penta, key=lambda p: abs(p - tones[ch][0] - 12)))
        for k, step in enumerate(riff):
            m = penta[min(base + step, len(penta) - 1)] - 12
            add(x, pluck(mtof(m), 0.5, 0.78, 4.0, 10), t0 + k * b / 2 + (0.04 * b if k % 2 else 0), 0.2)
        bouncy_bass(x, roots[ch], t0, b, 0.5, (0, 12, 0, 12))
        add(x, drum(120, 55, 0.5, 0.3, 6), t0, 0.5)          # taiko
        add(x, drum(120, 55, 0.5, 0.3, 6), t0 + 2.5 * b, 0.4)
        add(x, clap(), t0 + b, 0.3)
        add(x, clap(), t0 + 3 * b, 0.3)
        for k in range(4):
            add(x, woodblock(1100), t0 + k * b + b / 2, 0.12)
        if bar % 4 == 3:
            for k in range(4):
                add(x, drum(160, 70, 0.3, 0.3, 9), t0 + 3 * b + k * b / 4, 0.25)  # taiko roll
    mot = [[5, 4, 5, 7], [6, None, 4, 3], [2, 3, 4, 7], [8, 7, 5, None]]
    mel = []
    for bar in range(len(prog)):
        for k, idx in enumerate(mot[bar % 4]):
            if idx is not None:
                hop = 1 if bar >= 8 else 0
                mel.append((bar * 4 + k, 0.9, penta[min(idx + hop, len(penta) - 1)]))
    lead_line(x, mel, b, lambda f, d: flute(f, d + 0.1, False, 0.15), 0.32, 0.07)
    add(x, slide_whistle(800, 1600, 0.4), (len(prog) * 4 - 0.6) * b, 0.2)
    return finish_loop(reverb(x, 1.6, 0.22), L)


def music_indonesia():
    bpm = 126
    b = 60 / bpm
    scale = [62, 64, 66, 69, 71, 74, 76, 78, 81, 83]  # bright D pentatonic (slendro-flavoured)
    cycles = [[0, 2, 1, 2, 4, 3, 2, 0], [2, 4, 5, 4, 3, 2, 1, 2], [4, 5, 7, 5, 4, 2, 3, 4], [5, 4, 2, 1, 2, 3, 1, 0]]
    roots = [38, 43, 45, 38]
    n_cycles = 8
    L = n_cycles * 8 * b
    x = buf(L)
    for c in range(n_cycles):
        cyc = cycles[c % 4]
        t0 = c * 8 * b
        for k, deg in enumerate(cyc):
            f = mtof(scale[deg])
            add(x, saron(f, 1.0), t0 + k * b, 0.36)
            nxt = mtof(scale[cyc[(k + 1) % 8]])
            for s, ff in enumerate((f * 2, nxt * 2, f * 2, nxt * 2)):  # bonang interlock
                add(x, bonang(ff, 0.6), t0 + k * b + s * b / 4, 0.12)
            add(x, bass(mtof(roots[c % 4] + (12 if k % 2 else 0)), b * 0.8, 7), t0 + k * b, 0.45)
            add(x, drum(95, 70, 0.25, 0.15, 14), t0 + k * b + (b / 2 if k % 2 else 0), 0.25)  # kendang
            if k % 2 == 1:
                add(x, clap(), t0 + k * b, 0.28)
            add(x, shaker(), t0 + k * b + b / 2, 0.1)
        add(x, kick(), t0, 0.5)
        add(x, kick(), t0 + 4 * b, 0.4)
        add(x, gong(mtof(scale[0] - 24), 3.0), t0, 0.45)
        add(x, toy(mtof(scale[cyc[0]] + 12), 0.5), t0 + 7.5 * b, 0.12)
    add(x, slide_whistle(600, 1400, 0.4), L - 0.5, 0.2)
    return finish_loop(reverb(x, 1.8, 0.22), L)


def music_menu():
    bpm = 140
    b = 60 / bpm
    prog = [("Bb", 46), ("Gm", 43), ("Eb", 39), ("F7", 41)] * 4
    tones = {"Bb": [70, 74, 77], "Gm": [67, 70, 74], "Eb": [67, 70, 75], "F7": [65, 69, 72, 75]}
    L = len(prog) * 4 * b
    x = buf(L)
    motifs = [[0, 2, 4, 5, None, 4, 2, 4], [5, 4, None, 2, 3, None, 1, 2], [2, 4, 6, 4, 5, None, 3, None], [4, 3, 2, 1, 0, None, 5, None]]
    mel = arp_melody([tones[c] for c, _ in prog], len(prog), 4, motifs, 77, 0.5)
    for bar, (ch, root) in enumerate(prog):
        t0 = bar * 4 * b
        bouncy_bass(x, root, t0, b, 0.5, (0, 7, 12, 7))
        groove(x, t0, b)
        for pos in (0.5, 2.5):
            for m in tones[ch]:
                add(x, brass(mtof(m - 12), b * 0.4), t0 + pos * b, 0.12)
    lead_line(x, mel, b, lambda f, d: toy(f, d + 0.4), 0.32)
    lead_line(x, [(bb, ln, m - 12) for bb, ln, m in mel], b, lambda f, d: pluck(f, d + 0.1, 0.7, 5.0), 0.15)
    for bar in (3, 7, 11, 15):
        add(x, slide_whistle(500 if bar % 8 == 3 else 1500, 1500 if bar % 8 == 3 else 500, 0.4), (bar * 4 + 3.3) * b, 0.2)
    return finish_loop(reverb(x, 1.0, 0.15), L)


# ------------------------------------------------------------------ ambience (loops)

def waves(L):
    t = t_of(L)
    n = fft_filter(rng.standard_normal(len(t)), 80, 1800)
    swell = 0.55 + 0.45 * np.sin(TAU * t / 6.5) ** 2 * (0.7 + 0.3 * np.sin(TAU * t / 17))
    return n * swell * 0.5


def chirp(f0, f1, dur):
    t = t_of(dur)
    f = f0 + (f1 - f0) * (t / dur)
    return np.sin(glide_phase(f)) * np.sin(np.pi * t / dur) ** 2


def amb_birds(L, kind):
    x = buf(L)
    count = int(L * (1.2 if kind == "jungle" else 0.6))
    for i in range(count):
        at = rng.uniform(0, L)
        if kind == "jungle" and rng.random() < 0.3:
            for k in range(3):  # whooping call
                add(x, chirp(900, 1600, 0.18) + 0.3 * chirp(1800, 3200, 0.18), at + k * 0.22, 0.12)
        else:
            f = rng.uniform(2500, 4500)
            for k in range(rng.integers(2, 5)):
                add(x, chirp(f, f * rng.uniform(0.7, 1.4), 0.07), at + k * 0.09, 0.08)
    return x


def amb_cicadas(L):
    t = t_of(L)
    n = fft_filter(rng.standard_normal(len(t)), 4500, 7500)
    pulse = 0.5 + 0.5 * np.sin(TAU * 45 * t)
    swell = 0.4 + 0.6 * np.clip(np.sin(TAU * t / 9.0), 0, 1)
    return n * pulse * swell * 0.25


def amb_wind(L):
    t = t_of(L)
    n = fft_filter(rng.standard_normal(len(t)), 150, 900)
    howl = 0.35 + 0.65 * (0.5 + 0.5 * np.sin(TAU * t / 7.3)) * (0.6 + 0.4 * np.sin(TAU * t / 3.1 + 1))
    return n * howl * 0.6


def ambience(region):
    L = 24.0
    x = buf(L)
    add(x, waves(L + 4), 0, 0.6)
    if region == "hawaii":
        add(x, amb_birds(L, "tropical"), 0, 1.0)
    elif region == "iceland":
        add(x, amb_wind(L + 4), 0, 0.9)
    elif region in ("italy", "japan"):
        add(x, amb_cicadas(L + 4), 0, 0.8)
        add(x, amb_birds(L, "tropical"), 0, 0.5)
    else:
        add(x, amb_cicadas(L + 4), 0, 0.5)
        add(x, amb_birds(L, "jungle"), 0, 1.0)
    return finish_loop(x, L, 0.5)


# ------------------------------------------------------------------ sound effects

def voice(pitch_curve, vowel, dur, buzz=1.0, vib=(0, 0)):
    t = t_of(dur)
    f = pitch_curve(t) * (1 + vib[1] * np.sin(TAU * vib[0] * t))
    ph = glide_phase(f)
    src = np.zeros_like(t)
    for k in range(1, 30):
        src += np.sin(k * ph) / k ** buzz
    vowels = {
        "a": [(800, 90, 1.0), (1200, 110, 0.6), (2600, 160, 0.25)],
        "e": [(400, 70, 1.0), (2200, 120, 0.6), (2900, 160, 0.3)],
        "o": [(450, 70, 1.0), (800, 90, 0.5), (2500, 160, 0.1)],
        "u": [(320, 60, 1.0), (700, 90, 0.35), (2400, 160, 0.05)],
        "nasal": [(300, 80, 1.0), (1000, 120, 0.4), (2300, 200, 0.15)],
    }
    out = formants(src, vowels[vowel])
    return out * env(len(t), 0.02, 0.08)


def sfx_all():
    s = {}
    s["hop"] = mix(chirp(250, 700, 0.18) * 0.6, noise_hit(0.18, 600, 3000, 10) * 0.3)
    t = t_of(0.3)
    s["splat"] = mix(drum(160, 60, 0.3, 0.6, 14), fft_filter(rng.standard_normal(len(t)), 200, 1500) * np.exp(-t * 18) * 0.6)
    s["ignite"] = mix(noise_hit(0.5, 300, 6000, 7) * 0.8, drum(220, 90, 0.25, 0.3, 16) * 0.5)
    crack = buf(4.0)
    for i in range(140):
        add(crack, noise_hit(rng.uniform(0.01, 0.04), 800, 9000, 120), rng.uniform(0, 4.0), rng.uniform(0.2, 1.0))
    add(crack, fft_filter(rng.standard_normal(int(4.4 * SR)), 100, 700), 0, 0.25)
    s["fire_loop"] = finish_loop(crack, 4.0, 0.7)
    sz = fft_filter(rng.standard_normal(int(3.0 * SR)), 2500, 11000)
    sz *= 0.75 + 0.25 * np.sin(TAU * 13 * t_of(3.0))
    s["sizzle_loop"] = finish_loop(np.concatenate([sz, np.zeros(SR)]), 3.0, 0.6)
    s["steam"] = noise_hit(0.9, 2000, 10000, 3.5) * 0.7
    s["ice_bonk"] = mix(bell(900, 0.5, (1.0, 2.3, 4.1), (9, 14, 20), (1.0, 0.5, 0.3)), drum(300, 150, 0.2, 0.3, 20) * 0.6)
    s["ice_land"] = mix(bell(1300, 0.6, (1.0, 2.7, 5.2), (7, 11, 16), (0.6, 0.4, 0.3)), noise_hit(0.15, 2000, 9000, 30) * 0.4)
    s["bonk"] = mix(drum(500, 200, 0.35, 0.2, 10), bell(1200, 0.4, (1.0, 2.6), (10, 16), (0.5, 0.3)))
    s["splash"] = noise_hit(0.6, 300, 5000, 6) * 0.7
    rot = buf(2.0)
    for i in range(24):
        add(rot, mix(noise_hit(0.06, 60, 600, 35), drum(70, 50, 0.08, 0.0, 30) * 0.8), i * 2.0 / 24, 0.9)
    add(rot, fft_filter(rng.standard_normal(int(2.4 * SR)), 1500, 5000), 0, 0.05)
    s["heli_loop"] = finish_loop(rot, 2.0, 0.8)
    sir = np.concatenate([np.sin(TAU * 960 * t_of(0.5)), np.sin(TAU * 770 * t_of(0.5))])
    sir = sir + 0.3 * np.sign(sir)
    s["siren_loop"] = normalize(fft_filter(sir, 300, 4000), 0.5)
    s["spray_loop"] = finish_loop(np.concatenate([fft_filter(rng.standard_normal(int(2.0 * SR)), 900, 7000), np.zeros(SR)]), 2.0, 0.5)
    s["truck_melt"] = mix(bell(180, 1.2, (1.0, 2.13, 3.4, 5.9), (2, 3, 5, 7), (1, 0.6, 0.4, 0.3)), noise_hit(1.2, 200, 5000, 3) * 0.7)
    s["scream"] = voice(lambda t: 520 + 160 * np.sin(np.pi * np.clip(t / 0.7, 0, 1)), "a", 0.75, 1.0, (7, 0.03))
    s["eek"] = voice(lambda t: 900 + 400 * (t / 0.35), "e", 0.35, 0.9, (9, 0.02))
    oink = buf(0.6)
    for k in range(2):
        add(oink, mix(voice(lambda t: 140 - 60 * t / 0.16, "nasal", 0.16, 0.6), noise_hit(0.16, 200, 1200, 10) * 0.3), k * 0.22, 1)
    s["oink"] = oink[:int(0.6 * SR)]
    cl = buf(0.9)
    for k in range(3):
        add(cl, voice(lambda t: 700 - 250 * t / 0.08, "a", 0.08, 0.7), k * 0.13, 0.8)
    add(cl, voice(lambda t: 760 - 300 * t / 0.3, "a", 0.3, 0.7), 0.42, 1)
    s["cluck"] = cl[:int(0.9 * SR)]
    s["baa"] = voice(lambda t: 330 + 0 * t, "e", 0.7, 0.8, (7, 0.06))
    s["whinny"] = voice(lambda t: 700 + 400 * np.sin(np.pi * np.clip(t / 1.0, 0, 1)), "e", 1.0, 0.9, (12, 0.05))
    ho = buf(1.2)
    for k, (f, v) in enumerate(((420, "u"), (480, "u"), (760, "a"), (820, "a"))):
        add(ho, voice(lambda t, f=f: f + 200 * t / 0.18, v, 0.18, 1.2), k * 0.22, 1)
    s["hoot"] = ho[:int(1.2 * SR)]
    s["hiss"] = noise_hit(0.7, 2500, 9000, 4) * env(int(0.7 * SR), 0.1, 0.2) * 0.8
    s["growl"] = voice(lambda t: 110 + 0 * t, "o", 0.6, 0.5, (25, 0.15))
    s["squeak"] = voice(lambda t: 1300 - 300 * t / 0.25, "e", 0.25, 0.8)
    s["stone"] = mix(drum(140, 70, 0.6, 0.9, 7), noise_hit(0.4, 100, 900, 10))
    tt = t_of(3.5)
    s["eruption"] = mix(fft_filter(rng.standard_normal(len(tt)), 20, 400) * np.exp(-tt * 1.2) * 1.5,
                        drum(80, 30, 3.5, 0.0, 1.4) * 1.2)
    rum = fft_filter(rng.standard_normal(int(6.0 * SR)), 20, 220)
    rum *= 0.7 + 0.3 * np.sin(TAU * 0.9 * t_of(6.0))
    s["rumble_loop"] = finish_loop(np.concatenate([rum, np.zeros(SR)]), 6.0, 0.8)
    disc = buf(1.6)
    for i, m in enumerate((79, 84, 88, 91)):
        add(disc, bell(mtof(m), 1.2, (1.0, 3.0), (3.0, 6.0), (1.0, 0.2)), i * 0.09, 1.0)
    s["discover"] = disc[:int(1.6 * SR)]
    s["ping"] = bell(mtof(88), 0.6, (1.0, 2.0), (6, 10), (1.0, 0.2)) * 0.7
    s["ui_move"] = bell(mtof(84), 0.15, (1.0,), (25,), (1.0,)) * 0.5
    s["ui_click"] = mix(bell(mtof(79), 0.3, (1.0, 2.0), (12, 18), (1.0, 0.3)), noise_hit(0.05, 1000, 6000, 60) * 0.3)
    s["alarm"] = np.concatenate([np.sign(np.sin(TAU * 880 * t_of(0.15))) * 0.3, np.zeros(int(0.05 * SR))] * 4)
    win = buf(3.0)
    for i, m in enumerate((72, 76, 79, 84)):
        add(win, mix(pluck(mtof(m), 1.5, 0.7, 2.0), bell(mtof(m), 1.5, (1.0, 2.0), (2, 4), (0.5, 0.2))), i * 0.14, 0.6)
    for m in (72, 76, 79, 84, 88):
        add(win, pluck(mtof(m), 2.2, 0.6, 1.5), 0.7, 0.35)
    s["win"] = reverb(win[:int(3.0 * SR)], 1.5, 0.25)
    lose = buf(2.6)
    for i, m in enumerate((67, 66, 65)):
        add(lose, reed(mtof(m), 0.45, 0.01), i * 0.5, 0.8)
    add(lose, reed(mtof(64), 1.1, 0.03), 1.5, 0.9)
    s["lose"] = lose[:int(2.6 * SR)]
    return s


# ------------------------------------------------------------------ main

def main():
    if "--legacy" not in sys.argv:
        print("Superseded by tools/music/compose.py (music) and tools/music/sfx.py (effects).")
        print("Running this would overwrite the new soundtrack; pass --legacy to force.")
        return
    out = sys.argv[1] if len(sys.argv) > 1 else "audio"
    os.makedirs(out, exist_ok=True)
    tracks = {
        "music_hawaii": music_hawaii, "music_iceland": music_iceland, "music_italy": music_italy,
        "music_japan": music_japan, "music_indonesia": music_indonesia, "music_menu": music_menu,
    }
    for name, fn in tracks.items():
        write(os.path.join(out, name + ".wav"), fn())
        print("wrote", name)
    for region in ("hawaii", "iceland", "italy", "japan", "indonesia"):
        write(os.path.join(out, "amb_" + region + ".wav"), ambience(region))
        print("wrote amb_" + region)
    for name, sig in sfx_all().items():
        write(os.path.join(out, "sfx_" + name + ".wav"), normalize(sig, 0.85))
    print("wrote sound effects")


if __name__ == "__main__":
    main()
