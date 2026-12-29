// Standalone regression checks for the RackNES port. No cartridge dumps needed.
#include "apu.hpp"
#include "cartridge.hpp"
#include <algorithm>
#include <array>
#include <cassert>
#include <cstdio>
#include <fstream>
#include <memory>

// Feed one oscillator at a time. Without the DMC read callback the sample
// channel cannot fetch any data from the cartridge.
static void checkVoice(unsigned channel) {
    NES::APU apu;
    unsigned reads = 0;
    apu.set_dmc_reader([&](void*, cpu_addr_t address) {
        assert(address >= 0xc000);
        ++reads;
        return 0x33;
    });
    apu.reset();
    auto write = [&](uint16_t address, uint8_t value) {
        apu.write(address, value);
        apu.cycle();
    };
    const uint16_t base = 0x4000 + 4 * channel;
    if (channel == 4) {
        write(0x4010, 0x4f);
        write(0x4012, 0);
        write(0x4013, 1);
        write(0x4015, 0x10);
    } else {
        write(0x4015, 1 << channel);
        write(base, channel == 2 ? 0xff : 0xbf);
        write(base + 2, channel == 3 ? 5 : 96);
        write(base + 3, 0x08);
    }
    std::array<int16_t, 1024> pcm;
    for (int frame = 0; frame < 3; ++frame) {
        for (uint64_t i = 0; i < NES::CYCLES_PER_FRAME; ++i) apu.cycle();
        const long count = apu.read_samples(pcm.data(), pcm.size());
        assert(count >= 798 && count <= 800);
        const auto range = std::minmax_element(pcm.begin(), pcm.begin() + count);
        assert(*range.second - *range.first > 100);
    }
    assert((reads != 0) == (channel == 4));

    auto hasSignal = [&] {
        for (uint64_t i = 0; i < NES::CYCLES_PER_FRAME; ++i) apu.cycle();
        const long count = apu.read_samples(pcm.data(), pcm.size());
        return std::any_of(pcm.begin(), pcm.begin() + count, [](int16_t s) { return s != 0; });
    };
    apu.set_level(channel, 0);
    hasSignal(); // Allow one block for the gain ramp.
    assert(!hasSignal());
    apu.set_level(channel, 1);
    assert(hasSignal());
    apu.set_level(5, 0);
    hasSignal();
    assert(!hasSignal());
}

static void checkBanks(const char* path, int id) {
    // Fill each 8 KiB PRG window and each 4 KiB CHR window with its index.
    std::array<uint8_t, 16> header = {'N', 'E', 'S', 0x1a, 4, 0};
    header[5] = id == 7 ? 0 : 2;
    header[6] = id << 4;
    std::ofstream file(path, std::ios::binary);
    file.write(reinterpret_cast<const char*>(header.data()), header.size());
    for (int i = 0; i < 8; ++i) file << std::string(0x2000, char(i));
    for (int i = 0; i < 2 * header[5]; ++i) file << std::string(0x1000, char(i));
    file.close();
    assert(file.good());
    std::unique_ptr<NES::Cartridge> cart(NES::Cartridge::create(path, [] {}));
    assert(cart && cart->get_mapper_number() == id);
    auto& mapper = *cart->get_mapper();
    auto window = [&](unsigned start, unsigned end, int bank) {
        assert(mapper.readPRG(start) == bank && mapper.readPRG(end) == bank);
    };
    window(0x8000, 0x9fff, 0);
    if (id == 7) {
        window(0xe000, 0xffff, 3);
        mapper.writePRG(0xffff, 0x11);
        window(0x8000, 0x9fff, 4);
        window(0xa000, 0xbfff, 5);
        assert(mapper.getNameTableMirroring() == NES::ONE_SCREEN_HIGHER);
    } else if (id == 4) {
        mapper.writePRG(0x8000, 6);
        mapper.writePRG(0x8001, 3);
        window(0x8000, 0x9fff, 3);
        window(0xa000, 0xbfff, 1);
        mapper.writePRG(0x8000, 0x46);
        window(0x8000, 0x9fff, 6);
        window(0xc000, 0xdfff, 3);
    } else {
        mapper.writePRG(0xa000, 3);
        window(0x8000, 0x9fff, 3);
        window(0xa000, 0xbfff, 5);
        mapper.writePRG(0xb000, 1);
        mapper.writePRG(0xc000, 2);
        assert(mapper.readCHR(0x0fd8) == 2);
        assert(mapper.readCHR(0x0fff) == 1);
        assert(mapper.readCHR(0x1000) == 0);
    }
    window(0xe000, 0xffff, 7);
}

int main(int argc, char** argv) {
    assert(argc == 2);
    for (unsigned channel = 0; channel < 5; ++channel) checkVoice(channel);
    for (int id : {4, 7, 9}) checkBanks(argv[1], id);
    std::remove(argv[1]);
    std::puts("Passed five APU voices and MMC3, AxROM and MMC2 bank checks");
}
