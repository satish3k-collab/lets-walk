import ActivityKit
import Foundation

struct WalkActivityAttributes: ActivityAttributes {
    struct ContentState: Codable, Hashable {
        var pace: Pace
        var round: Int
        var legStart: Date
        var legEnd: Date
        /// Seconds left in the interval while paused; nil while walking.
        var pausedRemaining: Double?
    }
}
