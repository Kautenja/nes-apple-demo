import CoreGraphics

enum Pad: UInt8 {
    case a = 1, b = 2, select = 4, start = 8, up = 16, down = 32, left = 64, right = 128
}

enum TouchGroup {
    case directions, actions, options

    func buttons(at point: CGPoint, in bounds: CGRect) -> UInt8 {
        guard bounds.insetBy(dx: -12, dy: -12).contains(point) else { return 0 }
        let x = point.x - bounds.midX
        let y = point.y - bounds.midY
        switch self {
        case .directions:
            guard max(abs(x), abs(y)) > bounds.width / 12 else { return 0 }
            var mask: UInt8 = 0
            if abs(x) > 0.5 * abs(y) { mask |= (x < 0 ? Pad.left : .right).rawValue }
            if abs(y) > 0.5 * abs(x) { mask |= (y < 0 ? Pad.up : .down).rawValue }
            return mask
        case .actions:
            return (x < 0 ? Pad.b : .a).rawValue
        case .options:
            return (x < 0 ? Pad.select : .start).rawValue
        }
    }
}

/// Keep quick taps until an emulated frame consumes them, even when audio
/// pacing skips a tick or requests two steps in the same tick.
struct ControllerInput {
    private(set) var keys: UInt8 = 0
    private var touches: UInt8 = 0
    private var pending: UInt8 = 0
    private var previous: UInt8 = 0
    private var released: UInt8 = 0

    var held: UInt8 { keys | touches }

    mutating func press(_ mask: UInt8, down: Bool, keyboard: Bool = false, cancelled: Bool = false) {
        let before = held
        if keyboard {
            keys = down ? keys | mask : keys & ~mask
        } else {
            touches = down ? touches | mask : touches & ~mask
        }
        let added = held & ~before
        let removed = before & ~held
        released |= removed
        if cancelled { pending &= ~removed }
        // A slide supersedes any direction left before the next sample.
        if held & 0xf0 != 0 { pending &= held | 0x0f }
        pending |= added
    }

    mutating func sample() -> UInt8 {
        // Expose a release between repeated taps for edge-triggered games.
        let gap = previous & released & pending
        previous = (held | pending) & ~gap
        pending = gap
        released = 0
        return previous
    }
}
