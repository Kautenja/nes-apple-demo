//  Program:      nes-py
//  File:         apu.hpp
//  Description:  This class houses the logic and data for an NES APU
//
//  Copyright (c) 2020 Christian Kauten. All rights reserved.
//

#ifndef NES_APU_HPP
#define NES_APU_HPP

#include <algorithm>
#include <array>
#include <cmath>
#include "common.hpp"
#include "apu/Nes_Apu.h"
#include "apu/apu_snapshot.h"

namespace NES {

/// The Audio Processing Unit (APU) of the NES.
class APU {
 private:
    std::array<Blip_Buffer, Nes_Apu::osc_count> buffers;
    // Pulse 1, pulse 2, triangle, noise, DMC and master.
    std::array<float, 6> levels = {{1, 1, 1, 1, 1, 1}};
    std::array<float, 6> previous = levels;
    Nes_Apu apu;

 public:
    static constexpr uint32_t SAMPLE_RATE = 48000;

    APU() {
        for (unsigned i = 0; i < buffers.size(); ++i) {
            if (buffers[i].sample_rate(SAMPLE_RATE, 50)) throw std::bad_alloc();
            buffers[i].clock_rate(CLOCK_RATE);
            apu.osc_output(i, &buffers[i]);
        }
    }

    void set_clock_rate(long hz) {
        for (auto& buffer : buffers) buffer.clock_rate(hz);
    }

    void set_level(unsigned channel, float value) {
        if (channel < levels.size() && std::isfinite(value))
            levels[channel] = std::max(0.f, std::min(2.f, value));
    }

    void save(apu_snapshot_t& state) const { apu.save_snapshot(&state); }

    void restore(const apu_snapshot_t& state) {
        // load_snapshot resets the oscillators. Clear only pending samples.
        for (auto& buffer : buffers) buffer.clear();
        previous = levels;
        apu.load_snapshot(state);
    }

    /// @brief Set the DMC Reader on the APU. The DMC Reader is a callback for
    /// reading audio samples from RAM for DMC playback.
    ///
    /// @param callback the callback function for reading RAM from memory
    ///
    inline void set_dmc_reader(RomReaderCallback callback) {
        apu.dmc_reader(callback);
    }

    /// Poll the level without acknowledging $4015. Notifier callbacks only
    /// report changes to scheduling, not necessarily an asserted interrupt.
    bool irq_pending() const { return apu.earliest_irq() == Nes_Apu::irq_waiting; }

    /// @brief Set the callback function for IRQ interrupting the CPU.
    ///
    /// @param callback the callback method that interrupts the CPU (IRQ)
    ///
    inline void set_irq_callback(APU_IRQ_InterruptCallback callback) {
        apu.irq_notifier(callback);
    }

    inline void reset() {
        apu.reset();
        for (auto& buffer : buffers) buffer.clear();
        previous = levels;
    }

    inline NES_Byte read_status() { return apu.read_status(1); }

    /// @brief Write a value from to APU registers.
    ///
    /// @param addr the address to write to
    /// @param value the value to write to the register
    ///
    inline void write(NES_Address addr, NES_Byte value) {
        apu.write_register(1, addr, value);
    }

    /// @brief Run a cycle on the APU (increment number of elapsed cycles).
    inline void cycle() {
        apu.end_frame(1);
        for (auto& buffer : buffers) buffer.end_frame(1);
    }

    long read_samples(int16_t* samples, long capacity) {
        // All voices share one clock and fractional phase. Drain silent voices
        // too, so unmuting never replays old samples. Ramp changes over a block.
        const long count = std::min(capacity, buffers[0].samples_avail());
        if (count <= 0) return 0;
        std::array<float, 1024> mix = {};
        const long size = std::min(count, long(mix.size()));
        for (unsigned voice = 0; voice < buffers.size(); ++voice) {
            buffers[voice].read_samples(samples, size);
            const float start = previous[voice] * previous.back();
            const float end = levels[voice] * levels.back();
            const float delta = (end - start) / size;
            for (long i = 0; i < size; ++i)
                mix[i] += samples[i] * (start + (i + 1) * delta);
        }
        for (long i = 0; i < size; ++i)
            samples[i] = static_cast<int16_t>(std::max(-32768.f, std::min(32767.f, mix[i])));
        previous = levels;
        return size;
    }
};

}  // namespace NES

#endif  // NES_APU_HPP
