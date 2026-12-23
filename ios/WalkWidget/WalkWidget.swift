import ActivityKit
import SwiftUI
import WidgetKit

@main
struct WalkWidgets: WidgetBundle {
    var body: some Widget { WalkLiveActivity() }
}

struct WalkLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: WalkActivityAttributes.self) { context in
            HStack(spacing: 14) {
                Badge(size: 54)
                VStack(alignment: .leading, spacing: 2) {
                    Text(context.state.pace.title).font(.title2.bold())
                    Text(subtitle(context.state)).font(.subheadline).foregroundStyle(.secondary)
                }
                Spacer(minLength: 8)
                Countdown(state: context.state).font(.system(size: 40, weight: .semibold)).frame(width: 110)
            }
            .padding(16)
            .foregroundStyle(.white)
            .activityBackgroundTint(.black)
            .activitySystemActionForegroundColor(.white)
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) { Badge(size: 44) }
                DynamicIslandExpandedRegion(.center) {
                    VStack {
                        Text(context.state.pace.title).font(.title3.bold())
                        Text(subtitle(context.state)).font(.footnote).foregroundStyle(.secondary)
                    }
                }
                DynamicIslandExpandedRegion(.trailing) {
                    Countdown(state: context.state).font(.title2.weight(.semibold)).frame(width: 70)
                }
            } compactLeading: {
                Text(context.state.pace.title).font(.caption.bold())
            } compactTrailing: {
                Countdown(state: context.state).font(.caption.bold()).frame(width: 40)
            } minimal: {
                Image(systemName: context.state.pace == .fast ? "hare.fill" : "tortoise.fill")
            }
        }
    }

    private func subtitle(_ state: WalkActivityAttributes.ContentState) -> String {
        state.pausedRemaining == nil ? "Round \(state.round) of \(WalkPlan.rounds)" : "Paused"
    }
}

private struct Badge: View {
    let size: Double
    var body: some View {
        Image("Shoe").resizable().scaledToFit().background(.white).clipShape(Circle()).frame(width: size, height: size)
            .accessibilityHidden(true)
    }
}

private struct Countdown: View {
    let state: WalkActivityAttributes.ContentState
    var body: some View {
        Group {
            if let left = state.pausedRemaining {
                Text(WalkPlan.clock(left))
            } else {
                Text(timerInterval: state.legStart...state.legEnd, countsDown: true)
            }
        }
        .monospacedDigit()
        .multilineTextAlignment(.trailing)
    }
}
