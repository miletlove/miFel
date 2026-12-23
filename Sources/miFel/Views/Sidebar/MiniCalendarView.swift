import MiFelCore
import SwiftUI

struct MiniCalendarView: View {
    @Environment(AppState.self) private var appState
    @State private var displayedMonth: Date = Calendar.current.startOfDay(for: Date())

    private let weekdayLabels = ["一", "二", "三", "四", "五", "六", "日"]

    private var calendarDays: [Date?] {
        var cal = Calendar.current
        cal.firstWeekday = 2 // Monday
        guard let monthInterval = cal.dateInterval(of: .month, for: displayedMonth),
              let daysRange = cal.range(of: .day, in: .month, for: displayedMonth) else {
            return []
        }
        let firstWeekday = cal.component(.weekday, from: monthInterval.start)
        let leadingEmpty = (firstWeekday + 5) % 7
        var result: [Date?] = Array(repeating: nil, count: leadingEmpty)
        for day in daysRange {
            if let date = cal.date(byAdding: .day, value: day - 1, to: monthInterval.start) {
                result.append(date)
            }
        }
        return result
    }

    var body: some View {
        VStack(spacing: 10) {
            HStack(spacing: 4) {
                Text(MiFelTheme.formatMonthTitle(displayedMonth))
                    .font(.system(size: 12.5, weight: .semibold))
                    .foregroundStyle(.primary)
                Spacer()
                HStack(spacing: 2) {
                    navButton(icon: "chevron.left", help: "上个月") { shiftMonth(by: -1) }
                    Button {
                        displayedMonth = Calendar.current.startOfDay(for: Date())
                        appState.goToToday()
                    } label: {
                        Text("今")
                            .font(.system(size: 10.5, weight: .semibold))
                            .foregroundStyle(.secondary)
                            .frame(width: 22, height: 22)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .help("回到今天")
                    navButton(icon: "chevron.right", help: "下个月") { shiftMonth(by: 1) }
                }
            }

            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 2), count: 7), spacing: 4) {
                ForEach(weekdayLabels, id: \.self) { label in
                    Text(label)
                        .font(.system(size: 10, weight: .medium))
                        .foregroundStyle(.tertiary)
                        .frame(maxWidth: .infinity)
                }

                ForEach(Array(calendarDays.enumerated()), id: \.offset) { _, date in
                    if let date {
                        dayCell(for: date)
                    } else {
                        Color.clear.frame(height: 26)
                    }
                }
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 10)
        .background(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(MiFelTheme.canvas.opacity(0.75))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .strokeBorder(MiFelTheme.subtleBorder, lineWidth: 0.75)
        )
        .onChange(of: appState.selectedDate) { _, newDate in
            if !Calendar.current.isDate(newDate, equalTo: displayedMonth, toGranularity: .month) {
                displayedMonth = newDate
            }
        }
    }

    private func navButton(icon: String, help: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: 10, weight: .semibold))
                .foregroundStyle(.secondary)
                .frame(width: 22, height: 22)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help(help)
    }

    @ViewBuilder
    private func dayCell(for date: Date) -> some View {
        let key = DateKey.string(from: date)
        let isToday = key == appState.todayKey
        let isSelected: Bool = {
            if case .day(let selectedKey) = appState.selectedDestination {
                return selectedKey == key
            }
            return false
        }()
        let hasEntries = appState.daysWithEntries.contains(key)
        let dayNum = Calendar.current.component(.day, from: date)

        Button {
            appState.selectDate(date)
        } label: {
            VStack(spacing: 1.5) {
                Text("\(dayNum)")
                    .font(.system(size: 11.5, weight: isSelected || isToday ? .semibold : .regular))
                    .foregroundStyle(
                        isSelected
                            ? MiFelTheme.brandInkForeground
                            : (isToday ? MiFelTheme.accent : .primary)
                    )
                    .frame(width: 22, height: 20)
                    .background(
                        RoundedRectangle(cornerRadius: 6, style: .continuous)
                            .fill(isSelected ? MiFelTheme.brandInk : (isToday ? MiFelTheme.accentSoft : .clear))
                    )
                Circle()
                    .fill(hasEntries ? MiFelTheme.accent : .clear)
                    .frame(width: 3.5, height: 3.5)
            }
            .frame(maxWidth: .infinity, minHeight: 26)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func shiftMonth(by value: Int) {
        if let updated = Calendar.current.date(byAdding: .month, value: value, to: displayedMonth) {
            displayedMonth = updated
        }
    }
}
