import XCTest
@testable import WorkoutCore

/// 3.5: any weight step; the clock keeps going during a long time set.
final class Version35Tests: XCTestCase {
    func testAnyWeightStep() {
        XCTAssertEqual(GymLog.cleanStep(3), 3)
        XCTAssertEqual(GymLog.cleanStep(7), 7)
        XCTAssertEqual(GymLog.cleanStep(2.4), 2.5)
        XCTAssertEqual(GymLog.cleanStep(0), 0.5)
        XCTAssertEqual(GymLog.cleanStep(80), 50)
        XCTAssertEqual(Machine(name: "Press", step: 4).weightStep, 4)
    }

    func testClockKeepsGoingDuringARide() {
        let start = Date(timeIntervalSince1970: 1_800_000_000)
        let now = start.addingTimeInterval(30 * 60)
        let idle = GymVisit.active(start: start, sets: [], now: now)
        XCTAssertEqual(idle.seconds, 20 * 60)
        XCTAssertTrue(idle.paused)
        let riding = GymVisit.active(start: start, sets: [], now: now, running: 55 * 60)
        XCTAssertEqual(riding.seconds, 30 * 60)
        XCTAssertFalse(riding.paused)
    }
}
