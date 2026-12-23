import AppKit
import MiFelCore
import SwiftUI

struct CalendarSectionView: View {
    @Environment(AppState.self) private var appState

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Label("系统日程", systemImage: "calendar")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(.secondary)
                Spacer()
                if appState.calendarService.authorizationState == .authorized {
                    Button {
                        appState.refreshCalendarEvents()
                    } label: {
                        Image(systemName: "arrow.clockwise")
                            .font(.system(size: 11))
                    }
                    .buttonStyle(.plain)
                    .foregroundStyle(.secondary)
                    .help("刷新系统日历")

                    Button {
                        appState.openNewCalendarEventSheet()
                    } label: {
                        Image(systemName: "plus")
                            .font(.system(size: 12, weight: .bold))
                    }
                    .buttonStyle(.plain)
                    .foregroundStyle(.primary)
                    .help("新建系统日程")
                }
            }

            switch appState.calendarService.authorizationState {
            case .notDetermined:
                VStack(alignment: .leading, spacing: 8) {
                    Text("连接 macOS 原生「日历」，同屏查看与新建日程。")
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                    Button {
                        Task { await appState.requestCalendarAccess() }
                    } label: {
                        Text("连接系统日历")
                            .font(.system(size: 11.5, weight: .semibold))
                            .foregroundStyle(MiFelTheme.brandInkForeground)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5)
                            .background(
                                RoundedRectangle(cornerRadius: 7, style: .continuous)
                                    .fill(MiFelTheme.brandInk)
                            )
                    }
                    .buttonStyle(.plain)
                }
                .padding(11)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(RoundedRectangle(cornerRadius: 9).fill(MiFelTheme.canvas))
                .overlay(RoundedRectangle(cornerRadius: 9).strokeBorder(MiFelTheme.subtleBorder, lineWidth: 0.75))

            case .denied:
                VStack(alignment: .leading, spacing: 8) {
                    Text("未授予日历权限，请在「系统设置 → 隐私与安全性 → 日历」中允许 miFel。")
                        .font(.system(size: 11.5))
                        .foregroundStyle(.secondary)
                    Button("打开系统设置") {
                        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Calendars") {
                            NSWorkspace.shared.open(url)
                        }
                    }
                    .controlSize(.small)
                }
                .padding(11)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(RoundedRectangle(cornerRadius: 9).fill(MiFelTheme.canvas))
                .overlay(RoundedRectangle(cornerRadius: 9).strokeBorder(MiFelTheme.subtleBorder, lineWidth: 0.75))

            case .authorized:
                if appState.calendarEvents.isEmpty {
                    Text("这一天暂无系统日程")
                        .font(.system(size: 12))
                        .foregroundStyle(.tertiary)
                        .padding(.vertical, 4)
                } else {
                    VStack(spacing: 6) {
                        ForEach(appState.calendarEvents) { event in
                            eventRow(event)
                        }
                    }
                }
            }
        }
    }

    private func eventRow(_ event: CalendarEventItem) -> some View {
        HStack(alignment: .top, spacing: 9) {
            RoundedRectangle(cornerRadius: 2)
                .fill(MiFelTheme.color(fromHex: event.calendarColorHex))
                .frame(width: 3, height: 32)
            VStack(alignment: .leading, spacing: 2.5) {
                Text(event.title)
                    .font(.system(size: 12.5, weight: .medium))
                    .foregroundStyle(.primary)
                    .lineLimit(2)
                HStack(spacing: 6) {
                    Text(event.isAllDay ? "全天" : "\(MiFelTheme.formatShortTime(event.startDate)) – \(MiFelTheme.formatShortTime(event.endDate))")
                        .font(.system(size: 11, design: .monospaced))
                        .foregroundStyle(.secondary)
                    if let loc = event.location, !loc.isEmpty {
                        Text("· \(loc)")
                            .font(.system(size: 11))
                            .foregroundStyle(.tertiary)
                            .lineLimit(1)
                    }
                }
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 7)
        .background(
            RoundedRectangle(cornerRadius: 9, style: .continuous)
                .fill(MiFelTheme.canvas)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 9, style: .continuous)
                .strokeBorder(MiFelTheme.subtleBorder, lineWidth: 0.75)
        )
    }
}

struct NewCalendarEventSheet: View {
    @Environment(AppState.self) private var appState
    @Environment(\.dismiss) private var dismiss

    @State private var title: String
    @State private var startDate: Date
    @State private var endDate: Date
    @State private var isAllDay: Bool = false
    @State private var selectedCalendarID: String
    @State private var notes: String

    init(draft: CalendarEventDraft, defaultCalendarID: String) {
        _title = State(initialValue: draft.title)
        _startDate = State(initialValue: draft.date)
        _endDate = State(initialValue: draft.date.addingTimeInterval(3600))
        _selectedCalendarID = State(initialValue: defaultCalendarID)
        _notes = State(initialValue: draft.notes)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("新建系统日程")
                .font(.system(size: 15, weight: .semibold))

            Form {
                TextField("日程标题", text: $title)
                Toggle("全天日程", isOn: $isAllDay)
                DatePicker("开始时间", selection: $startDate, displayedComponents: isAllDay ? [.date] : [.date, .hourAndMinute])
                    .onChange(of: startDate) { _, newStart in
                        if endDate < newStart {
                            endDate = isAllDay ? newStart : newStart.addingTimeInterval(3600)
                        }
                    }
                DatePicker("结束时间", selection: $endDate, in: startDate..., displayedComponents: isAllDay ? [.date] : [.date, .hourAndMinute])

                if !appState.calendarService.writableCalendars.isEmpty {
                    Picker("目标日历", selection: $selectedCalendarID) {
                        Text("系统默认日历").tag("")
                        ForEach(appState.calendarService.writableCalendars) { cal in
                            Text(cal.title).tag(cal.id)
                        }
                    }
                }

                TextField("备注（可选）", text: $notes, axis: .vertical)
                    .lineLimit(2...4)
            }
            .formStyle(.grouped)

            HStack {
                Spacer()
                Button("取消") { dismiss() }
                    .keyboardShortcut(.cancelAction)
                Button("写入日历") {
                    if appState.createCalendarEvent(
                        title: title,
                        startDate: startDate,
                        endDate: endDate,
                        isAllDay: isAllDay,
                        calendarID: selectedCalendarID.isEmpty ? nil : selectedCalendarID,
                        notes: notes
                    ) {
                        dismiss()
                    }
                }
                .keyboardShortcut(.defaultAction)
                .disabled(title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                .buttonStyle(.borderedProminent)
                .tint(MiFelTheme.brandInk)
            }
        }
        .padding(18)
        .frame(width: 400)
    }
}
