import Foundation

public enum DateKey {
    public static func string(from date: Date, calendar: Calendar = .current) -> String {
        let comps = calendar.dateComponents([.year, .month, .day], from: date)
        let y = comps.year ?? 1970
        let m = comps.month ?? 1
        let d = comps.day ?? 1
        return String(format: "%04d-%02d-%02d", y, m, d)
    }

    public static func date(from key: String, calendar: Calendar = .current) -> Date? {
        let parts = key.split(separator: "-")
        guard parts.count == 3,
              let y = Int(parts[0]),
              let m = Int(parts[1]),
              let d = Int(parts[2]),
              (1...12).contains(m),
              (1...31).contains(d) else {
            return nil
        }
        var comps = DateComponents()
        comps.year = y
        comps.month = m
        comps.day = d
        comps.hour = 0
        comps.minute = 0
        comps.second = 0
        guard let candidate = calendar.date(from: comps) else { return nil }
        return string(from: candidate, calendar: calendar) == key ? candidate : nil
    }

    public static func yearKey(from dayKey: String) -> String {
        String(dayKey.prefix(4))
    }

    public static func monthKey(from dayKey: String) -> String {
        String(dayKey.prefix(7))
    }

    /// Returns the Monday ("YYYY-MM-DD") of the week containing `date`.
    public static func weekStartKey(for date: Date, calendar: Calendar = .current) -> String {
        let weekday = calendar.component(.weekday, from: date) // 1 = Sun, 2 = Mon ... 7 = Sat
        let offsetFromMonday = (weekday + 5) % 7
        let startOfDay = calendar.startOfDay(for: date)
        let monday = calendar.date(byAdding: .day, value: -offsetFromMonday, to: startOfDay) ?? startOfDay
        return string(from: monday, calendar: calendar)
    }

    public static func weekStartKey(for dayKey: String, calendar: Calendar = .current) -> String {
        guard let date = date(from: dayKey, calendar: calendar) else { return dayKey }
        return weekStartKey(for: date, calendar: calendar)
    }

    public static func syntheticTimestamp(on dayKey: String, timeOfDay reference: Date = Date(), calendar: Calendar = .current) -> Date {
        guard let dayDate = date(from: dayKey, calendar: calendar) else { return reference }
        let dayComps = calendar.dateComponents([.year, .month, .day], from: dayDate)
        let timeComps = calendar.dateComponents([.hour, .minute, .second], from: reference)
        var merged = DateComponents()
        merged.year = dayComps.year
        merged.month = dayComps.month
        merged.day = dayComps.day
        merged.hour = timeComps.hour
        merged.minute = timeComps.minute
        merged.second = timeComps.second
        return calendar.date(from: merged) ?? dayDate
    }
}
