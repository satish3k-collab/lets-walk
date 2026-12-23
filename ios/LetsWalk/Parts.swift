import SwiftUI

/// The logo on the first screen, and the timer everywhere else. White means fast, dark means slow.
struct Disc: View {
    let model: WalkModel
    let size: Double
    let progress: Double

    private var isDark: Bool { model.isWalking && model.pace == .slow }

    private var big: String {
        switch model.screen {
        case .walk: WalkPlan.clock(WalkPlan.legRemaining(at: model.elapsed))
        case .done: WalkPlan.clock((model.result?.seconds ?? 0).rounded(.down))
        default: WalkPlan.clock(WalkPlan.total - (model.resumeAt ?? 0))
        }
    }
    private var small: String {
        switch model.screen {
        case .walk: "Round \(WalkPlan.round(ofLeg: model.leg)) of \(WalkPlan.rounds)"
        case .done: "walked"
        default: model.resumeAt == nil ? "\(WalkPlan.rounds) rounds, \(model.first.rawValue) first" : "left in your walk"
        }
    }

    var body: some View {
        ZStack {
            if model.isWalking {
                Circle().stroke(Color(white: 0.18), lineWidth: size * 0.02)
                Circle().trim(from: 0, to: WalkPlan.fill(ofLeg: model.leg, at: model.elapsed))
                    .stroke(.white, style: StrokeStyle(lineWidth: size * 0.02, lineCap: .butt))
                    .rotationEffect(.degrees(-90))
            }
            ZStack {
                Circle().fill(isDark ? Color(white: 0.09) : Color.white)
                Image("Shoe").resizable().scaledToFit().opacity(1 - min(1, progress * 1.7))
                VStack(spacing: size * 0.02) {
                    Text(big).font(.system(size: size * 0.25, weight: .semibold)).monospacedDigit().tracking(-size * 0.01)
                        .accessibilityIdentifier("timer")
                    Text(small).font(.system(size: max(14, size * 0.05), weight: .semibold))
                }
                .foregroundStyle(isDark ? Color.white : Color.black)
                .opacity(progress)
            }
            .padding(size * 0.06)
            .opacity(model.isWalking && !model.isRunning ? 0.55 : 1)
            .animation(.easeInOut(duration: 0.5), value: isDark)
        }
        .frame(width: size, height: size)
        .accessibilityElement(children: progress == 1 ? .contain : .ignore)
    }
}

/// Ten bars: short for slow, tall for fast. Pass nil to show the plan rather than progress.
struct IntervalStrip: View {
    let first: Pace
    let elapsed: Double?

    var body: some View {
        HStack(alignment: .bottom, spacing: 5) {
            ForEach(0..<WalkPlan.legs, id: \.self) { i in
                let fill = elapsed.map { WalkPlan.fill(ofLeg: i, at: $0) } ?? 1
                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        Color(white: 0.23)
                        Color.white.frame(width: geo.size.width * fill)
                    }
                }
                .clipShape(RoundedRectangle(cornerRadius: 4))
                .frame(height: WalkPlan.pace(ofLeg: i, first: first) == .fast ? 36 : 14)
            }
        }
        .frame(height: 36, alignment: .bottom)
        .accessibilityHidden(true)
    }
}

struct WeekRow: View {
    let week: WeekSummary
    private let names = ["Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"]

    private var title: String {
        let goal = WalkPlan.weeklyGoal
        if week.fullDays >= goal { return "\(week.fullDays) days walked this week" }
        return week.fullDays == 0 ? "Aim for \(goal) days this week" : "\(week.fullDays) of \(goal) days this week"
    }

    var body: some View {
        VStack(spacing: 12) {
            Text(title).font(.system(size: 20, weight: .bold)).accessibilityIdentifier("week")
            HStack(spacing: 0) {
                ForEach(0..<7, id: \.self) { i in
                    VStack(spacing: 5) {
                        Circle()
                            .fill(week.days[i] == .full ? Color.white : Color.clear)
                            .strokeBorder(week.days[i] == .none ? Color(white: 0.24) : Color.white, lineWidth: 2)
                            .frame(width: 30, height: 30)
                        Text(names[i]).font(.system(size: 14, weight: i == week.today ? .bold : .regular))
                            .foregroundStyle(i == week.today ? Color.white : Color.secondary)
                    }
                    .frame(maxWidth: .infinity)
                    .accessibilityElement()
                    .accessibilityLabel(names[i])
                    .accessibilityValue(week.days[i] == .full ? "Full walk" : week.days[i] == .part ? "Part walk" : "No walk")
                }
            }
        }
    }
}

struct MainButton: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 19, weight: .bold))
            .frame(maxWidth: .infinity, minHeight: 58)
            .foregroundStyle(.black)
            .background(.white, in: Capsule())
            .contentShape(Capsule())
            .opacity(configuration.isPressed ? 0.7 : 1)
    }
}

struct QuietButton: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 17, weight: .semibold))
            .frame(maxWidth: .infinity, minHeight: 46)
            .foregroundStyle(.white)
            .contentShape(Rectangle())
            .opacity(configuration.isPressed ? 0.6 : 1)
    }
}
