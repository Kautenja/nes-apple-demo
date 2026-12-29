import SwiftUI

/// Live controls for one console. The same controls fit a sheet or a docked panel.
struct ConsoleSettings: View {
    @Bindable var console: Console
    let horizontal: Bool
    let dismiss: () -> Void

    private let names = ["Pulse 1", "Pulse 2", "Triangle", "Noise", "DMC", "Master"]

    var body: some View {
        VStack(spacing: 14) {
            HStack {
                Text("Clock & Mixer").font(.headline)
                Spacer()
                Button("Reset") { console.resetMix() }
                Button("Done", action: dismiss).bold()
            }
            Divider()
            if horizontal {
                HStack(alignment: .top, spacing: 24) {
                    VStack(spacing: 12) {
                        clock
                        channel(5)
                        soloHint
                        resetHint
                    }
                    VStack(spacing: 4) { voices }
                }
            } else {
                ScrollView {
                    VStack(spacing: 12) {
                        clock
                        Divider()
                        voices
                        soloHint
                        Divider()
                        channel(5)
                        resetHint
                    }
                }
            }
        }
        .padding(18)
        .background(.thinMaterial, in: RoundedRectangle(cornerRadius: 18))
        .tint(.orange)
    }

    private var resetHint: some View {
        #if os(macOS)
        let hint = Text("Double-click a slider to reset it.")
        #else
        let hint = Text("Double-tap a slider to reset it.")
        #endif
        return hint.font(.caption).foregroundStyle(.secondary)
            .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var clock: some View {
        let speed = console.clockMultiplier.formatted(.percent.precision(.fractionLength(0...1)))
        return VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text("CPU clock").bold()
                Spacer()
                Text(speed).monospacedDigit()
            }
            Slider(value: $console.clockMultiplier, in: 0.25...2)
                .resetOnDoubleTap { console.clockMultiplier = 1 }
                .accessibilityLabel("CPU clock")
                .accessibilityValue(speed)
            Text("Speed and pitch change together.")
                .font(.caption).foregroundStyle(.secondary)
        }
    }

    private var soloHint: some View {
        Text(console.solo.map { "Soloing \(names[$0]). Tap again to clear." } ?? "Tap a voice name to solo it.")
            .font(.caption)
            .foregroundStyle(console.solo == nil ? Color.secondary : .orange)
            .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var voices: some View {
        ForEach(0..<5, id: \.self) { index in channel(index) }
    }

    private func channel(_ index: Int) -> some View {
        HStack(spacing: 8) {
            if index < 5 {
                Button {
                    console.solo = console.solo == index ? nil : index
                } label: {
                    Text(names[index]).frame(maxWidth: .infinity, alignment: .leading)
                }
                .buttonStyle(.bordered)
                .tint(console.solo == index ? .orange : .secondary)
                .opacity(console.solo == nil || console.solo == index ? 1 : 0.6)
                .accessibilityLabel("Solo \(names[index])")
                .accessibilityValue(console.solo == index ? "On" : "Off")
                .frame(width: 92)
            } else {
                Text("Master").bold().frame(width: 92, alignment: .leading)
            }
            Slider(value: $console.levels[index], in: 0...2)
                .resetOnDoubleTap { console.levels[index] = 1 }
                .accessibilityLabel(names[index])
                .accessibilityValue(percent(index))
            Text(percent(index)).font(.caption.monospacedDigit())
                .frame(width: 40, alignment: .trailing)
        }
        .frame(minHeight: 40)
    }

    private func percent(_ index: Int) -> String {
        "\(Int((console.levels[index] * 100).rounded()))%"
    }
}

private extension View {
    func resetOnDoubleTap(_ reset: @escaping () -> Void) -> some View {
        contentShape(Rectangle())
            .simultaneousGesture(TapGesture(count: 2).onEnded { reset() })
            .accessibilityAction(named: Text("Reset to 100%")) { reset() }
    }
}
