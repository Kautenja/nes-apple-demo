# nes-apple-demo agent instructions

Read the [README](README.md), [contributor guide](CONTRIBUTING.md) and
[architecture overview](docs/architecture.md) before changing behavior.
Use the guides for the files you touch.

-   [Swift](docs/style-guides/swift.md) covers SwiftUI, input and frame ownership.
-   [Objective-C++](docs/style-guides/objective-cpp.md) covers the bridge.
-   [C++](docs/style-guides/cpp.md) covers the emulator core.
-   [Markdown](docs/style-guides/markdown.md) covers documentation.

## Working in this checkout

-   Check the current branch, staged diff and working tree. Preserve unrelated
    changes and keep project migrations separate from feature work.
-   Keep this public repository free of personal paths, signing identities,
    private keys, new game dumps and save data. Preserve attribution and
    keep the cartridge license with the bundled demos.
-   Keep the shared Xcode project under version control. Review target
    membership, signing settings and resource changes in project diffs.
-   Trace bridge changes from the Swift caller through the wrapper to C++.
    Check buffer ownership, thread access and invalidation at each step.
-   Verify mapper claims against the local factory. Upstream nes-py may
    have changed since this core was imported.

## Verification

Run the [repository checks](CONTRIBUTING.md#repository-checks). For runtime
changes, exercise the affected path when possible. Report the target,
environment, observations and any skipped checks. Keep build and device
claims limited to results you actually observed.
