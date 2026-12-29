# Swift style guide

Use four spaces, opening braces on the declaration line, `UpperCamelCase`
types and `lowerCamelCase` members. Prefer immutable values and narrow
access. Use DocC comments for contracts that callers cannot infer from types.

## UIKit and input

-   Keep view updates on the main thread. Make timer ownership and shutdown
    explicit, including what happens when a view disappears.
-   Check storyboard connections when renaming an outlet or action.
-   Keep controller masks unsigned and byte-sized. For example, release A
    with `controller[0] &= ~mask` so holding B still works.
-   Handle missing resources and initialization failures before scheduling
    frame updates. Avoid new force unwraps for fallible operations.

## Native storage

Keep the emulator alive while using borrowed pointers. Use the bridge's
width, height and bytes per row when constructing a context. Explain which
queue may access each buffer and how readers and writers coordinate.
Review the [bridge guide](objective-cpp.md) for interface changes.
