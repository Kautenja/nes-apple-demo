//  Program:      nes-py
//  File:         cartridge.cpp
//  Description:  This class houses the logic and data for an NES cartridge
//
//  Copyright (c) 2019 Christian Kauten. All rights reserved.
//

#include "cartridge.hpp"
#include <stdexcept>
#include <fstream>

void Cartridge::loadFromFile(std::string path) {
    // create a stream to load the ROM file
    std::ifstream romFile (path, std::ios_base::binary | std::ios_base::in);
    romFile.exceptions(std::ios::failbit | std::ios::badbit);
    // create a byte vector for the iNES header
    std::vector<NES_Byte> header;
    header.resize(0x10);
    romFile.read(reinterpret_cast<char*>(&header[0]), 0x10);
    if (header[0] != 'N' || header[1] != 'E' || header[2] != 'S' ||
        header[3] != 0x1a || !header[4]) {
        throw std::runtime_error("Invalid iNES header");
    }
    if (header[6] & 0x04) {
        romFile.ignore(512);  // Skip the optional trainer before PRG ROM.
    }
    // read internal data
    name_table_mirroring = header[6] & 0xB;
    mapper_number = ((header[6] >> 4) & 0xf) | (header[7] & 0xf0);
    has_extended_ram = header[6] & 0x2;
    // read PRG-ROM 16KB banks
    NES_Byte banks = header[4];
    prg_rom.resize(0x4000 * banks);
    romFile.read(reinterpret_cast<char*>(&prg_rom[0]), 0x4000 * banks);
    // read CHR-ROM 8KB banks
    NES_Byte vbanks = header[5];
    if (!vbanks)
        return;
    chr_rom.resize(0x2000 * vbanks);
    romFile.read(reinterpret_cast<char*>(&chr_rom[0]), 0x2000 * vbanks);
}
