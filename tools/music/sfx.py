"""
LavaJava sound effects & ambience.
- Sampled effects and instrument "cartoon voices" rendered from GeneralUser GS (FluidSynth)
- Recorded CC0 foley/impacts/UI from Kenney packs, copied as random-pick variants

  python tools/music/sfx.py <audio_dir>
"""
import glob
import os
import shutil
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import compose as C  # noqa: E402
import midi as M  # noqa: E402
import render  # noqa: E402
from midi import Song  # noqa: E402

KENNEY = os.path.join(HERE, "..", "third_party", "kenney")

THUNDER = (2, 122)
RAIN = (1, 122)
WIND = (3, 122)
HOWL = (11, 122)
STREAM = (4, 122)
BUBBLES = (5, 122)
SEASHORE = (0, 122)
BIRDS = (0, 123)
BIRDS2 = (3, 123)
HELI = (0, 125)
SIREN = (5, 125)
SCREAM = (2, 126)
APPLAUSE = (0, 126)
WINDCHIME = (5, 124)
REV_CYMBAL = (0, 119)
BREATH = (0, 121)
MUTED_TPT = (0, 59)
TROMBONE = (0, 57)
TRUMPET = (0, 56)
OCARINA = (0, 79)
WOODBLOCK = (0, 115)
TUBULAR = (0, 14)
TIMPANI = (0, 47)
BASS_DRUM = (8, 116)
EXPLOSION = (3, 127)
BURST = (9, 125)
DEBRIS = (4, 125)
JET = (7, 125)
CYMBAL = (11, 119)
GUNSHOT = (0, 127)
PUNCH = (3, 126)
BASSOON = (0, 70)


RUMBLY = {"lowpass": 700.0, "bass_boost_db": 9.0, "bass_hz": 110.0}


def one(name, out, build, bpm=120, loop_beats=None, eq_opts=None, **fx):
    s = Song(bpm, seed=hash(name) & 0xFFFF)
    build(s)
    render.render_song(s, name, out, loop_beats=loop_beats, eq_opts=eq_opts, **fx)
    print("rendered", name)


def inst(s, ch, prog, vol=110, pan=64, reverb=20):
    s.program(ch, prog[1], prog[0], volume=vol, pan=pan, reverb=reverb)


def bendline(s, ch, at, dur, start, end, steps=12, rng=2.0):
    for k in range(steps + 1):
        f = k / steps
        s.bend(ch, start + (end - start) * f, at + dur * f, rng)


# ---------------------------------------------------------------- rendered effects

