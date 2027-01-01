// Created by James Kauten on 5/26/19.
// Copyright © 2019 Kautenja. All rights reserved.

import SwiftUI
import AVFAudio
import Combine

extension Pad {
    static let shortcuts: [KeyEquivalent: Pad] = [
        "o": .a, "p": .b, .return: .start,
        "w": .up, "s": .down, "a": .left, "d": .right
    ]
}

struct ConsoleView: View {
    @Environment(ROMLibrary.self) private var library
    @State private var pendingRemoval: SavedROM?
    @State private var console = Console()
    @Environment(\.scenePhase) private var phase
    @FocusState private var focused: Bool
    @State private var settingsOpen = false
    @State private var choosingROM = false
    @State private var dropTarget = false

    private func finishImport(_ rom: ImportedROM?) {
        if let rom {
            console.importROM(rom, into: library)
        } else {
            console.importError = "Choose one readable, uncompressed .nes file."
        }
        focused = true
    }

    /// Import a file that another app or the system asked this app to open.
    private func openFile(_ url: URL) {
        finishImport(try? ImportedROM(url))
        #if !os(macOS)
        // Some apps hand over a copy in this container's inbox. The library
        // has its own copy, so discard that one and leave other files alone.
        let file = url.resolvingSymlinksInPath()
        let home = URL.homeDirectory.resolvingSymlinksInPath()
        if file.path.hasPrefix(home.path + "/"),
           file.deletingLastPathComponent().lastPathComponent.hasSuffix("Inbox") {
            try? FileManager.default.removeItem(at: file)
        }
        #endif
    }

    private func dropROM(_ providers: [NSItemProvider]) -> Bool {
        guard providers.count == 1, let provider = providers.first else {
            finishImport(nil)
            return false
        }
        ImportedROM.receive(from: provider) { rom in
            Task { @MainActor in finishImport(rom) }
        }
        return true
    }

    @ViewBuilder private var cartridgeMenu: some View {
        Button("Open ROM…", systemImage: "folder") { choosingROM = true }
        Section("Bundled") {
            ForEach(Demo.allCases, id: \.self) { demo in
                Button(demo.title) {
                    console.select(.bundled(demo))
                    focused = true
                }
            }
        }
        if !library.entries.isEmpty {
            Section("Imported") {
                ForEach(library.entries) { entry in
                    Button(entry.title) {
                        console.select(.imported(entry))
                        focused = true
                    }
                }
            }
            Menu("Remove Imported ROM…", systemImage: "trash") {
                ForEach(library.entries) { entry in
                    Button(entry.title) { pendingRemoval = entry }
                }
            }
        }
    }

