# How an input becomes a frame

## App and controls

The iOS target uses [Main.storyboard](../NES%20Emulator%20iOS/Base.lproj/Main.storyboard)
and [GameViewController](../NES%20Emulator%20iOS/GameViewController.swift).
At launch, `loadGame()` looks up a bundled ROM, resets the emulator and
wraps its screen buffer in a Core Graphics context. It also obtains a
pointer to controller port zero. Each button action sets or clears one bit
in that byte, so a release must preserve the other held buttons.

## Language boundary

The [bridging header](../nesSwift/nes/nes-Bridging-Header.hpp) imports the
[NESEmulator interface](../nesSwift/nes/emulator_wrapper.h). Its
[Objective-C++ implementation](../nesSwift/nes/emulator_wrapper.mm)
creates a C++ `Emulator` and forwards calls. The returned controller, RAM
and screen pointers refer to native storage. Treat them as borrowed for
the lifetime of that storage.

## Frame loop

A background timer requests a step every 1/60 second.
[Emulator::step](../nesSwift/nes/src/emulator.cpp) runs three picture
processing unit (PPU) cycles for each CPU cycle over a fixed frame budget.
Swift then schedules `renderScreen()` on the main queue. It creates an image
from the graphics context and updates the image view.

Dispatching the UI update does not synchronize access to the native buffers.
When changing timing, review what happens if the next step begins before
the previous image is captured, or a touch arrives during a controller read.

## Cartridge mapping

[Mapper::Type](../nesSwift/nes/include/mapper.hpp) defines the IDs.
[Mapper::create](../nesSwift/nes/src/mapper.cpp) selects an implementation
from [the mapper sources](../nesSwift/nes/src/mappers) or returns a null
pointer for an unknown ID. Check both the factory and its callers when
changing cartridge handling.

## Other targets

The Xcode project also declares a macOS app and a command-line tool.
The [command-line entry point](../nesSwift/main.swift) exercises the
bridge directly. It reads the native buffers, resets the emulator and
steps one frame without UIKit.
