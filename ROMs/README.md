# RackNES demos

All ten ROMs are unmodified copies from
[RackNES](https://github.com/Arhythmetic-Units/RackNES/tree/cadf3615ab27d2a0064564506c54fceebc955b98/demos).
The nine standalone cartridges use the [RackNES Cartridge License](LicenseRef-RackNES-Cartridge.txt).
The launcher uses [GPL-3.0-or-later](launcher/LICENSE). Its
[source and build script](launcher/) are included. With cc65 installed,
run `python3 ROMs/launcher/build.py` from the repository root to rebuild
`ROMs/launcher/Launcher.nes`.

## Cartridge support

The app bundles seven mapper 0 demos. Use the file stem as the launch name.

| Demo              | Launch name       |
| ----------------- | ----------------- |
| Chaos Cartridge   | `ChaosCartridge`  |
| Bit Crusher       | `BitCrusher`      |
| Breakbeat Bandit  | `BreakbeatBandit` |
| Noise Department  | `NoiseDepartment` |
| Orbit 16          | `Orbit16`         |
| Pulse Bay         | `PulseBay`        |
| Radio 1985        | `Radio1985`       |

Three ROMs are available in the repository only. `RasterDreams.nes` and
`TrashDash.nes` require mapper 4 (MMC3), which this core does not support.
`Launcher.nes` relies on RackNES to populate the menu and load selections.

## Playing a demo

Open the controller menu to select a demo. **Restart** reloads the selected demo. **Pause** and
**Resume** stop and start emulation. The emulator displays these demos
without audio.

In **Chaos Cartridge**, press **A** to freeze or resume the animation.
Press **Left** or **Right** to switch engines.

The keyboard follows the RackNES Player 1 defaults.

| NES control | Keyboard    |
| ----------- | ----------- |
| D-pad       | W, A, S, D  |
| A           | O           |
| B           | P           |
| Select      | Right Shift |
| Start       | Enter       |

Tap the display to restore keyboard focus.

## Choosing a launch demo

With an iOS simulator running, use `./main.sh run Orbit16` from the
repository root. Substitute any launch name from the table above.

In Xcode, open **Edit Scheme → Run → Arguments**.
Add `-Demo BitCrusher` or `-Demo Orbit16` under **Arguments Passed On Launch**.
Disable that argument to return to Chaos Cartridge.

The `nesSwift` command-line target also defaults to Chaos Cartridge.
Pass a path such as `ROMs/Orbit16.nes` from the repository root to test
another cartridge.
