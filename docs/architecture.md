# How an input becomes a frame

## Window and session

The iOS and macOS targets share the [SwiftUI app sources](../NES%20Emulator%20iOS/).
In `NESApp.swift`, `NESApp` creates a `WindowGroup`. Each `ConsoleView`
keeps its own observable `Console` in SwiftUI state. That session owns
the emulator, timer, held buttons, current frame and error state.

On appearance the view loads the selected demo. The `Demo` launch default
selects a bundled resource by name, falling back to Chaos Cartridge for
an absent or unknown value. Choosing a demo or pressing Restart calls
`Console.load`. It stops the clock, discards the previous frame and
emulator, looks up the resource and resets a new machine. If loading
fails, the view displays an error and lets the user choose another demo.

## Input and lifecycle

`ConsoleView.swift` maps gestures and key events to the same eight
`Pad` bits. While the timer runs, `Console.press` updates separate
keyboard and touch masks. SwiftUI handles letters and Enter. Each frame,
the session checks Right Shift through Game Controller while focused.
It writes `keys | touches` to controller port zero. Releasing O leaves A
pressed if a finger still holds the on-screen button.
See the [key bindings](../ROMs/README.md).

The main actor serializes input, stepping and frame capture. Pausing,
leaving the active scene or hiding the view invalidates the timer and
clears both masks and the native controller byte. Reactivating the scene
starts the timer only if a machine is loaded, no error is present and
the user has not paused. A second start cannot create a duplicate timer.

## Native ownership and loading

The [bridging header](../nesSwift/nes/nes-Bridging-Header.hpp) imports the
[NESEmulator interface](../nesSwift/nes/emulator_wrapper.h). The
[Objective-C++ wrapper](../nesSwift/nes/emulator_wrapper.mm) owns a C++
`Emulator` through `std::unique_ptr`. Construction failures return `nil`
to Swift. Controller, RAM and screen pointers borrow native storage and
must never outlive their machine.

The [cartridge loader](../nesSwift/nes/src/cartridge.cpp) checks the iNES
signature and program ROM count and skips an optional trainer. The
[mapper factory](../nesSwift/nes/src/mapper.cpp) selects an implementation
using the [mapper ID](../nesSwift/nes/include/mapper.hpp). The emulator
rejects unsupported IDs and owns the mapper used by both buses.

## Frame capture

1.  A timer on the main run loop requests a tick every 1/60 second.
2.  `Console.tick()` calls the bridge. [Emulator::step](../nesSwift/nes/src/emulator.cpp)
    advances the picture processing unit three cycles for each CPU cycle
    over a fixed frame budget.
3.  The session copies `height * bytesPerRow` bytes from the screen buffer
    into Swift `Data`. A Core Graphics provider retains that snapshot for
    the 32-bit `CGImage`. The next step can overwrite the native buffer
    without changing the displayed frame.
4.  SwiftUI fits the image to the available space with interpolation off.
    If image creation fails, the session stops and reports a display error.

## Command-line smoke test

[main.sh](../main.sh) builds the macOS `nesSwift` tool for `./main.sh test`
and invokes it once per bundled demo. The [tool](../nesSwift/main.swift)
checks the frame after 60 steps and exercises the controller byte. It bypasses
SwiftUI, so input, scene transitions and image presentation need separate
[manual checks](../CONTRIBUTING.md#runtime-changes).
