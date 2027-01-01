# RackNES demos

[Trash Dash and Trash Dash 3](https://github.com/Arhythmetic-Units/RackNES/tree/d3202a7120474bdd9cbc8f71ad37b9cd6219a245/demos)
and the remaining [demos](https://github.com/Arhythmetic-Units/RackNES/tree/cadf3615ab27d2a0064564506c54fceebc955b98/demos)
are unmodified copies from RackNES.
The ten standalone cartridges use the [RackNES Cartridge License](LicenseRef-RackNES-Cartridge.txt).
The launcher uses [GPL-3.0-or-later](launcher/LICENSE). Its
[source and build script](launcher/) are included. With cc65 installed,
run `python3 ROMs/launcher/build.py` from the repository root to rebuild
`ROMs/launcher/Launcher.nes`.

## Cartridge support

The app bundles seven NROM demos and three MMC3 games.

| Demo              | Launch name       |
| ----------------- | ----------------- |
| Chaos Cartridge   | `ChaosCartridge`  |
| Bit Crusher       | `BitCrusher`      |
| Breakbeat Bandit  | `BreakbeatBandit` |
| Noise Department  | `NoiseDepartment` |
| Orbit 16          | `Orbit16`         |
| Pulse Bay         | `PulseBay`        |
| Radio 1985        | `Radio1985`       |
| Raster Dreams     | `RasterDreams`    |
| Trash Dash        | `TrashDash`       |
| Trash Dash 3      | `TrashDash3`      |

Only `Launcher.nes` stays outside the app. It relies on the RackNES host to
populate its menu and load selections.

## Playing a demo

Tap the controller button and choose a demo under **Bundled**.
**Restart** reloads it.
**Pause** stops both picture and sound. The speaker button lets you mute
audio while playing. **Pulse Bay** starts silent. Hold a note to hear it.
In **Noise Department**, press **A** to trigger a sound.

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
This overrides the saved choice for that launch. Disable the argument or
use `./main.sh run` without a demo to restore your last selection. The app
starts with **Trash Dash** if there is no available selection.

The `NESDemoCLI` command-line target defaults to Trash Dash.
Pass a path such as `ROMs/Orbit16.nes` from the repository root to test
another cartridge.
