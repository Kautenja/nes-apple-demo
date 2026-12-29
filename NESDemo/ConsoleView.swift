// Created by James Kauten on 5/26/19.
// Copyright © 2019 Kautenja. All rights reserved.

import SwiftUI
import AVFAudio
import Combine

enum Pad: UInt8 {
    case a = 1, b = 2, select = 4, start = 8, up = 16, down = 32, left = 64, right = 128

    static let shortcuts: [KeyEquivalent: Pad] = [
        "o": .a, "p": .b, .return: .start,
        "w": .up, "s": .down, "a": .left, "d": .right
    ]
}

struct ConsoleView: View {
    @State private var console = Console()
    @Environment(\.scenePhase) private var phase
    @FocusState private var focused: Bool

    var body: some View {
        VStack(spacing: 8) {
            HStack {
                Menu {
                    ForEach(Demo.allCases, id: \.self) { demo in
                        Button(demo.title) {
                            console.load(demo)
                            focused = true
                        }
                    }
                } label: {
                    Label(console.demo.title, systemImage: "gamecontroller.fill")
                        .labelStyle(.titleAndIcon)
                        .font(.headline)
                }
                .lineLimit(1)
                .minimumScaleFactor(0.75)
                Spacer(minLength: 0)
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
                    console.load(console.demo)
                    focused = true
                }
            }
            .labelStyle(.iconOnly)
            .buttonStyle(.bordered)
            .controlSize(.large)
            .tint(.white)

            GeometryReader { area in
                let wide = area.size.width > area.size.height * 1.45 && area.size.width >= 580
                let unit = min(58, area.size.width / (wide ? 12 : 6.8))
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
            console.load(console.demo)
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

    private var display: some View {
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
        .onTapGesture { focused = true }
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
    }

    private func actions(_ size: CGFloat) -> some View {
        HStack(spacing: 10) {
            key(.b, "B", size * 1.24).offset(y: 10)
            key(.a, "A", size * 1.24).offset(y: -10)
        }
    }

    private var options: some View {
        HStack {
            key(.select, "SELECT", 62)
            key(.start, "START", 62)
        }
    }

    private func key(_ button: Pad, _ title: String, _ size: CGFloat) -> some View {
        let action = button == .a || button == .b
        let small = button == .select || button == .start
        return Text(title)
            .font(small ? .caption.bold() : .title2.bold())
            .frame(width: size, height: small ? 44 : size)
            .background(action ? Color(red: 0.8, green: 0.08, blue: 0.17) : Color(white: 0.24),
                        in: RoundedRectangle(cornerRadius: action ? size / 2 : 9))
            .modifier(HoldButton { down in console.press(button.rawValue, down: down) })
            .accessibilityLabel(String(describing: button))
            .accessibilityAddTraits(.isButton)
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
