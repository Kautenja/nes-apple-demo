# Objective-C++ style guide

Keep the Swift-facing interface in `emulator_wrapper.h` and C++ details
in `emulator_wrapper.mm`. The bridging header must remain importable by
Swift. Use four spaces and follow existing Objective-C selector spelling.

-   Give each native object one clear owner. Pair acquisition with cleanup
    on both normal teardown and initialization failure. Prefer RAII in C++.
-   Specify nullability, valid port indices, element types, lengths, stride
    and invalidation rules for pointer APIs. Distinguish bytes from pixels.
-   Translate native failures into errors Swift can handle. Keep C++
    exceptions inside the native implementation.
-   Review the imported Swift name and every caller when changing a
    selector. Check that the header, implementation and Swift code agree
    on signedness, mutability and lifetime.

For a new framebuffer accessor, document whether the next step overwrites
its contents and whether the caller may retain the pointer across a reset.
