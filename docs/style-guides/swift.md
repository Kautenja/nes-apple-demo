# Swift style guide

Use four spaces, opening braces on the declaration line, `UpperCamelCase`
types and `lowerCamelCase` members. Prefer immutable values and narrow
access. Use DocC comments for contracts that callers cannot infer from types.

## SwiftUI and input

-   Keep layout, focus and gestures in `ConsoleView`. Keep the observable
    `Console` in view state so each window owns its own session.
-   Keep timer and emulator access on the main actor. Check pause, scene
    deactivation and view disappearance when changing the frame loop.
-   Route button changes through `Console.press`. Update the keyboard and
    touch masks independently. Releasing O while holding the
    on-screen A button must leave A pressed.
-   Surface load and display errors in the view. Allow the user to restart
    or select another demo without relaunching the app.

## Native storage

Treat bridge pointers as borrowed. Keep them inside the owning session
and copy pixels before publishing a frame. Use the native width, height
and row stride when constructing a `CGImage`. Review the
[bridge guide](objective-cpp.md) for interface changes.
