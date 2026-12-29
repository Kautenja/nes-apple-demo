//  Program:      nes-py
//  File:         mapper_AxROM.hpp
//  Description:  AxROM banking adapted for RackNES callbacks
//
//  Copyright (c) 2019 Christian Kauten. All rights reserved.
//
//  Adapted from nes-py 301da52f7f75de38 (MIT), mapper_AxROM.hpp/.cpp
//  and mapper_bank.hpp. See docs/licenses/THIRD-PARTY.txt.

#ifndef NES_MAPPERS_MAPPER_AXROM_HPP
#define NES_MAPPERS_MAPPER_AXROM_HPP

#include <algorithm>
#include <array>
#include <string>
#include "../rom.hpp"

namespace NES {

/// Mapper 7: one 32 KiB PRG window, 8 KiB CHR RAM and one-screen mirroring.
class MapperAxROM : public ROM::Mapper {
 private:
    /// PRG bits 0--2 and nametable page bit 4; other bits are not connected.
    NES_Byte bank_select = 0;
    /// Writable pattern memory, allocated with the mapper before playback.
    std::array<NES_Byte, 0x2000> character_ram = {};
    /// NES 2.0 submapper 2 resolves writes against the old PRG bank.
    bool bus_conflicts;
    /// Notify the owning picture bus only after a mirroring change.
    Callback mirroring_callback;

 public:
    /// Accept only bounded standard CHR-RAM layouts before ROM allocation.
    /// iNES and NES 2.0 submappers 0/1 use the upstream no-conflict policy.
    static bool supports(const std::array<NES_Byte, 16>& header,
                         std::streamoff file_size) {
        if (header[0] != 'N' || header[1] != 'E' || header[2] != 'S' ||
            header[3] != 0x1A || (header[6] & 0xFE) != 0x70 || header[5])
            return false;
        // Whole power-of-two 32 KiB banks, up to the three-bit latch limit.
        const unsigned banks = header[4];
        if (banks < 2 || banks > 16 || (banks & (banks - 1)) ||
            file_size != 16 + static_cast<std::streamoff>(banks) * 0x4000)
            return false;
        if (header[7] == 0) {
            // Legacy RAM-size zero/one is commonly present even without RAM.
            if (header[8] > 1) return false;
            for (std::size_t i = 9; i < header.size(); ++i)
                if (header[i]) return false;
            return true;
        }
        // NES 2.0: mapper 7, submapper 0/1/2, 8 KiB volatile CHR RAM,
        // no PRG RAM, no extended ROM sizes, NTSC and no extra devices.
        if (header[7] != 0x08 || (header[8] & 0x0F) ||
            (header[8] >> 4) > 2 || header[9] || header[10] || header[11] != 7)
            return false;
        for (std::size_t i = 12; i < header.size(); ++i)
            if (header[i]) return false;
        return true;
    }

    /// Create a freshly powered mapper; the factory attaches the bus later.
    MapperAxROM(ROM& cart, Callback callback, bool conflicts = false) :
        Mapper(cart), bus_conflicts(conflicts), mirroring_callback(callback) { }

    /// Copy state while explicitly rebinding ROM storage and the bus callback.
    MapperAxROM(ROM& cart, const MapperAxROM& other, Callback callback) :
        Mapper(cart), bank_select(other.bank_select),
        character_ram(other.character_ram), bus_conflicts(other.bus_conflicts),
        mirroring_callback(callback) { }

    /// A standalone mapper copy borrows the same ROM; cartridge copies rebind.
    MapperAxROM* clone() override { return new MapperAxROM(*this); }

    void copy_state(const Mapper& source) override {
        const auto& other = static_cast<const MapperAxROM&>(source);
        extended_ram = other.extended_ram;
        bank_select = other.bank_select;
        character_ram = other.character_ram;
    }

    NameTableMirroring getNameTableMirroring() const override {
        return bank_select & 0x10 ? ONE_SCREEN_HIGHER : ONE_SCREEN_LOWER;
    }

    NES_Byte readPRG(NES_Address address) override {
        const auto& memory = rom.getROM();
        const std::size_t count = memory.size() / 0x8000;
        if (!count) return 0;
        const std::size_t bank = (bank_select & 7) % count;
        return memory[bank * 0x8000 + (address & 0x7FFF)];
    }

    void writePRG(NES_Address address, NES_Byte value) override {
        if (bus_conflicts) value &= readPRG(address);
        const bool changed_page = (bank_select ^ value) & 0x10;
        bank_select = value & 0x17;
        if (changed_page && mirroring_callback) mirroring_callback();
    }

    NES_Byte readCHR(NES_Address address) override {
        return character_ram[address & 0x1FFF];
    }

    void writeCHR(NES_Address address, NES_Byte value) override {
        character_ram[address & 0x1FFF] = value;
    }
};

}  // namespace NES

#endif  // NES_MAPPERS_MAPPER_AXROM_HPP
