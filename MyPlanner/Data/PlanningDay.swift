import Foundation

enum PlanningDay {
    private static func calendar(in timeZone: TimeZone) -> Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        return calendar
    }

    static func key(for date: Date = .now, timeZone: TimeZone = .current) -> String {
        let parts = calendar(in: timeZone).dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", parts.year ?? 1, parts.month ?? 1, parts.day ?? 1)
    }

    static func date(for key: String, timeZone: TimeZone = .current) -> Date? {
        let parts = key.split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3 else { return nil }
        let components = DateComponents(year: parts[0], month: parts[1], day: parts[2], hour: 12)
        guard let date = calendar(in: timeZone).date(from: components),
              self.key(for: date, timeZone: timeZone) == key else { return nil }
        return date
    }

    static func label(for key: String) -> String {
        guard let date = date(for: key) else { return key }
        return date.formatted(date: .abbreviated, time: .omitted)
    }

    // Advance civil dates independently of daylight saving and travel.
    static func next(after key: String) -> String? {
        let utc = TimeZone(secondsFromGMT: 0)!
        guard let date = date(for: key, timeZone: utc),
              let next = calendar(in: utc).date(byAdding: .day, value: 1, to: date) else { return nil }
        return self.key(for: next, timeZone: utc)
    }
}
