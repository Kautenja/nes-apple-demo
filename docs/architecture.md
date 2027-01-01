# How an input becomes a frame

## Window and session

The iOS, visionOS and macOS builds share the [SwiftUI app sources](../NESDemo/).
In `NESApp.swift`, `NESApp` creates a `WindowGroup`. Each `ConsoleView`
keeps its own observable `Console` in SwiftUI state. That session owns
the emulator, timer, held buttons, current frame and error state.

Each new window opens the last successfully selected cartridge. The app
stores its bundled resource name or imported filename in UserDefaults.
Imported filenames keep their extension and resolve against the library
in the current app container. An explicit `-Demo` argument overrides the
saved choice for that launch. Missing or unreadable cartridges and first
launches default to Trash Dash.

The picker, drop handler and `onOpenURL` copy a selected `.nes` file into
temporary storage while access is valid. Each platform's property list
declares the `.nes` type so the system can offer the app for those files.
On macOS an opened file goes to an existing window. The console
validates the staged copy by constructing a replacement machine. The
shared [ROM library](../NESDemo/ROMLibrary.swift) then moves the copy
into Application Support and rebuilds its menu list from disk on launch.
Restart reads the saved file. Removing an entry returns each affected
window to Trash Dash.

Only after loading and saving succeed does the console stop the current
machine, clear the frame, reset the replacement and resume play. A failed
import shows an alert and preserves the session.

## Input and lifecycle

`ConsoleView.swift` maps gestures and key events to the same eight
`Pad` bits. While the timer runs, `Console.press` updates separate
keyboard and touch masks. SwiftUI handles letters and Enter. Each frame,
the session checks Right Shift through Game Controller while focused.
The iOS touch surfaces track each finger separately. The session presents
a candidate input byte to port zero at each step. It consumes pending taps
only after the cartridge latches that byte via $4016, even at slow clocks.
Releasing O leaves A pressed while a finger still holds the button.
See the [key bindings](../ROMs/README.md).

The main actor serializes input, stepping and frame capture. Pausing,
leaving the active scene or hiding the view invalidates the timer and
clears both masks and the native controller byte. Reactivating the scene
starts the timer only if a machine is loaded, no error is present and
the user has not paused. A second start cannot create a duplicate timer.

## Native ownership and loading

The [bridging header](../nes/nes-Bridging-Header.hpp) imports the
[NESEmulator interface](../nes/emulator_wrapper.h). The
[Objective-C++ wrapper](../nes/emulator_wrapper.mm) owns a C++
`Emulator` through `std::unique_ptr`. Construction failures return `nil`
to Swift. Controller, RAM and screen pointers borrow native storage and
must never outlive their machine.

The [ROM loader](../nes/include/rom.hpp) checks the iNES header
and payload length. RackNES rejects trainers. The
[cartridge factory](../nes/include/cartridge.hpp) checks board
layouts, creates a mapper and gives both buses access to it. The app uses
the CPU, PPU, APU and in-memory snapshot support from RackNES. Rack patch
serialization and the composite video filter are omitted.

## Audio and frame timing

The timer interval stays at 29,781 / 1,789,773 seconds. The CPU clock and
cycle budget scale continuously from 25% to 200%. The bridge uses the same
whole-Hz clock for the CPU and audio resampler and carries fractional
cycles into the next tick.
Each
[emulator cycle](../nes/include/emulator.hpp) advances the PPU
three dots and the CPU and APU once. Mapper and APU interrupts share the
CPU IRQ line. The DMC reads cartridge samples through the main bus.

The [APU](../nes/include/apu.hpp) renders each pulse, triangle, noise
and DMC voice to a separate 48 kHz Blip buffer. It ramps gain changes
over one block and clamps the sum to signed 16-bit PCM. The bridge drains
every voice on each step, even when muted or soloing another voice. Its signed 16-bit buffer
is valid until the next step, reset, restore or machine destruction.

[ConsoleAudio](../NESDemo/ConsoleAudio.swift) copies PCM into
floating-point buffers on the main actor. An AVAudioPlayerNode feeds the
AVAudioEngine mixer, which converts to the output device format. The
audio callback never reads emulator memory. Two frames prime playback.
The session advances up to two frames when the queue runs low and skips
a tick if four buffers are pending. Stopping the session discards the
graph and its pending buffers. A new graph starts on resume or unmute.

## Frame capture

1.  The PPU converts the completed frame to the app’s 256 × 240 RGB palette.
2.  The session copies `height * bytesPerRow` bytes from the screen buffer
    into Swift `Data`. A Core Graphics provider retains that snapshot for
    the 32-bit `CGImage`. The next step can overwrite the native buffer
    without changing the displayed frame.
3.  SwiftUI fits the image to the available space with interpolation off.
    If image creation fails, the session stops and reports a display error.

## Command-line smoke test

[main.sh](../main.sh) builds the macOS `NESDemoCLI` tool for `./main.sh test`
and invokes it once per bundled demo. The [tool](../NESDemoCLI/main.swift)
checks video, controller input, audio and backup over 90 frames. It renders
the player graph offline at 44.1 kHz stereo. The [native tests](../tests/engine.cpp)
exercise the five voices separately and check mapper banks using synthetic
data. The automated tests bypass
SwiftUI, so input, scene transitions and image presentation need separate
[manual checks](../CONTRIBUTING.md#runtime-changes).
