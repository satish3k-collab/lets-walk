import Foundation

/// Makes the chimes in code, so the app ships no audio files.
enum CueSynth {
    enum Kind: CaseIterable { case slow, fast, tick, done }

    static let rate = 16_000
    /// One slow and one fast interval; the player loops it for the whole walk.
    static let roundSeconds = WalkPlan.leg * 2

    private static func notes(_ kind: Kind) -> [(at: Double, hz: Double, length: Double)] {
        switch kind {
        case .slow: [(0, 784, 0.9), (0.28, 523, 0.9)]
        case .fast: [(0, 523, 0.9), (0.17, 659, 0.9), (0.34, 1047, 0.9)]
        case .tick: [(0, 880, 0.09)]
        case .done: [(0, 523, 0.9), (0.2, 659, 0.9), (0.4, 784, 0.9), (0.6, 1047, 0.9)]
        }
    }

    static func samples(_ kind: Kind) -> [Int16] {
        let r = Double(rate)
        var mix = [Double](repeating: 0, count: rate * 2)
        for note in notes(kind) {
            let start = Int(note.at * r), count = Int(note.length * r)
            for i in 0..<count {
                let t = Double(i) / r
                let attack = min(1, t / 0.006), release = min(1, Double(count - i) / (r * 0.01))
                let envelope = attack * release * exp(-5 * t / note.length)
                let phase = 2 * Double.pi * note.hz * t
                mix[start + i] += envelope * 0.42 * (sin(phase) + 0.3 * sin(2 * phase))
            }
        }
        return mix.map { Int16(max(-1, min(1, $0)) * 32_767) }
    }

    static func cueTimes(first: Pace) -> [(second: Int, kind: Kind)] {
        let leg = Int(WalkPlan.leg)
        var cues: [(Int, Kind)] = [(0, first == .slow ? .slow : .fast), (leg, first == .slow ? .fast : .slow)]
        for end in [leg, leg * 2] { cues += [3, 2, 1].map { (end - $0, .tick) } }
        return cues.sorted { $0.0 < $1.0 }.map { (second: $0.0, kind: $0.1) }
    }

    static func roundWAV(first: Pace) -> Data {
        var pcm = Data(count: Int(roundSeconds) * rate * 2)
        for cue in cueTimes(first: first) {
            let bytes = samples(cue.kind).withUnsafeBytes { Data($0) }
            let start = cue.second * rate * 2
            let end = min(start + bytes.count, pcm.count)
            // Ticks are short, but their buffers are not: only write up to the next second.
            let limit = cue.kind == .tick ? min(end, start + rate * 2) : end
            pcm.replaceSubrange(start..<limit, with: bytes.prefix(limit - start))
        }
        return wav(pcm)
    }

    static func cueWAV(_ kind: Kind) -> Data { wav(samples(kind).withUnsafeBytes { Data($0) }) }

    private static func wav(_ pcm: Data) -> Data {
        var data = Data()
        func text(_ s: String) { data.append(contentsOf: s.utf8) }
        func u32(_ v: Int) { withUnsafeBytes(of: UInt32(v).littleEndian) { data.append(contentsOf: $0) } }
        func u16(_ v: Int) { withUnsafeBytes(of: UInt16(v).littleEndian) { data.append(contentsOf: $0) } }
        text("RIFF"); u32(36 + pcm.count); text("WAVEfmt ")
        u32(16); u16(1); u16(1); u32(rate); u32(rate * 2); u16(2); u16(16)
        text("data"); u32(pcm.count)
        data.append(pcm)
        return data
    }
}
