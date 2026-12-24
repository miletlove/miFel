import MiFelCore
import SwiftUI

struct TimelineView: View {
    @Environment(AppState.self) private var appState
    @FocusState private var isSearchFocused: Bool

    private var headerTitle: String {
        if appState.isSearching {
            return "全库搜索"
        }
        switch appState.selectedDestination {
        case .day(let dayKey):
            return MiFelTheme.formatDayTitle(dayKey)
        case .allEntries:
            return "全部随记"
        case .pinned:
            return "收藏"
        case .mediaOnly:
            return "语音与图片"
        case .tag(let tag):
            return "#\(tag)"
        }
    }

    private var isDayView: Bool {
        if appState.isSearching { return false }
        if case .day = appState.selectedDestination { return true }
        return false
    }

    private var showsDateGroupHeaders: Bool {
        !isDayView
    }

    var body: some View {
        Group {
            if let session = appState.activeEditor, !appState.isSearching {
                EntryEditorView(session: session)
                    .transition(.opacity)
            } else {
                timelineContent
                    .transition(.opacity)
            }
        }
        .animation(.spring(response: 0.24, dampingFraction: 0.88), value: appState.activeEditor != nil)
        .frame(minWidth: 460)
        .background(MiFelTheme.canvas)
        .onChange(of: appState.focusSearchTick) { _, _ in
            if appState.activeEditor != nil && !appState.audioRecorder.isRecording {
                appState.activeEditor = nil
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) {
                isSearchFocused = true
            }
        }
    }

    private var timelineContent: some View {
        @Bindable var state = appState

        return VStack(spacing: 0) {
            HStack(spacing: 10) {
                HStack(alignment: .center, spacing: 8) {
                    if isDayView {
                        HStack(spacing: 2) {
                            dayStepButton(icon: "chevron.left", help: "前一天 (⌘[)") {
                                appState.shiftSelectedDay(by: -1)
                            }
                            dayStepButton(icon: "chevron.right", help: "后一天 (⌘])") {
                                appState.shiftSelectedDay(by: 1)
                            }
                        }
                    }

                    Text(headerTitle)
                        .font(.system(size: 19, weight: .semibold))
                        .tracking(-0.3)
                        .foregroundStyle(.primary)

                    Text("\(appState.visibleEntries.count)")
                        .font(.system(size: 11.5, weight: .semibold, design: .rounded))
                        .foregroundStyle(.secondary)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 2)
                        .background(Capsule().fill(MiFelTheme.elevatedSurface))
                }

                Spacer()

                HStack(spacing: 6) {
                    Image(systemName: "magnifyingglass")
                        .font(.system(size: 11.5))
                        .foregroundStyle(.secondary)
                    TextField("搜索随记或 #标签 (⌘F)", text: $state.searchText)
                        .textFieldStyle(.plain)
                        .font(.system(size: 12.5))
                        .focused($isSearchFocused)
                        .frame(width: 168)
                    if !appState.searchText.isEmpty {
                        Button {
                            appState.searchText = ""
                        } label: {
                            Image(systemName: "xmark")
                                .font(.system(size: 10, weight: .bold))
                                .foregroundStyle(.secondary)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("清空搜索")
                    }
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(MiFelTheme.elevatedSurface)
                )

                Button {
                    appState.exportCurrentViewAsMarkdown()
                } label: {
                    Image(systemName: "square.and.arrow.up")
                        .font(.system(size: 12.5, weight: .medium))
                        .foregroundStyle(.secondary)
                        .frame(width: 28, height: 28)
                        .background(
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .fill(MiFelTheme.elevatedSurface)
                        )
                }
                .buttonStyle(.plain)
                .accessibilityLabel("导出为 Markdown")
                .help("导出当前视图为 Markdown (⌘E)")

                Button {
                    appState.openNewEntryEditor()
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: "plus")
                            .font(.system(size: 11.5, weight: .bold))
                        Text("写一条")
                            .font(.system(size: 12.5, weight: .semibold))
                    }
                    .foregroundStyle(MiFelTheme.brandInkForeground)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .fill(MiFelTheme.brandInk)
                    )
                }
                .buttonStyle(.plain)
                .help("新建随记 (⌘N)")
            }
            .padding(.horizontal, 24)
            .padding(.vertical, 13)

            Divider().overlay(MiFelTheme.subtleBorder)

            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 12) {
                        if appState.visibleEntries.isEmpty {
                            emptyState
                        } else if showsDateGroupHeaders {
                            ForEach(appState.groupedVisibleEntries, id: \.dayKey) { group in
                                VStack(alignment: .leading, spacing: 10) {
                                    Text(MiFelTheme.formatDayTitle(group.dayKey))
                                        .font(.system(size: 12, weight: .semibold))
                                        .foregroundStyle(.secondary)
                                        .padding(.top, 8)
                                        .padding(.leading, 4)

                                    ForEach(group.items) { entry in
                                        EntryCardView(entry: entry)
                                            .id(entry.id)
                                    }
                                }
                            }
                        } else {
                            ForEach(appState.visibleEntries) { entry in
                                EntryCardView(entry: entry)
                                    .id(entry.id)
                            }
                        }
                    }
                    .frame(maxWidth: 760)
                    .padding(.horizontal, 24)
                    .padding(.vertical, 18)
                    .frame(maxWidth: .infinity)
                }
                .onChange(of: appState.highlightedEntryID) { _, newID in
                    if let newID {
                        withAnimation(.easeInOut(duration: 0.25)) {
                            proxy.scrollTo(newID, anchor: .center)
                        }
                    }
                }
            }
        }
    }

    private func dayStepButton(icon: String, help: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(.secondary)
                .frame(width: 24, height: 24)
                .background(
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .fill(MiFelTheme.elevatedSurface)
                )
        }
        .buttonStyle(.plain)
        .accessibilityLabel(help)
        .help(help)
    }

    private var emptyState: some View {
        VStack(spacing: 14) {
            Image(systemName: appState.isSearching ? "magnifyingglass" : (appState.selectedDestination == .pinned ? "star" : "square.and.pencil"))
                .font(.system(size: 28, weight: .light))
                .foregroundStyle(.tertiary)
            Text(appState.isSearching
                 ? "没有找到匹配的随记"
                 : (appState.selectedDestination == .pinned ? "还没有收藏的随记" : "这里还没有记录"))
                .font(.system(size: 14.5, weight: .medium))
                .foregroundStyle(.secondary)
            if !appState.isSearching && appState.selectedDestination != .pinned {
                Button {
                    appState.openNewEntryEditor()
                } label: {
                    Text("开始写第一条")
                        .font(.system(size: 12.5, weight: .semibold))
                        .foregroundStyle(MiFelTheme.brandInkForeground)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 7)
                        .background(
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .fill(MiFelTheme.brandInk)
                        )
                }
                .buttonStyle(.plain)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 88)
    }
}
