import AVFAudio

/// Each running console owns one graph. Only copied PCM reaches the audio thread.
@MainActor
final class ConsoleAudio {
    private let engine: AVAudioEngine
    private let player = AVAudioPlayerNode()
    private let format: AVAudioFormat
    private var pending = 0

    init?(engine: AVAudioEngine = AVAudioEngine()) {
        self.engine = engine
        guard let format = AVAudioFormat(standardFormatWithSampleRate: NESEmulator.audioSampleRate,
                                         channels: 1) else { return nil }
        self.format = format
        engine.attach(player)
        #if compiler(>=6.4)
        if #available(iOS 27, macOS 27, visionOS 27, *) {
            do {
                try engine.connectNode(player, to: engine.mainMixerNode, format: format)
            } catch {
                return nil
            }
            return
        }
        #endif
        engine.connect(player, to: engine.mainMixerNode, format: format)
    }

    func start() throws {
        #if os(iOS) || os(visionOS)
        let session = AVAudioSession.sharedInstance()
        try session.setCategory(.playback, options: .mixWithOthers)
        try session.setActive(true)
        #endif
        try engine.start()
    }

    func stop() {
        player.stop()
        engine.stop()
    }

    var running: Bool { engine.isRunning }

    /// Prime two frames before starting. Correct small differences between the
    /// display timer and the output clock without building unbounded latency.
    var framesNeeded: Int {
        if pending >= 4 { return 0 }
        return pending <= 1 ? 2 : 1
    }

    func enqueue(_ machine: NESEmulator) throws {
        let count = AVAudioFrameCount(machine.audioSampleCount)
        guard count > 0, let pcm = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: count),
              let output = pcm.floatChannelData?[0] else { return }
        pcm.frameLength = count
        let input = machine.audioSamples
        for i in 0..<Int(count) {
            output[i] = Float(input[i]) / 32768
        }
        pending += 1
        player.scheduleBuffer(pcm, completionCallbackType: .dataRendered) { [weak self] _ in
            Task { @MainActor in self?.pending -= 1 }
        }
        guard pending >= 2, !player.isPlaying else { return }
        #if compiler(>=6.4)
        if #available(iOS 27, macOS 27, visionOS 27, *) {
            try player.playAudio()
            return
        }
        #endif
        player.play()
    }
}
