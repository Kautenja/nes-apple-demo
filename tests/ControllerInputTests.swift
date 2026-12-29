import CoreGraphics

@main
struct ControllerInputTests {
    static func main() {
        var input = ControllerInput()
        let a = Pad.a.rawValue
        let b = Pad.b.rawValue
        let right = Pad.right.rawValue
        let up = Pad.up.rawValue

        // Down and up both happened before a frame ran.
        input.press(a, down: true)
        input.press(a, down: false)
        precondition(input.sample() == a)
        precondition(input.sample() == 0)

        // A re-tap needs an intervening up frame to retrigger a game action.
        input.press(a, down: true)
        precondition(input.sample() == a)
        input.press(a, down: false)
        input.press(a, down: true)
        precondition(input.sample() == 0)
        precondition(input.sample() == a)

        input.press(a, down: true, keyboard: true)
        input.press(b | right, down: true)
        input.press(a, down: false, keyboard: true)
        precondition(input.sample() == a | b | right)
        input.press(a, down: false)
        precondition(input.sample() == b | right)
        input.press(b | right, down: false)
        input.press(a, down: true)
        input.press(a, down: false, cancelled: true)
        precondition(input.sample() == 0)

        // Sliding from right through a diagonal into up before the next step.
        input.press(right, down: true)
        input.press(up, down: true)
        input.press(right, down: false)
        precondition(input.sample() == up)
        input = ControllerInput()
        precondition(input.sample() == 0)

        for size in [CGFloat(132), CGFloat(174)] {
            let bounds = CGRect(x: 0, y: 0, width: size, height: size)
            func hit(_ x: CGFloat, _ y: CGFloat) -> UInt8 {
                TouchGroup.directions.buttons(at: CGPoint(x: x * size, y: y * size), in: bounds)
            }
            precondition(hit(0.5, 0.5) == 0)
            precondition(hit(0.85, 0.5) == right)
            precondition(hit(0.85, 0.15) == right | up)
            precondition(hit(0.5, 0.15) == up)
            precondition(hit(-0.5, 0.5) == 0)
        }
        print("Controller input checks passed")
    }
}
