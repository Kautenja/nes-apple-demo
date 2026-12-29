//  Program:      nes-py
//  File:         ppu.hpp
//  Description:  This class houses the logic and data for the PPU of an NES
//
//  Copyright (c) 2019 Christian Kauten. All rights reserved.
//
//  Pattern-fetch state adapted from nes-py 301da52f7f75de38 (MIT).
//  See docs/licenses/THIRD-PARTY.txt for provenance.
//

#ifndef NES_PPU_HPP
#define NES_PPU_HPP

#include "picture_bus.hpp"
#include <array>
#include <functional>
#include <string>

namespace NES {

/// The number of visible scan lines (i.e., the height of the screen)
static constexpr int VISIBLE_SCANLINES = 240;
/// The number of visible dots per scan line (i.e., the width of the screen)
static constexpr int SCANLINE_VISIBLE_DOTS = 256;
/// The number of cycles per scanline
static constexpr int SCANLINE_CYCLE_LENGTH = 341;
/// The last cycle of a scan line (changed from 340 to fix render glitch)
static constexpr int SCANLINE_END_CYCLE = 341;
/// The last scanline per frame
static constexpr int FRAME_END_SCANLINE = 261;

/// Only the pipeline and OAM belong to a snapshot. Keep callbacks, the
/// display buffers in the live machine.
class PPUState {
 protected:
    /// The OAM memory (sprites)
    std::vector<NES_Byte> sprite_memory = std::vector<NES_Byte>(64 * 4);
    /// OAM memory (sprites) for the next scanline
    std::vector<NES_Byte> scanline_sprites;

    /// Pattern bytes already fetched for CHR-latch mappers. These bytes must
    /// survive a snapshot: rereading CHR could observe a different bank.
    bool latch_background_valid = false;
    NES_Address latch_background_address = 0;
    NES_Byte latch_background_page = 0;
    NES_Byte latch_background_low = 0;
    NES_Byte latch_background_high = 0;
    std::array<NES_Byte, 16> latch_sprite_patterns = {};

    /// Sprite pattern addresses captured for the timed MMC3 fetch slots.
    std::array<NES_Address, 8> irq_sprite_addresses = {};
    /// The current pipeline state of the PPU
    enum State {
        PRE_RENDER,
        RENDER,
        POST_RENDER,
        VERTICAL_BLANK
    } pipeline_state;

    /// The number of cycles left in the frame
    int cycles;
    /// the current scanline of the frame
    int scanline;
    /// whether the PPU is on an even frame
    bool is_even_frame;

    // Status

    /// whether the PPU is in vertical blanking mode
    bool is_vblank;
    /// whether sprite 0 has been hit (i.e., collision detection)
    bool is_sprite_zero_hit;

    // Registers

    /// the current data address to (read / write) (from / to)
    NES_Address data_address;
    /// a temporary address register
    NES_Address temp_address;
    /// the fine scrolling position
    NES_Byte fine_x_scroll;
    /// TODO: doc
    bool is_first_write;
    /// The address of the data buffer
    NES_Byte data_buffer;
    /// the read / write address for the OAM memory (sprites)
    NES_Byte sprite_data_address;

    // Mask

    /// whether the PPU is showing sprites
    bool is_showing_sprites;
    /// whether the PPU is showing background pixels
    bool is_showing_background;
    /// whether the PPU is hiding sprites along the edges
    bool is_hiding_edge_sprites;
    /// whether the PPU is hiding the background along the edges
    bool is_hiding_edge_background;

    // Setup flags and variables

    /// TODO: doc
    bool is_long_sprites;
    /// whether the PPU is in the interrupt handler
    bool is_interrupting;

    /// TODO: doc
    enum CharacterPage {
        LOW,
        HIGH,
    } background_page, sprite_page;

    /// The value to increment the data address by
    NES_Address data_address_increment;

 public:
    PPUState() { scanline_sprites.reserve(8); }
};

class PPU : public PPUState {
 private:
    /// The callback to fire when entering vertical blanking mode
    Callback vblank_callback;
    /// Fetch selected sprite rows in OAM order, including covered/hidden rows.
    void fetch_latched_sprite_patterns(PictureBus& bus);

    void clock_mapper_address(PictureBus& bus);

    /// The internal screen data structure as a vector representation of a
    /// matrix of height matching the visible scans lines and width matching
    /// the number of visible scan line dots. the data type is 8-bit NES pixel
    /// index corresponding to a value in the NES palette
    NES_Byte nes_pixels[VISIBLE_SCANLINES][SCANLINE_VISIBLE_DOTS] = {};
    NES_Pixel screen[VISIBLE_SCANLINES][SCANLINE_VISIBLE_DOTS] = {};

 public:
    /// A completed CPU PPUADDR write drives the external address bus.
    void observe_cpu_address(PictureBus& bus) {
        if (is_first_write) bus.observe_address(data_address);
    }

    /// Perform a single cycle on the PPU.
    void cycle(PictureBus& bus);

    /// Reset the PPU.
    void reset();

    /// Set the interrupt callback for the CPU.
    ///
    /// @param cb the callback for handling interrupts from the PPU
    ///
    inline void set_interrupt_callback(Callback cb) { vblank_callback = cb; }

    /// TODO: doc
    void do_DMA(const NES_Byte* page_ptr);

    // MARK: Callbacks mapped to CPU address space

    /// Set the control register to a new value.
    ///
    /// @param ctrl the new control register byte
    ///
    void control(NES_Byte ctrl);

    /// Set the mask register to a new value.
    ///
    /// @param mask the new mask value
    ///
    void set_mask(NES_Byte mask);

    /// Set the scroll register to a new value.
    ///
    /// @param scroll the new scroll register value
    ///
    void set_scroll(NES_Byte scroll);

    /// Return the value in the PPU status register.
    NES_Byte get_status();

    /// TODO: doc
    void set_data_address(NES_Byte address);

    /// Read data off the picture bus.
    ///
    /// @param bus the bus to read data off of
    ///
    NES_Byte get_data(PictureBus& bus);

    /// TODO: doc
    void set_data(PictureBus& bus, NES_Byte data);

    /// Set the sprite data address to a new value.
    ///
    /// @param address the new OAM data address
    ///
    inline void set_OAM_address(NES_Byte address) {
        sprite_data_address = address;
    }

    /// Read a byte from OAM memory at the sprite data address.
    ///
    /// @return the byte at the given address in OAM memory
    ///
    inline NES_Byte get_OAM_data() const {
        return sprite_memory[sprite_data_address];
    }

    /// Write a byte to OAM memory at the sprite data address.
    ///
    /// @param value the byte to write to the given address
    ///
    inline void set_OAM_data(NES_Byte value) {
        sprite_memory[sprite_data_address++] = value;
    }

    /// Read-only diagnostic view; sample at frame completion on the engine thread.
    inline const NES_Byte* get_palette_buffer() const { return *nes_pixels; }

    /// True for the three PPU dots following publication of a complete frame.
    /// A caller stepping three dots per CPU cycle observes this exactly once.
    inline bool is_video_frame_complete() const {
        return pipeline_state == PRE_RENDER && cycles >= 1 && cycles <= 3;
    }

    /// Return a pointer to the screen buffer.
    inline NES_Pixel* get_screen_buffer() { return *screen; }
};

}  // namespace NES

#endif  // NES_PPU_HPP
