import AudioToolbox
import Observation
import SwiftUI

@MainActor
@Observable
final class WalkModel {
    enum Screen { case welcome, home, walk, done }
    struct Result { var seconds: Double; var full: Bool; var fullDays: Int }

    private(set) var screen: Screen = .welcome
    private(set) var elapsed: Double = 0
    private(set) var isRunning = false
    private(set) var first: Pace = .slow          // pace of the first 3 minutes of the current walk
    private(set) var week: WeekSummary
    private(set) var resumeAt: Double?
    private(set) var result: Result?
    var askingFirstPace = false
    var confirmingEnd = false

    @ObservationIgnored private let storage: WalkStorage
    @ObservationIgnored private let cues = CuePlayer()
    @ObservationIgnored private let activity = WalkActivity()
    @ObservationIgnored private var clock = WalkClock()
    @ObservationIgnored private var timer: Timer?
    @ObservationIgnored private var shownLeg = -1
    @ObservationIgnored private var savedAt: Double = 0
    @ObservationIgnored private var changedAt = Date.distantPast
    @ObservationIgnored private var silent = false

    var leg: Int { WalkPlan.legIndex(at: elapsed) }
    var pace: Pace { WalkPlan.pace(ofLeg: leg, first: first) }
    var isWalking: Bool { screen == .walk }
    var firstPaceSetting: Pace { storage.firstPace ?? .slow }

    init(defaults: UserDefaults = .standard) {
        storage = WalkStorage(defaults: defaults)
        #if DEBUG
        let arguments = ProcessInfo.processInfo.arguments
        if arguments.contains("-uiReset") { storage.clear() }
        if let i = arguments.firstIndex(of: "-walkSpeed"), i + 1 < arguments.count, let speed = Double(arguments[i + 1]) {
            clock.speed = speed
            silent = speed != 1
        }
        #endif
        week = WeekSummary(records: storage.records, now: Date())
        activity.endAll()
        refreshHome()
    }

    // MARK: Home

    func enterHome() {
        change(to: .home)
        refreshHome()
        askingFirstPace = storage.firstPace == nil
    }

    func chooseFirstPace(_ pace: Pace) {
        storage.firstPace = pace
        askingFirstPace = false
        changedAt = Date()
        refreshHome()
    }

    private func refreshHome() {
        week = WeekSummary(records: storage.records, now: Date())
        let unfinished = storage.unfinished.flatMap { $0.canResume(at: Date()) ? $0 : nil }
        resumeAt = unfinished?.elapsed
        first = unfinished?.first ?? firstPaceSetting
    }

    func preview(_ pace: Pace) {
        cues.play(pace == .slow ? .slow : .fast)
        releaseAudioSoon()
    }

    // MARK: Walking

    func startWalk(resuming: Bool) {
        guard !tooSoon, screen == .home else { return }
        refreshHome()
        let from = resuming ? (resumeAt ?? 0) : 0
        if from == 0 {
            first = firstPaceSetting
            if let left = storage.unfinished, left.elapsed >= 60 {   // starting over keeps the minutes already walked
                storage.records.append(WalkRecord(at: left.at, seconds: left.elapsed, full: false))
            }
        }
        shownLeg = -1
        result = nil
        clock.reset(to: from)
        elapsed = from
        change(to: .walk)
        run()
    }

    func togglePause() {
        guard !tooSoon, screen == .walk else { return }
        isRunning ? pause() : run()
    }

    func askToEnd() {
        guard !tooSoon, screen == .walk else { return }
        confirmingEnd = true
    }

    func endWalk() { tick(); finish(full: false) }

    func backHome() {
        guard !tooSoon else { return }
        enterHome()
    }

    private func run() {
        clock.start(at: Date())
        isRunning = true
        if !silent { cues.start(first: first, elapsed: elapsed) }
        timer?.invalidate()
        let timer = Timer(timeInterval: 0.2, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.tick() }
        }
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
        save()
        tick()
        showActivity()
    }

    private func pause() {
        clock.pause(at: Date())
        elapsed = clock.elapsed(at: Date())
        isRunning = false
        timer?.invalidate()
        cues.stop()
        cues.releaseSession()
        save()
        showActivity()
    }

    private func tick() {
        guard screen == .walk, isRunning else { return }
        elapsed = min(WalkPlan.total, clock.elapsed(at: Date()))
        if elapsed >= WalkPlan.total { return finish(full: true) }
        if !silent { cues.follow(elapsed: elapsed) }
        if leg != shownLeg {
            if shownLeg >= 0 {
                AudioServicesPlaySystemSound(kSystemSoundID_Vibrate)
                showActivity()
            }
            shownLeg = leg
        }
        if abs(elapsed - savedAt) >= 5 { save() }
    }

    private func finish(full: Bool) {
        guard screen == .walk else { return }
        let seconds = full ? WalkPlan.total : elapsed
        clock.reset(to: 0)
        isRunning = false
        timer?.invalidate()
        confirmingEnd = false
        storage.unfinished = nil
        if seconds >= 60 { storage.records.append(WalkRecord(at: Date(), seconds: seconds, full: full)) }
        week = WeekSummary(records: storage.records, now: Date())
        result = Result(seconds: seconds, full: full, fullDays: week.fullDays)
        cues.stop()
        if full && !silent { cues.play(.done) }
        releaseAudioSoon()
        activity.endAll()
        change(to: .done)
    }

    func returnedToForeground() {
        cues.returnedToForeground()
        tick()
        if screen == .walk { showActivity() }
        if screen == .home { refreshHome() }
    }

    // MARK: Helpers

    /// A quick second tap must not hit the button that just appeared under the finger.
    private var tooSoon: Bool { Date().timeIntervalSince(changedAt) < 0.4 }

    private func change(to next: Screen) {
        changedAt = Date()
        withAnimation(.spring(duration: 0.55, bounce: 0.12)) { screen = next }
    }

    private func save() {
        savedAt = elapsed
        storage.unfinished = SavedWalk(elapsed: elapsed, first: first, at: Date())
    }

    private func showActivity() {
        let left = WalkPlan.legRemaining(at: elapsed) / clock.speed
        let end = Date().addingTimeInterval(left)
        activity.show(.init(pace: pace, round: WalkPlan.round(ofLeg: leg),
                            legStart: end.addingTimeInterval(-WalkPlan.leg / clock.speed), legEnd: end,
                            pausedRemaining: isRunning ? nil : WalkPlan.legRemaining(at: elapsed)))
    }

    private func releaseAudioSoon() {
        Task { try? await Task.sleep(for: .seconds(3)); cues.releaseSession() }
    }
}
