import AppKit
import Foundation
import MiFelCore
import Observation
import UniformTypeIdentifiers

enum SidebarDestination: Hashable {
    case day(String)
    case allEntries
    case pinned
    case mediaOnly
    case tag(String)
}

enum EditorSession: Equatable {
    case newEntry(dayKey: String)
    case editEntry(Entry)

    var targetDayKey: String {
        switch self {
        case .newEntry(let dayKey): return dayKey
        case .editEntry(let entry): return entry.dayKey
        }
    }

    var isEditingExisting: Bool {
        if case .editEntry = self { return true }
        return false
    }
}

struct PendingAudioClip: Equatable {
    let tempURL: URL
    let duration: TimeInterval
}

struct PendingImageClip: Identifiable {
    let id = UUID()
    let image: NSImage
    let sourceURL: URL?

    init(image: NSImage, sourceURL: URL? = nil) {
        self.image = image
        self.sourceURL = sourceURL
    }
}

struct CalendarEventDraft: Identifiable {
    let id = UUID()
    var title: String
    var date: Date
    var notes: String
}

enum EntryMood: String, CaseIterable, Identifiable {
    case focused = "专注"
    case calm = "平静"
    case happy = "开心"
    case inspired = "灵感"
    case tired = "疲惫"

    var id: String { rawValue }

    var symbol: String {
        switch self {
        case .focused: return "scope"
        case .calm: return "leaf"
        case .happy: return "sun.max"
        case .inspired: return "sparkles"
        case .tired: return "moon"
        }
    }
}

@Observable
@MainActor
final class AppState {
    private static let vaultPathKey = "miFel.vaultPath"
    private static let defaultCalendarIDKey = "miFel.defaultCalendarID"

    var vaultURL: URL
    private(set) var store: VaultStore

    let audioRecorder = AudioRecorderService()
    let audioPlayer = AudioPlayerService()
    let calendarService = CalendarService()

    var entries: [Entry] = []
    var plans: [PlanItem] = []
    var calendarEvents: [CalendarEventItem] = []

    var todayKey: String
    var selectedDestination: SidebarDestination
    var selectedDate: Date
    var searchText: String = ""
    var showInspector: Bool = true
    var activeEditor: EditorSession? = nil
    var highlightedEntryID: UUID?
    var focusEditorTick: Int = 0
    var focusSearchTick: Int = 0
    var toggleRecordTick: Int = 0
    var calendarEventDraft: CalendarEventDraft?
    var lightboxImageURL: URL?
    var statusNotice: String?

    var defaultCalendarID: String {
        didSet {
            UserDefaults.standard.set(defaultCalendarID, forKey: Self.defaultCalendarIDKey)
        }
    }

    init() {
        let defaultVault = FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Documents/miFelData", isDirectory: true)
        let resolvedVault: URL
        if let saved = UserDefaults.standard.string(forKey: Self.vaultPathKey), !saved.isEmpty {
            resolvedVault = URL(fileURLWithPath: saved, isDirectory: true)
        } else {
            resolvedVault = defaultVault
        }
        self.vaultURL = resolvedVault
        self.store = VaultStore(rootURL: resolvedVault)
        self.defaultCalendarID = UserDefaults.standard.string(forKey: Self.defaultCalendarIDKey) ?? ""

        let today = Calendar.current.startOfDay(for: Date())
        let initialTodayKey = DateKey.string(from: today)
        self.todayKey = initialTodayKey
        self.selectedDate = today
        self.selectedDestination = .day(initialTodayKey)

        self.calendarService.onStoreChanged = { [weak self] in
            self?.refreshCalendarEvents()
        }

        observeSystemLifecycle()
        reloadVault()
        refreshCalendarEvents()

        if !entries.contains(where: { $0.dayKey == initialTodayKey }) {
            self.activeEditor = .newEntry(dayKey: initialTodayKey)
        }
    }

