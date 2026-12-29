// NES APU snapshot support.
// Copyright 2020 Christian Kauten
// Nes_Snd_Emu 0.1.7. Copyright (C) 2003-2005 Shay Green. GNU LGPL license.
//
// This program is free software: you can redistribute it and/or modify
// it under the terms of the GNU General Public License as published by
// the Free Software Foundation, either version 3 of the License, or
// (at your option) any later version.
// This program is distributed in the hope that it will be useful,
// but WITHOUT ANY WARRANTY; without even the implied warranty of
// MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
// GNU General Public License for more details.
// You should have received a copy of the GNU General Public License
// along with this program.  If not, see <http://www.gnu.org/licenses/>.
//

#ifndef APU_SNAPSHOT_H
#define APU_SNAPSHOT_H

#include <string>
#include <cstring>
#include <vector>
#include "blargg_common.h"

struct apu_snapshot_t {
    typedef BOOST::uint8_t byte;

    typedef byte env_t[3];

    /// register $4000-$4013
    byte w40xx[0x14];
    /// enables
    byte w4015;
    /// mode
    byte w4017;
    BOOST::uint16_t delay;
    byte step;
    byte irq_flag;

    /// The square oscillator.
    struct square_t {
        BOOST::uint16_t delay;
        env_t env;
        byte length;
        byte phase;
        byte swp_delay;
        byte swp_reset;
        byte unused[1];

    } square1, square2;

    /// The triangle oscillator.
    struct triangle_t {
        BOOST::uint16_t delay;
        byte length;
        byte phase;
        byte linear_counter;
        byte linear_mode;

    } triangle;

    /// The noise oscillator.
    struct noise_t {
        BOOST::uint16_t delay;
        env_t env;
        byte length;
        BOOST::uint16_t shift_reg;

    } noise;

    /// The DMC sampler.
    struct dmc_t {
        BOOST::uint16_t delay;
        BOOST::uint16_t remain;
        BOOST::uint16_t addr;
        byte buf;
        byte bits_remain;
        byte bits;
        byte buf_empty;
        byte silence;
        byte irq_flag;

    } dmc;

    // enum { tag = 'APUR' };
    // void swap();
};
BOOST_STATIC_ASSERT( sizeof (apu_snapshot_t) == 72 );

#endif  // APU_SNAPSHOT_H
