# RackNES demos

These three unmodified mapper 0 cartridges come from
[RackNES](https://github.com/Arhythmetic-Units/RackNES/tree/cadf3615ab27d2a0064564506c54fceebc955b98/demos).
They are distributed under the [RackNES Cartridge License](LicenseRef-RackNES-Cartridge.txt).

The iOS app starts **Chaos Cartridge** automatically. Press **A** to freeze
or resume the animation. Press **Left** or **Right** to switch engines.
This emulator displays the cartridges without audio.

To try another demo, open **Edit Scheme → Run → Arguments** in Xcode.
Add `-Demo BitCrusher` or `-Demo Orbit16` under **Arguments Passed On Launch**.
Disable that argument to return to Chaos Cartridge.

The `nesSwift` command-line target also defaults to Chaos Cartridge.
Pass a path such as `ROMs/Orbit16.nes` from the repository root to test
another cartridge.
