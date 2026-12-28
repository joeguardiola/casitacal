import Foundation
import Testing
@testable import CasitaCal

struct SyncActivityTests {
    let start = Date(timeIntervalSinceReferenceDate: 0)
    let quiet = SyncActivity.quietTime

    @Test func waitsForAQuietMomentAfterLeavingTheScreen() {
        let a = SyncActivity(now: start)
        #expect(!a.isSettled(now: start))
        #expect(a.isSettled(now: start + quiet))
    }

    @Test func aRunningSyncIsNeverSettled() {
        var a = SyncActivity(now: start)
        a.sync(UUID(), ended: false, now: start)
        #expect(!a.isSettled(now: start + 20))
    }

    @Test func settlesOnlyAfterEverySyncEndsAndGoesQuiet() {
        var a = SyncActivity(now: start)
        let upload = UUID(), download = UUID()
        a.sync(upload, ended: false, now: start)
        a.sync(download, ended: false, now: start + 1)
        a.sync(upload, ended: true, now: start + 5)
        #expect(!a.isSettled(now: start + 15))
        a.sync(download, ended: true, now: start + 16)
        #expect(!a.isSettled(now: start + 16 + quiet - 0.1))
        #expect(a.isSettled(now: start + 16 + quiet))
    }

    @Test func aLateWriteRestartsTheQuietTime() {
        var a = SyncActivity(now: start)
        a.touched(now: start + 2)
        #expect(!a.isSettled(now: start + quiet))
        #expect(a.isSettled(now: start + 2 + quiet))
    }
}
