//
//  emulator_wrapper.mm
//  NES Apple Demo
//
//  Created by James Kauten on 5/26/19.
//  Copyright © 2019 Kautenja. All rights reserved.
//  Attribution to: https://stackoverflow.com/questions/37804467/include-c-header-file-in-swift
//

#import <Foundation/Foundation.h>
#import "emulator_wrapper.h"
#include "include/emulator.hpp"
#include <algorithm>
#include <array>
#include <cmath>
#include <memory>

// Use an extension on NESEmulator because we need to use Emulator,
// but we couldn't do it in mywrapper.h, which is visible from Swift and thus
// can't contain C++ stuff.
@interface NESEmulator () {
    std::unique_ptr<NES::Emulator> emulator;
    // A frame produces ~799 samples. Leave room for fractional resampling.
    std::array<int16_t, 1024> samples;
    NSUInteger sampleCount;
    uint64_t clockHz;
    uint64_t cycleRemainder;
}
@end

@implementation NESEmulator

- (instancetype)initWithRomPath:(NSString *)romPath {
    self = [super init];
    if (self) {
        try {
            clockHz = NES::CLOCK_RATE;
            emulator = std::make_unique<NES::Emulator>();
            if (!emulator->load_game(romPath.fileSystemRepresentation)) return nil;
        } catch (...) {
            return nil;
        }
    }
    return self;
}

- (int)width {
    return emulator->WIDTH;
}

- (int)height {
    return emulator->HEIGHT;
}

- (int)pixels {
    return self.height * self.width;
}

- (int)bytesPerRow {
    return sizeof(NES::NES_Pixel) * self.width;
}

- (UInt32*)getScreenBuffer {
    return emulator->get_screen_buffer();
}

- (UInt8*)getMemoryBuffer {
    return emulator->get_memory_buffer();
}

- (UInt8*)getController:(int)port {
    return port >= 0 && port < 2 ? emulator->get_controller(port) : nullptr;
}

- (double)clockMultiplier {
    return double(clockHz) / NES::CLOCK_RATE;
}

- (void)setClockMultiplier:(double)multiplier {
    if (!std::isfinite(multiplier)) return;
    const double speed = std::max(0.25, std::min(2.0, multiplier));
    clockHz = std::lround(NES::CLOCK_RATE * speed);
    emulator->set_clock_rate(clockHz);
}

- (void)setGain:(float)value channel:(unsigned int)channel {
    emulator->set_audio_level(channel, value);
}

- (void)reset {
    cycleRemainder = 0;
    _playerPolled = NO;
    sampleCount = 0;
    emulator->reset();
}

+ (double)audioSampleRate {
    return NES::APU::SAMPLE_RATE;
}

+ (double)frameDuration {
    return double(NES::CYCLES_PER_FRAME) / NES::CLOCK_RATE;
}

- (const int16_t *)audioSamples {
    return samples.data();
}

- (NSUInteger)audioSampleCount {
    return sampleCount;
}

- (void)step {
    // Vary the CPU budget and resampler together. Keep the host timer and
    // PCM duration fixed, carrying fractional cycles into the next slice.
    const auto budget = NES::CYCLES_PER_FRAME * clockHz + cycleRemainder;
    cycleRemainder = budget % NES::CLOCK_RATE;
    for (uint64_t cycle = 0; cycle < budget / NES::CLOCK_RATE; ++cycle)
        emulator->cycle([] {});
    _playerPolled = emulator->take_player_poll();
    sampleCount = emulator->read_audio(samples.data(), samples.size());
}

- (void)backup {
    emulator->save();
}

- (void)restore {
    _playerPolled = NO;
    sampleCount = 0;
    emulator->restore();
}

@end
