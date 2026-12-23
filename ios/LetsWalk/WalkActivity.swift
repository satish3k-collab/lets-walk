import ActivityKit
import Foundation
import os

/// The countdown on the lock screen and in the Dynamic Island.
@MainActor
final class WalkActivity {
    private var activity: Activity<WalkActivityAttributes>?
    private var queue: Task<Void, Never>?
    private let log = Logger(subsystem: "LetsWalk", category: "activity")

    func show(_ state: WalkActivityAttributes.ContentState) {
        let content = ActivityContent(state: state, staleDate: state.pausedRemaining == nil ? state.legEnd.addingTimeInterval(5) : nil)
        // The system can end it by itself, so start a fresh one when that happens.
        if let state = activity?.activityState, state == .ended || state == .dismissed { activity = nil }
        if let activity {
            enqueue { await activity.update(content) }
        } else if ActivityAuthorizationInfo().areActivitiesEnabled {
            do {
                activity = try Activity.request(attributes: WalkActivityAttributes(), content: content)
                log.notice("activity started")
            } catch {
                log.error("activity refused: \(error.localizedDescription, privacy: .public)")
            }
        } else {
            log.notice("activities are switched off")
        }
    }

    /// Also clears any left behind if the app was closed mid-walk.
    func endAll() {
        activity = nil
        let leftovers = Activity<WalkActivityAttributes>.activities   // listed now, so a walk started next is not ended too
        enqueue {
            for old in leftovers { await old.end(nil, dismissalPolicy: .immediate) }
        }
    }

    private func enqueue(_ work: @escaping @Sendable () async -> Void) {
        let previous = queue
        queue = Task { await previous?.value; await work() }
    }
}
