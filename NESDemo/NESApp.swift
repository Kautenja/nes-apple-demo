// Created by James Kauten on 5/26/19.
// Copyright © 2019 Kautenja. All rights reserved.

import SwiftUI
import GameController
import UniformTypeIdentifiers

@main
struct NESApp: App {
    @State private var library = ROMLibrary()

    var body: some Scene {
        WindowGroup {
            ConsoleView()
                .environment(library)
                #if os(macOS)
                .frame(minWidth: 540, minHeight: 440)
                #endif
        }
        #if os(macOS)
        .defaultSize(width: 820, height: 620)
        .commands { ROMCommands() }
        #endif
    }
}

#if os(macOS)
struct OpenROMKey: FocusedValueKey {
    typealias Value = () -> Void
}

extension FocusedValues {
    var openROM: OpenROMKey.Value? {
        get { self[OpenROMKey.self] }
        set { self[OpenROMKey.self] = newValue }
    }
}

private struct ROMCommands: Commands {
    @FocusedValue(\.openROM) private var openROM

    var body: some Commands {
        CommandGroup(after: .newItem) {
            Button("Open ROM…") { openROM?() }
                .keyboardShortcut("o")
                .disabled(openROM == nil)
        }
    }
}
#endif

/// Stage a provider file until validation and transfer to the library.
final class ImportedROM: Sendable {
    let title: String
    let url: URL

    @MainActor static func receive(from provider: NSItemProvider, completion: @escaping @Sendable (ImportedROM?) -> Void) {
        @MainActor func receiveFile() {
            // Copy inside the callback while the provider's temporary URL is valid.
            let name = provider.suggestedName
            provider.loadInPlaceFileRepresentation(forTypeIdentifier: UTType.data.identifier) { url, _, _ in
                completion(url.flatMap { try? ImportedROM($0, suggestedName: name) })
            }
        }

        if provider.hasItemConformingToTypeIdentifier(UTType.fileURL.identifier) {
            provider.loadDataRepresentation(forTypeIdentifier: UTType.fileURL.identifier) { data, _ in
                let url = data.flatMap { URL(dataRepresentation: $0, relativeTo: nil) }
                if let url, let rom = try? ImportedROM(url) {
                    completion(rom)
                } else {
                    Task { @MainActor in receiveFile() }
                }
            }
        } else {
            receiveFile()
        }
    }

    init(_ source: URL, suggestedName: String? = nil) throws {
        let scoped = source.startAccessingSecurityScopedResource()
        defer { if scoped { source.stopAccessingSecurityScopedResource() } }
        let name = suggestedName.map { URL(fileURLWithPath: $0) }
        let original = source.pathExtension.lowercased() == "nes" ? source : (name ?? source)
        guard source.isFileURL, original.pathExtension.lowercased() == "nes",
              try source.resourceValues(forKeys: [.isRegularFileKey]).isRegularFile == true else {
            throw CocoaError(.fileReadUnsupportedScheme)
        }
        // The core supports at most 255 PRG and 255 CHR banks.
        let limit = 16 + 255 * (16384 + 8192)
        let file = try FileHandle(forReadingFrom: source)
        defer { try? file.close() }
        guard let bytes = try file.read(upToCount: limit + 1), bytes.count <= limit else {
            throw CocoaError(.fileReadCorruptFile)
        }
        title = original.deletingPathExtension().lastPathComponent
        url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".nes")
        try bytes.write(to: url, options: .atomic)
    }

    deinit { try? FileManager.default.removeItem(at: url) }
}

/// The main actor owns the native buffers. Only immutable copies leave it.
@MainActor @Observable
final class Console {
    private(set) var cartridge = Cartridge.bundled(.trash)
    var title: String { cartridge.title }
    var importError: String?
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
    @ObservationIgnored private var input = ControllerInput()
    private(set) var heldButtons: UInt8 = 0
    private(set) var inputGeneration = 0

    var clockMultiplier = 1.0 {
        didSet { emulator?.clockMultiplier = clockMultiplier }
    }
    var levels: [Float] = Array(repeating: 1, count: 6) {
        didSet { applyMix() }
    }
    var solo: Int? {
        didSet { applyMix() }
    }

    private func applyMix() {
        for (index, gain) in levels.enumerated() {
            let silent = index < 5 && solo != nil && solo != index
            emulator?.setGain(silent ? 0 : gain, channel: UInt32(index))
        }
    }

    func resetMix() {
        clockMultiplier = 1.0
        solo = nil
        levels = Array(repeating: 1, count: 6)
    }

    func startIfNeeded(in library: ROMLibrary) {
        guard emulator == nil else { return }
        let selection = Cartridge.startup(entries: library.entries)
        if !open(selection) {
            selection.forgetIfSelected()
            fallBackToTrashDash()
        }
    }

    func restart() {
        if !open(cartridge) {
            cartridge.forgetIfSelected()
            fallBackToTrashDash()
        }
    }

    func fallBackToTrashDash() {
        if !open(.bundled(.trash)) {
            error = "Could not load Trash Dash. Try another cartridge."
        }
    }

    func select(_ selection: Cartridge) {
        guard open(selection) else {
            importError = "Could not load \(selection.title). Try another cartridge."
            return
        }
        selection.remember()
    }

    private func open(_ selection: Cartridge) -> Bool {
        let url: URL?
        switch selection {
        case .bundled(let demo):
            url = Bundle.main.url(forResource: demo.rawValue, withExtension: "nes")
        case .imported(let rom):
            url = rom.url
        }
        guard let url, let machine = NESEmulator(romPath: url.path) else { return false }
        cartridge = selection
        install(machine)
        return true
    }

    func importROM(_ rom: ImportedROM, into library: ROMLibrary) {
        guard let machine = NESEmulator(romPath: rom.url.path) else {
            importError = "The file is invalid or uses an unsupported cartridge layout."
            return
        }
        do {
            cartridge = .imported(try library.save(staged: rom.url, title: rom.title))
            install(machine)
            cartridge.remember()
        } catch {
            importError = "Could not save \(rom.title). \(error.localizedDescription)"
        }
    }

    private func install(_ machine: NESEmulator) {
        stop()
        frame = nil
        error = nil
        machine.reset()
        emulator = machine
        machine.clockMultiplier = clockMultiplier
        applyMix()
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
            press(input.keys, down: false, keyboard: true, cancelled: true)
        }
    }

    func press(_ mask: UInt8, down: Bool, keyboard: Bool = false, cancelled: Bool = false) {
        guard timer != nil, mask != 0 else { return }
        input.press(mask, down: down, keyboard: keyboard, cancelled: cancelled)
        heldButtons = input.held
        emulator?.getController(0)?.pointee = heldButtons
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
        input = ControllerInput()
        heldButtons = 0
        inputGeneration &+= 1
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
        if select != (input.keys & Pad.select.rawValue != 0) {
            press(Pad.select.rawValue, down: select, keyboard: true)
        }
        if let audio, !audio.running {
            // An output route change can stop the graph on any platform.
            // Reopen once. If it fails, keep video running and offer retry.
            updateSound()
        }
        let steps = audio?.framesNeeded ?? 1
        guard steps > 0 else { return }
        for _ in 0..<steps {
            // Do not consume a quick tap until the game actually reads the pad.
            var sampled = input
            emulator.getController(0)?.pointee = sampled.sample()
            emulator.step()
            if emulator.playerPolled { input = sampled }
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
