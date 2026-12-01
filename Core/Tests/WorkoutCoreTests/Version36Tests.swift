import XCTest
@testable import WorkoutCore

/// 3.6: pause music in rests (on), double nod (off); the nod detector.
final class Version36Tests: XCTestCase {
    func testNewSoundSettingsAndOldFiles() throws {
        let fresh = SoundChoice()
        XCTAssertTrue(fresh.pauseMusicInRest)
        XCTAssertFalse(fresh.nodSetDone)
        let old = try JSONDecoder().decode(SoundChoice.self, from: Data(#"{"restSound":"soft","buzz":"strong","spokenCountdown":true}"#.utf8))
        XCTAssertTrue(old.pauseMusicInRest)
        XCTAssertFalse(old.nodSetDone)
    }

    private func nod(_ d: inout NodDetector, at t: TimeInterval) -> Bool {
        _ = d.feed(time: t, pitchRate: -2.5)
        _ = d.feed(time: t + 0.1, pitchRate: 0)
        return d.feed(time: t + 0.2, pitchRate: 2.5)
    }

    func testTwoQuickNodsFireOnce() {
        var d = NodDetector()
        XCTAssertFalse(nod(&d, at: 0))
        XCTAssertTrue(nod(&d, at: 0.6))
        XCTAssertFalse(nod(&d, at: 1.2))   // still in the pause after firing
    }

    func testSlowNodsAndSmallMovesDoNotFire() {
        var d = NodDetector()
        XCTAssertFalse(nod(&d, at: 0))
        XCTAssertFalse(nod(&d, at: 3))     // too far apart
        var e = NodDetector()
        for i in 0..<40 { XCTAssertFalse(e.feed(time: Double(i) * 0.05, pitchRate: i % 2 == 0 ? -1 : 1)) }
    }
}
