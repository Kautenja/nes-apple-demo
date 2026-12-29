//  Program:      nes-py
//  File:         cpu.hpp
//  Description:  This class houses the logic and data for the NES CPU
//
//  Copyright (c) 2019 Christian Kauten. All rights reserved.
//

#ifndef NES_CPU_HPP
#define NES_CPU_HPP

#include "common.hpp"
#include "cpu_opcodes.hpp"
#include "main_bus.hpp"

namespace NES {

/// The MOS6502 CPU for the Nintendo Entertainment System (NES).
class CPU {
 private:
    /// The program counter register
    NES_Address register_PC = 0x34;
    /// The stack pointer register
    NES_Byte register_SP = 0xFD;
    /// The A register
    NES_Byte register_A = 0;
    /// The X register
    NES_Byte register_X = 0;
    /// The Y register
    NES_Byte register_Y = 0;

    /// The flags register
    union {
        struct {
            bool N : 1,
                 V : 1,
                   : 1,
                 B : 1,
                 D : 1,
                 I : 1,
                 Z : 1,
                 C : 1;
        } bits;
        NES_Byte byte;
    } flags = {.byte = 0b00110100};

    /// Edge-latched NMI, serviced before level IRQ at an instruction boundary.
    bool nmi_pending = false;

    /// Stack status uses hardware bit positions.
    NES_Byte status_byte(bool brk) const {
        return (flags.bits.N << 7) | (flags.bits.V << 6) | 0x20 | (brk << 4) |
            (flags.bits.D << 3) | (flags.bits.I << 2) | (flags.bits.Z << 1) | flags.bits.C;
    }
    void set_status_byte(NES_Byte value) {
        flags.bits.N = value & 0x80; flags.bits.V = value & 0x40;
        flags.bits.B = false; flags.bits.D = value & 8; flags.bits.I = value & 4;
        flags.bits.Z = value & 2; flags.bits.C = value & 1;
    }

    /// The number of cycles to skip
    int skip_cycles = 0;
    /// The number of cycles the CPU has run
    int cycles = 0;

    /// Set the zero and negative flags based on the given value.
    ///
    /// @param value the value to set the zero and negative flags using
    ///
    inline void set_ZN(NES_Byte value) {
        flags.bits.Z = !value; flags.bits.N = value & 0x80;
    }

    /// Read a 16-bit address from the bus given an address.
    ///
    /// @param bus the bus to read data from
    /// @param address the address in memory to read an address from
    /// @return the 16-bit address located at the given memory address
    ///
    inline NES_Address read_address(MainBus &bus, NES_Address address) const {
        return bus.read(address) | bus.read(address + 1) << 8;
    }

    /// Push a value onto the stack.
    ///
    /// @param bus the bus to read data from
    /// @param value the value to push onto the stack
    ///
    inline void push_stack(MainBus &bus, NES_Byte value) {
        bus.write(0x100 | register_SP--, value);
    }

    /// Pop a value off the stack.
    ///
    /// @param bus the bus to read data from
    /// @return the value on the top of the stack
    ///
    inline NES_Byte pop_stack(MainBus &bus) {
        return bus.read(0x100 | ++register_SP);
    }

    /// Increment the skip cycles if two addresses refer to different pages.
    ///
    /// @param a an address
    /// @param b another address
    /// @param inc the number of skip cycles to add
    ///
    inline void set_page_crossed(NES_Address a, NES_Address b, int inc = 1) {
        if ((a & 0xff00) != (b & 0xff00)) skip_cycles += inc;
    }

    /// Execute an implied mode instruction.
    ///
    /// @param bus the bus to read and write data from and to
    /// @param opcode the opcode of the operation to perform
    /// @return true if the instruction succeeds
    ///
    bool implied(MainBus &bus, NES_Byte opcode);

    /// The flag to check for a branch operation.
    enum class BranchFlagType: NES_Byte {
        Negative,
        Overflow,
        Carry,
        Zero,
    };

