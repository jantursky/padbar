import Testing

@testable import PadbarKit

@Suite struct SwipeStepsTests {
    @Test func pressesOncePerStepAndKeepsTheRest() {
        var swipe = SwipeSteps(step: 10)
        #expect(swipe.move(dx: 6, dy: 0).isEmpty)
        #expect(swipe.move(dx: 6, dy: 0) == [.right])
        #expect(swipe.move(dx: 18, dy: 0) == [.right, .right])
    }

    @Test func followsTheLongerAxisAndDropsDrift() {
        var swipe = SwipeSteps(step: 10)
        #expect(swipe.move(dx: -12, dy: 9) == [.left])
        #expect(swipe.move(dx: 0, dy: 9).isEmpty)
        #expect(swipe.move(dx: 0, dy: 1) == [.down])
        #expect(swipe.move(dx: 0, dy: -10) == [.up])
    }

    @Test func resetForgetsUnfinishedTravel() {
        var swipe = SwipeSteps(step: 10)
        _ = swipe.move(dx: 9, dy: 0)
        swipe.reset()
        #expect(swipe.move(dx: 9, dy: 0).isEmpty)
    }
}