    var body: some View {
        VStack(spacing: 8) {
            HStack {
                Menu {
                    cartridgeMenu
                } label: {
                    Label(console.title, systemImage: "gamecontroller.fill")
                        .labelStyle(.titleAndIcon)
                        .font(.headline)
                }
                .lineLimit(1)
                .minimumScaleFactor(0.75)
                Spacer(minLength: 0)
                Button("Clock and mixer", systemImage: "slider.horizontal.3") {
                    settingsOpen.toggle()
                }
                .tint(settingsOpen ? .orange : .white)
                Button(console.audioUnavailable ? "Retry sound" : (console.muted ? "Unmute" : "Mute"),
                       systemImage: console.audioUnavailable ? "speaker.badge.exclamationmark" :
                        (console.muted ? "speaker.slash.fill" : "speaker.wave.2.fill")) {
                    console.toggleSound()
                    focused = true
                }
                Button(console.paused ? "Resume" : "Pause",
                       systemImage: console.paused ? "play.fill" : "pause.fill") {
                    console.togglePause()
                    focused = true
                }
                .disabled(console.error != nil)
                Button("Restart", systemImage: "arrow.counterclockwise") {
                    console.restart()
                    focused = true
                }
            }
            .labelStyle(.iconOnly)
            .buttonStyle(.bordered)
            .controlSize(.large)
            .tint(.white)

            GeometryReader { area in
                let side = area.size.width >= 960 && area.size.height >= 540
                let below = !side && area.size.width >= 680 && area.size.height >= 900
                let layout = side ? AnyLayout(HStackLayout(spacing: 14)) : AnyLayout(VStackLayout(spacing: 12))
                layout {
                    playfield
                    if settingsOpen && (side || below) {
                        ConsoleSettings(console: console, horizontal: below, dismiss: closeSettings)
                            .frame(width: side ? 334 : nil, height: below ? 328 : nil)
                    }
                }
                .sheet(isPresented: Binding(get: { settingsOpen && !side && !below },
                                            set: { settingsOpen = $0 }), onDismiss: { focused = true }) {
                    ConsoleSettings(console: console, horizontal: false, dismiss: closeSettings)
                        .preferredColorScheme(.dark)
                        #if os(macOS)
                        .frame(width: 380, height: 590)
                        #endif
                }
            }
            #if os(macOS)
            Text("WASD  Move    O  A    P  B    Right Shift  Select    Enter  Start")
                .font(.system(.caption, design: .monospaced))
                .foregroundStyle(.secondary)
            #endif
        }
        .padding(12)
        .foregroundStyle(.white)
        .background(Color(white: 0.105).ignoresSafeArea())
        .preferredColorScheme(.dark)
        #if os(macOS)
        .focusedSceneValue(\.openROM, { choosingROM = true })
        #endif
        .overlay {
            if dropTarget {
                RoundedRectangle(cornerRadius: 12).stroke(Color.accentColor, lineWidth: 4)
                    .allowsHitTesting(false)
            }
        }
        .onDrop(of: [.fileURL, .data], isTargeted: $dropTarget, perform: dropROM)
        .fileImporter(isPresented: $choosingROM, allowedContentTypes: [.data]) { result in
            let rom = try? ImportedROM(result.get())
            finishImport(rom)
        }
        .onOpenURL(perform: openFile)
        #if os(macOS)
        // Open files in an existing window instead of starting another session.
        .handlesExternalEvents(preferring: ["*"], allowing: ["*"])
        #endif
        .confirmationDialog("Remove “\(pendingRemoval?.title ?? "")”?",
                            isPresented: Binding(
                                get: { pendingRemoval != nil },
                                set: { if !$0 { pendingRemoval = nil } }
                            ), titleVisibility: .visible, presenting: pendingRemoval) { entry in
            Button("Remove", role: .destructive) {
                do {
                    try library.remove(entry)
                } catch {
                    console.importError = "Could not remove \(entry.title). \(error.localizedDescription)"
                }
                focused = true
            }
            Button("Cancel", role: .cancel) {}
        } message: { _ in
            Text("Only the app’s copy will be deleted. Windows playing it will return to Trash Dash.")
        }
        .onChange(of: library.entries) { _, entries in
            if case .imported(let current) = console.cartridge, !entries.contains(current) {
                console.fallBackToTrashDash()
            }
        }
        .alert("Cartridge error", isPresented: Binding(
            get: { console.importError != nil },
            set: { if !$0 { console.importError = nil } }
        )) {
            Button("OK") { focused = true }
        } message: {
            Text(console.importError ?? "")
        }
        .focusable()
        .focusEffectDisabled()
        .focused($focused)
        .onKeyPress(phases: [.down, .up]) { event in
            let key = KeyEquivalent(event.key.character.lowercased().first ?? event.key.character)
            guard let button = Pad.shortcuts[key] else { return .ignored }
            if event.phase == .down && !event.modifiers.isDisjoint(with: [.command, .control, .option]) {
                return .ignored
            }
            console.press(button.rawValue, down: event.phase == .down, keyboard: true)
            return .handled
        }
        .onChange(of: focused) { _, value in
            console.setKeyboardFocus(value)
        }
        .onAppear {
            console.startIfNeeded(in: library)
            if let error = library.readError {
                console.importError = "Could not read imported ROMs. \(error)"
            }
            focused = true
        }
        .onChange(of: phase, initial: true) { _, phase in
            console.setActive(phase == .active)
            focused = phase == .active
        }
        .onDisappear { console.setActive(false) }
        #if os(iOS) || os(visionOS)
        .onReceive(NotificationCenter.default.publisher(for: AVAudioSession.interruptionNotification)
            .receive(on: RunLoop.main)) { note in
            guard let type = note.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt else { return }
            if type == AVAudioSession.InterruptionType.began.rawValue {
                if !console.muted { console.suspendSound() }
            } else {
                let options = note.userInfo?[AVAudioSessionInterruptionOptionKey] as? UInt ?? 0
                if AVAudioSession.InterruptionOptions(rawValue: options).contains(.shouldResume) {
                    console.updateSound()
                }
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: AVAudioSession.mediaServicesWereResetNotification)
            .receive(on: RunLoop.main)) { _ in
            console.updateSound()
        }
        #endif
    }

    private func closeSettings() {
        settingsOpen = false
        focused = true
    }

    private var playfield: some View {
        GeometryReader { area in
            let wide = area.size.width > area.size.height * 1.45 && area.size.width >= 580
            let spacious = area.size.width >= 680 && area.size.height >= 600
            let unit = min(spacious ? 76 : 58, area.size.width / (wide ? 12 : 6.8))
            if wide {
                HStack(spacing: 8) {
                    directions(unit)
                    display
                    VStack(spacing: 24) {
                        actions(unit)
                        options
                    }
                }
            } else {
                VStack(spacing: 12) {
                    display
                    options
                    HStack {
                        directions(unit)
                        Spacer()
                        actions(unit)
                    }
                }
            }
        }
    }

    private var display: some View {
        ConsoleScreen(console: console).onTapGesture { focused = true }
    }