    /// Execute a branch instruction.
    ///
    /// @param bus the bus to read and write data from and to
    /// @param opcode the opcode of the operation to perform
    /// @return true if the instruction succeeds
    ///
    bool branch(MainBus &bus, NES_Byte opcode) {
        if ((opcode & BRANCH_INSTRUCTION_MASK) != BRANCH_INSTRUCTION_MASK_RESULT)
            return false;
        // a mask for checking the status bit of the opcode
        static constexpr NES_Byte STATUS_BIT_MASK = 0b00100000;
        // the number of bits to shift the opcode to the right to get flag type
        static constexpr auto FLAG_TYPE_SHIFTS = 6;
        // set branch to true if the given condition is met by the given flag
        switch (static_cast<BranchFlagType>(opcode >> FLAG_TYPE_SHIFTS)) {
        case BranchFlagType::Negative: {  // use XNOR to set
            if (!(static_cast<bool>(opcode & STATUS_BIT_MASK) ^ flags.bits.N))
                goto branch_to_newPC;
            break;
        }
        case BranchFlagType::Overflow: {  // use XNOR to set
            if (!(static_cast<bool>(opcode & STATUS_BIT_MASK) ^ flags.bits.V))
                goto branch_to_newPC;
            break;
        }
        case BranchFlagType::Carry: {  // use XNOR to set
            if (!(static_cast<bool>(opcode & STATUS_BIT_MASK) ^ flags.bits.C))
                goto branch_to_newPC;
            break;
        }
        case BranchFlagType::Zero: {  // use XNOR to set
            if (!(static_cast<bool>(opcode & STATUS_BIT_MASK) ^ flags.bits.Z))
                goto branch_to_newPC;
            break;
        }
        default: break;
        }
        ++register_PC;
        return true;
    branch_to_newPC:
        int8_t offset = bus.read(register_PC++);
        ++skip_cycles;
        auto newPC = static_cast<NES_Address>(register_PC + offset);
        set_page_crossed(register_PC, newPC, 2);
        register_PC = newPC;
        return true;
    }

    /// Execute a type 0 instruction.
    ///
    /// @param bus the bus to read and write data from and to
    /// @param opcode the opcode of the operation to perform
    /// @return true if the instruction succeeds
    ///
    bool type0(MainBus &bus, NES_Byte opcode);

    /// Execute a type 1 instruction.
    ///
    /// @param bus the bus to read and write data from and to
    /// @param opcode the opcode of the operation to perform
    /// @return true if the instruction succeeds
    ///
    bool type1(MainBus &bus, NES_Byte opcode);

    /// Execute a type 2 instruction.
    ///
    /// @param bus the bus to read and write data from and to
    /// @param opcode the opcode of the operation to perform
    /// @return true if the instruction succeeds
    ///
    bool type2(MainBus &bus, NES_Byte opcode);

    /// Reset the emulator using the given starting address.
    ///
    /// @param start_address the starting address for the program counter
    ///
    void reset(NES_Address start_address);

 public:
    /// The interrupt types available to this CPU
    enum InterruptType {
        IRQ_INTERRUPT,
        NMI_INTERRUPT,
        BRK_INTERRUPT,
    };

    /// Reset using the given main bus to lookup a starting address.
    ///
    /// @param bus the main bus of the NES emulator
    ///
    inline void reset(MainBus &bus) { reset(read_address(bus, RESET_VECTOR)); }

    /// Interrupt the CPU.
    ///
    /// @param bus the main bus of the machine
    /// @param type the type of interrupt to issue
    ///
    /// TODO: Assuming sequential execution, for asynchronously calling this
    ///       with Execute, further work needed
    ///
    void interrupt(MainBus &bus, InterruptType type);

    /// Perform a full CPU cycle using and storing data in the given bus.
    ///
    /// @param bus the bus to read and write data from / to
    ///
    void cycle(MainBus &bus, bool irq_pending = false);
    void request_nmi() { nmi_pending = true; }

    /// Skip DMA cycles.
    ///
    /// 513 = 256 read + 256 write + 1 dummy read
    /// &1 -> +1 if on odd cycle
    ///
    inline void skip_DMA_cycles() { skip_cycles += 513 + (cycles & 1); }
};

}  // namespace NES

#endif  // NES_CPU_HPP
