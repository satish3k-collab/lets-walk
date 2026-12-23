import ActivityKit
import Foundation

/// The countdown on the lock screen and in the Dynamic Island.
@MainActor
final class WalkActivity {
    private var activity: Activity<WalkActivityAttributes>?
    private var queue: Task<Void, Never>?

    func show(_ state: WalkActivityAttributes.ContentState) {
        let content = ActivityContent(state: state, staleDate: state.pausedRemaining == nil ? state.legEnd.addingTimeInterval(5) : nil)
        if let activity {
            enqueue { await activity.update(content) }
        } else if ActivityAuthorizationInfo().areActivitiesEnabled {
            activity = try? Activity.request(attributes: WalkActivityAttributes(), content: content)
        }
    }

    /// Also clears any left behind if the app was closed mid-walk.
    func endAll() {
        activity = nil
        enqueue {
            for old in Activity<WalkActivityAttributes>.activities { await old.end(nil, dismissalPolicy: .immediate) }
        }
    }

    private func enqueue(_ work: @escaping @Sendable () async -> Void) {
        let previous = queue
        queue = Task { await previous?.value; await work() }
    }
}
