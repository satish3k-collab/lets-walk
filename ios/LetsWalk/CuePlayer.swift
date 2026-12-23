import AVFoundation

/// Plays the cues. Playing audio is also what keeps the app awake while the phone is locked.
/// It mixes with the walker's own music. It follows the walk's clock and never drives it.
@MainActor
final class CuePlayer {
    private var loop: AVAudioPlayer?
    private var oneShot: AVAudioPlayer?
    private var interrupted = false
    private var lastSync = Date.distantPast
    private var observers: [NSObjectProtocol] = []

    var isPlaying: Bool { loop?.isPlaying ?? false }
    var position: Double { loop?.currentTime ?? 0 }

    init() {
        let center = NotificationCenter.default
        observers.append(center.addObserver(forName: AVAudioSession.interruptionNotification, object: nil, queue: .main) { [weak self] note in
            let began = (note.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt) == AVAudioSession.InterruptionType.began.rawValue
            MainActor.assumeIsolated { self?.interrupted = began }   // follow() restarts playback once it is over
        })
        observers.append(center.addObserver(forName: AVAudioSession.mediaServicesWereResetNotification, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.reload() }
        })
    }

    private var first: Pace = .slow

    func start(first: Pace, elapsed: Double) {
        self.first = first
        interrupted = false
        oneShot?.stop()
        reload()
        sync(to: elapsed)
    }

    func stop() {
        loop?.stop()
        loop = nil
    }

    /// Call often. Restarts the audio after calls, unplugged headphones or drift.
    func follow(elapsed: Double) {
        guard loop != nil, !interrupted, elapsed < WalkPlan.total - 1, Date().timeIntervalSince(lastSync) > 1 else { return }
        let want = elapsed.truncatingRemainder(dividingBy: CueSynth.roundSeconds)
        let gap = abs(position - want), drift = min(gap, CueSynth.roundSeconds - gap)
        if !isPlaying || drift > 0.35 { sync(to: elapsed) }
    }

    func returnedToForeground() { interrupted = false }

    func play(_ kind: CueSynth.Kind) {
        activateSession()
        oneShot = try? AVAudioPlayer(data: CueSynth.cueWAV(kind))
        oneShot?.play()
    }

    func releaseSession() {
        guard loop == nil, oneShot?.isPlaying != true else { return }
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }

    private func activateSession() {
        let session = AVAudioSession.sharedInstance()
        try? session.setCategory(.playback, mode: .default, options: .mixWithOthers)
        try? session.setActive(true)
    }

    private func reload() {
        activateSession()
        loop = try? AVAudioPlayer(data: CueSynth.roundWAV(first: first))
        loop?.prepareToPlay()
    }

    private func sync(to elapsed: Double) {
        guard let loop else { return }
        lastSync = Date()
        activateSession()
        loop.numberOfLoops = max(0, WalkPlan.rounds - 1 - Int(elapsed / CueSynth.roundSeconds))
        loop.currentTime = elapsed.truncatingRemainder(dividingBy: CueSynth.roundSeconds)
        loop.play()
    }
}
