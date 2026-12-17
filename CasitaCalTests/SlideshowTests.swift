import CoreGraphics
import Testing
@testable import CasitaCal

struct SlideshowTests {
    let photos = ["a", "b", "c", "d"]

    @Test func swipeLeftIsNextAndRightIsPrevious() {
        #expect(SlideshowStep.swipe(CGSize(width: -120, height: 10)) == .next)
        #expect(SlideshowStep.swipe(CGSize(width: 120, height: -10)) == .previous)
    }

    @Test func shortOrUpAndDownDragsAreNotSwipes() {
        #expect(SlideshowStep.swipe(CGSize(width: -40, height: 0)) == nil)   // too short
        #expect(SlideshowStep.swipe(CGSize(width: 20, height: 200)) == nil)  // up or down
        #expect(SlideshowStep.swipe(CGSize(width: 100, height: 90)) == nil)  // diagonal
    }

    @Test func stepsWrapAtBothEnds() {
        #expect(SlideshowStep.leave(photos, at: 3, by: 1, dropping: false) == (photos, 0))
        #expect(SlideshowStep.leave(photos, at: 0, by: -1, dropping: false) == (photos, 3))
        #expect(SlideshowStep.leave(photos, at: 1, by: 1, dropping: false) == (photos, 2))
        #expect(SlideshowStep.leave(photos, at: 1, by: -1, dropping: false) == (photos, 0))
    }

    @Test func unfavoritedPhotoIsLeftOutWhenMovingOn() {
        // Leaving "b" (index 1) for the next photo lands on "c"; for the previous, on "a".
        let next = SlideshowStep.leave(photos, at: 1, by: 1, dropping: true)
        #expect(next.order == ["a", "c", "d"])
        #expect(next.order[next.index] == "c")
        let previous = SlideshowStep.leave(photos, at: 1, by: -1, dropping: true)
        #expect(previous.order[previous.index] == "a")
        // At the ends it still wraps.
        let last = SlideshowStep.leave(photos, at: 3, by: 1, dropping: true)
        #expect(last.order[last.index] == "a")
        let first = SlideshowStep.leave(photos, at: 0, by: -1, dropping: true)
        #expect(first.order[first.index] == "d")
    }

    @Test func droppingTheLastPhotoEmptiesTheOrder() {
        #expect(SlideshowStep.leave(["a"], at: 0, by: 1, dropping: true) == ([], 0))
    }

    @Test func onlyTheSlideshowHandlesItsOwnTouches() {
        #expect(!KioskController.windowTouchWakes(.slideshow))
        #expect(KioskController.windowTouchWakes(.sleep))
        #expect(KioskController.windowTouchWakes(.active))
    }
}
