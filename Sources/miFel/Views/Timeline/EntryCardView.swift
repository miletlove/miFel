import AppKit
import MiFelCore
import SwiftUI

struct EntryCardView: View {
    @Environment(AppState.self) private var appState
    let entry: Entry

    @State private var isHovering = false
    @State private var showDeleteConfirm = false

    private var isHighlighted: Bool {
        appState.highlightedEntryID == entry.id
    }

    private var isConvertedToPlan: Bool {
        appState.convertedEntryIDs.contains(entry.id)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 11) {
            headerRow

            if !entry.text.isEmpty {
                Text(entry.text)
                    .font(.system(size: 14.5))
                    .lineSpacing(6)
                    .foregroundStyle(.primary)
                    .textSelection(.enabled)
                    .fixedSize(horizontal: false, vertical: true)
                    .onTapGesture(count: 2) {
                        appState.openEditEntryEditor(entry)
                    }
            }

            if let audio = entry.audio {
                audioPlayerBar(audio)
            }

            if !entry.images.isEmpty {
                photoGrid(entry.images)
            }

            if !entry.allTags.isEmpty {
                HStack(spacing: 6) {
                    ForEach(entry.allTags, id: \.self) { tag in
                        Button {
                            appState.selectDestination(.tag(tag))
                        } label: {
                            Text("#\(tag)")
                                .font(.system(size: 11.5, weight: .medium))
                                .foregroundStyle(.secondary)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 2.5)
                                .background(
                                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                                        .fill(MiFelTheme.elevatedSurface)
                                )
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 16)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(isHighlighted ? MiFelTheme.accentSoft : (isHovering ? MiFelTheme.hoverSurface : MiFelTheme.canvas))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(
                    isHighlighted ? MiFelTheme.accent : MiFelTheme.subtleBorder,
                    lineWidth: isHighlighted ? 1.5 : 0.75
                )
        )
        .onHover { isHovering = $0 }
        .confirmationDialog("确定删除这条随记吗？", isPresented: $showDeleteConfirm, titleVisibility: .visible) {
            Button("删除（同时清理本地音频与图片）", role: .destructive) {
                appState.deleteEntry(entry)
            }
            Button("取消", role: .cancel) {}
        }
    }

    private var headerRow: some View {
        HStack(spacing: 8) {
            Text(MiFelTheme.formatShortTime(entry.createdAt))
                .font(.system(size: 11.5, weight: .semibold, design: .monospaced))
                .foregroundStyle(.secondary)

            kindBadge

            if isConvertedToPlan {
                Text("已转计划")
                    .font(.system(size: 10.5, weight: .semibold))
                    .foregroundStyle(MiFelTheme.accent)
                    .padding(.horizontal, 6.5)
                    .padding(.vertical, 2)
                    .background(Capsule().fill(MiFelTheme.accentSoft))
            }

            Spacer()

            HStack(spacing: 6) {
                actionIcon("checkmark.circle", help: "转为当日计划") {
                    appState.addPlan(title: planTitleFromEntry, scope: .daily, sourceEntry: entry)
                }
                actionIcon("calendar.badge.plus", help: "转为本周计划") {
                    appState.addPlan(title: planTitleFromEntry, scope: .weekly, sourceEntry: entry)
                }
                actionIcon("clock.badge.plus", help: "创建系统日历日程") {
                    appState.openNewCalendarEventSheet(prefillTitle: planTitleFromEntry, prefillNotes: entry.text)
                }
                actionIcon("pencil", help: "在编辑器中打开") {
                    appState.openEditEntryEditor(entry)
                }
                actionIcon("trash", help: "删除随记") {
                    showDeleteConfirm = true
                }
            }
            .opacity(isHovering ? 1 : 0)
        }
    }

    private func actionIcon(_ systemName: String, help: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: 12))
                .foregroundStyle(.secondary)
                .frame(width: 24, height: 24)
                .background(
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .fill(MiFelTheme.elevatedSurface)
                )
        }
        .buttonStyle(.plain)
        .help(help)
    }

    @ViewBuilder
    private var kindBadge: some View {
        switch entry.kind {
        case .text:
            EmptyView()
        case .voice:
            Image(systemName: "waveform")
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(MiFelTheme.accent)
        case .photo:
            Image(systemName: "photo")
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(.secondary)
        case .mixed:
            Image(systemName: "sparkles")
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(MiFelTheme.accent)
        }
    }

    private func audioPlayerBar(_ audio: AudioAttachment) -> some View {
        let isThisPlaying = appState.audioPlayer.playingEntryID == entry.id
        let activeTime = isThisPlaying ? appState.audioPlayer.currentTime : 0
        let totalTime = max(isThisPlaying && appState.audioPlayer.duration > 0 ? appState.audioPlayer.duration : audio.duration, 0.1)

        return HStack(spacing: 10) {
            Button {
                let url = appState.mediaURL(for: audio.relativePath)
                appState.audioPlayer.togglePlay(entryID: entry.id, url: url)
            } label: {
                Image(systemName: (isThisPlaying && appState.audioPlayer.isPlaying) ? "pause.circle.fill" : "play.circle.fill")
                    .font(.system(size: 24))
                    .foregroundStyle(isThisPlaying ? MiFelTheme.accent : MiFelTheme.brandInk)
            }
            .buttonStyle(.plain)

            Slider(
                value: Binding(
                    get: { activeTime },
                    set: { newValue in
                        if isThisPlaying {
                            appState.audioPlayer.seek(to: newValue)
                        }
                    }
                ),
                in: 0...totalTime
            )
            .controlSize(.small)
            .tint(MiFelTheme.accent)
            .disabled(!isThisPlaying)

            Text("\(MiFelTheme.formatDuration(activeTime)) / \(MiFelTheme.formatDuration(audio.duration))")
                .font(.system(size: 11, design: .monospaced))
                .foregroundStyle(.secondary)
                .frame(minWidth: 74, alignment: .trailing)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(
            RoundedRectangle(cornerRadius: 9, style: .continuous)
                .fill(MiFelTheme.elevatedSurface)
        )
    }

    @ViewBuilder
    private func photoGrid(_ images: [ImageAttachment]) -> some View {
        if images.count == 1, let first = images.first {
            photoThumbnail(first, height: 240, fullWidth: true)
        } else {
            let cols = images.count == 2 ? 2 : 3
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: cols), spacing: 8) {
                ForEach(images) { img in
                    photoThumbnail(img, height: 132, fullWidth: false)
                }
            }
        }
    }

    private func photoThumbnail(_ img: ImageAttachment, height: CGFloat, fullWidth: Bool) -> some View {
        let url = appState.mediaURL(for: img.relativePath)
        return AsyncMediaImageView(url: url, contentMode: .fill)
            .frame(maxWidth: fullWidth ? 460 : .infinity)
            .frame(height: height)
            .clipped()
            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            .onTapGesture {
                appState.lightboxImageURL = url
            }
    }

    private var planTitleFromEntry: String {
        let trimmed = entry.text.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmed.isEmpty {
            let firstLine = trimmed.split(separator: "\n", maxSplits: 1).first.map(String.init) ?? trimmed
            return String(firstLine.prefix(60))
        }
        if entry.audio != nil {
            return "回听语音随记 (\(MiFelTheme.formatShortTime(entry.createdAt)))"
        }
        return "查看图片随记 (\(MiFelTheme.formatShortTime(entry.createdAt)))"
    }
}
