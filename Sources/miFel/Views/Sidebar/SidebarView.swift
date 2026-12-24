import MiFelCore
import SwiftUI

struct SidebarView: View {
    @Environment(AppState.self) private var appState
    @State private var hoveredDestination: SidebarDestination?

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 8) {
                HStack(spacing: 7) {
                    Circle()
                        .fill(MiFelTheme.accent)
                        .frame(width: 8, height: 8)
                    Text("miFel")
                        .font(.system(size: 14.5, weight: .bold))
                        .tracking(-0.3)
                        .foregroundStyle(.primary)
                }
                Spacer()
                Button {
                    appState.openNewEntryEditor()
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "square.and.pencil")
                            .font(.system(size: 11, weight: .semibold))
                        Text("写一条")
                            .font(.system(size: 11.5, weight: .semibold))
                    }
                    .foregroundStyle(MiFelTheme.brandInkForeground)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5.5)
                    .background(
                        RoundedRectangle(cornerRadius: 7, style: .continuous)
                            .fill(MiFelTheme.brandInk)
                    )
                }
                .buttonStyle(.plain)
                .accessibilityLabel("新建随记")
                .help("新建随记 (⌘N)")
            }
            .padding(.horizontal, 14)
            .padding(.top, 12)
            .padding(.bottom, 10)

            MiniCalendarView()
                .padding(.horizontal, 12)
                .padding(.bottom, 10)

            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    VStack(spacing: 2) {
                        navItem(
                            title: "今日",
                            icon: "sun.max",
                            count: appState.entries.filter { $0.dayKey == appState.todayKey }.count,
                            destination: .day(appState.todayKey)
                        )
                        navItem(
                            title: "全部随记",
                            icon: "doc.text",
                            count: appState.entries.count,
                            destination: .allEntries
                        )
                        navItem(
                            title: "收藏",
                            icon: "star",
                            count: appState.pinnedCount,
                            destination: .pinned
                        )
                        navItem(
                            title: "语音与图片",
                            icon: "waveform",
                            count: appState.entries.filter { $0.audio != nil || !$0.images.isEmpty }.count,
                            destination: .mediaOnly
                        )
                    }

                    if !appState.tagCounts.isEmpty {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("标签")
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundStyle(.tertiary)
                                .padding(.horizontal, 10)
                                .padding(.bottom, 2)

                            VStack(spacing: 2) {
                                ForEach(appState.tagCounts, id: \.tag) { item in
                                    navItem(
                                        title: item.tag,
                                        icon: "number",
                                        count: item.count,
                                        destination: .tag(item.tag)
                                    )
                                }
                            }
                        }
                    }
                }
                .padding(.horizontal, 10)
                .padding(.bottom, 16)
            }
        }
        .frame(minWidth: 218, idealWidth: 234, maxWidth: 270)
        .background(.ultraThinMaterial)
    }

    private func navItem(title: String, icon: String, count: Int, destination: SidebarDestination) -> some View {
        let isSelected = appState.selectedDestination == destination && !appState.isSearching
        let isHovered = hoveredDestination == destination && !isSelected

        return Button {
            withAnimation(.spring(response: 0.25, dampingFraction: 0.85)) {
                appState.selectDestination(destination)
            }
        } label: {
            HStack(spacing: 8) {
                Image(systemName: icon)
                    .font(.system(size: 12.5, weight: isSelected ? .semibold : .regular))
                    .foregroundStyle(isSelected ? MiFelTheme.brandInkForeground : (destination == .pinned && count > 0 ? MiFelTheme.accent : .secondary))
                    .frame(width: 16)
                Text(title)
                    .font(.system(size: 13, weight: isSelected ? .semibold : .regular))
                    .foregroundStyle(isSelected ? MiFelTheme.brandInkForeground : .primary)
                    .lineLimit(1)
                Spacer()
                if count > 0 {
                    Text("\(count)")
                        .font(.system(size: 11, weight: .medium, design: .rounded))
                        .foregroundStyle(isSelected ? MiFelTheme.brandInkForeground.opacity(0.8) : .secondary)
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 6.5)
            .background(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(isSelected ? MiFelTheme.brandInk : (isHovered ? MiFelTheme.hoverSurface : .clear))
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hovering in
            hoveredDestination = hovering ? destination : (hoveredDestination == destination ? nil : hoveredDestination)
        }
    }
}
