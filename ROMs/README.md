# RackNES demos

These three unmodified mapper 0 cartridges come from
[RackNES](https://github.com/Arhythmetic-Units/RackNES/tree/cadf3615ab27d2a0064564506c54fceebc955b98/demos).
They are distributed under the [RackNES Cartridge License](LicenseRef-RackNES-Cartridge.txt).

## Playing a demo

Open the controller menu to select **Chaos Cartridge**, **Bit Crusher**
or **Orbit 16**. **Restart** reloads the selected demo. **Pause** and
**Resume** stop and start emulation. The emulator displays these demos
without audio.

In **Chaos Cartridge**, press **A** to freeze or resume the animation.
Press **Left** or **Right** to switch engines.

| NES control | Keyboard   |
| ----------- | ---------- |
| D-pad       | Arrow keys |
| A           | X          |
| B           | Z          |
| Select      | Space      |
| Start       | Return     |

Tap the display to restore keyboard focus.

## Choosing a launch demo

With an iOS simulator running, use `./main.sh run Orbit16` from the
repository root. The other demo names are `ChaosCartridge` and `BitCrusher`.

In Xcode, open **Edit Scheme → Run → Arguments**.
Add `-Demo BitCrusher` or `-Demo Orbit16` under **Arguments Passed On Launch**.
Disable that argument to return to Chaos Cartridge.

The `nesSwift` command-line target also defaults to Chaos Cartridge.
Pass a path such as `ROMs/Orbit16.nes` from the repository root to test
another cartridge.
