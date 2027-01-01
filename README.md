# NES Apple Demo

A Nintendo Entertainment System emulator demo for iPhone, iPad, Mac and
Apple Vision Pro. The SwiftUI interface supports touch and keyboard
input. An Objective-C++ bridge connects the app to
the [RackNES core](https://github.com/Arhythmetic-Units/RackNES/tree/cadf3615ab27d2a0064564506c54fceebc955b98/src/nes),
adapted from [nes-py](https://github.com/Kautenja/nes-py).

## Explore the project

Open `NESDemo.xcodeproj` with `./main.sh open`. The [SwiftUI app](NESDemo/)
uses the display name **NES Demo**.
The `NES Demo iOS` target specifies iOS 17 and visionOS 1. The
`NES Demo macOS` target specifies macOS 14.

The app opens **Trash Dash** on first launch. After that it reopens the
last bundled or imported cartridge you selected. If that cartridge is
missing or cannot load, the app returns to **Trash Dash**.

Tap the controller button to switch cartridges, **Pause** to suspend play
or **Restart** to reload the current cartridge. The speaker button mutes
or restores the two pulse voices, triangle, noise and DMC sample playback
together. If audio is unavailable, use the same button to retry. See the
[demo controls](ROMs/README.md) for keyboard shortcuts and launch arguments.

Start in [NESApp.swift](NESDemo/NESApp.swift) for window creation, cartridge
loading and frame timing. See [ConsoleView.swift](NESDemo/ConsoleView.swift)
for controls and display layout. The [architecture overview](docs/architecture.md)
follows a button press through the bridge to the next frame.

## Clock and mixer

Use the sliders button to adjust speed continuously from 25% to 200%.
The clock also changes pitch. Each voice and the master output range from
silence to 200%. Tap a voice name to solo it and tap again to hear the mix.
Double-tap a slider (double-click on Mac) to return just that control to 100%.
**Reset** restores normal speed and levels without restarting the game.
Settings follow the current window across cartridge changes.

On iPhone, the controls open in a sheet. Larger iPad windows can keep the
mixer beside or below the game. Slide across the directional pad for
diagonals and hold multiple buttons together.

## Open a ROM

Choose **Open ROM…** in the game library and select an uncompressed
`.nes` file in Files or the Mac file picker. You can also drop one file
onto the console. On Mac, **File → Open ROM…** (⌘O) opens the picker.

The app also registers as a viewer for `.nes` files. Open one from Files,
Finder or another app’s share menu to import and play it. If another app
opens `.nes` files by default on Mac, use **Open With** in Finder.

The app saves a copy in Application Support. Different files with the same
name get numbered copies. Invalid imports leave the current cartridge in place.

## Manage games

Tap the controller button to open the game library. **Bundled** shows the
ten demos with pixel art covers. **Imported** lists local copies. The library
opens to the current game’s collection and marks it with a controller icon.
Search within a collection and tap a game to play it.

In **Imported**, open the menu beside a game and choose **Edit Game** to
set its title, add searchable notes or choose a cover image from a file.
The app saves a local thumbnail. The original filename stays searchable.
Clear the title to restore it. Swipe a row or use its menu to remove a copy.

To clean up several builds, search for their shared name, tap **Select**,
then tap individual imports or **Select All**. Only matching imports are
selected. Changing the search clears the selection. Tap **Remove Selected**
and confirm. Bundled games and original files stay intact. Windows playing
a removed game return to **Trash Dash**.

## Cartridge support

The [local mapper factory](nes/include/cartridge.hpp) selects one of seven
implementations. A matching mapper alone does not guarantee a game will run.

| iNES mapper | Implementation |
| ----------- | -------------- |
| 0           | NROM           |
| 1           | MMC1           |
| 2           | UNROM          |
| 3           | CNROM          |
| 4           | MMC3B/C        |
| 7           | AxROM          |
| 9           | MMC2           |

Use cartridge images you have permission to use. Keep personal ROMs and
save files local. Do not attach game images to issues or pull requests.

## Development

From the repository root, use [main.sh](main.sh) for local development.

```sh
./main.sh help
./main.sh check
./main.sh mac
./main.sh build Release
./main.sh run Orbit16
./main.sh test
```

Build, run and test require Xcode on macOS. The simulator build defaults
to Debug with an iOS 17.0 deployment target. Boot a simulator before
running the app. Set `SIMULATOR_UDID` to select one if several are running.
Use `./main.sh mac` to build and launch the native Mac app. Device builds
require a signing team selected locally in Xcode.

The tests check bank switching, all five audio voices and 90 frames of
each demo. They verify video, controller ports, snapshot restoration,
PCM timing and offline stereo rendering through the app’s audio graph.
Test the SwiftUI controls and speaker output separately.

See [Contributing](CONTRIBUTING.md) for repository checks and style guides.

## License

NES Apple Demo combines the original [MIT-licensed app code](docs/licenses/MIT.txt)
with the RackNES core. The combined program uses the
[GNU General Public License v3](LICENSE).

The ten standalone demos use the [RackNES Cartridge License](ROMs/LicenseRef-RackNES-Cartridge.txt).
The [launcher](ROMs/launcher/) uses GPL-3.0-or-later. See the
[licensing guide](LICENSING.md) for component terms and attribution.

This educational project is independent of Nintendo.
