import AppKit
import MiFelCore
import SwiftUI
import UniformTypeIdentifiers

/// Dedicated full-canvas editorial editor with Apple HIG craftsmanship
/// and a floating frosted capsule studio bar.
struct EntryEditorView: View {
    @Environment(AppState.self) private var appState
    let session: EditorSession

    @State private var text: String = ""
    @State private var manualTagsInput: String = ""
    @State private var isPinned: Bool = false
    @State private var selectedMood: String? = nil
    @State private var keepExistingAudio: Bool = true
    @State private var pendingAudio: PendingAudioClip?
    @State private var keptImages: [ImageAttachment] = []
    @State private var pendingImages: [PendingImageClip] = []
    @State private var isDropTargeted: Bool = false
    @State private var showDiscardAlert: Bool = false
    @FocusState private var isEditorFocused: Bool

    private var existingEntry: Entry? {
        if case .editEntry(let entry) = session { return entry }
        return nil
    }

    private var targetDayKey: String {
        session.targetDayKey
    }

    private var isBackfillingDate: Bool {
        targetDayKey != appState.todayKey
    }

    private var hasAudioAttached: Bool {
        pendingAudio != nil || (keepExistingAudio && existingEntry?.audio != nil)
    }

    private var canSave: Bool {
        !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            || hasAudioAttached
            || !keptImages.isEmpty
            || !pendingImages.isEmpty
    }

    private var hasUnsavedChanges: Bool {
        switch session {
        case .newEntry:
            return canSave
        case .editEntry(let original):
            return text != original.text
                || manualTagsInput != original.manualTags.joined(separator: " ")
                || isPinned != original.isPinned
                || selectedMood != original.mood
                || pendingAudio != nil
                || !pendingImages.isEmpty
                || keptImages != original.images
                || (original.audio != nil && !keepExistingAudio)
        }
    }

    private var hasAnyEntriesInCurrentView: Bool {
        !appState.visibleEntries.isEmpty
    }

