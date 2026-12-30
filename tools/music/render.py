"""
Render MIDI with FluidSynth + GeneralUser GS, then master it: seamless loop folding,
gentle bus compression, soft limiting and loudness normalization. 44.1 kHz stereo.
"""
import os
import subprocess
import wave

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
TP = os.path.join(HERE, "..", "third_party")
FLUID = os.path.join(TP, "fluidsynth", "fluidsynth-v2.6.4-win10-x64-cpp11", "bin", "fluidsynth.exe")
SF2 = os.path.join(TP, "GeneralUser-GS.sf2")
SR = 44100


def fluid(mid_path, wav_path, gain=0.45, room=0.55, damp=0.4, width=0.8, level=0.6):
    cmd = [FLUID, "-ni", "-q", "-r", str(SR), "-g", str(gain),
           "-o", f"synth.reverb.room-size={room}", "-o", f"synth.reverb.damp={damp}",
           "-o", f"synth.reverb.width={width}", "-o", f"synth.reverb.level={level}",
           "-o", "synth.polyphony=512",
           "-F", wav_path, SF2, mid_path]
    subprocess.run(cmd, check=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)


def read(path):
    with wave.open(path) as w:
        n = w.getnframes()
        ch = w.getnchannels()
        d = np.frombuffer(w.readframes(n), np.int16).astype(np.float64) / 32768.0
    return d.reshape(-1, ch)


def write(path, x):
    x = np.clip(x, -1, 1)
    with wave.open(path, "wb") as w:
        w.setnchannels(x.shape[1])
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes((x * 32767).astype(np.int16).tobytes())


def _envelope(x, attack=0.005, release=0.12):
    a = np.exp(-1 / (attack * SR))
    r = np.exp(-1 / (release * SR))
    lvl = np.abs(x).max(axis=1)
    # block-wise envelope follower (fast numpy approximation)
    block = 256
    nb = len(lvl) // block + 1
    peaks = np.array([lvl[i * block:(i + 1) * block].max(initial=0) for i in range(nb)])
    env = np.zeros(nb)
    e = 0.0
    for i, p in enumerate(peaks):
        e = p if p > e else e * (r ** block) + p * (1 - r ** block)
        env[i] = e
    return np.repeat(env, block)[:len(lvl)]


def master(x, target_rms_db=-15.0, ceiling=0.93, comp_threshold=0.35, ratio=2.5):
    # gentle bus compression
    env = _envelope(x)
    gain = np.ones_like(env)
    over = env > comp_threshold
    gain[over] = (comp_threshold + (env[over] - comp_threshold) / ratio) / env[over]
    x = x * gain[:, None]
    # loudness
    rms = np.sqrt(np.mean(x ** 2)) + 1e-9
    x *= 10 ** (target_rms_db / 20) / rms
    # soft-knee limiter
    x = np.tanh(x / ceiling) * ceiling
    return x


def eq(x, lowpass=None, bass_boost_db=0.0, bass_hz=120.0, highpass=None):
    """FFT EQ: gentle low-pass and/or a low-shelf boost (for rumbles and booms)."""
    n = len(x)
    size = 1 << (n - 1).bit_length()
    X = np.fft.rfft(x, size, axis=0)
    f = np.fft.rfftfreq(size, 1 / SR)
    g = np.ones_like(f)
    if lowpass:
        g /= np.sqrt(1 + (f / lowpass) ** 4)
    if highpass:
        g /= np.sqrt(1 + (highpass / np.maximum(f, 1.0)) ** 4)
    if bass_boost_db:
        g *= 1 + (10 ** (bass_boost_db / 20) - 1) / (1 + (f / bass_hz) ** 4)
    return np.fft.irfft(X * g[:, None], size, axis=0)[:n]


def fold_loop(x, loop_seconds):
    """Wrap everything after the loop point back onto the start (seamless reverb tails)."""
    L = int(round(loop_seconds * SR))
    out = x[:L].copy()
    tail = x[L:L * 2]
    out[:len(tail)] += tail
    return out


def render_song(song, name, out_dir, loop_beats=None, eq_opts=None, loudness_db=-15.0, **fx):
    """song: midi.Song. loop_beats: loop length (None = one-shot, trimmed)."""
    tmp_mid = os.path.join(out_dir, f"_{name}.mid")
    tmp_wav = os.path.join(out_dir, f"_{name}.raw.wav")
    song.write(tmp_mid)
    fluid(tmp_mid, tmp_wav, **fx)
    x = read(tmp_wav)
    if eq_opts:
        x = eq(x, **eq_opts)
    if loop_beats:
        x = fold_loop(x, loop_beats * 60.0 / song.bpm)
    else:
        # trim trailing silence
        nz = np.where(np.abs(x).max(axis=1) > 1e-4)[0]
        x = x[:nz[-1] + SR // 10] if len(nz) else x
    x = master(x, target_rms_db=loudness_db)
    out = os.path.join(out_dir, f"{name}.wav")
    write(out, x)
    os.remove(tmp_wav)
    os.remove(tmp_mid)
    return out
