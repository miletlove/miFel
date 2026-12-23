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
        case .mediaOnly:
            return "语音与图片"
        case .tag(let tag):
            return "#\(tag)"
        }
    }

    private var showsDateGroupHeaders: Bool {
        if appState.isSearching { return true }
        if case .day = appState.selectedDestination { return false }
        return true
    }

    var body: some View {
        Group {
            if let session = appState.activeEditor, !appState.isSearching {
                EntryEditorView(session: session)
            } else {
                timelineContent
            }
        }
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
            // NeoRead-style clean flat header
            HStack(spacing: 12) {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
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
                        .frame(width: 175)
                    if !appState.searchText.isEmpty {
                        Button {
                            appState.searchText = ""
                        } label: {
                            Image(systemName: "xmark.circle.fill")
                                .font(.system(size: 12))
                                .foregroundStyle(.secondary)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(MiFelTheme.elevatedSurface)
                )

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

    private var emptyState: some View {
        VStack(spacing: 14) {
            Image(systemName: appState.isSearching ? "magnifyingglass" : "square.and.pencil")
                .font(.system(size: 28, weight: .light))
                .foregroundStyle(.tertiary)
            Text(appState.isSearching ? "没有找到匹配的随记" : "这里还没有记录")
                .font(.system(size: 14.5, weight: .medium))
                .foregroundStyle(.secondary)
            if !appState.isSearching {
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
