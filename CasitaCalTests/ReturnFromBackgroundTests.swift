import SwiftUI
import Testing
@testable import CasitaCal

struct ReturnFromBackgroundTests {
    /// Whether each step along `phases` counted as a return.
    private func returns(_ phases: [ScenePhase]) -> [Bool] {
        var r = ReturnFromBackground()
        return zip(phases, phases.dropFirst()).map { r.changed(from: $0, to: $1) }
    }

    @Test func comingBackCountsOnce() {
        #expect(returns([.active, .inactive, .background, .inactive, .active, .inactive, .active])
                == [false, false, false, true, false, false])
    }

    @Test func brieflyInactiveIsNotAReturn() {
        #expect(returns([.active, .inactive, .active]) == [false, false])
    }

    /// iCloud can start the app in the background, so the first change seen is leaving it.
    @Test func firstOpenAfterABackgroundLaunchCounts() {
        #expect(returns([.background, .inactive, .active]) == [false, true])
    }
}