def build_all(out):
    def heli(s):
        inst(s, 0, HELI, 120)
        s.note(0, 0, 8.5, 60, 110, human=False, legato=1.0)
    one("sfx_heli_loop", out, heli, 120, loop_beats=8)

    def siren(s):
        inst(s, 0, SIREN, 112)
        s.note(0, 0, 8.5, 64, 110, human=False, legato=1.0)
    one("sfx_siren_loop", out, siren, 120, loop_beats=8)

    def spray(s):
        inst(s, 0, STREAM, 120)
        inst(s, 1, RAIN, 90)
        s.note(0, 0, 8.5, 72, 110, human=False, legato=1.0)
        s.note(1, 0, 8.5, 76, 90, human=False, legato=1.0)
    one("sfx_spray_loop", out, spray, 120, loop_beats=8)

    def fire(s):   # crackling: applause pitched up + low rain roar
        inst(s, 0, APPLAUSE, 110)
        inst(s, 1, RAIN, 80)
        s.note(0, 0, 8.5, 84, 100, human=False, legato=1.0)
        s.note(1, 0, 8.5, 48, 90, human=False, legato=1.0)
    one("sfx_fire_loop", out, fire, 120, loop_beats=8)

    def sizzle(s):
        inst(s, 0, RAIN, 115)
        inst(s, 1, BUBBLES, 90)
        s.note(0, 0, 8.5, 90, 110, human=False, legato=1.0)
        s.note(1, 0, 8.5, 72, 80, human=False, legato=1.0)
    one("sfx_sizzle_loop", out, sizzle, 120, loop_beats=8)

    # ---- ERUPTION: sampled explosions, debris, roar (full range, loud)
    def rumble(s):  # the volcano's roar while lava pours out
        inst(s, 0, JET, 120)
        inst(s, 1, SEASHORE, 110)
        inst(s, 2, THUNDER, 115, reverb=50)
        inst(s, 3, BASS_DRUM, 110, reverb=60)
        s.note(0, 0, 12.5, 36, 115, human=False, legato=1.0)
        s.note(1, 0, 12.5, 40, 110, human=False, legato=1.0)
        for k in range(6):
            s.note(2, k * 2 + 0.3, 3.0, 40 + (k % 3) * 2, 112, human=False)
        for k in range(24):
            s.note(3, k * 0.5, 0.4, 35, 64 + (k % 4) * 10, human=False)
    one("sfx_rumble_loop", out, rumble, 120, loop_beats=12, loudness_db=-11.0,
        eq_opts={"highpass": 35.0, "lowpass": 5000.0, "bass_boost_db": 4.0, "bass_hz": 110.0})

    # Ten different explosion characters for the flood, each a different recipe.
    def deep_thud(s):        # huge, low, slow
        inst(s, 0, EXPLOSION, 127, reverb=70); inst(s, 1, BASS_DRUM, 127, reverb=70); inst(s, 2, THUNDER, 115, reverb=70)
        s.note(0, 0, 2.5, 40, 127, human=False); s.note(1, 0, 2.0, 28, 127, human=False); s.note(2, 0.2, 3.0, 36, 110, human=False)

    def sharp_crack(s):      # bright, snappy blast
        inst(s, 0, EXPLOSION, 127, reverb=45); inst(s, 1, GUNSHOT, 120, reverb=45); inst(s, 2, CYMBAL, 100, reverb=45)
        s.note(0, 0, 1.5, 66, 127, human=False); s.note(1, 0, 0.6, 58, 120, human=False); s.note(2, 0.01, 1.5, 72, 90, human=False)

    def double_blast(s):     # ba-BOOM
        inst(s, 0, EXPLOSION, 127, reverb=55); inst(s, 1, EXPLOSION, 127, reverb=55); inst(s, 2, TIMPANI, 120, reverb=55)
        s.note(0, 0, 1.5, 58, 115, human=False); s.note(1, 0.35, 2.0, 48, 127, human=False); s.note(2, 0.35, 1.5, 33, 127, human=False)

    def rolling(s):          # a boom that rolls on like thunder
        inst(s, 0, EXPLOSION, 125, reverb=70); inst(s, 1, THUNDER, 127, reverb=80); inst(s, 2, TIMPANI, 110, reverb=70)
        s.note(0, 0, 2.0, 50, 120, human=False); s.note(1, 0.1, 5.0, 40, 127, human=False)
        for k in range(12):
            s.note(2, 0.2 + k * 0.11, 0.2, 35 + (k % 2) * 2, 110 - k * 6, human=False)

    def debris(s):           # blast + rocks and rubble raining down
        inst(s, 0, EXPLOSION, 127, reverb=55); inst(s, 1, DEBRIS, 120, reverb=50); inst(s, 2, PUNCH, 100, reverb=40)
        s.note(0, 0, 1.6, 54, 125, human=False); s.note(1, 0.15, 1.8, 50, 120, human=False)
        for k in range(7):
            s.note(2, 0.5 + k * 0.13 + (k % 3) * 0.03, 0.2, 40 + (k * 7) % 12, 90 - k * 7, human=False)

    def whoosh_boom(s):      # sucking whoosh, then KABOOM
        inst(s, 0, REV_CYMBAL, 120, reverb=40); inst(s, 1, EXPLOSION, 127, reverb=60); inst(s, 2, BASS_DRUM, 127, reverb=60)
        s.note(0, 0, 0.9, 60, 120, human=False); s.note(1, 0.85, 2.0, 52, 127, human=False); s.note(2, 0.85, 1.5, 30, 127, human=False)

    def lava_bombs(s):       # a spray of smaller pops: lava bombs landing
        inst(s, 0, EXPLOSION, 115, reverb=50); inst(s, 1, GUNSHOT, 100, reverb=50); inst(s, 2, BUBBLES, 100, reverb=40)
        for k in range(6):
            s.note(0 if k % 2 == 0 else 1, k * 0.16 + (k % 2) * 0.04, 0.8, 60 + (k * 5) % 9, 118 - k * 5, human=False)
        s.note(2, 0.3, 1.2, 55, 90, human=False)

    def distant(s):          # far-off boom, muffled
        inst(s, 0, EXPLOSION, 110, reverb=100); inst(s, 1, THUNDER, 110, reverb=100)
        s.note(0, 0, 2.5, 44, 120, human=False); s.note(1, 0.05, 3.5, 34, 115, human=False)

    def burst_crackle(s):    # noisy burst with crackling sparks
        inst(s, 0, BURST, 127, reverb=50); inst(s, 1, EXPLOSION, 120, reverb=50); inst(s, 2, APPLAUSE, 110, reverb=40)
        s.note(0, 0, 0.8, 62, 127, human=False); s.note(1, 0.02, 1.5, 50, 118, human=False); s.note(2, 0.1, 1.6, 90, 110, human=False)

    def triple(s):           # BOOM-boom-BOOM
        inst(s, 0, EXPLOSION, 127, reverb=55); inst(s, 1, TIMPANI, 120, reverb=55)
        for k, (p, v) in enumerate(((52, 127), (60, 105), (46, 127))):
            s.note(0, k * 0.28, 1.6, p, v, human=False); s.note(1, k * 0.28, 1.0, 31 + k * 2, v, human=False)

    recipes = [deep_thud, sharp_crack, double_blast, rolling, debris, whoosh_boom, lava_bombs, distant, burst_crackle, triple]
    for v, build in enumerate(recipes):
        muffled = build is distant
        one(f"sfx_boom_{v + 1}", out, build, 120, loudness_db=-11.0 if muffled else -10.0,
            eq_opts={"highpass": 30.0, "bass_boost_db": 4.0, "bass_hz": 90.0, "lowpass": 900.0 if muffled else None})

    def brew(s):  # coffee maker gurgle: bubbles + trickle + soft hiss
        inst(s, 0, BUBBLES, 110)
        inst(s, 1, STREAM, 80)
        inst(s, 2, BREATH, 60)
        for k in range(8):
            s.note(0, k * 1.0 + (k % 3) * 0.2, 0.9, 60 + (k * 5) % 9, 100, human=False)
        s.note(1, 0, 8.5, 74, 80, human=False, legato=1.0)
        s.note(2, 0, 8.5, 90, 50, human=False, legato=1.0)
    one("sfx_brew_loop", out, brew, 120, loop_beats=8)

    def steam(s):
        inst(s, 0, BREATH, 120)
        inst(s, 1, REV_CYMBAL, 70)
        s.note(0, 0, 1.2, 84, 120, human=False)
        s.note(1, 0, 0.6, 60, 80, human=False)
    one("sfx_steam", out, steam, 120)

    def ignite(s):  # whoomp: reverse-cymbal swell into a soft timpani thump
        inst(s, 0, REV_CYMBAL, 90)
        inst(s, 1, TIMPANI, 100)
        s.note(0, 0, 0.35, 72, 100, human=False)
        s.note(1, 0.3, 0.6, 43, 110, human=False)
    one("sfx_ignite", out, ignite, 120)

    def eruption(s):  # the big one: double explosion, crash, roar
        inst(s, 0, EXPLOSION, 127, reverb=60)
        inst(s, 1, EXPLOSION, 127, reverb=60)
        inst(s, 2, BURST, 115, reverb=50)
        inst(s, 3, THUNDER, 120, reverb=70)
        inst(s, 4, JET, 110, reverb=50)
        inst(s, 5, TIMPANI, 120, reverb=60)
        inst(s, 6, CYMBAL, 110, reverb=60)
        inst(s, 7, DEBRIS, 100, reverb=50)
        s.note(0, 0, 2.5, 55, 127, human=False)
        s.note(1, 0.03, 2.5, 43, 127, human=False)
        s.note(2, 0.0, 1.0, 60, 110, human=False)
        s.note(5, 0.0, 2.0, 36, 127, human=False)
        s.note(6, 0.02, 3.0, 60, 115, human=False)
        s.note(7, 0.3, 1.5, 55, 100, human=False)
        s.note(1, 1.4, 2.5, 50, 120, human=False)      # second blast
        s.note(3, 0.6, 5.0, 43, 120, human=False)      # thunder tail
        s.note(4, 0.8, 5.0, 38, 105, human=False)      # roar
    one("sfx_eruption", out, eruption, 120, loudness_db=-9.0,
        eq_opts={"highpass": 30.0, "bass_boost_db": 4.0, "bass_hz": 90.0})

    def splash(s):
        inst(s, 0, BUBBLES, 120)
        inst(s, 1, STREAM, 100)
        s.note(0, 0, 0.8, 64, 120, human=False)
        s.note(1, 0, 0.6, 76, 100, human=False)
    one("sfx_splash", out, splash, 120)

    # --- people & cartoon animal voices (instruments, not beeps)
    def scream(s):
        inst(s, 0, SCREAM, 120)
        s.note(0, 0, 1.4, 60, 115, human=False)
    one("sfx_scream", out, scream, 120)

    def eek(s):
        inst(s, 0, SCREAM, 120)
        s.note(0, 0, 0.8, 70, 110, human=False)
    one("sfx_eek", out, eek, 120)

    def oink(s):   # muted trumpet "wonk-wonk"
        inst(s, 0, MUTED_TPT, 120)
        for k in range(2):
            s.note(0, k * 0.4, 0.3, 50, 112, human=False)
            bendline(s, 0, k * 0.4, 0.3, 1.0, -2.0, 6)
    one("sfx_oink", out, oink, 120)

    def cluck(s):  # woodblock bok-bok-bok + muted trumpet "bagawk"
        inst(s, 0, MUTED_TPT, 115)
        inst(s, 1, WOODBLOCK, 100)
        for k in range(3):
            s.note(1, k * 0.25, 0.15, 76, 100, human=False)
        s.note(0, 0.8, 0.5, 72, 110, human=False)
        bendline(s, 0, 0.8, 0.5, -2.0, 2.0, 8)
    one("sfx_cluck", out, cluck, 120)

    def baa(s):    # bassoon bleat with wobbly vibrato
        inst(s, 0, BASSOON, 120)
        s.note(0, 0, 1.1, 60, 115, human=False)
        for k in range(14):
            s.bend(0, 0.6 if k % 2 else -0.6, k * 0.07, 2.0)
    one("sfx_baa", out, baa, 120)

    def whinny(s):  # the classic trumpet horse whinny
        inst(s, 0, TRUMPET, 118)
        s.note(0, 0, 1.4, 79, 115, human=False)
        for k in range(18):
            base = 1.5 - k * 0.22
            s.bend(0, base + (0.7 if k % 2 else -0.7), k * 0.07, 12.0)
        s.cc(0, 101, 0, 0.0)
    one("sfx_whinny", out, whinny, 120)

    def hoot(s):   # ocarina "ooh ooh aah aah"
        inst(s, 0, OCARINA, 118)
        for k, p in enumerate((67, 69, 76, 79)):
            s.note(0, k * 0.3, 0.25, p, 110, human=False)
            bendline(s, 0, k * 0.3, 0.25, -1.5, 0.5, 4)
    one("sfx_hoot", out, hoot, 120)

    def hiss(s):
        inst(s, 0, BREATH, 120)
        s.note(0, 0, 1.0, 96, 110, human=False)
    one("sfx_hiss", out, hiss, 120)

    def growl(s):
        inst(s, 0, MUTED_TPT, 110)
        s.note(0, 0, 0.6, 43, 110, human=False)
        for k in range(10):
            s.bend(0, 0.4 if k % 2 else -0.4, k * 0.05)
    one("sfx_growl", out, growl, 120)

    def squeak(s):
        inst(s, 0, OCARINA, 110)
        s.note(0, 0, 0.25, 88, 110, human=False)
        bendline(s, 0, 0, 0.25, 0, 2.0, 5)
    one("sfx_squeak", out, squeak, 120)

    # --- musical signals in the soundtrack's language
    def alarm(s):  # fire-station bell
        inst(s, 0, TUBULAR, 120, reverb=50)
        for k in range(6):
            s.note(0, k * 0.25, 0.25, 84, 120 - k * 6, human=False)
    one("sfx_alarm", out, alarm, 120)

    def discover(s):  # first notes of the LavaJava theme on glockenspiel + harp
        inst(s, 0, C.GLOCK, 115, reverb=60)
        inst(s, 1, C.HARP, 100, reverb=60)
        for k, d in enumerate((-5, 0, 4, 7, 12)):
            s.note(0, k * 0.18, 0.6, 84 + d, 100, human=False)
            s.note(1, k * 0.18, 0.6, 72 + d, 90, human=False)
    one("sfx_discover", out, discover, 140)

    def win(s):  # LavaJava fanfare
        inst(s, 0, C.BRASS, 120, reverb=55)
        inst(s, 1, C.GLOCK, 100, reverb=60)
        inst(s, 2, TIMPANI, 110, reverb=50)
        s.program(M.DRUMS, 0, 128, volume=110, reverb=50)
        line = [(0, .5, -5), (.5, .5, 0), (1, .5, 4), (1.5, .5, 7), (2, 1, 9), (3, .5, 7), (3.5, .5, 9), (4, 3, 12)]
        for t, d, deg in line:
            s.chord(0, t, d, [60 + deg, 64 + deg, 67 + deg] if t == 4 else [60 + deg, 55 + deg], 112)
            s.note(1, t, d, 84 + deg, 96)
        for k in range(8):
            s.note(2, 3 + k * 0.125, 0.2, 43, 70 + k * 6, human=False)
        s.note(2, 4, 2, 36, 120, human=False)
        s.hit(M.CRASH, 4, 110)
    one("sfx_win", out, win, 132)

    def lose(s):  # sad trombone
        inst(s, 0, TROMBONE, 118, reverb=40)
        for k, p in enumerate((59, 58, 57)):
            s.note(0, k * 0.7, 0.65, p, 105, human=False)
        s.note(0, 2.1, 1.8, 56, 108, human=False)
        for k in range(16):
            s.bend(0, 0.35 if k % 2 else -0.35, 2.25 + k * 0.08)
    one("sfx_lose", out, lose, 100)

    # --- regional ambience loops
    amb = {
        "hawaii": [(SEASHORE, 52, 110), (BIRDS, 76, 70)],
        "iceland": [(HOWL, 48, 100), (SEASHORE, 45, 70), (WINDCHIME, 84, 30)],
        "italy": [(SEASHORE, 50, 95), (BIRDS2, 79, 55)],
        "japan": [(STREAM, 60, 80), (WINDCHIME, 88, 45), (BIRDS, 79, 45)],
        "indonesia": [(RAIN, 55, 50), (BIRDS2, 74, 80), (BIRDS, 81, 65), (STREAM, 57, 60)],
    }
    for region, layers in amb.items():
        def build(s, layers=layers):
            for ch, (prog, pitch, vel) in enumerate(layers):
                inst(s, ch, prog, 110, 30 + ch * 30, 40)
                s.note(ch, 0, 32.5, pitch, vel, human=False, legato=1.0)
        one("amb_" + region, out, build, 60, loop_beats=32)


