//
//  main.swift
//  NES Apple Demo
//
//  Created by James Kauten on 5/26/19.
//  Copyright © 2019 Kautenja. All rights reserved.
//

import Foundation
import AVFAudio

/// Render the same player graph as the app without opening a speaker.
@MainActor
func verifyPlayback(_ machine: NESEmulator) throws {
    let engine = AVAudioEngine()
    guard let output = ConsoleAudio(engine: engine),
          let format = AVAudioFormat(standardFormatWithSampleRate: 44100, channels: 2),
          let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: 512) else {
        fatalError("Cannot create the offline audio graph")
    }
    try engine.enableManualRenderingMode(.offline, format: format, maximumFrameCount: 512)
    try output.start()
    defer { output.stop() }
    for _ in 0..<3 { try output.enqueue(machine) }
    var peak: Float = 0
    for _ in 0..<4 {
        guard try engine.renderOffline(512, to: buffer) == .success,
              let data = buffer.floatChannelData else { fatalError("Audio render failed") }
        for i in 0..<Int(buffer.frameLength) {
            precondition(data[0][i].isFinite && data[1][i].isFinite)
            peak = max(peak, abs(data[0][i]))
        }
    }
    precondition(peak > 0, "Expected signal through the player and sample rate converter")
}


let defaultROM = URL(fileURLWithPath: #filePath)
    .deletingLastPathComponent().deletingLastPathComponent()
    .appendingPathComponent("ROMs/ChaosCartridge.nes")
let romPath = CommandLine.arguments.dropFirst().first ?? defaultROM.path
guard let emu = NESEmulator(romPath: romPath) else {
    FileHandle.standardError.write(Data("Cannot load cartridge: \(romPath)\n".utf8))
    exit(1)
}
guard emu.width == 256, emu.height == 240, emu.bytesPerRow == 1024,
      let player = emu.getController(0), emu.getController(1) != nil,
      emu.getController(2) == nil, emu.getController(-1) == nil else {
    fatalError("Unexpected screen or controller layout")
}
emu.reset()
let pixels = UnsafeBufferPointer(start: emu.getScreenBuffer(), count: Int(emu.pixels))
let smokeTest = CommandLine.arguments.contains("--smoke-test")
var peak = 0
var sampleCount = 0
var testedPlayback = false
for frame in 0..<(smokeTest ? 90 : 1) {
    if frame == 30 { player.pointee = 1 }
    if frame == 50 { player.pointee = 0 }
    emu.step()
    let count = Int(emu.audioSampleCount)
    precondition((798...800).contains(count))
    sampleCount += count
    for sample in UnsafeBufferPointer(start: emu.audioSamples, count: count) {
        peak = max(peak, abs(Int(sample)))
    }
    if smokeTest && !testedPlayback && peak > 128 {
        try MainActor.assumeIsolated { try verifyPlayback(emu) }
        testedPlayback = true
    }
}
if smokeTest {
    let expected = 90 * NESEmulator.frameDuration * NESEmulator.audioSampleRate
    precondition(abs(Double(sampleCount) - expected) < 2)
    precondition(testedPlayback, "Expected audible demo output")
    guard pixels.contains(where: { $0 != pixels[0] }) else {
        fatalError("Expected a nonuniform demo frame")
    }
    player.pointee = 0x81
    emu.step()
    player.pointee &= ~UInt8(1)
    emu.step()
    precondition(player.pointee == 0x80)
    player.pointee = 0
    emu.backup()
    emu.step()
    emu.restore()
    precondition(emu.audioSampleCount == 0)
    emu.step()
    precondition(emu.audioSampleCount > 0)
    // A fixed host time slice should produce the same duration at every speed.
    precondition(emu.clockMultiplier == 1)
    for rate in [0.25, 0.375, 0.731, 0.999, 1.0, 1.001, 1.2345, 1.875, 2.0] {
        emu.clockMultiplier = rate
        precondition(abs(emu.clockMultiplier - rate) < 0.000001)
        for _ in 0..<4 {
            emu.step()
            precondition((798...800).contains(emu.audioSampleCount))
        }
    }
    emu.setGain(0, channel: 5)
    emu.step()
    emu.step()
    let muted = UnsafeBufferPointer(start: emu.audioSamples, count: Int(emu.audioSampleCount))
    precondition(muted.allSatisfy { $0 == 0 })
    print("PCM samples \(sampleCount), peak \(peak)")
}
print("\(emu.width) × \(emu.height), \(emu.bytesPerRow) bytes per row")
