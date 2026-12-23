import XCTest
@testable import LetsWalk

final class LetsWalkTests: XCTestCase {
    func testIntervalsAlternateFromEitherStart() {
        for first in Pace.allCases {
            for i in 0..<10 {
                XCTAssertEqual(WalkPlan.legIndex(at: Double(i) * 180), i)
                XCTAssertEqual(WalkPlan.legIndex(at: Double(i) * 180 + 179.9), i)
                XCTAssertEqual(WalkPlan.pace(ofLeg: i, first: first), i % 2 == 0 ? first : first.other)
                XCTAssertEqual(WalkPlan.round(ofLeg: i), i / 2 + 1)
            }
        }
        XCTAssertEqual(WalkPlan.legIndex(at: 1800), 9)
        XCTAssertEqual(WalkPlan.legRemaining(at: 200), 160)
        XCTAssertEqual(WalkPlan.fill(ofLeg: 1, at: 270), 0.5)
        XCTAssertEqual(WalkPlan.clock(179.2), "3:00")
        XCTAssertEqual(WalkPlan.clock(1800), "30:00")
        XCTAssertEqual(WalkPlan.clock(-4), "0:00")
    }

    func testClockPausesResumesAndSurvivesClockChanges() {
        var clock = WalkClock()
        let t = Date(timeIntervalSince1970: 1_000_000)
        clock.reset(to: 100)
        clock.start(at: t)
        XCTAssertEqual(clock.elapsed(at: t + 30), 130)
        clock.pause(at: t + 30)
        XCTAssertEqual(clock.elapsed(at: t + 999), 130)
        clock.start(at: t + 1000)
        XCTAssertEqual(clock.elapsed(at: t + 1010), 140)
        XCTAssertEqual(clock.elapsed(at: t - 5000), 130, "a clock set backwards must not rewind the walk")
    }

    func testWeekRunsMondayToSunday() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try XCTUnwrap(TimeZone(identifier: "Asia/Kolkata"))
        func date(_ d: Int, _ h: Int) -> Date { calendar.date(from: DateComponents(year: 2026, month: 12, day: d, hour: h, minute: 30))! }
        let records = [WalkRecord(at: date(20, 12), seconds: 1800, full: true), WalkRecord(at: date(21, 0), seconds: 1800, full: true),
                       WalkRecord(at: date(23, 9), seconds: 400, full: false), WalkRecord(at: date(27, 23), seconds: 1800, full: true)]
        let sunday = WeekSummary(records: records, now: date(27, 23), calendar: calendar)
        XCTAssertEqual(sunday.days, [.full, .none, .part, .none, .none, .none, .full])
        XCTAssertEqual(sunday.today, 6)
        XCTAssertEqual(sunday.fullDays, 2)
        let monday = WeekSummary(records: records, now: date(28, 0), calendar: calendar)
        XCTAssertEqual(monday.fullDays, 0)
        XCTAssertEqual(monday.today, 0)
    }

    func testUnfinishedWalkExpires() {
        let now = Date()
        XCTAssertTrue(SavedWalk(elapsed: 700, first: .fast, at: now - 7000).canResume(at: now))
        XCTAssertFalse(SavedWalk(elapsed: 700, first: .fast, at: now - 7300).canResume(at: now))
        XCTAssertFalse(SavedWalk(elapsed: 3, first: .fast, at: now).canResume(at: now))
    }

    func testStorageRoundTripAndDamage() throws {
        let defaults = try XCTUnwrap(UserDefaults(suiteName: "test-\(UUID())"))
        let storage = WalkStorage(defaults: defaults)
        XCTAssertNil(storage.firstPace)
        storage.firstPace = .fast
        storage.records = [WalkRecord(at: Date(timeIntervalSince1970: 5), seconds: 90, full: false)]
        storage.unfinished = SavedWalk(elapsed: 60, first: .slow, at: Date(timeIntervalSince1970: 9))
        XCTAssertEqual(storage.firstPace, .fast)
        XCTAssertEqual(storage.records.count, 1)
        XCTAssertEqual(storage.unfinished?.elapsed, 60)
        storage.unfinished = nil
        XCTAssertNil(storage.unfinished)
        defaults.set(Data([1, 2, 3]), forKey: "records")
        defaults.set("sideways", forKey: "firstPace")
        XCTAssertEqual(storage.records, [])
        XCTAssertNil(storage.firstPace)
    }

    func testCuesSitAtTheRightSeconds() {
        for first in Pace.allCases {
            let wav = CueSynth.roundWAV(first: first)
            XCTAssertEqual(wav.count, 44 + 360 * CueSynth.rate * 2)
            let pcm = [UInt8](wav.dropFirst(44))
            func loud(_ second: Double) -> Bool {
                let start = Int(second * Double(CueSynth.rate)) * 2
                return stride(from: start, to: start + 1600, by: 2).contains { abs(Int(Int16(bitPattern: UInt16(pcm[$0]) | UInt16(pcm[$0 + 1]) << 8))) > 1500 }
            }
            for s in [0.0, 177, 178, 179, 180, 357, 358, 359] { XCTAssertTrue(loud(s), "cue missing at \(s)") }
            for s in [5.0, 100, 176, 176.8, 178.5, 185, 270, 356.8] { XCTAssertFalse(loud(s), "unexpected sound at \(s)") }
        }
        XCTAssertNotEqual(CueSynth.samples(.slow), CueSynth.samples(.fast))
    }

    @MainActor
    func testPlayerFollowsTheWalk() async throws {
        let player = CuePlayer()
        player.start(first: .slow, elapsed: 400)
        try XCTSkipUnless(player.isPlaying, "no audio device on this machine")
        try await Task.sleep(for: .seconds(1.5))
        XCTAssertEqual(player.position, 41.5, accuracy: 1)
        player.follow(elapsed: 900)
        XCTAssertEqual(player.position, 180, accuracy: 0.5)
        player.stop()
        XCTAssertFalse(player.isPlaying)
    }
}
