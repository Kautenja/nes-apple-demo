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
guard FileManager.default.isReadableFile(atPath: romPath) else {
    fatalError("Cannot read ROM: \(romPath)")
}
let emu = NESEmulator(romPath: romPath)!
print(emu.height, emu.width)
let screenBuffer = emu.getScreenBuffer()
print(screenBuffer)
let memoryBuffer = emu.getMemoryBuffer()
print(memoryBuffer)
let controller1 = emu.getController(0)
print(controller1)
let controller2 = emu.getController(1)
print(controller2)
emu.reset()
emu.step()
