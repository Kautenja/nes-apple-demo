# C++ style guide

Keep the core independent of SwiftUI, Foundation and host timers. Use the
project's C++14 language level. Follow local naming in each subsystem,
including `MapperNROM` and `get_screen_buffer`. Avoid unrelated renames.

-   Use four spaces and opening braces on the declaration line. Put
    declarations in `include/` and definitions in matching `src/` paths.
    Include direct dependencies and preserve attribution.
-   Use fixed-width unsigned types for registers and bus data. Make
    truncation, wraparound and address mirroring explicit. Use sufficiently
    wide intermediates when computing offsets and checking bounds.
-   Document cycle counts, address ranges and side effects of reads and
    writes. Keep allocations, file access and logging out of hot loops.
-   Prefer value ownership or smart pointers for new owned objects.
    Document borrowed references and state that must survive reset,
    backup or restore.

When changing a mapper, check the first and last address of each affected
bank and the transition to the next bank. For timing changes, record the
initial state, cycle count and observable result.
