import AppKit
import EventKit
import Foundation
import MiFelCore
import Observation

enum CalendarAuthState: Equatable {
    case notDetermined
    case authorized
    case denied
}

struct WritableCalendarOption: Identifiable, Equatable {
    let id: String
    let title: String
    let colorHex: String
}

@Observable
@MainActor
final class CalendarService {
    var authorizationState: CalendarAuthState = .notDetermined
    var writableCalendars: [WritableCalendarOption] = []

    private let store = EKEventStore()
    var onStoreChanged: (() -> Void)?

    init() {
        refreshAuthorizationState()
        NotificationCenter.default.addObserver(
            forName: .EKEventStoreChanged,
            object: store,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.refreshAuthorizationState()
                self?.onStoreChanged?()
            }
        }
    }

    func refreshAuthorizationState() {
        let status = EKEventStore.authorizationStatus(for: .event)
        switch status {
        case .fullAccess, .authorized:
            authorizationState = .authorized
            reloadWritableCalendars()
        case .notDetermined:
            authorizationState = .notDetermined
            writableCalendars = []
        case .denied, .restricted, .writeOnly:
            authorizationState = .denied
            writableCalendars = []
        @unknown default:
            authorizationState = .denied
            writableCalendars = []
        }
    }

    func requestAccess() async -> Bool {
        do {
            let granted = try await store.requestFullAccessToEvents()
            refreshAuthorizationState()
            return granted
        } catch {
            refreshAuthorizationState()
            return false
        }
    }

    func events(for dayKey: String) -> [CalendarEventItem] {
        guard authorizationState == .authorized,
              let dayStart = DateKey.date(from: dayKey) else {
            return []
        }
        let cal = Calendar.current
        guard let nextDay = cal.date(byAdding: .day, value: 1, to: dayStart) else {
            return []
        }
        let predicate = store.predicateForEvents(withStart: dayStart, end: nextDay, calendars: nil)
        let ekEvents = store.events(matching: predicate)

        return ekEvents
            .filter { ev in
                ev.isAllDay || (ev.endDate > dayStart && ev.startDate < nextDay)
            }
            .map { ev in
                let baseID = ev.eventIdentifier ?? (ev.title ?? "event")
                let uniqueID = "\(baseID)-\(Int(ev.startDate.timeIntervalSince1970))"
                return CalendarEventItem(
                    id: uniqueID,
                    title: ev.title?.isEmpty == false ? ev.title : "(无标题日程)",
                    startDate: ev.startDate,
                    endDate: ev.endDate,
                    isAllDay: ev.isAllDay,
                    calendarTitle: ev.calendar?.title ?? "日历",
                    calendarColorHex: Self.hexString(from: ev.calendar?.cgColor),
                    location: ev.location,
                    notes: ev.notes
                )
            }
            .sorted { lhs, rhs in
                if lhs.isAllDay != rhs.isAllDay { return lhs.isAllDay }
                return lhs.startDate < rhs.startDate
            }
    }

    func createEvent(
        title: String,
        startDate: Date,
        endDate: Date,
        isAllDay: Bool,
        calendarID: String?,
        notes: String?
    ) throws {
        guard authorizationState == .authorized else {
            throw NSError(domain: "miFel.Calendar", code: 1, userInfo: [NSLocalizedDescriptionKey: "未获得系统日历写入权限"])
        }
        let targetCalendar: EKCalendar?
        if let calendarID, !calendarID.isEmpty,
           let matched = store.calendar(withIdentifier: calendarID),
           matched.allowsContentModifications {
            targetCalendar = matched
        } else {
            targetCalendar = store.defaultCalendarForNewEvents
        }
        guard let targetCalendar else {
            throw NSError(domain: "miFel.Calendar", code: 2, userInfo: [NSLocalizedDescriptionKey: "未找到可写入的系统日历"])
        }

        let event = EKEvent(eventStore: store)
        event.title = title.trimmingCharacters(in: .whitespacesAndNewlines)
        if isAllDay {
            let cal = Calendar.current
            let start = cal.startOfDay(for: startDate)
            let end = max(cal.startOfDay(for: endDate), start)
            event.startDate = start
            event.endDate = end
        } else {
            event.startDate = startDate
            event.endDate = max(endDate, startDate.addingTimeInterval(1800))
        }
        event.isAllDay = isAllDay
        if let notes, !notes.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            event.notes = notes
        }
        event.calendar = targetCalendar
        try store.save(event, span: .thisEvent, commit: true)
    }

    private func reloadWritableCalendars() {
        writableCalendars = store.calendars(for: .event)
            .filter { $0.allowsContentModifications }
            .map { cal in
                WritableCalendarOption(
                    id: cal.calendarIdentifier,
                    title: cal.title,
                    colorHex: Self.hexString(from: cal.cgColor)
                )
            }
    }

    private static func hexString(from cgColor: CGColor?) -> String {
        guard let cgColor,
              let nsColor = NSColor(cgColor: cgColor)?.usingColorSpace(.sRGB) else {
            return "#C47D3B"
        }
        let r = Int((nsColor.redComponent * 255).rounded())
        let g = Int((nsColor.greenComponent * 255).rounded())
        let b = Int((nsColor.blueComponent * 255).rounded())
        return String(format: "#%02X%02X%02X", r, g, b)
    }
}
