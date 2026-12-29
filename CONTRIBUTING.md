# Contributing to nes-apple-demo

Base new work on `main`. Keep a pull request focused on one behavior or
maintenance task. Explain the reason for the change and what you checked.

## Where to work

Read the [architecture overview](docs/architecture.md) and the relevant
style guide before editing.

| Area                     | Guide                                               |
| ------------------------ | --------------------------------------------------- |
| iOS app and controls     | [Swift](docs/style-guides/swift.md)                 |
| Native interface         | [Objective-C++](docs/style-guides/objective-cpp.md) |
| CPU, PPU and cartridges  | [C++](docs/style-guides/cpp.md)                     |
| README and documentation | [Markdown](docs/style-guides/markdown.md)           |

Keep shared schemes and target settings reviewable. Avoid unrelated Xcode
upgrades, signing changes and reformatting. Check `git status --short` for
unexpected files. Ignore rules do not protect already tracked resources.

## Repository checks

From the repository root, run these checks with Git and Python 3.9 or newer.
No Xcode installation or Python packages are needed.

```sh
./main.sh check
```

The command checks Bash syntax, staged and unstaged Git whitespace,
local Markdown links, documentation whitespace, asset catalog JSON and
property lists. The manual **Repository checks**
workflow runs the same script on GitHub. These checks do not compile or
launch the app.

## Runtime changes

-   For input, hold on-screen A and press O. Release O and verify that A
    stays active until the touch ends. Check the [keyboard map](ROMs/README.md).
-   For lifecycle changes, pause and background the app. Verify that it
    remains paused on return. Resume, change demos and check for stuck
    buttons or a second timer.
-   For rendering, compare frame dimensions, color and orientation. Record
    the device or simulator, OS and Xcode version.
-   For core changes, use a small reproducible case. Include the mapper ID,
    initial state, input sequence and expected result where relevant.

For bug reports, include reproduction steps, expected and observed behavior
and the revision tested. Remove private paths and identifiers from logs.
Use a redistributable test case or describe the input without sharing a ROM.