    private func directions(_ size: CGFloat) -> some View {
        VStack(spacing: 0) {
            key(.up, "▲", size)
            HStack(spacing: size) {
                key(.left, "◀", size)
                key(.right, "▶", size)
            }
            key(.down, "▼", size)
        }
        .touchControls(.directions, console: console)
    }

    private func actions(_ size: CGFloat) -> some View {
        HStack(spacing: 10) {
            key(.b, "B", size * 1.24).offset(y: 10)
            key(.a, "A", size * 1.24).offset(y: -10)
        }
        #if os(iOS)
        .padding(.vertical, 10)
        #endif
        .touchControls(.actions, console: console)
    }

    private var options: some View {
        HStack {
            key(.select, "SELECT", 62)
            key(.start, "START", 62)
        }
        .touchControls(.options, console: console)
    }

    private func key(_ button: Pad, _ title: String, _ size: CGFloat) -> some View {
        let action = button == .a || button == .b
        let small = button == .select || button == .start
        return Text(title)
            .font(small ? .caption.bold() : .title2.bold())
            .frame(width: size, height: small ? 44 : size)
            .background(action ? Color(red: 0.8, green: 0.08, blue: 0.17) : Color(white: 0.24),
                        in: RoundedRectangle(cornerRadius: action ? size / 2 : 9))
            #if os(iOS)
            .scaleEffect(console.heldButtons & button.rawValue != 0 ? 0.9 : 1)
            .brightness(console.heldButtons & button.rawValue != 0 ? 0.15 : 0)
            .accessibilityAction {
                console.press(button.rawValue, down: true)
                console.press(button.rawValue, down: false)
            }
            #else
            .modifier(HoldButton { down in console.press(button.rawValue, down: down) })
            #endif
            .accessibilityLabel(String(describing: button))
            .accessibilityAddTraits(.isButton)
    }
}

private struct ConsoleScreen: View {
    let console: Console

    var body: some View {
        ZStack {
            Color.black
            if let error = console.error {
                Text(error).multilineTextAlignment(.center).padding()
            } else if let frame = console.frame {
                Image(decorative: frame, scale: 1)
                    .interpolation(.none).resizable().scaledToFit()
            }
            if console.paused {
                Text("Paused").font(.headline).padding().background(.ultraThinMaterial, in: Capsule())
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 8))
    }
}

private struct HoldButton: ViewModifier {
    let changed: (Bool) -> Void
    @GestureState private var held = false

    func body(content: Content) -> some View {
        content
            .scaleEffect(held ? 0.9 : 1)
            .brightness(held ? 0.15 : 0)
            .contentShape(Rectangle())
            .gesture(DragGesture(minimumDistance: 0).updating($held) { _, state, _ in
                state = true
            })
            .onChange(of: held) { _, value in changed(value) }
            .onDisappear { changed(false) }
    }
}

private extension View {
    @MainActor @ViewBuilder
    func touchControls(_ group: TouchGroup, console: Console) -> some View {
        #if os(iOS)
        overlay {
            TouchSurface(group: group, console: console)
                .id(console.inputGeneration)
                .accessibilityHidden(true)
        }
        #else
        self
        #endif
    }
}

#if os(iOS)
import UIKit

/// Track each finger directly, independently of SwiftUI gesture updates.
private struct TouchSurface: UIViewRepresentable {
    let group: TouchGroup
    let console: Console

    func makeUIView(context: Context) -> Contacts {
        let view = Contacts()
        view.isMultipleTouchEnabled = true
        view.group = group
        view.console = console
        view.generation = console.inputGeneration
        return view
    }

    func updateUIView(_ view: Contacts, context: Context) {}

    final class Contacts: UIView {
        weak var console: Console?
        var group = TouchGroup.directions
        var generation = 0
        private var contacts: [ObjectIdentifier: UInt8] = [:]
        private var held: UInt8 = 0

        private func update(_ touches: Set<UITouch>, ending: Bool, cancelled: Bool = false) {
            for touch in touches {
                let id = ObjectIdentifier(touch)
                contacts[id] = ending ? nil : group.buttons(at: touch.location(in: self), in: bounds)
            }
            publish(cancelled: cancelled)
        }

        private func publish(cancelled: Bool) {
            guard let console, console.inputGeneration == generation else { return }
            let next = contacts.values.reduce(UInt8(0), |)
            console.press(held & ~next, down: false, cancelled: cancelled)
            console.press(next & ~held, down: true)
            held = next
        }

        override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
            update(touches, ending: false)
        }

        override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
            update(touches, ending: false)
        }

        override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {
            update(touches, ending: true)
        }

        override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) {
            update(touches, ending: true, cancelled: true)
        }

        override func didMoveToWindow() {
            if window == nil {
                contacts.removeAll()
                publish(cancelled: true)
            }
        }
    }
}
#endif
