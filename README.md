<p align="center"><img src="assets/brand/lavajava_logo.png" alt="LavaJava" width="520"></p>

<p align="center"><b>You are lava. Every island lives inside a coffee maker.<br>Burn the island, erupt the volcano, and brew the coffee.</b></p>

<p align="center"><a href="https://github.com/verbologist/lavajava/releases/download/v2.0/LavaJava-v2.0-windows.exe"><b>⬇ Windows</b></a> · <a href="https://github.com/verbologist/lavajava/releases/download/v2.0/LavaJava-v2.0-macos.zip"><b>⬇ macOS</b></a> · <a href="https://github.com/verbologist/lavajava/releases/download/v2.0/LavaJava-v2.0-android.apk"><b>⬇ Android</b></a> · <a href="https://github.com/verbologist/lavajava/releases">All releases</a></p>

![The café menu: five LavaJava coffee makers, each holding a miniature island](docs/screenshots/menu.jpg)

## The game

You're a grinning blob of molten lava oozing across five volcanic islands. Burn palms, huts, vineyards and pagodas to get hotter, bigger and faster. Water and ice cool you down, ponds quench you to stone, and fire trucks and ice-dropping helicopters are out to stop you. Burn 80% of the island and the volcano erupts, flooding everything in lava.

There's a catch: each island is a living miniature inside a coffee maker on a kitchen counter, and its volcano is the heater. Erupting it is how the coffee gets brewed.

| | |
|---|---|
| ![Kitchen intro: the Kona drip machine](docs/screenshots/intro.jpg) | ![Diving into the miniature volcano](docs/screenshots/dive.jpg) |
| Each level starts on the counter, outside the machine… | …then the camera dives into the miniature volcano. |

## Five regions, five coffees

| | |
|---|---|
| ![Hawaii](docs/screenshots/hawaii.jpg) | ![Iceland](docs/screenshots/iceland.jpg) |
| **Hawaii · Kona coffee.** Palm beaches, a luau and surf shacks, brewed in a drip machine. | **Iceland · iced coffee.** Glaciers, geysers and turf houses, thawed on a volcanic hot plate. |
| ![Italy](docs/screenshots/italy.jpg) | ![Japan](docs/screenshots/japan.jpg) |
| **Italy · espresso.** Vineyards, pasta and the ruins of an ancient Roman city. | **Japan · siphon coffee.** Cherry blossoms, a castle, an onsen and a snow-capped cone. |
| ![Indonesia](docs/screenshots/indonesia.jpg) | ![The eruption](docs/screenshots/eruption.jpg) |
| **Indonesia · kopi from Java.** Jungle, rice terraces and stilt villages, brewed in a percolator. | **The eruption.** Burn 80% and the volcano floods the island. |

Every region has seven local sights to discover and its own soundtrack, built on a beloved local tune: Aloha ʻOe, Á Sprengisandi, Funiculì Funiculà, Sōran Bushi and Rasa Sayang.

## The brew

When the island is burned, you're back in the kitchen and the machine brews for real, with the charred miniature glowing underneath as the heater. Each brewer works the way the real one does: the drip machine's water rises and showers over the grounds, the espresso gauge climbs to 9 bar, and the siphon pushes water up, then draws the coffee back down.

| | |
|---|---|
| ![Espresso brewing](docs/screenshots/brew_espresso.jpg) | ![Siphon brewing](docs/screenshots/brew_siphon.jpg) |
| ![Star rating](docs/screenshots/rating.jpg) | Then you get a star rating: one for brewing it, one for no meltdowns, and one for beating par time. |

## Controls

| | Keyboard and mouse | Xbox controller | Touch (Android) |
|---|---|---|---|
| Ooze | WASD | Left stick | Left thumb (joystick appears under it) |
| Camera | Mouse (click to capture) | Right stick | Drag with right thumb |
| Hop | Space | A | HOP button |
| Restart / menu | R / M | Back (menu) | ☰ button (menu) |

The game also has Settings (volumes, mouse sensitivity, invert camera, fullscreen) and Credits screens.

## Running it

- **Windows:** download the `.exe` from [Releases](https://github.com/verbologist/lavajava/releases) and run it. It's a single file with no installer. SmartScreen may warn because the game isn't code-signed; choose *More info → Run anyway*.
- **macOS:** download the `.zip` from [Releases](https://github.com/verbologist/lavajava/releases), unzip it and move `LavaJava.app` to Applications. It runs natively on Apple Silicon and Intel Macs. The app isn't notarized by Apple, so the first launch is blocked: open *System Settings → Privacy & Security* and click *Open Anyway* (or run `xattr -cr /Applications/LavaJava.app` in Terminal).
- **Android:** download the `.apk` from [Releases](https://github.com/verbologist/lavajava/releases) on your phone and open it. Android will ask you to allow your browser or file manager to *install unknown apps*. Needs Android 7.0 or later on a 64-bit phone or tablet with Vulkan graphics.
- **From source:** open the folder in [Godot 4.8](https://godotengine.org) and press Play.
- **Build:** `godot --headless --export-release "Windows Desktop" build/LavaJava.exe` or `godot --headless --export-release "macOS" build/LavaJava-mac.zip`, or `"Android" build/LavaJava.apk` (needs Godot's export templates; Android also needs Java 17, the Android SDK and a signing key).
- **Tests:** `godot --headless --path . res://tests/test_runner.tscn`

## Credits

Made with the Godot Engine. Music is original arrangements of public-domain melodies, rendered with FluidSynth and the GeneralUser GS SoundFont by S. Christian Collins. The Rasa Sayang melody is transcribed from the "Rasa Sayang(e) Tune" sheet by Stefan Adams (IMSLP), licensed [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/). Sound effects include Kenney's CC0 audio packs ([kenney.nl](https://kenney.nl)). The full list, with the engine's licence notices, is on the in-game Credits screen.
