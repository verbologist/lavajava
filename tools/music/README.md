# LavaJava soundtrack & sound effects

Rebuild everything (about 15 seconds):

    python tools/music/compose.py audio   # music (6 tracks)
    python tools/music/sfx.py audio       # effects + ambience

Needs, in `tools/third_party/` (not in git):
- FluidSynth 2.6 (LGPL) — https://github.com/FluidSynth/fluidsynth/releases
- GeneralUser GS v2.0.3 SoundFont by S. Christian Collins — free for any use, incl. commercial
- Kenney audio packs (CC0): impact-sounds, interface-sounds, rpg-audio, casino-audio
- `tunes/scores.txt` — public-domain melodies (Funiculì from it.wikipedia, Sōran Bushi from ja.wikipedia)

Each region's track arranges a public-domain tune around one original LavaJava leitmotif:
Italy = Funiculì, Funiculà (Denza, 1880) · Japan = Sōran Bushi (folk) ·
Iceland = Á Sprengisandi (Kaldalóns, d. 1946) · Hawaii = Aloha ʻOe (Liliʻuokalani, 1884) ·
Indonesia = Rasa Sayang (Maluku folk tune; IMSLP melody sheet by Stefan Adams, CC BY 4.0).
