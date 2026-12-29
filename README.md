# nes-iOS

A Nintendo Entertainment System emulator for iOS. The Swift and UIKit app
displays the console screen and handles touch controls. An Objective-C++
bridge connects it to a C++ emulator adapted from
[nes-py](https://github.com/Kautenja/nes-py).

## Explore the project

Open `nesSwift.xcodeproj` in Xcode on macOS and select the
`NES Emulator iOS` target. The project specifies Swift 5 and GNU C++14.
For Xcode 27.3, override the iOS deployment target to 15.0 or later
when building for the simulator.

The app opens **Chaos Cartridge**. See the [RackNES demos](ROMs/README.md)
for controls and instructions to switch to Bit Crusher or Orbit 16.

Start with [GameViewController.swift](NES%20Emulator%20iOS/GameViewController.swift)
to follow a button press or frame update. At launch, `loadGame()` looks
up a cartridge by name in the application bundle. Check the target's
Copy Bundle Resources phase if a file exists on disk but lookup fails.

## Cartridge support

The [local mapper factory](nesSwift/nes/src/mapper.cpp) selects one of four
implementations. A matching mapper alone does not guarantee a game will run.

| iNES mapper | Implementation |
| ----------- | -------------- |
| 0           | NROM           |
| 1           | SxROM          |
| 2           | UxROM          |
| 3           | CNROM          |

Use cartridge images you have permission to use. Keep personal ROMs and
save files local. Do not attach game images to issues or pull requests.

## Development

See [Contributing](CONTRIBUTING.md) for repository checks and style guides.
The [architecture overview](docs/architecture.md) traces input, emulation
and rendering across the three languages.

## License

The emulator source is available under the [MIT License](LICENSE).
Cartridge images are separate from the emulator source. Check the
license supplied with each cartridge before redistributing it.
This educational project is independent of Nintendo.
