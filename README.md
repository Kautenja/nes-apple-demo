# nes-iOS

A Nintendo Entertainment System emulator with a SwiftUI interface for
touch and keyboard input. An Objective-C++ bridge connects the app to
the [RackNES core](https://github.com/Arhythmetic-Units/RackNES/tree/cadf3615ab27d2a0064564506c54fceebc955b98/src/nes),
adapted from [nes-py](https://github.com/Kautenja/nes-py).

## Explore the project

Open `nesSwift.xcodeproj` with `./main.sh open`. The [SwiftUI app](NES%20Emulator%20iOS/)
targets iPhone, iPad, Mac and Vision Pro.
The `NES Emulator iOS` target specifies iOS 17 and visionOS 1. The
`NES Emulator macOS` target specifies macOS 14.

The app starts with **Chaos Cartridge** by default. Use the controller
menu to switch demos, **Pause** to suspend play or **Restart** to reload
the current cartridge. The speaker button mutes or restores the two pulse
voices, triangle, noise and DMC sample playback together. If audio is
unavailable, use the same button to retry. See the [demo controls](ROMs/README.md) for keyboard
shortcuts and launch arguments.

Start in [NESApp.swift](NES%20Emulator%20iOS/NESApp.swift) for window creation, cartridge loading and frame
timing. See [ConsoleView.swift](NES%20Emulator%20iOS/ConsoleView.swift) for controls and display layout. The
[architecture overview](docs/architecture.md) follows a button press
through the bridge to the next frame.

## Cartridge support

The [local mapper factory](nesSwift/nes/include/cartridge.hpp) selects one of seven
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

The original app code retains its [MIT License](LICENSE). The imported
RackNES core uses [GPL-3.0-or-later](ROMs/launcher/LICENSE) and includes
[LGPL sound components](docs/licenses/LGPL-2.1.txt). See the
[engine notices](docs/licenses/THIRD-PARTY.txt) for attribution and terms.
Cartridge images are separate from the emulator source. Check the
license supplied with each cartridge before redistributing it.
This educational project is independent of Nintendo.