# ---------------------------------------------------------------- recorded CC0 variants (Kenney)

KENNEY_MAP = {
    "ice_bonk": "kenney_impact-sounds/*/impactGlass_heavy_*.ogg",
    "ice_land": "kenney_impact-sounds/*/impactGlass_medium_*.ogg",
    "bonk": "kenney_impact-sounds/*/impactGlass_heavy_*.ogg",
    "truck_melt": "kenney_impact-sounds/*/impactMetal_heavy_*.ogg",
    "stone": "kenney_impact-sounds/*/impactMining_*.ogg",
    "splat": "kenney_impact-sounds/*/impactSoft_heavy_*.ogg",
    "hop": "kenney_impact-sounds/*/impactSoft_medium_*.ogg",
    "ui_move": "kenney_interface-sounds/*/tick_*.ogg",
    "ui_click": "kenney_interface-sounds/*/confirmation_*.ogg",
    "ping": "kenney_interface-sounds/*/glass_*.ogg",
}


def copy_kenney(out):
    for name, pattern in KENNEY_MAP.items():
        files = sorted(glob.glob(os.path.join(KENNEY, pattern)) + glob.glob(os.path.join(KENNEY, pattern.replace("/*/", "/"))))
        files = sorted(set(files))[:5]
        for i, f in enumerate(files):
            shutil.copy(f, os.path.join(out, f"sfx_{name}_{i + 1}.ogg"))
        print(f"kenney {name}: {len(files)} variants")


if __name__ == "__main__":
    out = sys.argv[1] if len(sys.argv) > 1 else "audio"
    build_all(out)
    copy_kenney(out)
