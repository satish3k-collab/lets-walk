import SwiftUI

struct RootView: View {
    @Bindable var model: WalkModel
    @State private var drag: Double = 0
    @State private var sheet: Sheet?

    enum Sheet: String, Identifiable { case guide, settings; var id: String { rawValue } }

    /// 0 on the first screen, 1 once the logo has become the timer.
    private var progress: Double { model.screen == .welcome ? drag : 1 }

    var body: some View {
        GeometryReader { geo in
            let size = min(geo.size.width * 0.74, geo.size.height * 0.4, 430)
            let top = 14 + size / 2
            ZStack(alignment: .top) {
                Color.black.ignoresSafeArea()
                if model.screen == .welcome { welcome(geo.size, disc: size).transition(.opacity) }
                Disc(model: model, size: size, progress: progress)
                    .scaleEffect(0.62 + 0.38 * progress)
                    .position(x: geo.size.width / 2, y: geo.size.height * 0.32 * (1 - progress) + top * progress)
                    .allowsHitTesting(false)
                panel
                    .padding(.top, top + size / 2 + 22)
                    .padding(.horizontal, 22)
                    .padding(.bottom, 10)
                    .frame(maxWidth: 480)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            .contentShape(Rectangle())
            .gesture(swipe(height: geo.size.height), including: model.screen == .welcome ? .all : .subviews)
        }
        .sheet(isPresented: $model.askingFirstPace) { FirstPaceSheet(model: model) }
        .sheet(item: $sheet) { which in
            switch which {
            case .guide: GuideSheet()
            case .settings: SettingsSheet(model: model)
            }
        }
        .alert("End this walk?", isPresented: $model.confirmingEnd) {
            Button("Keep walking", role: .cancel) {}
            Button("End walk", role: .destructive) { model.endWalk() }
        } message: {
            Text("Your minutes are saved, but only a full 30 counts toward your weekly 4.")
        }
    }

    // MARK: First screen

    private func swipe(height: Double) -> some Gesture {
        DragGesture(minimumDistance: 8)
            .onChanged { drag = min(1, max(0, -$0.translation.height / (height * 0.45))) }
            .onEnded { value in
                let flick = -value.predictedEndTranslation.height > height * 0.35 && drag > 0.04
                if drag > 0.28 || flick { model.enterHome() } else { withAnimation(.spring(duration: 0.4)) { drag = 0 } }
            }
    }

    private func welcome(_ area: CGSize, disc: Double) -> some View {
        ZStack(alignment: .top) {
            ForEach(Array([0.68, 0.88, 1.12, 1.42].enumerated()), id: \.offset) { i, scale in
                Circle()
                    .stroke(.white.opacity([0.34, 0.22, 0.14, 0.08][i]), lineWidth: 1)
                    .frame(width: disc * scale, height: disc * scale)
                    .scaleEffect(1 + drag * 0.7)
                    .position(x: area.width / 2, y: area.height * 0.32)
            }
            VStack(spacing: 6) {
                Text("歩こう").font(.system(size: 18, weight: .medium)).tracking(6).foregroundStyle(.secondary)
                    .accessibilityHidden(true)
                Text("Let’s walk").font(.system(size: 58, weight: .bold)).tracking(-2.5)
                    .minimumScaleFactor(0.6).lineLimit(1)
                    .accessibilityAddTraits(.isHeader)
                Text("30 minutes. Three slow, three fast.").foregroundStyle(.secondary)
            }
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity)
            .padding(.top, area.height * 0.6)
            .offset(y: -drag * area.height * 0.12)
            VStack {
                Spacer()
                Button { model.enterHome() } label: {
                    VStack(spacing: 8) {
                        Image(systemName: "chevron.up").font(.system(size: 20, weight: .bold))
                        Text("Swipe up to start").fontWeight(.semibold)
                    }
                    .padding(12)
                }
                .accessibilityIdentifier("begin")
            }
            .frame(maxWidth: .infinity)
            .padding(.bottom, 10)
        }
        .foregroundStyle(.white)
        .opacity(1 - min(1, drag * 2))
    }

    // MARK: Panels

    @ViewBuilder private var panel: some View {
        switch model.screen {
        case .welcome: EmptyView()
        case .home: home.transition(.opacity)
        case .walk: walk.transition(.opacity)
        case .done: done.transition(.opacity)
        }
    }

    private var home: some View {
        VStack(spacing: 4) {
            IntervalStrip(first: model.first, elapsed: nil)
            Spacer(minLength: 8)
            WeekRow(week: model.week)
            Spacer(minLength: 8)
            Button(model.resumeAt == nil ? "Start walk" : "Resume walk") { model.startWalk(resuming: true) }
                .buttonStyle(MainButton())
                .accessibilityIdentifier("start")
            if model.resumeAt != nil {
                Button("Start over from 30:00") { model.startWalk(resuming: false) }.buttonStyle(QuietButton())
            }
            HStack {
                Button("How to pace it") { sheet = .guide }.buttonStyle(QuietButton())
                Button("Settings") { sheet = .settings }.buttonStyle(QuietButton())
            }
        }
    }

    private var walk: some View {
        VStack(spacing: 4) {
            Text(model.pace.title).font(.system(size: 44, weight: .bold)).tracking(-1.2)
                .accessibilityIdentifier("pace")
            Text(model.pace.tip).font(.system(size: 18)).multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 8)
            IntervalStrip(first: model.first, elapsed: model.elapsed)
            Spacer(minLength: 8)
            Text("\(WalkPlan.clock(WalkPlan.total - model.elapsed)) left in your walk")
                .monospacedDigit().foregroundStyle(.secondary)
                .accessibilityIdentifier("left")
            Spacer(minLength: 8)
            Button(model.isRunning ? "Pause" : "Resume") { model.togglePause() }
                .buttonStyle(MainButton())
                .accessibilityIdentifier("pause")
            Button("End walk") { model.askToEnd() }.buttonStyle(QuietButton())
                .accessibilityIdentifier("end")
        }
    }

    private var done: some View {
        VStack(spacing: 10) {
            Spacer()
            Text(model.result?.full == true ? "Walk complete" : "Walk ended")
                .font(.system(size: 40, weight: .bold)).tracking(-1.2)
                .minimumScaleFactor(0.7).lineLimit(1)
                .accessibilityIdentifier("doneTitle")
            Text(doneText).font(.system(size: 18)).multilineTextAlignment(.center)
            Spacer()
            Button("Done") { model.backHome() }.buttonStyle(MainButton()).accessibilityIdentifier("done")
        }
    }

    private var doneText: String {
        guard let result = model.result else { return "" }
        if result.full {
            return result.fullDays >= WalkPlan.weeklyGoal
                ? "That is \(result.fullDays) days this week. Goal reached."
                : "That is \(result.fullDays) of \(WalkPlan.weeklyGoal) days this week."
        }
        return result.seconds >= 60 ? "Your minutes are saved. Go for the full 30 next time." : "Under a minute, so nothing was saved."
    }
}
