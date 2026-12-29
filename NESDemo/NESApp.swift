// Created by James Kauten on 5/26/19.
// Copyright © 2019 Kautenja. All rights reserved.

import SwiftUI
import GameController

@main
struct NESApp: App {
    var body: some Scene {
        WindowGroup {
            ConsoleView()
                #if os(macOS)
                .frame(minWidth: 540, minHeight: 440)
                #endif
        }
        #if os(macOS)
        .defaultSize(width: 820, height: 620)
        #endif
    }
}

enum Demo: String, CaseIterable {
    case chaos = "ChaosCartridge"
    case crusher = "BitCrusher"
    case orbit = "Orbit16"
    case bandit = "BreakbeatBandit"
    case noise = "NoiseDepartment"
    case pulse = "PulseBay"
    case radio = "Radio1985"
    case raster = "RasterDreams"
    case trash = "TrashDash"

    var title: String {
        switch self {
        case .chaos: "Chaos Cartridge"
        case .crusher: "Bit Crusher"
        case .orbit: "Orbit 16"
        case .bandit: "Breakbeat Bandit"
        case .noise: "Noise Department"
        case .pulse: "Pulse Bay"
        case .radio: "Radio 1985"
        case .raster: "Raster Dreams"
        case .trash: "Trash Dash"
        }
    }
}

/// The main actor owns the native buffers. Only immutable copies leave it.
@MainActor @Observable
final class Console {
    private(set) var demo = Demo(rawValue: UserDefaults.standard.string(forKey: "Demo") ?? "") ?? .chaos
    private(set) var frame: CGImage?
    private(set) var error: String?
    private(set) var paused = false
    private(set) var muted = false
    private(set) var audioUnavailable = false
    private var audio: ConsoleAudio?
    private var emulator: NESEmulator?
    private var timer: Timer?
    private var active = false
    private var keyboardFocused = false
    private var keys: UInt8 = 0
    private var touches: UInt8 = 0

    func load(_ selection: Demo) {
        stop()
        demo = selection
        frame = nil
        emulator = nil
        guard let path = Bundle.main.path(forResource: selection.rawValue, ofType: "nes"),
              let machine = NESEmulator(romPath: path) else {
            error = "Could not load \(selection.title). Try another cartridge."
            return
        }
        error = nil
        machine.reset()
        emulator = machine
        paused = false
        start()
    }

    func setActive(_ value: Bool) {
        active = value
        if value {
            start()
        } else {
            stop()
        }
    }

    func togglePause() {
        paused.toggle()
        if paused {
            stop()
        } else {
            start()
        }
    }

    func setKeyboardFocus(_ focused: Bool) {
        keyboardFocused = focused
        if !focused {
            keys = 0
            emulator?.getController(0)?.pointee = touches
        }
    }

    func press(_ mask: UInt8, down: Bool, keyboard: Bool = false) {
        guard timer != nil else { return }
        if keyboard {
            keys = down ? keys | mask : keys & ~mask
        } else {
            touches = down ? touches | mask : touches & ~mask
        }
        emulator?.getController(0)?.pointee = keys | touches
    }

    func toggleSound() {
        if !audioUnavailable { muted.toggle() }
        updateSound()
    }

    func suspendSound() {
        audio?.stop()
        audio = nil
        audioUnavailable = true
    }

    func updateSound() {
        audio?.stop()
        audio = nil
        audioUnavailable = false
        guard timer != nil, !muted else { return }
        guard let output = ConsoleAudio() else {
            audioUnavailable = true
            return
        }
        do {
            try output.start()
            audio = output
        } catch {
            audioUnavailable = true
        }
    }

    private func stop() {
        timer?.invalidate()
        timer = nil
        updateSound()
        keys = 0
        touches = 0
        emulator?.getController(0)?.pointee = 0
    }

    private func start() {
        guard active, !paused, error == nil, emulator != nil, timer == nil else { return }
        let clock = Timer(timeInterval: NESEmulator.frameDuration, repeats: true) { [weak self] clock in
            MainActor.assumeIsolated {
                guard let self else {
                    clock.invalidate()
                    return
                }
                self.tick()
            }
        }
        timer = clock
        updateSound()
        RunLoop.main.add(clock, forMode: .common)
    }

    private func tick() {
        guard let emulator else { return }
        // SwiftUI key events cannot distinguish left and right Shift.
        let select = keyboardFocused &&
            GCKeyboard.coalesced?.keyboardInput?.button(forKeyCode: .rightShift)?.isPressed == true
        press(Pad.select.rawValue, down: select, keyboard: true)
        if let audio, !audio.running {
            // An output route change can stop the graph on any platform.
            // Reopen once. If it fails, keep video running and offer retry.
            updateSound()
        }
        let steps = audio?.framesNeeded ?? 1
        guard steps > 0 else { return }
        for _ in 0..<steps {
            emulator.step()
            do {
                try audio?.enqueue(emulator)
            } catch {
                suspendSound()
                break
            }
        }
        let stride = Int(emulator.bytesPerRow)
        let height = Int(emulator.height)
        let data = Data(bytes: emulator.getScreenBuffer(), count: height * stride)
        let format = CGBitmapInfo.byteOrder32Little.union(
            CGBitmapInfo(rawValue: CGImageAlphaInfo.noneSkipFirst.rawValue))
        guard let provider = CGDataProvider(data: data as CFData),
              let image = CGImage(width: Int(emulator.width), height: height,
                                  bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: stride,
                                  space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: format,
                                  provider: provider, decode: nil, shouldInterpolate: false,
                                  intent: .defaultIntent) else {
            stop()
            error = "Could not display the cartridge. Try restarting."
            return
        }
        frame = image
    }
}
