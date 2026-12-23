import AppKit
import MiFelCore
import SwiftUI

enum MiFelTheme {
    // Adaptive NeoRead-inspired high-contrast neutral surfaces
    static let canvas = Color(nsColor: NSColor(name: nil) { appearance in
        appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            ? NSColor(calibratedRed: 0.122, green: 0.114, blue: 0.125, alpha: 1) // #1F1D20
            : NSColor(calibratedWhite: 1.0, alpha: 1)                           // #FFFFFF
    })

    static let sidebarSurface = Color(nsColor: NSColor(name: nil) { appearance in
        appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            ? NSColor(calibratedRed: 0.153, green: 0.145, blue: 0.161, alpha: 1) // #272529
            : NSColor(calibratedRed: 0.965, green: 0.965, blue: 0.972, alpha: 1) // #F6F6F8
    })

    static let inspectorSurface = Color(nsColor: NSColor(name: nil) { appearance in
        appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            ? NSColor(calibratedRed: 0.141, green: 0.133, blue: 0.149, alpha: 1) // #242226
            : NSColor(calibratedRed: 0.980, green: 0.980, blue: 0.984, alpha: 1) // #FAFAFB
    })

    static let elevatedSurface = Color(nsColor: NSColor(name: nil) { appearance in
        appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            ? NSColor(calibratedRed: 0.180, green: 0.172, blue: 0.188, alpha: 1) // #2E2C30
            : NSColor(calibratedRed: 0.953, green: 0.953, blue: 0.961, alpha: 1) // #F3F3F5
    })

    static let hoverSurface = Color(nsColor: NSColor(name: nil) { appearance in
        appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            ? NSColor(calibratedWhite: 1.0, alpha: 0.055)
            : NSColor(calibratedWhite: 0.0, alpha: 0.035)
    })

    /// Primary high-contrast brand ink (deep charcoal in light mode, crisp warm ivory in dark mode)
    static let brandInk = Color(nsColor: NSColor(name: nil) { appearance in
        appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            ? NSColor(calibratedRed: 0.93, green: 0.92, blue: 0.90, alpha: 1)
            : NSColor(calibratedRed: 0.095, green: 0.095, blue: 0.105, alpha: 1) // #18181B
    })

    /// Text placed on top of `brandInk` fills
    static let brandInkForeground = Color(nsColor: NSColor(name: nil) { appearance in
        appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            ? NSColor(calibratedRed: 0.10, green: 0.095, blue: 0.11, alpha: 1)
            : NSColor.white
    })

    /// Selective vibrant focal accent (vermilion-coral — used sparingly for recording, today dot, playhead)
    static let accent = Color(red: 0.86, green: 0.31, blue: 0.17)        // #DC4E2B
    static let accentSoft = Color(red: 0.86, green: 0.31, blue: 0.17).opacity(0.11)
    static let recordingRed = Color(red: 0.89, green: 0.23, blue: 0.20)

    static let subtleBorder = Color(nsColor: NSColor(name: nil) { appearance in
        appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            ? NSColor(calibratedWhite: 1.0, alpha: 0.09)
            : NSColor(calibratedWhite: 0.0, alpha: 0.085)
    })

    static let cardBackground = elevatedSurface

    // MARK: - Cached Formatters

    private static let dayTitleFormatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "zh_CN")
        f.dateFormat = "M月d日 EEEE"
        return f
    }()

    private static let fullDayFormatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "zh_CN")
        f.dateFormat = "yyyy年M月d日 EEEE"
        return f
    }()

    private static let monthTitleFormatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "zh_CN")
        f.dateFormat = "yyyy年M月"
        return f
    }()

    private static let shortTimeFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "HH:mm"
        return f
    }()

    static func color(fromHex hex: String) -> Color {
        let cleaned = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        guard cleaned.count == 6, let value = UInt64(cleaned, radix: 16) else {
            return accent
        }
        let r = Double((value >> 16) & 0xFF) / 255.0
        let g = Double((value >> 8) & 0xFF) / 255.0
        let b = Double(value & 0xFF) / 255.0
        return Color(red: r, green: g, blue: b)
    }

    static func formatDuration(_ seconds: TimeInterval) -> String {
        let total = max(0, Int(seconds.rounded()))
        let mins = total / 60
        let secs = total % 60
        return String(format: "%d:%02d", mins, secs)
    }

    static func formatDayTitle(_ dayKey: String) -> String {
        guard let date = DateKey.date(from: dayKey) else { return dayKey }
        let currentYear = Calendar.current.component(.year, from: Date())
        let targetYear = Calendar.current.component(.year, from: date)
        return targetYear == currentYear ? dayTitleFormatter.string(from: date) : fullDayFormatter.string(from: date)
    }

    static func formatMonthTitle(_ date: Date) -> String {
        monthTitleFormatter.string(from: date)
    }

    static func formatShortTime(_ date: Date) -> String {
        shortTimeFormatter.string(from: date)
    }
}