    private func observeSystemLifecycle() {
        let nc = NotificationCenter.default
        let refreshHandler: @Sendable (Notification) -> Void = { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.handleDayOrEnvironmentChange()
            }
        }
        nc.addObserver(forName: .NSCalendarDayChanged, object: nil, queue: .main, using: refreshHandler)
        nc.addObserver(forName: .NSSystemTimeZoneDidChange, object: nil, queue: .main, using: refreshHandler)
        nc.addObserver(forName: NSApplication.didBecomeActiveNotification, object: nil, queue: .main, using: refreshHandler)
    }

    func handleDayOrEnvironmentChange() {
        let newTodayKey = DateKey.string(from: Date())
        if newTodayKey != todayKey {
            let oldTodayKey = todayKey
            todayKey = newTodayKey
            if selectedDestination == .day(oldTodayKey) {
                let newToday = Calendar.current.startOfDay(for: Date())
                selectedDate = newToday
                selectedDestination = .day(newTodayKey)
            }
        }
        audioRecorder.refreshPermissionStatus()
        refreshCalendarEvents()
    }

    // MARK: - Context Computed Properties

    var activeContextDayKey: String {
        if case .day(let key) = selectedDestination {
            return key
        }
        return todayKey
    }

    var activeContextDate: Date {
        DateKey.date(from: activeContextDayKey) ?? Calendar.current.startOfDay(for: Date())
    }

    var activeWeekStartKey: String {
        DateKey.weekStartKey(for: activeContextDayKey)
    }

    var activeTagFilter: String? {
        if case .tag(let tag) = selectedDestination { return tag }
        return nil
    }

    var isSearching: Bool {
        !searchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var visibleEntries: [Entry] {
        if isSearching {
            return store.searchEntries(entries, query: searchText)
        }
        switch selectedDestination {
        case .day(let dayKey):
            return entries.filter { $0.dayKey == dayKey }
                .sorted { lhs, rhs in
                    if lhs.isPinned != rhs.isPinned { return lhs.isPinned }
                    return VaultStore.entrySort(lhs, rhs)
                }
        case .allEntries:
            return entries
        case .pinned:
            return entries.filter(\.isPinned)
        case .mediaOnly:
            return entries.filter { $0.audio != nil || !$0.images.isEmpty }
        case .tag(let tag):
            return entries.filter { $0.allTags.contains(tag) }
        }
    }

    var pinnedCount: Int {
        entries.filter(\.isPinned).count
    }

    var groupedVisibleEntries: [(dayKey: String, items: [Entry])] {
        let grouped = Dictionary(grouping: visibleEntries, by: \.dayKey)
        return grouped.keys.sorted(by: >).map { key in
            (dayKey: key, items: grouped[key] ?? [])
        }
    }

    var daysWithEntries: Set<String> {
        Set(entries.map(\.dayKey))
    }

    var tagCounts: [(tag: String, count: Int)] {
        var counts: [String: Int] = [:]
        for entry in entries {
            for tag in entry.allTags {
                counts[tag, default: 0] += 1
            }
        }
        return counts.map { ($0.key, $0.value) }
            .sorted { lhs, rhs in
                if lhs.count != rhs.count { return lhs.count > rhs.count }
                return lhs.tag < rhs.tag
            }
    }

    var convertedEntryIDs: Set<UUID> {
        Set(plans.compactMap(\.sourceEntryId))
    }

    var activeDailyPlans: [PlanItem] {
        plans
            .filter { $0.scope == .daily && $0.dateKey == activeContextDayKey }
            .sorted(by: Self.planSort)
    }

    var activeWeeklyPlans: [PlanItem] {
        plans
            .filter { $0.scope == .weekly && $0.dateKey == activeWeekStartKey }
            .sorted(by: Self.planSort)
    }

    var overdueDailyPlanCount: Int {
        plans.filter { $0.scope == .daily && !$0.isCompleted && $0.dateKey < todayKey }.count
    }

    private static func planSort(_ lhs: PlanItem, _ rhs: PlanItem) -> Bool {
        if lhs.isCompleted != rhs.isCompleted { return !lhs.isCompleted }
        return lhs.createdAt < rhs.createdAt
    }

    // MARK: - Editor Lifecycle

    func openNewEntryEditor() {
        searchText = ""
        activeEditor = .newEntry(dayKey: activeContextDayKey)
        focusEditorTick += 1
    }

    func openEditEntryEditor(_ entry: Entry) {
        searchText = ""
        activeEditor = .editEntry(entry)
        focusEditorTick += 1
    }

    func closeEditor() {
        if audioRecorder.isRecording {
            audioRecorder.cancelRecording()
        }
        activeEditor = nil
    }

    func triggerQuickRecord() {
        if activeEditor == nil {
            openNewEntryEditor()
        }
        toggleRecordTick += 1
    }

    // MARK: - Navigation

    func selectDate(_ date: Date) {
        let normalized = Calendar.current.startOfDay(for: date)
        let key = DateKey.string(from: normalized)
        selectedDate = normalized
        selectedDestination = .day(key)
        searchText = ""
        if audioRecorder.isRecording {
            audioRecorder.cancelRecording()
        }
        if entries.contains(where: { $0.dayKey == key }) {
            activeEditor = nil
        } else {
            activeEditor = .newEntry(dayKey: key)
        }
        refreshCalendarEvents()
    }

    func shiftSelectedDay(by days: Int) {
        guard let shifted = Calendar.current.date(byAdding: .day, value: days, to: activeContextDate) else { return }
        selectDate(shifted)
    }

    func goToToday() {
        todayKey = DateKey.string(from: Date())
        selectDate(Date())
    }

    func selectDestination(_ dest: SidebarDestination) {
        selectedDestination = dest
        searchText = ""
        if audioRecorder.isRecording {
            audioRecorder.cancelRecording()
        }
        if case .day(let key) = dest {
            if let date = DateKey.date(from: key) {
                selectedDate = date
            }
            activeEditor = entries.contains(where: { $0.dayKey == key }) ? nil : .newEntry(dayKey: key)
        } else {
            selectedDate = Calendar.current.startOfDay(for: Date())
            activeEditor = nil
        }
        refreshCalendarEvents()
    }

    func jumpToEntry(dayKey: String, entryID: UUID) {
        searchText = ""
        activeEditor = nil
        if let date = DateKey.date(from: dayKey) {
            selectedDate = date
        }
        selectedDestination = .day(dayKey)
        refreshCalendarEvents()
        highlightedEntryID = entryID
        Task {
            try? await Task.sleep(for: .seconds(1.8))
            if self.highlightedEntryID == entryID {
                self.highlightedEntryID = nil
            }
        }
    }

    // MARK: - Vault & Entries

    func reloadVault() {
        try? store.ensureVaultRootExists()
        entries = store.loadAllEntries()
        plans = store.loadPlans()
        if let firstWarning = store.lastLoadWarnings.first {
            showTemporaryNotice(firstWarning)
        }
    }

    func switchVault(to newURL: URL) {
        audioPlayer.stop()
        audioRecorder.cancelRecording()
        activeEditor = nil
        vaultURL = newURL
        UserDefaults.standard.set(newURL.path, forKey: Self.vaultPathKey)
        store = VaultStore(rootURL: newURL)
        reloadVault()
        if case .day(let key) = selectedDestination, !entries.contains(where: { $0.dayKey == key }) {
            activeEditor = .newEntry(dayKey: key)
        }
        showTemporaryNotice("已切换数据目录至 \(newURL.lastPathComponent)")
    }

    @discardableResult
    func addEntry(
        dayKey: String? = nil,
        text: String,
        manualTags: [String],
        pendingAudio: PendingAudioClip?,
        pendingImages: [PendingImageClip],
        isPinned: Bool = false,
        mood: String? = nil
    ) -> Bool {
        let trimmedText = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedText.isEmpty || pendingAudio != nil || !pendingImages.isEmpty else { return false }

        let targetDayKey = dayKey ?? activeContextDayKey
        var combinedManualTags = manualTags
        if let activeTag = activeTagFilter,
           !TagParser.mergedTags(text: trimmedText, manualTags: combinedManualTags).contains(activeTag) {
            combinedManualTags.append(activeTag)
        }

        var newlyWrittenMedia: [String] = []
        do {
            var audioAttachment: AudioAttachment?
            if let clip = pendingAudio {
                let relPath = try store.importMediaFile(from: clip.tempURL, prefix: "aud", ext: "m4a", dayKey: targetDayKey)
                newlyWrittenMedia.append(relPath)
                audioAttachment = AudioAttachment(relativePath: relPath, duration: clip.duration)
            }

            var imageAttachments: [ImageAttachment] = []
            for clip in pendingImages {
                let processed = clip.sourceURL.flatMap { ImageProcessor.compressJPEG(fromFileURL: $0) }
                    ?? ImageProcessor.compressJPEG(from: clip.image)
                if let processed {
                    let relPath = try store.saveMediaData(processed.data, prefix: "img", ext: "jpg", dayKey: targetDayKey)
                    newlyWrittenMedia.append(relPath)
                    imageAttachments.append(
                        ImageAttachment(relativePath: relPath, width: processed.width, height: processed.height)
                    )
                }
            }

            let createdAt = targetDayKey == todayKey
                ? Date()
                : DateKey.syntheticTimestamp(on: targetDayKey, timeOfDay: Date())

            let entry = Entry(
                createdAt: createdAt,
                dayKey: targetDayKey,
                text: trimmedText,
                manualTags: combinedManualTags,
                audio: audioAttachment,
                images: imageAttachments,
                isPinned: isPinned,
                mood: mood
            )
            try store.saveEntry(entry)

            if let clip = pendingAudio {
                try? FileManager.default.removeItem(at: clip.tempURL)
            }

            entries.append(entry)
            entries.sort(by: VaultStore.entrySort)
            activeEditor = nil
            showTemporaryNotice("已保存随记")
            return true
        } catch {
            store.cleanupMediaFiles(newlyWrittenMedia)
            showTemporaryNotice("保存随记失败：\(error.localizedDescription)")
            return false
        }
    }

    @discardableResult
    func updateEntry(
        original: Entry,
        newText: String,
        newManualTags: [String],
        keepAudio: Bool,
        newAudio: PendingAudioClip? = nil,
        keptImages: [ImageAttachment],
        addedImages: [PendingImageClip],
        isPinned: Bool? = nil,
        mood: String?? = nil
    ) -> Bool {
        if (!keepAudio || newAudio != nil), audioPlayer.playingEntryID == original.id {
            audioPlayer.stop()
        }

        var newlyWrittenMedia: [String] = []
        do {
            var finalAudio: AudioAttachment? = keepAudio ? original.audio : nil
            if let clip = newAudio {
                let relPath = try store.importMediaFile(from: clip.tempURL, prefix: "aud", ext: "m4a", dayKey: original.dayKey)
                newlyWrittenMedia.append(relPath)
                finalAudio = AudioAttachment(relativePath: relPath, duration: clip.duration)
            }

            var finalImages = keptImages
            for clip in addedImages {
                let processed = clip.sourceURL.flatMap { ImageProcessor.compressJPEG(fromFileURL: $0) }
                    ?? ImageProcessor.compressJPEG(from: clip.image)
                if let processed {
                    let relPath = try store.saveMediaData(processed.data, prefix: "img", ext: "jpg", dayKey: original.dayKey)
                    newlyWrittenMedia.append(relPath)
                    finalImages.append(
                        ImageAttachment(relativePath: relPath, width: processed.width, height: processed.height)
                    )
                }
            }

            let trimmed = newText.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty || finalAudio != nil || !finalImages.isEmpty else {
                store.cleanupMediaFiles(newlyWrittenMedia)
                showTemporaryNotice("内容不能为空，如需移除请点击删除")
                return false
            }

            var updated = original
            updated.text = trimmed
            updated.manualTags = newManualTags
            updated.audio = finalAudio
            updated.images = finalImages
            if let isPinned { updated.isPinned = isPinned }
            if let mood { updated.mood = mood }
            updated.updatedAt = Date()
            updated.kind = Entry.inferredKind(text: updated.text, audio: updated.audio, images: updated.images)

            try store.updateEntry(updated, previous: original)
            if let clip = newAudio {
                try? FileManager.default.removeItem(at: clip.tempURL)
            }
            if let idx = entries.firstIndex(where: { $0.id == original.id }) {
                entries[idx] = updated
            }
            activeEditor = nil
            showTemporaryNotice("已更新随记")
            return true
        } catch {
            store.cleanupMediaFiles(newlyWrittenMedia)
            showTemporaryNotice("更新随记失败：\(error.localizedDescription)")
            return false
        }
    }

    func togglePin(_ entry: Entry) {
        var updated = entry
        updated.isPinned.toggle()
        updated.updatedAt = Date()
        do {
            try store.saveEntry(updated)
            if let idx = entries.firstIndex(where: { $0.id == entry.id }) {
                entries[idx] = updated
            }
            showTemporaryNotice(updated.isPinned ? "已收藏并置顶" : "已取消收藏")
        } catch {
            showTemporaryNotice("更新收藏失败：\(error.localizedDescription)")
        }
    }

    func deleteEntry(_ entry: Entry) {
        if audioPlayer.playingEntryID == entry.id {
            audioPlayer.stop()
        }
        do {
            try store.deleteEntry(entry)
            entries.removeAll { $0.id == entry.id }
            if case .editEntry(let editing) = activeEditor, editing.id == entry.id {
                activeEditor = nil
            }
        } catch {
            showTemporaryNotice("删除随记失败：\(error.localizedDescription)")
        }
    }

    func mediaURL(for relativePath: String) -> URL {
        store.resolveMediaURL(relativePath: relativePath)
    }

    // MARK: - Quick Capture & Export

    func addQuickNoteFromMenuBar(_ text: String) {
        _ = addEntry(dayKey: todayKey, text: text, manualTags: [], pendingAudio: nil, pendingImages: [])
    }

    func addQuickPlanFromMenuBar(_ title: String) {
        let cleaned = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleaned.isEmpty else { return }
        let item = PlanItem(title: cleaned, scope: .daily, dateKey: todayKey)
        plans.append(item)
        persistPlans()
        showTemporaryNotice("已添加到今日计划")
    }

    func exportCurrentViewAsMarkdown() {
        let exportTitle: String
        let suggestedName: String
        let exportEntries: [Entry]
        let exportPlans: [PlanItem]

        if case .day(let key) = selectedDestination, !isSearching {
            exportTitle = "miFel · \(key)"
            suggestedName = "miFel-\(key).md"
            exportEntries = entries.filter { $0.dayKey == key }
            exportPlans = plans.filter { $0.scope == .daily && $0.dateKey == key }
        } else {
            exportTitle = "miFel 随记导出"
            suggestedName = "miFel-\(todayKey).md"
            exportEntries = visibleEntries
            exportPlans = activeDailyPlans + activeWeeklyPlans
        }

        let content = MarkdownExporter.export(title: exportTitle, entries: exportEntries, plans: exportPlans)
        let panel = NSSavePanel()
        panel.allowedContentTypes = [UTType(filenameExtension: "md") ?? .plainText]
        panel.nameFieldStringValue = suggestedName
        panel.prompt = "导出 Markdown"
        if panel.runModal() == .OK, let url = panel.url {
            do {
                try content.write(to: url, atomically: true, encoding: .utf8)
                showTemporaryNotice("已导出至 \(url.lastPathComponent)")
            } catch {
                showTemporaryNotice("导出失败：\(error.localizedDescription)")
            }
        }
    }

    // MARK: - Plans

    func addPlan(title: String, scope: PlanScope, sourceEntry: Entry? = nil) {
        let cleaned = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleaned.isEmpty else { return }
        let dateKey = scope == .daily ? activeContextDayKey : activeWeekStartKey
        let item = PlanItem(
            title: cleaned,
            scope: scope,
            dateKey: dateKey,
            sourceEntryId: sourceEntry?.id,
            sourceEntryDayKey: sourceEntry?.dayKey
        )
        plans.append(item)
        persistPlans()
        if sourceEntry != nil {
            showTemporaryNotice(scope == .daily ? "已加入当日计划" : "已加入本周计划")
        }
    }

    func togglePlan(_ plan: PlanItem) {
        guard let idx = plans.firstIndex(where: { $0.id == plan.id }) else { return }
        plans[idx].isCompleted.toggle()
        plans[idx].completedAt = plans[idx].isCompleted ? Date() : nil
        persistPlans()
    }

    func updatePlanTitle(_ plan: PlanItem, newTitle: String) {
        let cleaned = newTitle.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleaned.isEmpty, let idx = plans.firstIndex(where: { $0.id == plan.id }) else { return }
        plans[idx].title = cleaned
        persistPlans()
    }

    func deletePlan(_ plan: PlanItem) {
        plans.removeAll { $0.id == plan.id }
        persistPlans()
    }

    func rolloverOverduePlans() {
        let (updated, movedCount) = store.rolloverOverdueDailyPlans(plans: plans, to: todayKey)
        guard movedCount > 0 else { return }
        plans = updated
        persistPlans()
        showTemporaryNotice("已顺延 \(movedCount) 项未完成待办到今日")
    }

    private func persistPlans() {
        do {
            try store.savePlans(plans)
        } catch {
            showTemporaryNotice("保存计划失败：\(error.localizedDescription)")
        }
    }

    // MARK: - Calendar

    func refreshCalendarEvents() {
        calendarService.refreshAuthorizationState()
        calendarEvents = calendarService.events(for: activeContextDayKey)
    }

    func requestCalendarAccess() async {
        _ = await calendarService.requestAccess()
        refreshCalendarEvents()
    }

    func openNewCalendarEventSheet(prefillTitle: String = "", prefillNotes: String = "") {
        let defaultStart = Calendar.current.date(bySettingHour: 10, minute: 0, second: 0, of: activeContextDate) ?? activeContextDate
        calendarEventDraft = CalendarEventDraft(title: prefillTitle, date: defaultStart, notes: prefillNotes)
    }

    func createCalendarEvent(
        title: String,
        startDate: Date,
        endDate: Date,
        isAllDay: Bool,
        calendarID: String?,
        notes: String?
    ) -> Bool {
        do {
            try calendarService.createEvent(
                title: title,
                startDate: startDate,
                endDate: endDate,
                isAllDay: isAllDay,
                calendarID: calendarID,
                notes: notes
            )
            refreshCalendarEvents()
            showTemporaryNotice("已写入 macOS 系统日历")
            return true
        } catch {
            showTemporaryNotice("写入日程失败：\(error.localizedDescription)")
            return false
        }
    }

    func showTemporaryNotice(_ text: String) {
        statusNotice = text
        Task {
            try? await Task.sleep(for: .seconds(2.2))
            if self.statusNotice == text {
                self.statusNotice = nil
            }
        }
    }
}
