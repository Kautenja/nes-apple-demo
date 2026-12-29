//  Program:      nes-py
//  File:         apu.hpp
//  Description:  This class houses the logic and data for an NES APU
//
//  Copyright (c) 2020 Christian Kauten. All rights reserved.
//

#ifndef NES_APU_HPP
#define NES_APU_HPP

#include "common.hpp"
#include "apu/Nes_Apu.h"
#include "apu/apu_snapshot.h"

namespace NES {

/// The Audio Processing Unit (APU) of the NES.
class APU {
 private:
    Blip_Buffer buffer;
    Nes_Apu apu;

 public:
    static constexpr uint32_t SAMPLE_RATE = 48000;

    APU() {
        if (buffer.sample_rate(SAMPLE_RATE, 50)) throw std::bad_alloc();
        buffer.clock_rate(CLOCK_RATE);
        // Sum pulse 1/2, triangle, noise and DMC before converting to PCM.
        apu.output(&buffer);
    }

    void save(apu_snapshot_t& state) const { apu.save_snapshot(&state); }

    void restore(const apu_snapshot_t& state) {
        // load_snapshot resets the oscillators. Clear only pending samples.
        buffer.clear();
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
        buffer.clear();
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
        buffer.end_frame(1);
    }

    long read_samples(int16_t* samples, long capacity) {
        return buffer.read_samples(samples, capacity);
    }
};

}  // namespace NES

#endif  // NES_APU_HPP
