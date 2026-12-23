import Foundation

struct WalkRecord: Codable, Equatable {
    var at: Date
    var seconds: Double
    var full: Bool
}

struct SavedWalk: Codable, Equatable {
    var elapsed: Double
    var first: Pace
    var at: Date

    func canResume(at now: Date) -> Bool {
        elapsed > 5 && elapsed < WalkPlan.total && now.timeIntervalSince(at) < 2 * 3600
    }
}

struct WeekSummary: Equatable {
    enum Day { case none, part, full }
    var days: [Day]
    var today: Int
    var fullDays: Int { days.filter { $0 == .full }.count }

    /// Weeks run Monday to Sunday.
    init(records: [WalkRecord], now: Date, calendar base: Calendar = .current) {
        var calendar = base
        calendar.firstWeekday = 2
        let startOfToday = calendar.startOfDay(for: now)
        let index = (calendar.component(.weekday, from: now) + 5) % 7
        today = index
        days = (0..<7).map { i in
            guard let day = calendar.date(byAdding: .day, value: i - index, to: startOfToday) else { return .none }
            let onDay = records.filter { calendar.isDate($0.at, inSameDayAs: day) }
            if onDay.contains(where: \.full) { return .full }
            return onDay.isEmpty ? .none : .part
        }
    }
}

/// Everything the app remembers. It stays on the phone.
struct WalkStorage {
    let defaults: UserDefaults

    var firstPace: Pace? {
        get { defaults.string(forKey: "firstPace").flatMap(Pace.init(rawValue:)) }
        nonmutating set { defaults.set(newValue?.rawValue, forKey: "firstPace") }
    }
    var records: [WalkRecord] {
        get { read("records") ?? [] }
        nonmutating set { write(newValue, "records") }
    }
    var unfinished: SavedWalk? {
        get { read("unfinished") }
        nonmutating set { write(newValue, "unfinished") }
    }
    func clear() { ["firstPace", "records", "unfinished"].forEach(defaults.removeObject(forKey:)) }

    private func read<T: Decodable>(_ key: String) -> T? {
        defaults.data(forKey: key).flatMap { try? JSONDecoder().decode(T.self, from: $0) }
    }
    private func write<T: Encodable>(_ value: T?, _ key: String) {
        guard let value, let data = try? JSONEncoder().encode(value) else { return defaults.removeObject(forKey: key) }
        defaults.set(data, forKey: key)
    }
}