    var body: some View {
        VStack(spacing: 0) {
            topHeader

            Divider().overlay(MiFelTheme.subtleBorder)

            ZStack(alignment: .bottom) {
                VStack(alignment: .leading, spacing: 0) {
                    moodPickerStrip
                        .padding(.horizontal, 28)
                        .padding(.top, 14)

                    ZStack(alignment: .topLeading) {
                        if text.isEmpty {
                            Text(hasAudioAttached
                                 ? "为这段语音写一句简短描述，或补充更多想法…"
                                 : "写下此刻的想法、计划或随记…\n\n支持输入 #标签 自动归类，拖入或粘贴图片，按 ⌘R 录制语音。")
                                .font(.system(size: 15.5))
                                .lineSpacing(7.5)
                                .foregroundStyle(.tertiary)
                                .padding(.top, 16)
                                .padding(.horizontal, 28)
                                .allowsHitTesting(false)
                        }

                        TextEditor(text: $text)
                            .font(.system(size: 15.5))
                            .lineSpacing(7.5)
                            .scrollContentBackground(.hidden)
                            .padding(.top, 10)
                            .padding(.horizontal, 24)
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                            .focused($isEditorFocused)
                    }

                    VStack(alignment: .leading, spacing: 10) {
                        if appState.audioRecorder.isRecording {
                            recordingStudioBar
                        }

                        if let clip = pendingAudio {
                            pendingAudioBar(clip)
                        } else if let existingAudio = existingEntry?.audio, keepExistingAudio {
                            existingAudioBar(existingAudio)
                        }

                        if appState.audioRecorder.permissionDenied {
                            micPermissionNotice
                        }

                        if !keptImages.isEmpty || !pendingImages.isEmpty {
                            attachmentsGallery
                        }
                    }
                    .padding(.horizontal, 28)
                    .padding(.bottom, 76) // Clear space for floating frosted studio capsule
                }
                .frame(maxWidth: 780, maxHeight: .infinity)
                .frame(maxWidth: .infinity, maxHeight: .infinity)

                floatingStudioBar
                    .padding(.horizontal, 24)
                    .padding(.bottom, 16)
            }
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .strokeBorder(MiFelTheme.accent, style: StrokeStyle(lineWidth: 2, dash: [6, 4]))
                    .padding(12)
                    .opacity(isDropTargeted ? 1 : 0)
            )
            .onDrop(of: [.fileURL, .image], isTargeted: $isDropTargeted) { providers in
                handleDrop(providers: providers)
            }
        }
        .background(MiFelTheme.canvas)
        .onAppear {
            loadFromSession()
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) {
                isEditorFocused = true
            }
        }
        .onChange(of: session) { _, _ in
            loadFromSession()
            isEditorFocused = true
        }
        .onChange(of: appState.focusEditorTick) { _, _ in
            isEditorFocused = true
        }
        .onChange(of: appState.toggleRecordTick) { _, _ in
            toggleRecording()
        }
        .confirmationDialog("放弃未保存的内容？", isPresented: $showDiscardAlert, titleVisibility: .visible) {
            Button("放弃并返回", role: .destructive) {
                discardPendingTempAudio()
                appState.closeEditor()
            }
            Button("继续编辑", role: .cancel) {}
        }
    }

    // MARK: - Top Header

    private var topHeader: some View {
        HStack(spacing: 12) {
            if hasAnyEntriesInCurrentView || session.isEditingExisting {
                Button {
                    attemptCloseEditor()
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: "chevron.left")
                            .font(.system(size: 11.5, weight: .semibold))
                        Text("返回")
                            .font(.system(size: 12.5, weight: .medium))
                    }
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5.5)
                    .background(
                        RoundedRectangle(cornerRadius: 7, style: .continuous)
                            .fill(MiFelTheme.elevatedSurface)
                    )
                }
                .buttonStyle(.plain)
                .keyboardShortcut(.escape, modifiers: [])
            }

            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 8) {
                    Text(session.isEditingExisting ? "编辑随记" : MiFelTheme.formatDayTitle(targetDayKey))
                        .font(.system(size: 17, weight: .semibold))
                        .tracking(-0.25)
                        .foregroundStyle(.primary)

                    if isBackfillingDate && !session.isEditingExisting {
                        Text("补记到 \(targetDayKey)")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(MiFelTheme.accent)
                            .padding(.horizontal, 7)
                            .padding(.vertical, 2)
                            .background(Capsule().fill(MiFelTheme.accentSoft))
                    }
                }
                if let entry = existingEntry {
                    Text("\(MiFelTheme.formatDayTitle(entry.dayKey)) · \(MiFelTheme.formatShortTime(entry.createdAt))")
                        .font(.system(size: 11.5))
                        .foregroundStyle(.secondary)
                } else if !hasAnyEntriesInCurrentView {
                    Text("直接开始记录这一天的第一条随记")
                        .font(.system(size: 11.5))
                        .foregroundStyle(.secondary)
                }
            }

            Spacer()

            Button {
                withAnimation(.spring(response: 0.24, dampingFraction: 0.8)) {
                    isPinned.toggle()
                }
            } label: {
                Image(systemName: isPinned ? "star.fill" : "star")
                    .font(.system(size: 13.5, weight: .medium))
                    .foregroundStyle(isPinned ? MiFelTheme.accent : .secondary)
                    .frame(width: 28, height: 28)
                    .background(
                        RoundedRectangle(cornerRadius: 7, style: .continuous)
                            .fill(isPinned ? MiFelTheme.accentSoft : MiFelTheme.elevatedSurface)
                    )
            }
            .buttonStyle(.plain)
            .accessibilityLabel(isPinned ? "取消收藏" : "收藏置顶")
            .help(isPinned ? "已收藏置顶" : "收藏并置顶这条随记")

            Button(action: save) {
                HStack(spacing: 5) {
                    Text(session.isEditingExisting ? "保存修改" : "保存")
                        .font(.system(size: 12.5, weight: .semibold))
                    Text("⌘↩")
                        .font(.system(size: 10.5, weight: .medium))
                        .opacity(0.65)
                }
                .foregroundStyle(MiFelTheme.brandInkForeground)
                .padding(.horizontal, 14)
                .padding(.vertical, 6)
                .background(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(canSave && !appState.audioRecorder.isRecording ? MiFelTheme.brandInk : MiFelTheme.brandInk.opacity(0.28))
                )
            }
            .buttonStyle(.plain)
            .disabled(!canSave || appState.audioRecorder.isRecording)
            .background(
                Group {
                    if !appState.isSearching && appState.lightboxImageURL == nil {
                        Button("") { save() }
                            .keyboardShortcut(.return, modifiers: .command)
                            .hidden()
                    }
                }
            )
        }
        .padding(.horizontal, 24)
        .padding(.vertical, 13)
    }

    // MARK: - Subtle Mood Strip

    private var moodPickerStrip: some View {
        HStack(spacing: 6) {
            ForEach(EntryMood.allCases) { mood in
                let isSelected = selectedMood == mood.rawValue
                Button {
                    withAnimation(.spring(response: 0.22, dampingFraction: 0.85)) {
                        selectedMood = isSelected ? nil : mood.rawValue
                    }
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: mood.symbol)
                            .font(.system(size: 10.5, weight: .medium))
                        Text(mood.rawValue)
                            .font(.system(size: 11.5, weight: isSelected ? .semibold : .regular))
                    }
                    .foregroundStyle(isSelected ? MiFelTheme.accent : .secondary)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 4)
                    .background(
                        Capsule()
                            .fill(isSelected ? MiFelTheme.accentSoft : MiFelTheme.elevatedSurface.opacity(0.75))
                    )
                    .overlay(
                        Capsule()
                            .strokeBorder(isSelected ? MiFelTheme.accent.opacity(0.45) : .clear, lineWidth: 0.75)
                    )
                }
                .buttonStyle(.plain)
            }
            Spacer()
        }
    }

    // MARK: - Floating Frosted Studio Capsule

    @ViewBuilder
    private var floatingStudioBar: some View {
        let barContent = HStack(spacing: 8) {
            studioToolButton(
                title: appState.audioRecorder.isRecording ? "停止" : "录音",
                icon: appState.audioRecorder.isRecording ? "stop.fill" : "mic",
                tint: appState.audioRecorder.isRecording ? MiFelTheme.recordingRed : .primary,
                help: "录制语音随记 (⌘R)",
                action: toggleRecording
            )

            studioToolButton(
                title: "图片",
                icon: "photo",
                tint: .primary,
                help: "选择本地图片（也支持直接拖入编辑区）",
                action: pickImages
            )

            studioToolButton(
                title: "粘贴图",
                icon: "doc.on.clipboard",
                tint: .primary,
                help: "从剪贴板粘贴图片",
                action: pasteImageFromClipboard
            )

            Divider()
                .frame(height: 16)
                .opacity(0.45)

            HStack(spacing: 5) {
                Image(systemName: "number")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(.secondary)
                TextField("标签（空格分隔）", text: $manualTagsInput)
                    .textFieldStyle(.plain)
                    .font(.system(size: 12))
                    .frame(width: 136)
            }
            .padding(.horizontal, 6)

            let charCount = text.trimmingCharacters(in: .whitespacesAndNewlines).count
            if charCount > 0 {
                Divider()
                    .frame(height: 16)
                    .opacity(0.45)
                Text("\(charCount) 字")
                    .font(.system(size: 11, weight: .medium, design: .monospaced))
                    .foregroundStyle(.secondary)
                    .padding(.trailing, 4)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 7)

        if #available(macOS 26.0, *) {
            barContent
                .glassEffect(.regular, in: .capsule)
                .shadow(color: .black.opacity(0.08), radius: 12, y: 4)
        } else {
            barContent
                .background(
                    Capsule()
                        .fill(.ultraThinMaterial)
                        .shadow(color: .black.opacity(0.10), radius: 12, y: 4)
                )
                .overlay(
                    Capsule()
                        .strokeBorder(MiFelTheme.subtleBorder, lineWidth: 0.75)
                )
        }
    }

    private func studioToolButton(title: String, icon: String, tint: Color, help: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 5) {
                Image(systemName: icon)
                    .font(.system(size: 12, weight: .medium))
                Text(title)
                    .font(.system(size: 12, weight: .medium))
            }
            .foregroundStyle(tint)
            .padding(.horizontal, 9)
            .padding(.vertical, 5)
            .background(
                Capsule()
                    .fill(MiFelTheme.hoverSurface)
            )
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .help(help)
    }

    // MARK: - Media & Recording Subviews

    private var recordingStudioBar: some View {
        HStack(spacing: 12) {
            Circle()
                .fill(MiFelTheme.recordingRed)
                .frame(width: 9, height: 9)

            Text("正在录音  \(MiFelTheme.formatDuration(appState.audioRecorder.elapsedTime))")
                .font(.system(size: 12.5, weight: .semibold, design: .monospaced))
                .foregroundStyle(MiFelTheme.recordingRed)

            HStack(spacing: 3) {
                ForEach(0..<18, id: \.self) { idx in
                    let wave = CGFloat(max(0.16, min(1.0, Double(appState.audioRecorder.audioLevel) * (0.55 + Double((idx * 5) % 7) * 0.11))))
                    RoundedRectangle(cornerRadius: 2)
                        .fill(MiFelTheme.recordingRed.opacity(0.82))
                        .frame(width: 3, height: 18 * wave)
                }
            }
            .frame(height: 20)

            Spacer()

            Button("取消") {
                appState.audioRecorder.cancelRecording()
            }
            .font(.system(size: 12, weight: .medium))
            .buttonStyle(.plain)
            .foregroundStyle(.secondary)

            Button {
                finishRecording()
            } label: {
                Text("完成录音")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 4)
                    .background(Capsule().fill(MiFelTheme.recordingRed))
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(MiFelTheme.recordingRed.opacity(0.08))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .strokeBorder(MiFelTheme.recordingRed.opacity(0.22), lineWidth: 0.75)
        )
    }

    private func pendingAudioBar(_ clip: PendingAudioClip) -> some View {
        let previewID = UUID(uuidString: "00000000-0000-0000-0000-000000000001")!
        let isPlayingThis = appState.audioPlayer.playingEntryID == previewID && appState.audioPlayer.isPlaying

        return HStack(spacing: 10) {
            Button {
                appState.audioPlayer.togglePlay(entryID: previewID, url: clip.tempURL)
            } label: {
                Image(systemName: isPlayingThis ? "pause.circle.fill" : "play.circle.fill")
                    .font(.system(size: 22))
                    .foregroundStyle(MiFelTheme.accent)
            }
            .buttonStyle(.plain)

            VStack(alignment: .leading, spacing: 1) {
                Text("新录制语音（可在上方补充简短描述）")
                    .font(.system(size: 12, weight: .medium))
                Text(MiFelTheme.formatDuration(clip.duration))
                    .font(.system(size: 11, design: .monospaced))
                    .foregroundStyle(.secondary)
            }

            Spacer()

            Button {
                appState.audioPlayer.stop()
                try? FileManager.default.removeItem(at: clip.tempURL)
                pendingAudio = nil
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(.secondary)
                    .frame(width: 24, height: 24)
            }
            .buttonStyle(.plain)
            .help("移除待保存语音")
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(MiFelTheme.elevatedSurface)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .strokeBorder(MiFelTheme.subtleBorder, lineWidth: 0.75)
        )
    }

    private func existingAudioBar(_ audio: AudioAttachment) -> some View {
        HStack(spacing: 10) {
            Image(systemName: "waveform")
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(MiFelTheme.accent)
            Text("已附带语音 · \(MiFelTheme.formatDuration(audio.duration))")
                .font(.system(size: 12.5, weight: .medium))
            Spacer()
            Button("移除语音") {
                keepExistingAudio = false
            }
            .font(.system(size: 11.5, weight: .medium))
            .foregroundStyle(MiFelTheme.recordingRed)
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(MiFelTheme.elevatedSurface)
        )
    }

    private var micPermissionNotice: some View {
        HStack(spacing: 8) {
            Image(systemName: "mic.slash")
                .foregroundStyle(MiFelTheme.recordingRed)
            Text("麦克风未授权，请在「系统设置 → 隐私与安全性 → 麦克风」中允许 miFel。")
                .font(.system(size: 11.5))
                .foregroundStyle(.secondary)
            Spacer()
            Button("打开系统设置") {
                if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Microphone") {
                    NSWorkspace.shared.open(url)
                }
            }
            .controlSize(.small)
        }
        .padding(10)
        .background(RoundedRectangle(cornerRadius: 8).fill(MiFelTheme.elevatedSurface))
    }

    private var attachmentsGallery: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 10) {
                ForEach(keptImages) { img in
                    let url = appState.mediaURL(for: img.relativePath)
                    ZStack(alignment: .topTrailing) {
                        AsyncMediaImageView(url: url, contentMode: .fill)
                            .frame(width: 84, height: 84)
                            .clipped()
                            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                            .onTapGesture { appState.lightboxImageURL = url }
                        removeBadge { keptImages.removeAll { $0.id == img.id } }
                    }
                    .padding(.top, 5)
                }

                ForEach(pendingImages) { clip in
                    ZStack(alignment: .topTrailing) {
                        Image(nsImage: clip.image)
                            .resizable()
                            .scaledToFill()
                            .frame(width: 84, height: 84)
                            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                        removeBadge { pendingImages.removeAll { $0.id == clip.id } }
                    }
                    .padding(.top, 5)
                }
            }
        }
    }

    private func removeBadge(action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: "xmark.circle.fill")
                .font(.system(size: 16))
                .foregroundStyle(.white, Color.black.opacity(0.75))
        }
        .buttonStyle(.plain)
        .offset(x: 5, y: -5)
    }

    // MARK: - Actions

    private func attemptCloseEditor() {
        if hasUnsavedChanges {
            showDiscardAlert = true
        } else {
            discardPendingTempAudio()
            appState.closeEditor()
        }
    }

    private func loadFromSession() {
        discardPendingTempAudio()
        pendingImages = []
        switch session {
        case .newEntry:
            text = ""
            manualTagsInput = ""
            isPinned = false
            selectedMood = nil
            keepExistingAudio = false
            keptImages = []
        case .editEntry(let entry):
            text = entry.text
            manualTagsInput = entry.manualTags.joined(separator: " ")
            isPinned = entry.isPinned
            selectedMood = entry.mood
            keepExistingAudio = entry.audio != nil
            keptImages = entry.images
        }
    }

    private func discardPendingTempAudio() {
        if let clip = pendingAudio {
            appState.audioPlayer.stop()
            try? FileManager.default.removeItem(at: clip.tempURL)
            pendingAudio = nil
        }
    }

    private func toggleRecording() {
        if appState.audioRecorder.isRecording {
            finishRecording()
        } else {
            appState.audioPlayer.stop()
            let previousClip = pendingAudio
            Task {
                let started = await appState.audioRecorder.startRecording()
                if started, let old = previousClip {
                    try? FileManager.default.removeItem(at: old.tempURL)
                    pendingAudio = nil
                }
            }
        }
    }

    private func finishRecording() {
        if let result = appState.audioRecorder.stopRecording() {
            pendingAudio = PendingAudioClip(tempURL: result.url, duration: result.duration)
            keepExistingAudio = false
        }
    }

    private func pickImages() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.image]
        panel.allowsMultipleSelection = true
        panel.canChooseDirectories = false
        panel.prompt = "添加图片"
        if panel.runModal() == .OK {
            for url in panel.urls {
                if let img = NSImage(contentsOf: url) {
                    pendingImages.append(PendingImageClip(image: img, sourceURL: url))
                }
            }
        }
    }

    private func pasteImageFromClipboard() {
        if let pasted = ImageProcessor.imageFromPasteboard() {
            pendingImages.append(PendingImageClip(image: pasted.image, sourceURL: pasted.sourceURL))
        } else {
            appState.showTemporaryNotice("剪贴板里没有图片")
        }
    }

    private func handleDrop(providers: [NSItemProvider]) -> Bool {
        var accepted = false
        for provider in providers {
            if provider.hasItemConformingToTypeIdentifier(UTType.fileURL.identifier) {
                accepted = true
                provider.loadItem(forTypeIdentifier: UTType.fileURL.identifier, options: nil) { item, _ in
                    let resolvedURL: URL?
                    if let data = item as? Data {
                        resolvedURL = URL(dataRepresentation: data, relativeTo: nil)
                    } else if let url = item as? URL {
                        resolvedURL = url
                    } else {
                        resolvedURL = nil
                    }
                    guard let url = resolvedURL, let img = NSImage(contentsOf: url) else { return }
                    Task { @MainActor in
                        pendingImages.append(PendingImageClip(image: img, sourceURL: url))
                    }
                }
            } else if provider.hasItemConformingToTypeIdentifier(UTType.image.identifier) {
                accepted = true
                provider.loadDataRepresentation(forTypeIdentifier: UTType.image.identifier) { data, _ in
                    guard let data, let img = NSImage(data: data) else { return }
                    Task { @MainActor in
                        pendingImages.append(PendingImageClip(image: img))
                    }
                }
            }
        }
        return accepted
    }

    private func save() {
        guard canSave, !appState.audioRecorder.isRecording else { return }
        appState.audioPlayer.stop()
        let parsedTags = manualTagsInput
            .split(whereSeparator: { " ,，、;；\t\n".contains($0) })
            .map(String.init)

        let ok: Bool
        switch session {
        case .newEntry(let dayKey):
            ok = appState.addEntry(
                dayKey: dayKey,
                text: text,
                manualTags: parsedTags,
                pendingAudio: pendingAudio,
                pendingImages: pendingImages,
                isPinned: isPinned,
                mood: selectedMood
            )
        case .editEntry(let original):
            ok = appState.updateEntry(
                original: original,
                newText: text,
                newManualTags: parsedTags,
                keepAudio: keepExistingAudio,
                newAudio: pendingAudio,
                keptImages: keptImages,
                addedImages: pendingImages,
                isPinned: isPinned,
                mood: .some(selectedMood)
            )
        }

        if ok {
            text = ""
            manualTagsInput = ""
            pendingAudio = nil
            pendingImages = []
        }
    }
}
