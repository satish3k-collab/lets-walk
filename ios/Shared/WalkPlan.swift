import Foundation

enum Pace: String, Codable, Hashable, CaseIterable {
    case slow, fast

    var other: Pace { self == .slow ? .fast : .slow }
    var title: String { self == .slow ? "Slow" : "Fast" }
    var tip: String {
        self == .slow ? "Easy stroll. Let your breathing settle." : "Long steps, arms swinging. Short sentences only."
    }
}

/// The shape of a walk: ten 3 minute intervals that alternate pace.
enum WalkPlan {
    static let leg: Double = 180
    static let legs = 10
    static let rounds = legs / 2
    static let total = leg * Double(legs)
    static let weeklyGoal = 4

    static func legIndex(at elapsed: Double) -> Int { min(legs - 1, max(0, Int(elapsed / leg))) }
    static func pace(ofLeg index: Int, first: Pace) -> Pace { index % 2 == 0 ? first : first.other }
    static func round(ofLeg index: Int) -> Int { index / 2 + 1 }
    static func legRemaining(at elapsed: Double) -> Double { max(0, Double(legIndex(at: elapsed) + 1) * leg - elapsed) }

    /// 0 to 1: how much of one interval is done.
    static func fill(ofLeg index: Int, at elapsed: Double) -> Double { min(1, max(0, elapsed / leg - Double(index))) }

    static func clock(_ seconds: Double) -> String {
        let s = max(0, Int(seconds.rounded(.up)))
        return String(format: "%d:%02d", s / 60, s % 60)
    }
}

/// Wall-clock stopwatch. It never depends on audio or on the app being awake.
struct WalkClock {
    private(set) var base: Double = 0
    private(set) var since: Date?
    var speed: Double = 1

    var isRunning: Bool { since != nil }

    func elapsed(at now: Date) -> Double {
        guard let since else { return base }
        return base + max(0, now.timeIntervalSince(since)) * speed
    }
    mutating func reset(to seconds: Double) { base = seconds; since = nil }
    mutating func start(at now: Date) { if since == nil { since = now } }
    mutating func pause(at now: Date) { base = elapsed(at: now); since = nil }
}
