//
//  main.swift
//  nesSwift
//
//  Created by James Kauten on 5/26/19.
//  Copyright © 2019 Kautenja. All rights reserved.
//

import Foundation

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
for _ in 0..<(smokeTest ? 60 : 1) {
    emu.step()
}
if smokeTest {
    guard pixels.contains(where: { $0 != pixels[0] }) else {
        fatalError("Expected a nonuniform demo frame")
    }
    player.pointee = 0x81
    emu.step()
    player.pointee &= ~UInt8(1)
    emu.step()
    precondition(player.pointee == 0x80)
    player.pointee = 0
}
print("\(emu.width) × \(emu.height), \(emu.bytesPerRow) bytes per row")
